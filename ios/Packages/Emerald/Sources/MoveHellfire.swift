import simd

// Blast Burn. One stamp splits the turf, the split runs under the opponent and
// lifts the ground it stands on. The HP edge buys a second stamp, and the whole
// lid comes off. Everything after that counts from the same detonation tick.
private struct Hellfire {
  static let blow: Float = 5
  static let fall: Float = 21  // the pillar lets go of the body
  static let land: Float = 33
  let age, h, side, span, clock, strain: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    guard beat.move.rawValue == "blast burn" else { return nil }
    age = beat.age
    h = beat.missed ? -1 : beat.impact
    side = beat.side
    knockout = beat.knockout && h >= 0
    span = beat.hellfireSpan
    clock = beat.running
    strain = beat.strain
  }

  var b: Float { h - Self.blow }
  var time: Float { clock }
  // An early result still has to finish opening the ground before it blows.
  var rush: Float { smooth(h, 0, 4) }
  var kept: Float { 1 - smooth(age, 226, 262) }
  func cue(_ a: Float, _ b: Float) -> Float { smooth(age, a, b) * kept * (1 - rush) + rush }
  var split: Float { cue(57, 104) }
  var web: Float { cue(94, 146) }
  var heave: Float {
    let pulse = 0.86 + 0.14 * sin(clock * 0.15) + 0.85 * strain
    // The ground drops for two ticks before it goes. That is the intake.
    return cue(118, 192) * pulse * (1 - 0.72 * smooth(h, 1, 4)) * (b < 0 ? 1 : 0)
  }
  var fade: Float { 1 - smooth(h, span - 15, span - 2) }
  func envelope(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(age, a, b) * (1 - smooth(age, c, d)) * (1 - rush)
  }
  func strike(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(h, a, b) * (1 - smooth(h, c, d))
  }
  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Local x crosses the stance, y runs down the lane.
  func caster() -> Pose {
    let coil = envelope(3, 28, 33, 45)
    let rear = envelope(31, 46, 49, 56)
    let stamp = envelope(51, 57, 61, 82)
    let brace = envelope(64, 98, 226, 262)
    let strain = brace * sin(clock * 0.83) * smooth(age, 120, 190)
    let cock = strike(0, 2.4, 3, Self.blow)
    let drive = strike(3, Self.blow, 8, 17)
    // Its own shock front rolls back down the lane and shoves it off the mark.
    let shove = strike(13, 20, 38, span - 5)
    let guardUp = strike(12, 17, 26, 35)
    let spent = strike(34, 42, span - 16, span - 2)
    let pant = spent * sin((h - 34) * 0.36)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.12 * coil - 0.07 * rear + 0.15 * stamp + 0.09 * brace
    p.position.y += 0.05 * cock + 0.16 * drive - 0.34 * shove
    p.position.x = side * (0.05 * coil - 0.03 * rear)
    p.tilt = 0.15 * coil - 0.27 * rear + 0.27 * stamp + 0.115 * brace + 0.009 * strain
    p.tilt += -0.27 * cock + 0.31 * drive - 0.19 * guardUp + 0.17 * spent + 0.03 * pant
    p.yaw = side * (0.20 * coil - 0.12 * rear + 0.05 * brace - 0.15 * guardUp + 0.06 * spent)
    p.action.x = 0.24 * coil + 0.29 * stamp + 0.10 * brace + 0.29 * drive
    p.action.x += 0.19 * spent + 0.035 * pant
    p.action.y = 0.74 * rear + 0.85 * cock + 0.42 * guardUp
    p.action.z = side * (0.07 * coil - 0.10 * rear + 0.05 * guardUp)
    p.lift = 0.37 * abs(p.tilt) + 0.22 * abs(p.action.z)
    p.lift += 0.17 * rear + 0.23 * cock + 0.06 * Self.arc(h, 13, 21)
    return p
  }

  // Riding the head of the pillar. The camera and the fire share this height.
  func ride(_ b: Float) -> Float {
    guard b > 0 else { return 0 }
    if b < Self.fall {
      let u = min(1, b / 9)
      return 1.02 * (1 - (1 - u) * (1 - u) * (1 - u)) + 0.045 * sin(b * 0.95) * smooth(b, 7, 11)
    }
    let u = (b - Self.fall) / (Self.land - Self.fall)
    return max(0, (1.02 + 0.10 * u) * (1 - u * u))
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // Balancing on loose ground is not a hit reaction.
    let rock = heave * sin(clock * 0.21)
    p.lift = 0.13 * heave
    p.yaw = side * 0.035 * rock
    p.action.z = 0.045 * rock
    guard h >= 0 else { return p }
    let flinch = strike(0, 3, 4.5, 8)
    let lit = strike(4.5, 6, 21, 34)
    let toss = strike(5, 11, 25, 37)
    let slam = strike(37, 39.5, 41, 48)
    let home: Float = knockout ? 0 : smooth(h, 45, 59)
    let step = 4 * home * (1 - home)
    let fly = b < 0 ? 0 : ride(b)
    let shake = lit * sin(h * 1.7)
    p.position.y = -0.40 * smooth(h, 6, 36) * (1 - home)
    p.position.x = side * 0.09 * toss
    p.tilt = 0.15 * flinch - 0.47 * toss + 0.17 * slam + 0.035 * shake - 0.05 * step
    p.yaw += side * (0.72 * toss - 0.13 * step)
    p.action.x = 0.25 * flinch + 0.33 * slam - 0.10 * lit
    p.action.y = 0.5 * lit
    p.action.z += side * (0.25 * toss - 0.06 * slam)
    p.lift += fly + 0.37 * abs(p.tilt) * (1 - smooth(fly, 0, 0.4)) + 0.08 * step
    p.lift += 0.10 * Self.arc(h, 41, 48)
    if knockout {
      p.flash += smooth(h, 46, 68)
      p.lift += 0.57 * smooth(h, 47, 84)
      p.scale *= 1 - smooth(h, 58, 84)
    }
    return p
  }
}

extension BattleBeat {
  // The column holds for a third of a second and the body still has to come
  // back down, so this one runs past the usual 38 tick recovery.
  var hellfireSpan: Float { knockout ? 90 : 62 }

