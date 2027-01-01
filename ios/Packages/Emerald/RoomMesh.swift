import Foundation
import simd

// The domestic tileset, in tile-centred coordinates. Multi-cell furniture
// is placed once from the complete motif. Walkable overhangs and shadows
// stay on the floor. Neither the door nor any actor comes from a template.
private typealias P = SIMD3<Float>
private let oak = P(0.49,0.211,0.082), walnut = P(0.163,0.063,0.052)
private let trim = P(0.78,0.414,0.145), brass = P(0.99,0.665,0.211)
private let cream = P(1.08,0.91,0.602), ink = P(0.049,0.039,0.075)
private let teal = P(0.049,0.321,0.332), clay = P(0.75,0.184,0.094)
private let jade = P(0.122,0.52,0.42), sky = P(0.35,0.86,1.1)

struct RoomMesh {
  var ground, props: TerrainMesh.Batch

  init(_ window: MapWindow, site: TerrainCartridge.Site) throws {
    guard TerrainCartridge.Site.cottages.contains(site), let map = window.maps[site],
      window.maps.count == 1, map.links.isEmpty, (3...32).contains(map.width),
      (3...32).contains(map.height), window.field.origins[map.id] == Point(0,0)
    else { throw TerrainError("unsupported room window") }
    let w = Float(map.width), h = Float(map.height)
    let center = P((w-1)*0.5, 0, (h-1)*0.5)
    ground = TerrainMesh.Batch(center)
    props = TerrainMesh.Batch(center)
    let field = window.field.cells
    func code(_ p: Point) -> Int {
      field[p] == nil ? -1 : window.code(site, point: p)
    }
    let portals = Set(map.exits.map(\.point))
    guard portals == Set(field.compactMap { $1.kind == .threshold ? $0 : nil }),
      map.actors.allSatisfy({ field[$0]?.collision == 0 })
    else { throw TerrainError("room exits or actors obstructed") }

    // The exposed edge of a wall row defines the depth of the room.
    let front = field.keys.filter { field[$0]?.kind == .wall && field[$0+Point(0,1)]?.collision == 0 && field[$0+Point(0,1)]?.kind != .threshold }
    guard let row = front.map(\.z).min(), front.allSatisfy({ $0.z == row }) else {
      throw TerrainError("unrecognized wall profile")
    }
    let back = Float(row), depth = h - back - 0.5
    ground.slab(P(center.x,-0.17,back + depth*0.5), P(w+0.24,0.28,depth+0.26),walnut)
    ground.slab(P(center.x,-0.087,back + depth*0.5),P(w+0.31,0.082,depth+0.29),trim)
    for side: Float in [-0.55, w-0.45] {
      props.slab(P(side,0.093,back + depth*0.5),P(0.16,0.33,depth),oak)
      props.slab(P(side,0.247,back + depth*0.5),P(0.18,0.048,depth),trim)
      props.slab(P(side,1.20,back),P(0.2,2.5,0.5),walnut)
    }
    for p in field.keys.sorted() {
      let key = code(p), x = Float(p.x), z = Float(p.z)
      let c = P(x,0,z)
      if p.z < row { continue }
      if p.z == row {
        props.wall(c, key, above: code(p+Point(0,-1)))
        if key == 0x2f6 { ground.mat(c, key) }
        continue
      }
      ground.mat(c, key)
      switch key {
      case 0x24e:
        let top = code(p+Point(1,0))
        guard [0x24f,0x25f].contains(top), code(p+Point(0,1)) == 0x256,
          code(p+Point(1,1)) == 0x257 else { throw TerrainError("incomplete tea table") }
        let center = c + P(0.5, 0, 0.5)
        ground.oval(center + P(0, 0.016, 0), 0.924, 0.915, P(0.28, 0.302, 0.104))
        props.table(center, glass: top == 0x25f)
      case 0x2b3:
        ground.oval(c + P(0, 0.015, 0), 0.39, 0.35, P(0.265, 0.28, 0.095))
        props.vase(c, height: 0.89, dye: p.x.isMultiple(of: 2) ? teal : clay)
      case 0x2ae, 0x30e:
        guard code(p+Point(1,0)) == key+1 else { throw TerrainError("incomplete cabinet") }
        ground.patch(c + P(0.5, 0.015, 0.05), 1.88, 0.73, P(0.294, 0.323, 0.116))
        props.cabinet(c + P(0.5, 0, 0), key)
      case 0x244, 0x259:
        // The cartridge allows standing on the cushions.
        ground.slab(c+P(0,0.026,0),P(0.77,0.047,0.75),clay,round:0.115)
        ground.slab(c + P(0, 0.052, 0), P(0.69, 0.019, 0.67), brass, round: 0.115)
        let seat = c + P(0, 0.0635, 0)
        let u = P(0.16, 0, 0)
        let v = P(0, 0, 0.16)
        ground.quad(seat - u, seat + v, seat + u, seat - v, clay)
        ground.patch(seat + P(0, 0.002, 0), 0.085, 0.085, cream)
        for x: Float in [-0.25, 0.25] {
          for z: Float in [-0.25, 0.25] {
            ground.patch(seat + P(x, 0, z), 0.045, 0.045, clay)
          }
        }
      case 0x2d6:
        for i in 0..<4 {
          let u = Float(i)*3.92 + x
          ground.slab(c+P(0.27*cos(u),0.014,0.28*sin(u)),P(0.086,0.026,0.062),oak)
        }
      default: break
      }
    }
  }
}

