import simd

// The low, middle and high forks arrive a beat apart. Each closes behind
// the defender before it bites. The feet are the last thing to let go.
private struct WaveFork {
  static let first: Float = 45
  static let spacing: Float = 19

  let fire, fly, wrap, bite, open: Float
  let polarity: Float

  init(_ clock: MoveTimeline, _ i: Int) {
    let start = Self.first + Self.spacing * Float(i)
    let release = 171 + 6 * Float(2 - i)
    fire = start
    polarity = i == 1 ? -1 : 1
    let u = min(1, max(0, clock.phase(.announce, start, 44)))
    fly = u * (1.48 - 0.48 * u)
    wrap = smooth(clock.age, start + 39, start + 55)
    bite = clock.envelope(.announce, start + 53, start + 58, start + 60, start + 69)
    open = smooth(clock.age, release, release + 20)
  }
}

extension BattleBeat {
  fileprivate var waveClock: MoveTimeline {
    MoveTimeline(age: age * (215 / statusDuration), hit: -1)
  }

  fileprivate var waveJolt: Float { waveClock.envelope(.announce, 152, 156, 158, 165) }

  fileprivate var boltCharge: Float {
    timeline.envelope(.announce, 9, 53, 225, 261) * (1 - smooth(impact, 1, 10))
  }

  // Keep feeding the leader while the cartridge is busy. Each successive
  // push takes less time, but none can bridge the gap to the defender.
  fileprivate var boltPush: Float {
    let a = timeline.envelope(.announce, 91, 112, 115, 137)
    let b = timeline.envelope(.announce, 138, 154, 157, 173)
    let c = timeline.envelope(.announce, 176, 188, 191, 204)
    let d = timeline.envelope(.announce, 207, 216, 218, 229)
    return (0.61 * a + 0.74 * b + 0.88 * c + d) * (1 - smooth(impact, 0, 6))
  }

  func poseBolts(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    switch move.rawValue {
    case "thunderbolt":
      if casting {
        // Rock onto the heels, spring up after the rising charge and
        // drive the front feet down to send it out over the clearing.
        let h = impact
        let hold = 1 - smooth(h, 0, 10)
        let load = timeline.envelope(.announce, 4, 34, 39, 54) * hold
        let leap = min(1, max(0, timeline.phase(.announce, 41, 32)))
        let rear = 4 * leap * (1 - leap) * hold
        let stamp = timeline.envelope(.announce, 65, 74, 77, 94) * hold
        let reach = smooth(age, 41, 71) * (1 - smooth(age, 227, 261))
        let drive = timeline.envelope(.hit, 0, 5, 6, 15)
        let step = timeline.envelope(.hit, 11, 19, 20, 30)
        let push = boltPush
        let pitch = 0.13 * load - 0.19 * rear + 0.16 * stamp - 0.075 * boltCharge
        let thrust = pitch + 0.20 * drive + 0.081 * push
        p.position += forward * (0.21 * reach * (1 - smooth(h, 12, 29)) - 0.11 * load)
        p.position += forward * (0.075 * drive - 0.044 * step + 0.062 * push)
        p.tilt += thrust - 0.082 * step
        p.yaw += 0.23 * load - 0.17 * rear + 0.082 * drive - 0.073 * push
        // Pivot about the fore or rear contact patch on long quadrupeds.
        p.lift += 0.14 * rear + 0.074 * step + max(0.54 * thrust, -0.62 * thrust)
        p.lift += 0.022 * load + 0.016 * drive
        p.action.x = 0.22 * load + 0.16 * stamp + 0.11 * drive + 0.092 * push
        p.action.y = 0.63 * rear + 0.37 * boltCharge
        p.action.z = -0.077 * load + 0.084 * rear - 0.043 * drive
        p.flash = 0.09 * boltCharge + 0.17 * stamp + 0.14 * push
      } else if !missed {
        boltRecoil(&p, forward)
      }
    case "thunder wave":
      if casting {
        waveCast(&p, forward, waveClock)
      } else if !missed {
        waveRecoil(&p, forward, waveClock)
      }
    default: return false
    }
    return true
  }