  func poseHellfire(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Hellfire(self) else { return false }
    if missed && !casting { return true }
    let q = casting ? move.caster() : move.receiver()
    p.position += V2(forward.y, -forward.x) * q.position.x + forward * q.position.y
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.scale *= q.scale
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

private func grit(_ i: Float, _ k: Float) -> Float {
  let x = sin(i * 12.9898 + k * 78.233) * 437.585
  return x - floor(x)
}

// Ink reads scene depth without writing it. Ground layers go down in order,
// closed volumes are culled, collected and painted from far to near.
private struct HellfireForge {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }
  let view: V, ground: BattleGround
  private var faces = [Face]()
  private static let sun = normalize(V(0.39, 0.82, -0.43))

  init(_ view: V, _ ground: BattleGround) {
    self.view = view
    self.ground = ground
    faces.reserveCapacity(5000)
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + faces.count * 3)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
  }

  // Soot, blood red, vermilion, amber, then the pale seam in the folds.
  static func fire(_ heat: Float) -> V {
    let stops = [
      V(0.016, 0.004, 0.006), V(0.21, 0.004, 0.005), V(0.86, 0.052, 0.003),
      V(1, 0.21, 0.006), V(1, 0.58, 0.045), V(1, 0.93, 0.46),
    ]
    let x = min(0.9999, max(0, heat)) * 5
    let i = Int(x)
    return stops[i] + (stops[i + 1] - stops[i]) * (x - Float(i))
  }

  private mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex) {
    let n = cross(b.position - a.position, c.position - a.position)
    guard dot(n, view) > 0 else { return }
    faces.append(Face(a: a, b: b, c: c, depth: dot(view, a.position + b.position + c.position)))
  }

  // A closed surface on a grid. Smooth normals come from its neighbours, so
  // folds stay round without spending more triangles on them.
  mutating func skin(
    _ columns: Int, _ rows: Int, _ at: (Float, Float) -> V,
    _ tint: (_ facing: Float, _ normal: V, _ u: Float, _ v: Float) -> C
  ) {
    var points = [V]()
    points.reserveCapacity(columns * (rows + 1))
    for i in 0...rows {
      for j in 0..<columns { points.append(at(Float(j) / Float(columns), Float(i) / Float(rows))) }
    }
    var skin = [Vertex]()
    skin.reserveCapacity(points.count)
    for i in 0...rows {
      for j in 0..<columns {
        let across = points[i * columns + (j + 1) % columns]
          - points[i * columns + (j + columns - 1) % columns]
        let along = points[min(rows, i + 1) * columns + j] - points[max(0, i - 1) * columns + j]
        var n = cross(across, along)
        if length_squared(n) < 1e-12 { n = along }
        n = length_squared(n) < 1e-12 ? view : normalize(n)
        let color = tint(dot(n, view), n, Float(j) / Float(columns), Float(i) / Float(rows))
        skin.append(Vertex(position: points[i * columns + j], color: color))
      }
    }
    for i in 0..<rows {
      for j in 0..<columns {
        let k = (j + 1) % columns
        let a = skin[i * columns + j], b = skin[i * columns + k]
        let c = skin[(i + 1) * columns + k], d = skin[(i + 1) * columns + j]
        face(a, b, c)
        face(a, c, d)
      }
    }
  }

  // A fluted tongue on a cubic spine. The kink climbs it, the root stays fat
  // and pale, and the torn end cools through red to soot.
  mutating func tongue(
    _ foot: V, _ belly: V, _ crest: V, _ tip: V, _ radius: Float, _ phase: Float,
    heat: Float = 1, sides: Int = 8, steps: Int = 9
  ) {
    guard radius > 0.004 else { return }
    let bow = tip - foot
    let ref = cross(bow, view)
    let across = length_squared(ref) > 1e-8 ? normalize(ref) : V(1, 0, 0)
    func spine(_ t: Float) -> V {
      let s = 1 - t
      let p = foot * (s * s * s) + belly * (3 * s * s * t) + crest * (3 * s * t * t) + tip * (t * t * t)
      return p + across * (radius * 0.85 * t * t * sin(phase - 5.4 * t))
    }
    skin(sides, steps, { u, v in
      let p = spine(v)
      let z = normalize(spine(v + 0.02) - spine(v - 0.02) + V(0, 1e-5, 0))
      let x = normalize(cross(z, abs(z.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0)))
      let y = cross(z, x)
      let a = 2 * Float.pi * u + 1.1 * v
      let body = 2.6 * powf(v, 0.56) * powf(max(0, 1 - v), 1.15)
      let r = radius * body * (1 + 0.21 * sin(3 * a - 6 * v + phase))
      return p + (x * cos(a) + y * sin(a)) * r
    }, { facing, _, u, v in
      let a = 2 * Float.pi * u + 1.1 * v
      let seam = sin(3 * a - 6 * v + phase)
      let core = smooth(facing, 0.05, 0.95)
      let t = heat * (0.24 + 0.74 * core - 0.15 * seam) * (1 - 0.66 * v * v) + 0.07 * (1 - v)
      return C(Self.fire(t), 1)
    })
  }

  // A cauliflower of smoke. The furnace lights it from underneath until the
  // lump has climbed too far to catch any of it.
  mutating func billow(_ p: V, _ r: Float, _ seed: Float, _ ember: Float, _ alpha: Float) {
    guard r > 0.01, alpha > 0.01 else { return }
    skin(12, 8, { u, v in
      let a = 2 * Float.pi * u, e = Float.pi * (v - 0.5)
      let d = V(cos(e) * cos(a), sin(e), -cos(e) * sin(a))
      let k = abs(sin(d.x * 3.1 + seed) * cos(d.z * 2.9 - seed) + 0.6 * sin(d.y * 4.3 + seed * 2))
      return p + d * (r * (0.74 + 0.34 * k)) * V(1, 0.86, 1)
    }, { facing, n, _, _ in
      let day = 0.5 + 0.5 * dot(n, Self.sun)
      let ash = V(0.026, 0.021, 0.024) + V(0.155, 0.128, 0.118) * (day * day)
      let under = smooth(-n.y, -0.35, 0.85) * ember
      let rgb = ash * (0.72 + 0.28 * facing) + Self.fire(0.30 + 0.34 * under) * under
      return C(simd_min(rgb, V(repeating: 1)), alpha)
    })
  }

  // A clod with four corners on top and a smaller root. Charred turf, brown
  // earth, and whatever it was lying on still glowing on the broken side.
  mutating func clod(
    _ center: V, _ turn: simd_quatf, _ corners: [V], _ depth: Float, _ hot: Float, _ alpha: Float,
    char: Float = 1
  ) {
    let n = corners.count
    func put(_ v: V) -> V { center + turn.act(v) }
    let top = corners.map(put)
    let root = corners.indices.map { put(corners[$0] * V(0.68, 1, 0.68) - V(0, depth * (0.8 + 0.4 * grit(Float($0), depth * 9)), 0)) }
    let crown = put(V(0, 0.014, 0)), keel = put(V(0, -depth * 1.35, 0))
    func shade(_ a: V, _ b: V, _ c: V) -> Float {
      let n = cross(b - a, c - a)
      return length_squared(n) < 1e-14 ? 0.5 : 0.42 + 0.58 * max(0, dot(normalize(n), Self.sun))
    }
    let green = V(0.046, 0.038, 0.017) * char + V(0.10, 0.15, 0.018) * (1 - char)
    let turf = ground.sod ? green : ground.top * (0.72 - 0.56 * char)
    let earth = ground.sod ? V(0.135, 0.056, 0.024) : ground.clay * 0.55
    let glow = Self.fire(0.30 + 0.24 * hot)
    for i in 0..<n {
      let j = (i + 1) % n
      let lid = shade(crown, top[i], top[j])
      let a = Vertex(position: crown, color: C(turf * lid * 1.2, alpha))
      func edge(_ i: Int) -> C {
        let worn = 0.35 + 1.5 * grit(Float(i) + 3, corners[i].x * 7 + corners[i].z)
        return C((turf * 0.8 + earth * (0.7 * worn)) * lid, alpha)
      }
      face(a, Vertex(position: top[i], color: edge(i)), Vertex(position: top[j], color: edge(j)))
      let wall = shade(top[i], root[i], root[j])
      let rim = C(earth * wall, alpha)
      let low = C(earth * (wall * (1 - 0.8 * hot) * 0.7) + glow * (hot * hot), alpha)
      let ti = Vertex(position: top[i], color: rim), tj = Vertex(position: top[j], color: rim)
      let ri = Vertex(position: root[i], color: low), rj = Vertex(position: root[j], color: low)
      face(ti, ri, rj)
      face(ti, rj, tj)
      let k = Vertex(position: keel, color: C(earth * 0.22 + Self.fire(0.38) * (0.16 * hot), alpha))
      face(rj, ri, k)
    }
  }
}

