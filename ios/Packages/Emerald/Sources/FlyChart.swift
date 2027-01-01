import CoreGraphics
import Foundation

// Longitude and latitude here are the cartridge's 28x15 map cells. The
// chart lives in that same space, so panning or scaling the print can never
// send a hit to a different town.
struct FlyChart {
  typealias P = CGPoint
  static let size = CGSize(width: 30, height: 17)
  static let inset = CGPoint(x: 1.5, y: 1.5)
  let c: CGContext
  let unit: CGFloat
  private var seed: UInt32 = 575
  init(_ context: CGContext, size: CGSize) {
    c = context
    unit = size.width / Self.size.width
  }

  mutating func printMap(_ pins: [FlyMap.Pin], sections: [UInt8], mask: Int) {
    c.saveGState()
    defer { c.restoreGState() }
    c.scaleBy(x: unit, y: unit)
    c.translateBy(x: Self.inset.x, y: Self.inset.y)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    gradient(0x114564, 0x206584, from: P(x: 20, y: 14), to: P(x: 11, y: 0))
    let sea = CGRect(x: -1.5, y: -1.5, width: 30, height: 17)
    for n in -1...28 {
      line([CGFloat(n), -1.5, CGFloat(n), 15.5], 0xb4e8e1, 0.02, 0.14)
    }
    for n in -1...15 { line([-1.5, CGFloat(n), 28.5, CGFloat(n)], 0xb4e8e1, 0.02, 0.14) }
    for _ in 0..<260 {
      let x = random() * 30 - 1.5
      let y = random() * 17 - 1.5
      line([x, y, x + random() * 0.28 + 0.06, y], 0xb6f9f1, 0.046, 0.15 + 0.3 * random())
    }
    compass(at: P(x: 25.8, y: 0.85))
    let art = ChartArt.current
    if let art {
      mainland(art)
    } else {
      survey(pins, sections)
    }
    trails(sections, art, pins)
    for pin in pins { port(pin) }
    stroke(
      CGPath(
        roundedRect: sea.insetBy(dx: 0.12, dy: 0.12), cornerWidth: 0.65, cornerHeight: 0.65,
        transform: nil), 0xb2e0d6, 0.044, 0.49)
    func port(_ pin: FlyMap.Pin) {
      let p = pin.center
      let open = pin.open(mask)
      let width = CGFloat(pin.width - 1)
      let height = CGFloat(pin.height - 1)
      let radius: CGFloat = open ? 0.41 : 0.31
      let r = CGRect(
        x: p.x - width / 2 - radius, y: p.y - height / 2 - radius, width: width + 2 * radius,
        height: height + 2 * radius)
      let path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
      c.saveGState()
      c.translateBy(x: 0, y: 0.14)
      stroke(path, 0x092942, 0.24, 0.48)
      c.restoreGState()
      stroke(path, 0x102639, 0.22)
      fill(path, open ? 0xcc2544 : 0x25415b)
      stroke(path, open ? 0xfff9d4 : 0xa3c6c3, 0.12)
      if open {
        oval(p.x - 0.045, p.y - 0.04, 0.18, 0.18, 0xffb05f)
        oval(p.x - 0.09, p.y - 0.10, 0.123, 0.123, 0xfff9cd)
      } else {
        line([p.x - 0.1, p.y, p.x + 0.1, p.y], 0xacc4c8, 0.078)
      }
    }
  }
  private mutating func random() -> CGFloat {
    seed = 1_664_525 &* seed &+ 1_013_904_223
    return CGFloat(seed >> 8) / 16_777_216
  }
  private func ink(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(
      red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: a)
  }
  private func gradient(_ a: Int, _ b: Int, from: P, to: P) {
    if let g = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [ink(a), ink(b)] as CFArray,
      locations: nil)
    {
      c.drawLinearGradient(
        g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
  }
  private func path(_ points: [CGFloat], closed: Bool = false) -> CGPath {
    let p = CGMutablePath()
    for i in stride(from: 0, to: points.count, by: 2) {
      let q = P(x: points[i], y: points[i + 1])
      if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
    }
    if closed { p.closeSubpath() }
    return p
  }
  private func stroke(_ p: CGPath, _ color: Int, _ width: CGFloat, _ a: CGFloat = 1) {
    c.setStrokeColor(ink(color, a))
    c.setLineWidth(width)
    c.addPath(p)
    c.strokePath()
  }
  private func line(_ points: [CGFloat], _ color: Int, _ width: CGFloat, _ a: CGFloat = 1) {
    stroke(path(points), color, width, a)
  }
  private func fill(_ p: CGPath, _ color: Int, _ a: CGFloat = 1) {
    c.setFillColor(ink(color, a))
    c.addPath(p)
    c.fillPath()
  }
  private func oval(
    _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Int, _ a: CGFloat = 1
  ) {
    c.setFillColor(ink(color, a))
    c.fillEllipse(in: CGRect(x: x - w, y: y - h, width: 2 * w, height: 2 * h))
  }
  private func compass(at p: P) {
    c.saveGState()
    c.translateBy(x: p.x, y: p.y)
    for index in 0..<8 {
      let d: CGFloat = index == 0 ? 1.4 : (index % 2 == 0 ? 1.2 : 0.79)
      fill(path([0, 0, -0.19, -0.19, 0, -d], closed: true), 0xfce8a7, 0.8)
      fill(path([0, 0, 0.19, -0.19, 0, -d], closed: true), 0x7ec6c5, 0.8)
      c.rotate(by: .pi / 4)
    }
    for r: CGFloat in [0.87, 0.96] {
      stroke(
        CGPath(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r), transform: nil),
        0xfff3c1, 0.04, 0.48)
    }
    oval(0, 0, 0.15, 0.15, 0xfff1b9)
    c.restoreGState()
  }
  private mutating func coast(_ points: [CGFloat]) -> CGPath {
    let p = CGMutablePath()
    var prev = P(x: points[points.count - 2], y: points[points.count - 1])
    p.move(to: prev)
    for i in stride(from: 0, to: points.count, by: 2) {
      let q = P(x: points[i], y: points[i + 1])
      let dx = q.x - prev.x
      let dy = q.y - prev.y
      let n = 1 + Int(hypot(dx, dy) * 5)
      for j in 1..<n {
        let t = CGFloat(j) / CGFloat(n)
        let s = (random() - 0.5) / CGFloat(n)
        p.addLine(to: P(x: prev.x + t * dx - s * dy, y: prev.y + t * dy + s * dx))
      }
      p.addLine(to: q)
      prev = q
    }
    p.closeSubpath()
    return p
  }
  private mutating func island(_ p: CGPath, terrain: ChartArt? = nil) {
    stroke(p, 0x34c2c7, 1.40, 0.17)
    stroke(p, 0x7df4dd, 0.92, 0.18)
    stroke(p, 0xc0ffff, 0.68, 0.48)
    stroke(p, 0x47bfc0, 0.59)
    stroke(p, 0xeafad2, 0.33)
    stroke(p, 0xe9c582, 0.19)
    let r = p.boundingBoxOfPath
    c.saveGState()
    c.addPath(p)
    c.clip()
    gradient(0x3e936e, 0x7aba6e, from: P(x: r.maxX, y: r.maxY), to: P(x: r.minX, y: r.minY))
    for _ in 0..<Int(r.width * r.height * 2) {
      oval(
        r.minX + random() * r.width, r.minY + random() * r.height, random() * 1.4, random() * 0.96,
        random() > 0.4 ? 0xe0df60 : 0x0d6b5d, 0.14)
    }
    stroke(p, 0xaed171, 0.61, 0.35)
    stroke(p, 0xe4d788, 0.19, 0.72)
    if let terrain {
      for grove in terrain.woods {
        let (x, y, r) = (grove[0], grove[1], grove[2])
        for _ in 0..<Int(r * 23) {
          let a = random() * 6.283
          let b = sqrt(random()) * r
          let tx = x + cos(a) * b
          let ty = y + sin(a) * b
          let d = random() * 0.13 + 0.11
          oval(tx, ty, d, d * 1.1, 0x146450, 0.82)
          oval(tx - 0.018, ty - 0.05, d * 0.86, d * 0.8, random() < 0.48 ? 0x599f58 : 0x3f965d)
          oval(tx - 0.036, ty - 0.09, d * 0.51, d * 0.36, 0xc3d970, 0.6)
        }
      }
      relief(terrain)
    }
    c.restoreGState()
  }
  // The navigation grid supplies land even when the optional survey is absent.
  private mutating func survey(_ pins: [FlyMap.Pin], _ sections: [UInt8]) {
    let land = CGMutablePath()
    func bank(_ center: P, _ width: CGFloat, _ height: CGFloat) {
      land.addEllipse(
        in: CGRect(
          x: center.x - width, y: center.y - height, width: width * 2, height: height * 2))
    }
    if sections.count == 420 {
      for i in sections.indices where sections[i] < 50 && !sea(sections[i]) {
        bank(P(x: i % 28, y: i / 28), 0.84 + random() * 0.55, 0.82 + random() * 0.48)
      }
    }
    for pin in pins {
      bank(pin.center, CGFloat(pin.width) / 2 + 0.66, CGFloat(pin.height) / 2 + 0.58)
    }
    if !land.isEmpty { island(land.normalized()) }
  }

