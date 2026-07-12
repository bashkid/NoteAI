//
//  BiometricAuthenticator.swift
//  NoteAI
//
//  Face ID / Touch ID via LocalAuthentication. Stateless: a fresh `LAContext`
//  is created per evaluation (LAContext is not reusable across evaluations and
//  not Sendable, so it never escapes a call).
//

import Foundation
import LocalAuthentication

nonisolated enum BiometryKind: Sendable {
    case none
    case touchID
    case faceID
    case opticID

    var displayName: String {
        switch self {
        case .none: return "Passcode"
        case .touchID: return "Touch ID"
        case .faceID: return "Face ID"
        case .opticID: return "Optic ID"
        }
    }

    var systemImage: String {
        switch self {
        case .none: return "lock"
        case .touchID: return "touchid"
        case .faceID: return "faceid"
        case .opticID: return "opticid"
        }
    }
}

nonisolated struct BiometricAuthenticator: Sendable {
    /// The biometry available on this device, if the user can authenticate.
    func availableBiometry() -> BiometryKind {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        case .opticID: return .opticID
        default: return .none
        }
    }

    /// True if the device can authenticate (biometrics or device passcode).
    func canAuthenticate() -> Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    /// Prompt the user. Falls back to the device passcode if biometrics fail.
    /// - Returns: `true` on success.
    func authenticate(reason: String) async throws -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = "Enter Passcode"
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch let error as LAError where error.code == .userCancel || error.code == .appCancel {
            return false
        }
    }
}
