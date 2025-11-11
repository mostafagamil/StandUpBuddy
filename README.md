# StandUp Buddy

A macOS menu bar application that helps you maintain healthy work habits by reminding you to take regular breaks. Built with SwiftUI, AppKit, and modern Swift concurrency patterns.

## Features

- **⏱️ Customizable Work/Break Intervals**: Set your own work and break durations (default: 25min work, 5min break)
- **🔔 Smart Notifications**: Native macOS notifications with actionable buttons (Skip Break, Snooze)
- **📊 Progress Tracking**: Statistics dashboard showing daily progress, weekly summaries, and consecutive day streaks
- **🔊 Custom Sounds**: Choose from built-in sounds or add your own audio files
- **💤 Flexible Snoozing**: Snooze notifications and resume exactly where you left off
- **🎯 Focus Mode Support**: Respects macOS Focus Mode (Do Not Disturb)
- **🚀 Launch at Login**: Optionally start automatically when you log in
- **💪 Manual Break Control**: Start breaks early or skip them when needed

## Technical Highlights

### Architecture
- **SwiftUI + AppKit Hybrid**: Native macOS UI with menu bar integration
- **Protocol-Oriented Design**: Clean service interfaces with dependency injection
- **Reactive State Management**: Combine framework with `CurrentValueSubject` for reactive updates
- **Persistent State**: Automatic state restoration across app restarts and system sleep
- **Edge Case Handling**: Robust handling of sleep/wake cycles, clock changes, and time zone adjustments

### Key Technologies
- Swift 6 with modern concurrency (`@MainActor`, `Sendable`, `async/await` ready)
- SwiftUI for declarative UI
- AppKit for menu bar and window management
- Combine for reactive state propagation
- UserNotifications for native macOS notifications
- ServiceManagement for launch-at-login functionality
- AVFoundation for audio playback

### Project Structure
```
StandUpBuddy/
├── StandUpBuddy/              # Main application code
│   ├── Models/                # Data models (AppState, Settings, Statistics)
│   ├── Services/              # Business logic layer
│   │   ├── TimerService.swift     # Core timer with phase management
│   │   ├── NotificationService.swift  # macOS notification handling
│   │   ├── SoundService.swift       # Audio playback
│   │   ├── SettingsStore.swift      # UserDefaults persistence
│   │   ├── StateStore.swift         # File-based state persistence
│   │   ├── StatisticsStore.swift    # Statistics tracking & storage
│   │   └── LoginItemService.swift   # Launch at login management
│   ├── MenuBar/               # Menu bar UI
│   │   └── StatusItemController.swift
│   ├── Preferences/           # Settings & statistics UI
│   │   ├── PreferencesWindow.swift
│   │   └── SoundPickerView.swift
│   └── Utils/                 # Utilities
├── StandUpBuddyTests/         # Unit tests (30+ tests)
└── Resources/                 # Assets and sounds
```

### Architecture Diagram
```
┌─────────────────────────────────────────────────────────────┐
│                      StandUpBuddyApp                        │
│                     (App Entry Point)                       │
└────────────────┬────────────────────────────────────────────┘
                 │
        ┌────────┴────────┐
        │   AppDelegate   │
        │  (Bootstrapper)  │
        └────┬────────┬───┘
             │        │
    ┌────────┘        └──────────┐
    │                            │
┌───▼───────────────┐    ┌──────▼─────────────┐
│  StatusItemCtrl   │    │ PreferencesWindow  │
│  (Menu Bar UI)    │    │  (Settings UI)     │
└───────┬───────────┘    └────────────────────┘
        │
        ├─────────────────┬──────────────────┬─────────────┐
        │                 │                  │             │
┌───────▼──────┐  ┌───────▼────────┐  ┌─────▼──────┐  ┌─▼──────────┐
│ TimerService │  │SettingsStore   │  │ SoundSvc   │  │ NotifySvc  │
│ (Core Logic) │  │ (Preferences)  │  │ (Audio)    │  │ (Alerts)   │
└──────┬───────┘  └────────────────┘  └────────────┘  └────────────┘
       │
   ┌───┴────┬───────────────┬──────────────┐
   │        │               │              │
┌──▼──────┐ │    ┌──────────▼─────┐  ┌────▼──────────┐
│StateStore│ │    │StatisticsStore │  │LoginItemSvc   │
│(Timer)   │ │    │(Progress)      │  │(Auto-start)   │
└──────────┘ │    └────────────────┘  └───────────────┘
             │
        ┌────▼────┐
        │ AppState│
        │(Reactive│
        │  State) │
        └─────────┘
```

### Data Flow
1. **Timer Tick** (every 1s) → Updates `AppState` via Combine → UI reflects changes
2. **Phase Transition** → `TimerService` → Updates statistics → Triggers notification/sound
3. **User Action** (pause, snooze, skip) → `TimerService` → Persists state → Updates UI
4. **App Restart** → Load saved state → Adjust for elapsed time → Resume

