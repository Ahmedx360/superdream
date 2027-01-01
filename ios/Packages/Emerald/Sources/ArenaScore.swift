import CoreGraphics
import CoreText
import Foundation

// A snapshot can enter partway through a ruling. Only the cartridge reveals
// a new row or declares the whole match over.
struct ArenaScore: Equatable {
  let names: [String]
  let categories: [String]
  let marks: [Int]
  let totals: [Int]
  let verdict: Bool
  let result: String?

  init?(_ card: ArenaJudgment, outcome: Int32, ally: String, foe: String) {
    switch Int(outcome) {
    case BattleWon: result = "Victory"
    case BattleLost: result = "Defeat"
    case BattleForfeited: result = "Forfeit"
    case BattleDrew: result = "Draw"
    default:
      guard card.visible else { return nil }
      result = nil
    }
    names = [ally, foe]
    categories = [
      Duel.text(card.categories.0), Duel.text(card.categories.1), Duel.text(card.categories.2),
    ]
    marks = [card.points.0, card.points.1, card.points.2].prefix(Int(card.rows)).map(Int.init)
    totals = [Int(card.total.0), Int(card.total.1)]
    verdict = card.verdict
  }

  var spoken: String {
    if let result { return result }
    return names.indices.map { side in
      let rows = marks.indices.map { "\(categories[$0]) \(side == 0 ? marks[$0] : 2 - marks[$0])" }
      return ([names[side]] + rows + [String(totals[side])]).joined(separator: ", ")
    }.joined(separator: ". ")
  }

  // Top-left coordinates. Leave the dry ends of the brush clear.
  func paint(_ c: CGContext, in box: CGRect) {
    let w = box.width
    let h = box.height
    let cream = CGColor(red: 1, green: 0.99, blue: 0.95, alpha: 1)
    let gold = CGColor(red: 1, green: 0.86, blue: 0.41, alpha: 1)
    let colors = [
      CGColor(red: 0.51, green: 1, blue: 0.83, alpha: 1),
      CGColor(red: 1, green: 0.75, blue: 0.55, alpha: 1),
    ]
    func line(
      _ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat,
      _ width: CGFloat, _ color: CGColor, accent: Bool = false
    ) {
      let face = accent ? "AvenirNextCondensed-HeavyItalic" : "AvenirNext-DemiBold"
      let font = CTFontCreateWithName(face as CFString, size, nil)
      let run = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: text,
          attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
          ]))
      let rect = CTLineGetBoundsWithOptions(run, .useGlyphPathBounds)
      let scale = min(1, width / max(1, rect.width))
      c.saveGState()
      c.translateBy(x: x, y: y)
      c.scaleBy(x: scale, y: -scale)
      c.textMatrix = .identity
      c.textPosition = CGPoint(x: -rect.midX, y: -rect.midY)
      CTLineDraw(run, c)
      c.restoreGState()
    }
    if let result {
      line(result.uppercased(), w * 0.5, h * 0.49, min(31, h * 0.46), w * 0.6, gold, accent: true)
      return
    }

    let unit = min(19, h * 0.134)
    for side in names.indices {
      let x = w * (side == 0 ? 0.235 : 0.735)
      let color = colors[side]
      line(names[side], x, h * 0.25, unit, w * 0.235, color, accent: true)
      let highlighted = verdict && totals[side] >= totals[1 - side]
      line(
        String(totals[side]), x, h * 0.73, unit * 1.33, w * 0.15,
        highlighted ? gold : cream, accent: true)
      for row in marks.indices {
        let n = side == 0 ? marks[row] : 2 - marks[row]
        let y = h * (0.38 + 0.11 * CGFloat(row))
        let r = min(unit * 0.26, w * 0.014)
        c.setStrokeColor(color)
        c.setLineWidth(max(1, r * 0.48))
        c.setLineCap(.round)
        c.beginPath()
        if n == 2 {
          c.addArc(
            center: CGPoint(x: x, y: y), radius: r, startAngle: -0.9, endAngle: 5.6,
            clockwise: false)
        } else if n == 1 {
          c.move(to: CGPoint(x: x, y: y - r))
          c.addLine(to: CGPoint(x: x + r, y: y + r))
          c.addLine(to: CGPoint(x: x - r, y: y + r))
          c.closePath()
        } else {
          for sign: CGFloat in [-1, 1] {
            c.move(to: CGPoint(x: x - r, y: y - sign * r))
            c.addLine(to: CGPoint(x: x + r, y: y + sign * r))
          }
        }
        c.strokePath()
      }
    }
    for row in categories.indices {
      line(
        categories[row], w * 0.49, h * (0.38 + 0.11 * CGFloat(row)), unit * 0.86,
        w * 0.25, row == marks.count - 1 && !verdict ? gold : cream)
    }
  }
}

#if canImport(UIKit)
  import UIKit

  final class ArenaScoreView: UIView {
    private var score: ArenaScore?
    var compact: Bool { score?.result != nil }

    func display(_ next: ArenaScore?) {
      guard next != score else { return }
      score = next
      isHidden = next == nil
      accessibilityLabel = next?.spoken
      setNeedsDisplay()
      guard next != nil, !UIAccessibility.isReduceMotionEnabled else { return }
      let dissolve = CATransition()
      dissolve.type = .fade
      dissolve.duration = 0.16
      layer.add(dissolve, forKey: "award")
    }

    override func draw(_ rect: CGRect) {
      if let c = UIGraphicsGetCurrentContext() { score?.paint(c, in: bounds) }
    }
  }
#endif
