import simd

// Both moves act on the user. MedititeRig.focus owns the bow, fingers and
// folded seat, and unwinds stage pitch and yaw. Travel and elevation still
// come through the stage. Keep the floor independent of that moving root.
private struct MindBloom {
  let clock: MoveTimeline
  let open, float, catchUp, release: Float

  static func close(_ i: Int) -> Float { 92 + 14 * Float(i) }

  init(_ clock: MoveTimeline) {
    self.clock = clock
    open = clock.envelope(.announce, 44, 52, 54, 67)
    float = clock.envelope(.announce, 43, 90, 151, 191)
    release = clock.envelope(.announce, 122, 143, 146, 174)
    var pulse: Float = 0
    for i in 0..<3 {
      let t = Self.close(i)
      pulse += (0.57 + 0.21 * Float(i)) * clock.envelope(.announce, t - 5, t, t + 1, t + 9)
    }
    catchUp = pulse
  }

  var pose: Pose {
    let bow = clock.envelope(.announce, 6, 39, 44, 59)
    let drift = clock.envelope(.announce, 48, 78, 82, 118)
    let land = clock.envelope(.announce, 169, 188, 190, 207)
    var p = Pose(position: .zero, yaw: 0.14 * bow - 0.17 * drift + 0.085 * release)
    p.position.x = 0.058 * drift - 0.041 * release
    p.position.y = 0.094 * bow - 0.052 * open - 0.084 * drift + 0.064 * release
    p.tilt = 0.114 * bow - 0.092 * open + 0.057 * catchUp - 0.077 * release + 0.065 * land
    p.action.x = 0.156 * bow + 0.068 * catchUp + 0.096 * land
    p.action.y = 0.54 * open + 0.27 * float + 0.31 * release
    p.action.z = 0.054 * drift - 0.043 * release
    p.lift = 0.044 * bow + 0.053 * open + 0.226 * float - 0.028 * catchUp
    p.lift += 0.079 * release + 0.026 * land
    p.flash = 0.094 * open + 0.151 * catchUp + 0.109 * release
    return p
  }
}

private struct StoneBalance {
  let clock: MoveTimeline
  let open, check, hold, coil, drop, ring: Float
  static let stamp: Float = 137

  static func set(_ i: Int) -> Float { 68 + 10 * Float(i) }
  static func split(_ i: Int) -> Float { stamp - 3 * Float(i) }

  init(_ clock: MoveTimeline) {
    self.clock = clock
    open = clock.envelope(.announce, 44, 52, 54, 67)
    check = clock.envelope(.announce, 56, 68, 70, 86)
    hold = clock.envelope(.announce, 46, 61, 128, Self.stamp)
    coil = clock.envelope(.announce, 102, 125, 128, Self.stamp)
    drop = clock.envelope(.announce, 128, Self.stamp, 139, 151)
    var tap: Float = 0
    for i in 0..<3 {
      let t = Self.set(i)
      tap += (1 - Float(i) * 0.23) * clock.envelope(.announce, t - 1, t + 2, t + 2, t + 8)
    }
    ring = tap
  }

