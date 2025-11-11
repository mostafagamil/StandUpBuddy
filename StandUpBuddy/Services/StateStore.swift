//
//  StateStore.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation

/// File-based persistence for timer state across app restarts.
///
/// ## Purpose
/// Saves and loads AppState to enable seamless continuity:
/// - Timer continues from where it left off after app restart
/// - Phase and remaining time preserved
/// - Snooze state maintained
///
/// ## Storage
/// Location: `~/Library/Application Support/com.standupbuddy.StandUpBuddy/state.json`
/// Format: JSON with ISO8601 date encoding
///
/// ## Why File-Based (not UserDefaults)?
/// - Supports complex Date fields with precise encoding
/// - Explicit control over serialization format
/// - Easy to inspect during development
class StateStore {
    private let fileURL: URL

    init() {
        let supportDir = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        let appDir = supportDir.appendingPathComponent("StandUpBuddy", isDirectory: true)

        // Create directory if it doesn't exist
        try? FileManager.default.createDirectory(
            at: appDir,
            withIntermediateDirectories: true,
            attributes: nil
        )

        self.fileURL = appDir.appendingPathComponent("state.json")
    }

    func load() -> AppState? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let state = try JSONDecoder().decode(AppState.self, from: data)
            return state
        } catch {
            print("Failed to load state: \(error.localizedDescription)")
            return nil
        }
    }

    func save(_ state: AppState) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(state)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Failed to save state: \(error.localizedDescription)")
        }
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
