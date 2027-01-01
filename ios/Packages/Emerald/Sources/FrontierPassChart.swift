import CoreGraphics
import CoreText
import Foundation

// A survey in the map task's coordinates. Keep the same projection for
// drawing, tapping a landmark, and positioning the player's marker.
struct FrontierPassChart {
  let size: CGSize
  var unit: CGFloat { min(size.width / 160, size.height / 100) }
  func project(_ p: CGPoint) -> CGPoint {
    CGPoint(x: size.width / 2 + (p.x - 80) * unit, y: size.height / 2 + (p.y - 62) * unit)
  }

  func hit(_ point: CGPoint, _ facilities: [FrontierPass.Facility]) -> Int? {
    func distance(_ i: Int) -> CGFloat {
      let pin = project(facilities[i].point)
      return hypot(pin.x - point.x, pin.y - point.y)
    }
    guard unit > 0, let i = facilities.indices.min(by: { distance($0) < distance($1) }),
      distance(i) <= max(22, unit * 13)
    else { return nil }
    return i
  }

  func printMap(_ c: CGContext, _ facilities: [FrontierPass.Facility]) {
    let sea = CGRect(origin: .zero, size: size)
    func ink(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
      CGColor(
        red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }
    func shape(_ coords: [CGFloat], _ color: Int, _ edge: Int, _ weight: CGFloat) {
      c.beginPath()
      c.move(to: CGPoint(x: coords[0], y: coords[1]))
      for i in stride(from: 2, to: coords.count, by: 2) {
        c.addLine(to: CGPoint(x: coords[i], y: coords[i + 1]))
      }
      c.closePath()
      paint(color, edge, weight)
    }
    func paint(_ color: Int, _ edge: Int, _ weight: CGFloat) {
      c.setFillColor(ink(color))
      c.setStrokeColor(ink(edge))
      c.setLineWidth(weight)
      c.drawPath(using: .fillStroke)
    }
    c.saveGState()
    defer { c.restoreGState() }
    c.setLineJoin(.round)
    let wash = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [ink(0x187189), ink(0x102744)] as CFArray, locations: nil)!
    c.drawLinearGradient(wash, start: .zero, end: CGPoint(x: sea.maxX, y: sea.maxY), options: [])
    c.setStrokeColor(ink(0xb0fbeb, 0.14))
    c.setLineWidth(0.6)
    for i in stride(from: CGFloat(0), to: max(sea.width, sea.height), by: 16) {
      c.move(to: CGPoint(x: i, y: 0))
      c.addLine(to: CGPoint(x: i, y: sea.height))
      c.move(to: CGPoint(x: 0, y: i))
      c.addLine(to: CGPoint(x: sea.width, y: i))
    }
    c.strokePath()
    let origin = project(.zero)
    c.translateBy(x: origin.x, y: origin.y)
    c.scaleBy(x: unit, y: unit)
    if let art = ChartArt.current {
      shape(art.shore, 0x13697a, 0x278a98, 6)
      shape(art.shore, 0x429d86, 0xb0f0cf, 1.7)
      shape(art.inlet, 0x196284, 0x94e7cf, 1)
    } else {
      let grounds = CGMutablePath()
      for facility in facilities {
        grounds.addEllipse(
          in: CGRect(
            x: facility.point.x - 21, y: facility.point.y - 16, width: 42, height: 36))
      }
      let shore = grounds.normalized()
      c.addPath(shore)
      paint(0x13697a, 0x278a98, 6)
      c.addPath(shore)
      paint(0x429d86, 0xb0f0cf, 1.7)
    }
    // Split needle and ruled ticks.
    shape([12, 16, 16, 30, 12, 27, 8, 30], 0xffedbf, 0x0a3547, 0.8)
    shape([12, 16, 16, 30, 12, 27], 0xee5441, 0x0a3547, 0.5)
    for i in 0..<17 {
      c.setFillColor(ink(0xffedbf, 0.7))
      c.fill(CGRect(x: 101 + i * 3, y: 21, width: 1, height: i % 4 == 0 ? 3 : 1))
    }
    let dark = 0x122442
    let light = 0xffedbf
    let red = 0xf06148
    for (i, f) in facilities.enumerated() {
      c.saveGState()
      c.translateBy(x: f.point.x, y: f.point.y)
      c.setFillColor(ink(dark, 0.36))
      c.fillEllipse(in: CGRect(x: -9, y: 3, width: 19, height: 5))
      switch i {
      case 0:  // Tower
        shape([-6, 6, -3, -8, 3, -8, 6, 6], light, dark, 1.5)
        shape([-5, -6, -6, -10, 6, -10, 5, -6], red, dark, 1.3)
        shape([-2, 6, 0, -4, 2, 6], dark, dark, 0.6)
      case 1:  // Dome
        shape([-9, 5, -8, -2, -4, -6, 4, -6, 8, -2, 9, 5], light, dark, 1.5)
        shape([-8, 1, -3, -3, 3, -3, 8, 1], red, dark, 1)
      case 2:  // Palace
        shape([-6, 6, -6, -3, 6, -3, 6, 6], light, dark, 1.5)
        for h in [CGFloat(-3), 2] {
          shape([-9, h, 0, h - 5, 9, h, 0, h + 1], red, dark, 1.2)
        }
      case 3:  // Arena
        shape([-9, -4, 9, -4, 6, 5, -6, 5], light, dark, 1.6)
        shape([-8, -4, 0, -7, 8, -4, 0, 0], red, dark, 1.2)
      case 4:  // Factory
        shape([-7, 5, -7, -9, -4, -9, -4, -2, 2, -5, 2, -1, 8, -5, 8, 5], light, dark, 1.5)
        shape([-4, 1, 5, 1, 5, 3, -4, 3], red, dark, 0.7)
      case 5:  // Pike
        shape([-9, 4, -7, -2, -2, -5, 3, -5, 9, 0, 2, 5], red, dark, 1.6)
        shape([-5, 3, -2, -1, 2, -1, 5, 3], dark, light, 1)
      default:  // Pyramid
        shape([-10, 5, 0, -9, 10, 5], light, dark, 1.5)
        shape([0, -8, 9, 5, 0, 5], red, dark, 1)
      }
      // Keep lettering upright in the top-left drawing space.
      c.translateBy(x: 0, y: 12)
      c.scaleBy(x: 1, y: -1)
      let word = NSAttributedString(
        string: f.shortName,
        attributes: [
          NSAttributedString.Key(kCTFontAttributeName as String):
            CTFontCreateWithName("AvenirNextCondensed-Heavy" as CFString, 5.8, nil),
          NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink(0xffffff),
        ])
      let line = CTLineCreateWithAttributedString(word)
      let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      c.setFillColor(ink(dark, 0.91))
      c.fill(CGRect(x: -width / 2 - 1, y: -1, width: width + 2, height: 6.5))
      c.textMatrix = .identity
      c.textPosition = CGPoint(x: -width / 2, y: 0)
      CTLineDraw(line, c)
      c.restoreGState()
    }
  }
}
