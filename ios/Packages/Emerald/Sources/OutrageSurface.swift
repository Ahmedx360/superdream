import Metal
import simd

/// The dragon of Outrage and what it does to the hall. Head and body have shaders of
/// their own (Outrage.metal). Sky, broken floor and simulated fire are those of
/// BlastBurn.metal, with this move's places and times put in.
/// Files: `moves/outrage/dragon.bin`, `moves/blast`.
final class OutrageSurface: TakeSurface {
  // As FuryScene in Outrage.metal.
  private struct Fury {
    var clip = matrix_identity_float4x4
    var eye = V4.zero, side = V4.zero, top = V4.zero, nose = V4.zero, skull = V4.zero
    var form = V4.zero
    var bite = (V4.zero, V4.zero, V4.zero)
    var hall = V4.zero, count = V4.zero
  }
  private struct Joint { var at = V4.zero, side = V4.zero }
  // As BlastScene and BlastSprite in BlastBurn.metal.
  private struct Scene {
    var clip = matrix_identity_float4x4
    var eye = V4.zero, fist = V4.zero, target = V4.zero, ahead = V4.zero, near = V4.zero
    var right = V4.zero, up = V4.zero, crack = V4.zero, floor = V4.zero, time = V4.zero
  }
  private struct Sprite { var at = V4.zero, axis = V4.zero, look = V4.zero, extra = V4.zero }
  private let body, tongues, head, bits, night, sky, ground, plate, sprite: MTLRenderPipelineState
  private let read, write: MTLDepthStencilState
  private let assets: TakeFire.Load

  init(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) throws {
    func pipe(_ v: String, _ f: String, blend: Bool) throws -> MTLRenderPipelineState {
      let p = MTLRenderPipelineDescriptor()
      p.vertexFunction = library.makeFunction(name: v)
      p.fragmentFunction = library.makeFunction(name: f)
      p.rasterSampleCount = samples
      p.depthAttachmentPixelFormat = .depth32Float
      let c = p.colorAttachments[0]!
      c.pixelFormat = .bgra8Unorm_srgb
      if blend {
        c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha
        c.sourceAlphaBlendFactor = .zero
        c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
      }
      return try device.makeRenderPipelineState(descriptor: p)
    }
    body = try pipe("furyBodyVertex", "furyBody", blend: false)
    tongues = try pipe("furyBodyVertex", "furyBody", blend: true)
    head = try pipe("furyHeadVertex", "furyHead", blend: false)
    bits = try pipe("furyBitVertex", "furyBit", blend: true)
    night = try pipe("furyNightVertex", "furyNight", blend: false)
    sky = try pipe("blastSkyVertex", "blastSky", blend: true)
    ground = try pipe("blastFloorVertex", "blastFloor", blend: true)
    plate = try pipe("blastPlateVertex", "blastPlate", blend: false)
    sprite = try pipe("blastSpriteVertex", "blastSprite", blend: true)
    let d = MTLDepthStencilDescriptor()
    d.depthCompareFunction = .lessEqual
    d.isDepthWriteEnabled = false
    read = device.makeDepthStencilState(descriptor: d)!
    d.isDepthWriteEnabled = true
    write = device.makeDepthStencilState(descriptor: d)!
    assets = TakeFire.Load(device, dragon: true)
  }

  func encode(_ e: MTLRenderCommandEncoder, _ c: Cue, _ k: Court, _ v: TakeView) {
    guard let load = assets.ready, let headMesh = load.head, !OutrageTake.cutIn(c) else { return }
    let h = c.hit, crash = OutrageTake.crash, p = h - crash, gone = OutrageTake.leave(c)
    let back = normalize(v.eye - v.look), right = normalize(cross(k.up, back)), top = cross(back, right)
    let mark = OutrageTake.mark(k)

    var u = Scene()
    let scale = min(1.15, k.gap / 4.1)
    u.clip = v.clip
    u.eye = V4(v.eye, c.t / 60)
    u.fist = V4(mark - k.forward * (3 * scale), scale)
    u.target = V4(mark, 0)
    u.ahead = V4(k.forward, 0)
    u.near = V4(k.near, 0)
    u.right = V4(right, 0)
    u.up = V4(top, 0)
    let heat = p > 0 ? 1.15 - 0.90 * smooth(p, 40, 170) : 0
    u.crack = V4(p > 0 ? 60 : 0, heat * (1 - 0.6 * gone), p > 0 ? smooth(p, 0, 2) : 0, 1 - gone)
    // The shock over the floor is the wave of the stage (OutrageTake.screen).
    u.floor = .zero
    // The plates know only the time since they were thrown.
    u.time = V4(p > 0 ? 40 : -300, min(104, max(0, p)), OutrageTake.dusk(c), 0)
    func scene() {
      e.setVertexBytes(&u, length: MemoryLayout<Scene>.stride, index: 0)
      e.setFragmentBytes(&u, length: MemoryLayout<Scene>.stride, index: 0)
    }
    e.setCullMode(.none)
    scene()
    for (i, b) in load.books.enumerated() { e.setFragmentTexture(b, index: i) }
    e.setDepthStencilState(read)
    e.setRenderPipelineState(sky)
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    var dark = smooth(h, -152, -130) * (1 - 0.45 * smooth(p, 60, 120)) * (1 - gone)
    if dark > 0 {
      e.setRenderPipelineState(night)
      e.setFragmentBytes(&dark, length: 4, index: 0)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      scene()
    }
    if p > 0 && gone < 1 {
      e.setDepthBias(-2, slopeScale: -2, clamp: 0)
      e.setRenderPipelineState(ground)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
      e.setDepthBias(0, slopeScale: 0, clamp: 0)
      e.setDepthStencilState(write)
      e.setRenderPipelineState(plate)
      e.setVertexBuffer(load.plates, offset: 0, index: 1)
      e.setVertexBuffer(load.cells, offset: 0, index: 2)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: load.shards)
    }

