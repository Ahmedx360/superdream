import simd

// Brick Break raises a wall to have something worth breaking. Sky Uppercut
// lowers the clouds to have something worth punching through. Both wait,
// fully loaded, for the HP edge. Local x is cross(up, axis), z the lane.
private struct Cleave {
  let sky, missed, knockout: Bool
  let age, h, side, arrival, loaded: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "brick break": sky = false
    case "sky uppercut": sky = true
    default: return nil
    }
    age = beat.performanceAge
    side = beat.side
    missed = beat.missed
    h = missed ? -1 : beat.impact
    knockout = beat.knockout && h >= 0
    loaded = smooth(age, 62, 124) * (1 - smooth(age, 214, 250))
    arrival = 6 + (3 * (1 - loaded)).rounded()
  }

  static let wall: Float = 1.66  // masonry, tiles down the lane from the caster
  static let deck: Float = 1.98  // height of the cloud floor
  var clock: MoveTimeline { MoveTimeline(age: age, hit: h) }
  var time: Float { age + max(0, h) }
  var strike: Float { h - arrival }
  var rush: Float { smooth(h, 0, arrival) }
  var last: Float { knockout ? 62 : 37 }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Field pitches about the sole. Raise the root by what would sink.
  func support(_ p: Pose) -> Float {
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    return max(0.31 * pitch, -0.43 * pitch, 0) + 0.13 * roll
  }

  // The debris and the thrown body share one clock. It runs in full, drags
  // through the picture that matters, then hurries to the ground.
  static func drag(_ t: Float) -> Float {
    func ramp(_ a: Float, _ b: Float) -> Float {
      t <= a ? 0 : t >= b ? t - (a + b) * 0.5 : (t - a) * (t - a) / (2 * (b - a))
    }
    return max(0, t) - 0.62 * ramp(1.5, 4) + 1.05 * ramp(8, 13)
  }

  func caster() -> Pose { sky ? rise() : chop() }

  // Stamp the wall up, stalk in behind the guard, rock on the back foot.
  // The leap itself is the last thing to happen and belongs to the hit.
  private func chop() -> Pose {
    let dig = clock.envelope(.announce, 3, 21, 25, 34)
    let knee = arc(age, 24, 40)
    let stamp = clock.envelope(.announce, 37, 40, 43, 62)
    let first = arc(age, 92, 112)
    let second = arc(age, 114, 134)
    let run = clock.envelope(.announce, 92, 134, 216, 256)
    let cock = clock.envelope(.announce, 120, 146, 212, 246)
    let rock = cock * sin((time - 146) * 0.13)
    let wait = 1 - rush
    let leap = arc(h, 0, arrival + 1)
    let rear = arc(h, 0, arrival - 2)
    let drive = rush * (1 - smooth(h, 17, 31))
    let fold = smooth(strike, -2, 1) * (1 - smooth(strike, 7, 14))
    let home = arc(h, 17, 31)
    let land = clock.envelope(.hit, 29, 31, 32, 37)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (0.50 * run - 0.09 * dig - 0.05 * cock - 0.03 * rock) * wait + 0.68 * drive
    p.position.x = side * (0.05 * cock * wait - 0.10 * home)
    p.yaw = side * ((0.16 * dig - 0.30 * cock) * wait - 0.26 * rear + 0.24 * fold - 0.20 * home)
    p.tilt = (0.17 * dig - 0.12 * knee + 0.13 * stamp - 0.09 * (first + second)) * wait
    p.tilt += (-0.13 * cock + 0.03 * rock) * wait - 0.34 * rear + 0.35 * fold
    p.tilt += -0.19 * home + 0.10 * land
    p.action.x = (0.20 * dig + 0.27 * stamp + 0.15 * cock + 0.03 * rock) * wait
    p.action.x += 0.27 * fold + 0.20 * land
    p.action.y = 0.5 * (first + second) * wait + 0.9 * rear + 0.5 * fold
    p.action.z = side * (0.06 * rock * wait - 0.10 * rear)
    let air = (0.17 * knee + 0.13 * first + 0.15 * second) * wait + 0.66 * leap + 0.24 * home
    p.lift = max(support(p), air)
    return p
  }

  // Sink under the guard, slide in low, then unwind straight up.
  private func rise() -> Pose {
    let nod = clock.envelope(.announce, 4, 18, 22, 40)
    let sink = clock.envelope(.announce, 28, 74, 214, 252)
    let slide = clock.envelope(.announce, 88, 132, 214, 256)
    let brake = clock.envelope(.announce, 126, 133, 136, 154)
    let coil = clock.envelope(.announce, 120, 152, 212, 248)
    let shiver = coil * sin(time * 0.55)
    let breath = coil * sin((time - 150) * 0.11)
    let wait = 1 - smooth(h, 0, arrival - 1)
    let duck = smooth(h, 0, 3) * (1 - smooth(h, 3, arrival + 1))
    let soar = smooth(strike, -2.4, 6) * (1 - smooth(strike, 11, 23))
    let drive = rush * (1 - smooth(strike, 7, 24))
    let snap = smooth(strike, -2, 2) * (1 - smooth(strike, 8, 16))
    let land = clock.envelope(.hit, arrival + 21, arrival + 23, arrival + 24, 37)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (0.56 * slide - 0.11 * nod - 0.04 * breath) * wait + 1.56 * drive
    p.position.x = side * (0.008 * shiver * wait - 0.10 * snap)
    p.yaw = side * (0.42 * sink * wait + 0.25 * duck)
    // One full turn on the way up. A miss blends yaw by angle, so skip it.
    if !missed { p.yaw -= side * 2 * .pi * smooth(strike, 1, 21) }
    p.tilt = (0.13 * nod + 0.21 * sink - 0.15 * brake + 0.02 * breath) * wait
    p.tilt += 0.24 * duck - 0.21 * snap + 0.13 * land
    p.action.x = (0.10 * nod + 0.23 * sink + 0.05 * coil + 0.02 * breath) * wait
    p.action.x += 0.33 * duck - 0.07 * snap + 0.26 * land
    p.action.y = 0.4 * brake * wait + 0.95 * snap
    p.action.z = side * (-0.08 * coil * wait + 0.12 * snap)
    p.lift = max(support(p), 1.02 * soar + 0.05 * arc(age, 88, 124) * wait)
    return p
  }

  func receiver(_ hit: Float) -> Pose {
    let t = hit - arrival
    let brace = clock.envelope(.announce, 74, 128, 214, 252) * (1 - smooth(hit, 0, arrival))
    var p = Pose(position: .zero, yaw: 0)
    var home: Float = 0
    if sky {
      // Compressed for two ticks, then thrown clean through the deck.
      let jolt = smooth(t, 0, 1.5) * (1 - smooth(t, 1.5, 5))
      let climb = 1 - powf(1 - min(1, max(0, t - 0.5) / 9), 2.4)
      let fall = smooth(t, 11.5, 21) * smooth(t, 11.5, 21)
      let hang = climb * (1 - fall)
      let thud = smooth(t, 19.5, 21.5) * (1 - smooth(t, 22, 28))
      home = knockout ? 0 : smooth(hit, 30, 37)
      p.position = V2(0.10 * climb, -0.34 * climb) * (1 - home)
      p.lift = 1.16 * hang + 0.07 * arc(t, 23, 28)
      p.tilt = -0.17 * jolt - 0.78 * climb * (1 - smooth(t, 12, 21)) + 0.14 * thud
      p.yaw = 0.62 * climb * (1 - smooth(t, 13, 24))
      p.action.x = 0.24 * jolt - 0.08 * hang + 0.29 * thud
      p.action.z = -0.20 * hang
      p.flash = 0.46 * jolt + 0.06 * thud
    } else {
      // The wall reaches the body a moment after the hand reaches the wall.
      let u = t - 1.5
      let jolt = smooth(u, 0, 1.6) * (1 - smooth(u, 2.4, 8))
      let slide = min(1, max(0, Self.drag(u) / 12))
      let skid = slide * (2 - slide)
      let hop = arc(Self.drag(u), 0, 9)
      let second = arc(Self.drag(u), 9, 14)
      let brake = smooth(u, 13, 16) * (1 - smooth(u, 17, 22))
      home = knockout ? 0 : smooth(hit, 24, 35)
      p.position = V2(-0.09 * skid, -0.60 * skid) * (1 - home)
      p.lift = 0.25 * hop + 0.09 * second
      p.tilt = 0.10 * jolt - 0.36 * hop - 0.13 * second + 0.15 * brake
      p.yaw = -0.30 * hop + 0.13 * brake
      p.action.x = 0.23 * jolt + 0.21 * brake
      p.action.z = 0.16 * hop - 0.06 * brake
      p.flash = 0.44 * jolt
    }
    let step = arc(home, 0, 1)
    p.position.x *= side
    p.yaw = side * (p.yaw - 0.13 * step + 0.05 * sin(age * 0.09) * brace)
    p.tilt -= 0.05 * step + (sky ? 0.10 : 0.04) * brace
    p.action.x += 0.08 * brace
    p.action.z *= side
    p.lift = max(support(p), p.lift + 0.09 * step)
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseCleave(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Cleave(self) else { return false }
    if missed && !casting { return true }
    let delta = casting ? move.caster() : move.receiver(move.h)
    p.position += V2(forward.y, -forward.x) * delta.position.x + forward * delta.position.y
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.lift += delta.lift
    p.scale *= delta.scale
    p.action += delta.action
    p.flash += delta.flash
    return true
  }
}

