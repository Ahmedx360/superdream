import Metal
import MetalCore
import simd

typealias V = SIMD3<Float>
typealias Point = SIMD2<Float>

// Every vertex is generated from geometry. The explicit packed scalars avoid
// SIMD3's implicit padding and match the 20-byte Meadow vertex layout.
private struct SeedVertex {
  var x, y, z: Int16
  var u, v: Int16
  var nx, ny, nz, wind: UInt8
  var r, g, b, tag: UInt8
  var floor: UInt16
}

struct Blossom: Codable {
  let version: Int
  let petals: Int
  let heart: Int
  static let sunrise = Blossom(version: 1, petals: 0xff5ea8, heart: 0xffbb44)
}

struct Model {
  let slice: MeshSlice
  let skin: MTLBuffer?
}

private final class Builder {
  private var seed: UInt64 = 0xe261
  var vertices: [SeedVertex] = []
  var indices: [UInt32] = []
  var skin: [SIMD2<UInt32>] = []
  func random() -> Float {
    seed = seed &* 6_364_136_223_846_793_005 &+ 1
    return Float(seed >> 40) / 16_777_216
  }
  func vertex(_ p: V, _ n: V, _ c: Int, light: Float = 1, bone: Int? = nil, wind: UInt8 = 0) {
    func pigment(_ shift: Int) -> UInt8 {
      UInt8(clamping: Int(Float((c >> shift) & 255) * (160 / 255) * light))
    }
    let normal = normalize(n) * 126 + V(repeating: 128)
    vertices.append(
      SeedVertex(
        x: Int16(p.x * 768), y: Int16(p.y * 768), z: Int16(p.z * 768), u: 0, v: 0,
        nx: UInt8(normal.x), ny: UInt8(normal.y), nz: UInt8(normal.z), wind: wind,
        r: pigment(16), g: pigment(8), b: pigment(0), tag: 0, floor: 0))
    if let bone { skin.append(SIMD2(UInt32(bone), 255)) }
  }
  func finish(_ device: MTLDevice) throws -> Model {
    precondition(MemoryLayout<SeedVertex>.stride == 20)
    precondition(skin.isEmpty || skin.count == vertices.count)
    func upload<T>(_ data: [T]) throws -> MTLBuffer {
      guard
        let result = data.withUnsafeBytes({ raw in
          device.makeBuffer(bytes: raw.baseAddress!, length: raw.count)
        })
      else { throw RenderDevice.Failure.allocation }
      return result
    }
    let slice = MeshSlice(
      vertices: try upload(vertices), offset: 0, nextOffset: 0,
      indices: try upload(indices), indexOffset: 0, count: indices.count)
    let model = Model(slice: slice, skin: skin.isEmpty ? nil : try upload(skin))
    vertices.removeAll(keepingCapacity: true)
    indices.removeAll(keepingCapacity: true)
    skin.removeAll(keepingCapacity: true)
    return model
  }
  func quad(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) {
    indices.append(contentsOf: [a, b, c, c, d, a])
  }
  // Rotate a tapered ellipsoid about Z and Y. The high and low latitudes
  // blend separate pigments for leaves, stamens and the pollinator's fur.
  func oval(
    _ p: V, _ r: V, _ color: Int, yaw: Float = 0, bend: Float = 0, detail: Int = 8,
    joint: Int? = nil, pattern: ((V) -> Int)? = nil
  ) {
    let rotation =
      simd_quatf(angle: yaw, axis: V(0, 1, 0)) * simd_quatf(angle: bend, axis: V(0, 0, 1))
    let sides = UInt32(detail)
    for i in 0...detail / 2 {
      let pitch = Float.pi * (Float(i * 2) / Float(detail) - 0.5)
      for j in 0..<detail {
        let theta = Float(j * 2) * .pi / Float(detail)
        let n = V(cos(theta) * cos(pitch), sin(pitch), sin(theta) * cos(pitch))
        let k = UInt32(vertices.count)
        vertex(
          p + rotation.act(n * r), rotation.act(n / r), pattern?(n) ?? color,
          light: 0.92 + 0.09 * n.y, bone: joint)
        if i > 0 {
          let next = j == detail - 1 ? k + 1 - sides : k + 1
          quad(k - sides, k, next, next - sides)
        }
      }
    }
  }
  func ground() {
    let width = 128
    for i in 0...width {
      for j in 0...width {
        let x = Float(j - width / 2) * 0.25
        let z = Float(i - width / 2) * 0.25
        let patch = sin(z * 1.7 + x * 2) * 0.6 + sin(x * 0.84 - z * 1.25) * 0.3 + random() * 0.25
        let color = patch > 0.5 ? 0x9cc957 : patch < -0.3 ? 0x5a9e52 : 0x7cb851
        let k = UInt32(vertices.count)
        let stride = UInt32(width + 1)
        vertex(V(x, -0.01, z), V(0, 1, 0), color)
        if i > 0 && j > 0 { quad(k - stride - 1, k - 1, k, k - stride) }
      }
    }
  }
  func turf() {
    // The extra strips are visible only in portrait. Maintain the same blade
    // density as the central clearing without filling unseen corners.
    let patches = [
      (count: 9500, width: Float(15), start: Float(-7), length: Float(13)),
      (count: 1200, width: 7, start: -11, length: 4),
      (count: 1600, width: 7, start: 6, length: 5),
    ]
    for strip in patches {
      for _ in 0..<strip.count {
        let x = (random() - 0.5) * strip.width
        let z = random() * strip.length + strip.start
        let patch = sin(z * 1.7 + x * 2) * 0.6 + sin(x * 0.84 - z * 1.25) * 0.3
        let tip = patch > 0.45 ? 0xd9ed77 : patch < -0.35 ? 0x89ce78 : 0xb7dc5b
        let height = 0.08 + random() * 0.21
        for _ in 0..<4 {
          let k = UInt32(vertices.count)
          let angle = random() * 6.283
          let dir = V(cos(angle), 0, sin(angle))
          let side = V(-dir.z, 0, dir.x)
          let root = V(x, 0, z) + dir * 0.035
          let h = height * (0.55 + 0.5 * random())
          let mid = root + dir * h * 0.28 + V(0, h * 0.64, 0)
          let n = V(-dir.x * 0.55, 1, -dir.z * 0.55)
          vertex(root - side * 0.017, n, 0x408655)
          vertex(root + side * 0.017, n, 0x408655)
          vertex(mid - side * 0.014, n, tip, light: 0.88, wind: 156)
          vertex(mid + side * 0.014, n, tip, light: 0.88, wind: 156)
          vertex(root + dir * h * 0.72 + V(0, h, 0), n, tip, wind: 255)
          quad(k, k + 1, k + 3, k + 2)
          indices.append(contentsOf: [k + 2, k + 3, k + 4])
        }
      }
    }
  }
  func flower(_ base: V, _ scale: Float, _ petals: Int, _ heart: Int, joint: Int? = nil) {
    let point = base + V(0, 0.42 * scale, 0)
    oval(base + V(0, 0.2 * scale, 0), V(0.018, 0.24, 0.018) * scale, 0x379365, joint: joint)
    for i in 0..<7 {
      let angle = Float(i) * 2 * .pi / 7
      let axis = V(cos(angle), 0, sin(angle))
      oval(
        point + axis * (0.107 * scale), V(0.118, 0.031, 0.063) * scale, petals,
        yaw: -angle, bend: 0.22, detail: 8, joint: joint)
    }
    oval(
      point + V(0, 0.024 * scale, 0), V(0.086, 0.051, 0.086) * scale, heart, detail: 12,
      joint: joint)
  }
  func woodland() {
    for i in 0..<200 {
      let r = random() * 0.36 + 0.09
      let x = random() * 15 - 7.5
      let z = random() * 18 - 9
      if abs(x) < 2.5 && abs(z) < 2.1 { continue }
      oval(V(x, 0, z), V(r, r * 0.65, r * 0.78), 0x72867c, bend: r - 0.19, detail: 10) { n in
        n.y > 0.65 ? 0x7caa5d : 0x72867c
      }
      if i % 4 == 0 {
        let p = V(x + r * 0.8, 0.23, z)
        oval(p, V(0.061, 0.23, 0.065), 0xffdfa4, bend: 0.12)
        oval(p + V(0, 0.14, 0), V(0.18, 0.12, 0.18), 0xe95331, detail: 12)
        for _ in 0..<4 {
          let ang = random() * 6.28
          oval(p + V(cos(ang) * 0.1, 0.236, sin(ang) * 0.1), V(0.024, 0.012, 0.024), 0xfff6d4)
        }
      }
    }
    for _ in 0..<206 {
      let x = random() * 11 - 5.5
      let z = random() * 16 - 7.5
      if abs(x) < 1.9 && abs(z) < 1.55 && random() < 0.8 { continue }
      flower(V(x, 0, z), 0.42 + 0.5 * random(), random() < 0.50 ? 0xfffaf0 : 0xffad25, 0xff901f)
    }
    // Arcing tree trunks with bark ridges, side shoots and overlapping leaf clusters.
    for (j, root) in [
      V(-2.7, 0, -3.1), V(2.65, 0, -2.8), V(0.4, 0, -5.4), V(-5, 0, -1.3), V(5, 0, -1.7),
      V(-3.7, 0, 4.7), V(4.4, 0, 5.2), V(-2.58, 0, 10.3), V(2.6, 0, 10.5),
      V(-2.9, 0, -7.4), V(2.9, 0, -7.2),
    ].enumerated() {
      oval(root + V(0, 1.35, 0), V(0.39, 2, 0.43), 0x835140, bend: 0.08, detail: 14)
      for i in 0..<9 {
        let a = Float(i) * 6.28 / 9
        let dir = V(cos(a), 0, sin(a))
        oval(root + dir * 0.43, V(0.65, 0.17, 0.15), 0x835140, yaw: -a, bend: -0.30)
        oval(root + dir * 0.36 + V(0, 2, 0), V(0.87, 0.13, 0.14), 0x764339, yaw: -a, bend: 0.79)
      }
      let colors = j % 3 == 0 ? [0xffc79c, 0xff8e93, 0xea6877] : [0xc7e665, 0x8cc74f, 0x4f9951]
      for _ in 0..<64 {
        let a = random() * 6.28
        let r = random() * 1.53
        let c = root + V(cos(a) * r, 3.4 - r * 0.47 + random() * 0.26, sin(a) * r)
        oval(c, V(0.72, 0.52, 0.7), colors[2], detail: 12)
        for _ in 0..<20 {
          let theta = random() * 6.28
          let p = c + V(cos(theta) * 0.62, random() * 0.63 - 0.1, sin(theta) * 0.63)
          let axis = V(cos(theta), 0, sin(theta))
          let k = UInt32(vertices.count)
          let side = V(-axis.z, 0, axis.x) * 0.091
          let n = axis * 0.7 + V(0, 1, 0)
          let pigment = colors[Int(random() * 2.999)]
          vertex(p - side, n, pigment)
          vertex(p + axis * 0.28 - V(0, 0.11, 0), n, pigment)
          vertex(p + side, n, pigment)
          vertex(p - axis * 0.16 + V(0, 0.125, 0), n, pigment)
          quad(k, k + 1, k + 2, k + 3)
        }
      }
    }
  }
  func bee() {
    let ink = 0x302034
    oval(V(0, 0, -0.10), V(0.34, 0.32, 0.48), 0xffbd32, detail: 36, joint: 0) { n in
      cos(n.z * 13 - 1.4) > 0.34 ? ink : 0xffb32b
    }
    oval(V(0, 0.08, 0.21), V(0.36, 0.32, 0.29), 0xffc535, detail: 28, joint: 0)
    let gem = V(0, 0.16, 0.482)
    for side: Float in [-1, 1] {
      let eye = gem + V(side * 0.152, -0.01, -0.014)
      oval(eye, V(0.067, 0.11, 0.056), ink, detail: 16, joint: 0)
      oval(eye + V(-0.019, 0.042, 0.04), V(repeating: 0.025), 0xffffff, detail: 10, joint: 0)
      oval(eye + V(side * 0.066, -0.11, -0.033), V(0.058, 0.029, 0.022), 0xf36c46, joint: 0)
      oval(V(side * 0.16, 0.4, 0.2), V(0.013, 0.148, 0.013), ink, bend: -side * 0.48, joint: 0)
      oval(V(side * 0.226, 0.526, 0.2), V(repeating: 0.043), ink, joint: 0)
      for k in 0..<2 {
        let point = V(side * (k == 0 ? 0.46 : 0.40), 0.27, k == 0 ? -0.11 : -0.32)
        let bone = side < 0 ? 1 : 2
        let size = V(k == 0 ? 0.32 : 0.26, 0.041, k == 0 ? 0.14 : 0.11)
        let yaw = side * (k == 0 ? 0.18 : 0.50)
        oval(point, size, 0x5b9ba9, yaw: yaw, bend: side * 0.26, detail: 20, joint: bone)
        oval(
          point + V(0, 0.012, 0), size * 0.94, 0xd7fbff, yaw: yaw, bend: side * 0.26, detail: 20,
          joint: bone)
      }
      for k in 0..<3 {
        oval(
          V(side * 0.17, -0.235, Float(k) * 0.17 - 0.24), V(0.05, 0.11, 0.058), ink,
          bend: side * 0.36, detail: 10, joint: 0)
      }
    }
    oval(V(0, 0.092, 0.495), V(0.033, 0.019, 0.019), ink, joint: 0)
  }
}

struct GroveMeshes {
  let floor, grass, garden, pollinator, blossom: Model
  init(_ device: MTLDevice, flower: Blossom) throws {
    let build = Builder()
    build.ground()
    floor = try build.finish(device)
    build.turf()
    grass = try build.finish(device)
    build.woodland()
    garden = try build.finish(device)
    build.bee()
    pollinator = try build.finish(device)
    build.flower(.zero, 1.8, flower.petals, flower.heart, joint: 0)
    blossom = try build.finish(device)
  }
}