  var pose: Pose {
    // Stretch out of the crouch. Sixteen frames after the palms open the
    // first weight lands. The two smaller catches run up through the spine.
    let crouch = clock.envelope(.announce, 4, 39, 43, 53)
    let recoil = clock.envelope(.announce, 137, 151, 153, 171)
    let settle = clock.envelope(.announce, 154, 170, 174, 203)
    let turn = -0.24 * crouch + 0.183 * open - 0.12 * check - 0.195 * coil
    var p = Pose(position: .zero, yaw: turn + 0.216 * drop - 0.074 * recoil)
    p.position.x = 0.051 * crouch - 0.033 * open + 0.044 * coil - 0.036 * drop
    p.position.y = -0.11 * crouch + 0.109 * open - 0.049 * check - 0.103 * coil
    p.position.y += 0.159 * drop - 0.074 * recoil + 0.028 * settle
    p.tilt = 0.166 * crouch - 0.189 * open + 0.094 * check - 0.105 * coil
    p.tilt += 0.149 * drop - 0.109 * recoil + 0.045 * settle
    p.action.x = 0.24 * crouch + 0.115 * check + 0.082 * ring + 0.246 * drop + 0.08 * settle
    p.action.y = 0.96 * open + 0.41 * coil + 0.52 * recoil
    p.action.z = 0.069 * crouch - 0.078 * open + 0.056 * coil - 0.064 * drop
    p.lift = 0.069 * crouch + 0.194 * open + 0.193 * hold - 0.067 * check - 0.021 * ring
    p.lift += 0.116 * coil + 0.063 * drop + 0.14 * recoil + 0.02 * settle
    p.flash = 0.12 * open + 0.098 * ring + 0.29 * drop
    return p
  }
}

extension BattleBeat {
  func poseMindEye(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let motion: Pose
    switch move.rawValue {
    case "calm mind":
      guard casting && !missed else { return true }
      motion = MindBloom(timeline).pose
    case "meditate":
      guard casting && !missed else { return true }
      motion = StoneBalance(timeline).pose
    default: return false
    }
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.lift += motion.lift
    p.tilt += motion.tilt
    p.yaw += motion.yaw
    p.action += motion.action
    p.flash += motion.flash
    return true
  }
}

extension BattleInk {
  mutating func drawMindEye(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    // BattleInk supplies a ray from the opponent. Recenter the sorting
    // direction at the caster, allowing for the nearer reverse shot.
    let focus = root + V(0, 0.63, 0)
    let eye = target + view * (4.6 + 1.2 * beat.side)
    let facing = length_squared(eye - focus) > 0.001 ? normalize(eye - focus) : view
    switch beat.move.rawValue {
    case "calm mind":
      if !beat.missed { calmMind(MindBloom(beat.timeline), root, axis, facing) }
    case "meditate":
      if !beat.missed { meditate(StoneBalance(beat.timeline), root, axis, facing, beat.side) }
    default: return false
    }
    return true
  }

  private func mindMark(_ root: V, _ axis: V, _ p: Pose) -> V {
    let up = V(0, 1, 0)
    return root - axis * p.position.y - cross(up, axis) * p.position.x - up * p.lift
  }

  // A cut drop with a long point and a short heel. Only the visible
  // facets enter the translucent pass, which doesn't write its own depth.
  private mutating func mindDrop(
    _ p: V, _ direction: V, _ length: Float, _ radius: Float, _ view: V, _ color: C
  ) {
    guard radius > 0.001, length > 0.001, color.w > 0 else { return }
    let along = normalize(direction)
    let pole = abs(along.y) > 0.9 ? V(1, 0, 0) : V(0, 1, 0)
    let x = normalize(cross(along, pole))
    let y = cross(along, x)
    let hue = V(color.x, color.y, color.z)
    for i in 0..<6 {
      let a = (Float(i) + 0.5) * (.pi / 3)
      let out = x * cos(a) + y * sin(a)
      let edge = (y * cos(a) - x * sin(a)) * (0.5 * radius)
      let belt = p + out * (0.866 * radius)
      for sign: Float in [-1, 1] {
        let reach = length * (sign > 0 ? 1 : -0.58)
        let n = normalize(out + along * (0.866 * radius / reach))
        guard dot(n, view) > 0 else { continue }
        let light = smooth(dot(n, V(-0.46, 0.83, 0.31)), -0.68, 0.83)
        let face = hue * (0.24 + 0.76 * light)
        let tip = sign > 0 ? V(1, 0.97, 0.79) : hue * 0.46
        let tint = C(face, color.w)
        vertices.append(Vertex(position: belt - edge, color: tint))
        vertices.append(Vertex(position: belt + edge, color: tint))
        vertices.append(Vertex(position: p + along * reach, color: C(tip, color.w)))
      }
    }
  }

