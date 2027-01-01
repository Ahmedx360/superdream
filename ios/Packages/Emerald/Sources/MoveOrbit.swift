import simd

private func orbitArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

// +X is the fighter's left, +Z its own forward. The two granting stars
// seat eight ticks apart. Let each one pull a different shoulder down.
private struct CosmicAscent {
  static let first: Float = 109
  static let second = first + 8
  static let land: Float = 160
  let age, gather, rise, gold, blue, seal, plant: Float

  init(_ clock: MoveTimeline) {
    age = clock.age
    gather = clock.envelope(.announce, 4, 31, 34, 53)
    rise = clock.envelope(.announce, 34, 83, 133, 166)
    gold = clock.envelope(.announce, Self.first - 2, Self.first + 2, 112, 122)
    blue = clock.envelope(.announce, Self.second - 2, Self.second + 2, 121, 137)
    seal = clock.envelope(.announce, 118, 134, 151, 184)
    plant = clock.envelope(.announce, Self.land - 3, Self.land + 3, 165, 179)
  }

  func pose(_ side: Float) -> Pose {
    let pull = gold - blue
    let breathe = sin((age - 48) * 0.075) * rise
    let reach = orbitArc(age, 35, 84)
    let settle = orbitArc(age, 167, 201)
    var p = Pose(position: .zero, yaw: 0)
    p.position.x = side * (0.078 * breathe - 0.055 * pull)
    p.position.y = -0.096 * gather + 0.093 * rise - 0.055 * seal + 0.047 * settle
    // Drift in from the far edge with the stars, then plant before unwinding.
    if side < 0 {
      let drift = smooth(age, 26, 69) * (1 - smooth(age, 165, 199))
      p.position += V2(-0.14, 0.23) * drift
    }
    p.yaw = side * (-0.43 * gather + 0.29 * reach - 0.18 * rise + 0.21 * pull + 0.11 * seal)
    p.tilt = 0.064 * gather - 0.19 * reach - 0.081 * rise + 0.124 * blue
    p.tilt += 0.037 * plant - 0.065 * settle
    p.action.x = 0.19 * gather + 0.076 * gold + 0.12 * blue + 0.21 * plant
    p.action.y = 0.49 * reach + 0.51 * rise + 0.27 * seal
    p.action.z = side * (0.088 * breathe + 0.12 * pull)
    let drop = min(1, max(0, (age - 135) / (Self.land - 135)))
    let ascent = 0.32 * smooth(age, 33, 72) * (1 - drop * drop)
    let hitch = (0.045 * breathe - 0.056 * gold - 0.103 * blue + 0.063 * seal) * (1 - drop)
    let toe = 1.38 * (1 + 0.31 * p.action.x) * p.tilt
    p.lift = max(toe, hypotf(p.tilt, p.action.z), ascent + hitch)
    p.flash = 0.09 * reach + 0.22 * gold + 0.31 * blue + 0.14 * seal + 0.17 * plant
    return p
  }
}

private struct SpinRun {
  let age, hit, strike: Float
  let missed: Bool

  init(_ beat: BattleBeat) {
    age = beat.performanceAge
    missed = beat.missed
    hit = missed ? 0 : max(0, beat.impact)
    let ready = smooth(age, 26, 80) * (1 - smooth(age, 209, 257))
    strike = 9 - (3 * ready).rounded()
  }

  // Integrate a trapezoidal angular velocity. Even without a result the
  // top brakes to a whole turn. On a miss finish before apply's yaw blend.
  private func rotation(_ a: Float, _ h: Float) -> Float {
    func ramp(_ x: Float, _ span: Float) -> Float {
      let u = min(span, max(0, x))
      return u * (x - 0.5 * u) / span
    }
    let turns: Float = missed ? 4 : 13
    let end: Float = missed ? 96 : 254
    let brake: Float = missed ? 23 : 38
    let run = ramp(a - 22, 32) - ramp(a - end + brake, brake)
    let angle = 2 * Float.pi * turns * run / (end - 0.5 * brake - 38)
    // Carry the live phase across the HP splice. Accelerate into the
    // outside edge, shed speed on the return and spot the landing.
    let spin = angle + 0.43 * h + 0.15 * ramp(h, 5) - 0.58 * ramp(h - 9, 17)
    let last = angle + 0.58 * 17.5 - 0.15 * 2.5
    let error = atan2f(sin(last), cos(last))
    return spin - error * smooth(h, 5, 21)
  }

  // Donphan's lowest trunk pad sweeps a 1.38 tile circle. Ease off the
  // bank when it would dig in. Lifting for each passing toe would make
  // a light spinner bob several times a second on a level run.
  private func level(_ p: inout Pose) {
    let reach = 1.38 * p.scale * (1 + 0.31 * p.action.x)
    let dip = hypotf(p.tilt, p.action.z) * reach
    if dip > p.lift {
      let fraction = p.lift / dip
      p.tilt *= fraction
      p.action.z *= fraction
    }
  }

