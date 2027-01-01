import Metal
import simd

/// World-space paint for attacks that combine opaque fragments, bending trails
/// and backlit spray. The moves choose their own timing and silhouettes.
protocol PaintedMove: Take {
  func volume(_ cue: Cue, _ court: Court, _ view: TakeView) -> MoveVolume?
  func paint(_ canvas: inout MoveCanvas, _ cue: Cue, _ court: Court)
}

extension PaintedMove {
  // Anchor the camera and performance to the hit, even when the move has
  // a long announcement. Only the last part of the windup needs staging.
  var maximumLead: Float { 680 }

  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface? {
    try? MoveCanvas.Painter(Self(), device, library, samples)
  }
}

struct MoveCanvas {
  // Keep these tags in step with MoveCanvas.metal.
  enum Brush: Int {
    case light, spark, filament, flare, shock, frost, flow, crack
  }

  private struct Stroke {
    let a: V4
    let b: V4
    let c: V4
    let d: V4
    let tint: V4
    let style: V4
  }

  let view: TakeView
  let right: V3
  let up: V3
  private var lights = [Stroke]()
  private var solids = [Stroke]()
  private var crystals = [Stroke]()
  private var fountains = [Stroke]()

  var strokeCount: Int { lights.count + solids.count + crystals.count + fountains.count }

  var isFinite: Bool {
    func valid(_ s: Stroke) -> Bool {
      func finite(_ v: V4) -> Bool { v.x.isFinite && v.y.isFinite && v.z.isFinite && v.w.isFinite }
      return finite(s.a) && finite(s.b) && finite(s.c) && finite(s.d) && finite(s.tint)
        && finite(s.style)
    }
    return lights.allSatisfy(valid) && solids.allSatisfy(valid)
      && crystals.allSatisfy(valid) && fountains.allSatisfy(valid)
  }

  init(_ view: TakeView) {
    self.view = view
    // Include camera bank and look direction in the billboard basis.
    let rows = view.clip.transpose
    right = normalize(V3(rows.columns.0.x, rows.columns.0.y, rows.columns.0.z))
    up = normalize(V3(rows.columns.1.x, rows.columns.1.y, rows.columns.1.z))
  }

  /// Stable per-particle scatter. No state advances while a frame is revisited.
  static func noise(_ index: Int) -> Float {
    var x = UInt32(truncatingIfNeeded: index) &* 747_796_405 &+ 2_891_336_453
    x = ((x >> ((x >> 28) + 4)) ^ x) &* 277_803_737
    return Float((x >> 22) ^ x) * (1 / 4294967296.0)
  }

  mutating func pane(
    _ brush: Brush, _ a: V3, _ b: V3, _ c: V3, _ d: V3, _ rgb: V3, _ opacity: Float,
    _ parameters: V3 = .zero
  ) {
    guard opacity > 0.001 else { return }
    lights.append(
      Stroke(
        a: V4(a, 1), b: V4(b, 1), c: V4(c, 1), d: V4(d, 1),
        tint: V4(rgb, opacity), style: V4(parameters, Float(brush.rawValue))))
  }

  mutating func plane(
    _ brush: Brush, _ center: V3, _ x: V3, _ y: V3, _ rgb: V3, _ opacity: Float,
    _ parameters: V3 = .zero
  ) {
    pane(
      brush, center - x - y, center + x - y, center + x + y, center - x + y, rgb, opacity,
      parameters)
  }

  mutating func sprite(
    _ brush: Brush, _ point: V3, _ radius: Float, _ rgb: V3, _ opacity: Float,
    _ parameters: V3 = .zero, tilt: Float = 0, height: Float = 1
  ) {
    guard opacity > 0.001, radius > 0.0001 else { return }
    let u = radius * cos(tilt)
    let v = radius * sin(tilt)
    let x = right * u + up * v
    let y = (up * u - right * v) * height
    plane(brush, point, x, y, rgb, opacity, parameters)
  }

