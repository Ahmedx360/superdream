import simd

// These are two announcement performances. The second inhale belongs to
// the recipient of Yawn. Neither it nor the double rise waits for an HP edge.
private struct YawnBreath {
  static let blow: Float = 82
  static let catchAir: Float = 125
  let clock: MoveTimeline

  // Local X is the actor's right and local Z points down the lane.
  func caster(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: t, hit: -1)
    let tuck = cue.envelope(.announce, 4, 38, 44, 66)
    let arch = cue.envelope(.announce, 38, 75, 79, 96)
    let give = cue.envelope(.announce, 78, 94, 98, 121)
    let check = cue.envelope(.announce, 99, 113, 116, 144)
    let slump = cue.envelope(.announce, 129, 169, 176, 205)
    var p = Pose(position: .zero, yaw: 0.17 * tuck - 0.12 * arch + 0.084 * slump)
    p.position.x = 0.024 * tuck - 0.041 * arch + 0.035 * check
    p.position.y = -0.12 * arch + 0.134 * give - 0.07 * check + 0.041 * slump
    p.tilt = 0.15 * tuck - 0.24 * arch + 0.134 * give - 0.082 * check + 0.096 * slump
    p.action.x = 0.19 * tuck + 0.092 * give + 0.116 * slump
    p.action.y = 0.94 * arch + 0.57 * give + 0.19 * check
    p.action.z = 0.064 * tuck - 0.089 * arch + 0.046 * check
    // Rock off the toe pads on the exhale. Clear the low tail on the draw.
    p.lift = max(0.46 * p.tilt, -0.38 * p.tilt) + 0.12 * abs(p.action.z)
    return p
  }

  // Catch on the heels, draw the same enormous breath, then try to
  // arrest a falling chin. The second nod is shorter and off to one side.
  var receiver: Pose {
    let h = clock.age - Self.catchAir
    let cue = MoveTimeline(age: h, hit: -1)
    let rock = cue.envelope(.announce, 0, 7, 9, 21)
    let draw = cue.envelope(.announce, 9, 29, 33, 48)
    let nod = cue.envelope(.announce, 34, 49, 51, 63)
    let catchUp = cue.envelope(.announce, 50, 59, 60, 71)
    let dip = cue.envelope(.announce, 60, 68, 70, 83)
    var p = Pose(position: .zero, yaw: -0.14 * rock + 0.19 * draw - 0.16 * nod + 0.12 * dip)
    p.position.x = 0.055 * draw - 0.081 * nod + 0.031 * dip
    p.position.y = -0.132 * rock - 0.078 * draw + 0.116 * nod - 0.038 * catchUp + 0.052 * dip
    p.tilt = -0.137 * rock - 0.218 * draw + 0.285 * nod - 0.143 * catchUp + 0.119 * dip
    p.action.x = 0.094 * rock + 0.223 * nod + 0.102 * dip
    p.action.y = 0.76 * draw + 0.23 * catchUp
    p.action.z = -0.12 * draw + 0.15 * nod - 0.079 * dip
    // Transfer off the tail before pitching onto the front pads. The
    // receiver rig is also sinking into its brace during the crossover.
    let transfer = cue.envelope(.announce, 23, 34, 45, 57)
    p.lift = max(0.46 * p.tilt, -0.36 * p.tilt) + 0.024 * rock + 0.03 * catchUp + 0.02 * transfer
    return p
  }
}

private struct LostThought {
  let clock: MoveTimeline
  let cant, tap, fold, first, second: Float

  init(_ cue: MoveTimeline) {
    clock = cue
    // Three little double takes, sixteen frames apart. The jewel lags
    // behind each change of direction and the hook bends further still.
    let left = cue.envelope(.announce, 67, 78, 80, 94)
    let right = cue.envelope(.announce, 80, 94, 96, 110)
    let last = cue.envelope(.announce, 96, 110, 113, 125)
    cant = left - 0.92 * right + 0.65 * last
    tap = left * left + right * right + last * last
    fold = cue.envelope(.announce, 112, 126, 128, 139)
    first = cue.envelope(.announce, 128, 139, 141, 155)
    second = cue.envelope(.announce, 148, 160, 164, 185)
  }

