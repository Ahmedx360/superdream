import simd

// The announcement can linger at full charge or end halfway through a step.
// Preserve its last frame, then spend a few extra ticks closing a cold start.
private struct Tempest {
  let thunder, knockout: Bool
  let side: Float
  let clock: MoveTimeline
  let hold, ready, flight, live: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "thunder": thunder = true
    case "shock wave": thunder = false
    default: return nil
    }
    side = beat.side
    knockout = beat.knockout
    live = beat.running
    clock = MoveTimeline(age: beat.age, hit: beat.missed ? -1 : beat.impact)
    hold = 1 - smooth(clock.age, 225, 263)
    ready = smooth(clock.age, 39, thunder ? 107 : 93) * hold
    flight = (thunder ? 3 : 4) + (3 * (1 - ready)).rounded()
  }

  var h: Float { clock.hit }
  var time: Float { clock.age + max(0, h) }
  var strike: Float { h - flight }
  var release: Float { smooth(h, 0, flight) }
  var waiting: Float { hold * (1 - release) }

  // The two flanks flare in a long-short pair before the centre opens.
  var sheet: Float {
    let first = clock.envelope(.announce, 78, 90, 91, 106)
    let second = clock.envelope(.announce, 105, 112, 113, 120)
    let answer = clock.envelope(.announce, 115, 120, 122, 136)
    return (first - second + 0.84 * answer) * waiting
  }

  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let follow = clock.envelope(.hit, 5, 11, 12, 21)
    let plant = clock.envelope(.hit, 24, 30, 31, 37)
    if thunder {
      // Sink, lift the chin and drag the storm overhead. The body drops
      // before the second kick comes back up through the planted forefeet.
      let sink = clock.envelope(.announce, 4, 33, 38, 59) * waiting
      let rear = clock.envelope(.announce, 36, 56, 59, 78) * waiting
      let call = smooth(clock.age, 46, 79) * waiting
      let strain = call * (0.83 + 0.17 * cos(time * 0.16))
      let slam = clock.envelope(.hit, 0, 5, 6, 14)
      let stride = smooth(clock.age, 38, 74) * hold
      let forward = (stride + (1 - stride) * release) * (1 - smooth(h, 14, 29))
      let back = clock.envelope(.hit, 14, 21, 22, 29)
      let flash = sheet
      p.position.y = -0.12 * sink + 0.17 * forward + 0.092 * slam - 0.12 * follow
      p.position.x = side * (0.057 * rear - 0.049 * slam + 0.063 * back)
      p.yaw = side * (0.29 * sink - 0.19 * rear + 0.12 * flash - 0.16 * slam + 0.09 * back)
      p.tilt = 0.16 * sink - 0.19 * rear - 0.12 * strain + 0.071 * abs(flash)
      p.tilt += 0.23 * slam - 0.19 * follow + 0.087 * plant
      p.lift = 0.15 * rear + 0.095 * back
      p.action.x = 0.23 * sink + 0.046 * abs(flash) + 0.21 * slam + 0.12 * plant
      p.action.y = 0.72 * rear + 0.24 * strain + 0.45 * follow
      p.action.z = side * (-0.091 * sink + 0.065 * flash + 0.087 * slam)
      p.flash = 0.17 * rear + 0.16 * abs(flash) + 0.21 * slam
    } else {
      // Match the tail sweep and forepaw lift in ManectricRig. Reverse
      // the bank at the shoulder, punch forward, then skid on the heel.
      let load = clock.envelope(.announce, 8, 33, 44, 79) * waiting
      let lift = smooth(clock.age, 42, 83) * waiting
      let roll = clock.envelope(.announce, 58, 107, 112, 158) * lift
      let snap = clock.envelope(.hit, 0, 4, 6, 13)
      let skid = smooth(h, 5, 14) * (1 - smooth(h, 18, 30))
      let hop = clock.envelope(.hit, 18, 23, 24, 30)
      p.position.y = -0.107 * load + 0.087 * lift + 0.246 * snap - 0.17 * skid
      p.position.x = side * (0.087 * load - 0.057 * roll - 0.098 * snap + 0.035 * hop)
      p.yaw = side * (-0.35 * load + 0.17 * lift + 0.14 * roll - 0.29 * snap + 0.14 * follow)
      p.tilt = 0.13 * load - 0.095 * lift + 0.184 * snap - 0.16 * follow + 0.094 * plant
      p.lift = 0.049 * lift + 0.063 * follow + 0.11 * hop
      p.action.x = 0.19 * load + 0.12 * snap + 0.11 * skid + 0.15 * plant
      p.action.y = 0.31 * lift + 0.63 * snap
      p.action.z = side * (0.11 * load - 0.13 * lift + 0.17 * snap - 0.057 * follow)
      p.flash = 0.08 * lift + 0.081 * roll + 0.23 * snap
    }
    support(&p)
    return p
  }

  // Local +X is across the bind, +Z faces the other mark. Keep clearance
  // for the long pads when Field pitches and banks about ground zero.
  private func support(_ p: inout Pose) {
    let pitch = sin(p.tilt)
    p.lift += max(0.47 * pitch, -0.42 * pitch) + 0.21 * abs(p.action.z)
  }

  func defender() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard strike > 0 else { return p }
    let hit = MoveTimeline(age: clock.age, hit: strike)
    let stop: Float = 16
    let home = knockout ? 0 : smooth(h, 18, 35)
    let step = 4 * home * (1 - home)
    let heel = knockout ? 0 : clock.envelope(.hit, 32, 35, 35, 37)
    let plant = clock.envelope(.hit, stop - 3, stop, stop + 1, stop + 7)
    if thunder {
      // The downstroke pins the shoulders. The return stroke breaks the
      // stance from below. Absorb the fall on the near leg first.
      let pin = hit.envelope(.hit, 0, 2, 3, 7)
      let kick = hit.envelope(.hit, 3, 5, 6, 11)
      let u = min(1, max(0, (strike - 3) / (stop - flight - 3)))
      let air = 4 * u * (1 - u)
      let throwBack = u * (2 - u) * (1 - home)
      p.position.y = -0.34 * throwBack - 0.038 * pin
      p.position.x = side * (0.12 * throwBack + 0.041 * kick)
      p.tilt = 0.18 * pin - 0.27 * air + 0.14 * plant - 0.077 * step + 0.058 * heel
      p.yaw = side * (-0.12 * pin + 0.29 * air - 0.18 * plant + 0.098 * step)
      p.action.x = 0.32 * pin + 0.25 * plant + 0.12 * heel
      p.action.z = side * (-0.103 * pin + 0.17 * air - 0.079 * plant)
      p.lift = 0.26 * air + 0.108 * step
      p.flash = 0.48 * pin + 0.34 * kick
    } else {
      // The first crest tips the chest back. Two shorter reversals pass
      // down the flank while the feet skate out from under the shoulders.
      let bow = hit.envelope(.hit, 0, 2, 2, 6)
      let lash = hit.envelope(.hit, 3, 5, 5, 9)
      let whip = hit.envelope(.hit, 6, 8, 8, 12)
      let roll = bow - 0.89 * lash + 0.58 * whip
      let u = min(1, strike / (stop - flight))
      let skip = 4 * u * (1 - u)
      let slide = (0.44 * u * (2 - u) + 0.084 * smooth(u, 0.55, 1)) * (1 - home)
      p.position.y = -slide
      p.position.x = side * (0.069 * roll - 0.14 * slide)
      p.tilt = -0.22 * skip - 0.094 * bow + 0.128 * plant - 0.11 * step + 0.071 * heel
      p.yaw = side * (0.27 * roll - 0.18 * skip + 0.13 * step)
      p.action.x = 0.18 * bow + 0.071 * lash + 0.18 * plant + 0.097 * heel
      p.action.z = side * (0.18 * roll + 0.044 * step)
      p.lift = 0.118 * skip + 0.128 * step
      p.flash = 0.39 * bow + 0.28 * lash + 0.19 * whip
    }
    if knockout {
      let fold = clock.envelope(.hit, 19, 29, 41, 57)
      p.tilt += 0.14 * fold
      p.action.x += 0.21 * fold
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    support(&p)
    return p
  }
}

