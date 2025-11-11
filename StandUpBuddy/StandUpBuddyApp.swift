//
//  StandUpBuddyApp.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import SwiftUI
import AppKit

@main
struct StandUpBuddyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Menu bar app - no windows needed
        WindowGroup {
            EmptyView()
        }
        .commands {
            // Remove default menu bar items we don't need
            CommandGroup(replacing: .newItem) { }
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?
    private var preferencesWindowController: PreferencesWindowController?

    // Services
    private let settingsStore = SettingsStore()
    private let stateStore = StateStore()
    private let soundService = SoundService()
    private let notificationService = NotificationService()
    private let loginItemService = LoginItemService()
    private let statisticsStore = StatisticsStore()
    private var timerService: TimerService!

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        // Disable window restoration for menu bar app
        return false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide from Dock
        NSApp.setActivationPolicy(.accessory)

        // Disable window restoration for menu bar app
        UserDefaults.standard.register(defaults: ["NSQuitAlwaysKeepsWindows": false])

        // Request notification permission
        notificationService.requestPermission { granted in
            if !granted {
                print("Notification permission denied")
            }
        }

        // Initialize timer service
        timerService = TimerService(
            stateStore: stateStore,
            settingsStore: settingsStore,
            statisticsStore: statisticsStore
        )

        // Setup phase end handler
        timerService.onPhaseEnd = { [weak self] oldPhase, newPhase in
            self?.handlePhaseEnd(from: oldPhase, to: newPhase)
        }

        // Setup notification action handler
        notificationService.onActionReceived = { [weak self] actionId in
            self?.handleNotificationAction(actionId)
        }

        // Setup status item
        statusItemController = StatusItemController(
            timerService: timerService,
            settingsStore: settingsStore,
            soundService: soundService,
            notificationService: notificationService,
            loginItemService: loginItemService
        )

        statusItemController?.onOpenPreferences = { [weak self] in
            self?.openPreferences()
        }

        // Sync login item state
        let isEnabled = loginItemService.isEnabled()
        if settingsStore.settings.startAtLogin != isEnabled {
            settingsStore.settings.startAtLogin = isEnabled
        }
    }

    private func handlePhaseEnd(from oldPhase: Phase, to newPhase: Phase) {
        // Play sound if not in focus mode or if focus mode respect is disabled
        let shouldPlaySound = !settingsStore.settings.respectFocusMode || !FocusDetection.isFocusModeActive()

        if shouldPlaySound {
            switch newPhase {
            case .break:
                soundService.play(soundName: settingsStore.settings.workEndSound)
            case .work:
                soundService.play(soundName: settingsStore.settings.breakEndSound)
            case .paused, .snoozed:
                break
            }
        }

        // Send notification if enabled
        if settingsStore.settings.notificationsEnabled {
            notificationService.sendPhaseEndNotification(endingPhase: oldPhase)
        }
    }

    private func handleNotificationAction(_ actionId: String) {
        switch actionId {
        case "SKIP_BREAK":
            timerService.skipBreak()
        case "SNOOZE_10":
            timerService.snooze(minutes: 10)
        default:
            break
        }
    }

    private func openPreferences() {
        if preferencesWindowController == nil {
            preferencesWindowController = PreferencesWindowController(
                settingsStore: settingsStore,
                soundService: soundService,
                notificationService: notificationService,
                loginItemService: loginItemService,
                statisticsStore: statisticsStore
            )
        }

        preferencesWindowController?.showWindow(nil)
        preferencesWindowController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
