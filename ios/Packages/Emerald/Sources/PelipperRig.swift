import simd

// Regular #279, Emerald 310. +Z points down the attack lane. The pouch is
// continuous with the belly. Only the webbed feet are separate islands.
enum PelipperRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0)
  private static let y = V(0, 1, 0)
  private static let z = V(0, 0, 1)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: y) * Q(angle: v.x, axis: x) * Q(angle: v.z, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Elevation and sweep are absolute in the breast frame, from the
  // humerus out to the carpus. Roll pitches the wide leading edge.
  private struct Wing {
    var rise, sweep: V
    var roll: Float
    var pin: Float = 0

    init(_ rise: V, _ sweep: V, _ roll: Float) {
      self.rise = rise
      self.sweep = sweep
      self.roll = roll
    }

    mutating func pose(_ w: Float, _ target: Wing) {
      rise += (target.rise - rise) * w
      sweep += (target.sweep - sweep) * w
      roll += (target.roll - roll) * w
    }

    static let cup = Wing(V(0.98, 0.68, 0.31), V(-0.19, 0.22, 0.44), -0.38)
    static let scoop = Wing(V(-0.48, -0.29, 0.04), V(0.27, 0.59, 0.88), 0.43)
    static let tuck = Wing(V(0.36, 0.06, -0.48), V(-0.35, -0.84, -1.24), 0.59)
    static let flare = Wing(V(0.49, 0.73, 1.01), V(0.12, 0.28, 0.52), -0.55)
    static let glide = Wing(V(0.23, 0.08, -0.19), V(-0.21, -0.08, -0.33), -0.07)
    static let cut = Wing(V(-0.06, -0.43, -0.66), V(0.03, 0.42, 0.72), 0.29)

    // Two strokes and a coast. First lift the elbow with the tips still
    // folded down, unfurl, then scoop into the power stroke. The shorter
    // second beat pumps the wing back into a level glide.
    static func hover(_ t: Float, _ s: Float) -> Wing {
      func beat(_ delay: Float) -> Float {
        let a = t - delay
        let lift = pulse(a, 3, 25, 27, 42) + 0.74 * pulse(a, 52, 69, 70, 86)
        let push = pulse(a, 28, 45, 48, 66) + 0.67 * pulse(a, 73, 89, 92, 112)
        return lift - 0.79 * push
      }
      let lag = 0.9 * s
      let load = beat(lag)
      let elbow = beat(3 + lag)
      let tip = beat(7 + lag)
      let fold = pulse(t, 4, 14, 18, 32) + 0.78 * pulse(t, 51, 61, 62, 75)
      let plane = pulse(t, 93, 111, 121, 134)
      let up = V(0.14 + 0.86 * load, 0.04 + 0.81 * elbow, -0.12 + 0.65 * tip)
      var wing = Wing(up, V(-0.08, 0.04, -0.07) - 0.25 * V(load, elbow, tip), 0.48 * (load - tip))
      wing.rise.z -= 0.43 * fold
      wing.sweep += V(-0.13, -0.36, -0.53) * fold
      wing.roll += 0.32 * fold
      wing.pose(plane, .glide)
      return wing
    }
  }

  private struct Flight {
    var near, far: Wing
    var offset: V
    var body, face: V
    var gape, sac, tail, crest, pedal, toes, blink: Float
    var stream: Float = 0
    var dive: Float = 0
    var fallen: Float = 0

    init(_ tick: Int, _ idle: Float) {
      let t = Float(tick % 134)
      let watch = Float(tick % 491)
      let look = pulse(watch, 57, 76, 107, 126) - 0.72 * pulse(watch, 313, 327, 348, 379)
      let cock = pulse(watch, 76, 88, 102, 117)
      let fish = pulse(watch, 196, 214, 216, 232)
      let gulp = pulse(watch, 215, 235, 237, 266)
      let snap = pulse(watch, 201, 211, 215, 219) + 0.49 * pulse(watch, 220, 224, 225, 231)
      let swell = pulse(watch, 214, 224, 230, 245)
      let brake = pulse(t, 9, 26, 28, 44) + 0.63 * pulse(t, 52, 68, 70, 86)
      let float = pulse(t, 30, 52, 54, 71) + 0.82 * pulse(t, 77, 99, 103, 133)
      let trail = pulse(t, 41, 60, 61, 83) + 0.7 * pulse(t, 90, 105, 109, 133)
      let paddle = pulse(watch, 106, 120, 123, 146) - pulse(watch, 123, 138, 141, 167)
      let breath = sin(Float(tick) * 0.045)
      near = Wing.hover(t, 1)
      far = Wing.hover(t, -1)
      near.rise += V(0.18, 0.21, 0.36) * (cock * idle)
      far.sweep -= V(0.21, 0.28, 0.36) * (cock * idle)
      offset = V(0.059 * look, 0.35 + 0.126 * float - 0.093 * brake, 0.048 * (trail - brake))
      offset += V(0, -0.072, 0.068) * fish - V(0, -0.056, 0.049) * gulp
      offset = V(0, 0.34, 0) + (offset - V(0, 0.34, 0)) * idle
      body = V(0.067 * brake - 0.049 * float, 0.108 * look, 0.07 * look + 0.034 * breath)
      body = (body + V(0.17 * fish - 0.13 * gulp, 0, -0.061 * paddle)) * idle
      face = V(0.041 * trail - 0.027 * brake, 0.125 * look, -0.21 * cock - 0.078 * look)
      face = (face + V(0.16 * fish - 0.17 * gulp, -0.08 * fish, 0)) * idle
      gape = (0.026 + 0.022 * breath + 0.39 * snap) * idle
      sac = (0.022 * breath + 0.107 * swell - 0.047 * gulp) * idle
      tail = (0.19 * trail - 0.21 * brake + 0.27 * fish - 0.28 * gulp) * idle
      crest = (0.14 * (trail - float) - 0.23 * fish + 0.21 * gulp) * idle
      pedal = paddle * idle
      toes = 0.42 + (0.13 * brake - 0.17 * float) * idle
      blink = pulse(watch, 46, 49, 50, 55) + pulse(watch, 229, 233, 238, 244)
      blink += pulse(watch, 364, 367, 368, 374) + pulse(watch, 378, 381, 382, 388)
      blink *= idle
    }

    mutating func both(_ weight: Float, _ pose: Wing) {
      near.pose(weight, pose)
      far.pose(weight, pose)
    }

    // FeatherFlight spaces the two leading-edge contacts seven ticks
    // apart. Hold the second elbow high while the first blade goes by.
    mutating func feather(_ b: BattleBeat, _ live: Float, _ delay: Float) {
      let a = b.performanceAge
      let ace = b.move == .aerialAce
      let h = max(0, b.impact)
      let t = h - delay
      let drive = smooth(h, 0, delay)
      let wind = live * (1 - drive)
      let coil = pulse(a, 2, 19, 22, 37) * wind
      let beat = pulse(a, 22, 39, 41, 59) * wind
      let set = smooth(a, 46, ace ? 70 : 92) * wind
      let slash = drive * (1 - smooth(t, 1, ace ? 8 : 7))
      let back = pulse(t, 1, 7, 8, 18)
      let brake = pulse(t, ace ? 3 : 9, 14, 15, 23)
      let gather = pulse(t, 16, 21, 22, 28)
      both(coil, .cup)
      both(beat, .scoop)
      near.pose(set, ace ? .glide : .cup)
      far.pose(set, ace ? .tuck : .glide)
      near.pose(slash, .cut)
      far.pose(slash, ace ? .tuck : .cup)
      near.pin = slash
      if !ace {
        near.pose(back, .tuck)
        far.pose(back, .cut)
        far.pin = back
      }
      both(brake, .flare)
      both(gather, .glide)
      let strike = ace ? slash : slash - back
      offset.y -= 0.14 * coil + 0.17 * set + 0.16 * (slash + back) + 0.085 * gather
      body += V(0.138 * coil - 0.19 * brake, 0.11 * set, 0.17 * set - 0.12 * strike)
      face += V(0.15 * set + 0.13 * strike, -0.29 * set + 0.23 * strike, -0.15 * set)
      tail += 0.26 * beat - 0.17 * set + 0.3 * strike - 0.24 * brake
      pedal += 0.49 * strike - 0.48 * brake
      toes += 0.42 * brake - 0.21 * set
      gape += 0.14 * coil + (ace ? 0.06 : 0.29) * (slash + back) + 0.14 * brake
      crest -= 0.24 * (slash + back)
      blink += 0.55 * coil + 0.64 * gather
    }

    mutating func plunge(_ b: BattleBeat, _ live: Float, _ delay: Float) {
      let a = b.age
      let t = b.missed ? a - 76 : b.impact
      let approach = smooth(t, 0, delay)
      let wind = live * (1 - approach)
      let coil = pulse(a, 2, 18, 21, 36) * wind
      let up = pulse(a, 22, 37, 41, 57) * wind
      let sail = smooth(a, 40, 68) * wind
      let bank = sin((a - 86) * 0.073) * sail
      let hit = approach * (1 - smooth(t, delay + 1, delay + 7)) * live
      let flare = pulse(t, delay, delay + 7, 19, 30) * live
      let settle = pulse(t, 23, 30, 31, 37) * live
      both(coil, .cup)
      both(up, .scoop)
      both(sail, .glide)
      near.rise += V(0.16, 0.29, 0.36) * bank
      far.rise -= V(0.16, 0.29, 0.36) * bank
      both(hit, .tuck)
      both(flare, .flare)
      both(settle, .scoop)
      offset.y -= 0.12 * coil + 0.24 * sail + 0.17 * hit + 0.09 * settle
      body += V(0.14 * coil + 0.26 * hit - 0.21 * flare, 0.14 * bank, -0.14 * bank)
      face += V(0.21 * sail + 0.09 * hit, -0.2 * bank - 0.23 * flare, 0.18 * bank)
      gape += 0.22 * up + 0.34 * flare
      tail += 0.29 * up - 0.19 * sail + 0.23 * hit - 0.26 * flare
      crest -= 0.24 * hit - 0.17 * flare
      toes += 0.31 * flare - 0.27 * (sail + hit)
      pedal -= 0.54 * flare
      blink += 0.76 * coil + 0.92 * settle
      dive = hit
    }

    // Dip the entire scoop, fill the skin under the jaw, then cinch it
    // against the outgoing column. A last swallow travels into the breast.
    mutating func water(_ b: BattleBeat, _ live: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let hold = live * (1 - smooth(h, 8, 23))
      let dip = pulse(t, 3, 18, 19, 37) * hold
      let draw = pulse(t, 12, 36, 42, 58) * hold
      let fill = pulse(t, 22, 48, 54, 82) * hold
      let jet = smooth(t, 47, 62) * hold
      let kick = pulse(t, 60, 69, 72, 88) * hold
      let pump = sin((t - 63) * 0.31) * jet
      let close = pulse(h, 12, 19, 20, 27)
      let gulp = pulse(h, 18, 26, 27, 36)
      both(dip, .cup)
      both(draw, .scoop)
      both(fill, .flare)
      both(jet, .glide)
      near.rise += V(0.24, 0.39, 0.54) * kick + V(0.09, 0.15, 0.21) * pump
      far.rise += V(0.18, 0.34, 0.47) * kick + V(0.11, 0.16, 0.19) * pump
      both(gulp, .cup)
      // Stay pitched over the lip until the column pinches off, otherwise
      // the socket alignment would push the hanging feet below the floor.
      stream = smooth(b.age, 10, 35) * live * (1 - smooth(h, 12, 23))
      let lean = smooth(b.age, 6, 32) * (1 - smooth(h, 16, 29)) * live * (1.6 - 0.6 * live)
      body.x += 0.11 * dip + 0.78 * lean - 0.08 * close + 0.083 * gulp
      face.x += 0.11 * draw + 0.083 * jet - 0.12 * close
      gape += 0.47 * draw + 0.27 * jet + 0.034 * pump + 0.13 * gulp
      sac += 0.16 * fill - 0.063 * jet - 0.022 * pump + 0.069 * close
      toes += 0.33 * kick + 0.13 * gulp
      tail += 0.33 * draw - 0.41 * kick + 0.12 * pump
      crest += 0.22 * draw - 0.23 * kick - 0.19 * gulp
      blink += 0.65 * draw + kick + 0.94 * close
    }

    mutating func attack(_ b: BattleBeat, _ live: Float, _ delay: Float) {
      let a = b.performanceAge, h = b.impact
      switch b.move {
      case .wingAttack, .aerialAce: feather(b, live, delay)
      case .peck, .fly: plunge(b, live, delay)
      case .waterGun: water(b, live)
      case .supersonic:
        // Three bill claps, each answered by a delayed ripple through
        // the pouch. Alternate the shoulder that catches the recoil.
        let draw = pulse(a, 4, 36, 43, 58) * live
        both(draw, .tuck)
        sac += 0.12 * draw
        face.x += 0.14 * draw
        for i in 0..<3 {
          let t = a - 59 - 24 * Float(i)
          let open = pulse(t, -13, -4, -3, 1) * live
          let shut = pulse(t, -4, 0, 1, 9) * live
          let ripple = pulse(t, 1, 6, 8, 14) * live
          let answer = pulse(t, 3, 10, 11, 22) * live
          if i == 1 { far.pose(answer, .flare) } else { near.pose(answer, .flare) }
          gape += (0.38 + 0.1 * Float(i)) * open
          face.x += 0.17 * shut - 0.12 * answer
          sac += 0.072 * ripple - 0.061 * shut
          crest += 0.18 * ripple
          blink += (i == 2 ? 1 : 0.49) * shut
          tail += 0.26 * shut - 0.18 * answer
        }
      case .gust:
        let t = a + max(0, h)
        let hold = live * (1 - smooth(h, 1, 25))
        let up = pulse(t, 5, 39, 45, 59) * hold
        let cut = pulse(t, 45, 59, 62, 76) * hold
        let flick = pulse(t, 75, 87, 90, 107) * hold
        let push = cut + 0.73 * flick
        both(up + 0.78 * pulse(t, 62, 74, 75, 87) * hold, .cup)
        both(push, .scoop)
        near.roll += 0.36 * push
        far.roll += 0.36 * push
        offset.y += 0.12 * push
        face.x -= 0.21 * push
        gape += 0.33 * push + 0.17 * up
        tail += 0.41 * push - 0.26 * up
        toes += 0.42 * push
      default:
        if b.ranged {
          let hold = live * (1 - smooth(h, 1, 29))
          let fill = pulse(a, 7, 46, 51, 78) * hold
          let call = max(b.force, b.status ? 0 : smooth(a, 46, 76)) * hold
          let rattle = sin((a - 62) * 0.26) * call
          both(fill, .tuck)
          both(call, b.move == .leer ? .glide : .flare)
          offset.y += 0.11 * call - 0.13 * fill
          body.x += 0.18 * fill - 0.08 * call
          face.x += 0.13 * fill + (b.move == .leer ? 0.18 : -0.11) * call
          face.z += 0.14 * rattle
          if b.move != .leer { gape += 0.52 * call + 0.10 * rattle }
          sac += 0.084 * fill - 0.06 * rattle
          tail += 0.23 * rattle
          blink += 0.79 * fill
        } else {
          // Short-range moves lead with the scoop. Arrest the bill first,
          // letting the feet pendulum through on the return.
          let snap = smooth(b.contact ?? 0, 0, b.move == .tackle && b.side < 0 ? 5 : 3)
          let wind = live * (1 - snap)
          let load = pulse(a, 6, 56, 74, 113) * wind
          let run = smooth(a, 84, 157) * wind
          let jab = snap * (1 - smooth(h, 5, 17))
          let bounce = pulse(h, 6, 16, 18, 31)
          both(load, .cup)
          both(run + jab, .tuck)
          both(bounce, .flare)
          offset.y -= 0.14 * load + 0.18 * run + 0.16 * jab
          offset.z += 0.09 * jab - 0.12 * bounce
          body += V(0.19 * run + 0.28 * jab - 0.14 * bounce, 0.21 * load, 0.12 * run)
          face += V(0.18 * run + 0.16 * jab, -0.14 * load, -0.14 * bounce)
          gape += 0.22 * load + (b.move == .bite ? 0.51 : 0.09) * run + 0.23 * bounce
          toes += 0.45 * bounce - 0.21 * run
          pedal += 0.48 * bounce
          tail += 0.22 * jab - 0.16 * bounce
        }
      }
    }

    mutating func receive(_ b: BattleBeat, _ live: Float, _ delay: Float) {
      if b.missed {
        let slip = pulse(b.age, 49, 85, 96, 138)
        near.pose(slip, .tuck)
        far.pose(slip, .flare)
        body.z += 0.36 * slip
        face += V(-0.1, 0.24, -0.3) * slip
        pedal += 0.61 * slip
        return
      }
      let h = b.impact - delay
      let brace = smooth(b.age, 42, 112) * live * (1 - smooth(h, 0, 6))
      let press = b.pressure * live * (1 - smooth(h, 2, 14))
      let shock = pulse(h, 0, 3, 4, 10)
      let wing = b.move == .wingAttack
      let second = wing ? pulse(h, 7, 9, 10, 16) : 0
      let send = pulse(h, wing ? 7 : 2, wing ? 13 : 8, 14, 21)
      let catchUp = pulse(h, 12, 19, 20, min(29, 37 - delay))
      let settle = pulse(b.impact, 22, 29, 30, 37)
      near.pose(brace, .cup)
      far.pose(brace, .tuck)
      near.pose(shock, .scoop)
      far.pose(shock, .flare)
      near.pose(send, .flare)
      far.pose(send, .tuck)
      both(catchUp, .glide)
      both(settle, .cup)
      body += V(0.12, 0.13, -0.12) * brace + V(-0.22, -0.1, 0.07) * press
      body += V(-0.19 * shock + 0.22 * catchUp, 0.27 * (second - shock), 0.31 * send)
      face += V(0.23, 0.21, -0.26) * shock - V(0.24, 0.32, 0.08) * send
      face += V(0.14 * catchUp, -0.19 * second, 0.18 * second)
      offset.y -= 0.12 * brace + 0.17 * catchUp - 0.06 * settle
      offset.z -= 0.14 * shock + 0.067 * press
      gape += 0.24 * press + 0.45 * send + 0.21 * shock
      sac += 0.084 * shock - 0.095 * send + 0.04 * catchUp
      crest += 0.22 * shock - 0.36 * send
      toes += 0.58 * send - 0.28 * catchUp
      pedal += 0.56 * (shock - second)
      tail += 0.29 * shock - 0.37 * send + 0.25 * catchUp
      blink += 0.59 * press + shock + 0.84 * send + second

      if b.knockout {
        let stall = pulse(b.impact, 9, 16, 17, 27)
        let drop = smooth(b.impact, 15, 32)
        let slump = smooth(b.impact, 24, 41)
        fallen = drop
        near.pose(stall, .cup)
        far.pose(stall, .glide)
        both(drop, Wing(V(-0.43, -0.62, -0.57), V(-0.23, -0.48, -0.68), 0.23))
        body += (V(0, 0.19, 0) - body) * drop
        face += (V(0.08 + 0.15 * slump, -0.09, 0.12) - face) * drop
        offset *= 1 - drop
        toes *= 1 - drop
        pedal *= 1 - drop
        gape += (0.31 - 0.24 * slump - gape) * drop
        blink = max(blink, smooth(b.impact, 12, 18))
        tail -= 0.21 * slump
        crest -= 0.14 * slump
      }
    }

    mutating func celebrate(_ t: Float, _ hold: Float, staged: Bool) {
      let bow = pulse(t, 0, 10, 11, 21)
      let push = pulse(t, 10, 19, 20, 30)
      let crown = pulse(t, 20, 32, 39, 55)
      let clap = pulse(t, 38, 46, 47, 58)
      let wave = pulse(t, 46, 58, 61, 78)
      both(bow, .cup)
      both(push, .scoop)
      both(crown, .flare)
      both(clap, .glide)
      near.pose(wave, .cup)
      far.pose(wave, .glide)
      // The result message can wait indefinitely. Keep flying with one
      // shoulder raised and the bill tipped proudly up toward the lens.
      near.pose(0.34 * hold, .flare)
      face += V(-0.11, 0.08, -0.09) * hold
      offset.y += (staged ? 0.07 : 0.25) * push - 0.13 * bow + 0.12 * crown
      body += V(0.14 * bow - 0.18 * crown + 0.13 * clap, 0.24 * wave, 0.17 * wave)
      face += V(-0.19 * crown + 0.12 * clap, 0.13 * bow, -0.17 * wave)
      gape += 0.54 * crown + 0.28 * wave
      sac += 0.085 * bow - 0.08 * clap
      pedal += 0.65 * push - 0.58 * wave
      tail += 0.31 * bow - 0.31 * crown + 0.17 * wave
      blink += bow + clap + 0.68 * crown
    }
  }

  // Match the independent, damage-relative approach clocks in MoveFeather,
  // MoveSoar and MoveGale. No code in the rig predicts a health write.
  private static func arrival(_ b: BattleBeat) -> Float {
    let a = b.performanceAge
    switch b.move {
    case .wingAttack, .aerialAce:
      let ace = b.move == .aerialAce
      let ready = pulse(a, 20, ace ? 68 : 88, 216, 263)
      return 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
    case .fly, .dragonBreath:
      return (b.move == .fly ? 8 : 4) + (5 * (1 - pulse(a, 27, 69, 215, 262))).rounded()
    case .peck: return 4 + (7 * (1 - pulse(a, 26, 73, 225, 263))).rounded()
    case .waterGun, .ember, .scratch: return 2
    case .thunderShock, .bite: return 4
    case .spark: return 6
    case .poisonSting, .rollout: return 7
    default: return 0
    }
  }

  private static func place(_ m: M, _ pivot: V, _ target: V) -> M {
    var result = m
    let p = m * SIMD4(pivot, 0)
    result.columns.3 = SIMD4(target - V(p.x, p.y, p.z), 1)
    return result
  }

  private static func at(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  // Aim the actual middle primary at the feather effect's leading edge.
  // Swing about the socket, preserving elbow bend and pronation. The body
  // takes up the residual distance, without stretching any of the links.
  private static func spread(
    _ joints: [RescueJoint], _ i: Int, _ s: Float, _ w: Wing, _ stage: Pose, _ out: inout [M]
  ) -> V {
    let pivot = joints[i].pivot
    var parent = out[0]
    let root = at(parent, pivot)
    for k in 0..<3 {
      let roll = w.roll * (0.24 + 0.38 * Float(k))
      let pitch = simd_clamp(w.rise[k], -0.84, 1.35)
      let q = Q(angle: -s * w.sweep[k], axis: y) * Q(angle: s * pitch, axis: z)
      let axis = q * Q(angle: roll, axis: x)
      let p = joints[i + k].pivot
      parent = place(out[0] * M(axis), p, at(parent, p))
      out[i + k] = parent
    }
    for j in 0..<3 {
      let p = joints[i + 3 + j].pivot
      let fan = Float(1 - j)
      let fanOut = 0.044 + 0.037 * abs(w.roll)
      let curl = 0.22 * (w.rise.z - w.rise.y) - 0.095 * w.roll * fan
      let q = turn(V(0, -s * fanOut * fan, s * curl))
      out[i + 3 + j] = parent * place(M(q), p, p)
    }
    guard w.pin > 0 else { return .zero }
    // The right primary sits two packed units higher in the GLB.
    let tip = at(out[i + 4], V(s * 1276, s > 0 ? 628 : 630, -197) / 768)
    let stretch = 1 + 0.31 * stage.action.x
    let mark = V(s * 1.275 * stretch, 0.383 * (1 - stage.action.x), 0.252 * stretch)
    let target = Q(angle: stage.action.z, axis: z).act(mark)
    let aim = Q(from: normalize(tip - root), to: normalize(target - root))
    let rotate = simd_slerp(Q(angle: 0, axis: x), aim, w.pin)
    let correction = place(M(rotate), root, root)
    for j in i..<(i + 6) { out[j] = correction * out[j] }
    return (target - root - aim.act(tip - root)) * w.pin
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 310, joints.count == 26, joints[0].name == "Pelipper",
      joints[2].name == "Mandible", joints[7].name == "L_Shoulder", joints[23].name == "R_Web",
      joints[24].name == "L_BrowJoin", joints[25].name == "L_CornerJoin"
    else { return out }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let won = !hero && event.inBattle && event.finish?.won == false
    var busy = pulse(cheer, 0, 10, 60, 80)
    var live: Float = 0
    var stage = Pose(position: .zero, yaw: 0)
    if let b = beat {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : 263
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 39, end)
      let active = max(smooth(b.age, 0, 17) * live, smooth(b.impact, 0, 4))
      busy = max(busy, active * (1 - smooth(b.impact, 21, 37)))
      if b.knockout {
        let release = b.side == side ? 1 - smooth(b.impact, 72, 89) : 1
        busy = max(busy, smooth(b.impact, 0, 9) * release)
      }
    }
    var f = Flight(event.tick, 1 - busy)
    if let b = beat {
      let delay = arrival(b)
      if b.side == side {
        f.attack(b, live, delay)
        if b.knockout && (!hero || event.finish == nil) {
          let t = (b.impact - 34) * 1.5
          f.celebrate(t, won ? smooth(t, 54, 77) : 0, staged: false)
        }
      } else if !b.targetsSelf {
        f.receive(b, live, delay)
      }
      // A long cartridge animation can park the announcement in the
      // ready pose. Keep working the outer panels to maintain altitude.
      let wait = smooth(b.age, 66, 114) * live * (1 - smooth(b.impact, 0, max(3, delay)))
      if wait > 0 {
        let load = Wing.hover(Float(event.tick % 134), near)
        let lift = (load.rise.x - 0.14) * wait
        let tips = (load.rise.z + 0.12) * wait
        f.near.rise += V(0.09 * lift, 0.19 * lift, 0.31 * tips)
        f.far.rise += V(0.12 * lift, 0.15 * lift, 0.24 * tips)
        f.tail -= 0.11 * tips
        f.offset.y -= 0.048 * lift
      }
    } else if won {
      f.celebrate(0, 1, staged: false)
    } else if event.inBattle && cheer == 0 {
      let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      let open = pulse(entry, -1, 8, 10, 21)
      let catchAir = pulse(entry, 10, 22, 26, 39)
      f.both(open, .tuck)
      f.both(catchAir, .flare)
      f.body.x += 0.24 * open - 0.14 * catchAir
      f.gape += 0.34 * catchAir
      f.offset.y -= 0.067 * catchAir
    }
    if cheer > 0 {
      f.celebrate(cheer, 0, staged: true)
      let spring = sin(Float.pi * smooth(cheer, 13, 39))
      let dip = sin(Float.pi * smooth(cheer, 0, 15)) + 0.7 * sin(Float.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
    }

    // Field applies pitch about the floor, then adds lift and yaw. Bank
    // about the airborne keel instead. Keep travel and lift on BattleBeat.
    let undo = Q(angle: -stage.tilt, axis: x)
    let pivot = joints[0].pivot
    let lean = V(f.body.x + 0.72 * sin(stage.tilt), near * f.body.y, near * f.body.z + stage.action.z)
    let q = turn(lean * (1 - f.fallen) + V(0, 0.19, 0) * f.fallen)
    let center = pivot + V(near * f.offset.x, f.offset.y, f.offset.z)
    out[0] = place(M(undo * q), pivot, undo.act(center))
    func child(_ i: Int, _ m: M) -> M {
      let p = joints[i].pivot
      return out[joints[i].parent] * place(m, p, p)
    }
    let gape = min(0.64, max(0, f.gape))
    out[1] = child(1, M(turn(V(f.face.x - 0.51 * gape, near * f.face.y, near * f.face.z))))
    out[2] = child(2, M(Q(angle: gape, axis: x)))
    out[3] = child(3, M(diagonal: SIMD4(1 + f.sac, 1 + 0.6 * f.sac, 1 + 0.42 * f.sac, 1)))
    out[4] = child(4, M(turn(V(f.tail, -0.62 * lean.y, -0.46 * lean.z))))
    out[5] = child(5, M(turn(V(f.crest, -0.34 * near * f.face.y, 0))))

    var shift = V.zero
    for i in [6, 15] {
      let s: Float = i == 6 ? 1 : -1
      let lead = s == near
      let wing = lead ? f.near : f.far
      shift += spread(joints, i + 1, s, wing, stage, &out)
      let close = min(1, max(0, f.blink))
      let vertical = normalize(V(0.11 * s, 1, -0.08))
      var lid = matrix_identity_float4x4
      for k in 0..<3 { lid[k] -= SIMD4(vertical * (0.94 * close * vertical[k]), 0) }
      out[i] = child(i, lid)
      let kick = (lead ? 1 : -1) * f.pedal
      let foot = V(f.toes + 0.39 * kick, s * (0.14 + 0.17 * kick), -s * 0.11)
      out[i + 7] = child(i + 7, M(turn(foot * (1 - f.fallen))))
      out[i + 8] = child(i + 8, M(turn(V(0.37 * f.toes - 0.25 * kick, 0, 0))))
    }
    // Weld the three split rim points in bind space. The offset must
    // compress with the lid and turn with the skull, even at full blink.
    out[24] = out[6]
    out[25] = out[6]
    out[24].columns.3 -= out[6].columns.1 / 768
    out[25].columns.3 += out[6].columns.0 / 768

    // Meet the Water Gun emitter between the two actual rim points.
    // Fly and Peck use the shut tip as the contact point instead.
    if f.stream > 0 || f.dive > 0 {
      let top = at(out[1], V(0, 769, 703) / 768)
      let bottom = at(out[2], V(0, 769, 701) / 768)
      let bill = (top + bottom) * 0.5
      let stretch = 1 + 0.31 * stage.action.x
      let bank = Q(angle: stage.action.z, axis: z)
      let lip = V(0, 0.448 * (1 - stage.action.x), 0.617 * stretch)
      let peck = V(0, 0.5, 0.727)
      let fly = V(0, 0.51 * (1 - stage.action.x), 0.65 * stretch)
      let mark = beat?.move == .fly ? fly : peck
      shift += (bank.act(lip) - bill) * f.stream + (bank.act(mark) - bill) * f.dive
    }
    for i in out.indices { out[i].columns.3 += SIMD4(shift, 0) }
    return out
  }
}