  // h < 0 walks back into announcement samples for the wake and cut grass.
  func rider(_ h: Float) -> Pose {
    let a = age + min(0, h)
    let clock = MoveTimeline(age: a, hit: h)
    let u = min(1, max(0, h / strike))
    let drive = u * u * (2 - u)
    let wait = (1 - smooth(a, 210, 260)) * (1 - drive)
    let load = clock.envelope(.announce, 3, 24, 26, 45) * wait
    let rev = smooth(a, 24, 61) * wait
    let sweep = smooth(a, 47, 101) * wait
    let lean = (a - 68) * 0.098
    let carve = orbitArc(a, 29, 101) * wait
    let snap = clock.envelope(.hit, strike, strike + 1.5, strike + 2, strike + 6)
    let leave = strike + 2
    let back = min(1, max(0, (h - leave) / (26 - leave)))
    let hop = orbitArc(h, leave, 26)
    let catchFoot = clock.envelope(.hit, 23, 26, 27, 35)
    let slash = drive * (1 - back)
    let coast = 0.17 * back * (1 - smooth(h, 26, 34))
    let spin = rotation(a, max(0, h)) - 1.02 * load + 0.20 * catchFoot
    var p = Pose(position: .zero, yaw: atan2f(sin(spin), cos(spin)))
    if h >= 26 || (h <= 0 && a >= (missed ? 96 : 254)) { p.yaw = 0.20 * catchFoot }
    // Hold a strip of daylight beyond the blades until the damage drive.
    p.position.y = -0.18 * load + 0.16 * rev + (0.36 + 0.083 * cos(lean)) * sweep
    p.position.y += 1.42 * slash + 0.059 * snap + coast - 0.047 * catchFoot
    p.position.x = 0.11 * load - 0.41 * carve + 0.146 * sin(lean) * sweep
    p.position.x -= 0.066 * slash + 0.27 * hop
    if missed {
      p.position.y += 0.98 * smooth(a, 59, 97)
      p.position.x += 0.31 * smooth(a, 48, 91)
    }

    // Field.metal banks in XY, pitches in YZ, then yaws about the sole.
    // Counter-rotate the lean so the axle banks into the turn once per
    // carve, instead of corkscrewing the whole torso on every revolution.
    let pitch = 0.11 * load + 0.084 * rev + 0.045 * slash - 0.19 * hop + 0.063 * catchFoot
    let bank = -0.18 * carve + 0.12 * sin(lean) * sweep + 0.14 * hop - 0.092 * snap
    p.tilt = pitch * cos(spin) + bank * sin(spin)
    p.action.z = pitch * sin(spin) - bank * cos(spin)
    let tuck = rev + drive * (1 - smooth(h, 15, 26))
    p.action.x = 0.21 * load + 0.13 * tuck + 0.13 * snap + 0.24 * catchFoot
    p.action.y = 0.49 * carve + 0.36 * slash + 0.52 * hop
    // apply() eases the missed pose but leaves scale to the move.
    p.scale = 1 - 0.14 * tuck * (missed ? 1 - smooth(a, 97, 144) : 1) - 0.038 * snap
    let air = 0.13 * carve + (0.14 + 0.052 * cos(lean)) * rev
    p.lift = max(0.80 * hypotf(pitch, bank), air + 0.09 * slash + 0.35 * hop)
    p.flash = 0.092 * carve + 0.17 * snap
    level(&p)
    return p
  }

  func victim(_ h: Float) -> Pose {
    let t = max(0, h - strike)
    let pinch = smooth(t, 0, 2) * (1 - smooth(t, 2, 6))
    let fly = orbitArc(t, 1, 12)
    let skid = smooth(t, 9, 12) * (1 - smooth(t, 14, 20))
    let spring = orbitArc(t, 15, 27)
    let u = min(1, t / 14)
    let shove = u * (2 - u) - smooth(t, 15, 28)
    let wrench = smooth(t, 0, 6) * (1 - smooth(t, 8, 17))
    var p = Pose(position: .zero, yaw: -0.57 * wrench + 0.21 * spring)
    p.position.y = -0.44 * shove - 0.061 * pinch
    p.position.x = -0.32 * shove - 0.078 * fly + 0.052 * spring
    p.tilt = 0.096 * pinch - 0.23 * fly + 0.079 * skid - 0.06 * spring
    p.action.z = 0.19 * fly - 0.074 * skid + 0.056 * sin(t * 1.7) * pinch
    p.action.x = 0.24 * pinch + 0.21 * skid + 0.094 * orbitArc(t, 23, 28)
    p.lift = 0.067 * pinch + 0.28 * fly + 0.086 * skid + 0.108 * spring
    p.flash = 0.39 * smooth(t, 0, 1) * (1 - smooth(t, 3, 9))
    level(&p)
    return p
  }
}

