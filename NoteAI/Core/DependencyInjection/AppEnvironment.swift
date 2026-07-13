//
//  AppEnvironment.swift
//  NoteAI
//
//  The application's composition root. Owns the model container and constructs
//  the repository graph, then hands dependencies to the view layer through the
//  SwiftUI environment. This is the single place wiring is assembled.
//

import Foundation
import SwiftData
import SwiftUI
import Observation

@MainActor
@Observable
final class AppEnvironment {
    let modelContainer: ModelContainer

    let noteRepository: any NoteRepositoryProtocol
    let folderRepository: any FolderRepositoryProtocol
    let tagRepository: any TagRepositoryProtocol
    let blockRepository: any BlockRepositoryProtocol
    let chatRepository: any ChatRepositoryProtocol

    // MARK: Security & AI

    let apiKeyStore: APIKeyStore
    let aiConfiguration: AIConfigurationService
    let appLock: AppLockService
    let semanticIndex: SemanticIndexService

    /// The main-thread context all repositories share, so UI and repositories
    /// observe a single, consistent object graph.
    var mainContext: ModelContext { modelContainer.mainContext }

    init(
        modelContainer: ModelContainer,
        secretStore: any SecretStoring = KeychainStore(),
        session: URLSession = .shared
    ) {
        self.modelContainer = modelContainer
        let context = modelContainer.mainContext
        self.noteRepository = NoteRepository(context: context)
        self.folderRepository = FolderRepository(context: context)
        self.tagRepository = TagRepository(context: context)
        self.blockRepository = BlockRepository(context: context)
        self.chatRepository = ChatRepository(context: context)

        let keyStore = APIKeyStore(store: secretStore)
        self.apiKeyStore = keyStore
        self.aiConfiguration = AIConfigurationService(context: context, apiKeys: keyStore, session: session)
        self.appLock = AppLockService()
        self.semanticIndex = SemanticIndexService(context: context, embedder: NLEmbeddingService())
    }

    /// Production environment backed by the on-disk store.
    static func live() -> AppEnvironment {
        AppEnvironment(modelContainer: PersistenceController.makeSharedContainer())
    }

    /// Preview / test environment backed by a seeded in-memory store.
    static func preview() -> AppEnvironment {
        AppEnvironment(modelContainer: PreviewData.container)
    }
}

// Injected via `.environment(appEnvironment)` at the app root and read with
// `@Environment(AppEnvironment.self)`. Because `AppEnvironment` is `@Observable`,
// SwiftUI's Observation-based environment handles storage and dependency
// tracking without a custom `EnvironmentKey`.
