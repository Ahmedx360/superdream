import Metal
import simd

/// The one wind. Moves the wind map once a frame; Wind.h reads it in any shader.
final class Wind {
  static let way = simd_normalize(SIMD2<Float>(0.885, -0.465))
  static let cells = 160, cell: Float = 0.25
  struct Air { var at = SIMD4<Float>.zero, sky = SIMD4<Float>.zero }
  private struct Input {
    var now = SIMD4<Float>.zero, base = SIMD4<Int32>.zero, cell = SIMD4<Float>.zero
    var body = (SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero)
  }
  private let state: MTLComputePipelineState, maps: [MTLTexture]
  private var turn = 0, last: Float = -1, base = SIMD2<Int32>.zero, place: Int32?, before = SIMD2<Float>.zero
  private var bodies = [SIMD2<Float>](repeating: .init(repeating: 1e6), count: 4)
  private(set) var anchor = SIMD2<Float>.zero, air = Air()
  var map: MTLTexture { maps[turn] }
  private(set) var clouds: MTLBuffer?
  private var centres = SIMD4<Int32>.zero

  // A 32-cell window per octave. Re-centre only after 8 cells of drift,
  // keeping the immutable buffer alive for already submitted frames.
  private func prepareClouds(_ at: SIMD2<Float>) {
    let q = at - SIMD2<Float>(0.885, -0.465) * air.sky.x * 0.55
    // The origin must round-trip through the float table exactly.
    guard abs(q.x) < 8_388_608, abs(q.y) < 8_388_608 else { clouds = nil; return }
    let cells = SIMD4<Int32>(SIMD4(q.x, q.y, q.x, q.y) * SIMD4(0.115, 0.115, 0.29, 0.29))
    if clouds != nil, (0..<4).allSatisfy({ abs(centres[$0] - cells[$0]) <= 8 }) { return }
    centres = cells
    let base = centres &- SIMD4(repeating: 16)
    guard let buffer = map.device.makeBuffer(length: (1 + 2 * 32 * 32) * 16, options: .storageModeShared)
    else {
      clouds = nil
      return
    }
    let table = buffer.contents().assumingMemoryBound(to: SIMD4<Float>.self)
    table[0] = SIMD4<Float>(base)
    for k in 0..<2 {
      for y in 0..<32 {
        for x in 0..<32 {
          let i = Int(base[2 * k]) + x, j = Int(base[2 * k + 1]) + y
          table[1 + k * 1024 + y * 32 + x] = SIMD4(
            Self.lattice(i, j, 61 + k), Self.lattice(i + 1, j, 61 + k),
            Self.lattice(i, j + 1, 61 + k), Self.lattice(i + 1, j + 1, 61 + k))
        }
      }
    }
    clouds = buffer
  }

