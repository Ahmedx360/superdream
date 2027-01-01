import Metal
import simd

/// Floor, fire and flying stone of Blast Burn. Fire and steam were simulated once
/// (sim/ in the move's notes) and are kept as heat, cover, light and soot; the
/// colours are chosen in the shader. Files are in the content folder `moves/blast`.
final class BlastBurnSurface: TakeSurface {
  // As in BlastBurn.metal.
  private struct Scene {
    var clip = matrix_identity_float4x4
    var eye = V4.zero                // w seconds
    var fist = V4.zero               // w scale of the lane
    var target = V4.zero             // w height of the column's foot
    var ahead = V4.zero, near = V4.zero
    var right = V4.zero, up = V4.zero  // of the picture
    var crack = V4.zero              // front, heat, pit, fade
    var floor = V4.zero              // melted radius, frost, shock radius, shock strength
    var time = V4.zero               // hit, clock, end, hush
  }
  private struct Sprite {
    var at = V4.zero                 // world, size
    var axis = V4.zero               // up of the sprite, its length over its width
    var look = V4.zero               // sheet, frame, cover, heat
    var extra = V4.zero              // mirror, colour (0 fire, 1 steam), cut, seed
  }
  private let ground, plate, sprite, ember, sky: MTLRenderPipelineState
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
    ground = try pipe("blastFloorVertex", "blastFloor", blend: true)
    plate = try pipe("blastPlateVertex", "blastPlate", blend: false)
    sprite = try pipe("blastSpriteVertex", "blastSprite", blend: true)
    ember = try pipe("blastEmberVertex", "blastEmber", blend: true)
    sky = try pipe("blastSkyVertex", "blastSky", blend: true)
    let d = MTLDepthStencilDescriptor()
    d.depthCompareFunction = .lessEqual
    d.isDepthWriteEnabled = false
    read = device.makeDepthStencilState(descriptor: d)!
    d.isDepthWriteEnabled = true
    write = device.makeDepthStencilState(descriptor: d)!
    assets = TakeFire.Load(device, dragon: false)
  }

  func encode(_ e: MTLRenderCommandEncoder, _ c: Cue, _ k: Court, _ v: TakeView) {
    guard let load = assets.ready else { return }
    let h = c.hit, p = BlastBurnTake.clock(c), solo = c.cutIn && h >= BlastBurnTake.lit && h < BlastBurnTake.solo
    let slam = BlastBurnTake.slam, s = BlastBurnTake.fist(k)
    let gone = c.after(2, 24)
    var u = Scene()
    let back = normalize(v.eye - v.look), right = normalize(cross(k.up, back))
    u.clip = v.clip
    u.eye = V4(v.eye, c.t / 60)
    u.fist = V4(s, BlastBurnTake.scale(k))
    u.target = V4(k.target, 0)
    u.ahead = V4(k.forward, 0)
    u.near = V4(k.near, 0)
    u.right = V4(right, 0)
    u.up = V4(cross(back, right), 0)
    let ran = max(0, h - slam)
    // Fast out of the fist, slower as it spreads.
    let front = 27 * (1 - exp(-ran / 13)) * (ran > 0 ? 1 : 0)
    let hush = smooth(h, -14, -4) * (c.landed ? 0 : 1)
    let hot = (0.80 + 0.35 * exp(-ran / 8) + 0.85 * smooth(h, -22, -1)) * (1 - smooth(p, 0, 1)) + smooth(p, 0, 1) * (1.15 - 0.95 * smooth(p, 60, 175))
    u.crack = V4(front, hot * (1 - 0.6 * gone), c.landed ? smooth(p, 0, 2) : 0, 1 - gone)
    let melt = 7.5 * Acting.thrown(h - BlastBurnTake.solo + 4, 34)
    let ring = c.landed ? p : ran
    u.floor = V4(melt, h < BlastBurnTake.lit ? 0 : 1 - smooth(h, BlastBurnTake.jump, slam), 0.4 + 6.5 * Acting.thrown(ring, 26),
                 ran > 0 && ring < 26 ? pow(1 - ring / 26, 1.5) : 0)
    u.time = V4(h, p, BlastBurnTake.heat(c), hush)
    let size = MemoryLayout<Scene>.stride
    e.setCullMode(.none)
    e.setVertexBytes(&u, length: size, index: 0)
    e.setFragmentBytes(&u, length: size, index: 0)
    for (i, b) in load.books.enumerated() { e.setFragmentTexture(b, index: i) }

    if !solo {
      e.setDepthStencilState(read)
      e.setRenderPipelineState(sky)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      e.setDepthBias(-2, slopeScale: -2, clamp: 0)
      e.setRenderPipelineState(ground)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
      e.setDepthBias(0, slopeScale: 0, clamp: 0)
      if ran > 0 {
        e.setDepthStencilState(write)
        e.setRenderPipelineState(plate)
        e.setVertexBuffer(load.plates, offset: 0, index: 1)
        e.setVertexBuffer(load.cells, offset: 0, index: 2)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: load.shards)
      }
    }
    e.setDepthStencilState(read)
    var list = [Sprite]()
    if c.landed { column(&list, p, k, v, load, front: false) }
    steam(&list, c, p, k, s)
    wrists(&list, c, k, v)
    if c.landed { column(&list, p, k, v, load, front: true) }
    if !list.isEmpty {
      e.setRenderPipelineState(sprite)
      e.setVertexBytes(list, length: MemoryLayout<Sprite>.stride * min(40, list.count), index: 1)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: min(40, list.count))
    }
    if !solo && h > BlastBurnTake.jump - 28 && gone < 1 {
      e.setRenderPipelineState(ember)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 260)
    }
  }

  private func column(_ list: inout [Sprite], _ p: Float, _ k: Court, _ v: TakeView, _ load: TakeFire, front: Bool) {
    let steep = normalize(v.eye - k.target).y > 0.42
    let book = load.books[steep ? 1 : 0]
    // Up at the speed it was simulated, then slower, or it would look small.
    let f = p < 20 ? p * 0.5 : 10 + (p - 20) * 0.36
    guard f < Float(book.arrayLength) - 2 else { return }
    let toEye = normalize((v.eye - k.target) * V3(1, 0, 1))
    let axis = steep ? normalize(cross(normalize(v.eye - v.look), normalize(cross(k.up, normalize(v.eye - v.look))))) : k.up
    // The picture is `wide` tiles across, and the floor's centre lies `foot` tiles above its lower edge.
    let shape = Float(book.height) / Float(book.width), wide: Float = 5.16 * 1.5
    let foot: Float = steep ? 1.6 * 1.5 : 0.35 * 1.5
    let at = k.target + toEye * (front ? 1.35 : -0.6) + axis * (wide * shape * 0.5 - foot)
    // In two parts at the floor line: the upper one stands behind the target, the lower one lies on the floor.
    for part in 1...2 { list.append(Sprite(at: V4(at, wide), axis: V4(axis, shape),
                       look: V4(steep ? 1 : 0, front ? max(0, f - 2) : f, front ? 0.72 * smooth(p, 10, 26) * (1 - smooth(p, 70, 88)) : 1,
                               // It dies by cooling: the hot shapes shrink, nothing is cut off.
                               (front ? 0.06 : 0) - 0.42 * smooth(p, 66, 116)),
                       extra: V4(front ? 1 : 0, 0, front ? 0.44 : 0, Float(part)))) }
  }

  /// Steam where fire meets ice, dust where stone lands.
  private func steam(_ list: inout [Sprite], _ c: Cue, _ p: Float, _ k: Court, _ s: V3) {
    func puff(_ at: V3, _ age: Float, _ size: Float, _ long: Float, _ seed: Int, _ hot: Float, _ cover: Float) {
      guard age > 0, age < long else { return }
      // Low and wide: sheets that tear, not balls.
      list.append(Sprite(at: V4(at + V3(0, size * 0.36, 0), size * 1.35), axis: V4(0, 1, 0, 0.62),
                         look: V4(3, min(23.9, 4 + age / long * 20), cover * smooth(age, 0, 5) * (1 - smooth(age, long * 0.55, long)), hot),
                         extra: V4(Float(seed & 1), 1, age / long, Float(seed))))
    }
    let h = c.hit
    // Behind the melting edge.
    for i in 0..<7 {
      let a = Float(i) * 0.9 + 0.4, r = 1.3 + 0.55 * Float(i % 4)
      puff(k.from(.user, V3(-abs(sin(a)) * r - 0.4, 0, cos(a) * r + 1.2)), h - BlastBurnTake.solo - 2 - r * 2.2, 0.9 + 0.2 * Float(i % 3), 40, i, 0.1, 0.55)
    }
    // Round the fist.
    for i in 0..<6 {
      let a = Float(i) * 1.047 + 0.3, age = h - BlastBurnTake.slam
      let r = 0.7 + 1.5 * Acting.thrown(age, 22)
      puff(s + k.near * (sin(a) * r) + k.forward * (cos(a) * r), age, 1.25, 34, i + 7, 0.5, 0.8)
    }
    guard c.landed else { return }
    for i in 0..<9 {
      let a = Float(i) * 0.698 + 0.1, r = 1.7 + 2.2 * Acting.thrown(p, 30)
      puff(k.target + k.near * (sin(a) * r) + k.forward * (cos(a) * r), p - 1, 2.1, 52, i + 13, 0.65 * (1 - smooth(p, 20, 50)), 0.85)
    }
    // The fall.
    for i in 0..<7 {
      let a = Float(i) * 0.898, age = p - BlastBurnTake.crash, r = 0.9 + 1.2 * Acting.thrown(age, 24)
      puff(k.target + k.near * (sin(a) * r) + k.forward * (cos(a) * r + 0.5), age, 1.3, 44, i + 22, 0.12, 0.8)
    }
    // Off its wet fur.
    for i in 0..<4 {
      let turn: Float = 50, age = p - 112 - Float(i) * 13
      guard age > 0 else { continue }
      let n = floor(age / turn), x = 0.45 * sin(Float(i) * 2.1 + n)
      puff(k.target + k.near * (0.25 * x) + k.forward * (0.55 + x) + V3(0, 0.75, 0), age - n * turn, 0.8, turn, i + 41, 0.1, 0.45 * (1 - c.after(0, 20)))
    }
    // Lava going out under melted ice.
    for i in 0..<8 {
      let turn = 46 + Float(i % 3) * 9, start = 96 + Float(i) * 6, age = p - start
      guard age > 0 else { continue }
      let n = floor(age / turn), a = Float(i) * 2.4 + n * 1.3, r = 0.6 + 0.28 * Float((i * 5 + Int(n)) % 8)
      puff(k.target + k.near * (sin(a) * r) + k.forward * (cos(a) * r), age - n * turn, 0.85 + 0.12 * Float(i % 4), turn, i + 31, 0.05,
           0.55 * (1 - c.after(0, 20)))
    }
  }

  /// The flames of the wrists. In the leap and the dive they are drawn out into tails.
  private func wrists(_ list: inout [Sprite], _ c: Cue, _ k: Court, _ v: TakeView) {
    guard k.userSpecies == 282, v.userBones.count == 53 else { return }
    let h = c.hit, p = BlastBurnTake.clock(c)
    let tilt = simd_quatf(angle: v.user.tilt, axis: V3(1, 0, 0)), yaw = simd_quatf(angle: v.user.yaw, axis: V3(0, 1, 0))
    func world(_ j: Int, _ q: V3) -> V3 {
      let b = v.userBones[j] * V4(q, 1)
      return V3(v.user.position.x, v.user.lift, v.user.position.y) + yaw.act(tilt.act(V3(b.x, b.y, b.z) * v.user.scale))
    }
    let light = smooth(h, -226, -218), burst = Acting.swell(h, -197, -189, -160)
    let smoke = smooth(p, BlastBurnTake.rise - 10, BlastBurnTake.rise + 20) * (1 - c.after(0, 16))
    let vy = BlastBurnTake.height(h) - BlastBurnTake.height(h - 2)
    let run = min(1, abs(vy) * 1.6)
    // One great tail behind the whole body, from the leap to the floor.
    let comet = smooth(h, BlastBurnTake.jump, BlastBurnTake.jump + 5) * (1 - smooth(h, BlastBurnTake.slam, BlastBurnTake.slam + 7))
    if comet > 0.02 {
      let speed = V3(0, vy, 0) + k.forward * (0.05 * sin(Float.pi * smooth(h, BlastBurnTake.jump, BlastBurnTake.slam)))
      let way = normalize(speed * -1 + V3(0, 0.05, 0) * (vy > 0 ? 0 : 1) + V3(0, 0.0001, 0))
      let down = smooth(h, BlastBurnTake.slam - 18, BlastBurnTake.slam - 10)
      let chest = V3(v.user.position.x, v.user.lift + 1.15 + 1.25 * down, v.user.position.y), away = normalize(chest - v.eye)
      let fast = min(1, abs(vy) * 1.8), size = (2.1 + 0.8 * fast) * comet
      for i in 0..<2 {
        let long: Float = 1.5 + 0.9 * fast - 0.35 * Float(i)
        list.append(Sprite(at: V4(chest + away * (0.5 + 0.15 * Float(i)) + way * (size * long * 0.5 - size * 0.42), size), axis: V4(way, long),
                           look: V4(2, (c.t * 0.5 + 7 + 9 * Float(i)).truncatingRemainder(dividingBy: 24), 1, 0.10), extra: V4(Float(i), 0, 0.12, 0)))
      }
    }
    // What the fist throws up.
    let hit = h - BlastBurnTake.slam
    if hit > 0 && hit < 26 {
      let s = BlastBurnTake.fist(k)
      for i in 0..<5 {
        let a = Float(i) * 1.257 + 0.5, out = k.near * sin(a) + k.forward * cos(a)
        let axis = normalize(k.up + out * 0.9), size = (0.55 + 0.75 * Acting.thrown(hit, 12)) * (1 - smooth(hit, 12, 26))
        list.append(Sprite(at: V4(s + out * (0.15 + 0.5 * Acting.thrown(hit, 18)) + axis * (size * 0.55), size), axis: V4(axis, 1.6),
                           look: V4(2, (hit * 0.6 + 6 + Float(i * 5)).truncatingRemainder(dividingBy: 24), 1, 0.16 - 0.3 * smooth(hit, 8, 24)),
                           extra: V4(Float(i & 1), 0, 0.12, 0)))
      }
    }
    for (j, sign, x) in [(20, Float(1), Float(0.74)), (41, Float(-1), Float(-0.74))] {
      let at = world(j, V3(x, 1.70, 0))
      let big = sign < 0 ? smooth(h, BlastBurnTake.slam - 26, BlastBurnTake.slam - 8) * (1 - smooth(h, BlastBurnTake.slam, BlastBurnTake.slam + 5)) : 0
      let on = light * (1 - smooth(h, BlastBurnTake.slam + 2, BlastBurnTake.slam + 16)) + 0.45 * smoke
      guard on > 0.02 else { continue }
      let size = (0.95 + 0.25 * burst + 1.3 * big) * min(1, on * 1.2)
      // Swept back from the face, and out behind the fist in the air.
      let axis = normalize(V3(0, 0.8 - 5 * vy, 0) - k.forward * (0.9 + 0.5 * burst) + k.near * (0.35 * sign * -1))
      let long = 1.5 * (1 + 1.1 * run + 0.4 * big)
      let frame = (c.t * 0.5 + (sign > 0 ? 0 : 11)).truncatingRemainder(dividingBy: 24)
      list.append(Sprite(at: V4(at + axis * (size * long * 0.5 - size * 0.30), size), axis: V4(axis, long),
                         look: V4(2, frame, 1, 0.12 * burst + 0.12 * big), extra: V4(sign > 0 ? 0 : 1, 0, 0.12, 0)))
    }
  }
}
