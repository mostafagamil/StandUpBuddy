//
//  SettingsStoreTests.swift
//  StandUpBuddyTests
//
//  Created on November 8, 2025.
//

import XCTest
import Combine
@testable import StandUpBuddy

final class SettingsStoreTests: XCTestCase {
    var settingsStore: SettingsStore!
    var cancellables: Set<AnyCancellable>!

    override func setUp() {
        super.setUp()
        // Clear UserDefaults
        UserDefaults.standard.removeObject(forKey: "com.standupbuddy.settings")
        settingsStore = SettingsStore()
        cancellables = Set<AnyCancellable>()
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "com.standupbuddy.settings")
        settingsStore = nil
        cancellables = nil
        super.tearDown()
    }

    func testDefaultSettings() {
        let settings = settingsStore.settings

        XCTAssertEqual(settings.workMinutes, 25)
        XCTAssertEqual(settings.breakMinutes, 5)
        XCTAssertFalse(settings.startAtLogin)
        XCTAssertTrue(settings.notificationsEnabled)
        XCTAssertTrue(settings.respectFocusMode)
        XCTAssertEqual(settings.workEndSound, "Chime")
        XCTAssertEqual(settings.breakEndSound, "Soft")
    }

    func testModifySettings() {
        settingsStore.settings.workMinutes = 30
        settingsStore.settings.breakMinutes = 10
        settingsStore.settings.startAtLogin = true

        XCTAssertEqual(settingsStore.settings.workMinutes, 30)
        XCTAssertEqual(settingsStore.settings.breakMinutes, 10)
        XCTAssertTrue(settingsStore.settings.startAtLogin)
    }

    @MainActor
    func testPersistence() {
        settingsStore.settings.workMinutes = 45
        settingsStore.settings.notificationsEnabled = false

        // Give UserDefaults time to persist
        Thread.sleep(forTimeInterval: 0.1)

        // Verify by loading directly from UserDefaults
        if let data = UserDefaults.standard.data(forKey: "com.standupbuddy.settings"),
           let loaded = try? JSONDecoder().decode(Settings.self, from: data) {
            XCTAssertEqual(loaded.workMinutes, 45)
            XCTAssertFalse(loaded.notificationsEnabled)
        } else {
            XCTFail("Failed to load settings from UserDefaults")
        }
    }

    func testReset() {
        settingsStore.settings.workMinutes = 50
        settingsStore.settings.breakMinutes = 15
        settingsStore.reset()

        XCTAssertEqual(settingsStore.settings.workMinutes, 25)
        XCTAssertEqual(settingsStore.settings.breakMinutes, 5)
    }

    func testPublisher() {
        let expectation = XCTestExpectation(description: "Settings change published")

        settingsStore.$settings
            .dropFirst() // Skip initial value
            .sink { settings in
                XCTAssertEqual(settings.workMinutes, 60)
                expectation.fulfill()
            }
            .store(in: &cancellables)

        settingsStore.settings.workMinutes = 60

        wait(for: [expectation], timeout: 1.0)
    }

    @MainActor
    func testSoundSettings() {
        settingsStore.settings.workEndSound = "Bell"
        settingsStore.settings.breakEndSound = "Ding"

        // Give UserDefaults time to persist
        Thread.sleep(forTimeInterval: 0.1)

        // Verify by loading directly from UserDefaults
        if let data = UserDefaults.standard.data(forKey: "com.standupbuddy.settings"),
           let loaded = try? JSONDecoder().decode(Settings.self, from: data) {
            XCTAssertEqual(loaded.workEndSound, "Bell")
            XCTAssertEqual(loaded.breakEndSound, "Ding")
        } else {
            XCTFail("Failed to load settings from UserDefaults")
        }
    }

    @MainActor
    func testBehaviorSettings() {
        // Modify settings
        var newSettings = settingsStore.settings
        newSettings.respectFocusMode = false
        newSettings.notificationsEnabled = false
        settingsStore.settings = newSettings

        XCTAssertFalse(settingsStore.settings.respectFocusMode)
        XCTAssertFalse(settingsStore.settings.notificationsEnabled)

        // Also verify persistence
        Thread.sleep(forTimeInterval: 0.1)

        // Load directly from UserDefaults to verify
        if let data = UserDefaults.standard.data(forKey: "com.standupbuddy.settings"),
           let loaded = try? JSONDecoder().decode(Settings.self, from: data) {
            XCTAssertFalse(loaded.respectFocusMode)
            XCTAssertFalse(loaded.notificationsEnabled)
        } else {
            XCTFail("Failed to load settings from UserDefaults")
        }
    }
}