private extension TerrainMesh.Batch {
  // Sharp joinery for fine trim. Cabinet tops and seats have radiused
  // corners and rolled shoulders to pick up a thin rim of skylight.
  mutating func slab(_ c: P, _ size: P, _ dye: P, round: Float = 0) {
    let x = P(size.x*0.5,0,0), y = P(0,size.y*0.5,0), z = P(0,0,size.z*0.5)
    if round <= 0 {
      for (a,b,d) in [(x,y,z),(z,y,-x),(x,-z,y)] {
        quad(c+d-a-b,c+d+a-b,c+d+a+b,c+d-a+b,dye)
        quad(c-d-a+b,c-d+a+b,c-d+a-b,c-d-a-b,dye*0.89)
      }
      return
    }
    let r = min(round,x.x*0.9,z.z*0.9), rim = min(r*0.55,y.y*0.8)
    var ring = [P]()
    for (i,corner) in [x+z,z-x,-x-z,x-z].enumerated() {
      for j in 0...3 {
        let a = Float(3*i+j) * (.pi/6)
        ring.append(P(copysign(x.x-r,corner.x) + r*cos(a),0,copysign(z.z-r,corner.z)+r*sin(a)))
      }
    }
    for i in ring.indices {
      let a = ring[i], b = ring[(i+1)%ring.count]
      let high = c+y, lip = high-P(0,rim,0)
      let inset = P(1-rim/x.x,1,1-rim/z.z)
      quad(c-y+a,lip+a,lip+b,c-y+b,dye*0.93)
      quad(lip+a,high+a*inset,high+b*inset,lip+b,dye*1.08)
      triangle(high,high+b*inset,high+a*inset,dye)
    }
  }

  // Single faces for inlay, cloth and painted contact shadows.
  mutating func patch(_ c: P, _ width: Float, _ depth: Float, _ dye: P) {
    let x = P(width * 0.5, 0, 0)
    let z = P(0, 0, depth * 0.5)
    quad(c - x - z, c - x + z, c + x + z, c + x - z, dye)
  }

  mutating func oval(_ c: P, _ rx: Float, _ rz: Float, _ dye: P) {
    func rim(_ i: Int) -> P {
      let a = Float(i) * (.pi / 6)
      return c + P(rx * cos(a), 0, rz * sin(a))
    }
    for i in 1..<11 { triangle(rim(0), rim(i + 1), rim(i), dye) }
  }

