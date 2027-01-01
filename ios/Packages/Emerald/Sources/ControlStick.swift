import UIKit
import os

final class Stick: UIView {
  var changed: ((V2) -> Void)?
  private let surface = CAMetalLayer()
  private var finger: UITouch?
  private var centerPoint = CGPoint.zero
  private var target = CGPoint.zero, shown = CGPoint.zero
  private var way = -1
  private var letGo = 0.0, thrown = CGPoint.zero
  private var link: CADisplayLink?
  private var pending = 0, stale = false
  private let detent = UISelectionFeedbackGenerator()
  private let rest = UIImpactFeedbackGenerator(style: .soft)
  /// What the path traced pictures have that the live ones lack, for the current size.
  private var correction: [MTLTexture]?
  private var design: ControlDesign?
  private var asked: ControlDesign?
  private let interest = OSAllocatedUnfairLock<ControlDesign?>(initialState: nil)

  override init(frame: CGRect) {
    super.init(frame: frame)
    isOpaque = false
    surface.device = ControlStudio.shared?.device
    surface.pixelFormat = .bgra8Unorm
    surface.isOpaque = false
    surface.framebufferOnly = true
    layer.addSublayer(surface)
    accessibilityIdentifier = "Move"
    isAccessibilityElement = true
    accessibilityLabel = "Move"
    accessibilityTraits = .allowsDirectInteraction
    let center = NotificationCenter.default
    for name in [
      UIApplication.didBecomeActiveNotification,
      UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
    ] {
      center.addObserver(self, selector: #selector(dress), name: name, object: nil)
    }
  }
  required init?(coder: NSCoder) { fatalError() }
  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    bounds.insetBy(dx: -24, dy: -18).contains(point)
  }
  override func layoutSubviews() {
    super.layoutSubviews()
    let w = bounds.width
    centerPoint = CGPoint(x: w / 2, y: w / 2)
    let frame = bounds.insetBy(dx: -ControlDesign.margin, dy: -ControlDesign.margin)
    let scale = traitCollection.displayScale
    let size = CGSize(width: (frame.width * scale).rounded(), height: (frame.height * scale).rounded())
    guard w > 0, surface.frame != frame || surface.drawableSize != size else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    surface.frame = frame
    surface.contentsScale = scale
    surface.drawableSize = size
    CATransaction.commit()
    dress()
  }
  @objc private func dress() {
    let next = ControlDesign(
      kind: .stick, solid: bounds.size, scale: surface.contentsScale,
      contrast: UIAccessibility.isDarkerSystemColorsEnabled)
    if next != design {
      design = next
      correction = nil
    }
    render()
    guard correction == nil, asked != next, let studio = ControlStudio.shared, bounds.width > 0 else { return }
    asked = next
    interest.withLock { $0 = next }
    studio.draw(next, wanted: { [interest] in interest.withLock { $0 == next } }) { [weak self] pictures, _ in
      guard let self, design == next else { return }
      asked = nil
      guard let pictures else {
        // Called off by a quick turn there and back, or by leaving the app.
        if UIApplication.shared.applicationState == .active { perform(#selector(dress), with: nil, afterDelay: 0.3) }
        return
      }
      correction = studio.correction(pictures, next)
      render()
    }
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard finger == nil else { return }
    finger = touches.first
    detent.prepare()
    touchesMoved(touches, with: event)
  }
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    guard let t = finger, touches.contains(t) else { return }
    let p = t.location(in: self)
    let dx = p.x - centerPoint.x
    let dy = p.y - centerPoint.y
    let r = bounds.width * 0.31
    let scale = max(r, hypot(dx, dy))
    changed?(V2(Float(dx / scale), Float(dy / scale)))
    target = CGPoint(x: dx / scale, y: dy / scale)
    turn()
    follow()
    animate()
    render()
  }
  func release() {
    let held = finger != nil
    finger = nil
    changed?(.zero)
    target = .zero
    way = -1
    guard held else { return }
    if hypot(shown.x, shown.y) > 0.3 { rest.impactOccurred(intensity: 0.38) }
    letGo = CACurrentMediaTime()
    thrown = shown
    animate()
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    if let finger, touches.contains(finger) { release() }
  }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    if let finger, touches.contains(finger) { release() }
  }

  /// One light detent each time the cartridge would read a new direction. A little
  /// stickiness on the diagonals stops it chattering.
  private func turn() {
    let x = target.x, y = target.y, reach = hypot(x, y)
    var next = way
    if reach < (way < 0 ? 0.42 : 0.36) {
      next = -1
    } else {
      let bias: CGFloat = way < 0 ? 0 : way % 2 == 1 ? 0.07 : -0.07
      next = abs(x) + bias > abs(y) ? (x > 0 ? 1 : 3) : (y > 0 ? 2 : 0)
    }
    guard next != way else { return }
    way = next
    if next >= 0 {
      detent.selectionChanged()
      detent.prepare()
    }
  }
  private func follow() {
    shown.x += (target.x - shown.x) * 0.72
    shown.y += (target.y - shown.y) * 0.72
  }
  private func animate() {
    guard link == nil else { return }
    let l = CADisplayLink(target: self, selector: #selector(step))
    l.add(to: .main, forMode: .common)
    link = l
  }
  @objc private func step(_ sender: CADisplayLink) {
    var settled = false
    if finger != nil {
      follow()
      settled = hypot(target.x - shown.x, target.y - shown.y) < 0.004
    } else if UIAccessibility.isReduceMotionEnabled {
      shown = .zero
      settled = true
    } else {
      let t = CGFloat(max(0, sender.targetTimestamp - letGo))
      let k = exp(-19 * t) * (cos(29 * t) + 0.65 * sin(29 * t))
      shown = CGPoint(x: thrown.x * k, y: thrown.y * k)
      settled = t > 0.3
      if settled { shown = .zero }
    }
    if settled {
      link?.invalidate()
      link = nil
    }
    render()
  }
  private func render() {
    guard let design, let studio = ControlStudio.shared,
      UIApplication.shared.applicationState != .background
    else { return }
    // Never wait here for a drawable. A late frame picks up the newest position.
    guard pending < 2 else {
      stale = true
      return
    }
    pending += 1
    let sent = studio.draw(
      design.scene(tilt: SIMD2(Float(shown.x), Float(shown.y))), correction,
      samples: link == nil ? 4 : 2, on: surface
    ) { [weak self] _ in
      guard let self else { return }
      pending -= 1
      if stale {
        stale = false
        render()
      }
    }
    if !sent { pending -= 1 }
  }
}
