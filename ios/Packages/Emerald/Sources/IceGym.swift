import Metal
import simd

/// Ice, Sky Pillar and Mirage Tower share BPEE's fall sequence.
/// Sample once per emulated frame. No tile state is inferred from the path.
struct IceGym {
  static let map = Int32(IceGymMap)
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>

  private(set) var state = IceGymState()
  private var cells = [IceGymCell](repeating: .init(), count: Int(IceCellLimit))
  private var loading = 0
  private var strike: (point: V2, tick: UInt32)?
  private var lastSheet: V2?
  var active: Bool { state.map != 0 }
  var upstairs: Bool {
    state.map == IceGymMap || state.map == IcePillar || mirageFloor(UInt32(state.map))
  }
  var floor: ArraySlice<IceGymCell> { cells.prefix(Int(state.count)) }
  private var phase: Int { Int(state.phase) }
  private var elapsed: Float { Float(state.progress) }
  private var center: V2 { V2(Float(state.x), Float(state.z)) }
  var opacity: Float { 1 - Self.ease(0, 16, Float(state.fade)) }
  private static func ease(_ a: Float, _ b: Float, _ value: Float) -> Float {
    let t = min(1, max(0, (value - a) / (b - a)))
    return t * t * (3 - 2 * t)
  }

  mutating func sample(map: Int32, phase raw: RegionPhase) -> RegionPhase? {
    if active && raw == RegionLoad && phase == IceCover && state.fade == 16 && loading < 16 {
      loading += 1
      return nil
    }
    if active && (raw == RegionBattlePan || raw == RegionBattleLoad) { return raw }
    var next = IceGymState()
    guard
      map == Self.map || map == IceGymBelow || map == IcePillar || map == IcePillarBelow
        || map == MirageFirst || map == MirageSecond || map == MirageThird,
      iceGymRead(&next, &cells)
    else {
      if active { self = IceGym() }
      return raw
    }
    if state.map != next.map || next.tick &- state.tick > 1 {
      strike = nil
    } else if state.phase == IceWalk && next.phase == IceWalk && state.map == Self.map {
      // An ordinary step changes the metatile a few frames after the
      // avatar commits. Only light an actual change, never a restored tile.
      if let lastSheet, lastSheet == V2(Float(next.x), Float(next.z)),
        cells.prefix(Int(next.count)).contains(where: {
          $0.x == next.x && $0.z == next.z && $0.kind == IceBroken
        }) {
        strike = (lastSheet, next.tick)
      }
    }
    loading = 0
    state = next
    lastSheet = floor.contains(where: { $0.x == state.x && $0.z == state.z && $0.kind == IceSheet })
      ? center : nil
    if let strike, next.tick &- strike.tick > 24 { self.strike = nil }
    return phase == IceWalk ? raw : RegionScript
  }

  // A projected step across already cracked ice would be misleading.
  // Drive these boards directly, including the ROM's own turn-in-place.
  func command(_ pad: Pad) -> Int32 { pad.keys | pad.taps | pad.digital }

  var concealed: FieldActor? {
    guard phase >= IcePlunge && phase <= IceReveal else { return nil }
    return FieldActor(
      id: 255, tx: Int32(state.x), tz: Int32(state.z), face: Int32(state.face), action: 255,
      x: center.x, z: center.y, phase: 1, distant: false, graphic: state.graphic)
  }

  func stage(_ next: inout [Int32: Pose]) {
    guard active, var hero = next[255] else { return }
    switch phase {
    case IceGive:
      let t = elapsed / 20
      hero.lift = 0.16 * sin(t * .pi)
      hero.tilt = -0.19 * t
    case IcePlunge, IceCover:
      let t = phase == IceCover ? 1 : Self.ease(0, 42, elapsed)
      hero.position = center
      hero.scale = 0.84 * (1 - 0.99*t)
      hero.lift = -0.19*t
      hero.tilt = -0.19 - 0.64*t
      hero.yaw = Pose.angle(Int32(state.face)) + 2.1*t*t
      hero.weight = 0
    case IceReveal, IceDescent:
      let t = phase == IceDescent ? elapsed / 88 : 0
      hero.position = center
      hero.scale = 0.84
      hero.lift = (1 - t) * 5.5
      hero.tilt = -0.27 * (1 - t)
      hero.weight = 0
    case IceImpact:
      let pulse = sin(.pi * elapsed / 12)
      hero.tilt = 0.29 * pulse
      hero.scale = 0.84 - 0.056 * pulse
      hero.weight = 0
    default: return
    }
    next[255] = hero
  }

