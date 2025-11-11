//
//  LoginItemService.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import Foundation
import ServiceManagement

/// Protocol for managing "Start at Login" functionality.
protocol LoginItemServiceProtocol {
    /// Check if app is registered to start at login
    func isEnabled() -> Bool

    /// Enable or disable start at login
    func setEnabled(_ enabled: Bool) throws
}

/// Manages automatic launch at user login using ServiceManagement framework.
///
/// ## Features
/// - Uses modern SMAppService API (macOS 13+)
/// - Handles registration errors gracefully
/// - Provides user-friendly error messages
///
/// ## Usage
/// ```swift
/// do {
///     try loginItemService.setEnabled(true)
/// } catch {
///     // Display error to user
/// }
/// ```
///
/// ## System Integration
/// - Registered app appears in System Settings > General > Login Items
/// - User can manually enable/disable there
/// - App must have proper entitlements
class LoginItemService: LoginItemServiceProtocol {
    enum LoginItemError: LocalizedError {
        case registrationFailed
        case unregistrationFailed

        var errorDescription: String? {
            switch self {
            case .registrationFailed:
                return "Failed to enable Start at Login. Please check System Settings > General > Login Items."
            case .unregistrationFailed:
                return "Failed to disable Start at Login."
            }
        }
    }

    func isEnabled() -> Bool {
        return SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            do {
                try SMAppService.mainApp.register()
            } catch {
                print("Failed to register login item: \(error)")
                throw LoginItemError.registrationFailed
            }
        } else {
            do {
                try SMAppService.mainApp.unregister()
            } catch {
                print("Failed to unregister login item: \(error)")
                throw LoginItemError.unregistrationFailed
            }
        }
    }
}
