import CoreGraphics
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#endif

private func giftString<T>(_ bytes: T) -> String {
  withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

struct GiftPage {
  let state: MysteryGiftState
  var title: String { giftString(state.title) }
  var message: String {
    let full = giftString(state.message)
    return state.revealed < 0 ? full : String(full.prefix(Int(state.revealed)))
  }
  private func row<T>(_ bytes: T, _ i: Int, _ width: Int) -> String {
    withUnsafeBytes(of: bytes) {
      String(decoding: $0[(i * width)..<((i + 1) * width)].prefix { $0 != 0 }, as: UTF8.self)
    }
  }
  func line(_ i: Int) -> String { row(state.lines, i, 192) }
  func stamp(_ i: Int) -> String { row(state.stamps, i, 24) }

  struct Button {
    let label: String
    let key: Int32
    var target: Int?
    var hold = false
  }
  var buttons: [Button] {
    guard state.ready else { return [] }
    let back = Button(label: "B", key: 2)
    let accept = Button(label: "A", key: 1)
    if state.count > 0 {
      let rows = (0..<Int(state.count)).map { i in
        Button(
          label: row(state.choices, i, 64), key: 1, target: i,
          hold: state.mode == GiftDiscard && i == 0)
      }
      return rows + [back]
    }
    if state.mode == GiftViewer && state.news {
      var result = [back]
      if state.scroll > 0 { result.append(Button(label: "▲", key: 64)) }
      if state.scroll < Float(state.limit) { result.append(Button(label: "▼", key: 128)) }
      return result + [accept]
    }
    return [back, accept]
  }
}

final class MysteryGift {
  private(set) var page: GiftPage?
  private(set) var revision = 0
  private var followingAttempt = false
  // Retain routing through the link display reset. There is no page to draw
  // and no synthesized input until the actual error windows are present.
  var visible: Bool { page != nil || followingAttempt }
  private var pending: GiftPage.Button?
  private var pulse: Int32 = 0
  private var retries = 0
  private var origin: Int32 = -1

  private func cancel() {
    pending = nil
    pulse = 0
    retries = 0
    revision &+= 1
  }

  func reset() {
    cancel()
    followingAttempt = false
    page = nil
  }

  func sample() {
    var next = MysteryGiftState()
    guard mysteryGiftRead(&next, &followingAttempt) else {
      if page != nil { cancel() }
      page = nil
      return
    }
    let old = page?.state
    if old?.mode != next.mode || old?.news != next.news || old?.ready != next.ready
      || old?.count != next.count || old?.scroll != next.scroll
      || (next.mode == GiftDiscard && page?.message != giftString(next.message))
    {
      cancel()
    } else if old?.cursor != next.cursor {
      revision &+= 1
    }
    page = GiftPage(state: next)
  }

  @discardableResult
  func touch(_ index: Int, revision start: Int, duration: Double) -> Bool {
    guard start == revision, pending == nil, let page,
      page.buttons.indices.contains(index)
    else { return false }
    let button = page.buttons[index]
    if button.hold && duration < 0.8 { return false }
    pending = button
    return true
  }

  func input(_ pad: Pad) -> Pad {
    guard pad.keys | pad.taps | pad.digital == 0 else {
      cancel()
      return pad
    }
    guard let button = pending, let state = page?.state, state.ready else { return pad }
    var result = pad
    // During window creation one host frame may pass without a key poll.
    // Keep the same edge until gMain observes it, then release before moving
    // again. Never advance to A on the basis of elapsed time.
    if pulse != 0 {
      if state.held & pulse != 0 {
        if pulse == button.key || state.cursor == origin { cancel() }
        pulse = 0
        retries = 0
        return pad
      }
      guard retries < 3 else {
        cancel()
        return pad
      }
      retries += 1
    } else {
      origin = state.cursor
      if let target = button.target, Int(state.cursor) != target {
        pulse = Int(state.cursor) < target ? 128 : 64
      } else {
        pulse = button.key
      }
      if state.held & pulse != 0 {
        cancel()
        return pad
      }
    }
    result.taps = pulse
    return result
  }
}

struct GiftSheet {
  let page: GiftPage
  let paper: CGRect
  let hits: [CGRect]
  let content: CGRect

  init(_ page: GiftPage, in area: CGRect) {
    self.page = page
    let w = min(520, area.width - 16)
    let h = min(568, area.height - 16)
    let frame = CGRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h)
    paper = frame
    let inner = frame.insetBy(dx: 12, dy: 10)
    let n = page.buttons.count
    let list = page.state.count > 0
    // Reserve the same rail during news scroll, fades and printer updates.
    let rail = page.state.mode == GiftViewer || page.state.mode == GiftRefusal
    let rows = list ? n : (rail ? 1 : min(n, 1))
    let height = min(54, inner.height * (list ? 0.65 / CGFloat(max(1, rows)) : 0.18))
    let width = inner.width / CGFloat(list ? 1 : max(n, 1))
    let y = inner.maxY - CGFloat(rows) * height
    hits = (0..<n).map { i in
      CGRect(
        x: inner.minX + (list ? 0 : width * CGFloat(i)),
        y: y + (list ? height * CGFloat(i) : 0), width: width, height: height
      )
      .insetBy(dx: 3, dy: 2)
    }
    content = CGRect(x: inner.minX, y: inner.minY, width: inner.width, height: y - inner.minY)
  }

  func hit(_ p: CGPoint) -> Int? { hits.firstIndex { $0.contains(p) } }

  func draw(_ c: CGContext, bounds: CGRect, motion: CGFloat, hold: CGFloat = 0) {
    let dark = 0x11192a
    let cream = 0xfff8e6
    let gold = 0xffcf49
    let sea = 0x73edd0
    let red = 0xff8062
    func color(_ rgb: Int) -> CGColor {
      CGColor(
        red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
    func plate(_ rect: CGRect, _ rgb: Int, _ radius: CGFloat = 10) {
      c.setFillColor(color(rgb))
      c.addPath(
        CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
      c.fillPath()
    }
    func label(_ text: String, _ rect: CGRect, _ rgb: Int, _ size: CGFloat, full: String? = nil) {
      let font = CTFontCreateWithName(
        "AvenirNextCondensed-Bold" as CFString, min(size, rect.height * 0.84), nil)
      func line(_ value: String) -> CTLine {
        CTLineCreateWithAttributedString(
          NSAttributedString(
            string: value,
            attributes: [
              .init(kCTFontAttributeName as String): font,
              .init(kCTForegroundColorAttributeName as String): color(rgb),
            ]))
      }
      let run = line(text)
      let width = CGFloat(CTLineGetTypographicBounds(full.map(line) ?? run, nil, nil, nil))
      guard width > 0 else { return }
      let scale = min(1, rect.width / width)
      c.saveGState()
      c.translateBy(x: rect.midX - width * scale / 2, y: rect.midY + CTFontGetCapHeight(font) / 2)
      c.scaleBy(x: scale, y: -1)
      c.textMatrix = .identity
      c.textPosition = .zero
      CTLineDraw(run, c)
      c.restoreGState()
    }
    let s = page.state
    let inks = [sea, gold, red, 0x91cafa, 0xf7a7d5, 0xbdaafa, 0xb1df79, 0xf7ab61]
    let accent = s.mode == GiftError || s.mode == GiftRefusal ? red : inks[Int(s.theme)]
    let wave = sin(motion * 2 * .pi)
    plate(bounds, dark, 0)
    c.saveGState()
    defer { c.restoreGState() }
    c.setAlpha(CGFloat(s.opacity))
    c.setLineCap(.round)
    c.setLineJoin(.round)
    for i in 0..<36 {
      let angle = CGFloat(i) * .pi / 18
      c.saveGState()
      c.translateBy(x: paper.midX, y: paper.midY)
      c.rotate(by: angle)
      c.setStrokeColor(color(0x223346))
      c.setLineWidth(i % 3 == 0 ? 10 : 3)
      c.move(to: .zero)
      c.addLine(to: CGPoint(x: bounds.width + bounds.height, y: 0))
      c.strokePath()
      c.restoreGState()
    }
    plate(paper.offsetBy(dx: 3, dy: 5), 0x090f1d, 18)
    plate(paper, cream, 18)
    let body = content.insetBy(dx: 4, dy: 0)
    let banner = CGRect(
      x: body.minX, y: body.minY, width: body.width,
      height: min(44, body.height * 0.32))
    plate(banner, dark)
    let title = s.mode == GiftViewer ? page.line(0) : page.title
    label(title, banner.insetBy(dx: 7, dy: 0), accent, 25)
    let lower = CGRect(
      x: body.minX, y: banner.maxY + 4, width: body.width,
      height: body.maxY - banner.maxY - 8)

    if s.mode == GiftViewer {
      let row = lower.height / 8
      func strip(_ i: CGFloat) -> CGRect {
        CGRect(x: lower.minX, y: lower.minY + row * i, width: lower.width, height: row)
      }
      c.saveGState()
      c.clip(to: lower)
      if s.news {
        for i in 0..<10 {
          let r = strip(CGFloat(i) - CGFloat(s.scroll))
          if i.isMultiple(of: 2) { plate(r, 0xefe8d8, 4) }
          label(page.line(i + 1), r.insetBy(dx: 5, dy: 0), dark, 21)
        }
        if s.limit > 0 {
          let h = lower.height * 8 / CGFloat(8 + s.limit)
          plate(
            CGRect(
              x: lower.maxX - 4, y: lower.minY + h * CGFloat(s.scroll) / 8,
              width: 4, height: h), dark, 2)
        }
      } else {
        let seal = giftString(s.seal)
        let details = [page.line(1), page.line(8), seal].filter { !$0.isEmpty }
        plate(strip(0), accent, 5)
        label(details.joined(separator: "   •   "), strip(0).insetBy(dx: 5, dy: 0), dark, 19)
        for i in 0..<4 { label(page.line(i + 2), strip(CGFloat(i + 1)), dark, 22) }
        c.setStrokeColor(color(dark))
        c.setLineDash(phase: 0, lengths: [4, 5])
        c.move(to: CGPoint(x: lower.minX, y: strip(5).minY))
        c.addLine(to: CGPoint(x: lower.maxX, y: strip(5).minY))
        c.strokePath()
        label(page.line(6), strip(5.25), dark, 21)
        label(page.line(7), strip(6.5), dark, 21)
        for i in 0..<Int(s.slots) {
          let w = lower.width / CGFloat(s.slots)
          let cell = CGRect(
            x: lower.minX + w * CGFloat(i), y: strip(6.5).minY,
            width: w, height: row
          ).insetBy(dx: 2, dy: 1)
          let name = page.stamp(i)
          plate(cell, name.isEmpty ? 0xe4dcc9 : accent, 6)
          label(name, cell.insetBy(dx: 2, dy: 0), dark, 16)
        }
      }
      c.restoreGState()
    } else {
      let full = giftString(s.message).components(separatedBy: "\n")
      let lines = page.message.components(separatedBy: "\n")
      let textHeight =
        s.mode == GiftAttempt
        ? 30 : (s.message.0 == 0 ? 0 : min(lower.height * 0.8, CGFloat(full.count) * 34))
      let space = lower.height - textHeight
      // A folded envelope and a scalloped wax seal in the opening ink palette.
      if space > 32 {
        c.saveGState()
        let scale = min(1.6, space / 106, lower.width / 166)
        c.translateBy(x: lower.midX, y: lower.minY + space / 2 + wave * 2)
        c.scaleBy(x: scale, y: scale)
        c.rotate(by: -0.1 + wave * 0.03)
        let mail = CGRect(x: -63, y: -36, width: 126, height: 76)
        plate(mail.offsetBy(dx: 2, dy: 4), dark)
        plate(mail, dark)
        plate(mail.insetBy(dx: 4, dy: 4), accent, 7)
        c.setStrokeColor(color(dark))
        c.setLineWidth(4)
        for y in [-30, 34] {
          c.move(to: CGPoint(x: -58, y: y))
          c.addLine(to: CGPoint(x: 0, y: 6))
          c.addLine(to: CGPoint(x: 58, y: y))
          c.strokePath()
        }
        for i in 0..<24 {
          let angle = CGFloat(i) * .pi / 12
          let radius: CGFloat = i.isMultiple(of: 2) ? 21 : 17
          let p = CGPoint(x: radius * cos(angle), y: 6 + radius * sin(angle))
          if i == 0 { c.move(to: p) } else { c.addLine(to: p) }
        }
        c.closePath()
        c.setFillColor(color(s.mode == GiftRefusal ? red : gold))
        c.drawPath(using: .fillStroke)
        label(
          (s.mode == GiftRefusal || s.mode == GiftError) ? "!" : "✦",
          CGRect(x: -15, y: -9, width: 30, height: 30), dark, 23)
        c.restoreGState()
      }
      let height = textHeight / CGFloat(full.count)
      for (i, value) in lines.enumerated() where i < full.count {
        let r = CGRect(
          x: lower.minX, y: lower.maxY - textHeight + CGFloat(i) * height,
          width: lower.width, height: height)
        label(value, r, dark, 22, full: full[i])
      }
      if s.mode == GiftAttempt {
        label(
          giftString(s.choices.0),
          CGRect(
            x: lower.minX, y: lower.maxY - 26,
            width: lower.width, height: 26), dark, 18)
      }
    }

    let buttons = page.buttons
    for (i, r) in hits.enumerated() {
      let button = buttons[i]
      let selected = button.target == Int(s.cursor)
      plate(r, dark, 9)
      if selected {
        plate(r.insetBy(dx: 3, dy: 3), button.hold ? red : gold, 7)
        let x = r.minX + 13 + 2 * wave
        c.move(to: CGPoint(x: x, y: r.midY - 5))
        c.addLine(to: CGPoint(x: x + 7, y: r.midY))
        c.addLine(to: CGPoint(x: x, y: r.midY + 5))
        c.setFillColor(color(dark))
        c.fillPath()
      }
      if button.hold && hold > 0 {
        plate(CGRect(x: r.minX, y: r.maxY - 4, width: r.width * min(1, hold), height: 4), red, 2)
      }
      let text = button.hold ? "\(button.label)   (hold)" : button.label
      label(text, r.insetBy(dx: selected ? 24 : 5, dy: 0), selected ? dark : cream, 21)
    }
  }
}

#if canImport(UIKit)
  final class MysteryGiftHUD: UIView {
    private weak var model: MysteryGift?
    private var area = CGRect.zero
    private var press: (touch: UITouch, index: Int, revision: Int, start: Double)?
    private var sheet: GiftSheet? { model?.page.map { GiftSheet($0, in: area) } }

    init() {
      super.init(frame: .zero)
      isOpaque = true
      isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen
      area = available.intersection(frame).offsetBy(dx: -frame.minX, dy: -frame.minY)
      press = nil
      setNeedsDisplay()
    }

    func update(_ model: MysteryGift?) {
      if self.model !== model || press?.revision != model?.revision { press = nil }
      self.model = model
      isHidden = model?.page == nil
      if !isHidden { setNeedsDisplay() }
    }

    override func draw(_ rect: CGRect) {
      guard let sheet, let c = UIGraphicsGetCurrentContext() else { return }
      let now = CACurrentMediaTime()
      sheet.draw(
        c, bounds: bounds,
        motion: UIAccessibility.isReduceMotionEnabled ? 0 : now.truncatingRemainder(dividingBy: 1),
        hold: press.map { (now - $0.start) / 0.8 } ?? 0)
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
      guard let t = touches.first, let model, let i = sheet?.hit(t.location(in: self)) else {
        return
      }
      press = (t, i, model.revision, t.timestamp)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
      if let press, sheet?.hit(press.touch.location(in: self)) != press.index { self.press = nil }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { press = nil }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
      defer { press = nil }
      guard let press, touches.contains(press.touch),
        sheet?.hit(press.touch.location(in: self)) == press.index
      else { return }
      model?.touch(
        press.index, revision: press.revision,
        duration: press.touch.timestamp - press.start)
    }
  }
#endif
