import Metal
import simd

struct OrbitGym {
  static let map = Int32(OrbitGymMap)
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  typealias Matrix = simd_float4x4

  struct Site: Equatable {
    let point: V2
    let bank: UInt8
  }

  // Decode the installed grid once per visit. Four white plaques make one
  // two-by-two circuit. Its pivot is a tile intersection, never a blocker.
  struct Floor {
    var wheels = [Site]()
    var switches = [Site]()
    var pads = [V2]()

    init?() {
      var grid = [UInt16](repeating: 0, count: 26 * 36)
      regionCells(&grid, Int32(grid.count))
      for i in grid.indices {
        let p = V2(Float(i % 26), Float(i / 26))
        let t = grid[i] & 1023
        switch t {
        case 0x210...0x213:
          pads.append(p)
        case 0x250...0x274:
          let bank = UInt8((t - 0x250) / 8 + 1)
          if t & 7 == 1 {
            guard i % 26 < 25, i / 26 < 35, grid[i + 1] & 1023 == t + 1,
              grid[i + 26] & 1023 == t - 1, grid[i + 27] & 1023 == t + 2
            else { return nil }
            wheels.append(Site(point: p + V2(repeating: 0.5), bank: bank))
          } else if t & 7 >= 4 {
            switches.append(Site(point: p, bank: bank))
          }
        default: break
        }
      }
      guard wheels.count == 11, switches.count == 8, pads.count == 13 else { return nil }
    }
  }

  private(set) var floor: Floor?
  private(set) var state = OrbitGymState()
  private(set) var pieces = [OrbitGymPiece](repeating: .init(), count: Int(OrbitGymCount))
  private var loading = 0
  private var continuous = false
  private var pressure: Float = 0
  private var lit: Site?
  private var origin = V2.zero
  private var hero = V2.zero
  var active: Bool { floor != nil }

  private static func ease(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
  }

  private var time: Float { Float(state.tick % 4096) * (2 * .pi / 4096) }
  private var motion: Float { Float(state.travel) / 16 }
  private var transfer: Float {
    guard state.warp != 0 else { return 0 }
    return Float(state.warp < 0 ? state.fade : 16 - state.fade) / 16
  }
  var opacity: Float { 1 - Self.ease(0.52, 1, transfer) }

  // RegionFade would otherwise freeze the pose before reading a single
  // outgoing frame. Only mask the generic fade for a verified internal warp.
  // Keep the source under full cover during the 9–10 frame map rebuild.
  mutating func sample(map id: Int32, phase: RegionPhase) -> RegionPhase? {
    if active && phase == RegionLoad && state.warp < 0 && state.fade == 16 && loading < 16 {
      loading += 1
      return nil
    }
    if active && (phase == RegionBattlePan || phase == RegionBattleLoad) { return phase }
    var sample = OrbitGymState()
    guard id == Self.map, orbitGymRead(&sample, &pieces) else {
      if active { self = OrbitGym() }
      return phase
    }
    continuous = active && loading == 0 && sample.tick == state.tick &+ 1
    if floor == nil { floor = Floor() }
    guard active else { return phase }
    loading = 0
    state = sample
    origin = V2(Float(sample.x), Float(sample.z))
    if !continuous { hero = origin }
    // First wait is a sound completion, not a movement clock. Sink the
    // button under load. All slide distances come from the live sprites.
    if !continuous { lit = nil }
    if sample.bank != 0 { lit = Site(point: origin, bank: sample.bank) }
    let pressed: Float = sample.phase == 0 ? 0 : 1
    if !continuous || sample.phase == OrbitSlide { pressure = pressed }
    else { pressure += (pressed - pressure) * 0.32 }
    if pressure < 0.005 { lit = nil }
    if sample.phase != 0 || sample.warp != 0 { return RegionScript }
    return phase
  }

  // Analog projection cannot predict scripts or a trainer's challenge.
  // Forward a single unmodified D-pad sample, including rejected attempts.
  func command(_ pad: Pad) -> Int32 { pad.keys | pad.taps | pad.digital }

  func blocked(_ x: Int, _ z: Int) -> Bool {
    active && pieces.contains { p in
      !p.hidden && ((p.x == x && p.z == z) || (p.prevX == x && p.prevZ == z))
    }
  }