  // Show the full width of each room with north locked up. Settle onto the
  // centre line before each crossing, then bring the camera closer at Juan.
  func camera(at p: V2, clip: inout simd_float4x4, eye: inout C, aspect: Float, quiet: Bool) {
    guard state.map == IceGymMap && aspect > 0 && aspect.isFinite else { return }
    let last = 1 - Self.ease(9, 12, p.y)
    let middle = 1 - Self.ease(14, 17, p.y)
    let puzzle = Self.ease(3, 6, p.y) * (1 - Self.ease(20, 24, p.y))
    let plunge = quiet ? 0 : phase == IceCover ? 1 : phase == IcePlunge ? Self.ease(5, 60, elapsed) : 0
    let span = 3.65 + (0.92 * middle + 2.18 * last) * puzzle
    let half = max(4.15, span / aspect)
    let distance = max(12.8, 2.08 * half) * (1 - 0.33 * plunge)
    let pitch = 0.86 + 0.21 * puzzle + 0.33 * plunge
    let focus = V(p.x + (8 - p.x) * puzzle, 0.42, p.y - 0.35) * (1 - plunge)
      + V(p.x, 0, p.y) * plunge
    let back = V(0, sin(pitch), cos(pitch)), right = V(1, 0, 0)
    let up = cross(back, right)
    let source = focus + back * distance
    let view = simd_float4x4(rows: [
      C(right, -dot(right, source)), C(up, -dot(up, source)), C(back, -dot(back, source)), C(0, 0, 0, 1),
    ])
    let lens = max(12.8, 2.08 * half) / half
    let projection = simd_float4x4(rows: [
      C(lens / aspect, 0, 0, 0), C(0, lens, 0, 0), C(0, 0, -1.002, -0.1), C(0, 0, -1, 0),
    ])
    eye = C(source, 0.5)
    clip = projection * view
  }
}

extension IceGym {
  /// Shared tile geometry. The broken surface is a cluster of separated
  /// pieces over a recessed bed, with a second, finer cut inside each piece.
  struct Mesh {
    typealias Vertex = AirGate.Vertex
    private(set) var vertices = [Vertex]()
    private(set) var indices = [UInt32]()
    private let deep = 0x17416c, pearl = 0xf2ffff, gold = 0xeec782
    private let seed: Int

    init(kind: Int, variant: Int) {
      seed = variant
      switch kind {
      case IceSheet: glass()
      case IceBroken, IceHole: fracture(hole: kind == IceHole, rock: false)
      case IceStone, IceShaft: fracture(hole: kind == IceShaft, rock: true)
      case IceStair: stairs()
      case IceChute:
        rectangle(-0.5, -0.5, 0.5, 0.5, -0.081, deep)
        for i in 0..<8 {
          let x = Float(i) * 0.125 - 0.5
          rectangle(x, -0.5, x + 0.116, 0.5, -0.076, [0x2775a8,0x409fcc,0x5ebfdb][i % 3])
        }
      default: break
      }
    }

    private mutating func face(_ points: [V], _ color: Int) {
      let axis = cross(points[1] - points[0], points[2] - points[0])
      let normal = normalize(axis)
      let start = UInt32(vertices.count)
      for p in points { vertices.append(Vertex(p, normal, color)) }
      for i in 2..<UInt32(points.count) {
        indices.append(contentsOf: [start, start + i - 1, start + i])
      }
    }

    private mutating func rectangle(
      _ x: Float, _ z: Float, _ x1: Float, _ z1: Float, _ y: Float, _ color: Int
    ) {
      face([V(x,y,z),V(x,y,z1),V(x1,y,z1),V(x1,y,z)], color)
    }

    private mutating func slash(_ a: V, _ b: V, _ width: Float, _ color: Int) {
      let d = normalize(cross(V(0,1,0), b - a)) * width
      face([a, b - d, b + d], color)
    }

