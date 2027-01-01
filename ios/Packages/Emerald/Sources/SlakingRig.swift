import simd

// Regular #289, after skin289.mjs. All poses use +Z toward the other mark.
// Choreograph on the camera side, then reflect the performance (not the mesh).
enum SlakingRig {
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

  // Each link has a forward swing from vertical and an outward spread.
  // Keep the wrist drag and palm roll separate from the four knuckle hinges.
  private struct Arm {
    var swing: SIMD4<Float>
    var hand: V
    var prop: Float = 0

    init(
      _ upper: Float, _ out: Float, _ lower: Float, _ reach: Float,
      _ wrist: Float, _ roll: Float, _ curl: Float
    ) {
      swing = SIMD4(upper, out, lower, reach)
      hand = V(wrist, roll, curl)
    }

    mutating func aim(_ w: Float, _ a: Arm) {
      swing += (a.swing - swing) * w
      hand += (a.hand - hand) * w
      prop += (a.prop - prop) * w
    }

    static let hang = Arm(-0.35, 0.54, 0.88, 0.11, -0.31, 0.09, 0.49)
    static let guardUp = Arm(0.38, 0.69, 1.92, -0.41, 0.24, -0.32, 0.87)
    static let stretch = Arm(1.83, 1.01, 2.39, 0.34, 0.31, 0.48, 0.11)
  }

  private struct Step {
    var travel = V.zero
    var heel: Float = 0
  }

  private struct Motion {
    var shift = V(-0.048, -0.129, -0.046)
    var hips = V(0.08, 0.045, 0.015)
    var chest = V(0.48, 0.10, 0.11)
    var face = V(0.12, -0.08, -0.096)
    var jaw: Float = 0.066
    var lid: Float = 0.18
    var snout: Float = 0
    var crest: Float = 0
    var ruff: Float = 0
    var belly: Float = 0
    var lead = Arm.hang
    var far = Arm(0.01, 0.45, 0.82, 0.21, -0.13, 0, 0.58)
    var front = Step(), back = Step()
    // Rigid travel in battle coordinates, independent of movement over the feet.
    var travel = V.zero

    init(_ tick: Int, _ free: Float) {
      far.prop = 1
      let t = Float(tick % 540)
      // Two short breaths, then the head sinks. One last effort to stay
      // awake, a full yawn and a double take as the nose snaps back up.
      let doze = pulse(t, 112, 205, 218, 239) + 0.53 * pulse(t, 243, 275, 278, 295)
      let gaping = pulse(t, 309, 379, 401, 447)
      let start = pulse(t, 422, 449, 453, 491)
      let sniff = pulse(t, 452, 461, 463, 472) + pulse(t, 474, 480, 482, 494)
      let breath = sin(t * (.pi / 90) - 0.6)
      let trail = sin(t * (.pi / 90) - 1.42)
      let sway = sin(t * (.pi / 270))
      let blink = pulse(t, 49, 55, 57, 67) + pulse(t, 469, 473, 475, 481)
      shift += V(-0.02 * sway, 0.021 * breath - 0.042 * doze + 0.031 * gaping, 0.018 * trail) * free
      chest += V(0.13 * doze - 0.21 * gaping - 0.048 * breath, 0.081 * sway, 0.055 * doze) * free
      face +=
        V(
          0.37 * doze - 0.43 * gaping - 0.23 * start + 0.05 * trail,
          0.16 * sway + 0.27 * start, -0.18 * doze + 0.18 * start) * free
      lid += (0.81 * max(blink, max(doze, gaping)) - 0.55 * start) * free
      jaw += (0.071 * doze + 0.61 * gaping + 0.043 * trail - 0.052 * start) * free
      snout = (0.17 * sniff + 0.046 * breath) * free
      belly = (0.86 * breath + 0.58 * gaping) * free
      ruff = (0.065 * trail + 0.12 * gaping) * free
      crest = (0.096 * trail - 0.19 * doze + 0.32 * start - 0.14 * sniff) * free
      lead.swing += SIMD4(0.11 * sway, 0.05 * trail, 0.14 * breath, -0.08 * sway) * free
      lead.hand += V(-0.13 * trail, 0.16 * sway, 0.096 * breath) * free
      lead.aim(gaping * free, Arm(0.13, 0.97, 1.68, 0.19, -0.42, 0.54, 0.13))
      lead.aim(start * free, .guardUp)
    }

