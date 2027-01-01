import simd

// Two heavyweights. Stomp calls a titan's foot down out of the air and leaves
// its print in the lawn. Body Slam is the user's own weight, dropped from a
// great height, and the turf splashes up around it like water.
private struct Rumble {
  let slam, missed, knockout: Bool
  let side, age, h, arrival: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "stomp": slam = false
    case "body slam": slam = true
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    missed = beat.missed
    h = missed ? -1 : beat.impact
    knockout = beat.knockout && h >= 0
    // The HP write can arrive before the wind-up is done. Give a cold start
    // a few more ticks to cover the distance.
    let loaded = smooth(age, 90, 150) * (1 - smooth(age, 214, 252))
    arrival = (slam ? beat.move.contactLead : 5) + (4 * (1 - loaded)).rounded()
  }

  static let taps: (Float, Float) = (38, 76)
  static let launch: Float = 104
  var clock: MoveTimeline { MoveTimeline(age: age, hit: h) }
  var strike: Float { h - arrival }
  // Accelerate all the way into the ground. No easing at the bottom.
  var fall: Float {
    guard h > 0 else { return 0 }
    return powf(min(1, h / arrival), 1.7)
  }
  var giveUp: Float { smooth(age, 214, 254) }
  var flight: Float {
    let u = min(1, max(0, (age - Self.launch) / 90))
    return 1 - (1 - u) * (1 - u) * (1 - u)
  }
  // Scars in the lawn close over just before the next line of text.
  var heal: Float { knockout ? smooth(h, 60, 86) : smooth(h, 26, 37) }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Field widens the footprint, banks, then pitches about the sole.
  private func support(_ p: Pose) -> Float {
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    let toe = max(0.71 * pitch + 0.19 * roll, 0.46 * pitch + 0.74 * roll)
    let heel = 0.77 * hypotf(min(0, pitch), roll)
    return max(toe, heel) * (1 + 0.31 * max(0, p.action.x))
  }

  // Local x points to the fighter's left, y along its own facing.
  func caster() -> Pose {
    var p = slam ? (missed ? faceplant() : drop()) : (missed ? whiff() : trample())
    p.position.x *= side
    p.yaw *= side
    p.action.z *= side
    return p
  }

  private func whiff() -> Pose {
    let rear = clock.envelope(.announce, 6, 44, 62, 76)
    let down = smooth(age, 62, 76)
    let jar = clock.envelope(.announce, 72, 78, 82, 100)
    var p = Pose(position: V2(0, 0.24 * rear + 0.92 * down), yaw: 0.22 * jar)
    p.tilt = -0.41 * rear + 0.30 * jar
    p.action.x = 0.26 * jar
    p.action.y = 0.7 * rear
    p.lift = support(p) + 0.34 * arc(age, 52, 76)
    return p
  }

  // Nobody underneath. Land flat on the grass, skid, and get up again.
  private func faceplant() -> Pose {
    let load = clock.envelope(.announce, 3, 27, 33, 42)
    let jump = min(1, max(0, (age - 36) / 48))
    let splat = clock.envelope(.announce, 82, 85, 88, 104)
    var p = Pose(position: V2(0, -0.16 * load + 0.86 * jump + 0.17 * smooth(age, 84, 104)), yaw: 0)
    p.tilt = 0.17 * load - 0.34 * arc(age, 36, 62) + 1.24 * smooth(age, 56, 84)
    p.action.x = 0.36 * load + 0.24 * splat
    p.action.y = 0.9 * arc(age, 36, 84)
    p.lift = max(0.46 * smooth(age, 56, 84), support(p) * (1 - jump)) + 1.02 * arc(age, 36, 84)
    return p
  }

  // Two warning stamps, the second one heavier, then rear up and hold the
  // foot high. The foot overhead copies every one of these movements.
  private func trample() -> Pose {
    let wait = (1 - giveUp) * (1 - smooth(h, 0, arrival))
    var p = Pose(position: .zero, yaw: 0)
    var air: Float = 0
    for (i, at) in [Self.taps.0, Self.taps.1].enumerated() {
      let power = 0.62 + 0.38 * Float(i)
      let foot: Float = i == 0 ? 1 : -1
      let up = arc(age, at - 23, at)
      let press = clock.envelope(.announce, at - 2, at + 2, at + 4, at + 15)
      p.tilt += power * (-0.31 * up + 0.19 * press)
      p.yaw += foot * power * (0.19 * up - 0.11 * press)
      p.action.x += 0.23 * power * press
      p.action.y += 0.6 * power * up
      p.action.z += foot * 0.12 * up
      air += 0.19 * power * up
    }
    let rear = smooth(age, 96, 138)
    let draw = rear * smooth(age, 138, 186)
    p.tilt += -0.46 * rear - 0.06 * draw
    p.position.y += 0.19 * rear
    p.position.x += 0.05 * draw
    p.action.y += 0.86 * rear
    air += 0.13 * rear

    let down = smooth(h, 0, arrival)
    let hold = down * (1 - smooth(h, arrival + 9, 31))
    let jolt = clock.envelope(.hit, arrival - 1, arrival + 1, arrival + 3, arrival + 12)
    let grind = clock.envelope(.hit, arrival, arrival + 4, arrival + 5, arrival + 12)
    let hop = arc(h, arrival + 11, 31)
    let settle = clock.envelope(.hit, 29, 31, 32, 37)
    p.position = p.position * wait + V2(-0.08 * grind, 0.48 * hold + 0.12 * jolt)
    p.tilt = p.tilt * wait + 0.24 * hold + 0.13 * jolt - 0.16 * hop + 0.09 * settle
    p.yaw = p.yaw * wait + 0.10 * grind
    p.action *= wait
    p.action.x += 0.27 * jolt + 0.15 * settle
    p.action.y += 0.4 * hop
    p.lift = max(support(p), air * wait + 0.2 * arc(h, 0, arrival) + 0.21 * hop)
    return p
  }

  // Squat, squat lower, then all of it at once. The cartridge hold falls at
  // the top of the jump, so the wait plays as slow motion.
  private func drop() -> Pose {
    let coil = smooth(age, 14, 46) * (1 - smooth(age, 97, 107))
    let deep = smooth(age, 58, 92) * (1 - smooth(age, 97, 107))
    let shift = deep * smooth(age, 68, 96)
    let up = flight * (1 - giveUp)
    let rising = arc(age, Self.launch - 6, Self.launch + 52)
    let hang = smooth(age, 134, 188) * (1 - giveUp)
    var p = Pose(
      position: V2(0.07 * shift, -0.14 * coil - 0.09 * deep + 1.62 * up + 0.18 * hang), yaw: 0)
    p.tilt = 0.11 * coil + 0.09 * deep - 0.52 * rising + 0.61 * hang
    p.yaw = 0.16 * coil - 0.12 * up
    p.action.x = 0.2 * coil + 0.23 * deep - 0.2 * rising
    p.action.y = 0.8 * rising + hang
    p.action.z = 0.15 * hang
    p.lift = max(support(p) * (1 - up), 2.02 * up)
    // Step down on a timeout instead of floating back.
    p.lift -= 0.35 * arc(age, 214, 254)
    guard h > 0 else {
      p.lift = max(p.lift, support(p) * (1 - up))
      return p
    }

    let down = fall
    let stay = 1 - smooth(h, arrival + 11, 31)
    let jolt = clock.envelope(.hit, arrival - 1, arrival + 1, arrival + 3, arrival + 9)
    let settle = clock.envelope(.hit, 29, 31, 32, 37)
    let off = arc(h, arrival + 11, 31)
    // Carry the hips through contact, then rock back into the push-off.
    let slide = smooth(strike, -1, 5)
    let rock = arc(strike, 2, 11)
    let carry = (1.91 + 0.24 * slide) * stay
    p.position = p.position * (1 - down) + V2(0.13 * off, carry) * down
    p.tilt =
      p.tilt * (1 - down) + ((1.04 + 0.16 * jolt - 0.12 * rock) * stay - 0.32 * off + 0.1 * settle)
      * down
    p.yaw = p.yaw * (1 - down) - 0.22 * off
    p.action *= 1 - down
    p.action.x += 0.37 * jolt - 0.12 * off + 0.22 * settle
    p.action.y += 0.7 * off
    p.action.z += 0.19 * rock - 0.16 * off
    p.lift = p.lift * (1 - down) + (0.50 * stay - 0.14 * jolt + 0.13 * rock) * down
    p.lift += 0.5 * arc(h, 0, arrival) * (1 - up) + 0.83 * off
    p.lift = max(p.lift, support(p) * smooth(h, 26, 31))
    return p
  }

  func receiver(_ hit: Float) -> Pose {
    let t = hit - arrival
    let beat = MoveTimeline(age: age, hit: t)
    let brace = clock.envelope(.announce, slam ? 128 : 92, 162, 214, 252) * (1 - smooth(t, -2, 0))
    // Pinned flat for as long as the weight is on. Everything after that is
    // elastic: pop out of the hole, stretch, land, wobble.
    let free: Float = slam ? 11 : 12
    let flat = beat.envelope(.hit, slam ? -0.5 : -1.6, slam ? 1 : 0.4, free - 1, free + 3)
    let toss = knockout ? 0 : arc(t, free, free + 12)
    let stay = knockout ? 1 : 1 - smooth(hit, arrival + free + 1, 33)
    let land = beat.envelope(.hit, free + 10, free + 12, free + 13, free + 19)
    let done = knockout ? 0 : 1 - smooth(hit, 35, 37)
    // The belly carries the target along the ground. The stamp pins it
    // nearly in place until the sole peels away.
    let push = slam ? 0.32 * smooth(t, -0.5, 5) : 0.12 * smooth(t, -1, 1)
    let recoil = (slam ? 0.28 : 0.36) * toss
    var p = Pose(position: V2(0, -push * stay - recoil), yaw: 0)
    p.position.x = -0.12 * toss
    p.tilt = -0.16 * brace - 0.33 * toss + 0.11 * land * done
    p.yaw = 0.31 * toss - 0.1 * land * done
    p.action.x = 0.09 * brace + (slam ? 0.60 : 0.66) * flat - 0.19 * toss + 0.19 * land * done
    p.action.z = 0.11 * toss
    if knockout { p.action.x = max(p.action.x, 0.44 * smooth(t, 0, 2)) }
    // A skinned body ignores compression. Shrink a touch under the weight so
    // it cannot poke through whatever is standing on it.
    p.scale = 1 - (slam ? 0.27 : 0.45) * flat
    p.flash = 0.42 * beat.envelope(.hit, -0.5, 0.5, 2, 9)
    p.position.x *= side
    p.yaw *= side
    p.action.z *= side
    p.lift = support(p) + (slam ? 0.48 : 0.58) * toss
    if knockout {
      p.flash += smooth(hit, 34, 61)
      p.lift += 0.57 * smooth(hit, 36, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseRumble(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Rumble(self) else { return false }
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

// The foot is sculpted once from a distance field: a shin, a heel, an instep
// and three toes blended together, with hard claws set into them. Occlusion
// comes from the same field, so the creases between the toes stay dark.
private enum TitanFoot {
  typealias V = SIMD3<Float>
  struct Skin {
    var p, n, dye: V
    var grain: Float
  }
  struct Mesh {
    var skin = [Skin]()
    var faces = [(Int, Int, Int)]()
  }
  // One cell of the ground around the sole. The sign says inside or out.
  struct Print {
    var x, z, d: Float
    var slope: V2
    var grain: Float
  }

  static func hash(_ p: V) -> Float {
    let a = sin(p.x * 11.3 + 1.7 * sin(p.z * 7.1)) * sin(p.y * 9.7 + 1.3 * sin(p.x * 8.9 + 2))
    return 0.6 * a * cos(p.z * 10.1 + 0.8) + 0.4 * sin(p.x * 27 + p.y * 19) * sin(p.z * 31 - p.y * 23)
  }

  private static func cone(_ p: V, _ a: V, _ b: V, _ ra: Float, _ rb: Float) -> Float {
    let d = b - a
    let t = min(1, max(0, dot(p - a, d) / dot(d, d)))
    return length(p - a - d * t) - (ra + (rb - ra) * t)
  }
  private static func blend(_ a: Float, _ b: Float, _ k: Float) -> Float {
    let h = max(0, k - abs(a - b)) / k
    return min(a, b) - h * h * k * 0.25
  }

  private static let toes: [(V, V, Float)] = [
    (V(-0.25, 0.20, 0.26), V(-0.41, 0.17, 0.60), 0.185),
    (V(0, 0.22, 0.34), V(0.01, 0.185, 0.80), 0.205),
    (V(0.25, 0.20, 0.26), V(0.41, 0.17, 0.60), 0.185),
  ]

  private static func hide(_ p: V) -> Float {
    var d = cone(p, V(0, 0.36, -0.40), V(0, 0.30, -0.36), 0.36, 0.38)
    d = blend(d, cone(p, V(0, 0.44, -0.30), V(0, 0.24, 0.30), 0.33, 0.29), 0.16)
    d = blend(d, cone(p, V(0, 0.55, -0.37), V(0, 2.0, -0.46), 0.295, 0.43), 0.24)
    for (a, b, r) in toes { d = blend(d, cone(p, a, b, r, r * 0.93), 0.075) }
    // Deep folds around the ankle, shallower ones over the knuckles.
    let ankle = smooth(p.y, 0.46, 0.60) * (1 - smooth(p.y, 0.92, 1.12))
    d += 0.021 * ankle * sin(p.y * 36 + 2.2 * p.x * p.x - 5 * p.z)
    let knuckle = smooth(p.z, 0.36, 0.45) * (1 - smooth(p.z, 0.60, 0.68)) * smooth(p.y, 0.24, 0.36)
    d += 0.013 * knuckle * sin(p.z * 64)
    // Flatten the sole with a soft edge.
    return -blend(-d, p.y, 0.11)
  }
  private static func claw(_ p: V) -> Float {
    var d: Float = 9
    for (a, b, r) in toes {
      let out = normalize(V(b.x - a.x, 0, b.z - a.z))
      let root = b + out * (0.4 * r) + V(0, 0.035, 0)
      let mid = root + out * 0.17 + V(0, 0.0, 0)
      let tip = root + out * 0.33 + V(0, -0.135, 0)
      d = min(d, blend(cone(p, root, mid, 0.112, 0.082), cone(p, mid, tip, 0.082, 0.017), 0.03))
    }
    return d
  }
  private static func field(_ p: V) -> Float { min(hide(p), claw(p)) }

  static let mesh: Mesh = {
    let cell: Float = 0.068
    let lo = V(-0.75, -0.07, -0.98)
    let nx = 23, ny = 28, nz = 36
    func index(_ x: Int, _ y: Int, _ z: Int) -> Int { x + nx * (y + ny * z) }
    var values = [Float](repeating: 0, count: nx * ny * nz)
    for z in 0..<nz {
      for y in 0..<ny {
        for x in 0..<nx {
          values[index(x, y, z)] = field(lo + V(Float(x), Float(y), Float(z)) * cell)
        }
      }
    }
    var out = Mesh()
    var ids = [Int](repeating: -1, count: values.count)
    let corners = (0..<8).map { (x: $0 & 1, y: ($0 >> 1) & 1, z: $0 >> 2) }
    // Surface nets: one vertex in every cell that straddles the skin.
    for z in 0..<(nz - 1) {
      for y in 0..<(ny - 1) {
        for x in 0..<(nx - 1) {
          var sum = V.zero
          var count: Float = 0
          for i in 0..<8 {
            for axis in [1, 2, 4] where i & axis == 0 {
              let a = corners[i], b = corners[i | axis]
              let f = values[index(x + a.x, y + a.y, z + a.z)]
              let g = values[index(x + b.x, y + b.y, z + b.z)]
              guard (f < 0) != (g < 0) else { continue }
              let p = V(Float(a.x), Float(a.y), Float(a.z))
              let q = V(Float(b.x), Float(b.y), Float(b.z))
              sum += p + (q - p) * (f / (f - g))
              count += 1
            }
          }
          guard count > 0 else { continue }
          var p = lo + (V(Float(x), Float(y), Float(z)) + sum / count) * cell
          func gradient(_ p: V) -> V {
            let e: Float = 0.012
            return normalize(
              V(
                field(p + V(e, 0, 0)) - field(p - V(e, 0, 0)),
                field(p + V(0, e, 0)) - field(p - V(0, e, 0)),
                field(p + V(0, 0, e)) - field(p - V(0, 0, e))) + V(0, 0.00001, 0))
          }
          p -= gradient(p) * field(p)
          let n = gradient(p)
          let grain = hash(p * 1.4)
          let horn = claw(p) < hide(p)
          var open: Float = 1
          for step: Float in [0.05, 0.12, 0.22] {
            open -= 0.36 * max(0, step - field(p + n * step)) / step
          }
          open = max(0.16, open)
          var dye: V
          if horn {
            dye = V(0.93, 0.80, 0.55) * (0.8 + 0.2 * smooth(p.y, 0.02, 0.2))
          } else {
            // Warm hide, paler over the instep and caked with loam below.
            let top = smooth(p.y, 0.08, 0.5)
            dye = V(0.30, 0.125, 0.058) * (1 - top) + V(0.62, 0.315, 0.145) * top
            dye *= 1 + 0.24 * grain
            dye *= 1 - 0.22 * smooth(p.y, 0.95, 1.7)
          }
          ids[index(x, y, z)] = out.skin.count
          out.skin.append(Skin(p: p, n: n, dye: dye * (0.22 + 0.78 * open * open), grain: grain))
        }
      }
    }
    func quad(_ a: Int, _ b: Int, _ c: Int, _ d: Int, _ flip: Bool) {
      guard a >= 0, b >= 0, c >= 0, d >= 0 else { return }
      out.faces.append(flip ? (a, c, b) : (a, b, c))
      out.faces.append(flip ? (a, d, c) : (a, c, d))
    }
    for z in 1..<(nz - 1) {
      for y in 1..<(ny - 1) {
        for x in 1..<(nx - 1) {
          let here = values[index(x, y, z)] < 0
          if here != (values[index(x + 1, y, z)] < 0) {
            quad(
              ids[index(x, y - 1, z - 1)], ids[index(x, y, z - 1)], ids[index(x, y, z)],
              ids[index(x, y - 1, z)], !here)
          }
          if here != (values[index(x, y + 1, z)] < 0) {
            quad(
              ids[index(x - 1, y, z - 1)], ids[index(x - 1, y, z)], ids[index(x, y, z)],
              ids[index(x, y, z - 1)], !here)
          }
          if here != (values[index(x, y, z + 1)] < 0) {
            quad(
              ids[index(x - 1, y - 1, z)], ids[index(x, y - 1, z)], ids[index(x, y, z)],
              ids[index(x - 1, y, z)], !here)
          }
        }
      }
    }
    return out
  }()

  static let across = 40, along = 54
  static let prints: [Print] = {
    func sole(_ x: Float, _ z: Float) -> Float {
      field(V(x, 0.09, z)) + 0.022 * hash(V(x * 1.7, 0.4, z * 1.7))
    }
    var out = [Print]()
    for j in 0...along {
      for i in 0...across {
        let x = -1.04 + 2.08 * Float(i) / Float(across)
        let z = -1.14 + 2.76 * Float(j) / Float(along)
        let e: Float = 0.02
        let slope = V2(sole(x + e, z) - sole(x - e, z), sole(x, z + e) - sole(x, z - e)) / (2 * e)
        out.append(
          Print(
            x: x, z: z, d: sole(x, z), slope: slope, grain: hash(V(x * 2.9, 1.1, z * 2.9))))
      }
    }
    return out
  }()
}

// Opaque sculpture. Ink tests scene depth but doesn't write it, so every
// visible facet is collected here and painted from far to near.
private struct Sod {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  static let sun = normalize(V(9, 19, -10))
  static let soil = V(0.23, 0.105, 0.045)
  static let loam = V(0.40, 0.205, 0.092)
  static let grass = V(0.16, 0.36, 0.035)
  static let lime = V(0.55, 0.80, 0.115)

  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }
  let view: V
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    faces.reserveCapacity(4000)
  }

  mutating func add(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C) {
    guard max(x.w, y.w, z.w) > 0.004 else { return }
    faces.append(
      Face(
        a: Vertex(position: a, color: x), b: Vertex(position: b, color: y),
        c: Vertex(position: c, color: z), depth: dot(view, a + b + c)))
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
  }

  static func key(_ n: V) -> Float { 0.42 + 0.68 * max(0, dot(n, sun)) + 0.1 * max(0, n.y) }

  // A torn divot: rough soil below, a mown cap, a fringe of blades.
  mutating func clod(_ p: V, _ x: V, _ y: V, _ z: V, _ seed: Float, _ alpha: Float) {
    let sides = 6
    var top = [V](), low = [V]()
    for i in 0..<sides {
      let a = Float(i) * 2 * .pi / Float(sides)
      let r = 0.82 + 0.25 * sin(seed * 3.1 + Float(i) * 2.3)
      let ray = x * (cos(a) * r) + z * (sin(a) * r)
      top.append(p + ray + y * 0.42)
      low.append(p + ray * 0.68 - y * (0.25 + 0.2 * sin(seed + Float(i) * 4)))
    }
    let tip = p - y * 0.78
    let crown = p + y * 0.58
    func tri(_ a: V, _ b: V, _ c: V, _ dyeA: V, _ dyeB: V) {
      let n = cross(b - a, c - a)
      guard length_squared(n) > 1e-14 else { return }
      let mid = (a + b + c) / 3 - p
      let normal = normalize(n) * (dot(n, mid) > 0 ? 1 : -1)
      guard dot(normal, view) > 0 else { return }
      let k = Self.key(normal)
      add(a, b, c, C(dyeA * k, alpha), C(dyeA * k, alpha), C(dyeB * k, alpha))
    }
    for i in 0..<sides {
      let j = (i + 1) % sides
      let tone = 0.85 + 0.3 * sin(seed * 5 + Float(i) * 1.9)
      tri(top[i], top[j], crown, Self.grass * tone, Self.lime * 0.72)
      tri(top[i], top[j], low[i], Self.soil * tone, Self.loam)
      tri(top[j], low[j], low[i], Self.loam * tone, Self.loam)
      tri(low[i], low[j], tip, Self.loam * tone, Self.soil)
      blade(top[i] * 0.8 + crown * 0.2, y * 0.72 + (top[i] - p) * 0.2, x + z * sin(seed + Float(i)), 0.9, alpha)
    }
  }

  // A tapered, folded leaf of grass.
  mutating func blade(_ p: V, _ along: V, _ across: V, _ gloss: Float, _ alpha: Float) {
    let w = across * (0.13 * length(along) / max(0.0001, length(across)))
    let mid = p + along * 0.55
    let a = C(Self.grass * 0.62, alpha)
    let b = C(Self.lime * (0.62 * gloss), alpha)
    let c = C(Self.lime * gloss, alpha)
    add(p - w, p + w, mid + w * 0.8, a, a, b)
    add(p - w, mid + w * 0.8, mid - w * 0.8, a, b, b)
    add(mid - w * 0.8, mid + w * 0.8, p + along, b, b, c)
  }

  // Ballistic divots. They land, hop once and lie still until the end.
  mutating func burst(
    _ from: V, _ axis: V, _ t: Float, _ force: Float, count: Int, radius: Float, fade: Float,
    seed: Float
  ) {
    guard t > 0, fade > 0 else { return }
    let up = V(0, 1, 0)
    let g: Float = 0.0145
    for i in 0..<count {
      let k = Float(i) + seed
      let a = k * 2.39996
      let ray = axis * cos(a) + cross(up, axis) * sin(a)
      let time = t - 0.5 * Float(i % 3)
      guard time > 0 else { continue }
      let vy = (0.082 + 0.066 * abs(sin(k * 3.7))) * force
      let vx = (0.030 + 0.034 * abs(cos(k * 5.3))) * force
      let land = 2 * vy / g
      let hop = 0.62 * land
      let s = min(time, land)
      let u = min(1, max(0, (time - land) / hop))
      let y = max(0, s * (vy - 0.5 * g * s)) + 0.028 * force * 4 * u * (1 - u)
      let size = (0.042 + 0.062 * abs(sin(k * 7.9))) * force * smooth(time, 0, 2) * fade
      guard size > 0.003 else { continue }
      let run = radius + vx * (s + 0.4 * hop * u)
      let spin = k + 0.21 * (s + 0.5 * hop * u) * (0.6 + abs(cos(k)))
      let side = cross(up, ray)
      let y1 = up * cos(spin) + ray * sin(spin)
      let x1 = ray * cos(spin) - up * sin(spin)
      let p = from + ray * run + up * (y + 0.5 * size)
      if i % 3 == 2 {
        blade(p, y1 * (size * 2.1), side * cos(spin) + x1 * sin(spin), 1.1, 1)
      } else {
        clod(p, x1 * size, y1 * size, side * size, k, 1)
      }
    }
  }
}

extension BattleInk {
  private func rumbleOffset(_ p: Pose, _ axis: V, chest: Bool = false) -> V {
    let up = V(0, 1, 0)
    let offset = axis * p.position.y + cross(up, axis) * p.position.x
    guard chest else { return offset }
    let yaw = (axis.x > 0 ? 2.215 : -0.927) + p.yaw
    return offset + V(sin(yaw), 0, cos(yaw)) * (0.52 * p.scale * sin(p.tilt))
  }

  mutating func drawRumble(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Rumble(beat) else { return false }
    guard !m.missed, m.heal < 1 else { return true }
    let up = V(0, 1, 0)
    let actor = m.caster()
    let base = root - rumbleOffset(actor, axis) + up * (0.016 - actor.lift)
    let foot = target - rumbleOffset(m.receiver(m.h), -axis, chest: true)
    let mark = V(foot.x, base.y, foot.z)
    var sod = Sod(view)
    if m.slam {
      bodySlam(m, base, root, mark, axis, view, &sod)
    } else {
      stomp(m, base, mark, axis, view, &sod)
    }
    return true
  }

  // Lumps of dry earth driven out along the lawn, not a cloud. Keep them
  // low and let them thin out as they roll.
  private mutating func rollDust(
    _ p: V, _ right: V, _ vertical: V, _ t: Float, _ force: Float, count: Int, radius: Float
  ) {
    guard t > 0, t < 22 else { return }
    for i in 0..<count {
      let k = Float(i)
      let a = k * 2 * .pi / Float(count) + 0.4 * sin(k * 3)
      let u = min(1, t / (17 + 5 * sin(k * 5)))
      let out = u * (2 - u)
      let ray = V(cos(a), 0, sin(a))
      let r = (0.12 + 0.21 * out) * force * (0.8 + 0.3 * sin(k * 7))
      let c = p + ray * (radius + 0.82 * out * force) + V(0, r * 0.52 + 0.1 * out, 0)
      let power = 0.46 * smooth(u, 0, 0.12) * (1 - smooth(u, 0.35, 1))
      let tint = C(0.72, 0.54, 0.33, power)
      func corner(_ x: Float, _ y: Float) -> Vertex {
        Vertex(
          position: c + right * (r * x) + vertical * (r * y * 0.8), color: tint,
          brush: C(x, y, 11, k * 1.7 + 0.05 * t))
      }
      let q = [corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1)]
      vertices.append(contentsOf: [q[0], q[1], q[2], q[2], q[3], q[0]])
    }
  }

  // MARK: Stomp

  private mutating func stomp(
    _ m: Rumble, _ base: V, _ mark: V, _ axis: V, _ view: V, _ sod: inout Sod
  ) {
    let up = V(0, 1, 0)
    let h = m.h
    let t = m.strike
    if m.age < 3 {
      // Sculpt off the main thread, long before the foot is needed.
      Task.detached(priority: .userInitiated) { _ = (TitanFoot.mesh.faces.count, TitanFoot.prints.count) }
    }
    let gold = C(1, 0.60, 0.16, 1)
    // Three quarter profile from both ends of the field.
    let ahead = normalize(axis * 0.72 + V(0, 0, 0.74))
    let left = cross(up, ahead)
    let size: Float = 1.12
    let sole = mark - ahead * (0.16 * size)

    var fronts = [C.zero, C.zero, C.zero]
    for (i, at) in [Rumble.taps.0, Rumble.taps.1].enumerated() {
      let dt = m.age - at
      let force = 0.5 + 0.2 * Float(i)
      let spot = base + axis * 0.28
      if h < 0 || dt > 20 {
        sod.burst(
          spot, axis, dt, force, count: 9 + 4 * i, radius: 0.2, fade: 1 - smooth(dt, 24, 40),
          seed: Float(i) * 11)
      }
      fronts[i] = C(spot + axis * (0.03 * max(0, dt)), force * m.arc(dt, 0, 24))
    }

    let formed = smooth(m.age, 86, 142)
    let quit = m.giveUp
    let present = max(formed * (1 - quit), smooth(h, 0, 2))
    if h < 0 { fronts[2] = C(mark, 0.10 * present) }
    if t >= 0 {
      let out = smooth(t, 0, 16)
      illuminate(
        Impact(source: C(mark + up * 0.14, t + 1), impulse: C(-up, 1.12), tint: gold))
      fronts[0] = C(mark + axis * (1.3 * out), 1 - out)
      fronts[1] = C(mark - axis * (1.3 * out), 1 - out)
      fronts[2] = C(mark, 0.8 * (1 - smooth(t, 0, 24)))
    } else if fronts.contains(where: { $0.w > 0 }) {
      illuminate(Impact(tint: gold))
    }
    if fronts.contains(where: { $0.w > 0 }) { bend(axis, fronts[0], fronts[1], fronts[2]) }

    // Where the foot is. It climbs with the second warning stamp, sinks a
    // little while waiting, and leaves its weight on for seven ticks.
    let leave = smooth(t, 7, 19)
    let hover = 1.66 - 0.2 * smooth(m.age, 128, 200) + 0.7 * quit
    // Roll onto the toes as the heel rises. Keep the claws above the lawn.
    let peel = 0.26 * m.arc(t, 7, 20)
    let height = hover * (1 - m.fall) + 1.6 * leave * leave + 1.76 * sin(peel)
    let crush = t < -1 ? 0 : smooth(t, -1, 1) * (1 - smooth(t, 2, 9))
    let speed = m.arc(h, 0, m.arrival)

    footprint(m, sole, ahead, left, size, height, present * (1 - leave), &sod)
    sod.burst(mark, axis, t, 0.84, count: 15, radius: 0.62, fade: 1 - m.heal, seed: 3)
    titan(
      sole + up * height, ahead, left, view,
      size: V(1 + 0.11 * crush - 0.05 * speed, 1 - 0.23 * crush + 0.14 * speed, 1 + 0.07 * crush)
        * size,
      pitch: -0.30 * formed * (1 - smooth(h, 1, m.arrival)) + peel,
      top: t < 0 ? 1.62 * max(formed, smooth(h, 0, 3)) : 1.62,
      bottom: -0.2 + 1.9 * max(smooth(t, 11, 19), quit), &sod)
    sod.paint(&self)

    let r = normalize(cross(up, view))
    rollDust(mark, r, cross(view, r), t, 0.90, count: 10, radius: 0.62)
    // Wind torn off the edges on the way down, sparks out of the seam.
    if h > 0, t < 3 {
      for i in 0..<9 {
        let a = Float(i) * 0.698 + 0.3
        let ray = ahead * (0.98 * cos(a)) + left * (0.66 * sin(a))
        let p = sole + ahead * (0.12 * size) + ray + up * (height + 0.12)
        let w = cross(up, view) * 0.036
        let tail = up * ((0.45 + 0.35 * abs(sin(a * 5))) * m.fall)
        strip([p + tail, p], [w, w], C(1, 0.73, 0.34, 0.9 * (1 - smooth(t, 0, 3))), 1)
      }
    }
    if t >= 0, t < 13 {
      let u = t / 13
      let run = u * (2 - u)
      for i in 0..<16 {
        let k = Float(i)
        let a = k * 0.3927 + 0.19 * sin(k * 5)
        let ray = V(cos(a), 0, sin(a))
        let reach = 0.62 + (0.9 + 0.35 * sin(k * 3.3)) * run
        let head = mark + ray * reach + up * (0.07 + 0.3 * run * abs(sin(k * 2.1)))
        let tail = mark + ray * (0.6 + (reach - 0.6) * run) + up * 0.05
        let n = cross(head - tail, view)
        guard length_squared(n) > 0.0000001 else { continue }
        strip(
          [tail, head], Array(repeating: normalize(n) * (0.045 * (1 - u)), count: 2),
          C(1, 0.58, 0.14, 1 - u), 2)
      }
    }
    // Embers gather out of the grass to build the foot, and scatter from it.
    let gather = m.arc(m.age, 78, 150) * (1 - smooth(h, 0, 2))
    let scatter = m.arc(t, 7, 25)
    if max(gather, scatter) > 0 {
      for i in 0..<18 {
        let k = Float(i)
        let phase = gather > 0 ? (m.age * 0.021 + k * 0.618) : (t * 0.05 + k * 0.618)
        let u = phase - floorf(phase)
        let a = k * 2.4 + u * 1.7
        let ray = ahead * cos(a) + left * sin(a)
        let lift = gather > 0 ? height * u : 0.2 + 1.3 * u
        let p = mark + ray * (0.92 - 0.42 * u) + up * lift
        let w = r * (0.017 * sin(.pi * u))
        strip([p - up * 0.13, p], [w, w], C(1, 0.62, 0.2, max(gather, scatter)), 2)
      }
    }
  }

  private mutating func titan(
    _ at: V, _ ahead: V, _ left: V, _ view: V, size: V, pitch: Float, top: Float, bottom: Float,
    _ sod: inout Sod
  ) {
    guard top - bottom > 0.02 else { return }
    let mesh = TitanFoot.mesh
    // Pivot about the heel so the toes lead up and come down last.
    let turn = simd_quatf(angle: pitch, axis: V(1, 0, 0))
    let heel = V(0, 0, -0.55)
    func place(_ v: V) -> V { left * v.x + V(0, 1, 0) * v.y + ahead * v.z }
    let rim = V(1, 0.66, 0.27)
    let ember = V(1, 0.52, 0.10)
    let points = mesh.skin.map { s -> Vertex in
      let q = turn.act((s.p - heel) * size) + heel * size
      let n = place(turn.act(s.n))
      let edge = 0.13 * s.grain
      let upper = smooth(top - s.p.y + edge, 0, 0.42)
      let lower = smooth(s.p.y - bottom + edge, 0, 0.2)
      let alpha = min(upper, lower)
      let facing = max(0, dot(n, view))
      let fresnel = (1 - facing) * (1 - facing) * (1 - facing)
      let light = 0.30 + 0.80 * max(0, dot(n, Sod.sun)) + 0.16 * max(0, n.y)
      let bounce = V(0.05, 0.075, 0.012) * max(0, -n.y)
      let burn = 4 * alpha * (1 - alpha)
      let rgb = s.dye * light + bounce + rim * (0.42 * fresnel) + ember * (0.75 * burn)
      return Vertex(position: at + place(q), color: C(simd_min(rgb, V(repeating: 1)), alpha))
    }
    for (i, j, k) in mesh.faces {
      let a = points[i], b = points[j], c = points[k]
      guard dot(cross(b.position - a.position, c.position - a.position), view) > 0 else { continue }
      sod.add(a.position, b.position, c.position, a.color, b.color, c.color)
    }
  }

  // Shadow while it hangs, pit and rolled rim once it has landed. The scene
  // floor hides anything lower than itself, so paint the depth and raise
  // the rim for real.
  private mutating func footprint(
    _ m: Rumble, _ sole: V, _ ahead: V, _ left: V, _ size: Float, _ height: Float,
    _ shadow: Float, _ sod: inout Sod
  ) {
    let t = m.strike
    let press = smooth(t, -0.5, 1.5) * (1 - m.heal)
    let rise = smooth(t, 0, 3) * (1 - m.heal) * (1 + 0.55 * m.arc(t, 0, 8))
    let release = m.arc(t, 8, 20)
    let peelFront = 2 * smooth(t, 7, 15) - 1
    let dim = 0.62 * shadow * (1 - 0.62 * smooth(height, 0, 2.2))
    guard max(press, dim) > 0.004 else { return }
    let soft = 0.06 + 0.17 * min(1, height)
    let sun = V2(dot(Sod.sun, left), dot(Sod.sun, ahead))
    let columns = TitanFoot.across + 1
    var row = [Vertex]()
    row.reserveCapacity(TitanFoot.prints.count)
    for s in TitanFoot.prints {
      let bump = (s.d - 0.075) / 0.062
      // The compressed bank springs back from heel to toe.
      let rebound = 1 + 0.55 * release * (1 - smooth(s.z, peelFront, peelFront + 0.55))
      let ridge = exp(-bump * bump) * (0.82 + 0.5 * s.grain) * rebound
      let y = 0.012 + 0.135 * rise * max(0, ridge)
      let p = sole + (left * s.x + ahead * s.z) * size + V(0, y, 0)
      let shade = dim * (1 - smooth(s.d, -soft, soft * 1.4))
      guard press > 0.004 else {
        row.append(Vertex(position: p, color: C(0.018, 0.020, 0.026, shade)))
        continue
      }
      // Slope of the ridge and the wall against the sun.
      let side = -2 * bump / 0.062 * ridge * 0.135 * rise
      let grade = V(-side * s.slope.x, 1, -side * s.slope.y)
      let facing = (grade.x * sun.x + grade.y * Sod.sun.y + grade.z * sun.y) / length(grade)
      let key = 0.36 + 0.86 * max(0, facing)
      let wall = smooth(s.d, -0.17, -0.02) * (1 - smooth(s.d, -0.02, 0.03))
      let lit = max(0, dot(s.slope, sun))
      let deep = Sod.soil * (0.42 + 0.22 * s.grain) + Sod.loam * (wall * lit * 0.9)
      let turf = smooth(s.d + 0.05 * s.grain, 0.055, 0.12)
      let bank = Sod.loam * (0.9 + 0.5 * s.grain) * (1 - turf) + Sod.grass * (1.1 + 0.5 * s.grain) * turf
      let outside = smooth(s.d, -0.02, 0.025)
      let rgb = deep * (1 - outside) + bank * (key * outside)
      let alpha = press * (1 - smooth(s.d + 0.09 * s.grain, 0.11, 0.22))
      let mix = max(alpha, shade)
      row.append(Vertex(position: p, color: C(rgb * (1 - 0.55 * dim), mix)))
    }
    for j in 0..<TitanFoot.along {
      for i in 0..<TitanFoot.across {
        let k = j * columns + i
        let a = row[k], b = row[k + 1], c = row[k + 1 + columns], d = row[k + columns]
        guard max(a.color.w, b.color.w, c.color.w, d.color.w) > 0.01 else { continue }
        vertices.append(contentsOf: [a, b, c, c, d, a])
      }
    }
    guard rise > 0.05 else { return }
    // Blades combed outward along the rolled edge.
    for (i, s) in TitanFoot.prints.enumerated() where abs(s.d - 0.09) < 0.024 {
      let k = Float(i)
      let out = left * s.slope.x + ahead * s.slope.y
      guard length_squared(out) > 0.01 else { continue }
      let p = sole + (left * s.x + ahead * s.z) * size + V(0, 0.08 * rise, 0)
      let lean = normalize(out) * (0.55 + 0.3 * sin(k * 3)) + V(0, 0.9, 0)
      sod.blade(
        p, lean * ((0.105 + 0.045 * sin(k * 1.9)) * min(1, rise)), cross(out, V(0, 1, 0)),
        0.8 + 0.25 * sin(k * 2.7), press)
    }
  }

  // MARK: Body Slam

  private mutating func bodySlam(
    _ m: Rumble, _ base: V, _ root: V, _ mark: V, _ axis: V, _ view: V, _ sod: inout Sod
  ) {
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let r = normalize(cross(up, view))
    let v = cross(view, r)
    let h = m.h
    let t = m.strike
    let gold = C(1, 0.68, 0.27, 1)
    let squat = smooth(m.age, 44, 92) * (1 - smooth(m.age, 98, 112))
    let kick = m.age - Rumble.launch
    let air = m.flight * (1 - m.giveUp)
    // Clear the belly shadow as the pinned target springs free.
    let shade = (air + (1 - air) * m.fall) * (1 - smooth(t, 6, 16))

    var fronts = [C(base, 0.52 * squat + 0.9 * m.arc(kick, 0, 26)), C.zero, C(mark, 0.10 * air)]
    if t >= 0 {
      let out = smooth(t, 0, 20)
      illuminate(Impact(source: C(mark + up * 0.2, t + 1), impulse: C(-up, 1.1), tint: gold))
      fronts = [
        C(mark + axis * (1.7 * out), 1 - out), C(mark - axis * (1.7 * out), 1 - out),
        C(mark, 0.9 * (1 - smooth(t, 0, 24))),
      ]
    } else {
      illuminate(Impact(tint: gold))
    }
    if fronts.contains(where: { $0.w > 0 }) { bend(axis, fronts[0], fronts[1], fronts[2]) }

    // A round shadow spreads over the target as the jump tops out.
    if shade > 0.004 {
      let close = m.fall
      let wide = 0.94 - 0.26 * close
      let dark = 0.36 + 0.28 * close
      for i in 0..<40 {
        let a = Float(i) * .pi / 20
        let b = Float(i + 1) * .pi / 20
        let p = mark + (axis * cos(a) + left * (0.78 * sin(a))) * wide + up * 0.014
        let q = mark + (axis * cos(b) + left * (0.78 * sin(b))) * wide + up * 0.014
        let core = C(0.018, 0.022, 0.028, dark * shade)
        let clear = C(0.018, 0.022, 0.028, 0)
        let c = mark + up * 0.014
        let s: Float = 0.45 + 0.4 * close
        quad(c, c, c + (q - c) * s, c + (p - c) * s, core, core)
        quad(c + (p - c) * s, c + (q - c) * s, q, p, core, clear)
      }
    }

    // The ground gives way under the squat, then tears at the take-off.
    let kicked = m.arc(kick, -2, 24)
    if h < 0 || kick > 26 {
      crown(
        base - axis * 0.16, axis, left, radius: 0.46 + 0.1 * squat,
        height: 0.13 * squat + 0.34 * kicked, lean: 0.5 + 0.9 * smooth(kick, 0, 22),
        soil: 0, alpha: min(1, 4 * max(squat, kicked)), seed: 5, &sod)
      sod.burst(
        base - axis * 0.1, axis, kick, 0.82, count: 17, radius: 0.24,
        fade: 1 - smooth(kick, 26, 48), seed: 21)
    }

    if t > -1 {
      let burst = smooth(t, -0.5, 6)
      let flop = smooth(t, 6, 23)
      let sink = 1 - m.heal
      crater(mark, axis, left, smooth(t, -0.5, 1) * sink, burst, &sod)
      // Outer ripple first, so the tall crown stands in front of it.
      for i in 0..<2 {
        let lag = t - 2 - 5 * Float(i)
        let u = min(1, max(0, lag / 21))
        guard u > 0, u < 1 else { continue }
        swell(
          mark, axis, left, radius: 0.85 + 1.25 * u * (1.6 - 0.6 * u),
          height: (0.25 - 0.09 * Float(i)) * sin(.pi * sqrt(u)),
          alpha: smooth(u, 0, 0.1) * (1 - smooth(u, 0.6, 1)), seed: Float(i) * 7, &sod)
      }
      crown(
        mark, axis, left, radius: 0.70 + 0.17 * burst + 0.1 * flop,
        height: 1.12 * burst * (1 - 0.69 * flop) * sink, lean: 0.06 + 0.13 * burst + 1.35 * flop,
        soil: 1, alpha: smooth(t, -0.5, 1) * sink, seed: 1, &sod)
      sod.burst(mark, axis, t, 0.97, count: 20, radius: 0.72, fade: sink, seed: 40)
    }
    sod.burst(base, axis, h - 31, 0.45, count: 8, radius: 0.2, fade: 1 - smooth(h, 34, 37), seed: 9)
    sod.paint(&self)

    rollDust(base, r, v, kick, 0.62, count: 9, radius: 0.24)
    rollDust(mark, r, v, t - 1, 1.15, count: 12, radius: 0.92)

    // Body axis, for the wind wrapped round it.
    let facing = m.caster()
    let yaw = (axis.x > 0 ? Float(2.215) : -0.927) + facing.yaw
    let head = V(sin(yaw), 0, cos(yaw)) * sin(facing.tilt) + up * cos(facing.tilt)
    let body = root + head * 0.48
    let rising = m.arc(kick, 0, 44) * (h < 0 ? 1 : 0)
    if rising > 0 {
      for i in 0..<10 {
        let k = Float(i)
        let a = k * 0.628
        let ray = axis * cos(a) + left * sin(a)
        let p = body + ray * (0.34 + 0.1 * sin(k * 3)) - up * 0.2
        let tail = p - up * (0.4 + 0.55 * abs(sin(k * 4.3))) * rising - axis * 0.16
        strip([tail, p], [r * 0.03, r * 0.03], C(0.93, 0.97, 1, 0.75 * rising), 1)
      }
    }
    // Loose grass hangs in the air with the jumper.
    let hang = smooth(kick, 26, 70) * (1 - m.giveUp) * (1 - smooth(h, 0, 5))
    if hang > 0 {
      var drift = Sod(view)
      for i in 0..<22 {
        let k = Float(i)
        let a = k * 2.4 + m.age * 0.011
        let ray = axis * cos(a) + left * sin(a)
        let fall = 0.004 * max(0, m.age - 130) * (1 + abs(sin(k)))
        let p =
          body + ray * (0.62 + 0.42 * abs(sin(k * 5.1))) + up * (0.75 * sin(k * 1.7) - fall)
        guard p.y > mark.y + 0.05 else { continue }
        let spin = k + m.age * 0.043
        drift.blade(
          p, (ray * cos(spin) + up * sin(spin)) * (0.13 * hang), cross(up, ray), 1.05, hang)
      }
      drift.paint(&self)
    }
    // A bow of squeezed air ahead of the belly, open at the back.
    if h > 0, t < 2 {
      let power = smooth(h, 0, 2) * (1 - smooth(t, -0.5, 2))
      for i in 0..<9 {
        let a = (Float(i) - 4) * 0.56
        let ray = axis * cos(a) + left * (0.85 * sin(a))
        var points = [V](), widths = [V]()
        for j in 0...8 {
          let u = Float(j) / 8
          let trail = (0.48 + 0.75 * m.fall + 0.18 * cos(a * 5)) * u * u
          let p = body + ray * (0.26 + 0.46 * sqrt(u)) + up * (trail - 0.34) - axis * (0.24 * u)
          points.append(p)
          widths.append(normalize(cross(up + ray * 0.3, view)) * (0.05 * sin(.pi * (0.15 + 0.8 * u))))
        }
        strip(points.reversed(), widths.reversed(), C(1, 0.86, 0.62, 0.78 * power), 1)
      }
    }
    if t >= 0, t < 12 {
      let u = t / 12
      let run = u * (2 - u)
      for i in 0..<18 {
        let a = Float(i) * 0.349 + 0.16 * sin(Float(i) * 4)
        let ray = V(cos(a), 0, sin(a))
        let far = 0.8 + (1.05 + 0.4 * sin(Float(i) * 2.9)) * run
        let head = mark + ray * far + up * (0.16 + 0.42 * run * abs(cos(Float(i))))
        let tail = mark + ray * (0.75 + (far - 0.75) * run) + up * 0.14
        let n = cross(head - tail, view)
        guard length_squared(n) > 0.0000001 else { continue }
        strip(
          [tail, head], Array(repeating: normalize(n) * (0.05 * (1 - u)), count: 2),
          C(1, 0.7, 0.3, 1 - u), 2)
      }
    }
  }

  private mutating func crater(
    _ p: V, _ axis: V, _ left: V, _ power: Float, _ grow: Float, _ sod: inout Sod
  ) {
    guard power > 0.004 else { return }
    let rings: [(Float, Float)] = [(0, 0.30), (0.35, 0.36), (0.62, 0.62), (0.86, 0.95), (1, 0.7), (1.13, 0.5)]
    func ring(_ i: Int, _ a: Float) -> Vertex {
      let (r, tone) = rings[i]
      let rough = 1 + 0.07 * sin(5 * a + 1) + 0.045 * sin(11 * a)
      let ray = axis * cos(a) + left * sin(a)
      let lit = 0.72 + 0.4 * max(0, -dot(ray, Sod.sun)) * smooth(r, 0.4, 0.9)
      let grain = 1 + 0.2 * sin(a * 17 + r * 23)
      let alpha = i == rings.count - 1 ? 0 : power
      return Vertex(
        position: p + ray * (r * rough * (0.62 + 0.24 * grow)) + V(0, 0.018, 0),
        color: C(Sod.loam * (tone * lit * grain), alpha))
    }
    let n = 44
    for i in 0..<(rings.count - 1) {
      for j in 0..<n {
        let a = Float(j) * 2 * .pi / Float(n)
        let b = Float(j + 1) * 2 * .pi / Float(n)
        let x = ring(i, a), y = ring(i, b), z = ring(i + 1, b), w = ring(i + 1, a)
        vertices.append(contentsOf: [x, y, z, z, w, x])
      }
    }
  }

  // The lawn tears into tongues. Each is a thick strip still hinged at the
  // outside: mown on its outer face, roots and loam on the face towards the
  // crater. They whip up, curl over and slap back down one after another.
  private mutating func crown(
    _ p: V, _ axis: V, _ left: V, radius: Float, height: Float, lean: Float, soil: Float,
    alpha: Float, seed: Float, _ sod: inout Sod
  ) {
    guard height > 0.008, alpha > 0.004 else { return }
    let up = V(0, 1, 0)
    let count = 14
    let rows = 7
    for i in 0..<count {
      let k = Float(i) + seed * 3.7
      let mid = (Float(i) + 0.16 * sin(k * 5)) * 2 * .pi / Float(count)
      let half = (.pi / Float(count)) * (1.08 + 0.34 * sin(k * 3.3))
      let near = dot(axis * cos(mid) + left * sin(mid), sod.view)
      // Open the foreground and send the strongest fold downrange.
      let forward = soil * cos(mid)
      let profile = 1 - (0.34 + 0.43 * soil) * max(0, near)
      let variation = 0.80 + 0.30 * sin(k * 2.63) + (i % 2 == 0 ? 0.16 : -0.16)
      let tall = height * variation * profile * (1 + 0.19 * forward)
      let hinge = min(1.62, lean * (1 + 0.24 * cos(k * 4.1)))
      func point(_ u: Float, _ s: Float, _ thick: Float) -> (V, V) {
        // A tongue bowed outward at the tip, swung about its root.
        let climb = tall * (s - 0.14 * s * s)
        let bow = tall * 0.42 * s * s
        let run = climb * sin(hinge) + bow * cos(hinge)
        let rise = climb * cos(hinge) - bow * sin(hinge)
        let taper = (1 - 0.80 * s * s) * (1 + 0.09 * sin(s * 11 + k))
        let a = mid + u * half * taper + 0.09 * s * sin(k)
        let ray = axis * cos(a) + left * sin(a)
        let tangent = hinge + 0.84 * s
        let out = ray * cos(tangent) - up * sin(tangent)
        let arch = 0.07 * tall * (1 - u * u)
        return (
          p + ray * (radius + run) + up * max(0.01 + 0.02 * s, rise) + out * (thick + arch),
          normalize(out + cross(up, ray) * (0.55 * u))
        )
      }
      let depth = 0.055 * min(1, height / 0.3) + 0.012
      var grid = [[(V, V)]](), back = [[(V, V)]]()
      for j in 0...rows {
        let s = Float(j) / Float(rows)
        grid.append((-2...2).map { point(Float($0) * 0.5, s, 0) })
        back.append((-2...2).map { point(Float($0) * 0.5, s, -depth * (1 - 0.6 * s)) })
      }
      // Lit from the smooth normal of the whole tongue, not each facet.
      func patch(_ g: [[(V, V)]], _ j: Int, _ q: Int, _ sign: Float, _ dye: (Float, Float) -> V) {
        let quad = [(j, q), (j, q + 1), (j + 1, q + 1), (j + 1, q)]
        let v = quad.map { g[$0.0][$0.1].0 }
        let n = cross(v[2] - v[0], v[3] - v[1])
        guard length_squared(n) > 1e-13 else { return }
        let outward = g[j][q].1 * sign
        guard dot(n, sod.view) * (dot(n, outward) >= 0 ? 1 : -1) > 0 else { return }
        let c = quad.map { at -> C in
          let s = Float(at.0) / Float(rows)
          let grain = 1 + 0.17 * sin(k * 7 + Float(at.0) * 2.1 + Float(at.1) * 3.7)
          let normal = g[at.0][at.1].1 * sign
          return C(dye(s, Float(at.1)) * (Sod.key(normal) * grain * (0.6 + 0.4 * smooth(s, 0, 0.4))), alpha)
        }
        sod.add(v[0], v[1], v[2], c[0], c[1], c[2])
        sod.add(v[0], v[2], v[3], c[0], c[2], c[3])
      }
      for j in 0..<rows {
        for q in 0..<4 {
          patch(grid, j, q, 1) { s, _ in Sod.grass * (1 - 0.5 * s) + Sod.lime * (0.38 * s) }
          patch(back, j, q, -1) { s, e in
            // Darker seams of topsoil under the sward, clay at the root.
            let band = 0.5 + 0.5 * sin(s * 9 + e * 0.7 + k)
            return Sod.loam * (1.12 - 0.35 * s) * (1 - 0.45 * band) + Sod.soil * (0.5 * band)
          }
        }
        for e in [0, 4] {
          let a = grid[j][e].0, b = back[j][e].0, c = back[j + 1][e].0, d = grid[j + 1][e].0
          let n = cross(c - a, d - b)
          guard length_squared(n) > 1e-13 else { continue }
          let side = a - grid[j][2].0
          let normal = normalize(n) * (dot(n, side) >= 0 ? 1 : -1)
          guard dot(normal, sod.view) > 0 else { continue }
          let key = Sod.key(normal)
          let turf = C(Sod.grass * key, alpha), earth = C(Sod.loam * (0.8 * key), alpha)
          sod.add(a, b, c, turf, earth, earth)
          sod.add(a, c, d, turf, earth, turf)
        }
      }
      // Mown blades along the outer face and a ragged tip.
      let across = grid[0][4].0 - grid[0][0].0
      for j in 1...rows {
        for q in 0..<5 where (j + q + i) % 2 == 0 || j == rows {
          let (at, out) = grid[j][q]
          let stem = grid[j][q].0 - grid[j - 1][q].0
          let grow = length_squared(stem) > 1e-9 ? normalize(stem) : up
          let f = Float(q * 7 + j * 3) + k
          sod.blade(
            at, (out * (0.55 + 0.2 * sin(f)) + grow * 0.85) * (0.115 * min(1, height * 3)),
            across, 0.82 + 0.3 * sin(f * 1.7), alpha)
        }
      }
      guard soil > 0 else { continue }
      // Pale roots trailing off the torn face.
      for j in stride(from: 2, through: rows, by: 2) {
        for q in [1, 3] {
          let (at, out) = back[j][q]
          let f = Float(j * 5 + q) + k
          let tip = at - out * (0.07 + 0.03 * sin(f)) - up * (0.09 + 0.05 * cos(f))
          let w = across * (0.02 / max(0.05, length(across)))
          guard dot(-out, sod.view) > 0 else { continue }
          let straw = C(0.78, 0.55, 0.27, alpha)
          sod.add(at - w, at + w, tip, C(Sod.loam, alpha), C(Sod.loam, alpha), straw)
        }
      }
    }
  }

  // A bump travelling through the carpet. Dense standing blades make the
  // crest, so it reads as the same lawn rather than a disc on top of it.
  private mutating func swell(
    _ p: V, _ axis: V, _ left: V, radius: Float, height: Float, alpha: Float, seed: Float,
    _ sod: inout Sod
  ) {
    guard height > 0.004, alpha > 0.004 else { return }
    let up = V(0, 1, 0)
    let steps = 72
    let profile: [(Float, Float, Float)] = [
      (-0.20, 0, 0), (-0.09, 0.62, 0.75), (0, 1, 1), (0.08, 0.7, 0.8), (0.17, 0, 0),
    ]
    func spot(_ j: Int, _ q: Int) -> (V, C) {
      let a = Float(j % steps) * 2 * .pi / Float(steps)
      let ray = axis * cos(a) + left * sin(a)
      let wobble = 0.05 * sin(3 * a + seed) + 0.03 * sin(7 * a - seed)
      let high = height * (0.86 + 0.24 * sin(5 * a + seed * 2))
      let (dr, y, w) = profile[q]
      let n = normalize(up + ray * (dr * 6))
      let tone = Sod.key(n) * (0.95 + 0.22 * sin(Float(j) * 2.7 + Float(q)))
      let dye = Sod.grass * 0.72 + Sod.lime * (0.13 * y)
      return (p + ray * (radius + wobble + dr) + up * (0.012 + high * y), C(dye * tone, alpha * w))
    }
    for j in 0..<steps {
      for q in 0..<(profile.count - 1) {
        let (a, x) = spot(j, q), (b, y) = spot(j + 1, q)
        let (c, z) = spot(j + 1, q + 1), (d, w) = spot(j, q + 1)
        guard dot(cross(d - a, b - a), sod.view) * 1 > 0 else { continue }
        sod.add(a, b, c, x, y, z)
        sod.add(a, c, d, x, z, w)
      }
      for q in 1...3 {
        let (at, _) = spot(j, q)
        let f = Float(j) * 2.399 + Float(q) * 1.7 + seed
        let out = normalize(at - p)
        let side = cross(up, out)
        let lean = out * (0.35 + 0.3 * Float(q - 2)) + up + side * (0.4 * sin(f))
        sod.blade(
          at + side * (0.03 * cos(f * 3)), lean * (0.1 + 0.04 * sin(f * 2)), side,
          0.62 + 0.24 * sin(f * 5), alpha)
      }
    }
  }
}