  static func position(_ p: OrbitGymPiece) -> V2 {
    let a = V2(Float(p.prevX), Float(p.prevZ))
    let b = V2(Float(p.x), Float(p.z))
    return a + (b - a) * (Float(p.step) / 16)
  }

  // Do not feed the ordinary eight-template limit back into the turntables.
  // Drawing and Follow share the same event IDs including both twins and
  // the far side of the green gate. Hidden objects never leave a ghost pose.
  mutating func stage(
    _ next: inout [Int32: Pose], previous: [Int32: Pose], follow: inout Follow
  ) {
    guard active, var avatar = next[255] else { return }
    hero = follow.position
    follow.others.removeAll(keepingCapacity: true)
    for (i, p) in pieces.enumerated() {
      let local = Int32(i + 1)
      let id = 1000 + local
      next[id] = nil
      if p.hidden { continue }
      let point = Self.position(p)
      let face = Int32(p.face)
      let actor = FieldActor(
        id: local, tx: Int32(p.x), tz: Int32(p.z), face: face, action: Int32(p.action),
        x: point.x, z: point.y, phase: Float(p.step) / 16, distant: !p.live, graphic: p.graphic)
      follow.others.append(actor)
      if p.graphic == OrbitGymStatue { continue }
      var person: Pose
      if continuous, let last = previous[id], distance(last.position, point) <= 0.8 {
        person = last
      } else {
        person = Pose(position: point, graphic: Int32(p.graphic), scale: 0.84, yaw: Pose.angle(face))
      }
      if p.bank == state.bank && state.phase == OrbitSlide {
        // Facing is locked for the entire one-cell translation. The ROM
        // changes it separately, after both feet have reached the new tile.
        person.position = point
        person.weight = 0
        person.lift = 0
        person.tilt = -0.045 * sin(.pi * motion)
      } else {
        person.stride(actor, toward: point, facing: face)
      }
      person.lift += support(at: point)
      next[id] = person
    }
    avatar.lift += support(at: hero)
    if state.warp != 0 {
      // Work from the grounded pose. Never integrate a spinning yaw back
      // into the next field step, even after restoring during the transfer.
      let t = transfer
      let coil = Self.ease(0, 1, t)
      let sign: Float = state.warp < 0 ? 1 : -1
      avatar.yaw = Pose.angle(follow.face) + sign * coil * 2 * .pi
      avatar.scale *= 1 - 0.95 * Self.ease(0.29, 0.94, t)
      avatar.lift += 1.43 * coil - 0.035 * sin(.pi * min(1, 3 * t))
      avatar.tilt = sign * 0.13 * sin(t * .pi)
      avatar.weight = 0
    }
    next[255] = avatar
  }

  private func depression(_ site: Site) -> Float {
    site == lit ? pressure : 0
  }

  private func support(at p: V2) -> Float {
    guard let floor else { return 0 }
    var lift: Float = 0
    for wheel in floor.wheels {
      let d = abs(p - wheel.point)
      lift = max(lift, 0.039 * (1 - Self.ease(0.8, 1.23, max(d.x, d.y))))
    }
    for site in floor.switches {
      let height = 0.094 - 0.055 * depression(site)
      lift = max(lift, height * (1 - Self.ease(0.27, 0.69, distance(p, site.point))))
    }
    for pad in floor.pads {
      lift = max(lift, 0.052 * (1 - Self.ease(0.31, 0.67, distance(p, pad))))
    }
    return lift
  }

  struct Shot {
    let eye: C
    let clip: Matrix
  }

