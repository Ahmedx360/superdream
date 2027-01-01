import simd

/// BPEE owns the footprint, the inventory and the two warp cells. Only
/// the wind and the short interval between footfall and departure live here.
struct AshField {
  static let map = Int32(AshFieldMap)
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>

  private(set) var state = AshFieldState()
  private(set) var active = false
  private var green = [UInt32](repeating: 0, count: Int(AshPatchCount))
  private var wind: Float = 0
  private var entry: (tick: UInt32, count: UInt16, sack: Bool, direction: V2)?
  struct Lift {
    let point, direction: V2
    let tick: UInt32
    let collected: Bool
    var departure: (tick: UInt32, direction: V2)?
  }
  private(set) var lifts = [Lift]()

  // Sample alongside gates.sample, after FieldHandoff's frozen frames.
  // Reconciliation may advance up to three GBA frames in a sample.
  mutating func sample(map: Int32) {
    var next = AshFieldState()
    guard map == Self.map, ashFieldRead(&next, &green) else {
      if active { self = AshField() }
      return
    }
    let previous = state
    state = next
    let dt = next.tick &- previous.tick
    let strength: Float = next.weather == 7 ? 1 : 0
    if active && dt == 0 { return }
    guard active, dt <= 3 else {
      active = true
      entry = nil
      lifts.removeAll(keepingCapacity: true)
      wind = strength
      return
    }
    wind += (strength - wind) * (0.065 * Float(dt))
    lifts.removeAll { next.tick &- ($0.departure?.tick ?? $0.tick) >= 28 }

    let point = V2(Float(next.x), Float(next.z))
    let old = V2(Float(previous.x), Float(previous.z))
    let stride = V2(Float(next.dx), Float(next.dz))
    if point != old {
      entry = nil
      guard point - old == stride else {
        lifts.removeAll(keepingCapacity: true)
        return
      }
      // A fresh tuft can shed a second, low wake behind the heel, once.
      // Retracing old green squares, turning or standing never re-arms it.
      if let i = lifts.indices.last, lifts[i].point == old, lifts[i].departure == nil,
        previous.tile == AshGreen {
        lifts[i].departure = (next.tick, stride)
      }
      if next.tile == AshCovered {
        entry = (next.tick, previous.count, previous.sack, stride)
      }
      return
    }
    guard let entry else { return }
    if (stride == .zero && !next.shedding) || next.tick &- entry.tick > 8 {
      self.entry = nil
      return
    }
    guard next.tile != AshCovered else { return }
    self.entry = nil
    guard previous.tile == AshCovered, next.shedding else { return }
    // A bare boot still brushes powder off the blades. Only a real
    // VAR_ASH_GATHER_COUNT increment earns the amber thread to the sack.
    let credit = entry.sack && next.sack && Int(next.count) == Int(entry.count) + 1
    lifts.append(Lift(point: point, direction: entry.direction, tick: next.tick, collected: credit))
  }

  // After follow.reset, before follow.advance. These are floor warps,
  // not the blocked workshop door. Keep even a mid-visit change in sync.
  func sync(_ follow: inout Follow) {
    guard active, follow.width == 100, follow.height == 20, follow.cells.count == 2000 else { return }
    follow.cells[12*100+41] = state.west
    follow.cells[5*100+88] = state.east
    follow.doors.removeAll { $0 == V2(41,12) || $0 == V2(88,5) }
  }

  // drawScene's region loop, after draw.action.z = 1, both passes. Pass
  // nil for a connected preview. No edits to the mapped mesh or Draw ABI.
  static func prepare(_ field: AshField?, x: Float, z: Float, flags: inout SIMD4<UInt32>,
                      action: inout C, expression: inout C, quiet: Bool) -> Bool {
    let tag = flags.x
    switch tag {
    case 1131...1134:
      let site = tag <= 1132 ? AshWest : AshEast
      flags.x = 0
      return (Int(field?.state.cave ?? 0) == site) == (tag % 2 == 0)
    case 1130:
      guard flags.w == 0 else { return false }
      flags.x = 6
      guard let field, field.active, x >= 0, x < 100, z >= 0, z < 20 else { return true }
      let bits = field.green[(Int(z)/5)*20 + Int(x)/5]
      // Each half of the 25-bit mask fits exactly in a float.
      expression = C(Float(bits & 32767), Float(bits >> 15), field.angle, quiet ? 0 : field.wind)
      action.w = -113
      action.x = 25
      if !quiet, let pulse = field.lifts.last {
        let delta = pulse.point - V2(x,z)
        let age = field.state.tick &- pulse.tick
        if age < 7 && abs(delta.x) <= 2 && abs(delta.y) <= 2 {
          action.x = delta.x + 2 + (delta.y + 2) * 5
          action.y = Float(age) / 7
        }
      }
      return true
    default: return true
    }
  }

  private var angle: Float { Float(state.tick % 4096) * (2 * .pi / 4096) }

  func draw(_ ink: inout BattleInk, hero: V2, quiet: Bool) {
    guard active, !quiet else { return }
    if wind > 0.01 { breeze(&ink, near: hero) }
    for lift in lifts {
      let age = Float(state.tick &- lift.tick)
      if age < 23 { brush(&ink, lift, age, hero) }
      if let departure = lift.departure {
        plume(&ink, lift.point, departure.direction, Float(state.tick &- departure.tick))
      }
    }
  }

