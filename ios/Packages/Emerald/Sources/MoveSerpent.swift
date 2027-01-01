import simd

// Two tails, two weights. Iron Tail is forged plate by plate out of the turf,
// cocked over the back like a scorpion, then swung over a somersault as a
// hammer. Poison Tail is all wrist: a wet, scaled whip coils round the near
// foot, drips, and cuts flat across the lane on one full turn of the body.
//
// Every shape is a function of the two clocks alone. A wake or a loose plate
// can therefore ask where the tail was some ticks ago and leave from there.
private struct Serpent {
  let iron, missed, knockout: Bool
  let side, age, boil, delay: Float
  var hit: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "iron tail": iron = true
    case "poison tail": iron = false
    default: return nil
    }
    side = beat.side
    missed = beat.missed
    hit = missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    age = beat.performanceAge
    // The announcement clock all but stops while the cartridge finishes its
    // animation. Undo that brake for the sway and the drips only.
    var run = age
    if beat.scriptMove != 0, age > 182 {
      run = 182
      let ramp = min(20, age - 182) / 8
      for i in 0..<8 {
        run += ramp / (1 - 0.976 * smooth(182 + (Float(i) + 0.5) * ramp, 182, 202))
      }
      run += 41 * min(7, max(0, age - 202)) + max(0, age - 209)
    }
    boil = run
    // A tail that is not up yet needs longer to come round.
    let ready = smooth(age, 70, 118) * (1 - smooth(age, 218, 258))
    delay = 8 + (2 * (1 - ready)).rounded()
  }

  func at(_ h: Float) -> Serpent {
    var m = self
    m.hit = h
    return m
  }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }
  var t: Float { hit - delay }
  var hold: Float { 1 - smooth(age, 218, 259) }
  var swing: Float { min(1, max(0, hit / delay)) }

  func arc(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (x - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Field stretches the footprint, banks, then pitches about the sole.
  private func footing(_ p: Pose) -> Float {
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    return max(0.34 * pitch + 0.16 * roll, -0.43 * pitch + 0.14 * roll, 0.29 * roll)
      * (1 + 0.31 * p.action.x)
  }

  // X runs toward the near sideline, Y down the lane.
  func caster() -> Pose {
    if missed { return whiff() }
    return iron ? somersault() : pirouette()
  }

  private func whiff() -> Pose {
    // BattleBeat adds the outside step and unwinds the pose from tick 97.
    let load = clock.envelope(.announce, 6, 34, 42, 56)
    let leap = arc(age, 44, 86)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = 1.05 * smooth(age, 44, 84) - 0.13 * load
    p.action.x = 0.24 * load + 0.22 * clock.envelope(.announce, 80, 87, 90, 104)
    p.action.y = 0.8 * leap
    if iron {
      p.tilt = -0.14 * load + 1.35 * leap
      p.lift = max(footing(p), 0.92 * leap)
    } else {
      p.yaw = -0.35 * load + 2 * .pi * smooth(age, 46, 88)
      p.tilt = 0.12 * leap
      p.lift = max(footing(p), 0.10 * leap)
    }
    return p
  }

  private func somersault() -> Pose {
    // Two stamps call the plates up. The back foot digs in as the head locks.
    let wait = 1 - smooth(hit, 0, 2)
    let stamp = clock.envelope(.announce, 14, 22, 24, 34)
      + 0.8 * clock.envelope(.announce, 42, 49, 51, 61)
    let knee = arc(age, 6, 22) + arc(age, 34, 49)
    let haul = smooth(age, 62, 112) * hold
    let clang = clock.envelope(.announce, 100, 104, 105, 118)
    let sway = sin(0.085 * boil) * haul
    let fly = powf(swing, 1.35)
    let back = smooth(t, 3, 19)
    let up = fly * (1 - back)
    let bounce = arc(t, 3, 20)
    let land = clock.envelope(.hit, delay + 17, delay + 20, delay + 21, 36.5)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (0.05 * stamp - 0.15 * haul - 0.05 * clang) * wait + 0.60 * up
    p.position.x = 0.04 * sway * wait + 0.10 * bounce
    p.yaw = (0.10 * stamp - 0.30 * haul - 0.04 * sway) * wait - 0.18 * bounce
    p.tilt = (0.12 * stamp - 0.07 * knee - 0.13 * haul + 0.10 * clang + 0.014 * sway) * wait
    p.tilt += 2.05 * up + 0.05 * exp(-max(0, t) * 0.3) * sin(2.4 * max(0, t)) + 0.13 * land
    p.action.x = (0.20 * stamp + 0.15 * haul + 0.16 * clang) * wait + 0.26 * land
    p.action.y = 0.45 * haul * wait + 0.9 * up
    p.action.z = (-0.05 * knee + 0.03 * sway) * wait + 0.10 * bounce
    let air = 0.10 * knee * wait + 1.24 * up + 0.34 * arc(hit, 0, delay) + 0.20 * bounce
    p.lift = max(footing(p) * (1 - smooth(p.tilt, 0.6, 1.4)), air)
    return p
  }

  // How far the body has turned, in radians. Pi puts its back to the target.
  func turn(_ h: Float) -> Float {
    if h <= 0 { return 0 }
    if h < delay { return .pi * powf(h / delay, 1.7) }
    let u = min(1, (h - delay) / 15)
    return .pi * (2 - (1 - u) * (1 - u))
  }

  private func pirouette() -> Pose {
    let wait = 1 - smooth(hit, 0, 3)
    let sink = smooth(age, 8, 44) * hold
    let coil = smooth(age, 62, 116) * hold
    let sway = sin(0.075 * boil) * sink
    let drive = smooth(hit, 0, delay)
    let home = smooth(t, 9, 24)
    let hop = arc(t, 9, 24)
    let whip = arc(hit, 0, delay + 12)
    let brake = clock.envelope(.hit, delay + 22, delay + 24, delay + 25, 36.5)
    var p = Pose(position: .zero, yaw: turn(hit))
    p.position.y = -0.10 * coil * wait + 0.78 * drive * (1 - home)
    p.position.x = 0.075 * sway * wait + 0.13 * whip
    p.yaw += (0.16 * sway - 0.34 * coil) * wait
    p.tilt = (0.10 * sink + 0.05 * coil) * wait + 0.10 * whip - 0.06 * hop + 0.09 * brake
    p.action.x = (0.17 * sink + 0.05 * coil + 0.025 * sway) * wait + 0.16 * whip + 0.2 * brake
    p.action.y = 0.35 * coil * wait + 0.85 * whip
    p.action.z = 0.07 * sway * wait - 0.15 * whip
    p.lift = max(footing(p), 0.21 * hop)
    return p
  }

  // Y is still measured down the attacker's lane, so a positive y is a retreat.
  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let brace = smooth(age, 82, 128) * hold * (1 - smooth(hit, 0, 4))
    p.position.y = 0.06 * brace
    p.tilt = -0.09 * brace
    p.action.x = 0.10 * brace
    guard t > 0 else { return p }
    let c = at(hit).late
    let home = knockout ? 0 : smooth(hit, 27, 36)
    if iron {
      // Driven straight into the turf, held there, then thrown off the rebound.
      let crush = c.envelope(.hit, 0, 1.5, 4, 8)
      let air = arc(t, 6, 17)
      let land = c.envelope(.hit, 16, 18, 19, 25)
      let slide = smooth(t, 5, 17)
      p.position.y += (0.05 * crush + 0.40 * slide) * (1 - home)
      p.position.x = -0.10 * slide * (1 - home)
      p.tilt += 0.16 * crush - 0.40 * air + 0.16 * land
      p.yaw = -0.42 * air + 0.10 * land
      p.action.x += 0.46 * crush + 0.30 * land
      p.action.y = 0.3 * air
      p.action.z = 0.16 * air
      p.lift = max(footing(p), 0.46 * air + 0.07 * arc(hit, 27, 36))
      p.flash = 0.50 * c.envelope(.hit, 0, 1, 2, 7)
    } else {
      // Spun off its feet along the cut. The shiver is the poison arriving.
      let jolt = c.envelope(.hit, 0, 1.5, 2, 6)
      let air = arc(t, 1, 11)
      let slide = min(1, t / 12) * (2 - min(1, t / 12))
      let land = c.envelope(.hit, 10, 12, 13, 18)
      let shiver = c.envelope(.hit, 12, 14, 20, 26) * sin(1.9 * t)
      p.position.x = -0.46 * slide * (1 - home)
      p.position.y += 0.15 * slide * (1 - home) + 0.016 * shiver
      p.yaw = 0.95 * slide * (1 - home) + 0.05 * shiver
      p.tilt += -0.12 * jolt - 0.13 * air + 0.13 * land
      p.action.x += 0.12 * jolt + 0.28 * land + 0.05 * abs(shiver)
      p.action.z = -0.36 * air + 0.07 * shiver
      p.lift = max(footing(p), 0.27 * air + 0.07 * arc(hit, 27, 36))
      p.flash = 0.42 * jolt
    }
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
  private var late: MoveTimeline { MoveTimeline(age: age, hit: t) }
}

extension BattleBeat {
  func poseSerpent(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let m = Serpent(self) else { return false }
    if missed && !casting { return true }
    let q = casting ? m.caster() : m.receiver()
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    p.position += lane * q.position.y + near * q.position.x
    p.yaw += side * q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.scale *= q.scale
    p.action += q.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += q.flash
    return true
  }
}

// MARK: - Shapes

private struct SerpentStage {
  typealias V = SIMD3<Float>
  let m: Serpent
  let axis, near, home, foe: V
  let up = V(0, 1, 0)

  init(_ m: Serpent, _ root: V, _ target: V, _ axis: V) {
    self.m = m
    self.axis = axis
    let near = cross(axis, V(0, 1, 0)) * m.side
    self.near = near
    let a = m.caster()
    home = root - axis * a.position.y - near * a.position.x - V(0, a.lift, 0)
    // BattleInk hands over the moving chest. Walk it back to the mark.
    let r = m.receiver()
    let yaw = (m.side > 0 ? Float(-0.927) : 2.215) + m.side * r.yaw
    let spine = V(sin(yaw), 0, cos(yaw)) * sin(r.tilt) + V(0, cos(r.tilt), 0)
    foe = target - spine * (0.52 * r.scale) - V(0, r.lift, 0) - near * r.position.x
      - axis * r.position.y
  }

  var mark: V {
    m.iron ? foe - axis * 0.40 + up * 0.94 : foe - axis * 0.20 + near * 0.30 + up * 0.50
  }

  func victim(_ v: V) -> V {
    let r = m.receiver()
    let c = cos(r.yaw), s = sin(r.yaw)
    // Yaw turns the lane away from the near side.
    let q = V(v.x * c + v.z * s, v.y * (1 - 0.6 * r.action.x) + r.lift, v.z * c - v.x * s)
    return foe + axis * (r.position.y + q.x) + near * (r.position.x + q.z) + up * q.y
  }

  struct Spine {
    var p = [V](), along = [V]()
    func at(_ s: Float) -> (p: V, z: V) {
      let x = min(1, max(0, s)) * Float(p.count - 1)
      let i = min(p.count - 2, Int(x)), f = x - Float(i)
      return (p[i] + (p[i + 1] - p[i]) * f, normalize(along[i] + (along[i + 1] - along[i]) * f))
    }
  }
  static let steps = 44

  func spine(_ h: Float, still: Bool = false) -> Spine {
    m.iron ? hammer(m.at(h)) : whip(m.at(h), still)
  }

  // Socket at the rump. Pitch swings it over the head in the somersault.
  private func rump(_ q: Pose, _ y: Float, _ z: Float) -> (p: V, ahead: V, out: V) {
    let ahead = axis * cos(q.yaw) - near * sin(q.yaw)
    let out = near * cos(q.yaw) + axis * sin(q.yaw)
    let fall = ahead * cos(q.tilt) - up * sin(q.tilt)
    let neck = ahead * sin(q.tilt) + up * cos(q.tilt)
    let foot = home + axis * q.position.y + near * q.position.x + up * q.lift
    return (foot + neck * (y * (1 - 0.4 * q.action.x)) - fall * z, ahead, out)
  }

  // Angles are measured in the swinging plane, from straight ahead to up.
  private func hammer(_ q: Serpent) -> Spine {
    let body = q.caster()
    let socket = rump(body, 0.40, 0.24)
    let t = q.t
    let raise = max(smooth(q.age, 64, 108) * q.hold, smooth(q.hit, 0, 3))
    let slump = smooth(q.age, 216, 246) * (1 - smooth(q.hit, 0, 3))
    let ring = t > 0 ? 0.15 * exp(-t / 6) : 0
    let ground = home.y + 0.10
    var s = Spine()
    var p = socket.p
    let length: Float = 1.92
    for i in 0...Self.steps {
      let u = Float(i) / Float(Self.steps)
      let low = Float.pi + 0.34 - 0.95 * u
      let cocked = 2.95 - 2.85 * u + 0.05 * sin(0.085 * q.boil - 3 * u) + 0.035 * u * sin(q.boil * 0.9)
      // The root leads, the head comes round last and fastest.
      let lash = smooth(q.swing * 1.42 - 0.42 * u, 0.04, 1)
      let struck = 1.28 - 2.15 * u
      let kick = smooth(t - 3 * u, 2.5, 11)
      let thrown = 2.75 - 1.9 * u
      var a = low + (cocked - low) * raise * (1 - 0.8 * slump)
      a += 0.46 * u * sin(.pi * min(1, q.swing * 1.6)) * (1 - lash)
      a += (struck - a) * lash
      a += (thrown - a) * kick
      a += ring * u * sin(2.3 * t - 5 * u)
      let d = socket.ahead * cos(a) + up * sin(a)
      s.p.append(p)
      s.along.append(d)
      p += d * (length / Float(Self.steps))
      p.y = max(p.y, ground)
    }
    let w = smooth(q.hit, q.delay - 3, q.delay) * (1 - smooth(t, 3, 8))
    if w > 0 { aim(&s, mark, reach: 0.20, w) }
    return s
  }

  // One loop round the near foot, then the neck of a cobra.
  private func whip(_ q: Serpent, _ still: Bool) -> Spine {
    let body = q.caster()
    let socket = rump(body, 0.27, 0.22)
    let t = q.t
    let out = max(smooth(q.age, 16, 86) * q.hold, smooth(q.hit, 0, q.delay - 2))
    let rear = max(smooth(q.age, 62, 112) * q.hold, smooth(q.hit, 0, 2))
    let cut = smooth(q.hit, 0, 4.5)
    let gone = smooth(t, 11, 23)
    let length = (2.12 - 0.22 * cut) * out * (1 - gone)
    let calm: Float = still ? 0 : 1
    var s = Spine()
    var p = socket.p
    for i in 0...Self.steps {
      let u = Float(i) / Float(Self.steps)
      let wave = sin(0.075 * q.boil - 4.2 * u) * calm
      let around = 2.62 - 2.25 * smooth(u, 0, 0.86) + 0.30 * wave * u
      let lying: Float = -0.55 * (1 - smooth(u, 0.02, 0.16)) + 0.10
      let neck = 1.30 * smooth(u, 0.42, 0.62) - 1.0 * smooth(u, 0.80, 1)
      let climb = lying + rear * (neck + 0.10 * sin(0.075 * q.boil + 1.1 - 3 * u) * u * calm)
      // Bend the whip by asking for the angle of an earlier body.
      let lag = q.turn(q.hit - 3.4 * u)
      let sweep = Float.pi - lag + 0.10 * u
      let a = around + (sweep - around) * cut
      let e = climb + (0.20 - 0.10 * u - climb) * cut
      let d = (axis * cos(a) + near * sin(a)) * cos(e) + up * sin(e)
      s.p.append(p)
      s.along.append(d)
      p += d * (length / Float(Self.steps))
      p.y = max(p.y, home.y + 0.085)
    }
    let w = smooth(q.hit, q.delay - 3, q.delay) * (1 - smooth(t, 1, 5))
    if w > 0 { aim(&s, mark, reach: 0.34, w) }
    return s
  }

  // Turn and stretch the whole tail about its socket until the head meets
  // the confirmed mark, wherever the early or late hit caught the body.
  private func aim(_ s: inout Spine, _ goal: V, reach: Float, _ w: Float) {
    let o = s.p[0]
    let tip = s.p[s.p.count - 1] + s.along[s.along.count - 1] * reach
    let a = tip - o, b = goal - o
    guard length(a) > 0.05, length(b) > 0.05 else { return }
    let turn = simd_quatf(from: normalize(a), to: normalize(b))
    let q = simd_slerp(simd_quatf(angle: 0, axis: up), turn, w)
    let k = 1 + (min(1.5, max(0.55, length(b) / length(a))) - 1) * w
    for i in s.p.indices {
      s.p[i] = o + q.act(s.p[i] - o) * k
      s.along[i] = q.act(s.along[i])
    }
  }
}

// MARK: - Materials

private struct SerpentLight {
  typealias V = SIMD3<Float>
  let view: V
  let sun, half: V
  init(_ view: V) {
    self.view = view
    sun = normalize(V(0.39, 0.86, 0.33))
    half = normalize(sun + view)
  }

  // Blued steel in a clearing: pale sky, one hard white horizon, dark hedge
  // and a green bounce off the lawn. Heat burns through from the inside.
  func steel(_ n: V, _ heat: Float, _ shade: Float = 1) -> V {
    let r = n * (2 * dot(n, view)) - view
    var c: V
    if r.y > 0 {
      let haze = V(0.90, 0.93, 0.96), sky = V(0.12, 0.20, 0.36)
      c = haze + (sky - haze) * smooth(r.y, 0.03, 0.62)
    } else {
      let hedge = V(0.020, 0.028, 0.045), lawn = V(0.10, 0.135, 0.11)
      c = hedge + (lawn - hedge) * smooth(-r.y, 0.12, 0.95)
    }
    c *= (0.62 + 0.50 * max(0, dot(n, sun))) * shade
    c += V(1, 0.95, 0.82) * powf(max(0, dot(r, sun)), 26)
    // Even at full heat the turned faces stay readable, dull red to straw.
    let form = 0.34 + 0.78 * smooth(0.5 + 0.5 * dot(n, half), 0.35, 1)
    let hot = (V(0.92, 0.135, 0.008) + V(0.16, 0.36, 0.06) * smooth(heat, 0.72, 1)) * form
    return simd_min(c + (hot - c) * min(1, heat * 0.94), V(repeating: 1.1))
  }

  // Venom and wet scale. Body light, a lilac rim and one clean sun spot.
  func wet(_ n: V, _ dark: V, _ lit: V, _ gloss: Float = 1) -> V {
    let wrap = smooth(0.5 + 0.5 * dot(n, sun), 0.12, 0.96)
    let edge = powf(1 - max(0, dot(n, view)), 3)
    let spot = smooth(dot(n, half), 0.962, 0.990)
    let r = n * (2 * dot(n, view)) - view
    let sky = smooth(r.y, 0.30, 0.95) * 0.10 * gloss
    let c = dark + (lit - dark) * wrap + V(0.30, 0.09, 0.42) * (0.55 * edge) + V(0.55, 0.62, 1) * sky
    return simd_min(c + V(1, 0.88, 1) * (0.88 * spot * gloss), V(repeating: 1.05))
  }
}

// Ink reads the scene depth but never writes it. Cull the back faces, light
// each corner once and paint from far to near.
private struct Smithy {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  struct Frame {
    var o, x, y, z: V
    func at(_ a: Float, _ b: Float, _ c: Float) -> V { o + x * a + y * b + z * c }
    func turned(_ q: simd_quatf, _ p: V) -> Frame {
      Frame(o: p, x: q.act(x), y: q.act(y), z: q.act(z))
    }
  }
  private struct Face {
    let a, b, c: V
    let x, y, z: C
    let depth: Float
  }
  let view: V
  let light: SerpentLight
  // Convex pieces share one depth, so their neighbours cannot cut into them.
  var layer: Float?
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    light = SerpentLight(view)
    faces.reserveCapacity(4200)
  }

  mutating func finish(_ ink: inout BattleInk) {
    let order = faces.indices.sorted {
      faces[$0].depth == faces[$1].depth ? $0 < $1 : faces[$0].depth < faces[$1].depth
    }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for i in order {
      let f = faces[i]
      ink.vertices.append(.init(position: f.a, color: f.x))
      ink.vertices.append(.init(position: f.b, color: f.y))
      ink.vertices.append(.init(position: f.c, color: f.z))
    }
    faces.removeAll(keepingCapacity: true)
  }

  mutating func tri(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C) {
    guard max(x.w, y.w, z.w) > 0.004 else { return }
    faces.append(Face(a: a, b: b, c: c, x: x, y: y, z: z, depth: layer ?? dot(view, a + b + c) / 3))
  }
  mutating func tile(_ a: V, _ b: V, _ c: V, _ d: V, _ x: C, _ y: C, _ z: C, _ w: C) {
    tri(a, b, c, x, y, z)
    tri(a, c, d, x, z, w)
  }

  // A closed turning on the frame's z. Each step of the profile keeps its own
  // normals, so a lip or a chamfer stays crisp. 'flat' facets the sides too.
  mutating func lathe(
    _ f: Frame, _ profile: [(z: Float, a: Float, b: Float)], _ sides: Int, flat: Bool = false,
    _ alpha: Float = 1, _ paint: (V, Float, Float) -> V
  ) {
    guard alpha > 0.004 else { return }
    let ring = (0...sides).map { j -> V2 in
      let a = (Float(j % sides) + (flat ? 0.5 : 0)) * 2 * .pi / Float(sides)
      return V2(cos(a), sin(a))
    }
    for i in 1..<profile.count {
      let k = profile[i - 1], l = profile[i]
      let rise = l.z - k.z
      func normal(_ e: V2) -> V {
        let slope = (k.a - l.a) * e.x * e.x + (k.b - l.b) * e.y * e.y
        let a = max(0.004, (k.a + l.a) / 2), b = max(0.004, (k.b + l.b) / 2)
        let out = f.x * (e.x / a) + f.y * (e.y / b)
        let n = normalize(out) * max(1e-4, rise) + f.z * slope
        return normalize(n)
      }
      for j in 0..<sides {
        let e = ring[j], g = ring[j + 1]
        let a = f.at(e.x * k.a, e.y * k.b, k.z), b = f.at(g.x * k.a, g.y * k.b, k.z)
        let c = f.at(g.x * l.a, g.y * l.b, l.z), d = f.at(e.x * l.a, e.y * l.b, l.z)
        let n = normal(normalize(e + g))
        guard dot(n, view) > -0.02 else { continue }
        let u = Float(j) / Float(sides), v = Float(i) / Float(profile.count - 1)
        let x = C(paint(flat ? n : normal(e), u, v), alpha)
        let y = flat ? x : C(paint(normal(g), u, v), alpha)
        tile(a, b, c, d, x, y, y, x)
      }
    }
    for (k, n) in [(profile[0], -f.z), (profile[profile.count - 1], f.z)] where dot(n, view) > 0 {
      let x = C(paint(n, 0, 0), alpha)
      for j in 0..<sides {
        tri(
          f.at(0, 0, k.z), f.at(ring[j].x * k.a, ring[j].y * k.b, k.z),
          f.at(ring[j + 1].x * k.a, ring[j + 1].y * k.b, k.z), x, x, x)
      }
    }
  }

  // One armour plate: rolled lip, long taper, a spike along the outer curve.
  mutating func plate(_ f: Frame, _ r: Float, _ l: Float, _ heat: Float, _ alpha: Float) {
    guard r > 0.004 else { return }
    let d = dot(view, f.at(0, 0, l * 0.5))
    let f0 = f, light = light
    layer = d
    lathe(
      f, [
        (-0.12 * l, 0.72 * r, 0.66 * r), (-0.03 * l, 1.05 * r, 0.96 * r), (0.10 * l, 1.09 * r, 0.99 * r),
        (0.66 * l, 0.97 * r, 0.88 * r), (0.74 * l, 0.86 * r, 0.78 * r), (1.04 * l, 0.74 * r, 0.67 * r),
      ], 14, alpha
    ) { n, _, v in
      light.steel(normalize(n + f0.z * (0.34 * (v - 0.5))), heat, v > 0.9 ? 0.62 : (v > 0.7 ? 0.34 : 1))
    }
    layer = d + 0.02 * (dot(f.y, view) > 0 ? 1 : -1)
    let lean = normalize(f.y - f.z * 0.55)
    let spike = Frame(
      o: f.at(0, 0.74 * r, 0.40 * l), x: f.x, y: normalize(cross(lean, f.x)), z: lean)
    lathe(spike, [(0, 0.20 * r, 0.44 * r), (1.05 * r, 0.02 * r, 0.03 * r)], 4, flat: true, alpha) {
      n, _, _ in light.steel(n, heat)
    }
    layer = nil
  }

  // The hammer: a spade of solid steel with ground shoulders.
  mutating func spade(_ f: Frame, _ k: Float, _ heat: Float, _ alpha: Float) {
    guard k > 0.01 else { return }
    layer = dot(view, f.at(0, 0, 0.24 * k))
    let f0 = f, light = light
    lathe(
      f, [
        (-0.03 * k, 0.05 * k, 0.05 * k), (0.02 * k, 0.12 * k, 0.095 * k),
        (0.12 * k, 0.27 * k, 0.120 * k), (0.20 * k, 0.30 * k, 0.115 * k),
        (0.36 * k, 0.215 * k, 0.082 * k), (0.60 * k, 0.012 * k, 0.012 * k),
      ], 8, flat: true, alpha
    ) { n, _, v in light.steel(normalize(n + f0.z * (0.22 * (v - 0.5))), heat) }
    layer = nil
  }

  // Turf torn up with its grass still on.
  mutating func sod(_ p: V, _ x: V, _ y: V, _ z: V, _ seed: Float, _ alpha: Float) {
    guard alpha > 0.01, length_squared(x) > 1e-7 else { return }
    func corner(_ i: Int) -> V {
      let a: Float = i & 1 == 0 ? -1 : 1, b: Float = i & 2 == 0 ? -1 : 1, c: Float = i & 4 == 0 ? -1 : 1
      let k = 0.80 + 0.26 * sin(seed * 3.1 + Float(i) * 2.7)
      let taper: Float = b < 0 ? 0.66 : 1
      return p + x * (a * k * taper) + y * (b * (0.86 + 0.14 * k)) + z * (c * k * taper)
    }
    layer = dot(view, p)
    let q = (0..<8).map(corner)
    for (s, top) in [([2, 6, 7, 3], true), ([0, 1, 5, 4], false), ([0, 2, 3, 1], false),
      ([4, 5, 7, 6], false), ([0, 4, 6, 2], false), ([1, 3, 7, 5], false)] {
      let a = q[s[0]], b = q[s[1]], c = q[s[2]], d = q[s[3]]
      var n = cross(b - a, c - a)
      guard length_squared(n) > 1e-14 else { continue }
      n = normalize(n)
      if dot(n, (a + b + c + d) / 4 - p) < 0 { n = -n }
      guard dot(n, view) > 0 else { continue }
      let l = 0.30 + 0.70 * max(0, dot(n, light.sun))
      let rgb = (top ? V(0.20, 0.30, 0.035) : V(0.135, 0.070, 0.032)) * l
      let e = C(rgb, alpha)
      let f = top ? e : C(rgb * 0.62, alpha)
      tile(a, b, c, d, e, f, e, f)
    }
    layer = nil
  }

  // Rounded drop, drawn out along its flight.
  mutating func drop(_ p: V, _ flight: V, _ r: Float, _ long: Float, _ alpha: Float = 0.97) {
    guard r > 0.003 else { return }
    let z = length_squared(flight) > 1e-9 ? normalize(flight) : V(0, 1, 0)
    let x = normalize(cross(abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0), z))
    let y = cross(z, x)
    let rows = 7, columns = 10
    func at(_ i: Int, _ j: Int) -> (V, C) {
      let v = Float.pi * Float(j) / Float(rows), a = 2 * Float.pi * Float(i % columns) / Float(columns)
      let ring = sin(v) * (1 - 0.24 * cos(v) * min(1, long - 1))
      let side = x * cos(a) + y * sin(a)
      let n = normalize(side * sin(v) - z * (cos(v) / max(1, long)))
      return (p + (side * ring - z * (cos(v) * long)) * r, C(light.wet(n, Self.ink, Self.berry), alpha))
    }
    layer = dot(view, p)
    for j in 0..<rows {
      for i in 0..<columns {
        let a = at(i, j), b = at(i + 1, j), c = at(i + 1, j + 1), d = at(i, j + 1)
        guard dot(a.0 + b.0 + c.0 + d.0 - p * 4, view) > -0.05 * r else { continue }
        tile(a.0, b.0, c.0, d.0, a.1, b.1, c.1, d.1)
      }
    }
    layer = nil
  }
  static let ink = V(0.010, 0.001, 0.026), berry = V(0.150, 0.010, 0.250)

  // Shallow domed pool with a wandering edge.
  mutating func pool(_ p: V, _ a: V, _ b: V, _ size: Float, _ phase: Float, _ alpha: Float) {
    guard size > 0.01, alpha > 0.01 else { return }
    let n = 40
    var last = [(V, C)]()
    let up = V(0, 1, 0)
    for i in 0...n {
      let u = Float(i % n) / Float(n) * 2 * .pi
      let ray = a * cos(u) + b * sin(u)
      let edge = 1 + 0.13 * sin(3 * u + 0.8) + 0.08 * sin(5 * u + phase) + 0.05 * sin(8 * u - phase)
      var row = [(V, C)]()
      let toward = dot(normalize(ray), normalize(V(light.sun.x, 0, light.sun.z)))
      for (r, y) in [(Float(0), Float(0.045)), (0.30, 0.050), (0.58, 0.052), (0.80, 0.046), (0.93, 0.032), (1, 0.006)] {
        // Slow swirl in the skin, a bright meniscus and a slick of sky.
        let swirl = 0.5 + 0.5 * sin(2 * u + 8 * r - phase * 1.6 + 0.7 * sin(3 * u))
        let lip = smooth(r, 0.62, 0.90) * (1 - smooth(r, 0.94, 1))
        var c = Self.ink * 0.8 + (Self.berry - Self.ink) * (0.16 + 0.50 * swirl * swirl * (1 - 0.5 * r))
        c += V(0.42, 0.10, 0.55) * (lip * (0.25 + 0.75 * max(0, toward)))
        c += V(0.62, 0.52, 0.78) * (0.55 * smooth(sin(2 * u + 8 * r - phase * 1.6), 0.90, 1) * smooth(r, 0.1, 0.3) * (1 - smooth(r, 0.75, 0.9)))
        row.append((p + ray * (r * edge * size) + up * y, C(simd_min(c, V(repeating: 1)), alpha)))
      }
      if !last.isEmpty {
        for j in 1..<6 {
          tile(last[j - 1].0, last[j].0, row[j].0, row[j - 1].0, last[j - 1].1, last[j].1, row[j].1, row[j - 1].1)
        }
      }
      last = row
    }
  }

  // Scaled hide. The rows of scales overlap toward the blade; the outer
  // curve carries hot chevrons and the inside pale belly plates.
  mutating func hide(_ s: SerpentStage.Spine, _ belly: (Float) -> V, _ radius: (Float) -> Float) {
    let rows = 81, columns = 14
    var last = [(V, V)](), tint = [C]()
    for i in 0...rows {
      let u = Float(i) / Float(rows)
      let k = s.at(u)
      let row = u * 27
      let tooth = row - floorf(row)
      let r = radius(u) * (1.05 - 0.10 * tooth)
      let b = belly(u)
      let y0 = b - k.z * dot(b, k.z)
      let y = length_squared(y0) > 1e-6 ? normalize(y0) : V(0, 1, 0)
      let x = cross(y, k.z)
      var ring = [(V, V)](), paint = [C]()
      for j in 0...columns {
        let a = 2 * Float.pi * Float(j % columns) / Float(columns)
        let out = x * cos(a) + y * sin(a)
        let n = normalize(out + k.z * (0.36 * (tooth - 0.35)))
        let under = smooth(sin(a), 0.45, 0.72)
        let back = -sin(a)
        let v = 0.5 + 0.5 * sin(row * 1.05 + 2.4 * abs(cos(a)))
        let mark = smooth(v, 0.66, 0.74) * smooth(back, -0.30, 0.05)
        var dark = V(0.020, 0.008, 0.042), lit = V(0.125, 0.045, 0.235)
        dark += (V(0.10, 0.006, 0.07) - dark) * mark
        lit += (V(0.60, 0.040, 0.30) - lit) * mark
        dark += (V(0.12, 0.055, 0.15) - dark) * under
        lit += (V(0.52, 0.34, 0.60) - lit) * under
        let seam = 0.34 + 0.66 * smooth(tooth, 0, 0.42)
        ring.append((k.p + out * r, n))
        paint.append(C(light.wet(n, dark, lit, 0.75) * seam, 1))
      }
      if i > 0 {
        for j in 0..<columns
        where dot(last[j].1 + last[j + 1].1 + ring[j].1 + ring[j + 1].1, view) > -0.35 {
          tile(
            last[j].0, last[j + 1].0, ring[j + 1].0, ring[j].0, tint[j], tint[j + 1], paint[j + 1], paint[j])
        }
      }
      last = ring
      tint = paint
    }
  }

  // Hooked blade. 'edge' is the side that leads; both cheeks fall away from
  // a raised spine to a bright, wet bevel.
  mutating func fang(_ o: V, _ z: V, _ edge: V, _ k: Float, _ gleam: Float) {
    guard k > 0.02 else { return }
    let e = normalize(edge - z * dot(edge, z))
    let n = cross(z, e)
    let steps = 12
    for cheek: Float in [-1, 1] {
      var last = [V](), tone = [C]()
      let facing = dot(n * cheek, view) > 0
      for i in 0...steps {
        let u = Float(i) / Float(steps)
        let bow = -0.10 * sin(.pi * min(1, u * 1.1)) + 0.30 * u * u * u
        let c = o + z * (k * (0.70 * u - 0.05)) + e * (k * bow)
        let wide = k * (0.055 + 0.17 * smooth(u, 0, 0.26)) * (1 - powf(u, 2.4))
        let thick = 0.050 * k * (1 - 0.85 * u) * cheek
        let ring = [c - e * (0.72 * wide), c + n * thick, c + e * (0.62 * wide) + n * (0.45 * thick), c + e * wide]
        let flash = exp(-powf((u - gleam) / 0.11, 2))
        func paint(_ m: V, _ dark: V, _ lit: V, _ add: Float) -> C {
          let rgb = light.wet(normalize(m), dark, lit)
          return C(simd_min(rgb + (V(1, 0.80, 0.98) - rgb) * min(1, add + 0.75 * flash), V(repeating: 1)), 1)
        }
        let row = [
          paint(n * cheek - e, V(0.018, 0.003, 0.035), V(0.120, 0.022, 0.210), 0),
          paint(n * cheek, V(0.018, 0.003, 0.035), V(0.120, 0.022, 0.210), 0),
          paint(n * cheek + e * 0.7, V(0.13, 0.006, 0.10), V(0.60, 0.035, 0.32), 0.0),
          paint(n * cheek + e, V(0.50, 0.06, 0.32), V(1, 0.40, 0.72), 0.22),
        ]
        if i > 0, facing {
          for j in 0..<3 {
            tile(last[j], last[j + 1], ring[j + 1], ring[j], tone[j], tone[j + 1], row[j + 1], row[j])
          }
        }
        last = ring
        tone = row
      }
    }
  }
}

