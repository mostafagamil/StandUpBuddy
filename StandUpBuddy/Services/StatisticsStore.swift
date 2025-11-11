//
//  StatisticsStore.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation

/// Persistent storage for user statistics using JSON file format.
///
/// ## Storage Location
/// `~/Library/Application Support/com.standupbuddy.StandUpBuddy/statistics.json`
///
/// ## Features
/// - JSON encoding with ISO8601 date format
/// - Pretty-printed output for debugging
/// - Automatic 90-day cleanup on load
/// - Atomic writes (prevents corruption on crash)
///
/// ## Usage Pattern
/// ```swift
/// let store = StatisticsStore()
/// var stats = store.load()
/// stats.updateTodayStats { $0.completedWorkCycles += 1 }
/// store.save(stats)
/// ```
///
/// ## File Format
/// ```json
/// {
///   "currentStreak": 5,
///   "lastUsedDate": "2025-11-11T00:00:00Z",
///   "dailyHistory": [...]
/// }
/// ```
class StatisticsStore {
    /// File path where statistics JSON is stored
    private let fileURL: URL

    /// Initialize the statistics store and create directory if needed.
    ///
    /// ## Directory Creation
    /// - Creates `~/Library/Application Support/com.standupbuddy.StandUpBuddy/` if missing
    /// - Uses intermediate directories to handle parent path creation
    /// - Silently ignores errors if directory already exists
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

        self.fileURL = appDir.appendingPathComponent("statistics.json")
    }

    func load() -> Statistics {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return Statistics()
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var stats = try decoder.decode(Statistics.self, from: data)

            // Cleanup old history on load
            stats.cleanupOldHistory()

            return stats
        } catch {
            print("Failed to load statistics: \(error.localizedDescription)")
            return Statistics()
        }
    }

    func save(_ statistics: Statistics) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(statistics)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Failed to save statistics: \(error.localizedDescription)")
        }
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
