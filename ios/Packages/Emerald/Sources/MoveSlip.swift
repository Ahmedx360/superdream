import simd

// Two sucker punches. Fake Out waves one hand in the target's face and claps
// both in front of its nose. Faint Attack strolls off into its own shadow
// and comes back out of the ground behind the target.
//
// Lane coordinates for both fighters: x toward the camera sideline, y from
// the attacker's mark to the target. A strike waits on the announcement pose
// until the HP edge and `delay` ticks later lands, wherever it was stopped.
private struct Slip {
  let clap, missed, knockout: Bool
  let side, age, hit, delay: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "fake out": clap = true
    case "faint attack": clap = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    missed = beat.missed
    hit = missed ? -1 : beat.impact
    knockout = beat.knockout && !missed
    let set = clap
      ? smooth(age, 34, 78) * (1 - smooth(age, 212, 248))
      : smooth(age, 66, 142) * (1 - smooth(age, 204, 240))
    delay = (clap ? 4 : 5) + ((clap ? 4 : 5) * (1 - set)).rounded()
  }

  var t: Float { hit - delay }
  // Runs on through the strike so nothing that sways ever stops dead.
  var time: Float { age + max(0, hit) }
  // Everything still in the air is folded away before the shot ends.
  var tidy: Float { knockout ? 1 : 1 - smooth(hit, 31, 36.5) }
  var cue: MoveTimeline { MoveTimeline(age: age, hit: hit) }

  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  private func arc(_ t: Float, _ a: Float, _ b: Float) -> Float { Slip.arc(t, a, b) }

  // Field widens the footprint, banks it, then pitches it about the sole.
  private func grounded(_ p: Pose) -> Pose {
    var q = p
    let toe = 0.32 * max(0, sin(p.tilt)) + 0.22 * abs(sin(p.action.z))
    if p.lift > -0.02 { q.lift = max(p.lift, toe * (1 + 0.31 * max(0, p.action.x))) }
    return q
  }

  // MARK: Fake Out

  func clapper() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let coil = cue.envelope(.announce, 4, 22, 26, 38)
    let step = smooth(age, 28, 54) * (1 - smooth(age, 214, 256))
    let bound = arc(age, 28, 54) + arc(age, 214, 256)
    let skid = cue.envelope(.announce, 50, 57, 60, 74)
    let tease = cue.envelope(.announce, 98, 108, 113, 128)
    let cock = cue.envelope(.announce, 126, 148, 210, 232)
    let live = 1 - smooth(hit, 0, delay)
    let sway = sin(age * 0.12) * step * (1 - cock)

    let snap = smooth(hit, delay - 3, delay) * (1 - smooth(t, 7, 15))
    let jar = smooth(t, 0, 2) * (1 - smooth(t, 2, 8))
    let back = smooth(t, 9, 24)
    let hop = arc(t, 9, 24)
    let land = cue.envelope(.hit, 27, 30, 31, 37)
    let out = 1 - back
    p.position.y = (0.84 * step - 0.13 * coil + 0.16 * tease - 0.12 * cock) * out + 0.36 * snap
    p.position.x = (-0.24 * step * out) + 0.055 * sway * live
    p.tilt = (0.20 * coil - 0.14 * skid + 0.13 * tease - 0.15 * cock) * live
    p.tilt += 0.27 * snap - 0.10 * jar - 0.14 * hop + 0.10 * land
    p.yaw = (0.14 * sway - 0.20 * tease + 0.12 * cock) * live - 0.13 * hop
    p.action.x = (0.26 * coil + 0.13 * skid + 0.09 * cock) * live + 0.16 * jar + 0.20 * land
    p.action.y = (0.55 * tease + 0.30 * cock) * live + 1.0 * snap
    p.action.z = (0.06 * sway - 0.08 * tease) * live + 0.05 * hop
    p.lift = 0.21 * bound * live + 0.11 * arc(hit, 0, delay + 5) + 0.25 * hop
    return grounded(p)
  }

  // Bolt upright, hang there rigid, then remember how knees work.
  func startled() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let watch = cue.envelope(.announce, 74, 92, 214, 244) * (1 - smooth(t, -1, 1))
    let follow = sin(max(0, age - 78) * 0.21) * cue.envelope(.announce, 78, 86, 96, 106)
    let shock = smooth(t, 0, 2) * (1 - smooth(t, 3, 9))
    let air = arc(t, 0, 10)
    let stiff = smooth(t, 1, 4) * (1 - smooth(t, 19, 24))
    let wilt = smooth(t, 20, 24) * (1 - smooth(t, 24, 28))
    let home = knockout ? 0 : smooth(hit, 26, 36)
    let u = min(1, max(0, t / 10))
    let quake = sin(t * 2.3) * stiff * smooth(t, 8, 11)
    p.position.y = (0.40 * u * (2 - u) + 0.05 * wilt) * (1 - home)
    p.position.x = 0.018 * quake
    p.yaw = 0.12 * watch + 0.07 * follow * (1 - smooth(t, -1, 1)) + 0.055 * quake
    p.tilt = -0.30 * air - 0.15 * stiff + 0.17 * wilt
    p.lift = 0.36 * air + 0.07 * arc(hit, 26, 36)
    p.action.x = -0.17 * stiff + 0.27 * wilt
    p.action.y = 0.6 * shock
    p.action.z = 0.032 * quake
    p.flash = 0.44 * shock
    return grounded(p)
  }

  // MARK: Faint Attack

  // Where the shadow is on its way round the target. Bows out toward the
  // camera so the pair of eyes is never hidden by the target itself.
  func trail(_ u: Float) -> V2 {
    let a = V2(-0.10, 0.34)
    let b = V2(2.15, 1.75)
    let c = V2(0.10, 3.42)
    let v = 1 - u
    var p = a * (v * v) + b * (2 * u * v) + c * (u * u)
    p.x += 0.11 * sin(u * 15) * sin(.pi * u)
    return p
  }
  var rush: Float { smooth(hit, 0, delay - 2) }
  var crawl: Float {
    let u = smooth(age, 80, 134) * (1 - smooth(age, 208, 238))
    return u + (1 - u) * rush
  }
  var sunk: Float {
    let s = smooth(age, 50, 78) * (1 - smooth(age, 238, 258))
    return s + (1 - s) * smooth(hit, 0, 3)
  }
  var loom: Float {
    let s = smooth(age, 134, 166) * (1 - smooth(age, 202, 218))
    return s + (1 - s) * rush
  }

  func stalker() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // The innocent look: turn away and amble a couple of steps.
    let look = smooth(age, 6, 26) * (1 - smooth(age, 44, 62)) * (1 - smooth(hit, 0, 3))
    let stroll = smooth(age, 12, 48) * (1 - smooth(age, 240, 262))
    let gait = abs(sin((age - 12) * 0.175)) * cue.envelope(.announce, 12, 18, 42, 50)
    if missed {
      // BattleBeat adds the stumble. Never leave the user underground.
      let dart = smooth(age, 50, 86)
      p.position = V2(-0.10 * stroll, 0.34 * stroll + 1.15 * dart)
      p.yaw = 0.62 * look
      p.tilt = 0.24 * dart
      p.lift = 0.07 * gait + 0.24 * arc(age, 50, 86)
      p.action.y = dart
      return grounded(p)
    }
    let start = V2(-0.10, 0.34) * stroll
    let sink = sunk
    // The body is out of sight here, but the lens still follows it. Park it
    // short of the target so both the target and the hood stay in frame.
    let along = start + (V2(0.45, 2.30) - start) * crawl
    p.position = start + (along - start) * smooth(sink, 0.9, 1)
    p.yaw = 0.62 * look + 0.9 * sink
    p.tilt = -0.05 * look + 0.10 * sink
    p.lift = 0.07 * gait * (1 - sink) - 1.15 * sink
    p.action.x = -0.14 * arc(sink, 0, 1)
    p.scale = 1 - smooth(sink, 0.86, 1)
    guard t > -3 else { return p.scale < 1 || sink > 0 ? p : grounded(p) }

    // Out of the hood already swinging, past the near shoulder, and a long
    // skid home with its back to the target. Hold that. Then turn around.
    let rise = smooth(t, -2, 0)
    let dash = min(1, max(0, t / 13))
    let run = dash * (2 - dash)
    let still = smooth(t, 10, 13) * (1 - smooth(hit, 24, 27))
    // Home on the hit clock, so a late arrival still makes it back.
    let turn = smooth(hit, 25, 35)
    let hop = arc(hit, 25, 35)
    let land = smooth(hit, 32, 34) * (1 - smooth(hit, 34, 37))
    p = Pose(position: .zero, yaw: 0)
    p.position.y = (3.42 - 0.30 * rise - 2.60 * run) * (1 - turn)
    p.position.x = (0.10 + 0.80 * arc(run, 0, 1)) * (1 - turn)
    p.scale = rise
    p.yaw = .pi * (1 - turn) - 0.34 * arc(t, -3, 8) + 0.16 * still
    p.tilt = 0.34 * arc(t, -3, 10) + 0.17 * still - 0.10 * hop + 0.08 * land
    p.lift = -0.55 * (1 - rise) + 0.46 * arc(t, -5, 7) + 0.27 * hop
    p.action.x = 0.17 * still + 0.17 * land
    p.action.y = smooth(t, -3, 0) * (1 - smooth(t, 8, 18))
    p.action.z = -0.20 * arc(t, -1, 9)
    return t > 0 ? grounded(p) : p
  }

  func ambushed() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // Unwind the searching glance over the delay so the claws pin it facing forward.
    let puzzled = cue.envelope(.announce, 72, 92, 206, 240) * (1 - smooth(hit, 0, delay))
    let peer = sin((age - 72) * 0.055)
    // Pinned upright on the claws for three ticks, then pitched forward.
    let pin = smooth(t, 0, 1.5) * (1 - smooth(t, 3, 6))
    let flight = min(1, max(0, (t - 3) / 11))
    let air = 4 * flight * (1 - flight)
    let spun = smooth(t, 2, 9) * (1 - smooth(t, 17, 27))
    let crash = smooth(t, 13, 15) * (1 - smooth(t, 17, 22))
    let bounce = arc(t, 15, 21)
    let home = knockout ? 0 : smooth(hit, 26, 36)
    let throwOut = 0.62 * flight * (2 - flight) + 0.10 * smooth(t, 14, 20)
    p.position.y = 0.07 * pin - throwOut * (1 - home)
    p.position.x = -0.16 * flight * (1 - home)
    p.yaw = 0.24 * peer * puzzled - 0.72 * spun
    p.tilt = -0.17 * pin + 0.46 * air + 0.20 * crash - 0.07 * bounce
    p.lift = 0.08 * pin + 0.27 * air + 0.09 * bounce + 0.08 * arc(hit, 26, 36)
    p.action.x = -0.13 * pin + 0.28 * crash
    p.action.y = 0.6 * air
    p.action.z = 0.20 * air - 0.07 * bounce
    p.flash = 0.46 * smooth(t, 0, 1.5) * (1 - smooth(t, 4, 11))
    return grounded(p)
  }

  func cast() -> Pose { clap ? clapper() : stalker() }
  func receive() -> Pose { clap ? startled() : ambushed() }
}

