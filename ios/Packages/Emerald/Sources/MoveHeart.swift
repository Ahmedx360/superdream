import simd

// Attract and Taunt. Both are status moves, so the cartridge never writes HP
// and every cue sits on the announcement clock. Local x runs toward the near
// sideline and y along the attack lane.
private struct Heart {
  // Attract
  static let kiss: Float = 64
  static let land: Float = 104
  static let close: Float = 130
  static let beats: [Float] = [135, 145, 159]
  static let pop: Float = 171
  // Taunt
  static let wag: Float = 44
  static let wagPeriod: Float = 17
  static let curls: [Float] = [104, 119]
  static let flick: Float = 139
  static let bonk: Float = 147
  static let vanish: Float = 170

  let love: Bool
  let side, time: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "attract": love = true
    case "taunt": love = false
    default: return nil
    }
    side = beat.side
    time = beat.age * (215 / beat.statusDuration)
  }

  static func bump(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  // A quick swell with a slower release, the shape of one heartbeat.
  static func thump(_ t: Float, _ at: Float, _ tail: Float = 13) -> Float {
    bump(t, at - 3, at + 1, at + 2, at + tail)
  }
  static func hop(_ t: Float, _ a: Float, _ span: Float) -> Float {
    let u = min(1, max(0, (t - a) / span))
    return 4 * u * (1 - u)
  }
  // Finger angle about the wrist. Snap to each side, then rest there.
  static func swing(_ t: Float) -> Float {
    let live = bump(t, wag - 6, wag + 4, 90, 99)
    return live * tanh(2.3 * sin((t - wag) * (2 * .pi / wagPeriod))) * 0.47
  }

  func cast() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = time
    if love {
      // Rock hip to hip with the two chest beats, breathe in, blow the kiss
      // off the toes, then watch it loop away with the head on one side.
      let coy = Self.bump(t, 3, 17, 44, 58)
      let sway = sin((t - 3) * (.pi / 17)) * coy
      let lub = Self.thump(t, 28) + 1.2 * Self.thump(t, 40)
      let breath = Self.bump(t, 42, 55, 57, 65)
      let blow = Self.bump(t, 57, 66, 74, 92)
      let watch = Self.bump(t, 76, 98, 150, 186)
      let cheer = Self.hop(t, 131, 13) + 0.6 * Self.hop(t, 146, 11)
      let plant = Self.bump(t, 142, 146, 147, 153) + Self.bump(t, 155, 159, 160, 170)
      p.position.x = 0.095 * sway - 0.05 * watch
      p.position.y = -0.13 * breath + 0.19 * blow + 0.05 * watch
      p.yaw = 0.27 * sway - 0.21 * breath + 0.12 * blow - 0.15 * watch
      p.tilt = -0.15 * breath + 0.21 * blow - 0.05 * watch
      p.action.x = 0.055 * lub + 0.11 * plant + 0.07 * breath
      p.action.y = 0.24 * lub + 0.82 * blow + 0.35 * cheer
      p.action.z = 0.115 * sway + 0.10 * watch * (0.7 + 0.3 * sin(t * 0.15))
      p.lift = 0.032 * lub + 0.075 * Self.hop(t, 58, 14) + 0.125 * cheer
      p.flash = 0.11 * lub + 0.12 * blow
    } else {
      // Show the target a cold shoulder, look back over it, then rock
      // against each wag of the finger. Puff up as the flick lands.
      let snub = Self.bump(t, 3, 20, 27, 41)
      let whip = Self.bump(t, 32, 42, 45, 56)
      let smug = Self.bump(t, 36, 50, 158, 186)
      let rock = Self.swing(t - 2) / 0.47
      var pull: Float = 0
      for c in Self.curls { pull += Self.bump(t, c - 6, c + 2, c + 3, c + 12) }
      let snap = Self.bump(t, 134, 140, 142, 155)
      let shrug = Self.hop(t, 160, 12) + 0.55 * Self.hop(t, 173, 9)
      let settle = Self.bump(t, 180, 185, 186, 196)
      p.position.x = -0.05 * snub + 0.055 * rock
      p.position.y = -0.12 * snub + 0.10 * whip + 0.07 * smug - 0.075 * pull + 0.09 * snap
      p.yaw = -0.92 * snub + 0.24 * whip - 0.13 * rock - 0.10 * smug
      p.tilt = -0.09 * snub + 0.15 * whip - 0.10 * smug - 0.07 * pull + 0.20 * snap
      p.action.x = 0.12 * whip + 0.07 * pull + 0.11 * settle
      p.action.y = 0.28 * smug + 0.32 * snap
      p.action.z = -0.075 * rock + 0.05 * snub
      p.lift = 0.05 * whip + 0.085 * shrug
      p.flash = 0.07 * snap
    }
    return grounded(p)
  }

  func receive() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = time
    if love {
      // Follow the loop with the head, take the kiss on the nose, then ride
      // up on the toes with each beat of the frame before the knees go.
      let look = Self.bump(t, 70, 84, 98, 106)
      let peck = Self.bump(t, 102, 106, 107, 122)
      let float = Self.bump(t, 112, 130, 160, 174)
      var beat: Float = 0
      for (i, b) in Self.beats.enumerated() { beat += (0.8 + 0.25 * Float(i)) * Self.thump(t, b) }
      let burst = Self.bump(t, 168, 173, 175, 188)
      let swoon = Self.bump(t, 160, 178, 190, 211)
      let reel = sin((t - 164) * 0.196) * swoon
      let sink = Self.bump(t, 183, 191, 193, 205)
      p.position.y = 0.17 * peck - 0.05 * look - 0.10 * float - 0.13 * swoon
      p.position.x = 0.11 * reel + 0.03 * sin(t * 0.11) * float
      p.yaw = 0.20 * look * sin((t - 72) * 0.17) + 0.18 * peck + 0.16 * reel
      p.tilt = -0.19 * peck - 0.05 * float - 0.055 * beat + 0.10 * swoon
      p.action.x = 0.12 * peck - 0.035 * beat + 0.18 * sink
      p.action.y = 0.45 * float + 0.35 * beat
      p.action.z = 0.145 * reel + 0.045 * sin(t * 0.11) * float
      p.lift = 0.12 * Self.hop(t, 103, 13) + 0.045 * float + 0.075 * beat + 0.11 * burst
      p.flash = 0.21 * peck + 0.10 * beat + 0.20 * burst
    } else {
      // Three small twitches, two stamps, then the lid comes off.
      let wait = Self.bump(t, 46, 60, 92, 104)
      let twitch = wait * max(0, sin((t - Self.wag - 5) * (4 * .pi / Self.wagPeriod)))
      let one = Self.hop(t, 107, 9) + Self.hop(t, 122, 9)
      let stamp = Self.bump(t, 114, 117, 118, 124) + Self.bump(t, 129, 132, 133, 139)
      let hit = Self.bump(t, 146, 149, 150, 159)
      let boil = Self.bump(t, 149, 158, 179, 194)
      let shake = sin(t * 1.52) * boil
      let leap = Self.hop(t, 152, 12)
      let slam = Self.bump(t, 162, 165, 166, 174)
      let glare = Self.bump(t, 108, 134, 188, 211)
      let huff = Self.bump(t, 184, 191, 192, 203)
      p.position.y = 0.10 * hit - 0.13 * glare * (1 - hit) - 0.05 * slam
      p.position.x = 0.032 * shake + 0.03 * (Self.bump(t, 107, 112, 113, 118) - Self.bump(t, 122, 127, 128, 133))
      p.yaw = 0.06 * twitch + 0.055 * shake
      p.tilt = -0.05 * twitch - 0.24 * hit + 0.13 * glare * (1 - hit) + 0.07 * slam - 0.05 * huff
      p.action.x = 0.05 * twitch + 0.15 * stamp + 0.21 * slam + 0.08 * hit + 0.07 * huff
      p.action.y = 0.55 * leap + 0.35 * boil
      p.action.z = 0.04 * shake + 0.05 * twitch
      p.lift = 0.11 * one + 0.25 * leap
      p.flash = 0.06 * stamp + 0.20 * hit + 0.07 * slam
    }
    return grounded(p)
  }

  // Field pitches and banks about the floor. Keep the low toes above it.
  private func grounded(_ pose: Pose) -> Pose {
    var p = pose
    let toe = max(0.32 * sin(p.tilt), -0.30 * sin(p.tilt)) + 0.2 * abs(sin(p.action.z))
    p.lift += 0.62 * max(0, toe * (1 + 0.31 * p.action.x))
    return p
  }
}

