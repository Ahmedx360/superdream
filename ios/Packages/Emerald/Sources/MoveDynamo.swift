import simd

// The leader and the shoulder can both wait short of the target. Only the
// HP edge starts the last few ticks of travel, even on a very early result.
private let shockDrop: Float = 4
private let sparkRun: Float = 6

extension BattleBeat {
  func poseDynamo(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let motion: Pose
    switch move.rawValue {
    case "thunder shock": motion = casting ? conduct(h) : groundedShock(h - shockDrop)
    case "spark": motion = casting ? sparkDash(h) : sparkRecoil(h - sparkRun)
    default: return false
    }
    // Local +Z is forward, +X is the fighter's left.
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.tilt += motion.tilt
    p.yaw += motion.yaw
    p.lift += motion.lift
    p.action += motion.action
    p.flash += motion.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  fileprivate var dynamoHold: Float { 1 - smooth(age, 212, 263) }

  // Fold, rock back onto the heels, then hammer the forefeet down. The
  // small second kick is the current coming back up the channel.
  fileprivate func conduct(_ h: Float) -> Pose {
    let t = performanceAge
    let open = smooth(h, 0, shockDrop)
    let coil = timeline.envelope(.announce, 5, 34, 39, 62) * (1 - open)
    let brace = smooth(t, 35, 73) * dynamoHold * (1 - open)
    let pull = brace * (0.86 + 0.14 * cos((t - 74) * 0.17))
    let stamp = open * (1 - smooth(h, 7, 18))
    let kick = smooth(h, 6, 11) * (1 - smooth(h, 12, 22))
    let step = smooth(h, 13, 30)
    let hop = 4 * step * (1 - step)
    let catchFoot = smooth(h, 25, 30) * (1 - smooth(h, 30, 37))
    var p = Pose(position: .zero, yaw: -0.22 * coil + 0.12 * pull - 0.09 * kick)
    p.position.y = -0.11 * coil - 0.16 * pull + 0.22 * open * (1 - step) - 0.08 * kick
    p.tilt = 0.16 * coil - 0.19 * pull + 0.21 * stamp - 0.23 * kick + 0.07 * catchFoot
    p.action.x = 0.21 * coil + 0.055 * brace + 0.18 * stamp + 0.14 * catchFoot
    p.action.y = 0.35 * kick
    p.action.z = 0.069 * coil - 0.045 * pull
    p.lift = 0.42 * abs(p.tilt) + 0.093 * hop
    p.flash = 0.085 * pull + 0.19 * stamp
    return p
  }

  fileprivate func groundedShock(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: age, hit: t)
    let pin = cue.envelope(.hit, 0, 2, 3, 7)
    let jolt = cue.envelope(.hit, 3, 7, 8, 14)
    let echo = cue.envelope(.hit, 10, 13, 14, 20)
    let land = cue.envelope(.hit, 14, 18, 19, 26)
    let u = min(1, max(0, (t - 3) / 14))
    let hop = 4 * u * (1 - u)
    let back = smooth(t, 19, 32)
    var p = Pose(position: .zero, yaw: 0.17 * jolt - 0.13 * echo)
    p.position.y = -0.24 * u * (2 - u) * (1 - back)
    p.position.x = 0.066 * jolt - 0.042 * echo
    p.action.x = 0.24 * pin + 0.13 * echo + 0.18 * land
    p.action.z = -0.14 * jolt + 0.11 * echo
    p.tilt = 0.12 * pin - 0.29 * jolt + 0.08 * echo + 0.12 * land
    p.lift = 0.052 * (pin + land) + 0.225 * hop + 0.26 * back * (1 - back)
    p.flash = 0.43 * pin + 0.22 * jolt + 0.25 * echo
    return p
  }