  // Breadboard ends, pegged corners and grain cut short at the joints.
  mutating func boards(_ c: P, _ depth: Float) {
    for side: Float in [-1, 1] {
      patch(c + P(side * 0.825, 0, 0), 0.122, depth, oak)
      for end: Float in [-1, 1] {
        patch(c + P(side * 0.825, 0.003, end * (depth * 0.5 - 0.074)), 0.045, 0.045, walnut)
      }
    }
    let count = depth > 1 ? 6 : 3
    let pitch = depth / Float(count)
    for i in 0..<count {
      let p = c + P(0, 0, (Float(i) + 0.5) * pitch - depth * 0.5)
      patch(p, 1.49, pitch - 0.018, oak * (i % 2 == 0 ? 1.16 : 1.32))
      let a = p + P(-0.68, 0.003, 0.037 * cos(Float(i) * 3))
      triangle(a, a + P(0.21, 0, 0.024), a + P(0.57, 0, 0), oak)
    }
  }

  mutating func mat(_ c: P, _ key: Int) {
    let wood = [0x318,0x31b,0x320,0x323,0x210,0x211,0x2f6].contains(key)
    let dye = wood ? oak : P(0.50,0.594,0.235)
    let bands = wood ? 4 : 12
    for i in 0..<bands {
      let f = (Float(i)+0.5)/Float(bands)
      let grain = 0.97+0.061*cos(c.x*1.34+c.z*0.33+f*39.2)
      let x = P(0.5,0,0), z = P(0,0,0.5/Float(bands))
      let p = c+P(0,0,f-0.5)
      quad(p-x-z,p-x+z,p+x+z,p+x-z,dye*grain)
    }
    if !wood {
      slab(c+P(0,0.004,-0.458),P(1,0.008,0.082),teal*0.53)
      slab(c+P(0,0.009,-0.44),P(1,0.004,0.018),brass)
      if Int(c.x+c.z).isMultiple(of:2) {
        slab(c+P(-0.48,0.003,0.041),P(0.036,0.006,0.918),teal*0.67)
      }
    } else if key == 0x210 || key == 0x211 {
      slab(c+P(0,0.011,0),P(1,0.02,0.94),brass)
      slab(c+P(0,0.025,0),P(1,0.017,0.837),teal)
      for i in -1...1 {
        let m = c+P(Float(i)*0.32,0.036,0)
        let x = P(0.125,0,0), z = P(0,0,0.19)
        quad(m-x,m+z,m+x,m-z,jade)
      }
    } else {
      for i in 0...3 { slab(c+P(0,0.003,Float(i)*0.25-0.49),P(1,0.006,0.017),walnut) }
    }
  }

