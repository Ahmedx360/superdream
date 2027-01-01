import simd

// Status moves. The feet, travelling light and grass share the announcement
// clock, including the recovery after the caster has finished moving.
private struct Mirage {
  static let cast: Float = 70
  static let bounce: Float = 86
  static let catchRay: Float = 108
  static let swing: Float = 68
  static let halfPeriod: Float = 18
  static let flight: Float = 38

  let ray: Bool
  let side, time: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "confuse ray": ray = true
    case "hypnosis": ray = false
    default: return nil
    }
    side = beat.side
    time = beat.age * (215 / beat.statusDuration)
  }

  static func orbit(_ h: Float) -> Float {
    let u = min(1, max(0, h / 68))
    return 4 * .pi * u * (0.64 + 0.36 * u)
  }

  static func pendulum(_ t: Float) -> Float {
    let arc = smooth(t, 30, 55) * (1 - smooth(t, 106, 135))
    return 0.84 * arc * sin((max(swing - halfPeriod / 2, t) - swing) * (.pi / halfPeriod))
  }

  // Authored in bind coordinates, +X across, +Z down the lane. Rock from
  // the back pad onto the toes, allowing for Field's XZ spread under load.
  func pose(_ t: Float, casting: Bool) -> Pose {
    let cue = MoveTimeline(age: t, hit: -1)
    var p = Pose(position: .zero, yaw: 0)
    if ray {
      if casting {
        // Scoop the coal up past one cheek, then throw it down. The
        // shoulder carries on round while the rear foot checks the throw.
        let tuck = cue.envelope(.announce, 5, 30, 36, 54)
        let wind = cue.envelope(.announce, 25, 55, 58, Self.cast)
        let snap = cue.envelope(.announce, 56, Self.cast, 72, 84)
        let kick = cue.envelope(.announce, 70, 83, 85, 103)
        let plant = cue.envelope(.announce, 83, 96, 98, 114)
        let watch = cue.envelope(.announce, 91, 118, 134, 171)
        let peer = sin(Self.orbit(t - Self.catchRay - 4)) * watch
        p.position.y = -0.14 * wind + 0.245 * snap - 0.075 * kick + 0.064 * watch
        p.position.x = side * (0.064 * wind - 0.083 * snap - 0.035 * plant)
        // On the near mark turn the leading wing edge-on to the lens
        // while scooping. A mirrored wind would hide the flame behind it.
        p.yaw =
          side > 0
          ? -0.21 * tuck - 0.42 * wind - 0.061 * snap
          : -0.31 * wind + 0.22 * snap
        p.yaw -= side * (0.13 * kick + 0.13 * peer)
        p.tilt = 0.096 * tuck - 0.17 * wind + 0.181 * snap - 0.132 * kick + 0.078 * plant
        p.tilt += 0.048 * watch
        p.action.x = 0.21 * tuck + 0.11 * snap + 0.135 * plant
        p.action.y = 0.35 * wind + 0.89 * snap + 0.21 * watch
        p.action.z = side * (0.047 * wind - 0.061 * snap + 0.025 * peer)
        let bound = min(1, max(0, (t - 60) / 16))
        p.lift = 0.064 * (4 * bound * (1 - bound)) + 0.071 * kick
        p.flash = 0.21 * snap
      } else {
        let h = t - Self.catchRay
        let c = MoveTimeline(age: h, hit: -1)
        let jolt = c.envelope(.announce, 0, 5, 6, 16)
        let skid = c.envelope(.announce, 1, 15, 21, 59)
        let step = c.envelope(.announce, 12, 17, 19, 29)
        let whirl = c.envelope(.announce, 4, 19, 59, 77)
        let miss = c.envelope(.announce, 55, 69, 71, 85)
        let right = c.envelope(.announce, 71, 81, 82, 91)
        let land = c.envelope(.announce, 82, 88, 89, 101)
        // The eyes lead the lean. The feet are still travelling in the
        // old direction when the head swings back to find the coal.
        let look = sin(Self.orbit(h - 2)) * whirl
        let drag = sin(Self.orbit(h - 9)) * whirl
        let pitch = cos(Self.orbit(h - 5)) * whirl
        let u = min(1, max(0, (h - 2) / 13))
        p.position.y = -0.206 * skid + 0.085 * pitch + 0.105 * miss - 0.044 * right
        p.position.x = side * (0.137 * drag - 0.128 * miss + 0.051 * right)
        p.yaw = side * (0.52 * look - 0.22 * jolt - 0.34 * miss + 0.19 * right)
        p.tilt = -0.235 * jolt + 0.14 * step - 0.103 * pitch + 0.18 * miss - 0.114 * right
        p.action.x = 0.125 * jolt + 0.194 * step + 0.16 * miss + 0.11 * land
        p.action.y = 0.31 * whirl + 0.44 * right
        p.action.z = side * (0.11 * jolt - 0.16 * drag + 0.127 * miss - 0.065 * right)
        p.lift = 0.143 * (4 * u * (1 - u)) + 0.065 * right
        p.flash = 0.24 * jolt + 0.13 * miss
      }
    } else if casting {
      // Match the mitten scoop and gaze lock of SpindaRig.beam. The
      // counterweight is already moving when the stone crosses centre.
      let draw = cue.envelope(.announce, 4, 35, 43, 69)
      let gaze = cue.envelope(.announce, 43, 67, 109, 150)
      let reach = cue.envelope(.announce, 65, 107, 122, 163)
      let sink = cue.envelope(.announce, 127, 148, 151, 181)
      let turn = Self.pendulum(t + 3)
      let load = gaze * cos((t - Self.swing) * (.pi / Self.halfPeriod))
      let press = load * load
      p.position.y = -0.093 * draw + 0.12 * gaze + 0.042 * press - 0.042 * sink
      p.position.x = -0.086 * turn
      p.yaw = 0.24 * draw + 0.25 * turn - 0.082 * sink
      p.tilt = 0.14 * draw - 0.12 * gaze + 0.082 * press + 0.106 * sink
      p.action.x = 0.18 * draw + 0.059 * press + 0.098 * sink
      p.action.y = 0.63 * gaze + 0.24 * reach
      p.action.z = 0.125 * turn
      p.flash = 0.119 * press
    } else {
      let h = t - Self.swing - Self.flight
      let c = MoveTimeline(age: h, hit: -1)
      let pull = c.envelope(.announce, 0, 36, 44, 66)
      let nod = c.envelope(.announce, 36, 55, 59, 73)
      let catchUp = c.envelope(.announce, 55, 63, 64, 76)
      let heavy = c.envelope(.announce, 65, 77, 82, 103)
      var recoil: Float = 0
      var glance: Float = 0
      for i in 0..<3 {
        let a = Self.halfPeriod * Float(i)
        let tap = c.envelope(.announce, a, a + 5, a + 6, a + 16)
        recoil += (0.55 + 0.22 * Float(i)) * tap
        glance += (i == 1 ? 1 : -1) * c.envelope(.announce, a, a + 10, a + 11, a + 25)
      }
      // Two little refusals, then the chin drops. Catch it once. The
      // second nod sinks into the knees and stays there for a breath.
      p.position.y = 0.213 * pull - 0.096 * recoil + 0.138 * nod + 0.065 * heavy
      p.position.x = 0.068 * glance + 0.067 * nod - 0.034 * heavy
      p.yaw = 0.31 * glance + 0.18 * nod - 0.127 * heavy
      p.tilt = -0.136 * recoil - 0.069 * pull + 0.259 * nod - 0.179 * catchUp + 0.193 * heavy
      p.action.x = 0.081 * recoil + 0.195 * nod + 0.226 * heavy
      p.action.y = 0.33 * pull + 0.21 * catchUp
      p.action.z = -0.081 * glance - 0.092 * nod + 0.061 * heavy
      p.lift = 0.087 * pull + 0.027 * catchUp
      p.flash = 0.147 * recoil + 0.086 * catchUp
    }
    // Short support under the caster's hips. Allow the longer reach of
    // the rescue rig's toes and low tail on the receiving side.
    let support: SIMD3<Float> =
      casting
      ? (ray ? SIMD3(0.46, 0.36, 0.32) : SIMD3(0.166, 0.145, 0.12))
      : SIMD3(0.49, 0.42, 0.21)
    let toe = max(support.x * sin(p.tilt), -support.y * sin(p.tilt))
    let bank = support.z * abs(sin(p.action.z)) * cos(p.tilt)
    p.lift += (toe + bank) * (1 + 0.31 * p.action.x)
    return p
  }
}

