import simd

// +Z is the line of attack. Work in a level frame through the actor's
// airborne mark, then return to Field's pre-tilt space for skinning.
enum TentacoolRig {
  private typealias V = SIMD3<Float>
  private typealias Curve = SIMD4<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ angles: V) -> Q {
    Q(angle: angles.y, axis: up) * Q(angle: angles.x, axis: right) * Q(angle: angles.z, axis: front)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Tangents at the neck, shaft, heel and paddle. An angle past vertical
  // can wind back over the shaft without changing the length of the arm.
  private struct Feeler {
    var spread, sweep: Curve
    var twist: Float
    var target = V.zero
    var grip: Float = 0

    init(_ spread: Curve, _ sweep: Curve, _ twist: Float) {
      self.spread = spread
      self.sweep = sweep
      self.twist = twist
    }

    mutating func bend(_ w: Float, _ out: Curve, _ ahead: Curve, _ roll: Float) {
      spread += (out - spread) * w
      sweep += (ahead - sweep) * w
      twist += (roll - twist) * w
    }

    // Cubic Hermite interpolation with a one-sided tangent at each end.
    func sample(_ c: Curve, _ u: Float) -> Float {
      let i = min(2, Int(3 * u))
      let t = 3 * u - Float(i)
      let a = c[i]
      let b = c[i + 1]
      let m = i == 0 ? b - a : (b - c[i - 1]) * 0.5
      let n = i == 2 ? b - a : (c[i + 2] - a) * 0.5
      let blend = t * t * (3 - 2 * t)
      return a + (b - a) * blend + t * (1 - t) * ((1 - t) * m - t * n)
    }
  }

  private struct Motion {
    var shift, angles: V
    var pump, flare, gleam, beak, blink, ripple: Float
    var squint: Float
    var lead, trailing: Feeler
    let near: Float

    init(_ tick: Int, _ near: Float, _ busy: Float) {
      self.near = near
      let t = Float(tick) + (near > 0 ? 49 : 0)
      let cycle = t.truncatingRemainder(dividingBy: 123)
      let drift = sin(t * 0.027)
      // Refill slowly, pinch the rim in, then coast on the expelled water.
      // The dense paddles reverse long after the thin stalks have turned.
      let catchWater = pulse(cycle, 0, 29, 32, 49)
      let kick = pulse(cycle, 28, 46, 49, 76)
      let coast = pulse(cycle, 37, 64, 67, 123)
      let watch = t.truncatingRemainder(dividingBy: 367)
      let glance = pulse(watch, 108, 124, 158, 188) - 0.73 * pulse(watch, 194, 207, 221, 252)
      let peer = glance * (1 - busy)
      let flutter = pulse(watch, 148, 154, 155, 168) * (1 - busy)
      shift = V(0.047 * drift, 0.13 + 0.104 * coast - 0.042 * catchWater, -0.034 * drift)
      angles = V(
        0.09 + 0.074 * catchWater - 0.11 * kick, 0.09 * drift + 0.25 * peer,
        0.08 * sin(t * 0.027 - 0.82) - 0.17 * peer)
      pump = 0.11 * catchWater - 0.091 * kick
      flare = 0.32 * catchWater - 0.44 * kick + 0.11 * coast
      ripple = 0.083 * sin(t * 0.063 - 0.3)
      gleam = 0.23 * kick + 0.37 * flutter
      beak = 0.07 * coast - 0.12 * catchWater
      blink = pulse(watch, 70, 74, 76, 83) + pulse(watch, 231, 235, 237, 246)
      blink += 0.71 * pulse(watch, 249, 252, 253, 259) + 0.27 * abs(peer)
      let driftWeight = 1 - 0.71 * busy
      shift += (V(0, 0.156, 0) - shift) * (1 - driftWeight)
      angles *= driftWeight
      pump *= driftWeight
      flare *= driftWeight
      ripple *= driftWeight
      blink *= 1 - busy
      squint = 0.18 * peer * (1 - blink)

      func floatArm(_ s: Float) -> Feeler {
        let phase = t * (2 * Float.pi / 123) - 0.64 * s
        let draw = sin(phase - 0.41)
        let lag = sin(phase - 2.45)
        let curl = sin(phase - 4.12)
        let touch = s > 0 ? flutter : 0
        var arm = Feeler(
          Curve(0.10, 0.48 + 0.29 * draw, 0.15 + 0.38 * lag, -0.43 + 0.54 * curl),
          Curve(-0.04, -0.26 + 0.25 * draw, 0.17 + 0.38 * lag, 0.85 + 0.59 * curl),
          0.57 * s + 0.36 * lag)
        arm.sweep += Curve(0, 0.19, 0.45, 0.48) * (s * drift)
        arm.spread += Curve(0, 0.29, -0.31, -0.57) * touch
        arm.sweep += Curve(0, 0.12, 0.57, 1.12) * touch
        return arm
      }
      lead = floatArm(1)
      trailing = floatArm(-1)
    }

    mutating func arrive(_ t: Float, _ duration: Float) {
      let tuck = 1 - smooth(t, 8, duration)
      let open = pulse(t, 9, duration - 2, duration, duration + 15)
      let catchUp = pulse(t, duration - 5, duration + 4, duration + 5, duration + 20)
      shift.y += 0.066 * tuck - 0.13 * catchUp
      angles += V(0.32, 0.72, -0.38) * tuck + V(-0.22, -0.17, 0.16) * open
      pump += 0.16 * (tuck + catchUp) - 0.13 * open
      flare += 0.49 * open - 0.41 * tuck
      blink += tuck
      lead.bend(tuck, Curve(0, 0.72, 0.18, -0.61), Curve(0, 0.73, 2, 2.59), 0.5)
      trailing.bend(tuck, Curve(0, 0.62, 0.08, -0.81), Curve(0, -0.53, -1.69, -2.61), -0.4)
      lead.bend(open, Curve(0.1, 1.24, 1.05, 0.3), Curve(0, 0.3, 0.65, 1.61), -1)
      trailing.bend(open, Curve(0.1, 0.9, 1.14, 0.71), Curve(0, -0.2, 0.18, 0.81), 1)
    }

    // The barbed thorn in MoveFang is rooted in stage space. Cup the venom
    // between the two paddles, lower it to eye the target, then peel apart.
    mutating func sting(_ b: BattleBeat, _ weight: Float, _ yaw: Float) {
      let t = b.performanceAge
      let h = b.impact
      let dip = pulse(t, 8, 37, 44, 78) * weight * (1 - smooth(h, 0, 5))
      let load = smooth(t, 19, 89) * (1 - smooth(b.age, 211, 263))
      let draw = load + (1 - load) * smooth(h, 0, 4)
      let lower = smooth(t, 80, 137)
      let sight = lower + (1 - lower) * smooth(h, 0, 5)
      let aim = draw * (1 - smooth(h, 0, 8)) * weight
      let loose = pulse(h, 0, 6, 7, 16)
      let reverse = pulse(h, 9, 18, 19, 32)
      let flutter = sin((t + max(0, h)) * 0.18) * aim
      shift.y += -0.089 * dip + 0.048 * aim - 0.116 * loose + 0.049 * reverse
      shift.z += -0.071 * aim + 0.083 * loose - 0.049 * reverse
      angles += V(0.15, 0.24, -0.21) * dip + V(-0.12 + 0.22 * sight, -0.12, 0.06) * aim
      angles += V(0.26, 0.12, -0.15) * loose + V(-0.19, -0.07, 0.06) * reverse
      pump += 0.105 * dip - 0.11 * aim + 0.18 * loose - 0.058 * reverse
      flare += 0.41 * dip - 0.23 * aim + 0.53 * loose - 0.32 * reverse
      gleam += aim + 0.16 * flutter + 1.25 * loose
      // Sight along the barb with the near eye, narrowing the other.
      blink += 0.41 * aim * sight + 0.68 * pulse(h, 1, 4, 4, 9)
      squint += 0.27 * aim * sight
      beak += 0.22 * aim - 0.31 * loose
      let lift = smooth(t, 11, 65) * weight * (1 - smooth(h, 0, 8))
      lead.bend(lift, Curve(0, 0.77, 0.14, -0.51), Curve(0, 0.03, 1.26, 1.97), 0.59)
      trailing.bend(lift, Curve(0, 0.85, 0.3, -0.41), Curve(0, -0.22, 1.06, 1.79), 0.8)
      let grip = smooth(draw, 0.06, 0.86) * (1 - smooth(h, 0, 6)) * (b.missed ? weight : 1)
      let height = 0.51 + draw * (0.25 - 0.16 * sight)
      let socket = V(0, height - 0.024, 0.428 + 0.14 * sight)
      let aimBack = Q(angle: -yaw, axis: up)
      lead.target = aimBack.act(socket + right * (near * 0.067))
      trailing.target = aimBack.act(socket - right * (near * 0.067))
      lead.grip = grip
      trailing.grip = grip
      lead.bend(loose, Curve(0.12, 0.59, 0.43, -0.14), Curve(0, 1.07, 1.61, 1.84), -0.95)
      trailing.bend(loose, Curve(0.12, 0.46, 0.38, -0.12), Curve(0, 1.35, 1.48, 1.32), -0.62)
      // The shafts brake while the paddles still fly out. Let the wet
      // ends turn under in sequence, far side first.
      let whip = pulse(h, 11, 21, 22, 35)
      lead.bend(reverse, Curve(0, 0.36, 1.29, 0.72), Curve(0, -0.61, 0.4, 1.48), 1.05)
      trailing.bend(reverse, Curve(0, 0.29, 0.85, 0.87), Curve(0, -0.63, -0.55, 0.65), 0.1)
      lead.sweep.w += 0.83 * whip
      trailing.sweep.z -= 0.45 * whip
      trailing.sweep.w -= 0.78 * whip
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let t = b.age
      let h = b.impact
      let stay = weight * (1 - smooth(h, 3, 22))
      let fill = pulse(t, 5, 41, 46, 67) * stay
      let jet = b.move == .waterGun
      let glare = b.move == .leer
      let flow = smooth(t + max(0, h), 48, 63) * stay
      let force = jet ? flow : (b.status || b.move == .absorb ? b.force : smooth(t, 50, 86)) * stay
      let push = pulse(h, 2, 9, 10, 24)
      let wash = force * sin((t + max(0, h)) * 0.29)
      let answer = b.move == .absorb ? b.restore : 0
      let wave = glare ? 0 : wash
      shift.y += 0.084 * fill - 0.092 * force - 0.068 * push + 0.06 * answer
      shift.z += (glare ? 0.14 : 0.043) * force - 0.09 * push
      angles += V(-0.16, 0.17, -0.19) * fill + V(0.17, -0.14, 0.13) * force
      angles.x += 0.032 * wave - 0.16 * push
      pump += -0.12 * fill + 0.138 * force + 0.035 * wave - 0.12 * answer
      flare += 0.36 * fill - 0.32 * force + 0.12 * wave
      gleam += force + 0.37 * wave + answer
      beak += 0.27 * force + 0.09 * wave
      blink += (glare ? 0.51 : 0.18) * force + 0.81 * answer
      lead.bend(fill, Curve(0, 0.84, 0.73, -0.54), Curve(0, -0.47, 0.75, 2.04), 0.83)
      trailing.bend(fill, Curve(0, 0.74, 0.88, -0.39), Curve(0, -0.46, 0.37, 1.81), 1)
      if jet {
        // The Water Gun effect follows the compressed, banked lip in
        // MoveElement. Let the near paddle steer it, the far one trail.
        let lip = V(0, 0.448 * (1 - stage.action.x), 0.617 * (1 + 0.31 * stage.action.x))
        lead.target = turn(V(stage.tilt, 0, stage.action.z)).act(lip)
        lead.grip = force
        trailing.bend(force, Curve(0, 0.71, 0.61, 0.24), Curve(0, -0.63, -1.32, -1.8), -0.67)
      } else {
        let fan = b.targetsSelf || glare
        let high = Curve(0, 0.87, 1.2, 0.25)
        lead.bend(force, high, Curve(0, 0.41, 1.48, 2.4 + 0.22 * wave), 0.67)
        trailing.bend(
          force, fan ? high : Curve(0, 0.43, 0.12, -0.48),
          Curve(0, 0.38, 1.14, 2.28 - 0.33 * wave), -0.67)
      }
    }

    mutating func strike(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let h = b.impact
      let t = b.performanceAge
      // A short announcement can end with the paddle still behind us.
      // Give that stroke part of the return window to complete its arc.
      let extra = 6 * (1 - smooth(t, 69, 146))
      let span: Float = b.move == .tackle && b.side < 0 ? 5 : 4
      let strike = smooth(b.contact ?? 0, 0, span + extra)
      let wait = weight * (1 - strike)
      let wind = pulse(t, 12, 64, 76, 124) * wait
      let rush = smooth(t, 71, 151) * wait
      let drive = strike * (1 - smooth(h, 5 + extra, 18 + extra))
      let recoil = pulse(h, 7 + extra, 16 + extra, 18 + extra, 32)
      let land = pulse(h, 20, 26, 27, 36)
      shift.y += -0.08 * wind - 0.09 * rush - 0.11 * drive - 0.086 * land
      shift.z += -0.11 * wind + 0.115 * rush + 0.16 * drive - 0.12 * recoil
      angles += V(0.22, -0.41, -0.24) * wind + V(-0.13, 0.23, 0.14) * rush
      angles += V(0.19, -0.32, 0.28) * drive + V(-0.19, 0.27, -0.27) * recoil
      pump += 0.132 * wind - 0.103 * rush + 0.11 * drive + 0.136 * land
      flare += 0.47 * wind - 0.42 * rush + 0.42 * drive - 0.3 * recoil
      blink += 0.38 * (rush + wind) + 0.77 * land
      // Haul the heavy end outside the bell, then cut across underneath.
      lead.bend(wind, Curve(0.05, 1.03, 1.14, 0.03), Curve(0, -0.69, -1.27, -1.92), -1.07)
      trailing.bend(wind, Curve(0, 0.19, 0.32, -0.52), Curve(0, 0.28, 1.24, 1.94), 0.67)
      lead.bend(rush + drive, Curve(0.06, 1, 0.49, -0.47), Curve(0, 0.58, 1.39, 1.98), -0.34)
      trailing.bend(rush + drive, Curve(0, 0.59, 0.43, 0.06), Curve(0, -1.06, -1.47, -1.13), 0.89)
      let axis = V2(0.8, -0.6) * b.side
      let distance = 2.6 - dot(stage.position, axis)
      let across = dot(stage.position, V2(axis.y, -axis.x))
      let reach = V(0.044 * near - across, 0.57 - stage.lift, distance - 0.26)
      lead.target = Q(angle: -stage.yaw, axis: up).act(reach)
      lead.grip = drive
      lead.bend(recoil, Curve(0, 0.62, 0.84, 0.37), Curve(0, -0.42, 0.78, 2.53), 1.25)
      trailing.bend(recoil, Curve(0, 0.91, 1.15, 0.39), Curve(0, 0.24, 1.28, 1.67), -0.72)
    }

    mutating func react(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      if b.targetsSelf { return }
      let h = b.impact
      let delay: Float
      switch b.move {
      case .poisonSting: delay = 7
      case .bide: delay = 8
      case .bite: delay = 4
      case .mudSlap: delay = 3
      case .waterGun, .ember: delay = 2
      case .doubleKick: delay = b.knockout ? 7 : 19
      case .peck:
        delay = 4 + (7 * (1 - smooth(b.age, 26, 73) * (1 - smooth(b.age, 225, 263)))).rounded()
      case .cut, .scratch:
        let cut = b.move == .cut
        let loaded = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - loaded * (1 - smooth(b.age, 217, 262)))
      default: delay = 0
      }
      let t = h - delay
      let watch = b.status ? b.pressure : smooth(b.performanceAge, 24, b.ranged ? 78 : 124)
      let guardUp = watch * weight * (1 - smooth(t, 0, 9))
      let strain = b.pressure * weight * (1 - smooth(t, 1, 8))
      let slip = b.missed ? pulse(b.age, 45, 80, 91, 140) : 0
      let first = b.move == .doubleKick && !b.knockout ? pulse(h, 7, 10, 11, 17) : 0
      let shock = pulse(t, 0, 3, 4, 11) + first
      let end = 1 - smooth(h, 29, 37)
      let snap = pulse(t, 0, 8, 9, 20) * end
      let toss = pulse(t, 2, 10, 11, 24) * end
      let sink = pulse(t, 9, 16, 18, 28) * end
      let faint = b.knockout ? smooth(t, 8, 29) : 0
      let tremor = strain * sin(Float.pi * (b.age + max(0, h)) / 8)
      angles += V(0.12, -0.16, 0.16) * guardUp + V(-0.17, 0.41, -0.38) * slip
      angles += V(-0.38, 0.28, -0.46) * shock + V(0.26, -0.24, 0.19) * sink
      angles.z += 0.08 * tremor
      shift.y -= 0.074 * guardUp + 0.14 * sink
      shift.z += -0.06 * strain - 0.12 * shock + 0.062 * sink
      pump += 0.09 * guardUp + 0.19 * shock - 0.15 * toss + 0.12 * sink
      flare += -0.37 * guardUp + 0.56 * shock - 0.36 * toss + 0.14 * tremor
      beak -= 0.31 * shock
      blink += 0.35 * guardUp + 0.37 * strain + shock + 0.67 * toss
      let brace = watch * weight * (1 - smooth(t, 6, 17))
      lead.bend(brace, Curve(0, 0.56, 0.41, -0.36), Curve(0, 0.18, 1.25, 2.07), -0.65)
      trailing.bend(brace, Curve(0, 0.72, 0.56, 0.08), Curve(0, 0.14, 1.36, 2.32), 0.41)
      // Guard the effect socket with the face of the near paddle.
      if !b.missed && !b.status {
        let barb = b.move == .poisonSting
        let socket = V(near * (barb ? 0.09 : 0.06), barb ? 0.605 : 0.52, barb ? 0.23 : 0.16)
        lead.target = Q(angle: stage.tilt, axis: right).act(socket)
        let catchUp = delay > 0 ? smooth(h, 0, delay) * (1 - smooth(t, 0, 9)) : 0
        lead.grip = guardUp + (1 - watch * weight) * catchUp
      }
      lead.bend(slip, Curve(0, 1.05, 0.34, -0.48), Curve(0, -0.15, -1.24, -2.12), 0.86)
      lead.bend(snap, Curve(0, 0.96, 0.79, 0.41), Curve(0, 0.73, 1.82, 2.61), 1.05)
      trailing.bend(toss, Curve(0, 0.84, 1.18, 0.64), Curve(0, 0.68, 1.71, 1.97), -0.87)
      lead.bend(sink, Curve(0, 0.28, 0.42, 0.78), Curve(0, -0.94, -1.16, 0.51), 0.22)
      if faint > 0 {
        // Lose pressure. Settle over the flattened, trailing arms and
        // stop pumping even if the cartridge holds on the white-out.
        shift += (V(0.13, -0.46, -0.12) - shift) * faint
        angles += (V(0.46, 0.31, -0.64) - angles) * faint
        pump += (0.24 - pump) * faint
        flare += (-0.42 - flare) * faint
        beak *= 1 - faint
        ripple *= 1 - faint
        gleam *= 1 - faint
        squint *= 1 - faint
        blink += faint
        lead.bend(faint, Curve(0, 1.37, 1.49, 0.87), Curve(0, 0.95, 1.59, 1.54), 1.34)
        trailing.bend(faint, Curve(0, 0.84, 0.41, -0.27), Curve(0, 1.2, 1.51, 1.77), -1.26)
      }
    }

    mutating func celebrate(_ t: Float, _ hold: Float, _ jump: Bool) {
      let gather = pulse(t, 0, 12, 13, 22)
      let leap = pulse(t, 12, 24, 27, 42)
      let bow = pulse(t, 29, 42, 44, 59)
      let curl = max(hold, pulse(t, 17, 31, 51, 79))
      let salute = max(hold, pulse(t, 26, 42, 53, 75))
      let wave = sin((t - 38) * 0.26) * pulse(t, 28, 38, 54, 68)
      shift.y += -0.12 * gather + (jump ? 0.22 : 0.025) * leap - 0.105 * bow + 0.043 * curl
      angles += V(0.14, -0.27, 0.2) * gather + V(-0.24, 0.49, -0.32) * leap
      angles += V(0.16, -0.21, 0.17) * bow + V(-0.08, 0.08, 0.19) * salute
      pump += 0.16 * gather - 0.14 * leap + 0.14 * bow
      flare += 0.58 * leap - 0.32 * bow + 0.29 * curl
      gleam += leap + salute
      blink += gather + 0.92 * bow
      lead.bend(gather, Curve(0, 0.21, 0.04, -0.52), Curve(0, 0.01, 1.16, 1.3), -1)
      lead.bend(
        curl, Curve(0, 1.39, 0.48, -0.38 + 0.59 * wave),
        Curve(0, 0.93, 2.66, 3.51 + 0.46 * wave), -1.42)
      trailing.bend(
        salute, Curve(0, 1.26, 0.84, -0.26),
        Curve(0, 0.35, 1.92, 3.24 - 0.38 * wave), 1.27)
    }
  }

  // Mapping from a bind-space section to its animated center and frame.
  private static func frame(_ rotation: Q, _ pivot: V, _ to: V, _ size: V = V(repeating: 1)) -> M {
    var m = M(rotation)
    m.columns.0 *= size.x
    m.columns.1 *= size.y
    m.columns.2 *= size.z
    m.columns.3 = SIMD4(to - rotation.act(pivot * size), 1)
    return m
  }

  private static func trace(
    _ arm: Feeler, _ side: Float, _ start: Int, _ joints: [RescueJoint],
    _ root: M, _ result: inout [M]
  ) -> Float {
    let end = start + 17
    func pivot(_ i: Int) -> V { joints[i].pivot }
    let base = root * SIMD4(pivot(start), 1)
    var center = V(base.x, base.y, base.z)
    var reach: Float = 0
    for i in (start + 2)..<end { reach += length(pivot(i + 1) - pivot(i)) }
    // For contact fit a circular arc of the remaining length to the chord.
    // sin(a)/a = chord/length, with 2a the angle swept by the shaft.
    let neck = normalize(V(side * 0.13, -1, -0.03))
    let neckFrame = Q(from: -up, to: neck)
    let a = length(pivot(start + 1) - pivot(start))
    let b = length(pivot(start + 2) - pivot(start + 1))
    var launch = neck
    var half: Float = 0
    var axis = right
    var align = Q(angle: 0, axis: up)
    if arm.grip > 0 {
      let bow = V(side * 0.88, -0.96, 0.17)
      // Ease the tangent out of the buried ring. Each pass accounts for
      // how much the first two sections moved the start of the arc.
      for _ in 0..<4 {
        let bend = Q(from: neck, to: launch)
        let first = simd_slerp(Q(angle: 0, axis: up), bend, 0.18).act(neck)
        let next = simd_slerp(Q(angle: 0, axis: up), bend, 0.68).act(neck)
        let chord = arm.target - center - first * a - next * b
        let ratio = min(1, length(chord) / reach)
        let direction = normalize(chord)
        axis = normalize(cross(direction, bow))
        align = Q(from: -up, to: direction)
        var lo: Float = 0
        var hi = Float.pi
        for _ in 0..<14 {
          let angle = (lo + hi) * 0.5
          if sin(angle) > angle * ratio { lo = angle } else { hi = angle }
        }
        half = lo
        launch = Q(angle: half, axis: axis).act(direction)
      }
    }
    var run: Float = 0
    var floor = Float.infinity
    var previous = neck
    for i in start...end {
      let rest = pivot(i)
      let segment = i > start ? length(rest - pivot(i - 1)) : 0
      if i > start + 2 { run += segment }
      let u = min(1, run / reach)
      var q = turn(V(-arm.sample(arm.sweep, u), 0, side * arm.sample(arm.spread, u)))
      if arm.grip > 0 {
        let arc = Q(angle: half * (1 - 2 * u), axis: axis) * align
        // Preserve the winding of each whole curve. Choosing the shortest
        // quaternion path per ring flips one paddle row during a hard parry.
        q = Q(vector: normalize(q.vector * (1 - arm.grip) + arc.vector * arm.grip))
      }
      if i == start { q = neckFrame }
      if i == start + 1 { q = simd_slerp(neckFrame, q, 0.36) }
      let tangent = q.act(-up)
      center += normalize(previous + tangent) * segment
      previous = tangent
      // Remove both the outward rake of the bind and the recurved tip
      // before twisting around the new tangent. Keep the paddles broad.
      let bind = normalize(pivot(min(end, i + 1)) - pivot(max(start, i - 1)))
      let twist = Q(angle: side * arm.twist * smooth(u, 0.18, 1), axis: -up)
      result[i] = frame(q * twist * Q(from: bind, to: -up), rest, center)
      let radius: Float = i < start + 10 ? 0.023 : i == end ? 0.033 : 0.059
      floor = min(floor, center.y - radius)
    }
    return floor
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 72, joints.count == 48, joints[1].name == "Bell",
      joints[12].name == "LFeeler0", joints[47].name == "RFeeler17"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let near = -side
    var stage = Pose(position: .zero, yaw: 0)
    let finish = event.inBattle ? event.finish : nil
    let win = !hero && finish?.won == false
    let cheer = hero ? finish?.cheer ?? 0 : 0
    let shot = event.inBattle ? event.shot : nil
    var w: Float = 0
    var busy = pulse(cheer, 0, 12, 57, 80)
    if let b = shot {
      b.apply(&stage, actor: side)
      let end: Float =
        b.status
        ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 43, end)
      let active = b.knockout && b.side != side ? 1 : 1 - smooth(b.impact, 19, 37)
      busy = max(busy, smooth(b.age, 0, 28) * w * active)
    }
    var m = Motion(event.tick, near, busy)
    if let b = shot {
      if b.side != side {
        m.react(b, w, stage)
      } else {
        if b.move == .poisonSting {
          m.sting(b, w, stage.yaw)
        } else if b.ranged {
          m.cast(b, w, stage)
        } else {
          m.strike(b, w, stage)
        }
        if b.knockout && cheer == 0 {
          let t = (b.impact - 34) * 1.49
          m.celebrate(t, win ? smooth(t, 52, 75) : 0, true)
        }
      }
    } else if win {
      m.celebrate(80, 1, false)
    } else if event.inBattle {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 && t < 48 { m.arrive(t, hero ? 27 : 25) }
    }
    if cheer > 0 {
      m.celebrate(cheer, 0, false)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    }

    var result = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let pivot = joints[0].pivot
    m.shift.x *= near
    let body = turn(m.angles * V(1, near, near) + V(0.35 * stage.tilt, 0, 0))
    if let b = shot, b.side == side && !b.ranged && m.lead.grip > 0 {
      // Carry the bell with the lash if the HP write caught us mid-leap.
      let base = joints[near > 0 ? 12 : 30].pivot
      let chord = m.lead.target - (pivot + m.shift + body.act(base - pivot))
      let distance = length(chord)
      m.shift += normalize(chord) * max(0, distance - 0.88) * m.lead.grip
    }
    let root = frame(body, pivot, pivot + m.shift)
    result[0] = root
    func local(_ i: Int, _ rot: Q, _ size: V = V(repeating: 1)) -> M {
      let joint = joints[i]
      return result[joint.parent] * frame(rot, joint.pivot, joint.pivot, size)
    }
    let height = 1 - min(0.24, max(-0.17, m.pump))
    let wide = 1 / sqrt(height)
    let lag = V(-m.angles.x, -m.angles.y, -m.angles.z) * V(0.2, near * 0.18, near * 0.22)
    result[1] = local(1, turn(lag), V(wide, height, wide))
    let rest = Q(angle: 0, axis: up)
    for i in 2...4 {
      let shine = 1 + m.gleam * (i == 4 ? 0.16 : 0.059)
      result[i] = local(i, rest, V(repeating: shine))
    }
    result[7] = local(7, turn(V(m.beak, 0, 0)))
    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let flare = min(0.57, max(-0.66, m.flare + s * m.ripple))
      result[5 + i] = local(5 + i, turn(V(0.55 * flare, 0, s * 0.5 * flare)))
      // One weight byte of lid travel is a quarter mesh unit.
      let shut = m.blink - s * near * m.squint
      let close = min(1, max(0, shut)) * (255.0 / (4 * 768))
      for j in 0...1 {
        var lid = M(1)
        lid.columns.3.y = j == 0 ? -close : close
        result[8 + 2 * i + j] = root * lid
      }
    }

    let l = trace(near > 0 ? m.lead : m.trailing, 1, 12, joints, root, &result)
    let r = trace(near < 0 ? m.lead : m.trailing, -1, 30, joints, root, &result)
    // Keep a film of air below even the lower paddle through recoil.
    let clearance = max(0, 0.044 - min(l, r) - stage.lift)
    let undo = M(Q(angle: -stage.tilt, axis: right))
    for i in result.indices {
      result[i].columns.3.y += clearance
      result[i] = undo * result[i]
    }
    return result
  }
}
