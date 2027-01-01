import simd

// Golem, national and cartridge 76. A boulder with four short legs of its own:
// the shell carries nearly all the mass, so it leads every action and the limbs
// catch up with it. The head, arms and legs withdraw into real sockets, and the
// closed shell rests and rolls on its own hewn outline. +Z faces the opponent.
// "Lead" is the camera-side limb. Reflect the acting, never the bind.
enum GolemRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rest = Q(angle: 0, axis: y)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: y) * Q(angle: v.x, axis: x) * Q(angle: v.z, axis: z)
  }

  private static func beat(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Azimuth forward from the side and elevation for each link, then the wrist
  // curl and the three claws. The upper arm barely clears the shell, so the
  // forearm does the travelling.
  private struct Claw {
    var upper, lower: SIMD2<Float>
    var wrist, grip: Float

    init(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ e: Float, _ f: Float) {
      upper = SIMD2(a, b)
      lower = SIMD2(c, d)
      wrist = e
      grip = f
    }

    mutating func aim(_ w: Float, _ target: Claw) {
      let w = min(1, max(0, w))
      upper += w * (target.upper - upper)
      lower += w * (target.lower - lower)
      wrist += w * (target.wrist - wrist)
      grip += w * (target.grip - grip)
    }

    static let ready = Claw(0.34, -0.30, 1.08, 0.30, 0.20, 0.46)
    static let guardUp = Claw(0.58, -0.10, 1.62, 0.62, 0.34, 0.78)
    static let trail = Claw(-0.34, -0.36, -0.50, -0.52, 0.10, 0.34)
    static let spread = Claw(0.04, 0.18, 0.18, 0.34, -0.16, 0.0)
    static let hoist = Claw(0.12, 0.62, 0.62, 1.22, 0.12, 0.30)
    static let slam = Claw(0.60, -0.40, 1.30, -0.58, 0.22, 0.90)
    static let limp = Claw(0.10, -0.24, 0.42, -0.52, 0.30, 0.42)
  }

  private struct Motion {
    var travel = V.zero
    var shift = V.zero
    var turn = V(0.02, 0, 0)
    var spin: Float = 0  // whole turns about the axle, inside the heading
    var whirl: Float = 0  // turns about the vertical
    var ball: Float = 0  // 0 stands on the feet, 1 rests on the shell
    var head: Float = 0, arms: Float = 0, legs: Float = 0  // withdrawn, 0...1
    var air: Float = 0
    var loft: Float = 0  // height the stage adds on its own
    var step = V.zero
    var rear = V.zero
    var face = V.zero
    var neck: Float = 0
    var jaw: Float = 0.12
    var upper: Float = 0, under: Float = 0
    var flare: Float = 0
    var size: Float = 1
    var limp: Float = 0
    var lead = Claw.ready
    var far = Claw.ready

    init(_ tick: Int, _ quiet: Float, _ phase: Int) {
      let t = Float(tick + phase) / 60
      let breath = sin(t * 1.83)
      let late = sin(t * 1.83 - 0.92)
      let sway = sin(t * 0.71)
      let f = Float((tick + phase) % 641)
      // Stretch out for a look, settle. Shrug grit off the plates with the
      // limbs half drawn in. Test the ground with one heavy heel.
      let look = beat(f, 66, 94, 138, 170) * quiet
      let back = beat(f, 122, 138, 144, 166) * quiet
      let hunch = beat(f, 214, 236, 262, 280) * quiet
      let shake = beat(f, 234, 240, 254, 270) * quiet
      let pop = beat(f, 268, 280, 284, 300) * quiet
      let lift = beat(f, 366, 390, 400, 406) * quiet
      let thud = beat(f, 403, 407, 409, 428) * quiet
      let knock = beat(f, 486, 508, 548, 574) * quiet
      let clack = (beat(f, 508, 514, 515, 522) + beat(f, 526, 532, 533, 542)) * quiet
      let blink = beat(f, 46, 49, 51, 56) + beat(f, 176, 179, 181, 187) + beat(f, 296, 299, 301, 306)
        + beat(f, 309, 311, 312, 317) + beat(f, 452, 455, 457, 463) + beat(f, 598, 601, 603, 609)
      let rattle = sin(f * 1.31) * shake
      shift = V(0.040 * sway - 0.030 * lift, -0.030 + 0.012 * breath - 0.055 * hunch - 0.034 * thud, 0.010 * late)
      shift.y += 0.018 * pop
      turn += V(0.018 * breath + 0.05 * hunch - 0.045 * pop, 0.030 * sway, -0.028 * sway)
      turn += V(0.030 * thud, 0.055 * rattle + 0.07 * look, 0.050 * rattle + 0.055 * lift - 0.030 * thud)
      face = V(0.03 + 0.030 * late - 0.10 * look, 0.10 + 0.05 * sin(t * 0.71 - 0.8), 0.02 * sway)
      face += V(0.12 * hunch - 0.12 * pop, 0.36 * look - 0.72 * back, -0.12 * look + 0.18 * back)
      face += V(0.12 * lift + 0.06 * thud, -0.10 * lift, 0)
      neck = 0.12 + 0.10 * late + 0.80 * look - 0.90 * hunch + 0.70 * pop
      jaw += 0.05 * late + 0.10 * look + 0.36 * pop - 0.08 * hunch + 0.10 * thud
      head = 0.24 * hunch
      arms = 0.30 * hunch
      upper = max(quiet * blink, 0.20 * lift, 0.62 * hunch)
      under = 0.44 * hunch + 0.20 * lift
      flare = 0.30 * hunch + 0.45 * abs(rattle) + 0.55 * thud + 0.06 * late
      step.y += 0.13 * lift
      step.z += 0.05 * lift
      lead.lower.y += 0.07 * late + 0.10 * pop
      lead.grip += 0.10 * breath
      far.lower.y += 0.07 * sin(t * 1.83 - 1.5)
      far.grip -= 0.10 * late
      // Knuckles together, twice.
      lead.aim(knock, Claw(0.62, -0.18, 1.94 + 0.34 * clack, 0.10, 0.06, 0.95))
      far.aim(knock, Claw(0.62, -0.18, 1.94 + 0.34 * clack, 0.10, 0.06, 0.95))
      face += V(0.10 * clack, 0, 0.05 * clack)
      flare += 0.5 * clack
      turn.x -= 0.03 * clack
    }

    mutating func tuck(_ w: Float) {
      head = max(head, w)
      arms = max(arms, w)
      legs = max(legs, w)
      air = max(air, smooth(w, 0.2, 0.7))
    }

    // Two flat-footed steps. One sole stays on its mark until the other bears.
    mutating func advance(_ a: Float, _ b: Float, _ distance: Float) {
      travel.z += distance * (a + b) * 0.5
      let stride = distance * (a - b) * 0.5
      step.z += stride
      rear.z -= stride
      step.y += 0.42 * a * (1 - a)
      rear.y += 0.42 * b * (1 - b)
      let first = 4 * a * (1 - a), second = 4 * b * (1 - b)
      shift.x += 0.05 * (second - first)
      turn.z += 0.085 * (first - second)
      turn.y += 0.09 * (first - second)
    }

    // When the effect lands after the damage cue, land with it.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .headbutt, .rockSlide, .armThrust, .spark, .furyCutter: return 6
      case .facade, .focusPunch, .lowKick, .dig, .poisonSting, .pursuit: return 7
      case .rockSmash, .bide: return 8
      case .fireBlast, .strength: return 5
      case .bite, .peck, .earthquake, .thunderShock: return 4
      case .magnitude: return 11
      case .rollout: return 7
      case .doubleEdge:
        let loaded = smooth(b.performanceAge, 70, 128) * (1 - smooth(b.performanceAge, 214, 248))
        return 5 + (4 * (1 - loaded)).rounded()
      case .leafBlade, .karateChop:
        let leaf = b.move == .leafBlade
        let hold = 1 - smooth(b.age, leaf ? 221 : 220, 263)
        let ready = smooth(b.performanceAge, leaf ? 103 : 96, leaf ? 170 : 165)
        return (leaf ? 3 : 4) + (3 * (1 - ready * hold * hold)).rounded()
      case .wingAttack, .aerialAce:
        let ace = b.move == .aerialAce
        let ready = smooth(b.performanceAge, 20, ace ? 68 : 88) * (1 - smooth(b.age, 216, 263))
        return 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
      case .mudSlap: return 3
      case .waterGun: return 2
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 19
      case .vitalThrow: return 22
      case .dragonBreath, .fly:
        let ready = smooth(b.age, 27, 69) * (1 - smooth(b.age, 215, 262))
        return (b.move == .fly ? 8 : 4) + (5 * (1 - ready)).rounded()
      case .scratch, .cut:
        let cut = b.move == .cut
        let ready = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready * (1 - smooth(b.age, 217, 262)))
      default: return 0
      }
    }

    // A strike's own clock. Zero is contact, whatever the cartridge did.
    private struct Blow {
      let t, snap, drive, fly, recoil, land, settle: Float

      init(_ b: BattleBeat, _ weight: Float) {
        let delay = Motion.delay(b)
        let h = b.impact
        t = b.missed ? b.age - 92 : (h - delay) * max(1, 28 / (37 - delay))
        let speed: Float = b.move == .pound ? 4 : b.move == .tackle && b.side < 0 ? 5 : 3
        snap = b.missed ? smooth(b.age, 69, 92) : smooth(b.contact ?? 0, 0, max(speed, delay))
        drive = snap * (b.missed ? weight : 1 - smooth(t, 4, 20))
        fly = 4 * snap * (1 - snap)
        recoil = b.missed ? arc(b.age, 97, 144) : arc(t, 4, 20) * snap
        land = b.missed ? beat(b.age, 134, 140, 141, 145) : beat(t, 17, 20, 22, 28)
        settle = b.missed ? weight : 1 - smooth(h, 28, 37)
      }
    }

    // Everything thrown bodily: drop the brow behind the collar, tramp in
    // twice, then launch the whole boulder and let the plates do the work.
    mutating func charge(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let k = Blow(b, weight)
      let wait = weight * (1 - k.snap)
      let heavy = b.move == .doubleEdge || b.move == .strength || b.move == .facade
      let brow = b.move == .headbutt
      let lateness: Float = b.move == .tackle ? 60 : 0
      let dip = beat(a, 3, 24, 28, 44) * wait
      let paw = brow || heavy ? 0 : arc(a, 26, 44) * wait
      let start = 28 + lateness
      advance(smooth(a, start, start + 21) * wait, smooth(a, start + 21, start + 43) * wait, 0.46)
      let set = smooth(a, 52, 78) * wait
      let crouch = max(dip, set)
      let quiver = sin(a * 0.9) * set
      let squash = b.missed ? 0 : beat(k.t, 0, 2, 3, 9)
      step.y += 0.09 * paw
      step.z -= 0.10 * paw
      shift += V(0.004 * quiver, -0.105 * crouch, -0.09 * set + 0.02 * paw)
      turn += V(-0.10 * dip + 0.30 * set, 0.10 * set - 0.18 * k.drive, 0.05 * paw + 0.006 * quiver)
      travel.z += (brow ? 0.80 : 1.00) * k.drive
      travel.y += 0.24 * k.fly + (heavy ? 0.34 : 0.25) * k.recoil
      turn.x += (brow ? 0.34 : 0.72) * k.drive - 0.16 * k.recoil + 0.16 * k.land
      turn.z += 0.16 * k.recoil
      if heavy && !b.missed {
        // A full backward tumble off the target, caught on both feet.
        spin -= 2 * .pi * smooth(k.t, 4, 21) * k.snap
        tuck(0.92 * beat(k.t, 3, 7, 14, 20) * k.snap)
      }
      shift.z -= 0.07 * squash
      shift.y -= 0.12 * k.land
      air = max(air, k.fly, 0.94 * k.recoil)
      face += V(0.20 * set + (brow ? 0.40 : 0) * k.drive, 0, 0.14 * k.recoil)
      neck -= 0.55 * set + (brow ? -0.60 : 0.9) * k.drive - 0.5 * k.land
      if !brow {
        let hide = max(0.22 * set, 0.96 * smooth(k.snap, 0.2, 0.8) * (b.missed ? weight : 1 - smooth(k.t, 10, 19)))
        head = max(head, hide)
      }
      jaw += 0.10 * dip - 0.10 * set + 0.42 * k.land
      upper = max(upper, 0.44 * set, 0.8 * squash, 0.5 * k.land)
      under = max(under, 0.62 * set, 0.7 * squash)
      flare += 0.30 * set + 0.9 * squash + 0.7 * k.land
      lead.aim(crouch, .guardUp)
      far.aim(crouch, .guardUp)
      lead.aim(k.drive, .trail)
      far.aim(k.drive, .trail)
      lead.aim(k.recoil, .spread)
      far.aim(k.recoil, .spread)
      if b.move == .facade || b.move == .strength {
        // Get both claws under it before the shell arrives.
        lead.aim(k.drive * (1 - smooth(k.t, 2, 8)), Claw(0.92, -0.30, 1.44, -0.06, -0.30, 0.10))
        far.aim(k.drive * (1 - smooth(k.t, 2, 8)), Claw(0.92, -0.30, 1.44, -0.06, -0.30, 0.10))
      }
    }

    // Claws: rock-breaking overhand, open rake, or a planted heel.
    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let k = Blow(b, weight)
      let wait = weight * (1 - k.snap)
      let rake = b.move == .scratch || b.move == .cut || b.move == .furyCutter || b.move == .falseSwipe
        || b.move == .leafBlade || b.move == .poisonSting
      let kick = b.move == .doubleKick || b.move == .lowKick
      let bite = b.move == .bite || b.move == .peck || b.move == .astonish
      let load = smooth(a, 26, 58) * wait
      let dip = beat(a, 3, 20, 24, 42) * wait
      let tense = smooth(a, 50, 76) * wait
      advance(smooth(a, 26, 47) * wait, smooth(a, 47, 69) * wait, 0.44)
      let hold = sin(a * 0.47) * tense
      let squash = b.missed ? 0 : beat(k.t, 0, 2, 3, 9)
      let follow = beat(k.t, 1, 6, 8, 16) * k.settle
      travel.z += (bite ? 0.72 : kick ? 0.66 : 0.86) * k.drive
      travel.y += 0.15 * k.fly + 0.19 * k.recoil
      air = max(air, 0.8 * k.fly, 0.9 * k.recoil)
      shift += V(0, -0.08 * dip - 0.05 * tense - 0.08 * k.drive - 0.11 * k.land, -0.09 * load - 0.03 * squash)
      face += V(0.10 * dip + 0.10 * tense, 0, 0.004 * hold)
      neck += 0.30 * k.drive - 0.25 * tense
      jaw += 0.10 * load + 0.50 * k.drive + 0.16 * k.land
      upper = max(upper, 0.36 * tense, 0.60 * squash, 0.5 * k.land)
      under = max(under, 0.44 * tense, 0.40 * k.drive)
      flare += 0.6 * squash + 0.6 * k.land + 0.18 * tense
      if bite {
        // The neck is the weapon. It shoots out of the collar and the shell
        // piles in behind the clamped jaw, then tears back.
        let open = smooth(a, 44, 72) * wait + beat(b.contact ?? 0, 0, 1, 2, 4) * k.snap
        turn += V(-0.16 * load + 0.30 * k.drive, 0, 0)
        neck += -0.55 * load + 1.35 * k.drive
        jaw = max(jaw * (1 - k.drive), 0.95 * open) * (1 - 0.9 * squash)
        face += V(-0.20 * open - 0.16 * k.recoil, 0, 0.30 * follow)
        lead.aim(load + k.drive, .trail)
        far.aim(load + k.drive, .trail)
        return
      }
      if kick {
        let second = b.move == .doubleKick && !b.knockout ? beat(b.impact, 6, 10, 11, 17) : 0
        let lift = max(0.4 * tense, k.drive * (1 - smooth(k.t, 3, 11)))
        step += V(0.02, 0.34 * lift, 0.56 * k.drive * (1 - smooth(k.t, 3, 12)))
        rear += V(0.02, 0.32 * second, 0.58 * second)
        turn += V(0.10 * load - 0.42 * k.drive, 0.22 * load - 0.26 * k.drive + 0.3 * second, 0.12 * lift)
        lead.aim(load + k.drive, .spread)
        far.aim(load + k.drive, .guardUp)
        return
      }
      turn += V(-0.13 * load + 0.34 * k.drive - 0.10 * k.recoil + 0.12 * k.land,
        0.46 * load - 0.56 * k.drive - 0.12 * follow, 0.12 * load - 0.16 * k.drive)
      face.y += -0.34 * load + 0.40 * k.drive
      if rake {
        lead.aim(load, Claw(-0.40, 0.16, -0.10, 0.52, -0.30, 0.0))
        lead.aim(k.drive, Claw(0.95, -0.06, 1.42, -0.04, 0.10, 0.10))
        lead.aim(follow, Claw(1.05, -0.28, 2.10, -0.38, 0.34, 0.40))
        far.aim(load, .guardUp)
        far.aim(k.drive, .trail)
      } else {
        lead.aim(load, .hoist)
        lead.lower.y += 0.03 * hold
        lead.grip = max(lead.grip, load)
        lead.aim(k.drive, Claw(0.86, -0.16, 1.40, -0.16, 0.16, 1))
        lead.aim(follow, Claw(0.90, -0.42, 1.62, -0.78, 0.30, 0.9))
        far.aim(load, .guardUp)
        far.aim(k.drive, .trail)
        if b.move == .armThrust {
          let other = beat(b.impact, 7, 11, 13, 20)
          far.aim(other, Claw(0.92, -0.10, 1.42, 0.02, -0.20, 0.0))
          turn.y += 0.55 * other
        }
      }
      lead.aim(k.recoil * 0.7, .ready)
    }

    // The closed shell runs its own circumference. The stage supplies the
    // lane and the tumble; the grind on the spot is ours, always whole turns.
    mutating func roll(_ b: BattleBeat, _ stage: Pose, _ across: Float, _ forward: Float, _ near: Float) {
      let a = b.performanceAge
      let miss = b.missed
      let h = miss ? (a < 65 ? -1 : min(37, (a - 65) * 1.23)) : b.impact
      let wrap = smooth(a, 22, 42) * (miss ? 1 : 1 - smooth(a, 241, 262))
      let close = (wrap + (1 - wrap) * smooth(h, 0, 2.5)) * (1 - smooth(h, 17, 26))
      let dip = beat(a, 2, 20, 24, 40) * (1 - smooth(h, 0, 3))
      let grow = beat(h, 24, 29, 31, 37)
      tuck(close)
      ball = smooth(close, 0.35, 1)
      let full = 2 * Float.pi
      let grind = miss ? 0 : 5 * full * smooth(a, 60, 206) * (1 - smooth(a, 228, 262))
      let finish = (grind / full).rounded(.up) * full
      spin = stage.tilt + grind + (finish - grind) * smooth(h, 0, 16)
      let shrink = min(1, max(0, (1 - stage.scale) / 0.42))
      // Fill the lane's own wheel with the real shell, whatever the stage scale.
      size = (1 - 0.32 * close) / max(stage.scale, 0.1)
      // Undo the sole-pivot orbit the stage adds, leaving the lane itself.
      let u = min(1, max(0, (h - 9) / 18))
      let orbit = 0.61 * stage.scale * (0.58 + 0.26 * 4 * u * (1 - u)) * sin(stage.tilt) * shrink
      travel = V(across + near * orbit * sin(stage.yaw), 0, forward + orbit * cos(stage.yaw) + 0.14 * close)
      travel.y = (0.17 * arc(a, 24, 49) + 0.078 * arc(a, 49, 65)) * (1 - smooth(h, 0, 5)) + 0.44 * arc(h, 9, 27)
      let run = smooth(a, 62, 96) * close * (1 - smooth(h, 0, 5))
      turn += V(-0.10 * dip, 0, 0)
      turn.z = 0.20 * arc(a, 35, 108) * close + 0.10 * run * sin((a - 92) * 0.077)
      shift.y -= 0.12 * dip + 0.13 * grow
      flare += 0.35 * run + 0.9 * beat(h, 7, 9, 10, 15) + 0.6 * grow
      face.x += 0.20 * dip
      jaw += 0.5 * grow
      upper = max(upper, 0.6 * dip, 0.7 * grow)
      under = max(under, 0.6 * dip)
      lead.aim(max(dip, close), .guardUp)
      far.aim(max(dip, close), .guardUp)
      lead.aim(grow, .spread)
      far.aim(grow, .spread)
    }

    // Tuck down, one slow turn on the spot, plates locked shut with a clank.
    mutating func curl(_ b: BattleBeat, _ weight: Float) {
      let a = b.age
      let dip = beat(a, 2, 24, 30, 46) * weight
      if b.move == .defenseCurl {
        let shut = smooth(a, 26, 46) * (1 - smooth(a, 190, 212)) * weight
        let clank = beat(a, 103, 107, 109, 124) * weight
        let pop = beat(a, 196, 208, 211, 230)
        tuck(shut)
        ball = smooth(a, 34, 50) * (1 - smooth(a, 192, 212)) * weight
        // Rock once each way, then over the brow through a full turn. The
        // shell stays honest: it creeps as far as its circumference allows.
        let sway = sin((a - 50) * 0.16) * (1 - smooth(a, 50, 98)) * ball
        spin = 2 * .pi * smooth(a, 120, 176) + 0.20 * sway
        travel.z = 0.14 * sway + 0.30 * sin(2 * .pi * smooth(a, 120, 176)) * ball
        travel.y = 0.10 * arc(a, 30, 46) * weight
        turn.z += 0.14 * sin((a - 50) * 0.11) * (1 - smooth(a, 60, 104)) * ball
        flare = 0.8 * dip - 0.5 * shut + 1.3 * clank + 0.6 * pop
        shift.y -= 0.12 * dip - 0.07 * pop
        neck += 0.8 * pop
        jaw += 0.4 * pop
        upper = max(upper, 0.7 * dip)
        under = max(under, 0.6 * dip)
        lead.aim(max(dip, shut), .guardUp)
        far.aim(max(dip, shut), .guardUp)
        lead.aim(pop, .spread)
        far.aim(pop, .spread)
        return
      }
      // Brace: feet wide, limbs half in, a shiver of tightening stone.
      let set = beat(a, 24, 58, 148, 196) * weight
      let ring = beat(a, 68, 74, 78, 100) + beat(a, 108, 114, 118, 140)
      let grit = sin(a * 1.17) * ring * weight
      let wide = 0.09 * set
      step.x -= wide
      rear.x += wide
      shift += V(0.008 * grit, -0.11 * dip - 0.12 * set, 0)
      turn += V(0.10 * dip + 0.06 * set, 0, 0.012 * grit)
      head = 0.32 * set
      arms = 0.30 * set
      face.x += 0.12 * set
      neck -= 0.5 * set
      flare += 0.35 * dip - 0.4 * set + 0.9 * ring * weight
      upper = max(upper, 0.50 * set, 0.9 * ring * weight)
      under = max(under, 0.64 * set)
      jaw -= 0.10 * set
      let bulk = b.move == .bulkUp || b.move == .swordsDance || b.move == .howl
      if bulk {
        let pump = beat(a, 76, 92, 96, 112) + beat(a, 116, 130, 146, 178)
        head *= 1 - pump
        arms *= 1 - pump
        neck += 1.0 * pump * weight
        turn.x -= 0.22 * pump * weight
        jaw += 0.7 * pump * weight
        lead.aim(set, .guardUp)
        far.aim(set, .guardUp)
        lead.aim(pump * weight, .hoist)
        far.aim(pump * weight, .hoist)
      } else {
        lead.aim(set, Claw(0.80, -0.16, 2.02, 0.36, 0.30, 1))
        far.aim(set, Claw(0.80, -0.16, 2.02, 0.36, 0.30, 1))
      }
    }

    // Both forearms close like a gate in front of the collar.
    mutating func shield(_ b: BattleBeat, _ weight: Float) {
      let a = b.age
      let dip = beat(a, 2, 20, 26, 42) * weight
      let set = beat(a, 24, 50, 158, 198) * weight
      let shove = beat(a, 70, 84, 92, 118) * weight
      step.x -= 0.09 * set
      rear.x += 0.09 * set
      step.z += 0.10 * set
      shift += V(0, -0.10 * dip - 0.13 * set, 0.05 * shove - 0.03 * dip)
      turn += V(-0.07 * dip + 0.10 * set - 0.06 * shove, 0, 0)
      head = 0.33 * set
      face.x += 0.12 * set
      flare += 0.8 * shove - 0.25 * set
      upper = max(upper, 0.40 * set)
      under = max(under, 0.52 * set)
      lead.aim(dip, .spread)
      far.aim(dip, .spread)
      let gate = Claw(0.88 + 0.06 * shove, -0.10, 1.92 - 0.24 * shove, 0.44, -0.10, 0.10)
      lead.aim(set, gate)
      far.aim(set, gate)
    }

    mutating func quake(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      if b.move == .earthquake {
        // Leap, fold up in the air, come down as one stone. Then hang the
        // claws overhead until the damage cue lets them fall.
        let go = smooth(h, 0, 4)
        let wait = weight * (1 - go)
        let load = beat(a, 2, 19, 23, 31) * wait
        let jump = arc(a, 24, 54) * wait
        let crush = beat(a, 51, 55, 59, 76) * wait
        let hold = smooth(a, 66, 96) * wait
        let blow = go * (1 - smooth(h, 8, 24))
        let ring = beat(h, 3, 5, 6, 20)
        let home = arc(h, 15, 28)
        let land = beat(h, 25, 28, 30, 37)
        let shudder = sin(a * 0.71) * hold
        travel.z += 0.24 * smooth(a, 24, 54) * wait + (0.24 * smooth(a, 24, 54) * weight) * go * (1 - smooth(h, 15, 28))
        travel.y += 0.66 * jump + 0.20 * home
        air = max(air, smooth(jump, 0, 0.35), smooth(home, 0, 0.6))
        head = 0.55 * jump
        legs = 0.42 * jump
        arms = 0.35 * jump
        shift += V(0.005 * shudder, -0.13 * load - 0.24 * crush - 0.03 * hold - 0.20 * blow - 0.09 * land, 0)
        turn += V(0.12 * load - 0.10 * jump + 0.18 * crush - 0.15 * hold + 0.36 * blow + 0.1 * land, 0, 0.008 * shudder)
        step.x -= 0.10 * (crush + blow)
        rear.x += 0.10 * (crush + blow)
        face += V(-0.12 * load + 0.24 * crush - 0.14 * hold + 0.20 * blow, 0, 0.012 * shudder)
        neck += 0.3 * hold + 0.4 * blow
        jaw += 0.24 * jump + 0.26 * hold + 0.60 * blow
        upper = max(upper, 0.8 * crush, 0.50 * blow, 0.30 * hold)
        under = max(under, 0.5 * crush, 0.40 * hold)
        flare += 1.0 * crush + 1.3 * ring + 0.3 * hold
        lead.aim(load, .trail)
        far.aim(load, .trail)
        lead.aim(max(jump, hold), .hoist)
        far.aim(max(jump, hold), .hoist)
        lead.aim(crush + blow, .slam)
        far.aim(crush + blow, .slam)
        return
      }
      // Left, right, both. Each stamp loads the next, and the last one waits.
      let go = smooth(h, 0, 3)
      let wait = weight * (1 - go)
      let one = beat(a, 6, 20, 23, 28) * wait, two = beat(a, 32, 46, 50, 55) * wait
      let hop = arc(a, 60, 84) * wait
      let thud = (0.6 * beat(a, 26, 29, 31, 42) + 0.8 * beat(a, 53, 56, 58, 69) + beat(a, 82, 85, 88, 102)) * wait
      let hold = smooth(a, 96, 124) * wait
      let blow = beat(h, 0, 3, 4, 9), echo = beat(h, 7, 11, 13, 24)
      let spring = arc(h, 4, 11), land = beat(h, 27, 30, 31, 37)
      let rock = sin((a - 84) * 0.18) * hold
      step.y += 0.24 * one + 0.10 * max(0, rock)
      rear.y += 0.28 * two + 0.10 * max(0, -rock)
      shift += V(0.075 * (two - one) - 0.05 * rock, 0, 0)
      turn += V(0, 0.12 * (one - two), 0.17 * (one - two) + 0.09 * rock)
      travel.y += 0.30 * hop + 0.22 * spring
      air = max(air, smooth(hop, 0, 0.4), smooth(spring, 0, 0.4))
      shift.y -= 0.12 * thud + 0.16 * (blow + echo) + 0.08 * land + 0.03 * hold
      turn.x += 0.10 * thud - 0.08 * hop + 0.20 * (blow + echo)
      face.x += 0.12 * thud - 0.10 * hop + 0.16 * (blow + echo)
      jaw += 0.24 * thud + 0.5 * (blow + echo) + 0.12 * hold
      flare += 0.9 * thud + 1.2 * (blow + echo)
      upper = max(upper, 0.5 * thud, 0.55 * (blow + echo), 0.24 * hold)
      under = max(under, 0.4 * thud, 0.34 * hold)
      lead.aim(one + hop + 0.6 * hold, .hoist)
      far.aim(two + hop + 0.6 * hold, .hoist)
      lead.aim(thud + blow + echo, .slam)
      far.aim(thud + blow + echo, .slam)
    }

    // Gather everything in, tremble, swell. Whatever happens at the cue
    // happens outwards.
    mutating func burst(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let boom = smooth(h, 0, 3)
      let wait = weight * (1 - boom)
      let shut = smooth(a, 14, 44) * wait
      let boil = smooth(a, 40, 170) * wait
      let shiver = sin(a * (1.1 + 0.4 * smooth(a, 60, 200))) * boil
      let open = beat(h, 0, 3, 14, 34)
      let sag = beat(h, 12, 26, 30, 37)
      tuck(0.95 * shut)
      ball = smooth(shut, 0.4, 1)
      travel = V(0.016 * shiver, 0.02 * abs(shiver) + 0.34 * arc(h, 0, 17), 0)
      turn += V(0.05 * sin(a * 0.37) * boil - 0.18 * open + 0.20 * sag, 0, 0.05 * shiver)
      air = max(air, smooth(arc(h, 0, 17), 0, 0.4))
      size = 1 + 0.07 * boil + 0.05 * open
      flare = 0.4 * shut + 1.3 * boil + 2.2 * open
      shift.y -= 0.14 * sag
      neck += 1.0 * open
      jaw = max(jaw, 0.95 * open, 0.5 * sag)
      upper = max(0.8 * sag, 0.2 * open)
      face.x += -0.22 * open + 0.35 * sag
      lead.aim(shut, .guardUp)
      far.aim(shut, .guardUp)
      lead.aim(open, .spread)
      far.aim(open, .spread)
      lead.aim(sag, .limp)
      far.aim(sag, .limp)
    }

    // Tear a slab out of the ground and send it overhead.
    mutating func hurl(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let slide = b.move == .rockSlide
      let tomb = b.move == .rockTomb
      let thrown = b.move == .rockThrow
      let up: Float = slide ? 24 : tomb ? 54 : 28, over: Float = slide ? 74 : tomb ? 107 : 75
      let from: Float = slide ? 300 : tomb ? 106 : thrown ? 70 : 78
      let to: Float = slide ? 320 : tomb ? 149 : thrown ? 109 : 118
      let cue = smooth(h, 0, 5)
      let wait = weight * (1 - smooth(h, 14, 34))
      let scoop = beat(a, 2, up - 6, up, over - 8) * wait
      let heave = max(smooth(a, from, to), cue)
      let lift = smooth(a, up, over) * wait * (1 - heave)
      let cast = heave * wait * (1 - smooth(a, to + 70, to + 130) * (1 - cue)) * (1 - smooth(h, 10, 28))
      let strain = sin(a * 0.83) * lift
      let jolt = beat(h, 0, 4, 5, 16)
      step.z += 0.22 * cast
      step.y += 0.20 * cast * (1 - cast)
      travel.z += 0.10 * cast
      shift += V(0.005 * strain, -0.19 * scoop - 0.03 * lift - 0.09 * cast - 0.05 * jolt, 0.05 * scoop - 0.08 * lift + 0.08 * cast)
      turn += V(0.40 * scoop - 0.24 * lift + 0.32 * cast, 0.10 * lift - 0.12 * cast, 0.010 * strain)
      face += V(-0.12 * scoop - 0.22 * lift + 0.10 * cast, 0, 0.012 * strain)
      neck += 0.35 * cast + 0.2 * lift
      jaw += 0.18 * lift + 0.55 * cast * (1 - smooth(a, to + 24, to + 60))
      upper = max(upper, 0.40 * scoop, 0.32 * lift, 0.30 * cast)
      under = max(under, 0.40 * lift)
      flare += 0.35 * lift + 0.8 * jolt
      lead.aim(scoop, Claw(0.80, -0.55, 1.42, -0.95, 0.40, 0.20))
      far.aim(scoop, Claw(0.80, -0.55, 1.42, -0.95, 0.40, 0.20))
      lead.aim(lift, Claw(0.30, 0.66, 1.05, 1.24, -0.10, 0.34))
      far.aim(lift, Claw(0.30, 0.66, 1.05, 1.24, -0.10, 0.34))
      let release = Claw(0.95, -0.02, 1.44, -0.10, -0.15, 0.0)
      lead.aim(cast, release)
      far.aim(cast, release)
      if b.move.rawValue == "rock blast" {
        // One stone per beat, from alternate claws.
        let tap = sin(a * 0.30) * cast
        lead.lower.y += 0.55 * max(0, tap)
        far.lower.y += 0.55 * max(0, -tap)
        turn.y += 0.16 * tap
      }
    }

    // Spinning on the crown of the shell: sandstorm and rapid spin.
    mutating func gyrate(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let dip = beat(a, 2, 20, 24, 38) * weight
      let contact = b.move != .sandstorm
      let end: Float = contact ? 240 : 178
      let shut = max(smooth(a, 26, 44) * (1 - smooth(a, end, end + 20)) * weight, contact ? smooth(h, 0, 3) : 0)
        * (1 - smooth(h, 20, 30))
      tuck(shut)
      ball = smooth(shut, 0.3, 1)
      let turns: Float = contact ? 7 : 4
      let done = contact ? smooth(h, 0, 26) : 0
      let wound = smooth(a, 30, contact ? 236 : end + 12) * turns
      whirl = 2 * .pi * (wound + ((wound).rounded(.up) - wound) * done)
      let wobble = shut * (1 - smooth(a, 60, 110)) + 0.4 * shut
      turn += V(-0.10 * dip + 0.10 * wobble * cos(a * 0.23), 0, 0.10 * wobble * sin(a * 0.23))
      if contact {
        let rush = smooth(h, 0, 4) * (1 - smooth(h, 6, 27)) + (b.missed ? arc(a, 64, 120) * weight : 0)
        travel = V(0, 0.30 * arc(h, 6, 24), 1.36 * rush)
      } else {
        travel = V(0.12 * sin(a * 0.071) * shut, 0, 0.10 * sin(a * 0.052) * shut)
      }
      shift.y -= 0.12 * dip
      flare += 0.8 * shut
      upper = max(upper, 0.6 * dip)
      lead.aim(max(dip, shut), .guardUp)
      far.aim(max(dip, shut), .guardUp)
    }

    // Two rakes, then the shell screws itself under.
    mutating func burrow(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.impact
      let wind = weight * (1 - smooth(h, 0, 4))
      let one = beat(a, 2, 12, 14, 22) * wind, two = beat(a, 14, 24, 25, 33) * wind
      let dive = beat(a, 25, 40, 46, 58) * wind
      let clear = beat(h, 3, 7, 14, 22)
      let land = beat(h, 27, 31, 32, 37)
      shift.y -= 0.11 * (one + two) + 0.13 * land
      turn += V(0.32 * (one + two) + 0.16 * land, 0.22 * (two - one), 0.12 * (two - one))
      tuck(max(0.9 * dive, 0.8 * beat(h, 0, 2, 5, 11)))
      turn.x += 0.8 * dive - 0.35 * clear
      whirl = 2 * .pi * (smooth(a, 25, 47) * wind + smooth(h, 2, 18))
      air = max(air, dive, arc(h, 6, 30))
      face.x += 0.20 * (one + two) - 0.2 * clear
      jaw += 0.5 * clear + 0.3 * land
      upper = max(upper, 0.44 * (one + two), 0.7 * land)
      under = max(under, 0.4 * (one + two))
      flare += 0.8 * clear + 0.7 * land
      let rake = Claw(0.92, -0.45, 1.46, -0.92, 0.36, 0.30)
      lead.aim(one, rake)
      far.aim(two, rake)
      lead.aim(two, .hoist)
      far.aim(one, .hoist)
      lead.aim(clear, .hoist)
      far.aim(clear, .hoist)
      lead.aim(land, .spread)
      far.aim(land, .spread)
    }

    // Voice, breath, weather, looks. The bellows are in the shell: the neck
    // draws in to load and runs right out on the push.
    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 8, 30))
      if b.move == .leer {
        let sight = b.force * weight
        let creep = beat(a, 20, 58, 140, 190) * weight
        shift += V(0, -0.09 * creep, 0.06 * sight)
        turn.x += 0.12 * creep
        neck += 0.9 * sight - 0.4 * creep
        face += V(0.10 * sight, 0.10 * sin(a * 0.05) * sight, -0.16 * sight)
        jaw -= 0.12 * sight
        upper = max(upper, 0.46 * sight)
        under = max(under, 0.60 * sight)
        lead.aim(creep, .trail)
        far.aim(creep, .guardUp)
        flare += 0.35 * sight
        return
      }
      if b.move == .mudSport {
        // Wallow from heel to heel and slap the wet ground.
        let set = beat(a, 16, 36, 196, 250) * weight
        let wave = sin((a - 30) * 0.105)
        let side = wave * set
        shift += V(0.11 * side, -0.055 * set, 0)
        turn += V(0.12 * set, -0.10 * side, -0.22 * side)
        step.y += 0.13 * max(0, side)
        rear.y += 0.13 * max(0, -side)
        face += V(-0.10 * set, 0.20 * side, 0.16 * side)
        jaw += 0.44 * set
        upper = max(upper, 0.5 * set * abs(wave))
        under = max(under, 0.6 * set * abs(wave))
        lead.aim(set * max(0, wave), .hoist)
        lead.aim(set * max(0, -wave), .slam)
        far.aim(set * max(0, -wave), .hoist)
        far.aim(set * max(0, wave), .slam)
        flare += 0.5 * set * abs(wave)
        return
      }
      let voice = b.move == .roar || b.move == .growl || b.move == .screech || b.move == .taunt
        || b.move == .supersonic || b.move == .yawn
      let first: Float = voice ? 76 : 62
      let dip = beat(a, 3, 24, 28, 46) * wind
      let inhale = beat(a, 24, first - 16, first - 10, first) * wind
      let push = max(beat(a, first - 8, first, voice ? 128 : 206, voice ? 172 : 250), smooth(h, 0, 5)) * wind
      let again = voice ? beat(a, first + 14, first + 21, first + 25, first + 46) * wind : 0
      let kick = beat(a, first - 8, first, first + 3, first + 16) * wind + again + beat(h, 0, 5, 7, 20)
      let hum = sin(a * 0.62) * push
      let land = beat(h, 24, 29, 30, 37)
      step.x -= 0.06 * push
      rear.x += 0.06 * push
      shift += V(0, -0.09 * dip - 0.05 * push - 0.05 * land, -0.10 * inhale + 0.05 * kick)
      turn += V(0.08 * dip - 0.20 * inhale + 0.05 * push + 0.08 * kick, 0, 0.004 * hum)
      head = 0.36 * inhale
      neck += -0.5 * inhale + 0.75 * push + 0.55 * kick
      face += V(-0.18 * inhale - (voice ? 0.24 : 0.02) * push + 0.06 * kick, 0.012 * hum, 0.012 * hum)
      jaw += 0.22 * inhale + 0.62 * push + 0.20 * kick
      upper = max(upper, 0.5 * dip, 0.24 * push + 0.2 * kick)
      under = max(under, 0.44 * push)
      flare += 0.45 * inhale + 0.35 * push + 0.7 * kick
      lead.aim(inhale, .guardUp)
      far.aim(inhale, .guardUp)
      lead.aim(push, voice ? .spread : .trail)
      far.aim(push, voice ? .spread : .trail)
      if b.move == .fireBlast || b.move == .solarBeam || b.move == .hyperBeam || b.move == .flamethrower {
        turn.x += 0.10 * push
        lead.aim(push, .slam)
        far.aim(push, .slam)
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      let a = b.age
      if b.missed {
        // Too heavy to leap clear. Duck the brow and roll off one shoulder.
        let go = beat(a, 48, 82, 98, 138)
        let hop = arc(a, 48, 82) + 0.8 * arc(a, 98, 138)
        travel += V(-0.50 * go, 0.11 * hop, -0.10 * go)
        air = max(air, 0.8 * hop)
        turn += V(-0.10 * go, 0.34 * go, 0.30 * hop)
        head = 0.32 * go
        arms = 0.3 * hop
        shift.y -= 0.10 * beat(a, 78, 84, 88, 98) + 0.08 * beat(a, 134, 138, 140, 145)
        face.y -= 0.30 * go
        upper = max(upper, 0.5 * hop)
        lead.aim(go, .guardUp)
        far.aim(go, .spread)
        return
      }
      let h = b.impact
      let late = Self.delay(b)
      let t = (h - late) * max(1, 29 / (37 - late))
      let block = smooth(a, 22, 80) * weight * (1 - smooth(t, 0, 4))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      let brace = (b.status ? 0.40 : 0.85) * block
      shift += V(0.004 * sin(a * 0.9) * strain, -0.075 * brace, -0.06 * strain)
      turn += V(0.07 * brace - 0.16 * strain, 0, 0)
      head = 0.24 * brace + 0.30 * strain
      face += V(0.10 * brace, -0.20 * strain, 0.10 * strain)
      upper = max(upper, 0.30 * brace, 0.66 * strain)
      under = max(under, 0.40 * brace, 0.60 * strain)
      flare += 0.5 * strain
      lead.aim(brace, .guardUp)
      far.aim(0.7 * brace, .guardUp)
      if b.status { return }

      // The stone takes it. A blow rings the plates and the head vanishes
      // down the collar before the shell has begun to move. Then the weight
      // rocks over the heels and stamps back down.
      let above = b.move == .rockSlide || b.move == .rockTomb || b.move == .fly || b.move == .rockSmash
        || b.move == .pound || b.move == .strength
      let live = b.knockout ? 1 : 1 - smooth(h, 29, 37)
      let hit = beat(t, 0, 2, 4, 12) * live
      let hide = beat(t, 0, 3, 8, 15) * live
      let second = b.move == .doubleKick && !b.knockout ? beat(h, 7, 10, 11, 17) : 0
      let slip = b.knockout ? 0 : smooth(t, 0, 9) * (1 - smooth(t, 17, 29))
      let tip = beat(t, 1, 8, 10, 18) * live
      let stamp = beat(t, 15, 18, 20, 28) * live
      travel.z -= (above ? 0.16 : 0.34) * slip
      travel.x -= 0.06 * slip
      flare += 1.4 * hit + 0.9 * stamp + 1.0 * second
      shift += V(-0.03 * hit, above ? -0.17 * hit : 0.03 * tip, -0.05 * hit)
      upper = max(upper, hide, second)
      under = max(under, hide)
      if !b.knockout {
        head = max(head, 0.92 * hide)
        turn += V(above ? 0.20 * hit : -0.36 * tip, 0.16 * hit + 0.10 * second, 0.13 * tip) + V(0.12 * stamp, 0, -0.04 * stamp)
        // Toes come up as it goes over the heels, trailing foot last.
        step.y += 0.10 * tip + 0.17 * arc(t, 17, 24)
        rear.y += 0.05 * tip + 0.17 * arc(t, 22, 29)
        shift.y -= 0.11 * stamp
        jaw += 0.55 * stamp + 0.3 * second
        neck += 0.6 * stamp
        face += V(0.10 * stamp, 0.16 * sin(t * 0.7) * stamp, 0)
        lead.aim(tip, .spread)
        far.aim(tip, .spread)
        lead.aim(stamp, .guardUp)
        far.aim(stamp, .ready)
        return
      }
      // Overbalanced. It rolls on to its back, rocks on the crown of the
      // shell with its feet in the air, and the limbs give out one by one.
      let fall = smooth(t, 1, 15)
      let slack = smooth(t, 9, 27)
      let u = max(0, t - 13)
      let rock = sin(u * 0.27) * (1 - smooth(u, 0, 46)) * smooth(t, 12, 16)
      let thud = beat(t, 12, 15, 17, 26)
      ball = smooth(t, 2, 14)
      air = max(air, smooth(t, 1, 9))
      travel.z -= 0.62 * fall - 0.24 * rock
      travel.y += 0.08 * arc(t, 1, 14)
      turn += V(-1.36 * fall + 0.34 * rock, 0.26 * fall, 0.16 * fall - 0.10 * rock)
      flare += 1.3 * thud
      head = 0.55 * beat(t, 0, 3, 8, 18)
      limp = slack
      neck += 0.75 * slack
      face += V(-0.30 * slack - 0.16 * rock, 0.34 * slack, 0.20 * slack)
      jaw += (0.62 - jaw) * slack
      upper = max(upper, smooth(t, 0, 3))
      under = max(under, 0.6)
      lead.aim(fall, .spread)
      far.aim(fall, .spread)
      lead.aim(slack, .limp)
      far.aim(slack, .limp)
    }

    // Stamp, stamp, then stand up out of the shell and bellow.
    mutating func salute(_ t: Float, _ strength: Float, jump: Bool) {
      let load = beat(t, 0, 10, 13, 20) * strength
      let rise = beat(t, 12, 26, 38, 58) * strength
      let call = beat(t, 22, 31, 42, 60) * strength
      let land = beat(t, 37, 41, 44, 56) * strength
      let again = beat(t, 50, 56, 60, 72) * strength
      if jump {
        let flight = arc(t, 13, 39) * strength
        air = max(air, smooth(flight, 0, 0.4))
        loft = 0.28 * sin(.pi * smooth(t, 13, 39)) * strength
        legs = 0.12 * flight
      } else {
        step.y += 0.18 * arc(t, 4, 15) * strength
        rear.y += 0.18 * arc(t, 17, 28) * strength
        shift.x += 0.06 * (arc(t, 17, 28) - arc(t, 4, 15)) * strength
        turn.z += 0.10 * (arc(t, 4, 15) - arc(t, 17, 28)) * strength
      }
      shift.y += 0.05 * rise - 0.13 * load - (jump ? 0.15 : 0.05) * land
      turn += V(0.12 * load - 0.24 * rise + 0.16 * land, 0, 0)
      neck += -0.4 * load + 1.0 * call
      face += V(-0.26 * call + 0.16 * again, 0, 0.10 * call)
      jaw += 0.85 * call + 0.2 * again
      upper = max(upper, 0.6 * load, 0.42 * call, 0.6 * land)
      under = max(under, 0.5 * call)
      flare += 0.7 * call + 0.9 * land
      lead.aim(load, .slam)
      far.aim(load, .slam)
      lead.aim(rise, .hoist)
      far.aim(rise, .hoist)
      let fist = Claw(0.62, -0.18, 1.96, 0.12, 0.06, 1)
      lead.aim(again, fist)
      far.aim(again, fist)
    }

    // Out of the ball as a boulder. It hits, settles, and grows limbs.
    mutating func arrive(_ t: Float) {
      let shut = 1 - smooth(t, 3, 15)
      let out = 1 - smooth(t, 9, 23)
      tuck(shut)
      head = max(head, out)
      ball = max(ball, 1 - smooth(t, 2, 16))
      spin -= 2 * .pi * (1 - smooth(t, -16, 1))
      let bounce = 0.10 * arc(t, 1, 9)
      travel.y += bounce
      let rise = beat(t, 10, 18, 21, 32)
      let shake = beat(t, 20, 25, 32, 42)
      let roar = beat(t, 24, 31, 38, 52)
      shift.y += 0.05 * rise - 0.10 * beat(t, 18, 23, 25, 34)
      flare += 1.4 * beat(t, -2, 1, 2, 12) + 0.6 * rise
      turn.z += 0.05 * sin(t * 1.1) * shake
      turn.x -= 0.12 * roar
      face.x -= 0.12 * roar
      neck += 0.8 * roar
      jaw += 0.7 * roar
      upper = max(upper, 1 - smooth(t, 18, 26))
      lead.aim(shut, .guardUp)
      far.aim(shut, .guardUp)
      lead.aim(max(rise, roar), .spread)
      far.aim(max(rise, roar), .spread)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 36, joints[0].name == "003_Waist", joints[3].parent == 2,
      joints[32].name == "LUpperLid", joints[35].name == "RLowerLid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var offset = V.zero
    var weight: Float = 1
    var busy = beat(cheer, 0, 9, 60, 80)
    if let b = shot {
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let limit: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 42, limit)
      let end: Float = b.knockout ? 89 : 37
      busy = max(busy, smooth(b.age, 0, 19) * weight * (1 - smooth(b.impact, end - 17, end)))
      b.apply(&stage, actor: side)
      // Keep the cartridge fade and recall lift. The stage moves lighter
      // actors, so Golem works over its own contact marks.
      let lift = b.knockout && b.side != side ? 1 - smooth(b.impact, 30, 37) : 1
      let across = dot(stage.position, SIMD2(-0.6, -0.8) * side)
      let forward = dot(stage.position, SIMD2(0.8, -0.6) * side)
      offset = V(across, stage.lift * lift, forward) / max(stage.scale, 0.1)
    }
    var motion = Motion(event.tick, 1 - busy, own ? 0 : 291)
    if let b = shot {
      if b.side == side {
        act(&motion, b, weight, stage, &offset, -side)
        if b.knockout && !b.missed {
          let start: Float = b.move == .absorb ? 67 : 30
          motion.salute(b.impact - start, 1 - smooth(cheer, 0, 7), jump: false)
        }
      } else {
        motion.defend(b, weight)
      }
    } else if event.inBattle {
      if own && event.sending && event.throwTime >= 52 { motion.arrive(event.throwTime - 79) }
      if !own, let t = event.foeThrow, t >= 32 { motion.arrive(Float(t - 57)) }
      if !own && finish?.won == false {
        motion.lead.aim(0.5, .hoist)
        motion.face.x -= 0.12
        motion.jaw += 0.2
      }
    }
    // MoveFinish turns the ally to face the trainer. Take the turn while
    // the boulder is off the ground, leaving the later dialogue yaw intact.
    if cheer > 0 {
      motion.salute(cheer, 1, jump: true)
      let flight = smooth(cheer, 13, 39)
      let spring = sin(.pi * flight)
      let load = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (load - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - flight) + 0.22 * spring
    }
    return solve(joints, motion, side, stage, offset)
  }

  private static func act(
    _ m: inout Motion, _ b: BattleBeat, _ weight: Float, _ stage: Pose, _ offset: inout V, _ near: Float
  ) {
    switch b.move.rawValue {
    case "explosion", "self destruct": return m.burst(b, weight)
    case "rock blast": return m.hurl(b, weight)
    default: break
    }
    switch b.move {
    case .rollout:
      // The stage lane is shared with the dust and the skid marks.
      let scale = max(stage.scale, 0.1)
      m.roll(b, stage, offset.x * near * scale, offset.z * scale, near)
      m.travel /= scale
    case .dig where !b.missed:
      m.burrow(b, weight)
      // Keep the stage's underground section, emergence and jump back.
      let dive = smooth(b.performanceAge, 24, 32)
      let burst = smooth(b.impact, 0, 4)
      let surface = 1 - smooth(b.impact, 12, 31)
      let landing = beat(b.impact, 28, 31, 32, 37)
      offset = offset * (1 - max(dive, burst)) + V(0, 0.03 * landing, 0.46 * burst * surface)
    case .earthquake, .magnitude: m.quake(b, weight)
    case .rockThrow, .rockSlide, .rockTomb: m.hurl(b, weight)
    case .sandstorm, .rapidSpin: m.gyrate(b, weight)
    case .defenseCurl, .harden, .bulkUp, .swordsDance, .howl, .focusEnergy, .rest, .recover, .amnesia,
      .substitute, .curse, .calmMind, .meditate, .cosmicPower, .bide:
      if b.move == .bide && b.contact != nil { m.charge(b, weight) } else { m.curl(b, weight) }
    case .protect, .block, .counter, .lightScreen, .reflect: m.shield(b, weight)
    case .tackle, .headbutt, .doubleEdge, .strength, .facade, .quickAttack, .outrage, .flameWheel, .spark,
      .steelWing, .wingAttack, .aerialAce, .waterfall, .dive, .fly, .skyAttack, .flail:
      m.charge(b, weight)
    default:
      if b.ranged || b.status { m.cast(b, weight) } else { m.strike(b, weight) }
    }
  }

  // One world transform laid over a finished limb: shrink about its socket and
  // draw it toward the middle of the hollow shell.
  private static func draw(
    _ out: inout [simd_float4x4], _ joints: ClosedRange<Int>, _ socket: V, _ pull: V, _ size: Float
  ) {
    for i in joints {
      let m = out[i]
      let p = V(m.columns.3.x, m.columns.3.y, m.columns.3.z)
      out[i] = simd_float4x4(m.columns.0 * size, m.columns.1 * size, m.columns.2 * size,
        SIMD4(socket + (p - socket) * size + pull, 1))
    }
  }

  private static func place(_ q: Q, _ joint: V, _ at: V) -> simd_float4x4 {
    var m = simd_float4x4(q)
    m.columns.3 = SIMD4(at - q.act(joint), 1)
    return m
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Motion, _ side: Float, _ stage: Pose, _ offset: V
  ) -> [simd_float4x4] {
    let near = -side
    let mirror = V(1, near, near)
    let core = j[0].pivot
    let ball = min(1, max(0, p.ball))
    let air = min(1, max(0, p.air))
    let set = Q(angle: p.whirl * near, axis: y) * turn(p.turn * mirror)
    let body = set * Q(angle: p.spin, axis: x)
    let track = p.travel * V(near, 1, 1)
    var heart = V(p.shift.x * near, core.y + p.shift.y, core.z + p.shift.z)
    let down = ball > 0 ? j.surface.rollingHeight(from: core, down: body.inverse.act(-y)) : 0
    heart.y += ball * (down - heart.y)
    var out = j.map { place(body, $0.pivot, heart + body.act($0.pivot - core)) }

    // Head. The eyes stay on the opponent while the shell rocks underneath.
    let hide = min(1, max(0, p.head))
    let steady = 0.45 * (1 - ball) * (1 - min(1, p.limp)) * (1 - hide)
    let skull = simd_slerp(body, Q(angle: p.whirl * near, axis: y), steady) * turn(p.face * mirror * (1 - 0.8 * hide))
    let collar = heart + body.act(j[2].pivot - core + V(0, 0, 0.075 * min(1.5, max(-1.2, p.neck)) * (1 - hide)))
    out[2] = place(skull, j[2].pivot, collar)
    let gape = -0.33 + 0.60 * min(1.1, max(0, p.jaw)) * (1 - 0.9 * hide)
    out[3] = place(skull * Q(angle: gape, axis: x), j[3].pivot, collar + skull.act(j[3].pivot - j[2].pivot))
    let shut = 1.2 * min(1, max(0, p.upper))
    let raise = max(1.2 * min(1, max(0, p.under)), 1.2 * smooth(p.upper, 0.55, 1))
    for (i, s) in [(32, Float(1)), (34, -1)] {
      out[i] = out[2]
      out[i + 1] = out[2]
      out[i].columns.3 += SIMD4(skull.act(V(0.21 * s, -0.94, 0.36) * (0.0672 * shut)), 0)
      out[i + 1].columns.3 += SIMD4(skull.act(V(-0.312 * s, 0.894, -0.323) * (0.0207 * raise)), 0)
    }

    let nip = 1 - 0.42 * smooth(hide, 0.25, 0.9)
    let throat = heart + body.act(j[2].pivot - core)
    draw(&out, 2...3, throat, body.act(V(0, 0.02, -0.60)) * hide, nip)
    draw(&out, 32...35, throat, body.act(V(0, 0.02, -0.60)) * hide, nip)

    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      let lead = (near > 0) == (k == 0)
      arm(j, lead ? p.lead : p.far, k * 14, s, body, heart, p, &out)
      leg(j, lead ? p.step : p.rear, k * 14, s, near, body, heart, air, p, &out)
    }

    // The socket plates ride out on impact and close over a hidden limb.
    for (i, w) in [(1, p.head), (4, p.arms), (5, p.legs), (18, p.arms), (19, p.legs)] {
      let away = simd_normalize(j[i].pivot - core)
      let push = 0.020 * min(2, max(-1, p.flare)) * (1 - 0.6 * w)
      out[i].columns.3 += SIMD4(body.act(away * push), 0)
    }

    // Metal applies the stage pitch, yaw and shift after skinning. Take them
    // off the whole chain once, so the soles stay where they were put.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let frame = simd_float4x4(undo)
    let ground = V(heart.x, 0, heart.z)
    return out.map { m in
      let at = V(m.columns.3.x, m.columns.3.y, m.columns.3.z)
      let world = ground + (at - ground) * p.size + track - offset
      var r = frame * simd_float4x4(m.columns.0 * p.size, m.columns.1 * p.size, m.columns.2 * p.size, SIMD4(0, 0, 0, 1))
      r.columns.3 = SIMD4(undo.act(world), 1)
      return r
    }
  }

  private static func arm(
    _ j: [RescueJoint], _ c: Claw, _ o: Int, _ s: Float, _ body: Q, _ heart: V, _ p: Motion,
    _ out: inout [simd_float4x4]
  ) {
    func aim(_ a: SIMD2<Float>) -> Q { Q(angle: -a.x * s, axis: y) * Q(angle: a.y * s, axis: z) }
    let core = j[0].pivot
    let tuck = min(1, max(0, p.arms))
    var lower = c.lower
    // The mesh stops at an open ring on the shell's face. Seat the arm deeper
    // as it swings and draw that ring shut, which rounds off a shoulder.
    let first = body * aim(c.upper)
    let out0 = V(s, 0, 0)
    let reach = aim(c.lower).act(out0)
    let swing = 1 - dot(reach, out0)
    let root = heart + body.act(j[6 + o].pivot - core - out0 * min(0.12, 0.18 * swing))
    // Claws stop at the turf unless the whole boulder is off it.
    for _ in 0..<3 {
      let tip = root + first.act(j[8 + o].pivot - j[6 + o].pivot) + (body * aim(lower)).act(out0 * 0.70)
      let sunk = 0.10 - tip.y
      if sunk > 0 && p.ball < 0.5 { lower.y += min(0.5, sunk / 0.62) }
    }
    let second = body * aim(lower)
    let elbow = root + first.act(j[8 + o].pivot - j[6 + o].pivot)
    let wrist = elbow + second.act(j[9 + o].pivot - j[8 + o].pivot)
    let shoulder = place(simd_slerp(first, second, 0.3), j[6 + o].pivot, root)
    for (i, at, close) in [(6, Float(0.665), Float(0.82)), (7, 0.752, 0.16)] {
      let ring = V(at * s, 0.889, 0.010)
      let k = 1 - close * smooth(swing, 0.04, 0.40)
      let hub = shoulder * SIMD4(ring, 1)
      var m = simd_float4x4(shoulder.columns.0 * k, shoulder.columns.1 * k, shoulder.columns.2 * k, hub)
      m.columns.3 = hub - m * SIMD4(ring, 0)
      out[i + o] = m
    }
    out[8 + o] = place(second, j[8 + o].pivot, elbow)
    let hand = second * Q(angle: -c.wrist * s, axis: y)
    out[9 + o] = place(hand, j[9 + o].pivot, wrist)
    let curl = min(1, max(0, c.grip))
    for (i, bend) in [(10, Float(-0.62)), (11, 0.62), (12, 0.80)] {
      out[i + o] = place(hand * Q(angle: bend * curl * s, axis: z), j[i + o].pivot,
        wrist + hand.act(j[i + o].pivot - j[9 + o].pivot))
    }
    draw(&out, (6 + o)...(12 + o), root, body.act(V(-0.62 * s, 0, 0)) * tuck, 1 - 0.52 * smooth(tuck, 0.15, 0.85))
  }

  // Bind stands on the inner edge of each foot. Level the sole, then fold the
  // short leg between a moving hip and a mark that does not move.
  private static func leg(
    _ j: [RescueJoint], _ step: V, _ o: Int, _ s: Float, _ near: Float, _ body: Q, _ heart: V, _ air: Float,
    _ p: Motion, _ out: inout [simd_float4x4]
  ) {
    let core = j[0].pivot
    let ankle = j[15 + o].pivot, knee = j[14 + o].pivot, thigh = j[13 + o].pivot
    let tuck = min(1, max(0, p.legs))
    let hip = heart + body.act(thigh - core)
    let level = Q(angle: -0.40 * s, axis: z)
    let height: Float = 0.156
    // A lifted heel peels first and the toes hang.
    let peel = 0.36 * smooth(step.y, 0.01, 0.16)
    var mark = V(ankle.x + step.x * near, height + step.y + 0.10 * peel, ankle.z + step.z)
    var sole = Q(angle: peel, axis: x) * level
    let droop = body.act(V(ankle.x + 0.02 * s, ankle.y - 0.05, ankle.z + 0.03) - core) + heart
    mark += air * (droop - mark)
    // Toes hang with height and flatten again before they touch down.
    let high = smooth(p.travel.y + p.loft, 0.01, 0.26) * air
    sole = simd_slerp(sole, body * Q(angle: 0.42 * high, axis: x) * level, air)
    let curl = 0.34 * max(high, 1.6 * peel * (1 - air)) * (1 - tuck)
    let toes = sole * Q(angle: curl - 0.9 * peel * (1 - air), axis: x)
    let spur = sole * Q(angle: -0.6 * curl, axis: x)
    var low: Float = 0
    for (index, q) in [(16 + o, toes), (17 + o, spur)] {
      let joint = j[index].pivot
      let depth = j.surface.reach(index...index, from: joint, toward: q.inverse.act(-y))
      low = min(low, sole.act(joint - ankle).y - depth)
    }
    mark.y = max(mark.y, 0.002 - p.travel.y - p.loft - low)
    let a = simd_length(knee - thigh), b = simd_length(ankle - knee)
    var line = mark - hip
    let far = simd_length(line)
    line /= max(far, 1e-4)
    let d = min(a + b - 0.012, max(0.15, far))
    // Past full reach the hide gives before the sole does.
    let slack = max(1, far / d)
    let along = (a * a - b * b + d * d) / (2 * d)
    let out0 = sqrt(max(0, a * a - along * along))
    var pole = simd_slerp(rest, body, air).act(V(0.75 * s, 0, 0.66))
    pole -= line * dot(pole, line)
    pole = simd_normalize(pole)
    let bent = hip + (line * along + pole * out0) * slack
    let foot = hip + line * (d * slack)
    let upper = Q(from: simd_normalize(body.act(knee - thigh)), to: simd_normalize(bent - hip)) * body
    let shin = Q(from: simd_normalize(upper.act(ankle - knee)), to: simd_normalize(foot - bent)) * upper
    out[13 + o] = place(upper, thigh, hip)
    out[14 + o] = place(shin, knee, bent)
    out[15 + o] = place(sole, ankle, foot)
    out[16 + o] = place(toes, j[16 + o].pivot, foot + sole.act(j[16 + o].pivot - ankle))
    out[17 + o] = place(spur, j[17 + o].pivot, foot + sole.act(j[17 + o].pivot - ankle))
    let away = simd_normalize(thigh - core)
    draw(&out, (13 + o)...(17 + o), hip, body.act(-0.52 * away) * tuck, 1 - 0.50 * smooth(tuck, 0.15, 0.85))
  }
}
