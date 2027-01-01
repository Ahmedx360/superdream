import simd

// Keep the wake in world space across turns and route seams. No stage-wide
// clock drives the water; each ripple retains its own origin and age.
struct SurfWake {
  typealias C = SIMD4<Float>
  typealias V = SIMD3<Float>
  private struct Sample {
    var point: V2
    let normal: V2
    let energy, clock: Float
    var age: Float = 0
  }
  private struct Splash {
    var point: V2
    let strength: Float
    var age: Float = 0
  }
  private var history = [Sample]()
  private var rings = [Splash]()
  private var callArc: (V, V, Float, Float)?
  private var surface: Float = 0
  private var contact = C.zero
  // Heading times speed, and how fast the course turns, in radians a tile.
  // The shader bends the trailing waves along the path with it.
  private var course = V2.zero
  private var bend: Float = 0
  private var last: (point: V2, forward: V2)?
  private var column: DiveColumn?
  var submerged: Bool { column != nil }

  private var load: Float = 200
  var compression: Float { load >= 34 ? 0 : 0.08 * cos(load * 0.238) * exp(-0.096 * load) }

  // The field uses elevation 1 at the waterline. Reject foam segments
  // over grass or sand instead of cutting perfect circles across a bank.
  private var cells = [UInt16]()
  private var width = 0
  mutating func shore(_ field: Follow) {
    cells = field.cells
    width = field.width
  }
  private func wet(_ p: V) -> Bool {
    let x = Int(p.x.rounded())
    let z = Int(p.z.rounded())
    if x < 0 || x >= width || z < 0 || z * width + x >= cells.count { return true }
    return cells[z * width + x] >> 12 == 1
  }

  mutating func rebase(_ shift: V2) {
    for i in history.indices { history[i].point += shift }
    for i in rings.indices { rings[i].point += shift }
    last?.point += shift
    column?.rebase(shift)
  }
  mutating func advance() {
    contact = .zero
    course = .zero
    callArc = nil
    for i in history.indices { history[i].age += 1 }
    for i in rings.indices { rings[i].age += 1 }
    history.removeAll { $0.age > 38 }
    rings.removeAll { $0.age > 43 }
    if load < 34 { load += 1 }
  }
  mutating func splash(_ center: V2, surface: Float, landing: Bool) {
    if landing { load = 0 }
    self.surface = surface
    rings.append(Splash(point: center, strength: landing ? 1 : 0.72))
  }
  mutating func call(_ hand: V2, center: V2, age: Float, amount: Float) {
    if age >= 14 && age <= 42 {
      callArc = (
        V(hand.x, 1.13, hand.y), V(center.x, 0.52, center.y), max(0, min(1, (age - 14) / 14)),
        amount
      )
    }
  }
  mutating func sample(
    _ center: V2, forward: V2, level: Float, amount: Float, power: Float, clock: Float
  ) {
    column = nil
    surface = level

    contact = C(center.x, center.y, amount, level)
    course = forward * (power * amount)
    if let last {
      let step = distance(last.point, center)
      let turn = atan2(
        forward.x * last.forward.y - forward.y * last.forward.x, dot(forward, last.forward))
      if step > 0.012, step < 0.5 {
        bend += (max(-0.55, min(0.55, turn / step)) - bend) * 0.09
      }
    }
    last = (center, forward)
    if power > 0.11 && amount > 0.97
      && history.last.map({ distance($0.point, center) > 0.071 }) != false
    {
      history.append(
        Sample(point: center, normal: V2(forward.y, -forward.x), energy: power, clock: clock))
    }
    if power < 0.06 && amount > 0.99 && Int(clock) % 36 == 11 {
      rings.append(Splash(point: center, strength: 0.28))
    }
  }

  mutating func dive(_ rider: Pose, power: Float, clock: Float, stroke: Float) {
    if column == nil { column = DiveColumn() }
    column?.sample(rider, power: power, clock: clock, stroke: stroke)
  }