  var pose: Pose {
    let think = clock.envelope(.announce, 6, 32, 37, 56)
    let peek = clock.envelope(.announce, 33, 55, 60, 77)
    let blank = clock.envelope(.announce, 49, 71, 107, 125)
    let land = clock.envelope(.announce, 141, 148, 150, 157)
    let settle = clock.envelope(.announce, 164, 180, 183, 202)
    let press = 0.76 * think + fold + 0.55 * land + 0.47 * settle
    let rise = 0.69 * first + second
    var p = Pose(position: .zero, yaw: -0.21 * think + 0.33 * peek - 0.265 * cant)
    p.yaw += 0.16 * first - 0.117 * second + 0.049 * settle
    p.position.x = 0.051 * think - 0.085 * peek + 0.078 * cant - 0.047 * first
    p.position.y = 0.056 * press - 0.139 * peek - 0.049 * blank - 0.102 * rise
    p.tilt = 0.083 * press - 0.163 * peek + 0.046 * tap - 0.086 * blank - 0.101 * rise
    p.action.x = 0.235 * press + 0.061 * tap
    p.action.y = 0.43 * peek + 0.19 * blank + 0.76 * rise
    p.action.z = 0.088 * think - 0.127 * peek + 0.16 * cant - 0.065 * first + 0.049 * second
    // The low fins on Whiscash sit at (+/-0.488, 0, 1.147). Field expands
    // XZ before banking and pitching. Pivot on the lower fin through the tuck.
    let roll = 0.49 * abs(sin(p.action.z)) * cos(p.tilt)
    p.lift = max(0, 1.15 * sin(p.tilt) + roll) * (1 + 0.31 * p.action.x)
    p.lift += 0.082 * peek + 0.086 * first + 0.139 * second
    p.flash = 0.19 * first + 0.26 * second
    return p
  }
}

extension BattleBeat {
  func poseRestless(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let delta: Pose
    switch move.rawValue {
    case "yawn":
      if missed && !casting { return true }
      let breath = YawnBreath(clock: timeline)
      delta = casting ? breath.caster(age) : breath.receiver
    case "amnesia":
      guard casting else { return true }
      delta = LostThought(timeline).pose
    default: return false
    }
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.tilt += delta.tilt
    p.yaw += delta.yaw
    p.lift += delta.lift
    p.action += delta.action
    p.flash += delta.flash
    return true
  }
}