### State Management
- **AppState**: Timer phase, duration, timestamps (file-based persistence)
- **Settings**: User preferences (UserDefaults)
- **Statistics**: Daily metrics, streaks, history (JSON file, 90-day retention)

All state changes persist immediately to disk for continuity across restarts.

## Installation & Building

### Prerequisites
- macOS 15.0+ (compatible with macOS Sequoia 26.0)
- Xcode 16.0+
- Swift 5.0+

### Build Instructions
1. Clone the repository:
   ```bash
   git clone https://github.com/yourname/StandUpBuddy.git
   cd StandUpBuddy
   ```

2. Open in Xcode:
   ```bash
   open StandUpBuddy.xcodeproj
   ```

3. Add sound files (optional but recommended):
   - Sound files are **not included** in the repository (you need to add your own)
   - Copy audio files (`.aiff`, `.wav`, `.mp3`, or `.caf`) to `StandUpBuddy/Resources/Sounds/`
   - See `StandUpBuddy/Resources/Sounds/README.md` for sound recommendations
   - The app will work without sounds, but notifications will be silent

4. Build and run:
   - Select the `StandUpBuddy` scheme
   - Press `⌘R` to build and run
   - The app will appear in your menu bar

### Testing
Run the test suite with `⌘U` or:
```bash
xcodebuild test -project StandUpBuddy.xcodeproj -scheme StandUpBuddy
```

**Test Coverage**: 30+ unit tests covering:
- Timer state transitions and edge cases
- Snooze resume behavior
- Statistics tracking and streak calculation
- Settings persistence
- State restoration after app restart

## Usage

### Basic Workflow
1. **Start Timer**: Launch the app - it starts automatically
2. **Menu Bar**: Click the menu bar icon to see time remaining and controls
3. **Notifications**: When a phase ends, you'll get a notification with options
4. **Settings**: Click "Preferences..." to customize intervals, sounds, and behavior
5. **Statistics**: View your progress in the Statistics tab

### Menu Options
- **Pause**: Temporarily stop the timer
- **Resume/Start**: Continue from where you paused
- **Start Break Now**: Manually trigger a break during work
- **Snooze**: Delay the notification (5/10/15/30 minutes)
- **Restart Current Session**: Reset current phase to full duration

### Notification Actions
- **Skip Break**: Jump directly to next work session
- **Snooze 10m**: Delay for 10 minutes, then resume where you left off

### Tips
- Enable **Start at Login** in Settings for automatic startup
- Use **Respect Focus Mode** to silence sounds during Do Not Disturb
- Add custom sounds via the "Browse..." button in Sound Settings
- Track your progress in the Statistics tab
- Aim for the weekly goal of 35 completed work cycles

## Code Quality & Testing

### Testing Philosophy
- Unit tests for all business logic
- Edge case coverage (sleep/wake, clock changes, time zones)
- State restoration validation
- Statistics calculation verification

### Design Patterns
- **Dependency Injection**: Services are injected, making testing easy
- **Protocol-Oriented**: All services have protocol interfaces
- **Separation of Concerns**: Clear boundaries between UI, logic, and persistence
- **Reactive Programming**: Combine for state propagation

### Error Handling
- Graceful degradation when permissions denied
- Robust time calculation handling negative elapsed time
- Safe state restoration with fallbacks

## Contributing

Contributions are welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for development guidelines.

### Development Setup
1. Fork and clone the repository
2. Create a feature branch: `git checkout -b feature/your-feature`
3. Make your changes with tests
4. Ensure all tests pass: `⌘U`
5. Submit a pull request

### Code Style
- Follow Swift API Design Guidelines
- Use meaningful variable names
- Add comments for complex logic
- Write unit tests for new features

## Architecture Deep Dive

For detailed technical documentation, see [ARCHITECTURE.md](ARCHITECTURE.md).

Topics covered:
- Timer state machine implementation
- Snooze logic and state preservation
- Statistics calculation and streak tracking
- Sleep/wake handling
- Notification category setup

## License

MIT License - see [LICENSE](LICENSE) for details.

## Acknowledgments

- Built as a learning project to demonstrate modern Swift and macOS development
- Inspired by the Pomodoro Technique and wellness research on regular breaks
- Sound effects from system resources and public domain

---

**Portfolio Project**: This codebase demonstrates:
- ✅ Modern Swift 6 patterns
- ✅ SwiftUI + AppKit integration
- ✅ Reactive state management with Combine
- ✅ Protocol-oriented architecture
- ✅ Comprehensive unit testing
- ✅ Edge case handling
- ✅ macOS-specific APIs (notifications, menu bar, login items)