extension BattleInk {
  mutating func drawHellfire(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let fire = Hellfire(beat) else { return false }
    guard !beat.missed, fire.h < fire.span else { return true }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    // Take both performers' motion back out. The ground doesn't follow them.
    let own = fire.caster()
    let left = V(axis.z, 0, -axis.x)
    let stand = root - left * own.position.x - axis * own.position.y
    let foe = fire.receiver()
    let facing = axis * cos(foe.yaw) + side * sin(foe.yaw)
    let chest = (up * cos(foe.tilt) - facing * sin(foe.tilt)) * (0.52 * foe.scale)
    let under = target - chest + axis * foe.position.y + left * foe.position.x
    let floor: Float = 0.052
    let base = V(stand.x, floor, stand.z)
    let mark = V(under.x, floor, under.z)
    var forge = HellfireForge(view, ground)

    hellfireLight(fire, base, mark, target, axis)
    hellfireGather(&forge, fire, base, axis, side)
    hellfireFissure(&forge, fire, base, mark, side, view)
    hellfireGround(&forge, fire, mark, axis, side, view)
    if fire.b >= 0 {
      hellfirePillar(&forge, fire, mark, axis, side)
      hellfireFront(&forge, fire, mark, axis, side)
      hellfireSmoke(&forge, fire, mark, axis, side)
    }
    forge.paint(&self)
    hellfireSparks(fire, base, mark, axis, side, view)
    return true
  }

  // A nearly vertical axis turns the three gust fronts into pools of light and
  // combs the grass away from each vent. Keep a trace of the lane in it, the
  // lens needs a horizontal direction.
  private mutating func hellfireLight(
    _ fire: Hellfire, _ base: V, _ mark: V, _ target: V, _ axis: V
  ) {
    let tint = C(1, 0.21, 0.02, 1)
    let b = fire.b
    let up = V(0, 1, 0)
    let stamp = fire.envelope(54, 58, 62, 92)
    let head = base + (mark - base) * fire.split
    let run = fire.envelope(56, 66, 100, 128)
    let own = C(base + up * 0.05, 0.42 * fire.envelope(8, 36, 50, 64) + 0.7 * stamp)
    var middle = C(head, 0.62 * run)
    var under = C(mark + up * 0.06, 0.30 * fire.web * (b < 0 ? 1 : 0) + 0.34 * fire.heave)
    if b >= 0 {
      let burn = smooth(b, 0, 2) * (1 - smooth(b, 20, 34))
      middle = C(mark + up * (0.25 + fire.ride(b)), 0.32 * burn)
      let cool = 1 - smooth(b, 18, 52)
      under = C(mark + up * 0.04, 0.85 * cool * smooth(b, 0, 3))
    }
    bend(normalize(up + axis * 0.06), own, middle, under)
    var light = Impact(tint: tint)
    if stamp > 0, fire.age >= 57, fire.age < 71 {
      light = Impact(source: C(base + axis * 0.2, fire.age - 56), impulse: C(up, 0.5), tint: tint)
    }
    if b >= 0 && b < 14 {
      light = Impact(source: C(mark + up * 0.30, b + 1), impulse: C(up, 1.75), tint: tint)
    } else if b >= Hellfire.land && b < Hellfire.land + 13 {
      let t = b - Hellfire.land
      light = Impact(source: C(mark + up * 0.08, t + 1), impulse: C(up, 0.6), tint: tint)
    }
    illuminate(light)
  }

