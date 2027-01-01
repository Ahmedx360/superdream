import CoreGraphics
import Foundation

extension SlotMachine.Page {
  var showingBonus: Bool { phase == 10 && ((1...10).contains(stage) || stage >= 14) }
  var awarded: Bool { phase == 10 && (8...13).contains(stage) && dial > 0 }
  /// Phase 15 fixes the entire prize before the credit meter starts ticking.
  /// Book the remaining award once, even when joining partway through a win.
  /// START changes the count-up speed but never awards a second set of coins.
  func newPrize(after previous: Self?) -> Int {
    guard phase == 15, payout > 0, previous?.phase != 15 || previous?.payout == 0 else { return 0 }
    return min(payout, max(0, 9999 - credit))
  }

  var payoutText: String {
    let result = replay ? "REPLAY" : "PAYOUT"
    if payout == 0 { return replay ? result : "PAID" }
    return "\(result)   +\(payout)"
  }
}

// Coordinates are in drum space. The diagonals join the symbol centers,
// with short horizontal leads out to the lamps on the bezel.
struct SlotDrums {
  let ink, paper, mint, gold, pink: CGColor
  private static let rows = [(0, 0), (-1, -1), (1, 1), (-1, 1), (1, -1)]
  private let glass, trim, edge: CGGradient

