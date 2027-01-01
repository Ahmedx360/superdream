import simd

private func frostArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

// The HP write can interrupt even the first step. Finish closing the ice on
// the independent clock, hold the compression for two ticks, then split it.
private struct ColdSnap {
  let t, hit, close, split, hold: Float

  init(_ beat: BattleBeat) {
    t = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    close = smooth(hit, 0, 5)
    split = hit - 7
    hold = 1 - smooth(t, 221, 262)
  }

  func grow(_ start: Float, _ end: Float, retract: Bool = true) -> Float {
    let loaded = smooth(t, start, end) * (retract ? hold : 1)
    return loaded + (1 - loaded) * close
  }
}

// First ground contacts of the three big stones. Their second contacts are
// downwind, after a much shallower flight.
private let hailFalls: [(tick: Float, along: Float, near: Float)] = [
  (74, 0.73, 0.77), (106, 0.32, 0.56), (139, 1.68, -0.74),
]

extension BattleBeat {
  func poseFrost(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let step: Pose
    switch move.rawValue {
    case "sheer cold":
      step = coldStep(ColdSnap(self), casting)
    case "hail":
      step = hailStep(casting)
    default: return false
    }
    guard casting || !missed else { return true }
    let actor = casting ? side : -side
    let near = V2(-forward.y, forward.x) * actor
    p.position += near * step.position.x + forward * step.position.y
    p.tilt += step.tilt
    p.yaw += side * step.yaw
    p.action += SIMD4(step.action.x, step.action.y, side * step.action.z, 0)
    p.flash += step.flash
    p.scale *= step.scale

    // Field pitches about the origin after skinning. Leave clearance for
    // the bank and lateral spread on the unskinned path as well.
    let pitch = sin(step.tilt)
    let spread = 1 + 0.31 * step.action.x
    let toe = (actor > 0 ? 0.464 : 0.209) * pitch * spread
    let rear = actor > 0 ? -0.47 * pitch - 0.017 : -0.32 * pitch - 0.026
    let bank = 0.19 * abs(sin(step.action.z))
    p.lift += step.lift + max(0, toe, rear) + bank
    if move.rawValue == "sheer cold" && !missed && active {
      // RescueRig lowers the guard's hips even on a long wait for damage.
      // Its landing fold also affects the attacker, on the same hit clock.
      let brace = casting ? 0 : smooth(age, 110, 170) * (1 - resolve)
      p.lift += (actor > 0 ? 0.032 : 0.037) * brace
      p.lift += (actor > 0 ? 0.013 : 0.053) * max(0, landing)
    }
    return true
  }

