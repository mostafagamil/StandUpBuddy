//
//  StatisticsStoreTests.swift
//  StandUpBuddyTests
//
//  Created on November 8, 2025.
//

import XCTest
@testable import StandUpBuddy

final class StatisticsStoreTests: XCTestCase {
    var statisticsStore: StatisticsStore!

    override func setUp() {
        super.setUp()
        statisticsStore = StatisticsStore()
        statisticsStore.delete()
    }

    override func tearDown() {
        statisticsStore.delete()
        statisticsStore = nil
        super.tearDown()
    }

    // MARK: - Basic Save/Load Tests

    func testLoadNonexistent() {
        let stats = statisticsStore.load()

        XCTAssertEqual(stats.currentStreak, 0)
        XCTAssertNil(stats.lastUsedDate)
        XCTAssertTrue(stats.dailyHistory.isEmpty)
    }

    func testSaveAndLoad() {
        var stats = Statistics()
        stats.currentStreak = 5
        stats.lastUsedDate = Date.now

        statisticsStore.save(stats)

        let loaded = statisticsStore.load()
        XCTAssertEqual(loaded.currentStreak, 5)
        XCTAssertNotNil(loaded.lastUsedDate)
    }

    func testDelete() {
        var stats = Statistics()
        stats.currentStreak = 10

        statisticsStore.save(stats)
        XCTAssertEqual(statisticsStore.load().currentStreak, 10)

        statisticsStore.delete()
        let loaded = statisticsStore.load()
        XCTAssertEqual(loaded.currentStreak, 0)
    }

    // MARK: - Daily Statistics Tests

    func testUpdateTodayStats() {
        var stats = Statistics()

        stats.updateTodayStats { today in
            today.completedWorkCycles = 3
            today.totalFocusTimeSeconds = 4500
        }

        let todayStats = stats.getTodayStats()
        XCTAssertEqual(todayStats.completedWorkCycles, 3)
        XCTAssertEqual(todayStats.totalFocusTimeSeconds, 4500)
    }

    func testMultipleUpdatesToday() {
        var stats = Statistics()

        stats.updateTodayStats { today in
            today.completedWorkCycles += 1
        }

        stats.updateTodayStats { today in
            today.completedWorkCycles += 1
        }

        let todayStats = stats.getTodayStats()
        XCTAssertEqual(todayStats.completedWorkCycles, 2)
    }

    func testDailyStatisticsDate() {
        let dailyStats = DailyStatistics()
        let today = Calendar.current.startOfDay(for: Date.now)

        XCTAssertTrue(Calendar.current.isDate(dailyStats.date, inSameDayAs: today))
    }

    // MARK: - Streak Calculation Tests

    func testStreakInitialState() {
        var stats = Statistics()

        stats.updateTodayStats { today in
            today.completedWorkCycles = 1
        }

        stats.updateStreak()

        XCTAssertEqual(stats.currentStreak, 1)
        XCTAssertNotNil(stats.lastUsedDate)
    }

    func testStreakSameDay() {
        var stats = Statistics()

        stats.updateTodayStats { today in
            today.completedWorkCycles = 1
        }
        stats.updateStreak()

        let initialStreak = stats.currentStreak

        stats.updateTodayStats { today in
            today.completedWorkCycles += 1
        }
        stats.updateStreak()

        // Streak shouldn't change on same day
        XCTAssertEqual(stats.currentStreak, initialStreak)
    }

    func testStreakConsecutiveDays() {
        var stats = Statistics()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date.now)!

        // Simulate yesterday's activity
        stats.dailyHistory.append(DailyStatistics(date: yesterday))
        stats.dailyHistory[0].completedWorkCycles = 2
        stats.lastUsedDate = Calendar.current.startOfDay(for: yesterday)
        stats.currentStreak = 1

        // Today's activity
        stats.updateTodayStats { today in
            today.completedWorkCycles = 1
        }
        stats.updateStreak()

