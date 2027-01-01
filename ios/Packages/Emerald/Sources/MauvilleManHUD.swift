import CoreGraphics
import Foundation

// Draw in a 200-point square. The vowel opening and tilt follow new
// printer strokes, independent of the sound driver and display rate.
enum BardInk {
  static func paint(_ c: CGContext, in rect: CGRect, lift: CGFloat) {
    let ink = CGColor(red: 0.035, green: 0.065, blue: 0.14, alpha: 1)
    let gold = CGColor(red: 1, green: 0.8, blue: 0.29, alpha: 1)
    let paper = CGColor(red: 1, green: 0.97, blue: 0.88, alpha: 1)
    let clay = CGColor(red: 0.95, green: 0.59, blue: 0.37, alpha: 1)
    let red = CGColor(red: 0.86, green: 0.09, blue: 0.19, alpha: 1)
    let shadow = CGColor(red: 0.43, green: 0.59, blue: 0.68, alpha: 1)
    let scale = min(rect.width, rect.height) / 200
    guard scale > 0 else { return }
    c.saveGState()
    c.translateBy(x: rect.midX, y: rect.midY)
    c.scaleBy(x: scale, y: scale)
    c.translateBy(x: -100, y: -100)
    c.setStrokeColor(ink)
    c.setLineWidth(3)
    c.setLineCap(.round)
    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: CGColor) {
      c.setFillColor(color)
      c.addEllipse(in: CGRect(x: x, y: y, width: w, height: h))
      c.drawPath(using: .fillStroke)
    }
    func slash(_ x: CGFloat, _ y: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ bend: CGFloat) {
      c.move(to: CGPoint(x: x, y: y))
      c.addQuadCurve(to: CGPoint(x: x2, y: y2), control: CGPoint(x: (x + x2) / 2, y: y + bend))
      c.strokePath()
    }
    oval(15, 13, 170, 170, gold)
    oval(38, 129, 124, 61, red)
    oval(56, 145, 88, 42, ink)
    oval(91, 167, 18, 18, gold)
    c.translateBy(x: 100, y: 130 - 4 * lift)
    c.rotate(by: -0.06 - 0.08 * lift)
    c.translateBy(x: -100, y: -130)
    for x: CGFloat in [38, 126] {
      oval(x, 55, 36, 52, shadow)
      oval(x - 3, 78, 34, 35, clay)
    }
    oval(50, 26, 100, 116, clay)
    oval(54, 88, 92, 73, shadow)
    oval(60, 90, 80, 66, paper)
    oval(88, 116, 24, 4 + 17 * lift, ink)
    if lift > 0.5 { oval(93, 116 + 12 * lift, 14, 7, red) }
    oval(57, 63, 39, 12, paper)
    oval(104, 61, 39, 12, paper)
    c.setLineWidth(4)
    slash(66, 86, 84, 85, -9)
    slash(114, 85, 133, 86, -10)
    for side: CGFloat in [-1, 1] {
      c.saveGState()
      c.translateBy(x: 100, y: 103)
      c.scaleBy(x: side, y: 1)
      c.setFillColor(paper)
      c.move(to: .zero)
      c.addCurve(
        to: CGPoint(x: 56, y: 2), control1: CGPoint(x: 25, y: -21),
        control2: CGPoint(x: 32, y: 18))
      c.addQuadCurve(to: .zero, control: CGPoint(x: 42, y: 36))
      c.drawPath(using: .fillStroke)
      c.restoreGState()
    }
    oval(86, 88, 28, 19, clay)
    c.setStrokeColor(paper)
    c.setLineWidth(3)
    slash(93, 96, 100, 93, -4)
    slash(66, 53, 85, 38, -16)
    c.restoreGState()
  }
}