  // North remains up for steering. Favor the midpoint of nearby machines,
  // particularly the green gate sitting across the gap from its switch.
  // During transfer the lens dives into the pad and unwinds at the exit.
  func camera(at point: V2, aspect: Float, quiet: Bool) -> Shot? {
    guard let floor, aspect > 0, aspect.isFinite else { return nil }
    var offset = V2.zero
    var total: Float = 0
    for wheel in floor.wheels {
      let d = wheel.point - point
      let w = 1 - Self.ease(1.2, 4.7, length(d))
      offset += d * w
      total += w
    }
    offset /= 1.6 + total
    for key in floor.switches where key.bank == 3 {
      let w = 1 - Self.ease(0, 3.4, distance(point, key.point))
      if let gate = floor.wheels.first(where: { $0.bank == key.bank }) {
        offset += ((gate.point - key.point) * 0.46 - offset) * w
      }
    }
    let coil = quiet ? 0 : Self.ease(0, 1, transfer)
    let azimuth = (state.warp > 0 ? -0.37 : 0.37) * coil
    let pitch: Float = 0.92 + 0.14 * min(1, total) + coil * 0.37
    let sn = sin(pitch), cs = cos(pitch)
    let f = point + (offset - V2(0, 0.42)) * (1 - coil)
    let right = V(cos(azimuth), 0, -sin(azimuth))
    let back = V(sin(azimuth) * cs, sn, cos(azimuth) * cs)
    let up = cross(back, right)
    let radius: Float = 11.9 - coil * 3.1
    let eye = V(f.x, 0.56 + 0.68 * coil, f.y) + back * radius
    let view = Matrix(rows: [
      C(right, -dot(right, eye)), C(up, -dot(up, eye)), C(back, -dot(back, eye)), C(0, 0, 0, 1),
    ])
    let lens: Float = 11.9 / max(3.94, 3.22 / aspect)
    let projection = Matrix(rows: [
      C(lens / aspect, 0, 0, 0), C(0, lens, 0, 0), C(0, 0, -1.002, -0.1), C(0, 0, -1, 0),
    ])
    return Shot(eye: C(eye, 0.5), clip: projection * view)
  }
}

extension OrbitGym {
  // Shadow, enamel, highlight. The pink-violet bank is BPEE's purple
  // script. In particular it must stay distinct from the vermilion bank.
  struct Glaze {
    let shade, body, light: Int
    let glow: C
    init(_ shade: Int, _ body: Int, _ light: Int, _ glow: C) {
      self.shade = shade
      self.body = body
      self.light = light
      self.glow = glow
    }
  }

  static let colors = [
    Glaze(0x414a6a, 0x94c5ff, 0xb4deff, C(0.24, 0.63, 1, 1)),
    Glaze(0xaca420, 0xcdc539, 0xeeee52, C(1, 0.86, 0.065, 1)),
    Glaze(0x10399c, 0x527bcd, 0x94c5ff, C(0.088, 0.29, 1, 1)),
    Glaze(0x298352, 0x5ab483, 0x94e6b4, C(0.055, 0.95, 0.42, 1)),
    Glaze(0x9c186a, 0xc56ab4, 0xeebdff, C(1, 0.17, 0.85, 1)),
    Glaze(0x944a41, 0xc5524a, 0xff9462, C(1, 0.125, 0.056, 1)),
  ]

  enum Part: Hashable {
    case circuit(UInt8), key(UInt8), portal, guardian, bearing
  }

  // Use the existing packed Field.metal format and the same sRGB transfer
  // as Fortree. Geometry is local to a tile or the pivot of four tiles.
  struct Mesh {
    typealias Vertex = AirGate.Vertex
    private let ink = 0x20253b, graphite = 0x414152, slate = 0x555e78
    private let pewter = 0x8b8b94, silver = 0xb4bdd1, marble = 0xd5d5d5
    private let pearl = 0xfcfaff, brass = 0xc18851, gold = 0xf2c674
    private let lapis = 0x243e87, aqua = 0x78cfff
    private let up = V(0, 1, 0)
    private(set) var vertices = [Vertex]()
    private(set) var indices = [UInt32]()

    init(_ part: Part) {
      switch part {
      case .circuit(let bank): circuit(colors[Int(bank)])
      case .key(let bank): key(colors[Int(bank)])
      case .portal: portal()
      case .guardian: guardian()
      case .bearing: bearing()
      }
    }

    private mutating func face(_ points: [V], _ color: Int) {
      let normal = normalize(cross(points[1] - points[0], points[2] - points[0]))
      let first = UInt32(vertices.count)
      for p in points { vertices.append(Vertex(p, normal, color)) }
      for j in 2..<UInt32(points.count) {
        indices.append(contentsOf: [first, first + j - 1, first + j])
      }
    }

    // Rings proceed clockwise in plan. The small corner cuts leave four
    // broad faces on dressed stone. Use many shorter flutes for metal.
    private mutating func loft(
      _ rings: [([V], Int)], capped: Bool = true
    ) {
      for j in 1..<rings.count {
        let bottom = rings[j - 1].0, (top, color) = rings[j]
        for i in bottom.indices {
          let k = (i + 1) % bottom.count
          face([bottom[i], top[i], top[k], bottom[k]], color)
        }
      }
      if capped, let (top, color) = rings.last { face(top.reversed(), color) }
    }

