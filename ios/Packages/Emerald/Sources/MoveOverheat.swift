import simd

// The furnace keeps rolling while the cartridge is busy. Reserve the last
// stretch of ground for the HP write, then play the four blows 6, 8, 8 apart.
private struct OverheatTiming {
  static let hits: [Float] = [3, 9, 17, 25]
  let time, heat, drive, stroke, inhale, surge, rush: Float
  let low, high, stamp, vent: Float

  init(_ beat: BattleBeat) {
    let clock = beat.timeline
    let h = clock.hit
    time = clock.age + max(0, h)
    rush = smooth(h, 0, Self.hits[0])
    let hold = 1 - smooth(clock.age, 223, 263)
    heat = smooth(clock.age, 5, 50) * hold * (1 - rush) + rush
    drive = smooth(clock.age, 50, 65) * hold * (1 - rush) + rush
    // Each fresh intake takes less time. The feet set first, the wave
    // climbs a moment later. A result can interrupt any of these strokes.
    switch clock.age {
    case ..<123: stroke = clock.phase(.announce, 76, 42)
    case ..<165: stroke = clock.phase(.announce, 123, 36)
    case ..<200: stroke = clock.phase(.announce, 165, 30)
    default: stroke = clock.phase(.announce, 200, 25)
    }
    let waiting = drive * (1 - rush)
    inhale = smooth(stroke, 0, 0.34) * (1 - smooth(stroke, 0.36, 0.64)) * waiting
    surge = smooth(stroke, 0.43, 0.72) * (1 - smooth(stroke, 0.74, 1)) * waiting
    low = clock.envelope(.hit, Self.hits[0], 5, 5, 10)
    high = clock.envelope(.hit, Self.hits[1], 11, 12, 17)
    stamp = clock.envelope(.hit, Self.hits[2], 19, 20, 24)
    vent = clock.envelope(.hit, Self.hits[3], 27, 28, 34)
  }
}

// A swept, fluted teardrop. The four points control the foot of the flame,
// the belly taking the pressure, the breaking crest and the torn tip.
private struct OverheatFlame {
  typealias V = SIMD3<Float>
  let foot, belly, crest, tip: V
  let radius, phase: Float

  init(_ foot: V, _ belly: V, _ crest: V, _ tip: V, _ radius: Float, _ phase: Float) {
    self.foot = foot
    self.belly = belly
    self.crest = crest
    self.tip = tip
    self.radius = radius
    self.phase = phase
  }
}

extension BattleBeat {
  func poseOverheat(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard move.rawValue == "overheat" else { return false }
    let fire = OverheatTiming(self)
    if !casting {
      if !missed { overheatRecoil(&p, forward, fire) }
      return true
    }

    // Load the hind feet, arch up through the first crown, then drop
    // onto the forefeet as the lowest bank of fire rolls under the chest.
    let h = impact
    let draw = timeline.envelope(.announce, 4, 31, 35, 47) * (1 - fire.rush)
    let rear = timeline.envelope(.announce, 31, 48, 50, 63) * (1 - fire.rush)
    let set = timeline.envelope(.announce, 53, 63, 64, 78) * (1 - fire.rush)
    let lean = fire.drive * (1 - smooth(h, 12, 23))
    let heave = timeline.envelope(.hit, 2, 8, 10, 17)
    let pressure = fire.heat * (1 - smooth(h, 9, 26))
    let tremor = sin(fire.time * 1.21) * pressure
    let kick = 0.54 * fire.low + 0.75 * fire.high + fire.stamp
    let skid = smooth(h, 12, 23) * (1 - smooth(h, 23, 34))
    let step = timeline.envelope(.hit, 22, 27, 27, 33)
    let spent = timeline.envelope(.hit, 27, 31, 32, 37)
    let pitch =
      0.068 * draw - 0.146 * rear + 0.012 * lean + 0.068 * set
      + 0.041 * fire.surge - 0.071 * fire.inhale + 0.072 * heave
      - 0.091 * kick - 0.13 * step + 0.12 * spent
    let bank = 0.055 * draw - 0.038 * rear + 0.027 * (fire.low - fire.high)
    let stance = 0.13 * lean + 0.066 * heave - 0.118 * draw - 0.074 * fire.inhale
    p.position += forward * (stance - 0.23 * skid - 0.04 * kick)
    p.tilt += pitch
    p.yaw += 0.23 * draw - 0.115 * rear + 0.018 * tremor + 0.068 * step
    // Span the .84 fore / .91 rear pads of the long Camerupt bind and
    // flatten the pitch between strokes to set all four feet back down.
    p.lift += 0.89 * abs(pitch) + 0.49 * abs(bank) + 0.056 * step
    p.action.x =
      0.21 * draw + 0.14 * set + 0.072 * lean + 0.081 * fire.surge
      + 0.10 * kick + 0.23 * spent
    p.action.y = 0.63 * rear + 0.27 * step + 0.24 * fire.inhale
    p.action.z = bank
    p.flash = 0.14 * pressure + 0.028 * tremor + 0.16 * set + 0.12 * fire.surge
    return true
  }

