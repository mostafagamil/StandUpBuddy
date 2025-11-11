//
//  NotificationService.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation
import UserNotifications

/// Protocol defining the notification service interface for phase transitions and testing.
protocol NotificationServiceProtocol {
    /// Request notification permission from the user
    func requestPermission(completion: @escaping (Bool) -> Void)

    /// Send notification when a phase ends (work → break or break → work)
    func sendPhaseEndNotification(endingPhase: Phase, completion: (() -> Void)?)

    /// Send a test notification to verify permissions and delivery
    func sendTestNotification()

    /// Check current notification authorization status
    func checkPermissionStatus(completion: @escaping (UNAuthorizationStatus) -> Void)
}

/// Manages macOS user notifications for phase transitions with actionable buttons.
///
/// ## Features
/// - Permission management and status checking
/// - Phase end notifications with wellness tips
/// - Action buttons: Skip Break, Snooze 10m
/// - Delegate pattern for handling notification actions
/// - Foreground presentation (shows notifications even when app is active)
///
/// ## Notification Categories
/// 1. **BREAK_START**: Work ended, break beginning
///    - Actions: Skip Break, Snooze 10m
///    - Includes random wellness tip
/// 2. **WORK_START**: Break ended, work beginning
///    - No actions (informational only)
///
/// ## Architecture
/// - Implements `UNUserNotificationCenterDelegate` for action handling
/// - Uses `onActionReceived` callback to notify app of user actions
/// - Automatically sets itself as the notification center delegate
class NotificationService: NSObject, NotificationServiceProtocol, UNUserNotificationCenterDelegate {
    /// Wellness tips shown randomly in break start notifications
    private let wellnessTips = [
        "Try some neck rolls to release tension",
        "Do a 30-second calf stretch",
        "Look 20 feet away for 20 seconds to rest your eyes",
        "Stand up and do 10 shoulder shrugs",
        "Take a few deep breaths",
        "Stretch your wrists and fingers",
        "Walk around for a minute or two",
        "Do a quick seated spinal twist"
    ]

    var onActionReceived: ((String) -> Void)?

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
        setupNotificationCategories()
    }

    func requestPermission(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("❌ Notification permission error: \(error.localizedDescription)")
            } else if granted {
                print("✅ Notification permission granted")
            } else {
                print("⚠️ Notification permission denied")
            }
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }

    func checkPermissionStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                completion(settings.authorizationStatus)
            }
        }
    }

    func sendTestNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Test Notification"
        content.body = "If you see this, notifications are working! 🎉"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "test-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )

        print("📤 Sending test notification...")
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Failed to send test notification: \(error.localizedDescription)")
            } else {
                print("✅ Test notification sent successfully")
            }
        }
    }

    func sendPhaseEndNotification(endingPhase: Phase, completion: (() -> Void)? = nil) {
        let content = UNMutableNotificationContent()

        switch endingPhase {
        case .work:
            content.title = "Time to Move!"
            let tip = wellnessTips.randomElement() ?? "Take a break"
            content.body = "Stand, stretch, or walk for a bit. \(tip)."
            content.categoryIdentifier = "BREAK_START"
            print("📤 Sending break notification...")
        case .break:
            content.title = "Break's Over"
            content.body = "Nice! Let's get back to it."
            content.categoryIdentifier = "WORK_START"
            print("📤 Sending work notification...")
        case .paused, .snoozed:
            return
        }

        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil // Immediate
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Failed to send notification: \(error.localizedDescription)")
            } else {
                print("✅ Notification sent successfully")
            }
            completion?()
        }
    }

    // MARK: - Private Methods

    private func setupNotificationCategories() {
        // Actions for when break starts (work just ended)
        // Note: Break already started automatically, so no "Start Break" button needed
        let skipBreakAction = UNNotificationAction(
            identifier: "SKIP_BREAK",
            title: "Skip Break",
            options: []
        )
        let snoozeAction = UNNotificationAction(
            identifier: "SNOOZE_10",
            title: "Snooze 10m",
            options: []
        )

        let breakStartCategory = UNNotificationCategory(
            identifier: "BREAK_START",
            actions: [skipBreakAction, snoozeAction],
            intentIdentifiers: [],
            options: []
        )

        // Actions for when work starts (break just ended)
        // Note: Work already started automatically, so no action buttons needed
        // Just an informational notification
        let workStartCategory = UNNotificationCategory(
            identifier: "WORK_START",
            actions: [], // No actions - just a notification
            intentIdentifiers: [],
            options: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([
            breakStartCategory,
            workStartCategory
        ])
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notification even when app is active
        print("📬 Notification will be presented: \(notification.request.content.title)")
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        print("👆 Notification action received: \(response.actionIdentifier)")
        onActionReceived?(response.actionIdentifier)
        completionHandler()
    }
}
