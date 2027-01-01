import simd

// Voltorb's eyes are ink on the shell. The whole equator rolls with travel,
// while the lids and pupils follow shorter arcs on the same sphere.
enum VoltorbRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)
  private static let radius: Float = 472 / 768

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func hop(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = max(0, min(1, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  // Near the pole the gap between rings is wide enough for the contact
  // point to jump from the pole to a corner. Take the support of those
  // rings in the bind-space down direction, folding the eight octants.
  private static func support(_ turn: Q) -> Float {
    let down = turn.inverse.act(-up)
    let pole = -down.y
    let shell = 471.6 + 0.93 * pole * pole
    guard pole > 0.90 else { return shell / 768 }
    let a = max(abs(down.x), abs(down.z))
    let b = min(abs(down.x), abs(down.z))
    let first = max(0, 68 * a - 5 * pole, 67 * (a + b) - 10 * pole)
    let second = max(132 * a - 19 * pole, 131 * a + 66 * b - 24 * pole, 129 * (a + b) - 37 * pole)
    let third = max(191 * a - 41 * pole, 190 * a + 64 * b - 45 * pole)
    let foot = 473.5 * pole + max(first, second, third)
    return (shell + (foot - shell) * smooth(pole, 0.90, 0.94)) / 768
  }

  private struct Motion {
    let near: Float
    var offset = V.zero
    var spin: Float = 0
    var bank: Float = 0
    var twist: Float = 0
    var yaw: Float = 0
    var squash: Float = 0
    var dent: Float = 0
    var lids: Float = 0
    var squint: Float = 0
    var gaze: Float = 0

    // Look first, roll after the glance, stop short and stare. Two short
    // discharges interrupt the longer wait. Let the second kick lift it.
    mutating func idle(_ tick: Int, _ weight: Float) {
      let t = Float((tick + (near > 0 ? 0 : 128)) % 317)
      let peek = pulse(t, 12, 18, 48, 55)
      let follow = pulse(t, 17, 43, 55, 88)
      let check = pulse(t, 61, 78, 81, 109)
      let watch = pulse(t, 103, 134, 163, 194)
      let twitch = pulse(t, 158, 161, 162, 170) - 0.47 * pulse(t, 164, 170, 170, 179)
      let load = pulse(t, 187, 202, 203, 208)
      let jump = hop(t, 206, 220)
      let land = pulse(t, 218, 222, 223, 231)
      let glare = pulse(t, 221, 236, 261, 302)
      let blink = pulse(t, 86, 89, 91, 95) + pulse(t, 276, 279, 280, 285)
      offset.x += near * weight * (0.118 * follow - 0.055 * check - 0.064 * watch + 0.043 * jump)
      offset.z += weight * (0.048 * check - 0.072 * watch - 0.052 * load + 0.089 * glare)
      offset.y += weight * 0.091 * jump
      yaw += near * weight * (0.37 * follow - 0.16 * check + 0.09 * watch + 0.17 * twitch)
      yaw += near * weight * (0.29 * jump - 0.12 * glare)
      bank += near * weight * (0.057 * twitch - 0.28 * jump + 0.086 * land)
      squash += weight * (0.086 * load - 0.049 * jump + 0.105 * land - 0.019 * hop(t, 226, 239))
      gaze += near * weight * (0.17 * peek - 0.09 * check + 0.07 * twitch)
      squint += near * weight * (0.21 * follow - 0.11 * watch)
      lids += weight * (0.12 * follow - 0.14 * watch + 0.43 * load + 0.31 * glare + blink)
    }

    // Spin above the mark as the ball opens. The ally's releaseFrame
    // saturates at 149, only seven ticks after touchdown. Finish the catch
    // by that tick, including on a restore straight into the command menu.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let drop = 1 - smooth(t, -23, 0)
      let thud = pulse(t, -2, 1, 2, min(9, settle))
      let tip = pulse(t, -9, 0, 1, min(14, settle)) - 0.43 * pulse(t, 6, 14, 15, 23)
      spin -= 2 * .pi * drop
      offset.x += near * 0.075 * tip
      squash += 0.147 * thud - 0.043 * hop(t, 4, min(17, settle))
      yaw += near * 0.52 * tip
      lids += 0.96 * (1 - smooth(t, 1, min(8, settle))) - 0.19 * hop(t, 4, min(21, settle))
    }

    // Wind back against the stripe. On the bound spend the extra rotation
    // needed for a full turn, presenting the forehead again at the stop.
    // Age may freeze anywhere. Only contact buys the last stretch of lane.
    mutating func tackle(_ b: BattleBeat, _ lane: V, _ weight: Float) {
      let t = b.performanceAge
      let h = b.impact
      let ally = near < 0
      let hold = weight * (1 - b.finish)
      let cock = pulse(t, 16, 67, 85, 111)
      let wind = cock * hold
      let prime = pulse(t, 68, 88, 97, 115) * hold
      let turn = smooth(t, ally ? 114 : 103, ally ? 176 : 164) * hold
      let air = hop(t, ally ? 114 : 103, ally ? 176 : 164) * hold
      // A very early HP write can catch the coil behind the mark. Spend
      // extra ticks covering that distance instead of teleporting across.
      let late = smooth(t, 87, 165) * weight
      let rush = smooth(b.contact ?? 0, 0, 7 - (ally ? 4 : 2) * late)
      let impact = pulse(h, 0, 3, 5, 11)
      let recoil = hop(h, 7, 30)
      let land = pulse(h, 27, 30, 31, 37)
      let wait = pulse(t, 176, 193, 199, 218) * hold * (1 - rush)
      let chatter = prime * sin((t - 74) * 0.68) + 0.59 * wait * sin((t - 183) * 0.81)
      let stop: Float = ally ? 1.21 : 1.09
      if !b.missed {
        let run = smooth(t, ally ? 99 : 88, ally ? 177 : 197)
        let approach = (stop * run - 0.205 * cock) * weight
        offset.z += (approach + (1.45 - approach) * rush) * (1 - b.finish) - lane.z
        // An unanswered announcement backs off without an impact cue.
        offset.y += 0.69 * weight * (1 - weight) * (1 - rush)
      }
      spin += (2 * .pi - stop / radius) * turn + 0.09 * impact
      spin -= 1.86 * (1 - late) * rush * (1 - b.finish)
      bank += near * (0.18 * wind - 0.42 * air + 0.24 * impact - 0.26 * recoil)
      yaw += near * (0.37 * wind + 0.065 * chatter - 0.19 * air + 0.42 * recoil)
      offset.x += near * (0.085 * wind - 0.034 * land + 0.023 * chatter)
      offset.y += (ally ? 0 : 0.078) * air + 0.41 * rush * (1 - rush) * (1 - late)
      squash += 0.109 * prime - 0.047 * air - 0.055 * impact + 0.134 * land
      dent += 0.155 * impact - 0.081 * air - 0.046 * recoil
      lids += 0.32 * wind + 0.25 * prime + 0.21 * turn + 0.78 * impact + 0.34 * land
      squint += near * (0.21 * wind + 0.23 * wait)
      gaze -= near * (0.087 * wind + 0.061 * turn)
    }

    // Bide stores two pulses under opposite sides of the shell. Pin it
    // through the charge, then unwind across the three hits of the release.
    mutating func bide(_ b: BattleBeat, _ lane: V, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let hold = weight * (1 - smooth(h, 0, 7))
      let first = pulse(t, 6, 39, 43, 71) * hold
      let second = pulse(t, 49, 86, 93, 125) * hold
      let lock = pulse(t, 19, 94, 168, 210) * hold
      let charge = 0.61 * first + 0.39 * second + 0.58 * lock
      let rattle = sin(t * 0.56) * charge * charge
      let kick = pulse(h, 0, 8, 9, 16)
      let arc = pulse(h, 8, 12, 13, 17) - pulse(h, 12, 16, 17, 23)
      let land = pulse(h, 29, 32, 33, 37)
      offset.x += near * (0.09 * (first - second) + 0.012 * rattle)
      if !b.missed { offset.y -= 0.031 * charge }
      bank += near * (0.13 * (second - first) + 0.036 * rattle + 0.36 * arc)
      // The discharge lifts it clear. Stop rolling and aim through the blast.
      spin += 0.26 * kick - 0.32 * arc - lane.z / radius * smooth(h, 0, 5)
      yaw += near * (0.51 * first - 0.24 * second + 0.081 * rattle + 0.18 * kick)
      squash += 0.135 * charge - 0.064 * kick + 0.11 * land
      dent += 0.105 * (kick + abs(arc))
      lids += 0.47 * charge + 0.19 * lock - 0.21 * kick + 0.32 * abs(arc)
      squint += near * 0.24 * (first - second)
      gaze -= near * 0.087 * (first - second)
    }

    mutating func cast(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ weight: Float) {
      let t = b.age
      let focus = b.move == .leer
      let hold = weight * (1 - smooth(b.impact, 0, 16))
      let gather = pulse(t, 4, 40, 44, 69) * hold
      let charge = max(b.force, pulse(t, 29, 69, 96, 139)) * hold
      let fire = pulse(b.impact, 0, 4, 7, 21)
      let snap = pulse(t, 72, 88, 93, 120) * hold
      offset.z -= 0.106 * gather
      offset.x += near * 0.079 * charge
      yaw += near * (0.43 * gather - 0.19 * snap + 0.18 * fire)
      squash += 0.095 * gather - 0.047 * snap + 0.104 * fire
      let rest = smooth(b.impact, 5, 31)
      spin += 0.55 * stage.tilt * (1 - rest) - 0.28 * fire
      lids += (focus ? 0.53 : 0.29) * charge - 0.17 * snap + 0.31 * fire
      squint += near * (0.24 * gather - 0.14 * snap)
      gaze -= near * (0.087 * gather + 0.068 * charge)
      if b.move == .rockTomb || b.move == .rockThrow {
        // The heave uses the announcement clock, which freezes on hit.
        offset -= (lane + up * stage.lift) * rest
      } else if b.move == .focusEnergy {
        // Three ratcheting intakes on Focus Energy's jets. Hold the turn
        // briefly after the third pulse.
        let lock = pulse(t, 108, 129, 151, 192) * hold
        yaw += near * 1.27 * lock
        for j in 0..<3 {
          let start = 46 + 24 * Float(j)
          let push = hop(t, start - 2, start + 14) * hold * (0.6 + 0.2 * Float(j))
          bank += near * (j == 1 ? -0.39 : 0.39) * push
          squash -= 0.073 * push
          lids += 0.44 * push
        }
      } else if b.status && !focus && !b.targetsSelf {
        // Each outgoing ring kicks the shell the other way.
        for j in 0..<3 {
          let kick = hop(t, 59 + 24 * Float(j), 75 + 24 * Float(j)) * hold
          offset.z -= 0.078 * kick
          dent += 0.095 * kick
          lids += 0.36 * kick
        }
      }
    }

    mutating func dash(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ weight: Float) {
      let stay = 1 - smooth(b.impact, 0, 24)
      let rush = b.dash * weight
      spin += (2 * .pi - 1.73 / radius) * rush
      bank -= near * 0.36 * hop(b.performanceAge, 84, 131) * weight * stay
      squash += 0.45 * stage.action.x * weight * stay + 0.079 * b.landing
      dent += 0.13 * pulse(b.impact, 0, 3, 4, 10)
      lids += 0.41 * b.load * weight * stay + 0.29 * rush
      if !b.missed && (b.move == .quickAttack || b.move == .pound) {
        // Both approaches hold their endpoint until the HP write.
        let home = (1 - weight) * (1 - smooth(b.impact, 0, 7))
        offset -= lane * (home + smooth(b.impact, 24, 36))
        offset.y += (0.54 * (1 - home) - stage.lift) * home
      }
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ weight: Float) {
      let t = b.age
      let h = b.impact
      if b.missed {
        let dodge = pulse(t, 49, 84, 95, 138)
        yaw -= 0.69 * dodge
        spin -= 0.32 * dodge
        squash += 0.097 * pulse(t, 89, 96, 97, 109)
        squint += near * 0.38 * dodge
        return
      }
      let ready = b.targetsSelf ? 0 : smooth(b.performanceAge, 36, 104)
      let release = b.status ? smooth(t, b.statusDuration - 17, b.statusDuration - 1) : smooth(h, 6, 23)
      let pressure = b.targetsSelf ? 0 : b.pressure * (1 - release)
      if b.status { offset -= lane * release }
      let brace = ready * weight * (1 - smooth(h, 0, 9))
      offset.z += 0.065 * brace
      yaw += near * (0.18 * brace + 0.22 * pressure)
      squash += 0.04 * brace + 0.08 * pressure
      lids += 0.19 * brace + 0.39 * pressure
      squint += near * 0.125 * brace
      if b.move == .absorb || b.move == .stringShot {
        let strain = sin((t + max(0, h)) * 0.49) * pressure
        bank += near * 0.084 * strain
        gaze += near * 0.11 * strain
      }
      // Sample the same contact envelopes as the stage. These include the
      // delayed blade, alternating palms, each seed and both kicks. A
      // defender can still be airborne well after the flash has faded.
      let shock = min(1, 3.5 * stage.flash) * smooth(h, 0, 2) * (1 - smooth(h, 28, 34))
      let crush = b.move == .rockTomb || b.move == .pound || b.move == .rockSmash
      let reel = min(1, stage.lift * 4.3) * smooth(h, 0, 6) * (1 - smooth(h, 26, 37))
      let catchUp = pulse(h, 13, 17, 18, 24)
      let land = pulse(h, 31, 35, 35, 37)
      let lean = stage.tilt * (b.status ? 1 - release : 1 - smooth(h, 24, 37))
      spin += lean * 0.75 + (crush ? 0.41 : -0.195) * shock + 0.16 * catchUp
      bank += stage.action.z + near * (0.35 * shock + 0.38 * reel - 0.21 * catchUp)
      yaw += near * (0.32 * shock + 0.34 * reel - 0.26 * catchUp)
      dent += (crush ? 0 : 0.119) * shock
      squash += (crush ? 0.174 : -0.052) * shock + 0.098 * catchUp + 0.072 * land
      lids += 0.89 * shock + 0.47 * reel - 0.18 * catchUp + 0.23 * land
      if b.knockout {
        // Lose the balancing impulse. Tip past the resting angle, rock
        // back once and stay on the side until the recall swallows it.
        let drop = b.move == .vitalThrow ? h - 10 : h
        let fall = smooth(drop, 10, 29)
        let tip = pulse(drop, 19, 27, 28, 34) - 0.37 * pulse(drop, 29, 35, 36, 42)
        bank *= 1 - fall
        twist += (1.41 + 0.37 * tip) * fall
        spin += (0.14 - spin) * fall
        yaw += ((near < 0 ? -1.02 : 0.49) - yaw) * fall
        offset.x -= near * 0.126 * fall
        squash += (0.065 + 0.083 * tip - squash) * fall
        lids += 1.5 * smooth(h, 3, 10)
      }
    }

    mutating func celebrate(_ t: Float, staged: Bool) {
      let load = pulse(t, 0, 10, 11, 15)
      let leap = hop(t, 13, 39)
      let flick = smooth(t, 13, 39)
      let bounce = hop(t, 43, 56)
      let thud = pulse(t, 36, 40, 41, 46) + 0.46 * pulse(t, 54, 57, 58, 63)
      let proud = pulse(t, 33, 49, 60, 80)
      // MoveFinish already lifts the winning partner and turns it toward
      // its trainer. Wild wins and the opposing winner supply their own hop.
      offset.y += (staged ? 0.033 : 0.29) * leap + 0.074 * bounce
      offset.z += 0.086 * proud - 0.052 * load
      twist += near * (2 * .pi * flick - 0.28 * load + 0.25 * thud - 0.17 * bounce)
      yaw += near * (0.31 * load + 0.51 * leap + (staged ? -0.11 : 0.37) * proud)
      squash += 0.115 * load - 0.068 * leap + 0.158 * thud - 0.039 * bounce
      lids += 0.52 * load - 0.2 * leap + 0.75 * thud + 0.22 * proud
      squint += near * 0.34 * proud
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 100, joints.count == 27, joints[0].name == "Shell",
      joints[1].name == "LBrow1", joints[13].name == "LPupil", joints[26].name == "RPupil"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    var victory = cheer
    var stage = Pose(position: .zero, yaw: 0)
    beat?.apply(&stage, actor: side)
    let along = V2(0.8, -0.6) * side
    let lane = V(dot(stage.position, V2(along.y, -along.x)), 0, dot(stage.position, along))
    var m = Motion(near: -side)
    var busy: Float = 0
    if let b = beat {
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end)
      busy = smooth(b.age, 0, 16) * weight * (1 - smooth(b.impact, 19, 37))
      if b.side != side {
        m.react(b, stage, lane, weight)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 10)) }
      } else {
        if b.move == .bide {
          m.bide(b, lane, weight)
        } else if b.move == .tackle {
          m.tackle(b, lane, weight)
        } else if b.ranged {
          m.cast(b, stage, lane, weight)
        } else {
          m.dash(b, stage, lane, weight)
        }
        if b.knockout && (!hero || event.finish == nil) {
          victory = max(0, (b.impact - 35) * 1.5)
        }
      }
    } else if event.inBattle {
      let entry = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
      let settle: Float = hero ? 7 : 23
      if entry >= (hero ? -27 : -25) && entry < settle {
        m.arrive(entry, settle)
        busy = 1 - smooth(entry, 0, settle)
      }
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 12, 59, 80))
    }
    m.idle(event.tick, 1 - busy)

    // In the attack lane a positive pitch advances +Z and a positive bank
    // rolls toward -X. Rotate first, then compress along the floor normal
    // and the impact axis, preserving volume even midway through a flip.
    let path = lane + m.offset
    let pitch = m.spin + path.z / radius
    let roll = m.bank - path.x / radius
    let yaw = stage.yaw + m.yaw + (hero ? -0.53 : 0.16)
    let aim = Q(angle: yaw, axis: up) * Q(angle: m.twist, axis: forward)
    let turn = Q(angle: roll, axis: forward) * Q(angle: pitch, axis: right) * aim
    let height = 1 - m.squash
    let depth = (1 - m.dent) / sqrt(height)
    let scale = V(1 / (depth * height), height, depth)
    var center = m.offset
    center.y += support(turn) * height
    // Metal applies the stage pitch about the floor after skinning. Undo
    // that frame here so the ball pivots about its center on every side.
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    let tilt = stage.tilt + 0.12 * (crouch - spring)
    let undo = Q(angle: -tilt, axis: right) * Q(angle: -stage.yaw, axis: up)
    let pivot = joints[0].pivot
    func column(_ axis: V) -> SIMD4<Float> { SIMD4(undo.act(scale * turn.act(axis)), 0) }
    let shell = simd_float4x4(columns: (
      column(right), column(up), column(forward), SIMD4(undo.act(center - scale * turn.act(pivot)), 1)
    ))
    var result = [shell]
    result.reserveCapacity(joints.count)
    func append(_ q: Q) {
      var delta = simd_float4x4(q)
      delta.columns.3 = SIMD4(pivot - q.act(pivot), 1)
      result.append(shell * delta)
    }
    for sign: Float in [1, -1] {
      let close = max(-0.24, min(0.975, m.lids + sign * m.squint))
      for direction: Float in [1, -1] {
        for i in 1...6 { append(Q(angle: direction * 0.04 * Float(i) * close, axis: right)) }
      }
      let look = max(-0.135, min(0.135, m.gaze + side * 0.042))
      append(Q(angle: look * (1 - smooth(close, 0.5, 0.85)), axis: up))
    }
    return result
  }
}
