import Foundation
import ImageIO

private func appealText<T>(_ bytes: T) -> String {
  withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class ContestAppeal {
  struct Entry {
    let name, trainer: String
    let species, total, hearts, condition: Int
    let attention, skip, mine: Bool

    init(_ e: AppealEntry, _ index: Int) {
      name = appealText(e.name)
      trainer = appealText(e.trainer)
      species = Int(e.species)
      total = Int(e.total)
      hearts = Int(e.hearts)
      condition = Int(e.condition)
      attention = e.attention
      skip = e.skip
      mine = index == 3
    }
  }

  struct Move {
    let name, category, effect: String
    let appeal, jam: Int
    let warning: String
    init(_ m: AppealOption) {
      name = appealText(m.name)
      category = appealText(m.category)
      effect = appealText(m.effect)
      appeal = Int(m.appeal)
      jam = Int(m.jam)
      warning = m.combo ? "COMBO" : m.repeatPenalty ? "REPEAT" : ""
    }
  }

  struct Page {
    let entries: [Entry]
    let moves: [Move]
    let category, message, move: String
    let slide, lift, awarded, style: Int
    let round, crowd, actor, cursor: Int
    let loading, offstage, prompt, waiting, judge, scoring, performing, finished: Bool
    let frame: UInt32
    var choosing: Bool { !moves.isEmpty }
    var advance: Bool { prompt || waiting }
  }

  enum Touch {
    case advance, back
    case move(Int)
  }
  private(set) var page: Page?
  private(set) var portraits = [Int: CGImage]()
  private var loaded = Set<Int>()
  private var entries = [AppealEntry](repeating: AppealEntry(), count: 4)
  private var options = [AppealOption](repeating: AppealOption(), count: 4)
  private var pending: Touch?
  private var held: Int32 = 0
  private let directory: URL

  init(directory: URL = content) { self.directory = directory }

  func reset() {
    pending = nil
    page = nil
    loaded.removeAll()
    portraits.removeAll()
  }

  private func load(_ species: Int) {
    guard loaded.insert(species).inserted else { return }
    for path in ["rescue/face\(species).png", "dex/\(species)/face.png"] {
      let url = directory.appendingPathComponent(path)
      if FileManager.default.fileExists(atPath: url.path),
        let source = CGImageSourceCreateWithURL(url as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
      {
        portraits[species] = image
        return
      }
    }
  }

  func sample() {
    var f = AppealFrame()
    guard contestAppealRead(&f, &entries, &options) else {
      if page != nil { reset() }
      return
    }
    if page?.choosing != f.choosing || page?.prompt != f.prompt || page?.waiting != f.waiting
      || page?.round != Int(f.round)
    {
      pending = nil
    }
    held = f.held
    let order = entries.indices.sorted { entries[$0].order < entries[$1].order }
    let cast = order.map { Entry(entries[$0], $0) }
    for e in cast { load(e.species) }
    page = Page(
      entries: cast, moves: options.prefix(Int(f.count)).map(Move.init),
      category: appealText(f.category), message: appealText(f.message), move: appealText(f.move),
      slide: Int(f.slide), lift: Int(f.lift), awarded: Int(f.awarded), style: Int(f.style),
      round: Int(f.round), crowd: Int(f.crowd), actor: order.firstIndex(of: Int(f.actor)) ?? -1,
      cursor: Int(f.cursor), loading: f.loading, offstage: f.offstage, prompt: f.prompt,
      waiting: f.waiting, judge: f.judge,
      scoring: f.scoring, performing: f.performing, finished: f.finished, frame: f.frame)
  }

  func touch(_ action: Touch) {
    guard let p = page else { return }
    switch action {
    case .advance: guard p.advance else { return }
    case .back: guard p.choosing else { return }
    case .move(let i):
      guard p.moves.indices.contains(i) else { return }
      if i == p.cursor {
        pending = .advance
        return
      }
    }
    pending = action
  }

  // An unselected row only previews. Recheck the real cursor after each
  // directional edge. Never turn a missed navigation poll into confirmation.
  func input(_ pad: Pad) -> Pad {
    guard let p = page, let action = pending, pad.keys | pad.digital | pad.taps == 0 else {
      pending = nil
      return pad
    }
    guard held == 0 else { return pad }
    var out = pad
    pending = nil
    switch action {
    case .advance: out.taps = 1
    case .back: out.taps = 2
    case .move(let i):
      if i != p.cursor {
        pending = action
        out.taps = i > p.cursor ? 128 : 64
      }
    }
    return out
  }
}