    private mutating func glass() {
      // Asymmetric planes under the surface catch a cool diagonal skylight.
      let r: Float = 0.473
      rectangle(-0.5,-0.5,0.5,0.5,-0.042,0x326994)
      let corners = [V(-r,0,-r),V(-r,0,r),V(r,0,r),V(r,0,-r)]
      for i in 0..<4 {
        let a = corners[i], b = corners[(i+1)%4]
        let edge = V(0,-0.037,0)
        face([a, a*1.049 + edge, b*1.049 + edge, b], [0x7ecddc,0x468fb6,0x90e0ef,pearl][i])
      }
      let shift = Float(seed)*0.035
      let a = V(-r,0,shift), b = V(shift,0,-r)
      face([corners[0],a,b], 0x83d5e0)
      let c = V(-shift,0,r), d = V(r,0,-shift)
      face([b,a,corners[1],c,d,corners[3]], [0xa5e9ef,0xa6e4ea,0x9be3ef,0xa8e6ed][seed])
      face([c,corners[2],d],0x78c8e0)
      slash(V(-0.45,0.003,0.33),V(0.32,0.003,-0.45),0.066,0xd8f9f7)
      slash(V(-0.17,0.004,0.31),V(0.40,0.004,-0.28),0.015,pearl)
      slash(V(-0.43,0.004,-0.19),V(-0.18,0.004,-0.44),0.012,0xa1ecf3)
      for i in 0..<3 {
        let x = 0.27 + 0.058*Float(i), z = 0.24 + 0.081*Float((seed+i*2)%3)
        let u: Float = i == 0 ? 0.028 : 0.015
        face([V(x-u,0.003,z),V(x,0.003,z+u),V(x+u,0.003,z),V(x,0.003,z-u)],0xc3f7ff)
      }
    }

    private mutating func fracture(hole: Bool, rock: Bool) {
      let level: Float = rock ? 0.057 : 0
      let base: Float = rock ? 0.033 : -0.105
      rectangle(-0.5,-0.5,0.5,0.5,base,hole ? 0x07162e : rock ? 0x322e45 : deep)
      let tones = rock
        ? [0x857d8c,0x6e687c,0x8e8798,0x746c82,0x8a8094]
        : [0x448fbf,0x66b9cf,0x499dcb,0x52aec3,0x86d8e6]
      // The outer fan follows all four edges. Vary spoke length and origin
      // per tile to keep neighboring footprints distinct.
      let c = V(-0.093+0.061*Float(seed),level,0.064-0.05*Float((seed*3)%4))
      var rim = [V]()
      for j in 0..<4 {
        let p = [V(-1,0,-1),V(-1,0,1),V(1,0,1),V(1,0,-1)]
        let a = p[j]*0.495 + V(0,level,0)
        let edge = (p[(j+1)%4]-p[j])*0.495
        let offset = Float((j*5+seed)%4)*0.045
        rim += [a, a + edge*(0.23+offset), a + edge*(0.74-offset)]
      }
      for i in rim.indices {
        let a = rim[i], b = rim[(i+1)%rim.count]
        let d = b - a
        let l = a+d*0.045, r = b-d*0.045
        let inset = hole ? 0.64 + 0.09*Float((i+seed)%4) : 0.07
        let u = c+(l-c)*inset, v = c+(r-c)*inset
        let shade = tones[(seed+i*3)%tones.count]
        face([u,l,r,v],shade)
        // Cut walls and a pearl rim preserve the direction of the fracture
        // even when the tile sits entirely in a trainer's shadow.
        let down = V(0,base-level,0)
        let dark = rock ? 0x373349 : 0x275486
        face([u,v,v+down,u+down],dark)
        face([l,u,u+down,l+down],dark)
        let lip = V(0,0.003,0)
        let tint = rock ? 0xb6abbb : pearl
        slash(l+lip, (u+v)*0.5+lip, hole ? 0.016 : 0.011, tint)
        if !hole {
          let root = (u + l)*0.5
          let tip = l + (r-l)*0.51
          slash(tip+lip, root+lip, 0.013, dark)
          slash(u+lip, l+d*0.16+lip, 0.013, tint)
        }
      }
    }

