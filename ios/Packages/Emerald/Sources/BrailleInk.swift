import CoreGraphics
import Foundation

private func ink(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
  CGColor(
    red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: a)
}

private func wash(_ colors: CGColor...) -> CGGradient {
  CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil)!
}

struct BrailleInk {
  let page: BrailleState
  let age: UInt32

  static func back(in space: CGRect) -> CGRect {
    CGRect(x: space.minX + 6, y: space.minY + 4, width: 44, height: 44)
  }

  static func slab(_ page: BrailleState, in space: CGRect) -> CGRect {
    let w = 56 + 40 * CGFloat(page.columns)
    let h = 44 + 60 * CGFloat(page.rows)
    let k = max(0, min((space.width - 18) / w, (space.height - 82) / h, 2.6))
    return CGRect(
      x: space.midX - w * k / 2, y: space.midY + 10 - h * k / 2, width: w * k, height: h * k)
  }

  private var light: Int {
    switch page.map {
    case 0x0618: return 0xffac59
    case 0x4418: return 0xd4cdff
    case 0x4318, 0x4618: return 0x78efff
    default: return 0xffd475
    }
  }

  func draw(_ c: CGContext, bounds: CGRect, space: CGRect, reduced: Bool) {
    let time = reduced ? CGFloat.zero : CGFloat(age % 3600) / 60
    c.setFillColor(ink(0x070e19))
    c.fill(bounds)
    guard space.width > 0 && space.height > 82 else { return }
    c.saveGState()
    c.translateBy(x: space.midX, y: space.midY)
    let k = min(space.width / 600, space.height / 380)
    c.scaleBy(x: k, y: k)
    let halo = wash(ink(0x408482), ink(0x153644), ink(0x070e19))
    c.drawRadialGradient(
      halo, startCenter: .zero, startRadius: 0,
      endCenter: .zero, endRadius: 460, options: [])
    // Split basalt ribs, drawn from the distant lit faces out to the shadows.
    for side: CGFloat in [-1, 1] {
      c.saveGState()
      c.scaleBy(x: side, y: 1)
      for i in 0..<8 {
        let x = CGFloat(i) * 43 + 78
        let y = 108 + 18 * sin(x * side)
        let h = -90 - CGFloat(i) * 47 + 30 * cos(x)
        polygon(
          c, ink(0x071523, 0.52), [x, y, x + 9, h, x + 34, h - 53, x + 81, h - 18, x + 86, y + 45])
        polygon(c, ink(0x589694, 0.21), [x, y, x + 9, h, x + 34, h - 53, x + 14, h + 6])
        polygon(c, ink(0x030919, 0.5), [x + 28, y, x + 34, h + 12, x + 72, h - 18, x + 76, y + 12])
        polygon(c, ink(0x081020), [x - 39, y + 34, x + 27, y - 16, x + 100, y + 14, x + 120, 295])
      }
      c.restoreGState()
    }
    for i in 1...48 {
      let n = CGFloat(i)
      let x = 365 * sin(n * 82)
      let y = 187 * cos(n * 15) - 6 * sin(n + time)
      c.setFillColor(ink(light, 0.32 + 0.22 * sin(n * 7 + time)))
      c.fillEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
    }
    if page.rows == 0 { doorway(c, time, reduced) }
    c.restoreGState()
    guard page.rows > 0 else { return }
    let box = Self.slab(page, in: space)
    guard box.width > 0 else { return }
    c.saveGState()
    c.translateBy(x: box.minX, y: box.minY)
    let scale = box.width / (56 + 40 * CGFloat(page.columns))
    c.scaleBy(x: scale, y: scale)
    stone(c, box.width / scale, box.height / scale, time)
    c.restoreGState()
    if page.waiting {
      let b = Self.back(in: space)
      c.setFillColor(ink(0x07101a, 0.85))
      c.fillEllipse(in: b.insetBy(dx: 4, dy: 4))
      c.saveGState()
      c.translateBy(x: b.midX, y: b.midY)
      polygon(c, ink(0xfff9ea), [4, -10, -7, 0, 4, 10, 6, 7, -1, 0, 6, -7])
      c.restoreGState()
      let x = box.midX
      let y = box.maxY + 12 + 2 * sin(time * 4)
      polygon(c, ink(light), [x - 9, y, x, y + 3, x + 9, y, x, y + 8])
    }
  }

