import Metal
import simd

struct AirGate {
  static let map = Int32(AirGateMap)
  typealias Point = SIMD2<Float>
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  typealias Matrix = simd_float4x4

  // BPEE sprite types 5, 4 and 3 in their zero-byte poses. Ordering is N,E,S,W.
  // The long blade of the asymmetric T points east at byte 1 and south at 2.
  enum Wheel: Int, CaseIterable {
    case longT, shortT, elbow
    var lengths: SIMD4<Int> {
      switch self {
      case .longT: return .init(2, 1, 1, 0)
      case .shortT: return .init(1, 1, 1, 0)
      case .elbow: return .init(2, 2, 0, 0)
      }
    }
    var radius: Float { self == .shortT ? 1 : 2 }
  }

  struct Mount {
    let pivot: Point
    let wheel: Wheel
    let opening: UInt8

    init(_ x: Float, _ z: Float, _ wheel: Wheel, _ opening: UInt8) {
      pivot = Point(x, z)
      self.wheel = wheel
      self.opening = opening
    }
  }

  // BPEE 0x0858e8b0, in TEMP byte order. Coordinates are intersections,
  // including on the long L. There is no tile-centre offset in the renderer.
  static let mounts = [
    Mount(5.5, 6.5, .longT, 1), Mount(8.5, 14.5, .longT, 2),
    Mount(2.5, 18.5, .longT, 1), Mount(1.5, 5.5, .shortT, 1),
    Mount(8.5, 11.5, .shortT, 0), Mount(5.5, 22.5, .shortT, 0),
    Mount(11.5, 21.5, .shortT, 0), Mount(5.5, 2.5, .elbow, 2),
  ]

  private(set) var active = false
  private(set) var rotors = [AirGateRotor](repeating: .init(), count: Int(AirGateCount))
  private var zoom: Float = 1
  private var pan = Point.zero

  mutating func sample(map: Int32) {
    active = map == Self.map && airGateRead(&rotors)
    if !active {
      resetCamera()
      return
    }
  }

  var atOpening: Bool {
    active && Self.mounts.indices.allSatisfy {
      rotors[$0].orientation == Self.mounts[$0].opening && rotors[$0].remaining == 0
    }
  }

  // Only BPEE knows if this attempt will rotate, meet another blade, bump
  // a trainer, or take one of the two south exits. Never route around an arm
  // or advance a speculative analog disc through it. Use the interpolated
  // townActors hero for every sample, including rejected and reverse pushes.
  func command(_ pad: Pad) -> Int32 { pad.keys | pad.taps | pad.digital }

  // Brief transfer of weight into the bar on a confirmed push. stride resets
  // tilt on the next grounded sample. No accumulation across a rewind.
  var lean: Float {
    guard active, let turn = rotors.first(where: { $0.remaining != 0 }) else { return 0 }
    let t = 1 - Float(abs(turn.remaining)) / 16
    return 0.105 * sin(.pi * t) * (1.35 - t)
  }

  // Drag is a fraction of the viewport (positive down), scale is incremental.
  // Keep north up even while inspecting a jam. Neither gesture sends game keys.
  mutating func gesture(drag: Point, scale: Float) {
    guard active, scale > 0, scale.isFinite, drag.x.isFinite, drag.y.isFinite else { return }
    zoom = min(1.4, max(0.72, zoom * scale))
    pan = simd_clamp(pan - drag, Point(repeating: -0.19), Point(repeating: 0.19))
  }

  mutating func resetCamera() {
    zoom = 1
    pan = .zero
  }

  struct Shot {
    let eye: C
    let clip: Matrix
  }