  // Loose fire is dragged in along the grass to the raised foot.
  private func hellfireGather(
    _ forge: inout HellfireForge, _ fire: Hellfire, _ base: V, _ axis: V, _ side: V
  ) {
    let draw = fire.envelope(5, 26, 44, 57)
    let up = V(0, 1, 0)
    for i in 0..<9 where draw > 0 {
      let k = Float(i)
      let u = (fire.age * 0.031 + k * 0.382).truncatingRemainder(dividingBy: 1)
      let a = k * 0.698 + 1.9 * u + fire.clock * 0.012
      let out = axis * cos(a) + side * sin(a)
      let turn = cross(up, out)
      let size = sin(.pi * u) * draw
      let foot = base + out * (1.18 - 0.83 * u)
      let rise = up * (size * (0.40 + 0.22 * grit(k, 1)))
      forge.tongue(
        foot, foot + turn * (0.20 * size) + up * (0.03 * size), foot + rise * 0.7 - out * (0.22 * size),
        foot + rise + turn * (0.30 * size) - out * (0.12 * size), 0.078 * size, k + fire.age * 0.3)
    }
    // The stamp squeezes a short crown out from under the sole.
    let u = (fire.age - 56) / 17
    if u > 0 && u < 1 && fire.h < 0 {
      let size = sin(.pi * powf(u, 0.62))
      for i in 0..<11 {
        let k = Float(i)
        let a = k * 0.571 + 0.2
        let out = axis * cos(a) + side * sin(a)
        let foot = base + out * (0.26 + 0.55 * u * (2 - u))
        let rise = up * (size * (0.32 + 0.21 * grit(k, 2)))
        forge.tongue(
          foot, foot + out * (0.16 * size), foot + rise * 0.8 + out * (0.12 * size),
          foot + rise + out * (0.35 * size), 0.092 * size, k * 2 + fire.age * 0.4)
      }
    }
  }

  // The split is a real slot. The far wall shows as deep as this view lets it
  // and the rest of the opening is the melt at the bottom.
  private mutating func hellfireSlot(
    _ path: [V], _ width: [Float], _ depth: Float, _ heat: Float, _ alpha: Float, _ view: V,
    _ flow: Float
  ) {
    guard path.count > 1, alpha > 0.01 else { return }
    let up = V(0, 1, 0)
    var rows = [(far: V, step: V, near: V, out: V, hot: Float)]()
    for i in path.indices {
      let along = path[min(i + 1, path.count - 1)] - path[max(0, i - 1)]
      let n = normalize(cross(up, along) + V(0, 0, 1e-6))
      let shift = dot(view, n) * depth / max(0.2, view.y)
      let toward: Float = shift < 0 ? -1 : 1
      let w = width[i]
      let far = path[i] - n * (toward * w)
      let wall = min(abs(shift), 1.55 * w)
      let hot = heat * (0.76 + 0.24 * sin(Float(i) * 1.7 - flow))
      rows.append((far, far + n * (toward * wall), path[i] + n * (toward * w), n * toward, hot))
    }
    func color(_ rgb: V, _ a: Float) -> C { C(rgb, a * alpha) }
    for i in 1..<rows.count {
      let a = rows[i - 1], b = rows[i]
      let wa = width[i - 1], wb = width[i]
      // Burnt margin, wall, melt, then the lit lip nearest the camera.
      let rim = V(0.024, 0.012, 0.007)
      for (p, q, s) in [(a.far, b.far, Float(-1)), (a.near, b.near, 1)] {
        hellfireQuad(
          p + a.out * (s * (0.045 + 1.3 * wa)), q + b.out * (s * (0.045 + 1.3 * wb)), q, p,
          color(rim, 0), color(rim, 0), color(rim, 0.94), color(rim, 0.94))
      }
      hellfireQuad(
        a.far, b.far, b.step, a.step, color(HellfireForge.fire(0.10 * a.hot), 1),
        color(HellfireForge.fire(0.10 * b.hot), 1), color(HellfireForge.fire(0.57 * b.hot), 1),
        color(HellfireForge.fire(0.57 * a.hot), 1))
      hellfireQuad(
        a.step, b.step, b.near, a.near, color(HellfireForge.fire(0.98 * a.hot), 1),
        color(HellfireForge.fire(0.98 * b.hot), 1), color(HellfireForge.fire(0.74 * b.hot), 1),
        color(HellfireForge.fire(0.74 * a.hot), 1))
    }
  }

  private mutating func hellfireQuad(
    _ a: V, _ b: V, _ c: V, _ d: V, _ ca: C, _ cb: C, _ cc: C, _ cd: C
  ) {
    let p = Vertex(position: a, color: ca), q = Vertex(position: b, color: cb)
    let r = Vertex(position: c, color: cc), s = Vertex(position: d, color: cd)
    vertices.append(p)
    vertices.append(q)
    vertices.append(r)
    vertices.append(r)
    vertices.append(s)
    vertices.append(p)
  }

