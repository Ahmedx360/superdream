import simd

private func quakeArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

// Local x points to the fighter's left, y along its own facing. Keep the
// stance sample available to the ink pass even when a display tick skips it.
private struct QuakeMotion {
  let fault: Bool
  let side, age, hit, clock, strain: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "earthquake": fault = true
    case "magnitude": fault = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    clock = beat.running
    strain = beat.strain
    hit = beat.missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
  }

  static let stamp: Float = 54
  static let sill: Float = 0.839
  static let runFrames: Float = 72
  static let breakFrames: Float = 16
  static let steps: [Float] = [28, 55, 84]
  var strike: Float { fault ? 4 : 3 }
  var heave: Float { fault ? strike : 11 }
  var land: Float { heave + (fault ? 14 : 13) }
  var time: Float { age + max(0, hit) }
  var tension: Float { (1 - smooth(age, 215, 259)) * (1 - smooth(hit, 0, 10)) }

  // Distance along the cut, with the defender at 1. Stop one slab short
  // until damage is known. An early hit takes up only the remaining distance.
  var faultFront: Float {
    let run = min(Self.sill, max(0, (age - Self.stamp) / Self.runFrames))
    if hit < 0 { return run }
    if hit < strike { return run + (1 - run) * (hit / strike) }
    return min(1.446, 1 + (hit - strike) / Self.breakFrames)
  }

  // Field expands the stance, banks it, then pitches about the sole. Roll
  // over the low pad on the ground and tuck it clear once airborne.
  private func supported(_ p: Pose, air: Float) -> Pose {
    var body = p
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    let toe = max(0.71 * pitch + 0.19 * roll, 0.46 * pitch + 0.74 * roll)
    let heel = 0.77 * hypotf(min(0, pitch), roll)
    let floor = max(toe, heel) * (1 + 0.31 * p.action.x)
    body.lift = max(floor, air)
    return body
  }

  func attacker(_ t: Float, _ h: Float) -> Pose {
    let clock = MoveTimeline(age: t, hit: h)
    let wind = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, strike))
    var p = Pose(position: .zero, yaw: 0)
    var air: Float = 0
    if fault {
      // Wind across the rear heel, hang for the turn, then land on both
      // feet. The shoulder continues down after the soles have stopped.
      let load = clock.envelope(.announce, 2, 19, 23, 31)
      let jump = quakeArc(t, 24, Self.stamp)
      let reach = smooth(t, 24, Self.stamp)
      let crush = clock.envelope(.announce, 50, 56, 59, 74)
      // Keep the print fixed. Unwind through the ribs as the cut runs out,
      // then bear down into the leading shoulder for the last stretch.
      let unwind = smooth(t, 58, 108)
      let lean = smooth(t, 112, 192)
      p.position.y = 0.29 * reach - 0.13 * load
      p.position.x = 0.082 * jump - 0.051 * load
      p.yaw = -0.39 * load - 0.26 * jump + 0.22 * reach - 0.18 * unwind + 0.12 * lean
      p.tilt = 0.13 * load - 0.25 * jump + 0.043 * reach + 0.12 * crush + 0.066 * lean
      p.action.x = 0.23 * load + 0.067 * reach + 0.24 * crush + 0.074 * lean
      p.action.y = 0.88 * jump
      p.action.z = -0.054 * load + 0.13 * jump - 0.066 * crush + 0.048 * lean
      air = 0.46 * jump
    } else {
      // Short left, longer right, then a two-footed downbeat. Each landing
      // loads the ankles for the next. Let the head trail the hips.
      for (i, at) in Self.steps.enumerated() {
        let f = t - at
        let power = 0.52 + 0.24 * Float(i)
        let foot: Float = i == 0 ? 1 : i == 1 ? -1 : 0
        let span = 6 + 12 * power
        let lift = quakeArc(f, -span, 0)
        let sit = smooth(f, -span - 9, -span) * (1 - smooth(f, -span, -span + 6))
        let press = smooth(f, -3, 2) * (1 - smooth(f, 3, 11))
        let shift = smooth(f, -span, -1)
        p.position.y += 0.086 * shift - 0.038 * sit
        p.position.x += (i == 1 ? 0.24 : -0.12) * shift
        p.yaw += foot * (0.28 * lift - 0.18 * press)
        p.tilt += power * (0.082 * sit - 0.17 * lift + 0.12 * press)
        p.action.x += power * (0.13 * sit + 0.25 * press)
        p.action.y += 0.65 * lift
        p.action.z += foot * (0.14 * lift + 0.076 * press)
        air += 0.29 * power * power * lift
      }
      let hold = smooth(t, 85, 102)
      let rock = hold * sin(0.18 * self.clock) * (1 + strain)
      p.position.x += 0.031 * rock
      p.yaw += 0.12 * rock
      p.tilt -= 0.07 * hold
      p.action.x += 0.092 * hold + 0.03 * rock
    }

    // An early HP write can catch any point of the leap. Finish the plant
    // from that sample. The second compression in Magnitude drives the lift.
    let release: Float = fault ? 14 : heave + 3
    let drive = smooth(h, 0, strike) * (1 - smooth(h, release, 29))
    let push = clock.envelope(.hit, 0, strike, strike + 1, strike + 7)
    let echo = fault ? 0 : clock.envelope(.hit, 7, heave, 12, 19)
    let rebound = fault ? 0 : quakeArc(h, strike + 1, heave)
    let back = quakeArc(h, release, 29)
    let catchFoot = clock.envelope(.hit, 26, 29, 30, 37)
    p.position = p.position * wind + V2(-0.062 * push, 0.31 * drive + 0.036 * echo)
    p.yaw = side * (p.yaw * wind + 0.22 * push - 0.19 * echo - 0.13 * back)
    p.tilt = p.tilt * wind + 0.094 * push - 0.15 * rebound + 0.108 * echo
    p.tilt += 0.043 * drive - 0.15 * back + 0.09 * catchFoot
    p.action *= wind
    p.action.x += 0.18 * push + 0.23 * echo + 0.055 * drive + 0.17 * catchFoot
    p.action.y += 0.52 * rebound
    p.action.z += 0.072 * push - 0.057 * echo
    p.position.x *= side
    p.action.z *= side
    return supported(p, air: air * wind + 0.15 * rebound + 0.16 * back)
  }

  func defender(_ h: Float) -> Pose {
    let clock = MoveTimeline(age: age, hit: h)
    let brace = clock.envelope(.announce, 53, 108, 212, 259) * (1 - smooth(h, 0, strike))
    let snap = clock.envelope(.hit, heave, heave + 2, heave + 3, heave + 7)
    let flight = quakeArc(h, heave, land)
    let catchFoot = fault ? clock.envelope(.hit, land - 1, land + 2, land + 4, land + 11)
      : clock.envelope(.hit, land - 3, land, land + 2, land + 8)
    let recover = land + (fault ? 6 : 3)
    let step = knockout ? 0 : quakeArc(h, recover, 34)
    let stay = knockout ? 1 : 1 - smooth(h, recover, 34)
    let fall = knockout ? smooth(h, land, 31) : 0
    let travel = smooth(h, heave, land) * stay
    var p = Pose(position: .zero, yaw: 0)
    var air: Float
    if fault {
      // The two banks slide past each other. Snatch one foot sideways,
      // tip over the opposite shoulder and skid to a stop on the far heel.
      let shear = smooth(h, strike, 8) - smooth(h, 8, land)
      let twist = smooth(h, strike + 1, 10) - smooth(h, 10, land + 2)
      let skid = smooth(h, land - 2, land + 4) * stay
      let fold = clock.envelope(.hit, land, land + 4, land + 5, 30)
      p.position = V2(0.215 * shear - 0.145 * travel, -0.37 * travel - 0.074 * shear - 0.10 * skid)
      p.yaw = 0.51 * twist - 0.23 * travel + 0.095 * step
      p.tilt = -0.37 * flight + 0.11 * snap + 0.17 * fold
      p.action.z = 0.245 * twist - 0.12 * catchFoot
      air = 0.57 * flight
    } else {
      // A small bounce lands in the trough just before the tall column
      // punches through. Switch the supporting foot between impulses.
      let tap = quakeArc(h, strike, heave - 1)
      let dip = clock.envelope(.hit, 7, 10, 11, 14)
      p.position = V2(0.096 * tap - 0.093 * flight, -0.12 * smooth(h, strike, 10) * stay)
      p.position.y -= 0.21 * travel
      p.yaw = 0.25 * tap - 0.34 * flight + 0.094 * catchFoot
      p.tilt = -0.18 * tap + 0.11 * dip - 0.31 * flight + 0.105 * catchFoot
      p.action.z = 0.113 * tap - 0.17 * flight
      p.action.x = 0.18 * dip
      p.flash = 0.21 * tap
      air = 0.15 * tap + 0.37 * flight
    }
    p.position.x *= side
    p.yaw *= side
    p.tilt += 0.049 * brace - 0.087 * step + 0.17 * fall
    p.action.x += 0.085 * brace + 0.22 * snap + 0.26 * catchFoot + 0.16 * fall
    if !knockout { p.action.x += 0.09 * clock.envelope(.hit, 32, 34, 34.5, 37) }
    p.action.z *= side
    p.flash += 0.39 * snap
    p = supported(p, air: air + (fault ? 0.083 : 0.075) * step)
    if knockout {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseQuake(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let m = QuakeMotion(self) else { return false }
    if missed && !casting { return true }
    let delta = casting ? m.attacker(m.age, m.hit) : m.defender(m.hit)
    p.position += V2(forward.y, -forward.x) * delta.position.x + forward * delta.position.y
    p.lift += delta.lift
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.action += delta.action
    p.scale *= delta.scale
    p.flash += delta.flash
    return true
  }
}

// The ink pass tests scene depth but doesn't write it. Sort the large
// pieces with their flying chips, and paint the contact shadows first.
private struct QuakePiece {
  typealias V = BattleInk.V
  enum Shape {
    case plate(foot: [V], lip: [V], turf: Bool, heat: Float)
    case chip(out: V, across: V, top: V)
  }
  let center: V
  let seed, alpha: Float
  let shape: Shape
}

extension BattleInk {
  // Invert BattleInk.update's uncompressed chest socket. Keep the rounded
  // rest yaws from Encounter.poses so the far end never follows the recoil.
  private func quakeOffset(_ p: Pose, _ axis: V, chest: Bool = false) -> V {
    let up = V(0, 1, 0)
    let offset = axis * p.position.y + cross(up, axis) * p.position.x
    guard chest else { return offset }
    let yaw = (axis.x > 0 ? 2.215 : -0.927) + p.yaw
    return offset + V(sin(yaw), 0, cos(yaw)) * (0.52 * p.scale * sin(p.tilt))
  }

  mutating func drawQuake(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = QuakeMotion(beat) else { return false }
    let h = m.hit
    guard !beat.missed, h < 37 else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * m.side
    let actor = m.attacker(m.age, h)
    let base = root - quakeOffset(actor, axis) + up * (0.016 - actor.lift)
    let foot = target - quakeOffset(m.defender(h), -axis, chest: true)
    let mark = V(foot.x, base.y, foot.z)
    let landing = mark + quakeOffset(m.defender(m.land), -axis)
    let tint = m.fault ? C(1, 0.365, 0.057, 1) : C(1, 0.61, 0.16, 1)
    var pieces = [QuakePiece]()
    var fronts = [C.zero, C.zero, C.zero]

    var fore = mark
    if m.fault {
      let from = base + quakeOffset(m.attacker(QuakeMotion.stamp, -1), axis)
      let t = m.time - QuakeMotion.stamp
      if m.age >= QuakeMotion.stamp {
        eject(&pieces, from, axis, t, 0.86, count: 11)
      }
      fore = from + (mark - from) * m.faultFront
      let roll = 0.65 * quakeArc(t, 0, 70) + 0.14 * smooth(t, 0, 61)
      let drive = smooth(h, 0, m.strike)
      let power = m.tension * roll * (1 - drive) + 0.74 * drive
      fronts[0] = C(fore, power)
      fronts[1] = C(from, 0.67 * quakeArc(t, -3, 16) * m.tension * (1 - drive))
      faultBanks(&pieces, m, from, mark, axis, near)
    } else {
      // Sample the three different footprints once, not the current root.
      var plants = [V]()
      for (i, at) in QuakeMotion.steps.enumerated() {
        let spot = base + quakeOffset(m.attacker(at, -1), axis)
        plants.append(spot)
        let t = m.time - at
        let force = 0.54 + 0.23 * Float(i)
        let travel = smooth(t, 0, 41)
        let point = spot + axis * (travel * 1.84 * force)
        fronts[i] = C(point, 0.66 * force * quakeArc(t, -2, 41) * m.tension)
        if m.age >= at { eject(&pieces, spot, axis, t, 0.76 * force, count: 11, radius: 0.34) }
      }
      let rumble = smooth(m.age, 108, 134) * m.tension
      if rumble > 0 {
        let wave = 0.25 * m.time + 4.81
        let point = mark - axis * (0.90 + 0.23 * cos(wave))
        fronts[0] = C(point, (0.18 + 0.09 * sin(wave)) * rumble)
      }
      stoneDrums(&pieces, m, plants, mark, landing, axis, near)
    }

    // The first upward blow and the second, deeper one share a footprint.
    // Wait for confirmed damage even if the front is already at the toes.
    let dt = h - m.strike
    let lift = h - m.heave
    if dt >= 0 {
      let elapsed = lift < 0 ? dt : lift
      let power: Float = m.fault ? 1.12 : lift < 0 ? 0.63 : 0.97
      let direction = normalize(up + axis * (m.fault ? 0.41 : 0.17) + near * (m.fault ? 0.32 : 0))
      let source = mark + up * (m.fault ? 0.24 : 0.091)
      illuminate(Impact(source: C(source, elapsed + 1), impulse: C(direction, power), tint: tint))
      let u = smooth(elapsed, 0, 15)
      let reach = m.fault ? fore : mark + axis * (1.29 * u)
      let fan = near * (m.fault ? 1.46 * u : 0.14 + 0.72 * u)
      let push = (1 - u) * power * 0.66
      fronts[0] = C(reach - fan, push)
      fronts[1] = C(reach + fan, push)
      fronts[2] = C(landing, 0.52 * quakeArc(h, m.land - 1, m.land + 8))
      if m.fault {
        aftershock(&pieces, mark, axis, near, dt)
      } else {
        eject(&pieces, mark, -axis, dt, 0.49, count: 6)
      }
      eject(&pieces, mark, axis, lift, m.fault ? 1.02 : 0.75, count: m.fault ? 16 : 9)
      eject(&pieces, landing, axis, h - m.land, 0.46, count: m.fault ? 6 : 4)
    } else if fronts.contains(where: { $0.w > 0 }) {
      illuminate(Impact(tint: tint))
    }
    if fronts.contains(where: { $0.w > 0 }) { bend(axis, fronts[0], fronts[1], fronts[2]) }

    pieces.sort { dot($0.center, view) < dot($1.center, view) }
    for block in pieces { quakeShadow(block, floor: base.y) }
    for block in pieces {
      switch block.shape {
      case .plate(let foot, let lip, let turf, let heat):
        quakePlate(block, foot, lip, turf, heat, view)
      case .chip(let out, let across, let top):
        quakeChip(block, out, across, top, view)
      }
    }
    return true
  }

  // Cut matching banks from a single jagged seam. The outer edges stay
  // rooted while alternate lips slip lengthwise and kick up across the cut.
  private mutating func faultBanks(
    _ pieces: inout [QuakePiece], _ m: QuakeMotion, _ from: V, _ mark: V, _ axis: V, _ near: V
  ) {
    let up = V(0, 1, 0)
    let h = m.hit
    let t = m.time - QuakeMotion.stamp
    let split: [V2] = [
      V2(0, 0), V2(0.112, -0.08), V2(0.304, 0.104), V2(0.417, -0.043),
      V2(0.598, 0.095), V2(0.739, -0.12), V2(QuakeMotion.sill, 0.062), V2(1, 0),
      V2(1.138, -0.114), V2(1.34, 0.073), V2(1.446, -0.028),
    ]
    func knot(_ i: Int) -> V {
      from + (mark - from) * split[i].x + near * split[i].y
    }
    let front = m.faultFront
    let drive = smooth(h, 0, m.strike)
    let held = 1 - smooth(m.age, 215, 259) * (1 - drive)
    let pressure = smooth(m.age, 112, 192) * m.tension
    for i in 0..<(split.count - 1) {
      let k = Float(i)
      let x = split[i].x
      let span = split[i + 1].x - x
      let cut = min(1, (front - x) / span)
      guard cut > 0.01 else { break }

      // The tip cuts across each slab before the lip levers up. Close
      // from the stamp outwards, leaving a dark hairline after the lift.
      let seal = 1 - smooth(h, 7 + x * 10, 18 + x * 11)
      let open = smooth(cut, 0, 0.62) * seal * held
      guard open > 0.003 else { continue }
      let a = knot(i)
      let b = a + (knot(i + 1) - a) * cut
      let mid = (a + b) * 0.5
      let lead = t - x * QuakeMotion.runFrames
      let chase = smooth(lead, 0, 8) * (1 - smooth(lead, 8, 25)) * m.tension
      let focus = smooth(x, 0.42, 0.92)
      let arrive = h - m.strike - (x - 1) * QuakeMotion.breakFrames
      let thrust = drive * focus
      let shock = thrust * smooth(arrive, 0, 4) * (1 - smooth(arrive, 5, 14))
      let hot = max(chase, shock)
      let width = 0.075 + 0.10 * hot + 0.047 * pressure
      let gap = near * (width * open)
      let dark = C(0.061, 0.024, 0.021, smooth(open, 0, 0.28))
      let fire = C(0.31 + 0.69 * hot, 0.074 + 0.56 * hot, 0.015 + 0.09 * hot, dark.w)
      // A narrow exposed vein is visible down in the cut between the banks.
      let lo = a + up * 0.021
      let hi = b + up * 0.021
      quad(lo - gap, hi - gap, hi + gap, lo + gap, dark, dark)
      quad(lo - gap * 0.38, hi - gap * 0.31, hi + gap * 0.29, lo + gap * 0.4, fire, fire)
      for sign: Float in [-1, 1] {
        let out = near * sign
        let seed = k * 4.7 + sign * 2.3
        // Load the far bank first. The low bank follows, keeping the
        // receiver visible. Let both fall clear of the heel before landing.
        let flank = 0.73 + 0.18 * sin(seed)
        let far = sign < 0
        let lag: Float = far ? 0 : 1.6
        let lift = thrust * smooth(arrive, lag, 4 + lag) * (1 - smooth(arrive, 4 + lag, 13 + lag))
        let preload = pressure * smooth(x, 0.27, 0.74)
        let rise = 0.131 + 0.44 * chase + 0.25 * preload + 0.55 * lift
        let high = open * rise * (far ? 1.16 : 0.68) * (0.94 + 0.13 * sin(seed + 0.9))
        let slip = axis * (sign * open * (0.11 * lift + 0.045 * chase))
        let edge = out * (width * open)
        let l = a + edge
        let r = b + edge
        let farL = a + out * flank + axis * (0.044 * cut)
        let farR = b + out * (flank + 0.12 * cos(seed)) - axis * (0.037 * cut)
        let spur = (farL + farR) * 0.5 + out * (0.15 + 0.096 * sin(seed * 3))
        let tip = slip + out * (0.38 * high)
        let pitch = 0.16 * sin(seed * 4.1) - 0.42 * (1 - cut)
        let lip = [
          l + tip + up * (high * (1 - pitch)), r + tip + up * (high * (1 + pitch)),
          farR + up * (high * 0.17), spur + up * (high * 0.021), farL + up * (high * 0.08),
        ]
        let center = mid + out * (0.46 * flank) + up * (0.31 * high)
        pieces.append(
          QuakePiece(
            center: center, seed: seed, alpha: smooth(open, 0, 0.36),
            shape: .plate(foot: [l, r, farR, spur, farL], lip: lip, turf: true, heat: hot)))
        if far && x < QuakeMotion.sill && m.age >= QuakeMotion.stamp + x * QuakeMotion.runFrames {
          eject(&pieces, a + out * 0.18, out, lead, 0.58, count: 3, fan: 0.94)
        }
      }
    }
  }

  // The two banks strike the receiver like a wedge. Break a fan of lower
  // plates clear of the cut, back to front. The pressure crest outruns the
  // flying fragments. The inner slabs fall away first to clear the landing.
  private mutating func aftershock(
    _ pieces: inout [QuakePiece], _ origin: V, _ axis: V, _ near: V, _ age: Float
  ) {
    let up = V(0, 1, 0)
    for sign: Float in [-1, 1] {
      for i in 0..<6 {
        let k = Float(i)
        let phase = 4.17 * k + sign
        let t = age - (sign > 0 ? 2.4 : 0) - 0.63 * k
        guard t > 0, t < 26 else { continue }
        let a = (k + 0.5) * 0.41 - 1.23
        let ray = near * (sign * cos(a)) + axis * sin(a)
        let tangent = cross(up, ray)
        let push = smooth(t, 0, 5) * (1 - smooth(t, 6, 15))
        let run = 1 - powf(1 - min(1, t / 23), 2)
        let reach = 0.80 + 0.11 * cos(phase)
        let flank = origin + ray * reach
        if push > 0 {
          let rise = push * (sign > 0 ? 0.39 : 0.68) * (0.93 + 0.29 * cos(phase))
          let lip = up * rise + ray * (0.23 * push)
          let l = flank - tangent * 0.18
          let r = flank + tangent * 0.21
          let tip = flank + ray * (0.44 + 0.13 * sin(phase))
          let foot = [l, r, tip + tangent * 0.31, tip + ray * 0.15, tip - tangent * 0.26]
          let cap = [
            l + lip * 0.77, r + lip, foot[2] + up * (rise * 0.28),
            foot[3] + up * (rise * 0.11), foot[4] + up * (rise * 0.07),
          ]
          pieces.append(
            QuakePiece(
              center: flank + lip * 0.5, seed: phase, alpha: smooth(push, 0, 0.36),
              shape: .plate(foot: foot, lip: cap, turf: true, heat: push)))
        }
        eject(&pieces, flank, ray, t - 2, 0.88 + 0.31 * sin(phase), count: 3, fan: 0.72)
        let crest = 0.47 + run * (1.55 + 0.14 * cos(phase))
        let spray = quakeArc(t, 0, 23)
        for j in 0..<3 where spray > 0 {
          let f = Float(j)
          let lift = (0.14 + 0.084 * sin(k * 2.3 + f * 7)) * spray
          let p = origin + ray * (crest - 0.11 * f) + tangent * (0.13 * f)
          let edge = tangent * (0.12 + 0.27 * run)
          let top = p + up * (lift * (1.14 + f * 0.41)) - ray * (0.036 + lift)
          let dust = ground.clay * 0.56 + ground.rim * 0.44
          let foot = C(dust + V(repeating: 0.19), spray * 0.49)
          let mist = C(dust + V(repeating: 0.33), 0)
          quad(p - edge, p + edge, top + edge * 0.75, top - edge * 0.78, foot, mist)
        }
      }
    }
  }

  // Magnitude has no power roll in BattleBeat. The three progressively
  // heavier steps excite the same bed of hexagonal basalt. Sample the wave
  // at fixed cell centers so even the outer ripples have stationary feet.
  private func stoneDrums(
    _ pieces: inout [QuakePiece], _ m: QuakeMotion, _ plants: [V], _ mark: V, _ landing: V,
    _ axis: V, _ near: V
  ) {
    let up = V(0, 1, 0)
    let cell = (0..<6).map { i -> V in
      let a = Float(i) * (.pi / 3)
      return (axis * sin(a) + near * cos(a)) * 0.201
    }
    for row in -4...4 {
      for col in -10...4 {
        let x = (Float(col) + (row.isMultiple(of: 2) ? 0 : 0.5)) * 0.36
        let z = Float(row) * 0.31177
        let offset = axis * x + near * z
        let r = length(offset)
        let center = mark + offset
        let seed = Float(row * 17 + col) * 2.39
        let grain = 0.82 + 0.18 * cos(seed * 4.71)
        var pulse: Float = 0
        if x < -0.34 && m.tension > 0 {
          for (i, plant) in plants.enumerated() {
            let f = Float(i)
            let d = distance(center, plant)
            let edge = 1 - smooth(d, 0.41 + 0.56 * f, 0.96 + 0.59 * f)
            let t = m.time - QuakeMotion.steps[i] - 17 * d
            let ring = quakeArc(t, 0, 19) + 0.29 * quakeArc(t, 19, 30)
            pulse += (0.14 + 0.12 * f) * ring * edge * smooth(d, 0.18, 0.53)
          }
          // Successively smaller rolls run up against the defender's guard
          // while the cartridge waits. Leave the supporting cell down.
          let rumble = smooth(m.age, 108, 134) * (1 - smooth(r, 1.17, 2.15))
          let wave = 0.5 + 0.5 * sin(0.25 * m.clock + r * 5.34)
          pulse = (pulse + rumble * (0.057 + 0.132 * (1 + 1.3 * m.strain) * wave * wave)) * m.tension
        }
        let tap = quakeArc(m.hit - r * 5, m.strike, m.heave - 1)
        let t = m.hit - m.heave - r * 6.3
        let hammer = quakeArc(t, 0, 12) * smooth(t, 0, 1.2)
        let echo = quakeArc(t, 12, 17)
        let edge = 1 - smooth(r, 0.82, 1.24)
        let power = (0.14 * tap + 0.41 * hammer + 0.064 * echo) * edge
        // The leading cell launches the body. Let the outer ones overtake
        // it in the air, leaving the center clear for the catch.
        let rank = (0.74 + 0.53 * smooth(r, 0, 0.64)) * (1 - 0.56 * smooth(z, 0, 0.79))
        let clear =
          smooth(m.hit, m.heave + 5, m.land - 1)
          * (1 - smooth(distance(center, landing), 0.26, 0.69))
        let height = grain * (pulse + power * rank * (1 - clear))
        guard height > 0.006 else { continue }
        let outward = offset / max(r, 0.36)
        let tilt = outward * (height * 0.16) + up * height
        let heat = min(1, pulse * 2.8 + power * 1.92)
        let foot = cell.map { center + $0 }
        let lip = cell.enumerated().map { i, radial -> V in
          let chip = cos(seed + Float(i) * 3.74)
          let slope = 0.078 * chip - dot(radial, outward) * 0.69
          return center + tilt + radial * (0.91 + 0.085 * chip) + up * (height * slope)
        }
        pieces.append(
          QuakePiece(
            center: center + tilt * 0.5, seed: seed,
            alpha: smooth(height, 0.006, 0.079),
            shape: .plate(foot: foot, lip: lip, turf: false, heat: heat)))
      }
    }
  }

  // The side walls share a mineral band. In the fault the exposed ends
  // are torn loam and the cap is sod, or the floor of the arena. In the drum the bevel catches sun
  // just before the darker cap turns away from the advancing wave.
  private mutating func quakePlate(
    _ block: QuakePiece, _ foot: [V], _ lip: [V], _ turf: Bool, _ heat: Float, _ view: V
  ) {
    let up = V(0, 1, 0)
    let sun = normalize(V(9, 19, -10))
    let count = foot.count
    let floor = foot.reduce(.zero, +) / Float(count)
    let cap = lip.reduce(.zero, +) / Float(count)
    let alpha = block.alpha
    // Under a meadow Magnitude strikes dark basalt. A laid floor breaks as itself.
    let basalt = ground.sod && !turf
    let shade = basalt ? V(0.029, 0.023, 0.058) : ground.shade
    let clay = basalt ? V(0.146, 0.102, 0.153) : ground.clay
    let top = basalt ? V(0.237, 0.211, 0.269) : ground.top
    let vein = basalt ? V(1, 0.72, 0.19) : ground.vein
    let sod = turf && ground.sod
    let crest = cap + up * ((turf ? 0.083 : 0.137) * (cap.y - floor.y))
    let grain = 0.82 + 0.18 * sin(block.seed)
    for i in 0..<count {
      let j = (i + 1) % count
      let a = foot[i]
      let b = foot[j]
      let c = lip[j]
      let d = lip[i]
      let left = d - a
      let right = c - b
      let n = cross(b - a, right + left)
      let normal = normalize(n) * (dot(n, a - floor) > 0 ? 1 : -1)
      let key = 0.55 + 0.52 * max(0, dot(normal, sun))
      if dot(normal, view) > 0 {
        let lo = C(shade * key, alpha)
        let hi = C(clay * (key * grain) + vein * (0.18 * heat), alpha)
        let gleam = C(clay * (0.66 * key) + vein * (0.94 * heat), alpha)
        let seamL = a + left * (0.32 + 0.12 * cos(Float(i) * 3.1 + block.seed))
        let seamR = b + right * (0.32 + 0.12 * cos(Float(j) * 3.1 + block.seed))
        let l = seamL + left * 0.095
        let r = seamR + right * 0.095
        quad(a, b, seamR, seamL, lo, hi)
        quad(seamL, seamR, r, l, gleam, gleam)
        let x = a + left * 0.84
        let y = b + right * 0.84
        quad(l, r, y, x, C(clay * (0.48 * key), alpha), hi)
        let rim = basalt ? V(0.39, 0.26, 0.23) : ground.rim
        let light = turf ? rim * key : rim * key + vein * (heat * heat)
        quad(x, y, c, d, C(rim * (0.48 * key), alpha), C(light, alpha))
        if sod && i == 0 {
          // Tiny roots carried down the cut. Leave the freshly exposed
          // band uninterrupted below them.
          for j in 0..<6 {
            let f = (Float(j) + 0.5) / 6
            let root = x + (y - x) * f
            let w = (y - x) * 0.047
            let fall = left + (right - left) * f
            let tip = root - fall * (0.21 + 0.13 * sin(block.seed + f * 17))
            let straw = C(0.86 * key, 0.49 * key, 0.151, alpha)
            vertices.append(Vertex(position: root - w, color: lo))
            vertices.append(Vertex(position: root + w, color: lo))
            vertices.append(Vertex(position: tip + w + normal * 0.01, color: straw))
          }
        }
      }

      let face = cross(c - d, crest - d)
      let slope = normalize(face) * (face.y > 0 ? 1 : -1)
      if dot(slope, view) > 0 {
        let light = 0.46 + 0.65 * max(0, dot(slope, sun))
        let edge = C(top * (grain * light * 0.64) + vein * (0.073 * heat), alpha)
        let high = C(top * ((sod ? 0.91 : 1.24) * grain * light), alpha)
        vertices.append(Vertex(position: d, color: edge))
        vertices.append(Vertex(position: c, color: edge))
        vertices.append(Vertex(position: crest, color: high))
        if !turf && heat > 0.12 {
          // Freshly knocked bevels. Carry the amber wave over the lip so
          // the pulse is legible from the high reverse angle as well.
          let gleam = C(vein * (0.62 + 0.62 * heat), alpha * smooth(heat, 0.12, 0.86))
          let l = d + (crest - d) * (0.11 + 0.073 * sin(Float(i) + block.seed))
          let r = c + (crest - c) * (0.12 + 0.075 * cos(Float(i) + block.seed))
          quad(d, c, r, l, gleam, edge)
        }
      }
    }
    guard sod else { return }
    // Roots ride with the tilting turf. Stagger the clumps across three
    // bands from the torn edge inwards, keeping the tufts in the same
    // place when the caps lever up and the light changes.
    let out = normalize(foot[4] - foot[0] + foot[2] - foot[1])
    let edgeAxis = normalize(lip[1] - lip[0])
    let plane = cross(edgeAxis, out)
    let normal = length_squared(plane) > 0.00001 ? normalize(plane) : up
    let sky = normal.y < 0 ? -normal : normal
    for tuft in 0..<(count * 3) {
      let i = tuft % count
      let seed = block.seed + Float(tuft) * 2.17
      let width = (edgeAxis + out * (0.54 * sin(seed))) * (0.015 + 0.005 * cos(seed))
      let next = lip[(i + 1) % count]
      let edge = lip[i] + (next - lip[i]) * (0.5 + 0.39 * sin(seed))
      let depth = Float(tuft / count) * 0.32 + 0.105 + 0.086 * cos(seed)
      let stem = edge + (crest - edge) * depth
      let height = (0.126 + 0.056 * sin(seed * 5.2)) * alpha
      let stemAxis = up * 0.37 + sky * 0.63
      for j in -1...1 {
        let blade = Float(j)
        let root = stem + width * blade
        let bend = (out * (0.018 + 0.069 * heat) + width * (3.3 * blade)) * alpha
        let elbow = root + bend * 0.27 + stemAxis * (0.59 * height)
        let tip = root + bend + stemAxis * (height * (1 - 0.23 * abs(blade)))
        let green = C(0.048, 0.19, 0.029, alpha)
        let key = grain * (0.44 + 0.27 * max(0, dot(sky, sun)) + 0.15 * cos(seed))
        let lime = C(0.64 * key, 0.91 * key, 0.081, alpha)
        quad(root - width, root + width, elbow + width * 0.7, elbow - width * 0.7, green, lime)
        vertices.append(Vertex(position: elbow - width * 0.7, color: green))
        vertices.append(Vertex(position: elbow + width * 0.7, color: lime))
        vertices.append(Vertex(position: tip, color: lime))
      }
    }
  }

  // A common gravity for the torn chips. The first bounce steals most
  // of the vertical impulse but only half of the horizontal speed.
  private func eject(
    _ pieces: inout [QuakePiece], _ origin: V, _ axis: V, _ t: Float, _ force: Float,
    count: Int, radius: Float = 0.16, fan: Float? = nil
  ) {
    guard t > 0, t < 25 * force else { return }
    let up = V(0, 1, 0)
    for i in 0..<count {
      let k = Float(i)
      let seed = k * 2.39996 + 0.37 * force
      let a = fan.map { $0 * sin(seed) } ?? seed
      let ray = axis * cos(a) + cross(up, axis) * sin(a)
      let duration = (14 + 3.4 * sin(4.13 * k)) * force
      let u = (t - 0.41 * Float(i % 4) * force) / duration
      guard u > 0, u < 1.32 else { continue }
      let arc = quakeArc(u, 0, 1) + 0.1024 * quakeArc(u, 1, 1.32)
      let flight = min(u, 1) + 0.48 * max(0, u - 1)
      let alpha = smooth(u, 0, 0.075) * (1 - smooth(u, 1.05, 1.32))
      let r = (0.028 + 0.059 * abs(sin(seed * 6.7))) * force * sqrt(alpha)
      guard r > 0.001 else { continue }
      let distance = radius + flight * (0.91 + 0.44 * cos(k * 4.11)) * force
      let height = duration * duration * 0.0031 * arc
      let point = origin + ray * distance + up * (height + r)
      let spin = k + (6.3 + 2.9 * sin(seed)) * flight
      let out = (ray * cos(spin) + up * sin(spin)) * r
      let top = (up * cos(spin) - ray * sin(spin)) * (r * 0.87)
      let across = cross(up, ray) * (r * 0.72)
      pieces.append(
        QuakePiece(
          center: point, seed: k, alpha: alpha,
          shape: .chip(out: out, across: across, top: top)))
    }
  }

  private mutating func quakeChip(_ piece: QuakePiece, _ x: V, _ y: V, _ z: V, _ view: V) {
    let ring = [x, y, -x * 0.71, -y * 0.84]
    let p = piece.center
    for sign: Float in [-1, 1] {
      let peak = z * sign + x * 0.19
      let face = sin(piece.seed * 2.78) > 0.56
      let cap = !ground.sod ? (face ? ground.top : ground.clay * 1.25)
        : face ? V(0.49, 0.67, 0.096) : V(0.94, 0.58, 0.25)
      let dye = sign > 0 ? cap : ground.sod ? V(0.41, 0.17, 0.061) : ground.clay
      for i in 0..<4 {
        let a = ring[i]
        let b = ring[(i + 1) % 4]
        let n = cross(b - a, peak - a)
        let normal = normalize(n) * (dot(n, peak) > 0 ? 1 : -1)
        guard dot(normal, view) > 0 else { continue }
        let key = 0.47 + 0.59 * max(0, dot(normal, normalize(V(9, 19, -10))))
        let loam = C(V(0.46, 0.23, 0.11) * key, piece.alpha)
        vertices.append(Vertex(position: p + a, color: loam))
        vertices.append(Vertex(position: p + b, color: loam))
        vertices.append(Vertex(position: p + peak, color: C(dye * key, piece.alpha)))
      }
    }
  }

  private mutating func quakeShadow(_ piece: QuakePiece, floor: Float) {
    let hub = V(piece.center.x, floor, piece.center.z)
    let shade = V(0.054, 0.025, 0.035)
    let clear = C(shade, 0)
    switch piece.shape {
    case .plate(let foot, let lip, _, _):
      let dark = C(shade, 0.53 * piece.alpha)
      let cast = V(-9, 0, 10) / 19
      let center = foot.reduce(.zero, +) / Float(foot.count)
      let rim = foot.indices.map { i -> V in
        let shadow = cast * (lip[i].y - floor)
        let outward = normalize(foot[i] - center)
        return foot[i] + outward * 0.073 + shadow * max(0, dot(outward, normalize(cast)))
      }
      for i in foot.indices {
        let j = (i + 1) % foot.count
        quad(foot[i], foot[j], rim[j], rim[i], dark, clear)
      }
    case .chip(let out, _, _):
      let y = piece.center.y - floor
      let p = hub + V(-9, 0, 10) * (y / 19)
      let radius = length(out) * 1.42
      let dark = C(shade, 0.49 * piece.alpha / (1 + 2 * y))
      let x = V(radius, 0, 0)
      let z = V(0, 0, radius)
      let ring = [x, z, -x, -z]
      for i in 0..<4 {
        vertices.append(Vertex(position: p, color: dark))
        vertices.append(Vertex(position: p + ring[i], color: clear))
        vertices.append(Vertex(position: p + ring[(i + 1) % 4], color: clear))
      }
    }
  }
}
