import simd

// A rigid, very short shark. The mouth pumps, the gill slits vent in
// sequence and the starred stern drives the next burst. No tail to wag.
// Author x, yaw and roll toward the near sideline, then reflect together.
enum SharpedoRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Times relative to the first visible hit, including the flight after
  // the HP write. Keep negative time through a miss or an indefinite hold.
  private static func delay(_ b: BattleBeat) -> Float {
    switch b.move {
    case .bite: return 4
    case .pursuit, .furyCutter:
      let set = smooth(b.performanceAge, 32, b.move == .pursuit ? 81 : 69)
      return (b.move == .pursuit ? 7 : 6) + 3 * (1 - set * (1 - smooth(b.age, 211, 262)))
    case .waterPulse, .weatherBall:
      let toss = b.move == .weatherBall
      let set = smooth(b.age, toss ? 37 : 52, toss ? 104 : 98) * (1 - smooth(b.age, 225, 263))
      return (toss ? 5 : 3) + (4 * (1 - set)).rounded()
    case .poisonSting, .facade, .doubleKick: return 7
    case .headbutt: return 6
    case .waterGun, .ember: return 2
    case .flail, .rockSmash: return 8
    default: return 0
    }
  }

  private struct Stroke {
    var shift = V(0, 0.215, 0)
    var angle = V.zero
    var jaw: Float = -0.12
    var gill: Float = 0
    var thrust: Float = 0
    var sweep: Float = 0
    var rise: Float = -0.11
    var rudder: Float = 0
    var focus: Float = 0
    var blink: Float = 0
    var look: Float = 0

    mutating func patrol(_ tick: Int, _ free: Float) {
      // Look first, peel away, kick across the mark, then put on the
      // brakes with the outside fin. A short test snap interrupts the glide.
      let t = Float(tick % 431)
      let glance = pulse(t, 39, 46, 86, 111)
      let wheel = pulse(t, 52, 93, 104, 151)
      let cross = pulse(t, 103, 141, 152, 208)
      let brake = pulse(t, 146, 163, 167, 201)
      let stalk = pulse(t, 242, 291, 302, 339)
      let snap = pulse(t, 301, 307, 312, 332)
      let breath = Float(tick % 113)
      let draw = pulse(breath, 0, 32, 41, 69)
      let vent = pulse(breath, 33, 58, 66, 97)
      let kick = pulse(breath, 52, 76, 81, 113)
      let swim = 0.36 + 0.64 * free

      shift.x += (0.117 * wheel - 0.096 * cross) * free
      shift.y += (0.077 * wheel - 0.103 * cross + 0.079 * brake - 0.063 * stalk) * free
      shift.z += (0.136 * cross - 0.10 * wheel + 0.103 * snap) * free
      shift.y += (0.042 * draw - 0.031 * vent) * swim
      shift.z += (0.065 * kick - 0.029 * draw) * swim
      angle.x += (0.105 * cross - 0.139 * brake - 0.11 * stalk + 0.21 * snap) * free
      angle.x += (0.043 * vent - 0.036 * draw) * swim
      angle.y += (0.36 * wheel - 0.29 * cross + 0.16 * stalk) * free
      angle.z += (-0.25 * wheel + 0.29 * cross - 0.15 * brake + 0.12 * snap) * free
      look = (glance - 0.93 * cross + 0.63 * stalk) * free
      blink = (pulse(t, 166, 169, 171, 177) + pulse(t, 368, 372, 375, 382)) * free
      jaw += (0.11 * draw - 0.059 * vent) * swim + (0.27 * stalk - 0.49 * snap) * free
      gill = (0.83 * vent - 0.51 * draw) * swim + 0.58 * snap * free
      thrust = 0.48 * kick * swim + (0.89 * cross - 0.59 * brake) * free
      sweep = (0.28 * cross - 0.34 * brake + 0.17 * snap) * free + 0.1 * kick * swim
      rise += (0.21 * wheel - 0.26 * brake) * free + 0.09 * vent * swim
      rudder = (0.38 * wheel - 0.29 * cross + 0.24 * stalk) * free
    }

    mutating func bite(_ a: Float, _ h: Float, _ live: Float) {
      // Come in below the target and show the entire tooth bed. Keep
      // that gape until the damage clock commits to a four-tick closure.
      let close = smooth(h, 0, 4)
      let wind = pulse(a, 5, 36, 43, 65) * live * (1 - close)
      let drive = pulse(a, 42, 66, 69, 92) * live * (1 - close)
      let open = smooth(a, 46, 85) * live * (1 - close)
      let lock = close * (1 - smooth(h, 10, 16))
      let tug = pulse(h, 5, 10, 11, 16)
      let tear = pulse(h, 10, 16, 17, 24)
      let righting = pulse(h, 18, 26, 27, 36)
      shift += V(-0.14, -0.115, -0.155) * wind + V(0.058, -0.125, 0.13) * drive
      shift.y += -0.071 * open + 0.058 * tear - 0.11 * righting
      shift.z += 0.16 * open + 0.34 * lock - 0.095 * tear
      angle += V(0.22, -0.33, 0.40) * wind + V(-0.16, 0.24, -0.34) * drive
      angle += V(-0.23, 0, -0.085) * open + V(0.31, 0, 0.18) * lock
      angle += V(-0.26, 0.23, 0.31) * tug + V(-0.27, -0.32, -0.39) * tear
      angle += V(0.19, 0.11, 0.17) * righting
      jaw += -0.17 * wind + 0.69 * open + 0.46 * tear - 0.067 * righting
      jaw += (-0.395 - jaw) * lock
      focus = 0.74 * wind + 0.39 * open + 0.96 * lock
      gill += 0.75 * wind - 0.73 * open + 1.25 * lock - 0.44 * tear
      thrust += -0.63 * wind + 1.07 * drive + 1.14 * lock - 0.72 * tear
      sweep += -0.23 * wind + 0.64 * drive + 0.26 * open + 0.66 * lock - 0.36 * tear
      rise += 0.28 * wind - 0.14 * open + 0.29 * tug - 0.25 * righting
      rudder += 0.44 * wind - 0.32 * drive - 0.5 * tug + 0.42 * tear
    }

    mutating func ram(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let chase = b.move == .pursuit
      let butt = b.move == .headbutt
      let contact = delay(b)
      let t = h - contact
      let run = smooth(h, 0, max(4, contact))
      let ready = (1 - run) * live
      let wind = (chase || butt ? pulse(a, 4, 27, 32, 55) : pulse(a, 4, 65, 78, 114)) * ready
      let cut = chase ? pulse(a, 29, 52, 55, 82) * ready : 0
      let sight = smooth(a, chase || butt ? 30 : 86, chase || butt ? 80 : 153) * ready
      let check = run * (1 - smooth(t, 3, 14))
      let rebound = pulse(t, 3, 11, 12, 21)
      let brake = pulse(t, 12, 19, 20, 27)
      shift += V(-0.05, -0.11, -0.083) * wind + V(0.02, 0.038, -0.13) * rebound
      shift.y -= 0.094 * brake + 0.092 * sight + 0.14 * check
      shift.z += (butt ? -0.092 : 0.11) * sight + (butt ? 0.67 : 0.07) * check
      angle += V(0.22, 0.33, -0.31) * wind + V(-0.21, -0.37, 0.56) * cut
      angle += V(butt ? -0.23 : 0.12, chase ? -0.21 : 0, chase ? -0.32 : 0.11) * sight
      angle += V(0.31, chase ? 0.26 : -0.1, chase ? 0.56 : 0.25) * check
      if b.move == .tackle || b.move == .quickAttack {
        // With no windup on the damage clock, start the dive on approach.
        // The opposing Tackle has five extra frames for the final plunge.
        let delayed = b.move == .tackle && b.side < 0
        let dive = delayed ? (b.contact == nil ? 0 : smooth(h, -5, 0) * ready) : sight
        angle.x += 0.36 * dive + 0.19 * check
      }
      angle += V(-0.27, 0.27, -0.38) * rebound + V(0.14, -0.12, 0.14) * brake
      jaw += 0.18 * wind - 0.2 * sight - 0.28 * check + 0.28 * rebound
      thrust += -0.49 * wind + 0.8 * cut + 0.45 * sight + check - 0.65 * rebound
      gill += wind - 0.62 * sight + 0.84 * check
      sweep += 0.29 * cut + 0.37 * sight + 0.68 * check - 0.36 * rebound
      rise += 0.34 * wind - 0.29 * brake
      rudder += -0.49 * cut + 0.27 * sight - 0.43 * check + 0.26 * brake
      focus = 0.45 * wind + 0.67 * sight + 0.92 * check
    }

    mutating func water(_ rings: Bool, _ a: Float, _ h: Float, _ live: Float) {
      let hold = (1 - smooth(h, 2, 16)) * live
      let draw = pulse(a, 6, 37, 41, rings ? 53 : 63) * hold
      let blow = smooth(a, 40, rings ? 52 : 62) * hold
      let catchUp = pulse(h, 7, 16, 18, 31)
      var recoil: Float = 0
      if rings {
        // The three departing fronts each interrupt the stream.
        for i in 0...2 {
          let t = a - 52 - 5 * Float(i)
          recoil += pulse(t, 0, 2, 2, 5) * (0.55 + 0.22 * Float(i)) * hold
        }
      } else {
        recoil = pulse(a, 60, 70, 72, 91) * hold
      }
      shift.y += 0.039 * draw - (rings ? 0.12 : 0.19) * blow - 0.051 * catchUp
      shift.z += -0.11 * draw - 0.091 * recoil + 0.11 * catchUp
      if rings {
        angle += V(-0.22, 0.22, -0.23) * draw + V(0.04, 0, 0.13) * blow
      } else {
        // Scoop low for the hanging bead. Keep the keel behind the nose
        // as the jet pushes back, leaving the emitter inside the jaws.
        let scoop = smooth(a, 11, 37) * hold
        angle += V(0.45, 0, 0.16) * scoop + V(0, 0.17, 0.19) * draw
      }
      angle += V(rings ? -0.15 : -0.093, 0, 0.11) * recoil + V(0.18, -0.13, -0.13) * catchUp
      jaw += 0.42 * draw + (rings ? 0.49 : 0.59) * blow - 0.17 * recoil - 0.22 * catchUp
      gill += 1.17 * draw - 0.8 * blow + 1.05 * recoil + 0.73 * catchUp
      thrust += -0.73 * draw + 0.65 * blow - 0.62 * recoil
      sweep += 0.29 * draw - 0.31 * blow + 0.24 * catchUp
      rise += 0.34 * draw - 0.25 * blow + 0.23 * recoil
      rudder += 0.34 * draw - 0.14 * blow
      focus = 0.31 * draw + 0.76 * blow
    }

    mutating func display(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let hold = live * (1 - smooth(h, 3, 21))
      if b.move == .rainDance {
        // Carve the two short crossings on opposite blade edges. On
        // the third, break the surface chin first and catch the rain.
        let left = pulse(a, 10, 25, 32, 46) * live
        let right = pulse(a, 36, 54, 62, 76) * live
        let arc = pulse(a, 65, 82, 86, 103) * live
        let plunge = pulse(a, 87, 103, 106, 123) * live
        let drink = pulse(a, 107, 129, 139, 165) * live
        let bank = left - right + 0.86 * arc
        angle += V(-0.48 * arc + 0.32 * plunge - 0.39 * drink, 0.19 * bank, 0.66 * bank)
        shift.y += 0.083 * arc - 0.15 * plunge + 0.055 * drink
        jaw += 0.28 * arc - 0.25 * plunge + 0.61 * drink
        thrust += 0.61 * (left + right) + arc - 0.58 * plunge
        sweep += 0.45 * arc - 0.36 * plunge
        rudder -= 0.47 * bank
        rise += 0.43 * drink
        blink = max(blink, plunge)
        gill += 0.79 * plunge - 0.54 * drink
        return
      }
      let glare = b.move == .leer
      let ward = b.targetsSelf
      let scream = b.move == .screech
      let rear = pulse(a, 12, 51, 61, 79) * hold
      let call = pulse(a, 60, 77, 130, 176) * hold
      let gap: Float = scream ? 13 : 20
      let first = pulse(a, 66, 76, 78, 88)
      let second = pulse(a - gap, 66, 76, 79, 98)
      let syllable = glare || ward ? 0 : (first + 0.83 * second) * hold
      let swallow = pulse(a, 138, 159, 162, 191) * hold
      shift.y += 0.055 * rear + (ward ? 0.16 : -0.087) * call
      shift.z += -0.13 * rear + (glare ? 0.22 : 0.08) * call + 0.066 * syllable
      angle += V(-0.18, -0.19, 0.3) * rear + V(glare ? 0.14 : -0.08, 0.11, -0.12) * call
      angle.x += 0.15 * syllable + 0.16 * swallow
      jaw += (glare || ward ? -0.22 : 0.31) * call + 0.27 * syllable - 0.17 * swallow
      gill += 0.74 * rear - 0.68 * call + 1.03 * syllable + 0.64 * swallow
      sweep += 0.29 * rear - 0.27 * call + 0.14 * syllable
      rise += (ward ? 0.59 : 0.28) * call - 0.22 * swallow
      rudder += 0.36 * rear - 0.29 * call
      focus = (glare ? 1 : 0.57) * call
      look += glare ? 0.66 * call : 0
    }

    mutating func evade(_ a: Float) {
      let slip = pulse(a, 47, 82, 93, 129)
      let catchUp = pulse(a, 95, 119, 121, 144)
      shift.y += 0.14 * slip - 0.092 * catchUp
      angle += V(-0.13, -0.19, -0.69) * slip + V(0.22, 0.19, 0.31) * catchUp
      rudder += 0.47 * slip - 0.42 * catchUp
      sweep += 0.45 * slip - 0.21 * catchUp
      jaw += -0.19 * slip + 0.28 * catchUp
      thrust += 0.86 * slip
    }

    mutating func receive(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      if b.missed { evade(a); return }
      if b.targetsSelf { return }
      let t = h - delay(b)
      let brace = smooth(a, 39, 89) * live * (1 - smooth(t, 0, 5))
      let pressure = min(1, b.pressure) * live * (1 - smooth(h, 4, 21))
      var jerk = pulse(t, 0, 3, 4, 12)
      var twist = jerk
      if b.move == .waterPulse || b.move == .ember || b.move == .doubleKick {
        let step: Float = b.move == .doubleKick ? 12 : b.move == .ember ? 4 : 5
        let first = pulse(t, 0, 2, 2, 6)
        let second = pulse(t - step, 0, 2, 2, 6)
        let last = b.move == .doubleKick ? 0 : pulse(t - 2 * step, 0, 2, 3, 8)
        jerk = 0.75 * first + 0.84 * second + last
        twist = first - second + last
      }
      let kick = pulse(t, 1, 8, 9, 17)
      let drop = pulse(t, 9, 16, 18, 27)
      let shake = pulse(t, 14, 18, 19, 25) * sin((t - 18) * 0.75)
      let jolt = b.move == .thunderbolt || b.move == .spark || b.move == .thunderShock
      let tremor = jolt ? sin(t * 1.8) * pulse(t, 0, 4, 12, 21) : 0
      shift.z += -0.083 * brace - 0.091 * jerk - 0.047 * pressure
      shift.y += -0.077 * brace + 0.071 * kick - 0.127 * drop + 0.035 * tremor
      angle += V(0.11, 0.19, -0.14) * brace + V(-0.23, -0.11, 0.19) * pressure
      angle += V(-0.28 * jerk, -0.32 * twist, 0.36 * twist) + V(-0.14, 0, 0.29) * kick
      angle += V(0.30, 0.19, -0.28) * drop + V(0, 0.23 * shake, 0.13 * tremor)
      sweep += -0.31 * brace + 0.53 * kick - 0.32 * drop
      rise += 0.28 * brace + 0.39 * jerk - 0.31 * drop + 0.18 * tremor
      rudder += 0.24 * brace - 0.43 * twist + 0.24 * shake
      jaw += -0.21 * brace + 0.39 * jerk + 0.21 * kick - 0.23 * drop + 0.25 * pressure
      gill += 0.43 * brace + 0.92 * jerk - 0.68 * drop
      thrust += -0.72 * kick + 0.79 * drop
      focus = 0.63 * brace + 0.83 * pressure
      blink = max(blink, pulse(t, 0, 2, 9, 17), 0.92 * jerk)
      if b.knockout {
        // Lose propulsion. The chin drops first, then the long dorsal
        // carries the body over and the lower pectoral trails on the turf.
        let sink = smooth(t, 6, 24)
        let roll = smooth(t, 7, 30)
        let limp = smooth(t, 11, 33)
        shift += (V(0.15, -0.19, -0.11) - shift) * sink
        angle.x += (0.37 - angle.x) * sink
        angle.y += (0.34 - angle.y) * roll
        angle.z += (1.54 - angle.z) * roll
        jaw += (0.16 - jaw) * limp
        sweep += (0.55 - sweep) * limp
        rise += (-0.43 - rise) * limp
        rudder += (0.16 - rudder) * limp
        thrust *= 1 - sink
        gill += (-0.64 - gill) * limp
        blink = max(blink, smooth(t, 0, 2))
      }
    }

    mutating func breach(_ t: Float, _ staged: Bool, _ proud: Float) {
      // Scoop down and breach, clap the jaws near the apex. The crest
      // remains high while the trainer addresses the opposing winner.
      let dip = pulse(t, 0, 12, 13, 23)
      let leap = pulse(t, 12, 25, 27, 43)
      let catchUp = pulse(t, 27, 39, 42, 56)
      let snap = pulse(t, 25, 30, 32, 39)
      let show = max(proud, pulse(t, 37, 52, 58, 77))
      shift.y += -0.13 * dip + (staged ? 0.057 : 0.32) * leap - 0.113 * catchUp + 0.064 * show
      shift.z += -0.089 * dip + 0.13 * leap - 0.087 * catchUp
      angle += V(0.23, -0.19, 0.21) * dip + V(-0.59, 0.34, -0.55) * leap
      angle += V(0.31, -0.14, 0.27) * catchUp + V(-0.17, 0.21, -0.14) * show
      jaw += -0.2 * dip + 0.69 * leap - 0.98 * snap + 0.24 * show
      sweep += -0.29 * dip + 0.57 * leap - 0.26 * catchUp
      rise += 0.36 * dip - 0.32 * leap + 0.39 * show
      rudder += 0.44 * leap - 0.31 * catchUp
      gill += dip - 0.72 * leap + 0.89 * snap
      thrust += 1.25 * leap - 0.59 * catchUp
      blink = max(blink, snap)
    }

    init(_ tick: Int, _ side: Float, _ beat: BattleBeat?, _ cheer: Float, _ won: Bool,
         _ arrival: Float, lag: Int) {
      // Settle even the last ray before BattleBeat retires. Leave the
      // underlying patrol clocks staggered across that boundary.
      let end: Float = beat?.knockout == true ? 89 : 37
      let hit = beat?.impact ?? -1
      let offset = Float(lag) * (1 - smooth(hit, end - 13, end))
      let cheerTime = cheer - Float(lag) * (1 - smooth(cheer, 65, 80))
      var busy = pulse(cheerTime, 0, 11, 55, 77)
      let h = hit - offset
      var age = max(0, (beat?.age ?? 0) - max(0, offset - max(0, hit)))
      let proud: Float = won ? (beat == nil ? 1 : smooth(h, 65, 86)) : 0
      let winTime = (h - 32) * 1.39
      var live: Float = 0
      if let b = beat {
        let limit: Float = b.status ? b.statusDuration - 1 :
          b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
        let stop: Float = b.missed ? 144 : limit
        age += (b.age - age) * smooth(b.age, stop - 16, stop)
        live = 1 - smooth(age, b.missed ? 97 : stop - 43, stop)
        let rest = b.knockout && b.side != side ? 0 : smooth(h, 15, 30)
        busy = max(busy, smooth(age, 0, 34) * live * (1 - rest))
        if b.knockout && b.side == side { busy = max(busy, pulse(winTime, 0, 11, 55, 77)) }
      }
      patrol(tick + (side > 0 ? 0 : 183) + 431 - lag, 1 - max(busy, 0.78 * proud))
      if let b = beat {
        if b.side != side {
          receive(b, age, h, live)
        } else if b.move == .bite {
          bite(age, h, live)
        } else if !b.ranged {
          ram(b, age + (b.performanceAge - b.age), h, live)
        } else if b.move == .waterGun || b.move == .waterPulse {
          water(b.move == .waterPulse, age, h, live)
        } else {
          display(b, age, h, live)
        }
        if b.knockout && b.side == side && cheerTime <= 0 {
          breach(winTime, false, proud)
        }
      } else if won {
        breach(80, false, 1)
      } else if arrival >= 0 && arrival < 46 {
        let t = arrival - offset
        // The partner's release clock parks at 34. Leave seven frames
        // for the trailing fin sample to finish settling there too.
        let unfold = 1 - smooth(t, 7, 19)
        let catchUp = pulse(t, 12, 19, 20, 27)
        angle += V(-0.42, 0.56, -0.61) * unfold + V(0.19, -0.14, 0.24) * catchUp
        shift.y -= 0.135 * catchUp
        sweep += 0.62 * unfold - 0.39 * catchUp
        jaw += 0.37 * unfold - 0.16 * catchUp
        gill += catchUp
      }
      if cheerTime > 0 { breach(cheerTime, true, 0) }
      jaw = min(0.6, max(-0.40, jaw))
      gill = min(1, max(-1, gill))
      sweep = min(0.71, max(-0.39, sweep))
      rise = min(0.52, max(-0.56, rise))
    }
  }

  // Solve the offset of a real bind point in the pitched-up stage frame.
  // BattleBeat owns lane travel. Its yaw, lift and scale are still applied
  // after skinning, as are materialization, recall and the trainer turn.
  private static func aim(_ shift: inout V, _ body: Q, _ pivot: V, _ stage: Pose, _ b: BattleBeat) {
    guard !b.missed else { return }
    let h = b.impact
    let point: V
    let target: V
    let weight: Float
    switch b.move {
    case .bite, .pursuit:
      let bite = b.move == .bite
      let time = delay(b)
      weight = bite ? pulse(h, 1, time, 10, 16) : pulse(h, time * 0.44, time, time, time + 6)
      guard weight > 0 else { return }
      // Bite carries the captured point back with the victim until the
      // release. Pursuit intercepts the sidestep once, then slides past.
      var at = b
      at.contact = bite ? min(h, 10) : time
      var victim = Pose(position: .zero, yaw: 0)
      at.apply(&victim, actor: -b.side)
      let axis = V2(0.8, -0.6) * b.side
      let delta = victim.position - stage.position
      var mark = V(dot(delta, V2(axis.y, -axis.x)), victim.lift - stage.lift, 2.26 + dot(delta, axis))
      if bite {
        mark.y += 0.613
        point = V(0, 511, 396) / 768
      } else {
        mark += V(-0.04 * b.side, 0.28, 0)
        let facing = turn(V(victim.tilt, victim.yaw, 0)).act(up)
        mark += facing * V(-0.52, 0.52, -0.52)
        point = V(0, 653, 540) / 768
      }
      target = Q(angle: -stage.yaw, axis: up).act(mark)
    case .headbutt, .tackle, .quickAttack:
      let at = b.performanceAge
      let reach: Float
      if b.move == .headbutt {
        // The fixed Headbutt flash is on the long muzzle at the far
        // mark. From there drive through it to the partner's closer guard.
        weight = pulse(h, 2, 6, 7, 13)
        reach = b.side > 0 ? 1.92 : 2.27
      } else {
        let quick = b.move == .quickAttack
        let rush = smooth(at, quick ? 84 : 140, quick ? 131 : 181)
        let dive = !quick && b.side < 0 ? b.smash : max(rush, smooth(h, 0, 4))
        weight = dive * (1 - smooth(h, 1, 10)) * (1 - smooth(b.age, 216, 263))
        reach = quick ? 2.27 : b.side > 0 ? 2.07 : 2.30
      }
      let axis = V2(0.8, -0.6) * b.side
      let x = -dot(stage.position, V2(axis.y, -axis.x))
      let y = (b.move == .headbutt ? Float(0.64) : 0.52) - stage.lift
      target = Q(angle: -stage.yaw, axis: up).act(V(x, y, reach - dot(stage.position, axis)))
      point = V(0, 653, 540) / 768
    case .waterGun, .waterPulse:
      // Match the existing effect emitters through the launch. The
      // detached rings must not pull the shark along after the third.
      let gun = b.move == .waterGun
      let release = gun ? 231 : Float(63)
      weight = pulse(b.age, 12, gun ? 37 : 45, release, gun ? 263 : 85)
        * (1 - smooth(h, 4, 17))
      let reach = gun ? 0.617 : (b.side > 0 ? 0.79 : 1.36) - 0.0116 * min(10, max(0, b.age - 52))
      let local = V(0, (gun ? 0.448 : 0.81) * (1 - stage.action.x), reach * (1 + 0.31 * stage.action.x))
      target = turn(V(stage.tilt, 0, stage.action.z)).act(local)
      point = gun ? V(0, 474, 446) / 768 : V(0, 476, 539) / 768
    default: return
    }
    let current = pivot + shift + body.act(point - pivot)
    shift += (target - current) * weight
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    var result = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 331, joints.count == 26, joints[0].name == "Hull",
      joints[1].name == "Mandible", joints[10].name == "LPectoral", joints[25].name == "RPupil"
    else { return result }
    let ally = event.ally.species == species
    let side: Float = ally ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = ally ? finish?.cheer ?? 0 : 0
    let won = !ally && finish?.won == false
    let arrival = ally ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    var stage = Pose(position: .zero, yaw: 0)
    beat?.apply(&stage, actor: side)
    if cheer > 0 {
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
      stage.lift += 0.28 * spring
    }
    // Resample the stroke along each flexible edge. This is independent of
    // draw order, previous frames and whether a cartridge frame was skipped.
    func sample(_ lag: Int) -> Stroke {
      Stroke(event.tick, side, beat, cheer, won, event.inBattle ? arrival : -1, lag: lag)
    }
    let now = sample(0), mid = sample(3), late = sample(7)
    let roll = near * (now.angle.z - late.angle.z)
    let steer = near * (now.angle.y - mid.angle.y)
    let nod = now.angle.x - mid.angle.x
    let drive = now.thrust
    let pivot = joints[0].pivot
    var shift = now.shift * V(near, 1, 1)
    let pitch = 0.26 * stage.tilt * (1 - smooth(beat?.impact ?? -1, 23, 37))
    let body = turn(now.angle * V(1, near, near) + V(pitch, 0, 0))
    if let b = beat, b.side == side { aim(&shift, body, pivot, stage, b) }

    func pose(_ i: Int, _ angles: V, _ offset: V = .zero, scale: V = V(repeating: 1)) {
      let p = joints[i].pivot
      let q = turn(angles)
      var frame = M(q)
      frame.columns.0 *= scale.x
      frame.columns.1 *= scale.y
      frame.columns.2 *= scale.z
      frame.columns.3 = SIMD4(p + offset - q.act(p * scale), 1)
      result[i] = result[joints[i].parent] * frame
    }
    result[0] = M(body)
    result[0].columns.3 = SIMD4(pivot + shift - body.act(pivot), 1)
    pose(1, V(now.jaw, 0, 0))
    let curl = min(0.11, max(-0.12, 0.21 * (mid.jaw - now.jaw) - 0.044 * now.gill))
    pose(2, V(curl, 0, 0))
    pose(3, V(-0.18 * nod, -0.32 * steer - 0.09 * near * mid.rudder, -0.12 * roll))
    let vent = 1 + 0.071 * mid.thrust
    pose(4, .zero, forward * (-0.037 * drive), scale: V(vent, vent, 1))
    // The cutouts in the tall dorsal separate the stiff leading section
    // from a narrow tip. Let the keel kick back against that flex.
    pose(5, V(-0.10 * drive, 0, -0.21 * roll))
    pose(6, V(-0.096 * mid.thrust - 0.14 * nod, 0, -0.24 * roll - 0.09 * near * mid.rudder))
    pose(7, V(-0.11 * late.thrust, 0, -0.29 * roll - 0.14 * near * late.rudder))
    pose(8, V(0.16 * drive + 0.14 * nod, 0, -0.16 * roll))
    pose(9, V(0.21 * late.thrust, 0, 0.22 * near * late.rudder - 0.22 * roll))

    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      let lead = s * near
      let i = 10 + k * 3
      let scoop = now.rudder * lead
      // Distribute sweep along the blade. Turning the whole chord at
      // the socket folds the trailing edge back through the shoulder.
      pose(i, V(-0.14 * now.sweep + 0.29 * scoop, s * (0.47 * now.sweep - 0.13 * scoop),
                s * (0.83 * now.rise + 0.57 * scoop)))
      let curl = mid.rise - now.rise + 0.56 * lead * (mid.rudder - now.rudder)
      pose(i + 1, V(-0.13 * mid.sweep, 0.74 * s * mid.sweep - 0.24 * steer,
                    s * (0.42 * mid.rise + 0.52 * curl) - 0.26 * roll))
      pose(i + 2, V(0.24 * lead * late.rudder, 0.28 * s * late.sweep - 0.17 * steer,
                    s * (0.37 * late.rise + 0.33 * (late.rise - mid.rise)) - 0.24 * roll))

      let j = 16 + k * 5
      pose(j, .zero, V(0.004 * s, 0, -0.013) * now.gill)
      pose(j + 1, .zero, V(0.005 * s, 0, -0.017) * mid.gill)
      let narrow = min(0.63, (0.53 + 0.064 * lead) * now.focus)
      let shut = min(1, max(now.blink, narrow))
      let retract = smooth(shut, 0.53, 0.98)
      pose(j + 2, .zero, scale: V(1, 1 - 0.94 * shut, 1))
      let look = 0.009 * now.look + 0.006 * now.focus
      let gaze = V(-s * 0.53 * look, -0.004 * now.focus, look)
      let hide = V(-0.10 * s, 0, -0.015) * retract
      pose(j + 3, .zero, gaze + hide, scale: V(1, 1 - 0.72 * shut, 1))
      pose(j + 4, .zero, gaze * 0.42)
    }

    // Check support at the notched ventral point, both swept blades and
    // the chin. Preserve an air gap through banks, even on the losing side.
    func height(_ i: Int, _ x: Float, _ y: Float, _ z: Float) -> Float {
      (result[i] * SIMD4(x / 768, y / 768, z / 768, 1)).y
    }
    var bottom = min(height(9, 0, 0, -209), height(9, 0, 74, -134), height(1, 0, 427, 327))
    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      let i = 10 + 3 * k
      bottom = min(bottom, height(i, s * 394, 627, -237), height(i + 1, s * 550, 639, -312),
                   height(i + 2, s * 690, 669, -371), height(i + 2, s * 794, 669, -347))
    }
    let clearance = max(0, 0.064 - bottom - stage.lift)
    // Counter the stage rotation about the ground. Pitch is already
    // included above about the shark's center of mass.
    let level = M(Q(angle: -stage.tilt, axis: right))
    for i in result.indices {
      result[i].columns.3.y += clearance
      result[i] = level * result[i]
    }
    return result
  }
}
