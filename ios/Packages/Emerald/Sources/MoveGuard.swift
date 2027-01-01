import simd

extension BattleInk {
  // Curved armor plates have a colored face, raised perimeter and a brighter
  // bevel on the sunward edge. Open seams keep the creature visible inside.
  private mutating func plate(
    _ p: V, _ u: V, _ v: V, _ n: V, _ tint: V, _ glint: Float, _ weight: Float
  ) {
    let shade = C(tint * 0.32, weight * 0.37)
    let lit = C(tint, (0.22 + glint * 0.49) * weight)
    let edge = C(tint + V(repeating: 0.36 * glint), weight * 0.78)
    let top = p + n * 0.026
    var prior = u
    for i in 1...6 {
      let angle = Float(i) * .pi / 3
      let next = u * cos(angle) + v * sin(angle)
      let band = i < 4 ? lit : shade
      quad(p + prior, p + next, top, top, band, lit)
      quad(p + prior, p + next, p + next * 0.89, p + prior * 0.89, edge, band)
      prior = next
    }
  }

  mutating func shell(
    _ beat: BattleBeat, _ caster: V, _ target: V, _ axis: V, _ right: V, _ vertical: V
  ) {
    let t = beat.age
    let up = V(0, 1, 0)
    let cage = beat.move == .block
    let roll = beat.move == .defenseCurl
    let p = cage ? target : caster + up * 0.52
    let drive = cage ? beat.pressure : beat.force
    let tint = cage ? V(1, 0.18, 0.08) : roll ? V(1, 0.68, 0.21) : V(0.23, 0.74, 1)
    let view = cross(right, vertical)
    let glow = C(tint, 1)
    let h = t - (cage ? 99 : 123)
    let close = cage ? smooth(t, 38, 107) : smooth(t, 40, 129)
    let fade = 1 - smooth(t, cage ? 137 : 158, cage ? 194 : 222)
    illuminate(
      Impact(
        source: h >= 0 && h < 33 ? C(p, h + 1) : .zero,
        impulse: C(axis, 0.61), tint: glow))
    bend(axis, C(p + axis * (close - 0.56), drive * 0.49))

    if cage {
      // Two crossed bands of iron clasp the opponent. Opposed pitch and
      // alternating silver links make the loops read in front and behind.
      let flat = normalize(V(view.x, 0, view.z))
      let width = cross(up, flat)
      for s: Float in [-1, 1] {
        let range =
          (1.35 - close * 0.68)
          * (1 + 0.09 * sin(h * 0.32) * smooth(h, 0, 5) * (1 - smooth(h, 5, 22)))
        let mount = p + width * (s * 1.46 * (1 - close))
        let tilt = normalize(width + up * (s * 0.86))
        let normal = cross(flat, tilt)
        if close <= 0 || fade <= 0 { continue }
        for i in 0..<18 {
          let angle = Float(i) * .pi / 9 + s * (1 - close)
          let radial = flat * cos(angle) + tilt * sin(angle)
          let tangent = tilt * cos(angle) - flat * sin(angle)
          let center = mount + radial * range
          let long = tangent * (range * 0.234)
          let short = (i % 2 == 0 ? normal : normalize(normal + radial * 2.2)) * 0.091
          let glint = max(0, cos(angle + t * 0.09))
          let a = C(0.24, 0.052, 0.035, fade * close)
          let b = C(0.77 + glint * 0.23, 0.38 + glint * 0.45, 0.12, fade * close)
          var prior = long
          for j in 1...8 {
            let f = Float(j) * .pi / 4
            let next = long * cos(f) + short * sin(f)
            quad(center + prior, center + next, center + next * 0.51, center + prior * 0.51, a, b)
            prior = next
          }
        }
      }
      let seal = beat.timeline.envelope(.announce, 83, 102, 108, 143)
      if seal > 0 {
        let center = p + view * 0.67
        for s: Float in [-1, 1] {
          let span = (right + vertical * s) * 0.51
          let w = (vertical - right * s) * (0.11 * seal)
          strip([center - span, center, center + span], [.zero, w, .zero], C(tint, seal), 1)
        }
      }
      return
    }
    if roll {
      // Wind a jointed shell up the back of the turning body. The plates
      // hinge in from the tail, overlap at the lock, then open crown-first.
      let turn = smooth(t, 46, 164) * 2 * Float.pi
      let front = axis * cos(turn) + cross(up, axis) * sin(turn)
      let rail = cross(up, front)
      let spring = MoveSculpt.arc(t, 123, 137) * 0.032
      let first = vertices.count
      var shell = MoveSculpt(view)
      for i in 0..<7 {
        let k = Float(i)
        let curl = smooth(t, 30 + k * 11, 57 + k * 11)
        let undo = smooth(t, 170 - k * 5, 211 - k * 5)
        let fold = curl * (1 - undo)
        guard fold > 0 else { continue }
        let click = MoveSculpt.arc(t, 46 + k * 11, 72 + k * 11)
        let shine = MoveSculpt.arc(t, 103 + k * 3, 129 + k * 3)
        let heat = 0.18 + 0.52 * click + 0.52 * shine
        let opacity = fold * (0.44 + heat * 0.26)
        let amber = MoveSculpt.Skin(
          V(0.29, 0.066, 0.009), V(1, 0.52 + 0.26 * heat, 0.045), V(1, 0.58, 0.12),
          0.86, opacity)
        let trim = MoveSculpt.Skin(
          V(0.96, 0.38, 0.047), V(1, 0.91, 0.49 + heat * 0.39), V(1, 0.81, 0.46),
          1, fold)
        // Sweep each scalloped lip over a curved saddle. Keep the sides
        // open to show the tuck and preserve the animal's silhouette.
        let angle = -2.24 + 0.55 * k - 0.37 * (1 - fold)
        let reach = fold * (0.92 - abs(k - 3) * 0.088)
        let radius = 0.635 - 0.026 * close + spring
        func joint(_ j: Int, _ f: Float) -> V {
          let x = Float(j) / 3 - 1
          let v = angle + fold * (f * 0.54 - 0.19 * x * x)
          let radial = up * cos(v) + front * sin(v)
          let lift = f * (0.037 + 0.11 * (1 - fold))
          let center = radial * cos(x * reach) + rail * sin(x * reach)
          return p + center * (radius + lift)
        }
        var a = joint(0, 0)
        var b = joint(0, 0.84)
        var c = joint(0, 1)
        for j in 1...6 {
          let heel = joint(j, 0)
          let tip = joint(j, 0.84)
          let edge = joint(j, 1)
          shell.face(a, heel, b, amber)
          shell.face(b, heel, tip, amber)
          shell.face(b, tip, edge, trim)
          shell.face(b, edge, c, trim)
          a = heel
          b = tip
          c = edge
        }
      }
      shell.paint(&self)
      anchorPlates(from: first, at: p)
      return
    } else {
      // A polished glint crosses the actor from the lower left to upper right.
      let x = smooth(t, 78, 163)
      if x > 0 && x < 1 {
        let spot = p + view * 0.62 + (right + vertical) * (x - 0.50)
        let a = sin(x * .pi)
        for dir in [right, vertical] {
          let span = dir * a * (dot(dir, right) > 0.5 ? 0.47 : 0.22)
          let w = cross(view, dir) * a * 0.061
          strip([spot - span, spot, spot + span], [.zero, w, .zero], C(tint, 1.18), 1)
        }
      }
    }
    if fade <= 0 || t <= 29 { return }
    for row in -1...1 {
      let y = Float(row)
      for i in 0..<10 {
        let k = Float(i)
        let a = (k + 0.5 * abs(y)) * .pi * 0.2 + 0.11 * close
        let radial = V(cos(a), 0, sin(a))
        let delay = 43 + y * 13 + 2.1 * k
        let appear = smooth(t, delay, delay + 41)
        let weight = appear * fade
        guard weight > 0 else { continue }
        let n = normalize(radial + up * y * 0.63)
        let tangent = cross(up, radial)
        let v = cross(n, tangent)
        let pos = p + n * (0.90 - 0.23 * appear + 0.19 * (1 - fade))
        let glint = max(0, 1 - 0.038 * abs(t - 124 - 31 * dot(n, right) - 18 * n.y))
        let span = weight * 0.216
        plate(pos, tangent * span, v * span, n, tint, glint, weight)
      }
    }
  }