extension BattleBeat {
  func poseTempest(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = Tempest(self) else { return false }
    let delta = casting ? cue.caster() : cue.defender()
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.tilt += delta.tilt
    p.yaw += delta.yaw
    p.lift += delta.lift
    p.action += delta.action
    p.flash += delta.flash
    p.scale *= delta.scale
    return true
  }
}

// BattleInk gives us a translated root and a pitched, uncompressed chest.
// Undo the latter using Encounter's rest yaws. The strike, airborne debris
// and travelling fronts must stay put as the defender moves off its mark.
private struct TempestStage {
  typealias V = BattleInk.V
  let root, mark, axis, view, near: V
  let up = V(0, 1, 0)
  let stretch: V
  let rotation: simd_quatf

  init(_ cue: Tempest, _ root: V, _ target: V, _ axis: V, _ view: V) {
    self.root = root
    self.axis = axis
    self.view = view
    near = cross(axis, up) * cue.side
    let cast = cue.caster()
    let spread = 1 + 0.31 * cast.action.x
    stretch = V(spread, 1 - cast.action.x, spread)
    let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
    let tilt = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
    let turn = simd_quatf(angle: cast.yaw + (cue.side > 0 ? 2.215 : -0.927), axis: up)
    rotation = turn * tilt * bank

    let p = cue.defender()
    let yaw = (cue.side > 0 ? Float(-0.927) : 2.215) + p.yaw
    let pitch = up * cos(p.tilt) + V(sin(yaw), 0, cos(yaw)) * sin(p.tilt)
    let offset = axis * p.position.y + cross(up, axis) * p.position.x
    mark = target + offset - up * p.lift - pitch * (0.52 * p.scale)
  }