private func grit(_ i: Float, _ salt: Float) -> Float {
  let x = sin(i * 12.9898 + salt * 78.233) * 43758.547
  return x - floorf(x)
}

// Ink reads scene depth but never writes it. Build whole solids, culled to
// the camera, and paint them far to near as pieces.
private struct Forge {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  typealias Q = simd_quatf

  private let view: V
  private let sun = normalize(V(9, 19, -10))
  private var vertices = [Vertex]()
  private var pieces = [(depth: Float, from: Int, to: Int)]()

  init(_ view: V) {
    self.view = view
    vertices.reserveCapacity(16000)
    pieces.reserveCapacity(700)
  }

  mutating func paint(_ ink: inout BattleInk) {
    pieces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + vertices.count)
    for p in pieces { ink.vertices.append(contentsOf: vertices[p.from..<p.to]) }
  }

  private mutating func piece(_ p: V, _ from: Int) {
    if vertices.count > from { pieces.append((dot(view, p), from, vertices.count)) }
  }

  // Sky from above, bounced meadow from below, one low sun behind the set.
  private func light(_ n: V) -> V {
    let key = max(0, dot(n, sun))
    let fill = V(0.43, 0.46, 0.52) + V(0.13, 0.14, 0.17) * n.y
    return fill + V(1.02, 0.93, 0.74) * key + V(0.20, 0.17, 0.12) * max(0, dot(n, view))
  }

  private mutating func quad(_ a: V, _ b: V, _ c: V, _ d: V, _ i: C, _ j: C, _ k: C, _ l: C) {
    let x = Vertex(position: a, color: i)
    let z = Vertex(position: c, color: k)
    vertices.append(contentsOf: [
      x, Vertex(position: b, color: j), z, z, Vertex(position: d, color: l), x,
    ])
  }

  struct Fired {
    var clay: V
    var heat: Float = 0  // whole body, straight off the hand
    var cut: Float = 0  // the sheared end only
    var face = 0  // -1 / 1 picks which end was sheared
    var frog = false  // the pressed hollow in the bed face
    var seed: Float = 0
  }

  // A cast brick with a worn arris on every edge. Tumbling ones show the
  // hollow in the bed, and a sheared one still glows across the break.
  mutating func brick(_ p: V, _ q: Q, _ half: V, _ f: Fired, behind: Float = 0) {
    guard min(half.x, min(half.y, half.z)) > 0.004 else { return }
    let from = vertices.count
    let ember = V(1.0, 0.30, 0.03)
    let axes = [q.act(V(1, 0, 0)), q.act(V(0, 1, 0)), q.act(V(0, 0, 1))]
    let bevel = 0.13 * min(half.x, half.y)
    for i in 0..<3 {
      for s: Float in [-1, 1] {
        let n = axes[i] * s
        guard dot(n, view) > 0.004 else { continue }
        let u = axes[(i + 1) % 3]
        let v = axes[(i + 2) % 3]
        let hu = half[(i + 1) % 3]
        let hv = half[(i + 2) % 3]
        let sheared = i == 0 && Float(f.face) == s
        let tone = light(n)
        let top = p + n * half[i]
        let rim = p + n * (half[i] - bevel)
        func shade(_ k: Int) -> C {
          let speck = 0.86 + 0.26 * grit(f.seed + Float(k) * 3.1, Float(i) * 2 + s)
          var rgb = f.clay * tone * speck
          rgb += ember * (f.heat * (0.55 + 0.5 * speck))
          if sheared {
            let glow = f.cut * (0.7 + 0.6 * grit(f.seed + Float(k), 9))
            rgb = rgb * (1 - 0.8 * f.cut) + V(1.0, 0.50, 0.11) * glow
            rgb += V(0.35, 0.42, 0.32) * max(0, f.cut - 0.55)
          }
          return C(simd_min(rgb, V(repeating: 1)), 1)
        }
        let signs: [(Float, Float)] = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        for k in 0..<4 {
          let (a, b) = signs[k]
          let (c, d) = signs[(k + 1) % 4]
          let out = u * ((a + c) * 0.5) + v * ((b + d) * 0.5)
          let edge = C(simd_min(f.clay * light(normalize(n + out)) * 1.22 + ember * f.heat, V(repeating: 1)), 1)
          quad(
            rim + u * (a * hu) + v * (b * hv), rim + u * (c * hu) + v * (d * hv),
            top + u * (c * (hu - bevel)) + v * (d * (hv - bevel)),
            top + u * (a * (hu - bevel)) + v * (b * (hv - bevel)), edge, edge, edge, edge)
        }
        let c = signs.map { top + u * ($0.0 * (hu - bevel)) + v * ($0.1 * (hv - bevel)) }
        quad(c[0], c[1], c[2], c[3], shade(0), shade(1), shade(2), shade(3))
        // Two or three darker flecks of grog keep the faces from going flat.
        if i != 1 {
          for k in 0..<3 {
            let x = (grit(f.seed + Float(k), 21 + Float(i)) * 1.5 - 0.75) * hu
            let y = (grit(f.seed + Float(k), 31 + Float(i)) * 1.3 - 0.65) * hv
            let r = bevel * (0.35 + 0.8 * grit(f.seed + Float(k), 41))
            let o = top + n * 0.0015 + u * x + v * y
            let dark = shade(k) * C(0.66, 0.62, 0.62, 1)
            quad(o - u * r, o - v * (0.6 * r), o + u * (1.3 * r), o + v * (0.5 * r), dark, dark, dark, dark)
          }
        } else if f.frog {
          let w = signs.map { top + n * 0.001 + u * ($0.0 * hu * 0.56) + v * ($0.1 * hv * 0.62) }
          let deep = shade(1) * C(0.50, 0.46, 0.46, 1)
          let far = shade(2) * C(0.80, 0.78, 0.78, 1)
          quad(w[0], w[1], w[2], w[3], deep, deep, far, far)
        }
      }
    }
    piece(p - view * behind, from)
  }

  // An octahedral splinter. Turf, mortar and clay all break into these.
  mutating func chip(_ p: V, _ q: Q, _ r: V, _ rgb: V, _ glow: V = .zero) {
    guard r.x > 0.002 else { return }
    let from = vertices.count
    let tips = [V(r.x, 0, 0), V(0, r.y, 0), V(-r.x * 0.8, 0, 0), V(0, -r.y, 0)].map { q.act($0) }
    for s: Float in [-1, 1] {
      let cap = q.act(V(0.2 * r.x, 0.15 * r.y, r.z * s))
      for i in 0..<4 {
        let a = tips[i]
        let b = tips[(i + 1) % 4]
        var n = cross(b - a, cap - a)
        if dot(n, a + b + cap) < 0 { n = -n }
        guard dot(n, view) > 0, length_squared(n) > 1e-14 else { continue }
        let c = C(simd_min(rgb * light(normalize(n)) + glow, V(repeating: 1)), 1)
        vertices.append(Vertex(position: p + a, color: c))
        vertices.append(Vertex(position: p + b, color: c))
        vertices.append(Vertex(position: p + cap, color: c))
      }
    }
    piece(p, from)
  }

  // Four hard facets along a keel, thin at both ends. Every segment sorts
  // by itself so a spiral can pass in front of and behind a body.
  struct Rib {
    var p, wing, fold: V
    var back, spine, edge: C
  }
  mutating func blade(_ steps: Int, _ at: (Float) -> Rib) {
    var a = at(0)
    for i in 1...steps {
      let b = at(Float(i) / Float(steps))
      let from = vertices.count
      let center = (a.p + b.p) * 0.5
      for s: Float in [-1, 1] {
        func face(_ o: V, _ c: V, _ d: V, _ e: V, _ x: C, _ y: C, _ z: C, _ w: C) {
          let n = cross(d - o, e - c)
          let out = (o + c + d + e) * 0.25 - center
          guard dot(n, view) * dot(n, out) > 0 else { return }
          let gloss = powf(abs(dot(normalize(n), normalize(sun + view))), 14)
          let g = C(V(0.34, 0.32, 0.26) * gloss, 0)
          quad(o, c, d, e, x + g * x.w, y + g * y.w, z + g * z.w, w + g * w.w)
        }
        face(a.p - a.wing, b.p - b.wing, b.p + b.fold * s, a.p + a.fold * s, a.back, b.back, b.spine, a.spine)
        face(a.p + a.fold * s, b.p + b.fold * s, b.p + b.wing, a.p + a.wing, a.spine, b.spine, b.edge, a.edge)
      }
      piece(center, from)
      a = b
    }
  }

  // A rounded billow, solid at the heart and melting at the silhouette.
  mutating func puff(_ p: V, _ r: V, _ seed: Float, _ lit: V, _ shade: V, _ alpha: Float, soft: Float = 0.62) {
    guard alpha > 0.01, r.x > 0.004 else { return }
    let from = vertices.count
    let columns = 12
    let rows = 7
    func point(_ i: Int, _ j: Int) -> Vertex {
      let a = Float(i % columns) * 2 * .pi / Float(columns) + seed
      let b = Float(j) * .pi / Float(rows)
      let d = V(cos(a) * sin(b), cos(b), sin(a) * sin(b))
      let lump = 1 + 0.10 * sin(3 * a + seed * 5) * sin(b) + 0.09 * cos(4 * b + 2 * a + seed)
      let n = normalize(d / r)
      let facing = dot(n, view)
      let key = max(0, dot(n, sun))
      let tone = min(1, max(0, 0.30 + 0.46 * n.y + 0.40 * key))
      let rim = key * (1 - smooth(facing, 0, 0.7)) * 0.3
      let rgb = shade + (lit - shade) * tone + V(1, 0.88, 0.62) * rim
      return Vertex(
        position: p + d * r * lump,
        color: C(simd_min(rgb, V(repeating: 1)), alpha * smooth(facing, 0.02, soft)))
    }
    var row = (0...columns).map { point($0, 0) }
    for j in 1...rows {
      let next = (0...columns).map { point($0, j) }
      for i in 0..<columns {
        let q = [row[i], row[i + 1], next[i + 1], next[i]]
        guard q.contains(where: { $0.color.w > 0 }) else { continue }
        vertices.append(contentsOf: [q[0], q[1], q[2], q[2], q[3], q[0]])
      }
      row = next
    }
    piece(p, from)
  }

  // Marks pressed into the ground always sit under everything else.
  mutating func ground(_ a: V, _ b: V, _ c: V, _ d: V, _ x: C, _ y: C) {
    let from = vertices.count
    quad(a, b, c, d, x, x, y, y)
    pieces.append((-1e6 + Float(pieces.count), from, vertices.count))
  }
}

