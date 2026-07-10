//
//  NoteAIApp.swift
//  NoteAI
//
//  Created by Rohit Kumar on 10/07/26.
//

import SwiftUI
import CoreData

@main
struct NoteAIApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
