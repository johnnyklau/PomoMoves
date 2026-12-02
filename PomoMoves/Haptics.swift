import PomoCore
import UIKit

struct UIKitHaptics: HapticsPlaying {
    func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}