extension BattleBeat {
  func poseHeart(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Heart(self) else { return false }
    if missed && !casting { return true }
    let m = casting ? f.cast() : f.receive()
    let axis = casting ? forward : -forward
    let near = V2(-axis.y, axis.x) * side
    p.position += near * m.position.x + axis * m.position.y
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.lift += m.lift
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    return true
  }
}

// MARK: - Solids

// Ink reads the actors' depth but never writes its own. Gather every lit
// triangle, drop the ones facing away and paint from the back.
private struct HeartKiln {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  enum Glaze { case ruby, blush, cream, glove, cuff, vein, steam, soot, ember, turf }
  struct Chip {
    let a, b, c: BattleInk.Vertex
    let depth: Float
  }
  let view: V
  let half: V
  static let sun = simd_normalize(V(-0.42, 0.82, 0.38))
  var chips = [Chip]()

  init(_ view: V) {
    self.view = view
    half = normalize(view + Self.sun)
    chips.reserveCapacity(6000)
  }

  // Lacquer: a wide key, a tight window highlight, light bleeding through
  // the shaded side, and a dark contour that matches the actors' linework.
  func shade(_ n: V, _ g: Glaze, _ heat: Float = 0) -> C {
    let key = smooth(dot(n, Self.sun), -0.62, 0.92)
    let facing = max(0, dot(n, view))
    let line = 1 - smooth(facing, 0.10, 0.42)
    let shine = smooth(dot(n, half), 0.945, 0.992)
    let sheen = smooth(dot(n, half), 0.62, 0.98)
    let bounce = smooth(-n.y, 0.1, 0.9) * (1 - line)
    var c: V
    switch g {
    case .ruby:
      c = V(0.33, 0.004, 0.045) + V(0.62, 0.035, 0.14) * key + V(0.05, 0.16, 0.24) * sheen
      c += V(0.30, 0.03, 0.11) * bounce + V(0.35, 0.85, 0.80) * shine
      c = c * (1 - 0.66 * line)
    case .blush:
      c = V(0.62, 0.055, 0.17) + V(0.38, 0.22, 0.28) * key + V(0, 0.18, 0.18) * sheen
      c += V(0.10, 0.05, 0.09) * bounce + V(0.1, 0.55, 0.5) * shine
      c = c * (1 - 0.58 * line)
    case .cream:
      c = V(0.70, 0.36, 0.30) + V(0.30, 0.50, 0.44) * key + V(repeating: 0.2) * shine
      c = c * (1 - 0.45 * line)
    case .glove:
      c = V(0.38, 0.28, 0.44) + V(0.66, 0.68, 0.46) * smooth(key, 0.05, 0.85) + V(repeating: 0.08) * sheen
      c += V(0.10, 0.07, 0.02) * bounce
      c += (V(0.055, 0.016, 0.09) - c) * (0.92 * line)
    case .cuff:
      c = V(0.052, 0.012, 0.10) + V(0.20, 0.045, 0.29) * key + V(0.30, 0.20, 0.36) * shine
      c += V(0.50, 0.10, 0.04) * (line * key)
    case .vein:
      c = V(0.45, 0.006, 0.008) + V(0.55, 0.075, 0.024) * key + V(0, 0.13, 0.05) * sheen
      c += V(0.1, 0.75, 0.55) * shine
      c = c * (1 - 0.74 * line)
    case .steam:
      c = V(0.52, 0.47, 0.62) + V(0.62, 0.64, 0.50) * key
      c = c * (1 - 0.40 * line)
    case .soot:
      c = V(0.040, 0.012, 0.075) + V(0.12, 0.050, 0.19) * key + V(0.20, 0.07, 0.10) * line
    case .ember:
      c = V(1, 0.20, 0.02) + V(0, 0.50, 0.12) * key + V(0, 0.25, 0.6) * shine
    case .turf:
      c = V(0.055, 0.12, 0.012) + V(0.32, 0.44, 0.045) * key
    }
    c += (V(1, 0.42, 0.50) - c) * heat
    return C(simd_clamp(c, .zero, V(repeating: 1)), 1)
  }

  mutating func face(_ a: BattleInk.Vertex, _ b: BattleInk.Vertex, _ c: BattleInk.Vertex) {
    let area = cross(b.position - a.position, c.position - a.position)
    guard dot(area, view) > 1e-9 else { return }
    chips.append(Chip(a: a, b: b, c: c, depth: dot(a.position + b.position + c.position, view)))
  }

