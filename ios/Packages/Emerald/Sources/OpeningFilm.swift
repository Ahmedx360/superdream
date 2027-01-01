import CoreGraphics
import Foundation

// Borrow the opening painter without exposing its private layout or session.
protocol OpeningFilm {
  var c: CGContext { get }
  var s: OpeningState { get }
  var r: CGRect { get }
  var bounds: CGRect { get }
  var time: CGFloat { get }
  func grove()
  func dew(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ t: CGFloat)
  func titleCreature()
  func trainer(_ girl: Bool, _ blink: Bool)
  func paint(_ cel: OpeningArt.Cel)
  func blend(_ rect: CGRect, _ colors: [Int])
  func wash(_ color: Int, _ opacity: CGFloat)
  func glint(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Int)
  func poly(_ color: Int, _ p: [CGFloat], _ edge: CGFloat, alpha: CGFloat)
  func oval(
    _ color: Int, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
    _ edge: CGFloat, alpha: CGFloat)
  func place(
    _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, mirror: Bool,
    angle: CGFloat, _ body: () -> Void)
}

private let pearl = 0xfff8db
private let sun = 0xffd374

extension OpeningFilm {
  func film() {
    let unit = min(r.width / 360, r.height / 324)
    guard unit > 0 else { return }
    let p = CGFloat(s.camera)
    let w = max(r.midX, bounds.maxX - r.midX) / unit
    let h = max(r.midY, bounds.maxY - r.midY) / unit
    let rise = p * p * (3 - 2 * p)
    if s.shot == FilmPool || s.shot == FilmAscent {
      grove()
    }
    place(r.midX, r.midY, unit, mirror: false, angle: 0) {
      switch s.shot {
      case FilmPool:
        withUnsafeBytes(of: s.rain) { bytes in
          for (i, sample) in bytes.bindMemory(to: Float.self).enumerated() where sample != 0 {
            let x: CGFloat = i < 3 ? -110 : 114
            let y: CGFloat = i < 3 ? 104 : 136
            if sample < 0 {
              let top = y + (CGFloat(sample) + (i < 3 ? 48 : 32)) * 1.65
              dew(x, top, 6, time)
            } else {
              ring(x, y, CGFloat(sample) * 57, 0.19, 0.85, 1 - CGFloat(sample) * 0.7)
            }
          }
        }
      case FilmAscent:
        // The near bank sinks away faster than the distant peaks appear.
        c.setAlpha(rise)
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        valley(w, 110 * (1 - rise), 0)
        c.endTransparencyLayer()
      case FilmTrail:
        valley(w, 0, p)
        trail(w, h, p)
      case FilmToken:
        blend(CGRect(x: 0, y: -180, width: 1, height: 350), [0xfffae6, 0xef985c, 0x812940])
        ring(0, 0, 32 + 370 * p, 1, 2, 0.7)
        place(0, 0, 0.6 + 18 * p * p, mirror: false, angle: -2.4 + p * 2.2) { paint(.token) }
      case FilmEarth, FilmSea:
        elements(w, h, p, s.shot == FilmSea)
      default:
        eclipse(w, h, p)
      }
    }
    if s.shot == FilmReveal { wash(0xfffae6, pow(p, 6)) }
    if s.flash > 0 { wash(0xfffae6, CGFloat(s.flash)) }
  }

  private func dot(
    _ color: Int, _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat,
    _ opacity: CGFloat = 1
  ) {
    oval(color, x, y, a, b, 0, alpha: opacity)
  }

  private func ring(
    _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ squash: CGFloat,
    _ line: CGFloat, _ opacity: CGFloat
  ) {
    c.setStrokeColor(red: 1, green: 0.95, blue: 0.7, alpha: opacity)
    c.setLineWidth(line)
    let dy = radius * squash
    c.strokeEllipse(in: CGRect(x: x - radius, y: y - dy, width: radius * 2, height: dy * 2))
  }

