import CoreGraphics
import CoreText
import Foundation

final class HallReplay {
  struct Page {
    let state: HallReplayState
    let portrait: HallPage
    var title: String { portrait.title + String(state.number) }
    var error: String {
      withUnsafeBytes(of: state.error) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
  }

  enum Action: Equatable {
    case member(Int)
    case advance, back
  }

  private(set) var page: Page?
  private var pending: Action?
  private var records = [HallRecord](repeating: .init(), count: 6)
  private var accepting = false
  private var focused: UInt32 = 0

  func reset() {
    page = nil
    accepting = false
    pending = nil
  }

  func sample() {
    var state = HallReplayState()
    guard hallReplayRead(&state, &records) else {
      reset()
      return
    }
    // The task pointer changes before Emerald finishes printing the
    // first portrait. A one-frame tap on that edge can miss the key scan.
    let waiting = state.ready
    if page?.state.frame == state.frame {
      state.ready = waiting && page?.state.ready == true
    } else {
      state.ready = waiting && accepting
      accepting = waiting
    }
    let team = records.prefix(Int(state.count)).map(HallCard.init)
    if page?.state.page != state.page || page?.portrait.team != team {
      focused = state.frame
      pending = nil
    }
    if state.closing { pending = nil }
    if page?.state.cursor != state.cursor { focused = state.frame }

    // Reuse the gallery's single-member pose, lettering and cry animation.
    // The PC owns selection and timing independently of the induction.
    var signal = HallSignal()
    signal.frame = state.frame
    signal.phase = Int32(team.isEmpty ? HallGather : HallMember)
    signal.count = state.count
    signal.index = state.cursor
    let portrait = HallPage(
      signal: signal, labels: state.labels, team: team,
      age: Int(state.frame), phaseAge: Int(state.frame &- focused))
    page = Page(state: state, portrait: portrait)
  }

  func tap(_ action: Action, shown: Page) {
    guard let page, page.state.ready, shown.state.ready, shown.state.page == page.state.page,
      shown.state.cursor == page.state.cursor, shown.portrait.team == page.portrait.team
    else { return }
    if case .member(let i) = action, !page.portrait.team.indices.contains(i) { return }
    if page.state.damaged && action != .advance { return }
    pending = action
  }

  func input(_ pad: Pad) -> Pad {
    guard let page, let action = pending else { return pad }
    guard pad.keys == 0, pad.taps == 0, pad.digital == 0 else {
      pending = nil
      return pad
    }
    // A tap on a distant member follows the cartridge cursor one step at
    // a time. The intervening focus task releases the key between presses.
    guard page.state.ready else { return pad }
    pending = nil
    switch action {
    case .advance: return Pad(taps: 1)
    case .back: return Pad(taps: 2)
    case .member(let target):
      let delta = target - Int(page.state.cursor)
      if delta == 0 { return pad }
      if abs(delta) > 1 { pending = action }
      return Pad(taps: delta > 0 ? 128 : 64)
    }
  }
}

struct HallReplayLayout {
  let hall: HallLayout
  let back, advance, title, details, rail: CGRect

  init(bounds: CGRect, area: CGRect) {
    let width = min(620, area.width * 0.97)
    let head = min(52, max(36, area.height * 0.13))
    let left = area.midX - width / 2
    back = CGRect(x: left, y: area.minY, width: head, height: head)
    advance = CGRect(x: left + width - head, y: area.minY, width: head, height: head)
    title = CGRect(x: back.maxX, y: area.minY, width: width - 2 * head, height: head)
    let footer = min(82, max(44, area.height * 0.19))
    details = CGRect(x: left, y: area.maxY - footer, width: width, height: footer)
    let side = min(154, width * 0.31)
    rail = CGRect(
      x: left + width - side, y: back.maxY, width: side, height: details.minY - back.maxY)
    hall = HallLayout(
      bounds: bounds,
      area: CGRect(
        x: left, y: area.minY,
        width: width - side, height: area.height))
  }

  func slot(_ i: Int, count: Int) -> CGRect {
    let height = min(52, rail.height / CGFloat(count))
    let y = rail.midY + (CGFloat(i) - CGFloat(count) / 2) * height
    return CGRect(x: rail.minX, y: y, width: rail.width, height: height)
  }

