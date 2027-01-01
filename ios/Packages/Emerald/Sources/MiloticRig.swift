import simd

// National 350 is Emerald 329, bound by skin350.mjs as a planted loop with an
// S neck. Without joint matrices Field.metal takes her for a creature on legs
// and drags everything behind the hips from side to side, loop included.
// Here the loop never moves on the turf: only the neck, the last third of the
// tail and the fan do. The gaze stays level while the neck works under it, and
// the veils hang from the skull and arrive late.
enum MiloticRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let still = Q(ix: 0, iy: 0, iz: 0, r: 1)
  private static let skull = 11, coil = 37, fan = 48
  private static let snout = V(-0.17, 1.31, 0.42)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func part(_ q: Q, _ share: Float) -> Q {
    simd_slerp(still, q.real < 0 ? Q(vector: -q.vector) : q, share)
  }

  private struct Motion {
    let near: Float                     // local X toward the camera
    var low = V.zero, high = V.zero     // pitch, yaw, roll over neck 1...5, 6...10
    var face = V.zero                   // the same for the skull, against the world
    var level: Float = 1                // how much of the neck's turn it takes out
    var lip: Float = 0
    var tail = SIMD2<Float>.zero        // raised, swung to the camera
    var spread: Float = 0               // rays of the fan opened
    var veil: Float = 0, feeler: Float = 0  // thrown out from the cheeks
    var shift = V.zero
    var reach: Float = 0                // snout held at the target
    var hop: Float = 0.2                // how much of the shared jump a coil takes
    var stream: Float = 0               // silk blown out behind the skull
    var swim = SIMD2<Float>.zero        // the loop laid out into a swimming tail, and the beat of it

    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float(((tick % 900) + 900) % 900)
      // Four unequal breaths. The chest fills first and the neck gives way.
      let breath = pulse(t, 0, 80, 104, 205) + 0.8 * pulse(t, 214, 290, 306, 402)
        + 1.15 * pulse(t, 430, 520, 552, 660) + 0.9 * pulse(t, 676, 750, 772, 880)
      low.x -= 0.075 * breath * w
      high.x += 0.060 * breath * w
      tail.x += 0.05 * breath * w
      // Measures the opponent past one eye, unhurried.
      let look = pulse(t, 120, 178, 236, 300) * w
      low.y += near * 0.14 * look
      high.y -= near * 0.10 * look
      face += V(0.03, near * 0.20, near * 0.09) * look
      // Lifts the fan, opens it and turns to see that it is as it should be.
      let vain = pulse(t, 452, 530, 610, 690) * w
      low.y += 0.12 * vain
      high.y += 0.20 * vain
      face += V(0.13, 0.36, -0.08) * vain
      tail.x += 0.20 * vain
      spread += vain + 0.35 * pulse(t, 548, 556, 560, 580) * w
      // One slow toss puts the feelers back in order.
      face.x += w * (0.08 * pulse(t, 780, 800, 804, 818) - 0.15 * pulse(t, 804, 822, 828, 866))
      feeler += 0.6 * w * pulse(t, 806, 826, 836, 890)
      veil += 0.25 * w * pulse(t, 808, 830, 838, 892)
    }

    mutating func enter(_ t: Float, depth: Float) {
      // Push off the belly first. Keep the upper S folded for eight more
      // ticks, then let the chin clear it as the base starts to settle.
      let base = 1 - smooth(t, 13, 48), arch = 1 - smooth(t, 21, 54)
      let chin = 1 - smooth(t, 26, 57)
      let lift = pulse(t, 37, 50, 52, 69), crest = pulse(t, 45, 57, 59, 74)
      low.x += depth * (0.62 * base - 0.085 * lift)
      high.x += depth * (0.50 * arch - 0.045 * crest)
      face.x += depth * (0.45 * chin - 0.10 * crest)
      tail.x += depth * 0.16 * crest
      spread += depth * (0.65 * crest - 0.6 * base)
      veil += depth * 0.7 * crest
      feeler += depth * 0.4 * crest
    }

    // The neck folds back over the planted loop, waits, and goes out straight.
    mutating func strike(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let hit = smooth(h, 0, 4), back = smooth(h, 9, 31)
      let load = pulse(t, 18, 74, 118, 172) * (1 - hit) * w
      let go = smooth(t, 122, 176) * (1 - hit) * w * (b.missed ? 1 - b.resolve : 1)
      let out = hit * (1 - back) * w
      low.x += -0.30 * load + 0.42 * go + 0.60 * out
      high.x += 0.50 * load + 0.16 * go + 0.30 * out
      low.y += near * 0.16 * load
      high.y -= near * 0.22 * load
      face.x += -0.08 * load + 0.10 * go + 0.18 * out
      face.z += near * 0.10 * load
      lip += 0.10 * go + 0.25 * out
      tail += SIMD2(0.24, 0.10) * load + SIMD2(0.34, 0) * out
      spread += 0.4 * load - 0.5 * go + 0.8 * out
      veil += 0.35 * go + 0.7 * out
      feeler += 0.7 * out
      reach = out
      // Recovers past upright before she settles.
      let over = pulse(h, 16, 27, 29, 42) * w
      low.x -= 0.12 * over
      high.x += 0.10 * over
    }

    // Draws up a breath, then holds the mouth on its mark while the neck
    // behind it takes the recoil.
    mutating func pour(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let sip = pulse(t, 6, 44, 54, 76) * w
      let flow = smooth(t, 58, 80) * (1 - smooth(h, 10, 32)) * w
      low.x += -0.22 * sip + 0.10 * flow
      high.x += 0.10 * sip - 0.08 * flow
      face.x += -0.20 * sip + 0.05 * flow
      lip += 0.12 * sip + 0.55 * flow
      tail.x += 0.12 * sip + 0.26 * flow
      spread += 0.9 * flow - 0.3 * sip
      veil += 0.45 * flow
      feeler += 0.55 * flow
      if flow > 0 {
        // Three surges climb the neck, each a little weaker.
        for (k, at) in [Float(82), 126, 170].enumerated() {
          let s = pulse(t - at, 0, 9, 12, 34) * flow * (1 - 0.25 * Float(k))
          low.x -= 0.050 * s
          high.x += 0.050 * s
        }
      }
    }

    // Rises to her full height and shows the fan.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let end: Float = b.status ? b.statusDuration - 60 : 240
      let up = pulse(t, 22, 78, end - 40, end) * (1 - smooth(h, 8, 34)) * w
      let bow = pulse(t, 2, 26, 32, 60) * w
      low.x += -0.24 * up + 0.16 * bow
      high.x += -0.06 * up + 0.16 * bow
      face.x += -0.20 * up + 0.16 * bow
      let sweep = pulse(t, 60, 92, 98, 132) - pulse(t, 104, 138, 142, 178)
      low.y += near * 0.13 * sweep * up
      face.y += near * 0.16 * sweep * up
      tail += SIMD2(0.36, 0.14 * sweep) * up
      spread += 1.1 * up - 0.4 * bow
      veil += 0.8 * up
      feeler += 0.8 * up
    }

    // The staged Surf, on its own clock: frames from the blow, negative before.
    // Gathers low, draws the water up with the whole neck, waits at the top like
    // a drawn bow, and goes down head first.
    mutating func ride(_ t: Float) {
      func track(_ keys: [(Float, Float)]) -> Float { Acting.curve(t, keys) }
      low.x += track([(-240, 0.10), (-216, -0.10), (-190, -0.16), (-174, 0.34), (-152, 0.46), (-126, -0.22), (-110, -0.36), (-98, -0.28),
                      (-80, -0.52), (-66, 0.10), (-50, 0.34), (-34, 0.20), (-14, 0.55), (0, 0.86), (10, 0.30), (34, 0.10), (70, -0.12), (120, -0.05), (400, 0)])
      high.x += track([(-240, 0.22), (-216, 0.02), (-190, -0.02), (-174, 0.30), (-152, 0.40), (-126, 0.10), (-110, 0.16), (-98, 0.24),
                       (-80, 0.62), (-66, 0.16), (-50, -0.18), (-34, 0.05), (0, -0.16), (8, -0.10), (34, 0.10), (70, 0.02), (400, 0)])
      face.x += track([(-240, 0.24), (-216, 0.02), (-190, -0.04), (-174, 0.22), (-152, 0.26), (-126, -0.26), (-110, -0.20), (-98, -0.12),
                       (-80, 0.10), (-66, 0.12), (-34, 0.20), (0, 0.46), (8, 0.40), (40, 0), (70, -0.12), (120, -0.04), (400, 0)])
      let sway = track([(-240, -0.5), (-216, 0.2), (-190, 0.3), (-152, -0.7), (-120, 0.8), (-98, -0.4), (-80, 0.3), (-66, 1), (-52, -1), (-38, 0.6),
                        (-14, 0), (400, 0)])
      low.y += near * 0.34 * sway
      high.y -= near * 0.42 * sway
      face.y += near * 0.10 * sway
      low.z += near * 0.10 * sway
      let blown = track([(-240, 0.25), (-190, 0.55), (-152, 0.35), (-124, 0.95), (-98, 0.70), (-80, 0.55), (-68, 1.05), (4, 1.1), (34, 0.4),
                         (80, 0.12), (130, 0), (400, 0)])
      stream += blown * (0.86 + 0.14 * sin(t * 0.21) + 0.07 * sin(t * 0.37 + 1))
      veil += 0.75 * blown + 0.22 * blown * sin(t * 0.17)
      feeler += 0.8 * blown + 0.25 * blown * sin(t * 0.23 + 2)
      // Calls the water, and calls again as it comes down.
      lip += track([(-240, 0), (-136, 0), (-122, 0.9), (-104, 0.7), (-88, 0.1), (-34, 0.1), (-18, 0.9), (6, 0.8), (30, 0), (400, 0)])
      tail += SIMD2(0.62, 0.20 * sway) * track([(-240, 0.2), (-152, 0.1), (-116, 1), (-80, 0.8), (0, 1.1), (50, 0.2), (400, 0)])
      spread += track([(-240, 0.2), (-152, -0.4), (-116, 1.2), (-80, 0.9), (0, 1.2), (50, 0.3), (400, 0)])
      swim = SIMD2(track([(-240, 0), (-146, 0), (-114, 1), (8.5, 1), (9, 0), (400, 0)]), t * 0.17)
      hop = 0
    }

    // Lowers her head over the loop and lets the water close.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.status ? b.statusDuration : 264
      let down = pulse(t, 10, 74, end - 74, end - 20) * w
      let wake = pulse(t, end - 62, end - 36, end - 28, end - 4) * w
      low.x += 0.34 * down - 0.10 * wake
      high.x += 0.34 * down
      face.x += 0.42 * down - 0.10 * wake
      face.y += 0.20 * down
      let calm = pulse(t, 74, 104, 108, 140)
      low.x -= 0.05 * calm * down
      tail.x += 0.16 * down + 0.10 * wake
      spread += wake - 0.35 * down
      veil += 0.4 * wake
    }

    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let draw = pulse(t, 6, 44, 58, 84) * w, hold = pulse(t, 62, 88, 146, 196) * w
      low.x += -0.18 * draw + 0.24 * hold
      high.x += 0.20 * draw + 0.04 * hold
      face += V(-0.06 * draw + 0.14 * hold, near * 0.12 * hold, near * 0.12 * hold)
      lip += 0.35 * hold
      tail.x += 0.28 * hold
      spread += hold
      feeler += 0.6 * hold
    }

    mutating func suffer(_ b: BattleBeat) {
      let h = b.impact
      if b.missed {
        let slip = pulse(b.age, 47, 80, 98, 138)
        low.z -= near * 0.26 * slip
        high.z -= near * 0.18 * slip
        face.y += near * 0.20 * slip
        return
      }
      let brace = b.launch * (1 - smooth(h, 0, 2)) * (b.status ? 0 : 1), press = b.pressure
      low.x -= 0.12 * brace + 0.16 * press
      high.x += 0.10 * brace + 0.04 * press
      face.x -= 0.10 * press
      veil += 0.3 * press
      guard h >= 0 else { return }
      // The skull is knocked away first. The base of the neck follows.
      let snap = pulse(h, 0, 4, 6, 19), follow = pulse(h, 2, 9, 12, 30), answer = pulse(h, 17, 27, 29, 42)
      face += V(-0.36, -near * 0.34, -near * 0.20) * snap
      high += V(-0.30, -near * 0.14, -near * 0.10) * snap
      low += V(-0.34, 0, -near * 0.12) * follow + V(0.13, 0, 0) * answer
      lip += 0.6 * snap
      tail.x += 0.32 * follow
      spread += 0.7 * snap - 0.4 * answer
      feeler += 0.7 * snap
      veil += 0.5 * snap
      if b.knockout { faint(h) }
    }

    // Frenzy Plant, on the clock of the move. She looks down at what creeps up,
    // is wound in, carried up with her head thrown back, dropped, and stays low.
    mutating func caught(_ own: Float) {
      let ko = own > 1500, late = own > 500, rise = ko ? 0 : smooth(own, 1004, 1028), p = late ? 400 : own
      let wary = smooth(own, -72, -52) * (1 - smooth(own, -30, -14)), fear = smooth(p, -34, -10) * (1 - smooth(p, 0, 4))
      let up = smooth(p, 0, 7) * (1 - smooth(p, 124, 140)), slack = smooth(p, 76, 112) * (1 - smooth(p, 118, 134))
      let down = smooth(p, 136, 151) * (1 - rise), jolt = late ? 0 : pulse(p, 143, 146, 148, 166)
      let look = late ? 0 : wary * sin(own * 0.13)
      low += V(0.16 * wary, near * 0.14 * look, 0) + V(-0.34, 0, 0) * fear + V(-0.30 + 0.20 * slack, near * 0.10, 0) * up
      high += V(0.24 * wary, near * 0.20 * look, 0) + V(0.12, 0, 0) * fear + V(-0.52 + 0.75 * slack, 0, near * 0.10) * up
      face += V(0.55 * wary, near * 0.40 * look, 0) + V(0.20, 0, near * 0.10) * fear + V(-0.62 + 1.05 * slack, near * 0.16, near * 0.24) * up
      low += V(1.02, near * 0.10, 0) * down + V(0.26, 0, 0) * jolt
      high += V(0.50, near * 0.16, 0) * down + V(0.20, 0, 0) * jolt
      face += V(0.34, near * 0.16, near * 0.22) * down + V(0.24, 0, near * 0.10) * jolt
      // Not without a fight.
      let fight = up * (1 - slack) * smooth(p, 5, 14)
      low += V(0.16 * sin(p * 0.36), 0.34 * sin(p * 0.29), 0.10 * sin(p * 0.33 + 1)) * fight
      high += V(0.24 * sin(p * 0.36 - 0.9), 0.46 * sin(p * 0.29 - 0.8), 0) * fight
      face += V(0.30 * sin(p * 0.36 - 1.6), 0.50 * sin(p * 0.29 - 1.5), 0.18 * sin(p * 0.4)) * fight
      let sob = late || p > 160 ? sin(own * 0.12) * down : 0
      low.x += 0.045 * sob
      high.x -= 0.035 * sob
      lip += 0.35 * fear + 0.95 * up * (1 - 0.6 * slack) + 0.30 * down + 0.5 * jolt
      tail += SIMD2(0.30 * wary + 0.65 * up + 0.30 * jolt, 0.25 * up * sin(p * 0.21) * (1 - slack))
      spread += 0.5 * wary - 0.5 * fear + 1.1 * up * (1 - slack) - 0.6 * down
      veil += 0.5 * fear + 0.9 * up * (1 - slack) + 0.4 * jolt
      feeler += 0.4 * wary + 0.9 * up * (1 - slack) - 0.4 * down + 0.6 * jolt
      hop = 0
      if ko { faint(12 + 78 * smooth(own, 2000, 2060)) }
    }

    // One try at standing, then the neck comes down in front of the loop from
    // its base up, the chin last. The fan closes after everything is still.
    mutating func faint(_ h: Float) {
      let base = smooth(h, 12, 34) * smooth(h, 12, 34), top = smooth(h, 17, 38), chin = smooth(h, 22, 41)
      low += (V(1.36, near * 0.10, 0) - low) * base
      high += (V(0.80, near * 0.20, 0) - high) * top
      face += (V(0.20, near * 0.12, near * 0.30) - face) * chin
      lip += (0.20 - lip) * chin
      tail.x *= 1 - smooth(h, 28, 46)
      spread += (-0.8 - spread) * smooth(h, 34, 54)
      veil *= 1 - top
      feeler += (-0.5 - feeler) * smooth(h, 24, 44)
    }

    mutating func triumph(_ t: Float) {
      let load = pulse(t, 0, 10, 14, 28), up = pulse(t, 14, 34, 60, 88)
      low.x += 0.18 * load - 0.24 * up
      high.x += 0.16 * load - 0.06 * up
      face += V(0.12 * load - 0.20 * up, near * 0.22 * up, near * 0.10 * up)
      tail += SIMD2(0.40, 0.18) * up
      spread += 1.2 * up
      veil += 0.8 * up
      feeler += 0.9 * up
      hop = 0
    }
  }

  private static func perform(_ m: inout Motion, _ b: BattleBeat, _ w: Float) {
    switch b.move {
    case .dive, .waterfall, .fly, .skyAttack:
      m.hop = 1
      m.strike(b, w)
    case .recover, .rest, .refresh, .healBell, .calmMind, .meditate, .amnesia, .protect, .harden, .defenseCurl,
         .lightScreen, .reflect, .substitute:
      m.rest(b, w)
    case .surf, .muddyWater, .waterSpout, .rainDance, .sunnyDay, .hail, .sandstorm, .twister, .gust, .dragonDance,
         .swordsDance, .cosmicPower, .bulkUp, .focusEnergy, .blizzard, .sheerCold, .psychic, .futureSight,
         .attract:
      m.summon(b, w)
    default:
      if b.status { m.menace(b, w) } else if b.ranged { m.pour(b, w) } else { m.strike(b, w) }
    }
  }

  // The performance a few ticks ago is what the silk still follows.
  private static func pose(_ event: Encounter, _ side: Float, ago: Int) -> (Motion, Pose, Float) {
    let back = Float(ago)
    var beat = event.inBattle ? event.shot : nil
    if ago > 0, let b = beat {
      if b.age < back { beat = nil } else {
        beat!.age -= back
        if let t = b.own { beat!.own = t - back }
        if let c = b.contact { beat!.contact = c < back ? nil : c - back }
      }
    }
    var m = Motion(near: -side), stage = Pose(position: .zero, yaw: 0)
    var busy: Float = 0, recall: Float = 0
    let cheer: Float = side > 0 && event.inBattle ? max(0, (event.finish?.cheer ?? 0) - back) : 0
    if let own = event.shot?.own, event.inBattle {
      m.caught(own - (own > 1000 && own < 1000 + back ? own - 1000 : back))
      return (m, stage, 0)
    }
    if let b = beat {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : b.move == .absorb ? 426 : 264
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end - 1)
      if b.side == side {
        busy = smooth(b.age, 0, 30) * w * (1 - smooth(b.impact, 21, 37))
        busy = max(busy, smooth(b.impact, 0, 4) * (1 - smooth(b.impact, 21, 37)))
        if let t = b.own { m.ride(t); busy = 1 - smooth(t, 70, 120) } else { perform(&m, b, w) }
      } else if !b.targetsSelf {
        busy = max(0.5 * b.launch, 0.6 * b.pressure, smooth(b.impact, 0, 3)) * (1 - b.resolve)
        if b.knockout {
          busy = max(busy, smooth(b.impact, 0, 3))
          recall = smooth(b.impact, 33, 42)
        }
        m.suffer(b)
      }
    } else if event.inBattle && cheer == 0 {
      // Release stops at 149 (34 visible ticks). The trainer throw clears
      // after 80. Leave six ticks on each clock for the silk to catch up.
      let ally = side > 0
      let age = (ally ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32) - back
      let t = ally ? age * (74.0 / 28.0) : age
      if t < 74 {
        m.enter(max(0, t), depth: ally ? 0.55 : 1)
        busy = 1 - smooth(t, 50, 74)
      }
    }
    if cheer > 0 {
      m.triumph(cheer)
      busy = max(busy, pulse(cheer, 0, 10, 66, 88))
    }
    m.idle(event.tick - ago, 1 - busy)
    return (m, stage, recall)
  }

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }
  private static func neck(_ m: Motion) -> (links: [Q], skull: Q) {
    let a = turn(m.low / 5), b = turn(m.high / 5)
    let links = (0..<10).map { $0 < 5 ? a : b }
    var world = still
    for q in links { world = world * q }
    return (links, world.inverse * turn(m.face) * part(world, 1 - m.level))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 329, joints.count == 57, joints[0].name == "Belly", joints[skull].name == "Skull",
      joints[15].name == "LVeil0", joints[32].name == "RFeeler0", joints[coil].name == "Coil1",
      joints[fan].name == "Fan", joints[56].name == "Tip99"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let side: Float = event.ally.species == species ? 1 : -1
    let (m, stage, recall) = pose(event, side, ago: 0)
    let (past, _, _) = pose(event, side, ago: 6)
    let bend = neck(m)
    var local = [Q](repeating: still, count: joints.count)
    for i in 0..<10 { local[i + 1] = bend.links[i] }
    local[skull] = bend.skull
    local[12] = Q(angle: 0.32 * max(0, min(1, m.lip)), axis: x)

    // The skull's turn in the world is face alone. Silk hangs straight down
    // from it, and lags behind where it was a moment ago.
    let head = turn(m.face), late = head.inverse * turn(past.face)
    // Where the head comes down the veils meet the ground and lie back along it.
    var world = still, height = joints[1].pivot
    for i in 1...10 {
      world = world * local[i]
      height += world.act(joints[i + 1].pivot - joints[i].pivot)
    }
    let lie = max(acos(max(0, min(1, (height.y - 0.12) / 0.72))), 1.35 * m.stream)
    let sway = Q(angle: 1.6 * (past.low.x + past.high.x - m.low.x - m.high.x), axis: x)
    for (root, s) in [(15, Float(1)), (26, -1)] {
      let out = max(-0.3, min(1, m.veil))
      local[root] = part(head.inverse, 0.55) * part(late, 0.5) * Q(angle: s * (0.12 * out + 0.15 * lie), axis: z)
        * Q(angle: 0.62 * lie, axis: x)
      for i in 1...4 {
        local[root + i] = part(late, 0.22) * part(sway, 0.16) * Q(angle: s * 0.09 * out, axis: z)
          * Q(angle: 0.05 * out + 0.11 * lie, axis: x)
      }
    }
    for (root, s) in [(21, Float(1)), (32, -1)] {
      let up = max(-0.6, min(1, m.feeler))
      local[root] = part(late, 0.35) * Q(angle: s * 0.16 * up, axis: z)
      for i in 1...4 {
        local[root + i] = part(late, 0.30) * part(sway, 0.12) * Q(angle: s * 0.08 * up, axis: z)
      }
    }

    // Raised about the level axis across the tail. Never pressed into the turf.
    let along = joints[51].pivot - joints[fan].pivot
    let over = normalize(cross(V(along.x, 0, along.z), y))
    let raise = max(0, min(0.75, m.tail.x)), swing = m.near * max(-0.3, min(0.3, m.tail.y))
    for (i, k) in [(45, Float(0.16)), (46, 0.24), (47, 0.24), (48, 0.36)] {
      local[i] = Q(angle: k * raise, axis: over) * Q(angle: k * swing, axis: y)
    }
    if m.swim.x > 0.001 {
      // Degrees that take the bend out of every link: the loop runs out to the side,
      // and rises and dips through the water like the back of a sea serpent.
      let bends: [Float] = [-28, -33, -40, -29, -28, -25, -22, -14, -20]
      var before: Float = 0
      for (n, d) in bends.enumerated() {
        let link = joints[38 + n].pivot - joints[37 + n].pivot, across = normalize(cross(y, V(link.x, 0, link.z)))
        let rise = (0.42 + 0.07 * Float(n)) * sin(0.95 * Float(n) + 0.5 - m.swim.y)
        let bend = part(Q(angle: d * .pi / 180, axis: y) * Q(angle: before - rise, axis: across), m.swim.x)
        before = rise
        local[37 + n] = bend * local[37 + n]
      }
    }
    // The four rays fan about their own face: outer ones travel, inner follow.
    let sheet = normalize(cross(joints[49].pivot - joints[fan].pivot, joints[55].pivot - joints[fan].pivot))
    let open = max(-0.9, min(1.3, m.spread))
    for (i, k) in [(49, Float(-0.02)), (51, 0.03), (53, 0.08), (55, 0.13)] {
      local[i] = Q(angle: k * open, axis: sheet)
      local[i + 1] = Q(angle: 0.5 * k * open, axis: sheet)
    }

    var result = [M]()
    result.reserveCapacity(joints.count)
    for (joint, q) in zip(joints, local) {
      var a = M(q)
      a.columns.3 = SIMD4(joint.pivot - q.act(joint.pivot), 1)
      result.append(joint.parent < 0 ? a : result[joint.parent] * a)
    }

    // The shared moves hop and pitch an animal about its soles. A loop lying
    // on the ground slides at most, so take that out and close on the target.
    let size = max(0.05, stage.scale), forward = SIMD2<Float>(0.8, -0.6) * side
    let keep = max(recall, m.hop, stage.lift < 0 ? 1 : 0)
    var move = y * (stage.lift / size * (keep - 1)) + m.shift
    if m.reach > 0 {
      let tip = result[skull] * SIMD4(snout, 1)
      let gap = 2.06 - tip.z - dot(stage.position, forward) / size
      move.z += max(-0.6, min(0.6, gap)) * m.reach
    }
    let upright = Q(angle: -stage.tilt, axis: x)
    var root = M(upright)
    root.columns.3 = SIMD4(upright.act(move), 1)
    return result.map { root * $0 }
  }
}