    mutating func enter(_ t: Float, _ end: Float) {
      let air = pulse(t, -1, 5, end - 11, end)
      let thud = pulse(t, end - 7, end + 1, end + 2, end + 7)
      let bounce = pulse(t, end + 1, end + 4, end + 4, end + 7)
      shift.y -= 0.082 * thud
      chest.x += 0.22 * thud - 0.19 * air
      face.x += 0.27 * bounce - 0.18 * air
      lid += 0.74 * thud
      crest += 0.36 * thud - 0.28 * bounce
      belly -= 0.9 * bounce
      lead.aim(air, .stretch)
      far.aim(air, .guardUp)
      front.travel = V(0.05, 0.11, 0.11) * air
      back.heel = 0.59 * air
    }

    mutating func call(_ b: BattleBeat, _ weight: Float, _ yawn: Bool) {
      let t = b.age
      let gather = pulse(t, 6, 42, 48, 81) * weight
      let voice = min(1, max(b.force, pulse(t, 42, 92, 128, 195))) * weight
      let settle = pulse(t, 143, 177, 181, 212) * weight
      let glare = b.move == .leer || b.move == .block
      let flex = b.targetsSelf && b.move != .howl
      let growl = glare || flex || yawn ? 0 : voice
      let trill = sin(t * 0.19) * growl
      shift.y += (glare ? -0.044 : 0.087) * voice - 0.059 * gather - 0.033 * settle
      chest.x += 0.17 * gather + (glare ? 0.24 : -0.34) * voice + 0.09 * settle
      face.x += 0.13 * gather + (glare ? 0.11 : yawn ? -0.52 : -0.36) * voice + 0.072 * trill
      face.y += 0.19 * gather + 0.08 * settle
      lid += (glare ? 0.39 : yawn ? 0.8 : -0.55) * voice + 0.57 * settle
      jaw += (glare ? -0.06 : flex ? 0.12 : 0.57) * voice + 0.081 * trill
      snout += 0.14 * gather + 0.062 * trill
      belly += 1.1 * gather - 0.74 * growl
      crest += 0.22 * gather - 0.29 * voice + 0.32 * settle
      ruff += 0.21 * voice + 0.07 * trill
      lead.aim(gather, .guardUp)
      let show = Arm(0.62, 0.98, 2.38, -0.19, -0.22, 0.46, flex ? 1 : 0.17)
      lead.aim(voice, glare ? .hang : yawn ? .stretch : show)
      if !glare { far.aim(voice, flex ? show : Arm(-0.62, 0.93, 0.87, 0.52, -0.31, 0.29, 0.28)) }
    }

