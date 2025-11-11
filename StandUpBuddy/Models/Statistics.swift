//
//  Statistics.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation

/// Tracks daily progress metrics for a single day.
///
/// ## Purpose
/// Records all productivity metrics for one calendar day, normalized to start-of-day.
///
/// ## Tracked Metrics
/// - **Completed cycles**: Full work/break cycles finished
/// - **Focus time**: Total seconds spent working
/// - **Skipped breaks**: Times user chose to skip break
/// - **Manual breaks**: Times user started break early
///
/// ## Storage
/// Stored in Statistics.dailyHistory array, persisted to JSON file.
/// Retained for 90 days, then automatically cleaned up.
struct DailyStatistics: Codable, Equatable, Sendable {
    var date: Date                      // Date this statistics entry represents (normalized to start of day)
    var completedWorkCycles: Int        // Number of work cycles completed
    var completedBreakCycles: Int       // Number of break cycles completed
    var totalFocusTimeSeconds: Int      // Total seconds spent in work phase
    var skippedBreaks: Int              // Number of breaks skipped
    var manualBreaksStarted: Int        // Number of times user manually started break

    init(date: Date = Date.now) {
        self.date = Calendar.current.startOfDay(for: date)
        self.completedWorkCycles = 0
        self.completedBreakCycles = 0
        self.totalFocusTimeSeconds = 0
        self.skippedBreaks = 0
        self.manualBreaksStarted = 0
    }
}

/// Container for all user progress tracking: daily history, streaks, and summaries.
///
/// ## Features
/// - **90-day history**: Automatic cleanup of old data
/// - **Streak tracking**: Consecutive days with completed cycles
/// - **Weekly summaries**: Last 7 days aggregated totals
/// - **Persistence**: Saved to JSON file after every update
///
/// ## Usage
/// ```swift
/// var stats = statisticsStore.load()
/// stats.updateTodayStats { today in
///     today.completedWorkCycles += 1
/// }
/// stats.updateStreak()
/// statisticsStore.save(stats)
/// ```
///
/// ## Streak Logic
/// - Increments on consecutive days with completed cycles
/// - Resets to 1 if you skip a day
/// - Only counts days with at least one completed work cycle
struct Statistics: Codable, Equatable, Sendable {
    var currentStreak: Int              // Consecutive days with at least one completed cycle
    var lastUsedDate: Date?             // Last date the app recorded a completed cycle
    var dailyHistory: [DailyStatistics] // Historical data (keep last 90 days)

    init() {
        self.currentStreak = 0
        self.lastUsedDate = nil
        self.dailyHistory = []
    }

    // Helper to get or create today's statistics
    mutating func getTodayStats() -> DailyStatistics {
        let today = Calendar.current.startOfDay(for: Date.now)

        if let index = dailyHistory.firstIndex(where: {
            Calendar.current.isDate($0.date, inSameDayAs: today)
        }) {
            return dailyHistory[index]
        } else {
            let newStats = DailyStatistics(date: today)
            dailyHistory.append(newStats)
            return newStats
        }
    }

    // Helper to update today's statistics
    mutating func updateTodayStats(_ updater: (inout DailyStatistics) -> Void) {
        let today = Calendar.current.startOfDay(for: Date.now)

        if let index = dailyHistory.firstIndex(where: {
            Calendar.current.isDate($0.date, inSameDayAs: today)
        }) {
            updater(&dailyHistory[index])
        } else {
            var newStats = DailyStatistics(date: today)
            updater(&newStats)
            dailyHistory.append(newStats)
        }

        // Cleanup: Keep only last 90 days
        cleanupOldHistory()
    }

    // Remove entries older than 90 days
    mutating func cleanupOldHistory() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -90, to: Date.now)!
        dailyHistory.removeAll { $0.date < cutoffDate }
    }

    // Get weekly summary (last 7 days)
    func getWeeklySummary() -> (totalWorkCycles: Int, totalBreakCycles: Int, totalFocusMinutes: Int) {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date.now)!

        let weekData = dailyHistory.filter { $0.date >= sevenDaysAgo }

        let totalWork = weekData.reduce(0) { $0 + $1.completedWorkCycles }
        let totalBreak = weekData.reduce(0) { $0 + $1.completedBreakCycles }
        let totalFocusSeconds = weekData.reduce(0) { $0 + $1.totalFocusTimeSeconds }

        return (totalWork, totalBreak, totalFocusSeconds / 60)
    }

    // Update streak based on completed cycles
    mutating func updateStreak() {
        let today = Calendar.current.startOfDay(for: Date.now)

        guard let lastDate = lastUsedDate else {
            // First time using the app
            if let todayStats = dailyHistory.first(where: {
                Calendar.current.isDate($0.date, inSameDayAs: today)
            }), todayStats.completedWorkCycles > 0 {
                currentStreak = 1
                lastUsedDate = today
            }
            return
        }

        let daysSinceLastUse = Calendar.current.dateComponents([.day], from: lastDate, to: today).day ?? 0

        if daysSinceLastUse == 0 {
            // Same day, no change to streak
            return
        } else if daysSinceLastUse == 1 {
            // Consecutive day, increment streak
            currentStreak += 1
            lastUsedDate = today
        } else {
            // Missed days, reset streak
            currentStreak = 1
            lastUsedDate = today
        }
    }
}
