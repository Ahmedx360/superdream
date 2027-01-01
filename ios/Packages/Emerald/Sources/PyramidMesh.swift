#if EMERALD_PACKAGE || targetEnvironment(macCatalyst)
  import Foundation
  import simd

  // Swift counterpart of the Battle Pyramid family brush, restricted to the
  // generated maze. One shared sand lattice spans all sixteen square seams.
  struct PyramidMesh {
    private typealias V = SIMD3<Float>
    private static let side = PyramidFloor.side
    private static let center = Float(side - 1) / 2
    private static let bronze = V(0.462, 0.165, 0.041), gold = V(1, 0.624, 0.141)

    // MetalCore geometry::Vertex. Both spans have their own local indices.
    private struct Vertex {
      let x, y, z: Int16
      let u: Int16 = 0, v: Int16 = 0
      let nx, ny, nz: UInt8
      let wind: UInt8 = 0
      let r, g, b: UInt8
      let tree: UInt8 = 0
      let foot: UInt16 = 0
    }
    struct Chunk: Encodable {
      let vertex, start, count: Int
      let material: UInt32
      let top: Float
      let x = center, z = center, radius = center + 0.62
      let tex = 0, yaw = 0, scale = 1
    }

    private(set) var data = Data()
    private(set) var chunks = [Chunk]()
    private var vertices = [Vertex]()
    private var indices = [UInt32]()

    init(_ cells: [UInt16]) throws {
      let n = Self.side
      guard MemoryLayout<Vertex>.stride == 20, cells.count == n * n else {
        throw TerrainError("bad Pyramid grid or vertex layout")
      }
      var walls = [Bool](repeating: false, count: cells.count)
      var exit: Int?
      for (i, word) in cells.enumerated() {
        let code = word & 1023
        if word & 0xc00 != 0 {
          guard
            (608...613).contains(code) || (616...620).contains(code) || (624...628).contains(code)
          else { throw TerrainError("unexpected Pyramid masonry") }
          walls[i] = true
        } else if code == 654 && exit == nil {
          exit = i  // The remaining behavior-13 panel, at either elevation.
        } else if code != 653 {
          throw TerrainError("unexpected Pyramid path")
        }
      }
      guard let exit else { throw TerrainError("missing Pyramid panel") }
      sand(walls)
      finish(material: 1, top: 0)

      // Join the longer untouched axis first, with horizontal ties. A turn
      // starts another run. Never extend the footing into a walkable tile.
      for i in cells.indices where walls[i] {
        let x = i % n
        let z = i / n
        let elevation = cells[i] >> 12
        var w = 1
        var d = 1
        while x + w < n && walls[i + w] && cells[i + w] >> 12 == elevation { w += 1 }
        while z + d < n && walls[i + d * n] && cells[i + d * n] >> 12 == elevation { d += 1 }
        if w >= d { d = 1 } else { w = 1 }
        for j in 0..<w { walls[i + j] = false }
        for j in 0..<d { walls[i + j * n] = false }
        masonry(V(Float(x) + Float(w - 1) / 2, 0, Float(z) + Float(d - 1) / 2), Float(w), Float(d))
      }
      stairs(V(Float(exit % n), 0, Float(exit / n)))
      finish(material: 0, top: 0.75)
    }

    private mutating func finish(material: UInt32, top: Float) {
      let base = data.count
      vertices.withUnsafeBytes { data.append(contentsOf: $0) }
      chunks.append(
        Chunk(vertex: base, start: data.count, count: indices.count, material: material, top: top))
      indices.withUnsafeBytes { data.append(contentsOf: $0) }
      vertices = []
      indices = []
    }

    private mutating func point(_ p: V, _ color: V, _ normal: V) {
      func byte(_ x: Float) -> UInt8 { UInt8(clamping: Int(x.rounded())) }
      let q = (p - V(Self.center, 0, Self.center)) * 768
      let c = color.squareRoot() * 160
      let n = normal * 127 + 128
      vertices.append(
        Vertex(
          x: Int16(q.x.rounded()), y: Int16(q.y.rounded()), z: Int16(q.z.rounded()),
          nx: byte(n.x), ny: byte(n.y), nz: byte(n.z), r: byte(c.x), g: byte(c.y), b: byte(c.z)))
    }

    private mutating func sand(_ walls: [Bool]) {
      let n = Self.side
      let pitch = 4 * n + 1
      var contact = [Float](repeating: 0, count: pitch * pitch)
      // The painter's .4 - 1.12 * distance falls to zero before the
      // centre of even a one-tile passage. Stamp only its support.
      for i in walls.indices where walls[i] {
        let x = 4 * (i % n) + 2
        let z = 4 * (i / n) + 2
        for v in max(0, z - 3)...min(pitch - 1, z + 3) {
          for u in max(0, x - 3)...min(pitch - 1, x + 3) {
            let dx = max(0, abs(x - u) - 2)
            let dz = max(0, abs(z - v) - 2)
            let shade = 0.4 - 0.28 * sqrt(Float(dx * dx + dz * dz))
            contact[v * pitch + u] = max(contact[v * pitch + u], shade)
          }
        }
      }
      vertices.reserveCapacity(contact.count)
      indices.reserveCapacity(6 * (pitch - 1) * (pitch - 1))
      let row = UInt32(pitch)
      for v in 0..<pitch {
        let z = Float(v) * 0.25 - 0.5
        let ripple = sin(z * 1.9)
        for u in 0..<pitch {
          let x = Float(u) * 0.25 - 0.5
          let grain = 0.035 * sin(x * 1.4 + ripple) + 0.024 * cos(z * 3 - x)
          let tint = V(0.701, 0.451, 0.198) * (1 + grain - contact[v * pitch + u])
          let i = UInt32(vertices.count)
          point(V(x, 0, z), tint, V(0, 1, 0))
          if u > 0 && v > 0 { indices += [i, i - row - 1, i - 1, i, i - row, i - row - 1] }
        }
      }
    }

    private mutating func face(_ a: V, _ b: V, _ c: V, _ d: V, _ color: V) {
      let i = UInt32(vertices.count)
      let normal = normalize(cross(b - a, c - a))
      point(a, color, normal)
      point(b, color, normal)
      point(c, color, normal)
      point(d, color, normal)
      indices += [i, i + 1, i + 2, i, i + 2, i + 3]
    }

    private mutating func stone(
      _ base: V, _ w: Float, _ d: Float, _ y: Float, _ h: Float,
      _ tint: V, bevel: Float = 0, diamond: Bool = false
    ) {
      let x = diamond ? V(0.7071, 0, 0.7071) : V(1, 0, 0)
      let z = diamond ? V(-0.7071, 0, 0.7071) : V(0, 0, 1)
      let a = base + V(0, y, 0)
      let b = a + V(0, h, 0)
      let u = x * (w / 2)
      let v = z * (d / 2)
      let r = u - x * bevel
      let s = v - z * bevel
      face(b - r - s, b - r + s, b + r + s, b + r - s, tint)
      face(a - u + v, a + u + v, b + r + s, b - r + s, tint)
      face(a + u - v, a - u - v, b - r - s, b + r - s, tint)
      face(a + u + v, a + u - v, b + r - s, b + r + s, tint)
      face(a - u - v, a - u + v, b - r + s, b - r - s, tint)
    }

    private mutating func masonry(_ p: V, _ w: Float, _ d: Float) {
      let h: Float = 0.72
      stone(p, w - 0.02, d - 0.02, 0, h * 0.21, V(0.305, 0.119, 0.056), bevel: 0.045)
      stone(p, w - 0.12, d - 0.12, h * 0.21, h * 0.53, V(0.597, 0.25, 0.082), bevel: 0.045)
      stone(p, w - 0.18, d - 0.18, h * 0.74, h * 0.08, Self.bronze)
      stone(p, w - 0.07, d - 0.07, h * 0.82, h * 0.18, V(0.888, 0.578, 0.246), bevel: 0.065)
      if w == 1 && d == 1 {
        stone(p, 0.34, 0.34, h, 0.012, Self.bronze, diamond: true)
        stone(p, 0.19, 0.19, h + 0.012, 0.01, Self.gold, diamond: true)
      } else if max(w, d) >= 3 {
        stone(p, w - 0.92, d - 0.92, h, 0.008, V(0.694, 0.342, 0.107))
      }
    }

    private mutating func stairs(_ p: V) {
      stone(p, 0.96, 0.96, 0, 0.012, Self.gold)
      stone(p, 0.82, 0.82, 0.012, 0.009, V(0.009, 0.045, 0.063))
      for i in 0..<4 {
        let f = Float(i)
        let tint = i == 0 ? V(0.022, 0.138, 0.165) : V(0.27, 0.638, 0.515)
        stone(p + V(0, 0, (f - 1.5) * 0.18), 0.4 + f * 0.09, 0.122, 0.021, 0.006 + f * 0.003, tint)
      }
    }
  }
#endif