  // A stutter step across the line sets up an inside shoulder check. Keep
  // speed through contact, crush for two ticks, then kick off in reverse.
  fileprivate func sparkDash(_ h: Float) -> Pose {
    let t = performanceAge
    let u = min(1, max(0, h / sparkRun))
    let drive = u * u * (2 - u)
    let load = timeline.envelope(.announce, 4, 28, 34, 55) * (1 - drive)
    let approach = smooth(t, 36, 77)
    let stride = min(1, max(0, (t - 36) / 41))
    let bound = 4 * stride * (1 - stride) * (1 - drive)
    let hold = approach * dynamoHold * (1 - drive)
    let wind = hold * (0.76 + 0.24 * cos((t - 78) * 0.16))
    let circle = smooth(t, 86, 128) * hold
    let crush = smooth(h, sparkRun, 8) * (1 - smooth(h, 9, 15))
    let back = min(1, max(0, (h - 9) / 18))
    let hop = 4 * back * (1 - back)
    let lean = drive * (1 - smooth(h, 8, 15))
    let catchFoot = smooth(h, 24, 28) * (1 - smooth(h, 29, 37))
    // Glance across the far shoulder. Long muzzles pass beside each other
    // and the near flank stays visible through the change of direction.
    let yaw = -0.24 * load + 0.31 * wind - 0.37 * circle + 0.16 * lean - 0.24 * hop
    var p = Pose(position: .zero, yaw: side * yaw)
    p.position.x = side * (-0.18 * bound + 0.08 * hold + 0.23 * circle)
    p.position.x += side * (0.54 * drive * (1 - back) + 0.14 * hop)
    p.position.y = 0.48 * hold - 0.15 * load - 0.072 * wind + 0.14 * circle
    p.position.y += 1.35 * drive * (1 - back) + 0.086 * crush - 0.049 * catchFoot
    p.action.x = 0.22 * load + 0.17 * wind + 0.19 * crush + 0.21 * catchFoot
    p.action.y = 0.58 * bound + 0.42 * hop
    p.action.z = side * (0.13 * bound - 0.087 * wind - 0.12 * lean + 0.12 * hop)
    p.tilt = 0.13 * load + 0.12 * wind + 0.21 * lean - 0.21 * hop + 0.09 * catchFoot
    p.lift = 0.44 * abs(p.tilt) + 0.26 * abs(p.action.z)
    p.lift += 0.17 * bound + 0.36 * u * (1 - u) + 0.21 * hop
    p.flash = 0.085 * wind + 0.21 * lean
    return p
  }

  fileprivate func sparkRecoil(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: age, hit: t)
    let check = cue.envelope(.hit, 0, 2, 3, 8)
    let skip = min(1, max(0, (t - 1) / 13))
    let arc = 4 * skip * (1 - skip)
    let twist = cue.envelope(.hit, 3, 9, 10, 18)
    let plant = cue.envelope(.hit, 11, 15, 16, 22)
    let home = smooth(t, 17, 30)
    let hop = 4 * home * (1 - home)
    var p = Pose(position: .zero, yaw: -0.34 * twist + 0.13 * hop)
    p.position.y = -(0.11 * check + 0.51 * skip * (2 - skip)) * (1 - home)
    p.position.x = side * (0.14 * twist - 0.045 * hop)
    p.tilt = -0.16 * check - 0.25 * arc + 0.125 * plant - 0.08 * hop
    p.action.x = 0.19 * check + 0.22 * plant
    p.action.z = 0.16 * arc - 0.08 * hop
    p.lift = 0.072 * check + 0.26 * arc + 0.056 * plant + 0.125 * hop
    p.flash = 0.38 * check + 0.16 * twist
    return p
  }
}

