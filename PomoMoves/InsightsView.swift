import SwiftUI

/// Insights — a heading, a highlighted line, and a large editable notes area.
struct InsightsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("INSIGHTS").eyebrow()
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.text(0.6))
                            .padding(8)
                            .background(Theme.surface, in: Circle())
                    }
                    .accessibilityLabel("Close")
                }

                Text("Why PomoMoves?")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .kerning(-1)
                    .padding(.top, 8)

                Text(
                    "Do you consider yourself an active person? How often do you go to the gym, play a sport, or walk for 10 kilometers?\n\nThe truth is, even if you do all of this, spending the rest of your time sedentary doesn't erase the health risks of staying inactive. \n\nIf this sounds like you, you're what's called an _active couch potato_."
                )
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text(0.85))
                .lineSpacing(6)
                .padding(.top, 22)

                Text(
                    "“The term _active couch potato_ describes a person who meets or exceeds the daily recommended exercise guidelines, but spends the rest of their day sitting or loafing around.”"
                )
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Theme.gold)
                .lineSpacing(4)
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle().fill(Theme.gold).frame(width: 3)
                }
                .padding(.vertical, 22)

                Text(
                    "There are many emerging studies about the issues with long periods of sitting down. Really. The scariest thing you own in your home is your chair. \n\nBut it doesn't have to be that way. A quick routine inbetween periods of sitting can restore critical biological functions and refresh your cognitive and emotional state.\n\nThat's why PomoMoves is here. We'll notify you every 25 minutes to get up, and we'll give you a random exercise to do during your 5 minute break. You don't need to do the exercise for the entire 5 minutes, but get off that chair and stay on your feet for the entire time.\n\nYou can adjust the exercises according to your needs, whether you need to remain at your desk or whether you can leave, but the important thing is to break up these long periods of sitting."
                )
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.text(0.85))
                .lineSpacing(6)
                .padding(.top, 12)

                Text("Optimize your focus and productivity, and boost your metabolic health and weight loss.")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.gold)
                    .lineSpacing(4)
                    .padding(.vertical, 22)
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 28)
            .padding(.top, 30)
        }
        .purpleScreen()
    }
}

#Preview {
    InsightsView()
}
