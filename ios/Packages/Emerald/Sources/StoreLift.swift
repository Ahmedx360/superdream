import CoreGraphics
import Foundation

final class StoreLift {
  struct Page: Equatable {
    let prompt: String
    let labels: [String]
    let origin, destination, cursor: Int
    let progress: CGFloat
    let advance: Bool

    var actions: [Int] {
      if advance { return [-1] }
      return cursor >= 0 ? Array(labels.indices) : []
    }
    var position: CGFloat {
      destination < 0 ? CGFloat(origin) : CGFloat(origin) + CGFloat(destination - origin) * progress
    }
    var ledger: String {
      destination < 0 ? labels[origin] : labels[origin] + "  →  " + labels[destination]
    }
  }

  private(set) var page: Page?
  private var target: Int?
  private var release = false
  private var remaining = 0

  func reset() {
    page = nil
    target = nil
    release = false
  }

  func sample() {
    var state = StoreLiftState()
    var rows = [StoreLiftRow](repeating: StoreLiftRow(), count: 6)
    guard storeLiftRead(&state, &rows) else { return reset() }
    func text<T>(_ value: T) -> String {
      withUnsafeBytes(of: value) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    if page?.origin != Int(state.origin) || state.cursor < 0 && !state.advance { reset() }
    page = Page(
      prompt: text(state.message), labels: rows.map { text($0.name) },
      origin: Int(state.origin), destination: Int(state.destination), cursor: Int(state.cursor),
      progress: CGFloat(state.progress), advance: state.advance)
  }

  func select(_ row: Int) {
    guard page?.actions.contains(row) == true else { return }
    target = row
    remaining = 6
  }

  func input(_ pad: Pad) -> Pad {
    guard let page, pad.keys == 0, pad.taps == 0, pad.digital == 0, remaining > 0 else {
      target = nil
      release = false
      return pad
    }
    if release {
      release = false
      return pad
    }
    guard let target else { return pad }
    var out = pad
    remaining -= 1
    if target == page.cursor {
      out.taps = 1
      self.target = nil
    } else if target >= 0 && page.cursor >= 0 {
      out.taps = target > page.cursor ? 128 : 64
      release = true
    }
    return out
  }
}

// Shared by the bezel and the host probe. The five stops follow the menu
// from top to bottom. The car follows the motor, never the choice cursor.
struct LiftLayout {
  let shaft, prompt: CGRect
  let buttons: [CGRect]

  init(area: CGRect, page: StoreLift.Page) {
    let height = max(1, area.height - 35)
    let split = height < 340 && area.width >= 310
    let columns = split ? 2 : 1
    let count = (page.actions.count + columns - 1) / columns
    let line = page.destination >= 0 ? 0 : min(66, height * 0.24)
    let step = min(61, (height - line) / CGFloat(max(1, count)))
    let top = area.minY + 35 + (height - line - step * CGFloat(count)) / 2
    let rail = min(78, area.width * 0.20)
    let width = min(390, (area.width - rail) / CGFloat(columns))
    let x = area.midX - (rail + width * CGFloat(columns)) / 2
    shaft = CGRect(
      x: page.destination < 0 ? x : area.midX - rail / 2,
      y: area.minY + 35, width: rail, height: height)
    prompt = CGRect(x: x + rail, y: top, width: width * CGFloat(columns), height: line)
    buttons = page.actions.indices.map { i in
      CGRect(
        x: x + rail
          + (page.advance ? width * CGFloat(columns - 1) / 2 : width * CGFloat(i % columns)),
        y: top + line + step * CGFloat(i / columns), width: width, height: step)
    }
  }

  static func stopY(in bounds: CGRect, position: CGFloat) -> CGFloat {
    let size = min(bounds.width * 0.58, bounds.height / 6)
    return bounds.minY + size * 0.75 + (bounds.height - size * 1.5) * position / 4
  }

  static func drawCar(in c: CGContext, bounds: CGRect, position: CGFloat) {
    let size = min(bounds.width * 0.58, bounds.height / 6)
    let x = bounds.midX
    let y = stopY(in: bounds, position: 0)
    let stride = stopY(in: bounds, position: 1) - y
    c.saveGState()
    defer { c.restoreGState() }
    c.setFillColor(red: 0.33, green: 0.94, blue: 0.76, alpha: 0.55)
    c.fill(CGRect(x: x - 1, y: y, width: 2, height: 4 * stride))
    for stop in 0..<5 {
      c.fillEllipse(in: CGRect(x: x - 4, y: y + CGFloat(stop) * stride - 4, width: 8, height: 8))
    }
    c.translateBy(x: x, y: y + stride * position)
    c.scaleBy(x: size, y: size)
    c.setFillColor(red: 1, green: 0.81, blue: 0.32, alpha: 1)
    c.addLines(between: [
      CGPoint(x: -0.52, y: -0.45), CGPoint(x: 0.48, y: -0.52),
      CGPoint(x: 0.51, y: 0.46), CGPoint(x: -0.47, y: 0.51),
    ])
    c.fillPath()
    c.setFillColor(red: 0.028, green: 0.038, blue: 0.10, alpha: 1)
    for left in [-0.36, 0.035] as [CGFloat] {
      c.fill(CGRect(x: left, y: -0.23, width: 0.325, height: 0.60))
    }
  }
}
