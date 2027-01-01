import CoreGraphics
import Foundation

private func chatString<T>(_ buffer: T) -> String {
  withUnsafeBytes(of: buffer) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

final class EasyChat {
  enum Target: Hashable {
    case slot(Int)
    case action(Int)
    case item(Int)
    case side(Int)
    case answer(Int)
    case key(Int32)
    case scroll(Int)
  }

  struct Page: Equatable {
    let kind, mode, columns, slot, action, top, total, cursor, side, choice: Int
    let alphabet, quizSwitch: Bool
    let title, prompt, group: String
    let draft, items: [String]

    var editing: Bool { mode <= 1 }
    var picking: Bool { mode == 2 || mode == 3 }
    var width: Int { mode == 2 && alphabet ? 7 : 2 }
    var focus: Target? {
      switch mode {
      case 0: return .slot(slot)
      case 1: return .action(action)
      case 2 where side >= 0: return .side(side)
      case 2, 3: return .item(top * width + cursor)
      default: return choice < 0 ? nil : .answer(choice)
      }
    }

    // Re-evaluate after every cartridge move. Always reach the target row
    // before moving across it (the final row can be short, even in A–Z).
    func step(to target: Target) -> Int32? {
      if target == focus { return 1 }
      switch target {
      case .key(let key): return key
      case .scroll(let row) where mode == 2 && !alphabet && row != top:
        if side >= 0 { return 16 }
        return row < top ? 64 : 128
      case .slot(let i) where editing && draft.indices.contains(i):
        if mode == 1 { return 128 }
        if i / columns != slot / columns { return i < slot ? 64 : 128 }
        return i < slot ? 32 : 16
      case .action(let i) where editing:
        if mode == 0 { return 64 }
        return i < action ? 32 : 16
      case .item(let i) where picking && (0..<total).contains(i):
        if side >= 0 { return 16 }
        let current = top * width + cursor
        if i / width != current / width { return i < current ? 64 : 128 }
        return i < current ? 32 : 16
      case .side(let i) where mode == 2:
        if side < 0 { return 32 }
        return side < i ? 128 : 64
      case .answer(let i) where choice >= 0: return i == 0 ? 64 : 128
      default: return nil
      }
    }
  }

  private(set) var page: Page?
  private(set) var ready = false
  private(set) var fade = 0
  private var target: Target?
  private var visited = Set<Target>()
  private var draft = [ChatCell](repeating: ChatCell(), count: 9)
  private var window = [ChatCell](repeating: ChatCell(), count: 28)

  func reset() {
    page = nil
    fade = 0
    ready = false
    target = nil
    visited.removeAll()
  }

  func sample() {
    var s = EasyChatState()
    guard easyChatRead(&s, &draft, &window) else {
      reset()
      return
    }
    let mode = Int(s.mode)
    let width = mode == 2 && s.alphabet ? 7 : 2
    let count = min(width * 4, Int(s.total) - width * Int(s.top))
    let next = Page(
      kind: Int(s.kind), mode: mode, columns: Int(s.columns), slot: Int(s.slot),
      action: Int(s.action),
      top: Int(s.top), total: Int(s.total), cursor: Int(s.cursor), side: Int(s.side),
      choice: Int(s.choice), alphabet: s.alphabet, quizSwitch: s.quizSwitch,
      title: chatString(s.title),
      prompt: [chatString(s.first), chatString(s.second)].filter { !$0.isEmpty }.joined(
        separator: " "),
      group: chatString(s.group), draft: draft.prefix(Int(s.slots)).map { chatString($0.label) },
      items: window.prefix(count).map { chatString($0.label) })
    if let old = page {
      let changedMode = old.mode != mode && !(old.editing && next.editing)
      if changedMode || old.kind != next.kind || old.alphabet != next.alphabet
        || old.draft != next.draft
      {
        target = nil
      }
    }
    fade = Int(s.fade)
    ready = s.ready
    page = next
  }

  func tap(_ request: Target, on shown: Page) {
    guard ready, shown == page else { return }
    visited.removeAll()
    target = request
  }

  func input(_ pad: Pad) -> Pad {
    guard pad.keys | pad.taps | pad.digital == 0 else {
      target = nil
      return pad
    }
    guard ready, let page, let target else { return pad }
    guard let key = page.step(to: target) else {
      self.target = nil
      return pad
    }
    if case .key = target {
      self.target = nil
    } else if key == 1 {
      self.target = nil
    } else if let focus = page.focus, !visited.insert(focus).inserted {
      self.target = nil
      return pad
    }
    ready = false
    return Pad(taps: key)
  }
}

// The HUD and the host replay use the same titles, hit regions and destinations.
struct ChatSheet {
  struct Key {
    let text: String
    let frame: CGRect
    let target: EasyChat.Target?
    let selected: Bool
  }
  let size: CGSize
  let heading, detail: String
  let titleFrame, detailFrame: CGRect
  private(set) var keys: [Key] = []

  init(_ p: EasyChat.Page, available: CGSize) {
    let columns = p.picking ? p.width : p.columns
    let cells = p.picking ? p.items : p.draft
    let rows = p.picking ? 4 : (cells.count + columns - 1) / columns
    let w = max(CGFloat(columns * 44), min(available.width, 620))
    let paged = p.picking && p.total > 8 && columns == 2
    let right: CGFloat = paged ? 96 : 0
    titleFrame = CGRect(x: 60, y: 0, width: w - 60 - right, height: 44)
    detailFrame = CGRect(x: 5, y: 44, width: w - 10, height: 40)
    let footer: CGFloat = p.mode == 3 || p.mode == 9 ? 0 : 46
    let h = max(44, min(66, (available.height - 84 - footer) / CGFloat(rows)))
    let bottom = 84 + h * CGFloat(rows)
    size = CGSize(width: w, height: bottom + footer)
    if p.picking {
      let name = p.mode == 3 ? p.group : p.alphabet ? "A–Z" : "Groups"
      heading = paged ? "\(name)   \(p.top * 2 + 1)–\(p.top * 2 + cells.count) / \(p.total)" : name
      detail = p.draft.enumerated().map { i, text in
        let word = text.isEmpty ? "−" : text
        return i == p.slot ? "〔\(word)〕" : word
      }.joined(separator: "  ")
    } else {
      heading = p.title.isEmpty ? "Easy Chat" : p.title
      detail = p.prompt
    }

    func add(_ title: String, _ rect: CGRect, _ target: EasyChat.Target?, active: Bool = false) {
      let selected = active || (target != nil && target == p.focus)
      keys.append(Key(text: title, frame: rect, target: target, selected: selected))
    }
    add("Back", CGRect(x: 0, y: 0, width: 56, height: 44), .key(2), active: p.side == 2)
    if paged {
      if p.top > 0 {
        add(
          "↑", CGRect(x: w - 94, y: 0, width: 46, height: 44),
          p.mode == 3 ? .key(8) : .scroll(p.top - 1))
      }
      if 2 * p.top + cells.count < p.total {
        add(
          "↓", CGRect(x: w - 46, y: 0, width: 46, height: 44),
          p.mode == 3 ? .key(4) : .scroll(p.top + 1))
      }
    }
    let cw = w / CGFloat(columns)
    for (i, text) in cells.enumerated() {
      if p.picking && text.isEmpty { continue }
      let box = CGRect(
        x: CGFloat(i % columns) * cw, y: 84 + CGFloat(i / columns) * h,
        width: cw, height: h)
      let target: EasyChat.Target? =
        p.picking ? .item(p.top * columns + i) : p.editing ? .slot(i) : nil
      add(text.isEmpty ? "·  \(i + 1)  ·" : text, box, target)
    }
    func button(_ i: Int, of n: Int) -> CGRect {
      let width = w / CGFloat(n)
      return CGRect(x: CGFloat(i) * width, y: bottom, width: width, height: 46)
    }
    if p.editing {
      var actions = ["Clear all", "Cancel", "OK"]
      if p.quizSwitch { actions.append(p.kind == 17 ? "Answer" : "Quiz") }
      for (i, text) in actions.enumerated() {
        add(text, button(i, of: actions.count), .action(i))
      }
    } else if p.mode == 2 {
      add(p.alphabet ? "Groups" : "A–Z", button(0, of: 2), .key(4), active: p.side == 0)
      add("Delete word", button(1, of: 2), .side(1))
    } else if p.choice >= 0 {
      add("Yes", button(0, of: 2), .answer(0))
      add("No", button(1, of: 2), .answer(1))
    } else if p.mode == 7 || p.mode == 8 {
      add("Continue", button(0, of: 1), .key(1))
    }
  }
}
