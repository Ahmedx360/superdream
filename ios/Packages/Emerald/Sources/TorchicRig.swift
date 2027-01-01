import simd

// TorchicF in the rescue scene. Work in the actor's heading, +Z forward,
// so the downswing can cross the sightline on either side of the clearing.
enum TorchicRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: up) * Q(angle: v.x, axis: right) * Q(angle: v.z, axis: front)
  }

  // Leave time to settle even if the announcement expires without an HP
  // write. Longer ranged techniques already have their own release curves.
  private static func hold(_ beat: BattleBeat) -> Float {
    if beat.missed { return 1 - beat.resolve }
    if beat.status {
      let end = beat.statusDuration
      return 1 - smooth(beat.age, end - 23, end - 1)
    }
    if beat.move == .rockTomb || beat.move == .rockThrow {
      return (1 - smooth(beat.age, 331, 381)) * (1 - beat.resolve)
    }
    if beat.ranged { return 1 }
    return 1 - smooth(beat.age, 213, 263)
  }

  // At rest the ankle has a fixed mark. In flight the target travels with
  // the hip. Blend the two *positions* before solving the backward hock.
  private struct Step {
    var free: Float = 0
    var delta = V.zero
    var angles = V.zero
    var curl: Float = 0
    var spread: Float = 0

    mutating func reach(
      _ w: Float, _ ankle: V, _ pitch: Float, _ yaw: Float, _ bend: Float, _ fan: Float = 0
    ) {
      free += w
      delta += ankle * w
      angles += V(pitch, yaw - 0.25, -0.18 * ankle.x) * w
      curl += bend * w
      spread += fan * w
    }
  }

  private struct Motion {
    let near: Float
    var shift = V.zero
    var body = V.zero
    var face = V.zero
    var crest = V.zero  // pitch, opening of the two outside vanes, bank
    var tail = V.zero
    var fan: Float = 0
    var gape: Float = 0
    var lead = Step()
    var trail = Step()
    var fall: Float = 0

    init(_ event: Encounter, _ hero: Bool, _ beat: BattleBeat?) {
      near = hero ? -1 : 1
      let time = Float(event.tick) / 60
      let breath = time * 4.8
      let rock = sin(time * 2.4)
      let busy = beat.map { smooth($0.age, 0, 27) * min(hold($0), 1 - $0.resolve) } ?? 0
      let faint: Float
      if let beat, beat.knockout && beat.side != (hero ? 1 : -1) {
        faint = smooth(beat.impact, 0, 12)
      } else {
        faint = 0
      }
      let quiet = (1 - busy) * (1 - faint)
      // A quick double take and a little one-footed scratch at the dirt.
      // The eye-line holds still between the two head turns.
      let t = Float(event.tick % 297)
      let reversal = smooth(t, 75, 85)
      let look = smooth(t, 29, 40) - reversal * 1.65 + smooth(t, 97, 122) * 0.65
      let peep = smooth(t, 77, 84) - smooth(t, 84, 94)
      let skip = (smooth(t, 187, 202) - smooth(t, 207, 218)) * quiet
      let nod = (smooth(t, 191, 210) - smooth(t, 210, 224)) * quiet
      shift = V(0.012 * rock - near * 0.032 * skip, -0.016 + 0.009 * sin(breath), 0)
      body = V(0.06 + 0.06 * sin(breath - 0.5), 0.09 * rock, -0.049 * rock)
      face = V(
        -0.115 + 0.052 * sin(breath - 1.13) + 0.19 * nod,
        near * (0.073 + 0.35 * look * quiet), 0.06 * sin(time * 3) - near * 0.22 * look * quiet)
      crest = V(0.091 * sin(breath - 1.82), 0.068 * sin(breath), 0.076 * rock)
      crest.x += 0.18 * quiet * peep - 0.25 * nod
      // Let the crest trail the fast bank by three ticks, then hold the new gaze.
      crest.z -= near * 0.32 * (reversal - smooth(t, 78, 88)) * quiet
      tail = V(0.13 + 0.18 * sin(breath + 0.7), 0.35 * sin(time * 3.16), 0)
      fan = 0.07 * sin(breath - 1.1)
      gape = 0.4 * quiet * peep
      lead.reach(skip, V(0.043, -0.089, 0.083 - 0.11 * nod), 0.02, 0.28, 0.29)
    }

    mutating func emerge(_ t: Float, duration: Float) {
      let fold = 1 - smooth(t, 5, 14)
      let pop = smooth(t, 6, 15) * (1 - smooth(t, 17, duration))
      let land = smooth(t, duration - 6, duration) * (1 - smooth(t, duration, duration + 7))
      shift.y -= 0.059 * land
      body += V(0.5, -near * 0.52, near * 0.21) * fold
      body += V(-0.15, near * 0.18, -near * 0.16) * pop + V(0.26, 0, 0) * land
      face += V(0.65, -near * 0.75, near * 0.3) * fold
      face += V(-0.18, near * 0.21, -near * 0.2) * pop + V(0.28, 0, 0) * land
      crest.x += -0.64 * fold + 0.2 * pop - 0.37 * land
      crest.y += 0.29 * pop
      fan += 0.36 * pop - 0.21 * fold
      gape += pop
      tail.x += 0.33 * fold - 0.48 * pop
      lead.reach(fold, V(0.033, -0.073, 0.05), 0.47, 0.18, 0.54)
      trail.reach(fold, V(0.034, -0.064, 0.025), 0.57, 0.21, 0.58)
      lead.reach(pop, V(0.064, -0.092, 0.098), -0.48, 0.19, -0.11, 0.15)
      trail.reach(pop, V(0.052, -0.127, -0.071), 0.64, 0.34, 0.23)
    }

    mutating func call(_ beat: BattleBeat, _ sustain: Float) {
      // The three sound fronts leave at 59, 83 and 107. Take a deep
      // breath, then articulate each syllable with both halves of the bill.
      let t = beat.age
      let cry = beat.move == .growl
      let inhale = cry ? beat.timeline.envelope(.announce, 15, 48, 49, 65) : 0
      var pulse: Float = 0
      if cry {
        for onset: Float in [59, 83, 107] {
          pulse += beat.timeline.envelope(.announce, onset - 8, onset + 1, onset + 4, onset + 16)
        }
      }
      let voice = beat.force * sustain
      pulse *= sustain
      let note = cry ? 0.36 * voice + 0.72 * pulse : voice * 0.53
      shift.y += -0.044 * inhale + 0.012 * note
      shift.z += 0.036 * note - 0.021 * inhale
      body.x += 0.21 * inhale + 0.23 * voice + 0.15 * pulse
      face.x += 0.17 * inhale - 0.08 * note
      face.y += near * (0.17 * inhale - 0.14 * voice)
      face.z += near * (0.13 * note * sin(t * 0.13) - 0.16 * inhale)
      gape += note
      fan += 0.22 * voice + 0.19 * pulse - 0.16 * inhale
      crest += V(0.31 * inhale - 0.31 * pulse, 0.29 * note, near * 0.13 * pulse)
      tail.x += 0.43 * inhale - 0.54 * note
    }

    mutating func strike(_ beat: BattleBeat, _ weight: Float, shortReach: Bool) {
      let scratch = beat.move == .scratch
      let running = beat.side < 0 && beat.move == .tackle
      let t = beat.performanceAge
      let hit = beat.impact
      let cues = MoveTimeline(age: t, hit: hit)
      let coil = cues.envelope(.announce, 24, 81, 91, 113) * weight
      let spring = cues.envelope(.announce, 88, 111, 114, 139) * weight
      let ready = smooth(t, 100, 144) * weight
      let drive = smooth(beat.contact ?? 0, 0, running ? 5 : 4) * weight
      let back = cues.envelope(.hit, 8, 17, 20, 29)
      let land = beat.landing
      let s = near

      shift += V(-s * 0.034, -0.057, -0.042) * coil
      shift.y -= 0.054 * land
      body += V(0.18, -s * 0.51, s * 0.19) * coil
      face += V(-0.13, s * 0.18, -s * 0.18) * coil
      fan += -0.18 * coil + 0.27 * spring + 0.28 * drive + 0.24 * land
      tail += V(0.39, s * 0.54, 0) * coil + V(-0.62, -s * 0.64, 0) * ready
      crest += V(0.27 * coil - 0.62 * spring - 0.4 * ready, 0.2 * spring, 0)
      crest.x += 0.52 * drive + 0.36 * back - 0.42 * land
      gape += 0.36 * spring + 0.79 * drive

      if scratch {
        // BattleBeat spins the whole actor. Gather both feet underneath
        // during the turn, then show the sole as the near talons come round.
        // Keep the last rake on the HP clock, even if the ROM holds here.
        let tuck = cues.envelope(.announce, 107, 132, 140, 168) * weight
        let extend = smooth(t, 142, 177) * weight
        let rake = cues.envelope(.hit, 0, 3.6, 6, 14)
        let high = extend * (1 - smooth(hit, 0, 5))
        let slash = smooth(hit, 0, 5) * weight
        // Zigzagoon's muzzle projects well beyond the upright starters.
        // Brake in the turn so the talons reach it before the forehead.
        shift.z += shortReach ? -0.15 * extend + 0.088 * rake : 0.12 * extend + 0.34 * rake
        shift.y += 0.064 * rake
        shift.x -= s * 0.047 * rake
        body += V(-0.12, s * 0.44, s * 0.44) * tuck
        body += V(0.11, -s * 0.64, s * 0.26) * high + V(-0.47, -s * 0.2, -s * 0.12) * slash
        body.x -= (shortReach ? 0.13 : 0.48) * rake
        face += V(0.26, 0.53, -s * 0.31) * tuck
        face += V(0.29, s * 0.21, -s * 0.17) * high + V(-0.04, s * 0.11, s * 0.2) * slash
        crest.z -= s * 0.42 * high
        fan += 0.26 * tuck
        lead.reach(tuck, V(0.058, -0.069, 0.024), 0.55, 0.47, 0.63)
        lead.reach(high, V(0.077, 0.014, 0.137), -0.69, 0.28, -0.21, 0.19)
        lead.reach(slash, V(-0.021, -0.061, 0.15), 0.28, -0.18, 0.37, 0.1)
        trail.reach(ready, V(0.036, -0.097, -0.119), 0.95, 0.22, 0.38)
      } else {
        // On the foe's Tackle the body bounds twice. Change the support
        // foot at each low point and drive with the brow on the last step.
        let run = running ? beat.gallop * weight : 0
        let stride = running ? cos(beat.gait * 0.5) : 0
        let swing = running ? sin(beat.gait * 0.5) : 0
        let leap = running ? 0 : cues.envelope(.announce, 112, 137, 161, 177) * weight
        if running {
          // The defender starts moving on the fifth contact frame.
          // Save the last push for that step, as the guard rises.
          shift.z += 0.064 * ready + 0.31 * smooth(beat.contact ?? 0, 3, 5.4) * weight
          shift.y += 0.083 * drive
        } else if shortReach {
          shift.z -= 0.19 * ready - 0.046 * drive
          body.x -= 0.12 * ready
        } else {
          shift.z += 0.064 * ready + 0.175 * drive
        }
        body += V(0.26 * ready + 0.15 * drive, -s * 0.31 * run * stride, s * 0.18 * run * swing)
        face += V(0.22 * ready + 0.26 * drive, s * 0.13 * stride * run, s * 0.22 * drive)
        let step = 0.117 * swing
        lead.reach(run, V(0.029, -0.12 - 0.038 * stride, step), -3 * step, 0.27, 0.15)
        trail.reach(run, V(0.029, -0.12 + 0.038 * stride, -step), 3 * step, 0.27, 0.15)
        lead.reach(leap, V(0.054, -0.094, 0.102), -0.31, 0.24, 0.04)
        trail.reach(leap, V(0.041, -0.107, -0.11), 0.83, 0.29, 0.34)
      }
      body += V(-0.26, s * 0.26, -s * 0.18) * back + V(0.28, 0, 0) * land
      face.x += -0.14 * back + 0.19 * land
      lead.reach(back, V(0.053, -0.115, -0.064), 0.52, 0.29, 0.33)
      trail.reach(back, V(0.03, -0.093, 0.11), -0.33, 0.14, 0.09)
    }

    mutating func react(_ beat: BattleBeat, _ weight: Float) {
      let hit = beat.impact
      let cues = beat.timeline
      let brace = beat.ranged ? 0 : smooth(beat.performanceAge, 88, 166) * weight
      let pressure = beat.pressure * weight
      let shake = pressure * sin(beat.age * 0.36)
      let hurt = cues.envelope(.hit, 0, 4, 6, 15)
      let tossed = cues.envelope(.hit, 2, 8, 9, 17)
      let catchWeight = cues.envelope(.hit, 9, 16, 18, 26)
      let land = beat.landing
      let s = near
      shift.y -= 0.037 * brace + 0.029 * pressure + 0.062 * catchWeight + 0.036 * land
      shift.z += 0.027 * brace - 0.056 * hurt
      body += V(0.26, s * 0.27, -s * 0.12) * brace
      face += V(-0.09, -s * 0.12, s * 0.13) * brace
      body.x -= 0.16 * pressure + 0.35 * hurt
      body.z += s * (0.31 * hurt + 0.07 * shake)
      face += V(-0.32, -s * 0.48, s * 0.34) * tossed
      face.x += 0.084 * shake + 0.32 * catchWeight + 0.17 * land
      body.x += 0.31 * catchWeight + 0.16 * land
      fan += 0.31 * hurt + 0.21 * pressure - 0.16 * brace
      crest.x += -0.42 * pressure + 0.45 * hurt - 0.73 * tossed + 0.34 * catchWeight
      tail += V(-0.48 * hurt + 0.37 * catchWeight, s * (0.64 * tossed + 0.2 * shake), 0)
      gape += 0.86 * hurt + 0.29 * pressure
      lead.reach(tossed, V(0.063, -0.062, 0.117), -0.57, 0.37, 0.13, 0.16)
      trail.reach(tossed, V(0.048, -0.112, 0.045), 0.29, 0.44, 0.43)
      if beat.knockout {
        // Briefly catch the weight, then go limp and roll onto one cheek.
        // Hold this silhouette through the renderer's shrink and lift.
        let limp = smooth(hit, 14, 31)
        fall = smooth(hit, 17, 34) - 0.064 * cues.envelope(.hit, 34, 37, 37, 43)
        shift += (V(0, -0.013, 0) - shift) * limp
        body += (V(0.21, 0, 0) - body) * limp
        face += (V(0.31, s * 0.29, -s * 0.08) - face) * limp
        crest += (V(-0.68, -0.11, s * 0.35) - crest) * limp
        tail += (V(-0.76, s * 0.08, 0) - tail) * limp
        fan += (-0.23 - fan) * limp
        gape += (0.31 - gape) * limp
        lead.reach(limp, V(0.021, -0.11, 0.074), -0.52, 0.27, 0.48)
        trail.reach(limp, V(-0.026, -0.115, 0.04), 0.08, -0.48, 0.25, -0.12)
      }
    }
  }

  private static func leg(
    _ joints: [RescueJoint], _ i: Int, _ s: Float, _ step: Step, _ hip: V, _ lift: Float,
    _ rotations: inout [Q]
  ) {
    let a = joints[i].pivot
    let b = joints[i + 1].pivot
    let c = joints[i + 2].pivot
    let thigh = b - a
    let shin = c - b
    let u = length(thigh)
    let v = length(shin)
    let w = max(1, step.free)
    let offset = hip.z - a.z
    let planted = c + V(s * 0.019, 0.001, offset * smooth(abs(offset), 0.052, 0.132)) - hip
    var target = planted * max(0, 1 - step.free) + step.delta * V(s, 1, 1) / w
    let foot = turn(V(0, s * 0.25, 0) + step.angles * V(1, s, s) / w)
    // Bound the rocking sole at its central claw and rear spur. Release
    // the constraint on the airborne portion of BattleBeat's path.
    let toe = foot.act(V(0, -c.y, 0.188)).y - max(0, step.curl) * 0.115
    let heel = foot.act(V(0, -0.054, -0.114)).y
    target.y = max(target.y, 0.001 - hip.y - lift - min(toe, heel))
    let d = min(u + v - 0.0001, max(abs(u - v) + 0.0001, length(target)))
    let axis = normalize(target)
    let pole = normalize(cross(right, axis))
    let along = (u * u + d * d - v * v) / (2 * d)
    let knee = axis * along + pole * sqrt(max(0, u * u - along * along))
    rotations[i] = Q(from: normalize(thigh), to: normalize(knee))
    rotations[i + 1] = Q(from: normalize(shin), to: normalize(d * axis - knee))
    rotations[i + 2] = foot
    for j in 0..<3 {
      let yaw = Float(j - 1) * s
      let curl = step.curl * (j == 1 ? 1 : 0.81)
      rotations[i + 3 + j] = foot * turn(V(curl, yaw * step.spread, -yaw * curl * 0.63))
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 31, joints[5].name == "Crest", joints[19].name == "RThigh",
      joints[25].name == "LThigh"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    var m = Motion(event, hero, beat)
    var stage = Pose(position: .zero, yaw: 0)
    var lean: Float = 0
    if let beat {
      beat.apply(&stage, actor: side)
      let sustain = hold(beat)
      lean = stage.tilt * sustain
      // Only the unconfirmed airborne attack can time out with tilt
      // still applied. On the ground always solve against the full slope.
      if beat.side == side && !beat.missed && !beat.ranged { stage.tilt = lean }
      let w = sustain * (1 - smooth(beat.impact, 7, 18))
      if beat.side != side {
        m.react(beat, w)
      } else if beat.ranged {
        m.call(beat, sustain)
      } else {
        m.strike(beat, w, shortReach: hero && event.foe.species == 288)
      }
    } else if event.inBattle {
      if hero && event.throwTime >= 52 && event.throwTime < 86 {
        m.emerge(event.throwTime - 52, duration: 27)
      } else if !hero, let age = event.foeThrow, (32...64).contains(age) {
        m.emerge(Float(age - 32), duration: 25)
      }
    } else if event.starter == 1 {
      let hop = max(0, sin(Float(event.tick) * 0.065 * 0.57 + 1))
      let up = hop * hop * hop
      m.crest.x -= 0.27 * up
      m.fan += 0.17 * up
      m.trail.reach(up, V(0.033, -0.108, -0.069), 0.52, 0.26, 0.37)
    }

    // Absolute orientations allow the head to spot the target through a
    // turn and the feet to counter the stage pitch without shearing either.
    let root = joints[0].pivot + m.shift
    var q = Array(repeating: Q(angle: 0, axis: up), count: joints.count)
    let tilt = V(lean, 0, 0)
    q[0] = turn((m.body + tilt) * V(0.54, 0.86, 0.56))
    q[1] = turn(m.body + tilt)
    q[2] = turn(m.face + tilt * 0.68)
    let open = min(1, m.gape)
    q[3] = q[2] * Q(angle: -0.41 * open, axis: right)
    q[4] = q[2] * Q(angle: 0.67 * open, axis: right)
    let t = Float(event.tick) / 60
    let flutter = 1 - m.fall
    q[5] = q[2] * turn(V(0.76 * m.crest.x, 0.21 * m.near, 0.72 * m.crest.z))
    q[6] =
      q[5]
      * turn(
        V(
          0.45 * m.crest.x + 0.094 * flutter * sin(4.8 * t - 2.7), 0, 0.081 * flutter * sin(3.1 * t)
        ))
    q[9] = q[0] * turn(m.tail * 0.46)
    q[10] =
      q[9] * turn(m.tail * 0.34 + V(0.075 * sin(4.8 * t), 0.12 * sin(3.16 * t - 1), 0) * flutter)
    for i in 0..<8 {
      let a = Float(i) * (.pi / 4)
      let ripple = 0.073 * flutter * sin(5.3 * t - 2 * a) - 0.22 * m.body.z * sin(a)
      q[11 + i] = q[1] * Q(angle: m.fan + ripple, axis: V(-cos(a), 0, sin(a)))
    }
    for i in 0..<2 {
      let s: Float = i == 0 ? -1 : 1
      let plume = m.crest.y + 0.084 * flutter * sin(5.1 * t - s)
      q[7 + i] = q[5] * turn(V(0.31 * m.crest.x, 0.17 * m.near, -s * plume))
      let index = 19 + 6 * i
      let hip = root + q[0].act(joints[index].pivot - joints[0].pivot)
      leg(joints, index, s, s == m.near ? m.lead : m.trail, hip, stage.lift, &q)
    }

    // Supply skin matrices in the renderer's pre-tilt space. Every child
    // shares its pivot exactly with its parent, even through the KO roll.
    let roll = Q(angle: m.near * 1.23 * m.fall, axis: front)
    let untilt = Q(angle: -stage.tilt, axis: right)
    let local = untilt * roll
    // Rock over the outside talon before the folded feet leave the turf.
    let edge = 0.21 * sin(m.fall * 1.23) * (1 - smooth(m.fall, 0, 0.52))
    let pivot = untilt.act(root + edge * up)
    var palette = [simd_float4x4]()
    palette.reserveCapacity(joints.count)
    for (i, joint) in joints.enumerated() {
      let rotation = local * q[i]
      var matrix = simd_float4x4(rotation)
      var socket = SIMD4(pivot, 1)
      if joint.parent >= 0 { socket = palette[joint.parent] * SIMD4(joint.pivot, 1) }
      matrix.columns.3 = socket - SIMD4(rotation.act(joint.pivot), 0)
      palette.append(matrix)
    }
    return palette
  }
}