  func waterColumn(_ turf: inout BattleInk.Turf, _ ink: inout BattleInk, quiet: Bool) {
    column?.draw(&turf, &ink, quiet: quiet, rock: rock)
  }
  // How much of the water around a point is taken up by reef, 0 to 1.
  private func rock(_ p: V2) -> Float {
    var sum: Float = 0, all: Float = 0
    let x = Int(p.x.rounded()), z = Int(p.y.rounded())
    for j in z - 1...z + 1 {
      for i in x - 1...x + 1 {
        let d = V2(Float(i), Float(j)) - p
        let k = max(0, 1.5 - abs(d.x)) * max(0, 1.5 - abs(d.y))
        all += k
        if i >= 0, i < width, j >= 0, j * width + i < cells.count, cells[j * width + i] & 0xc00 != 0 { sum += k }
      }
    }
    return sum / all
  }

  func draw(_ turf: inout BattleInk.Turf, _ ink: inout BattleInk) {
    if let (origin, target, u, amount) = callArc {
      let p = origin + (target - origin) * u + V(0, 0.46 * sin(.pi * u), 0)
      let light = C(0.98, 0.56, 0.19, 1 - amount)
      let dx = V(0.079, 0, 0)
      let dy = V(0, 0.057, -0.052)
      ink.quad(p - dx, p + dy, p + dx, p - dy, light, C(1, 0.91, 0.62, 1 - amount))
      let strength = sin(.pi * amount)
      if strength > 0 {
        ink.strip(
          [target - dx * 7, target + dx * 7], [dy * 7, dy * 7], C(0.36, 0.92, 1, strength), 2)
      }
    }
    if contact.z > 0.001 || !rings.isEmpty {
      turf.direction.z = -27
      turf.fronts.1 = contact
      (turf.direction.x, turf.direction.y) = (course.x, course.y)
      turf.fronts.0.w = bend
      if let wave = rings.last {
        turf.fronts.2 = C(wave.point.x, wave.point.y, wave.age, wave.strength)
      }
    }
    for ring in rings {
      let age = ring.age / 44
      let strength = (1 - age) * ring.strength
      let radius = 0.22 + 1.56 * (1 - (1 - age) * (1 - age)) * sqrt(ring.strength)
      let point = V(ring.point.x, surface + 0.055, ring.point.y)
      for i in 0..<32 {
        let a = Float(i) * (.pi / 16)
        let crest = sin(a * 5 + ring.age * 0.31) + 0.41 * cos(a * 11 + 1.21)
        let axis = V(cos(a), 0, sin(a))
        let next = V(cos(a + 0.185), 0, sin(a + 0.185))
        let rim = radius + 0.026 * crest
        let p = point + axis * rim
        guard wet(p) else { continue }
        let white = C(0.73, 0.98, 1, strength * max(0, 0.65 + 0.34 * crest))
        let blue = C(0.16, 0.69, 0.94, strength * 0.43)
        let h = V(0, strength * 0.063, 0)
        ink.quad(
          p, point + next * rim, point + next * (rim - 0.073) + h, p - axis * 0.073 + h, blue, white
        )
        guard ring.strength > 0.4 else { continue }
        let t = ring.age / (14 + Float(i % 9))
        if t >= 1 { continue }
        let arc = ring.strength * 4 * t * (1 - t)
        let tip =
          point + axis * (0.235 + t * (0.67 + 0.3 * cos(a * 11)))
          + V(0, arc * (0.28 + 0.155 * crest), 0)
        let delta = V(-axis.z, 0, axis.x) * (0.042 * (1 - t))
        let up = V(0, (0.076 + 0.03 * crest) * (1 - t), 0)
        ink.quad(tip - delta, tip + up, tip + delta, tip - up, white, blue)
      }
    }
    for side: Float in [-1, 1] {
      var prior: (V, V, V, C, C)?
      for sample in history {
        let lifetime = sample.age / 39
        let pulse = sin(0.56 * sample.clock + side)
        let fleck = sin(sample.clock * 2.14 + side * 4.07)
        let intensity = sample.energy * (1 - lifetime) * (1 - lifetime)
        let facing = V(-sample.normal.y, 0, sample.normal.x)
        let normal = V(sample.normal.x, 0, sample.normal.y) * side
        let root = V(sample.point.x, surface + 0.043, sample.point.y)
        let width = 0.417 + 0.027 * sample.age + 0.059 * pulse + 0.022 * fleck
        let lift = V(0, intensity * (0.047 + 0.023 * pulse), 0)
        let edge = root + normal * width + facing * 0.18 + lift
        guard wet(edge) else {
          prior = nil
          continue
        }
        let mid = edge - normal * (0.032 + 0.044 * intensity + 0.025 * fleck) + lift
        let base = mid - normal * (0.169 + 0.25 * lifetime) - lift * 1.52
        let white = C(0.73, 0.94, 1, intensity * max(0, 0.62 + 0.32 * pulse + 0.22 * fleck))
        let blue = C(0.093, 0.76, 0.91, intensity * 0.48)
        if let (a, b, c, d, e) = prior {
          ink.quad(a, b, mid, edge, d, white)
          ink.quad(b, c, base, mid, e, blue)
        }
        prior = (edge, mid, base, white, blue)
        if sample.age < 13 {
          let u = sample.age / 13
          let tip =
            edge + facing * (0.24 + 0.19 * fleck) + normal * (u * 0.29)
            + V(0, u * (1 - u) * (1.48 + 0.93 * pulse), 0)
          let v = V(1, 0, 0) * (0.049 * (1 - u))
          let up = V(0, 0.061, -0.042) * (1 - u)
          ink.quad(tip - v, tip + up, tip + v, tip - up, white, white)
        }
        if sample.age < 21 && fleck > 0 {
          let tangent = facing * (0.057 + fleck * 0.07)
          let span = normal * (0.032 + 0.021 * pulse)
          let foam = edge + normal * (0.036 + fleck * 0.095) + facing * 0.044
          ink.quad(foam - span, foam - tangent, foam + span, foam + tangent, white, blue)
        }
        if sample.age > 6 && fleck > 0.05 {
          let churn = root + normal * (0.161 + 0.161 * pulse + 0.203 * fleck)
          let along = facing * (0.128 + 0.084 * pulse)
          let dx = normal * (0.034 + 0.022 * pulse)
          ink.quad(churn - along, churn + dx, churn + along, churn - dx, blue, white * 0.72)
        }
      }
    }
  }
}

