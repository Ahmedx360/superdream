import simd

extension BattleBeat {
  // The announcement freezes on the HP write. Finish the last three kernels
  // already in the air at that instant, preserving their six-frame spacing.
  // An unusually early result compresses the lead-in to five display ticks.
  fileprivate var firstKernel: Float { max(54, ceilf(age / 6) * 6) }
  fileprivate var seedTime: Float {
    age + max(0, impact) + max(0, firstKernel - age - 5) * smooth(impact, 0, 5)
  }
  fileprivate var seedKick: Float {
    let phase = age.truncatingRemainder(dividingBy: 6) + max(0, impact)
    return smooth(phase, 0, 1.4) * (1 - smooth(phase, 1.4, 5.7)) * smooth(age, 30, 36)
  }
  fileprivate var volleyWeight: Float {
    1 - smooth(age, 235, 263) * (1 - smooth(impact, 0, 3))
  }
  // The first hundred announcement units pass in about nineteen ticks.
  // Give the planted foot that whole beat to cut and lift the bank.
  fileprivate var mudTime: Float {
    min(age, 104) * 0.5 + max(0, age - 104) + max(0, impact)
  }
  fileprivate var mudContact: Float { impact - 3 }

  func poseVolley(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let lateral = V2(forward.y, -forward.x)
    switch move.rawValue {
    case "mud-slap":
      if casting {
        let t = mudTime
        // Dig in on one side, sweep through the leading foot, then catch
        // the weight on the other side a beat after the mud lets go.
        let stay = 1 - smooth(impact, 1, 27)
        let load = smooth(t, 7, 39) * (1 - smooth(t, 40, 55)) * stay
        let swing = smooth(t, 39, 59) * (1 - smooth(t, 68, 115)) * stay
        let kick = smooth(t, 43, 53) * (1 - smooth(t, 56, 72)) * stay
        let plant = smooth(t, 61, 69) * (1 - smooth(t, 70, 88)) * stay
        p.position += forward * (0.23 * swing - 0.12 * load)
        p.position += lateral * (0.075 * swing - 0.068 * load)
        p.yaw += 0.57 * swing - 0.78 * load
        p.tilt = 0.22 * load - 0.21 * kick + 0.095 * plant
        p.lift = 0.13 * kick + 0.042 * load
        p.action.x = 0.23 * load + 0.15 * plant
        p.action.y = kick
        p.action.z = 0.11 * load - 0.13 * swing
        return true
      }
      let h = mudContact
      guard h >= 0, !missed else { return true }
      let cue = MoveTimeline(age: age, hit: h)
      let slap = cue.envelope(.hit, 0, 3, 4, 13)
      let skid = cue.envelope(.hit, 0, 10, 15, 33)
      let plant = cue.envelope(.hit, 10, 15, 16, 27)
      let shake = sin((h - 14) * 0.64) * cue.envelope(.hit, 12, 17, 20, 32)
      p.position -= forward * (0.32 * skid)
      p.position += lateral * (0.095 * skid)
      p.yaw += 0.38 * slap - 0.17 * shake
      p.tilt = -0.22 * slap + 0.16 * plant
      let u = min(1, h / 14)
      p.lift = 0.49 * u * (1 - u) + 0.032 * plant
      p.action.x = 0.18 * slap + 0.22 * plant
      p.action.z = -0.17 * slap + 0.073 * shake
      p.flash = 0.26 * (1 - smooth(h, 1, 6))
    case "bullet seed":
      if casting {
        let stay = (1 - smooth(impact, 1, 23)) * (1 - smooth(age, 235, 263))
        let inhale = timeline.envelope(.announce, 5, 28, 28, 38) * stay
        let fire = smooth(age, 27, 36) * stay
        let kick = seedKick * fire
        p.position += forward * (0.13 * fire - 0.09 * inhale - 0.061 * kick)
        p.tilt = 0.11 * fire - 0.14 * inhale - 0.089 * kick
        p.lift = 0.04 * inhale + 0.034 * fire + 0.014 * kick
        p.yaw += 0.052 * sin(age * .pi / 12) * fire
        p.action.x = 0.18 * inhale + 0.076 * kick
        p.action.y = 0.65 * fire + 0.31 * kick
        return true
      }
      let h = seedTime - firstKernel
      guard impact >= 0, h >= 0, !missed else { return true }
      // Two alternating shoulder checks, then the heaviest kernel breaks
      // the stance. Leave enough time to land before recovery retires.
      let cue = MoveTimeline(age: age, hit: h)
      let a = cue.envelope(.hit, 0, 2, 2, 6)
      let b = cue.envelope(.hit, 6, 8, 8, 12)
      let c = cue.envelope(.hit, 12, 15, 16, 23)
      let step = 0.077 * smooth(h, 0, 4) + 0.072 * smooth(h, 6, 10) + 0.16 * smooth(h, 12, 19)
      let land = cue.envelope(.hit, 21, 24, 24, 31)
      p.position -= forward * (step * (1 - smooth(h, 21, 32)))
      p.yaw += 0.14 * (a - b) + 0.10 * c
      p.tilt = -0.106 * (a + b) - 0.20 * c + 0.105 * land
      let u = min(1, max(0, (h - 12) / 12))
      p.lift = 0.54 * u * (1 - u) + 0.024 * (a + b + land)
      p.action.x = 0.14 * (a + b + c) + 0.17 * land
      p.action.z = 0.119 * (b - a - c)
      p.flash = 0.21 * (a + b) + 0.32 * c
    default: return false
    }
    if knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.52 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  mutating func drawVolley(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let mud = beat.move.rawValue == "mud-slap"
    guard mud || beat.move.rawValue == "bullet seed" else { return false }
    guard !beat.missed, beat.impact < 37 else { return true }

    // BattleInk supplies the pitched, moving chest. Undo just our own motion
    // in local +Z forward coordinates so free fragments stay on their arcs.
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    var victim = Pose(position: .zero, yaw: 0)
    _ = beat.poseVolley(&victim, forward: V2(0, -1), casting: false)
    let facing = axis * cos(victim.yaw) + side * sin(victim.yaw)
    let offset = side * victim.position.x + axis * victim.position.y + up * victim.lift
    let pitch = up * (cos(victim.tilt) - 1) - facing * sin(victim.tilt)
    let chest = target - offset - pitch * 0.52
    let face = chest - axis * (beat.side > 0 ? 0.765 : 0.47) + up * (beat.side > 0 ? 0.06 : 0.29)
    var actor = Pose(position: .zero, yaw: 0)
    _ = beat.poseVolley(&actor, forward: V2(0, 1), casting: true)
    let base = root - side * actor.position.x - axis * actor.position.y - up * actor.lift
    if mud {
      mudSlap(beat, base, face - side * (0.092 * beat.side), target - chest, axis, side, view)
    } else {
      bulletSeed(beat, base, actor, face, axis, side, view)
    }
    return true
  }

  private mutating func volleyShadow(_ p: V, _ axis: V, _ size: Float) {
    guard size > 0.005 else { return }
    let center = V(p.x, 0.018, p.z)
    let across = cross(axis, V(0, 1, 0))
    let shade = C(0.043, 0.019, 0.012, 0.60 / (1 + p.y))
    var prior = center + axis * size
    for i in 1...10 {
      let a = Float(i) * .pi / 5
      let next = center + (axis * cos(a) + across * (0.61 * sin(a))) * size
      vertices.append(Vertex(position: center, color: shade))
      vertices.append(Vertex(position: prior, color: .zero))
      vertices.append(Vertex(position: next, color: .zero))
      prior = next
    }
  }
}

extension BattleInk {
  // A viscous bead has a round leading edge and a pinched tail. Sweep
  // the same section low and wide on landing, retaining the wet highlight.
  private mutating func clay(
    _ p: V, _ spine: V, _ width: V, _ height: Float, _ phase: Float, _ view: V
  ) {
    guard height > 0.001, length_squared(spine) > 0.000001 else { return }
    let crown = normalize(cross(spine, width)) * height
    let large = length_squared(width) > 0.009
    let slices = large ? 12 : 7
    let rings = large ? 6 : 4
    let sun = V(0.386, 0.816, -0.429)
    let glint = normalize(sun + view)
    let front = spine / length_squared(spine)
    let across = width / length_squared(width)
    let top = crown / (height * height)
    func surface(_ i: Int, _ z: Float, _ radius: Float) -> Vertex {
      let a = Float(i % slices) * 2 * .pi / Float(slices)
      let x = cos(a)
      let y = sin(a)
      let lobe = 1 + 0.085 * sin(3 * a + phase) + 0.055 * cos(5 * a - phase)
      let rim = (width * x + crown * y) * (lobe * radius * (0.93 + 0.22 * z))
      var point = p + spine * (z - 0.19 * min(0, z) * z) + rim
      point.y = max(0.012, point.y)
      // Inverse scale keeps the normals on the stretched surface.
      let n = normalize(front * z + (across * x + top * y) * radius)
      let key = smooth(dot(n, sun), -0.32, 0.73)
      let wet = smooth(dot(n, glint), 0.86, 0.993) * min(1, height * 1.61 / length(width))
      let clay = V(0.071, 0.021, 0.011) + V(0.35, 0.121, 0.032) * key
      return Vertex(position: point, color: C(clay + V(0.84, 0.71, 0.48) * wet * wet, 1))
    }
    // Ink reads scene depth but doesn't write it. Keep only the near shell.
    func visible(_ a: Vertex, _ b: Vertex, _ c: Vertex) -> Bool {
      dot(cross(b.position - a.position, c.position - a.position), view) > 0
    }
    var lower = [Vertex](repeating: surface(0, -1, 0), count: slices)
    let nose = surface(0, 1, 0)
    for j in 1...rings {
      let angle = Float(j) * .pi / Float(rings)
      var a = lower[0]
      let first = a
      let start = j == rings ? nose : surface(0, -cos(angle), sin(angle))
      var b = start
      for i in 1...slices {
        let c = i == slices ? first : lower[i]
        let d = j == rings || i == slices ? start : surface(i, -cos(angle), sin(angle))
        if visible(a, c, d) { vertices.append(contentsOf: [a, c, d]) }
        if visible(d, b, a) { vertices.append(contentsOf: [d, b, a]) }
        lower[i - 1] = b
        a = c
        b = d
      }
    }
  }

