import Foundation

/// Connection settings for an embedded/local SurrealDB instance.
///
/// "Embedded" here means a local, file-backed `surreal start` the app talks to
/// over HTTP — e.g.:
///   `surreal start --user root --pass root rocksdb:~/SRGenerator/rulebook.db`
struct SurrealConfig: Codable, Hashable {
    var host: String = "127.0.0.1"
    var port: Int = 8000
    var namespace: String = "srgenerator"
    var database: String = "rulebook"
    var username: String = "root"
    var password: String = "root"

    var sqlURL: URL? { URL(string: "http://\(host):\(port)/sql") }

    var authHeader: String {
        let raw = "\(username):\(password)"
        let encoded = Data(raw.utf8).base64EncodedString()
        return "Basic \(encoded)"
    }
}

enum SurrealError: LocalizedError {
    case notConfigured
    case requestFailed(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured:           return "SurrealDB is not configured."
        case .requestFailed(let msg):  return "SurrealDB request failed: \(msg)"
        case .badResponse:             return "Unexpected response from SurrealDB."
        }
    }
}

/// SurrealDB-backed rulebook index. Stores chunks in a `rulebook_chunk` table
/// with an HNSW cosine vector index on `embedding`, and queries them with
/// `vector::similarity::cosine`. This is the literal "SurrealDB vector
/// embeddings" backend; the app falls back to `LocalVectorRulebookStore` when no
/// Surreal instance is reachable.
actor SurrealRulebookStore: RulebookStore {
    nonisolated let backendName = "SurrealDB"

    private let config: SurrealConfig
    private let dimension: Int
    private var schemaEnsured = false

    init(config: SurrealConfig, dimension: Int) {
        self.config = config
        self.dimension = dimension
    }

    // MARK: HTTP

    @discardableResult
    private func run(_ surql: String) async throws -> [Any] {
        guard let url = config.sqlURL else { throw SurrealError.notConfigured }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(config.authHeader, forHTTPHeaderField: "Authorization")
        request.setValue(config.namespace, forHTTPHeaderField: "surreal-ns")
        request.setValue(config.database, forHTTPHeaderField: "surreal-db")
        // Legacy header names (older SurrealDB) — harmless if ignored.
        request.setValue(config.namespace, forHTTPHeaderField: "NS")
        request.setValue(config.database, forHTTPHeaderField: "DB")
        request.httpBody = Data(surql.utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SurrealError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw SurrealError.requestFailed("HTTP \(http.statusCode): \(String(data: data, encoding: .utf8) ?? "")")
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
            throw SurrealError.badResponse
        }
        // Surface statement-level errors.
        for statement in json {
            if let dict = statement as? [String: Any],
               let status = dict["status"] as? String, status != "OK" {
                throw SurrealError.requestFailed(dict["result"] as? String ?? "statement error")
            }
        }
        return json
    }

    /// Extract the `result` array from the last statement in a response.
    private func lastResult(_ json: [Any]) -> [[String: Any]] {
        guard let dict = json.last as? [String: Any] else { return [] }
        if let rows = dict["result"] as? [[String: Any]] { return rows }
        return []
    }

    // MARK: Schema

    private func ensureSchema() async throws {
        guard !schemaEnsured else { return }
        let surql = """
        DEFINE TABLE IF NOT EXISTS rulebook_chunk SCHEMALESS;
        DEFINE FIELD IF NOT EXISTS cid ON rulebook_chunk TYPE string;
        DEFINE FIELD IF NOT EXISTS edition ON rulebook_chunk TYPE string;
        DEFINE FIELD IF NOT EXISTS source ON rulebook_chunk TYPE string;
        DEFINE FIELD IF NOT EXISTS title ON rulebook_chunk TYPE string;
        DEFINE FIELD IF NOT EXISTS text ON rulebook_chunk TYPE string;
        DEFINE FIELD IF NOT EXISTS category ON rulebook_chunk TYPE option<string>;
        DEFINE FIELD IF NOT EXISTS embedding ON rulebook_chunk TYPE array<float>;
        DEFINE INDEX IF NOT EXISTS rulebook_vec ON rulebook_chunk FIELDS embedding HNSW DIMENSION \(dimension) DIST COSINE;
        """
        _ = try await run(surql)
        schemaEnsured = true
    }

    // MARK: Encoding helpers

    private func vectorLiteral(_ v: [Double]) -> String {
        "[" + v.map { String(format: "%.6f", $0) }.joined(separator: ",") + "]"
    }

    private func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
         .replacingOccurrences(of: "\"", with: "\\\"")
    }

    private func insertStatement(for chunk: RulebookChunk) -> String {
        let category = chunk.category.map { "\"\(escape($0))\"" } ?? "NONE"
        return """
        CREATE rulebook_chunk SET \
        cid = "\(chunk.id.uuidString)", \
        edition = "\(escape(chunk.editionID.rawValue))", \
        source = "\(chunk.source.rawValue)", \
        title = "\(escape(chunk.title))", \
        text = "\(escape(chunk.text))", \
        category = \(category), \
        embedding = \(vectorLiteral(chunk.embedding));
        """
    }

    // MARK: RulebookStore

    func isReady() async -> Bool {
        do {
            try await ensureSchema()
            return true
        } catch {
            return false
        }
    }

    func replace(chunks: [RulebookChunk], source: RulebookSource, edition: EditionID) async throws {
        try await ensureSchema()
        _ = try await run("DELETE rulebook_chunk WHERE source = \"\(source.rawValue)\" AND edition = \"\(escape(edition.rawValue))\";")
        try await add(chunks: chunks)
    }

    func add(chunks: [RulebookChunk]) async throws {
        try await ensureSchema()
        guard !chunks.isEmpty else { return }
        // Batch in groups to keep request bodies reasonable.
        for group in chunks.chunked(into: 25) {
            let surql = group.map(insertStatement(for:)).joined(separator: "\n")
            _ = try await run(surql)
        }
    }

    func search(vector: [Double], edition: EditionID, limit: Int) async throws -> [RulebookHit] {
        try await ensureSchema()
        let surql = """
        SELECT cid, edition, source, title, text, category, embedding, \
        vector::similarity::cosine(embedding, \(vectorLiteral(vector))) AS score \
        FROM rulebook_chunk \
        WHERE edition = "\(escape(edition.rawValue))" \
        ORDER BY score DESC LIMIT \(limit);
        """
        let json = try await run(surql)
        return lastResult(json).compactMap { row -> RulebookHit? in
            guard let text = row["text"] as? String else { return nil }
            let chunk = RulebookChunk(
                id: (row["cid"] as? String).flatMap(UUID.init) ?? UUID(),
                editionID: EditionID((row["edition"] as? String) ?? edition.rawValue),
                source: RulebookSource(rawValue: (row["source"] as? String) ?? "imported") ?? .imported,
                title: (row["title"] as? String) ?? "",
                text: text,
                category: row["category"] as? String,
                embedding: (row["embedding"] as? [Double]) ?? []
            )
            let score = (row["score"] as? Double) ?? 0
            return RulebookHit(chunk: chunk, score: score)
        }
    }

    func count(edition: EditionID) async -> Int {
        do {
            try await ensureSchema()
            let json = try await run("SELECT count() FROM rulebook_chunk WHERE edition = \"\(escape(edition.rawValue))\" GROUP ALL;")
            if let first = lastResult(json).first, let count = first["count"] as? Int { return count }
        } catch { }
        return 0
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
