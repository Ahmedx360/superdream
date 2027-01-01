import CoreGraphics
import CoreText
import Foundation

private func text<T>(_ field: T) -> String {
  withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

// Coordinates are shared by the ink drawing and touch routing, including
// the smaller match junctions between the two banks of eight names.
struct DomeChart {
  let size: CGSize
  private var w: CGFloat { size.width }
  private var h: CGFloat { size.height }
  private var foot: CGFloat { min(50, h * 0.16) }
  private var body: CGFloat { h - foot - 6 }
  private var pitch: CGFloat { body / 8 }
  private var bank: CGFloat { min(132, w * 0.225) }
  private let ink = CGColor(red: 0.028, green: 0.038, blue: 0.10, alpha: 1)
  private let mint = CGColor(red: 0.33, green: 0.94, blue: 0.76, alpha: 1)
  private let gold = CGColor(red: 1, green: 0.81, blue: 0.32, alpha: 1)
  private let paper = CGColor(red: 1, green: 0.973, blue: 0.88, alpha: 1)

  private func nameBox(_ i: Int) -> CGRect {
    CGRect(x: i < 8 ? 0 : w - bank, y: CGFloat(i % 8) * pitch, width: bank, height: pitch)
  }

  private func level(_ i: Int) -> Int {
    i < 16 ? 0 : i < 24 ? 1 : i < 28 ? 2 : i < 30 ? 3 : 4
  }

  private func parent(_ i: Int) -> Int { 16 + i / 2 }

  func point(_ i: Int) -> CGPoint {
    if i < 16 {
      let r = nameBox(i)
      return CGPoint(x: r.midX, y: r.midY)
    }
    if i == 30 { return CGPoint(x: w / 2, y: body / 2) }
    let depth = level(i)
    let count = 8 >> depth
    let x = bank + (w / 2 - bank) * (CGFloat(depth) - 0.42) / 3.58
    let y = body * (CGFloat(i % count) + 0.5) / CGFloat(count)
    return CGPoint(x: i % (2 * count) < count ? x : w - x, y: y)
  }

  private func button(_ index: Int) -> CGRect {
    let step = w / 6
    return CGRect(
      x: CGFloat(index) * step, y: h - foot, width: index == 4 ? step * 2 : step, height: foot)
  }

  private let arrows: [Int32] = [32, 64, 128, 16]

  func hit(_ location: CGPoint, _ p: Dome.Page) -> Dome.Action? {
    guard p.state.ready, CGRect(origin: .zero, size: size).contains(location) else { return nil }
    if p.state.results { return button(4).contains(location) ? .advance : nil }
    if button(4).contains(location) { return .back }
    if p.state.card {
      for (i, key) in arrows.enumerated() where button(i).contains(location) {
        return Int32(p.state.arrows) & key != 0 ? .arrow(key) : nil
      }
      return nil
    }
    for i in 0..<16 where nameBox(i).contains(location) { return .node(i) }
    func distance(_ i: Int) -> CGFloat {
      hypot(point(i).x - location.x, point(i).y - location.y)
    }
    let last = min(30, 32 - (8 >> Int(p.state.round)) - 1)
    if let i = (16...last).min(by: { distance($0) < distance($1) }), distance(i) <= 22 {
      return .node(i)
    }
    return nil
  }

  func draw(_ c: CGContext, _ p: Dome.Page, previous: Dome.Page?, reduceMotion: Bool) {
    guard w > 0, h > 0 else { return }
    let s = p.state
    func tile(_ r: CGRect, _ color: CGColor, _ alpha: CGFloat = 1) {
      c.setFillColor(color.copy(alpha: alpha)!)
      let radius = min(10, r.height / 3)
      c.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
      c.fillPath()
    }
    func label(_ value: String, _ r: CGRect, _ color: CGColor, _ maxSize: CGFloat = 20) {
      let font = CTFontCreateWithName(
        "AvenirNextCondensed-Heavy" as CFString, min(maxSize, r.height * 0.72), nil)
      let line = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: value,
          attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
          ]))
      let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      let scale = min(1, (r.width - 6) / max(1, width))
      c.saveGState()
      c.translateBy(x: r.midX, y: r.midY)
      c.scaleBy(x: scale, y: -scale)
      c.textMatrix = .identity
      c.textPosition = CGPoint(
        x: -width / 2, y: -(CTFontGetAscent(font) - CTFontGetDescent(font)) / 2)
      CTLineDraw(line, c)
      c.restoreGState()
    }

    func tree() {
      let span = (w / 2 - bank) / 3.58
      let radius = min(12, span * 0.32, pitch * 0.33)
      let pulse = reduceMotion ? 0 : 1.5 * sin(CGFloat(s.frame % 60) * .pi / 30)
      c.setLineCap(.round)
      c.setLineJoin(.round)
      var winners = [Int: Int]()
      for row in 0..<16 {
        var node = row
        for _ in 0..<p.seeds[row].wins {
          node = parent(node)
          winners[node] = row
        }
      }
      let reveal = s.results && !reduceMotion ? CGFloat(s.tick) / 64 : 1
      for i in 0..<30 {
        let target = parent(i)
        let start = point(i)
        let end = point(target)
        let won = winners[target] != nil && winners[target] == (i < 16 ? i : winners[i])
        let origin = CGPoint(x: i < 16 ? (i < 8 ? bank : w - bank) : start.x, y: start.y)
        let bend = CGPoint(x: end.x, y: start.y)
        let fresh = won && s.results && level(target) == Int(s.round)
        func stroke(_ color: CGColor, _ width: CGFloat) {
          c.setStrokeColor(color)
          c.setLineWidth(width)
          c.addLines(between: [origin, bend, end])
          c.strokePath()
        }
        if !won || (fresh && reveal < 1) { stroke(paper.copy(alpha: 0.31)!, 1.5) }
        if fresh && reveal < 1 {
          let length = abs(end.x - origin.x) + abs(end.y - origin.y)
          if reveal > 0 {
            c.saveGState()
            c.setLineDash(phase: 0, lengths: [length * reveal, length])
            stroke(mint, 3)
            c.restoreGState()
          }
        } else if won {
          stroke(mint, 3)
        }
      }
      for i in 0..<16 {
        let seed = p.seeds[i]
        let selected = !s.results && p.focus == i
        let box = nameBox(i).insetBy(dx: 1, dy: min(4, pitch * 0.07))
        tile(
          box, selected ? gold : seed.player ? mint : paper,
          selected ? 1 : seed.player ? 0.25 : 0.09)
        label(
          text(seed.name), box,
          selected ? ink : seed.player ? mint : seed.out ? paper.copy(alpha: 0.58)! : paper)
      }
      for i in 16...30 {
        let center = point(i)
        let selected = !s.results && p.focus == i
        let open = level(i) <= Int(s.round) + (s.results ? 0 : 1)
        let reached = winners[i] != nil && (level(i) != Int(s.round) || reveal == 1)
        let color =
          selected ? gold : reached ? mint : open ? paper : paper.copy(alpha: 0.25)!
        let r = radius * (i == 30 ? 1.3 : 1)
        let disc = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        c.setFillColor(ink)
        c.fillEllipse(in: disc)
        c.setStrokeColor(color)
        c.setLineWidth(selected ? 3 : 1.5)
        c.strokeEllipse(in: disc)
        if selected { c.strokeEllipse(in: disc.insetBy(dx: -4 - pulse, dy: -4 - pulse)) }
        if open {
          c.setFillColor(color)
          c.fillEllipse(in: disc.insetBy(dx: r * 0.55, dy: r * 0.55))
        }
      }
      let focus = p.focus
      let caption: String
      if s.results {
        let advancing = p.seeds.filter { !$0.out }
        caption =
          advancing.count == 1
          ? text(advancing[0].name) + "  ·  Winner" : "\(advancing.count) teams advance"
      } else if focus == 31 {
        caption = "Exit"
      } else if focus < 16 {
        caption = text(p.seeds[focus].name) + (p.seeds[focus].player ? "  ·  You" : "")
      } else {
        let match = focus - (32 - (32 >> level(focus))) + 1
        caption =
          (focus == 30 ? "Final" : "Round \(level(focus))  ·  Match \(match)")
          + (winners[focus].map { "  ·  " + text(p.seeds[$0].name) } ?? "")
      }
      label(caption, CGRect(x: 0, y: h - foot, width: w * 2 / 3, height: foot), gold)
    }

    func card(_ page: Dome.Page) {
      let f = page.state
      let band = body * 0.16
      func team(_ t: DomeTeam, _ x: CGFloat, _ width: CGFloat, _ color: CGColor) {
        let seed = page.seeds[Int(t.row)]
        let title = CGRect(x: x + 2, y: f.match ? band : 0, width: width - 4, height: band)
        tile(title, color, color.alpha)
        label(text(t.role) + "  " + text(seed.name), title, ink, 23)
        let step = f.match ? (body - 3 * band) / 3 : body * 0.14
        for (i, name) in [text(t.first), text(t.second), text(t.third)].enumerated() {
          let r = CGRect(
            x: x + 3, y: title.maxY + CGFloat(i) * step + 2, width: width - 6, height: step - 4)
          tile(r, color, color.alpha * 0.12)
          let d = min(21, step * 0.53, width * 0.11)
          let mark = CGRect(x: x + width * 0.09, y: r.midY - d / 2, width: d, height: d)
          c.setStrokeColor(color)
          c.setLineWidth(2)
          c.strokeEllipse(in: mark)
          c.move(to: CGPoint(x: mark.minX, y: mark.midY))
          c.addLine(to: CGPoint(x: mark.maxX, y: mark.midY))
          c.strokePath()
          c.setFillColor(color)
          c.fillEllipse(in: mark.insetBy(dx: d * 0.31, dy: d * 0.31))
          label(
            name, r.insetBy(dx: width * 0.10, dy: 0).offsetBy(dx: width * 0.07, dy: 0),
            paper.copy(alpha: color.alpha)!, 22)
        }
      }
      if f.match {
        label(text(f.heading), CGRect(x: 0, y: 0, width: w, height: band), gold, 23)
        let depth = level(page.focus)
        func tint(_ t: DomeTeam, _ color: CGColor) -> CGColor {
          let seed = page.seeds[Int(t.row)]
          return seed.out && seed.wins < depth ? paper.copy(alpha: 0.55)! : color
        }
        team(f.left, 0, w / 2, tint(f.left, mint))
        team(f.right, w / 2, w / 2, tint(f.right, gold))
        label(text(f.commentary), CGRect(x: 0, y: body - band, width: w, height: band), paper, 21)
      } else {
        team(f.left, 0, w, mint)
        let line = body * 0.132
        for (i, note) in [text(f.heading), text(f.style), text(f.training)].enumerated() {
          label(
            note, CGRect(x: 0, y: body * 0.60 + CGFloat(i) * line, width: w, height: line),
            i == 0 ? gold : paper)
        }
      }
    }

    c.saveGState()
    if s.closing { c.setAlpha(0.58) }
    if !s.card {
      tree()
    } else {
      c.saveGState()
      c.clip(to: CGRect(x: 0, y: 0, width: w, height: body))
      if !reduceMotion, s.slide != 0, let old = previous {
        let dx: CGFloat = s.slide == 6 ? -w : s.slide == 7 ? w : 0
        let dy: CGFloat = s.slide == 4 ? -body : s.slide == 5 ? body : 0
        let fraction = min(1, CGFloat(s.tick) / (dx == 0 ? 40 : 64))
        c.translateBy(x: -dx * fraction, y: -dy * fraction)
        card(old)
        c.translateBy(x: dx, y: dy)
      }
      card(p)
      c.restoreGState()
      for (i, key) in arrows.enumerated() where Int32(s.arrows) & key != 0 {
        let r = button(i).insetBy(dx: 2, dy: 1)
        tile(r, mint, 0.18)
        label(["←", "↑", "↓", "→"][i], r, mint, 26)
      }
    }
    let back = button(4).insetBy(dx: 2, dy: 1)
    if s.results {
      if s.ready {
        tile(back, gold)
        label("A  Next", back, ink)
      }
      c.restoreGState()
      return
    }
    let selected = !s.card && p.focus == 31
    tile(back, gold, selected ? 1 : 0.15)
    label(s.card ? "B  Back" : "B  Exit", back, selected ? ink : gold)
    c.restoreGState()
  }
}
