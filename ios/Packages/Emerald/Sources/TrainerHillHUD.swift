import UIKit

// This belongs to the world, never to the input-owning menu stack.
final class HillWatch: UIView {
  private let digits = arcadeText(17)
  private let hand = CAShapeLayer()

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    isUserInteractionEnabled = false
    backgroundColor = arcadeInk.withAlphaComponent(0.91)
    layer.cornerRadius = 17
    digits.font = .monospacedDigitSystemFont(ofSize: 17, weight: .heavy)
    digits.frame = CGRect(x: 38, y: 0, width: 94, height: 34)
    addSubview(digits)
    let dial = CAShapeLayer()
    dial.path = UIBezierPath(ovalIn: CGRect(x: 9, y: 7, width: 20, height: 20)).cgPath
    dial.strokeColor = arcadeMint.cgColor
    dial.fillColor = UIColor.clear.cgColor
    dial.lineWidth = 2
    layer.addSublayer(dial)
    hand.position = CGPoint(x: 19, y: 17)
    hand.path =
      UIBezierPath(
        roundedRect: CGRect(x: -1.4, y: -8, width: 2.8, height: 10),
        cornerRadius: 1.4
      ).cgPath
    hand.fillColor = arcadeGold.cgColor
    layer.addSublayer(hand)
  }

  required init?(coder: NSCoder) { fatalError() }

  func arrange(_ screen: CGRect) {
    frame = CGRect(x: screen.midX - 68, y: screen.minY + 6, width: 136, height: 34)
  }

  func update(_ field: Bool) {
    let ticks = field ? Int(hillClock()) : -1
    isHidden = ticks < 0 || startMenuVisible()
    guard !isHidden else { return }
    digits.text = hillTime(ticks)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    hand.setAffineTransform(CGAffineTransform(rotationAngle: CGFloat(ticks % 3600) * .pi / 1800))
    CATransaction.commit()
  }
}

final class TrainerHillHUD: ArcadeBezel {
  private let rows = (0..<4).map { _ in arcadeText(21) }
  private let times = (0..<4).map { _ in arcadeText(19, arcadeMint) }
  private let back = StartRow()
  private weak var model: TrainerHill?
  private var shown: TrainerHill.Page?

  override init(frame: CGRect) {
    super.init(frame: frame)
    for (row, time) in zip(rows, times) {
      time.font = .monospacedDigitSystemFont(ofSize: 19, weight: .heavy)
      time.textAlignment = .right
      row.minimumScaleFactor = 0.41
      addSubview(row)
      addSubview(time)
    }
    addSubview(back)
    back.configure(title: "Back", symbol: "arrow.uturn.backward", selected: true)
    back.addAction(
      UIAction { [weak self] _ in
        guard let self, let shown else { return }
        model?.close(shown)
      }, for: .touchUpInside)
  }

  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !area.isEmpty else { return }
    let h = max(0, min(80, (area.height - 83) / 4))
    let y = area.midY - 2 * h - 6
    for i in rows.indices {
      let line = CGRect(x: area.minX, y: y + CGFloat(i) * h, width: area.width, height: h)
      let clock = min(128, line.width * 0.4)
      rows[i].frame = CGRect(x: line.minX, y: line.minY, width: line.width - clock - 6, height: h)
      times[i].frame = CGRect(x: line.maxX - clock, y: line.minY, width: clock, height: h)
    }
    back.frame = CGRect(
      x: area.midX - area.width * 0.3, y: area.maxY - 48,
      width: area.width * 0.6, height: 48)
  }

  func update(_ model: TrainerHill?) {
    self.model = model
    let entering = shown == nil
    isHidden = model?.page == nil
    guard shown != model?.page else { return }
    shown = model?.page
    guard let page = shown else { return }
    title.text = page.title
    back.isEnabled = page.ready
    for i in rows.indices {
      rows[i].text = page.courses[i]
      times[i].text = page.clocks[i]
    }
    if entering {
      layoutIfNeeded()
      back.paint(after: 0)
      guard !UIAccessibility.isReduceMotionEnabled else { return }
      for i in rows.indices {
        let slide = CABasicAnimation(keyPath: "transform.translation.x")
        slide.fromValue = 14 + 4 * i
        slide.toValue = 0
        slide.duration = 0.18 + 0.03 * Double(i)
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        rows[i].layer.add(slide, forKey: "arrival")
        times[i].layer.add(slide, forKey: "arrival")
      }
    }
  }
}