    private mutating func stairs() {
      rectangle(-0.49,-0.5,0.49,0.5,-0.035,0x233863)
      for i in 0..<4 {
        let z = Float(i)*0.25-0.5
        rectangle(-0.407,z,0.407,z+0.218,-0.006,0xb6c7db)
        rectangle(-0.407,z,0.407,z+0.037,0,pearl)
        rectangle(-0.407,z+0.17,0.407,z+0.218,0,0x7ba2bf)
      }
      for x: Float in [-0.452,0.452] {
        rectangle(x-0.041,-0.5,x+0.041,0.5,0,0xaf803d)
        rectangle(x-0.027,-0.5,x+0.027,0.5,0.007,gold)
        rectangle(x-0.013,-0.5,x+0.013,0.5,0.01,0xffedba)
      }
    }
  }
}

extension IceGym {
  // All 70 cells share one draw per pass. The vertex buffer includes the
  // possible faces for each site. A footstep only updates a short index list.
  final class Drawer {
    private struct Draw {
      var pose = C.zero
      var flags: SIMD4<UInt32>
      var motion: C
      var action = C.zero
      var expression = C.zero
    }
    private var vertices, indices: MTLBuffer?
    private var choices = [Int: [UInt32]]()
    private var types = [Int]()
    private var layout = [Int]()
    private var count = 0
    private var steps = [(offset: Int, count: Int)]()

    private func arrange(_ floor: ArraySlice<IceGymCell>, device: MTLDevice) -> Bool {
      let plan = floor.map { Int($0.x) + 256*Int($0.z) }
      if plan == layout && vertices?.device === device { return true }
      var meshes = [Int: Mesh]()
      var baked = [AirGate.Vertex]()
      choices.removeAll(keepingCapacity: true)
      for (i, cell) in floor.enumerated() {
        let x = Int(cell.x), z = Int(cell.z)
        let kinds = cell.kind <= IceHole ? IceSheet...IceHole
          : cell.kind <= IceStair ? IceChute...IceStair : IceStone...IceShaft
        let seed = (x*3 + z*5 + x*z) % 4
        for kind in kinds {
          let key = kind*4 + seed
          if meshes[key] == nil { meshes[key] = Mesh(kind: kind, variant: seed) }
          guard let mesh = meshes[key] else { return false }
          let first = UInt32(baked.count)
          choices[8*i+kind] = mesh.indices.map { $0 + first }
          for var v in mesh.vertices {
            v.x += Int16(x*768)
            v.z += Int16(z*768)
            baked.append(v)
          }
        }
      }
      vertices = baked.withUnsafeBytes {
        device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
      }
      layout = plan
      types.removeAll(keepingCapacity: true)
      return vertices != nil
    }

    private func refresh(_ gym: IceGym, device: MTLDevice) -> Bool {
      let rising = gym.phase == IceUnlock ? Int(gym.state.z) : -1
      let next = gym.floor.map { Int($0.kind) } + [rising]
      if next == types && indices != nil { return true }
      var all = [UInt32]()
      var treads = [[UInt32]]()
      for (i, tile) in gym.floor.enumerated() {
        guard let section = choices[8*i + Int(tile.kind)] else { return false }
        all += section
        if tile.kind == IceChute && (1...2).contains(rising - Int(tile.z)),
          let stair = choices[8*i + IceStair] { treads.append(stair) }
      }
      count = all.count
      steps.removeAll(keepingCapacity: true)
      for stair in treads.reversed() {
        steps.append((4*all.count, stair.count))
        all += stair
      }
      indices = all.withUnsafeBytes {
        device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
      }
      types = next
      return indices != nil
    }