// MARK: - Ink

extension BattleInk {
  mutating func drawSerpent(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Serpent(beat) else { return false }
    guard !m.missed, m.hit < 36.9, m.hit >= 0 || (m.age > 5 && m.age < 262) else { return true }
    let stage = SerpentStage(m, root, target, axis)
    if m.iron {
      ironTail(m, stage, view, right, vertical)
    } else {
      poisonTail(m, stage, view, right, vertical)
    }
    return true
  }

  // Broken ring of light with a soft inner side.
  private mutating func serpentRing(
    _ p: V, _ a: V, _ b: V, _ r: Float, _ width: Float, _ tint: C, _ phase: Float
  ) {
    let lift = cross(a, b)
    for i in 0..<3 {
      let start = phase + Float(i) * 2.094
      var line = [V](), wide = [V]()
      for j in 0...16 {
        let f = Float(j) / 16
        let q = start + f * 1.88
        let ray = a * cos(q) + b * sin(q)
        line.append(p + ray * (r * (1 + 0.035 * sin(3 * q))))
        wide.append((ray + lift * 0.5) * (width * sin(.pi * f)))
      }
      strip(line, wide, tint, 1)
    }
  }

  private mutating func serpentSparks(
    _ p: V, _ along: V, _ t: Float, _ count: Int, _ force: Float, _ floor: Float, _ view: V, _ tint: C
  ) {
    guard t > 0, t < 26 else { return }
    let up = V(0, 1, 0)
    let side = normalize(cross(up, along))
    for i in 0..<count {
      let k = Float(i)
      let life = 9 + 14 * abs(sin(k * 5.3))
      let s = t - 0.35 * Float(i % 4)
      guard s > 0, s < life else { continue }
      let a = k * 2.39996
      let dir = along * (0.35 + 0.75 * cos(a)) + side * sin(a) + up * (0.45 + 0.9 * abs(sin(k * 3.7)))
      let v = dir * (force * (0.045 + 0.060 * abs(cos(k * 1.9))))
      func at(_ q: Float) -> V {
        var x = p + v * (11 * (1 - exp(-q / 11))) - up * (0.0021 * q * q)
        // Skip once off the ground.
        if x.y < floor { x.y = floor + 0.35 * (floor - x.y) }
        return x
      }
      let head = at(s), tail = at(max(0, s - 2.4))
      let n = cross(head - tail, view)
      guard length_squared(n) > 1e-8 else { continue }
      let w = normalize(n) * (0.024 * (1 - 0.7 * s / life))
      strip([tail, head + (head - tail) * 0.12], [w, w], C(tint.x, tint.y, tint.z, 1.1 * (1 - smooth(s, 0.5 * life, life))), 2)
    }
  }