  mutating func streak(
    _ p: V3, _ q: V3, _ width: Float, _ color: V3, _ brightness: Float, tail: Float = 0
  ) {
    guard brightness > 0.001, width > 0.0001 else { return }
    let direction = cross(q - p, view.toEye)
    let h = direction * (width / max(0.0001, length(direction)))
    pane(.spark, p - h * tail, p + h * tail, q + h, q - h, color, brightness)
  }

  /// A continuous strip with a shared cross section at every joint. Width
  /// includes the falloff either side of the narrow, bright core.
  mutating func line(
    _ path: [V3], _ width: Float, _ color: V3, _ power: Float,
    taper: Float = 0, brush: Brush = .filament, offset: Float = 0
  ) {
    guard power > 0.001, path.count > 1, width > 0.00005 else { return }
    let n = path.count - 1
    var before = V3.zero
    let step = 1 / Float(n)
    for j in 0...n {
      let t = Float(j) * step
      let tangent = path[min(j + 1, n)] - path[max(0, j - 1)]
      let dir = cross(tangent, view.toEye)
      let r = width * (1 - taper * t)
      let span = dir * (r / max(0.0001, length(dir)))
      if j > 0 {
        let p = path[j - 1]
        let q = path[j]
        pane(
          brush, p - before, p + before, q + span, q - span,
          color, power, V3(t - step, step, offset))
      }
      before = span
    }
  }

  /// A depth-writing solid with chamfered edges and three cross sections.
  /// The upper end tapers to an off-axis peak. Both columns and loose
  /// fragments use the same mesh with a different length and shoulder.
  mutating func shard(
    _ base: V3, _ rise: V3, _ width: Float, _ angle: Float, ice: Bool, heat: Float,
    shoulder: Float = 0.72, seed: Float, molten: Bool = false
  ) {
    guard width > 0.0005, length_squared(rise) > 0.000002 else { return }
    let axis = normalize(rise)
    let face = abs(axis.x) < 0.84 ? V3(1, 0, 0) : V3(0, 0, 1)
    let x = normalize(cross(axis, face))
    let z = cross(axis, x)
    let u = x * cos(angle) + z * sin(angle)
    let v = cross(axis, u)
    let shard = Stroke(
      a: V4(base, shoulder), b: V4(rise, seed), c: V4(u * width, 0),
      d: V4(v * (width * (0.62 + 0.32 * seed)), 0), tint: .zero,
      style: V4(heat, ice ? 1 : (molten ? -1 : 0), 0, 0))
    if ice { crystals.append(shard) } else { solids.append(shard) }
  }

  /// A continuous molten stream follows a ballistic arc. Only the section
  /// reached by the leading edge and still fed from the vent has a surface.
  mutating func fountain(
    _ source: V3, drift: V3, rise: Float, radius: Float, phase: Float,
    feed: Float, seed: Float
  ) {
    let start = max(0, phase - feed)
    let stop = min(1, phase)
    guard stop > start + 0.002, radius > 0.001, rise > 0, length_squared(drift) > 0.001 else {
      return
    }
    fountains.append(
      Stroke(
        a: V4(source, radius), b: V4(drift, rise), c: V4(start, stop, phase, seed),
        d: .zero, tint: .zero, style: .zero))
  }

  final class Painter: TakeSurface {
    private let move: PaintedMove
    var atmosphere: MoveAtmosphere?
    var refracts: Bool { atmosphere != nil }

    func finish(
      _ cb: MTLCommandBuffer, picture: MTLTexture, depth: MTLTexture, _ cue: Cue, _ court: Court,
      _ view: TakeView
    ) {
      guard let atmosphere, let v = move.volume(cue, court, view) else { return }
      atmosphere.render(cb, picture: picture, depth: depth, v, cue, court, view, ice: !ice.isEmpty)
      { e in
        bind(e, view, cue)
        submit(e, ice, count: 216, pipe: crystal, z: self.depth)
      }
    }

