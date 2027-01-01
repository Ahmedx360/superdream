import simd

// Regular 385 (BPEE 409), 60 joints from skin385. Jirachi never stands. It
// hangs like a paper star on a thread, half asleep, and wakes up all at once.
// Acting happens in the battle lane: +Z toward the opponent, "lead" is the
// arm on the camera side. Ribbons and wish tags are not posed. They follow
// where the body has just been, so every turn and stop runs out through them.
enum JirachiRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  // The balance point behind the seal, and where it floats at rest.
  private static let heart = V(0, 0.250, 0.377)
  private static let perch = V(0, 0.560, 0)
  // Marks stand 2.6 apart. Leave the opponent its own half width.
  private static let gap: Float = 2.6 - 0.40
  // Ticks between the body and each link of a ribbon or a tag.
  private static let step: Float = 3
  private static let past = 7

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }

  private static func beat(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private static func hold(_ w: Float) -> Float { min(1, max(0, w)) }

  // Shoulder: elevation from the horizontal and sweep to the front. Bend
  // folds the elbow forward, up lifts the forearm, palm turns the hand.
  private struct Arm {
    var lift, sweep, bend, up: Float

    init(_ lift: Float, _ sweep: Float, _ bend: Float, _ up: Float) {
      self.lift = lift
      self.sweep = sweep
      self.bend = bend
      self.up = up
    }

    mutating func aim(_ w: Float, _ g: Arm) {
      let w = hold(w)
      lift += w * (g.lift - lift)
      sweep += w * (g.sweep - sweep)
      bend += w * (g.bend - bend)
      up += w * (g.up - up)
    }

    static let ease = Arm(-0.62, 0.30, 0.42, 0.10)
    static let limp = Arm(-1.02, 0.12, 0.16, -0.10)
    static let wide = Arm(0.34, -0.08, 0.10, 0.22)
    static let sky = Arm(0.86, 0.24, 0.12, 0.30)
    static let clasp = Arm(-0.46, 0.86, 1.12, 0.36)
    static let push = Arm(0.02, 1.26, 0.10, 0.12)
    static let back = Arm(-0.42, -0.92, -0.10, -0.10)
    static let cocked = Arm(0.92, -0.26, 0.30, 0.42)
    static let swat = Arm(-0.30, 1.30, 0.22, -0.30)
    static let wave = Arm(0.30, 0.80, 0.10, 0.70)
    static let guarding = Arm(0.10, 1.02, 0.92, 0.50)
  }

  private enum Eyes: Int { case rest, focus, narrow, happy, closed, worried, wince }
  private enum Mouth: Int { case smile, oh, talk, frown, laugh }

  private struct Motion {
    var travel = V.zero              // lane space, x toward the camera
    var body = V(0.05, 0, 0)         // the whole star against the horizon
    var spin: Float = 0              // about its own long axis
    var roll: Float = 0              // about the lane
    var waist = V.zero
    var head = V(-0.12, 0, 0)
    var crest = SIMD2<Float>(0, 0)   // forward, toward the camera
    var points = SIMD2<Float>(0, 0)  // side points of the star, lead and far
    var lead = Arm.ease, far = Arm.ease
    var kick = SIMD2<Float>(0.10, -0.06)
    var stretch: Float = 0           // along the long axis, keeps its volume
    var eyes = Eyes.rest, mouth = Mouth.smile
    var seal: Float = 0              // third eye: 0 asleep, 1 open
    var fan: Float = 0               // ribbons spread out like two wings
    var stream: Float = 0            // ribbons run out behind the feet
    var wrap: Float = 0              // ribbons wound round it like a cocoon
    var loft: Float = 0              // tags and ribbons lose their weight
    var fallen: Float = 0
    var free: Float = 0              // allowed through the turf

    mutating func arms(_ w: Float, _ pose: Arm) {
      lead.aim(w, pose)
      far.aim(w, pose)
    }

    mutating func look(_ e: Eyes, _ w: Float) { if w > 0.5 { eyes = e } }
    mutating func say(_ m: Mouth, _ w: Float) { if w > 0.5 { mouth = m } }

    // -------------------------------------------------------------- idle
    // Eighteen seconds. It rises and settles like a balloon that has lost a
    // little gas, nods off, catches itself, laughs at nothing, and once
    // comes over to have a look at whoever is standing there.
    mutating func idle(_ f: Float, _ quiet: Float) {
      let marks: [Float] = [0, 131, 292, 415, 556, 742, 903, 1080]
      var rise: Float = 0, puff: Float = 0
      for (a, b) in zip(marks, marks.dropFirst()) where f >= a && f < b {
        let u = (f - a) / (b - a), size = (b - a) / 160
        rise = (smooth(u, 0, 0.36) - smooth(u, 0.40, 1)) * size
        puff = beat(u, 0, 0.12, 0.18, 0.44) * size
      }
      rise *= quiet
      puff *= quiet
      let sway = (smooth(f, 40, 230) - smooth(f, 300, 520) - smooth(f, 610, 760) + smooth(f, 820, 1060)) * quiet
      travel += V(0.055 * sway, 0.062 * rise, 0)
      body.z -= 0.05 * sway
      body.x -= 0.05 * puff
      kick += SIMD2(0.16, 0.10) * puff
      arms(0.16 * puff, .wide)
      points += SIMD2(repeating: 0.07 * puff - 0.035 * rise)

      // The lids go first, then the head, then the height. A jolt.
      let nod = beat(f, 300, 398, 404, 411) * quiet
      let jolt = beat(f, 403, 409, 413, 438) * quiet
      let shake = beat(f, 424, 430, 446, 462) * quiet
      head += V(0.32 * nod - 0.22 * jolt, 0.10 * nod, 0.15 * nod)
      body.x += 0.10 * nod
      travel.y += 0.075 * jolt - 0.085 * nod
      crest.x += 0.20 * nod - 0.16 * jolt
      arms(0.8 * nod, .limp)
      arms(0.8 * jolt, .wide)
      kick += SIMD2(-0.20, 0.34) * jolt
      points += SIMD2(repeating: -0.10 * nod + 0.16 * jolt)
      look(.narrow, beat(f, 284, 296, 336, 338) * quiet)
      look(.closed, beat(f, 336, 338, 402, 404) * quiet)
      say(.oh, beat(f, 401, 404, 424, 428) * quiet)
      head.y += 0.26 * sin((f - 424) * 0.42) * shake
      look(.closed, beat(f, 428, 431, 444, 448) * quiet)

      // A whole turn for the joy of it. The ribbons arrive late.
      let load = beat(f, 588, 604, 607, 616) * quiet
      let joy = beat(f, 600, 616, 664, 690) * quiet
      spin += (-0.36 * load + 2 * .pi * smooth(f, 606, 662) * (f < 700 ? 1 : 0)) * quiet
      travel.y += -0.05 * load + 0.13 * beat(f, 604, 628, 640, 676) * quiet
      arms(joy, .wide)
      head.z += 0.16 * joy
      kick += SIMD2(0.35, -0.25) * joy
      look(.happy, joy)
      say(.laugh, joy)

      // Over to the opponent, head on one side, and a small wave.
      let near = beat(f, 798, 846, 900, 962) * quiet
      travel += V(0, 0.02, 0.20) * near
      body.x += 0.16 * near
      head += V(-0.05, 0, 0.24) * beat(f, 820, 850, 894, 930) * quiet
      far.aim(0.6 * near, .back)
      let hello = beat(f, 838, 854, 888, 908) * quiet
      lead.aim(hello, .wave)
      lead.up += 0.30 * sin((f - 850) * 0.36) * hello
      say(.talk, hello)
      kick += SIMD2(0.20 * sin(f * 0.17), 0.20 * sin(f * 0.17 + 2.2)) * near

      if quiet > 0.6 {
        for at in [58, 70, 196, 512, 548, 748, 878, 1010] as [Float] where f >= at && f < at + 7 {
          eyes = f < at + 1.5 || f >= at + 5.5 ? .narrow : .closed
        }
      }
    }

    // ----------------------------------------------------------- strikes
    // Display contact follows the HP write by a move-specific interval.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .headbutt, .rockSlide, .armThrust, .spark, .furyCutter: return 6
      case .facade, .focusPunch, .lowKick, .dig, .poisonSting, .pursuit: return 7
      case .rockSmash, .bide: return 8
      case .fireBlast, .strength: return 5
      case .bite, .peck, .earthquake, .thunderShock: return 4
      case .magnitude: return 11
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

    // Ticks since it arrived, and how much of the last dash is behind it.
    // It lands on the spark, but never in less than four ticks.
    static func clock(_ b: BattleBeat, from: Float = 74) -> (t: Float, snap: Float, dash: Float) {
      if b.missed { return (b.age - 92, smooth(b.age, from, 92), 92 - from) }
      guard let c = b.contact else { return (-99, 0, 4) }
      let at = max(4, delay(b) + c - b.impact)
      return ((c - at) * max(1, 28 / max(1, 37 - at)), smooth(c, 0, at), at)
    }

    enum Weapon { case comet, swat, lash }

    // It sets out while the cartridge is still counting, waits just out of
    // reach, and covers the last stretch inside the ticks before the spark.
    mutating func strike(_ b: BattleBeat, _ weight: Float, _ weapon: Weapon) {
      let a = b.performanceAge, miss = b.missed, (t, snap, dash) = Self.clock(b)
      let wait = weight * (1 - snap)
      let home = miss ? 1 - weight : smooth(t, 6, 27)
      let drive = snap * (1 - home)
      let shock = miss ? 0 : beat(t, 0, 1.5, 3, 9)
      let after = miss ? beat(b.age, 96, 110, 118, 138) : beat(t, 4, 11, 16, 28)
      let wake = beat(a, 3, 14, 24, 40) * wait
      let coil = beat(a, 26, 58, 84, 112) * wait
      let near = smooth(a, 92, 172) * wait
      look(.focus, max(smooth(a, 14, 22) * weight * (1 - snap), drive))
      travel.y += 0.05 * wake
      head.x -= 0.10 * wake
      points += SIMD2(repeating: 0.10 * wake)
      say(.oh, wake)

      switch weapon {
      case .comet:
        // A shooting star. It curls up, tips over on to its crest and goes.
        // Three turns on the way in, tags and ribbons drawn out behind.
        let reach = gap - 0.74
        travel += V(0.05, 0.17, -0.30) * coil
        body.x -= 0.34 * coil
        head.x += 0.26 * coil
        arms(coil, .clasp)
        kick += SIMD2(-0.55, -0.70) * coil
        travel += V(0.10, 0.26, 0.42 * reach) * near
        let nose = max(near, drive)
        body.x += (1.02 * near + 1.36 * drive) - 0.05 * nose
        head.x -= 0.16 * nose
        arms(nose, .back)
        kick += SIMD2(0.55, 0.42) * nose
        stream = nose
        let u = smooth(a, 104, 176)
        spin += 2 * .pi * u * wait + 4 * .pi * snap * (t <= 0 ? 1 : 0)
        travel += V(0, 0.07, reach) * drive
        travel.y += 0.22 * arc(snap, 0, 1) * (t <= 0 ? 1 : 0)
        stretch += 0.16 * drive * (1 - smooth(t, 0, 2)) - 0.24 * shock
        crest.x -= 0.34 * shock
        points -= SIMD2(repeating: 0.34 * nose)
        points += SIMD2(repeating: 0.50 * shock)
        // It bounces off its own head, tumbles once and is a little dizzy.
        if !miss {
          let tumble = smooth(t, 3, 25)
          body.x -= 2 * .pi * tumble * (t < 26 ? 1 : 0)
          travel.y += 0.52 * arc(t, 2, 27)
          look(.wince, beat(t, 0, 0.5, 13, 14))
          head.z += 0.18 * sin(t * 0.7) * beat(t, 17, 22, 26, 36)
          stream *= 1 - smooth(t, 3, 9)
        }
      case .swat:
        // Its arms are the length of its smile, so it goes right up to you.
        let reach = gap - 0.36
        travel += V(0.04, 0.10, -0.16) * coil
        body.x -= 0.10 * coil
        lead.aim(coil, .cocked)
        far.aim(0.7 * coil, .back)
        waist.y += 0.40 * coil
        let hang = 1 - smooth(t, 6, 17)
        travel += V(0.05, 0.22, 0.50 * reach) * near
        lead.aim(near, .cocked)
        far.aim(near, .wide)
        waist.y += 0.46 * near
        head.y -= 0.36 * near
        kick += SIMD2(0.45 * sin(a * 0.21), -0.45 * sin(a * 0.21)) * near
        travel += V(0, 0.10, reach) * drive
        travel.y += 0.16 * arc(snap, 0, 1) * (t <= 0 ? 1 : 0)
        let sweep = smooth(t, -3, 1.5)
        lead.aim(snap * hang * (1 - sweep), .cocked)
        lead.aim(snap * hang * sweep, .swat)
        far.aim(snap * hang, .back)
        waist.y += (0.46 - 0.98 * sweep) * snap * hang
        body.x += 0.30 * snap * hang
        head.x -= 0.14 * snap * hang
        head.y -= (0.36 - 0.62 * sweep) * snap * hang
        points.x += 0.46 * snap * hang + 0.20 * shock
        body.z -= 0.24 * snap * hang
        say(.frown, drive)
        travel.y += 0.20 * arc(t, 7, 27) * snap
        arms(0.7 * after, .wide)
        body.x -= 0.18 * after
      case .lash:
        // One turn on its toes. The ribbons do the cutting.
        let reach = gap - 0.98
        travel += V(0.04, 0.05, -0.12) * coil
        spin -= 0.95 * coil
        arms(coil, .clasp)
        let ready = near
        travel += V(0.10, 0.12, 0.50 * reach) * ready
        spin -= 1.25 * ready
        arms(ready, .clasp)
        fan = max(fan, 0.8 * ready)
        travel += V(0, 0.06, reach) * drive
        // Back to the target exactly on the spark, face forward soon after.
        let whirl = snap * (t < 40 ? 1 : 0)
        let sweep = miss ? smooth(b.age, 74, 126) : 0.64 * smooth(t, -dash, 0.5) + 0.36 * smooth(t, 0, 20)
        spin += whirl * (-1.25 * (1 - smooth(sweep, 0, 0.3)) + 2 * .pi * sweep * (sweep < 1 ? 1 : 0))
        fan = max(fan, snap * (1 - smooth(t, 10, 22)))
        arms(snap * (1 - smooth(t, 14, 26)), .wide)
        body.x += 0.12 * drive
        body.z += 0.16 * beat(t, -4, 0, 6, 18) * snap
        travel.y += 0.10 * arc(t, 4, 27) * snap
        kick += SIMD2(0.4, -0.3) * drive
      }
      if miss {
        // It was sure that would work.
        look(.rest, after)
        say(.oh, after)
        head.y += 0.45 * after
        arms(0.7 * after, .wide)
      }
    }

    // Fly, Sky Attack, Body Slam and Stomp. Straight up out of the frame's
    // middle, a pause on the thread, and down with all twelve kilos.
    mutating func plummet(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, miss = b.missed, (t, snap, _) = Self.clock(b, from: 72)
      let wait = weight * (1 - snap)
      let dive = b.move == .fly || b.move == .skyAttack
      let reach: Float = dive ? gap - 0.42 : gap - 0.10
      let crouch = beat(a, 4, 22, 28, 40) * wait
      let up = smooth(a, 28, 74) * wait
      let hang = smooth(a, 84, 150) * wait
      let home = miss ? 1 - weight : smooth(t, 8, 30)
      let drive = snap * (1 - home)
      let shock = miss ? 0 : beat(t, 0, 1.5, 3, 11)
      travel.y -= 0.16 * crouch
      stretch -= 0.12 * crouch
      arms(crouch, .limp)
      travel += V(0, 1.02, 0.12) * up + V(0, 0.05, 0.44 * reach) * hang
      stretch += 0.14 * beat(a, 30, 46, 60, 80) * wait
      arms(up, .sky)
      spin += 2 * .pi * smooth(a, 34, 92) * wait
      stream = max(stream, beat(a, 28, 40, 70, 96) * wait)
      arms(hang, .wide)
      body.x += 0.30 * hang
      look(.focus, max(up, drive))
      travel += V(0, dive ? 0.34 : 0.40, reach) * drive
      let fall = arc(snap, 0, 1) * (t <= 0 ? 1 : 0)
      travel.y += 0.50 * fall
      stream = max(stream, 0.9 * snap * (1 - smooth(t, 0, 6)))
      if dive {
        body.x += 2.30 * drive * (1 - smooth(t, 6, 24))
        arms(drive, .back)
        spin += 2 * .pi * snap * (t <= 0 ? 1 : 0)
      } else {
        // Seat first, arms up, eyes shut.
        body.x -= 0.62 * drive
        arms(drive, .sky)
        kick += SIMD2(1.0, 0.9) * drive
      }
      stretch -= 0.26 * shock
      points += SIMD2(repeating: 0.45 * shock + 0.25 * fall)
      look(.wince, shock)
      travel.y += 0.44 * arc(t, 3, 30) * snap
      arms(0.6 * beat(t, 6, 14, 20, 32) * snap, .wide)
    }

    // The shared stage hides it under the ground for Dig and Dive.
    mutating func plunge(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, h = b.impact
      let wind = weight * (1 - smooth(h, 0, 3))
      let hop = beat(a, 2, 14, 16, 28) * wind
      let dive = smooth(a, 18, 40) * wind
      let clear = beat(h, 0, 5, 12, 27), ease = beat(h, 10, 20, 24, 36)
      travel.y += 0.24 * hop
      arms(hop, .sky)
      body.x += 2.9 * dive
      arms(dive, .sky)
      stream = max(dive, clear)
      spin += 4 * .pi * smooth(a, 22, 58) * (a < 60 ? 1 : 0) * wind
      travel += V(0, 0.20, gap - 0.62) * clear
      body.x -= 0.30 * clear
      arms(clear, .sky)
      arms(0.6 * ease, .wide)
      look(.focus, max(dive, clear))
      free = max(dive, 1 - smooth(h, 3, 9)) * (h > 9 ? 0 : 1)
    }

    // Rollout and Rapid Spin: a top, with its ribbons for a string.
    mutating func top(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, h = b.impact, (t, snap, _) = Self.clock(b)
      let wait = weight * (1 - snap), home = b.missed ? 1 - weight : smooth(t, 7, 30)
      let reach = gap - 0.50
      let whirl = max(smooth(a, 24, 70) * wait, snap * (1 - home))
      let near = smooth(a, 96, 172) * wait
      let clock = min(a, 200) + max(0, h)
      let turns = (0.5 * clock * clock / 200 * 0.42).truncatingRemainder(dividingBy: 2 * .pi)
      spin += turns * (whirl > 0.02 ? 1 : 0) * smooth(whirl, 0, 0.35)
      arms(whirl, .wide)
      fan = max(fan, whirl)
      kick += SIMD2(0.12, 0.12) * whirl
      body += V(0.12 * sin(clock * 0.11), 0, 0.12 * cos(clock * 0.11)) * whirl
      travel += V(0.16 * sin(a * 0.05), 0.02, 0.50 * reach) * near
      travel += V(0, 0.04, reach) * snap * (1 - home)
      travel.y += 0.26 * arc(t, 3, 30) * snap
      look(.closed, whirl)
      let dizzy = beat(t, 20, 26, 31, 37) * snap
      look(.wince, dizzy)
      head += V(0.10 * cos(t * 0.5), 0, 0.22 * sin(t * 0.5)) * dizzy
    }

    // Earthquake and the falling rocks: two very small feet, stamped flat.
    mutating func stamp(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, h = b.missed ? -1 : b.impact
      let slide = b.move == .rockSlide, quake = b.move == .earthquake
      let mark: Float = slide ? 46 : quake ? 54 : 84, at: Float = slide ? 6 : quake ? 4 : 11
      let hit = smooth(h, at - 4, at), wait = weight * (1 - hit)
      let rise = beat(a, 6, mark - 14, mark - 6, mark) * wait
      let down = beat(a, mark - 5, mark, mark + 12, mark + 32) * wait
      let again = smooth(a, mark + 28, mark + 64) * wait
      let blow = hit * (1 - smooth(h, at + 8, at + 26))
      let up = max(rise, again), foot = max(down, blow)
      let ring = beat(h, at - 1, at + 1, at + 3, at + 16) + beat(a, mark - 1, mark + 1, mark + 3, mark + 18) * wait
      travel.y += 0.36 * up
      arms(up, .sky)
      kick += SIMD2(-0.75, -0.75) * up
      body.x -= 0.10 * up
      // Rest height minus the bind height of the balance point: feet on grass.
      travel.y += (heart.y - perch.y + 0.004 - travel.y) * foot
      body.x += (0 - body.x) * foot
      kick += (SIMD2(0, 0) - kick) * foot
      arms(foot, Arm(-0.86, -0.10, 0.06, 0.20))
      stretch -= 0.17 * ring
      points += SIMD2(repeating: 0.24 * up - 0.36 * ring)
      head.x += 0.16 * ring
      look(.focus, max(up, foot))
      look(.closed, ring)
      say(.frown, foot)
    }

    // ----------------------------------------------------------- casting
    enum Voice { case wish, ray, call }

    mutating func cast(_ b: BattleBeat, _ weight: Float, _ voice: Voice) {
      let a = b.performanceAge, h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 9, 27))
      let first: Float = voice == .call ? 72 : 64
      let fill = beat(a, 4, first - 24, first - 10, first) * wind
      let tail = b.status ? smooth(a, 150, 191) : 0
      let push = max(smooth(a, first - 6, first + 3) * (1 - tail) * wind, beat(h, 0, 4, 10, 25))
      let kickback = beat(a, first - 3, first + 2, first + 5, first + 26) * wind + beat(h, 0, 3, 6, 18)
      switch voice {
      case .wish:
        // Hands together, eyes shut, and the other eye wakes instead. Then
        // everything that hangs from it forgets to fall.
        travel += V(0, -0.05, -0.05) * fill
        head.x += 0.34 * fill
        body.x += 0.06 * fill
        arms(fill, .clasp)
        kick += SIMD2(-0.20, -0.20) * fill
        points -= SIMD2(repeating: 0.16 * fill)
        look(.closed, fill)
        seal = max(0.5 * smooth(a, 34, 40) * wind, push)
        travel += V(0, 0.17, 0.06) * push + V(0, 0, -0.10) * kickback
        body.x -= 0.17 * push + 0.08 * kickback
        head.x -= 0.10 * push
        arms(push, .wide)
        lead.aim(0.75 * beat(h, 0, 3, 9, 22), .push)
        far.aim(0.75 * beat(h, 0, 3, 9, 22), .push)
        points += SIMD2(repeating: 0.20 * push)
        loft = push
        fan = max(fan, 0.62 * push)
        look(.focus, push)
        let hum = push * (sin(a * 0.19) + 0.5 * sin(a * 0.31 + 0.7))
        travel.y += 0.016 * hum
        lead.lift += 0.05 * hum
        far.lift += 0.05 * push * sin(a * 0.19 + 0.9)
      case .ray:
        // Both sleeves at the target. There is nothing to brace against, so
        // the push slides it backwards.
        travel += V(0, 0.04, -0.12) * fill
        body.x -= 0.20 * fill
        head.x += 0.12 * fill
        arms(fill, .clasp)
        lead.aim(0.4 * fill, .back)
        look(.focus, max(fill, push))
        let strain = push * (0.6 * sin(a * 0.43) + 0.4 * sin(a * 0.71 + 1))
        arms(push, .push)
        lead.up += 0.03 * strain
        far.up -= 0.03 * strain
        body.x += 0.24 * push - 0.12 * kickback
        head.x -= 0.20 * push
        travel += V(0, 0.03, 0.10) * push + V(0, 0.03, -0.17) * kickback
        kick += SIMD2(0.62, 0.44) * push
        points -= SIMD2(repeating: 0.14 * push + 0.10 * kickback)
        crest.x -= 0.12 * push
        stream = max(stream, 0.45 * push)
        seal = 0.5 * smooth(push, 0.4, 0.6)
        say(.oh, push)
      case .call:
        // A big breath, up on tiptoe in the air, and out with it.
        let second = beat(a, first + 23, first + 28, first + 33, first + 50) * wind
        travel.y += 0.10 * fill
        body.x -= 0.20 * fill
        head.x -= 0.10 * fill
        stretch += 0.07 * fill
        arms(fill, .back)
        look(.closed, fill)
        travel += V(0, 0, 0.12) * push
        body.x += 0.20 * push + 0.06 * second
        head.x -= 0.24 * push
        arms(push, .wide)
        let trill = sin(a * 0.9) * push
        head.z += 0.022 * trill + 0.09 * (second - kickback) * push
        points += SIMD2(repeating: 0.16 * (kickback + second) * push)
        kick += SIMD2(0.40, 0.55) * push
        stretch -= 0.05 * (kickback + second) * push
        look(.focus, push)
        say(.laugh, push)
      }
    }

    // Weather, Cosmic Power, the calm ones: a slow turn on the thread with
    // the arms open and all three eyes on the sky.
    mutating func commune(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, end = b.statusDuration
      let bow = beat(a, 4, 26, 34, 54) * weight
      let rise = beat(a, 34, 78, end - 80, end - 30) * weight
      let open = beat(a, 66, 90, end - 88, end - 42) * weight
      head.x += 0.36 * bow
      travel.y -= 0.06 * bow
      arms(bow, .clasp)
      look(.closed, bow)
      travel.y += 0.30 * rise
      body.x -= 0.16 * rise
      head.x -= 0.30 * rise
      arms(rise, .clasp)
      arms(open, .sky)
      let u = min(1, max(0, (a - 48) / max(1, end - 96)))
      spin += 2 * .pi * u * u * (3 - 2 * u) * (u < 1 ? 1 : 0) * smooth(weight, 0, 0.5)
      loft = open
      fan = max(fan, 0.75 * open)
      points += SIMD2(repeating: 0.18 * open)
      kick += SIMD2(0.24, -0.20) * rise
      seal = max(0.5 * smooth(a, 48, 56) * (1 - smooth(a, end - 42, end - 34)), open) * hold(weight * 3)
      look(b.move == .calmMind || b.move == .meditate || b.move == .amnesia ? .closed : .rest, open)
      say(.talk, open)
    }

    mutating func pose(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, end = b.statusDuration
      switch b.move {
      case .protect, .harden, .defenseCurl, .block, .reflect, .lightScreen, .substitute, .rest, .refresh:
        // A thousand years of practice. The ribbons go round, and it is shut.
        let sleep = b.move == .rest
        let gather = beat(a, 4, 18, 22, 36) * weight
        let shut = beat(a, 20, 58, end - (sleep ? 50 : 58), end - 18) * weight
        travel.y += 0.09 * gather
        arms(gather, .wide)
        wrap = shut
        arms(shut, .clasp)
        kick += SIMD2(-0.40, -0.44) * shut
        head.x += (sleep ? 0.40 : 0.24) * shut
        body.x += (0 - body.x) * shut
        travel.y -= (sleep ? 0.13 : 0.02) * shut
        points -= SIMD2(repeating: 0.24 * shut)
        crest.x += 0.16 * shut
        spin += 2 * .pi * smooth(a, 22, 66) * (a < 70 ? 1 : 0) * weight
        look(.closed, shut)
        let snore = sin(max(0, a - 70) * 0.062) * shut
        if sleep {
          head.x += 0.05 * snore
          travel.y += 0.022 * snore
          points += SIMD2(repeating: 0.04 * snore)
        } else {
          let brace = beat(a, 62, 68, 74, 98) * weight
          stretch -= 0.06 * brace
          travel.z -= 0.07 * brace
        }
        // Out of the cocoon with a start.
        let pop = beat(a, end - 40, end - 28, end - 20, end - 2) * weight
        arms(pop, .wide)
        look(.happy, pop)
      case .yawn, .hypnosis:
        // It does not have to pretend.
        let gape = beat(a, 24, 52, 92, 122) * weight
        let droop = beat(a, 104, 140, end - 50, end - 12) * weight
        body.x -= 0.20 * gape
        head += V(-0.30 * gape + 0.30 * droop, 0, 0.12 * gape)
        lead.aim(gape, .clasp)
        far.aim(gape, .sky)
        stretch += 0.05 * gape
        kick += SIMD2(-0.40, 0.30) * gape
        look(.closed, gape)
        say(.oh, gape)
        look(.narrow, droop)
        travel.y -= 0.07 * droop
        arms(droop, .limp)
      case .attract, .taunt, .leer, .confuseRay, .focusEnergy:
        // Comes close, tips its head over and holds your eye. For a taunt
        // it turns its back and pats the air.
        let sweet = b.move == .attract || b.move == .taunt
        let close = beat(a, 12, 50, end - 66, end - 20) * weight
        let wink = beat(a, 74, 80, 112, 122) * weight
        travel += V(0.05, 0.04, 0.30) * close
        body.x += 0.20 * close
        head += V(-0.10, 0, 0.32) * close
        head.z -= 0.52 * smooth(a, 70, 84) * close
        arms(close, sweet ? .back : .wide)
        lead.aim(wink, .wave)
        kick += SIMD2(0.5 * sin(a * 0.16), -0.5 * sin(a * 0.16)) * close
        look(sweet ? .happy : .focus, close)
        say(sweet ? .laugh : .smile, wink)
        if !sweet { seal = max(seal, wink) }
      case .swordsDance, .dragonDance, .bulkUp, .curse:
        // Two turns, faster and faster, ribbons flat out, then a stop.
        let load = beat(a, 4, 24, 28, 42) * weight
        let whirl = beat(a, 30, 48, 120, 140) * weight
        let show = beat(a, 126, 138, end - 60, end - 20) * weight
        spin -= 0.8 * load
        travel.y += -0.08 * load + 0.24 * whirl
        arms(load, .clasp)
        arms(whirl, .wide)
        let u = min(1, max(0, (a - 32) / 98))
        spin += 4 * .pi * u * u * (u < 1 ? 1 : 0) * (weight > 0 ? 1 : 0)
        fan = max(fan, whirl)
        look(.closed, whirl)
        arms(show, .sky)
        travel.y += 0.10 * show
        points += SIMD2(repeating: 0.24 * show)
        look(.focus, show)
        say(.laugh, show)
      default:
        // Toxic, Flash, Thunder Wave, odds and ends: tossed off one sleeve.
        let draw = beat(a, 16, 46, 58, 72) * weight
        let toss = beat(a, 64, 76, 98, 142) * weight
        waist.y += 0.50 * draw - 0.44 * toss
        head.y -= 0.36 * draw - 0.26 * toss
        lead.aim(draw, .cocked)
        lead.aim(toss, .push)
        far.aim(max(draw, toss), .back)
        travel += V(0, 0.05, -0.08) * draw + V(0, 0, 0.16) * toss
        body.x += 0.14 * toss
        kick += SIMD2(0.5, -0.3) * toss
        look(.focus, max(draw, toss))
        say(.oh, toss)
      }
    }

    // --------------------------------------------------------- receiving
    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // It lets the wind of the blow carry it aside, like paper.
        let slip = beat(b.age, 48, 80, 98, 140)
        travel += V(-0.46, 0.16, -0.10) * slip
        body.z += 0.62 * beat(b.age, 48, 66, 78, 104)
        body.x -= 0.20 * slip
        spin += 2 * .pi * smooth(b.age, 54, 112) * (b.age < 114 ? 1 : 0)
        arms(slip, .wide)
        kick += SIMD2(0.4, -0.5) * slip
        look(.closed, beat(b.age, 58, 62, 92, 96))
        let glee = beat(b.age, 98, 108, 124, 140)
        look(.happy, glee)
        say(.laugh, glee)
        head.z += 0.22 * glee
        return
      }
      let h = b.impact, delay = Self.delay(b)
      let t = (h - delay) * max(1, 29 / (37 - delay))
      let brace = smooth(b.age, 18, 78) * weight * (1 - smooth(t, 0, 3))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      travel += V(0, -0.03, -0.08) * brace + V(0, 0.02, -0.12) * strain
      body.x -= 0.10 * brace + 0.14 * strain
      arms(0.85 * brace, .guarding)
      kick += SIMD2(-0.30, -0.34) * brace
      points -= SIMD2(repeating: 0.12 * brace)
      head += V(0.10, 0.10, 0) * brace + V(0.10, 0.22, 0.10) * strain
      look(.worried, brace)
      look(.wince, strain)
      say(.frown, max(brace, strain))
      if b.status { return }

      // It weighs one kilo. It goes over backwards, heels over crown, and
      // the slips of paper are the last to hear about it.
      let live = b.knockout ? 1 : 1 - smooth(h, 29, 37)
      let hit = beat(t, 0, 1.6, 3, 10) * live
      let away = b.knockout ? smooth(t, 0, 10) : (smooth(t, 0, 9) - smooth(t, 14, 32)) * live
      travel += V(-0.10, 0.10, -0.46) * away
      travel.y += 0.10 * arc(t, 1, 15) * live
      head += V(0.44, 0.10, 0.12) * hit
      body.x -= 0.52 * hit
      stretch -= 0.15 * hit
      arms(hit, .push)
      kick += SIMD2(-1.0, -0.8) * hit
      crest.x += 0.40 * hit
      points -= SIMD2(repeating: 0.30 * hit)
      if t >= 0 && live > 0.05 { eyes = .wince; mouth = .frown }
      if b.knockout {
        // Off the thread. It rocks down like a leaf, lands on its back and
        // the ribbons and the crest settle after it.
        let drop = smooth(t, 9, 27), rock = beat(t, 8, 13, 19, 27)
        let bump = arc(t, 27, 33)
        fallen = smooth(t, 22, 32)
        travel += V(0.20 * sin((t - 8) * 0.42) * rock, 0, 0)
        body.z += 0.42 * sin((t - 8) * 0.42 + 0.6) * rock
        body.x += (-1.20 - body.x) * drop
        body.y += 0.34 * drop
        body.z += 0.10 * drop
        travel.y += (0.17 - perch.y - travel.y) * drop * drop + 0.05 * bump
        arms(drop, Arm(0.16, -0.30, 0.12, 0.10))
        kick += (SIMD2(0.30, -0.10) - kick) * drop
        head += (V(0.06, 0.16, 0.10) - head) * drop
        crest += (SIMD2(-0.10, 0.12) - crest) * drop
        points += (SIMD2(-0.08, 0.04) - points) * drop
        if t > 16 { eyes = .closed }
        return
      }
      // One full somersault takes the sting out of it, if the blow landed
      // early enough to finish the turn. Half a turn is never taken back.
      let last = min(24, (31 - delay) * max(1, 29 / (37 - delay)))
      if delay < 17 && t < last { body.x -= 2 * .pi * smooth(t, 3, last) }
      let shake = beat(t, 24, 26, 32, 37) * live
      head.y += 0.24 * sin(t * 0.85) * shake
      arms(0.6 * shake, .wide)
    }

    // --------------------------------------------------- winning, arriving
    mutating func salute(_ t: Float, _ strength: Float, loop: Bool) {
      let load = beat(t, 0, 8, 10, 18) * strength
      let up = beat(t, 9, 22, 34, 52) * strength
      let cheer = beat(t, loop ? 32 : 12, loop ? 42 : 22, 62, 78) * strength
      travel.y += -0.11 * load + 0.40 * up + 0.10 * cheer
      stretch += -0.10 * load + 0.10 * beat(t, 10, 15, 18, 26) * strength
      arms(load, .limp)
      arms(up, .sky)
      if loop { spin += 4 * .pi * smooth(t, 10, 46) * (t < 47 ? 1 : 0) * (strength > 0 ? 1 : 0) }
      fan = max(fan, up)
      loft = max(loft, 0.7 * up)
      arms(cheer, .sky)
      let bob = sin(t * 0.38) * cheer
      travel.y += 0.045 * bob
      head.z += 0.16 * sin(t * 0.19) * cheer
      kick += SIMD2(0.5 * bob, -0.5 * bob)
      points += SIMD2(repeating: 0.16 * cheer + 0.07 * bob)
      look(.happy, max(up, cheer))
      say(.laugh, max(up, cheer))
    }

    // Still wound up in its ribbons when the light lets go of it.
    mutating func arrive(_ t: Float) {
      let bud = 1 - smooth(t, 2, 14)
      let burst = beat(t, 6, 15, 24, 42)
      wrap = bud
      arms(bud, .clasp)
      kick += SIMD2(-0.4, -0.4) * bud
      head.x += 0.36 * bud
      spin -= 2 * .pi * (1 - smooth(t, -14, 14))
      travel.y += 0.34 * bud * bud + 0.10 * burst - 0.05 * beat(t, 22, 32, 36, 52)
      arms(burst, .wide)
      head.x -= 0.16 * burst
      kick += SIMD2(0.4, 0.1) * burst
      points += SIMD2(repeating: 0.22 * burst)
      loft = max(loft, 0.6 * burst)
      look(.closed, bud)
      look(.happy, burst)
      say(.laugh, burst)
    }
  }

  // ------------------------------------------------------------ the clock
  // Everything the pose depends on, so that it can be asked about a moment
  // ago as easily as about now.
  private struct Scene {
    var tick: Int
    var shot: BattleBeat?
    var cheer: Float, thrown: Float?
    var side: Float

    func before(_ lag: Float) -> Scene {
      var s = self
      s.tick = max(0, tick - Int(lag))
      s.cheer = max(0, cheer - lag)
      s.thrown = thrown.map { $0 - lag }
      if var b = shot {
        if let c = b.contact { b.contact = c >= lag ? c - lag : nil }
        b.age -= lag
        s.shot = b.age >= 0 ? b : nil
      }
      return s
    }

    var motion: Motion {
      var m = Motion()
      var weight: Float = 1, busy = beat(cheer, 0, 9, 60, 80)
      if let b = shot {
        let stone = b.move == .rockTomb || b.move == .rockThrow
        let limit: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
        weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 42, limit)
        let end: Float = b.move == .absorb ? 134 : b.knockout ? 89 : 37
        if b.side == side || !b.targetsSelf {
          busy = max(busy, max(smooth(b.age, 0, 19) * weight, smooth(b.impact, 0, 3))
            * (1 - smooth(b.impact, end - 15, end)))
        }
      }
      if let t = thrown { busy = max(busy, 1 - smooth(t, 40, 64)) }
      m.idle(Float(tick % 1080), 1 - busy)
      if let b = shot { b.side == side ? act(b, weight, &m) : m.defend(b, weight) }
      else if let t = thrown, t > -30 { m.arrive(t) }
      if cheer > 0 { m.salute(cheer, 1, loop: true) }
      return m
    }

    private func act(_ b: BattleBeat, _ weight: Float, _ m: inout Motion) {
      switch b.move {
      case .fly, .skyAttack, .bodySlam, .stomp: m.plummet(b, weight)
      case .dig, .dive:
        if b.missed { m.strike(b, weight, .comet) } else { m.plunge(b, weight) }
      case .rollout, .rapidSpin, .flameWheel: m.top(b, weight)
      case .earthquake, .magnitude, .rockSlide: m.stamp(b, weight)
      case .scratch, .cut, .leafBlade, .wingAttack, .steelWing, .airCutter, .aerialAce, .furyCutter,
        .falseSwipe, .dragonClaw, .faintAttack, .outrage:
        m.strike(b, weight, .lash)
      case .pound, .karateChop, .rockSmash, .armThrust, .focusPunch, .knockOff, .brickBreak, .fakeOut,
        .counter, .vitalThrow, .lowKick, .doubleKick, .pursuit, .astonish, .shadowPunch, .skyUppercut:
        b.move == .shadowPunch ? m.cast(b, weight, .ray) : m.strike(b, weight, .swat)
      case .roar, .growl, .howl, .screech, .supersonic: m.cast(b, weight, .call)
      case .recover, .calmMind, .meditate, .rainDance, .sunnyDay, .hail, .sandstorm, .cosmicPower, .amnesia,
        .healBell, .mudSport:
        m.commune(b, weight)
      case .psychic, .futureSight, .confusion, .swift, .shadowBall, .weatherBall, .magicalLeaf, .megaDrain,
        .gigaDrain, .absorb, .painSplit, .skillSwap, .rockTomb, .rockThrow, .thunder, .shockWave, .gust,
        .twister, .frenzyPlant, .surf, .muddyWater, .sheerCold, .blizzard:
        m.cast(b, weight, .wish)
      default:
        if b.status { m.pose(b, weight) }
        else if b.ranged { m.cast(b, weight, .ray) }
        else { m.strike(b, weight, .comet) }
      }
      if b.knockout && !b.missed {
        let start: Float = b.move == .absorb ? 67 : 31
        m.salute(b.impact - start, 1 - smooth(cheer, 0, 7), loop: false)
      }
    }
  }

  // ------------------------------------------------------------- skeleton
  private static func place(_ pivot: V, _ r: Q, at target: V, _ scale: V = V(1, 1, 1)) -> M {
    var m = M(r) * M(diagonal: SIMD4(scale, 1))
    let p = m * SIMD4(pivot, 0)
    m.columns.3 = SIMD4(target - V(p.x, p.y, p.z), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // The solid part of the animal at one moment.
  private struct Trunk {
    var out: [M]
    var q: [Q]
    var whole: Q
  }

  // Low points of the solid, with the joint they follow.
  private static let keel: [(Int, V)] = [
    (1, V(0.075, 0, 0.375)), (2, V(-0.075, 0, 0.375)), (0, V(0, 0.09, 0.30)), (0, V(0, 0.09, 0.45)),
    (11, V(0.27, 0.262, 0.49)), (18, V(-0.27, 0.262, 0.49)), (13, V(0.54, 0.555, 0.26)), (20, V(-0.54, 0.555, 0.26)),
    (6, V(0, 0.985, 0.42)), (4, V(0, 0.46, 0.115)), (4, V(0, 0.38, 0.16)), (4, V(0, 0.60, 0.13)),
    (4, V(0, 0.32, 0.46)), (4, V(0, 0.47, 0.61)), (4, V(0.17, 0.42, 0.20)), (4, V(-0.17, 0.42, 0.20)),
  ]

  private static func trunk(_ j: [RescueJoint], _ p: Motion, _ near: Float, _ lagged: Trunk?) -> Trunk {
    let mirror = V(1, near, near)
    let still = Q(angle: 0, axis: y)
    var t = Trunk(out: Array(repeating: matrix_identity_float4x4, count: j.count),
                  q: Array(repeating: still, count: j.count), whole: still)
    let whole = Q(angle: p.roll * near, axis: z) * turn(p.body * mirror) * Q(angle: p.spin * near, axis: y)
    t.whole = whole
    let long = 1 + p.stretch, girth = 1 / sqrt(max(0.5, long))
    let size = V(girth, long, girth)
    func put(_ i: Int, _ r: Q) {
      t.q[i] = r
      t.out[i] = place(j[i].pivot, r, at: point(t.out[j[i].parent], j[i].pivot), size)
    }
    t.q[0] = whole
    t.out[0] = place(heart, whole, at: perch + p.travel * V(near, 1, 1), size)
    for (i, k) in [(1, near > 0 ? p.kick.x : p.kick.y), (2, near > 0 ? p.kick.y : p.kick.x)] {
      put(i, whole * Q(angle: k, axis: x))
    }
    put(3, whole * turn(p.waist * mirror))
    put(4, t.q[3] * turn(p.head * mirror))

    // The star is soft. Its points answer a turn of the skull late.
    var drag = V.zero
    if let old = lagged {
      let d = (t.q[4].inverse * old.q[4])
      let a = d.angle > .pi ? d.angle - 2 * .pi : d.angle
      let speed = (point(old.out[4], j[4].pivot) - point(t.out[4], j[4].pivot))
      if d.angle > 0.0001 { drag = d.axis * max(-0.5, min(0.5, 0.42 * a)) }
      let push = t.q[4].inverse.act(speed)
      let k = min(1, 0.6 / max(0.001, length(push)))
      drag += V(0.62 * push.z, 0, -0.62 * push.x) * k
      // Up and down the side points flap instead.
      drag.y += 0
      t.whole = whole
      let flap = max(-0.34, min(0.34, 0.95 * push.y))
      let lead = (near > 0 ? p.points.x : p.points.y) + flap, far = (near > 0 ? p.points.y : p.points.x) + flap
      side(12, lead, 1)
      side(19, far, -1)
    } else {
      side(12, near > 0 ? p.points.x : p.points.y, 1)
      side(19, near > 0 ? p.points.y : p.points.x, -1)
    }
    func side(_ i: Int, _ lift: Float, _ s: Float) {
      let sweep = -s * max(-0.3, min(0.3, drag.y))
      let a = max(-0.5, min(0.42, lift))
      put(i, t.q[4] * Q(angle: 0.45 * -s * sweep, axis: y) * Q(angle: s * 0.42 * a, axis: z))
      put(i + 1, t.q[i] * Q(angle: 0.55 * -s * sweep, axis: y) * Q(angle: s * 0.62 * a, axis: z))
    }
    let c = V(max(-0.5, min(0.5, p.crest.x + drag.x)), 0, max(-0.4, min(0.4, near * -p.crest.y + drag.z)))
    put(5, t.q[4] * turn(0.45 * c))
    put(6, t.q[5] * turn(0.75 * c))
    return t
  }

  private static func low(_ t: Trunk) -> Float {
    keel.reduce(Float(9)) { min($0, $1.0 < 11 || $1.0 == 13 || $1.0 == 20 ? point(t.out[$1.0], $1.1).y : 9) }
  }

  // Turn a link so that its bind direction runs along d and its bind width
  // lies as near as it can to w.
  private static func basis(_ d: V, _ w: V) -> simd_float3x3 {
    let a = normalize(d)
    var b = w - dot(w, a) * a
    if length(b) < 0.05 { b = V(0.31, 0.2, 0.93) - dot(V(0.31, 0.2, 0.93), a) * a }
    b = normalize(b)
    return simd_float3x3(a, b, cross(a, b))
  }

  private static func solve(_ j: [RescueJoint], _ scene: Scene, _ now: Motion, _ near: Float) -> [M] {
    // The body now and at six moments before it.
    var frames = [Trunk]()
    for k in (0..<past).reversed() {
      let m = k == 0 ? now : scene.before(Float(k) * step).motion
      var t = trunk(j, m, near, frames.first)
      // It may skim the grass but never enters it, except to dig.
      let sink = 0.006 - low(t)
      if sink > 0 {
        let lift = V(0, sink * (1 - hold(m.free)), 0)
        for i in t.out.indices { t.out[i].columns.3 += SIMD4(lift, 0) }
      }
      frames.insert(t, at: 0)
    }
    let p = now
    var out = frames[0].out, q = frames[0].q
    func put(_ i: Int, _ r: Q) {
      q[i] = r
      out[i] = place(j[i].pivot, r, at: point(out[j[i].parent], j[i].pivot))
    }
    let floor = 0.012 - 9 * hold(p.free)

    // Long locks at the cheeks: heavy, so they hang, but thick, so not far.
    for i in [10, 17] {
      let s: Float = i == 10 ? 1 : -1
      let was = frames[2]
      let root = point(out[4], j[i].pivot), old = point(was.out[4], j[i].pivot)
      var d = q[4].inverse.act(V(0, -1, 0) + 1.1 * (old - root))
      // Forward and outward it is free. The cheek stops it going in.
      d = normalize(d)
      let pitch = max(-0.62, min(0.34, atan2(-d.z, max(0.25, -d.y)))) * (1 - 0.5 * p.fallen)
      let splay = max(-0.03, min(0.60, atan2(s * d.x, max(0.25, -d.y))))
      put(i, q[4] * Q(angle: 0.55 * pitch, axis: x) * Q(angle: s * 0.60 * splay, axis: z))
      put(i + 1, q[i] * Q(angle: 0.40 * pitch, axis: x) * Q(angle: s * 0.35 * splay, axis: z))
    }

    for i in [30, 41] {
      let s: Float = i == 30 ? 1 : -1
      let a = s == near ? p.lead : p.far
      put(i, q[3] * Q(angle: -s * a.sweep, axis: y) * Q(angle: s * a.lift, axis: z))
      put(i + 1, q[i] * Q(angle: -s * a.bend, axis: y) * Q(angle: s * a.up, axis: z))
      // The hem of the sleeve swings toward the ground and trails the hand.
      let drop = q[i + 1].inverse.act(V(0, -1, 0)
        + 0.9 * (point(frames[1].out[3], j[i + 1].pivot) - point(out[3], j[i + 1].pivot)))
      let swing = max(-0.7, min(0.7, atan2(-drop.z, max(0.3, -drop.y))))
      let slide = max(-0.35, min(0.35, atan2(drop.x, max(0.4, -drop.y))))
      put(i + 2, q[i + 1] * Q(angle: 0.55 * swing, axis: x) * Q(angle: 0.6 * slide, axis: z))
      put(i + 3, q[i + 1] * Q(angle: 0.75 * swing, axis: x) * Q(angle: 0.8 * slide, axis: z))
      put(i + 4, q[i + 1] * Q(angle: s * 0.35 * a.up, axis: z))
    }

    // Wish tags. Paper on a thread: straight down, a moment late.
    let f = Float(scene.tick % 1080) * (2 * .pi / 1080)
    for (n, i, up) in [(0, 7, 6), (1, 14, 13), (2, 21, 20)] {
      let s: Float = n == 1 ? 1 : n == 2 ? -1 : 0
      let paper = j[i + 2].pivot - j[i].pivot, long = length(paper)
      let wide = normalize(s == 0 ? x : V(s * 39, 0, -53) / 66)
      let bind = basis(paper, wide)
      var at = point(out[up], j[i].pivot), last = V(0, -1, 0)
      let skull = q[4]
      for k in 0...2 {
        let old = frames[min(past - 1, k + 1)]
        let reach = Float(k + 1) * long / 2
        let g = Float(n) * 2.1
        let air = 0.05 * sin(5 * f + g - 0.7 * Float(k)) + 0.035 * sin(11 * f + 1.7 * g - Float(k))
        var hang = V(0.7 * air, -1, air)
        // Out of its own weight the paper stands away from the star.
        let away = q[4].act(s == 0 ? V(0, 0.45, 1) : V(s, 0.62, 0.10))
        hang += (away + V(0.18 * sin(6 * f + g), 0.16 * sin(9 * f + g - Float(k)), 0) - hang) * p.loft
        hang = normalize(hang)
        let goal = point(old.out[up], j[i].pivot) + hang * reach
        var d = goal - at
        d = length(d) > 0.001 ? normalize(d) : hang
        if k > 0, dot(d, last) < 0.45 { d = normalize(d + last * (0.9 - dot(d, last))) }
        // Never back through the hair.
        var h = skull.inverse.act(d)
        if s == 0 { h.z = max(h.z, 0.52 - 0.04 * Float(k)) } else { h.x = s * max(s * h.x, 0.05) }
        d = skull.act(normalize(h))
        if s == 0 {
          // The crest bends by itself, so keep in front of that as well.
          var c = q[up].inverse.act(d)
          c.z = max(c.z, 0.52 - 0.04 * Float(k))
          d = q[up].act(normalize(c))
        }
        if at.y + d.y * long / 2 < floor { d = level(d, at.y, long / 2, floor) }
        let r = Q(basis(d, skull.act(wide)) * bind.transpose)
        q[i + k] = r
        out[i + k] = place(j[i + k].pivot, r, at: at)
        last = d
        if k < 2 { at = point(out[i + k], j[i + k + 1].pivot) }
      }
    }

    // Ribbons. They follow the path of the shoulders, six links of it.
    for i in [24, 35] {
      let s: Float = i == 24 ? 1 : -1
      var at = point(out[3], j[i].pivot), last = V.zero, run: Float = 0
      let centre = point(out[0], V(0, 0.20, 0.377))
      for k in 0...5 {
        let tip = k == 5 ? j[i + 5].pivot + V(0, -0.02, -0.20) : j[i + k + 1].pivot
        let own = tip - j[i + k].pivot, long = length(own)
        run += long
        let u = Float(k)
        // Flung out flat they are taut, and hardly late at all.
        let late = (u + 1) * (1 - 0.74 * p.fan), first = min(past - 1, Int(late)), part = late - Float(first)
        let old = frames[first], older = frames[min(past - 1, first + 1)]
        let whole = simd_slerp(old.whole, older.whole, part)
        let forward = whole.act(z), flat = normalize(V(forward.x, 0.0001, forward.z) + 0.02 * whole.act(-y))
        let across = V(flat.z, 0, -flat.x)
        // A tired S: up off the shoulders, over, and down behind.
        let wave = 0.16 * sin(5 * f - 0.85 * u + 0.9 * s) + 0.09 * sin(8 * f - 1.3 * u + 2.4 * s)
        let fall: Float = [0.10, -0.24, -0.52, -0.62, -0.50, -0.34][k]
        var d = -flat + V(0, fall + 0.55 * wave, 0) + across * s * (0.24 + 0.07 * u * (1 - 0.13 * u) + 0.8 * wave)
        var twist: Float = s * (0.35 + 0.17 * u) + 0.8 * wave
        let wing = across * s * (1.0 - 0.10 * u) - flat * (0.42 + 0.10 * u) + V(0, 0.34 - 0.12 * u + 0.5 * wave, 0)
        d += (normalize(wing) - normalize(d)) * p.fan
        let tail = whole.act(V(0.16 * s, -1, -0.10)) + V(0, 0.25 * wave, 0) + across * 0.4 * wave
        d += (normalize(tail) - normalize(d)) * p.stream
        d += V(0, 0.55 * p.loft * (0.6 + wave), 0)
        d = normalize(d)
        // How far the past may pull. Wound up tight, it does not at all.
        let slack = (1 - 0.92 * p.wrap) * (1 - 0.45 * p.fan)
        let shoulder = point(out[3], j[i].pivot)
        let was = point(old.out[3], j[i].pivot), before = point(older.out[3], j[i].pivot)
        let trail = (was + (before - was) * part - shoulder) * slack
        var goal = shoulder + trail + d * run
        // Early links should not cut the corner through the back.
        goal += (at + d * long - goal) * (0.55 - 0.05 * u)
        var g = goal - at
        g = length(g) > 0.001 ? normalize(g) : d
        if p.wrap > 0 {
          // Round the outside of the folded arms, one ribbon each way, and
          // down a little, so that they cross in front of the seal.
          let turnOf = { (v: Float) -> V in
            let a = .pi + s * (0.30 + v * 0.86), r: Float = 0.215 + 0.012 * v + (s > 0 ? 0.012 : 0)
            return q[0].act(V(sin(a) * r, 0.075 - 0.030 * v, cos(a) * r))
          }
          let lap = centre + turnOf(u + 1) - at
          g = normalize(g + (normalize(lap) - g) * smooth(p.wrap, 0.10 * u, 0.55 + 0.09 * u))
          twist *= 1 - p.wrap
        }
        if k > 0, dot(g, last) < 0.35 { g = normalize(g + last * (0.8 - dot(g, last))) }
        if at.y + g.y * long < floor + 0.05 { g = level(g, at.y, long, floor + 0.05) }
        twist = twist * (1 - p.fallen) + s * 1.35 * p.fallen
        twist += (s * 1.15 - twist) * p.fan
        let upward = q[0].act(y) * p.wrap + V(0, 1, 0) * (1 - p.wrap)
        let width = Q(angle: twist, axis: g).act(upward - dot(upward, g) * g + 0.001 * flat)
        let r = Q(basis(g, width) * basis(own, y).transpose)
        q[i + k] = r
        out[i + k] = place(j[i + k].pivot, r, at: at)
        at += g * long
        last = g
      }
    }

    // Faces. A drawing that is not wanted shrinks to nothing in the skull.
    func hide(_ i: Int, _ at: V) {
      out[i] = M(diagonal: SIMD4(0, 0, 0, 1))
      out[i].columns.3 = SIMD4(at, 1)
    }
    for i in 50...55 {
      if p.eyes.rawValue == i - 49 { out[i] = out[4] } else { hide(i, point(out[4], j[i].pivot)) }
    }
    for i in 56...59 {
      if p.mouth.rawValue == i - 55 { out[i] = out[4] } else { hide(i, point(out[4], j[i].pivot)) }
    }
    for (i, on) in [(46, p.seal > 0.2 && p.seal <= 0.75), (48, p.seal > 0.75)] {
      if on {
        out[i] = out[0]
        out[i + 1] = out[3]
      } else {
        let at = point(out[0], j[i].pivot)
        hide(i, at)
        hide(i + 1, at)
      }
    }
    return out
  }

  // Bend a link up along the grass instead of through it.
  private static func level(_ d: V, _ from: Float, _ long: Float, _ floor: Float) -> V {
    let up = max(-0.98, min(0.98, (floor - from) / long))
    var flat = V(d.x, 0, d.z)
    if length(flat) < 0.02 { flat = V(0.3, 0, -1) }
    flat = normalize(flat) * sqrt(1 - up * up)
    return V(flat.x, up, flat.z)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[4].name == "Head", joints[24].name == "LFeelerA1",
      joints[41].name == "RArm", joints[46].name == "SealWaking",
      joints[50].name == "EyeFocus", joints[59].name == "MouthLaugh"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let finish = event.inBattle ? event.finish : nil
    var scene = Scene(tick: event.tick, shot: event.inBattle ? event.shot : nil,
                      cheer: own ? finish?.cheer ?? 0 : 0, thrown: nil, side: side)
    if event.inBattle && scene.shot == nil {
      if own && event.sending && event.throwTime >= 52 { scene.thrown = event.throwTime - 79 }
      if !own, let t = event.foeThrow, t >= 32 { scene.thrown = Float(t - 57) }
    }

    // The stage moves short four-legged bodies about. Jirachi flies its own
    // line down the lane, so take back all but the last fade of a faint.
    var stage = Pose(position: .zero, yaw: 0)
    var offset = V.zero
    var size: Float = 1
    if let b = scene.shot {
      b.apply(&stage, actor: side)
      let lift = b.knockout && b.side != side ? 1 - smooth(b.impact, 33, 40) : 1
      let across = dot(stage.position, SIMD2(-0.6, -0.8) * side)
      let forward = dot(stage.position, SIMD2(0.8, -0.6) * side)
      offset = V(across, stage.lift * lift, forward) / max(stage.scale, 0.1)
      if b.side == side && (b.move == .rollout || b.move == .rapidSpin) {
        size = 1 / max(stage.scale, 0.3)
        offset /= size
      }
      if b.side == side && !b.missed && (b.move == .dig || b.move == .dive) { offset.y = 0 }
    }
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    var frame = M(undo)
    frame.columns.3 = SIMD4(undo.act(-offset), 1)
    frame = M(diagonal: SIMD4(size, size, size, 1)) * frame
    return solve(joints, scene, scene.motion, -side).map { frame * $0 }
  }
}
