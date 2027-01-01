import Foundation

final class SlotMachine {
  enum Key: Equatable {
    case quit, info, bet, maxBet, spin, stop, payout, close, yes, no, next
    var title: String {
      switch self {
      case .quit: return "Quit"
      case .info: return "Info"
      case .bet: return "Bet 1"
      case .maxBet: return "Max"
      case .spin: return "Spin"
      case .stop: return "Stop"
      case .payout: return "Collect"
      case .close: return "Back"
      case .yes: return "Yes"
      case .no: return "No"
      case .next: return "Continue"
      }
    }
  }
  struct Page: Equatable {
    let phase, credit, payout, bet, reel, choice: Int
    let energy, turns, stage, dial, pose: Int
    let lamps: [UInt8]
    let ready, replay: Bool
    let marks: [Int16]
    var commands: [Key] {
      switch phase {
      case 5: return [.quit, .info, .bet, .maxBet, .spin]
      case 7, 24, 26: return [.next]
      case 8: return [.close]
      case 11...14: return [.stop]
      case 15: return payout > 0 ? [.payout] : []
      case 22: return [.yes, .no]
      default: return []
      }
    }
    func enabled(_ key: Key) -> Bool {
      guard ready && commands.contains(key) else { return false }
      switch key {
      case .spin: return bet > 0
      case .maxBet: return bet + credit >= 3
      case .bet: return credit > 0
      case .stop: return phase == 12
      default: return true
      }
    }
  }
  private(set) var page: Page?
  private(set) var art = [Int: Data]()
  private(set) var poses = [Int: Data]()
  private var marks = [Int16](repeating: 0, count: 30)
  private var lastPose = -1
  private var intent: Key?
  private var release = false
  private var remaining = 0
  func reset() {
    page = nil
    lastPose = -1
    intent = nil
    release = false
    if !art.isEmpty { art.removeAll() }
    if !poses.isEmpty { poses.removeAll() }
  }
  func sample() {
    var state = ReelsState()
    guard cornerReels(&state, &marks) else {
      reset()
      return
    }
    if Int(state.phase) != page?.phase {
      intent = nil
      release = false
    }
    for id in 0..<7 where art[id] == nil {
      var pixels = [UInt32](repeating: 0, count: 1024)
      if reelSymbol(Int32(id), &pixels), pixels.contains(where: { $0 != 0 }) {
        art[id] = pixels.withUnsafeBytes { Data($0) }
      }
    }
    // OBJ animation metadata changes one VBlank before the pixel upload.
    let pose = Int(state.pose)
    if pose >= 0, pose == lastPose, poses[pose] == nil, state.stage >= 2 {
      var pixels = [UInt32](repeating: 0, count: 4096)
      if reelMascot(&pixels), pixels.contains(where: { $0 != 0 }) {
        poses[pose] = pixels.withUnsafeBytes { Data($0) }
      }
    }
    // Publish the new pose when its image arrives. Otherwise an unchanged
    // page can suppress the only HUD update that has the uploaded pixels.
    lastPose = pose
    page = Page(
      phase: Int(state.phase), credit: Int(state.credit), payout: Int(state.payout),
      bet: Int(state.bet),
      reel: Int(state.reel), choice: Int(state.choice), energy: Int(state.energy),
      turns: Int(state.turns),
      stage: Int(state.stage), dial: Int(state.dial), pose: poses[pose] == nil ? -1 : pose,
      lamps: withUnsafeBytes(of: state.lamps) { Array($0) }, ready: state.ready,
      replay: state.replay,
      marks: marks)
  }
  func select(_ key: Key) {
    guard let page, page.enabled(key) else { return }
    intent = key
    remaining = 18
  }
  func input(_ pad: Pad) -> Pad {
    guard let page, let intent else { return pad }
    guard page.enabled(intent), remaining > 0, pad.digital == 0, pad.keys == 0, pad.taps == 0 else {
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
    case .quit, .close, .no: out.taps = 2
    case .info: out.taps = 4
    case .bet: out.taps = 128
    case .maxBet: out.taps = 256
    case .payout: out.taps = 8
    case .yes where page.choice != 0:
      out.taps = 64
      release = true
      return out
    default: out.taps = 1
    }
    self.intent = nil
    return out
  }
}