    private func square(_ p: V, _ x: Float, _ z: Float, _ cut: Float) -> [V] {
      [V(-x + cut, 0, -z), V(x - cut, 0, -z), V(x, 0, -z + cut), V(x, 0, z - cut),
       V(x - cut, 0, z), V(-x + cut, 0, z), V(-x, 0, z - cut), V(-x, 0, -z + cut)]
        .map { p + $0 }
    }

    private mutating func bezel(_ p: V, _ bands: [(Float, Float, Int)]) {
      let rings = bands.map { r, y, tint in (square(p + up * y, r, r, r * 0.15), tint) }
      loft(rings)
    }

    private mutating func lathe(
      _ p: V, _ count: Int, _ bands: [(Float, Float, Int)], cap: Bool = true
    ) {
      let rays = (0..<count).map { i -> V in
        let angle = Float(i) * 2 * .pi / Float(count)
        return V(cos(angle), 0, sin(angle))
      }
      loft(bands.map { r, y, tint in (rays.map { p + up * y + $0 * r }, tint) }, capped: cap)
    }

    private mutating func circuit(_ paint: Glaze) {
      for i in 0..<4 {
        // SW → SE → NE → NW. Each arrow is a broad head and two
        // separate bands of graduating pigment, as on the cartridge.
        let center = [V(-0.5, 0, 0.5), V(0.5, 0, 0.5), V(0.5, 0, -0.5), V(-0.5, 0, -0.5)][i]
        let dir = [V(1, 0, 0), V(0, 0, -1), V(-1, 0, 0), V(0, 0, 1)][i]
        let side = cross(dir, up)
        bezel(center, [
          (0.493, -0.018, ink), (0.493, 0.009, ink), (0.479, 0.018, silver),
          (0.453, 0.023, paint.body), (0.436, 0.028, paint.shade),
          (0.421, 0.034, pearl),
        ])
        func mark(_ x: Float, _ z: Float) -> V { center + dir*x + side*z + up*0.039 }
        for j in 0..<2 {
          let a = Float(j) * 0.161 - 0.33
          face([mark(a, -0.3), mark(a, 0.3), mark(a + 0.11, 0.3), mark(a + 0.11, -0.3)],
               j == 0 ? paint.light : paint.body)
        }
        let tip = mark(0.356, 0)
        let ridge = mark(0.067, 0) + up*0.007
        face([mark(0, -0.31), mark(0, 0.31), ridge], paint.shade)
        face([mark(0, 0.31), tip, ridge], paint.body)
        face([mark(0, -0.31), ridge, tip], paint.shade)
      }
      lathe(.zero, 16, [
        (0.096, 0.031, ink), (0.094, 0.044, slate), (0.084, 0.054, gold),
        (0.057, 0.056, ink), (0.044, 0.072, paint.body), (0.021, 0.081, paint.light),
      ])
    }

    private mutating func key(_ paint: Glaze) {
      bezel(.zero, [
        (0.379, -0.068, ink), (0.379, 0.017, ink), (0.366, 0.038, slate),
        (0.349, 0.045, silver), (0.338, 0.051, paint.shade), (0.325, 0.072, paint.body),
        (0.296, 0.091, paint.light),
      ])
      // A specular cut in the north-west corner and a pressed brass trim.
      face([V(-0.249, 0.093, -0.183), V(-0.249, 0.093, 0.02),
            V(-0.201, 0.093, -0.157), V(-0.139, 0.093, -0.235)], pearl)
      face([V(-0.249, 0.093, -0.183), V(-0.139, 0.093, -0.235),
            V(-0.177, 0.093, -0.251)], pearl)
      for d: Float in [-1, 1] {
        face([V(d * 0.303, 0.087, d * 0.128), V(d * 0.303, 0.087, d * 0.23),
              V(d * 0.33, 0.064, d * 0.23), V(d * 0.33, 0.064, d * 0.128)], gold)
      }
      let a = V(0.239, 0.093, 0.239)
      face([a, a - V(0, 0, 0.177), a - V(0.033, 0, 0.026)], paint.body)
      face([a, a - V(0.033, 0, 0.026), a - V(0.177, 0, 0)], paint.body)
    }

