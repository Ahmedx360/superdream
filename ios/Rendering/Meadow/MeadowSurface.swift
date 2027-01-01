import simd

/// An immutable height field over the triangles of a rendered floor. The two
/// optional channels are signed distance into the liquid and physical depth.
/// The rendered bed itself can be shallower because of refraction.
public struct SurfaceMesh: Sendable {
  public struct Vertex: Sendable {
    let p: SIMD3<Float>
    let liquid: SIMD2<Float>

    public init(_ position: SIMD3<Float>, distance: Float = -1, depth: Float = 0) {
      p = position
      liquid = SIMD2(distance, depth)
    }
  }

  private let vertices: [Vertex]
  private let indices: [UInt32]
  private let bins: [[Int32]]
  private let low, high, density: SIMD2<Float>
  private static let side = 64

  /// Build once when loading a scene. Keep the original index order and
  /// diagonal so contact heights match the GPU, even on irregular meshes.
  public init?(vertices: [Vertex], indices: [UInt32]) {
    guard !vertices.isEmpty, !indices.isEmpty, indices.count % 3 == 0,
      indices.count <= Int32.max
    else { return nil }
    var low = SIMD2<Float>(repeating: .infinity)
    var high = -low
    for vertex in vertices {
      let p = vertex.p
      guard p.x.isFinite, p.y.isFinite, p.z.isFinite,
        vertex.liquid.x.isFinite, vertex.liquid.y.isFinite
      else { return nil }
      low = min(low, SIMD2(p.x, p.z))
      high = max(high, SIMD2(p.x, p.z))
    }
    guard high.x > low.x, high.y > low.y else { return nil }
    let density = Float(Self.side) / (high - low)
    guard density.x.isFinite, density.y.isFinite, (high - low).x.isFinite,
      (high - low).y.isFinite
    else { return nil }
    var bins = [[Int32]](repeating: [], count: Self.side * Self.side)
    // Prevent malformed data with many large overlapping triangles
    // creating an unbounded index. Large triangles are otherwise fine.
    var budget = max(65_536, indices.count * 8)
    for i in stride(from: 0, to: indices.count, by: 3) {
      var a = high
      var b = low
      for j in i...i + 2 {
        let index = Int(indices[j])
        guard index < vertices.count else { return nil }
        let p = vertices[index].p
        a = min(a, SIMD2(p.x, p.z))
        b = max(b, SIMD2(p.x, p.z))
      }
      let start = Self.bin((a - low) * density)
      let end = Self.bin((b - low) * density)
      budget -= (end.x - start.x + 1) * (end.y - start.y + 1)
      guard budget >= 0 else { return nil }
      for y in start.y...end.y {
        for x in start.x...end.x {
          bins[y * Self.side + x].append(Int32(i))
        }
      }
    }
    self.low = low
    self.high = high
    self.density = density
    self.bins = bins
    self.vertices = vertices
    self.indices = indices
  }

  private static func bin(_ p: SIMD2<Float>) -> (x: Int, y: Int) {
    (Swift.min(side - 1, Int(p.x)), Swift.min(side - 1, Int(p.y)))
  }

  fileprivate func hit(_ p: SIMD2<Float>) -> (Vertex, SIMD3<Float>)? {
    guard p.x >= low.x, p.x <= high.x, p.y >= low.y, p.y <= high.y else { return nil }
    let bin = Self.bin((p - low) * density)
    var top: (Vertex, SIMD3<Float>)?
    for start in bins[bin.y * Self.side + bin.x] {
      let i = Int(start)
      let a = vertices[Int(indices[i])]
      let b = vertices[Int(indices[i + 1])]
      let c = vertices[Int(indices[i + 2])]
      let u = b.p - a.p
      let v = c.p - a.p
      let dx = p.x - a.p.x
      let dz = p.y - a.p.z
      let det = u.x * v.z - u.z * v.x
      guard abs(det) > 1e-10 else { continue }
      let s = (dx * v.z - dz * v.x) / det
      let t = (dz * u.x - dx * u.z) / det
      guard s >= -1e-5, t >= -1e-5, s + t <= 1.00001 else { continue }
      let point = a.p + s * u + t * v
      if let top, point.y <= top.0.p.y { continue }
      let water = a.liquid + s * (b.liquid - a.liquid) + t * (c.liquid - a.liquid)
      let normal = cross(u, v)
      top = (
        Vertex(point, distance: water.x, depth: water.y),
        normalize(normal.y < 0 ? -normal : normal)
      )
    }
    return top
  }
}

/// World-space XZ query. The transform matches a mesh translated in model
/// units, then uniformly scaled about an anchor. No camera or view dependency.
public struct SurfaceEnvironment: Sendable {
  public enum Material: Sendable { case ground, sand, water }
  public struct Sample: Sendable {
    public let material: Material
    public let height: Float
    public let normal: SIMD3<Float>
    public let waterDepth: Float
    public let velocity: SIMD3<Float>
  }

  private let mesh: SurfaceMesh?
  private let anchor: SIMD2<Float>
  private let ground: Material
  public let translation: SIMD2<Float>
  public let scale: Float
  public let waterLevel: Float?

  public init(
    mesh: SurfaceMesh? = nil, ground: Material = .ground,
    anchor: SIMD2<Float> = .zero, translation: SIMD2<Float> = .zero,
    scale: Float = 1, waterLevel: Float? = nil
  ) {
    precondition(scale.isFinite && scale > 0 && ground != .water)
    self.mesh = mesh
    self.anchor = anchor
    self.translation = translation
    self.scale = scale
    self.ground = ground
    self.waterLevel = waterLevel.map { $0 * scale }
  }

  /// A still water plane for now. Optical waves and spray don't displace
  /// physical contacts or introduce discontinuities as the clock advances.
  public func sample(at position: SIMD2<Float>, time _: Float) -> Sample {
    let p = (position - anchor) / scale + anchor - translation
    let up = SIMD3<Float>(0, 1, 0)
    guard let (hit, normal) = mesh?.hit(p) else {
      return Sample(material: ground, height: 0, normal: up, waterDepth: 0, velocity: .zero)
    }
    if let waterLevel, hit.liquid.x > 0, hit.liquid.y > 0 {
      return Sample(
        material: .water, height: waterLevel, normal: up,
        waterDepth: hit.liquid.y * scale, velocity: .zero)
    }
    return Sample(
      material: ground, height: hit.p.y * scale, normal: normal,
      waterDepth: 0, velocity: .zero)
  }
}

/// A spherical contact with the sampled surface. Timings stay with the
/// choreography: rebound acceleration is solved from the approach, and a
/// floating body settles about its own buoyant center after a damped plunge.
public struct SphereContact: Sendable {
  public let surface: SurfaceEnvironment.Sample
  public let radius: Float
  public let restingHeight: Float
  public let compression: Float
  public var floats: Bool { surface.material == .water }

  public init(
    _ surface: SurfaceEnvironment.Sample, radius: Float,
    buoyantCenter: Float, clearance: Float = 0
  ) {
    self.surface = surface
    self.radius = radius
    restingHeight =
      surface.height + (surface.material == .water ? buoyantCenter : radius + clearance)
    compression = surface.material == .water ? radius - buoyantCenter : 0
  }

  public func plunge(age: Float, damping: Float, entryRate: Float) -> Float {
    compression * exp(-damping * age) * (1 - entryRate * age)
  }

  public func intersectionRadius(at center: Float) -> Float {
    let h = center - surface.height
    return sqrt(max(0, radius * radius - h * h))
  }
}
