import QuartzCore

// A thin plum wash at the edge of the field, below speech and controls.
// Sample the cartridge envelope directly, even when a display drops a tick.
final class PoisonWash {
  private let ink = CAGradientLayer()

  init() {
    ink.type = .radial
    ink.startPoint = CGPoint(x: 0.5, y: 0.5)
    ink.endPoint = CGPoint(x: 1.16, y: 1.16)
    ink.colors = [0.035, 0.08, 0.21].map {
      CGColor(srgbRed: 0.48, green: 0.15, blue: 0.49, alpha: $0)
    }
    ink.opacity = 0
  }

  func update(_ pulse: Float, on screen: CALayer) {
    guard pulse > 0 || ink.opacity > 0 else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    if ink.superlayer == nil { screen.addSublayer(ink) }
    ink.frame = screen.bounds
    ink.opacity = pulse
    CATransaction.commit()
  }
}
