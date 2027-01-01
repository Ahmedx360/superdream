import simd

extension BattleBeat {
  // Hold a tucked knee over the support foot. Only the real blink releases
  // the shin. The stage, both rig formats and the fire read this same clock.
  struct BlazeKick {
    let t, h, load, approach, high, extensionWeight, plant, returnStep, swing: Float

    init(_ b: BattleBeat, lag: Float = 0) {
      let age = b.missed ? 200 * smooth(b.age, 6, 89) : min(200, b.performanceAge)
      let contact = b.missed ? b.age - 89 : b.contact ?? -1
      let lead = b.move.contactLead + (4 * (1 - smooth(age, 110, 170))).rounded()
      let clock = contact - lag
      let pose = (age - lag) + (200 - age) * smooth(clock, 0, lead)
      t = pose
      h = clock - lead
      let release = smooth(clock, 0, lead)
      let weight = b.missed ? 1 - b.resolve : 1
      load = smooth(pose, 14, 72) * (1 - smooth(pose, 79, 122)) * weight
      approach = smooth(pose, 81, 158) * weight
      high = smooth(pose, 92, 169) * (1 - smooth(h, 10, 25)) * weight
      swing = (0.31 * smooth(pose, 156, 199) + 0.69 * release) * weight
      extensionWeight = release * (1 - smooth(h, 3, 12)) * weight
      plant = sin(.pi * smooth(h, 20, 31)) * weight
      returnStep = smooth(h, 7, 26)
    }

    var attacker: Pose {
      let step = sin(.pi * approach)
      let follow = sin(.pi * smooth(h, 1, 13))
      let leap = 4 * returnStep * (1 - returnStep)
      var p = Pose(position: .zero, yaw: 0)
      p.position.x = 0.19 * high - 0.19 * extensionWeight - 0.24 * follow
      p.position.y = (0.90 * approach + 0.29 * swing) * (1 - returnStep) - 0.13 * load
      p.yaw = 0.58 * high - 0.85 * extensionWeight - 0.76 * follow
      p.tilt = 0.21 * load - 0.14 * high + 0.11 * plant
      p.lift = 0.16 * step + 0.16 * high + 0.17 * leap
      p.action.x = 0.21 * load + 0.14 * plant
      p.action.z = 0.12 * high - 0.21 * extensionWeight
      return p
    }

    var victim: Pose {
      let slam = smooth(h, 0, 4) * (1 - smooth(h, 4, 14))
      let arc = sin(.pi * smooth(h, 0, 16))
      let skid = smooth(h, 1, 13) - smooth(h, 17, 32)
      let settle = sin(.pi * smooth(h, 16, 31))
      var p = Pose(position: V2(0.25 * skid, -0.49 * skid), yaw: 0.41 * slam)
      p.tilt = 0.07 * high - 0.29 * slam + 0.11 * settle
      p.lift = 0.19 * arc + 0.09 * settle
      p.action.x = 0.11 * high + 0.13 * settle
      p.action.z = -0.24 * arc
      p.flash = h < 0 ? 0 : 0.38 * (1 - smooth(h, 1, 9))
      return p
    }
  }
}