  private func polygon(_ c: CGContext, _ color: CGColor, _ points: [CGFloat]) {
    c.beginPath()
    c.move(to: CGPoint(x: points[0], y: points[1]))
    for i in stride(from: 2, to: points.count, by: 2) {
      c.addLine(to: CGPoint(x: points[i], y: points[i + 1]))
    }
    c.closePath()
    c.setFillColor(color)
    c.fillPath()
  }

  private func stone(_ c: CGContext, _ w: CGFloat, _ h: CGFloat, _ time: CGFloat) {
    let outline: [CGFloat] = [
      0, 15, 12, 2, w * 0.61, 0, w - 12, 3, w, 13, w - 2, h - 11,
      w - 15, h, w * 0.33, h - 1, 9, h - 3, 1, h - 15,
    ]
    c.saveGState()
    c.translateBy(x: 0, y: 6)
    c.setShadow(offset: .zero, blur: 14, color: ink(0x030813))
    polygon(c, ink(0x101a22), outline)
    c.restoreGState()
    polygon(c, ink(0xa9bab0), outline)
    polygon(
      c, ink(0x425962),
      [
        2, 16, 13, 5, w - 14, 5, w - 3, 14, w - 3, h - 12, w - 15, h - 2,
        10, h - 4, 2, h - 16,
      ])
    c.saveGState()
    c.addPath(
      CGPath(
        roundedRect: CGRect(x: 7, y: 8, width: w - 15, height: h - 17),
        cornerWidth: 9, cornerHeight: 9, transform: nil))
    c.clip()
    let patina = wash(ink(0x304953), ink(0x142737), ink(0x101c29))
    c.drawLinearGradient(
      patina, start: .zero, end: CGPoint(x: w * 0.22, y: h),
      options: .drawsAfterEndLocation)
    for i in 1...140 {
      let n = CGFloat(i)
      let x = w * (0.5 + 0.5 * sin(575 * n))
      let y = h * (0.5 + 0.5 * cos(93 * n))
      polygon(c, ink(0xb5d7cb, 0.07), [x, y, x + 13, y - 1, x + 3, y + 1])
    }
    c.restoreGState()
    for x in [CGFloat(16), w - 16] {
      for y in [CGFloat(17), h - 18] {
        polygon(c, ink(light, 0.75), [x - 3, y, x, y - 4, x + 3, y, x, y + 4])
      }
    }
    let bead = wash(
      ink(0xfffbe3), ink(light), ink(light == 0x78efff ? 0x3182a1 : 0xb47a42), ink(0x493440))
    withUnsafeBytes(of: page.cells) { bytes in
      for i in 0..<(Int(page.rows) * Int(page.columns)) where bytes[i] != 0 {
        let x = 48 + CGFloat(i % Int(page.columns)) * 40
        let y = 52 + CGFloat(i / Int(page.columns)) * 60
        for bit in 0..<6 {
          let p = CGPoint(x: x + (bit < 3 ? -8 : 8), y: y + CGFloat(bit % 3 - 1) * 16)
          let raised = bytes[i] & (1 << bit) != 0
          let r: CGFloat = raised ? 6.6 : 3.4
          let ring = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
          c.setFillColor(ink(raised ? 0x060d17 : 0x50626a))
          c.fillEllipse(in: ring.offsetBy(dx: raised ? 1 : 0, dy: raised ? 3 : 1))
          c.setFillColor(ink(0x0b1926))
          c.fillEllipse(in: ring)
          if raised {
            let sun = CGPoint(x: p.x - 2 + sin(time * 1.6 + x / 95), y: p.y - 3)
            c.saveGState()
            c.addEllipse(in: ring)
            c.clip()
            c.drawRadialGradient(
              bead, startCenter: sun, startRadius: 1,
              endCenter: p, endRadius: r, options: .drawsBeforeStartLocation)
            c.restoreGState()
          }
        }
      }
    }
  }

