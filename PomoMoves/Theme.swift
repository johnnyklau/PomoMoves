import SwiftUI

/// Flat purple + gold palette lifted from the design (option 4a).
enum Theme {
    static let purple      = Color(hex: 0x5A2EC6)   // primary ground
    static let surface     = Color(hex: 0x4A22AB)   // cards / inputs
    static let surfaceDeep = Color(hex: 0x3F1C97)   // thumbnails
    static let gold        = Color(hex: 0xFFC24B)   // accent
    static let onGold      = Color(hex: 0x3A1D8A)   // text on gold

    static let text        = Color.white
    static func text(_ opacity: Double) -> Color { Color.white.opacity(opacity) }
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8)  & 0xFF) / 255,
            blue:  Double(hex & 0xFF)         / 255,
            opacity: alpha
        )
    }
}

extension Text {
    /// Uppercase gold eyebrow label used across screens.
    func eyebrow() -> some View {
        self.font(.system(size: 12, weight: .bold))
            .tracking(2.4)
            .foregroundStyle(Theme.gold)
    }
}

/// Full-bleed purple background helper.
struct PurpleBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.purple.ignoresSafeArea())
    }
}
extension View {
    func purpleScreen() -> some View { modifier(PurpleBackground()) }
}
