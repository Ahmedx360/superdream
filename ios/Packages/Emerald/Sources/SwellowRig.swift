import simd

// Regular 305, bound by skin277.mjs. The supplied bird stands upright with
// its spread wings nearly vertical, toes in the air and tail tips at y=0.
// Work in the keel's flight frame, measuring incidence from the bind chord.
enum SwellowRig {
  private typealias V = SIMD3<Float>
  private typealias Four = SIMD4<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func rx(_ a: Float) -> Q { Q(angle: a, axis: x) }
  private static func ry(_ a: Float) -> Q { Q(angle: a, axis: y) }
  private static func rz(_ a: Float) -> Q { Q(angle: a, axis: z) }
  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Absolute elevations of humerus, ulna, carpus and outer hand. On the
  // recovery stroke the wrist stays high while the long primaries slip
  // back edge-on. The hand opens into the air before the elbow drives down.
  private struct Wing {
    var rise: Four
    var sweep, chord, flex, fan: Float

    init(_ rise: Four, _ sweep: Float, _ chord: Float, _ flex: Float, _ fan: Float) {
      self.rise = rise
      self.sweep = sweep
      self.chord = chord
      self.flex = flex
      self.fan = fan
    }

    static let plane = Wing(Four(0.02, 0.03, 0.04, 0.08), 0.06, 0.98, 0.02, 0.12)
    static let lift = Wing(Four(0.86, 0.99, 0.84, 0.44), 0.19, 0.77, -0.14, 0.56)
    static let reach = Wing(Four(0.19, 0.40, 0.58, 0.74), -0.09, 0.82, 0.21, 0.94)
    static let press = Wing(Four(-0.59, -0.54, -0.35, -0.11), -0.19, 0.82, 0.19, 0.88)
    static let bottom = Wing(Four(-0.23, -0.41, -0.58, -0.64), 0.04, 1.14, -0.08, 0.38)
    static let fold = Wing(Four(0.52, 0.38, -0.04, -0.54), 0.66, 1.28, -0.18, -0.31)
    static let dart = Wing(Four(0.08, 0.21, 0.03, -0.18), 1.04, 1.06, -0.09, -0.48)
    static let brake = Wing(Four(0.41, 0.62, 0.63, 0.53), -0.34, 0.45, 0.14, 1.0)
    static let blade = Wing(Four(-0.14, -0.17, -0.055, 0.02), -0.11, 1.02, 0.015, 0)
    static let limp = Wing(Four(-0.42, -0.53, -0.46, -0.39), 0.91, 1.25, -0.12, -0.32)

    mutating func blend(_ pose: Wing, _ weight: Float) {
      let w = min(1, max(0, weight))
      rise += (pose.rise - rise) * w
      sweep += (pose.sweep - sweep) * w
      chord += (pose.chord - chord) * w
      flex += (pose.flex - flex) * w
      fan += (pose.fan - fan) * w
    }

    static func beat(_ t: Float) -> Wing {
      var w = lift
      w.blend(.reach, smooth(t, 0, 0.17))
      w.blend(.press, smooth(t, 0.13, 0.36))
      w.blend(.bottom, smooth(t, 0.32, 0.48))
      w.blend(.fold, smooth(t, 0.46, 0.74))
      w.blend(.lift, smooth(t, 0.69, 1))
      return w
    }
  }

  private struct Bird {
    let near: Float
    var lead = Wing.plane, far = Wing.plane
    var center = V(0, 0.82, 0.012)
    var pitch: Float = 0.72, bank: Float = 0, heading: Float = 0
    var gaze = V.zero
    var gape: Float = 0, plume: Float = 0
    var rudder: Float = 0, spread: Float = 0, trail: Float = 0, whip: Float = 0
    var extend: Float = 0, grip: Float = 0, stagger: Float = 0
    var tip: Float = 0, bill: Float = 0
    var flyingCut = false

    mutating func both(_ w: Wing, _ t: Float) {
      lead.blend(w, t)
      far.blend(w, t)
    }

