import Foundation

private func mauvilleString<T>(_ field: T) -> String {
  withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class MauvilleMan {
  struct Page: Equatable {
    let mode: MauvilleMode
    let text: String
    let rows: [String]
    let first, cursor, total, fade: Int
    let ready, performing: Bool

    var title: String {
      switch mode {
      case MauvilleSong: return "Bard"
      case MauvilleTales: return "Storyteller"
      case MauvilleOffers: return "Trader"
      case MauvilleGroups, MauvilleItems: return "Your decorations"
      default: return ""
      }
    }
  }

  enum Action: Equatable {
    case back, advance
    case move(Int32)
    case choose(Int)
  }

  private var rows = [MauvilleRow](repeating: MauvilleRow(), count: 9)
  private var pending: Action?
  private var held = false
  private var previousCursor: Int?
  private(set) var lift: CGFloat = 0
  private(set) var page: Page?
  var visible: Bool { page != nil }

  func reset() {
    page = nil
    pending = nil
    held = false
    previousCursor = nil
    lift = 0
  }

  func sample() {
    var s = MauvilleState()
    guard mauvilleRead(&s, &rows) else {
      reset()
      return
    }
    let labels = rows.prefix(Int(s.count)).map { row in
      var name = mauvilleString(row.label)
      if row.capacity > 0 { name += "   \(row.quantity)/\(row.capacity)" }
      if row.used { name += "   • In use" }
      return name
    }
    if page?.mode != s.mode || page?.total != Int(s.total) || !s.ready {
      pending = nil
    }
    held = s.held
    let text = mauvilleString(s.text)
    let stroke = s.performing && text != page?.text && text.last?.isWhitespace == false
    lift = stroke ? 1 : max(0, lift - 0.08)
    page = Page(
      mode: s.mode, text: text, rows: labels,
      first: Int(s.first), cursor: Int(s.cursor), total: Int(s.total), fade: Int(s.fade),
      ready: s.ready, performing: s.performing)
  }

  func tap(_ action: Action, on shown: Page) {
    guard shown == page, shown.ready else { return }
    switch action {
    case .choose(let i):
      guard shown.rows.indices.contains(i - shown.first) else { return }
    case .advance:
      guard shown.mode == MauvilleNotice else { return }
    case .move(let key):
      guard shown.mode == MauvilleItems, key == 64 || key == 128 else { return }
    case .back: break
    }
    previousCursor = nil
    pending = action
  }

  func input(_ pad: Pad) -> Pad {
    if pad.keys | pad.taps | pad.digital != 0 {
      pending = nil
      held = true
      return pad
    }
    // A repaint can span multiple VBlanks without polling the keypad.
    // Await a sampled release, even for two Back taps on different lists.
    if held { return pad }
    guard let page, page.ready, let action = pending else { return pad }
    pending = nil
    held = true
    switch action {
    case .back: return Pad(taps: 2)
    case .advance: return Pad(taps: 1)
    case .move(let key): return Pad(taps: key)
    case .choose(let index):
      if index == page.cursor { return Pad(taps: 1) }
      guard previousCursor != page.cursor else { return pad }
      previousCursor = page.cursor
      pending = action
      return Pad(taps: index < page.cursor ? 64 : 128)
    }
  }
}