  // World-anchored gusts. Each ribbon follows the same path as the last
  // few grains in its slipstream. Fade before wrapping or changing cells.
  private func breeze(_ ink: inout BattleInk, near hero: V2) {
    let cell = min(16, max(2, Int(floor(hero.x / 6))))
    for band in max(2,cell-2)...min(16,cell+2) {
      for j in 0..<6 {
        let seed = Float(band * 7 + j) * 2.39996
        let phase = Float(state.tick % 4096) * Float(14 + j) / 4096 + 1.63 * seed
        let t = phase - floor(phase)
        let x = Float(band * 6) + 7 * (1 - t) + 1.13 * sin(3 * seed)
        let z = 1.8 + Float(j) * 2.38 + sin(seed) + 0.88 * t
        let d = distance(hero, V2(x,z))
        guard d < 8, x > 14, x < 94 else { continue }
        let a = min(1, min(8-d, x-14, 94-x) * 0.5) * sin(.pi*t) * wind
        let h = 0.51 + 1.32 * (1 + sin(2 * seed)) + 0.16 * sin(4 * .pi * t)
        let gust = V(x,h,z)
        let along = V(1,0,-0.14)
        let up = V(0,1,-0.42)
        func point(_ u: Float) -> V {
          gust + along*u + up*(0.091 * sin(4*u + seed + 8*t))
        }
        if j % 2 == 0 {
          let line = (0...6).map { point(Float($0)*0.23) }
          let widths = (0...6).map { up * (0.038 * sin(Float($0) * .pi / 6)) }
          ink.strip(line, widths, C(0.8,0.86,1,0.29*a), 1)
        }
        for k in 0..<3 {
          let s = seed + Float(k)*2.1
          let p = point(Float(k)*0.35) + up*(0.084*sin(s+12*t))
          let w = along * (0.037 + 0.013*cos(s))
          let v = up * (0.008 + 0.016*abs(sin(s+13*t)))
          ink.quad(p-w,p-v,p+w,p+v,C(0.47,0.43,0.58,a),C(1,0.96,0.81,a))
        }
      }
    }
  }

  // At contact the powder lifts off the silver edge, fans out, then falls.
  // Credited grains curl to the moving hip on a shorter, warmer arc.
  private func brush(_ ink: inout BattleInk, _ lift: Lift, _ age: Float, _ hero: V2) {
    let base = V(lift.point.x,0.32,lift.point.y)
    let forward = V(lift.direction.x,0,lift.direction.y)
    let side = V(forward.z,0,-forward.x)
    for i in 0..<16 {
      let t = (age - Float(i%5)) / Float(14 + i%6)
      guard t > 0, t < 1 else { continue }
      let seed = Float(i)*2.39996 + base.x*1.7 + base.z
      let radial = V(cos(seed),0,sin(seed))
      let collected = lift.collected && i%3 == 0
      let start = base + radial * (0.17 + 0.09*cos(2*seed))
      var p = start + (radial*0.48 - forward*0.21)*t
      let arch = 4*t*(1-t)
      p.y += (0.27 + 0.16*sin(seed*3))*arch - 0.22*t*t
      if collected {
        let target = V(hero.x,0.77,hero.y) + side*0.23 - forward*0.17
        let pull = t*t*(3-2*t)
        let curl = side*(0.25 + 0.12*sin(seed)) - forward*0.22
        p = start + (target-start)*pull + (curl + V(0,0.6,0))*arch
      }
      let alpha = min(1,5*t,4*(1-t))
      let spin = seed + t*7
      let edge = V(cos(spin),sin(spin),-0.48*sin(spin)) * (collected ? 0.086 : 0.059)
      let fold = V(-edge.y,edge.x,-0.48*edge.x)*0.43
      let tint = collected ? C(1,0.51,0.083,alpha) : C(0.51,0.47,0.67,alpha)
      ink.quad(p-edge,p-fold,p+edge,p+fold,tint,C(1,0.97,0.85,alpha))
      if collected {
        ink.strip([p-edge,p,p+edge], [.zero,fold*2,.zero], C(1,0.74,0.26,alpha*0.63), 1)
      }
    }
  }

  // A low eddy behind the departing heel. The heavy side rolls back
  // toward the grass as the fine edge peels away to the west.
  private func plume(_ ink: inout BattleInk, _ point: V2, _ direction: V2, _ age: Float) {
    let origin = V(point.x,0.29,point.y)
    let back = V(-direction.x,0,-direction.y)
    let up = V(0,1,-0.51)
    for i in 0..<7 {
      let t = (age - Float(i%4)) / Float(20 + i%6)
      guard t > 0, t < 1 else { continue }
      let seed = Float(i)*2.4 + origin.x + origin.z
      let drift = V(cos(seed),0,sin(seed)) * (0.13 + 0.31*t)
      let center = origin + drift + back*(0.37*t) - V(0.4*t*t,0,0)
      let p = center + up*(0.12 + (0.61+0.19*cos(seed))*t*(2-t))
      let radius = 0.105 + 0.32*t
      let u = V(radius,0,0), v = up*(radius*0.68)
      let opacity = 0.67 * sin(.pi*t) * (1-t*t)
      // Use the field's rolling-density brush. The lower edge takes
      // blue shadow while the top catches the warm light of the kiln.
      func grain(_ x: Float, _ y: Float) -> BattleInk.Vertex {
        let tint = y > 0 ? C(1,0.93,0.8,opacity) : C(0.47,0.43,0.61,opacity)
        return .init(position: p+u*x+v*y, color: tint, brush: C(x,y,11,seed+2.1*t))
      }
      let a = grain(-1,-1), b = grain(1,-1), c = grain(1,1), d = grain(-1,1)
      ink.vertices.append(contentsOf: [a,b,c,c,d,a])
      ink.strip([p-u,p+v,p+u], [.zero,v*0.43,.zero], C(1,0.94,0.83,opacity*0.53), 1)
    }
  }
}
