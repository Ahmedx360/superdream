import CoreGraphics
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#endif

struct ContestResultsLayout {
  let title, stage, board, button: CGRect

  init(_ area: CGRect) {
    let b = area.insetBy(dx: 7, dy: 3)
    let head = min(37, b.height * 0.105)
    let foot = min(58, max(44, b.height * 0.13))
    let body = min(334, (b.height - head - foot) * 0.77)
    title = CGRect(x: b.minX, y: b.minY, width: b.width, height: head)
    button = CGRect(
      x: b.midX - min(105, b.width / 2), y: b.maxY - foot,
      width: min(210, b.width), height: foot)
    board = CGRect(x: b.minX, y: button.minY - body, width: b.width, height: body)
    stage = CGRect(x: b.minX, y: title.maxY, width: b.width, height: board.minY - title.maxY)
  }
}

struct ContestResultsInk {
  let c: CGContext
  private let ink = 0x090d20, paper = 0xfff6dc, gold = 0xffcf52, mint = 0x56f1c6

  private func color(_ value: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
      red: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
      blue: CGFloat(value & 255) / 255, alpha: alpha)
  }

  private func ribbon(_ b: CGRect, _ rgb: Int, _ alpha: CGFloat = 1) {
    let lean = min(10, b.height / 5, b.width / 3)
    c.setFillColor(color(rgb, alpha))
    c.addLines(between: [
      CGPoint(x: b.minX + lean, y: b.minY), CGPoint(x: b.maxX, y: b.minY),
      CGPoint(x: b.maxX - lean, y: b.maxY), CGPoint(x: b.minX, y: b.maxY),
    ])
    c.fillPath()
  }

  private func text(_ string: String, _ box: CGRect, _ size: CGFloat, _ rgb: Int) {
    let font = CTFontCreateWithName(
      "AvenirNextCondensed-HeavyItalic" as CFString,
      min(size, box.height * 0.91), nil)
    let line = CTLineCreateWithAttributedString(
      NSAttributedString(
        string: string,
        attributes: [
          NSAttributedString.Key(kCTFontAttributeName as String): font,
          NSAttributedString.Key(kCTForegroundColorAttributeName as String): color(rgb),
        ]))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    c.saveGState()
    c.translateBy(x: box.midX, y: box.midY + CTFontGetCapHeight(font) * 0.46)
    c.scaleBy(x: min(1, box.width / max(1, width)), y: -1)
    c.textMatrix = .identity
    c.textPosition = CGPoint(x: -width / 2, y: 0)
    CTLineDraw(line, c)
    c.restoreGState()
  }

  private func face(_ image: CGImage?, _ b: CGRect) {
    guard let image else { return }
    let d = min(b.width, b.height)
    c.saveGState()
    c.translateBy(x: b.midX, y: b.midY)
    c.scaleBy(x: 1, y: -1)
    c.draw(image, in: CGRect(x: -d / 2, y: -d / 2, width: d, height: d))
    c.restoreGState()
  }

  private func tally(_ e: ContestResults.Entry, _ b: CGRect, appeal: Bool) {
    let (base, marks) = b.divided(atDistance: appeal ? b.width * 0.3 : 0, from: .minXEdge)
    if appeal { text(String(e.preliminary), base, 17, mint) }
    let pitch = min(marks.width / 10, marks.height * 0.75)
    let radius = pitch * 0.44
    let accent = e.penalty ? 0xff7890 : appeal ? gold : mint
    for i in 0..<e.marks {
      let x = marks.midX + (CGFloat(i) - CGFloat(e.marks - 1) / 2) * pitch
      let y = marks.midY
      c.setFillColor(color(accent, i < e.lit ? 1 : 0.3))
      c.addLines(between: [
        CGPoint(x: x, y: y - radius * 1.25), CGPoint(x: x + radius, y: y),
        CGPoint(x: x, y: y + radius * 1.25), CGPoint(x: x - radius, y: y),
      ])
      c.fillPath()
    }
  }

  private func celebration(_ winner: ContestResults.Entry, _ page: ContestResults.Page, _ b: CGRect)
  {
    c.saveGState()
    c.clip(to: b)
    let t = CGFloat(page.frame)
    let light = CGFloat(page.spotlight) / 32
    if light > 0 {
      let beam = b.insetBy(dx: 0, dy: b.height * (1 - light) / 2)
      ribbon(beam, gold, 0.18)
      ribbon(beam.insetBy(dx: 0, dy: beam.height * 0.16), gold, 0.14)
    }
    for i in 0..<38 {
      let phase = CGFloat(i) * 17
      let x = b.minX + b.width * CGFloat(i * 23 % 38) / 38 + 8 * sin(t / 16 + phase)
      let y =
        b.minY + (phase + t * (0.6 + CGFloat(i % 5) / 5)).truncatingRemainder(dividingBy: b.height)
      ribbon(
        CGRect(x: x, y: y, width: 5, height: 2 + 5 * abs(cos(t / 9 + phase))),
        i % 2 == 0 ? mint : gold, 0.65)
    }
    let (pic, label) = b.divided(atDistance: min(b.width * 0.29, b.height), from: .minXEdge)
    let inset = min(pic.width, pic.height) * 0.08 * (1 - light)
    let portrait = pic.insetBy(dx: inset, dy: inset)
    c.setFillColor(color(gold, 0.25 + light * 0.35))
    c.fillEllipse(in: portrait.insetBy(dx: 3, dy: 3))
    face(winner.portrait, portrait.offsetBy(dx: 0, dy: sin(t / 10) * min(4, pic.height * 0.03)))
    let flag = label.insetBy(dx: 2, dy: max(1, (b.height - 56) / 2))
    ribbon(flag, gold)
    text(page.message, flag.insetBy(dx: 10, dy: 0), 26, ink)
    c.restoreGState()
  }

  func draw(_ p: ContestResults.Page, in area: CGRect) {
    let l = ContestResultsLayout(area)
    c.setFillColor(color(ink))
    c.fill(area)
    text(p.title, l.title, 19, mint)
    if p.victory, let winner = p.entries.first(where: { $0.place == 1 }) {
      celebration(winner, p, l.stage)
    } else {
      let caption = p.message.isEmpty ? (p.scored ? "STANDINGS" : "RESULTS") : p.message
      text(caption, l.stage, 30, gold)
    }

    let h = l.board.height / 4
    for (i, e) in p.entries.enumerated() {
      let b = CGRect(
        x: l.board.minX, y: l.board.minY + CGFloat(i) * h,
        width: l.board.width, height: h
      ).insetBy(dx: 0, dy: 1)
      let accent = e.place == 1 ? gold : i == 3 ? mint : paper
      ribbon(b, accent, e.place == 1 ? 0.25 : i == 3 ? 0.16 : 0.09)
      let (badge, rest) = b.insetBy(dx: 7, dy: 0).divided(
        atDistance: b.width * 0.1, from: .minXEdge)
      if e.place > 0 {
        ribbon(badge.insetBy(dx: 1, dy: b.height * 0.1), accent)
        text("\(e.place)", badge, 28, ink)
      }
      let (pic, info) = rest.divided(atDistance: min(b.height, b.width * 0.16), from: .minXEdge)
      face(e.portrait, pic)
      let (who, score) = info.divided(atDistance: info.width * 0.44, from: .minXEdge)
      let (name, trainer) = who.divided(atDistance: who.height * 0.55, from: .minYEdge)
      text(e.name, name, 21, accent)
      text((i == 3 ? "YOU  ·  " : "") + e.trainer, trainer, 14, i == 3 ? mint : paper)
      let (numbers, bar) = score.insetBy(dx: 4, dy: b.height * 0.09)
        .divided(atDistance: b.height * 0.55, from: .minYEdge)
      let track = bar.insetBy(dx: 0, dy: bar.height * 0.16)
      ribbon(track, paper, 0.15)
      let length = track.width * CGFloat(max(0, min(88, e.gauge))) / 88
      if length > 0 { ribbon(track.divided(atDistance: length, from: .minXEdge).0, accent) }
      if p.scored {
        let delta = e.appeal < 0 ? "− \(-e.appeal)" : "+ \(e.appeal)"
        text("\(e.preliminary) \(delta)  =  \(e.total)", numbers, 20, accent)
      } else {
        tally(e, numbers, appeal: p.preliminaryDone)
      }
    }
    if p.waiting {
      ribbon(l.button.insetBy(dx: 2, dy: 4), mint)
      text("A    CONTINUE", l.button, 19, ink)
    } else {
      let foot = CGRect(x: area.minX, y: l.button.minY, width: area.width, height: l.button.height)
      let legend = p.preliminaryDone ? "PRELIMINARY     /     APPEAL" : "PRELIMINARY"
      text(p.scored ? "PRELIMINARY   +   APPEAL   =   TOTAL" : legend, foot, 15, paper)
    }
  }
}

#if canImport(UIKit)
  final class ContestResultsHUD: UIView {
    private weak var model: ContestResults?
    private let button = UIButton(type: .custom)
    private var area = CGRect.zero

    override init(frame: CGRect) {
      super.init(frame: frame)
      backgroundColor = arcadeInk
      isHidden = true
      contentMode = .redraw
      button.accessibilityLabel = "Continue"
      button.addAction(
        UIAction { [weak self] _ in
          guard let self else { return }
          let b = self.button.frame
          self.model?.touch(CGPoint(x: b.midX, y: b.midY), in: self.area)
        }, for: .touchUpInside)
      addSubview(button)
    }

    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.mode == .field ? available : layout.screen
      area = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
      if area.width > 680 { area = area.insetBy(dx: (area.width - 680) / 2, dy: 0) }
      button.frame = ContestResultsLayout(area).button
      setNeedsDisplay()
    }

    func update(_ model: ContestResults?) {
      self.model = model
      isHidden = model?.page == nil
      button.isHidden = model?.page?.waiting != true
      setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
      guard let page = model?.page, !area.isEmpty, let c = UIGraphicsGetCurrentContext() else {
        return
      }
      ContestResultsInk(c: c).draw(page, in: area)
    }
  }
#endif
