import simd

extension BattleBeat {
  var pactForce: Float {
    switch move {
    case .destinyBond: return timeline.envelope(.announce, 32, 76, 124, 173)
    case .grudge: return timeline.envelope(.announce, 56, 93, 117, 164)
    case .imprison: return timeline.envelope(.announce, 27, 65, 91, 148)
    default: return 0
    }
  }

  func posePact(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let bind = pactForce
    switch move {
    case .destinyBond:
      let call = t.envelope(.announce, 5, 27, 34, 67)
      let knot = t.envelope(.announce, 83, 104, 107, 128)
      let land = t.envelope(.announce, 146, 167, 172, 196)
      p.tilt = 0.22 * call - 0.21 * bind + 0.11 * knot + 0.14 * land
      p.yaw += 0.31 * call - 0.23 * bind + 0.11 * knot
      p.action.x = 0.14 * call + 0.092 * knot + 0.125 * land
      p.lift += 0.23 * t.envelope(.announce, 39, 92, 112, 162)
    case .grudge:
      let bow = t.envelope(.announce, 9, 42, 57, 87)
      let bare = t.envelope(.announce, 62, 86, 92, 121)
      let lower = t.envelope(.announce, 122, 149, 152, 188)
      p.position += forward * (0.16 * bind - 0.071 * bow)
      p.tilt = 0.24 * bow - 0.21 * bare + 0.081 * lower
      p.action.x = 0.23 * bow - 0.065 * bare + 0.091 * lower
      p.action.z = 0.094 * bow - 0.08 * bare
      p.yaw += 0.18 * bow - 0.21 * bare + 0.07 * sin(age * 0.37) * bind
    case .imprison:
      let latch = t.envelope(.announce, 69, 79, 82, 101)
      let drive = t.envelope(.announce, 92, 107, 109, 136)
      let pull = t.envelope(.announce, 119, 136, 147, 179)
      p.position += forward * (0.089 * bind - 0.107 * pull)
      p.tilt = 0.17 * bind - 0.16 * latch + 0.14 * drive - 0.15 * pull
      p.yaw += 0.36 * bind - 0.46 * latch - 0.32 * drive + 0.09 * pull
      p.action.x = 0.083 * bind + 0.104 * latch + 0.17 * drive - 0.064 * pull
      p.flash = 0.096 * drive
    default: return
    }
    p.action.y = bind
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawPact(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ fit: V2
  ) {
    let up = V(0, 1, 0)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    let t = b.age
    let heart = root + up * (0.71 * fit.y) + view * (0.56 * fit.x)
    let ground = V(root.x, 0.037, root.z)
    switch b.move {
    case .destinyBond:
      // Two strands rise from different sides of the ring. The knot
      // closes over the caster, without touching the other combatant.
      let tie = smooth(t, 28, 102)
      let rise = smooth(t, 99, 164)
      let show = b.timeline.envelope(.announce, 21, 50, 133, 178)
      guard show > 0 else { return }
      let knot = heart + up * (0.22 + 0.37 * rise)
      let along = cross(axis, up)
      for sign: Float in [-1, 1] {
        let start = sign < 0 ? ground - axis * 0.74 : target - up * 0.42 - axis * 0.71
        let hue = sign < 0 ? C(0.94, 0.093, 0.17, show) : C(0.79, 0.86, 1, show)
        var braid = [V]()
        var widths = [V]()
        for i in 0...34 {
          let f = Float(i) / 34
          let u = (1 - rise) * f * tie + rise
          let a = u * 9.34 + sign * 1.3
          let r = sin(.pi * u)
          let point = start + (knot - start) * u
          let lift = 0.38 * sin(a) + 0.57
          braid.append(point + (along * (0.47 * cos(a)) + up * lift) * r)
          widths.append((y * 0.047 + x * (0.036 * sign)) * (show * sin(.pi * f)))
        }
        strip(braid, widths, hue, 0)
        let p = braid[34]
        arcLight(p, view, 0.17, C(hue.x, hue.y, hue.z, 0.79 * show))
        if tie > 0.2 {
          let seal = smooth(t, 87, 109)
          let radius = 0.21 * seal * show
          var path = [V]()
          var rim = [V]()
          for j in 0...28 {
            let a = Float(j) * 0.224399
            let ray = x * cos(a) + y * sin(a)
            let center = p + x * (sign * 0.16 * seal)
            path.append(center + ray * radius + view * (radius * sign * 0.46 * sin(a)))
            rim.append(ray * (0.026 * seal * show))
          }
          strip(path, rim, hue, 1)
        }
      }
      sealGleam(knot, view, 0.19 * MoveSculpt.arc(t, 85, 125))
    case .grudge:
      // Smoke crawls upward into a face. Its two eyes narrow before the
      // whole silhouette unravels into the grass at the owner's feet.
      let hold = b.timeline.envelope(.announce, 37, 78, 123, 167)
      let stare = b.timeline.envelope(.announce, 67, 87, 124, 154)
      let center = heart + up * (0.27 + 0.23 * hold)
      for j in 0..<10 {
        let start = 14 + Float(j) * 4
        let form = smooth(t, start, start + 58)
        let fade = b.timeline.envelope(.announce, start, start + 38, start + 102, start + 152)
        guard fade > 0 else { continue }
        let sign: Float = j.isMultiple(of: 2) ? 1 : -1
        let seed = Float(j) * 1.94
        let from = ground + x * (sign * (0.69 + 0.16 * cos(seed)))
        var line = [V]()
        var w = [V]()
        for i in 0...14 {
          let f = Float(i) / 14
          let u = (0.5 + 0.5 * f) * form
          let drift = sin(5 * u + seed + 0.074 * t) * 0.143
          let p = from + (center - from) * u + x * drift + y * (cos(seed) * u * 0.15)
          line.append(p)
          w.append(x * (sin(.pi * f) * (0.071 + 0.064 * u)))
        }
        strip(line, w, C(0.15, 0.027, 0.27, 0.78 * fade), 0)
        sculptPuff(line[14], x, y, 0.31, V(0.084, 0.018, 0.131), 0.69 * fade, form)
      }
      if stare > 0 {
        let squint = smooth(t, 94, 139)
        for sign: Float in [-1, 1] {
          let eye = center + x * (sign * 0.143) + view * 0.17
          let outer = eye + x * (sign * 0.16) + y * (0.086 + 0.043 * squint)
          let inner = eye - x * (sign * 0.106)
          let lid = y * ((0.073 - 0.059 * squint) * stare)
          strip([inner, eye, outer], [.zero, lid, .zero], C(1, 0.035, 0.082, stare), 2)
          arcLight(eye, view, 0.18, C(1, 0.017, 0.091, 0.81 * stare))
        }
      }
      bend(-axis, C(ground, 0.49 * hold))
    case .imprison:
      // Each opposing chain finishes on one half of the clasp. Recoil
      // travels back link by link as the brass catch drops home.
      let fold = smooth(t, 26, 79)
      let drop = smooth(t, 84, 106)
      let show = b.timeline.envelope(.announce, 17, 45, 127, 174)
      guard show > 0 else { return }
      let center = heart + up * 0.15
      var links = MoveSculpt(view)
      let brass = MoveSculpt.Skin(
        V(0.25, 0.106, 0.016), V(1, 0.71, 0.17), V(1, 0.94, 0.67), 0.69, show)
      let iron = MoveSculpt.Skin(
        V(0.048, 0.034, 0.12), V(0.35, 0.29, 0.49), V(0.88, 0.6, 1), 0.76, show)
      let red = MoveSculpt.Skin(
        V(0.27, 0.013, 0.036), V(0.93, 0.093, 0.12), V(1, 0.54, 0.16), 0.42, show)
      for sign: Float in [-1, 1] {
        let half = center + x * (sign * (0.091 + (1 - fold) * 0.74))
        let bar = y * (0.16 * show)
        links.loft([half - bar, half, half + bar], x, 6, red, hard: true) { u in
          V2(u == 0.5 ? 0.138 : 0.097, 0.086) * show
        }
        for j in 0..<6 {
          let n = Float(j)
          let wave = MoveSculpt.arc(t, 78 + 4 * n, 94 + 4 * n)
          let dir = x * sign - y * 0.36
          let mark = half + dir * (0.16 + 0.156 * n) + up * (0.093 * wave)
          let wide = (j.isMultiple(of: 2) ? y : view * 0.84 + y * 0.34)
          var band = [V]()
          for i in 0...10 {
            let a = Float(i) * .pi / 5
            band.append(mark + (dir * (cos(a) * 0.106) + wide * (sin(a) * 0.061)) * show)
          }
          links.loft(band, dir, 5, iron) { _ in V2(repeating: 0.021 * show) }
        }
      }
      let hook = smooth(t, 52, 82) * show
      if hook > 0 {
        let at = center + y * (0.127 + 0.31 * (1 - drop))
        var rim = [at - x * (0.109 * hook) - y * (0.117 * hook)]
        for i in 0...12 {
          let a = Float(i) * .pi / 12
          rim.append(at + (y * sin(a) - x * cos(a)) * (0.109 * hook))
        }
        rim.append(at + x * (0.109 * hook) - y * (0.117 * hook))
        links.loft(rim, view, 7, brass) { _ in V2(repeating: 0.036 * hook) }
        let seal = center + view * 0.074
        links.ball(seal, x * (0.089 * hook), y * (0.091 * hook), view * (0.034 * hook), brass)
      }
      links.paint(&self)
      sealGleam(center, view, 0.17 * MoveSculpt.arc(t, 98, 131))
    default: return
    }
  }
}