  private func doorway(_ c: CGContext, _ t: CGFloat, _ reduced: Bool) {
    let chamber = page.map == 0x4818
    let shake: CGFloat = page.shaking && !reduced ? 3 : 0
    c.translateBy(x: shake * sin(83 * t), y: shake * cos(119 * t))
    let spread = reduced ? 1 : min(1, CGFloat(age) / 18)
    let gap: CGFloat = page.opening ? 4 + 79 * spread : 0
    let power: CGFloat = page.opening || page.shaking ? 1.0 : 0.36
    let aura = wash(ink(light, power), ink(light, 0))
    c.drawRadialGradient(
      aura, startCenter: .zero, startRadius: 0,
      endCenter: .zero, endRadius: 240 + 12 * sin(6 * t), options: [])
    polygon(c, ink(0x040c19), [-112, 119, -112, -83, -62, -134, 61, -134, 112, -83, 112, 119])
    for side: CGFloat in [-1, 1] {
      c.saveGState()
      c.scaleBy(x: side, y: 1)
      polygon(c, ink(0x688888), [113, 119, 113, -84, 58, -135, 80, -153, 144, -92, 150, 119])
      polygon(c, ink(0x273c47), [118, 119, 117, -84, 145, -92, 150, 119])
      for y in stride(from: CGFloat(-64), through: 115, by: 39) {
        polygon(c, ink(0x0e1e32), [116, y, 150, y + 2, 150, y + 6])
      }
      c.translateBy(x: gap, y: 0)
      polygon(c, ink(0x182c38), [0, -128, 59, -128, 109, -80, 109, 118, 0, 118])
      polygon(c, ink(0x2e4751), [0, -128, 59, -128, 109, -80, 78, 81, 0, 118])
      polygon(c, ink(light, power), [0, -128, 3, -49, 1, 118, 0, 118])
      polygon(c, ink(0x091422), [0, -88, 79, -5, 0, 78, 0, 70, 70, -5, 0, -80])
      polygon(c, ink(light, power), [0, -80, 70, -5, 0, 70, 0, 66, 66, -5, 0, -76])
      c.restoreGState()
    }
    for i in 0..<(chamber ? 3 : 1) {
      let x = chamber ? CGFloat(i - 1) * 35 : 0
      let y: CGFloat = chamber ? -5 : -6
      if !page.opening {
        polygon(c, ink(0x08131f), [x - 16, y, x, y - 21, x + 16, y, x, y + 21])
        if !chamber || i < page.seals {
          polygon(
            c, ink(light, power + (chamber ? 0.64 : 0)),
            [x - 10, y, x, y - 15, x + 10, y, x, y + 15])
        }
      }
    }
    if page.opening {
      // Reflected edges recede into the exposed stairwell.
      for i in 0..<7 {
        let n = CGFloat(i)
        let y = 113 - n * 7
        let w = gap * (0.94 - n * 0.09)
        polygon(c, ink(light, (7 - n) * 0.055), [-w, y, w, y, w - 4, y - 3, -w + 4, y - 3])
      }
    } else if page.shaking && !chamber {
      let progress = reduced ? 0.5 : CGFloat(page.scroll) / 1376
      let reach = 22 + 134 * sin(.pi * progress)
      c.saveGState()
      c.translateBy(x: 0, y: -5)
      for i in 0..<18 {
        let n = CGFloat(i)
        c.rotate(by: .pi / 9)
        let length = reach * (0.78 + 0.22 * cos(n * 3))
        switch page.map {
        case 0x4418:  // Flash
          polygon(c, ink(0xfff8ee, 0.88), [11, 0, 23, 3, length, 0, 23, -3])
        case 0x0618:  // Rock Smash
          polygon(c, ink(0x101926), [12, 1, 34, -5, 45, 3, length, -4, 43, 7, 32, -1])
          polygon(c, ink(light), [length, -4, length + 7, 0, length + 3, 5, length - 2, 1])
        default:  // Dig
          let x = 16 + n * 6
          c.setStrokeColor(ink(light, 0.55))
          c.setLineWidth(3)
          c.addArc(
            center: .zero, radius: x, startAngle: progress * 8,
            endAngle: progress * 8 + 1.3, clockwise: false)
          c.strokePath()
        }
      }
      c.restoreGState()
    }
    for i in 0..<18 {
      let y = CGFloat(122 + i * 3)
      let x = 170 * sin(y)
      polygon(c, ink(light, 0.24), [x - 37, y, x + 47, y - 1, x + 5, y + 2])
    }
  }
}
