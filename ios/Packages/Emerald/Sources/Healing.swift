import CoreGraphics
import CoreText
import Foundation
import ImageIO
#if canImport(UIKit)
  import UIKit
#endif

private func healingString<T>(_ value: T) -> String {
  withUnsafeBytes(of: value) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class Healing {
  struct Page: Equatable {
    let title, text: String
    let phase: HealingPhase
    let placed, ticks: Int
    let waiting: Bool
    let members: [PartyMember]

    var speech: Bool { phase == HealingIntake || phase == HealingThanks }
    var returned: Bool { phase == HealingThanks }

    // The four palette steps take eight frames each. The last pulse
    // stops short of a full cycle, then the machine powers down.
    func light(reduced: Bool) -> CGFloat {
      if returned { return 1 }
      if reduced { return phase == HealingPulse ? 0.7 : 0 }
      let t = CGFloat(ticks)
      if phase == HealingPulse { return 0.5 - 0.5 * cos(t * .pi / 16) }
      if phase == HealingRelease { return 0.5 * (1 - t / 30) }
      return 0
    }

    func impact(_ slot: Int, reduced: Bool) -> CGFloat {
      guard !reduced, phase == HealingLoad, slot == placed - 1 else { return 0 }
      return sin(.pi * min(1, CGFloat(ticks) / 24))
    }
  }

  private(set) var page: Page?
  private(set) var portraits = [UInt32: CGImage]()
  private var entries = [HealingSlot](repeating: HealingSlot(), count: 6)
  private let directory: URL
  private var missingArt = false
  private var held = false, tapped = false
  private var needsRelease = false

  init(directory: URL = content) {
    self.directory = directory
  }

  private func portrait(_ species: UInt32) -> CGImage? {
    for path in ["dex/\(species)/face.png", "rescue/face\(species).png"] {
      let url = directory.appendingPathComponent(path)
      if FileManager.default.fileExists(atPath: url.path),
        let source = CGImageSourceCreateWithURL(url as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
      { return image }
    }
    return nil
  }

  func sample() {
    var state = HealingState()
    guard healingRead(&state, &entries) else {
      reset()
      return
    }
    guard !missingArt else { return }
    if state.phase != page?.phase || state.waiting != page?.waiting { cancel() }
    needsRelease = state.needsRelease
    // A six-member party can span multiple VBlanks inside HealPlayerParty.
    // Never present a partially updated row or infer restored HP.
    if state.phase == HealingCommit {
      if page?.phase != HealingRelease || page?.members.count != Int(state.count) { reset() }
      return
    }
    let members = entries.prefix(Int(state.count)).map {
      PartyMember(
        name: healingString($0.name), level: $0.level, icon: UInt32($0.species),
        hp: $0.hp, maxHP: $0.maxHP, status: $0.status, held: $0.held)
    }
    // Missing packs leave the native dialogue in charge. Duplicate species
    // share only their image, never a slot, HP reading or lamp.
    for member in members where portraits[member.icon] == nil {
      guard let image = portrait(member.icon) else {
        reset()
        missingArt = true
        return
      }
      portraits[member.icon] = image
    }
    page = Page(
      title: healingString(state.title), text: healingString(state.text), phase: state.phase,
      placed: Int(state.placed), ticks: Int(state.ticks), waiting: state.waiting, members: members)
  }

  func reset() {
    page = nil
    missingArt = false
    needsRelease = false
    if !portraits.isEmpty { portraits.removeAll() }
    cancel()
  }

  private func cancel() {
    held = false
    tapped = false
  }

  func press(_ down: Bool) {
    held = down && page?.speech == true
    if held { tapped = true }
  }

  func input(_ pad: Pad) -> Pad {
    guard page?.speech == true, pad.keys == 0, pad.taps == 0, pad.digital == 0 else {
      cancel()
      return pad
    }
    var next = pad
    // A fast read can end with A still down, including in a suspended
    // game. Keep a fresh tap until Emerald has sampled a neutral frame.
    if needsRelease { return pad }
    if held || tapped { next.taps = 1 }
    tapped = false
    return next
  }
}

// The parent has already removed the hinge, safe edges and thumb controls.
// Leave some of the counter in view, especially for a single partner.
private struct HealingLayout {
  let banner, dialogue: CGRect
  let slots: [CGRect]

  init(_ space: CGRect, count: Int) {
    let w = min(640, space.width - 12)
    let h = space.height
    let ribbon = min(94, max(58, h * 0.18)).rounded()
    let top = min(52, max(32, h * 0.11)).rounded()
    let free = h - ribbon - top - 14
    let columns = count > 3 || (count > 1 && (free < CGFloat(count) * 74 || w > 495)) ? 2 : 1
    let rows = (count + columns - 1) / columns
    let width = min(columns == 1 ? 434 : 308, w / CGFloat(columns))
    let height = min(count == 1 ? 145 : 109, free / CGFloat(rows), width * 0.49).rounded(.down)
    let left = space.midX - width * CGFloat(columns) / 2
    let bottom = space.maxY - ribbon - 10
    let y = bottom - height * CGFloat(rows)
    banner = CGRect(x: left, y: y - top, width: width * CGFloat(columns), height: top)
    dialogue = CGRect(x: space.midX - w / 2, y: bottom + 5, width: w, height: ribbon)
    slots = (0..<count).map { i in
      let last = i == count - 1 && count % columns != 0
      let x = last ? space.midX - width / 2 : left + CGFloat(i % columns) * width
      return CGRect(x: x, y: y + CGFloat(i / columns) * height, width: width, height: height)
    }
  }

  static func face(_ box: CGRect) -> CGRect {
    let side = min(box.width * 0.34, box.height * 0.91)
    return CGRect(x: box.minX + box.width * 0.033, y: box.midY - side / 2, width: side, height: side)
  }

  static func track(_ box: CGRect) -> CGRect {
    let x = face(box).maxX + max(3, box.width * 0.016)
    let y = box.midY + min(19, box.height * 0.22) + box.height * 0.01
    let width = box.maxX - x - min(24, box.width * 0.088)
    return CGRect(x: x, y: y, width: width, height: min(9, box.height * 0.10))
  }
}

// Artwork is drawn in points. Separate the moving light from the portraits
// and typesetting so a palette tick never decodes or repaints a party face.
private struct HealingInk {
  let c: CGContext
  let typeScale: CGFloat
  private let paper = 0xfff9e5, gold = 0xffce50, mint = 0x78ffcf, navy = 0x071324

  private func color(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
      red: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: alpha)
  }

  private func fill(_ path: CGPath, _ rgb: Int, _ alpha: CGFloat = 1) {
    c.setFillColor(color(rgb, alpha))
    c.addPath(path)
    c.fillPath()
  }

  private func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil)
  }

  private func wash(_ path: CGPath, _ colors: [Int], _ from: CGPoint, _ to: CGPoint) {
    c.saveGState()
    c.addPath(path)
    c.clip()
    let gradient = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map { color($0) } as CFArray,
      locations: nil)!
    c.drawLinearGradient(
      gradient, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.restoreGState()
  }

  // A split tip, a broad loaded shoulder, and a few dry hairs below it.
  private func swash(_ b: CGRect, _ colors: [Int], edge: Int) {
    let w = b.width, h = b.height, tip = min(17, w * 0.06, h * 0.27)
    c.saveGState()
    c.translateBy(x: b.minX, y: b.minY)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: tip, y: h * 0.115))
    path.addQuadCurve(to: CGPoint(x: w - 1, y: 1), control: CGPoint(x: w * 0.4, y: h * 0.02))
    path.addLine(to: CGPoint(x: w - tip * 0.63, y: h * 0.33))
    path.addLine(to: CGPoint(x: w - tip * 0.31, y: h * 0.27))
    path.addLine(to: CGPoint(x: w - tip, y: h * 0.9))
    path.addQuadCurve(to: CGPoint(x: 1, y: h - 2), control: CGPoint(x: w * 0.61, y: h * 0.91))
    path.addLine(to: CGPoint(x: tip * 0.67, y: h * 0.62))
    path.addLine(to: CGPoint(x: tip * 0.25, y: h * 0.68))
    path.closeSubpath()
    wash(path, colors, .zero, CGPoint(x: w * 0.4, y: h * 1.2))
    for i in 0...5 {
      let x = CGFloat(i % 3) * w * 0.12
      let y = h - 0.5 - CGFloat(i) * 0.8
      let bristle = CGMutablePath()
      bristle.move(to: CGPoint(x: x, y: y))
      let length = i == 0 ? w * 0.74 : w * (0.38 + 0.18 * sin(CGFloat(i) * 3.8))
      bristle.addQuadCurve(
        to: CGPoint(x: x + length, y: y - h * 0.07),
        control: CGPoint(x: x + length * 0.28, y: y - h * 0.05))
      bristle.addLine(to: CGPoint(x: x + length * 0.19, y: y - 2.3))
      fill(bristle, i == 0 ? edge : colors.last!, i == 0 ? 1 : 0.85)
    }
    c.restoreGState()
  }

  private func type(
    _ text: String, _ font: String, _ size: CGFloat, _ rgb: Int, _ box: CGRect,
    right: Bool = false
  ) {
    guard !text.isEmpty, box.width > 0 else { return }
    let face = CTFontCreateWithName(font as CFString, min(size * typeScale, box.height), nil)
    let attributes: [NSAttributedString.Key: Any] = [
      .init(kCTFontAttributeName as String): face,
      .init(kCTForegroundColorAttributeName as String): color(rgb),
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let fit = min(1, box.width / max(1, width))
    let x = right ? box.maxX - fit * width : box.minX
    c.saveGState()
    let vertical = max(0.73, sqrt(fit))
    c.translateBy(x: x, y: box.midY + CTFontGetCapHeight(face) * 0.48 * vertical)
    c.scaleBy(x: fit, y: -vertical)
    c.textMatrix = .identity
    c.textPosition = .zero
    CTLineDraw(line, c)
    c.restoreGState()
  }

  func header(_ b: CGRect, page: Healing.Page, reduced: Bool) {
    let h = b.height
    swash(b, [0xff5140, 0xd4093b, 0x800e36], edge: gold)
    let pitch = min(h * 0.59, b.width * 0.065)
    let last = b.maxX - h * 0.58
    let first = last - 5 * pitch
    // Center emblem and six individual lamp wells, in party order.
    let x = b.minX + h * 0.66, y = b.midY
    fill(disc(x, y, h * 0.30), navy)
    fill(disc(x, y, h * 0.24), paper)
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.rotate(by: -0.23)
    c.setFillColor(color(navy))
    c.fill(CGRect(x: -0.27 * h, y: -0.04 * h, width: 0.54 * h, height: 0.08 * h))
    fill(disc(0, 0, 0.13 * h), navy)
    fill(disc(0, 0, 0.072 * h), gold)
    c.restoreGState()
    let title = CGRect(x: x + h * 0.42, y: y - h * 0.36, width: first - x - h, height: h * 0.72)
    type(page.title, "AvenirNextCondensed-HeavyItalic", h * 0.58, paper, title)
    let light = page.light(reduced: reduced)
    for i in 0..<6 {
      let cx = first + pitch * CGFloat(i)
      let cy = y - h * 0.035
      let occupied = i < page.members.count
      let lit = i < page.placed || (page.returned && occupied)
      let r = pitch * 0.34
      let glow = max(light, page.impact(i, reduced: reduced))
      let tint = page.returned ? mint : gold
      fill(disc(cx, cy + 1, r + 1), paper, 0.25)
      fill(disc(cx, cy, r + 1), navy)
      if !occupied {
        fill(disc(cx, cy, r * 0.36), paper, 0.14)
        continue
      }
      fill(disc(cx, cy, r * 0.8), lit ? tint : 0x526577)
      if page.returned {
        c.setLineWidth(max(1.4, r * 0.23))
        c.setStrokeColor(color(navy))
        c.move(to: CGPoint(x: cx - r * 0.42, y: cy))
        c.addLine(to: CGPoint(x: cx - r * 0.09, y: cy + r * 0.32))
        c.addLine(to: CGPoint(x: cx + r * 0.48, y: cy - r * 0.31))
        c.strokePath()
        continue
      }
      if lit {
        c.saveGState()
        c.setShadow(offset: .zero, blur: r * 1.5, color: color(tint, glow))
        fill(disc(cx, cy, r * (0.38 + glow * 0.34)), paper, 0.5 + glow * 0.5)
        c.restoreGState()
      }
      fill(disc(cx - 0.25 * r, cy - 0.31 * r, r * 0.19), paper)
    }
  }

  func card(_ b: CGRect, member: PartyMember, image: CGImage, placed: Bool, returned: Bool) {
    let face = HealingLayout.face(b)
    let h = b.height
    let edge = returned ? mint : placed ? gold : 0x648a94
    let hue = returned ? 0x107b72 : placed ? 0x17626b : 0x183746
    swash(b, [hue, 0x102536, navy], edge: edge)
    let r = face.width * 0.47, x = face.midX, y = face.midY
    fill(disc(x, y, r), edge, placed || returned ? 0.85 : 0.32)
    wash(
      disc(x, y, r * 0.92), [navy, hue, returned ? 0x2aaf91 : 0x326378],
      CGPoint(x: x, y: y - r), CGPoint(x: x, y: y + r))
    c.saveGState()
    c.addPath(disc(x, y, r * 0.93))
    c.clip()
    c.translateBy(x: face.minX, y: face.maxY)
    c.scaleBy(x: 1, y: -1)
    c.interpolationQuality = .high
    c.draw(image, in: CGRect(origin: .zero, size: face.size))
    c.restoreGState()

    let bar = HealingLayout.track(b)
    let left = bar.minX, room = bar.width
    let detail = min(19, h * 0.22)
    let middle = b.midY - h * 0.018
    let nameHeight = min(h * 0.36, 40, room * 0.31)
    let name = CGRect(x: left, y: middle - nameHeight, width: room, height: nameHeight)
    type(member.name, "AvenirNextCondensed-HeavyItalic", nameHeight * 0.91, paper, name)

    let level = CGRect(x: left, y: middle, width: room * 0.35, height: detail)
    let hp = CGRect(x: level.maxX + 5, y: middle, width: room * 0.65 - 5, height: detail)
    let score = room < 115 ? "\(member.hp)/\(member.maxHP)" : "\(member.hp) / \(member.maxHP)"
    let size = min(detail * 0.9, room * 0.15)
    type(member.condition ?? "Lv \(member.level)", "AvenirNext-Bold", size, gold, level)
    type(score, "Menlo-Bold", size, paper, hp, right: true)
    let fraction = CGFloat(member.hp) / CGFloat(member.maxHP)
    c.saveGState()
    c.translateBy(x: bar.minX, y: bar.minY)
    c.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.32, d: 1, tx: 0, ty: 0))
    c.setFillColor(color(0x030b17))
    c.fill(CGRect(origin: .zero, size: bar.size).insetBy(dx: -1, dy: -1))
    c.setFillColor(color(fraction < 0.21 ? 0xff5751 : fraction <= 0.5 ? gold : mint))
    c.fill(CGRect(x: 0, y: 0, width: fraction * room, height: bar.height))
    c.restoreGState()
  }

  func halo(_ box: CGRect, page: Healing.Page, slot: Int, reduced: Bool) {
    guard slot < page.placed || page.returned else { return }
    let hit = page.impact(slot, reduced: reduced)
    let light = max(hit, page.light(reduced: reduced))
    if light <= 0 { return }
    let r = box.width * 0.45
    let tint = page.returned || page.phase == HealingPulse ? mint : gold
    c.saveGState()
    c.translateBy(x: box.midX, y: box.midY)
    c.setLineWidth(max(1, r * 0.075))
    c.setStrokeColor(color(tint, 0.85 * light))
    c.setShadow(offset: .zero, blur: r * 0.17, color: color(tint, light))
    c.addEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
    c.strokePath()
    // Small four-point flecks travel off the rim on a deposit and orbit
    // during a pulse. No wall-clock effects survive a suspended game.
    if !reduced {
      let angle = page.returned ? -0.64 : CGFloat(page.ticks) * 0.055 + CGFloat(slot) * 0.37
      for i in 0..<3 {
        let a = angle + 2.13 * CGFloat(i)
        let d = r * (0.93 + 0.12 * hit)
        let x = cos(a) * d, y = sin(a) * d
        let size = r * (i == 0 ? 0.32 : 0.16) * light
        let star = CGMutablePath()
        for j in 0..<8 {
          let t = .pi * CGFloat(j) / 4
          let reach = j % 2 == 0 ? size : size * 0.26
          let p = CGPoint(x: x + reach * cos(t) * 0.73, y: y + reach * sin(t))
          if j == 0 { star.move(to: p) } else { star.addLine(to: p) }
        }
        fill(star, paper)
      }
    }
    c.restoreGState()
  }

  func speech(_ b: CGRect, page: Healing.Page) {
    swash(b, [0x0e3740, navy, 0x050c19], edge: gold)
    let lines = page.text.components(separatedBy: "\n")
    let height = min(25, b.height * 0.32)
    let top = b.midY - (page.returned ? height / 2 : height)
    for (i, text) in lines.enumerated() {
      let line = CGRect(
        x: b.minX + 23, y: top + CGFloat(i) * height, width: b.width - 59, height: height)
      type(text, "AvenirNext-DemiBold", height * 0.78, paper, line)
    }
    if page.waiting {
      let arrow = CGMutablePath()
      arrow.move(to: CGPoint(x: b.maxX - 34, y: b.midY - 3))
      arrow.addLine(to: CGPoint(x: b.maxX - 21, y: b.midY - 3))
      arrow.addLine(to: CGPoint(x: b.maxX - 28, y: b.midY + 5))
      fill(arrow, gold)
    }
  }
}

