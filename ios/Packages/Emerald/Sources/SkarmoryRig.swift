import simd

// The display model has four rigid, overlapping knives per shoulder. The
// red side is the underside of the same blade. Pitch the whole fan into
// the wind, then let the trailing knives change incidence in succession.
enum SkarmoryRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }

  private static func place(_ pivot: V, _ r: Q, at target: V) -> M {
    var m = M(r)
    m.columns.3 = SIMD4(target - r.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Peck advances the last four ticks only on HP confirmation. An early
  // write borrows up to seven ticks from the return arc (MoveGale).
  private static func contact(_ b: BattleBeat) -> Float {
    let h = b.impact
    switch b.move {
    case .peck:
      let ready = smooth(b.age, 26, 73) * (1 - smooth(b.age, 225, 263))
      let extra = (7 * (1 - ready)).rounded()
      return h - 4 - extra * (1 - smooth(h, 6 + extra, 37))
    case .cut, .scratch:
      let cut = b.move == .cut
      let load = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
      let extra = (cut ? 6 : 10) * (1 - load * (1 - smooth(b.age, 217, 262)))
      return h - (cut ? 3 : 2) - extra * (1 - smooth(h, 5 + extra, 33))
    case .pursuit, .furyCutter:
      let set = smooth(b.performanceAge, 32, b.move == .pursuit ? 81 : 69)
      return h - (b.move == .pursuit ? 7 : 6) - 3 * (1 - set * (1 - smooth(b.age, 211, 262)))
    case .leafBlade:
      let hold = 1 - smooth(b.age, 221, 263)
      return h - 3 - (3 * (1 - smooth(b.performanceAge, 103, 170) * hold * hold)).rounded()
    case .bite: return h - 4
    case .poisonSting: return h - 7
    default: return h
    }
  }

  private struct Motion {
    // Work in a level attack lane. Positive lateral is the camera side.
    // Travel carries the feet. Shift moves the keel over the ankle targets.
    var travel = V.zero, shift = V(0, -0.034, 0)
    var body = V(0.057, 0, 0), neck = V(-0.09, 0, 0), gaze = V(0.084, 0, 0)
    var gape: Float = 0.05
    var tail = V(-0.095, 0, 0), hook = V.zero
    var wing = V(-0.27, 0.98, 0.03), split = V.zero  // elevation, sweep, incidence
    var fan: Float = -0.035, lag: Float = 0
    var tuck: Float = 0, rake: Float = 0, scrape: Float = 0
    enum Weapon { case bill, blade, claw }
    var weapon = Weapon.bill
    var mark = V(0, 0.54, 2.155)
    var lock: Float = 0
    var fall: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick)
      let breath = sin(t * 0.049), exhale = sin(t * 0.049 - 0.86)
      let watch = Float(tick % 397)
      // Fix on the target with one eye, double take, then click shut.
      // The weight transfer follows the look; the crest stops first.
      let look = pulse(watch, 24, 32, 74, 88) - 0.68 * pulse(watch, 96, 102, 123, 144)
      let perch = pulse(watch, 30, 61, 91, 143) - pulse(watch, 205, 249, 305, 354)
      let click = pulse(watch, 68, 79, 81, 85) + 0.68 * pulse(watch, 86, 91, 91, 95)
      let check = pulse(watch, 175, 189, 204, 222)
      let mantle = pulse(watch, 216, 242, 254, 302)
      let shake = pulse(watch, 235, 243, 261, 278) * sin((watch - 242) * 0.43)
      shift += V(0.038 * perch, -0.031 * check, 0.018 * perch) * quiet
      shift.y += 0.012 * breath
      body += V(0.027 * exhale, 0.09 * perch * quiet, -0.048 * perch * quiet)
      neck += V(-0.045 * breath, 0, 0)
      neck += V(0.24 * check, 0.09 * look, -0.06 * look) * quiet
      gaze += V(0.11 * check - 0.14 * click, 0.47 * look, -0.20 * look + 0.11 * mantle) * quiet
      gaze.x += 0.025 * exhale
      gape += 0.023 * breath + 0.39 * click * quiet
      wing += V(0.044 * exhale, 0.022 * breath, -0.025 * exhale)
      wing += V(0.26, -0.24, 0.13) * mantle * quiet
      split = V(0.18 * mantle + 0.065 * shake, -0.085 * mantle, 0.064 * shake) * quiet
      fan += 0.11 * mantle * quiet
      lag = (0.047 * shake + 0.03 * check) * quiet
      tail += V(0.059 * breath, -0.19 * perch * quiet, 0.14 * look * quiet)
      hook = V(0.06 * exhale, 0.14 * mantle * quiet, 0)
    }

    mutating func emerge(_ t: Float, _ end: Float) {
      let open = pulse(t, 1, 14, 18, end + 14)
      let spring = pulse(t, 0, 9, 14, end)
      let catchFeet = pulse(t, end - 3, end + 3, end + 5, end + 21)
      let settle = pulse(t, end + 4, end + 11, end + 12, end + 30)
      wing += V(0.97, -0.96, 0.23) * open - V(0.18, 0, 0.15) * catchFeet
      lag += 0.09 * (catchFeet - spring)
      split.z += 0.24 * open
      fan += 0.15 * open
      body += V(0.13, -0.37, 0.16) * spring + V(0.19, 0, 0) * catchFeet
      shift.y -= 0.089 * catchFeet
      tuck += spring
      gaze += V(-0.25, 0.26, 0) * open + V(0.24, 0, -0.16) * settle
      gape += 0.70 * open
      tail.x += 0.22 * catchFeet - 0.23 * settle
    }

    // The approach can hold indefinitely without delivering a strike.
    // Pivot the dive around the beak point, or scissor past the opponent
    // with the leading steel feather and brake with the opposite fan.
    mutating func strike(_ b: BattleBeat, _ live: Float) {
      let peck = b.move == .peck || b.move == .bite
      let slice = b.move == .cut || b.move == .furyCutter || b.move == .leafBlade
      let claw = b.move == .scratch || b.move == .lowKick || b.move == .doubleKick
      let fast = b.move == .pursuit || b.move == .quickAttack || b.move == .furyCutter
      let t = b.performanceAge
      let h = contact(b)
      let start: Float = peck ? 31 : fast ? 34 : b.move == .cut ? 76 : 94
      let end: Float = peck ? 76 : fast ? 79 : b.move == .cut ? 150 : 171
      // Pound and the far Tackle start the final approach before
      // BattleBeat's delayed impact. Never start it on an unconfirmed miss.
      let clock = b.contact ?? 0
      let snap = b.missed ? 0 : smooth(clock, 0, max(claw ? 2 : 3, clock - h))
      let wind = live * (1 - snap)
      let sight = pulse(t, 1, 0.32 * start, 0.38 * start, 0.8 * start) * wind
      let coil = pulse(t, 0.33 * start, start - 4, start, start + 15) * wind
      let climb = pulse(t, start - 8, start + 12, start + 14, end) * wind
      let aimed = smooth(t, start, end) * live
      let hold = aimed * (1 - snap)
      let cut = snap * (1 - smooth(h, 2, 13))
      let through = pulse(h, 0, 5, 6, 15)
      let pull = pulse(h, 4, 14, 16, 27)
      let land = pulse(b.impact, 24, 29, 30, 37)
      let air = max(smooth(t, start, end - 6) * live, snap) * (1 - smooth(b.impact, 12, 27))
      let beat = sin((t - end) * 0.159) * hold
      let bank: Float = slice ? -1 : 1
      shift.z -= 0.066 * coil
      shift.y -= 0.092 * coil + 0.082 * land
      body += V(0.14, 0.14, -0.07) * coil + V(-0.22, 0.15, -0.19) * climb
      body += V(-0.21, 0.23, 0.19) * pull + V(0.16, 0, -0.045) * land
      neck += V(-0.31, -0.16, 0) * coil + V(-0.22, 0, 0) * hold
      gaze += V(0.11, 0.24, -0.15) * sight + V(0.18, -0.15, 0) * coil
      gaze += V(0.28, 0, 0.14) * climb + V(0.16, 0, -0.18) * pull
      wing += V(0.79, -0.64, 0.25) * coil + V(-0.13, -0.91, 0.41) * climb
      wing += V(0.69, -0.64, -0.12) * hold + V(-0.31, -0.11, 0.19) * beat
      wing += V(0.90, -1.04, 0.36) * pull + V(-0.13, -0.38, 0.17) * land
      split += V(0.15, 0.18, -0.19) * (climb - pull)
      fan += 0.14 * (coil + pull) + 0.09 * hold
      lag += 0.09 * (climb + land - coil) + 0.058 * beat
      tail += V(0.17, -0.32, 0.12) * (climb - pull) - V(0.32, 0, 0) * air
      hook.x += 0.18 * (coil - climb + pull - land)
      tuck += air
      travel.x += bank * (0.21 * climb - 0.15 * pull)
      travel.y += 0.31 * climb + 0.36 * pull
      travel.y += (peck ? 0.48 : 0.23) * hold + 0.045 * beat
      travel.z += (peck ? 0.65 : 0.72) * hold + 0.35 * climb
      travel.z += (claw ? 1.51 : 0.94) * snap * (1 - smooth(h, 4, 23))
      travel.y += (claw ? 0.37 : 0.21) * cut
      if slice {
        body += V(-0.08, 0.28, -0.13) * hold + V(0.14, -0.63, -0.25) * cut
        body += V(0.14, -0.46, 0.05) * through
        gaze.y -= 0.19 * hold + 0.41 * through
        wing += V(0.27, -0.69, 0.11) * cut
        split += V(0.09, -0.47, 0.26) * hold + V(-0.46, -1.04, 0.32) * cut
        split.x -= 0.25 * through
        tail.y += 0.46 * cut
        weapon = .blade
        mark = b.move == .furyCutter ? V(0.25, 0.66, 2.19) : V(0.21, 0.60, 1.94)
        lock = cut * (1 - smooth(h, 0, 6))
      } else if claw {
        body += V(-0.38, -0.36, 0.21) * cut
        gaze.x += 0.26 * cut
        wing += V(0.89, -0.84, 0.26) * cut
        rake = cut
        weapon = .claw
        mark = V(0.21, 0.68, 1.84)
        lock = cut * (1 - smooth(h, 0, 6))
      } else {
        body += V(0.27, -0.14, -0.08) * hold
        body += V(0.84, 0, 0.06) * cut + V(0.14, -0.21, 0.15) * through
        neck.x += 0.51 * cut
        gaze.x += 0.36 * hold + 0.33 * cut + 0.18 * through
        wing += V(0.16, 0.18, -0.43) * cut + V(0.44, -0.15, -0.15) * through
        split.x += 0.22 * through
        tail.x -= 0.32 * cut
        if b.move == .pursuit {
          // Intercept the sidestep. MoveFlurry moves the defender
          // 0.30 across and 0.17 back, rolling up onto its toe.
          travel.x -= 0.34 * hold
          body.z += 0.23 * (hold - cut)
          gaze.y += 0.29 * hold
          let rise: Float = 0.52 * sin(0.11)
          let lift: Float = 0.56 * sin(0.11) * (1 + 0.31 * 0.08)
          mark = V(0.34 + rise * sin(0.65), 0.28 + lift + 0.52 * cos(0.11),
            2.43 - rise * cos(0.65))
        }
        lock = cut * (1 - smooth(h, 1, 8))
      }
      gape += (b.move == .bite ? 0.92 : 0.26) * hold + 0.39 * pull - 0.09 * cut
    }

    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let ready = live * (1 - smooth(h, 0, 21))
      let load = pulse(t, 5, 34, 40, 67) * ready
      let force = max(b.force, pulse(t, 51, 83, 121, 173)) * ready
      switch b.move {
      case .gust:
        // The two air scoops in MoveGale crest at unequal intervals.
        let crouch = pulse(t, 3, 19, 24, 36) * ready
        let lift = pulse(t, 22, 44, 45, 61) * ready
        let first = pulse(t, 43, 57, 60, 76) * ready
        let reset = pulse(t, 59, 74, 76, 89) * ready
        let second = pulse(t, 75, 87, 90, 106) * ready
        let sweep = first + 0.81 * second
        let press = smooth(t, 77, 109) * live * (1 - smooth(h, 6, 28))
        let wash = sin((t - 94) * 0.17) * press
        let rise = lift + 0.63 * reset
        shift.y -= 0.09 * crouch
        travel += V(0, 0.32, -0.09) * rise + V(0, 0.26, 0.23) * sweep
        travel += V(0, 0.22, 0.29) * press + V(0, 0.044, 0) * wash
        tuck += min(1, rise + 0.51 * sweep + press)
        body += V(-0.21, 0.23, -0.09) * rise + V(0.33, -0.29, 0.13) * sweep
        wing += V(1.10, -0.64, -0.39) * rise + V(-0.31, -1.45, 0.79) * sweep
        wing += V(0.29, -0.93, 0.39) * press + V(0.42, 0.21, -0.33) * wash
        split.x += 0.13 * (rise - sweep)
        fan += 0.16 * (rise + press)
        lag += 0.13 * (sweep - rise) - 0.05 * wash
        tail.x += -0.12 * sweep - 0.27 * rise
        neck.x += 0.24 * sweep
        gaze.x += 0.16 * rise
        gape += 0.59 * sweep
      case .sandAttack, .mudSlap, .mudSport:
        // Comb the ground with the near talons. As the foot clears the
        // dirt, turn the red underside forward to throw it up in a sheet.
        let drag = pulse(t, 12, 42, 48, 73) * ready
        let flick = pulse(t, 50, 72, 74, 97) * ready
        let cover = pulse(t, 64, 89, 92, 137) * ready
        shift += V(-0.073, -0.056, 0) * (drag + flick)
        body += V(0.20, 0.32, 0.14) * drag - V(0.13, 0.43, 0.15) * cover
        scrape = flick - 0.52 * drag
        wing += V(0.41, -0.61, 0.29) * force
        split += V(0.21, 0.28, -0.21) * drag + V(-0.32, -0.82, 0.15) * cover
        gaze += V(0.36, 0.25, 0.14) * drag - V(0.15, 0, 0.19) * flick
        hook.y += 0.29 * cover
      case .leer, .harden, .block, .focusEnergy, .defenseCurl:
        let glint = pulse(t, 53, 74, 82, 106) * ready
        let stare: Float = b.move == .leer ? force : 0
        shift += V(0.034, -0.066, 0.054) * force
        body += V(0.14, 0.23, -0.09) * force
        neck.x += 0.37 * stare - 0.19 * (force - stare)
        gaze += V(0.21, -0.19, -0.24) * stare - V(0.14, 0, 0) * glint
        wing += V(0.32, -0.37, 0.17) * glint + V(0.54, -0.75, 0.46) * (force - stare)
        split += V(0.15, -0.12, 0.21) * force
        tail += V(0.29, -0.34, 0) * force
        fan += 0.13 * force
        gape -= 0.12 * force
      default:
        let screech = b.move == .screech
        let prepare = pulse(t, 32, 60, 63, 79) * ready
        let note = pulse(t, 63, 77, 80, 94) + 0.85 * pulse(t, 82, 97, 102, 122)
        let sound = note * ready
        let ring = sin((t - 76) * (screech ? 0.49 : 0.28)) * force
        let snap = pulse(h, 0, 5, 6, 17)
        shift += V(0, -0.062, -0.05) * load + V(0, -0.018, 0.061) * sound
        body += V(0.16, 0.19, -0.09) * load - V(0.19, 0.18, 0) * prepare
        body.x += 0.13 * (sound + snap)
        neck.x += 0.26 * sound - 0.22 * prepare
        gaze += V(-0.36, -0.12, 0.17) * force + V(0.072, 0, 0.06) * ring
        gaze.x += 0.24 * snap
        gape += 0.72 * force + 0.16 * ring + 0.25 * (sound + snap)
        wing += V(0.65, -0.67, 0.26) * force + V(-0.21, -0.41, 0.22) * snap
        fan += 0.13 * force
        lag += 0.058 * ring
        tail.x += 0.16 * (load - sound)
      }
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ live: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let slip = pulse(b.age, 49, 85, 96, 138)
        body += V(-0.21, 0.41, -0.36) * slip
        wing += V(0.45, -0.44, -0.15) * slip
        split += V(0.48, -0.64, 0.27) * slip
        gaze.y -= 0.42 * slip
        tuck = slip
        travel.y += 0.20 * slip
        return
      }
      let h = contact(b)
      let guardUp = pulse(b.age, 23, 79, 196, 258) * live * (1 - smooth(h, 0, 6))
      let brace = guardUp * (b.status ? 0.32 : 1)
      // The default melee compression jumps on the HP write. React
      // to that edge on the hit clock, reserving pressure for casts.
      let force = b.status ? max(b.pressure, stage.action.x * 3) : b.pressure
      let pressure = force * live * (1 - smooth(h, 0, 6))
      let buzz = pressure * sin(0.62 * b.age)
      shift += V(0, -0.058, -0.029) * brace - V(0, 0.035, 0.024) * pressure
      body += V(0.12, -0.23, -0.07) * brace + V(-0.13, 0.06, 0.13) * pressure
      wing += V(0.34, -0.71, 0.26) * brace + V(0.24, -0.23, 0.23) * pressure
      split += V(0.19, -0.38, 0.17) * brace
      lag += 0.053 * buzz
      neck.x -= 0.31 * pressure
      gaze += V(-0.13, 0.20, -0.23) * pressure
      gaze.z += 0.078 * buzz
      gape += 0.32 * pressure
      guard b.contact != nil else { return }
      let hit = pulse(h, 0, 3, 4, 12)
      let recoil = pulse(h, 2, 8, 9, 19)
      let catchFeet = pulse(h, 10, 17, 18, 28)
      let settle = pulse(h, 19, 27, 28, 35) * (1 - smooth(b.impact, 30, 37))
      let shock = sin(h * 1.64) * pulse(h, 0, 3, 6, 16)
      body += V(-0.32, -0.25, 0.23) * hit + V(0.19, 0.21, -0.13) * catchFeet
      neck.x += 0.27 * hit - 0.26 * recoil
      gaze += V(-0.41, 0.46, -0.33) * recoil + V(0.26, -0.24, 0) * catchFeet
      wing += V(0.61, -0.81, -0.34) * recoil + V(0.26, -0.72, 0.23) * catchFeet
      split += V(-0.43, 0.29, 0.38) * hit + V(0.22, -0.17, 0) * recoil
      lag += 0.11 * shock + 0.067 * catchFeet
      tail += V(-0.32, -0.38, 0.24) * recoil + V(0.16, 0.25, -0.27) * settle
      hook.x += 0.25 * (hit - catchFeet)
      gape += 0.79 * recoil
      tuck += 0.86 * recoil
      shift.y -= 0.085 * catchFeet + 0.046 * settle
      if b.knockout {
        // Lose the far wing first, then bow over the folded hocks. Leave
        // the subsequent recall lift and shrink to the encounter.
        fall = smooth(h, 12, 31)
        let droop = smooth(h, 17, 34)
        body += V(0.54, -0.19, 0.12) * fall
        neck.x += 0.72 * droop
        gaze += V(1.29, 0.23, 0.36) * droop
        shift.y -= 0.158 * fall
        wing += V(-0.26, -0.64, -0.11) * fall
        split.x += 0.25 * (fall - droop)
        tail.x -= 0.96 * fall
        hook.x -= 0.29 * droop
        gape += 0.26 * fall
      }
    }

    mutating func salute(_ t: Float, _ weight: Float, _ held: Float) {
      let gather = pulse(t, 0, 10, 12, 22) * weight
      let crown = pulse(t, 11, 25, 34, 54) * weight
      let clang = pulse(t, 26, 35, 37, 48) * weight
      let dip = pulse(t, 35, 43, 45, 57) * weight
      let proud = pulse(t, 39, 54, 60, 79) * weight + held
      shift.y -= 0.084 * gather + 0.078 * dip
      body += V(0.19, -0.13, 0) * gather - V(0.22, 0.21, 0.08) * crown
      body += V(0.16, 0, 0.07) * dip - V(0.14, -0.22, 0) * proud
      wing += V(1.03, -0.79, -0.16) * crown - V(0.37, 0.25, -0.24) * clang
      split += V(0.19, -0.13, -0.19) * crown + V(0.23, -0.22, 0.15) * proud
      fan += 0.15 * (crown + proud)
      lag += 0.11 * (clang - gather)
      tuck += 0.68 * crown
      gaze += V(-0.56, 0, -0.16) * crown + V(0.31, 0.34, 0) * dip
      gaze += V(-0.19, 0.28, 0.17) * proud
      gape += 0.90 * crown - 0.12 * proud
      tail += V(0.16, 0.31, 0.13) * (gather - crown) + V(0, -0.42, 0.21) * proud
    }
  }

  // Work back from the planted ankle. The hock points aft, even as
  // the keel crosses over a planted foot. Rotate the spur against the
  // front pair in flight, opening them again before touchdown.
  private static func leg(
    _ j: [RescueJoint], _ thigh: Int, _ s: Float, _ near: Float, _ m: Motion, _ out: inout [M]
  ) {
    let hip = j[thigh].pivot, knee = j[thigh + 1].pivot, ankle = j[thigh + 2].pivot
    let a = knee - hip, b = ankle - knee
    let base = point(out[0], hip)
    let lead = s == near
    let rake: Float = lead ? m.rake : 0
    let scratch: Float = lead ? m.scrape : 0
    let tuck = min(1, max(0, m.tuck))
    let plant = m.travel + ankle + V(0.023 * s, 0, lead ? 0.037 : -0.037)
    let folded = base + V(0.038 * s, -0.23, lead ? -0.18 : -0.24)
    var target = plant + (folded - plant) * tuck
    target += (base + V(s * 0.067, -0.17, 0.36) - target) * rake
    target += V(0, 0.11 * abs(scratch), 0.148 * scratch)
    // The spur and front tips are 215 and 256 packed units from
    // the ankle. Keep the lowest curled claw above the landing plane
    // while the hock unfolds. The final flat sole stays at y = 0.
    let pitch = 0.59 * tuck - 0.94 * rake - 0.36 * scratch
    let grip = tuck * (1 - rake)
    let drop = max(265 * sin(pitch), -215 * sin(pitch)) + 49 * grip
    target.y = max(target.y, (92 * cos(pitch) + drop) / 768)
    let span = target - base
    let line = normalize(span)
    let reach = min(length(a) + length(b) - 0.0001, max(0.067, length(span)))
    let back = normalize(cross(x, line))
    let run = (length_squared(a) - length_squared(b) + reach * reach) / (2 * reach)
    let rise = sqrt(max(0, length_squared(a) - run * run))
    let bend = base + line * run + back * rise
    let end = base + line * reach
    out[thigh] = place(hip, Q(from: normalize(a), to: normalize(bend - base)), at: base)
    out[thigh + 1] = place(knee, Q(from: normalize(b), to: normalize(end - bend)), at: bend)
    let foot = place(ankle, turn(V(pitch, s * (0.095 + 0.18 * tuck), 0)), at: end)
    out[thigh + 2] = foot
    for i in 3...5 {
      let pivot = j[thigh + i].pivot
      let direction: Float = i == 3 ? 0 : i == 4 ? s : -s
      let curl = (i == 3 ? -0.42 : 0.34) * grip
      let spread = (0.17 * rake - 0.14 * grip + 0.09 * abs(scratch)) * direction
      out[thigh + i] = foot * place(pivot, turn(V(curl, spread, 0)), at: pivot)
    }
  }

  private static func blades(
    _ j: [RescueJoint], _ shoulder: Int, _ s: Float, _ near: Float, _ m: Motion,
    _ body: Q, _ out: inout [M]
  ) {
    let w = m.wing + (s == near ? m.split : -m.split)
    var fan = Q(angle: s * w.y, axis: y) * Q(angle: s * w.x, axis: z)
      * Q(angle: w.z, axis: x) * Q(angle: -s * 0.55, axis: y)
    let root = j[shoulder].pivot
    let seat = point(out[0], root + V(s * 0.003, -0.063, 0))

    // The two rear blades intersect even in the display mesh. Stagger
    // their azimuths so they can telescope without cutting through.
    for i in 0..<4 {
      let k = Float(i) / 3
      let spread = (1 - 2 * k) * min(0.15, m.fan)
      let angle = spread + (k - 0.25) * m.lag
      let hinge = j[shoulder + 1 + i].pivot
      let offset: Float = i == 0 ? -0.046 : i == 3 ? 0.061 : 0
      let twist = turn(V(m.lag * k, s * (offset - 0.46 * spread), s * angle))
      out[shoulder + 1 + i] = place(hinge, twist, at: hinge)
    }
    // The leading edge bows inward considerably before the point.
    // Guide the whole fan outward at the elbow as it clears the crest.
    let lip = point(out[shoulder + 1], V(s * 274, 1023, 225) / 768)
    let ray = normalize(fan.act(lip - root))
    let side = s * ray.x
    if side < 0.26 {
      let reach = 0.17 + 0.09 * exp((side - 0.26) / 0.09)
      let tangent = normalize(V(0, ray.y, ray.z))
      let guide = s * reach * x + sqrt(1 - reach * reach) * tangent
      fan = Q(from: ray, to: guide) * fan
    }
    var orientation = body * fan
    if m.fall > 0 {
      // Catch the weight on the far wing, then the near one. Lower the
      // fan as a unit until the first blade point touches the ground.
      var roll: Float = -1.1
      for i in (shoulder + 1)...(shoulder + 4) {
        let tip = j.surface.end(i, from: j[i].pivot)
        let local = point(out[i], tip)
        let v = orientation.act(local - root)
        let radial = hypot(v.x, v.y)
        if radial > seat.y && v.x * s > 0 {
          let limit = asin((0.006 - seat.y) / radial) - atan2(v.y, s * v.x)
          roll = max(roll, limit)
        }
      }
      let rest = smooth(m.fall, s == near ? 0.51 : 0.32, s == near ? 1 : 0.91)
      orientation = Q(angle: s * roll * rest, axis: z) * orientation
    }
    out[shoulder] = place(root, orientation, at: seat)
    for i in 1...4 { out[shoulder + i] = out[shoulder] * out[shoulder + i] }
  }

  private static func solve(
    _ j: [RescueJoint], _ motion: Motion, _ near: Float, _ stage: Pose, _ replaceTravel: Bool
  ) -> [M] {
    var m = motion
    let mirror = V(1, near, near)
    m.travel.x *= near
    m.shift.x *= near
    let body = turn(m.body * mirror)
    let pivot = j[0].pivot
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    out[0] = place(pivot, body, at: pivot + m.travel + m.shift)
    let bend = m.neck * mirror
    let collar = turn(bend * 0.52), throat = turn(bend * 0.48)
    let helm = (body * collar * throat).inverse * turn(m.gaze * mirror)
    let jaw = Q(angle: max(-1.025, min(0.03, m.gape - 1.015)), axis: x)
    let turns = [collar, throat, helm, jaw, turn(m.tail * mirror), turn(m.hook * mirror)]
    for i in 1...6 {
      let p = j[i].pivot
      guard (0..<i).contains(j[i].parent) else {
        return Array(repeating: matrix_identity_float4x4, count: j.count)
      }
      out[i] = out[j[i].parent] * place(p, turns[i - 1], at: p)
    }
    blades(j, 7, 1, near, m, body, &out)
    blades(j, 18, -1, near, m, body, &out)

    // The ink is staged in a 2.6-unit lane. At contact, put the actual
    // beak, leading blade or inner claw on the flash. Release into the
    // follow-through without stretching the attacking joint.
    if m.lock > 0 {
      let tip: V
      switch m.weapon {
      case .bill: tip = point(out[3], j.surface.tip(3, toward: z, or: j[3].pivot))
      case .blade:
        let blade = near > 0 ? 8 : 19
        tip = point(out[blade], j.surface.end(blade, from: j[blade].pivot))
      case .claw:
        let thigh = near > 0 ? 12 : 23
        leg(j, thigh, near, near, m, &out)
        let claw = thigh + 5
        tip = point(out[claw], j.surface.end(claw, from: j[claw].pivot))
      }
      var delta = (m.mark * V(near, 1, 1) - tip) * m.lock
      delta.y = max(delta.y, 0.109 * m.lock - m.travel.y)
      m.travel += delta
      for i in out.indices { out[i].columns.3 += SIMD4(delta, 0) }
    }

    // Resolve both ankles with the final flight height.
    leg(j, 12, 1, near, m, &out)
    leg(j, 23, -1, near, m, &out)

    // Field tilts about the floor after skinning. Restore the lane frame
    // here, retaining the encounter's materialization and recall scale.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    var offset = V.zero
    if replaceTravel && stage.scale > 0 {
      let axis = V2(0.8, -0.6) * -near
      // Stage translations come after uniform scale in Field.
      let lateral = dot(stage.position, V2(axis.y, -axis.x))
      offset = V(lateral, stage.lift, dot(stage.position, axis)) / stage.scale
    }
    let level = place(offset, undo, at: .zero)
    for i in out.indices { out[i] = level * out[i] }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 227, joints.count == 29, joints[0].name == "Keel",
      joints[4].name == "Mandible", joints[8].name == "LLeading",
      joints[19].name == "RLeading", joints[28].name == "RInner"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = hero ? finish?.cheer ?? 0 : 0
    let winner = !hero && finish?.won == false
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 10, 55, 80)
    var live: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 44, end - 1)
      if b.side == side || !b.targetsSelf {
        let endWin: Float = b.move == .absorb ? 134 : 89
        let release = b.knockout ? smooth(b.impact, endWin - 17, endWin) : smooth(b.impact, 19, 37)
        let engage = max(smooth(b.age, 0, 15) * live, smooth(b.impact, 0, 3))
        busy = max(busy, engage * (1 - release))
      }
    }
    var m = Motion(event.tick, 1 - busy)
    var replaceTravel = false
    if let b = beat {
      if b.side == side {
        // A burrow owns the whole path, including its zero-scale interval.
        if b.move != .dig {
          replaceTravel = true
          if b.ranged { m.cast(b, live) } else { m.strike(b, live) }
        }
        if b.knockout {
          let t = 1.5 * (b.impact - (b.move == .absorb ? 78 : 34))
          let hold: Float = winner ? smooth(t, 51, 79) : 0
          m.salute(t, (1 - hold) * (1 - smooth(cheer, 0, 8)), hold)
          m.travel.y += 0.22 * pulse(t, 12, 25, 29, 42) * (1 - smooth(cheer, 0, 8))
        }
      } else {
        replaceTravel = b.status && !b.missed
        m.react(b, stage, live)
      }
    } else if winner {
      m.salute(0, 0, 1)
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 { m.emerge(t, hero ? 27 : 25) }
    }
    if cheer > 0 {
      m.salute(cheer, 1, 0)
      let turn = smooth(cheer, 13, 39)
      let spring = sin(.pi * turn)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - turn) + 0.22 * spring
    }
    return solve(joints, m, -side, stage, replaceTravel)
  }
}