    func draw(_ gym: IceGym, encoder: MTLRenderCommandEncoder, casting: Bool) {
      guard !gym.floor.isEmpty, arrange(gym.floor, device: encoder.device),
        refresh(gym, device: encoder.device), let vertices, let indices else { return }
      encoder.setVertexBuffer(vertices, offset: 0, index: 0)
      encoder.setVertexBuffer(vertices, offset: 0, index: 1)
      func submit(_ length: Int, offset: Int = 0, y: Float = 0) {
        var d = Draw(flags: .init(0,0,450,casting ? 1 : 0), motion: C(y-0.012,1,0,0))
        encoder.setVertexBytes(&d, length: MemoryLayout<Draw>.stride, index: 3)
        encoder.setFragmentBytes(&d, length: MemoryLayout<Draw>.stride, index: 3)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: length, indexType: .uint32,
                                      indexBuffer: indices, indexBufferOffset: offset)
      }
      submit(count)
      for (i, stair) in steps.enumerated() {
        let lift = IceGym.ease(6, 31, gym.elapsed - 9*Float(i))
        submit(stair.count, offset: stair.offset, y: -0.143 * (1-lift))
      }
    }
  }

  private func spray(
    _ ink: inout BattleInk, at p: V, t: Float, size: Float, dust: Bool, tint: C
  ) {
    guard t > 0 && t < 1 else { return }
    for j in 0..<12 {
      let seed = Float(j)*2.39996
      let dir = V(cos(seed),0,sin(seed))
      let tangent = cross(dir,V(0,1,0))
      let out = (0.12 + (0.7+0.21*sin(seed*7))*t) * size
      let height = (2.4+1.6*cos(seed*6)) * size * t*(1-t)
      let mid = p + out*dir + V(0,height,0)
      let f = size * (0.05 + 0.025*cos(seed)) * (1-t)
      let axis = f * (dir + V(0,1.72-2.11*t,0))
      let wide = (0.53 + 0.23*sin(t*11+seed))*f*tangent
      ink.strip([mid-axis,mid,mid+axis], [.zero,wide,.zero], tint, 1)
      if !dust {
        ink.strip([mid-axis,mid,mid+axis], [.zero,-wide*0.51,.zero], C(1,1,1,0.85), 1)
      }
    }
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard active && !quiet else { return }
    let frost = C(0.55,0.93,1,0.83)
    let now = Float(state.tick % 4096) * (2 * .pi / 4096)
    let at = V(center.x,0.074,center.y)
    if let strike {
      spray(&ink, at: V(strike.point.x,0.05,strike.point.y),
            t: Float(state.tick &- strike.tick)/24, size: 0.62, dust: false, tint: frost)
    }
    if phase == IceGive || phase == IcePlunge || phase == IceImpact {
      let rock = state.map != IceGymMap && state.map != IceGymBelow
      let t = phase == IceImpact ? elapsed/12 : phase == IceGive ? elapsed/44 : (elapsed+21)/44
      spray(&ink, at: at, t: t, size: 1.21, dust: rock, tint: rock ? C(1,0.79,0.5,0.75) : frost)
    }
    for cell in floor {
      let x = Float(cell.x), z = Float(cell.z)
      if cell.kind == IceSheet {
        let a = max(0, sin(now*21 + x*1.91 + z*4.29) - 0.96)*22
        if a > 0 {
          let p = V(x+0.29,0.023,z-0.29)
          let u = V(0.086,0,0)*a, v = V(0,0.04,-0.116)*a
          let tint = C(0.94,1,1,a)
          ink.strip([p-u,p,p+u], [.zero,v*0.2,.zero], tint, 1)
          ink.strip([p-v,p,p+v], [.zero,u*0.26,.zero], tint, 1)
        }
      }
      if cell.kind == IceChute {
        for i in 0..<4 {
          let offset = now*23 + 0.24*z + 0.38*Float(i)
          let u = offset - floorf(offset)
          let p = V(x-0.36+0.24*Float(i),-0.045,z+0.68*(u-0.5))
          let r = V(0.035,0,0)
          ink.strip([p-V(0,0,0.14),p,p+V(0,0,0.14)], [.zero,r,.zero], frost, 1)
        }
      }
    }
    if phase == IceUnlock {
      for i in 0..<2 {
        let t = Self.ease(4,30,elapsed - 9*Float(i))
        let p = at - V(0,0,Float(i) + t + 0.48)
        let u = V(0.47,0,0)
        let tint = C(1,0.76,0.34,sin(t * .pi)*0.9)
        ink.strip([p-u,p,p+u], [.zero,V(0,0,0.139),.zero], tint, 1)
        spray(&ink, at: p, t: t, size: 0.72, dust: false, tint: frost)
      }
    }
  }
}
