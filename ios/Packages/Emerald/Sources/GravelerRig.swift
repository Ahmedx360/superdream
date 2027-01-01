import simd

// Graveler, national and cartridge 75. One boulder with the face on it, two
// stub feet, two arms long enough to walk on and two small ones that never
// keep still. It moves like a heavy ape: the big fists plant, the boulder
// swings through between them. It rolls on its own hewn outline, limbs drawn
// in. +Z faces the opponent. "Lead" is the camera-side limb of a pair.
// Reflect the acting, never the bind.
enum GravelerRig {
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

  // Azimuth forward from the side and elevation for each long link, then the
  // wrist (hook inward, cock upward) and how far the three digits are closed.
  private struct Fist {
    var upper, lower, wrist: SIMD2<Float>
    var grip: Float

    init(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ e: Float, _ f: Float, _ g: Float) {
      upper = SIMD2(a, b)
      lower = SIMD2(c, d)
      wrist = SIMD2(e, f)
      grip = g
    }

    mutating func aim(_ w: Float, _ target: Fist) {
      let w = min(1, max(0, w))
      upper += w * (target.upper - upper)
      lower += w * (target.lower - lower)
      wrist += w * (target.wrist - wrist)
      grip += w * (target.grip - grip)
    }

    static let ready = Fist(0.42, -0.62, 0.98, -0.52, 0.24, -0.06, 0.66)
    static let guardUp = Fist(0.66, -0.52, 1.30, 0.46, 0.34, 0.10, 0.96)
    static let trail = Fist(-0.52, -0.50, -0.82, -0.66, 0.10, 0.10, 0.62)
    static let spread = Fist(0.12, 0.10, 0.36, 0.42, -0.10, 0.20, 0.0)
    static let hoist = Fist(0.12, 0.78, 0.66, 1.34, 0.30, 0.10, 0.92)
    static let slam = Fist(0.86, -0.62, 1.30, -0.92, 0.10, -0.24, 1.0)
    static let hug = Fist(1.10, -0.46, 2.20, -0.20, 0.50, 0, 1.0)
    static let limp = Fist(-0.04, -0.58, 0.30, -0.62, 0.10, 0.30, 0.30)
  }

  // A small arm: swing across the belly and lift for each link, wrist lift,
  // and grip. It hangs straight ahead of its own shoulder in the bind.
  private struct Paw {
    var upper, lower: SIMD2<Float>
    var wrist, grip: Float

    init(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ e: Float, _ f: Float) {
      upper = SIMD2(a, b)
      lower = SIMD2(c, d)
      wrist = e
      grip = f
    }

    mutating func aim(_ w: Float, _ target: Paw) {
      let w = min(1, max(0, w))
      upper += w * (target.upper - upper)
      lower += w * (target.lower - lower)
      wrist += w * (target.wrist - wrist)
      grip += w * (target.grip - grip)
    }

    static let ready = Paw(0.02, -0.10, 0.42, 0.24, 0.12, 0.44)
    static let brace = Paw(-0.22, 0.16, -0.12, 0.46, 0.66, 0.0)
    static let clasp = Paw(0.34, -0.10, 1.20, 0.12, 0.0, 0.86)
    static let fling = Paw(-0.62, 0.62, -0.72, 0.96, 0.30, 0.0)
    static let grab = Paw(0.10, 0.30, 0.18, 0.36, -0.10, 0.04)
    static let limp = Paw(-0.30, -0.34, -0.20, -0.40, -0.40, 0.24)
    static let belly = Paw(0.24, -0.26, 1.30, -0.30, -0.10, 0.36)
    static let mouth = Paw(0.62, 0.06, 1.86, 0.46, 0.10, 0.92)
  }

  // Knuckles on the ground. The mark stays put while the boulder travels.
  private struct Plant {
    var hold: Float = 0
    var out: Float = 0.72, ahead: Float = 0.10, up: Float = 0

    mutating func set(_ w: Float, _ out: Float, _ ahead: Float, _ up: Float = 0) {
      guard w > 0.0005 else { return }
      let mix = max(w, hold) > 0 ? w / max(w, hold) : 0
      self.out += mix * (out - self.out)
      self.ahead += mix * (ahead - self.ahead)
      self.up += mix * (up - self.up)
      hold = max(hold, min(1, w))
    }
  }

  private struct Motion {
    var travel = V.zero
    var shift = V.zero
    var turn = V(0.02, 0, 0)
    var spin: Float = 0  // whole turns about the axle, inside the heading
    var whirl: Float = 0  // turns about the vertical
    var ball: Float = 0  // 0 stands on the feet, 1 rests on the stone
    var arms: Float = 0, paws: Float = 0, legs: Float = 0  // drawn in, 0...1
    var air: Float = 0
    var step = V.zero
    var rear = V.zero
    var jaw: Float = 0
    var lid: Float = 0.10, wink: Float = 0
    var size: Float = 1
    var limp: Float = 0
    var lead = Fist.ready, far = Fist.ready
    var small = Paw.ready, other = Paw.ready
    var post = Plant(), prop = Plant()

    init(_ tick: Int, _ quiet: Float, _ phase: Int) {
      let t = Float(tick + phase) / 60
      let breath = sin(t * 1.52)
      let late = sin(t * 1.52 - 0.86)
      let last = sin(t * 1.52 - 1.55)
      let sway = sin(t * 0.63)
      let f = Float((tick + phase) % 751)
      // Weight from heel to heel, fists swinging a beat behind the stone.
      shift = V(0.034 * sway, -0.016 + 0.011 * breath, 0.006 * late)
      turn += V(0.016 * breath, 0.028 * sway, -0.030 * sway)
      lid += 0.04 * late
      lead.upper += SIMD2(0.05 * sway, 0.030 * late)
      lead.lower += SIMD2(0.07 * sin(t * 0.63 - 0.7), 0.045 * last)
      far.upper += SIMD2(-0.05 * sway, 0.030 * late)
      far.lower += SIMD2(-0.07 * sin(t * 0.63 - 0.7), 0.045 * sin(t * 1.52 - 1.9))
      small.lower.y += 0.05 * late
      other.lower.y += 0.05 * last

      // It eats rock. Scrape a flake off the belly, look at it, crunch it.
      let scrape = beat(f, 70, 92, 116, 130) * quiet
      let rake = (beat(f, 92, 98, 99, 106) + beat(f, 106, 112, 113, 120)) * quiet
      let show = beat(f, 118, 136, 158, 172) * quiet
      let feed = beat(f, 160, 174, 181, 200) * quiet
      let open = beat(f, 158, 170, 175, 181) * quiet
      let chew = (beat(f, 186, 192, 193, 199) + beat(f, 202, 208, 209, 215)
        + 0.8 * beat(f, 219, 225, 226, 233)) * quiet
      let gulp = beat(f, 236, 244, 248, 262) * quiet
      small.aim(scrape, .belly)
      small.lower.x -= 0.34 * rake
      small.grip += 0.5 * rake
      small.aim(show, Paw(0.12, 0.30, 0.92, 1.02, 0.10, 0.92))
      small.aim(feed, .mouth)
      turn += V(0.07 * scrape - 0.03 * show, 0.05 * scrape + 0.10 * show, 0.04 * scrape)
      jaw += 0.80 * open + 0.22 * chew + 0.10 * gulp
      lid += 0.20 * scrape + 0.26 * chew - 0.14 * show
      turn.x += -0.03 * chew + 0.05 * gulp
      shift.y += 0.010 * chew - 0.016 * gulp

      // Knuckles into the other palm, once each way, then a roll of the shoulders.
      let meet = beat(f, 318, 342, 398, 424) * quiet
      let clack = (beat(f, 342, 348, 349, 356) + beat(f, 372, 378, 379, 386)) * quiet
      let punch = Fist(1.22, -0.44, 1.98, -0.20, 0.42, 0.06, 1)
      let palm = Fist(1.22, -0.44, 1.86, -0.20, 0.62, 0.10, 0.16)
      lead.aim(meet, punch)
      far.aim(meet, palm)
      lead.lower.x += (0.24 * clack - 0.18 * (1 - clack)) * meet
      far.lower.x += (0.10 * clack - 0.10 * (1 - clack)) * meet
      turn.x += 0.03 * meet + 0.05 * clack
      shift.y -= 0.018 * clack
      lid += 0.22 * meet + 0.22 * clack
      small.aim(meet, .clasp)
      other.aim(meet, .clasp)

      // Down on the knuckles to size the opponent up, one foot scuffing.
      let lean = beat(f, 520, 552, 640, 672) * quiet
      let scuff = (beat(f, 574, 584, 588, 598) + beat(f, 604, 614, 618, 628)) * quiet
      let grunt = beat(f, 632, 640, 646, 662) * quiet
      post.set(lean, 0.70, 0.26, 0.10 * (1 - smooth(f, 536, 552)))
      prop.set(lean, 0.70, 0.22, 0.10 * (1 - smooth(f, 532, 548)))
      lead.aim(lean, .slam)
      far.aim(lean, .slam)
      turn += V(0.15 * lean, 0, 0)
      shift += V(0.03 * scuff, -0.030 * lean - 0.012 * grunt, 0.07 * lean)
      rear += V(0, 0.055 * scuff, -0.10 * (beat(f, 578, 590, 594, 602) + beat(f, 608, 620, 624, 632)) * quiet)
      lid += 0.26 * lean
      jaw += 0.24 * grunt
      small.aim(0.7 * lean, .grab)
      other.aim(0.7 * lean, .grab)

      let blink = beat(f, 34, 37, 38, 43) + beat(f, 150, 153, 154, 159) + beat(f, 284, 287, 288, 293)
        + beat(f, 296, 299, 300, 305) + beat(f, 452, 455, 456, 461) + beat(f, 700, 703, 704, 709)
      lid = max(lid, quiet * blink)
    }

