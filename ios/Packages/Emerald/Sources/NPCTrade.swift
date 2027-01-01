import Foundation

struct NPCTradePage {
  let state: NPCTradeState
  let before, after, caption: String
  let age: Float

  var pair: SIMD4<Int32> {
    SIMD4(state.source, state.target, state.shiny ? 1 : 0, state.receivedShiny ? 1 : 0)
  }
  var receiving: Bool {
    if state.returning { return true }
    switch state.phase {
    case 39...74, 144...146, 167, 267: return true
    default: return false
    }
  }
  var portrait: Bool {
    switch state.phase {
    case 0, 1, 10...12, 167, 267, 68...74: return true
    default: return false
    }
  }

  init(_ s: NPCTradeState, previous: NPCTradePage?) {
    var s = s
    state = s
    func string<T>(_ field: inout T) -> String {
      withUnsafeBytes(of: &field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    before = string(&s.before)
    after = string(&s.after)
    caption = string(&s.text)
    let delta = s.frame &- (previous?.state.frame ?? s.frame)
    age = previous?.state.phase == s.phase && delta <= 6 ? (previous?.age ?? 0) + Float(delta) : 0
  }
}

final class NPCTrade {
  private(set) var page: NPCTradePage?
  private var pending = false
  var visible: Bool { page != nil }

  func reset() {
    page = nil
    pending = false
  }

  func sample() {
    var s = NPCTradeState()
    guard npcTradeRead(&s) else {
      reset()
      return
    }
    if let old = page?.state,
      old.slot != s.slot || old.source != s.source || old.target != s.target
        || s.frame &- old.frame > 6
    {
      reset()
    }
    page = NPCTradePage(s, previous: page)
    if !s.waiting { pending = false }
  }

  func advance() { pending = page?.state.waiting == true }

  func input(_ pad: Pad) -> Pad {
    guard pending, let s = page?.state, s.waiting else { return pad }
    if pad.keys != 0 || pad.taps != 0 || pad.digital != 0 {
      pending = false
      return pad
    }
    guard s.held & 1 == 0 else { return pad }
    pending = false
    var result = pad
    result.taps = 1
    return result
  }
}
