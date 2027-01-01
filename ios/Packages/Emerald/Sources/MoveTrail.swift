import simd

extension BattleInk {
  // A fine opaque thread carries a second, narrower thread of pearly light.
  // Recompute normals along the curve to retain width through the turn.
  private mutating func thread(_ path: [V], _ view: V, _ power: Float, _ width: Float) {
    guard power > 0 && path.count > 2 else { return }
    let shade = C(0.36, 0.68, 0.80, 0.81 * power)
    let silk = C(0.96, 0.99, 1, 0.92 * power)
    let last = path.count - 1
    var normal = V(0, 1, 0)
    var ribbon: [V] = []
    for i in path.indices {
      let tangent = path[min(i + 1, last)] - path[max(0, i - 1)]
      let crossSection = cross(tangent, view)
      if length_squared(crossSection) > 0.000001 {
        let next = normalize(crossSection)
        normal = dot(normal, next) < 0 ? -next : next
      }
      ribbon.append(normal * width)
      if i > 0 {
        quad(
          path[i - 1] - ribbon[i - 1], path[i - 1] + ribbon[i - 1],
          path[i] + ribbon[i], path[i] - ribbon[i], shade, silk)
      }
    }
    strip(path, ribbon.map { $0 * 1.66 }, C(0.39, 0.89, 1, 0.47 * power), 1)
  }

  mutating func silk(_ beat: BattleBeat, _ caster: V, _ target: V, _ axis: V, _ view: V) {
    let t = beat.age
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let from = caster + axis * 0.36 + up * 0.44
    let tension = beat.pressure
    let pearl = C(0.38, 0.73, 1, 1)
    illuminate(Impact(tint: pearl))
    bend(axis, C(target, 0.39 * tension))
    for i in 0..<3 {
      let seed = Float(i)
      let fire = 42 + seed * 31
      let fly = smooth(t, fire, fire + 60)
      let spool = smooth(t, fire + 60, fire + 142)
      let cut = smooth(t, 207 + 10 * seed, 259 + 10 * seed)
      let dissolve = smooth(t, 270 + 13 * seed, 328 + 13 * seed)
      guard fly > 0 && dissolve < 1 else { continue }
      let anchor = target - axis * 0.45 + up * (0.21 * (seed - 1))
      let lineWeight = smooth(t, fire, fire + 12) * (1 - cut)
      if lineWeight > 0 {
        var arc: [V] = []
        for j in 0...30 {
          let f = Float(j) / 30
          let u = fly * (f + (1 - f) * cut)
          let slack = 4 * u * (1 - u) * (1 - tension * 0.74)
          let angle = u * 10 + seed * 2.09 - 0.097 * t
          let bow = side * (0.26 * cos(angle)) + up * (0.23 + 0.14 * sin(angle))
          arc.append(from + (anchor - from) * u + bow * slack)
        }
        thread(arc, view, lineWeight, 0.014)
      }
      guard spool > 0 else { continue }
      var coil: [V] = []
      for j in 0...48 {
        let u = spool * Float(j) / 48
        let a = u * 10 + seed * 0.64 * u
        let normal = side * sin(a) - axis * cos(a)
        let height = 0.21 * (seed - 1) + 0.18 * sin(a * 0.61 + seed * .pi)
        let tight = 0.45 + 0.13 * sin(u * .pi) - 0.12 * tension * u
        let stretch = 0.28 * dissolve
        coil.append(target + normal * (tight + stretch) + up * (height - stretch))
      }
      thread(coil, view, (1 - dissolve) * smooth(spool, 0, 0.15), 0.023)
    }
    // Bunch up at the feet under tension, then snap away in small glints.
    for i in 0..<18 {
      let k = Float(i)
      let u = beat.timeline.phase(.announce, 262 + 2.4 * k, 45)
      guard u > 0 && u < 1 else { continue }
      let dir = V(cos(k * 2.4), 0, sin(k * 2.4))
      let pos = target + dir * (0.38 + u * 0.68) + up * (0.18 * sin(k) + u * (0.84 - 1.23 * u))
      let w = up * (0.037 * sin(.pi * u))
      strip([pos - dir * 0.24, pos], [w, w], C(0.64, 0.95, 1, 1 - u), 2)
    }
  }