    private let translucent: MTLRenderPipelineState
    private let facets: MTLRenderPipelineState
    private let crystal: MTLRenderPipelineState
    private let lava: MTLRenderPipelineState
    private var ice = [Stroke]()
    private let depth: MTLDepthStencilState
    private let read: MTLDepthStencilState

    init(_ move: PaintedMove, _ device: MTLDevice, _ library: MTLLibrary, _ samples: Int) throws {
      self.move = move
      func pipe(_ vertex: String, _ fragment: String, blend: Bool, single: Bool = false) throws
        -> MTLRenderPipelineState
      {
        let p = MTLRenderPipelineDescriptor()
        p.vertexFunction = library.makeFunction(name: vertex)
        p.fragmentFunction = library.makeFunction(name: fragment)
        p.rasterSampleCount = single ? 1 : samples
        p.depthAttachmentPixelFormat = .depth32Float
        let c = p.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm_srgb
        if blend {
          c.isBlendingEnabled = true
          c.sourceRGBBlendFactor = .one
          c.destinationRGBBlendFactor = .oneMinusSourceAlpha
          c.sourceAlphaBlendFactor = .zero
          c.destinationAlphaBlendFactor = .one
        }
        return try device.makeRenderPipelineState(descriptor: p)
      }
      translucent = try pipe("moveBrushVertex", "moveBrushPaint", blend: true)
      crystal = try pipe("moveShardVertex", "moveIcePaint", blend: false, single: true)
      facets = try pipe("moveShardVertex", "moveShardPaint", blend: false)
      lava = try pipe("moveLavaVertex", "moveLavaPaint", blend: false)
      let z = MTLDepthStencilDescriptor()
      z.depthCompareFunction = .lessEqual
      read = device.makeDepthStencilState(descriptor: z)!
      z.isDepthWriteEnabled = true
      depth = device.makeDepthStencilState(descriptor: z)!
    }

    func encode(_ e: MTLRenderCommandEncoder, _ cue: Cue, _ court: Court, _ view: TakeView) {
      ice.removeAll(keepingCapacity: true)
      var layer = MoveCanvas(view)
      move.paint(&layer, cue, court)
      guard layer.strokeCount > 0 else { return }
      bind(e, view, cue)
      submit(e, layer.solids, count: 216, pipe: facets, z: depth)
      if !layer.crystals.isEmpty {
        if atmosphere != nil, let v = move.volume(cue, court, view), v.active {
          ice = layer.crystals
        } else {
          submit(e, layer.crystals, count: 216, pipe: facets, z: depth)
        }
      }
      submit(e, layer.fountains, count: 18 * 10 * 6, pipe: lava, z: depth)
      submit(e, layer.lights, count: 6, pipe: translucent, z: read)
    }

    private func bind(_ e: MTLRenderCommandEncoder, _ view: TakeView, _ cue: Cue) {
      var matrix = view.clip
      var eye = V4(view.eye, cue.hit)
      e.setVertexBytes(&matrix, length: MemoryLayout<simd_float4x4>.stride, index: 0)
      e.setVertexBytes(&eye, length: MemoryLayout<V4>.stride, index: 2)
      e.setCullMode(.none)
    }

    // The encoder copies small batches. There is no per-frame texture or
    // command buffer, and no scratch GPU memory shared by frames in flight.
    private func submit(
      _ e: MTLRenderCommandEncoder, _ list: [Stroke], count: Int, pipe: MTLRenderPipelineState,
      z: MTLDepthStencilState
    ) {
      guard !list.isEmpty else { return }
      e.setRenderPipelineState(pipe)
      e.setDepthStencilState(z)
      list.withUnsafeBytes { bytes in
        let size = MemoryLayout<Stroke>.stride
        let limit = 4096 / size
        for i in stride(from: 0, to: list.count, by: limit) {
          let n = min(list.count - i, limit)
          e.setVertexBytes(bytes.baseAddress!.advanced(by: size * i), length: size * n, index: 1)
          e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count, instanceCount: n)
        }
      }
    }
  }
}