extension BattleBeat {
  func poseSlip(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Slip(self) else { return false }
    if missed && !casting { return true }  // BattleBeat.apply owns the dodge.
    let m = casting ? f.cast() : f.receive()
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    p.position += lane * m.position.y + near * m.position.x
    p.lift += m.lift
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    p.scale *= m.scale
    if !casting && f.knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

// MARK: - Solids

// Ink tests the fighters' depth but writes none of its own, so overlapping
// opaque pieces are collected, culled and painted from the back.
private struct SlipSolid {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  let view: V
  let sun = normalize(V(0.36, 0.84, 0.12))
  private var faces = [(depth: Float, a: Vertex, b: Vertex, c: Vertex)]()

  init(_ view: V) { self.view = view }

  // Warm key, cool bounce, and a rim where the surface turns away.
  func light(_ n: V, _ dye: V, rim: V = .zero, gloss: Float = 0) -> C {
    let key = max(0, dot(n, sun) * 0.62 + 0.38)
    let edge = 1 - max(0, dot(n, view))
    let shine = powf(max(0, dot(n, normalize(sun + view))), 26) * gloss
    let c = dye * (0.40 + 0.66 * key) + rim * (edge * edge) + V(repeating: shine)
    return C(simd_clamp(c, .zero, V(repeating: 1)), 1)
  }

  mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex) {
    let mid = (a.position + b.position + c.position) / 3
    faces.append((dot(mid, view), a, b, c))
  }

  // Skin closed cross-sections. Normals come from the finished grid, so a
  // section can bend, flare and wrinkle without describing its own slope.
  mutating func skin(_ rows: [[V]], _ paint: (Float, Float, V) -> C) {
    guard rows.count > 2, let sides = rows.first?.count else { return }
    let mids = rows.map { $0.reduce(V.zero, +) / Float(sides) }
    var last = [(Vertex, V)]()
    for i in rows.indices {
      let lo = max(0, i - 1)
      let hi = min(rows.count - 1, i + 1)
      let spine = mids[hi] - mids[lo]
      var row = [(Vertex, V)]()
      row.reserveCapacity(sides)
      for j in 0..<sides {
        let across = rows[i][(j + 1) % sides] - rows[i][(j + sides - 1) % sides]
        var n = cross(across, rows[hi][j] - rows[lo][j])
        if length_squared(n) < 1e-12 { n = i * 2 < rows.count ? -spine : spine }
        n = length_squared(n) < 1e-14 ? view : normalize(n)
        if dot(n, rows[i][j] - mids[i]) < 0 { n = -n }
        let c = paint(Float(i) / Float(rows.count - 1), Float(j) / Float(sides), n)
        row.append((Vertex(position: rows[i][j], color: c), n))
      }
      if i > 0 {
        for j in 0..<sides {
          let k = (j + 1) % sides
          guard dot(last[j].1 + last[k].1 + row[j].1 + row[k].1, view) > -0.7 else { continue }
          face(last[j].0, last[k].0, row[k].0)
          face(last[j].0, row[k].0, row[j].0)
        }
      }
      last = row
    }
  }

  // Sweep an ellipse down a spine. `across` fixes the wide axis.
  mutating func tube(
    _ count: Int, _ sides: Int, _ across: V, _ section: (Float) -> (V, Float, Float),
    _ paint: (Float, Float, V) -> C
  ) {
    let line = (0...count).map { section(Float($0) / Float(count)) }
    var x = across
    var rows = [[V]]()
    for i in 0...count {
      let chord = line[min(count, i + 1)].0 - line[max(0, i - 1)].0
      guard length_squared(chord) > 1e-12 else { return }
      let z = normalize(chord)
      if abs(dot(x, z)) > 0.99 * length(x) { x = abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0) }
      let y = normalize(cross(z, x))
      x = cross(y, z)
      let (p, wide, thick) = line[i]
      rows.append((0..<sides).map { j in
        let a = Float(j) / Float(sides) * 2 * .pi
        return p + x * (cos(a) * wide) + y * (sin(a) * thick)
      })
    }
    skin(rows, paint)
  }

