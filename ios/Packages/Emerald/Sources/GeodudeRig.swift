import simd

// The dex bind already has bent elbows, but both palms and all ten fingers
// are open. Work in its +Z forward axes, including the baked shoulder turns.
enum GeodudeRig {
  private typealias V = SIMD3<Float>
  private typealias Angle = SIMD2<Float>
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ bank: Float) -> Q {
    Q(angle: yaw, axis: up) * Q(angle: pitch, axis: right) * Q(angle: bank, axis: forward)
  }

  // Across the knuckles is the hinge axis. A is the opposing thumb, which
  // sweeps over B and C only after the fingertips have rolled into the palm.
  private static func grip(
    _ joints: [RescueJoint], _ hand: Int, _ s: Float, _ close: Float, _ rotations: inout [Q]
  ) {
    let thumb = hand + 1
    let index = hand + 3
    let little = hand + 12
    let distal = normalize(joints[little + 1].pivot - joints[little].pivot)
    let across = joints[index].pivot - joints[little].pivot
    let palm = s * normalize(cross(distal, across))
    let hinge = s * normalize(cross(palm, distal))
    for i in stride(from: index, through: little, by: 3) {
      let curl = min(1, close + Float(i - index) * 0.006)
      rotations[i] = Q(angle: -s * 1.42 * curl, axis: hinge)
      rotations[i + 1] = Q(angle: -s * 1.24 * curl, axis: hinge)
      rotations[i + 2] = Q(angle: -s * 0.69 * curl, axis: hinge)
    }
    let open = normalize(joints[thumb + 1].pivot - joints[thumb].pivot)
    let base = normalize(0.33 * distal - 0.28 * hinge + 0.90 * palm)
    let tip = normalize(0.24 * distal - hinge)
    let rest = Q(angle: 0, axis: up)
    let wrap = smooth(close, 0.24, 1)
    rotations[thumb] = simd_slerp(rest, Q(from: open, to: base), wrap)
    rotations[thumb + 1] =
      simd_slerp(rest, Q(from: open, to: tip), wrap)
      * rotations[thumb].inverse
  }

  // The original 37 joints still animate older packs. The new controls are
  // head-local displacements. A weight of one byte moves the edge one unit
  // on the packed position grid. Both lips share the same crease displacement.
  private static func lids(
    _ result: inout [simd_float4x4], tick: Int, near: Float, aim: Float,
    brace: Float, strain: Float, shiver: Float, call: Float, landing: Float,
    impact: Float, knockout: Bool
  ) {
    let t = Float(tick % 383)
    func blink(_ start: Float) -> Float {
      let age = t - start
      return smooth(age, 0, 3) * (1 - smooth(age, 5, 10))
    }
    let idle = blink(70) + blink(249) + 0.72 * blink(264)
    let intent = max(aim, brace, strain, call, landing)
    let reflex = smooth(impact, 0, 2)
    let squeeze = reflex * (1 - smooth(impact, 8, 18))
    let blinkWeight = idle * (1 - smooth(intent, 0, 0.28))
    let unit = result[1].columns.1 * (Float(255) / 768)
    for i in [37, 40] {
      // Draw the leading eye tighter on approach. A hit lifts the line at
      // the temple, then releases it into a low, resting crease on a KO.
      let side = i == 37 ? near : -near
      let release = side < 0 ? smooth(impact, 10, 20) : smooth(impact, 8, 19)
      let close = max(blinkWeight, knockout ? reflex : reflex * (1 - release))
      let focus = (0.46 + 0.08 * side) * aim + 0.26 * brace
      let wince = 0.46 * strain + 0.09 * shiver * side
      let upper = max(close, min(0.85, focus + wince + 0.22 * call + 0.24 * landing))
      let lift = 0.27 * aim + 0.51 * brace + wince + 0.66 * call + 0.39 * landing
      let lower = max(close, min(0.90, lift))
      let arch = max(squeeze, 0.39 * strain, 0.52 * call, 0.25 * brace)
      result[i].columns.3 -= unit * upper
      result[i + 1].columns.3 += unit * lower
      result[i + 2].columns.3 += unit * arch
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    // Packed order: waist, head, jaw, then L/R shoulder, elbow, wrist,
    // two thumb links and four three-link fingers per side.
    let hasLids = joints.count == 43 && joints[37].name == "LUpperLid" && joints[42].name == "RCrease"
    guard joints.count == 37 || hasLids, joints[3].name == "009_LArm", joints[20].name == "032_RArm"
    else {
      return Array(repeating: matrix_identity_float4x4, count: joints.count)
    }
    let hero = event.ally.species == species
    let beat = event.inBattle ? event.shot : nil
    let attacks = beat?.side == (hero ? 1 : -1)
    let age = beat?.age ?? 0
    let hit = beat?.impact ?? -1
    let time = Float(event.tick) / 60
    let bob = sin(2.85 * time)
    let sway = sin(1.71 * time)
    let lag = sin(2.85 * time - 0.84)
    let near: Float = hero ? -1 : 1
    let timeline = MoveTimeline(age: age, hit: hit)

    // Cartridge time can stop anywhere in the windup. The finishing turn
    // belongs to the confirmed damage clock, including the foe's Tackle delay.
    let melee = attacks && beat?.ranged == false
    let load = melee ? (beat?.load ?? 0) * (1 - smooth(hit, 0, 8)) : 0
    let cock = melee ? timeline.envelope(.announce, 32, 95, 126, 179) : 0
    let launch = melee ? timeline.envelope(.announce, 108, 176, 213, 263) : 0
    // The ally's Tackle has no pre-impact frames. Start the hook on
    // approach but hold the last part until HP actually changes.
    let hook = melee && hero && beat?.move == .tackle
    let snap = melee ? smooth(beat?.contact ?? 0, 0, hook ? 3 : 5) : 0
    let stay = 1 - smooth(hit, 3, 18)
    let wind = cock * (1 - snap) * stay
    let approach = launch * (1 - snap) * stay
    let leadIn: Float = hook ? 0.32 : 0
    let rush = approach * (1 - leadIn)
    let drive = snap * stay + approach * leadIn
    let back = melee ? timeline.envelope(.hit, 8, 19, 20, 32) : 0
    let call = attacks && beat?.move != .leer ? (beat?.force ?? 0) : 0
    let glare = attacks && beat?.move == .leer ? (beat?.force ?? 0) : 0
    let pressure = attacks ? 0 : (beat?.pressure ?? 0)
    let shiver = beat?.move == .absorb ? pressure * sin(23 * time) : 0
    let brace =
      !attacks && beat?.ranged == false
      ? timeline.envelope(.announce, 85, 169, 214, 263) * (1 - smooth(hit, 0, 6)) : 0
    let flinch = attacks ? 0 : timeline.envelope(.hit, 0, 4, 6, 18)
    // The body takes the hit first. The heavy fists trail it, slacken and
    // drop through the recovery before coming back up into the guard.
    let thrown = attacks ? 0 : timeline.envelope(.hit, 1, 7, 8, 20)
    let catchWeight = attacks ? 0 : timeline.envelope(.hit, 8, 16, 17, 29)
    let faint = !attacks && beat?.knockout == true ? smooth(hit, 9, 38) : 0
    let land = attacks && !melee ? 0 : (beat?.landing ?? 0) * (1 - faint)

    // Center the rock (the open fingers biased the dex bounds forward).
    // BattleBeat owns travel and ballistic lift. This is suspension over it.
    var offset = V(0.024 * sway, 0.26 + 0.054 * bob, -joints[0].pivot.z)
    offset.y -= 0.088 * load + 0.086 * brace + 0.107 * catchWeight + 0.14 * land
    offset.y += 0.05 * call + 0.043 * back - 0.054 * faint
    offset.z += 0.03 * lag - 0.056 * wind - (hook ? 0.17 : 0.057) * drive - 0.055 * flinch
    let twist = near * (0.39 * wind + 0.12 * rush - 0.28 * drive + 0.21 * back)
    let pitch =
      0.057 * load + 0.09 * drive + 0.12 * brace - 0.29 * flinch
      + 0.11 * catchWeight + 0.086 * land - 0.12 * pressure + 0.18 * faint
    let bank = near * (0.16 * wind - 0.079 * drive + 0.23 * flinch - 0.045 * catchWeight)
    var rotations = Array(repeating: Q(angle: 0, axis: up), count: joints.count)
    rotations[0] = turn(pitch + 0.04 * lag, twist + 0.068 * sway, bank + 0.058 * sway)
    rotations[1] = turn(
      -0.10 - 0.056 * bob + 0.02 * wind - 0.12 * call + 0.14 * faint + 0.06 * glare,
      -0.63 * twist - 0.042 * sway + 0.036 * shiver, -0.41 * bank - 0.058 * lag)
    let jaw =
      0.036 + 0.024 * lag + 0.17 * wind + 0.23 * drive + 0.34 * flinch
      + 0.13 * pressure + call * (0.36 + 0.084 * sin(age * 0.19))
    rotations[2] = Q(angle: jaw * (1 - glare), axis: right)

    for arm in [3, 20] {
      let s: Float = arm == 3 ? 1 : -1
      let lead = s == near
      let elbow = arm + 1
      let hand = arm + 2
      let cycle = sin(2.85 * time + s * 0.78 - 1.24)
      // Azimuth from the outstretched side, elevation from the horizon.
      // Solve both links in torso space so the forearm can stay on target
      // while the shoulder rolls through. Never translate a child joint.
      func aim(_ angles: Angle) -> V {
        let (yaw, rise) = (angles.x, angles.y)
        return V(s * cos(yaw) * cos(rise), sin(rise), sin(yaw) * cos(rise))
      }
      var upper = Angle(0.21 + 0.09 * cycle, -0.46 + 0.077 * lag)
      var lower = Angle(1.51 + 0.087 * sway, (lead ? 1.02 : 0.78) + 0.086 * cycle)
      upper += Angle(0.24, 0.26) * brace + Angle(-0.31, 0.38) * call
      lower += Angle(0.19, 0.14) * brace + Angle(-0.39, 0.08) * call
      upper += Angle(0.11, -0.08) * pressure + Angle(-0.51, 0.59) * thrown
      lower += Angle(0.14, lead ? 0.26 : -0.29) * pressure + Angle(-0.66, -0.26) * thrown
      lower.y += 0.068 * s * shiver - 0.17 * glare
      upper += Angle(-0.13, -0.28) * catchWeight + Angle(0.08, -0.18) * land
      // On the way back from Tackle, let the rock check the shoulder first.
      // The striking fist dips just after it, still back in guard by frame 36.
      let trailing = lead && melee && beat?.move == .tackle && hit > 23 && hit < 36
      let forearmLand = trailing ? timeline.envelope(.hit, 26, 31, 31, 36) : land
      lower += Angle(-0.34, -0.28) * catchWeight + Angle(0.13, -0.14) * forearmLand
      if lead {
        upper += Angle(-0.78, 0.49) * wind + Angle(-0.52, 0.14) * rush
        lower += Angle(-0.68, 0.17) * wind + Angle(-0.34, 0.14) * rush
        upper += Angle(-0.26, 0.14) * back
        lower += Angle(-0.18, 0.31) * back
        // The ally's Tackle carries the whole rock closer to the target and
        // pitches it forward. Lead with a shorter, rising hook in that case.
        upper += ((hook ? Angle(0.72, -0.58) : Angle(0.81, -0.33)) - upper) * drive
        lower += ((hook ? Angle(2.18, 0.61) : Angle(1.97, 0.49)) - lower) * drive
      } else {
        upper += Angle(0.48, 0.25) * wind + Angle(0.27, -0.07) * rush + Angle(-0.47, -0.14) * drive
        lower += Angle(0.32, -0.11) * wind + Angle(0.13, -0.12) * rush + Angle(-0.28, 0.08) * drive
      }
      upper += (Angle(0.21, -0.72) - upper) * faint
      lower += (Angle(0.81, 0.28) - lower) * faint
      let humerus = normalize(joints[elbow].pivot - joints[arm].pivot)
      let forearm = normalize(joints[hand].pivot - joints[elbow].pivot)
      let shoulder = Q(from: humerus, to: aim(upper))
      rotations[arm] = shoulder
      rotations[elbow] = Q(from: forearm, to: shoulder.inverse.act(aim(lower)))
      let roll = 0.24 + 0.11 * cycle + (lead ? 0.87 * drive - 0.24 * wind : 0)
      rotations[hand] = Q(angle: s * roll, axis: forearm)
      let gripStrength =
        0.95 + 0.034 * cycle + 0.13 * (wind + rush + drive + brace + glare)
        - 0.46 * thrown - 0.18 * pressure - 0.52 * faint - 0.34 * call
      grip(joints, hand, s, min(1, max(0, gripStrength)), &rotations)
    }
    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    for (joint, rotation) in zip(joints, rotations) {
      var m = simd_float4x4(rotation)
      let delta = joint.pivot - rotation.act(joint.pivot)
      m.columns.3 = SIMD4(delta + (joint.parent < 0 ? offset : .zero), 1)
      result.append(joint.parent < 0 ? m : result[joint.parent] * m)
    }
    if hasLids {
      let aim = max(glare, 0.75 * wind, 0.48 * rush, drive)
      lids(&result, tick: event.tick, near: near, aim: aim, brace: brace,
           strain: pressure, shiver: shiver, call: call, landing: land,
           impact: attacks ? -1 : hit, knockout: beat?.knockout == true)
    }
    return result
  }
}