extension BattleBeat {
  func poseOrbit(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let pose: Pose
    switch move.rawValue {
    case "cosmic power":
      guard casting, !missed else { return true }
      pose = CosmicAscent(timeline).pose(side)
    case "rapid spin":
      let run = SpinRun(self)
      if casting {
        pose = run.rider(run.hit)
      } else {
        guard !missed, impact >= run.strike else { return true }
        pose = run.victim(run.hit)
        if knockout {
          p.flash += smooth(impact, 32, 61)
          p.lift += 0.55 * smooth(impact, 33, 78)
          p.scale *= 1 - smooth(impact, 50, 78)
        }
      }
    default: return false
    }
    p.position += forward * pose.position.y + V2(forward.y, -forward.x) * pose.position.x
    p.yaw += pose.yaw
    p.tilt += pose.tilt
    p.action += pose.action
    p.lift += pose.lift
    p.scale *= pose.scale
    p.flash += pose.flash
    return true
  }
}

extension BattleInk {
  mutating func drawOrbit(
    _ beat: BattleBeat, root: V, target: V, view: V, axis: V, mantle: V2
  ) -> Bool {
    switch beat.move.rawValue {
    case "cosmic power":
      if !beat.missed { cosmicPower(beat, root, axis, view, mantle) }
    case "rapid spin":
      if !beat.missed { rapidSpin(SpinRun(beat), root, target, axis, view) }
    default: return false
    }
    return true
  }

  private mutating func orbitFacet(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C) {
    vertices.append(Vertex(position: a, color: x))
    vertices.append(Vertex(position: b, color: y))
    vertices.append(Vertex(position: c, color: z))
  }

  // A chiseled six-point star. Each octant folds in at three valleys.
  // The long poles rotate with the stone, independent of the camera.
  private mutating func grantingStar(
    _ center: V, _ size: Float, _ turn: Float, _ view: V, _ gold: Bool
  ) {
    guard size > 0.002 else { return }
    let spin = simd_quatf(angle: turn, axis: normalize(V(0.32, 0.65, 1)))
    let x = spin.act(V(size, 0, 0))
    let y = spin.act(V(0, 1.29 * size, 0))
    let z = spin.act(V(0, 0, 0.84 * size))
    let shadow = gold ? V(0.81, 0.24, 0.046) : V(0.29, 0.14, 0.85)
    let light = gold ? V(1, 0.79, 0.16) : V(0.24, 0.89, 1)
    let sun = V(-0.52, 0.82, 0.24)
    for i in 0..<8 {
      let a = i & 1 == 0 ? x : -x
      let b = i & 2 == 0 ? y : -y
      let c = i & 4 == 0 ? z : -z
      let core = (a + b + c) * 0.23
      for (pole, next, last) in [(a, b, c), (b, c, a), (c, a, b)] {
        for other in [next, last] {
          let notch = (pole + other) * 0.19
          var n = normalize(cross(notch - pole, core - pole))
          if dot(n, pole) < 0 { n = -n }
          guard dot(n, view) > 0 else { continue }
          let fire = smooth(dot(n, sun), -0.65, 0.8)
          let facet = shadow + (light - shadow) * fire
          orbitFacet(
            center + pole, center + notch, center + core,
            C(light, 1), C(facet, 1), C(1, 1, 0.97, 1))
        }
      }
    }
  }

  private mutating func starChip(
    _ p: V, _ x: V, _ y: V, _ z: V, _ tint: C
  ) {
    let pearl = C(0.99, 1, 1, tint.w)
    let shade = tint * C(0.53, 0.39, 0.79, 1)
    for (a, b) in [(x, z), (z, -x), (-x, -z), (-z, x)] {
      orbitFacet(p + a, p + b, p + y, tint, pearl, pearl)
      orbitFacet(p + b, p + a, p - y, tint, shade, tint)
    }
  }