  // A hard-edged double point: `waist` 0 is the tail, 1 the tip.
  mutating func shard(
    _ tail: V, _ tip: V, _ wide: V, _ thick: V, waist: Float = 0.35, _ dye: V, _ hot: V,
    fade: Float = 1
  ) {
    let mid = tail + (tip - tail) * waist
    let ring = [mid + wide, mid + thick, mid - wide, mid - thick]
    for i in 0..<4 {
      let a = ring[i]
      let b = ring[(i + 1) % 4]
      for (end, point) in [(tail, false), (tip, true)] {
        var n = cross(b - a, end - a)
        guard length_squared(n) > 1e-14 else { continue }
        n = normalize(n)
        if dot(n, a - mid + b - mid) < 0 { n = -n }
        guard dot(n, view) > -0.08 else { continue }
        var body = light(n, dye, gloss: 0.5)
        var far = light(n, point ? hot : dye, gloss: 0.5)
        body.w = fade
        far.w = fade
        face(
          Vertex(position: a, color: body), Vertex(position: b, color: body),
          Vertex(position: end, color: far))
      }
    }
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
  }
}

private func turned(_ v: SIMD3<Float>, _ angle: Float, _ axis: SIMD3<Float>) -> SIMD3<Float> {
  simd_quatf(angle: angle, axis: axis).act(v)
}
private func mixed(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
  a + (b - a) * t
}

extension BattleInk {
  mutating func drawSlip(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Slip(beat) else { return false }
    guard !beat.missed, f.hit < (f.knockout ? 62 : 37) else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * f.side
    // Undo the two poses to get back to the painted marks on the turf.
    let p = f.cast()
    let base = root - near * p.position.x - axis * p.position.y - up * p.lift
    let q = f.receive()
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + q.yaw * f.side
    let facing = V(sin(yaw), 0, cos(yaw))
    var mark = target - up * (0.52 * cos(q.tilt)) - facing * (0.52 * sin(q.tilt))
    mark -= near * q.position.x + axis * q.position.y
    mark.y = base.y
    var solid = SlipSolid(view)
    if f.clap {
      fakeOut(f, base, mark, axis, near, &solid)
    } else {
      faintAttack(f, base, mark, axis, near, &solid)
    }
    solid.paint(&self)
    return true
  }

  // Cut grass thrown off a braking foot, folded down the middle.
  private mutating func slipTurf(
    _ origin: V, _ direction: V, _ t: Float, _ force: Float, _ solid: inout SlipSolid
  ) {
    guard t > 0, t < 16 else { return }
    let up = V(0, 1, 0)
    for i in 0..<11 {
      let k = Float(i)
      let u = t / (11 + 5 * abs(sin(k * 3.9)))
      guard u < 1 else { continue }
      let ray = turned(direction, 1.3 * sin(k * 2.3), up)
      let rise = 4 * u * (1 - u) * force * (0.14 + 0.22 * abs(cos(k * 4.2)))
      let p = V(origin.x, origin.y + 0.03, origin.z) + ray * (0.14 + u * force * 0.8) + up * rise
      let spin = k + u * 9
      let long = (ray * cos(spin) + up * sin(spin)) * (0.085 * sin(.pi * u))
      let wide = cross(ray, up) * (0.026 * sin(.pi * u))
      solid.shard(
        p - long, p + long, wide, cross(long, wide) * 3, waist: 0.4,
        V(0.24, 0.42, 0.05), V(0.78, 0.92, 0.20))
    }
  }
}

// MARK: - Fake Out

extension BattleInk {
  private struct Glove {
    var palm: V
    var reach, inward: V  // finger direction and palm normal
    var size: Float
    var splay, curl, ripple: Float
  }

