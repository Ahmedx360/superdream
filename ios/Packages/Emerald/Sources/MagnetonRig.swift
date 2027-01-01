import simd

// The three balls have different bind frames. The lower eyes look 16 degrees
// outwards, their crown screws point into the top ball, and the two low
// magnets are already rolled almost edge-on to each other.
enum MagnetonRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0)
  private static let y = V(0, 1, 0)
  private static let z = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }

  private static func place(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Fork angles are azimuth out from twelve o'clock, sweep towards the
  // lens, and roll about the bridge. A/B are left/right on the leader
  // and wing/keel on the two lower units.
  private struct Unit {
    var offset: V
    var face = V.zero
    var a: V
    var b: V
    var screws = V.zero
    var gaze = V2.zero
    var size: Float = 1
    var blink: Float = 0

    mutating func aim(_ w: Float, _ pose: V, _ first: V, _ second: V) {
      face += (pose - face) * w
      a += (first - a) * w
      b += (second - b) * w
    }
  }

  private struct Trio {
    var unit = [
      Unit(offset: V(-0.008, 0.318, 0.038), a: V(0.95, 0.23, 0.04), b: V(1.02, 0.27, -0.12)),
      Unit(offset: V(0.319, -0.132, -0.019), a: V(1.29, 0.01, 0.13), b: V(3.23, 0.30, -0.07)),
      Unit(offset: V(-0.321, -0.157, -0.025), a: V(1.38, 0.04, -0.11), b: V(3.22, 0.28, 0.06))
    ]
    var center = V(0, 1.055, 0)
    var angles = V.zero
    var strike: Float = 0
    var down: Float = 0
    var hop: Float = 0
    var plant: Float = 0
    var landing = V2.zero
    let side: Float
    var lead: Int { side > 0 ? 1 : 2 }
    var trail: Int { 3 - lead }

    init(_ tick: Int, _ sign: Float, _ free: Float) {
      side = sign
      // A short repulsion kick followed by a long drifting apex. The
      // upper ball rises first. The other two catch it from below.
      let phase = Float(tick % 137) * (2 * .pi / 137)
      let coast = sin(phase) + 0.22 * sin(2 * phase - 0.53)
      let bank = sin(Float(tick % 251) * (2 * .pi / 251))
      let drift = sin(phase - 0.73)
      let t = Float(tick % 463)
      let peek = pulse(t, 28, 44, 59, 88)
      let answer = pulse(t, 61, 76, 92, 114)
      let check = pulse(t, 195, 222, 242, 272)
      let click = pulse(t, 218, 226, 227, 238) - pulse(t, 249, 258, 259, 268)
      center += V(0.068 * bank, 0.086 * coast, 0.043 * drift) * (0.16 + 0.84 * free)
      center.y += (0.043 * peek - 0.084 * check) * free
      angles = V(0.058 * drift, 0.22 + 0.119 * bank, -0.095 * bank)
      angles += V(-0.09, 0.29, -0.19) * peek + V(0.18, -0.32, 0.24) * check
      angles *= free
      for i in 0...2 {
        let s: Float = i == 1 ? 1 : -1
        let top = i == 0
        let lag = sin(phase - Float(i) * 0.64)
        let push = cos(phase - Float(i) * 0.53)
        let blink = t - [Float(0), 9, 15][i]
        let wink = pulse(blink, 123, 126, 128, 133) + pulse(blink, 354, 357, 358, 364)
        var u = unit[i]
        if top {
          u.offset += V(0.024 * bank, 0.033 * push, 0.05 * peek) * free
          u.face = V(0.064 - 0.085 * lag, 0.11 * bank, -0.081 * drift)
          u.face += V(-0.23, 0.31, -0.21) * peek + V(0.18, 0.08, 0.14) * answer
          u.a += V(-0.076 * push, 0.112 * drift, 0.28 * lag) * free
          u.b += V(0.058 * drift, -0.13 * push, -0.33 * drift) * free
          u.a += V(-0.14, 0.32, 1.19) * (peek * free)
          u.b += V(0.16, -0.29, -0.85) * (answer * free)
          u.gaze.x = 0.095 * (pulse(t, 20, 25, 45, 66) - pulse(t, 61, 66, 89, 101))
          u.gaze.y = 0.056 * peek - 0.082 * answer
          u.size += (0.27 * peek - 0.23 * check) * free
          u.screws.x = 0.54 * lag + 1.62 * peek - 1.13 * answer
        } else {
          let look = i == 1 ? answer : check
          u.offset += V(s * (0.018 * lag + 0.048 * look), 0.018 * push, 0.04 * lag) * free
          u.face = V(-0.084 * push, -s * (0.145 + 0.073 * bank), s * 0.063 * lag)
          u.face += V(-0.25, -s * 0.27, s * 0.13) * look
          u.a += V(0.12 * lag, -0.17 * push, 0.36 * drift) * free
          u.b += V(-0.09 * lag, 0.15 * push, 0.29 * lag) * free
          u.a += V(-0.26, 0.39, 0.95) * (look * free)
          // One polarity check. The opposite wing answers a beat late.
          let flip = i == 2 ? pulse(t, 203, 228, 246, 266) : pulse(t, 231, 246, 251, 277)
          u.a.z += (i == 2 ? 1.86 * flip + 0.28 * click : -1.37 * flip) * free
          u.b.x -= 0.27 * look * free
          u.gaze = V2(-s * 0.077 * look, 0.076 * look - 0.037 * lag)
          u.size += (0.33 * look - 0.22 * flip) * free
          u.screws.x = -0.46 * push + 0.73 * look
        }
        u.face *= free
        u.screws.y = 0.36 * push + 0.66 * click
        u.screws.z = -0.29 * lag - 0.75 * peek
        u.screws *= free
        u.gaze *= free
        u.blink = free * max(wink, top ? 0.35 * check : 0.22 * answer)
        unit[i] = u
      }
    }

    mutating func emerge(_ t: Float, _ span: Float) {
      let fold = 1 - smooth(t, 4, span - 2)
      let catchAir = pulse(t, span - 9, span, span + 1, span + 11)
      angles += V(0.57, -side * 1.32, side * 1.85) * fold
      angles.z -= side * 0.23 * catchAir
      center.y -= 0.20 * catchAir
      for i in 0...2 {
        let delay = t - 2 * Float(i)
        let unfold = 1 - smooth(delay, 8, span)
        unit[i].a.y -= 1.11 * unfold
        unit[i].b.y -= 1.04 * unfold
        unit[i].a.z += 1.57 * unfold - 0.56 * catchAir
        unit[i].b.z -= 1.67 * unfold
        unit[i].screws.x -= 2.7 * unfold
        unit[i].blink = max(unit[i].blink, 1 - smooth(delay, 8, 15))
      }
    }

    // Roll the whole triangle behind one wing. Spark makes the short,
    // charged pass on the six-tick HP clock. Tackle takes the longer arc.
    mutating func ram(_ b: BattleBeat, _ weight: Float) {
      let spark = b.move == .spark
      let t = b.performanceAge
      let h = b.impact
      let arrival: Float = spark ? 6 : side < 0 ? 5 : 3
      let advance = spark ? smooth(t, 32, 77) : smooth(t, 93, 172)
      let run = smooth(b.contact ?? 0, 0, arrival)
      let after = h - (spark ? 6 : side > 0 ? 3 : 0)
      let ready = weight * (1 - run)
      let wind = (spark ? pulse(t, 5, 28, 32, 56) : pulse(t, 12, 67, 84, 125)) * ready
      let race = (spark ? pulse(t, 28, 51, 54, 75) : pulse(t, 80, 123, 136, 172)) * ready
      let hold = ready * advance
      let slam = run * (1 - smooth(after, 2, 17))
      let swing = hold + slam
      let brake = pulse(after, 4, 14, 15, 23)
      let settle = pulse(after, 15, 22, 23, 30)
      let curl = pulse(t, 85, 128, 149, 207) * hold
      let arc = spark ? sin(t * 0.34) * (wind + hold) : 0
      strike = run * (1 - smooth(after, 1, 10))
      center += V(-0.16 * side, -0.094, -0.21) * wind
      center += V(0.21 * side, 0.19, -0.12) * race
      center += V(-0.11 * side, -0.066, spark ? 0.59 : 0.97) * hold
      center += V(0, -0.08, 1.24) * slam
      center += V(-0.26 * side, 0.19, 0.16) * brake + V(0, -0.12, -0.12) * settle
      angles += V(-0.27, side * 0.69, side * 0.38) * wind
      angles += V(0.35, -side * 0.17, side * 0.24) * race
      angles += V(0.14, -side * 1.02, -side * 0.33) * swing
      angles.z -= side * (spark ? 0.13 : 0.32) * slam
      angles += V(-0.21, side * 0.31, side * 0.39) * brake
      angles.x += 0.22 * settle
      angles.z += side * (0.18 * curl + 0.044 * arc)
      unit[lead].aim(wind, V(-0.19, side * 0.15, 0), V(1.17, -0.74, -1.24), V(2.82, -0.51, 0.4))
      unit[trail].aim(wind, V(0.23, -side * 0.16, 0), V(1.51, 0.39, 0.76), V(3.12, 0.44, -0.81))
      unit[lead].aim(swing, V(0, -side * 0.14, 0), V(1.47, 0.40, 0.13), V(2.73, -0.55, -0.89))
      unit[trail].aim(swing, V(-0.18, side * 0.27, 0), V(1.1, -0.69, 0.94), V(3.07, -0.39, 0.58))
      unit[lead].a.z += 0.33 * arc + 0.75 * hold - 0.94 * brake
      unit[trail].a.z += 1.52 * curl - 0.21 * arc
      unit[trail].a.y += 0.86 * brake
      unit[0].face.y += side * (0.53 * swing - 0.42 * wind)
      unit[0].a += V(-0.21, -0.59, -1.12) * swing
      unit[0].b += V(-0.18, -0.70, 1.27) * swing
      unit[0].screws.x += 2.4 * wind - 1.82 * swing + 0.63 * brake
      unit[lead].blink = max(unit[lead].blink, 0.32 * hold + 0.94 * slam)
      unit[trail].size += 0.35 * brake
      unit[0].gaze.x += side * (0.087 * swing - 0.076 * wind)
      if spark {
        // The three ridges of current gather round the shoulder.
        // Lead with the far keel, then flare the forks on the backwash.
        let charge = hold + wind
        unit[0].a += V(0.36, 0.53, 1.28) * charge
        unit[0].b += V(0.29, 0.41, -1.08) * charge
        unit[trail].b += V(-0.56, 0.31, -1.17) * charge
        unit[trail].offset.x -= side * 0.069 * charge
        unit[lead].screws += V(1.97, -0.71, 0.54) * (charge - brake)
        unit[0].a.z += 1.28 * brake
        unit[0].b.z -= 1.31 * brake
        angles.z += side * (0.31 * race - 0.24 * wind)
      }
      if b.missed {
        let skid = pulse(b.age, 77, 107, 111, 143)
        angles += V(0.21, -side * 0.81, -side * 0.64) * skid
        center += V(side * 0.33, 0.08, 0.62) * skid
        unit[trail].a.z += 1.42 * skid
      }
    }

    // One pair of poles fires at a time. WaveFork emits at 45/64/83,
    // and the jaws close around the target 58 ticks after each launch.
    mutating func wave(_ t: Float, _ weight: Float) {
      let wind = pulse(t, 5, 31, 34, 49) * weight
      let cage = pulse(t, 77, 105, 155, 193) * weight
      let trip = pulse(t, 151, 156, 158, 167) * weight
      center.y -= 0.15 * wind + 0.09 * trip
      angles += V(0.17, -side * 0.23, side * 0.39) * wind
      unit[0].screws.x += 2.38 * wind - 1.69 * cage
      for (k, i) in [lead, trail, 0].enumerated() {
        let u = t - Float(k) * 19
        let s: Float = i == 1 ? 1 : i == 2 ? -1 : side
        let ready = pulse(u, 14, 31, 33, 45) * weight
        let deliver = pulse(u, 32, 45, 46, 61) * weight
        let latch = pulse(u, 92, 103, 106, 120) * weight
        let recoil = pulse(u, 46, 55, 56, 73) * weight
        var ball = unit[i]
        ball.offset.z += 0.125 * deliver - 0.067 * ready - 0.062 * recoil
        ball.face += V(-0.24, s * 0.17, -s * 0.18) * ready
        ball.face += V(0.17, -s * 0.23, s * 0.16) * deliver
        ball.a += V(-0.22, -0.54, -0.74) * ready
        ball.b += V(-0.23, -0.48, 0.68) * ready
        ball.a += V(-0.17, 0.85, 1.07) * deliver
        ball.b += V(-0.13, i == 0 ? 0.69 : 0.40, -1.23) * deliver
        ball.a.z += 1.36 * cage + 0.34 * latch
        ball.b.z -= 1.23 * cage + 0.39 * trip
        ball.screws.y += 0.91 * latch - 0.8 * deliver
        ball.blink = max(ball.blink, 0.39 * deliver + 0.57 * latch)
        ball.size += 0.34 * ready - 0.26 * cage
        unit[i] = ball
        angles.z -= 0.23 * s * deliver
        center.z -= 0.073 * recoil
      }
    }

    // The resonators wind out of phase, then ring down at different
    // rates. Supersonic passes the note round all three. SonicBoom
    // closes both sides at once and holds until the confirmed result.
    mutating func sound(_ b: BattleBeat, _ name: String, _ weight: Float) {
      let t = b.age
      let boom = name == "sonicboom"
      let shriek = name == "screech" || name == "metalsound"
      let breath = pulse(t, 8, 38, 46, 75) * weight
      let voice = smooth(t, 45, 73) * (b.status ? 1 - smooth(t, 121, 161) : 1) * weight
      let snap = pulse(b.impact, 0, 3, 4, 16)
      let hush = pulse(b.impact, 8, 19, 20, 33)
      center.y += 0.085 * breath - 0.115 * voice + 0.11 * hush
      center.z -= 0.12 * breath + 0.19 * snap
      angles += V(-0.29, side * 0.18, -side * 0.29) * breath
      angles.x += 0.17 * voice - 0.24 * snap
      for (k, i) in [0, lead, trail].enumerated() {
        let delay: Float = boom ? 0 : shriek ? (i == 0 ? 0 : 13) : Float(k) * 24
        let u = t - (shriek ? 76 : 59) - delay
        let clap = boom ? snap : pulse(u, -12, 0, 1, 14) * weight
        let ring = sin(0.67 * u) * pulse(u, -3, 3, 12, 42) * weight
        let s: Float = i == 1 ? 1 : -1
        var ball = unit[i]
        ball.face.x += 0.19 * clap - 0.08 * ring
        ball.offset.z += 0.105 * clap + 0.036 * ring
        ball.a += V(-0.18, -0.49, 1.45) * breath
        ball.b += V(-0.13, -0.35, -1.32) * breath
        ball.a += V(-0.13, 0.31, -0.79) * voice + V(0, 0.49, 0.98) * clap
        ball.b += V(-0.08, 0.23, 0.55) * voice + V(0, 0.27, -0.89) * clap
        ball.a.z += 0.41 * ring
        ball.b.z -= 0.32 * ring
        ball.screws += V(s * 1.31, -0.86, 0.67) * (clap - 0.46 * ring)
        ball.size += 0.39 * (voice - clap)
        ball.blink = max(ball.blink, 0.55 * clap + 0.16 * ring)
        if boom {
          let tension = pulse(t - Float(k) * 11, 49, 80, 98, 136) * voice
          ball.a += V(0.15, -0.33, 1.48) * tension
          ball.b += V(-0.29, -0.37, -1.47) * tension
          ball.screws.x += 2.25 * tension
          ball.blink = max(ball.blink, 0.39 * voice)
        }
        if i != 0 { angles.z += s * 0.23 * clap }
        unit[i] = ball
      }
    }

    mutating func discharge(_ b: BattleBeat, _ name: String, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let bolt = b.move == .thunderbolt || name == "thunder"
      let radial = name == "shockwave" || name == "triattack"
      let coil = pulse(t, 4, 33, 38, 59) * weight
      let draw = smooth(t, 34, 71) * weight
      let lift = pulse(t, 36, 56, 59, 78) * weight
      let jab = pulse(h, 0, bolt ? 5 : 4, 6, 15)
      let kick = pulse(h, 5, 11, 12, 22)
      let catchAir = pulse(h, 14, 22, 23, 33)
      let settle = pulse(h, 23, 30, 31, 37)
      // Match the accelerating pushes of the unfinished Thunderbolt.
      let pushes = 0.61 * pulse(t, 91, 112, 115, 137) + 0.74 * pulse(t, 138, 154, 157, 173)
        + 0.88 * pulse(t, 176, 188, 191, 204) + pulse(t, 207, 216, 218, 229)
      let drive = bolt ? pushes * draw : 0
      let fan = radial ? draw : 0
      center.y += 0.108 * lift - 0.17 * coil - 0.076 * draw - 0.11 * jab
      center.y += 0.14 * kick - 0.11 * catchAir + 0.05 * settle
      center.z += 0.11 * jab - 0.13 * kick
      angles += V(0.18, -side * 0.42, side * 0.37) * coil
      angles += V(-0.25, side * 0.16, -side * 0.23) * lift
      angles += V(0.26, 0, -side * 0.19) * jab + V(-0.32, side * 0.19, side * 0.24) * kick
      angles.x += 0.17 * catchAir - 0.12 * settle
      angles.z += side * (0.22 * drive - 0.63 * fan)
      if radial {
        // Spread all six poles like spokes. Three successive changes
        // in polarity sweep around the triangle before the shock front.
        let sweep = pulse(t, 58, 107, 112, 158) * draw
        angles.z += side * (1.14 * sweep + 0.41 * jab)
        angles.y += side * 0.25 * sweep
      }
      for (k, i) in [lead, trail, 0].enumerated() {
        let s: Float = i == 1 ? 1 : i == 2 ? -1 : side
        let stagger = t - Float(k) * 11
        let click = pulse(stagger, 28, 38, 39, 48) * weight
        let index = smooth(stagger, 24, 42) * weight
        let buzz = sin(stagger * 0.46) * draw
        let open = pulse(h - Float(k), 0, 4, 5, 12)
        var ball = unit[i]
        ball.a += V(-0.21, -0.63, -0.87) * coil
        ball.b += V(-0.31, -0.46, 0.73) * coil
        ball.screws += V(1.92, -0.83, 0.67) * (index + 0.17 * click)
        ball.screws += V(-2.32, 0.86, -1.03) * kick
        ball.size -= 0.32 * draw - 0.35 * kick
        ball.blink = max(ball.blink, max(0.41 * coil, 0.26 * draw + 0.67 * open))
        ball.a.z += 1.52 * index + 0.27 * click + 0.13 * buzz
        ball.b.z -= 1.47 * index + 0.21 * click
        if radial {
          let wave = pulse(t - Float(k) * 19, 42, 65, 77, 104) * draw
          ball.a.z += 1.56 * wave
          ball.b.z -= 1.56 * wave
          ball.offset.z += 0.13 * wave
        }
        if i == 0 {
          ball.offset.y += 0.079 * lift + 0.12 * fan - 0.023 * jab
          ball.offset.z += 0.068 * draw + 0.15 * jab
          ball.face.x += 0.21 * draw - 0.16 * kick
          ball.a += V(bolt ? -0.23 : 0.12, bolt ? 0.32 : 0.57, -0.51) * draw
          ball.b += V(bolt ? -0.22 : 0.14, bolt ? 0.35 : 0.49, 0.62) * draw
          ball.a += V(0.22, 0.63, -0.76) * open
          ball.b += V(0.17, 0.65, 1.1) * open
          ball.a.z += 0.79 * drive - 1.21 * kick
          ball.b.z -= 0.64 * drive - 0.93 * kick
        } else {
          ball.offset.x += s * (0.09 * fan + 0.095 * kick + 0.047 * click)
          ball.offset.z += 0.044 * buzz + 0.091 * drive + 0.122 * open
          ball.face += V(-0.16, -0.21 * s, 0.094 * s) * draw
          ball.a += V(-0.12, bolt ? 0.66 : 0.19, -0.33) * draw
          ball.b += V(bolt ? -0.54 : -0.14, bolt ? 0.19 : -0.31, 0.18) * draw
          ball.a += V(-0.14, 0.93, 0.13) * open
          ball.b += V(-0.26, 0.41, 1.23) * open
          ball.a.z -= 0.77 * drive + 1.32 * kick
          ball.b.z += 0.83 * drive - 0.59 * catchAir
          ball.a.y -= 0.53 * kick
        }
        unit[i] = ball
      }
    }

    mutating func defend(_ b: BattleBeat, _ stage: Pose, _ weight: Float) {
      if b.missed {
        let edge = pulse(b.age, 44, 73, 87, 125)
        let glance = pulse(b.age, 81, 97, 105, 142)
        angles += V(-0.19, side * 0.36, side * 0.79) * edge
        center.y += 0.14 * edge - 0.08 * glance
        unit[0].face.y -= side * 0.64 * glance
        unit[lead].a.y -= 0.91 * edge
        unit[trail].a.z += 1.34 * edge
        return
      }
      guard !b.targetsSelf else { return }
      let h = b.impact
      let pressure = min(1, max(b.pressure, b.status ? stage.flash * 2 : 0)) * weight
      let brace = smooth(b.performanceAge, 18, b.ranged ? 76 : 117) * weight
      let guardUp = max(pressure, (b.ranged ? 0.41 : 0.84) * brace)
      let drain = b.move == .absorb ? sin(Float(b.age + max(h, 0)) * 0.51) * pressure : 0
      if b.move == .growl {
        // The last pressure front can still displace the defender at
        // the end of the status clock. Drift home before it disappears.
        center.z -= dot(stage.position, V2(0.8, -0.6) * side) * (1 - weight)
      }
      center.y -= 0.14 * brace
      angles += V(0.14, 0.13 * side, -0.18 * side) * guardUp
      angles.z += drain * 0.11
      unit[0].a += V(0.15, 0.71, 0.64) * guardUp
      unit[0].b += V(0.13, 0.64, -0.45) * guardUp
      for i in 0...2 {
        let s: Float = i == 1 ? 1 : -1
        unit[i].blink = max(unit[i].blink, 0.25 * guardUp + 0.39 * pressure)
        unit[i].screws.x -= 0.97 * guardUp + s * 0.36 * drain
        if i != 0 {
          unit[i].a += V(-0.16, 0.77, s * 1.23) * guardUp
          unit[i].b += V(-0.22, 0.33, 0.62) * guardUp
          unit[i].face.y -= s * 0.31 * guardUp
        }
      }
      guard h >= 0 else { return }
      // Use the actual victim flashes, including delayed projectiles and
      // successive blows. The lower two bearings slip before the crown.
      func shock(_ delay: Float) -> Float {
        guard h >= delay && h - delay < 28 else { return 0 }
        var past = b
        past.contact = (b.contact ?? 0) - delay
        var pose = Pose(position: .zero, yaw: 0)
        past.apply(&pose, actor: side)
        return min(1, 3.5 * pose.flash) * pulse(h - delay, 0, 2, 23, 28)
      }
      let impact = 0.61 * shock(0) + 0.39 * shock(1)
      let drag = 0.49 * shock(3) + 0.51 * shock(5)
      let sag = pulse(h, 10, 17, 19, 30)
      let catchAir = pulse(h, 19, 28, 29, 37)
      let stone = b.move == .rockTomb
      center.y += (stone ? -0.17 : 0.07) * impact - 0.14 * sag
      angles += V(stone ? 0.47 : -0.37, side * 0.36, side * 0.43) * impact
      angles += V(0.26, -side * 0.35, -side * 0.27) * sag
      angles += V(-0.12, side * 0.06, side * 0.11) * catchAir
      unit[0].offset.y += 0.089 * drag
      unit[0].face.x -= 0.32 * drag
      unit[0].a.z -= 1.83 * drag
      unit[0].b.z += 1.31 * drag
      for i in 0...2 {
        let s: Float = i == 1 ? 1 : -1
        let toss = i == lead ? impact : drag
        unit[i].blink = max(unit[i].blink, min(1, 1.28 * toss + 0.32 * drag))
        unit[i].size -= 0.37 * sag
        unit[i].screws += V(1.67, -0.97, 0.87) * (toss - 0.6 * sag)
        if i != 0 {
          unit[i].offset.x += 0.118 * s * toss
          unit[i].offset.z += 0.12 * (toss - drag)
          unit[i].a += V(-0.17, -0.76, -1.28) * drag
          unit[i].b += V(-0.47, -0.53, 1.43) * toss
          unit[i].face += V(-0.21, s * 0.18, s * 0.24) * toss
        }
      }
      if b.knockout {
        // The field cuts out. Fold the poles up and fall onto the backs
        // of all three balls. The second bounce dies before the recall.
        let u = min(1, max(0, (h - 12) / 14))
        let fall = smooth(h, 10, 26)
        let bounce = min(1, max(0, (h - 26) / 7))
        down = u * u
        hop = 0.32 * bounce * (1 - bounce)
        // Hold the touchdown mark while the shared victim pose takes
        // its return step. Release it once the recall is under way.
        var touchdown = b
        touchdown.contact = (b.contact ?? 0) - h + 26
        var mark = Pose(position: .zero, yaw: 0)
        touchdown.apply(&mark, actor: side)
        landing = mark.position - stage.position
        plant = fall * (1 - smooth(h, 38, 56))
        let flat = V(-Float.pi / 2, 0.39 * side, side * 0.58)
        angles += (flat - angles) * fall
        angles.x -= 0.12 * pulse(h, 26, 29, 29, 33)
        for i in 0...2 {
          var ball = unit[i]
          let lag = Float(i) * 2
          ball.blink = max(ball.blink, smooth(h - lag, 8, 16))
          ball.offset.z *= 1 - fall
          ball.screws += (V(2.31, -1.22, 0.9) - ball.screws) * smooth(h, 14, 32)
          if i == 0 {
            ball.aim(fall, .zero, V(1.11, 0.26, 0.88), V(0.85, 0.19, -0.45))
          } else {
            ball.aim(fall, .zero, V(1.62, 0.23, -0.57), V(2.89, 0.26, 1.12))
          }
          unit[i] = ball
        }
      }
    }

    mutating func celebrate(_ t: Float, _ parade: Bool, _ weight: Float = 1) {
      let bow = pulse(t, 0, 9, 10, 20) * weight
      let spread = pulse(t, 9, 24, 40, 57) * weight
      let nod = pulse(t, 43, 53, 55, 71) * weight
      let catchAir = pulse(t, 56, 65, 66, 78) * weight
      center.y += 0.14 * spread - 0.14 * bow - 0.115 * nod
      angles += V(0.31, side * 0.28, side * 0.28) * bow
      angles += V(-0.23, -side * 0.21, -side * 0.32) * spread
      angles += V(0.48, -side * 0.24, side * 0.15) * nod
      angles.x -= 0.17 * catchAir
      if parade {
        // A full revolution on the trainer's spring, with a catch at
        // each 120-degree station. A complete turn rejoins idle exactly.
        let phase = smooth(t, 10, 56)
        angles.z += side * (2 * .pi * phase - 0.16 * sin(6 * .pi * phase))
      }
      for (k, i) in [0, lead, trail].enumerated() {
        let v = t - Float(k) * 4
        let flip = pulse(v, 8, 23, 29, 47) * weight
        var ball = unit[i]
        ball.a += V(-0.23, 0.14, 3.18) * flip
        ball.b += V(-0.28, -0.29, -2.71) * flip
        ball.screws += V(2.49, -1.07, 1.16) * (flip - 0.31 * catchAir)
        ball.size += 0.35 * flip
        ball.blink = max(ball.blink, pulse(v, 42, 46, 49, 56) * weight)
        if i == 0 { ball.offset.y += 0.13 * spread }
        else { ball.offset.x += (i == 1 ? 0.1 : -0.1) * flip }
        unit[i] = ball
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 82, joints.count == 58, joints[0].name == "Field",
      joints[5].name == "CrownLFork", joints[25].name == "LeftKeel",
      joints[57].name == "RightLower5"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 10, 58, 79)
    var weight: Float = 0
    var victory: Float = 0
    if let b = shot {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : stone ? 382 : b.move == .absorb ? 426 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 47, end - 1)
      if b.side == side || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 19) * weight * (1 - smooth(b.impact, 17, 37)))
      }
      if b.knockout {
        if b.side == side {
          victory = (b.impact - (b.move == .absorb ? 78 : 34)) * 1.5
          busy = max(busy, pulse(victory, 0, 9, 55, 79))
        } else {
          busy = max(busy, smooth(b.impact, 0, 8))
        }
      }
    }
    var trio = Trio(event.tick, side, 1 - busy)
    var dash = false
    if let b = shot {
      if b.side != side {
        trio.defend(b, stage, weight * (1 - smooth(b.impact, 0, 9)))
      } else {
        // The cartridge joins the words in SONICBOOM and SHOCK WAVE
        // has a space. Keep the local cast independent of caption layout.
        let name = b.move.rawValue.filter { $0.isLetter }.lowercased()
        let cast = weight * (1 - smooth(b.impact, 0, 9))
        switch name {
        case "tackle", "spark", "quickattack":
          dash = true
          trio.ram(b, weight)
        case "thunderwave":
          trio.wave(b.age * (215 / b.statusDuration), cast)
        case "supersonic", "sonicboom", "screech", "metalsound", "roar", "growl":
          trio.sound(b, name, cast)
        default:
          trio.discharge(b, name, cast)
        }
        if !dash {
          // Open the triangle to the crossing camera while the eyes
          // stay trained along the lane.
          let face = smooth(b.age, 2, 37) * cast
          trio.angles.y += ((hero ? 0.45 : 0.29) - 0.54 * stage.yaw) * face
          for i in 0...2 {
            trio.unit[i].face.y -= 0.12 * face
            trio.unit[i].gaze.x -= 0.047 * face
          }
        }
        if victory > 0 { trio.celebrate(victory, false, 1 - smooth(cheer, 0, 9)) }
      }
    } else if cheer == 0 && event.inBattle {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 { trio.emerge(t, hero ? 27 : 25) }
    }
    if cheer > 0 {
      trio.celebrate(cheer, true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    }
    return solve(joints, trio, stage, dash, shot?.move == .spark)
  }

  // Fitted shank directions. The six cheek screws aren't quite radial.
  private static let axes = [
    y, V(0.378, -0.326, 0.866), V(-0.377, -0.327, 0.867),
    V(-0.644, 0.742, 0.187), V(0.719, 0.013, 0.694), V(0.184, -0.494, 0.850),
    V(0.609, 0.772, 0.182), V(-0.726, -0.011, 0.688), V(-0.166, -0.493, 0.854)
  ]
  // Center of the cap pair and the long half edge of its end plane.
  private static let tips: [(V, V)] = [
    (V(433.625, 1159.25, 104.5), V(-73, 117, -20.5)),
    (V(-459, 1134, 135), V(-65, -120, 22.5)),
    (V(775.125, 709, -39.125), V(-32.6, 134.5, 5.1)),
    (V(32.5, 129, 159.625), V(-3.5, -61.75, -123.6)),
    (V(-779.125, 673.625, -71.5), V(-29.9, -135.1, -2)),
    (V(-120.375, 60, 110.5), V(53.6, 58.5, 114))
  ]

  private static func eye(_ m: inout [M], _ u: Unit, _ j: [RescueJoint], _ start: Int) {
    let center = j[start].pivot
    let pole = j[start + 6].pivot
    let right = normalize(cross(y, pole - center))
    let blink = min(1, max(0, u.blink))
    let gaze = u.gaze * (1 - blink)
    let sight = Q(angle: gaze.x, axis: y) * Q(angle: -gaze.y, axis: right)
    let d = (min(1.36, max(0.57, u.size)) - 1) * (1 - blink)
    // Dilate in the optical plane about the painted pole. Leave depth
    // alone. At closure each row follows an arc onto the same narrow slit.
    var stretch = matrix_identity_float4x4
    for k in 0...2 {
      let delta = d * (right[k] * right + y[k] * y)
      stretch[k] += SIMD4(delta, 0)
      stretch.columns.3 -= SIMD4(delta * pole[k], 0)
    }
    let shell = m[start]
    let pupil = shell * place(sight, center, center) * stretch
    m[start + 6] = pupil
    for side in 0...1 {
      let angle = blink * (side == 0 ? 0.97 : -0.97)
      let step: Float = side == 0 ? 0.10 : 0.084
      let inner = Q(angle: angle * 0.21, axis: right)
      m[start + 7 + side] = pupil * place(inner, center, center)
      for k in 1...5 {
        let arc = Q(angle: angle * Float(k) * step, axis: right)
        m[start + 8 + side * 5 + k] = shell * place(arc, center, center)
      }
    }
  }

  private static func solve(
    _ j: [RescueJoint], _ trio: Trio, _ stage: Pose, _ dash: Bool, _ spark: Bool
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let body = turn(trio.angles)
    var center = trio.center
    var floor: Float = 0
    for i in 0...2 {
      let start = 1 + i * 19
      let u = trio.unit[i]
      let ball = j[start].pivot
      let offset = body.act(u.offset)
      let spin = body * turn(u.face)
      m[start] = place(spin, ball, offset)
      floor = max(floor, 203.5 / 768 - offset.y)
      for k in 0...2 {
        let id = start + 1 + k
        let axis = normalize(axes[3 * i + k])
        let twist = u.screws[k]
        let pin = j[id].pivot
        let thread = axis * min(0.01, max(-0.011, 0.004 * twist))
        m[id] = m[start] * place(Q(angle: twist, axis: axis), pin, pin + thread)
        let rise = spin.act(axis).y
        let edge: Float = k == 0 ? 73 : 48
        let depth: Float = k == 0 ? 42 : 30
        let support = edge * sqrt(max(0, 1 - rise * rise)) + max(0, -depth * rise)
        floor = max(floor, support / 768 - offset.y - spin.act(pin + thread - ball).y)
      }
      for k in 0...1 {
        let id = start + 4 + k
        let bridge = j[id].pivot
        let (caps, edge) = tips[2 * i + k]
        let length = caps / 768 - bridge
        let axis = normalize(length)
        let s: Float = (i == 0 ? k == 0 : i == 1) ? 1 : -1
        // Both keels point slightly inwards, just past six o'clock.
        // Keep the socket on that short arc across the atan2 cut.
        var azimuth = atan2(s * axis.x, axis.y)
        if azimuth < 0 { azimuth += 2 * .pi }
        let rest = V(azimuth, asin(axis.z), 0)
        var a = k == 0 ? u.a : u.b
        func bearing(_ v: V) -> Q {
          Q(angle: -s * v.x, axis: z) * Q(angle: v.y, axis: x) * Q(angle: s * v.z, axis: y)
        }
        // The supplied bridge floats just outside the metal. Seat it
        // inside the sphere. Share swing between a sliding socket and a
        // hinge so even a full forward sweep keeps the bridge embedded.
        var socket = rest + 0.42 * (a - rest)
        if i != 0 {
          // Behind the cheek and chin screws the bearing rolls back
          // on the shell as the tines reach forward past the screw head.
          if k == 0 {
            let reach = smooth(a.y, -0.31, 0.79)
            socket.y = -0.12 - 0.22 * reach
            a.y = min(0.60, a.y)
          } else {
            socket.y = 0.042
            a.y = min(0.45, a.y - 0.15)
          }
        }
        let seat = bearing(socket).act(y) * (190 / 768)
        let rot = spin * bearing(a) * bearing(rest).inverse
        let anchor = offset + spin.act(seat)
        m[id] = place(rot, bridge, anchor)
        let tip = anchor + rot.act(length)
        let short = normalize(cross(axis, edge)) * 33.5
        let depth = abs(rot.act(edge).y) + abs(rot.act(short).y) + 1
        floor = max(floor, depth / 768 - tip.y)
        if i == trio.lead && k == 0 && trio.strike > 0 {
          // BattleInk's two contact planes, measured along the 2.6 lane.
          let mark = spark ? V(0.18 * trio.side, 0.63, 2.12) : V(0, 0.52, trio.side > 0 ? 2.07 : 2.30)
          center += (mark - tip - center) * trio.strike
        }
      }
      eye(&m, u, j, start)
    }

    // Metal pitches about ground level. Level the suspension at its
    // center. Replace the running gait only on our flying body checks.
    let yaw = -stage.yaw * (dash ? 1 : trio.plant)
    let level = Q(angle: -stage.tilt, axis: x) * Q(angle: yaw, axis: y)
    center.y += (floor - center.y) * trio.down + trio.hop
    center.y = max(floor + 0.047 * (1 - trio.down), center.y)
    let lane = V2(0.8, -0.6) * trio.side
    if dash {
      center -= V(dot(stage.position, V2(lane.y, -lane.x)), stage.lift, dot(stage.position, lane))
    } else if trio.plant > 0 {
      let delta = trio.landing
      center.x += (dot(delta, V2(lane.y, -lane.x)) - center.x) * trio.plant
      center.z += (dot(delta, lane) - center.z) * trio.plant
      center.y -= stage.lift * trio.down * trio.plant
    }
    m[0] = place(level * body, j[0].pivot, level.act(center))
    let basis = place(level, .zero, level.act(center))
    for i in 1..<m.count { m[i] = basis * m[i] }
    return m
  }
}
