import simd

// Wattson's floor is rewritten by the actual switch scripts. Each socket
// samples its own blocking cell. Defeating the Leader turns both banks off.
struct Circuit {
  static let map: Int32 = 10
  static func key(_ index: Int) -> Int32 { 9300 + Int32(index) }
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  struct Socket: Decodable {
    let x, y, z: Float
    var point: V { V(x, y, z) }
  }
  struct Beam: Decodable {
    let x, z: Int
    let from, to: Socket
    let bank: String
    let on: UInt16
  }
  struct Button: Decodable {
    let x, z: Int
    let y: Float
    let pressed: UInt16
  }
  struct Layout: Decodable {
    let beams: [Beam]
    let switches: [Button]
  }
  private struct Pulse {
    var on: Bool
    var age: Float = 64
    var strength: Float
    init(_ state: Bool) {
      on = state
      strength = state ? 1 : 0
    }
    mutating func step(_ value: Bool) {
      if value != on {
        age = 0
        on = value
      } else {
        age = min(age + 1, 64)
      }
      strength += ((on ? 1 : 0) - strength) * (on ? 0.37 : 0.57)
    }
  }

  private var layout: Layout?
  private var clock: Float = 0
  private var spans = [Pulse]()
  private var keys = [Pulse]()
  var active: Bool { layout != nil }
  var gates: [Bool] { spans.map(\.on) }

  mutating func sample(_ specification: Layout?, follow: inout Follow) {
    guard let spec = specification, follow.width == 10, follow.height == 21,
      follow.cells.count == 210
    else {
      self = Self()
      return
    }
    // The analog collision projector and the renderer see the same grid,
    // even when restoring a save in the middle of a switch activation.
    regionCells(&follow.cells, 210)
    func tile(_ x: Int, _ z: Int) -> UInt16 {
      guard (0..<10).contains(x), (0..<21).contains(z) else { return 0 }
      return follow.cells[x + z * 10] & 0x3ff
    }
    if layout == nil || spans.count != spec.beams.count || keys.count != spec.switches.count {
      layout = spec
      spans = spec.beams.map { Pulse(tile($0.x, $0.z) == $0.on) }
      keys = spec.switches.map { Pulse(tile($0.x, $0.z) == $0.pressed) }
    }
    for (i, beam) in spec.beams.enumerated() {
      spans[i].step(tile(beam.x, beam.z) == beam.on)
    }
    for (i, button) in spec.switches.enumerated() {
      keys[i].step(tile(button.x, button.z) == button.pressed)
    }
    clock += 1
  }

  func buttons(_ poses: inout [Int32: Pose]) {
    guard let layout else { return }
    for (i, button) in layout.switches.enumerated() {
      poses[Self.key(i)] = Pose(
        position: V2(Float(button.x), Float(button.z)), lift: -0.018 * keys[i].strength, yaw: 0)
    }
  }

