//
//  Settings.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation

/// User preferences for timer behavior, sounds, and notifications.
///
/// ## Configuration Options
/// - **Timer durations**: Work and break intervals (in minutes)
/// - **Sounds**: Audio files for work/break end notifications
/// - **Behavior**: Notifications, focus mode, launch at login
///
/// ## Defaults
/// - Work: 25 minutes (Pomodoro standard)
/// - Break: 5 minutes
/// - Notifications: Enabled
/// - Focus mode respect: Enabled
/// - Start at login: Disabled
///
/// ## Persistence
/// Stored in UserDefaults at key `com.standupbuddy.settings`
/// Automatically saves via SettingsStore's didSet observer.
struct Settings: Codable, Equatable, Sendable {
    var workMinutes: Int = 25
    var breakMinutes: Int = 5
    var startAtLogin: Bool = false
    var notificationsEnabled: Bool = true
    var respectFocusMode: Bool = true
    var workEndSound: String = "Chime"
    var breakEndSound: String = "Soft"
}
