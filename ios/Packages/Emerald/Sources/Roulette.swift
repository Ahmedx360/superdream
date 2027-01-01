import Foundation

final class Roulette {
  struct Guest: Equatable {
    var tile, x, y, shadowX, shadowY: Int
    var flip, shadow: Bool
  }
  enum Action: Equatable {
    case move(Int)
    case wager, next, play, quit
  }
  struct Page: Equatable {
    let phase: WheelPhase
    let credit, wager, cell, multiplier, landed, balls, choice, occupied, visible: Int
    let notice: String
    let ready: Bool
    let positions: [Int16]
    let guest: Guest?
    let turn, ballAngle, distance: Float

    func enabled(_ key: Action) -> Bool {
      guard ready else { return false }
      switch key {
      case .move(let i): return phase == WheelBet && (1...19).contains(i)
      case .wager: return phase == WheelBet && multiplier > 0 && wager <= credit
      case .next:
        return [WheelGuide, WheelHit, WheelMiss, WheelPay, WheelReset, WheelEmpty].contains(phase)
      case .play, .quit: return phase == WheelReplay
      }
    }

    func selected(_ i: Int) -> Bool {
      if i == cell { return true }
      if cell == 0 || i % 5 == 0 || i < 5 { return false }
      if cell < 5 { return i % 5 == cell }
      return cell % 5 == 0 && i / 5 == cell / 5
    }
  }

  private(set) var page: Page?
  // Same column order as the four live wheel sprites.
  var symbolNames: [String] {
    let species: [Int32] = [360, 350, 315, 335]
    return species.enumerated().map { index, id in
      var text = [CChar](repeating: 0, count: 32)
      guard emeraldSpeciesName(id, &text) else { return "Column \(index + 1)" }
      return String(cString: text).capitalized
    }
  }
  private(set) var art = [Int: Data]()
  private(set) var guests = [Int: Data]()
  private var coordinates = [Int16](repeating: 0, count: 36)
  private var intent: Action?
  private var release = false
  private var remaining = 0
  func reset() {
    page = nil
    intent = nil
    release = false
    if !art.isEmpty { art.removeAll() }
    if !guests.isEmpty { guests.removeAll() }
  }
  func sample() {
    var state = WheelState()
    guard cornerWheel(&state, &coordinates) else {
      reset()
      return
    }
    if page?.phase != state.phase {
      intent = nil
      release = false
    }
    // Acknowledge the destination as soon as the game shows it. The next
    // input frame can now accept Bet without an extra idle frame.
    if case .move(let target) = intent, target == Int(state.cell) {
      intent = nil
    }
    for i in 0..<4 where art[i] == nil {
      var pixels = [UInt32](repeating: 0, count: 256)
      if wheelSymbol(Int32(i), &pixels), pixels.contains(where: { $0 != 0 }) {
        art[i] = pixels.withUnsafeBytes { Data($0) }
      }
    }
    let tile = Int(state.guest)
    if tile > 0 && guests[tile] == nil {
      var pixels = [UInt32](repeating: 0, count: 1024)
      if wheelGuest(&pixels), pixels.contains(where: { $0 != 0 }) {
        guests[tile] = pixels.withUnsafeBytes { Data($0) }
      }
    }
    let guest =
      tile == 0
      ? nil
      : Guest(
        tile: tile, x: Int(state.guestX), y: Int(state.guestY),
        shadowX: Int(state.shadowX), shadowY: Int(state.shadowY), flip: state.flipped,
        shadow: state.shadow)
    // The empty-credit task is installed a frame before it polls A/B.
    let ready = state.ready && (state.phase != WheelEmpty || page?.phase == WheelEmpty)
    page = Page(
      phase: state.phase, credit: Int(state.credit), wager: Int(state.wager), cell: Int(state.cell),
      multiplier: Int(state.multiplier), landed: Int(state.landed), balls: Int(state.balls),
      choice: Int(state.choice), occupied: Int(state.occupied), visible: Int(state.visible),
      notice: withUnsafeBytes(of: state.notice) {
        String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
      },
      ready: ready, positions: coordinates, guest: guest,
      turn: state.turn, ballAngle: state.angle, distance: state.distance)
  }
  @discardableResult func select(_ action: Action) -> Bool {
    guard let page, page.enabled(action) else { return false }
    // A tap on a cell only moves the cursor. Wait for the cartridge to
    // acknowledge it before allowing a separate, explicit wager.
    if action == .wager && intent != nil { return false }
    intent = action == .move(page.cell) ? nil : action
    if action == .wager { release = false }
    remaining = 36
    return true
  }
  func input(_ pad: Pad) -> Pad {
    guard let page, let intent else {
      release = false
      return pad
    }
    guard page.enabled(intent), remaining > 0, pad.taps == 0, pad.keys == 0, pad.digital == 0 else {
      self.intent = nil
      return pad
    }
    remaining -= 1
    if release {
      release = false
      return pad
    }
    var out = pad
    switch intent {
    case .move(let index):
      guard page.cell != index else {
        self.intent = nil
        return pad
      }
      let dx = index % 5 - page.cell % 5
      let dy = index / 5 - page.cell / 5
      // The blank top-left corner is skipped by both wrapping axes.
      if dx != 0 && !(page.cell < 5 && index % 5 == 0) {
        out.taps = dx > 0 ? 16 : 32
      } else {
        out.taps = dy > 0 ? 128 : 64
      }
      release = true
      return out
    case .quit: out.taps = 2
    case .play where page.choice != 0:
      out.taps = 64
      release = true
      return out
    default: out.taps = 1
    }
    self.intent = nil
    return out
  }
}
