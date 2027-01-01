import Foundation

final class GlassWorkshop {
  struct Page: Equatable {
    let message: String
    let labels: [String]
    let ash, cursor, heat: Int
    let ready: Bool
  }

  private(set) var page: Page?
  private var target: Int?
  private var release = false
  private var budget = 0

  func reset() {
    page = nil
    target = nil
    release = false
  }

  func sample() {
    var state = GlassState()
    var rows = [GlassRow](repeating: GlassRow(), count: 8)
    guard glassRead(&state, &rows) else { return reset() }
    if !state.ready { reset() }
    func text<T>(_ field: T) -> String {
      withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    let labels =
      state.cursor < 0
      ? []
      : rows.map {
        text($0.name) + ($0.cost == 0 ? "" : "    \($0.cost)")
      }
    page = Page(
      message: text(state.message), labels: labels, ash: Int(state.ash),
      cursor: Int(state.cursor), heat: Int(state.heat), ready: state.ready)
  }

  func select(_ index: Int) {
    guard let page, page.ready, page.labels.indices.contains(index) else { return }
    target = index
    budget = 24
  }

  // The cartridge scrolls five rows. Steer by absolute position and
  // release between presses, including before accepting a scrolled row.
  func input(_ pad: Pad) -> Pad {
    guard let page, page.ready, let target, budget > 0,
      pad.keys == 0, pad.taps == 0, pad.digital == 0
    else {
      target = nil
      release = false
      return pad
    }
    budget -= 1
    if release {
      release = false
      return pad
    }
    var result = pad
    if target == page.labels.count - 1 || target == page.cursor {
      result.taps = target == page.labels.count - 1 ? 2 : 1
      self.target = nil
    } else {
      result.taps = target > page.cursor ? 128 : 64
      release = true
    }
    return result
  }
}