  private func glove(_ f: Slip, _ s: Float, _ base: V, _ nose: V, _ axis: V, _ near: V) -> Glove {
    let up = V(0, 1, 0)
    let lag: Float = s > 0 ? 0 : 7
    let cue = f.cue
    let grown = smooth(f.age, 34 + lag, 58 + lag) * (1 - smooth(f.age, 214, 246))
    let out = smooth(f.age, 38 + lag, 76 + lag)
    let cock = cue.envelope(.announce, 126, 150, 208, 226)
    // The near hand does all the talking. It wiggles, then darts at the
    // face and pulls up a hand's width short.
    let chat = s > 0 ? cue.envelope(.announce, 72, 82, 96, 104) : 0
    let feint = s > 0 ? cue.envelope(.announce, 100, 108, 113, 126) : 0
    let bob = sin(f.time * 0.11 + s)
    let flank = base + axis * 1.02 + near * (0.34 * s) + up * 0.42
    var rest = nose - axis * (0.30 + 0.10 * cock) + near * (s * (0.86 + 0.26 * cock))
    rest += up * (0.10 + 0.04 * bob + 0.09 * cock) + near * (0.012 * cock * sin(f.time * 1.9))
    var palm = mixed(flank, rest, out)
    palm += up * (0.30 * Slip.arc(out, 0, 1))
    palm = mixed(palm, nose - axis * 0.16 + near * 0.34 + up * 0.04, feint)

    let u = min(1, max(0, f.hit / f.delay))
    let shut = u * u * u
    palm = mixed(palm, nose + near * (0.078 * s), shut)
    let pressed = smooth(f.t, 0, 1) * (1 - smooth(f.t, 4, 7))
    palm += axis * (0.012 * sin(f.t * 3.1) * pressed)
    // Spring open again, fingers spread, right where it can see them.
    let gotcha = smooth(f.t, 5, 11)
    palm += near * (s * 0.50 * gotcha) + up * (0.21 * gotcha) - axis * (0.24 * gotcha)
    palm += up * (0.03 * sin(f.t * 0.7) * gotcha)
    let gone = smooth(f.t, 20, 25)
    let live = max(grown, smooth(f.hit, 0, 3))

    var reach = normalize(up + axis * (0.42 - 0.62 * cock * (1 - shut) + 0.35 * feint))
    let lean = near * (s * (0.30 * (1 - shut) + 0.36 * cock * (1 - shut) + 0.36 * gotcha))
    reach = normalize(reach + lean)
    var inward = -near * s
    let show = max(0.42 * chat, 0.72 * gotcha)
    inward = inward * (1 - show) + axis * (show * 0.75) + near * (show * (s > 0 ? 0.30 : 0.62))
    inward = normalize(inward - reach * dot(inward, reach))
    let puff = 1 + 0.16 * pressed + 0.10 * Slip.arc(f.t, 16, 24)
    return Glove(
      palm: palm, reach: reach, inward: inward, size: 1.24 * live * (1 - gone) * puff,
      splay: 0.10 + 0.20 * cock * (1 - shut) + 0.30 * gotcha + 0.12 * chat - 0.08 * pressed,
      curl: 0.20 * (1 - shut) - 0.10 * gotcha + 0.12 * feint,
      ripple: max(chat, gotcha * 0.7))
  }

  private mutating func fakeOut(
    _ f: Slip, _ base: V, _ mark: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    let t = f.t
    let nose = mark - axis * 0.62 + up * 0.76
    let gold = C(1, 0.60, 0.13, 1)
    slipTurf(base + axis * 0.86, axis, f.age - 50, 0.9 * (f.hit > 9 ? 0 : 1), &solid)
    for s: Float in [-1, 1] {
      let g = glove(f, s, base, nose, axis, near)
      if g.size > 0.02 { glove(g, f, &solid) }
      // Air dragged along behind each closing hand.
      if f.hit > 0, t < 6 {
        let pull = smooth(f.hit, 0, f.delay) * (1 - smooth(t, 0, 6))
        for i in 0..<4 {
          let k = Float(i)
          let off = up * (0.27 * cos(k * 1.7 + 0.4)) + axis * (0.22 * sin(k * 1.7))
          let head = g.palm + off
          let tail = head + near * (s * (0.55 + 0.18 * sin(k * 4)) * pull) - axis * (0.10 * pull)
          strip(
            [head, mixed(head, tail, 0.5) + up * 0.03, tail], [.zero, up * 0.022, .zero],
            C(1, 0.86, 0.55, 0.9 * pull), 1)
        }
      }
    }
    guard t >= 0 else {
      illuminate(Impact(tint: gold))
      let brace = f.cue.envelope(.announce, 46, 56, 62, 78)
      bend(axis, C(base + axis * 0.95, 0.55 * brace))
      return
    }
    illuminate(
      Impact(source: C(nose, t + 1), impulse: C(normalize(axis + up * 0.12), 1.12), tint: gold))
    let wave = smooth(t, 0, 17)
    let floor = V(nose.x, base.y + 0.06, nose.z)
    bend(
      axis, C(floor + axis * (1.45 * wave), 0.95 * (1 - wave)),
      C(floor + near * (1.1 * wave), 0.7 * (1 - wave)),
      C(floor - near * (1.1 * wave), 0.7 * (1 - wave)))
    crack(t, nose + up * 0.06 + near * 0.10, axis, near, &solid)
    flakes(f, nose, axis, near, &solid)
    slipTurf(mark + axis * 0.36, axis, t - 9, 1.0, &solid)
  }

  // A padded white glove with a rolled vermilion cuff and a torn streamer.
  private func glove(_ g: Glove, _ f: Slip, _ solid: inout SlipSolid) {
    let u = g.reach
    let n = g.inward
    let w = cross(u, n)
    // Thumbs point back toward the user on either hand.
    let axisSign: Float = dot(w, V(0.8, 0, -0.6) * f.side) > 0 ? -1 : 1
    let side = w * axisSign
    let z = g.size
    let shade = solid
    let cream = V(0.90, 0.81, 0.66)
    let blush = V(0.95, 0.34, 0.17)
    func cloth(_ tip: Float) -> (Float, Float, V) -> C {
      { s, _, m in
        // The leather is stained red toward the fingertips.
        let dye = mixed(cream, blush, tip * smooth(s, 0.52, 0.9))
        return shade.light(m, dye, rim: V(0.20, 0.09, 0.02), gloss: 0.35)
      }
    }
    // Palm: narrow at the heel, broad and slightly cupped at the knuckles.
    solid.tube(9, 14, side, { s in
      let bulge = powf(max(0, 4 * s * (1 - s)), 0.42)
      let c = g.palm + u * ((s - 0.52) * 0.40 * z) - n * (0.022 * z * sin(.pi * s))
      return (c, (0.135 + 0.055 * s) * bulge * z, (0.098 - 0.026 * s) * bulge * z)
    }, cloth(0))
    for i in 0..<4 {
      let k = Float(i) - 1.5
      let long: Float = [0.25, 0.31, 0.29, 0.22][i]
      let beat = 0.34 * g.ripple * sin(f.time * 0.52 - Float(i) * 0.95)
      let fan = normalize(u + side * (k * (0.06 + g.splay * 0.62)))
      let knuckle = g.palm + (u * (0.135 - 0.014 * k * k) + side * (k * 0.090)) * z
      let curl = g.curl + max(-0.1, beat)
      solid.tube(12, 10, side, { q in
        let s = sin(q * .pi / 2)  // crowd the rings toward the round tip
        let a = curl * s * 1.7
        let p = knuckle + (fan * cos(a) + n * sin(a)) * (long * s * z)
        // Round tip, with a soft pinch at each joint.
        let end = sqrt(max(0, 1 - powf(max(0, (s - 0.80) / 0.20), 2)))
        let r = 0.054 * (1 - 0.10 * s) * (1 + 0.07 * cos(s * 12.6)) * end * z
        return (p, r, r * 0.94)
      }, cloth(1))
    }
    let ball = g.palm + (side * 0.105 - u * 0.075) * z
    let thumb = normalize(side * (0.86 + g.splay) + u * 0.62 + n * 0.24)
    solid.tube(10, 10, n, { q in
      let s = sin(q * .pi / 2)
      let end = sqrt(max(0, 1 - powf(max(0, (s - 0.76) / 0.24), 2)))
      let r = 0.063 * (1 - 0.12 * s) * end * z
      return (ball + (thumb + u * (0.35 * s)) * (0.225 * s * z), r, r)
    }, cloth(1))
    // Cuff, then a tapering tail that lags the motion.
    let wrist = g.palm - u * (0.205 * z)
    let red = V(0.93, 0.13, 0.07)
    solid.tube(6, 14, side, { s in
      let roll = sqrt(max(0, 4 * s * (1 - s)))
      return (wrist - u * ((s - 0.5) * 0.095 * z), (0.108 + 0.040 * roll) * z,
              (0.078 + 0.040 * roll) * z)
    }, { _, _, m in shade.light(m, red, rim: V(0.38, 0.10, 0.02), gloss: 0.6) })
    for sign: Float in [-1, 1] {
      let flap = sin(f.time * 0.23 + sign) * 0.05
      solid.tube(9, 6, side, { s in
        let p = wrist - u * ((0.04 + 0.34 * s) * z)
          + side * ((sign * (0.03 + 0.10 * s) + flap * s * sin(s * 4)) * z)
          + n * (0.05 * sin(s * 5 + f.time * 0.21 + sign) * s * z)
        let r = (1 - s) * (0.35 + 0.65 * smooth(s, 0, 0.3)) * z
        return (p, 0.058 * r, 0.016 * r)
      }, { s, _, m in shade.light(m, mixed(red, V(1, 0.62, 0.12), s), rim: V(0.3, 0.1, 0)) })
    }
  }

