import Foundation

final class MoveDeleter {
  struct Page: Equatable {
    let name: String
    let level, species, slot, cursor: Int
    let moves: [LearnMove.Move]
    let contest, ready: Bool
    var cancel: Bool { cursor == 4 }
  }
  // Keep Cancel in the footer. The cartridge skips all unoccupied rows.
  static func rows(in sheet: LearnSheet, count: Int) -> [CGRect] {
    let area = sheet.rows.reduce(CGRect.null) { $0.union($1) }
    let height = min(88, area.height / CGFloat(count))
    let top = area.midY - height * CGFloat(count) / 2
    return (0..<count).map {
      CGRect(x: 0, y: top + CGFloat($0) * height, width: area.width, height: height)
    }
  }

  enum Request {
    case inspect(Int)
    case tab(Bool)
    case choose(Int)
    case back
  }
  private(set) var page: Page?
  private(set) var loading = false
  private(set) var dim = 0
  var visible: Bool { loading || page != nil }
  private var target: Request?
  private var remaining = 0
  private var held = false

  func reset() {
    target = nil
    page = nil
    loading = false
    dim = 0
  }

  func sample() {
    var s = MoveDeleterState()
    guard moveDeleterRead(&s) else {
      reset()
      return
    }
    if s.loading {
      reset()
      loading = true
      return
    }
    let slots = [s.moves.0, s.moves.1, s.moves.2, s.moves.3].prefix(Int(s.count))
    let moves: [LearnMove.Move]
    if let old = page,
      slots.elementsEqual(
        old.moves,
        by: {
          $0.id == $1.id && $0.pp == $1.pp && $0.boosts == $1.boosts
        })
    {
      moves = old.moves
    } else {
      moves = slots.compactMap(LearnMove.Move.init)
      guard moves.count == slots.count else {
        reset()
        return
      }
      target = nil
    }
    if !s.ready || page?.slot != Int(s.slot) { target = nil }
    held = s.held
    loading = false
    dim = Int(s.dim)
    let name = withUnsafeBytes(of: s.name) {
      String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
    }
    page = Page(
      name: name, level: Int(s.level), species: Int(s.species), slot: Int(s.slot),
      cursor: Int(s.cursor),
      moves: moves, contest: s.contest, ready: s.ready)
  }

  func request(_ action: Request) {
    guard page?.ready == true else { return }
    target = action
    remaining = 32
  }

  func input(_ pad: Pad) -> Pad {
    guard let action = target, let p = page, p.ready, remaining > 0,
      pad.keys | pad.taps | pad.digital == 0
    else {
      target = nil
      return pad
    }
    remaining -= 1
    // Summary may spend several frames redrawing before gMain samples release.
    guard !held else { return pad }
    target = nil
    var result = pad
    switch action {
    case .inspect(let i):
      if p.moves.indices.contains(i), p.cursor != i {
        result.taps = i < p.cursor ? 64 : 128
        target = action
      }
    case .tab(let contest):
      if contest != p.contest { result.taps = contest ? 16 : 32 }
    case .choose(let i):
      if p.moves.indices.contains(i), p.cursor == i { result.taps = 1 }
    case .back:
      result.taps = 2
    }
    return result
  }
}

