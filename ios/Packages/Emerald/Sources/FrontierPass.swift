import CoreGraphics
import Foundation

private func passText<T>(_ raw: T) -> String {
  withUnsafeBytes(of: raw) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class FrontierPass {
  struct Facility {
    let name, detail, symbol: String
    let point: CGPoint
    var shortName: String { name.replacingOccurrences(of: "BATTLE ", with: "") }
  }
  struct Page {
    let trainer, hint: String
    let frame: UInt32
    let points, focus, row, x, y: Int
    let symbols: [UInt8]
    let zoom: CGFloat
    let player: CGPoint?
    let map, ready, moving, record, closing: Bool
  }

  struct Transit {
    let trainer: String
    let points: Int
    let frame: UInt32
    let stage: Int
    let destination: Int?
    let recording, returning: Bool
  }

  private(set) var transit: Transit?
  private(set) var page: Page?
  var visible: Bool { page != nil || transit != nil }
  private(set) var facilities = [Facility]()
  private enum Request {
    case cover(Int)
    case facility(Int)
    case back
  }
  private var request: Request?
  private var budget = 0
  private var release = false

  func reset() {
    page = nil
    transit = nil
    facilities.removeAll(keepingCapacity: true)
    request = nil
    release = false
  }

  func sample() {
    var s = FrontierPassState()
    var trip = FrontierTransit()
    let leaving = page?.closing == true || (transit != nil && transit?.destination == nil)
    let pass = frontierPassRead(&s)
    guard pass || frontierTransitRead(leaving, &trip) else {
      if visible { reset() }
      return
    }
    if facilities.isEmpty {
      for i in 0..<7 {
        var f = FrontierFacility()
        guard frontierPassFacility(UInt32(i), &f) else {
          reset()
          return
        }
        facilities.append(
          Facility(
            name: passText(f.name), detail: passText(f.detail), symbol: passText(f.symbol),
            point: CGPoint(x: Int(f.x), y: Int(f.y))))
      }
    }
    guard pass else {
      request = nil
      release = false
      page = nil
      transit = Transit(
        trainer: passText(trip.trainer), points: Int(trip.points), frame: trip.frame,
        stage: Int(trip.stage),
        destination: trip.dome ? 1 : trip.facility >= 0 ? Int(trip.facility) : nil,
        recording: trip.recording, returning: trip.returning)
      return
    }
    transit = nil
    if s.map != page?.map || !(s.ready || s.moving) { request = nil }
    page = Page(
      trainer: passText(s.trainer), hint: passText(s.hint), frame: s.frame,
      points: Int(s.points), focus: Int(s.focus), row: Int(s.row), x: Int(s.x), y: Int(s.y),
      symbols: withUnsafeBytes(of: s.symbols) { Array($0) }, zoom: CGFloat(s.zoom) / 256,
      player: s.located ? CGPoint(x: Int(s.playerX), y: Int(s.playerY)) : nil,
      map: s.map, ready: s.ready, moving: s.moving, record: s.record, closing: s.closing)
  }

  func open(_ id: Int) {
    guard let p = page, p.ready, !p.map, (1...3).contains(id), id != 3 || p.record else { return }
    request = .cover(id)
    budget = 130
  }

  func select(_ row: Int) {
    guard let p = page, p.map, p.ready || p.moving, facilities.indices.contains(row) else { return }
    request = .facility(row)
    budget = 60
  }

  func back() {
    guard let p = page, p.ready || p.moving else { return }
    request = .back
    budget = 16
  }

  // Cover direction is held (two pixels per frame). Map directions are
  // edges, separated by the ROM's four-step slide. Never advance speculatively.
  func input(_ pad: Pad) -> Pad {
    guard let page, let action = request else { return pad }
    guard budget > 0, pad.keys == 0, pad.digital == 0, pad.taps == 0 else {
      request = nil
      return pad
    }
    budget -= 1
    if release {
      release = false
      return pad
    }
    guard page.ready else { return pad }
    var next = pad
    switch action {
    case .back:
      next.taps = 2
      request = nil
    case .cover(let id):
      if page.focus == id {
        next.taps = 1
        request = nil
      } else {
        // Interior points of the three BPEE hit boxes. Stop on first entry.
        let (x, y) = [(176, 48), (176, 104), (68, 86)][id - 1]
        if abs(page.x - x) > 1 { next.taps |= page.x < x ? 16 : 32 }
        if abs(page.y - y) > 1 { next.taps |= page.y < y ? 128 : 64 }
      }
    case .facility(let row):
      let down = (row + 7 - page.row) % 7
      if down == 0 {
        request = nil
      } else {
        next.taps = down <= 3 ? 128 : 64
        release = true
      }
    }
    return next
  }
}
