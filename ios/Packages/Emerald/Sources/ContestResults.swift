import Foundation
import ImageIO

private func resultsText<T>(_ buffer: T) -> String {
  withUnsafeBytes(of: buffer) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class ContestResults {
  struct Entry {
    let name, trainer: String
    let species, preliminary, appeal, total, gauge, place, marks, lit: Int
    let penalty: Bool
    let portrait: CGImage?

    init(_ row: ContestResultsRow, portrait: CGImage?) {
      name = resultsText(row.name)
      trainer = resultsText(row.trainer)
      species = Int(row.species)
      preliminary = Int(row.preliminary)
      appeal = Int(row.appeal)
      total = Int(row.total)
      gauge = Int(row.gauge)
      place = Int(row.place)
      marks = Int(row.marks)
      lit = Int(row.lit)
      penalty = row.penalty
      self.portrait = portrait
    }
  }

  struct Page {
    let entries: [Entry]
    let title, message: String
    let frame: UInt32
    let spotlight: Int
    let preliminaryDone, scored, victory, waiting: Bool
  }

  private let directory: URL
  private var portraits = [Int: CGImage]()
  private var loaded = Set<Int>()
  private var rows = [ContestResultsRow](repeating: ContestResultsRow(), count: 4)
  private var pending = false
  private var held = false
  private(set) var page: Page?

  init(directory: URL = content) { self.directory = directory }

  func reset() {
    page = nil
    pending = false
    held = false
    portraits.removeAll()
    loaded.removeAll()
  }

  private func portrait(_ species: Int) -> CGImage? {
    if loaded.insert(species).inserted {
      for path in ["rescue/face\(species).png", "dex/\(species)/face.png"] {
        let url = directory.appendingPathComponent(path)
        if FileManager.default.fileExists(atPath: url.path),
          let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        {
          portraits[species] = image
          break
        }
      }
    }
    return portraits[species]
  }

  func sample() {
    var f = ContestResultsFrame()
    guard contestResultsRead(&f, &rows) else {
      if page != nil { reset() }
      return
    }
    if !f.waiting { pending = false }
    held = f.held
    page = Page(
      entries: rows.map { Entry($0, portrait: portrait(Int($0.species))) },
      title: resultsText(f.category) + "    /    " + resultsText(f.rank),
      message: resultsText(f.message), frame: f.frame, spotlight: Int(f.spotlight),
      preliminaryDone: f.preliminaryDone,
      scored: f.scored, victory: f.victory, waiting: f.waiting)
  }

  func touch(_ point: CGPoint, in area: CGRect) {
    pending = page?.waiting == true && ContestResultsLayout(area).button.contains(point)
  }

  func input(_ pad: Pad) -> Pad {
    guard pending, page?.waiting == true else { return pad }
    if pad.keys | pad.digital | pad.taps != 0 {
      pending = false
      return pad
    }
    // 080f66ba tests newKeys & A. Let an existing press release first.
    guard !held else { return pad }
    pending = false
    var result = pad
    result.taps = 1
    return result
  }
}
