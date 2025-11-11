//
//  PreferencesWindow.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import SwiftUI
import AppKit
import UserNotifications

/// NSWindowController that wraps the SwiftUI preferences interface.
///
/// ## Architecture
/// - Creates an NSWindow with fixed minimum size
/// - Embeds SwiftUI PreferencesView using NSHostingView
/// - Window persists when closed (isReleasedWhenClosed = false)
///
/// This hybrid approach combines AppKit window management with SwiftUI UI.
class PreferencesWindowController: NSWindowController {
    convenience init(
        settingsStore: SettingsStore,
        soundService: SoundService,
        notificationService: NotificationService,
        loginItemService: LoginItemService,
        statisticsStore: StatisticsStore
    ) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "StandUp Buddy"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 600, height: 500)

        let preferencesView = PreferencesView(
            settingsStore: settingsStore,
            soundService: soundService,
            notificationService: notificationService,
            loginItemService: loginItemService,
            statisticsStore: statisticsStore
        )

        let hostingView = NSHostingView(rootView: preferencesView)
        window.contentView = hostingView

        self.init(window: window)
    }
}

/// Main preferences view with tabbed interface for Settings and Statistics.
///
/// ## Structure
/// - **Settings Tab**: Timer configuration, sounds, notifications, behavior
/// - **Statistics Tab**: Progress tracking, streaks, weekly summaries
///
/// ## State Management
/// - Observes `settingsStore` for reactive updates to user preferences
/// - Loads statistics on appear and displays in Statistics tab
/// - Checks notification permission status and displays in Settings tab
/// - Manages onboarding sheet presentation
struct PreferencesView: View {
    @ObservedObject var settingsStore: SettingsStore
    let soundService: SoundService
    let notificationService: NotificationService
    let loginItemService: LoginItemService
    let statisticsStore: StatisticsStore

    @State private var showOnboarding = false
    @State private var loginItemError: String?
    @State private var notificationStatus: String = "Checking..."
    @State private var notificationStatusColor: Color = .secondary
    @State private var statistics: Statistics = Statistics()

    var body: some View {
        TabView {
            // Settings Tab
            SettingsTabView(
                settingsStore: settingsStore,
                soundService: soundService,
                notificationService: notificationService,
                loginItemService: loginItemService,
                showOnboarding: $showOnboarding,
                loginItemError: $loginItemError,
                notificationStatus: $notificationStatus,
                notificationStatusColor: $notificationStatusColor,
                checkNotificationStatus: checkNotificationStatus
            )
            .tabItem {
                Label("Settings", systemImage: "gear")
            }

            // Statistics Tab
            StatisticsTabView(statistics: $statistics, statisticsStore: statisticsStore)
                .tabItem {
                    Label("Statistics", systemImage: "chart.bar.fill")
                }
        }
        .onAppear {
            loadStatistics()
            checkNotificationStatus()
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView()
        }
    }

    private func loadStatistics() {
        statistics = statisticsStore.load()
    }

    private func checkNotificationStatus() {
        notificationService.checkPermissionStatus { status in
            switch status {
            case .authorized:
                notificationStatus = "✅ Enabled"
                notificationStatusColor = .green
            case .denied:
                notificationStatus = "❌ Denied"
                notificationStatusColor = .red
            case .notDetermined:
                notificationStatus = "⚠️ Not Set"
                notificationStatusColor = .orange
            case .provisional:
                notificationStatus = "⚠️ Provisional"
                notificationStatusColor = .orange
            case .ephemeral:
                notificationStatus = "⚠️ Ephemeral"
                notificationStatusColor = .orange
            @unknown default:
                notificationStatus = "❓ Unknown"
                notificationStatusColor = .secondary
            }
        }
    }
}

// MARK: - Settings Tab

/// Settings tab containing timer configuration, sounds, notifications, and behavior options.
///
/// ## Sections
/// 1. **Timer Settings**: Work and break interval durations
/// 2. **Sound Settings**: Custom sound selection for work/break end
/// 3. **Behavior Settings**: Notifications, focus mode, start at login
///
/// ## Features
/// - Real-time notification permission status display
/// - Test notification button
/// - Direct link to system notification settings
/// - Sound preview on selection
/// - Login item management with error handling
struct SettingsTabView: View {
    @ObservedObject var settingsStore: SettingsStore
    let soundService: SoundService
    let notificationService: NotificationService
    let loginItemService: LoginItemService

