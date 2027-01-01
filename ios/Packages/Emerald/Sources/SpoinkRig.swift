import simd

// Regular 325, internal 351. +Z points down the lane. Distances in the
// choreography use the same 1/768 tile grid as the hand-bound wire loops.
enum SpoinkRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ bank: Float) -> Q {
    Q(angle: yaw, axis: up) * Q(angle: pitch, axis: right) * Q(angle: bank, axis: front)
  }

  private static func place(_ matrix: M, _ pivot: V, _ target: V) -> M {
    var m = matrix
    m.columns.3 = SIMD4(target, 1) - matrix * SIMD4(pivot, 0)
    return m
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func flight(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    // The toe translates only during flight or stage travel. Bend measures
    // the socket's excursion relative to it. Positive X is the near side.
    var toe = V.zero
    var bend = V.zero
    var lean = V.zero
    var pearl = V.zero
    var squash: Float = 0
    var wind: Float = 0
    var raise: Float = -0.45, spread: Float = 0
    var reach: Float = 0.38, lead: Float = 0, curl: Float = 0
    var flare: Float = 0.08, prick: Float = 0, fold: Float = 0
    var sniff: Float = 0, shut: Float = 0, wink: Float = 0, arch: Float = 0

    init(_ tick: Int, _ weight: Float) {
      // Two searching hops, a little check, then a high one to get a
      // better look. Load the spring in contact. Once clear of the ground
      // the mass follows a parabola and the tapered end curls up under it.
      let t = Float(tick % 164)
      let start: Float = t < 40 ? 0 : t < 82 ? 40 : t < 114 ? 82 : 114
      let end: Float = t < 40 ? 40 : t < 82 ? 82 : t < 114 ? 114 : 164
      let height: Float = t < 40 ? 68 : t < 82 ? 76 : t < 114 ? 33 : 122
      let depth: Float = t < 40 ? 60 : t < 82 ? 51 : t < 114 ? 38 : 76
      let u = t - start
      let plant = sin(.pi * min(1, u / 16)) * weight
      let arc = flight(t, start + 16, end) * weight
      let tuck = pulse(t, start + 16, start + 23, end - 7, end) * weight
      let leave = pulse(u, 8, 16, 17, 25) * weight
      let catchUp = pulse(u, 3, 11, 12, 19) * weight
      let tall = pulse(t, 104, 122, 147, 162) * weight
      let look = pulse(t, 4, 22, 44, 70) * weight - 0.8 * tall
      let nose = (pulse(t, 52, 57, 58, 64) + 0.72 * pulse(t, 65, 69, 70, 77)) * weight
      let swivel = (pulse(t, 28, 32, 33, 39) - pulse(t, 34, 40, 42, 51)) * weight
      let blink = Float(tick % 313)
      shut = (pulse(blink, 86, 89, 91, 96) + pulse(blink, 254, 257, 259, 264)
        + 0.74 * pulse(blink, 266, 269, 270, 275)) * weight
      toe.y = height * arc + 32 * tuck
      toe.z = -18 * tuck
      bend = V(23 * look, -depth * plant - 32 * tuck, 18 * tuck + 21 * nose - 9 * plant)
      lean = V(0.12 * catchUp - 0.09 * leave - 0.1 * nose - 0.085 * tall,
               0.24 * look, -0.14 * look + 0.08 * swivel)
      squash = 0.045 * plant - 0.021 * leave
      wind = 0.12 * leave - 0.08 * catchUp
      // Pearl leaves its seat a beat after the ears go light.
      pearl = V(-10 * swivel, 16 * tuck + 22 * tall * tuck - 6 * catchUp, 14 * catchUp - 13 * leave)
      raise += 0.5 * catchUp - 0.36 * leave + 0.31 * tuck + 0.33 * tall
      spread = 0.24 * look - 0.17 * swivel
      reach += 0.31 * plant - 0.21 * tuck
      curl = 0.25 * plant - 0.23 * catchUp
      flare += 0.24 * catchUp + 0.15 * tall
      prick = 0.27 * swivel + 0.1 * look
      fold = 0.23 * leave - 0.22 * catchUp
      sniff = nose
    }

    mutating func appear(_ t: Float, _ land: Float) {
      // The ally's release clock stops seven ticks after touchdown.
      let fall = 1 - smooth(t, land - 7, land + 2)
      let thump = pulse(t, land - 4, land + 1, land + 2, land + 7)
      let open = pulse(t, 1, land - 6, land - 4, land + 3)
      bend.y += 28 * fall - 83 * thump
      lean += V(-0.2 * fall + 0.23 * thump, -0.48 * fall, 0.21 * open)
      squash += 0.081 * thump
      raise += 1.32 * open - 0.42 * thump
      fold += 0.41 * fall
      flare += 0.49 * thump
      pearl.y += 39 * fall - 9 * thump
      shut = max(shut, thump)
    }

    // Gather under the pearl, fan both hooves and present the bead down
    // the lane at the first light. A late HP write sustains the suspended
    // pearl. Only the hit clock can knock it back between the ears.
    mutating func cast(_ b: BattleBeat, _ name: String, _ w: Float, _ time: Float) {
      let t = b.age, h = b.impact
      let draw = pulse(t, 6, 36, 42, 60) * w * (1 - smooth(h, 0, 8))
      let throwOut = pulse(t, 41, 61, 66, 100) * w * (1 - smooth(h, 0, 9))
      let hold = smooth(t, 70, 101) * w * (1 - smooth(h, 1, 10))
      let kick = pulse(h, 0, 5, 6, 13)
      let catchUp = pulse(h, 9, 16, 17, 25)
      let ring = pulse(h, 17, 23, 24, 33)
      let phase = time * 0.115
      let wave = name == "psywave" || name == "confuse ray"
      let sweep = hold * sin(phase)
      let release = 0.5 * (1 + cos(phase * 1.5)) * hold
      // Follow the forward step in posePsyche. Clear the ground on
      // both the cast and the return, even on an unanswered cast.
      let advance = smooth(t, 44, 76)
      let stay = w * (1 - smooth(h, 5, 16))
      toe.z += 308 * advance * stay
      toe.y += 105 * flight(t, 44, 76) * stay + 310 * advance * stay * (1 - stay)
      bend.y += -79 * draw + 41 * throwOut - 28 * hold + 16 * release
      bend.y += 31 * kick - 77 * catchUp + 18 * ring
      bend.z += -49 * draw + 65 * throwOut + 24 * hold - 49 * kick + 32 * catchUp
      bend.x += 25 * sweep
      lean.x += -0.24 * draw + 0.56 * throwOut + 0.19 * hold - 0.35 * kick
      lean.x += 0.24 * catchUp - 0.09 * ring
      lean.y += 0.38 * draw - 0.08 * throwOut + (wave ? 0.32 : 0.09) * sweep
      lean.z += -0.21 * draw + 0.13 * throwOut + 0.15 * sweep + 0.19 * kick
      wind += 0.23 * draw - 0.22 * throwOut
      squash += 0.064 * draw - 0.038 * throwOut + 0.07 * catchUp
      pearl.y += 64 * draw + 81 * throwOut + 49 * hold + 20 * release
      pearl.y += 81 * kick - 9 * catchUp + 23 * ring
      pearl.z += -24 * draw + 58 * throwOut + 27 * hold + 63 * kick - 26 * catchUp
      pearl.x += (wave ? 48 : 18) * sweep
      raise += 0.31 * draw + 1.45 * throwOut + 1.05 * hold + 0.64 * kick - 0.41 * catchUp
      spread += -0.34 * draw + 0.43 * sweep - 0.33 * kick
      reach += 0.65 * draw - 0.89 * throwOut + 0.42 * hold - 0.78 * kick
      lead += 0.26 * sweep
      curl += 0.33 * draw - 0.31 * throwOut + 0.17 * release
      fold += -0.35 * throwOut + 0.19 * hold + 0.46 * kick - 0.19 * catchUp
      flare += 0.37 * throwOut + 0.24 * release + 0.51 * catchUp
      sniff += 0.68 * draw - 0.8 * throwOut
      shut = max(shut, draw, 0.38 * throwOut, 0.28 * hold, 0.76 * catchUp)
      wink += 0.12 * hold
      arch -= 0.52 * draw
      if name == "psychic" {
        // Lift the victim with a rising, twisting gesture. The spring
        // straightens as both hands come up under the suspended weight.
        let lift = smooth(t, 86, 137) * hold
        bend.y += 52 * lift
        lean.x -= 0.37 * lift
        lean.y += 0.31 * lift
        raise += 0.52 * lift
        reach -= 0.29 * lift
        pearl.y += 54 * lift
        pearl.z += 51 * lift
      } else if name == "psybeam" {
        // Sight along the near hoof. Keep the far one out for balance.
        let sight = max(throwOut, hold)
        lean.z -= 0.25 * sight
        wink += 0.63 * sight
        spread -= 0.46 * sight
        lead += 0.91 * sight
        pearl.z += 46 * sight
      }
    }

    // Sniff twice, then follow the trail. Amnesia loses it in three
    // progressively smaller double takes before the two upward pops.
    mutating func search(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let lost = b.move.rawValue == "amnesia"
      let listen = pulse(t, 3, 30, 34, 54) * w
      let first = pulse(t, 32, 47, 50, 61) * w
      let second = pulse(t, 53, 61, 64, 72) * w
      let tap = first + second
      let sweep = pulse(t, 67, 78, 80, 94) - 0.92 * pulse(t, 80, 94, 96, 110)
      let cock = (sweep + 0.65 * pulse(t, 96, 110, 113, 125)) * w
      let dip = (pulse(t, 112, 125, 127, 134) + 0.65 * pulse(t, 143, 148, 150, 155)) * w
      let rise = (0.68 * flight(t, 131, 147) + flight(t, 152, 175)) * w
      let found = pulse(t, 116, 138, 155, 198) * w
      bend.y += -56 * listen + 32 * tap - 78 * dip - 23 * rise
      bend.x += 41 * cock
      bend.z += 48 * tap + (lost ? -41 : 34) * found
      toe.y += 127 * rise
      lean += V(0.25 * listen - 0.27 * tap + (lost ? -0.31 : 0.13) * found,
                0.44 * cock - 0.29 * first, 0.34 * cock + 0.2 * listen)
      sniff += 1.24 * tap + abs(cock)
      pearl += V(19 * cock, 43 * rise + 15 * tap, 27 * tap)
      raise += 0.8 * listen + 1.3 * found - 0.6 * dip
      spread += 0.64 * cock - 0.77 * listen + 0.26 * found
      reach += 0.57 * listen - 0.73 * found
      prick += -0.28 * cock
      flare += 0.21 * tap + 0.31 * dip
      shut = max(shut, listen, 0.52 * tap, lost ? rise : 0)
      arch += 0.9 * rise
    }

    // Three separate pumps for Focus Energy. Splash wastes the stored
    // energy on a lopsided leap. Rest and Snore keep a tiny spring beat.
    mutating func gather(_ b: BattleBeat, _ name: String, _ w: Float, _ time: Float) {
      let t = b.age
      let sleep = name == "rest" || name == "snore"
      let splash = name == "splash"
      let lock = pulse(t, 97, 126, 156, 202) * w
      var down: Float = 0, up: Float = 0
      for i in 0..<3 {
        let beat = 46 + 24 * Float(i)
        let size = (0.52 + 0.24 * Float(i)) * w
        down += size * pulse(t, i == 0 ? 7 : beat - 20, beat - 6, beat - 2, beat + 5)
        up += size * pulse(t, beat - 2, beat + 5, beat + 7, beat + 16)
      }
      let breath = pulse(t, 1, 28, 148, 194) * w
      if sleep {
        let snore = name == "snore" ? pulse(b.impact, 0, 4, 5, 13) : 0
        shut = max(shut, breath, snore)
        down = (0.75 + 0.2 * sin(time * 0.13)) * breath * (1 - snore)
        up = 0.25 * breath + 0.85 * snore
        sniff += 1.4 * snore
        pearl.y += 37 * snore
      }
      let fly = splash ? flight(t, 112, 151) * w : 0
      let stop = splash ? pulse(t, 150, 156, 158, 167) * w : 0
      toe.y += 285 * fly
      bend.y += -79 * down + 34 * up - 57 * fly - 79 * stop
      bend.x += 46 * fly - 29 * down
      lean.x += 0.24 * down - 0.26 * up - 0.16 * lock
      lean.z += 0.46 * fly - 0.27 * stop - 0.18 * down
      lean.y += 0.19 * down - 0.12 * up
      squash += 0.055 * down - 0.027 * up + 0.076 * stop
      raise += 1.32 * up - 0.45 * down + (sleep ? -0.36 : 0.88) * lock
      spread += 0.76 * fly - 0.31 * down
      reach += 0.63 * down - 0.74 * up
      pearl.y += 44 * up + (sleep ? 0 : 47) * lock + 63 * fly - 8 * stop
      fold += -0.27 * down + 0.38 * up
      flare += 0.31 * down + 0.39 * stop
      sniff += 0.9 * down - 0.75 * up
      shut = max(shut, 0.86 * down, fly, stop, 0.38 * lock)
      arch += fly - 0.6 * down
    }

    // One short skip onto the mark, then the spring launches the whole
    // egg snout first. The near hoof checks the spin on a shoulder blow.
    mutating func strike(_ b: BattleBeat, _ name: String, _ w: Float, _ time: Float) {
      let t = b.performanceAge, h = b.impact
      let high = name == "bounce" || b.move == .fly
      let shoulder = b.move == .facade
      let fast = b.move == .quickAttack
      let short = shoulder || b.move == .headbutt
      let leave: Float = short ? 37 : fast ? 62 : 93
      let end: Float = short ? 57 : fast ? 105 : 153
      let snap: Float = shoulder ? 7 : short ? 6 : 5
      let clock = short ? h : b.contact ?? -1
      let close = smooth(clock, 0, snap)
      let ready = w * (1 - close)
      let shift = smooth(t, leave, end)
      let bound = flight(t, leave, end) * ready
      let rock = pulse(t, 2, 20, 24, leave) * ready
      let load = pulse(t, leave * 0.53, leave - 11, leave - 8, leave + 2) * ready
      let plant = pulse(t, end - 3, end + 5, end + 8, end + 24) * ready
      let set = shift * ready
      let spring = flight(clock, 0, snap)
      let jam = pulse(clock, snap - 2, snap + 1, snap + 2, snap + 7)
      let push = close * (1 - smooth(h, 9, 27))
      let back = flight(h, 9, 27)
      let land = pulse(h, 25, 30, 31, 37)
      let wait = set * (0.5 + 0.5 * cos(time * 0.24))
      let sweep = ready * (high ? smooth(t, leave, end) : 0)
      let range: Float = high ? 533 : short ? 253 : 1030
      let dive: Float = high ? 432 : 0
      toe.z += range * set + (shoulder ? 1432 : 1458) * push
      toe.y += (high ? 171 : short ? 78 : 212) * bound + dive * sweep
      toe.y += 83 * spring + 191 * back
      if !b.missed { toe.y += 462 * set * (1 - w) }
      toe.x += 97 * bound - 114 * back
      bend.y += -81 * load - 34 * bound - 47 * set - 27 * wait - 32 * plant
      bend.y += 39 * push - 62 * jam - 48 * back - 83 * land
      // After touchdown the extra travel belongs to the spring. Keep
      // the contact crescent still until the return jump actually begins.
      bend.z += -63 * load + 45 * bound - 38 * set + 62 * push + 46 * jam - 53 * back
      bend.x += 31 * rock - 34 * bound + 24 * jam
      lean.x += 0.24 * rock - 0.31 * load + 0.15 * bound + 0.25 * set
      lean.x += (high ? 0.62 : 0.32) * push - 0.18 * jam - 0.36 * back + 0.24 * land
      lean.y += 0.34 * rock - 0.43 * load + 0.22 * bound + 0.21 * set
      lean.y -= (shoulder ? 0.95 : 0.09) * push - 0.39 * back
      lean.z += -0.21 * load + 0.19 * bound - 0.23 * push + 0.32 * back
      wind += 0.18 * load - 0.17 * push + 0.11 * land
      squash += 0.062 * load + 0.084 * jam - 0.039 * push + 0.074 * land
      raise += 0.71 * rock - 0.4 * load + 0.95 * bound + 0.32 * set + 1.27 * back
      raise += (shoulder ? 0.56 : 0.19) * push - 0.41 * land
      spread += 0.33 * set - 0.38 * push + 0.49 * back
      reach += 0.67 * load - 0.84 * bound + 0.23 * set - 1.21 * push + 0.61 * back
      lead += shoulder ? 0.68 * push : 0.22 * rock
      curl += -0.37 * push + 0.26 * jam + 0.29 * back
      fold += 0.32 * load - 0.34 * bound - 0.55 * push + 0.4 * back
      flare += 0.38 * jam + 0.28 * plant + 0.34 * land
      pearl += V(18 * back, 27 * bound + 23 * back - 8 * jam, -34 * push + 54 * jam + 31 * back)
      sniff += 0.79 * load - 0.93 * jam
      shut = max(shut, 0.55 * load, 0.41 * set, jam, 0.64 * land)
      arch -= jam
    }

    mutating func evade(_ b: BattleBeat, _ attacking: Bool) {
      // The scene steps sideways on a miss. Leave on that same frame,
      // look back over the high shoulder, and hop back onto the mark.
      let t = b.age
      let first = flight(t, 49, 85)
      let second = flight(t, 96, 138)
      let dip = pulse(t, 32, 45, 46, 53) + pulse(t, 81, 89, 92, 102)
      let look = pulse(t, 54, 84, 99, 136)
      if attacking {
        let check = flight(t, 97, 144)
        toe.y += 142 * check
        lean += V(0.19 * check, 0.34 * check, -0.17 * check)
        raise += 1.13 * check
        wink += 0.86 * check
        pearl.z += 29 * check
      } else {
        toe.y += 149 * first + 103 * second
        bend.y -= 67 * dip + 38 * first
        bend.x += 46 * look
        lean += V(-0.26 * first + 0.28 * second, 0.64 * look, -0.37 * first + 0.24 * second)
        spread += 0.91 * look
        raise += 0.58 * first + 0.95 * second
        flare += 0.4 * dip
        pearl.y += 46 * first + 21 * second
        shut = max(shut, 0.8 * dip)
      }
    }

    mutating func react(_ b: BattleBeat, _ w: Float, _ time: Float) {
      // Some shots spend the first few display ticks reaching the victim.
      // Fold around the low blows before the final one lifts the whole coil.
      let delay: Float
      var jab: Float = 0
      switch b.move {
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { jab = pulse(b.impact, 7, 10, 12, 19) }
      case .armThrust:
        delay = b.knockout ? 6 : 20
        if !b.knockout { jab = pulse(b.impact, 6, 8, 8, 12) - pulse(b.impact, 12, 14, 15, 20) }
      case .ember:
        delay = 10
        jab = pulse(b.impact, 2, 4, 4, 9) - pulse(b.impact, 6, 8, 8, 13)
      case .bide, .rockSmash: delay = 8
      case .facade, .rollout, .poisonSting, .lowKick, .dig: delay = 7
      case .spark, .headbutt, .rockSlide, .flameWheel: delay = 6
      case .fireBlast: delay = 5
      case .thunderShock, .bite: delay = 4
      case .mudSlap: delay = 3
      case .waterGun: delay = 2
      default: delay = 0
      }
      let h = (b.impact - delay) * (37 / (37 - delay))
      bend.y -= 63 * abs(jab)
      lean += V(0.23 * abs(jab), 0.26 * jab, -0.21 * jab)
      spread += 0.61 * jab
      pearl.x -= 32 * jab
      shut = max(shut, abs(jab))
      let brace = smooth(b.performanceAge, 44, b.ranged ? 92 : 142) * w * (1 - smooth(h, 0, 6))
      let strain = min(1, b.pressure) * w * (1 - smooth(h, 0, 12))
      let caught = b.move == .confusion ? pulse(b.age, 76, 119, 220, 260) * w * (1 - smooth(h, 1, 11)) : 0
      let shock = b.move == .thunderShock || b.move == .thunderbolt || b.move == .spark
      let twitch = sin(time * (shock ? 1.83 : 0.58))
      let sting = pulse(h, 0, 3, 4, 11)
      let toss = pulse(h, 1, 7, 8, 17)
      let catchUp = pulse(h, 10, 16, 17, 23)
      let recover = pulse(h, 17, 22, 23, 31)
      let settle = pulse(h, 27, 31, 32, 37)
      let shiver = twitch * (0.63 * strain + (shock ? toss + catchUp : 0.21 * recover))
      let slump = b.knockout ? smooth(h, 10, 31) : 0
      let kick = toss * (1 - slump)
      let spring = recover * (1 - slump)
      let plant = (catchUp + 0.65 * settle) * (1 - slump)
      // A long wait for damage turns the big hops into weight shifts.
      // Load the bottom turn twice, ears following the expected blow.
      let beat = time.truncatingRemainder(dividingBy: 60)
      let test = pulse(beat, 0, 10, 11, 20)
      let check = pulse(beat, 24, 31, 32, 41)
      let tense = brace * (1 - smooth(h, 0, 3))
      let press = (test + 0.62 * check) * tense
      let watch = (test - check) * tense
      bend.y -= 18 * press
      lean.z += 0.045 * watch
      spread += 0.14 * watch
      prick -= 0.17 * watch
      sniff += 0.36 * press
      bend.y -= 46 * brace + 33 * strain + 39 * sting + 79 * plant + 87 * slump
      bend.y += 36 * kick + 19 * spring - 32 * caught
      bend.z += -27 * brace - 71 * sting + 39 * plant + 57 * caught + 31 * slump
      bend.x += 21 * brace + 45 * kick - 32 * plant + 51 * slump
      lean.x += 0.15 * brace - 0.21 * strain - 0.42 * sting - 0.13 * kick
      lean.x += 0.28 * plant - 0.16 * spring + 0.49 * slump
      lean.y += 0.17 * brace + 0.29 * sting - 0.26 * kick + 0.16 * shiver
      lean.z += -0.13 * brace + 0.38 * kick - 0.21 * plant + 0.09 * shiver - 0.37 * slump
      lean.z += 0.28 * caught * sin((time - 86) * 0.115)
      squash += 0.072 * sting - 0.032 * kick + 0.081 * plant + 0.095 * slump
      wind += -0.19 * kick + 0.21 * plant
      // Hooves and bead carry on towards the blow for the first three
      // frames, then the bead hangs above the ear tips as the body drops.
      raise += 0.58 * brace + 0.34 * strain - 0.44 * sting + 1.49 * kick
      raise += -0.51 * plant + 0.71 * spring + 0.18 * shiver - 0.62 * slump
      spread += 0.24 * brace - 0.42 * kick + 0.29 * spring + 0.71 * caught
      reach += 0.56 * brace + 0.52 * sting - 1.14 * kick - 0.28 * slump
      curl += -0.31 * sting + 0.39 * kick - 0.28 * plant
      fold += 0.45 * sting - 0.42 * kick + 0.29 * plant + 0.51 * slump
      flare += 0.43 * sting + 0.37 * plant + 0.56 * slump
      prick += 0.21 * shiver
      let loose = pulse(h, 3, 10, 12, 18)
      pearl += V(-39 * loose + 18 * plant + 27 * slump, 99 * loose - 9 * plant + 26 * spring,
                 45 * sting - 36 * kick + 26 * plant + 51 * slump)
      sniff -= 0.97 * sting + 0.77 * slump
      let blink = smooth(h, 0, 2) * (b.knockout ? 1 : 1 - smooth(h, 10, 21))
      shut = max(shut, blink, 0.54 * strain, 0.21 * brace)
      wink += 0.34 * plant
      arch -= sting + 0.69 * kick
    }

    // Pop the bead off its seat, catch it, then salute with the near hoof.
    // MoveFinish supplies the trainer's jump and turn on the ally side.
    mutating func celebrate(_ t: Float, staged: Bool, held: Bool) {
      let crouch = pulse(t, 0, 9, 10, 16)
      let leap = flight(t, 13, 39)
      let toss = flight(t, 17, 44)
      let land = pulse(t, 36, 43, 44, 52)
      let wave = pulse(t, 43, 54, 64, 79)
      let salute = held ? smooth(t, 43, 55) : wave
      let flick = pulse(t, 50, 54, 56, 59) + pulse(t, 59, 63, 64, 68)
      if !staged { toe.y += 193 * leap }
      bend.y += -82 * crouch - 38 * leap - 84 * land + 18 * wave
      bend.x += 39 * leap - 41 * salute
      lean += V(0.2 * crouch - 0.31 * leap + 0.21 * land - 0.17 * salute,
                -0.27 * crouch + 0.51 * leap + 0.35 * salute, -0.23 * leap + 0.22 * salute)
      squash += 0.067 * crouch + 0.081 * land
      pearl += V(-23 * toss, 129 * toss - 9 * land + 24 * wave, 47 * toss)
      raise += 1.57 * leap - 0.49 * land + 0.68 * salute
      spread += 0.18 * leap + 0.81 * salute - 0.39 * flick
      reach += -0.62 * leap + 0.43 * land
      lead += 0.26 * flick
      flare += 0.52 * land + 0.23 * leap
      fold += -0.35 * leap + 0.26 * land
      sniff += 0.84 * salute
      shut = max(shut, leap, land)
      wink += 0.98 * wave
      arch += leap + wave
    }
  }

  // Keep the wire gauge even through the deepest catch. Each loop slides
  // along the spring axis, twists and bends about that axis as a unit.
  // The last hook travels with the socket. The first frame never twists
  // while the two bottom points are bearing weight.
  private static func spring(
    _ joints: [RescueJoint], _ out: inout [M], _ m: Motion, _ near: Float, _ toe: V, _ bend: V
  ) {
    let twist = near * (0.32 * m.lean.y + 0.42 * m.wind)
    let socket = joints[1].pivot
    out[1] = place(M(turn(0, twist, 0)), socket, socket + toe + bend)
    for i in 19..<joints.count {
      let center = joints[i].pivot
      let u = min(1, max(0, (center.y * 768 - 15) / 251))
      let flex = u * u * (3 - 2 * u)
      let bow = 4 * u * (1 - u)
      let yaw = twist * flex + near * m.wind * bow
      let offset = V(bend.x * flex, bend.y * u, bend.z * flex)
      out[i] = place(M(turn(0, yaw, 0)), center, center + toe + offset)
    }
  }

  private static func pose(_ joints: [RescueJoint], _ m: Motion, _ near: Float, _ undo: Q) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let toe = V(near * m.toe.x, m.toe.y, m.toe.z) / 768
    let bend = V(near * m.bend.x, min(51, max(-86, m.bend.y)), m.bend.z) / 768
    spring(joints, &out, m, near, toe, bend)
    let pivot = joints[0].pivot
    let sy = 1 - m.squash
    let sx = 1 / sqrt(sy)
    let roll = turn(m.lean.x, near * m.lean.y, near * m.lean.z)
    let scale = M(diagonal: SIMD4(sx, sy, sx, 1))
    let middle = pivot + toe + bend - up * (0.29 * m.squash)
    let body = place(M(roll) * scale, pivot, middle)
    out[0] = body

    // Only the crown beneath the pearl squashes. The pearl always remains
    // round, including the few frames of free flight above its cradle.
    let orb = joints[2].pivot
    let seat = (orb - pivot) - up * (0.35 * m.squash)
    let shift = V(near * m.pearl.x, m.pearl.y, m.pearl.z) / 768
    // The bead rolls in its cradle. Keep the baked contact shadow low
    // while it floats free, even when the ears tip through a deep bow.
    let spin = turn(0.22 * m.lean.x + shift.z, near * m.wind, 0.22 * near * m.lean.z - shift.x)
    out[2] = place(M(spin), orb, middle + roll.act(seat + shift))
    let muzzle = joints[3].pivot
    let nose = joints[4].pivot
    let sniff = m.sniff
    let push = V(0, 0.005, 0.011) * sniff
    out[3] = body * place(M(turn(-0.13 * sniff, 0, 0)), muzzle, muzzle + push)
    let flare = M(diagonal: SIMD4(1 + 0.083 * sniff, 1 - 0.067 * sniff, 1, 1))
    out[4] = out[3] * place(flare, nose, nose)

    for i in [5, 12] {
      let s: Float = i == 5 ? 1 : -1
      let side = s * near
      let lift = min(1.16, max(-1.04, m.raise + side * m.spread))
      let forward = min(1.08, max(-1, m.reach + side * m.lead)) * cos(0.71 * lift)
      let arm = joints[i].pivot
      let tip = joints[i + 2].pivot
      let swing = turn(0, -s * forward, s * lift)
      let half = turn(0, -s * forward * 0.51, s * lift * 0.51)
      out[i] = body * place(M(half), arm, arm)
      out[i + 1] = body * place(M(swing), arm, arm)
      out[i + 2] = out[i + 1] * place(M(turn(0, -s * m.curl, s * m.curl * 0.6)), tip, tip)
      let ear = joints[i + 3].pivot
      let fold = turn(m.fold + side * m.prick, 0, -s * (m.flare + side * m.prick))
      out[i + 3] = body * place(M(fold), ear, ear)

      // The same displacement bytes drive the eye patch and its cheek
      // boundary. Move along the facial tangent to keep the lids flush.
      let shut = min(1, max(0, m.shut + (side > 0 ? m.wink : 0)))
      let tangent = body * SIMD4<Float>(0, 1, -0.6, 0) / 768
      out[i + 4] = body
      out[i + 5] = body
      out[i + 6] = body
      out[i + 4].columns.3 -= tangent * (53 * shut)
      out[i + 5].columns.3 += tangent * (47 * shut)
      out[i + 6].columns.3 += tangent * (38 * m.arch * shut)
    }
    let unstage = M(undo)
    for i in out.indices { out[i] = unstage * out[i] }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 351, joints.count == 49, joints[1].name == "TailSocket",
      joints[2].name == "Pearl", joints[18].name == "RCrease",
      joints[19].name == "TailPad", joints[48].name == "Stem"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let finish = event.inBattle ? event.finish : nil
    let cheer = hero ? finish?.cheer ?? 0 : 0
    let held = !hero && finish?.won == false
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let land: Float = hero ? 27 : 25
    var beat = event.inBattle ? event.shot : nil
    if let b = beat, b.side == near && b.targetsSelf && !b.missed { beat = nil }
    var busy = pulse(cheer, 0, 9, 56, 80)
    var weight: Float = 0
    if let b = beat {
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 48, end - 1)
      let active = max(smooth(b.age, 0, 21) * weight, smooth(b.impact, 0, 6))
      let relax = b.knockout ? (b.side == near || held ? 0 : smooth(b.impact, 73, 89))
        : smooth(b.impact, 24, 37)
      busy = max(busy, active * (1 - relax))
    } else if held {
      busy = 1
    } else if event.inBattle && entry >= 0 {
      busy = max(busy, 1 - smooth(entry, land + 1, land + 7))
    }

    let tick = event.tick + (hero ? 0 : 67)
    // Even a victorious opponent has to keep bouncing while the trainer
    // text waits for input. Return to small hops under the held salute.
    if held { busy *= 1 - 0.45 * smooth(beat?.impact ?? 90, 72, 89) }
    var m = Motion(tick, 1 - busy)
    var yaw: Float = 0, tilt: Float = 0
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: -near)
      yaw = stage.yaw
      tilt = stage.tilt
      // The cartridge can nearly stop announcement time. The pearl's
      // precession and the tension in the loaded tail remain alive.
      let time = Float(tick)
      let attacking = b.side == -near
      if attacking {
        // BattleBeat moves a generic actor about its soles. Rebase those
        // offsets on the actual takeoffs and landings of this spring.
        let axis = SIMD2<Float>(0.8, -0.6) * b.side
        let travel = V(near * dot(stage.position, SIMD2(axis.y, -axis.x)), stage.lift,
                       dot(stage.position, axis))
        let start = m.toe
        // An adapter can supply the BPEE id with a related stage move.
        // Prefer that identity when it is available, then the printed name.
        let name: String
        switch b.scriptMove {
        case 60: name = "psybeam"
        case 94: name = "psychic"
        case 109: name = "confuse ray"
        case 149: name = "psywave"
        case 150: name = "splash"
        case 156: name = "rest"
        case 173: name = "snore"
        case 244: name = "psych up"
        case 277: name = "magic coat"
        case 316: name = "odor sleuth"
        case 340: name = "bounce"
        default: name = b.move.rawValue
        }
        let w = weight * (1 - smooth(b.impact, 3, 21))
        switch name {
        case "amnesia", "odor sleuth", "psych up":
          m.search(b, w)
        case "splash", "focus energy", "magic coat", "rest", "snore", "defense curl":
          m.gather(b, name, w, time)
        case "bounce", "fly":
          m.strike(b, name, weight, time)
        case "psychic", "psywave", "psybeam", "confuse ray", "confusion":
          m.cast(b, name, weight, time)
        default:
          if b.targetsSelf {
            m.gather(b, name, w, time)
          } else if b.ranged {
            m.cast(b, name, weight, time)
          } else {
            m.strike(b, name, weight, time)
          }
        }
        // Dig owns the entire trip below ground, including zero scale.
        if b.move == .dig {
          m.toe = start
        } else if stage.scale > 0 {
          m.toe -= travel * (768 / stage.scale)
        }
        if b.missed { m.evade(b, true) }
        if b.knockout && (!hero || finish == nil) {
          m.celebrate((b.impact - 35) * 1.5, staged: false, held: held)
        }
      } else if b.missed {
        m.toe.y -= 768 * stage.lift
        m.evade(b, false)
      } else {
        m.react(b, weight, time)
      }
    } else if held {
      m.celebrate(81, staged: false, held: true)
    } else if event.inBattle && entry >= 0 {
      m.appear(entry, land)
    }
    if cheer > 0 {
      let leap = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      tilt += 0.12 * (dip - leap)
      // Spend the trainer turn in the air so neither end of the planted
      // crescent traces an arc across the ground during the two dips.
      yaw += 1.38 * (smooth(cheer, 13, 39) - smooth(cheer, 4, 45))
      m.celebrate(cheer, staged: true, held: false)
    }
    return pose(joints, m, near, turn(tilt, yaw, 0).inverse)
  }
}