  // The clap itself: a burst of wedges in the plane where the hands met,
  // which faces the camera. They stab out, hang, and let go from the middle.
  private mutating func crack(
    _ t: Float, _ c: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    if t < 17 {
      for i in 0..<18 {
        let k = Float(i)
        let long = i.isMultiple(of: 2)
        let a = (k + 0.24 * sin(k * 5.1)) * (2 * .pi / 18) + 0.13
        let ray = normalize(axis * cos(a) + up * sin(a) + near * (0.26 + 0.24 * sin(k * 2.7)))
        let span = (long ? 1.12 : 0.70) + 0.20 * sin(k * 3.3)
        let late = 0.5 * abs(sin(k * 7))
        let push = 1 - powf(1 - min(1, max(0, (t + 0.8 - late) / 4)), 3)
        let let0 = smooth(t, 6 + late, 15 + late)
        let tip = c + ray * (0.20 + span * push + 0.16 * let0)
        let tail = c + ray * (0.15 + (span + 0.12) * let0)
        guard tip.y > 0.03, length_squared(tip - tail) > 0.0004 else { continue }
        let girth = (long ? 0.088 : 0.066) * (1 - 0.7 * let0) * push
        let wide = normalize(cross(ray, near)) * girth
        let thick = normalize(cross(ray, wide)) * (girth * 0.7)
        let dye = long ? V(1.0, 0.72, 0.16) : V(0.98, 0.22, 0.07)
        solid.shard(tail, tip, wide, thick, waist: 0.24, dye, long ? V(1, 0.98, 0.80) : V(1, 0.55, 0.16))
        let glow = (1 - let0) * (1 - smooth(t, 4, 12))
        if long, glow > 0 {
          strip(
            [c, mixed(c, tip, 0.55), tip + ray * 0.10], [.zero, wide * 1.5, .zero],
            C(1, 0.62, 0.18, 0.6 * glow), 1)
        }
      }
    }
    // Compressed air rolls outward as a chiselled hoop.
    let u = min(1, max(0, t / 17))
    guard u < 1 else { return }
    let grow = u * (2 - u)
    for lap in 0..<2 {
      let l = Float(lap)
      let radius = (0.34 + (1.16 - 0.42 * l) * grow)
      let bulk = (0.066 - 0.022 * l) * powf(1 - u, 0.8) * smooth(t, 0, 2)
      guard bulk > 0.001 else { continue }
      let shade = solid
      var rows = [[V]]()
      for i in 0...72 {
        let a = Float(i) / 72 * 2 * .pi
        let ray = axis * cos(a) + up * sin(a)
        let wobble = 1 + 0.022 * sin(a * 5 + l * 2)
        let p = c + ray * (radius * wobble) + near * ((0.13 - 0.26 * l) * grow)
        let fat = bulk * (0.62 + 0.38 * sin(a * 5 + l))
        // Pinch the hoop closed where it would pass under the turf.
        let clear = smooth(p.y, 0.03, 0.16)
        rows.append((0..<4).map { j in
          let b = Float(j) * .pi / 2
          return p + (ray * (1.7 * cos(b)) + near * sin(b)) * (fat * clear)
        })
      }
      solid.skin(rows) { _, v, n in
        shade.light(n, v < 0.2 ? V(1, 0.97, 0.82) : V(1, 0.66, 0.24), rim: V(0.2, 0.1, 0))
      }
    }
  }

  // Lacquer chips off the cuffs and fingertips, first from the clap and then
  // from the two gloves popping. They tumble, hit the grass and skip once.
  private mutating func flakes(
    _ f: Slip, _ nose: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    for i in 0..<44 {
      let k = Float(i)
      let late = i >= 22
      let s: Float = i.isMultiple(of: 2) ? 1 : -1
      let start = late ? 20.5 + 1.4 * abs(sin(k * 5)) : 1.2 * abs(sin(k * 3))
      let age = f.t - start
      guard age > 0, age < 34 else { continue }
      let from = late ? nose + near * (s * 0.56) + up * 0.22 - axis * 0.24 : nose
      let a = k * 2.39996
      let flat = axis * cos(a) + near * sin(a)
      let pace: Float = late ? 0.034 : 0.058
      let speed = pace * (0.55 + 0.8 * abs(sin(k * 4.7)))
      let lift = (late ? 0.030 : 0.046) * (0.3 + abs(cos(k * 3.1)))
      let g: Float = 0.0046
      let drop = from.y - 0.05
      let land = (lift + sqrt(lift * lift + 4 * g * drop)) / (2 * g)
      let bounce = max(0, age - land)
      let time = min(age, land)
      let height = bounce > 0 ? 0.05 + max(0, 0.022 * bounce - g * bounce * bounce)
        : from.y + lift * time - g * time * time
      let run = speed * (18 * (1 - exp(-time / 18)) + 0.3 * min(bounce, 5))
      var p = from + flat * run
      p.y = height
      let spin = k + age * (0.24 + 0.2 * abs(sin(k)))
      let long = turned(flat, spin, normalize(cross(flat, up) + up * 0.4))
      let wide = normalize(cross(long, up + flat * 0.3))
      let size = (0.040 + 0.034 * abs(sin(k * 6.1))) * smooth(age, 0, 1.5) * f.tidy
        * (1 - smooth(age, 16, 34))
      let red = i % 3 == 0
      solid.shard(
        p - long * size, p + long * (size * 1.25), wide * (size * 0.62),
        cross(long, wide) * (size * 0.20), waist: 0.42,
        red ? V(0.95, 0.17, 0.07) : V(1, 0.86, 0.60), red ? V(1, 0.55, 0.12) : V(1, 0.99, 0.90))
    }
  }
}

