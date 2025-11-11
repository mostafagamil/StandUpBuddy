//
//  TimerService.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation
import Combine
import AppKit

/// Protocol defining the public interface for timer management.
/// Supports start/pause/resume, snoozing, break skipping, and statistics tracking.
protocol TimerServiceProtocol {
    /// Observable timer state published to UI components
    var state: CurrentValueSubject<AppState, Never> { get }

    /// Start a new work session from the beginning
    func start()

    /// Pause the current session, preserving remaining time
    func pause()

    /// Resume a paused session from where it was paused
    func resume()

    /// Reset to initial state and stop the timer
    func reset()

    /// Restart the current session from the beginning (work or break)
    func restartCurrentSession()

    /// Snooze for the specified number of minutes, preserving current phase state
    func snooze(minutes: Int)

    /// Skip the current break and immediately start a work session
    func skipBreak()

    /// Manually start a break during a work session
    func startBreakNow()

    /// Callback fired when statistics are updated
    var onStatisticsUpdated: (() -> Void)? { get set }
}

/// Core timer service managing work/break cycles, state persistence, and statistics tracking.
///
/// ## Architecture
/// - Uses a state machine with phases: work, break, paused, snoozed
/// - Persists state to disk for continuity across app restarts
/// - Handles system events: sleep/wake, clock changes
/// - Tracks statistics: completed cycles, streaks, focus time
///
/// ## State Management
/// - Uses Combine's CurrentValueSubject for reactive state updates
/// - Saves state to disk after every change via StateStore
/// - Restores state on init and adjusts for elapsed time
///
/// ## Timer Implementation
/// - Uses DispatchSourceTimer firing every 1 second
/// - Checks for phase completion on each tick
/// - Handles snooze end detection in tick loop
class TimerService: TimerServiceProtocol, ObservableObject {
    /// Published state observable by UI components via Combine
    let state = CurrentValueSubject<AppState, Never>(AppState())

    /// Internal 1-second dispatch timer for tracking phase progress
    private var timer: DispatchSourceTimer?

    /// Persistent storage for timer state across app restarts
    private let stateStore: StateStore

    /// User preferences (work/break durations, sound settings, etc.)
    private let settingsStore: SettingsStore

    /// Statistics tracking (completed cycles, streaks, focus time)
    private let statisticsStore: StatisticsStore

    // MARK: - Callbacks for side effects

    /// Called when a phase naturally completes: (oldPhase, newPhase)
    /// Used to trigger notifications and sounds
    var onPhaseEnd: ((Phase, Phase) -> Void)?

    /// Called every second while timer is ticking (for UI updates)
    var onTick: (() -> Void)?

    /// Called when statistics are updated (for UI refresh)
    var onStatisticsUpdated: (() -> Void)?

    /// Stores remaining time when paused (so resume can continue from same point)
    private var pausedRemainingSeconds: TimeInterval?

    /// Target date when snooze should end (used in tick() to detect completion)
    private var snoozeUntil: Date?

    /// Initializes the timer service and restores previous state from disk.
    ///
    /// - Parameters:
    ///   - stateStore: Persistent storage for timer state
    ///   - settingsStore: User preferences
    ///   - statisticsStore: Statistics tracking
    ///
    /// ## State Restoration
    /// - Loads saved state from disk if available
    /// - Adjusts for time elapsed while app was closed
    /// - Handles edge cases: clock changes, system sleep
    ///
    /// ## System Events
    /// - Observes sleep/wake to adjust for missed time
    /// - Observes clock changes to handle time zone or manual time adjustments
    init(stateStore: StateStore, settingsStore: SettingsStore, statisticsStore: StatisticsStore) {
        self.stateStore = stateStore
        self.settingsStore = settingsStore
        self.statisticsStore = statisticsStore

        // Restore state from previous session
        if let savedState = stateStore.load() {
            self.state.value = savedState
            // Adjust for time that passed while app was closed
            self.adjustForTimeElapsed()
        }

        // Subscribe to system sleep/wake events to handle Mac going to sleep
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        // Subscribe to system clock changes (time zone, manual time adjustment)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleClockChange),
            name: Notification.Name.NSSystemClockDidChange,
            object: nil
        )