  // Bias the frame toward the nearby mechanisms, smoothly across overlapping
  // work areas. Derive framing from the player's continuous position so that
  // a stalled push, a reverse or a reload cannot restart a camera animation.
  func camera(at hero: Point, aspect: Float) -> Shot? {
    guard active, aspect.isFinite, aspect > 0 else { return nil }
    var aim = Point.zero
    var total: Float = 0
    for mount in Self.mounts {
      let delta = mount.pivot - hero
      let reach = mount.wheel.radius + 2.5
      let t = max(0, 1 - length_squared(delta) / (reach * reach))
      let w = t * t
      aim += delta * w
      total += w
    }
    let near = min(1, total)
    aim /= 1.4 + total
    let pitch = 0.96 + 0.17 * near
    let sine = sin(pitch), cosine = cos(pitch)
    let halfHeight = max(4.12, 2.78 / aspect) * (1 + 0.065 * near) / zoom
    let radius: Float = 11.9
    let focus = hero + aim + Point(0, -0.54 + 0.29 * near)
      + pan * Point(aspect, 1 / sine) * (2 * halfHeight)
    let back = V(0, sine, cosine)
    let up = V(0, cosine, -sine)
    let eye = V(focus.x, 0.66, focus.y) + radius * back
    let view = Matrix(rows: [
      C(1, 0, 0, -eye.x), C(up, -dot(up, eye)), C(back, -dot(back, eye)), C(0, 0, 0, 1),
    ])
    let f = radius / halfHeight
    let lens = Matrix(rows: [
      C(f / aspect, 0, 0, 0), C(0, f, 0, 0), C(0, 0, -1.002, -0.1), C(0, 0, -1, 0),
    ])
    return Shot(eye: C(eye, 0.5), clip: lens * view)
  }

  // World +z is south. Each joint is a rigid transform in the horizontal
  // plane, including the normals in Field.metal's existing skinning pass.
  private static func turn(_ a: Float, _ p: Point = .zero) -> Matrix {
    let c = cos(a), s = sin(a)
    return Matrix(columns: (
      C(c, 0, s, 0), C(0, 1, 0, 0), C(-s, 0, c, 0), C(p.x, 0, p.y, 1)
    ))
  }

  // One eccentric per arm. A complete crank revolution per detent draws
  // the latch back and seats it again. Solve the sliding pin's location
  // from the fixed rod length, so both eyes stay on their pins at any angle.
  static let axle: Float = 0.206
  static let throwRadius: Float = 0.059
  static func rodLength(_ span: Float) -> Float { span - 0.47 }

  func joints(_ index: Int) -> [Matrix] {
    let wheel = Self.mounts[index].wheel
    let live = rotors[index]
    let steps = 16 * Int(live.orientation) - Int(live.remaining)
    let angle = Float(steps) * (.pi / 32)
    let spin = Self.turn(angle)
    let phase = Float(steps % 16) * (.pi / 8)
    let pin = Point(cos(phase), sin(phase)) * Self.throwRadius
    let crank = Point(Self.axle, 0) + pin
    var result = [matrix_identity_float4x4, spin]
    result.reserveCapacity(14)
    for i in 0..<4 where wheel.lengths[i] > 0 {
      let arm = spin * Self.turn(Float(i - 1) * (.pi / 2))
      let rod = Self.rodLength(Float(wheel.lengths[i]))
      let dx = sqrt(rod * rod - pin.y * pin.y)
      result.append(arm)
      result.append(arm * Self.turn(phase, Point(Self.axle, 0)))
      result.append(arm * Self.turn(atan2(-pin.y, dx), crank))
      result.append(arm * Self.turn(0, Point(crank.x + dx, 0)))
    }
    return result
  }
}

extension AirGate {
  // Field.metal Vertex and Skin. Rigid weights allow the pedestal, vane,
  // eccentric, connecting rod and sliding shoe to share one indexed draw.
  struct Vertex {
    var x, y, z: Int16
    var u: Int16 = 0, v: Int16 = 0
    var nx, ny, nz: UInt8
    var wind: UInt8 = 0
    var r, g, b: UInt8
    var tree: UInt8 = 0
    var padding: UInt16 = 0

    init(_ p: V, _ n: V, _ color: Int) {
      func channel(_ shift: Int) -> UInt8 {
        let v = Float((color >> shift) & 255) / 255
        let linear = v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        return UInt8((160 * sqrt(linear)).rounded())
      }
      x = Int16((p.x * 768).rounded())
      y = Int16((p.y * 768).rounded())
      z = Int16((p.z * 768).rounded())
      nx = UInt8((128 + 127 * n.x).rounded())
      ny = UInt8((128 + 127 * n.y).rounded())
      nz = UInt8((128 + 127 * n.z).rounded())
      r = channel(16)
      g = channel(8)
      b = channel(0)
    }
  }

