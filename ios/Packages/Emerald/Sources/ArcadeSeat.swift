import UIKit

/// A panel's own metal picture, as large as the screen.
final class ArcadeCanvas: UIView {
  override class var layerClass: AnyClass { CAMetalLayer.self }
  var surface: CAMetalLayer { layer as! CAMetalLayer }
  override init(frame: CGRect) {
    super.init(frame: frame)
    surface.pixelFormat = .bgra8Unorm_srgb
    surface.framebufferOnly = true
    surface.isOpaque = true
    backgroundColor = .black
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { fatalError() }
  func fit(_ scale: CGFloat) {
    guard !bounds.isEmpty else { return }
    let s = min(scale, sqrt(3_400_000 / (bounds.width * bounds.height)))
    surface.drawableSize = CGSize(width: ceil(bounds.width * s), height: ceil(bounds.height * s))
  }
}

/// The way from the cartridge's picture into a machine of the Game Corner. The picture stays where it
/// is, the machine draws itself flat in exactly that place, and only then stands up out of it.
enum ArcadeSeat {
  private static weak var host: UIView?
  private static var place: CGRect?, beat = 0
  /// The cartridge's last picture stays on screen until the machine's first one is there.
  private(set) static var waiting = false
  /// A restored game can already be sitting at a machine, without a walk
  /// through the door to give Metal a head start.
  static func prepare() -> Bool {
    guard !UIAccessibility.isReduceMotionEnabled else { return false }
    var reels = ReelsState()
    var marks = [Int16](repeating: 0, count: 30)
    var wheel = WheelState()
    var places = [Int16](repeating: 0, count: 36)
    guard cornerReels(&reels, &marks) || cornerWheel(&wheel, &places) else { return false }
    ArcadeStage.warm()
    return ArcadeStage.preparing || ArcadeStage.ready != nil
  }
  /// Keep the cartridge frame in place through both shader and art preparation.
  /// The existing timeout in keys() still releases a stalled handoff.
  static func take(over view: UIView, box: CGRect) -> Bool {
    guard !waiting, prepare() else { return false }
    let room = box.applying(CGAffineTransform(scaleX: view.bounds.width, y: view.bounds.height))
    let s = min(room.width / 240, room.height / 160) * 0.96
    place = CGRect(x: room.midX - 120 * s, y: room.midY - 80 * s, width: 240 * s, height: 160 * s)
    (host, waiting, beat) = (view, true, 1)
    return true
  }
  /// Where the picture was, in shares of the panel, once.
  static func claim(_ panel: UIView) -> CGRect? {
    defer { place = nil }
    guard waiting, let place, let host, !panel.bounds.isEmpty else { return nil }
    let r = panel.convert(place, from: host)
    return CGRect(
      x: r.minX / panel.bounds.width, y: r.minY / panel.bounds.height,
      width: r.width / panel.bounds.width, height: r.height / panel.bounds.height)
  }
  /// The machine is on screen. The keys around the picture may fade away.
  static func open() {
    if waiting { (waiting, beat) = (false, 1) }
  }
  static func cancel() { (waiting, beat, place) = (false, 0, nil) }
  /// How much of the keys is left, once a beat, or nil when no machine is standing up.
  static func keys() -> CGFloat? {
    guard beat > 0 else { return nil }
    beat += 1
    if waiting {
      if beat > 120 { cancel() }  // Never a dead end
      return 1
    }
    let t = 1 - CGFloat(beat) / 28
    guard t > 0 else {
      cancel()
      return nil
    }
    return t * t * (3 - 2 * t)
  }
}

/// A plain message with its answers, for the few things a machine cannot say by itself.
final class ArcadeNote: UIView {
  private let label = UILabel(), row = UIStackView()
  private var titles = [String](), act: ((Int) -> Void)?
  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = UIColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 0.88)
    layer.cornerRadius = 20
    layer.cornerCurve = .continuous
    label.font = .systemFont(ofSize: 18, weight: .semibold)
    label.textColor = arcadePaper
    label.textAlignment = .center
    label.adjustsFontSizeToFitWidth = true
    label.minimumScaleFactor = 0.6
    row.spacing = 10
    row.distribution = .fillEqually
    addSubview(label)
    addSubview(row)
    isHidden = true
  }
  required init?(coder: NSCoder) { fatalError() }
  func show(
    _ text: String?, _ answers: [String], chosen: Int = 0, enabled: Bool = true,
    act: @escaping (Int) -> Void
  ) {
    self.act = act
    guard let text else {
      isHidden = true
      return
    }
    if label.text != text || titles != answers {
      label.text = text
      titles = answers
      for element in row.arrangedSubviews { element.removeFromSuperview() }
      for (i, title) in answers.enumerated() {
        let b = UIButton(type: .custom)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        b.setTitleColor(arcadePaper, for: .normal)
        b.layer.cornerRadius = 13
        b.layer.cornerCurve = .continuous
        b.accessibilityLabel = title
        b.addAction(UIAction { [weak self] _ in self?.act?(i) }, for: .touchUpInside)
        row.addArrangedSubview(b)
      }
      superview?.setNeedsLayout()
    }
    for (i, v) in row.arrangedSubviews.enumerated() {
      v.backgroundColor =
        i == max(0, chosen)
        ? UIColor(red: 0.78, green: 0.07, blue: 0.12, alpha: 1) : UIColor(white: 1, alpha: 0.13)
      v.alpha = enabled ? 1 : 0.5
    }
    isHidden = false
  }
  func place(in area: CGRect) {
    // On a wide screen it stands over the button, which waits meanwhile, and leaves the coins in view.
    let wide = area.width > area.height
    let w = min(area.width - 24, wide ? 350 : 420)
    let h: CGFloat = titles.isEmpty ? 48 : 106
    frame = CGRect(
      x: wide ? area.maxX - w - 20 : area.midX - w / 2,
      y: area.maxY - h - (wide ? 14 + area.height * 0.07 : 14), width: w, height: h)
    label.frame = CGRect(
      x: 18, y: titles.isEmpty ? 0 : 10, width: w - 36, height: titles.isEmpty ? h : 34)
    row.frame = CGRect(x: 14, y: 50, width: w - 28, height: 44)
  }
}
