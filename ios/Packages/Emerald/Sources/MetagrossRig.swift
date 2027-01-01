import simd

// skin376, in dex units. The paired spherical bearings sit inside the
// hull and the fins. Keep both caps, the fin and the cuff rings rigid.
enum MetagrossRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: roll, axis: z)
  }

  private static func place(_ pivot: V, _ point: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(point - q.act(pivot), 1)
    return m
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Order in the performance is near front, far front, near rear, far rear.
  // Only the X component of a direction is local to that side of the hull.
  private struct Limb {
    var step = V.zero
    var swivel: Float = 0
    var upper = V.zero
    var lower = V.zero
    var loose: Float = 0
    var twist: Float = 0
    var spread: Float = 0
    var fingers = V.zero

    // Crossfade out of the planted solution into two directed rigid links.
    // The axes can keep moving while the weight transfers to another leg.
    mutating func reach(_ w: Float, _ arm: V, _ leg: V, _ roll: Float, _ claws: Float) {
      upper += (normalize(arm) - upper) * w
      lower += (normalize(leg) - lower) * w
      loose += (1 - loose) * w
      twist += (roll - twist) * w
      spread += (claws - spread) * w
    }
  }

  private struct Stance {
    var leg = Array(repeating: Limb(), count: 4)
    var travel = V.zero
    var shift = V(0, -0.265, 0)
    var angles = V(0.035, 0, 0)
    var jaw: Float = 0.055
    var blink: Float = 0
    var aim: Float = 0
    var focus: Float = 0

    // The eyes stop first. The heavier shell slews after them. Pick up
    // the near foreleg, open its three claws in sequence and stamp.
    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 403)
      let look = pulse(t, 21, 28, 69, 80) - 0.74 * pulse(t, 73, 81, 117, 128)
      let scan = pulse(t, 29, 62, 74, 104) - 0.74 * pulse(t, 87, 112, 124, 158)
      let cock = pulse(t, 165, 197, 201, 230)
      let lift = pulse(t, 187, 212, 230, 246)
      let stamp = pulse(t, 240, 248, 249, 268)
      let peer = pulse(t, 290, 332, 345, 387)
      let click = pulse(t, 314, 327, 328, 336) + 0.52 * pulse(t, 337, 343, 344, 352)
      let rise = sin(Float(tick) * 0.038)
      let lag = sin(Float(tick) * 0.038 - 1.09)
      let balance = cock + 0.61 * lift
      shift.x += (0.045 * scan - 0.084 * balance + 0.043 * stamp) * quiet
      shift.y += (0.044 * rise + 0.105 * cock - 0.116 * stamp - 0.096 * peer) * quiet
      shift.z += (0.03 * lag - 0.064 * balance + 0.117 * peer) * quiet
      angles.x += (0.04 * lag - 0.09 * cock + 0.107 * peer + 0.089 * stamp) * quiet
      angles.y += (0.24 * scan - 0.085 * lift + 0.079 * peer) * quiet
      angles.z += (0.065 * scan + 0.071 * cock - 0.091 * stamp) * quiet
      jaw += (0.026 * rise + 0.12 * click) * quiet
      aim = (look - 0.42 * scan - 0.38 * lift) * quiet
      focus = (0.51 * peer - 0.41 * cock) * quiet
      blink = (pulse(t, 138, 141, 143, 148) + pulse(t, 350, 353, 354, 361)) * quiet
      leg[0].step = V(0.06, 0.21, 0.10) * (lift * quiet)
      for f in 0..<3 {
        let delay = Float(f) * 4
        leg[0].fingers[f] = 0.39 * pulse(t - delay, 197, 207, 219, 232) * quiet
      }
      for i in 0..<4 {
        let pair: Float = i == 0 || i == 3 ? 1 : -1
        leg[i].swivel = (0.054 * lag + pair * (0.097 * scan + 0.13 * balance)) * quiet
      }
    }

    mutating func sink(_ w: Float) {
      shift.y -= 0.192 * w
      shift.z -= 0.055 * w
      angles.x += 0.12 * w
      focus += 0.51 * w
      for i in 0..<4 { leg[i].swivel += 0.13 * w }
    }

    // Retract the front pair, sweep the rear fins out as steering vanes.
    // The cuffs roll with the columns once the claws are clear of the turf.
    mutating func glide(_ front: Float, _ rear: Float) {
      for i in 0..<2 {
        leg[i].reach(front, V(1, 0.19, 0.41), V(0.53, -0.73, -0.59), 0.18, -0.26)
        leg[i + 2].reach(rear, V(0.86, 0.12, -0.63), V(-0.31, -0.48, -1), -0.39, -0.32)
      }
    }

    // A low charge behind the X, or throw one whole leg as a piston.
    // Chamber during the announcement. Finish the last stroke only on
    // contact, even if the cartridge holds the chamber for several seconds.
    mutating func strike(_ b: BattleBeat, _ w: Float, ram: Bool, rake: Bool) {
      let t = b.performanceAge * (b.move == .quickAttack ? 1.36 : 1)
      let h = b.impact
      let frames: Float = b.move == .focusPunch ? 7 : b.move == .rockSmash ? 8 : ram ? 5 : 6
      let miss = b.missed ? pulse(b.age, 79, 97, 99, 129) : 0
      let fire = b.missed ? miss : smooth(b.contact ?? 0, 0, frames)
      let wait = w * (1 - fire)
      let wind = pulse(t, 6, 43, 53, 77) * wait
      let drawBack = smooth(t, 36, 91) * w
      let cock = drawBack * (1 - fire)
      let approach = smooth(t, 62, 128) * wait
      let fly = smooth(t, 52, 84) * wait
      let spool = pulse(t, 83, 117, 123, 162) * wait
      let sight = smooth(t, 130, 179) * wait
      let press = fire * (1 - smooth(h, 9, 26))
      let crush = pulse(h, 4, 8, 9, 16)
      let recoil = arc(h, 10, 29)
      let land = pulse(h, 25, 30, 31, 37)
      let brake = 4 * w * (1 - w) * (1 - fire)
      let air = fly + press + 0.55 * recoil
      let tension = cock + press
      sink(wind + 0.82 * land)
      travel.y += 0.27 * fly + 0.18 * press + 0.28 * recoil + 0.16 * brake
      travel.y += 0.09 * (4 * fire * (1 - fire))
      travel.z += (ram ? 0.78 : -0.19) * approach + (ram ? 1.23 : -0.16) * press
      shift.z += 0.09 * crush - 0.075 * recoil
      travel.x += 0.29 * miss
      shift.y += 0.106 * spool - 0.065 * sight
      angles.x += 0.09 * fly + 0.11 * crush - 0.18 * recoil
      angles.z -= 0.12 * spool + 0.16 * miss
      jaw += 0.13 * wind + 0.22 * crush
      focus += 0.78 * tension
      glide(min(1, air), min(1, air + 0.23 * wind))
      if ram {
        angles.y += 0.23 * wind - 0.14 * fly + 0.071 * press + 0.16 * sight
        angles.z += 0.16 * fly - 0.16 * crush - 0.15 * sight
        shift.y -= 0.22 * approach + 0.24 * press
        leg[2].twist -= 0.44 * spool
        leg[3].twist += 0.39 * sight
        return
      }
      // Cock the camera-side shoulder behind the cross. The counterweight
      // on the opposite diagonal kicks out and trails through the recoil.
      angles.y += 0.32 * cock - 0.24 * press - 0.10 * crush + 0.18 * recoil
      angles.z += 0.18 * cock - 0.15 * press
      shift.x -= 0.10 * tension
      // Carry the loaded arm under the stroke until extension. Blending
      // both arms back to flight at mid-stroke would dip the leading cuff.
      let draw = V(1, 0.48 + 0.28 * spool, 0.15 + 0.24 * sight)
      let chamber = rake ? V(0.62, -0.32, 0.89) : V(0.29, -0.81, 0.58 + 0.31 * sight)
      let windRoll = 0.32 + 0.45 * spool + 0.31 * sight
      leg[0].reach(drawBack * (1 - smooth(h, 8, 13)), draw, chamber, windRoll, rake ? 0.48 : 0.28)
      let through = pulse(h, 5, 11, 12, 20)
      let arm = V(0.64 - 0.17 * through, -0.22, 1)
      let fist = V(-0.55 - (rake ? 0.71 : 0.12) * through, -0.41 - 0.12 * through, 1)
      leg[0].reach(press, arm, fist, -0.56 - 0.25 * through, rake ? 0.49 : -0.2)
      leg[0].reach(0.71 * recoil, V(1, 0.28, 0.71), V(0.37, -0.65, 1), 0.23, 0.31)
      // Draw the three tines in one by one as the forearm winds up.
      // Let them spring back in reverse order after contact.
      for f in 0..<3 {
        let lock = pulse(t - 6 * Float(f), 91, 104, 127, 146) * wait
        let release = pulse(h + Float(f), 10, 14, 15, 22)
        leg[0].fingers[f] = (rake ? 0.11 : -0.33) * lock + 0.22 * release
      }
      leg[3].reach(press, V(1, 0.13, -0.53), V(-0.31, -0.21, -1), -0.39, 0.21)
    }

    // Psychic lifts the whole chassis. Fan the front magnets, converge on
    // the opposing chest and pull with opposite rotations of the wrists.
    mutating func project(_ b: BattleBeat, _ w: Float, beam: Bool, orb: Bool) {
      let t = b.age, h = b.impact
      let wait = w * (1 - smooth(h, 0, 9))
      let gather = pulse(t, 4, 37, 42, 61) * wait
      let cast = pulse(t, 42, 63, 68, 96) * wait
      let hold = smooth(t, 45, 85) * wait
      let grip = smooth(t, 72, 112) * hold
      let pull = beam || orb ? 0 : sin((t - 86) * 0.115) * grip
      let cut = pulse(h, 0, 5, 7, 17)
      let returnArc = arc(h, 8, 28)
      let power = min(1, cast + hold + cut)
      let lift = min(1, 0.68 * cast + hold + cut + 0.44 * returnArc)
      sink(gather + 0.64 * pulse(h, 24, 29, 30, 37))
      travel.y += 0.42 * lift + 0.08 * pull
      shift.z += 0.19 * cast - 0.09 * gather + 0.08 * cut
      angles.x += -0.16 * hold + 0.09 * cast + 0.31 * cut - 0.08 * returnArc
      angles.y += 0.13 * pull - 0.15 * cut
      angles.z -= 0.094 * pull
      jaw += 0.12 * gather + (beam ? 0.34 : 0.14) * power
      focus += 0.49 * gather - 0.73 * cast + 0.54 * grip + 0.83 * cut
      aim -= 0.59 * pull
      glide(0, lift)
      // Roll Shadow Ball between opposing sets of claws. Peel them
      // away from the centerline as the sphere clears the silver cross.
      let gatherOrb = orb ? pulse(t, 33, 71, 84, 112) * wait : 0
      let open = orb ? smooth(t, 83, 112) * wait : 0
      angles.z += 0.19 * gatherOrb - 0.14 * open
      shift.z += 0.19 * open
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        let raise = -0.55 + 0.19 * s * pull - 0.18 * cut + (0.28 - s * 0.28) * gatherOrb
        let close = beam ? 0.43 : 0.04 - 0.29 * grip - 0.51 * gatherOrb + 0.78 * open
        leg[i].reach(gather, V(1, 0.61, 0.35), V(0.53, -1, 0.43), -0.33, -0.32)
        leg[i].reach(power, V(0.92, -0.12, 0.87), V(close, raise, 1),
                     0.57 * s * pull - 0.41 * cast + 0.59 * cut, 0.42 - 0.65 * cut)
        leg[i].twist += s * (0.75 * gatherOrb - 0.61 * open)
      }
    }

    // Both hands hit the fault at 54 (46 for Rock Slide). The rear pair
    // land first and take the weight while the front two finish the stamp.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let beat: Float = b.move == .rockSlide ? 46 : 54
      let wait = w * (1 - smooth(h, 0, 5))
      let load = pulse(t, 1, 17, 21, 31) * wait
      let jump = arc(t, 24, beat - 3) * wait
      let lift = pulse(t, 18, 32, beat - 11, beat) * wait
      let drop = pulse(t, beat - 4, beat + 2, beat + 4, beat + 19) * wait
      let press = smooth(t, beat, beat + 19) * wait
      let rumble = (0.63 * pulse(t, 74, 85, 86, 102) + 0.34 * pulse(t, 113, 121, 124, 139)) * wait
      let drive = pulse(h, 0, 4, 6, 14)
      let echo = pulse(h, 9, 14, 15, 27)
      sink(load + 1.36 * drop + 0.43 * press + 0.86 * drive + 0.38 * rumble)
      travel.y += 0.46 * jump
      shift.y += 0.095 * echo
      shift.z += 0.14 * drop + 0.11 * drive
      angles.x -= 0.31 * jump + 0.12 * echo
      angles.y += 0.21 * load - 0.12 * jump + 0.13 * rumble
      jaw += 0.29 * drop + 0.19 * drive
      blink = max(blink, 0.79 * drop)
      glide(0, jump * 0.64)
      for i in 0..<2 {
        leg[i].reach(lift, V(1, 0.53, 0.64), V(0.11, -0.49, 1), 0.22, 0.38)
        leg[i].swivel -= 0.11 * echo
      }
    }

    // Iron Defense draws in over the tines. Protect and the screens
    // close the claws in front of the X, then part them at the hard stop.
    mutating func shield(_ b: BattleBeat, _ w: Float, armor: Bool) {
      let t = b.age
      let set = pulse(t, 5, 34, 38, 64) * w
      let wall = pulse(t, 35, 65, 142, 191) * w
      let lock = pulse(t, 68, 86, 87, 106) * w
      let give = pulse(t, 87, 96, 97, 121) * w
      sink(0.8 * set + (armor ? 1.12 : 0.28) * wall + 0.44 * give)
      shift.z += 0.11 * lock - 0.09 * give
      angles.x -= 0.16 * wall
      jaw += 0.19 * lock
      focus += 0.36 * wall
      if armor {
        for i in 0..<4 {
          leg[i].swivel += 0.41 * wall - 0.21 * lock
        }
        angles.x += 0.18 * wall
        return
      }
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        leg[i].reach(wall, V(1, 0.32, 0.85), V(-0.67 + 0.44 * lock, -0.15 + s * 0.15, 1),
                     0.46 * s - 0.81 * lock, -0.27 + 0.7 * lock)
      }
    }

    // A delayed slash, a dropped stone and a direct ram have different
    // visual impacts. Count from the same contact used by the move ink.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .focusPunch, .lowKick, .poisonSting, .pursuit, .dig: return 7
      case .rockSmash, .bide, .psychic, .flail: return 8
      case .furyCutter, .armThrust, .spark, .headbutt, .rockSlide: return 6
      case .bite, .peck, .thunderShock, .earthquake: return 4
      case .mudSlap, .magnitude: return 3
      case .waterGun: return 2
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 19
      case .vitalThrow: return 22
      case .scratch, .cut:
        let cut = b.move == .cut
        let ready = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready * (1 - smooth(b.age, 217, 262)))
      default: return 0
      }
    }

    mutating func receive(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let slip = pulse(b.age, 44, 82, 93, 138)
        let tip = pulse(b.age, 52, 70, 75, 114)
        travel = V(-0.46 * slip, 0.23 * slip, -0.15 * slip)
        angles += V(-0.12, 0.37, 0.22) * tip
        aim += 0.71 * slip
        glide(slip, tip)
        return
      }
      let delay = Self.delay(b)
      // Even a late throw must settle before the 38-frame shot retires.
      // Reserve enough time for the hull to hit the floor before recall.
      let t = (b.impact - delay) * max(1, 33 / (37 - delay))
      let wait = (1 - smooth(t, 0, 5)) * w
      let brace = smooth(b.age, 22, b.ranged ? 78 : 118) * wait
      let pressure = min(1, b.pressure) * wait
      let mental = b.move == .psychic || b.move == .confusion
      let held = mental ? pulse(b.age, 81, 123, 215, 260) * wait : 0
      let sway = sin((b.age - 86) * 0.115) * held
      let shock = pulse(t, 0, 3, 4, 11)
      let drag = pulse(t, 2, 7, 8, 15)
      let hop = arc(t, 2, 16)
      let home = b.knockout ? 0 : arc(t, 17, 33)
      let crash = pulse(t, 12, 16, 17, 24)
      let returnStep = b.knockout ? 0 : smooth(t, 17, 33)
      let kick = smooth(t, 2, 16) * (1 - returnStep)
      let overhead = mental || b.move == .rockSlide || b.move == .rockTomb
      let sign: Float = overhead ? -1 : 1
      sink(0.49 * brace + 0.62 * pressure + 0.86 * crash)
      travel.y += 0.41 * held + 0.21 * hop + 0.12 * home
      travel.z += 0.37 * held - 0.36 * kick
      shift.z += -0.17 * shock + 0.08 * crash
      angles.x += 0.14 * brace - 0.29 * shock * sign + 0.09 * home - 0.16 * held
      angles.y += 0.17 * brace - 0.26 * shock + 0.26 * sway
      angles.z += 0.18 * shock - 0.12 * crash + 0.11 * sway
      blink = max(blink, pulse(t, 0, 2, 8, 17))
      focus += 0.36 * pressure + 0.31 * crash
      jaw += 0.29 * drag + 0.096 * pressure
      glide(0.57 * held + 0.36 * home, 0.57 * held + 0.58 * hop)
      for i in 0..<2 {
        let lead = i == 0
        leg[i].reach(lead ? drag : 0.63 * hop, V(1, 0.42, 0.54), V(0.38, -0.45, 1),
                     -0.45, 0.46)
      }
      if b.knockout {
        // Lose the rear suspension first. The remaining arm slips wide,
        // then the hull settles onto the flat disk under the mandible.
        let buckle = smooth(t, 9, 19)
        let fall = smooth(t, 14, 27)
        let bounce = arc(t, 27, 33)
        let roll = pulse(t, 8, 18, 20, 27)
        shift += (V(0, -700.0 / 768, 0) - shift) * fall
        shift.y += 0.065 * bounce
        angles += (V(0, -0.18, 0) - angles) * fall
        angles.z -= 0.18 * roll
        angles.x -= 0.13 * roll
        blink = max(blink, buckle)
        jaw *= 1 - fall
        for i in 0..<4 {
          let d: Float = i < 2 ? 1 : -1
          let slack = i < 2 ? fall : buckle
          leg[i].reach(slack, V(1, 0.41, 0.57 * d), V(0.76, -0.24, 0.89 * d), 0.19, -0.23)
        }
      }
    }

    // A short four-claw fan over a defeated opponent, then a higher
    // double salute when MoveFinish turns the winner to its trainer.
    mutating func salute(_ t: Float, _ w: Float, turning: Bool) {
      let bow = pulse(t, 0, 10, 12, 20) * w
      let fan = pulse(t, 10, 24, 31, 42) * w
      let lock = pulse(t, 22, 29, 30, 38) * w
      let land = pulse(t, 36, 43, 44, 55) * w
      let nod = pulse(t, 45, 51, 52, 56) * w
      sink(0.77 * bow + 0.68 * land)
      travel.y += (turning ? 0.10 : 0.27) * fan
      angles.x -= 0.21 * fan - 0.14 * nod
      angles.y += 0.12 * bow - 0.17 * lock
      jaw += 0.25 * lock + 0.084 * nod
      blink = max(blink, 0.87 * nod)
      glide(0, 0.74 * fan)
      for i in 0..<2 {
        leg[i].reach(fan, V(1, 0.23, 0.51), V(0.24, turning ? 0.43 : 0.04, 1),
                     0.56 - lock, 0.45 * lock)
      }
    }
  }

  // The lens is a shallow spherical patch tilted towards the sky. Contract
  // along its own vertical tangent, leaving the center of the socket fixed.
  private static func optics(_ m: inout [M], _ j: [RescueJoint], _ p: Stance, _ near: Float) {
    for i in [26, 28] {
      let s: Float = i == 26 ? 1 : -1
      let h = normalize(V(16 * s, 0, -6))
      let v = normalize(cross(normalize(V(34 * s, 82, 91)), h)) * s
      let center = j[i].pivot
      let pinch = max(p.blink, min(0.61, 0.41 * p.focus + 0.07))
      var lens = matrix_identity_float4x4
      let amount = v * (0.96 * pinch)
      lens.columns.0 -= SIMD4(amount * v.x, 0)
      lens.columns.1 -= SIMD4(amount * v.y, 0)
      lens.columns.2 -= SIMD4(amount * v.z, 0)
      lens.columns.3 += SIMD4(amount * dot(center, v), 0)
      m[i] = m[0] * lens
      let track = h * ((s * near * p.aim - 0.36 * p.focus) * 0.018)
      let iris = min(1.24, max(0.68, 1 - 0.31 * p.focus))
      var pupil = M(diagonal: SIMD4(iris, iris, iris, 1))
      pupil.columns.3 = SIMD4(center * (1 - iris) + track, 1)
      m[i + 1] = m[i] * pupil
    }
  }

  private static func solve(_ j: [RescueJoint], _ p: Stance, _ near: Float, _ space: M) -> [M] {
    let mirror = V(near, 1, 1)
    let hull = turn(p.angles.x, near * p.angles.y, near * p.angles.z)
    let center = j[0].pivot + p.shift * mirror
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    m[0] = space * place(j[0].pivot, center, hull)
    m[1] = m[0] * place(j[1].pivot, j[1].pivot, turn(p.jaw))
    optics(&m, j, p, near)
    for i in 0..<4 {
      let s: Float = i % 2 == 0 ? near : -near
      let d: Float = i < 2 ? 1 : -1
      let l = p.leg[i]
      let k = 2 + (s > 0 ? 0 : 6) + (i < 2 ? 0 : 12)
      let a = j[k].pivot, b = j[k + 1].pivot, c = j[k + 2].pivot
      let axle = length(b - a), blade = length(c - b)
      let socket = center + hull.act(a - j[0].pivot)
      let mark = V(s * (i < 2 ? 1.28 : 1.16), c.y, d * 1.02 - 0.03) + l.step * V(s, 1, 1)
      let delta = mark - socket
      let reach = min(axle + blade - 0.0001, max(blade - axle + 0.0001, length(delta)))
      let ray = normalize(delta)
      let pole = V(s, 0.81, d * (0.44 + l.swivel))
      let outward = normalize(pole - dot(pole, ray) * ray)
      let along = (axle * axle + reach * reach - blade * blade) / (2 * reach)
      let bend = sqrt(max(0, axle * axle - along * along))
      let arm = along * ray + bend * outward
      let keep = 1 - l.loose
      let side = V(s, 1, 1)
      var upper = normalize(arm * (keep / axle) + l.upper * side)
      let lower = normalize((delta - arm) * (keep / blade) + l.lower * side)
      let azimuth = turn(0, s * (-0.56 * d + l.twist))
      let base = azimuth.act(normalize(c - b))
      let shaft = Q(from: base, to: lower) * azimuth
      let pad = simd_slerp(turn(0, -s * d * 0.56), shaft, smooth(l.loose, 0, 0.66))

      // Keep the cuffs level at plant. When a leg leaves IK, clear both
      // the talon tips and the outer edge of the ring during pronation.
      if l.loose > 0 {
        let normal = pad.act(y)
        let edge = 0.323 * normal.y + 0.375 * length(V(normal.x, 0, normal.z))
        var floor = edge
        for f in (k + 3)...(k + 5) {
          floor = max(floor, 0.326 - pad.act(j[f].pivot - c).y)
        }
        let rise = (floor + 0.035 * l.loose - socket.y - blade * lower.y) / axle
        if upper.y < rise {
          let h = min(0.999, rise)
          upper = y * h + normalize(V(upper.x, 0, upper.z)) * sqrt(1 - h * h)
        }
      }
      let elbow = socket + axle * upper
      let wrist = elbow + blade * lower
      m[k] = space * place(a, socket, Q(from: s * x, to: upper))
      m[k + 1] = space * place(b, elbow, shaft)
      m[k + 2] = space * place(c, wrist, pad)
      for f in (k + 3)...(k + 5) {
        let pin = j[f].pivot
        let radial = normalize(V(pin.x - c.x, 0, pin.z - c.z))
        let angle = l.spread * (f == k + 3 ? 0.85 : 1) + l.fingers[f - k - 3]
        let curl = Q(angle: angle, axis: cross(-y, radial))
        m[f] = m[k + 2] * place(pin, pin, curl)
      }
    }
    return m
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 30, joints[0].name == "Hull", joints[3].name == "LFBlade",
      joints[22].name == "RHCuff", joints[29].name == "RPupil"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = own && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let entry = own ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 10, 51, 75)
    var weight: Float = 1
    if let b = beat {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end - 1)
      if side == b.side || !b.targetsSelf {
        let last: Float = b.knockout ? 89 : 37
        let acting = max(smooth(b.age, 0, 22) * weight, smooth(b.impact, 0, 4))
        busy = max(busy, acting * (1 - smooth(b.impact, last - 17, last)))
      }
    }
    var p = Stance(event.tick, 1 - busy)
    if let b = beat {
      if b.side != side {
        p.receive(b, weight)
      } else {
        // Accept the cartridge IDs even when the caller has grouped a
        // move under another physical performance in BattleBeat.
        let move = b.move.rawValue
        let mash = b.scriptMove == 309 || move == "meteor mash"
        let rake = b.scriptMove == 232 || move == "metal claw" || b.move == .cut || b.move == .scratch
        let beam = b.scriptMove == 63 || move == "hyper beam"
        let orb = b.scriptMove == 247 || move == "shadow ball"
        let armor = b.scriptMove == 334 || move == "iron defense" || b.move == .harden
        if mash || rake {
          p.strike(b, weight, ram: false, rake: rake)
        } else if b.move == .earthquake || b.move == .rockSlide || b.move == .magnitude {
          p.quake(b, weight)
        } else if b.targetsSelf || b.status || armor {
          p.shield(b, weight, armor: armor)
        } else if b.ranged || beam || orb {
          p.project(b, weight, beam: beam, orb: orb)
        } else {
          let ram = b.move == .tackle || b.move == .headbutt || b.move == .quickAttack
            || b.scriptMove == 36 || move == "take down"
          p.strike(b, weight, ram: ram, rake: false)
        }
        if b.knockout {
          p.salute(b.impact - 31, 1 - smooth(cheer, 0, 10), turning: false)
        }
      }
    } else if event.inBattle && cheer == 0 && (own ? event.sending : (event.foeThrow ?? 0) >= 32) {
      let folded = 1 - smooth(entry, -19, 0)
      p.glide(folded, 1 - smooth(entry, -16, -2))
      p.angles.x -= 0.17 * folded
      p.sink(pulse(entry, -4, 1, 2, own ? 7 : 16))
    }
    if !own && event.inBattle && event.finish?.won == false {
      let proud = beat.map { smooth($0.impact, 70, 87) } ?? 1
      p.shift.y += 0.12 * proud
      p.angles.x -= 0.14 * proud
      p.focus += 0.45 * proud
    }
    if cheer > 0 {
      p.salute(cheer, 1, turning: true)
      let flight = smooth(cheer, 13, 39)
      let spring = sin(.pi * flight)
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - flight) + 0.22 * spring
    }

    // Field applies the shared move's scale, pitch, lift and yaw AFTER
    // skinning. Work in level battle space so the long arms can strike
    // without sending the hull through the opponent. Keep send-out,
    // MoveFinish's jump and the recall at the end of a KO external.
    let yaw: Float = own ? 2.215 : -0.927
    let dx = dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let dz = dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    let undo = turn(-stage.tilt) * turn(0, -stage.yaw)
    var shift = p.travel * V(-side, 1, 1) - V(dx, stage.lift, dz)
    // Bulk Up changes the contact radius. Other scale changes, including
    // the fully hidden portion of Dig, belong to the shared stage.
    var scale: Float = beat?.move == .bulkUp ? stage.scale : 1
    if let b = beat, b.knockout && b.side != side {
      shift.y *= 1 - smooth(b.impact, 30, 36)
      shift *= 1 - smooth(b.impact, 38, 53)
      scale = 1
    }
    var space = M(undo)
    space.columns.3 = SIMD4(undo.act(shift), 1)
    if scale > 0 && scale != 1 {
      let k = 1 / scale
      space = M(diagonal: SIMD4(k, k, k, 1)) * space
    }
    return solve(joints, p, -side, space)
  }
}
