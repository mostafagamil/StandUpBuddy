# Contributing to StandUp Buddy

Thank you for your interest in contributing to StandUp Buddy! This document provides guidelines and instructions for contributing to the project.

## Table of Contents
- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [Project Structure](#project-structure)
- [Coding Standards](#coding-standards)
- [Testing Guidelines](#testing-guidelines)
- [Pull Request Process](#pull-request-process)
- [Areas for Contribution](#areas-for-contribution)

## Getting Started

### Prerequisites
- **macOS 15.0+** (Sequoia 26.0 compatible)
- **Xcode 16.0+**
- **Swift 5.0+**
- Basic understanding of SwiftUI, AppKit, and Combine
- Familiarity with macOS app development

### First Steps
1. Fork the repository on GitHub
2. Clone your fork locally:
   ```bash
   git clone https://github.com/YOUR_USERNAME/StandUpBuddy.git
   cd StandUpBuddy
   ```
3. Open the project in Xcode:
   ```bash
   open StandUpBuddy.xcodeproj
   ```
4. Build and run (`⌘R`) to ensure everything works
5. Run tests (`⌘U`) to verify test suite passes

## Development Setup

### Building the Project
1. Select the `StandUpBuddy` scheme
2. Choose "My Mac" as the destination
3. Press `⌘R` to build and run
4. The app will appear in your menu bar

### Running Tests
```bash
# Via Xcode
⌘U

# Via command line
xcodebuild test -project StandUpBuddy.xcodeproj -scheme StandUpBuddy
```

### Debugging
- **Breakpoints**: Set breakpoints in key methods (`tick()`, `handlePhaseEnd()`, etc.)
- **Print statements**: Already included for debugging (look for 📤, ✅, ❌ emojis)
- **State inspection**: Check `~/Library/Application Support/com.standupbuddy.StandUpBuddy/` for persisted state files

## Project Structure

```
StandUpBuddy/
├── StandUpBuddy/              # Main application
│   ├── Models/                # Data models (AppState, Settings, Statistics)
│   ├── Services/              # Business logic (TimerService, NotificationService, etc.)
│   ├── MenuBar/               # Menu bar UI (StatusItemController)
│   ├── Preferences/           # Settings window (PreferencesWindow, SoundPickerView)
│   ├── Utils/                 # Utility classes
│   ├── Resources/             # Assets, sounds
│   └── StandUpBuddyApp.swift  # App entry point
├── StandUpBuddyTests/         # Unit tests
├── README.md                  # Project overview
├── ARCHITECTURE.md            # Detailed technical documentation
└── CONTRIBUTING.md            # This file
```

### Key Files to Understand
1. **TimerService.swift** (425 lines) - Core timer logic, state machine
2. **PreferencesWindow.swift** (495 lines) - Settings and statistics UI
3. **NotificationService.swift** (180 lines) - macOS notification handling
4. **AppState.swift** - Timer state model
5. **Statistics.swift** - Progress tracking model

## Coding Standards

### Swift Style Guide
Follow [Swift API Design Guidelines](https://swift.org/documentation/api-design-guidelines/).

### Naming Conventions
- **Variables/Properties**: `camelCase` (e.g., `timerService`, `isRunning`)
- **Types**: `PascalCase` (e.g., `TimerService`, `AppState`)
- **Protocols**: Use descriptive names, often ending in `Protocol` (e.g., `TimerServiceProtocol`)
- **Files**: Match the primary type name (e.g., `TimerService.swift`)

### Code Organization
```swift
// MARK: - Public Interface
// Public methods here

// MARK: - Private Methods
// Private helper methods here

// MARK: - Delegate Methods
// Protocol conformance here
```

### Comments
- **Header comments**: Every file should have a header describing its purpose
- **Complex logic**: Add comments explaining "why", not "what"
- **Public APIs**: Use doc comments (`///`) with parameter descriptions
- **Example**:
  ```swift
  /// Snooze the timer for the specified duration, preserving current state.
  ///
  /// - Parameter minutes: How long to snooze (typically 5, 10, 15, or 30 minutes)
  ///
  /// ## Behavior
  /// - Saves current phase (work/break) and remaining time
  /// - Enters snoozed state for the specified duration
  /// - After snooze ends, resumes exactly where you left off
  func snooze(minutes: Int) {
      // Implementation
  }
  ```

### Formatting
- **Indentation**: 4 spaces (no tabs)
- **Line Length**: Aim for 100 characters, max 120
- **Braces**: Opening brace on same line
  ```swift
  if condition {
      // code
  }
  ```
- **Whitespace**: One blank line between methods

### Error Handling
- Use `Result` types or throwing functions for expected errors
- Print errors with descriptive messages:
  ```swift
  print("❌ Failed to save state: \(error.localizedDescription)")
  ```
- Provide user-facing error messages when appropriate

## Testing Guidelines

### Test Coverage Requirements
- **All new features** must include unit tests
- **Bug fixes** should include regression tests
- Aim for **80%+ code coverage** for business logic

### Test Structure
```swift
class MyServiceTests: XCTestCase {
    var serviceUnderTest: MyService!
    var mockDependency: MockDependency!

    override func setUp() {
        super.setUp()
        mockDependency = MockDependency()
        serviceUnderTest = MyService(dependency: mockDependency)
    }

    override func tearDown() {
        serviceUnderTest = nil
        mockDependency = nil
        super.tearDown()
    }

    func testSpecificBehavior() {
        // Given
        let input = ...

        // When
        let result = serviceUnderTest.method(input)

        // Then
        XCTAssertEqual(result, expected)
    }
}
```

### Test Naming
- Use descriptive names: `testSnoozePreservesRemainingTime()`
- Follow pattern: `test[MethodName][Scenario][ExpectedResult]`

### What to Test
- ✅ **Public API behavior**
- ✅ **Edge cases** (empty input, negative numbers, nil values)
- ✅ **State transitions**
- ✅ **Error handling**
- ❌ **Implementation details** (private methods tested indirectly)
- ❌ **UI rendering** (focus on logic, not SwiftUI views)

### Running Specific Tests
```bash
# Single test
xcodebuild test -project StandUpBuddy.xcodeproj -scheme StandUpBuddy -only-testing:StandUpBuddyTests/TimerServiceTests/testSnooze

# Test class
xcodebuild test -project StandUpBuddy.xcodeproj -scheme StandUpBuddy -only-testing:StandUpBuddyTests/TimerServiceTests
```

## Pull Request Process

### Before Submitting
1. ✅ **All tests pass** (`⌘U` shows all green)
2. ✅ **No compiler warnings**
3. ✅ **Code follows style guidelines**
4. ✅ **New code has tests**
5. ✅ **Documentation updated** (if adding features)
6. ✅ **Commit messages are clear**

### Creating a Pull Request
1. Create a feature branch:
   ```bash
   git checkout -b feature/your-feature-name
   ```
2. Make your changes with clear commits:
   ```bash
   git commit -m "Add snooze duration customization"
   ```
3. Push to your fork:
   ```bash
   git push origin feature/your-feature-name
   ```
4. Open a pull request on GitHub

### PR Description Template
```markdown
## Description
Brief description of changes

## Motivation
Why is this change needed? What problem does it solve?

## Changes
- Bullet list of specific changes
- Modified files and their purpose

## Testing
- How was this tested?
- Which test cases were added?

## Screenshots (if UI changes)
[Include screenshots if applicable]

## Checklist
- [ ] Tests pass
- [ ] No compiler warnings
- [ ] Code follows style guide
- [ ] Documentation updated
```

### Review Process
1. Maintainer reviews your code
2. Feedback provided (if needed)
3. You address feedback with additional commits
4. Once approved, PR is merged

## Areas for Contribution

### Good First Issues
- 🟢 Add new wellness tips to notification messages
- 🟢 Add more built-in sound options
- 🟢 Improve error messages
- 🟢 Fix typos in UI or documentation
- 🟢 Add unit tests for uncovered code

### Feature Requests
- 🟡 Visual charts for statistics (requires chart library integration)
- 🟡 Custom themes/colors
- 🟡 Export statistics to CSV
- 🟡 Keyboard shortcuts for menu actions
- 🟡 Customizable weekly goals

### Advanced Contributions
- 🔴 Calendar integration (skip breaks during meetings)
- 🔴 WidgetKit support
- 🔴 Health app integration
- 🔴 Multiple timer profiles
- 🔴 Guided break activities

### Bug Fixes
Check the [Issues](https://github.com/yourname/StandUpBuddy/issues) page for open bugs.

### Documentation
- Improve code comments
- Add examples to ARCHITECTURE.md
- Create tutorial videos/blog posts
- Translate documentation to other languages

## Code Review Checklist

When reviewing PRs, check for:

### Functionality
- [ ] Feature works as described
- [ ] No regressions (existing features still work)
- [ ] Edge cases handled

### Code Quality
- [ ] Follows Swift conventions
- [ ] No code duplication
- [ ] Proper error handling
- [ ] Good variable naming

### Testing
- [ ] New tests added for new code
- [ ] Tests are meaningful (not just checking implementation)
- [ ] All tests pass

### Documentation
- [ ] Public APIs have doc comments
- [ ] Complex logic explained
- [ ] README updated if needed

## Getting Help

### Questions?
- Check [ARCHITECTURE.md](ARCHITECTURE.md) for technical details
- Read inline code comments
- Open a GitHub issue with the `question` label

### Stuck?
- Review existing code for patterns
- Check test files for usage examples
- Ask for clarification in your PR

### Found a Bug?
1. Check if it's already reported in Issues
2. If not, open a new issue with:
   - Steps to reproduce
   - Expected vs actual behavior
   - macOS version
   - Console logs (if applicable)

## License

By contributing, you agree that your contributions will be licensed under the MIT License (see [LICENSE](LICENSE)).

## Recognition

Contributors will be acknowledged in the README and release notes. Thank you for making StandUp Buddy better!

---

**Happy coding!** 🎉

If you have questions about contributing, feel free to open an issue or reach out.
