import UIKit

// A moving strip of islands underneath the navigation chart. Scrolling
// occurs entirely on the emulation clock. Cache the inked layers and move
// them at three depths, including while the next map is loading.
@MainActor final class FlightSky: UIView {
  private let sky = CAGradientLayer()
  private let sunlight = UIView(), far = UIImageView(), near = UIImageView()
  private let vapor = UIImageView(), pilot = UIImageView()
  private var time: CGFloat = 0
  private var facing: CGFloat = 1
  private var cached = CGSize.zero

  override init(frame: CGRect) {
    super.init(frame: frame)
    clipsToBounds = true
    layer.cornerRadius = 16
    layer.cornerCurve = .continuous
    isUserInteractionEnabled = false
    sky.colors = [
      UIColor(red: 0.098, green: 0.48, blue: 0.63, alpha: 1).cgColor,
      UIColor(red: 0.56, green: 0.87, blue: 0.85, alpha: 1).cgColor,
      UIColor(red: 1, green: 0.85, blue: 0.57, alpha: 1).cgColor,
    ]
    sky.locations = [0, 0.50, 0.81]
    layer.addSublayer(sky)
    sunlight.backgroundColor = arcadePaper
    sunlight.layer.shadowColor = arcadeGold.cgColor
    sunlight.layer.shadowOpacity = 0.96
    sunlight.layer.shadowRadius = 15
    sunlight.layer.shadowOffset = .zero
    pilot.layer.magnificationFilter = .nearest
    pilot.layer.shadowColor = arcadeInk.cgColor
    pilot.layer.shadowOffset = CGSize(width: 1, height: 3)
    pilot.layer.shadowRadius = 3
    pilot.layer.shadowOpacity = 0.58
    for v in [sunlight, far, near, pilot, vapor] { addSubview(v) }
  }
  required init?(coder: NSCoder) { fatalError() }