  // The toe draws a crescent. Build up the bank ahead of the cut, with
  // a narrow wet lip catching the sun and a dark channel behind it.
  private mutating func furrow(
    _ soil: V, _ axis: V, _ side: V, _ cut: Float, _ scrape: Float, _ depth: Float
  ) {
    guard cut > 0, depth > 0 else { return }
    let shade = C(0.055, 0.016, 0.008, depth)
    let earth = C(0.24, 0.072, 0.017, depth)
    let rim = C(0.67, 0.34, 0.123, depth)
    var back = soil - side * 0.45 - axis * 0.22
    var low = back
    var high = back
    var lip = back
    var front = back
    for i in 1...18 {
      let f = Float(i) / 18
      let u = f * cut
      let x = 0.90 * u - 0.45
      let p = soil + side * x - axis * (1.09 * x * x)
      let width = 4 * f * (1 - f) * cut * depth
      let rise = width * (0.052 + 0.185 * scrape) * (1 + 0.19 * sin(u * 22))
      let a = p - axis * (0.23 * width)
      let b = p - axis * (0.024 * width)
      let c = p + axis * (0.114 * width) + V(0, rise, 0)
      let d = c + axis * (0.038 * width) - V(0, 0.11 * rise, 0)
      let e = p + axis * (0.22 * width)
      quad(back, a, b, low, earth, shade)
      quad(low, b, c, high, shade, earth)
      quad(high, c, d, lip, rim, earth)
      quad(lip, d, e, front, earth, shade)
      (back, low, high, lip, front) = (a, b, c, d, e)
    }
  }