  fileprivate func overheatRecoil(_ p: inout Pose, _ forward: V2, _ fire: OverheatTiming) {
    let h = impact
    let hits = OverheatTiming.hits
    let guardUp = fire.drive * (1 - smooth(h, hits[0], 8))
    let first = min(1, max(0, timeline.phase(.hit, hits[0], hits[1] - hits[0])))
    let second = min(1, max(0, timeline.phase(.hit, hits[1], hits[2] - hits[1])))
    let flight = 4 * second * (1 - second)
    let twist = fire.low - fire.high
    // Shoulder, opposite cheek, ground pin. The last eruption breaks the
    // pin. Surviving fighters carry the return step over the crest.
    let slide = 0.054 * first * (2 - first) + 0.123 * second * (2 - second)
    let home = knockout ? 0 : smooth(h, hits[3], 36)
    let hop = 4 * home * (1 - home)
    let catchFoot = knockout ? 0 : timeline.envelope(.hit, 33, 35, 35, 37)
    let fold = knockout ? timeline.envelope(.hit, 29, 35, 41, 55) : 0
    let retreat = slide + 0.29 * smooth(h, hits[2], hits[3]) + 0.065 * smooth(h, hits[3], 29)
    let sway = 0.058 * twist + 0.092 * flight - 0.054 * hop
    p.position -= forward * (retreat * (1 - home)) + V2(forward.y, -forward.x) * sway
    p.yaw += 0.24 * twist - 0.105 * flight + 0.12 * fire.stamp - 0.14 * hop
    p.tilt +=
      -0.13 * fire.low - 0.19 * fire.high - 0.11 * flight + 0.155 * fire.stamp
      - 0.21 * fire.vent + 0.09 * catchFoot + 0.11 * fold
    p.lift +=
      0.079 * fire.low + 0.225 * flight + 0.084 * fire.stamp
      + 0.15 * fire.vent + 0.119 * hop + 0.048 * catchFoot + 0.054 * fold
    p.action.x =
      0.076 * guardUp + 0.145 * fire.low + 0.077 * fire.high
      + 0.256 * fire.stamp + 0.14 * catchFoot + 0.22 * fold
    p.action.z = -0.135 * twist + 0.071 * flight + 0.09 * fire.vent
    p.flash = 0.27 * fire.low + 0.35 * fire.high + 0.37 * fire.stamp + 0.5 * fire.vent
    if knockout {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
  }
}

extension BattleInk {
  mutating func drawOverheat(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard beat.move.rawValue == "overheat" else { return false }
    let h = beat.impact
    guard !beat.missed, h < 37 else { return true }
    let fire = OverheatTiming(beat)
    guard fire.heat > 0 else { return true }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let tint = C(1, 0.156, 0.012, 1)
    var flames = [OverheatFlame]()
    flames.reserveCapacity(40)

    // A body-wide discharge. Follow the lifted root for the upper
    // crowns but keep the foot of the rolling fire down at blade height.
    let floor = V(root.x, 0.047, root.z)
    if beat.age < 77 {
      overheatCrown(&flames, beat, fire, root, floor, axis, side)
    }
    let thrust = smooth(beat.age, 56, 99) * 0.23 + smooth(beat.age, 99, 183) * 0.16
    let reach = 0.91 + thrust + 0.086 * fire.surge - 0.13 * fire.inhale
    let waiting = floor + axis * (reach * (beat.side > 0 ? 0.84 : 1))
    let face = target - axis * (beat.side > 0 ? 0.51 : 0.32)
    let landed = h >= OverheatTiming.hits[0]
    let base = landed ? face - overheatOffset(beat, axis, side) : face - up * 0.52
    let split = smooth(h, OverheatTiming.hits[0], 12)
    let mark = V(base.x, floor.y, base.z) + axis * (0.62 * split)
    let front = waiting + (mark - waiting) * fire.rush
    let feed = fire.drive * (1 - smooth(h, 4, 14))
    if feed > 0 {
      overheatCrest(&flames, fire, front, axis, side, feed, split)
    }

    var light = Impact(tint: tint)
    var wake = C.zero
    if landed {
      for (index, start) in OverheatTiming.hits.enumerated() where h >= start {
        let age = h - start
        guard age < 15 else { continue }
        var frame = beat
        frame.contact = start
        let out: V
        let power: Float
        switch index {
        case 0:
          out = -side * 0.18 - up * 0.07
          power = 0.72
        case 1:
          out = side * 0.17 + up * 0.16
          power = 0.86
        case 2:
          out = side * 0.19 - up * 0.23
          power = 0.94
        default:
          out = .zero
          power = 1.16
        }
        let source = base + overheatOffset(frame, axis, side) + out
        let direction = normalize(axis + out * 2.2 + up * (index == 3 ? 0.61 : 0))
        light = Impact(source: C(source, age + 1), impulse: C(direction, power), tint: tint)
        let slip = min(age / 12, 1)
        let push = source + axis * (1.21 * slip * (2 - slip))
        wake = C(push, min(1, power) * (1 - slip))
        overheatBreak(&flames, index, age, source, axis, side, view)
      }
    }
    let back = root + up * 0.43 + axis * (0.17 + 0.34 * fire.drive)
    let draw = fire.heat * (1 - smooth(h, 9, 24))
    let wind = front + up * (0.38 + 0.19 * fire.surge)
    let press = 0.48 * feed + 0.24 * fire.surge
    bend(axis, C(back, 0.54 * draw + 0.24 * fire.inhale), C(wind, press), wake)
    illuminate(light)
    overheatSkin(&flames, view, side)
    // Flecks torn from the rolling edge go up in the draft. The heavier
    // pieces ejected on impact fall back to the field instead.
    for i in 0..<19 where feed > 0 {
      let k = Float(i)
      let u = (fire.time / (17 + 4 * cos(k)) + k * 0.382).truncatingRemainder(dividingBy: 1)
      let lane = sin(2.4 * k)
      let wind = side * (lane * 0.91) - axis * (0.11 + 0.49 * lane * lane)
      let rise = u * (1.53 - 0.67 * lane * lane - 0.31 * sin(k * 5))
      let p = front + wind * (0.75 + 0.51 * u) + up * (0.32 + rise) - axis * (0.55 * u * u)
      overheatScale(p, up - axis * u, side, 0.036 * feed * sin(.pi * u), k + u * 4, u * 0.6, view)
    }
    // The last counter-kick scrapes two fans of spent clinker backwards.
    // Find the skid mark once in world space, before the return step.
    if h > 21 {
      func shift(_ frame: BattleBeat) -> V {
        var p = Pose(position: .zero, yaw: 0)
        _ = frame.poseOverheat(&p, forward: V2(axis.x, axis.z), casting: true)
        return V(p.position.x, 0, p.position.y)
      }
      var plant = beat
      plant.contact = 21
      let skid = floor + shift(plant) - shift(beat)
      for i in 0..<16 {
        let k = Float(i)
        let u = (h - 21 - 0.19 * k) / (10 + 2 * cos(k))
        guard u > 0 && u < 1 else { continue }
        let rail = side * (i.isMultiple(of: 2) ? 1 : -1)
        let path = rail * (0.39 + 0.24 * cos(k)) - axis * (0.77 + 0.35 * sin(k * 3.16))
        let rise = 0.64 + 0.44 * sin(k * 7.3)
        let at = skid + rail * 0.20 + path * (u * (2 - u)) + up * (rise * u * (1 - u))
        let spin = path * (2 - 2 * u) + up * (rise * (1 - 2 * u))
        let r = 0.043 * sin(.pi * u)
        overheatScale(at, spin, side, r, k + 8 * u, 0.38 + 0.62 * u, view)
      }
    }
    return true
  }

