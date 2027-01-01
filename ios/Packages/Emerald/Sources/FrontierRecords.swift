import Foundation

final class FrontierRecords {
  struct Rank: Equatable {
    let name: String
    let score: Int
  }
  struct Cell: Equatable {
    let label, metric: String
    let score: Int
  }
  struct Result: Equatable {
    let level: String
    let cells: [Cell]
  }
  struct Page: Equatable {
    let title, level, metric: String
    let ranks: [Rank]
    let results: [Result]
    let category: Int
    let openLevel, ready: Bool
    var lobby: Bool { !results.isEmpty }
    var last: Bool { openLevel || lobby }
    var action: String { last ? "Back" : "Next" }
  }
  private(set) var page: Page?
  private var pending = false

  func reset() {
    page = nil
    pending = false
  }

  func sample() {
    var state = FrontierRecordsState()
    guard frontierRecordsRead(&state) else {
      reset()
      return
    }
    func text<T>(_ bytes: T) -> String {
      withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    if !state.ready || page?.category != Int(state.category) || page?.openLevel != state.openLevel
      || page?.lobby != state.lobby
    {
      pending = false
    }
    let metric = text(state.metric)
    var results: [Result] = []
    if state.lobby {
      let best = text(state.record)
      let extra = text(state.extra)
      let total = text(state.total)
      for level in [state.levels.0, state.levels.1] {
        let status = text(level.status)
        var cells = [
          Cell(label: status, metric: metric, score: Int(level.current)),
          Cell(label: best, metric: metric, score: Int(level.best)),
        ]
        if !total.isEmpty {
          cells.append(Cell(label: total, metric: extra, score: Int(level.total)))
        } else if !extra.isEmpty {
          cells.append(Cell(label: status, metric: extra, score: Int(level.swaps)))
          cells.append(Cell(label: best, metric: extra, score: Int(level.bestSwaps)))
        }
        results.append(Result(level: text(level.level), cells: cells))
      }
    }
    page = Page(
      title: text(state.facility) + text(state.format), level: text(state.level),
      metric: metric,
      ranks: state.lobby
        ? []
        : [state.ranks.0, state.ranks.1, state.ranks.2].map {
        Rank(name: text($0.name), score: Int($0.score))
      },
      results: results, category: Int(state.category), openLevel: state.openLevel,
      ready: state.ready)
  }

  func tap(_ shown: Page) {
    pending = shown.ready && shown == page
  }

  func input(_ pad: Pad) -> Pad {
    defer { pending = false }
    guard pending, let page, page.ready, pad.keys == 0, pad.taps == 0, pad.digital == 0 else {
      return pad
    }
    return Pad(taps: page.last ? 2 : 1)
  }
}
