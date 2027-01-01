import simd

// Regular #295 after skin295.mjs. Everything is staged in the lane, feet on
// the ground, then carried back into the pose the battle hands to the mesh.
// Exploud is a steam organ on legs: a breath is drawn in through the pipes
// one rank after another, held in the belly, and let go through the jaws
// with the two tail horns swung up behind it. It never hurries.
enum ExploudRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0)
  private static let y = V(0, 1, 0)
  private static let z = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // One thump and its dying rebound. Loose parts hear about it late.
  private static func ring(_ t: Float, _ rate: Float = 0.42, _ life: Float = 13) -> Float {
    t <= 0 ? 0 : sin(rate * t) * exp(-t / life)
  }

  // The bind has the upper arm straight out and the forearm straight ahead,
  // palm down. drop lowers the arm, swing brings it forward, roll tips the
  // forearm down, open unfolds the elbow, wrist and curl press downward.
  private struct Arm {
    var drop: Float, swing: Float, roll: Float
    var open: Float, wrist: Float, curl: Float

    init(_ drop: Float, _ swing: Float, _ roll: Float, _ open: Float, _ wrist: Float, _ curl: Float) {
      self.drop = drop
      self.swing = swing
      self.roll = roll
      self.open = open
      self.wrist = wrist
      self.curl = curl
    }

    mutating func aim(_ w: Float, _ a: Arm) {
      drop += (a.drop - drop) * w
      swing += (a.swing - swing) * w
      roll += (a.roll - roll) * w
      open += (a.open - open) * w
      wrist += (a.wrist - wrist) * w
      curl += (a.curl - curl) * w
    }

    static let hang = Arm(0.86, 0.10, 0.52, 0.16, 0.20, 0.42)
    static let brace = Arm(0.66, 0.42, -0.42, 0.02, 0.30, 1.15)
    static let flare = Arm(0.30, -0.36, -0.34, 0.62, -0.62, -0.12)
    static let hoist = Arm(-0.42, 0.06, -0.95, 0.30, -0.15, 1.10)
    static let limp = Arm(0.98, -0.14, 0.62, 0.95, 0.35, 0.30)
  }

  // Ranks of pipes from the jaw up: low, side, top, crown.
  private struct Motion {
    var shift = V(0, -0.030, 0)
    var hips = V.zero
    var chest = V.zero
    var head = V.zero
    var jaw: Float = -0.11
    var tongue: Float = 0
    var belly: Float = 0
    var brow: Float = 0
    var snarl: Float = 0
    var flap: Float = 0
    var pipes = SIMD4<Float>.zero  // breath through each rank
    var splay = SIMD4<Float>.zero  // and how far each one stands off
    var twist: Float = 0  // one side of the head ahead of the other
    var vents: Float = 0
    var tail = V.zero  // pitch at the root, spread, curl toward the bell
    var wag: Float = 0
    var horns: Float = 0
    var lead = Arm.hang, far = Arm(0.92, 0.02, 0.44, 0.10, 0.26, 0.50)
    // Personal steps, on top of whatever ground the performance covers.
    var stamp: Float = 0, scuff: Float = 0
    var heel: Float = 0
    var sit: Float = 0
    var leap: Float = 0

    // Idling like an engine. The ranks fill in turn, the belly takes it, and
    // the horns behind let it out as a chuff. In between it glares about,
    // tries its pipes one at a time, and shifts its great weight.
    init(_ tick: Int, _ free: Float) {
      let t = Float(tick % 720)
      let b = Float(tick % 144) / 144
      let fill = smooth(b, 0, 0.44) * (1 - smooth(b, 0.52, 0.90))
      let late = smooth(b, 0.10, 0.54) * (1 - smooth(b, 0.60, 0.98))
      let chuff = pulse(b, 0.52, 0.60, 0.64, 0.86) * free
      belly = (0.75 * fill - 0.2) * free
      shift.y += 0.012 * fill * free
      chest.x += (-0.040 * fill + 0.014) * free
      head.x += (0.030 * late - 0.012) * free
      jaw += (0.045 * (1 - late) + 0.05 * chuff) * free
      tongue += 0.14 * late * free
      lead.drop -= 0.060 * late * free
      far.drop -= 0.070 * late * free
      lead.roll -= 0.050 * late * free
      for i in 0..<4 {
        let at = 0.07 * Float(i)
        pipes[i] += 0.34 * pulse(b, at, at + 0.14, at + 0.18, at + 0.36) * free
      }
      vents += (0.5 * fill - 0.6 * chuff) * free
      tail.x += (0.050 * late - 0.035) * free
      horns += 0.55 * chuff
      tail.z += 0.05 * chuff

      // The glare travels: eyes and brow first, then the whole head swings
      // like a turret, and the horns counterweight it.
      let look = pulse(t, 104, 138, 190, 226) * free
      let back = pulse(t, 206, 240, 268, 304) * free
      let glare = pulse(t, 92, 112, 272, 300) * free
      head += V(0.03, 0.26, -0.04) * look + V(0.02, -0.20, 0.03) * back
      chest.y += 0.11 * look - 0.09 * back
      brow += 0.8 * glare
      snarl += 0.45 * pulse(t, 150, 164, 182, 200) * free
      wag += -0.10 * pulse(t, 112, 150, 196, 240) * free + 0.08 * pulse(t, 214, 250, 276, 318) * free

      // Four notes, low to high, one rank each. The head nods to them.
      for (i, at) in ([352, 370, 388, 406] as [Float]).enumerated() {
        let puff = pulse(t, at, at + 4, at + 7, at + 16) * free
        let kick = ring(t - at - 2, 0.5, 8) * free
        pipes[i] += 0.95 * puff
        splay[i] += 0.55 * kick
        belly -= 0.26 * puff
        head.x -= 0.028 * Float(i) * puff
        jaw += 0.045 * puff
        vents -= 0.4 * puff
      }
      let draw = pulse(t, 322, 344, 348, 356) * free
      belly += 0.7 * draw
      chest.x -= 0.05 * draw

      // Weight comes off one foot, and the whole animal settles through the
      // other as it lands. The horns arrive last of all.
      let up = pulse(t, 516, 536, 541, 550) * free
      let thud = ring(t - 550, 0.44, 11) * free
      stamp = max(stamp, 0.85 * up)
      shift += V(-0.052, 0.004, 0) * up - V(0, 0.036, 0) * thud
      hips.z += 0.050 * up
      chest += V(-0.03 * up + 0.060 * thud, 0, -0.070 * up)
      head.x += 0.050 * ring(t - 553, 0.44, 11) * free
      belly -= 0.5 * thud
      jaw += 0.04 * thud
      tail.x += (0.10 * ring(t - 556, 0.36, 15) + 0.05 * up) * free
      for i in 0..<4 { splay[i] += 0.30 * ring(t - 551 - Float(i), 0.6, 9) * free }
      lead.drop -= 0.10 * up
      let roll = pulse(t, 604, 630, 640, 676) * free
      head.z += 0.10 * roll
      head.y -= 0.06 * roll
      jaw += 0.07 * roll
      tongue += 0.3 * roll
      lead.aim(0.45 * roll, .brace)
    }

    // The body of every shout. draw fills the ranks from the jaw upward,
    // voice empties the lot with the horns brought to bear.
    mutating func shout(draw: Float, voice: Float, buzz t: Float, lift: Float = 0.5) {
      let hum = sin(t)
      shift += V(0, -0.020, -0.040) * draw + V(0, -0.006, 0.040) * voice
      hips.x -= 0.05 * draw
      chest.x += -0.10 * draw + (0.09 - 0.24 * lift) * voice
      head.x += 0.13 * draw - (0.10 + 0.24 * lift) * voice
      jaw += -0.09 * draw + 0.42 * voice + 0.018 * hum * voice
      belly += 1.15 * draw - (0.85 - 0.12 * hum) * voice
      tongue += -0.10 * draw + 0.55 * voice + 0.12 * hum * voice
      flap += hum * voice
      snarl += voice
      brow += 0.5 * draw + 0.9 * voice
      for i in 0..<4 {
        let k = Float(i)
        let mine = min(1, max(0, draw * 1.6 - 0.2 * k))
        pipes[i] += -0.45 * mine + (0.55 + 0.45 * sin(t - 0.9 * k)) * voice
        splay[i] += -0.30 * mine + (0.62 + 0.12 * sin(t - 0.9 * k)) * voice
      }
      vents += 0.8 * draw + (0.3 + 0.7 * sin(t - 4.2)) * voice
      tail += V(-0.10, 0.02, -0.06) * draw + V(0.20, 0.10, 0.22) * voice
      horns += -0.35 * draw + (0.62 + 0.38 * sin(t - 3.4)) * voice
    }

    mutating func call(_ b: BattleBeat, _ weight: Float) {
      let t = b.age * (215 / (b.status ? b.statusDuration : 215))
      let name = b.move.rawValue
      switch name {
      case "leer", "block", "taunt":
        // Lowers its head and simply shows the size of the opening.
        let lean = pulse(t, 18, 62, 150, 200) * weight
        let creep = pulse(t, 70, 128, 150, 200) * weight
        shift += V(0, -0.060, 0.050) * lean
        chest.x += 0.15 * lean
        head += V(-0.05, 0, 0) * lean + V(0.02, 0, -0.09) * creep
        jaw += -0.10 * lean + 0.20 * creep
        brow += 1.1 * lean
        snarl += creep
        belly -= 0.4 * lean
        tail += V(0.14, 0.12, 0.10) * lean
        for i in 0..<4 {
          splay[i] += 0.5 * lean
          pipes[i] += 0.28 * creep * sin(t * 0.62 - 0.8 * Float(i))
        }
        lead.aim(lean, name == "block" ? .flare : .brace)
        far.aim(lean, name == "block" ? .flare : .brace)
      case "roar", "growl":
        // Two syllables on the performance's own fronts, 78 and 98.
        let big: Float = name == "roar" ? 1 : 0.72
        let draw = pulse(t, 26, 62, 66, 78) * weight
        let first = pulse(t, 69, 79, 86, 95) * weight
        let second = pulse(t, 90, 99, 130, 166) * weight
        shout(draw: draw, voice: big * max(0.85 * first, second), buzz: t * 1.21, lift: 0.08)
        shift.y -= 0.040 * (ring(t - 80, 0.45, 10) + ring(t - 100, 0.45, 10)) * weight
        lead.aim(draw, .brace)
        far.aim(draw, .brace)
        lead.aim(max(first, second), .flare)
        far.aim(max(first, second), .flare)
      case "screech", "supersonic", "sonic boom":
        // Played on the high ranks. The jaw only cracks open, the head comes
        // down and points every pipe on it across the lane.
        let cock = pulse(t, 14, 44, 60, 76) * weight
        let send = pulse(t, 64, 77, 134, 170) * weight
        shout(draw: 0.8 * cock, voice: 0.55 * send, buzz: t * 1.8, lift: 0.10)
        chest += V(0.13, 0.04 * sin(t * 0.21), 0) * send
        head += V(0.22, 0, 0.03 * sin(t * 0.63)) * send
        jaw -= 0.08 * send
        pipes += SIMD4(-0.2, 0.1, 0.45, 0.6) * send
        splay += SIMD4(-0.3, -0.5, -0.7, -1.0) * send
        lead.aim(max(cock, send), .brace)
        far.aim(max(cock, send), .brace)
      case "howl", "bulk up", "focus energy", "swords dance", "dragon dance":
        // Plants, swells, then stands the note straight up and holds it.
        let draw = pulse(t, 12, 50, 58, 74) * weight
        let voice = pulse(t, 60, 80, 146, 190) * weight
        let throb = sin(t * 0.46)
        shout(draw: draw, voice: voice * (0.92 + 0.08 * throb), buzz: t * 1.13, lift: 1)
        chest.y += 0.05 * sin(t * 0.12) * voice
        head.y += 0.08 * sin(t * 0.12 - 0.5) * voice
        tail += V(-0.06, 0.10, 0.10) * voice
        lead.aim(draw, .brace)
        far.aim(draw, .brace)
        let fists = Arm(0.62, -0.30, 0.10, 0.45, 0.1, 1.2)
        lead.aim(voice, name == "howl" ? fists : .hoist)
        far.aim(voice, name == "howl" ? fists : .hoist)
        lead.drop += 0.035 * throb * voice
        far.drop += 0.035 * throb * voice
      case "earthquake", "magnitude":
        // One flat-footed hop. Everything it weighs arrives at once.
        let load = pulse(b.age, 24, 62, 66, 74) * weight
        let up = arc(b.age, 68, 92) * weight
        let thud = ring(b.age - 92, 0.40, 15) * weight
        let hum = pulse(b.age, 92, 98, 170, 214) * weight * (1 - smooth(b.impact, 8, 30))
        leap = 0.26 * up
        shift.y -= 0.085 * load + 0.085 * thud
        chest.x += 0.10 * load - 0.10 * up + 0.14 * thud
        head.x += 0.08 * load + 0.08 * ring(b.age - 95, 0.40, 14) * weight
        belly += 0.8 * load - 1.1 * thud
        tail.x += -0.06 * load + 0.16 * up + 0.22 * ring(b.age - 97, 0.34, 16) * weight
        brow += max(load, hum)
        jaw += 0.12 * hum
        shift.x += 0.004 * sin(b.age * 1.9) * hum
        for i in 0..<4 { pipes[i] += 0.4 * sin(b.age * 1.1 - 0.9 * Float(i)) * hum }
        lead.aim(load, .brace)
        far.aim(load, .brace)
        lead.aim(up, .hoist)
        far.aim(up, .hoist)
        lead.aim(0.8 * hum, Arm(0.95, 0.1, 0.35, 0.3, 0.1, 1.2))
        far.aim(0.8 * hum, Arm(0.95, 0.1, 0.35, 0.3, 0.1, 1.2))
      case "rest", "recover", "yawn", "refresh":
        let yawn = pulse(t, 14, 54, 74, 104) * weight
        let down = pulse(t, 78, 122, 168, 206) * weight
        let snore = sin(t * 0.20) * down
        shout(draw: 0.5 * pulse(t, 2, 26, 34, 52) * weight, voice: 0.72 * yawn, buzz: 0, lift: 0.75)
        lead.aim(yawn, Arm(-0.10, 0.45, -1.25, -0.35, 0.3, 0.9))
        if name != "yawn" {
          sit += 0.94 * down
          chest.x += 0.14 * down - 0.03 * snore
          head.x += 0.20 * down
          jaw += (0.05 + 0.05 * snore) * down
          belly += 0.75 * snore
          for i in 0..<4 {
            pipes[i] += 0.32 * sin(t * 0.20 - 0.7 * Float(i)) * down
            splay[i] += -0.25 * down
          }
          horns += 0.3 * snore
          lead.aim(down, .limp)
          far.aim(down, .limp)
        }
      default:
        if b.targetsSelf {
          // Anything that toughens or calls the weather: pressure builds
          // until the whole animal shakes, let go as one blast upward.
          let clench = pulse(t, 14, 58, 104, 122) * weight
          let blast = pulse(t, 108, 120, 138, 168) * weight
          shout(draw: clench, voice: 0.85 * blast, buzz: t * 1.2, lift: 0.8)
          shift.y -= 0.040 * clench
          shift.x += 0.004 * sin(t * 1.7) * clench
          lead.aim(clench, .brace)
          far.aim(clench, .brace)
          lead.aim(blast, .flare)
          far.aim(blast, .flare)
        } else if b.ranged {
          // Any breath, beam or bolt leaves by the mouth. Stay loaded until
          // the launch, and keep the stream alive while damage is pending.
          let sip = b.move == .absorb
          let open = sip ? b.siphon : pulse(b.age, 84, 104, 238, 262) * (1 - smooth(b.impact, 8, 30))
          let draw = pulse(b.age, 14, 64, 78, 98) * weight
          shout(draw: draw, voice: (sip ? 0.55 : 0.95) * open * weight, buzz: b.age * 1.05, lift: 0.04)
          shift += V(0, -0.02, 0.02) * open * weight
          lead.aim(draw, .brace)
          far.aim(draw, .brace)
          lead.aim(open * weight, .flare)
          far.aim(open * weight, .flare)
          let kick = pulse(b.impact, 0, 3, 5, 17) * weight
          chest.x -= 0.09 * kick
          head.x += 0.06 * kick
          tail.x -= 0.16 * ring(b.impact, 0.42, 11) * weight
        } else {
          let draw = pulse(t, 20, 58, 66, 80) * weight
          let voice = pulse(t, 68, 82, 142, 180) * weight
          shout(draw: draw, voice: voice, buzz: t * 1.2, lift: 0.35)
          lead.aim(voice, .flare)
          far.aim(voice, .flare)
        }
      }
    }

    // Where a strike's weight arrives relative to the damage write.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .pound: return 4
      case .tackle: return b.side < 0 ? 5 : 0
      case .headbutt, .facade: return 6
      case .rockSmash, .bide: return 8
      case .astonish: return 3
      default: return 4
      }
    }

    mutating func strike(_ b: BattleBeat, _ weight: Float, _ air: Float) {
      let t = b.performanceAge
      let name = b.move.rawValue
      let hit = b.impact - (b.move == .pound || b.move == .tackle ? 0 : Self.delay(b) - 3)
      let gone = 1 - smooth(b.impact, 16, 33)
      let snap = b.missed ? 0 : smooth(b.contact ?? 0, 0, Self.delay(b) + 1)
      let wind = pulse(t, 12, 74, 900, 901) * weight * (1 - snap)
      let blow = snap * (1 - smooth(hit, 6, 18)) * weight
      let after = ring(hit, 0.40, 10) * weight * gone
      let land = ring(b.impact - 29, 0.42, 8) * weight

      switch name {
      case "astonish", "bite", "crunch":
        // Comes in low with the lid shut, then the whole head opens.
        let sneak = pulse(b.age, 20, 58, 900, 901) * weight * (1 - snap)
        let shut = name == "astonish" ? 0 : smooth(hit, 2, 6) * blow
        shout(draw: 0.8 * sneak, voice: 1.05 * blow * (1 - shut), buzz: hit * 1.3, lift: 0.12)
        shift.y -= 0.050 * sneak
        chest.x += 0.12 * sneak + 0.10 * shut
        head.x += -0.06 * sneak + 0.16 * shut
        jaw -= 0.16 * shut
        for i in 0..<4 { splay[i] -= 0.5 * sneak }
        lead.aim(sneak, .brace)
        far.aim(sneak, .brace)
        lead.aim(blow, .flare)
        far.aim(blow, .flare)
      case "headbutt", "facade", "tackle", "quick attack", "double edge", "strength", "rollout", "take down", "body slam":
        // Chin tucked, pipes laid back, belly and crown first.
        let ram = max(blow, 0.62 * air * wind)
        shout(draw: 0.62 * wind, voice: 0.36 * blow, buzz: hit * 1.2, lift: 0)
        shift += V(0, -0.055, -0.05) * wind * (1 - air) + V(0, -0.02, 0.07) * blow
        hips.x += 0.08 * ram
        chest += V(0.24, 0, 0) * ram + V(-0.06, 0.09, 0) * wind * (1 - air)
        head.x += 0.28 * ram - 0.09 * after
        jaw -= 0.14 * ram
        tail.x += 0.16 * ram - 0.20 * after
        for i in 0..<4 { splay[i] += 0.9 * ram - 0.7 * after }
        lead.aim(max(wind, ram), Arm(0.70, -0.52, 0.30, 0.50, 0.1, 1.1))
        far.aim(max(wind, ram), Arm(0.70, -0.52, 0.30, 0.50, 0.1, 1.1))
      case "stomp", "low kick", "double kick":
        // A foot comes up as high as that belly allows, and comes down.
        stamp = max(stamp, 1.75 * wind * (1 - blow))
        shout(draw: 0.7 * wind, voice: 0.6 * blow, buzz: hit * 1.2, lift: 0.15)
        shift += V(-0.075, 0.010, -0.03) * wind - V(0, 0.070, 0) * blow
        hips.z += 0.10 * wind
        chest += V(-0.12, 0, -0.10) * wind + V(0.22, 0, 0) * blow
        tail.x += 0.14 * blow
        lead.aim(wind, .hoist)
        far.aim(wind, .flare)
        lead.aim(blow, .brace)
      default:
        // An overhand club with one long forearm, the far one kept in
        // guard. Two-handed blows bring both down like a pair of mauls.
        let pair = b.move == .rockSmash || name == "mega punch" || b.move == .bide
        let single: Float = pair ? 0 : 1
        let high = Arm(-0.92, -0.05, -1.05, 0.42, -0.2, 1.2)
        let club = Arm(0.16, 1.05, 0.30, 1.05, 0.15, 1.25)
        shout(draw: 0.7 * wind, voice: 0.55 * blow, buzz: hit * 1.2, lift: 0.05)
        shift += V(0, -0.040, -0.03) * wind * (1 - air) + V(0, -0.050, 0.05) * blow
        chest += V(-0.13, -0.22 * single, 0) * wind + V(0.22, 0.32 * single, 0) * blow
        head += V(0.06, 0.12 * single, 0) * wind + V(-0.04, -0.14 * single, 0) * blow
        wag += (-0.12 * wind + 0.20 * blow - 0.10 * after) * single
        tail.x += 0.10 * blow - 0.14 * after
        for i in 0..<4 { splay[i] += 0.4 * blow - 0.5 * after }
        lead.aim(wind, high)
        far.aim(wind, single > 0 ? .brace : high)
        lead.aim(blow, club)
        far.aim(blow, single > 0 ? .flare : club)
      }
      shift.y -= 0.050 * land
      chest.x += 0.08 * land
      tail.x += 0.18 * ring(b.impact - 32, 0.36, 11) * weight
      for i in 0..<4 { splay[i] += 0.4 * ring(b.impact - 31 - Float(i), 0.55, 8) * weight }
      belly -= 0.6 * land

      if b.missed {
        // All that weight and nothing in the way of it.
        let trip = pulse(b.age, 60, 92, 102, 138)
        let mill = b.age * 0.30
        chest += V(0.24, 0.20, 0.14) * trip
        head.x += 0.10 * trip
        jaw += 0.16 * trip
        tail.x += 0.20 * trip
        lead.aim(trip, Arm(0.1 + 0.5 * sin(mill), 0.4 * cos(mill), -0.3, 0.5, 0, 0))
        far.aim(trip, Arm(0.1 - 0.5 * sin(mill), -0.4 * cos(mill), -0.3, 0.5, 0, 0))
        heel += 0.35 * trip
      }
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float) {
      let t = b.impact
      let sound = ["growl", "roar", "screech", "supersonic"].contains(b.move.rawValue)
      if b.missed {
        let slip = pulse(b.age, 44, 78, 96, 138)
        shift.y -= 0.035 * slip
        chest += V(0.08, 0.16, 0.13) * slip
        tail.y += 0.08 * slip
        lead.aim(slip, .brace)
        // A short snort through the high pipes as it goes by.
        let snort = pulse(b.age, 100, 106, 112, 128)
        pipes += SIMD4(0, 0.3, 0.9, 1.0) * snort
        jaw += 0.05 * snort
        snarl += snort
        return
      }
      if (b.status || b.move == .absorb) && !b.knockout {
        // Other people's noise only offends it. The pipes clamp shut.
        let p = b.targetsSelf ? 0 : b.pressure * weight
        let shake = sin(b.age * 0.9) * p
        chest += V(-0.07 * p, 0, 0.02 * shake)
        head += V(0.12 * p, 0.03 * shake, 0.04 * shake)
        jaw -= 0.07 * p
        brow += p
        for i in 0..<4 {
          pipes[i] -= (sound ? 0.8 : 0.45) * p
          splay[i] += (sound ? 1.0 : 0.4) * p
        }
        vents -= 0.6 * p
        tail.x -= 0.05 * p
        lead.aim(p, .brace)
        far.aim(p, .brace)
        return
      }
      let guardUp = pulse(b.performanceAge, 70, 150, 900, 901) * weight * (1 - smooth(t, 0, 4))
      shift.y -= 0.026 * guardUp
      chest.x += 0.06 * guardUp
      brow += 0.8 * guardUp
      lead.aim(0.75 * guardUp, .brace)
      far.aim(0.6 * guardUp, .brace)

      // The belly takes it and the wind goes out through every pipe at
      // once, jaw to crown. Then the horns swing in and it catches itself.
      let h = t - (b.move == .tackle || b.move == .pound ? 2 : 5)
      let shock = pulse(h, 0, 4, 6, 15)
      let whip = pulse(h, 2, 8, 10, 20)
      let hold = pulse(h, 12, 19, 22, 32)
      let keep: Float = b.knockout ? 0 : 1
      shift += V(0, -0.012, -0.040) * shock - V(0, 0.045, 0) * hold * keep
      hips.x -= 0.05 * shock
      chest += V(-0.14, 0.14, 0.04) * shock + V(0.13, -0.05, 0) * hold * keep
      head += V(-0.18, 0.12, 0.08) * whip + V(0.12, 0, 0) * hold * keep
      jaw += 0.24 * shock + 0.10 * whip - 0.04 * hold
      tongue += 0.5 * whip
      belly -= 1.2 * shock - 0.5 * hold
      flap += sin(t * 1.5) * whip
      for i in 0..<4 {
        let k = Float(i)
        pipes[i] += 1.1 * pulse(h, 1.5 * k, 3 + 1.5 * k, 5 + 1.5 * k, 14 + 1.5 * k)
        splay[i] += 0.8 * ring(h - k, 0.5, 9)
      }
      vents += 0.9 * shock
      horns += 0.9 * pulse(h, 5, 9, 12, 22)
      tail.x += 0.20 * ring(h - 3, 0.34, 13)
      lead.aim(shock, Arm(0.25, 0.3, -0.5, 0.5, -0.4, 0))
      far.aim(shock, Arm(0.25, 0.1, -0.5, 0.5, -0.4, 0))
      lead.aim(hold * keep, .brace)

      if b.knockout {
        // One last breath goes in and no sound comes out. The legs fold, it
        // sits down hard against its own horns, and the pipes run out of
        // steam one rank after another, crown last.
        let gasp = pulse(t, 13, 19, 20, 26)
        let fall = smooth(t, 18, 32)
        let bump = ring(t - 32, 0.5, 8)
        let fold = smooth(t, 31, 52)
        belly += 0.8 * gasp
        jaw += 0.16 * gasp
        sit += fall
        shift.y -= 0.015 * bump
        belly += -0.7 * bump - 0.45 * fold
        chest += (V(0.19, -0.03, 0.05) - chest) * fold + V(0.09 * bump, 0, 0)
        head += (V(0.25, -0.05, 0.12) - head) * fold
        jaw += (0.10 - jaw) * fold
        tongue += (0.95 - tongue) * fold
        brow += (0.2 - brow) * fold
        tail += (V(0, 0.10, -0.10) - tail) * fall + V(0.10 * bump, 0, 0)
        for i in 0..<4 {
          let at = 36 + 6 * Float(i)
          let wheeze = pulse(t, at, at + 4, at + 6, at + 15)
          pipes[i] += (-0.55 - pipes[i]) * smooth(t, at + 5, at + 15) + 0.8 * wheeze
          splay[i] += ((i == 0 ? -0.5 : 1.15) - splay[i]) * smooth(t, at, at + 12)
        }
        horns *= 1 - fold
        vents += (-0.5 - vents) * fold
        lead.aim(smooth(t, 20, 38), .limp)
        far.aim(smooth(t, 24, 43), .limp)
      }
    }

    // Out of the ball: both feet at once, then the horns, then a word.
    mutating func arrive(_ t: Float, _ end: Float, _ own: Bool) {
      let air = pulse(t, -4, 4, end - 9, end)
      // The player's send-out clock stops seven frames after touchdown, so
      // that side only rides out the bump. The other gets its first word in.
      let fade = own ? 1 - smooth(t, end + 1, end + 7) : 1
      let bump = ring(t - end, 0.40, 11) * fade
      let blast: Float = own ? 0 : pulse(t, end + 9, end + 16, end + 27, end + 42)
      shift.y -= 0.085 * bump
      chest.x += -0.10 * air + 0.14 * bump
      head.x += 0.09 * ring(t - end - 2, 0.40, 11) * fade
      belly -= 1.1 * bump
      tail.x += 0.12 * air + 0.20 * ring(t - end - 4, 0.34, 13) * fade
      for i in 0..<4 { splay[i] += -0.5 * air + 0.7 * ring(t - end - Float(i), 0.5, 10) * fade }
      lead.aim(air, .hoist)
      far.aim(air, Arm(-0.1, 0, -0.7, 0.3, 0, 0.5))
      shout(draw: own ? 0 : pulse(t, end, end + 6, end + 9, end + 15), voice: 0.85 * blast, buzz: t * 1.2, lift: 0.3)
      lead.aim(blast, .flare)
      far.aim(blast, .flare)
    }

    // Plays itself out: four rising notes with a beat of the fist on each,
    // then the full organ with everything thrown open.
    mutating func celebrate(_ t: Float) {
      let on = pulse(t, 0, 8, 68, 81)
      for (i, hit) in ([9, 18, 27, 36] as [Float]).enumerated() {
        let puff = pulse(t, hit - 1, hit + 2, hit + 4, hit + 10)
        let thump = ring(t - hit, 0.55, 6)
        let odd = i % 2 == 1
        pipes[i] += 1.1 * puff
        splay[i] += 0.7 * thump
        belly -= 0.4 * puff
        head += V(-0.03 * Float(i), 0, odd ? 0.07 : -0.07) * puff
        shift.y -= 0.028 * thump
        chest.z += (odd ? 0.06 : -0.06) * puff
        jaw += 0.05 * puff
        horns += 0.5 * pulse(t, hit + 4, hit + 7, hit + 8, hit + 14)
        let raise = pulse(t, hit - 7, hit - 3, hit - 2, hit + 1)
        let fist = Arm(0.34, 0.35, -0.85, 0.05, 0, 1.2)
        if odd { far.aim(raise, fist) } else { lead.aim(raise, fist) }
      }
      let draw = pulse(t, 34, 42, 44, 50)
      let voice = pulse(t, 44, 51, 65, 79)
      shout(draw: draw, voice: voice, buzz: t * 1.2, lift: 0.9)
      lead.aim(draw, .brace)
      far.aim(draw, .brace)
      lead.aim(voice, .hoist)
      far.aim(voice, .hoist)
      lead.drop += 0.08 * sin(t * 0.8) * voice
      far.drop -= 0.08 * sin(t * 0.8) * voice
      brow -= 0.3 * on
    }
  }

  // Two rigid links with a preferred bend plane.
  private static func bend(_ a: V, _ b: V, _ target: V, _ pole: V) -> (Q, Q) {
    let n = normalize(target)
    let tangent = normalize(pole - n * dot(pole, n))
    let d = min(max(length(target), 0.09), length(a) + length(b) - 0.0002)
    let along = (length_squared(a) - length_squared(b) + d * d) / (2 * d)
    let first = n * along + tangent * sqrt(max(0, length_squared(a) - along * along))
    return (Q(from: normalize(a), to: normalize(first)), Q(from: normalize(b), to: normalize(n * d - first)))
  }

  // A foot stays on its print until the body has moved on, then crosses to
  // the next one. Being a function of the ground covered, it holds still
  // whenever the performance does. rise is the lift in the crossing.
  private static func walk(_ d: Float, _ stride: Float, _ phase: Float) -> (at: Float, rise: Float) {
    let u = d / stride + phase
    let k = floor(u)
    let f = (u - k - 0.7) / 0.3
    let cross = smooth(f, 0, 1)
    return (stride * (k + cross), 4 * cross * (1 - cross))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 47, joints[4].name == "Jaw", joints[15].name == "LTailA",
      joints[46].name == "RToes"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = own ? event.finish?.cheer ?? 0 : 0
    let end: Float = own ? 27 : 25
    let settled = end + (own ? 7 : 44)
    let entry = beat == nil && event.inBattle ? (own ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32) : 200

    // One gate for the idle. Anything authored owns the whole body.
    var weight: Float = 0
    var busy = max(pulse(cheer, 0, 6, 70, 81), entry < settled ? pulse(entry, -3, 3, settled - 6, settled) : 0)
    if let b = beat {
      let limit: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 34, limit)
      let recovered: Float = b.move == .absorb ? 1 : 1 - smooth(b.impact, 22, 37)
      busy = max(busy, smooth(b.age, 0, 16) * weight * (b.knockout ? 1 : recovered))
      if b.knockout && b.side == side { busy *= 1 - smooth(b.impact, 74, 89) }
    }
    var m = Motion(event.tick, 1 - busy)
    var stage = Pose(position: .zero, yaw: 0)
    var pace: Float = 0, dash: Float = 0
    let down = beat.map { $0.knockout && $0.side != side } ?? false
    if let b = beat {
      b.apply(&stage, actor: side)
      // A foot is only in the air while the ground is actually moving. Held
      // poses set it down where it is.
      var before = b, last = Pose(position: .zero, yaw: 0)
      before.age -= 2
      before.contact = b.contact.map { max(0, $0 - 2) }
      before.apply(&last, actor: side)
      pace = smooth(length(stage.position - last.position) + 0.3 * abs(stage.yaw - last.yaw), 0.002, 0.014)
      // Faster than those legs can turn over, it skims in one low bound.
      dash = b.status ? 0 : smooth(length(stage.position - last.position), 0.07, 0.20)
      let air = smooth(stage.lift, 0.08, 0.30)
      if b.side == side {
        if b.ranged || b.targetsSelf { m.call(b, weight) } else { m.strike(b, weight, air) }
        if b.knockout && cheer == 0 { m.celebrate((b.impact - 36) * 1.5) }
      } else {
        m.receive(b, weight)
      }
    } else if entry > -6 && entry < settled {
      m.arrive(entry, end, own)
    }
    if cheer > 0 { m.celebrate(cheer) }

    // Lane coordinates, +Z toward the other mark. Rocking the shell about
    // its base also raises it a little: that part is not a jump.
    let ahead = V2(0.8, -0.6) * side
    let ground = V(dot(stage.position, V2(ahead.y, -ahead.x)), 0, dot(stage.position, ahead))
    // A stomp is staged as a hop, but this one keeps its other foot down.
    let still = beat.map { ($0.status || $0.move == .stomp) && $0.side == side } ?? false
    let jump = max(stage.lift * smooth(stage.lift, 0.06, 0.17), 0.20 * dash)
    // Beaten, it is knocked up once, stays down, and only leaves with the fade.
    let late = beat?.impact ?? 0
    let hop = (down ? max(jump * (1 - smooth(late, 12, 21)), stage.lift * smooth(late, 38, 54)) : still ? 0 : jump) + m.leap
    let air = down && late > 30 ? 0 : max(dash, smooth(hop, 0.05, 0.24))
    let sit = min(1, max(0, m.sit))
    let calm = 1 - sit

    var q = Array(repeating: Q(angle: 0, axis: y), count: 47)
    var slide = Array(repeating: V.zero, count: 47)
    var swell = Array(repeating: V.one, count: 47)
    let lean = Q(angle: stage.yaw, axis: y) * Q(angle: 0.72 * stage.tilt * calm, axis: x)
    q[0] = lean * turn(m.hips * calm + V(-0.13, 0, 0) * sit)
    q[1] = q[0] * turn(m.chest)
    q[2] = q[0]
    q[3] = q[1] * turn(m.head)
    let jaw = min(0.46, max(-0.17, m.jaw))
    let flap = max(-1, min(1, m.flap))
    q[4] = q[3] * Q(angle: jaw, axis: x)
    q[5] = q[4] * Q(angle: -0.12 * m.tongue, axis: x)
    slide[5] = V(0, 0.010, 0.036) * m.tongue
    q[6] = q[4]
    slide[6] = V(0, -0.008 * m.snarl - 0.007 * flap, 0.004 * flap)
    q[7] = q[3] * Q(angle: -0.10 * m.snarl, axis: x)
    slide[7] = V(0, 0.018 * m.snarl + 0.004 * flap, -0.006 * m.snarl)
    let breath = max(-1.3, min(1.3, m.belly))
    swell[2] = V(1 + 0.050 * breath, 1 + 0.028 * breath, 1 + 0.070 * breath)
    slide[2] = V(0, -0.004, 0.022) * breath
    // A pipe with breath in it stands longer and wider, a spent one shrinks.
    let puff = simd_clamp(m.pipes, SIMD4(repeating: -0.9), SIMD4(repeating: 1.2))
    let splay = simd_clamp(m.splay, SIMD4(repeating: -1.2), SIMD4(repeating: 1.4))
    q[8] = q[3] * Q(angle: -0.17 * splay.w, axis: x)
    swell[8] = V(1 + 0.12 * puff.w, 1 + 0.10 * puff.w, 1 + 0.12 * puff.w)
    let vent = max(-1, min(1.2, m.vents))
    q[9] = q[1]
    slide[9] = V(0, 0.667, -0.745) * 0.020 * vent
    swell[9] = V(repeating: 1 + 0.10 * vent)
    q[10] = q[0]
    slide[10] = V(0, 0.517, -0.856) * 0.020 * vent
    swell[10] = V(repeating: 1 + 0.10 * vent)

    // Feet first. The pelvis may only be where both short legs reach.
    let rest = joints[0].pivot
    var root = rest + ground + m.shift + V(0, hop, 0)
    root += V(0, -0.20, -0.12) * sit
    if sit > 0 {
      // Sat down, the seat of that belly is what touches.
      var low: Float = 1
      for seat in [V(0, 0.244, 0.08), V(0, 0.29, -0.20), V(0.20, 0.28, 0.30), V(-0.20, 0.28, 0.30), V(0, 0.36, 0.55)] {
        low = min(low, root.y + q[0].act(seat - rest).y)
      }
      root.y += ((down ? hop : 0) + 0.046 + m.shift.y * 0.4 - low) * smooth(sit, 0.55, 1)
    }
    if air > 0 {
      // A belly flop lands on the belly. The nose stops short of the ground.
      let neck = q[0].act(joints[1].pivot - rest) + q[1].act(joints[3].pivot - joints[1].pivot)
      var nose: Float = 0.03
      for tip in [V(0, 1.17, 1.24), V(0, 1.26, 1.24), V(0, 1.10, 1.12)] {
        nose = min(nose, root.y + neck.y + q[7].act(tip - joints[3].pivot).y)
      }
      root.y += (0.03 - nose) * smooth(air, 0, 0.35)
    }
    var ankles = [V](), soles = [Q](), toes = [Float]()
    let leadLeft = !own
    func gait(_ lead: Bool) -> (z: (at: Float, rise: Float), x: (at: Float, rise: Float), spin: (at: Float, rise: Float), up: Float) {
      let z = walk(ground.z, 0.30, lead ? 0.5 : 0.15)
      let x = walk(ground.x, 0.22, lead ? 0.15 : 0.5)
      let spin = walk(stage.yaw, 0.62, lead ? 0.5 : 0.15)
      return (z, x, spin, pace * max(z.rise, x.rise, 0.7 * spin.rise))
    }
    let gaits = [gait(leadLeft), gait(!leadLeft)]
    // One of the two always carries the weight.
    let shared = min(gaits[0].up, gaits[1].up)
    for (k, s) in ([1, -1] as [Float]).enumerated() {
      let i = 11 + 18 * k
      let lead = (s > 0) == leadLeft
      let step = gaits[k]
      let raise = step.up - shared
      let lifted = lead ? m.stamp : m.scuff
      let face = Q(angle: step.spin.at, axis: y)
      let ankle0 = joints[i + 16].pivot
      let ball = joints[i + 17].pivot
      let heel = m.heel + 0.30 * raise
      let pitch = Q(angle: heel - 0.22 * lifted, axis: x)
      // Roll over the ball, so the claws never leave the print.
      var ankle = V(step.x.at, 0, step.z.at) + face.act(ball + pitch.act(ankle0 - ball))
      ankle.y += 0.080 * raise + 0.150 * lifted
      ankle.z += 0.030 * lifted
      let loose = root + q[0].act(ankle0 - rest + V(s * 0.01, 0.045, lead ? 0.045 : -0.05))
      let dangle = q[0] * Q(angle: 0.34, axis: x)
      ankle += (loose - ankle) * air * calm
      var sole = simd_slerp(face * pitch, dangle, air * calm)
      // Sat down: legs out in front, heels resting, gold pads showing.
      let out = ground + V(s * 0.60, 0.20, 0.42) + V(0, hop, 0)
      ankle += (out - ankle) * sit
      sole = simd_slerp(sole, lean * Q(angle: s * 0.16, axis: y) * Q(angle: -1.02, axis: x), sit)
      // Whatever the blend did, no claw goes through the floor.
      let toe = -heel * (1 - air) * calm
      let bed = down ? hop : 0
      var low = bed
      let heelTip = ankle.y + sole.act(V(s * 0.44, 0, -0.20) - ankle0).y
      let knuckle = ankle.y + sole.act(ball - ankle0).y
      low = min(low, heelTip)
      for claw in [V(s * 0.60, 0, 0.62), V(s * 0.82, 0, 0.55)] {
        low = min(low, knuckle + (sole * Q(angle: toe, axis: x)).act(claw - ball).y)
      }
      ankle.y += bed - low
      ankles.append(ankle)
      soles.append(sole)
      toes.append(toe)
    }
    for (k, ankle) in ankles.enumerated() {
      let i = 11 + 18 * k
      let hip = q[0].act(joints[i + 14].pivot - rest)
      let reach = length(joints[i + 15].pivot - joints[i + 14].pivot)
        + length(joints[i + 16].pivot - joints[i + 15].pivot) - 0.012
      let gap = V(ankle.x - root.x - hip.x, 0, ankle.z - root.z - hip.z)
      let top = ankle.y - hip.y + sqrt(max(0.012, reach * reach - length_squared(gap)))
      if root.y > top { root.y = top }
    }
    for (k, s) in ([1, -1] as [Float]).enumerated() {
      let i = 11 + 18 * k
      let hip = root + q[0].act(joints[i + 14].pivot - rest)
      let a = joints[i + 15].pivot - joints[i + 14].pivot
      let b = joints[i + 16].pivot - joints[i + 15].pivot
      let (thigh, shin) = bend(a, b, ankles[k] - hip, q[0].act(V(s * (0.62 + 0.3 * sit), 0.12 + 0.6 * sit, 1)))
      // The haunch is a ball of muscle. It rolls less than the bone in it.
      q[i + 14] = thigh
      q[i + 15] = shin
      q[i + 16] = soles[k]
      q[i + 17] = soles[k] * Q(angle: toes[k], axis: x)
    }

    for (k, s) in ([1, -1] as [Float]).enumerated() {
      let i = 11 + 18 * k
      let lead = (s > 0) == leadLeft
      q[i] = q[3] * turn(V(0.08 * m.brow, 0, s * 0.10 * m.brow))
      slide[i] = V(-s * 0.012, -0.022, 0.010) * m.brow
      let ahead = lead ? 1 + m.twist : 1 - m.twist
      q[i + 1] = q[3] * turn(V(-0.13 * splay.z, 0, -s * 0.17 * splay.z) * ahead)
      swell[i + 1] = V(1 + 0.13 * puff.z, 1 + 0.10 * puff.z, 1 + 0.13 * puff.z)
      q[i + 2] = q[3] * turn(V(0, s * 0.22 * splay.y, s * 0.10 * splay.y) * ahead)
      swell[i + 2] = V(1 + 0.12 * puff.y, 1 + 0.15 * puff.y, 1 + 0.15 * puff.y)
      q[i + 3] = q[3] * turn(V(0, s * 0.14 * splay.x, s * 0.20 * splay.x) * ahead)
      swell[i + 3] = V(repeating: 1 + 0.13 * puff.x)

      // The tail horns are heavy. Each length answers later and further out,
      // and none of it may drag through the ground.
      let sway = m.wag + (lead ? 0.02 : -0.02)
      let horn = max(-0.8, min(1.2, m.horns))
      swell[i + 6] = V(1 + 0.085 * horn, 1 + 0.085 * horn, 1 + 0.03 * horn)
      let spread = 0.05 + max(0, m.tail.y)
      let hipT = root + q[0].act(joints[i + 4].pivot - rest)
      var pitch = min(0.40, m.tail.x)
      let floorT = 0.010 + (down ? hop : 0)
      for _ in 0..<8 {
        // Away from its twin only: the two bells already stand side by side.
        q[i + 4] = q[0] * turn(V(pitch, -s * spread + 0.5 * sway, 0))
        q[i + 5] = q[i + 4] * turn(V(0.45 * pitch + 0.4 * m.tail.z, -s * 0.3 * spread + 0.3 * sway, 0))
        q[i + 6] = q[i + 5] * turn(V(0.25 * pitch + 0.6 * m.tail.z, 0.2 * sway, 0))
        let b = hipT + q[i + 4].act(joints[i + 5].pivot - joints[i + 4].pivot)
        let c = b + q[i + 5].act(joints[i + 6].pivot - joints[i + 5].pivot)
        let low = min(
          c.y + q[i + 6].act(V(s * 0.243, 0.955, -1.23) - joints[i + 6].pivot).y,
          c.y + q[i + 6].act(V(s * 0.243, 0.78, -0.80) - joints[i + 6].pivot).y,
          b.y + q[i + 5].act(V(s * 0.243, 0.50, -0.58) - joints[i + 5].pivot).y,
          hipT.y + q[i + 4].act(V(s * 0.243, 0.29, -0.22) - joints[i + 4].pivot).y)
        if low >= floorT { break }
        pitch += min(0.2, (floorT - low) / 0.9 + 0.004)
      }

      let arm = lead ? m.lead : m.far
      q[i + 7] = q[1] * turn(V(0, -s * 0.18 * arm.swing, -s * 0.22 * arm.drop))
      let fan = 0.13 * max(0, 1 - arm.curl)
      let floor = 0.012 + (down ? hop : 0)
      let chest = root + q[0].act(joints[1].pivot - rest)
      let clavicle = chest + q[1].act(joints[i + 7].pivot - joints[1].pivot)
      let shoulder = clavicle + q[i + 7].act(joints[i + 8].pivot - joints[i + 7].pivot)
      var drop = arm.drop, roll = arm.roll
      // Long forearms rest on the ground rather than reach through it.
      for _ in 0..<7 {
        q[i + 8] = q[1] * Q(angle: -s * arm.swing, axis: y) * Q(angle: -s * drop, axis: z) * Q(angle: roll, axis: x)
        q[i + 9] = q[i + 8] * Q(angle: s * arm.open, axis: y)
        q[i + 10] = q[i + 9] * Q(angle: arm.wrist, axis: x)
        let elbow = shoulder + q[i + 8].act(joints[i + 9].pivot - joints[i + 8].pivot)
        let palm = elbow + q[i + 9].act(joints[i + 10].pivot - joints[i + 9].pivot)
        var reach = palm.y - 0.10
        for f in 11...13 {
          let side = Float(f - 12)
          q[i + f] = q[i + 10] * Q(angle: s * fan * side, axis: y) * Q(angle: 1.15 * arm.curl, axis: x)
          let knuckle = palm + q[i + 10].act(joints[i + f].pivot - joints[i + 10].pivot)
          reach = min(reach, knuckle.y - 0.075, knuckle.y + q[i + f].act(V(0, 0, 0.14)).y - 0.055)
        }
        if min(reach, elbow.y - 0.10) >= floor { break }
        if elbow.y - 0.10 < floor { drop -= (floor + 0.10 - elbow.y) / 0.42 + 0.004 }
        if reach < floor { roll -= (floor - reach) / 0.62 + 0.004 }
      }
    }

    // Back out of the performance's own lift, travel, pitch and turn.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let home = ground + V(0, stage.lift, 0)
    var result = [simd_float4x4]()
    result.reserveCapacity(47)
    for (i, j) in joints.enumerated() {
      let pivot: V
      let rotation = undo * q[i]
      if j.parent < 0 {
        pivot = undo.act(root - home)
      } else {
        let p = result[j.parent] * SIMD4(j.pivot, 1)
        pivot = V(p.x, p.y, p.z) + rotation.act(slide[i])
      }
      var mat = simd_float4x4(rotation)
      mat.columns.0 *= swell[i].x
      mat.columns.1 *= swell[i].y
      mat.columns.2 *= swell[i].z
      let base = mat * SIMD4(j.pivot, 0)
      mat.columns.3 = SIMD4(pivot, 1) - base
      mat.columns.3.w = 1
      result.append(mat)
    }
    return result
  }
}
