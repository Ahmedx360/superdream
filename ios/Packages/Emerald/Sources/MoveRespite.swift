import simd

extension BattleBeat {
  var respiteForce: Float {
    switch move {
    case .softboiled: return timeline.envelope(.announce, 43, 82, 98, 151)
    case .milkDrink: return timeline.envelope(.announce, 42, 68, 121, 158)
    case .slackOff: return timeline.envelope(.announce, 22, 57, 118, 165)
    case .wish: return timeline.envelope(.announce, 42, 82, 145, 211)
    default: return 0
    }
  }

  var milkSip: Float {
    timeline.envelope(.announce, 64, 72, 73, 83)
      + timeline.envelope(.announce, 95, 103, 105, 116)
  }

  var sleepyBreath: Float {
    timeline.envelope(.announce, 31, 65, 66, 84)
      + timeline.envelope(.announce, 78, 109, 112, 123)
  }

  func poseRespite(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let open = respiteForce
    switch move {
    case .softboiled:
      let gather = t.envelope(.announce, 3, 26, 33, 55)
      let crack = t.envelope(.announce, 66, 78, 81, 94)
      let catchYolk = t.envelope(.announce, 105, 126, 130, 147)
      let sigh = t.envelope(.announce, 128, 149, 156, 186)
      p.tilt = 0.17 * gather - 0.19 * open + 0.15 * catchYolk - 0.071 * sigh
      p.action.x = 0.17 * gather + 0.14 * catchYolk - 0.039 * sigh
      p.yaw += 0.21 * gather - 0.23 * crack + 0.081 * catchYolk
      p.flash = 0.15 * catchYolk
    case .milkDrink:
      let tip = t.envelope(.announce, 12, 36, 42, 51)
      let sip = milkSip
      let sigh = t.envelope(.announce, 134, 153, 162, 191)
      p.position += forward * (0.067 * tip - 0.071 * open)
      p.tilt = 0.16 * tip - 0.29 * open + 0.12 * sip + 0.17 * sigh
      p.action.x = 0.12 * tip - 0.058 * open + 0.13 * sip + 0.11 * sigh
      p.action.z = 0.07 * open - 0.09 * sigh
      p.flash = 0.08 * sip
    case .slackOff:
      // Fold into a long breath. The bubble snaps, then the head comes
      // up before the rest of the body catches up with it.
      let nod = t.envelope(.announce, 4, 22, 26, 46)
      let flinch = t.envelope(.announce, 112, 124, 129, 145)
      let stretch = t.envelope(.announce, 126, 151, 157, 191)
      p.action.z = 0.23 * open - 0.11 * stretch
      p.action.x = 0.092 * nod + 0.23 * open - 0.13 * stretch - 0.058 * sleepyBreath
      p.tilt = -0.14 * nod + 0.19 * open - 0.061 * sleepyBreath - 0.17 * flinch - 0.21 * stretch
      p.yaw += 0.22 * open - 0.24 * flinch
    case .wish:
      let bow = t.envelope(.announce, 4, 37, 46, 86)
      let send = t.envelope(.announce, 70, 103, 129, 185)
      let settle = t.envelope(.announce, 168, 186, 188, 223)
      p.tilt = 0.24 * bow - 0.31 * send + 0.061 * settle
      p.action.x = 0.17 * bow - 0.085 * send + 0.112 * settle
      p.lift += 0.111 * send
      p.yaw += 0.23 * bow - 0.17 * send + 0.076 * settle
    default: return
    }
    p.action.y = open
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawRespite(
    _ b: BattleBeat, _ root: V, _ lips: V, _ axis: V, _ view: V, _ fit: V2
  ) {
    let x = normalize(cross(V(0, 1, 0), view))
    let y = cross(view, x)
    let up = V(0, 1, 0)
    let t = b.age
    let cream = MoveSculpt.Skin(V(0.42, 0.26, 0.14), V(1, 0.92, 0.78), V(1, 0.81, 0.42), 0.22)
    var props = MoveSculpt(view)
    switch b.move {
    case .softboiled:
      // A thrown egg turns at its apex and splits along a zigzag seam.
      // Only the golden drop comes home.
      let appear = b.timeline.envelope(.announce, 27, 45, 93, 122)
      let flight = min(1, max(0, (t - 33) / 46))
      let launch = flight * (2 - flight)
      let split = smooth(t, 74, 97)
      let fall = min(1, max(0, (t - 77) / 45))
      let heart = root + up * (0.66 * fit.y) + view * (0.63 * fit.x)
      let egg =
        heart + up * ((0.73 * fit.y + 0.11) * launch) + axis
        * (0.26 + 0.18 * sin(.pi * flight) - 0.08 * launch)
      if appear > 0 {
        for sign: Float in [-1, 1] {
          let angle = -0.32 + 0.47 * launch - split * 1.45 - fall * (0.74 + sign * 0.29)
          let kick = (0.14 + 0.05 * sign) * sin(.pi * fall)
          let base =
            egg + x * (sign * (0.31 * split + 0.23 * fall)) + up * (kick - 0.67 * fall * fall)
          let wide = x * cos(angle) + up * sin(angle)
          let high = up * cos(angle) - x * sin(angle)
          func point(_ i: Int, _ j: Int) -> V {
            let a = Float(i) * .pi / 8
            let seam: Float = i % 2 == 0 ? 0.19 : -0.19
            let v = seam + (sign * 1.5708 - seam) * Float(j) / 5
            let ray = wide * cos(a) + view * sin(a)
            let r = (0.174 - 0.031 * sin(v)) * cos(v)
            return base + (high * (0.23 * sin(v)) + ray * r) * appear
          }
          for j in 0..<5 {
            for i in 0..<16 {
              let a = point(i, j)
              let c = point(i + 1, j)
              let d = point(i, j + 1)
              let e = point(i + 1, j + 1)
              props.face(a, c, d, cream)
              props.face(c, d, e, cream)
            }
          }
        }
      }
      let drop = min(1, max(0, (t - 89) / 36))
      let glow = b.timeline.envelope(.announce, 79, 93, 125, 138)
      let catchLight = b.timeline.envelope(.announce, 117, 126, 129, 150)
      let yolk = egg + (heart - egg) * (drop * drop) + up * (0.13 * sin(drop * .pi))
      let stretch = 0.46 * drop - 0.78 * smooth(t, 120, 126)
      let honey = MoveSculpt.Skin(V(0.76, 0.19, 0.016), V(1, 0.68, 0.048), V(1, 0.94, 0.39), 0.47)
      let r = 0.131 * glow
      props.ball(yolk, x * (r * (1 - 0.36 * stretch)), up * (r * (1 + stretch)), view * r, honey)
      arcLight(heart, view, 0.54, C(1, 0.48, 0.085, 0.59 * catchLight))
      arcLight(yolk, view, 0.43, C(1, 0.71, 0.23, 0.76 * glow))
      props.paint(&self)
      sealGleam(egg + x * 0.14, view, 0.19 * MoveSculpt.arc(t, 55, 87))
    case .milkDrink:
      let show = b.timeline.envelope(.announce, 19, 44, 121, 145)
      if show > 0 {
        let pour = b.timeline.envelope(.announce, 38, 61, 105, 134)
        // Keep the bottle in three-quarter view even looking down the muzzle.
        let reach = normalize(axis + x * (0.62 * b.side))
        let side = cross(reach, up)
        let sip = b.milkSip
        let tip = 2.32 * pour + 0.21 * sip
        let down = reach * sin(tip) - up * cos(tip)
        let swing = 0.14 * sin(.pi * pour)
        let neck =
          lips + reach * (0.29 - 0.21 * pour + swing)
          + up * (0.34 - 0.19 * pour + swing - 0.045 * sip)
        let tint = MoveSculpt.Skin(V(0.21, 0.41, 0.56), V(0.97, 0.98, 1), V(0.84, 1, 1), 0.42, show)
        let band = MoveSculpt.Skin(
          V(0.41, 0.023, 0.051), V(0.97, 0.14, 0.18), V(1, 0.73, 0.49), 0.29, show)
        let shape: [Float] = [0.063, 0.069, 0.048, 0.061, 0.108, 0.124, 0.124, 0.124, 0.122, 0.099]
        let path = shape.indices.map { neck + down * (Float($0) * 0.052 * show) }
        props.loft(path, side, 12, tint) { u in
          V2(repeating: shape[Int((u * 9).rounded())] * show)
        }
        props.loft([path[1], path[2]], side, 12, band) { _ in V2(repeating: 0.071 * show) }
        props.loft([path[5], path[7]], side, 12, cream.fade(show)) { _ in
          V2(repeating: 0.128 * show)
        }
        let front = normalize(view - down * dot(view, down))
        let label = path[6] + front * (0.128 * show)
        props.ball(
          label, cross(down, front) * (0.057 * show), down * (0.041 * show), front * (0.014 * show),
          band)
        let stream = b.timeline.envelope(.announce, 53, 62, 105, 113)
        let w = x * (stream * (0.035 + 0.016 * sip))
        let bend = (neck + lips) * 0.5 - reach * 0.03
        strip([neck, bend, lips], [w, w * 0.72, w * 0.53], C(1, 0.97, 0.86, stream), 0)
        arcLight(lips, view, 0.24, C(0.69, 0.91, 1, 0.54 * sip))
        props.paint(&self)
      }
    case .slackOff:
      // A small breath, a pause, then one last stretch of the film.
      let breath = b.sleepyBreath
      let inflate = smooth(t, 31, 104)
      let burst = smooth(t, 112, 117)
      let r = 0.19 * inflate + 0.084 * breath + 0.034 * burst
      let center = lips + axis * r + y * (r * (0.32 + 0.28 * breath))
      if r > 0.002 && burst < 1 {
        let wide = x * (r * (0.97 + 0.13 * burst))
        let high = y * (r * (1.16 - 0.14 * breath))
        let tint = C(0.49, 0.81, 1, 0.94 * (1 - burst))
        func film(_ u: Float, _ v: Float) -> Vertex {
          Vertex(position: center + wide * u + high * v, color: tint, brush: C(u, v, 12, 0))
        }
        let a = film(-1, -1)
        let c = film(1, 1)
        vertices.append(contentsOf: [a, film(1, -1), c, a, c, film(-1, 1)])
        var line = [V]()
        var w = [V]()
        for i in 0...12 {
          let u = Float(i) / 12
          let angle = 0.24 + 1.19 * u + 0.17 * breath
          let n = high * cos(angle) - wide * sin(angle)
          line.append(center + n * 0.79)
          w.append(n * (0.12 * sin(.pi * u)))
        }
        strip(line, w, C(0.81, 0.97, 1, 1 - burst), 1)
      }
      let pop = smooth(t, 113, 135)
      if pop > 0 && pop < 1 {
        let origin = lips + axis * 0.28 + y * 0.16
        for i in 0..<5 {
          let a = Float(i) * 1.25664 + 0.31
          let n = x * cos(a) + y * sin(a)
          let tip = origin + n * (0.28 + 0.24 * pop)
          let w = cross(view, n) * (0.034 * (1 - pop))
          strip(
            [tip - n * 0.13, tip, tip + n * 0.04], [.zero, w, .zero],
            C(0.84, 1, 1, burst * (1 - pop)), 1)
        }
      }
    case .wish:
      // The star leaves the field. No healing cue until the ROM actually
      // resolves the wish on the following turn.
      let light = b.timeline.envelope(.announce, 26, 64, 163, 209)
      guard light > 0 else { return }
      let spark = root + up * (0.79 * fit.y) + axis * 0.32 + view * (0.59 * fit.x)
      func at(_ tick: Float) -> V {
        let u = smooth(tick, 58, 193)
        let sway = 0.43 * sin(u * .pi * 1.58)
        return spark + y * (1.43 * u + 0.12 * smooth(tick, 26, 64)) + x * sway
      }
      // A fine gold thread inside a wider wash of evening blue.
      var tail = [V]()
      var w = [V]()
      for i in 0...24 {
        let u = Float(i) / 24
        let tick = t - 54 * (1 - u)
        let tangent = at(tick + 1) - at(tick - 1)
        let normal = cross(tangent, view) / max(0.001, length(tangent))
        tail.append(at(tick))
        w.append(normal * (0.092 * u * light))
      }
      strip(tail, w, C(0.36, 0.49, 1, 0.46 * light), 1)
      strip(tail, w.map { $0 * 0.31 }, C(1, 0.68, 0.23, 0.88 * light), 0)
      for tick: Float in [85, 113, 142] {
        let size = b.timeline.envelope(.announce, tick + 6, tick + 23, tick + 24, tick + 51)
        sealGleam(at(tick), view, 0.099 * size)
      }
      let star = at(t)
      let release = MoveSculpt.arc(t, 68, 119)
      arcLight(star, view, 0.41 + 0.12 * release, C(1, 0.61, 0.087, 0.67 * light))
      meteorStar(
        star, view, view, (0.207 + 0.03 * release) * light, -0.25 + 2.68 * smooth(t, 39, 158))
      sealGleam(star, view, 0.29 * MoveSculpt.arc(t, 154, 205))
      return
    default: return
    }
    for i in 0..<5 {
      let u = (t - 112 - Float(i) * 9) / 46
      guard u > 0, u < 1 else { continue }
      let a = Float(i) * 2.4
      let mark = root + up * (0.37 + u * 0.7) + x * (0.61 * cos(a)) + view * (0.44 * sin(a))
      sealGleam(mark, view, 0.083 * MoveSculpt.arc(u, 0, 1))
    }
  }
}