  private func coldStep(_ ice: ColdSnap, _ casting: Bool) -> Pose {
    let t = ice.t
    let h = ice.hit
    let r = ice.split
    let cue = MoveTimeline(age: t, hit: r)
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      // Draw in, lift the leading foot, drive the cold into the ground.
      // Slowly lever the ice up, then snap the weight through the front foot.
      let load = ice.hold * (1 - ice.close)
      let coil = cue.envelope(.announce, 3, 24, 28, 41) * load
      let rise = frostArc(t, 27, 53) * load
      let stamp = cue.envelope(.announce, 44, 55, 58, 78) * load
      let draw = smooth(t, 73, 131) * load
      let strain = draw * sin((t - 108) * 0.107)
      let thrust = ice.close * (1 - smooth(r, 1, 9))
      let stride = smooth(t, 27, 52)
      let drive =
        (stride * load + (0.46 + 0.54 * stride) * ice.close)
        * (1 - smooth(r, 5, 21))
      let recoil = frostArc(r, 5, 21)
      let land = cue.envelope(.hit, 18, 22, 23, 29)
      p.position.x = 0.083 * coil - 0.085 * rise + 0.05 * draw - 0.063 * thrust
      p.position.y = -0.126 * coil + 0.246 * drive - 0.119 * draw + 0.074 * thrust
      p.yaw = 0.41 * coil + 0.22 * rise - 0.32 * stamp + 0.26 * draw - 0.37 * thrust
      p.tilt = 0.164 * coil - 0.24 * rise + 0.24 * stamp - 0.063 * draw + 0.019 * strain
      p.tilt += 0.26 * thrust - 0.136 * recoil + 0.096 * land
      p.lift = 0.228 * rise + 0.144 * recoil
      p.action.x = 0.228 * coil + 0.277 * stamp + 0.18 * thrust + 0.14 * land
      p.action.y = 0.53 * rise + 0.72 * draw + 0.06 * strain + 0.35 * thrust
      p.action.z = 0.11 * coil - 0.106 * stamp + 0.071 * draw - 0.135 * thrust
    } else {
      // The guard watches the frost climb. No hit reaction until the jaws
      // close. Lock the shoulders in place before the whole body kicks loose.
      let watch = smooth(t, 68, 117) * ice.hold * (1 - ice.close)
      let check = cue.envelope(.announce, 83, 97, 103, 120) * (1 - ice.close)
      let pin = smooth(h, 2, 5) * (1 - smooth(r, 0, 4))
      let kick = frostArc(r, 0, 13)
      let land = cue.envelope(.hit, 10, 14, 15, 22)
      let back = knockout ? 0 : frostArc(r, 16, 27)
      let set = knockout ? 0 : cue.envelope(.hit, 24, 27, 27, 30)
      let skate = min(1, max(0, r / 13))
      let stop = 1 - smooth(r, 16, knockout ? 53 : 27)
      p.position.x = 0.083 * smooth(r, 0, 11) * stop
      p.position.y = -(0.042 * pin + 0.437 * skate * (2 - skate)) * stop
      p.tilt = 0.084 * check - 0.048 * watch + 0.146 * pin - 0.326 * kick
      p.tilt += 0.159 * land - 0.096 * back + 0.075 * set
      p.yaw = -0.168 * check + 0.094 * watch + 0.174 * pin - 0.31 * kick + 0.15 * land
      p.action.x = 0.083 * watch + 0.27 * pin + 0.238 * land + 0.114 * set
      p.action.z = -0.06 * check + 0.13 * pin - 0.179 * kick + 0.062 * land
      p.lift = 0.264 * kick + 0.118 * back + 0.011 * land
      p.flash = 0.36 * pin + 0.18 * kick
      if knockout {
        let slump = cue.envelope(.hit, 16, 23, 29, 43)
        p.tilt += 0.13 * slump
        p.action.x += 0.19 * slump
        p.flash += smooth(h, 32, 61)
        p.lift += 0.56 * smooth(h, 33, 78)
        p.scale *= 1 - smooth(h, 50, 78)
      }
    }
    return p
  }

  private func hailStep(_ casting: Bool) -> Pose {
    let cue = timeline
    let first = hailFalls[0].tick
    let second = hailFalls[1].tick
    let last = hailFalls[2].tick
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      // Scoop the seeds up past one shoulder. Land just ahead of the
      // first return. The second stone skips by the near shoulder.
      let scoop = cue.envelope(.announce, 3, 24, 26, 39)
      let toss = cue.envelope(.announce, 25, 40, 44, 61)
      let vault = frostArc(age, 29, 59)
      let catchFoot = cue.envelope(.announce, 55, 61, 63, 75)
      let tuck = cue.envelope(.announce, first - 4, first + 3, first + 5, first + 17)
      let hop = frostArc(age, second - 13, second + 10)
      let slip = cue.envelope(.announce, second - 13, second + 9, 151, 174)
      let land = cue.envelope(.announce, second + 6, second + 12, second + 14, second + 27)
      let look = cue.envelope(.announce, 123, 140, 147, 162)
      let home = frostArc(age, 151, 174)
      let set = cue.envelope(.announce, 170, 176, 179, 192)
      p.position.x = 0.11 * scoop - 0.143 * vault - 0.27 * slip
      p.position.y = 0.138 * scoop + 0.11 * toss - 0.091 * tuck - 0.184 * slip
      p.yaw = 0.6 * scoop - 0.61 * toss - 0.17 * catchFoot + 0.22 * tuck
      p.yaw += 0.43 * hop - 0.227 * look - 0.145 * home
      p.tilt = 0.214 * scoop - 0.301 * toss + 0.187 * catchFoot + 0.135 * tuck
      p.tilt += -0.176 * hop + 0.18 * land - 0.103 * look + 0.079 * set
      p.action.x = 0.244 * scoop + 0.24 * catchFoot + 0.168 * tuck + 0.225 * land + 0.107 * set
      p.action.y = 0.96 * toss + 0.53 * hop + 0.37 * look
      p.action.z = -0.143 * scoop + 0.18 * toss - 0.095 * tuck + 0.137 * hop - 0.097 * land
      p.lift = 0.305 * vault + 0.215 * hop + 0.117 * home
    } else {
      // Follow the rising seeds, duck under the gust, scramble clear of
      // the last fall and shake the pellets out on the way back.
      let follow = cue.envelope(.announce, 38, 65, 76, 101)
      let duck = cue.envelope(.announce, 89, 103, 110, 128)
      let skip = frostArc(age, last - 9, last + 10)
      let slip = cue.envelope(.announce, last - 9, last + 10, 167, 186)
      let land = cue.envelope(.announce, last + 7, last + 12, last + 14, last + 23)
      let shake = cue.envelope(.announce, 153, 158, 165, 174) * sin((age - 156) * 0.61)
      let back = frostArc(age, 167, 186)
      let set = cue.envelope(.announce, 183, 188, 189, 200)
      p.position.x = 0.205 * slip + 0.057 * duck
      p.position.y = -0.082 * duck - 0.259 * slip
      p.yaw = 0.23 * follow - 0.29 * duck + 0.354 * skip + 0.197 * shake
      p.tilt = -0.165 * follow + 0.147 * duck - 0.19 * skip + 0.167 * land
      p.tilt += -0.083 * back + 0.072 * set
      p.lift = 0.178 * skip + 0.084 * back
      p.action.x = 0.16 * duck + 0.22 * land + 0.11 * set
      p.action.z = 0.092 * duck - 0.13 * skip + 0.107 * shake
    }
    return p
  }
}