  // A rounded section along a Catmull-Rom path. `flat` presses the section
  // along the transported reference.
  mutating func tube(
    _ path: [V], _ radii: [Float], _ ref: V, _ glaze: Glaze, cuts: Int = 10, steps: Int = 4,
    flat: Float = 1, heat: Float = 0
  ) {
    guard path.count > 1, radii.count == path.count else { return }
    let last = path.count - 1
    func at(_ s: Float) -> (V, Float) {
      let i = min(last - 1, max(0, Int(s)))
      let u = s - Float(i)
      let b = path[i], c = path[i + 1]
      let a = i > 0 ? path[i - 1] : b * 2 - c
      let d = i + 2 <= last ? path[i + 2] : c * 2 - b
      let m = (c - a) * 0.5, n = (d - b) * 0.5
      let k = u * u * (3 - 2 * u), v = 1 - u
      return (b + (c - b) * k + m * (v * v * u) - n * (u * u * v), radii[i] + (radii[i + 1] - radii[i]) * u)
    }
    var x = ref
    var row = [BattleInk.Vertex](), old = row
    let count = last * steps
    for j in 0...count {
      let s = Float(j) / Float(steps)
      let (p, r) = at(s)
      let ahead = at(min(Float(last), s + 0.06)), back = at(max(0, s - 0.06))
      let run = ahead.0 - back.0
      guard length_squared(run) > 1e-12 else { continue }
      let z = normalize(run)
      x -= z * dot(x, z)
      if length_squared(x) < 1e-6 { x = cross(z, abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)) }
      x = normalize(x)
      let y = cross(z, x)
      let slope = max(-2.5, min(2.5, (ahead.1 - back.1) / length(run)))
      row.removeAll(keepingCapacity: true)
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let n = normalize(x * (cos(a) / flat) + y * sin(a) - z * slope)
        row.append(.init(
          position: p + (x * (cos(a) * flat) + y * sin(a)) * r, color: shade(n, glaze, heat)))
      }
      if !old.isEmpty {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          face(old[i], old[k], row[k])
          face(row[k], row[i], old[i])
        }
      }
      old = row
    }
  }

  // Bead-ended limb: ease the radius closed at either tip.
  mutating func limb(
    _ path: [V], _ width: Float, _ tip: Float, _ ref: V, _ glaze: Glaze, open: Bool = false
  ) {
    guard let a = path.first, let z = path.last, path.count > 2 else { return }
    var p = path, r = [Float]()
    for i in path.indices { r.append(width + (tip - width) * Float(i) / Float(path.count - 1)) }
    let end = normalize(z - path[path.count - 2])
    for u: Float in [0.5, 0.82, 0.97, 1.0] {
      p.append(z + end * (tip * u))
      r.append(tip * max(0.001, sqrt(1 - u * u)))
    }
    if !open {
      let start = normalize(a - path[1])
      for u: Float in [0.6, 0.95] {
        p.insert(a + start * (width * u), at: 0)
        r.insert(width * sqrt(1 - u * u), at: 0)
      }
    }
    tube(p, r, ref, glaze, cuts: 12, steps: 3)
  }

  mutating func puff(_ p: V, _ r: Float, _ glaze: Glaze, _ seed: Float = 0, fine: Int = 9) {
    guard r > 0.003 else { return }
    var old = [BattleInk.Vertex](), row = old
    let cuts = fine + 4
    for j in 0...fine {
      let b = Float(j) * (.pi / Float(fine))
      row.removeAll(keepingCapacity: true)
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts)) + seed
        let n = V(cos(a) * sin(b), cos(b), sin(a) * sin(b))
        let lump = 1 + 0.10 * sin(5 * n.x + seed) * cos(4 * n.z - seed) + 0.06 * sin(7 * n.y)
        row.append(.init(position: p + n * (r * lump), color: shade(n, glaze)))
      }
      if j > 0 {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          face(old[i], row[k], old[k])
          face(old[i], row[i], row[k])
        }
      }
      old = row
    }
  }

  // Two pyramids on a pinched waist: sparks, clods and grass chips.
  mutating func shard(_ p: V, _ long: V, _ wide: V, _ glaze: Glaze) {
    guard length_squared(long) > 1e-9, length_squared(wide) > 1e-9 else { return }
    let deep = normalize(cross(long, wide)) * (length(wide) * 0.8)
    let ring = [wide, deep, -wide, -deep]
    for tip in [long, -long] {
      for i in 0..<4 {
        let a = ring[i], b = ring[(i + 1) % 4]
        var n = normalize(cross(b - a, tip - a))
        let out = dot(n, a + b + tip) > 0
        if !out { n = -n }
        let c = shade(n, glaze)
        let x = BattleInk.Vertex(position: p + a, color: c)
        let y = BattleInk.Vertex(position: p + b, color: c)
        let z = BattleInk.Vertex(position: p + tip, color: c)
        if out { face(x, y, z) } else { face(y, x, z) }
      }
    }
  }

  // MARK: The heart itself

  // (x² + 9/4 z² + y² − 1)³ = x²y³ + 9/80 z²y³, solved once along each ray.
  // The gradient gives true normals through the cleft and the keel.
  struct Cast {
    let columns: Int
    let rows: Int
    var points = [V]()
    var normals = [V]()
    init(_ columns: Int, _ rows: Int) {
      self.columns = columns
      self.rows = rows
      func field(_ p: V) -> Float {
        let q = p.x * p.x + 2.25 * p.z * p.z + p.y * p.y - 1
        return q * q * q - (p.x * p.x + 0.1125 * p.z * p.z) * p.y * p.y * p.y
      }
      for j in 0...rows {
        // Crowd rows toward the cleft, where the lobes turn over fastest.
        let v = Float(j) / Float(rows)
        let b = Float.pi * (v - 0.10 * sin(2 * .pi * v))
        for i in 0..<columns {
          let a = Float(i) * (2 * .pi / Float(columns))
          let ray = V(sin(b) * cos(a), cos(b), sin(b) * sin(a))
          var lo: Float = 0, hi: Float = 1.8
          for _ in 0..<26 {
            let m = (lo + hi) * 0.5
            if field(ray * m) < 0 { lo = m } else { hi = m }
          }
          let p = ray * lo
          let e: Float = 0.012
          var g = V(
            field(p + V(e, 0, 0)) - field(p - V(e, 0, 0)),
            field(p + V(0, e, 0)) - field(p - V(0, e, 0)),
            field(p + V(0, 0, e)) - field(p - V(0, 0, e)))
          if length_squared(g) < 1e-14 { g = ray }
          points.append(p)
          normals.append(normalize(g))
        }
      }
    }
  }
  static let hero = Cast(44, 30)
  static let charm = Cast(20, 14)

  // `size` is half the height. Stretch keeps the volume.
  mutating func heart(
    _ p: V, _ across: V, _ up: V, _ size: Float, _ glaze: Glaze, stretch: Float = 1,
    heat: Float = 0
  ) {
    guard size > 0.004 else { return }
    let y = normalize(up)
    let x = normalize(across - y * dot(across, y))
    let z = cross(x, y)
    let mold = size > 0.17 ? Self.hero : Self.charm
    let wide = 1 / sqrt(stretch)
    var skin = [BattleInk.Vertex]()
    skin.reserveCapacity(mold.points.count)
    for i in mold.points.indices {
      let q = mold.points[i], m = mold.normals[i]
      let n = normalize(x * (m.x / wide) + y * (m.y / stretch) + z * (m.z / wide))
      skin.append(.init(
        position: p + (x * (q.x * wide) + y * (q.y * stretch) + z * (q.z * wide * 1.12)) * size,
        color: shade(n, glaze, heat)))
    }
    for j in 0..<mold.rows {
      for i in 0..<mold.columns {
        let k = (i + 1) % mold.columns
        let a = skin[j * mold.columns + i], b = skin[j * mold.columns + k]
        let c = skin[(j + 1) * mold.columns + k], d = skin[(j + 1) * mold.columns + i]
        face(a, b, c)
        face(c, d, a)
      }
    }
  }

  mutating func fire(_ ink: inout BattleInk) {
    chips.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * chips.count)
    for c in chips {
      ink.vertices.append(c.a)
      ink.vertices.append(c.b)
      ink.vertices.append(c.c)
    }
  }
}