  func update(_ p: FlyMap.Page, sprite: Data?) {
    isHidden = !p.transit
    guard p.transit else { return }
    switch p.phase {
    case FlyAccept: time = CGFloat(p.age)
    case FlyReturn: time = 23 + CGFloat(p.age)
    case FlyLift: time = 34 + CGFloat(p.age)
    case FlyCross: time = 251 + CGFloat(p.age)
    case FlyLand: time = 262 + CGFloat(p.age)
    default: break
    }
    facing = p.home.x <= p.cursor.x ? 1 : -1
    alpha = max(0, min(1, (time - 10) / 22))
    if let sprite, pilot.image == nil { pilot.image = arcadeImage(sprite, width: 64, height: 64) }
    setNeedsLayout()
  }
  func clear() {
    isHidden = true
    cached = .zero
    for v in [pilot, far, near, vapor] { v.image = nil }
  }
  private func printRidge(_ size: CGSize, offset: Int) -> UIImage {
    UIGraphicsImageRenderer(size: size).image { renderer in
      let c = renderer.cgContext
      let w = size.width
      let h = size.height
      let near = offset == 1
      func cloud(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ tint: UIColor) {
        let bank = UIBezierPath()
        bank.move(to: CGPoint(x: x - r * 3.4, y: y))
        let lobes: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
          (-2.7, -0.28, -2.2, -0.22), (-1.6, -1.19, -0.93, -0.77), (-0.69, -1.88, 0.35, -1.56),
          (1.18, -1.31, 1.31, -0.56), (1.97, -0.85, 2.24, -0.29), (2.91, -0.29, 3.92, 0),
        ]
        for (a, b, u, v) in lobes {
          bank.addQuadCurve(
            to: CGPoint(x: x + r * u, y: y + r * v),
            controlPoint: CGPoint(x: x + r * a, y: y + r * b))
        }
        bank.close()
        tint.setFill()
        bank.fill()
      }
      if offset == 2 {
        for j in 0..<14 {
          let i = CGFloat(j)
          let x = w * (i + 0.3) / 13.4
          let y = h * (1.12 + 0.09 * sin(i * 2.91))
          let r = h * (0.16 + 0.07 * cos(i * 1.4))
          cloud(x, y, r, arcadePaper.withAlphaComponent(0.89))
          cloud(
            x + r, y + r * 0.24, r * 0.97, UIColor(red: 0.85, green: 0.96, blue: 1, alpha: 0.75))
        }
        return
      }
      if !near {
        for j in 0..<8 {
          let i = CGFloat(j)
          let x = w * (i + 0.4) / 8
          let y = h * (0.34 + 0.15 * sin(i * 2.13))
          let r = h * (0.093 + 0.064 * cos(i * 1.91))
          cloud(x, y, r, arcadePaper.withAlphaComponent(0.63))
          cloud(x - r, y, r * 0.64, UIColor(red: 0.65, green: 0.86, blue: 0.96, alpha: 0.64))
        }
      }
      let ridge = UIBezierPath()
      var points = [CGPoint]()
      let n = max(36, Int(w / 2.4))
      for j in 0...n {
        let t = CGFloat(j) / CGFloat(n)
        let u = t * (near ? 12.6 : 9.5)
        let rolls = sin(u * 2.87 + CGFloat(offset)) * 0.11 + 0.065 * cos(u * 5.21)
        let detail = sin(u * 8.74) * 0.03 + 0.021 * cos(u * 28) + sin(u * 109) * 0.009
        let y = (near ? 0.87 : 0.73) + rolls + detail
        let point = CGPoint(x: w * t, y: h * y)
        points.append(point)
        if j == 0 { ridge.move(to: point) } else { ridge.addLine(to: point) }
      }
      ridge.addLine(to: CGPoint(x: w, y: h))
      ridge.addLine(to: CGPoint(x: 0, y: h))
      ridge.close()
      let a: UIColor =
        near
        ? UIColor(red: 0.17, green: 0.57, blue: 0.52, alpha: 1)
        : UIColor(red: 0.37, green: 0.70, blue: 0.70, alpha: 1)
      let b: UIColor =
        near
        ? UIColor(red: 0.035, green: 0.25, blue: 0.36, alpha: 1)
        : UIColor(red: 0.16, green: 0.46, blue: 0.57, alpha: 1)
      c.saveGState()
      ridge.addClip()
      if let wash = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [a.cgColor, b.cgColor] as CFArray,
        locations: nil)
      {
        c.drawLinearGradient(
          wash, start: CGPoint(x: 0, y: h * (near ? 0.65 : 0.46)), end: CGPoint(x: 0, y: h),
          options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
      }
      for i in stride(from: 2, to: n, by: 5) {
        let point = points[i]
        let next = points[min(n, i + 3)]
        let lit = next.y < point.y
        c.setFillColor(
          (lit ? arcadePaper : arcadeInk).withAlphaComponent(lit ? 0.15 : 0.09).cgColor)
        c.move(to: point)
        c.addLine(to: next)
        c.addLine(to: CGPoint(x: point.x - h * 0.21, y: point.y + h * 0.17))
        c.fillPath()
      }
      ridge.lineWidth = 2.3
      arcadePaper.withAlphaComponent(0.37).setStroke()
      ridge.stroke()
      c.restoreGState()
    }
  }
  override func layoutSubviews() {
    super.layoutSubviews()
    guard !bounds.isEmpty, !isHidden else { return }
    let w = bounds.width
    let h = bounds.height
    let compact = UIAccessibility.isReduceMotionEnabled
    let t = compact ? 0.5 : min(1, time / 321)
    let travel = facing > 0 ? t : 1 - t
    let layers = [far, near, vapor]
    if cached != bounds.size {
      cached = bounds.size
      sky.frame = bounds
      for (i, v) in layers.enumerated() {
        let width = w * CGFloat([1.3, 1.95, 2.7][i])
        v.bounds = CGRect(x: 0, y: 0, width: width, height: h)
        v.image = printRidge(v.bounds.size, offset: i)
      }
    }
    for v in layers {
      v.center = CGPoint(x: v.bounds.width / 2 - (v.bounds.width - w) * travel, y: h / 2)
    }
    let sun = h * 0.18
    sunlight.bounds = CGRect(x: 0, y: 0, width: sun * 2, height: sun * 2)
    sunlight.layer.cornerRadius = sun
    sunlight.center = CGPoint(x: w * (0.81 - travel * 0.37), y: h * (0.57 - 0.25 * sin(.pi * t)))
    let side = min(h * 1.01, w * 0.47)
    pilot.bounds = CGRect(x: 0, y: 0, width: side, height: side)
    let v = compact ? 0.5 : min(1, max(0, (time - 93) / 204))
    let x = 0.5 + facing * (v - 0.5) * (0.36 + 0.92 * pow(abs(v * 2 - 1), 5))
    let bank = compact ? 0 : 0.066 * sin(t * 21)
    pilot.center = CGPoint(x: w * x, y: h * (0.45 + bank))
    pilot.transform = CGAffineTransform(rotationAngle: facing * bank * 2).scaledBy(x: -facing, y: 1)
    pilot.alpha = compact ? 1 : max(0, min(1, (time - 96) / 14))
  }
}