  private mutating func mudSlap(
    _ beat: BattleBeat, _ base: V, _ face: V, _ recoil: V, _ axis: V, _ side: V, _ view: V
  ) {
    let t = beat.mudTime
    let h = beat.mudContact
    let up = V(0, 1, 0)
    let weight = beat.volleyWeight
    guard t > 23 || beat.impact >= 0, weight > 0 else { return }
    let soil = V(base.x, 0.038, base.z) + axis * 0.54
    let scoop = smooth(t, 28, 54)
    let scrape = smooth(t, 26, 42) * (1 - smooth(t, 49, 71)) * (1 - smooth(h, 0, 8))
    let foot = soil + side * (0.69 * scoop - 0.39)
    let depth = (1 - smooth(t, 73, 123)) * (1 - smooth(h, 3, 18))
    furrow(soil, axis, side, smooth(t, 23, 54), scrape, depth)

    // Keep a short descending stroke in reserve for the HP edge. The
    // trailing lip follows the same parabola, breaking into slower grit.
    let flight = max(0, beat.mudTime - max(0, beat.impact) - 47)
    let drift = 0.86 * min(1, flight / 101)
    let close = min(1, max(0, beat.impact / 3))
    let travel = drift + (1 - drift) * close
    let airborne = max(close, smooth(t, 33, 51)) * weight
    let start = soil + up * (0.10 + 0.085 * scoop) - side * 0.12
    let bow = up * 0.76 + side * 0.26
    let delta = face - start
    func path(_ u: Float) -> V {
      start + delta * u + bow * (4 * u * (1 - u))
    }
    let head = path(travel)
    if airborne > 0, h < 7 {
      volleyShadow(head, axis, 0.4 * airborne * (1 - smooth(h, 0, 3)))
      let pull = smooth(t, 46, 66)
      let roll = 0.6 + travel * 3.7
      for i in (0..<14).reversed() {
        let k = Float(i)
        let lip = i < 5
        let lag = lip ? 0.034 * k : 0.115 + 0.025 * (k - 5)
        let delay = lag * 14
        let scale = airborne * (1 - smooth(h, delay, delay + 2.4))
        guard scale > 0 else { continue }
        let catchUp = smooth(h, -3, delay)
        let u = max(0, travel - lag * pull * (1 - catchUp))
        let tangent = normalize(delta + bow * (4 - 8 * u))
        let across = normalize(cross(up, tangent))
        let angle = roll + (lip ? 0.43 : 2.4) * k
        let reach = lip ? 0.024 * k : 0.16 + 0.12 * abs(sin(k * 4))
        let spread = reach * pull * (1 - 0.62 * catchUp)
        let offset = across * cos(angle) + cross(tangent, across) * sin(angle)
        let pos = path(u) + offset * spread
        let r = (lip ? 0.168 - 0.024 * k : 0.038 + 0.018 * sin(13 * k)) * scale
        let stretch = lip ? 1.14 + pull * (0.28 + k * 0.17) : 1.43
        clay(pos, tangent * (stretch * r), across * (1.19 * r), r, angle, view)
      }
    }
    let wave = smooth(h, 0, 16)
    let force = (1 - smooth(h, 4, 24)) * smooth(h, -1, 3)
    bend(
      axis, C(foot, 0.51 * scrape), C(head, 0.44 * airborne * (1 - smooth(h, 0, 5))),
      C(face + axis * (1.17 * wave), 0.78 * force))
    guard h >= 0 else { return }
    let normal = normalize(axis - up * 0.46)
    illuminate(Impact(source: C(face, h + 1), impulse: C(normal, 0.65), tint: C(1, 0.49, 0.13, 1)))

    // The part that sticks rides the flinch, then slides off during the
    // shake. Droplets outside that patch have already left the body.
    let smear = smooth(h, 0, 3) * (1 - smooth(h, 7, 17))
    if smear > 0 {
      let slide = smooth(h, 4, 23)
      let p = face + recoil - axis * 0.045 - up * (0.07 + 0.36 * slide)
      clay(p, axis * (0.104 * smear), side * (0.247 * smear), 0.126 * smear, h * 0.14, view)
      for i in -1...1 {
        let k = Float(i)
        let drip = p + side * (0.115 * k) - up * (0.078 + 0.16 * slide)
        let extent = (0.083 + 0.043 * cos(4 * k)) * smear
        clay(drip, -up * extent, side * (0.047 * smear), 0.076 * smear, k, view)
      }
    }
    // Two unequal fans shear sideways off the wet patch. Heavy pieces
    // skid first, then the finer spray catches up and settles between them.
    for i in 0..<16 {
      let k = Float(i)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let age = h - Float(i % 5) * 0.66
      guard age > 0 else { continue }
      let life = 11 + 0.54 * k + 5 * abs(sin(k * 1.67))
      let u = min(1, age / life)
      let a = 1.12 * sin(k * 2.12) - 0.27
      let out = side * (sign * cos(a)) + axis * sin(a)
      let range = 0.59 + 0.64 * abs(sin(k * 3.8))
      let r = (0.071 - 0.0029 * k + 0.009 * cos(k * 4.16)) * smooth(age, 0, 1.4)
      let rise = 0.0048 * life * life
      let y = (0.027 - face.y) * u + rise * u * (1 - u)
      let skid = smooth(age, life - 1, life + 3)
      let p = face + out * (0.09 + range * u + 0.105 * skid) + up * y
      let squash = smooth(age, life - 1.7, life + 1.1)
      let scale = r * (1 - smooth(h, 25 + sin(k), 34))
      let v = normalize(out * range + up * (0.027 - face.y + rise * (1 - 2 * u)))
      let long =
        v * ((1.43 + 1.07 * (1 - smooth(age, 1, 6))) * (1 - squash)) + out * (2.07 * squash)
      let wide = cross(up, out) * (scale * (0.79 + 0.6 * squash))
      volleyShadow(p, out, scale * (1 + 1.65 * squash))
      clay(p, long * scale, wide, scale * (1 - 0.64 * squash), k + u * 4, view)
    }
  }
}

extension BattleInk {
  // A rounded yellow pea, with a green heel and a shallow cleft. Keep
  // the highlight on the sunward cheek as the seam rolls underneath it.
  private mutating func kernel(_ p: V, _ dir: V, _ turn: Float, _ r: Float, _ view: V) {
    guard r > 0.002 else { return }
    let side = normalize(cross(V(0, 1, 0), dir))
    let top = cross(dir, side)
    let sun = V(0.386, 0.816, -0.429)
    let glint = normalize(sun + view)
    func cheek(_ radial: V, _ z: Float, _ radius: Float, _ seam: Float) -> Vertex {
      let n = radial * radius + dir * z
      let key = smooth(dot(n, sun), -0.55, 0.72)
      let shine = smooth(dot(n, glint), 0.76, 0.99)
      let hull = V(0.21, 0.071, 0.006) + V(0.86, 0.73, 0.055) * key
      let gold = hull * seam + V(0.48, 0.48, 0.64) * shine
      let color = z < -0.8 ? V(0.10, 0.30, 0.011) : gold
      let offset = dir * (1.09 * z) + radial * (radius * (0.8 + 0.2 * seam))
      return Vertex(position: p + offset * r, color: C(color, 1))
    }
    let heel = cheek(.zero, -1, 0, 1)
    let nose = cheek(.zero, 1, 0, 1)
    func ring(_ i: Int) -> (Vertex, Vertex, Vertex) {
      let angle = Float(i % 10) * .pi / 5 + turn
      let radial = side * cos(angle) + top * sin(angle)
      let seam: Float = i % 5 == 0 ? 0.49 : 1
      return (
        cheek(radial, -0.67, 0.74, seam),
        cheek(radial, 0, 1, seam),
        cheek(radial, 0.67, 0.74, seam)
      )
    }
    func visible(_ a: Vertex, _ b: Vertex, _ c: Vertex) -> Bool {
      dot(cross(b.position - a.position, c.position - a.position), view) > 0
    }
    var (a, b, c) = ring(0)
    for i in 1...10 {
      let (d, e, f) = ring(i)
      if visible(heel, d, a) { vertices.append(contentsOf: [heel, d, a]) }
      if visible(a, d, e) { vertices.append(contentsOf: [a, d, e, e, b, a]) }
      if visible(b, e, f) { vertices.append(contentsOf: [b, e, f, f, c, b]) }
      if visible(c, f, nose) { vertices.append(contentsOf: [c, f, nose]) }
      (a, b, c) = (d, e, f)
    }
  }