    @Binding var showOnboarding: Bool
    @Binding var loginItemError: String?
    @Binding var notificationStatus: String
    @Binding var notificationStatusColor: Color
    let checkNotificationStatus: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)

                // Timer Settings
            GroupBox(label: Text("Timer Settings").font(.headline)) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Work interval:")
                            .frame(width: 120, alignment: .trailing)
                        TextField("", value: $settingsStore.settings.workMinutes, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                        Stepper("", value: $settingsStore.settings.workMinutes, in: 1...120)
                        Text("minutes")
                    }

                    HStack {
                        Text("Break interval:")
                            .frame(width: 120, alignment: .trailing)
                        TextField("", value: $settingsStore.settings.breakMinutes, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                        Stepper("", value: $settingsStore.settings.breakMinutes, in: 1...60)
                        Text("minutes")
                    }
                }
                .padding(8)
            }

            // Sound Settings
            GroupBox(label: Text("Sounds").font(.headline)) {
                VStack(alignment: .leading, spacing: 12) {
                    SoundPickerView(
                        label: "Work end sound:",
                        selectedSound: $settingsStore.settings.workEndSound,
                        soundService: soundService
                    )

                    SoundPickerView(
                        label: "Break end sound:",
                        selectedSound: $settingsStore.settings.breakEndSound,
                        soundService: soundService
                    )

                    Text("Click 'Browse...' to add your own sound files")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(8)
            }

            // Behavior Settings
            GroupBox(label: Text("Behavior").font(.headline)) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Enable notifications", isOn: $settingsStore.settings.notificationsEnabled)

                    // Notification status
                    HStack {
                        Text("Notification Status:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(notificationStatus)
                            .font(.caption)
                            .foregroundColor(notificationStatusColor)
                    }

                    // Test notification button
                    HStack {
                        Button("Test Notification") {
                            notificationService.sendTestNotification()
                        }
                        .buttonStyle(.bordered)

                        Button("Open System Settings") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                    }

                    Divider()

                    Toggle("Respect Focus Mode (suppress sounds)", isOn: $settingsStore.settings.respectFocusMode)

                    HStack {
                        Toggle("Start at login", isOn: Binding(
                            get: { settingsStore.settings.startAtLogin },
                            set: { newValue in
                                do {
                                    try loginItemService.setEnabled(newValue)
                                    settingsStore.settings.startAtLogin = newValue
                                    loginItemError = nil
                                } catch {
                                    loginItemError = error.localizedDescription
                                }
                            }
                        ))

                        if let error = loginItemError {
                            Text(error)
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                }
                .padding(8)
                .onAppear {
                    checkNotificationStatus()
                }
            }

                Spacer()

                // Onboarding button
                Button("Show Help") {
                    showOnboarding = true
                }
                .padding(.top, 8)
            }
            .padding(20)
        }
    }
}

// MARK: - Statistics Tab

/// Statistics tab displaying user progress, streaks, and productivity metrics.
///
/// ## Sections
/// 1. **Today's Statistics**: Daily progress (work cycles, break cycles, focus time, skipped breaks)
/// 2. **Current Streak**: Consecutive days with completed work cycles
/// 3. **Weekly Summary**: Last 7 days totals with progress toward 35-cycle weekly goal
///
/// ## Features
/// - Auto-refresh statistics on tab appear
/// - Visual progress bar for weekly goals
/// - Friendly messages to encourage streak continuation
/// - Time formatting (hours/minutes for focus time)
/// - Skipped breaks highlighted in orange as a warning
struct StatisticsTabView: View {
    @Binding var statistics: Statistics
    let statisticsStore: StatisticsStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Your Progress")
                    .font(.title2)
                    .fontWeight(.semibold)