// Water has its own reference frame. Released air keeps a little of the
// diver's original momentum and the current takes it from there. The fine
// suspended particles live in tiles so they don't move with the camera.
private struct DiveColumn {
  typealias C = SIMD4<Float>
  typealias V = SIMD3<Float>
  private struct Bubble {
    var p, velocity: V
    let radius, spin: Float
    var age: Float = 0
  }

  private var bubbles = [Bubble]()
  private var anchor = V2.zero, shift = V2.zero
  private var flow = V2.zero
  private var seconds: Float = 0

  mutating func rebase(_ delta: V2) {
    shift -= delta
    for i in bubbles.indices { bubbles[i].p += V(delta.x, 0, delta.y) }
  }

  mutating func sample(_ rider: Pose, power: Float, clock: Float, stroke: Float) {
    let forward = V2(sin(rider.yaw), cos(rider.yaw))
    anchor = rider.position
    flow = forward * power
    seconds = clock / 60
    for i in bubbles.indices {
      let angle = bubbles[i].age * 0.135 + bubbles[i].spin
      let drift = V(0.006 + 0.011 * cos(angle), 0.019 + bubbles[i].radius * 0.26, 0.007 * sin(angle))
      bubbles[i].velocity += (drift - bubbles[i].velocity) * 0.071
      bubbles[i].p += bubbles[i].velocity
      bubbles[i].age += 1
    }
    bubbles.removeAll { $0.age >= 130 }

    let face = V(forward.x, 0, forward.y), side = V(forward.y, 0, -forward.x)
    let base = V(anchor.x, rider.lift, anchor.y)
    let breath = Int(clock) % 174
    if [6, 9, 12, 14, 17, 21, 26, 30, 32, 38, 49].contains(breath) {
      let phase = clock * 2.61
      let mask = base + V(0, 1.22, 0) + face * (0.21 + rider.tilt) - side * 0.115
      let initial = side * (0.012 * sin(phase) - 0.016) + face * (0.024 + 0.029 * power)
      let radius: Float = breath == 12 || breath == 32 ? 0.094 : 0.05 + 0.017 * sin(phase)
      bubbles.append(Bubble(p: mask, velocity: initial + V(0, 0.022, 0), radius: radius, spin: phase))
    }
    if power > 0.31 && Int(clock) % 4 == 0 {
      let s: Float = sin(stroke) > 0 ? -1 : 1
      let tip = base - V(0, 0.21, 0) + side * (s * 0.43) - face * 0.19
      let drift = side * (s * 0.027) - face * (0.018 * power)
      bubbles.append(Bubble(p: tip, velocity: drift, radius: 0.024 + cos(stroke) * 0.009, spin: stroke))
    }
  }

