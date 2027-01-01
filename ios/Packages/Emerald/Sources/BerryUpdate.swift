import CoreGraphics
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#endif

private func berryUpdateText<T>(_ bytes: T) -> String {
  withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class BerryUpdate {
  private(set) var state: BerryUpdateState?
  private(set) var revision = 0
  private var pending = false
  var visible: Bool { state != nil }

  func reset() {
    if visible { revision &+= 1 }
    state = nil
    pending = false
  }

  func sample() {
    var next = BerryUpdateState()
    guard berryUpdateRead(&next) else { return reset() }
    if state?.page != next.page || state?.ready != next.ready || state?.held != next.held {
      revision &+= 1
      pending = false
    }
    state = next
  }

  @discardableResult
  func tap(_ start: Int) -> Bool {
    guard revision == start, let state, state.ready, state.held == 0, !pending else {
      return false
    }
    pending = true
    return true
  }

  func input(_ pad: Pad) -> Pad {
    if pad.keys | pad.taps | pad.digital != 0 {
      pending = false
      return pad
    }
    var result = pad
    if pending { result.taps = 1 }
    pending = false
    return result
  }
}

struct BerryUpdateSheet {
  let state: BerryUpdateState
  let art, card, button: CGRect
  let lines: [String]

  init(_ state: BerryUpdateState, in area: CGRect) {
    self.state = state
    lines = berryUpdateText(state.message).components(separatedBy: "\n")
    let w = min(548, max(1, area.width - 16))
    let row = state.page == BerryUpdateWait ? 0 : min(64, max(44, area.height * 0.14))
    let gap: CGFloat = row == 0 ? 0 : 9
    let h = max(1, area.height - row - gap - 16)
    let body = min(h * 0.52, 28 + 32 * CGFloat(lines.count))
    let picture = min(h - body, w * 0.57)
    let top = area.midY - (picture + body + row + gap) / 2
    art = CGRect(x: area.midX - w / 2, y: top, width: w, height: picture)
    card = CGRect(x: art.minX, y: art.maxY, width: w, height: body)
    let bw = min(164, w)
    button = CGRect(x: area.midX - bw / 2, y: card.maxY + gap, width: bw, height: row)
  }

  func hit(_ point: CGPoint) -> Bool {
    state.ready && state.held == 0 && button.contains(point)
  }

  func draw(_ c: CGContext, bounds: CGRect, reduced: Bool = false, pressed: Bool = false) {
    let ink = 0x11192a
    let paper = 0xfff8e6
    let mint = 0x73edd0
    let gold = 0xffcf49
    let coral = 0xff8062
    func color(_ v: Int) -> CGColor {
      CGColor(
        red: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255,
        blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    func plate(_ box: CGRect, _ v: Int, _ r: CGFloat = 10) {
      c.setFillColor(color(v))
      c.addPath(CGPath(roundedRect: box, cornerWidth: r, cornerHeight: r, transform: nil))
      c.fillPath()
    }
    func label(_ text: String, _ box: CGRect, _ v: Int, _ size: CGFloat) {
      let font = CTFontCreateWithName(
        "AvenirNextCondensed-Bold" as CFString, min(size, box.height * 0.8), nil)
      let line = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: text,
          attributes: [
            .init(kCTFontAttributeName as String): font,
            .init(kCTForegroundColorAttributeName as String): color(v),
          ]))
      let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      guard width > 0 else { return }
      let scale = min(1, box.width / width)
      c.saveGState()
      c.translateBy(x: box.midX - width * scale / 2, y: box.midY + CTFontGetCapHeight(font) / 2)
      c.scaleBy(x: scale, y: -1)
      c.textMatrix = .identity
      c.textPosition = .zero
      CTLineDraw(line, c)
      c.restoreGState()
    }

    plate(bounds, ink, 0)
    guard state.page != BerryUpdateBlank else { return }
    let pulse = reduced ? 0 : sin(CGFloat(state.frame % 96) * .pi / 48)
    c.saveGState()
    c.translateBy(x: art.midX, y: art.midY)
    let reach = bounds.width + bounds.height
    c.saveGState()
    for i in 0..<30 {
      c.rotate(by: .pi / 15)
      c.move(to: CGPoint(x: 40 + i % 5 * 12, y: 0))
      c.addLine(to: CGPoint(x: reach, y: -reach * 0.08))
      c.addLine(to: CGPoint(x: reach, y: reach * 0.02))
      c.setFillColor(color(0x19263a))
      c.fillPath()
    }
    c.restoreGState()
    let scale = min(art.width / 340, art.height / 180)
    c.scaleBy(x: scale, y: scale)
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
      CGRect(x: x, y: y, width: w, height: h)
    }
    let heading = berryUpdateText(state.heading)
    let partner = berryUpdateText(state.partner)
    switch state.page {
    case BerryUpdateIntro:
      label(heading, box(-158, 38, 316, 40), paper, 30)
      c.translateBy(x: 0, y: -18 + pulse * 3)
      c.rotate(by: -0.18 + pulse * 0.04)
      for side: CGFloat in [-1, 1] {
        c.saveGState()
        c.scaleBy(x: side, y: 1)
        c.move(to: CGPoint(x: 0, y: -25))
        c.addCurve(
          to: CGPoint(x: 44, y: -49), control1: CGPoint(x: 0, y: -54),
          control2: CGPoint(x: 25, y: -57))
        c.addQuadCurve(to: CGPoint(x: 0, y: -25), control: CGPoint(x: 35, y: -21))
        c.setFillColor(color(mint))
        c.fillPath()
        c.restoreGState()
      }
      plate(box(-43, -32, 86, 80), ink, 40)
      plate(box(-38, -28, 76, 70), coral, 35)
      plate(box(-22, -16, 17, 10), paper, 5)
      for i in 0..<3 { plate(box(4 + CGFloat(i) * 8, 17 - CGFloat(i) * 5, 5, 7), gold, 3) }
    case BerryUpdateCable:
      // Static wiring diagram. Pulse only the source plug, never show
      // traffic or imply that a second system has been detected.
      c.move(to: CGPoint(x: -86, y: -21))
      c.addCurve(
        to: CGPoint(x: 86, y: -21), control1: CGPoint(x: -86, y: -93),
        control2: CGPoint(x: 86, y: -93))
      c.setLineWidth(5)
      c.setStrokeColor(color(paper))
      c.strokePath()
      plate(box(-12, -82, 24, 16), gold, 4)
      let radius = 17 + 3 * pulse
      plate(box(-86 - radius, -31 - radius, 2 * radius, 2 * radius), gold, radius)
      for x: CGFloat in [-86, 86] {
        let tint = x < 0 ? mint : coral
        plate(box(x - 10, -42, 20, 22), ink, 4)
        plate(box(x - 7, -39, 14, 15), tint, 3)
        plate(box(x - 70, -24, 140, 73), ink, 24)
        plate(box(x - 66, -20, 132, 64), tint, 20)
        plate(box(x - 36, -16, 72, 54), ink, 8)
        plate(box(x - 30, -10, 60, 39), 0x30435b, 3)
        plate(box(x - 60, 7, 20, 7), ink, 2)
        plate(box(x - 53.5, 0.5, 7, 20), ink, 2)
        plate(box(x + 40, 10, 10, 10), ink, 5)
        plate(box(x + 51, 1, 10, 10), ink, 5)
        label(x < 0 ? heading : partner, box(x - 80, 48, 160, 32), paper, 21)
      }
    default:
      label(partner, box(-130, -86, 260, 32), mint, 22)
      plate(box(-105, -49, 210, 126), 0x30435b, 14)
      plate(box(-97, -41, 194, 110), paper, 8)
      label(heading.uppercased(), box(-84, -24, 168, 47), ink, 34)
      plate(box(-20, 34, 40, 5), coral, 2)
    }
    c.restoreGState()

    plate(card.offsetBy(dx: 0, dy: 5), 0x070c18)
    plate(card, paper)
    let inset = min(12, card.height * 0.08)
    let h = (card.height - 2 * inset) / CGFloat(lines.count)
    for (i, line) in lines.enumerated() {
      let r = box(card.minX + 10, card.minY + inset + CGFloat(i) * h, card.width - 20, h)
      label(line, r, i >= 2 && state.page != BerryUpdateWait ? 0xa13528 : ink, 25)
    }
    if button.height > 0 {
      let down = pressed || state.held & 1 != 0
      plate(button, down ? gold : 0x30435b)
      label("A", button, down ? ink : paper, 23)
    }
  }
}