  // Draw night across the footprint. The pinpoints climb off that surface
  // in successive depths and fall back out of the air after the stamp.
  private mutating func starWell(_ foot: V, _ m: CosmicAscent) {
    let t = m.age
    let open = smooth(t, 6, 51) * (1 - smooth(t, 146, 189))
    guard open > 0 else { return }
    let radius = 1.18 * open + 0.26 * m.plant
    let deep = C(0.019, 0.012, 0.095, open * 0.86)
    let rim = C(0.11, 0.047, 0.42, open * 0.61)
    // The star well has a scalloped lip. As the stars pull free, the
    // leading corners rise out of the soil and expose their gold lining.
    let draw = smooth(t, 14, 42) * (1 - smooth(t, 85, 129)) + m.plant
    let edge = C(0.87, 0.68, 0.23, open * (0.35 + 0.53 * draw))
    for i in 0..<48 {
      let a = Float(i) * .pi / 24 - 0.022 * t
      let b = a + .pi / 24
      let x = V(cos(a), 0, sin(a)) * radius
      let z = V(cos(b), 0, sin(b)) * radius
      orbitFacet(foot, foot + x * 0.63, foot + z * 0.63, deep, rim, rim)
      let f = Float(i % 8) / 8
      func crest(_ ray: V, _ u: Float) -> V {
        let lift = draw * u * u * open
        return foot + ray * (0.76 + 0.23 * u) + V(0, 0.11 * lift, 0)
      }
      let p = crest(x, f)
      let q = crest(z, f + 0.125)
      quad(foot + x * 0.63, foot + z * 0.63, q, p, rim, C(0.31, 0.22, 0.78, open * 0.27))
      let ridge = V(0, 0.023, 0) * (open * f)
      quad(
        p, q, q - z * (0.012 + 0.049 * f) + ridge, p - x * (0.06 * f) + ridge,
        C(0.53, 0.89, 1, open * f), edge)
    }
    for i in 0..<32 {
      let k = Float(i)
      let seed = sin(k * 4.21)
      let u = smooth(t, 27 + 0.83 * k, 102 + 21 * seed)
      let drop = smooth(t, 139 + 12 * seed, 180 + 8 * seed)
      let a = k * 2.39996 + 2.27 * u + 0.018 * t
      let ray = V(sin(a), 0, cos(a))
      let tangent = V(cos(a), 0, -sin(a))
      let r = (0.72 + 0.29 * seed) * open + 0.41 * u
      let y = (0.96 + 0.89 * cos(k * 2.07)) * u * (1 - drop)
      let wink = powf(max(0, sin(k * 3.46 - 0.114 * t)), 6)
      let size = (0.015 + 0.016 * wink) * open
      let tip = size * (1.24 + 1.3 * wink)
      let p = foot + ray * r + V(0, y + tip, 0)
      let tint = i % 3 == 0 ? C(1, 0.73, 0.23, open) : C(0.49, 0.81, 1, open)
      starChip(p, ray * size, V(0, tip, 0), tangent * size, tint)
    }
  }

  private mutating func cosmicPower(
    _ beat: BattleBeat, _ root: V, _ axis: V, _ view: V, _ mantle: V2
  ) {
    let m = CosmicAscent(beat.timeline)
    let t = m.age
    guard t > 6, t < 189 else { return }
    let up = V(0, 1, 0)
    let foot = V(root.x, 0.023, root.z)
    // The stars seat just outside the shoulders. A broad stance needs a
    // wider orbit without sending the tips of the kites into the ground.
    let span: Float = beat.side > 0 ? 1.02 : 0.89
    let width = max(1, mantle.x * 0.53 / span)
    let height = max(1, mantle.y * 0.81)
    let center = root + up * (0.79 * height)
    let left = cross(up, axis)
    let across = (axis * 0.8 - left * 0.6) * beat.side
    let rail = beat.side > 0 ? across : normalize(across - cross(across, up) * 0.54)
    let depth = cross(rail, up)
    let radius = width * (span + 0.046 * m.seal - 0.51 * smooth(t, 145, 168))
    let force = 0.24 * m.rise + 0.35 * m.seal + 0.39 * m.plant
    let key = V(0.37, 0.24, 0.97) + V(0.57, 0.35, -0.72) * m.gold
    illuminate(Impact(tint: C(key, 1)))
    starWell(foot, m)
    let first = vertices.count
    var stars = [(V, Float, Float, Bool)]()
    var fronts = (C.zero, C.zero)
    for sign: Float in [-1, 1] {
      let gold = sign > 0
      let arrival = gold ? CosmicAscent.first : CosmicAscent.second
      let age = t - arrival
      let flash = gold ? m.gold : m.blue
      let strength = smooth(age, -83, -65) * (1 - smooth(age, 34, 52))
      guard strength > 0 else { continue }
      // Bank the two paths differently, then ease both onto the same axle.
      // The ribbon samples the same braking curve as its star.
      func flight(_ time: Float) -> (V, V) {
        let u = min(1, max(0, 1 + time / 83))
        let wind = smooth(u, 0, 1)
        let angle = 9.65 * (wind - 1)
        let out = (rail * cos(angle) + depth * sin(angle)) * sign
        let arch = 4 * u * (1 - u)
        let height = (center.y - foot.y - 0.094) * smooth(u, 0, 0.54)
        let bank = (gold ? -0.49 : 0.21) * sin(angle) + 0.24 * cos(angle)
        let curl = (0.09 + bank * smooth(u, 0, 0.36)) * arch * arch
        let r = radius + arch * (gold ? 0.045 : 0.12) - 0.36 * (1 - smooth(u, 0, 0.36))
        return (foot + out * r + up * (0.094 + height + curl), out)
      }
      let (star, out) = flight(age)
      let scale = strength * (0.168 + 0.079 * flash + 0.026 * dot(out, view))
      let turn = sign * min(0, age) * 0.096 * (1 - smooth(age, -16, 0))
      stars.append((star, scale, turn, gold))
      let front = C(star - out * 0.25, strength * (0.25 + 0.36 * flash))
      if gold { fronts.0 = front } else { fronts.1 = front }
      let tail = strength * (1 - smooth(age, 0, 17))
      guard tail > 0 else { continue }
      let glaze = gold ? C(1, 0.56, 0.095, tail) : C(0.36, 0.73, 1, tail)
      let base = gold ? C(0.81, 0.16, 0.069, tail * 0.69) : C(0.35, 0.16, 0.83, tail * 0.76)
      var last: (V, V, V)?
      for j in 0...28 {
        let u = Float(j) / 28
        let (p, radial) = flight(min(0, age) - (1 - u) * (23 - max(0, age)))
        let width = (0.055 + 0.018 * dot(radial, view)) * u * tail
        let fin = (up * cos(2.15 * u) + radial * sin(2.15 * u)) * width
        let ridge = p + (radial * cos(2.15 * u) - up * sin(2.15 * u)) * width * 0.74
        if let (a, b, c) = last {
          quad(a, p - fin, ridge, b, base, glaze)
          quad(b, ridge, p + fin, c, C(1, 1, 0.94, tail), glaze)
        }
        last = (p - fin, ridge, p + fin)
        if j % 5 == 2 {
          let s = 0.021 * u * tail
          starChip(p + radial * 0.088, radial * s, up * s * 1.8, cross(up, radial) * s, glaze)
        }
      }
    }
    let pulse = center - up * ((0.79 * height - 0.10) * m.plant)
    bend(axis, fronts.0, fronts.1, C(pulse, force))
    celestialGuard(center, rail, depth, radius, height / width, t, view)
    for (point, size, turn, gold) in stars {
      grantingStar(point, size, turn, view, gold)
    }
    // The orbit is already fitted to the caster, independent of lane spacing.
    anchorPlates(from: first, at: root)
  }