    init(_ tick: Int, _ side: Float) {
      near = -side
      // Three beats and a long, shallow banking glide. Lose height through
      // the glide, pick it back up just after the first power stroke.
      let t = Float((tick + (side > 0 ? 0 : 49)) % 132)
      let phase: Float
      if t < 25 { phase = t / 25 }
      else if t < 48 { phase = (t - 25) / 23 }
      else { phase = min(1, (t - 48) / 28) }
      let coast = pulse(t, 51, 63, 114, 132)
      let surge = pulse(phase, 0.22, 0.56, 0.62, 1) * (1 - coast)
      let tuck = pulse(phase, 0.45, 0.71, 0.71, 0.98) * (1 - coast)
      let wind = pulse(t, 41, 72, 79, 114) - 0.65 * pulse(t, 93, 114, 116, 132)
      let correction = pulse(t, 90, 98, 99, 111)
      both(.beat(phase), 1 - coast)
      lead.rise += Four(0.09, 0.17, 0.18, 0.11) * correction
      far.sweep += 0.16 * correction
      bank = near * (0.128 * wind - 0.047 * correction)
      heading = -near * (0.117 * wind + 0.055 * tuck)
      let climb = pulse(t, 2, 56, 66, 132)
      center.x = near * (0.064 * wind - 0.037 * correction)
      center.y += 0.111 * climb + 0.084 * surge - 0.049 * coast
      center.z += 0.073 * wind - 0.029 * tuck
      pitch += 0.154 * coast - 0.083 * surge - 0.074 * tuck
      rudder = 0.06 * surge - 0.12 * tuck - 0.13 * coast
      trail = 0.21 * wind - 0.085 * correction
      spread = 0.45 * tuck - 0.31 * coast
      whip = 0.081 * tuck - 0.052 * surge
      plume = -0.103 * surge + 0.061 * tuck
      stagger = 0.3 * wind
      // Lock the horizon, then a fast one-eye check, a second look lower
      // and a two-part chirrup. The head leads the change of course.
      let a = Float((tick + (side > 0 ? 63 : 0)) % 337)
      let glance = pulse(a, 27, 34, 53, 61) + 0.57 * pulse(a, 62, 67, 75, 82)
      let check = pulse(a, 188, 196, 207, 221)
      let chirp = pulse(a, 235, 238, 240, 246) + 0.77 * pulse(a, 247, 251, 252, 261)
      gaze = V(0.075 + 0.14 * check - 0.13 * chirp, near * (0.44 * glance - 0.33 * check),
               near * (0.19 * glance + 0.11 * check))
      gape = 0.30 * chirp
      plume += 0.13 * pulse(a, 238, 248, 257, 269)
    }

    // An idle look or chirp mustn't pull the bill off its mark. Leave the
    // flight rhythm running under the cue, including a held announcement.
    mutating func sight(_ amount: Float) {
      gaze += (V(0.07, 0, 0) - gaze) * amount
      gape *= 1 - amount
      plume *= 1 - 0.65 * amount
    }

