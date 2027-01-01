import Metal
import MetalKit
import simd

/// Draws what LegendScript asks for: into the picture of the world (surface), then the
/// air in front of it and the lens (finish).
final class LegendStage {
  private let device: MTLDevice, library: MTLLibrary, samples: Int
  private var bodies = [LegendMesh]()
  private var water, rock, skin, dome, crown, drop, rain, glow, air, settle, finish: MTLRenderPipelineState!
  private var solid, over, back: MTLDepthStencilState!
  private var sheet, smoke, copy, mist, calm: MTLTexture!
  private var stones, mesh: MTLBuffer!
  private var stoneCount = 0, meshCount = 0
  private var loading = false, ready = false
  private static let grid = SIMD2<UInt32>(224, 176)
  private(set) var state: LegendState?
  private var data = [L4]()

  init(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) { (self.device, self.library, self.samples) = (device, library, samples) }

  /// Takes about a quarter of a second once, on another thread. Until then the old scene stands in.
  func prepare(_ queue: MTLCommandQueue) {
    guard !loading else { return }
    loading = true
    DispatchQueue.global(qos: .userInitiated).async { [weak self, root = content] in
      guard let self else { return }
      let done = self.build(queue, root: root)
      DispatchQueue.main.async { self.ready = done }
    }
  }
  private func build(_ queue: MTLCommandQueue, root: URL) -> Bool {
    let packs = [405, 404, 406].compactMap { LegendMesh(device, species: $0, directory: root) }
    guard packs.count == 3 else { return false }
    func depth(_ compare: MTLCompareFunction, _ write: Bool) -> MTLDepthStencilState? {
      let d = MTLDepthStencilDescriptor()
      (d.depthCompareFunction, d.isDepthWriteEnabled) = (compare, write)
      return device.makeDepthStencilState(descriptor: d)
    }
    enum Mix { case none, over, add }
    func pipe(_ v: String, _ f: String, _ mix: Mix) -> MTLRenderPipelineState? {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = library.makeFunction(name: v)
      d.fragmentFunction = library.makeFunction(name: f)
      let c = d.colorAttachments[0]!
      c.pixelFormat = f == "legendAir" || f == "legendSettle" ? .rgba16Float : .bgra8Unorm_srgb
      if !["legendAir", "legendSettle", "legendFinish"].contains(f) {
        d.rasterSampleCount = samples
        d.depthAttachmentPixelFormat = .depth32Float
      }
      if mix != .none {
        // Alpha is the matte of the creatures. What lies in front of them takes from it.
        c.isBlendingEnabled = true
        (c.sourceRGBBlendFactor, c.destinationRGBBlendFactor) = (.one, mix == .add ? .one : .oneMinusSourceAlpha)
        (c.sourceAlphaBlendFactor, c.destinationAlphaBlendFactor) = (.zero, .oneMinusSourceAlpha)
      }
      do { return try device.makeRenderPipelineState(descriptor: d) } catch {
        NSLog("Legend %@ %@", f, error.localizedDescription)
        return nil
      }
    }
    func kernel(_ name: String) -> MTLComputePipelineState? {
      library.makeFunction(name: name).flatMap { try? device.makeComputePipelineState(function: $0) }
    }
    guard let solid = depth(.less, true), let over = depth(.less, false), let back = depth(.lessEqual, false),
      let water = pipe("legendSea", "legendWater", .over), let rock = pipe("legendRock", "legendStone", .none),
      let skin = pipe("legendBody", "legendSkin", .none), let dome = pipe("legendPane", "legendDome", .none),
      let crown = pipe("legendCrown", "legendCurtain", .over), let drop = pipe("legendDrop", "legendBead", .over),
      let rain = pipe("legendRain", "legendBead", .over), let glow = pipe("legendRibbon", "legendGlow", .add),
      let air = pipe("legendPane", "legendAir", .none), let finish = pipe("legendPane", "legendFinish", .none),
      let settle = pipe("legendPane", "legendSettle", .none),
      let paint = kernel("legendSheet"), let puff = kernel("legendSmoke")
    else { return false }
    let flat = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 512, height: 512, mipmapped: true)
    (flat.usage, flat.storageMode) = ([.shaderRead, .shaderWrite], .private)
    let deep = MTLTextureDescriptor()
    (deep.textureType, deep.pixelFormat, deep.width, deep.height, deep.depth) = (.type3D, .rgba8Unorm, 96, 96, 96)
    (deep.usage, deep.storageMode) = ([.shaderRead, .shaderWrite], .private)
    guard let sheet = device.makeTexture(descriptor: flat), let smoke = device.makeTexture(descriptor: deep),
      let cb = queue.makeCommandBuffer(), let e = cb.makeComputeCommandEncoder() else { return false }
    e.setComputePipelineState(paint)
    e.setTexture(sheet, index: 0)
    e.dispatchThreads(MTLSize(width: 512, height: 512, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
    e.setComputePipelineState(puff)
    e.setTexture(smoke, index: 0)
    e.dispatchThreads(MTLSize(width: 96, height: 96, depth: 96), threadsPerThreadgroup: MTLSize(width: 4, height: 4, depth: 4))
    e.endEncoding()
    let mip = cb.makeBlitCommandEncoder()!
    mip.generateMipmaps(for: sheet)
    mip.endEncoding()
    cb.commit()

    let (w, h) = (Self.grid.x, Self.grid.y)
    var index = [UInt32]()
    index.reserveCapacity(Int(w * h * 6))
    for y in 0..<h { for x in 0..<w {
      let a = y * (w + 1) + x, b = a + w + 1
      index += [a, b, a + 1, a + 1, b, b + 1]
    } }
    let shelf = Self.shelf()
    guard let mesh = device.makeBuffer(bytes: index, length: index.count * 4),
      let stones = device.makeBuffer(bytes: shelf, length: shelf.count * 4) else { return false }
    (self.solid, self.over, self.back, self.water, self.rock, self.skin) = (solid, over, back, water, rock, skin)
    (self.dome, self.crown, self.drop, self.rain, self.glow, self.air, self.finish) = (dome, crown, drop, rain, glow, air, finish)
    self.settle = settle
    (self.sheet, self.smoke, self.mesh, self.stones, bodies) = (sheet, smoke, mesh, stones, packs)
    (meshCount, stoneCount) = (index.count, shelf.count / 12)
    return true
  }

  /// Columns of basalt, the way it breaks when it cools: flat under the feet, torn at the rim.
  private static func shelf() -> [Float] {
    var out = [Float](), seed: UInt32 = 90210
    func roll() -> Float {
      seed = seed &* 1_664_525 &+ 1_013_904_223
      return Float(seed >> 16) / 65536
    }
    func corner(_ x: Float, _ z: Float) -> V2 {
      V2(x + 0.17 * sin(x * 5.1 + z * 7.3), z + 0.17 * sin(z * 6.7 - x * 4.9))
    }
    let R: Float = 0.56, step = R * sqrt(3 as Float)
    for row in -8...8 { for column in -8...8 {
      let x = step * (Float(column) + (row & 1 == 0 ? 0 : 0.5)), z = R * 1.5 * Float(row)
      let r = length(V2(x, z * 1.08)), angle = atan2(z, x)
      let edge: Float = 4.1 + 0.6 * sin(angle * 3 + 1) + 0.4 * sin(angle * 5)
      guard r < edge + 0.35 * roll() else { _ = roll(); continue }
      let rim = smooth(r, 2.5, edge), id = roll()
      var top: Float = 1.42 - 0.10 * roll() * min(1, r / 1.6)
      // Broken down towards the sea in front, thrown up behind.
      top += rim * (roll() * 1.0 - 0.95 + 1.5 * max(0, -sin(angle)) * roll())
      if rim > 0.35 && id > 0.86 && z < 1 { top += 1.1 * roll() + 0.4 }
      let middle = L3(x, top, z), tilt = V2(roll() - 0.5, roll() - 0.5) * (0.10 + 0.5 * rim), delay = min(1, r / 5) * 0.75 + 0.25 * roll()
      let burn = roll()
      let shrink: Float = 0.93 - 0.05 * roll()
      var cap = [L3]()
      for j in 0..<6 {
        let a = (Float(j) + 0.5) * .pi / 3
        let q = (corner(x + R * cos(a), z + R * sin(a)) - V2(x, z)) * shrink
        cap.append(L3(x + q.x, top + dot(q, tilt), z + q.y))
      }
      func put(_ p: L3, _ n: L3, _ heat: Float) { out += [p.x, p.y, p.z, heat, n.x, n.y, n.z, id, middle.x, middle.y, middle.z, delay] }
      func face(_ a: L3, _ b: L3, _ c: L3, _ d: L3, _ n: L3, _ low: Float, _ high: Float) {
        put(a, n, low); put(b, n, low); put(c, n, high); put(a, n, low); put(c, n, high); put(d, n, high)
      }
      let up = normalize(L3(-tilt.x, 1, -tilt.y))
      let inner = cap.map { middle + ($0 - middle) * 0.86 + L3(0, 0.045, 0) }
      for j in 0..<6 {
        let a = cap[j], b = cap[(j + 1) % 6], n = normalize(cross(b - a, L3(0, 1, 0))) * (dot(cross(b - a, L3(0, 1, 0)), (a + b) / 2 - middle) > 0 ? 1 : -1)
        put(middle + L3(0, 0.045, 0), up, 0); put(inner[(j + 1) % 6], up, 0); put(inner[j], up, 0)
        face(a, b, inner[(j + 1) % 6], inner[j], normalize(up + n * 0.9), 0.10, 0)
        // Three courses down: dark lip, a glowing belt, and the foot in the water.
        let hot: Float = 0.35 + 0.65 * burn, d1: Float = 0.32 + 0.3 * id, d2 = d1 + 0.55
        func at(_ p: L3, _ d: Float) -> L3 { L3(p.x, p.y - d, p.z) }
        face(at(a, d1), at(b, d1), b, a, n, 0.32 * hot, 0.02)
        face(at(a, d2), at(b, d2), at(b, d1), at(a, d1), n, 0.95 * hot, 0.32 * hot)
        face(at(a, 3.6), at(b, 3.6), at(b, d2), at(a, d2), n, 0.9, 0.95 * hot)
      }
    } }
    return out
  }

  // MARK: A frame

  var playing: Bool { state != nil }
  func rest() { state = nil }

  /// Sets the scene for this frame. True if it takes the place of the old one.
  func update(_ scene: Caldera, aspect: Float, quiet: Bool, blocked: Bool) -> Bool {
    state = nil
    guard ready, scene.active, !blocked else { return false }
    var frame = LegendScript(tick: scene.tick, second: scene.arrival, aspect: aspect, quiet: quiet).state()
    // Let the pressure ring clear the lens once. As the camera turns to follow
    // the dive, its fixed origin would sweep the rim back across the picture.
    if scene.arrival, (1556..<1614).contains(scene.tick), !frame.air.isEmpty {
      let fade = smooth(Float(scene.tick), 1556, 1565)
      if fade == 1 { frame.air.removeAll() }
      else { frame.air[0].2 *= 1 - fade }
    }
    state = frame
    return true
  }

  func camera(_ scene: Caldera, clip: inout simd_float4x4, eye: inout L4, aspect: Float) {
    guard let s = state, LegendScript.covers(scene.tick, second: scene.arrival) else { return }
    var l = s.lens
    let t = s.seconds
    let home = s.home
    if home > 0 {
      // Back to where the player stands.
      let rows = clip.transpose, w = -rows.columns.3, up = rows.columns.1
      let from = L3(eye.x, eye.y, eye.z), axis = L3(w.x, w.y, w.z)
      let far = length(l.look - l.eye), look = from - axis * far
      l.eye = l.eye + (from - l.eye) * home
      l.look = l.look + (look - l.look) * home
      let angle = 2 * atan(1 / length(L3(up.x, up.y, up.z))) * 180 / .pi
      l.fov += (angle - l.fov) * home
      l.wide += (1 - l.wide) * home
      l.shake *= 1 - home
    }
    let jolt = L3(sin(t * 61) + 0.6 * sin(t * 97 + 1), sin(t * 71 + 2) + 0.6 * sin(t * 113), 0) * l.shake
    let z = normalize(l.eye - l.look), level = normalize(cross(L3(0, 1, 0), z)), top = cross(z, level)
    let (c, n) = (cos(l.roll + 0.03 * jolt.x), sin(l.roll + 0.03 * jolt.x))
    let x = level * c + top * n, y = top * c - level * n
    let e = l.eye + x * jolt.x * 0.35 + y * jolt.y * 0.35
    var zoom = 1 / tan(l.fov * .pi / 360)
    if aspect < 1.3 { zoom *= max(1 / l.wide, aspect / 1.3 + (1 - aspect / 1.3) * home) }
    let projection = simd_float4x4(rows: [L4(zoom / aspect, 0, 0, 0), L4(0, zoom, 0, 0), L4(0, 0, -1.002, -0.1), L4(0, 0, -1, 0)])
    let view = simd_float4x4(rows: [L4(x, -dot(x, e)), L4(y, -dot(y, e)), L4(z, -dot(z, e)), L4(0, 0, 0, 1)])
    clip = projection * view
    eye = L4(e, eye.w)
  }

  private func pack(_ s: LegendState, _ clip: simd_float4x4, _ eye: L4, _ size: V2) {
    let back = clip.inverse
    func seen(_ p: L3) -> (V2, Float) {
      let q = clip * L4(p, 1)
      return (V2(0.5 + 0.5 * q.x / q.w, 0.5 - 0.5 * q.y / q.w), q.w)
    }
    data.removeAll(keepingCapacity: true)
    for m in [clip, back] { for k in 0..<4 { data.append(m[k]) } }
    data += [L4(eye.x, eye.y, eye.z, s.seconds), L4(size.x, size.y, 1 / size.x, 1 / size.y), L4(s.waves, s.calm, s.level, s.dawn), LegendLagoon.basin]
    for i in 0..<4 { data.append(i < s.rings.count ? s.rings[i] : .zero) }
    data += [s.hole, L4(s.ceiling, s.roof, s.cover, s.above), s.bolt, L4(LegendLagoon.land + L3(0, 0.9, 0), s.heat * s.rock), L4(s.flash, s.rain, s.mist, s.wind), s.sun]
    data.append(s.land == nil || s.rock < 0.1 ? .zero : L4(LegendLagoon.land, 3.9 * min(1, s.rock * 1.4)))
    if let d = s.deep, d.at.y > -1.2, d.at.y < 2.6 { data.append(L4(d.at, 1.9)) } else { data.append(.zero) }
    data.append(L4(s.sea, s.whirl, 0, 0))
    for i in 0..<4 { data.append(i < s.steam.count ? s.steam[i] : .zero) }
    data += LegendSwell.waves
    for i in 0..<2 {
      guard i < s.air.count, case let (p, w) = seen(s.air[i].0), w > 0 else { data.append(.zero); continue }
      data.append(L4(p.x, p.y, s.air[i].1, s.air[i].2))
    }
    var from = V2(0.5, 0.5)
    if let p = s.from { let q = seen(p); if q.1 > 0 { from = q.0 } }
    data += [L4(s.lines, s.ink, s.blur, s.vignette), L4(from.x, from.y, s.seconds, size.x / size.y), s.cover2, s.grade]
  }

  func surface(_ e: MTLRenderCommandEncoder, clip: simd_float4x4, eye: L4, size: V2) {
    guard let s = state else { return }
    pack(s, clip, eye, size)
    let bytes = data.count * 16
    e.setCullMode(.none)
    e.setVertexBytes(data, length: bytes, index: 2)
    e.setFragmentBytes(data, length: bytes, index: 2)
    e.setFragmentBytes(data, length: bytes, index: 0)
    e.setFragmentTexture(sheet, index: 1)
    e.setDepthStencilState(solid)
    let low = s.above == 0
    if low, s.rock > 0.01 {
      e.setRenderPipelineState(rock)
      var rise = L4(LegendLagoon.land, s.rock)
      e.setVertexBuffer(stones, offset: 0, index: 0)
      e.setVertexBytes(&rise, length: 16, index: 3)
      e.setFragmentBytes(&rise, length: 16, index: 3)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: stoneCount)
    }
    e.setRenderPipelineState(skin)
    func actor(_ i: Int, _ place: simd_float4x4, _ glow: Float, _ bones: [simd_float4x4]) {
      let m = bodies[i]
      var body = (place, L4(Float(i), glow, 0, 0))
      e.setVertexBytes(&body, length: 80, index: 3)
      e.setFragmentBytes(&body, length: 80, index: 3)
      bones.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 4) }
      for p in m.parts {
        e.setVertexBuffer(m.buffer, offset: p.vertex, index: 0)
        e.setVertexBuffer(m.buffer, offset: p.skin, index: 1)
        e.setFragmentTexture(p.map, index: 0)
        e.drawIndexedPrimitives(type: .triangle, indexCount: p.count, indexType: .uint32, indexBuffer: m.buffer, indexBufferOffset: p.start)
      }
    }
    if low, let p = s.land { actor(0, p.matrix, s.glow, s.titan.pose(bodies[0].joints)) }
    if low, let p = s.deep { actor(1, p.matrix, s.blaze, KyogreRig.scene(bodies[1].joints, s.swim)) }
    if let p = s.sky {
      let pose = p.pose(bodies[2].joints)
      actor(2, pose.place, s.gold, pose.bones)
    }
    if low {
      e.setRenderPipelineState(water)
      e.setVertexBytes(data, length: bytes, index: 0)
      var grid = Self.grid
      e.setVertexBytes(&grid, length: 8, index: 1)
      e.setFragmentBytes(data, length: bytes, index: 0)
      e.setFragmentTexture(sheet, index: 0)
      e.drawIndexedPrimitives(type: .triangle, indexCount: meshCount, indexType: .uint32, indexBuffer: mesh, indexBufferOffset: 0)
    }
    e.setDepthStencilState(back)
    e.setRenderPipelineState(dome)
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    e.setDepthStencilState(over)
    let ribbons = forks(s, L3(eye.x, eye.y, eye.z))
    if !ribbons.isEmpty, let b = device.makeBuffer(bytes: ribbons, length: ribbons.count * 4) {
      e.setRenderPipelineState(glow)
      e.setVertexBuffer(b, offset: 0, index: 0)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: ribbons.count / 8)
    }
    guard low else { return }
    e.setDepthStencilState(solid)
    e.setRenderPipelineState(crown)
    for var c in s.crowns {
      e.setVertexBytes(&c, length: 48, index: 3)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 120 * 10 * 6)
    }
    e.setDepthStencilState(over)
    if !s.bursts.isEmpty {
      e.setRenderPipelineState(drop)
      let list = Array(s.bursts.prefix(24))
      list.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 3) }
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 110 * list.count)
    }
    if s.rain > 0.02 {
      e.setRenderPipelineState(rain)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: Int(1000 * s.rain))
    }
  }

  private func forks(_ s: LegendState, _ eye: L3) -> [Float] {
    var out = [Float]()
    func hash(_ n: Float) -> Float { let x = sin(n * 127.1 + 3.7) * 43758.5; return x - floor(x) }
    func strip(_ p: [L3], _ width: Float, _ power: Float) {
      let n = p.count - 1
      func side(_ i: Int) -> L3 {
        let d = p[min(n, i + 1)] - p[max(0, i - 1)]
        return normalize(cross(d, eye - p[i])) * width * (1 - 0.6 * Float(i) / Float(n)) * (0.4 + 0.03 * length(eye - p[i]))
      }
      for i in 0..<n {
        let (a, b, u, v) = (p[i], p[i + 1], side(i), side(i + 1))
        for (q, k) in [(a - u, Float(-1)), (a + u, 1), (b + v, 1), (a - u, -1), (b + v, 1), (b - v, -1)] {
          out += [q.x, q.y, q.z, k, 0.35, 0.60, 1.4, power]
        }
      }
    }
    func path(_ a: L3, _ b: L3, _ n: Int, _ seed: Float, _ wild: Float) -> [L3] {
      (0...n).map { i in
        let u = Float(i) / Float(n), k = i == n ? 0 : wild * length(b - a) / Float(n)
        return a + (b - a) * u + L3(hash(seed + Float(i)) - 0.5, 0.5 * (hash(seed + Float(i) * 3) - 0.5), hash(seed + Float(i) * 7) - 0.5) * 2 * k
      }
    }
    for f in s.forks {
      let trunk = path(f.0, f.1, 17, f.3, 0.75)
      strip(trunk, 0.36, f.2)
      for j in 0..<5 {
        let i = 3 + j * 3, way = L3(hash(f.3 + Float(j) * 11) - 0.5, -0.45, hash(f.3 + Float(j) * 5) - 0.5)
        strip(path(trunk[i], trunk[i] + way * (6 - 0.7 * Float(j)), 7, f.3 + Float(j) * 19, 0.7), 0.17, f.2 * 0.8)
      }
    }
    return out
  }

  /// The air and the lens. `picture` holds the finished picture afterwards.
  func finish(_ cb: MTLCommandBuffer, picture: MTLTexture, depth: MTLTexture) {
    guard state != nil else { return }
    let (w, h) = (picture.width, picture.height)
    if copy?.width != w || copy?.height != h {
      let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: picture.pixelFormat, width: w, height: h, mipmapped: true)
      (d.usage, d.storageMode) = ([.shaderRead, .renderTarget], .private)
      copy = device.makeTexture(descriptor: d)
      let m = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: (w + 3) / 4, height: (h + 3) / 4, mipmapped: false)
      (m.usage, m.storageMode) = ([.shaderRead, .renderTarget], .private)
      mist = device.makeTexture(descriptor: m)
      calm = device.makeTexture(descriptor: m)
    }
    guard let copy, let mist, let calm, let blit = cb.makeBlitCommandEncoder() else { return }
    blit.copy(from: picture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: w, height: h, depth: 1),
              to: copy, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
    blit.generateMipmaps(for: copy)
    blit.endEncoding()
    func pane(_ target: MTLTexture, _ state: MTLRenderPipelineState, _ maps: [MTLTexture]) {
      let pass = MTLRenderPassDescriptor()
      pass.colorAttachments[0].texture = target
      pass.colorAttachments[0].loadAction = .dontCare
      pass.colorAttachments[0].storeAction = .store
      let e = cb.makeRenderCommandEncoder(descriptor: pass)!
      e.setRenderPipelineState(state)
      e.setFragmentBytes(data, length: data.count * 16, index: 0)
      for (i, m) in maps.enumerated() { e.setFragmentTexture(m, index: i) }
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      e.endEncoding()
    }
    pane(mist, air, [depth, smoke, sheet])
    pane(calm, settle, [mist, depth])
    pane(picture, finish, [copy, calm, depth])
  }
}
