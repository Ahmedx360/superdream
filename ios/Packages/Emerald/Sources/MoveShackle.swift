import simd

// Status moves have no blink. The caster and the receiving rig share these
// cues with the ink, all measured from the completed announcement.
extension BattleBeat {
  var shackleCast: Float {
    switch move {
    case .disable: return timeline.envelope(.announce, 39, 53, 85, 119)
    case .poisonGas: return timeline.envelope(.announce, 43, 64, 94, 138)
    case .spiderWeb: return timeline.envelope(.announce, 48, 63, 76, 111)
    default: return 0
    }
  }

  var shackleHold: Float {
    guard !missed else { return 0 }
    switch move {
    case .disable: return timeline.envelope(.announce, 85, 91, 131, 170)
    case .poisonGas: return timeline.envelope(.announce, 103, 135, 156, 212)
    case .spiderWeb: return timeline.envelope(.announce, 153, 166, 252, 324)
    default: return 0
    }
  }

  func poseDisable(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let still = timeline.envelope(.announce, 6, 36, 40, 55)
      p.position += forward * (0.095 * force - 0.055 * still)
      p.tilt += 0.22 * still - 0.11 * force
      p.action.x += 0.18 * still
      p.action.y += 0.21 * force
    } else {
      // Start to answer the stare. Arrest the step as the lids meet.
      let step = timeline.envelope(.announce, 61, 84, 85, 91)
      let check = timeline.envelope(.announce, 85, 91, 92, 104)
      let shake = timeline.envelope(.announce, 134, 149, 152, 184)
      p.position += forward * (0.074 * step - 0.054 * pressure)
      p.tilt += 0.13 * step - 0.16 * pressure - 0.09 * check
      p.action.x += 0.14 * pressure
      p.action.z -= 0.10 * check
      p.yaw += 0.16 * check + 0.15 * shake * sin((age - 134) * 0.24)
    }
  }

  func posePoisonGas(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let inhale = timeline.envelope(.announce, 5, 37, 43, 64)
      p.position += forward * (0.14 * force - 0.08 * inhale)
      p.tilt += 0.24 * force - 0.19 * inhale
      p.action.y += 0.3 * inhale + 0.15 * force
      p.action.x += 0.16 * force
      p.yaw += 0.12 * force * sin((age - 60) * 0.066)
    } else {
      let cough =
        timeline.envelope(.announce, 140, 147, 149, 164)
        + 0.58 * timeline.envelope(.announce, 169, 175, 177, 196)
      p.position -= forward * (0.12 * pressure)
      p.yaw += 0.35 * pressure
      p.tilt += 0.34 * cough - 0.14 * pressure
      p.action.x += 0.32 * cough
      p.action.z -= 0.12 * pressure
    }
  }

  func poseSpiderWeb(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let coil = timeline.envelope(.announce, 9, 43, 48, 65)
      let haul = timeline.envelope(.announce, 125, 159, 172, 222)
      p.position += forward * (0.21 * force - 0.11 * coil - 0.15 * haul)
      p.yaw += 0.46 * coil - 0.22 * force
      p.tilt += 0.25 * force - 0.24 * haul
      p.action.x += 0.27 * coil + 0.16 * haul
      p.action.y += 0.29 * force
    } else {
      let snag = timeline.envelope(.announce, 88, 101, 110, 146)
      let tug = timeline.envelope(.announce, 190, 216, 218, 231)
      let catchBack = timeline.envelope(.announce, 218, 232, 235, 263)
      p.position += forward * (0.09 * pressure - 0.08 * snag - 0.13 * tug)
      p.tilt += 0.14 * pressure - 0.16 * snag - 0.28 * tug + 0.1 * catchBack
      p.action.x += 0.24 * pressure + 0.11 * catchBack
      p.yaw -= 0.25 * tug
    }
  }
}

