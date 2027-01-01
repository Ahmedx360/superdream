import UIKit

/// The name of a staged move across the cut-in, in letters as wide as the picture.
final class TakeTitle: UIView {
  private let move = UILabel(), shade = UILabel(), who = UILabel()
  private let line = CAShapeLayer(), block = UIView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    isAccessibilityElement = false
    isHidden = true
    addSubview(block)
    block.layer.addSublayer(line)
    for v in [shade, move, who] {
      v.adjustsFontSizeToFitWidth = true
      v.minimumScaleFactor = 0.3
      v.baselineAdjustment = .alignCenters
      block.addSubview(v)
    }
  }
  required init?(coder: NSCoder) { fatalError() }

  func show(_ screen: Screen, move name: String, who owner: String, in area: CGRect) {
    let t = CGFloat(screen.title)
    guard t > 0, t < 2, !area.isEmpty else {
      isHidden = true
      return
    }
    isHidden = false
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    let size = min(area.width * 0.25, area.height * 0.22)
    if move.text != name.uppercased() || who.text != owner.uppercased() || abs(move.font.pointSize - size) > 0.5 {
      let font = UIFont(name: "AvenirNextCondensed-HeavyItalic", size: size) ?? .boldSystemFont(ofSize: size)
      for v in [move, shade] {
        v.font = font
        v.text = name.uppercased()
      }
      who.font = font.withSize(size * 0.27)
      who.text = owner.uppercased()
    }
    let tint = UIColor(red: CGFloat(screen.titleTint.x), green: CGFloat(screen.titleTint.y),
                       blue: CGFloat(screen.titleTint.z), alpha: 1)
    move.textColor = UIColor(red: 1, green: 0.97, blue: 0.89, alpha: 1)
    shade.textColor = UIColor(red: 0.13, green: 0.01, blue: 0.03, alpha: 1)
    who.textColor = tint
    let wide = min(area.width * 0.86, move.intrinsicContentSize.width), tall = size * 1.02
    block.transform = .identity
    block.bounds = CGRect(x: 0, y: 0, width: wide, height: tall * 1.36)
    move.frame = CGRect(x: 0, y: tall * 0.24, width: wide, height: tall)
    shade.frame = move.frame.offsetBy(dx: size * 0.045, dy: size * 0.05)
    who.frame = CGRect(x: size * 0.10, y: 0, width: wide, height: size * 0.32)
    let y = tall * 1.20, path = UIBezierPath()
    path.move(to: CGPoint(x: 0, y: y))
    path.addLine(to: CGPoint(x: wide, y: y - size * 0.035))
    path.addLine(to: CGPoint(x: wide * 0.93, y: y + size * 0.05))
    path.addLine(to: CGPoint(x: size * 0.05, y: y + size * 0.075))
    path.close()
    line.path = path.cgPath
    line.fillColor = tint.cgColor
    // In: from twice its size, past its mark, back. Out: off to the side, speeding up.
    let u = min(1, t), out = max(0, t - 1)
    let slam = 1 + 1.3 * pow(1 - u, 3) - 0.07 * sin(.pi * min(1, u * 1.25)) * u
    block.alpha = min(1, u * 3) * (1 - out * out)
    block.center = CGPoint(x: area.midX + area.width * 0.9 * out * out * out, y: area.minY + area.height * 0.78)
    block.transform = CGAffineTransform(rotationAngle: -0.075).concatenating(
      CGAffineTransform(a: 1, b: 0, c: -0.10, d: 1, tx: 0, ty: 0)).scaledBy(x: slam, y: slam)
  }
}