  func action(at point: CGPoint, page: HallReplay.Page) -> HallReplay.Action? {
    guard page.state.ready else { return nil }
    if advance.contains(point) { return .advance }
    if page.state.damaged { return nil }
    if back.contains(point) { return .back }
    for i in page.portrait.team.indices
    where slot(i, count: page.portrait.team.count).contains(point) {
      return .member(i)
    }
    return nil
  }
}

extension HallReplayLayout {
  // The same plates and hit rectangles are used by the HUD and host renderer.
  func draw(_ c: CGContext, page: HallReplay.Page, reduced: Bool) {
    let s = page.state
    let p = page.portrait
    let ink = CGColor(red: 0.024, green: 0.047, blue: 0.126, alpha: 0.95)
    let cream = CGColor(red: 1, green: 0.96, blue: 0.83, alpha: 1)
    let gold = CGColor(red: 1, green: 0.81, blue: 0.44, alpha: 1)
    func plate(_ box: CGRect, active: Bool = false) {
      let d = min(9, box.height * 0.22)
      c.move(to: CGPoint(x: box.minX + d, y: box.minY))
      c.addLine(to: CGPoint(x: box.maxX, y: box.minY))
      c.addLine(to: CGPoint(x: box.maxX - d, y: box.maxY))
      c.addLine(to: CGPoint(x: box.minX, y: box.maxY))
      c.closePath()
      c.setFillColor(active ? gold : ink)
      c.setStrokeColor(gold.copy(alpha: active ? 1 : 0.58)!)
      c.setLineWidth(1)
      c.drawPath(using: .fillStroke)
    }
    func text(_ value: String, _ box: CGRect, _ color: CGColor, heavy: Bool = false) {
      let family = heavy ? "AvenirNextCondensed-HeavyItalic" : "AvenirNext-DemiBold"
      let font = CTFontCreateWithName(family as CFString, box.height * 0.69, nil)
      let string = NSAttributedString(
        string: value,
        attributes: [
          NSAttributedString.Key(kCTFontAttributeName as String): font,
          NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ])
      let line = CTLineCreateWithAttributedString(string)
      let size = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
      let scale = min(1, (box.width - 10) / max(1, size.width))
      c.saveGState()
      c.translateBy(x: box.midX, y: box.midY)
      c.scaleBy(x: scale, y: -scale)
      c.textMatrix = .identity
      c.textPosition = CGPoint(x: -size.midX, y: -size.midY)
      CTLineDraw(line, c)
      c.restoreGState()
    }
    if s.damaged {
      plate(details)
      text(page.error, details.insetBy(dx: 10, dy: 6), cream)
    } else if !p.team.isEmpty {
      plate(title.insetBy(dx: 0, dy: 3))
      text(page.title, title.insetBy(dx: 8, dy: 3), gold, heavy: true)
      for (i, card) in p.team.enumerated() {
        let selected = i == Int(s.cursor)
        let row = slot(i, count: p.team.count)
        let slide = reduced ? 0 : 1 - pow(max(0, 1 - CGFloat(p.phaseAge) / 9), 3)
        let box = row.insetBy(dx: 0, dy: min(3, row.height * 0.08))
          .offsetBy(dx: selected ? -8 * slide : 0, dy: 0)
        plate(box, active: selected)
        text(
          card.nick, box.insetBy(dx: min(7, box.width * 0.08), dy: box.height * 0.1),
          selected ? ink : cream, heavy: true)
      }
      plate(details)
      let split = details.divided(atDistance: details.height * 0.53, from: .minYEdge)
      text(p.heading, split.slice, cream, heavy: true)
      text(p.detail, split.remainder.insetBy(dx: 9, dy: 2), gold)
    }
    if !s.closing && (s.damaged || !p.team.isEmpty) {
      c.saveGState()
      c.setAlpha(s.ready ? 1 : 0.55)
      if !s.damaged {
        plate(back.insetBy(dx: 2, dy: 3))
        text("B", back.insetBy(dx: 3, dy: 5), cream, heavy: true)
      }
      plate(advance.insetBy(dx: 2, dy: 3), active: true)
      text(s.page > 0 ? "A ›" : "A", advance.insetBy(dx: 2, dy: 5), ink, heavy: true)
      c.restoreGState()
    }
    if s.insetX > 0 || s.insetY > 0 {
      let b = hall.bounds
      let aperture = b.insetBy(
        dx: b.width * CGFloat(s.insetX) / 240, dy: b.height * CGFloat(s.insetY) / 160)
      c.setFillColor(CGColor(gray: 0, alpha: 1))
      c.addRect(b)
      c.addRect(aperture)
      c.fillPath(using: .evenOdd)
      if aperture.height == 0 && aperture.width > 0 {
        c.setFillColor(gold)
        c.fill(CGRect(x: aperture.minX, y: b.midY, width: aperture.width, height: 1))
      }
    }
  }
}