  // Local contact patches follow the same spread, bank and root rotations
  // as Field. Leave the lift in root exactly once.
  func socket(_ local: V) -> V {
    root + rotation.act(local * stretch)
  }
}

extension BattleInk {
  mutating func drawTempest(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = Tempest(beat) else { return false }
    guard !beat.missed, cue.h < 37, cue.h >= 0 || (cue.clock.age > 5 && cue.hold > 0) else {
      return true
    }
    let stage = TempestStage(cue, root, target, axis, view)
    if cue.thunder {
      thunder(cue, stage)
    } else {
      shockWave(cue, stage)
    }
    return true
  }

  // Ink tests against scene depth without writing it. Keep the outward,
  // near faces of the wires and chips, including the tapered ends.
  private mutating func tempestFace(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ view: V) {
    let n = cross(b.position - a.position, c.position - a.position)
    if dot(n, view) > 0 {
      vertices.append(a)
      vertices.append(b)
      vertices.append(c)
    }
  }

  // A live channel has a hot ridge, a saturated shoulder and a dark cut
  // edge. Carry the octagon round the elbows in world space. Clipping
  // along the spine lets a leader and a return stroke share every kink.
  private mutating func channel(
    _ path: [V], _ view: V, _ radius: Float, blue: Bool = false,
    start: Float = 0, end: Float = 1
  ) {
    guard radius > 0.001, path.count >= 3 else { return }
    let last = path.count - 1
    let lo = max(0, start) * Float(last)
    let hi = min(1, end) * Float(last)
    guard hi - lo > 0.002 else { return }
    let rim = blue ? V(0.055, 0.035, 0.55) : V(0.85, 0.083, 0.002)
    let edge = blue ? V(0.014, 0.77, 1) : V(1, 0.77, 0.008)
    let core = blue ? V(0.88, 1, 1) : V(1, 1, 0.81)
    var ring = [Vertex](repeating: Vertex(position: .zero, color: .zero), count: 8)
    var tangent = V(0, 1, 0)
    var normal = V(1, 0, 0)
    for i in Int(lo)...Int(ceilf(hi)) {
      let f = min(hi, max(lo, Float(i)))
      let j = min(last - 1, Int(f))
      let center = path[j] + (path[j + 1] - path[j]) * (f - Float(j))
      let incoming = path[i] - path[max(0, i - 1)]
      let outgoing = path[min(i + 1, last)] - path[i]
      let span = incoming + outgoing
      if length_squared(span) > 1e-8 {
        let next = normalize(span)
        normal = simd_quatf(from: tangent, to: next).act(normal)
        tangent = next
      }
      let across = cross(tangent, normal)
      let u = (f - lo) / (hi - lo)
      // Pinch a reversing joint to keep a sharp point in foreshortening.
      let lengths = max(1e-7, length(incoming) * length(outgoing))
      let pinch = 1 - 0.61 * smooth(-dot(incoming, outgoing) / lengths, 0.17, 0.95)
      let width = radius * min(1, u * 7, (1 - u) * 4) * (1.13 - 0.32 * u) * pinch
      let aspect = max(0.32, length(cross(tangent, view)))
      let first = ring[0]
      var a = first, d = first
      for k in 0...8 {
        let old = k == 8 ? first : ring[k]
        let angle = Float(k % 8) * (.pi / 4)
        let n = normal * cos(angle) + across * sin(angle)
        let facing = dot(n, view) / aspect
        let c = rim + (edge - rim) * smooth(facing, -0.02, 0.55)
        let color = c + (core - c) * smooth(facing, 0.49, 0.86)
        let new = Vertex(position: center + n * width, color: C(width == 0 ? edge : color, 1))
        if i > Int(lo), k > 0 {
          tempestFace(a, old, new, view)
          tempestFace(a, new, d, view)
        }
        if k < 8 { ring[k] = new }
        a = old
        d = new
      }
    }
  }