  mutating func wall(_ c: P, _ key: Int, above: Int) {
    if key == 0x2f6 {
      // Keep the tunnel floor open. The dark reveal is behind the exit.
      slab(c+P(0,1.14,-0.44),P(1.02,2.3,0.08),ink*0.4)
      for side: Float in [-1,1] {
        slab(c+P(0.51*side,0.98,0.13),P(0.16,1.97,0.38),walnut)
        slab(c+P(0.51*side,1.01,0.34),P(0.10,1.97,0.065),oak)
      }
      slab(c+P(0,2.12,0),P(1.34,0.41,0.64),walnut)
      for i in 0...7 {
        let t = Float(i)*Float.pi/7
        slab(c+P(0.52*cos(t),1.75+0.35*sin(t),0.34),P(0.235,0.24,0.17),
             i%2 == 0 ? P(0.43,0.278,0.187) : P(0.59,0.409,0.237),round:0.05)
      }
      return
    }
    slab(c+P(0,1.16,-0.1),P(1,2.34,0.41),P(0.941,0.61,0.26))
    slab(c+P(0,0.26,0.11),P(1,0.54,0.17),oak)
    for y: Float in [0.065,0.55,2.19] {
      slab(c+P(0,y,0.14),P(1,0.085,0.18),walnut)
      slab(c+P(0,y+0.054,0.205),P(1,0.024,0.069),trim)
    }
    // Recessed dado panels and a shaded edge under the picture rail.
    let panel = c + P(0, 0.302, 0.198)
    let x = P(0.43, 0, 0)
    let y = P(0, 0.159, 0)
    quad(panel - x - y, panel + x - y, panel + x + y, panel - x + y, walnut)
    let inset = panel + P(0, -0.004, 0.004)
    let u = P(0.395, 0, 0)
    let v = P(0, 0.128, 0)
    quad(inset - u - v, inset + u - v, inset + u + v, inset - u + v, oak * 1.19)
    let shade = c + P(0, 2.145, 0.108)
    let edge = P(0.5, 0, 0)
    let drop = P(0, 0.073, 0)
    quad(shade - edge - drop, shade + edge - drop, shade + edge, shade - edge, trim)
    if above == 0x217 {
      let center = c+P(0,1.37,0.151)
      for i in 0..<24 {
        let a = Float(i)*(.pi/12), b = Float(i+1)*(.pi/12)
        let p = P(cos(a),sin(a),0), q = P(cos(b),sin(b),0)
        let lip = center + P(0, 0, 0.049)
        triangle(center,center+0.315*p,center+0.315*q,sky*(1+0.28*p.y))
        quad(center + p * 0.315, lip + p * 0.343, lip + q * 0.343, center + q * 0.315, brass)
        quad(lip + p * 0.343, lip + p * 0.394, lip + q * 0.394, lip + q * 0.343, walnut)
        quad(lip + p * 0.394, center + p * 0.416, center + q * 0.416, lip + q * 0.394, oak)
      }
      slab(center + P(0, -0.447, 0.082), P(0.94, 0.072, 0.223), oak)
      slab(center + P(0, -0.408, 0.098), P(0.95, 0.027, 0.234), trim)
      slab(center+P(0,0,0.031),P(0.742,0.046,0.053),trim)
      slab(center+P(0,0,0.031),P(0.046,0.742,0.053),trim)
    } else if [0x2eb,0x2ec,0x2f5,0x2f7].contains(key) {
      slab(c+P(0,1.21,0.16),P(0.16,2.43,0.31),oak)
      slab(c+P(0,1.19,0.32),P(0.032,2.37,0.021),trim)
    } else if key == 0x2a0 || key == 0x21e {
      slab(c+P(0,0.65,0.32),P(0.8,1.3,0.57),walnut,round:0.06)
      slab(c + P(0, 1.26, 0.32), P(0.85, 0.075, 0.635), trim)
      patch(c + P(0, 1.301, 0.32), 0.71, 0.49, oak)
      for i in 0..<4 {
        let p = c+P(0,0.19+Float(i)*0.29,0.62)
        slab(p,P(0.70,0.245,0.062),oak)
        slab(p + P(0, 0, 0.033), P(0.594, 0.156, 0.023), oak * 1.27)
        slab(p+P(0,0,0.046),P(0.14,0.055,0.057),brass)
      }
    } else if key == 0x2b9 || key == 0x2c6 {
      cabinet(c + P(0.5, 0, 0.216), key)
    }
  }

