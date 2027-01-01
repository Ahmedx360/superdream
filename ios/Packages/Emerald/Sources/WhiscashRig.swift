import simd

// Regular 340 is Emerald 324. A heavy bottom dweller: it rests on the keel
// and two chin pads, steers with its tail and thinks with its barbels. The
// installed skin is authored in skin340.mjs. Every pose is dropped onto the
// real skinned underside, so whatever is lowest carries the weight.
enum WhiscashRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private enum J {
    static let head = 1, jaw = 2, upper = 3, pouch = 4, spine = 5, loin = 6
    static let stem = 7, tail = 8, sail = 9, crest = 10
    // Offsets within a side: 11... on its left, 25... on its right.
    static let gill = 0, arm = 1, palm = 2, hind = 3, pad = 4, toe = 5, fluke = 6, barb = 7
    static func side(_ s: Float) -> Int { s > 0 ? 11 : 25 }
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    let near: Float
    // World offsets are along the actor's own facing. Positive pitch is
    // nose down, positive arch lifts the tail, positive split favors the
    // limb nearer the camera.
    var shift = V.zero
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0
    var squash: Float = 0, swell: Float = 0, flare: Float = 0
    var arch: Float = 0, bend: Float = 0, fan: Float = 0, flick: Float = 0
    var nod: Float = 0, turn: Float = 0, cock: Float = 0
    var gape: Float = 0.05, pout: Float = 0
    var sail: Float = -0.08, stiff: Float = 0
    var row: Float = 0, flap: Float = 0, twist: Float = 0, limb: Float = 0
    var paddle: Float = 0, step: Float = 0, reach: Float = 0
    // Barbels: height, reach toward the opponent, coil, and the same
    // again as a difference between the two.
    var lift: Float = 0, feel: Float = 0, coil: Float = 0
    var liftSplit: Float = 0, feelSplit: Float = 0, coilSplit: Float = 0
    var quiver: Float = 0, limp: Float = 0

    // Gulp, feel along the ground with one barbel, shuffle the pads and
    // settle, then freeze because something moved far underground.
    mutating func idle(_ tick: Float, _ w: Float) {
      let whole = tick + (near < 0 ? 0 : 211)
      let t = whole - 463 * (whole / 463).rounded(.down)
      let gulp = pulse(t, 31, 43, 47, 58) + 0.72 * pulse(t, 57, 66, 69, 82)
        + 0.85 * pulse(t, 231, 243, 247, 259) + 0.8 * pulse(t, 405, 418, 423, 437)
      let vent = pulse(t, 44, 53, 58, 77) + 0.74 * pulse(t, 68, 77, 81, 99)
        + 0.85 * pulse(t, 244, 253, 258, 277) + 0.8 * pulse(t, 419, 429, 434, 455)
      let probe = pulse(t, 91, 124, 171, 199)
      let tapA = pulse(t, 128, 136, 137, 146), tapB = pulse(t, 149, 156, 157, 168)
      let left = pulse(t, 198, 207, 209, 219), other = pulse(t, 213, 222, 224, 235)
      let seat = pulse(t, 221, 230, 232, 246)
      let hear = pulse(t, 274, 285, 338, 353)
      let cock = pulse(t, 292, 304, 312, 322) - pulse(t, 316, 329, 336, 349)
      let sigh = pulse(t, 344, 359, 363, 392)
      let cockTail = pulse(t, 355, 371, 372, 378)
      let slap = pulse(t, 373, 378, 379, 390) + 0.46 * pulse(t, 387, 393, 394, 403)
      let swish = pulse(t, 5, 24, 28, 49) - pulse(t, 30, 55, 61, 88) + 0.55 * pulse(t, 66, 86, 90, 113)
        + 0.7 * pulse(t, 409, 427, 431, 449) - 0.5 * pulse(t, 433, 447, 450, 462)
      gape += w * (0.31 * gulp + 0.24 * sigh - 0.05 * hear)
      pout += w * (0.52 * gulp + 0.21 * tapA)
      flare += w * (0.88 * vent + 0.45 * sigh)
      swell += w * (0.055 * gulp - 0.024 * vent + 0.045 * hear - 0.03 * sigh)
      nod += w * (-0.052 * gulp + 0.084 * probe + 0.032 * (tapA + tapB) - 0.105 * hear + 0.09 * sigh)
      turn += w * near * (-0.23 * probe + 0.13 * cock)
      self.cock += w * near * (0.064 * probe - 0.115 * cock)
      feel += w * (0.27 * probe - 0.12 * hear)
      feelSplit -= w * 0.56 * probe
      lift += w * (0.05 * gulp + 0.36 * hear - 0.17 * sigh)
      liftSplit += w * (0.86 * probe - 0.24 * (tapA + tapB))
      coil += w * (0.45 * hear - 0.39 * sigh)
      coilSplit += w * 0.8 * probe
      quiver += w * hear
      sail += w * (-0.23 * hear + 0.24 * sigh)
      stiff += w * 0.6 * hear
      roll += w * near * (0.049 * left - 0.049 * other)
      yaw += w * near * (0.052 * left - 0.047 * other)
      step += w * (left - other)
      squash += w * (0.052 * seat + 0.036 * sigh - 0.011 * gulp)
      limb += w * (0.33 * left - 0.33 * other)
      flap += w * (0.16 * seat - 0.12 * hear)
      bend += w * near * 0.21 * swish
      arch += w * (0.07 * hear + 0.21 * cockTail - 0.29 * slap)
      flick += w * (0.55 * cockTail - 0.72 * slap)
      fan += w * (0.5 * slap + 0.22 * swish)
      paddle += w * 0.3 * swish
    }

    // Hold for a slow message without freezing: paddle, breathe, listen.
    mutating func wait(_ tick: Float, _ w: Float) {
      let whole = tick + (near < 0 ? 0 : 61)
      let t = whole - 149 * (whole / 149).rounded(.down)
      let out = pulse(t, 6, 31, 36, 66), back = pulse(t, 58, 83, 88, 121)
      let gasp = pulse(t, 91, 102, 105, 117)
      bend += w * near * 0.15 * (out - back)
      row += w * 0.17 * (out - 0.7 * back)
      limb += w * 0.2 * (back - out)
      flare += w * 0.62 * gasp
      gape += w * 0.11 * gasp
      lift += w * 0.07 * (out - back)
      coil += w * 0.16 * (back - out)
    }

    // Out of the ball flat as a pancake, one wobble, then the tail lands.
    mutating func arrive(_ t: Float, _ end: Float) {
      let spread = pulse(t, -25, -11, -3, 6)
      let slam = pulse(t, -4, 1, 2, end)
      shift.y += 0.31 * (1 - smooth(t, -17, -1))
      pitch -= 0.21 * spread
      arch += 0.41 * spread - 0.26 * slam
      squash += 0.17 * slam - 0.05 * spread
      flap += 0.62 * spread - 0.3 * slam
      lift += 0.55 * spread - 0.38 * slam
      coil -= 0.6 * spread
      gape += 0.37 * spread + 0.22 * slam
      sail += 0.45 * spread - 0.2 * slam
    }