#if canImport(UIKit)
  import UIKit

  final class MoveDeleterHUD: UIView {
    private weak var menu: MoveDeleter?
    private let scroll = UIScrollView(), panel = UIView(), title = UILabel()
    private let face = UIImageView(), caption = UILabel()
    private let rows = (0..<4).map { _ in TechniqueRow(frame: .zero) }
    private let tabs = [UIButton(type: .custom), UIButton(type: .custom)]
    private let facts = MoveFacts(frame: .zero)
    private let back = StartRow(frame: .zero), choose = StartRow(frame: .zero)
    private var page: MoveDeleter.Page?
    private var space = CGRect.zero

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      backgroundColor = .black
      scroll.backgroundColor = UIColor(red: 0.027, green: 0.052, blue: 0.10, alpha: 1)
      scroll.contentInsetAdjustmentBehavior = .never
      scroll.delaysContentTouches = false
      addSubview(scroll)
      scroll.addSubview(panel)
      title.font = UIFont(name: "AvenirNextCondensed-HeavyItalic", size: 23)
      title.adjustsFontSizeToFitWidth = true
      title.textColor = .white
      title.accessibilityTraits = .header
      face.contentMode = .scaleAspectFit
      caption.font = .systemFont(ofSize: 14, weight: .bold)
      caption.adjustsFontSizeToFitWidth = true
      caption.textColor = UIColor(red: 1, green: 0.826, blue: 0.305, alpha: 1)
      for view in [face, title, caption, facts, back, choose] { panel.addSubview(view) }
      for (i, button) in tabs.enumerated() {
        button.setTitle(i == 0 ? "BATTLE" : "CONTEST", for: .normal)
        button.titleLabel?.font = UIFont(name: "AvenirNextCondensed-HeavyItalic", size: 17)
        button.addAction(
          UIAction { [weak self] _ in self?.menu?.request(.tab(i == 1)) },
          for: .touchUpInside)
        panel.addSubview(button)
      }
      for (i, row) in rows.enumerated() {
        row.addAction(
          UIAction { [weak self] _ in self?.menu?.request(.inspect(i)) },
          for: .touchUpInside)
        panel.addSubview(row)
      }
      back.addAction(UIAction { [weak self] _ in self?.menu?.request(.back) }, for: .touchUpInside)
      choose.addAction(
        UIAction { [weak self] _ in
          if let i = self?.page?.cursor { self?.menu?.request(.choose(i)) }
        }, for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.mode == .field ? available : layout.screen
      space = available.offsetBy(dx: -frame.minX, dy: -frame.minY).insetBy(dx: 8, dy: 3)
      setNeedsLayout()
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      guard let p = page, !space.isEmpty else { return }
      let sheet = LearnSheet(space.size, picker: true)
      scroll.frame = space
      scroll.contentSize = sheet.size
      panel.frame = CGRect(
        x: max(0, (space.width - sheet.size.width) / 2),
        y: max(0, (space.height - sheet.size.height) / 2),
        width: sheet.size.width, height: sheet.size.height)
      let head = sheet.head
      let width = min(116, head.width * 0.216)
      let side = face.image == nil ? 0 : min(head.height, head.width * 0.16)
      face.frame = CGRect(x: 0, y: head.midY - side / 2, width: side, height: side)
      let room = head.width - 2 * width - side - 10
      title.frame = CGRect(x: side + 4, y: head.midY - 22, width: room, height: 26)
      caption.frame = CGRect(x: side + 5, y: head.midY + 3, width: room, height: 18)
      for i in tabs.indices {
        tabs[i].frame = CGRect(
          x: head.width - width * CGFloat(2 - i), y: 0,
          width: width, height: head.height)
      }
      for (row, frame) in zip(rows, MoveDeleter.rows(in: sheet, count: p.moves.count)) {
        row.frame = frame
      }
      facts.side = sheet.split
      facts.frame = sheet.detail
      back.frame = sheet.left
      choose.frame = sheet.right
    }

    func update(_ model: MoveDeleter?) {
      menu = model
      isHidden = model == nil
      scroll.isHidden = model?.page == nil
      scroll.alpha = 1 - CGFloat(model?.dim ?? 0) / 16
      guard let p = model?.page else {
        page = nil
        return
      }
      guard page != p else { return }
      let old = page
      page = p
      panel.isUserInteractionEnabled = p.ready
      if old?.cursor != p.cursor || old?.contest != p.contest || !p.ready {
        choose.cancelTracking(with: nil)
      }
      if old?.species != p.species {
        face.image = nil
        for path in ["rescue/face\(p.species).png", "dex/\(p.species)/face.png"] {
          face.image = UIImage(contentsOfFile: content.appendingPathComponent(path).path)
          if face.image != nil { break }
        }
      }
      title.text = p.name
      caption.text = "Lv \(p.level)   ·   Move Deleter"
      for (i, button) in tabs.enumerated() {
        let active = p.contest == (i == 1)
        button.setTitleColor(active ? caption.textColor : .white, for: .normal)
        button.accessibilityTraits = active ? [.button, .selected] : .button
      }
      for (i, row) in rows.enumerated() {
        row.isHidden = i >= p.moves.count
        if !row.isHidden {
          row.show(p.moves[i], row: i, contest: p.contest, selected: p.cursor == i)
        }
      }
      back.configure(title: "Cancel", symbol: "arrow.uturn.backward", selected: p.cancel)
      choose.isHidden = p.cancel
      facts.isHidden = p.cancel
      if !p.cancel {
        let move = p.moves[p.cursor]
        facts.show(move, contest: p.contest)
        choose.configure(title: "Forget " + move.name, symbol: "eraser.fill", selected: true)
        choose.accessibilityHint = "Asks for confirmation."
      }
      if old == nil { scroll.contentOffset = .zero }
      setNeedsLayout()
      layoutIfNeeded()
      if old?.contest != p.contest {
        for i in p.moves.indices { rows[i].reveal(after: 0.022 * Double(i)) }
        back.paint(after: 0.10)
      }
      if !p.cancel && old?.cursor != p.cursor { choose.paint(after: 0.08) }
    }
  }
#endif
