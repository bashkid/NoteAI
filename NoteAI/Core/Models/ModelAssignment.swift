//
//  ModelAssignment.swift
//  NoteAI
//
//  Maps a functional `ModelRole` (writing, reasoning, coding, …) to a specific
//  provider + model, so the app can route each kind of task appropriately.
//

import Foundation
import SwiftData

@Model
final class ModelAssignment {
    /// Raw value of `ModelRole`; unique so each role maps to one model.
    @Attribute(.unique) var roleRaw: String

    var providerKindRaw: String
    var modelID: String
    var updatedAt: Date

    init(role: ModelRole, kind: AIProviderKind, modelID: String, updatedAt: Date = .now) {
        self.roleRaw = role.rawValue
        self.providerKindRaw = kind.rawValue
        self.modelID = modelID
        self.updatedAt = updatedAt
    }
}

extension ModelAssignment {
    var role: ModelRole { ModelRole(rawValue: roleRaw) ?? .writing }
    var kind: AIProviderKind { AIProviderKind(rawValue: providerKindRaw) ?? .custom }
}
