# PomoWorkout — Architecture Overview

## What the app is
A Pomodoro-technique focus timer that replaces the passive break with a micro-workout: **25 min focus → tap "I'm ready" → one weighted-random exercise is revealed → 5 min break/rest → next focus cycle.** Visual style is a flat purple + gold theme, dark mode forced. Bundle ID `com.HSY.PomoWorkout`, iOS 17+ target, iPhone+iPad, portrait-only.

## File map
```
PomoWorkout/
├── PomodoroWorkoutApp.swift   entry point — owns the single AppModel, injects via .environment
├── RootView.swift             TabView (Home/Library/Insights) + fullScreenCover for SessionView
├── HomeView.swift             landing screen, "Start focus" button
├── SessionView.swift          FocusView / ReadyView / RevealView, switched on model.phase
├── LibraryView.swift          list of exercises, "+" opens AddExerciseView sheet
├── AddExerciseView.swift      add/edit form (PhotosPicker image, camera button is a stub)
├── InsightsView.swift         static placeholder copy + a free-text notes field
├── AppModel.swift             @Observable single source of truth — timer + business logic
├── Exercise.swift             Exercise model + 6 hardcoded sample exercises
├── Theme.swift                purple/gold color palette + shared view modifiers
└── README.md                  author's own notes, including a documented "next steps" list
```
`PomoWorkoutTests/` and `PomoWorkoutUITests/` source files were deleted from disk (staged in git), though the target definitions still exist in `project.pbxproj` — those targets would fail to build as-is since they have no backing source files.

## Architecture
- **State management**: one `@Observable final class AppModel` (Observation framework, not Combine/`ObservableObject`), created once in `PomodoroWorkoutApp` and shared via `@Environment(AppModel.self)`. No other view holds meaningful state except ephemeral form fields in `AddExerciseView` and a presentation `Bool` in `LibraryView`.
- **Navigation**: `RootView`'s `TabView` is the persistent shell; `SessionView` is presented via `.fullScreenCover` whenever `model.phase != .idle` — driven entirely by model state, not a NavigationStack push. `LibraryView → AddExerciseView` is the one `.sheet` presentation.
- **Timer/session logic** (`AppModel`): phase machine `.idle → .focus → .ready → .breakRest → .idle...`, fixed 25 min focus / 5 min break, a per-second `Timer`, pause/resume, haptic feedback on phase transitions, and a cycle counter.
- **Exercise picker** (`AppModel.weightedRandomExercise()`): the most substantial piece of custom logic — weight = `1 + hoursSinceLastShown` (unseen exercises get weight 120), and the most-recently-shown exercise has its weight cut to ×0.1 to avoid immediate repeats; a cumulative-weight random draw picks the next exercise.
- **Data model** (`Exercise.swift`): `Identifiable, Hashable` struct with `id`, `title`, `details`, optional `imageData: Data?`, and `lastShown: Date?`. Seeded from 6 hardcoded bodyweight/desk exercises.
- **Design system** (`Theme.swift`): hardcoded hex palette (purple background, gold accent), shared `Text.eyebrow()` label style, and a `purpleScreen()` view modifier used on every screen.

## Known gaps (self-documented in the README, not bugs)
- **No persistence** — `AppModel` is pure in-memory; the exercise library and notes reset on every relaunch. README suggests SwiftData (`@Model`/`@Query`) or UserDefaults/JSON as the next step.
- **Insights screen is static** — the "18 focus cycles / 12 exercises" copy is hardcoded placeholder text, not computed from real `cycle`/`lastShown` data.
- **Camera capture is a stub** — the "Take" button in `AddExerciseView` has no `UIImagePickerController`/AVFoundation wiring yet.
- **Video not modeled** — only optional image `Data`; would need a `mediaIsVideo` flag + file URL + `AVPlayer`.
- **Timer isn't background-accurate** — `Timer` pauses when the app backgrounds; would need a stored target `Date` recomputed on `scenePhase` change plus a `UNUserNotification`.
- **Edit-exercise flow is half-wired** — `AddExerciseView` supports an `editing:` mode, but `LibraryView` never invokes it (rows aren't tappable), so only "add new" is currently reachable.
- **Test targets are orphaned** — `PomoWorkoutTests`/`PomoWorkoutUITests` still exist as build targets in `project.pbxproj` but their source files were deleted; the project would need those targets removed (or repopulated) to build cleanly with tests.