extension BattleBeat {
  func poseMirage(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Mirage(self) else { return false }
    if !casting && missed { return true }
    let delta = move.pose(move.time, casting: casting)
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.lift += delta.lift
    p.action += delta.action
    p.flash += delta.flash
    return true
  }
}

extension BattleInk {
  mutating func drawMirage(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Mirage(beat) else { return false }
    guard !beat.missed, m.time > 18, m.time < 201 else { return true }
    let lane = MirageLane(m, root, target, axis)
    var glass = MirageGlass(view: view)
    if m.ray {
      confuseRay(lane, &glass)
    } else {
      hypnosis(lane, target, &glass)
    }
    glass.draw(&self)
    return true
  }

  private mutating func confuseRay(_ lane: MirageLane, _ glass: inout MirageGlass) {
    let t = lane.move.time
    let cue = MoveTimeline(age: t, hit: -1)
    let up = lane.up
    let axis = lane.axis
    let across = lane.across
    let glow = cue.envelope(.announce, 18, 47, 170, 181)
    let flame = cue.envelope(.announce, 18, 49, 169, 191)
    let squash = cue.envelope(.announce, 83, Mirage.bounce, 87, 91)
    let flash = cue.envelope(.announce, 104, Mirage.catchRay, 110, 119)
    let land = cue.envelope(.announce, 119, 124, 126, 141)
    let h = t - Mirage.catchRay
    let orb = lane.coal(min(t, 181))
    let fire = 0.5 + 0.5 * cos(h * (.pi / 12))
    let weight = glow * (0.147 + 0.021 * fire + 0.047 * flash)
    let stretch = 1 + 0.28 * cue.envelope(.announce, 65, 78, 95, 105) - 0.69 * squash
    glass.stone(orb, up, weight * stretch, weight / sqrt(stretch), t * 0.114, .ember, fire)

    // Three unequal tongues of ghost fire. Sample the same ballistic path
    // backwards through the ricochet, so the tail actually strikes the sod.
    let fly = smooth(t, 55, 74)
    let wind = smooth(t, 105, 132)
    let end = min(t, 181)
    let start = max(18, t - 13 - 6 * wind)
    if flame > 0 && start < end {
      var spine = [V]()
      for j in 0...26 {
        let u = Float(j) / 26
        let p = lane.coal(start + (end - start) * u)
        spine.append(p + up * (0.52 * (1 - fly) * (1 - u) * flame))
      }
      for i in 0..<3 {
        let gold = i == 0
        var rows = [MirageGlass.Section]()
        // A vertical reference through the horizontal spiral keeps the
        // section from flipping when the orbit crosses the lane.
        let bank = smooth(start, 101, Mirage.catchRay) * (.pi / 2)
        var x = across * cos(bank) + up * sin(bank)
        for j in spine.indices {
          let u = Float(j) / 26
          let v = 1 - u
          let delta = spine[min(26, j + 1)] - spine[max(0, j - 1)]
          let tangent = length_squared(delta) > 1e-9 ? normalize(delta) : up
          // Transport the cross section around the hook at the bounce.
          x -= tangent * dot(tangent, x)
          if length_squared(x) < 0.0001 {
            x = cross(tangent, abs(tangent.y) < 0.9 ? up : axis)
          }
          x = normalize(x)
          let y = cross(tangent, x)
          let a = t * 0.19 - 6.1 * v + Float(i) * 2.0944
          let out = x * cos(a) + y * sin(a)
          let curl = (0.072 + 0.132 * v) * sin(.pi * u) * flame
          let floor = smooth(spine[j].y - lane.base.y, 0.12, 0.39)
          let p = spine[j] + out * (curl * (0.17 + 0.83 * floor))
          let w = (gold ? Float(0.033) : 0.071) * u * (1 + 0.57 * sin(5 * v)) * flame
          let tip = smooth(u, 0, 0.15) * (1 - smooth(u, 0.92, 1))
          let width = w * tip * (0.58 + 0.42 * floor)
          rows.append(
            .init(
              center: p, x: out * width, y: cross(tangent, out) * (width * 0.65),
              fire: u * u))
        }
        glass.sweep(rows, 6, gold ? .ember : .smoke, (gold ? 1 : 0.86) * flame)
      }
    }

    // Little coals skip off the first bounce. Two more get thrown clear
    // on each turn, then fall behind as the orbit winds tighter.
    for i in 0..<22 {
      let k = Float(i)
      let low = i < 10
      let launch = low ? Mirage.bounce : Mirage.catchRay + 4.65 * (k - 10)
      let u = (t - launch) / (low ? 23 + 5 * cos(4 * k) : 29 + 6 * sin(3 * k))
      guard u > 0, u < 1 else { continue }
      let a = low ? 2.4 * k : Mirage.orbit(launch - Mirage.catchRay)
      let radial = axis * cos(a) + across * sin(a)
      let out = low ? radial : -axis * cos(a) - across * (lane.move.side * sin(a))
      let from = low ? lane.skip : lane.coal(launch)
      let reach = (low ? 0.55 : 0.29) + 0.14 * cos(k * 4.3)
      let altitude = low ? (0.8 + 0.52 * sin(6.71 * k)) * u * (1 - u) : u * (0.39 - 0.82 * u)
      // Catch the spent embers in the narrowing orbit as they fall.
      // The ground skip still scatters straight out from the bounce.
      let drift = low ? u : u * (1 - 0.76 * u * u)
      let at = from + out * (reach * drift) + up * altitude
      let size = (0.026 + 0.014 * sin(k * 5.8)) * sin(.pi * u)
      let pole = up * cos(a + u * 6) + out * sin(a + u * 6)
      glass.stone(at, pole, 1.79 * size, size, k + 4 * u, i % 3 == 0 ? .gold : .violet, 1 - u)
    }
    // Status light only. Carry the second front away from the skip,
    // then comb the grass sideways under the defender's wrong-footed turn.
    // Let the coal hit first. The grass follows the escaping sparks.
    let kick = cue.envelope(.announce, Mirage.bounce, 88, 88, 105)
    let curl = cue.envelope(.announce, 108, 128, 165, 191)
    let turn = Mirage.orbit(h)
    let radial = -axis * cos(turn) - across * (lane.move.side * sin(turn))
    let dir = normalize(axis + cross(up, radial) * (0.78 * curl * lane.move.side))
    let wake = lane.skip + axis * (0.76 * smooth(t, Mirage.bounce, 105))
    let heel = lane.chest + axis * 0.21 - up * 0.45
    if flame > 0 {
      illuminate(Impact(tint: C(0.75 + 0.25 * fire, 0.16 + 0.4 * fire, 0.76 - 0.67 * fire, 1)))
      bend(
        dir, C(orb, 0.31 * glow + 0.34 * flash), C(wake, 0.54 * kick),
        C(heel + radial * (0.45 * curl), 0.34 * land + 0.23 * curl))
    }
  }