  mutating func table(_ c: P, glass: Bool) {
    for x: Float in [-0.73,0.73] {
      for z: Float in [-0.73,0.73] {
        let p = c+P(x,0.355,z)
        slab(p,P(0.167,0.71,0.167),walnut,round:0.037)
        slab(p-P(0,0.24,0),P(0.186,0.083,0.186),trim)
      }
    }
    slab(c+P(0,0.621,0),P(1.77,0.15,1.76),walnut,round:0.1)
    slab(c+P(0,0.69,0),P(1.88,0.06,1.87),trim,round:0.12)
    slab(c+P(0,0.742,0),P(1.9,0.094,1.89),oak,round:0.12)
    boards(c + P(0, 0.791, 0), 1.75)
    slab(c + P(-0.22, 0.8, 0), P(0.67, 0.013, 1.89), teal)
    for z: Float in [-0.84,0.84] {
      slab(c + P(-0.22, 0.81, z), P(0.67, 0.01, 0.049), brass)
    }
    for side: Float in [-1, 1] {
      patch(c + P(-0.22 + side * 0.283, 0.808, 0), 0.023, 1.61, jade)
      for i in -2...2 {
        let p = c + P(-0.22 + Float(i) * 0.107, 0.809, side * 0.72)
        let x = P(0.05, 0, 0)
        let z = P(0, 0, 0.063)
        quad(p - x, p + z, p + x, p - z, cream)
      }
    }
    oval(c + P(-0.24, 0.808, -0.22), 0.226, 0.19, teal * 0.47)
    oval(c + P(-0.17, 0.808, 0.32), 0.134, 0.11, teal * 0.47)
    vase(c + P(-0.24, 0.809, -0.22), height: 0.48, dye: glass ? jade : cream)
    vase(c + P(-0.17, 0.809, 0.32), height: 0.23, dye: glass ? sky : clay)
    if glass {
      // Graduated flutes on a lined tray beside the finished vessel.
      let tray = c + P(0.454, 0.812, -0.383)
      slab(tray, P(0.542, 0.033, 0.712), walnut)
      patch(tray + P(0, 0.019, 0), 0.48, 0.644, teal * 0.46)
      for (i, dye) in [jade, sky, clay].enumerated() {
        let length = 0.59 - Float(i) * 0.092
        let p = tray + P(Float(i - 1) * 0.15, 0.067, 0.284 - length * 0.5)
        slab(p, P(0.091, 0.082, length), dye)
        patch(p + P(-0.017, 0.043, 0), 0.022, length, cream)
        for z: Float in [-0.085, 0.085] {
          patch(p + P(0, 0.046, z), 0.093, 0.032, brass)
        }
      }
      oval(c + P(0.45, 0.796, 0.413), 0.205, 0.163, walnut)
      vase(c + P(0.45, 0.797, 0.413), height: 0.38, dye: clay)
    } else {
      // An open field notebook with a spiral shell study.
      let book = c + P(0.483, 0.817, 0.18)
      slab(book, P(0.688, 0.042, 0.596), walnut)
      for side: Float in [-1, 1] {
        slab(book + P(0.157 * side, 0.043, 0), P(0.301, 0.054, 0.54), cream)
      }
      for i in -2...2 {
        patch(book + P(0.15, 0.072, Float(i) * 0.073), i == 2 ? 0.12 : 0.214, 0.021, oak)
      }
      func spiral(_ i: Int, _ offset: Float) -> P {
        let a = Float(i) * 0.61
        let r = 0.017 + 0.005 * Float(i) + offset
        return book + P(-0.156 + r * cos(a), 0.073, r * sin(a) * 1.35)
      }
      for i in 0..<18 {
        quad(spiral(i, 0), spiral(i + 1, 0), spiral(i + 1, 0.022), spiral(i, 0.022), walnut)
      }
    }
  }

  mutating func cabinet(_ c: P, _ key: Int) {
    let books = key == 0x2ae || key == 0x2b9
    let h: Float = books ? 1.65 : 1.26
    slab(c+P(0,h*0.5,0),P(1.83,h,0.58),walnut,round:0.052)
    slab(c+P(0,h,0),P(1.94,0.085,0.76),trim,round:0.048)
    boards(c + P(0, h + 0.045, 0), 0.611)
    slab(c + P(0, h - 0.082, 0.311), P(1.865, 0.071, 0.109), oak)
    slab(c + P(0, 0.073, 0.307), P(1.86, 0.088, 0.093), oak)
    for i in 0...2 {
      let x = Float(i-1)*0.88
      slab(c+P(x,h*0.53,0.301),P(0.076,h*0.88,0.095),oak)
    }
    for x: Float in [-0.435,0.435] {
      slab(c+P(x,0.278,0.302),P(0.776,0.315,0.075),oak,round:0.032)
      slab(c+P(x,0.287,0.367),P(0.138,0.073,0.076),brass)
    }
    if books {
      let colors = [teal,clay,cream,jade,walnut,trim]
      for i in 0...1 {
        let y = 0.54+Float(i)*0.53
        slab(c+P(0,y,0.28),P(1.82,0.075,0.184),trim)
        for j in 0..<12 {
          let x = Float(j%6)*0.129 + (j < 6 ? -0.766 : 0.115)
          let height = Float(0.32)+Float((j*2+i)%5)*0.027
          let p = c+P(x,y+0.037+height*0.5,0.313)
          slab(p,P(0.115,height,0.106),colors[(j*5+i)%colors.count])
          let band = p + P(0, -0.076, 0.056)
          let u = P(0.049, 0, 0)
          let v = P(0, 0.019, 0)
          quad(band - u - v, band + u - v, band + u + v, band - u + v, brass)
        }
      }
    } else {
      for x: Float in [-0.438,0.438] {
        let p = c+P(x,0.845,0.30)
        slab(p,P(0.803,0.686,0.059),teal*0.54)
        let pane = p + P(0, -0.231, 0.035)
        slab(pane + P(0, 0.221, 0), P(0.736, 0.526, 0.016), teal)
        slab(pane, P(0.761, 0.048, 0.09), trim)
        if key == 0x30e {
          // Both halves of the freestanding rock display are inspectable.
          specimen(pane + P(-0.091, 0.024, 0.012), x < 0 ? 0.39 : 0.31, x < 0 ? clay : sky)
          specimen(pane + P(0.166, 0.024, 0.012), 0.205, x < 0 ? brass : jade)
        } else {
          for side: Float in [-1, 1] {
            // Shallow relief keeps the bottles behind the glass.
            let foot = pane + P(side * 0.159, 0.024, 0.016)
            let dye = x * side < 0 ? jade : sky
            let belly = foot + P(0, 0.146, 0.031)
            let neck = foot + P(0, side < 0 ? 0.287 : 0.205, 0)
            let u = P(0.082, 0, 0)
            let v = P(0.124, 0, 0)
            let w = P(0.05, 0, 0)
            quad(foot - u, foot + u, belly + v, belly - v, dye * 0.81)
            quad(belly - v, belly + v, neck + w, neck - w, dye * 1.18)
            slab(neck + P(0, 0.034, 0), P(0.116, 0.07, 0.032), brass)
          }
        }
        for i: Float in [0.052, 0.153] {
          let a = p + P(i, 0.066, 0.101)
          let b = a + P(0.153, 0.163, 0)
          let strip = P(i < 0.1 ? 0.053 : 0.026, 0, 0)
          quad(a, a + strip, b + strip, b, sky * 1.52)
        }
      }
    }
  }

