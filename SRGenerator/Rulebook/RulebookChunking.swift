import Foundation

/// Splits imported rulebook text into embedding-sized passages.
///
/// Paragraphs (separated by blank lines) are the natural unit; short paragraphs
/// are merged toward a target length and very long ones are split on sentence
/// boundaries, so every chunk is a coherent, searchable passage.
enum RulebookChunker {
    static func chunk(_ raw: String, targetLength: Int = 600, maxLength: Int = 1200) -> [String] {
        let paragraphs = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var chunks: [String] = []
        var buffer = ""

        func flush() {
            let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { chunks.append(trimmed) }
            buffer = ""
        }

        for paragraph in paragraphs {
            if paragraph.count > maxLength {
                flush()
                chunks.append(contentsOf: splitLongParagraph(paragraph, targetLength: targetLength))
                continue
            }
            if buffer.isEmpty {
                buffer = paragraph
            } else if buffer.count + paragraph.count + 1 <= targetLength {
                buffer += "\n" + paragraph
            } else {
                flush()
                buffer = paragraph
            }
        }
        flush()
        return chunks
    }

    private static func splitLongParagraph(_ paragraph: String, targetLength: Int) -> [String] {
        var sentences: [String] = []
        paragraph.enumerateSubstrings(in: paragraph.startIndex..., options: .bySentences) { sub, _, _, _ in
            if let sub = sub?.trimmingCharacters(in: .whitespacesAndNewlines), !sub.isEmpty {
                sentences.append(sub)
            }
        }
        if sentences.isEmpty { return [paragraph] }

        var result: [String] = []
        var buffer = ""
        for sentence in sentences {
            if buffer.isEmpty {
                buffer = sentence
            } else if buffer.count + sentence.count + 1 <= targetLength {
                buffer += " " + sentence
            } else {
                result.append(buffer)
                buffer = sentence
            }
        }
        if !buffer.isEmpty { result.append(buffer) }
        return result
    }
}
