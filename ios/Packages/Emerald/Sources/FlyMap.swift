import CoreGraphics
import Foundation

private func flightString<T>(_ raw: T) -> String {
  withUnsafeBytes(of: raw) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    .trimmingCharacters(in: .whitespaces)
}

final class FlyMap {
  struct Pin: Equatable {
    let index, id, x, y, width, height: Int
    let name: String
    var center: CGPoint {
      CGPoint(x: CGFloat(x) + CGFloat(width - 1) / 2, y: CGFloat(y) + CGFloat(height - 1) / 2)
    }
    func open(_ mask: Int) -> Bool { mask & (1 << index) != 0 }
  }
  struct Page: Equatable {
    let phase: FlightPhase
    let section, kind, part, stage, mask, age: Int
    let name: String
    let cursor, home: CGPoint
    let moving, ready: Bool
    var canFly: Bool { phase == FlyPicking && ready && !moving && (kind == 2 || kind == 4) }
    var transit: Bool { phase != FlyPicking && phase != FlyCancel }
  }
  private(set) var page: Page?
  private(set) var pins = [Pin]()
  private(set) var sections = [UInt8]()
  struct Crew: Equatable, Sendable {
    let species: Int
    let girl, shiny: Bool
  }
  private(set) var crew: Crew?
  private(set) var flightFrame = 0
  private var callerChecked = false
  private(set) var portrait: Data?
  private var target: (x: Int, y: Int)?
  private var command: Int32 = 0
  private var timeout = 0
  private var age = 0
  private var tick: UInt32?
  private var held = 0
  func reset() {
    page = nil
    target = nil
    command = 0
    timeout = 0
    age = 0
    tick = nil
    held = 0
    crew = nil
    callerChecked = false
    flightFrame = 0
    portrait = nil
    if !pins.isEmpty {
      pins.removeAll()
      sections.removeAll()
    }
  }

  private func loadChart() -> Bool {
    if !pins.isEmpty { return true }
    var raw = [FlightPin](repeating: FlightPin(), count: 17)
    var grid = [UInt8](repeating: 0, count: 420)
    guard flyChart(&raw, &grid) else { return false }
    sections = grid
    pins = raw.enumerated().map { i, p in
      Pin(
        index: i, id: Int(p.section), x: Int(p.x), y: Int(p.y), width: Int(p.width),
        height: Int(p.height),
        name: flightString(p.name))
    }
    return true
  }