  mutating func specimen(_ p: P, _ size: Float, _ dye: P) {
    let a = p + P(-0.46, 0, 0) * size
    let b = p + P(0.43, 0, 0) * size
    let l = p + P(-0.53, 0.61, 0) * size
    let r = p + P(0.43, 0.72, 0) * size
    let tip = p + P(-0.13, 1, 0) * size
    let ridge = p + P(-0.065, 0.58, 0.116) * size
    triangle(a, b, ridge, dye * 0.71)
    triangle(a, ridge, l, dye)
    triangle(l, ridge, tip, cream)
    triangle(tip, ridge, r, dye * 1.4)
    triangle(ridge, b, r, dye * 0.51)
  }

  // Revolve a glaze profile. The narrow highlight and ochre band follow
  // the shoulders, leaving a recessed dark mouth inside the lip.
  mutating func vase(_ c: P, height: Float, dye: P) {
    let profile: [(Float, Float, P)] = [
      (0,0.278,walnut),(0.08,0.324,dye*0.7),(0.25,0.396,dye),
      (0.49,0.437,dye),(0.61,0.427,brass),(0.66,0.406,dye),
      (0.79,0.301,dye),(0.872,0.252,dye),(0.913,0.308,cream),
      (1, 0.308, brass), (1, 0.239, walnut), (0.911, 0.239, ink),
    ]
    // Smaller tabletop pots need fewer facets for the same apparent curve.
    let sides = height < 0.5 ? 14 : 20
    let step = 2 * Float.pi / Float(sides)
    for i in 0..<sides {
      let angle = Float(i) * step
      let a = P(cos(angle), 0, sin(angle))
      let b = P(cos(angle + step), 0, sin(angle + step))
      func point(_ axis: P, _ index: Int) -> P {
        let (y,r,_) = profile[index]
        return c + (axis*r+P(0,y,0))*height
      }
      for j in 0..<(profile.count-1) {
        let gloss: Float = i == sides * 3 / 10 && (2...6).contains(j) ? 1.43 : 1
        quad(point(a,j),point(a,j+1),point(b,j+1),point(b,j),profile[j].2*gloss)
      }
      let end = profile.count-1
      triangle(c+P(0,0.911*height,0),point(b,end),point(a,end),ink)
    }
  }
}
