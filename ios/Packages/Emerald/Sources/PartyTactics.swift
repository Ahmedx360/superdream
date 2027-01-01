import Foundation

/// Local doubles retain the live field of battle. The touch tray covers only
/// the lower commands and follows the controller currently asking for input.
final class PartyTactics {
  enum Mode: Equatable { case action, move, target }
  struct Choice: Equatable {
    let index: Int
    let title, symbol: String
  }
  struct Page: Equatable {
    let mode: Mode
    let owner, cursor: Int
    let title: String
    let choices: [Choice]
  }
  private(set) var page: Page?
  private var request: Int?
  private var frames = 0
  private var neutral = false

  private func decode<T>(_ value: T) -> String {
    withUnsafeBytes(of: value) { String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self) }
  }

  func sample() {
    var battle = BattleFrame()
    guard partyBattleCommands(), battleRead(&battle), battle.count == 4, battle.menu > 0,
      battle.owner == 0 || battle.owner == 2
    else {
      reset()
      return
    }
    let party = [battle.battlers.0, battle.battlers.1, battle.battlers.2, battle.battlers.3]
    let owner = Int(battle.owner)
    let actor = party[owner].mon
    let moves = [actor.moves.0, actor.moves.1, actor.moves.2, actor.moves.3]
    let mode: Mode
    let title: String
    var options: [Choice] = []
    switch Int(battle.menu) {
    case BattleActionCursor:
      mode = .action
      title = decode(battle.text).replacingOccurrences(of: "\n", with: " ")
      options = [
        Choice(index: 0, title: "Fight", symbol: "burst.fill"),
        Choice(index: 1, title: "Bag", symbol: "backpack.fill"),
        Choice(index: 2, title: "Pokémon", symbol: "pawprint.fill"),
        Choice(index: 3, title: "Run", symbol: "figure.run"),
      ]
    case BattleMoveCursor:
      mode = .move
      title = decode(actor.nickname)
      for (i, move) in moves.enumerated() where move.id != 0 {
        options.append(
          Choice(index: i, title: "\(decode(move.name))  \(move.pp) PP", symbol: "bolt.fill"))
      }
    case BattleTargetCursor:
      mode = .target
      guard moves.indices.contains(Int(battle.moveSlot)) else {
        reset()
        return
      }
      let move = moves[Int(battle.moveSlot)]
      title = "\(decode(actor.nickname))  ·  \(decode(move.name))"
      // The opponent on the screen's left is battler 3. The partner is
      // also a real target. Only a self-selecting move can include its user.
      for i in [3, 1, 0, 2] {
        let mon = party[i]
        guard !mon.absent, mon.mon.hp > 0, i != owner || move.target == 2 else { continue }
        let name = decode(mon.side == 0 ? mon.mon.nickname : mon.mon.name)
        let symbol = mon.side == 0 ? "shield.fill" : "scope"
        let label = mon.side == 0 ? "Ally · " + name : name
        options.append(Choice(index: i, title: label, symbol: symbol))
      }
    default:
      reset()
      return
    }
    guard options.contains(where: { $0.index == battle.cursor }) else {
      reset()
      return
    }
    if mode != page?.mode || owner != page?.owner || options != page?.choices { cancel() }
    page = Page(
      mode: mode, owner: owner, cursor: Int(battle.cursor), title: title, choices: options)
  }

  private func cancel() {
    request = nil
    neutral = false
  }

  func reset() {
    page = nil
    cancel()
  }

  func select(_ index: Int) {
    guard let page, index == -1 || page.choices.contains(where: { $0.index == index }) else {
      return
    }
    request = index
    frames = 18
  }

  func input(_ pad: Pad) -> Pad {
    guard let page, let request else { return pad }
    guard frames > 0, pad.keys == 0, pad.taps == 0, pad.digital == 0 else {
      cancel()
      return pad
    }
    frames -= 1
    if neutral {
      neutral = false
      return pad
    }
    var next = pad
    let cursor = page.cursor
    if request == -1 || cursor == request {
      next.taps = request == -1 ? 2 : 1
      cancel()
      return next
    }
    neutral = true
    if page.mode == .target {
      // Target order skips fainted and unavailable battlers. Inspect each
      // cursor instead of assuming that a given direction reached its goal.
      next.taps = 32
    } else if cursor == 1 && request == 2 && page.choices.count == 3 {
      next.taps = 32
    } else if cursor / 2 != request / 2 {
      next.taps = cursor < request ? 128 : 64
    } else {
      next.taps = cursor < request ? 16 : 32
    }
    return next
  }
}
