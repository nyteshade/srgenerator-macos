import Foundation

/// Default rulebook backend: an on-device vector index that does cosine
/// nearest-neighbour search in pure Swift and persists to a single JSON file.
///
/// This is what makes rulebook search work with zero external setup — genuine
/// embedded vector embeddings, no server. `SurrealRulebookStore` is the
/// alternative backend for users who want SurrealDB.
actor LocalVectorRulebookStore: RulebookStore {
    nonisolated let backendName = "On-device vector index"

    /// On-disk shape: the chunks plus the embedding provider they were built
    /// with, so a provider change can be detected and the index rebuilt.
    private struct Persisted: Codable {
        var providerID: String
        var dimension: Int
        var chunks: [RulebookChunk]
    }

    private var chunks: [RulebookChunk] = []
    private let providerID: String
    private let dimension: Int
    private let fileURL: URL

    /// The providerID found in the persisted file on load (nil if none / fresh).
    private(set) var loadedProviderID: String?

    init(providerID: String, dimension: Int, fileURL: URL? = nil) {
        self.providerID = providerID
        self.dimension = dimension
        self.fileURL = fileURL ?? Self.defaultURL()
    }

    private static func defaultURL() -> URL {
        let base = CharacterLibrary.defaultRoot().appendingPathComponent("Rulebook", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("rulebook-index.json")
    }

    // MARK: Loading / saving

    func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        guard let persisted = try? JSONDecoder().decode(Persisted.self, from: data) else { return }
        chunks = persisted.chunks
        loadedProviderID = persisted.providerID
    }

    /// True when stored vectors are incompatible with the current provider and
    /// the index should be rebuilt by the service.
    func needsRebuild() -> Bool {
        guard let loadedProviderID else { return chunks.isEmpty ? false : true }
        return loadedProviderID != providerID
    }

    private func save() {
        let persisted = Persisted(providerID: providerID, dimension: dimension, chunks: chunks)
        if let data = try? JSONEncoder().encode(persisted) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: RulebookStore

    func isReady() async -> Bool { true }

    func replace(chunks newChunks: [RulebookChunk], source: RulebookSource, edition: EditionID) async throws {
        chunks.removeAll { $0.source == source && $0.editionID == edition }
        chunks.append(contentsOf: newChunks)
        loadedProviderID = providerID
        save()
    }

    func add(chunks newChunks: [RulebookChunk]) async throws {
        chunks.append(contentsOf: newChunks)
        loadedProviderID = providerID
        save()
    }

    func search(vector: [Double], edition: EditionID, limit: Int) async throws -> [RulebookHit] {
        chunks
            .filter { $0.editionID == edition }
            .map { RulebookHit(chunk: $0, score: VectorMath.cosineSimilarity(vector, $0.embedding)) }
            .sorted { $0.score > $1.score }
            .prefix(limit)
            .map { $0 }
    }

    func count(edition: EditionID) async -> Int {
        chunks.filter { $0.editionID == edition }.count
    }
}
