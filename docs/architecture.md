# Architecture

PomoMoves is a SwiftUI app for iOS 17+ (iPhone, portrait, dark mode). A
session cycles **focus (25 min) → ready → break move (5 min rest) → focus…**.

## Layout

```
PomoCore/                 Swift package: platform-independent logic, tested with `swift test`
  Sources/PomoCore/
    AppModel.swift          session state machine, timer, weighted exercise picker
    Exercise.swift          SwiftData @Model + first-launch samples
    MediaSelection.swift    add/edit form's media choice → what to save/delete
    ExerciseSaver.swift     commits the add/edit form: import, write, then clean up files
    NotificationScheduler.swift  end-of-phase alerts (+ NotificationCenterClient seam)
    SessionEffects.swift    protocols for Live Activity + haptics, with no-op defaults
  Tests/PomoCoreTests/

PomoMoves/                App target (views + iOS-only adapters)
  PomodoroWorkoutApp.swift  entry point: builds AppModel with the real adapters, SwiftData container
  RootView.swift            Home + full-screen session cover; seeds samples on first launch
  HomeView / SessionView / LibraryView / AddExerciseView / InsightsView
  LiveActivityManager.swift ActivityKit adapter (ActivityKitLiveActivity)
  Haptics.swift             UIKit adapter (UIKitHaptics)
  MediaStore.swift          video files in Documents/Videos, poster frames (MediaStoreFiles adapter)
  CameraCapture.swift       UIImagePickerController bridge
  Theme.swift               purple/gold palette and shared modifiers

PomoMovesWidget/          Live Activity UI (Lock Screen + Dynamic Island)
PomoWorkoutShared/        PomoTimerAttributes, compiled into both app and widget
PomoMovesTests/           thin app-hosted tests (only what needs the app sandbox)
PomoMovesUITests/         XCUITest smoke tests
```

## Key decisions

- **One `@Observable AppModel`** owns the session, created in `PomodoroWorkoutApp`
  and shared through `.environment`. The session cover is driven by `model.phase`.
- **Timing derives from a stored end date**, not a decremented counter, so it stays
  correct across backgrounding; `syncAfterForeground()` catches up on return.
- **System side effects are injected** (`NotificationScheduler`, `LiveActivitySyncing`,
  `HapticsPlaying`, `randomUnit`). Defaults are inert, so previews and tests touch
  nothing real; the app passes the real adapters.
- **Exercises live in SwiftData** and views read them with `@Query`. `AppModel` only
  writes `lastShown` when it draws an exercise. Videos are files on disk; only the
  filename is stored. The entity name must stay `Exercise` (shipped stores depend on it).
- **Weighted picker**: weight = 1 + hours since last shown (never shown = 120); the
  previous break's exercise is damped ×0.1.
- **Session state is not persisted.** On launch the app ends any leftover Live
  Activity and pending notifications from a killed session.

See [testing.md](testing.md) for how tests are layered.