    mutating func tuck(_ w: Float) {
      arms = max(arms, w)
      paws = max(paws, smooth(w, 0.15, 0.85))
      legs = max(legs, w)
      air = max(air, smooth(w, 0.2, 0.7))
      lead.aim(w, .hug)
      far.aim(w, .hug)
      small.aim(w, .clasp)
      other.aim(w, .clasp)
    }

    mutating func both(_ w: Float, _ pose: Fist) {
      lead.aim(w, pose)
      far.aim(w, pose)
    }

    mutating func paws(_ w: Float, _ pose: Paw) {
      small.aim(w, pose)
      other.aim(w, pose)
    }

    // Two flat-footed steps. One sole stays on its mark until the other bears.
    mutating func advance(_ a: Float, _ b: Float, _ distance: Float) {
      travel.z += distance * (a + b) * 0.5
      let stride = distance * (a - b) * 0.5
      step.z += stride
      rear.z -= stride
      step.y += 0.34 * a * (1 - a)
      rear.y += 0.34 * b * (1 - b)
      let first = 4 * a * (1 - a), second = 4 * b * (1 - b)
      shift.x += 0.05 * (second - first)
      turn.z += 0.11 * (first - second)
      turn.y += 0.12 * (first - second)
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

    // The ape's gallop. Fists reach out and plant, the feet walk up between
    // them, then the arms haul the whole stone through like a slingshot.
    mutating func charge(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let k = Blow(b, weight)
      let wait = weight * (1 - k.snap)
      let brow = b.move == .headbutt
      let tumble = b.move == .doubleEdge || b.move == .strength || b.move == .facade || b.move == .outrage
      let slam = b.move == .bodySlam
      let late: Float = b.move == .tackle ? 60 : 0
      let dip = beat(a, 3, 22, 26, 42) * wait
      let start = 30 + late
      let one = smooth(a, start - 12, start + 8), two = smooth(a, start - 4, start + 16)
      advance(smooth(a, start + 6, start + 26) * wait, smooth(a, start + 24, start + 44) * wait, 0.44)
      let set = smooth(a, start + 26, start + 52) * wait
      let quiver = sin(a * 0.9) * set
      // Lead fist down first, then the other. Both stay on their marks until
      // the stone has gone past them.
      let off = 1 - smooth(k.snap, 0.30, 0.85)
      post.set(one * weight * off, 0.68, 0.66, 0.30 * (1 - one) * one * 4)
      prop.set(two * weight * off, 0.68, 0.62, 0.30 * (1 - two) * two * 4)
      both(max(one * wait, k.drive), .slam)
      let squash = b.missed ? 0 : beat(k.t, 0, 2, 3, 9)
      shift += V(0.004 * quiver, -0.07 * dip - 0.055 * set, -0.03 * dip - 0.12 * set)
      turn += V(-0.10 * dip + 0.16 * set, 0.06 * set - 0.10 * k.drive, 0.006 * quiver)
      travel.z += (brow ? 0.80 : 1.00) * k.drive
      travel.y += (slam ? 0.60 : tumble ? 0.36 : 0.22) * k.fly + (tumble ? 0.36 : 0.25) * k.recoil
      turn.x += (brow ? 0.44 : slam ? 0.90 : 0.62) * k.drive - 0.20 * k.recoil + 0.18 * k.land
      turn.z += 0.14 * k.recoil
      if tumble && !b.missed {
        // Over the top of itself and in, stone first. Rebounds open-armed.
        tuck(0.94 * beat(k.snap, 0.10, 0.55, 2, 3) * (1 - smooth(k.t, 3, 11)))
        spin = 2 * .pi * k.snap - 2 * .pi * smooth(k.t, 4, 21) * k.snap
      }
      shift.z -= 0.07 * squash
      shift.y -= 0.10 * k.land
      air = max(air, k.fly, 0.94 * k.recoil)
      jaw += 0.16 * dip + 0.55 * k.drive * (1 - squash) + 0.40 * k.land
      lid = max(lid, 0.44 * set, 0.95 * squash, 0.5 * k.land)
      both(k.drive, .trail)
      paws(tumble ? 0.8 * set : max(0.8 * set, k.drive), .grab)
      both(k.recoil, .spread)
      paws(k.recoil, .fling)
      // Catch the rebound on the knuckles.
      let reach = b.missed ? beat(b.age, 116, 139, 140, 146) : beat(k.t, tumble ? 13 : 8, tumble ? 21 : 19, 22, 29) * k.settle
      both(reach, .slam)
      post.set(reach, 0.72, 0.30)
      prop.set(reach, 0.72, 0.26)
    }

    // Fists, open hands, all four at once, a foot, or the jaw.
    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let k = Blow(b, weight)
      let wait = weight * (1 - k.snap)
      let rake = b.move == .scratch || b.move == .cut || b.move == .furyCutter || b.move == .falseSwipe
        || b.move == .leafBlade || b.move == .poisonSting || b.move == .dragonClaw || b.move == .knockOff
      let kick = b.move == .doubleKick || b.move == .lowKick || b.move == .stomp
      let bite = b.move == .bite || b.move == .peck || b.move == .astonish
      let hook = b.move == .focusPunch || b.move == .shadowPunch || b.move == .counter || b.move == .skyUppercut
      let load = smooth(a, 26, 58) * wait
      let dip = beat(a, 3, 20, 24, 42) * wait
      let tense = smooth(a, 50, 76) * wait
      advance(smooth(a, 26, 47) * wait, smooth(a, 47, 69) * wait, 0.44)
      let hold = sin(a * 0.47) * tense
      let squash = b.missed ? 0 : beat(k.t, 0, 2, 3, 9)
      let follow = beat(k.t, 1, 6, 8, 16) * k.settle
      travel.z += (bite ? 0.86 : kick ? 0.66 : 0.70) * k.drive
      travel.y += 0.14 * k.fly + 0.17 * k.recoil
      air = max(air, 0.8 * k.fly, 0.9 * k.recoil)
      shift += V(0, -0.06 * dip - 0.04 * tense - 0.05 * k.drive - 0.09 * k.land, -0.08 * load - 0.03 * squash)
      jaw += 0.12 * load + 0.60 * k.drive + 0.20 * k.land
      lid = max(lid, 0.40 * tense, 0.80 * squash, 0.5 * k.land)
      let brace = beat(a, 40, 58, 200, 240) * wait
      if bite {
        // The little hands take hold and the whole face closes on it.
        let open = smooth(a, 44, 72) * wait + beat(b.contact ?? 0, 0, 1, 2, 4) * k.snap
        turn += V(-0.22 * load + 0.50 * k.drive - 0.10 * k.recoil, 0.10 * follow, 0.14 * follow)
        jaw = max(jaw * (1 - k.drive), 1.15 * open) * (1 - 0.95 * squash)
        paws(load, .fling)
        paws(k.drive, .grab)
        paws(squash + follow, .clasp)
        both(load, .guardUp)
        both(k.drive, .trail)
        return
      }
      if kick {
        let second = b.move == .doubleKick && !b.knockout ? beat(b.impact, 6, 10, 11, 17) : 0
        let lift = max(0.4 * tense, k.drive * (1 - smooth(k.t, 3, 11)))
        // Rock back on the knuckles and swing the foot through.
        step += V(0.02, 0.26 * lift, 0.44 * k.drive * (1 - smooth(k.t, 3, 12)))
        rear += V(0.02, 0.24 * second, 0.46 * second)
        turn += V(0.08 * load - 0.44 * k.drive, 0.18 * load - 0.24 * k.drive + 0.3 * second, 0.12 * lift)
        both(load + k.drive, .slam)
        let down = 0.9 * brace * weight
        post.set(down, 0.74, 0.24)
        prop.set(down, 0.74, 0.24)
        paws(k.drive, .fling)
        return
      }
      turn += V(-0.14 * load + 0.38 * k.drive - 0.12 * k.recoil + 0.14 * k.land,
        0.52 * load - 0.66 * k.drive - 0.14 * follow, 0.14 * load - 0.18 * k.drive)
      paws(load, .clasp)
      paws(k.drive, .grab)
      // The other fist takes the weight on the wind-up.
      prop.set(brace, 0.72, 0.52)
      far.aim(load, .slam)
      far.aim(k.drive, .trail)
      if b.move == .armThrust {
        // Four arms, four blows.
        let two = beat(b.impact, 7, 10, 12, 17)
        let three = beat(b.impact, 12, 15, 17, 22), four = beat(b.impact, 17, 20, 22, 28)
        let open = Fist(1.18, -0.16, 1.50, -0.04, -0.10, 0.30, 0.0)
        lead.aim(load, Fist(-0.30, -0.10, 0.70, 0.50, 0.10, 0.60, 0.1))
        far.aim(max(load, k.drive), .guardUp)
        lead.aim(k.drive * (1 - smooth(b.impact, 9, 13)), open)
        far.aim(two, open)
        let push = Paw(0.30, 0.10, 0.10, 0.10, 0.70, 0)
        small.aim(three, push)
        other.aim(four, push)
        turn.y += 0.70 * two + 0.20 * three - 0.10 * four
        return
      }
      if rake {
        lead.aim(load, Fist(-0.42, 0.34, -0.10, 0.74, -0.20, 0.30, 0.05))
        lead.aim(k.drive, Fist(1.10, -0.10, 1.46, -0.06, 0.10, 0.0, 0.18))
        lead.aim(follow, Fist(1.30, -0.44, 2.20, -0.50, 0.40, -0.2, 0.45))
      } else if hook {
        lead.aim(load, Fist(-0.62, -0.42, 0.30, -0.50, 0.40, 0, 1))
        lead.upper.y += 0.03 * hold
        let rise: Float = b.move == .skyUppercut ? 0.9 : 0
        lead.aim(k.drive, Fist(1.16, -0.18 + 0.3 * rise, 1.52, -0.06 + rise, 0.16, 0, 1))
        lead.aim(follow, Fist(1.34, -0.06 + 0.4 * rise, 2.30, 0.12 + rise, 0.46, 0, 1))
      } else {
        // Overhand, all the way from behind the crest to the ground.
        lead.aim(load, .hoist)
        lead.lower.y += 0.04 * hold
        lead.aim(k.drive, Fist(1.12, -0.06, 1.48, -0.24, 0.10, -0.10, 1))
        lead.aim(follow, Fist(1.14, -0.46, 1.56, -0.56, 0.20, -0.10, 1))
      }
      lead.aim(k.recoil * 0.7, .ready)
    }