extension BattleInk {
  mutating func drawDynamo(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "thunder shock":
      if !beat.missed { thunderShock(beat, root, target, axis, view) }
    case "spark":
      if !beat.missed { spark(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  // BattleInk supplies a translated root and a pitched, yawed chest. Take
  // out that chest offset once for planted lights and detached fragments.
  private func dynamoRest(_ target: V, _ p: Pose, _ axis: V) -> V {
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let facing = axis * cos(p.yaw) + left * sin(p.yaw)
    let pitch = up * (cos(p.tilt) - 1) + facing * sin(p.tilt)
    return target - left * p.position.x - axis * p.position.y - up * p.lift - pitch * 0.52
  }

  // Follow the same squash, bank, pitch and yaw order as the creature pass.
  private func dynamoSocket(_ p: Pose, _ axis: V, _ local: V) -> V {
    let up = V(0, 1, 0)
    let spread = 1 + 0.31 * p.action.x
    let v = local * V(spread, 1 - p.action.x, spread)
    let bank = simd_quatf(angle: p.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: p.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: p.yaw, axis: up)
    let q = (yaw * pitch * bank).act(v)
    return cross(up, axis) * q.x + up * q.y + axis * q.z
  }

  // Sweep a tapered, octagonal conductor. Ink reads scene depth without
  // writing it, so emit just the four near facets. Join at the bisectors
  // to keep the hot ridge continuous even at the sharp lightning elbows.
  mutating func filament(
    _ path: [V], _ view: V, _ radius: Float, cold: Bool = false,
    from: Float = 0, to: Float = 1
  ) {
    guard radius > 0.001, to > from else { return }
    let last = path.count - 1
    let start = from * Float(last)
    let end = to * Float(last)
    guard end - start > 0.001 else { return }
    let edge = cold ? C(0.10, 0.04, 0.63, 1) : C(0.86, 0.12, 0.006, 1)
    let seam = cold ? C(0.16, 0.75, 1, 1) : C(1, 0.75, 0.016, 1)
    let core = cold ? C(0.92, 1, 1, 1) : C(1, 1, 0.96, 1)
    var prior = (V.zero, V.zero, V.zero, V.zero, V.zero)
    var normal = V.zero
    for i in Int(start)...Int(ceilf(end)) {
      let u = min(end, max(start, Float(i)))
      let j = min(Int(u), last - 1)
      let center = path[j] + (path[j + 1] - path[j]) * (u - Float(j))
      let tangent = path[min(last, i + 1)] - path[max(0, i - 1)]
      let crossSection = cross(tangent, view)
      if length_squared(crossSection) > 1e-9 {
        normal = normalize(crossSection) * (dot(normal, crossSection) < 0 ? -1 : 1)
      } else if i == Int(start) {
        normal = normalize(cross(view, abs(view.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)))
      }
      let f = (u - start) / (end - start)
      let taper = (0.13 + 0.87 * smooth(f, 0, 0.21)) * (1 - 0.94 * smooth(f, 0.69, 1))
      let r = radius * taper * (i.isMultiple(of: 2) ? 1 : 0.78)
      let w = normal * r
      let face = cross(normal, tangent)
      let depth = length_squared(face) > 1e-9 ? normalize(face) : view
      let ridge = depth * (dot(depth, view) < 0 ? -r : r)
      let a = center - w
      let b = center - w * 0.57 + ridge * 0.79
      let c = center + ridge
      let d = center + w * 0.57 + ridge * 0.79
      let e = center + w
      if i > Int(start) {
        quad(prior.0, a, b, prior.1, edge, seam)
        quad(prior.4, e, d, prior.3, edge, seam)
        quad(prior.1, b, c, prior.2, seam, core)
        quad(prior.3, d, c, prior.2, seam, core)
      }
      prior = (a, b, c, d, e)
    }
  }

  private mutating func thunderShock(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let hit = h - shockDrop
    guard hit < 32 else { return }
    let t = beat.performanceAge
    let clock = t + max(0, h)
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let caster = beat.conduct(h)
    let rest = dynamoRest(target, beat.groundedShock(hit), -axis)
    let mark = rest - axis * 0.21 + up * 0.29
    let load = smooth(t, 6, 51) * beat.dynamoHold
    let fire = smooth(h, 0, shockDrop)
    let live = load + (1 - load) * fire
    let draw = live * (1 - smooth(hit, 2, 9))
    let flick = sin(clock * 0.49)
    let tint = C(1, 0.74, 0.075, 1)

    if draw > 0 {
      // Two paths climb from the turf, meet above the face, then feed a
      // stepped leader across the gap. Its last elbow waits clear of the head.
      let horn = root + dynamoSocket(caster, axis, V(0, 0.85, 0.42))
      let joint = horn + up * (0.17 + 0.08 * load) + axis * 0.14
      for s: Float in [-1, 1] {
        let side = left * s
        let cheek = root + dynamoSocket(caster, axis, V(0.31 * s, 0.57, 0.24))
        let foot = V(root.x, 0.057, root.z) + side * 0.58 - axis * 0.16
        let elbow = cheek + side * (0.22 + 0.062 * s * flick) - up * 0.10
        let path = [
          foot, foot + up * 0.17 - side * 0.13, elbow - axis * 0.26, elbow, cheek,
          cheek + up * 0.19 + side * 0.12, horn - axis * 0.10 + side * 0.22, joint,
        ]
        let flow = 0.5 + 0.5 * cos(clock * 0.23 + s * 1.57)
        let reach = min(1, live * 1.6 + fire)
        filament(path, view, draw * (0.024 + 0.022 * flow), cold: true, to: reach)
        let head = min(reach, flow * 1.35)
        filament(path, view, 0.036 * draw, from: max(0, head - 0.38), to: head)
        let whisker = cheek + side * 0.18 + axis * (0.18 + 0.11 * flow)
        filament(
          [cheek, whisker, whisker - axis * 0.07 + up * 0.14, cheek + axis * 0.53 + up * 0.23],
          view, 0.032 * draw * flow)
      }

      let crown = mark + up * (0.88 + 0.044 * flick) - axis * 0.09
      let span = crown - joint
      let kink = left * (0.23 + 0.07 * cos(clock * 0.31))
      let channel = [
        joint, joint + span * 0.26 + up * 0.085 - kink * 0.5,
        joint + span * 0.22 + up * 0.22, joint + span * 0.59 + up * 0.08 + kink,
        joint + span * 0.51 + up * 0.26 + kink * 0.32,
        joint + span * 0.78 + up * 0.14 - kink, crown,
        crown - up * 0.32 - axis * (0.23 + flick * 0.04),
        mark + up * 0.46 + left * 0.14 + axis * 0.095, mark,
      ]
      let advance = smooth(t, 42, 112) * beat.dynamoHold
      let leader = (6 * advance + (9 - 6 * advance) * fire) / 9
      let fade = smooth(hit, 0, 8)
      let pulse = (clock * 0.033).truncatingRemainder(dividingBy: 1)
      for i in [2, 4, 6] {
        let f = Float(i) / 9
        let fork = channel[i]
        let side = left * (i == 4 ? beat.side : -beat.side)
        let out = side * 0.47 + axis * (i == 6 ? 0.52 : 0.18)
        let grow = smooth(leader, f, f + 0.11) * (1 - smooth(fade, f - 0.2, f))
        let twig = fork + out * 0.55 + up * (0.13 * sin(clock * 0.37 + Float(i)))
        filament(
          [fork, twig, twig - axis * 0.14 - up * 0.11, fork + out - up * 0.30],
          view, 0.031 * draw * grow, cold: i != 4)
      }
      filament(channel, view, draw * (0.035 + 0.008 * flick), cold: true, from: fade, to: leader)
      let tip = min(leader, pulse * 0.91)
      filament(channel, view, 0.027 * draw * (1 - fire), from: max(0, tip - 0.21), to: tip)
      // The white-hot return stroke climbs back against the downward flash.
      let tail = max(fade, 0.67 * (1 - smooth(hit, 0, 3)))
      filament(channel, view, draw * (0.047 + 0.027 * fire), from: tail, to: leader)
      if hit < 0 {
        illuminate(Impact(tint: tint))
        bend(axis, C(horn, draw * (0.13 + 0.052 * flick) * (1 - fire)))
      }
    }
    guard hit >= 0 else { return }
    illuminate(
      Impact(source: C(mark, hit + 1), impulse: C(axis * 0.28 - up * 0.96, 0.83), tint: tint))

    // Short upward streamers spring from the strike point first. Their
    // roots break loose as the longer discharge runs down the shoulders.
    if hit < 7 {
      let rise = smooth(hit, 0, 3)
      let cut = smooth(hit, 1, 7)
      for i in 0..<5 {
        let a = Float(i) * 2.4
        let out = axis * cos(a) + left * sin(a)
        let reach = out * (0.38 + 0.31 * rise)
        let elbow = mark + reach * 0.69 + up * (0.21 + 0.14 * rise)
        let tip = mark + reach + up * (0.46 + 0.22 * cos(a * 3) + 0.19 * rise)
        filament(
          [mark, elbow, elbow - out * 0.13 + up * 0.09, tip],
          view, 0.044 * (1 - cut), cold: i == 1, from: cut)
      }
    }

    // The upper ends ride the recoil. The three earths stay where they
    // landed. Each one sends a low fork and its own crease through the grass.
    var fronts = [C]()
    for i in 0..<3 {
      let delay: Float = i == 0 ? 0 : i == 1 ? 1.7 : 9
      let dt = hit - delay
      let u = smooth(dt, 0, 4)
      let fade = smooth(dt, 5, 12)
      let run = smooth(dt, 4, 16)
      let dir = i == 2 ? axis : left * (i == 0 ? 1 : -1) - axis * 0.24
      let foot = V(rest.x, 0.069, rest.z) + dir * 0.62
      let front = foot + (axis * 0.61 + dir * 0.36) * run
      fronts.append(C(front, 1.96 * run * (1 - run)))
      let flank = target + dir * (0.52 + 0.067 * sin(dt * 1.28))
      let joint = flank + up * 0.26
      let knee = foot + up * 0.31 - dir * 0.16
      let line = [
        target + up * 0.35 - axis * 0.19, joint - dir * 0.13 + up * 0.19, joint,
        flank - axis * 0.19, flank + dir * 0.14 - up * 0.095, knee, foot,
      ]
      filament(
        line, view, (0.048 + 0.013 * cos(dt * 1.54)) * (1 - fade),
        cold: i == 2, from: fade, to: u)
      for s: Float in [-1, 1] {
        let offset = cross(up, dir) * s
        let step = foot + dir * 0.23 + offset * 0.11
        filament(
          [foot, step, step - dir * 0.06 + offset * 0.15, foot + dir * 0.55 + offset * 0.32],
          view, 0.029 * (1 - run), cold: s < 0, from: smooth(dt, 9, 15), to: smooth(dt, 4, 8))
      }
      spatter(foot, dir, view, dt - 4, count: 6, strength: 0.64)
    }
    bend(axis, fronts[0], fronts[1], fronts[2])
  }

  private mutating func spark(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let hit = h - sparkRun
    guard hit < 31 else { return }
    let t = beat.performanceAge
    let clock = t + max(0, h)
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let caster = beat.sparkDash(h)
    let start = root - axis * caster.position.y - left * caster.position.x - up * caster.lift
    let rest = dynamoRest(target, beat.sparkRecoil(hit), -axis)
    let mark = rest - axis * 0.48 + left * (0.18 * beat.side) + up * 0.11
    let first = beat.timeline.envelope(.announce, 6, 23, 27, 43)
    let second = smooth(t, 32, 63) * beat.dynamoHold
    let run = smooth(h, 0, sparkRun)
    let store = (0.75 * first + second) * (1 - run) + run
    let charge = store * (1 - smooth(hit, 1, 8))
    let gold = C(1, 0.56, 0.044, 1)

    if charge > 0 {
      // Two opposed currents climb from the feet, chase across the
      // shoulder and ground again. On launch, break the ground connection
      // and drive both leaders into the near side of the target.
      let shoulder = root + dynamoSocket(caster, axis, V(0, 0.68, 0.43))
      let point = shoulder + (mark - shoulder) * (run * run)
      let coil = 0.5 + 0.5 * sin(clock * 0.29)
      for s: Float in [-1, 1] {
        let flank = left * s
        let pulse = s > 0 ? coil : 1 - coil
        let leap = smooth(pulse, 0.13, 0.83)
        let hip = root + dynamoSocket(caster, axis, V(s * 0.30, 0.47, -0.12))
        let foot = V(root.x, 0.089, root.z) + flank * (0.29 + 0.045 * leap) - axis * 0.052
        let arc = hip + flank * (0.12 + 0.11 * leap)
        let flick = sin(clock * 0.54 + s * 2.2)
        let crest = arc + up * (0.21 + 0.21 * leap) - axis * (0.11 + 0.052 * flick)
        let ridge = point + flank * 0.31 - up * (0.18 + 0.07 * flick)
        let skid = foot + up * (0.20 + 0.30 * run) - axis * (0.06 + 0.34 * run)
        let spark = foot + (skid - foot) * run - axis * (0.25 * run)
        let elbow = crest + (ridge - crest) * (0.46 + 0.07 * flick)
        let peel = smooth(hit, 0.6 + s * 0.6, 5.2 + s * 0.6)
        let form = min(1, charge * 1.52 + run)
        let width = charge * (0.016 + 0.017 * leap + 0.022 * run)
        let path = [
          spark, skid + flank * 0.07, skid + axis * 0.14 - up * 0.071,
          arc - axis * 0.19, arc - up * 0.10, crest,
          elbow - up * 0.11, elbow + up * (0.069 + 0.051 * leap), ridge, point,
        ]
        filament(path, view, width, from: peel, to: form)
        let hot = smooth(form, 0.52, 0.75) * (1 - smooth(peel, 0.31, 0.54))
        let tine = crest - axis * 0.16 + up * (0.09 + 0.053 * leap)
        let fork = [crest, tine, tine + axis * 0.043 + up * 0.084, tine - axis * 0.21 + up * 0.11]
        filament(fork, view, width * 0.60 * hot, cold: true, to: 0.61 + 0.39 * leap)
        let crackle = smooth(pulse, 0.48, 0.97) * (1 - run)
        let toe = foot + axis * 0.17 + flank * 0.06
        filament(
          [foot, toe, toe - flank * 0.12, foot + axis * 0.37],
          view, charge * crackle * 0.031)
      }
      if hit < 0 {
        illuminate(Impact(tint: gold))
        let stamp = beat.timeline.envelope(.announce, 63, 77, 79, 93) * (1 - run)
        let skid = smooth(h, 0, 4) * (1 - smooth(h, 4, 8))
        bend(axis, C(point, 0.17 * charge + 0.49 * skid), C(root, 0.39 * stamp))
      }
    }
    if t >= 36 {
      spatter(start, -axis, view, clock - 36, count: 8, strength: 0.49, grass: true)
    }
    // Scatter a few blades under the leading foot, leaving the print
    // behind before the field closes up around the fighters.
    if h >= 0 && h < sparkRun {
      let launch = beat.sparkDash(0)
      let track = start + axis * launch.position.y + left * launch.position.x
      spatter(track, -axis, view, h, count: 8, strength: 0.23, grass: true)
    }
    guard hit >= 0 else { return }
    illuminate(
      Impact(source: C(mark, hit + 1), impulse: C(normalize(axis + up * 0.24), 1.03), tint: gold))

    // The charge spills across the defender's shoulders and drains
    // through the grass. Keep the earth contacts fixed through recoil.
    let split = smooth(hit, 0, 6)
    let drag = smooth(hit, 3, 13)
    for s: Float in [-1, 1] {
      let side = left * s
      // Squeeze a pair of hot barbs out across the collision plane, then
      // rake them backwards with the counter-motion of the attacking body.
      if hit < 6 {
        let shear = smooth(hit, 0, 6)
        let rake = side * (0.52 + shear * 0.31) - axis * (0.14 + 0.37 * shear)
        let spur = mark + rake * 0.57
        let tip = mark + rake + up * (0.28 + 0.13 * s)
        filament([mark, spur + up * 0.19, spur, tip], view, 0.069 * (1 - shear), from: shear)
        filament(
          [mark, spur - up * 0.19, spur + axis * 0.15, mark + rake - up * 0.37],
          view, 0.043 * (1 - shear), cold: true, from: shear)
      }
      let ridge = target + side * (0.41 + 0.065 * split) - axis * 0.10
      let peak = ridge + up * (0.11 + 0.17 * s * beat.side)
      let foot = V(rest.x, 0.085, rest.z) + side * 0.53 + axis * 0.09
      let ankle = foot + up * 0.22
      let path = [
        mark, mark + side * 0.24 + up * 0.17, peak - side * 0.07, peak + up * 0.13,
        ridge + axis * 0.12, ridge - axis * 0.07, ankle + side * 0.08, ankle, foot,
      ]
      filament(path, view, 0.057 - 0.033 * drag, from: drag, to: split)
      let jet = foot + side * 0.18 + up * 0.09
      filament(
        [foot, jet, jet - axis * 0.17, foot + side * 0.34 + axis * 0.15],
        view, 0.039 * (1 - drag), cold: true, from: smooth(hit, 9, 15), to: smooth(hit, 5, 9))
    }
    spatter(mark, axis, view, hit, count: 16, strength: 0.78)
    let plow = smooth(hit, 0, 16)
    let crest = mark + axis * (1.47 * plow)
    let width = left * (0.21 + 0.47 * plow)
    let energy = 2.38 * plow * (1 - plow)
    let heel = smooth(h, 24, 28) * (1 - smooth(h, 29, 36))
    let push = 0.415 * (1 - smooth(hit, 0, 5))
    let foot = mark + (start - mark) * smooth(hit, 5, 17)
    bend(axis, C(crest - width, energy), C(crest + width, energy), C(foot, push + 0.47 * heel))
    spatter(start, -axis, view, h - 26, count: 6, strength: 0.38, grass: true)
  }

  // Sawn grass rolls broadside. The much faster embers fly point first,
  // bounce once at the turf and lose most of their heat on that bounce.
  private mutating func spatter(
    _ origin: V, _ direction: V, _ view: V, _ age: Float, count: Int,
    strength: Float = 1, grass: Bool = false
  ) {
    guard age > 0, age < 30 else { return }
    let up = V(0, 1, 0)
    let left = cross(up, direction)
    for i in 0..<count {
      let k = Float(i)
      let t = age - 0.69 * Float(i % 4) * strength
      let flight = (10 + 6 * abs(cos(k * 3.78))) * strength
      let bounce = max(0, t - flight) / (flight * 0.39)
      guard t > 0, bounce < 1, !grass || bounce == 0 else { continue }
      let u = min(1, t / flight)
      let angle = k * 2.4
      let lateral = sin(angle)
      let out = direction * (0.49 + 0.67 * cos(angle)) + left * lateral
      let path = out * ((grass ? 0.66 : 1.13) * strength)
      let peak = (0.19 + 0.47 * abs(sin(k * 5.17))) * strength
      let floor: Float = 0.047
      let dy = floor - origin.y
      let y = dy * u + 4 * peak * (u * (1 - u) + 0.16 * bounce * (1 - bounce))
      let pos = origin + path * (u + 0.20 * bounce) + up * y
      let heat =
        smooth(t, 0, 1.5) * (grass ? 1 - smooth(u, 0.61, 1) : 1 - smooth(u + bounce, 0.56, 2))
      let r = heat * (grass ? 0.035 : 0.028) * (0.72 + 0.28 * strength)
      guard r > 0.001 else { continue }
      let across = normalize(cross(out, up))
      let spin = angle + u * 8.4
      let velocity =
        bounce > 0
        ? path * 0.20 + up * (0.64 * peak * (1 - 2 * bounce))
        : path + up * (dy + 4 * peak * (1 - 2 * u))
      let along = grass ? normalize(out) * cos(spin) + up * sin(spin) : normalize(velocity)
      let keel = cross(along, across)
      let reach = min(r * (grass ? 2.9 : 5.6 - 3.5 * u), (pos.y - 0.009) / max(0.01, abs(along.y)))
      let tail = pos - along * reach
      let tip = pos + along * (0.47 * reach)
      let dark = grass ? C(0.061, 0.23, 0.021, 1) : C(0.94, 0.18, 0.008, 1)
      let light = grass ? C(0.62, 0.94, 0.105, 1) : C(1, 0.93, 0.047, 1)
      let hot = grass ? C(0.95, 1, 0.39, 1) : C(1, 1, 0.89, 1)
      let ridge = pos + keel * (dot(keel, view) < 0 ? -r : r)
      for s: Float in [-1, 1] {
        let edge = pos + across * (s * r)
        quad(edge, tail, ridge, tip, dark, s > 0 ? hot : light)
      }
    }
  }
}