  private mutating func hellfireFissure(
    _ forge: inout HellfireForge, _ fire: Hellfire, _ base: V, _ mark: V, _ side: V, _ view: V
  ) {
    let grown = fire.split
    let b = fire.b
    guard grown > 0.01 else { return }
    let up = V(0, 1, 0)
    let lane = mark - base
    let axis = normalize(lane)
    let start: Float = 0.13, end: Float = 0.76
    let cool = 1 - smooth(b, 14, 50)
    let heat = (0.86 + 0.14 * sin(fire.time * 0.3)) * (b < 0 ? 1 : 0.18 + 0.82 * cool)
    let open = 0.72 + 0.28 * smooth(fire.age, 110, 190) + 0.55 * smooth(b, 0, 3)
    let steps = 21
    func spot(_ s: Float) -> V {
      let x = s * Float(steps)
      let i = floor(x), f = x - i
      let jag = (grit(i, 5) - 0.5) * (1 - f) + (grit(i + 1, 5) - 0.5) * f
      return base + lane * (start + (end - start) * s) + side * (0.27 * jag * sin(.pi * min(1, s * 1.4 + 0.1)))
    }
    var path = [V](), width = [Float]()
    for i in 0...steps {
      let s = Float(i) / Float(steps)
      guard s <= grown + 0.04 else { break }
      let edge = smooth(grown * 1.05 - s, 0, 0.17)
      path.append(spot(s))
      width.append(0.057 * open * edge * (0.62 + 0.76 * grit(Float(i), 8)) * (0.6 + 0.4 * smooth(s, 0, 0.2)))
    }
    hellfireSlot(path, width, 0.17, heat, fire.fade, view, fire.time * 0.34)
    // Side splits that fork off the bends.
    for i in 0..<6 {
      let k = Float(i)
      let s = 0.13 + 0.145 * k
      let grow = smooth(grown, s, s + 0.22)
      guard grow > 0.02 else { continue }
      let from = spot(floor(s * Float(steps)) / Float(steps))
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      var twig = [V](), wide = [Float]()
      for j in 0...4 {
        let f = Float(j) / 4
        let reach = grow * (0.27 + 0.20 * grit(k, 3)) * f
        twig.append(from + (side * hand + axis * (0.55 + 0.5 * f)) * reach + axis * (0.07 * (grit(Float(j), k) - 0.5)))
        wide.append(0.024 * open * (1 - f) * grow + 0.0015)
      }
      hellfireSlot(twig, wide, 0.09, heat * 0.9, fire.fade, view, fire.time * 0.3 + k)
    }
    // Clods levered up beside the slot, and jets where the split is running.
    for i in 0..<13 {
      let k = Float(i)
      let s = 0.05 + 0.072 * k
      let pop = smooth(grown, s, s + 0.10)
      guard pop > 0.01 else { continue }
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      let r = 0.052 + 0.045 * grit(k, 4)
      let hop = grown < 1 ? 0.24 * Hellfire.arc(grown, s, s + 0.24) : 0
      let kick = b < 0 ? 0 : 0.17 * Hellfire.arc(b, 9 - 7 * s, 23 - 7 * s)
      let at = spot(s) + side * (hand * (0.09 + r + 0.05 * grit(k, 6))) + up * (hop + kick + 0.012 + r * 0.5)
      let lean = simd_quatf(angle: hand * (0.42 + 0.3 * grit(k, 7)) * pop + 5 * (hop + kick), axis: axis)
        * simd_quatf(angle: k * 1.9, axis: up)
      let corners = [V(-r, 0, -r * 0.8), V(-r * 0.7, 0.01, r), V(r * 0.9, 0, r * 0.7), V(r, 0.015, -r)]
      forge.clod(at, lean, corners.map { $0 * (pop * fire.fade) }, r * 1.2 * pop * fire.fade, 0.55 * heat, 1)
    }
    if fire.h < 0 && grown < 1 {
      for i in 0..<5 {
        let k = Float(i)
        let lag = grown - 0.052 * k
        guard lag > 0 else { continue }
        let foot = spot(lag)
        let size = (1 - k * 0.17) * smooth(grown, 0, 0.1) * (1 - smooth(grown, 0.86, 1))
        let tall = up * (size * (0.58 + 0.12 * sin(fire.age * 1.1 + k * 2)))
        forge.tongue(
          foot, foot + axis * (0.09 * size) + tall * 0.2, foot + tall * 0.8 - axis * (0.05 * size),
          foot + tall - axis * (0.30 * size), 0.082 * size, k * 2.2 + fire.age * 0.5)
      }
    }
    // The pressure also comes back up the slot, one vent after another.
    for i in 0..<7 where b > 0 {
      let k = Float(i)
      let u = (b - 1.4 - 1.35 * k) / 17
      guard u > 0 && u < 1 else { continue }
      let size = sin(.pi * powf(u, 0.55))
      let foot = spot(1 - 0.143 * k) + up * (0.5 * u * u)
      let tall = up * (size * (1.12 - 0.085 * k))
      forge.tongue(
        foot, foot + tall * 0.25 + side * (0.10 * size * sin(k * 3)), foot + tall * 0.75 - axis * (0.14 * size),
        foot + tall - axis * (0.34 * size), 0.128 * size, k * 1.7 + b * 0.6)
    }
  }