    // Let the leading wing cross the lane before the opposite wing cuts
    // back. Ace holds the second wing against the back for a single pass.
    mutating func feather(_ b: BattleBeat, _ t: Float, _ w: Float) {
      let a = b.performanceAge
      let ace = b.move == .aerialAce
      let close = smooth(b.impact, 0, b.impact - t)
      let wait = (1 - close) * w
      let dip = pulse(a, 2, 20, 23, 35) * wait
      let climb = pulse(a, 19, 31, 35, 53) * wait
      let pump = pulse(a, 32, 45, 47, 63) * wait
      let set = smooth(a, ace ? 46 : 56, ace ? 76 : 91) * wait
      center.y -= 0.17 * dip + 0.14 * climb + (ace ? 0.29 : 0.13) * set
      center.z -= 0.096 * dip
      pitch += 0.14 * dip - 0.27 * climb + 0.09 * set
      both(.fold, dip)
      both(.lift, climb)
      both(.press, pump)
      if ace {
        lead.blend(.plane, set)
        far.blend(.lift, set)
        bank += near * (0.21 * climb - 0.46 * set)
        gaze.x += 0.22 * set
        spread -= 0.47 * set
      } else {
        lead.blend(.lift, set)
        far.blend(.fold, set)
        heading -= near * 0.19 * set
        gaze.y -= near * 0.4 * set
        spread += 0.39 * set
      }
      let first = close * (1 - smooth(t, ace ? 2 : 1, ace ? 9 : 7))
      let second = ace ? 0 : pulse(t, 1, 7, 8, 15)
      let cut = first + second
      let roll = ace ? 0 : pulse(t, 1, 3.7, 4.3, 7)
      let flare = pulse(t, ace ? 4 : 9, ace ? 10 : 16, ace ? 12 : 17, 25)
      let home = pulse(t, 16, 21, 22, 27)
      lead.blend(.dart, second)
      far.blend(ace ? .dart : .lift, first)
      lead.blend(.blade, first)
      far.blend(.blade, second)
      tip = first - second
      both(.brake, flare)
      both(.press, home * 0.74)
      center.y += (0.46 - center.y) * cut + 0.09 * roll - 0.16 * flare
      center.z += 0.095 * cut
      heading *= 1 - cut
      bank *= 1 - cut
      bank += near * (0.29 * roll - 0.24 * flare)
      pitch += (0.87 - pitch) * cut - 0.35 * flare
      gaze.x += 0.14 * cut
      gaze.y += near * (0.36 * first - 0.36 * second - 0.27 * flare)
      trail += 0.32 * (first - second) - 0.19 * flare
      rudder += 0.14 * roll + 0.21 * flare
      spread += 0.92 * flare - 0.28 * cut
      plume += 0.16 * roll - 0.17 * flare
      extend += 0.62 * flare
      gape += 0.23 * flare
    }

    mutating func dive(_ b: BattleBeat, _ t: Float, _ w: Float) {
      let fly = b.move == .fly
      let a = b.age
      let close = smooth(b.impact, 0, b.impact - t)
      let wait = (1 - close) * w
      let spot = pulse(a, 2, 11, 13, 24) * wait
      let low = pulse(a, 9, 23, 26, 38) * wait
      let climb = pulse(a, 19, 32, 35, 54) * wait
      let push = pulse(a, 32, 45, 47, 66) * wait
      let aim = smooth(a, 49, 76) * wait
      let set = close * (1 - smooth(t, 1, fly ? 6 : 7))
      let snap = pulse(t, 0, 3, 4, 9)
      let pull = pulse(t, 3, 10, 13, 21)
      let check = pulse(t, 13, 18, 19, 24)
      both(.fold, low)
      both(.lift, climb)
      both(.press, push)
      both(fly ? .plane : .reach, aim * (fly ? 0.95 : 0.71))
      if fly {
        lead.sweep += 0.31 * aim * max(0, -near * sin((a - 86) * 0.073))
        far.sweep += 0.31 * aim * max(0, near * sin((a - 86) * 0.073))
      }
      both(fly ? .dart : .fold, set)
      both(.brake, pull)
      both(.press, check * 0.71)
      let arrow = aim + set
      center.y -= 0.18 * low + 0.12 * climb + 0.26 * arrow
      center.y -= 0.15 * pull
      center.z += 0.08 * arrow - 0.1 * low
      pitch += 0.13 * low - 0.26 * climb + 0.19 * arrow - 0.35 * pull
      gaze.x += 0.21 * spot + (fly ? 0.30 : 0.14) * aim - 0.11 * low
      gaze *= 1 - set
      gaze.x += 0.27 * snap
      bank += near * (0.14 * low - 0.23 * climb)
      trail += 0.17 * push - 0.26 * pull
      rudder += 0.21 * low - 0.14 * climb + 0.16 * pull
      spread += 0.75 * push - 0.53 * set + 0.81 * pull
      extend += 0.83 * pull
      stagger += 0.5 * check
      gape += 0.21 * climb + 0.32 * pull
      gape *= 1 - set
      plume += 0.14 * snap - 0.18 * pull
      // Register the beak with the existing gold bill / diving cut.
      bill = fly ? set : min(1, aim + set)
      flyingCut = fly
    }

