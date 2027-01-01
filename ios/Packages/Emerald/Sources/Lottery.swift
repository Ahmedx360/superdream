import Foundation

final class Lottery {
  struct Page: Equatable {
    let prompt: String
    let choice, number, matching, prize: Int
    let picking, checking, enabled: Bool
    var digits: String { number < 0 ? "·····" : String(format: "%05d", number) }
  }
  private(set) var page: Page?
  private var buffer = [CChar](repeating: 0, count: 512)
  private var selection: Int?
  private var release = false
  private var gap = 0
  private var timeout = 0

  func reset() {
    page = nil
    gap = 0
    selection = nil
    release = false
  }
  func sample() {
    var ticket = TicketState()
    var state = FieldDialogue()
    guard lotteryDesk(&ticket) else {
      reset()
      return
    }
    let count = buffer.count
    let valid = fieldDialogueRead(&state, &buffer, count)
    // The script swaps the question window for the ticket on successive
    // frames. Keep the answer disabled during that handoff.
    if valid {
      gap = 0
    } else {
      gap += 1
      if gap > 4 || page == nil {
        reset()
        return
      }
    }
    let prompt = valid ? String(cString: buffer) : page!.prompt
    let choice = valid ? Int(state.choice) : -1
    let enabled = valid && !ticket.dormant && (choice < 0 ? state.waiting : state.ready)
    if !enabled || page?.prompt != prompt {
      selection = nil
      release = false
    }
    page = Page(
      prompt: prompt, choice: choice, number: Int(ticket.number), matching: Int(ticket.matching),
      prize: Int(ticket.prize), picking: ticket.picking, checking: ticket.checking, enabled: enabled
    )
  }
  func select(_ i: Int) {
    guard let page, page.enabled, i == 0 || (page.choice >= 0 && i == 1) else { return }
    selection = i
    timeout = 12
  }
  func input(_ pad: Pad) -> Pad {
    guard let page, let selection else { return pad }
    guard page.enabled, pad.taps == 0, pad.keys == 0, pad.digital == 0, timeout > 0 else {
      self.selection = nil
      return pad
    }
    timeout -= 1
    if release {
      release = false
      return pad
    }
    var out = pad
    if page.choice > 0 && selection == 0 {
      out.taps = 64
      release = true
      return out
    }
    out.taps = selection == 0 ? 1 : 2
    self.selection = nil
    return out
  }
}
