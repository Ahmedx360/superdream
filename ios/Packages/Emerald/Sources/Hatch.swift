import Foundation

private func hatchText<T>(_ v: T) -> String {
  withUnsafeBytes(of: v) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class Hatch {
  struct Page: Equatable {
    let phase, tick, drift, spring, choice, slot, count: Int
    let frame: UInt32
    let caption, note: String
    var ready: Bool
    var summary: Bool { phase == 0 }
    var actions: [String] {
      if summary { return ["Previous", "Back", "Next"] }
      return choice < 0 ? [] : ["Yes", "No"]
    }
  }
  private(set) var page: Page?
  private(set) var picture: Data?
  private var pose: UInt32?
  private var goal: Int?
  private var release = false
  private var remaining = 0

  func sample() {
    if let current = page, current.summary, hatchSummaryChanging(Int32(current.slot)) {
      page?.ready = false
      goal = nil
      release = false
      return
    }
    var s = HatchState()
    guard hatchRead(&s) else {
      reset()
      return
    }
    if page?.phase != Int(s.phase) {
      goal = nil
      release = false
    }
    if s.phase < 7 {
      picture = nil
      pose = nil
    } else if picture == nil || pose != s.pose {
      var pixels = [UInt32](repeating: 0, count: 4096)
      if hatchPortrait(&pixels) {
        picture = pixels.withUnsafeBytes { Data($0) }
        pose = s.pose
      }
    }
    page = Page(
      phase: Int(s.phase), tick: Int(s.tick), drift: Int(s.drift), spring: Int(s.spring),
      choice: Int(s.choice), slot: Int(s.slot), count: Int(s.count), frame: s.frame,
      caption: hatchText(s.caption), note: hatchText(s.note), ready: s.ready)
  }

  func reset() {
    page = nil
    pose = nil
    picture = nil
    goal = nil
    release = false
  }

  func select(_ index: Int) {
    guard let page, page.ready, page.actions.indices.contains(index) else { return }
    if page.summary
      && ((index == 0 && page.slot == 0) || (index == 2 && page.slot == page.count - 1))
    {
      return
    }
    goal = index
    remaining = 24
  }

  func input(_ pad: Pad) -> Pad {
    guard let page, let goal else { return pad }
    guard page.ready, remaining > 0, pad.keys == 0, pad.digital == 0, pad.taps == 0 else {
      self.goal = nil
      return pad
    }
    remaining -= 1
    if release {
      release = false
      return pad
    }
    var out = pad
    if page.summary {
      out.taps = [64, 2, 128][goal]
    } else if page.choice != goal {
      out.taps = goal > page.choice ? 128 : 64
      release = true
      return out
    } else {
      out.taps = 1
    }
    self.goal = nil
    return out
  }
}
