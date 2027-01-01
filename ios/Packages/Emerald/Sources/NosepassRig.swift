import simd

// Five rigid stones. The nose, eyes and crown turn together on the base,
// with the arms following the head and the shoes planted independently.
enum NosepassRig {
  private typealias V = SIMD3<Float>

  private struct Stance {
    var head: V
    var shift: V
    var arms: V
    var lead: V
    var stride: Float = 0
    var lift: Float = 0
    var topple: Float = 0

    init(_ time: Float) {
      // The compass swings through centre, then dwells near each bearing.
      let turn = sin(time * 1.15)
      let bearing = turn * (1.5 - 0.5 * turn * turn)
      let rock = sin(time * 2.52)
      head = V(0.033 + 0.034 * rock, 0.115 * bearing, -0.025 * turn)
      shift = V(0.013 * turn, -0.012 - 0.012 * rock, 0)
      arms = V(0.34 + 0.072 * sin(time * 2.52 - 0.8), -0.18, -0.08)
      lead = V(0.082 * sin(time * 1.15 - 0.7), 0.06 * bearing, 0)
    }

    // Angles are in bind axes. Mirror yaw and roll across the centreline.
    // A lead offsets one shoulder ahead of the other through a weight transfer.
    mutating func pose(_ weight: Float, _ tilt: V, _ offset: V, _ swing: V, _ bias: V = .zero) {
      head += (tilt - head) * weight
      shift += (offset - shift) * weight
      arms += (swing - arms) * weight
      lead += (bias - lead) * weight
    }

    mutating func charge(_ beat: BattleBeat) {
      let t = beat.performanceAge
      let hit = beat.impact
      let stay = (1 - beat.finish) * (1 - smooth(beat.age, 217, 263))
      let fast = beat.move == .quickAttack
      let coil = smooth(t, 16, fast ? 62 : 81) * stay
      let run = smooth(t, fast ? 77 : 89, fast ? 105 : 126) * stay
      let drive = smooth(hit, 0, 5) * stay
      pose(
        coil, V(0.16, -0.26, 0.09), V(-0.05, -0.108, -0.066), V(-0.26, 0.45, 0.12),
        V(-0.38, -0.21, 0.08))
      // Alternate the load on successive bounds of the tackle path.
      let step = 0.5 * beat.gait
      let moving = beat.gallop
      let stamp = cos(step) * moving
      let bound = (1 - cos(beat.gait)) * 0.5 * moving
      pose(
        run, V(0.22 - 0.09 * bound, 0.074 * stamp, -0.061 * stamp),
        V(0.027 * stamp, -0.051 + 0.057 * bound, 0.007), V(0.08, 1.06, -0.22),
        V(0.32 * stamp, 0.12 * stamp, 0))
      pose(drive, V(0.32, 0.066, -0.035), V(0.01, -0.048, -0.008), V(-0.14, 0.7, 0.08))
      let back = sin(.pi * beat.finish)
      let land = beat.landing
      pose(back, V(-0.2, 0.07, -0.06), V(0, 0, -0.04), V(-0.48, 0.22, 0.26))
      pose(land, V(0.17, 0, 0), V(0, -0.11, 0), V(-0.16, 0.29, 0))
      stride = 0.12 * stamp * run - 0.03 * drive - 0.075 * back
      lift = 0.038 * bound * run + 0.03 * back
    }

    mutating func tomb(_ beat: BattleBeat) {
      let t = beat.performanceAge
      let hit = beat.impact
      // MoveStone drops four slabs at 133 + 39*i. Lift both arms, then
      // drive alternating sides down in time with the falling slabs.
      let load = smooth(t, 12, 57) * (1 - smooth(t, 63, 106))
      let raise = smooth(t, 53, 105) * (1 - smooth(t, 309, 378))
      pose(load, V(0.18, -0.17, 0.06), V(-0.035, -0.103, -0.06), V(0.15, 0.47, -0.09))
      pose(raise, V(-0.26, 0, 0), V(0, 0.022, -0.028), V(-1.25, 0.08, 0.49))
      for i in 0..<4 {
        let elapsed = t - (133 + 39 * Float(i))
        let side: Float = i.isMultiple(of: 2) ? 1 : -1
        let chop = smooth(elapsed, -18, 1) * (1 - smooth(elapsed, 3, 20))
        pose(
          chop, V(0.16, -0.18 * side, -0.105 * side), V(0.05 * side, -0.068, 0.045),
          V(-0.55, 0.16, 0.19), V(0.67, -0.22, -0.29) * side)
      }
      let crown = smooth(t, 252, 282) * raise
      pose(crown, V(-0.31, 0, 0), V(0, 0.014, -0.06), V(-1.04, -0.2, 0.44))
      // Only the HP write releases the capstone. The announcement clock
      // freezes at that edge, so blend out even on an early confirmation.
      pose(smooth(hit, 0, 7), V(0.29, 0, 0), V(0, -0.084, 0.022), V(0.09, -0.13, -0.07))
    }