// MARK: - Faint Attack

private let voidDye = SIMD3<Float>(0.0075, 0.0030, 0.0165)
private let duskRim = SIMD3<Float>(0.105, 0.020, 0.185)
private let ember = SIMD3<Float>(0.92, 0.030, 0.065)

extension BattleInk {
  private mutating func faintAttack(
    _ f: Slip, _ base: V, _ mark: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    let t = f.t
    let tint = C(0.92, 0.10, 0.22, 1)
    // Map the caster's painted route onto the real distance between marks.
    let gap = max(1, dot(mark - base, axis)) / 2.6
    func stage(_ p: V2) -> V { base + near * p.x + axis * (p.y * gap) }
    let after = 1 - smooth(t, 6, 22)
    let spread = max(f.cue.envelope(.announce, 26, 54, 240, 262), smooth(f.hit, 0, 2)) * after
    let head = f.crawl > 0 ? stage(f.trail(f.crawl)) : stage(V2(-0.10, 0.34))
    let moving = 4 * f.crawl * (1 - f.crawl)
    if spread > 0.01 {
      // Stretch into an eel while it travels and settle round at both ends.
      let ahead = stage(f.trail(min(1, f.crawl + 0.02)))
      let behind = stage(f.trail(max(0, f.crawl - 0.02)))
      let way = normalize(ahead - behind + axis * 0.0001)
      let size = spread * (0.62 - 0.17 * moving + 0.10 * f.loom)
      pool(f, head, way, size, 1 + 0.75 * moving, &solid)
      if moving > 0.02 { prowler(f, moving * spread, stage, &solid) }
    }
    petals(f, stage(V2(-0.10, 0.34)), axis, near, &solid)
    let behind = mark + axis * (0.82 * gap) + near * 0.10
    if f.loom > 0.01 && t < 7 { reaper(f, behind, mark, axis, near, &solid) }

    let spot = mark + axis * 0.22 + up * 0.62
    if t < 0 {
      illuminate(Impact(tint: tint))
      bend(
        normalize(axis + near * (0.8 * (1 - 2 * f.crawl))), C(head, 0.55 * moving),
        C(behind, 0.2 * f.loom))
      return
    }
    let blow = normalize(-axis - up * 0.18 + near * 0.35)
    illuminate(Impact(source: C(spot, t + 1), impulse: C(blow, 1.18), tint: tint))
    let wave = smooth(t, 0, 15)
    let skid = smooth(t, 6, 11) * (1 - smooth(t, 13, 24))
    let track = mark - axis * (2.0 * wave) + near * (0.75 * sin(.pi * wave))
    bend(-axis, C(track + up * 0.05, 0.95 * (1 - smooth(t, 8, 17))),
         C(base + axis * 0.55 + up * 0.05, 0.6 * skid))
    rake(f, mark, axis, near, &solid)
    tatters(f, behind, mark, axis, near, &solid)
    slipTurf(stage(V2(0.22, 0.75)), -axis, t - 7, 1.25, &solid)
    slipTurf(mark - axis * 0.6, -axis, t - 13, 1.0, &solid)
  }

  // A shallow, liquid mound that sits above the grass tips.
  private func pool(
    _ f: Slip, _ c: V, _ way: V, _ size: Float, _ stretch: Float, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    let across = cross(up, way)
    let shade = solid
    var rows = [[V]]()
    for i in 0...7 {
      let s = Float(i) / 7
      let r = i == 7 ? 0 : cos(s * .pi / 2)
      rows.append((0..<40).map { j in
        let a = Float(j) / 40 * 2 * .pi
        let lobes = 0.13 * sin(a * 5 + f.time * 0.08) + 0.08 * sin(a * 8 - f.time * 0.13)
        let rim = r * size * (1 + lobes * r)
        let back = cos(a) < 0 ? stretch : 1
        let swirl = 0.012 * sin(a * 3 + s * 9 - f.time * 0.2) * r
        return c + way * (cos(a) * rim * back) + across * (sin(a) * rim)
          + up * (0.025 + (0.15 * sin(s * .pi / 2) + swirl) * min(1, size * 2))
      })
    }
    solid.skin(rows) { s, _, n in
      let edge = 1 - smooth(s, 0.05, 0.34)
      return shade.light(n, voidDye + V(0.075, 0.010, 0.13) * edge, rim: duskRim * 0.55)
    }
  }

  // Swallow the user: hooked blades fold up out of the pool, meet over its
  // head and draw down with it. The same flower opens again on the way back.
  private func petals(_ f: Slip, _ c: V, _ axis: V, _ near: V, _ solid: inout SlipSolid) {
    let up = V(0, 1, 0)
    let early = f.cue.envelope(.announce, 34, 56, 70, 86)
    let late = f.cue.envelope(.announce, 226, 240, 246, 260)
    let grow = max(early, late) * (1 - smooth(f.hit, 0, 4))
    guard grow > 0.01 else { return }
    let shade = solid
    let shut = max(smooth(f.age, 46, 68) * (1 - smooth(f.age, 120, 121)),
                   smooth(f.age, 200, 201) * (1 - smooth(f.age, 240, 258)))
    for i in 0..<9 {
      let k = Float(i)
      let a = k * (2 * .pi / 9) + f.time * 0.012
      let out = axis * cos(a) + near * sin(a)
      let tall = (1.18 + 0.24 * sin(k * 3.1)) * grow
      let wide = cross(up, out)
      solid.tube(13, 6, wide, { s in
        let bow = 0.50 + 0.17 * sin(.pi * s) - shut * 0.52 * s * s + (1 - shut) * 0.20 * s * s
        let sway = 0.05 * sin(f.time * 0.14 + k * 2 + s * 3) * s
        let p = c + out * bow + wide * (0.34 * shut * s * s + sway) + up * (0.03 + tall * s)
        let w = 0.215 * powf(max(0, 1 - s), 0.75) * (0.55 + 0.45 * smooth(s, 0, 0.35)) * grow
        return (p, w, w * 0.24)
      }, { s, v, n in
        let blade = smooth(abs(cos(v * 2 * .pi)), 0.72, 1)
        let dye = voidDye + V(0.16, 0.014, 0.21) * (blade * (0.35 + 0.65 * s))
        return shade.light(n, dye, rim: duskRim * 0.7)
      })
    }
  }