  // One held note. Three overtones shed from the casting muzzle
  // as the breath catches. Keep the ground response local to the feet.
  mutating func howl(
    _ beat: BattleBeat, _ root: V, _ mouth: V, _ axis: V, _ view: V, _ height: Float
  ) {
    let t = beat.age
    guard t > 60, t < 201 else { return }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let unit = min(1.21, max(0.77, length(mouth - root)))
    // A long neck can be coiled above the mouth during the first two
    // overtones. Let those waves clear the crest before they break up.
    let reach = min(1.74, max(0, height - (mouth.y - root.y) - 0.38))
    let swell = beat.timeline.envelope(.announce, 60, 87, 137, 176)
    let direction = normalize(up + axis * 0.48)
    let back = cross(side, direction)
    let first = vertices.count
    for i in 0..<3 {
      let age = t - 60 - 29 * Float(i)
      guard age > 0, age < 77 else { continue }
      let phase = age / 77
      let strength = i == 1 ? Float(1) : 0.76
      let light = strength * smooth(age, 0, 14) * (1 - smooth(age, 36, 77))
      let lift = reach * smooth(phase, 0, 0.59)
      let center = mouth + direction * (unit * (0.053 + 0.91 * phase) + lift)
      let span = unit * (0.08 + 0.81 * pow(phase, 0.76)) + 0.24 * lift
      let spread = 0.42 * sin(.pi * phase)
      for flank: Float in [-1, 1] {
        var points = [V]()
        var widths = [V]()
        var wake = [V]()
        for j in 0...16 {
          let u = Float(j) / 16
          let a = 0.06 + 2.84 * u
          let arc = side * (flank * sin(a)) - back * cos(a)
          let lift = direction * (span * (0.13 * u + spread * sin(.pi * u)))
          points.append(center + arc * span + lift)
          let edge = (arc - direction) * (unit * sin(.pi * u))
          widths.append(edge * 0.037)
          wake.append(edge * 0.115)
        }
        strip(points, wake, C(1, 0.38, 0.061, 0.45 * light), 0)
        strip(points, widths, C(1, 0.73, 0.32, light), 1)
      }
    }
    arcLight(mouth, view, unit * 0.33, C(1, 0.44, 0.11, 0.67 * swell))
    anchorPlates(from: first, at: mouth)
    let travel = smooth(t, 78, 185)
    let weight = beat.timeline.envelope(.announce, 78, 106, 121, 201)
    let foot = V(root.x, 0.063, root.z)
    let crest = foot + axis * (unit * (0.12 + 0.91 * travel))
    bend(axis, C(crest, 0.37 * weight))
    guard weight > 0 else { return }
    for sign: Float in [-1, 1] {
      var path = [V]()
      var edge = [V]()
      for j in 0...14 {
        let u = Float(j) / 14
        let angle = 1.68 * u
        let outward = side * (sign * sin(angle)) + axis * cos(angle)
        let offset = outward * unit * (0.58 + 0.91 * travel - 0.21 * u)
        path.append(foot + offset + up * (0.14 * u * travel))
        edge.append((outward - up) * (0.058 * sin(.pi * u)))
      }
      strip(path, edge, C(1, 0.77, 0.43, 0.53 * weight), 1)
    }
  }
}
