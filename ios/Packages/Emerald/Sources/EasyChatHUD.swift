import UIKit

private let ink = UIColor(red: 0.03, green: 0.06, blue: 0.13, alpha: 1)
private let gold = UIColor(red: 1, green: 0.81, blue: 0.34, alpha: 1)
private let paper = UIColor(red: 1, green: 0.977, blue: 0.916, alpha: 1)

private func lettering(_ size: CGFloat) -> UIFont {
  UIFont(name: "AvenirNextCondensed-HeavyItalic", size: size) ?? .boldSystemFont(ofSize: size)
}

private final class ChatKey: UIButton {
  var destination: EasyChat.Target?
  override init(frame: CGRect) {
    super.init(frame: frame)
    contentMode = .redraw
    titleLabel?.font = lettering(19)
    titleLabel?.adjustsFontSizeToFitWidth = true
    titleLabel?.minimumScaleFactor = 0.48
    setTitleColor(paper, for: .normal)
    setTitleColor(ink, for: .selected)
    setTitleColor(gold, for: .highlighted)
  }
  required init?(coder: NSCoder) { fatalError() }

  override func titleRect(forContentRect contentRect: CGRect) -> CGRect {
    contentRect.insetBy(dx: 7, dy: 2)
  }

  override func draw(_ rect: CGRect) {
    let r = bounds.insetBy(dx: 3, dy: 4)
    let path = UIBezierPath()
    path.move(to: CGPoint(x: r.minX + 7, y: r.minY))
    path.addLine(to: CGPoint(x: r.maxX, y: r.minY + 1))
    path.addLine(to: CGPoint(x: r.maxX - 3, y: r.maxY - 6))
    path.addLine(to: CGPoint(x: r.maxX - 10, y: r.maxY))
    path.addLine(to: CGPoint(x: r.minX, y: r.maxY - 1))
    path.close()
    (isSelected ? gold : UIColor(red: 0.09, green: 0.18, blue: 0.27, alpha: 1)).setFill()
    path.fill()
    paper.withAlphaComponent(0.15).setStroke()
    path.stroke()
  }

  func display(_ key: ChatSheet.Key, animate: Bool) {
    frame = key.frame
    destination = key.target
    isUserInteractionEnabled = destination != nil
    accessibilityTraits =
      destination == nil ? .staticText : key.selected ? [.button, .selected] : .button
    setTitle(key.text, for: .normal)
    titleLabel?.textAlignment = .center
    if key.selected && !isSelected && animate {
      let stamp = CAKeyframeAnimation(keyPath: "transform.scale")
      stamp.values = [0.92, 1.025, 1]
      stamp.duration = 0.17
      layer.add(stamp, forKey: "stamp")
    }
    isSelected = key.selected
    setNeedsDisplay()
  }
}

final class EasyChatHUD: UIView {
  private weak var model: EasyChat?
  private var shown: EasyChat.Page?
  private let scroll = UIScrollView(), heading = UILabel(), detail = UILabel()
  private var keys: [ChatKey] = []
  private var space = CGRect.zero

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    backgroundColor = ink
    heading.font = lettering(24)
    heading.textColor = gold
    detail.font = lettering(16)
    detail.textColor = paper
    detail.numberOfLines = 2
    scroll.contentInsetAdjustmentBehavior = .never
    addSubview(scroll)
    for label in [heading, detail] {
      label.adjustsFontSizeToFitWidth = true
      label.minimumScaleFactor = 0.55
      label.textAlignment = .center
      scroll.addSubview(label)
    }
  }
  required init?(coder: NSCoder) { fatalError() }

  func arrange(_ layout: Layout, available: CGRect) {
    frame = layout.mode == .field ? available : layout.screen
    space = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
    setNeedsLayout()
  }

  func update(_ model: EasyChat?) {
    self.model = model
    scroll.alpha = 1 - CGFloat(model?.fade ?? 0) / 16
    guard shown != model?.page else { return }
    let previous = shown
    shown = model?.page
    isHidden = shown == nil
    guard let page = shown else { return }
    // Don't let a finger held across a page change activate its replacement.
    for key in keys where key.isTracking { key.cancelTracking(with: nil) }
    if previous?.mode != page.mode || previous?.top != page.top
      || previous?.alphabet != page.alphabet
    {
      scroll.contentOffset = .zero
      if !UIAccessibility.isReduceMotionEnabled {
        let turn = CATransition()
        turn.type = .push
        turn.subtype = (previous?.top ?? 0) > page.top ? .fromBottom : .fromTop
        turn.duration = 0.16
        scroll.layer.add(turn, forKey: "turn")
      }
    }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let shown, !space.isEmpty else { return }
    let sheet = ChatSheet(shown, available: space.size)
    scroll.frame = CGRect(
      x: space.midX - min(space.width, sheet.size.width) / 2,
      y: space.midY - min(space.height, sheet.size.height) / 2,
      width: min(space.width, sheet.size.width), height: min(space.height, sheet.size.height))
    scroll.contentSize = sheet.size
    heading.frame = sheet.titleFrame
    heading.text = sheet.heading
    detail.frame = sheet.detailFrame
    detail.text = sheet.detail
    while keys.count < sheet.keys.count {
      let key = ChatKey(frame: .zero)
      key.addTarget(self, action: #selector(press(_:)), for: .touchUpInside)
      scroll.addSubview(key)
      keys.append(key)
    }
    for (i, key) in keys.enumerated() {
      key.isHidden = i >= sheet.keys.count
      if key.isHidden { continue }
      let entry = sheet.keys[i]
      key.display(entry, animate: !UIAccessibility.isReduceMotionEnabled)
      if entry.selected { scroll.scrollRectToVisible(entry.frame, animated: false) }
    }
  }

  @objc private func press(_ key: ChatKey) {
    if let shown, let destination = key.destination { model?.tap(destination, on: shown) }
  }

  override func accessibilityPerformEscape() -> Bool {
    guard let shown else { return false }
    model?.tap(.key(2), on: shown)
    return true
  }
}