  // Split hulls have a sprung central vein and two curled, differently lit
  // halves. The hinge opens at the muzzle and tumbles freely after impact.
  private mutating func husk(_ base: V, _ tip: V, _ bow: V, _ width: V, _ gold: Bool) {
    let dark = gold ? C(0.39, 0.092, 0.008, 1) : C(0.019, 0.17, 0.034, 1)
    let mid = gold ? C(1, 0.52, 0.018, 1) : C(0.21, 0.64, 0.017, 1)
    let light = gold ? C(1, 0.96, 0.42, 1) : C(0.83, 1, 0.17, 1)
    var left = base
    var right = base
    var rib = base
    for i in 1...4 {
      let u = Float(i) * 0.25
      let open = 4 * u * (1 - u)
      let p = base + (tip - base) * u + bow * open
      let l = p - width * open
      let r = p + width * open
      let ridge = p + bow * (0.48 * open)
      quad(left, l, ridge, rib, dark, mid)
      quad(rib, ridge, r, right, light, mid)
      left = l
      right = r
      rib = ridge
    }
  }

  private mutating func bulletSeed(
    _ beat: BattleBeat, _ base: V, _ actor: Pose, _ face: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let time = beat.seedTime
    let weight = beat.volleyWeight
    guard time > 12, weight > 0 else { return }
    func mouth(_ p: Pose) -> V {
      let root = base + side * p.position.x + axis * p.position.y + up * p.lift
      let aim = axis * cos(p.yaw) + side * sin(p.yaw)
      let y: Float = beat.side > 0 ? 0.87 : 0.52
      let z: Float = beat.side > 0 ? 0.59 : 0.82
      return root + aim * (z * cos(p.tilt) + y * sin(p.tilt))
        + up * (y * cos(p.tilt) - z * sin(p.tilt))
    }
    let charge = smooth(time, 12, 31) * (1 - smooth(beat.impact, 0, 11)) * weight
    if charge > 0 {
      let open = beat.seedKick
      let muzzle = mouth(actor)
      for i in 0..<5 {
        let angle = Float(i) * 1.25664 + time * 0.071
        let out = side * cos(angle) + up * sin(angle)
        let base = muzzle + out * (0.049 * charge)
        let tip = base + (axis * (0.22 - 0.12 * open) + out * (0.071 + 0.132 * open)) * charge
        husk(base, tip, out * (0.044 * charge), cross(axis, out) * (0.046 * charge), false)
      }
    }

    var fronts = [C](repeating: .zero, count: 3)
    for i in 0..<3 {
      let arrival = beat.firstKernel + 6 * Float(i)
      let h = time - arrival
      let k = arrival / 6
      let lane: Float = Int(k).isMultiple(of: 2) ? 1 : -1
      let step = min(0.075 * Float(i), 0.0125 * max(0, beat.impact - max(0, h)))
      let mark = face + side * (0.137 * lane) + up * (0.10 * sin(k * 1.57 + 0.7)) + axis * step
      if h < 0 {
        let u = 1 + h / 18
        guard u > 0 else { continue }
        // Sample the mouth at release. Later kicks should move only the
        // open husk, never slow down an earlier shot.
        let release = BattleBeat(move: beat.move, side: beat.side, age: arrival - 18)
        var pose = Pose(position: .zero, yaw: 0)
        _ = release.poseVolley(&pose, forward: V2(0, 1), casting: true)
        let muzzle = mouth(pose)
        let curl = up * (0.075 + 0.126 * lane) + side * (0.118 * lane)
        let delta = mark - muzzle
        let pos = muzzle + delta * u + curl * (4 * u * (1 - u))
        let dir = normalize(delta + curl * (4 - 8 * u))
        let turn = k * 2.41 + 4.2 * u
        let size = smooth(u, 0, 0.085) * weight
        let finish: Float = i == 2 && beat.impact >= 0 ? smooth(h, -9, -2) : 0
        let r = (0.111 + 0.014 * finish) * size
        fronts[i] = C(pos, 0.29 * size)
        volleyShadow(pos, axis, r * 1.97)
        // A short pair of tapered green vanes winds off the trailing seam.
        let tangent = normalize(cross(up, dir))
        let wing = tangent * cos(turn) + cross(dir, tangent) * sin(turn)
        // As the second shell cracks, tuck the last pair of vanes
        // against the heavier seed. Leave its gold nose clear for contact.
        let tuck: Float = i == 2 && beat.impact >= 0 ? smooth(h, -6, -1) : 0
        let length = min(0.29, 1.52 * u) * size * (1 - 0.65 * tuck)
        for sign: Float in [-1, 1] {
          let out = wing * sign
          let root = pos - dir * (0.69 * r) + out * (0.43 * r)
          let tip = root - dir * length + cross(dir, out) * (0.29 * length)
          husk(root, tip, out * (0.13 * length), cross(dir, out) * (0.38 * r), false)
        }
        kernel(pos, dir, turn, r, view)
      } else if beat.impact >= 0 {
        let power: Float = i == 2 ? 0.72 : 0.54
        illuminate(
          Impact(
            source: C(mark, h + 1), impulse: C(axis, power * 0.78),
            tint: C(0.83, 1, 0.19, 1)))
        fronts[i] = C(mark + axis * smooth(h, 0, 13), power * (1 - smooth(h, 0, 14)))
        crackKernel(mark, axis, side * lane, h, power)
      }
    }
    bend(axis, fronts[0], fronts[1], fronts[2])
  }