  struct Mesh {
    // Match the enamel, cedar, brass and warm wing tips of the canopy court.
    private let ink = 0x142339, petrol = 0x12485b, jade = 0x188685, sea = 0x3cc7bc
    private let mint = 0xb1efd2, pearl = 0xfff5ce, gold = 0xffcf65, brass = 0xd18a40
    private let bronze = 0x965334, honey = 0xeba957, coral = 0xff7553, red = 0xcc4045
    private let up = V(0, 1, 0)
    private var bone: UInt32 = 0
    private(set) var vertices = [Vertex]()
    private(set) var skin = [SIMD2<UInt32>]()
    private(set) var indices = [UInt32]()

    init(_ wheel: Wheel) {
      pedestal()
      bone = 1
      drum()
      for i in 0..<4 where wheel.lengths[i] > 0 {
        bone += 1
        let span = Float(wheel.lengths[i])
        vane(span)
        linkage(span)
      }
    }

    private mutating func vertex(_ p: V, _ n: V, _ color: Int) {
      vertices.append(Vertex(p, n, color))
      skin.append(.init(bone, 255))
    }

    // Convex, planar facets retain crisp normals across bevels.
    private mutating func face(_ p: [V], _ color: Int) {
      let n = normalize(cross(p[1] - p[0], p[2] - p[0]))
      let start = UInt32(vertices.count)
      for v in p { vertex(v, n, color) }
      for i in 2..<UInt32(p.count) { indices += [start, start + i - 1, start + i] }
    }

    // Turned stock. Each profile entry finishes a band at (radius,height)
    // in the given pigment. Horizontal shoulders and conical rims can share
    // the same height. Duplicate neither seam nor pole triangles.
    private mutating func lathe(
      _ x: Float, _ z: Float, _ count: Int, _ rings: [(Float, Float, Int)]
    ) {
      var circle = [V]()
      for i in 0..<count {
        let a = Float(i) * (2 * .pi / Float(count))
        circle.append(V(cos(a), 0, sin(a)))
      }
      let origin = V(x, 0, z)
      let (bottom, lo, color) = rings[0]
      face(circle.map { origin + $0 * bottom + up * lo }, color)
      for j in 1..<rings.count {
        let (r, y, _) = rings[j - 1], (s, h, pigment) = rings[j]
        let start = UInt32(vertices.count)
        for (i, ray) in circle.enumerated() {
          let normal = normalize(ray * (h - y) + up * (r - s))
          vertex(origin + ray * r + up * y, normal, pigment)
          vertex(origin + ray * s + up * h, normal, pigment)
          let a = start + UInt32(i * 2)
          let b = start + UInt32((i + 1) % count * 2)
          indices += [a, a + 1, b + 1, b + 1, b, a]
        }
      }
      let (top, hi, cap) = rings.last!
      face(circle.reversed().map { origin + $0 * top + up * hi }, cap)
    }

    // Extrude a clipped rectangle with its long axis along the blade.
    private mutating func rail(
      _ from: Float, _ to: Float, _ low: Float, _ high: Float, _ half: Float,
      _ bevel: Float, _ side: Int, _ upper: Int
    ) {
      let b = min(bevel, half * 0.8, (high - low) * 0.4)
      func section(_ x: Float) -> [V] {
        [V(x, low + b, -half), V(x, low, -half + b), V(x, low, half - b),
         V(x, low + b, half), V(x, high - b, half), V(x, high, half - b),
         V(x, high, -half + b), V(x, high - b, -half)]
      }
      let a = section(from), bEnd = section(to)
      face(a, side)
      face(bEnd.reversed(), side)
      for i in 0..<8 {
        let j = (i + 1) % 8
        face([a[i], bEnd[i], bEnd[j], a[j]], (4...6).contains(i) ? upper : side)
      }
    }

    private mutating func pedestal() {
      lathe(0, 0, 32, [
        (0.321, -0.023, ink), (0.321, 0.033, petrol), (0.3, 0.053, brass),
        (0.283, 0.056, gold), (0.231, 0.058, petrol), (0.208, 0.065, ink),
        (0.195, 0.105, bronze), (0.195, 0.139, brass), (0.184, 0.15, gold),
        (0.135, 0.15, ink), (0.135, 0.296, petrol),
      ])
      for i in 0..<8 {
        let a = Float(i) * (.pi / 4)
        lathe(0.258 * cos(a), 0.258 * sin(a), 6, [
          (0.022, 0.054, ink), (0.022, 0.067, brass), (0.014, 0.075, pearl),
        ])
      }
    }