  // Sixteen wedges of turf share their corners until the lid comes off.
  private mutating func hellfireGround(
    _ forge: inout HellfireForge, _ fire: Hellfire, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let web = fire.web
    let b = fire.b
    guard web > 0.01 else { return }
    let up = V(0, 1, 0)
    let sectors = 8
    func corner(_ j: Int, _ k: Int) -> V {
      let s = Float(j % sectors)
      let a = (s + 0.62 * (grit(s, Float(k) + 11) - 0.5)) * (2 * .pi / Float(sectors)) + 0.3
      let r = [Float(0.17), 0.55, 1.02][k] * (0.88 + 0.26 * grit(s, Float(k) + 21))
      return axis * (r * cos(a)) + side * (r * sin(a))
    }
    // A bend halfway along each arc, shared by the wedges on both sides of it.
    func bend(_ j: Int, _ k: Int) -> V {
      (corner(j, k) + corner(j + 1, k)) * (0.52 + 0.13 * grit(Float(j % sectors), Float(k) + 26))
    }
    func wedge(_ j: Int, _ k: Int) -> [V] {
      [corner(j, k), corner(j, k + 1), bend(j, k + 1), corner(j + 1, k + 1), corner(j + 1, k), bend(j, k)]
    }
    func middle(_ ring: [V]) -> V { ring.reduce(V.zero, +) / Float(ring.count) }
    if b < 0 {
      let pulse = 0.80 + 0.13 * sin(fire.time * 0.19) + 0.20 * smooth(fire.h, 0, 4)
      // Melt first, one cell at a time, then the wedge that covers it.
      for k in 0..<2 {
        for j in 0..<sectors {
          let show = smooth(web, 0.34 * Float(k) + 0.05 * grit(Float(j), 9), 0.52 + 0.34 * Float(k))
          guard show > 0.01 else { continue }
          let ring = wedge(j, k)
          let hot = HellfireForge.fire(0.88 * pulse), dim = HellfireForge.fire(0.62 * pulse)
          let inner = C(hot, show), outer = C(k == 0 ? hot : dim, show)
          hellfireQuad(mark + ring[0], mark + ring[1], mark + ring[2], mark + ring[5], inner, outer, outer, inner)
          hellfireQuad(mark + ring[5], mark + ring[2], mark + ring[3], mark + ring[4], inner, outer, outer, inner)
        }
      }
      let lift = fire.heave
      for k in 0..<2 {
        for j in 0..<sectors {
          let n = Float(j + 8 * k)
          let show = smooth(web, 0.34 * Float(k) + 0.05 * grit(Float(j), 9), 0.52 + 0.34 * Float(k))
          guard show > 0.01 else { continue }
          let ring = wedge(j, k)
          let center = middle(ring)
          let out = normalize(center)
          let rattle = lift * sin(fire.time * (0.9 + 0.3 * grit(n, 2)) + n)
          let hinge = (k == 0 ? 0.20 : 0.40) * lift + 0.04 * rattle
          let turn = simd_quatf(angle: hinge, axis: cross(up, out))
          let gap = 1 - (0.055 + 0.065 * show + 0.055 * lift)
          let rise = up * (0.017 + (k == 0 ? 0.15 : 0.125) * lift + 0.014 * rattle)
          forge.clod(mark + center + rise, turn, ring.map { ($0 - center) * gap }, 0.12, 0.8, show,
                     char: 0.25 + 0.6 * web)
        }
      }
      // Pressure whistling out between the wedges.
      for i in 0..<16 where lift > 0.05 {
        let k = Float(i)
        let u = (fire.time * 0.036 + k * 0.618).truncatingRemainder(dividingBy: 1)
        // The second eight only break through once the lid is close to going.
        let size = sin(.pi * u) * (i < 8 ? lift : lift * fire.strain)
        let c = corner(i, 1 + (i + i / 8) % 2)
        let out = normalize(c)
        let foot = mark + c * 0.96
        let tall = up * (size * (0.52 + 0.42 * grit(k, 13)))
        forge.tongue(
          foot, foot + tall * 0.4, foot + tall * 0.8 + out * (0.07 * size), foot + tall + out * (0.20 * size),
          0.078 * size, k * 2 + fire.time * 0.5, sides: 6, steps: 7)
      }
      return
    }

    // The bowl. Each buried point is slid along the sight line to the surface,
    // which keeps the parallax even though the field owns the depth buffer.
    let cool = smooth(b, 15, 50)
    let grow = 0.72 + 0.28 * smooth(b, 0, 3)
    let fade = fire.fade
    let rings = 6, around = 32
    func bowl(_ j: Int, _ i: Int) -> Vertex {
      let r = Float(i) / Float(rings)
      let a = Float(j % around) * (2 * .pi / Float(around))
      let rough = 1 + 0.10 * sin(3 * a + 1) + 0.07 * sin(7 * a)
      let depth = 0.23 * (1 - r * r) * grow
      let reach = 1.22 * r * rough * grow
      let p = mark + axis * (reach * cos(a)) + side * (reach * sin(a)) - up * depth
      let vein = 1 - smooth(abs(sin(4 * a + 2.6 * sin(5 * r + 1))), 0, 0.42 - 0.18 * cool)
      let cross = 1 - smooth(abs(sin(7.5 * r + 1.4 * sin(3 * a))), 0, 0.36)
      let crack = max(vein, 0.8 * cross) * (1 - smooth(r, 0.62, 0.92))
      let bed = (1 - smooth(b, 6, 30)) * (0.98 - 0.52 * r)
      let heat = max(bed, crack * (0.88 - 0.46 * cool) * (0.9 + 0.1 * sin(b * 0.4 + a)))
      let wall = V(0.019, 0.011, 0.009) + V(0.03, 0.018, 0.010) * max(0, dot(V(cos(a), 0, sin(a)), V(0.6, 0, 0.3)))
      let rgb = wall + (HellfireForge.fire(0.22 + 0.72 * heat) - wall) * smooth(heat, 0.10, 0.5)
      return Vertex(
        position: p + view * (depth / max(0.2, view.y)),
        color: C(rgb, fade * (1 - smooth(r, 0.70, 1))))
    }
    for i in 0..<rings {
      for j in 0..<around {
        let p = bowl(j, i), q = bowl(j + 1, i), r = bowl(j + 1, i + 1), s = bowl(j, i + 1)
        vertices.append(contentsOf: [p, q, r, r, s, p])
      }
    }
    // The wedges keep their shape in the air. Each has its own range, hang
    // time and tumble, lands once, hops, and stays where it stopped.
    for k in 0..<2 {
      for j in 0..<sectors {
        let n = Float(j + 8 * k)
        let ring = wedge(j, k)
        let center = middle(ring)
        let out = normalize(center)
        let air = 23 + 12 * grit(n, 31)
        let u = min(1, b / air)
        let hop = min(1, max(0, (b - air) / 9))
        let apex = (k == 0 ? 1.55 : 0.95) + 0.85 * grit(n, 32)
        let range = 0.55 + 0.95 * grit(n, 33) + (k == 0 ? 0.45 : 0.15)
        let height = 4 * apex * u * (1 - u) + 0.17 * 4 * hop * (1 - hop)
        let at = mark + center + out * (range * u + 0.13 * hop * (2 - hop)) + up * (height + 0.05)
        let spin = (3.1 + 4 * grit(n, 34)) * u + 0.7 * hop * (2 - hop)
        let tumble = normalize(cross(up, out) + (axis * (grit(n, 35) - 0.5) + up * (grit(n, 36) - 0.5)) * 1.1)
        let turn = simd_quatf(angle: spin, axis: tumble)
        let size = (k == 0 ? Float(0.86) : 0.68) * (0.35 + 0.65 * fade)
        forge.clod(at, turn, ring.map { ($0 - center) * size }, 0.17 * size,
                   0.95 * (1 - smooth(b, 12, 44)), fade)
      }
    }
    for i in 0..<20 {
      let n = Float(i) + 40
      let a = n * 2.39996
      let out = axis * cos(a) + side * sin(a)
      let air = 17 + 21 * grit(n, 1)
      let u = min(1, (b - 2 * grit(n, 2)) / air)
      guard u > 0 else { continue }
      let height = 4 * (0.9 + 1.7 * grit(n, 3)) * u * (1 - u)
      let at = mark + out * (0.25 + (0.7 + 1.3 * grit(n, 4)) * u) + up * (height + 0.02)
      let r = (0.036 + 0.042 * grit(n, 5)) * (0.2 + 0.8 * fade)
      let turn = simd_quatf(angle: 9 * u + n, axis: normalize(cross(up, out) + up * 0.4))
      forge.clod(at, turn, [V(r, 0, -r), V(r * 0.8, 0, r), V(-r, 0, r * 0.7), V(-r * 0.8, 0, -r)], r * 1.5,
                 1 - smooth(b, 14, 46), fade)
    }
    // A few stubborn flames on the lip once the column has gone.
    for i in 0..<8 {
      let k = Float(i)
      let live = smooth(b, 17 + k, 25 + k) * (1 - smooth(b, fire.span - 24 + 1.1 * k, fire.span - 12 + 0.6 * k))
      let a = k * 2.4 + 0.5
      let out = axis * cos(a) + side * sin(a)
      let size = live * (0.62 + 0.38 * sin(b * 0.45 + k * 2.1))
      let foot = mark + out * (0.70 + 0.34 * grit(k, 41))
      let tall = up * (size * (0.27 + 0.25 * grit(k, 42)))
      let sway = side * (0.09 * sin(b * 0.31 + k)) * size
      forge.tongue(foot, foot + tall * 0.4 - sway, foot + tall * 0.8 + sway, foot + tall - sway,
                   0.07 * size, k + b * 0.5, sides: 6, steps: 7)
    }
  }

