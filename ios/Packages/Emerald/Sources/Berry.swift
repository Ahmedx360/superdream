import Foundation
import CoreGraphics

func berryText<T>(_ v: T) -> String {
  withUnsafeBytes(of: v) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class Berry {
  struct Page: Equatable {
    let id, index, count: Int
    let name, size, firmness, description: String
    let minimum, maximum, hours, smoothness: Int
    let flavors: [Int]
    var ready: Bool
  }
  private(set) var page: Page?
  private(set) var portrait: Data?
  private var pulse: Int32 = 0

  func reset() {
    page = nil
    portrait = nil
    pulse = 0
  }

  func sample() {
    var s = BerryState()
    guard berryRead(&s) else {
      reset()
      return
    }
    if s.moving {
      page?.ready = false
      pulse = 0
      return
    }
    if page?.id != Int(s.id) || portrait == nil {
      var pixels = [UInt32](repeating: 0, count: 4096)
      portrait = berryIcon(&pixels) ? pixels.withUnsafeBytes { Data($0) } : nil
    }
    if page?.id != Int(s.id) { pulse = 0 }
    page = Page(
      id: Int(s.id), index: Int(s.index), count: Int(s.count), name: berryText(s.name),
      size: berryText(s.size), firmness: berryText(s.firmness),
      description: berryText(s.first) + " " + berryText(s.second),
      minimum: Int(s.minimum), maximum: Int(s.maximum), hours: Int(s.hours),
      smoothness: Int(s.smoothness),
      flavors: [s.spicy, s.dry, s.sweet, s.bitter, s.sour].map(Int.init), ready: s.ready)
  }

  enum Request { case back, previous, next }
  func select(_ request: Request) {
    guard let page, page.ready else { return }
    switch request {
    case .back: pulse = 2
    case .previous: if page.index > 0 { pulse = 64 }
    case .next: if page.index + 1 < page.count { pulse = 128 }
    }
  }

  func input(_ pad: Pad) -> Pad {
    defer { pulse = 0 }
    guard pad.keys == 0, pad.digital == 0, pad.taps == 0, page?.ready == true else { return pad }
    var next = pad
    next.taps = pulse
    return next
  }
}

struct BerryGrowthState: Equatable {
  let id, stage, minutes, duration, fruit: Int
  let name: String
  let watered: Bool

  init?() {
    var live = BerryPlot()
    guard berryPlotRead(&live) else { return nil }
    id = Int(live.id)
    stage = Int(live.stage)
    minutes = Int(live.minutes)
    duration = Int(live.duration)
    fruit = Int(live.fruit)
    name = berryText(live.name)
    watered = live.watered
  }

  var phase: String { ["SOIL", "PLANTED", "SPROUT", "GROWING", "BLOOM", "HARVEST"][stage] }
  var detail: String {
    if stage == 0 { return "SOFT SOIL" }
    if stage == 5 { return name + "  × " + String(fruit) }
    return name + (watered ? "   ·   WATERED" : "")
  }
}

struct BerrySheet {
  let size: CGSize
  let head, art, body, flavor, notes, previous, next, back: CGRect
  init(_ available: CGSize) {
    let wide = available.width >= 540
    let w = min(wide ? 720 : 460, max(292, available.width))
    let h = min(wide ? 470 : 610, max(wide ? 270 : 326, available.height))
    let top = min(62, h * 0.16)
    let buttons = min(58, max(46, h * 0.12))
    let info = min(104, max(58, h * 0.18))
    let main = h - buttons - top - info
    let block = wide ? main : main * 0.62
    let right = wide ? w * 0.60 : w
    let side = min(right * 0.47, block)
    size = CGSize(width: w, height: h)
    head = CGRect(x: 0, y: 0, width: w, height: top)
    art = CGRect(x: 0, y: top, width: side, height: block)
    body = CGRect(x: side, y: top, width: right - side, height: block)
    flavor =
      wide
      ? CGRect(x: right, y: top, width: w - right, height: main)
      : CGRect(x: 0, y: top + block, width: w, height: main - block)
    notes = CGRect(x: 0, y: h - buttons - info, width: w, height: info)
    previous = CGRect(x: 0, y: h - buttons, width: w * 0.26, height: buttons)
    next = CGRect(x: w * 0.74, y: h - buttons, width: w * 0.26, height: buttons)
    back = CGRect(x: w * 0.26, y: h - buttons, width: w * 0.48, height: buttons)
  }
}