#if canImport(UIKit)
  final class BerryUpdateHUD: UIView {
    private weak var model: BerryUpdate?
    private var area = CGRect.zero
    private var drawnRevision = -1
    private var press: (touch: UITouch, revision: Int)?
    private var sheet: BerryUpdateSheet? { model?.state.map { BerryUpdateSheet($0, in: area) } }

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      isOpaque = true
      contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen
      area = available.intersection(frame).offsetBy(dx: -frame.minX, dy: -frame.minY)
      press = nil
      setNeedsDisplay()
    }

    func update(_ model: BerryUpdate?) {
      if self.model !== model {
        drawnRevision = -1
        press = nil
      }
      self.model = model
      isHidden = model == nil
      guard let model, let state = model.state else { return }
      if press?.revision != model.revision { press = nil }
      let animated =
        (state.page == BerryUpdateIntro || state.page == BerryUpdateCable)
        && !UIAccessibility.isReduceMotionEnabled
      if drawnRevision != model.revision || animated {
        drawnRevision = model.revision
        setNeedsDisplay()
      }
    }

    override func draw(_ rect: CGRect) {
      guard let context = UIGraphicsGetCurrentContext() else { return }
      sheet?.draw(
        context, bounds: bounds, reduced: UIAccessibility.isReduceMotionEnabled,
        pressed: press != nil)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
      guard let t = touches.first, let model, sheet?.hit(t.location(in: self)) == true else {
        return
      }
      press = (t, model.revision)
      setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
      if let press, sheet?.hit(press.touch.location(in: self)) != true {
        self.press = nil
        setNeedsDisplay()
      }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
      press = nil
      setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
      defer {
        press = nil
        setNeedsDisplay()
      }
      guard let press, touches.contains(press.touch),
        sheet?.hit(press.touch.location(in: self)) == true
      else { return }
      model?.tap(press.revision)
    }
  }
#endif
