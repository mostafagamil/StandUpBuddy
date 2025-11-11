//
//  StateStoreTests.swift
//  StandUpBuddyTests
//
//  Created on November 8, 2025.
//

import XCTest
@testable import StandUpBuddy

final class StateStoreTests: XCTestCase {
    var stateStore: StateStore!

    override func setUp() {
        super.setUp()
        stateStore = StateStore()
        stateStore.delete()
    }

    override func tearDown() {
        stateStore.delete()
        stateStore = nil
        super.tearDown()
    }

    func testSaveAndLoad() {
        let state = AppState(
            phase: .work,
            phaseStartAt: Date.now,
            phaseDuration: 1500,
            isRunning: true
        )

        stateStore.save(state)

        let loadedState = stateStore.load()
        XCTAssertNotNil(loadedState)
        XCTAssertEqual(loadedState?.phase, .work)
        XCTAssertEqual(loadedState?.phaseDuration, 1500)
        XCTAssertTrue(loadedState?.isRunning ?? false)
    }

    func testLoadNonexistent() {
        let loadedState = stateStore.load()
        XCTAssertNil(loadedState)
    }

    func testDelete() {
        let state = AppState(
            phase: .break,
            phaseStartAt: Date.now,
            phaseDuration: 300,
            isRunning: false
        )

        stateStore.save(state)
        XCTAssertNotNil(stateStore.load())

        stateStore.delete()
        XCTAssertNil(stateStore.load())
    }

    func testMultipleSaves() {
        let state1 = AppState(phase: .work, phaseStartAt: Date.now, phaseDuration: 1500, isRunning: true)
        stateStore.save(state1)

        let state2 = AppState(phase: .break, phaseStartAt: Date.now, phaseDuration: 300, isRunning: false)
        stateStore.save(state2)

        let loadedState = stateStore.load()
        XCTAssertEqual(loadedState?.phase, .break)
        XCTAssertEqual(loadedState?.phaseDuration, 300)
        XCTAssertFalse(loadedState?.isRunning ?? true)
    }

    func testPhaseEncoding() {
        for phase in [Phase.work, Phase.break, Phase.paused, Phase.snoozed] {
            let state = AppState(
                phase: phase,
                phaseStartAt: Date.now,
                phaseDuration: 1000,
                isRunning: true
            )

            stateStore.save(state)
            let loadedState = stateStore.load()

            XCTAssertEqual(loadedState?.phase, phase)
        }
    }
}