extension BattleInk {
  mutating func drawCleave(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Cleave(beat) else { return false }
    guard !m.missed, m.h < m.last, m.h >= 0 || (m.age > 6 && m.age < 262) else { return true }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let p = m.caster()
    let base = root - axis * p.position.y - left * p.position.x - up * p.lift
    // BattleInk hands over the pitched .52 chest. Undo the reaction so the
    // wall and the column stay where they were hit as the body leaves.
    let pose = m.receiver(m.h)
    let turn = (m.side > 0 ? -0.927 : 2.215) + pose.yaw
    let neck = V(sin(turn), 0, cos(turn)) * sin(pose.tilt) + up * cos(pose.tilt)
    let chest = -axis * pose.position.y - left * pose.position.x + up * pose.lift
      + neck * (0.52 * pose.scale)
    let mark = target - chest

    var forge = Forge(view)
    if m.sky {
      uppercut(m, base, mark, axis, p, &forge)
    } else {
      brickwork(m, base, mark, axis, p, &forge)
    }
    forge.paint(&self)
    return true
  }

  // MARK: - Brick Break

  private mutating func brickwork(
    _ m: Cleave, _ base: V, _ mark: V, _ axis: V, _ pose: Pose, _ forge: inout Forge
  ) {
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let near = -left * m.side
    let t = m.strike
    let foot = base + axis * Cleave.wall
    let spin = simd_quatf(from: V(1, 0, 0), to: left)
    let tint = C(1, 0.42, 0.10, 1)

    // An early HP write lays whatever is missing during the leap.
    let build = m.age + max(0, 124 - m.age) * smooth(m.h, 0, m.arrival - 1.5)
    let retire = smooth(m.age, 216, 256) * (1 - smooth(m.h, 0, m.arrival - 1.5))
    let laid = smooth(build, 44, 104) * (1 - retire)
    let end = m.last
    let gone = smooth(m.h, end - 9, end)

    if t >= 0 {
      let hit = foot + up * 0.55
      illuminate(
        Impact(
          source: C(hit, t + 1), impulse: C(normalize(axis - up * 0.42), 1.16), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // The heel comes down and the crack runs out to where the wall will be.
    let crack = smooth(m.age, 39, 58) * (1 - smooth(m.age, 76, 104)) * (1 - smooth(m.h, 0, 4))
    let stampSpot = base + axis * 0.22
    if t < 0 {
      let rumble = smooth(build, 40, 52) * (1 - smooth(build, 100, 128)) + 0.8 * retire * (1 - retire) * 4
      bend(axis, C(stampSpot, 0.6 * m.arc(m.age, 38, 62)), C(foot, 0.5 * rumble))
    }
    if crack > 0.01 {
      let reach = smooth(m.age, 39, 52)
      fracture(stampSpot, axis * ((Cleave.wall - 0.22) * reach), near, 0.055, crack, 0.85 * crack, 9, 1.3, &forge)
    }

    // Earth heaped along the foot, and a soft contact shade beneath it.
    if laid > 0.01, gone < 1 {
      let w = left * 0.74
      let d = axis * 0.27
      let g = foot + up * 0.022
      let dark = C(0.035, 0.030, 0.018, 0.55 * laid * (1 - gone) * (1 - 0.6 * smooth(t, 0, 8)))
      let clear = C(0.035, 0.030, 0.018, 0)
      forge.ground(g - w, g + w, g + w + d, g - w + d, dark, clear)
      forge.ground(g - w, g + w, g + w - d, g - w - d, dark, clear)
      for i in 0..<22 {
        let k = Float(i)
        let s: Float = i % 2 == 0 ? -1 : 1
        let x = (Float(i / 2) / 10 - 0.5) * 1.30 + 0.05 * grit(k, 2)
        let grow = smooth(build, 42 + 40 * abs(x), 66 + 40 * abs(x)) * (1 - retire) * (1 - gone)
        let r = (0.036 + 0.034 * grit(k, 3)) * grow
        let q = simd_quatf(angle: k * 2.1, axis: normalize(V(sin(k), 1, cos(k * 2))))
        let soil = i % 5 == 1 ? V(0.115, 0.17, 0.035) : V(0.20, 0.115, 0.055) * (0.8 + 0.5 * grit(k, 5))
        forge.chip(
          foot + left * x + axis * (s * (0.115 + 0.05 * grit(k, 4))) + up * (0.35 * r), q,
          V(r * 1.3, r * 0.85, r), soil)
      }
    }

    // Six courses in running bond. Each brick is thrown up out of the
    // turf, turns over once and beds down on the one beneath it.
    let size = V(0.300, 0.140, 0.165)
    let joint: Float = 0.012
    var index = 0
    for c in 0..<6 {
      let y = (Float(c) + 0.5) * size.y
      let slots: [(x: Float, w: Float)] =
        c % 2 == 0
        ? [(-1.5, 1), (1.5, 1), (-0.5, 1), (0.5, 1)]
        : c == 5 ? [(-1, 1), (1, 1), (0, 1)] : [(-1.75, 0.5), (1.75, 0.5), (-1, 1), (1, 1), (0, 1)]
      for (j, slot) in slots.enumerated() {
        index += 1
        let k = Float(index)
        let start = 40 + 10 * Float(c) + 3 * Float(j) + 3 * grit(k, 1)
        let q = min(1, max(0, (build - start) / 26))
        guard q > 0 else { continue }
        let seat = smooth(build, start + 24, start + 27)
        let thump = seat * (1 - smooth(build, start + 28, start + 46))
        let clay = V(0.40, 0.108, 0.050) * (0.80 + 0.42 * grit(k, 6)) + V(0.05, 0.035, 0.02) * grit(k, 7)
        let jitter = 0.03 * (grit(k, 8) - 0.5)
        let rest = V(slot.x * size.x, y, 0)
        let half = V(size.x * slot.w - joint, size.y - joint, size.z) * 0.5

        if t < 0.35 * Float(5 - c) {
          let from = rest * V(1.25, 0, 1) + V(0, -0.14, (index % 2 == 0 ? 1 : -1) * 0.20)
          let glide = smooth(q, 0.1, 0.92)
          var o = from + (rest - from) * glide
          let throwUp = 4 * q * (1 - q)
          o.y = from.y + (rest.y - from.y) * smooth(q, 0, 0.7) + (0.34 + 0.10 * grit(k, 9)) * throwUp
          o.y -= 0.022 * m.arc(build, start + 25, start + 33)
          o.y -= 1.02 * retire
          o.x += 0.006 * sin(m.time * 1.7 + k) * retire
          let flip = (1 - smooth(q, 0.05, 0.86)) * 2 * .pi
          let twist = simd_quatf(angle: flip, axis: normalize(V(1, 0.3 * sin(k), 0.45 * cos(k))))
          let turn = simd_quatf(angle: jitter, axis: up) * twist
          let p = foot + left * o.x + up * o.y + axis * o.z
          if seat > 0.5 {
            // The bed of lime is a hair behind the faces and always first.
            let glow = 0.7 * thump
            forge.brick(
              p, spin, half + V(joint, joint, -0.012),
              .init(clay: V(0.50, 0.45, 0.36), heat: glow, seed: k + 60), behind: 0.04)
          }
          forge.brick(p, spin * turn, half, .init(clay: clay, heat: 0.10 * thump, frog: true, seed: k))
          continue
        }

        // The cut runs down the courses. Bricks astride it shear in two.
        let split = abs(slot.x) < 0.1
        for part: Float in split ? [-1, 1] : [slot.x < 0 ? -1 : 1] {
          let id = k + (split && part > 0 ? 40 : 0)
          let dt = t - 0.35 * Float(5 - c)
          let s = Cleave.drag(dt)
          let away = 0.25 + 0.75 * min(1, abs(slot.x) / 1.75)
          let high = Float(c) / 5
          var b = half
          var o = rest
          if split {
            b.x = half.x * 0.5
            o.x += part * half.x * 0.5
          }
          let vx = part * (0.017 + 0.020 * high + 0.013 * away + 0.012 * grit(id, 11))
          let vz = 0.016 + 0.040 * (1 - 0.55 * away) * (0.45 + grit(id, 12)) - 0.006 * high
          let vy = 0.046 + 0.050 * grit(id, 13) + 0.018 * high
          let g: Float = 0.0118
          let floor = b.y + 0.004
          let flight = (vy + sqrt(vy * vy + 2 * g * max(0, o.y - floor))) / g
          let u = min(s, flight)
          o.x += vx * u
          o.z += vz * u
          o.y += vy * u - 0.5 * g * u * u
          // Whole half-turns only, so every brick lands flat on a bed.
          let turns = Float(1 + Int(grit(id, 14) * 2.4)) * .pi
          let axle = normalize(V(vz * 1.4, 0.0, -vx) + V(0, 0, 0.004 * part))
          var bounce: Float = 0
          if s > flight {
            let slide = min(1, (s - flight) / 7)
            o.x += vx * 2.0 * slide * (2 - slide)
            o.z += vz * 2.0 * slide * (2 - slide)
            bounce = 0.055 * m.arc(s, flight, flight + 5)
          }
          o.y = max(o.y, floor) + bounce - 0.22 * gone
          let yaw = jitter * 4 + (grit(id, 15) - 0.5) * 1.6 * min(1, s / flight)
          let q = simd_quatf(angle: yaw, axis: up)
            * simd_quatf(angle: turns * smooth(s / flight, -0.12, 1) , axis: axle)
          let warm = split ? Float(1) : max(0, 1 - away * 1.2)
          let cool = 1 - smooth(dt, 9, 26)
          forge.brick(
            foot + left * o.x + up * o.y + axis * o.z, spin * q, b,
            .init(
              clay: clay, heat: (0.10 + 0.34 * warm) * (1 - smooth(dt, 1, 11)),
              cut: warm * cool, face: Int(-part), frog: true, seed: id))
        }
      }
    }

    // While the hand is held back, a hairline finds the middle of the wall.
    let aim = max(
      m.clock.envelope(.announce, 132, 176, 214, 236) * (1 - m.rush), m.arc(m.h, 0, m.arrival + 1))
    if t < 0, aim > 0.01, laid > 0.8 {
      let pulse = 0.72 + 0.28 * sin(m.time * 0.17)
      let face = foot - axis * (size.z * 0.5 + 0.006) + up * 0.02
      let flank = foot + up * (6 * size.y + 0.006)
      let hot = C(1, 0.66, 0.20, 0.95 * aim * pulse)
      let dim = C(0.95, 0.16, 0.02, 0.0)
      forge.blade(12) { u in
        let y = 0.86 * (1 - (1 - u) * smooth(aim, 0, 1))
        let jag = 0.018 * sin(u * 31) * (1 - u)
        let w = 0.012 * aim * sin(.pi * min(1, u + 0.08))
        return .init(
          p: face + up * y + left * jag, wing: left * w, fold: -axis * (0.4 * w), back: dim, spine: hot, edge: dim)
      }
      forge.blade(4) { u in
        let w = 0.018 * aim * (1 - u * 0.4)
        return .init(
          p: flank + axis * (size.z * (u - 0.5)), wing: left * w, fold: up * (0.4 * w), back: dim, spine: hot, edge: dim)
      }
    }

    guillotine(m, base, axis, near, pose, &forge)
    guard t >= 0 else { return }

    // Peak: the blade's line stands in the gap as the halves fold away.
    let stand = smooth(t, 0, 1.2) * (1 - smooth(t, 6, 13))
    if stand > 0.01 {
      let depth = smooth(t, -0.5, 2.5)
      let tall: Float = 1.34
      forge.blade(18) { u in
        let y = tall - (tall - 0.02) * u * depth
        let w = (0.034 + 0.030 * m.arc(t, 0, 11)) * sin(.pi * powf(min(1, u + 0.02), 0.72)) * stand
        let p = foot + up * y
        return .init(
          p: p, wing: axis * w, fold: left * (w * 0.30), back: C(1, 0.20, 0.02, 0.30 * stand),
          spine: C(1, 0.97, 0.78, stand), edge: C(1, 0.52, 0.09, 0.85 * stand))
      }
    }

    // The force carries on under the target and opens the turf behind it.
    let run = smooth(t, 1, 9)
    let open = run * (1 - smooth(m.h, end - 11, end - 1))
    let length = distance(V(mark.x, 0, mark.z), V(foot.x, 0, foot.z)) + 0.62
    let wash = smooth(t, 0, 2) * (1 - smooth(t, 14, 26))
    let front = foot + axis * (length * run)
    bend(
      axis, C(front, 0.92 * wash), C(foot + left * (0.55 * run), 0.62 * wash),
      C(foot - left * (0.55 * run), 0.62 * wash))
    fracture(foot - axis * 0.42, axis * ((length + 0.42) * run), near, 0.085, open, (1 - smooth(t, 8, 24)) * open, 13, 1, &forge)
    for i in 0..<20 {
      let k = Float(i)
      let at = (0.1 + 0.9 * k / 19)
      let s = Cleave.drag(t - 1 - 7 * at)
      let life = 15 + 7 * grit(k, 17)
      let u = s / life
      guard u > 0, u < 1 else { continue }
      let sway: Float = i % 2 == 0 ? 1 : -1
      let p = foot + axis * (length * at + 0.14 * u) + left * (sway * (0.06 + (0.20 + 0.26 * grit(k, 18)) * u))
        + up * (4 * u * (1 - u) * (0.18 + 0.30 * grit(k, 19)) + 0.02)
      let r = (0.040 + 0.045 * grit(k, 20)) * smooth(u, 0, 0.1) * (1 - smooth(u, 0.82, 1))
      let q = simd_quatf(angle: 5 * u + k, axis: normalize(V(cos(k), 0.4, sin(k))))
      let sod = i % 3 == 0 ? V(0.12, 0.20, 0.035) : V(0.21, 0.12, 0.055)
      forge.chip(p, q, V(r * 1.4, r, r * 0.8), sod, V(0.5, 0.12, 0.01) * (1 - smooth(u, 0, 0.4)))
    }

    // Splinters of clay and lime leave the cut faster than the bricks do.
    for i in 0..<46 {
      let k = Float(i)
      let y = 0.80 - 0.74 * grit(k, 22)
      let s = Cleave.drag(t - 2.1 * (1 - y))
      let life = 13 + 12 * grit(k, 23)
      let u = s / life
      guard u > 0, u < 1 else { continue }
      let a = (grit(k, 24) - 0.5) * 2.9
      let dir = axis * cos(a) + left * sin(a)
      let speed = 0.040 + 0.060 * grit(k, 25)
      let vy = 0.032 + 0.075 * grit(k, 26)
      let p = foot + up * max(0.03, y + vy * s - 0.0052 * s * s) + dir * (speed * s)
      let r = (0.014 + 0.026 * grit(k, 27)) * (1 - smooth(u, 0.7, 1))
      let q = simd_quatf(angle: s * 0.45 + k, axis: normalize(V(sin(k * 3), cos(k), sin(k))))
      let hot = 1 - smooth(u, 0.05, 0.6)
      let rgb = i % 4 == 0 ? V(0.55, 0.50, 0.40) : V(0.42, 0.13, 0.06)
      forge.chip(p, q, V(r * 1.7, r, r * 0.7), rgb, V(1, 0.42, 0.07) * hot)
    }
    // Brick dust rolls out low on both sides, and thins as it goes.
    for i in 0..<12 {
      let k = Float(i)
      let sway: Float = i % 2 == 0 ? 1 : -1
      let u = min(1, max(0, (t - 0.8 - 0.25 * k) / (22 + 5 * grit(k, 29))))
      guard u > 0, u < 1 else { continue }
      let out = u * (2 - u)
      let p = foot + left * (sway * (0.14 + (0.42 + 0.34 * grit(k, 30)) * out))
        + axis * (-0.12 + (0.65 * grit(k, 31)) * out) + up * (0.07 + 0.15 * out)
      let r = (0.09 + 0.17 * out) * (0.8 + 0.4 * grit(k, 32))
      forge.puff(
        p, V(r * 1.15, r * 0.76, r), k * 1.7 + 0.3 * u, V(0.80, 0.58, 0.42), V(0.36, 0.20, 0.14),
        0.46 * smooth(u, 0, 0.12) * (1 - smooth(u, 0.35, 1)), soft: 1.05)
    }
  }

  // The raised hand's edge, standing in the air over the shoulder. It rears
  // back, comes over the top and leaves the whole swing hanging behind it.
  private func guillotine(
    _ m: Cleave, _ base: V, _ axis: V, _ near: V, _ pose: Pose, _ forge: inout Forge
  ) {
    let up = V(0, 1, 0)
    let t = m.strike
    let raise = m.clock.envelope(.announce, 104, 148, 214, 244)
    let power = (raise + (1 - raise) * smooth(m.h, 0, 3)) * (1 - smooth(t, 5, 12))
    guard power > 0.01 else { return }
    let rad = Float.pi / 180
    let sway = 4 * sin((m.time - 146) * 0.13) * (1 - m.rush)
    let rear = m.arc(m.h, 0, m.arrival - 1) * 20
    let fall = smooth(m.h, m.arrival * 0.35, m.arrival + 2)
    let peel = smooth(t, -1, 10)
    let head = (76 + sway + rear * (1 - fall) - 128 * fall) * rad
    let tail = (128 + sway + rear - 180 * peel) * rad
    let settle = 1 - 0.5 * raise * (1 - m.rush)
    let hub = base + axis * (pose.position.y + 0.13) + up * (pose.lift + 0.68) + near * 0.24
    let glint = m.age * 0.021 - floorf(m.age * 0.021)
    forge.blade(34) { u in
      let a = tail + (head - tail) * u
      let ray = axis * cos(a) + up * sin(a)
      let lens = powf(sin(.pi * powf(u, 1.35)), 0.8)
      let w = (0.075 + 0.105 * settle * smooth(m.h, 0, 4)) * lens * power
      let r = 0.86 + 0.05 * sin(.pi * u) - w
      let flare = 1 - smooth(abs(u - 1.3 * glint + 0.15), 0, 0.16)
      let hot = V(1, 0.80 + 0.16 * u, 0.36 + 0.34 * u) + V(0, 0.1, 0.3) * flare
      return .init(
        p: hub + ray * r, wing: ray * w, fold: near * (0.09 * w) + ray * (0.42 * w),
        back: C(0.80, 0.05, 0.02, 0.05 * power),
        spine: C(1, 0.36 + 0.3 * flare, 0.03, 0.74 * power), edge: C(simd_min(hot, V(repeating: 1)), power))
    }
  }

  // A torn seam in the turf: dark lips, and whatever heat is left inside.
  private func fracture(
    _ from: V, _ along: V, _ near: V, _ width: Float, _ open: Float, _ heat: Float,
    _ steps: Int, _ jag: Float, _ forge: inout Forge
  ) {
    guard open > 0.01, length_squared(along) > 0.0004 else { return }
    let up = V(0, 1, 0)
    let side = normalize(cross(up, along))
    func point(_ i: Int) -> (V, Float) {
      let u = Float(i) / Float(steps)
      let bend = i == 0 || i == steps ? 0 : (grit(Float(i), 51) - 0.5) * 0.15 * jag
      let w = width * open * (0.55 + 0.7 * grit(Float(i), 52)) * (1 - u * u * u * u)
      return (from + along * u + side * bend, i == 0 ? 0 : w)
    }
    for layer in 0..<2 {
      let lift = up * (0.026 + 0.004 * Float(layer))
      let scale: Float = layer == 0 ? 1 : 0.46
      let rgb = layer == 0 ? C(0.045, 0.024, 0.013, 0.93 * open) : C(1, 0.44, 0.06, heat)
      if layer == 1 && heat < 0.02 { continue }
      var (a, w) = point(0)
      for i in 1...steps {
        let (b, v) = point(i)
        forge.ground(
          a + lift - side * (w * scale), a + lift + side * (w * scale),
          b + lift + side * (v * scale), b + lift - side * (v * scale), rgb, rgb)
        a = b
        w = v
      }
    }
  }

  // MARK: - Sky Uppercut

  private mutating func uppercut(
    _ m: Cleave, _ base: V, _ mark: V, _ axis: V, _ pose: Pose, _ forge: inout Forge
  ) {
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let near = -left * m.side
    let t = m.strike
    let end = m.last
    let tint = C(0.34, 0.78, 1, 1)
    let wait = 1 - m.rush
    let gather = m.clock.envelope(.announce, 40, 116, 214, 254)
    let cover = gather + (1 - gather) * smooth(m.h, 0, m.arrival)
    let core = V(mark.x, base.y, mark.z) + axis * 0.06
    let feet = base + axis * pose.position.y

    if t >= 0 {
      illuminate(
        Impact(source: C(core + up * 0.42 - axis * 0.3, t + 1), impulse: C(normalize(up + axis * 0.3), 1.2), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // Shade slides over the target before anything has touched it.
    let shade = cover * (1 - smooth(t, 3, 9))
    if shade > 0.01 {
      let dark = C(0.02, 0.04, 0.075, 0.36 * shade)
      let clear = C(0.02, 0.04, 0.075, 0)
      let o = core + up * 0.024
      for i in 0..<18 {
        func rim(_ j: Int) -> V {
          let a = Float(j) * .pi / 9
          return (axis * cos(a) + left * sin(a)) * (0.94 + 0.10 * sin(3 * a + m.time * 0.02))
        }
        forge.ground(o, o, o + rim(i + 1), o + rim(i), dark, clear)
      }
    }
    deck(m, core, cover, axis, left, &forge)

    // Air drawn down the lane and wound into the crouch.
    let coil = m.clock.envelope(.announce, 46, 124, 212, 246) * (1 - smooth(m.h, 1, m.arrival))
    if coil > 0.01 {
      for i in 0..<4 {
        let k = Float(i)
        let cycle = m.time * 0.0105 + 0.25 * k
        let u = cycle - floorf(cycle)
        let live = coil * sin(.pi * u)
        let spin = k * 1.9 - m.time * 0.118
        forge.blade(20) { f in
          let v = min(1, max(0, 1.36 * u - 0.36 * (1 - f)))
          let r = 1.06 - 0.80 * v
          let a = spin + 2.35 * f
          let ray = axis * cos(a) + left * sin(a)
          let w = 0.050 * sin(.pi * f) * live
          let y = 0.06 + 0.38 * v * v + 0.03 * k
          return .init(
            p: feet + axis * 0.08 + ray * r + up * y, wing: (up * 0.75 + ray * 0.5) * w,
            fold: ray * (0.32 * w), back: C(0.03, 0.18, 0.52, 0.55 * live),
            spine: C(0.22, 0.70, 0.98, 0.88 * live), edge: C(0.90, 1, 1, live))
        }
      }
      // Clippings race the ribbons in and climb once they reach the feet.
      for i in 0..<16 {
        let k = Float(i)
        let cycle = m.time * (0.013 + 0.005 * grit(k, 61)) + grit(k, 62)
        let u = cycle - floorf(cycle)
        let a = k * 2.4 - u * 5
        let ray = axis * cos(a) + left * sin(a)
        let r = 0.030 * coil * sin(.pi * u)
        let q = simd_quatf(angle: u * 11 + k, axis: normalize(ray + up * 0.4))
        forge.chip(
          feet + ray * (1.15 - 0.90 * u) + up * (0.04 + 0.55 * u * u), q, V(r * 1.9, r * 0.55, r * 0.3),
          V(0.22, 0.46, 0.06))
      }
    }
    if t < 0 {
      bend(-axis, C(feet, 0.38 * coil), C(core, 0.16 * cover * wait))
    }

    // The fist's own path: a new moon scooped off the grass and swung up
    // the front of the target. It opens on contact and hangs at the top.
    let rad = Float.pi / 180
    let wind = min(1, max(0, m.h) / m.arrival)
    let head = -112 + 66 * powf(wind, 1.5) + 126 * (1 - powf(1 - min(1, max(0, t) / 7), 2.2))
    let tail = -114 + 176 * smooth(t, 3, 18)
    let stroke = smooth(m.h, 1, 4) * (1 - smooth(t, 10, 18))
    let reach = distance(V(mark.x, 0, mark.z), V(base.x, 0, base.z))
    if stroke > 0.01, head > tail + 2 {
      for i in 0..<2 {
        // A second, finer edge runs ahead of the first at a wider radius.
        let echo: Float = i == 0 ? 0 : 1
        let hub = base + axis * (reach - 1.02) + near * (0.66 + 0.06 * echo) + up * (1.10 + 0.16 * smooth(t, 0, 12))
        forge.blade(40) { u in
          let a = (tail + (head - tail - 9 * echo) * u) * rad
          let ray = axis * cos(a) + up * sin(a)
          let lens = powf(sin(.pi * powf(u, 1.5)), 0.8)
          let w = (0.21 - 0.175 * echo) * lens * stroke
          let r = 1.01 + 0.10 * echo + 0.10 * smooth(t, 0, 14) - w
          return .init(
            p: hub + ray * r, wing: ray * w, fold: near * (0.09 * w) + ray * (0.42 * w),
            back: C(0.02, 0.20, 0.85, 0.05 * stroke), spine: C(0.06, 0.50, 1, 0.76 * stroke),
            edge: C(0.86, 1, 1, stroke))
        }
      }
    }
    guard t >= 0 else { return }

    // Two thinner ribbons of wind trail around the body and out through the deck.
    let top = 0.15 + (Cleave.deck + 0.42) * (1 - powf(1 - min(1, t / 9), 2))
    let bottom = 0.42 + Cleave.deck * smooth(t, 7, 23)
    let column = 0.8 * smooth(t, 2, 6) * (1 - smooth(t, 14, 24))
    if column > 0.01, top > bottom + 0.05 {
      for i in 0..<2 {
        let k = Float(i)
        forge.blade(40) { u in
          let y = bottom + (top - bottom) * u
          let a = k * .pi + y * 3.1 - Cleave.drag(t) * 0.34
          let ray = axis * cos(a) + left * sin(a)
          let r = 0.66 + 0.13 * y + 0.012 * t
          let w = (0.062 + 0.030 * u) * powf(sin(.pi * powf(u, 0.8)), 0.7) * column
          return .init(
            p: core + axis * (0.17 * smooth(t, 0, 9)) + ray * r + up * y, wing: (up * 0.9 - ray * 0.25) * w,
            fold: ray * (0.12 * w), back: C(0.02, 0.24, 0.80, 0.03 * column),
            spine: C(0.12, 0.62, 1, 0.50 * column), edge: C(0.93, 1, 1, 0.96 * column))
        }
      }
    }

    // Daylight through the hole. Hollow, tapering shafts, not a flare.
    let day = smooth(t, 5, 10) * (1 - smooth(t, 17, 28))
    if day > 0.01 {
      for i in 0..<5 {
        let k = Float(i)
        let a = k * 1.257 + 0.35 + 0.012 * t
        let ray = axis * cos(a) + left * sin(a)
        let side = cross(up, ray)
        let high = core + up * (Cleave.deck + 0.55) + ray * 0.17
        let low = core + ray * (0.62 + 0.12 * sin(k * 3)) + up * 0.05
        forge.blade(8) { u in
          let w = (0.045 + 0.115 * u) * (0.75 + 0.35 * sin(k * 2.3 + 1))
          let c = V(1, 0.90, 0.58)
          let live = day * (0.40 - 0.34 * u) * smooth(u, 0, 0.15)
          return .init(
            p: high + (low - high) * u, wing: side * w, fold: ray * (w * 0.5),
            back: C(c, 0), spine: C(c, live), edge: C(c, 0))
        }
      }
    }

    // What the punch lifted, thrown out at the feet and again on landing.
    let thud = t - 20.5
    let ring = smooth(t, 0, 12)
    let kick = smooth(t, 0, 2) * (1 - smooth(t, 8, 18))
    let fallen = core + axis * 0.28
    bend(
      up * 0.4 + axis, C(core, 0.95 * kick), C(core + axis * (0.8 * ring), 0.6 * kick),
      C(fallen, 0.75 * m.arc(thud, 0, 13)))
    for burst in 0..<2 {
      let clock = burst == 0 ? t - 0.5 : thud
      let force: Float = burst == 0 ? 1 : 0.66
      let heart = burst == 0 ? core - axis * 0.1 : fallen
      guard clock > 0, clock < 30 else { continue }
      for i in 0..<(burst == 0 ? 26 : 14) {
        let k = Float(i) + Float(burst) * 40
        let u = clock / (13 + 9 * grit(k, 63))
        guard u < 1 else { continue }
        let a = k * 2.4
        let ray = axis * cos(a) + left * sin(a)
        let hop = 4 * u * (1 - u) * (burst == 0 ? 0.35 + 0.75 * grit(k, 64) : 0.16 + 0.2 * grit(k, 64))
        let p = heart + ray * (0.16 + (0.34 + 0.42 * grit(k, 65)) * u * force) + up * (hop + 0.03)
        let r = (0.026 + 0.036 * grit(k, 66)) * (1 - smooth(u, 0.8, 1)) * force
        let q = simd_quatf(angle: 7 * u + k, axis: normalize(V(cos(k), 0.3, sin(k))))
        let sod = i % 2 == 0 ? V(0.14, 0.26, 0.04) : V(0.21, 0.12, 0.055)
        forge.chip(p, q, V(r * 1.5, r * 0.8, r), sod)
      }
      for i in 0..<9 {
        let k = Float(i)
        let u = clock / (15 + 4 * grit(k, 67))
        guard u < 1 else { continue }
        let a = k * 0.698 + 0.3 + Float(burst)
        let out = u * (2 - u)
        let ray = axis * cos(a) + left * sin(a)
        let r = (0.07 + 0.12 * out) * force
        forge.puff(
          heart + ray * ((0.20 + 0.62 * out) * force) + up * (0.05 + 0.06 * out), V(r * 1.1, r * 0.72, r * 1.1), k,
          V(0.90, 0.93, 0.90), V(0.52, 0.60, 0.62), 0.38 * smooth(u, 0, 0.15) * (1 - smooth(u, 0.3, 1)), soft: 1.05)
      }
    }

    // Scraps of cloud come down last.
    for i in 0..<12 {
      let k = Float(i)
      let u = (t - 8 - 5 * grit(k, 71)) / (16 + 4 * grit(k, 72))
      guard u > 0, u < 1, m.h < end - 1 else { continue }
      let a = k * 2.4 + 0.8 * u
      let ray = axis * cos(a) + left * sin(a)
      let p = core + ray * (0.30 + 0.55 * grit(k, 73) + 0.18 * u)
        + up * (Cleave.deck - 0.05 - 1.25 * u * (0.4 + 0.6 * u))
      let r = 0.052 * (0.7 + 0.6 * grit(k, 74)) * sin(.pi * powf(u, 0.7))
      forge.puff(p, V(r * 1.4, r * 0.8, r), k + u, V(1, 0.99, 0.95), V(0.55, 0.66, 0.84), 0.85 * (1 - smooth(m.h, end - 6, end - 1)))
    }
  }

  // Billows condense out of nothing and close up over the target's head.
  // The body leaves by the middle and the rest curls back like a wreath.
  private func deck(
    _ m: Cleave, _ core: V, _ cover: Float, _ axis: V, _ left: V, _ forge: inout Forge
  ) {
    let up = V(0, 1, 0)
    let t = m.strike
    let near = -left * m.side
    let end = m.last
    let tear = 1 - powf(1 - min(1, max(0, t - 1.5) / 11), 2.4)
    let thin = 1 - smooth(m.h, end - 15, end - 2)
    guard cover > 0.01, thin > 0.01 else { return }
    for i in 0..<15 {
      let k = Float(i)
      let inner = i < 5
      let grow = smooth(cover, 0.05 * k * 0.8, 0.05 * k * 0.8 + 0.40)
      guard grow > 0.01 else { continue }
      let a = (inner ? k * 1.2566 : k * 0.6283 + 0.2) + m.time * 0.0065 + 0.7 * tear
      let ray = axis * cos(a) + left * sin(a)
      let home: Float = inner ? 0.27 : 0.68 + 0.06 * sin(k * 2.7)
      let r = home + (1 - grow) * 0.5 + tear * (inner ? 0.80 : 0.56)
      let bob = 0.022 * sin(m.time * 0.05 + k * 1.7)
      let curl = tear * (inner ? 0.30 : 0.10)
      let p = core + ray * r + up * (Cleave.deck + bob + curl + (inner ? 0.05 : -0.02))
      let size = (inner ? 0.25 : 0.21 + 0.05 * grit(k, 81)) * (0.35 + 0.65 * grow) * (1 - 0.34 * tear)
      // Clear the near rim first, so the opening shows who went through it.
      let front = max(0, dot(ray, near))
      let alpha = 0.96 * grow * thin * (1 - smooth(front, 0.0, 0.5) * smooth(t, 2, 6))
      let lit = V(0.97, 0.95, 0.90)
      let belly = V(0.27, 0.38, 0.66)
      forge.puff(p, V(size * 1.12, size * 0.74, size * 1.12), k, lit, belly, alpha)
      let b = a + 1.1 + k
      let lobe = axis * cos(b) + left * sin(b)
      forge.puff(
        p + lobe * (size * 0.62) + up * (size * 0.24), V(repeating: size * 0.66) * V(1.05, 0.85, 1.05), k + 9, lit,
        belly, alpha)
      forge.puff(
        p - lobe * (size * 0.58) - up * (size * 0.06), V(repeating: size * 0.58) * V(1.1, 0.8, 1.1), k + 17, lit,
        belly, alpha)
    }
  }
}