extension BattleInk {
  mutating func disableLids(_ b: BattleBeat, _ target: V, _ view: V, _ right: V, _ vertical: V) {
    let t = b.age
    let light = b.timeline.envelope(.announce, 51, 68, 128, 159)
    guard light > 0 else { return }
    let close = smooth(t, 84, 91)
    let open = smooth(t, 57, 76) * (1 - close)
    let center = target + view * 0.51 + vertical * (0.58 - 0.09 * close)
    let span = 0.42 * light * (1 - 0.17 * smooth(t, 91, 103))
    let first = vertices.count
    let stitch = b.timeline.envelope(.announce, 89, 96, 122, 143)
    let tug = b.timeline.envelope(.announce, 85, 91, 92, 104)
    let shadow = C(0.094, 0.017, 0.18, 0.83 * light)
    for sign: Float in [-1, 1] {
      var points = [V]()
      var widths = [V]()
      for i in 0...12 {
        let x = Float(i) / 6 - 1
        let arc = 1 - x * x
        let height = sign * (0.185 * open + 0.014 * close) * arc - 0.056 * arc * tug
        points.append(center + right * (span * x) + vertical * height)
        widths.append(vertical * (0.068 * arc))
      }
      strip(points, widths.map { $0 * 1.1 }, shadow, 0)
      strip(points, widths.map { $0 * 0.65 }, C(0.73, 0.36, 1, light), 1)
    }
    // The last blink pulls the seam taut. A pair of gold stitches cross
    // while the aborted step is held, and slip off as the head shakes.
    if open > 0 {
      let d = vertical * (0.177 * open)
      strip(
        [center - d, center, center + d], [.zero, right * 0.081, .zero],
        C(1, 0.51, 0.24, light), 1)
    }
    if stitch > 0 {
      let latch = center - vertical * (0.056 * tug)
      for sign: Float in [-1, 1] {
        let d = vertical * (0.167 * stitch) + right * (sign * 0.12 * stitch)
        let w = right * 0.045 - vertical * (sign * 0.033)
        strip([latch - d, latch, latch + d], [.zero, w * 1.54, .zero], shadow, 0)
        strip([latch - d, latch, latch + d], [.zero, w, .zero], C(1, 0.56, 0.17, light), 1)
      }
      arcLight(latch, view, 0.26, C(1, 0.26, 0.19, 0.61 * tug))
    }
    anchorPlates(from: first, at: center)
  }

  // A heavy gas hugs the ground first. The two edges curl back up the
  // flanks and leave a trail of tiny, short-lived bubbles in the updraft.
  mutating func poisonUndertow(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ right: V, _ vertical: V,
    _ cast: (mouth: V, rise: Float)
  ) {
    guard b.age > 48, b.age < 227 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let mouth = cast.mouth
    let floor = V(target.x, root.y + 0.14, target.z)
    let orchid = V(0.72, 0.24, 0.91)
    let wine = V(0.145, 0.018, 0.22)
    for i in 0..<20 {
      let k = Float(i)
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let age = b.age - 48 - k * 2.85
      let density = smooth(age, 0, 7) * (1 - smooth(age, 88, 143 - k * 1.5))
      guard density > 0 else { continue }
      let run = 1 - pow(1 - min(age / 85, 1), 1.58)
      let sink = smooth(age, 0, 36)
      let turn = smooth(age, 42, 125)
      let phase = 0.84 * k + 5.1 * turn
      let reach = (0.16 + 0.31 * run + 0.14 * cast.rise) * smooth(age, 8, 58)
      let lift = turn * (0.67 + 0.18 * sin(phase) + 0.57 * cast.rise)
      let curl = 0.47 + 2.08 * turn + 0.49 * cos(phase)
      var p = mouth + (floor - mouth) * run
      p.y = mouth.y + (floor.y - mouth.y) * sink + lift
      p += across * (side * reach * sin(curl))
      p -= axis * (reach * cos(curl) * 0.83)
      if i == 0 {
        let rush = b.timeline.envelope(.announce, 61, 82, 112, 159)
        let flank = across * (reach * 0.9)
        if rush > 0 { bend(axis, C(p + flank, 0.42 * rush), C(p - flank, 0.42 * rush)) }
      }
      let r = 0.074 + 0.35 * run + 0.06 * sin(phase) * turn
      let shade = wine + (orchid - wine) * (0.18 + 0.14 * sin(phase))
      let thickness = r * (0.56 + 0.55 * turn + 0.32 * (1 - sink))
      vaporLobe(
        p, right, vertical, V2(r, thickness), shade, orchid, 0.63 * density, 1.67 * k + 0.018 * age)
    }
    for i in 0..<11 {
      let k = Float(i)
      let u = (b.age - 104 - k * 5.7) / (38 + 12 * cos(3.1 * k))
      guard u > 0, u < 1 else { continue }
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let drift = side * (0.49 + 0.14 * sin(k * 2.06 + u * 6))
      let p = floor + across * drift - axis * 0.34 + up * (u * (0.95 + cast.rise) + 0.12)
      let burst = smooth(u, 0.78, 0.95)
      let r = (0.05 + 0.023 * sin(k * 1.38)) * (1 + 0.52 * burst)
      let tint = C(0.95, 0.52, 1, smooth(u, 0, 0.23) * (1 - burst))
      func corner(_ x: Float, _ y: Float) -> Vertex {
        Vertex(position: p + (right * x + vertical * y) * r, color: tint, brush: C(x, y, 12, 0))
      }
      let a = corner(-1, -1)
      let c = corner(1, 1)
      vertices.append(contentsOf: [a, corner(1, -1), c, c, corner(-1, 1), a])
    }
  }