    // The stone runs its own circumference. The stage supplies the lane and
    // the tumble. The grind on the spot is ours, always whole turns.
    mutating func roll(_ b: BattleBeat, _ stage: Pose, _ across: Float, _ forward: Float) {
      let a = b.performanceAge
      let miss = b.missed
      let h = miss ? (a < 65 ? -1 : min(37, (a - 65) * 1.23)) : b.impact
      let wrap = smooth(a, 22, 42) * (miss ? 1 : 1 - smooth(a, 241, 262))
      let close = (wrap + (1 - wrap) * smooth(h, 0, 2.5)) * (1 - smooth(h, 17, 26))
      let dip = beat(a, 2, 18, 22, 36) * (1 - smooth(h, 0, 3))
      let grow = beat(h, 24, 29, 31, 37)
      tuck(close)
      ball = smooth(close, 0.35, 1)
      let full = 2 * Float.pi
      let grind = miss ? 0 : 5 * full * smooth(a, 60, 206) * (1 - smooth(a, 228, 262))
      let finish = (grind / full).rounded(.up) * full
      spin = stage.tilt + grind + (finish - grind) * smooth(h, 0, 16)
      let shrink = min(1, max(0, (1 - stage.scale) / 0.42))
      size = 1 - 0.16 * close
      // Undo the sole-pivot orbit the stage adds, leaving the lane itself.
      let u = min(1, max(0, (h - 9) / 18))
      let orbit = 0.61 * stage.scale * (0.58 + 0.26 * 4 * u * (1 - u)) * sin(stage.tilt) * shrink
      travel = V(across, 0, forward + orbit * cos(stage.yaw))
      travel.y = (0.15 * arc(a, 24, 49) + 0.06 * arc(a, 49, 62)) * (1 - smooth(h, 0, 5)) + 0.44 * arc(h, 9, 27)
      let run = smooth(a, 62, 96) * close * (1 - smooth(h, 0, 5))
      turn.x += 0.12 * dip
      turn.z = 0.20 * arc(a, 35, 108) * close + 0.10 * run * sin((a - 92) * 0.077)
      shift.y -= 0.09 * dip + 0.09 * grow
      jaw += 0.5 * grow
      lid = max(lid, 0.6 * dip, 0.7 * grow)
      both(dip, .slam)
      post.set(dip, 0.70, 0.30)
      prop.set(dip, 0.70, 0.30)
      both(grow, .slam)
      post.set(grow, 0.74, 0.24)
      prop.set(grow, 0.74, 0.24)
    }

