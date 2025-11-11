//
//  StatusItemController.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import AppKit
import SwiftUI
import Combine

/// Controls the macOS menu bar item and dropdown menu for StandUp Buddy.
///
/// ## Responsibilities
/// - Displays timer status in menu bar (icon + time remaining)
/// - Creates and manages dynamic dropdown menu
/// - Handles user actions (pause, snooze, start break, etc.)
/// - Updates display reactively via Combine subscriptions
///
/// ## Menu Structure
/// - **Status line**: Current phase and remaining time (non-clickable)
/// - **Pause/Resume/Start**: Toggle timer running state
/// - **Start Break Now**: Manual break trigger (work phase only)
/// - **Snooze**: Submenu with 5/10/15/30 minute options
/// - **Restart Current Session**: Reset current phase to full duration
/// - **Preferences**: Opens settings window
/// - **Quit**: Terminates application
///
/// ## UI Updates
/// - Title updates every second via `timerService.onTick` callback
/// - State changes propagate via Combine `timerService.state` publisher
/// - Menu is rebuilt fresh on each click for dynamic content
class StatusItemController {
    /// The NSStatusItem representing the menu bar icon/button
    private var statusItem: NSStatusItem?

    /// Combine subscriptions for timer state updates
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Service Dependencies

    private let timerService: TimerService
    private let settingsStore: SettingsStore
    private let soundService: SoundService
    private let notificationService: NotificationService
    private let loginItemService: LoginItemService

    /// Callback to open preferences window (set by AppDelegate)
    var onOpenPreferences: (() -> Void)?

    /// Initialize the status item controller with required services.
    ///
    /// - Parameters:
    ///   - timerService: Core timer logic
    ///   - settingsStore: User preferences
    ///   - soundService: Audio playback
    ///   - notificationService: macOS notifications
    ///   - loginItemService: Launch at login management
    init(
        timerService: TimerService,
        settingsStore: SettingsStore,
        soundService: SoundService,
        notificationService: NotificationService,
        loginItemService: LoginItemService
    ) {
        self.timerService = timerService
        self.settingsStore = settingsStore
        self.soundService = soundService
        self.notificationService = notificationService
        self.loginItemService = loginItemService

        setupStatusItem()
        observeTimerUpdates()
    }

