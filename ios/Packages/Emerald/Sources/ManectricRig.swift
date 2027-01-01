import simd

// Regular 310 (Emerald 338), in the packed +Z forward bind from skin310.
// The pose is authored on the near side and reflected across the spine
// for the other camera. All angles are in radians, distances in tile units.
enum ManectricRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: front)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }

  // Foot excursions from four fixed pad prints. A positive stride reaches
  // toward the opponent. Tuck folds the wrists under the breast.
  private struct Stance {
    var shift, pelvis, chest, neck, face, crest, tail, tip: V
    var jaw, blink, flare: Float
    var paw: Float = 0
    var step: Float = 0
    var reach: Float = 0
    var tuck: Float = 0
    var lead: Float = 0
    var foreLift: Float = 0
    var hindLift: Float = 0
    var fall: Float = 0
    var air: Float = 0
    var mark = V.zero
    var carry: Float = 0

    init(_ tick: Int, quiet: Float) {
      // Ears buried in the hood. Cock the entire point at a sound, freeze,
      // double scent, then quietly pick up and replace the forward paw.
      let t = Float(tick % 413)
      let time = Float(tick) / 60
      let inhale = sin(3.52 * time)
      let exhale = sin(3.52 * time - 0.87)
      let listen = pulse(t, 43, 56, 87, 107) * quiet
      let attend = pulse(t, 49, 64, 92, 114) * quiet
      let scent = pulse(t, 173, 203, 228, 250) * quiet
      let nose = (pulse(t, 201, 205, 206, 211) + pulse(t, 215, 219, 220, 227)) * quiet
      let check = pulse(t, 282, 306, 320, 348) * quiet
      let sweep = pulse(t, 267, 295, 301, 321) - pulse(t, 306, 326, 332, 365)
      let glance = 0.31 * listen - 0.18 * check
      let sway = 0.021 * sin(1.93 * time) - 0.061 * check
      let pant = pulse(t, 106, 124, 150, 171) * quiet
      paw = pulse(t, 298, 309, 319, 332) * quiet
      lead = 0.45 * paw
      shift = V(sway, -0.053 + 0.011 * inhale - 0.033 * scent, -0.019 + 0.045 * scent)
      pelvis = V(-0.016 * exhale, -0.039 - 0.35 * sway, -0.62 * sway)
      chest = V(0.035 - 0.03 * inhale + 0.091 * scent, 0.067 + 0.54 * sway, 0.056 * check)
      neck = V(0.36 - 0.074 * exhale + 0.42 * scent - 0.26 * attend, glance * 0.6, -sway)
      face = V(0.105 - 0.033 * inhale + 0.24 * scent - 0.106 * nose, glance, -0.24 * attend)
      face += V(-0.09 * listen, -0.038 * exhale, 0.057 * check - sway)
      crest = V(-0.054 + 0.044 * exhale + 0.069 * nose, 0, 0.14 * (listen - attend))
      jaw = 0.062 + 0.04 * exhale + (0.132 + 0.057 * sin(17 * time)) * pant - 0.08 * listen
      blink = max(pulse(t, 99, 102, 104, 109), pulse(t, 260, 263, 264, 269)) * quiet
      flare = 0.09 * inhale + 0.38 * listen - 0.29 * scent
      tail = V(-0.26 + 0.089 * inhale + 0.19 * listen, 0.22 * sin(2.06 * time), 0)
      tail.z = 0.26 * sweep * quiet
      tip = V(0.12 + 0.17 * exhale, 0, 0.24 * sin(2.06 * time - 0.84))
      tip.z += 0.46 * (pulse(t, 279, 304, 311, 335) - pulse(t, 319, 340, 347, 377)) * quiet
    }

    mutating func coil(_ w: Float) {
      shift += V(-0.024, -0.081, -0.054) * w
      pelvis.x -= 0.079 * w
      chest += V(0.22, -0.14, 0.09) * w
      neck.x += 0.32 * w
      face += V(-0.06, 0.091, -0.071) * w
      crest.x -= 0.21 * w
      tail.x += 0.17 * w
      blink = max(blink, 0.39 * w)
      flare += 0.51 * w
    }

    mutating func call(_ b: BattleBeat, _ weight: Float) {
      let a = b.age
      let cry = b.force * weight
      coil(pulse(a, 9, 35, 42, 69) * weight)
      if b.move == .howl {
        // Throat goes first. Lift the chin through the sustained note,
        // interrupt it with a short second bark, then shake out the collar.
        let throat = pulse(a, 40, 77, 168, 215) * weight
        let high = pulse(a, 65, 94, 118, 146) * weight
        let answer = pulse(a, 135, 148, 158, 181) * weight
        let shake = pulse(a, 182, 193, 206, 226) * weight
        shift += V(-0.048, 0.029, -0.052) * throat
        chest += V(-0.29, 0.086, -0.07) * throat
        neck.x -= 0.46 * throat
        face.x -= 0.79 * cry + 0.18 * high + 0.12 * answer
        face.y += 0.17 * high + 0.21 * shake * sin(0.47 * a)
        face.z -= 0.16 * answer
        jaw += 0.39 * cry + 0.16 * high + 0.23 * answer + 0.042 * sin(0.32 * a) * cry
        blink = max(blink, high)
        let lift = pulse(a, 53, 72, 89, 109) * weight
        paw += lift
        lead -= 0.46 * lift
        crest.x += 0.22 * throat
        flare += 0.9 * cry
        tail += V(-0.12, -0.36, -0.18) * throat
        tip.z += 0.36 * answer
      } else if b.move == .leer {
        shift.z += 0.062 * cry
        neck.x += 0.47 * cry
        face.z -= 0.23 * cry
        jaw -= 0.09 * cry
        blink = max(blink, 0.55 * cry)
        crest.x += 0.23 * cry
      } else {
        let bark = sin(a * 0.255) * cry
        neck.x += 0.32 * cry
        face.x -= 0.21 * cry + 0.085 * bark
        jaw += 0.33 * cry + 0.14 * bark
        flare += 0.69 * cry
        tail.y += 0.39 * cry
      }
    }

    mutating func discharge(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let a = b.age
      let wave = b.move == .thunderWave
      let bolt = b.move == .thunderbolt
      let wind = weight * (1 - smooth(h, 0, bolt ? 6 : 4))
      var charge: Float, throwHead: Float, roll: Float = 0
      if wave {
        // Three forks leave at 45, 64 and 83. Cast with opposite cheeks,
        // drawing the crest back through centre before each new snap.
        let t = a * (215 / b.statusDuration)
        coil(pulse(t, 4, 31, 33, 47) * weight)
        charge = pulse(t, 18, 45, 85, 122) * weight
        throwHead = 0
        for f: Float in [45, 64, 83] {
          let flick = pulse(t, f - 10, f, f + 1, f + 11) * weight
          let follow = pulse(t, f - 4, f + 4, f + 5, f + 12) * weight
          let sign: Float = f == 64 ? -1 : 1
          throwHead += flick
          roll += sign * flick
          tip.z -= 0.38 * sign * follow
          crest.x += 0.23 * (follow - flick)
        }
        step = pulse(t, 31, 52, 90, 119) * weight
        paw += 0.75 * arc(step)
        face += V(0.15, 0.24, -0.27) * roll
        chest.y += 0.13 * roll
        neck.x += 0.34 * charge
      } else if bolt {
        coil(pulse(a, 4, 34, 39, 54) * wind)
        let rear = pulse(a, 41, 56, 58, 73) * wind
        let stamp = pulse(a, 65, 74, 77, 94) * wind
        let rise = pulse(a, 41, 71, 227, 261) * (1 - smooth(h, 12, 29))
        charge = pulse(a, 9, 53, 225, 261) * wind
        throwHead = 0.61 * pulse(a, 91, 112, 115, 137) + 0.74 * pulse(a, 138, 154, 157, 173)
        throwHead += 0.88 * pulse(a, 176, 188, 191, 204) + pulse(a, 207, 216, 218, 229)
        throwHead = throwHead * wind + 0.68 * stamp
        mark.z = 0.21 * rise * weight
        air = 0.17 * rear + 0.085 * pulse(h, 12, 19, 20, 29)
        reach = 0.72 * rear
        tuck = 0.53 * rear
        chest.x += 0.17 * stamp - 0.41 * rear
        shift.y -= 0.067 * stamp
        face.x -= 0.28 * rear
      } else if b.move.rawValue == "shock wave" {
        // The pulse runs from the tail barb along both rows of spines.
        // Reverse the bank at the shoulders and snap the point out last.
        let sweep = pulse(a, 8, 33, 44, 79) * wind
        let cresting = smooth(a, 42, 83) * wind
        let snap = pulse(h, 0, 4, 6, 13)
        coil(0.72 * sweep)
        charge = 0.55 * sweep + cresting
        throwHead = -0.33 * cresting
        tail += V(0.18, 0.58, 0.24) * sweep - V(0.36, 0.41, 0.36) * cresting
        tip.z += 0.47 * sweep - 0.54 * snap
        pelvis.y -= 0.28 * sweep
        chest += V(-0.15, 0.21, -0.16) * cresting
        face.z += 0.28 * cresting - 0.38 * snap
        foreLift = 0.119 * cresting
        neck.x += 0.41 * snap
      } else {
        // Thunder Shock draws power from the rear paws. A second kick
        // comes back up the forelegs after the short return stroke.
        coil(pulse(a, 5, 34, 39, 62) * wind)
        charge = smooth(a, 35, 73) * wind
        let kick = pulse(h, 6, 11, 12, 22)
        throwHead = -0.64 * kick
        chest.x -= 0.24 * charge
        face.x -= 0.18 * charge
        paw += 0.66 * charge
        lead -= 0.44 * charge
        air = 0.10 * pulse(h, 13, 21, 22, 30)
      }
      let drive = pulse(h, 0, bolt ? 5 : 4, 7, 16)
      let land = pulse(h, 23, 30, 30, 37)
      let jolt = throwHead + drive
      let crackle = charge * sin(0.72 * a)
      shift.y -= 0.047 * jolt + 0.064 * land
      chest.x += 0.136 * jolt + 0.087 * land
      neck.x += 0.18 * jolt
      face.x += 0.23 * jolt - 0.11 * charge
      jaw += 0.16 * charge + 0.19 * throwHead + 0.39 * drive
      crest.x += 0.24 * charge - 0.15 * jolt
      crest.z += 0.033 * crackle
      flare += 0.83 * charge + 0.58 * jolt + 0.14 * crackle
      tail += V(0.22 * charge - 0.35 * jolt, 0.28 * roll, 0.13 * charge)
      tip.x -= 0.31 * charge - 0.28 * land
      tip.z += 0.13 * crackle
    }

    mutating func hunt(_ b: BattleBeat, _ weight: Float, _ motion: Float, _ travel: inout V) {
      let h = b.impact
      let a = b.performanceAge
      let bite = b.move == .bite
      let spark = b.move == .spark
      let quick = b.move == .quickAttack
      let check = b.move == .tackle && b.side < 0
      let begin, end: Float
      switch b.move {
      case .quickAttack: (begin, end) = (84, 131)
      case .bite: (begin, end) = (47, 89)
      case .spark: (begin, end) = (36, 77)
      case .tackle: (begin, end) = check ? (88, 197) : (99, 181)
      default: (begin, end) = (107, 177)
      }
      let lock: Float = spark ? 6 : bite ? 4 : 3
      let close = check ? b.smash : smooth(h, 0, lock)
      let set = weight * (1 - close)
      let approach = smooth(a, begin, end)
      let load = pulse(a, 4, begin * 0.74, begin - 4, begin + 17) * set
      let poised = approach * set
      let pounce = arc(approach) * set
      let out = smooth(h, bite ? 11 : spark ? 9 : 7, b.move == .tackle ? 30 : 28)
      let back = arc(out)
      let hit = close * (1 - smooth(h, lock + 2, 16))
      let land = pulse(h, 23, 28, 30, 37)
      let brake = pulse(a, end - 8, end + 2, end + 4, end + 17) * set
      let retreat = arc(weight) * (1 - close)
      coil(load)
      // Forefeet peel off before the hocks launch. The hind paws trail
      // the landing on the way out. Reverse the order when springing back.
      foreLift = 0.087 * pulse(a, begin - 10, begin, begin + 1, begin + 13) * set
      hindLift = 0.094 * pulse(a, end - 12, end - 2, end + 1, end + 8) * set
      foreLift += 0.081 * pulse(h, 20, 26, 28, 33)
      hindLift += 0.069 * pulse(h, lock - 1, lock + 2, 8, 14)
      // Open the gallop, fold the hind feet under, reach with the lead
      // paw. On the return the hocks are first to catch the weight.
      var span = pounce
      if check {
        span = 0.5 * (1 - cos(b.gait)) * b.gallop * set
        lead += sin(b.gait) * b.gallop * set
      }
      let gather = span * (1 - smooth(a, begin, begin + (end - begin) * 0.46))
      air = (quick ? 0.135 : 0.193) * span + (bite ? 0.23 : 0.19) * back
      air += 0.12 * retreat + 0.12 * arc(close)
      tuck = 0.81 * span + 0.27 * gather + 0.88 * back + 0.33 * retreat
      reach = 1.54 * span - 2.24 * gather - 0.79 * back
      lead += 0.84 * span - 0.68 * back
      shift.y -= 0.056 * brake + 0.074 * land + 0.035 * hit
      chest += V(0.12, 0.097, -0.16) * span + V(-0.19, -0.17, 0.13) * back
      chest.x += 0.13 * land + 0.11 * brake
      neck.x += 0.54 * span + 0.21 * back
      face.x += 0.086 * span - 0.17 * back
      crest.x -= 0.35 * span + 0.16 * back - 0.19 * brake
      tail.x -= 0.73 * span + 0.24 * hit - 0.24 * back
      tip.x -= 0.39 * pounce + 0.34 * brake - 0.16 * land
      jaw += 0.12 * load + 0.19 * span
      if bite {
        let tug = pulse(h, 5, 10, 11, 16)
        let gape = smooth(a, 54, 87) * weight * (1 - smooth(h, 1, 4))
        let release = pulse(h, 11, 14, 15, 24)
        jaw += 0.56 * gape - 0.12 * hit + 0.38 * release
        face += V(-0.25, -0.18, 0.16) * gape + V(0.19, 0.12, -0.23) * hit
        neck.x += 0.28 * poised + 0.62 * hit - 0.23 * tug
        chest += V(0.13, 0.09, -0.15) * hit + V(-0.27, 0.26, 0.13) * tug
        crest.x += 0.25 * hit - 0.17 * tug
        tail.y += 0.47 * tug
        mark.z = 0.54 * poised + 1.26 * close * (1 - out)
      } else if spark {
        let circle = smooth(a, 84, 127) * poised
        let crush = pulse(h, 6, 8, 9, 15)
        let stutter = pulse(a, 84, 102, 104, 127) * set
        paw += 0.91 * stutter
        lead += 0.55 * stutter
        flare += 1.12 * poised + 0.64 * hit
        shift.y -= 0.039 * poised + 0.058 * crush
        chest += V(0.13, -0.22, 0.12) * poised + V(0.16, 0.41, -0.23) * hit
        neck.x += 0.29 * poised + 0.22 * hit
        face += V(0.24, -0.32, 0.21) * hit + V(-0.09, 0.27, 0) * circle
        crest.x += 0.12 * poised + 0.28 * crush
        tip.z += 0.48 * circle - 0.36 * hit
        mark = V(-0.08, 0, 0.42) * poised + V(-0.23, 0, 0.14) * circle
        mark += V(-0.54, 0, 1.35) * (close * (1 - out))
        air += 0.06 * stutter
      } else {
        // Quick Attack passes the muzzle alongside the target. Hold low,
        // then drive the near shoulder through only on confirmed contact.
        let rush = quick ? poised : 0
        shift.y -= 0.063 * rush
        chest += V(0.16, -0.18, -0.09) * rush + V(0.19, 0.31, -0.21) * hit
        neck.x += 0.43 * rush + 0.35 * hit
        face += V(0.12, -0.22, 0.19) * hit
        jaw += 0.23 * hit
        crest.x += 0.26 * hit - 0.18 * rush
        tail.y -= 0.36 * hit
        flare += 0.48 * rush
        if quick {
          // Leave room for the long muzzle on a stalled HP read. Even
          // a write before takeoff must finish the shoulder check.
          let dash = b.dash * motion * (b.missed ? weight : 1)
          let strike = close * (1 - out)
          mark = V(0.11, 0, 0.87) * poised + V(0.31, 0, 1.31) * strike
          travel += mark - front * (1.73 * dash)
          air += 0.073 * arc(close)
          chest.y += 0.17 * hit
          neck.x += 0.13 * hit
        } else if b.move == .tackle {
          let dash = smooth(a, check ? 88 : 99, check ? 197 : 176)
          let reach = check ? 1.04 * dash + 0.48 * close : 0.79 * dash + 0.77 * smooth(a, 140, 181)
          mark.z = reach * (1 - out) * motion
        } else {
          mark = travel * smooth(a, begin - 3, begin + 15)
        }
      }
      // During flight let the pads ride the body. At touchdown they
      // transfer to the new prints even if the spine is still turning.
      carry = max(span, max(back, max(retreat, arc(close))))
      if b.missed && !quick { mark *= weight }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ travel: inout V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        let slip = pulse(b.age, 49, 85, 96, 138)
        let hop = pulse(b.age, 48, 70, 73, 95) + pulse(b.age, 96, 115, 117, 138)
        mark = travel
        air = 0.14 * hop
        tuck = 0.82 * hop
        chest += V(0.14, 0.28, -0.18) * slip
        face.y -= 0.46 * slip
        tip.z += 0.52 * slip
        return
      }
      // Stagger the response to the moving strike, including late HP
      // writes and the separate return strokes of electric attacks.
      var delay: Float = 0
      var twitch: Float = 0
      switch b.move {
      case .spark: delay = 6
      case .thunderShock: delay = 4
      case .thunderbolt:
        delay = 2
        twitch = pulse(h, 9, 11, 12, 17) - pulse(h, 16, 19, 20, 26)
      case .bite: delay = 4
      case .poisonSting, .focusPunch, .lowKick: delay = 7
      case .rockSmash, .bide: delay = 8
      case .vitalThrow: delay = 6
      case .furyCutter, .pursuit:
        let cutter = b.move == .furyCutter
        let set = smooth(b.performanceAge, 32, cutter ? 69 : 81) * weight
        delay = (cutter ? 6 : 7) + 3 * (1 - set)
      case .peck: delay = 4 + (7 * (1 - smooth(b.age, 26, 73) * weight)).rounded()
      case .mudSlap: delay = 3
      case .waterGun: delay = 2
      case .cut, .scratch:
        let cut = b.move == .cut
        let wind = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171) * weight
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - wind)
      case .armThrust:
        delay = b.knockout ? 6 : 20
        if !b.knockout { twitch = pulse(h, 6, 8, 9, 12) - pulse(h, 12, 14, 15, 20) }
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { twitch = pulse(h, 7, 10, 12, 19) }
      case .ember:
        delay = 10
        twitch = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
      case .bulletSeed:
        let start = min(5, max(54, ceilf(b.age / 6) * 6) - b.age)
        twitch = pulse(h - start, 0, 2, 2, 6) - pulse(h - start, 6, 8, 8, 12)
        delay = start + 12
      case .thunderWave:
        for f: Float in [45, 64, 83] {
          twitch += (f == 64 ? -1 : 1) * pulse(b.age, f + 53, f + 58, f + 60, f + 69)
        }
        twitch -= pulse(b.age, 152, 156, 158, 165)
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 32, 101) * weight * (1 - smooth(t, 0, 5))
      let bind = b.move == .thunderWave ? pulse(b.age, 97, 118, 171, 192) : b.pressure
      let press = bind * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 3, 5, 13) * ease
      let toss = pulse(t, 2, 8, 9, 18) * ease
      let stagger = pulse(t, 9, 15, 16, 24) * ease
      let land = pulse(h, 23, 30, 31, 37)
      shift += V(0.013, -0.049, -0.038) * brace + V(-0.063, -0.037, -0.063) * blow
      shift.y -= 0.045 * press + 0.092 * stagger + 0.054 * land
      chest += V(0.11, 0.096, -0.055) * brace + V(-0.26, -0.19, 0.16) * blow
      chest += V(0.19, 0.1, -0.12) * stagger + V(-0.13, 0.13, -0.08) * press
      neck.x += 0.23 * brace - 0.38 * toss + 0.29 * stagger
      face += V(-0.29, 0.37, 0.39) * toss + V(0.27, -0.24, -0.18) * stagger
      face += V(0.08, -0.12, 0.19) * press + V(-0.13, -0.26, 0.23) * twitch
      jaw += 0.34 * blow + 0.14 * press + 0.23 * abs(twitch)
      blink = max(blink, max(pulse(t, 0, 2, 10, 18) * ease, 0.67 * press))
      crest.x += 0.36 * blow - 0.32 * toss + 0.19 * land
      flare -= 0.79 * toss - 0.58 * brace
      tail += V(-0.46, 0.27, 0.34) * toss + V(0.17, 0, -0.26) * stagger
      tip.z += 0.39 * twitch - 0.4 * land
      tuck = 0.86 * toss
      reach = -0.67 * toss
      lead += 0.53 * toss
      if !b.status && h >= 0 {
        // Sample the cartridge move at the first landing. Hold those
        // prints through the recoil, then bound home on a second arc.
        let contact, start, end: Float
        switch b.move {
        case .spark, .thunderShock: (contact, start, end) = (21, 23, 36)
        case .thunderbolt: (contact, start, end) = (19, 22, 35)
        case .bite: (contact, start, end) = (22, 23, 36)
        case .vitalThrow: (contact, start, end) = (22, 28, 37)
        case .cut: (contact, start, end) = (delay + 15, delay + 17, 36)
        case .scratch: (contact, start, end) = (delay + 11, delay + 13, 36)
        case .armThrust, .doubleKick, .bulletSeed:
          (contact, start, end) = (delay + 10, delay + 11, 37)
        default: (contact, start, end) = (16, 18, 35)
        }
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let forward = SIMD2<Float>(0.8, -0.6) * -b.side
        let x = dot(landed.position, SIMD2(forward.y, -forward.x)) * b.side
        let z = dot(landed.position, forward)
        let skip = smooth(h, delay + 1, contact)
        let home = b.knockout ? 0 : smooth(h, start, end)
        mark = V(x, 0, z) * (skip * (1 - home))
        let hop = min(1, length(landed.position) * 5)
        let catchFoot = 1 - smooth(h, contact - 4, contact)
        let free = min(1, catchFoot + smooth(h, start, start + 3))
        tuck *= catchFoot
        reach *= catchFoot
        air = max(0, lift - 0.045) * smooth(t, 0, 3) * ease * free
        air = max(air, (0.105 * arc(skip) + 0.084 * arc(home)) * hop)
        carry = smooth(air, 0, 0.065)
        if b.knockout { travel += (mark - travel) * smooth(h, contact - 4, contact + 5) }
      }
      if b.knockout {
        // Fold the hindquarters first, chest between the forepaws.
        // The nose and the last blue point settle after the body.
        fall = smooth(t, 6, 26)
        let wilt = smooth(t, 11, 31)
        shift += (V(0.034, -0.397, -0.04) - shift) * fall
        pelvis *= 1 - fall
        chest += (V(0.235, 0.07, -0.09) - chest) * fall
        neck += (V(1.14, 0.31, 0.12) - neck) * wilt
        face += (V(0.71, 0.38, 0.28) - face) * wilt
        crest.x += (0.28 - crest.x) * wilt
        jaw += (0.079 - jaw) * fall
        blink = max(blink, fall)
        flare -= 0.63 * fall
        tail += (V(-1.15, -0.27, -0.32) - tail) * wilt
        tip += (V(-0.62, 0, -0.21) - tip) * smooth(t, 15, 33)
        air *= 1 - fall
      }
    }

    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      // Short answering bark over a fallen foe. The trainer-facing
      // victory adds a turning leap and a play bow on the catch.
      let crouch = pulse(t, 0, 9, 10, 16) * w
      let rise = pulse(t, 10, 22, 31, 45) * w
      let bark = pulse(t, 17, 25, 29, 40) * w
      let bow = pulse(t, 34, 44, 46, jump ? 65 : 59) * w
      let wag = sin((t - 15) * 0.27) * pulse(t, 8, 24, 46, jump ? 73 : 59) * w
      coil(crouch)
      shift.y -= 0.067 * bow
      chest += V(-0.26, 0.18, 0.16) * rise + V(0.39, -0.17, -0.23) * bow
      neck.x += 0.29 * bow - 0.39 * rise
      face += V(-0.53, 0.26, 0.18) * bark + V(-0.08, 0.15, -0.24) * bow
      jaw += 0.46 * bark + 0.17 * bow
      flare += 0.91 * rise + 0.44 * bow
      crest.x -= 0.28 * bow - 0.17 * rise
      tail += V(0.34 * bow, 0.46 * wag, 0.24 * wag)
      tip.z += 0.52 * cos((t - 15) * 0.27) * (rise + bow)
      if jump {
        air += 0.28 * sin(.pi * smooth(t, 13, 39))
        tuck += 0.72 * rise
        lead += 0.83 * rise
      } else {
        paw += rise
        lead += 0.69 * rise
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 50, joints[7].name == "Head_07", joints[23].name == "LThigh_033",
      joints[39].name == "Crown", joints[49].name == "RLid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let actor: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 9, 56, 78)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      // Age freezes on a damage write. Release even an early, frozen
      // windup by the end of the independent display-time recovery.
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        busy = max(busy, smooth(b.impact, 0, 6))
        motion += (1 - motion) * smooth(b.impact, 0, 6)
        fadeLift = smooth(b.impact, 31, 44)
      }
    }
    let forward = SIMD2<Float>(0.8, -0.6) * actor
    let delta = V(dot(root.position, SIMD2(forward.y, -forward.x)), 0, dot(root.position, forward))
    let mirror = V(-actor, 1, 1)
    var travel = delta * mirror * motion
    var pose = Stance(event.tick, quiet: 1 - busy)
    if let b = shot {
      if b.side == actor {
        switch b.move {
        case .thunderWave, .thunderShock, .thunderbolt:
          pose.discharge(b, weight)
        default:
          if b.move.rawValue == "shock wave" {
            pose.discharge(b, weight)
          } else if b.ranged {
            pose.call(b, weight)
          } else {
            pose.hunt(b, weight, motion, &travel)
          }
        }
        if b.knockout {
          pose.celebrate(b.impact - (b.move == .absorb ? 68 : 28), 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        pose.defend(b, weight, &travel, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 {
        let unfold = 1 - smooth(t, -19, 0)
        pose.tuck = unfold
        pose.lead = -unfold
        pose.neck.x += 0.54 * unfold
        pose.face.x += 0.38 * unfold
        pose.tail.z -= 0.79 * unfold
        pose.coil(pulse(t, -5, 1, 2, hero ? 7 : 13))
      }
    }
    let yaw = root.yaw * motion
    if cheer > 0 {
      pose.celebrate(cheer, 1, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      root.tilt += 0.12 * (crouch - spring)
      root.lift += 0.28 * spring
      root.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
    }

    // Field applies tilt around ground zero *after* skinning. Undo that
    // and solve on a level floor. The hop is explicit, the KO dissolve
    // retains its own lift and scale, and the move still owns stage travel.
    let unpitch = Q(angle: -root.tilt, axis: right)
    let level = unpitch * Q(angle: yaw - root.yaw, axis: up)
    let offset = Q(angle: -root.yaw, axis: up).act(travel * mirror - delta)
    let correction = unpitch.act(offset - up * (root.lift * (1 - fadeLift)))
    return solve(joints, pose, -actor, yaw, travel * mirror, transform(level, .zero, correction))
  }

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Circle of intersection of the two reach spheres. Project the pole
  // into that circle to keep elbow and stifle on opposite sides.
  private static func hinge(
    _ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V, floor: Float = -.infinity
  ) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    var axis = radial / max(0.0001, length(radial))
    let along = (u * u - v * v + d * d) / (2 * d)
    let center = a + line * along
    let radius = sqrt(max(0, u * u - along * along))
    if center.y + axis.y * radius < floor {
      // On a deep fold, slide the elbow out around the reach circle,
      // preserving both bone lengths and the wrist print.
      let vertical = up - line * line.y
      let slope = max(0.0001, length(vertical))
      let high = vertical / slope
      let side = cross(line, high)
      let rise = min(1, max(-1, (floor - center.y) / max(0.0001, radius * slope)))
      let lateral = sqrt(1 - rise * rise) * (dot(side, axis) < 0 ? -1 : 1)
      axis = high * rise + side * lateral
    }
    return center + axis * radius
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Stance, _ near: Float, _ yaw: Float, _ travel: V, _ level: M
  ) -> [M] {
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let pelvis = turn(p.pelvis * angles)
    let ribs = turn(p.chest * angles)
    let throat = turn(p.neck * angles)
    let head = turn(p.face * angles)
    let mid = simd_slerp(pelvis, ribs, 0.5)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      m[i] = transform(q, pivot, point(m[j[i].parent], pivot))
    }
    // Start relative to the waist. Lower the entire frame to the shortest
    // available reach before solving any one leg. No stretched forearms.
    attach(4, mid)
    attach(5, ribs)
    attach(6, throat)
    attach(7, head)
    attach(8, head * turn(V(min(0.67, max(0, p.jaw)), 0, 0)))
    attach(9, ribs * turn(V(-0.07 + 0.23 * p.flare, 0, 0)))
    attach(22, pelvis)
    let crown = head * turn(0.64 * p.crest * angles)
    attach(39, crown)
    attach(40, crown * turn(0.48 * p.crest * angles))
    let root = pelvis * turn(p.tail * angles)
    let blade = root * turn(p.tip * angles)
    attach(37, root)
    attach(38, blade)
    attach(41, blade * turn((p.tip * 0.48 - p.tail * 0.13) * angles))
    var center = p.shift * mirror + up * p.air
    let unyaw = Q(angle: -yaw, axis: up)
    var feet = [(V, Q, Float)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? 1 : -1
      let lead = s * near
      let fore = i < 2
      let limb = [11, 17, 23, 30][i]
      let foot = limb + (fore ? 2 : 4)
      if fore {
        attach(limb - 1, ribs * turn(V(0.084 * p.reach, 0, s * 0.042)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let base = j[foot].pivot
      let pick = fore && lead > 0 ? p.paw : 0
      let fold = p.tuck * (fore ? 0.127 - 0.025 * lead : 0.084 + 0.016 * lead)
      let extensionLift = fore ? p.foreLift : p.hindLift
      let lift = extensionLift * (0.86 + 0.14 * lead)
      let height = max(0, p.air + lift + fold + 0.137 * pick + 0.044 * arc(p.fall))
      let split = 0.088 * lead * p.lead * smooth(height, 0, 0.055)
      let stride = (fore ? 0.195 : -0.182) * p.reach + split - 0.57 * lift
      let step = fore && lead > 0 ? 0.189 * p.step : 0
      let width = (fore ? 0.194 : 0.235) + p.fall * (fore ? 0.094 : 0.062)
      let z = fore ? 0.294 + 0.066 * lead : -0.438 - 0.057 * lead
      let print = V(s * width, base.y, z + step)
      let anchor = unyaw.act(print + p.mark * mirror - travel)
      var ankle = anchor + (print - anchor) * p.carry
      ankle.y += height
      ankle.z += stride + (fore ? 0.224 : -0.064) * p.fall
      let curl = (fore ? 0.32 : 0.54) * p.tuck + 0.34 * pick + 1.83 * lift
      let pitch = min(2.52 * height, max(-2 * height, curl - 1.37 * stride))
      let toe = turn(V(pitch, 0.106 * s - yaw * (1 - p.carry), 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.004
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let span = min(length(flat), total * 0.91)
      ankle -= flat * (1 - span / max(length(flat), 0.00001))
      let cap = ankle.y - socket.y + sqrt(total * total - span * span)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000016))
      feet.append((ankle, toe, pitch))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let a = 11 + i * 6
      let k = 23 + i * 7
      let extra = 42 + i * 4
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) -> Q {
        let u = j[end].pivot - j[link].pivot
        let q = Q(from: normalize(u), to: normalize(target - start))
        m[link] = transform(q, j[link].pivot, start)
        return q
      }
      let (wrist, hand, fold) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      let elbow = hinge(
        arm, wrist - center, upper, lower, V(s * (0.16 + 0.42 * p.fall), 0, -1),
        floor: 0.108 - center.y)
      _ = aim(a, a + 1, arm, elbow)
      _ = aim(a + 1, a + 2, elbow, wrist - center)
      attach(a + 2, hand)
      attach(a + 3, hand * turn(V(-0.43 * fold, 0, 0)))
      attach(a + 4, hand * turn(V(-0.3 * fold, 0, -s * 0.11 * p.flare)))

      // Digitigrade hind leg. First solve a virtual hip-to-hock link
      // that shortens with compression. Then open that triangle forward
      // to recover the stifle, leaving the long metatarsal pointing down.
      let (heel, foot, toe) = feet[i + 2]
      let hip = point(m[22], j[k].pivot)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 4].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.017, 0.155 + 0.328 * d))
      let hock = hinge(hip, heel - center, virtual, cannon, V(s * 0.11, 0, -1))
      // A fixed forward pole reverses the knee when the hock comes
      // level with the hip. Carry the flexion plane around with the leg.
      let bend = cross(hock - hip, right) + right * (s * (0.048 + 0.072 * p.fall))
      let knee = hinge(hip, hock, thigh, shin, bend)
      let femur = aim(k, k + 1, hip, knee)
      _ = aim(k + 1, k + 2, knee, hock)
      let shank = aim(k + 2, k + 4, hock, heel - center)
      attach(k + 3, shank * turn(V(0.12 * p.flare, 0, s * 0.097 * p.tuck)))
      attach(k + 4, foot)
      attach(k + 5, foot * turn(V(-0.17 * toe, 0, 0)))
      attach(k + 6, foot * turn(V(-0.36 * toe, 0, 0)))
      let mantle = simd_slerp(pelvis, femur, 0.26)
      attach(extra, mantle * turn(V(-0.066 * p.flare, 0, -0.087 * s * p.flare)))
      attach(extra + 1, ribs * turn(V(-0.11 * p.flare, 0.24 * s * p.flare, 0)))
      for lid in 0...1 {
        m[extra + 2 + lid] = m[7]
        let dy = (lid == 0 ? -1 : Float(1)) * 0.072 * p.blink
        m[extra + 2 + lid].columns.3 += SIMD4(head.act(up * dy), 0)
      }
    }
    var base = level
    base.columns.3 += level * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