  private func boltRecoil(_ p: inout Pose, _ forward: V2) {
    // Three strokes, seven ticks apart. The first kicks both feet clear,
    // the second twists the airborne body, the third pins the landing.
    let h = impact
    let brace = timeline.envelope(.announce, 58, 109, 227, 261) * (1 - smooth(h, 2, 6))
    let kick = timeline.envelope(.hit, 2, 5, 6, 11)
    let turn = timeline.envelope(.hit, 9, 11, 12, 17)
    let crush = timeline.envelope(.hit, 16, 19, 20, 26)
    let u = min(1, max(0, timeline.phase(.hit, 3, 15)))
    let air = 4 * u * (1 - u)
    let retreat = u * (2 - u) * (knockout ? 1 : 1 - smooth(h, 22, 35))
    let step = knockout ? 0 : timeline.envelope(.hit, 22, 28, 28, 35)
    let land = knockout ? 0 : timeline.envelope(.hit, 32, 34, 34, 37)
    let twist = kick - 1.18 * turn + 0.57 * crush
    p.position -= forward * (0.37 * retreat)
    p.position += V2(forward.y, -forward.x) * (0.084 * air + 0.033 * twist)
    p.tilt += 0.012 * brace - 0.21 * kick - 0.12 * air + 0.14 * crush - 0.072 * step
    p.yaw += 0.21 * twist - 0.09 * step
    p.lift += 0.21 * air + 0.098 * step + 0.095 * crush + 0.103 * kick
    p.action.x = 0.075 * brace + 0.16 * kick + 0.11 * turn + 0.26 * crush + 0.09 * land
    p.action.z = -0.14 * twist + 0.051 * step
    p.flash = 0.42 * kick + 0.28 * turn + 0.31 * crush
    if knockout {
      // Fold at the landing mark and stay there through the dissolve.
      let fold = timeline.envelope(.hit, 21, 31, 42, 58)
      p.action.x += 0.22 * fold
      p.tilt += 0.105 * fold
      p.lift += 0.057 * fold
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
  }

  fileprivate func waveCast(_ p: inout Pose, _ forward: V2, _ clock: MoveTimeline) {
    let wind = clock.envelope(.announce, 4, 31, 33, 47)
    let lean = clock.envelope(.announce, 32, 51, 85, 112)
    let recover = clock.envelope(.announce, 91, 110, 113, 137)
    var throwWeight: Float = 0
    var rock: Float = 0
    for i in 0..<3 {
      let fork = WaveFork(clock, i)
      let f = fork.fire
      let push = clock.envelope(.announce, f - 11, f, f + 1, f + 14)
      throwWeight += push
      rock += push * fork.polarity
    }
    let pitch = 0.086 * wind + 0.14 * throwWeight - 0.09 * recover
    p.position += forward * (0.18 * lean + 0.064 * throwWeight - 0.098 * wind)
    p.position += V2(forward.y, -forward.x) * (0.077 * rock)
    p.tilt += pitch
    p.yaw += 0.38 * wind - 0.29 * rock + 0.11 * recover
    p.lift += 0.42 * abs(pitch) + 0.056 * abs(rock) + 0.05 * recover + 0.027 * wind
    p.action.x = 0.19 * wind + 0.09 * lean + 0.064 * throwWeight
    p.action.y = 0.54 * throwWeight
    p.action.z = 0.093 * rock - 0.061 * wind
    p.flash = 0.14 * throwWeight
  }

  private func waveRecoil(_ p: inout Pose, _ forward: V2, _ clock: MoveTimeline) {
    let lock = clock.envelope(.announce, 97, 118, 171, 192)
    let jolt = waveJolt
    let free = clock.envelope(.announce, 181, 191, 192, 204)
    let plant = clock.envelope(.announce, 198, 203, 204, 212)
    var flinch = jolt * 0.76
    var twist = -jolt * 0.76
    for i in 0..<3 {
      let fork = WaveFork(clock, i)
      let snap = (0.68 + 0.16 * Float(i)) * fork.bite
      flinch += snap
      twist += fork.polarity * snap
    }
    // Catch one foot in the bottom loop. The shoulders try to turn out
    // of each successive clasp, then hold absolutely still for a beat.
    p.position -= forward * (0.13 * lock + 0.042 * flinch)
    p.position += V2(forward.y, -forward.x) * (0.048 * twist)
    p.tilt += -0.11 * lock - 0.074 * flinch + 0.11 * free
    p.yaw += 0.16 * lock + 0.18 * twist - 0.085 * free
    p.lift += 0.072 * lock + 0.074 * flinch + 0.088 * free
    p.action.x = 0.11 * lock + 0.15 * flinch + 0.13 * plant
    p.action.z = 0.089 * twist - 0.044 * free
    p.flash = 0.23 * flinch
  }
}

extension BattleInk {
  mutating func drawBolts(
    _ beat: BattleBeat, root: V, target: V, view: V, axis: V, aim: () -> (mouth: V, rise: Float)
  ) -> Bool {
    switch beat.move.rawValue {
    case "thunderbolt":
      if !beat.missed && beat.impact < 37 {
        let line = aim()
        thunderbolt(beat, line.mouth, target, axis, view, line.rise)
      }
    case "thunder wave":
      if !beat.missed { thunderWave(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  // Transport a hexagonal section through the bends. The two materials
  // have different rims but both burn through to white on the near ridge.
  // Ink only reads scene depth, so discard the rear triangles ourselves.
  private mutating func filament(_ path: [V], _ view: V, _ radius: Float, cold: Bool = false) {
    guard radius > 0.001, path.count >= 3 else { return }
    let rim = cold ? V(0.15, 0.036, 0.76) : V(0.96, 0.17, 0.004)
    let edge = cold ? V(0.26, 0.67, 1) : V(1, 0.84, 0.013)
    let core = cold ? V(0.87, 1, 1) : V(1, 1, 0.78)
    let last = path.count - 1
    var tangent = V(0, 1, 0)
    var normal = V(1, 0, 0)
    var ring = [Vertex](repeating: Vertex(position: path[0], color: C(core, 1)), count: 6)
    for i in 1...last {
      let delta = path[min(i + 1, last)] - path[i - 1]
      if length_squared(delta) > 0.000001 {
        let next = normalize(delta)
        normal = simd_quatf(from: tangent, to: next).act(normal)
        tangent = next
      }
      let other = cross(tangent, normal)
      let width = radius * (0.61 + 0.39 * sin(.pi * Float(i) / Float(last)))
      let a0 = ring[0]
      var a = a0
      var d = a0
      for j in 0...6 {
        let k = j % 6
        let angle = Float(k) * .pi / 3
        let n = normal * cos(angle) + other * sin(angle)
        let facing = dot(n, view)
        let hot = smooth(facing, 0.54, 0.90)
        let gold = rim + (edge - rim) * smooth(facing, -0.35, 0.48)
        let color = i == last ? core : gold + (core - gold) * hot
        let b = j == 6 ? a0 : ring[k]
        let c = Vertex(position: i == last ? path[i] : path[i] + n * width, color: C(color, 1))
        if j > 0 {
          let ac = c.position - a.position
          if i > 1 && dot(cross(b.position - a.position, ac), view) > 0 {
            vertices.append(a)
            vertices.append(b)
            vertices.append(c)
          }
          if i < last && dot(cross(ac, d.position - a.position), view) > 0 {
            vertices.append(a)
            vertices.append(c)
            vertices.append(d)
          }
        }
        ring[k] = c
        a = b
        d = c
      }
    }
  }

  // A short, split-kneed streamer. Move the elbows, never the two
  // electrical contacts. A three-point filament makes a solid lance.
  private mutating func arclet(
    _ from: V, _ to: V, _ view: V, _ r: Float, _ phase: Float, cold: Bool = false
  ) {
    let span = to - from
    guard r > 0.001, length_squared(span) > 0.0004 else { return }
    let crossbar = cross(span, abs(span.y) > length(span) * 0.9 ? V(1, 0, 0) : V(0, 1, 0))
    let plane = normalize(crossbar) * length(span)
    let elbow = plane * (0.12 * cos(phase)) + cross(normalize(span), plane) * (0.15 * sin(phase))
    let a = from + span * 0.29 + elbow
    let b = from + span * 0.49 - elbow * 0.56
    let c = from + span * 0.73 + elbow * 0.45
    filament([from, a, b, c, to], view, r, cold: cold)
  }

  // Field.metal applies squash, bank and then pitch before the actor's
  // yaw. BattleInk has already included the lift in the supplied root.
  private func pole(_ root: V, _ axis: V, _ pose: Pose, _ x: Float) -> V {
    let up = V(0, 1, 0)
    let expand = 1 + 0.31 * pose.action.x
    let socket = V(x * expand, 0.74 * (1 - pose.action.x), 0.28 * expand)
    let bank = simd_quatf(angle: pose.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: pose.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: pose.yaw, axis: up)
    let local = (yaw * pitch * bank).act(socket)
    return root + cross(up, axis) * local.x + up * local.y + axis * local.z
  }
}

extension BattleInk {
  // Undo the current displacement of the .52 socket. The first strike
  // and the ground paths stay fixed even when a tick skips the HP edge.
  private func boltMark(_ beat: BattleBeat, _ target: V, _ axis: V) -> V {
    guard beat.impact > 2 else { return target }
    func offset(_ sample: BattleBeat) -> V {
      // Match the rounded rest yaws in Encounter.poses.
      var pose = Pose(position: .zero, yaw: beat.side > 0 ? -0.927 : 2.215)
      _ = sample.poseBolts(&pose, forward: V2(-axis.x, -axis.z), casting: false)
      let y = V(0, 1, 0)
      let facing = V(sin(pose.yaw), 0, cos(pose.yaw))
      let pivot = y * cos(pose.tilt) + facing * sin(pose.tilt)
      return V(pose.position.x, pose.lift, pose.position.y) + pivot * (pose.scale * 0.52)
    }
    var first = beat
    first.contact = 2
    return target + (offset(first) - offset(beat))
  }

  private mutating func thunderbolt(
    _ beat: BattleBeat, _ mouth: V, _ target: V, _ axis: V, _ view: V, _ elevation: Float
  ) {
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let h = beat.impact
    let load = beat.boltCharge
    let mark = boltMark(beat, target, axis) + up * elevation
    let live = beat.running
    let rise = smooth(beat.age, 23, 62)
    let build = smooth(beat.age, 65, 200)
    let push = beat.boltPush
    let yoke = mouth + up * (0.12 + 0.36 * rise) + axis * (0.15 * rise)
    let face = mark - axis * 0.43 + up * 0.12
    let sent = smooth(h, 0, 2)

    // Two hooks draw in from the air. Pinch them together on the same
    // pushes that tip the caster forward, then empty the knot on release.
    let gather = load * (1 - sent)
    if gather > 0 {
      for sign: Float in [-1, 1] {
        let phase = live * 0.13 + sign * 1.6
        let spread = 0.35 + 0.21 * build - 0.24 * push
        let air = yoke + side * (sign * spread) + up * (0.14 + 0.09 * sin(phase))
        let hook = air - axis * 0.16 - up * (0.13 + 0.08 * push)
        let r = gather * (0.012 + 0.009 * build + 0.005 * push)
        filament([air, hook, yoke + (air - yoke) * 0.51, yoke], view, r, cold: sign < 0)
      }
      let radius = gather * (0.054 + 0.057 * build + 0.031 * push + 0.008 * sin(live * 0.32))
      let wide = normalize(cross(up, view)) * radius
      let tall = cross(view, wide)
      strip([yoke - tall * 2, yoke, yoke + tall * 2],
            [.zero, wide * 2.3, .zero], C(1, 0.68, 0.08, 0.48 * gather), 1)
      filament([yoke - wide, yoke, yoke + wide], view, radius * 0.68)
    }

    // Trace a single stepped leader. Keep the elbows when it strikes,
    // so the eye can follow the thin violet tip into the gold channel.
    let search = smooth(beat.age, 73, 194)
    let reach = search * (0.48 + 0.19 * push) * (1 - sent) + sent
    let span = face - yoke
    let kick = beat.timeline.envelope(.hit, 0, 2, 5, 10)
    let twist = beat.timeline.envelope(.hit, 7, 10, 11, 17)
    let land = beat.timeline.envelope(.hit, 14, 17, 19, 23)
    let stroke = kick + 0.76 * twist + 0.59 * land
    // Keep the raised electrode feeding from the moving head.
    arclet(mouth, yoke, view, 0.015 * gather + 0.034 * stroke, live * 0.34, cold: h <= 0)
    let radius = gather * search * (0.013 + 0.012 * push) + 0.052 * stroke
    if radius > 0.001, reach > 0 {
      // The leader seeks one channel. The two return strokes wind around
      // it in opposite directions, snapping back to the same electrodes.
      let spin = 0.19 * sin(live * 0.34) + 1.93 * twist - 1.71 * land
      let across = up * cos(spin) + side * sin(spin)
      let skew = side * cos(spin) - up * sin(spin)
      let high = yoke + span * 0.38 + across * 0.20
      let low = yoke + span * 0.59 - across * 0.12 + skew * 0.09
      let path = [
        yoke, yoke + span * 0.19 + skew * 0.07, high, yoke + span * 0.32 - across * 0.055,
        low, yoke + span * 0.68 + across * 0.14, yoke + span * 0.81 - skew * 0.10, face,
      ]
      let stop = reach * Float(path.count - 1)
      let i = Int(stop)
      var line = Array(path.prefix(i + 1))
      if i < path.count - 1, stop > Float(i) {
        line.append(path[i] + (path[i + 1] - path[i]) * (stop - Float(i)))
      }
      if line.count == 2 { line.insert((line[0] + line[1]) * 0.5, at: 1) }
      let fork = high + span * 0.21 + across * 0.19 + skew * 0.09
      arclet(high, fork, view, radius * 0.48 * smooth(stop, 2, 3), live * 0.16)
      arclet(
        low, low + span * 0.18 - across * 0.26, view, 0.022 * kick * smooth(stop, 4, 5), 2.1,
        cold: true)
      if stroke > 0 {
        let elbow = high + across * 0.22 - skew * 0.12
        arclet(yoke, elbow, view, 0.018 * stroke, 1.4, cold: true)
        arclet(elbow, path[6], view, 0.016 * stroke, 2.2)
      }
      filament(line, view, radius, cold: h <= 0)
      if stroke > 0 {
        // Slice of white down the near ridge of the conducting channel.
        let lift = view * radius
        strip(
          line.map { $0 + lift },
          line.indices.map {
            $0 == 0 || $0 == line.count - 1 ? .zero : up * (0.36 * radius)
          }, C(1, 1, 0.88, 0.96 * stroke), 1)
      }
    }

    // Carry the last stroke down the near flank as the feet come back.
    // Split at one fixed point on the floor, never at the airborne socket.
    let ground = beat.timeline.envelope(.hit, 16, 18, 20, 25)
    let foot = V(mark.x, 0.045, mark.z) + axis * 0.25 - side * (0.36 * beat.side)
    if stroke > 0, h >= 2 {
      let flank = target - side * (0.35 * beat.side) + up * (0.06 + 0.66 * elevation)
      arclet(face, flank, view, 0.032 * stroke, h * 0.46)
      arclet(flank, foot, view, 0.035 * land, 1.4)
      // Split around the struck shoulder in three dimensions. Drop the
      // last discharge towards the field as the defender comes down.
      for i in 0..<6 {
        let k = Float(i)
        let a = k * 1.0472 + 0.39 * twist - 0.38 * land
        let ray = up * cos(a) + side * sin(a)
        let breadth = 0.59 + 0.10 * sin(k * 7.1) + 0.15 * elevation
        let fork = face + ray * (breadth * stroke) - axis * (0.20 * cos(k * 4))
        let end = fork + axis * (0.49 * stroke) - up * (0.23 * land)
        arclet(face, fork, view, 0.033 * stroke, a + h * 0.30, cold: i % 2 == 1)
        arclet(fork, end, view, 0.021 * stroke, a + 1.7)
      }
    }
    if ground > 0 {
      let run = smooth(h, 16, 20)
      for sign: Float in [-1, 1] {
        let out = axis * sign - side * (0.48 * beat.side)
        let end = foot + out * (run * (0.49 + 0.13 * sign))
        let knee = foot + (end - foot) * 0.47 - side * (0.12 * run * beat.side)
        filament([foot, knee, end], view, 0.030 * ground)
      }
    }
    bend(axis, C(mouth, 0.16 * gather), C(foot, 0.46 * ground), C(face, 0.62 * stroke))
    var light = Impact(tint: C(1, 0.69, 0.048, 1))
    if h >= 2 {
      light.source = C(face, h - 1)
      light.impulse = C(normalize(axis * 0.46 - up), 0.73)
    }
    illuminate(light)
  }
}

extension BattleInk {
  private mutating func thunderWave(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let clock = beat.waveClock
    let t = clock.age
    guard t > 10, t < 203 else { return }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    var cast = Pose(position: .zero, yaw: 0)
    beat.waveCast(&cast, V2(0, 1), clock)
    func offset(_ p: Pose) -> V {
      side * p.position.x + up * p.lift + axis * p.position.y
    }
    let base = root - offset(cast)
    let jolt = beat.waveJolt
    let charge = clock.envelope(.announce, 10, 31, 83, 99)
    let hub = pole(root, axis, cast, 0)
    let opening: Float = 0.89
    let startRadius: Float = 0.59
    let gap = startRadius * sin(opening)
    var fronts = [C](repeating: .zero, count: 3)
    if charge > 0 {
      // The two poles turn over one another on each shoulder sweep.
      let spin = (t - WaveFork.first) * .pi / WaveFork.spacing
      let across = up * cos(spin) + side * sin(spin)
      for sign: Float in [-1, 1] {
        let arm = (axis * 0.37 + across * (gap * sign)) * charge
        let node = hub + arm
        let tip = arm * 0.29
        let cold = sign < 0
        arclet(hub + side * (sign * 0.42), node, view, 0.027 * charge, spin * 4, cold: cold)
        filament([node - tip, node, node + tip], view, 0.057 * charge, cold: cold)
      }
      fronts[0] = C(hub, 0.31 * charge)
    }

    // Each fork is cast edge-on, rolls flat in flight, then closes into
    // a toothed collar. Sample the launching shoulder once per wave so
    // the following sweep cannot pull an earlier wave off its course.
    var previous = [V]()
    for i in 0..<3 {
      let fork = WaveFork(clock, i)
      let age = t - fork.fire
      guard age > 0, fork.open < 1 else { continue }
      let u = fork.fly
      let sign = fork.polarity
      var launch = Pose(position: .zero, yaw: 0)
      beat.waveCast(&launch, V2(0, 1), MoveTimeline(age: fork.fire, hit: -1))
      // Place the two tips on the rotating poles at release.
      let socket = pole(base + offset(launch), axis, launch, 0)
      let from = socket + axis * (0.37 - startRadius * (1 - cos(opening)))
      let pinch = fork.bite + jolt
      let level = -0.26 + 0.34 * Float(i)
      let band = target + up * level
      let radius = startRadius + 0.077 * u - 0.11 * fork.wrap - 0.095 * pinch + 0.42 * fork.open
      let arch = 4 * u * (1 - u)
      let lead = from + (band - axis * radius - from) * u + up * (0.25 * arch)
      let angle = sign * (.pi / 2 - 1.41 * smooth(u, 0.04, 0.91))
      let plane = side * cos(angle) + up * sin(angle)
      let extent = opening + 0.23 * arch + (.pi - opening) * fork.wrap
      let energy = smooth(age, 0, 4) * (1 - fork.open)
      let fade = 1 - smooth(age, 59, 78)
      let width = energy * (0.021 + 0.014 * fade + 0.024 * pinch)
      let strength = energy * (0.14 + 0.25 * fade + 0.31 * pinch)
      let contact = lead + axis * (radius * (0.24 + 0.66 * fork.wrap))
      if i == 0 && age < 8 {
        let handoff = smooth(age, 0, 8)
        fronts[i] = C(hub + (contact - hub) * handoff, 0.31 + (strength - 0.31) * handoff)
      } else {
        fronts[i] = C(contact, strength)
      }

      var path = [V]()
      path.reserveCapacity(29)
      let turn = 0.19 * t * sign + Float(i) * 1.7
      for j in -14...14 {
        let s = Float(j) / 14
        let stagger = 0.049 * sin(Float(j) * 1.76) * (1 - abs(s))
        let a = (s + stagger) * extent * (1 - fork.open)
        let radial = plane * sin(a) - axis * cos(a)
        let tooth: Float = j.isMultiple(of: 2) ? 1 : -1
        let scale = 0.52 + 0.48 * fork.wrap
        let ridge = tooth * (0.045 + 0.033 * cos(a * 5 + turn)) * energy * scale
        let lift = 0.037 * sin(4 * a - turn) * energy
        let p = lead + axis * radius + radial * (radius + ridge) + up * lift
        path.append(p)
      }
      filament(path, view, width, cold: i == 1)
      if i == 0 && fork.wrap > 0 {
        // The low loop shorts into the earth as the ankle tries to lift.
        for j in [5, 12, 18, 23] {
          let node = path[j]
          let patch = node + (node - target) * 0.23
          let r = width * fork.wrap * (0.31 + 0.38 * pinch)
          arclet(node, V(patch.x, 0.04, patch.z), view, r, turn + Float(j), cold: j % 2 == 0)
        }
      }
      // Both live ends leave short barbs behind them. At closure the
      // current jumps between matching teeth on adjacent collars.
      for end in [0, 28] {
        let node = path[end]
        let trail = path[end == 0 ? 3 : 25] - node
        let taper = 1 - smooth(fork.wrap, 0.71, 1)
        let size = width * (1.04 + 0.93 * taper)
        let tip = trail * (0.38 + 0.31 * taper)
        filament([node + tip, node, node - tip], view, size, cold: end == 0)
        arclet(node, node - axis * (0.39 * taper), view, width * 0.66, turn, cold: end == 28)
      }
      if !previous.isEmpty && fork.wrap > 0 {
        for j in stride(from: 2, through: 26, by: 4) {
          let run = 0.5 + 0.5 * sin(turn * 2 + Float(j) * 1.34)
          let weight = smooth(run, 0.37, 1) * fork.wrap
          arclet(path[j], previous[j], view, width * weight, turn + Float(j), cold: j % 8 == 2)
        }
      }
      previous = path
    }
    illuminate(Impact(tint: C(0.45 + 0.47 * jolt, 0.49, 1 - 0.87 * jolt, 1)))
    bend(axis, fronts[0], fronts[1], fronts[2])
  }
}
