//
//  AppLockService.swift
//  NoteAI
//
//  App-wide lock state. The full lock-screen UI and per-note encryption arrive
//  in Phase 18; this service owns the state + biometric gate they build on.
//

import Foundation
import Observation
import os

@MainActor
@Observable
final class AppLockService {
    /// Whether the app is currently locked and should hide content.
    private(set) var isLocked: Bool

    /// User preference: require authentication on launch / foreground.
    var isAppLockEnabled: Bool {
        didSet {
            defaults.set(isAppLockEnabled, forKey: Keys.appLockEnabled)
            if !isAppLockEnabled { isLocked = false }
        }
    }

    private let authenticator: BiometricAuthenticator
    private let defaults: UserDefaults

    private enum Keys {
        static let appLockEnabled = "security.appLockEnabled"
    }

    init(authenticator: BiometricAuthenticator = BiometricAuthenticator(), defaults: UserDefaults = .standard) {
        self.authenticator = authenticator
        self.defaults = defaults
        let enabled = defaults.bool(forKey: Keys.appLockEnabled)
        self.isAppLockEnabled = enabled
        // Start locked only when the feature is on.
        self.isLocked = enabled
    }

    var availableBiometry: BiometryKind {
        authenticator.availableBiometry()
    }

    /// Called when returning to the foreground.
    func lockIfEnabled() {
        if isAppLockEnabled { isLocked = true }
    }

    /// Prompt for authentication; unlocks on success.
    func unlock() async {
        guard isLocked else { return }
        do {
            let success = try await authenticator.authenticate(reason: "Unlock your notes")
            if success { isLocked = false }
        } catch {
            AppLog.security.error("Authentication failed: \(error, privacy: .public)")
        }
    }
}