  // Undo the .52 chest transform in BattleInk.update and sample it at
  // emission. Each impact stays in place through the defender's return.
  private func overheatOffset(_ frame: BattleBeat, _ axis: V, _ side: V) -> V {
    var p = Pose(position: .zero, yaw: 0)
    frame.overheatRecoil(&p, -V2(axis.x, axis.z), OverheatTiming(frame))
    let facing = axis * cos(p.yaw) + side * sin(p.yaw)
    let chest = V(0, cos(p.tilt), 0) - facing * sin(p.tilt)
    return V(p.position.x, p.lift, p.position.y) + chest * (0.52 * p.scale)
  }

  private mutating func overheatBreak(
    _ flames: inout [OverheatFlame], _ index: Int, _ age: Float, _ source: V,
    _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let last = index == 3
    let pin = index == 2
    let k = Float(index)
    let u = min(1, age / (last ? 11 : 10))
    let open = u * (2 - u)
    let size = max(0, sin(.pi * u))
    let count = last ? 10 : 6
    for j in 0..<count where size > 0 {
      let n = Float(j)
      let angle = n * (2 * .pi / Float(count)) + 1.7 * k + 0.69 * open
      let out = side * cos(angle) + axis * sin(angle)
      let rake = index == 0 ? -side : index == 1 ? side : axis
      let bias: Float = last ? 0.22 : pin ? 0.44 : 0.67
      let push = (out + rake * bias) * (last ? 0.72 : 0.55)
      let height: Float = pin ? 0.43 : last ? 1.58 : 0.79
      let fountain = up * (height * (0.76 + 0.28 * cos(n * 3.7)))
      let spread = push * open
      // The blast hits the ground before it climbs. Lift the torn ends
      // clear of the grass as the creature steps back through the gap.
      let dip = (pin || last) ? (source.y - 0.064) * smooth(u, 0, 0.37) : 0
      let rise = smooth(u, 0.48, 1) * (last ? 0.93 : 0.47)
      let foot = source + spread * (0.23 + 0.64 * u) + up * (rise - dip)
      let belly = foot + spread * (0.54 * size) + fountain * (0.13 * size)
      let crest = foot + (fountain * 0.60 + push * 0.30) * size
      let tip = crest + (fountain * 0.52 + cross(up, out) * 0.35 + push * 0.21) * size
      flames.append(
        OverheatFlame(foot, belly, crest, tip, (last ? 0.184 : 0.112) * size, n + age * 0.58))
    }

    // Solve the drop to blade height; the low strike throws a wider,
    // flatter skirt of clinker than the two glancing blows.
    for j in 0..<(last ? 22 : 12) {
      let n = Float(j)
      let angle = n * 2.4 + k
      let out = axis * cos(angle) + side * sin(angle)
      let life = (last ? Float(9) : 13) + 2 * sin(n * 1.39)
      let f = age / life
      guard f > 0 && f < 1 else { continue }
      let velocity = (out + axis * 0.24) * ((pin ? 0.091 : 0.061) + 0.024 * sin(3.1 * n))
      let arc = pin ? Float(0.23) : 0.51 + 0.31 * cos(4.53 * n)
      let drop = source.y - 0.039
      let y = f * (4 * arc * (1 - f) - drop)
      let point = source + velocity * age + up * y
      let tangent = velocity * life + up * (4 * arc * (1 - 2 * f) - drop)
      let radius = (0.033 + 0.013 * sin(angle)) * smooth(f, 0, 0.19) * (1 - smooth(f, 0.69, 1))
      overheatScale(point, tangent, cross(up, out), radius, n + 5.7 * f, f, view)
    }
  }

