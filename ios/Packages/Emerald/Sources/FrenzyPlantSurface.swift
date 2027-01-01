import Metal
import simd

/// Roots, leaves and broken floor of Frenzy Plant. Every root is a row of rings worked
/// out here each frame; the shader wraps bark round them (FrenzyPlant.metal).
final class FrenzyPlantSurface: TakeSurface {
  // As in FrenzyPlant.metal.
  private struct Scene {
    var clip = matrix_identity_float4x4
    var eye = V4.zero                // w seconds
    var sun = V4.zero                // w fade
    var lamp = V4.zero               // w strength of the sap
    var right = V4.zero, up = V4.zero, ahead = V4.zero  // of the picture
    var air = V4.zero                // storm, frame, shafts, blurred leaves
    var place = V4.zero              // the target's feet
  }
  private struct Ring { var at = V4.zero, side = V4.zero, up = V4.zero }     // radius; length along; sap
  private struct Leaf { var at = V4.zero, along = V4.zero, face = V4.zero }  // size; hue; bend
  private struct Block { var at = V4.zero, turn = V4.zero, size = V4.zero }
  private struct Frame { let rings: MTLBuffer, leaves: MTLBuffer, blocks: MTLBuffer }

  private static let steps = 56, sides = 14, racers = 6, strands = 9, limit = 40, leafLimit = 2600, blockLimit = 300
  private let bark, shade, leaf, block, sky, dapple, shaft, blur: MTLRenderPipelineState
  private let write, once, read: MTLDepthStencilState
  private let frames: [Frame]
  private var turn = 0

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
    bark = try pipe("frenzyRootVertex", "frenzyRoot", blend: false)
    shade = try pipe("frenzyShadeVertex", "frenzyShade", blend: true)
    leaf = try pipe("frenzyLeafVertex", "frenzyLeaf", blend: false)
    block = try pipe("frenzyBlockVertex", "frenzyBlock", blend: false)
    sky = try pipe("frenzySkyVertex", "frenzySky", blend: true)
    dapple = try pipe("frenzyFloorVertex", "frenzyFloor", blend: true)
    shaft = try pipe("frenzyShaftVertex", "frenzyShaft", blend: true)
    blur = try pipe("frenzyBlurVertex", "frenzyBlur", blend: true)
    let d = MTLDepthStencilDescriptor()
    d.depthCompareFunction = .lessEqual
    read = device.makeDepthStencilState(descriptor: d)!
    d.isDepthWriteEnabled = true
    d.depthCompareFunction = .lessEqual
    write = device.makeDepthStencilState(descriptor: d)!
    d.depthCompareFunction = .less
    once = device.makeDepthStencilState(descriptor: d)!
    struct Missing: Error {}
    frames = try (0..<4).map { _ in
      guard let r = device.makeBuffer(length: MemoryLayout<Ring>.stride * Self.steps * Self.limit),
        let l = device.makeBuffer(length: MemoryLayout<Leaf>.stride * Self.leafLimit),
        let b = device.makeBuffer(length: MemoryLayout<Block>.stride * Self.blockLimit)
      else { throw Missing() }
      return Frame(rings: r, leaves: l, blocks: b)
    }
  }

  private static func hash(_ i: Int, _ k: Int) -> Float {
    let x = sin(Float(i) * 12.9898 + Float(k) * 78.233) * 43758.547
    return x - floor(x)
  }

  // MARK: Paths, in lane space: along, up, near. Origin at the user's feet.

  private struct Track { var points = [V3](), radius = [Float](), sap: Float = 0, grown: Float = 0 }

  /// One of the roots that run through the floor and leap out of it.
  private static func racer(_ i: Int, _ h: Float, _ p: Float, _ gap: Float, _ gone: Float) -> Track? {
    let s = FrenzyPlantTake.slam, late = Float(i % 3) * 0.05, seed = hash(i, 1)
    let reach = min(1, max(0, FrenzyPlantTake.front(h) * 1.06 - late))
    guard h > s, reach > 0.01 else { return nil }
    let sag = smooth(p, FrenzyPlantTake.wither, FrenzyPlantTake.crash + 16)
    // Lanes of their own: wide at both sides, two that cross over the middle.
    let lanes: [(z: Float, swing: Float, high: Float, hops: Float, phase: Float, thick: Float)] = [
      (0.95, 0.35, 0.95, 2.3, 0.15, 0.20), (-0.85, 0.30, 0.80, 2.7, 0.55, 0.17), (0.10, 0.75, 1.10, 1.9, 0.35, 0.23),
      (-1.65, 0.35, 1.05, 2.1, 0.05, 0.21), (1.75, 0.30, 0.90, 2.5, 0.75, 0.18), (-0.20, -0.80, 0.85, 2.2, 0.85, 0.15),
    ]
    let l = lanes[i], start: Float = 0.62, end = gap - 0.45
    var t = Track()
    t.points.reserveCapacity(steps)
    t.radius.reserveCapacity(steps)
    for n in 0..<steps {
      let u = Float(n) / Float(steps - 1) * reach, x = start + (end - start) * u
      let open = sin(.pi * min(1, u * 1.15 + 0.04)), back = u * u
      let z = l.z * (0.30 + 0.70 * open) * (1 - 0.45 * back) + l.swing * sin(u * 6.6 + l.phase * 6) * (0.25 + 0.75 * open)
      let beat = u * l.hops + l.phase, wave = abs(sin(.pi * beat)), leap = 0.45 + 0.75 * hash(i * 7 + Int(beat), 9)
      // Fresh from the ground it overshoots, then it creaks.
      let age = max(0, (reach - u) * 60)
      let spring = 1 - exp(-age / 5) * cos(age * 0.33)
      let y = -0.30 + (l.high * leap + 0.30) * pow(wave, 0.85) * min(1.2, max(0.15, spring)) + 0.015 * sin(h * 0.21 + u * 9 + seed * 6)
      t.points.append(V3(x, y * (1 - 0.38 * sag) - 1.5 * gone, z))
      let tip = min(1, (reach - u) * 7.5)
      t.radius.append(l.thick * (1.45 - 0.85 * u) * (0.35 + 0.65 * min(1, age / 16)) * tip.squareRoot() * (1 - 0.22 * sag) * (1 - 0.6 * gone) + 0.004)
    }
    t.sap = (1 - smooth(h, FrenzyPlantTake.hush, 0)) * (0.5 + 0.5 * smooth(h, FrenzyPlantTake.slam, FrenzyPlantTake.slam + 10))
    t.grown = reach
    return t
  }

  /// One of the nine that close round the target and then become its tree.
  /// Thinner ones that climb along a thick one.
  private static func climber(_ on: Track, _ i: Int, _ h: Float) -> Track {
    var t = Track()
    let turns: Float = 9 + 5 * hash(i, 41), late = 4 + Int(6 * hash(i, 42)), thin = 0.24 + 0.16 * hash(i, 43)
    for n in 0..<steps {
      let m = max(0, n - late), u = Float(n) / Float(steps - 1), q = on.points[m], r = on.radius[m]
      let way = normalize(on.points[min(steps - 1, m + 1)] - on.points[max(0, m - 1)] + V3(0, 1e-4, 0))
      let side = normalize(cross(way, V3(0.2, 0.1, 1))), up = cross(side, way), a = u * turns + Float(i) * 2.1
      t.points.append(q + (side * cos(a) + up * sin(a)) * r * (1.0 + 0.35 * sin(u * 17 + Float(i))))
      t.radius.append(max(0.003, r * thin * min(1, (1 - u) * 6)))
    }
    t.sap = on.sap
    t.grown = on.grown
    return t
  }

  /// Two thin ones that wind round the target and ride up with it.
  private static func tendril(_ i: Int, _ h: Float, _ p: Float, _ gap: Float, _ tall: Float) -> Track? {
    let grown = smooth(h, -70 + 10 * Float(i), -6), loose = smooth(p, FrenzyPlantTake.wither - 6, FrenzyPlantTake.wither + 7)
    guard grown > 0, loose < 0.72 else { return nil }
    var t = Track()
    let lift = FrenzyPlantTake.flight(p), pull = smooth(h, FrenzyPlantTake.hush, 0)
    for n in 0..<steps {
      let u = Float(n) / Float(steps - 1) * grown, a = Float(i) * 3.1 + 0.4 + u * 8.5
      let r = (0.86 - 0.52 * pow(u, 0.7)) * (1 - 0.10 * pull) * (1 + 0.5 * loose)
      t.points.append(V3(gap + r * sin(a), lift - 0.12 + 0.80 * tall * u - 0.8 * loose, r * cos(a)))
      t.radius.append(0.062 * min(1, (grown - u) * 6 / max(0.2, grown)).squareRoot() * (1 - loose) + 0.003)
    }
    t.sap = 0.5 * (1 - smooth(p, 10, 70))
    t.grown = grown
    return t
  }

  private static func strand(_ i: Int, _ h: Float, _ p: Float, _ gap: Float, _ gone: Float) -> Track? {
    let r0 = hash(i, 3), r1 = hash(i, 4), born = FrenzyPlantTake.ring + 6 + 3.6 * Float((i * 4) % 9)
    guard h > born else { return nil }
    let lay = smooth(p, FrenzyPlantTake.wither - 12 + 6 * r0, FrenzyPlantTake.crash - 8 + 8 * r1), fall = pow(lay, 1.4)
    let up = Acting.thrown(h - born, 26), lean = smooth(h, FrenzyPlantTake.ring + 26, -1), grip = pow(smooth(h, FrenzyPlantTake.hush, 0), 2)
    let boom = p > 0 ? 1 - exp(-p / 10) : 0, swell = Acting.ring(p, 26, 14)
    let around = 0.62 + (2 * .pi - 1.24) * (Float(i) + 0.5) / 9 + 0.25 * (r0 - 0.5), wind: Float = 0.2 + 0.5 * lean
    let tall: Float = 2.5 + 0.7 * r1
    var t = Track()
    let reach = 0.25 + 0.75 * up
    for n in 0..<steps {
      let u = Float(n) / Float(steps - 1) * reach
      // A claw over the target.
      let ra = (1.55 + 0.35 * r0) * (1 + 0.22 * sin(.pi * u)) * (1 - (0.25 + 0.33 * lean) * pow(u, 2.2)) * (1 - 0.18 * grip)
      let ya = -0.35 + (tall + 0.35) * pow(u, 0.9) * (1 - 0.16 * lean * u * u), aa = around + wind * u
      // The trunk and its crown.
      let flare = smooth(u, 0.52, 1)
      let rb = 0.60 + 1.25 * pow(1 - u, 5) + (2.3 + 1.0 * r1) * pow(flare, 0.95) + 0.10 * swell
      let yb = -0.35 + (FrenzyPlantTake.tower - 0.55 + 1.1 * FrenzyPlantTake.surge(p)) * pow(min(1, u / 0.62), 0.92) + 0.45 * sin(.pi * flare) * (0.4 + r0) - (0.55 + 0.5 * r1) * pow(flare, 3), ab = around + 2.6 * u + 0.4 * r0 * flare
      var r = ra + (rb - ra) * boom, y = ya + (yb - ya) * boom, a = aa + (ab - aa) * boom
      // It lets go and opens out over the floor.
      let rc = 0.85 + (1.7 + 0.9 * r1) * u, yc = -0.10 + (0.24 + 0.24 * r0) * sin(.pi * min(1, u * 1.25)) + 0.06 * r1
      // Not on the side of the camera.
      let aside = 1.05 + (2 * .pi - 2.1) * (Float(i) + 0.5) / 9
      r += (rc - r) * lay; y += (yc - y) * fall; a += (aside + 0.5 * u - a) * lay
      let creak = 0.012 * sin(h * 0.17 + u * 7 + r0 * 9)
      t.points.append(V3(gap + (r + creak) * sin(a), y - 1.1 * gone, (r + creak) * cos(a)))
      let tip = min(1, (reach - u) / max(0.05, reach) * 3.2)
      let thick = (0.15 + 0.07 * r1) * (1 + 1.15 * boom) * (1 - 0.66 * flare * boom) * (1 - 0.42 * lay)
      t.radius.append(thick * pow(tip, 0.62) * (1 - 0.6 * gone) + 0.004)
    }
    t.sap = max((1 - up) + 0.55 * grip, 0) * (p > 0 ? 0 : 1) + exp(-max(0, p) / 16) * (p > 0 ? 1.2 : 0)
    t.grown = reach
    return t
  }

  // MARK: One frame

  func encode(_ e: MTLRenderCommandEncoder, _ c: Cue, _ k: Court, _ v: TakeView) {
    let h = c.hit, p = max(0, FrenzyPlantTake.clock(c)), solo = c.cutIn && h >= FrenzyPlantTake.call && h < FrenzyPlantTake.draw
    guard !solo else { return }
    let gone = c.after(0, 24)
    guard gone < 1 else { return }
    turn = (turn + 1) % frames.count
    let f = frames[turn], gap = k.gap
    func world(_ q: V3) -> V3 { k.user + k.forward * q.x + k.up * q.y + k.near * q.z }

    var tracks = [Track]()
    for i in 0..<Self.racers { if let t = Self.racer(i, h, p, gap, gone) { tracks.append(t) } }
    let mains = tracks.count
    for i in 0..<mains { tracks.append(Self.climber(tracks[i], i, h)) }
    let first = tracks.count
    for i in 0..<Self.strands { if let t = Self.strand(i, h, p, gap, gone) { tracks.append(t) } }
    let crown = tracks.count
    for i in 0..<2 { if let t = Self.tendril(i, h, p, gap, k.targetTop) { tracks.append(t) } }

    // Rings with a frame that is carried along, so that nothing twists by itself.
    let rings = f.rings.contents().bindMemory(to: Ring.self, capacity: Self.steps * Self.limit)
    for (i, t) in tracks.enumerated() {
      var side = V3(0, 0, 1), long: Float = 0
      for n in 0..<Self.steps {
        let q = t.points[n], a = t.points[max(0, n - 1)], b = t.points[min(Self.steps - 1, n + 1)]
        let raw = b - a, way = length(raw) > 1e-5 ? normalize(raw) : V3(0, 1, 0)
        side = side - way * dot(side, way)
        side = length(side) > 1e-3 ? normalize(side) : normalize(cross(way, V3(0.3, 0.9, 0.2)))
        if n > 0 { long += length(q - a) }
        let up = cross(way, side), u = Float(n) / Float(Self.steps - 1)
        func turned(_ d: V3) -> V3 { k.forward * d.x + k.up * d.y + k.near * d.z }
        let sap = t.sap * exp(-(1 - u) * (i < first ? 9 : 3.5))
        rings[i * Self.steps + n] = Ring(at: V4(world(q), t.radius[n]), side: V4(turned(side), long + Float(i) * 3.7), up: V4(turned(up), sap))
      }
    }

    // MARK: Leaves
    var leaves = [Leaf]()
    leaves.reserveCapacity(Self.leafLimit)
    let bloom = p > 0
    if bloom {
      for (i, t) in tracks.prefix(crown).enumerated().dropFirst(first) {
        for n in 0..<176 {
          let id = i * 180 + n, clump = i * 180 + n / 11 * 11, a = Self.hash(clump, 5), b = Self.hash(id, 6), d = Self.hash(id, 7), e = Self.hash(id, 8)
          let s = 0.60 + 0.40 * pow(a, 0.75), at = min(Self.steps - 2, Int(s * Float(Self.steps - 1)))
          let grow = p - 7 - 20 * (1 - s) - 9 * b
          guard grow > 0 else { continue }
          var open = 1 - exp(-grow / 5) * cos(grow * 0.30)
          let q = t.points[at], way = normalize(t.points[at + 1] - q + V3(0, 1e-4, 0))
          let spin = (Self.hash(clump, 9) + 0.42 * (b - 0.5)) * 2 * .pi, side = normalize(cross(way, V3(cos(spin), 0.4, sin(spin))))
          var out = normalize(way * 0.55 + side + V3(0, 0.15, 0)), place = q + out * 0.10
          // A twig of its own for every handful, round and open to the light.
          let ball = normalize(V3(b - 0.5, Self.hash(id, 14) - 0.35, d - 0.5)), far = Self.hash(clump, 15)
          let twig = normalize(cross(way, V3(cos(Self.hash(clump, 9) * 6.283), 0.4, sin(Self.hash(clump, 9) * 6.283))) + V3(0, 0.55, 0))
          let lay = smooth(p, FrenzyPlantTake.wither - 6, FrenzyPlantTake.crash - 6)
          place += (twig * (0.18 + 0.85 * far) + ball * (0.16 + 0.26 * e)) * (1 - 0.6 * lay)
          out = normalize(out * 0.35 + ball + V3(0, -0.25, 0))
          // They let go one after the other.
          let fall = p - FrenzyPlantTake.wither - 26 * d
          var face = normalize(cross(out, cross(V3(0, 1, 0), out)) + V3(0.2 * (a - 0.5), 0, 0.2 * (b - 0.5)))
          if fall > 0 {
            let w = fall * 0.075 + e * 6, y = max(0.015, place.y - 0.024 * fall - 0.0001 * fall * fall)
            let air = y > 0.02 ? Float(1) : 0
            place = V3(place.x + 0.30 * sin(w) * min(1, fall / 20), y, place.z + 0.22 * cos(w * 0.8) * min(1, fall / 20))
            out = normalize(V3(cos(w * 0.6 + e * 6), 0.35 * sin(w) * air, sin(w * 0.6 + e * 6)))
            face = normalize(V3(0.6 * sin(w * 1.1) * air, 1, 0.5 * cos(w) * air))
            open *= 1 - gone
          }
          leaves.append(Leaf(at: V4(world(place), (e > 0.88 ? 0.58 : e > 0.45 ? 0.42 : 0.28) * (0.85 + 0.3 * b) * max(0, open)), along: V4(k.forward * out.x + k.up * out.y + k.near * out.z, d),
                             face: V4(k.forward * face.x + k.up * face.y + k.near * face.z, 0.35 + 0.5 * d)))
        }
      }
    }
    let small = leaves.count
    // Loose ones: drawn in round the user, along with the roots, thrown out by the tree.
    for n in 0..<150 {
      let a = Self.hash(n, 11), b = Self.hash(n, 12), d = Self.hash(n, 13), w = h * (0.10 + 0.06 * a) + b * 6.283
      var q = V3.zero, size: Float = 0.10 + 0.10 * d
      if h < FrenzyPlantTake.slam {
        let u = smooth(h, FrenzyPlantTake.draw - 60, FrenzyPlantTake.slam), r = (2.6 - 1.75 * u) * (0.6 + 0.6 * d)
        q = V3(r * sin(w), 0.1 + 2.1 * a * (0.4 + 0.6 * u), r * cos(w))
        size *= smooth(h, -c.lead, -c.lead + 20)
      } else if !c.landed {
        let u = (h - FrenzyPlantTake.slam) / 150, x = FrenzyPlantTake.front(h - 6 * a) * gap * (0.35 + 0.75 * b), wide = 0.5 + 1.3 * d + 0.6 * u
        q = V3(0.4 + x, 0.1 + 1.6 * a * smooth(h, FrenzyPlantTake.slam, FrenzyPlantTake.slam + 10), wide * cos(w))
      } else {
        let out = Acting.thrown(p, 46) * (1.2 + 4.0 * d), y = 0.4 + 5.2 * a * Acting.thrown(p, 30) - 0.0125 * p * (0.6 + b)
        q = V3(gap + out * sin(b * 6.283 + p * 0.012), max(0.015, y), out * cos(b * 6.283 + p * 0.012))
        size *= 1.25 * (1 - gone)
      }
      let way = normalize(V3(cos(w), 0.5 * sin(w * 1.7), -sin(w))), up = normalize(V3(sin(w * 1.3), 0.8, cos(w * 1.1)))
      let face = normalize(up - way * dot(up, way))
      leaves.append(Leaf(at: V4(world(q), size), along: V4(k.forward * way.x + k.up * way.y + k.near * way.z, a),
                         face: V4(k.forward * face.x + k.up * face.y + k.near * face.z, 0.3 + 0.5 * b)))
    }
    // Hair roots under the arches.
    for (i, t) in tracks.prefix(mains).enumerated() {
      for n in 0..<34 {
        let id = i * 40 + n, at = 2 + Int(Self.hash(id, 51) * Float(Self.steps - 4)), q = t.points[at], r = t.radius[at]
        guard q.y - r > 0.06, r > 0.02 else { continue }
        let a = Self.hash(id, 52) * 6.283, d = normalize(V3(0.35 * cos(a) + 0.12 * sin(h * 0.12 + a), -1, 0.35 * sin(a)))
        let f = normalize(cross(d, V3(sin(a), 0, cos(a))))
        leaves.append(Leaf(at: V4(world(q + V3(0.6 * r * cos(a), -0.7 * r, 0.6 * r * sin(a))), min(q.y - r, 0.14 + 0.30 * Self.hash(id, 53))),
                           along: V4(k.forward * d.x + k.up * d.y + k.near * d.z, 2), face: V4(k.forward * f.x + k.up * f.y + k.near * f.z, 0.3 * sin(a * 3))))
      }
    }
    // None fills the lens.
    for i in leaves.indices {
      let a = leaves[i].at
      leaves[i].at.w = min(a.w, 0.17 * max(0, distance(V3(a.x, a.y, a.z), v.eye) - 0.35))
    }
    let many = min(Self.leafLimit, leaves.count), few = min(small, many)
    f.leaves.contents().copyMemory(from: leaves, byteCount: MemoryLayout<Leaf>.stride * many)

    // MARK: Floor
    var blocks = [Block]()
    func slab(_ q: V3, _ spin: Float, _ tilt: Float, _ size: V3, _ dark: Float) {
      let r = simd_quatf(angle: spin, axis: V3(0, 1, 0)) * simd_quatf(angle: tilt, axis: V3(1, 0, 0))
      let lane = simd_quatf(simd_float3x3(k.near, k.up, k.forward)) * r
      blocks.append(Block(at: V4(world(q), dark), turn: lane.vector, size: V4(size, 0)))
    }
    // Where a runner leaves or enters the floor the tiles stand up.
    for (i, t) in tracks.prefix(mains).enumerated() where blocks.count < 110 {
      for n in 1..<Self.steps where (t.points[n].y > 0.02) != (t.points[n - 1].y > 0.02) {
        let q = t.points[n], fresh = min(1, max(0, (t.grown * Float(Self.steps - 1 - n) / Float(Self.steps - 1)) * 14))
        for m in 0..<6 {
          let id = i * 97 + n / 6 * 7 + m, a = Float(m) / 6 * 6.283 + Self.hash(id, 21), b = Self.hash(id, 22)
          let r = 0.24 + 0.16 * b
          slab(V3(q.x + r * cos(a), 0.05 * fresh - 0.10 * (1 - fresh), q.z + r * sin(a)), a, (0.35 + 0.55 * b) * fresh,
               V3(0.13 + 0.10 * b, 0.045, 0.12 + 0.07 * b), 0.2 * b)
        }
      }
    }
    // Earth falls off what has just come up.
    for (i, t) in tracks.prefix(mains).enumerated() where p < 30 {
      for n in 0..<16 {
        let id = i * 31 + n, late = Self.hash(id, 61) * 0.45, at = Int(Float(Self.steps - 1) * max(0, 1 - late / max(0.05, t.grown)))
        guard at > 0, at < Self.steps, t.points[at].y > 0.05 else { continue }
        let s = (h * 0.045 + Self.hash(id, 62)).truncatingRemainder(dividingBy: 1), q = t.points[at], b = Self.hash(id, 63) - 0.5
        let y = q.y + 0.35 * s - 2.6 * s * s
        guard y > 0 else { continue }
        slab(V3(q.x + b * 0.7 * s, y, q.z + (Self.hash(id, 64) - 0.5) * 0.9 * s), s * 7 + b * 9, s * 9, V3(0.030, 0.022, 0.026) * (0.8 + 1.6 * Self.hash(id, 65)), 0.72)
      }
    }
    // Round the target they stand up twice, the second time they fly.
    for n in 0..<64 {
      let a = Self.hash(n, 31), b = Self.hash(n, 32), d = Self.hash(n, 33), turnAt = a * 6.283, r = 0.55 + 1.5 * b
      let rise = smooth(h, FrenzyPlantTake.ring + 4 + 30 * d, FrenzyPlantTake.ring + 14 + 30 * d)
      guard rise > 0 else { continue }
      var q = V3(gap + r * sin(turnAt), 0.06 * rise - 0.06, r * cos(turnAt)), tilt = (0.15 + 0.35 * a) * rise, spin = turnAt
      if p > 0 {
        let s = p / 60, v: Float = (3.0 + 5.5 * d) * (1.25 - 0.35 * b), side: Float = 0.8 + 2.6 * a, land = 2 * v / 13, s1 = min(s, land), s2 = min(max(0, s - land), land * 0.3)
        let run = side * (s1 + 0.3 * s2)
        q += V3(sin(turnAt) * run, v * s1 - 6.5 * s1 * s1 + 0.3 * v * s2 - 6.5 * s2 * s2, cos(turnAt) * run)
        let done = smooth(s, land, land * 1.3)
        tilt = (tilt + (3 + 6 * b) * s1) * (1 - done)
        spin += 2 * d * s1
        q.y = max(q.y, 0.02)
      }
      slab(q, spin, tilt, V3(0.12 + 0.17 * d, 0.05, 0.11 + 0.15 * a) * (1 - gone), 0.25 * b)
    }
    let stones = min(Self.blockLimit, blocks.count)
    f.blocks.contents().copyMemory(from: blocks, byteCount: MemoryLayout<Block>.stride * stones)

    // MARK: Draw
    var u = Scene()
    u.clip = v.clip
    u.eye = V4(v.eye, c.t / 60)
    u.sun = V4(normalize(V3(-0.4, 0.85, 0.45)), 1 - gone)
    u.lamp = V4(k.target + V3(0, 1, 0), exp(-p / 20) * (c.landed ? 1 : 0.4))
    let storm = FrenzyPlantTake.storm(c), back = normalize(v.eye - v.look), right = normalize(cross(k.up, back))
    u.right = V4(right, 0)
    u.up = V4(cross(back, right), 0)
    // Behind the arena, in front of the sky that it brings along.
    u.ahead = V4(k.forward, 18)
    u.air = V4(storm, h, storm * (0.35 + 0.65 * smooth(p, 4, 26)) * smooth(h, FrenzyPlantTake.race, FrenzyPlantTake.ring), p > 8 ? 1 - smooth(p, 106, 116) : 0)
    u.place = V4(k.target, FrenzyPlantTake.tower)
    e.setVertexBytes(&u, length: MemoryLayout<Scene>.stride, index: 0)
    e.setFragmentBytes(&u, length: MemoryLayout<Scene>.stride, index: 0)
    e.setCullMode(.none)
    if storm > 0.004 {
      e.setDepthStencilState(read)
      e.setRenderPipelineState(sky)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      e.setDepthBias(-2, slopeScale: -2, clamp: 0)
      e.setRenderPipelineState(dapple)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
      e.setDepthBias(0, slopeScale: 0, clamp: 0)
    }
    let corners = (Self.steps - 1) * Self.sides * 6
    if !tracks.isEmpty {
      e.setVertexBuffer(f.rings, offset: 0, index: 1)
      e.setDepthStencilState(once)
      e.setDepthBias(-3, slopeScale: -3, clamp: 0)
      e.setRenderPipelineState(shade)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: corners, instanceCount: tracks.count)
      e.setDepthBias(0, slopeScale: 0, clamp: 0)
      e.setDepthStencilState(write)
      e.setRenderPipelineState(bark)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: corners, instanceCount: tracks.count)
    }
    e.setDepthStencilState(write)
    if stones > 0 {
      e.setVertexBuffer(f.blocks, offset: 0, index: 1)
      e.setRenderPipelineState(block)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 36, instanceCount: stones)
    }
    if many > 0 {
      e.setVertexBuffer(f.leaves, offset: 0, index: 1)
      e.setRenderPipelineState(leaf)
      // Those in the crown are small and get by with fewer folds.
      for (from, count, folds) in [(0, few, 3), (few, many - few, 7)] where count > 0 {
        var n = Int32(folds)
        e.setVertexBufferOffset(from * MemoryLayout<Leaf>.stride, index: 1)
        e.setVertexBytes(&n, length: 4, index: 2)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: folds * 12, instanceCount: count)
      }
    }
    if u.air.z > 0.004 {
      e.setDepthStencilState(read)
      e.setRenderPipelineState(shaft)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: 9)
    }
    if u.air.w > 0.004 {
      e.setDepthStencilState(read)
      e.setRenderPipelineState(blur)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: 7)
    }
  }
}
