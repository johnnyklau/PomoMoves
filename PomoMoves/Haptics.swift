import UIKit
import PomoCore

struct UIKitHaptics: HapticsPlaying {
    func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}
