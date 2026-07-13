//
//  TextChunker.swift
//  NoteAI
//
//  Splits note text into overlapping-free, roughly sentence-aligned chunks sized
//  for embedding. Paragraphs are kept whole where possible.
//

import Foundation

nonisolated enum TextChunker {
    /// Break `text` into chunks no larger than ~`targetSize` characters,
    /// preferring paragraph and sentence boundaries.
    static func chunks(from text: String, targetSize: Int = 600) -> [String] {
        let paragraphs = text
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var chunks: [String] = []
        var current = ""

        func flush() {
            let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { chunks.append(trimmed) }
            current = ""
        }

        for paragraph in paragraphs {
            if paragraph.count > targetSize {
                flush()
                chunks.append(contentsOf: splitLongParagraph(paragraph, targetSize: targetSize))
                continue
            }
            if current.count + paragraph.count + 1 > targetSize {
                flush()
            }
            current += current.isEmpty ? paragraph : "\n" + paragraph
        }
        flush()
        return chunks
    }

    private static func splitLongParagraph(_ paragraph: String, targetSize: Int) -> [String] {
        var result: [String] = []
        var current = ""
        // Sentence-ish split.
        let sentences = paragraph
            .replacingOccurrences(of: "! ", with: "!\u{1}")
            .replacingOccurrences(of: "? ", with: "?\u{1}")
            .replacingOccurrences(of: ". ", with: ".\u{1}")
            .components(separatedBy: "\u{1}")

        for sentence in sentences {
            if current.count + sentence.count + 1 > targetSize, !current.isEmpty {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
            current += current.isEmpty ? sentence : " " + sentence
        }
        let trimmed = current.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { result.append(trimmed) }
        return result
    }
}