        // Resume ticking if timer was running when app closed
        if state.value.isRunning {
            startTicking()
        }
    }

    deinit {
        timer?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    func start() {
        guard !state.value.isRunning else { return }

        var newState = state.value
        newState.isRunning = true
        newState.phase = .work
        newState.phaseStartAt = Date.now
        newState.phaseDuration = TimeInterval(settingsStore.settings.workMinutes * 60)

        state.value = newState
        stateStore.save(newState)

        pausedRemainingSeconds = nil
        snoozeUntil = nil

        startTicking()
    }

    func pause() {
        guard state.value.isRunning, state.value.phase != .paused else { return }

        // Calculate remaining seconds
        let elapsed = Date.now.timeIntervalSince(state.value.phaseStartAt)
        pausedRemainingSeconds = max(0, state.value.phaseDuration - elapsed)

        var newState = state.value
        newState.phase = .paused
        newState.isRunning = false

        state.value = newState
        stateStore.save(newState)

        stopTicking()
    }

    func resume() {
        guard !state.value.isRunning, state.value.phase == .paused else { return }

        // Restore with remaining time
        var newState = state.value
        newState.phase = pausedRemainingSeconds != nil ? (state.value.phase == .paused ? .work : state.value.phase) : .work
        newState.phaseStartAt = Date.now
        newState.phaseDuration = pausedRemainingSeconds ?? TimeInterval(settingsStore.settings.workMinutes * 60)
        newState.isRunning = true

        state.value = newState
        stateStore.save(newState)

        pausedRemainingSeconds = nil

        startTicking()
    }

    func reset() {
        stopTicking()

        var newState = AppState()
        newState.isRunning = false
        newState.phase = .work
        newState.phaseDuration = TimeInterval(settingsStore.settings.workMinutes * 60)

        state.value = newState
        stateStore.save(newState)

        pausedRemainingSeconds = nil
        snoozeUntil = nil
    }

    func restartCurrentSession() {
        let currentPhase = state.value.phase

        // Determine duration based on current phase
        let duration: TimeInterval
        switch currentPhase {
        case .work:
            duration = TimeInterval(settingsStore.settings.workMinutes * 60)
        case .break:
            duration = TimeInterval(settingsStore.settings.breakMinutes * 60)
        case .paused, .snoozed:
            // If paused or snoozed, restart as work
            duration = TimeInterval(settingsStore.settings.workMinutes * 60)
        }

        var newState = state.value
        newState.phase = currentPhase == .paused || currentPhase == .snoozed ? .work : currentPhase
        newState.phaseStartAt = Date.now
        newState.phaseDuration = duration
        newState.isRunning = true

        state.value = newState
        stateStore.save(newState)

        pausedRemainingSeconds = nil
        snoozeUntil = nil

        // Ensure timer is ticking
        if timer == nil {
            startTicking()
        }
    }

    /// Snooze the timer for the specified duration, preserving current state.
    ///
    /// - Parameter minutes: How long to snooze (typically 5, 10, 15, or 30 minutes)
    ///
    /// ## Behavior
    /// - Saves current phase (work/break) and remaining time
    /// - Enters snoozed state for the specified duration
    /// - After snooze ends, resumes exactly where you left off
    /// - Works during any phase (work, break, or even already paused)
    ///
    /// ## Implementation Details
    /// - Stores `preSnoozePhase` and `preSnoozeRemainingTime` in AppState
    /// - Timer continues ticking to detect when snooze ends
    /// - On snooze end (detected in `tick()`), restores saved state
    func snooze(minutes: Int) {
        let snoozeDate = Date.now.addingTimeInterval(TimeInterval(minutes * 60))
        snoozeUntil = snoozeDate

        // Calculate remaining time in current phase
        let remaining = remainingSeconds()

        var newState = state.value

        // Save current state to resume after snooze
        newState.preSnoozePhase = newState.phase
        newState.preSnoozeRemainingTime = remaining

        // Enter snoozed state
        newState.phase = .snoozed
        newState.phaseStartAt = Date.now
        newState.phaseDuration = TimeInterval(minutes * 60)

        state.value = newState
        stateStore.save(newState)

        // Keep ticking to handle snooze end
        if !state.value.isRunning {
            startTicking()
        }
    }

    /// Skip the current break and immediately start a work session.
    ///
    /// ## Behavior
    /// - Only works during break phase (silently ignores if called during work)
    /// - Tracks skipped break in statistics
    /// - Starts a fresh work session immediately
    /// - Does NOT trigger phase end notification (manual user action)
    func skipBreak() {
        guard state.value.phase == .break else { return }

        // Track that user skipped break
        var stats = statisticsStore.load()
        stats.updateTodayStats { today in
            today.skippedBreaks += 1
        }
        statisticsStore.save(stats)
        onStatisticsUpdated?()

        // Jump directly to work phase
        var newState = state.value
        newState.phase = .work
        newState.phaseStartAt = Date.now
        newState.phaseDuration = TimeInterval(settingsStore.settings.workMinutes * 60)

        state.value = newState
        stateStore.save(newState)
    }

    /// Manually start a break during a work session.
    ///
    /// ## Use Case
    /// User needs a break but work session hasn't completed yet.
    /// Example: User feels tired, wants to take a walk, or gets interrupted.
    ///
    /// ## Behavior
    /// - Only works during work phase (silently ignores if called during break)
    /// - Tracks elapsed work time as partial focus time
    /// - Increments manual breaks counter in statistics
    /// - Starts break immediately
    /// - Does NOT trigger phase end notification (manual user action)
    ///
    /// ## Statistics Impact
    /// - Elapsed work time is added to total focus time (partial credit)
    /// - Does NOT count as a completed work cycle
    /// - Tracks manual break for user insights
    func startBreakNow() {
        guard state.value.phase == .work else { return }

        // Track partial work time
        let elapsed = Date.now.timeIntervalSince(state.value.phaseStartAt)
        var stats = statisticsStore.load()
        stats.updateTodayStats { today in
            today.manualBreaksStarted += 1
            // Add elapsed time as partial focus time
            today.totalFocusTimeSeconds += Int(elapsed)
        }
        statisticsStore.save(stats)
        onStatisticsUpdated?()

        // Start break immediately
        var newState = state.value
        newState.phase = .break
        newState.phaseStartAt = Date.now
        newState.phaseDuration = TimeInterval(settingsStore.settings.breakMinutes * 60)

        state.value = newState
        stateStore.save(newState)

        // Don't trigger phase end callback - user manually started break
        // The sound/notification will be handled when break naturally ends
    }

    // MARK: - Private Methods

    /// Start the 1-second timer that drives the timer service.
    /// Uses DispatchSourceTimer for precise timing on the main queue.
    private func startTicking() {
        guard timer == nil else { return }

        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.main)
        timer.schedule(deadline: .now(), repeating: 1.0)
        timer.setEventHandler { [weak self] in
            self?.tick()
        }
        timer.resume()

        self.timer = timer
    }

    /// Stop the 1-second timer.
    private func stopTicking() {
        timer?.cancel()
        timer = nil
    }

    /// Called every second while timer is active. Handles both snooze end detection and normal phase progression.
    ///
    /// ## Execution Flow
    /// 1. Notify UI via `onTick` callback
    /// 2. If snoozed, check if snooze period ended
    ///    - If yes, restore pre-snooze state and resume
    /// 3. Otherwise, check if current phase completed
    ///    - If yes, trigger phase transition
    ///
    /// ## Snooze Resume Logic
    /// The snooze feature saves the pre-snooze phase and remaining time.
    /// When snooze ends, this method:
    /// - Restores the saved phase (work or break)
    /// - Restores the exact remaining time from when snooze was triggered
    /// - Clears pre-snooze state fields
    /// - Continues running automatically
    ///
    /// This ensures users resume exactly where they left off after snoozing.
    private func tick() {
        onTick?()

        // Check if snoozed and snooze ended
        if state.value.phase == .snoozed, let snoozeEnd = snoozeUntil, Date.now >= snoozeEnd {
            // Resume from snooze
            snoozeUntil = nil
            var newState = state.value

            // Restore pre-snooze state if available
            if let savedPhase = state.value.preSnoozePhase,
               let savedTime = state.value.preSnoozeRemainingTime {

                // If the saved phase was work or break, resume with remaining time
                if savedPhase == .work || savedPhase == .break {
                    newState.phase = savedPhase
                    newState.phaseDuration = savedTime
                } else {
                    // If snoozed from end of phase (notification), start next phase
                    let nextPhase: Phase = savedPhase == .work ? .break : .work
                    let duration = nextPhase == .work
                        ? TimeInterval(settingsStore.settings.workMinutes * 60)
                        : TimeInterval(settingsStore.settings.breakMinutes * 60)

                    newState.phase = nextPhase
                    newState.phaseDuration = duration
                }

                // Clear saved state
                newState.preSnoozePhase = nil
                newState.preSnoozeRemainingTime = nil
            } else {
                // Fallback: start fresh work phase
                newState.phase = .work
                newState.phaseDuration = TimeInterval(settingsStore.settings.workMinutes * 60)
            }

            newState.phaseStartAt = Date.now
            newState.isRunning = true

            state.value = newState
            stateStore.save(newState)
            return
        }

        // Normal phase tick: check if current phase completed
        let elapsed = Date.now.timeIntervalSince(state.value.phaseStartAt)
        let remaining = state.value.phaseDuration - elapsed

        if remaining <= 0 {
            handlePhaseEnd()
        }
    }

    /// Handle automatic phase transitions when work or break completes.
    ///
    /// ## Behavior
    /// - Work completes → Transition to break, track statistics, trigger notification
    /// - Break completes → Transition to work, track statistics, trigger notification
    /// - Calls `onPhaseEnd` callback which triggers notifications and sounds
    ///
    /// ## Statistics
    /// - Completed work cycles count toward streak
    /// - Focus time is added to daily totals
    /// - Break cycles are tracked separately
    private func handlePhaseEnd() {
        let oldPhase = state.value.phase

        var newState = state.value
        let newPhase: Phase
        let duration: TimeInterval

        switch oldPhase {
        case .work:
            // Work phase completed naturally
            trackCompletedWorkCycle()
            newPhase = .break
            duration = TimeInterval(settingsStore.settings.breakMinutes * 60)
        case .break:
            // Break phase completed naturally
            trackCompletedBreakCycle()
            newPhase = .work
            duration = TimeInterval(settingsStore.settings.workMinutes * 60)
        case .paused, .snoozed:
            return // Should not happen
        }

        newState.phase = newPhase
        newState.phaseStartAt = Date.now
        newState.phaseDuration = duration

        state.value = newState
        stateStore.save(newState)

        onPhaseEnd?(oldPhase, newPhase)
    }

    // MARK: - Statistics Tracking

    /// Track completion of a full work cycle.
    ///
    /// ## Updates
    /// - Increments completed work cycles counter
    /// - Adds full work duration to total focus time
    /// - Updates daily streak (consecutive days with at least one completed cycle)
    /// - Notifies observers via `onStatisticsUpdated` callback
    private func trackCompletedWorkCycle() {
        var stats = statisticsStore.load()

        // Record completed work cycle
        stats.updateTodayStats { today in
            today.completedWorkCycles += 1
            // Add the actual duration spent working
            today.totalFocusTimeSeconds += Int(state.value.phaseDuration)
        }

        // Update streak
        stats.updateStreak()

        statisticsStore.save(stats)
        onStatisticsUpdated?()
    }

    /// Track completion of a full break cycle.
    ///
    /// ## Updates
    /// - Increments completed break cycles counter
    /// - Notifies observers via `onStatisticsUpdated` callback
    private func trackCompletedBreakCycle() {
        var stats = statisticsStore.load()

        stats.updateTodayStats { today in
            today.completedBreakCycles += 1
        }

        statisticsStore.save(stats)
        onStatisticsUpdated?()
    }

    /// Adjust timer state for time that elapsed while app was closed or Mac was asleep.
    ///
    /// ## Edge Cases Handled
    /// 1. **Clock went backwards** (time zone change, manual adjustment)
    ///    - Reset phase start time to now, continue with remaining duration
    /// 2. **Phase should have ended** (app was closed/sleeping past phase completion)
    ///    - Immediately trigger phase transition
    /// 3. **Normal elapsed time**
    ///    - No adjustment needed, phase continues normally
    ///
    /// Called by:
    /// - `init()` during app startup (restoring saved state)
    /// - `handleWake()` when Mac wakes from sleep
    /// - `handleClockChange()` when system clock changes
    private func adjustForTimeElapsed() {
        let elapsed = Date.now.timeIntervalSince(state.value.phaseStartAt)

        if elapsed < 0 {
            // Clock went backwards - reset to start of current phase
            var newState = state.value
            newState.phaseStartAt = Date.now
            state.value = newState
            stateStore.save(newState)
        } else if elapsed >= state.value.phaseDuration {
            // Phase should have ended - trigger transition
            handlePhaseEnd()
        }
    }

    @objc private func handleWake() {
        adjustForTimeElapsed()
    }

    @objc private func handleClockChange() {
        adjustForTimeElapsed()
    }

    // MARK: - Helpers

    func remainingSeconds() -> TimeInterval {
        if state.value.phase == .paused {
            return pausedRemainingSeconds ?? 0
        }

        let elapsed = Date.now.timeIntervalSince(state.value.phaseStartAt)
        return max(0, state.value.phaseDuration - elapsed)
    }
}