#if canImport(UIKit)
  private final class HealingCanvas: UIView {
    var paint: ((HealingInk, CGRect) -> Void)? { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
      super.init(frame: frame)
      isOpaque = false
      isUserInteractionEnabled = false
      contentMode = .redraw
      registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
        (view: HealingCanvas, _: UITraitCollection) in view.setNeedsDisplay()
      }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
      guard let c = UIGraphicsGetCurrentContext() else { return }
      let scale = min(1.25, UIFontMetrics.default.scaledValue(for: 16) / 16)
      paint?(HealingInk(c: c, typeScale: scale), bounds)
    }
  }

  private final class HealingSpeech: UIControl {
    weak var model: Healing?

    override func accessibilityActivate() -> Bool {
      guard let model, model.page?.speech == true else { return false }
      model.press(true)
      model.press(false)
      return true
    }
  }

  final class HealingHUD: UIView {
    private let banner = HealingCanvas(), ribbon = HealingCanvas(), speech = HealingSpeech()
    private let cards = (0..<6).map { _ in HealingCanvas() }
    private let halos = (0..<6).map { _ in HealingCanvas() }
    private let refills = (0..<6).map { _ in CAGradientLayer() }
    private let feedback = UIImpactFeedbackGenerator(style: .light)
    private var page: Healing.Page?
    private var reduced = false

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      clipsToBounds = true
      banner.isAccessibilityElement = true
      banner.accessibilityIdentifier = "Healing lamps"
      banner.accessibilityTraits = [.header, .updatesFrequently]
      addSubview(banner)
      for (i, card) in cards.enumerated() {
        card.isAccessibilityElement = true
        card.accessibilityIdentifier = "Healing slot \(i + 1)"
        card.accessibilityTraits = .staticText
        card.addSubview(halos[i])
        let cover = refills[i]
        cover.startPoint = CGPoint(x: 0, y: 0.5)
        cover.endPoint = CGPoint(x: 1, y: 0.5)
        cover.setAffineTransform(CGAffineTransform(a: 1, b: 0, c: -0.32, d: 1, tx: 0, ty: 0))
        cover.anchorPoint = .zero
        card.layer.addSublayer(cover)
        addSubview(card)
      }
      addSubview(ribbon)
      addSubview(speech)
      speech.isAccessibilityElement = true
      speech.accessibilityIdentifier = "Healing dialogue"
      speech.addAction(
        UIAction { [weak self] _ in self?.speech.model?.press(true) }, for: .touchDown)
      speech.addAction(
        UIAction { [weak self] _ in self?.speech.model?.press(false) },
        for: [.touchCancel, .touchUpInside, .touchUpOutside, .touchDragExit])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
      speech.isUserInteractionEnabled && speech.frame.contains(point)
    }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen.intersection(available)
      setNeedsLayout()
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      guard let page, bounds.width > 0, bounds.height > 0 else { return }
      let layout = HealingLayout(bounds, count: page.members.count)
      banner.frame = layout.banner
      ribbon.frame = layout.dialogue
      speech.frame = layout.dialogue
      for (i, box) in layout.slots.enumerated() {
        let card = cards[i]
        card.bounds = CGRect(origin: .zero, size: box.size)
        card.center = CGPoint(x: box.midX, y: box.midY)
        let rim = HealingLayout.face(card.bounds)
        halos[i].frame = rim.insetBy(dx: -rim.width * 0.2, dy: -rim.width * 0.2)
        let bar = HealingLayout.track(card.bounds)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        refills[i].position = bar.origin
        refills[i].bounds = CGRect(origin: .zero, size: bar.size)
        CATransaction.commit()
      }
    }

    // Wipe the unfilled part of the gauge away only once the ROM has
    // supplied the new HP. The final digits and accessible value are live.
    private func refill(_ i: Int, from old: PartyMember, to member: PartyMember) {
      guard !reduced, old.hp < member.hp, old.maxHP == member.maxHP else { return }
      let cover = refills[i]
      let start = Double(old.hp) / Double(member.maxHP)
      let wipe = CABasicAnimation(keyPath: "locations")
      wipe.fromValue = [0, max(0, start - 0.13), start, start, 1]
      wipe.toValue = [0, 1, 1, 1, 1]
      wipe.duration = 0.38
      wipe.timingFunction = CAMediaTimingFunction(name: .easeOut)
      let clear = UIColor.clear.cgColor
      let trough = UIColor(red: 0.012, green: 0.043, blue: 0.09, alpha: 1).cgColor
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      cover.colors = [clear, clear, UIColor.white.cgColor, trough, trough]
      cover.locations = [0, 1, 1, 1, 1]
      cover.add(wipe, forKey: "refill")
      CATransaction.commit()
    }

    private func deal(_ view: UIView, after delay: Double) {
      guard !reduced else { return }
      let lift = CABasicAnimation(keyPath: "transform.translation.y")
      lift.fromValue = 10
      lift.toValue = 0
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = 0
      fade.toValue = 1
      let group = CAAnimationGroup()
      group.animations = [fade, lift]
      group.duration = 0.23
      group.beginTime = CACurrentMediaTime() + delay
      group.timingFunction = CAMediaTimingFunction(name: .easeOut)
      group.fillMode = .backwards
      view.layer.add(group, forKey: "deal")
    }

    func update(_ model: Healing?) {
      let previous = page
      speech.model = model
      guard let model, let next = model.page else {
        guard page != nil else { return }
        isHidden = true
        page = nil
        speech.cancelTracking(with: nil)
        for view in cards + halos + [banner, ribbon] {
          view.layer.removeAllAnimations()
          view.paint = nil
        }
        for cover in refills { cover.removeAllAnimations() }
        return
      }
      let reduce = UIAccessibility.isReduceMotionEnabled
      guard previous != next || reduce != reduced else { return }
      page = next
      reduced = reduce
      isHidden = false
      let newLayout = previous?.members.count != next.members.count
      if newLayout { setNeedsLayout() }
      let entering = previous == nil && next.phase == HealingIntake
      let count = next.members.count
      if entering { deal(banner, after: 0) }
      banner.paint = { ink, box in ink.header(box, page: next, reduced: reduce) }
      banner.accessibilityLabel = next.title
      banner.accessibilityValue =
        next.returned ? "\(count) returned" : "\(next.placed) of \(count) healing lamps lit"
      if next.phase == HealingLoad, previous != nil, previous?.placed != next.placed {
        feedback.impactOccurred(intensity: 0.42)
      }
      for (i, card) in cards.enumerated() {
        card.isHidden = i >= count
        guard i < count else { continue }
        let member = next.members[i]
        let placed = i < next.placed
        if next.returned && previous?.phase == HealingRelease, let previous, !newLayout {
          refill(i, from: previous.members[i], to: member)
        }
        if newLayout || previous?.members[i] != member || placed != (i < (previous?.placed ?? 0))
          || next.returned != previous?.returned
        {
          if let portrait = model.portraits[member.icon] {
            card.paint = { ink, box in
              ink.card(box, member: member, image: portrait, placed: placed, returned: next.returned)
            }
          }
          card.accessibilityLabel =
            "Slot \(i + 1), \(member.name), level \(member.level), \(member.hp) of \(member.maxHP) HP"
            + (member.condition.map { ", " + $0 } ?? "")
          card.accessibilityValue = next.returned ? "Returned" : placed ? "Lamp lit" : "Waiting"
        }
        if entering { deal(card, after: 0.035 * Double(i + 1)) }
        let hit = next.impact(i, reduced: reduce)
        card.transform = CGAffineTransform(translationX: 0, y: -3 * hit)
        let glow = halos[i]
        glow.isHidden = hit == 0 && next.phase != HealingPulse && next.phase != HealingRelease
          && !next.returned
        if !glow.isHidden {
          glow.paint = { ink, box in
            let margin = box.width / 7
            ink.halo(box.insetBy(dx: margin, dy: margin), page: next, slot: i, reduced: reduce)
          }
        }
      }
      if next.text != previous?.text || next.waiting != previous?.waiting
        || next.speech != previous?.speech
      {
        ribbon.paint = { ink, box in ink.speech(box, page: next) }
        speech.isUserInteractionEnabled = next.speech
        speech.accessibilityTraits = next.speech ? .button : .staticText
        speech.accessibilityLabel = next.text
        speech.accessibilityHint = !next.speech ? nil :
          next.waiting ? "Tap to continue." : "Hold to read faster."
        if next.waiting { UIAccessibility.post(notification: .layoutChanged, argument: speech) }
      }
    }
  }
#endif
