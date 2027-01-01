import Foundation

// BPEE's 081d5bxx formatter uses 168 hundredths per hundred frames.
func hillTime(_ frames: Int) -> String {
  String(format: "%02d:%02d.%02d", frames / 3600, frames / 60 % 60, frames % 60 * 168 / 100)
}

final class TrainerHill {
  struct Page: Equatable {
    let title: String
    let courses, clocks: [String]
    let ready: Bool
  }
  private(set) var page: Page?
  private var back = false

  func reset() {
    page = nil
    back = false
  }

  func sample() {
    var board = HillBoard()
    guard hillBoardRead(&board) else {
      reset()
      return
    }
    func string<T>(_ value: T) -> String {
      withUnsafeBytes(of: value) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    let names = board.courses
    let times = board.times
    let next = Page(
      title: string(board.title),
      courses: [names.0, names.1, names.2, names.3].map(string),
      clocks: [times.0, times.1, times.2, times.3].map { hillTime(Int($0)) },
      ready: board.ready)
    if next != page { back = false }
    page = next
  }

  func close(_ shown: Page) { back = shown.ready && page == shown }

  func input(_ pad: Pad) -> Pad {
    defer { back = false }
    guard back, pad.keys == 0, pad.taps == 0, pad.digital == 0 else { return pad }
    return Pad(taps: 2)
  }
}
