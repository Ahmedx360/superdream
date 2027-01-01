import CoreGraphics
import CoreText
import Foundation

#if canImport(UIKit)
  import UIKit
#endif

private func bootText<T>(_ bytes: T) -> String {
  withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

extension BootTime {
  fileprivate var fields: [String] {
    [String(day)] + [hour, minute, second].map { String(format: "%02d", $0) }
  }
}

struct BootPage {
  let state: BootServiceState
  var message: String { bootText(state.message) }
  var text: String { String(message.prefix(Int(state.revealed))) }
  var cursor: Int { Int(state.cursor) }
  var editing: Bool { state.mode == BootEdit }
  var comparing: Bool { state.mode == BootCompare }
  var erasing: Bool { state.mode == BootErase && cursor >= 0 }

  struct Button {
    let label: String
    let key: Int32
    var selected = false
    var hold = false
  }

  var buttons: [Button] {
    if erasing {
      let labels = bootText(state.answers).split(separator: " ")
      guard labels.count == 2 else { return [] }
      // A tap on YES only moves the cursor. A separate hold, started
      // with YES already selected, is required to send A.
      return [
        Button(
          label: String(labels[0]), key: cursor == 0 ? 1 : 64,
          selected: cursor == 0, hold: cursor == 0),
        Button(label: String(labels[1]), key: cursor == 1 ? 1 : 128, selected: cursor == 1),
        Button(label: "B", key: 2),
      ]
    }
    if comparing { return [Button(label: "B", key: 2), Button(label: "A", key: 1)] }
    if editing {
      return [
        Button(label: "B", key: 2), Button(label: "◀", key: 32),
        Button(label: "▼", key: 128), Button(label: "▲", key: 64),
        Button(label: "▶", key: 16),
        Button(
          label: "A", key: 1, selected: cursor == 5,
          hold: cursor == 5),
      ]
    }
    return state.ready ? [Button(label: "A", key: 1)] : []
  }
}

// Each hit is a single key edge. No path finding, repeats, delayed
// acceptance or step calls. The next sample must come from the session.
final class BootService {
  private(set) var page: BootPage?
  private(set) var revision = 0
  var visible: Bool { page != nil }
  private var pending: Int32 = 0
  private var remaining = 0
  private var direction: Int32 = 0

  func reset() {
    direction = 0
    if visible { invalidate() }
    page = nil
  }

  private func invalidate() {
    revision &+= 1
    pending = 0
  }

  func sample() {
    var s = BootServiceState()
    guard bootServiceRead(&s) else {
      reset()
      return
    }
    let old = page?.state
    if s.mode != BootEdit || !s.ready || s.cursor != old?.cursor { direction = 0 }
    if old?.source != s.source || old?.mode != s.mode || old?.cursor != s.cursor
      || old?.ready != s.ready || old?.held != s.held || old?.now.day != s.now.day
      || old?.now.hour != s.now.hour || old?.now.minute != s.now.minute
      || old?.now.second != s.now.second
    {
      invalidate()
    }
    page = BootPage(state: s)
  }

  // Only the numeric fields use the cartridge's own repeated-key timer.
  // Keep the actual key down while a finger is held on an arrow.
  func beginAdjustment(_ index: Int) -> Bool {
    guard let page, page.editing, page.cursor < 5, page.state.ready,
      page.state.held == 0, pending == 0, page.buttons.indices.contains(index)
    else { return false }
    let key = page.buttons[index].key
    guard key == 64 || key == 128 else { return false }
    direction = key
    return true
  }

  func endAdjustment() { direction = 0 }

  @discardableResult
  func touch(_ index: Int, revision start: Int, duration: Double) -> Bool {
    guard start == revision, direction == 0, pending == 0, let page, page.state.ready,
      page.state.held == 0, page.state.opacity == 1, page.buttons.indices.contains(index)
    else { return false }
    let button = page.buttons[index]
    guard !button.hold || duration >= 0.8 else { return false }
    // An instant printer can span a VBlank without polling the pad.
    // Keep that edge down only until gMain sees it, at most two frames.
    // Never extend a destructive confirmation.
    remaining = button.hold || page.erasing ? 1 : 2
    pending = button.key
    return true
  }

  func input(_ pad: Pad) -> Pad {
    if pad.keys | pad.digital | pad.taps != 0 {
      direction = 0
      invalidate()
      return pad
    }
    if direction != 0 { return Pad(keys: direction) }
    var next = pad
    guard pending != 0 else { return pad }
    next.taps = pending
    remaining -= 1
    if remaining == 0 { pending = 0 }
    return next
  }
}

// One layout for drawing and hit testing. Keep the message lines anchored
// even as the ROM printer reveals a prefix or waits between paragraphs.
struct BootSheet {
  let page: BootPage
  let card, speech, emblem: CGRect
  let hits: [CGRect]

  init(_ page: BootPage, in space: CGRect) {
    self.page = page
    let w = min(548, space.width - 16)
    let h = min(590, space.height - 12)
    let x = space.midX - w / 2
    let buttons = page.buttons
    let row = buttons.isEmpty ? 0 : min(64, max(44, h * 0.15))
    let gap: CGFloat = row > 0 ? 8 : 0
    let details = page.comparing ? min(154, h * 0.39) : page.editing ? min(92, h * 0.26) : 0
    let lines = CGFloat(page.message.components(separatedBy: "\n").count)
    let body = min(h - row - gap, details + 34 + lines * 32)
    let size = max(0, min(154, h - body - row - gap - 8))
    let top = space.midY - (body + row + gap + size) / 2
    emblem = CGRect(x: space.midX - size / 2, y: top, width: size, height: size)
    card = CGRect(x: x, y: top + size, width: w, height: body)
    speech = CGRect(x: x + 12, y: card.minY + 6, width: w - 24, height: body - details - 12)
    let count = CGFloat(max(1, buttons.count))
    let bw = min(164, (w + 6) / count - 6)
    let left = space.midX - ((bw + 6) * count - 6) / 2
    let y = card.maxY + gap
    hits = buttons.indices.map {
      CGRect(x: left + CGFloat($0) * (bw + 6), y: y, width: bw, height: row)
    }
  }

  func hit(_ point: CGPoint) -> Int? { hits.firstIndex { $0.contains(point) } }

  func draw(_ c: CGContext, bounds: CGRect, motion: CGFloat = 0, hold: CGFloat = 0) {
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
    plate(bounds, dark, 0)
    c.saveGState()
    c.setAlpha(CGFloat(s.opacity))
    let accent = page.erasing || s.mode == BootClearing ? red : sea
    // Radial brush cuts and a tilted, ribbed save cartridge. Its dial
    // follows the displayed time, or spins while the ROM is writing.
    c.saveGState()
    c.translateBy(x: emblem.midX, y: emblem.midY)
    let reach = bounds.width + bounds.height
    for i in 0..<30 {
      c.rotate(by: .pi / 15)
      c.move(to: CGPoint(x: 36 + i % 5 * 13, y: 0))
      c.addLine(to: CGPoint(x: reach, y: -reach * 0.09))
      c.addLine(to: CGPoint(x: reach, y: reach * 0.02))
      c.setFillColor(color(0x19263a))
      c.fillPath()
    }
    if emblem.width >= 36 {
      c.scaleBy(x: emblem.width / 128, y: emblem.width / 128)
      c.rotate(by: -0.11)
      plate(CGRect(x: -54, y: -48, width: 110, height: 102), 0x090f1c)
      plate(CGRect(x: -52, y: -51, width: 104, height: 98), accent)
      plate(CGRect(x: -43, y: -30, width: 86, height: 70), dark, 5)
      for i in 0..<9 { plate(CGRect(x: -41 + i * 9, y: -43, width: 7, height: 6), dark, 2) }
      c.translateBy(x: 0, y: 5)
      if page.comparing || page.editing || s.busy {
        c.rotate(by: 0.11)
        plate(CGRect(x: -30, y: -30, width: 60, height: 60), cream, 30)
        func hand(_ turns: CGFloat, _ length: CGFloat, _ ink: Int) {
          c.saveGState()
          c.rotate(by: turns * 2 * .pi)
          plate(CGRect(x: -2, y: -length, width: 4, height: length + 4), ink, 2)
          c.restoreGState()
        }
        hand(CGFloat(s.now.hour) / 12 + CGFloat(s.now.minute) / 720, 15, dark)
        hand(s.busy ? motion : CGFloat(s.now.minute) / 60, 24, red)
      } else {
        label(
          s.ready && s.mode == BootBackup ? "A" : "!",
          CGRect(x: -35, y: -35, width: 70, height: 62), gold, 54)
      }
    }
    c.restoreGState()
    plate(card.offsetBy(dx: 0, dy: 5), 0x070c18)
    plate(card, cream)
    let lines = page.message.components(separatedBy: "\n")
    let shown = page.text.components(separatedBy: "\n")
    let height = speech.height / CGFloat(lines.count)
    for i in shown.indices {
      label(
        shown[i],
        CGRect(
          x: speech.minX, y: speech.minY + CGFloat(i) * height,
          width: speech.width, height: height), dark, 25, full: lines[i])
    }
    if page.comparing || page.editing {
      let n = page.comparing ? 2 : 1
      let h = (card.maxY - speech.maxY - 12) / CGFloat(n)
      for i in 0..<n {
        var r = CGRect(
          x: card.minX + 9, y: speech.maxY + CGFloat(i) * h + 3,
          width: card.width - 18, height: h - 4)
        plate(r, dark, 6)
        if page.comparing {
          label(
            i == 0 ? bootText(s.present) : bootText(s.prior),
            r.divided(atDistance: r.height * 0.43, from: .minYEdge).slice, sea, 18)
          r = r.divided(atDistance: r.height * 0.43, from: .minYEdge).remainder
        }
        var values = (i == 0 ? s.now : s.previous).fields
        values[0] += " " + bootText(s.day)
        if page.editing { values.append(bootText(s.confirm)) }
        let unit = r.width / (page.editing ? 7.5 : 5.25)
        var x = r.minX
        for (j, value) in values.enumerated() {
          let selected = page.editing && page.cursor == j + 1
          let width = unit * (j == 0 || j == 4 ? 2.25 : 1)
          let box = CGRect(x: x, y: r.minY, width: width, height: r.height).insetBy(dx: 2, dy: 2)
          if selected { plate(box, gold, 5) }
          label(value, box.insetBy(dx: 3, dy: 0), selected ? dark : cream, 25)
          if j == 1 || j == 2 {
            label(":", CGRect(x: x + width - 2, y: r.minY, width: 4, height: r.height), sea, 18)
          }
          x += width
        }
      }
    }
    for (i, button) in page.buttons.enumerated() {
      let r = hits[i]
      plate(r, button.selected ? (button.hold ? red : gold) : 0x30435b)
      let text = button.hold ? "HOLD · " + button.label : button.label
      label(text, r.insetBy(dx: 6, dy: 3), button.selected ? dark : cream, 23)
      if button.hold && hold > 0 {
        plate(CGRect(x: r.minX, y: r.maxY - 6, width: r.width * min(1, hold), height: 6), gold, 3)
      }
    }
    c.restoreGState()
  }
}

#if canImport(UIKit)
  final class BootServiceHUD: UIView {
    private weak var model: BootService?
    private var space = CGRect.zero
    private var adjusting = false
    private var lastRevision = -1
    private var lastCount: Int32 = -1
    private var lastOpacity: Float = -1
    private var press: (touch: UITouch, index: Int, start: Double, revision: Int)?
    private var sheet: BootSheet? { model?.page.map { BootSheet($0, in: space) } }

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      isOpaque = true
      contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen
      space = available.intersection(frame).offsetBy(dx: -frame.minX, dy: -frame.minY)
      cancelPress()
      setNeedsDisplay()
    }

    func update(_ model: BootService?) {
      if self.model !== model {
        cancelPress()
        lastRevision = -1
      }
      self.model = model
      isHidden = model == nil
      if !adjusting && press?.revision != model?.revision { press = nil }
      guard let model, let page = model.page else { return }
      let s = page.state
      guard
        lastRevision != model.revision || lastCount != s.revealed || lastOpacity != s.opacity
          || press != nil || (s.busy && !UIAccessibility.isReduceMotionEnabled)
      else { return }
      lastRevision = model.revision
      lastCount = s.revealed
      lastOpacity = s.opacity
      setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
      guard let sheet, let context = UIGraphicsGetCurrentContext() else { return }
      let now = CACurrentMediaTime()
      let progress =
        press.flatMap { p -> Double? in
          let buttons = sheet.page.buttons
          guard buttons.indices.contains(p.index), buttons[p.index].hold else { return nil }
          return (now - p.start) / 0.8
        } ?? 0
      sheet.draw(
        context, bounds: bounds,
        motion: UIAccessibility.isReduceMotionEnabled ? 0 : now.truncatingRemainder(dividingBy: 1),
        hold: progress)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
      guard let touch = touches.first, let model, let index = sheet?.hit(touch.location(in: self))
      else { return }
      press = (touch, index, touch.timestamp, model.revision)
      adjusting = model.beginAdjustment(index)
    }

    private func cancelPress() {
      model?.endAdjustment()
      if press != nil { setNeedsDisplay() }
      adjusting = false
      press = nil
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
      if let press, sheet?.hit(press.touch.location(in: self)) != press.index { cancelPress() }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { cancelPress() }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
      defer { cancelPress() }
      guard let press, touches.contains(press.touch),
        sheet?.hit(press.touch.location(in: self)) == press.index
      else { return }
      // A very short arrow tap may begin and end between two ticks.
      // If the ROM already saw it, its revision changed and touch rejects it.
      model?.endAdjustment()
      model?.touch(
        press.index, revision: press.revision, duration: press.touch.timestamp - press.start)
    }
  }
#endif
