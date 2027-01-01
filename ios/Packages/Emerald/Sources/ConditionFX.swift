import Foundation
import CoreGraphics

// One annotation per printed effect. The encounter continues to own every
// caption (including clears and scrolls), the command deck and playback rate.
final class ConditionFX {
  struct Page: Equatable {
    let serial: UInt64
    let message, kind, subject, ailment: Int
    let name, label, cause, text: String
    let stage, direction: Int
    let waiting, settled: Bool

    var heading: String {
      cause.isEmpty || cause == label ? name : cause + "  →  " + name
    }

    var total: String {
      guard kind == ConditionStage else { return "" }
      return stage > 0 ? "+\(stage)" : stage < 0 ? "−\(-stage)" : "0"
    }
  }

  private(set) var page: Page?
  private(set) var remaining: Int?
  private var last: ConditionFXState?
  private var serial: UInt64 = 0
  private var requested = false

  func reset() {
    page = nil
    remaining = nil
    last = nil
    requested = false
  }

  private func text<T>(_ value: T) -> String {
    withUnsafeBytes(of: value) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
  }

  private func sameMessage(_ s: ConditionFXState, _ old: ConditionFXState) -> Bool {
    // Treecko can advance twice per display tick. Neither a repeated frame
    // nor the controller -> waitmessage handoff starts a second ink pass.
    s.frame &- old.frame <= 2 && s.script == old.script && s.message == old.message
      && s.player == old.player && s.opponent == old.opponent && s.owner == old.owner
      && s.subject == old.subject && s.offset >= old.offset && s.waitElapsed >= old.waitElapsed
  }

  func sample() {
    var s = ConditionFXState()
    guard conditionFXRead(&s) else {
      reset()
      return
    }
    if let old = last, sameMessage(s, old) {
      if !s.waiting || s.offset != old.offset || s.step != old.step { requested = false }
    } else {
      reset()
      serial &+= 1
    }
    last = s
    // Don't give away the outcome on the first glyph. A real scroll wait
    // settles the first page. Keep its mark through the rest of that line.
    guard !s.printing || s.waiting || page != nil else { return }
    remaining = !s.printing && s.waitDuration > 0 ? Int(s.waitDuration - s.waitElapsed) : nil
    let settled = !s.printing || s.waiting
    let visible = text(s.text)
    if let page, page.waiting == s.waiting, page.settled == settled, page.text == visible { return }
    let cause = text(s.cause)
    page = Page(
      serial: serial, message: Int(s.message), kind: Int(s.kind), subject: Int(s.subject),
      ailment: Int(s.ailment), name: text(s.name),
      label: s.kind == ConditionAbility ? cause : text(s.label), cause: cause,
      text: visible, stage: Int(s.stage), direction: Int(s.direction),
      waiting: s.waiting, settled: settled)
  }

  // A touch can release only its own live printer wait. Never accelerate a
  // timed message, queue through scroll, or confirm a subsequent menu.
  func advance(_ displayed: Page) {
    guard displayed.waiting, displayed == page else { return }
    requested = true
  }

  func input(_ pad: Pad) -> Pad {
    guard requested else { return pad }
    requested = false
    var now = ConditionFXState()
    guard pad.keys == 0, pad.taps == 0, pad.digital == 0, let last,
      conditionFXRead(&now), now.waiting, now.frame == last.frame, sameMessage(now, last),
      now.offset == last.offset, now.step == last.step, text(now.text) == page?.text
    else { return pad }
    var next = pad
    next.taps = 1
    return next
  }

  // Coordinates are in the parent view. App has already inset the field
  // viewport 58 points for controls. The two 61pt vitals sit at safeTop+9.
  // On Duo the banner stays on screen, while choices move across the hinge.
  static func placement(_ layout: Layout, available: CGRect, subject: Int) -> CGRect? {
    let area = available.intersection(layout.screen)
    guard !area.isEmpty, area.width >= 196 else { return nil }
    let field = layout.mode == .field
    let split = layout.mode == .book || layout.mode == .table
    let y = max(layout.screen.minY + 77, area.minY + (field ? 19 : 77))
    let bottom = area.maxY - (split ? 94 : field ? 142 : 8)
    let height = min(56, bottom - y)
    guard height >= 48 else { return nil }
    let margin: CGFloat = field ? 0 : min(10, (area.width - 196) * 0.5)
    let width = min(218, max(196, area.width * 0.53))
    let x = subject == 0 ? area.minX + margin : area.maxX - margin - width
    return CGRect(x: x, y: y, width: width, height: height)
  }
}