  private mutating func calmMind(_ b: MindBloom, _ root: V, _ axis: V, _ view: V) {
    let t = b.clock.age
    guard t > 12 && t < 199 else { return }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let mark = mindMark(root, axis, b.pose)
    // At the seal the two index pivots bracket (0, .91, .21) in the
    // pre-turn frame. Catch the last rim just outside the knuckles.
    let prayer = root + axis * 0.268 + up * (0.85 + 0.025 * b.float)
    let wash = b.clock.envelope(.announce, 12, 48, 58, 89)
    let pull = smooth(t, 18, 75)
    let out = smooth(t, 120, 176)
    let inward = mark + axis * (0.97 - 0.83 * pull) + up * 0.17
    let outward = mark + axis * (1.53 * out - 0.42) + up * 0.21
    let tint = V(0.16, 0.64, 1) + V(0.48, -0.37, 0) * b.release
    illuminate(Impact(tint: C(tint, 1)))
    if t < 82 {
      bend(-axis, C(inward, 0.31 * wash * (1 - smooth(t, 70, 82))))
    } else {
      let seal = 0.12 * b.float * smooth(t, 82, 91) + 0.25 * b.catchUp
      bend(axis, C(outward, 0.34 * b.release), C(prayer, seal))
    }

    // The outer tips turn down before the inner cup opens. Stagger their
    // recoil around the calyx and draw the rear petals first.
    var petals = [(depth: Float, ray: V, seed: Float, inner: Bool)]()
    for inner in [false, true] {
      let count = inner ? 7 : 9
      let twist: Float = inner ? -0.48 : 0.32
      for i in 0..<count {
        let seed = Float(i) * (2 * .pi / Float(count)) + (inner ? 0.24 : 0)
        let angle = seed + twist * smooth(t, 28, 124)
        let ray = axis * cos(angle) + flank * sin(angle)
        petals.append((dot(ray, view) * (inner ? 0.64 : 1), ray, seed, inner))
      }
    }
    petals.sort { $0.depth < $1.depth }
    for petal in petals {
      lotusPetal(b, mark, petal.ray, petal.seed, petal.inner, view)
    }
    for i in 0..<3 {
      stillRing(b, i, mark, prayer, axis, view)
    }
  }

