import Foundation
import Observation

/// Coordinates the rulebook RAG layer for the UI: it owns the embedding
/// provider, the active backend (local vector store or SurrealDB), seeds the
/// index from the ruleset, ingests imported documents, and runs searches.
///
/// The UI binds to this object; it never touches a `RulebookStore` directly.
@Observable
@MainActor
final class RulebookService {
    enum Backend: String, Codable { case local, surreal }

    // Observable UI state
    private(set) var results: [RulebookHit] = []
    private(set) var chunkCount = 0
    private(set) var isBusy = false
    var status: String = "Not loaded"
    var lastQuery: String = ""

    // Backend selection
    private(set) var backend: Backend = .local
    var surrealConfig = SurrealConfig()

    private let provider: EmbeddingProvider
    private let local: LocalVectorRulebookStore
    private var surreal: SurrealRulebookStore?
    private var activeStore: RulebookStore

    private let defaultEdition: EditionID

    init(edition: EditionID = .shadowrun1e) {
        self.defaultEdition = edition
        self.provider = EmbeddingProviderFactory.makeDefault()
        let local = LocalVectorRulebookStore(providerID: provider.providerID, dimension: provider.dimension)
        self.local = local
        self.activeStore = local
        loadPreferences()
    }

    // MARK: Bootstrap

    /// Load the local index and seed it if empty or built with a different
    /// embedding provider. Safe to call on launch.
    func bootstrap() async {
        isBusy = true
        defer { isBusy = false }

        await local.load()
        let needsRebuild = await local.needsRebuild()
        let existing = await local.count(edition: defaultEdition)
        if existing == 0 || needsRebuild {
            await seed(into: local)
        }

        if backend == .surreal {
            await activateSurreal(seedIfEmpty: true)
        } else {
            activeStore = local
        }
        chunkCount = await activeStore.count(edition: defaultEdition)
        status = "\(activeStore.backendName) · \(chunkCount) passages · \(provider.providerID)"
    }

    /// Re-embed and store the current edition's seed passages.
    private func seed(into store: RulebookStore) async {
        guard let ruleset = RulesetRegistry.shared.ruleset(for: defaultEdition) else { return }
        let chunks = embed(ruleset.rulebookSeed(), source: .seed, edition: defaultEdition)
        try? await store.replace(chunks: chunks, source: .seed, edition: defaultEdition)
    }

    // MARK: Embedding

    private func embed(_ entries: [RulebookSeedEntry], source: RulebookSource, edition: EditionID) -> [RulebookChunk] {
        entries.map { entry in
            RulebookChunk(
                editionID: edition,
                source: source,
                title: entry.title,
                text: entry.text,
                category: entry.category,
                embedding: provider.embed(entry.text)
            )
        }
    }

    // MARK: Search

    func search(_ query: String, limit: Int = 8) async {
        lastQuery = query
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { results = []; return }
        isBusy = true
        defer { isBusy = false }
        let vector = provider.embed(trimmed)
        do {
            results = try await activeStore.search(vector: vector, edition: defaultEdition, limit: limit)
        } catch {
            status = "Search failed: \(error.localizedDescription)"
            results = []
        }
    }

    // MARK: Ingestion

    /// Chunk, embed, and store imported rulebook text. Replaces any prior import
    /// for this edition so re-importing a corrected file is idempotent.
    func ingest(text: String, title: String, edition: EditionID? = nil) async {
        let edition = edition ?? defaultEdition
        isBusy = true
        defer { isBusy = false }
        status = "Ingesting \(title)…"
        let passages = RulebookChunker.chunk(text)
        let chunks = passages.enumerated().map { index, passage in
            RulebookChunk(
                editionID: edition,
                source: .imported,
                title: "\(title) · §\(index + 1)",
                text: passage,
                category: nil,
                embedding: provider.embed(passage)
            )
        }
        do {
            try await activeStore.replace(chunks: chunks, source: .imported, edition: edition)
            chunkCount = await activeStore.count(edition: edition)
            status = "\(activeStore.backendName) · \(chunkCount) passages"
        } catch {
            status = "Ingest failed: \(error.localizedDescription)"
        }
    }

    /// Read a text/markdown file from disk and ingest it.
    func ingestFile(at url: URL) async {
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            await ingest(text: text, title: url.deletingPathExtension().lastPathComponent)
        } catch {
            status = "Couldn't read file: \(error.localizedDescription)"
        }
    }

    // MARK: Backend switching

    func setBackend(_ backend: Backend) async {
        self.backend = backend
        savePreferences()
        if backend == .surreal {
            await activateSurreal(seedIfEmpty: true)
        } else {
            activeStore = local
        }
        chunkCount = await activeStore.count(edition: defaultEdition)
        status = "\(activeStore.backendName) · \(chunkCount) passages"
    }

    private func activateSurreal(seedIfEmpty: Bool) async {
        let store = SurrealRulebookStore(config: surrealConfig, dimension: provider.dimension)
        if await store.isReady() {
            surreal = store
            activeStore = store
            if seedIfEmpty, await store.count(edition: defaultEdition) == 0 {
                await seed(into: store)
            }
        } else {
            // Couldn't reach Surreal — fall back to local so the feature still works.
            backend = .local
            activeStore = local
            status = "SurrealDB unreachable at \(surrealConfig.host):\(surrealConfig.port) — using local index."
        }
    }

    // MARK: Preferences

    private func loadPreferences() {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: "rulebook.backend"),
           let value = Backend(rawValue: raw) {
            backend = value
        }
        if let data = defaults.data(forKey: "rulebook.surreal"),
           let config = try? JSONDecoder().decode(SurrealConfig.self, from: data) {
            surrealConfig = config
        }
    }

    private func savePreferences() {
        let defaults = UserDefaults.standard
        defaults.set(backend.rawValue, forKey: "rulebook.backend")
        if let data = try? JSONEncoder().encode(surrealConfig) {
            defaults.set(data, forKey: "rulebook.surreal")
        }
    }

    func persistSurrealConfig() { savePreferences() }
}
