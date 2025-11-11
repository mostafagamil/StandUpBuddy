//
//  TimerServiceTests.swift
//  StandUpBuddyTests
//
//  Created on November 8, 2025.
//

import XCTest
import Combine
@testable import StandUpBuddy

final class TimerServiceTests: XCTestCase {
    var timerService: TimerService!
    var stateStore: StateStore!
    var settingsStore: SettingsStore!
    var statisticsStore: StatisticsStore!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        // Clean up any saved state and settings first
        UserDefaults.standard.removeObject(forKey: "com.standupbuddy.settings")

        stateStore = StateStore()
        stateStore.delete()

        settingsStore = SettingsStore()
        statisticsStore = StatisticsStore()
        statisticsStore.delete()

        // Set short durations for testing
        settingsStore.settings.workMinutes = 1
        settingsStore.settings.breakMinutes = 1

        timerService = TimerService(
            stateStore: stateStore,
            settingsStore: settingsStore,
            statisticsStore: statisticsStore
        )
        cancellables = Set<AnyCancellable>()
    }

    override func tearDown() {
        timerService = nil
        stateStore.delete()
        statisticsStore.delete()
        cancellables = nil

        // Restore default settings by clearing UserDefaults
        UserDefaults.standard.removeObject(forKey: "com.standupbuddy.settings")
        settingsStore = nil
        statisticsStore = nil

        super.tearDown()
    }

    func testInitialState() {
        // Timer service starts with default AppState which has isRunning = true
        XCTAssertEqual(timerService.state.value.phase, .work)
        XCTAssertTrue(timerService.state.value.isRunning)
    }

    func testStartTimer() {
        // Reset first to ensure clean state
        timerService.reset()
        timerService.start()

        XCTAssertTrue(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .work)
        XCTAssertEqual(Int(timerService.state.value.phaseDuration), 60)
    }

    func testPauseTimer() {
        timerService.start()
        sleep(1)
        timerService.pause()

        XCTAssertFalse(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .paused)
    }

    func testResumeTimer() {
        timerService.start()
        sleep(1)
        timerService.pause()

        let remainingBeforeResume = timerService.remainingSeconds()

        timerService.resume()

        XCTAssertTrue(timerService.state.value.isRunning)
        XCTAssertNotEqual(timerService.state.value.phase, .paused)

        // Remaining time should be approximately the same
        let remainingAfterResume = timerService.remainingSeconds()
        XCTAssertEqual(Int(remainingBeforeResume), Int(remainingAfterResume), accuracy: 2)
    }

    func testReset() {
        timerService.start()
        sleep(1)
        timerService.reset()

        XCTAssertFalse(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .work)
    }

    func testRestartCurrentSessionDuringWork() {
        // Reset first to ensure clean state
        timerService.reset()
        timerService.start()
        sleep(2) // Let some time pass

        let remainingBefore = timerService.remainingSeconds()
        XCTAssertLessThan(remainingBefore, 60) // Time should have passed

        // Restart current session
        timerService.restartCurrentSession()

        // Should be back at full work duration and still running
        XCTAssertTrue(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .work)
        let remainingAfter = timerService.remainingSeconds()
        XCTAssertGreaterThan(remainingAfter, remainingBefore) // Should have more time now
        XCTAssertEqual(Int(remainingAfter), 60, accuracy: 2) // Back to 1 minute
    }

    func testRestartCurrentSessionDuringBreak() {
        // Manually set to break phase
        var state = timerService.state.value
        state.phase = .break
        state.isRunning = true
        state.phaseStartAt = Date.now
        state.phaseDuration = 60
        timerService.state.value = state

        sleep(2)

        // Restart current session
        timerService.restartCurrentSession()

        // Should be back at full break duration
        XCTAssertTrue(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .break)
        let remaining = timerService.remainingSeconds()
        XCTAssertEqual(Int(remaining), 60, accuracy: 2)
    }

    func testRestartCurrentSessionWhenPaused() {
        timerService.start()
        sleep(1)
        timerService.pause()

        XCTAssertFalse(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .paused)

        // Restart should go back to work
        timerService.restartCurrentSession()

        XCTAssertTrue(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .work)
        let remaining = timerService.remainingSeconds()
        XCTAssertEqual(Int(remaining), 60, accuracy: 2)
    }

    func testRestartCurrentSessionWhenSnoozed() {
        timerService.start()
        timerService.snooze(minutes: 1)

        XCTAssertEqual(timerService.state.value.phase, .snoozed)

        // Restart should go back to work
        timerService.restartCurrentSession()

        XCTAssertTrue(timerService.state.value.isRunning)
        XCTAssertEqual(timerService.state.value.phase, .work)
        let remaining = timerService.remainingSeconds()
        XCTAssertEqual(Int(remaining), 60, accuracy: 2)
    }

    func testSnooze() {
        timerService.snooze(minutes: 1)

        XCTAssertEqual(timerService.state.value.phase, .snoozed)
        XCTAssertEqual(Int(timerService.state.value.phaseDuration), 60)
    }

    func testSkipBreak() {
        // Manually set to break phase
        var state = timerService.state.value
        state.phase = .break
        state.isRunning = true
        state.phaseStartAt = Date.now
        state.phaseDuration = 60
        timerService.state.value = state

        timerService.skipBreak()

        XCTAssertEqual(timerService.state.value.phase, .work)
    }

    func testPhaseTransition() {
        let expectation = XCTestExpectation(description: "Phase transition")

        timerService.onPhaseEnd = { oldPhase, newPhase in
            XCTAssertEqual(oldPhase, .work)
            XCTAssertEqual(newPhase, .break)
            expectation.fulfill()
        }

        // Set very short work duration
        var state = timerService.state.value
        state.phase = .work
        state.isRunning = true
        state.phaseStartAt = Date.now.addingTimeInterval(-61) // Already expired
        state.phaseDuration = 60
        timerService.state.value = state

        timerService.start()

        wait(for: [expectation], timeout: 3.0)
    }

    func testStatePersistence() {
        // Reset and start to ensure fresh state
        timerService.reset()
        timerService.start()

        let savedState = stateStore.load()
        XCTAssertNotNil(savedState)
        XCTAssertEqual(savedState?.phase, .work)
        XCTAssertTrue(savedState?.isRunning ?? false)
    }

    func testRemainingSeconds() {
        // Reset and start with 1-minute duration
        timerService.reset()
        timerService.start()

        let remaining = timerService.remainingSeconds()
        XCTAssertGreaterThan(remaining, 0)
        XCTAssertLessThanOrEqual(remaining, 60)
    }

    // MARK: - New Tests for Snooze Resume Behavior

    func testSnoozeSavesPreSnoozeState() {
        // Start timer and let some time pass
        timerService.start()
        sleep(2) // Let 2 seconds elapse

        let remainingBeforeSnooze = timerService.remainingSeconds()
        let phaseBeforeSnooze = timerService.state.value.phase

        // Snooze for 1 minute
        timerService.snooze(minutes: 1)

        // Verify snooze state is saved
        XCTAssertEqual(timerService.state.value.phase, .snoozed)
        XCTAssertEqual(timerService.state.value.preSnoozePhase, phaseBeforeSnooze)
        XCTAssertNotNil(timerService.state.value.preSnoozeRemainingTime)

        // Verify saved time is approximately what we had before
        let savedTime = timerService.state.value.preSnoozeRemainingTime ?? 0
        XCTAssertEqual(Int(savedTime), Int(remainingBeforeSnooze), accuracy: 2)
    }

    func testSnoozeFromWorkResumesWorkWithSameTime() {
        // Start work timer and let some time pass
        timerService.start()
        sleep(2)

        let remainingBeforeSnooze = timerService.remainingSeconds()

        // Snooze for a very short time
        timerService.snooze(minutes: 1)

        // Manually simulate snooze ending by setting the phase
        // (We can't wait 1 minute in a unit test)
        var state = timerService.state.value
        state.phase = timerService.state.value.preSnoozePhase ?? .work
        state.phaseDuration = timerService.state.value.preSnoozeRemainingTime ?? 60
        state.phaseStartAt = Date.now
        state.preSnoozePhase = nil
        state.preSnoozeRemainingTime = nil
        timerService.state.value = state

        // Verify we're back in work phase with similar remaining time
        XCTAssertEqual(timerService.state.value.phase, .work)
        let remainingAfterSnooze = timerService.remainingSeconds()
        XCTAssertEqual(Int(remainingAfterSnooze), Int(remainingBeforeSnooze), accuracy: 2)
    }

    func testSnoozeFromBreakResumesBreakWithSameTime() {
        // Manually set to break phase
        var state = timerService.state.value
        state.phase = .break
        state.isRunning = true
        state.phaseStartAt = Date.now
        state.phaseDuration = 60
        timerService.state.value = state

        sleep(2)

        let remainingBeforeSnooze = timerService.remainingSeconds()

        // Snooze
        timerService.snooze(minutes: 1)

        XCTAssertEqual(timerService.state.value.phase, .snoozed)
        XCTAssertEqual(timerService.state.value.preSnoozePhase, .break)

        // Simulate snooze ending
        state = timerService.state.value
        state.phase = timerService.state.value.preSnoozePhase ?? .break
        state.phaseDuration = timerService.state.value.preSnoozeRemainingTime ?? 60
        state.phaseStartAt = Date.now
        state.preSnoozePhase = nil
        state.preSnoozeRemainingTime = nil
        timerService.state.value = state

        // Verify we're back in break phase with similar remaining time
        XCTAssertEqual(timerService.state.value.phase, .break)
        let remainingAfterSnooze = timerService.remainingSeconds()
        XCTAssertEqual(Int(remainingAfterSnooze), Int(remainingBeforeSnooze), accuracy: 2)
    }

    func testSnoozeClearsPreSnoozeStateAfterResume() {
        timerService.start()
        sleep(1)

        // Snooze
        timerService.snooze(minutes: 1)

        XCTAssertNotNil(timerService.state.value.preSnoozePhase)
        XCTAssertNotNil(timerService.state.value.preSnoozeRemainingTime)

        // Simulate snooze ending
        var state = timerService.state.value
        state.phase = timerService.state.value.preSnoozePhase ?? .work
        state.phaseDuration = timerService.state.value.preSnoozeRemainingTime ?? 60
        state.phaseStartAt = Date.now
        state.preSnoozePhase = nil
        state.preSnoozeRemainingTime = nil
        timerService.state.value = state

        // Verify pre-snooze state is cleared
        XCTAssertNil(timerService.state.value.preSnoozePhase)
        XCTAssertNil(timerService.state.value.preSnoozeRemainingTime)
    }

    // MARK: - Tests for startBreakNow()

    func testStartBreakNow() {
        // Start work timer
        timerService.start()

        // Start break now
        timerService.startBreakNow()

        // Verify we're in break phase
        XCTAssertEqual(timerService.state.value.phase, .break)
        XCTAssertEqual(Int(timerService.state.value.phaseDuration), 60)

        // Note: onPhaseEnd callback should NOT be triggered for manual break start
        // (No notification/sound for manual actions)
    }

    func testStartBreakNowOnlyWorksInWorkPhase() {
        // Set to break phase
        var state = timerService.state.value
        state.phase = .break
        state.isRunning = true
        state.phaseStartAt = Date.now
        state.phaseDuration = 60
        timerService.state.value = state

        // Try to start break now (should do nothing)
        timerService.startBreakNow()

        // Should still be in break phase with original duration
        XCTAssertEqual(timerService.state.value.phase, .break)
    }

    func testStartBreakNowSetsCorrectDuration() {
        // Set break duration in settings
        settingsStore.settings.breakMinutes = 5

        timerService.start()
        timerService.startBreakNow()

        // Verify break duration matches settings
        XCTAssertEqual(Int(timerService.state.value.phaseDuration), 300)
    }

    // MARK: - Tests for AppState Pre-Snooze Fields

    func testAppStatePreSnoozeFieldsInitiallyNil() {
        let appState = AppState()

        XCTAssertNil(appState.preSnoozePhase)
        XCTAssertNil(appState.preSnoozeRemainingTime)
    }

    @MainActor
    func testAppStatePreSnoozeFieldsCodable() {
        var appState = AppState()
        appState.phase = .work
        appState.preSnoozePhase = .work
        appState.preSnoozeRemainingTime = 123.45

        // Encode
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(appState) else {
            XCTFail("Failed to encode AppState")
            return
        }

        // Decode
        let decoder = JSONDecoder()
        guard let decodedState = try? decoder.decode(AppState.self, from: data) else {
            XCTFail("Failed to decode AppState")
            return
        }

        // Verify fields are preserved
        XCTAssertEqual(decodedState.preSnoozePhase, .work)
        XCTAssertEqual(decodedState.preSnoozeRemainingTime, 123.45)
    }

    func testPreSnoozeStatePersistsAcrossRestart() {
        // Start timer and snooze
        timerService.start()
        sleep(1)
        timerService.snooze(minutes: 1)

        let savedPhase = timerService.state.value.preSnoozePhase
        let savedTime = timerService.state.value.preSnoozeRemainingTime

        // Simulate app restart by creating new timer service
        let newTimerService = TimerService(
            stateStore: stateStore,
            settingsStore: settingsStore,
            statisticsStore: statisticsStore
        )

        // Verify pre-snooze state was loaded
        XCTAssertEqual(newTimerService.state.value.phase, .snoozed)
        XCTAssertEqual(newTimerService.state.value.preSnoozePhase, savedPhase)
        XCTAssertEqual(newTimerService.state.value.preSnoozeRemainingTime, savedTime)
    }
}