  // Tumbling scales have a dark crust, a freshly split face and a thin
  // hot edge. Cool from the tail inwards as each one rolls over.
  private mutating func overheatScale(
    _ p: V, _ velocity: V, _ side: V, _ r: Float, _ turn: Float, _ cool: Float, _ view: V
  ) {
    guard r > 0.002 else { return }
    let axis = normalize(velocity)
    let across = normalize(cross(axis, side))
    let normal = cross(across, axis)
    let width = (normal * cos(turn) + across * sin(turn)) * r
    let ridge = cross(width, axis) * 0.74
    let length = axis * (r * (2.38 - 1.39 * cool))
    let dark = C(0.52 - 0.47 * cool, 0.026, 0.016, 1)
    let coal = C(1 - 0.89 * cool * cool, 0.42 * (1 - cool), 0.011, 1)
    let hot = C(1 - 0.77 * smooth(cool, 0.69, 1), 0.95 - 0.88 * cool, 0.26 * (1 - cool), 1)
    let a = Vertex(position: p - length, color: dark)
    let b = Vertex(position: p + length, color: hot)
    let c = Vertex(position: p - width + ridge, color: coal)
    let d = Vertex(position: p + width, color: dark)
    func face(_ a: Vertex, _ b: Vertex, _ c: Vertex) {
      guard dot(cross(b.position - a.position, c.position - a.position), view) > 0 else { return }
      vertices.append(a)
      vertices.append(b)
      vertices.append(c)
    }
    face(a, c, b)
    face(b, c, d)
    face(a, b, d)
    face(a, d, c)
  }

