import simd

// Regular 327 (BPEE 308). Choreograph in packed units with the camera-side
// paw at +X. Mirror the motion for the ally while preserving the asymmetric bind.
enum SpindaRig {
  private typealias V = SIMD3<Float>
  private typealias Arm = SIMD4<Float>  // upper azimuth, rise, paw azimuth, rise
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ from: Float, _ to: Float) -> Float {
    let u = min(1, max(0, (t - from) / (to - from)))
    return 4 * u * (1 - u)
  }

  // A looping stumble. X is weight transfer, Y is knee yield, Z leads
  // the face around a crooked figure eight. The third step misses its beat,
  // doubles back, then catches up. Interpolate through the wrap as well.
  private static let marks: [(Float, V)] = [
    (0, V(-0.36, 0.09, -0.82)), (24, V(0.47, 0.28, -0.38)),
    (43, V(1, 0.94, 0.51)), (57, V(0.84, 0.46, 0.93)),
    (88, V(-0.26, 0.06, 0.34)), (110, V(-0.94, 0.79, -0.64)),
    (127, V(-0.76, 0.28, -1)), (155, V(0.53, 0.15, 0.22)),
    (169, V(0.7, 0.72, 0.79)), (185, V(0.27, 0.33, 0.68)),
    (201, V(0.87, 1, 0.13)), (226, V(0.13, 0.07, 0.55)),
    (252, V(-1, 0.87, 0.84)), (268, V(-0.87, 0.41, 0.18)),
  ]
  private static func weave(_ t: Float) -> V {
    let u = (t + 294).truncatingRemainder(dividingBy: 294)
    let i = marks.lastIndex { $0.0 <= u } ?? 0
    let n = marks.count
    func sample(_ k: Int) -> (Float, V) {
      let (time, point) = marks[(k + n) % n]
      return (time + (k < 0 ? -294 : k >= n ? 294 : 0), point)
    }
    let (a, p) = sample(i - 1)
    let (b, q) = sample(i)
    let (c, r) = sample(i + 1)
    let (d, s) = sample(i + 2)
    let f = (u - b) / (c - b)
    let v = (r - p) * ((c - b) / (c - a))
    let w = (s - q) * ((c - b) / (d - b))
    return q + (r - q) * (f * f * (3 - 2 * f)) + (v * (1 - f) - w * f) * (f * (1 - f))
  }

  private struct Side {
    var arm = Arm(15, -29, 48, -32)
    var wrist: Float = 0
    var reachOut = V.zero
    var foot = V.zero
    var pitch: Float = 0
    var toe: Float = 0
    var ear = V.zero
    var tip = V.zero
    var blink: Float = 0

    mutating func reach(_ w: Float, _ pose: Arm, _ bend: Float = 0) {
      arm += (pose - arm) * w
      wrist += (bend - wrist) * w
    }
  }

  private struct Motion {
    var hip = V.zero
    var belt = V.zero
    var bib = V.zero
    var look = V(-4, 0, 0)
    var tail = V.zero
    var smile: Float = 0
    var sniff: Float = 0
    var lead = Side(), far = Side()
    var roll: Float = 0
    var spin: Float = 0
    var rise: Float = 0
    var travel = V.zero

    init(_ tick: Int, _ free: Float) {
      let t = Float(tick % 294)
      let sway = weave(t) * free
      let drift = weave(t - 8) * free
      let lag = weave(t - 16) * free
      let breath = sin(Float(tick % 173) * (2 * .pi / 173))
      let step = smooth(free, 0.17, 1)
      let tiptoe = pulse(t, 23, 40, 47, 66) * step
      let hop = pulse(t, 94, 105, 111, 123) * step
      let stutter = (pulse(t, 155, 166, 169, 181) + pulse(t, 187, 199, 201, 215)) * step
      let check = pulse(t, 233, 250, 257, 272) * step
      hip = V(43 * sway.x, -24 * sway.y + 3 * breath, 17 * sway.z)
      belt = V(2 * sway.z, 9 * sway.z, 5 * sway.x)
      bib = V(8 * drift.z + 3 * drift.y, -15 * sway.z, -9 * drift.x)
      look += V(13 * lag.z - 4 * sway.y, 19 * drift.x - 8 * lag.z, -19 * lag.x + 7 * sway.z)
      look.x += 1.6 * breath
      let save = pulse(t, 185, 198, 203, 225) * free
      look += V(-12, 9, -13) * save
      lead.arm += Arm(26 * drift.z, 23 * drift.x, 35 * lag.z, 32 * lag.x)
      far.arm += Arm(-27 * drift.z, -25 * drift.x, -32 * lag.z, -39 * lag.x)
      lead.reach(save, Arm(-36, 1, -43, 24), 22)
      far.reach(save, Arm(49, -15, 91, 23), -18)
      lead.wrist += 16 * lag.z
      far.wrist -= 19 * drift.z
      lead.foot = V(10, 23, 49) * hop + V(23, 20, -38) * check
      far.foot = V(-15, 25, -42) * tiptoe + V(-5, 19, 38) * stutter
      lead.pitch = -14 * hop + 17 * check
      far.pitch = 19 * tiptoe - 11 * stutter
      lead.toe = 23 * hop
      far.toe = -17 * stutter
      tail = V(12 * drift.y, 32 * lag.x, -13 * sway.z)
      let twitch = (pulse(t, 64, 69, 70, 78) - 0.6 * pulse(t, 71, 78, 79, 90)) * free
      lead.ear = V(10 * drift.z, 8 * lag.x, 12 * (drift.x - lag.x) + 15 * twitch)
      far.ear = V(-8 * lag.z + 8 * save, -7 * drift.x, 11 * (sway.x - drift.x) + 6 * drift.y)
      lead.tip = V(-13 * lag.z, 0, -16 * twitch - 11 * lag.y)
      far.tip = V(8 * drift.z, 0, 13 * lag.y + 12 * save)
      let blink = pulse(t, 120, 124, 127, 132)
      lead.blink = (blink + pulse(t, 198, 203, 207, 214)) * free
      far.blink = (blink + pulse(t, 203, 207, 208, 212)) * free
      sniff = twitch + 0.54 * pulse(t, 78, 83, 85, 93) * free
      smile = 0.38 * save + 0.11 * breath
    }

    mutating func appear(_ t: Float) {
      let pop = pulse(t, -1, 9, 14, 25)
      let catchFoot = pulse(t, 20, 27, 28, 40)
      let list = pulse(t, 23, 34, 35, 54)
      hip += V(25 * list, -34 * catchFoot, 15 * pop)
      bib += V(14 * catchFoot, -31 * pop, -12 * list)
      look += V(-16 * pop + 21 * catchFoot, 9 * list, -20 * list)
      lead.reach(pop, Arm(-21, 4, 0, 41))
      far.reach(pop, Arm(24, 4, 41, 17))
      lead.foot += V(27, 42, 54) * pop
      far.foot += V(-19, 41, -54) * pop
      lead.pitch -= 18 * pop
      far.pitch += 18 * pop
      fold(21 * pop - 13 * catchFoot, -13 * list)
      tail.x -= 21 * catchFoot
    }

    mutating func fold(_ back: Float, _ sweep: Float) {
      lead.ear += V(-back, -0.35 * sweep, sweep)
      far.ear += V(-0.77 * back, 0.5 * sweep, 0.79 * sweep)
      lead.tip += V(-0.69 * back, 0, 0.66 * sweep)
      far.tip += V(-0.81 * back, 0, 0.51 * sweep)
    }

    // Three uneven transfers, a false stop on the second, and a final
    // cross-body catch. Release the paw opposite the pad carrying the weight.
    mutating func dance(_ t: Float, _ weight: Float) {
      let l = pulse(t, 6, 29, 37, 64) + pulse(t, 92, 116, 125, 147)
      let r = pulse(t, 41, 68, 76, 107) + pulse(t, 132, 153, 158, 184)
      let lean = (l - r) * weight
      let delay = pulse(t, 16, 42, 46, 72) - pulse(t, 52, 79, 86, 115)
      let kick = pulse(t, 107, 127, 131, 153) - pulse(t, 143, 164, 168, 196)
      let swing = (delay + kick) * weight
      let dip = (l + r) * weight
      let turn = pulse(t, 67, 84, 86, 101) * weight
      hip += V(47 * lean, -15 * dip + 14 * turn, 16 * swing)
      belt += V(2 * dip, -13 * lean, 6 * lean)
      bib += V(8 * swing, 24 * lean, -13 * lean)
      look += V(-10 * dip + 22 * turn, -32 * swing, -30 * swing + 13 * turn)
      lead.reach(l * weight, Arm(-22, 0, -32, 36), 26)
      lead.reach(r * weight, Arm(36, -42, 99, -13), -20)
      far.reach(r * weight, Arm(-24, 2, -40, 38), -24)
      far.reach(l * weight, Arm(43, -38, 92, -4), 21)
      let skip = (pulse(t, 48, 64, 74, 89) + pulse(t, 140, 152, 155, 169)) * weight
      let stamp = (pulse(t, 15, 29, 34, 48) + pulse(t, 102, 113, 121, 138)) * weight
      lead.foot += V(19, 28, 52) * skip
      far.foot += V(-21, 29, -41) * stamp
      lead.pitch -= 13 * skip
      far.pitch += 14 * stamp
      lead.toe += 28 * skip
      far.toe -= 33 * stamp
      tail += V(17 * turn, 40 * swing, 0)
      fold(11 * turn, 15 * (lean - swing))
      smile += 0.83 * dip
      lead.blink = max(lead.blink, turn)
    }

    // Scoop with one mitten, then bring the other up under the chin.
    // The ears uncurl in sequence as the gaze locks on the target.
    mutating func beam(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let prep = weight * (1 - smooth(h, 0, 9))
      let gather = pulse(t, 4, 35, 43, 69) * prep
      let aim = smooth(t, 43, 67) * prep
      let lock = smooth(t, 65, 107) * aim
      let snap = pulse(h, 0, 5, 7, 16)
      let nod = pulse(h, 9, 17, 19, 31)
      let orbit = 2 * Float.pi * smooth(t, 45, 126)
      hip += V(-31 * gather + 24 * aim, -30 * gather - 23 * nod, -17 * gather + 18 * aim)
      belt.y -= 11 * gather
      bib += V(-11 * gather + 13 * aim - 9 * snap, 27 * gather - 12 * aim, -8 * aim)
      look += V(21 * gather - 11 * snap + 18 * nod, -29 * gather, 26 * gather - 16 * aim)
      look += V(8 * sin(orbit), -10 * cos(orbit), 11 * cos(orbit)) * aim
      lead.reach(gather, Arm(31, -41, 90, -17))
      far.reach(gather, Arm(-17, -21, -34, 0))
      lead.reach(aim, Arm(52, -21, 82, 23), -19)
      far.reach(aim, Arm(23, -35, 78, 8), 16)
      lead.reach(lock, Arm(9, -5, 20, 24), 18)
      far.reach(lock, Arm(44, -22, 91, 19), -17)
      lead.reach(snap, Arm(-24, -17, -28, 16))
      far.reach(snap, Arm(-20, -5, -8, 23))
      lead.blink = max(lead.blink, gather)
      far.blink = max(far.blink, 0.72 * gather)
      smile += aim + snap
      fold(16 * gather - 13 * snap + 11 * nod, 12 * aim * sin(orbit))
      lead.ear.z += 17 * lock
      far.ear.z -= 16 * pulse(t, 68, 112, 184, 239) * prep
      tail.y += 34 * aim * cos(orbit)
    }

    mutating func applaud(_ t: Float, _ weight: Float) {
      let ready = pulse(t, 3, 34, 139, 180) * weight
      let clap =
        (pulse(t, 33, 48, 51, 67) + pulse(t, 63, 77, 80, 99)
          + pulse(t, 104, 120, 125, 145)) * weight
      let nod =
        (pulse(t, 45, 56, 58, 73) + pulse(t, 73, 86, 90, 103)
          + pulse(t, 118, 134, 136, 157)) * weight
      let bow = pulse(t, 135, 157, 164, 202) * weight
      hip.y -= 16 * clap + 24 * bow
      bib.x += 5 * clap + 17 * bow
      look += V(13 * nod - 13 * ready + 26 * bow, 14 * ready, 16 * ready - 16 * nod)
      lead.reach(ready, Arm(13, -14, 34, 13))
      far.reach(ready, Arm(17, -10, 43, 9))
      lead.reach(clap, Arm(105, -15, 144, 8), -24)
      far.reach(clap, Arm(105, -15, 144, 8), 24)
      lead.reachOut = V(-69, 3, 92) * clap
      far.reachOut = V(56, 17, 99) * clap
      fold(12 * nod - 11 * bow, -7 * nod)
      smile += ready
      lead.blink = max(lead.blink, bow)
      far.blink = max(far.blink, bow)
      tail.x += 21 * nod
    }

    // The default charge slides back .24 tiles. Put each foot on its
    // own fixed marks during that retreat. The other foot moves only
    // during the four little backward steps. Release both on takeoff.
    mutating func shuffle(_ t: Float, _ w: Float) {
      let retreat = 184.32 * smooth(t, 23, 89)
      let first = smooth(t, 23, 39)
      let second = smooth(t, 39, 55)
      let third = smooth(t, 55, 71)
      let fourth = smooth(t, 71, 89)
      lead.foot.z += (retreat - 55 * first - 129.32 * third) * w
      far.foot.z += (retreat - 126 * second - 58.32 * fourth) * w
      let a = (arc(t, 23, 39) + arc(t, 55, 71)) * w
      let b = (arc(t, 39, 55) + arc(t, 71, 89)) * w
      lead.foot.y += 23 * a
      far.foot.y += 19 * b
      lead.pitch += 9 * a
      far.pitch += 11 * b
      bib.z += 8 * (a - b)
      look.z -= 11 * (a - b)
    }

    // Cock the wrong paw first. The loaded shoulder is the one on the
    // camera side. Pound hangs in the air until the four-frame downswing.
    mutating func strike(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let t = b.performanceAge
      let h = b.impact
      let dizzy = b.move.rawValue == "dizzy punch"
      let punch = b.move == .focusPunch || b.move == .rockSmash || dizzy
      let pound = b.move == .pound
      let tackle = b.move == .tackle
      let facade = b.move.rawValue == "facade"
      let start = punch ? smooth(t, 5, 28) : smooth(t, 13, 53)
      let approach = punch ? smooth(t, 49, 83) : smooth(t, 92, 163)
      let snap: Float
      if pound || (tackle && b.side < 0) {
        snap = smooth(b.contact ?? 0, 0, pound ? 4 : 5)
      } else {
        snap = smooth(h, 0, b.move == .rockSmash ? 8 : punch ? 7 : 4)
      }
      let wind = start * weight * (1 - snap)
      let coil = wind * (1 - approach)
      let rush = wind * approach
      let crush = snap * (1 - smooth(h, punch ? 11 : 6, punch ? 20 : 15))
      let recoil = pulse(h, punch ? 10 : 6, 17, 19, 29)
      let plant = pulse(h, 20, 28, 29, 37)
      // Short arms. Finish the gap left by the stage with one last
      // skip, then give it back during the airborne return. Sample the
      // actual strike distance, including an interrupted approach.
      if snap > 0 && h < 28 && (pound || tackle || facade || punch) {
        var atHit = b
        atHit.contact = pound ? 4 : b.move == .rockSmash ? 8 : punch ? 7 : 5
        var mark = Pose(position: .zero, yaw: 0)
        atHit.apply(&mark, actor: b.side)
        let along = dot(mark.position, SIMD2<Float>(0.8, -0.6) * b.side)
        let reach: Float = (facade || tackle) ? 0.48 : 0.61
        let extra = min(0.72, max(0, 2.6 - along - reach - 0.39))
        let back = smooth(h, punch ? 12 : 8, punch ? 28 : 26)
        travel.z += 768 * extra * snap * (1 - back)
        if !pound { rise += 48 * (4 * snap * (1 - snap)) }
      }
      if pound {
        let pin = 768 * 0.047 * b.load * (1 - snap)
        lead.foot.z += pin
        far.foot.z += pin
        rise += 47 * arc(b.contact ?? 0, 0, 4)
      } else if tackle && b.side < 0 {
        let pin = 768 * 0.065 * pulse(t, 23, 89, 105, 141) * (1 - snap)
        lead.foot.z += pin
        far.foot.z += pin
        let skip = sin(b.gait * 0.5) * b.gallop * wind
        lead.foot.z += 48 * skip
        far.foot.z -= 47 * skip
        look.z += 16 * skip
      } else if tackle || facade || dizzy {
        shuffle(t, weight * (1 - snap))
        let spring = tackle ? arc(t, 99, 124) : arc(t, 99, 139)
        let bound = tackle ? arc(t, 171, 181) : arc(t, 139, 181)
        rise += (66 * spring + (tackle ? 17 : 122) * bound) * wind
        lead.foot.z += 38 * (spring - bound) * wind
        far.foot.z -= 43 * (spring - bound) * wind
      }
      if b.move == .focusPunch {
        // The stage clearance for a pitched body isn't needed on the
        // long one-foot hold. Keep the near pad on its mark until launch.
        rise -= 768 * stage.lift * smooth(t, 82, 89) * (1 - smooth(h, 0, 3))
        let rockBack = 768 * 0.057 * smooth(t, 89, 141) * rush
        lead.foot.z += rockBack
        far.foot.z += rockBack
        far.pitch += 12 * rush
      }
      let flight = smooth(stage.lift + rise / 768, 0, 0.18) * wind
      let rock = 0.68 * sin((t - 90) * 0.087) * rush
      hip += V(-32 * coil + 24 * rush - 22 * plant, -32 * coil - 26 * plant, -16 * coil)
      belt += V(5 * coil, 14 * wind - 14 * crush, -4 * rush)
      bib += V(14 * coil - 8 * flight + 17 * crush, 32 * wind - 37 * crush, 12 * coil - 12 * rush)
      look += V(
        -12 * rush + 19 * crush - 13 * recoil, 13 * wind - 14 * crush, -20 * wind + 36 * crush)
      look += V(8 * rock, 7 * recoil, 19 * rock - 22 * recoil)
      lead.reach(wind, Arm(-41, -17, 8, 9), -31)
      far.reach(wind, Arm(49, -23, 99, 15), 18)
      lead.reach(rush, pound ? Arm(-17, 7, 29, 55) : Arm(-54, -8, -19, 18), 20)
      far.reach(rush, Arm(22, -34, 78, -31))
      if punch {
        // Wind the little fist in a circle before letting go. The spiral
        // travels back down the other arm as the body unwinds.
        let crank = 2 * Float.pi * smooth(t, 28, 103)
        let crankWeight = wind * pulse(t, 12, 32, 93, 115)
        lead.arm += Arm(28, 16, 40, 0) * (sin(crank) * crankWeight)
        lead.arm.w += 35 * cos(crank) * crankWeight
        lead.wrist += 38 * sin(crank) * crankWeight
        far.arm.w += 21 * sin(crank - 0.9) * crankWeight
        if dizzy {
          spin -= 360 * smooth(h, 9, 29)
          look.y += 27 * pulse(h, 9, 14, 17, 24) - 17 * pulse(h, 20, 26, 27, 35)
        }
      }
      if tackle || facade {
        // Feign a fall, then crash in sideways with the haunch and cheek.
        let bluff = pulse(t, 43, 75, 81, 119) * wind
        let flop = rush * (tackle ? 0.48 : 1)
        look.z += 34 * bluff - 23 * flop
        bib.y -= 76 * crush
        bib.z -= 11 * crush
        belt.y -= 22 * crush
        look.y -= 27 * crush
        lead.blink = max(lead.blink, bluff)
        lead.reach(crush, Arm(0, -32, 35, -57), 28)
        far.reach(crush, Arm(-49, -3, -72, 29))
        far.foot += V(-24, 49, -67) * crush
        far.pitch += 12 * crush
      } else {
        // Unwind into a roundhouse, with the mitt arriving palm down.
        // The rising cross comes from under the chin instead.
        let paw = pound ? Arm(41, 3, 71, -7) : Arm(40, -9, 61, 12)
        lead.reach(crush, paw, pound ? -29 : 25)
        far.reach(crush, Arm(-43, -21, -25, -41), -23)
        bib.y += (pound ? 6 : -8) * crush
        look.x -= 15 * crush
        look.z -= 17 * crush
        lead.reachOut = V(-9, 24, 88) * crush
        hip.z += (punch ? 56 : 41) * crush
        far.foot += V(-21, 27, -59) * crush
        far.pitch += 23 * crush
      }
      lead.reach(recoil, Arm(4, -8, 21, 35), -28)
      far.reach(recoil, Arm(-31, -5, -13, 29), 21)
      lead.foot += V(21, 38, 45) * flight + V(0, 26, -31) * recoil
      far.foot += V(-24, 37, -60) * flight + V(0, 34, 44) * recoil
      lead.pitch -= 21 * flight
      far.pitch += 21 * flight - 14 * recoil
      smile += 0.79 * crush
      fold(21 * flight - 19 * crush + 12 * recoil, -13 * wind + 18 * crush - 9 * plant)
      tail += V(-19 * coil + 22 * recoil, -38 * wind + 49 * crush, 0)
      if b.missed {
        let trip = pulse(b.age, 88, 112, 115, 143)
        look += V(26, 29, 31) * trip
        bib.z += 19 * trip
        lead.reach(trip, Arm(-18, 1, -41, 24))
        far.foot += V(-27, 38, 53) * trip
      }
    }

    mutating func react(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      if b.missed {
        let slip = pulse(b.age, 48, 79, 91, 137)
        let skip = pulse(b.age, 51, 68, 73, 95)
        look += V(-13, -34, -23) * slip
        bib += V(-7, 21, -14) * slip
        lead.foot += V(11, 41, -39) * skip
        far.pitch -= 16 * skip
        far.reach(slip, Arm(-31, -6, -17, 37))
        fold(12 * skip, 17 * slip)
        return
      }
      // Several effects do their actual damage a few display ticks after
      // the HP write. Let the pressure through before snapping the head.
      let delay: Float
      switch b.move {
      case .focusPunch, .lowKick, .doubleKick, .dig, .poisonSting: delay = 7
      case .rockSmash, .bide: delay = 8
      case .armThrust, .spark, .vitalThrow: delay = 6
      case .bite, .karateChop, .thunderShock: delay = 4
      case .leafBlade: delay = 3
      case .strength: delay = 5
      default: delay = 0
      }
      let t = b.impact - delay
      let brace = smooth(b.performanceAge, 57, 136) * weight * (1 - smooth(t, 0, 6))
      let bind = min(1, b.pressure) * weight * (1 - smooth(t, 0, 8))
      let tremble = sin(b.age * 0.31) * bind
      let hit = pulse(t, 0, 3, 5, 13)
      let whip = pulse(t, 1, 6, 8, 16)
      let catchFoot = pulse(t, 9, 15, 16, 24)
      let settle = pulse(t, 17, 21, 22, 29)
      let lift = smooth(stage.lift, 0, 0.17) * (1 - smooth(t, 14, 22))
      hip += V(-17 * brace, -18 * brace - 31 * catchFoot, -22 * hit + 11 * settle)
      belt.y -= 11 * hit
      bib += V(8 * brace - 21 * hit + 14 * catchFoot, 18 * hit, 13 * hit - 7 * settle)
      look += V(5 * brace - 30 * whip + 22 * catchFoot, -22 * whip, 21 * hit - 14 * catchFoot)
      look += V(-13 * bind, 7 * tremble, 12 * bind + 6 * tremble)
      lead.reach(brace, Arm(35, -22, 84, 16))
      far.reach(brace, Arm(41, -29, 72, 21))
      lead.reach(bind, Arm(21, -28, 85, 27), 24)
      far.reach(bind, Arm(47, -34, 83, 13), -24)
      lead.reach(whip, Arm(0, 0, 9, 36), -22)
      far.reach(whip, Arm(-41, -16, -51, 11), 21)
      far.reach(catchFoot, Arm(21, -39, 63, -44))
      lead.foot += V(15, 33, 61) * lift
      far.foot += V(-17, 21, -34) * lift
      lead.pitch -= 22 * lift
      far.pitch += 19 * lift
      fold(-15 * hit + 24 * whip - 11 * catchFoot, -18 * whip + 12 * settle)
      tail += V(15 * hit - 15 * catchFoot, 32 * whip, 0)
      smile += hit
      lead.blink = max(lead.blink, hit, bind)
      far.blink = max(far.blink, whip, 0.72 * bind)
      if b.knockout {
        // Buckle, roll over the short outside leg, bounce once on the
        // cheek. Curl the low ear away from the ground before it arrives.
        let down = smooth(t, 8, 26)
        let flop = pulse(t, 23, 26, 26, 33)
        let rebound = pulse(t, 26, 32, 32, 39)
        roll = 87 * down + 3 * flop - 3 * rebound
        spin = 18 * down
        travel.x -= 164 * down
        // The stage springs an upright defender back to its mark. Keep
        // the cheek down through that hop, then release into the KO fade.
        rise -= 768 * stage.lift * pulse(b.impact, 16, 24, 34, 42)
        hip.x -= 95 * down
        bib *= 1 - down
        look += (V(3, 12, 0) - look) * down
        lead.reach(down, Arm(66, -24, 94, -22))
        far.reach(down, Arm(5, -51, 21, -69))
        lead.ear += V(-22, 0, 38) * down
        lead.tip += V(-12, 0, -14) * flop
        far.ear.z -= 13 * down
        far.tip.z += 27 * (flop - rebound)
        far.foot += V(-25, 18, 36) * rebound
        tail.y -= 21 * down
        smile -= 0.49 * down
        lead.blink = max(lead.blink, smooth(t, 2, 8))
        far.blink = max(far.blink, smooth(t, 2, 8))
      }
    }

    // The trainer's shot adds its own jump. The short celebration on the
    // knockout clock supplies its own height, including for a winning foe.
    mutating func win(_ t: Float, staged: Bool, held: Bool) {
      let crouch = pulse(t, 0, 11, 12, 21)
      let air = arc(t, 13, 39)
      let star = pulse(t, 12, 21, 28, 41)
      let land = pulse(t, 33, 41, 42, 53)
      let balance = held ? smooth(t, 36, 53) : pulse(t, 36, 53, 62, 80)
      let wave = pulse(t, 46, 54, 56, 68)
      if !staged {
        rise += 182 * air
        spin += 360 * smooth(t, 13, 39)
        look.y += 27 * pulse(t, 10, 18, 21, 26) - 32 * pulse(t, 26, 31, 33, 44)
      }
      hip += V(41 * balance, -33 * crouch - 29 * land, 8 * star)
      belt.y -= 17 * star
      bib += V(13 * crouch - 14 * star + 13 * land, -23 * star, -9 * balance)
      look += V(17 * crouch - 13 * star + 20 * land, 17 * star, 23 * star - 24 * balance)
      lead.reach(crouch, Arm(63, -35, 106, -4))
      far.reach(crouch, Arm(55, -36, 89, 0))
      lead.reach(star, Arm(-5, 6, 5, 44), 29)
      far.reach(star, Arm(5, 5, -7, 27), -20)
      lead.reach(balance, Arm(13, 2, 23, 33), 31 * wave)
      far.reach(balance, Arm(31, -34, 95, 8))
      lead.foot += V(38, 39, 69) * air
      far.foot += V(-27, 53, -58) * air + V(-15, 33, 33) * balance
      lead.pitch -= 19 * air
      far.pitch += 21 * air - 14 * balance
      fold(12 * star - 16 * land, 16 * star - 13 * wave)
      tail.y += 43 * star - 36 * wave
      lead.blink = max(lead.blink, wave)
      smile += star + balance
    }
  }

  // Orient the two links from their actual oblique axes. The extra rings
  // get half the socket and elbow angles to keep volume on a deep fold.
  private static func sleeve(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ side: Side, _ q: inout [Q]
  ) {
    func aim(_ yaw: Float, _ rise: Float, _ bind: V) -> Q {
      let azimuth = Q(angle: -s * yaw * rad, axis: y)
      let elevation = Q(angle: s * rise * rad, axis: z)
      return azimuth * elevation * Q(from: normalize(bind), to: s * x)
    }
    let arm = side.arm
    let upper = j[i + 1].pivot - j[i].pivot
    let lower = j[i + 3].pivot - j[i + 1].pivot
    q[i] = q[2] * aim(arm.x, arm.y, upper)
    q[i - 1] = simd_slerp(q[2], q[i], 0.5)
    q[i + 2] = q[2] * aim(arm.z, arm.w, lower)
    q[i + 1] = simd_slerp(q[i], q[i + 2], 0.5)
    q[i + 3] = q[i + 2] * turn(V(side.wrist, 0, s * side.wrist * 0.47))
  }

  private static func pose(_ joints: [RescueJoint], _ m: Motion, _ near: Float, _ undo: Q)
    -> [simd_float4x4]
  {
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    var q = Array(repeating: Q(angle: 0, axis: y), count: joints.count)
    var delta = Array(repeating: V.zero, count: joints.count)
    q[0] = turn(m.belt * angles)
    q[2] = turn(m.bib * angles)
    q[1] = simd_slerp(q[0], q[2], 0.48)
    q[4] = turn(m.look * angles)
    q[3] = simd_slerp(q[2], q[4], 0.42)
    q[5] = q[0] * turn(m.tail * angles)
    q[6] = q[4] * turn(V(8 * m.smile, 0, 0))
    q[7] = q[4]
    delta[0] = m.hip * mirror
    delta[6] = q[4].act(V(0, -12, 7) * m.smile)
    delta[7] = q[4].act(V(0, 7 * m.sniff + 3 * m.smile, 5 * m.sniff))

    for i in [8, 20] {
      let s: Float = i == 8 ? 1 : -1
      let side = s == near ? m.lead : m.far
      q[i] = q[4] * turn(side.ear * angles)
      q[i + 1] = q[i] * turn((0.37 * side.ear + 0.43 * side.tip) * angles)
      q[i + 2] = q[i + 1] * turn(0.61 * side.tip * angles)
      q[i + 3] = q[4]
      q[i + 4] = q[4]
      delta[i + 3] = q[4].act(V(4 * s, -40, 11) * side.blink)
      delta[i + 4] = q[4].act(V(s, 61, 4) * side.blink)
      sleeve(joints, i + 6, s, side, &q)

      // Round the shoulders forward in the clap, sharing extension
      // between the socket, forearm and the soft pad of the mitten.
      let reach = q[2].act(side.reachOut * mirror)
      delta[i + 5] = 0.18 * reach
      delta[i + 6] = 0.39 * reach
      delta[i + 7] = 0.28 * reach
      delta[i + 8] = 0.59 * reach
      delta[i + 9] = 0.03 * reach

      // The whole sole ring is flat. Use the measured front/back limits
      // for its support point when rolling onto the toe or heel.
      let leg = i + 10
      let foot = i + 11
      q[foot] = turn(V(side.pitch, near * side.toe, 0))
      let a = sin(side.pitch * rad)
      delta[foot] = side.foot * mirror + y * max(83 * a, -84 * a)
      // The thigh is sewn into the belly. Keep its widest section
      // halfway between the hip and the ankle even on a high toe flick.
      q[leg] = simd_slerp(q[0], q[foot], 0.48)
      let mid = joints[leg].pivot - y * (66 / 768)
      let upper = q[0].act(mid - joints[0].pivot) + joints[0].pivot
      let lower = q[foot].act(mid - joints[foot].pivot) + joints[foot].pivot
      let current = q[0].act(joints[leg].pivot - joints[0].pivot) + joints[0].pivot
      let shift = 0.5 * (upper + lower) - current - q[leg].act(mid - joints[leg].pivot)
      delta[leg] = 768 * shift + 0.5 * (delta[foot] - delta[0])
    }

    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    for (i, joint) in joints.enumerated() {
      var matrix = simd_float4x4(q[i])
      let p = SIMD4(joint.pivot, 1)
      // Each sole has an independent ground target. All other links
      // inherit the transformed parent socket.
      let base = i == 0 || i == 19 || i == 31 ? p : result[joint.parent] * p
      matrix.columns.3 = base + SIMD4(delta[i] / 768 - q[i].act(joint.pivot), 0)
      result.append(matrix)
    }

    let bank = Q(angle: -near * m.roll * rad, axis: z)
    var floor: Float = 0
    if m.roll > 0 {
      // Transfer support from the outside sole to the flank and cheek.
      // These are points on the packed silhouette, before the final yaw.
      func support(_ bone: Int, _ p: V) -> Float {
        let v = result[bone] * SIMD4(p * mirror / 768, 1)
        return bank.act(V(v.x, v.y, v.z)).y
      }
      let foot = near > 0 ? 19 : 31
      floor = support(foot, V(220, 21, -11))
      for pad in [V(206, 0, 31), V(204, 0, -47), V(180, 0, -74), V(140, 0, -84)] {
        floor = min(floor, support(foot, pad))
      }
      floor = min(floor, support(0, V(258, 181, -11)), support(4, V(324, 579, -12)))
      floor = min(floor, support(4, V(356, 660, -11)), support(4, V(363, 748, -11)))
      floor = min(floor, support(4, V(342, 663, 91)), support(4, V(347, 752, 88)))
      floor -= min(m.lead.foot.y, m.far.foot.y) / 768
    }
    let spin = Q(angle: near * m.spin * rad, axis: y)
    var stage = simd_float4x4(undo * spin * bank)
    stage.columns.3 = SIMD4(undo.act((m.travel * mirror + m.rise * y) / 768 - floor * y), 1)
    return result.map { stage * $0 }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 32, joints[5].name == "Bobtail", joints[8].name == "LEar",
      joints[31].name == "RSole"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    var beat = event.inBattle ? event.shot : nil
    if let b = beat, b.side == near && b.targetsSelf && !b.missed { beat = nil }
    let cheer = event.inBattle && hero ? event.finish?.cheer ?? 0 : 0
    let held = event.inBattle && !hero && event.finish?.won == false
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    var busy = held && beat == nil ? 1 : pulse(cheer, 0, 11, 57, 80)
    var weight: Float = 0
    if let b = beat {
      let end: Float =
        b.status
        ? b.statusDuration
        : b.move == .absorb ? 426 : b.move == .rockTomb || b.move == .rockThrow ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 48, end - 1)
      var recover = 1 - smooth(b.impact, 18, 37)
      if b.knockout {
        recover = b.side == near || held ? 1 : 1 - smooth(b.impact, 72, 89)
      }
      // Even on a very late result the impact takes both feet out of
      // idle. Preserve the exact pose where the clocks first splice.
      let active = max(smooth(b.age, 0, 24) * weight, smooth(b.impact, 0, 6))
      busy = max(busy, active * recover)
    } else if event.inBattle && entry >= 0 {
      busy = max(busy, 1 - smooth(entry, 33, 55))
    }
    var m = Motion(event.tick + (hero ? 0 : 59), 1 - busy)
    var undo = Q(angle: 0, axis: y)
    if let b = beat {
      // BattleBeat owns world travel, ballistic height and fade. Remove
      // its generic whole-body tilt and yaw before placing the two pads.
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: -near)
      undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
      if b.side == -near {
        // Match the leader's moves by printed name so the rig also builds
        // against move tables that only have the rescue/early gym cases.
        switch b.move.rawValue {
        case "teeter dance", "encore":
          m.travel.z -= 768 * dot(stage.position, SIMD2<Float>(0.8, -0.6) * b.side)
          if b.move.rawValue == "encore" {
            m.applaud(b.age, weight)
          } else {
            m.dance(b.age, weight)
          }
        case "psybeam", "confusion", "hypnosis", "psychic":
          m.beam(b, weight)
          if b.move == .confusion {
            let lock = smooth(b.age, 85, 103) * (1 - smooth(b.impact, 0, 5))
            m.rise -= 768 * stage.lift * lock
          }
        case "facade", "dizzy punch": m.strike(b, weight, stage)
        default:
          if b.ranged {
            if b.targetsSelf { m.dance(b.age, weight) } else { m.beam(b, weight) }
          } else {
            m.strike(b, weight, stage)
          }
        }
        // On an early HP write, announcement time freezes with the
        // preload still translated. Recover that residual on the return
        // arc, so dropping the shot does not teleport the supporting foot.
        if b.impact > 8 {
          switch b.move {
          case .pound, .tackle, .quickAttack, .rockThrow, .rockTomb:
            var end = b
            end.contact = 60
            var rest = Pose(position: .zero, yaw: 0)
            end.apply(&rest, actor: b.side)
            let release = 768 * smooth(b.impact, 8, 26)
            m.travel.z -= release * dot(rest.position, SIMD2<Float>(0.8, -0.6) * b.side)
            m.rise -= release * rest.lift
          default: break
          }
        }
        if b.knockout && (!hero || event.finish == nil) {
          m.win((b.impact - 34) * 1.48, staged: false, held: held)
        }
      } else {
        m.react(b, weight, stage)
      }
    } else if event.inBattle && entry >= 0 {
      if held { m.win(81, staged: false, held: true) }
      m.appear(entry)
    }
    if cheer > 0 {
      let jump = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      undo = undo * Q(angle: 0.12 * (jump - dip), axis: x)
      m.win(cheer, staged: true, held: false)
    }
    return pose(joints, m, near, undo)
  }
}
