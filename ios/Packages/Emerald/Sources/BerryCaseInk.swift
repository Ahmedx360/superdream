import CoreGraphics

// Draw in points in the same top-left coordinate system as the list.
enum BerryCaseInk {
  static func draw(_ context: CGContext, color: Int) {
    let inks = [
      0, 0xF43846, 0x2875F4, 0xFF70A7, 0x29C67B, 0xFFD43E, 0xAD5AF2, 0x5351B8,
      0xA96942, 0x54D3FE, 0x96AE31, 0x8C929B, 0x1F2130, 0xFFF9EB, 0xF3AA20,
    ]
    let rgb = inks[color]
    func channel(_ shift: Int) -> CGFloat { CGFloat((rgb >> shift) & 255) / 255 }
    let body = CGColor(red: channel(16), green: channel(8), blue: channel(0), alpha: 1)
    let cream = CGColor(red: 1, green: 0.98, blue: 0.92, alpha: 1)
    context.saveGState()
    defer { context.restoreGState() }
    context.setLineJoin(.round)
    context.setLineCap(.round)
    func face(_ points: [CGPoint], _ fill: CGColor, outline: Bool = false) {
      context.addLines(between: points)
      context.closePath()
      context.setFillColor(fill)
      context.drawPath(using: outline ? .fillStroke : .fill)
    }
    let top = CGPoint(x: 15, y: 2)
    let left = CGPoint(x: 3, y: 8)
    let right = CGPoint(x: 27, y: 7)
    let base = CGPoint(x: 16, y: 28)
    let seam = CGPoint(x: 16, y: 14)
    let edge = CGPoint(x: 27, y: 21)
    let corner = CGPoint(x: 3, y: 21)
    context.setLineWidth(2.8)
    context.setStrokeColor(cream)
    face([left, top, right, edge, base, corner], body, outline: true)
    face([left, top, right, seam], CGColor(gray: 1, alpha: 0.36))
    face([right, edge, base, seam], CGColor(gray: 0, alpha: 0.27))
    context.setLineWidth(1.5)
    context.setStrokeColor(CGColor(gray: 0.08, alpha: 0.7))
    context.addLines(between: [left, seam, right])
    context.move(to: seam)
    context.addLine(to: base)
    context.strokePath()
    context.setFillColor(cream)
    context.fillEllipse(in: CGRect(x: 6, y: 13, width: 4, height: 4))
    context.fillEllipse(in: CGRect(x: 10, y: 19, width: 2, height: 2))
  }
}

struct BerryCaseLayout {
  let hint, detail: CGRect
  let commands: [CGRect]

  init(area: CGRect, count: Int, showDetails: Bool) {
    let extra: CGFloat = showDetails ? 54 : 0
    let h = min(56, max(44, (area.height - 64 - extra) / CGFloat(max(1, count))))
    let w = min(area.width, 330)
    let y = area.midY - (h * CGFloat(count) + 58 + extra) / 2
    hint = CGRect(x: area.minX, y: y, width: area.width, height: 56)
    detail = CGRect(x: area.minX, y: y + 56, width: area.width, height: extra)
    commands = (0..<count).map {
      CGRect(x: area.midX - w / 2, y: y + 58 + extra + CGFloat($0) * h, width: w, height: h)
    }
  }
}