    private mutating func portal() {
      // Blue glass well with a turned silver lip, recessed pink centre
      // and a segmented outer index. Keep the centre clear for a landing.
      lathe(.zero, 36, [
        (0.458, -0.024, ink), (0.461, 0.012, ink), (0.445, 0.03, slate),
        (0.421, 0.045, silver), (0.4, 0.054, pearl), (0.364, 0.054, marble),
        (0.347, 0.045, slate), (0.337, 0.046, lapis), (0.319, 0.049, aqua),
        (0.27, 0.05, 0x94c5ff), (0.238, 0.044, 0x527bcd), (0.207, 0.046, lapis),
        (0.19, 0.052, 0xb4deff), (0.159, 0.055, 0xffc5cd), (0.101, 0.056, pearl),
      ])
      for i in 0..<12 {
        let a = Float(i) * .pi / 6
        let ray = V(cos(a), 0, sin(a)), side = cross(ray, up)
        let center = ray * 0.382 + up * 0.059
        let d: Float = i % 3 == 0 ? 0.047 : 0.022
        face([center - ray*d, center + side*0.023, center + ray*d, center - side*0.023],
             i % 3 == 0 ? lapis : brass)
      }
    }

    private mutating func bearing() {
      lathe(.zero, 20, [
        (0.318, 0.036, ink), (0.331, 0.057, graphite), (0.327, 0.083, brass),
        (0.3, 0.092, gold), (0.293, 0.134, slate), (0.3, 0.145, ink),
        (0.316, 0.165, pewter), (0.302, 0.18, silver),
      ])
      for i in 0..<12 {
        let a = Float(i) * .pi / 6
        let r = V(cos(a), 0, sin(a))
        let q = r * 0.297 + up * 0.112
        let d = cross(up, r) * 0.03
        face([q - d, q - up*0.02, q + d, q + up*0.02], i % 3 == 0 ? gold : graphite)
      }
    }