  private mutating func hypnosis(_ lane: MirageLane, _ target: V, _ glass: inout MirageGlass) {
    let t = lane.move.time
    let cue = MoveTimeline(age: t, hit: -1)
    let axis = lane.axis
    let across = lane.across
    let up = lane.up
    let open = cue.envelope(.announce, 18, 48, 121, 143)
    let (pin, bob, stem) = lane.weight(t)
    let crossbar = across * 0.6 + axis * 0.8
    let bell = cos((t - Mirage.swing) * (.pi / Mirage.halfPeriod))
    if open > 0 {
      // Twin twisted strands enter a gold ferrule. The long cut of the
      // stone stays aligned with the string through both reversals.
      let spin = 0.091 * t + Mirage.pendulum(t)
      let fire = bell * bell
      glass.stone(pin, up, 0.059 * open, 0.048 * open, spin, .gold, fire)
      glass.stone(bob, stem, 0.172 * open, 0.119 * open, spin, .violet, fire)
      let cap = bob + stem * (0.135 * open)
      glass.stone(cap, stem, 0.067 * open, 0.073 * open, spin, .gold, fire)
      for sign: Float in [-1, 1] {
        var wire = [MirageGlass.Section]()
        for j in 0...16 {
          let f = Float(j) / 16
          let a = f * 9.42 + spin
          let radial = crossbar * cos(a) + cross(stem, crossbar) * sin(a)
          let point = cap + (pin - cap) * f + radial * (sign * 0.023 * open * sin(.pi * f))
          let r = 0.011 * open
          wire.append(.init(center: point, x: radial * r, y: cross(stem, radial) * r, fire: f))
        }
        glass.sweep(wire, 5, .gold)
      }
    }

    // Each crossing winds off a pair of gold scrolls. The lower pass
    // travels on the opposite cant. Both halves corkscrew in depth, then
    // tip around the shoulders and close on the same point as the chin.
    var fronts = [C.zero, C.zero, C.zero]
    for i in 0..<3 {
      let k = Float(i)
      let sign: Float = i == 1 ? -1 : 1
      let start = Mirage.swing + Mirage.halfPeriod * k
      let h = t - start - Mirage.flight
      let last = i == 2
      let unfurl = smooth(t, start - 12, start + 3)
      let shut = smooth(h, last ? 22 : 5, last ? 51 : 20)
      guard unfurl > 0, shut < 1 else { continue }
      let u = min(1, max(0, (t - start) / Mirage.flight))
      let coast = u * (1.26 - 0.26 * u)
      let arch = 4 * u * (1 - u)
      let meet = smooth(h, -2, 13)
      let flare = smooth(h, -5, 1) * (1 - smooth(h, 2, 12))
      let from = lane.weight(min(t, start)).bob
      let mark = lane.chest - axis * 0.47 + up * 0.355
      let drift = up * (0.19 + 0.086 * sign) + across * (0.21 * sign)
      var point = from + (mark - from) * coast + drift * arch
      let crown = target + lane.crown(lane.receiver, 0.625)
      point += (crown - mark) * meet - up * (0.36 * shut)
      let power = unfurl * (1 - shut)
      let radius = (0.138 + 0.276 * coast + 0.216 * meet + 0.073 * flare) * power
      let yaw = 0.53 + 0.24 * sign * sin(3.7 * u + 0.4) + 0.26 * meet
      let span = across * cos(yaw) - axis * sin(yaw)
      let forward = axis * cos(yaw) + across * sin(yaw)
      let drop = last ? smooth(h, 1, 27) : meet
      let pitch = sign * (0.27 * arch - 0.19 * (1 - meet)) + 1.32 * drop
      let high = up * cos(pitch) + forward * sin(pitch)
      let normal = forward * cos(pitch) - up * sin(pitch)
      let angle = 0.5 * k + sign * (0.099 * (t - start) + 1.74 * shut)
      let ring = (0.022 + 0.013 * coast + 0.01 * flare) * power
      let pinched = smooth(h, 5, 20)
      for arm in 0...1 {
        var coil = [MirageGlass.Section]()
        for j in 0...36 {
          let f = Float(j) / 36
          let a = angle + .pi * Float(arm) + f * (5.89 - 2.94 * drop) * unfurl
          let out = span * cos(a) + high * sin(a)
          let spiral = 0.19 + 0.81 * f
          let reach = radius * (spiral + (1 - spiral) * (0.65 * meet + 0.35 * pinched))
          let depth = (0.5 - f + 0.14 * sin(2 * a)) * (0.49 - 0.37 * meet)
          let center = point + out * reach + normal * (radius * depth)
          let end = smooth(f, 0, 0.09) * (1 - smooth(f, 0.88, 1))
          let width = ring * (0.65 + 0.47 * f) * sqrt(end)
          let glint = smooth(cos(a - 0.15 * t + sign * 3.1 * f), 0.2, 1)
          let edge = 0.18 + 0.72 * glint + 0.1 * flare
          coil.append(
            .init(
              center: center, x: out * width, y: -normal * (0.83 * width),
              fire: edge))
        }
        glass.sweep(coil, 7, .gold, 0.95 * power)
        // The stones slide down the scrolls as the spiral turns over.
        let bead = smooth(h, -3, last ? 24 : 12) * Float(coil.count - 2)
        let index = Int(bead)
        let path = coil[index + 1].center - coil[index].center
        var jewel = coil[index].center + path * (bead - Float(index))
        var r = ring * (1.65 + 0.49 * flare)
        var pole = high
        var stretch: Float = 1.43
        if last && h > 19 {
          // The chin comes up once more but the two weights are already
          // slipping off. Let them fall free of the moving socket and
          // strike the grass two frames apart on the second nod.
          let hand: Float = arm == 0 ? -1 : 1
          let leave = smooth(h, 19, 25)
          let touch = 41 + hand
          let fall = min(1, max(0, (h - 25) / (touch - 25)))
          let hop = min(1, max(0, (h - touch) / 8))
          let flat = lane.chest - axis * (0.28 + 0.11 * hand + 0.14 * fall)
          let out = flat + across * (hand * (0.60 + 0.14 * fall + 0.07 * hop))
          let height = (1.09 + 0.12 * hand) * (1 - fall * fall) + 0.36 * hop * (1 - hop)
          let drop = V(out.x, lane.base.y + 0.061 + height, out.z)
          jewel += (drop - jewel) * leave
          pole = normalize(high + (up - high) * leave)
          let tap = smooth(h, touch - 2, touch) * (1 - smooth(h, touch + 1, touch + 5))
          let fade = 1 - smooth(h, touch + 2, 51)
          r += (0.058 * fade - r) * leave
          stretch += (0.34 * fall - 1.04 * tap) * leave
          let gust = smooth(h, touch - 4, touch) * fade
          if gust > 0 { fronts[arm] = C(jewel, 0.21 * gust) }
        }
        glass.stone(jewel, pole, stretch * r, r, angle, .violet, 0.62 + 0.38 * flare)
      }
      fronts[i] = C(point, power * (0.18 + 0.17 * coast + 0.18 * flare))
    }
    let carry = open * (1 - smooth(t, Mirage.swing - 9, Mirage.swing + 4))
    if carry > 0 { fronts[2] = C(bob, carry * (0.16 + 0.15 * bell * bell)) }
    let close = cue.envelope(.announce, 147, 159, 162, 172)
    let nod = cue.envelope(.announce, 170, 182, 184, 199)
    if close > 0 {
      let toe = target - axis * 0.37
      fronts[0] = C(V(toe.x, lane.base.y + 0.064, toe.z), 0.32 * close)
    }
    if max(fronts[0].w, fronts[1].w, fronts[2].w) > 0 {
      illuminate(Impact(tint: C(0.97, 0.52 - 0.31 * close, 0.27 + 0.65 * (close + nod), 1)))
      bend(axis, fronts[0], fronts[1], fronts[2])
    }
  }
}