    /// Create and configure the menu bar status item.
    ///
    /// Sets up the NSStatusItem with variable length (auto-sizing based on title).
    /// Configures the button to show the menu on click.
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            updateTitle()
            button.action = #selector(showMenu)
            button.target = self
        }
    }

    /// Subscribe to timer state changes for reactive UI updates.
    ///
    /// ## Two Update Mechanisms:
    /// 1. **State changes**: Phase transitions, pause/resume → Combine publisher
    /// 2. **Tick updates**: Every second while running → Callback closure
    ///
    /// Both trigger `updateTitle()` to keep menu bar display current.
    private func observeTimerUpdates() {
        timerService.state
            .sink { [weak self] _ in
                self?.updateTitle()
            }
            .store(in: &cancellables)

        timerService.onTick = { [weak self] in
            self?.updateTitle()
        }
    }

    /// Update the menu bar title with current phase icon and remaining time.
    ///
    /// ## Display Format
    /// - **Work**: ⏱️ 24:35
    /// - **Break**: 🚶 4:12
    /// - **Paused**: ⏸️ 15:00
    /// - **Snoozed**: 💤 9:45
    ///
    /// Called every second during active phases and on state changes.
    private func updateTitle() {
        guard let button = statusItem?.button else { return }

        let remaining = timerService.remainingSeconds()
        let minutes = Int(remaining) / 60
        let seconds = Int(remaining) % 60
        let timeString = String(format: "%d:%02d", minutes, seconds)

        let icon: String
        switch timerService.state.value.phase {
        case .work:
            icon = "⏱️"
        case .break:
            icon = "🚶"
        case .paused:
            icon = "⏸️"
        case .snoozed:
            icon = "💤"
        }

        button.title = "\(icon) \(timeString)"
    }

    /// Build and display the dropdown menu dynamically.
    ///
    /// ## Menu Construction
    /// - Menu is rebuilt fresh on each click
    /// - Items are conditionally shown based on current state
    /// - "Start Break Now" only appears during work phase
    /// - Pause/Resume/Start button text changes based on state
    ///
    /// ## Pattern
    /// 1. Create NSMenu and populate with items
    /// 2. Assign to statusItem.menu
    /// 3. Programmatically click button to show menu
    /// 4. Clear statusItem.menu after display (prevents sticky menu)
    @objc private func showMenu() {
        let menu = NSMenu()

        // Current phase & time (non-clickable)
        let phaseText: String
        switch timerService.state.value.phase {
        case .work:
            phaseText = "Working"
        case .break:
            phaseText = "Break Time"
        case .paused:
            phaseText = "Paused"
        case .snoozed:
            phaseText = "Snoozed"
        }

        let remaining = timerService.remainingSeconds()
        let minutes = Int(remaining) / 60
        let seconds = Int(remaining) % 60
        let statusItem = NSMenuItem(
            title: "\(phaseText) - \(minutes):\(String(format: "%02d", seconds)) remaining",
            action: nil,
            keyEquivalent: ""
        )
        statusItem.isEnabled = false
        menu.addItem(statusItem)

        menu.addItem(NSMenuItem.separator())

        // Start/Pause/Resume toggle
        if timerService.state.value.isRunning {
            let pauseItem = NSMenuItem(
                title: "Pause",
                action: #selector(pauseTimer),
                keyEquivalent: "p"
            )
            pauseItem.target = self
            menu.addItem(pauseItem)
        } else {
            let title = timerService.state.value.phase == .paused ? "Resume" : "Start"
            let item = NSMenuItem(
                title: title,
                action: #selector(startOrResumeTimer),
                keyEquivalent: "s"
            )
            item.target = self
            menu.addItem(item)
        }

        // Start Break Now (only show when in work phase)
        if timerService.state.value.phase == .work {
            let breakNowItem = NSMenuItem(
                title: "Start Break Now",
                action: #selector(startBreakNow),
                keyEquivalent: "b"
            )
            breakNowItem.target = self
            menu.addItem(breakNowItem)
        }

        // Snooze submenu
        let snoozeMenu = NSMenu()
        for minutes in [5, 10, 15, 30] {
            let item = NSMenuItem(
                title: "\(minutes) minutes",
                action: #selector(snoozeTimer(_:)),
                keyEquivalent: ""
            )
            item.tag = minutes
            item.target = self
            snoozeMenu.addItem(item)
        }

        let snoozeItem = NSMenuItem(title: "Snooze…", action: nil, keyEquivalent: "")
        snoozeItem.submenu = snoozeMenu
        menu.addItem(snoozeItem)

        // Restart Current Session
        let restartItem = NSMenuItem(
            title: "Restart Current Session",
            action: #selector(restartSession),
            keyEquivalent: "r"
        )
        restartItem.target = self
        menu.addItem(restartItem)

        menu.addItem(NSMenuItem.separator())

        // Preferences
        let prefsItem = NSMenuItem(
            title: "Preferences…",
            action: #selector(openPreferences),
            keyEquivalent: ","
        )
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(NSMenuItem.separator())

        // Quit
        let quitItem = NSMenuItem(
            title: "Quit StandUp Buddy",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        self.statusItem?.menu = menu
        self.statusItem?.button?.performClick(nil)
        self.statusItem?.menu = nil
    }

    @objc private func startOrResumeTimer() {
        if timerService.state.value.phase == .paused {
            timerService.resume()
        } else {
            timerService.start()
        }
    }

    @objc private func pauseTimer() {
        timerService.pause()
    }

    @objc private func resetTimer() {
        timerService.reset()
    }

    @objc private func restartSession() {
        timerService.restartCurrentSession()
    }

    @objc private func snoozeTimer(_ sender: NSMenuItem) {
        let minutes = sender.tag
        timerService.snooze(minutes: minutes)
    }

    @objc private func startBreakNow() {
        timerService.startBreakNow()
    }

    @objc private func openPreferences() {
        onOpenPreferences?()
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