  // The tell: a swept fin and two slits of light cruising through the grass.
  private func prowler(
    _ f: Slip, _ power: Float, _ stage: (V2) -> V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    let shade = solid
    for i in 0..<4 {
      let k = Float(i)
      let u = f.crawl - 0.055 * k - 0.01
      guard u > 0.01, u < 0.99 else { continue }
      let p = stage(f.trail(u))
      let way = normalize(stage(f.trail(u + 0.01)) - stage(f.trail(u - 0.01)))
      let side = cross(up, way)
      let tall = (0.50 - 0.10 * k) * power * (1 + 0.07 * sin(f.time * 0.3 - k))
      solid.tube(9, 6, way, { s in
        let c = p - way * (0.36 * s * s * tall / 0.5) + side * (0.05 * sin(f.time * 0.3 - k) * s)
        let w = 0.17 * (1 - s) * power * (1 - 0.14 * k)
        return (c + up * (0.08 + tall * s), w, w * 0.30)
      }, { s, v, n in
        let edge = smooth(-cos(v * 2 * .pi), 0.6, 1)
        return shade.light(
          n, voidDye + V(0.20, 0.02, 0.24) * (edge * s + 0.2 * s), rim: duskRim)
      })
    }
    let u = f.crawl
    let way = normalize(stage(f.trail(min(1, u + 0.01))) - stage(f.trail(max(0, u - 0.01))))
    let front = stage(f.trail(u)) + way * 0.24 + up * 0.20
    let blink = 1 - 0.9 * Slip.arc(f.age, 104, 111)
    eyes(front, way, 0.165 * min(1, 1.7 * power), blink, &solid)
  }

  // Slanted, faceted slits. Hot in the middle, blood red at the corners.
  private func eyes(_ c: V, _ facing: V, _ size: Float, _ open: Float, _ solid: inout SlipSolid) {
    let up = V(0, 1, 0)
    let side = normalize(cross(up, facing))
    for s: Float in [-1, 1] {
      let mid = c + side * (s * size * 0.98)
      let line = side * s + up * 0.46
      let tall = normalize(up - side * (0.46 * s)) * (size * 0.36 * open)
      let deep = facing * (size * 0.30)
      let inner = mid - line * (size * 0.72)
      let outer = mid + line * (size * 0.86)
      // Unlit: both halves are painted straight in, in front of the hood.
      for edge in [tall, -tall * 0.62] {
        let red = C(ember, 1)
        let hot = C(1, 0.80, 0.56, 1)
        solid.face(
          Vertex(position: inner + deep, color: red), Vertex(position: mid + deep, color: hot),
          Vertex(position: mid + edge + deep, color: red))
        solid.face(
          Vertex(position: outer + deep, color: red), Vertex(position: mid + deep, color: hot),
          Vertex(position: mid + edge + deep, color: red))
      }
    }
  }

  // It stands up behind the target, much too tall, and spreads its hands.
  private func reaper(
    _ f: Slip, _ c: V, _ mark: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    let t = f.t
    let burst = smooth(t, -2, 6)
    let rise = f.loom * (1 - 0.35 * burst)
    let bulk = sqrt(f.loom) * (1 - burst)
    guard bulk > 0.01 else { return }
    let shade = solid
    let sway = 0.05 * sin(f.time * 0.07)
    let face = normalize(-axis * 0.62 + near * 0.86)
    let side = normalize(cross(up, face))
    let tall = 1.92 * rise
    let nod = 0.17 * f.loom + 0.06 * sin(f.time * 0.05)
    var rows = [[V]]()
    for i in 0...20 {
      let s = Float(i) / 20
      // Ragged hem, drawn-in waist, shoulders, then a cowl with a hooked tip.
      let hem = 0.66 - 0.40 * powf(smooth(s, -0.1, 0.44), 0.7)
      let cowl = 0.38 * (0.30 + 0.70 * smooth(f.loom, 0.05, 0.75)) * powf(max(0, 1 - powf(max(0, (s - 0.52) / 0.48), 2.2)), 0.6)
      let r = (s < 0.52 ? hem + (0.38 - hem) * smooth(s, 0.36, 0.52) : cowl) * bulk * (1 + burst)
      let lean = nod * s * s * 1.5 + 0.10 * smooth(s, 0.8, 1)
      let mid = c + up * (0.03 + tall * s) + face * lean + side * (sway * s * 2)
      rows.append((0..<54).map { j in
        let a = Float(j) / 54 * 2 * .pi
        // Deep pleats at the floor that die away over the shoulders.
        let pleat = cos(a * 9 + s * 2.4 + f.time * 0.03) + 0.4 * cos(a * 4 - s * 3)
        let folds = 1 + (1 - smooth(s, 0, 0.66)) * 0.17 * pleat
        let tear = i == 0 ? 0.20 * sin(a * 13 + f.time * 0.06) : 0
        // Push the front in to make the hollow of the hood.
        let hollow = smooth(cos(a), 0.55, 0.95) * Slip.arc(s, 0.56, 0.93) * 0.55
        let ring = face * cos(a) + side * (sin(a) * 1.10)
        return mid + ring * (r * folds * (1 - hollow) * (1 + tear))
      })
    }
    solid.skin(rows) { s, v, n in
      let front = smooth(cos(v * 2 * .pi), 0.45, 0.95) * Slip.arc(s, 0.56, 0.93)
      let dye = voidDye + V(0.020, 0.004, 0.036) * (1 - front) * (1 - 0.5 * s)
      return shade.light(n, dye, rim: duskRim * (1.1 * (1 - front)))
    }
    let gaze = c + up * (0.03 + tall * 0.735) + face * (0.27 * bulk + nod * 0.81)
      + side * (sway * 1.47)
    let widen = smooth(f.age, 150, 162) * (1 - smooth(f.age, 200, 212))
    let open = max(widen * (1 - 0.92 * Slip.arc(f.age, 172, 178)), smooth(f.hit, 0, f.delay - 2))
    if open > 0.02 { eyes(gaze, face, 0.17 * bulk, open, &solid) }

    // Six talons hang over the target's shoulders and flex.
    let arms = max(f.cue.envelope(.announce, 150, 176, 200, 212), smooth(f.hit, 0, f.delay - 1))
      * (1 - smooth(t, 0, 4))
    guard arms > 0.01 else { return }
    let drop = smooth(t, -2, 1)
    for s: Float in [-1, 1] {
      let shoulder = c + up * (tall * 0.56) + side * (s * 0.28)
      let hand = c + side * (0.80 * s) + face * 0.10 + up * (tall * 0.90 - 0.72 * drop)
        - axis * (0.40 * drop)
      let wrist = mixed(shoulder, hand, arms)
      solid.tube(9, 8, up, { u in
        let p = mixed(shoulder, wrist, u) + up * (0.14 * sin(.pi * u) * arms)
        let r = (0.125 - 0.055 * u) * arms
        return (p, r * 1.2, r)
      }, { _, _, n in shade.light(n, voidDye * 1.6, rim: duskRim) })
      for i in 0..<3 {
        let k = Float(i) - 1
        let flex = 0.10 * sin(f.time * 0.10 + k * 1.1 + s)
        let out = normalize(face * 0.62 + side * (k * 0.60 + s * 0.16) + up * (0.40 + flex))
        let length = (0.62 - 0.07 * abs(k)) * arms
        solid.tube(11, 6, cross(out, up), { u in
          let hook = up * (-0.62 * u * u)
          let w = 0.064 * (1 - u) * (0.7 + 0.6 * Slip.arc(u, 0, 0.7)) * arms
          return (wrist + (out * u + hook) * length, w, w * 1.25)
        }, { u, _, n in
          let hot = smooth(u, 0.45, 1)
          return shade.light(n, mixed(voidDye * 1.7, ember, hot), rim: duskRim, gloss: 0.4)
        })
      }
    }
  }

