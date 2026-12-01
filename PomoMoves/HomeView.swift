import PomoCore
import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var showingLibrary = false
    @State private var showingInsights = false

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .top) {
                VStack {
                    // Text("POMO · MOVES").eyebrow()
                    //     .padding(.top, 20)
                    //     .padding(.leading,10)

                    Image("Logo").resizable().frame(width: 100, height: 100)
                }

                Spacer()

                HStack(spacing: 10) {
                    Button {
                        showingLibrary = true
                    } label: {
                        Text("Exercises")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(Theme.surface, in: Capsule())
                    }
                    Button {
                        showingInsights = true
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .frame(width: 44, height: 44)
                            .background(Theme.surface, in: Circle())
                    }
                    .accessibilityLabel("Insights")
                }
                .padding(.top, 8)
            }
            Spacer()

            VStack(alignment: .leading, spacing: 1) {
                Text("Ready to focus?")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .kerning(-1)

                Text(
                    "25 minutes of deep focus, then one move to get you up and going."
                )
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.text(0.68))
                .frame(maxWidth: 280, alignment: .leading)
            }.padding(.bottom, 20)

            Button {
                model.startFocus()
            } label: {
                HStack(spacing: 10) {
                    Text("START")
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(Theme.onGold)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(Theme.gold, in: RoundedRectangle(cornerRadius: 18))
            }

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .purpleScreen()
        .sheet(isPresented: $showingLibrary) {
            LibraryView()
        }
        .sheet(isPresented: $showingInsights) {
            InsightsView()
        }
    }
}

#Preview {
    HomeView()
        .environment(AppModel())
        .modelContainer(for: Exercise.self, inMemory: true)
}