#if canImport(UIKit)
  import UIKit

  final class MauvilleManHUD: UIView {
    private weak var model: MauvilleMan?
    private var page: MauvilleMan.Page?
    private var space = CGRect.zero
    private let header = UILabel(), speech = UILabel(), scroll = UIScrollView()
    private let buttons = (0..<9).map { _ in StartRow() }
    private let back = UIButton(type: .system), up = UIButton(type: .system)
    private let down = UIButton(type: .system), advance = StartRow()

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      clipsToBounds = true
      backgroundColor = UIColor(red: 0.03, green: 0.06, blue: 0.13, alpha: 1)
      let gold = UIColor(red: 1, green: 0.81, blue: 0.33, alpha: 1)
      for label in [header, speech] {
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.42
        addSubview(label)
      }
      header.textColor = gold
      header.font = UIFont(name: "AvenirNextCondensed-HeavyItalic", size: 25)
      speech.textColor = UIColor(red: 1, green: 0.977, blue: 0.916, alpha: 1)
      speech.numberOfLines = 2
      speech.accessibilityTraits = [.staticText, .updatesFrequently]
      addSubview(scroll)
      for (i, button) in buttons.enumerated() {
        scroll.addSubview(button)
        button.addAction(
          UIAction { [weak self] _ in
            guard let self, let page else { return }
            model?.tap(.choose(page.first + i), on: page)
          }, for: .touchUpInside)
      }
      func bind(_ button: UIButton, _ action: MauvilleMan.Action) {
        addSubview(button)
        button.tintColor = gold
        button.addAction(
          UIAction { [weak self] _ in
            guard let self, let page else { return }
            model?.tap(action, on: page)
          }, for: .touchUpInside)
      }
      bind(back, .back)
      bind(up, .move(64))
      bind(down, .move(128))
      bind(advance, .advance)
      back.setTitle("Back", for: .normal)
      up.setImage(UIImage(systemName: "chevron.up"), for: .normal)
      down.setImage(UIImage(systemName: "chevron.down"), for: .normal)
      up.accessibilityLabel = "Previous item"
      down.accessibilityLabel = "Next item"
      advance.configure(title: "Continue", symbol: "chevron.right", selected: true)
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen
      let safe = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
      space = safe.insetBy(dx: max(4, (safe.width - 540) / 2), dy: 4)
      setNeedsLayout()
      setNeedsDisplay()
    }

    func update(_ model: MauvilleMan?) {
      self.model = model
      let previous = page
      page = model?.page
      isHidden = page == nil
      guard let page else { return }
      if page.mode == MauvilleSong && model?.lift != lastLift {
        lastLift = model?.lift ?? 0
        setNeedsDisplay()
      }
      guard page != previous else { return }
      for button in buttons + [advance, back, up, down] where button.isTracking {
        button.cancelTracking(with: nil)
      }
      header.text = page.title
      speech.text = page.text
      speech.font = UIFont(
        name: "AvenirNextCondensed-HeavyItalic", size: page.mode == MauvilleSong ? 32 : 20)
      back.isHidden = page.rows.isEmpty
      up.isHidden = page.mode != MauvilleItems || page.first == 0
      down.isHidden = page.mode != MauvilleItems || page.first + page.rows.count >= page.total
      advance.isHidden = page.mode != MauvilleNotice || !page.ready
      if page.mode != previous?.mode { scroll.contentOffset = .zero }
      for (i, button) in buttons.enumerated() {
        button.isHidden = !page.rows.indices.contains(i)
        if button.isHidden { continue }
        let index = page.first + i
        let selected = index == page.cursor
        let icon =
          index == page.total - 1
          ? "arrow.uturn.backward" : page.mode == MauvilleTales ? "book.fill" : "shippingbox.fill"
        button.configure(title: page.rows[i], symbol: icon, selected: selected)
        if selected && previous?.cursor != index && !UIAccessibility.isReduceMotionEnabled {
          button.transform = CGAffineTransform(translationX: -7, y: 0)
          UIView.animate(withDuration: 0.15) { button.transform = .identity }
        }
      }
      setNeedsLayout()
      setNeedsDisplay()
    }

    private var lastLift: CGFloat = 0
    override func draw(_ rect: CGRect) {
      guard let page, page.mode == MauvilleSong || page.mode == MauvilleReturn,
        let c = UIGraphicsGetCurrentContext()
      else { return }
      let area = space.insetBy(dx: 0, dy: 64).offsetBy(dx: 0, dy: -18)
      c.setAlpha(1 - CGFloat(page.fade) / 16)
      BardInk.paint(c, in: area, lift: UIAccessibility.isReduceMotionEnabled ? 0 : lastLift)
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      guard let page, space.height > 0 else { return }
      let x = space.minX
      let y = space.minY
      let w = space.width
      let right: CGFloat = page.mode == MauvilleItems ? 88 : 60
      header.frame = CGRect(x: x + 60, y: y, width: w - 60 - right, height: 44)
      back.frame = CGRect(x: x, y: y, width: 56, height: 44)
      up.frame = CGRect(x: space.maxX - 88, y: y, width: 44, height: 44)
      down.frame = up.frame.offsetBy(dx: 44, dy: 0)
      let note = page.mode == MauvilleNotice
      let height: CGFloat = page.rows.isEmpty ? 84 : 54
      speech.frame = CGRect(
        x: x, y: note ? space.midY - 64 : space.maxY - height,
        width: w, height: height)
      advance.frame = CGRect(x: x, y: space.midY + 24, width: w, height: 52)
      scroll.isHidden = page.rows.isEmpty
      guard !scroll.isHidden else { return }
      let room = space.height - 46 - (page.mode == MauvilleGroups ? 0 : height)
      let count = CGFloat(page.rows.count)
      let step = max(46, min(68, room / count))
      let h = min(room, step * count)
      scroll.frame = CGRect(x: x, y: y + 46 + (room - h) / 2, width: w, height: h)
      scroll.contentSize = CGSize(width: w, height: count * step)
      for i in page.rows.indices {
        buttons[i].bounds = CGRect(x: 0, y: 0, width: w - 8, height: step)
        buttons[i].center = CGPoint(x: w / 2, y: (CGFloat(i) + 0.5) * step)
      }
      let row = page.cursor - page.first
      scroll.scrollRectToVisible(
        CGRect(x: 0, y: step * CGFloat(row), width: w, height: step),
        animated: false)
    }

    override func accessibilityPerformEscape() -> Bool {
      guard let page, page.ready else { return false }
      model?.tap(.back, on: page)
      return true
    }
  }
#endif