    mutating func curl(_ b: BattleBeat, _ weight: Float) {
      let a = b.age
      let dip = beat(a, 2, 22, 28, 44) * weight
      if b.move == .defenseCurl {
        // Arms round itself, limbs in, and one rock each way to seat the
        // stone. Two knocks from inside, then everything out at once.
        let shut = smooth(a, 26, 48) * (1 - smooth(a, 190, 212)) * weight
        let seat = sin((a - 48) * 0.15) * (1 - smooth(a, 52, 112)) * smooth(a, 40, 52)
        let knock = beat(a, 122, 125, 126, 136) + beat(a, 140, 143, 144, 156)
        let pop = beat(a, 196, 207, 211, 230)
        tuck(shut)
        ball = smooth(a, 34, 50) * (1 - smooth(a, 192, 212)) * weight
        spin = 0.42 * seat
        travel.z = 0.26 * seat * ball
        travel.y = (0.09 * arc(a, 30, 46) + 0.035 * knock) * weight
        turn.z += 0.10 * seat - 0.05 * knock * ball
        turn.x += 0.14 * dip - 0.12 * pop
        shift.y -= 0.08 * dip - 0.05 * pop
        jaw += 0.55 * pop
        lid = max(lid, 0.8 * dip, shut)
        both(pop, .spread)
        paws(pop, .fling)
        return
      }
      let bulk = b.move == .bulkUp || b.move == .swordsDance || b.move == .howl || b.move == .dragonDance
      let set = beat(a, 24, 58, 148, 196) * weight
      let ring = (beat(a, 68, 74, 78, 100) + beat(a, 108, 114, 118, 140)) * weight
      let grit = sin(a * 1.17) * ring
      step.x -= 0.06 * set
      rear.x += 0.06 * set
      shift += V(0.008 * grit, -0.06 * dip - 0.06 * set, 0)
      turn += V(0.10 * dip + 0.07 * set, 0, 0.012 * grit)
      lid = max(lid, 0.55 * set, ring)
      if bulk {
        // Beats its own chest. Left, right, left, right, then both arms wide.
        let on = beat(a, 58, 72, 132, 146) * weight
        let drum = sin((a - 72) * 0.42)
        let flare = beat(a, 138, 152, 166, 190) * weight
        lead.aim(on, Fist(0.92, -0.42, 2.04 + 0.30 * max(0, drum), 0.02, 0.30, 0, 1))
        far.aim(on, Fist(0.92, -0.42, 2.04 + 0.30 * max(0, -drum), 0.02, 0.30, 0, 1))
        turn.y += 0.07 * drum * on
        turn.x -= 0.16 * on + 0.16 * flare
        jaw += 0.24 * on + 0.9 * flare
        lid = max(lid * (1 - flare), 0.36 * on)
        shift.y += 0.03 * flare
        both(flare, .hoist)
        paws(set, .clasp)
        paws(flare, .fling)
      } else if b.move == .rest || b.move == .recover || b.move == .refresh {
        // Sits down on its own weight and lets the fists lie.
        let sleep = beat(a, 40, 76, 160, 200) * weight
        shift.y -= 0.03 * sleep
        turn.x += 0.06 * sleep + 0.02 * sin(a * 0.05) * sleep
        lid = max(lid, sleep)
        both(sleep, .limp)
        post.set(sleep, 0.80, 0.02)
        prop.set(sleep, 0.80, 0.02)
        paws(sleep, .clasp)
      } else {
        // Fists knotted in front, a shiver of stone settling tighter.
        both(set, Fist(0.90, -0.40, 1.96, 0.10, 0.40, 0, 1))
        paws(set, .clasp)
        jaw += 0.10 * ring
      }
    }

    // Both forearms close like a gate and the knobs on them take the blow.
    mutating func shield(_ b: BattleBeat, _ weight: Float) {
      let a = b.age
      let dip = beat(a, 2, 20, 26, 42) * weight
      let set = beat(a, 24, 50, 158, 198) * weight
      let shove = beat(a, 70, 84, 92, 118) * weight
      step += V(-0.06, 0, 0.08) * set
      rear.x += 0.06 * set
      shift += V(0, -0.06 * dip - 0.07 * set, 0.06 * shove - 0.03 * dip)
      turn += V(-0.07 * dip + 0.10 * set - 0.05 * shove, 0, 0)
      lid = max(lid, 0.46 * set)
      both(dip, .spread)
      both(set, Fist(0.98 + 0.08 * shove, -0.20, 1.92 - 0.26 * shove, 0.92, 0.20, 0.10, 0.9))
      paws(set, .brace)
    }

    mutating func quake(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      if b.move == .earthquake {
        // Up off the knuckles, down on both fists and both feet, and then it
        // leaves the fists in and drags the ground about until it gives.
        let go = smooth(h, 0, 4)
        let wait = weight * (1 - go)
        let load = beat(a, 2, 19, 23, 31) * wait
        let jump = arc(a, 24, 54) * wait
        let crush = beat(a, 50, 54, 59, 78) * wait
        let hold = smooth(a, 66, 96) * wait
        let blow = go * (1 - smooth(h, 8, 24))
        let home = arc(h, 15, 28)
        let land = beat(h, 25, 28, 30, 37)
        let grind = sin((a - 66) * 0.17) * hold
        let shudder = sin(a * 0.71) * hold
        travel.z += 0.24 * smooth(a, 24, 54) * weight * (1 - go * smooth(h, 15, 28))
        travel.y += 0.58 * jump + 0.20 * home
        air = max(air, smooth(jump, 0, 0.35), smooth(home, 0, 0.6))
        legs = 0.30 * jump
        let sink = 0.07 * load + 0.10 * crush + 0.05 * hold + 0.10 * blow + 0.06 * land
        let bow = 0.14 * load - 0.20 * jump + 0.30 * crush + 0.16 * hold + 0.34 * blow + 0.1 * land
        shift += V(0.005 * shudder + 0.05 * grind, -sink, 0.03 * hold)
        turn += V(bow, 0.12 * grind, 0.05 * grind + 0.008 * shudder)
        step.x -= 0.06 * (crush + hold + blow)
        rear.x += 0.06 * (crush + hold + blow)
        jaw += 0.5 * jump + 0.20 * hold + 0.85 * blow
        lid = max(lid, 0.9 * crush, 0.55 * blow, 0.44 * hold)
        both(load, .slam)
        both(jump, .hoist)
        both(crush + hold + blow, .slam)
        paws(jump, .fling)
        paws(crush + hold + blow, .brace)
        let grip = max(max(smooth(a, 48, 54) * weight, blow) * (1 - smooth(h, 8, 18)), 0)
        let raise = 0.42 * beat(h, 0, 1.5, 1.6, 4)
        post.set(grip, 0.66, 0.62, raise)
        prop.set(grip, 0.66, 0.62, raise)
        post.set(load, 0.70, 0.30)
        prop.set(load, 0.70, 0.30)
        return
      }
      // Fist, fist, feet. Each blow loads the next, and the last one waits.
      let go = smooth(h, 0, 3)
      let wait = weight * (1 - go)
      let one = beat(a, 6, 20, 23, 28) * wait, two = beat(a, 32, 46, 50, 55) * wait
      let hop = arc(a, 60, 84) * wait
      let thud = (0.6 * beat(a, 26, 29, 31, 42) + 0.8 * beat(a, 53, 56, 58, 69) + beat(a, 82, 85, 88, 102)) * wait
      let hold = smooth(a, 96, 124) * wait
      let blow = beat(h, 0, 3, 4, 9), echo = beat(h, 7, 11, 13, 24)
      let spring = arc(h, 4, 11), land = beat(h, 27, 30, 31, 37)
      let rock = sin((a - 84) * 0.18) * hold
      let downLead = max(smooth(a, 22, 28) * (1 - smooth(a, 58, 64)) * wait, 0)
      let downFar = max(smooth(a, 49, 55) * (1 - smooth(a, 58, 64)) * wait, 0)
      let base = max(smooth(a, 82, 85) * wait, blow, echo) * (1 - smooth(h, 14, 24)) * (1 - smooth(spring, 0.1, 0.5))
      lead.aim(one + hop, .hoist)
      far.aim(two + hop, .hoist)
      both(max(downLead, downFar, base), .slam)
      post.set(max(downLead, base), 0.70, 0.46, 0.12 * max(0, rock))
      prop.set(max(downFar, base), 0.70, 0.46, 0.12 * max(0, -rock))
      shift += V(0.05 * (two - one) - 0.05 * rock, -0.08 * thud - 0.09 * (blow + echo) - 0.05 * land - 0.03 * hold, 0)
      turn += V(0.16 * thud - 0.12 * hop + 0.26 * (blow + echo) + 0.10 * hold, 0.20 * (one - two), 0.13 * (one - two) + 0.09 * rock)
      travel.y += 0.28 * hop + 0.20 * spring
      air = max(air, smooth(hop, 0, 0.4), smooth(spring, 0, 0.4))
      jaw += 0.28 * thud + 0.7 * (blow + echo) + 0.12 * hold
      lid = max(lid, 0.6 * thud, 0.65 * (blow + echo), 0.34 * hold)
      paws(hop + blow + echo, .fling)
    }