        // Streak should increment
        XCTAssertEqual(stats.currentStreak, 2)
    }

    func testStreakReset() {
        var stats = Statistics()
        let threeDaysAgo = Calendar.current.date(byAdding: .day, value: -3, to: Date.now)!

        // Simulate activity 3 days ago
        stats.lastUsedDate = Calendar.current.startOfDay(for: threeDaysAgo)
        stats.currentStreak = 5

        // Today's activity
        stats.updateTodayStats { today in
            today.completedWorkCycles = 1
        }
        stats.updateStreak()

        // Streak should reset to 1
        XCTAssertEqual(stats.currentStreak, 1)
    }

    // MARK: - Weekly Summary Tests

    func testWeeklySummaryEmpty() {
        let stats = Statistics()
        let weekly = stats.getWeeklySummary()

        XCTAssertEqual(weekly.totalWorkCycles, 0)
        XCTAssertEqual(weekly.totalBreakCycles, 0)
        XCTAssertEqual(weekly.totalFocusMinutes, 0)
    }

    func testWeeklySummaryWithData() {
        var stats = Statistics()

        // Add today's data
        stats.updateTodayStats { today in
            today.completedWorkCycles = 3
            today.completedBreakCycles = 2
            today.totalFocusTimeSeconds = 3600 // 1 hour
        }

        // Add data from 2 days ago
        let twoDaysAgo = Calendar.current.date(byAdding: .day, value: -2, to: Date.now)!
        var oldStats = DailyStatistics(date: twoDaysAgo)
        oldStats.completedWorkCycles = 2
        oldStats.completedBreakCycles = 1
        oldStats.totalFocusTimeSeconds = 1800 // 30 minutes
        stats.dailyHistory.append(oldStats)

        let weekly = stats.getWeeklySummary()

        XCTAssertEqual(weekly.totalWorkCycles, 5)
        XCTAssertEqual(weekly.totalBreakCycles, 3)
        XCTAssertEqual(weekly.totalFocusMinutes, 90) // 1.5 hours
    }

    func testWeeklySummaryExcludesOldData() {
        var stats = Statistics()

        // Add data from 10 days ago (should not be included)
        let tenDaysAgo = Calendar.current.date(byAdding: .day, value: -10, to: Date.now)!
        var oldStats = DailyStatistics(date: tenDaysAgo)
        oldStats.completedWorkCycles = 100
        stats.dailyHistory.append(oldStats)

        // Add today's data
        stats.updateTodayStats { today in
            today.completedWorkCycles = 2
        }

        let weekly = stats.getWeeklySummary()

        XCTAssertEqual(weekly.totalWorkCycles, 2)
    }

    // MARK: - History Cleanup Tests

    func testCleanupOldHistory() {
        var stats = Statistics()

        // Add data from 100 days ago
        let oldDate = Calendar.current.date(byAdding: .day, value: -100, to: Date.now)!
        var oldStats = DailyStatistics(date: oldDate)
        oldStats.completedWorkCycles = 1
        stats.dailyHistory.append(oldStats)

        // Add today's data
        stats.updateTodayStats { today in
            today.completedWorkCycles = 1
        }

        // Cleanup is called automatically in updateTodayStats
        XCTAssertEqual(stats.dailyHistory.count, 1)

        let remainingDate = stats.dailyHistory[0].date
        XCTAssertTrue(Calendar.current.isDate(remainingDate, inSameDayAs: Date.now))
    }

    func testCleanupKeepsRecent() {
        var stats = Statistics()

        // Add data from 89 days ago (should be kept)
        let recentDate = Calendar.current.date(byAdding: .day, value: -89, to: Date.now)!
        var recentStats = DailyStatistics(date: recentDate)
        recentStats.completedWorkCycles = 1
        stats.dailyHistory.append(recentStats)

        stats.cleanupOldHistory()

        XCTAssertEqual(stats.dailyHistory.count, 1)
    }

    // MARK: - Persistence Tests

    func testStatisticsPersistence() {
        var stats = Statistics()

        stats.updateTodayStats { today in
            today.completedWorkCycles = 5
            today.skippedBreaks = 2
        }
        stats.currentStreak = 7

        statisticsStore.save(stats)

        let loaded = statisticsStore.load()

        XCTAssertEqual(loaded.currentStreak, 7)
        let todayStats = loaded.getTodayStats()
        XCTAssertEqual(todayStats.completedWorkCycles, 5)
        XCTAssertEqual(todayStats.skippedBreaks, 2)
    }

    // MARK: - Edge Cases

    func testMultipleDaysInHistory() {
        var stats = Statistics()

        // Add 7 days of data
        for daysAgo in 0..<7 {
            let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date.now)!
            var dailyStats = DailyStatistics(date: date)
            dailyStats.completedWorkCycles = daysAgo + 1
            stats.dailyHistory.append(dailyStats)
        }

        XCTAssertEqual(stats.dailyHistory.count, 7)

        let weekly = stats.getWeeklySummary()
        // Sum of 1+2+3+4+5+6+7 = 28
        XCTAssertEqual(weekly.totalWorkCycles, 28)
    }

    func testZeroValues() {
        var stats = Statistics()

        stats.updateTodayStats { today in
            // Leave everything at 0
        }

        let todayStats = stats.getTodayStats()
        XCTAssertEqual(todayStats.completedWorkCycles, 0)
        XCTAssertEqual(todayStats.completedBreakCycles, 0)
        XCTAssertEqual(todayStats.totalFocusTimeSeconds, 0)
    }
}