  private mutating func mainland(_ art: ChartArt) {
    let main = coast(art.mainland)
    island(main, terrain: art)
    for points in art.islands {
      let outline = coast(points)
      island(outline)
    }
    for reef in art.reefs {
      let (x, y, w, h) = (reef[0], reef[1], reef[2], reef[3])
      var a = [CGFloat]()
      for j in 0..<13 {
        let angle = CGFloat(j) * 2 * CGFloat.pi / 13
        let r = 0.88 + random() * 0.3
        a += [x + w * cos(angle) * r, y + h * sin(angle) * r]
      }
      let outline = coast(a)
      island(outline)
    }
    let rim = art.lagoon[0]
    let water = art.lagoon[1]
    oval(rim[0], rim[1], rim[2], rim[3], 0xf9eaac)
    oval(water[0], water[1], water[2], water[3], 0x2089ab)
  }
  private func relief(_ art: ChartArt) {
    for peak in art.peaks {
      let (x, y, d) = (peak[0], peak[1], peak[2])
      c.saveGState()
      c.translateBy(x: x, y: y)
      c.scaleBy(x: d, y: d)
      let base = path(
        [
          -1, 0, -0.68, -0.24, -0.47, -0.26, -0.12, -0.97, 0.09, -1, 0.42, -0.36, 0.62, -0.31, 1, 0,
          0.35, -0.09, 0.22, 0.06, -0.17, -0.04, -0.5, 0.07,
        ], closed: true)
      fill(base, 0xd4b462)
      fill(
        path(
          [
            -1, 0, -0.71, -0.23, -0.48, -0.24, -0.12, -0.97, 0.08, -1, -0.19, -0.49, -0.12, -0.37,
            -0.49, -0.26, -0.5, -0.16,
          ], closed: true), 0xf7dca3)
      fill(
        path(
          [
            0.09, -1, 0.42, -0.36, 0.62, -0.31, 1, 0, 0.35, -0.09, 0.22, 0.06, 0.01, -0.36, 0.11,
            -0.43, -0.02, -0.52,
          ], closed: true), 0x866448, 0.86)
      stroke(base, 0x375742, 0.041, 0.63)
      if d > 1 {
        oval(0, -0.98, 0.17, 0.061, 0x8b3827)
        oval(0, -0.966, 0.105, 0.039, 0xff974b)
        for j in 0...5 {
          let t = CGFloat(j) / 5
          oval(
            0.31 * t, -1.13 - t * 0.49, 0.16 + 0.12 * t, 0.111 + 0.08 * t, 0xfffae3, 0.6 - 0.34 * t)
        }
      } else {
        fill(
          path(
            [
              -0.28, -0.66, -0.12, -0.97, 0.09, -1, 0.26, -0.68, 0.08, -0.76, 0.03, -0.67, -0.03,
              -0.78,
            ], closed: true), 0xfaf3ba, 0.89)
      }
      c.restoreGState()
    }
  }
  private func sea(_ id: UInt8) -> Bool { (20...24).contains(id) || (39...49).contains(id) }