extension BattleInk {
  mutating func drawRestless(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "yawn":
      if !beat.missed { yawn(beat, root, target, axis, view) }
    case "amnesia":
      if !beat.missed { amnesia(beat, root, axis, view) }
    default: return false
    }
    return true
  }

  // A ball of spun sugar. Stack the lobes from back to front, since ink
  // tests against the actors but doesn't write its own depth. On the final
  // breath the same surface thins to a film with a bright grazing edge.
  private struct Puff {
    let center: V
    let radius: Float
    var stretch: Float = 1
    var film: Bool = false
  }

  private mutating func puff(_ ball: Puff, _ axis: V, _ view: V) {
    guard ball.radius > 0.002 else { return }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let sun = V(0.39, 0.84, -0.37)
    let gleam = normalize(view + V(-0.43, 0.67, 0.12))
    let n = ball.film ? 24 : 12
    let rows = n / 2
    let long = ball.radius * ball.stretch
    let wide = ball.radius / sqrt(ball.stretch)
    var ring = [Vertex]()
    ring.reserveCapacity(n + 1)
    for j in 0...rows {
      let a = Float.pi * (Float(j) / Float(rows) - 0.5)
      var previous = Vertex(position: .zero, color: .zero)
      for i in 0...n {
        let b = Float(i) * (2 * .pi / Float(n))
        let x = cos(a) * cos(b)
        let radial = side * (cos(a) * sin(b)) + up * sin(a)
        let point = ball.center + axis * (long * x) + radial * wide
        let normal = normalize(axis * (x * wide) + radial * long)
        let facing = dot(normal, view)
        let light = smooth(dot(normal, sun), -0.76, 0.84)
        let rim = 1 - smooth(facing, 0, 0.59)
        let spec = smooth(dot(normal, gleam), ball.film ? 0.961 : 0.87, 1)
        let shade = V(0.41, 0.039, 0.24) + V(0.59, 0.47, 0.34) * light
        let hue = shade + V(0.29, 0.34, 0.49) * rim + V(0.21, 0.44, 0.34) * spec
        let alpha = ball.film ? min(1, 0.11 + 0.8 * rim + spec) : 0.92
        let v = Vertex(position: point, color: C(hue, alpha))
        if j == 0 {
          ring.append(v)
        } else {
          if i > 0 {
            let near = ring[i - 1]
            let far = ring[i]
            let edge = v.position - near.position
            if dot(cross(far.position - previous.position, edge), view) > 0 {
              if j > 1 { vertices.append(contentsOf: [near, far, v]) }
              if j < rows { vertices.append(contentsOf: [v, previous, near]) }
            }
            ring[i - 1] = previous
          }
          if i == n { ring[i] = v }
        }
        previous = v
      }
    }
  }

  private mutating func yawn(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let t = beat.age
    guard t > 24 && t < 207 else { return }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let breath = YawnBreath(clock: beat.timeline)
    let actor = breath.caster(t)
    let base = root - axis * actor.position.y - side * actor.position.x - up * actor.lift
    func mouth(_ frame: Float) -> V {
      if beat.side < 0 {
        // SlakingRig.call cancels stage travel over its planted feet. The
        // midpoint between Head and Jaw1 swings UP and BACK on the gape.
        let gape = smooth(frame, 45, 92)
        let reach = 0.60 - 0.30 * gape
        return base + axis * reach + up * (1.19 + 0.44 * gape) - side * (0.04 + 0.10 * gape)
      }
      let p = breath.caster(frame)
      let aim = axis * cos(p.yaw) + side * sin(p.yaw)
      let pitch = p.tilt * 0.63
      let foot = base + axis * p.position.y + side * p.position.x
      return foot + aim * (0.48 * cos(pitch) + 0.91 * sin(pitch))
        + up * (p.lift + 0.91 * cos(pitch) - 0.48 * sin(pitch))
    }
    let rose = C(0.98, 0.26, 0.49, 1)
    illuminate(Impact(tint: rose))
    // Threads curl inward from opposite sides of the open mouth.
    let draw = beat.timeline.envelope(.announce, 24, 61, 67, YawnBreath.blow)
    if draw > 0 {
      let jaw = mouth(t)
      bend(-axis, C(jaw + axis * (0.94 * (1 - smooth(t, 28, 82))), 0.29 * draw))
      for i in 0..<4 {
        let k = Float(i)
        let u = beat.timeline.phase(.announce, 24 + 6 * k, 40)
        guard u > 0 && u < 1 else { continue }
        let head = smooth(u, 0, 0.84)
        let tail = smooth(u, 0.36, 1)
        let energy = sin(.pi * u)
        var line = [V]()
        var widths = [V]()
        for j in 0...16 {
          let f = Float(j) / 16
          let q = tail + (head - tail) * f
          let a = k * 2.4 + 2.83 * q
          let normal = side * cos(a) + up * sin(a)
          let span = 1 - q
          let offset = axis * (0.94 * span) + normal * (span * 0.43)
          line.append(jaw + offset - up * (0.25 * span * span))
          widths.append(normal * (0.056 * sin(.pi * f) * energy))
        }
        strip(line, widths, C(1, 0.57, 0.69, 0.87 * energy), 1)
        puff(Puff(center: line[13], radius: 0.031 * energy, stretch: 1.4), axis, view)
      }
    }
    guard t > YawnBreath.blow else { return }
    let victim = breath.receiver
    // Target already includes the posed .52 chest socket. Continue from
    // there along the turned muzzle as the head tips back and then drops.
    let face = -axis * cos(victim.yaw) - side * sin(victim.yaw)
    let y: Float = beat.side < 0 ? 0.37 : -0.019
    let z: Float = beat.side < 0 ? 0.47 : 0.79
    let nose =
      target + face * (z * cos(victim.tilt) + y * sin(victim.tilt))
      + up * (y * cos(victim.tilt) - z * sin(victim.tilt))
    var balls = [Puff]()
    var fronts = [C.zero, C.zero, C.zero]
    for i in 0..<3 {
      let k = Float(i)
      let start = YawnBreath.blow + 4 * k
      let end = YawnBreath.catchAir + 6 * k
      guard t > start && t < end + 13 else { continue }
      let u = min(1, (t - start) / (end - start))
      let travel = u * (1 + (0.62 - 0.32 * k) * (1 - u))
      let arch = 4 * u * (1 - u)
      let a = k * 2.0944 - 0.47 + u * 2.86
      let roll = side * cos(a) + up * sin(a)
      let from = mouth(start)
      let to = nose + face * (0.31 * (1 - smooth(t, end - 2, end + 11)))
      // The tall cast spills down off the raised chin. The short cast
      // has to float up over the receiver's forepaws instead.
      let loft: Float = beat.side < 0 ? -0.11 + 0.16 * u : 0.19
      let core = from + (to - from) * travel + (roll * 0.23 + up * loft) * arch
      let fill = smooth(t, start, start + 11) * (1 - smooth(t, end + 1, end + 13))
      let squash = smooth(t, end - 6, end + 1) * (1 - smooth(t, end + 1, end + 11))
      let r = (0.194 - 0.031 * k) * fill * (1 + 0.23 * arch)
      let stretch = 1.38 - 0.45 * u - 0.44 * squash
      fronts[i] = C(core, fill * (0.19 + 0.1 * squash))
      balls.append(Puff(center: core, radius: r, stretch: stretch))
      // Lumps roll from the leading cap over the sides into the wake.
      for j in 0..<5 {
        let b = Float(j) * (2 * .pi / 5) + a * 0.46
        let curl = 2.64 * u + 0.48 * sin(3 * b + k)
        let rim = side * cos(b) + up * sin(b)
        let offset = rim * (0.91 * sin(curl)) + axis * (stretch * cos(curl))
        let size = r * (0.54 + 0.17 * cos(4 * b))
        balls.append(Puff(center: core + offset * r, radius: size, stretch: stretch))
      }
    }
    // A single thin bubble answers the three puffs. It lags the nod,
    // stretches, then breaks into beads on the upward catch.
    let swell = beat.timeline.envelope(.announce, 138, 161, 176, 180)
    let wobble = sin((t - 142) * 0.27)
    let follow = smooth(t, 161, 178)
    let blow = (0.247 + 0.023 * wobble) * swell
    let bubble = nose + face * (0.91 * blow) + up * ((0.15 + 0.23 * follow) * swell)
    if swell > 0 {
      let pop = smooth(t, 176, 180)
      balls.append(Puff(center: bubble, radius: blow, stretch: 1 + 0.19 * wobble, film: true))
      fronts[1] = C(bubble, (0.24 + 0.14 * pop) * swell)
    }
    if t > 176 {
      // Undo the live chest transform once. The beads have left the
      // muzzle and mustn't follow the second, smaller nod.
      let split = YawnBreath(clock: MoveTimeline(age: 176, hit: -1)).receiver
      let facing = -axis * cos(split.yaw) - side * sin(split.yaw)
      let mark =
        target + axis * (victim.position.y - split.position.y)
        + side * (victim.position.x - split.position.x)
      let origin =
        mark - face * (0.52 * sin(victim.tilt))
        + up * (split.lift - victim.lift - 0.52 * cos(victim.tilt))
      let reach = (0.52 + y) * sin(split.tilt) + z * cos(split.tilt) + 0.23
      let rise = (0.52 + y) * cos(split.tilt) - z * sin(split.tilt) + 0.38
      let center = origin + facing * reach + up * rise
      for i in 0..<11 {
        let k = Float(i)
        let u = (t - 176) / (23 + 7 * cos(3.4 * k))
        guard u < 1 else { continue }
        let ray = side * cos(2.4 * k) + axis * sin(2.4 * k)
        let loft = u * (0.58 + 0.27 * sin(4 * k) - 0.47 * u)
        let p = center + ray * (0.16 + 0.37 * u * (2 - u)) + up * loft
        let size = (0.034 + 0.016 * cos(5 * k)) * smooth(u, 0, 0.12)
        balls.append(Puff(center: p, radius: size * (1 - u * u), stretch: 1.41 - u))
      }
    }
    bend(axis, fronts[0], fronts[1], fronts[2])
    balls.sort { dot($0.center - $1.center, view) < 0 }
    for ball in balls { puff(ball, axis, view) }
  }

  private mutating func amnesia(_ beat: BattleBeat, _ root: V, _ axis: V, _ view: V) {
    let t = beat.age
    guard t > 22 && t < 196 else { return }
    let thought = LostThought(beat.timeline)
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let p = thought.pose
    let foot = root - up * p.lift - axis * p.position.y - side * p.position.x
    let turn = axis * cos(p.yaw) + side * sin(p.yaw)
    let spring = smooth(t, 24, 54)
    let blink = beat.timeline.envelope(.announce, 116, 127, 129, 139)
    // Keep the jewel over the broad forehead, forward of the dorsal fin.
    // The long barbels sweep through the lower half of this space.
    let height = 0.86 + 0.37 * spring - 0.32 * thought.fold - 0.08 * thought.tap
    let crown = root + turn * (beat.side < 0 ? 0.94 : 0.69) + up * height
    let jewel = crown + side * (0.14 * thought.cant) - turn * (0.12 * thought.fold)
    let color = C(0.42, 0.23, 1, 1)
    illuminate(Impact(tint: color))
    let warm = beat.timeline.envelope(.announce, 22, 57, 115, 132)
    let a = smooth(t, 125, 164)
    let b = smooth(t, 145, 192)
    let low = foot + axis * (2.35 * a - 1.08) + up * (0.08 + 0.73 * a)
    let high = foot + axis * (2.62 * b - 1.19) + up * (0.13 + 0.97 * b)
    bend(
      axis, C(jewel, warm * (0.19 + 0.23 * thought.tap) + 0.37 * blink),
      C(low, 1.94 * a * (1 - a)), C(high, 2.32 * b * (1 - b)))
    if t < 136 {
      let lag = LostThought(MoveTimeline(age: t - 4, hit: -1))
      let size = smooth(t, 22, 40) * (1 - smooth(t, 126, 136))
      let rock = 0.32 * lag.cant - 0.16 * sin((t - 48) * 0.13) * (1 - warm)
      let angle = 0.23 * beat.side + 0.22 * thought.cant + 0.73 * thought.fold
      let width = V(cos(angle), 0, -sin(angle))
      let x = width * cos(rock) + up * sin(rock)
      let y = up * cos(rock) - width * sin(rock)
      let z = cross(x, y)
      let lift = 0.053 * sin((t - 41) * 0.19) * (1 - smooth(t, 58, 76))
      let rise = 1 + lift + 0.09 * (lag.tap - thought.tap)
      // Draw from the stem to the tip, then tuck the whole question into the jewel.
      let traced = smooth(t, 34, 65)
      let grow = traced * (1 - smooth(t, 114, 127))
      if grow > 0.012 {
        questionHook(jewel, x, y, z, view, traced, grow, rise, t)
      }
      // A loose cut stone bobs below the hook. Its spin accelerates just
      // before both vanish into the head, winding up the two counter-turns.
      let spin = t * 0.064 + 1.87 * thought.fold
      let bounce = 0.064 * (thought.tap - lag.tap)
      let gem = jewel + y * bounce
      let r = (0.073 + 0.038 * blink) * size
      for i in 0..<6 {
        let mid = spin + Float(i) * .pi / 3
        let out = x * cos(mid) + z * sin(mid)
        let edge = (z * cos(mid) - x * sin(mid)) * (0.5 * r)
        let belt = gem + out * (0.866 * r)
        for sign: Float in [-1, 1] {
          let normal = out + y * (0.74 * sign)
          guard dot(normal, view) > 0 else { continue }
          let glint = max(0, dot(out, view))
          let top = gem + y * (sign * 1.22 * r)
          let cut = C(0.13 + 0.67 * glint, 0.06 + 0.39 * glint, 0.96, 1)
          let pole = sign > 0 ? C(1, 0.96, 0.69, 1) : C(0.16, 0.026, 0.42, 1)
          vertices.append(Vertex(position: belt - edge, color: cut))
          vertices.append(Vertex(position: belt + edge, color: cut))
          vertices.append(Vertex(position: top, color: pole))
        }
      }
    }
    if t > 125 {
      for layer in 0...1 {
        thoughtShell(foot, axis, view, t - 125 - 20 * Float(layer), layer == 1)
      }
    }
  }

  // Sweep an octagonal section up the neck, over the curl and down to
  // the ball terminal. The tip comes forward while the stem bows away.
  private mutating func questionHook(
    _ origin: V, _ x: V, _ y: V, _ z: V, _ view: V,
    _ traced: Float, _ grow: Float, _ rise: Float, _ t: Float
  ) {
    func path(_ f: Float) -> V {
      let u = f / 0.39
      let a = (f - 0.39) * (Float.pi / 0.61)
      let dx = u < 1 ? 0.168 * u * u * (3 - 2 * u) : 0.168 * cos(a)
      let dy = u < 1 ? 0.16 + 0.21 * u : 0.37 + 0.156 * sin(a)
      let dz = 0.061 * sin(f * 6.1 - 2.4 + 0.43 * sin(t * 0.14))
      return origin + (x * dx + y * (dy * rise) + z * dz) * grow
    }
    let sun = V(-0.46, 0.85, 0.26)
    var prior = [V](repeating: .zero, count: 9)
    for j in 0...32 {
      let u = Float(j) / 32
      let f = traced * u
      let point = path(f)
      let tangent = normalize(path(f + 0.01) - path(f - 0.01))
      let across = normalize(cross(tangent, z))
      let normal = cross(across, tangent)
      let end = smooth(u, 0, 0.052) * (1 - smooth(u, 0.94, 1))
      let radius = grow * (0.052 + 0.02 * sin(f * .pi) + 0.022 * smooth(f, 0.85, 0.96))
      let glint = max(0, cos(2 * .pi * f - t * (.pi / 8)))
      var last = V.zero
      for i in 0...8 {
        let angle = (Float(i) - 0.5) * (.pi / 4)
        let radial = normal * cos(angle) + across * sin(angle)
        let next = point + radial * (radius * sqrt(end))
        if i > 0 {
          let a = prior[i - 1]
          let b = prior[i]
          let n = cross(b - last, next - a)
          if j > 0 && dot(n, view) > 0 {
            let light = smooth(dot(normalize(n), sun), -0.71, 0.79)
            let amber = V(0.35, 0.054, 0.016) + V(0.65, 0.6, 0.08) * light
            let fire = V(1, 0.61, 0.065) + V(0, 0.37, 0.55) * glint
            let dark = V(0.16, 0.024, 0.39) + V(0.32, 0.11, 0.37) * light
            let hue = i == 1 ? fire : i == 2 || i == 8 ? amber : dark
            let shine = V(repeating: 0.23 * glint * glint)
            let low = C(hue, 1)
            let high = C(hue + shine, 1)
            if j == 1 || j == 32 {
              vertices.append(Vertex(position: a, color: low))
              vertices.append(Vertex(position: j == 1 ? next : b, color: j == 1 ? high : low))
              vertices.append(Vertex(position: last, color: high))
            } else {
              quad(a, b, next, last, low, high)
            }
          }
          prior[i - 1] = last
        }
        if i == 8 { prior[i] = next }
        last = next
      }
    }
  }

  // Two fluted shells spring from the same footprint, turning in opposite
  // directions. Each rib traces a meridian from the turf to the crown.
  private mutating func thoughtShell(
    _ foot: V, _ axis: V, _ view: V, _ h: Float, _ outer: Bool
  ) {
    guard h > 0 && h < 51 else { return }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let sign: Float = outer ? -1 : 1
    let turn = sign * (0.96 * smooth(h, 0, 45) + 0.26)
    let count = 10
    for pass in 0...1 {
      for i in 0..<count {
        let k = Float(i)
        let angle = (k * (2 * .pi / Float(count))) + turn
        let out = axis * cos(angle) + side * sin(angle)
        let facing = dot(out, view)
        guard (facing > 0) == (pass == 1) else { continue }
        let time = h - 3 * (1 + cos(k * 2.51))
        let head = smooth(time, 0, 32)
        let tail = smooth(time, 14, 45)
        guard head > tail else { continue }
        let power = smooth(time, 0, 9) * (1 - smooth(time, 30, 45))
        let flash = smooth(cos(angle * 2 - h * 0.17), 0.12, 1)
        let opacity = power * (1 - 0.56 * max(0, facing))
        let shade = C(0.08, 0.021, 0.39, opacity * 0.37)
        let light = outer ? V(0.039, 0.75, 1) : V(0.79, 0.18, 1)
        let facet = C(light, (0.46 + 0.24 * flash) * opacity)
        let edge = C(0.88, 0.91, 1, 0.87 * opacity)
        var ridge = [V]()
        var widths = [V]()
        var left = V.zero
        var right = V.zero
        for j in 0...14 {
          let f = Float(j) / 14
          let u = tail + (head - tail) * f
          let a = angle + sign * (u - 0.5) * 0.78
          let radial = axis * cos(a) + side * sin(a)
          let tangent = cross(up, radial)
          let radius: Float = (outer ? 0.99 : 0.83) * (0.83 + 0.19 * sin(.pi * u) - 0.43 * u * u)
          // Wrap the leading cheek before curling back over the brow.
          let lip = smooth(cos(a), 0.1, 1) * (1 - smooth(u, 0.36, 0.96))
          let center = foot + axis * (0.29 - 0.12 * u) + (axis * 0.29 + side * 0.33) * lip
          let p = center + radial * radius + up * (0.205 + (outer ? 1.5 : 1.31) * u)
          let belly = (0.04 + 0.96 * sin(.pi * f)) * power
          let width = tangent * (0.267 * radius * belly)
          let spine = p + (radial + up * u) * (0.076 * belly)
          if let last = ridge.last {
            quad(left, p - width, spine, last, shade, facet)
            // A fleck of the gold hook runs up each glass rib.
            let glint = smooth(f, 0.67, 0.96) * (0.62 + 0.38 * flash)
            let gold = C(1, 0.66, 0.055, opacity)
            quad(last, spine, p + width, right, edge, shade + (gold - shade) * glint)
          }
          left = p - width
          right = p + width
          ridge.append(spine)
          widths.append(tangent * (0.052 * belly))
        }
        strip(ridge, widths, C(light, (0.32 + 0.54 * flash) * opacity), 1)
      }
    }
  }
}