    private mutating func drum() {
      lathe(0, 0, 32, [
        (0.155, 0.18, ink), (0.18, 0.203, brass), (0.18, 0.236, gold),
        (0.169, 0.245, ink), (0.169, 0.576, petrol), (0.192, 0.602, bronze),
        (0.192, 0.645, brass), (0.224, 0.668, gold), (0.224, 0.74, petrol),
        (0.236, 0.752, ink), (0.236, 0.777, brass), (0.224, 0.79, gold),
        (0.166, 0.79, petrol), (0.127, 0.795, ink),
      ])
      // Fluted skirt and a scalloped crown. The asymmetric ivory index
      // travels with the vanes while the eight anchor bolts stay planted.
      for i in 0..<12 {
        let a = Float(i) * (.pi / 6)
        let d = V(cos(a), 0, sin(a))
        let t = V(-d.z, 0, d.x)
        let p = d * 0.174
        face([p - t * 0.019 + up * 0.279, p + t * 0.019 + up * 0.279,
              p + up * 0.538].reversed(), i % 3 == 0 ? brass : jade)
      }
      lathe(0, 0, 20, [
        (0.122, 0.79, ink), (0.125, 0.838, bronze), (0.124, 0.871, brass),
        (0.11, 0.888, gold), (0.094, 0.888, pearl), (0.088, 0.896, petrol),
        (0.076, 0.918, jade), (0.052, 0.934, sea), (0.023, 0.94, mint),
      ])
      face([V(-0.034, 0.939, 0.013), V(0.034, 0.939, 0.013), V(0, 0.951, -0.087)], pearl)
    }

    private mutating func vane(_ span: Float) {
      let end = span - 0.1
      // Dark outline and brass edge are readable from overhead. The open
      // lower rail keeps a trainer's feet visible on the far side.
      rail(0.132, end, 0.268, 0.346, 0.043, 0.011, bronze, brass)
      rail(0.13, end, 0.581, 0.746, 0.103, 0.023, ink, petrol)
      rail(0.177, end, 0.621, 0.716, 0.106, 0.012, jade, sea)
      rail(0.226, end, 0.745, 0.766, 0.091, 0.008, bronze, gold)
      rail(0.226, end, 0.765, 0.773, 0.068, 0.003, petrol, ink)
      let n = Int(span) * 3
      let pitch = (end - 0.174) / Float(n)
      for j in 0..<n {
        let a = 0.17 + pitch * Float(j)
        let b = a + pitch
        // Paired feather vanes with split tips, recessed shafts and
        // alternating light and dark enamel on the folds.
        for sign: Float in [-1, 1] {
          let z = sign * 0.054
          let p = V(a, 0.599, z), q = V(b + 0.015, 0.599, z)
          let r = V(b - 0.048, 0.41, z), tip = V(a - 0.007, 0.329, z)
          let ridge = V(a + 0.018, 0.49, z * 1.36)
          let edge = V(a - 0.035, 0.424, z)
          func panel(_ points: [V], _ tint: Int) {
            face(sign < 0 ? points : points.reversed(), tint)
          }
          panel([p, q, ridge], j % 2 == 0 ? jade : petrol)
          panel([q, r, ridge], j % 2 == 0 ? sea : jade)
          panel([ridge, r, tip], mint)
          panel([ridge, tip, edge], pearl)
          panel([edge, p, ridge], petrol)
          let h = sign * 0.109
          panel([V(a + 0.032, 0.702, h), V(a + 0.104, 0.702, h),
                 V(a + 0.048, 0.636, h)], gold)
        }
      }
      // Roller with contrasting bands at the exact outer reach.
      lathe(end, 0, 16, [
        (0.057, 0.247, ink), (0.078, 0.268, brass), (0.078, 0.349, honey),
        (0.062, 0.365, bronze), (0.062, 0.566, petrol), (0.087, 0.582, gold),
        (0.1, 0.602, bronze), (0.1, 0.747, brass), (0.093, 0.781, gold),
        (0.079, 0.792, pearl), (0.071, 0.794, ink), (0.055, 0.819, red),
        (0.034, 0.832, coral),
      ])
      // The shoe rides on the parallel brass runners.
      let bearing = Self.railEnd(span)
      rail(bearing - 0.15, bearing + 0.088, 0.771, 0.784, 0.061, 0.006, petrol, jade)
    }

    private static func railEnd(_ span: Float) -> Float {
      AirGate.axle + AirGate.throwRadius + AirGate.rodLength(span)
    }

