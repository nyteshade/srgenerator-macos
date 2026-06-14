import Foundation
import NaturalLanguage

/// Turns text into a fixed-length embedding vector. The whole rulebook layer is
/// written against this protocol so the embedding source can change (on-device
/// NL model, a hashing fallback, or a remote model later) without touching the
/// stores or the UI.
protocol EmbeddingProvider {
    /// Stable id recorded alongside stored vectors; a change invalidates them.
    var providerID: String { get }
    var dimension: Int { get }
    func embed(_ text: String) -> [Double]
}

/// On-device sentence embeddings via Apple's NaturalLanguage framework. No
/// network, no model download — this is the "embedded" embedding source.
///
/// Long passages are embedded by averaging the sentence vectors of their
/// sentences, which keeps a stable dimension regardless of length.
final class NLEmbeddingProvider: EmbeddingProvider {
    let providerID: String
    let dimension: Int
    private let embedding: NLEmbedding

    /// Returns nil if the OS has no sentence-embedding model for the language.
    init?(language: NLLanguage = .english) {
        guard let model = NLEmbedding.sentenceEmbedding(for: language) else { return nil }
        self.embedding = model
        self.dimension = model.dimension
        self.providerID = "nl-sentence-\(language.rawValue)-\(model.dimension)"
    }

    func embed(_ text: String) -> [Double] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Array(repeating: 0, count: dimension) }

        // Average per-sentence vectors for robustness on multi-sentence chunks.
        var sentences: [String] = []
        trimmed.enumerateSubstrings(in: trimmed.startIndex..., options: .bySentences) { sub, _, _, _ in
            if let sub { sentences.append(sub) }
        }
        if sentences.isEmpty { sentences = [trimmed] }

        var accumulator = Array(repeating: 0.0, count: dimension)
        var counted = 0
        for sentence in sentences {
            guard let vector = embedding.vector(for: sentence), vector.count == dimension else { continue }
            for i in 0..<dimension { accumulator[i] += vector[i] }
            counted += 1
        }
        if counted == 0 {
            // Fall back to the raw string vector if sentence splitting found nothing.
            if let vector = embedding.vector(for: trimmed), vector.count == dimension {
                return VectorMath.normalized(vector)
            }
            return accumulator
        }
        for i in 0..<dimension { accumulator[i] /= Double(counted) }
        return VectorMath.normalized(accumulator)
    }
}

/// Deterministic, dependency-free fallback: hashes token n-grams into a
/// fixed-size bag-of-words vector. Lexical (not semantic) but always available
/// and fully reproducible — used when no NL model is present.
final class HashingEmbeddingProvider: EmbeddingProvider {
    let providerID: String
    let dimension: Int

    init(dimension: Int = 256) {
        self.dimension = dimension
        self.providerID = "hashing-\(dimension)"
    }

    func embed(_ text: String) -> [Double] {
        var vector = Array(repeating: 0.0, count: dimension)
        let tokens = Self.tokenize(text)
        guard !tokens.isEmpty else { return vector }
        for token in tokens {
            let bucket = Self.stableHash(token) % UInt64(dimension)
            vector[Int(bucket)] += 1
        }
        return VectorMath.normalized(vector)
    }

    private static func tokenize(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 1 }
    }

    /// FNV-1a — a stable hash that doesn't vary across launches (unlike
    /// `Hasher`, which is seeded per-process and would invalidate stored vectors).
    private static func stableHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}

/// Picks the best available provider: on-device NL embeddings if present,
/// otherwise the hashing fallback.
enum EmbeddingProviderFactory {
    static func makeDefault() -> EmbeddingProvider {
        NLEmbeddingProvider() ?? HashingEmbeddingProvider()
    }
}