// Ink tests against the meadow and actors but doesn't write depth. Keep
// only the outward faces and sort the cuts together, so the two halves
// of a coil can pass each other and the stone can go behind its chain.
private struct MirageGlass {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  struct Section {
    let center, x, y: V
    var fire: Float = 0
  }
  struct Face {
    let a, b, c, d: V
    let color: C
    let depth: Float
  }
  enum Finish { case ember, smoke, gold, violet }
  let view: V
  var faces = [Face]()

  mutating func sweep(_ rows: [Section], _ cuts: Int, _ finish: Finish, _ opacity: Float = 1) {
    guard rows.count >= 2, opacity > 0.001 else { return }
    let sun = V(-0.46, 0.81, 0.36)
    let half = normalize(view + sun * 0.91)
    for i in 0..<cuts {
      let u = Float(i) * (2 * .pi / Float(cuts))
      let v = Float((i + 1) % cuts) * (2 * .pi / Float(cuts))
      let x = cos(u)
      let y = sin(u)
      let r = cos(v)
      let s = sin(v)
      var a = V.zero
      var b = V.zero
      for (j, row) in rows.enumerated() {
        let d = row.center + row.x * x + row.y * y
        let c = row.center + row.x * r + row.y * s
        defer {
          a = d
          b = c
        }
        guard j > 0 else { continue }
        let area = cross(b - d, c - a)
        guard dot(area, view) > 0, length_squared(area) > 1e-17 else { continue }
        let normal = normalize(area)
        let key = smooth(dot(normal, sun), -0.7, 0.85)
        let facing = dot(normal, view)
        let glint = smooth(dot(normal, half), 0.866, 0.995)
        let edge = 1 - smooth(facing, 0.04, 0.57)
        let fire = (row.fire + rows[j - 1].fire) * 0.5
        var color: V
        switch finish {
        case .ember:
          let heat = smooth(facing, 0.08, 0.85) * (0.75 + 0.25 * key)
          color = V(1, 0.085 + 0.34 * fire, 0.011) + V(0, 0.61, 0.42 * fire) * heat
          color += V(0, 0.26, 0.73) * glint - V(0.51, 0.067, 0) * edge
        case .smoke:
          color = V(0.044, 0.008, 0.17) + V(0.28, 0.054, 0.51) * key
          color += V(0.50, 0.21, 0.32) * fire + V(0.16, 0.36, 0.61) * edge
        case .gold:
          let shine = smooth(key, 0.21, 0.71)
          color = V(0.21, 0.033, 0.019) + V(0.79, 0.41, 0.015) * shine
          color += V(0.44, 0.36, 0.11) * (fire + 0.71 * edge)
          color += V(0.22, 0.47, 0.82) * (glint + fire * fire)
        case .violet:
          color = V(0.082, 0.012, 0.23) + V(0.54, 0.082, 0.65) * key
          color += V(0.53, 0.33, 0.35) * fire + V(0.4, 0.75, 0.72) * glint
          color += V(0.11, 0.37, 0.42) * edge
        }
        let depth = dot(a + b + c + d, view)
        faces.append(Face(a: a, b: b, c: c, d: d, color: C(color, opacity), depth: depth))
      }
    }
  }

