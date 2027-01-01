import UIKit

private let bay = UIColor(red: 0.033, green: 0.078, blue: 0.14, alpha: 1)
private let mint = UIColor(red: 0.33, green: 0.94, blue: 0.74, alpha: 1)
private let honey = UIColor(red: 1, green: 0.82, blue: 0.33, alpha: 1)
private let shell = UIColor(red: 1, green: 0.98, blue: 0.92, alpha: 1)

private func berryLabel(_ size: CGFloat, _ color: UIColor = shell) -> UILabel {
  let label = UILabel()
  label.font =
    UIFont(name: "AvenirNextCondensed-HeavyItalic", size: size) ?? .boldSystemFont(ofSize: size)
  label.textColor = color
  label.adjustsFontSizeToFitWidth = true
  label.minimumScaleFactor = 0.48
  return label
}

// Compact field companion to the game's dialogue. The segments track actual
// stage changes. Do not advance the clock locally while a message is open.
final class BerryGrowth: UIView {
  private let title = berryLabel(16), subtitle = berryLabel(13, mint)
  private let track = (0..<5).map { _ in UIView() }
  private var plot: BerryGrowthState?

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    isUserInteractionEnabled = false
    backgroundColor = bay.withAlphaComponent(0.96)
    layer.cornerRadius = 12
    layer.cornerCurve = .continuous
    isAccessibilityElement = true
    addSubview(title)
    addSubview(subtitle)
    for dot in track {
      addSubview(dot)
      dot.layer.cornerRadius = 1.5
    }
  }
  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    let w = bounds.width - 26
    title.frame = CGRect(x: 13, y: 3, width: w, height: 20)
    subtitle.frame = CGRect(x: 13, y: 22, width: w, height: 18)
    for (i, dot) in track.enumerated() {
      dot.frame = CGRect(x: 13 + CGFloat(i) * (w + 4) / 5, y: 43, width: (w - 16) / 5, height: 3)
    }
  }

  func update(_ latest: BerryGrowthState?) {
    if latest == plot { return }
    plot = latest
    isHidden = plot == nil
    guard let plot else { return }
    var phase = plot.phase
    if (1...4).contains(plot.stage), plot.minutes > 0, plot.minutes <= plot.duration {
      phase += String(format: "   ·   %dh %02dm", plot.minutes / 60, plot.minutes % 60)
    }
    title.text = plot.detail
    subtitle.text = phase
    accessibilityLabel = plot.detail + ", " + phase
    for (i, dot) in track.enumerated() {
      dot.backgroundColor =
        i < plot.stage ? (i == 4 ? honey : mint) : shell.withAlphaComponent(0.22)
    }
  }
}

private final class Flavor: UIView {
  private let name = berryLabel(13), number = berryLabel(15)
  private let rail = UIView(), level = UIView()
  private var amount: Int = 0

  init(_ text: String, _ color: UIColor) {
    super.init(frame: .zero)
    isAccessibilityElement = true
    accessibilityLabel = text
    name.text = text
    number.textAlignment = .right
    number.textColor = color
    for child in [name, number, rail, level] { addSubview(child) }
    rail.backgroundColor = shell.withAlphaComponent(0.14)
    level.backgroundColor = color
  }
  required init?(coder: NSCoder) { fatalError() }
  override func layoutSubviews() {
    super.layoutSubviews()
    let w = bounds.width
    let h = bounds.height
    let compact = w < 120
    let pad = compact ? 4.0 : 8.0
    if compact {
      let y = h / 2 - 6
      name.frame = CGRect(x: pad, y: y - 10, width: w * 0.62, height: 20)
      number.frame = CGRect(x: w * 0.68, y: y - 10, width: w * 0.32 - pad, height: 20)
      rail.frame = CGRect(x: pad, y: y + 13, width: w - 2 * pad, height: 5)
    } else {
      name.frame = CGRect(x: pad, y: 0, width: 48, height: h)
      number.frame = CGRect(x: w - 36, y: 0, width: 28, height: h)
      rail.frame = CGRect(x: 58, y: h / 2 - 3, width: w - 96, height: 6)
    }
    for bar in [rail, level] { bar.layer.cornerRadius = rail.frame.height / 2 }
    level.frame = CGRect(
      origin: rail.frame.origin,
      size: CGSize(
        width: rail.frame.width * min(1, CGFloat(amount) / 40), height: rail.frame.height))
  }
  func show(_ value: Int) {
    amount = value
    number.text = String(value)
    accessibilityValue = String(value)
    setNeedsLayout()
  }
}