extension BattleInk {
  mutating func blazeKick(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ toe: V?
  ) {
    let k = BattleBeat.BlazeKick(beat)
    let h = k.h
    guard k.t > 27, h < 31 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let targetPose = k.victim
    let mark =
      target + axis * (targetPose.position.y - 0.39) + side * targetPose.position.x
      + up * (0.15 - targetPose.lift)
    let load = smooth(k.t, 27, 84)
    let swing = k.swing
    // A skin pin gives us the real moving toe, including the follow-through
    // on the way back. For other fighters sweep the heel around the hip.
    let pivot = root - side * 0.31 + up * (0.14 + 0.44 * k.high)
    let arc = sin(.pi * swing)
    let fallback = pivot + (mark - pivot) * swing + (axis * 0.21 - side * 0.50) * arc
    let foot = toe ?? fallback
    let burn = load * (1 - smooth(h, 5, 19))
    let clock = beat.running
    let gold = C(1, 0.27, 0.025, 1)
    if burn > 0 {
      let flow = smooth(k.t, 103, 190)
      let sweep = smooth(h, 0, 9)
      // A coil of separate flame tips wraps the ankle. Stretch them toward
      // the trailing side of the cut once the heel clears its support leg.
      for i in 0..<5 {
        let s = Float(i)
        let phase = s * 1.2566 + 0.13 * clock
        let flame = 0.069 + (i == 0 ? 0.081 : 0.012 * sin(phase))
        let lean = axis * (0.06 + 0.54 * flow) + side * (0.51 * swing - 0.47 * sweep)
        let top = up * (0.34 + 0.12 * cos(s * 2.71) + flow * 0.14)
        tongue(view, across: side, radius: flame * burn, heat: 0.84, phase: phase) { f in
          let radial = side * cos(phase + 2.15 * f) + up * sin(phase + 2.15 * f)
          return foot + radial * (0.12 + f * 0.06) - lean * f + top * (f * f)
        }
      }
      arcLight(foot, view, 0.46, C(1, 0.20, 0.02, burn))
      bend(axis, C(foot, burn * 0.69), C(root, flow * burn * 0.45))
      illuminate(Impact(tint: gold))
    }

    // A roundhouse sweeps across the recipient, never along a screen plane.
    // Sample a trailing crescent from the open side of the ankle through
    // the point of contact. Its tips cool and fall off on separate clocks.
    let draw = smooth(h, -5, 0)
    let cut = 0.32 * draw + 0.28 * swing + 0.40 * smooth(h, 0, 9)
    let fade = smooth(h, 3, 19)
    if draw > 0 && fade < 1 {
      let center = mark - axis * 0.92
      for i in -1...1 {
        let edge = Float(i)
        let width = draw * (0.16 - 0.076 * abs(edge)) * (1 - fade)
        let end = cut * (1 - abs(edge) * 0.062)
        let heel = max(0, end - 0.52 * (1 - fade))
        tongue(
          view, across: up, radius: width, segments: 16,
          heat: 1 - 0.19 * abs(edge), phase: clock * 0.21 + edge
        ) { f in
          let angle = (end - (end - heel) * f - 0.60) * 3.37
          let radial = axis * cos(angle) + side * sin(angle)
          let height = 0.24 * sin(angle) + 0.17 * edge + 0.09 * sin(f * 6 + edge)
          return center + radial * (0.92 + 0.11 * edge) + up * height
        }
      }
    }
    guard h >= 0 else { return }
    let direction = normalize(axis * 0.76 + side * 0.56 - up * 0.18)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(direction, 1.24), tint: gold))
    let split = smooth(h, 0, 14)
    let front = mark + direction * (1.27 * split)
    bend(direction, C(front, 1 - fade), C(front - side * 0.84, 0.77 * (1 - fade)))
    arcLight(mark + view * 0.21, view, 0.82, C(1, 0.37, 0.02, 1.59 * (1 - split)))
    // Fire follows the cutting edge. Tiny embers get pulled down by gravity
    // while the hottest points keep curling up and out of the skid.
    for i in 0..<30 {
      let n = Float(i)
      let age = h - Float(i % 6)
      guard age > 0 else { continue }
      let out = side * sin(n * 2.40) + axis * cos(n * 2.40)
      let travel = out * 0.068 + direction * (0.049 + 0.032 * cos(n * 8.9))
      let initial = travel + up * (0.031 + 0.06 * sin(n * 5.9))
      let p = mark + initial * age - up * (0.0031 * age * age)
      guard p.y > 0.06 else { continue }
      let size = (0.013 + 0.026 * abs(sin(n))) * (1 - smooth(age, 9, 24))
      clinker(p, initial - up * (0.0062 * age), size, view)
    }
  }
}