  // A branch splits off along the bend plane; the two contacts stay fixed.
  private mutating func barb(
    _ from: V, _ to: V, _ kink: V, _ view: V, _ width: Float, blue: Bool = false
  ) {
    guard width > 0.001 else { return }
    let d = to - from
    channel([from, from + d * 0.38 + kink, from + d * 0.52 - kink * 0.63,
      from + d * 0.78 + kink * 0.19, to], view, width, blue: blue)
  }
}

extension BattleInk {
  private mutating func thunder(_ cue: Tempest, _ s: TempestStage) {
    let h = cue.h, t = cue.live, hit = cue.strike, age = cue.clock.age
    let up = s.up, axis = s.axis, near = s.near, view = s.view
    // In front of the body as the eye sees it, or the target would hide its own bolt.
    let toward = normalize(V(view.x, 0, view.z))
    let strike = s.mark - axis * 0.24 + toward * 0.36 + up * 0.80
    let crest = s.socket(V(0, 0.93, 0.23))
    let seat = smooth(h, 0, cue.flight)
    // The cloud belongs high over the target, clear of its head and label.
    let cloud = s.mark + up * 3.0 - near * 0.42 + axis * 0.10
    let grown = smooth(age, 2, 160) * cue.hold
    let load = grown + (1 - grown) * seat
    let split = smooth(hit, 10, 31)
    // Sheet lightning comes thicker as the charge builds.
    let pulse = t / (13 - 7 * load), wink = pulse - pulse.rounded(.down)
    let flicker = load * (1 - smooth(wink, 0, 0.55)) * (0.35 + 0.65 * Self.spark(pulse.rounded(.down)))
    let flash = hit < 0 ? 0 : 1 - smooth(hit, 0, 15)
    thunderhead(cloud, axis: axis, near: near, view: view, grown: load,
                lit: max(0.55 * flicker * cue.waiting, flash), torn: split, time: t)

    // The caster feeds it. The sparks climb faster and higher the longer it calls.
    let feed = smooth(age, 5, 34) * cue.waiting
    let draw = (t / 3).rounded(.down)
    if feed > 0 {
      let rise = smooth(age, 40, 150)
      for i in 0..<2 {
        let sign: Float = i == 0 ? -1 : 1
        let shoulder = s.socket(V(-0.27 * sign * cue.side, 0.63, 0.17))
        let foot = V(s.root.x, s.mark.y + 0.052, s.root.z) + near * (sign * (0.40 + 0.16 * Self.spark(draw, sign)))
        lightning(foot, shoulder, view: view, width: 0.011 + 0.007 * rise, power: feed * 0.8, beat: draw + sign,
                  forks: 1, ragged: 0.2)
      }
      let climb = (t * (0.028 + 0.030 * rise)).truncatingRemainder(dividingBy: 1)
      let tip = crest + up * (0.30 + 1.05 * rise) + axis * (0.22 * rise)
      lightning(crest, tip, view: view, width: 0.013 + 0.016 * rise, power: feed * (1 - climb * climb),
                beat: (t * (0.028 + 0.030 * rise)).rounded(.down) * 3 + (draw / 2).rounded(.down),
                reach: 0.25 + climb * 1.1, forks: 2, ragged: 0.16)
    }

    // Feelers let down from the base and withdraw. Each gets further, and
    // none may touch before the cartridge says so.
    let base = cloud - up * 0.27
    if cue.waiting > 0, load > 0.25 {
      for i in 0..<3 {
        let k = Float(i)
        let clock = t / (37 - 6 * k) + k * 0.37
        let turn = clock.rounded(.down), u = clock - turn
        let root = base + axis * (0.95 * (Self.spark(turn, k) - 0.5)) + near * (0.5 * (Self.spark(turn, k + 3) - 0.3))
        let depth = 0.35 + 0.65 * smooth(age, 96, 200)
        let tip = root + (strike + up * 0.42 - root) * depth
        let glow = smooth(load, 0.25, 0.7) * smooth(u, 0, 0.08) * (1 - smooth(u, 0.42, 0.66)) * cue.waiting
        lightning(root, tip, view: view, width: 0.014 + 0.012 * depth, power: glow,
                  beat: turn * 5 + (draw / 2).rounded(.down), reach: smooth(u, 0, 0.36), forks: 2,
                  body: V(0.72, 0.66, 1))
      }
    }
    // Rain ahead of the strike. It slants towards the lane and stops with the cloud.
    if load > 0.37, split < 1 {
      let wet = smooth(load, 0.37, 1) * (1 - split)
      for i in 0..<34 {
        let k = Float(i)
        let u = (t * 0.052 + Self.spark(k, 5)).truncatingRemainder(dividingBy: 1)
        let head = base + axis * (2.5 * (Self.spark(k, 6) - 0.5)) + near * (1.3 * (Self.spark(k, 7) - 0.5))
        let fall = up * (s.mark.y + 0.05 - base.y) + axis * 0.34
        let p = head + fall * u, q = p + fall * 0.075
        let w = normalize(cross(fall, view)) * 0.014
        strip([p, q], [w, w], C(0.62, 0.78, 1, 0.75 * wet * sin(.pi * u)), 1)
      }
    }

    let turf = s.mark + up * 0.056
    let press = smooth(hit, 0, 3) * (1 - smooth(hit, 4, 13))
    let roll = smooth(hit, 3, 17)
    let gust = 0.65 * 4 * roll * (1 - roll)
    let front = turf + axis * (1.28 * roll)
    bend(axis, C(crest, 0.32 * feed), C(cloud - up * 2.2, 0.30 * load * cue.waiting),
      C(front, press * 0.76 + gust))
    var light = Impact(tint: C(1, 0.80, 0.30, 1))
    if hit >= 0 {
      light.source = C(strike, hit + 1)
      light.impulse = C(normalize(axis * 0.25 - up), 1.12)
    }
    illuminate(light)
    guard h > 0 else { return }

    // One leader drops, then the flash runs through its channel three times.
    if hit < 24 {
      let top = base + axis * 0.10
      let foot = turf - axis * 0.30 + toward * 0.42
      if hit < 0 {
        lightning(top, strike, view: view, width: 0.045, power: 1, beat: 1, reach: seat, forks: 4)
      } else {
        let stroke: (from: Float, width: Float, beat: Float) =
          hit < 6 ? (0, 0.120, 1) : hit < 13 ? (6, 0.095, 2) : (13, 0.066, 3)
        let fade = 1 - smooth(hit - stroke.from, 3, stroke.from == 13 ? 11 : 8)
        lightning(top, foot, view: view, width: stroke.width, power: fade, beat: stroke.beat,
                  forks: 5, ragged: 0.10)
        // Each return stroke blows the rain away from the grounded channel.
        // The cloud stays cold above the copper light on the wet earth.
        let jump = smooth(hit - stroke.from, 0, 3)
        let heat = (0.64 + 0.36 * jump) * fade
        arcLight(top, view, 0.59, C(0.38, 0.48, 1, heat))
        arcLight(foot + up * 0.17, view, 0.56, C(1, 0.60, 0.09, heat))
        for side: Float in [-1, 1] {
          let light = top + normalize(cross(up, view)) * side * (0.44 + 0.38 * jump)
          let elbow = (light + foot) * 0.5 + up * 0.21
          let edge = s.near * (0.09 * heat)
          strip([top, elbow, foot], [.zero, edge, .zero], C(0.61, 0.60, 1, 0.43 * heat), 1)
        }
        for i in 0..<5 {
          let a = Float(i) * (2 * .pi / 5) + stroke.beat
          let out = axis * cos(a) + near * sin(a)
          lightning(foot, foot + out * (0.62 + 0.55 * Self.spark(Float(i), stroke.beat)) + up * 0.02, view: view,
                    width: 0.026, power: fade, beat: stroke.beat + Float(i), forks: 1, ragged: 0.22)
        }
      }
    }
    let pressurize = smooth(hit, 0, 4) * (1 - smooth(hit, 11, 28))
    if pressurize > 0 {
      let right = normalize(cross(up, view))
      let vertical = cross(view, right)
      let wave = smooth(hit, 0, 23)
      for i in 0..<12 {
        let n = Float(i)
        let angle = (n * .pi) / 6
        let out = axis * cos(angle) + near * sin(angle)
        let low = turf + out * ((0.34 + wave) * (0.65 + 0.44 * Self.spark(n)))
        let high = low + up * ((0.45 + 0.51 * Self.spark(n, 1)) * (1 - wave))
        let spray = high + out * (0.31 * wave)
        let edge = right * (0.042 * pressurize)
        strip(
          [low, (spray + low) * 0.5, spray], [.zero, edge, .zero],
          C(0.71, 0.83, 1, pressurize), 1)
        vaporLobe(
          low, right, vertical, V2(0.39, 0.23), V(0.19, 0.11, 0.046),
          V(1, 0.72, 0.37), 0.48 * pressurize, n + wave)
      }
    }
    thunderEarth(turf, s, hit - 2)
  }
}