  private func valley(_ w: CGFloat, _ y: CGFloat, _ pan: CGFloat) {
    blend(
      CGRect(x: 0, y: y - 210, width: 1, height: 355),
      [0x164477, 0x50b6bc, 0xffdb98, 0xf28a63, 0x12605d])
    let x = -56 + pan * 105
    for i in 1...5 {
      let d = CGFloat(i) * 20
      dot(sun, x, y - 91, d, d, 0.09)
    }
    dot(pearl, x, y - 91, 34, 34)
    for i in 0..<17 {
      let k = CGFloat(i)
      let a = w * sin(k * 5) + 12 * cos(time * 0.24 + k) + 45 * pan
      let b = y - 66 - 79 * cos(k * 7)
      dot(pearl, a, b, 22 + 19 * sin(k), 1.8, 0.55)
      dot(pearl, a + 25, b + 4, 16, 0.8, 0.5)
    }
    for layer in 0...2 {
      let l = CGFloat(layer)
      let color = [0x858599, 0x396883, 0x155263][layer]
      let stride: CGFloat = 105
      let count = Int(ceil(w / stride)) + 3
      for i in -count...count {
        let k = CGFloat(i)
        let a = k * stride + 40 * l + pan * (34 + 62 * l)
        let b = y * (1 + l * 0.4) - 38 + 45 * l + 21 * sin(k * 4 + l)
        poly(
          color,
          [
            a - 118, b + 107, a - 31, b + 29, a, b, a + 25, b + 24, a + 43, b + 31,
            a + 124, b + 112, a + 124, 600, a - 118, 600,
          ], 0, alpha: 1)
        poly(
          0x102943,
          [
            a, b, a + 25, b + 24, a + 43, b + 31, a + 95, b + 87, a + 9, b + 39,
            a + 16, b + 36,
          ], 0, alpha: 0.24)
        if layer == 0 {
          poly(
            pearl,
            [a - 31, b + 29, a, b, a + 25, b + 24, a + 3, b + 13, a + 4, b + 19, a - 6, b + 14],
            0, alpha: 0.86)
        }
      }
    }
    for i in 0...5 {
      let k = CGFloat(i)
      let a = 76 + 26 * sin(k * 4) - 25 * pan + 38 * sin(time * 0.41)
      let b = y - 84 + k * 7 + 10 * cos(time + k)
      let flap = 5 * sin(time * 4 + k)
      poly(0x13374b, [a - 8, b - flap, a, b, a + 8, b - flap, a, b + 2], 0, alpha: 0.85)
    }
  }

  private func trail(_ w: CGFloat, _ h: CGFloat, _ p: CGFloat) {
    // Track the two independent sprites. The runner doubles back after
    // the camera has stopped, while the explorer coasts out of the shot.
    let rider = (CGFloat(s.riderX) - 120) * 1.78
    let runner = (CGFloat(s.runnerX) - 120) * 1.35
    // Slender windmills move with the foothills, behind the travelling party.
    for i in -4...3 {
      let k = CGFloat(i)
      let x = 165 * k + p * 246 - 80
      let y = 12 + 13 * cos(k * 4)
      poly(0xfbe1af, [x - 2, y, x + 2, y, x + 6, 96, x - 6, 96], 0, alpha: 0.93)
      for blade in 0..<3 {
        let a = CGFloat(blade) * .pi * 2 / 3 + time * 0.68 + k
        place(x, y, 1, mirror: false, angle: a) {
          poly(pearl, [0, 0, 6, -4, 37, -1, 14, 1], 0, alpha: 0.94)
        }
      }
      dot(0xda6142, x, y, 3, 3)
    }
    let beat = time * 6
    let zoom = 0.77 + 0.28 * sin(p * .pi)
    place(rider, 103 - 213 * zoom + 3 * sin(beat), zoom, mirror: false, angle: -0.075) {
      trainer(false, sin(time * 2.1) > 0.995)
    }
    poly(0x197569, [-w, 91, w, 68, w, h, -w, h], 0, alpha: 1)
    for layer in 0...1 {
      if layer == 1 {
        let jump = abs(sin(beat))
        dot(0x062736, runner, 117, 31 - jump * 7, 5, 0.54)
        place(runner, 87 - jump * 37, 0.81, mirror: false, angle: 0.13 * cos(beat)) {
          paint(.companion)
        }
      }
      let l = CGFloat(layer)
      let shift = (p * (710 + l * 540)).truncatingRemainder(dividingBy: 180)
      let count = Int(w / 9) + 22
      for i in -count...count {
        let k = CGFloat((i % 20 + 20) % 20)
        let x = CGFloat(i) * 9 + shift
        let y = 88 + l * 57 + 10 * sin(k * 5) + 5 * cos(k + time)
        let a = 19 + 7 * sin(time * 2 + k)
        let color = layer == 0 ? 0x39af7a : 0x083949
        poly(
          color,
          [
            x - 10, h + 24, x, y + 11, x + a, y - 13, x + 10, y + 4, x + 28, y - 2,
            x + 15, y + 14, x + 15, h + 24,
          ], 0, alpha: 1)
        if i.isMultiple(of: 4) { dot(sun, x + a, y - 12, 3.8, 2) }
      }
    }
  }