// Undo the live poses so launches and detached debris stay in the meadow.
private struct HeartStage {
  typealias V = BattleInk.V
  let base, mark, axis, near, view, right: V
  let up = V(0, 1, 0)
  let caster, victim: Pose

  init(_ f: Heart, _ root: V, _ target: V, _ axis: V, _ view: V, _ right: V) {
    self.axis = axis
    self.view = view
    self.right = right
    near = cross(axis, up) * f.side
    let p = f.cast(), q = f.receive()
    caster = p
    victim = q
    base = root - near * p.position.x - axis * p.position.y - up * p.lift
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + q.yaw * f.side
    let forward = V(sin(yaw), 0, cos(yaw))
    let pivot = up * (0.52 * cos(q.tilt)) + forward * (0.52 * sin(q.tilt))
    mark = target - pivot - near * q.position.x - axis * q.position.y - up * q.lift
  }
  func ride(_ p: Pose) -> V { near * p.position.x + axis * p.position.y + up * p.lift }
}

extension BattleInk {
  mutating func drawHeart(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Heart(beat) else { return false }
    guard !beat.missed, f.time < 213 else { return true }
    let stage = HeartStage(f, root, target, axis, view, right)
    var kiln = HeartKiln(view)
    if f.love {
      attract(f.time, stage, &kiln)
    } else {
      taunt(f.time, stage, &kiln)
    }
    kiln.fire(&self)
    return true
  }

  // MARK: - Attract

  // One lazy loop on the way over, then a drop onto the nose.
  private func kissPath(_ t: Float, _ s: HeartStage) -> V {
    let from = s.base + s.axis * 0.92 + s.up * 0.84 + s.near * 0.26
    let to = s.mark - s.axis * 0.74 + s.up * 0.84 + s.near * 0.22
    let u = min(1, max(0, (t - Heart.kiss) / (Heart.land - Heart.kiss)))
    let turn = 2 * Float.pi * smooth(u, 0.12, 0.86)
    let ring: Float = 0.30
    let glide = from + (to - from) * smooth(u, 0, 1) + s.up * (0.34 * sin(.pi * u))
    return glide + s.axis * (ring * sin(turn)) + s.up * (ring * (1 - cos(turn)))
      + s.near * (0.16 * sin(turn))
  }