    // The written HP edge can arrive while still winding up. Match the
    // visible delay on either side of the shot, including a late slash.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .scratch, .cut:
        let cut = b.move == .cut
        let set =
          smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
          * (1 - smooth(b.age, 217, 262))
        return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - set)
      case .focusPunch, .lowKick, .poisonSting: return 7
      case .rockSmash, .bide: return 8
      case .pursuit: return 7
      case .furyCutter, .armThrust, .spark: return 6
      case .bite, .peck, .thunderShock: return 4
      case .mudSlap: return 3
      case .waterGun: return 2
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 19
      case .vitalThrow: return 22
      default: return 0
      }
    }

    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge
      let name = b.move.rawValue
      let counter = name == "counter" || b.move == .bide
      let bluff = name == "faint attack" || name == "feint attack" || b.move == .pursuit
      let rake = bluff || b.move == .scratch || b.move == .cut || b.move == .furyCutter
      let ram = name == "facade" || b.move == .tackle || b.move == .quickAttack
      let hammer = b.move == .pound || b.move == .rockSmash
      let quick = bluff || b.move == .quickAttack || b.move == .focusPunch
      let delay = Self.delay(b)
      let h = b.impact - delay
      let release = smooth(h, 6, min(25, 32 - delay))
      let recover = 1 - smooth(b.impact, 23, 37)
      let windup = quick ? Float(46) : 83
      let contact = b.missed ? 0 : b.contact ?? 0
      let stroke: Float = b.move == .pound ? 4 : b.move == .tackle && b.side < 0 ? 5 : 3
      let snap = smooth(contact, 0, max(delay, stroke))
      let drawBack = smooth(t, 9, windup) * weight
      let wind = drawBack * (1 - snap)
      let coil = pulse(t, 4, windup * 0.77, windup, windup + 30) * weight * (1 - snap)
      let hit = snap * (1 - release)
      let through = min(h, contact - stroke)
      let across = pulse(through, 0, 5, 7, 18) * recover
      let land = pulse(b.impact, 21, 27, 28, 37)
      let lag = pulse(b.impact, 25, 30, 31, 37)

      // Throw the mass in one bound. Hold the feet on the landing mark
      // through the blow, even if the cartridge waits there indefinitely.
      let go = smooth(t, windup, windup + (quick ? 42 : 64)) * weight
      let approach = ram ? 0.67 * go : go
      let advance = approach + (1 - approach) * snap
      let reach = advance * (1 - release)
      let outbound =
        4 * go * (1 - go) * (1 - snap)
        + 4 * snap * (1 - snap) * (1 - approach)
      let returning = 4 * release * (1 - release)
      let air = outbound + returning
      let distance: Float = ram ? 1.18 : counter ? 1.04 : rake ? 0.83 : 0.94
      travel = V(
        bluff ? -0.47 * outbound : 0.10 * air,
        (hammer ? 0.39 : 0.18) * outbound
          + 0.21 * returning, distance * reach)
      front.travel = V(0.05, 0.11, 0.16) * outbound + V(0, 0.071, -0.11) * returning
      back.travel = V(0, 0.04, -0.16) * outbound + V(-0.02, 0.13, 0.09) * returning
      back.heel = 0.43 * air + 0.32 * hit
      shift += V(-0.052, -0.068, -0.084) * coil + V(0.074, -0.021, 0.13) * hit
      shift.y += 0.067 * outbound - 0.081 * land
      hips.y += 0.16 * wind - 0.22 * hit - 0.06 * across
      chest += V(0.13 * coil - 0.24 * wind, 0.47 * wind, -0.07 * coil)
      chest += V(ram ? 0.39 : 0.15, ram ? -0.76 : -0.52, -0.23) * hit
      chest += V(0.22, -0.27, -0.13) * across + V(0.26 * land, 0.12 * returning, 0)
      face += V(-0.13, -0.15, 0.094) * wind + V(ram ? 0.42 : -0.095, 0.19, 0.13) * hit
      face.x += 0.23 * lag
      jaw += 0.22 * wind + 0.33 * hit - 0.14 * across
      lid += -0.54 * wind + 0.47 * across + 0.65 * lag
      crest += -0.31 * outbound + 0.4 * across - 0.19 * returning + 0.29 * lag
      ruff += 0.21 * outbound - 0.18 * hit + 0.16 * lag
      belly += -0.79 * coil + 0.62 * hit - 0.8 * lag

      // Counter catches in both palms, then lifts under the chin. The
      // false retreat shows the back of the hand before an open slap.
      let load = Arm(-0.92, 0.81, 0.82, 0.18, -0.19, 0.28, 0.92)
      let draw = Arm(1.96, 1.03, 2.62, 0.14, 0.34, 0.48, hammer ? 0.96 : 0.25)
      let hide = Arm(-0.78, 1.06, 1.27, 0.63, -0.13, -0.46, 0.23)
      // While waiting for damage the planted shoulder keeps rising,
      // the nostrils flare and the loose hand gradually closes.
      let strain = pulse(t, windup + 43, windup + 99, windup + 111, windup + 162) * wind
      chest.x -= 0.082 * strain
      snout += 0.14 * strain
      face.x += 0.09 * strain
      belly += 0.87 * strain
      let armed = drawBack * (1 - snap * release)
      lead.aim(armed, counter ? .guardUp : bluff ? hide : rake || hammer ? draw : load)
      if bluff {
        let feint = pulse(t, 19, 45, 64, 99) * wind
        chest.y += 0.24 * feint
        face.x += 0.27 * feint
        lid += 0.93 * feint
      }
      far.aim(armed, .guardUp)
      var blow = Arm(1.17, 0.11, 1.48, -0.065, -0.06, 0.82, 1)
      if ram {
        blow = Arm(0.38, 0.65, 1.05, -0.14, 0.22, 0.23, 0.92)
      } else if counter {
        blow = Arm(0.95, 0.21, 1.98, -0.19, 0.16, -0.53, 1)
        lead.aim(armed * go, Arm(-0.65, 0.61, 1.21, 0.14, 0.15, -0.53, 0.92))
      } else if rake {
        blow = Arm(1.43, 0.21, 1.24, -0.12, -0.28, -0.43, 0.19)
      } else if hammer {
        blow = Arm(1.49, 0.15, 0.91, -0.12, -0.28, 0.44, 0.91)
      }
      lead.hand.z += (rake ? 0.19 : 0.063) * strain
      lead.swing.y += 0.078 * strain
      lead.aim(hit, blow)
      far.aim(hit, Arm(-0.97, 0.68, 0.28, 0.46, -0.37, 0.22, 0.53))
      if counter {
        lead.aim(across, Arm(1.37, 0.57, 2.49, -0.12, 0.21, -0.29, 0.87))
      } else if bluff {
        lead.aim(across, Arm(1.19, 0.42, 1.63, -0.52, 0.13, -0.38, 0.16))
      } else if !ram {
        lead.aim(across, Arm(1.07, 0.32, 0.81, -0.19, -0.19, 0.47, 0.66))
      }
      lead.aim(returning, .guardUp)
      far.aim(returning, Arm(-0.21, 0.91, 0.71, 0.61, -0.23, 0.18, 0.31))
      if b.missed {
        // Reach after the slipping opponent and stumble onto the far foot.
        // This is all on the message clock. No fictitious damage edge.
        let stumble = pulse(b.age, 63, 91, 100, 137)
        chest += V(0.43, -0.68, -0.27) * stumble
        face += V(0.22, -0.29, 0.16) * stumble
        lead.aim(stumble, Arm(1.18, 0.41, 1.37, -0.23, -0.45, 0.1, 0.14))
        far.aim(stumble, Arm(-1.08, 0.81, 0.33, 0.24, -0.12, 0.36, 0.27))
        front.travel += V(0, 0.14, 0.12) * arc(b.age, 63, 96)
      }
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float) {
      let t = b.impact
      let h = t - Self.delay(b)
      let brace =
        b.targetsSelf
        ? 0
        : b.status || b.move == .absorb
          ? b.pressure
          : smooth(b.performanceAge, 24, 98)
      let block = brace * weight * (1 - smooth(h, 0, 5))
      chest += V(0.11, -0.27, -0.19) * block
      face += V(0.04, 0.12, 0.16) * block
      lead.aim(block, .guardUp)
      lid += 0.18 * block
      if b.missed {
        let duck = pulse(b.age, 42, 78, 96, 139)
        shift.y -= 0.081 * duck
        chest += V(0.28, 0.58, 0.23) * duck
        front.travel += V(0, 0.12, 0.09) * duck
        far.aim(duck, .hang)
        return
      }

      let down = b.move == .rockTomb || b.move == .pound || b.move == .vitalThrow
      let early = b.move == .doubleKick && !b.knockout ? pulse(t, 7, 10, 11, 17) : 0
      let shock = pulse(h, 0, 4, 5, 12) + 0.64 * early
      let whip = pulse(h, 1, 7, 8, 16)
      let catchSelf = pulse(h, 7, 14, 16, 25) * (1 - smooth(t, 30, 37))
      let land = pulse(t, 24, 30, 31, 37)
      let sink = catchSelf + 0.62 * land
      shift += V(-0.08, down ? -0.064 : 0.06, -0.069) * shock
      shift.y -= 0.074 * sink
      chest += V(down ? 0.39 : -0.72, 0.49, 0.25) * shock + V(0.33, -0.28, -0.19) * sink
      face += V(down ? 0.47 : -0.51, 0.44, -0.36) * whip + V(0.31, -0.19, 0.12) * sink
      snout -= 0.16 * shock
      jaw += 0.43 * whip + 0.12 * early
      lid += 0.81 * shock + 0.42 * catchSelf
      belly -= 1.1 * shock - 0.82 * catchSelf
      crest += 0.44 * shock - 0.31 * whip + 0.29 * sink
      ruff += 0.2 * whip - 0.081 * sink
      lead.aim(whip, .stretch)
      far.aim(max(block * 0.48, whip), Arm(-0.68, 1.03, 1.23, 0.43, -0.37, 0.16, 0.15))
      back.travel = V(-0.04, 0.11, -0.06) * whip
      front.heel = 0.38 * whip

      if b.knockout {
        // Knees go first, arms spread, then the chin drops onto the ruff.
        let fall = smooth(h, 8, 22)
        let limp = smooth(h, 14, 30)
        let nod = pulse(h, 20, 26, 27, 38)
        shift += (V(-0.034, -0.235, -0.084) - shift) * fall
        chest += (V(0.99, -0.18, 0.21) - chest) * fall
        face += (V(1.19 + 0.17 * nod, -0.22, 0.29) - face) * limp
        jaw += (0.15 - jaw) * limp
        lid += (1 - lid) * limp
        crest += (0.41 * nod - 0.19 - crest) * limp
        lead.aim(fall, Arm(-0.35, 1.02, 0.98, 0.41, -0.21, 0.21, 0.23))
        far.aim(fall, Arm(0.04, 0.98, 1.29, 0.21, -0.14, 0.42, 0.34))
        far.prop += (1 - far.prop) * limp
      }
    }

    mutating func celebrate(_ t: Float) {
      // A big stretch, a fist overhead, then already nodding off again.
      let dip = pulse(t, 0, 10, 12, 20)
      let stretch = pulse(t, 9, 22, 30, 46)
      let thud = pulse(t, 33, 41, 43, 53)
      let boast = pulse(t, 32, 48, 55, 71)
      let snooze = pulse(t, 51, 63, 65, 80)
      shift.y += 0.09 * stretch - 0.056 * dip - 0.071 * thud
      chest += V(0.2 * dip - 0.55 * stretch + 0.26 * thud, 0.24 * boast, 0.12 * boast)
      face.x += -0.43 * stretch + 0.41 * snooze
      jaw += 0.54 * stretch + 0.15 * boast
      lid += 0.75 * snooze - 0.42 * boast
      crest += -0.29 * stretch + 0.34 * thud - 0.13 * snooze
      ruff += 0.19 * stretch - 0.1 * thud
      lead.aim(stretch, .stretch)
      far.aim(stretch, .stretch)
      lead.aim(boast, Arm(1.21, 0.97, 2.86, -0.12, -0.14, 0.41, 1))
      front.travel = V(0.02, 0.115, 0.11) * stretch
      back.heel = 0.51 * stretch
    }
  }

  // Two rigid links with a preferred bend plane. Legs point the knee out
  // past the belly. On the weight-bearing arm the elbow tracks backward.
  private static func bend(_ a: V, _ b: V, _ target: V, _ pole: V) -> (Q, Q) {
    let n = normalize(target)
    let tangent = normalize(pole - n * dot(pole, n))
    let d = min(length(target), length(a) + length(b) - 0.0001)
    let along = (length_squared(a) - length_squared(b) + d * d) / (2 * d)
    let first = n * along + tangent * sqrt(max(0, length_squared(a) - along * along))
    return (
      Q(from: normalize(a), to: normalize(first)),
      Q(from: normalize(b), to: normalize(n * d - first))
    )
  }

  private struct Leg {
    let i: Int
    let hip, thigh, shin, ankle, pole: V
    let sole, toe: Q

    init(_ j: [RescueJoint], _ i: Int, _ s: Float, _ step: Step, _ lead: Bool, _ hips: Q) {
      self.i = i
      hip = hips.act(j[i].pivot - j[0].pivot)
      thigh = j[i + 1].pivot - j[i].pivot
      shin = j[i + 2].pivot - j[i + 1].pivot
      let ball = j[i + 3].pivot
      toe = Q(angle: s * (lead ? 0.22 : 0.35), axis: y)
      sole = toe * Q(angle: step.heel, axis: x)
      let spread = V(s * 0.091, 0, lead ? 0.078 : -0.061)
      ankle = ball + spread + step.travel + sole.act(j[i + 2].pivot - ball)
      pole = V(s * 0.64, 0, 1)
    }

    func ceiling(_ root: V) -> Float {
      let v = ankle - root - hip
      let reach = length(thigh) + length(shin) - 0.0002
      return ankle.y - hip.y + sqrt(max(0, reach * reach - v.x * v.x - v.z * v.z))
    }

    func solve(_ root: V, _ q: inout [Q]) {
      let (upper, lower) = bend(thigh, shin, ankle - root - hip, pole)
      q[i] = upper
      q[i + 1] = lower
      q[i + 2] = sole
      q[i + 3] = toe
    }
  }

  private static func arm(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ pose: Arm,
    _ chest: V, _ yaw: Float, _ lag: Float, _ q: inout [Q]
  ) {
    let h = i + 4
    let a = j[i + 2].pivot - j[i + 1].pivot
    let b = j[h].pivot - j[i + 2].pivot
    let swing = pose.swing
    let base = Q(angle: yaw, axis: y)
    func aim(_ pitch: Float, _ spread: Float) -> Q {
      turn(V(-pitch, 0, s * spread))
    }
    func bind(_ v: V) -> Q {
      aim(atan2f(v.z, -v.y), asinf(s * normalize(v).x)).inverse
    }
    let raise = 0.19 * swing.y + 0.11 * swing.x - 0.31 * pose.prop
    q[i] = q[10] * turn(V(0, -s * 0.21 * swing.x, s * raise))
    let socket = chest + q[10].act(j[i].pivot - j[10].pivot)
    let shoulder = socket + q[i].act(j[i + 1].pivot - j[i].pivot)
    var upper = base * aim(swing.x, swing.y) * bind(a)
    var lower = base * aim(swing.z, swing.w) * bind(b)
    let down = normalize(b)
    var wrist = base * aim(swing.z + pose.hand.x, swing.w) * bind(b)
    wrist *= Q(angle: s * pose.hand.y, axis: down)
    var curl = pose.hand.z

    // The D knuckle bears the weight.
    // At 0.68 curl the low point on the packed ring is 0.35066 below
    // the wrist on either hand.
    if pose.prop > 0 {
      let target = V(s * 0.66, 0.35067, 0.29)
      let (u, l) = bend(a, b, target - shoulder, V(s * 0.87, 0, -0.61))
      upper = simd_slerp(upper, u, pose.prop)
      lower = simd_slerp(lower, l, pose.prop)
      let plant = Q(from: down, to: normalize(V(s * 0.03, -1, 0.06)))
      wrist = simd_slerp(wrist, plant, pose.prop)
      curl += (0.68 - curl) * pose.prop
    }
    q[i + 1] = upper
    q[h] = wrist
    q[i + 15] = simd_slerp(q[i], upper, 0.5)

    let across = j[h + 3].pivot - j[h + 9].pivot
    let hinge = normalize(across - dot(across, down) * down)
    let palm = s * cross(down, hinge)
    for k in stride(from: h + 3, through: h + 9, by: 2) {
      let little = Float(k - h - 6) / 3
      let grip = curl + little * 0.073 * (1 - pose.prop) * (1 - curl)
      let fan = Q(angle: s * 0.098 * little * (1 - curl) * (1 - pose.prop), axis: palm)
      q[k] = wrist * fan * Q(angle: -s * 1.12 * grip, axis: hinge)
      q[k + 1] = q[k] * Q(angle: -s * 1.72 * grip, axis: hinge)
    }
    let thumb = normalize(j[h + 2].pivot - j[h + 1].pivot)
    let tuck = smooth(curl, 0.12, 0.90)
    q[h + 1] = wrist * Q(from: thumb, to: normalize(thumb + (palm - 0.95 * hinge) * tuck))
    q[h + 2] = wrist * Q(from: thumb, to: normalize(thumb + (0.31 * palm - 1.8 * hinge) * tuck))

    // The folded elbow can carry a loose finger below the sole plane.
    // Bound the five pads along their actual bent axes and open the elbow
    // just enough to clear them. Blend into the measured knuckle contact.
    let elbow = shoulder + upper.act(a)
    let v = lower.act(b)
    var depth: Float = 0
    for k in stride(from: h + 1, through: h + 9, by: 2) {
      let knuckle = wrist.act(j[k].pivot - j[h].pivot)
      let phalanx = j[k + 1].pivot - j[k].pivot
      let hook = knuckle + q[k].act(phalanx)
      let tip = hook + q[k + 1].act(normalize(phalanx)) * (k == h + 1 ? 0.08 : 0.14)
      depth = max(depth, 0.061 - min(knuckle.y, hook.y, tip.y))
    }
    let clearance = 0.35067 + (depth - 0.35067) * min(1, (1 - pose.prop) * 10)
    if elbow.y + v.y < clearance {
      let rise = min(clearance - elbow.y, length(v) - 0.001)
      let horizontal = V(v.x, 0, v.z)
      let direction = length_squared(horizontal) > 1e-8 ? normalize(horizontal) : z
      let reach = sqrt(max(0, length_squared(v) - rise * rise))
      lower = Q(from: normalize(v), to: normalize(direction * reach + y * rise)) * lower
    }
    q[i + 2] = lower
    q[i + 3] = lower * turn(V(0.24 * pose.hand.x + lag, s * lag, 0))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[26].name == "Brow", joints[32].name == "LHand",
      joints[59].name == "RDeltoid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let cheer = own ? event.finish?.cheer ?? 0 : 0
    let entry = own ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let end: Float = own ? 27 : 25
    var busy = pulse(cheer, 0, 10, 64, 80)
    var weight: Float = 0
    if let b = beat {
      let limit: Float =
        b.status
        ? b.statusDuration - 1
        : b.move == .absorb
          ? 425
          : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 42, limit)
      let acting = smooth(b.age, 0, 18) * weight * (1 - smooth(b.impact, 19, 37))
      busy = max(busy, acting)
      if b.knockout {
        let hold: Float = b.side == side ? 1 - smooth(b.impact, 76, 89) : 1
        busy = max(busy, smooth(b.impact, 0, 6) * hold)
      }
    } else if event.inBattle {
      busy = max(busy, pulse(entry, -1, 6, end, end + 7))
    }
    var m = Motion(event.tick, 1 - busy)
    var tilt: Float = 0
    var yaw: Float = 0
    var offset = V.zero
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: side)
      tilt = stage.tilt
      yaw = stage.yaw
      // Work in the lane before Field's pitch and yaw. The small-fighter
      // approach would put this long arm through the other battler.
      // Use the printed move names for Norman's set so the rig also
      // compiles with the smaller rescue move enum.
      let move = b.move.rawValue
      let yawn = move == "yawn" || move == "slack off"
      // Its shadow carries the body, so nothing here may bring it home.
      let shadowed = b.side == side && b.move == .faintAttack && !b.missed
      if shadowed {
        tilt = 0
        yaw = 0
      }
      if b.side == side {
        if shadowed {
          m.travel = .zero
        } else if b.ranged || yawn {
          m.call(b, weight * (1 - smooth(b.impact, 0, 31)), yawn)
        } else {
          m.strike(b, weight)
        }
        if b.knockout && cheer == 0 {
          let t = (b.impact - 34) * 1.5
          m.celebrate(t)
          m.travel.y += 0.22 * sin(.pi * smooth(t, 13, 39))
        }
      } else {
        m.receive(b, weight)
      }
      if !shadowed && (b.side == side || (b.status && !b.missed)) {
        offset =
          -V(
            dot(stage.position, V2(-0.6, -0.8) * side), stage.lift,
            dot(stage.position, V2(0.8, -0.6) * side)) / max(0.001, stage.scale)
      }
    } else if event.inBattle {
      m.enter(entry, end)
    }
    if cheer > 0 {
      m.celebrate(cheer)
      let flight = smooth(cheer, 13, 39)
      let spring = sin(.pi * flight)
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      tilt += 0.12 * (crouch - spring)
      yaw -= 1.38 * (smooth(cheer, 4, 45) - flight) + 0.22 * spring
    }

    let mirror = V(1, near, near)
    var q = Array(repeating: Q(angle: 0, axis: y), count: joints.count)
    q[0] = turn(m.hips * mirror)
    q[10] = turn(m.chest * mirror)
    q[9] = simd_slerp(q[0], q[10], 0.52)
    let front = Leg(joints, own ? 5 : 1, near, m.front, true, q[0])
    let back = Leg(joints, own ? 1 : 5, side, m.back, false, q[0])
    var root = joints[0].pivot + m.shift * V(near, 1, 1)
    root.y = min(root.y, front.ceiling(root), back.ceiling(root))
    front.solve(root, &q)
    back.solve(root, &q)
    let chest = root + q[9].act(joints[10].pivot - joints[9].pivot)
    arm(joints, own ? 44 : 28, near, m.lead, chest, near * m.chest.y, m.crest * 0.34, &q)
    arm(joints, own ? 28 : 44, side, m.far, chest, near * m.chest.y, m.crest * 0.19, &q)

    q[21] = turn(m.face * mirror)
    q[20] = simd_slerp(q[10], q[21], 0.43)
    q[22] = q[21] * Q(angle: m.jaw, axis: x)
    q[23] = q[21] * turn(V(m.crest, 0, 0.42 * m.crest))
    q[24] = q[21] * turn(V(m.crest * 0.77, 0, -0.56 * m.crest))
    q[25] = q[21] * Q(angle: m.snout, axis: x)
    q[26] = q[21] * Q(angle: 0.29 * m.lid, axis: x)
    q[27] = q[9] * Q(angle: -0.123 * m.belly, axis: x)
    q[11] = simd_slerp(q[10], q[20], 0.57)
    q[12] = q[11] * Q(angle: -0.12 - m.ruff, axis: x)
    q[13] = q[11] * Q(angle: m.ruff + 0.34 * m.crest, axis: x)
    for i in [14, 17] {
      let s: Float = i == 14 ? 1 : -1
      let lift = i == 14 ? q[28] : q[44]
      q[i] = q[11] * turn(V(-0.12 - 0.72 * m.ruff, 0, s * (0.10 + m.ruff)))
      q[i + 1] = lift * Q(angle: s * (0.051 + max(-0.04, 0.64 * m.ruff)), axis: z)
      q[i + 2] = q[11] * turn(V(m.ruff, 0, s * m.ruff))
    }

    let undo = Q(angle: -tilt, axis: x) * Q(angle: -yaw, axis: y)
    let origin = undo.act(root + m.travel * V(near, 1, 1) + offset)
    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    for (i, j) in joints.enumerated() {
      let r = undo * q[i]
      let pivot = j.parent < 0 ? SIMD4(origin, 1) : result[j.parent] * SIMD4(j.pivot, 1)
      var mat = simd_float4x4(r)
      mat.columns.3 = pivot - SIMD4(r.act(j.pivot), 0)
      result.append(mat)
    }
    return result
  }
}
