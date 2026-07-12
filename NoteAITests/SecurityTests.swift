//
//  SecurityTests.swift
//  NoteAITests
//
//  Covers the API-key store keying logic (in-memory) and a live Keychain
//  round-trip.
//

import Testing
import Foundation
@testable import NoteAI

struct APIKeyStoreTests {

    @Test func setGetRemoveRoundTrips() throws {
        let store = APIKeyStore(store: InMemorySecretStore())
        try store.setKey("sk-123", for: .openAI)
        #expect(try store.key(for: .openAI) == "sk-123")
        #expect(store.hasKey(for: .openAI))

        try store.removeKey(for: .openAI)
        #expect(try store.key(for: .openAI) == nil)
        #expect(!store.hasKey(for: .openAI))
    }

    @Test func keysAreNamespacedPerProvider() throws {
        let store = APIKeyStore(store: InMemorySecretStore())
        try store.setKey("a", for: .openAI)
        try store.setKey("b", for: .anthropic)
        #expect(try store.key(for: .openAI) == "a")
        #expect(try store.key(for: .anthropic) == "b")
    }

    @Test func emptyKeyIsTreatedAsRemoval() throws {
        let store = APIKeyStore(store: InMemorySecretStore())
        try store.setKey("x", for: .groq)
        try store.setKey("   ", for: .groq)
        #expect(try store.key(for: .groq) == nil)
    }
}

struct KeychainStoreTests {

    @Test func roundTripsThroughKeychain() throws {
        let store = KeychainStore(service: "finnova.NoteAI.tests.\(UUID().uuidString)")
        let account = "unit-test-secret"

        try store.setSecret("hunter2", for: account)
        #expect(try store.secret(for: account) == "hunter2")

        try store.setSecret("updated", for: account)
        #expect(try store.secret(for: account) == "updated")

        try store.removeSecret(for: account)
        #expect(try store.secret(for: account) == nil)
    }
}
