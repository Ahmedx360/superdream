import CoreGraphics
import CoreText
import Foundation
import ImageIO

// The same upper sheet is drawn in the host replay and by FeedingHUD.
final class FeedingInk {
  private let chalk = CGColor(red: 1, green: 0.977, blue: 0.916, alpha: 1)
  private let gold = CGColor(red: 1, green: 0.81, blue: 0.295, alpha: 1)
  private let mint = CGColor(red: 0.34, green: 0.94, blue: 0.78, alpha: 1)
  private let slate = CGColor(red: 0.055, green: 0.119, blue: 0.173, alpha: 1)
  private var species = 0
  private var face: CGImage?

  private func portrait(_ id: Int) -> CGImage? {
    if species != id {
      species = id
      face = nil
      for path in ["rescue/face\(id).png", "dex/\(id)/face.png"] {
        if let src = CGImageSourceCreateWithURL(content.appendingPathComponent(path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil)
        {
          face = image
          break
        }
      }
    }
    return face
  }

  func draw(_ page: Feeding.Page, in rect: CGRect, context c: CGContext) {
    let w = rect.width
    let h = rect.height
    guard w > 120, h > 100 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: rect)
    c.translateBy(x: rect.minX, y: rect.minY)
    func label(
      _ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat,
      _ size: CGFloat, _ color: CGColor, right: Bool = false
    ) {
      let font = CTFontCreateWithName("AvenirNextCondensed-HeavyItalic" as CFString, size, nil)
      let string = NSAttributedString(
        string: text,
        attributes: [
          NSAttributedString.Key(kCTFontAttributeName as String): font,
          NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ])
      let line = CTLineCreateWithAttributedString(string)
      let length = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      c.saveGState()
      c.translateBy(x: x + (right ? max(0, width - length) : 0), y: y + size * 0.33)
      c.scaleBy(x: min(1, width / max(1, length)), y: -1)
      c.textMatrix = .identity
      c.textPosition = .zero
      CTLineDraw(line, c)
      c.restoreGState()
    }
    func stroke(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ color: CGColor) {
      c.setLineCap(.round)
      c.setLineWidth(width)
      c.setStrokeColor(color)
      c.strokeLineSegments(between: [a, b])
    }
    label(page.block, 6, 19, w - 58, 22, gold)
    guard let mon = page.selected else {
      label("Return to Case", 8, h / 2, w - 16, 24, chalk)
      return
    }
    let floor = h - 26
    let height = floor - 42
    let side = min(w * 0.39, height, 180)
    var center = CGPoint(x: w * 0.21, y: 42 + height / 2)
    if let actor = page.actor {
      let unit = min(w / 240, height / 144)
      func project(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: w / 2 + (x - 120) * unit, y: 44 + height / 2 + (y - 72) * unit)
      }
      center = project(actor.x, actor.y)
      // The hand opens toward the departing block. Its reach follows
      // separation from the thrower's side, including the catch frame.
      let reach = page.held ? 0 : min(1, max(0, (174 - (page.projectile?.x ?? 0)) / 56))
      let palm = project(188 - 14 * reach, 100 - 10 * reach)
      let cuff = project(207 - 9 * reach, 121 - 8 * reach)
      let sleeve = project(219, 133)
      stroke(sleeve, cuff, unit * 37, slate)
      stroke(cuff, palm, unit * 26, slate)
      stroke(cuff, palm, unit * 20, chalk)
      stroke(sleeve, cuff, unit * 29, mint)
      stroke(
        project(211 - 9 * reach, 112 - 8 * reach), project(198 - 9 * reach, 125 - 8 * reach),
        unit * 5, gold)
      stroke(palm, project(180 - 15 * reach, 99 - 10 * reach), unit * 19, chalk)
      for i in 0..<3 {
        let tip = project(169 + CGFloat(i) * 3 - 18 * reach, 95 + CGFloat(i) * 5 - 15 * reach)
        stroke(palm, tip, unit * 5, chalk)
      }
      stroke(palm, project(193 - 10 * reach, 88 - 12 * reach), unit * 8, chalk)
      if page.held || page.projectile != nil {
        let point = page.projectile.map { project($0.x, $0.y) } ?? project(178, 82)
        if let ball = page.projectile {
          let trail = (ball.y - 6) * 0.35 * (ball.x > 126 ? 1 : -1)
          stroke(project(ball.x + 18, ball.y + trail), point, unit * 2, gold)
        }
        c.saveGState()
        c.translateBy(x: point.x, y: point.y)
        c.rotate(by: (point.x - w / 2) * 0.022)
        c.scaleBy(x: unit, y: unit)
        let colors = [
          0, 0xff3849, 0x378df8, 0xff88bb, 0x37ce76, 0xffce35, 0xab61e5, 0x504acc,
          0x9f654c, 0x50ddff, 0x939934, 0x93959d, 0x12131b, 0xfffdf1, 0xffb621,
        ]
        let rgb = colors[page.color]
        c.setFillColor(
          red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
          blue: CGFloat(rgb & 255) / 255, alpha: 1)
        let top = CGPoint(x: 0, y: -13)
        let left = CGPoint(x: -12, y: -6)
        let right = CGPoint(x: 12, y: -6)
        let middle = CGPoint(x: 0, y: 1)
        let bottom = CGPoint(x: 0, y: 14)
        let corner = CGPoint(x: 12, y: 7)
        c.setStrokeColor(slate)
        c.setLineWidth(2)
        c.setLineJoin(.round)
        c.addLines(between: [top, right, corner, bottom, CGPoint(x: -12, y: 7), left, top])
        c.drawPath(using: .fillStroke)
        c.setFillColor(red: 0, green: 0, blue: 0.15, alpha: 0.32)
        c.addLines(between: [middle, right, corner, bottom])
        c.fillPath()
        c.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.43)
        c.addLines(between: [left, top, right, middle])
        c.fillPath()
        stroke(left, top, 2, chalk)
        c.restoreGState()
      }
    } else {
      let x = w * 0.44
      let pitch = height / 6
      let size = min(19, pitch * 0.75)
      for i in 0..<6 {
        let y = 42 + (CGFloat(i) + 0.5) * pitch
        let gain = i < 5 ? page.gains[i] : 0
        let value = mon.stats[i]
        let active = page.mode == .result(i) && i < 5
        let color = active ? gold : mint
        let detail = gain == 0 ? "\(value)" : "\(value)  +\(gain)"
        label(page.labels[i], x, y - 3, (w - x) * 0.57, size, active ? gold : chalk)
        label(detail, x + (w - x) * 0.58, y - 3, (w - x) * 0.39, size, color, right: true)
        let start = CGPoint(x: x, y: y + pitch * 0.39)
        stroke(start, CGPoint(x: w - 6, y: start.y), 5, slate)
        let animated = CGFloat(value - gain) + CGFloat(gain) * CGFloat(page.progress) / 10
        if animated > 0 {
          stroke(start, CGPoint(x: x + (w - x - 6) * animated / 255, y: start.y), 4, color)
        }
      }
    }
    let radius = page.actor == nil ? side / 2 : min(side / 2, height * 0.32)
    let disc = CGRect(
      x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
    c.setFillColor(slate)
    c.fillEllipse(in: disc)
    if let face = portrait(mon.species) {
      c.saveGState()
      c.addEllipse(in: disc)
      c.clip()
      c.translateBy(x: center.x, y: center.y)
      c.scaleBy(x: 1, y: -1)
      c.draw(face, in: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
      c.restoreGState()
    } else {
      label(mon.name, disc.minX + 6, center.y, disc.width - 12, 20, chalk)
    }
    label("\(mon.name)   Lv\(mon.level)", 6, floor + 11, w - 12, 18, chalk)
  }
}
