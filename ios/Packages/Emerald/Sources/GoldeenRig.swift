import simd

// Goldeen, 118 in both numberings, bound by skin118.mjs. A round little body
// that hardly bends, hung in the air as if it were water, and three long
// veils of tail that have to follow it. Nothing on the veils is animated by
// a clock: each link is turned the way the tail root was turned a moment
// ago, lies back along whatever water is going past, and is laid along the
// ground where it would go through it. So she is driven the way a fish is,
// by single strokes of the root and by her breast fins.
enum GoldeenRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let none = Q(angle: 0, axis: V(0, 1, 0))
  private static func at(_ x: Float, _ y: Float, _ z: Float) -> V { V(x, y, z) / 768 }

  // Joint order of skin118.mjs.
  private static let head = 1, hind = 2, lipUp = 3, lipLow = 4, sailFore = 5, sailAft = 6
  private static let wing = [7, 12], train = 17, lobe = [24, 30]
  // Ends of the last links and of the hem corners, on her left.
  private static let wingTip = at(780, 440, 520), wingFore = at(640, 412, 805), wingAft = at(765, 420, 325)
  private static let trainTip = at(0, 809, -979), trainHem = at(370, 690, -480)
  private static let lobeTip = at(788, 148, -297), lobeFore = at(670, 400, 60), lobeAft = at(500, 250, -415)
  private static let horn = at(0, 722, 846), mouth = at(0, 274, 975), middle = at(0, 330, 545)
  private static let slap = at(0, 730, -640)
  private static let barrel = V(0.405, 0.425, 0.535)
  private static let hover: Float = 0.20
  // How long ago each link of a veil learns what the root has done.
  private static let ago = [0, 4, 8, 12, 17, 22]

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  private static func ring(_ t: Float, _ span: Float, _ rate: Float = 0.5) -> Float {
    guard t > 0, t < span else { return 0 }
    let left = 1 - t / span
    return sin(t * rate) * left * left
  }
  private static func bent(_ q: Q, _ share: Float, most: Float) -> Q {
    let r = q.real < 0 ? Q(vector: -q.vector) : q
    let s = length(r.imag)
    guard s > 1e-5 else { return none }
    let a = 2 * atan2(s, r.real) * share
    return Q(angle: most * tanh(a / most), axis: r.imag / s)
  }

  private struct Swimmer {
    let near: Float                    // + turns her toward the camera
    var shift = V.zero                 // from where she hangs
    var facing: Float = 0, dip: Float = 0, bank: Float = 0
    var yaw: Float = 0, pitch: Float = 0, roll: Float = 0       // head
    var wag: Float = 0, tuck: Float = 0                         // tail root
    var gape: Float = 0, pout: Float = 0
    var flap = SIMD2<Float>.zero       // left, right: + up
    var fold = SIMD2<Float>(repeating: 0.10)                    // + back
    var feather = SIMD2<Float>.zero    // + leading edge down
    var open = SIMD2<Float>.zero
    var sail: Float = 0, lean: Float = 0
    var curl: Float = 0                // the train, up and over
    var spread: Float = 0              // the side veils, + out
    var raise: Float = 0               // the side veils, + up
    var cup: Float = 0                 // hems of the train, + up
    var limp: Float = 0
    var aim = SIMD4<Float>.zero        // a place for the horn or lips, and how firmly
    var kiss = false                   // it is the lips
    var swat = SIMD4<Float>.zero       // the same for the flat of the train
    var own: Float = 0                 // 1 replaces the shared footwork
    var float: Float = 0               // 1 follows the shared height
    var sink = false                   // may go through the floor

    init(_ near: Float) { self.near = near }

    // Whatever is still ringing dies away to the neutral pose.
    mutating func settle(_ k: Float) {
      shift *= k
      facing = remainder(facing, 2 * .pi) * k
      bank = remainder(bank, 2 * .pi) * k
      dip *= k; yaw *= k; pitch *= k; roll *= k; wag *= k; tuck *= k
      gape *= k; pout *= k
      flap *= k; feather *= k; open *= k
      fold = SIMD2(repeating: 0.10) + (fold - SIMD2(repeating: 0.10)) * k
      sail *= k; lean *= k; curl *= k; spread *= k; raise *= k; cup *= k; limp *= k
    }

    // One beat of the tail: over, back, and the body answers it.
    mutating func stroke(_ t: Float, _ s: Float, _ w: Float, pace: Float = 1) {
      guard t > 0, w != 0 else { return }
      let a = t / pace
      guard a < 130 else { return }
      wag += s * w * 0.46 * (pulse(a, 0, 9, 11, 23) - 0.88 * pulse(a, 11, 24, 27, 47))
      yaw += s * w * 0.09 * (pulse(a, 1, 11, 13, 25) - 0.80 * pulse(a, 13, 26, 29, 50))
      shift.x += s * w * 0.022 * pulse(a, 3, 14, 18, 44)
      let push = pulse(a, 10, 34, 42, 128)
      shift.z += 0.055 * w * push
      shift.y += 0.022 * w * push
      dip -= 0.035 * w * pulse(a, 8, 28, 34, 90)
      cup += 0.16 * w * pulse(a, 18, 30, 34, 58)
    }
    // Breast fins: a quick flat press down, a slow edgeways recovery. One
    // is always a little late.
    mutating func scull(_ t: Float, _ w: Float, first: Int = 0) {
      guard t > 0, t < 62, w != 0 else { return }
      for i in 0..<2 {
        let a = t - (i == first ? 0 : 4)
        flap[i] += w * (0.34 * pulse(a, 0, 8, 10, 17) - 0.62 * pulse(a, 11, 20, 24, 48))
        fold[i] += w * (-0.24 * pulse(a, 0, 9, 12, 20) + 0.38 * pulse(a, 14, 24, 28, 50))
        feather[i] += w * (0.42 * pulse(a, 2, 8, 9, 14) - 0.46 * pulse(a, 20, 28, 32, 50))
        open[i] += w * (0.35 * pulse(a, 4, 11, 18, 26) - 0.25 * pulse(a, 24, 31, 34, 50))
      }
      shift.y += 0.045 * w * pulse(t, 11, 26, 30, 62)
    }
    // A mouthful of water: lips forward, round, shut.
    mutating func gulp(_ t: Float, _ w: Float) {
      guard t > 0, t < 26 else { return }
      gape += w * (0.75 * pulse(t, 2, 8, 10, 17) - 0.55 * pulse(t, 13, 18, 19, 25))
      pout += w * pulse(t, 0, 7, 11, 22)
      pitch -= 0.022 * w * pulse(t, 2, 8, 11, 22)
    }

    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float(tick % 780)
      for (at, s, k) in [(Float(6), Float(1), Float(0.62)), (92, -1, 0.75), (158, 1, 0.55), (226, 1, 0.9), (262, -1, 0.7),
                         (392, -1, 0.6), (470, 1, 0.85), (566, -1, 1.15), (592, 1, 0.9)] {
        stroke(t - at, s, k * w, pace: k > 0.8 ? 0.95 : 1.15)
      }
      for (at, k, i) in [(Float(24), Float(0.8), 0), (70, 0.6, 1), (128, 1, 1), (196, 0.7, 0), (286, 0.8, 0), (338, 0.6, 1),
                         (386, 0.7, 0), (440, 1, 1), (520, 0.7, 0), (636, 1, 1), (698, 0.75, 0)] {
        scull(t - at, k * w, first: i)
      }
      for (at, k) in [(Float(40), Float(0.8)), (64, 0.6), (150, 1), (250, 0.7), (352, 0.7), (368, 0.8), (384, 0.7), (486, 1),
                      (508, 0.6), (650, 0.9), (740, 0.7)] { gulp(t - at, k * w) }
      // Settles between strokes, never quite level.
      shift.y -= 0.035 * w * (pulse(t, 96, 120, 126, 146) + pulse(t, 306, 330, 402, 446) + pulse(t, 530, 556, 562, 584))
      bank += near * w * (0.07 * pulse(t, 30, 70, 90, 130) - 0.06 * pulse(t, 420, 460, 486, 530))

      // One eye on you, and then the other, since they are at the sides.
      let one = pulse(t, 104, 134, 172, 204), two = pulse(t, 190, 222, 262, 296)
      facing += near * w * (0.24 * one - 0.30 * two)
      bank += near * w * (0.05 * one - 0.08 * two)

      // Noses down for something in the grass and mumbles it.
      let nose = pulse(t, 312, 344, 392, 424)
      dip += 0.52 * w * nose
      shift += V(0, 0.02, 0.06) * w * nose
      curl += 0.10 * w * nose
      fold += SIMD2(repeating: 0.25 * w * nose)

      // The turn she is known for: tail to the light, veils let out to
      // their full width, held, and gathered in again.
      let show = pulse(t, 560, 606, 668, 716), full = pulse(t, 588, 622, 662, 704)
      facing += near * w * 0.86 * show
      yaw -= near * w * 0.34 * full
      pitch -= 0.10 * w * full
      curl += 0.15 * w * full
      spread += 0.30 * w * full
      raise += 0.26 * w * full
      cup -= 0.22 * w * full
      sail += 0.35 * w * full
      bank -= near * 0.10 * w * show
    }

    // Uncurls out of the ball nose first and overshoots like a leaping carp.
    mutating func emerge(_ t: Float, _ land: Float) {
      let a = t - land
      let shut = 1 - smooth(a, -4, 20)
      dip -= 1.05 * (1 - smooth(a, -16, 16)) - 0.42 * pulse(a, 2, 15, 18, 36)
      shift.y += 0.34 * (1 - smooth(a, -18, 14)) - 0.09 * pulse(a, 8, 18, 21, 40)
      bank += near * 2 * .pi * (1 - smooth(a, -24, 15))
      fold += SIMD2(repeating: 0.95 * shut)
      spread -= 0.55 * shut
      raise -= 0.30 * shut
      sail -= 0.6 * shut
      flap += SIMD2(repeating: 0.55 * pulse(a, 6, 17, 21, 38))
      open += SIMD2(repeating: 0.6 * pulse(a, 6, 17, 24, 42))
      spread += 0.30 * pulse(a, 10, 24, 28, 48)
      stroke(a - 2, near, 1.2, pace: 0.8)
      gulp(a - 24, 1)
    }

    enum Blow { case horn, jab, lips, lash, thrash, fall, drill }
    mutating func strike(_ b: BattleBeat, _ blow: Blow, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let quick = blow == .jab || blow == .lips || b.move == .headbutt || b.move == .facade || b.move == .quickAttack
      let drive: Float = quick || blow == .lash || blow == .thrash ? 5 : 4
      let c = b.missed ? 0 : b.contact ?? 0
      let hit = b.missed ? 0 : smooth(c, 0, drive)
      let ready = w * (1 - hit)
      let set = quick ? smooth(t, 6, 36) : smooth(t, 16, 72)
      let go = quick ? smooth(t, 42, 70) : smooth(t, 92, 148)
      let wind = set * (1 - go) * ready, creep = go * ready
      let after = h - drive
      let hold: Float = blow == .lips ? 13 : blow == .jab ? 15 : 3
      let stay = hit * (1 - smooth(after, hold, hold + 23))
      own = max(own, w)

      if blow == .lash || blow == .thrash {
        // Swims a turn past and leaves the whole tail behind to arrive.
        let turnTo: Float = 2 * .pi
        let cock = max(wind, creep)
        facing += near * (0.85 * creep - 0.55 * wind)
        facing += near * (hit * (.pi - 0.15) + (turnTo - .pi + 0.15) * hit * smooth(after, 2, 27))
        if hit >= 1 && after >= 27 { facing -= near * turnTo }
        wag += near * (0.62 * wind + 0.45 * creep)
        shift.z += -0.16 * wind + 0.46 * creep
        shift.y += 0.10 * cock
        spread -= 0.35 * cock
        curl -= 0.05 * hit * pulse(after, -4, 1, 5, 20)
        raise += 0.35 * hit * pulse(after, -3, 1, 6, 22)
        swat = SIMD4(near * 0.02, 0.76, 1.98, hit * (1 - smooth(after, 1, 15)))
        shift.z += 0.34 * hit * pulse(after, 0, 11, 13, 28)
        shift.y += 0.10 * hit * pulse(after, 0, 9, 13, 28)
        bank -= near * 0.42 * hit * pulse(after, -3, 1, 6, 24)
        fold += SIMD2(repeating: 0.55 * cock + 0.3 * stay)
        gape += 0.6 * stay
        stroke(t - (quick ? 30 : 88), -near, 0.8 * ready, pace: 0.8)
        if blow == .thrash {
          // Flail: no aim about it, everything goes at once.
          let mad = pulse(t, 60, 96, 400, 401) * ready
          wag += 0.55 * sin(t * 0.52) * mad
          yaw -= 0.42 * sin(t * 0.52 - 0.5) * mad
          bank += 0.40 * sin(t * 0.26) * mad
          shift.y += 0.07 * abs(sin(t * 0.26)) * mad
          flap += SIMD2(sin(t * 0.52), -sin(t * 0.52)) * 0.7 * mad
          gape += 0.5 * mad
          for k in 0..<3 {
            let g = after - 1 - 5 * Float(k)
            wag += (k & 1 == 0 ? 1 : -1) * near * 0.8 * hit * pulse(g, 0, 2, 3, 6)
          }
        }
        return
      }

      // A fish starts from a C: head and tail thrown to the same side, then
      // the tail root goes across and she is already moving.
      let coil = max(wind, 0.55 * creep), aimed = min(1, creep + stay)
      wag += near * 0.72 * coil
      yaw += near * 0.38 * coil
      facing -= near * 0.30 * wind
      shift.z += -0.30 * wind + 0.10 * creep
      shift.y += 0.06 * wind + 0.03 * creep
      dip += -0.16 * wind
      fold += SIMD2(repeating: -0.30 * wind + 0.75 * aimed)
      flap += SIMD2(repeating: 0.30 * wind)
      open += SIMD2(repeating: 0.40 * wind - 0.3 * aimed)
      sail += 0.25 * wind - 0.55 * aimed
      spread -= 0.34 * aimed - 0.14 * wind
      wag -= near * 0.62 * hit * pulse(after, -5, -2, -1, 5)
      stroke(t - (quick ? 34 : 86), near, 0.8 * ready, pace: 0.7)
      stroke(t - (quick ? 58 : 118), -near, 0.9 * ready, pace: 0.7)

      kiss = blow == .lips
      if kiss {
        dip += 0.10 * aimed
        gape += 0.95 * creep + 0.9 * hit * (1 - smooth(after, -2, 0))
        aim = SIMD4(0, 0.74, 2.12, hit * (1 - smooth(after, hold, hold + 20)))
        // Takes hold and worries it.
        for k in 0..<3 {
          let g = after - 1 - 4.2 * Float(k)
          gape += 0.55 * hit * pulse(g, 0, 1.6, 2, 4)
          roll += (k & 1 == 0 ? 1 : -1) * near * 0.26 * hit * pulse(g, 0, 1.8, 2.2, 4.4)
          wag -= (k & 1 == 0 ? 1 : -1) * near * 0.36 * hit * pulse(g, 0, 1.8, 2.2, 4.6)
        }
      } else {
        // The horn stands up from her brow, so the brow goes down.
        let level = aimed
        dip += 0.66 * level
        pitch += 0.20 * level
        tuck += 0.34 * level              // and the tail stays behind her
        aim = SIMD4(0, 0.80, 2.13, hit * (1 - smooth(after, hold, hold + 20)))
        if blow == .jab {
          // In and out three times on the one breath.
          for k in 1..<3 {
            let g = after - 5.2 * Float(k)
            aim.z -= 0.30 * hit * pulse(g, -3.6, -1.6, -1.4, 0.6)
            aim.y += (k == 1 ? 0.10 : -0.07) * hit * pulse(g, -2.6, 0, 3, 7)
            wag += (k == 1 ? 1 : -1) * near * 0.40 * hit * pulse(g, -3.6, -1, 0, 4)
          }
        } else if blow == .drill {
          bank += near * (0.0011 * pow(max(0, min(t, 230) - 92), 2) * 0.10 * ready)
          bank += near * 4 * .pi * hit * smooth(after, 0, hold + 16)
          aim.z += 0.05 * hit * smooth(after, 0, 5)
        } else {
          pitch -= 0.34 * hit * pulse(after, 0, 5, 7, 18)    // and hooks it upward
          aim.y += 0.09 * hit * pulse(after, 0, 5, 9, 22)
        }
        if blow == .fall {
          // Up the falls, over the lip, and down on it.
          let climb = smooth(t, 56, 126) * ready, over = smooth(t, 128, 172) * ready
          dip += -1.55 * climb * (1 - over) + 0.18 * over
          shift.y += 0.72 * climb
          shift.z -= 0.36 * climb
          for (k, at) in [Float(58), 74, 90, 106].enumerated() {
            stroke(t - at, k & 1 == 0 ? near : -near, 0.9 * ready, pace: 0.62)
          }
          dip += 0.34 * hit * (1 - smooth(after, 1, 14))
          shift.y += 0.42 * hit * (1 - smooth(after, 0, 22))
        }
      }
      // Checked dead: the veils go on past her, then she backs water.
      let back = hit * pulse(after, hold, hold + 9, hold + 12, hold + 30)
      shift.y += 0.10 * back
      dip -= 0.26 * back
      flap += SIMD2(repeating: 0.62 * back)
      fold -= SIMD2(repeating: 0.50 * back)
      open += SIMD2(repeating: 0.6 * back)
      spread += 0.34 * back
      cup += 0.3 * back
      stroke(after - hold - 8, near, 0.8 * hit, pace: 0.8)

      if b.missed {
        // Through the place it was, and round in a banked turn.
        let a = b.age, gone = pulse(a, 62, 84, 92, 136)
        shift.z += 0.62 * gone
        shift.y += 0.12 * pulse(a, 78, 96, 104, 138)
        dip += 0.52 * pulse(a, 58, 74, 84, 104) - 0.24 * pulse(a, 88, 102, 110, 138)
        bank += near * 0.78 * pulse(a, 80, 98, 106, 136)
        facing += near * 0.36 * pulse(a, 84, 102, 110, 140)
        fold += SIMD2(repeating: 0.6 * pulse(a, 60, 74, 82, 96))
        flap += SIMD2(near > 0 ? 0.75 : -0.1, near > 0 ? -0.1 : 0.75) * pulse(a, 82, 96, 108, 136)
        open += SIMD2(repeating: 0.5 * pulse(a, 82, 96, 108, 136))
        stroke(a - 86, -near, 1.1, pace: 0.8)
      }
    }

    // Fills up, plants herself on both fins and lets it go. The water
    // leaves from the lips, whatever the recoil does to the rest of her.
    mutating func jet(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 3, 13))
      let sip = pulse(t, 3, 30, 40, 52) * hold, pour = smooth(t, 43, 54) * hold
      let last = pulse(h, 0, 3, 6, 16) * w
      let on = smooth(t, 14, 46) * w * (1 - smooth(h, 8, 28))
      own = max(own, on)
      kiss = true
      aim = SIMD4(0, 0.452 + 0.05 * sip, 0.640 - 0.10 * sip - 0.035 * last, on)
      gulp(t - 6, w)
      gape += -0.40 * sip + 0.85 * pour + 0.15 * last
      pout += 0.5 * sip + 1.0 * pour
      dip += -0.26 * sip + 0.06 * pour - 0.10 * last
      bank += near * 0.05 * sip
      flap += SIMD2(repeating: 0.62 * sip - 0.30 * pour + 0.4 * last)
      fold += SIMD2(repeating: 0.10 * sip - 0.46 * pour)
      feather += SIMD2(repeating: 0.40 * sip - 0.75 * pour)
      open += SIMD2(repeating: 0.3 * sip + 0.75 * pour)
      sail += 0.4 * sip + 0.35 * pour
      spread += 0.20 * sip + 0.24 * pour
      curl += 0.06 * sip - 0.05 * pour
      raise += 0.16 * pour
      // Paddling against it, alternate sides, quicker as it goes on.
      if t > 46 && h < 4 {
        for k in 0..<10 {
          let a = t - 48 - 19 * Float(k)
          let beat = pour * pulse(a, 0, 7, 9, 19)
          flap[k & 1] -= 0.30 * beat
          fold[k & 1] += 0.26 * beat
          wag += (k & 1 == 0 ? 1 : -1) * 0.27 * beat
          bank += (k & 1 == 0 ? 1 : -1) * 0.035 * beat
        }
      }
      shift.y += 0.10 * pulse(h, 12, 21, 24, 38) * w
      stroke(h - 6, -near, w, pace: 0.8)
      gulp(h - 16, w)
    }

    // Weather and high water are danced up: a pirouette with the veils
    // thrown out by it, held at the top, and let fall.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = (b.status ? 1 - smooth(t, 150, 205) : 1 - smooth(h, 0, 8)) * w
      let low = pulse(t, 2, 26, 32, 50) * hold, up = smooth(t, 34, 80) * hold
      let whirl = pulse(t, 38, 58, 94, 126) * hold
      let crash = b.status ? 0 : pulse(h, 0, 5, 9, 28) * w
      own = max(own, w)
      facing += near * 2 * .pi * (t < 130 && b.contact == nil ? smooth(t, 34, 112) : 0) - near * 0.35 * low
      shift.y += -0.12 * low + 0.40 * up + 0.05 * pulse(t, 96, 118, 124, 150) * hold
      dip += 0.20 * low - 0.34 * up
      bank -= near * 0.22 * whirl
      wag -= near * 0.30 * low
      raise += 0.55 * whirl + 0.22 * up
      spread += 0.36 * whirl + 0.18 * up - 0.3 * low
      curl += 0.13 * up
      sail += 0.5 * up
      flap += SIMD2(repeating: -0.35 * low + 0.62 * up)
      open += SIMD2(repeating: 0.6 * up)
      fold += SIMD2(repeating: 0.4 * low - 0.15 * up)
      gape += 0.75 * pulse(t, 104, 116, 136, 150) * hold
      for k in 0..<4 { scull(t - 116 - 36 * Float(k), 0.6 * hold, first: k & 1) }
      for k in 0..<3 { stroke(t - 118 - 46 * Float(k), k & 1 == 0 ? 1 : -1, 0.5 * hold) }
      if crash > 0 {
        dip += 0.62 * crash
        shift.z += 0.30 * crash
        shift.y -= 0.10 * crash
        flap -= SIMD2(repeating: 0.95 * crash)
        fold += SIMD2(repeating: 0.3 * crash)
        curl += 0.10 * crash
        gape += 0.5 * crash
      }
      stroke(h - 12, near, w, pace: 0.9)
    }

    // The head keeps perfectly still and only the veils move, drawn slowly
    // from side to side by the root like a curtain.
    mutating func entrance(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let end: Float = b.status ? 158 : 214
      let on = pulse(t, 8, 48, end, end + 42) * (b.status ? 1 : 1 - smooth(h, 4, 26)) * w
      let a = (t - 30) * 0.062
      own = max(own, on)
      kiss = false
      aim = SIMD4(0, 1.13, b.targetsSelf ? 0.55 : 0.66, 0.92 * on)
      dip += (b.targetsSelf ? 0.24 : 0.10) * on
      wag += 0.42 * sin(a) * on
      tuck -= 0.12 * on
      curl += 0.09 * on
      raise += 0.30 * on + 0.10 * cos(a) * on
      spread += 0.28 * on
      cup += 0.28 * sin(a - 1.1) * on
      sail += 0.45 * on
      flap += SIMD2(0.30 + 0.22 * sin(a - 0.5), 0.30 - 0.22 * sin(a - 0.5)) * on
      open += SIMD2(repeating: 0.5 * on)
      let send = b.status ? pulse(t, end - 34, end - 24, end - 18, end - 4) * w : pulse(h, 0, 4, 9, 24) * w
      dip += 0.34 * send
      aim.z += 0.20 * send
      gape += 0.6 * send
      flap -= SIMD2(repeating: 0.7 * send)
      spread += 0.2 * send
      stroke(b.status ? t - end + 26 : h - 2, near, 0.8 * w, pace: 0.8)
    }

    // Puts everything up at once, and either scolds or looks down her nose.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let cry = b.move != .leer && b.move != .block && b.move != .taunt
      let draw = pulse(t, 4, 38, 50, 68) * w, out = pulse(t, 56, 74, 150, 196) * w
      own = max(own, w)
      shift.z += -0.20 * draw + 0.26 * out
      shift.y += -0.04 * draw + 0.10 * out
      dip += -0.18 * draw + 0.10 * out
      wag += near * 0.40 * draw
      sail += -0.4 * draw + 0.6 * out
      spread += -0.25 * draw + 0.34 * out
      raise += 0.34 * out
      curl += 0.13 * out
      flap += SIMD2(repeating: 0.30 * draw + 0.42 * out)
      fold += SIMD2(repeating: -0.12 * draw - 0.30 * out)
      open += SIMD2(repeating: 0.8 * out)
      if cry {
        let gap: Float = b.move == .growl || b.move == .roar || b.move == .howl ? 34 : 17
        let k = max(0, t - 62).truncatingRemainder(dividingBy: gap)
        let bark = t > 62 ? pulse(k, 0, 3, 6, gap - 2) * out : 0
        gape += 0.30 * out + 0.85 * bark
        pout += 0.8 * bark
        pitch -= 0.13 * bark
        shift.z += 0.07 * bark
        flap -= SIMD2(repeating: 0.34 * bark)
        wag += 0.16 * sin(t * 1.15) * out
        yaw += 0.03 * sin(t * 1.9) * out
      } else {
        // Drifts across side on, the one eye fixed, and flicks her tail.
        let slide = pulse(t, 72, 104, 130, 164) * w
        facing -= near * 0.78 * slide
        yaw += near * 0.30 * slide
        bank += near * 0.12 * slide
        shift.x += near * 0.10 * slide
        pitch -= 0.12 * slide
        stroke(t - 70, near, 0.8 * w)
        stroke(t - 116, -near, 1.1 * w, pace: 0.6)
        stroke(t - 134, near, 0.9 * w, pace: 0.6)
      }
    }

    mutating func guarded(_ b: BattleBeat, sleep: Bool, _ w: Float) {
      let t = b.age
      let end: Float = sleep ? 162 : 150
      own = max(own, w * pulse(t, 0, 20, end + 20, end + 45))
      if sleep {
        // Goes down like a leaf until the veils lie on the ground, and
        // breathes there with her fins shut.
        let down = pulse(t, 14, 80, end, end + 40) * w
        facing += near * 0.55 * down
        shift.y -= 0.22 * down
        shift.x += near * 0.05 * sin(t * 0.09) * pulse(t, 14, 34, 60, 84) * w
        bank += near * 0.16 * sin(t * 0.09 + 0.4) * pulse(t, 14, 34, 60, 84) * w - near * 0.16 * down
        dip += 0.13 * down
        limp += 0.50 * down
        fold += SIMD2(repeating: 0.70 * down)
        flap -= SIMD2(repeating: 0.35 * down)
        open -= SIMD2(repeating: 0.4 * down)
        sail -= 0.75 * down
        spread += 0.10 * down
        let breath = pulse(t, 84, 102, 106, 124) + pulse(t, 122, 142, 146, 164)
        shift.y += 0.022 * breath * down
        gape += -0.25 * down + 0.42 * breath * down
        sail += 0.14 * breath * down
        flap += SIMD2(repeating: 0.10 * breath * down)
        stroke(t - end, near, 1.0 * w)
        scull(t - end - 12, w)
      } else {
        // Turns her back a little and puts the tail up in front of it, a
        // great open fan with her behind.
        let up = pulse(t, 6, 32, end, end + 34) * w, ping = t - 88
        let struck = pulse(ping, 0, 3, 6, 22) * w
        facing += near * 2.45 * up
        shift.z -= 0.28 * up
        shift.y += 0.10 * up
        dip += 0.30 * up
        curl += 0.17 * up
        raise += 0.62 * up
        spread += 0.42 * up
        cup -= 0.24 * up
        sail += 0.6 * up
        fold += SIMD2(repeating: 0.30 * up)
        yaw -= near * 0.36 * up                    // still looking back at you
        curl += 0.06 * struck
        cup += 0.5 * struck
        shift.z -= 0.14 * pulse(ping, 0, 4, 6, 26) * w
        wag += 0.35 * ring(ping, 34, 0.6) * w
        for k in 0..<3 { scull(t - 34 - 42 * Float(k), 0.6 * up, first: k & 1) }
        stroke(t - end - 6, -near, 0.9 * w, pace: 0.8)
      }
    }

    // Hops right up, tips flat and comes down on her stomach.
    mutating func pound(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact, blow: Float = 4
      let up = smooth(t, 14, 66) * w * (1 - smooth(h, 0, blow))
      let thud = pulse(h, blow - 1, blow, blow + 2, blow + 13) * w
      let hop = pulse(h, blow + 4, blow + 12, blow + 15, 38) * w
      own = max(own, w)
      shift.y += 0.62 * up - 0.42 * thud + 0.16 * hop - 0.10 * pulse(t, 2, 14, 18, 34) * w
      dip += -0.52 * up * (1 - smooth(t, 60, 120)) - 0.16 * thud + 0.12 * hop
      wag += 0.18 * ring(t - 40, 150, 0.3) * up
      flap += SIMD2(repeating: 0.85 * up + 0.70 * thud - 0.5 * hop)
      open += SIMD2(repeating: 0.8 * up + 0.4 * thud)
      raise += 0.45 * up + 0.35 * thud
      spread += 0.30 * up + 0.35 * thud
      curl += 0.10 * up
      gape += 0.95 * thud + 0.3 * up
      sail += 0.5 * up
      for k in 0..<5 { scull(t - 66 - 34 * Float(k), 0.55 * up, first: k & 1) }
      stroke(h - blow - 8, near, w, pace: 0.8)
    }

    // Dive follows the shared path under the floor and comes back horn first.
    mutating func submerge(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      float = 1
      sink = t > 20 && h < 30
      let over = pulse(t, 18, 42, 236, 256) * w * (1 - smooth(h, 0, 3))
      let burst = smooth(h, 0, 6) * (1 - smooth(h, 14, 32)) * w
      dip += 1.10 * over - 0.50 * burst - 0.35 * pulse(t, 2, 14, 18, 30) * w
      fold += SIMD2(repeating: 0.85 * max(over, burst))
      spread -= 0.4 * max(over, burst)
      sail -= 0.6 * max(over, burst)
      bank += near * 2 * .pi * (h > 0 && h < 26 ? smooth(h, 0, 26) : 0)
      for k in 0..<6 { stroke(t - 18 - 38 * Float(k), k & 1 == 0 ? 1 : -1, 0.9 * max(over, pulse(t, 8, 20, 30, 50) * w), pace: 0.7) }
      flap += SIMD2(repeating: 0.7 * pulse(h, 12, 20, 24, 38) * w)
      open += SIMD2(repeating: 0.6 * pulse(h, 12, 20, 24, 38) * w)
      stroke(h - 14, near, w, pace: 0.8)
    }

    mutating func suffer(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // One flick sideways, flat as a plate, with the veils left behind.
        let duck = pulse(t, 46, 62, 84, 126)
        bank -= near * 0.85 * duck
        facing += near * 0.42 * duck
        shift += V(near * 0.18, 0.13, -0.10) * duck
        fold += SIMD2(repeating: 0.5 * duck)
        stroke(t - 45, near, 1.5, pace: 0.6)
        stroke(t - 90, -near, 0.8)
        scull(t - 98, 1)
        own = max(own, 0.6 * duck)
        return
      }
      let guardUp = smooth(b.performanceAge, 60, 96) * w * (1 - smooth(h, 0, 3))
      let press = b.pressure * w * (1 - smooth(h, 0, 4))
      shift.z -= 0.10 * guardUp + 0.17 * press
      dip -= 0.10 * guardUp + 0.16 * press
      wag -= near * 0.26 * guardUp
      facing -= near * 0.14 * guardUp
      sail += 0.5 * guardUp
      fold += SIMD2(repeating: -0.22 * guardUp - 0.2 * press)
      flap += SIMD2(repeating: 0.20 * guardUp + 0.3 * press)
      open += SIMD2(repeating: 0.4 * guardUp + 0.4 * press)
      gape -= 0.35 * guardUp
      if press > 0.05 {
        wag += 0.24 * press * sin(t * 0.55)
        yaw -= 0.08 * press * sin(t * 0.55 - 0.6)
      }
      guard h >= 0 else { return }

      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      // Struck on the nose with nothing under her: tipped up and over
      // backwards, a bent fish, and the veils wrap round past her.
      let a = h - late
      let jolt = pulse(a, 0, 3, 5, 15), reel = pulse(a, 3, 11, 14, 31)
      let calm: Float = b.knockout ? 1 - smooth(a, 12, 28) : 1
      shift += V(-near * 0.12, 0.13, -0.32) * reel * calm
      dip -= (0.42 * jolt + 0.50 * reel) * calm
      facing += near * (0.34 * jolt + 0.42 * reel) * calm
      bank -= near * 0.55 * reel * calm
      yaw += near * 0.42 * jolt
      wag += near * (0.60 * jolt - 0.45 * pulse(a, 8, 16, 18, 30)) * calm
      gape += 1.0 * pulse(a, 0, 2, 9, 20)
      flap += SIMD2(near > 0 ? 0.95 : 0.55, near > 0 ? 0.55 : 0.95) * pulse(a, 1, 5, 13, 30)
      fold -= SIMD2(repeating: 0.45 * pulse(a, 1, 5, 13, 30))
      open += SIMD2(repeating: 0.6 * pulse(a, 1, 5, 14, 30))
      sail -= 0.8 * jolt
      if b.knockout { faint(a) } else {
        stroke(a - 14, -near, 1.2, pace: 0.7)
        scull(a - 12, 1)
      }
    }

    // Out of water. She goes over on her side, drops, slaps the ground
    // with both ends, hops off it, once more hardly at all, and lies there
    // with the veils settling over her.
    mutating func faint(_ h: Float) {
      own = max(own, smooth(h, 4, 20))
      let over = smooth(h, 5, 22), fall = smooth(h, 8, 27)
      let down = fall * fall
      // Down with her back to the camera and one eye to the sky.
      bank += (-near * (.pi / 2 - 0.16) - bank) * over
      dip += (0.03 - dip) * over
      facing -= near * 0.30 * over
      yaw += (0 - yaw) * over
      wag += (0 - wag) * over
      shift += (V(near * 0.05, -0.75, -0.10) - shift) * down
      // On her side a bend of the spine lifts nose and tail off the ground.
      let bow = pulse(h, 26, 31, 32, 37) + 0.45 * pulse(h, 40, 43, 44, 49)
      yaw += near * 0.42 * bow
      wag -= near * 0.66 * bow
      let hop = 0.20 * arc(h, 31, 41) + 0.06 * arc(h, 44, 50)
      shift.y += (0.34 + hop) * smooth(hop, 0, 0.03) * down
      facing -= near * 0.24 * smooth(h, 31, 41) * over
      limp += (0.95 - limp) * smooth(h, 10, 28)
      spread += (-0.10 - spread) * over
      raise += (0 - raise) * over
      curl += (0 - curl) * over
      cup += (0 - cup) * over
      sail += (-0.35 - sail) * smooth(h, 24, 44)
      flap += (SIMD2(repeating: 0) - flap) * over
      fold += (SIMD2(repeating: 0.45) - fold) * over
      open += (SIMD2(repeating: -0.1) - open) * over
      gape += (-0.10 - gape) * smooth(h, 20, 38)
      gape += 0.9 * pulse(h, 28, 32, 35, 42) + 0.5 * pulse(h, 47, 51, 53, 60)
    }

    // Leaps clear of the water with a roll in it, goes back in nose first
    // and comes round with the tail up like a peacock.
    mutating func triumph(_ t: Float) {
      let load = pulse(t, 0, 9, 12, 20), show = pulse(t, 46, 60, 74, 91)
      let air = arc(t, 12, 48)
      shift.y += -0.11 * load + 0.52 * air
      shift.z += 0.10 * air
      dip += 0.22 * load - 0.95 * pulse(t, 11, 18, 22, 34) + 0.72 * pulse(t, 28, 38, 41, 52)
      bank += near * 2 * .pi * (t < 46 ? smooth(t, 14, 44) : 0)
      wag += near * 0.55 * load
      fold += SIMD2(repeating: 0.7 * pulse(t, 10, 17, 32, 42) - 0.25 * show)
      spread += -0.35 * pulse(t, 10, 17, 32, 42) + 0.40 * show
      flap += SIMD2(repeating: 0.55 * show)
      open += SIMD2(repeating: 0.7 * show)
      curl += 0.17 * show
      raise += 0.42 * show
      cup -= 0.22 * show
      sail += 0.6 * show
      facing += near * 0.62 * show
      yaw -= near * 0.20 * show
      pitch -= 0.12 * show
      for k in 0..<2 {
        gulp(t - 54 - 15 * Float(k), 1)
        wag += (k == 0 ? 1 : -1) * 0.22 * pulse(t - 58 - 9 * Float(k), 0, 4, 5, 10)
      }
      stroke(t - 13, -near, 1.1, pace: 0.6)
      stroke(t - 45, near, 0.7, pace: 0.8)
    }
  }

  private static func perform(_ e: inout Swimmer, _ b: BattleBeat, _ w: Float) {
    switch b.move {
    case .dive where !b.missed: e.submerge(b, w)
    case .waterfall, .fly, .skyAttack: e.strike(b, b.missed ? .horn : .fall, w)
    case .flail, .outrage, .bide: e.strike(b, b.missed ? .horn : .thrash, w)
    case .facade, .strength, .rapidSpin, .rollout, .counter, .pound, .cut, .scratch, .falseSwipe, .leafBlade,
         .karateChop, .knockOff, .steelWing, .wingAttack, .brickBreak, .rockSmash, .vitalThrow, .lowKick, .fakeOut:
      e.strike(b, b.missed ? .horn : .lash, w)
    case .peck, .poisonSting, .doubleKick, .furyCutter, .armThrust: e.strike(b, .jab, w)
    case .skyUppercut, .focusPunch, .dragonClaw: e.strike(b, b.missed ? .horn : .drill, w)
    case .bite, .astonish, .pursuit: e.strike(b, .lips, w)
    case .surf, .muddyWater, .waterSpout, .rainDance, .sunnyDay, .hail, .sandstorm, .twister, .gust,
         .dragonDance, .swordsDance, .bulkUp, .focusEnergy, .cosmicPower, .thunder, .thunderbolt, .thunderShock,
         .shockWave, .rockSlide, .rockTomb, .rockThrow, .sheerCold, .blizzard, .swift, .magicalLeaf, .mudSport,
         .airCutter, .frenzyPlant:
      e.summon(b, w)
    case .psychic, .futureSight, .confusion, .confuseRay, .hypnosis, .thunderWave, .yawn, .absorb, .megaDrain,
         .gigaDrain, .calmMind, .meditate, .amnesia, .attract, .shadowBall, .curse, .toxic, .flash, .healBell,
         .refresh, .skillSwap, .painSplit:
      e.entrance(b, w)
    case .leer, .growl, .roar, .screech, .supersonic, .howl, .block, .taunt, .sonicBoom, .sandAttack, .stringShot:
      e.menace(b, w)
    case .rest, .recover: e.guarded(b, sleep: true, w)
    case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute: e.guarded(b, sleep: false, w)
    case .earthquake, .magnitude, .stomp, .bodySlam:
      if b.ranged { e.pound(b, w) } else { e.strike(b, b.missed ? .horn : .fall, w) }
    default:
      if b.ranged { e.jet(b, w) } else { e.strike(b, .horn, w) }
    }
  }

  // How long the shared code keeps a beat after it has landed.
  private static func span(_ b: BattleBeat) -> Float {
    if b.move == .absorb { return 135 }
    if b.knockout { return 90 }
    switch b.move {
    case .rockTomb: return 56
    case .rockThrow: return 44
    case .painSplit: return 60
    case .magicalLeaf: return BattleBeat.shineSpan
    default: return 38
    }
  }

  // The whole performance a few ticks ago, for things that trail behind it.
  private static func pose(_ event: Encounter, _ side: Float, ago: Int) -> (Swimmer, Pose, Float) {
    let hero = side > 0, back = Float(ago)
    var beat = event.inBattle ? event.shot : nil
    if ago > 0, let b = beat {
      // The beat is taken away all at once, so the past catches up with the
      // present before it goes.
      var back = back
      if b.contact != nil {
        let span = Self.span(b)
        back *= 1 - smooth(b.impact, span - 15, span - 1)
      }
      if b.age < back { beat = nil } else {
        beat!.age -= back
        if let c = b.contact { beat!.contact = c < back ? nil : c - back }
      }
    }
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? max(0, (finish?.cheer ?? 0) - back) : 0
    var s = Swimmer(-side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 6, 74, 92)
    var recall: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let attack = b.side == side
      let end: Float = b.status ? b.statusDuration
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : b.move == .absorb ? 426 : 264
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end - 1)
      if attack || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 22) * w * (1 - smooth(b.impact, 21, 37)))
        busy = max(busy, smooth(b.impact, 0, 4) * (1 - smooth(b.impact, 21, 37)))
      }
      if attack {
        perform(&s, b, w)
        if b.knockout && cheer == 0 {
          let t = (b.impact - (b.move == .absorb ? 80 : 38)) * 1.55
          s.triumph(t)
          busy = max(busy, pulse(t, 0, 4, 78, 92))
        }
      } else if !b.targetsSelf {
        s.suffer(b, w)
        if b.knockout {
          busy = max(busy, smooth(b.impact, 0, 4))
          recall = smooth(b.impact, 33, 42)
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32) - back
      if t >= -back && t < 76 {
        s.emerge(max(0, t), hero ? 27 : 25)
        busy = 1 - smooth(t, 50, 75)
      }
    }
    if let b = beat, b.contact != nil, !b.knockout {
      s.settle(1 - smooth(b.impact, Self.span(b) - 13, Self.span(b) - 1))
    }
    if cheer > 0 {
      s.triumph(cheer)
      // MoveFinish leans and springs a standing partner. She has no feet.
      let jump = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - jump)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      s.dip -= 0.12 * proud
      s.sail += 0.5 * proud
      s.curl += 0.10 * proud
      s.raise += 0.25 * proud
      s.spread += 0.2 * proud
    }
    s.idle(event.tick - ago + 780, 1 - busy)
    return (s, stage, recall)
  }

  // Where the barrel is, before anything is hung on it.
  private struct Seat { var p: V, q: Q, brow: Q, root: Q, tail: V }
  private static func seat(_ s: Swimmer, _ joints: [RescueJoint]) -> Seat {
    let q = Q(angle: s.facing, axis: y) * Q(angle: s.dip, axis: x) * Q(angle: s.bank, axis: z)
    let brow = Q(angle: 0.55 * tanh(s.yaw / 0.55), axis: y) * Q(angle: 0.45 * tanh(s.pitch / 0.45), axis: x)
      * Q(angle: 0.4 * tanh(s.roll / 0.4), axis: z)
    let root = Q(angle: 0.85 * tanh(s.wag / 0.85), axis: y) * Q(angle: -0.6 * tanh(s.tuck / 0.6), axis: x)
    // The middle of her stays put when she turns, not the joint.
    var p = middle + s.shift + y * hover
    if s.aim.w > 0 {
      let neck = joints[head].pivot, tip = s.kiss ? mouth : horn
      let now = p + q.act(neck - middle + brow.act(tip - neck))
      p += (V(s.aim.x, s.aim.y, s.aim.z) - now) * min(1, s.aim.w)
    }
    p.y += s.sink ? 0 : clearance(p, q, brow, joints)
    return Seat(p: p, q: q, brow: brow, root: root, tail: p + q.act(joints[train].pivot - middle))
  }

  // How far to lift her so the lowest point of an egg, or of the horn, just
  // clears the turf.
  private static func clearance(_ p: V, _ q: Q, _ brow: Q, _ joints: [RescueJoint]) -> Float {
    let e = V(q.act(x).y, q.act(y).y, q.act(z).y) * barrel
    let low = min(p.y - length(e), p.y + q.act(joints[head].pivot - middle + brow.act(horn - joints[head].pivot)).y)
    let need = 0.008 - low
    return 0.5 * (need + sqrt(need * need + 0.0003))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 118, joints.count == 36, joints[0].name == "Body", joints[wing[1]].name == "RWing0",
      joints[train].name == "Train0", joints[lobe[0]].name == "LLobe0", joints[35].name == "RLobeAft"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let side: Float = event.ally.species == species ? 1 : -1
    let past = ago.map { pose(event, side, ago: $0) }
    let (s, stage, recall) = past[0]
    var seats = past.map { seat($0.0, joints) }

    // Own footwork: undo as much of the shared stage pose as asked for.
    func travel(_ p: Pose) -> V {
      let size = max(0.1, p.scale), along = V2(0.8, -0.6) * -s.near
      return V(dot(p.position, V2(along.y, -along.x)), 0, dot(p.position, along)) / size
    }
    let lift = stage.lift / max(0.1, stage.scale) * (1 - max(recall, s.float))
    let heading = Q(angle: -stage.yaw * s.own, axis: y), upright = Q(angle: -stage.tilt, axis: x)
    var ground = M(upright * heading)
    ground.columns.3 = SIMD4(upright.act(-heading.act(travel(stage) * s.own) - y * lift), 1)
    let paths = past.map { travel($0.1) * (1 - $0.0.own) }

    // What the tail root did between one link's news and the next one's.
    var turns = [Q](), flows = [V]()
    for k in 0..<5 {
      let a = seats[k].q * seats[k].root, b = seats[k + 1].q * seats[k + 1].root
      turns.append(a.inverse * b)
      let gone = seats[k].tail - seats[k + 1].tail + paths[k] - paths[k + 1]
      flows.append(a.inverse.act(gone) * min(1, 0.30 / max(0.0001, length(gone))))
    }

    func assemble(_ seat: Seat) -> [M] {
      var part = [M](repeating: matrix_identity_float4x4, count: 36)
      var base = M(seat.q)
      base.columns.3 = SIMD4(seat.p - seat.q.act(middle), 1)
      part[0] = base
      func hinge(_ parent: Int, _ j: Int, _ q: Q, slide: V = .zero) {
        let p = joints[j].pivot
        var a = M(q)
        a.columns.3 = SIMD4(p + slide - q.act(p), 1)
        part[j] = part[parent] * a
      }
      let floor: Float = 0.012
      // A soft link: hangs by `limp`, and lies along the ground if its end
      // would go under it.
      func soft(_ parent: Int, _ j: Int, _ q: Q, to end: V, limp: Float) {
        hinge(parent, j, q)
        guard !s.sink || limp > 0 else { return }
        let p = part[j] * SIMD4(joints[j].pivot, 1), e = part[j] * SIMD4(end, 1)
        let from = V(p.x, p.y, p.z), was = V(e.x, e.y, e.z) - from, size = length(was)
        guard size > 1e-4 else { return }
        var now = was
        if limp > 0 { now = normalize(now / size - (y * 0.42 + seat.q.act(z) * 0.26) * limp) * size }
        let deep = floor - (from.y + now.y)
        if deep > 0, !s.sink {
          var flat = V(now.x, 0, now.z) - seat.q.act(z) * V(1, 0, 1) * min(0.6, 1.4 * deep)
          if length(flat) < 1e-4 { flat = V(0, 0, -1) }
          let rise = max(-0.98 * size, min(0.98 * size, floor - from.y))
          now = normalize(flat) * sqrt(size * size - rise * rise) + y * rise
        }
        let c = cross(was, now), n = length(c)
        guard n > 1e-7 else { return }
        let r = Q(angle: atan2(n, dot(was, now)), axis: c / n)
        var a = M(r)
        a.columns.3 = SIMD4(from - r.act(from), 1)
        part[j] = a * part[j]
      }
      func swept(_ along: V, _ flow: V, _ k: Float, most: Float) -> Q {
        let c = cross(along, -flow) * k, n = length(c)
        return n < 1e-5 ? none : Q(angle: most * tanh(n / most), axis: c / n)
      }

      hinge(0, head, seat.brow)
      hinge(0, hind, seat.root)
      let gape = max(-0.4, min(1.2, s.gape)), pout = max(0, min(1.3, s.pout))
      hinge(head, lipUp, Q(angle: -0.30 * gape, axis: x), slide: V(0, 0.010 * gape, 0.028 * pout))
      hinge(head, lipLow, Q(angle: 0.46 * gape, axis: x), slide: V(0, -0.016 * gape, 0.028 * pout))

      // The sail stands on the back and sways a moment late.
      let sway = 0.35 * (past[2].0.bank - s.bank)
      let stand = tanh(s.sail)
      for j in [sailFore, sailAft] {
        let slow = swept(y, flows[0], 1.5, most: 0.35)
        hinge(j == sailFore ? 0 : hind, j, bent(slow, 1, most: 0.35)
          * Q(angle: (stand > 0 ? 0.16 : 0.62) * stand * (j == sailFore ? 0.8 : 1), axis: x)
          * Q(angle: max(-0.3, min(0.3, sway)), axis: z))
      }

      for i in 0..<2 {
        let a: Float = i == 0 ? 1 : -1, w0 = wing[i], m = V(a, 1, 1)
        // Shoulder now, wrist and tip a few ticks behind.
        for k in 0..<3 {
          let t = past[k].0, share: Float = k == 0 ? 0.80 : 0.42
          let up = 1.15 * tanh(t.flap[i] / 1.15), back = max(-0.55, min(1.25, t.fold[i]))
          let q = Q(angle: a * share * up, axis: z) * Q(angle: a * back * (k == 0 ? 0.85 : 0.16), axis: y)
            * Q(angle: (k == 0 ? 0.55 : 0.20) * t.feather[i], axis: x)
            * bent(swept(V(a, 0, 0), flows[k], 0.55, most: 0.24), 1, most: 0.24)
          soft(k == 0 ? 0 : w0 + k - 1, w0 + k, q, to: (k < 2 ? joints[w0 + k + 1].pivot : wingTip * m), limp: s.limp)
        }
        let fan = 0.34 * tanh(past[1].0.open[i]), late = past[2].0.flap[i] - past[1].0.flap[i]
        for (j, tip, way) in [(w0 + 3, wingFore, Float(-1)), (w0 + 4, wingAft, 1)] {
          soft(w0 + 1, j, Q(angle: a * way * fan, axis: y) * Q(angle: a * 0.45 * tanh(late) + a * 0.06 * way, axis: z),
            to: tip * m, limp: 0.7 * s.limp)
        }
      }

      let rest = none
      for k in 0..<5 {
        let along = k == 0 ? V(0, 0.45, -0.89) : V(0, 0.40, -0.92)
        let t = past[min(k, 4)].0
        let q = bent(k == 0 ? rest : turns[k - 1], 0.78, most: 0.38) * swept(along, flows[k], 0.75, most: 0.22)
          * Q(angle: max(-0.5, min(0.6, (k == 0 ? 0.6 : 1) * t.curl)), axis: x)
        soft(k == 0 ? hind : train + k - 1, train + k, q, to: k < 4 ? joints[train + k + 1].pivot : trainTip, limp: s.limp)
      }
      for i in 0..<2 {
        let a: Float = i == 0 ? 1 : -1, m = V(a, 1, 1)
        soft(train + 2, train + 5 + i, bent(turns[3], 0.45, most: 0.30) * Q(angle: a * 0.55 * tanh(past[2].0.cup), axis: z),
          to: trainHem * m, limp: 0.8 * s.limp)
        let l0 = lobe[i]
        for k in 0..<4 {
          let along = normalize(V(a * 0.72, k < 2 ? 0.05 : -0.35, -0.55)), t = past[k].0
          let out = 0.8 * tanh(t.spread / 0.8), up = 0.95 * tanh(t.raise / 0.95)
          let q = bent(k == 0 ? rest : turns[k - 1], 0.72, most: 0.34) * swept(along, flows[k], 0.75, most: 0.22)
            * Q(angle: -a * out * (k == 0 ? 0.75 : 0.10), axis: y) * Q(angle: a * up * (k == 0 ? 0.55 : 0.26), axis: z)
          soft(k == 0 ? hind : l0 + k - 1, l0 + k, q, to: (k < 3 ? joints[l0 + k + 1].pivot : lobeTip * m), limp: s.limp)
        }
        for (j, tip) in [(l0 + 4, lobeFore), (l0 + 5, lobeAft)] {
          soft(l0 + 1, j, bent(turns[2], 0.40, most: 0.28) * Q(angle: a * 0.16 * tanh(past[3].0.raise), axis: z),
            to: tip * m, limp: 0.8 * s.limp)
        }
      }
      return part
    }

    var part = assemble(seats[0])
    if s.swat.w > 0 {
      let now = part[train + 3] * SIMD4(slap, 1)
      seats[0].p += (V(s.swat.x, s.swat.y, s.swat.z) - V(now.x, now.y, now.z)) * min(1, s.swat.w)
      seats[0].p.y += clearance(seats[0].p, seats[0].q, seats[0].brow, joints)
      part = assemble(seats[0])
    }
    return part.map { ground * $0 }
  }
}
