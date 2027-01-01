import simd

// Regular 334 (BPEE 359). All angles are in the dex bind axes, +Z through
// the bill. Port and starboard are contiguous 13-joint chains in skin334.
enum AltariaRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private typealias Span = SIMD4<Float>  // mantle, coverts, wrist, cloud tip

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ bank: Float = 0) -> Q {
    Q(angle: yaw, axis: V(0, 1, 0)) * Q(angle: pitch, axis: V(1, 0, 0))
      * Q(angle: bank, axis: V(0, 0, 1))
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private struct Flight {
    // Local to the battler's mark. Positive X is the camera-side wing.
    var keel = V(0, 0.90, -0.04)
    var body = V.zero
    var neck: Float = 0
    var throat: Float = 0
    var lean: Float = 0
    var look = V.zero  // absolute gaze, decoupled from body bank
    var gape: Float = 0
    var blink: Float = 0
    var crest: Float = 0
    var trail: Float = 0
    var fan: Float = 0
    var rudder: Float = 0
    var flick: Float = 0
    var tuck: Float = 1
    var plant: Float = 0
    var sight: Float = 0
    var peck: Float = 0
    var slice: Float = 0
    var elevation = Span.zero
    var sweep = Span.zero
    var twist: Float = 0
    var split: Float = 0
    var stagger: Float = 0

    // Angles are tangents along a continuous, thick cloud. A lifted elbow
    // can carry a still-falling tip, then reverse before the wrist crests.
    mutating func wings(_ up: Span, _ back: Span, _ feather: Float, _ weight: Float) {
      elevation += (up - elevation) * weight
      sweep += (back - sweep) * weight
      twist += (feather - twist) * weight
    }

    init(_ tick: Float, _ quiet: Float) {
      // A pair of unequal strokes and a long sailing interval. The wing
      // pulls air first, then the keel rises and the shanks trail behind.
      let t = tick.truncatingRemainder(dividingBy: 163)
      func lift(_ lag: Float) -> Float {
        let x = t - lag
        return pulse(x, 1, 25, 27, 45) - 0.91 * pulse(x, 27, 45, 46, 70)
          + 0.68 * pulse(x, 50, 77, 79, 94) - 0.59 * pulse(x, 79, 94, 97, 122)
      }
      let wing = lift(0)
      let beat = Span(wing, lift(4), lift(9), lift(14))
      elevation = Span(0.19, 0.24, 0.08, -0.09) + Span(0.34, 0.63, 0.71, 0.79) * beat
      sweep = Span(0.07, 0.14, 0.24, 0.35) + Span(0.06, 0.13, 0.17, 0.23) * beat
      twist = 0.23 * (lift(11) - wing)
      let rise = pulse(t, 33, 57, 60, 87) + 0.7 * pulse(t, 84, 108, 113, 155)
      let drift = sin(tick * 0.024)
      let breath = sin(tick * 0.064)
      let listen = tick.truncatingRemainder(dividingBy: 349)
      let ear = pulse(listen, 22, 35, 63, 83) * quiet
      let glance = pulse(listen, 211, 228, 266, 292) * quiet
      let chirp = (pulse(listen, 64, 70, 71, 79) + 0.71 * pulse(listen, 79, 84, 85, 94)) * quiet
      blink = pulse(listen, 19, 22, 23, 27) + pulse(listen, 181, 184, 185, 190)
        + pulse(listen, 196, 198, 199, 203)
      keel += V(0.072 * drift, 0.155 * rise - 0.057 * wing, 0.054 * breath)
      body = V(0.046 * wing - 0.049 * rise, 0.095 * drift, -0.074 * drift)
      neck = -0.09 + 0.074 * breath + 0.14 * ear
      throat = 0.16 - 0.056 * breath - 0.16 * chirp
      lean = 0.14 * ear - 0.13 * glance
      look = V(0.15 + 0.033 * breath + 0.12 * ear - 0.27 * chirp,
        0.11 * drift + 0.36 * ear - 0.48 * glance, 0.31 * ear - 0.18 * glance)
      gape = 0.65 * chirp
      crest = 0.11 * sin(tick * 0.064 - 1) + 0.24 * chirp
      trail = -0.16 * drift + 0.09 * lift(17)
      fan = 0.21 + 0.24 * rise
      rudder = 0.13 * sin(tick * 0.024 - 0.7)
      flick = 0.15 * lift(14) - 0.065 * breath
      tuck = 0.84 + 0.12 * rise
      split = 0.072 * drift
    }

    // Fold behind the neck on the climb, bank across the target with the
    // outside cloud, or uncoil the long neck for a centre-line bill strike.
    mutating func dive(_ b: BattleBeat, _ weight: Float, bill: Bool) {
      let t = b.performanceAge
      let h = b.impact
      // Keep the early-result extension in step with MoveGale.peckContact.
      let climb = smooth(b.age, 26, 73) * (1 - smooth(b.age, 225, 263))
      let ready = smooth(t, 28, 76) * weight
      let touch = bill ? 4 + (7 * (1 - climb)).rounded() : 6 + (5 * (1 - ready)).rounded()
      let strike = pulse(h, 0, touch, touch + 1, 25)
      let waiting = weight * (1 - smooth(h, 0, touch))
      let coil = pulse(t, 3, 26, 30, 52) * waiting
      let rise = pulse(t, 28, 53, 54, 81) * waiting
      let hunt = smooth(t, 40, 81) * waiting
      let brake = pulse(h, touch + 1, 18, 19, 31)
      let catchAir = pulse(h, 19, 27, 28, 37)
      let wind = coil + rise
      // Aim the keel through the stroke. Only the last few degrees of
      // extension depend on the actual bill or wing socket (see solve).
      let contact = bill ? V(0, 0.584, 1.246) : V(-0.888, 0.904, 0.979)
      keel += (contact - keel) * strike
      keel += V(0.23, -0.15, -0.20) * coil + V(0.26, 0.29, 0.36) * rise
      keel += (bill ? V(0.07, 0.08, 0.80) : V(-0.39, 0.12, 0.49)) * hunt
      keel += V(-0.29, 0.18, 0.18) * brake + V(0.08, -0.09, -0.11) * catchAir
      body += V(-0.19, 0.49, 0.17) * wind + V(0.31, bill ? -0.18 : -0.48, -0.20) * hunt
      body += V(-0.24, -0.32, 0.18) * brake + V(0.13, 0.19, -0.09) * catchAir
      neck += -0.36 * coil + 0.24 * hunt - 0.29 * brake
      throat += 0.26 * wind - 0.16 * brake
      look += V(0.18, -0.21, 0.08) * rise + V(0.24, 0.09, -0.07) * hunt
      look.x -= 0.18 * brake
      blink = blink * (1 - hunt) + 0.84 * coil
      wings(Span(0.35, 0.81, 1.03, 0.88), Span(0.16, 0.28, 0.44, 0.61), -0.22, coil)
      wings(Span(-0.11, -0.43, -0.48, -0.24), Span(0.12, 0.13, 0.23, 0.51), 0.36, rise)
      wings(Span(0.23, 0.38, 0.25, -0.02), Span(0.24, 0.5, 0.76, 0.97), -0.17, hunt)
      split += 0.19 * rise - 0.16 * hunt
      if !bill { stagger -= 0.54 * hunt }
      if bill {
        if b.move == .peck && !b.missed {
          sight = smooth(t, 46, 75) * waiting
          body.x += 0.29 * sight
          neck += 0.17 * sight
          look.x -= 0.16 * sight
          crest += 0.28 * sight
        }
        peck = strike
        body += (V(0.78, 0, 0) - body) * strike
        neck += (0.54 - neck) * strike
        throat += (0.26 - throat) * strike
        look += (V(0.64, 0, 0) - look) * strike
        wings(Span(0.24, 0.38, 0.32, 0.12), Span(0.22, 0.56, 0.82, 1.02), -0.2, strike)
      } else {
        slice = strike
        body += (V(0.14, -0.79, -0.16) - body) * strike
        lean -= 0.27 * strike
        look += (V(0.25, 0.18, 0.21) - look) * strike
        wings(Span(0.14, 0.21, 0.08, -0.05), Span(repeating: 0.16), 0.24, strike)
        stagger -= 0.60 * strike
        split += (-0.14 - split) * strike
      }
      wings(Span(0.31, 0.72, 0.83, 0.44), Span(0, -0.15, -0.23, -0.14), 0.44, brake)
      wings(Span(0, -0.18, -0.26, -0.1), Span(0.1, 0.19, 0.24, 0.36), 0.12, catchAir)
      fan += 0.65 * brake - 0.22 * hunt
      rudder += 0.39 * wind - 0.38 * strike
      flick += 0.27 * strike - 0.34 * brake
      // Stream above the rising back on the plunge. The lateral wake
      // comes through only after the neck clears the far wing.
      crest += 0.23 * hunt + (bill ? 0.52 : 0.18) * strike + 0.3 * brake
      trail += 0.34 * wind - 0.12 * strike + 0.23 * catchAir
      tuck += 0.24 * hunt - 0.34 * brake
    }

    // Pull both feet out of the down, drive them to one fixed mark and
    // keep the ankles there while the keel compresses through the strike.
    mutating func quake(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      let ready = weight * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 0, 22, 24, 43) * ready
      let vault = smooth(t, 24, 64) * ready
      let drop = pulse(h, 0, 7, 13, 24)
      let thump = pulse(h, 5, 8, 9, 15)
      let rebound = pulse(h, 14, 23, 24, 37)
      keel.y += 0.49 * vault - 0.17 * dip + 0.17 * rebound
      body.x += 0.22 * dip - 0.23 * vault + 0.16 * thump
      neck += 0.25 * vault + 0.41 * thump - 0.24 * rebound
      look.x += 0.49 * vault + 0.22 * thump - 0.19 * rebound
      tuck -= 0.49 * vault + 0.34 * rebound
      wings(Span(0.15, 0.57, 0.72, 0.52), Span(0, 0.18, 0.26, 0.4), -0.2, dip)
      wings(Span(0.13, 0.34, 0.52, 0.88), Span(0.13, 0.14, 0.19, 0.26), -0.28, vault)
      wings(Span(0.22, 0.52, 0.77, 1.03), Span(0, 0.12, 0.16, 0.25), 0.09, drop)
      wings(Span(0.18, 0.07, -0.02, 0.22), Span(0.15, 0.24, 0.49, 0.58), 0.27, thump)
      wings(Span(0, -0.18, -0.31, -0.13), Span(0.1, 0.19, 0.24, 0.36), 0.31, rebound)
      blink += thump
      crest += 0.42 * drop - 0.49 * thump
      flick += 0.37 * drop - 0.25 * rebound
      fan += 0.51 * vault
      land(drop, 0.473 - 0.04 * thump)
    }

    mutating func land(_ amount: Float, _ height: Float) {
      plant = amount
      keel += (V(0, height, 0) - keel) * amount
      body.y *= 1 - amount
      body.z *= 1 - amount
      tuck *= 1 - amount
    }

    // Dragon Dance draws a rising spiral. Spot the turn with the head,
    // sweep one wing aft and let the five tail feathers open on the exit.
    mutating func dance(_ t: Float, _ weight: Float) {
      let bow = pulse(t, 2, 32, 37, 62) * weight
      let reel = pulse(t, 33, 61, 107, 139) * weight
      let spin = 2 * Float.pi * smooth(t, 40, 131)
      let show = pulse(t, 111, 141, 158, 193) * weight
      let arc = sin(spin)
      keel += V(-0.29 * arc, 0.19 - 0.11 * cos(spin), 0.14 * cos(spin)) * reel
      keel.y += 0.13 * show - 0.21 * bow
      body += V(0.31, -0.47, 0.16) * bow + V(-0.09, 0, 0.42) * reel
      body.y += spin
      body += V(-0.16, 0.19, -0.07) * show
      look += V(0.32, -0.27, -0.19) * bow + V(-0.28, 0.43, 0.14) * reel
      look.y += spin
      look += V(-0.54, 0.14, 0.15) * show
      neck -= 0.25 * reel + 0.09 * show
      throat += 0.19 * reel
      wings(Span(0.14, 0.38, 0.55, 0.27), Span(0.24, 0.52, 0.73, 0.96), -0.14, bow)
      wings(Span(0.1, 0.18, 0.05, -0.11), Span(0.12, 0.27, 0.43, 0.66), 0.16, reel)
      wings(Span(0.46, 0.88, 1.07, 0.73), Span(0.1, 0.17, 0.21, 0.32), -0.22, show)
      split += 0.26 * reel
      stagger += 0.49 * reel
      fan += 0.57 * show
      trail -= 0.41 * reel
      crest += 0.23 * reel + 0.38 * show
      rudder -= 0.52 * reel
      gape += 0.82 * show
      blink += bow + show
    }

    // Intake bends the throat into an S before it straightens. Gust's two
    // downbeats coincide with the two sails in MoveGale. Singing carries
    // the beak upward through three differently accented syllables.
    mutating func call(_ b: BattleBeat, _ weight: Float, gust: Bool, song: Bool) {
      let h = b.impact, t = b.age + max(0, h)
      let hold = weight * (1 - smooth(h, 1, 21))
      let draw = pulse(t, 3, 37, 41, 59) * hold
      let voice = pulse(t, 43, 65, 147, 192) * hold
      let note = pulse(t, 48, 65, 69, 83) + 0.64 * pulse(t, 86, 97, 99, 112)
        + 0.87 * pulse(t, 115, 135, 143, 171)
      let push = pulse(h, 0, 5, 7, 18)
      let release = pulse(h, 8, 18, 21, 35)
      let force = min(1, voice + push)
      body.x += -0.18 * draw + 0.17 * push - 0.11 * release
      neck += -0.49 * draw + 0.39 * force - 0.24 * release
      throat += 0.53 * draw - 0.24 * force
      look.x += -0.17 * draw + 0.08 * push
      keel.z += -0.19 * draw + 0.2 * voice - 0.14 * push
      crest += 0.22 * force - 0.15 * release
      flick -= 0.21 * draw + 0.16 * release
      fan += 0.57 * force
      wings(Span(0.24, 0.54, 0.47, 0.17), Span(0.14, 0.43, 0.68, 0.81), -0.22, draw)
      if gust {
        let gather = pulse(t, 19, 43, 45, 59) + 0.68 * pulse(t, 59, 73, 76, 87)
        let beat = pulse(t, 45, 59, 61, 74) + 0.78 * pulse(t, 76, 87, 90, 107)
        wings(Span(0.44, 0.86, 1.1, 0.97), Span(0.1, 0.21, 0.34, 0.47), -0.44, gather * hold)
        wings(Span(-0.08, -0.41, -0.55, -0.2), Span(0, -0.22, -0.45, -0.59), 0.45, beat * hold)
        keel.y += (0.16 * gather + 0.09 * beat) * hold
        body.x += 0.24 * beat * hold
        trail += 0.23 * beat * hold
        gape += 0.38 * beat * hold
      } else if song {
        let trill = voice * note
        neck -= 0.49 * voice
        body.x -= 0.18 * trill
        look += V(-0.74, 0, 0.17) * trill
        look.y += 0.37 * sin((t - 72) * 0.064) * voice
        lean += 0.18 * sin((t - 70) * 0.064) * voice
        gape += 0.18 * voice + 0.86 * trill
        blink += 1.26 * trill
        wings(Span(0.29, 0.63, 0.59, 0.33), Span(0, 0.06, 0.11, 0.22), 0.09, trill)
      } else {
        let breath = (0.76 + 0.24 * note) * voice
        lean += 0.21 * draw - 0.09 * push
        look.y += 0.24 * draw - 0.11 * push
        gape += breath + push
        blink += 0.67 * draw + 0.43 * breath
        body.x += 0.21 * breath
        keel.y += 0.13 * draw - 0.17 * breath
        wings(Span(0.2, 0.44, 0.26, 0.12), Span(0.16, 0.44, 0.71, 0.93), 0.25, min(1, force))
      }
      wings(Span(0.03, -0.14, -0.21, -0.1), Span(0, 0.04, 0.11, 0.21), 0.2, release)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.missed {
        let slip = pulse(b.age, 44, 83, 94, 141)
        body += V(-0.12, 0.38, -0.38) * slip
        look += V(0.14, -0.44, 0.19) * slip
        split += 0.35 * slip
        stagger += 0.38 * slip
        rudder -= 0.44 * slip
        return
      }
      let h = b.impact
      let guardUp = smooth(b.performanceAge, 21, 91) * weight * (1 - smooth(h, 0, 6))
      let pressure = min(1, b.pressure) * weight * (1 - smooth(h, 1, 14))
      let recoil = pulse(h, 0, 4, 5, 16)
      let spill = pulse(h, 3, 10, 11, 21)
      let regain = pulse(h, 11, 21, 22, 33)
      let settle = pulse(h, 21, 29, 30, 37)
      let shock = max(pressure, recoil)
      neck -= 0.26 * guardUp + 0.36 * shock
      throat += 0.36 * guardUp + 0.24 * recoil
      look += V(0.11, 0.24, 0.11) * guardUp + V(-0.41, -0.46, 0.28) * shock
      look += V(0.22, 0.13, -0.16) * regain
      body += V(0.12, -0.21, -0.07) * guardUp + V(-0.32, 0.28, 0.22) * shock
      body += V(0.23, -0.17, -0.14) * regain
      keel.y += 0.07 * shock - 0.09 * regain
      keel.z -= 0.09 * guardUp + 0.11 * recoil
      blink += 0.58 * guardUp + 1.2 * shock
      gape += 0.78 * recoil + 0.36 * spill
      tuck -= 0.61 * spill + 0.17 * regain
      trail -= 0.37 * recoil - 0.39 * spill
      crest += 0.32 * recoil - 0.29 * spill + 0.17 * regain
      fan += 0.47 * shock
      rudder -= 0.27 * spill
      flick += 0.28 * recoil - 0.36 * spill + 0.24 * settle
      wings(Span(0.17, 0.46, 0.64, 0.45), Span(-0.13, -0.38, -0.66, -0.83), 0.25, guardUp)
      wings(Span(0.28, 0.67, 0.74, 0.61), Span(-0.18, -0.36, -0.52, -0.66), -0.25, min(1, shock))
      wings(Span(0, -0.23, -0.35, -0.23), Span(0.08, 0.2, 0.27, 0.38), 0.29, spill)
      split -= 0.21 * spill
      wings(Span(0.16, 0.48, 0.78, 0.59), Span(0.1, 0.22, 0.38, 0.54), -0.18, regain)
      if b.knockout {
        // Air runs out of the wings from root to tip. The neck folds
        // over the ruff a few frames after the feet find the ground.
        let fall = smooth(h, 10, 26)
        let slump = smooth(h, 21, 39)
        let bounce = pulse(h, 23, 27, 28, 34)
        body.x += (0.06 - body.x) * fall
        land(fall, 0.461 - 0.033 * bounce)
        wings(Span(0.18, 0.27, 0.19, 0.04), Span(0, 0.12, 0.24, 0.36), 0.12, fall)
        wings(Span(0.04, -0.04, -0.13, -0.21), Span(0.09, 0.25, 0.49, 0.67), 0.05, slump)
        split *= 1 - fall
        neck += (0.86 + 0.11 * bounce - neck) * slump
        throat += (0.51 - throat) * slump
        lean += (0.25 - lean) * slump
        look += (V(1.21, -0.29, 0.22) - look) * slump
        crest += (-0.52 - crest) * slump
        trail *= 1 - slump
        fan *= 1 - fall
        flick += (-0.16 - flick) * fall
        rudder *= 1 - fall
        blink += smooth(h, 3, 9)
      }
    }

    mutating func salute(_ t: Float, _ weight: Float) {
      let curtsy = pulse(t, 0, 11, 13, 23) * weight
      let bloom = pulse(t, 11, 27, 30, 48) * weight
      let answer = pulse(t, 35, 46, 48, 63) * weight
      let flutter = pulse(t, 47, 56, 57, 66) * weight
      let preen = bloom + 0.65 * flutter
      body += V(0.23, -0.23, 0.16) * curtsy + V(-0.15, 0.32, -0.11) * bloom
      keel.y += 0.11 * bloom - 0.16 * curtsy
      look += V(0.23, -0.37, 0.32) * curtsy + V(-0.69, 0.19, -0.12) * preen
      look += V(0.16, -0.34, 0.33) * answer
      lean -= 0.22 * answer
      neck -= 0.25 * bloom
      throat += 0.14 * answer
      blink += 1.29 * preen
      gape += preen
      trail += 0.21 * answer
      crest += 0.36 * preen
      fan += 0.76 * bloom
      flick += 0.23 * curtsy - 0.21 * answer
      wings(Span(0.18, 0.29, 0.16, -0.06), Span(0.12, 0.44, 0.8, 0.93), 0.16, curtsy)
      wings(Span(0.41, 0.77, 1.08, 1.17), Span(0.12, 0.15, 0.23, 0.29), -0.21, preen)
      wings(Span(0, -0.18, -0.34, -0.18), Span(0.03, -0.21, -0.41, -0.48), 0.24, answer)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 34, joints[0].name == "Keel", joints[5].name == "Lids",
      joints[8].name == "LMantle", joints[21].name == "RMantle", joints[33].name == "ROuter"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let ally = species == event.ally.species
    let actor: Float = ally ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = event.inBattle && ally ? event.finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var busy = pulse(cheer, 0, 7, 56, 72)
    if let b = beat {
      b.apply(&stage, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 41, end - 1)
      if b.side == actor || !b.targetsSelf {
        let endHit: Float = b.knockout ? 89 : 37
        busy = max(busy, max(smooth(b.age, 0, 18) * weight, smooth(b.impact, 0, 4))
          * (1 - smooth(b.impact, endHit - 14, endHit)))
      }
    }
    var p = Flight(Float(event.tick), 1 - busy)
    var replaceTravel: Float = 0
    if let b = beat {
      if b.side == actor {
        replaceTravel = 1
        switch b.move.rawValue {
        case "earthquake": p.quake(b, weight)
        case "dragon dance":
          p.dance(b.age * (215 / b.statusDuration), weight)
        case "sing", "perish song", "growl", "howl", "roar", "screech", "supersonic":
          p.call(b, weight, gust: false, song: true)
        case "dragonbreath", "dragon breath", "dragon rage", "flamethrower", "ice beam":
          p.call(b, weight, gust: false, song: false)
        case "aerial ace", "wing attack", "fly", "steel wing":
          p.dive(b, weight, bill: false)
        default:
          if b.ranged { p.call(b, weight, gust: b.move == .gust, song: b.status) }
          else { p.dive(b, weight, bill: b.move == .peck || b.move == .bite) }
        }
        if b.knockout {
          p.salute(b.impact - 24, 1 - smooth(cheer, 0, 9))
        }
      } else if !b.targetsSelf {
        p.defend(b, weight)
        // Hold the same mark through a faint. Yield to the stage's
        // extraction lift and shrink once the collapse has settled.
        if b.knockout { replaceTravel = smooth(b.impact, 10, 25) * (1 - smooth(b.impact, 34, 46)) }
      }
    } else if event.inBattle {
      let t = ally ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
      if ally ? event.sending : (event.foeThrow ?? 0) >= 32 {
        let folded = 1 - smooth(t, -19, -3)
        let open = pulse(t, -17, -5, -4, 7)
        p.wings(Span(0.15, 0.22, 0.1, -0.16), Span(0.18, 0.56, 0.88, 1.09), 0.15, folded)
        p.wings(Span(0.32, 0.61, 0.72, 0.44), Span(0.01, 0.02, 0.09, 0.22), -0.21, open)
        p.look.x += 0.47 * folded
        p.blink += folded
        p.fan += 0.64 * open
      }
    }
    if cheer > 0 { p.salute(cheer, 1) }
    if !ally && event.inBattle && event.finish?.won == false {
      let proud = beat.map { smooth($0.impact, 68, 88) } ?? 1
      p.look.x -= 0.24 * proud
      p.fan += 0.34 * proud
      p.split += 0.13 * proud
    }

    // Field applies pitch, yaw, lift and translation after skinning. Solve
    // the flight in mark space, then remove only BattleBeat's contribution.
    // MoveFinish's trainer turn, send-out scale and faint stay external.
    let yaw: Float = ally ? 2.215 : -0.927
    let x = dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let z = dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    let unstage = turn(-stage.tilt) * turn(0, -stage.yaw)
    let travel = V(x, stage.lift, z) * replaceTravel
    return solve(joints, p, -actor, unstage, travel)
  }

  private static func solve(_ j: [RescueJoint], _ p: Flight, _ near: Float, _ unstage: Q, _ travel: V)
    -> [M]
  {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(near, 1, 1)
    let body = turn(p.body.x, near * p.body.y, near * p.body.z)
    let head = turn(p.look.x, near * p.look.y, near * p.look.z)
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }
    // Each rotation is an absolute frame. Carry the pivot through its
    // parent exactly once, so flexion never translates a child off a seam.
    func put(_ i: Int, _ q: Q, scale: V = V(repeating: 1)) {
      let pivot = j[i].pivot
      let anchor = i == 0 ? p.keel * mirror : point(j[i].parent, pivot)
      var local = M(q)
      local.columns.0 *= scale.x
      local.columns.1 *= scale.y
      local.columns.2 *= scale.z
      local.columns.3 = SIMD4(anchor - q.act(pivot * scale), 1)
      m[i] = local
    }
    put(0, body)
    let base = body * turn(max(-0.58, min(0.86, p.neck)), 0, -near * p.lean)
    put(1, base)
    put(2, base * turn(p.throat, 0, near * 0.4 * p.lean))
    put(3, head)
    put(4, head * turn(0.38 * min(1, p.gape)))
    put(5, head, scale: V(1, 1 - 0.91 * min(1, p.blink), 1))
    // Keep the shared rump rim clear of the trailing cloud on recoil.
    // Carry the rest of the turn on the separated feather rows.
    let fan = body * turn(0.09 + 0.65 * p.flick, near * 0.68 * p.rudder)
    let steer = near * 0.54 * p.rudder
    put(6, fan)
    put(7, fan * turn(0.11 * p.fan - 0.14 * p.flick, steer))
    for i in [8, 21] {
      let s: Float = i == 8 ? 1 : -1
      let lead = s * near
      for k in 0..<4 {
        let span = Float(k + 1) * 0.25
        let bank = p.elevation[k] + lead * p.split * span
        let sweep = p.sweep[k] + lead * p.stagger * span
        let q = turn(0, s * sweep, s * bank) * turn(p.twist * span)
        put(i + k, body * q)
      }

      // The silk leaves the skull almost vertically. Shed the head turn
      // along its arc, and let the tips follow the wake rather than the bill.
      let silk = p.crest + 0.055 * lead
      let stream = near * p.trail - s * (0.045 + 0.041 * p.fan)
      let wake = turn(0.25 + silk, near * (p.body.y + 0.54 * p.trail))
      put(i + 4, head * turn(0.10 + 0.24 * silk, 0, -s * 0.035))
      put(i + 5, simd_slerp(head, wake, 0.49) * turn(0.13, stream * 0.38))
      put(i + 6, simd_slerp(head, wake, 0.84) * turn(0.11, stream * 0.77))
      put(i + 7, wake * turn(0.17 - 0.65 * p.flick, stream))

      let tuck = min(1, max(0, p.tuck))
      let leg = i + 8
      let shank = body * turn(0.52 * tuck, -s * 0.05 * tuck)
      let heel = body * turn(0.46 * tuck, -s * 0.15 * tuck)
      put(leg, shank)
      put(leg + 1, heel)
      put(leg + 2, heel * turn(1.82 * tuck))
      if p.plant > 0 {
        // All toe pads share y=0. Blend to fixed marks in arena space
        // before un-staging, independently of torso pitch and compression.
        var flat = matrix_identity_float4x4
        // Lower the ankle target with the body on the way down. Blending
        // straight to ground from the apex would stretch the shank.
        let clearance = max(0, p.keel.y - j[0].pivot.y) + 0.12 * (1 - p.plant)
        flat.columns.3 = SIMD4(0, clearance, -j[0].pivot.z, 1)
        for k in (leg + 1)...(leg + 2) { m[k] = m[k] * (1 - p.plant) + flat * p.plant }
      }
      put(i + 11, fan * turn(0.02 - 0.09 * p.flick, steer - s * 0.13 * p.fan))
      put(i + 12, fan * turn(-0.05 + 0.12 * p.flick, steer - s * 0.39 * p.fan))
    }

    // The two marks are 2.60 apart. Lock a real surface point into the
    // strike plane on impact, including when the HP write came very early.
    var delta = -travel
    if p.sight > 0 || p.peck > 0 {
      let tip = point(3, V(0, 881, 656) / 768)
      // While hovering, sit inside MoveGale's golden bill at its authored
      // half-tile socket. Leave the socket for the confirmed hit plane.
      let aim = travel + unstage.inverse.act(V(0, 0.50, 0.46))
      delta += (aim - tip) * p.sight
      delta += (V(0, 0.54, 2.155) - tip) * smooth(p.peck, 0.93, 1)
    }
    if p.slice > 0 {
      let tip = point(near > 0 ? 11 : 24, V(near * 1229, 360, 245) / 768)
      delta += (V(0, 0.62, 2.24) - tip) * smooth(p.slice, 0.93, 1)
    }
    var space = M(unstage)
    space.columns.3 = SIMD4(unstage.act(delta), 1)
    for i in m.indices { m[i] = space * m[i] }
    return m
  }
}
