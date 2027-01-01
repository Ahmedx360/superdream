import simd

// Rescue actor 283. +Z is the nose. Angles are pitch, yaw, bank in radians.
// Compose in a level frame so the hands can plant even when BattleBeat tilts
// the draw. Travel, the jump arc, and the faint dissolve stay with the beat.
enum MudkipRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: up) * Q(angle: v.x, axis: right) * Q(angle: v.z, axis: front)
  }

  private struct Stance {
    // Positive lateral values are toward the camera until the final reflection.
    var shift, hips, chest, head: V
    var jaw, flare: Float
    var crest, tail: V
    var bend, wave: Float
    var roll: Float = 0
    var travel: Float = 0
    // Paw goals relative to bind, near and far. W is toe pitch.
    var hands = [SIMD4<Float>](repeating: .zero, count: 2)
    var feet = [SIMD4<Float>](repeating: .zero, count: 2)

    init(_ time: Float, _ quiet: Float, _ hero: Bool) {
      let breath = sin(3.75 * time)
      let lag = sin(3.75 * time - 0.9)
      let sway = sin(1.97 * time)
      // A quick double take, with the near paw held just off the ground.
      let look = smooth(sin(1.34 * time - 0.7), 0.57, 0.98) * quiet
      let pip = look * sin(12 * time)
      shift = V(0.008 * sway - 0.018 * look, -0.008 + 0.008 * breath, 0.007 * lag)
      hips = V(0.024 * lag, 0.046 * sway, -0.017 * sway)
      chest = V(-0.041 * breath - 0.036 * look, -0.034 * sway, 0.022 * sway)
      let glance: Float = hero ? 0.83 : 0.29
      head = V(
        -0.097 - 0.066 * lag + 0.056 * pip, 0.07 - 0.1 * sway + glance * look,
        -0.065 * sway - 0.24 * look + 0.038 * pip)
      jaw = -0.32 + 0.046 * lag + 0.16 * look + 0.06 * pip
      flare = 0.11 * breath + 0.31 * look
      crest = V(-0.062 + 0.115 * breath, 0.12 * sway, 0.12 * look + 0.05 * lag)
      bend = 0.095 * lag - 0.15 * pip
      tail = V(0.27 + 0.09 * lag, 0.43 * sin(4.87 * time) - 0.14 * look, 0.065 * sway)
      wave = 0.34 * sin(4.87 * time - 1.26) + 0.18 * look
      hands[0] = SIMD4(0.015, 0.055, 0.053, 0.29) * look
    }

    mutating func emerge(_ t: Float, _ end: Float) {
      // The ball's burst ends on t = 0. Unfurl on the way down, fan last.
      let air = 1 - smooth(t, -10, 0)
      let tuck = 1 - smooth(t, -23, -11)
      let catchWeight = smooth(t, -6, 1) * (1 - smooth(t, 1, end))
      let rebound = smooth(t, 0, end)
      let flick = sin(.pi * rebound)
      shift.y -= 0.053 * catchWeight
      hips.x += 0.17 * air
      chest.x += -0.2 * air + 0.062 * catchWeight
      head += V(-0.23, 0.23, -0.18) * air + V(0.48, -0.34, 0.29) * tuck
      head.x += 0.32 * catchWeight - 0.18 * flick
      jaw += 0.34 * air - 0.11 * catchWeight
      flare += 0.86 * air - 0.7 * tuck
      crest.x += -0.51 * tuck + 0.27 * catchWeight
      // Let the sail flex past the head flick, then settle before idle takes over.
      let trail = rebound * rebound * (1 - rebound)
      bend += 0.36 * flick + 0.45 * trail - 0.21 * air
      tail.x += -0.33 * air + 0.38 * catchWeight
      tail.y += 0.62 * tuck
      wave -= 0.5 * air
      for i in 0...1 {
        let reach: Float = i == 0 ? 1 : 0.68
        hands[i] += SIMD4(0.049, 0.071, 0.119, -0.53) * (air * reach)
        hands[i] += SIMD4(-0.04, 0.043, -0.16, 1.08) * tuck
        feet[i] += SIMD4(0.037, 0.071, -0.091, 0.67) * air
      }
    }

    mutating func strike(_ beat: BattleBeat, _ hero: Bool, _ target: Int32, _ weight: Float) {
      let t = beat.performanceAge
      let hit = beat.impact
      let path = MoveTimeline(age: t, hit: hit)
      let staying = weight * (1 - beat.finish)
      let ready = path.envelope(.announce, 17, 84, 92, 118) * staying
      let run = !hero && beat.move == .tackle
      let charge = smooth(t, 94, 134) * staying
      let cycle = beat.gait
      let gait = run ? beat.gallop * weight : 0
      let bound = (1 - cos(cycle)) * 0.5 * gait
      let snap = smooth(beat.contact ?? 0, 0, run ? 5 : 4)
      let leap = run ? bound : path.envelope(.announce, 107, 137, 149, 176) * staying * (1 - snap)
      let drive = snap * staying
      let approach = charge * (1 - snap)
      let back = sin(.pi * beat.finish)
      let land = beat.landing
      let rake = beat.move == .scratch ? approach : 0
      let jolt = path.envelope(.hit, 0, 4, 5, 13)

      // Rock back on the haunches, pull the sail upright, then break low.
      shift += V(-0.018, -0.048, -0.046) * ready
      shift.y -= 0.022 * approach + 0.04 * land
      shift.z += 0.034 * drive
      hips += V(-0.068, 0.12, 0.06) * ready + V(-0.14, -0.11, -0.11) * leap
      chest += V(0.071, -0.16, -0.05) * ready + V(-0.17, 0.13, 0.14) * leap
      chest += V(0.13, -0.21, -0.16) * drive + V(-0.21, 0.09, 0.1) * back
      head += V(0.29, 0.1, -0.14) * ready + V(0.37, -0.11, 0.12) * approach
      head += V(-0.23, 0.12, 0.11) * leap + V(0.39, -0.19, -0.25) * drive
      head += V(-0.27, 0.22, 0.24) * back + V(0.25, -0.09, -0.11) * land
      head += V(-0.28, -0.28, 0.31) * rake
      jaw += -0.1 * ready + 0.22 * leap - 0.13 * drive + 0.19 * back
      flare += 0.72 * ready - 0.94 * charge + 0.88 * jolt
      crest.x += 0.2 * ready - 0.53 * charge + 0.36 * jolt + 0.25 * back
      bend += -0.28 * leap + 0.44 * path.envelope(.hit, 2, 9, 10, 20) - 0.17 * land
      tail.x += 0.47 * ready - 0.12 * leap + 0.35 * drive + 0.3 * land
      tail.y += -0.56 * ready + 0.48 * charge - 0.69 * back
      wave += 0.44 * leap - 0.66 * jolt + 0.29 * land

      // The two battle paths are different. A single spring for the ally,
      // low bounding strides for the foe, then the HP-confirmed shove.
      if run {
        hips.x += 0.14 * sin(cycle) * gait
        head.x += 0.115 * sin(cycle - 0.48) * gait
        chest.z += 0.13 * sin(cycle * 0.5) * gait
        tail.y -= 0.43 * sin(cycle * 0.5 - 0.8) * gait
      }
      // Gather in diagonal pairs on the backward step before springing.
      let lift = path.envelope(.announce, 24, 38, 42, 59)
      let trail = path.envelope(.announce, 48, 65, 68, 83)
      let pick = (run ? 0.43 : 1) * staying
      for i in 0...1 {
        let s: Float = i == 0 ? 1 : -1
        let stride = run ? -sin(cycle + s * 0.46) * gait : s * leap
        hands[i] += SIMD4(0.012, 0.044, -0.039, 0.31) * (pick * (i == 0 ? lift : trail))
        feet[i] += SIMD4(0.017, 0.038, -0.031, 0.28) * (pick * (i == 0 ? trail : lift))
        hands[i] += SIMD4(0.035, 0.072, 0.068, 0.19) * leap
        hands[i] += SIMD4(0, 0, 0.086, -0.65) * stride
        feet[i] += SIMD4(0.032, 0.049, -0.084, 0.7) * leap
        feet[i] += SIMD4(0, 0.009, -0.035, 0.19) * stride
        if run {
          hands[i].y += 0.041 * abs(stride)
          feet[i].y += 0.022 * abs(stride)
        }
        hands[i] += SIMD4(0.044, 0.046, -0.068, 0.55) * drive
        hands[i] += SIMD4(0.034, 0.066, 0.071 * s, 0.39) * back
        feet[i] += SIMD4(0.024, 0.044, 0.059 * s, -0.34) * back
      }
      hands[0] += SIMD4(0.057, 0.086, 0.075, -0.62) * rake * (1 - 0.7 * leap)
      if beat.move == .tackle {
        // Zigzagoon's muzzle projects 0.86 units from its mark. Keep
        // daylight between noses until contact, then follow its recoil.
        let long = target == 288
        let hold: Float = hero ? (long ? 0.56 : 0.33) : 0.1
        let reach: Float = long ? -0.43 : 0.006
        travel = reach * drive - hold * approach * smooth(t, 114, 166)
        if long { travel += 0.17 * path.envelope(.hit, 3, 8, 9, 17) }
        if run {
          // Save the last paw length for the foe's delayed impact frame.
          travel -= 0.15 * sin(.pi * smooth(beat.contact ?? 0, 0, 5))
        }
      }
    }

    mutating func call(_ beat: BattleBeat, _ weight: Float) {
      let growl = beat.move == .growl
      let inhale = beat.timeline.envelope(.announce, 12, 49, 51, 73) * weight
      let release = beat.move == .absorb ? 0 : smooth(beat.impact, 0, 24)
      let force = beat.force * weight * (1 - release)
      var bark: Float = 0
      var echo: Float = 0
      if growl {
        // Growl is planted. Bring the chest through over the far hand.
        travel = -0.17 * force
        // Puff the gills before each of the three rings leaves the mouth.
        for i in 0..<3 {
          let t = beat.age - Float(59 + 24 * i)
          bark += smooth(t, -4, 5) * (1 - smooth(t, 6, 18)) * weight
          echo += smooth(t, 2, 11) * (1 - smooth(t, 12, 24)) * weight
        }
      }
      shift += V(-0.015, -0.039, -0.027) * inhale
      shift.z += 0.023 * force
      chest.x += 0.11 * inhale - 0.052 * force
      head += V(0.28, 0.32, -0.14) * inhale + V(-0.12, 0.095, 0.08) * force
      head.x += 0.095 * echo - 0.20 * bark
      jaw += -0.12 * inhale + 0.17 * force + 0.23 * bark - 0.081 * echo
      flare += -0.51 * inhale + 0.43 * force + 0.72 * bark
      crest += V(0.19 * inhale - 0.27 * bark, 0.14 * echo, -0.12 * force)
      bend += 0.22 * bark - 0.38 * echo
      tail.x += 0.41 * inhale + 0.29 * bark
      wave += 0.41 * echo - 0.15 * inhale
      hands[0] += SIMD4(0.02, 0.063, 0.06, -0.31) * bark
    }

    mutating func defend(_ beat: BattleBeat, _ weight: Float) {
      let hit = beat.impact
      let brace = beat.ranged ? beat.pressure : smooth(beat.performanceAge, 77, 152)
      let duck = brace * weight * (1 - smooth(hit, 0, 6))
      let shock = beat.timeline.envelope(.hit, 0, 4, 6, 16)
      let fling = beat.timeline.envelope(.hit, 2, 8, 9, 18)
      let catchWeight = beat.timeline.envelope(.hit, 10, 16, 17, 25)
      let hop = beat.knockout ? 0 : beat.timeline.envelope(.hit, 17, 26, 27, 34)
      let land = beat.knockout ? 0 : beat.timeline.envelope(.hit, 27, 32, 32, 37)
      let shake = beat.ranged ? sin(beat.age * 0.57) * duck : 0
      shift += V(-0.01, -0.035, -0.023) * duck + V(0.015, -0.046, -0.014) * catchWeight
      shift.y -= 0.029 * land
      chest.x += 0.063 * duck - 0.27 * fling + 0.066 * catchWeight
      hips += V(-0.19, 0.11, 0.12) * fling
      head += V(beat.ranged ? -0.19 : 0.21, 0.14, 0.18) * duck
      head += V(-0.52, -0.41, -0.33) * shock + V(0.32, 0.2, 0.24) * catchWeight
      head += V(-0.16, -0.1, -0.13) * hop + V(0.15, 0.03, 0.08) * land
      head.y += 0.065 * shake
      jaw += -0.088 * duck + 0.38 * shock + 0.088 * hop
      flare += -0.74 * duck - 0.9 * fling + 0.23 * shake
      crest.x += -0.41 * duck + 0.46 * shock - 0.43 * fling
      bend += 0.38 * shock - 0.58 * fling + 0.29 * catchWeight
      tail.x += 0.21 * duck - 0.068 * fling + 0.35 * catchWeight
      tail.y += 0.2 * duck - 0.71 * shock + 0.31 * hop
      wave += 0.69 * fling - 0.36 * catchWeight
      for i in 0...1 {
        let s: Float = i == 0 ? 1 : -1
        hands[i] += SIMD4(0.067, 0.083, 0.115, -0.68) * fling
        feet[i] += SIMD4(0.027, 0.07, -0.055 * s, 0.45) * fling
        hands[i] += SIMD4(0.022, 0.046, -0.068 * s, 0.38) * hop
        feet[i] += SIMD4(0.024, 0.038, 0.05 * s, -0.18) * hop
      }
      if beat.knockout {
        let slack = smooth(hit, 11, 24)
        roll = 1.48 * smooth(hit, 14, 33) - 0.12 * beat.timeline.envelope(.hit, 33, 38, 39, 46)
        head += (V(0.29, 0.25, -0.27) - head) * slack
        jaw += (-0.41 - jaw) * slack
        crest += (V(-0.67, -0.15, -0.34) - crest) * slack
        bend += (-0.39 - bend) * slack
        tail += (V(0.16, 0.08, -0.1) - tail) * slack
        wave *= 1 - slack
        flare -= 0.84 * slack
        hands[0] += SIMD4(0, 0.06, 0.06, 0.63) * slack
        feet[0] += SIMD4(0, 0.037, -0.066, 0.68) * slack
      }
    }
  }

  // Only the t6 chunk. Each tile on the 2 x 4 sheet contains both eyes.
  // The final tile is unused.
  static func eyeOffset(_ species: Int32, _ event: Encounter) -> SIMD2<Float> {
    let focus = SIMD2<Float>(0.5, 0)
    let heavy = SIMD2<Float>(0, 0.25)
    let happy = SIMD2<Float>(0.5, 0.25)
    let shut = SIMD2<Float>(0, 0.5)
    let worry = SIMD2<Float>(0.5, 0.5)
    let wince = SIMD2<Float>(0, 0.75)
    if event.inBattle {
      let hero = event.ally.species == species
      if let beat = event.shot {
        let hit = beat.impact
        if (beat.side > 0) != hero {
          if hit >= 0 {
            if hit < 10 { return wince }
            if beat.knockout { return shut }
            if hit < 18 { return heavy }
          } else if !beat.targetsSelf && beat.resolve < 0.8 {
            if beat.pressure > 0.56 { return wince }
            if beat.pressure > 0.13 || (!beat.ranged && beat.launch > 0.4) { return worry }
          }
        } else if beat.resolve < 0.8 && beat.performanceAge > 32 && hit < 12 {
          return beat.move == .growl && beat.age < 57 ? shut : focus
        }
      } else if hero && event.sending {
        return event.throwTime < 74 ? happy : .zero
      } else if !hero, let age = event.foeThrow, age < 52 {
        return happy
      }
    }
    switch (event.tick + 49) % 197 {
    case 0, 1, 6: return heavy
    case 2...5: return shut
    default: return .zero
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 31, joints[5].name == "Crest", joints[21].name == "LGill" else {
      return Array(repeating: matrix_identity_float4x4, count: joints.count)
    }
    let hero = event.inBattle && event.ally.species == species
    let actor: Float = hero ? 1 : -1
    let time = Float(event.tick) / 60
    let beat = event.inBattle ? event.shot : nil
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var busy: Float = 0
    if let beat {
      beat.apply(&root, actor: actor)
      // Fade anticipation on timeout too, even if damage never arrives.
      var end: Float = beat.status ? beat.statusDuration : 264
      if beat.move == .absorb { end = 426 }
      if beat.move == .rockThrow || beat.move == .rockTomb { end = 382 }
      weight = beat.missed ? 1 - beat.resolve : 1 - smooth(beat.age, end - 47, end - 1)
      busy = weight * smooth(beat.age, 0, 27) * (1 - smooth(beat.impact, 19, 37))
      if beat.knockout && beat.side != actor { busy = max(busy, smooth(beat.impact, 0, 9)) }
    } else if hero && event.sending {
      busy = 1 - smooth(event.throwTime, 76, 86)
    } else if event.inBattle && !hero, let age = event.foeThrow {
      busy = 1 - smooth(Float(age), 54, 70)
    }
    var pose = Stance(time, 1 - busy, hero)
    if let beat {
      if beat.side != actor {
        pose.defend(beat, weight)
      } else if beat.ranged {
        pose.call(beat, weight)
      } else {
        pose.strike(beat, hero, hero ? event.foe.species : event.ally.species, weight)
      }
    } else if hero && event.sending {
      pose.emerge(event.throwTime - 79, 7)
    } else if event.inBattle && !hero, let age = event.foeThrow, age >= 32 {
      pose.emerge(Float(age - 57), 13)
    }
    return solve(joints, pose, -actor, time, root.tilt)
  }

  private static func solve(
    _ joints: [RescueJoint], _ p: Stance, _ near: Float, _ time: Float, _ tilt: Float
  ) -> [simd_float4x4] {
    let mirror = V(1, near, near)
    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    func socket(_ i: Int) -> V {
      let v = result[joints[i].parent] * SIMD4(joints[i].pivot, 1)
      return V(v.x, v.y, v.z)
    }
    // Absolute orientations, with every child's origin on the parent's socket.
    func place(_ q: Q) {
      let i = result.count
      let center = i == 0 ? joints[0].pivot + p.shift * V(near, 1, 1) : socket(i)
      var m = simd_float4x4(q)
      m.columns.3 = SIMD4(center - q.act(joints[i].pivot), 1)
      result.append(m)
    }
    let hips = turn(p.hips * mirror)
    let chest = turn(p.chest * mirror)
    let head = turn(p.head * mirror)
    place(hips)
    place(chest)
    place(head)
    let jaw = head * turn(V(min(0.06, max(-0.46, p.jaw)), 0, 0))
    place(jaw)
    place(jaw * turn(V(-0.11 * (p.jaw + 0.35) + 0.025 * sin(time * 7.5), 0, 0)))
    let crest = head * turn(p.crest * mirror)
    let sail = crest * turn(V(p.bend, 0, -0.43 * p.crest.z * near))
    place(crest)
    place(sail)
    place(sail * turn(V(0.47 * p.bend, 0.086 * sin(time * 3.75 - 1.3) * near, 0)))

    let tail = turn(p.tail * mirror)
    let fan = tail * turn(V(0.07 * sin(time * 3.75 - 1.1), p.wave, -0.24 * p.wave) * mirror)
    place(tail)
    place(fan)
    place(fan * turn(V(0.025, 0.45 * p.wave, 0.16 * p.wave) * mirror))

    // The elbow folds back and the knee folds forward. A slight lateral
    // offset keeps the fleshy inside of each leg clear of the belly.
    func leg(_ goal: SIMD4<Float>, _ side: Float, _ fore: Bool) {
      let i = result.count
      let a = socket(i)
      let u = joints[i + 1].pivot - joints[i].pivot
      let v = joints[i + 2].pivot - joints[i + 1].pivot
      let reach = joints[i + 2].pivot + V(side * goal.x, goal.y, goal.z) - a
      let axis = normalize(reach)
      let pole = V(0.32 * side, 0, fore ? -1 : 1)
      let bend = normalize(pole - dot(axis, pole) * axis)
      let d = min(length(reach), length(u) + length(v) - 0.0002)
      let along = (d * d + length_squared(u) - length_squared(v)) / (2 * d)
      let upper = along * axis + sqrt(max(0, length_squared(u) - along * along)) * bend
      place(Q(from: normalize(u), to: normalize(upper)))
      place(Q(from: normalize(v), to: normalize(axis * d - upper)))
      place(turn(V(goal.w, 0, 0)))
    }
    for s: Float in [-1, 1] {
      let i = s == near ? 0 : 1
      let ripple = sin(time * 7.5 + 1.4 * s)
      let spread = p.flare + 0.12 * ripple
      let gill = head * turn(V(0, s * (0.14 - 0.46 * spread), s * 0.1 * spread))
      place(gill)
      place(gill * turn(V(0.13 * ripple, -0.19 * s * spread, 0.34 * s * spread)))
      place(gill * turn(V(0, -0.25 * s * spread, 0.11 * ripple)))
      place(gill * turn(V(-0.14 * ripple, -0.13 * s * spread, -0.32 * s * spread)))
      leg(p.hands[i], s, true)
      leg(p.feet[i], s, false)
    }
    // Tip over the planted hind foot, then let the hip and cheek take
    // weight together. The cheek is much wider than the hindquarters.
    let down = smooth(p.roll, 0.66, 1.43)
    let fall = Q(angle: -0.28 * down, axis: right) * Q(angle: near * p.roll, axis: front)
    let level = Q(angle: -tilt, axis: right)
    var base = simd_float4x4(level * fall)
    let support = 0.0005 + 0.18 * sin(p.roll) + 0.026 * down
    base.columns.3 = SIMD4(level.act(V(0, support, p.travel)), 1)
    return result.map { base * $0 }
  }
}