  // Cut a curved petal across six folds. The shoulders cup upward, the
  // central rib rolls back, and a fine vein runs all the way to the tip.
  private mutating func lotusPetal(
    _ b: MindBloom, _ mark: V, _ ray: V, _ seed: Float, _ inner: Bool, _ view: V
  ) {
    let up = V(0, 1, 0)
    let edge = cross(up, ray)
    let lag = 4 * (1 + sin(seed + 0.47))
    let t = b.clock.age - lag
    let grow = smooth(t, inner ? 34 : 12, inner ? 68 : 45)
    let fold = smooth(t, inner ? 146 : 153, inner ? 181 : 191)
    let life = grow * (1 - fold)
    guard life > 0.002 else { return }
    let open = smooth(t, inner ? 53 : 31, inner ? 100 : 69)
    let sigh = smooth(t, 112, 134) * (1 - smooth(t, 140, 165))
    let spring = sin(.pi * open) - 0.59 * sigh
    let spread: Float = inner ? 0.61 : 0.765
    let reach = spread * (0.39 + 0.61 * open) * life
    let height: Float = inner ? 0.56 : 0.36
    let recoil = (inner ? 0.054 : 0.029) * b.catchUp
    let tipHeight = height + 0.041 * cos(3 * seed)
    let rise = (tipHeight + 0.125 * spring - recoil) * life
    let root = mark + up * (0.056 + life * (inner ? 0.115 : 0.05))
    let light = 0.78 + 0.22 * dot(ray, V(-0.81, 0, 0.58))
    let base = inner ? V(0.24, 0.014, 0.28) : V(0.008, 0.026, 0.24)
    let tip = inner ? V(1, 0.52, 0.79) : V(0.14, 0.89, 0.97)
    let pearl = V(0.99, 0.94, 0.82)
    let folds: [Float] = [-1, -0.89, -0.061, 0, 0.061, 0.89, 1]
    var prior = [V](repeating: .zero, count: folds.count)
    var paint = [C](repeating: .zero, count: folds.count)
    var end = root
    for i in 0...10 {
      let u = Float(i) / 10
      let bow = sin(.pi * u)
      let curl = 0.14 * bow * open
      let center = root + ray * (0.046 + reach * (u + curl))
      let bend = u * (0.54 + 0.46 * u) - (inner ? 0.01 : 0.18) * bow
      let mid = center + up * (rise * bend) + edge * (0.058 * bow * life)
      let width = (inner ? 0.199 : 0.216) * life * (0.012 + bow * (0.76 + 0.44 * u))
      let gleam = smooth(u, 0.43, 1) + 0.12 * b.catchUp
      let hue = (base + (tip - base) * min(1, gleam + 0.36 * u)) * light
      let alpha = life * (0.84 + 0.15 * u)
      var previous = V.zero
      for (j, s) in folds.enumerated() {
        let lip = 0.33 * s * s + (j == 3 ? 0.089 : 0)
        let v = mid + edge * (s * width) + up * (lip * width) - ray * (s * s * width * 0.28)
        if j > 0 {
          let vein = j == 3 || j == 4
          let rim = j == 1 || j == 6
          let line = vein ? pearl : tip
          let seam: Float = vein ? 0.32 + 0.53 * u : rim ? 0.73 : 0.17
          let a = hue * (s > 0 ? 0.65 : 0.97)
          let c = C(a + (line - a) * seam, alpha)
          if i > 0 { quad(prior[j - 1], prior[j], v, previous, paint[j], c) }
          paint[j] = c
          prior[j - 1] = previous
        }
        if j == 6 { prior[j] = v }
        previous = v
      }
      end = mid
    }

    // The last intake pulls a bead off each curled lip. A hanging drop
    // stretches, rounds at the apex and turns over on the fall.
    guard !inner else { return }
    let flight = max(0, (t - 134) / 50)
    guard flight < 1 else { return }
    let arch = 4 * flight * (1 - flight)
    let drift = (0.79 + 0.23 * sin(seed * 4)) * arch
    // After takeoff leave the bead in the world while the lip folds away.
    let lip = mark + ray * (spread + 0.046) + up * (0.106 + tipHeight - 0.125 * 0.59)
    let head = (flight > 0 ? lip : end) + up * (0.037 + drift) + (edge * 0.24 - ray * 0.135) * arch
    let point = up * (1 - 2 * flight) + edge * 0.29 - ray * (0.44 * arch)
    let size = grow * (1 - smooth(flight, 0.68, 1))
    // Draw the point back into the bead as it turns over at the crest.
    let stretch = smooth(abs(1 - 2 * flight), 0, 0.36)
    let reachAtTurn = 0.065 + 0.052 * arch - 0.063 * (1 - stretch)
    mindDrop(head, point, reachAtTurn * size, 0.038 * size, view, C(1, 0.68, 0.13, size))
  }

