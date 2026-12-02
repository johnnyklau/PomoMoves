import AVFoundation
import PomoCore
import SwiftData
import SwiftUI

/// Hosts the running session and switches between the focus timer, the
/// time's-up alert, and the exercise reveal.
struct SessionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            switch model.phase {
            case .focus: FocusView()
            case .ready: ReadyView()
            case .breakRest:
                // reveal() sets the exercise before entering the break.
                if let exercise = model.currentExercise {
                    RevealView(exercise: exercise)
                }
            case .idle: Color.clear
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.phase)
    }
}

// MARK: - Focus timer

struct FocusView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query private var exercises: [Exercise]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    model.endSession()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.text(0.6))
                }
                Spacer()
                Text("FOCUS · CYCLE \(model.cycle)").eyebrow()
                Spacer()
                Button {
                    model.reveal(from: exercises, context: context)
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.purple)
                        .padding(10)
                        .background(Theme.gold, in: Capsule())
                }
                .accessibilityLabel("Skip to exercise")
            }
            .padding(.horizontal, 4)

            Spacer()

            Text("PAUSED")
                .eyebrow()
                .opacity(model.isPaused ? 1 : 0)
                .padding(.bottom, 8)
                .animation(.easeInOut(duration: 0.2), value: model.isPaused)

            Text(model.timeString)
                .font(.system(size: 88, weight: .semibold))
                .foregroundStyle(model.isPaused ? Theme.text(0.4) : Theme.text)
                .kerning(-2)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.default, value: model.secondsRemaining)
                .animation(.easeInOut(duration: 0.2), value: model.isPaused)

            // Thin progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.text(0.22))
                    Capsule().fill(model.isPaused ? Theme.text(0.35) : Theme.gold)
                        .frame(width: geo.size.width * model.progress)
                        .animation(.easeInOut(duration: 0.2), value: model.isPaused)
                }
            }
            .frame(width: 270, height: 4)
            .padding(.top, 32)

            Text("When it ends, one random exercise for your break.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.text(0.62))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 230)
                .padding(.top, 32)

            Spacer()

            Button {
                model.togglePause()
            } label: {
                Text(model.isPaused ? "Resume" : "Pause")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.onGold)
                    .frame(maxWidth: 210, minHeight: 52)
                    .background(
                        Theme.gold,
                        in: RoundedRectangle(cornerRadius: 15)
                    )
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 24)
        .purpleScreen()
    }
}

// MARK: - Time's-up alert

struct ReadyView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query private var exercises: [Exercise]

    var body: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Circle().fill(Theme.gold).frame(width: 60, height: 60)
                Image(systemName: "checkmark")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.onGold)
            }

            Text("TIME'S UP").eyebrow()

            Text("Nice work.\nBreak time.")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .kerning(-1)

            Text(
                "You focused for 25 minutes. Reveal your exercise when you're on your feet."
            )
            .font(.system(size: 14, weight: .regular))
            .foregroundStyle(Theme.text(0.65))
            .multilineTextAlignment(.center)
            .frame(maxWidth: 250)

            Spacer()

            Button {
                model.reveal(from: exercises, context: context)
            } label: {
                HStack(spacing: 8) {
                    Text("I'm ready")
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(Theme.onGold)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Theme.gold, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 24)
        .purpleScreen()
    }
}

// MARK: - Exercise reveal

struct RevealView: View {
    @Environment(AppModel.self) private var model
    let exercise: Exercise
    @State private var heroImage: UIImage?