extension BattleInk {
  private mutating func thunderEarth(_ foot: V, _ s: TempestStage, _ age: Float) {
    guard age > 0 else { return }
    for i in 0..<18 {
      let k = Float(i)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let root = foot + (s.axis * sign + s.near * (sign > 0 ? 0.47 : -0.18)) * 0.52
      let a = k * 2.39996
      let dir = s.near * sin(a) + s.axis * (sign * abs(cos(a)))
      let along = cross(s.up, dir)
      let t = age - 3.4 * abs(sin(3.1 * k))
      let u = t / (17 + 7 * abs(sin(k * 4.7)))
      guard u > 0, u < 1 else { continue }
      let range = 0.42 + 0.57 * abs(cos(k * 3.71))
      let reach = dir * range
      let kick = smooth(t, 0, 3) * (1 - smooth(t, 4, 12))
      if kick > 0 {
        let kink = along * (0.17 * sin(k * 9))
        let path = [root, root + reach * 0.32 + kink, root + reach * 0.47 - kink * 0.64,
          root + reach * 0.71, root + reach + kink]
        channel(path, s.view, 0.031 * kick, blue: i % 3 == 1, start: smooth(t, 4, 12),
          end: smooth(t, 0, 4))
      }
      // Bright spalls fly point first, turning over at the apex. Heavier
      // pieces of the floor tumble around a transverse axis and show its surface.
      let arc = 4 * u * (1 - u)
      let rise = 0.29 + 0.52 * abs(cos(k * 1.23))
      let p = root + reach * u + s.up * (rise * arc)
      let r = 0.046 * smooth(u, 0, 0.15) * (1 - smooth(u, 0.72, 1))
      if i % 3 != 0 {
        let d = (reach + s.up * (4 * rise * (1 - 2 * u))) * (r * 1.86)
        channel([p - d, p, p + d], s.view, r * 0.81, blue: i % 4 == 1)
      } else {
        let spin = k + 9 * u
        let x = (dir * cos(spin) + s.up * sin(spin)) * (1.5 * r)
        let y = cross(along, x) * 0.72
        let z = along * r
        let soil = C(ground.shade * 2.4, 1)
        let grass = C(ground.top * 1.4, 1)
        let a = Vertex(position: p - x + z, color: soil)
        let b = Vertex(position: p - z, color: C(ground.clay, 1))
        let c = Vertex(position: p + x + z, color: soil)
        let d = Vertex(position: p + y, color: grass)
        tempestFace(a, b, c, s.view)
        tempestFace(a, d, b, s.view)
        tempestFace(b, d, c, s.view)
        tempestFace(c, d, a, s.view)
      }
    }
  }
}