  // Two echoes of the pool, first in hot fractured rock, then underwater.
  private func elements(_ w: CGFloat, _ h: CGFloat, _ p: CGFloat, _ sea: Bool) {
    let top = sea ? 0x49dfce : 0xffce67
    let mid = sea ? 0x116398 : 0xd63540
    let deep = sea ? 0x081634 : 0x351431
    blend(CGRect(x: 0, y: -h, width: 1, height: h * 1.8), [top, mid, deep])
    let motion = sea ? (1 - cos(p * 2 * .pi)) / 2 : p
    let y = sea ? -52 + 113 * motion : 98 - 155 * motion
    for i in 0..<9 {
      let x = CGFloat(i - 4) * 66
      poly(pearl, [x, -h, x + 34, -h, x * 1.9 - 54, h, x * 1.9 - 144, h], 0, alpha: 0.052)
      ring(0, y, 20 + 36 * CGFloat(i) + 42 * motion, 0.82, 1, 0.27)
    }
    dot(deep, 0, y, 68, 68, 0.76)
    ring(0, y, 68, 1, 2, 0.9)
    place(0, y, 2.55, mirror: false, angle: 0.26 * sin(time * 3)) { paint(.token) }
    for side in [-1, 1] {
      place(0, 0, 1, mirror: side < 0, angle: 0) {
        for i in 0..<13 {
          let k = CGFloat(i)
          let x = 84 + (w - 74) * (0.5 + 0.49 * cos(k * 17))
          let b = h * (0.31 + 0.65 * sin(k * 2.8 + CGFloat(side))) + y * 0.27
          poly(
            deep, [x, b, x + 18, b - 29, x + 42, b + 7, x + 72, h + 50, x - 32, h + 50], 0,
            alpha: 0.84)
          poly(top, [x, b, x + 18, b - 29, x + 9, b, x - 20, b + 97], 0, alpha: 0.52)
        }
      }
    }
    for i in 0..<65 {
      let k = CGFloat(i)
      let x = w * sin(k * 18) + 8 * sin(time * 2 + k)
      let b = (k * 117 + time * (54 + 26 * sin(k))).truncatingRemainder(dividingBy: 2 * h)
      let d = 3.5 + 2.8 * cos(k * 7)
      if sea {
        ring(x, h - b, d, 1, 0.8, 0.55)
        dot(pearl, x - d * 0.38, h - b - d * 0.48, d * 0.24, d * 0.2, 0.85)
      } else {
        glint(x, h - b, d, sun)
      }
    }
  }

  private func eclipse(_ w: CGFloat, _ h: CGFloat, _ p: CGFloat) {
    let reveal = s.shot == FilmReveal
    let storm = s.shot == FilmStorm
    let dark = reveal ? 1 - p : storm ? 1 : p
    blend(
      CGRect(x: 0, y: -h, width: 1, height: h * 2),
      [0x081637, 0x226c97, 0x84ebce, 0xffc079])
    poly(0x030824, [-w, -h, w, -h, w, h, -w, h], 0, alpha: dark * 0.92)
    let y = reveal ? -26 - 61 * p : -26
    for i in 1...6 {
      let d = 24 + CGFloat(i) * 16
      dot(0x6dffdf, 0, y, d, d, 0.055)
    }
    dot(pearl, 0, y, 39, 39)
    c.saveGState()
    c.addEllipse(in: CGRect(x: -39, y: y - 39, width: 78, height: 78))
    c.clip()
    dot(0x0d1d39, (dark - 1) * 81, y, 38, 38)
    c.restoreGState()
    ring(0, y, 41 + 5 * sin(time), 1, 1.2, 0.55)
    if storm {
      for i in 0..<3 {
        let a = p * 8 + CGFloat(i) * 2.094
        let d = 167 - 124 * p
        glint(cos(a) * d, y + sin(a) * d, 4 + 11 * p, sun)
      }
    }
    if reveal {
      let zoom = 0.33 + 0.63 * (1 - pow(1 - p, 3))
      place(
        -12, y - 94 * zoom + 6 * sin(time * 2), zoom, mirror: false,
        angle: -0.42 * (1 - p)
      ) { titleCreature() }
    }
    for layer in 0...2 {
      let l = CGFloat(layer)
      let color = [0x307091, 0x174065, 0x0a203d][layer]
      for side in [-1, 1] {
        let edge = (storm ? 34 : reveal ? 34 + 126 * p : 150 - 116 * p)
        let n = Int(w / 40) + 3
        for i in 0...n {
          let k = CGFloat(i)
          let x = (edge + 40 * k + l * 26 + 8 * cos(time + k)) * CGFloat(side)
          let b = 80 + 36 * l - k * 38 + 11 * sin(k * 4 + time + CGFloat(side))
          let d = 41 + 17 * sin(k * 6.7 + l)
          // Overlap scallops along a diagonal bank, leaving the centre open.
          let base = x + CGFloat(side) * 66
          poly(color, [x, b, base, b - 8, base, h + 60, x, h + 60], 0, alpha: 1)
          dot(0x91eddc, x, b, d, d, 0.78)
          dot(color, x, b + 3, d + 1, d)
          dot(color, x - CGFloat(side) * d * 0.48, b + d * 0.72, d * 0.65, d * 0.67)
        }
      }
    }
    for i in 0..<39 {
      let k = CGFloat(i)
      glint(
        w * sin(k * 14), h * cos(k * 9) + 9 * sin(time + k),
        2.4 + 2.3 * sin(time * 2 + k), pearl)
    }
  }
}
