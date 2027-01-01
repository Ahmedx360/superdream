import Foundation

final class Dome {
  struct Page {
    var state: DomeState
    let seeds: [DomeSeed]
    var focus: Int { Int(state.cursor) }

    init(_ frame: DomeState) {
      state = frame
      seeds = withUnsafeBytes(of: frame.seeds) { Array($0.bindMemory(to: DomeSeed.self)) }
    }
  }

  private(set) var page: Page?
  private(set) var outgoing: Page?
  private var target: Int?
  private var edge: Int32 = 0
  private var release = false
  private var budget = 0

  private func cancel() {
    target = nil
    edge = 0
    release = false
  }

  func reset() {
    cancel()
    page = nil
    outgoing = nil
  }

  func sample() {
    var s = DomeState()
    guard domeRead(&s) else {
      reset()
      return
    }
    if !s.ready { cancel() }
    if s.loading {
      page?.state.ready = false
      if s.closing { page?.state.closing = true }
      return
    }
    if s.slide == 0 { outgoing = nil } else if page?.state.slide == 0 { outgoing = page }
    if s.card != page?.state.card { cancel() }
    page = Page(s)
  }

  enum Action: Equatable {
    case node(Int)
    case arrow(Int32)
    case advance
    case back
  }

  func tap(_ action: Action) {
    guard let p = page, p.state.ready else { return }
    guard p.state.results == (action == .advance) else { return }
    switch action {
    case .advance:
      edge = 1
    case .node(let row):
      guard !p.state.card, (0..<32).contains(row) else { return }
      target = row
      budget = 64
    case .arrow(let key):
      guard p.state.card, Int32(p.state.arrows) & key != 0 else { return }
      edge = key
    case .back:
      target = nil
      edge = 2
    }
  }

  func input(_ pad: Pad) -> Pad {
    guard pad.keys == 0, pad.taps == 0, pad.digital == 0,
      let p = page, p.state.ready
    else {
      cancel()
      return pad
    }
    if release {
      release = false
      return pad
    }
    var next = pad
    if edge != 0 {
      next.taps = edge
      edge = 0
    } else if let row = target {
      guard !p.state.card, budget > 0 else {
        cancel()
        return pad
      }
      budget -= 1
      if row == p.focus {
        target = nil
        next.taps = 1
      } else {
        next.taps = Int32(domeDirection(UInt32(p.focus), UInt32(row), UInt32(p.state.round)))
        if next.taps == 0 { cancel() }
      }
    }
    release = next.taps != 0
    return next
  }
}