  func sample() {
    var s = FlightState()
    guard flyRead(&s) else {
      reset()
      return
    }
    // Render and replay instrumentation may both sample one VBlank.
    if tick == s.tick, page?.phase == s.phase { return }
    let elapsed = Int(s.tick &- (tick ?? s.tick))
    tick = s.tick
    let old = page
    // Wild battles, menu exits and door warps share these loaders. Hand
    // off immediately unless a specific flight initiated the transition.
    if s.phase == FlyReturn || s.phase == FlyCross {
      let allowed = s.phase == FlyReturn ? [FlyAccept, FlyReturn] : [FlyLift, FlyCross]
      guard let old, allowed.contains(old.phase), held < 32 else {
        reset()
        return
      }
      held += 1
    } else {
      held = 0
    }
    guard loadChart() else {
      reset()
      return
    }
    age = old?.phase == s.phase ? min(age + 1, 2048) : 0
    // Resumed snapshots can start halfway through the lift or landing.
    // These are the first VBlanks of each observed task stage.
    if s.phase == FlyLift || s.phase == FlyLand {
      let ticks =
        s.phase == FlyLift
        ? [0, 20, 46, 128, 146, 162, 170, 180, 194] : [0, 23, 41, 59, 60, 86, 113]
      if ticks.indices.contains(Int(s.stage)) { age = max(age, ticks[Int(s.stage)]) }
    }
    // The chart slot lets the HUD warm the pair before lift. Recheck
    // against the field call itself and carry it through shared loaders.
    if s.phase == FlyPicking || s.phase == FlyCancel { callerChecked = false }
    if !callerChecked && s.phase != FlyReturn && s.phase != FlyCross {
      crew = s.carrier == 0 ? nil : Crew(species: Int(s.carrier), girl: s.girl, shiny: s.shiny)
      // A bad call must stay rejected once its arguments are reused.
      callerChecked = s.phase == FlyLift && s.stage == 2
    }
    // Keep one continuous clock over both loader boundaries, including
    // the final tick after the departure task has gone away.
    let step = (1...32).contains(elapsed) ? elapsed : 1
    if s.phase == FlyLift {
      flightFrame = old?.phase == FlyLift ? min(221, max(age, flightFrame + step)) : age
    } else if s.phase == FlyCross || s.phase == FlyLand {
      flightFrame = old == nil ? 233 + age : min(512, flightFrame + step)
    } else {
      flightFrame = 0
    }
    if s.phase == FlyPicking || s.phase == FlyAccept || s.phase == FlyCancel {
      let origin = CGPoint(x: CGFloat(s.homeX - 12) / 8, y: CGFloat(s.homeY - 20) / 8)
      let pos = CGPoint(x: CGFloat(s.x - 12) / 8, y: CGFloat(s.y - 20) / 8)
      if !s.moving, let goal = target, pos == CGPoint(x: goal.x, y: goal.y) { target = nil }
      page = Page(
        phase: s.phase, section: Int(s.section), kind: Int(s.kind), part: Int(s.part), stage: 0,
        mask: Int(s.destinations), age: s.phase == FlyPicking ? 0 : age,
        name: flightString(s.label),
        cursor: pos, home: origin, moving: s.moving, ready: s.ready)
      if s.phase != FlyPicking {
        target = nil
        command = 0
      }
      return
    }
    if s.phase == FlyLift && s.stage == 2 && portrait == nil {
      var pixels = [UInt32](repeating: 0, count: 4096)
      if flyPortrait(&pixels), pixels.contains(where: { $0 != 0 }) {
        portrait = pixels.withUnsafeBytes { Data($0) }
      }
    }
    let previous = old?.transit == true ? old : nil
    let id = previous?.section ?? Int(s.section)
    let destination = pins.first { $0.id == id }
    guard let point = previous?.cursor ?? destination?.center else {
      reset()
      return
    }
    let origin =
      previous?.home ?? CGPoint(x: CGFloat(s.homeX - 12) / 8, y: CGFloat(s.homeY - 20) / 8)
    page = Page(
      phase: s.phase, section: id, kind: previous?.kind ?? 2, part: previous?.part ?? 0,
      stage: Int(s.stage), mask: previous?.mask ?? Int(s.destinations), age: age,
      name: previous?.name ?? destination?.name ?? "",
      cursor: point, home: origin, moving: false, ready: false)
  }

  // A chart tap navigates only. Confirm separately after the cartridge
  // reports an eligible landing square. Never turn a delayed tap into A.
  func move(x: Int, y: Int) {
    guard let page, page.phase == FlyPicking, page.ready, (0..<28).contains(x), (0..<15).contains(y)
    else { return }
    target = (x, y)
    command = 0
    timeout = 180
  }
  func confirm() {
    guard page?.canFly == true, target == nil else { return }
    command = 1
    timeout = 8
  }
  func cancel() {
    guard page?.phase == FlyPicking else { return }
    target = nil
    command = 2
    timeout = 36
  }
  func input(_ pad: Pad) -> Pad {
    guard let page, page.phase == FlyPicking, command != 0 || target != nil else { return pad }
    guard pad.keys == 0, pad.digital == 0, pad.taps == 0, timeout > 0 else {
      target = nil
      command = 0
      return pad
    }
    timeout -= 1
    guard page.ready, !page.moving else { return pad }
    var out = pad
    if let dest = target {
      let dx = dest.x - Int(page.cursor.x)
      let dy = dest.y - Int(page.cursor.y)
      if dx != 0 { out.taps |= dx < 0 ? 32 : 16 }
      if dy != 0 { out.taps |= dy < 0 ? 64 : 128 }
      if dx == 0 && dy == 0 { target = nil }
    } else {
      out.taps = command
      command = 0
    }
    return out
  }
}