  // Two fans of curved, hollow kites close around the caster. Keep the
  // ridges bright and the centers translucent. Ink only reads scene depth.
  private mutating func celestialGuard(
    _ center: V, _ rail: V, _ depth: V, _ r: Float, _ rise: Float, _ time: Float, _ view: V
  ) {
    guard time > CosmicAscent.first, time < 170 else { return }
    let up = V(0, 1, 0)
    var plates = [(V, Float, Float, Bool)]()
    for s: Float in [-1, 1] {
      for i in -2...2 {
        let angle = Float(i) * 0.635
        let d = time - (s > 0 ? CosmicAscent.first : CosmicAscent.second) - 5 * Float(abs(i))
        let open = smooth(d, 0, 10) * (1 - smooth(time, 144 + 3 * Float(abs(i)), 170))
        if open > 0 {
          let ray = (rail * cos(angle) + depth * sin(angle)) * s
          plates.append((ray, open, d, s > 0))
        }
      }
    }
    plates.sort { dot($0.0 - $1.0, view) < 0 }
    for (ray, open, age, gold) in plates {
      let tangent = cross(up, ray)
      let glow = smooth(age, 0, 7) * (1 - smooth(age, 7, 22))
      // Carry each star’s color out from its boss, then settle both fans to sky blue.
      let tint = gold ? V(0.63, 0.16, -0.57) : V(-0.13, 0.18, 0)
      let sky = V(0.37, 0.71, 1) + tint * glow
      let glass = open * (1 - 0.68 * smooth(dot(ray, view), 0.42, 0.95))
      let edge = C(sky, glass * 0.91)
      let night = C(0.16, 0.091, 0.52, glass * 0.32)
      let lip = C(0.95, 1, 1, glass * 0.86)
      let boss = center + ray * r
      for side: Float in [-1, 1] {
        var last: (V, V, V)?
        for j in -6...6 {
          let v = Float(j) / 6
          let lat = v * open * (v > 0 ? 1.15 : 0.78)
          let line = center + (ray * cos(lat) + up * (rise * sin(lat))) * r
          let width = (1 - abs(v)) * open
          let bevel = tangent * (side * 0.31 * r * width) - ray * (0.086 * width)
          let sheen = 1 - smooth(abs(v - (age - 12) * 0.09), 0, 0.46)
          let face = C(sky, glass * (0.12 + 0.47 * sheen))
          if let (ridge, inner, outer) = last {
            quad(ridge, line, line + bevel * 0.88, inner, face, night)
            quad(inner, line + bevel * 0.88, line + bevel, outer, edge, lip)
          }
          last = (line, line + bevel * 0.88, line + bevel)
        }
      }
      let w = 0.042 * open
      starChip(boss, tangent * w, up * w * 2.21, ray * w, edge)
    }
  }
}