extension BattleInk {
  private mutating func shockWave(_ cue: Tempest, _ s: TempestStage) {
    let t = cue.time, h = cue.h, hit = cue.strike
    let axis = s.axis, up = s.up, near = s.near, view = s.view
    let fire = cue.release
    let contact = s.mark + up * 0.64 - axis * 0.32
    let muzzle = s.socket(V(0, 0.81, 0.54))
    let lock = contact - axis * 0.94 + up * 0.094
    let travel = cue.ready + (1 - cue.ready) * fire
    let cradle = muzzle + (lock - muzzle) * travel
    let throwOut = min(1, max(0, h / cue.flight))
    let run = throwOut * throwOut * (2 - throwOut)
    let head = cradle + (contact - cradle) * run
    let charge = smooth(cue.clock.age, 12, 52) * cue.hold
    let live = charge + (1 - charge) * fire
    let spin = 0.058 * t + 0.61 * sin(0.084 * (t - 73)) + 1.26 * fire
    let feed = smooth(cue.clock.age, 6, 30) * cue.waiting
    let spread = smooth(cue.clock.age, 38, 82) * cue.hold
    let radius = 0.19 + 0.39 * (spread + (1 - spread) * fire)
    let transit = min(1, max(0, hit / 9))
    let power = live * (1 - smooth(hit, 0, 8))

    // Trace the tail barb and both rows of hackles, then lift away at the
    // shoulders. Packets travel in opposite phase on the two flanks.
    if feed > 0 {
      for sign: Float in [-1, 1] {
        let x = -sign * cue.side
        let phase = t * 0.34 + sign * 1.57
        let wave = 0.056 * sin(phase)
        let tail = s.socket(V(0.11 * x, 0.93, -0.63))
        let hip = s.socket(V(x * 0.39, 0.63, -0.27))
        let cheek = s.socket(V(x * (0.38 + wave), 0.77, 0.38))
        let curl = near * (sign * radius * 0.74) + up * wave
        let path = [tail, hip + up * 0.24, hip, hip + near * (sign * 0.15) + up * 0.19,
          cheek - axis * 0.14 - up * 0.11, cheek, cheek + curl * 0.46,
          muzzle + curl, head + curl * 0.58 - axis * 0.17, head]
        let reach = smooth(cue.clock.age, 6, 56)
        let pulse = (t / 26 + sign * 0.25 + 1).truncatingRemainder(dividingBy: 1)
        channel(path, view, 0.023 * feed, blue: true, start: 0.44 * spread, end: reach)
        channel(path, view, 0.035 * feed, start: max(0, pulse - 0.31), end: min(reach, pulse * 1.18))
      }
    }

    // Three changes of polarity (19 ticks apart on Magneton) wind a
    // concave front around the charge. The outer edge lags the nose.
    if power > 0 {
      let nose = head + axis * (1.61 * transit)
      for i in 0..<3 {
        let a = 42 + 19 * Float(i)
        let open = smooth(cue.clock.age, a, a + 23) * cue.hold
        let arm = open + (1 - open) * fire
        guard arm > 0 else { continue }
        let angle = spin + Float(i) * (2 * .pi / 3)
        let size = radius + 0.23 * transit
        let width = power * arm
        shockPetal(s, nose, size, angle, arm, width)
      }
      // The little spindle burns away on the leading edge. Its trailing
      // pole feeds the last spoke just as the wave leaves the shoulders.
      let spinAxis = near * cos(spin) + up * sin(spin)
      let r = (0.123 + 0.019 * cos(0.33 * t) + 0.027 * fire) * power
      channel([nose - axis * (2.3 * r), nose - axis * r, nose, nose + axis * (0.53 * r),
        nose + axis * (1.2 * r)], view, r, blue: true)
      channel([nose - spinAxis * (r * 1.75), nose, nose + spinAxis * (r * 1.75)], view, r * 0.68)
    }

    let tint = C(0.105, 0.77, 1, 1)
    var light = Impact(tint: tint)
    if hit >= 0 {
      light.source = C(contact, hit + 1)
      light.impulse = C(axis, 0.92)
    }
    illuminate(light)
    // The three pressure ridges overtake the body on the same ticks as
    // the changes of bank. Each keeps its own front in the grass shader.
    var fronts = [C(head, 0.52 * power), C(muzzle, 0.31 * feed), C.zero]
    if hit >= 0 {
      for i in 0..<3 {
        let age = hit - 3 * Float(i)
        guard age >= 0, age < 18 else { continue }
        let u = age / 18
        let p = contact + axis * shockTravel(u)
        let thrust = smooth(age, 0, 2) * (1 - smooth(age, 4, 18))
        let strength = (0.87 - 0.13 * Float(i)) * thrust
        fronts[i] = C(p, max(fronts[i].w, strength))
        shockBreak(s, p, spin + Float(i) * 2.1, u, strength, blue: i != 1)
      }
      waveSkips(s, contact, hit)
    }
    bend(axis, fronts[0], fronts[1], fronts[2])
  }