    private mutating func guardian() {
      // A low, crouched guardian with carved facets. The ears, swept
      // brows and paws break the outline even at the steeper puzzle pitch.
      bezel(.zero, [
        (0.319, 0.166, ink), (0.353, 0.189, slate), (0.353, 0.245, graphite),
        (0.342, 0.264, pewter), (0.309, 0.277, silver),
      ])
      loft([
        (square(V(0, 0.26, -0.042), 0.213, 0.216, 0.12), graphite),
        (square(V(0, 0.44, -0.034), 0.259, 0.25, 0.135), slate),
        (square(V(0, 0.588, 0), 0.23, 0.191, 0.115), pewter),
      ])
      loft([
        (square(V(0, 0.433, 0.077), 0.144, 0.146, 0.085), graphite),
        (square(V(0, 0.555, 0.075), 0.251, 0.195, 0.092), pewter),
        (square(V(0, 0.688, 0.03), 0.305, 0.241, 0.103), marble),
        (square(V(0, 0.847, -0.022), 0.279, 0.25, 0.118), silver),
        (square(V(0, 0.915, -0.048), 0.162, 0.174, 0.075), marble),
      ])
      for d: Float in [-1, 1] {
        let foot = V(d * 0.196, 0, 0.157)
        loft([
          (square(foot + up*0.275, 0.126, 0.138, 0.05), graphite),
          (square(foot + up*0.365, 0.126, 0.142, 0.055), pewter),
          (square(foot + up*0.4, 0.103, 0.106, 0.046), marble),
          (square(V(d*0.226, 0.466, 0.073), 0.09, 0.086, 0.036), silver),
        ])
        for j in -1...1 {
          let p = foot + V(Float(j)*0.065, 0.316, 0.151)
          face([p - V(0.022, 0.026, 0), p + V(0.022, -0.026, 0), p + up*0.064], marble)
        }
        let root = V(d*0.216, 0.763, -0.036)
        loft([
          (square(root, 0.127, 0.144, 0.074), graphite),
          (square(V(d*0.298, 0.904, -0.054), 0.099, 0.108, 0.064), pewter),
          (square(V(d*0.41, 1.039, -0.101), 0.023, 0.028, 0.012), silver),
        ])
        func half(_ x: Float, _ y: Float, _ z: Float) -> V { V(x*d, y, z) }
        func side(_ points: [V], _ tint: Int) {
          face(d < 0 ? points.reversed() : points, tint)
        }
        side([half(0.2, 0.803, 0.119), half(0.352, 0.87, 0.081),
              half(0.401, 1.009, -0.03)], graphite)
        let brow = half(0.067, 0.723, 0.313), peak = half(0.301, 0.825, 0.224)
        let crest = half(0.141, 0.875, 0.249)
        side([brow, peak, crest], pearl)
        side([crest, peak, half(0.253, 0.836, -0.019)], silver)
        side([half(0.11, 0.62, 0.302), half(0.257, 0.678, 0.253), peak, brow], graphite)
        // Cant the sockets upwards so both irises survive the overhead view.
        side([half(0.078, 0.706, 0.322), half(0.145, 0.635, 0.34),
              half(0.224, 0.672, 0.303), half(0.268, 0.78, 0.259)], ink)
        side([half(0.116, 0.694, 0.337), half(0.165, 0.659, 0.348),
              half(0.224, 0.732, 0.307)], aqua)
        side([half(0.154, 0.691, 0.352), half(0.181, 0.678, 0.35),
              half(0.199, 0.72, 0.332)], pearl)
        let jaw = half(0.108, 0.495, 0.262), edge = half(0.349, 0.593, 0.165)
        side([jaw, edge, half(0.226, 0.652, 0.249)], silver)
        side([jaw, half(0.211, 0.472, 0.114), edge], slate)
        side([half(0.033, 0.526, 0.313), half(0.144, 0.603, 0.302), brow], marble)
      }
      // Keel of the mask and inset cabochon on the crown.
      let peak = V(0, 1.018, -0.035), bridge = V(0, 0.675, 0.341)
      let left = V(-0.12, 0.922, -0.025), right = V(0.12, 0.922, -0.025)
      let fold = V(0, 0.916, 0.174)
      face([left, fold, peak], silver)
      face([fold, right, peak], pearl)
      face([left, bridge, fold], pewter)
      face([bridge, right, fold], marble)
      face([V(-0.086, 0.644, 0.312), V(0, 0.551, 0.351), V(0.086, 0.644, 0.312)], graphite)
      face([V(-0.086, 0.644, 0.312), V(0.086, 0.644, 0.312), bridge], slate)
      lathe(V(0, 0, 0.062), 10, [
        (0.113, 0.877, graphite), (0.098, 0.965, slate),
        (0.088, 0.977, brass), (0.077, 0.989, gold),
        (0.064, 0.99, lapis), (0.048, 1.025, aqua), (0.021, 1.037, pearl),
      ])
    }
  }
}

extension OrbitGym {
  // A single list of transforms for both passes. The dial turns one notch
  // under the stone while the mask, like graphic 224, always looks south.
  func instances(_ submit: (Part, V2, Float, Float) -> Void) {
    guard let floor else { return }
    for p in floor.pads { submit(.portal, p, 0, 0) }
    for wheel in floor.wheels { submit(.circuit(wheel.bank), wheel.point, 0, 0) }
    for key in floor.switches {
      submit(.key(key.bank), key.point, -0.055 * depression(key), 0)
    }
    for p in pieces where !p.hidden && p.graphic == OrbitGymStatue {
      let at = Self.position(p)
      let slide = state.bank == p.bank && state.phase == OrbitSlide ? motion : 0
      let lift = 0.019 * sin(slide * .pi)
      submit(.bearing, at, 0, slide * .pi / 2)
      submit(.guardian, at, lift, 0)
    }
  }

  final class Drawer {
    private struct Draw {
      var pose: C
      var flags: SIMD4<UInt32>
      var motion: C
      var action = C.zero
      var expression = C.zero
    }
    private struct Range {
      var offset, count: Int
    }
    private var spans = [Part: Range]()
    private var vertices, indices: MTLBuffer?

