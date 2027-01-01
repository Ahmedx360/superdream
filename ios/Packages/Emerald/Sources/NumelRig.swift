import simd

// The little crater, not the head, sits over the middle of the stance.
// Author on a level floor, +Z forward. Positive X is the camera-side leg
// until the pose is reflected for the two ends of the clearing.
enum NumelRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias Matrix = simd_float4x4
  private static let right = V(1, 0, 0), up = V(0, 1, 0), forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func flight(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = max(0, min(1, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    var travel = V.zero, shift = V.zero, barrel = V.zero, chest = V.zero
    var neck = V.zero, face = V.zero
    var breath: Float = 0, vent: Float = 0, lag: Float = 0
    var gape: Float = 0, chew: Float = 0, blink: Float = 0
    var ears: Float = 0, flop: Float = 0, flick: Float = 0
    var tuck: Float = 0, split: Float = 0, paw: Float = 0, scrape: Float = 0
    var fold: Float = 0

    // Follow the draw of breath up from the ribs. After two absent-minded
    // chews, nod off, catch the weight with one forefoot and listen back.
    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 476)
      let b = Float(tick % 167)
      let draw = pulse(b, 0, 61, 69, 141)
      let sigh = pulse(b, 68, 83, 87, 122)
      let sleepy = pulse(t, 144, 217, 226, 246) * quiet
      let wake = pulse(t, 224, 245, 249, 281) * quiet
      let turn = pulse(t, 250, 304, 346, 419) * quiet
      let cock = pulse(t, 275, 320, 329, 382) * quiet
      let step = pulse(t, 296, 318, 326, 340) * quiet
      let stamp = pulse(t, 333, 341, 343, 361) * quiet
      let roll = (pulse(t, 13, 105, 117, 197) - turn) * quiet
      let listen = pulse(t, 355, 378, 389, 426) * quiet
      breath = 0.12 + 0.64 * draw - 0.16 * sigh
      vent = 0.12 * draw + 0.52 * sigh
      lag = 0.14 * pulse(b, 32, 78, 91, 153) - 0.4 * wake
      shift = V(0.031 * roll, 0.019 * draw - 0.008, 0.014 * sigh)
      shift.y += -0.035 * sleepy + 0.025 * wake - 0.048 * stamp
      shift.z += -0.036 * cock + 0.029 * stamp
      barrel = V(0.024 * sleepy - 0.019 * draw, -0.043 * roll, -0.037 * roll)
      chest = V(0.046 * sleepy - 0.036 * wake, 0.069 * turn, 0.041 * cock)
      neck = V(0.086 - 0.069 * draw + 0.21 * sleepy - 0.16 * wake, 0.17 * turn, -0.052 * cock)
      face = V(-0.118 + 0.064 * sigh, 0.058, 0.035 * roll)
      face += V(0.26, -0.136, 0.13) * sleepy + V(-0.18, 0.091, -0.083) * wake
      face += V(-0.055, 0.26, -0.22) * cock + V(0.112, -0.36, 0.12) * listen
      face.x += 0.13 * stamp
      chew = (pulse(t, 34, 53, 57, 72) - pulse(t, 77, 89, 92, 111)) * quiet
      gape = 0.26 * abs(chew) + 0.32 * wake
      blink = max(pulse(t, 101, 106, 109, 118), pulse(t, 193, 220, 232, 241)) * quiet
      blink += (pulse(t, 342, 346, 348, 354) + pulse(t, 361, 365, 368, 375)) * quiet
      ears = -0.09 * sigh - 0.47 * sleepy + 0.29 * wake + 0.25 * turn
      flop = 0.47 * pulse(t, 231, 245, 251, 270) * quiet - 0.23 * stamp
      flick = (pulse(t, 121, 126, 127, 140) - 0.54 * pulse(t, 127, 136, 137, 151)) * quiet
      flick += (pulse(t, 262, 270, 272, 283) - 0.86 * pulse(t, 381, 387, 391, 409)) * quiet
      paw = step
      scrape = -0.52 * step
    }

    // The charge is two short bounds, then a forehead shove. The second
    // landing can wait indefinitely. Only a confirmed strike spends the
    // last step. On a miss the first bound veers sideways and comes back.
    mutating func ram(_ b: BattleBeat, target: Int32) {
      let stone = b.move == .rockSmash
      let t = b.missed ? b.age : b.performanceAge
      let h = b.impact
      let start: Float = stone ? 19 : 78
      let end: Float = stone ? 53 : 113
      let next: Float = stone ? 67 : 123
      let stop: Float = stone ? 101 : 164
      let hit: Float = stone ? 8 : 0
      let duration: Float = stone ? 8 : b.side < 0 ? 5 : 3
      let push = smooth(b.contact ?? 0, 0, duration)
      let stay = (1 - push) * (b.missed ? 1 - b.resolve : 1 - smooth(b.age, 217, 263))
      let coil = pulse(t, 4, start - 9, start - 3, start + 11) * stay
      let set = pulse(t, end - 6, end + 2, end + 3, next + 6) * stay
      let run = smooth(t, start, end)
      let leap = b.missed ? 0 : smooth(t, next, stop)
      let first = flight(t, start, end) * stay
      let second = b.missed ? 0 : flight(t, next, stop) * stay
      let ready = smooth(t, start - 8, next) * stay
      let wait = leap * stay
      let ram = push * (1 - smooth(h, hit + 3, hit + 12))
      let back = smooth(h, hit + 7, 30)
      let returnArc = flight(h, hit + 7, 30)
      let land = pulse(h, 26, 31, 32, 37)
      let over = pulse(h, hit + 4, hit + 10, hit + 12, hit + 23)
      let last = flight(b.contact ?? 0, 0, duration)
      let bail = b.missed ? flight(t, 97, 144) : flight(b.age, 217, 263) * (1 - push)
      let air = first + second
      // The bowed forehead leads the mark by 1.04. Leave room for
      // Zigzagoon's long snout and Treecko's outstretched guard.
      let long = target == 288 || target == 337
      let approach = (0.39 * run + (long ? 0.17 : 0.47) * leap) * stay
      let stopAt: Float = long ? 0.74 : target == 277 ? 1.24 : stone ? 1.11 : 1.18
      travel.z = (approach + stopAt * push) * (1 - back)
      travel.x = (b.missed ? 0.27 : -0.081) * (run - leap) * stay
      travel.y = 0.103 * first + 0.163 * second + 0.204 * returnArc + 0.058 * last + 0.12 * bail
      shift += V(-0.045, -0.064, -0.084) * coil + V(0.025, -0.047, 0.038) * set
      shift += V(0.016, -0.045, 0.075) * ram + V(0, -0.069, 0.04) * land
      barrel += V(0.038 * ready - 0.086 * air + 0.077 * ram, -0.12 * coil + 0.09 * ram, 0.064 * coil)
      chest.x += 0.065 * coil - 0.08 * over + 0.05 * land
      neck.x += 0.23 * coil + 0.25 * ready + 0.29 * ram - 0.18 * returnArc
      face += V(0.21, -0.21, 0.14) * coil + V(0.28, 0.11, -0.07) * ready
      face.x += (stone ? 0.55 : 0.28) * ram - 0.23 * over + 0.11 * land
      face.y += -0.19 * ram + 0.16 * over
      ears -= 0.61 * ready + 0.78 * ram
      flop += 0.37 * air - 0.61 * over + 0.38 * returnArc - 0.31 * land
      lag += -0.58 * air + 0.75 * ram - 0.37 * returnArc + 0.46 * land
      vent += 0.64 * coil + 0.47 * wait + 0.88 * over
      blink = max(blink, max(ram, 0.74 * land))
      gape += 0.53 * over
      tuck += 0.64 * first + 0.91 * second + 0.73 * returnArc + 0.41 * last + 0.68 * bail
      split += (smooth(t, start, end) * 2 - 1) * first + (2 * leap - 1) * second - 0.71 * returnArc
    }

    // Build pressure in the hump and vent it in three spurts. Keep the
    // hind pads under the load as the head thrusts through each coal.
    mutating func ember(_ b: BattleBeat, _ weight: Float) {
      let t = b.age + max(0, b.impact)
      let live = weight * (1 - smooth(b.impact, 2, 19))
      let draw = pulse(t, 4, 38, 41, 58) * live
      let swell = pulse(t, 14, 49, 51, 70) * live
      let spit = pulse(t, 44, 56, 67, 92) * live
      let gulp = pulse(t, 70, 84, 89, 119) * live
      // Back up to put the low lip over the pilot coal, then bound back
      // onto the original four marks behind the last departing ember.
      let reset = smooth(b.impact, 2, 19)
      let retreat = pulse(t, 9, 32, 71, 96) * live
      let hop = (flight(t, 9, 32) + flight(t, 71, 96)) * live
      travel.z -= 0.191 * retreat
      travel.y += 0.071 * hop + 0.24 * retreat * reset
      tuck += 0.46 * hop
      var puff: Float = 0
      for i in 0..<3 {
        let f = t - 56 - Float(i) * 4
        puff += pulse(f, -2, 0, 0, 2.5) * live
      }
      shift += V(-0.027, -0.061, -0.053) * draw + V(0, -0.018, 0.014) * spit
      barrel.x += 0.041 * draw - 0.061 * swell + 0.035 * gulp + 0.073 * spit
      chest.x += 0.053 * draw - 0.074 * spit
      neck += V(0.22, -0.18, 0.08) * draw + V(0.35, 0, 0) * spit
      face += V(0.17, 0.079, -0.11) * draw
      face.x -= 0.64 * spit + 0.12 * puff - 0.17 * gulp
      face.y += 0.078 * spit * sin((t - 58) * 0.41)
      breath += 0.81 * swell - 0.37 * spit
      vent += 0.44 * swell + 0.87 * spit + 0.32 * puff
      lag += 0.33 * swell - 0.72 * spit + 0.58 * gulp
      gape += 0.73 * spit + 0.27 * puff
      ears -= 0.34 * draw + 0.63 * spit
      flop += 0.38 * swell - 0.21 * puff - 0.36 * gulp
      blink = max(blink, max(0.71 * draw, 0.91 * gulp))
      let step = 0.63 * pulse(t, 38, 56, 64, 79) * live
      paw += step
      scrape += 0.61 * step
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      if b.move == .ember {
        ember(b, weight)
        return
      }
      let t = b.age + max(0, b.impact)
      let live = weight * (1 - smooth(b.impact, 0, 24))
      if b.move == .focusEnergy {
        // The third stomp is the heaviest. A short, perfectly still stare
        // separates it from the return to chewing.
        for i in 0..<3 {
          let f = t - 46 - Float(i) * 24
          let size = (0.56 + Float(i) * 0.22) * live
          let suck = pulse(f, -20, -6, -3, 3) * size
          let blow = pulse(f, -3, 4, 7, 15) * size
          let stomp = pulse(f, 6, 11, 12, 17) * size
          shift.y += -0.044 * suck + 0.029 * blow - 0.058 * stomp
          breath += 0.78 * suck
          vent += 1.27 * blow
          lag += 0.56 * stomp - 0.45 * blow
          neck.x += 0.19 * suck - 0.18 * blow
          face.x += -0.24 * blow + 0.15 * stomp
          flap(blow, stomp)
          paw += pulse(f, -9, 0, 2, 9) * size
        }
        let lock = pulse(t, 108, 125, 151, 192) * live
        face += V(0.19, 0.18, -0.12) * lock
        ears += 0.34 * lock
        return
      }
      if b.move == .mudSlap || b.move == .mudSport || b.move == .sandAttack {
        let at: Float = b.move == .mudSport ? 104 : b.move == .sandAttack ? 77 : 53
        let f = t - at
        let dig = pulse(f, -49, -19, -15, 0) * live
        let kick = pulse(f, -11, 2, 6, 21) * live
        let drop = pulse(f, 13, 19, 23, 40) * live
        shift += V(-0.054, -0.046, -0.05) * dig + V(-0.034, 0.021, 0.052) * kick
        shift.y -= 0.052 * drop
        barrel += V(0.06, -0.12, 0.055) * dig + V(-0.101, 0.14, 0.06) * kick
        neck += V(0.21, -0.23, 0) * dig - V(0.19, -0.29, 0) * kick
        face += V(0.27, 0.12, -0.23) * dig + V(-0.14, -0.15, 0.18) * kick
        paw += 0.32 * dig + 0.94 * kick
        scrape += -0.81 * dig + 1.22 * kick
        blink = max(blink, drop)
        flop += 0.62 * kick - 0.38 * drop
        vent += 0.44 * dig + 0.61 * drop
        return
      }
      if b.move == .rockTomb || b.move == .rockThrow {
        let f = b.performanceAge - (b.move == .rockTomb ? 122 : 86)
        let load = pulse(f, -67, -24, -17, 3) * live
        let toss = pulse(f, -16, 4, 11, 34) * live
        let fall = pulse(f, 15, 28, 31, 61) * live
        shift.y += -0.067 * load + 0.044 * toss - 0.065 * fall
        neck.x += 0.26 * load - 0.32 * toss + 0.21 * fall
        face.x += 0.34 * load - 0.43 * toss
        breath += 0.87 * load
        vent += 1.45 * toss
        lag += -0.87 * toss + 0.56 * fall
        flap(toss, fall)
        return
      }
      // Growl raises the chin for each pressure front. The soft ears
      // finish a beat behind the jaw and the ribs empty between calls.
      let call = b.force * live
      let gather = pulse(t, 6, 43, 46, 68) * live
      var bark: Float = 0, echo: Float = 0
      for i in 0..<3 {
        let f = t - 59 - Float(i) * 24
        bark += pulse(f, -7, 2, 6, 19) * live
        echo += pulse(f, 0, 10, 12, 23) * live
      }
      shift.y += -0.049 * gather + 0.022 * call
      shift.z += 0.053 * call
      breath += 0.67 * gather - 0.34 * bark
      neck.x += 0.19 * gather - 0.13 * call
      face.x += 0.17 * gather - 0.24 * call - 0.25 * bark
      face.y += (0.13 - 0.26 * smooth(t, 64, 111)) * call
      vent += 0.64 * echo
      lag -= 0.43 * bark
      gape += 0.27 * call
      flap(bark, echo)
      blink = max(blink, 0.81 * gather)
    }

    mutating func flap(_ call: Float, _ echo: Float) {
      gape += 0.89 * call
      ears -= 0.42 * call
      flop += 0.27 * call - 0.46 * echo
    }

    // Last contact relative to the HP edge. Earlier taps knock the head
    // aside but leave the feet available to take the final blow.
    mutating func defend(_ b: BattleBeat, _ weight: Float, _ motion: V) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        let out = smooth(b.age, 49, 85) - smooth(b.age, 96, 138)
        let hop = flight(b.age, 49, 85) + flight(b.age, 96, 138)
        let catchStep = pulse(b.age, 80, 86, 89, 99) + pulse(b.age, 133, 138, 139, 144)
        travel = V(0.48 * out, 0.135 * hop, -0.12 * out)
        barrel.z += 0.092 * out
        neck.y += 0.19 * out
        face += V(-0.14, 0.24, -0.22) * out
        shift.y -= 0.059 * catchStep
        tuck += 0.76 * hop
        flop += 0.33 * hop - 0.48 * catchStep
        return
      }
      var delay: Float = 0, taps: Float = 0
      switch b.move {
      case .cut, .scratch:
        let cut = b.move == .cut
        let reach = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - reach * (1 - smooth(b.age, 217, 262)))
      case .peck:
        let dive = pulse(b.age, 26, 73, 225, 263)
        delay = 4 + (7 * (1 - dive)).rounded()
      case .bite: delay = 4
      case .waterGun: delay = 2
      case .mudSlap: delay = 3
      case .poisonSting, .lowKick: delay = 7
      case .rockSmash, .bide: delay = 8
      case .vitalThrow: delay = 22
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { taps = pulse(h, 7, 10, 12, 18) }
      case .armThrust:
        delay = b.knockout ? 6 : 20
        if !b.knockout { taps = pulse(h, 6, 8, 9, 12) - pulse(h, 12, 14, 16, 20) }
      case .ember:
        delay = 10
        taps = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
      case .bulletSeed:
        let first = min(5, max(54, ceilf(b.age / 6) * 6) - b.age)
        delay = first + 12
        taps = pulse(h - first, 0, 2, 3, 6) - pulse(h - first, 6, 8, 9, 12)
      default: break
      }
      let t = h - delay
      let tail = 1 - smooth(h, 30, 37)
      let brace = smooth(b.performanceAge, 42, 102) * weight * (1 - smooth(t, 0, 7)) * tail
      let resist = b.pressure * weight * (1 - smooth(h, 2, 15))
      let shake = resist * sin(0.41 * (b.age + max(0, h)))
      let strike = pulse(t, 0, 3, 4, 11) * tail
      let whip = pulse(t, 1, 7, 8, 17) * tail
      let catchWeight = pulse(t, 8, 14, 16, 23) * tail
      let home = b.knockout ? 0 : pulse(h, 28, 33, 34, 37)
      if !b.status {
        travel = motion
        // The parent supplies hit travel, fall and dissolve. Leave the
        // pads down under pressure and tuck only when thrown clear.
        tuck = min(0.88, max(0, motion.y * 4.8))
        split = (-0.58 * whip + 0.28 * pulse(h, 17, 23, 25, 32)) * smooth(motion.y, 0, 0.062)
      }
      shift += V(-0.028, -0.046, -0.038) * brace + V(0.04, -0.038, -0.051) * strike
      shift.y -= 0.062 * catchWeight + 0.05 * home
      shift.z -= 0.067 * resist
      barrel += V(0.045, 0.07, -0.058) * brace + V(-0.156, 0.126, 0.113) * whip
      chest.x += 0.058 * brace - 0.12 * strike + 0.064 * catchWeight
      neck.x += 0.13 * brace - 0.26 * strike - 0.19 * resist + 0.12 * catchWeight
      face += V(-0.38, 0.32, 0.34) * whip + V(0.29, -0.14, -0.17) * catchWeight
      face += V(0.11 * abs(taps), 0.32 * taps + 0.091 * shake, 0.16 * resist)
      blink = max(blink, max(0.46 * brace + 0.88 * resist, abs(taps)))
      blink = max(blink, pulse(t, 0, 2, 10, 18) * tail)
      gape += 0.64 * strike + 0.24 * abs(taps)
      ears -= 0.32 * brace + 0.58 * resist + 0.44 * whip
      flop += 0.65 * strike - 0.59 * whip + 0.48 * catchWeight
      flick += 0.68 * taps
      lag += 0.68 * strike - 0.67 * whip + 0.42 * catchWeight
      vent += 0.31 * brace + 0.78 * whip
      if b.knockout {
        // Let the forelegs give way first. Collapse on the landing mark
        // instead of riding the return hop upright to the start position.
        let stop = min(30, delay + 16)
        if h >= stop {
          var landed = b
          landed.contact = (b.contact ?? 0) - h + stop
          var p = Pose(position: .zero, yaw: 0)
          landed.apply(&p, actor: -b.side)
          let mark = displacement(p, -b.side)
          travel.x = mark.x
          travel.z = mark.z
          travel.y *= 1 - pulse(h, stop, stop + 3, 33, 43)
        }
        let down = smooth(t, 7, 22)
        let droop = smooth(t, 12, 29)
        fold = smooth(t, 6, 16)
        shift += (V(0.035, -0.132, -0.039) - shift) * down
        barrel += (V(0.051, 0.04, -0.065) - barrel) * down
        chest += (V(0.04, 0, -0.03) - chest) * down
        neck += (V(0.461, 0.19, 0.085) - neck) * down
        face += (V(0.47, 0.27, -0.45) - face) * droop
        ears += (-0.78 - ears) * droop
        flop -= 0.38 * pulse(t, 13, 22, 23, 33)
        gape *= 1 - droop
        vent *= 1 - droop
        breath *= 1 - droop
        blink = max(blink, smooth(t, 1, 6))
        tuck *= 1 - fold
        split *= 1 - fold
      }
    }

    // Answer the trainer with a proud double snort and a delayed ear
    // salute. Only MoveFinish supplies a jump. Wild wins stay on three feet.
    mutating func celebrate(_ t: Float, _ weight: Float, jump: Bool) {
      let sit = pulse(t, 0, 10, 11, 18) * weight
      let high = pulse(t, 9, 24, 34, 56) * weight
      let land = pulse(t, 34, 41, 43, 56) * weight
      let nod = pulse(t, 42, 55, 57, 74) * weight
      let call = (pulse(t, 13, 21, 23, 31) + pulse(t, 31, 37, 39, 46)) * weight
      shift.y += -0.055 * sit + 0.031 * high - 0.064 * land
      barrel.x -= 0.073 * high
      neck += V(-0.186, 0.17, -0.065) * high + V(0.18, 0, 0) * nod
      face += V(-0.37, 0.13, 0.23) * high + V(0.17, -0.2, -0.12) * nod
      face.x -= 0.15 * call
      ears += 0.35 * high - 0.27 * nod
      flop += 0.47 * high - 0.52 * land
      flick += pulse(t, 44, 50, 51, 62) * weight
      vent += 1.18 * call
      lag += 0.51 * land - 0.53 * high
      gape += call
      blink = max(blink, max(0.86 * call, 0.88 * nod))
      if jump {
        let spring = sin(.pi * smooth(t, 13, 39)) * weight
        tuck += 0.89 * spring
        split += 0.86 * spring
      } else {
        paw += high
        scrape += 0.58 * high
      }
    }
  }

  // Convert BattleBeat's stage travel into the stance frame. Yaw and
  // pitch are post-skin in Field, so undo those on every branch together.
  private static func displacement(_ pose: Pose, _ side: Float) -> V {
    let axis = SIMD2<Float>(0.8, -0.6) * side
    return V(dot(pose.position, SIMD2(axis.y, -axis.x)), pose.lift, dot(pose.position, axis))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 34, joints[0].name == "Barrel", joints[8].name == "Crater",
      joints[15].name == "LLid", joints[33].name == "RHindPad"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let won = !hero && event.finish?.won == false
    var pose = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var busy = pulse(cheer, 0, 9, 52, 79)
    if let b = shot {
      b.apply(&pose, actor: side)
      let rock = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : rock ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 42, end - 1)
      if b.side == side || !b.targetsSelf {
        let active = max(smooth(b.age, 0, 24) * weight, smooth(b.impact, 0, 6))
        let finish = b.knockout ? smooth(b.impact, 68, 89) : smooth(b.impact, 26, 37)
        busy = max(busy, active * (1 - finish))
        if b.knockout && b.side != side { busy = max(busy, smooth(b.impact, 0, 6)) }
      }
    }
    let enter = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
    let entering = event.inBattle && shot == nil && cheer == 0
      && (hero ? event.sending : (event.foeThrow ?? 0) >= 32)
    let settle: Float = hero ? 7 : 15
    if entering { busy = 1 - smooth(enter, 1, settle) }
    var m = Motion(event.tick, 1 - busy)
    let stage = displacement(pose, side)
    if let b = shot {
      if b.side == side {
        if b.ranged {
          m.cast(b, weight)
        } else {
          m.ram(b, target: hero ? event.foe.species : event.ally.species)
        }
        if b.knockout {
          m.celebrate((b.impact - 34) * 1.45, 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        m.defend(b, weight, stage)
      }
    } else if entering {
      let tuck = 1 - smooth(enter, -16, 0)
      let land = pulse(enter, -5, 1, 2, settle)
      m.tuck = tuck
      m.neck.x += 0.32 * tuck
      m.face.x += 0.28 * tuck + 0.14 * land
      m.shift.y -= 0.066 * land
      m.ears -= 0.65 * tuck
      m.lag += 0.54 * land
    }
    if won {
      let hold = shot.map { smooth($0.impact, 67, 89) } ?? 1
      m.neck.x -= 0.119 * hold
      m.face += V(-0.19, 0.18, -0.13) * hold
      m.ears += 0.23 * hold
    }
    if cheer > 0 {
      m.celebrate(cheer, 1, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      pose.tilt += 0.12 * (dip - spring)
      // Hold the original facing up to lift-off and the trainer facing
      // from touchdown. Leave the actual jump height to MoveFinish.
      pose.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39))
    }
    let level = Q(angle: -pose.tilt, axis: right) * Q(angle: -pose.yaw, axis: up)
    let delta = level.act((m.travel - stage) / max(0.25, pose.scale))
    return solve(joints, m, -side, level, delta)
  }

  private static func transform(_ q: Q, _ pivot: V, _ target: V, _ scale: V = V(repeating: 1)) -> Matrix {
    var m = Matrix(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(target - q.act(pivot * scale), 1)
    return m
  }

  private static func point(_ m: Matrix, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func turn(_ angles: V) -> Q {
    Q(angle: angles.y, axis: up) * Q(angle: angles.x, axis: right)
      * Q(angle: angles.z, axis: forward)
  }

  private static func solve(_ j: [RescueJoint], _ p: Motion, _ near: Float, _ level: Q, _ delta: V)
    -> [Matrix]
  {
    var result = Array(repeating: matrix_identity_float4x4, count: j.count)
    let reflect = V(1, near, near)
    let shift = p.shift * V(near, 1, 1)
    result[0] = transform(turn(p.barrel * reflect), j[0].pivot, j[0].pivot + shift)
    func joint(_ i: Int, _ angles: V, _ d: V = .zero, scale: V = V(repeating: 1)) {
      let a = j[i].pivot
      let local = transform(turn(angles), a, a + d, scale)
      result[i] = result[j[i].parent] * local
    }
    joint(1, p.chest * reflect)
    joint(2, p.neck * reflect)
    joint(3, p.face * reflect)
    let gape = min(1, p.gape)
    joint(4, V(0.52 * gape, 0.09 * p.chew * near, 0), V(0.016 * p.chew * near, -0.021 * gape, 0))
    joint(5, V(-0.12 * gape, 0, 0), V(0, 0.008 * gape, 0.012 * p.breath))
    joint(6, V(-0.18 * p.flop, 0, 0.21 * p.flick * near))
    joint(7, V(0.139 * p.lag - 0.47 * p.barrel.x, 0, -0.54 * near * p.barrel.z),
      up * (0.034 * p.breath - 0.021 * p.fold))
    let rim = 1 + 0.29 * p.vent - 0.11 * p.breath
    joint(8, V(0.06 * p.lag, 0, 0), up * (0.026 * p.vent), scale: V(rim, 1, rim))
    // The belly hangs just 40 grid units off the floor. Gather the loose
    // underside up between the legs as the weight settles onto the pads.
    let gather = max(0, -shift.y - 0.017) + 0.021 * abs(p.barrel.z)
    joint(9, -p.barrel * reflect * 0.72, up * gather)

    // The inner lip ring follows the midpoint of the two moving edges.
    // Exchange atlas cells at a definite depth instead of crossing coplanar
    // faces. No renderer expression offsets are needed for this pack.
    result[10] = (result[4] + result[5]) * 0.5
    joint(11, .zero, up * (gape > 0.34 ? -18 / 768 : 0))

    for start in [12, 23] {
      let s: Float = start == 12 ? 1 : -1
      let lead = s * near
      let twitch = lead > 0 ? p.flick : -0.48 * p.flick
      let ear = min(1.25, 0.13 + 0.34 * p.breath - p.ears + 0.79 * twitch)
      joint(start, V(-0.36 * ear + p.flop * 0.22, s * 0.19 * twitch, -s * 0.69 * ear))
      joint(start + 1, V(0.63 * p.flop, -s * 0.13 * twitch, s * (0.23 * p.flop - 0.17 * ear)))
      let shut = min(1, p.blink * (lead > 0 ? 1.06 : 0.96))
      joint(start + 2, .zero, up * (-0.014 * shut), scale: V(1, 1 - 0.39 * shut, 1))
      joint(start + 3, .zero, right * (shut > 0.61 ? s * 18 / 768 : 0))
      joint(start + 4, .zero, right * (s * (0.028 * p.breath + 0.024 * p.fold)))
      for i in [start + 5, start + 8] {
        let socket = point(result[j[i].parent], j[i].pivot)
        leg(j, i, i == start + 5, socket, p, s, lead, &result)
      }
    }
    let world = transform(level, .zero, delta)
    return result.map { world * $0 }
  }

  // The six-sided soles are flat. Roll about the low edge only once the
  // pad leaves the ground. Solve back up through the thick, fleshy sleeves
  // with opposed bends at the fore knee and hind hock.
  private static func leg(
    _ j: [RescueJoint], _ i: Int, _ front: Bool, _ socket: V, _ p: Motion,
    _ s: Float, _ lead: Float, _ result: inout [Matrix]
  ) {
    let upper = j[i].pivot, middle = j[i + 1].pivot, sole = j[i + 2].pivot
    let paw = front && lead > 0 ? p.paw : 0
    let rake = front && lead > 0 ? p.scrape : 0
    let tuck = min(1, p.tuck * (front ? 0.86 + 0.14 * lead : 0.73 - 0.12 * lead))
    let pitch = 0.21 * tuck + 0.19 * paw - 0.16 * rake - (front ? 0.19 : -0.12) * p.split
    let foot = turn(V(pitch, s * (0.063 + 0.24 * p.fold), 0))
    let reach: Float = front ? 0.133 : 0.127
    var pad = sole
    pad.x += s * (0.015 + 0.095 * p.fold + 0.018 * paw)
    pad.y = reach * abs(sin(pitch)) + 0.073 * tuck + 0.095 * paw
    pad.y += 0.12 * p.fold * (1 - p.fold)
    pad.z += (front ? 0.033 : -0.022) * lead + (front ? 0.121 : -0.098) * p.fold
    // The inner ankles share their last row with the belly. Fan the
    // legs apart on extension, drawing them only partway in on recoil.
    let spread = p.split * (p.split < 0 ? 0.48 : 1)
    pad.z += (front ? 0.138 : -0.104) * spread + 0.102 * rake
    pad.z += (front ? 0.059 : -0.042) * (1 + 0.39 * lead) * tuck
    let line = pad - socket
    let fraction = (upper.y - middle.y) / (upper.y - sole.y)
    let flex = min(0.108, max(0, upper.y - sole.y + line.y))
    // If the socket passes over a planted pad, the crease has already
    // closed partway. Spend the remaining bend outside the belly web.
    let direction: Float = front ? -1 : 1
    let bow = max(0, 0.028 + 0.28 * flex - 0.26 * max(0, direction * line.z))
    let bend = V(s * (0.15 * flex + 0.023 * p.fold), 0, direction * bow)
    let knee = socket + line * fraction + bend
    let shoulder = turn(p.barrel * V(1, s * lead, s * lead))
    result[i] = transform(shoulder, upper, socket)
    result[i + 1] = transform(simd_slerp(foot, shoulder, 0.62), middle, knee)
    result[i + 2] = transform(foot, sole, pad)
  }
}