    private var isRestOver: Bool { model.secondsRemaining <= 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Greedy — absorbs all space the bottom content doesn't need.
            heroMedia
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Intrinsically sized — only as tall as its content requires.
            VStack(alignment: .leading, spacing: 0) {
                Text("YOUR BREAK MOVE").eyebrow()
                    .padding(.top, 22)

                Text(exercise.title)
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .kerning(-1)
                    .padding(.top, 10)

                Text(exercise.details)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.text(0.72))
                    .lineSpacing(4)
                    .padding(.top, 14)

                Button {
                    model.startNextFocus()
                } label: {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 15)
                                .fill(Theme.text(0.15))
                            RoundedRectangle(cornerRadius: 15)
                                .fill(Theme.gold)
                                .frame(width: geo.size.width * model.progress)
                                .animation(.linear(duration: 1), value: model.progress)
                            Text(
                                isRestOver
                                    ? "Start next focus"
                                    : "Start next focus (\(model.timeString))"
                            )
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(isRestOver ? Theme.onGold : Theme.text)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 54)
                }
                .disabled(!isRestOver)
                // Static label — the visible text updates every second with
                // the countdown, which would otherwise make VoiceOver
                // re-announce this button once a second while it's focused.
                .accessibilityLabel("Start next focus")
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 30)
        }
        .purpleScreen()
        .task(id: exercise.imageData) {
            // Decode off the main actor and cache in @State — this view's
            // body re-evaluates every second (the rest countdown), so
            // decoding inline here would re-decode a large photo 300 times
            // over a 5-minute break.
            guard let data = exercise.imageData else {
                heroImage = nil
                return
            }
            heroImage = await Task.detached(priority: .userInitiated) {
                UIImage(data: data)
            }.value
        }
    }

    /// Full-bleed media filling the top half of the screen, extending under
    /// the status bar, with the "BREAK" label and skip-ahead button floating
    /// over it. Only the media+scrim ignore the safe area (a background
    /// bleeding under the status bar); the header stays in normal,
    /// safe-area-respecting layout so it's never obscured or untappable.
    private var heroMedia: some View {
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                // Base shape is sized first, then media is drawn into it via
                // `.overlay` — an image's `.scaledToFill()` reports an
                // oversized "ideal" size for extreme aspect ratios, and with
                // both dimensions here set to `.infinity`, applying `.frame`
                // directly to the media would let that inflated size
                // propagate into the enclosing VStack (same pattern as the
                // `ExerciseMedia` fix, and the `AddExerciseView` preview fix).
                Rectangle()
                    .fill(Theme.surfaceDeep)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        if let url = exercise.videoURL {
                            VideoLoopView(url: url)
                        } else if let heroImage {
                            Image(uiImage: heroImage)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Text("Add a photo/video to be displayed here!")
                                .font(
                                    .system(
                                        size: 14,
                                        weight: .semibold,
                                        design: .monospaced
                                    )
                                )
                                .foregroundStyle(Color(hex: 0xA98FE6))
                        }
                    }
                    .clipped()

                LinearGradient(
                    colors: [.black.opacity(0.45), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 90)
                .allowsHitTesting(false)
            }
            .ignoresSafeArea(edges: .top)

            HStack {
                Text("BREAK")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(2.4)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7)
                    .foregroundStyle(Theme.purple)
                    .background(Theme.gold, in: Capsule())
                Spacer()
                Button {
                    model.startNextFocus()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.purple)
                        .padding(10)
                        .background(Theme.gold, in: Capsule())
                }
                .accessibilityLabel("Start next focus early")
            }
            .padding(.horizontal, 30)
            .padding(.top, 12)
        }
    }
}

/// Rounded media tile — shows the exercise image, or a placeholder.
struct ExerciseMedia: View {
    let exercise: Exercise?
    var cornerRadius: CGFloat = 20

    @State private var image: UIImage?

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Theme.surface)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Text("PHOTO /\nVIDEO")
                        .font(
                            .system(
                                size: 9,
                                weight: .semibold,
                                design: .monospaced
                            )
                        )
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color(hex: 0xA98FE6))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Theme.gold.opacity(0.5), lineWidth: 1.5)
            )
            .task(id: exercise?.imageData) {
                guard let data = exercise?.imageData else {
                    image = nil
                    return
                }
                image = await Task.detached(priority: .userInitiated) {
                    UIImage(data: data)
                }.value
            }
    }
}

/// Silent, looping, chrome-free video preview for a revealed exercise.
/// Deliberately not `AVKit.VideoPlayer` — that always shows playback
/// controls, which is wrong for a decorative auto-loop.
struct VideoLoopView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> LoopingPlayerView {
        LoopingPlayerView(url: url)
    }

    func updateUIView(_ uiView: LoopingPlayerView, context: Context) {}

    final class LoopingPlayerView: UIView {
        private let queuePlayer = AVQueuePlayer()
        private var looper: AVPlayerLooper?
        private let playerLayer = AVPlayerLayer()

        init(url: URL) {
            super.init(frame: .zero)
            playerLayer.videoGravity = .resizeAspectFill
            playerLayer.player = queuePlayer
            layer.addSublayer(playerLayer)

            let item = AVPlayerItem(url: url)
            looper = AVPlayerLooper(player: queuePlayer, templateItem: item)
            queuePlayer.isMuted = true
            queuePlayer.play()
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            playerLayer.frame = bounds
        }

        deinit {
            queuePlayer.pause()
        }
    }
}

#Preview("Focus") {
    FocusView()
        .environment(AppModel())
        .modelContainer(for: Exercise.self, inMemory: true)
}
#Preview("Reveal") {
    let m = AppModel()
    m.secondsRemaining = 292
    return RevealView(exercise: Exercise.makeSamples()[1])
        .environment(m)
        .modelContainer(for: Exercise.self, inMemory: true)
}
