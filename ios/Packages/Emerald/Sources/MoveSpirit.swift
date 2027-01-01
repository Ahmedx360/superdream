import Dispatch
import simd

// Shadow Punch and Curse. Everything grows out of the caster's own shadow:
// a flat hand creeps down the lane and comes up as a fist, or the same fist
// hammers a nail through the shadow and lets something out of the hole.
// Local x runs toward the near sideline, y along the attack lane.
private struct Spirit {
  enum Act { case punch, haunt, burden }
  static let length: Float = 276
  // The cartridge drives the nail three times, 41 ticks apart.
  static let blows: [Float] = [72, 108, 146]
  static let force: [Float] = [0.72, 0.86, 1.2]

  let act: Act
  let side, age, hold, hit, delay: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "shadow punch": act = .punch
    case "curse": act = beat.burdened ? .burden : .haunt
    default: return nil
    }
    side = beat.side
    let curse = act != .punch
    // Curse never writes the opponent's HP. It is authored on one clock and
    // fitted to however long the shared status table keeps the beat alive.
    age = curse ? beat.age * Self.length / max(1, beat.statusDuration) : beat.performanceAge
    hold = curse ? 1 : 1 - smooth(beat.age, 216, 262)
    hit = beat.missed || curse ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    // A fist that is already waiting under the turf needs four ticks. One
    // called up early has to gather its shadow first.
    delay = 4 + (3 * (1 - smooth(age, 70, 128) * hold)).rounded()
  }

  var time: Float { hit - delay }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Field banks the bind pose about the floor, so prop the low toe up.
  private func plant(_ p: inout Pose) {
    let toe = 0.32 * max(0, sin(p.tilt)) + 0.22 * abs(sin(p.action.z))
    p.lift = max(p.lift, toe * (1 + 0.31 * p.action.x))
  }

  func cast() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let c = clock
    switch act {
    case .punch:
      // Sink into a guard while the shadow leaves, stalk after it, then wind
      // the shoulder. The body throws the same uppercut the shadow lands.
      let live = hold * (1 - smooth(hit, 0, 4))
      let guardUp = c.envelope(.announce, 4, 26, 40, 66) * live
      let stalk = c.envelope(.announce, 42, 84, 96, 122) * live
      let wind = smooth(age, 98, 132) * live
      let strain = wind * sin(age * 0.21)
      let throwing = smooth(hit, 0, delay) * (1 - smooth(hit, delay + 7, delay + 16))
      let rise = arc(hit, delay - 2, delay + 13)
      let land = c.envelope(.hit, 22, 26, 27, 36)
      p.position.y = -0.05 * guardUp + 0.09 * stalk - 0.13 * wind + 0.27 * throwing
      p.position.x = 0.04 * guardUp - 0.05 * wind
      p.tilt = 0.19 * guardUp + 0.08 * stalk + 0.21 * wind - 0.27 * throwing + 0.11 * land
      p.yaw = 0.22 * guardUp + 0.52 * wind - 0.47 * throwing + 0.12 * land
      p.action.x = 0.20 * guardUp + 0.24 * wind + 0.012 * strain + 0.21 * land
      p.action.y = 0.25 * stalk + 0.85 * throwing
      p.action.z = -0.07 * guardUp - 0.10 * wind + 0.14 * throwing
      p.lift = 0.17 * rise
      p.flash = 0.10 * c.envelope(.hit, delay - 2, delay, delay + 1, delay + 8)
    case .haunt:
      // Every blow lands on the shadow and is felt in the body.
      p.tilt = 0.15 * c.envelope(.announce, 6, 30, 44, 62)
      p.action.x = 0.10 * c.envelope(.announce, 6, 30, 44, 62)
      for (i, b) in Self.blows.enumerated() {
        let w = Self.force[i]
        let brace = c.envelope(.announce, b - 17, b - 5, b - 2, b + 1)
        let jolt = c.envelope(.announce, b - 1, b + 2, b + 4, b + 17)
        let rattle = sin((age - b) * 1.25) * c.envelope(.announce, b, b + 2, b + 5, b + 16)
        p.tilt += w * (0.25 * jolt - 0.09 * brace)
        p.action.x += w * (0.30 * jolt - 0.10 * brace)
        p.action.z += w * 0.06 * rattle
        p.position.x += w * 0.030 * rattle
        p.position.y += w * (0.08 * jolt - 0.03 * brace)
        p.yaw += w * (0.13 * jolt * (i == 1 ? -1 : 1) + 0.05 * rattle)
        p.action.y += 0.62 * w * jolt
        p.flash += 0.13 * w * jolt
      }
      let slump = c.envelope(.announce, 152, 166, 180, 190) + c.envelope(.announce, 206, 222, 238, 268)
      let send = c.envelope(.announce, 183, 192, 198, 214)
      p.tilt += (0.14 + 0.03 * sin(age * 0.23)) * slump - 0.17 * send
      p.action.x += 0.13 * slump
      p.action.y += 0.85 * send
      p.position.y += 0.13 * send
    case .burden:
      let weight = smooth(age, 58, 100) * (1 - smooth(age, 160, 166))
      let strain = c.envelope(.announce, 118, 158, 160, 164)
      let sway = sin(age * 0.115) * weight
      p.position.x = 0.075 * sway + 0.016 * strain * sin(age * 1.7)
      p.action.z = 0.075 * sway
      p.yaw = 0.10 * sway + 0.035 * strain * sin(age * 1.3)
      p.tilt = 0.10 * c.envelope(.announce, 5, 28, 34, 56) + 0.21 * weight
      p.action.x = 0.22 * weight + 0.09 * strain
      for b: Float in [70, 98] {
        let thud = c.envelope(.announce, b - 1, b + 2, b + 4, b + 16)
        p.action.x += 0.17 * thud
        p.tilt += 0.09 * thud
      }
      // Tear loose, stay swollen for a beat, then settle onto both feet.
      let free = c.envelope(.announce, 161, 168, 204, 244)
      let land = c.envelope(.announce, 178, 182, 184, 198)
      p.tilt += -0.24 * free + 0.12 * land
      p.action.y = free
      p.action.x += 0.10 * free + 0.22 * land
      p.scale = 1 + 0.075 * free
      p.lift = 0.24 * arc(age, 162, 181)
      p.flash = 0.20 * c.envelope(.announce, 160, 164, 167, 184)
    }
    plant(&p)
    return p
  }

  func receive() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let c = clock
    switch act {
    case .punch:
      let t = time
      // Notice the hand between its feet and edge back off it. Shifting
      // weight is not a hurt pose; nothing recoils until the fist arrives.
      let watch = smooth(age, 86, 124) * hold * (1 - smooth(hit, 0, delay))
      let home = knockout ? 0 : smooth(t, 22, 29)
      let crush = smooth(t, -1, 1.5) * (1 - smooth(t, 2, 6))
      let air = arc(t, 1, 22)
      let hang = smooth(t, 1, 8) * (1 - smooth(t, 14, 23))
      let land = c.envelope(.hit, delay + 20, delay + 22, delay + 23, delay + 30)
      let hop = arc(t, 23, 30)
      let push = 0.10 * smooth(t, 0, 4) + 0.44 * smooth(t, 4, 20)
      p.position.y = 0.07 * watch + push * (1 - home)
      p.position.x = 0.025 * watch * sin(age * 0.37) - 0.10 * air
      p.tilt = 0.13 * watch + 0.30 * crush - 0.60 * hang + 0.17 * land
      p.yaw = 0.09 * watch - 0.30 * hang
      p.lift = 0.10 * crush + 0.74 * air + (knockout ? 0 : 0.07 * hop)
      p.action.x = 0.10 * watch + 0.34 * crush - 0.14 * hang + 0.29 * land
      p.action.y = 0.70 * hang
      p.action.z = 0.17 * hang
      p.flash = 0.52 * smooth(t, -1, 0) * (1 - smooth(t, 2, 9))
      if hit > 36 && !knockout { return Pose(position: .zero, yaw: 0) }
    case .haunt:
      // Dread, then a shiver as the spirit winds in. No recoil or flash:
      // the curse itself takes no health on the turn it is laid.
      let wary = c.envelope(.announce, 160, 184, 200, 214)
      let grip = c.envelope(.announce, 209, 219, 240, 268)
      let pin = c.envelope(.announce, 239, 242, 244, 258)
      let shiver = sin(age * 1.12) * grip
      p.position.y = 0.10 * wary + 0.03 * grip
      p.tilt = -0.13 * wary + 0.13 * grip + 0.09 * pin
      p.action.x = 0.06 * wary + 0.17 * grip + 0.13 * pin
      p.yaw = 0.05 * shiver
      p.position.x = 0.016 * shiver
      p.action.z = 0.03 * shiver
    case .burden:
      let flinch = c.envelope(.announce, 160, 170, 186, 218)
      p.position.y = 0.08 * flinch
      p.tilt = -0.10 * flinch
    }
    plant(&p)
    return p
  }
}