                // Today's Statistics
                GroupBox(label: Label("Today", systemImage: "calendar")) {
                    let today = statistics.getTodayStats()

                    VStack(alignment: .leading, spacing: 12) {
                        StatRow(
                            icon: "deskclock.fill",
                            label: "Work cycles completed",
                            value: "\(today.completedWorkCycles)"
                        )

                        StatRow(
                            icon: "figure.walk",
                            label: "Break cycles completed",
                            value: "\(today.completedBreakCycles)"
                        )

                        StatRow(
                            icon: "clock.fill",
                            label: "Total focus time",
                            value: formatFocusTime(today.totalFocusTimeSeconds)
                        )

                        if today.skippedBreaks > 0 {
                            StatRow(
                                icon: "forward.fill",
                                label: "Breaks skipped",
                                value: "\(today.skippedBreaks)",
                                valueColor: .orange
                            )
                        }
                    }
                    .padding(8)
                }

                // Current Streak
                GroupBox(label: Label("Current Streak", systemImage: "flame.fill")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("\(statistics.currentStreak)")
                                .font(.system(size: 48, weight: .bold))
                                .foregroundColor(.orange)

                            Text(statistics.currentStreak == 1 ? "day" : "days")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }

                        if let lastUsed = statistics.lastUsedDate {
                            Text("Last active: \(formatDate(lastUsed))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Text("Keep it going! Complete at least one work cycle today.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .italic()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }

                // Weekly Summary
                GroupBox(label: Label("This Week", systemImage: "calendar.badge.clock")) {
                    let weekly = statistics.getWeeklySummary()

                    VStack(alignment: .leading, spacing: 12) {
                        StatRow(
                            icon: "deskclock.fill",
                            label: "Total work cycles",
                            value: "\(weekly.totalWorkCycles)"
                        )

                        StatRow(
                            icon: "figure.walk",
                            label: "Total break cycles",
                            value: "\(weekly.totalBreakCycles)"
                        )

                        StatRow(
                            icon: "clock.fill",
                            label: "Total focus time",
                            value: "\(weekly.totalFocusMinutes) min"
                        )

                        // Progress bar for weekly goal (optional)
                        if weekly.totalWorkCycles > 0 {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Weekly Progress")
                                    .font(.caption)
                                    .foregroundColor(.secondary)

                                ProgressView(value: min(Double(weekly.totalWorkCycles), 35.0), total: 35.0)
                                    .tint(.green)

                                Text("\(weekly.totalWorkCycles) / 35 work cycles goal")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(8)
                }

                Spacer()
            }
            .padding(20)
        }
        .onAppear {
            refreshStatistics()
        }
    }

    private func refreshStatistics() {
        statistics = statisticsStore.load()
    }

    private func formatFocusTime(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

// MARK: - Helper Views

struct StatRow: View {
    let icon: String
    let label: String
    let value: String
    var valueColor: Color = .primary

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 24)

            Text(label)
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .fontWeight(.semibold)
                .foregroundColor(valueColor)
        }
    }
}

struct OnboardingView: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Welcome to StandUp Buddy!")
                .font(.title)
                .padding(.bottom, 8)

            Text("How it works:")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                Label("Set your work (X) and break (Y) intervals", systemImage: "clock")
                Label("StandUp Buddy will remind you to take breaks", systemImage: "bell")
                Label("Get wellness tips during your breaks", systemImage: "heart")
                Label("Snooze or skip breaks when needed", systemImage: "moon.zzz")
            }

            Divider()

            Text("Tips:")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                Text("• Enable 'Start at login' to run automatically")
                Text("• Click 'Browse...' to add custom sounds from anywhere on your Mac")
                Text("• Use 'Respect Focus Mode' to suppress sounds when in Do Not Disturb")
            }
            .font(.caption)

            Spacer()

            HStack {
                Spacer()
                Button("Got it!") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 450, minHeight: 400)
    }
}

#Preview {
    PreferencesView(
        settingsStore: SettingsStore(),
        soundService: SoundService(),
        notificationService: NotificationService(),
        loginItemService: LoginItemService(),
        statisticsStore: StatisticsStore()
    )
}
