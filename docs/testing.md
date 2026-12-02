# Testing

Two layers. Put each test in the cheapest one that can run it.

| Layer | Where | Runs on | Command | Speed |
|---|---|---|---|---|
| **Core** (default) | `PomoCore/Tests/PomoCoreTests` | Mac, `swift test` | `scripts/test.sh` | ~5 s incremental |
| **iOS-hosted** | `PomoMovesTests` | Simulator, inside the app | `scripts/test.sh ios` | ~40 s build + ~4 s run |

Run `scripts/test.sh all` before committing. UI tests (`PomoMovesUITests`) are not
part of either loop. `scripts/test.sh ui` runs them on a simulator;
CI runs them after every merge to `main`. Before a release, also work through
[the release checklist](release-checklist.md) on a device.

## What goes where

- **PomoCore**: session/timer logic (`AppModel`), the exercise picker, `Exercise`
  (SwiftData), `MediaSelection`, `NotificationScheduler`. No UIKit, ActivityKit or
  AVFoundation, so it builds and tests on macOS.
- **App target**: views and the adapters for iOS-only frameworks: `LiveActivityManager`
  / `ActivityKitLiveActivity`, `UIKitHaptics`, `MediaStore`, `CameraCapture`.
- **PomoMovesTests**: only code that needs the app sandbox or iOS frameworks
  (today: `MediaStore` file handling).

## Rules

- **Warnings are errors.** `scripts/test.sh` fails on any compiler warning, in PomoCore
  and in the app build, locally and in CI. Fix the cause; don't silence it.
- **Formatting is checked.** `scripts/test.sh lint` runs `swift format lint --strict` with
  the repo's `.swift-format`; `all` and CI run it too. Fix findings with
  `swift format format -i -r` on the same paths.
- **PomoCore builds in Swift 6 language mode**, so data-race diagnostics are errors there.
  The app targets stay in Swift 5 mode with the same concurrency settings.
- **Side effects are injected.** `AppModel(notifications:liveActivity:haptics:randomUnit:now:)`
  defaults to inert implementations, so `AppModel()` in a test touches nothing real.
  The app passes the real adapters in `PomodoroWorkoutApp`. A new system dependency
  gets a protocol in PomoCore and an adapter in the app.
- **Time is injected too.** `AppModel` reads the clock only through `now`. Timer tests
  pass a clock they move by hand, then call `syncAfterForeground()`; they never sleep.
- **No statistical tests.** Inject `randomUnit` and assert a specific outcome rather
  than counting results over many random runs.
- **Never call `UNUserNotificationCenter.current()` in core tests**: it crashes outside
  an app bundle. Use `FakeNotificationCenter` or `DisabledNotificationCenter`.
- **The app has three launch modes** (`LaunchMode` in `PomodoroWorkoutApp`), read
  once from the process:
  - `normal`: the on-disk store and the real notifications, Live Activity and haptics.
  - `unitTestHost` (set by XCTest for `PomoMovesTests`): in-memory store, no UI, no
    startup cleanup.
  - `uiTesting` (the `-ui-testing` launch argument; every UI test passes it):
    in-memory store, so each launch starts from the sample exercises whatever the
    simulator holds, and `AppModel()`'s inert defaults, so no real notifications or
    Live Activities are created.
- **`Exercise` must keep the entity name "Exercise".** Shipped stores depend on it;
  `storeEntityKeepsItsShippedName` guards it.
