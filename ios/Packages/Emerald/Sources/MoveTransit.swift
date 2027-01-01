import simd

extension BattleBeat {
  var transitForce: Float {
    switch move {
    case .teleport: return timeline.envelope(.announce, 40, 71, 82, 137)
    case .minimize: return timeline.envelope(.announce, 23, 77, 140, 197)
    case .batonPass: return timeline.envelope(.announce, 30, 63, 78, 112)
    case .splash:
      return 0.69 * MoveSculpt.arc(age, 34, 77) + 0.43 * MoveSculpt.arc(age, 104, 136)
    default: return 0
    }
  }

  func poseTransit(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let cast = transitForce
    switch move {
    case .teleport:
      // Pull into a point, then unwind at the same anchor. Switching and
      // escape belong to the cartridge. Never hide the rig across a text page.
      let charge = t.envelope(.announce, 9, 36, 41, 63)
      let fold = t.envelope(.announce, 62, 91, 95, 133)
      let land = t.envelope(.announce, 131, 146, 149, 178)
      p.scale *= 1 - 0.88 * fold
      p.lift += 0.22 * cast + 0.34 * fold
      p.yaw += -0.43 * charge + 1.39 * fold - 0.32 * land
      p.tilt = 0.16 * charge - 0.13 * cast + 0.19 * land
      p.action.x = 0.18 * charge + 0.12 * land
      p.flash = 0.86 * fold
    case .minimize:
      let first = t.envelope(.announce, 20, 48, 136, 193)
      let second = t.envelope(.announce, 67, 96, 140, 178)
      let bounce = MoveSculpt.arc(age, 44, 67) + MoveSculpt.arc(age, 92, 113)
      let bounceBack = t.envelope(.announce, 162, 188, 191, 212)
      p.scale *= 1 - 0.31 * first - 0.29 * second + 0.053 * bounceBack
      p.tilt = 0.17 * first - 0.14 * second - 0.25 * bounce
      p.action.x = 0.16 * first - 0.24 * bounce
      p.yaw += 0.31 * first - 0.59 * second
      p.lift += 0.11 * bounce
    case .batonPass:
      let plant = t.envelope(.announce, 9, 33, 37, 61)
      let turn = t.envelope(.announce, 32, 79, 115, 171)
      let watch = t.envelope(.announce, 81, 124, 132, 192)
      p.position -= forward * (0.14 * turn)
      p.yaw += 0.34 * plant - 1.41 * turn - 0.33 * watch
      p.tilt = 0.16 * plant - 0.19 * cast + 0.092 * watch
      p.action.x = 0.17 * plant + 0.07 * watch
      p.action.z = 0.12 * turn
    case .splash:
      // Coil, unfold into a startled kick, then limp through the fall.
      // There's just enough spring left for a much smaller second flop.
      for (start, duration, h): (Float, Float, Float) in [(34, 43, 0.61), (104, 32, 0.29)] {
        let f = min(1, max(0, (age - start) / duration))
        let flight = 4 * f * (1 - f)
        let load = t.envelope(.announce, start - 17, start - 5, start - 3, start + 7)
        let end = start + duration
        let catchUp = t.envelope(.announce, end - 3, end + 2, end + 4, end + 13)
        let dir: Float = start == 34 ? 1 : -1
        let heel = MoveSculpt.arc(age, end + 6, end + 16)
        let kick = MoveSculpt.arc(f, 0.04, 0.55)
        let flop = MoveSculpt.arc(f, 0.46, 0.98)
        p.lift += h * (flight + 0.11 * heel)
        p.tilt += 0.23 * load - 0.41 * kick + 0.29 * flop + 0.16 * catchUp - 0.12 * heel
        p.action.x += 0.31 * load - 0.094 * kick + 0.34 * catchUp - 0.052 * heel
        p.action.z += dir * (0.51 * flight - 0.16 * kick - 0.22 * catchUp + 0.093 * heel)
        p.yaw += (sin(f * 2 * .pi) * h + 0.11 * heel) * side
      }
    default: return
    }
    p.action.y = cast
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawTransit(_ b: BattleBeat, _ root: V, _: V, _ axis: V, _ view: V) {
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    let t = b.age
    let floor = V(root.x, 0.034, root.z)
    switch b.move {
    case .teleport:
      let show = b.timeline.envelope(.announce, 27, 53, 121, 161)
      guard show > 0 else { return }
      let fold = b.timeline.envelope(.announce, 62, 91, 95, 133)
      let pivot = floor + up * 0.68
      let glow = C(0.52, 0.82, 1, show)
      for sign: Float in [-1, 1] {
        let knot = pivot + up * (0.58 * (1 - fold) * sign)
        var arc = [V]()
        var edge = [V]()
        for i in 0...32 {
          let a = Float(i) * .pi / 16
          let ray = axis * cos(a) + side * sin(a)
          arc.append(knot + ray * (0.69 - 0.57 * fold))
          edge.append((ray * 0.034 + up * 0.012) * show)
        }
        strip(arc, edge, glow, 1)
        for j in 0..<8 {
          let a = Float(j) * 0.785398 + t * 0.087 * sign
          let ray = axis * cos(a) + side * sin(a)
          let lip = knot + ray * (0.69 - 0.57 * fold)
          let tail = lip - up * ((0.22 + 0.12 * sin(a)) * sign * (1 - fold))
          let middle = (lip + tail) * 0.5
          strip([tail, middle, lip], [.zero, x * 0.014, x * 0.009], glow, 2)
        }
      }
      arcLight(pivot, view, 0.64, C(0.32, 0.72, 1, fold * 0.86))
      sealGleam(pivot, view, 0.47 * fold * fold)
      let pulse = MoveSculpt.arc(t, 49, 88) + MoveSculpt.arc(t, 118, 171)
      bend(axis, C(floor, 0.39 * pulse))
    case .minimize:
      // Pairs of measuring jaws snap inward on each squeeze, then lift
      // away. Keep the small silhouette clear in the space between them.
      for i in 0...1 {
        let start: Float = i == 0 ? 16 : 61
        let set = smooth(t, start, start + 31)
        let show = b.timeline.envelope(.announce, start, start + 19, start + 38, start + 68)
        guard show > 0 else { continue }
        let radius = (i == 0 ? Float(0.89) : 0.64) - 0.31 * set
        let center = floor + up * (radius * 0.84) + view * 0.14
        for j in 0..<4 {
          let a = Float(j) * 1.570796 + 0.785398
          let ray = x * cos(a) + y * sin(a)
          let across = cross(ray, view)
          let corner = center + ray * radius
          let bevel = C(1, 0.79, 0.14, show)
          let inset = C(1, 0.97, 0.54, show)
          for sign: Float in [-1, 1] {
            let end = corner + (across * sign - ray) * (radius * 0.32)
            let tip = corner - ray * (0.091 * show)
            quad(corner, tip, end, end + ray * 0.016, inset, bevel)
          }
          sealGleam(corner, view, 0.076 * MoveSculpt.arc(t, start + 21, start + 54))
        }
      }
    case .batonPass:
      let u = min(1, max(0, (t - 51) / 87))
      let show = b.timeline.envelope(.announce, 22, 44, 118, 153)
      guard show > 0 else { return }
      // Keep the ribbon attached to the trailing cap through two flips.
      let home = root + view * 0.44 + up * 0.69 + axis * 0.37
      func pole(_ f: Float) -> (V, V) {
        let center = home - axis * (1.74 * f) + up * (4 * f * (1 - f) + 0.25 * f)
        let a = 0.49 + f * 12.56637
        let hand = (up * cos(a) + axis * sin(a)) * (show * 0.29)
        return (center - hand, center + hand)
      }
      var thread = [V]()
      var w = [V]()
      for i in 0...17 {
        let v = Float(i) / 17
        let f = max(0, u - (1 - v) * 0.32)
        thread.append(pole(f).0)
        w.append((up * 0.047 + x * 0.013) * v)
      }
      strip(thread, w, C(1, 0.36, 0.057, 0.84 * show), 1)
      let ends = pole(u)
      var prop = MoveSculpt(view)
      let body = MoveSculpt.Skin(
        V(0.37, 0.014, 0.021), V(1, 0.23, 0.064), V(1, 0.63, 0.21), 0.48, show)
      let cap = MoveSculpt.Skin(
        V(0.44, 0.23, 0.037), V(1, 0.87, 0.36), V(1, 0.94, 0.65), 0.79, show)
      prop.loft([ends.0, ends.1], side, 10, body) { _ in V2(repeating: 0.046 * show) }
      for p in [ends.0, ends.1] {
        let r = show * 0.073
        prop.ball(p, axis * r, side * r, up * r, cap)
      }
      prop.paint(&self)
      sealGleam(ends.1, view, 0.13 * MoveSculpt.arc(t, 81, 115))
    case .splash:
      for start: Float in [77, 136] {
        let u = (t - start) / 34
        guard u > 0, u < 1 else { continue }
        let size: Float = start == 77 ? 1 : 0.66
        let radius = 0.16 + (2 * u - u * u) * size * 0.63
        let surface = floor + up * (ground.sod ? 0.081 : 0)
        bend(axis, C(floor, 0.41 * size * (1 - u)))
        for j in 0..<3 {
          var line = [V]()
          var w = [V]()
          for k in 0...14 {
            let f = Float(k) / 14
            let a = Float(j) * 2.0944 + f * 1.84 + u * 0.22
            let ray = axis * cos(a) + side * sin(a)
            let crest = sin(.pi * f) * size * MoveSculpt.arc(u, 0, 0.46)
            let fan = 0.74 + 0.46 * sin(a * 7 + 0.54 * Float(j))
            let lip = surface + ray * radius + up * (0.13 * crest * fan)
            line.append(lip)
            w.append(ray * (sin(.pi * f) * 0.056 * size * (1 - u)) + up * (0.11 * crest * fan))
          }
          strip(line, w, C(0.57, 0.94, 1, 0.91 * (1 - u)), 1)
        }
        // Wet slap. A few drops shear away from the rim, turn over
        // mid-flight and fall back into the grass without a hit flash.
        var beads = MoveSculpt(view)
        let blue = MoveSculpt.Skin(V(0.024, 0.38, 0.71), V(0.44, 0.94, 1), V(1, 1, 1), 0.78)
        for j in 0..<11 {
          let a = Float(j) * 2.4 + (start == 77 ? 0 : 1.1)
          let f = (u - 0.026 * (1 + cos(a))) / (0.57 + 0.22 * sin(a * 3.4))
          guard f > 0, f < 1 else { continue }
          let ray = axis * cos(a) + side * sin(a)
          let h = (0.39 + 0.22 * cos(a * 1.39)) * size
          let mark = surface + ray * (0.21 + f * 0.66 * size) + up * (4 * h * f * (1 - f))
          let r = 0.051 * (1 - f * f) * size * smooth(f, 0, 0.12)
          let height = (up * 1.57 + ray * (1.34 - 2.68 * f)) * r
          beads.ball(mark, side * r, height, axis * r, blue, 7, 4)
        }
        beads.paint(&self)
      }
    default: return
    }
  }
}