    // Coil the tail, slide in low on the slippery belly and butt with the
    // golden crest. Snout and target meet, so travel less than short animals.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let load = pulse(t, 18, 66, 82, 111) * hold
      let wag = (pulse(t, 31, 47, 49, 63) - pulse(t, 53, 68, 70, 86)) * hold
      let kick = pulse(t, 88, 101, 105, 123) * hold
      let slide = smooth(t, 92, 166)
      let glide = pulse(t, 98, 128, 164, 196) * hold
      let fire = smooth(b.contact ?? 0, 0, 5)
      let hit = pulse(h, 0, 2, 4, 11)
      let bounce = arc(h, 7, 26)
      let flop = pulse(h, 23, 27, 28, 37)
      let stay = 1 - smooth(h, 7, 28)
      let approach = (0.37 * slide - 0.19 * load) * w
      let travel = approach + (0.67 - approach) * fire + 0.11 * hit
      shift.z += travel * stay - lane.z
      shift.x += near * (0.06 * load - 0.09 * bounce) - lane.x * (b.missed ? 0 : 1)
      shift.y += 0.055 * glide + 0.19 * bounce
      pitch += -0.17 * load + 0.05 * glide + 0.15 * hit - 0.21 * bounce
      yaw += near * (0.27 * load - 0.12 * glide + 0.17 * bounce)
      roll += near * (0.06 * load - 0.1 * bounce)
      squash += 0.083 * load - 0.055 * glide + 0.052 * hit + 0.115 * flop
      nod += -0.13 * load + 0.17 * glide + 0.19 * hit - 0.21 * bounce
      bend += near * (0.44 * load + 0.52 * wag - 0.63 * kick + 0.19 * hit)
      arch += -0.13 * load + 0.17 * glide + 0.32 * hit - 0.11 * flop
      fan += 0.7 * kick - 0.3 * glide
      row += 0.36 * load - 0.75 * glide + 0.25 * bounce
      flap += 0.2 * load - 0.17 * glide + 0.42 * hit + 0.3 * bounce
      paddle += 0.5 * load - 0.6 * glide
      sail += 0.72 * glide - 0.3 * load - 0.35 * hit
      feel += 0.2 * load - 0.25 * glide
      lift += 0.24 * load - 0.31 * glide + 0.3 * hit
      coil += 0.55 * load - 0.35 * glide
      reach -= 0.75 * glide
      gape += 0.21 * load + 0.42 * bounce - 0.03 * hit
      pout += 0.6 * hit
      flare += 0.65 * load + 0.4 * bounce
      swell -= 0.05 * hit
    }

    // A pump with lips. The gills shut on the intake, the pouch fills and
    // the whole keel skids back while the stream leaves.
    mutating func spout(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let rings = b.move == .waterPulse
      let force: Float = b.move == .hydroPump || b.move == .hyperBeam ? 1 : 0.76
      let start: Float = rings ? 52 : b.move == .hydroPump ? 60 : 61
      let hold = w * (1 - smooth(h, 0, 7))
      let sip = pulse(t, 5, 17, 20, 30) * hold
      let fill = pulse(t, 15, start - 15, start - 11, start + 1) * hold
      let push = (smooth(t, start - 11, start + 4) * hold + smooth(h, 0, 7)) * (1 - smooth(h, 11, 24))
      let burst = pulse(t, start - 2, start + 3, start + 5, start + 18) * hold
      let time = t + max(0, h)
      var beat = (0.62 * sin((time - start) * 0.41) + 0.38 * sin((time - start) * 0.67)) * push
      if rings {
        beat = 0
        for i in 0..<3 {
          let a = t - 5 * Float(i)
          beat += (0.8 + 0.12 * Float(i)) * pulse(a, 51, 54, 55, 60) * hold
        }
      }
      let relief = arc(h, 13, 29), cough = pulse(h, 20, 25, 26, 35)
      yaw += stage.yaw * (1 - push) + near * 0.13 * fill
      shift.z += 0.05 * sip - 0.11 * fill - (0.21 + 0.09 * force) * push - 0.02 * beat - 0.03 * burst
      pitch += 0.07 * sip - 0.13 * fill + 0.045 * push - 0.011 * beat - 0.07 * relief
      nod += 0.09 * sip - 0.24 * fill + 0.15 * push + 0.018 * beat - 0.11 * relief + 0.1 * cough
      gape += 0.12 * sip + 0.41 * fill + (0.6 + 0.17 * force) * push + 0.035 * beat + 0.4 * cough
      pout += 0.95 * push + 0.35 * sip + 0.2 * beat
      swell += 0.17 * force * fill - 0.075 * push + 0.02 * beat
      flare += -0.35 * fill + 0.95 * push + 0.24 * beat + 0.6 * cough
      squash += 0.052 * sip - 0.03 * fill + 0.06 * push + 0.019 * beat
      arch += 0.1 * fill - 0.24 * push + 0.024 * beat + 0.16 * relief
      fan += 0.6 * push
      flick -= 0.3 * push
      bend += near * (0.26 * fill + 0.07 * beat)
      row += 0.3 * fill + 0.42 * push
      flap += 0.33 * fill - 0.2 * push + 0.07 * beat
      paddle += 0.6 * push
      reach += 0.5 * push
      sail += -0.28 * fill + 0.42 * push + 0.09 * beat
      stiff += 0.8 * fill
      lift += 0.42 * fill - 0.1 * push + 0.12 * beat
      feel += 0.14 * fill - 0.45 * push
      coil += 0.6 * fill - 0.65 * push
    }

    // The signature. Earthquake is one breach: head and tail snap up, and
    // the keel comes down exactly on the fault stamp. Magnitude is three
    // tail slaps on MoveQuake's own beats, each larger than the last.
    mutating func quake(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 6))
      let side = b.side
      yaw += stage.yaw
      if b.move == .earthquake {
        let load = pulse(t, 2, 18, 22, 32) * hold
        let jump = arc(t, 24, 54) * hold
        let rise = pulse(t, 23, 35, 41, 53) * hold
        let slam = pulse(t, 50, 55, 58, 76) * hold
        let grind = smooth(t, 60, 84) * hold
        let churn = sin((t - 54) * 0.23) * grind
        let shock = pulse(h, 0, 4, 6, 15), hop = arc(h, 7, 28), flop = pulse(h, 25, 29, 30, 37)
        shift.y += 0.68 * jump + 0.16 * hop
        shift.z += 0.17 * smooth(t, 24, 54) * hold - 0.08 * load
        pitch += -0.13 * load - 0.29 * rise + 0.15 * slam + 0.05 * shock - 0.12 * hop
        roll += near * (0.15 * jump - 0.03 * churn)
        squash += 0.13 * load - 0.07 * jump + 0.21 * slam + 0.04 * grind + 0.09 * shock + 0.1 * flop
        arch += -0.22 * load + 0.72 * rise - 0.33 * slam + 0.1 * grind + 0.055 * churn + 0.25 * hop - 0.2 * flop
        nod += 0.12 * load - 0.33 * rise + 0.24 * slam + 0.1 * grind - 0.13 * hop
        bend += near * (0.22 * load - 0.16 * rise + 0.1 * churn)
        fan += 0.7 * rise + 0.5 * slam
        flick += 0.6 * rise - 0.9 * slam
        flap += 0.42 * load + 0.86 * rise - 0.42 * slam + 0.1 * churn + 0.4 * hop
        row += -0.3 * load + 0.24 * rise + 0.3 * grind
        paddle += 0.5 * rise
        reach -= 0.6 * jump
        gape += 0.14 * load + 0.62 * rise + 0.2 * slam + 0.36 * shock
        lift += -0.2 * load + 0.42 * rise + 0.48 * grind - 0.3 * slam + 0.3 * shock
        coil += 0.35 * load - 0.45 * rise + 0.5 * grind
        quiver += 1.3 * grind + 0.7 * shock
        sail += -0.35 * rise + 0.3 * slam - 0.2 * grind
        stiff += grind
        swell += 0.05 * load - 0.04 * slam
      } else {
        for (i, at) in [Float(28), 55, 84].enumerated() {
          let f = t - at
          let power = (0.56 + 0.22 * Float(i)) * hold
          let foot: Float = i == 0 ? 1 : i == 1 ? -1 : 0.25
          let raise = pulse(f, -21, -7, -4, 0) * power
          let strike = pulse(f, -3, 1, 2, 13) * power
          arch += 0.85 * raise - 0.52 * strike
          flick += 0.7 * raise - strike
          fan += 0.7 * raise + 0.4 * strike
          pitch += 0.045 * raise - 0.095 * strike
          shift.y += 0.15 * power * arc(f, 0, 12)
          squash += 0.035 * raise + 0.11 * strike
          bend += side * foot * (0.33 * raise - 0.12 * strike)
          yaw += side * foot * 0.1 * strike
          roll += side * foot * (0.07 * raise - 0.08 * strike)
          nod += 0.1 * raise - 0.15 * strike
          flap += 0.15 * raise + 0.45 * strike
          step += foot * 0.75 * raise
          gape += 0.1 * raise + 0.37 * strike
          lift += 0.18 * raise + 0.22 * strike
          sail += 0.25 * strike - 0.2 * raise
        }
        let feelIt = smooth(t, 88, 106) * hold
        let shock = pulse(h, 0, 3, 5, 12) + pulse(h, 8, 11, 12, 22), hop = arc(h, 12, 27)
        lift += 0.45 * feelIt
        coil += 0.5 * feelIt
        quiver += 1.1 * feelIt + 0.8 * shock
        nod += 0.13 * feelIt
        stiff += 0.8 * feelIt
        shift.y += 0.1 * hop
        squash += 0.1 * shock
        arch += 0.21 * hop - 0.22 * shock
        flap += 0.3 * shock
        gape += 0.3 * shock
      }
    }

    // Surf and Muddy Water carry the animal. Dive and Waterfall keep the
    // stage arc and swim it, with a wave running backward through the body.
    mutating func swim(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let ride = smooth(t, 24, 66) * hold
      let dip = pulse(t, 3, 23, 27, 46) * hold
      let send = pulse(h, 0, 4, 7, 17), hop = arc(h, 12, 28), land = pulse(h, 25, 29, 30, 37)
      let stroke = sin((t - 24) * 0.157) * ride
      let answer = sin((t - 24) * 0.157 - 1.2) * ride
      yaw += stage.yaw + near * 0.075 * stroke
      pitch += 0.8 * stage.tilt * ride + 0.13 * dip + 0.09 * send - 0.12 * hop
      roll += stage.action.z * 0.6 - near * 0.085 * answer
      shift.y += stage.lift + 0.1 * hop
      shift.z -= 0.16 * ride
      bend += near * (0.34 * stroke + 0.24 * send)
      arch += 0.08 * ride + 0.23 * send - 0.16 * land - 0.13 * dip
      squash += 0.11 * dip - 0.045 * ride + 0.11 * land
      nod += 0.15 * dip - 0.12 * ride + 0.16 * send
      turn -= near * 0.12 * answer
      fan += 0.4 * ride + 0.45 * send
      row += 0.35 * dip - 0.4 * ride + 0.33 * answer
      flap += 0.3 * ride + 0.14 * stroke + 0.35 * hop
      limb += 0.45 * stroke
      paddle += 0.45 * answer
      reach -= 0.65 * ride
      sail += -0.3 * ride + 0.45 * send
      stiff += 0.6 * ride
      gape += 0.13 * dip + 0.2 * ride + 0.46 * send
      flare += 0.35 * ride + 0.5 * send
      lift += 0.23 * ride - 0.35 * send
      feel -= 0.25 * ride
      coil -= 0.45 * ride
      if !b.ranged { shift.z -= 0.36 * lane.z }
    }

    // Turn broadside, load a flat fin and the tail into the wet ground,
    // then flip the mud forward along the opponent's line.
    mutating func sling(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let dig = pulse(t, 5, 35, 46, 60) * hold
      let whip = pulse(t, 44, 59, 64, 85) * hold
      let again = pulse(t, 78, 98, 103, 114) * hold
      let second = pulse(t, 104, 115, 119, 139) * hold
      let hit = pulse(h, 0, 4, 6, 18)
      let load = dig + 0.75 * again, throwIt = whip + 0.8 * second + 0.6 * hit
      yaw += stage.yaw + near * (0.42 * load - 0.31 * throwIt)
      roll += near * (0.11 * throwIt - 0.09 * load)
      pitch += 0.05 * load - 0.07 * throwIt
      bend += near * (0.7 * throwIt - 0.62 * load)
      arch += 0.18 * throwIt - 0.21 * load
      flick += 0.8 * throwIt - 0.6 * load
      fan += 0.55 * load
      row += 0.75 * throwIt - 0.62 * load
      twist += 0.5 * load - 0.6 * throwIt
      flap += 0.3 * throwIt - 0.12 * load
      limb += 0.4 * throwIt
      squash += 0.07 * load
      nod += 0.1 * load - 0.13 * throwIt
      gape += 0.32 * throwIt
      lift += 0.24 * throwIt - 0.05 * load
      swell += 0.03 * load
    }

    // Amnesia follows the double takes in LostThought. The two barbels ask
    // the question, curl opposite ways, and forget it together.
    mutating func forget(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let think = pulse(t, 6, 32, 58, 84) * w
      let one = pulse(t, 67, 78, 80, 94) * w, two = pulse(t, 80, 94, 96, 110) * w
      let three = pulse(t, 96, 110, 113, 125) * w
      let fold = pulse(t, 112, 126, 128, 139) * w
      let first = pulse(t, 128, 139, 141, 155) * w, last = pulse(t, 148, 160, 164, 185) * w
      let blank = pulse(t, 121, 137, 166, 201) * w
      let cant = one - 0.92 * two + 0.65 * three
      yaw += stage.yaw
      shift.y += 0.36 * first * 0.28 + 0.36 * last * 0.42
      cock += near * 0.19 * cant
      turn += near * (0.15 * think - 0.2 * cant)
      nod += 0.12 * think - 0.06 * (one + two + three) + 0.16 * fold - 0.2 * (first + last)
      gape += 0.12 * think + 0.42 * blank + 0.12 * last
      pout += 0.65 * think - 0.4 * blank
      lift += 0.35 * think + 0.15 * (one + two + three) - 0.3 * fold + 0.6 * (first + last)
      liftSplit += 0.36 * cant
      coil += 1.15 * think - 0.5 * fold - 0.9 * blank
      coilSplit += 0.75 * cant
      feelSplit += 0.24 * think
      roll += near * 0.035 * cant
      bend += near * (0.18 * cant + 0.14 * think)
      squash += 0.05 * think + 0.11 * fold - 0.035 * (first + last)
      sail += 0.45 * think - 0.65 * (first + last) + 0.4 * fold
      flap += 0.12 * fold + 0.4 * (first + last)
      arch += 0.14 * (first + last) - 0.1 * fold
      step += 0.6 * cant
      flare += 0.5 * blank
    }

    // Rest and Yawn. One indecently large breath, then every fin goes slack.
    mutating func doze(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let draw = pulse(t, 8, 50, 74, 98) * w
      let blow = pulse(t, 78, 96, 104, 131) * w
      let sleep = (b.move == .rest ? pulse(t, 104, 142, 172, 206) : 0.55 * pulse(t, 118, 150, 160, 196)) * w
      let snore = pulse(t, 141, 156, 159, 175) * sleep
      yaw += stage.yaw
      pitch += -0.09 * draw + 0.03 * blow
      nod += -0.27 * draw + 0.13 * blow + 0.2 * sleep - 0.05 * snore
      gape += 1.02 * draw + 0.34 * blow + 0.1 * sleep + 0.17 * snore
      pout += 0.8 * blow - 0.25 * draw
      swell += 0.13 * draw - 0.05 * blow - 0.02 * sleep + 0.05 * snore
      flare += 0.95 * blow + 0.55 * snore - 0.2 * draw
      squash += -0.04 * draw + 0.05 * blow + 0.105 * sleep - 0.02 * snore
      roll += near * 0.052 * sleep
      arch += 0.21 * draw - 0.17 * sleep
      bend += near * (0.18 * draw + 0.36 * sleep)
      flap += 0.55 * draw - 0.24 * sleep
      row += 0.28 * draw - 0.3 * sleep
      sail += -0.38 * draw + 0.85 * sleep
      lift += 0.48 * draw - 0.38 * sleep
      coil += 0.8 * draw - 0.7 * sleep
      limp += 0.7 * sleep
      reach += 0.6 * sleep
    }

    // Weather and foresight: raise the barbels like dowsing rods, sway them
    // in turn, and call with the whole spine arched.
    mutating func divine(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 12))
      let rise = pulse(t, 6, 38, 139, 178) * hold
      let left = pulse(t, 28, 48, 51, 72) * hold, other = pulse(t, 54, 75, 78, 100) * hold
      let call = pulse(t, 96, 117, 130, 157) * hold
      let hop = (arc(t, 34, 52) + arc(t, 60, 79)) * hold
      let drop = pulse(t, 76, 82, 84, 95) * hold, hit = pulse(h, 0, 4, 7, 20)
      yaw += stage.yaw + near * 0.12 * (left - other)
      shift.y += 0.11 * hop
      roll += near * 0.085 * (left - other)
      pitch -= 0.15 * call
      nod -= 0.12 * rise + 0.17 * call - 0.15 * hit
      arch += 0.17 * rise + 0.3 * call - 0.1 * drop
      bend += near * 0.27 * (other - left)
      lift += 0.66 * rise + 0.24 * call
      liftSplit += 0.33 * (left - other)
      feel += 0.24 * rise
      coil += 0.45 * rise - 0.85 * call
      quiver += 0.55 * call + 0.8 * hit
      sail -= 0.36 * rise
      stiff += rise
      flap += 0.3 * hop + 0.5 * call
      row += 0.3 * (left - other)
      gape += 0.11 * rise + 0.62 * call + 0.3 * hit
      swell += 0.05 * rise - 0.03 * call
      flare += 0.5 * call
      squash += 0.09 * drop
      step += left - other
    }

    mutating func perform(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 13))
      let draw = pulse(t, 5, 33, 41, 63) * hold
      let show = max(b.force, pulse(t, 38, 71, 112, 168)) * hold
      let hit = pulse(h, 0, 4, 7, 17), power = min(1, show + hit), back = arc(h, 10, 28)
      let fold = b.move == .protect || b.move == .defenseCurl || b.move == .harden
      yaw += stage.yaw
      pitch += 0.45 * stage.tilt
      roll += 0.6 * stage.action.z
      squash += 0.4 * max(0, stage.action.x) * w + 0.04 * draw
      shift.y += 0.8 * stage.lift
      bend += near * (0.3 * draw - 0.22 * hit)
      if fold {
        // Sink onto the keel, clamp everything and wrap the barbels home.
        squash += 0.09 * power
        nod += 0.17 * power
        flap -= 0.2 * power
        row -= 0.45 * power
        sail += 0.95 * power
        coil += 1.1 * power
        lift -= 0.12 * power
        arch -= 0.1 * power
        swell += 0.05 * power
        return
      }
      nod += 0.13 * draw - 0.17 * power + 0.13 * hit
      gape += 0.12 * draw + 0.5 * power
      flare += 0.4 * draw + 0.6 * power
      swell += 0.07 * draw - 0.02 * power
      arch += 0.21 * power - 0.1 * draw
      sail -= 0.33 * power
      stiff += power
      flap += 0.2 * draw + 0.36 * power + 0.2 * back
      row += 0.3 * draw - 0.2 * power
      lift += 0.4 * power + 0.1 * draw
      coil += 0.5 * draw - 0.6 * power
      quiver += 0.6 * power
      if !b.ranged { shift.z -= 0.36 * lane.z }
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      yaw += stage.yaw
      if b.missed {
        // A roll of the barrel is quicker than a step for this animal.
        let slip = arc(t, 48, 95), stare = pulse(t, 74, 91, 104, 138)
        let sit = pulse(t, 91, 96, 98, 112)
        roll += near * 0.27 * slip
        shift.y += 0.8 * stage.lift
        bend -= near * 0.42 * slip
        flap += 0.4 * slip
        limb += 0.5 * slip
        turn -= near * 0.22 * stare
        gape += 0.2 * stare
        squash += 0.09 * sit
        arch += 0.17 * slip - 0.13 * sit
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 6))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let shock = max(min(1, 3.4 * stage.flash), 0.55) * smooth(h, 0, 2) * (1 - smooth(h, 9, 23))
      let tossed = min(1, stage.lift * 3.6) * smooth(h, 0, 5) * (1 - smooth(h, 26, 36))
      let wobble = pulse(h, 5, 9, 10, 15) - 0.6 * pulse(h, 12, 16, 17, 23) + 0.3 * pulse(h, 20, 24, 25, 31)
      let flop = pulse(h, 25, 30, 31, 37)
      let tremble = sin((t + max(0, h)) * 0.53) * strain
      shift.y += 0.85 * stage.lift * smooth(h, 0, 3)
      pitch += 0.04 * brace + 0.5 * stage.tilt - 0.13 * shock + 0.06 * flop
      yaw += near * 0.13 * shock
      roll += 0.5 * stage.action.z + near * (0.09 * shock - 0.05 * wobble + 0.03 * tremble)
      squash += 0.062 * brace + 0.06 * strain + 0.05 * shock + 0.05 * wobble + 0.1 * flop
      swell += 0.055 * wobble - 0.05 * shock
      nod += 0.14 * brace - 0.31 * shock + 0.16 * wobble + 0.09 * strain
      cock += near * (0.12 * shock - 0.08 * wobble)
      gape += 0.14 * strain + 0.72 * shock + 0.2 * tossed
      pout += 0.4 * wobble
      flare += 0.8 * shock + 0.4 * strain
      bend += near * (0.13 * brace - 0.36 * shock + 0.25 * wobble)
      arch += -0.07 * brace + 0.3 * shock - 0.17 * wobble - 0.13 * flop + 0.15 * tossed
      fan += 0.6 * shock
      flap += 0.13 * brace + 0.65 * shock - 0.25 * wobble + 0.3 * tossed + 0.14 * flop
      row += 0.3 * brace - 0.35 * shock
      sail += 0.3 * brace - 0.6 * shock + 0.35 * wobble
      lift += -0.1 * brace + 0.24 * shock + 0.15 * tossed
      coil += 0.5 * brace - 0.8 * shock + 0.3 * wobble
      quiver += 0.6 * strain
      reach += 0.4 * brace - 0.5 * tossed
      if b.knockout {
        // Keel over like the fish it is. The tail beats the ground twice,
        // the second time without conviction, before the light takes it.
        let fall = smooth(h, 9, 28)
        let beat = pulse(h, 25, 29, 30, 35) + 0.55 * pulse(h, 37, 42, 43, 50)
        let last = pulse(h, 31, 38, 42, 56)
        let keep = 1 - fall
        shift.y -= 0.85 * stage.lift * smooth(h, 16, 27) * (1 - smooth(h, 33, 45))
        pitch *= keep
        roll = roll * keep - near * (1.31 + 0.1 * pulse(h, 23, 28, 29, 38)) * fall
        yaw += near * 0.3 * fall
        nod = nod * keep - 0.06 * fall
        cock *= keep
        turn *= keep
        squash = squash * keep + 0.055 * pulse(h, 23, 27, 28, 36)
        swell *= keep
        arch = arch * keep + 0.05 * fall
        bend = bend * keep - near * (0.16 - 0.36 * beat) * fall
        fan *= keep
        flap = flap * keep + (0.14 + 0.2 * beat) * fall
        row = row * keep - 0.42 * fall
        sail = sail * keep + 0.8 * fall
        gape = gape * keep + (0.27 + 0.3 * last) * fall
        flare = flare * keep + 0.7 * last
        pout *= keep
        reach *= keep
        quiver *= keep
        lift *= keep
        coil *= keep
        limp += fall
      }
    }

    // Breach, belly flop, and a very self-satisfied curl of both barbels.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let crouch = pulse(t, 0, 9, 11, 16), leap = arc(t, 13, 39)
      let flop = pulse(t, 36, 40, 42, 53)
      let left = pulse(t, 44, 51, 53, 60), other = pulse(t, 55, 62, 64, 72)
      let proud = pulse(t, 41, 55, 66, 81)
      shift.y += (staged ? 0.2 : 0.47) * leap
      pitch += 0.05 * crouch - 0.23 * leap
      yaw += near * (staged ? 0.1 : 0.3) * proud
      roll += near * (0.13 * leap + 0.05 * (left - other))
      squash += 0.13 * crouch - 0.05 * leap + 0.16 * flop
      arch += -0.17 * crouch + 0.62 * leap - 0.22 * flop + 0.14 * proud
      bend += near * (0.42 * (left - other) + 0.2 * leap)
      fan += 0.5 * leap
      flick += 0.5 * leap - 0.5 * flop
      nod += 0.1 * crouch - 0.22 * leap - 0.17 * proud
      gape += 0.42 * leap + 0.43 * proud
      flap += 0.7 * leap - 0.3 * flop + 0.33 * proud
      limb += 0.45 * (left - other)
      step += left - other
      lift += 0.36 * leap + 0.6 * proud
      coil += 1.2 * proud - 0.5 * leap
      sail -= 0.35 * leap + 0.25 * proud
      stiff += proud
      swell += 0.05 * proud
      reach -= 0.5 * leap
    }
  }

  // Skinned contact points for the center and left side of the closed hull,
  // fins, pads and flukes: position on the 1/768 grid, then joint, weight.
  // The right side mirrors X and moves joints 11...24 to 25...38.
  private static let contacts: [[Float]] = [
    [508, 212, 246, 0, 0.7, 4, 0.3], [545, 201, 512, 0, 0.52, 1, 0.13, 4, 0.35], [554, 317, 238, 0, 1],
    [556, 216, 411, 0, 0.72, 4, 0.28], [609, 333, 443, 0, 0.77, 1, 0.03, 11, 0.2], [0, 596, 1028, 1, 1],
    [0, 764, 894, 1, 1], [0, 864, 693, 0, 0.18, 1, 0.82], [141, 596, 1013, 1, 1], [153, 757, 875, 1, 1],
    [259, 590, 995, 1, 1], [340, 422, 1059, 1, 0.99, 2, 0.01], [366, 734, 799, 1, 1], [379, 579, 964, 1, 1],
    [402, 225, 814, 1, 0.66, 2, 0.34], [425, 430, 1016, 1, 0.76, 2, 0.24], [425, 660, 857, 1, 1],
    [438, 342, 982, 1, 0.55, 2, 0.45], [469, 717, 634, 0, 0.34, 1, 0.56, 11, 0.1], [525, 557, 833, 1, 1],
    [552, 215, 617, 0, 0.35, 1, 0.45, 4, 0.2], [558, 345, 781, 0, 0.01, 1, 0.92, 2, 0.07],
    [599, 342, 625, 0, 0.28, 1, 0.41, 11, 0.31], [0, 132, 848, 1, 0.28, 2, 0.72], [0, 231, 1076, 2, 1],
    [149, 237, 1060, 2, 1], [205, 156, 834, 1, 0.34, 2, 0.66], [284, 251, 1029, 2, 1],
    [365, 263, 964, 1, 0.15, 2, 0.85], [370, 313, 1027, 1, 0.18, 2, 0.82], [0, 354, 1083, 3, 1],
    [134, 357, 1072, 3, 1], [318, 468, 1008, 1, 0.3, 3, 0.7], [0, 13, 265, 0, 0.2, 4, 0.8],
    [0, 31, 525, 0, 0.15, 1, 0.05, 4, 0.8], [192, 37, 261, 0, 0.2, 4, 0.8],
    [213, 56, 522, 0, 0.16, 1, 0.04, 4, 0.8], [398, 121, 257, 0, 0.31, 4, 0.69],
    [424, 135, 520, 0, 0.28, 1, 0.08, 4, 0.64], [0, 37, -32, 5, 0.51, 0, 0.49], [149, 60, -38, 5, 0.52, 0, 0.48],
    [254, 198, -273, 5, 0.68, 6, 0.32], [310, 143, -59, 5, 0.58, 0, 0.42], [367, 222, -76, 5, 0.66, 0, 0.34],
    [0, 95, -343, 5, 0.49, 6, 0.51], [0, 168, -572, 6, 0.51, 7, 0.49], [146, 253, -566, 6, 0.52, 7, 0.48],
    [180, 203, -456, 5, 0.02, 6, 0.98], [209, 190, -358, 5, 0.45, 6, 0.55], [239, 370, -377, 5, 0.37, 6, 0.63],
    [88, 406, -587, 6, 0.49, 7, 0.51], [107, 270, -685, 7, 0.67, 8, 0.33], [54, 265, -772, 7, 0.03, 8, 0.97],
    [69, 271, -1097, 8, 0.63, 17, 0.37], [216, 272, -764, 7, 0.06, 8, 0.94], [0, 845, -157, 9, 0.98, 10, 0.02],
    [0, 968, 198, 0, 0.1, 5, 0.04, 9, 0.86], [59, 909, 23, 9, 1], [0, 965, -190, 9, 0.13, 10, 0.87],
    [0, 1117, -158, 10, 1], [0, 1184, 38, 10, 1], [0, 1185, -74, 10, 1], [35, 1072, 123, 9, 0.49, 10, 0.51],
    [60, 1024, -18, 9, 0.31, 10, 0.69], [546, 594, 710, 0, 0.06, 1, 0.42, 11, 0.52],
    [592, 487, 625, 0, 0.08, 1, 0.12, 11, 0.8], [601, 485, 434, 0, 0.2, 11, 0.8], [642, 184, 504, 12, 1],
    [644, 207, 631, 12, 1], [645, 207, 366, 12, 1], [848, 194, 630, 12, 0.02, 13, 0.98],
    [850, 164, 481, 12, 0.01, 13, 0.99], [851, 191, 332, 12, 0.01, 13, 0.99], [984, 188, 368, 13, 1],
    [985, 193, 576, 13, 1], [1028, 187, 472, 13, 1], [279, 186, -513, 14, 1],
    [312, 159, -425, 6, 0.04, 14, 0.96], [339, 176, -518, 14, 1], [357, 182, -330, 5, 0.05, 6, 0.05, 14, 0.9],
    [391, 165, -464, 14, 1], [400, 174, -378, 14, 1], [323, 70, 858, 15, 0.65, 16, 0.35],
    [395, 93, 847, 15, 0.98, 16, 0.02], [420, 67, 946, 15, 0.58, 16, 0.42], [438, 84, 890, 15, 0.89, 16, 0.11],
    [308, 43, 911, 15, 0.12, 16, 0.88], [336, 9, 893, 16, 1], [344, 36, 858, 15, 0.04, 16, 0.96],
    [347, 45, 958, 15, 0.15, 16, 0.85], [361, 17, 931, 16, 1], [375, 0, 881, 16, 1],
    [399, 53, 849, 15, 0.29, 16, 0.71], [417, 34, 923, 15, 0.02, 16, 0.98], [431, 38, 878, 15, 0.05, 16, 0.95],
    [151, 296, -957, 17, 1], [181, 272, -1128, 17, 1], [281, 272, -1066, 17, 1],
    [304, 271, -905, 8, 0.16, 17, 0.84],
  ]

  private static func delta(_ q: Q, _ pivot: V, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(pivot - q.act(pivot) + shift, 1)
    return m
  }

  private static func stretch(_ size: V, _ pivot: V, _ shift: V = .zero) -> M {
    M(columns: (SIMD4(size.x, 0, 0, 0), SIMD4(0, size.y, 0, 0), SIMD4(0, 0, size.z, 0),
      SIMD4(pivot - size * pivot + shift, 1)))
  }

  private static func soft(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }

  // trail[0] is now, each further sample is four ticks older. Long parts
  // read their own past, so a turn travels out along them and arrives late.
  private static func skin(_ joints: [RescueJoint], _ trail: [Motion], _ facing: Float, _ tilt: Float,
                           _ tick: Float, _ floor: Float) -> [M] {
    let m = trail[0]
    let p = joints.map(\.pivot)
    var r = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let keel = V(0, 0.017, 0.345)
    let turn = Q(angle: m.yaw - facing, axis: up) * Q(angle: m.pitch, axis: right)
      * Q(angle: m.roll, axis: forward)

    // The pouch and spine hang from the hull. Lean the tail against turns.
    let mouth = 0.62 * soft(max(0, m.gape), 1.15)
    r[J.pouch] = stretch(V(1 + 0.9 * m.swell, 1 + 1.5 * m.swell, 1 + 0.5 * m.swell), p[J.pouch],
      V(0, -0.1 * m.swell, 0.05 * m.swell))
    var parent = matrix_identity_float4x4
    let share: [(Int, Float, Float)] = [(J.spine, 0.3, 0.24), (J.loin, 0.38, 0.3), (J.stem, 0.44, 0.32), (J.tail, 0.3, 0.27)]
    for (i, (joint, side, rise)) in share.enumerated() {
      let old = trail[min(i, trail.count - 1)], older = trail[min(i + 1, trail.count - 1)]
      let sway = soft(old.bend * side * 1.25 + 0.34 * (older.yaw - old.yaw), 0.52)
      var lift = old.arch * rise * 1.15 + 0.2 * (old.pitch - older.pitch) + 0.16 * (older.shift.y - old.shift.y)
      if i == 3 { lift += 0.4 * m.flick }
      let q = Q(angle: sway, axis: up) * Q(angle: soft(lift, 0.55), axis: right)
      parent = parent * delta(q, p[joint])
      r[joint] = parent
    }

    let look = Q(angle: soft(m.turn, 0.4), axis: up) * Q(angle: soft(m.nod, 0.42), axis: right)
      * Q(angle: soft(m.cock, 0.3), axis: forward)
    r[J.head] = delta(look, p[J.head])
    r[J.jaw] = r[J.head] * delta(Q(angle: mouth, axis: right), p[J.jaw], V(0, 0, 0.02 * m.gape + 0.045 * m.pout))
    r[J.upper] = r[J.head] * delta(Q(angle: -0.17 * mouth, axis: right), p[J.upper],
      V(0, 0.016 * m.gape + 0.012 * m.pout, 0.058 * m.pout))

    // The sail raises on its rays and is blown over by its own motion.
    let past = trail[min(2, trail.count - 1)]
    let blown = m.sail + 0.5 * (past.pitch - m.pitch) + 0.5 * (m.shift.y - past.shift.y)
    let lean = 0.55 * (past.roll - m.roll) + 0.24 * (past.yaw - m.yaw)
    r[J.sail] = delta(Q(angle: soft(lean, 0.4), axis: forward) * Q(angle: -0.75 * soft(blown, 1.1), axis: right),
      p[J.sail]) * stretch(V(1, 1 + 0.09 * soft(m.stiff, 1), 1), p[J.sail])
    r[J.crest] = r[J.sail] * delta(Q(angle: soft(1.3 * lean, 0.5), axis: forward)
      * Q(angle: -0.42 * soft(past.sail + blown - m.sail, 1), axis: right), p[J.crest])

    for s: Float in [1, -1] {
      let base = J.side(s), lead = s * m.near
      r[base + J.gill] = stretch(V(repeating: 1), p[base], V(s * 0.062, 0.006, 0.024) * soft(m.flare, 1.2))

      let own = m.limb * lead, late = trail[min(1, trail.count - 1)]
      let drop = min(0, -s * m.roll)  // tuck the fin the body rolls onto
      let beat = soft(m.flap + 0.5 * own - 0.5 * drop, 0.95)
      let stroke = soft(m.row + 0.55 * own, 0.9)
      let shoulder = Q(angle: s * beat, axis: forward) * Q(angle: -s * stroke, axis: up)
        * Q(angle: 0.5 * m.twist, axis: right)
      r[base + J.arm] = delta(shoulder, p[base + J.arm])
      let hang = late.flap - m.flap + 0.55 * (late.limb - m.limb) * lead + 0.8 * (m.shift.y - late.shift.y)
      let sweep = late.row - m.row
      let wrist = Q(angle: s * soft(0.28 * beat + 0.9 * hang, 0.6), axis: forward)
        * Q(angle: -s * soft(0.22 * stroke + 0.8 * sweep, 0.5), axis: up) * Q(angle: 0.35 * m.twist, axis: right)
      r[base + J.palm] = r[base + J.arm] * delta(wrist, p[base + J.palm])
      r[base + J.hind] = r[J.loin] * delta(Q(angle: s * soft(0.6 * late.flap + 0.2 * own, 0.6), axis: forward)
        * Q(angle: -s * soft(m.paddle + 0.35 * own, 0.7), axis: up), p[base + J.hind])

      // Pads stay upright under an opening jaw. A step tucks one, its toe
      // drags, then it is set down again while the other takes the weight.
      let lifted = max(0, m.step * lead)
      let fold = -mouth * 0.92 - m.nod * 0.8 - m.pitch * 0.55 - 0.34 * m.reach + 0.52 * lifted
      let swing = Q(angle: soft(fold, 1.1), axis: right) * Q(angle: s * (0.1 * m.reach + 0.12 * m.squash), axis: forward)
      r[base + J.pad] = r[J.jaw] * delta(swing, p[base + J.pad])
        * stretch(V(1, 1 - 0.2 * lifted, 1), p[base + J.pad])
      r[base + J.toe] = r[base + J.pad] * delta(
        Q(angle: soft(0.5 * lifted - 0.3 * m.reach + 1.4 * (m.shift.y - late.shift.y), 0.7), axis: right), p[base + J.toe])

      let slow = trail[min(3, trail.count - 1)]
      r[base + J.fluke] = r[J.tail] * delta(
        Q(angle: soft(0.5 * m.flick + 0.45 * (slow.arch - m.arch) + 0.2 * s * (slow.bend - m.bend), 0.6), axis: right)
          * Q(angle: -s * 0.2 * soft(m.fan, 1), axis: up), p[base + J.fluke])
    }

    // Compress against the ground after the turn. Volume moves sideways.
    let high = 1 - min(0.27, max(-0.12, m.squash)), wide = 1 / sqrt(high)
    let size = V(wide, high, wide)
    func bottom(_ q: Q) -> Float {
      var low = Float.infinity
      for c in contacts {
        for s: Float in c[0] == 0 ? [1] : [1, -1] {
          let v = SIMD4(V(c[0] * s, c[1], c[2]) / 768, 1)
          var at = V.zero
          for k in stride(from: 3, to: c.count, by: 2) {
            let j = Int(c[k]) + (s < 0 && c[k] > 10 ? 14 : 0)
            let q = r[j] * v
            at += V(q.x, q.y, q.z) * c[k + 1]
          }
          low = min(low, q.act(at - keel).y)
        }
      }
      return low * high
    }
    let undo = Q(angle: -tilt, axis: right)
    // Yaw and rock about the keel. Its X and Z are the planted mark.
    let center = m.shift + V(keel.x, -bottom(turn), keel.z)
    func column(_ v: V) -> SIMD4<Float> { SIMD4(undo.act(size * turn.act(v)), 0) }
    let origin = undo.act(center - size * turn.act(keel))
    let hull = M(columns: (column(right), column(up), column(forward), SIMD4(origin, 1)))
    let sky = undo.act(up)
    for s: Float in [1, -1] { barbel(&r, p, trail, s, J.side(s) + J.barb, tick, hull, sky, floor) }
    return r.map { hull * $0 }
  }

  private static func barbel(_ r: inout [M], _ p: [V], _ trail: [Motion], _ s: Float, _ first: Int, _ tick: Float,
                             _ hull: M, _ sky: V, _ floor: Float) {
    var parent = r[J.head]
    func at(_ i: Int) -> Motion { trail[min(i, trail.count - 1)] }
    for k in 0..<7 {
      let m = at(k), next = at(k + 1), lead = s * m.near
      let raise = m.lift + lead * m.liftSplit
      let feel = m.feel + lead * m.feelSplit
      let coil = m.coil + lead * m.coilSplit
      // Heading, nod and height as this link still remembers them.
      let yaw = soft((next.yaw + next.turn) - (m.yaw + m.turn), 0.3)
      let dip = soft((next.pitch + next.nod) - (m.pitch + m.nod), 0.26)
      let heave = soft(1.1 * (next.shift.y - m.shift.y) + 0.35 * (m.shift.z - next.shift.z), 0.24)
      let hum = 0.028 * trail[0].quiver * sin(tick * 0.93 - Float(k) * 1.15 + (s > 0 ? 0 : 1.7)) * min(1, Float(k) * 0.4)
      // Links on the ground side of a fallen body fold in over the cheek.
      let under = max(0, -s * m.roll - 0.35) * m.limp
      var q = Q(angle: 0, axis: up)
      switch k {
      case 0:
        q = Q(angle: s * soft(0.5 * raise + 1.15 * under - 0.2 * m.limp * (1 - under), 1.1), axis: forward)
          * Q(angle: -s * soft(0.62 * feel, 0.8) + 0.5 * yaw, axis: up)
      case 1...3:
        let up_ = 0.36 * raise - 0.17 * m.limp + heave + 0.6 * dip + hum
        q = Q(angle: soft(up_, 0.5), axis: right) * Q(angle: -s * 0.34 * feel + 0.8 * yaw + 0.6 * hum, axis: up)
          * Q(angle: s * 0.1 * coil, axis: forward)
      default:
        q = Q(angle: s * soft(0.36 * coil + 0.5 * heave - 0.12 * m.limp, 0.62), axis: forward)
          * Q(angle: 0.7 * yaw + hum, axis: up) * Q(angle: 0.5 * heave + 0.5 * dip, axis: right)
      }
      parent = parent * delta(q, p[first + k])
      // A link that would enter the ground pivots up at its own joint until
      // its far end lies on the surface, so the whisker drapes instead.
      let world = hull * parent, tip = k < 6 ? p[first + k + 1] : V(p[first + 6].x + 0.13 * s, p[first + 6].y, p[first + 6].z + 0.05)
      let a = world * SIMD4(p[first + k], 1), b = world * SIMD4(tip, 1)
      let pin = V(a.x, a.y, a.z), link = V(b.x, b.y, b.z) - pin
      let size = length(link), from = dot(link, sky) / size, need = (floor + 0.06 - dot(pin, sky)) / size
      if from < need, abs(from) < 0.999 {
        let bend = asin(min(0.95, need)) - asin(from)
        parent = hull.inverse * delta(Q(angle: bend, axis: normalize(cross(link, sky))), pin) * world
      }
      r[first + k] = parent
    }
  }

  // Evaluate the whole performance some ticks ago. Age freezes on the
  // contact frame, so unwind the contact clock first and then the age.
  private static func sample(_ event: Encounter, _ species: Int32, _ back: Float) -> (Motion, Pose) {
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    var beat = event.inBattle ? event.shot : nil
    if back > 0, var b = beat {
      if let c = b.contact {
        b.contact = c >= back ? c - back : nil
        b.age -= max(0, back - c)
      } else {
        b.age -= back
      }
      beat = b
    }
    let applause: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let cheer = max(0, applause - back)
    let tick = Float(event.tick) - back
    var victory = cheer
    var m = Motion(near: -side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let along = SIMD2<Float>(0.8, -0.6) * side
      let lane = V(dot(stage.position, SIMD2(along.y, -along.x)), 0, dot(stage.position, along))
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end)
      busy = max(smooth(b.age, 0, 18) * w, smooth(b.contact ?? 0, 0, 3)) * (1 - smooth(b.impact, 21, 37))
      if !b.missed && !b.status {
        m.wait(tick, smooth(b.age, 115, 174) * w * (1 - smooth(b.impact, 0, 7)))
      }
      if b.side == side {
        switch b.move {
        case .hydroPump, .waterGun, .waterPulse, .iceBeam, .hyperBeam, .blizzard, .waterSpout:
          m.spout(b, stage, w)
        case .earthquake, .magnitude:
          m.quake(b, stage, w)
        case .surf, .muddyWater, .waterfall, .dive:
          m.swim(b, stage, lane, w)
        case .mudSlap, .mudSport, .sandAttack:
          m.sling(b, stage, w)
        case .amnesia:
          m.forget(b, stage, w)
        case .rest, .yawn:
          m.doze(b, stage, w)
        case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .calmMind:
          m.divine(b, stage, w)
        case .tackle, .headbutt, .facade, .strength, .pound, .rockSmash:
          m.ram(b, lane, w)
        default:
          m.perform(b, stage, lane, w)
        }
        m.shift.y = (m.shift.y - stage.lift) / max(0.1, stage.scale)
        if b.knockout && (!hero || event.finish == nil) {
          victory = max(0, (b.impact - 35) * 1.5)
        }
      } else if !b.targetsSelf {
        m.react(b, stage, w)
        m.shift.y = (m.shift.y - stage.lift) / max(0.1, stage.scale)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        m.yaw += stage.yaw
        m.shift.y -= stage.lift / max(0.1, stage.scale)
        busy = 0
      }
    } else if event.inBattle {
      // The throw clock parks once the ball is spent. Let the past catch up
      // before it does, or a waiting fish would remember landing forever.
      let end: Float = hero ? 7 : 23
      let clock = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
      let t = clock - back * (1 - smooth(clock, end - 12, end))
      if t >= -27 && t < end {
        m.arrive(t, end)
        busy = 1 - smooth(t, 0, end)
      }
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 10, 60, 81))
    }
    if !hero && event.inBattle && event.finish?.won == false {
      // No cheer clock exists after a lost trainer battle. Stay smug.
      let proud = beat.map { smooth($0.impact, 72, 88) } ?? 1
      m.lift += 0.42 * proud
      m.coil += 0.7 * proud
      m.nod -= 0.13 * proud
      m.gape += 0.24 * proud
      m.sail -= 0.2 * proud
      busy = max(busy, 0.5 * proud)
    }
    m.idle(tick, 1 - busy)
    m.yaw += (hero ? -0.34 : 0.2) * (1 - busy)
    return (m, stage)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 324, joints.count == 39, joints[0].name == "Hull", joints[J.sail].name == "Sail",
      joints[11].name == "LGill", joints[25].name == "RGill", joints[38].name == "RBarb6"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let (now, stage) = sample(event, species, 0)
    var trail = [now]
    for i in 1..<8 { trail.append(sample(event, species, 3.4 * Float(i)).0) }
    // The stage turns and pitches the actor again in Field. Take both out,
    // and leave MoveFinish's own turn toward the trainer alone.
    trail[0].shift = Q(angle: -stage.yaw, axis: up).act(now.shift)
    let cheer = event.ally.species == species && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    return skin(joints, trail, stage.yaw, stage.tilt + 0.12 * (crouch - spring), Float(event.tick),
      -stage.lift / max(0.1, stage.scale))
  }
}