  private mutating func ironTail(
    _ m: Serpent, _ stage: SerpentStage, _ view: V, _ right: V, _ vertical: V
  ) {
    typealias F = Smithy.Frame
    let up = V(0, 1, 0)
    let axis = stage.axis, near = stage.near
    let t = m.t
    let base = stage.home
    let floor = V(stage.foe.x, base.y, stage.foe.z) - axis * 0.22
    let mark = stage.mark
    var forge = Smithy(view)
    let count = 11
    let fade = 1 - smooth(m.hit, 32, 36.6)
    let now = stage.spine(max(0, m.hit))

    // Outer curve of the tail. The spikes and the shoulders share it.
    func frame(_ s: SerpentStage.Spine, _ u: Float) -> F {
      let k = s.at(u)
      let flat = cross(near, k.z)
      let y = length_squared(flat) > 1e-6 ? normalize(flat) : up
      return F(o: k.p, x: normalize(cross(y, k.z)), y: y, z: k.z)
    }
    func bore(_ u: Float) -> Float { 0.172 - 0.085 * u }

    // MARK: Forge. Glowing plates tear out of the lawn and clamp on in turn.
    var clang: Float = 0
    var headLock: Float = 0
    for i in 0...count {
      let k = Float(i)
      let head = i == count
      let u = min(1, k / Float(count))
      let mount = head ? 1 : (k + 0.04) / Float(count)
      let start = 18 + 5.6 * k + (head ? 5 : 0)
      let rush = min(1, max(0, (m.hit - 0.25 * k) / 3.4))
      let trip = max(min(1, max(0, (m.age - start) / 22)), rush)
      guard trip > 0 else { continue }
      let set = trip * trip * (3 - 2 * trip)
      let since = m.age - start - 22
      let cool = trip < 1 ? 1 : exp(-max(0, since) / 15) * (1 - rush)
      let beatIt = since > 0 ? exp(-since / 5) * sin(1.1 * since) : 0
      clang = max(clang, since > 0 ? exp(-since / 5) * (1 - rush) : 0)
      if head { headLock = since }

      let give = head ? Float(5) : 6 + 0.8 * Float(count - 1 - i)
      let loose = t - give
      let size = (0.45 + 0.55 * set) * (1 + 0.20 * beatIt)
      let l: Float = 1.92 / Float(count)
      let retreat = m.hit < 0 ? 1 - smooth(m.age, 219 + 2.2 * Float(count - i), 236 + 2.2 * Float(count - i)) : 1
      let r = bore(u) * size * retreat
      let heat = max(cool * (1 - 0.15 * set), head ? smooth(t, -3, 0) * (1 - smooth(t, 2, 22)) : 0.55 * smooth(t, -1, 1) * (1 - smooth(t, 2, 12)) * u)

      if loose > 0 {
        // Whatever speed the plate had on the tail is the speed it keeps.
        let leave = m.delay + give
        let was = frame(stage.spine(leave), mount)
        let spinAxis = normalize(near + axis * (0.7 * sin(k * 2.6)) + up * (0.5 * cos(k * 4.1)))
        if head {
          // The hammer head goes high, turns over and buries itself.
          let spot = V(floor.x, base.y, floor.z) - axis * 0.72 + near * 0.62
          let n = min(1, loose / 11)
          let p = was.o + (spot + up * 0.36 - was.o) * n + up * (4 * 0.62 * n * (1 - n))
          let planted = normalize(up * -1 + axis * 0.30 - near * 0.12)
          let aim = simd_quatf(from: was.z, to: planted)
          let tumble = simd_quatf(angle: -2 * .pi * (1 - n), axis: near)
          let hum = loose > 11 ? 0.16 * exp(-(loose - 11) / 4) * sin(2.1 * (loose - 11)) : 0
          let q = simd_quatf(angle: hum, axis: near) * tumble * simd_slerp(simd_quatf(angle: 0, axis: up), aim, n)
          let sink = up * (-0.62 * smooth(m.hit, 31.5, 36.8))
          forge.spade(was.turned(q, p + sink), 1, heat, 1)
          let thud = loose - 11
          if thud > 0 {
            serpentSparks(V(spot.x, base.y + 0.05, spot.z), axis, thud, 7, 0.6, base.y + 0.02, view, C(1, 0.66, 0.30, 1))
            for j in 0..<6 {
              let a = Float(j) * 1.047 + 0.3
              let ray = axis * cos(a) + near * sin(a)
              let s = min(1, thud / 9)
              let q0 = spot + ray * (0.15 + 0.14 * s) + up * (0.03 + 0.16 * s * (1 - s) * 2)
              forge.sod(q0, ray * 0.05, up * 0.035 + ray * 0.025, cross(up, ray) * 0.055, Float(j), fade)
            }
          }
        } else {
          // The lathe starts at the collar. Carry the centre into the tumble.
          let half = l * 0.5
          let centre = was.o + was.z * half
          let prev = stage.spine(leave - 1).at(mount)
          let before = prev.p + prev.z * half
          let raw = (centre - before) * 0.30 + axis * 0.012
          let speed = min(0.048, length(raw))
          let dir = length(raw) > 1e-5 ? normalize(raw) : up
          let v = dir * speed + near * (0.024 + 0.026 * sin(k * 2.2 + 0.6)) + up * (0.030 + 0.012 * cos(k * 3))
          let g: Float = 0.0112
          let rest = base.y + 0.075
          let drop = max(0.01, centre.y - rest)
          let land = (v.y + sqrt(v.y * v.y + 2 * g * drop)) / g
          let s = min(loose, land)
          let after = max(0, loose - land)
          var p = centre + v * s
          p.y = centre.y + v.y * s - 0.5 * g * s * s
          if after > 0 {
            p += V(v.x, 0, v.z) * (3.5 * (1 - exp(-after / 3.5)))
            p.y = rest + 0.13 * arc4(after / 7)
          }
          let q = simd_quatf(angle: 0.30 * (s + 3 * (1 - exp(-after / 4))) * (i % 2 == 0 ? 1 : -1), axis: spinAxis)
          let f = was.turned(q, p - q.act(was.z) * half)
          forge.plate(f, r * (0.4 + 0.6 * fade), l * (0.4 + 0.6 * fade), 0.5 * heat, smooth(fade, 0, 0.35))
          if after > 0 { serpentSparks(V(p.x, base.y + 0.04, p.z), axis, after, 3, 0.45, base.y + 0.02, view, C(1, 0.72, 0.38, 1)) }
        }
        continue
      }

      var f = frame(now, mount)
      if trip < 1, m.hit < 0 || rush < 1 {
        let a = k * 2.39996 + 0.6
        let ray = near * (0.55 + 0.40 * sin(a)) - axis * (0.45 * cos(a) + 0.15)
        let from = base + ray + up * 0.02
        let rise = 4 * trip * (1 - trip)
        let p = from + (f.o - from) * set + up * (0.46 * rise)
        let q = simd_quatf(angle: (1 - set) * (4.4 + sin(k)), axis: normalize(near + up * sin(k * 3)))
        f = f.turned(q, p)
        // The hole it came from throws a little earth.
        if m.hit < 0 {
          let e = (m.age - start) / 20
          for j in 0..<3 where e < 1 {
            let b = Float(j) * 2.1 + k
            let out = V(cos(b), 0, sin(b))
            let q0 = from + out * (0.05 + 0.22 * e) + up * (0.40 * e * (1 - e) * 2)
            forge.sod(q0, out * 0.034, up * 0.028, cross(up, out) * 0.038, b, 1 - smooth(e, 0.7, 1))
          }
          sculptPuff(from + up * 0.10, right, vertical, 0.10 + 0.18 * e, V(0.36, 0.27, 0.17), 0.42 * arc4(e), k)
        }
      } else if since > 0, since < 12, m.hit < 0 {
        serpentSparks(f.o, -f.z, since, head ? 14 : 5, head ? 0.95 : 0.55, base.y + 0.02, view, C(1, 0.62, 0.24, 1))
      }
      if head {
        forge.spade(f, size * retreat * 1.04, heat, 1)
      } else {
        forge.plate(f, r, l * (0.5 + 0.5 * size), heat, 1)
      }
    }

    // MARK: Light and ground
    let ready = smooth(m.age, 64, 112) * m.hold
    let stamp = m.clock.envelope(.announce, 17, 22, 23, 38) + m.clock.envelope(.announce, 44, 49, 50, 65)
    if t < 0 {
      illuminate(Impact(tint: C(1, 0.72, 0.36, 1)))
      bend(axis, C(base, 0.5 * stamp + 0.16 * ready), C(base - axis * 0.5, 0.5 * clang), C(floor, 0.4 * smooth(m.hit, 2, 8)))
    }
    if headLock > 0, headLock < 16, m.hit < 0 {
      let u = headLock / 16
      serpentRing(now.at(1).p, right, vertical, 0.18 + 0.75 * u, 0.07 * (1 - u), C(1, 0.74, 0.42, 1.1 * (1 - u)), u)
    }
    // A gleam runs up the finished tail while it waits.
    if m.hit < 0, ready > 0.6 {
      let g = (m.boil * 0.019).truncatingRemainder(dividingBy: 1.6)
      if g < 1 {
        let q = frame(now, g)
        let c = q.o + view * (bore(g) * 1.1) + up * 0.02
        let s = 0.16 * arc4(g) + 0.05
        strip([c - right * s, c, c + right * s], [.zero, vertical * 0.026, .zero], C(1, 0.98, 0.9, 1.1), 1)
        strip([c - vertical * s, c, c + vertical * s], [.zero, right * 0.022, .zero], C(1, 0.98, 0.9, 1.0), 1)
      }
    }
    // Wake of the hammer: three sheets of heated air off its width.
    if m.hit > 1, t < 5 {
      let power = smooth(m.hit, 1, 4) * (1 - smooth(t, 0, 5))
      for lane in -1...1 {
        var line = [V](), wide = [V]()
        for j in 0...18 {
          let f = Float(j) / 18
          let h = min(m.hit, m.delay) - 6.5 * (1 - f)
          let q = frame(stage.spine(max(0, h)), 1)
          line.append(q.o + q.z * 0.22 + q.x * (0.19 * Float(lane)) + q.y * 0.04)
          wide.append(q.x * ((lane == 0 ? 0.16 : 0.075) * f))
        }
        strip(line, wide, lane == 0 ? C(1, 0.42, 0.12, 0.85 * power) : C(0.75, 0.88, 1, 0.8 * power), 1)
      }
    }
    if t >= 0 {
      illuminate(Impact(source: C(mark, t + 1), impulse: C(normalize(axis * 0.25 - up), 1.35), tint: C(1, 0.68, 0.34, 1)))
      let run = smooth(t, 0, 16)
      let wave = 1 - smooth(t, 6, 22)
      let land = m.arc(m.hit, m.delay + 16, 36)
      bend(axis, C(floor + axis * (0.95 * run) + near * (0.5 * run), wave), C(floor - axis * (0.7 * run) + near * (0.6 * run), wave), C(base, 0.6 * land))

      // The lawn splits away from the blow and lifts in plates of its own.
      let open = smooth(t, 0, 3) * fade
      for i in 0..<7 {
        let k = Float(i)
        let a = k * 0.8976 + 0.35 + 0.16 * sin(k * 4)
        let ray = axis * cos(a) + near * sin(a)
        let cross0 = cross(up, ray)
        let reach = (0.78 + 0.34 * sin(k * 2.7)) * smooth(t, 0, 5)
        var prev = floor + ray * 0.10 + up * 0.028
        var w0: Float = 0.055 * open
        for j in 1...5 {
          let f = Float(j) / 5
          let bent = floor + ray * (0.10 + reach * f) + cross0 * (0.085 * sin(k * 3 + Float(j) * 2.3)) + up * 0.028
          let w1 = 0.055 * open * (1 - f)
          let glow = (1 - smooth(t, 2, 15)) * (1 - f)
          let soil = C(V(0.030, 0.014, 0.008) + V(0.85, 0.20, 0.01) * glow, open)
          quad(prev - cross0 * w0, prev + cross0 * w0, bent + cross0 * w1, bent - cross0 * w1, soil, soil)
          prev = bent
          w0 = w1
        }
      }
      let heave = smooth(t, 0, 4) * (1 - 0.55 * smooth(t, 6, 15)) * (1 - smooth(m.hit, 29, 36))
      for i in 0..<13 {
        let k = Float(i)
        let a = k * 0.4833 + 0.1 * sin(k * 5)
        let ray = axis * cos(a) + near * sin(a)
        let tilt = (0.75 + 0.2 * sin(k * 3.3)) * heave
        let out = ray * cos(tilt) + up * sin(tilt)
        let top = up * cos(tilt) - ray * sin(tilt)
        let wide = 0.105 + 0.028 * sin(k * 2.1)
        let p = floor + ray * (0.50 + 0.10 * sin(k * 4.4)) + up * (-0.055 + 0.125 * heave)
        forge.sod(p, out * 0.12, top * 0.042, cross(up, ray) * wide, k, smooth(heave, 0.02, 0.2))
      }
      for i in 0..<16 {
        let k = Float(i)
        let s = t - 0.3 * Float(i % 5)
        let a = k * 2.39996
        let ray = axis * cos(a) + near * sin(a)
        let vy = 0.085 + 0.055 * abs(sin(k * 3.1)), g: Float = 0.0098
        let end = 2 * vy / g
        guard s > 0 else { continue }
        let q = min(s, end)
        let y = max(0, vy * q - 0.5 * g * q * q)
        let p = floor + ray * (0.22 + (0.020 + 0.018 * abs(cos(k * 2))) * q) + up * (0.03 + y)
        let spin = simd_quatf(angle: q * (0.24 + 0.1 * sin(k)), axis: normalize(cross(up, ray) + up * 0.4))
        let z = 0.036 + 0.020 * abs(sin(k * 7))
        forge.sod(p, spin.act(ray) * z, spin.act(up) * (z * 0.7), spin.act(cross(up, ray)) * z, k, fade)
      }
      for i in 0..<12 {
        let k = Float(i)
        let a = k * 0.5236
        let ray = axis * cos(a) + near * sin(a)
        let u = min(1, max(0, (t - 0.12 * k) / (18 + 3 * sin(k * 3))))
        let p = floor + ray * (0.28 + 0.75 * u * (2 - u)) + up * (0.09 + 0.20 * u)
        sculptPuff(p, right, vertical, 0.13 + 0.25 * u, V(0.42, 0.33, 0.22), 0.50 * arc4(min(1, 0.12 + u)) * (1 - u), k + 2 * u)
      }
      let ring = min(1, t / 12)
      if ring < 1 {
        let grow = ring * (2 - ring)
        serpentRing(floor + up * 0.10, axis, near, 0.30 + 1.45 * grow, 0.15 * (1 - ring), C(1, 0.76, 0.44, 1.1 * (1 - ring)), 0.4)
        serpentRing(mark, right, vertical, 0.14 + 0.90 * grow, 0.085 * (1 - ring), C(0.80, 0.91, 1, 1.2 * (1 - ring)), 1.2)
      }
      let flash = (1 - smooth(t, 1, 6))
      if flash > 0 {
        for j in 0..<8 {
          let a = Float(j) * 0.7854 + 0.2
          let ray = right * cos(a) + vertical * sin(a)
          let w = cross(view, ray) * (0.045 * flash)
          let c = mark + view * 0.16
          let far = (j % 2 == 0 ? 0.78 : 0.42) * (0.5 + 0.5 * smooth(t, 0, 2))
          strip([c, c + ray * (far * 0.35), c + ray * far], [.zero, w, .zero], C(1, 0.80, 0.52, 1.2 * flash), 1)
        }
      }
      serpentSparks(mark, axis, t + 0.5, 34, 1.5, base.y + 0.03, view, C(1, 0.56, 0.18, 1))
    }
    forge.finish(&self)
  }

