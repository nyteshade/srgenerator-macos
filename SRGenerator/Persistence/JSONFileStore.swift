import Foundation

/// A tiny, edition-agnostic JSON document store.
///
/// Each item is written to its own pretty-printed `.json` file named by its
/// UUID, inside `directory`. This keeps persistence portable (no schema, no
/// database) and diff-friendly, and works the same for any `Codable` document —
/// characters, campaigns, or future record types.
struct JSONFileStore<Item: Codable & Identifiable> where Item.ID == UUID {
    let directory: URL
    let fileExtension: String

    private var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// Ensure the backing directory exists.
    func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func fileURL(for id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString).appendingPathExtension(fileExtension)
    }

    /// Load every document in the directory, skipping any that fail to decode so
    /// one corrupt file doesn't sink the whole library.
    func loadAll() throws -> [Item] {
        try ensureDirectory()
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil
        ).filter { $0.pathExtension == fileExtension }

        return urls.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? decoder.decode(Item.self, from: data)
        }
    }

    func save(_ item: Item) throws {
        try ensureDirectory()
        let data = try encoder.encode(item)
        try data.write(to: fileURL(for: item.id), options: .atomic)
    }

    func delete(_ id: UUID) throws {
        let url = fileURL(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Export / import to arbitrary (user-selected) locations

    func encode(_ item: Item) throws -> Data {
        try encoder.encode(item)
    }

    func decode(_ data: Data) throws -> Item {
        try decoder.decode(Item.self, from: data)
    }

    func export(_ item: Item, to url: URL) throws {
        try encode(item).write(to: url, options: .atomic)
    }

    func importItem(from url: URL) throws -> Item {
        try decode(try Data(contentsOf: url))
    }
}