  // The heart outline that closes around the target. Zero at the keel, one
  // at the cleft, on either side.
  private func frame(_ u: Float, _ sign: Float) -> (Float, Float) {
    let a = Float.pi * (1 - u)
    let s = sin(a)
    let x = 16 * s * s * s
    let y = 13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)
    return (sign * x / 16, (y + 17) / 29)
  }

  private mutating func attract(_ t: Float, _ s: HeartStage, _ kiln: inout HeartKiln) {
    let up = s.up
    let rose = C(1, 0.20, 0.40, 1)
    var lit = Impact(tint: rose)
    let chest = s.mark + s.ride(s.victim) + up * 0.62

    // The heart buds at the breast and jumps a size with each beat.
    if t > 14 && t < Heart.land + 3 {
      let grow = 0.075 * smooth(t, 14, 25) + 0.055 * smooth(t, 25, 30) + 0.055 * smooth(t, 37, 42)
        + 0.045 * smooth(t, 46, 58)
      let beat = Heart.thump(t, 28) + 1.2 * Heart.thump(t, 40)
      let hold = s.base + s.ride(s.caster) + s.axis * 0.92 + up * 0.84 + s.near * 0.26
      let sent = smooth(t, 58, Heart.kiss)
      let p = t < Heart.kiss ? hold + (kissPath(Heart.kiss, s) - hold) * sent : kissPath(t, s)
      let squash = Heart.bump(t, Heart.land - 1, Heart.land + 1, Heart.land + 2, Heart.land + 4)
      let size = grow * (1 + 0.16 * beat) * (1 - smooth(t, Heart.land, Heart.land + 3))
      let speed = kissPath(t + 1, s) - kissPath(t - 1, s)
      let fly = Heart.bump(t, Heart.kiss, Heart.kiss + 8, 96, Heart.land)
      let lean = atan2(dot(speed, s.right), 0.16) * 0.55 * fly
      let y = up * cos(lean) + s.right * sin(lean)
      let turn = 0.42 * sin(t * 0.085) + 0.5 * fly * sin((t - Heart.kiss) * 0.16)
      let x = s.right * cos(turn) + cross(up, s.right) * sin(turn)
      kiln.heart(p, x, y, size, .ruby, stretch: 1 + 0.10 * fly - 0.24 * squash, heat: 0.10 * beat)
      glint(p + (up * 0.5 - s.right * 0.45) * size + s.view * size, 0.10 * beat + 0.09 * fly, s, rose)
      if t > 26 && t < 62 {
        let at: Float = t < 38 ? 27 : 39
        let ring = (t - at) / 21
        if ring > 0 && ring < 1 { ripple(s.base + s.axis * 0.6, ring, 0.72, s, rose) }
      }
      bend(s.axis, C(V(p.x, max(s.base.y + 0.1, p.y - 0.45), p.z), 0.35 * fly))
      satin(t, s, &kiln)
    }
    if t >= Heart.land + 3 && t < Heart.land + 24 { satin(t, s, &kiln) }

    // A spray of candy off the lips as the kiss leaves, and off the nose.
    for (at, from, dir, n) in [
      (Heart.kiss, kissPath(Heart.kiss, s), s.axis, 8),
      (Heart.land, kissPath(Heart.land, s), -s.axis, 11),
    ] {
      for i in 0..<n {
        let k = Float(i)
        let u = (t - at - 0.6 * k.truncatingRemainder(dividingBy: 4)) / (27 + 7 * sin(3 * k))
        guard u > 0, u < 1 else { continue }
        let a = 2.4 * k
        let out = dir * (0.35 + 0.3 * sin(5 * k)) + up * (0.55 * sin(a)) + s.near * (0.55 * cos(a))
        let p = from + out * (u * (2 - u) * 0.95) + up * (0.26 * u * u)
        let size = (0.045 + 0.022 * abs(cos(4 * k))) * smooth(u, 0, 0.16) * (1 - smooth(u, 0.6, 1))
        let spin = 0.6 * sin(k + 5 * u)
        kiln.heart(
          p, s.right, up + s.right * spin, size, i % 3 == 0 ? .cream : i % 3 == 1 ? .blush : .ruby)
      }
    }

    // Both ends race up from under the paws, meet in the cleft and hold.
    let draw = smooth(t, Heart.land + 3, Heart.close)
    let fold = smooth(t, 163, Heart.pop)
    var beat: Float = 0
    for b in Heart.beats { beat += Heart.thump(t, b, 11) }
    if draw > 0.01 && fold < 0.995 {
      let size = (1 + 0.095 * beat) * (1 - fold)
      let foot = s.mark + up * 0.035 + s.near * 0.05
      let middle = V(foot.x, s.mark.y + 0.80, foot.z)
      func place(_ u: Float, _ sign: Float) -> V {
        let (x, y) = frame(u, sign)
        let p = foot + s.right * (0.97 * x) + up * (1.80 * y)
        let pull = middle + (chest - middle) * fold
        // Bow the lobes forward so the frame reads round, not cut from wire.
        return pull + (p - middle) * size + s.near * (0.16 * sin(.pi * u) * size)
      }
      let head = draw
      let width = (0.066 + 0.022 * beat) * (1 - 0.35 * fold)
      for sign: Float in [-1, 1] {
        var path = [V](), radii = [Float]()
        let n = 30
        for i in 0...n {
          let u = head * Float(i) / Float(n)
          path.append(place(u, sign))
          let taper = draw < 1 ? 1 - 0.55 * smooth(Float(i) / Float(n), 0.8, 1) : 1
          radii.append(width * taper * (0.80 + 0.32 * sin(.pi * u)))
        }
        let heat = 0.08 * beat + 0.34 * Heart.bump(t, 127, 131, 132, 141)
        kiln.tube(path, radii, s.near, .ruby, cuts: 10, steps: 2, heat: min(0.6, heat))
        // A bright bead of light keeps lapping the glass.
        var glow = [V](), edge = [V]()
        let lap = draw < 1 ? head : (0.024 * (t - Heart.close)).truncatingRemainder(dividingBy: 1.25)
        for i in 0...14 {
          let u = min(1, max(0, lap - 0.24 * (1 - Float(i) / 14)))
          glow.append(place(u, sign) + s.view * 0.07)
          let q = place(min(1, u + 0.02), sign) - place(max(0, u - 0.02), sign)
          let w = cross(q, s.view)
          edge.append(length_squared(w) > 1e-9 ? normalize(w) * (0.085 * sin(.pi * Float(i) / 14)) : .zero)
        }
        strip(glow, edge, C(1, 0.38, 0.50, 0.85 * (1 - fold)), 1)
        if draw < 0.999 {
          let p = place(head, sign)
          let d = p - place(max(0, head - 0.03), sign)
          kiln.heart(p, s.right, length_squared(d) > 1e-8 ? d : up, 0.115, .blush)
        }
      }
      let meet = Heart.bump(t, 126, 131, 132, 143)
      if meet > 0 { glint(place(1, 1) + s.view * 0.12, 0.42 * meet, s, C(1, 0.55, 0.62, 1)) }
    }

    // Hearts well up out of the grass around the target on the beats.
    for i in 0..<18 {
      let k = Float(i)
      let u = (t - 113 - 2.9 * k) / (36 + 8 * sin(2 * k))
      guard u > 0, u < 1 else { continue }
      let a = 2.39996 * k + 1.1 * u
      let r = 0.70 + 0.20 * sin(3.7 * k) - 0.12 * u
      let p = s.mark + (s.axis * cos(a) + s.near * sin(a)) * r + up * (0.05 + 1.32 * u * (0.6 + 0.4 * u))
      let size = (0.052 + 0.026 * abs(sin(4 * k))) * smooth(u, 0, 0.14) * (1 - smooth(u, 0.78, 1))
      let rock = 0.35 * sin(9 * u + k)
      kiln.heart(
        p, s.right * cos(rock) + s.view * sin(rock), up + s.right * rock, size * (1 + 0.14 * beat),
        i % 4 == 0 ? .cream : i % 4 == 2 ? .ruby : .blush)
    }
    for (i, b) in Heart.beats.enumerated() where t > b && t < b + 21 {
      ripple(s.mark, (t - b) / 21, 0.95 + 0.14 * Float(i), s, rose)
      lit = Impact(
        source: C(chest - s.axis * 0.2, t - b + 1), impulse: C(up, 0.30 + 0.09 * Float(i)), tint: rose)
    }
    if t > Heart.land && t < Heart.land + 24 {
      lit = Impact(
        source: C(kissPath(Heart.land, s), t - Heart.land + 1), impulse: C(s.axis, 0.42), tint: rose)
    }

    // The frame snaps shut on the breast and comes out as a fountain.
    let h = t - Heart.pop
    if h > -1 {
      if h < 34 {
        lit = Impact(source: C(chest, max(0, h) + 1), impulse: C(up, 0.62), tint: rose)
        ripple(s.mark, max(0, h) / 26, 1.45, s, rose)
      }
      glint(chest + s.view * 0.42 + up * 0.1, 0.62 * Heart.bump(h, -1, 2, 3, 12), s, C(1, 0.45, 0.55, 1))
      let from = s.mark + up * 0.72
      for i in 0..<24 {
        let k = Float(i)
        let life = 30 + 9 * abs(sin(3.1 * k))
        let u = (h - 0.25 * (k / 3).rounded(.down)) / life
        guard u > 0, u < 1 else { continue }
        let a = 2.39996 * k
        let out = (s.right * cos(a) + s.view * (0.6 * sin(a))) * (0.40 + 0.75 * abs(cos(2.3 * k)))
        let rise = 0.70 + 1.0 * abs(sin(1.7 * k))
        var p = from + out * (1 - (1 - u) * (1 - u)) * 1.25 + up * (rise * u * 1.9 - 2.35 * u * u)
        p.y = max(s.mark.y + 0.05, p.y)
        let size = (0.058 + 0.050 * abs(sin(5.3 * k))) * smooth(u, 0, 0.10) * (1 - smooth(u, 0.70, 1))
        let spin = 1.4 * u * (i.isMultiple(of: 2) ? 1 : -1) + 0.3 * sin(k)
        let face = 0.5 * sin(8 * u + k)
        kiln.heart(
          p, s.right * cos(face) + s.view * sin(face), up * cos(spin) + s.right * sin(spin), size,
          i % 5 == 0 ? .cream : i.isMultiple(of: 2) ? .ruby : .blush, stretch: 1 + 0.25 * (1 - u))
      }
      // Three stay behind to circle the dizzy head, then let go.
      let stay = smooth(h, 3, 13)
      for i in 0..<3 {
        let k = Float(i)
        let leave = smooth(h, 27 + 3 * k, 40 + k)
        let a = h * 0.155 + k * 2.0944
        let p = s.mark + s.ride(s.victim) - s.axis * 0.26 + up * (1.36 + 0.05 * sin(h * 0.3 + k) + 0.42 * leave)
          + (s.right * cos(a) + s.near * sin(a)) * (0.44 * stay * (1 - 0.3 * leave))
        kiln.heart(
          p, s.right * cos(a * 0.5) + s.view * (0.5 * sin(a * 0.5)), up + s.right * (0.25 * cos(a)),
          0.098 * stay * (1 - leave), i == 0 ? .ruby : .blush)
      }
    }
    illuminate(lit)
    if t > Heart.close {
      let power = max(0.5 * beat, 0.62 * Heart.bump(h, -2, 3, 6, 24))
      // The turf needs a heading with some run along the ground.
      bend(s.axis, C(s.mark + up * 0.1, power), C(s.mark + s.right * 0.6 + up * 0.1, 0.6 * power),
        C(s.mark - s.right * 0.6 + up * 0.1, 0.6 * power))
    }
  }

  // Two satin tails, lined in cream. Sample the flight itself, so the bow
  // hangs in the air exactly where the heart looped.
  private mutating func satin(_ t: Float, _ s: HeartStage, _ kiln: inout HeartKiln) {
    let end = min(t - 1.5, Heart.land)
    let start = max(Heart.kiss, t - 25)
    guard end > start + 1 else { return }
    let age = smooth(t, Heart.kiss, Heart.kiss + 10)
    for tail in 0..<2 {
      let sign: Float = tail == 0 ? 1 : -1
      var old: (V, V, V, Float)?
      for j in 0...44 {
        let u = Float(j) / 44
        let time = start + (end - start) * u
        let p = kissPath(time, s)
        let d = kissPath(time + 0.5, s) - kissPath(time - 0.5, s)
        let z = length_squared(d) > 1e-9 ? normalize(d) : s.axis
        let twist = sign * (0.75 + 0.62 * sin(6.5 * u - t * 0.13 + sign))
        let n = normalize(cross(z, s.view + s.up * 0.02))
        let side = n * cos(twist) + s.view * sin(twist)
        let drift = (1 - u) * (1 - u)
        let c = p + n * (sign * 0.052 * (0.3 + drift)) - s.up * (0.10 * drift)
          + s.view * (0.03 * sign)
        let w = 0.056 * sin(.pi * min(1, 0.06 + 0.94 * u)) * age * (tail == 0 ? 1 : 0.72)
        let row = (c - side * w, c + side * w, normalize(cross(side, z)), u)
        if let q = old, w > 0.0005 {
          let front = dot(cross(q.1 - q.0, row.0 - q.0), s.view) > 0
          let glaze: HeartKiln.Glaze = front ? .blush : .cream
          func tint(_ n: V) -> C { kiln.shade(dot(n, s.view) < 0 ? -n : n, glaze) }
          let a = Vertex(position: q.0, color: tint(q.2)), b = Vertex(position: q.1, color: tint(q.2))
          let c = Vertex(position: row.1, color: tint(row.2)), d = Vertex(position: row.0, color: tint(row.2))
          if front {
            kiln.face(a, b, c)
            kiln.face(a, c, d)
          } else {
            kiln.face(b, a, d)
            kiln.face(b, d, c)
          }
        }
        old = row
      }
    }
  }

  // A thin heart-shaped wave runs out through the grass tips.
  private mutating func ripple(_ p: V, _ u: Float, _ span: Float, _ s: HeartStage, _ tint: C) {
    guard u > 0, u < 1 else { return }
    let r = span * (0.16 + 0.84 * u * (2 - u))
    for sign: Float in [-1, 1] {
      var points = [V](), widths = [V]()
      for i in 0...22 {
        let (x, y) = frame(Float(i) / 22, sign)
        let out = s.right * x + s.near * (0.62 - 1.24 * y)
        points.append(p + out * r + s.up * (0.075 + 0.05 * sin(.pi * u)))
        widths.append((out * 0.55 + s.up * 0.45) * (0.125 * (1 - u) + 0.02))
      }
      strip(points, widths, C(tint.x, tint.y, tint.z, (1 - u) * 0.95), 1)
    }
  }

  private mutating func glint(_ p: V, _ size: Float, _ s: HeartStage, _ tint: C) {
    guard size > 0.004 else { return }
    let up = cross(s.view, s.right)
    for (d, w, r) in [(s.right, up, Float(1)), (up, s.right, 0.82)] {
      strip([p - d * (size * r), p, p + d * (size * r)], [.zero, w * (size * 0.12), .zero], tint, 1)
    }
  }

  // MARK: - Taunt

  private mutating func taunt(_ t: Float, _ s: HeartStage, _ kiln: inout HeartKiln) {
    let up = s.up
    let ember = C(1, 0.27, 0.05, 1)
    var lit = Impact(tint: ember)
    let place = s.base + s.axis * 0.98 + s.near * 0.30 + up * 1.22
    glove(t, place, s, &kiln)

    // Off the fingernail, into the brow.
    let brow = s.mark + up * 0.94 - s.axis * 0.50 + s.near * 0.16
    let tip = place + s.axis * 0.74 + up * 0.26
    let u = (t - Heart.flick) / (Heart.bonk - Heart.flick)
    if u > 0 && u < 1.5 {
      let v = min(1, u)
      let p = tip + (brow - tip) * v + up * (0.22 * v * (1 - v))
      let back = tip + (brow - tip) * max(0, u - 0.55) + up * (0.22 * v * (1 - v))
      let fade = 1 - smooth(u, 1, 1.5)
      strip([back, (back + p) * 0.5, p], [.zero, up * 0.05, .zero], C(1, 0.42, 0.08, 1.2 * fade), 1)
      if u < 1 {
        star(p, 0.15, t * 0.5, s, &kiln)
      }
    }
    let h = t - Heart.bonk
    if h > 0 && h < 16 {
      star(brow + s.view * 0.25, 0.42 * Heart.bump(h, 0, 2.5, 4, 11), 0.35 + h * 0.05, s, &kiln)
    }

    // The mark pops on each beckon, then the flick blows it open.
    let crown = s.mark + s.ride(s.victim) * 0.8 + up * 1.66 + s.near * 0.56 - s.axis * 0.38
    let small = 0.17 * Heart.bump(t, 106, 110, 111, 121) + 0.24 * Heart.bump(t, 120, 124, 126, 146)
    let full = 0.36 * smooth(t, Heart.bonk, Heart.bonk + 5) * (1 - smooth(t, 190, 203))
    let over = 0.13 * Heart.bump(t, Heart.bonk, Heart.bonk + 5, Heart.bonk + 6, Heart.bonk + 14)
    let throb = 1 + 0.12 * max(0, sin((t - Heart.bonk) * 0.42)) * smooth(t, 156, 162)
    let size = (small * (1 - smooth(t, 146, 150)) + full + over) * throb
    vein(crown, size, 0.10 * sin(t * 0.9) * Heart.bump(t, 149, 153, 172, 184), s, &kiln)

    // Kettle steam from both ears. It curls up and thins as the lid settles.
    for i in 0..<22 {
      let k = Float(i)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let age = t - 151 - 1.45 * k
      let u = age / 25
      guard u > 0, u < 1 else { continue }
      let ear = s.mark + s.ride(s.victim) * 0.5 + up * 0.96 + s.right * (0.20 * sign) - s.axis * 0.36
      let run = 1 - (1 - u) * (1 - u)
      let p = ear + s.right * (sign * (0.12 + 0.62 * run)) + up * (0.16 * run + 0.52 * u * u)
        + s.near * (0.10 * sin(4 * k)) + up * (0.035 * sin(3 * k))
      let r = (0.045 + 0.105 * run) * smooth(u, 0, 0.10) * (1 - smooth(u, 0.56, 1))
      kiln.puff(p, r, .steam, k)
    }
    for sign: Float in [-1, 1] {
      let jet = Heart.bump(t, 150, 154, 176, 185)
      if jet > 0 {
        let ear = s.mark + s.ride(s.victim) * 0.5 + up * 0.97 + s.right * (0.22 * sign) - s.axis * 0.36
        let dir = normalize(s.right * sign + up * 0.22)
        let w = cross(dir, s.view) * (0.055 * jet)
        strip([ear, ear + dir * 0.2, ear + dir * (0.52 + 0.06 * sin(t))], [w * 0.5, w, .zero], C(0.8, 0.85, 1, 0.8 * jet), 1)
      }
    }

    // Each stamp shoves a ring of turf outward. The landing kicks clods.
    let stamps: [(Float, Float)] = [(115, 0.5), (130, 0.65), (164, 1.25)]
    var front = C.zero
    for (n, (at, power)) in stamps.enumerated() {
      let age = t - at
      guard age > 0, age < 32 else { continue }
      let ring = age / 24
      if ring < 1 {
        tremor(s.mark, ring, 0.65 + 0.55 * power, power, s, ember)
        front = C(s.mark + up * 0.08, power * 0.75 * (1 - ring))
      }
      if n == 2 && age < 26 {
        lit = Impact(source: C(s.mark + up * 0.12, age + 1), impulse: C(up, 0.85), tint: ember)
      }
      let count = n == 2 ? 20 : 9
      for i in 0..<count {
        let k = Float(i) + Float(n) * 3.3
        let v = age / (17 + 7 * abs(sin(3 * k)))
        guard v < 1 else { continue }
        let a = 2.39996 * k
        let out = s.axis * cos(a) + s.near * sin(a)
        let rise = (0.20 + 0.42 * abs(sin(1.9 * k))) * power
        let p = s.mark + out * (0.30 + (0.28 + 0.36 * power) * v) + up * (0.05 + 4 * rise * v * (1 - v))
        let r = (0.030 + 0.022 * abs(cos(5 * k))) * (0.7 + 0.4 * power) * (1 - smooth(v, 0.75, 1))
        let spin = 8 * v + k
        let long = out * cos(spin) + up * sin(spin)
        kiln.shard(p, long * (r * 1.7), cross(up, out) * r, .turf)
      }
    }
    if h > 0 && h < 17 {
      lit = Impact(source: C(brow, h + 1), impulse: C(s.axis, 0.62), tint: ember)
    }
    illuminate(lit)
    let gust = Heart.bump(t, Heart.flick, Heart.bonk, Heart.bonk + 2, Heart.bonk + 14)
    let puffed = Heart.bump(t, 22, 32, 36, 52)
    bend(s.axis, front, C(brow - up * 0.6, 0.45 * gust), C(place - up * 0.7, 0.4 * puffed))
  }

  private mutating func tremor(
    _ p: V, _ u: Float, _ span: Float, _ power: Float, _ s: HeartStage, _ tint: C
  ) {
    let r = span * (0.2 + 0.8 * u * (2 - u))
    for part in 0..<4 {
      var points = [V](), widths = [V]()
      for i in 0...12 {
        let f = Float(i) / 12
        let a = (Float(part) + 0.08 + 0.84 * f) * (.pi / 2) + 0.4 * u
        let out = s.axis * cos(a) + s.near * sin(a)
        points.append(p + out * (r * (1 + 0.05 * sin(5 * a))) + s.up * 0.08)
        widths.append((out * 0.6 + s.up * 0.5) * (0.13 * (1 - u) * power * sin(.pi * f)))
      }
      strip(points, widths, C(tint.x, tint.y, tint.z, 0.8 * (1 - u)), 1)
    }
  }

  private func star(_ p: V, _ size: Float, _ spin: Float, _ s: HeartStage, _ kiln: inout HeartKiln) {
    guard size > 0.01 else { return }
    let up = cross(s.view, s.right)
    // Eight folded points: long and short, each with a lit and a dark flank.
    var rim = [V]()
    for i in 0..<16 {
      let a = Float(i) * (.pi / 8) + spin
      let r: Float = i.isMultiple(of: 4) ? 1 : i.isMultiple(of: 2) ? 0.62 : 0.30
      rim.append((s.right * cos(a) + up * sin(a)) * (size * r))
    }
    let peak = p + s.view * (size * 0.34)
    for i in 0..<16 {
      let a = p + rim[i], b = p + rim[(i + 1) % 16]
      let warm = i.isMultiple(of: 2) ? C(1, 0.74, 0.20, 1) : C(1, 0.33, 0.03, 1)
      kiln.face(
        .init(position: peak, color: C(1, 0.97, 0.80, 1)), .init(position: a, color: warm),
        .init(position: b, color: warm))
    }
  }

  // The cross-shaped vein: four swollen elbows that push apart as they throb.
  private func vein(_ p: V, _ size: Float, _ roll: Float, _ s: HeartStage, _ kiln: inout HeartKiln) {
    guard size > 0.012 else { return }
    let up = cross(s.view, s.right)
    let x = s.right * cos(roll) + up * sin(roll)
    let y = up * cos(roll) - s.right * sin(roll)
    for i in 0..<4 {
      let a: Float = i == 0 || i == 3 ? 1 : -1
      let b: Float = i < 2 ? 1 : -1
      let marks: [(Float, Float, Float)] = [
        (0.21, 1.02, 0.02), (0.215, 0.90, 0.085), (0.20, 0.62, 0.135), (0.235, 0.36, 0.165),
        (0.36, 0.235, 0.165), (0.62, 0.20, 0.135), (0.90, 0.215, 0.085), (1.02, 0.21, 0.02),
      ]
      let path = marks.map { m in
        p + x * (a * m.0 * size) + y * (b * m.1 * size) + s.view * (0.10 * size * (1 - max(m.0, m.1)))
      }
      kiln.tube(path, marks.map { $0.2 * size }, s.view, .vein, cuts: 12, steps: 4)
    }
  }

  // A stuffed white glove out of a dark cuff. F runs along the pointing
  // finger, P out of the palm, A toward the thumb.
  private mutating func glove(_ t: Float, _ place: V, _ s: HeartStage, _ kiln: inout HeartKiln) {
    let up = s.up
    let pop = smooth(t, 21, 32) + 0.20 * Heart.bump(t, 26, 32, 33, 42)
    let gone = smooth(t, Heart.vanish - 4, Heart.vanish + 1)
    let size = 0.68 * pop * (1 - gone)
    let swing = Heart.swing(t)
    let turn = smooth(t, 88, 101)
    var pull: Float = 0
    for c in Heart.curls { pull += Heart.bump(t, c - 7, c, c + 1, c + 9) }
    let load = Heart.bump(t, 127, 135, 137.5, Heart.flick + 1)
    let kick = Heart.bump(t, Heart.flick - 1, Heart.flick + 2, Heart.flick + 6, Heart.flick + 20)
    let handed: Float = dot(s.axis, s.right) > 0 ? 1 : -1
    let bob = up * (0.022 * sin(t * 0.13))
    let hub = place + bob - s.axis * (0.14 * pull + 0.07 * load - 0.10 * kick) + up * (0.05 * pull)
      + (s.axis * 0.13 + up * 0.13) * turn

    // Smoke curls out of the grass before the glove, and covers its exit.
    for i in 0..<18 {
      let k = Float(i)
      let leaving = i >= 7
      let start: Float = leaving ? Heart.vanish - 3 : 15 + 1.2 * k
      let v = (t - start) / (leaving ? 27 + 6 * sin(k) : 23)
      guard v > 0, v < 1 else { continue }
      let a = 2.39996 * k
      let out = s.right * cos(a) + up * (0.8 * sin(a)) + s.near * (0.4 * sin(3 * k))
      let run = v * (2 - v)
      let p = leaving
        ? place + out * (0.10 + 0.44 * run) + up * (0.24 * v * v)
        : place - up * (0.62 - 0.62 * run) + out * (0.10 + 0.18 * run)
      let r = (leaving ? 0.145 : 0.105) * smooth(v, 0, 0.16) * (1 - smooth(v, 0.45, 1))
      kiln.puff(p, r, .soot, k)
    }
    guard size > 0.02 else { return }

    // Wagging about the wrist, then rolled palm-up toward the target.
    let f0 = normalize(up * cos(swing) + s.right * sin(swing))
    let p0 = normalize(s.view * 0.93 + s.axis * 0.30 - f0 * dot(s.view * 0.93 + s.axis * 0.30, f0))
    let f1 = normalize(s.axis + up * (0.16 + 0.20 * pull))
    let p1 = normalize(up + s.near * 0.42 - f1 * dot(up + s.near * 0.42, f1))
    var F = f0 + (f1 - f0) * turn
    F = normalize(F)
    var P = p0 + (p1 - p0) * turn
    P = normalize(P - F * dot(P, F))
    let A = cross(F, P) * handed
    let wrist = hub - f0 * (0.30 * size * (1 - turn))
    func at(_ a: Float, _ f: Float, _ p: Float) -> V {
      wrist + (A * a + F * (f + 0.40 * (1 - turn)) + P * p) * size
    }

    // Palm: a fat bean, wider at the knuckles.
    var path = [V](), radii = [Float]()
    for i in 0...10 {
      let u = Float(i) / 10
      path.append(at(0.01 * sin(.pi * u), -0.27 + 0.56 * u, 0.02 * sin(.pi * u)))
      radii.append((0.225 + 0.085 * u) * pow(max(0.0001, 4 * u * (1 - u)), 0.36) * size)
    }
    kiln.tube(path, radii, P, .glove, cuts: 18, steps: 2, flat: 0.66)

    // Three fingers folded into the palm. Rows overlap like a real fist.
    for i in 0..<3 {
      let k = Float(i)
      let a = 0.055 - 0.135 * k
      let short = 1 - 0.07 * k
      kiln.limb(
        [
          at(a, 0.15, -0.02), at(a, 0.285 * short, 0.07), at(a, 0.265 * short, 0.19),
          at(a, 0.13, 0.245), at(a + 0.01, 0.03, 0.205),
        ].map { $0 }, 0.082 * size, 0.075 * size, A, .glove)
    }

    // The index does the talking. Curl it joint by joint toward the palm.
    let curl = min(1.35, 1.12 * pull + 1.30 * load) - 0.16 * kick + 0.10 * turn
    var joint = at(0.19, 0.16, 0.0)
    var bones = [joint]
    var angle: Float = 0
    for (n, span) in [Float(0.13), 0.15, 0.15, 0.13, 0.10].enumerated() {
      angle += curl * [0.25, 0.72, 0.62, 0.50, 0.30][n]
      // A soft whip as the wag changes direction.
      let whip = -(1 - turn) * 0.20 * (Heart.swing(t) - Heart.swing(t - 3)) * Float(n)
      let dir = F * cos(angle) + P * sin(angle) + s.right * whip
      joint += normalize(dir) * (span * size)
      bones.append(joint)
    }
    kiln.limb(bones, 0.092 * size, 0.084 * size, A, .glove)

    // Thumb across the front, or cocked against the nail for the flick.
    let cock = 0.10 * turn + 0.10 * load
    kiln.limb(
      [
        at(0.17, -0.12, 0.05), at(0.285, -0.01, 0.15), at(0.25 + 0.05 * turn, 0.09 + cock, 0.255),
        at(0.12 + 0.12 * turn, 0.13 + 1.5 * cock, 0.315),
      ], 0.092 * size, 0.078 * size, A, .glove)

    // Rolled hem and a flared dark sleeve that thins into smoke.
    var hem = [V](), roll = [Float]()
    let neck = at(0, -0.29, 0)
    for i in 0...20 {
      let a = Float(i) * (2 * .pi / 20)
      hem.append(neck + (A * (0.215 * cos(a)) + P * (0.165 * sin(a))) * size)
      roll.append(0.062 * size)
    }
    kiln.tube(hem, roll, F, .glove, cuts: 10, steps: 2)
    let sleeve = smooth(t, 24, 38)
    let tailDir = normalize(-F * 0.8 - up * 0.45 - s.axis * 0.25)
    var cuff = [V](), girth = [Float]()
    for i in 0...9 {
      let u = Float(i) / 9
      let sway = sin(4.6 * u - t * 0.16) * 0.10 * u * u
      cuff.append(neck - F * (0.02 * size) + (tailDir * (0.74 * u * sleeve) + A * sway) * size)
      girth.append((0.20 + 0.075 * sin(.pi * min(1, u * 2.4))) * pow(1 - u, 0.8) * size + 0.001)
    }
    kiln.tube(cuff, girth, P, .cuff, cuts: 14, steps: 3, flat: 0.8)

    // Comic ticks off the fingertip at the end of each swing.
    let still = Heart.bump(t, Heart.wag - 4, Heart.wag + 4, 88, 94)
    let phase = ((t - Heart.wag) / (Heart.wagPeriod / 2) - 0.32)
    let v = phase - phase.rounded(.down)
    let live = still * Heart.bump(v, 0, 0.18, 0.45, 0.85)
    if live > 0.02 && phase > 0 {
      let way: Float = Int(phase.rounded(.down)).isMultiple(of: 2) ? 1 : -1
      let tip = joint
      for i in 0..<2 {
        let gap = (0.155 + 0.10 * Float(i) + 0.05 * v) * size
        var arc = [V](), thick = [Float]()
        for j in 0...6 {
          let u = Float(j) / 6
          let a = 0.95 * (u - 0.5) * (1 - 0.2 * Float(i))
          let r = gap + 0.42 * size
          let hinge = tip - s.right * (way * 0.42 * size)
          arc.append(hinge + (s.right * (way * cos(a)) + up * sin(a)) * r + s.view * 0.05)
          thick.append(0.030 * size * live * sin(.pi * u) + 0.0005)
        }
        kiln.tube(arc, thick, s.view, .ember, cuts: 8, steps: 2)
      }
    }
  }
}