    // Hugs itself, trembles, swells. Whatever happens at the cue happens outwards.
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
      // The small hands clamp the mouth shut while it builds.
      both(shut, .hug)
      paws(shut, Paw(0.56, 0.10, 1.62, 0.52, 0.10, 0.10))
      shift += V(0.010 * shiver, -0.05 * shut - 0.07 * sag, 0)
      travel.y = 0.30 * arc(h, 0, 17)
      turn += V(0.10 * shut + 0.05 * sin(a * 0.37) * boil - 0.24 * open + 0.20 * sag, 0, 0.04 * shiver)
      air = max(air, smooth(arc(h, 0, 17), 0, 0.4))
      size = 1 + 0.08 * boil + 0.06 * open
      jaw = max(jaw * (1 - shut), 1.1 * open, 0.4 * sag)
      lid = max(0.70 * shut + 0.2 * boil, sag) * (1 - open) - 0.25 * open
      both(open, .spread)
      paws(open, .fling)
      both(sag, .limp)
      paws(sag, .limp)
    }

    // Digs both hands under a slab, stands up with it, and lets go.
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
      step.z += 0.20 * cast
      step.y += 0.16 * cast * (1 - cast)
      travel.z += 0.10 * cast
      shift += V(0.005 * strain, -0.09 * scoop + 0.02 * lift - 0.05 * cast - 0.04 * jolt, 0.05 * scoop - 0.06 * lift + 0.08 * cast)
      turn += V(0.34 * scoop - 0.26 * lift + 0.36 * cast, 0.08 * lift - 0.10 * cast, 0.010 * strain)
      jaw += 0.14 * scoop + 0.20 * lift + 0.75 * cast * (1 - smooth(a, to + 24, to + 60))
      lid = max(lid, 0.46 * scoop, 0.52 * lift, 0.36 * cast)
      both(scoop, Fist(0.92, -0.58, 1.40, -0.56, 0.44, 0.30, 0.40))
      let dig = beat(a, up - 18, up - 6, up, up + 10) * wait
      post.set(dig, 0.56, 0.52, 0.04)
      prop.set(dig, 0.56, 0.52, 0.04)
      both(lift, Fist(0.44, 0.74, 1.10, 1.22, 0.10, 0.36, 0.22))
      let release = Fist(1.06, 0.02, 1.50, -0.12, -0.10, -0.20, 0.0)
      both(cast, release)
      paws(scoop, .grab)
      paws(lift, .brace)
      paws(cast, .fling)
      if b.move.rawValue == "rock blast" {
        // One stone per beat, from alternate hands.
        let tap = sin(a * 0.30) * cast
        lead.lower.y += 0.62 * max(0, tap)
        far.lower.y += 0.62 * max(0, -tap)
        lead.upper.y += 0.34 * max(0, tap)
        far.upper.y += 0.34 * max(0, -tap)
        turn.y += 0.18 * tap
      }
    }

    // Arms flung out, spinning on the hewn base like a thrown hammer.
    mutating func gyrate(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let contact = b.move != .sandstorm
      let end: Float = contact ? 240 : 178
      let wind = beat(a, 2, 22, 26, 42) * weight
      let whole = max(smooth(a, 28, 48) * (1 - smooth(a, end, end + 20)) * weight, contact ? smooth(h, 0, 3) : 0)
        * (1 - smooth(h, 20, 30))
      legs = max(legs, 0.9 * whole)
      air = max(air, smooth(whole, 0.2, 0.7))
      ball = smooth(whole, 0.3, 1)
      let turns: Float = contact ? 7 : 4
      let done = contact ? smooth(h, 0, 26) : 0
      let wound = smooth(a, 30, contact ? 236 : end + 12) * turns
      whirl = 2 * .pi * (wound + (wound.rounded(.up) - wound) * done) - 0.55 * wind
      let wobble = whole * (1 - smooth(a, 60, 110)) + 0.4 * whole
      turn += V(0.10 * wind + 0.10 * wobble * cos(a * 0.23), 0, 0.10 * wobble * sin(a * 0.23))
      if contact {
        let rush = smooth(h, 0, 4) * (1 - smooth(h, 6, 27)) + (b.missed ? arc(a, 64, 120) * weight : 0)
        travel = V(0, 0.30 * arc(h, 6, 24), 1.10 * rush)
      } else {
        travel = V(0.12 * sin(a * 0.071) * whole, 0, 0.10 * sin(a * 0.052) * whole)
      }
      shift.y -= 0.07 * wind
      lid = max(lid, 0.6 * wind, 0.5 * whole)
      jaw += 0.4 * whole
      lead.aim(wind, .hug)
      far.aim(wind, .trail)
      both(whole, Fist(-0.14, 0.06, -0.34, 0.14, 0.10, 0.0, 0.95))
      paws(whole, .fling)
    }

    // Two rakes with the fists, then the stone screws itself under.
    mutating func burrow(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.impact
      let wind = weight * (1 - smooth(h, 0, 4))
      let one = beat(a, 2, 12, 14, 22) * wind, two = beat(a, 14, 24, 25, 33) * wind
      let dive = beat(a, 25, 40, 46, 58) * wind
      let clear = beat(h, 3, 7, 14, 22)
      let land = beat(h, 27, 31, 32, 37)
      shift.y -= 0.07 * (one + two) + 0.09 * land
      turn += V(0.30 * (one + two) + 0.16 * land, 0.24 * (two - one), 0.10 * (two - one))
      tuck(max(0.9 * dive, 0.8 * beat(h, 0, 2, 5, 11)))
      turn.x += 0.8 * dive - 0.30 * clear
      whirl = 2 * .pi * (smooth(a, 25, 47) * wind + smooth(h, 2, 18))
      air = max(air, dive, arc(h, 6, 30))
      jaw += 0.8 * clear + 0.3 * land
      lid = max(lid, 0.56 * (one + two), 0.7 * land)
      let rake = Fist(1.06, -0.66, 1.50, -1.00, 0.30, -0.30, 0.30)
      lead.aim(one, rake)
      far.aim(two, rake)
      lead.aim(two, .hoist)
      far.aim(one, .hoist)
      both(clear, .hoist)
      both(land, .slam)
      post.set(land, 0.72, 0.28)
      prop.set(land, 0.72, 0.28)
      paws(clear, .fling)
    }

    // Voice, breath, weather, looks. It props itself on the knuckles and
    // the whole stone is the bellows.
    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 8, 30))
      if b.move == .leer {
        // Goes down on one fist, face first, and just looks.
        let sight = b.force * weight
        let creep = beat(a, 20, 58, 140, 190) * weight
        shift += V(0, -0.05 * creep, 0.05 * creep + 0.05 * sight)
        turn += V(0.16 * creep + 0.05 * sight, 0.10 * sin(a * 0.05) * sight, -0.14 * sight)
        lid = max(lid, 0.40 * creep, 0.62 * sight)
        wink = 0.24 * sight
        post.set(creep, 0.68, 0.36, 0.10 * (1 - smooth(a, 36, 58)))
        lead.aim(creep, .slam)
        far.aim(creep, .guardUp)
        paws(creep, .clasp)
        return
      }
      if b.move == .mudSport {
        // Wallow from heel to heel and slap the wet ground, fist by fist.
        let set = beat(a, 16, 36, 196, 250) * weight
        let wave = sin((a - 30) * 0.105)
        let side = wave * set
        shift += V(0.08 * side, -0.05 * set, 0)
        turn += V(0.14 * set, -0.12 * side, -0.20 * side)
        step.y += 0.08 * max(0, side)
        rear.y += 0.08 * max(0, -side)
        jaw += 0.50 * set
        lid = max(lid, 0.6 * set * abs(wave))
        let slapLead = smooth(-wave, -0.55, 0.65) * set, slapFar = smooth(wave, -0.55, 0.65) * set
        lead.aim(set, .hoist)
        far.aim(set, .hoist)
        lead.aim(slapLead, .slam)
        far.aim(slapFar, .slam)
        post.set(slapLead, 0.76, 0.36)
        prop.set(slapFar, 0.76, 0.36)
        paws(set, .belly)
        small.lower.x -= 0.4 * max(0, side)
        other.lower.x -= 0.4 * max(0, -side)
        return
      }
      let voice = b.move == .roar || b.move == .growl || b.move == .screech || b.move == .taunt
        || b.move == .supersonic || b.move == .yawn
      let blast = b.move == .fireBlast || b.move == .solarBeam || b.move == .hyperBeam || b.move == .flamethrower
        || b.move == .fireSpin || b.move == .overheat || b.move == .blastBurn
      let first: Float = voice ? 76 : 62
      let dip = beat(a, 3, 24, 28, 46) * wind
      let inhale = beat(a, 24, first - 16, first - 10, first) * wind
      let push = max(beat(a, first - 8, first, voice ? 128 : 206, voice ? 172 : 250), smooth(h, 0, 5)) * wind
      let again = voice ? beat(a, first + 14, first + 21, first + 25, first + 46) * wind : 0
      let kick = beat(a, first - 8, first, first + 3, first + 16) * wind + again + beat(h, 0, 5, 7, 20)
      let hum = sin(a * 0.62) * push
      let land = beat(h, 24, 29, 30, 37)
      step.x -= 0.04 * push
      rear.x += 0.04 * push
      shift += V(0, -0.06 * dip - 0.03 * push - 0.03 * land, -0.09 * inhale + 0.05 * kick)
      turn += V(0.08 * dip - 0.24 * inhale + (voice ? -0.10 : 0.06) * push + 0.08 * kick, 0, 0.004 * hum)
      jaw += 0.30 * inhale + 0.80 * push + 0.24 * kick
      lid = max(lid, 0.6 * dip, 0.30 * push + 0.2 * kick)
      if voice {
        lid *= 1 - 0.5 * push
        both(inhale, .guardUp)
        both(push, .spread)
        paws(push, .fling)
      } else {
        let down = max(inhale, push)
        both(down, .slam)
        post.set(down, 0.72, 0.34, 0.12 * (1 - smooth(a, 34, first - 18)) * (h > 0 ? 0 : 1))
        prop.set(down, 0.72, 0.34, 0.12 * (1 - smooth(a, 34, first - 18)) * (h > 0 ? 0 : 1))
        paws(push, blast ? .brace : .grab)
        turn.x += blast ? 0.08 * push : 0
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      let a = b.age
      if b.missed {
        // Too heavy to leap clear. Plants the far fist and vaults round it.
        let go = beat(a, 48, 82, 98, 138)
        let hop = arc(a, 48, 82) + 0.8 * arc(a, 98, 138)
        travel += V(-0.44 * go, 0.12 * hop, -0.08 * go)
        air = max(air, 0.8 * hop)
        turn += V(-0.08 * go, 0.30 * go, 0.26 * hop)
        shift.y -= 0.06 * beat(a, 78, 84, 88, 98) + 0.05 * beat(a, 134, 138, 140, 145)
        lid = max(lid, 0.4 * hop)
        lead.aim(go, .guardUp)
        far.aim(go, .slam)
        prop.set(beat(a, 44, 56, 108, 132), 0.98, 0.10)
        paws(go, .grab)
        return
      }
      let h = b.impact
      let late = Self.delay(b)
      let t = (h - late) * max(1, 29 / (37 - late))
      let block = smooth(a, 22, 80) * weight * (1 - smooth(t, 0, 4))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      let brace = (b.status ? 0.40 : 0.85) * block
      shift += V(0.004 * sin(a * 0.9) * strain, -0.05 * brace, -0.05 * strain)
      turn += V(0.07 * brace - 0.16 * strain, -0.10 * strain, 0)
      lid = max(lid, 0.40 * brace, 0.80 * strain)
      both(brace, .guardUp)
      paws(max(brace, strain), .clasp)
      if b.status { return }

      // It rings like a struck anvil, tips over its heels, throws both
      // fists down and is dragged back with the knuckles ploughing. Then it
      // shoves itself upright off them.
      let above = b.move == .rockSlide || b.move == .rockTomb || b.move == .fly || b.move == .rockSmash
        || b.move == .pound || b.move == .strength || b.move == .bodySlam || b.move == .stomp
      let live = b.knockout ? 1 : 1 - smooth(h, 29, 37)
      let hit = beat(t, 0, 2, 4, 12) * live
      let wince = beat(t, 0, 2, 9, 17) * live
      let second = b.move == .doubleKick && !b.knockout ? beat(h, 7, 10, 11, 17) : 0
      let slip = b.knockout ? 0 : smooth(t, 0, 10) * (1 - smooth(t, 18, 29))
      let tip = beat(t, 0, 4, 5, 12) * live
      let grab = beat(t, 4, 12, 18, 26) * live
      let shoveUp = beat(t, 16, 20, 21, 28) * live
      let ring = sin(t * 2.4) * beat(t, 0, 1, 2, 12)
      travel.z -= (above ? 0.16 : 0.34) * slip
      travel.x -= 0.05 * slip
      shift += V(0.012 * ring, above ? -0.10 * hit : 0.02 * tip, -0.05 * hit)
      lid = max(lid, wince, second)
      if !b.knockout {
        turn += V(above ? 0.20 * hit : -0.40 * tip, 0.20 * hit + 0.10 * second, 0.14 * tip)
        turn.x += 0.20 * grab - 0.10 * shoveUp
        step.y += 0.09 * tip
        rear.y += 0.04 * tip
        shift.y -= 0.05 * grab
        jaw += 0.5 * tip + 0.4 * second + 0.55 * shoveUp
        both(tip, .spread)
        paws(tip, .fling)
        both(grab, .slam)
        paws(grab, .grab)
        // Marks are kept under the shoulders, so the fists plough with it.
        post.set(grab, 0.76, 0.26 + travel.z, 0)
        prop.set(grab, 0.76, 0.18 + travel.z, 0)
        return
      }
      // Rocks back, saves itself on its fists, shakes there, and the arms go
      // one after the other. It sits down on its own weight and keels back.
      let reel = beat(t, 0, 6, 8, 15)
      let save = beat(t, 7, 12, 20, 27)
      let shake = beat(t, 11, 15, 21, 26)
      let fall = smooth(t, 21, 35)
      let slack = smooth(t, 26, 42)
      let u = max(0, t - 34)
      let rock = sin(u * 0.30) * (1 - smooth(u, 0, 34)) * smooth(t, 32, 36)
      let thud = beat(t, 32, 35, 36, 46)
      travel.z -= 0.24 * smooth(t, 0, 10) + 0.30 * fall - 0.10 * rock
      turn += V(-0.42 * reel + 0.30 * save - 0.96 * fall + 0.14 * rock, 0.18 * smooth(t, 0, 8) + 0.10 * fall,
        0.012 * sin(t * 2.2) * shake + 0.12 * fall + 0.04 * rock)
      shift.y -= 0.05 * save + 0.03 * shake
      ball = smooth(t, 21, 32)
      air = max(air, smooth(t, 23, 33))
      limp = slack
      jaw += 0.5 * reel + 0.3 * shake + 0.40 * thud + 0.46 * slack
      lid = max(lid * (1 - smooth(t, 12, 15) * (1 - smooth(t, 20, 24)) * 0.4), smooth(t, 20, 26))
      both(reel, .spread)
      paws(reel, .fling)
      both(save, .slam)
      paws(save, .grab)
      lead.aim(fall, .limp)
      far.aim(fall, .limp)
      paws(slack, .limp)
      let near = 0.18 - 0.10 * smooth(t, 0, 10)
      post.set(beat(t, 7, 12, 18, 23), 0.76, near)
      prop.set(beat(t, 8, 13, 22, 27), 0.76, near - 0.08)
      // The hands come to rest on the ground beside it.
      post.set(smooth(t, 27, 37), 0.98, -0.36, -0.17)
      prop.set(smooth(t, 31, 42), 0.96, -0.46, -0.17)
    }

    // Beats its chest, then everything up and a bellow.
    mutating func salute(_ t: Float, _ strength: Float, jump: Bool) {
      let load = beat(t, 0, 10, 13, 20) * strength
      let call = beat(t, 22, 31, 42, 60) * strength
      let land = beat(t, 37, 41, 44, 56) * strength
      if jump {
        let rise = beat(t, 12, 24, 29, 41) * strength
        let reach = beat(t, 31, 42, 44, 56) * strength
        let flight = arc(t, 13, 39) * strength
        air = max(air, smooth(flight, 0, 0.4))
        legs = 0.3 * flight
        shift.y += 0.03 * rise - 0.07 * load - 0.08 * land
        turn += V(0.16 * load - 0.24 * rise + 0.18 * land, 0, 0)
        both(load, .slam)
        post.set(load, 0.72, 0.26)
        prop.set(load, 0.72, 0.26)
        both(rise, .hoist)
        paws(rise, .fling)
        both(reach, .slam)
        post.set(reach, 0.72, 0.30)
        prop.set(reach, 0.72, 0.30)
      }
      // Four blows on the chest, the last pair together.
      let on = (jump ? beat(t, 48, 56, 76, 90) : beat(t, 4, 14, 34, 46)) * strength
      let p = t - (jump ? 52 : 10)
      let left = beat(p, 0, 4, 5, 9) + beat(p, 12, 16, 17, 22), right = beat(p, 6, 10, 11, 15) + beat(p, 12, 16, 17, 22)
      lead.aim(on, Fist(0.92, -0.40, 1.92 + 0.44 * left, 0.02, 0.30, 0, 1))
      far.aim(on, Fist(0.92, -0.40, 1.92 + 0.44 * right, 0.02, 0.30, 0, 1))
      turn += V(-0.10 * on, 0.06 * (left - right) * on, 0)
      paws(on, .clasp)
      if !jump {
        let roar = beat(t, 34, 42, 50, 59) * strength
        shift.y -= 0.03 * load
        turn.x -= 0.16 * roar
        both(roar, .hoist)
        paws(roar, .fling)
        jaw += 0.95 * roar
        lid = max(lid, 0.4 * on) * (1 - roar)
      } else {
        jaw += 0.95 * call + 0.25 * on
        lid = max(lid * (1 - call), 0.6 * load, 0.6 * land, 0.45 * on)
      }
    }

    // Out of the ball as a boulder. It hits, unlocks, and gets up on its fists.
    mutating func arrive(_ t: Float) {
      let shut = 1 - smooth(t, 3, 15)
      tuck(shut)
      ball = max(ball, 1 - smooth(t, 2, 16))
      spin -= 2 * .pi * (1 - smooth(t, -16, 1))
      travel.y += 0.10 * arc(t, 1, 9)
      let up = beat(t, 11, 18, 23, 34)
      let roar = beat(t, 26, 34, 40, 54)
      shift.y -= 0.07 * up
      turn.x += 0.22 * up - 0.16 * roar
      turn.z += 0.05 * sin(t * 1.1) * beat(t, 18, 22, 28, 36)
      jaw += 0.8 * roar
      lid = max(lid, 1 - smooth(t, 18, 25)) * (1 - 0.8 * roar)
      both(up, .slam)
      post.set(up, 0.72, 0.30, 0.20 * (1 - smooth(t, 13, 19)))
      prop.set(up, 0.72, 0.26, 0.20 * (1 - smooth(t, 14, 20)))
      both(roar, .hoist)
      paws(max(up, roar), .fling)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 46, joints[0].name == "003_Waist", joints[1].name == "005_Jaw",
      joints[23].name == "038_RArm", joints[44].name == "LLid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var offset = V.zero
    var weight: Float = 1
    var busy = beat(cheer, 0, 9, 78, 96)
    if let b = shot {
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let limit: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 42, limit)
      let end: Float = b.knockout ? 89 : 37
      busy = max(busy, smooth(b.age, 0, 19) * weight * (1 - smooth(b.impact, end - 17, end)))
      if b.contact != nil && b.impact < end - 17 && b.impact > 0 { busy = max(busy, 1 - smooth(b.impact, end - 17, end)) }
      b.apply(&stage, actor: side)
      // Keep the cartridge fade and recall lift. The stage moves lighter
      // actors, so Graveler works over its own contact marks.
      let lift = b.knockout && b.side != side ? 1 - smooth(b.impact, 30, 37) : 1
      let across = dot(stage.position, SIMD2(-0.6, -0.8) * side)
      let forward = dot(stage.position, SIMD2(0.8, -0.6) * side)
      offset = V(across, stage.lift * lift, forward) / max(stage.scale, 0.1)
    }
    var motion = Motion(event.tick, 1 - busy, own ? 0 : 337)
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
        motion.both(0.5, .hoist)
        motion.turn.x -= 0.10
        motion.jaw += 0.3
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
      m.roll(b, stage, offset.x * near * scale, offset.z * scale)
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
    case .defenseCurl, .harden, .bulkUp, .swordsDance, .dragonDance, .howl, .focusEnergy, .rest, .recover,
      .refresh, .amnesia, .substitute, .curse, .calmMind, .meditate, .cosmicPower, .bide:
      if b.move == .bide && b.contact != nil { m.charge(b, weight) } else { m.curl(b, weight) }
    case .protect, .block, .lightScreen, .reflect: m.shield(b, weight)
    case .tackle, .headbutt, .doubleEdge, .strength, .facade, .quickAttack, .outrage, .flameWheel, .spark,
      .steelWing, .wingAttack, .aerialAce, .waterfall, .dive, .fly, .skyAttack, .flail, .bodySlam, .faintAttack,
      .pursuit:
      m.charge(b, weight)
    default:
      if b.ranged || b.status { m.cast(b, weight) } else { m.strike(b, weight) }
    }
  }

  // One world transform laid over a finished limb: shrink about its socket and
  // draw it toward the middle of the hollow stone.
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
    let ball = min(1, max(0, p.ball))
    let air = min(1, max(0, p.air))
    let set = Q(angle: p.whirl * near, axis: y) * turn(p.turn * mirror)
    let body = set * Q(angle: p.spin, axis: x)
    let track = p.travel * V(near, 1, 1)
    // The waist is below the rolling center. Keep its horizontal axis
    // and measure the middle between the top and bottom of the stone.
    var core = j[0].pivot
    let above = j.surface.reach(0...0, from: core, toward: y)
    let below = j.surface.reach(0...0, from: core, toward: -y)
    core.y += (above - below) * 0.5
    var heart = core + V(p.shift.x * near, p.shift.y, p.shift.z)
    let down = ball > 0 ? j.surface.rollingHeight(from: core, down: body.inverse.act(-y)) : 0
    heart.y += ball * (down - heart.y)
    var out = j.map { place(body, $0.pivot, heart + body.act($0.pivot - core)) }

    let gape = 0.62 * min(1.25, max(0, p.jaw))
    out[1] = place(body * Q(angle: gape, axis: x), j[1].pivot, heart + body.act(j[1].pivot - core))
    for i in 44...45 {
      let lead = (near > 0) == (i == 44)
      let shut = min(1, max(-0.30, p.lid + (lead ? p.wink : -p.wink)))
      out[i].columns.3 -= SIMD4(body.act(y) * (shut * 52 / 768), 0)
    }

    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      let lead = (near > 0) == (k == 0)
      arm(
        j, lead ? p.lead : p.far, lead ? p.post : p.prop, 2 + 21 * k, s, body, core, heart, track,
        p, &out)
      paw(j, lead ? p.small : p.other, 11 + 21 * k, s, body, core, heart, p, &out)
      leg(j, lead ? p.step : p.rear, 20 + 21 * k, s, near, body, core, heart, air, p, &out)
    }

    // Metal applies the stage pitch, yaw and shift after skinning. Take them
    // off the whole chain once, so soles and knuckles stay where they were put.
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
    _ j: [RescueJoint], _ c: Fist, _ plant: Plant, _ o: Int, _ s: Float, _ body: Q, _ core: V,
    _ heart: V, _ track: V,
    _ p: Motion, _ out: inout [simd_float4x4]
  ) {
    func aim(_ a: SIMD2<Float>) -> Q { Q(angle: -a.x * s, axis: y) * Q(angle: a.y * s, axis: z) }
    let tuck = min(1, max(0, p.arms))
    let reach = V(s, 0, 0)
    let root = heart + body.act(j[o].pivot - core)
    var first = body * aim(c.upper), second = body * aim(c.lower)
    var hand = second * aim(c.wrist)
    let hold = min(1, max(0, plant.hold)) * (1 - tuck)
    let a = simd_length(j[o + 1].pivot - j[o].pivot), b = simd_length(j[o + 2].pivot - j[o + 1].pivot)
    if hold > 0.001 {
      // Knuckles down: fold the arm between a moving shoulder and a still mark.
      let mark = V(s * plant.out, 0.300 + plant.up, plant.ahead) - track
      let line = mark - root
      let far = min(a + b - 0.004, max(0.16, simd_length(line)))
      let way = simd_normalize(line)
      let along = (a * a - b * b + far * far) / (2 * far)
      let out0 = sqrt(max(0, a * a - along * along))
      var pole = V(0.86 * s, 0.10, -0.52)
      pole = simd_normalize(pole - way * dot(pole, way))
      let bent = way * along + pole * out0
      let post = Q(from: simd_normalize(first.act(reach)), to: simd_normalize(bent)) * first
      let fore = Q(from: simd_normalize(second.act(reach)), to: simd_normalize(way * far - bent)) * second
      first = simd_slerp(first, post, hold)
      second = simd_slerp(second, fore, hold)
      // The fist stands on its first knuckles, back of the hand forward.
      let stand = Q(angle: -0.35 * s, axis: y) * Q(angle: (-1.52 + 1.44 * p.limp) * s, axis: z)
      hand = simd_slerp(hand, stand, hold)
    }
    let elbow = root + first.act(reach * a)
    let wrist = elbow + second.act(reach * b)
    out[o] = place(first, j[o].pivot, root)
    out[o + 1] = place(second, j[o + 1].pivot, elbow)
    out[o + 2] = place(hand, j[o + 2].pivot, wrist)
    let curl = min(1, max(0, max(c.grip, hold * (1 - p.limp))))
    for (i, bend, tip) in [(3, Float(-1.30), Float(-1.25)), (5, -1.22, -1.20), (7, 0.55, 0.85)] {
      let base = hand * Q(angle: (i == 7 ? -0.55 * curl * s : 0), axis: y) * Q(angle: bend * curl * s, axis: z)
      let at = wrist + hand.act(j[o + i].pivot - j[o + 2].pivot)
      out[o + i] = place(base, j[o + i].pivot, at)
      out[o + i + 1] = place(base * Q(angle: tip * curl * s, axis: z), j[o + i + 1].pivot,
        at + base.act(j[o + i + 1].pivot - j[o + i].pivot))
    }
    draw(&out, o...(o + 8), root, body.act(V(-0.13 * s, 0, 0.02)) * tuck, 1 - 0.42 * smooth(tuck, 0.15, 0.85))
  }

  private static func paw(
    _ j: [RescueJoint], _ c: Paw, _ o: Int, _ s: Float, _ body: Q, _ core: V, _ heart: V,
    _ p: Motion,
    _ out: inout [simd_float4x4]
  ) {
    func aim(_ a: SIMD2<Float>) -> Q { Q(angle: -a.x * s, axis: y) * Q(angle: -a.y, axis: x) }
    let tuck = min(1, max(0, p.paws))
    let first = body * aim(c.upper), second = body * aim(c.lower)
    let hand = second * Q(angle: -c.wrist, axis: x)
    let root = heart + body.act(j[o].pivot - core)
    let elbow = root + first.act(j[o + 1].pivot - j[o].pivot)
    let wrist = elbow + second.act(j[o + 2].pivot - j[o + 1].pivot)
    out[o] = place(first, j[o].pivot, root)
    out[o + 1] = place(second, j[o + 1].pivot, elbow)
    out[o + 2] = place(hand, j[o + 2].pivot, wrist)
    let curl = min(1, max(0, c.grip))
    for i in [3, 5, 7] {
      // Two fingers fold across the palm and the thumb comes down over them.
      let bend = i == 7 ? Q(angle: 0.70 * curl, axis: x) : Q(angle: -0.95 * curl * s, axis: y)
      let tip = i == 7 ? Q(angle: 0.60 * curl, axis: x) : Q(angle: -0.90 * curl * s, axis: y)
      let at = wrist + hand.act(j[o + i].pivot - j[o + 2].pivot)
      let base = hand * bend
      out[o + i] = place(base, j[o + i].pivot, at)
      out[o + i + 1] = place(base * tip, j[o + i + 1].pivot, at + base.act(j[o + i + 1].pivot - j[o + i].pivot))
    }
    draw(&out, o...(o + 8), root, body.act(V(-0.20 * s, 0.02, -0.30)) * tuck, 1 - 0.55 * smooth(tuck, 0.15, 0.85))
  }

  // A stub of one link. The sole stays flat on its mark and the shin between
  // it and the moving hip is squashed or drawn out like clay.
  private static func leg(
    _ j: [RescueJoint], _ step: V, _ o: Int, _ s: Float, _ near: Float, _ body: Q, _ core: V,
    _ heart: V, _ air: Float,
    _ p: Motion, _ out: inout [simd_float4x4]
  ) {
    let thigh = j[o].pivot, ankle = j[o + 1].pivot
    let tuck = min(1, max(0, p.legs))
    let hip = heart + body.act(thigh - core)
    // A lifted heel peels first and the toes hang.
    let peel = 0.42 * smooth(step.y, 0.01, 0.12)
    let mark = V(ankle.x + step.x * near, ankle.y + step.y + 0.05 * peel, ankle.z + step.z)
    let droop = hip + body.act(ankle - thigh + V(0, -0.015, 0.03))
    var foot = mark + air * (droop - mark)
    let sole = simd_slerp(Q(angle: peel, axis: x), body * Q(angle: 0.34, axis: x), air)
    // Hanging toes fold up under the stone sooner than reach into the ground.
    let low = min(sole.act(V(0, -0.088, 0.30)).y, sole.act(V(0, -0.088, -0.08)).y)
    foot.y += air * (1 - tuck) * min(0.16, max(0, -(foot.y + low + p.travel.y)))
    let line = foot - hip
    let bone = ankle - thigh
    let stretch = min(1.9, max(0.35, simd_length(line) / simd_length(bone)))
    let shin = Q(from: simd_normalize(body.act(bone)), to: simd_normalize(line)) * body
    let axis = simd_normalize(bone)
    let k = stretch - 1
    let long = simd_float4x4(
      SIMD4(x + axis * (k * axis.x), 0), SIMD4(y + axis * (k * axis.y), 0), SIMD4(z + axis * (k * axis.z), 0),
      SIMD4(0, 0, 0, 1))
    var m = simd_float4x4(shin) * long
    let pivot = m * SIMD4(thigh, 0)
    m.columns.3 = SIMD4(hip - V(pivot.x, pivot.y, pivot.z), 1)
    out[o] = m
    out[o + 1] = place(sole, ankle, foot)
    let curl = 0.30 * max(air, 1.4 * peel) * (1 - tuck)
    out[o + 2] = place(sole * Q(angle: curl - 0.9 * peel * (1 - air), axis: x), j[o + 2].pivot,
      foot + sole.act(j[o + 2].pivot - ankle))
    draw(&out, o...(o + 2), hip, body.act(V(-0.06 * s, 0.30, 0.02)) * tuck, 1 - 0.45 * smooth(tuck, 0.15, 0.85))
  }
}
