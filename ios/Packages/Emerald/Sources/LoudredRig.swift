import simd

// Regular #294 after skin294.mjs. Everything is staged in the lane, feet on
// the ground, then carried back into the pose the battle hands to the mesh.
// The body is a loudspeaker: breath fills it, the mouth hinges, the two
// dishes aim, and their cones push air exactly when the voice does.
enum LoudredRig {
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
  private static func ring(_ t: Float, _ rate: Float = 0.55, _ life: Float = 15) -> Float {
    t <= 0 ? 0 : sin(rate * t) * exp(-t / life)
  }

  // drop is below horizontal, swing goes forward, elbow folds the long
  // forearm ahead of the belly. curl closes the three blunt fingers.
  private struct Arm {
    var drop: Float, swing: Float, elbow: Float
    var wrist: Float, curl: Float, roll: Float

    init(_ drop: Float, _ swing: Float, _ elbow: Float, _ wrist: Float, _ curl: Float, _ roll: Float = 0) {
      self.drop = drop
      self.swing = swing
      self.elbow = elbow
      self.wrist = wrist
      self.curl = curl
      self.roll = roll
    }

    mutating func aim(_ w: Float, _ a: Arm) {
      drop += (a.drop - drop) * w
      swing += (a.swing - swing) * w
      elbow += (a.elbow - elbow) * w
      wrist += (a.wrist - wrist) * w
      curl += (a.curl - curl) * w
      roll += (a.roll - roll) * w
    }

    static let hang = Arm(0.86, 0.12, 0.98, 0.12, 0.62)
    static let brace = Arm(0.52, 0.34, 1.62, -0.22, 1.12)
    static let flare = Arm(0.30, -0.42, 0.72, -0.34, 0.04, 0.2)
    static let hoist = Arm(-0.78, 0.18, 0.66, 0.1, 0.95)
    static let limp = Arm(1.02, 0.42, 0.44, 0.5, 0.3)
  }

  private struct Ear {
    var stalk = V.zero  // nod, swivel, splay
    var dish = V.zero
    var cone: Float = 0
  }

  private struct Motion {
    var shift = V(0, -0.028, 0)
    var hips = V(0.02, 0, 0)
    var chest = V.zero
    var head = V.zero
    var jaw: Float = -0.10
    var tongue: Float = 0
    var belly: Float = 0
    var cheeks: Float = 0
    var brow: Float = 0
    var flap: Float = 0
    var snarl: Float = 0
    var tail = V.zero
    var lead = Arm.hang, far = Arm(0.92, 0.02, 0.86, 0.18, 0.55)
    var near = Ear(), off = Ear()
    // Personal steps, on top of whatever ground the performance covers.
    var stamp: Float = 0, scuff: Float = 0
    var heel: Float = 0
    var sit: Float = 0
    var leap: Float = 0

    // Breath is never quite quiet. Between breaths Loudred listens with one
    // dish at a time, grumbles, and stamps when nobody answers.
    init(_ tick: Int, _ free: Float) {
      let t = Float(tick % 660)
      let b = Float(tick % 132) / 132
      let fill = smooth(b, 0, 0.42) * (1 - smooth(b, 0.50, 0.94))
      let late = smooth(b, 0.08, 0.52) * (1 - smooth(b, 0.58, 1))
      belly = (0.62 * fill - 0.2) * free
      shift.y += 0.010 * fill * free
      chest.x += (-0.046 * fill + 0.012) * free
      head.x += (0.028 * late - 0.01) * free
      jaw += (0.055 * (1 - late)) * free
      tongue += 0.12 * late * free
      lead.drop -= 0.075 * late * free
      far.drop -= 0.085 * late * free
      tail.x += 0.14 * late * free
      near.stalk.x += 0.035 * late * free
      off.stalk.x += 0.045 * fill * free

      // Something over there? First the dish, then the face agrees.
      let hear = pulse(t, 96, 112, 176, 200) * free
      let look = pulse(t, 121, 146, 182, 214) * free
      let catchBeat = (ring(t - 112, 0.62, 9) - 0.7 * ring(t - 200, 0.5, 9)) * free
      near.stalk += V(0.06, 0.62, -0.10) * hear
      near.dish += V(0.05, 0.34, 0) * hear + V(0, 0.16, 0.07) * catchBeat
      off.stalk += V(-0.05, 0.27, 0.09) * look
      head += V(-0.02, 0.20, -0.075) * look
      chest.y += 0.09 * look
      jaw -= 0.055 * look
      lead.aim(0.35 * look, .brace)

      // The other side gets a shorter, sceptical turn.
      let doubt = pulse(t, 252, 264, 296, 312) * free
      off.stalk.y -= 0.55 * doubt
      off.dish.y -= 0.31 * doubt
      head += V(0.03, -0.10, 0.06) * pulse(t, 262, 280, 298, 322) * free
      brow += 0.5 * doubt

      // A held grumble. Only the cones and the wet lip move at first.
      let store = pulse(t, 338, 372, 380, 392) * free
      let grumble = pulse(t, 380, 390, 430, 452) * free
      let buzz = sin(t * 1.21) * grumble
      cheeks += 0.55 * store
      belly += 0.8 * store - 0.42 * grumble
      jaw += -0.055 * store + 0.095 * grumble + 0.014 * buzz
      flap += 0.5 * buzz
      snarl += 0.5 * grumble
      brow += 0.7 * max(store, grumble)
      chest.x += -0.05 * store + 0.075 * grumble
      head.x += 0.05 * store - 0.03 * grumble
      near.cone += 0.55 * buzz
      off.cone += 0.55 * buzz
      near.dish.z += 0.02 * buzz

      // Two flat stamps, weight thrown over the other foot. The ears
      // whip forward on each landing and argue for a moment after.
      for hit: Float in [512, 548] {
        let up = pulse(t, hit - 22, hit - 9, hit - 6, hit) * free
        let thud = ring(t - hit, 0.58, 8) * free
        stamp = max(stamp, up)
        shift += V(-0.036, 0.006, 0) * up - V(0, 0.032, 0) * thud
        hips.z += 0.055 * up
        chest += V(-0.035 * up + 0.075 * thud, 0, -0.085 * up)
        head.x += 0.05 * ring(t - hit - 2, 0.5, 8) * free
        near.stalk += V(0.30, 0, 0.05) * ring(t - hit - 2, 0.62, 10) * free
        off.stalk += V(0.24, 0, -0.05) * ring(t - hit - 3, 0.56, 10) * free
        belly -= 0.5 * thud
        jaw += 0.05 * thud
        lead.drop -= 0.13 * up
        far.drop -= 0.08 * up - 0.06 * thud
      }
      brow += 0.45 * pulse(t, 486, 502, 552, 580) * free
    }

