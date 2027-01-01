import simd

// regular/375.glb, BPEE 399. +Z is the attack lane. Both Beldum arms
// have a rigid ball-ended link, a separately aimed bell and three hooks.
enum MetangRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func place(_ q: Q, _ pivot: V, _ target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private struct Arm {
    // Azimuth from lateral and elevation. Bell swing is from the vertical
    // down through forward, then inward cant and twist about its own bore.
    var link = V2(0.19, -0.46)
    var bell = V(0.48, 0.47, -0.13)
    var grip: Float = 0.06
    var scissor: Float = 0
    var vane: Float = 0
    var trim: Float = 0

    mutating func aim(_ w: Float, _ strut: V2, _ hand: V, _ pinch: Float) {
      link += (strut - link) * w
      bell += (hand - bell) * w
      grip += (pinch - grip) * w
    }
  }

  private struct Motion {
    let near: Float
    var center = V(0, 1.62, -0.17)
    var pitch: Float = 0.13
    var yaw: Float = 0
    var bank: Float = 0
    var glare: Float = 0
    var shut: Float = 0
    var look: Float = 0
    var settle: Float = 0
    var bounce: Float = 0
    var lock: Float = 0
    var farContact = false
    var mark = V.zero
    // Camera-side arm leads. Mirror the whole performance for the foe.
    var lead = Arm()
    var far = Arm()

    // Two independent acquisitions, then a test of the three-jaw clamp.
    // The lens leads the turn. The trailing arm counters the stop before
    // the saucer dips, kicks the vanes out and regains its hover height.
    mutating func patrol(_ tick: Int, _ rest: Float) {
      let t = Float((tick + (near > 0 ? 0 : 121)) % 389)
      let scan = rest * pulse(t, 19, 54, 70, 108)
      let check = rest * pulse(t, 85, 107, 111, 142)
      let drift = rest * pulse(t, 168, 213, 219, 274)
      let dip = rest * pulse(t, 245, 275, 281, 312)
      let rise = rest * pulse(t, 281, 323, 331, 381)
      let test = rest * pulse(t, 140, 165, 180, 221)
      let click = rest * (pulse(t, 156, 162, 165, 174) + pulse(t, 173, 178, 185, 198))
      let flick = rest * pulse(t, 277, 289, 295, 317)
      let lift = pulse(Float(tick % 151), 0, 54, 62, 151) - 0.5
      let lag = pulse(Float((tick + 127) % 151), 0, 54, 62, 151) - 0.5
      center.x += near * (0.114 * scan - 0.097 * drift + 0.047 * rise)
      center.y += 0.119 * lift * rest + 0.064 * scan - 0.093 * dip + 0.123 * rise
      center.z += 0.066 * check - 0.077 * drift + 0.092 * dip
      yaw += near * ((near < 0 ? 0.85 : 0.38) * scan - 0.22 * check - 0.21 * drift)
      pitch += 0.052 * lag * rest - 0.14 * scan + 0.13 * dip - 0.097 * rise
      bank += near * (0.12 * scan - 0.092 * check - 0.14 * test + 0.092 * flick)
      look += near * rest * (pulse(t, 9, 14, 29, 54) - pulse(t, 68, 74, 95, 114))
      glare += 0.56 * check + 0.48 * test + 0.68 * dip
      shut += rest * (pulse(t, 120, 123, 125, 131) + pulse(t, 333, 336, 338, 344))
      lead.link += V2(0.41 * test - 0.25 * scan, 0.09 * lag * rest + 0.21 * test)
      lead.link.y += 0.23 * dip
      lead.bell += V(0.21 * scan + 0.48 * test, 0.12 * drift, -0.62 * test + 0.21 * click)
      lead.grip += 0.53 * click - 0.26 * test
      lead.scissor += 0.12 * test
      far.link += V2(0.32 * check - 0.28 * drift, -0.09 * lag * rest + 0.13 * scan)
      far.link.y += 0.29 * dip
      far.bell += V(0.91 * drift + 0.35 * flick, 0.24 * scan, 0.41 * check)
      far.grip += 0.14 * scan - 0.23 * drift
      lead.vane += 0.29 * scan - 0.24 * drift + 0.43 * flick
      far.vane += 0.32 * drift - 0.26 * scan + 0.31 * flick
      lead.trim += 0.29 * test - 0.13 * dip
      far.trim -= 0.31 * check + 0.25 * dip
    }

    mutating func arrive(_ t: Float, _ end: Float) {
      let fold = 1 - smooth(t, -22, 0)
      let catchUp = pulse(t, -11, 0, 1, end)
      pitch += 0.47 * fold - 0.15 * catchUp
      bank += near * (0.48 * fold - 0.12 * catchUp)
      yaw += near * (-1.47 * fold + 0.18 * catchUp)
      center.y -= 0.13 * catchUp
      lead.aim(fold, V2(0.78, -0.83), V(1.11, 0.84, 0.45), 0.32)
      far.aim(fold, V2(0.42, -0.92), V(0.22, 0.97, -0.59), 0.32)
      lead.vane += 0.51 * catchUp
      far.vane += 0.51 * catchUp
      shut += fold
    }

    // PairEffects supplies Tackle for Steven's Metal Claw. Roll the
    // near gauntlet out, open all three hooks and stop short. Finish on
    // confirmed contact, using the five prepaid ticks on the foe side.
    mutating func claw(_ b: BattleBeat, _ opponent: Int32, _ weight: Float, _ tick: Int) {
      let a = b.performanceAge
      let h = b.impact
      let ready = smooth(a, 64, 161) * weight
      let duration: Float
      switch b.move {
      case .rockSmash: duration = 8
      case .furyCutter: duration = 6 + 3 * (1 - smooth(a, 32, 69) * weight)
      case .cut: duration = 3 + 6 * (1 - smooth(a, 70, 146) * weight)
      case .scratch: duration = 2 + 10 * (1 - smooth(a, 94, 171) * weight)
      case .pound: duration = 4 + 5 * (1 - ready)
      default: duration = (near > 0 ? 5 : 2) + 6 * (1 - ready)
      }
      let release = smooth(b.contact ?? 0, 0, duration)
      let t = (b.contact ?? 0) - duration
      let wind = pulse(a, 6, 62, 75, 119) * weight * (1 - release)
      let sail = pulse(a, 68, 113, 118, 162) * weight * (1 - release)
      let wait = ready * (1 - smooth(t, 0, 10))
      let jab = release * (1 - smooth(t, 4, 17))
      let rake = pulse(t, 0, 5, 6, 15)
      let wrench = pulse(t, 6, 16, 17, 26)
      let brake = pulse(h, 18, 27, 28, 37)
      let ratchet = wait * pulse(Float(tick % 61), 2, 12, 17, 32)
      center.y += -0.13 * wind + 0.24 * sail + 0.19 * wrench - 0.13 * brake
      center.x += near * (-0.17 * sail + 0.16 * wrench)
      let approach = wait * (1 - release)
      center.z += -0.21 * wind + 0.31 * sail + 0.36 * approach + 0.59 * jab + 0.22 * wrench
      pitch += -0.18 * wind + 0.14 * sail + 0.16 * rake - 0.24 * wrench + 0.09 * brake
      bank += near * (0.21 * wind + 0.14 * sail - 0.065 * jab - 0.15 * rake + 0.18 * wrench)
      yaw += near * (0.44 * wind + 0.22 * sail - 0.19 * approach - 0.37 * jab - 0.19 * rake + 0.21 * wrench)
      glare += 0.72 * wind + 0.42 * sail + 0.95 * (approach + jab)
      lead.aim(wind, V2(-0.69, -0.07), V(1.81, -0.14, 0.68), 0.31)
      lead.aim(sail, V2(0.06, 0.18), V(1.85, -0.16, 0.41), -0.24)
      lead.aim(wait, V2(0.89, -0.21), V(1.36, 0.39, 0.29), -0.21)
      lead.aim(jab, V2(1.12, -0.41), V(1.17, 0.44, -0.16), -0.06)
      lead.aim(rake, V2(1.27, -0.49), V(0.99, 0.73, -0.87), 0.35)
      lead.aim(wrench, V2(0.51, -0.71), V(0.39, 0.65, -0.71), 0.29)
      lead.scissor += 0.12 * ratchet * (1 - release)
      far.aim(wind, V2(0.76, -0.55), V(0.96, 0.78, -0.28), 0.25)
      far.aim(max(sail, wait, jab), V2(-0.52, -0.23), V(-0.47, 0.36, 0.24), 0.32)
      far.aim(wrench, V2(0.28, -0.35), V(0.98, 0.49, -0.41), -0.11)
      lead.vane += 0.29 * wind - 0.42 * jab + 0.42 * wrench
      far.vane += 0.31 * wait + 0.26 * ratchet + 0.39 * rake
      // Solve at the actual claw triangle, not at a guessed wrist radius.
      // BattleInk offsets the spark differently for the two attack lanes.
      let depth: Float = opponent == 288 ? 0.83 : opponent == 277 ? 0.35 : near < 0 ? 0.53 : 0.30
      lock = release * (1 - smooth(t, 0, 7))
      switch b.move {
      case .scratch: mark = V(near * 0.21, 0.68, 1.84)
      case .cut: mark = V(near * 0.21, 0.60, 1.94)
      case .rockSmash: mark = V(near * 0.079, 0.573, 2.18)
      case .furyCutter: mark = V(near * 0.25, 0.66, 2.19)
      default: mark = V(0, 0.52, 2.6 - depth)
      }
      mark += V(-near * 0.22, -0.095, 0.14) * rake
    }

    // Psychic draws a sphere between the two bells, then holds the
    // opponent in a twisting field. Confusion uses a one-handed pendulum.
    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let a = b.age, h = b.impact
      let one = b.move == .confusion
      let release = weight * (1 - smooth(h, 0, 9))
      let gather = pulse(a, 5, 39, 44, 64) * release
      let push = pulse(a, 43, one ? 64 : 62, 71, 102) * release
      let hold = smooth(a, 68, 109) * release
      let sway = hold * sin((a + max(0, h) - 86) * 0.115)
      let crush = pulse(h, 0, one ? 6 : 5, 8, 17)
      let free = pulse(h, 9, 18, 20, 33)
      center.y += 0.12 * gather + 0.14 * hold - 0.21 * crush + 0.058 * free
      center.z -= 0.14 * gather + 0.22 * push + 0.15 * hold
      pitch += -0.28 * gather + 0.13 * push - 0.25 * hold + 0.31 * crush - 0.17 * free
      bank += near * (0.21 * sway + 0.13 * gather - 0.14 * crush)
      glare += 0.76 * gather + 0.42 * hold + 0.86 * crush
      look -= near * 0.51 * sway
      lead.aim(gather, V2(1.08, -0.79), V(0.62, 0.95, -0.46), 0.26)
      far.aim(gather, V2(1.06, -0.87), V(0.41, 0.91, 0.51), 0.26)
      lead.aim(push, V2(0.64, 0.09), V(1.53, 0.21, 0.65), -0.24)
      far.aim(push, V2(0.48, -0.22), V(1.37, 0.38, -0.45), -0.23)
      lead.aim(hold, V2(0.86, -0.14), V(1.37, 0.46, 0.31), -0.20)
      far.aim(hold, one ? V2(-0.46, -0.12) : V2(0.86, -0.19),
              one ? V(-0.35, 0.45, 0.72) : V(1.31, 0.46, 0.31), one ? 0.33 : -0.20)
      lead.bell += V(0.31, 0.13, 0.54) * sway
      far.bell -= V(0.31, 0.13, 0.54) * sway
      lead.aim(crush, V2(1.03, -0.51), V(0.87, 0.89, -0.71), 0.35)
      far.aim(crush, V2(0.92, -0.64), V(0.71, 0.82, -0.71), 0.35)
      lead.aim(free, V2(-0.14, -0.16), V(0.38, 0.06, -0.53), -0.25)
      far.aim(free, V2(-0.44, -0.28), V(0.21, 0.09, -0.46), -0.22)
      lead.vane += 0.38 * push + 0.34 * sway - 0.42 * crush
      far.vane += 0.38 * push - 0.34 * sway - 0.42 * crush
    }

    // Light Screen fans from the middle. Reflect catches at 64, passes
    // across the nose by 88 and drives the far bell into the mirror at 107.
    mutating func screen(_ b: BattleBeat, _ weight: Float, _ lane: V) {
      let a = b.age
      let set = pulse(a, 5, 36, 40, 61) * weight
      let take = pulse(a, 39, 63, 66, 87) * weight
      let mirror = b.move == .reflect
      let kick = pulse(a, mirror ? 107 : 101, mirror ? 117 : 110, 119, 139) * weight
      let fan = pulse(a, 64, 101, 136, 185) * weight
      let open = mirror ? pulse(a, 119, 137, 145, 182) * weight : fan
      center.z -= 0.13 * set + 0.38 * take + 0.42 * fan
      center.y += 0.08 * set - 0.16 * kick
      pitch += 0.14 * set - 0.19 * take - 0.22 * kick
      glare += 0.54 * set + 0.63 * kick
      if mirror {
        let pass = pulse(a, 64, 78, 88, 105) * weight
        let stamp = pulse(a, 88, 107, 108, 124) * weight
        yaw += near * (0.11 * take - 0.44 * pass + 0.31 * stamp)
        bank += near * (0.23 * take - 0.22 * pass + 0.13 * stamp)
        pitch -= 0.14 * take + 0.07 * stamp
        look += near * (take - pass)
        lead.aim(set, V2(0.45, -0.77), V(0.38, 0.82, 0.43), 0.27)
        far.aim(set, V2(0.47, -0.67), V(0.61, 0.73, -0.56), 0.27)
        lead.aim(take, V2(0.89, -0.49), V(0.71, 0.94, -0.31), -0.11)
        lead.aim(pass, V2(-0.19, -0.33), V(1.42, 0.09, 0.71), 0.28)
        far.aim(pass, V2(1.13, -0.54), V(0.86, 1.02, -0.57), -0.15)
        far.aim(stamp, V2(1.09, -0.37), V(1.29, 0.91, 0.48), 0.32)
        lead.aim(stamp, V2(-0.55, -0.31), V(-0.43, 0.36, -0.32), 0.21)
        far.aim(kick, V2(0.04, 0.18), V(1.83, 0.34, 0.20), -0.17)
        // Same two catches and fixed final hub as MoveVeil.mirrorGuard.
        let first = pulse(a, 44, 62, 64, 75)
        let second = pulse(a, 75, 87, 88, 101)
        let punch = pulse(a, 90, 107, 107, 118)
        farContact = a >= 75
        lock = (first + second + punch) * weight
        mark = lane + (farContact ? V(-near * 0.108, 0.864, 0.283) : V(near * 0.15, 0.848, 0.314))
        mark += (V(-0.046, 0.76, 0.89) - mark) * smooth(a, 88, 107)
      } else {
        // Cup the seed under the bow, carry it up between the hooks,
        // then part the two bells as the outer panes unfold.
        yaw *= 1 - max(set, take)
        pitch -= 0.34 * set
        center.z -= 0.46 * set + 0.13 * take
        lead.aim(set, V2(1.07, -0.44), V(1.17, 0.97, 0.32), 0.24)
        far.aim(set, V2(1.07, -0.44), V(1.17, 0.97, 0.32), 0.24)
        lead.aim(take, V2(1.04, -0.59), V(1.12, 0.81, -0.41), -0.19)
        far.aim(take, V2(1.04, -0.59), V(1.12, 0.81, -0.41), -0.19)
      }
      let spread = mirror ? V2(0.31, -0.49) : V2(0.38, 0.11)
      let guardAngle = mirror ? V(0.89, 0.51, 0.27) : V(1.06, -0.24, 0.56)
      lead.aim(open, spread, guardAngle, -0.19)
      far.aim(open, spread, guardAngle, -0.19)
      lead.vane += 0.41 * fan - 0.23 * set
      far.vane += 0.41 * fan - 0.23 * kick
    }

    // Retract both arms behind the fins, then spear the interrupted
    // sidestep in Pursuit or hit straight down the lane with the nose.
    mutating func ram(_ b: BattleBeat, _ weight: Float, _ nose: V) {
      let chase = b.move == .pursuit
      let a = b.performanceAge
      let loaded = smooth(a, 32, 81) * weight
      let delay: Float = chase ? 7 + 3 * (1 - loaded) : b.move == .facade ? 7 : 6
      let t = b.impact - delay
      let rush = smooth(b.impact, 0, delay)
      let coil = pulse(a, 3, 23, 28, 46) * weight * (1 - rush)
      let tucked = (loaded + (1 - loaded) * rush) * (1 - smooth(t, 4, 17))
      let drive = rush * (1 - smooth(t, 1, 14))
      let rebound = pulse(t, 4, 13, 14, 25)
      let brace = pulse(t, 0, 3, 4, 10)
      center.y += -0.13 * coil + 0.094 * tucked - 0.25 * drive
      pitch += 0.21 * coil - 0.16 * tucked + 0.63 * drive - 0.18 * rebound
      bank += near * (0.24 * tucked - 0.31 * drive - 0.16 * rebound)
      glare += 0.87 * tucked
      lead.aim(tucked, V2(-0.91, -0.27), V(-0.83, 0.37, 0.24), 0.31)
      far.aim(tucked, V2(-0.88, -0.13), V(-0.61, 0.32, 0.36), 0.31)
      lead.aim(rebound, V2(0.46, -0.24), V(0.97, 0.26, 0.66), -0.17)
      far.aim(rebound, V2(0.25, -0.43), V(0.58, 0.71, 0.35), -0.24)
      lead.vane -= 0.29 * tucked - 0.56 * brace
      far.vane -= 0.29 * tucked - 0.53 * brace
      let contact = chase ? V(near * 0.375, 0.844, 2.385) : V(0, b.move == .facade ? 0.79 : 0.64, 1.92)
      let target = contact + V(near * 0.12, 0.04, 0.14) * brace
      yaw += (near * (chase ? 0.21 : 0.03) - yaw) * drive
      center += (target - rotation.act(nose) - center) * drive
    }

    var rotation: Q {
      Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: bank, axis: z)
    }

    // Plate up for a status move, or bank past the target on a miss.
    mutating func drive(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let set = pulse(b.performanceAge, 4, 39, 42, 76) * weight * (1 - smooth(h, 0, 8))
      let push = smooth(b.performanceAge, 44, 83) * weight * (1 - smooth(h, 1, 16))
      let hit = pulse(h, 0, 6, 8, 19)
      let back = pulse(h, 9, 19, 21, 34)
      let brace = b.targetsSelf
      let effort = b.status ? b.force * weight : push + 0.38 * hit
      pitch += -0.21 * set + 0.13 * effort - 0.18 * back
      bank += near * (0.16 * set - 0.12 * effort + 0.13 * back)
      center.y += 0.14 * set - 0.13 * effort + 0.11 * back
      center.z -= b.ranged ? 0.08 * effort : 0.41 * push + 0.29 * hit
      glare += 0.43 * set + 0.81 * effort
      let guardLink = brace ? V2(1.1, -0.69) : V2(-0.82, -0.14)
      let guardBell = brace ? V(1.12, 0.79, -0.18) : V(-0.77, 0.37, 0.24)
      lead.aim(set, V2(0.58, -0.19), V(1.28, 0.38, 0.57), -0.21)
      far.aim(set, V2(0.51, -0.39), V(0.84, 0.66, 0.42), -0.16)
      lead.aim(min(1, effort), guardLink, guardBell, 0.29)
      far.aim(min(1, effort), guardLink, guardBell, 0.29)
      lead.vane -= 0.32 * effort
      far.vane -= 0.32 * effort
      lead.bell.x += 0.62 * back
      far.bell.x += 0.41 * back
      if b.missed && !b.ranged {
        let slash = pulse(b.age, 69, 95, 98, 116)
        let skid = pulse(b.age, 94, 115, 117, 143)
        lead.aim(slash, V2(0.97, -0.39), V(1.37, 0.48, -0.81), -0.19)
        far.aim(skid, V2(0.48, -0.32), V(1.15, 0.34, 0.27), -0.21)
        yaw += near * (-0.72 * slash + 0.23 * skid)
        bank += near * (0.27 * slash - 0.24 * skid)
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ tick: Int, _ lane: V) {
      if b.targetsSelf { return }
      if b.missed {
        let slip = pulse(b.age, 44, 82, 96, 139)
        let drag = pulse(b.age, 77, 105, 108, 143)
        bank += near * (0.37 * slip - 0.19 * drag)
        pitch -= 0.24 * slip
        lead.aim(slip, V2(-0.64, -0.18), V(-0.72, 0.38, -0.33), 0.27)
        far.aim(slip, V2(0.74, -0.38), V(1.53, 0.56, 0.62), -0.22)
        far.vane += 0.43 * drag
        return
      }
      let h = b.impact
      let delay: Float
      switch b.move {
      case .psychic, .rockSmash: delay = 8
      case .dig, .pursuit, .facade, .futureSight: delay = 7
      case .headbutt, .rockSlide, .furyCutter, .armThrust: delay = 6
      case .earthquake: delay = 4
      case .cut, .leafBlade, .magnitude: delay = 3
      case .scratch: delay = 2
      default: delay = 0
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 43, 108) * weight * (1 - smooth(t, 0, 5))
      let pressure = min(1, b.pressure) * weight * (1 - smooth(h, 0, 15))
      let stutter = pressure * sin(Float(tick % 15) * (2 * .pi / 15))
      let hit = pulse(t, 0, 3, 5, 13)
      let drag = pulse(t, 1, 6, 7, 19)
      let swing = pulse(t, 7, 18, 19, 29)
      let catchUp = pulse(t, 17, 23, 24, 29)
      let shock = b.move == .dig ? -0.41 * hit : 0.27 * hit
      center.z -= 0.13 * brace + 0.16 * hit
      center.y += 0.07 * brace + 0.08 * hit - 0.17 * swing
      bank += near * (0.11 * brace + shock - 0.14 * swing + 0.034 * stutter)
      pitch += 0.13 * brace - 0.28 * hit + 0.21 * swing - 0.12 * pressure
      yaw += near * (-0.22 * drag + 0.13 * catchUp)
      shut += max(hit, 0.76 * pressure + 0.13 * stutter)
      glare += 0.61 * brace + 0.49 * catchUp
      lead.aim(brace, V2(0.85, -0.41), V(1.19, 0.67, -0.33), 0.29)
      far.aim(brace, V2(0.48, -0.55), V(0.68, 0.67, 0.26), 0.25)
      lead.aim(drag, V2(0.39, 0.32), V(1.55, -0.09, -0.61), -0.26)
      far.aim(drag, V2(0.26, -0.06), V(0.92, -0.34, 0.49), -0.22)
      lead.aim(swing, V2(-0.39, -0.19), V(-0.56, 0.37, 0.41), -0.08)
      far.aim(swing, V2(-0.38, -0.35), V(-0.42, 0.26, -0.33), -0.14)
      lead.bell.x += 0.34 * catchUp + 0.07 * stutter
      far.bell.x += 0.25 * catchUp - 0.11 * stutter
      lead.vane += 0.49 * drag - 0.35 * swing
      far.vane += 0.43 * swing - 0.26 * hit
      if b.knockout {
        // Lose suspension. The trailing arm folds a beat later. Arrest
        // the stage's return before the bell rims meet the ground.
        let fall = smooth(t, 10, 26)
        let stop = smooth(t, 10, 22)
        let slack = smooth(t, 12, 27)
        // The two rolled plate edges and the belly make a tripod.
        let left = V2(-0.39, 0.4886), right = V2(-0.39, 0.4942)
        let dropped = V(1.46, -0.26, -0.18)
        lead.aim(smooth(t, 8, 23), near > 0 ? left : right, dropped, -0.11)
        far.aim(slack, near > 0 ? right : left, dropped, -0.11)
        pitch += (0.39 - pitch) * fall
        bank += (near * 0.28 - bank) * stop
        bank *= 1 - smooth(t, 20, 28)
        yaw += (near * 0.23 - yaw) * fall
        center.x += (near * 0.07 - center.x) * stop
        center.z += (-0.45 - center.z) * stop
        shut = max(shut, smooth(t, 0, 3))
        settle = fall
        let u = min(1, max(0, (t - 26) / 7))
        bounce = 0.064 * (4 * u * (1 - u)) + lane.y * smooth(h, 35, 47)
      }
    }

    // Lock the two arms against the chest, spin out to full span, then
    // click the claws in succession. MoveFinish owns the ally's extra lift.
    mutating func salute(_ t: Float, _ staged: Bool, _ proud: Float) {
      let crouch = pulse(t, 0, 11, 12, 24)
      let turn = smooth(t, 6, 57)
      let open = pulse(t, 12, 25, 32, 47)
      let brake = pulse(t, 32, 44, 46, 57)
      let raise = max(proud, pulse(t, 41, 55, 64, 80))
      let snap = pulse(t, 52, 56, 60, 68)
      center.y += (staged ? 0.08 : 0.32) * open - 0.13 * crouch - 0.11 * brake + 0.07 * raise
      pitch += 0.21 * crouch - 0.26 * open + 0.23 * brake - 0.22 * raise
      bank += near * (0.14 * crouch - 0.31 * open + 0.17 * brake + 0.11 * raise)
      yaw += near * (0.27 * crouch - 2 * .pi * turn - 0.12 * brake)
      glare += 0.67 * crouch - 0.28 * raise
      shut += 0.87 * brake
      lead.aim(crouch, V2(0.56, -0.68), V(0.87, 0.91, -0.44), 0.32)
      far.aim(crouch, V2(0.68, -0.19), V(0.61, 0.81, -0.39), 0.32)
      lead.aim(open, V2(-0.24, 0.14), V(1.19, -0.76, -0.51), -0.14)
      far.aim(open, V2(0.36, -0.11), V(0.56, -0.69, 0.41), -0.21)
      lead.aim(raise, V2(0.19, 0.18), V(2.24, 0.09, 0.51), -0.24)
      far.aim(raise, V2(0.47, -0.51), V(0.86, 0.57, -0.32), 0.27)
      lead.grip += 0.55 * snap
      far.grip -= 0.39 * pulse(t, 46, 50, 51, 56)
      lead.vane += 0.41 * open + 0.23 * raise
      far.vane += 0.41 * open + 0.32 * brake
    }
  }

  // Work in hull space. Aim the bell independently of the strut, but
  // constrain the two transforms to agree at the center of the small ball.
  private static func solve(_ arm: Arm, _ s: Float, _ base: Int, _ joints: [RescueJoint],
                            _ motion: Motion, _ out: inout [M]) {
    let shoulder = joints[base].pivot
    let elbow = joints[base + 1].pivot
    let l = arm.link, a = arm.bell
    let along = V(s * cos(l.x) * cos(l.y), sin(l.y), sin(l.x) * cos(l.y))
    let strut = Q(from: normalize(elbow - shoulder), to: along)
    let hinge = shoulder + strut.act(elbow - shoulder)
    let shaft = V(-0.5 * s, -0.8660254, 0)
    let straighten = Q(angle: s * .pi / 6, axis: z)
    let bell = Q(angle: -a.x, axis: x) * Q(angle: -s * a.y, axis: z)
      * Q(angle: s * a.z, axis: y) * straighten
    out[base] = place(strut, shoulder, shoulder)
    out[base + 1] = place(bell, elbow, hinge)
    // Each radial hinge closes toward the same point on the bore.
    let across = V(s * 0.8660254, -0.5, 0)
    for i in 0..<3 {
      let finger = base + 2 + i
      let pivot = joints[finger].pivot
      let side = Float(1 - i)
      let radial = i == 1 ? -across : 0.5 * across + (0.8660254 * side) * z
      let curl = min(0.35, max(-0.26, arm.grip + side * arm.scissor))
      let q = Q(angle: curl, axis: cross(radial, shaft))
      out[finger] = out[base + 1] * place(q, pivot, pivot)
    }
    for i in 0..<2 {
      let fin = base + 5 + i
      let p = joints[fin].pivot
      let lift = normalize(cross(V(p.x, 0, p.z), y))
      let cant = arm.vane + (i == 0 ? arm.trim : -arm.trim)
      let q = Q(angle: cant, axis: lift) * Q(angle: s * arm.trim * 0.41, axis: y)
      out[fin] = place(q, p, p)
    }

    // Two shutters run along the sloped face of the recess. Close the
    // nose corner first for focus, leave a thin black line on shutdown.
    let closed = min(1, motion.shut)
    let focus = min(1, max(0, motion.glare - 0.14 * s * motion.look))
    let tilt = V(-s * 0.17, -1, 0.51)
    for i in 0..<2 {
      let slit = max(closed, (i == 0 ? 0.49 : 0.18) * focus)
      out[base + 7 + i].columns.3 += SIMD4(tilt * (0.138 * slit), 0)
      out[base + 9 + i].columns.3 -= SIMD4(tilt * (0.056 * slit), 0)
    }
    let sight = V(0.84, 0, -s * 0.5425864)
    let gaze = 0.026 * motion.look - s * 0.012 * focus
    let dark = smooth(closed, 0.58, 0.97)
    let iris = sight * gaze + tilt * (0.016 * focus + 0.037 * closed)
    let recess = V(0.52 * s, 0.32, 0.8)
    out[base + 11].columns.3 += SIMD4(iris - recess * (0.053 * dark), 0)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 399, joints.count == 25, joints[0].name == "Saucer",
      joints[1].name == "LStrut", joints[14].name == "RGauntlet", joints[24].name == "RLens"
    else { return out }
    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = event.inBattle && own ? event.finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    beat?.apply(&stage, actor: side)
    let direction = V2(0.8, -0.6) * side
    let lane = V(dot(stage.position, V2(direction.y, -direction.x)), stage.lift,
                 dot(stage.position, direction))
    var motion = Motion(near: -side)
    var busy: Float = 0
    var weight: Float = 1
    var win = cheer
    if let b = beat {
      let end: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425
        : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 47, end)
      let active = smooth(b.age, 0, 21) * weight * (1 - smooth(b.impact, 17, 37))
      if b.side == side || !b.targetsSelf {
        busy = max(active, pulse(b.impact, 0, 5, 16, 37))
      }
      if b.knockout {
        if b.side != side { busy = max(busy, smooth(b.impact, 0, 8)) }
        else if !own || event.finish == nil { win = max(0, b.impact - 31) * 1.39 }
      }
    } else if event.inBattle {
      let t = own ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
      let end: Float = own ? 7 : 23
      if t >= -27 && t < end {
        motion.arrive(t, end)
        busy = 1 - smooth(t, 0, end)
      }
    }
    let won = event.inBattle && !own && event.finish?.won == false
    let proud: Float = won ? beat.map { smooth($0.impact, 69, 87) } ?? 1 : 0
    if win > 0 || proud > 0 {
      motion.salute(win, cheer > 0, proud)
      busy = max(busy, pulse(win, 0, 11, 59, 80), proud)
    }
    motion.patrol(event.tick, 1 - busy)
    if let b = beat {
      let attack = b.side == side
      let claw = attack && !b.missed && [.tackle, .pound, .scratch, .cut, .furyCutter, .rockSmash].contains(b.move)
      if claw {
        motion.claw(b, own ? event.foe.species : event.ally.species, weight, event.tick)
      } else {
        motion.center += lane
        motion.yaw += stage.yaw
        motion.pitch += 0.54 * stage.tilt
        motion.bank += 0.52 * stage.action.z
        if !attack { motion.defend(b, weight, event.tick, lane) }
        else if b.move == .psychic || b.move == .confusion { motion.cast(b, weight) }
        else if b.move == .lightScreen || b.move == .reflect { motion.screen(b, weight, lane) }
        else if !b.missed && [.headbutt, .pursuit, .facade].contains(b.move) {
          motion.ram(b, weight, V(0, 1233, 857) / 768 - joints[0].pivot)
        } else { motion.drive(b, weight) }
      }
    }

    let rotation = motion.rotation
    let pivot = joints[0].pivot
    var low = rotation.act(V(0, 789, 453) / 768 - pivot).y
    for base in [1, 13] {
      let s: Float = base == 1 ? 1 : -1
      let lead = s == motion.near
      solve(lead ? motion.lead : motion.far, s, base, joints, motion, &out)
      var tips = V.zero
      for (i, p) in [V(s * 645, 0, 357), V(s * 462, 106, 235), V(s * 645, 0, 114)].enumerated() {
        let tip = rotation.act(point(out[base + 2 + i], p / 768) - pivot)
        low = min(low, tip.y)
        tips += tip
      }
      if lead != motion.farContact {
        motion.center += (motion.mark - tips / 3 - motion.center) * motion.lock
      }
      // The cuffs are not mirrors. In particular the flat edge beside
      // the aft claw is seven quantization units farther out on the right.
      let rimPoints = s > 0
        ? [V(481, 337, 140), V(608, 264, 0), V(781, 164, 7), V(894, 99, 127),
           V(895, 98, 342), V(782, 163, 466), V(621, 256, 478), V(482, 337, 333)]
        : [V(482, 337, 139), V(621, 256, -7), V(782, 163, 6), V(895, 98, 130),
           V(894, 99, 345), V(781, 164, 465), V(608, 264, 471), V(481, 337, 332)]
      for p in rimPoints {
        let rim = point(out[base + 1], V(s * p.x, p.y, p.z) / 768)
        low = min(low, rotation.act(rim - pivot).y)
      }
    }
    let floor = -low + motion.bounce
    let gap = motion.center.y - floor
    // Ease into magnetic support before the lowest claw touches. Only
    // a knockout releases the last handspan of air.
    let ease = max(0, 0.13 - abs(gap - 0.14))
    let air = max(0.14, gap) + ease * ease / 0.52
    motion.center.y = floor + air * (1 - motion.settle)

    // Metal pitches about the floor after skinning. Undo that frame
    // before placing the hull, retaining the trainer-facing victory turn.
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    let tilt = stage.tilt + 0.12 * (crouch - spring)
    let undo = Q(angle: -tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let hull = place(undo * rotation, pivot, undo.act(motion.center - lane))
    for i in out.indices { out[i] = hull * out[i] }
    return out
  }
}
