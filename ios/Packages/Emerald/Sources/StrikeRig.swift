import simd

/// Perform the same attack clock through the hand, spine and extremities.
/// A replacement with its own rig keeps using the pack's AppearanceMotion.
enum StrikeRig {
  private struct Motion {
    var angle: [String: V3] = [:]
    var shift = V3.zero
    let breath: Float
    let flinch: Float
    let brace: Float

    init(_ id: Int32, _ event: Encounter) {
      breath = sin(Float(event.tick) * 0.068)
      let hero = event.ally.species == id
      if let beat = event.shot, (beat.side > 0) != hero, let hit = beat.contact {
        flinch = Acting.swell(hit, 0, 8, 35)
      } else {
        flinch = 0
      }
      if let beat = event.shot, (beat.side > 0) == hero, beat.own == nil {
        brace = Acting.swell(beat.performanceAge, 0, 128, 223)
      } else {
        brace = 0
      }
    }

    mutating func gather(_ t: Float) {
      // Curl the hands around the well. Lead with one shoulder, pull both
      // elbows back, then snap the wrists forward just before release.
      let open = smooth(t, -210, -162) * (1 - smooth(t, -140, -96))
      let cup = smooth(t, -174, -98) * (1 - smooth(t, -39, 15))
      let pull = Acting.swell(t, -110, -69, -51)
      let cast = smooth(t, -67, -46) * (1 - smooth(t, -34, 9))
      let float = Acting.arc(t, -190, -51)
      let aim = 0.11 * breath - 0.15 * open + 0.13 * cup - 0.21 * cast
      let tuck = 0.35 * float + 0.34 * pull + 0.08 * brace
      angle["Head"] = V3(
        aim - 0.17 * flinch, 0.26 * pull - 0.13 * cast, 0.048 * breath + 0.09 * open)
      angle["Tail"] = V3(0.11 * breath + 0.24 * cast, 0.44 * float - 0.21 * brace, 0)
      angle["Jaw"] = V3(0.045 * open + 0.15 * cast, 0, 0)
      shift.y = 0.024 * (1 + breath) + 0.04 * tuck
      for (p, s) in [("L", Float(1)), ("R", Float(-1))] {
        let sweep = smooth(t + s * 7, -161, -106) * (1 - smooth(t, -31, 21))
        let lift = 0.39 * open + (0.22 * s + 0.07) * cup - 0.12 * pull + 0.24 * cast
        let angleIn = 0.17 + 0.25 * brace + 0.79 * sweep - 0.35 * pull + 0.29 * cast
        angle[p + "Shoulder"] = V3(0, -s * angleIn * 0.36, s * (lift - 0.26))
        angle[p + "Arm"] = V3(
          0, -s * angleIn * 0.64, s * (-0.29 + 0.15 * breath + 0.25 * cup + 0.21 * flinch))
        angle[p + "ForeArm"] = V3(0, -s * (0.39 + 0.47 * cup + 0.51 * pull - 0.38 * cast), s * 0.24)
        angle[p + "Hand"] = V3(0.22 * open, -s * (0.24 + 0.31 * cup - 0.45 * cast), s * 0.21 * pull)
        angle[p + "Ear"] = V3(-0.16 * cast - 0.09 * pull, 0, -s * 0.086 * flinch)
        angle[p + "Thigh"] = V3(-tuck + s * float * 0.36, 0, s * 0.24 * float)
        angle[p + "Leg"] = V3(1.65 * tuck, 0, 0)
        angle[p + "Foot"] = V3(-0.45 * tuck, 0, 0)
      }
    }

    mutating func heave(_ t: Float) {
      let low = Acting.swell(t, -384, -288, -250) + Acting.swell(t, -261, -231, -210)
      let rise = Acting.swell(t, -234, -190, -163)
      let crash = Acting.swell(t, -181, -159, -117)
      let roar = Acting.swell(t, -154, -98, -39)
      let bend = 0.14 * low - 0.19 * rise + 0.078 * crash - 0.12 * roar
      let shake = Acting.ring(t + 160, 16, 29)
      let neck = 0.033 * breath + 0.094 * low - 0.06 * rise - 0.16 * crash - 0.23 * roar
      angle["Spine1"] = V3(bend * 0.60 + 0.017 * breath, 0.11 * low, 0)
      angle["Spine2"] = V3(bend * 0.4 - 0.11 * flinch, -0.21 * rise, 0)
      angle["Neck1"] = V3(neck + 0.08 * shake, 0.10 * roar, 0)
      angle["Head"] = V3(neck * 0.63 + 0.05 * brace, 0.04 * breath, 0.09 * rise)
      angle["Jaw"] = V3(0.03 + 0.29 * rise + 0.59 * roar + 0.12 * flinch + 0.071 * shake, 0, 0)
      angle["Tongue"] = V3(-0.11 * roar, 0, 0)
      for i in 1...5 {
        let lag = t - Float(i) * 4
        let whip = Acting.swell(lag, -209, -162, -95)
        let sway = sin(lag * 0.027) * 0.057 * whip + 0.043 * breath
        angle["Tail" + String(i)] = V3(0.071 * whip + 0.036 * roar, sway, 0)
      }
      for (p, s) in [("L", Float(1)), ("R", Float(-1))] {
        let lift = Acting.swell(t + 3 * s, -223, -187, -161)
        let flex = 0.05 * breath + 0.17 * low + 0.78 * lift + 0.24 * roar
        angle[p + "Arm"] = V3(
          -0.19 - flex + 0.17 * crash - 0.24 * brace, 0.26 * s * lift,
          s * (0.13 + 0.39 * lift + 0.2 * roar))
        angle[p + "Hand"] = V3(-0.18 - 0.34 * lift + 0.27 * crash + 0.14 * shake, 0, -s * 0.09)
      }
    }