    // The body of every shout. draw fills the bellows, voice empties it.
    mutating func shout(draw: Float, voice: Float, buzz: Float, lift: Float = 0.5) {
      shift += V(0, -0.012, -0.032) * draw + V(0, 0.004, 0.030) * voice
      hips.x -= 0.05 * draw
      chest.x += -0.12 * draw + (0.05 - 0.21 * lift) * voice
      head.x += 0.11 * draw - (0.13 + 0.20 * lift) * voice
      jaw += -0.050 * draw + 0.31 * voice + 0.016 * buzz * voice
      belly += 1.15 * draw - 0.95 * voice
      cheeks += 0.95 * draw - 0.18 * voice
      tongue += -0.12 * draw + 0.42 * voice + 0.10 * buzz * voice
      flap += buzz * voice
      snarl += voice
      brow += 0.5 * draw + 0.75 * voice
      near.stalk += V(-0.26, 0.02, 0.06) * draw + V(0.20, -0.05, -0.05) * voice
      off.stalk += V(-0.22, 0.02, -0.06) * draw + V(0.17, -0.05, 0.05) * voice
      near.dish.x += -0.12 * draw + 0.09 * voice
      off.dish.x += -0.10 * draw + 0.08 * voice
      near.cone += -0.65 * draw + (0.32 + 0.74 * buzz) * voice
      off.cone += -0.65 * draw + (0.32 - 0.66 * buzz) * voice
      tail.x += 0.3 * draw - 0.24 * voice
    }

