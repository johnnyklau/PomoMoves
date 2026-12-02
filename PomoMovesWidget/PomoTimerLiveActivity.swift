import ActivityKit
import WidgetKit
import SwiftUI

/// Lock Screen + Dynamic Island presentation for the running focus/break
/// timer — mirrors the app's own Theme colors (duplicated here since the
/// widget extension can't import the app target's Theme.swift).
private enum WidgetTheme {
    static let purple = Color(red: 0.3529411765, green: 0.1803921569, blue: 0.7764705882)
    static let gold = Color(red: 1.0, green: 0.7607843137, blue: 0.2941176471)
}

struct PomoTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PomoTimerAttributes.self) { context in
            LockScreenView(context: context)
                .activityBackgroundTint(WidgetTheme.purple)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.state.phaseLabel.uppercased())
                        .font(.caption2.bold())
                        .foregroundStyle(WidgetTheme.gold)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    statusText(context)
                        .font(.title2.monospacedDigit())
                        .foregroundStyle(.white)
                }
            } compactLeading: {
                Image(systemName: iconName(for: context.state))
                    .foregroundStyle(WidgetTheme.gold)
            } compactTrailing: {
                statusText(context)
                    .font(.caption2.monospacedDigit())
                    .frame(width: 46)
            } minimal: {
                Image(systemName: iconName(for: context.state))
                    .foregroundStyle(WidgetTheme.gold)
            }
        }
    }

    private func iconName(for state: PomoTimerAttributes.ContentState) -> String {
        state.phaseLabel == "Break" ? "figure.run" : "timer"
    }

    @ViewBuilder
    private func statusText(_ context: ActivityViewContext<PomoTimerAttributes>) -> some View {
        if context.state.phaseLabel == "Ready" {
            Text("Time's up!")
        } else if context.state.isPaused {
            Text("Paused")
        } else if context.state.endDate > .now, !context.isStale {
            Text(timerInterval: Date.now...context.state.endDate, countsDown: true)
        } else if context.state.phaseLabel == "Break" {
            Text("Free rest")
        } else {
            Text("Done")
        }
    }
}

private struct LockScreenView: View {
    let context: ActivityViewContext<PomoTimerAttributes>

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(context.state.phaseLabel.uppercased())
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(WidgetTheme.gold)

                statusText
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
            }

            Spacer()

            Image(systemName: context.state.phaseLabel == "Break" ? "figure.run.circle.fill" : "timer.circle.fill")
                .font(.system(size: 36))
                .foregroundStyle(WidgetTheme.gold)
        }
        .padding(20)
    }

    @ViewBuilder
    private var statusText: some View {
        if context.state.phaseLabel == "Ready" {
            Text("Time's up!")
        } else if context.state.isPaused {
            Text("Paused")
        } else if context.state.endDate > .now, !context.isStale {
            Text(timerInterval: Date.now...context.state.endDate, countsDown: true)
        } else if context.state.phaseLabel == "Break" {
            Text("Free rest")
        } else {
            Text("Done")
        }
    }
}
