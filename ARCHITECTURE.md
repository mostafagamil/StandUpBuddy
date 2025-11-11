# Architecture Documentation

This document provides an in-depth technical overview of StandUp Buddy's architecture, design patterns, and implementation details.

## Table of Contents
- [Overview](#overview)
- [Core Architecture](#core-architecture)
- [Service Layer](#service-layer)
- [State Management](#state-management)
- [Timer Implementation](#timer-implementation)
- [Persistence Strategies](#persistence-strategies)
- [Notification System](#notification-system)
- [Edge Case Handling](#edge-case-handling)
- [Statistics Tracking](#statistics-tracking)
- [Testing Strategy](#testing-strategy)

## Overview

StandUp Buddy is built using a **service-oriented architecture** with clear separation of concerns. The app combines SwiftUI for modern declarative UI with AppKit for native macOS integration (menu bar, window management).

### Design Principles
1. **Protocol-Oriented**: All services expose protocol interfaces for testability
2. **Dependency Injection**: Services are injected at initialization
3. **Reactive State**: Combine framework for state propagation
4. **Immutability**: State changes create new copies rather than mutating
5. **Persistence-First**: Every state change saves to disk immediately

### Technology Stack
- **Swift 6** (with modern concurrency features)
- **SwiftUI** (declarative UI)
- **AppKit** (menu bar, window management)
- **Combine** (reactive programming)
- **UserNotifications** (macOS native notifications)
- **AVFoundation** (audio playback)
- **ServiceManagement** (login items)

## Core Architecture

```
┌──────────────────────────────────────────────────────────┐
│                    StandUpBuddyApp                       │
│              @main struct (App Entry Point)              │
└──────────────────────┬───────────────────────────────────┘
                       │
                ┌──────▼─────┐
                │ AppDelegate│
                │ (Bootstrap)│
                └──┬─────┬───┘
                   │     │
      ┌────────────┘     └───────────┐
      │                              │
┌─────▼───────────┐          ┌──────▼─────────────────┐
│ StatusItemCtrl  │          │ PreferencesWindowCtrl  │
│   (Menu Bar)    │◄─────────┤   (Settings Window)    │
└──────┬──────────┘          └────────────────────────┘
       │
       │ Uses
       │
┌──────▼──────────────────────────────────────────────┐
│                   Service Layer                     │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────┐ │
│  │TimerService │  │SettingsStore │  │SoundSvc   │ │
│  └──────┬──────┘  └──────────────┘  └───────────┘ │
│         │                                           │
│    ┌────┴───┐          ┌────────────────────────┐ │
│    │        │          │                        │ │
│  ┌─▼────┐ ┌─▼──────┐  ┌▼──────────┐ ┌────────▼┐ │
│  │State │ │Stats   │  │NotifySvc  │ │LoginSvc │ │
│  │Store │ │Store   │  │           │ │         │ │
│  └──────┘ └────────┘  └───────────┘ └─────────┘ │
└─────────────────────────────────────────────────────┘
```

### App Initialization Flow

1. **StandUpBuddyApp** (`@main`) creates the app
2. **AppDelegate** initializes all services in dependency order:
   - `StateStore` → Loads saved timer state
   - `SettingsStore` → Loads user preferences
   - `StatisticsStore` → Loads progress data
   - `SoundService` → Initializes audio system
   - `NotificationService` → Sets up notification categories
   - `LoginItemService` → Configures launch-at-login
   - `TimerService` → Restores state and starts if needed
3. **StatusItemController** creates menu bar UI
4. **PreferencesWindowController** creates settings window (on demand)

## Service Layer

### TimerService

**Purpose**: Core timer logic managing work/break cycles.

**Responsibilities**:
- State machine for phases: `work`, `break`, `paused`, `snoozed`
- 1-second tick loop using `DispatchSourceTimer`
- Phase transition detection and execution
- Statistics tracking on phase completion
- State persistence after every change
- System event handling (sleep/wake, clock changes)

**Key Methods**:
```swift
start()             // Begin new work session
pause()             // Pause with time preservation
resume()            // Resume from pause
snooze(minutes:)    // Snooze with state preservation
skipBreak()         // Jump from break to work
startBreakNow()     // Manual break during work
restartCurrentSession()  // Reset current phase to full duration
```

**State Machine**:
```
┌──────┐   start()   ┌──────┐
│ Work │────────────►│ Work │
│      │◄────────────│Running│
└──┬───┘   reset()   └───┬──┘
   │                     │
   │ Time expires        │ pause()
   │                     │
   ▼                     ▼
┌──────┐            ┌───────┐
│Break │            │Paused │
│Running            │       │
└──┬───┘            └───┬───┘
   │                    │
   │ Time expires       │ resume()
   │                    │
   └────────────────────┘

          snooze()
┌──────┐──────────►┌────────┐
│ Any  │           │Snoozed │
│Phase │◄──────────│        │
└──────┘ Auto-resume└────────┘
```

### SettingsStore

**Purpose**: UserDefaults persistence for user preferences.

**Storage**: `com.standupbuddy.settings` key in UserDefaults

**Data**:
```swift
struct Settings {
    var workMinutes: Int
    var breakMinutes: Int
    var notificationsEnabled: Bool
    var respectFocusMode: Bool
    var startAtLogin: Bool
    var workEndSound: String
    var breakEndSound: String
}
```

**Reactivity**: `@Published var settings` triggers UI updates via Combine.

### StateStore

**Purpose**: File-based persistence for timer state.

**Storage**: `~/Library/Application Support/com.standupbuddy.StandUpBuddy/state.json`

**Data**:
```swift
struct AppState {
    var phase: Phase
    var phaseStartAt: Date
    var phaseDuration: TimeInterval
    var isRunning: Bool
    var preSnoozePhase: Phase?
    var preSnoozeRemainingTime: TimeInterval?
}
```

**Why File-based**: Allows storage of arbitrary Swift types beyond UserDefaults limitations.

### StatisticsStore

**Purpose**: Track daily metrics, streaks, and progress.

**Storage**: `~/Library/Application Support/com.standupbuddy.StandUpBuddy/statistics.json`

**Data**:
```swift
struct Statistics {
    var currentStreak: Int
    var lastUsedDate: Date?
    var dailyHistory: [DailyStatistics]  // 90-day retention
}

struct DailyStatistics {
    var date: Date
    var completedWorkCycles: Int
    var completedBreakCycles: Int
    var totalFocusTimeSeconds: Int
    var skippedBreaks: Int
    var manualBreaksStarted: Int
}
```

**Streak Logic**:
- Increments when you complete at least 1 work cycle today
- Resets to 0 if you skip a day
- Updates on first work cycle completion each day

### SoundService

**Purpose**: Play audio alerts for phase transitions.

**Features**:
- Bundled sounds (Chime, Soft, Bell, etc.)
- Custom sound support (user can add own files)
- AVAudioPlayer for playback
- Strong reference retention during playback

**Sound Selection Flow**:
```
User selects sound → Preview plays → Setting saved → Used on next phase end
```

### NotificationService

**Purpose**: macOS native notifications with action buttons.

**Notification Categories**:

1. **BREAK_START** (work → break):
   - Title: "Time to Move!"
   - Body: "Stand, stretch, or walk for a bit. [Random wellness tip]."
   - Actions: Skip Break, Snooze 10m

2. **WORK_START** (break → work):
   - Title: "Break's Over"
   - Body: "Nice! Let's get back to it."
   - Actions: None (informational)

**Delegate Pattern**:
```swift
class NotificationService: UNUserNotificationCenterDelegate {
    var onActionReceived: ((String) -> Void)?

    func userNotificationCenter(didReceive response:) {
        onActionReceived?(response.actionIdentifier)
    }
}
```

**Action Identifiers**:
- `SKIP_BREAK` → Calls `timerService.skipBreak()`
- `SNOOZE_10` → Calls `timerService.snooze(minutes: 10)`

### LoginItemService

**Purpose**: Manage "Start at Login" functionality.

**Implementation**: Uses `ServiceManagement` framework's `SMAppService`.

**Error Handling**: Captures and displays errors to user in preferences UI.

## State Management

### Reactive Pattern with Combine

All state flows through Combine's `CurrentValueSubject`:

```swift
class TimerService {
    let state = CurrentValueSubject<AppState, Never>(AppState())
}
```

**Subscribers**:
- `StatusItemController` → Updates menu bar display
- `PreferencesView` → Updates statistics display

**Update Flow**:
```
User Action → TimerService modifies state → CurrentValueSubject publishes
→ All subscribers receive update → UI reflects new state
```

### Persistence Strategy

**Immediate Persistence**: Every state change persists to disk immediately.

**Why**: Ensures continuity across:
- App crashes
- Force quits
- System reboots
- Battery death

**Implementation**:
```swift
func start() {
    var newState = state.value
    newState.isRunning = true
    state.value = newState
    stateStore.save(newState)  // ← Immediate persistence
}
```

## Timer Implementation

### DispatchSourceTimer

**Choice**: `DispatchSourceTimer` over `Timer` for precision and control.

**Setup**:
```swift
let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.main)
timer.schedule(deadline: .now(), repeating: 1.0)
timer.setEventHandler { [weak self] in
    self?.tick()
}
timer.resume()
```

**Tick Logic**:
1. Call `onTick` callback (UI updates)
2. Check if snoozed → Handle snooze end if time elapsed
3. Calculate remaining time in current phase
4. If `remaining <= 0` → Trigger `handlePhaseEnd()`

### Time Calculation

**Approach**: Store `phaseStartAt` (Date) and `phaseDuration` (TimeInterval).

**Remaining Time**:
```swift
func remainingSeconds() -> TimeInterval {
    let elapsed = Date.now.timeIntervalSince(state.phaseStartAt)
    return max(0, state.phaseDuration - elapsed)
}
```

**Advantages**:
- Works across app restarts
- Handles clock changes
- Simple to reason about

## Persistence Strategies

### Three Storage Mechanisms

| Store | Technology | Use Case | Data Type |
|-------|-----------|----------|-----------|
| SettingsStore | UserDefaults | User preferences | Simple types (Int, Bool, String) |
| StateStore | File (JSON) | Timer state | Complex struct with Date |
| StatisticsStore | File (JSON) | Historical data | Array of daily records |

### File Paths

```
~/Library/Application Support/com.standupbuddy.StandUpBuddy/
├── state.json          # Current timer state
└── statistics.json     # Historical metrics
```

### JSON Encoding

```swift
let encoder = JSONEncoder()
encoder.dateEncodingStrategy = .iso8601
let data = try encoder.encode(state)
try data.write(to: fileURL)
```

### Cleanup Strategy

**Statistics**: Automatically removes entries older than 90 days on save.

## Notification System

### Permission Flow

```
App Launch → Check permission status → Display in UI
                    │
                    ├─ Not Determined → Show request button
                    ├─ Denied → Show "Open System Settings" link
                    └─ Authorized → Ready to send
```

### Foreground Presentation

**Challenge**: macOS doesn't show notifications from active apps by default.

**Solution**: Implement `willPresent` delegate method:
```swift
func userNotificationCenter(willPresent:withCompletionHandler:) {
    completionHandler([.banner, .sound])  // Show even when active
}
```

### Action Handling

```
User clicks action → Notification delegate receives callback
→ onActionReceived fires → AppDelegate routes to TimerService
→ Appropriate method called (snooze/skipBreak)
```

## Edge Case Handling

### System Sleep/Wake

**Problem**: Mac goes to sleep for hours → Timer should adjust.

**Solution**: Observe `NSWorkspace.didWakeNotification`:
```swift
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleWake),
    name: NSWorkspace.didWakeNotification,
    object: nil
)

@objc func handleWake() {
    adjustForTimeElapsed()  // Recalculate and transition if needed
}
```

### Clock Changes

**Problem**: User changes time zone or manually adjusts clock.

**Solution**: Observe `NSSystemClockDidChange`:
```swift
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleClockChange),
    name: Notification.Name.NSSystemClockDidChange,
    object: nil
)
```

### Time Travel (Clock Goes Backwards)

**Detection**:
```swift
let elapsed = Date.now.timeIntervalSince(phaseStartAt)
if elapsed < 0 {
    // Clock went backwards!
    phaseStartAt = Date.now  // Reset to now
}
```

### Phase Should Have Ended

**Scenario**: App was closed for 2 hours, phase should have ended long ago.

**Handling**:
```swift
if elapsed >= phaseDuration {
    handlePhaseEnd()  // Immediately transition
}
```

## Statistics Tracking

### When Statistics Update

| Event | Statistics Update |
|-------|------------------|
| Work cycle completes | +1 work cycle, +focus time, update streak |
| Break cycle completes | +1 break cycle |
| Skip break | +1 skipped break |
| Start break early | +1 manual break, +partial focus time |

### Streak Calculation

```swift
mutating func updateStreak() {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date.now)

    if let lastUsed = lastUsedDate {
        let lastUsedDay = calendar.startOfDay(for: lastUsed)
        let daysBetween = calendar.dateComponents([.day], from: lastUsedDay, to: today).day ?? 0

        if daysBetween == 0 {
            // Same day - no change
        } else if daysBetween == 1 {
            // Consecutive day - increment
            currentStreak += 1
        } else {
            // Skipped day(s) - reset
            currentStreak = 1
        }
    } else {
        // First use ever
        currentStreak = 1
    }

    lastUsedDate = Date.now
}
```

### Weekly Summary

```swift
func getWeeklySummary() -> (totalWorkCycles: Int, totalBreakCycles: Int, totalFocusMinutes: Int) {
    let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date.now)!
    let recentHistory = dailyHistory.filter { $0.date >= sevenDaysAgo }

    let totalWork = recentHistory.reduce(0) { $0 + $1.completedWorkCycles }
    let totalBreak = recentHistory.reduce(0) { $0 + $1.completedBreakCycles }
    let totalSeconds = recentHistory.reduce(0) { $0 + $1.totalFocusTimeSeconds }

    return (totalWork, totalBreak, totalSeconds / 60)
}
```

## Testing Strategy

### Unit Test Coverage

**TimerServiceTests** (30+ tests):
- State transitions (start/pause/resume/reset)
- Snooze behavior (save/restore state)
- Phase end detection
- Restart current session
- Manual break triggering
- Statistics tracking
- State persistence

**StatisticsStoreTests** (18 tests):
- Save/load operations
- Streak calculation
- Weekly summaries
- 90-day cleanup
- Edge cases

**SettingsStoreTests** (7 tests):
- Persistence
- Publisher updates
- Reset behavior

**StateStoreTests** (5 tests):
- Save/load/delete
- JSON encoding

### Test Philosophy

1. **Test behavior, not implementation**: Tests verify outcomes, not internal state
2. **Isolation**: Each test cleans up after itself
3. **Edge cases**: Explicit tests for clock changes, sleep/wake, negative time
4. **Fast**: All tests run in <5 seconds

### Mocking Strategy

**Dependency Injection** makes mocking easy:
```swift
// Production
let timer = TimerService(
    stateStore: StateStore(),
    settingsStore: SettingsStore(),
    statisticsStore: StatisticsStore()
)

// Testing
let timer = TimerService(
    stateStore: MockStateStore(),
    settingsStore: MockSettingsStore(),
    statisticsStore: MockStatisticsStore()
)
```

## Design Decisions

### Why Hybrid SwiftUI + AppKit?

**SwiftUI**: Modern, declarative, less boilerplate for settings UI

**AppKit**: Required for:
- `NSStatusItem` (menu bar)
- `NSWindow` configuration
- `NSHostingView` (embed SwiftUI)

**Bridge**: `NSHostingView` allows SwiftUI views in AppKit windows.

### Why File-Based State Persistence?

**Reasons**:
1. UserDefaults has type limitations (can't store `Date` directly with easy decoding)
2. Need to store complex structs with multiple Date fields
3. Want explicit control over encoding strategy (ISO8601 dates)
4. File-based allows easy inspection during debugging

### Why Snooze Preserves State?

**User Research**: Most Pomodoro apps reset after snooze, losing progress. Users find this frustrating.

**Our Approach**: Save `preSnoozePhase` and `preSnoozeRemainingTime`, restore after snooze ends. Users resume exactly where they left off.

**Implementation**: Two optional fields in `AppState`:
```swift
var preSnoozePhase: Phase?
var preSnoozeRemainingTime: TimeInterval?
```

Cleared after snooze ends to avoid stale data.

## Performance Considerations

### Timer Precision

**1-second tick** is sufficient for user perception. More frequent updates would:
- Increase CPU usage unnecessarily
- Drain battery
- Create visual jitter

### State Persistence

**JSON encoding**: ~100-200 microseconds per save (negligible)

**File I/O**: macOS caches aggressively, writes are buffered

**Trade-off**: Prioritize data integrity over microscopic performance gains

### Memory

**Stateless services**: Services hold minimal state, mostly passed-in dependencies

**Statistics cleanup**: 90-day limit prevents unbounded growth

## Future Enhancements

Potential improvements (not currently implemented):

1. **Charts**: Visual graphs of focus time over weeks
2. **Themes**: Dark/light/custom color schemes
3. **Widgets**: StandAlone widget support (requires WidgetKit)
4. **Integrations**: Calendar sync (skip breaks during meetings)
5. **Health App**: Export to Apple Health
6. **Customizable Goals**: User-defined weekly targets
7. **Break Activities**: Guided stretches or breathing exercises
8. **Multiple Profiles**: Different settings for different work modes

## Conclusion

StandUp Buddy demonstrates modern macOS app development with:
- Clean architecture
- Protocol-oriented design
- Reactive state management
- Comprehensive testing
- Edge case handling
- SwiftUI + AppKit integration

The codebase prioritizes **correctness** and **maintainability** over premature optimization, resulting in a robust and understandable system.

---

For implementation details, see inline code comments in:
- `TimerService.swift` - Core timer logic
- `PreferencesWindow.swift` - UI architecture
- `NotificationService.swift` - Notification handling