private final class Specimen: UIView {
  private let portrait = UIImageView()
  override init(frame: CGRect) {
    super.init(frame: frame)
    contentMode = .redraw
    backgroundColor = .clear
    portrait.contentMode = .scaleAspectFit
    portrait.layer.magnificationFilter = .nearest
    portrait.layer.shadowOpacity = 0.28
    portrait.layer.shadowRadius = 3
    portrait.layer.shadowOffset = CGSize(width: 0, height: 4)
    addSubview(portrait)
  }
  required init?(coder: NSCoder) { fatalError() }
  override func layoutSubviews() {
    super.layoutSubviews()
    let d = min(bounds.width, bounds.height) * 0.86
    portrait.frame = CGRect(x: bounds.midX - d / 2, y: bounds.midY - d / 2, width: d, height: d)
  }
  override func draw(_ rect: CGRect) {
    let center = CGPoint(x: bounds.midX, y: bounds.midY)
    let r = min(bounds.width, bounds.height) * 0.435
    let ring = UIBezierPath(
      arcCenter: center, radius: r * 0.89, startAngle: 0, endAngle: 2 * .pi, clockwise: true)
    shell.setFill()
    ring.fill()
    for i in 0..<24 {
      let angle = CGFloat(i) * CGFloat.pi / 12
      let tick = UIBezierPath(
        arcCenter: center, radius: r, startAngle: angle, endAngle: angle + 0.19, clockwise: true)
      tick.lineWidth = i % 6 == 0 ? 5 : 1.5
      (i % 6 == 0 ? honey : mint.withAlphaComponent(0.52)).setStroke()
      tick.stroke()
    }
  }
  func show(_ data: Data?) {
    guard let data, data.count == 64 * 64 * 4, let provider = CGDataProvider(data: data as CFData),
      let art = CGImage(
        width: 64, height: 64, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 256,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    else {
      portrait.image = nil
      return
    }
    portrait.image = UIImage(cgImage: art)
  }
}

final class BerryHUD: UIView {
  private let wash = CAGradientLayer()
  private let scroll = UIScrollView(), sheet = UIView()
  private let heading = berryLabel(29), count = berryLabel(17, mint)
  private let stats = (0..<4).map { _ in berryLabel(19) }
  private let art = Specimen(), notes = berryLabel(16)
  private let flavors = [
    Flavor("SPICY", .systemRed), Flavor("DRY", .systemCyan),
    Flavor("SWEET", .systemPink), Flavor("BITTER", mint), Flavor("SOUR", honey),
  ]
  private let previous = UIButton(type: .system), back = StartRow(),
    following = UIButton(type: .system)
  private let haptic = UISelectionFeedbackGenerator()
  private weak var model: Berry?
  private var page: Berry.Page?
  private var space = CGRect.zero
  private var portrait: Data?

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    backgroundColor = bay
    clipsToBounds = true
    wash.colors = [UIColor(red: 0.06, green: 0.34, blue: 0.31, alpha: 1).cgColor, bay.cgColor]
    wash.startPoint = .zero
    wash.endPoint = CGPoint(x: 0.7, y: 0.9)
    layer.addSublayer(wash)
    addSubview(scroll)
    scroll.addSubview(sheet)
    count.textAlignment = .right
    notes.font = .systemFont(ofSize: 16, weight: .semibold)
    notes.numberOfLines = 3
    notes.minimumScaleFactor = 0.72
    notes.textAlignment = .center
    stats[1].textColor = honey
    stats[3].textColor = mint
    for v in [heading, count, art, notes] { sheet.addSubview(v) }
    for v in stats { sheet.addSubview(v) }
    for v in flavors { sheet.addSubview(v) }
    for (button, title, symbol, action) in [
      (previous, "Prev", "chevron.left.circle.fill", Berry.Request.previous),
      (back, "Bag", "arrow.uturn.backward", .back),
      (following, "Next", "chevron.right.circle.fill", .next),
    ] {
      sheet.addSubview(button)
      if button === back {
        back.configure(title: title, symbol: symbol, selected: true)
      } else {
        button.setImage(
          UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 31, weight: .bold)),
          for: .normal)
        button.tintColor = mint
        button.accessibilityLabel = title + " berry"
      }
      button.accessibilityIdentifier = "Berry " + title
      button.addAction(
        UIAction { [weak self] _ in self?.model?.select(action) }, for: .touchUpInside)
    }
    for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
      let swipe = UISwipeGestureRecognizer(target: self, action: #selector(turn(_:)))
      swipe.direction = direction
      sheet.addGestureRecognizer(swipe)
    }
  }
  required init?(coder: NSCoder) { fatalError() }
  @objc private func turn(_ swipe: UISwipeGestureRecognizer) {
    model?.select(swipe.direction == .left ? .next : .previous)
  }

  func arrange(_ layout: Layout, available: CGRect) {
    frame = layout.mode == .field ? available : layout.screen
    space = available.offsetBy(dx: -frame.minX, dy: -frame.minY).insetBy(dx: 8, dy: 4)
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !space.isEmpty else { return }
    wash.frame = bounds
    scroll.frame = space
    let s = BerrySheet(space.size)
    scroll.contentSize = s.size
    sheet.frame = CGRect(
      x: max(0, (space.width - s.size.width) / 2),
      y: max(0, (space.height - s.size.height) / 2), width: s.size.width, height: s.size.height)
    heading.frame = CGRect(x: 8, y: 0, width: s.head.width - 86, height: s.head.height)
    count.frame = CGRect(x: s.head.maxX - 74, y: 0, width: 66, height: s.head.height)
    art.frame = s.art
    let step = min(32, s.body.height / 4)
    for (i, v) in stats.enumerated() {
      v.frame = CGRect(
        x: s.body.minX + 5, y: s.body.midY + CGFloat(i - 2) * step, width: s.body.width - 10,
        height: step)
    }
    let f = s.flavor
    let column = f.minX > 0
    for (i, v) in flavors.enumerated() {
      v.frame =
        column
        ? CGRect(
          x: f.minX, y: f.minY + CGFloat(i) * f.height / 5, width: f.width, height: f.height / 5)
        : CGRect(x: CGFloat(i) * f.width / 5, y: f.minY, width: f.width / 5, height: f.height)
    }
    notes.frame = s.notes.insetBy(dx: 8, dy: 1)
    previous.frame = s.previous
    back.frame = s.back
    following.frame = s.next
  }

  func update(_ current: Berry?) {
    model = current
    guard let p = current?.page else {
      page = nil
      portrait = nil
      isHidden = true
      return
    }
    let old = page
    if old == p && current?.portrait == portrait { return }
    page = p
    isHidden = false
    if current?.portrait != portrait {
      portrait = current?.portrait
      art.show(portrait)
    }
    previous.isEnabled = p.ready && p.index > 0
    following.isEnabled = p.ready && p.index < p.count - 1
    back.isEnabled = p.ready
    previous.alpha = p.index > 0 ? 1 : 0.34
    following.alpha = p.index < p.count - 1 ? 1 : 0.34
    guard p.id != old?.id else { return }
    heading.text = String(format: "№%02d  ", p.id) + p.name + " BERRY"
    count.text = "\(p.index+1) / \(p.count)"
    stats[0].text = p.size + "    " + p.firmness
    stats[1].text = "YIELD   \(p.minimum)–\(p.maximum) berries"
    stats[2].text = "SMOOTHNESS   \(p.smoothness)"
    stats[3].text = "RIPE IN   \(4*p.hours) h"
    notes.text = p.description
    for (v, n) in zip(flavors, p.flavors) { v.show(n) }
    if old != nil { haptic.selectionChanged() }
    guard !UIAccessibility.isReduceMotionEnabled else { return }
    if old == nil {
      back.paint(after: 0)
    }
    let press = CAKeyframeAnimation(keyPath: "transform.scale")
    press.values = [0.82, 1.06, 1]
    press.keyTimes = [0, 0.64, 1]
    press.duration = 0.23
    art.layer.add(press, forKey: "stamp")
    let sweep = CATransition()
    sweep.type = .push
    sweep.subtype = (old?.index ?? -1) < p.index ? .fromRight : .fromLeft
    sweep.duration = 0.19
    sweep.timingFunction = CAMediaTimingFunction(name: .easeOut)
    for v in [heading, notes] { v.layer.add(sweep, forKey: "page") }
  }
}