    // Upload once, then share all geometry between islands and events.
    @discardableResult
    func prepare(_ device: MTLDevice) -> Bool {
      if vertices?.device === device { return true }
      precondition(MemoryLayout<Mesh.Vertex>.stride == 20 && MemoryLayout<Draw>.stride == 80)
      var v = [Mesh.Vertex](), i = [UInt32](), table = [Part: Range]()
      var parts: [Part] = [.portal, .guardian, .bearing]
      for bank: UInt8 in 1...5 { parts += [.key(bank), .circuit(bank)] }
      for part in parts {
        let mesh = Mesh(part)
        table[part] = Range(offset: 4 * i.count, count: mesh.indices.count)
        let first = UInt32(v.count)
        i.append(contentsOf: mesh.indices.map { first + $0 })
        v += mesh.vertices
      }
      func buffer<T>(_ a: [T]) -> MTLBuffer? {
        a.withUnsafeBytes {
          device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
        }
      }
      guard let vb = buffer(v), let ib = buffer(i) else { return false }
      vertices = vb
      indices = ib
      spans = table
      return true
    }

    @discardableResult
    func draw(
      _ gym: OrbitGym?, statues: [V2], encoder: MTLRenderCommandEncoder, casting: Bool, planes: [C]
    ) -> Bool {
      guard gym?.active == true || !statues.isEmpty,
        prepare(encoder.device), let vertices, let indices else { return false }
      encoder.setVertexBuffer(vertices, offset: 0, index: 0)
      encoder.setVertexBuffer(vertices, offset: 0, index: 1)
      func submit(_ part: Part, _ p: V2, _ lift: Float, _ yaw: Float) {
        guard let range = spans[part] else { return }
        if !casting && planes.contains(where: { plane in
          dot(plane, C(p.x, 0.5, p.y, 1)) + abs(plane.x) + abs(plane.z) + 0.6*abs(plane.y) < 0
        }) { return }
        var d = Draw(pose: C(p.x, p.y, yaw, 0), flags: .init(0, 0, 450, casting ? 1 : 0),
                     motion: C(lift - 0.012, 1, 0, 0))
        encoder.setVertexBytes(&d, length: MemoryLayout<Draw>.stride, index: 3)
        encoder.setFragmentBytes(&d, length: MemoryLayout<Draw>.stride, index: 3)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: range.count, indexType: .uint32,
                                      indexBuffer: indices, indexBufferOffset: range.offset)
      }
      if let gym, gym.active {
        gym.instances(submit)
      } else {
        for point in statues {
          submit(.bearing, point, 0, 0)
          submit(.guardian, point, 0, 0)
        }
      }
      return true
    }
  }
}

extension OrbitGym {
  // All light is drawn in the existing depth-tested ink pass. A raised
  // trace can disappear behind the trainer and reappear on the near side.
  private func arc(
    _ ink: inout BattleInk, _ center: V, radius: Float, angle: Float,
    sweep: Float, rise: Float, width: Float, color: C
  ) {
    let n = max(8, Int(abs(sweep) * 6))
    var points = [V](), widths = [V]()
    points.reserveCapacity(n + 1)
    widths.reserveCapacity(n + 1)
    for i in 0...n {
      let t = Float(i) / Float(n)
      let a = angle + sweep*t
      let radial = V(cos(a), 0, sin(a))
      let taper = 0.12 + 0.88 * sin(.pi * t)
      points.append(center + radial * radius + V(0, rise*t, 0))
      widths.append((radial + V(0, rise * 0.63, 0)) * (width * taper))
    }
    ink.strip(points, widths, color, 1)
  }

  private func spark(_ ink: inout BattleInk, _ p: V, _ size: Float, _ color: C) {
    guard size > 0.001 else { return }
    let w = V(size, 0, 0), h = V(0, 0.56, -0.79) * size
    ink.strip([p - w, p, p + w], [.zero, h * 0.28, .zero], color, 1)
    ink.strip([p - h, p, p + h], [.zero, w * 0.24, .zero], color, 1)
  }

