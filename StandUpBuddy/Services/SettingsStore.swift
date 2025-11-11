//
//  SettingsStore.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation
import Combine

/// Reactive store for user preferences using UserDefaults persistence.
///
/// ## Features
/// - ObservableObject conformance for SwiftUI integration
/// - Automatic persistence via @Published didSet
/// - JSON encoding for complex struct storage
///
/// ## Usage
/// ```swift
/// @ObservedObject var settingsStore: SettingsStore
/// settingsStore.settings.workMinutes = 30  // Auto-saves
/// ```
///
/// ## Storage
/// UserDefaults key: `com.standupbuddy.settings`
/// Format: JSON-encoded Settings struct
class SettingsStore: ObservableObject {
    private static let settingsKey = "com.standupbuddy.settings"

    @Published var settings: Settings {
        didSet {
            save()
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.settingsKey),
           let decoded = try? JSONDecoder().decode(Settings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = Settings()
        }
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: Self.settingsKey)
        }
    }

    func reset() {
        settings = Settings()
    }
}