  mutating func earth(
    _ beat: BattleBeat, _ caster: V, _ target: V,
    _ axis: V, _ right: V, _ vertical: V
  ) {
    let mud = beat.move == .mudSport
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let t = beat.age
    // Sand leaves the foot at the start of the pivot. Don't tow the
    // whole dust cloud back under the thrower as the rear leg lifts.
    let foot = V(caster.x, 0.041, caster.z) - axis * (0.17 * beat.force)
    let origin = mud ? caster + axis * 0.34 : foot + axis * 0.49
    let tint = mud ? C(0.45, 0.25, 0.10, 1) : C(0.97, 0.63, 0.17, 1)
    let start: Float = mud ? 78 : 45
    if t <= start { return }
    let travel = smooth(t, start, start + 97)
    let front = origin + (target - origin) * travel
    let volume = sin(.pi * travel)
    let light = t - start
    illuminate(
      Impact(
        source: light < 32 ? C(origin, light + 1) : .zero,
        impulse: C(axis, 0.54), tint: tint))
    bend(axis, C(front, 0.65 * volume))
    // Scuff low, roll over the scuff, then fan out at eye height.
    // Looser grains break off from separate curls of suspended dust.
    // The low shoulders of the spray peel away at different moments.
    if !mud {
      for (delay, hand, span, rise): (Float, Float, Float, Float) in [
        (0, -1, 0.46, 0.28), (8, 0, 0.73, 0.82), (21, 1, 0.49, 0.48),
      ] {
        let f = (t - 50 - delay) / 84
        guard f > 0, f < 1 else { continue }
        let fly = f * (1.56 - 0.56 * f)
        let crest = smooth(f, 0, 0.22) * (1 - smooth(f, 0.65, 1))
        let pivot = origin + (target - origin) * fly + side * (0.27 * hand * fly)
        let lift = rise * sin(f * .pi) * 0.46
        for j in 0..<14 {
          let k = Float(j) * 2.4 + delay
          let v = sin(k) * 0.82
          let theta = v * 4.1 + f * 6.3 + hand
          let roll = 0.81 + 0.21 * sin(theta) + 0.17 * cos(4.7 * k)
          let billow = crest * (1 - v * v) * roll
          let lag = v * v * 0.41 + 0.13 * sin(theta + k)
          let spread = (0.29 + 0.71 * fly) * span
          let center = pivot + side * (v * spread) - axis * lag + up * (lift * roll)
          let gust = axis * (0.23 - 0.13 * fly) + up * (0.18 + 0.069 * sin(k))
          let edge = side * (0.21 + 0.10 * sin(k * 4)) - axis * (0.11 * v)
          let core = center + gust * (billow * 0.69)
          let warm = C(0.93, 0.48, 0.133, 0.34 * billow)
          var last = center + edge * (billow * (1 + 0.17 * cos(k)))
          for step in 1...7 {
            let angle = Float(step) * 2 * .pi / 7
            let rim = (edge * cos(angle) + gust * sin(angle)) * billow
            let next = center + rim * (1 + 0.17 * cos(angle * 3 + k))
            let shade = C(0.47, 0.19, 0.054, 0) + C(0.46, 0.46, 0.27, 0) * max(0, sin(angle))
            quad(last, next, core, core, shade, warm)
            last = next
          }
          let lead = core + up * (0.16 * sin(theta) * crest)
          let w = right * (0.028 * billow)
          let tip = vertical * (0.048 * billow) + w * cos(k + f * 14)
          let pale = C(1, 0.79, 0.39, crest)
          quad(lead - tip, lead + w, lead + tip, lead - w, C(0.41, 0.16, 0.03, crest), pale)
        }
      }
    }
    for i in 0..<(mud ? 44 : 94) {
      let k = Float(i)
      let launch = start + abs(sin(k * 4.61)) * (mud ? 55 : 43)
      let u = min(1, max(0, (t - launch) / (73 + 23 * cos(k))))
      if u == 0 || (!mud && u >= 1) { continue }
      let scatter = sin(2.4 * k)
      let radial = V(scatter, 0, cos(2.4 * k))
      let range = 1.72 + (mud ? 1.04 : 0.76) * abs(cos(5.46 * k))
      let direction = mud ? radial : axis + side * (0.23 * scatter)
      let altitude = 4 * u * (1 - u) * (0.50 + 0.77 * abs(cos(k * 2.64)))
      var p = origin + direction * (range * u) + up * (altitude + 0.036)
      if !mud {
        // Heavy grit skips and settles early while finer grains
        // overtake it at the listener's brow.
        let heavy = i.isMultiple(of: 3)
        let f = min(1, u * (heavy ? 1.68 : 1.09))
        let skip = heavy ? MoveSculpt.arc(u, 0.60, 0.83) : 0
        let lift = 4 * f * (1 - f) * (heavy ? 0.21 : 0.97) + 0.09 * skip
        p = origin + direction * (range * u * (1.63 - 0.63 * u))
        p.y += lift * (0.92 + 0.55 * cos(k * 2.64))
      }
      let size = (mud ? Float(0.10) : 0.036) * (0.47 + 0.53 * abs(sin(k * 9)))
      if mud && u == 1 {
        let fade = 1 - smooth(t, 226 + 13 * scatter, 274 + 9 * scatter)
        guard fade > 0 else { continue }
        let reach = size * 2.14
        let light = C(0.43, 0.24, 0.085, fade)
        let dark = C(0.22, 0.09, 0.04, fade)
        let edge = cross(radial, up) * size
        var previous = p + radial * reach
        for j in 1...10 {
          let a = Float(j) * .pi / 5
          let rim = radial * (reach * cos(a)) + edge * sin(a)
          let next = p + rim * (1 + 0.26 * sin(4 * a + k))
          quad(previous, next, p, p, dark, light)
          previous = next
        }
        // A small discharge flickers out on the damp ground.
        if i % 4 == 0 && t < 251 {
          let energy = sin(.pi * smooth(t, 194 + k * 0.59, 223 + k * 0.59))
          let w = right * (0.029 * energy)
          strip(
            [p, p + up * 0.11 + edge, p + up * 0.15 - edge, p + up * 0.32],
            [.zero, w, w, .zero], C(1, 0.81, 0.22, energy), 1)
        }
      } else if mud {
        let stretch = 0.73 + abs(1 - 2 * u)
        let long = (vertical * stretch + right * scatter * 0.55) * size
        let width = right * size * 0.80
        let wet = C(0.56, 0.31, 0.126, 1)
        var prior = p + width
        for j in 1...9 {
          let a = Float(j) * 0.6981317
          let next = p + width * (cos(a) * (1 - 0.21 * sin(a))) + long * sin(a)
          let shade = C(0.31, 0.13, 0.05, 1) + C(0.19, 0.14, 0.06, 0) * sin(a)
          quad(prior, next, p, p, shade, wet)
          prior = next
        }
        let shine = p + long * 0.34 - width * 0.3
        let sun = C(1, 0.83, 0.54, 0.89)
        quad(
          shine - width * 0.26, shine + long * 0.11, shine + width * 0.22, shine - long * 0.13, sun,
          wet)
      } else {
        let spin = 12 * u + 2.4 * k
        let w = (right * cos(spin) + vertical * sin(spin)) * size
        let blade = (vertical * cos(spin) - right * sin(spin)) * (size * 0.81)
        let a = smooth(u, 0, 0.09) * (1 - smooth(u, 0.73, 1))
        let lit = C(1, 0.84, 0.42, a)
        let umber = C(0.31, 0.16, 0.07, a)
        let ridge = p + axis * size * 0.57
        quad(p - blade, p + w, p + blade, ridge, umber, lit)
        quad(p + blade, p - w, p - blade, ridge, C(0.65, 0.31, 0.069, a), umber)
      }
    }
  }

