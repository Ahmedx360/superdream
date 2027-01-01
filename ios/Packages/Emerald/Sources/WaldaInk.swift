import CoreGraphics
import Foundation

// One print for both the gift and the paper under the live box slots.
// Lay out in sheet coordinates, but keep the stamps round in wide boxes.
extension WaldaPaper {
  func draw(in rect: CGRect, on c: CGContext) {
    guard rect.width > 0, rect.height > 0 else { return }
    func color(_ rgb: UInt16) -> CGColor {
      CGColor(
        colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        components: [
          CGFloat(rgb & 31) / 31, CGFloat(rgb >> 5 & 31) / 31, CGFloat(rgb >> 10 & 31) / 31, 1,
        ])!
    }
    let base = color(ground)
    let dye = color(ink)
    let cream = CGColor(red: 1, green: 0.98, blue: 0.89, alpha: 1)
    let night = CGColor(red: 0.07, green: 0.14, blue: 0.22, alpha: 1)
    let sun = CGColor(red: 1, green: 0.8, blue: 0.31, alpha: 1)
    let coral = CGColor(red: 0.94, green: 0.29, blue: 0.29, alpha: 1)
    let mist = CGColor(red: 0.62, green: 0.75, blue: 0.8, alpha: 1)
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: rect)
    c.translateBy(x: rect.minX, y: rect.minY)
    let sx = rect.width / 180
    let sy = rect.height / 120
    c.scaleBy(x: sx, y: sy)
    c.setLineJoin(.round)
    c.setLineCap(.round)
    func band(_ paint: CGColor, _ y: CGFloat, _ height: CGFloat) {
      c.setFillColor(paint)
      c.fill(CGRect(x: 0, y: y, width: 180, height: height))
    }
    func dot(_ paint: CGColor, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
      c.setFillColor(paint)
      c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
    func path(_ paint: CGColor, _ points: [CGFloat], _ width: CGFloat = 0) {
      c.beginPath()
      c.move(to: CGPoint(x: points[0], y: points[1]))
      for i in stride(from: 2, to: points.count, by: 2) {
        c.addLine(to: CGPoint(x: points[i], y: points[i + 1]))
      }
      if width > 0 {
        c.setStrokeColor(paint)
        c.setLineWidth(width)
        c.strokePath()
      } else {
        c.setFillColor(paint)
        c.fillPath()
      }
    }
    func stamp(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat = 1) {
      c.saveGState()
      defer { c.restoreGState() }
      c.translateBy(x: x, y: y)
      let scale = min(sx, sy) * size
      c.scaleBy(x: scale / sx, y: scale / sy)
      c.rotate(by: sin(x + y) * 0.08)
      func star(_ n: Int, _ r: CGFloat, _ paint: CGColor) {
        var points = [CGFloat]()
        for i in 0..<(2 * n) {
          let a = CGFloat(i) * .pi / CGFloat(n)
          let d = i.isMultiple(of: 2) ? r : r * 0.38
          points += [sin(a) * d, -cos(a) * d]
        }
        path(paint, points)
      }
      switch icon {
      case 0:
        dot(dye, 0, -2, 5)
        dot(base, 0, -2, 3)
        path(dye, [-6, 6, -3, 2, 3, 2, 6, 6], 2)
      case 1:
        dot(dye, -3, -2, 4.4)
        dot(dye, 3, -2, 4.4)
        path(dye, [-7, -1, 0, 7, 7, -1])
      case 2: star(5, 8, dye)
      case 3:
        for i in -1...1 {
          let y = CGFloat(i * 5)
          let split: CGFloat = i == 0 ? -2 : 3
          path(dye, [-7, y, split - 2, y], 3)
          path(dye, [split + 1, y, 7, y], 3)
        }
      case 4: star(4, 8, dye)
      case 5:
        dot(cream, 0, 0, 7)
        star(9, 6, dye)
      case 6:
        dot(cream, 0, 0, 4)
        dot(dye, 0, 0, 3)
      case 7, 16, 26: break  // Blank stamps on the cartridge.
      case 8:
        for i in -3...3 {
          let y = CGFloat(i * 2)
          let w = sqrt(49 - y * y)
          path(i.isMultiple(of: 2) ? dye : cream, [-w, y, w, y], 1.2)
        }
      case 9:
        dot(dye, 0, 0, 7)
        path(cream, [-6, 0, 5, -1], 1.6)
        dot(cream, 0, 0, 3)
        dot(dye, 0, 0, 1.6)
      case 10: path(dye, [-6, 6, -6, -6, 6, -6, 6, 6, -2, 6, -2, -2, 2, -2, 2, 2], 2)
      case 11: path(dye, [-7, -5, -3, -2, 0, -7, 3, -2, 7, -5, 4, 4, 0, 7, -4, 4])
      case 12:
        star(8, 7, dye)
        dot(cream, 0, 0, 2)
      case 13: dot(dye, 0, 0, 8)
      case 14:
        dot(dye, 0, -3, 5)
        for x: CGFloat in [-2, 2] { dot(cream, x, -3, 1.3) }
        path(dye, [-6, 2, 6, 7], 2)
        path(dye, [-6, 7, 6, 2], 2)
      case 15:
        for x: CGFloat in [-4, 4] {
          dot(dye, x, -5, 2.5)
          dot(dye, x, 5, 2.5)
        }
        dot(dye, 0, 2, 5)
        dot(cream, 0, -2, 4)
        dot(dye, 0, -1, 1.4)
      case 17:
        for x: CGFloat in [-4, 4] {
          dot(dye, x, -4, 3.5)
          dot(cream, x, 4, 3.5)
        }
      case 18:
        dot(dye, 0, 0, 7)
        dot(base, 4, -4, 5)
      case 19:
        star(6, 8, dye)
        star(6, 5, cream)
      case 20:
        dot(dye, 0, 2, 5)
        path(dye, [-4, 1, -8, -7, -1, -3, 2, -3, 8, -7, 4, 1])
      case 21:
        dot(dye, 0, -2, 5)
        path(dye, [-8, 5, -5, 2, -1, 6, 3, 2, 7, 5], 2)
        dot(cream, -2, -3, 1.5)
      case 22:
        path(dye, [0, -8, 5, -3, 0, 8, -5, 3])
        dot(cream, 0, 0, 1.5)
      case 23:
        dot(dye, 0, 0, 7)
        star(4, 6, base)
      case 24:
        var spiral = [CGFloat]()
        for i in 0...32 {
          let a = CGFloat(i) * 0.36
          spiral += [cos(a) * a * 0.6, sin(a) * a * 0.6]
        }
        path(dye, spiral, 2)
      case 25: path(dye, [-6, 5, 0, -6, 6, 5, -6, 5], 2.5)
      case 27:
        dot(dye, 0, 0, 7)
        path(base, [-4, 0, 4, 0], 2)
      case 28:
        dot(dye, 0, 3, 4.5)
        for i in -1...1 { dot(dye, CGFloat(i * 5), CGFloat(abs(i) * 2 - 5), 2) }
      case 29: path(dye, [-8, 5, -3, -5, 0, 0, 4, -6, 8, 5, 3, 5, 0, 2, -3, 5])
      default: break
      }
    }
    func teeth(_ y: CGFloat, _ paint: CGColor, _ width: CGFloat) {
      for x: CGFloat in stride(from: 0, to: 180, by: 30) {
        path(paint, [x, y, x + 15, y + 11, x + 30, y], width)
      }
    }

    band(base, 0, 120)
    switch pattern {
    case 0:
      for y: CGFloat in [0, 103] {
        teeth(y, cream, 7)
        teeth(y, dye, 3)
        for x: CGFloat in [30, 90, 150] { stamp(x, y + 10) }
      }
    case 1, 3, 6, 8, 9:
      let dense = pattern >= 8
      let step: CGFloat = dense ? 18 : 36
      for row in 0..<(dense ? 7 : 4) {
        let y = 12 + CGFloat(row) * step * 0.86
        for col in 0..<(dense ? 10 : 5) {
          let x = CGFloat(col) * step + (dense ? 9 : (row.isMultiple(of: 2) ? 10 : 26))
          if pattern == 3 {
            for d: CGFloat in [-7, 0, 7] { dot(cream, x + 18 + d, y - d, 2.2) }
          }
          if pattern == 9 && !(col + row).isMultiple(of: 3) {
            dot(col.isMultiple(of: 2) ? cream : dye, x, y, 8)
          } else {
            stamp(x, y, pattern == 6 ? 0.8 : 1)
          }
        }
      }
      if pattern == 6 {
        band(night, 0, 6)
        band(cream, 114, 6)
      }
    case 2, 10, 13:
      if pattern == 2 {
        band(sun, 33, 87)
        band(cream, 31, 2)
      }
      if pattern == 13 {
        band(mist, 24, 88)
        for y: CGFloat in [38, 60, 82, 104] { band(night, y, 1) }
        dot(cream, 82, 60, 18)
        dot(coral, 82, 60, 9)
      }
      for x: CGFloat in stride(from: 10, to: 180, by: 20) {
        if pattern == 10 {
          dot(cream, x, 14, 5)
          dot(cream, x, 106, 5)
        }
        stamp(x, pattern == 10 ? 60 : 12)
      }
    case 4, 7:
      for y: CGFloat in [15, 45, 75, 105] {
        if pattern == 4 { band(cream, y - 14, 2) }
        for x: CGFloat in [14, 166] { stamp(x, y) }
      }
      if pattern == 7 {
        for x: CGFloat in stride(from: 32, to: 160, by: 18) {
          dot(cream, x, 10, 3)
          dot(cream, x, 110, 3)
        }
      }
    case 5:
      for i in 0..<12 {
        let a = CGFloat(i) * .pi / 6
        stamp(90 + 49 * cos(a), 60 + 46 * sin(a))
      }
    case 11:
      band(sun, 0, 120)
      stamp(47, 47, 2)
      for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4
        dot(base, 47 + 34 * cos(a), 47 + 34 * sin(a), 3)
      }
      for x: CGFloat in [100, 154] {
        dot(night, x, 86, 8)
        dot(cream, x - 2, 84, 3)
        dot(coral, x, 110, 11)
      }
      path(night, [123, 99, 128, 102, 132, 98], 2)
    case 12:
      path(coral, [0, 0, 175, 0, 99, 51, 0, 51])
      path(dye, [0, 120, 180, 0, 180, 120])
      path(night, [0, 120, 180, 0], 6)
      path(cream, [0, 23, 125, 23], 7)
      path(cream, [55, 98, 180, 98], 7)
    case 14:
      band(CGColor(red: 0.4, green: 0.71, blue: 0.37, alpha: 1), 0, 120)
      band(sun, 49, 71)
      teeth(4, cream, 6)
      teeth(83, night, 4)
      teeth(101, night, 4)
      for x: CGFloat in [80, 100] {
        dot(cream, x, 47, 7)
        dot(night, x, 47, 3)
      }
    default:
      band(CGColor(red: 0.35, green: 0.42, blue: 0.64, alpha: 1), 0, 109)
      path(sun, [68, 20, 81, 30, 90, 21, 100, 30, 112, 20, 100, 43, 90, 34, 80, 43])
      for x: CGFloat in [47, 133] {
        dot(cream, x, 50, 8)
        dot(night, x, 50, 3)
      }
      path(mist, [48, 74, 132, 74], 13)
      teeth(103, cream, 2)
    }
  }
}

#if canImport(UIKit)
  import UIKit

  final class WaldaSwatch: UIView {
    var paper: WaldaPaper? {
      didSet {
        guard oldValue != paper else { return }
        isHidden = paper == nil
        setNeedsDisplay()
        guard paper != nil, !UIAccessibility.isReduceMotionEnabled else { return }
        let reveal = CATransition()
        reveal.duration = 0.21
        reveal.type = .push
        reveal.subtype = .fromTop
        layer.add(reveal, forKey: "gift")
      }
    }

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      isUserInteractionEnabled = false
      backgroundColor = .clear
      contentMode = .redraw
      layer.cornerRadius = 8
      layer.borderWidth = 3
      layer.borderColor = UIColor(red: 1, green: 0.98, blue: 0.89, alpha: 1).cgColor
      clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
      if let c = UIGraphicsGetCurrentContext() { paper?.draw(in: bounds, on: c) }
    }
  }
#endif