#if canImport(UIKit)
import UIKit

private func pigment(_ hex: Int, _ opacity: CGFloat = 1) -> UIColor {
  UIColor(red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
          blue: CGFloat(hex & 255) / 255, alpha: opacity)
}

private extension ConditionFX.Page {
  // Direction is the change just announced. The number is the resulting
  // stage, so a rise from -3 to -2 still gets an upward strike.
  var mark: (symbol: String, tint: UIColor) {
    let gold = pigment(0xffd263), mint = pigment(0x83ffd3), lilac = pigment(0xe4b0ff)
    switch kind {
    case ConditionStage:
      return direction > 0 ? ("chevron.up.2", mint) : ("chevron.down.2", pigment(0xffaa87))
    case ConditionRecovery: return ("checkmark", mint)
    case ConditionItem: return ("bag.fill", gold)
    case ConditionAbility: return ("sparkles", gold)
    case ConditionResidual:
      let tint = ailment == ConditionPoison || ailment == ConditionToxic ? lilac : gold
      return ("clock.arrow.circlepath", tint)
    case ConditionVolatile: return ("shield.lefthalf.filled", gold)
    default:
      switch ailment {
      case ConditionSleep: return ("moon.zzz.fill", pigment(0xb8caff))
      case ConditionPoison, ConditionToxic: return ("drop.fill", lilac)
      case ConditionBurn: return ("flame.fill", pigment(0xff9462))
      case ConditionFreeze: return ("snowflake", pigment(0x99e4ff))
      case ConditionParalysis: return ("bolt.fill", gold)
      case ConditionLove: return ("heart.fill", pigment(0xff9db9))
      default: return ("tornado", lilac)
      }
    }
  }
}