extension BattleInk {
  mutating func drawFrost(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let cold = beat.move.rawValue == "sheer cold"
    guard cold || beat.move.rawValue == "hail" else { return false }
    guard !beat.missed else { return true }

    // Recover the print from the translated root. A self-targeted weather
    // cast may supply the very same fighter in both sockets in a pair lane.
    let forward = V2(axis.x, axis.z)
    let up = V(0, 1, 0)
    let near = cross(axis, up) * beat.side
    var cast = Pose(position: .zero, yaw: 0)
    _ = beat.poseFrost(&cast, forward: forward, casting: true)
    let start = root - V(cast.position.x, cast.lift, cast.position.y)
    if cold {
      // The other socket is .52 up the pitched and scaled bind axis.
      // Leave the shell on that mark when the victim is thrown clear.
      var victim = Pose(position: .zero, yaw: beat.side > 0 ? -0.927 : 2.215)
      _ = beat.poseFrost(&victim, forward: -forward, casting: false)
      let facing = V(sin(victim.yaw), 0, cos(victim.yaw))
      let chest = up * cos(victim.tilt) + facing * sin(victim.tilt)
      let offset = V(victim.position.x, victim.lift, victim.position.y)
      let mark = target - offset - chest * (0.52 * victim.scale)
      sheerCold(ColdSnap(beat), start, mark, axis, near, view)
    } else {
      hailStorm(beat.age, start, axis, near, view)
    }
    return true
  }

  private mutating func iceFace(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C) {
    vertices.append(Vertex(position: a, color: x))
    vertices.append(Vertex(position: b, color: y))
    vertices.append(Vertex(position: c, color: z))
  }

  // Small, solid double points. A dark cut on the underside reads against
  // sunlit grass. As a chip tumbles, different cuts pick up the sky.
  private mutating func splinter(
    _ p: V, _ ray: V, _ roll: Float, _ size: Float, _ aspect: Float, _ view: V
  ) {
    guard size > 0.001 else { return }
    let up = V(0, 1, 0)
    let a = (ray * cos(roll) + up * sin(roll)) * (size * aspect)
    let b = (up * cos(roll) - ray * sin(roll)) * size
    let c = cross(ray, up) * (0.72 * size)
    let clearance = max(-a.y, 0.74 * a.y, abs(b.y))
    let center = V(p.x, max(p.y, 0.017 + clearance), p.z)
    let tip = center + a
    let heel = center - a * 0.74
    var x = center + b
    for y in [center + c, center - b, center - c, center + b] {
      for end in [tip, heel] {
        let u = end == tip ? x : y
        let v = end == tip ? y : x
        let n = cross(v - u, end - u)
        guard dot(n, view) > 0 else { continue }
        let sky = smooth(normalize(n).y, -0.67, 0.73)
        let tint = V(0.064, 0.237, 0.59) + V(0.79, 0.72, 0.41) * sky
        iceFace(u, v, end, C(tint * 0.76, 1), C(tint, 1), C(0.92, 1, 1, 1))
      }
      x = y
    }
  }

  private mutating func iceShadow(_ p: V, _ ray: V, _ radius: Float, _ alpha: Float) {
    guard alpha > 0.001 else { return }
    let center = V(p.x, 0.023, p.z)
    let across = cross(ray, V(0, 1, 0))
    let dark = C(0.025, 0.06, 0.17, alpha)
    var last = center + ray * radius
    for i in 1...10 {
      let a = Float(i % 10) * .pi / 5
      let next = center + (ray * cos(a) + across * (0.78 * sin(a))) * radius
      iceFace(center, last, next, dark, .zero, .zero)
      last = next
    }
  }

  // A triangular ridge with a tapering keel. Build the veins in the plane
  // of the meadow, so even the forks have relief in a low reverse shot.
  private mutating func rime(_ a: V, _ b: V, _ width: Float, _ heat: Float) {
    guard width > 0.001, length_squared(b - a) > 0.00001 else { return }
    let up = V(0, 1, 0)
    let rim = normalize(cross(b - a, up)) * width
    let crown = a + up * (width * 1.52)
    let indigo = C(0.041, 0.22, 0.56, 0.86)
    let blue = C(0.16, 0.73, 0.96, 0.95)
    let white = C(0.58 + 0.42 * heat, 0.97, 1, 1)
    let shoulder = crown - rim * 0.21 - up * (width * 0.32)
    iceFace(a - rim, b, shoulder, indigo, blue, white)
    iceFace(shoulder, b, crown, white, blue, white)
    iceFace(a + rim, crown, b, blue, white, white)
    iceFace(a - rim, crown, a + rim, indigo, blue, indigo)
  }