  // Three shrinking hoops, fourteen frames apart. Start each one as
  // two drawing arcs, tip its plane as it rises, then pull both ends
  // through the palms. Use a diamond section to keep an edge on end.
  private mutating func stillRing(
    _ b: MindBloom, _ i: Int, _ mark: V, _ prayer: V, _ axis: V, _ view: V
  ) {
    let u = b.clock.phase(.announce, MindBloom.close(i) - 74, 74)
    guard u > 0 && u < 1 else { return }
    let up = V(0, 1, 0)
    let k = Float(i)
    let arc = smooth(u, 0, 0.41)
    let take = smooth(u, 0.32, 1)
    let rise = smooth(u, 0.05, 0.85)
    let power = smooth(u, 0, 0.12) * (1 - smooth(u, 0.89, 1))
    let twist = (i == 1 ? -1 : Float(1)) * (u * 4.25 + k * 1.68)
    let line = axis * cos(twist) + cross(up, axis) * sin(twist)
    let across = cross(up, line)
    let roll = (0.38 + 0.18 * k) * sin(.pi * rise)
    let high = line * cos(roll) + up * sin(roll)
    let normal = up * cos(roll) - line * sin(roll)
    let center = mark + (prayer - mark) * rise + up * (0.29 * (1 - rise) + 0.24 * sin(.pi * rise))
    let radius = (0.856 + 0.043 * k) * (0.71 + 0.29 * arc) * (1 - 0.966 * take)
    let hue = i == 0 ? V(0.12, 0.91, 1) : i == 1 ? V(0.55, 0.28, 1) : V(1, 0.47, 0.59)
    let pearl = V(1, 0.97, 0.78)
    for half in 0..<2 {
      var last = [V](repeating: .zero, count: 4)
      for j in 0...24 {
        let f = Float(j) / 24
        let a = (Float(half) + arc * f) * .pi
        let out = high * cos(a) + across * sin(a)
        let p = center + out * radius
        let glint = smooth(cos(2 * a - 9 * u), 0.36, 1)
        let width = (0.017 + 0.012 * glint) * power
        let low = C(hue * 0.17, 0.86 * power)
        let light = C(hue + (pearl - hue) * glint, 0.95 * power)
        let section = [p + normal * width, p + out * width, p - normal * width, p - out * width]
        if j > 0 {
          for l in 0..<4 {
            let m = (l + 1) % 4
            let face = section[l] + section[m] - 2 * p
            if dot(face, view) <= 0 { continue }
            let shade = l == 1 || l == 2 ? low : C(hue + (pearl - hue) * 0.51, 0.94 * power)
            quad(last[l], section[l], section[m], last[m], l % 2 == 0 ? shade : light,
                 l % 2 == 0 ? light : shade)
          }
        }
        last = section
        if j == 24 {
          let tangent = across * cos(a) - high * sin(a)
          mindDrop(p, tangent, 0.12 * power, 0.046 * power, view, C(hue, power))
        }
      }
    }
  }

  // The pieces on either side of the cut share a seam until the strike.
  // Each half then rolls about its own center, broken face skyward.
  private struct CairnPiece {
    let center, out, top, depth: V
    let radius, height, seed, heat, life: Float
    let broken: Bool
  }