  private func transit(_ ink: inout BattleInk, quiet: Bool) {
    let t = transfer
    let center = V(origin.x, 0.074, origin.y)
    let energy = sin(t * .pi)
    let blue = C(0.19, 0.48, 1.0, 0.82 * energy)
    let rose = C(1.0, 0.45, 0.74, 0.65 * energy)
    let sign: Float = state.warp > 0 ? -1 : 1
    if quiet || energy < 0.001 { return }
    // A pair of rising, counter-wound ribbons closes over the traveller.
    // The same two colours spill outward in reverse on the receiving pad.
    for j in 0..<3 {
      let u = min(1, max(0, t * 1.36 - Float(j) * 0.15))
      let at = center + V(0, u*u*1.32, 0)
      let spin = j == 1 ? -sign : sign
      let theta = spin * (u * 5.4 + Float(j) * 2.094)
      let size: Float = (0.37 + 0.39 * sin(.pi*u)) * (1 - 0.61*u)
      arc(&ink, at, radius: size, angle: theta, sweep: 4.84*spin,
          rise: 0.65*energy, width: 0.119, color: j == 1 ? rose : blue)
      arc(&ink, center, radius: 0.37 + u * 1.03, angle: -theta,
          sweep: -3.16*sign, rise: 0, width: 0.085, color: blue)
    }
    for j in 0..<24 {
      let seed = Float(j) * 2.39996
      let phase = seed + sign * t * 3.7
      let out = V(cos(phase), 0, sin(phase))
      let r = (0.45 + 0.23 * sin(seed*7) + 0.38 * energy) * (1 - 0.52 * t)
      let altitude = t * (1.7 + 1.14 * cos(seed*4))
      let tip = center + out*r + V(0, altitude, 0)
      spark(&ink, tip, energy * (j % 4 == 0 ? 0.27 : 0.14), j % 3 == 0 ? rose : blue)
    }
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard let floor else { return }
    let clock = quiet ? 0 : time
    for pad in floor.pads where distance_squared(pad, hero) < 90 {
      let p = V(pad.x, 0.073, pad.y)
      let a = clock * 14 + pad.x + 0.57 * pad.y
      let power = 0.39 + 0.15 * cos(a) + 0.23 * (1 - Self.ease(0, 2.5, distance(hero, pad)))
      for sign: Float in [-1, 1] {
        let theta = sign == 1 ? a : a + .pi
        arc(&ink, p, radius: 0.302, angle: theta, sweep: 2.24, rise: 0,
            width: 0.059, color: C(0.19, 0.54, 1, power))
        let ray = V(cos(theta), 0, sin(theta))
        spark(&ink, p + ray * 0.294, 0.142, C(0.62, 0.84, 1, power))
      }
    }
    if state.warp != 0 { transit(&ink, quiet: quiet) }
    // Release the last plate and its light together, even if the next
    // step has already changed the avatar's committed cell.
    guard let lit else { return }
    let paint = Self.colors[Int(lit.bank)].glow
    let tint = C(paint.x, paint.y, paint.z, 0.62 * pressure)
    let u: Float = quiet ? 0 : (state.bank == 0 ? 1 : motion)
    let source = V(lit.point.x, 0.064, lit.point.y)
    for i in 0..<4 {
      let theta = Float(i) * .pi / 2 - 1.57 * u
      arc(&ink, source, radius: 0.43 + 0.31*u, angle: theta,
          sweep: 1.68, rise: 0, width: 0.081, color: tint)
    }
    for wheel in floor.wheels where wheel.bank == lit.bank && distance(wheel.point, hero) < 11 {
      let at = V(wheel.point.x, 0.064, wheel.point.y)
      // Chase the moving feet around all four edges. The light and the
      // bearing turn together, including when a remote switch is pressed.
      for i in 0..<4 {
        let a = Float(i) * .pi / 2
        let forward = V(cos(a), 0, sin(a))
        let across = cross(forward, V(0, 1, 0))
        let p = at + across * 0.935
        let tip = p + forward * (u - 0.5)
        let w = across * 0.081
        ink.strip([p - forward * 0.94, tip, p + forward * 0.94], [w, w, w], tint, 1)
        if !quiet { spark(&ink, tip, 0.26, tint) }
      }
      arc(&ink, at + V(0, 0.04, 0), radius: 0.18, angle: -u * 6.28,
          sweep: 5.7, rise: 0, width: 0.059, color: tint)
    }
    // The accent belongs to the trainer, independent of the shared model.
    // A defeated trainer still rotates and occupies a tile.
    if state.phase == OrbitSlide && !quiet {
      for p in pieces where p.live && p.trainer && p.bank == state.bank && !p.defeated {
        let at = Self.position(p)
        spark(&ink, V(at.x, 1.57, at.y), 0.33 * sin(u * .pi), tint)
      }
    }
  }
}