    mutating func sprint(_ t: Float) {
      let set = smooth(t, -247, -186) * (1 - smooth(t, -136, -99))
      let crouch = Acting.swell(t, -146, -107, -93) + Acting.swell(t, -62, -47, -32)
      let leap = Acting.arc(t, -101, -49)
      let launch = smooth(t, -43, -20) * (1 - smooth(t, 0, 11))
      let land = Acting.swell(t, 19, 31, 47)
      let rebound = Acting.arc(t, 1, 30)
      let trail = 0.79 * launch + 0.46 * leap + 0.14 * rebound
      let spring = Acting.ring(t + 48, 19, 20) + Acting.ring(t - 29, 18, 24)
      let bend = 0.03 * breath + 0.29 * crouch + 0.31 * launch + 0.21 * land + 0.17 * brace
      angle["Spine1"] = V3(bend, 0.19 * set, 0)
      angle["Spine2"] = V3(0.23 * launch - 0.22 * flinch, -0.22 * leap, 0)
      angle["Head"] = V3(
        -0.91 * bend - 0.39 * launch + 0.09 * spring, -0.21 * set, 0.08 * breath + 0.18 * set)
      angle["Tail1"] = V3(
        0.24 * breath + 0.37 * crouch - 0.35 * leap - 0.41 * launch, 0.41 * set, 0)
      angle["Tail2"] = V3(0.18 * spring + 0.53 * land - 0.34 * launch, -0.38 * leap, 0)
      angle["Tail3"] = V3(-0.27 * trail + 0.31 * spring, 0.24 * rebound, 0.14 * breath)
      for (p, s) in [("L", Float(1)), ("R", Float(-1))] {
        let stride = s * (0.55 * leap - 0.16 * launch + 0.6 * rebound)
        let ear = 0.076 * breath - 0.54 * trail - 0.32 * crouch + 0.31 * spring - 0.16 * set
        let arm = 0.78 - 0.54 * set + 0.39 * stride + 0.63 * launch - 0.46 * leap - 0.37 * land
        angle[p + "Ear1"] = V3(ear, 0, -s * (0.26 * trail + 0.15 * set + 0.23 * flinch))
        angle[p + "Ear2"] = V3(0.34 * ear + 0.22 * spring, 0, -s * 0.13 * trail)
        angle[p + "Ear3"] = V3(0.22 * ear - 0.21 * spring, 0, 0)
        angle[p + "Arm"] = V3(arm + 0.09 * breath, -s * 0.21 * set, s * (0.21 * leap - 0.15 * land))
        angle[p + "ForeArm"] = V3(
          -0.51 * set - 0.39 * crouch + 0.23 * launch, -s * (0.35 + 0.31 * set), 0)
        angle[p + "Thigh"] = V3(0.71 * launch + stride - 0.39 * rebound, 0, s * 0.08 * trail)
        angle[p + "Leg"] = V3(0.49 * leap + 0.26 * launch + 0.54 * rebound, 0, 0)
        angle[p + "Foot"] = V3(0.31 * launch - 0.24 * rebound, 0, 0)
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ id: Int32, _ event: Encounter) -> [simd_float4x4] {
    let shot = event.shot
    let t = shot?.own ?? -1000
    var pose = Motion(id, event)
    switch id {
    case 94: pose.gather(shot?.move == .shadowBall ? t : -1000)
    case 405: pose.heave(shot?.move == .eruption ? t : -1000)
    case 25:
      pose.sprint(shot?.move == .voltTackle ? t : -1000)
      // Some exporters append a node index to every bone.
      for joint in joints {
        if let end = joint.name.lastIndex(of: "_"),
          joint.name[joint.name.index(after: end)...].allSatisfy({ $0.isNumber })
        {
          pose.angle[joint.name] = pose.angle[String(joint.name[..<end])]
        }
      }
    default: break
    }
    return RescueRig.transforms(joints, pose.angle, pose.shift)
  }
}
