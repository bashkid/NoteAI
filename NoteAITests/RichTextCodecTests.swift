//
//  RichTextCodecTests.swift
//  NoteAITests
//
//  Verifies rich-text serialization round-trips and that unformatted content is
//  stored compactly (as plain text, no rich blob).
//

import Testing
import SwiftUI
@testable import NoteAI

struct RichTextCodecTests {

    @Test func unformattedTextEncodesToNil() {
        let plain = AttributedString("Just plain text")
        #expect(RichTextCodec.encode(plain) == nil)
    }

    @Test func formattedTextRoundTripsPreservingCharacters() throws {
        var attributed = AttributedString("Hello world")
        attributed.font = .body.bold()
        attributed.foregroundColor = .red

        let data = try #require(RichTextCodec.encode(attributed))
        let decoded = try #require(RichTextCodec.decode(data))

        #expect(String(decoded.characters) == "Hello world")
        #expect(decoded.runs.contains { $0.foregroundColor == .red })
    }

    @Test func plainTextProjectionMatchesCharacters() {
        var attributed = AttributedString("Bold and italic")
        attributed.font = .body.italic()
        #expect(RichTextCodec.plainText(attributed) == "Bold and italic")
    }
}