// Keep the three wind scoops on the rotating waist, including the bank
// and squash. The rim is keyed to the pitched .52 socket at contact.
private struct SpinWheel {
  typealias V = BattleInk.V
  let hub, up, forward, left: V

  init(_ p: Pose, _ start: V, _ axis: V) {
    let y = V(0, 1, 0)
    let z = axis * cos(p.yaw) + cross(y, axis) * sin(p.yaw)
    let x = cross(y, z)
    let vertical = y * cos(p.tilt) + z * sin(p.tilt)
    up = vertical * cos(p.action.z) - x * sin(p.action.z)
    left = x * cos(p.action.z) + vertical * sin(p.action.z)
    forward = z * cos(p.tilt) - y * sin(p.tilt)
    let foot = start + axis * p.position.y + cross(y, axis) * p.position.x + y * p.lift
    hub = foot + up * (0.54 * p.scale * (1 - p.action.x))
  }

  func ray(_ a: Float) -> V { forward * cos(a) + left * sin(a) }
}

extension BattleInk {
  private mutating func rapidSpin(
    _ run: SpinRun, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let age = run.age
    let h = run.hit
    let t = h - run.strike
    guard h < 37, age > 18 || h > 0 else { return }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    func offset(_ p: Pose) -> V {
      axis * p.position.y + left * p.position.x
    }
    let rider = run.rider(h)
    let start = root - offset(rider) - up * rider.lift
    // Undo the defender's recoil with the same rounded rest yaw and
    // pitch as Encounter.poses and BattleInk.update. The light stays put.
    let victim = run.victim(h)
    let yaw = (axis.x > 0 ? -0.927 : 2.215) + victim.yaw
    let facing = V(sin(yaw), 0, cos(yaw))
    let socket = facing * (0.52 * sin(victim.tilt)) + up * (0.52 * cos(victim.tilt))
    let mark = target - socket - up * victim.lift + offset(victim)
    let contact = mark - axis * 0.41 + up * 0.52

    let close = smooth(h, 0, run.strike)
    let wind = smooth(age, 21, 51) * (1 - smooth(age, 216, 255))
    let turn = (wind + (1 - wind) * close) * (1 - smooth(h, 15, 29))
    let drive = normalize(axis + left * 0.54)
    let check = smooth(t, 0, 2) * (1 - smooth(t, 3, 13))
    let land = smooth(h, 23, 26) * (1 - smooth(h, 27, 36))
    let skid = smooth(t, 9, 12) * (1 - smooth(t, 14, 21))
    let turf = V(root.x, 0.068, root.z)
    let grip = turn * (1 - smooth(rider.lift, 0.12, 0.47))
    let heel = mark - offset(victim)
    let mint = C(0.13, 0.72, 0.63, 1)
    if grip + check + land + skid > 0 {
      bend(
        drive, C(turf, 0.48 * grip + 0.49 * land),
        C(contact + drive * (1.04 * smooth(t, 0, 13)), 0.85 * check), C(heel, 0.54 * skid))
      illuminate(Impact(tint: mint))
    }
    if t >= 0, t < 25 {
      illuminate(
        Impact(source: C(contact, t + 1), impulse: C(drive, 0.94), tint: C(1, 0.56, 0.12, 1)))
    }

    // Resample earlier blade passes in the lane, even if the display
    // skipped the exact cut or crossed the damage edge between frames.
    let now = age + h
    let stamp = Int(now / 9)
    for i in (stamp - 2)...stamp {
      let at = Float(i * 9)
      let past = at - age
      guard at > 23, at < 245, past < run.strike else { continue }
      let p = run.rider(past)
      let foot = start + offset(p)
      // Follow the lowest scoop. Its tangent sends the leaves clear of the hub.
      let phase = p.yaw - 2 * .pi / 3
      let ray = axis * cos(phase) + left * sin(phase)
      let force = smooth(at, 23, 45) * (1 - smooth(at, 214, 245))
      spinGrass(foot + ray * 0.66, cross(up, ray), now - at, force, Float(i))
    }
    if t >= 0, t < 19 {
      spinGrass(contact - left * 0.28, normalize(left + axis * 0.38), t, 1, 2)
    }
    if t >= 12 {
      let plant = run.victim(run.strike + 12)
      spinGrass(mark - offset(plant), drive, t - 12, 0.87, 6)
    }
    if h >= 26 {
      spinGrass(start + offset(run.rider(26)), -axis, h - 26, 0.54, 3)
    }
    if turn > 0 {
      let first = vertices.count
      spinRims(run, start, contact, axis, view, turn)
      // Behind the axle the lane stretches back to the launch mark.
      // Keep that half of the rim on the rider. The leading tooth still
      // follows the receiving surface through the strike.
      let anchor = -100 - BattleStage.lane(V2(root.x, root.z))
      for i in first..<vertices.count where dot(vertices[i].position - root, axis) < 0 {
        vertices[i].brush.w = anchor
      }
    }
    if t >= 0, t < 16 { spinBreak(contact, axis, left, t) }
  }