extension Court {
  // The top marker can refer to the eyes. Use the actual crest of the
  // installed body to frame shots. Keep the face marker for aiming.
  func crown(_ role: Role) -> Float {
    let body = role == .user ? userBody : targetBody
    let head = role == .user ? userTop : targetTop
    return max(0.65, head, body?.ridge.reduce(Float.zero) { max($0, $1.y) } ?? 0)
  }

  /// Pulling back for large bodies or narrow displays can carry the camera
  /// outside the room. Stop at the inside of the walls, keeping the same
  /// angle and the same size at the focal plane by widening the lens.
  private func arenaLens(eye: V3, look: V3, fov: Float, roll: Float) -> Lens {
    let limit: Float = 5.48
    let anchor = along(0.5)
    let p = V2(look.x - anchor.x, look.z - anchor.z)
    let d = V2(eye.x - look.x, eye.z - look.z)
    let a = dot(d, d)
    let b = dot(d, p)
    let room = max(0, limit * limit - dot(p, p))
    let ratio = a > 0.0001 ? min(1, max(0.1, (sqrt(b * b + a * room) - b) / a)) : 1
    var position = look + (eye - look) * ratio
    position.y = max(0.12, position.y)
    let wide = 360 / Float.pi * atan(tan(fov * Float.pi / 360) / ratio)
    return Lens(eye: position, look: look, fov: wide, roll: roll)
  }

  /// Keep the same side of the action line as the normal battle camera.
  func portrait(
    _ who: Role, size: Float, angle: Float, height: Float, tilt: Float, bank: Float = 0,
    eyeOffset: V3 = .zero, lookOffset: V3 = .zero
  )
    -> Lens
  {
    let face: Float = who == .user ? 1 : -1
    let y = crown(who)
    let front = who == .user ? userFront : targetFront
    let focus = from(who, V3(0, y * height, front * 0.36 * face))
    let half = max(0.57 * y, (0.41 * y + front * 0.24) / max(0.42, aspect))
    let distance = max(1.13, size * half * 3.23 + 0.18 * front, front * 1.45 + y)
    let eye = focus + (near * cos(angle) + forward * (face * sin(angle))) * distance
    return arenaLens(
      eye: eye + up * (y * tilt) + eyeOffset, look: focus + lookOffset, fov: 34 + tall * 8,
      roll: bank * side)
  }

  func twoShot(
    _ position: Float, reach: Float, rise: Float, aim: Float, slant: Float, bank: Float = 0
  ) -> Lens {
    let h = max(1.12, crown(.user), crown(.target))
    let focus = along(position, V3(0, h * aim, 0))
    let half = max(h * 0.67, 0.49 * (gap + h) / max(aspect, 0.42))
    let distance = half * reach * 3.0
    let eye = focus + near * distance + forward * (slant * distance) + up * (rise * h)
    return arenaLens(eye: eye, look: focus, fov: 36 + tall * 14, roll: bank * side)
  }
}

extension Screen {
  /// First-use lettering is tied to the shot reserved for the actor.
  mutating func headline(
    _ c: Cue, start: Float, stop: Float, paper: V3, ink: V3, light: V3, slant: Float
  ) {
    guard c.cutIn, c.lead >= -start + 14, c.hit >= start, c.hit < stop else { return }
    backdrop = 1
    home = 0
    ground = (paper, ink)
    streak = light
    self.slant = slant
    rush = 1.21
    title = c.blow(start + 1, start + 10) + c.blow(stop - 12, stop)
    titleTint = light
  }

  mutating func ring(_ at: V3, age: Float, radius: Float, life: Float, strength: Float, color: V3) {
    if let wave = Pulse.burst(
      at, age: age, reach: radius, life: life,
      power: strength, tint: color, rim: 0.78)
    {
      pulses.append(wave)
    }
  }
}