  private func overheatCrown(
    _ flames: inout [OverheatFlame], _ beat: BattleBeat, _ fire: OverheatTiming,
    _ root: V, _ floor: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    let t = fire.time
    let hold = 1 - fire.rush
    let draw = beat.timeline.envelope(.announce, 6, 32, 39, 58) * hold
    // Eight small inlets sweep loose flame off the grass towards the
    // body. Their tips lead the twist of the three larger outbursts.
    for i in 0..<8 where draw > 0 {
      let k = Float(i)
      let angle = k * (.pi / 4) + t * 0.037
      let radial = axis * cos(angle) + side * sin(angle)
      let tangent = cross(up, radial)
      let flick = sin(t * 0.32 + k * 2.4)
      let rim = floor + radial * (1.24 - 0.41 * draw + 0.07 * flick)
      let toe = rim + tangent * 0.14 - radial * 0.16
      let height = draw * (0.59 + 0.21 * flick)
      let top = toe + (up * height + tangent * 0.24) - radial * 0.14
      let tip = top + (radial * 0.12 + up * 0.19 + tangent * 0.23) * draw
      flames.append(OverheatFlame(rim, toe + up * 0.12, top, tip, 0.081 * draw, angle + t * 0.38))
    }

    // High, waist, then turf. The last crown sweeps into the advancing
    // front while the high one is already turning over and breaking up.
    for bank in 0..<3 {
      let k = Float(bank)
      let u = beat.timeline.phase(.announce, 42 + k * 5, 25)
      guard u > 0, u < 1 else { continue }
      let size = sin(.pi * u) * hold
      let spread = u * (2 - u)
      let center = root + up * (0.83 - 0.34 * k) + axis * (0.51 * u)
      for j in 0..<8 {
        let n = Float(j)
        let angle = n * (.pi / 4) + 0.35 * k + 1.21 * u
        let out = axis * cos(angle) + side * sin(angle)
        let curl = cross(up, out)
        let phase = n * 2.4 + k + t * 0.27
        let foot = center + out * (0.29 + 0.54 * spread) + up * (u * 0.29)
        let arc = up * (0.63 + 0.21 * cos(phase)) + curl * 0.49
        let belly = foot + (out * 0.47 + up * 0.063) * size
        let crest = foot + (out * 0.24 + arc) * size
        let tip = foot + (arc + up * 0.22 + axis * (0.31 * u)) * size
        flames.append(OverheatFlame(foot, belly, crest, tip, size * (0.108 + k * 0.014), phase))
      }
    }
  }