extension BattleBeat {
  // Curse is two moves in one: a Ghost pays HP to lay it, anyone else trades
  // speed for power. Status beats never read scriptMove, so its sign records
  // which one was announced. An unmarked beat is the Ghost's.
  fileprivate var burdened: Bool { scriptMove < 0 }

  mutating func channelCurse(_ species: Int32) {
    guard move.rawValue == "curse" else { return }
    switch species {
    case 92, 93, 94, 200, 303, 322, 361, 362, 377, 378: scriptMove = 174
    default: scriptMove = -174
    }
  }

  func poseSpirit(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Spirit(self) else { return false }
    SpiritMesh.prepare()
    if missed && !casting { return true }
    let m = casting ? f.cast() : f.receive()
    let axis = casting ? forward : -forward
    p.position += V2(-axis.y, axis.x) * side * m.position.x + axis * m.position.y
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.lift += m.lift
    p.scale *= m.scale
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    if !casting && f.knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

// MARK: - Sculpted forms

// The clenched hand and the spirit's face are distance fields, polygonized
// once by naive surface nets. `heat` marks creases and hollows that glow.
private struct SpiritMesh {
  typealias V = SIMD3<Float>
  var points = [V]()
  var normals = [V]()
  var heat = [Float]()
  var grain = [Float]()
  var faces = [SIMD3<Int32>]()

  static let fist = SpiritMesh(
    low: V(-0.80, -0.66, -0.80), high: V(0.62, 0.52, 0.76), cell: 0.048, crease: true, clench)
  static let face = SpiritMesh(
    low: V(-0.66, -0.76, -0.72), high: V(0.66, 0.96, 0.64), cell: 0.037, crease: false, visage)
  private static let warm: Void = DispatchQueue.global(qos: .userInitiated).async {
    _ = fist
    _ = face
  }
  // Sculpt off the main thread during the wind-up, long before first use.
  static func prepare() { _ = warm }

  private static func bone(_ p: V, _ a: V, _ b: V, _ r: Float, _ s: Float) -> Float {
    let d = b - a
    let u = min(1, max(0, dot(p - a, d) / dot(d, d)))
    return length(p - a - d * u) - (r + (s - r) * u)
  }
  private static func egg(_ p: V, _ c: V, _ r: V) -> Float {
    let q = (p - c) / r
    let k = length(q)
    return k < 0.0001 ? -r.min() : k * (k - 1) / length(q / r)
  }
  private static func melt(_ a: Float, _ b: Float, _ k: Float) -> Float {
    let h = max(0, k - abs(a - b)) / k
    return min(a, b) - h * h * k * 0.25
  }

  // z out through the knuckles, y through the back of the hand, thumb at -x.
  private static func clench(_ p: V) -> SIMD2<Float> {
    let q = abs(p - V(0, 0.01, -0.02)) - V(0.34, 0.15, 0.26)
    var hand = length(simd_max(q, .zero)) + min(0, q.max()) - 0.12
    hand = melt(hand, bone(p * V(0.86, 1.1, 1), V(0, 0, -0.25), V(0, -0.02, -0.95), 0.25, 0.23), 0.16)
    for i in 0..<4 {
      let k = Float(i)
      let x = -0.37 + 0.245 * k
      let bow = 0.05 * sin((k + 0.7) * 0.85)
      let size: Float = i == 3 ? 0.88 : 1
      let knuckle = V(x, 0.19 + bow, 0.32 + bow)
      let bend = V(x * 0.96, -0.19 + (1 - size) * 0.5, 0.46 + bow * 0.6)
      let tuck = V(x * 0.90, -0.30 + (1 - size) * 0.6, 0.13)
      hand = melt(hand, bone(p, V(x * 0.6, 0.13, -0.2), knuckle, 0.07, 0.115), 0.09)
      var finger = length(p - knuckle - V(0, 0.018, 0.012)) - 0.145 * size
      finger = melt(finger, bone(p, knuckle, bend, 0.118 * size, 0.128 * size), 0.05)
      finger = melt(finger, bone(p, bend, tuck, 0.128 * size, 0.112 * size), 0.04)
      hand = melt(hand, finger, 0.022)
    }
    let joint = V(-0.55, -0.23, 0.17)
    var thumb = bone(p, V(-0.36, -0.02, -0.26), joint, 0.15, 0.130)
    thumb = melt(thumb, bone(p, joint, V(-0.16, -0.44, 0.34), 0.128, 0.098), 0.04)
    return SIMD2(melt(hand, thumb, 0.026), 0)
  }

  // A long skull under a swept hood, brows dragged down over hollow eyes.
  private static func visage(_ q: V) -> SIMD2<Float> {
    let p = V(abs(q.x), q.y, q.z)
    var d = egg(p, V(0, 0.08, 0), V(0.40, 0.42, 0.43))
    d = melt(d, egg(p, V(0, -0.30, 0.11), V(0.235, 0.33, 0.27)), 0.17)
    d = melt(d, bone(p, V(0.26, -0.06, 0.24), V(0.17, -0.24, 0.27), 0.075, 0.05), 0.07)
    d = melt(d, bone(p, V(0.34, 0.25, 0.22), V(0.055, 0.075, 0.42), 0.045, 0.055), 0.07)
    d = melt(d, bone(p, V(0.20, 0.33, -0.02), V(0.42, 0.66, -0.30), 0.15, 0.07), 0.12)
    d = melt(d, bone(p, V(0.42, 0.66, -0.30), V(0.44, 0.86, -0.60), 0.07, 0.008), 0.05)
    d = melt(d, bone(p, V(0.30, -0.02, -0.08), V(0.50, -0.02, -0.52), 0.13, 0.01), 0.10)
    let e = p - V(0.175, 0.015, 0.385)
    let c = cos(Float(0.5)), s = sin(Float(0.5))
    let eye = egg(V(e.x * c + e.y * s, e.y * c - e.x * s, e.z), .zero, V(0.135, 0.082, 0.17))
    let maw = egg(p, V(0, -0.355, 0.36), V(0.135, 0.175, 0.24))
    let nose = egg(p, V(0.032, -0.125, 0.41), V(0.022, 0.050, 0.07))
    let hollow = min(eye, min(maw, nose))
    return SIMD2(max(d, -hollow), smooth(-hollow - d, -0.045, 0.035))
  }

  private init(low: V, high: V, cell: Float, crease: Bool, _ field: (V) -> SIMD2<Float>) {
    let size = (high - low) / cell
    let nx = Int(size.x) + 2, ny = Int(size.y) + 2, nz = Int(size.z) + 2
    var value = [Float](repeating: 0, count: nx * ny * nz)
    func at(_ i: Int, _ j: Int, _ k: Int) -> Int { (k * ny + j) * nx + i }
    for k in 0..<nz { for j in 0..<ny { for i in 0..<nx {
      value[at(i, j, k)] = field(low + V(Float(i), Float(j), Float(k)) * cell).x
    } } }
    var index = [Int32](repeating: -1, count: value.count)
    let corners: [(Int, Int, Int)] = [
      (0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0), (0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 1),
    ]
    let edges = [
      (0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7),
    ]
    for k in 0..<nz - 1 { for j in 0..<ny - 1 { for i in 0..<nx - 1 {
      var sum = V.zero
      var count: Float = 0
      for (a, b) in edges {
        let p = corners[a], q = corners[b]
        let u = value[at(i + p.0, j + p.1, k + p.2)]
        let v = value[at(i + q.0, j + q.1, k + q.2)]
        guard (u < 0) != (v < 0) else { continue }
        let s = u / (u - v)
        let from = V(Float(p.0), Float(p.1), Float(p.2)), to = V(Float(q.0), Float(q.1), Float(q.2))
        sum += from + (to - from) * s
        count += 1
      }
      guard count > 0 else { continue }
      let p = low + (V(Float(i), Float(j), Float(k)) + sum / count) * cell
      let e: Float = 0.012
      let n = V(
        field(p + V(e, 0, 0)).x - field(p - V(e, 0, 0)).x,
        field(p + V(0, e, 0)).x - field(p - V(0, e, 0)).x,
        field(p + V(0, 0, e)).x - field(p - V(0, 0, e)).x)
      let normal = length_squared(n) > 0 ? normalize(n) : V(0, 1, 0)
      index[at(i, j, k)] = Int32(points.count)
      points.append(p)
      normals.append(normal)
      if crease {
        // Open air a short way off the skin means a ridge, none means a fold.
        let open = field(p + normal * 0.09).x / 0.09
        heat.append(1 - smooth(open, 0.30, 0.86))
      } else {
        heat.append(field(p).y)
      }
      let w = p * 6.1
      let noise = sin(w.x + 1.7 * sin(w.y)) + sin(w.y * 1.3 + 1.9 * sin(w.z)) + sin(w.z * 1.1 + w.x)
      grain.append(0.5 + noise / 6.2)
    } } }
    for k in 1..<nz - 1 { for j in 1..<ny - 1 { for i in 1..<nx - 1 {
      let inside = value[at(i, j, k)] < 0
      for a in 0..<3 {
        let other = a == 0 ? at(i + 1, j, k) : a == 1 ? at(i, j + 1, k) : at(i, j, k + 1)
        guard inside != (value[other] < 0) else { continue }
        let ring: [Int32]
        switch a {
        case 0: ring = [index[at(i, j - 1, k - 1)], index[at(i, j, k - 1)], index[at(i, j, k)], index[at(i, j - 1, k)]]
        case 1: ring = [index[at(i - 1, j, k - 1)], index[at(i - 1, j, k)], index[at(i, j, k)], index[at(i, j, k - 1)]]
        default: ring = [index[at(i - 1, j - 1, k)], index[at(i, j - 1, k)], index[at(i, j, k)], index[at(i - 1, j, k)]]
        }
        guard ring.allSatisfy({ $0 >= 0 }) else { continue }
        let q = inside ? ring : ring.reversed()
        faces.append(SIMD3(q[0], q[1], q[2]))
        faces.append(SIMD3(q[2], q[3], q[0]))
      }
    } } }
  }
}

// Ink tests depth but never writes it. Gather every solid piece of a frame,
// drop the faces turned away and paint the rest from the back.
private struct SpiritForge {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  let view: V
  var cells = [(key: Float, a: BattleInk.Vertex, b: BattleInk.Vertex, c: BattleInk.Vertex)]()

  init(_ view: V) {
    self.view = view
    cells.reserveCapacity(6000)
  }

  mutating func face(_ a: BattleInk.Vertex, _ b: BattleInk.Vertex, _ c: BattleInk.Vertex, _ flip: Float = 1) {
    let n = cross(b.position - a.position, c.position - a.position)
    guard dot(n, view) * flip > 0.0000000001 else { return }
    cells.append((dot(a.position + b.position + c.position, view), a, b, c))
  }

  func light(_ n: V, _ core: V, _ rim: V) -> V {
    let sky = smooth(n.y + 0.25 * dot(n, view), -0.75, 1.1)
    let edge = 1 - smooth(dot(n, view), 0.04, 0.62)
    return simd_min(core * (0.35 + 1.05 * sky) + rim * (edge * edge * (0.45 + 0.55 * sky)), V(repeating: 1))
  }

  // A round or faceted section carried along a spine without twisting.
  mutating func tube(
    _ count: Int, _ sides: Int, across: V, flat: Float = 1, closed: Bool = false,
    _ path: (Float) -> (V, Float), _ paint: (Float, Float, V) -> C
  ) {
    var x = across
    var last = [BattleInk.Vertex]()
    var row = [BattleInk.Vertex](
      repeating: .init(position: .zero, color: .zero), count: sides)
    let step = 1 / Float(count)
    for i in 0...count {
      let u = Float(i) * step
      let (p, r) = path(u)
      let ahead = path(closed ? u + step * 0.5 : min(1, u + step * 0.5)).0
      let behind = path(closed ? u - step * 0.5 : max(0, u - step * 0.5)).0
      let chord = ahead - behind
      guard length_squared(chord) > 0.00000001 else { continue }
      let z = normalize(chord)
      if abs(dot(normalize(x), z)) > 0.97 { x = abs(z.y) > 0.8 ? V(1, 0, 0) : V(0, 1, 0) }
      let y = normalize(cross(z, x))
      x = cross(y, z)
      for j in 0..<sides {
        let a = Float(j) * (2 * .pi / Float(sides))
        let n = normalize(x * (cos(a) * flat) + y * sin(a))
        row[j] = .init(position: p + (x * cos(a) + y * (sin(a) * flat)) * r, color: paint(u, a, n))
      }
      if !last.isEmpty {
        for j in 0..<sides {
          let k = (j + 1) % sides
          face(last[j], last[k], row[k])
          face(row[k], row[j], last[j])
        }
      }
      last = row
    }
  }

  // Flat-shaded rings along a straight pole, for forged iron.
  mutating func forge(
    _ foot: V, _ pole: V, _ x: V, _ y: V, sides: Int, _ rings: [(Float, Float)], _ paint: (V, Float) -> C
  ) {
    for i in 1..<rings.count {
      let (h, r) = rings[i - 1], (g, s) = rings[i]
      for j in 0..<sides {
        let a = (Float(j) + 0.5) * (2 * .pi / Float(sides)), b = a + 2 * .pi / Float(sides)
        let u = x * cos(a) + y * sin(a), v = x * cos(b) + y * sin(b)
        let p = foot + pole * h, q = foot + pole * g
        let n = cross(q - p + u * (s - r), v - u) * -1
        let m = length_squared(n) > 0.0000001 ? normalize(n) : normalize(u + v)
        let out = dot(m, u + v) < 0 || (r == s && h == g) ? -m : m
        let lo = paint(out, h), hi = paint(out, g)
        face(.init(position: p + u * r, color: lo), .init(position: p + v * r, color: lo), .init(position: q + v * s, color: hi))
        face(.init(position: q + v * s, color: hi), .init(position: q + u * s, color: hi), .init(position: p + u * r, color: lo))
      }
    }
  }

  // `burn` eats the sculpture away in curling patches with a hot margin.
  mutating func solid(
    _ mesh: SpiritMesh, _ x: V, _ y: V, _ z: V, burn: Float, hot: V, _ place: (V) -> V,
    _ paint: (V, Float, V) -> V
  ) {
    guard burn < 1 else { return }
    let flip: Float = dot(cross(x, y), z) < 0 ? -1 : 1
    let limit = burn * 1.04
    let glow = smooth(burn, 0, 0.06)
    var row = [BattleInk.Vertex]()
    row.reserveCapacity(mesh.points.count)
    for i in mesh.points.indices {
      let m = mesh.normals[i], v = mesh.points[i]
      let n = x * m.x + y * m.y + z * m.z
      var c = paint(n, mesh.heat[i], v)
      let near = (1 - smooth(mesh.grain[i] - limit, 0.0, 0.15)) * glow
      c += (hot - c) * near
      row.append(.init(position: place(v) + n * (0.03 * near), color: C(simd_clamp(c, .zero, V(repeating: 1)), 1)))
    }
    for f in mesh.faces {
      let a = Int(f.x), b = Int(f.y), c = Int(f.z)
      if burn > 0, mesh.grain[a] + mesh.grain[b] + mesh.grain[c] < 3 * limit { continue }
      face(row[a], row[b], row[c], flip)
    }
  }

  mutating func pour(_ ink: inout BattleInk) {
    let order = cells.indices.sorted { cells[$0].key < cells[$1].key }
    ink.vertices.reserveCapacity(ink.vertices.count + cells.count * 3)
    for i in order {
      ink.vertices.append(cells[i].a)
      ink.vertices.append(cells[i].b)
      ink.vertices.append(cells[i].c)
    }
    cells.removeAll(keepingCapacity: true)
  }
}

private let abyss = SIMD3<Float>(0.010, 0.004, 0.030)
private let dusk = SIMD3<Float>(0.34, 0.12, 0.92)
private let orchid = SIMD3<Float>(1.0, 0.10, 0.62)
private let blood = SIMD3<Float>(0.92, 0.022, 0.040)

// MARK: - Stage

extension BattleInk {
  mutating func drawSpirit(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Spirit(beat) else { return false }
    guard !beat.missed, f.act == .punch ? f.hit < 37 : f.age < Spirit.length else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * f.side
    let p = f.cast()
    let base = root - near * p.position.x - axis * p.position.y - up * p.lift
    // Undo world(victim, [0, .52, 0]) so the scene stays on the turf.
    let q = f.receive()
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + q.yaw * f.side
    let forward = V(sin(yaw), 0, cos(yaw))
    let pivot = (up * cos(q.tilt) + forward * sin(q.tilt)) * 0.52
    let mark = target - pivot - near * q.position.x - axis * q.position.y - up * q.lift
    switch f.act {
    case .punch: shadowPunch(f, base, mark, axis, near, view)
    case .haunt: curse(f, base, mark, axis, near, view)
    case .burden: burden(f, base, axis, near, view)
    }
    return true
  }

  // A pool of shadow on the turf with slow arms of colour turning in it.
  private mutating func umbra(
    _ center: V, _ x: V, _ y: V, _ radius: Float, _ spin: Float, _ power: Float, _ tint: V
  ) {
    guard power > 0.01, radius > 0.01 else { return }
    let sides = 44
    let steps: [Float] = [0, 0.3, 0.52, 0.72, 0.87, 1]
    func cell(_ i: Int, _ j: Int) -> Vertex {
      let a = Float(i) * (2 * .pi / Float(sides))
      let r = steps[j]
      let ragged = 1 + 0.07 * sin(3 * a + spin) + 0.05 * sin(7 * a - 1.7 * spin)
      let arm = max(0, sin(3 * a - 8 * r + 2.2 * spin))
      let swirl = arm * arm * arm * arm * smooth(r, 0.15, 0.6)
      let rim = smooth(r, 0.62, 0.87)
      let rgb = V(0.017, 0.005, 0.046) + tint * (0.42 * swirl + 0.28 * rim)
      let alpha = power * (r == 1 ? 0 : 0.93 - 0.30 * rim)
      let p = center + (x * cos(a) + y * sin(a)) * (radius * r * ragged)
      return Vertex(position: p, color: C(rgb, alpha))
    }
    for j in 1..<steps.count {
      for i in 0..<sides {
        let a = cell(i, j - 1), b = cell(i + 1, j - 1), c = cell(i + 1, j), d = cell(i, j)
        vertices.append(contentsOf: j == 1 ? [a, c, d] : [a, b, c, c, d, a])
      }
    }
  }

  // Splits run out from a blow in jagged steps and glow until they close.
  private mutating func cracks(
    _ center: V, _ x: V, _ y: V, count: Int, reach: Float, grow: Float, seed: Float, _ power: Float, _ tint: V
  ) {
    guard grow > 0, power > 0.01 else { return }
    let up = V(0, 1, 0)
    for i in 0..<count {
      let k = Float(i) + seed
      let angle = Float(i) * (2 * .pi / Float(count)) + 0.5 * sin(k * 7.3)
      let span = reach * (0.62 + 0.38 * abs(sin(k * 4.1)))
      var line = [V]()
      for j in 0...7 {
        let u = Float(j) / 7
        let kink = angle + (j == 0 ? 0 : 0.30 * sin(k * 12.9 + Float(j) * 2.45))
        line.append(center + (x * cos(kink) + y * sin(kink)) * (span * min(u, grow)))
      }
      for layer in 0..<2 {
        let wide: Float = layer == 0 ? 0.040 : 0.017
        let c = layer == 0 ? C(0.02, 0.004, 0.035, 0.88 * power) : C(simd_min(tint * 1.1 + 0.05, V(repeating: 1)), power)
        for j in 1...7 {
          let a = line[j - 1], b = line[j]
          guard length_squared(b - a) > 0.000001 else { continue }
          let s = normalize(cross(b - a, up))
          let lift = up * (0.004 * Float(layer))
          let w = s * (wide * (1 - Float(j - 1) / 7)), v = s * (wide * (1 - Float(j) / 7))
          quad(a - w + lift, a + w + lift, b + v + lift, b - v + lift, c, c)
        }
      }
    }
  }

  // A thin broken pressure front in the plane of x and y.
  private mutating func front(
    _ center: V, _ x: V, _ y: V, _ lean: V, radius: Float, width: Float, turn: Float, _ tint: V, _ power: Float
  ) {
    guard power > 0.01 else { return }
    for i in 0..<3 {
      var line = [V](), widths = [V]()
      for j in 0...22 {
        let s = Float(j) / 22
        let a = turn + Float(i) * 2.094 + s * 1.72
        let n = x * cos(a) + y * sin(a)
        line.append(center + n * (radius * (1 + 0.05 * sin(3 * a))))
        widths.append((n + lean * 0.6) * (width * sin(.pi * s)))
      }
      strip(line, widths, C(tint, power), 1)
    }
  }

  // Splinters with two lit facets. Ballistic, tumbling, gone at the turf.
  private func splinters(
    _ forge: inout SpiritForge, _ center: V, _ drive: V, _ t: Float, count: Int, speed: Float, size: Float,
    floor: Float, _ dark: V, _ hot: V
  ) {
    let up = V(0, 1, 0)
    for i in 0..<count {
      let k = Float(i) + 1
      let time = t - 0.7 * Float(i % 3)
      let life = 15 + 9 * abs(sin(k * 3.7))
      guard time > 0, time < life else { continue }
      let a = k * 2.39996
      let dir = V(cos(a), 0.35 + 0.95 * abs(sin(k * 1.9)), sin(a)) + drive
      let pace = speed * (0.55 + 0.55 * abs(sin(k * 5.3)))
      let p = center + dir * (pace * 11 * (1 - exp(-time / 11))) - up * (0.0019 * time * time)
      guard p.y > floor else { continue }
      let u = time / life
      let s = size * (0.6 + 0.7 * abs(cos(k * 2.2))) * (1 - smooth(u, 0.55, 1))
      let turn = time * 0.34 + k
      let long = normalize(V(cos(turn), sin(turn * 1.3), sin(turn)))
      let wide = normalize(cross(long, V(sin(k), 0.3, cos(k))))
      let deep = cross(long, wide)
      let tip = Vertex(position: p + long * (s * 2.3), color: C(hot, 1))
      let tail = Vertex(position: p - long * (s * 1.5), color: C(dark, 1))
      let ring = [wide, deep, -wide, -deep].enumerated().map { j, d in
        Vertex(position: p + d * (s * 0.62), color: C(dark + (hot - dark) * (j % 2 == 0 ? 0.55 : 0.2), 1))
      }
      for j in 0..<4 {
        forge.face(ring[j], ring[(j + 1) % 4], tip)
        forge.face(ring[(j + 1) % 4], ring[j], tail)
      }
    }
  }

  // The sculpted hand. Knuckles catch the light, folds stay lit from inside.
  private func hand(
    _ forge: inout SpiritForge, _ center: V, _ x: V, _ y: V, _ z: V, _ size: V, burn: Float,
    _ rim: V, _ ember: V, _ glow: Float
  ) {
    let light = forge
    forge.solid(SpiritMesh.fist, x, y, z, burn: burn, hot: ember * 0.8 + 0.2) { v in
      let s = v * size
      return center + x * s.x + y * s.y + z * s.z
    } _: { n, heat, v in
      let skin = light.light(n, V(0.026, 0.009, 0.074), rim)
      return skin * (1 - 0.72 * heat) + ember * (heat * heat * glow)
    }
  }

  // Forearm: a tapering column of shadow, banded like twisted smoke, with
  // loose ribbons of it still winding on.
  private func forearm(
    _ forge: inout SpiritForge, _ from: V, _ bend: V, _ wrist: V, _ across: V, _ wide: Float, _ thin: Float,
    _ spin: Float, _ live: Float, _ rim: V, _ ember: V
  ) {
    guard live > 0.02 else { return }
    let light = forge
    func spine(_ u: Float) -> V {
      from * ((1 - u) * (1 - u)) + bend * (2 * u * (1 - u)) + wrist * (u * u)
    }
    func girth(_ u: Float) -> Float {
      let flare = (1 - u) * (1 - u)
      return live * (thin + (wide - thin) * flare + 0.035 * sin(.pi * u) + 0.012 * sin(9 * u - spin * 2))
    }
    forge.tube(18, 14, across: across) { ($0 == 1 ? wrist : spine($0), girth($0)) } _: { u, a, n in
      let band = max(0, sin(2 * a + 9 * u - 2 * spin))
      let streak = band * band * band * band * band
      let body = light.light(n, V(0.020, 0.007, 0.058), rim * 0.85)
      return C(simd_min(body + ember * (0.34 * streak * (0.35 + 0.65 * u)), V(repeating: 1)), 1)
    }
    for i in 0..<3 {
      let k = Float(i)
      forge.tube(20, 5, across: across, flat: 0.45) { u in
        let s = 0.04 + 0.92 * u
        let p = spine(s)
        let z = normalize(spine(min(1, s + 0.05)) - spine(max(0, s - 0.05)))
        let x = normalize(cross(z, across + V(0.01, 0.02, 0)))
        let a = 2.094 * k + 6.4 * u - spin * 1.6
        let out = girth(s) * 1.22 + 0.045 * live * (0.5 + 0.5 * sin(5 * u + k + spin))
        return (p + (x * cos(a) + cross(z, x) * sin(a)) * out, 0.032 * live * sin(.pi * u))
      } _: { u, _, n in C(light.light(n, abyss * 1.6 + ember * (0.22 * u), rim), 1) }
    }
  }
}

// MARK: - Shadow Punch

extension BattleInk {
  // Signed distance to the flat silhouette, y along the arm, palm at zero.
  private func silhouette(_ p: V2, _ clench: Float, _ creep: Float, _ tail: Float) -> Float {
    func bone(_ a: V2, _ b: V2, _ r: Float, _ s: Float) -> Float {
      let d = b - a
      let u = min(1, max(0, dot(p - a, d) / max(0.0001, dot(d, d))))
      return length(p - a - d * u) - r - (s - r) * u
    }
    func melt(_ a: Float, _ b: Float, _ k: Float) -> Float {
      let h = max(0, k - abs(a - b)) / k
      return min(a, b) - h * h * k * 0.25
    }
    var d = bone(V2(0, -0.10), V2(0, 0.06), 0.145, 0.155)
    let sway = 0.05 * sin(p.y * 3.1 + creep * 0.6)
    d = melt(d, bone(V2(sway, -tail), V2(0, -0.14), 0.15, 0.065), 0.10)
    for i in 0..<4 {
      let k = Float(i) - 1.5
      // The fingers walk: one pair plants while the other reaches.
      let step = 0.5 + 0.5 * sin(creep + (i % 2 == 0 ? 0 : .pi))
      let long = (0.34 - 0.035 * abs(k) + 0.10 * step) * (1 - clench) + 0.05 * clench
      let root = V2(k * 0.088, 0.13)
      let tip = root + V2(k * (0.085 + 0.02 * step) * (1 - clench), long)
      let mid = (root + tip) * 0.5 + V2(k * 0.024, 0)
      d = min(d, min(bone(root, mid, 0.047, 0.040), bone(mid, tip, 0.040, 0.012 + 0.035 * clench)))
    }
    let thumb = V2(-0.31 + 0.17 * clench, 0.13 - 0.02 * clench)
    return min(d, bone(V2(-0.10, -0.06), thumb, 0.062, 0.018 + 0.03 * clench))
  }

  private mutating func shadowPunch(_ f: Spirit, _ base: V, _ mark: V, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    let t = f.time
    let spin = 0.085 * (f.age + max(0, f.hit) * 2.2)
    var forge = SpiritForge(view)
    let strike = smooth(f.hit, 0, 2)
    // The pit opens just short of the feet, a shoulder to the near side.
    let pit = mark - axis * 0.62 + near * 0.20
    let floor = up * 0.075
    let face = mark - axis * 0.40 + near * 0.13 + up * 0.52
    let gone = smooth(t, 17, 27)

    // The shadow thickens under the caster, then pays out as an arm.
    let gather = smooth(f.age, 6, 34) * (1 - smooth(f.age, 66, 112)) * f.hold
    let home = smooth(t, 17, 24) * (1 - smooth(t, 25, 29))
    umbra(base + floor, axis, near, 0.56 + 0.30 * gather, spin, max(gather, 0.8 * home), dusk)

    let slide = smooth(f.age, 30, 98)
    let curl = smooth(f.age, 98, 116)
    let sink = smooth(f.age, 112, 126)
    let flat = smooth(f.age, 28, 40) * (1 - sink) * f.hold * (1 - strike)
    if flat > 0.01 {
      let start = base + axis * 0.42
      // Lurch forward on each pair of fingers rather than gliding.
      let walk = 0.30 * f.age
      let path = min(1, max(0, slide + 0.020 * sin(walk * 2) * sin(.pi * slide)))
      let palm = start + (pit - axis * 0.04 - start) * path + floor
      let lane = normalize(pit - start)
      let wide = cross(lane, up) * f.side
      let tail = min(1.05, length(palm - start) + 0.12)
      let step: Float = 0.044
      let rows = Int((tail + 0.96) / step), columns = 28
      var last = [Vertex]()
      for j in 0...rows {
        var row = [Vertex]()
        let y = 0.84 - Float(j) * step
        for i in 0...columns {
          let x = (Float(i) - Float(columns) / 2) * step
          let d = silhouette(V2(x, y) / 1.5, curl, walk, tail / 1.5) * 1.5
          let ink = 1 - smooth(d, -0.022, 0.020)
          let rim = ink * smooth(d, -0.055, -0.004)
          let fade = smooth(y, -tail, -tail + 0.45)
          let rgb = V(0.018, 0.006, 0.05) + dusk * (0.62 * rim)
          row.append(Vertex(position: palm + lane * y + wide * x, color: C(rgb, 0.93 * ink * fade * flat)))
        }
        if !last.isEmpty {
          for i in 0..<columns {
            let a = last[i], b = last[i + 1], c = row[i + 1], d = row[i]
            guard a.color.w + b.color.w + c.color.w + d.color.w > 0.01 else { continue }
            vertices.append(contentsOf: [a, b, c, c, d, a])
          }
        }
        last = row
      }
      bend(axis, C(palm + lane * 0.3, 0.42 * flat * sin(.pi * slide)))
    }

    // Under the target the fist closes and waits with its knuckles just out.
    let wait = smooth(f.age, 108, 126) * f.hold
    let pool = max(wait, strike) * (1 - smooth(t, 21, 31))
    let ready = max(wait, smooth(f.hit, 0, f.delay * 0.6))
    let breathe = sin(f.age * 0.16)
    umbra(
      pit + floor, axis, near, 0.30 + 0.24 * ready + 0.13 * strike * (1 - gone) + 0.014 * breathe, spin * 1.7, pool,
      dusk + (orchid - dusk) * strike)

    if ready > 0.02, gone < 1 {
      let launch = f.hit < 0 ? 0 : min(1, f.hit / f.delay)
      let rush = launch * launch
      let ride = smooth(t, 0, 9)
      let drop = smooth(t, 13, 27)
      let loaded = pit - up * (0.60 - 0.42 * ready - 0.022 * breathe)
      let top = face + up * 0.70 + axis * 0.32
      var palm = loaded + (face - axis * 0.10 - up * 0.04 - loaded) * rush
      palm += (top - face) * ride - up * (0.30 * drop) - axis * (0.10 * drop)
      // Come up through a corkscrew that stops dead on the chin.
      let lean = 0.30 + 0.40 * rush - 0.42 * ride
      let z = normalize(up * cos(lean) + axis * sin(lean))
      // The curled fingers and thumb end up facing the near sideline.
      let twist = 0.38 - 2.3 * (1 - rush) * launch + 0.30 * ride
      let palmward = near * cos(twist) - axis * sin(twist)
      let y = -normalize(palmward - z * dot(palmward, z))
      let x = cross(y, z)
      let squash = smooth(t, -0.5, 1) * (1 - smooth(t, 2, 6))
      let speed = 4 * rush * (1 - rush)
      let bulk = 0.80 * ready * (1 + 0.10 * squash)
      let size = V(bulk * (1 + 0.16 * squash), bulk * (1 + 0.12 * squash), bulk * (1 + 0.30 * speed - 0.17 * squash))
      let heat = 0.55 + 0.25 * breathe * (1 - rush) + 0.75 * rush * (1 - 0.6 * ride)
      let burn = smooth(t, 13, 25)
      let wrist = palm - z * (0.52 * size.z)
      if launch > 0 {
        let root = pit - up * 0.05
        let elbow = root + up * (0.45 * (wrist.y - root.y)) - axis * (0.24 * ride)
        forearm(
          &forge, root, elbow, wrist, near, 0.36, 0.215, spin * 2.2, 1 - smooth(t, 14, 24), dusk, orchid)
      }
      hand(&forge, palm, x, y, z, size, burn: burn, dusk, orchid, heat)
    }

    // Fingers of shadow lick up from the lip of the pit and get torn along.
    for i in 0..<7 {
      let k = Float(i)
      let rise = pool * (0.55 + 0.45 * sin(spin * 1.9 + k * 2.1)) * (1 + 1.5 * strike * (1 - smooth(t, 6, 18)))
      guard rise > 0.04 else { continue }
      let a = k * 0.8976 + 0.4 * spin
      let out = axis * cos(a) + near * sin(a)
      let turn = near * cos(a) - axis * sin(a)
      let light = forge
      forge.tube(11, 5, across: turn, flat: 0.5) { u in
        let curl = 0.10 * u * u * sin(spin * 2.4 + k)
        let p = pit + out * (0.43 + 0.09 * ready - 0.08 * u) + turn * (0.16 * u * u + curl) + up * (0.40 * u * rise)
        return (p, 0.055 * smooth(u, -0.1, 0.3) * (1 - u * u) * min(1, rise * 2))
      } _: { u, _, n in C(light.light(n, abyss * 1.5 + dusk * (0.28 * u), dusk), 1) }
    }

    if t >= 0 {
      let push = normalize(axis * 0.55 + up * 0.85)
      splinters(
        &forge, face, push * 0.55, t, count: 26, speed: 0.082, size: 0.043, floor: base.y + 0.02, abyss, V(0.95, 0.56, 1))
      // Pieces the hand loses as it comes apart stream back to their owner.
      for i in 0..<9 {
        let k = Float(i)
        let u = (t - 14 - 0.5 * k) / 10
        guard u > 0, u < 1 else { continue }
        let from = face + up * (0.60 + 0.13 * sin(k * 3)) + near * (0.16 * cos(k * 2.3))
        let to = base + axis * (0.25 + 0.1 * sin(k)) + near * (0.24 * sin(k * 1.7)) + up * 0.03
        func way(_ s: Float) -> V {
          let e = s * s * (3 - 2 * s)
          return from + (to - from) * e + up * (0.42 * sin(.pi * s) * (0.6 + 0.4 * sin(k))) + near * (0.18 * sin(.pi * s) * cos(k * 2.3))
        }
        let light = forge
        forge.tube(10, 5, across: near, flat: 0.6) { s in
          (way(max(0, u - 0.26 * (1 - s))), 0.046 * sin(.pi * min(1, 0.06 + s * 0.94)) * smooth(u, 0, 0.15) * (1 - smooth(u, 0.85, 1)))
        } _: { s, _, n in C(light.light(n, abyss * 1.4 + orchid * (0.45 * s * s), dusk), 1) }
      }
    }
    forge.pour(&self)

    let tint = C(0.72, 0.24, 1, 1)
    guard t >= 0 else {
      illuminate(Impact(tint: tint))
      if flat <= 0.01 { bend(axis, C(pit, 0.34 * ready)) }
      return
    }
    let impulse = normalize(axis * 0.5 + up)
    illuminate(Impact(source: C(face, t + 1), impulse: C(impulse, 1.12), tint: tint))
    let ring = smooth(t, 0, 13)
    let side = near, top = normalize(cross(impulse, near))
    front(face, side, top, impulse, radius: 0.24 + 0.86 * ring, width: 0.085 * (1 - ring), turn: 0.3 + ring, V(0.80, 0.36, 1), 1.3 * (1 - ring))
    let skirt = smooth(t, 0, 16)
    front(pit + up * 0.05, axis, near, up, radius: 0.4 + 0.95 * skirt, width: 0.075 * (1 - skirt), turn: 1.2 - skirt, V(0.55, 0.24, 1), 0.9 * (1 - skirt))
    // Three hard strokes across the point of contact for the frozen frames.
    let flash = 1 - smooth(t, 2, 8)
    if flash > 0 {
      for i in 0..<9 {
        let a = Float(i) * 0.698 + 0.2
        let d = side * cos(a) + top * sin(a) + impulse * 0.25
        let reach = (0.42 + 0.34 * abs(sin(Float(i) * 2.7))) * (0.55 + 0.45 * smooth(t, 0, 3))
        let w = normalize(cross(d, view)) * (0.052 * flash)
        strip([face + d * (0.16 + 0.3 * smooth(t, 1, 8)), face + d * (0.3 + reach)], [w, w * 0.2], C(1, 0.62, 1, flash), 2)
      }
    }
    bend(axis, C(pit, 0.9 * (1 - smooth(t, 6, 22))), C(mark + axis * (0.7 * skirt), 0.6 * (1 - skirt)))
  }
}

// MARK: - Curse, laid by a Ghost

extension BattleInk {
  // Square hand-forged shank, chamfered shoulder and a beaten head. Foot is
  // the point; the turf hides whatever has been driven under it.
  private func spike(
    _ forge: inout SpiritForge, _ tip: V, _ pole: V, _ x: V, _ y: V, _ size: Float, heat: Float, grow: Float
  ) {
    guard grow > 0.01 else { return }
    let light = forge
    func iron(_ n: V, _ h: Float) -> C {
      let worn = light.light(n, V(0.040, 0.034, 0.062), V(0.30, 0.22, 0.52))
      let face = pow(max(0, dot(n, normalize(light.view + V(-0.2, 1.1, 0)))), 9)
      let glow = heat * (1 - smooth(h, 0.05, 0.92))
      return C(simd_min(worn + V(0.40, 0.36, 0.52) * face + blood * glow, V(repeating: 1)), 1)
    }
    let s = size
    // Wide at the shoulder, so it reads as a coffin nail from any distance.
    forge.forge(
      tip, pole, x, y, sides: 4,
      [(0, 0.001), (0.16 * s, 0.034 * s), (0.50 * s, 0.062 * s), (0.86 * s, 0.086 * s), (0.90 * s, 0.115 * s)]
        .map { ($0.0, $0.1 * grow) }, iron)
    forge.forge(
      tip, pole, x, y, sides: 8,
      [(0.885 * s, 0.001), (0.89 * s, 0.158 * s), (0.945 * s, 0.172 * s), (0.995 * s, 0.135 * s), (1.01 * s, 0.001)]
        .map { ($0.0, $0.1 * grow) }, iron)
    // Three cut bands on the shank hold the glow.
    for i in 0..<3 {
      let h = s * (0.46 + 0.13 * Float(i))
      let r = (0.062 + 0.024 * (Float(i) * 0.13 / 0.36)) * s * 1.10 * grow
      forge.forge(tip, pole, x, y, sides: 4, [(h - 0.012 * s, r), (h + 0.012 * s, r)]) { n, _ in
        C(simd_min(blood * (0.45 + 0.75 * heat) + V(repeating: 0.10 * max(0, n.y)), V(repeating: 1)), 1)
      }
    }
  }

  private mutating func curse(_ f: Spirit, _ base: V, _ mark: V, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    let t = f.age
    let spin = t * 0.075
    let c = f.clock
    let floor = up * 0.075
    var forge = SpiritForge(view)
    let hole = base + axis * 1.14 + near * 0.62
    let grave = mark - axis * 0.42 + near * 0.66

    // The caster's shadow leans out past its feet to meet the nail.
    let spill = smooth(t, 6, 40) * (1 - smooth(t, 236, 262))
    umbra(base + axis * (0.62 * spill) + near * (0.32 * spill) + floor, axis, near, 0.62 + 0.36 * spill, spin, spill, blood * 0.75 + dusk * 0.2)

    // Four chops of descent, one hammer hand.
    let depths: [Float] = [0.10, 0.34, 0.58, 0.82]
    var sunk = depths[0] * smooth(t, 44, 52)
    var last: Float = -1, swing: Float = 0, blow: Float = 0
    for (i, b) in Spirit.blows.enumerated() {
      sunk += (depths[i + 1] - depths[i]) * smooth(t, b - 0.5, b + 2)
      let raise = smooth(t, b - 24, b - 6)
      let slam = smooth(t, b - 5, b)
      swing = max(swing, raise * (1 - slam))
      if t >= b { last = b; blow = Spirit.force[i] }
    }
    let nail: Float = 1.0
    let form = smooth(t, 22, 42)
    let leave = smooth(t, 226, 246)
    let hover = 0.55 * (1 - smooth(t, 44, 52))
    let jar = last < 0 ? 0 : sin((t - last) * 1.9) * exp(-(t - last) * 0.24) * 0.035
    let pole = normalize(up + axis * (0.10 + jar) - near * 0.05)
    let turn = 0.5 + 2.6 * (1 - form)
    let nx = normalize(cross(pole, axis) * cos(turn) + axis * sin(turn))
    let ny = cross(pole, normalize(nx - pole * dot(nx, pole)))
    let point = hole - pole * (sunk * nail) + up * hover
    let pulse = last < 0 ? 0.25 : 0.35 + exp(-(t - last) * 0.13)
    if form > 0, leave < 1 {
      spike(&forge, point + up * (0.25 * (1 - form)) - up * (0.35 * leave), pole, nx, ny, nail, heat: pulse, grow: form)
    }

    // The fist from Shadow Punch, turned pinky down to serve as a mallet.
    let summon = smooth(t, 40, 56)
    let vanish = smooth(t, 152, 170)
    if summon > 0, vanish < 1 {
      let head = point + pole * (1.01 * nail)
      let size: Float = 0.52
      let lean = 0.85 * swing
      let x = normalize(-up * cos(lean) + axis * sin(lean))
      let z = normalize(axis * cos(lean) + up * sin(lean))
      let y = cross(z, x) * (dot(cross(z, x), near) > 0 ? -1 : 1)
      let kick = last < 0 ? 0 : arcs(t - last, 0, 9) * 0.05
      let palm = head + up * (0.40 * size + 0.62 * swing + kick) - axis * (0.10 + 0.24 * swing)
      let wrist = palm - z * (0.62 * size)
      let from = base + axis * 0.34 + near * 0.52 - up * 0.04
      let bow = (from + wrist) * 0.5 + up * (0.40 + 0.22 * swing) - axis * 0.20 + near * 0.10
      let live = summon * (1 - vanish)
      forearm(&forge, from, bow, wrist, near, 0.23, 0.128, spin * 2, live, dusk, blood)
      hand(
        &forge, palm, x, y, z, V(repeating: size * (0.4 + 0.6 * summon)), burn: max(1 - summon, vanish), dusk, blood,
        0.55 + 0.6 * pulse)
    }

    // Each blow splits the shadow a little further.
    for (i, b) in Spirit.blows.enumerated() where t >= b {
      let grow = 1 - exp(-(t - b) * 0.42)
      let glow = (0.40 + 0.60 * exp(-(t - b) * 0.05)) * (1 - smooth(t, 216, 244))
      cracks(hole + up * 0.092, axis, near, count: 5, reach: 0.36 + 0.24 * Float(i), grow: grow, seed: Float(i) * 3.7, glow, blood)
      splinters(
        &forge, hole + up * 0.12, .zero, t - b, count: 9 + 4 * i, speed: 0.045 + 0.012 * Float(i), size: 0.028, floor: base.y + 0.02, abyss,
        V(1, 0.42, 0.36))
    }

    spirit(&forge, t, base, mark, hole, grave, axis, near)

    // It goes to ground in the victim's shadow and the nail comes up after
    // it, already driven. A curse stays after its caster looks away.
    let doom = smooth(t, 206, 232) * (1 - smooth(t, 254, 273))
    umbra(mark + near * 0.12 + floor, axis, near, 0.50 + 0.36 * doom, -spin * 1.6, doom, blood)
    let drop = smooth(t, 231, 240)
    if t > 228 {
      let fade = smooth(t, 256, 273)
      let p = normalize(up - axis * 0.16 + near * 0.10)
      let a = normalize(cross(p, near)), b = cross(p, a)
      let height = 1.05 * (1 - drop * drop) - 0.52
      let shake = sin((t - 240) * 1.7) * exp(-max(0, t - 240) * 0.22) * 0.03 * drop
      spike(
        &forge, grave + p * (height * 0.86) + axis * shake, p, normalize(a + b), normalize(b - a), 0.86, heat: 1.0 - 0.4 * fade,
        grow: smooth(t, 228, 234) * (1 - fade))
    }
    if t >= 240 {
      cracks(grave + up * 0.092, axis, near, count: 7, reach: 0.62, grow: 1 - exp(-(t - 240) * 0.4), seed: 9, 1 - smooth(t, 252, 272), blood)
      splinters(&forge, grave + up * 0.08, .zero, t - 240, count: 12, speed: 0.045, size: 0.026, floor: base.y + 0.02, abyss, V(1, 0.42, 0.36))
    }
    forge.pour(&self)

    let tint = C(1, 0.12, 0.22, 1)
    let struck = t >= 240 ? 240 : last
    let place = t >= 240 ? grave : hole
    if struck >= 0, t - struck < 26 {
      let h = t - struck
      let power = t >= 240 ? 0.7 : blow
      let ring = smooth(h, 0, 17)
      illuminate(Impact(source: C(place + up * 0.10, h + 1), impulse: C(up, 0.34 * power), tint: tint))
      front(place + up * 0.05, axis, near, up, radius: 0.12 + 0.95 * power * ring, width: 0.08 * (1 - ring), turn: struck, V(1, 0.20, 0.30), 1.2 * (1 - ring))
      bend(axis, C(place, 0.8 * power * (1 - ring)))
    } else {
      illuminate(Impact(tint: tint))
      bend(axis, C(soul(t, mark, hole, grave, axis, near), 0.45 * c.envelope(.announce, 168, 196, 214, 236)))
    }
  }

  private func arcs(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // One continuous flight: out of the hole, a long look, down the lane, once
  // and a half around the victim and into the ground at its feet.
  private func soul(_ t: Float, _ mark: V, _ hole: V, _ grave: V, _ axis: V, _ near: V) -> V {
    let up = V(0, 1, 0)
    let climb = smooth(t, 154, 176)
    let float = sin(t * 0.13)
    let perch = hole + up * (-0.65 + 1.80 * climb + 0.035 * float * climb) - axis * (0.10 * climb) + near * (0.05 * sin(t * 0.11))
    let dive = smooth(t, 188, 212)
    let entry = mark - axis * 0.86 + near * 0.66 + up * 0.92
    if t < 212 {
      return perch + (entry - perch) * dive + up * (0.34 * sin(.pi * dive)) - near * (0.18 * sin(.pi * dive))
    }
    let u = min(1, (t - 212) / 22)
    let ease = u * (1.3 - 0.3 * u)
    // Start at the caster's side and pass between victim and camera first.
    let a = ease * (2 * .pi + 1.0)
    let r = 0.86 - 0.10 * u
    let ring = mark + (-axis * cos(a) + near * sin(a)) * r + near * (0.66 * (1 - u)) + up * (0.92 - 0.34 * u)
    let sink = smooth(u, 0.80, 1)
    return ring + (grave - up * 0.55 - ring) * sink
  }

  private func spirit(
    _ forge: inout SpiritForge, _ t: Float, _ base: V, _ mark: V, _ hole: V, _ grave: V, _ axis: V, _ near: V
  ) {
    guard t > 153, t < 252 else { return }
    let up = V(0, 1, 0)
    let light = forge
    func path(_ s: Float) -> V { soul(s, mark, hole, grave, axis, near) }
    let show = smooth(t, 153, 170)
    let rush = smooth(t, 186, 200)
    let size = (0.44 + 0.26 * show) * (1 - 0.28 * smooth(t, 206, 222)) * (1 - smooth(t, 233, 238))
    let center = path(t)
    let heading = path(t + 1.5) - path(t - 1.5)
    let gaze = normalize(axis * 0.62 + forge.view * 0.95)
    // Bank along the flight without tipping the face at the sky.
    let level = V(heading.x, heading.y * 0.45, heading.z)
    let fly = length_squared(level) > 0.0001 ? normalize(level) : gaze
    let seen = V(forge.view.x, forge.view.y * 0.5, forge.view.z)
    var z = normalize(gaze * (1 - rush) + fly * rush + seen * (0.85 * rush * (1 - 0.35 * smooth(t, 214, 224))))
    let nod = 0.16 * sin(t * 0.13 + 1) * (1 - rush)
    z = normalize(z + up * nod)
    let x = normalize(cross(up + axis * 0.05, z))
    let y = cross(z, x)
    let gape = 0.25 + 0.85 * smooth(t, 176, 190)
    let lit = V(0.40, 0.25, 0.92)

    // The body is where the head has been, a cloak narrowing to a thread.
    let lag: Float = 30
    let neck = center - z * (0.36 * size) - y * (0.14 * size)
    let hang = 1 - rush
    func cloak(_ u: Float) -> V {
      let trail = path(t - lag * u)
      let droop = center - up * (1.25 * u) - z * (0.24 * sin(2.4 * u)) + x * (0.10 * sin(4 * u - t * 0.12) * u)
      let low = V(droop.x, max(droop.y, hole.y - 0.25), droop.z)
      let p = trail * (1 - 0.75 * hang) + low * (0.75 * hang) - z * (0.42 * size * hang)
      let blend = smooth(u, 0, 0.18)
      return neck + (p - neck) * blend
    }
    if size > 0.03 || t < 252 {
      let girth = max(size, 0.30 * (1 - smooth(t, 240, 252)))
      forge.tube(26, 12, across: x) { u in
        let fold = 1 + 0.13 * sin(15 * u - t * 0.3)
        return (cloak(u), girth * 0.46 * (0.36 + 0.98 * sin(.pi * min(1, u * 1.7 + 0.05))) * (1 - 0.26 * rush) * (1 - u) * fold)
      } _: { u, a, n in
        let pleat = max(0, sin(5 * a + 6 * u))
        let body = light.light(n, V(0.022, 0.011, 0.064) * (0.45 + 1.2 * pleat), lit * (0.9 - 0.4 * u))
        return C(simd_min(body + blood * (0.30 * smooth(u, 0.55, 1)), V(repeating: 1)), 1)
      }
      // Torn hems stream off the back of the cloak.
      for i in 0..<5 {
        let k = Float(i)
        forge.tube(14, 5, across: y, flat: 0.4) { u in
          let s = 0.14 + 0.13 * k + 0.44 * u
          let p = cloak(min(1, s))
          let a = k * 1.257 + 0.6 * sin(t * 0.08 + k)
          let out = girth * (0.30 * (1 - 0.1 * k) + 0.62 * u) * (1 - s * 0.5)
          let wave = 0.10 * sin(6 * u - t * 0.24 + k * 2) * u
          return (p + (x * cos(a) + y * sin(a)) * out - up * (0.10 * u * hang) + x * wave, 0.15 * girth * (1 - u * u))
        } _: { u, _, n in C(light.light(n, V(0.018, 0.009, 0.050), lit * 0.8), 1) }
      }
    }
    guard size > 0.03 else { return }

    // Fangs hang into the light and part with the jaw.
    let drop = 0.22 * gape * 0.75
    for i in 0..<8 {
      let upper = i < 4
      let k = Float(i % 4) - 1.5
      let across = k * (upper ? 0.062 : 0.052)
      let root = V(across, upper ? -0.225 + 0.012 * k * k : -0.505 - drop + 0.014 * k * k, 0.345 - 0.018 * k * k)
      let long = (abs(k) > 1 ? Float(0.085) : 0.125) * (upper ? -1 : 0.8)
      forge.tube(4, 5, across: z) { u in
        let q = root + V(-across * 0.15 * u, long * u, 0.025 * u)
        return (center + (x * q.x + y * q.y + z * q.z) * size, 0.027 * size * (1 - u * 0.97))
      } _: { _, _, n in C(light.light(n, V(0.42, 0.34, 0.46), V(0.5, 0.4, 0.7)), 1) }
    }

    // Long arms held open while it looms, both reaching once it lunges.
    for s: Float in [-1, 1] {
      let reach = rush
      let sway = sin(t * 0.14 + s) * 0.10
      let shoulder = neck + x * (s * 0.30 * size) - y * (0.16 * size)
      let open = x * (s * 1.02) - y * (0.12 - sway) + z * 0.46
      let grab = z * 1.42 + x * (s * 0.42) - y * (0.22 + sway)
      let palm = shoulder + (open * (1 - reach) + grab * reach) * size
      let elbow = (shoulder + palm) * 0.5 + (x * (s * 0.28) + y * (0.30 - 0.2 * reach)) * size
      func limb(_ u: Float) -> V {
        shoulder * ((1 - u) * (1 - u)) + elbow * (2 * u * (1 - u)) + palm * (u * u)
      }
      forge.tube(12, 8, across: y) { u in (limb(u), size * (0.135 - 0.075 * u + 0.03 * smooth(u, 0.8, 1))) } _: {
        _, _, n in C(light.light(n, V(0.022, 0.011, 0.062), lit), 1)
      }
      let dir = normalize(palm - elbow)
      let span = normalize(cross(dir, y + x * 0.2))
      let curl = normalize(cross(span, dir)) * (dot(cross(span, dir), y) > 0 ? -1 : 1)
      for i in 0..<4 {
        let k = Float(i) - 1.5
        let flex = 0.18 + 0.10 * sin(t * 0.17 + k) + 0.10 * (1 - reach)
        forge.tube(8, 6, across: span) { u in
          let p = palm + (dir * (0.44 * u) + span * (k * (0.075 + 0.13 * u)) + curl * (flex * u * u)) * size
          return (p, size * 0.052 * (1 - u * u * 0.96))
        } _: { u, _, n in
          C(simd_min(light.light(n, V(0.024, 0.012, 0.066), lit) + V(0.55, 0.34, 0.52) * smooth(u, 0.45, 1), V(repeating: 1)), 1)
        }
      }
    }

    let flicker = 0.86 + 0.14 * sin(t * 0.9)
    forge.solid(SpiritMesh.face, x, y, z, burn: 1 - smooth(t, 153, 160), hot: blood) { v in
      var q = v
      if q.y < -0.22 { q.y -= (-0.22 - q.y) * gape * 0.75 }
      return center + (x * q.x + y * q.y + z * q.z) * size
    } _: { n, heat, v in
      let bone = light.light(n, V(0.030, 0.014, 0.082) * (1 + 0.9 * smooth(v.y, -0.2, 0.5)), lit)
      // Deeper into the sockets burns brighter.
      let depth = smooth(0.44 - v.z, 0.03, 0.22)
      let fire = (blood * (0.35 + 0.75 * depth) + V(0.25, 0.34, 0.05) * (depth * depth * depth)) * flicker
      // A burnt lip separates the hollows from the mask.
      let lip = 4 * heat * (1 - heat)
      return (bone + (fire - bone) * heat) * (1 - 0.85 * lip)
    }
  }
}

// MARK: - Curse, carried by anyone else

extension BattleInk {
  private mutating func burden(_ f: Spirit, _ base: V, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    let t = f.age
    let floor = up * 0.075
    var forge = SpiritForge(view)
    let light = forge
    let shade = smooth(t, 6, 34) * (1 - smooth(t, 226, 258))
    let power = f.clock.envelope(.announce, 160, 168, 200, 246)
    umbra(base + floor, axis, near, 0.62 + 0.34 * shade + 0.20 * power, t * 0.06, shade, blood * (0.55 + 0.45 * power))

    // One long chain feeds out of the shadow and wraps from the feet up. It
    // cinches twice, heats from the anchor and lets go all at once.
    let links = 62
    let snap = t - 161
    let feed = smooth(t, 20, 74)
    let first = smooth(t, 66, 71), second = smooth(t, 94, 99)
    let radius: Float = 1.06 - 0.12 * first - 0.12 * second
    let heat = smooth(t, 112, 160)
    let tremble = heat * 0.012
    func wind(_ s: Float) -> V {
      // Both ends run down into the turf and pin the coil there.
      let a = s * (2 * .pi * 2.15) + 0.9
      let ends = smooth(s, 0, 0.10) * (1 - smooth(s, 0.92, 1))
      let height = -0.10 + (0.32 + 0.74 * s - 0.05 * first - 0.06 * second) * ends
      let sag = 0.05 * sin(a * 2 + 1) * (1 - 0.7 * second)
      let r = radius * (1 + 0.10 * (1 - ends))
      return base + (axis * cos(a) + near * sin(a)) * r + up * (height + sag * ends + tremble * sin(t * 2.1 + s * 40))
    }
    if feed > 0, snap < 26 {
      for i in 0..<links {
        let k = Float(i)
        let s = k / Float(links - 1)
        guard s <= feed else { break }
        var p = wind(s)
        let z0 = normalize(wind(min(1, s + 0.008)) - wind(max(0, s - 0.008)))
        var z = z0
        let out = normalize(V(p.x - base.x, 0.001, p.z - base.z))
        var x = normalize(cross(z, out))
        var size: Float = 1
        if snap > 0 {
          // Every second link bursts; the rest are flung with it.
          let speed = 0.075 + 0.055 * abs(sin(k * 2.7))
          let fly = 10 * (1 - exp(-snap / 10))
          p += out * (speed * fly) + up * ((0.055 + 0.05 * abs(sin(k * 4.3))) * snap - 0.0050 * snap * snap)
          let roll = simd_quatf(angle: snap * (0.20 + 0.16 * sin(k)), axis: normalize(V(sin(k), 0.4, cos(k * 1.7))))
          z = roll.act(z)
          x = roll.act(x)
          size = 1 - smooth(snap, 14 + 6 * abs(sin(k)), 26)
          guard p.y > base.y - 0.04, size > 0.02 else { continue }
        }
        let y = cross(z, x)
        let flat = i.isMultiple(of: 2) ? x * 0.92 + y * 0.38 : y * 0.92 - x * 0.38
        let wave = smooth(heat * 1.5 - s * 0.5, 0, 0.75)
        let cool = snap > 0 ? 1 - smooth(snap, 9, 20) : 1
        let glow = wave * wave * cool
        forge.tube(12, 6, across: cross(z, flat), closed: true) { u in
          let a = u * 2 * .pi
          let c = cos(a), q = sin(a)
          return (p + (z * (0.108 * c) + flat * (0.058 * q)) * size, 0.0235 * size)
        } _: { _, _, n in
          let face = pow(max(0, dot(n, normalize(view + V(-0.2, 1.1, 0)))), 8)
          let iron = light.light(n, V(0.034, 0.029, 0.046), V(0.22, 0.17, 0.34)) + V(0.34, 0.31, 0.40) * (face * (1 - glow))
          let hot = V(0.80, 0.030, 0.012) + V(0.20, 0.27, 0.035) * (glow * max(0, n.y))
          return C(simd_min(iron + (hot - iron) * glow, V(repeating: 1)), 1)
        }
      }
    }

    // Strength comes up red through the same splits the weight opened.
    for (i, b) in [Float(70), 98].enumerated() where t >= b {
      let grow = 1 - exp(-(t - b) * 0.35)
      let glow = (0.30 + 0.35 * heat + 0.7 * power + 0.4 * exp(-(t - b) * 0.08)) * (1 - smooth(t, 222, 252))
      cracks(base + up * 0.092, axis, near, count: 7, reach: 1.0 + 0.32 * Float(i), grow: grow, seed: Float(i) * 5.3, min(1, glow), blood)
    }
    // Broad bands tear loose from the turf and climb past the
    // shoulders on staggered turns, lit from the edge that leads.
    for i in 0..<8 {
      let k = Float(i)
      let u = (t - 160 - 3.6 * k) / 44
      guard u > 0, u < 1 else { continue }
      let head = 1.42 * (1 - (1 - u) * (1 - u))
      let phase = k * 2.51
      func coil(_ s: Float) -> V {
        let a = phase + 5.6 * s
        let r = 1.04 + 0.13 * sin(3 * s + k) + 0.26 * max(0, s - 0.62)
        return base + (axis * cos(a) + near * sin(a)) * r + up * (1.62 * s - 0.05)
      }
      forge.tube(34, 6, across: up, flat: 0.34) { q in
        let s = max(0, head - 0.72 * (1 - q))
        let taper = q * sqrt(max(0, 1 - q)) * 2.6
        let life = smooth(u, 0, 0.12) * (1 - smooth(u, 0.72, 1))
        return (coil(s), (0.050 - 0.003 * k) * taper * life * (1 + 0.16 * sin(11 * q - t * 0.4)))
      } _: { q, _, n in
        let core = V(0.05, 0.002, 0.010) + V(0.72, 0.020, 0.018) * smooth(q, 0.05, 0.75) + V(0.28, 0.22, 0.02) * smooth(q, 0.72, 0.98)
        return C(light.light(n, core, V(1, 0.15, 0.05)), 1)
      }
    }
    splinters(&forge, base + up * 0.5, .zero, snap, count: 28, speed: 0.105, size: 0.034, floor: base.y + 0.02, V(0.10, 0.02, 0.05), V(1, 0.50, 0.22))
    forge.pour(&self)

    let tint = C(1, 0.10, 0.12, 1)
    let last: Float = t >= 161 ? 161 : t >= 98 ? 98 : t >= 70 ? 70 : -1
    guard last > 0, t - last < 28 else {
      illuminate(Impact(tint: tint))
      bend(axis, C(base, 0.25 * shade))
      return
    }
    let h = t - last
    let burst = last == 161
    let ring = smooth(h, 0, burst ? 22 : 15)
    illuminate(
      Impact(source: C(base + up * (burst ? 0.5 : 0.1), h + 1), impulse: C(up, burst ? 0.85 : 0.38), tint: tint))
    let size: Float = burst ? 1.75 : 0.65
    front(base + up * 0.06, axis, near, up, radius: 0.55 + size * ring, width: (burst ? 0.13 : 0.08) * (1 - ring), turn: last + ring, V(1, 0.10, 0.06), 1.5 * (1 - ring))
    if burst {
      front(base + up * 0.55, axis, near, up, radius: 0.6 + 1.1 * ring, width: 0.10 * (1 - ring), turn: 2 - ring, V(1, 0.30, 0.18), 1.1 * (1 - ring))
    }
    bend(axis, C(base, (burst ? 1 : 0.6) * (1 - ring)))
  }
}