    mutating func rush(_ b: BattleBeat, _ t: Float, _ w: Float) {
      let a = b.performanceAge
      let pursuit = b.move == .pursuit
      let check = b.move == .facade
      let quick = b.move == .quickAttack
      let wait = w * (1 - smooth(b.impact, 0, max(4, b.impact - t)))
      let load = pulse(a, 4, 28, 33, 57) * wait
      let cross = pulse(a, 26, 48, 51, 74) * wait
      let ready = smooth(a, 49, 78) * wait
      let hit = smooth(b.impact, 0, max(3, b.impact - t)) * (1 - smooth(t, 2, 10))
      let recoil = pulse(t, 2, 8, 10, 18)
      let catchAir = pulse(t, 10, 16, 18, 24)
      both(.lift, load)
      both(.press, cross)
      center.y -= 0.14 * load + 0.11 * ready + 0.22 * hit
      center.z -= 0.09 * load
      pitch += 0.19 * load - 0.10 * cross + 0.16 * hit - 0.29 * recoil
      if pursuit {
        // Look over one shoulder on the sidestep, reverse the bank on
        // the intercept and use the split tail as the outside rudder.
        far.blend(.dart, ready)
        lead.blend(.reach, ready)
        bank += near * (0.48 * cross - 0.35 * ready + 0.26 * hit)
        gaze.y += near * (0.33 * ready - 0.38 * cross)
        trail += 0.4 * cross - 0.32 * ready + 0.37 * hit
        both(.dart, hit)
      } else if check {
        var strain: Float = 0
        for start: Float in [2, 26, 50] {
          strain += pulse(a, start, start + 10, start + 11, start + 18) * wait
        }
        both(.fold, strain)
        lead.blend(.brake, ready)
        far.blend(.plane, ready)
        lead.blend(.blade, hit)
        far.blend(.dart, hit)
        bank += near * (0.22 * strain - 0.21 * hit)
        gaze.y += near * (0.23 * ready - 0.43 * hit)
        center.z += 0.16 * hit
        gape += 0.23 * strain
        grip += strain
      } else {
        let run = quick ? smooth(a, 79, 120) * wait : ready
        let coil = pulse(a, 52, 77, 81, 96) * wait
        both(.fold, coil)
        both(.dart, min(1, run + hit))
        center.y -= 0.09 * run
        center.z += 0.12 * hit - 0.08 * run
        bank += near * (0.28 * coil - 0.14 * run - 0.19 * hit)
        trail -= 0.18 * coil
        pitch += 0.14 * run
      }
      both(.brake, recoil)
      both(.press, catchAir * 0.87)
      plume += 0.13 * hit - 0.16 * recoil
      spread += 0.84 * recoil - 0.46 * hit
      extend += 0.61 * recoil
      rudder += 0.14 * recoil
      gape += 0.26 * recoil
    }

    mutating func display(_ b: BattleBeat, _ w: Float) {
      let a = b.age + max(0, b.impact)
      let wait = w * (1 - smooth(b.impact, 0, 28))
      if b.move == .gust {
        let gather = pulse(a, 7, 32, 43, 57) * wait
        let lift = pulse(a, 58, 70, 74, 85) * wait
        let first = pulse(a, 43, 58, 60, 73) * wait
        let next = pulse(a, 74, 87, 90, 105) * wait
        let sweep = first + 0.8 * next
        both(.lift, gather + lift)
        both(.press, first + next)
        center.y += 0.07 * sweep - 0.14 * gather
        pitch -= 0.16 * gather
        spread += 0.67 * sweep
        plume -= 0.16 * sweep
        gape += 0.21 * sweep
      } else if b.move == .focusEnergy {
        var draw: Float = 0, burst: Float = 0
        for i in 0..<3 {
          let t = 46 + Float(i) * 24
          let strength = (0.56 + 0.22 * Float(i)) * wait
          draw += strength * pulse(a, t - 20, t - 5, t - 2, t + 6)
          burst += strength * pulse(a, t - 2, t + 6, t + 8, t + 18)
        }
        let watch = pulse(a, 108, 128, 151, 191) * wait
        both(.fold, draw)
        both(.brake, burst)
        both(.plane, 0.84 * watch)
        center.y -= 0.14 * draw
        gaze.x += 0.21 * draw - 0.29 * burst + 0.16 * watch
        spread += 0.69 * burst
        grip += draw
        gape += 0.36 * burst
        plume += 0.18 * burst
      } else {
        let gather = pulse(a, 18, 55, 60, 84) * wait
        let force = min(1, max(b.force, pulse(a, 58, 85, 132, 173))) * wait
        let glare = b.move == .leer
        let rattle = force * sin(0.19 * a)
        both(.fold, gather)
        both(glare ? .plane : .brake, force * 0.81)
        pitch += 0.11 * gather - (glare ? 0.02 : 0.25) * force
        center.y -= 0.13 * gather
        center.z += 0.08 * force
        gaze.x += 0.16 * gather + (glare ? 0.14 : -0.21) * force
        gaze.y += near * (glare ? 0.39 : 0.13) * force
        plume += 0.17 * force + 0.064 * rattle
        if !glare { gape += 0.44 * force + 0.13 * rattle }
        spread += 0.54 * force
        extend += 0.45 * force
      }
    }