  init(ink: CGColor, paper: CGColor, mint: CGColor, gold: CGColor, pink: CGColor) {
    self.ink = ink
    self.paper = paper
    self.mint = mint
    self.gold = gold
    self.pink = pink
    glass = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [
        CGColor(red: 0.23, green: 0.20, blue: 0.38, alpha: 1),
        CGColor(red: 0.81, green: 0.73, blue: 0.72, alpha: 1),
        paper, CGColor(gray: 1, alpha: 1), paper,
        CGColor(red: 0.71, green: 0.64, blue: 0.78, alpha: 1),
        CGColor(red: 0.19, green: 0.17, blue: 0.32, alpha: 1),
      ] as CFArray, locations: [0, 0.055, 0.2, 0.43, 0.72, 0.92, 1])!
    let copper = CGColor(red: 0.64, green: 0.32, blue: 0.09, alpha: 1)
    trim = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [copper, gold, paper, gold, copper, gold, copper] as CFArray,
      locations: [0, 0.13, 0.23, 0.35, 0.65, 0.86, 1])!
    edge = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [
        ink.copy(alpha: 0.29)!, ink.copy(alpha: 0)!, ink.copy(alpha: 0)!,
        ink.copy(alpha: 0.27)!,
      ] as CFArray, locations: [0, 0.085, 0.9, 1])!
  }

  func draw(
    _ p: SlotMachine.Page, in c: CGContext, size: CGSize, reduceMotion: Bool,
    symbol: (Int) -> CGImage?
  ) {
    let w = size.width
    let h = size.height
    let col = (w - 12) / 3
    let row = (h - 16) / 3
    guard col > 4, row > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    let frame = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
    let housing = CGPath(roundedRect: frame, cornerWidth: 18, cornerHeight: 18, transform: nil)
    c.addPath(housing)
    c.setFillColor(ink)
    c.fillPath()
    c.saveGState()
    c.addPath(housing)
    c.setLineWidth(3)
    c.replacePathWithStrokedPath()
    c.clip()
    c.drawLinearGradient(
      trim, start: .zero, end: CGPoint(x: w, y: h * 0.45), options: .drawsAfterEndLocation)
    c.restoreGState()
    let win = p.phase == 15
    let lines = (0..<[0, 1, 3, 5][p.bet]).filter { !win || p.lamps[$0] > 0 }
    func center(_ reel: Int, _ line: Int) -> CGPoint {
      let ends = Self.rows[line]
      let offset = reel == 0 ? ends.0 : reel == 2 ? ends.1 : (ends.0 + ends.1) / 2
      return CGPoint(x: 6 + (CGFloat(reel) + 0.5) * col, y: h / 2 + CGFloat(offset) * row)
    }
    let drums = (0..<3).map { i -> (CGRect, CGPath) in
      let drum = CGRect(x: 8 + CGFloat(i) * col, y: 8, width: col - 4, height: h - 16)
      let r = min(12, row / 3)
      return (drum, CGPath(roundedRect: drum, cornerWidth: r, cornerHeight: r, transform: nil))
    }
    for (drum, outline) in drums {
      c.saveGState()
      c.addPath(outline)
      c.clip()
      c.drawLinearGradient(
        glass, start: CGPoint(x: 0, y: 8), end: CGPoint(x: 0, y: h - 8), options: [])
      c.drawLinearGradient(
        edge, start: CGPoint(x: drum.minX, y: 0), end: CGPoint(x: drum.maxX, y: 0), options: [])
      // Narrow reflections on the bend, behind the moving stamps.
      for t: CGFloat in [0, 0.028] {
        let y = drum.minY + (0.115 + t) * drum.height
        c.move(to: CGPoint(x: drum.minX, y: y))
        c.addQuadCurve(
          to: CGPoint(x: drum.maxX, y: y - row * 0.12),
          control: CGPoint(x: drum.midX, y: y - row * 0.14))
        c.addLine(to: CGPoint(x: drum.minX, y: y + row * (t == 0 ? 0.063 : 0.022)))
        c.setFillColor(CGColor(gray: 1, alpha: t == 0 ? 0.63 : 0.38))
        c.fillPath()
      }
      c.restoreGState()
    }
    func symbols() {
      for (i, pair) in drums.enumerated() {
        let (drum, outline) = pair
        c.saveGState()
        c.addPath(outline)
        c.clip()
        c.interpolationQuality = .none
        let edge = min(row * 1.21, drum.width * 0.98)
        for idx in 5 * i..<5 * i + 5 {
          guard let image = symbol(Int(p.marks[2 * idx])) else { continue }
          let step = (CGFloat(p.marks[2 * idx + 1]) - 76) / 24
          let y = h / 2 + step * row
          let height = edge * (1 - 0.084 * min(2, abs(step)))
          c.saveGState()
          if win && !lines.isEmpty && !lines.contains(where: { center(i, $0).y == y }) {
            c.setAlpha(0.52)
          }
          c.translateBy(x: drum.midX - edge / 2, y: y + height / 2)
          c.scaleBy(x: 1, y: -1)
          c.draw(image, in: CGRect(x: 0, y: 0, width: edge, height: height))
          c.restoreGState()
        }
        c.restoreGState()
        if i == p.reel && p.phase == 12 {
          c.setStrokeColor(mint)
          c.setLineWidth(4)
          c.addPath(outline)
          c.strokePath()
        }
      }
    }
    // Keep the winning marks legible even at intersecting paylines.
    if !win { symbols() }
    c.setLineCap(.round)
    c.setLineJoin(.round)
    for line in lines {
      let first = center(0, line)
      let last = center(2, line)
      let left = CGPoint(x: 6, y: first.y)
      let right = CGPoint(x: w - 6, y: last.y)
      let color = [mint, gold, pink][(line + 1) / 2]
      let pulse = reduceMotion ? 0.5 : CGFloat(p.lamps[line]) / 9
      let path = CGMutablePath()
      path.addLines(between: [left, first, last, right])
      if win {
        c.setLineWidth(5)
        c.setStrokeColor(ink.copy(alpha: 0.46)!)
        c.addPath(path)
        c.strokePath()
      }
      c.setStrokeColor(color.copy(alpha: win ? 0.68 + 0.32 * pulse : 0.27)!)
      c.setLineWidth(win ? 2 + pulse : 2.5)
      c.addPath(path)
      c.strokePath()
      if win {
        for t: CGFloat in [0.25, 0.75] {
          let x = first.x + (last.x - first.x) * t
          let y = first.y + (last.y - first.y) * t
          let r = min(row * 0.13, 5 + 3 * pulse)
          c.move(to: CGPoint(x: x, y: y - r))
          c.addLine(to: CGPoint(x: x + r * 0.72, y: y))
          c.addLine(to: CGPoint(x: x, y: y + r))
          c.addLine(to: CGPoint(x: x - r * 0.72, y: y))
          c.closePath()
          c.setStrokeColor(ink)
          c.setLineWidth(1.5)
          c.setFillColor(color)
          c.drawPath(using: .fillStroke)
          c.setFillColor(paper)
          c.fillEllipse(in: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3))
        }
      }
      for point in [left, right] {
        let radius: CGFloat = win ? 4 + 1.5 * pulse : 4
        let dot = CGRect(
          x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)
        c.setStrokeColor(ink)
        c.setLineWidth(1)
        c.strokeEllipse(in: dot)
        c.setFillColor(color)
        c.fillEllipse(in: dot)
        c.setFillColor(paper)
        c.fillEllipse(in: CGRect(x: point.x - 2, y: point.y - 2.8, width: 2.6, height: 1.7))
        if win {
          c.setFillColor(paper)
          c.fillEllipse(in: dot.insetBy(dx: radius / 2, dy: radius / 2))
        }
      }
    }
    if win { symbols() }
  }
}