    // The dragon.
    let d = OutrageTake.dragon(OutrageTake.clock(h), k)
    var f = Fury()
    f.clip = v.clip
    f.eye = V4(v.eye, c.t / 60)
    var spine = [Joint]()
    if let d {
      spine = joints(d)
      f.side = V4(d.side, 0)
      f.top = V4(d.top, 0)
      f.nose = V4(d.nose, 0)
      f.skull = V4(d.skull, d.reach)
      f.form = V4(OutrageTake.gape(OutrageTake.clock(h)), 1 + 0.10 * sin(c.t * 0.9) * sin(c.t * 0.37), d.size, 1)
    }
    f.count = V4(Float(spine.count), smooth(p, 4, 40), 0, 0)
    f.hall = V4(k.along(0.5), smooth(h, -150, -120) * (1 - gone))
    let hits = OutrageTake.contacts(k).map { V4($0.at, h - $0.time - 1) }
    f.bite = (hits[0], V4(0, 0, 0, -1), hits[1])
    func fury() {
      e.setVertexBytes(&f, length: MemoryLayout<Fury>.stride, index: 0)
      e.setFragmentBytes(&f, length: MemoryLayout<Fury>.stride, index: 0)
    }
    if spine.isEmpty { spine = [Joint(), Joint()] }
    let corners = (spine.count - 1) * 20 * 6
    if d != nil {
      fury()
      e.setDepthStencilState(write)
      e.setVertexBytes(spine, length: MemoryLayout<Joint>.stride * spine.count, index: 1)
      e.setRenderPipelineState(body)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: corners)
      e.setRenderPipelineState(head)
      e.setVertexBuffer(headMesh.mesh, offset: 0, index: 1)
      e.drawIndexedPrimitives(type: .triangle, indexCount: headMesh.corners, indexType: .uint32, indexBuffer: headMesh.order, indexBufferOffset: 0)
      e.setDepthStencilState(read)
      e.setVertexBytes(spine, length: MemoryLayout<Joint>.stride * spine.count, index: 1)
      e.setRenderPipelineState(tongues)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: corners, instanceCount: 5, baseInstance: 1)
    }

    // Simulated fire: mane, pillars, what burns on the floor. Far ones first.
    e.setDepthStencilState(read)
    var list = [Sprite]()
    if let d { mane(&list, d, c, v) }
    // The first one is out of the way before its user rides past.
    if h < OutrageTake.ride {
      let first = h + 146 + 1.2 * max(0, h + 116)
      pillar(&list, k.user - k.forward * 0.2, first, 0.66, v, front: false)
      pillar(&list, k.user - k.forward * 0.2, first, 0.66, v, front: true)
    }
    pillar(&list, mark, p * 1.7, 0.72, v, front: false)
    pillar(&list, mark, p * 1.7, 0.72, v, front: true)
    blaze(&list, c, p, k, mark, gone, v.eye)
    let toEye = back
    list.sort { dot(V3($0.at.x, $0.at.y, $0.at.z), toEye) < dot(V3($1.at.x, $1.at.y, $1.at.z), toEye) }
    if !list.isEmpty {
      scene()
      e.setRenderPipelineState(sprite)
      for from in stride(from: 0, to: list.count, by: 60) {
        let part = Array(list[from..<min(list.count, from + 60)])
        e.setVertexBytes(part, length: MemoryLayout<Sprite>.stride * part.count, index: 1)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: part.count)
      }
    }
    fury()
    e.setVertexBytes(spine, length: MemoryLayout<Joint>.stride * spine.count, index: 1)
    e.setRenderPipelineState(bits)
    e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 720)
  }

  /// The body as a chain with frames that do not twist, from inside the head to the tail.
  private func joints(_ d: OutrageTake.Dragon) -> [Joint] {
    let n = 80
    var list = [Joint](), side = d.side, run: Float = 0, last = d.skull + d.nose * (0.10 * d.size)
    for i in 0..<n {
      let f = Float(i) / Float(n - 1), x = f * Float(d.line.count - 1)
      let j = min(d.line.count - 2, Int(x))
      var at = d.line[j] + (d.line[j + 1] - d.line[j]) * (x - Float(j))
      if i == 0 { at = last }
      run += distance(at, last)
      last = at
      let along = normalize(d.line[max(0, j - 2)] - d.line[min(d.line.count - 1, j + 3)] + V3(0, 0.0001, 0))
      side = normalize(side - along * dot(side, along) + V3(0.0001, 0, 0))
      // As wide as the neck where it leaves the skull, a little chest, then a long taper.
      let chest = 1 + 0.22 * Acting.arc(f, 0.03, 0.40)
      list.append(Joint(at: V4(at, 0.20 * d.size * chest * pow(1 - f, 0.62) + 0.01), side: V4(side, run)))
    }
    return list
  }

  /// Flames that stream off neck and back. None comes further forward than the horns.
  private func mane(_ list: inout [Sprite], _ d: OutrageTake.Dragon, _ c: Cue, _ v: TakeView) {
    let n = d.line.count
    func lick(_ root: V3, _ way: V3, _ size: Float, _ long: Float, _ seed: Int, _ heat: Float) {
      let frame = (c.t * 0.55 + Float(seed * 7)).truncatingRemainder(dividingBy: 23)
      list.append(Sprite(at: V4(root + way * (size * long * 0.5 - size * 0.30), size), axis: V4(way, long),
                         look: V4(2, frame, 1, heat), extra: V4(Float(seed & 1), 0, 0.12, 0)))
    }
    // The crown behind the horns.
    for i in 0..<9 {
      let a = Float(i) / 8 * 2.9 + 0.12, out = d.side * cos(a) + d.top * sin(a)
      let beat = 0.85 + 0.2 * sin(c.t * 0.21 + Float(i) * 1.9)
      lick(d.skull - d.nose * (0.16 * d.size) + out * (0.15 * d.size), normalize(out * 0.62 - d.nose), 0.46 * d.size * beat, 1.9, i, 0.10)
    }
    // Along the spine, smaller towards the tail.
    for i in 0..<20 {
      let f = 0.07 + 0.84 * Float(i) / 19, j = min(n - 4, Int(f * Float(n - 1)))
      let along = normalize(d.line[j] - d.line[j + 3] + V3(0, 0.0001, 0))
      let a = Float(i) * 2.4, side = normalize(cross(along, V3(0, 1, 0)) + V3(0.0001, 0, 0)), top = cross(side, along)
      let out = normalize(top * (0.75 + 0.25 * cos(a)) + side * (0.7 * sin(a)))
      let size = d.size * (0.52 * pow(1 - f, 0.45) + 0.05)
      lick(d.line[j] + out * (0.13 * d.size * pow(1 - f, 0.6)), normalize(out * 0.50 - along), size, 2.0, i + 9, 0.02 - 0.10 * f)
    }
  }

  /// The simulated column. `age` in frames of the display.
  private func pillar(_ list: inout [Sprite], _ at: V3, _ age: Float, _ scale: Float, _ v: TakeView, front: Bool) {
    let f = age < 20 ? age * 0.5 : 10 + (age - 20) * 0.42
    guard age > 0, f < 61 else { return }
    let steep = normalize(v.eye - at).y > 0.42
    let back = normalize(v.eye - v.look), toEye = normalize((v.eye - at) * V3(1, 0, 1))
    let axis = steep ? normalize(cross(back, normalize(cross(V3(0, 1, 0), back)))) : V3(0, 1, 0)
    let shape: Float = 277 / 192, wide = 7.74 * scale, foot: Float = (steep ? 2.4 : 0.525) * scale
    let mid = at + toEye * ((front ? 1.30 : -0.6) * scale) + axis * (wide * shape * 0.5 - foot)
    for part in 1...2 {
      list.append(Sprite(at: V4(mid, wide), axis: V4(axis, shape),
                         look: V4(steep ? 1 : 0, front ? max(0, f - 2) : f, front ? 0.7 * smooth(age, 8, 22) * (1 - smooth(age, 56, 74)) : 1,
                                  (front ? 0.06 : 0) - 0.46 * smooth(age, 46, 96)),
                         extra: V4(front ? 1 : 0, 0, front ? 0.44 : 0, Float(part))))
    }
  }

  /// Fire that stands on the floor, dust and smoke.
  private func blaze(_ list: inout [Sprite], _ c: Cue, _ p: Float, _ k: Court, _ mark: V3, _ gone: Float, _ eye: V3) {
    let h = c.hit
    func fire(_ at: V3, _ full: Float, _ seed: Int, _ heat: Float) {
      // None right in front of the lens.
      let size = full * smooth(distance(at, eye), 2.6, 4.2)
      guard size > 0.05 else { return }
      // A small eruption of its own every second: shoots up, tears, and starts again.
      let f = 7 + (c.t * 0.62 + Float(seed * 11)).truncatingRemainder(dividingBy: 40), low = smooth(f, 7, 13) * (1 - smooth(f, 38, 47))
      let wide = size * 2.3 * (0.35 + 0.65 * low), shape: Float = 277 / 192
      list.append(Sprite(at: V4(at + V3(0, wide * (shape * 0.5 - 0.068), 0), wide), axis: V4(0, 1, 0, shape),
                         look: V4(0, f, 1, heat - 0.40 * (1 - low)), extra: V4(Float(seed & 1), 0, 0, 0)))
    }
    func puff(_ at: V3, _ age: Float, _ size: Float, _ long: Float, _ seed: Int, _ hot: Float, _ cover: Float) {
      guard age > 0, age < long else { return }
      list.append(Sprite(at: V4(at + V3(0, size * 0.36, 0), size * 1.35), axis: V4(0, 1, 0, 0.62),
                         look: V4(3, min(23.9, 4 + age / long * 20), cover * smooth(age, 0, 5) * (1 - smooth(age, long * 0.55, long)), hot),
                         extra: V4(Float(seed & 1), 1, age / long, Float(seed))))
    }
    // It comes up round the user, licks at it, and stays behind while the dragon flies.
    let ring = smooth(h, -168, -148) * (1 - smooth(h, -92, -60))
    for i in 0..<7 where ring > 0 {
      let a = Float(i) * 0.898 + 0.2, r = 0.95 + 0.25 * sin(Float(i) * 2.1) + 0.5 * smooth(h, -148, -136)
      fire(k.user + k.near * (r * cos(a)) + k.forward * (r * sin(a)), (0.24 + 0.09 * sin(Float(i) * 3.3) + 0.24 * Acting.swell(h, -150, -138, -110)) * ring, i, 0.05)
    }
    for i in 0..<7 where h < OutrageTake.ride {
      let a = Float(i) * 0.898, r = 1.0 + 2.6 * Acting.thrown(h + 140, 30)
      puff(k.user + k.near * (r * cos(a)) + k.forward * (r * sin(a)), h + 140, 1.6, 40, i, 0.55, 0.75)
    }
    guard p > 0, gone < 1 else { return }
    for i in 0..<9 {
      let a = Float(i) * 0.698, r = 1.4 + 2.6 * Acting.thrown(p, 30)
      puff(mark + k.near * (r * cos(a)) + k.forward * (r * sin(a)), p, 2.1, 56, i + 13, 0.6 * (1 - smooth(p, 20, 50)), 0.85)
    }
    // Along the cracks. They get small and red, a few stay till the end.
    for i in 0..<7 {
      let a = Float(i) * 2.4, r = 1.9 + 1.5 * sqrt(Float(i) / 7), last = i % 3 == 0 ? Float(300) : 90 + Float(i) * 5
      let life = smooth(p, 6, 14) * (1 - smooth(p, last - 50, last)) * (1 - gone)
      fire(mark + k.near * (r * cos(a)) + k.forward * (r * sin(a)), (0.27 + 0.11 * sin(Float(i) * 3.3)) * life, i + 3, -0.16 * smooth(p, 50, 150))
    }
    // Slow smoke over the pit.
    for i in 0..<6 {
      let turn: Float = 70, age = p - 40 - Float(i) * 12
      guard age > 0 else { continue }
      let n = floor(age / turn), a = Float(i) * 2.4 + n * 1.3, r = 0.5 + 0.25 * Float(i)
      puff(mark + k.near * (r * cos(a)) + k.forward * (r * sin(a)) + V3(0, 0.3, 0), age - n * turn, 1.1, turn, i + 31, 0.25, 0.42 * (1 - gone))
    }
  }
}
