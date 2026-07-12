//
//  PlatformModifiers.swift
//  NoteAI
//
//  Cross-platform shims for view modifiers that only exist on iOS. The app is
//  designed for iPhone/iPad; these helpers let the code compile for every SDK
//  the target supports while keeping the iOS behavior intact.
//

import SwiftUI

extension View {
    /// Applies inline navigation-title display on iOS; no-op elsewhere.
    @ViewBuilder
    func inlineNavigationTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Disables autocapitalization on iOS; no-op elsewhere.
    @ViewBuilder
    func autocapitalizationDisabled() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
        #else
        self
        #endif
    }

    /// Sentence-cased autocapitalization on iOS; no-op elsewhere.
    @ViewBuilder
    func sentenceCapitalization() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.sentences)
        #else
        self
        #endif
    }

    /// Medium/large sheet detents on iOS; no-op where unsupported.
    @ViewBuilder
    func adaptiveSheetDetents() -> some View {
        #if os(iOS)
        self.presentationDetents([.medium, .large])
        #else
        self
        #endif
    }
}
