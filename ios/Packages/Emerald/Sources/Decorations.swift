import simd

private func lettering<T>(_ bytes: T) -> String {
  withUnsafeBytes(of: bytes) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class Decorations {
  struct Row: Equatable {
    let title, symbol: String
    let index: Int
  }
  struct Page: Equatable {
    let mode: DecorMode
    let cursor: Int
    let title, detail: String
    let rows: [Row]
    let editing, ready: Bool
  }
  private(set) var page: Page?
  private var target: Int?
  private var cooldown = 0
  private var budget = 0

  func reset() {
    page = nil
    target = nil
    cooldown = 0
  }

  func sample() {
    var s = DecorMenu()
    var entries = [DecorRow](repeating: DecorRow(), count: 9)
    guard decorMenuRead(&s, &entries) else {
      reset()
      return
    }
    if page?.mode != s.mode { target = nil }
    let symbols = [
      "chevron.right", "table.furniture", "chair", "leaf.fill", "sparkles",
      "square.grid.3x3.fill", "photo", "pawprint.fill", "square.fill",
    ]
    var rows = entries.prefix(Int(s.count)).map { item in
      let count = s.mode == DecorGroups && item.group != 0 ? "   ×\(item.quantity)" : ""
      return Row(
        title: lettering(item.name) + count,
        symbol: item.used ? "checkmark.seal.fill" : symbols[Int(item.group)],
        index: Int(item.index))
    }
    if s.mode == DecorConfirm {
      rows = [
        Row(title: "Yes", symbol: "checkmark", index: 0),
        Row(title: "No", symbol: "xmark", index: 1),
      ]
    }
    if s.mode == DecorNotice && s.ready {
      rows = [Row(title: "Continue", symbol: "chevron.right", index: 0)]
    }
    page = Page(
      mode: s.mode, cursor: Int(s.cursor), title: lettering(s.title),
      detail: lettering(s.detail), rows: rows, editing: s.editing, ready: s.ready)
  }

  func select(_ index: Int) {
    guard let page, page.ready, page.rows.contains(where: { $0.index == index })
    else { return }
    target = index
    budget = 64
  }

  func input(_ pad: Pad) -> Pad {
    guard pad.keys == 0, pad.taps == 0, pad.digital == 0 else {
      target = nil
      cooldown = 1
      return pad
    }
    if cooldown > 0 {
      cooldown -= 1
      return pad
    }
    guard let page, let target, budget > 0, page.ready else { return pad }
    budget -= 1
    // A list redraw takes several cartridge frames. Re-read its cursor
    // after the release interval before sending another direction or A.
    cooldown = page.mode == DecorItems ? 5 : 2
    if page.cursor == target {
      self.target = nil
      return Pad(taps: 1)
    }
    return Pad(taps: page.cursor < target ? 128 : 64)
  }
}

// Sampled by EmeraldProfile even on a free walk, independently of the PC.
struct DecorationScene {
  private(set) var room = DecorRoom()
  private(set) var field = SecretBaseField.Display()
  private(set) var pieces = [DecorPiece](repeating: DecorPiece(), count: 16)
  private(set) var present = false
  var active: Bool { present && room.active }
  var focus: V2? {
    guard present && room.editing else { return nil }
    let p = room.cursor
    return V2(p.x + Float(p.width - 1) / 2, p.z - Float(p.depth - 1) / 2)
  }

  mutating func sample(_ map: Int32) {
    present =
      (map & 255 == 25 || map == 0x0101 || map == 0x0301)
      && decorRoomRead(&room, &pieces) && room.map == map
    if present { field.sample(room, pieces) } else { field = SecretBaseField.Display() }
  }

  // Decoration sprites occupy event slots 2...15 in the 24 base layouts.
  // Slot 1 is still a trainer, and must pass ordinary outfit validation.
  func furnishing(_ id: Int32) -> Bool {
    // In the bedrooms VAR_0...VAR_B stop before Mom (14) and the props.
    present && (2...(room.map & 255 == 25 ? 15 : 13)).contains(id)
  }
}
