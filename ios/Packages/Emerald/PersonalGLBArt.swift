#if canImport(ModelImport)
  import ModelImport
#endif
import Foundation
import simd

extension PersonalGLB {
  // Render the full model at double resolution. Fit each imported model
  // independently so long tails and wings do not inherit an unrelated crop.
  struct Portrait {
    static let side = 512
    var depth = [Float](repeating: -.infinity, count: side * side)
    var rgb = [XYZ](repeating: .zero, count: side * side)
    let center: XYZ
    let scale: Float
    let x = XYZ(cos(Float.pi / 9), 0, sin(Float.pi / 9))
    let z = XYZ(-sin(Float.pi / 9), 0, cos(Float.pi / 9))
    var budget = 64 * mib

    init(_ model: Model) throws {
      if let portrait = model.portrait {
        center = portrait.center
        scale = Float(Self.side) / portrait.size
        guard scale.isFinite, scale > 0 else { throw Failure("The face cannot be framed.") }
        return
      }
      center = (model.mesh.low + model.mesh.high) / 2
      let extent = model.mesh.high - model.mesh.low
      scale = Float(Self.side) / (1.1 * max(extent.y, simd_dot(x, extent)))
      guard scale.isFinite, scale > 0 else { throw Failure("The model cannot be framed.") }
    }

    struct Sample {
      let p, n, color: XYZ
      let uv: SIMD2<Float>
    }

    static func lit(_ surface: XYZ, _ normal: XYZ) -> XYZ {
      let n = simd_length_squared(normal) > 0.0001 ? simd_normalize(normal) : XYZ(0, 0, 1)
      let key = max(0, min(1, (0.1 + simd_dot(n, XYZ(-0.46, 0.65, 0.605))) / 1.1))
      let rim = max(0, simd_dot(n, XYZ(0.65, 0.58, -0.49)))
      let gloss = pow(max(0, simd_dot(n, XYZ(-0.257, 0.363, 0.896))), 36)
      let light =
        XYZ(0.31, 0.32 + n.y * 0.045, 0.4 + n.y * 0.105)
        + key * XYZ(1.09, 1, 0.88) + rim * XYZ(0.52, 0.7, 0.96)
      return surface * light + gloss * XYZ(0.057, 0.047, 0.042)
    }

    mutating func draw(_ part: GLB.Part, map: GLB.Pixels?) throws {
      let mid = Float(Self.side - 1) / 2
      let projected: [Sample] = part.vertices.map { v in
        let p = (v.point - center) * scale
        let screen = XYZ(mid + simd_dot(x, p), mid - p.y, simd_dot(z, p))
        let n = XYZ(simd_dot(x, v.normal), v.normal.y, simd_dot(z, v.normal))
        return Sample(p: screen, n: n, color: v.color, uv: v.uv)
      }
      for i in stride(from: 0, to: part.indices.count, by: 3) {
        if i % 12288 == 0 { try Task.checkCancellation() }
        let a = projected[Int(part.indices[i])]
        let b = projected[Int(part.indices[i + 1])]
        let c = projected[Int(part.indices[i + 2])]
        let ab = b.p - a.p
        let ac = c.p - a.p
        let area = ab.x * ac.y - ab.y * ac.x
        guard area.isFinite, abs(area) > 0.000001 else { continue }
        let lo = simd_min(a.p, simd_min(b.p, c.p))
        let hi = simd_max(a.p, simd_max(b.p, c.p))
        let left = max(0, Int(ceil(lo.x)))
        let top = max(0, Int(ceil(lo.y)))
        let right = min(Self.side - 1, Int(floor(hi.x)))
        let bottom = min(Self.side - 1, Int(floor(hi.y)))
        guard left <= right, top <= bottom else { continue }
        budget -= (right - left + 1) * (bottom - top + 1)
        guard budget >= 0 else { throw Failure("Simplify overlapping faces before importing.") }
        for y in top...bottom {
          let dy = Float(y) - a.p.y
          for x in left...right {
            let dx = Float(x) - a.p.x
            let s = (dx * ac.y - dy * ac.x) / area
            let t = (dy * ab.x - dx * ab.y) / area
            let r = 1 - s - t
            guard min(r, s, t) >= -0.000001 else { continue }
            let j = y * Self.side + x
            let z = a.p.z + s * ab.z + t * ac.z
            guard z >= depth[j] else { continue }
            var color = r * a.color + s * b.color + t * c.color
            if let map {
              let pixel = map.sample(r * a.uv + s * b.uv + t * c.uv)
              guard pixel.w >= 0.45 else { continue }
              color *= XYZ(pixel.x, pixel.y, pixel.z)
            }
            depth[j] = z
            rgb[j] = Self.lit(color, r * a.n + s * b.n + t * c.n)
          }
        }
      }
    }

    func image() throws -> GLB.Pixels {
      let size = Self.side / 2
      var bytes = [UInt8](repeating: 0, count: 4 * size * size)
      var painted = false
      for y in 0..<size {
        for x in 0..<size {
          let i = 2 * (y * Self.side + x)
          let dest = 4 * (y * size + x)
          var count = 0
          var sum = XYZ.zero
          for p in [i, i + 1, i + Self.side, i + Self.side + 1] where depth[p].isFinite {
            sum += rgb[p]
            count += 1
          }
          guard count > 0 else { continue }
          painted = true
          for c in 0..<3 {
            var channel = sum[c] / Float(count)
            if channel > 0.77 { channel = 0.77 + 0.23 * (1 - exp((0.77 - channel) / 0.23)) }
            let value =
              channel <= 0.0031308 ? 12.92 * channel : 1.055 * pow(channel, 1 / 2.4) - 0.055
            bytes[dest + c] = UInt8(max(0, min(255, (255 * value).rounded())))
          }
          bytes[dest + 3] = UInt8((255 * count + 2) / 4)
        }
      }
      guard painted else { throw Failure("The model produced an empty portrait.") }
      return GLB.Pixels(width: size, height: size, rgba: bytes)
    }
  }
}

extension PersonalGLB.Model {
  func render(_ input: GLB.Input, to folder: URL) throws -> [[String: Any]] {
    var portrait = try PersonalGLB.Portrait(self)
    var remaining = 24 * PersonalGLB.mib
    var atlases = [[String: Any]]()
    // Decode one image at a time, even for models with many materials.
    for slot in 0...mesh.textures.count {
      try Task.checkCancellation()
      try autoreleasepool {
        var map: GLB.Pixels?
        if slot > 0 {
          let texture = mesh.textures[slot - 1]
          let pixels = try input.pixels(texture, allowance: remaining)
          remaining -= pixels.width * pixels.height
          let name = "t\(slot).png"
          try pixels.png().write(
            to: folder.appendingPathComponent(name), options: .withoutOverwriting)
          var descriptor: [String: Any] = [
            "file": name, "source": texture.image, "materials": texture.materials,
            "width": pixels.width, "height": pixels.height,
          ]
          if !texture.mirrorX && !texture.mirrorY {
            descriptor["name"] = try sheets[slot - 1]?.name(
              input.label(for: texture), pixels: pixels)
          }
          atlases.append(descriptor)
          map = pixels
        }
        for part in mesh.parts where part.texture == slot { try portrait.draw(part, map: map) }
      }
    }
    try portrait.image().png().write(
      to: folder.appendingPathComponent("face.png"), options: .withoutOverwriting)
    return atlases
  }
}
