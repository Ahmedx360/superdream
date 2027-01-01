import Foundation

// Like StartMenu, this is sampled after each emulated frame, even if several
// run between display ticks. The game decides which side and which keys work.
final class TrainerCard {
  private(set) var page: TrainerCardState?
  private(set) var name = ""
  private var buffer = [CChar](repeating: 0, count: 32)
  private var pending: Int32 = 0
  private var remaining = 0

  func sample() {
    var state = TrainerCardState()
    guard trainerCardRead(&state, &buffer) else {
      // The card and Frontier Pass share the return callback. Retain
      // only our own departing card, never a live button or a new page.
      if page?.closing == true, trainerCardReturning() {
        pending = 0
        return
      }
      reset()
      return
    }
    if !state.ready || state.back != page?.back { pending = 0 }
    name = String(cString: buffer)
    page = state
  }

  func reset() {
    pending = 0
    page = nil
    name = ""
  }

  func select(flip: Bool) {
    guard let page, page.ready else { return }
    pending = flip != page.back ? 1 : 2
    remaining = 3
  }

  func input(_ pad: Pad) -> Pad {
    // Immediately after a turn, VBlank can precede the next button poll.
    // Hold the same key through that gap. Never synthesize a second down.
    guard pending != 0, remaining > 0, page?.ready == true,
      pad.keys == 0, pad.taps == 0, pad.digital == 0
    else {
      pending = 0
      return pad
    }
    remaining -= 1
    var next = pad
    next.taps = pending
    return next
  }
}
