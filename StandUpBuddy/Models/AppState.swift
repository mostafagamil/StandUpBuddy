//
//  AppState.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation

/// Timer phase states in the state machine.
///
/// ## Phases
/// - **work**: Active work session
/// - **break**: Active break session
/// - **paused**: Timer temporarily stopped by user
/// - **snoozed**: Delayed notification, will auto-resume
enum Phase: String, Codable, Sendable {
    case work
    case `break`
    case paused
    case snoozed
}

/// Timer state persisted across app restarts.
///
/// ## Core Fields
/// - **phase**: Current state (work/break/paused/snoozed)
/// - **phaseStartAt**: When current phase began (for elapsed time calculation)
/// - **phaseDuration**: How long phase should last (in seconds)
/// - **isRunning**: Whether timer is actively ticking
///
/// ## Snooze State Preservation
/// - **preSnoozePhase**: Phase before snooze (to restore after)
/// - **preSnoozeRemainingTime**: Time left before snooze (to restore after)
///
/// These fields enable resuming exactly where you left off after snooze ends.
///
/// ## Persistence
/// Saved to: `~/Library/Application Support/com.standupbuddy.StandUpBuddy/state.json`
/// Encoded as JSON with ISO8601 dates.
struct AppState: Codable, Equatable, Sendable {
    var phase: Phase = .work
    var phaseStartAt: Date = .now
    var phaseDuration: TimeInterval = 25 * 60
    var isRunning: Bool = true

    // State to resume after snooze ends
    var preSnoozePhase: Phase? = nil
    var preSnoozeRemainingTime: TimeInterval? = nil
}