  func draw(_ turf: inout BattleInk.Turf, _ ink: inout BattleInk, quiet: Bool, rock: (V2) -> Float) {
    turf = BattleInk.Turf()
    turf.direction = C(flow.x, flow.y, -28, 0)
    turf.fronts.1 = C(shift.x, shift.y, quiet ? 0 : seconds, 1)
    guard !quiet else { return }
    let right = V(1, 0, 0), up = V(0, 0.67, -0.74)
    for bubble in bubbles {
      let q = bubble.age / 130
      let r = bubble.radius * (0.86 + 0.48 * q)
      let strength = min(1, q * 13, 4 * (1 - q))
      let stretch = 1 + 0.091 * sin(bubble.spin + 29 * q)
      let dx = right * (r * stretch), dy = up * (r / stretch)
      func vertex(_ u: Float, _ v: Float) -> BattleInk.Vertex {
        .init(position: bubble.p + dx * u + dy * v, color: C(0.43, 0.92, 1, strength),
              brush: C(u, v, 12, 0))
      }
      let a = vertex(-1, -1), b = vertex(1, -1), c = vertex(1, 1), d = vertex(-1, 1)
      ink.vertices.append(contentsOf: [a, b, c, a, c, d])
    }
    shoals(&ink, rock)
    let origin = anchor + shift
    let x = Int(floor(origin.x / 1.46)), z = Int(floor(origin.y / 1.46))
    for ix in (x - 6)...(x + 6) {
      for iz in (z - 6)...(z + 6) {
        let hash = UInt32(truncatingIfNeeded: ix &* 73856093 ^ iz &* 19349663) &* 2654435761
        let phase = Float(hash >> 24)
        let drift = phase + seconds * (0.3 + 0.14 * sin(phase))
        let tile = 1.46 * V2(Float(ix), Float(iz))
        let offset = V2(Float(hash & 255), Float(hash >> 8 & 255)) * 0.0057
        let pos = tile + offset + V2(0.34 * sin(drift), 0.23 * cos(drift))
        let alpha = min(1, (7.4 - distance(pos, origin)) * 0.62)
        guard alpha > 0 else { continue }
        let height = 0.28 + Float(hash >> 16 & 255) * 0.012 + 0.19 * cos(0.87 * drift)
        let center = V(pos.x - shift.x, height, pos.y - shift.y)
        // Most is dust. Now and then a flake drifts by close to the eye.
        let flake = hash & 15 == 0
        let size: Float = flake ? 0.052 : 0.021 + 0.009 * cos(phase)
        let light = C(0.62, 0.95, 0.93, alpha * (flake ? 0.24 : 0.46 + 0.3 * sin(2 * drift)))
        func corner(_ u: Float, _ v: Float) -> BattleInk.Vertex {
          .init(position: center + right * (u * size) + up * (v * size), color: light, brush: C(u, v, 15, 0))
        }
        let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
        ink.vertices.append(contentsOf: [a, b, c, a, c, d])
      }
    }
  }

