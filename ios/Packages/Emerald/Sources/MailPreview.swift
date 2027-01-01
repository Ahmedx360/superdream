import CoreGraphics
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#endif

final class MailPreview {
  struct Page: Equatable {
    let style, lines: Int
    let title, detail: String
    let ready: Bool
  }

  private(set) var page: Page?
  private var closing = false

  func sample() {
    var state = MailPreviewState()
    guard mailPreviewRead(&state) else {
      reset()
      return
    }
    func text<T>(_ field: T) -> String {
      withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    let next = Page(
      style: Int(state.style), lines: Int(state.lines),
      title: text(state.title), detail: text(state.detail), ready: state.ready)
    if next != page { closing = false }
    page = next
  }

  func reset() {
    page = nil
    closing = false
  }

  func back() { closing = page?.ready == true }

  func input(_ pad: Pad) -> Pad {
    defer { closing = false }
    guard closing, pad.keys == 0, pad.taps == 0, pad.digital == 0 else { return pad }
    return Pad(taps: 2)
  }
}

// Shared by the touch surface and the bitmap probe. Draw in points, y down.
// The blank paper has no sender, holder portrait or expanded message.
extension MailPreview.Page {
  func draw(in c: CGContext, bounds: CGRect) {
    let night = CGColor(red: 0.035, green: 0.076, blue: 0.147, alpha: 1)
    let paper = CGColor(red: 1, green: 0.979, blue: 0.904, alpha: 1)
    let mint = CGColor(red: 0.49, green: 1, blue: 0.86, alpha: 1)
    let pigments = [
      0xde701e, 0x4665bb, 0xde4679, 0x408556, 0x247874, 0x297ca2,
      0xbb5131, 0x754592, 0x118770, 0x5368af, 0xca3b42, 0x644db6,
    ]
    let rgb = pigments[style]
    let ink = CGColor(
      red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: 1)
    c.saveGState()
    defer { c.restoreGState() }
    c.setFillColor(night)
    c.fill(bounds)
    let width = min(540, bounds.width - 32)
    let height = min(width * 0.78, bounds.height - 116)
    guard width > 0, height > 0 else { return }
    c.translateBy(x: bounds.midX, y: bounds.midY - 14)
    func caption(_ text: String, _ y: CGFloat, _ size: CGFloat, _ color: CGColor) {
      let font = CTFontCreateWithName("AvenirNextCondensed-HeavyItalic" as CFString, size, nil)
      let line = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: text,
          attributes: [
            .init(kCTFontAttributeName as String): font,
            .init(kCTForegroundColorAttributeName as String): color,
          ]))
      let length = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      c.saveGState()
      c.translateBy(x: 0, y: y)
      c.scaleBy(x: min(1, width / max(1, length)), y: -1)
      c.textMatrix = .identity
      c.textPosition = CGPoint(x: -length / 2, y: 0)
      CTLineDraw(line, c)
      c.restoreGState()
    }
    caption(title, -height / 2 - 13, 28, paper)
    caption(detail, height / 2 + 24, 17, paper)
    if ready { caption("‹   Back to Bag", height / 2 + 54, 21, mint) }

    let sheet = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
    let card = CGPath(roundedRect: sheet, cornerWidth: 15, cornerHeight: 15, transform: nil)
    c.addPath(card)
    c.clip()
    c.setFillColor(paper)
    c.fill(sheet)
    c.setStrokeColor(ink)
    c.setLineWidth(15)
    c.setLineDash(phase: 0, lengths: [17, 9])
    c.addPath(card)
    c.strokePath()
    c.setLineDash(phase: 0, lengths: [])
    c.setLineWidth(1)
    c.setStrokeColor(ink.copy(alpha: 0.27)!)
    for i in 1...lines {
      let y = height * (-0.13 + 0.51 * CGFloat(i) / CGFloat(lines))
      c.move(to: CGPoint(x: -width * 0.39, y: y))
      c.addLine(to: CGPoint(x: width * 0.39, y: y))
    }
    c.strokePath()