  // Cut the flame into a round cabochon and the moving weight into a
  // long drop. Rotate the actual facets under the key light.
  mutating func stone(
    _ center: V, _ pole: V, _ height: Float, _ radius: Float, _ spin: Float,
    _ finish: Finish, _ fire: Float
  ) {
    guard min(radius, height) > 0.001 else { return }
    let n = normalize(cross(pole, abs(pole.z) < 0.85 ? V(0, 0, 1) : V(1, 0, 0)))
    let x = n * cos(spin) + cross(pole, n) * sin(spin)
    let y = cross(pole, x)
    let round = finish == .ember
    let count = round ? 8 : 4
    var rows = [Section]()
    for j in 0...count {
      let a = Float(j) * (.pi / Float(count))
      let z = -cos(a)
      let width = round ? sin(a) : (j == 1 ? 0.81 : j == 2 ? 1 : 0.47)
      let r = (j == 0 || j == count) ? 0 : width * radius
      rows.append(Section(center: center + pole * (z * height), x: x * r, y: y * r, fire: fire))
    }
    sweep(rows, round ? 14 : 8, finish)
  }

  mutating func draw(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 6 * faces.count)
    for f in faces {
      if f.a != f.b && f.c != f.d {
        ink.quad(f.a, f.b, f.c, f.d, f.color, f.color)
      } else {
        ink.vertices.append(BattleInk.Vertex(position: f.a, color: f.color))
        ink.vertices.append(BattleInk.Vertex(position: f.a == f.b ? f.c : f.b, color: f.color))
        ink.vertices.append(BattleInk.Vertex(position: f.d, color: f.color))
      }
    }
  }
}