  mutating func quick(_ beat: BattleBeat, _ caster: V, _ target: V, _ axis: V, _ view: V) {
    let h = beat.impact
    let cyan = C(0.18, 0.87, 1, 1)
    if h < 0 {
      let t = beat.performanceAge
      let drive = beat.dash
      // The planted foot combs the turf first. Leave that front behind
      // as the second one catches the belly of the moving silhouette.
      let plant = caster - axis * (1.73 * drive)
      let push = smooth(t, 96, 107) * (1 - smooth(t, 109, 126))
      let wake = smooth(t, 108, 124) * (1 - smooth(t, 134, 148))
      bend(axis, C(plant, 0.53 * push), C(caster - axis * 0.24, 0.65 * wake))
      guard wake > 0 else { return }

      // Two edges peel apart from a low keel. Shorten from the back
      // before the blink, leaving the leading shoulder clear.
      let up = V(0, 1, 0)
      let side = cross(axis, up)
      let span = drive * (1.68 - 1.12 * smooth(t, 128, 145))
      for i in -1...1 {
        let flank = side * Float(i)
        let tip = caster + flank * 0.24 + up * (i == 0 ? 0.13 : 0.34)
        let tail = tip - axis * (span * (1 + 0.13 * Float(i)))
        let spread = flank * (0.22 * drive)
        let width = up * (i == 0 ? 0.032 : 0.057)
        let middle = tail + (tip - tail) * 0.55 + spread * 0.26
        strip([tail + spread - up * 0.085, middle, tip],
              [.zero, width, width * 0.18], C(0.39, 0.88, 1, wake * 0.84), 1)
      }
      return
    }
    guard h < 20 else { return }
    let hit = target - axis * 0.33
    illuminate(Impact(source: C(hit, h + 1), impulse: C(axis, 0.91), tint: cyan))
    burst(hit, axis, view, h * 1.8, 0.81)
  }
}