    // A central postmark flanked by two smaller impressions.
    for i in -1...1 {
      c.saveGState()
      c.translateBy(x: CGFloat(i) * width * 0.28, y: -height * 0.265)
      let s = min(width / 230, height / 190) * (i == 0 ? 1 : 0.51)
      c.scaleBy(x: s, y: s)
      c.setStrokeColor(ink)
      c.setFillColor(ink)
      c.setLineWidth(3)
      c.setLineJoin(.round)
      c.setLineCap(.round)
      if i == 0 {
        c.strokeEllipse(in: CGRect(x: -26, y: -26, width: 52, height: 52))
        c.rotate(by: -0.13)
      } else {
        c.setAlpha(0.45)
      }
      mark(c)
      c.restoreGState()
    }
  }

  private func mark(_ c: CGContext) {
    func stroke(_ points: [(CGFloat, CGFloat)]) {
      c.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
      c.strokePath()
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
      c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
    switch style {
    case 0:
      for y: CGFloat in [-5, 5] {
        stroke([(-16, y + 4), (-8, y - 4), (0, y + 4), (8, y - 4), (16, y + 4)])
      }
    case 1:
      stroke([(-17, -7), (-7, -5), (0, 3), (7, -5), (17, -7)])
      stroke([(-10, 10), (10, 10)])
    case 2:
      stroke([(-14, 0), (-4, -4), (0, -17), (4, -4), (14, 0), (4, 4), (0, 17), (-4, 4), (-14, 0)])
      dot(12, -11, 2)
    case 3:
      stroke([(-12, -12), (-12, 7), (-5, 14), (5, 14), (12, 7), (12, -12)])
      stroke([(-5, -12), (-5, 4), (0, 7), (5, 4), (5, -12)])
      for x: CGFloat in [-12, 5] { stroke([(x, -7), (x + 7, -7)]) }
    case 4:
      stroke([(-11, 13), (10, -10)])
      c.strokeEllipse(in: CGRect(x: -10, y: -14, width: 24, height: 24))
      stroke([(0, 1), (0, -7)])
    case 5:
      c.move(to: CGPoint(x: -17, y: 7))
      c.addCurve(
        to: CGPoint(x: 11, y: -5), control1: .init(x: -4, y: 6), control2: .init(x: -6, y: -22))
      c.addCurve(
        to: CGPoint(x: 16, y: 9), control1: .init(x: -5, y: -6), control2: .init(x: 4, y: 12))
      c.strokePath()
    case 6:
      for _ in 0..<8 {
        dot(0, -13, 4)
        c.rotate(by: .pi / 4)
      }
    case 7:
      stroke([(-16, 0), (-6, -8), (6, -8), (16, 0), (6, 8), (-6, 8), (-16, 0)])
      dot(0, 0, 5)
    case 8:
      for _ in 0..<6 {
        dot(0, -11, 5)
        c.rotate(by: .pi / 3)
      }
      dot(0, 0, 3)
    case 9:
      c.move(to: CGPoint(x: 3, y: -15))
      c.addArc(center: .zero, radius: 15, startAngle: -.pi / 2, endAngle: .pi / 3, clockwise: true)
      c.addQuadCurve(to: CGPoint(x: 3, y: -15), control: .init(x: -9, y: 3))
      c.fillPath()
      dot(11, -6, 3)
    case 10:
      stroke([(-16, -4), (-9, -12), (9, -12), (16, -4), (0, 14), (-16, -4), (16, -4)])
      stroke([(-6, -4), (0, 14), (6, -4)])
    default:
      for x: CGFloat in [-12, 0, 12] {
        let y: CGFloat = x == 0 ? -5 : 4
        c.fill(CGRect(x: x - 4, y: y - 4, width: 8, height: 8))
        stroke([(x - 3, y + 7), (x + 3, y + 7)])
      }
    }
  }
}

#if canImport(UIKit)
  final class MailPreviewHUD: UIControl {
    private weak var model: MailPreview?
    private var page: MailPreview.Page?

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      contentMode = .redraw
      isAccessibilityElement = true
      accessibilityTraits = .button
      accessibilityHint = "Return to the Bag"
      addAction(UIAction { [weak self] _ in self?.model?.back() }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen.intersection(available)
    }

    func update(_ model: MailPreview?) {
      self.model = model
      guard page != model?.page else { return }
      let opening = page == nil
      page = model?.page
      isHidden = page == nil
      isEnabled = page?.ready == true
      guard let page else {
        layer.removeAllAnimations()
        return
      }
      accessibilityLabel = "\(page.title). \(page.detail)"
      setNeedsDisplay()
      if opening && !UIAccessibility.isReduceMotionEnabled {
        let slide = CABasicAnimation(keyPath: "transform.translation.y")
        slide.fromValue = 16
        slide.toValue = 0
        slide.duration = 0.22
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(slide, forKey: "unfold")
      }
    }

    override func draw(_ rect: CGRect) {
      if let c = UIGraphicsGetCurrentContext() { page?.draw(in: c, bounds: bounds) }
    }
  }
#endif
