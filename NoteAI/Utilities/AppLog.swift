//
//  AppLog.swift
//  NoteAI
//
//  Centralized `os.Logger` categories. Using structured logging keeps noise out
//  of the console and lets us filter by subsystem in Instruments / Console.
//

import Foundation
import os

enum AppLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "finnova.NoteAI"

    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    static let repository = Logger(subsystem: subsystem, category: "repository")
    static let ui = Logger(subsystem: subsystem, category: "ui")
    static let ai = Logger(subsystem: subsystem, category: "ai")
    static let security = Logger(subsystem: subsystem, category: "security")
    static let search = Logger(subsystem: subsystem, category: "search")
}
