import SwiftUI

/// Insights — a heading, a highlighted line, and a large editable notes area.
struct InsightsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("INSIGHTS").eyebrow()

                Text("This week")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .kerning(-1)
                    .padding(.top, 8)

                Text("You ran 18 focus cycles and moved through 12 different exercises — your steadiest week yet. Mornings are clearly your zone: nearly two-thirds of your sessions landed before noon, and you almost never skipped the break.")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.text(0.85))
                    .lineSpacing(6)
                    .padding(.top, 22)

                Text("“Small movements, done often, beat the workout you keep putting off.”")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.gold)
                    .lineSpacing(4)
                    .padding(.leading, 16)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Theme.gold).frame(width: 3)
                    }
                    .padding(.vertical, 22)

                Text("YOUR NOTES")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.gold)
                    .padding(.bottom, 9)

                ZStack(alignment: .topLeading) {
                    if model.notes.isEmpty {
                        Text("Jot down how the movement breaks are landing, which exercises you dread, which you look forward to, and anything you'd change next week…")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.text(0.5))
                            .lineSpacing(5)
                            .padding(.horizontal, 20)
                            .padding(.top, 22)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $model.notes)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                        .tint(Theme.gold)
                        .lineSpacing(5)
                        .frame(minHeight: 200)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 15)
                }
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Theme.text(0.16), lineWidth: 1)
                )
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)
        }
        .purpleScreen()
    }
}

#Preview {
    InsightsView().environment(AppModel())
}