  private func overheatCrest(
    _ flames: inout [OverheatFlame], _ fire: OverheatTiming, _ front: V,
    _ axis: V, _ side: V, _ feed: Float, _ split: Float
  ) {
    let up = V(0, 1, 0)
    // Stoke the front from both sides. The draft bows out around the
    // haunches, skims the turf, then folds up inside the breaking wave.
    for i in 0..<6 where fire.stroke > 0 && fire.stroke < 1 {
      let k = Float(i)
      let u = (fire.stroke - 0.037 * k) * 1.23
      guard u > 0 && u < 1 else { continue }
      let size = sin(.pi * u) * (1 - fire.rush)
      let rail = side * (i.isMultiple(of: 2) ? 1 : -1)
      let phase = k * 2.4 + 7 * u
      let flare = 0.57 + 0.24 * sin(.pi * u) + 0.13 * sin(phase)
      let from = front - axis * (1.63 - 1.47 * u) + rail * flare
      let foot = from + up * (0.085 + 0.43 * u * u)
      let belly = foot + (axis * 0.28 + up * 0.19 - rail * 0.22) * size
      let crest = foot + (up * (0.41 + 0.17 * cos(phase)) - axis * 0.26 + rail * 0.17) * size
      let tip = crest - (axis * 0.27 - up * 0.19 + rail * 0.19) * size
      flames.append(OverheatFlame(foot, belly, crest, tip, 0.119 * size, phase))
    }
    // A concave wave with a heavy leading edge. Roll successive folds
    // through it from underneath. The thin tips get blown back first.
    for i in -4...4 {
      let lane = Float(i) * 0.25
      let rim = lane * lane
      let phase = fire.time * 0.26 - 4.1 * lane
      let boil = sin(phase + Float(i) * 3.71)
      let curl = cos(phase)
      let span =
        lane * (0.75 + 0.12 * fire.rush - 0.24 * split) + 0.065 * curl
        + (i < 0 ? -0.36 : 0.36) * split
      let fall = 0.37 * rim + 0.075 * sin(phase * 1.7)
      let toe = front + side * span - axis * fall
      let weight = feed * (1 - 0.48 * rim)
      let swell = 0.87 - 0.26 * fire.inhale + 0.56 * fire.surge + 0.49 * fire.rush
      let height = weight * (swell + 0.39 * boil) * (1 - 0.77 * split)
      let slip = side * (0.16 * lane + 0.095 * curl)
      let belly = toe + up * (0.21 * height) + axis * (0.22 * weight)
      let crest = toe + up * (0.81 * height) + axis * (0.29 * curl - 0.26) + slip
      let tip = toe + up * height - axis * (weight * (0.32 - 0.29 * curl)) + slip * 1.7
      let size = weight * (0.174 + 0.039 * boil)
      flames.append(OverheatFlame(toe - axis * (0.45 * feed), belly, crest, tip, size, phase))
      // The parting lip leaves a smaller, hooked tongue running up
      // the far side. Stagger its peak half a cycle behind the parent.
      let hook = toe - axis * (0.23 * feed) + up * (0.17 * height)
      let knuckle = belly - axis * (0.29 * weight) + up * (0.31 * height)
      let torn = tip - axis * (0.37 * weight) - up * (0.28 * height)
      let point = torn + side * (0.23 * boil) + up * (weight * (0.24 - 0.20 * boil))
      let fork = 0.095 * weight * smooth(feed, 0.34, 0.85)
      if fork > 0.004 {
        flames.append(OverheatFlame(hook, knuckle, torn, point, fork, phase + .pi))
      }
    }
  }