// No full-screen hit veil. Even within this stroke, only a genuine text
// wait takes touches. A timed indication remains readable to VoiceOver.
final class ConditionFXHUD: UIControl {
  private let actor = UILabel(), title = UILabel(), value = UILabel()
  private let crest = UIImageView(), proceed = UIImageView(image: UIImage(systemName: "a.circle"))
  private let feedback = UIImpactFeedbackGenerator(style: .soft)
  private weak var model: ConditionFX?
  private var page: ConditionFX.Page?
  private var pressed: ConditionFX.Page?
  private var places: [CGRect?] = [nil, nil]

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    isOpaque = false
    isAccessibilityElement = true
    accessibilityIdentifier = "Battle condition"
    contentMode = .redraw
    layer.shadowOpacity = 0.29
    layer.shadowOffset = CGSize(width: 0, height: 3)
    layer.shadowRadius = 3
    for v in [actor, title, value, crest, proceed] {
      v.isUserInteractionEnabled = false
      v.isAccessibilityElement = false
      addSubview(v)
    }
    for label in [actor, title, value] {
      label.adjustsFontSizeToFitWidth = true
      label.minimumScaleFactor = 0.55
    }
    actor.font = .systemFont(ofSize: 11, weight: .heavy)
    title.font = UIFont(name: "AvenirNextCondensed-HeavyItalic", size: 23) ?? .boldSystemFont(ofSize: 20)
    title.textColor = pigment(0xfffcf2)
    value.font = .monospacedDigitSystemFont(ofSize: 19, weight: .heavy)
    value.textAlignment = .center
    crest.contentMode = .scaleAspectFit
    proceed.contentMode = .scaleAspectFit
    proceed.tintColor = pigment(0xffdc67)
    addTarget(self, action: #selector(beginPress), for: .touchDown)
    addTarget(self, action: #selector(endPress), for: .touchUpInside)
    addTarget(self, action: #selector(cancelPress), for: [.touchCancel, .touchUpOutside])
    NotificationCenter.default.addObserver(
      self, selector: #selector(endMotion),
      name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
  }
  required init?(coder: NSCoder) { fatalError() }

  func arrange(_ layout: Layout, available: CGRect) {
    places = [0, 1].map { ConditionFX.placement(layout, available: available, subject: $0) }
    if let model { update(model) }
  }

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    page?.waiting == true && bounds.contains(point)
  }
  override var isHighlighted: Bool {
    didSet { proceed.tintColor = isHighlighted ? .white : pigment(0xffdc67) }
  }
  @objc private func beginPress() { pressed = page }
  @objc private func cancelPress() { pressed = nil }
  @objc private func endPress() {
    defer { cancelPress() }
    if pressed == page { _ = accessibilityActivate() }
  }
  override func accessibilityActivate() -> Bool {
    guard let page, page.waiting, let model, model.page == page, !isHidden else { return false }
    model.advance(page)
    feedback.impactOccurred(intensity: 0.48)
    return true
  }

  func update(_ model: ConditionFX?) {
    let replaced = self.model !== model
    self.model = model
    guard let page = model?.page, let box = places[page.subject] else {
      if !isHidden { endMotion() }
      isHidden = true
      self.page = nil
      cancelPress()
      return
    }
    let entering = replaced || self.page?.serial != page.serial
    if frame != box || entering {
      endMotion()
      frame = box
      cancelPress()
    }
    isHidden = false
    let tail = CGFloat(model?.remaining ?? 10) / 10
    alpha = UIAccessibility.isReduceMotionEnabled ? 1 : min(1, tail)
    guard entering || self.page != page else { return }
    self.page = page
    if !page.waiting { cancelPress() }
    proceed.isHidden = !page.waiting
    accessibilityTraits = page.waiting ? .button : .staticText
    accessibilityLabel = page.text.replacingOccurrences(of: "\n", with: " ")
    accessibilityValue = page.total.isEmpty ? nil : "\(page.label) stage \(page.total)"
    accessibilityHint = page.waiting ? "Continue battle text" : nil
    if page.settled && UIAccessibility.isVoiceOverRunning {
      let words = [accessibilityLabel, accessibilityValue].compactMap { $0 }.joined(separator: " ")
      UIAccessibility.post(notification: .announcement, argument: words)
    }
    if entering {
      let mark = page.mark
      crest.image = UIImage(systemName: mark.symbol, withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
      crest.tintColor = mark.tint
      value.textColor = mark.tint
      value.text = page.total
      actor.text = page.heading
      actor.textColor = pigment(page.subject == 0 ? 0x83ffd3 : 0xffc08d)
      let cleared = page.kind == ConditionRecovery
      title.attributedText = NSAttributedString(
        string: page.label.uppercased(),
        attributes: cleared ? [.strikethroughStyle: NSUnderlineStyle.single.rawValue,
                               .strikethroughColor: mark.tint] : [:])
      setNeedsDisplay()
    }
    setNeedsLayout()
    if entering && (model?.remaining ?? 64) > 15 {
      layoutIfNeeded()
      paint(page)
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let w = bounds.width, y = bounds.midY
    crest.frame = CGRect(x: 14, y: y - 11, width: 22, height: 22)
    let right = w - 16 - (proceed.isHidden ? 0 : 26)
    let room = right - 44 - (page?.kind == ConditionStage ? 46 : 0)
    actor.frame = CGRect(x: 44, y: y - 19, width: room, height: 13)
    title.frame = CGRect(x: 44, y: y - 6, width: room, height: 26)
    value.frame = CGRect(x: right - 39, y: y - 12, width: 39, height: 24)
    proceed.frame = CGRect(x: w - 38, y: y - 11, width: 22, height: 22)
  }

  // A short dry swash with an open, split tail and a loaded edge at
  // the crest. Pigment and type stay still while the bristles pass.
  override func draw(_ rect: CGRect) {
    guard let page, let c = UIGraphicsGetCurrentContext() else { return }
    let w = bounds.width, h = bounds.height
    let color = crest.tintColor ?? .white
    let swash = UIBezierPath()
    swash.move(to: CGPoint(x: 10, y: 6))
    swash.addQuadCurve(to: CGPoint(x: w - 1, y: 1), controlPoint: CGPoint(x: w * 0.38, y: 2))
    swash.addLine(to: CGPoint(x: w - 8, y: h * 0.43))
    swash.addLine(to: CGPoint(x: w - 5, y: h * 0.35))
    swash.addLine(to: CGPoint(x: w - 13, y: h - 6))
    swash.addQuadCurve(to: CGPoint(x: 1, y: h - 2), controlPoint: CGPoint(x: w * 0.47, y: h - 5))
    swash.addLine(to: CGPoint(x: 6, y: h * 0.63))
    swash.addLine(to: CGPoint(x: 3, y: h * 0.68))
    swash.close()
    layer.shadowPath = swash.cgPath
    c.saveGState()
    swash.addClip()
    pigment(0x091422, 0.96).setFill()
    swash.fill()
    let wash = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [color.withAlphaComponent(0.26).cgColor,
                                   color.withAlphaComponent(0).cgColor] as CFArray, locations: nil)
    if let wash {
      c.drawLinearGradient(wash, start: .zero, end: CGPoint(x: 82, y: 12), options: [])
    }
    c.restoreGState()
    for i in 0..<4 {
      let start = 2 + CGFloat(i * i) * 2
      let base = h - 1 - CGFloat(i) * 1.16
      let end = (i == 1 ? w * 0.67 : w * 0.4) - CGFloat(i * 5)
      let strand = UIBezierPath()
      strand.move(to: CGPoint(x: start, y: base))
      strand.addQuadCurve(to: CGPoint(x: end, y: base - 3), controlPoint: CGPoint(x: 31, y: base - 3))
      strand.addLine(to: CGPoint(x: start + 11, y: base - 2))
      strand.close()
      color.withAlphaComponent(i == 1 ? 1 : 0.55).setFill()
      strand.fill()
    }
    guard page.kind == ConditionStage else { return }
    for i in 0..<6 {
      let x = w - 55 + CGFloat(i) * 6
      let stroke = UIBezierPath()
      stroke.move(to: CGPoint(x: x + 2, y: h * 0.69))
      stroke.addLine(to: CGPoint(x: x, y: h * 0.76))
      stroke.lineWidth = 4
      (i < abs(page.stage) ? color : UIColor.white.withAlphaComponent(0.2)).setStroke()
      stroke.stroke()
    }
  }

  @objc private func endMotion() {
    layer.mask = nil
    crest.layer.removeAllAnimations()
    alpha = 1
  }

  private func paint(_ page: ConditionFX.Page) {
    guard !UIAccessibility.isReduceMotionEnabled, window != nil, !bounds.isEmpty else { return }
    let width = bounds.width, height = bounds.height + 14
    let brush = CAShapeLayer()
    let path = UIBezierPath()
    path.move(to: CGPoint(x: -width - 48, y: -7))
    for (i, tooth) in [0, 11, 4, 15, 19, 8, 16, 5, 10, 3, 0].enumerated() {
      path.addLine(to: CGPoint(x: CGFloat(tooth), y: height * CGFloat(i) / 10 - 7))
    }
    path.addLine(to: CGPoint(x: -width - 48, y: height - 7))
    path.close()
    brush.path = path.cgPath
    let stroke = CABasicAnimation(keyPath: "position.x")
    stroke.fromValue = -28
    stroke.toValue = width + 9
    stroke.duration = 0.23
    stroke.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 0.36, 0.43, 1)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    CATransaction.setCompletionBlock { [weak self] in
      if self?.layer.mask === brush { self?.layer.mask = nil }
    }
    brush.position.x = width + 9
    layer.mask = brush
    brush.add(stroke, forKey: "ink")
    CATransaction.commit()

    let shift = page.direction != 0
    let mark = CAKeyframeAnimation(keyPath: shift ? "transform.translation.y" : "transform.scale")
    let sign = CGFloat(page.direction)
    mark.values = shift ? [7 * sign, -2 * sign, 0] : [0.81, 1.09, 1]
    mark.keyTimes = [0, 0.62, 1]
    mark.duration = 0.31
    mark.calculationMode = .cubic
    crest.layer.add(mark, forKey: "stamp")
  }
}
#endif