// Recover the two marks from the live root and pitched .52 socket. Sample
// the throw at release, even on a skipped tick. Only the orbit rides the
// defender. Neither the skid nor the caster's check can tow the bounce.
private struct MirageLane {
  typealias V = BattleInk.V
  let move: Mirage
  let axis, across, base, chest: V
  let receiver: Pose
  let up = V(0, 1, 0)

  init(_ m: Mirage, _ root: V, _ target: V, _ forward: V) {
    move = m
    axis = forward
    across = cross(up, forward)
    let p = m.pose(m.time, casting: true)
    base = root - forward * p.position.y - across * p.position.x - up * p.lift
    receiver = m.pose(m.time, casting: false)
    chest = target - Self.travel(receiver, forward, across, m.side)
  }

  private static func travel(_ p: Pose, _ axis: V, _ across: V, _ side: Float) -> V {
    let yaw = (side > 0 ? -0.927 : 2.215) + p.yaw
    let reach = 0.52 * sin(p.tilt)
    let shift = V(sin(yaw) * reach, p.lift + 0.52 * (cos(p.tilt) - 1), cos(yaw) * reach)
    return shift - axis * p.position.y - across * p.position.x
  }

  // Continue up from the pitched chest toward the rescue rig's head
  // pivot (+.25 Z). Only the extra reach above .52 needs rotating here.
  func crown(_ p: Pose, _ rise: Float) -> V {
    let face = -axis * cos(p.yaw) - across * sin(p.yaw)
    let reach = 0.25 * cos(p.tilt) + rise * sin(p.tilt)
    let height = rise * cos(p.tilt) - 0.25 * sin(p.tilt)
    return face * reach + up * height
  }