  // Seat the nearest of three tips on the contact point. Register its
  // phase over the final drive, then sweep each profile through the last
  // few ticks of waist motion. Shorten the trail as the wheel accelerates.
  private mutating func spinRims(
    _ run: SpinRun, _ start: V, _ contact: V, _ axis: V, _ view: V, _ turn: Float
  ) {
    let h = run.hit
    let close = smooth(h, 0, run.strike)
    let wheel = SpinWheel(run.rider(run.strike), start, axis)
    let reach = contact - wheel.hub
    let aim = atan2f(dot(reach, wheel.left), dot(reach, wheel.forward))
    let step = 2 * Float.pi / 3
    let tooth = min(1, max(-1, (aim / step).rounded()))
    let adjust = aim - tooth * step
    let height = dot(reach, wheel.up)
    let radius = length(reach - wheel.up * height)
    let interval = 0.26 - 0.082 * close
    let history = (0...18).map { j in
      SpinWheel(run.rider(h - Float(j) * interval), start, axis)
    }
    let order = [-1, 0, 1].sorted {
      let a = Float($0) * step + adjust * close
      let b = Float($1) * step + adjust * close
      return dot(history[0].ray(a) - history[0].ray(b), view) < 0
    }
    for i in order {
      let shift = Float(i) * step
      let heat = i == Int(tooth) ? close * (1 - smooth(h - run.strike, 1, 8)) : 0
      var prior: (V, V, V, V, V)?
      for j in history.indices.reversed() {
        let past = h - interval * Float(j)
        let lock = smooth(past, 0, run.strike)
        let blade = history[j]
        let u = 1 - Float(j) / 18
        let ray = blade.ray(shift + adjust * lock)
        let spread = 0.76 + 0.13 * (1 - u)
        let seat = lock * (1 - smooth(past - run.strike, 0, 5))
        let depth = spread + (radius - spread) * seat
        let climb = 0.14 * Float(i) * (1 - seat) + height * seat
        let swing = sin(.pi * u)
        let tip = blade.hub + ray * depth + blade.up * (climb + 0.095 * swing)
        let width = 0.14 * swing * turn * (0.29 + 1.03 * u)
        let lip = tip + blade.up * width
        let keel = tip + ray * (width * 0.77)
        let edge = tip - blade.up * (width * 0.59)
        let skirt = edge - (blade.up + ray) * (width * 0.39)
        let notch = lip + (keel - lip) * (0.09 + 0.23 * u)
        if let (a, b, c, d, e) = prior {
          let alpha = turn * smooth(u, 0, 0.53)
          let shadow = C(0.024, 0.16, 0.19, 0.89 * alpha)
          let glass = C(0.26, 0.86, 0.74, 0.87 * alpha)
          let pearl = C(1, 1, 0.92, alpha)
          let rim = glass + (C(1, 0.63, 0.069, alpha) - glass) * heat
          quad(e, skirt, edge, d, shadow, rim)
          quad(d, edge, keel, c, glass, pearl)
          quad(c, keel, notch, b, pearl, shadow)
          quad(b, notch, lip, a, rim, pearl)
        }
        prior = (lip, notch, keel, edge, skirt)
      }
    }
  }

  // Tear narrow curled strips of sod along the tangent. The split tips
  // fold back around a lighter midrib and turn end over end in flight.
  private mutating func spinGrass(
    _ foot: V, _ tangent: V, _ age: Float, _ strength: Float, _ seed: Float
  ) {
    let up = V(0, 1, 0)
    let out = cross(tangent, up)
    let origin = V(foot.x, 0.026, foot.z)
    let duration = 19 * strength
    guard age > 0, age < duration else { return }
    let u = age / duration
    let size = strength * smooth(age, 0, 1.5) * (1 - smooth(u, 0.54, 1))
    let loam = C(0.24, 0.12, 0.054, size)
    let sun = C(0.78, 0.59, 0.15, size)
    let root = origin - tangent * (0.23 * size)
    let end = origin + tangent * (0.25 * size)
    let wedge = origin + out * (0.12 * size)
    orbitFacet(root, end, wedge, loam, sun, loam)
    orbitFacet(root, wedge + up * (0.081 * size), end, loam, sun, loam)
    // Roll a low, tapered wake off the cut. Its foot stays in the turf
    // while the leading lip curls up and falls away under the leaves.
    var previous: (V, V, C, C)?
    for j in 0...10 {
      let v = Float(j) / 10
      let f = u * (1.8 - 0.8 * u) * (0.16 + 0.84 * v)
      let arc = sin(.pi * v) * size
      let base = origin + (tangent * (1.24 * f) + out * (0.52 * f * f)) * strength
      let crest = base + out * (0.12 * arc) + up * (arc * (0.08 + 0.17 * v))
      let earth = C(0.58, 0.32, 0.12, 0.68 * arc)
      let haze = C(1, 0.81, 0.44, 0.34 * arc)
      if let (a, b, low, high) = previous {
        orbitFacet(a, base, crest, low, earth, haze)
        orbitFacet(a, crest, b, low, haze, high)
      }
      previous = (base, crest, earth, haze)
    }
    for i in 0..<3 {
      let k = 2.4 * Float(i) + 5.31 * seed
      let f = min(1, u * (1.23 + 0.22 * cos(k)))
      guard f < 1 else { continue }
      let arc = 4 * f * (1 - f)
      let travel = tangent * ((0.99 + 0.24 * sin(k)) * f)
      let drift = out * (0.14 * cos(k) + 0.53 * f * f)
      let high = arc * (0.29 + 0.09 * cos(k * 3))
      let pos = origin + (travel + drift + up * high) * strength
      let a = k + f * 8
      let length = 0.156 * arc * strength
      let x = (tangent * cos(a) + up * sin(a)) * length
      let y = (up * cos(a) - tangent * sin(a)) * length
      let mid = pos + y * 0.27
      let z = out * (length * 0.41)
      let green = C(0.12, 0.32, 0.049, 1)
      let light = C(0.72, 0.87, 0.21, 1)
      quad(pos - x, pos - z, pos + x + y * 0.74, mid, green, light)
      quad(pos - x, mid, pos + x * 0.71 + y * 0.58, pos + z, light, green)
    }
  }

