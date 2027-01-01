import CoreText
import UIKit

// Draw once per inscription. The view moves the entire dry brush mark as
// BG0 scrolls, without another animation clock or delayed dismissal.
private struct LocationInk {
  let name: String
  private let line: CTLine
  private let advance: CGFloat
  static let height: CGFloat = 54

  init(_ name: String) {
    self.name = name
    let font = CTFontCreateWithName("AvenirNextCondensed-HeavyItalic" as CFString, 21, nil)
    let string = NSAttributedString(
      string: name,
      attributes: [
        .init(kCTFontAttributeName as String): font,
        .init(kCTForegroundColorFromContextAttributeName as String): true,
      ])
    line = CTLineCreateWithAttributedString(string)
    advance = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
  }

  func width(in room: CGFloat) -> CGFloat {
    min(ceil(advance) + 80, 274, room)
  }

  static func pose(_ revealed: UInt8) -> (rise: CGFloat, opacity: CGFloat) {
    let t = CGFloat(revealed) / 40
    let eased = t * t * (3 - 2 * t)
    return (24 * (1 - eased), eased)
  }

  func draw(_ c: CGContext, width w: CGFloat) {
    guard w > 80 else { return }
    let night = CGColor(red: 0.032, green: 0.052, blue: 0.106, alpha: 0.97)
    let sea = CGColor(red: 0.036, green: 0.22, blue: 0.24, alpha: 0.97)
    let gold = CGColor(red: 1, green: 0.81, blue: 0.33, alpha: 1)
    let paper = CGColor(red: 1, green: 0.976, blue: 0.895, alpha: 1)
    let jade = CGColor(red: 0.23, green: 0.76, blue: 0.62, alpha: 1)
    func mark(_ color: CGColor, _ points: [(CGFloat, CGFloat)]) {
      c.setFillColor(color)
      c.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
      c.fillPath()
    }

    c.saveGState()
    c.move(to: CGPoint(x: 13, y: 8))
    c.addQuadCurve(to: CGPoint(x: w - 2, y: 3), control: CGPoint(x: w * 0.42, y: 4))
    for (x, y) in [(w - 8, 13.0), (w - 4, 11), (w - 15, 43)] {
      c.addLine(to: CGPoint(x: x, y: y))
    }
    c.addQuadCurve(to: CGPoint(x: 2, y: 49), control: CGPoint(x: w * 0.54, y: 44))
    c.addLine(to: CGPoint(x: 7, y: 35))
    c.addLine(to: CGPoint(x: 4, y: 36))
    c.clip()
    if let wash = CGGradient(colorsSpace: nil, colors: [sea, night] as CFArray, locations: nil) {
      c.drawLinearGradient(
        wash, start: .zero, end: CGPoint(x: 61, y: 56), options: .drawsAfterEndLocation)
    }
    // Sunset through two ridges, with a slit of reflected light.
    c.setFillColor(gold)
    c.fillEllipse(in: CGRect(x: 24, y: 14, width: 15, height: 15))
    mark(paper, [(11, 20), (17, 18), (29, 18), (19, 19)])
    mark(paper, [(35, 21), (40, 20), (45, 21)])
    mark(sea, [(12, 33), (23, 21), (29, 26), (34, 22), (45, 32)])
    mark(jade, [(10, 34), (23, 21), (32, 31), (23, 25), (20, 30)])
    mark(night, [(11, 35), (25, 28), (29, 30), (39, 24), (47, 34)])
    mark(paper, [(20, 25), (23, 21), (27, 25), (23, 24)])
    mark(jade, [(13, 35), (44, 33), (29, 36)])
    mark(gold, [(23, 38), (36, 37), (29, 39)])
    mark(jade, [(46, 39), (51, 14), (48, 35)])
    c.restoreGState()

    mark(night, [(6, 49), (w - 10, 42), (w - 24, 46)])
    mark(gold, [(0, 52), (17, 48), (w * 0.73, 46)])
    mark(sea, [(6, 46), (w * 0.45, 43), (32, 46)])
    mark(gold, [(9, 51), (w * 0.45, 48), (34, 51)])
    mark(gold, [(w - 46, 6), (w, 1), (w - 9, 5)])
    mark(sea, [(w - 14, 43), (w - 2, 14), (w - 9, 38)])
    c.saveGState()
    c.setFillColor(paper)
    c.textMatrix = .identity
    c.translateBy(x: 56, y: 33)
    c.scaleBy(x: min(1, (w - 80) / advance), y: -1)
    CTLineDraw(line, c)
    c.restoreGState()
  }
}

final class LocationHUD: UIView {
  private var placard = LocationPlacard()
  private var ink: LocationInk?
  private var room = CGRect.zero
  private var resumed: LocationPlacard?
  private var awaitingField = 0
  private var revealed: UInt8 = 0

  /// Reorient a player coming back to a saved walk. A live cartridge
  /// announcement always wins, including its own scrolling and teardown.
  func beginSession() {
    update(false)
    // A restored snapshot can precede the first eligible field sample.
    // Never request a late caption when leaving an unrelated screen.
    awaitingField = 45
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    isUserInteractionEnabled = false
    isOpaque = false
    contentMode = .redraw
    layer.shadowOpacity = 0.32
    layer.shadowRadius = 4
    layer.shadowOffset = CGSize(width: 0, height: 3)
  }

  required init?(coder: NSCoder) { fatalError() }

  func arrange(_ available: CGRect) {
    room = available
    position()
  }

  private func position() {
    guard let ink, room.width > 100 else {
      isHidden = true
      return
    }
    let pose = LocationInk.pose(revealed)
    frame = CGRect(
      x: room.minX + 10, y: room.minY + 5 - pose.rise,
      width: ink.width(in: room.width - 20), height: LocationInk.height)
    alpha = pose.opacity
    isHidden = false
  }

  func update(_ field: Bool) {
    if awaitingField > 0 {
      awaitingField -= 1
      if field {
        var place = LocationPlacard()
        if locationOnResume(&place) {
          resumed = place
          awaitingField = 0
        }
      }
    }
    guard field else {
      placard = LocationPlacard()
      resumed = nil
      hide()
      return
    }
    let caption: LocationPlacard
    if locationPlacardRead(&placard) {
      resumed = nil
      awaitingField = 0
      caption = placard
      revealed = placard.revealed
    } else if let saved = resumed, let now = gameReadFrame()?.pointee,
      now.frame &- saved.frame < 185
    {
      let age = Int(now.frame &- saved.frame)
      caption = saved
      revealed = UInt8(min(40, age * 3, (185 - age) * 2))
    } else {
      resumed = nil
      hide()
      return
    }
    let name = withUnsafeBytes(of: caption.name) {
      String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
    }
    if ink?.name != name {
      ink = LocationInk(name)
      accessibilityLabel = name
      isAccessibilityElement = true
      setNeedsDisplay()
    }
    position()
  }

  private func hide() {
    ink = nil
    isHidden = true
    if isAccessibilityElement {
      isAccessibilityElement = false
      accessibilityLabel = nil
    }
  }

  override func draw(_ rect: CGRect) {
    if let c = UIGraphicsGetCurrentContext() { ink?.draw(c, width: bounds.width) }
  }
}