    mutating func call(_ b: BattleBeat, _ weight: Float) {
      let t = b.age * (215 / (b.status ? b.statusDuration : 215))
      let name = b.move.rawValue
      switch name {
      case "leer", "block":
        // No sound at all, which is far more worrying.
        let lean = pulse(t, 18, 62, 150, 200) * weight
        let creep = pulse(t, 70, 128, 150, 200) * weight
        shift += V(0, -0.045, 0.055) * lean
        chest += V(0.16, 0, 0) * lean
        head += V(-0.06, 0, 0) * lean + V(0.02, 0, -0.10) * creep
        jaw -= 0.075 * lean
        brow += 1.1 * lean
        snarl += 0.8 * creep
        belly -= 0.4 * lean
        near.stalk += V(0.26, -0.24, -0.08) * lean
        off.stalk += V(0.26, 0.24, 0.08) * lean
        near.cone += 0.30 * creep * sin(t * 0.9)
        off.cone += 0.30 * creep * sin(t * 0.9)
        lead.aim(lean, name == "block" ? .flare : .brace)
        far.aim(lean, name == "block" ? .flare : .brace)
      case "roar":
        // Two syllables on the performance's own fronts, 78 and 98.
        let draw = pulse(t, 28, 62, 66, 78) * weight
        let first = pulse(t, 69, 79, 86, 95) * weight
        let second = pulse(t, 90, 99, 128, 164) * weight
        shout(draw: draw, voice: max(0.9 * first, second), buzz: sin(t * 1.33), lift: 0.12)
        shift.y -= 0.035 * (ring(t - 80, 0.5, 9) + ring(t - 100, 0.5, 9)) * weight
        lead.aim(draw, .hoist)
        far.aim(draw, .brace)
        lead.aim(max(first, second), .flare)
        far.aim(max(first, second), .flare)
        heel += 0.25 * draw
      case "screech", "supersonic", "sonic boom":
        // Ears do the work. They cross, cock back and aim like a pair of
        // horns while the throat only adds the edge.
        let cock = pulse(t, 14, 44, 60, 76) * weight
        let send = pulse(t, 64, 77, 134, 170) * weight
        let whine = sin(t * 1.9)
        shout(draw: 0.75 * cock, voice: 0.72 * send, buzz: whine, lift: 0.25)
        near.stalk += V(-0.28, 0.34, 0.12) * cock + V(0.30, -0.22, -0.16) * send
        off.stalk += V(-0.28, -0.34, -0.12) * cock + V(0.30, 0.22, 0.16) * send
        near.dish += V(0.05, 0.05 * whine, 0.05 * whine) * send
        off.dish += V(0.05, -0.05 * whine, 0.05 * whine) * send
        chest += V(0.13, 0.05 * sin(t * 0.21), 0) * send
        head.z += 0.03 * sin(t * 0.63) * send
        lead.aim(max(cock, send), .brace)
        far.aim(max(cock, send), .brace)
        lead.swing += 0.4 * send
        far.swing += 0.4 * send
      case "howl", "bulk up", "focus energy", "swords dance", "dragon dance", "uproar":
        // Plants, swells, then throws the note straight up and holds it.
        let draw = pulse(t, 12, 50, 58, 74) * weight
        let voice = pulse(t, 60, 78, 146, 188) * weight
        let throb = sin(t * 0.52)
        shout(draw: draw, voice: voice * (0.90 + 0.10 * throb), buzz: sin(t * 1.27), lift: 1)
        chest.y += 0.055 * sin(t * 0.13) * voice
        head.y += 0.09 * sin(t * 0.13 - 0.5) * voice
        near.stalk += V(-0.22, 0.13, 0.10) * voice
        off.stalk += V(-0.22, -0.13, -0.10) * voice
        lead.aim(draw, .brace)
        far.aim(draw, .brace)
        let fists = Arm(0.62, -0.30, 1.15, 0.1, 1.15)
        lead.aim(voice, name == "howl" ? fists : .hoist)
        far.aim(voice, name == "howl" ? fists : .hoist)
        lead.drop += 0.04 * throb * voice
        far.drop += 0.04 * throb * voice
      case "rest", "recover", "yawn":
        let yawn = pulse(t, 14, 54, 74, 104) * weight
        let down = pulse(t, 78, 122, 168, 206) * weight
        let snore = sin(t * 0.22) * down
        shout(draw: 0.5 * pulse(t, 2, 26, 34, 52) * weight, voice: 0.95 * yawn, buzz: 0, lift: 0.7)
        lead.aim(yawn, Arm(-0.35, -0.15, 1.5, 0.2, 0.9))
        if name != "yawn" {
          sit += 0.92 * down
          chest.x += 0.17 * down - 0.03 * snore
          head.x += 0.22 * down
          jaw += (0.05 + 0.055 * snore) * down
          belly += 0.75 * snore
          near.stalk += V(0.34, 0.10, -0.40) * down
          off.stalk += V(0.28, -0.10, 0.45) * down
          near.cone += 0.2 * snore
          off.cone += 0.2 * snore
          lead.aim(down, .limp)
          far.aim(down, .limp)
        }
      default:
        if b.targetsSelf {
          // Everything that toughens or calls the weather: a slow swell
          // with the fists locked, let go as one bark.
          let clench = pulse(t, 14, 58, 104, 122) * weight
          let bark = pulse(t, 108, 120, 138, 166) * weight
          shout(draw: clench, voice: 0.8 * bark, buzz: sin(t * 1.3), lift: 0.8)
          shift.y -= 0.035 * clench
          lead.aim(clench, .brace)
          far.aim(clench, .brace)
          lead.aim(bark, .hoist)
          far.aim(bark, .hoist)
          shift += V(0.004 * sin(t * 1.7), 0, 0) * clench
        } else if b.ranged {
          // Any breath, beam or bolt leaves by the mouth. Stay loaded until
          // the launch, and keep the stream alive while damage is pending.
          let far0 = b.move == .absorb
          let open = far0 ? b.siphon : pulse(b.age, 84, 104, 238, 262) * (1 - smooth(b.impact, 8, 30))
          let draw = pulse(b.age, 14, 64, 78, 98) * weight
          shout(draw: draw, voice: (far0 ? 0.55 : 0.92) * open * weight, buzz: 0.8 * sin(b.age * 1.1), lift: 0.05)
          shift.z += 0.02 * open * weight
          lead.aim(draw, .brace)
          far.aim(draw, .brace)
          lead.aim(open * weight, .flare)
          far.aim(open * weight, .flare)
          let kick = pulse(b.impact, 0, 3, 5, 17) * weight
          chest.x -= 0.10 * kick
          head.x += 0.07 * kick
          near.stalk.x -= 0.24 * ring(b.impact, 0.5, 10) * weight
          off.stalk.x -= 0.20 * ring(b.impact - 1, 0.5, 10) * weight
        } else {
          let draw = pulse(t, 20, 58, 66, 80) * weight
          let voice = pulse(t, 68, 82, 142, 180) * weight
          shout(draw: draw, voice: voice, buzz: sin(t * 1.2), lift: 0.35)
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
      let after = ring(hit, 0.46, 9) * weight * gone
      let land = ring(b.impact - 29, 0.5, 6) * weight

      switch name {
      case "astonish", "bite", "crunch":
        // Sneaks right up with its mouth shut, then lets go at arm's length.
        let sneak = pulse(b.age, 20, 58, 900, 901) * weight * (1 - snap)
        let tip = sin(b.age * 0.16) * sneak * (1 - smooth(b.age, 82, 104))
        shout(draw: sneak, voice: 1.15 * blow, buzz: sin(hit * 1.4), lift: 0.28)
        shift.y -= 0.040 * sneak
        chest += V(0.10, 0.03 * tip, 0.05 * tip) * sneak
        near.stalk += V(-0.24, 0.22, 0.2) * sneak + V(0.28, -0.1, 0) * blow
        off.stalk += V(-0.24, -0.22, -0.2) * sneak + V(0.28, 0.1, 0) * blow
        lead.aim(sneak, Arm(0.55, 0.62, 1.7, -0.45, 0.2, 0.3))
        far.aim(sneak, Arm(0.62, 0.55, 1.7, -0.45, 0.2, 0.3))
        lead.aim(blow, Arm(-0.22, 0.35, 0.8, -0.4, 0, 0.2))
        far.aim(blow, Arm(-0.22, 0.35, 0.8, -0.4, 0, 0.2))
      case "headbutt", "facade", "tackle", "quick attack", "double edge", "strength", "rollout", "take down":
        // Ears pinned, chin tucked. The crown is the hardest thing it owns.
        let ram = max(blow, 0.62 * air * wind)
        shout(draw: 0.62 * wind, voice: 0.36 * blow, buzz: sin(hit * 1.3), lift: 0)
        shift += V(0, -0.045, -0.05) * wind * (1 - air) + V(0, -0.02, 0.08) * blow
        hips.x += 0.10 * ram
        chest += V(0.30, 0, 0) * ram + V(-0.08, 0.10, 0) * wind * (1 - air)
        head.x += 0.34 * ram - 0.10 * after
        near.stalk += V(-0.72, 0.12, 0) * ram + V(0.55, 0, 0) * after
        off.stalk += V(-0.66, -0.12, 0) * ram + V(0.50, 0, 0) * after
        lead.aim(max(wind, ram), Arm(0.72, -0.62, 0.9, 0.1, 1.05))
        far.aim(max(wind, ram), Arm(0.72, -0.62, 0.9, 0.1, 1.05))
      case "stomp", "low kick", "double kick", "earthquake":
        // One foot comes up as high as those legs allow, and comes down.
        stamp = max(stamp, wind * (1 - blow))
        shout(draw: 0.8 * wind, voice: 0.7 * blow, buzz: sin(hit * 1.3), lift: 0.3)
        shift += V(-0.04, 0.0, -0.02) * wind - V(0, 0.05, 0) * blow
        hips.z += 0.10 * wind
        chest += V(-0.12, 0, -0.12) * wind + V(0.24, 0, 0) * blow
        lead.aim(wind, .hoist)
        far.aim(wind, .flare)
        lead.aim(blow, .brace)
      default:
        // Both fists go up behind the ears and fall together, like a crate.
        // Single-handed moves drop the far fist to the guard instead.
        let pair = b.move == .pound || b.move == .rockSmash || name == "mega punch"
        let single: Float = pair ? 0 : 1
        let high = Arm(-1.02, 0.30, 0.95, 0.35, 1.15, 0.2)
        let smash = Arm(0.18, 1.18, 0.42, -0.25, 1.2, 0.1)
        shout(draw: 0.75 * wind, voice: 0.55 * blow, buzz: sin(hit * 1.3), lift: 0.1)
        shift += V(0, -0.035, -0.03) * wind * (1 - air) + V(0, -0.045, 0.05) * blow
        chest += V(-0.20, -0.20 * single, 0) * wind + V(0.30, 0.34 * single, 0) * blow
        head.x += 0.10 * wind - 0.05 * blow
        near.stalk.x += 0.34 * blow - 0.42 * after
        off.stalk.x += 0.28 * blow - 0.36 * after
        lead.aim(wind, high)
        far.aim(wind, single > 0 ? .brace : high)
        lead.aim(blow, smash)
        far.aim(blow, single > 0 ? .flare : smash)
        lead.aim(pulse(hit, 5, 11, 13, 25) * weight, .hang)
      }
      shift.y -= 0.045 * land
      chest.x += 0.09 * land
      near.stalk += V(0.30, 0, 0.04) * ring(b.impact - 31, 0.6, 8) * weight
      off.stalk += V(0.26, 0, -0.04) * ring(b.impact - 32, 0.6, 8) * weight
      belly -= 0.6 * land

      if b.missed {
        // The swing finds nothing and the head is heavy. Arms windmill.
        let trip = pulse(b.age, 60, 92, 102, 138)
        let mill = b.age * 0.33
        chest += V(0.30, 0.22, 0.16) * trip
        head.x += 0.12 * trip
        jaw += 0.14 * trip
        near.stalk.x += 0.36 * trip
        off.stalk.x += 0.30 * trip
        lead.aim(trip, Arm(-0.1 + 0.6 * sin(mill), 0.5 * cos(mill), 0.4, 0, 0.1))
        far.aim(trip, Arm(-0.1 - 0.6 * sin(mill), -0.5 * cos(mill), 0.4, 0, 0.1))
        heel += 0.4 * trip
      }
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float) {
      let t = b.impact
      let sound = ["growl", "roar", "screech", "supersonic", "howl"].contains(b.move.rawValue)
      if b.missed {
        let slip = pulse(b.age, 44, 78, 96, 138)
        shift.y -= 0.035 * slip
        chest += V(0.10, 0.18, 0.16) * slip
        lead.aim(slip, .brace)
        near.stalk += V(-0.3, 0, 0.2) * slip
        off.stalk += V(-0.3, 0, -0.1) * slip
        // Pleased with itself as soon as it has gone past.
        snarl += 0.8 * pulse(b.age, 100, 116, 128, 144)
        return
      }
      if (b.status || b.move == .absorb) && !b.knockout {
        // Other people's noise is an insult: the dishes shut away from it.
        let p = b.targetsSelf ? 0 : b.pressure * weight
        let shake = sin(b.age * 0.9) * p
        chest += V(-0.08 * p, 0, 0.02 * shake)
        head += V(0.13 * p, 0.03 * shake, 0.05 * shake)
        jaw -= 0.05 * p
        brow += p
        near.stalk += (sound ? V(-0.36, 0.72, 0.16) : V(-0.24, 0.1, 0.1)) * p
        off.stalk += (sound ? V(-0.36, -0.72, -0.16) : V(-0.24, -0.1, -0.1)) * p
        near.cone -= 0.5 * p
        off.cone -= 0.5 * p
        lead.aim(p, .brace)
        far.aim(p, .brace)
        return
      }
      let guardUp = pulse(b.performanceAge, 70, 150, 900, 901) * weight * (1 - smooth(t, 0, 4))
      shift.y -= 0.022 * guardUp
      chest.x += 0.06 * guardUp
      brow += 0.7 * guardUp
      lead.aim(0.7 * guardUp, .brace)
      far.aim(0.55 * guardUp, .brace)
      near.stalk.x -= 0.20 * guardUp
      off.stalk.x -= 0.20 * guardUp

      // The belly takes it, the wind goes out through the mouth, and the
      // dishes arrive last. Then it catches its weight and swallows.
      let h = t - (b.move == .tackle || b.move == .pound ? 2 : 5)
      let shock = pulse(h, 0, 4, 6, 15)
      let whip = pulse(h, 2, 8, 10, 20)
      let hold = pulse(h, 12, 19, 22, 32)
      let keep: Float = b.knockout ? 0 : 1
      shift += V(0, -0.01, -0.035) * shock - V(0, 0.040, 0) * hold * keep
      hips.x -= 0.06 * shock
      chest += V(-0.16, 0.16, 0.05) * shock + V(0.15, -0.05, 0) * hold * keep
      head += V(-0.20, 0.13, 0.10) * whip + V(0.12, 0, 0) * hold * keep
      jaw += 0.24 * shock + 0.10 * whip - 0.03 * hold
      tongue += 0.5 * whip
      belly -= 1.3 * shock - 0.5 * hold
      cheeks -= 0.4 * shock
      flap += sin(t * 1.5) * whip
      near.stalk += V(0.62, 0, 0.12) * shock - V(0.55, 0, 0) * whip + V(0.35, 0, 0) * ring(h - 16, 0.55, 9)
      off.stalk += V(0.50, 0, -0.12) * shock - V(0.48, 0, 0) * whip + V(0.30, 0, 0) * ring(h - 17, 0.5, 9)
      near.cone += ring(h, 1.1, 8)
      off.cone += ring(h - 1, 1.1, 8)
      lead.aim(shock, Arm(0.1, 0.5, 0.5, -0.4, 0))
      far.aim(shock, Arm(0.1, 0.35, 0.5, -0.4, 0))
      lead.aim(hold * keep, .brace)

      if b.knockout {
        // One last breath in, no sound comes out. The knees go, it sits
        // down with a bump, folds over its own chin, and the ears follow
        // one after the other.
        let try0 = pulse(t, 13, 19, 20, 26)
        let fall = smooth(t, 18, 31)
        let bump = ring(t - 31, 0.55, 7)
        let fold = smooth(t, 29, 47)
        cheeks += 0.8 * try0
        jaw += 0.12 * try0
        sit += fall
        shift.y -= 0.02 * bump
        belly += -0.7 * bump - 0.35 * fold
        chest += (V(0.26, -0.04, 0.05) - chest) * fold + V(0.10 * bump, 0, 0)
        head += (V(0.27, -0.05, 0.11) - head) * fold
        jaw += (0.075 - jaw) * fold
        tongue += (0.95 - tongue) * fold
        brow += (0.35 - brow) * fold
        near.stalk += (V(0.20, 0.02, -0.76) - near.stalk) * smooth(t, 31, 42)
        off.stalk += (V(0.30, -0.14, 0.74) - off.stalk) * smooth(t, 37, 49)
        near.stalk.x += 0.22 * ring(t - 40, 0.6, 7)
        off.stalk.x += 0.22 * ring(t - 47, 0.6, 7)
        near.cone *= 1 - fold
        off.cone *= 1 - fold
        lead.aim(smooth(t, 20, 36), .limp)
        far.aim(smooth(t, 24, 41), .limp)
      }
    }

    // Out of the ball: lands on both flat feet and checks the acoustics.
    mutating func arrive(_ t: Float, _ end: Float, _ own: Bool) {
      let air = pulse(t, -4, 4, end - 9, end)
      // The player's send-out clock stops seven frames after touchdown, so
      // that side only rides out the bump. The other gets its first word in.
      let fade = own ? 1 - smooth(t, end + 1, end + 7) : 1
      let bump = ring(t - end, 0.44, 9) * fade
      let bark: Float = own ? 0 : pulse(t, end + 8, end + 15, end + 24, end + 40)
      shift.y -= 0.075 * bump
      chest.x += -0.12 * air + 0.16 * bump
      head.x += 0.10 * ring(t - end - 2, 0.44, 9) * fade
      belly -= 1.1 * bump
      near.stalk += V(-0.40, 0, 0) * air + V(0.62, 0, 0.08) * ring(t - end - 2, 0.5, 11) * fade
      off.stalk += V(-0.36, 0, 0) * air + V(0.54, 0, -0.08) * ring(t - end - 3, 0.47, 11) * fade
      lead.aim(air, .hoist)
      far.aim(air, Arm(-0.3, 0.1, 0.8, 0, 0.5))
      shout(draw: own ? 0 : pulse(t, end, end + 5, end + 8, end + 14), voice: 0.72 * bark, buzz: sin(t * 1.3), lift: 0.4)
      lead.aim(bark, .flare)
      far.aim(bark, .flare)
    }

    // Four bars of its own victory march: ear, ear, both, and the shout.
    mutating func celebrate(_ t: Float) {
      let on = pulse(t, 0, 8, 68, 81)
      for (i, hit) in ([10, 21, 32] as [Float]).enumerated() {
        let thump = ring(t - hit, 0.55, 5)
        let up = pulse(t, hit - 9, hit - 4, hit - 3, hit)
        if i == 0 { stamp = max(stamp, up) }
        if i == 1 { scuff = max(scuff, up) }
        // The third one takes the whole animal off the floor.
        if i == 2 { leap = 0.17 * arc(t, hit - 8, hit) }
        near.cone += (i == 1 ? 0.3 : 1.2) * thump
        off.cone += (i == 0 ? 0.3 : 1.2) * thump
        near.stalk += V(i == 1 ? 0.1 : 0.42, 0, 0) * thump
        off.stalk += V(i == 0 ? 0.1 : 0.42, 0, 0) * thump
        shift += V(i == 0 ? -0.03 : i == 1 ? 0.03 : 0, 0, 0) * up - V(0, 0.034, 0) * thump
        chest += V(0.05 * thump, 0, (i == 0 ? -0.10 : i == 1 ? 0.10 : 0) * up)
        lead.aim(i == 1 ? 0.3 * up : up, Arm(0.1, 0.35, 1.7, 0, 1.15))
        far.aim(i == 0 ? 0.3 * up : up, Arm(0.1, 0.35, 1.7, 0, 1.15))
      }
      let draw = pulse(t, 33, 41, 43, 49)
      let voice = pulse(t, 43, 50, 64, 78)
      shout(draw: draw, voice: voice, buzz: sin(t * 1.25), lift: 0.95)
      lead.aim(voice, .hoist)
      far.aim(voice, .hoist)
      lead.drop += 0.10 * sin(t * 0.8) * voice
      far.drop -= 0.10 * sin(t * 0.8) * voice
      brow -= 0.4 * on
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
    guard joints.count == 45, joints[3].name == "Jaw", joints[13].name == "LStalk",
      joints[44].name == "RToes"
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
    let still = beat.map { $0.status && $0.side == side } ?? false
    let jump = max(stage.lift * smooth(stage.lift, 0.06, 0.17), 0.20 * dash)
    // Beaten, it is knocked up once, stays down, and only leaves with the fade.
    let late = beat?.impact ?? 0
    let hop = (down ? max(jump * (1 - smooth(late, 12, 21)), stage.lift * smooth(late, 38, 54)) : still ? 0 : jump) + m.leap
    let air = down && late > 30 ? 0 : max(dash, smooth(hop, 0.05, 0.24))
    let sit = min(1, max(0, m.sit))
    let calm = 1 - sit

    var q = Array(repeating: Q(angle: 0, axis: y), count: 45)
    var slide = Array(repeating: V.zero, count: 45)
    var swell = Array(repeating: V.one, count: 45)
    let lean = Q(angle: stage.yaw, axis: y) * Q(angle: 0.72 * stage.tilt * calm, axis: x)
    q[0] = lean * turn(m.hips * calm + V(-0.16, 0, 0) * sit)
    q[1] = q[0] * turn(m.chest)
    q[2] = q[1] * turn(m.head)
    let jaw = min(0.34, max(-0.165, m.jaw))
    q[3] = q[1] * turn(V(jaw, 0.35 * m.head.y, 0.35 * m.head.z))
    q[4] = q[0]
    q[5] = q[3] * turn(V(-0.10 * m.tongue, 0, 0))
    slide[5] = V(0, 0.018 * m.tongue, 0.030 * m.tongue)
    let flap = max(-1, min(1, m.flap))
    q[6] = q[2]
    slide[6] = V(0, 0.013 * m.snarl + 0.006 * flap, 0.006 * flap)
    q[7] = q[3]
    slide[7] = V(0, -0.010 * m.snarl - 0.007 * flap, 0.004 * flap)
    q[8] = q[0] * turn(m.tail)
    swell[4] = V(1 + 0.055 * m.belly, 1 + 0.03 * m.belly, 1 + 0.085 * m.belly)
    slide[4] = V(0, -0.004, 0.020) * m.belly

    // Feet first. The pelvis may only be where both short legs reach.
    let rest = joints[0].pivot
    var root = rest + ground + m.shift + V(0, hop, 0)
    root += V(0, -0.165, -0.10) * sit
    var ankles = [V](), soles = [Q](), toes = [Float]()
    let leadLeft = !own
    func gait(_ lead: Bool) -> (z: (at: Float, rise: Float), x: (at: Float, rise: Float), spin: (at: Float, rise: Float), up: Float) {
      let z = walk(ground.z, 0.24, lead ? 0.5 : 0.15)
      let x = walk(ground.x, 0.18, lead ? 0.15 : 0.5)
      let spin = walk(stage.yaw, 0.62, lead ? 0.5 : 0.15)
      return (z, x, spin, pace * max(z.rise, x.rise, 0.7 * spin.rise))
    }
    let gaits = [gait(leadLeft), gait(!leadLeft)]
    // One of the two always carries the weight.
    let shared = min(gaits[0].up, gaits[1].up)
    for (k, s) in ([1, -1] as [Float]).enumerated() {
      let i = 9 + 18 * k
      let lead = (s > 0) == leadLeft
      let step = gaits[k]
      let raise = step.up - shared
      let lifted = lead ? m.stamp : m.scuff
      let face = Q(angle: step.spin.at, axis: y) * Q(angle: s * 0.05, axis: y)
      let ankle0 = joints[i + 16].pivot
      let ball = joints[i + 17].pivot
      let heel = m.heel + 0.35 * raise
      let pitch = Q(angle: heel - 0.24 * lifted, axis: x)
      // Roll over the ball, so the claws never leave the print.
      var ankle = V(step.x.at, 0, step.z.at) + face.act(ball + V(s * 0.012, 0, 0) + pitch.act(ankle0 - ball))
      ankle.y += 0.085 * raise + 0.115 * lifted
      ankle.z += 0.035 * lifted
      let loose = root + q[0].act(ankle0 - rest + V(s * 0.01, 0.055, lead ? 0.045 : -0.05))
      let dangle = q[0] * Q(angle: 0.32, axis: x)
      ankle += (loose - ankle) * air * calm
      var sole = simd_slerp(face * pitch, dangle, air * calm)
      // Sat down: legs straight out, heels resting, gold treads showing.
      let out = ground + V(s * 0.40, 0.128, 0.095) + V(0, hop, 0)
      ankle += (out - ankle) * sit
      sole = simd_slerp(sole, lean * Q(angle: s * 0.30, axis: y) * Q(angle: -1.08, axis: x), sit)
      // Whatever the blend did, no part of the tread goes through the floor.
      let bed = down ? hop : 0
      var low = bed
      for corner in [V(s * 0.415, 0, -0.17), V(s * 0.415, 0, 0.27), V(s * 0.415, 0.05, -0.20)] {
        low = min(low, ankle.y + sole.act(corner - ankle0).y)
      }
      ankle.y += bed + 0.021 * sit - low
      ankles.append(ankle)
      soles.append(sole)
      toes.append(-heel * (1 - air) * calm)
    }
    for (k, ankle) in ankles.enumerated() {
      let i = 9 + 18 * k
      let hip = q[0].act(joints[i + 14].pivot - rest)
      let reach = length(joints[i + 15].pivot - joints[i + 14].pivot)
        + length(joints[i + 16].pivot - joints[i + 15].pivot) - 0.0008
      let gap = V(ankle.x - root.x - hip.x, 0, ankle.z - root.z - hip.z)
      let top = ankle.y - hip.y + sqrt(max(0.012, reach * reach - length_squared(gap)))
      if root.y > top { root.y += (top - root.y) * (1 - 0.0 * air) }
    }
    for (k, s) in ([1, -1] as [Float]).enumerated() {
      let i = 9 + 18 * k
      let hip = root + q[0].act(joints[i + 14].pivot - rest)
      let a = joints[i + 15].pivot - joints[i + 14].pivot
      let b = joints[i + 16].pivot - joints[i + 15].pivot
      let (thigh, shin) = bend(a, b, ankles[k] - hip, q[0].act(V(s * 0.55, 0.25 * sit, 1)))
      q[i + 14] = thigh
      q[i + 15] = shin
      q[i + 16] = soles[k]
      q[i + 17] = soles[k] * Q(angle: toes[k], axis: x)
    }

    for (k, s) in ([1, -1] as [Float]).enumerated() {
      let i = 9 + 18 * k
      let lead = (s > 0) == leadLeft
      let ear = lead ? m.near : m.off
      let mirror = lead == (s > 0)
      let flip = V(1, mirror ? 1 : -1, mirror ? 1 : -1)
      // Rubber corners trail the hinge, cheeks balloon out and forward.
      q[i] = q[2]
      slide[i] = V(s * 0.012 * m.snarl, 0.016 * m.snarl + 0.007 * flap, -0.004 * m.snarl)
      q[i + 1] = q[3]
      slide[i + 1] = V(s * 0.010 * m.snarl, -0.008 * m.snarl - 0.006 * flap, 0)
      let puff = max(-0.5, min(1.2, m.cheeks))
      q[i + 2] = simd_slerp(q[2], q[3], 0.5)
      slide[i + 2] = V(s * 0.062 * puff, 0, 0.018 * puff)
      q[i + 3] = q[2] * turn(V(0.10 * m.brow, 0, s * 0.10 * m.brow))
      slide[i + 3] = V(-s * 0.010, -0.026, 0.012) * m.brow
      q[i + 4] = q[2] * turn(ear.stalk * flip)
      q[i + 5] = q[i + 4] * turn(ear.dish * flip + V(0.35 * ear.stalk.x, 0, 0))
      q[i + 6] = q[i + 5]
      slide[i + 6] = V(0, 0, 0.040 * max(-1, min(1.3, ear.cone)))

      let arm = lead ? m.lead : m.far
      let shrug = 0.36 * arm.drop
      q[i + 7] = q[1] * turn(V(0, -s * 0.16 * arm.swing, -s * shrug))
      let hinge = Q(angle: -s * arm.elbow, axis: y)
      let wrist = Q(angle: -s * 0.4 * arm.wrist, axis: y) * Q(angle: -s * arm.wrist, axis: z)
      let fold = Q(angle: -s * 1.25 * arm.curl, axis: z)
      let fan = 0.16 * max(0, 1 - arm.curl)
      let floor = 0.012 + (down ? hop : 0)
      var drop = arm.drop
      // The arms are longer than Loudred is tall: they swing clear of the
      // floor on their own instead of reaching through it.
      for _ in 0..<6 {
        q[i + 8] = q[1] * Q(angle: -arm.swing, axis: x) * Q(angle: -s * drop, axis: z) * Q(angle: s * arm.roll, axis: x)
        q[i + 9] = q[i + 8] * hinge
        q[i + 10] = q[i + 9] * wrist
        let clav = root + q[0].act(joints[1].pivot - rest) + q[1].act(joints[i + 7].pivot - joints[1].pivot)
        let shoulder = clav + q[i + 7].act(joints[i + 8].pivot - joints[i + 7].pivot)
        let elbow = shoulder + q[i + 8].act(joints[i + 9].pivot - joints[i + 8].pivot)
        let palm = elbow + q[i + 9].act(joints[i + 10].pivot - joints[i + 9].pivot)
        var low = min(elbow.y, palm.y) - 0.085
        for f in 11...13 {
          q[i + f] = q[i + 10] * Q(angle: -s * fan * Float(12 - f), axis: y) * fold
          let knuckle = palm + q[i + 10].act(joints[i + f].pivot - joints[i + 10].pivot)
          let tip = knuckle + q[i + f].act(V(s * 0.17, 0, 0))
          low = min(low, knuckle.y - 0.055, tip.y - 0.045)
        }
        if low >= floor { break }
        drop -= (floor - low) / 0.55
      }
    }

    // Back out of the performance's own lift, travel, pitch and turn.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let home = ground + V(0, stage.lift, 0)
    var result = [simd_float4x4]()
    result.reserveCapacity(45)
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
