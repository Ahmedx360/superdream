#if EMERALD_PACKAGE || targetEnvironment(macCatalyst)
  import Foundation
  import Metal
  import simd

  final class TrainerHillFloor {
    private(set) var part: Horizon.Part?
    private var cells = [UInt16]()
    private var styles = [UInt8]()
    private lazy var device = MTLCreateSystemDefaultDevice()

    func leave() { part = nil }

    func sample(_ map: Int32) -> Region? {
      var next = [UInt16](repeating: 0, count: 16 * 21)
      var traits = [UInt8](repeating: 0, count: next.count)
      var outfits = [UInt8](repeating: 0, count: 2)
      guard hillFloorRead(map, &next, &traits, &outfits), let device else {
        leave()
        return nil
      }
      if let part, part.map.id == map, cells == next, styles == outfits { return part.map }

      let mesh = HillMesh(next, traits)
      // Live graphics come from townActors, including the two distant templates.
      // Provide town aliases for packs without the corresponding human costume.
      var aliases = [String: Int32]()
      for (i, style) in outfits.enumerated() {
        switch style {
        case 17, 19, 25, 33, 39, 44, 49...51, 55, 65: aliases[String(i + 1)] = 2
        case 16, 18, 20, 22, 24, 26, 30, 34, 40, 52: aliases[String(i + 1)] = 4
        case 21, 27, 29, 46, 48, 64, 66, 67: aliases[String(i + 1)] = 8
        default: aliases[String(i + 1)] = 3
        }
      }
      guard
        let region = Region.live(
          id: map, name: RegionStream.catalog[map]?.name ?? "Trainer Hill",
          width: 16, height: 21, bytes: mesh.data.count, indoor: true,
          actors: aliases, propIDs: [], chunks: mesh.chunks, links: [], buildings: []),
        let buffer = mesh.data.withUnsafeBytes({
          device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
        })
      else {
        leave()
        return nil
      }
      cells = next
      styles = outfits
      part = Horizon.Part(map: region, vertices: buffer, offset: .zero)
      return region
    }
  }

  // Glazed tiles, low inked partitions and brass rails. The floor and raised
  // spans are separate so only the latter are sent through the shadow pass.
  private struct HillMesh {
    typealias V = SIMD3<Float>
    struct Vertex {
      let x, y, z: Int16
      let u: Int16 = 0, v: Int16 = 0
      let nx, ny, nz: UInt8
      let wind: UInt8 = 0
      let r, g, b: UInt8
      let tree: UInt8 = 0
      let foot: UInt16 = 0
    }
    var data = Data()
    var chunks = [RegionChunk]()
    private var vertices = [Vertex]()
    private var indices = [UInt32]()
    private let center = V(7.5, 0, 10)
    private let ink = V(0.025, 0.047, 0.092), jade = V(0.046, 0.36, 0.32)
    private let gold = V(1, 0.59, 0.105), cream = V(1, 0.86, 0.57)

    init(_ words: [UInt16], _ traits: [UInt8]) {
      func point(_ i: Int) -> V { V(Float(i % 16), 0, Float(i / 16)) }
      for i in words.indices {
        let p = point(i)
        let code = words[i] & 1023
        let trait = traits[i]
        let solid = words[i] & 0xc00 != 0
        let base = code & 1 == 0 ? V(0.74, 0.53, 0.31) : V(0.89, 0.72, 0.46)
        tile(p, 0.5, 0.5, ink)
        if solid { continue }
        tile(p + V(0, 0.004, 0), 0.488, 0.488, base)
        if trait == 0x60 {
          let accent = code == 0x21e ? gold : jade
          tile(p + V(0, 0.01, 0), 0.49, 0.49, ink)
          for j in -2...2 {
            tile(p + V(0, 0.016, Float(j) * 0.19), 0.4, 0.067, accent)
          }
        } else if (0x44...0x47).contains(trait) {
          tile(p + V(0, 0.01, 0), 0.48, 0.48, jade)
          let dir = [V(1, 0, 0), V(-1, 0, 0), V(0, 0, -1), V(0, 0, 1)][Int(trait - 0x44)]
          let side = V(-dir.z, 0, dir.x)
          let tip = p + dir * 0.34 + V(0, 0.02, 0)
          for sign: Float in [-1, 1] {
            let wing = tip - dir * 0.5 + side * sign * 0.32
            let tail = dir * 0.18
            if sign < 0 {
              face(tip, wing, wing - tail, tip - tail, cream)
            } else {
              face(tip, tip - tail, wing - tail, wing, cream)
            }
          }
        } else if trait == 0x48 {
          tile(p + V(0, 0.01, 0), 0.49, 0.49, V(0.25, 0.76, 0.92))
          tile(p + V(-0.09, 0.016, -0.3), 0.29, 0.03, V(repeating: 1))
        } else if trait != 0 {
          tile(p + V(0, 0.01, 0), 0.36, 0.36, jade)
          tile(p + V(0, 0.02, 0), 0.25, 0.25, gold)
        }
      }
      finish(1)
      for i in words.indices where words[i] & 0xc00 != 0 {
        let p = point(i)
        let ledge = traits[i] == 0x3b
        let height: Float = ledge ? 0.13 : (i < 80 ? 1.05 : 0.48)
        block(p, 0.5, 0.05, 0.5, ink)
        block(p + V(0, 0.045, 0), 0.493, height - 0.045, 0.493, jade)
        let cap = p + V(0, height, 0)
        block(cap, 0.496, 0.045, 0.496, ledge ? gold : jade * 1.35)
        tile(cap + V(0, 0.05, 0.38), 0.5, 0.033, gold)
        if i < 80 && !ledge {
          // Recessed panels under the lintel, picked out in brass.
          let face = p + V(0, 0.18, 0.495)
          block(face, 0.38, 0.68, 0.012, ink)
          block(face + V(0, 0.04, 0.014), 0.34, 0.60, 0.01, jade * 0.66)
          block(face + V(0, 0.28, 0.024), 0.075, 0.12, 0.01, gold)
        }
        if ledge {
          for x: Float in [-0.24, 0, 0.24] {
            tile(cap + V(x, 0.05, 0.19), 0.055, 0.13, cream)
          }
        }
      }
      finish(0)
    }

    private mutating func finish(_ material: UInt32) {
      let start = data.count
      vertices.withUnsafeBytes { data.append(contentsOf: $0) }
      chunks.append(
        RegionChunk(
          start: data.count, count: indices.count, vertex: start,
          material: material, tex: 0, x: center.x, z: center.z, top: 1.2, radius: 14,
          yaw: 0, scale: 1, y: nil))
      indices.withUnsafeBytes { data.append(contentsOf: $0) }
      vertices.removeAll(keepingCapacity: true)
      indices.removeAll(keepingCapacity: true)
    }

    private mutating func tile(_ p: V, _ w: Float, _ d: Float, _ color: V) {
      let x = V(w, 0, 0)
      let z = V(0, 0, d)
      face(p - x - z, p - x + z, p + x + z, p + x - z, color)
    }

    private mutating func block(_ p: V, _ w: Float, _ h: Float, _ d: Float, _ color: V) {
      let up = V(0, h, 0)
      let corners = [V(-w, 0, -d), V(-w, 0, d), V(w, 0, d), V(w, 0, -d)]
      for i in corners.indices {
        let a = p + corners[i]
        let b = p + corners[(i + 1) % 4]
        face(a, b, b + up, a + up, color)
      }
      tile(p + up, w, d, color)
    }

    private mutating func face(_ a: V, _ b: V, _ c: V, _ d: V, _ tint: V) {
      let index = UInt32(vertices.count)
      let normal = normalize(cross(b - a, c - a)) * 127 + 128
      let rgb = tint.squareRoot() * 160
      for p in [a, b, c, d] {
        let q: V = ((p - center) * Float(768)).rounded(.toNearestOrAwayFromZero)
        vertices.append(
          Vertex(
            x: Int16(q.x), y: Int16(q.y), z: Int16(q.z),
            nx: UInt8(normal.x), ny: UInt8(normal.y), nz: UInt8(normal.z),
            r: UInt8(rgb.x), g: UInt8(rgb.y), b: UInt8(rgb.z)))
      }
      indices += [index, index + 1, index + 2, index, index + 2, index + 3]
    }
  }
#endif