  init?(_ device: MTLDevice, _ library: MTLLibrary) {
    let d = MTLTextureDescriptor()
    d.textureType = .type2DArray
    d.pixelFormat = .rgba16Float
    (d.width, d.height, d.arrayLength) = (Self.cells, Self.cells, 3)
    d.usage = [.shaderRead, .shaderWrite]
    d.storageMode = .private
    guard let f = library.makeFunction(name: "windStep"), let s = try? device.makeComputePipelineState(function: f),
      let a = device.makeTexture(descriptor: d), let b = device.makeTexture(descriptor: d) else { return nil }
    (state, maps) = (s, [a, b])
  }
  /// player and bodies stand in the map's own tiles. The plane of the wind runs on across the border of a map.
  func step(_ cb: MTLCommandBuffer, time: Float, map id: Int32, player: SIMD2<Float>, bodies now: [SIMD2<Float>], quiet: Bool, cloud: Float) {
    var fresh = last < 0 || time < last || time - last > 1
    if let place, place != id {
      let moved = before - player  // a map border renames the tiles, a door is another place
      if simd_length(player - before) > 3 { anchor += SIMD2(moved.x.rounded(), moved.y.rounded()) }
      bodies = bodies.map { $0 - moved }
    } else if simd_length(player - before) > 6 { fresh = true }
    (place, before) = (id, player)
    let dt = fresh ? 0 : time - last, steps = fresh ? 0 : max(1, min(6, Int((dt * 120).rounded(.up))))
    last = time
    let n = Int32(Self.cells), at = player + anchor + SIMD2(0, -4)
    let old = base
    base = SIMD2(Int32((at.x / Self.cell).rounded(.down)) - n / 2, Int32((at.y / Self.cell).rounded(.down)) - n / 2)
    var u = Input()
    u.now = SIMD4(time, steps > 0 ? min(dt, 0.05) / Float(steps) : 0, Float(steps), quiet ? 1 : 0)
    u.base = SIMD4(base.x, base.y, old.x, old.y)
    u.cell = SIMD4(Self.cell, 0, fresh ? 1 : 0, 0)
    var next = [SIMD4<Float>](repeating: SIMD4(1e6, 1e6, 0, 0), count: 4)
    for i in 0..<min(4, now.count) {
      let v = dt > 0 && simd_length(now[i] - bodies[i]) < 1 ? (now[i] - bodies[i]) / dt : .zero
      next[i] = SIMD4(now[i].x + anchor.x, now[i].y + anchor.y, v.x, v.y)
    }
    bodies = (0..<4).map { $0 < now.count ? now[$0] : SIMD2(repeating: 1e6) }
    u.body = (next[0], next[1], next[2], next[3])
    air = Air(at: SIMD4(anchor.x, anchor.y, 1 / (Self.cell * Float(Self.cells)), 1), sky: SIMD4(time, quiet ? 1 : 0, cloud, 0))
    prepareClouds(player + anchor)
    guard let e = cb.makeComputeCommandEncoder() else { return }
    e.setComputePipelineState(state)
    e.setTexture(maps[turn], index: 0)
    turn = 1 - turn
    e.setTexture(maps[turn], index: 1)
    e.setBytes(&u, length: MemoryLayout<Input>.stride, index: 0)
    e.dispatchThreads(MTLSize(width: Self.cells, height: Self.cells, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
    e.endEncoding()
  }

  // The same field for the few things that are moved here: loose leaves, butterflies.
  static func lattice(_ i: Int, _ j: Int, _ k: Int) -> Float {
    var h = UInt32(truncatingIfNeeded: i) &* 73856093 ^ UInt32(truncatingIfNeeded: j) &* 19349663 ^ UInt32(truncatingIfNeeded: k) &* 83492791
    h ^= h >> 15; h = h &* 0x2c1b_3c6d; h ^= h >> 12; h = h &* 0x297a_2d39; h ^= h >> 15
    return Float(h >> 8) / 16777216
  }
  static func noise(_ x: Float, _ y: Float, _ k: Int) -> Float {
    let i = x.rounded(.down), j = y.rounded(.down)
    var u = x - i, v = y - j
    u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
    let a = Int(i), b = Int(j), low = lattice(a, b, k) * (1 - u) + lattice(a + 1, b, k) * u
    return low * (1 - v) + (lattice(a, b + 1, k) * (1 - u) + lattice(a + 1, b + 1, k) * u) * v
  }
  /// x: strength, y: sideways. p in the anchored plane.
  static func at(_ p: SIMD2<Float>, _ t: Float) -> SIMD2<Float> {
    func step(_ a: Float, _ b: Float, _ v: Float) -> Float { let q = min(1, max(0, (v - a) / (b - a))); return q * q * (3 - 2 * q) }
    let U: Float = 3.6, c = p.x * way.y - p.y * way.x, a = simd_dot(p, way) + 3.4 * (noise(c * 0.21, t * 0.05 + 3, 91) - 0.5)
    let s = a - U * t, k = Int((s / 18).rounded(.down))
    var g: Float = 0
    for n in k - 1...k + 1 {
      let w = 3 + 3 * lattice(n, 1, 92), q = s - (Float(n) + 0.5 + 0.5 * (lattice(n, 2, 92) - 0.5)) * 18
      let e = exp(-pow(q / ((q > 0 ? 0.30 : 0.80) * w), 2)), patch = 0.35 + 0.65 * step(0.25, 0.60, noise(c * 0.17 + Float(n) * 7.3, Float(n) * 3.1, 93))
      g = max(g, e * (0.50 + 0.60 * lattice(n, 3, 92)) * patch)
    }
    g *= 0.62 + 0.70 * noise((a - U * 0.94 * t) * 0.62, c * 1.05, 94)
    let calm = 0.05 + 0.22 * noise((a - 1.3 * t) * 0.33, c * 0.45 + t * 0.13, 95), side = noise((a - 2.2 * t) * 0.5, c * 0.6 + t * 0.21, 96) - 0.5
    return SIMD2(min(1, g + calm), side * (0.22 + 0.75 * g))
  }
}