  private mutating func iceFern(
    _ base: V, _ ray: V, _ reach: Float, _ growth: Float, _ weight: Float
  ) {
    guard growth > 0.01, weight > 0.001 else { return }
    let across = cross(ray, V(0, 1, 0))
    let span = reach * growth
    let width = weight * min(1, growth * 5)
    rime(base, base + ray * span, width, growth)
    for j in 1...3 {
      let u = Float(j) * 0.22
      let fork = smooth(growth, u, u + 0.31)
      guard fork > 0 else { continue }
      let joint = base + ray * (reach * u)
      for sign: Float in [-1, 1] {
        let dir = ray * 0.54 + across * (0.84 * sign)
        let length = reach * (0.38 - 0.32 * u) * fork
        rime(joint, joint + dir * length, width * 0.64 * fork, fork)
      }
    }
  }
}

extension BattleInk {
  private mutating func sheerCold(
    _ ice: ColdSnap, _ start: V, _ mark: V, _ axis: V, _ near: V, _ view: V
  ) {
    let t = ice.t
    let r = ice.split
    guard r < 30, ice.hit >= 0 || (t > 9 && t < 262) else { return }
    let up = V(0, 1, 0)
    let foot = start + axis * 0.48 + up * 0.019
    let end = mark + up * 0.019
    let line = end - foot
    let travel = ice.grow(51, 105, retract: false)
    func track(_ u: Float) -> V {
      let offset = sin(u * 14) * 0.073 * (4 * u * (1 - u))
      return foot + line * u + near * offset
    }
    let front = track(travel)
    let seed = ice.grow(9, 44) * (1 - smooth(t, 71, 122)) * (1 - ice.close)
    let frost = ice.grow(51, 70) * (1 - smooth(r, 1, 19))
    let shell = ice.grow(96, 153)
    let burst = smooth(r, 0, 12)
    let snap = ice.close * (1 - smooth(r, 0, 10))
    let tint = C(0.16, 0.73, 1, 1)
    let source = mark - axis * 0.14 + up * 0.59
    if r >= 0 && r < 15 {
      illuminate(
        Impact(source: C(source, r + 1), impulse: C(normalize(axis + up * 0.43), 1.08), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    let pressure = 4 * travel * (1 - travel) * frost
    let lift = shell * (1 - smooth(r, 0, 8))
    bend(
      axis, C(foot, 0.34 * seed), C(front + up * 0.12, 0.87 * pressure),
      C(end + up * (0.55 * lift) + axis * (1.12 * burst), 0.29 * lift + 0.69 * snap))

    // A sixfold print opens beneath the raised foot. On the stamp, two
    // ranks of needles race down the lane and fan out around the guard.
    for i in 0..<6 {
      let a = Float(i) * .pi / 3
      let ray = axis * cos(a) + near * sin(a)
      iceFern(foot, ray, 0.63, ice.grow(9, 45), 0.041 * seed)
      iceFern(end, ray, 1.11, ice.grow(92, 130), 0.055 * frost)
    }
    if frost > 0 {
      let thawStart = ice.grow(96, 153, retract: false)
      for i in 0..<12 {
        let k = Float(i)
        let u = k / 12
        let grow = smooth(travel, u, u + 0.11)
        guard grow > 0 else { continue }
        let fade = 1 - smooth(travel - u, 0.26, 0.93) * 0.73
        let thaw = 1 - smooth(thawStart, 0.16 + 0.6 * u, 0.64 + 0.6 * u)
        let crest = frost * fade * thaw
        let base = track(u)
        rime(base, track(min(travel, u + 0.102)), 0.059 * crest, pressure)
        let sign: Float = i.isMultiple(of: 2) ? -1 : 1
        let ray = axis * 0.6 + near * (0.8 * sign)
        let span = 0.3 + 0.23 * u + 0.081 * sin(k * 3.73)
        iceFern(base, ray, span, grow, 0.039 * crest)
        let point = base + ray * (span * grow * 0.73)
        let size = (0.062 + 0.023 * sin(k * 2.48)) * grow * crest
        let roll = 0.55 + 0.83 * grow
        splinter(point + up * (size * 2.4), ray, roll, size, 3.3, view)
      }
    }

    guard shell > 0.002 else { return }
    let mass = shell * (1 - smooth(r, 3, 27))
    iceShadow(mark, axis, 1.13 * mass, 0.76 * mass)
    glacier(ice, end, axis, near, view, shell)

    // Slender crystals grow outside the cut faces, then pinwheel out
    // ahead of the much heavier plates, leaving the center clear.
    for i in 0..<24 {
      let k = Float(i)
      let a = k * 2.39996
      let ray = axis * cos(a) + near * sin(a)
      let high = 0.5 + 0.5 * cos(k * 4.37)
      let age = r - 0.57 * Float(i % 4)
      let f = min(1, max(0, age / (14 + 8 * high)))
      let size = (0.037 + 0.052 * high) * shell * (1 - smooth(f, 0.61, 1))
      let reach = 0.68 + 0.22 * sin(k * 1.74) + f * (0.71 + 0.52 * high)
      let rise = 4 * f * (1 - f) * (0.41 + 0.86 * abs(sin(k * 5.7)))
      let tilt = 0.83 + 0.4 * high + f * (5 + 4 * cos(k))
      let p = end + ray * reach + up * (rise + size * 2.5)
      splinter(p, ray, tilt, size, 2.1 + 1.4 * high, view)
    }
  }

  // Each triangular pane is a shallow solid. The crease between adjoining
  // panes is the actual break line. No swap to a separate debris mesh.
  private struct Pane {
    var a, b, c, back: V
    var center: V { (a + b + c + back) * 0.25 }

    mutating func release(_ r: Float, _ k: Float, _ ray: V) {
      guard r > 0 else { return }
      let up = V(0, 1, 0)
      let pivot = center
      let spin = normalize(cross(up, ray) + up * (0.76 * cos(k * 4.6)))
      let time = min(r, 18) + 0.27 * max(0, r - 18)
      let turn = simd_quatf(angle: (0.146 + 0.073 * sin(k * 7.1)) * time, axis: spin)
      let scale = 1 - smooth(r, 12 + 2 * sin(k), 23 + 4 * cos(k))
      let drift = ray * (time * (0.055 + 0.027 * cos(k * 1.67)))
      let fall = r * (0.124 + 0.041 * sin(k * 3.4) - 0.0105 * r)
      func cast(_ p: V) -> V { pivot + drift + turn.act((p - pivot) * scale) }
      a = cast(a)
      b = cast(b)
      c = cast(c)
      back = cast(back)
      let lift = max(0.02 - min(a.y, b.y, c.y, back.y), fall)
      a.y += lift
      b.y += lift
      c.y += lift
      back.y += lift
    }
  }

  private mutating func glacier(
    _ ice: ColdSnap, _ mark: V, _ axis: V, _ near: V, _ view: V, _ shell: Float
  ) {
    let up = V(0, 1, 0)
    let lock = ice.close
    let r = ice.split
    let crown = mark + up * (shell * (1.76 - 0.29 * lock)) - axis * (0.12 * shell)
    func edge(_ i: Int) -> (V, V) {
      let k = Float(i % 8)
      let a = 0.18 + k * .pi / 4
      let ray = axis * (1.28 * cos(a)) + near * sin(a)
      let toe = mark + ray * (0.69 - 0.045 * lock)
      let shoulder = 1.16 + 0.21 * sin(k * 2.71 + 1.4) - 0.17 * lock
      let spread = 0.77 + 0.16 * (1 - shell) - 0.103 * lock
      return (toe, mark + ray * spread + up * (shell * shoulder))
    }

    var panes = [Pane]()
    panes.reserveCapacity(24)
    for i in 0..<8 {
      let (a, b) = edge(i)
      let (c, d) = edge(i + 1)
      let top = smooth(shell, 0.52, 1)
      let peak = (b + d) * (0.5 * (1 - top)) + crown * top
      for (j, triangle) in [(a, c, b), (b, c, d), (b, d, peak)].enumerated() {
        let (x, y, z) = triangle
        let middle = (x + y + z) / 3
        let radial = V(middle.x - mark.x, 0, middle.z - mark.z)
        let ray = normalize(radial)
        let thick = (0.069 + 0.127 * lock) * shell
        let inner = middle - (ray + up * (j == 2 ? 0.82 : 0)) * thick
        let seed = Float(i * 3 + j)
        var pane = Pane(a: x, b: y, c: z, back: inner)
        pane.release(r, seed, ray)
        if length_squared(cross(pane.b - pane.a, pane.c - pane.a)) > 0.0000001 {
          panes.append(pane)
        }
      }
    }
    // Ink depth-tests against the fighters, but cannot depth-write. Paint
    // the far glass first and keep the near windows clear over the face.
    panes.sort { dot($0.center - $1.center, view) < 0 }
    let whiteout = lock * (1 - smooth(r, 0, 6))
    let loose = smooth(r, 0, 3)
    for pane in panes {
      let a = pane.a
      let b = pane.b
      let c = pane.c
      let center = (a + b + c) / 3
      let normal = normalize(cross(b - a, c - a))
      let n = dot(normal, center - pane.back) < 0 ? -normal : normal
      let face = dot(n, view)
      let rim = 1 - abs(face)
      let glint = smooth(dot(n, normalize(view + V(-0.43, 0.82, 0.38))), 0.83, 1)
      let flash = max(0.88 * whiteout, glint)
      let density = 0.14 + 0.39 * rim + 0.12 * flash + 0.24 * loose
      let depth = V(0.041, 0.132, 0.57)
      let sky = V(0.31, 0.85, 1)
      let hue = depth + (sky - depth) * smooth(n.y, -0.31, 0.5)
      let body = hue + V(0.61, 0.24, 0.07) * flash
      let glass = C(body, density * shell)
      let tip = C(sky + V(0.64, 0.15, 0) * flash, min(1, density + 0.17) * shell)
      let bevel = C(0.19 + 0.67 * flash, 0.74 + 0.26 * flash, 1, 0.69 * shell)
      let lip = C(0.86, 1, 1, 0.97 * shell)
      if loose > 0 {
        let dark = C(depth, loose * 0.92)
        for (x, y) in [(a, b), (b, c), (c, a)] {
          let cut = cross(y - x, pane.back - x)
          if dot(cut, view) * dot(cut, x - center) > 0 {
            iceFace(x, y, pane.back, tip, glass, dark)
          }
        }
      }
      if face < 0 && loose == 1 { continue }
      iceFace(a, b, c, glass, tip, glass)
      if face > 0 && lock < 1 {
        // Reflected light travels up the actual cuts, sharply changing
        // width at each ridge. Keep the head visible through the window.
        let time = ice.t - 114 - 9 * dot(n, near)
        let scan = time.truncatingRemainder(dividingBy: 56) / 56
        let power = shell * (1 - lock) * (0.48 + 0.42 * rim)
        reflection(pane, height: scan * 2.37 - 0.31, origin: mark, axis: axis, power: power)
      }
      let inset = 0.031 + 0.066 * lock
      for (x, y) in [(a, b), (b, c), (c, a)] {
        let u = x + (center - x) * inset
        let v = y + (center - y) * inset
        quad(x, y, v, u, bevel, C(depth, 0.32 * shell))
        let middle = x + (y - x) * 0.54
        iceFace(x, middle, u, lip, bevel, glass)
      }
    }
  }

  private mutating func reflection(
    _ pane: Pane, height: Float, origin: V, axis: V, power: Float
  ) {
    let normal = V(0, 1, 0) + axis * 0.34
    func level(_ p: V) -> Float { dot(p - origin, normal) }
    var lo = pane.a
    var mid = pane.b
    var hi = pane.c
    if level(lo) > level(mid) { swap(&lo, &mid) }
    if level(mid) > level(hi) { swap(&mid, &hi) }
    if level(lo) > level(mid) { swap(&lo, &mid) }
    let minY = level(lo)
    let y = level(mid)
    let maxY = level(hi)
    guard height >= minY, height < maxY else { return }
    let u = (height - minY) / (maxY - minY)
    let x = lo + (hi - lo) * u
    let z =
      height < y
      ? lo + (mid - lo) * ((height - minY) / (y - minY))
      : mid + (hi - mid) * ((height - y) / (maxY - y))
    let white = C(0.85, 1, 1, power)
    iceFace(x, z, x + (hi - x) * (0.27 * u), white, white, C(0.37, 0.83, 1, 0))
    iceFace(x, z, z + (lo - z) * 0.039, white, white, white)
  }
}

extension BattleInk {
  // Hail has a milky cap, a band of clear blue ice and a chipped underside.
  // Tilt the entire stone about its transverse axis as it picks up topspin.
  private mutating func hailstone(
    _ point: V, _ wind: V, _ roll: Float, _ radius: Float, _ view: V
  ) {
    guard radius > 0.002 else { return }
    let up = V(0, 1, 0)
    let across = cross(wind, up)
    let pole = up * cos(roll) + wind * sin(roll)
    let along = wind * cos(roll) - up * sin(roll)
    let center = point + up * radius
    let top = center + pole * radius
    let bottom = center - pole * (0.94 * radius)
    let light = normalize(V(-0.42, 0.87, -0.28) + view)
    let count = 8
    func section(_ i: Int) -> (V, V, V) {
      let k = Float(i % count)
      let a = k * (.pi / 4)
      let n = along * cos(a) + across * sin(a)
      let rough = sin(k * 4.71 + 0.61)
      let lower = n * (0.71 + 0.062 * rough) - pole * (0.57 - 0.092 * rough)
      let belt = n * (0.939 + 0.057 * rough) + pole * (0.07 + 0.155 * rough)
      let upper = n * (0.68 - 0.11 * rough) + pole * (0.666 + 0.082 * rough)
      return (center + lower * radius, center + belt * radius, center + upper * radius)
    }
    // Give the far cuts a first pass so grazing facets stay closed under
    // the perspective lens, even at the opposite end of the lane.
    for front in [false, true] {
      var (a, b, c) = section(0)
      for i in 1...count {
        let (d, e, f) = section(i)
        defer { (a, b, c) = (d, e, f) }
        let radial = normalize(b + e - center * 2)
        let high = normalize(radial + pole * 0.45)
        let low = normalize(radial - pole * 0.47)
        let glaze = smooth(dot(high, light), 0.74, 0.99)
        let sun = 0.63 + high.y * 0.31
        let clear = C(V(0.13, 0.61, 1) * sun, 1)
        let milk = C(V(0.72, 0.95, 1) * (sun + 0.32 * glaze), 1)
        let blue = C(V(0.116, 0.34, 0.74) * (0.76 + 0.43 * low.y), 1)
        let snow = C(0.96, 1, 1, 1)
        if (dot(radial - pole, view) > 0) == front {
          iceFace(bottom, a, d, clear, blue, blue)
        }
        if (dot(low, view) > 0) == front {
          iceFace(a, d, e, clear, blue, milk)
          iceFace(a, e, b, blue, clear, milk)
        }
        if (dot(high, view) > 0) == front {
          let x = b + (c - b) * 0.37
          let y = e + (f - e) * 0.11
          quad(b, e, y, x, milk, snow)
          iceFace(x, y, c, clear, milk, snow)
          iceFace(y, f, c, clear, milk, milk)
        }
        if (dot(radial + pole, view) > 0) == front {
          iceFace(c, f, top, milk, snow, snow)
        }
      }
    }
  }

  private mutating func hailStorm(
    _ t: Float, _ start: V, _ axis: V, _ near: V, _ view: V
  ) {
    guard t > 7 && t < 206 else { return }
    let up = V(0, 1, 0)
    let wind = normalize(axis + near * 0.29)
    let floor = start + up * 0.015
    let tint = C(0.29, 0.58, 0.95, 1)
    illuminate(Impact(tint: tint))

    // Three seeds roll up out of the grass. The throw pulls their little
    // satellites into the same rising helix, then all three leave the frame.
    for i in 0..<3 {
      let k = Float(i)
      let a = k * 2.0944
      let pitch = 29 + 3 * k
      let windup = smooth(t, 8 + 3 * k, pitch)
      let flight = max(0, t - pitch)
      let size = (0.091 + 0.029 * k) * windup * (1 - smooth(flight, 19, 24))
      guard size > 0.001 else { continue }
      for j in (0...5).reversed() {
        let lag = Float(j)
        let time = t - lag * 1.15
        let pull = smooth(time, 8 + 3 * k, pitch)
        let throwTime = max(0, time - pitch)
        let angle = a + 2.39 * pull + 0.17 * throwTime
        let ray = axis * cos(angle) + near * sin(angle)
        // Keep the orbit outside the sweeping low tail through the toss.
        let reach = 1.12 + 0.004 * throwTime
        let rise = 0.38 * pull + throwTime * (0.15 - 0.0017 * throwTime)
        let p = floor + axis * 0.11 + ray * reach + up * rise
        if j == 0 {
          iceShadow(p, wind, 2.06 * size, 0.58 * (1 - smooth(rise, 0, 1.1)))
          let gather = frostArc(t, 7 + k * 3, pitch + 7)
          for m in 0..<7 where gather > 0 {
            let f = Float(m) / 7
            let turn = angle + f * 4.8 + 0.24 * t
            let inward = axis * cos(turn) + near * sin(turn)
            let span = size + (0.14 + 0.21 * f) * gather
            let at = p + inward * span + up * (size + 0.11 * sin(turn) * gather)
            splinter(at, inward, turn, (0.042 - 0.023 * f) * gather, 1.62, view)
          }
          hailstone(p, wind, angle, size, view)
        } else {
          let chip = size * (0.35 - 0.051 * lag) * pull
          splinter(p + up * size, ray, angle + lag, chip, 1.72, view)
        }
      }
    }

    // Ten staggered curtains of smaller stones. Keep the dense lanes on
    // either side of the fighters. Each pebble carries through two lower
    // bounces and rolls to rest before the next line of text.
    for i in 0..<130 {
      let k = Float(i)
      let lane = Float(i % 13)
      let stamp = 62 + 10 * Float(i / 13) + 4.7 * sin(k * 2.17)
      let dt = t - stamp
      guard dt > -17, dt < 48 else { continue }
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let across = side * (1.02 + 0.54 * cos(k * 3.7))
      let contact = floor + axis * (lane * 0.32 - 0.89 + 0.25 * sin(k * 4.73)) + near * across
      let speed = 0.052 + 0.019 * sin(k * 11.29)
      let radius = 0.044 + 0.022 * cos(k * 7.1)
      let size = radius * smooth(dt, -17, -13) * (1 - smooth(dt, 23 + 7 * sin(k), 47))
      let drop = max(0, -dt)
      let bounce = 8.5 + 2.1 * sin(k * 6.57)
      let lift = 0.0035 * bounce * bounce * frostArc(dt, 0, bounce)
      let skip = 0.052 * frostArc(dt, bounce, bounce + 4)
      let altitude = drop * (0.251 - 0.005 * drop) + lift + skip
      let roll = min(1, max(0, (dt - bounce) / 17))
      let drift = min(dt, 0) + 0.68 * min(bounce, max(0, dt)) + 3.8 * roll * (2 - roll)
      let p = contact + wind * (speed * drift) + up * (altitude + size)
      iceShadow(p, wind, size * 1.9, 0.49 * (1 - smooth(altitude, 0, 0.63)))
      splinter(p, wind, k + drift * 0.26, size, 1.08, view)
      if drop > 0 {
        let ray = normalize(up * (0.251 - 0.01 * drop) - wind * speed)
        let tail = size * 0.37 * smooth(drop, 0, 3)
        let angle = atan2(ray.y, dot(ray, wind))
        splinter(p + ray * (size * 2.61), wind, angle, tail, 4.3, view)
      }
    }

    // Wind pressure follows the three skips. Hail only sets weather, so
    // none of the ground contacts arm the HP impulse or the camera punch.
    var fronts = [C.zero, C.zero, C.zero]
    let pull = frostArc(t, 11, 54)
    if pull > 0 { fronts[0] = C(floor + up * (0.59 * pull), 0.4 * pull) }
    for (i, fall) in hailFalls.enumerated() {
      let dt = t - fall.tick
      guard dt > -21, dt < 56 else { continue }
      let foot = floor + axis * fall.along + near * fall.near
      let span = 12 + 2 * Float(i)
      let radius = 0.153 + 0.034 * Float(i)
      let skip = min(1, max(0, dt / span))
      let drop = max(0, -dt)
      let height = drop * (0.284 - 0.0065 * drop) + 0.011 * span * span * skip * (1 - skip)
      let drift = 0.062 * min(dt, 0) + 0.051 * skip * span
      let point = foot + wind * drift + up * height
      let smack = frostArc(dt, -3, 8) + 0.82 * frostArc(dt, span - 2, span + 10)
      fronts[i] = C(point + wind * (0.038 * max(0, dt - span)), 0.72 * smack)
      let size = radius * smooth(dt, -21, -16) * (1 - smooth(dt, span, span + 2))
      iceShadow(point, wind, 2.33 * size, 0.76 * (1 - smooth(height, 0, 1.27)))
      // Crystals strip off the spinning crust. Each lags behind on the
      // inbound parabola until the stone reaches the grass.
      let spray = smooth(drop, 0, 3)
      if spray > 0 {
        for j in 0..<12 {
          let k = Float(j)
          let a = 2.4 * k + 0.21 * dt
          let ray = axis * cos(a) + near * sin(a)
          let lag = 0.32 * k * spray
          let lift = lag * (0.284 - 0.0065 * (2 * drop + lag))
          let at = point + ray * (size * (1.03 + 0.058 * k)) - wind * (0.062 * lag)
          let chip = size * (0.21 - 0.012 * k) * spray
          splinter(at + up * (lift + size), ray, 1.07 + k, chip, 2.49, view)
        }
      }
      hailStrike(foot, wind, dt, radius, false, view)
      hailStrike(foot + wind * (0.051 * span), wind, dt - span, radius, true, view)
      hailstone(point, wind, 0.71 * Float(i) + 0.23 * dt, size, view)
    }
    bend(wind, fronts[0], fronts[1], fronts[2])
  }

  private mutating func hailStrike(
    _ p: V, _ wind: V, _ t: Float, _ radius: Float, _ breaks: Bool, _ view: V
  ) {
    guard t > 0, t < 39 else { return }
    let up = V(0, 1, 0)
    let side = cross(wind, up)
    let print = smooth(t, 0, 2) * (1 - smooth(t, 20, 39))
    let base = p - wind * radius
    iceShadow(p, wind, 1.88 * radius, 0.66 * print)
    for i in 0..<(breaks ? 14 : 7) {
      let k = Float(i)
      let a = 2.4 * k + (breaks ? 0.16 : 0.7)
      let ray = wind * cos(a) + side * sin(a)
      let speed = 0.62 + 0.31 * sin(k * 6.83)
      let span = 9 + 6 * speed
      let u = min(1, t / span)
      let hop = frostArc(t, span, span + 5)
      let lift = u * (1 - u) * (breaks ? 2.14 : 1.24) * speed + hop * 0.081
      let scatter = u + 0.22 * smooth(t, span, span + 6)
      let size = radius * (breaks ? 0.41 : 0.23) * (1.19 - 0.57 * speed) * print
      let travel = ray * (0.69 * speed) + wind * (breaks ? 0.28 : 0.15)
      let at = p + travel * scatter + up * (size + lift)
      if i < 5 {
        let cut = base + ray * (radius * 0.48)
        let end = p + (wind + ray * 0.73) * (radius * 1.24 * smooth(t, 0, 4))
        rime(cut, end, size * 0.63, print)
      }
      splinter(at, ray, a + 6.3 * scatter, size, breaks ? 1.37 : 1.86, view)
    }
  }
}