  mutating func spiderLoom(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ right: V
  ) {
    let t = b.age
    guard t > 56, t < 324 else { return }
    let up = V(0, 1, 0)
    // Keep the weave broad even when looking across the lane.
    let across = right * b.side
    func width(_ line: V, _ radius: Float) -> V {
      let normal = cross(view, line)
      return normal * (radius / max(0.001, length(normal)))
    }
    let mouth = root + axis * 0.32 + up * 0.46
    let hub = V(target.x, root.y + 0.45, target.z) - axis * 0.27
    let tension = b.shackleHold
    let silk = C(0.74, 0.91, 1, 0.87 * (1 - smooth(t, 257, 324)))
    if t < 183 {
      let travel = smooth(t, 56, 89)
      let tip = mouth + (hub - mouth) * travel
      let sag = sin(.pi * travel) * 0.16 - 0.11 * (1 - tension) * travel
      let w = up * (0.017 * (1 - smooth(t, 162, 183)))
      strip([mouth, (mouth + tip) * 0.5 + up * sag, tip], [.zero, w, w], silk, 0)
    }
    guard t > 89 else { return }
    // Seven stays, two rooted in the floor. The cross threads are sewn
    // around them in order. Slack bows inward until the caster leans back.
    func stay(_ i: Int) -> V {
      let a = Float(i % 7) * (2 * .pi / 7)
      let h = cos(a)
      let width = 0.72 + 0.075 * sin(3 * a)
      let y = i % 7 == 3 || i % 7 == 4 ? -0.45 : h * 0.65
      return across * (width * sin(a)) + up * y + axis * (0.33 + 0.15 * h)
    }
    for i in 0..<7 {
      let a = stay(i)
      let z = stay(i + 1)
      let spread = smooth(t - Float(i) * 2, 89, 114)
      guard spread > 0 else { continue }
      let w = width(a, 0.009)
      strip([hub, hub + a * spread], [w, w * 0.6], silk, 0)
      for ring in 0..<2 {
        let start = 114 + Float(i + ring * 7) * 3
        let sewn = smooth(t, start, start + 5)
        guard sewn > 0 else { continue }
        let radius: Float = ring == 0 ? 0.42 : 0.78
        let edge = (z - a) * radius
        let base = hub + a * radius
        let bow = (a + z) * (0.082 - 0.06 * tension)
        let mid = base + edge * (0.5 * sewn) - bow * (sewn * (2 - sewn))
        let end = base + edge * sewn - bow * (4 * sewn * (1 - sewn))
        let thread = width(edge, 0.006)
        strip([base, mid, end], [thread, thread, thread], silk, 0)
      }
    }
  }
}