    mutating func react(_ b: BattleBeat, _ t: Float, _ w: Float) {
      if b.missed {
        let slip = pulse(b.age, 47, 79, 94, 137)
        let brake = pulse(b.age, 88, 103, 109, 142)
        lead.blend(.fold, slip)
        far.blend(.reach, slip)
        both(.brake, brake)
        bank -= near * 0.47 * slip
        gaze.y -= 0.55 * slip
        trail += 0.3 * slip
        spread += 0.82 * brake
        return
      }
      let pressure = min(1, b.pressure) * w * (1 - smooth(b.impact, 2, 25))
      let brace = b.targetsSelf ? 0 : smooth(b.performanceAge, 32, 93) * w * (1 - smooth(t, 0, 5))
      let twice = b.move == .wingAttack
      let second = twice ? pulse(t, 7, 9, 10, 15) : 0
      let shock = pulse(t, 0, 3, 4, 10) + second
      let air = pulse(t, 2, 7, 9, 15)
      let catchAir = pulse(t, 8, 15, 16, 23)
      // A shortened approach can consume thirteen of the 38 hit frames.
      // Give those frames back only after the second stroke has landed.
      let reset = pulse(t, 15, 20, 21, 28) * (1 - smooth(b.impact, 30, 37))
      let faint = b.knockout ? smooth(t, 8, 32) : 0
      let live = 1 - faint
      let electric = b.move == .thunderShock || b.move == .thunderbolt || b.move == .spark
      let quiver = electric ? sin(t * 2.14) * (shock + air * 0.67) : 0
      center.y -= 0.118 * brace + 0.11 * pressure + 0.17 * catchAir
      center.z -= 0.09 * shock
      pitch -= 0.42 * shock + 0.17 * pressure - 0.16 * catchAir
      bank += near * (0.35 * air - 0.43 * second - 0.16 * catchAir + 0.086 * quiver)
      heading += near * (0.15 * shock - 0.14 * reset)
      gaze.x -= 0.39 * air + 0.21 * pressure - 0.22 * catchAir
      gaze.y -= near * (0.3 * shock + 0.087 * quiver)
      gape += 0.4 * air + 0.21 * pressure + 0.16 * second
      both(.reach, 0.46 * brace)
      both(.fold, 0.66 * pressure)
      lead.blend(.fold, shock)
      far.blend(.lift, air)
      lead.blend(.lift, second)
      far.blend(.dart, second)
      both(.press, catchAir * live)
      both(.brake, 0.75 * reset * live)
      spread += 0.7 * air - 0.48 * shock
      trail += 0.27 * catchAir - 0.21 * air
      rudder += 0.19 * air + 0.06 * quiver
      plume += 0.22 * shock - 0.17 * catchAir
      extend += 0.86 * air
      stagger += 0.81 * catchAir
      if b.knockout {
        // One failed catch, then the outside wing gives way. The head
        // hangs last. Freeze all muscle effort before the stage fades out.
        lead.blend(.limp, smooth(t, 9, 23))
        far.blend(.limp, smooth(t, 13, 30))
        center += (V(near * 0.073, 0.49, -0.038) - center) * faint
        pitch += (0.99 - pitch) * faint
        bank += (near * 0.39 - bank) * faint
        heading *= live
        gaze += (V(1.04, -near * 0.19, near * 0.24) - gaze) * smooth(t, 13, 32)
        gape *= live
        plume += (-0.17 - plume) * faint
        rudder += (-0.1 - rudder) * faint
        spread *= live
        whip *= live
        trail *= live
        extend += (0.87 - extend) * faint
        grip += 0.65 * faint
        stagger *= live
      }
    }