  // Three black crescents wrap the near side of the target from behind.
  // The outer lip is white-hot, and each one hangs before it breaks.
  private mutating func rake(
    _ f: Slip, _ mark: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    let t = f.t
    let shade = solid
    let lead = 1 - powf(1 - min(1, max(0, (t + 1) / 5)), 2)
    for i in 0..<3 {
      let k = Float(i)
      let off = 0.8 * k
      let head = min(1, lead * (1.10 - 0.05 * k))
      let tail = smooth(t, 6 + off, 16 + off)
      guard head - tail > 0.02 else { continue }
      let radius = 0.86 - 0.09 * abs(k - 1)
      func path(_ u: Float) -> (V, V) {
        let a = -2.05 + 3.35 * u
        // Local frame: -a is behind the target, +a in front of it.
        let ray = near * cos(a * 0.80) - axis * sin(a * 0.80)
        let high = 1.18 - 0.27 * k - 0.62 * u + 0.10 * sin(.pi * u)
        return (mark + ray * (radius * (0.86 + 0.24 * u)) + up * high, ray)
      }
      let fade = 1 - tail
      let bright = 1 - smooth(t, 5, 15)
      // A lens section with the lip on the outside of the turn.
      var rows = [[V]]()
      for j in 0...30 {
        let s = Float(j) / 30
        let u = tail + (head - tail) * s
        let (p, ray) = path(u)
        let tangent = normalize(path(u + 0.01).0 - path(u - 0.01).0)
        let lip = normalize(ray - tangent * dot(ray, tangent))
        let flat = cross(tangent, lip)
        let w = 0.17 * powf(max(0, sin(.pi * powf(s, 0.66))), 0.85) * (0.35 + 0.65 * fade)
        rows.append([
          p + lip * w, p + lip * (w * 0.52) + flat * (w * 0.17), p + flat * (w * 0.24),
          p - lip * (w * 0.55), p - flat * (w * 0.24), p + lip * (w * 0.52) - flat * (w * 0.17),
        ])
      }
      solid.skin(rows) { s, v, n in
        if v < 0.05 { return C(mixed(ember, V(1, 0.66, 0.52), bright * (0.35 + 0.65 * s)), 1) }
        let blood = v < 0.2 || v > 0.8 ? 0.30 + 0.5 * bright : 0
        return shade.light(n, mixed(voidDye, ember, blood), rim: duskRim, gloss: 0.3)
      }
      // One thin additive line along the lip while it is moving.
      if bright > 0 {
        var points = [V]()
        var widths = [V]()
        for j in 0...18 {
          let u = tail + (head - tail) * Float(j) / 18
          let (p, ray) = path(u)
          points.append(p + ray * 0.15)
          widths.append(ray * (0.040 * sin(.pi * Float(j) / 18)))
        }
        strip(points, widths, C(1, 0.10, 0.16, 0.9 * bright), 1)
      }
    }
    // Splinters where the claws bit, flung along the blow.
    let spot = mark + up * 0.66 + axis * 0.10 + near * 0.30
    for i in 0..<18 {
      let k = Float(i)
      let u = (t - 0.10 * k) / (12 + 6 * abs(sin(k * 4.1)))
      guard u > 0, u < 1 else { continue }
      let a = k * 2.39996
      let ray = normalize(
        near * (0.5 + 0.8 * cos(a)) + up * (0.35 + 0.8 * sin(a)) - axis * (0.55 + 0.5 * sin(k * 3)))
      let p = spot + ray * ((0.55 + 0.55 * abs(sin(k * 5.3))) * u * (2 - u)) - up * (0.45 * u * u)
      guard p.y > 0.05 else { continue }
      let size = (1 - u) * (0.7 + 0.5 * abs(cos(k)))
      let long = normalize(ray - up * (0.8 * u)) * (0.16 * size)
      let wide = normalize(cross(long, near + up * 0.2)) * (0.026 * size)
      solid.shard(
        p - long, p + long * 0.7, wide, normalize(cross(long, wide)) * (0.022 * size), waist: 0.6,
        i.isMultiple(of: 3) ? V(0.05, 0.008, 0.08) : ember, V(1, 0.62, 0.45))
    }
  }

  // The empty cloak comes apart. Scraps rock down like burnt paper, still
  // glowing along one torn edge.
  private func tatters(
    _ f: Slip, _ c: V, _ mark: V, _ axis: V, _ near: V, _ solid: inout SlipSolid
  ) {
    let up = V(0, 1, 0)
    for i in 0..<26 {
      let k = Float(i)
      let age = f.t + 1 - 1.6 * abs(sin(k * 2.9))
      let life = 27 + 14 * abs(sin(k * 4.3))
      guard age > 0, age < life else { continue }
      let a = k * 2.39996
      let out = near * cos(a) + axis * sin(a)
      let puff = 1 - exp(-age / 6)
      let from = c + up * (0.25 + 1.45 * abs(sin(k * 1.37))) + out * 0.22
      let rock = sin(age * 0.24 + k)
      var p = from + out * ((0.30 + 0.34 * abs(cos(k * 3))) * puff) - axis * (0.34 * puff)
      p += up * (0.20 * puff - 0.021 * age) + cross(up, out) * (0.10 * rock)
      p.y = max(mark.y + 0.06, p.y)
      let size = (0.075 + 0.060 * abs(sin(k * 5.9))) * smooth(age, 0, 2)
        * (1 - smooth(age, life * 0.55, life)) * f.tidy
      let long = turned(out, 0.9 * rock, cross(up, out)) * size
      let wide = turned(cross(up, out), 0.7 * rock + k, out) * (size * 0.72)
      let lift = normalize(cross(long, wide)) * (size * 0.12)
      solid.shard(
        p - long, p + long * 1.3, wide, lift, waist: 0.38,
        V(0.014, 0.005, 0.028), i.isMultiple(of: 2) ? ember * 0.8 : V(0.10, 0.02, 0.18))
    }
  }
}