  private func trails(_ g: [UInt8], _ art: ChartArt?, _ pins: [FlyMap.Pin]) {
    guard g.count == 420 else { return }
    let roads = CGMutablePath()
    let shipping = CGMutablePath()
    func broad(_ i: Int) -> Bool { (39...43).contains(g[i]) }
    func edge(_ a: Int, _ b: Int) {
      let x = a % 28
      let y = a / 28
      guard g[a] < 50, g[b] < 50 else { return }
      let offshore = art.map { x >= $0.seaColumn } ?? false
      let overWater = sea(g[a]) || sea(g[b]) || offshore
      if let art, offshore, y < art.laneRows {
        let horizontal = b - a == 1
        let lanes = horizontal ? art.horizontal : art.vertical
        let (fixed, start) = horizontal ? (y, x) : (x, y)
        guard lanes.contains(where: { $0[0] == fixed && ($0[1]...$0[2]).contains(start) })
        else { return }
      }
      // Without authored lanes, cross broad water along its top edge and
      // run north/south through ports. Keep narrow routes intact.
      if art == nil, broad(a) || broad(b) {
        if b - a == 1 {
          if y > 0 && g[a - 28] < 50 && g[b - 28] < 50 {
            // Continue across a row where the channel widens to meet a port.
            var end = b
            while end % 28 < 27 && broad(end) && broad(end + 1) { end += 1 }
            if !broad(a) || !broad(b) || g[end - 28] < 50 { return }
          }
        } else {
          if b < 392 && g[b + 28] >= 50 && broad(b) { return }
          guard
            pins.contains(where: { pin in
              pin.x == x && (1..<15).contains(pin.y) && broad((pin.y - 1) * 28 + x)
            })
          else { return }
        }
      }
      let trail = overWater ? shipping : roads
      trail.move(to: P(x: x, y: y))
      trail.addLine(to: P(x: b % 28, y: b / 28))
    }
    for i in g.indices {
      if i % 28 < 27 { edge(i, i + 1) }
      if i < 392 { edge(i, i + 28) }
      if g[i] == 57, let spur = art?.spur {
        line(spur, 0xffefbe, 0.09, 0.86)
        oval(spur[2], spur[3], 0.16, 0.16, 0xffefbe)
      }
      if (39...43).contains(g[i]) {
        oval(CGFloat(i % 28), CGFloat(i / 28), 0.06, 0.06, 0xaddaec, 0.62)
      }
    }
    stroke(roads, 0x744521, 0.43, 0.65)
    stroke(roads, 0xe79442, 0.32)
    stroke(roads, 0xffe8a7, 0.154)
    stroke(shipping, 0x154969, 0.37, 0.71)
    stroke(shipping, 0x43bfd5, 0.23, 0.8)
    c.saveGState()
    c.setLineDash(phase: 0, lengths: [0.14, 0.19])
    stroke(shipping, 0xe4fcfc, 0.10, 0.93)
    c.restoreGState()
  }
}
