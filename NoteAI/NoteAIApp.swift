//
//  NoteAIApp.swift
//  NoteAI
//
//  Application entry point. Builds the composition root (`AppEnvironment`) and
//  injects it — together with the SwiftData container — into the view hierarchy.
//

import SwiftUI
import SwiftData

@main
struct NoteAIApp: App {
    /// The single composition root for the running app. Held as `@State` so it
    /// lives for the whole app lifetime.
    @State private var appEnvironment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appEnvironment)
                .modelContainer(appEnvironment.modelContainer)
        }
    }
}