  // One twisted, folded column with a rolling lip. It throws the body up,
  // holds it there in a ring of hooked tongues, then tears off at the root.
  private func hellfirePillar(
    _ forge: inout HellfireForge, _ fire: Hellfire, _ mark: V, _ axis: V, _ side: V
  ) {
    let b = fire.b
    let up = V(0, 1, 0)
    let rise = 1 - powf(1 - min(1, (b + 1) / 8), 3)
    let tear = smooth(b, 19, 32)
    let alive = smooth(b, -1.4, 1.2) * (1 - smooth(b, 21, 30))
    guard alive > 0.01 else { return }
    let top = max(0.25, fire.ride(min(b, Hellfire.fall)) + 0.10) + 0.62 * tear
    let foot = 0.98 * tear * tear
    // Radius and height of the generating line, root to the closed centre.
    let rib: [V2] = [
      V2(0.94, 0), V2(0.70, 0.075), V2(0.57, 0.22), V2(0.50, 0.42), V2(0.52, 0.64),
      V2(0.65, 0.82), V2(0.84, 0.95), V2(0.93, 1.06), V2(0.84, 1.14), V2(0.58, 1.09),
      V2(0.30, 0.99), V2(0, 0.94),
    ]
    func line(_ v: Float) -> V2 {
      let x = min(0.9999, max(0, v)) * Float(rib.count - 1)
      let i = Int(x), t = x - Float(i)
      let p = rib[max(0, i - 1)], q = rib[i], r = rib[i + 1], s = rib[min(rib.count - 1, i + 2)]
      let m = (r - p) * 0.5, n = (s - q) * 0.5
      let t2 = t * t, t3 = t2 * t
      return q * (2 * t3 - 3 * t2 + 1) + m * (t3 - 2 * t2 + t) + r * (3 * t2 - 2 * t3) + n * (t3 - t2)
    }
    let girth = alive * (0.55 + 0.45 * smooth(b, 0, 5)) * (1 + 0.035 * sin(b * 1.3))
    func fold(_ u: Float, _ v: Float) -> Float {
      let a = 2 * Float.pi * u
      let big = abs(sin(3 * a + 5.2 * v - b * 0.34 + 0.5 * sin(9 * v - b * 0.6)))
      let small = abs(sin(5 * a - 11 * v + b * 0.72))
      return 0.66 * sqrt(big) + 0.34 * small
    }
    forge.skin(48, 24, { u, v in
      let g = line(v)
      let f = fold(u, v)
      let a = 2 * Float.pi * u
      let r = g.x * girth * (0.70 + 0.42 * f)
      let y = foot + (top - foot) * g.y * rise + 0.07 * (f - 0.5) * smooth(v, 0.4, 0.7) * smooth(1 - v, 0, 0.2)
      return mark + axis * (r * cos(a)) + side * (r * sin(a)) + up * max(-0.02, y)
    }, { facing, n, u, v in
      // Hot in the creases, cooling on the backs of the folds and the rim.
      let crease = 1 - smooth(fold(u, v), 0.18, 0.86)
      let core = smooth(facing, 0, 0.9)
      let root = 1 - smooth(v, 0, 0.3)
      let t = 0.13 + 0.33 * core + 0.62 * crease * (0.5 + 0.5 * core) + 0.10 * root - 0.42 * tear * (1 - crease)
      return C(HellfireForge.fire(t), 1)
    })
    // Hooked tongues around the body. The near ones stay low to leave it in view.
    for i in 0..<11 {
      let k = Float(i)
      let a = k * (2 * .pi / 11) + 0.045 * b
      let out = axis * cos(a) + side * sin(a)
      let near = smooth(dot(out, normalize(V(forge.view.x, 0, forge.view.z))), -0.1, 0.8)
      let wave = 0.82 + 0.18 * sin(b * 0.55 + k * 2.3)
      let size = smooth(b, 1.5 + 0.25 * k, 8 + 0.25 * k) * (1 - smooth(b, 20 + 0.6 * k, 29 + 0.5 * k)) * wave
      let turn = cross(up, out)
      let from = mark + out * (0.70 * girth + 0.10 * tear) + up * (top * 0.86 * rise + 0.55 * tear)
      let tall = up * (size * (1.62 - 1.16 * near + 0.42 * grit(k, 51)))
      forge.tongue(
        from, from + out * (0.52 * size) + tall * 0.10, from + out * (0.60 * size) + tall * 0.74,
        from + tall + (turn * 0.24 - out * (0.18 + 0.20 * near)) * size, 0.165 * size * (1 - 0.25 * near),
        k * 1.9 + b * 0.55, sides: 9, steps: 11)
    }
    // The jet itself carries on past the body, far side only.
    let away = normalize(V(-forge.view.x, 0, -forge.view.z))
    let wing = cross(up, away)
    for i in 0..<5 {
      let k = Float(i) - 2
      let size = smooth(b, 0.5 + 0.7 * abs(k), 8 + abs(k)) * (1 - smooth(b, 18 + abs(k), 30 - abs(k)))
      let lash = sin(b * 0.62 + k * 2.1)
      let from = mark + away * (0.42 + 0.05 * k * k) + wing * (0.29 * k) + up * (top * 0.72 * rise + 0.8 * tear)
      let tall = up * (size * (2.35 - 0.30 * abs(k) + 0.13 * lash))
      forge.tongue(
        from, from + tall * 0.24 + wing * (0.17 * k * size), from + tall * 0.68 + wing * ((0.20 * k - 0.10 * lash) * size),
        from + tall + wing * ((0.10 * k + 0.22 * lash) * size), 0.255 * size, k * 2.7 + b * 0.62,
        heat: 1.05, sides: 10, steps: 13)
    }
    // Tongues ripped off the flank, climbing past the column as they go.
    for i in 0..<9 {
      let k = Float(i)
      let u = (b - 1 - 2.3 * k) / 11
      guard u > 0 && u < 1 else { continue }
      let a = k * 2.4 + 0.9
      let out = axis * cos(a) + side * sin(a)
      let size = sin(.pi * u)
      let from = mark + out * (0.56 + 0.20 * u) + up * (0.10 + 1.0 * u)
      let turn = cross(up, out)
      forge.tongue(
        from, from + out * (0.24 * size) + up * (0.12 * size), from + up * (0.48 * size) + turn * (0.12 * size),
        from + up * (0.72 * size) - turn * (0.20 * size) + out * (0.10 * size), 0.105 * size, k + b * 0.6)
    }
  }