  private func shockTravel(_ u: Float) -> Float {
    2.05 * u * (1.66 - 0.66 * u)
  }

  // Follow a meridian out from the pole and roll over the lip. Skew
  // successive ribs in both depth and azimuth to expose the inside edge
  // even in profile. Bound the lower hemisphere above the grass.
  private mutating func shockPetal(
    _ s: TempestStage, _ head: V, _ radius: Float, _ angle: Float,
    _ open: Float, _ weight: Float
  ) {
    func dome(_ a: Float, _ r: Float, _ depth: Float) -> V {
      let down = min(radius, max(0, head.y - 0.105))
      let y = (sin(a) < 0 ? down : radius) * sin(a)
      let out = s.near * (radius * cos(a)) + s.up * y
      return head + out * (r * open) - s.axis * (radius * depth * open)
    }
    var edge = [V]()
    edge.reserveCapacity(15)
    for j in 0...14 {
      let f = Float(j) / 14
      let a = angle + (f - 0.5) * 2.11 * open
      let tooth: Float = j.isMultiple(of: 2) ? 0 : 0.038
      let curl = 0.052 * cos(a * 3 + angle)
      edge.append(dome(a, 1 - tooth, 0.54 + 0.27 * f + curl + tooth))
    }
    let front = [head, dome(angle - 0.61, 0.27, 0.038), dome(angle - 0.42, 0.53, 0.12),
      dome(angle - 0.18, 0.72, 0.23), dome(angle - 0.22, 0.86, 0.37), edge[7]]
    channel(front, s.view, weight * 0.034, blue: true)
    channel(edge, s.view, weight * 0.054, blue: true)
    let ridge = [edge[2], dome(angle - 0.42, 1, 0.75), dome(angle, 1, 0.83),
      dome(angle + 0.23, 1, 0.92), dome(angle + 0.57, 0.93, 1.10)]
    channel(ridge, s.view, weight * 0.023)
    barb(edge[10], dome(angle + 0.89, 0.89, 1.32), s.axis * (0.11 * open),
      s.view, weight * 0.021, blue: true)
  }