  // The leading edge breaks into hooked shavings. Bias the fan along
  // the tangent that wrenches the defender around, then let the tips fall.
  private mutating func spinBreak(_ p: V, _ axis: V, _ left: V, _ t: Float) {
    let up = V(0, 1, 0)
    // Snap the rim back on itself for the first few frames. The two
    // flukes clear the shoulders while the longer splinters travel on.
    if t < 7 {
      let sweep = smooth(t, 0, 6)
      let fade = 1 - smooth(t, 1, 7)
      let amber = C(1, 0.48, 0.045, fade)
      let hot = C(1, 1, 0.84, fade)
      let start = p + left * (0.28 * sweep)
      for s: Float in [-1, 1] {
        let wing = left * s
        let hinge = start + wing * (0.41 + 0.36 * sweep) - axis * 0.25
        let spine = hinge - axis * (0.15 * fade) + up * 0.093
        let lower = hinge + wing * 0.18 - up * 0.31
        let copper = C(0.95, 0.18, 0.024, fade)
        orbitFacet(start, hinge, lower, hot, amber, copper)
        orbitFacet(start, lower, spine, amber, copper, hot)
        orbitFacet(start, spine, hinge, hot, hot, copper)
        var prior = (hinge, spine, start)
        for j in 1...7 {
          let u = Float(j) / 7
          let curl = wing * (0.49 * u - 0.32 * u * u) + axis * (0.35 * u * u)
          let pos = hinge + curl + up * (u * (0.66 + 0.29 * sweep + 0.093 * s))
          let fold = pos + (spine - hinge) * (1 - u)
          let inside = pos + (start - hinge) * ((1 - u) * (1 - u))
          quad(prior.0, pos, fold, prior.1, copper, amber)
          quad(prior.1, fold, inside, prior.2, hot, amber)
          prior = (pos, fold, inside)
        }
      }
    }
    for i in 0..<15 {
      let k = Float(i)
      let age = (t + 0.72) / (12 + 3.7 * sin(2.4 * k))
      guard age < 1 else { continue }
      let a = k * 2.39996
      let reach = 0.84 + 0.32 * cos(5.13 * k)
      let run = axis * (0.44 + 0.41 * cos(k * 3.21)) + left * (0.35 + reach * cos(a))
      let rise = max(-0.19, reach * sin(a)) + 0.16
      let curl = cross(up, run)
      let alpha = 1 - smooth(age, 0.27, 1)
      var prior: (V, V, V)?
      for j in 0...8 {
        let u = Float(j) / 8
        let f = age * age + (age * (2 - age) - age * age) * u
        let pos = p + run * f + curl * (0.51 * f * f) + up * (f * (rise - 0.32 * f))
        let width = 0.096 * sin(.pi * u) * alpha
        let roll = 3.9 * f + k
        let edge = (up * cos(roll) + curl * sin(roll)) * width
        let crest = pos + (curl * cos(roll) - up * sin(roll)) * (0.64 * width)
        if let (lo, mid, hi) = prior {
          let core = C(1, 1, 0.87, alpha)
          let amber = C(1, 0.59, 0.04, alpha)
          let red = C(0.9, 0.19, 0.027, alpha)
          quad(lo, pos - edge, crest, mid, red, amber)
          quad(mid, crest, pos + edge, hi, core, amber)
        }
        prior = (pos - edge, crest, pos + edge)
      }
    }
  }
}