    private mutating func linkage(_ span: Float) {
      let reach = AirGate.rodLength(span)
      bone += 1
      lathe(0, 0, 16, [
        (0.076, 0.775, ink), (0.08, 0.8, bronze), (0.074, 0.817, honey),
        (0.06, 0.818, petrol),
      ])
      lathe(AirGate.throwRadius, 0, 10, [(0.024, 0.81, bronze), (0.024, 0.85, brass)])
      bone += 1
      rail(0, reach, 0.828, 0.859, 0.031, 0.009, bronze, gold)
      rail(0.052, reach - 0.052, 0.857, 0.864, 0.015, 0.002, bronze, pearl)
      for x in [Float(0), reach] {
        lathe(x, 0, 12, [
          (0.038, 0.827, bronze), (0.047, 0.852, brass), (0.04, 0.868, gold),
          (0.026, 0.871, ink), (0.017, 0.881, mint),
        ])
      }
      bone += 1
      rail(-0.044, 0.05, 0.785, 0.826, 0.076, 0.009, red, coral)
      lathe(0, 0, 10, [(0.026, 0.821, brass), (0.026, 0.842, gold)])
    }
  }
}

extension AirGate {
  final class Drawer {
    // Same 80-byte layout as Field.metal Draw. Use the ordinary rigid-skinned
    // prop path (450) and its existing depth, light, shadow and cutaway state.
    private struct Draw {
      var pose: C
      var flags: SIMD4<UInt32>
      var motion = C(-0.012, 1, 0, 0) // cancel fieldVertex's actor shoe lift
      var action = C(0, 0, 0, 1)
      var expression = C.zero
    }

    private struct Part {
      let vertices, skin, indices: MTLBuffer
      let count: Int

      init?(_ mesh: Mesh, _ device: MTLDevice) {
        func buffer<T>(_ items: [T]) -> MTLBuffer? {
          items.withUnsafeBytes {
            device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
          }
        }
        guard let v = buffer(mesh.vertices), let s = buffer(mesh.skin),
          let i = buffer(mesh.indices) else { return nil }
        vertices = v
        skin = s
        indices = i
        count = mesh.indices.count
      }
    }

    private var parts = [Part]()

    @discardableResult
    func prepare(_ device: MTLDevice) -> Bool {
      if parts.first?.vertices.device === device { return true }
      precondition(MemoryLayout<Vertex>.stride == 20 && MemoryLayout<Draw>.stride == 80)
      let build = Wheel.allCases.compactMap { Part(Mesh($0), device) }
      guard build.count == Wheel.allCases.count else { return false }
      parts = build
      return true
    }

    // Invoke after opaque packs so all common resources (Frame, paint and
    // depth textures) are already bound. No time or core reads during draw.
    @discardableResult
    func draw(
      _ field: AirGate, encoder: MTLRenderCommandEncoder, casting: Bool, planes: [C]
    ) -> Bool {
      guard field.active else { return false }
      guard prepare(encoder.device) else { return false }
      for (i, mount) in mounts.enumerated() {
        let pivot = mount.pivot
        if !casting && planes.contains(where: { plane in
          let r = mount.wheel.radius + 0.04
          return dot(plane, C(pivot.x, 0.5, pivot.y, 1)) + abs(plane.y) * 0.56
            + length(Point(plane.x, plane.z)) * r < 0
        }) { continue }
        let part = parts[mount.wheel.rawValue]
        var draw = Draw(pose: C(pivot.x, pivot.y, 0, 0), flags: .init(0, 0, 450, casting ? 1 : 0))
        encoder.setVertexBuffer(part.vertices, offset: 0, index: 0)
        encoder.setVertexBuffer(part.vertices, offset: 0, index: 1)
        encoder.setVertexBytes(&draw, length: MemoryLayout<Draw>.stride, index: 3)
        encoder.setFragmentBytes(&draw, length: MemoryLayout<Draw>.stride, index: 3)
        encoder.setVertexBuffer(part.skin, offset: 0, index: 4)
        field.joints(i).withUnsafeBytes {
          encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 5)
        }
        encoder.drawIndexedPrimitives(
          type: .triangle, indexCount: part.count, indexType: .uint32, indexBuffer: part.indices,
          indexBufferOffset: 0)
      }
      return true
    }
  }
}