  // Ink reads field depth but doesn't write it. Paint whole tongues from
  // back to front and reject the far side of each individual fold.
  private mutating func overheatSkin(_ flames: inout [OverheatFlame], _ view: V, _ side: V) {
    flames.sort { dot($0.belly - $1.belly, view) < 0 }
    let blank = Vertex(position: .zero, color: .zero)
    var lower = [Vertex](repeating: blank, count: 8)
    var upper = lower
    for f in flames where f.radius > 0.004 {
      let slices = 9
      var across = side
      var tangent = V(0, 1, 0)
      let axis = cross(side, tangent)
      let bend = axis * sin(f.phase) + side * cos(f.phase)
      for i in 0...slices {
        let u = Float(i) / Float(slices)
        let v = 1 - u
        let a = f.foot * v + f.belly * u
        let b = f.belly * v + f.crest * u
        let c = f.crest * v + f.tip * u
        let lo = a * v + b * u
        let hi = b * v + c * u
        // A travelling kink lifts off the crest. Include its derivative
        // in the tangent to keep the tapered end round through the curl.
        let turn = f.phase - u * 6
        let ripple = f.radius * u * u
        let spine = lo * v + hi * u + bend * (ripple * sin(turn))
        let slope = 2 * f.radius * u * sin(turn) - 6 * ripple * cos(turn)
        let along = (hi - lo) * 3 + bend * slope
        if length_squared(along) > 0.000001 { tangent = normalize(along) }
        // Carry the cross section around the bend without flipping it
        // when the rolling lip goes over the vertical.
        var normal = cross(tangent, across)
        if length_squared(normal) < 0.0001 {
          normal = cross(tangent, abs(tangent.y) > 0.9 ? V(1, 0, 0) : V(0, 1, 0))
        }
        normal = normalize(normal)
        across = cross(normal, tangent)
        let wave = f.phase - u * 9
        let width = f.radius * sqrt(4 * u * v) * (1.36 - 1.12 * u + 0.18 * cos(wave))
        for j in 0..<8 {
          let angle = Float(j) * (.pi / 4) + 0.67 * u
          let rib = sin(3 * angle + wave)
          let radial = across * cos(angle) + normal * sin(angle)
          let r = min(width * (1 + 0.18 * rib), spine.y - 0.018)
          let pos = spine + radial * max(0, r)
          // Deep carmine rind, apricot folds and a lemon-white seam
          // that flows up each flute before it cools to a sharp point.
          let facing = max(0, dot(view, radial))
          let core = smooth(facing, 0.16, 0.96) * (1 - smooth(u, 0.28, 0.92))
          let hot = min(1, 0.12 + 0.81 * core + 0.18 * rib + 0.12 * cos(wave) + 0.18 * v)
          let red = 0.53 + 0.47 * smooth(hot, -0.08, 0.30)
          let green = 0.006 + 0.98 * smooth(hot, 0.24, 1)
          let blue = 0.018 + 0.49 * smooth(hot, 0.82, 1)
          upper[j] = Vertex(position: pos, color: C(red, green, blue, 1))
        }
        for j in 0..<8 where i > 0 {
          let k = (j + 1) % 8
          let diagonal = upper[k].position - lower[j].position
          if i > 1 && dot(cross(lower[k].position - lower[j].position, diagonal), view) > 0 {
            vertices.append(lower[j])
            vertices.append(lower[k])
            vertices.append(upper[k])
          }
          if i < slices && dot(cross(diagonal, upper[j].position - lower[j].position), view) > 0 {
            vertices.append(lower[j])
            vertices.append(upper[k])
            vertices.append(upper[j])
          }
        }
        swap(&lower, &upper)
      }
    }
  }
}