    mutating func cast(_ beat: BattleBeat) {
      let t = beat.performanceAge
      let idle = self
      switch beat.move {
      case .rockTomb:
        tomb(beat)
        pose(beat.resolve, idle.head, idle.shift, idle.arms, idle.lead)
      case .rockThrow:
        let wind = smooth(t, 14, 73)
        let toss = smooth(t, 74, 103)
        pose(
          wind, V(-0.21, 0.34, -0.09), V(0.055, -0.065, -0.06),
          V(-0.67, 0.32, 0.21), V(-0.74, 0.1, 0.18))
        pose(
          toss, V(0.24, -0.20, 0.075), V(-0.019, -0.062, -0.042),
          V(-0.11, 0.35, 0.02), V(-0.27, -0.54, 0.19))
        let release = max(beat.resolve, smooth(t, 123, 184))
        pose(release, idle.head, idle.shift, idle.arms, idle.lead)
      case .harden, .defenseCurl:
        // Lock the two vents facing out and seat the head into the feet.
        let lock = beat.timeline.envelope(.announce, 99, 119, 124, 148)
        pose(beat.force, V(0.09, 0, 0), V(0, -0.092 - 0.033 * lock, 0), V(-0.69, -0.42, 0.52))
        if beat.move == .harden {
          // Let the vent tips trail the descending head, then seat them at the shell flash.
          let follow = smooth(beat.age, 105, 123)
          arms.x -= 0.046 * max(0, lock - follow)
        }
      default:
        let open = smooth(t, 47, 91)
        pose(
          beat.force, V(0.17 * open, 0, 0), V(0, -0.065, 0.067 * open),
          V(-1.1 + 0.77 * open, -0.27 + 0.85 * open, 0.46 - 0.23 * open))
      }
    }

    mutating func react(_ beat: BattleBeat) {
      let hit = beat.impact
      let t = beat.performanceAge
      let guardUp = beat.ranged ? beat.pressure : smooth(t, 78, 146) * (1 - smooth(t, 212, 263))
      pose(
        guardUp * (1 - smooth(hit, 0, 16)), V(0.11, 0.11, -0.04),
        V(0, -0.054, -0.04), V(-0.56, -0.27, 0.41), V(-0.16, 0, 0))
      let kick = beat.timeline.envelope(.hit, 0, 6, 8, 19)
      let catchWeight = beat.timeline.envelope(.hit, 10, 17, 19, 36)
      if beat.move == .rockTomb {
        // The last boulder strikes vertically and pins the target in place.
        pose(kick, V(0.18, -0.09, 0.045), V(0, -0.133, -0.014), V(-0.31, 0.65, 0.1))
      } else {
        pose(
          kick, V(-0.34, -0.22, 0.13), V(-0.025, 0.008, -0.029),
          V(-0.78, 0.39, 0.29), V(0.29, 0.14, -0.12))
        stride = -0.088 * kick + 0.07 * catchWeight
        lift = 0.05 * kick
      }
      pose(catchWeight, V(0.16, 0.09, -0.09), V(0.04, -0.102, 0), V(-0.09, 0.56, 0.04))
      if beat.knockout {
        // Lock the shoes to the head before tipping the entire mass.
        let lock = smooth(hit, 15, 27)
        pose(lock, .zero, .zero, V(0.37, 0.27, -0.12))
        stride *= 1 - lock
        lift *= 1 - lock
        topple = 0.85 * smooth(hit, 18, 34) - 0.075 * beat.timeline.envelope(.hit, 34, 38, 38, 44)
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    var stance = Stance(Float(event.tick) / 60)
    var base = matrix_identity_float4x4
    if event.inBattle, let beat = event.shot {
      let side: Float = event.ally.species == species ? 1 : -1
      let attacks = beat.side == side
      if !attacks {
        stance.react(beat)
      } else if beat.ranged {
        stance.cast(beat)
      } else {
        stance.charge(beat)
      }

      // Field applies whole-actor tilt *after* skinning. Move that hinge
      // above the soles. On a standing cast let the head carry the heave.
      var root = Pose(position: .zero, yaw: 0)
      beat.apply(&root, actor: side)
      let level = simd_quatf(angle: -root.tilt, axis: V(1, 0, 0))
      base = simd_float4x4(simd_quatf(angle: stance.topple - root.tilt, axis: V(1, 0, 0)))
      if attacks && beat.ranged {
        let travel = dot(root.position, V2(0.8, -0.6) * side)
        base.columns.3 = SIMD4(level.act(V(0, -root.lift, -travel)), 1)
      } else if stance.topple > 0 {
        // Toe, lower bevel and nose in the pack's 1/768 units.
        let s = sin(stance.topple)
        let c = cos(stance.topple)
        let support = max(32 * s, 241 * s - 209 * c, 652 * s - 675 * c) / 768
        base.columns.3 = SIMD4(level.act(V(0, support, 0)), 1)
      }
    }

    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    for joint in joints {
      let s: Float = joint.name.first == "L" ? 1 : -1
      var angles = V.zero
      var offset = V.zero
      switch joint.name {
      case "Head":
        angles = stance.head
        offset = stance.shift
      case "LArm", "RArm":
        angles = (stance.arms + s * stance.lead) * V(1, s, s)
      case "LFoot", "RFoot":
        // Rock from heel to toe while keeping the open rim inside its socket.
        angles.x = -s * stance.stride * 2
        let rise = max(0.262 * angles.x, -0.301 * angles.x)
        offset = V(0, rise + stance.lift * (1 + 0.38 * s), s * stance.stride)
      default:
        result.append(base)
        continue
      }
      let x = simd_quatf(angle: angles.x, axis: V(1, 0, 0))
      let y = simd_quatf(angle: angles.y, axis: V(0, 1, 0))
      let z = simd_quatf(angle: angles.z, axis: V(0, 0, 1))
      let rotation = y * x * z
      var m = simd_float4x4(rotation)
      m.columns.3 = SIMD4(joint.pivot - rotation.act(joint.pivot) + offset, 1)
      result.append(result[joint.parent] * m)
    }
    return result
  }
}
