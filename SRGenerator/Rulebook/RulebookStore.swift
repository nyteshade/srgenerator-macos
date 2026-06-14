import Foundation

/// Where a rulebook chunk came from — lets the UI distinguish the built-in
/// mechanics seed from content the user imported.
enum RulebookSource: String, Codable, Hashable {
    case seed       // built-in, non-copyrightable mechanics summary
    case imported   // user-supplied rulebook text
}

/// One indexed passage of rulebook text plus its embedding vector. This is the
/// unit stored and searched. `editionID` keeps multiple editions' rules separate
/// in a single store.
struct RulebookChunk: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var editionID: EditionID
    var source: RulebookSource
    /// A short human-facing heading, e.g. "Metatype: Troll" or a page/section.
    var title: String
    /// The passage text that was embedded and is shown to the user.
    var text: String
    /// Optional category tag for filtering ("attributes", "gear", "magic", …).
    var category: String?
    /// The embedding vector. Length must match the provider's `dimension`.
    var embedding: [Double]
}

/// A search hit: the chunk plus its similarity score (0…1, higher is closer).
struct RulebookHit: Identifiable, Hashable {
    var id: UUID { chunk.id }
    let chunk: RulebookChunk
    let score: Double
}

/// A pre-embedding seed passage supplied by a `Ruleset`. The service embeds the
/// text and stores it as a `.seed` chunk so search works before any import.
struct RulebookSeedEntry: Hashable {
    let title: String
    let text: String
    let category: String?
}

/// Abstract rulebook index. Concrete backends: `LocalVectorRulebookStore`
/// (pure-Swift, default) and `SurrealRulebookStore` (SurrealDB vector index).
/// The editor's rules-assist UI only ever talks to this protocol.
protocol RulebookStore: AnyObject {
    /// A stable identifier for the backend, shown in settings/diagnostics.
    var backendName: String { get }

    /// Whether the backend is ready to serve queries.
    func isReady() async -> Bool

    /// Replace all chunks for a given source+edition (used to (re)seed or to
    /// re-ingest a document). Chunks already carry embeddings.
    func replace(chunks: [RulebookChunk], source: RulebookSource, edition: EditionID) async throws

    /// Add chunks without clearing existing ones.
    func add(chunks: [RulebookChunk]) async throws

    /// Nearest-neighbour search for a pre-embedded query vector, restricted to an
    /// edition. Returns hits sorted by descending similarity.
    func search(vector: [Double], edition: EditionID, limit: Int) async throws -> [RulebookHit]

    /// Total chunk count (for diagnostics / empty-state UI).
    func count(edition: EditionID) async -> Int
}

// MARK: - Vector math shared by backends

enum VectorMath {
    /// Cosine similarity in [-1, 1]; returns 0 for degenerate vectors.
    static func cosineSimilarity(_ a: [Double], _ b: [Double]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot = 0.0, na = 0.0, nb = 0.0
        for i in a.indices {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        guard na > 0, nb > 0 else { return 0 }
        return dot / (na.squareRoot() * nb.squareRoot())
    }

    /// L2-normalize a vector in place-style (returns a new vector).
    static func normalized(_ v: [Double]) -> [Double] {
        let norm = v.reduce(0) { $0 + $1 * $1 }.squareRoot()
        guard norm > 0 else { return v }
        return v.map { $0 / norm }
    }
}