  private mutating func crackKernel(
    _ mark: V, _ axis: V, _ side: V, _ h: Float, _ power: Float
  ) {
    guard h < 15 else { return }
    let up = V(0, 1, 0)
    // One split hull skips across the shoulder. The smaller half peels
    // back, leaving the incoming lane clear for the next pea.
    for j in 0..<5 {
      let k = Float(j)
      let age = h - 0.32 * k
      guard age >= 0 else { continue }
      let sign: Float = j == 1 || j == 4 ? -1 : 1
      let out = side * sign
      let lift: Float = [0.14, 0.084, -0.042, 0.061, -0.087][j]
      let velocity = out * (0.129 - 0.012 * k) + up * lift - axis * (0.029 + 0.014 * k)
      let distance = (age + 0.7) * power / (1 + 0.048 * age)
      let p = mark + velocity * distance - up * (0.0039 * age * age)
      let size = power * (1 - smooth(age, 5, 15 - k)) * smooth(p.y, 0.04, 0.18)
      guard size > 0.002 else { continue }
      let turn = k * 1.7 + age * (0.21 + 0.045 * k)
      let along = normalize(velocity)
      let normal = normalize(cross(along, axis))
      let roll = normal * cos(turn) + cross(along, normal) * sin(turn)
      let tilt = 0.68 * sin(turn)
      let long = (along * cos(tilt) + roll * sin(tilt)) * ((0.19 - 0.02 * k) * size)
      let width = cross(along, roll) * (0.073 * size)
      husk(p - long, p + long, roll * (0.058 * size), width, j == 1 || j == 2)
    }
  }
}