  // The electricity lives in the same depth buffer as the room. A ribbon
  // splits at each insulator into a hard core, corona and forked leader.
  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard let layout else { return }
    let tick = quiet ? 0 : clock
    let up = V(0, 1, 0)
    for (i, beam) in layout.beams.enumerated() {
      let pulse = spans[i]
      let energy = quiet ? (pulse.on ? Float(1) : 0) : pulse.strength
      let flare = quiet ? 0 : max(0, 1 - pulse.age / 15)
      if energy < 0.01 && flare == 0 { continue }
      let red = beam.bank == "red"
      let hue = red ? C(1, 0.082, 0.028, 1) : C(0.042, 0.99, 0.68, 1)
      let hot = red ? C(1, 0.78, 0.5, 1) : C(0.72, 1, 1, 1)
      let a = beam.from.point
      let b = beam.to.point
      let dir = normalize(b - a)
      let side = cross(up, dir)
      let width = abs(dir.x) > 0.5 ? up : side
      let seed = Float(i) * 13.87
      let phase = tick * 0.083 + seed
      let shimmer = 0.9 + 0.1 * sin(phase)
      if energy > 0.01 {
        // Low coloured bounce across the enamel seam, beneath the arc.
        let start = V(a.x, 0.026, a.z)
        let end = V(b.x, 0.026, b.z)
        let glow = C(hue.x, hue.y, hue.z, 0.21 * energy)
        for sign: Float in [-1, 1] {
          let edge = side * (0.38 * sign)
          ink.quad(start, end, end + edge, start + edge, glow, .zero)
        }
        var stroke = [V]()
        stroke.reserveCapacity(15)
        for j in 0...14 {
          let t = Float(j) / 14
          let u = seed + Float(j) * 41.77
          let edge = min(1, min(t, 1 - t) * 6)
          let wave = sin(u + tick * 0.19) * 0.096 + cos(phase + u * 1.2) * 0.041
          let bend = side * (sin(u * 8.4 + tick * 0.17) * 0.105) + up * wave
          stroke.append(a + (b - a) * t + bend * edge)
        }
        let thickness = energy * (0.128 + 0.044 * flare)
        let radiance = C(hue.x, hue.y, hue.z, energy * (0.82 + flare) * shimmer)
        ink.strip(stroke, Array(repeating: width * thickness, count: stroke.count), radiance, 1)
        let glowCore = C(hue.x, hue.y, hue.z, 0.85 * energy)
        let core = C(hot.x, hot.y, hot.z, energy)
        for j in 1..<stroke.count {
          let p = stroke[j - 1]
          let q = stroke[j]
          let r = width * (thickness * 0.25)
          ink.quad(p - r, p + r, q + r, q - r, glowCore, glowCore)
          let h = r * 0.42
          ink.quad(p - h, p + h, q + h, q - h, core, core)
        }
        for j in [3, 8] {
          let root = stroke[j]
          let fork = width * (j == 3 ? 0.21 : -0.18)
          let mid = root + fork + dir * 0.18
          let cap = stroke[j + 4]
          let joint = mid + dir * 0.14 - width * (0.082 * sin(phase))
          ink.strip(
            [root, mid, joint, cap], [.zero, width * 0.065, width * 0.039, .zero], radiance * 0.64,
            1)
        }
      }
      for point in [a, b] {
        let y = up * (0.074 + 0.07 * flare)
        let x = V(y.y, 0, 0)
        let halo = C(hue.x, hue.y, hue.z, energy * 0.79 + flare * 0.7)
        ink.strip([point - x * 2.5, point + x * 0.72], [y * 2, y * 2], halo, 2)
        if flare > 0 {
          for j in 0..<5 {
            let angle = seed + Float(j) * 2.39
            let t = 1 - flare
            let ray = V(cos(angle), sin(angle) + 0.75, sin(angle * 4.1))
            let tip = point + ray * (t * 0.62) - up * (t * t * 0.74)
            let half = width * 0.026 * flare
            ink.quad(
              tip - half, tip + half, tip + ray * 0.092 + half, tip + ray * 0.092 - half, halo,
              hot * flare)
          }
        }
      }
    }
    for (i, s) in layout.switches.enumerated() {
      let key = keys[i]
      if !key.on && key.strength < 0.002 { continue }
      let k = quiet ? 0 : max(0, 1 - key.age / 21)
      let center = V(Float(s.x), s.y + 0.024, Float(s.z))
      for pulse in [false, true] {
        if pulse && k == 0 { continue }
        let radius: Float = pulse ? 0.41 + 0.43 * (1 - k) : 0.378
        let thickness: Float = pulse ? 0.042 * k : 0.025
        let color = C(1, 0.72, 0.16, (pulse ? k * 0.65 : 0.82) * key.strength)
        var last = V(0, 0, 1)
        for j in 1...28 {
          let angle = Float(j) * Float.pi / 14
          let n = V(sin(angle), 0, cos(angle))
          let p = center + last * radius
          let q = center + n * radius
          ink.quad(p, p + last * thickness, q + n * thickness, q, color, color)
          last = n
        }
      }
    }
  }
}