  private mutating func meditate(
    _ b: StoneBalance, _ root: V, _ axis: V, _ view: V, _ side: Float
  ) {
    let t = b.clock.age
    guard t > 10 && t < 205 else { return }
    let up = V(0, 1, 0)
    let mark = mindMark(root, axis, b.pose)
    let flank = cross(up, axis)
    // Let the nearer stack sit a little deeper in the lane on the reverse.
    let angle = -0.644 - 0.155 * side
    let rail = axis * cos(angle) + flank * sin(angle)
    let depth = cross(rail, up) * side
    let spacing: Float = 0.65
    let center = mark + axis * 0.055
    let age = t - StoneBalance.stamp
    let tint = C(1, 0.29, 0.047, 1)
    if age >= 0 && age < 29 {
      let stamp = StoneBalance(MoveTimeline(age: StoneBalance.stamp, hit: -1)).pose
      let contact = mark + axis * stamp.position.y + flank * stamp.position.x + up * stamp.lift
      illuminate(Impact(source: C(contact, age + 1), impulse: C(up, 0.76), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    let thrust = smooth(t, 40, 74)
    let push = smooth(t, 132, 161)
    let front = mark + axis * (0.93 * thrust + 1.21 * push - 0.74)
    let gather = b.clock.envelope(.announce, 10, 42, 43, 61)
    let pressure = 0.16 * gather + 0.31 * b.ring + 0.13 * b.coil + 0.49 * b.drop
    let base = center + up * (0.14 + 0.32 * b.hold)
    let gust = 0.32 * b.open + 0.35 * b.drop + 0.17 * b.check
    bend(axis, C(base - rail * spacing, pressure), C(base + rail * spacing, pressure),
         C(front + up * 0.26, gust))

    var stones = [CairnPiece]()
    for sign: Float in [-1, 1] {
      let column = center + rail * (spacing * sign)
      for i in 0..<3 {
        let k = Float(i)
        let crack = StoneBalance.split(i)
        let h = t - crack
        // Sample the intact stack at the split. Once a weight has broken
        // loose it no longer follows the caster or the dropping column.
        let time = min(t, crack)
        let end = StoneBalance.set(i)
        let start = 10 + 6 * k + (sign < 0 ? 2 : Float(0))
        // The light cap rises first. Wait for vertical clearance before
        // drawing the three weights into a single line in depth.
        let launch = 44 - 3 * k
        let rise = smooth(time, start, launch)
        let flight = min(1, max(0, (time - launch) / (end - launch)))
        let arc = 4 * flight * (1 - flight)
        let gather = smooth(time, 50 + 4 * k, end - 2)
        let fall = smooth(time, 128, StoneBalance.stamp)
        let float = smooth(time, 90, 124)
        let seat: Float = [0.132, 0.372, 0.565][i]
        let radius: Float = [0.281, 0.227, 0.153][i]
        let height: Float = [0.132, 0.108, 0.085][i]
        let lift = (0.13 + 0.14 * float) * (1 - fall) + 0.04
        let waiting = 0.028 + height * rise + 0.087 * rise * rise
        let y = waiting + (seat + lift - waiting) * smooth(flight, 0, 1) + (0.38 + 0.18 * k) * arc
        let offset = (1 - gather) * (0.49 * (k - 1.33))
        let sway = 0.036 * sin(k * 3.6 + sign) * gather + sign * (0.071 - 0.05 * k) * arc
        let mid = column + rail * sway + depth * offset + up * (y - 0.028 * b.ring * gather)
        if i == 1 {
          palmThread(b, root, mid, axis, flank * -sign, view)
        }
        let tap = b.clock.envelope(.announce, end - 3, end, end + 1, end + 9)
        let flash = smooth(h, -7, 0) * (1 - smooth(h, 6, 27))
        let heat = min(1, 0.19 * b.open + 0.64 * tap + 0.34 * b.coil + flash)
        let turn = sign * (0.37 + 0.15 * k) * arc
        let splitAxis = rail * cos(turn) + depth * sin(turn)
        let along = depth * cos(turn) - rail * sin(turn)
        for half: Float in [-1, 1] {
          let seed = k * 2.4 + sign * 1.13 + half * 0.5
          let span = 19 + k * 6 + 2 * sin(seed)
          let u = min(1, max(0, h / span))
          let skip = min(1, max(0, (h - span) / 10))
          let life = rise * (1 - smooth(h, span + 7, span + 24 + 5 * sin(seed)))
          guard life > 0.002 else { continue }
          let r = radius * life
          let flip = (0.5 * .pi) * smooth(u, 0, 1) + 0.14 * sin(.pi * skip)
          let roll = splitAxis * (half * cos(flip)) - up * sin(flip)
          let top = up * cos(flip) + splitAxis * (half * sin(flip))
          let stride = half == sign ? 0.103 - 0.035 * k : 0.185 + 0.052 * k
          let spread = (stride + 0.023 * sin(seed)) * (u * (2 - u) + 0.16 * skip)
          let away = 0.45 * (k - 1.4) * (u + 0.11 * skip)
          let floor = 0.61 * r + 0.025
          let hop = 4 * u * (1 - u) * (0.21 + 0.094 * k)
          let dy = (floor - y) * u + hop + 0.35 * skip * (1 - skip)
          let center = mid + splitAxis * (half * (0.4 * r + spread)) + depth * away + up * dy
          stones.append(CairnPiece(
            center: center, out: roll, top: top, depth: along, radius: r, height: height * life,
            seed: k + sign, heat: heat, life: life, broken: h > 0))
        }
      }
    }
    stones.sort { dot($0.center - $1.center, view) < 0 }
    for stone in stones { cairnStone(stone, view) }
    for sign: Float in [-1, 1] {
      let column = center + rail * (spacing * sign)
      cairnStrike(b, column, rail * sign, depth, view)
    }
  }

  // Index pivots separate from +/-0.10 to +/-0.40 in the eight-frame
  // salute. Pull a gold wire taut between each one and its stone.
  private mutating func palmThread(
    _ b: StoneBalance, _ root: V, _ stone: V, _ axis: V, _ hand: V, _ view: V
  ) {
    let t = b.clock.age
    let power = b.clock.envelope(.announce, 43, 52, 57, 72)
    guard power > 0.01 else { return }
    let up = V(0, 1, 0)
    let wrist = root + hand * (0.093 + 0.307 * b.open) + axis * (0.224 - 0.132 * b.open)
    let start = wrist + up * (0.66 + 0.21 * smooth(t, 44, 52))
    let head = smooth(t, 43, 55)
    let tail = smooth(t, 55, 72)
    let bend = (up * 0.29 + hand * 0.18) * (1 - smooth(t, 46, 68))
    let gold = C(1, 0.34, 0.029, power)
    let flame = C(1, 0.95, 0.52, power)
    var path = [V]()
    var widths = [V]()
    for j in 0...18 {
      let f = Float(j) / 18
      let u = tail + (head - tail) * f
      let p = start + (stone - start) * u + bend * (4 * u * (1 - u))
      let tangent = stone - start + bend * (4 - 8 * u)
      let across = cross(tangent, view)
      var line = length_squared(across) > 0.000001 ? normalize(across) : up
      if let w = widths.last, dot(line, w) < 0 { line = -line }
      let width = line * (0.028 * power * (0.12 + sin(f * .pi)))
      if let prior = path.last, let w = widths.last {
        quad(prior - w, p - width, p, prior, gold, flame)
        quad(prior, p, p + width, prior + w, flame, C(0.76, 0.069, 0.012, power))
      }
      path.append(p)
      widths.append(width)
    }
    strip(path, widths.map { $0 * 2.2 }, C(1, 0.38, 0.051, 0.59 * power), 1)
  }

  private mutating func cairnStone(_ s: CairnPiece, _ view: V) {
    let x = s.out * s.radius
    let y = s.top * s.height
    let z = s.depth * (0.82 * s.radius)
    let center = s.center - x * 0.4
    let sun = V(-0.42, 0.83, 0.36)
    let shade = V(0.017, 0.018, 0.044)
    let slate = V(0.164, 0.201, 0.27)
    let fire = V(1, 0.19, 0.019) + V(0, 0.68, 0.44) * s.heat
    let ember = V(0.39, 0.064, 0.009) + V(0.61, 0.404, 0.065) * s.heat
    let strata: [(Float, Float)] = [(-1, 0.56), (-0.64, 0.89), (-0.14, 1), (0.016, 1),
                                    (0.61, 0.91), (1, 0.55)]
    var last = [V](repeating: .zero, count: 7)
    for (j, band) in strata.enumerated() {
      let cap = j == 0 || j == 5
      let cut = center + y * band.0
      let sign: Float = j == 0 ? -1 : 1
      let exposed = dot(s.top, view) * sign > 0
      let face = sign > 0 ? slate : shade
      let plane = C(face + ember * (0.32 * s.heat), s.life)
      let lastFirst = last[0]
      var prev = V.zero
      var first = V.zero
      for i in 0...6 {
        let a = Float(i) * (.pi / 6)
        let across = i == 0 || i == 6 ? 0 : sin(a)
        let ripple = sin(4 * cos(a) + s.seed)
        let bevel = band.1 * (1 + 0.044 * ripple)
        let grain = cap ? 0 : 0.12 * ripple
        let next = cut + (x * across + z * cos(a)) * bevel + y * grain
        if i == 0 { first = next }
        if i > 0 {
          if cap && exposed {
            vertices.append(Vertex(position: prev, color: plane))
            vertices.append(Vertex(position: next, color: plane))
            vertices.append(Vertex(position: cut, color: C(face + ember * s.heat, s.life)))
          }
          if j > 0 {
            let a = last[i - 1], c = last[i]
            var n = cross(c - prev, next - a)
            if dot(n, next + prev + a + c - 4 * center) < 0 { n = -n }
            if dot(n, view) > 0 {
              let key = smooth(dot(normalize(n), sun), -0.61, 0.98)
              let cool = shade + slate * (key * key)
              let warm = cool + ember * (s.heat * (j == 3 ? 0.61 : 0.22))
              let bottom = j == 3 ? ember : warm * 0.71
              let top = j == 3 ? fire : warm + slate * 0.20
              quad(a, c, next, prev, C(bottom, s.life), C(top, s.life))
            }
            last[i - 1] = prev
          }
        }
        if i == 6 && j > 0 && s.broken && dot(s.out, view) < 0 {
          let core = j == 2 || j == 3 ? fire : ember
          let cold = shade + slate * 0.26
          let cut = cold + (core - cold) * s.heat
          quad(lastFirst, last[6], next, first, C(cut, s.life), C(cut * 0.74, s.life))
        }
        if j == 0 || i == 6 { last[i] = next }
        prev = next
      }
    }
  }

  // The downstroke reaches the cap first and travels through each joint
  // to the turf. Spalls follow separate ballistic arcs from those cuts.
  private mutating func cairnStrike(
    _ b: StoneBalance, _ column: V, _ out: V, _ depth: V, _ view: V
  ) {
    let t = b.clock.age
    let up = V(0, 1, 0)
    let power = b.clock.envelope(.announce, 121, 130, 137, 151)
    guard power > 0 || (t >= 131 && t < 178) else { return }
    if power > 0 {
      let tip = smooth(t, 126, 138)
      let tail = smooth(t, 134, 151)
      let head = column + up * (1.21 - 1.16 * tip)
      let heel = column + up * (1.51 - 1.45 * tail)
      let mid = head + (heel - head) * 0.24
      let width = (out + depth * 0.36) * (0.083 * power)
      strip([heel, mid, head], [width * 0.01, width, width * 0.01], C(1, 0.26, 0.04, power), 1)
      mindDrop(mid, -up, mid.y - head.y, 0.036 * power, view, C(1, 0.49, 0.12, power))
    }
    for i in 0..<15 {
      let layer = i % 3
      let k = Float(i)
      let u = b.clock.phase(.announce, StoneBalance.split(layer), 31 + 8 * sin(k * 3.6))
      guard u > 0 && u < 1 else { continue }
      let angle = k * 2.4
      let ray = out * cos(angle) + depth * (0.72 * sin(angle))
      let height = 0.17 + Float(layer) * 0.34
      let speed = 0.31 + 0.135 * cos(k * 3.94)
      let loft = 0.7 + 1.13 * abs(sin(k * 3))
      let p = column + ray * (0.045 + speed * u)
      let point = p + up * (0.055 + (1 - u) * (height + loft * u))
      let velocity = ray * speed + up * (loft * (1 - 2 * u) - height)
      let size = smooth(u, 0, 0.14) * (1 - smooth(u, 0.67, 1))
      let hot = i.isMultiple(of: 3)
      let hue = hot ? V(1, 0.38, 0.035) : V(0.28, 0.25, 0.38)
      mindDrop(point, velocity, (hot ? 0.109 : 0.048) * size, 0.028 * size, view, C(hue, size))
    }
  }
}