  func socket(_ t: Float, _ anchor: V) -> V {
    let p = move.pose(t, casting: true)
    let bank = simd_quatf(angle: p.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: p.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: p.yaw, axis: up)
    let spread = 1 + 0.31 * p.action.x
    let local = (yaw * pitch * bank).act(anchor * V(spread, 1 - p.action.x, spread))
    let flat = across * (p.position.x + local.x) + axis * (p.position.y + local.z)
    return base + flat + up * (p.lift + local.y)
  }

  var skip: V {
    let at = base + (chest - base) * 0.54 - across * (move.side * 0.155)
    return V(at.x, base.y + 0.126, at.z)
  }

  func coal(_ t: Float) -> V {
    let near = across * -move.side
    let contact = chest - axis * 0.55 + up * 0.36
    if t < Mirage.bounce {
      let time = min(t, Mirage.cast)
      let rise = smooth(time, 18, 55)
      // Float forward of the hands as the shoulders turn through to
      // clear the broad reaching glove of Dusclops.
      let cheek = socket(time, V(0, 0.78 + 0.23 * rise, 0.81))
      let launch = cheek + near * (0.38 - 0.19 * rise) + up * (0.17 * rise)
      let u = max(0, (t - Mirage.cast) / (Mirage.bounce - Mirage.cast))
      return launch + (skip - launch) * u + up * (0.32 * u * (1 - u))
    }
    if t < Mirage.catchRay {
      let u = (t - Mirage.bounce) / (Mirage.catchRay - Mirage.bounce)
      let reach = u * (0.48 + 0.52 * u)
      return skip + (contact - skip) * reach + (up * 0.39 - near * 0.08) * (4 * u * (1 - u))
    }
    let h = t - Mirage.catchRay
    let a = Mirage.orbit(h)
    let rise = smooth(h, 0, 48)
    let close = smooth(h, 54, 72)
    let p = move.pose(t, casting: false)
    let center = chest + Self.travel(p, axis, across, move.side)
    let radius = (0.55 + 0.165 * smooth(h, 0, 11)) * (1 - close)
    let around = (near * sin(a) - axis * cos(a)) * radius
    let height = 0.36 + 0.46 * rise + 0.12 * sin(1.5 * a) - 0.32 * close
    let turn = smooth(h, 0, 18) * (0.58 + 0.42 * close)
    return center + around + up * height + (crown(p, height) - up * height) * turn
  }

  func weight(_ t: Float) -> (pin: V, bob: V, stem: V) {
    // SpindaRig undoes stage pitch and yaw. Follow the mirrored arc of
    // the brow midpoint (skin327 joints 11/23) through the scoop, then
    // let the pin steady as the head turns independently under it.
    let p = move.pose(t, casting: true)
    let scoop = smooth(t, 4, 35) * (1 - smooth(t, 43, 66))
    let turn = smooth(t, 61, 85) * (1 - smooth(t, 85, 119))
    let x = (0.38 * scoop - 0.26 * turn) * move.side
    let y = 0.99 - 0.235 * scoop + 0.037 * turn
    let z = 0.36 - 0.105 * scoop + 0.085 * smooth(t, 47, 68)
    let brow = base + across * (p.position.x + x) + up * (p.lift + y) + axis * (p.position.y + z)
    let open = smooth(t, 18, 48) * (1 - smooth(t, 121, 143))
    let pin = brow + (axis * 0.43 + up * 0.31) * open
    let angle = Mirage.pendulum(t)
    let stem = up * cos(angle) - (across * 0.8 - axis * 0.6) * sin(angle)
    return (pin, pin - stem * (0.54 * open), stem)
  }
}