    mutating func celebrate(_ t: Float, _ weight: Float) {
      let dip = pulse(t, 0, 10, 12, 21) * weight
      let throwUp = pulse(t, 9, 19, 21, 32) * weight
      let soar = pulse(t, 20, 30, 32, 43) * weight
      let turn = pulse(t, 14, 33, 41, 64) * weight
      let fan = pulse(t, 31, 42, 51, 72) * weight
      let cry = (pulse(t, 26, 31, 35, 40) + pulse(t, 40, 46, 56, 63)) * weight
      both(.fold, dip)
      both(.lift, throwUp)
      both(.press, soar)
      lead.blend(.brake, fan)
      far.blend(.reach, fan)
      center.y += 0.1 * soar - 0.17 * dip
      bank += near * (0.34 * turn - 0.14 * fan)
      pitch += 0.16 * dip - 0.39 * fan
      gaze.x += 0.21 * dip - 0.4 * cry
      gaze.y -= near * 0.41 * turn
      gape += 0.59 * cry
      plume += 0.21 * fan - 0.16 * soar
      trail -= 0.37 * turn
      spread += 0.87 * fan
      rudder += 0.24 * fan
      extend += 0.6 * fan
    }

    mutating func emerge(_ t: Float) {
      let tuck = 1 - smooth(t, 7, 20)
      let open = pulse(t, 6, 18, 20, 29)
      let catchAir = pulse(t, 18, 27, 28, 40)
      both(.dart, tuck)
      both(.lift, open)
      both(.press, catchAir)
      center.y -= 0.16 * catchAir
      pitch -= 0.32 * open
      bank += near * (0.47 * tuck - 0.19 * open)
      spread += 0.82 * open
      extend += 0.76 * open
      gape += 0.34 * catchAir
      plume -= 0.14 * catchAir
    }
  }