  // At the bottom of the bow the current jumps to either side of the
  // footprint. Each successive tongue peels off and skips twice in the
  // wake. Sample the lead front at launch so the tracks stay on the sod.
  private mutating func waveSkips(_ s: TempestStage, _ origin: V, _ hit: Float) {
    for i in 0..<8 {
      let k = Float(i)
      let start = k * 1.21
      let age = hit - start
      guard age > 0, age < 14 else { continue }
      let f = start / 18
      let out = s.near * (i.isMultiple(of: 2) ? 1 : -1)
      let patch = V(origin.x, s.mark.y + 0.047, origin.z) + s.axis * shockTravel(f)
      let foot = patch + out * (0.18 + 0.07 * cos(k * 4))
      let curl = s.axis * (0.39 + 0.15 * sin(k * 3.6)) + out * 0.46
      let lift = 0.21 + 0.085 * sin(k * 1.7)
      func skip(_ t: Float) -> V {
        let u = t < 9 ? t / 9 : (t - 9) / 5
        let arc = 4 * u * (1 - u) * (t < 9 ? lift : lift * 0.29)
        return foot + curl * (t / 14) + s.up * arc
      }
      let width = 0.034 * smooth(age, 0, 1.5) * (1 - smooth(age, 7, 14))
      let tail = max(0, age - 4)
      let path = [skip(tail), skip((age + tail) * 0.5), skip(age), skip(age) + curl * 0.09]
      channel(path, s.view, width, blue: i % 3 != 0)
    }
  }

  // Shed charged teeth tangentially as each lip rolls past the target.
  // The low teeth strike the field and skip instead of crossing the floor.
  private mutating func shockBreak(
    _ s: TempestStage, _ center: V, _ spin: Float, _ u: Float, _ weight: Float, blue: Bool
  ) {
    guard weight > 0 else { return }
    let r = 0.29 + 0.72 * u * (2 - u)
    let depth = 0.24 + 0.36 * u
    for i in 0..<6 {
      let angle = spin + Float(i) * (.pi / 3) - 1.43 * u
      func tooth(_ f: Float) -> V {
        let a = angle + f * 0.97
        let out = s.near * cos(a) + s.up * sin(a)
        let bend = 0.59 - f
        let p = center + out * r - s.axis * (depth * (0.31 + bend * bend * 2))
        return V(p.x, 0.084 + abs(p.y - 0.084), p.z)
      }
      let tail = tooth(0), tip = tooth(0.92)
      let spike = tooth(0.61) + s.axis * (0.13 + u * 0.19)
      let path = [tail, tooth(0.24), tooth(0.41), spike, tooth(0.72), tip]
      channel(path, s.view, weight * 0.055, blue: blue)
      let d = s.axis * (0.28 * weight)
      channel([spike - d, spike, spike + d], s.view, weight * 0.041, blue: !blue)
    }
  }
}