  // The fish whose shadows diveShoal draws on the ground, with their young in
  // tow. Both follow from the clock alone, so swimmer and shadow stay together.
  private func shoals(_ ink: inout BattleInk, _ rock: (V2) -> Float) {
    let t = seconds, here = anchor + shift
    let period = V2(15, 9), turn = V2(0.935, 0.355)
    func inward(_ p: V2) -> V2 { V2(turn.x * p.x - turn.y * p.y, turn.y * p.x + turn.x * p.y) }
    func outward(_ q: V2) -> V2 { V2(turn.x * q.x + turn.y * q.y, turn.x * q.y - turn.y * q.x) }
    let drift = V2(0.83 * t, 0), center = ((inward(here) - drift) / period).rounded(.toNearestOrAwayFromZero)
    for cx in -1...1 {
      for cz in -1...1 {
        let cell = center + V2(Float(cx), Float(cz))
        let order = cell.x * 4.3 + cell.y * 1.88
        let place = V2(1.42 * sin(order), 0.97 * cos(order + 1.35) + 0.23 * sin(0.88 * t + order))
        let kind = Int(abs(cell.x * 5 + cell.y * 3)) % 3
        for i in 0..<20 {
          let n = Float(i), young = i > 5
          let phase = order + n * 2.28
          var lane = V2(1.07 - 0.61 * abs(2 - n), 0.46 * n - 1.19)
          if young { lane = V2(-0.9 - 0.17 * (n - 6) + 0.5 * sin(n * 4.1), 1.5 * sin(n * 2.4)) }
          lane += V2(0.69 * cos(phase) + 0.32 * sin(0.97 * t - phase), 0.25 * sin(phase + 0.71 * t))
          let height = 1.95 + 0.42 * sin(n * 1.9 + order) + 0.12 * sin(0.6 * t + n)
          let light = outward(cell * period + drift + place + lane)
          var ground = light - height * V2(-0.52, 0.27) - shift
          let range = distance(ground, anchor)
          guard range < 13 else { continue }
          // Close by one would see a fish swim into the reef. It keeps to open
          // water there and is lost in the haze where there is none.
          let near = min(1, max(0, (ground.y - anchor.y + 1.5) * 0.5, (7 - range) * 0.7))
          var open: Float = 1
          if near > 0 {
            let e: Float = 0.5
            let slope = V2(rock(ground + V2(e, 0)) - rock(ground - V2(e, 0)), rock(ground + V2(0, e)) - rock(ground - V2(0, e)))
            ground -= slope * (1.1 * near)
            open = 1 - near * min(1, max(0, (rock(ground) - 0.3) * 8))
          }
          guard open > 0 else { continue }
          let course = V2(0.83 + 0.31 * cos(0.97 * t - phase), 0.18 * cos(phase + 0.71 * t) + 0.2 * cos(0.88 * t + order))
          fish(&ink, V(ground.x, height, ground.y), normalize(outward(course)), young ? 0.36 : 0.86 + 0.1 * sin(phase),
               beat: (young ? 9.4 : 6.1) * t + phase, turn: 0.22 * sin(0.8 * t + phase), kind: kind, range: range, open: open)
        }
      }
    }
  }

  // Half height above and below the middle line and half width, nose to tail.
  private static let shape: [(x: Float, top: Float, low: Float, wide: Float)] = [
    (0.500, 0.012, 0.014, 0.008), (0.470, 0.046, 0.044, 0.030), (0.410, 0.082, 0.077, 0.050), (0.310, 0.119, 0.112, 0.066),
    (0.170, 0.146, 0.138, 0.074), (0.010, 0.143, 0.132, 0.069), (-0.140, 0.108, 0.098, 0.052), (-0.280, 0.063, 0.057, 0.030),
    (-0.390, 0.035, 0.033, 0.014), (-0.440, 0.036, 0.035, 0.008),
  ]
  private static let coarse = [0, 2, 4, 6, 8].map { shape[$0] }