  // The move implementations keep their timing structs file-private.
  // Mirror their HP-to-contact offsets here, including short announcements.
  private static func delay(_ b: BattleBeat) -> Float {
    let a = b.performanceAge
    switch b.move {
    case .wingAttack, .aerialAce:
      let ace = b.move == .aerialAce
      let set = smooth(a, 20, ace ? 68 : 88) * (1 - smooth(a, 216, 263))
      return 5 + ((ace ? 5 : 4) * (1 - set)).rounded()
    case .fly, .dragonBreath:
      let set = smooth(b.age, 27, 69) * (1 - smooth(b.age, 215, 262))
      return (b.move == .fly ? 8 : 4) + (5 * (1 - set)).rounded()
    case .peck:
      let set = smooth(b.age, 26, 73) * (1 - smooth(b.age, 225, 263))
      return 4 + (7 * (1 - set)).rounded()
    case .pursuit, .furyCutter:
      let chase = b.move == .pursuit
      let set = smooth(a, 32, chase ? 81 : 69) * (1 - smooth(b.age, 211, 262))
      return (chase ? 7 : 6) + 3 * (1 - set)
    case .scratch, .cut:
      let cut = b.move == .cut
      let set = smooth(a, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(b.age, 217, 262))
      return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - set)
    case .leafBlade, .karateChop:
      let leaf = b.move == .leafBlade
      let w = 1 - smooth(b.age, leaf ? 221 : 220, 263)
      let set = smooth(a, leaf ? 103 : 96, leaf ? 170 : 165) * w * w
      return (leaf ? 3 : 4) + (3 * (1 - set)).rounded()
    case .strength: return 13
    case .rockSmash, .bide: return 8
    case .facade, .poisonSting, .dig, .lowKick, .rollout, .doubleKick: return 7
    case .headbutt, .spark, .vitalThrow, .armThrust: return 6
    case .thunderShock, .bite: return 4
    case .overheat: return 3
    case .thunderbolt: return 2
    default: return 0
    }
  }

  private static func rotations(_ m: Bird, _ stage: Pose) -> [Q] {
    var q = Array(repeating: rx(0), count: 45)
    let frame = rz(m.bank + stage.action.z) * ry(m.heading)
    q[0] = frame * rx(m.pitch)
    // Two bends share the counter-rotation from the steep breast to the
    // level bill. Keep both painted eye patches rigid with the skull.
    let look = ry(m.gaze.y) * rx(m.gaze.x) * rz(m.gaze.z)
    let bend = simd_slerp(rx(0), q[0].inverse * look, 0.87 + 0.13 * m.bill)
    q[1] = simd_slerp(rx(0), bend, 0.46)
    q[2] = q[1].inverse * bend
    let gape = min(0.62, m.gape)
    q[3] = rx(0.043 - 0.21 * gape)
    q[4] = rx(-0.062 + 0.79 * gape)
    q[5] = rx(m.plume) * ry(-0.32 * m.gaze.y)
    q[6] = rx(0.61 * m.plume) * ry(-0.19 * m.gaze.y - 0.13 * gape)
    q[7] = rx(0.61 * m.plume) * ry(-0.19 * m.gaze.y + 0.13 * gape)
    q[8] = ry(m.near * m.trail) * rx(m.rudder)
    for i in [13, 29] {
      let s: Float = i == 13 ? 1 : -1
      let relative = s * m.near
      let fork = i == 13 ? 9 : 11
      let split = min(1, max(-0.68, m.spread))
      q[fork] = ry(-s * (0.09 + 0.33 * split)) * rx(0.12 * m.trail * relative)
      q[fork + 1] = rx(m.whip - 0.22 * m.rudder) * ry(-s * 0.087 * split)
      let w = relative > 0 ? m.lead : m.far
      // The wrist sweeps back around the folded elbow. Resolve each link
      // in the same flight frame, then factor out the preceding rotation.
      let sweep = Four(0.56, 0.41, 0.73, 1.04) * w.sweep
      let twist = Four(0.18, 0.49, 0.76, 1) * (w.chord - 0.98)
      var previous = rx(m.pitch)
      for k in 0..<4 {
        let link = rz(s * w.rise[k]) * ry(s * sweep[k]) * rx(0.98 + twist[k])
        q[i + k] = previous.inverse * link
        previous = link
      }
      for k in 0..<4 {
        let feather = Float(k)
        let bend = w.flex * (1 - 0.17 * feather)
        let spread = (feather - 1.23) * 0.072 * w.fan
        q[i + 4 + k] = rx(-0.98) * rz(s * bend) * ry(s * spread) * rx(0.98)
      }
      q[i + 8] = rz(s * 0.056 * w.rise.x) * rx(0.048 * w.fan)
      // Hocks trail the flight stroke. Uncurl the hind toe first going
      // into a flare, then spread the three forward digits independently.
      let leg = i + 9
      let release = min(1, max(0, m.extend + relative * m.stagger * 0.17))
      let curl = 1 - release + 0.42 * m.grip
      q[leg] = rx(0.44 - 0.91 * release) * rz(s * (0.12 + 0.17 * release))
      q[leg + 1] = rx(0.59 - 0.18 * release)
      q[leg + 2] = rx(0.64 - 0.96 * release)
      for digit in 0..<3 {
        let f = Float(digit - 1)
        q[leg + 3 + digit] = ry(s * f * (0.16 * release - 0.11 * curl)) * rx((0.52 + f * 0.09) * curl)
      }
      q[leg + 6] = rx(-0.54 * curl + 0.27 * release)
    }
    return q
  }

  private static func solve(_ joints: [RescueJoint], _ m: Bird, _ stage: Pose) -> [M] {
    let q = rotations(m, stage)
    var bones = [M]()
    bones.reserveCapacity(45)
    for (i, j) in joints.enumerated() {
      var link = M(q[i])
      link.columns.3 = Four(j.pivot - q[i].act(j.pivot), 1)
      bones.append(i == 0 ? link : bones[j.parent] * link)
    }
    func point(_ joint: Int, _ raw: V) -> V {
      let p = bones[joint] * Four(raw / 768, 1)
      return V(p.x, p.y, p.z)
    }
    // Parent motion still supplies pitch, yaw and travel. Position the
    // power feather or bill in its effect socket BEFORE those transforms.
    var shift = m.center - joints[0].pivot
    if abs(m.tip) > 0.91 {
      let s = m.tip > 0 ? m.near : -m.near
      let target = V(s * 1.275, 0.383, 0.252)
      let stretch = 1 + 0.31 * stage.action.x
      let socket = rz(stage.action.z).act(target * V(stretch, 1 - stage.action.x, stretch))
      let primary = point(s > 0 ? 18 : 34, V(s * 1012, 550, 225))
      // Only draw the last few centimetres into register. Applying this
      // correction to a still-raised wrist would tug the entire torso down.
      shift += (socket - primary - shift) * smooth(abs(m.tip), 0.91, 1)
    } else if m.bill > 0 {
      // SoarFrame compresses its vertical axis and widens the nose.
      // Peck instead puts an unscaled gold extension over the beak.
      let c = stage.action.x
      let target = m.flyingCut ? V(0, 0.51 * (1 - c), 0.65 * (1 + 0.31 * c)) : V(0, 0.50, 0.57)
      let socket = rz(stage.action.z).act(target)
      shift += (socket - point(3, V(0, 728, 414)) - shift) * m.bill
    }
    // Keep the lower primaries and streamers airborne on a rolled return.
    // Test in the pitched stage frame so the far wing can use all its lift.
    let tilt = rx(stage.tilt)
    var low = tilt.act(point(3, V(0, 728, 414)) + shift).y
    for arm in [13, 29] {
      let s: Float = arm == 13 ? 1 : -1
      let fork = arm == 13 ? 10 : 12
      func test(_ id: Int, _ raw: V) {
        low = min(low, tilt.act(point(id, raw) + shift).y)
      }
      test(arm + 4, V(s * 954, 641, 265))
      test(arm + 4, V(s * 962, 602, 241))
      test(arm + 5, V(s * 1012, 550, 225))
      test(arm + 5, V(s * 990, 516, 201))
      test(arm + 6, V(s * 865, 488, 161))
      test(arm + 7, V(s * 726, 492, 142))
      test(fork, V(s * 142, 0, -411))
      test(arm + 13, V(s * 68, 202, 245))
    }
    let clearance = 0.09 - stage.lift - low * stage.scale
    if clearance > 0 && stage.scale > 0.01 {
      shift += tilt.inverse.act(y) * (clearance / stage.scale)
    }
    for i in bones.indices { bones[i].columns.3 += Four(shift, 0) }
    return bones
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 45, joints[0].name == "Keel", joints[2].name == "Poll",
      joints[13].name == "LHumerus", joints[34].name == "RP2", joints[44].name == "RHallux",
      joints.dropFirst().enumerated().allSatisfy({ (0...$0.offset).contains($0.element.parent) })
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let finish = event.inBattle ? event.finish : nil
    let cheer = hero ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var m = Bird(event.tick, side)
    if event.inBattle, let b = event.shot {
      b.apply(&stage, actor: side)
      let end: Float
      switch b.move {
      case .absorb: end = 425
      case .rockTomb, .rockThrow: end = 381
      default: end = b.status ? b.statusDuration - 1 : 263
      }
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 43, end)
      let t = b.impact - delay(b)
      let attention = smooth(b.age, 0, 17) * w * (1 - smooth(b.impact, 21, 37))
      m.sight(attention)
      if b.side == side {
        switch b.move {
        case .aerialAce, .wingAttack: m.feather(b, t, w)
        case .peck, .fly: m.dive(b, t, w)
        default:
          if b.ranged { m.display(b, w) } else { m.rush(b, t, w) }
        }
        if b.knockout {
          let salute = (b.impact - (b.move == .absorb ? 76 : 34)) * 1.46
          m.celebrate(salute, 1 - smooth(cheer, 0, 10))
        }
      } else {
        m.react(b, t, w)
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 && t < 40 { m.emerge(t) }
    }
    if cheer > 0 {
      m.sight(pulse(cheer, 0, 12, 58, 80))
      m.celebrate(cheer, 1)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
      stage.lift += 0.28 * spring
    } else if !hero && finish?.won == false {
      m.gaze.x -= 0.09
      m.spread += 0.26
    }
    return solve(joints, m, stage)
  }
}