  private func arc4(_ x: Float) -> Float {
    let u = min(1, max(0, x))
    return 4 * u * (1 - u)
  }

  private mutating func poisonTail(
    _ m: Serpent, _ stage: SerpentStage, _ view: V, _ right: V, _ vertical: V
  ) {
    let up = V(0, 1, 0)
    let axis = stage.axis, near = stage.near
    let t = m.t
    let base = stage.home
    let mark = stage.mark
    let floor = V(stage.foe.x, base.y, stage.foe.z)
    let fade = 1 - smooth(m.hit, 31, 36.6)
    var goo = Smithy(view)
    let now = stage.spine(max(0, m.hit))
    let cut = smooth(m.hit, 0, 4)
    let open = max(smooth(m.age, 78, 104) * m.hold, smooth(m.hit, 0, 4)) * (1 - smooth(t, 9, 19))
    let body = max(smooth(m.age, 16, 60) * m.hold, smooth(m.hit, 0, 3)) * (1 - smooth(t, 12, 23))

    // The hook hangs like a scythe, then rolls flat to lead the sweep.
    func blade(_ s: SerpentStage.Spine, _ c: Float) -> (o: V, z: V, e: V) {
      let k = s.at(1)
      let swept = cross(k.z, up)
      let flat = length_squared(swept) > 1e-5 ? normalize(swept) : axis
      let hang = -up * 0.8 + axis * 0.45
      // Turning toward the far side: ahead of the tail, seen from above.
      let e = hang + (flat * -m.side - hang) * c
      let q = e - k.z * dot(e, k.z)
      return (k.p, k.z, length_squared(q) > 1e-5 ? normalize(q) : flat)
    }

    let pulse = 0.5 + 0.5 * sin(m.boil * 0.15)
    if body > 0.01 {
      goo.hide(now, { u in
        // The belly stays under the coil and inside the rising neck.
        let k = now.at(u)
        return -up * (1 - 0.9 * abs(k.z.y)) + axis * (0.9 * abs(k.z.y)) * (1 - cut)
      }) { u in
        let gland = 0.22 * exp(-powf((u - (m.boil * 0.016).truncatingRemainder(dividingBy: 1.4)) / 0.07, 2))
        return body * (0.128 - 0.074 * smooth(u, 0.08, 1)) * (1 + gland * (1 - cut)) * sqrt(smooth(u, -0.004, 0.09))
      }
    }
    let b = blade(now, cut)
    let gleam = m.hit < 0 ? (m.boil * 0.02).truncatingRemainder(dividingBy: 2.2) : m.swing * 1.2
    goo.fang(b.o, b.z, b.e, 0.80 * open, open > 0.8 ? gleam : -9)

    // MARK: Wait. Venom gathers on the hook and eats into the lawn below.
    if m.hit < 0 || t < 0 {
      let still = stage.spine(0, still: true)
      let under = blade(still, 0)
      let spot = under.o + under.z * 0.5
      let pond = V(spot.x, base.y + 0.012, spot.z)
      let wet = smooth(m.age, 104, 168) * m.hold * (1 - smooth(m.hit, 4, m.delay))
      goo.pool(pond, axis, near, 0.30 * wet, m.boil * 0.06, smooth(wet, 0, 0.15))
      let tip = b.o + b.z * (0.60 * open) + b.e * (0.12 * open)
      if open > 0.7, m.hit < 0 {
        for i in 0..<3 {
          let period: Float = 34
          let x = (m.boil - 100 + Float(i) * period / 3) / period
          let u = x - floorf(x)
          let live = m.age > 104 + Float(i) * 8 ? Float(1) : 0
          let from = tip - b.z * (0.17 * Float(i)) + b.e * (0.02 * Float(i))
          if u < 0.5 {
            goo.drop(from - up * (0.035 * u), -up, 0.056 * smooth(u, 0, 0.45) * live, 1.15)
          } else {
            let s = (u - 0.5) * period
            let y = from.y - 0.018 - 0.5 * 0.011 * s * s
            if y > base.y + 0.05 {
              goo.drop(V(from.x, y, from.z), -up, 0.050 * live, 1.2 + 0.09 * s)
            } else {
              let since = s - sqrt(2 * max(0.01, from.y - base.y) / 0.011)
              for j in 0..<5 where since < 7 {
                let a = Float(j) * 1.257 + Float(i)
                let ray = axis * cos(a) + near * sin(a)
                let q = since / 7
                goo.drop(V(from.x, base.y + 0.05, from.z) + ray * (0.16 * q) + up * (0.22 * q * (1 - q) * 2), ray + up * (1 - 2 * q), 0.020 * live * (1 - q), 1.4)
              }
              sculptPuff(V(from.x, base.y + 0.12 + 0.02 * since, from.z), right, vertical, 0.09 + 0.012 * max(0, since), V(0.36, 0.16, 0.44), 0.40 * live * max(0, 1 - since / 11), Float(i) + since * 0.1)
            }
          }
        }
      }
      for i in 0..<5 where wet > 0.3 {
        let k = Float(i)
        let x = m.boil / 47 + k * 0.37
        let u = x - floorf(x)
        let c = pond + (axis * cos(k * 2.4) + near * sin(k * 2.4)) * (0.17 * wet)
        serpentBubble(c + up * (0.05 + 0.34 * u * u), right, vertical, 0.052 * smooth(u, 0, 0.25) * wet, u > 0.86 ? (u - 0.86) / 0.14 : 0)
      }
      illuminate(Impact(tint: C(0.42, 0.09, 0.55, 1)))
      let slither = smooth(m.age, 18, 50) * m.hold
      bend(axis, C(now.at(0.42).p, 0.42 * slither * (0.7 + 0.3 * pulse)), C(pond, 0.34 * wet), C(floor, 0.5 * smooth(m.hit, 2, 8)))
    }

    // MARK: Cut. The sheet leaves the edge, hangs for a breath, then tears
    // into strings and falls. Each column keeps the time it was thrown.
    let first = m.delay - 3.2, end = m.delay + 4.6
    if m.hit > first, m.hit < 35 {
      // Walk the path of the hook, then space the columns evenly along it.
      // The tip covers half the lane in two ticks.
      let marks = 44
      let top = min(1, (m.hit - first) / (end - first))
      let route = (0...marks).map { blade(stage.spine(max(0, first + Float($0) / Float(marks) * top * (end - first))), 1) }
      var run = [Float(0)]
      for i in 1...marks {
        run.append(run[i - 1] + length(route[i].o + route[i].z * 0.46 - route[i - 1].o - route[i - 1].z * 0.46))
      }
      let span = max(0.001, run[marks])
      let columns = min(108, 8 + Int(span * 26))
      var last = [V](), tone = [C]()
      var from = 0
      for i in 0...columns {
        let l = Float(i) / Float(columns) * span
        while from < marks - 1, run[from + 1] < l { from += 1 }
        let f = min(1, max(0, (l - run[from]) / max(1e-5, run[from + 1] - run[from])))
        let v = (Float(from) + f) / Float(marks) * top
        let born = first + v * (end - first)
        let old = max(0, m.hit - born)
        let c0 = route[from], c1 = route[from + 1]
        let q = (o: c0.o + (c1.o - c0.o) * f, z: normalize(c0.z + (c1.z - c0.z) * f), e: normalize(c0.e + (c1.e - c0.e) * f + up * 1e-4))
        let tear = smooth(old, 5, 15)
        let string = 0.5 + 0.5 * sin(l * 9.5 + 1.4 * sin(l * 3.7))
        let swell = smooth(l, 0, 0.95) * (1 - smooth(l, span - (t < 4.6 ? 0.25 : 0.7), span + 0.02))
        let w = swell * (0.36 - 0.022 * min(old, 8)) * (1 - tear * (0.55 + 0.55 * string)) * (1 - smooth(old, 13, 23)) * fade
        let fling = normalize(V(q.z.x, 0, q.z.z) + V(0.0001, 0, 0))
        let mid = q.o + q.z * 0.46 + fling * (0.36 * (1 - exp(-old / 9)))
        let fall = 0.0042 * powf(max(0, old - 3), 2) * (0.75 + 0.5 * string)
        let sag = mid - up * min(fall, max(0, mid.y - base.y - 0.05))
        let a = max(0, w)
        let curl = up * (0.30 * a * (1 - tear))
        // The leading lip is thrown into teeth. They stretch as they fly.
        let tooth = powf(0.5 + 0.5 * sin(l * 21 + 1.7 * sin(l * 6.1)), 3)
        let rough = a * (0.95 * tooth * (0.35 + 0.65 * smooth(old, 0, 6)) - 0.10)
        let droop = up * (0.22 * a * tooth * smooth(old, 2, 9))
        let ring = [
          sag + q.z * (0.52 * a + rough) - up * (0.02 * a) - droop, sag + q.z * (0.20 * a) + curl * 0.55 + up * (0.09 * a),
          sag - q.z * (0.16 * a) + curl + up * (0.03 * a), sag - q.z * (0.48 * a) + curl * 0.35,
        ]
        let normals = [q.z * 0.9 + up * 0.35, up + q.z * 0.25, up * 0.75 - q.z * 0.7, -q.z * 0.6 - up * 0.5]
        let vein = 0.5 + 0.5 * sin(l * 15 + 2 * sin(l * 4.3))
        let alpha = smooth(a, 0.0, 0.05) * smooth(fade, 0, 0.3)
        let row = normals.enumerated().map { j, n -> C in
          let nn = normalize(n + q.e * (0.62 * cos(l * 13 + 1.3 * Float(j)) + 0.30 * sin(l * 31 + 2 * sin(l * 5))))
          let lit = Smithy.berry + (V(0.62, 0.045, 0.36) - Smithy.berry) * (j == 0 ? 0.9 : 0.45 * smooth(vein, 0.55, 0.9))
          return C(goo.light.wet(dot(nn, view) < 0 ? -nn : nn, Smithy.ink + V(0.02, 0, 0.03), lit), alpha * [0.98, 0.90, 0.80, 0.55][j])
        }
        if i > 0 {
          for j in 0..<3 {
            goo.tile(last[j], last[j + 1], ring[j + 1], ring[j], tone[j], tone[j + 1], row[j + 1], row[j])
          }
        }
        // Heavy beads pull off the leading lip.
        if i % 7 == 3, old > 1 {
          let k = Float(i)
          let away = q.z * (0.030 + 0.016 * sin(k * 2.2)) + q.e * (0.020 * cos(k)) + up * (0.034 + 0.026 * sin(k * 3.7))
          let y = away.y * old - 0.0046 * old * old
          let p = q.o + q.z * 0.66 + V(away.x, 0, away.z) * (12 * (1 - exp(-old / 12))) + up * y
          if p.y > base.y + 0.04 {
            goo.drop(p, away - up * (0.0092 * old), (0.030 + 0.020 * abs(sin(k * 5))) * fade, 1.5)
          } else {
            goo.drop(V(p.x, base.y + 0.03, p.z), axis, 0.045 * fade, 1.0)
          }
        }
        last = ring
        tone = row
      }
    }
    // A thin keen line marks the edge itself.
    if m.hit > 2, t < 4 {
      var line = [V](), wide = [V]()
      for j in 0...18 {
        let f = Float(j) / 18
        let q = blade(stage.spine(max(0, m.hit - 4.5 * (1 - f))), 1)
        line.append(q.o + q.z * 0.60 + up * 0.03)
        wide.append((up + q.z * 0.5) * (0.075 * f))
      }
      strip(line, wide, C(1, 0.30, 0.78, 1.1 * (1 - smooth(t, 0, 4))), 1)
    }

    guard t >= 0 else {
      goo.finish(&self)
      return
    }
    let slash = normalize(-near * 0.9 + axis * 0.4)
    illuminate(Impact(source: C(mark, t + 1), impulse: C(slash, 0.82), tint: C(0.50, 0.09, 0.62, 1)))
    let run = smooth(t, 0, 14)
    bend(
      slash, C(floor + slash * (0.9 * run) + axis * 0.3, 1 - smooth(t, 5, 20)),
      C(floor + slash * (0.55 * run) - axis * 0.4, 0.85 * (1 - smooth(t, 5, 20))), C(base, 0.5 * m.arc(m.hit, 29, 36)))
    let flash = 1 - smooth(t, 1, 7)
    if flash > 0 {
      // One long glancing slit, not a round burst.
      let c = mark + view * 0.18
      let dir = normalize(right * -m.side + vertical * 0.24)
      let w = cross(view, dir)
      for (len, wide, power) in [(Float(0.95), Float(0.085), Float(1.3)), (0.55, 0.19, 0.6)] {
        let s = len * (0.55 + 0.45 * smooth(t, 0, 2))
        strip([c - dir * s, c, c + dir * s], [.zero, w * (wide * flash), .zero], C(1, 0.38, 0.86, power * flash), 1)
      }
    }
    // Splash off the flank, thrown along the cut.
    for i in 0..<24 {
      let k = Float(i)
      let s = t - 0.35 * Float(i % 4)
      guard s > 0 else { continue }
      let a = k * 2.39996
      let v = slash * (0.030 + 0.034 * abs(sin(k * 1.7))) + axis * (0.026 * cos(a)) + up * (0.050 + 0.045 * abs(cos(k * 2.9))) + near * (0.018 * sin(a))
      let g: Float = 0.0122
      let y = mark.y + v.y * s - 0.5 * g * s * s
      let p = mark + V(v.x, 0, v.z) * s
      let r = (0.026 + 0.026 * abs(sin(k * 4.3))) * fade
      if y > base.y + 0.035 {
        goo.drop(V(p.x, y, p.z), v - up * (g * s), r, 1.7)
      }
    }
    // Welts of venom cling to the hide, slide and drip.
    for i in 0..<9 {
      let k = Float(i)
      let s = t - 0.6 * k
      guard s > 0, !m.knockout || m.hit < 34 else { continue }
      let a = 1.75 - 0.36 * k + 0.2 * sin(k * 3)
      let slide = 0.014 * max(0, s - 5) * (0.7 + 0.4 * sin(k * 2.7))
      let y = 0.44 + 0.27 * sin(k * 2.3) - slide
      let p = stage.victim(V(-0.36 * sin(a), max(0.05, y), 0.33 * abs(cos(a * 0.8)) + 0.05))
      let beatIt = 1 + 0.10 * sin(0.7 * s + k)
      goo.drop(p, up, (0.050 + 0.026 * abs(sin(k * 5))) * smooth(s, 0, 2) * beatIt * fade, 1 + 2.2 * slide)
    }
    // Everything drains to one pool that simmers under the target.
    let r = m.receiver()
    let pond = floor + axis * (0.6 * r.position.y - 0.08) + near * (0.6 * r.position.x + 0.14) + up * 0.012
    let fill = smooth(t, 6, 17) * fade
    goo.pool(pond, axis, near, 0.62 * fill, m.hit * 0.22, smooth(fill, 0, 0.12))
    for i in 0..<11 {
      let k = Float(i)
      let u = (t - 8 - 1.3 * k) / 11
      guard u > 0, u < 1 else { continue }
      let a = k * 2.39996
      let c = pond + (axis * cos(a) + near * sin(a)) * (0.50 * sqrt((k + 1) / 11))
      serpentBubble(c + up * (0.06 + 0.42 * u * u), right, vertical, (0.050 + 0.045 * abs(sin(k * 3))) * smooth(u, 0, 0.4), u > 0.8 ? (u - 0.8) / 0.2 : 0)
    }
    goo.finish(&self)
    for i in 0..<9 {
      let k = Float(i)
      let u = min(1, max(0, (t - 3 - 0.9 * k) / 17))
      let a = k * 2.39996 + 0.8 * u
      let p = pond + (axis * cos(a) + near * sin(a)) * (0.30 + 0.24 * u) + up * (0.14 + 0.62 * u)
      sculptPuff(p, right, vertical, 0.13 + 0.17 * u, V(0.30, 0.10, 0.40), 0.36 * arc4(u) * fade, k + 1.7 * u)
    }
  }

  // Thin film: the shader's bubble, then a ring of shards when it gives.
  private mutating func serpentBubble(_ p: V, _ right: V, _ vertical: V, _ r: Float, _ pop: Float) {
    guard r > 0.004 else { return }
    if pop > 0 {
      for j in 0..<6 {
        let a = Float(j) * 1.0472
        let ray = right * cos(a) + vertical * sin(a)
        let w = (right * -sin(a) + vertical * cos(a)) * (0.010 * (1 - pop))
        let q = p + ray * (r * (1.05 + 0.9 * pop))
        strip([q - ray * (0.5 * r), q], [w, w], C(0.86, 0.36, 1, 0.9 * (1 - pop)), 2)
      }
      return
    }
    func corner(_ x: Float, _ y: Float) -> Vertex {
      Vertex(position: p + right * (x * r) + vertical * (y * r), color: C(0.62, 0.17, 0.86, 1), brush: C(x, y, 12, 0))
    }
    let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
    vertices.append(contentsOf: [a, b, c, c, d, a])
  }
}