  private func fish(_ ink: inout BattleInk, _ at: V, _ heading: V2, _ length: Float, beat: Float, turn: Float,
                    kind: Int, range: Float, open: Float) {
    let view = V(0, 0.74, 0.67), sun = normalize(V(0.52, 1, -0.27))
    // Never in front of the swimmer.
    let gap = at - V(anchor.x, 0.9, anchor.y), along = dot(gap, view)
    let clear = open * (along < 0 ? 1 : min(1, max(0, (simd_length(gap - view * along) - 0.7) * 2.2)))
    guard clear > 0 else { return }
    let ahead = V(heading.x, 0, heading.y), side = V(-heading.y, 0, heading.x), up = V(0, 1, 0)
    let back = [V(0.035, 0.17, 0.42), V(0.62, 0.13, 0.03), V(0.50, 0.30, 0.03)][kind]
    let flank = [V(0.20, 0.62, 0.95), V(1.0, 0.45, 0.10), V(1.0, 0.77, 0.16)][kind]
    let belly = [V(0.86, 0.97, 1.0), V(1.0, 0.90, 0.76), V(1.0, 0.97, 0.80)][kind]
    let haze = V(0.014, 0.13, 0.25)
    let murk = 1 - exp2(-0.0165 * pow(max(range - 2.4, 0), 1.75))
    // A wave runs down the body and grows towards the tail, over the bend of a turn.
    func sway(_ x: Float) -> Float {
      let back = 0.5 - x
      return (0.012 + 0.135 * back * back + 0.03 * back) * sin(4.6 * x + beat) + turn * (x - 0.1) * (x - 0.1)
    }
    func spot(_ x: Float, _ h: Float, _ w: Float) -> V { at + (ahead * x + up * h + side * (w + sway(x))) * length }
    func lit(_ n: V, _ paint: V, _ alpha: Float = 1) -> C {
      let key = max(0, 0.25 + 0.75 * dot(n, sun))
      let gleam = pow(max(0, dot(n, normalize(view + sun))), 22) * 0.34
      var c = paint * (V(0.36, 0.50, 0.58) + V(0.74, 0.74, 0.64) * key) + V(0.5, 0.75, 0.78) * gleam
      c += (haze - c) * (murk * 0.94)
      return C(c.x, c.y, c.z, clear * alpha)
    }
    func fan(_ points: [(V, C)]) {
      for i in 1..<points.count - 1 {
        for p in [points[0], points[i], points[i + 1]] { ink.vertices.append(.init(position: p.0, color: p.1)) }
      }
    }
    func web(_ a: [(V, C)], _ b: [(V, C)]) {
      for i in 1..<a.count {
        for p in [a[i - 1], b[i - 1], b[i], a[i - 1], b[i], a[i]] { ink.vertices.append(.init(position: p.0, color: p.1)) }
      }
    }
    let fine = length > 0.5 && range < 9
    let rings = fine ? Self.shape : Self.coarse
    let count = fine ? 12 : 6
    let fin = flank * 0.75 + back * 0.25
    let finUp = normalize(up + side * 0.3)
    // The tail opens from the root into two lobes, thin towards its edge.
    let root = [spot(-0.42, 0.034, 0), spot(-0.43, 0, 0), spot(-0.42, -0.034, 0)].map { ($0, lit(finUp, fin)) }
    let mid = [spot(-0.54, 0.115, 0), spot(-0.525, 0, 0), spot(-0.54, -0.115, 0)].map { ($0, lit(finUp, fin, 0.92)) }
    let end = [spot(-0.68, 0.185, 0), spot(-0.565, 0, 0), spot(-0.68, -0.185, 0)].map { ($0, lit(finUp, belly * 0.5 + flank * 0.5, 0.45)) }
    web(root, mid)
    web(mid, end)
    // Along the spine, and a small one below.
    let ridge: [(Float, Float, Float)] = [(0.24, 0.128, 0.0), (0.16, 0.138, 0.085), (0.04, 0.136, 0.098), (-0.09, 0.118, 0.066), (-0.21, 0.08, 0.055)]
    web(ridge.map { (spot($0.0, $0.1, 0), lit(finUp, fin)) },
        ridge.map { (spot($0.0 - 0.6 * $0.2, $0.1 + $0.2, 0), lit(finUp, flank, 0.55)) })
    if fine {
      fan([(spot(-0.12, -0.10, 0), lit(finUp, fin)), (spot(-0.25, -0.17, 0), lit(finUp, flank, 0.5)), (spot(-0.27, -0.055, 0), lit(finUp, fin))])
    }
    let flap = 0.5 + 0.35 * sin(0.7 * beat)
    func paddle(_ s: Float) {
      let n = normalize(up + side * (0.4 * s))
      let out = 0.13 * flap
      fan([(spot(0.23, -0.045, 0.066 * s), lit(n, fin)), (spot(0.13, -0.05 + 0.02 * flap, (0.085 + out) * s), lit(n, flank, 0.7)),
           (spot(0.03, -0.085, (0.085 + 0.8 * out) * s), lit(n, belly, 0.45)), (spot(0.12, -0.085, 0.07 * s), lit(n, fin, 0.8))])
    }
    let away: Float = dot(side, view) > 0 ? -1 : 1
    paddle(away)
    // The body. Colours belong to the corners, so light runs smoothly over it.
    var grid = [[V]](), tint = [[C]]()
    for r in rings {
      grid.append((0..<count).map { k in
        let a = Float(k) * 2 * .pi / Float(count), h = cos(a)
        return spot(r.x, h * (h > 0 ? r.top : r.low), sin(a) * r.wide)
      })
    }
    for (i, r) in rings.enumerated() {
      let fore = grid[max(0, i - 1)], aft = grid[min(rings.count - 1, i + 1)], core = spot(r.x, 0, 0)
      tint.append((0..<count).map { k in
        var n = cross(grid[i][(k + 1) % count] - grid[i][(k + count - 1) % count], aft[k] - fore[k])
        if dot(n, grid[i][k] - core) < 0 { n = -n }
        n = simd_length(n) > 1e-9 ? normalize(n) : ahead
        let h = cos(Float(k) * 2 * .pi / Float(count))
        let dark = min(1, max(0, (h - 0.15) / 0.75)), pale = min(1, max(0, (0.28 - h) / 0.6))
        var paint = flank + (back - flank) * (dark * dark * (3 - 2 * dark))
        paint += (belly - paint) * (pale * pale * (3 - 2 * pale))
        // The edge of the gill cover.
        if fine && r.x == 0.31 { paint *= 0.8 }
        return lit(n, paint)
      })
    }
    for front in [false, true] {
      for i in 1..<rings.count {
        for k in 0..<count {
          let m = (k + 1) % count
          let a = grid[i - 1][k], b = grid[i][k], c = grid[i][m], d = grid[i - 1][m]
          var n = cross(c - a, d - b)
          if dot(n, a + c - 2 * spot(rings[i].x, 0, 0)) < 0 { n = -n }
          let size = simd_length(n)
          guard size > 1e-9 else { continue }
          let facing = dot(n, view) / size
          guard front ? facing > 0 : facing > -0.4 && facing <= 0 else { continue }
          let ca = tint[i - 1][k], cb = tint[i][k], cc = tint[i][m], cd = tint[i - 1][m]
          for p in [(a, ca), (b, cb), (c, cc), (a, ca), (c, cc), (d, cd)] {
            ink.vertices.append(.init(position: p.0, color: p.1))
          }
        }
      }
    }
    paddle(-away)
    for s in [Float(1), -1] where dot(side * s, view) > -0.35 {
      // A pale ring, the pupil and a glint of the surface above.
      let sides = fine ? 10 : 6
      func disc(_ x: Float, _ h: Float, _ radius: Float, _ lift: Float, _ paint: V) {
        let shade = paint + (haze - paint) * (murk * 0.94)
        let color = C(shade.x, shade.y, shade.z, clear)
        fan((0..<sides).map { k in
          let a = Float(k) * 2 * .pi / Float(sides)
          return (spot(x + radius * cos(a), h + radius * sin(a), (0.047 + lift - 0.35 * radius * sin(a)) * s), color)
        })
      }
      if fine { disc(0.395, 0.026, 0.025, 0.003, belly * 0.9) }
      disc(0.397, 0.026, fine ? 0.017 : 0.024, 0.005, V(0.01, 0.025, 0.045))
      if fine { disc(0.403, 0.034, 0.006, 0.007, V(0.9, 1, 1)) }
    }
  }
}