  // The lateral blast: a low breaking wave that opens over the turf.
  private func hellfireFront(
    _ forge: inout HellfireForge, _ fire: Hellfire, _ mark: V, _ axis: V, _ side: V
  ) {
    let u = fire.b / 16
    guard u > 0 && u < 1 else { return }
    let up = V(0, 1, 0)
    let radius = 0.62 + 1.75 * (1 - (1 - u) * (1 - u))
    let size = smooth(u, 0, 0.22) * (1 - smooth(u, 0.40, 0.84))
    for i in 0..<26 {
      let k = Float(i)
      let a = (k + 0.5 * grit(k, 61)) * (2 * .pi / 26)
      let out = axis * cos(a) + side * sin(a)
      let turn = cross(up, out)
      let own = size * (0.72 + 0.52 * grit(k, 62))
      let foot = mark + out * (radius - 0.20 * own + 0.13 * (grit(k, 63) - 0.5))
      let tall = up * (0.47 * own)
      forge.tongue(
        foot - out * (0.24 * own), foot + out * (0.10 * own) + tall * 0.12, foot + tall * 1.15 + out * (0.03 * own),
        foot + tall * 0.72 + out * (0.42 * own) + turn * (0.12 * own * sin(k * 3)), 0.125 * own,
        k * 2.1 + fire.b * 0.5, heat: 1 - 0.32 * u, sides: 7, steps: 8)
    }
  }

  private func hellfireSmoke(
    _ forge: inout HellfireForge, _ fire: Hellfire, _ mark: V, _ axis: V, _ side: V
  ) {
    let b = fire.b
    let up = V(0, 1, 0)
    for i in 0..<15 {
      let k = Float(i)
      let u = (b - 17 - 0.95 * k) / (24 + 8 * grit(k, 71))
      guard u > 0 && u < 1 else { continue }
      let a = k * 2.4
      let out = axis * cos(a) + side * sin(a)
      let away = 0.28 + 0.42 * grit(k, 72) + 0.40 * u
      let high = 0.35 + 1.15 * grit(k, 73) + 1.05 * u
      let r = (0.17 + 0.22 * grit(k, 74)) * smooth(u, 0, 0.32) * (1 - 0.72 * smooth(u, 0.58, 1))
      // Keep the bank on the far side, off the face of whoever stood here.
      let back = V(-forge.view.x, 0, -forge.view.z) * 0.42
      forge.billow(mark + out * away + back + up * high, r, k * 1.7 + u * 1.3, 1 - smooth(u, 0.05, 0.55),
                   0.96 * (1 - smooth(u, 0.55, 1)))
    }
    // The body hits the floor of the bowl and knocks a low skirt of ash out.
    let t = (b - Hellfire.land) / 17
    for i in 0..<11 where t > 0 && t < 1 {
      let k = Float(i)
      let a = k * 0.571 + 0.3
      let out = axis * cos(a) + side * sin(a)
      let slip = t * (2 - t)
      let r = (0.09 + 0.06 * grit(k, 81)) * sin(.pi * powf(t, 0.6))
      forge.billow(mark + out * (0.45 + 0.72 * slip) + up * (0.05 + 0.13 * slip), r, k * 2.3 + t, 0.4 * (1 - t),
                   0.8 * (1 - smooth(t, 0.35, 1)))
    }
  }

  private mutating func hellfireSparks(
    _ fire: Hellfire, _ base: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let b = fire.b
    func streak(_ tail: V, _ head: V, _ w: Float, _ color: C) {
      let n = cross(head - tail, view)
      guard length_squared(n) > 1e-9, color.w > 0.01 else { return }
      let width = normalize(n) * w
      strip([tail, head + (head - tail) * 0.13], [width, width], color, 2)
    }
    // Embers go up in the draft over whichever ground is open.
    let draft = b < 0 ? 0.35 * fire.split + 0.65 * fire.heave : fire.fade
    for i in 0..<18 where draft > 0.02 {
      let k = Float(i)
      let life = 34 + 22 * grit(k, 91)
      let u = (fire.time / life + grit(k, 92)).truncatingRemainder(dividingBy: 1)
      let a = k * 2.4 + 1.5 * u
      let out = axis * cos(a) + side * sin(a)
      let from = i % 3 == 0 && b < 0 ? base + (mark - base) * (0.2 + 0.5 * grit(k, 93)) : mark
      let p = from + out * ((0.2 + 0.72 * grit(k, 94)) * (1 + 0.3 * u)) + up * (0.05 + 1.35 * u)
      let drift = up * 0.055 + cross(up, out) * (0.03 * cos(fire.time * 0.2 + k))
      streak(p - drift, p, 0.017 * sin(.pi * u), C(1, 0.40, 0.06, draft * sin(.pi * u)))
    }
    guard b >= 0 else { return }
    for i in 0..<44 {
      let k = Float(i)
      let life = 13 + 23 * grit(k, 95)
      let t = b - 6 * grit(k, 96)
      guard t > 0 && t < life else { continue }
      let a = k * 2.39996
      let out = axis * cos(a) + side * sin(a)
      let speed = out * (0.085 + 0.12 * grit(k, 97)) + up * (0.12 + 0.13 * grit(k, 98))
      func at(_ t: Float) -> V {
        mark + out * 0.3 + up * 0.15 + speed * (11 * (1 - exp(-t / 11))) - up * (0.0021 * t * t)
      }
      let head = at(t)
      guard head.y > 0.03 else { continue }
      let u = t / life
      streak(at(max(0, t - 2.4)), head, 0.025 * (1 - 0.6 * u), C(1, 0.52 - 0.3 * u, 0.09, 1 - smooth(u, 0.5, 1)))
    }
  }
}
