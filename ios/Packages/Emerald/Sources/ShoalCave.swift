import simd

// Small world-space accents on the registered cave floor. Keep the facets
// still in reduced motion, including the glint on the lip of each shell.
enum ShoalCave {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>

  static func draw(_ ink: inout BattleInk, field: EmeraldProfile, time: Double, quiet: Bool) {
    guard field.depositCount > 0, shoalRoom(field.mapID) else { return }
    let phase = Float(time.truncatingRemainder(dividingBy: 4)) * (.pi / 2)
    for site in field.deposits.prefix(field.depositCount) {
      let root = V(Float(site.x), 0.035, Float(site.z))
      let gleam = quiet ? 0 : max(0, sin(phase + root.x + root.z * 2))
      let pearl = C(1, 0.92, 0.71, 1)
      let edge = C(0.09, 0.16, 0.22, 1)
      let peak: V
      if site.shell {
        // A scallop, with a dark underside and alternating flutes.
        let hinge = root + V(0, 0.025, 0.19)
        var tip = hinge
        for i in 0...14 {
          let a = Float(i - 7) * 0.15
          let flute = i.isMultiple(of: 2)
          let rim = hinge + V(0.4 * sin(a), flute ? 0.21 : 0.3, -0.35 * cos(a))
          if i > 0 {
            let shade = flute ? C(0.76, 0.26, 0.19, 1) : C(1, 0.52, 0.27, 1)
            let lip = V(0, 0.032, 0)
            ink.quad(hinge, hinge, rim, tip, edge, shade)
            ink.quad(tip, rim, rim + lip, tip + lip, shade, pearl)
            ink.quad(tip, rim, rim - lip * 3, tip - lip * 3, shade, edge)
          }
          tip = rim
        }
        peak = root + V(0, 0.36, -0.15)
      } else {
        // Split halite crystals with blue shadow planes.
        for i in -1...1 {
          let side = Float(i)
          let base = root + V(side * 0.17, 0, abs(side) * 0.08)
          let top = base + V(side * 0.09, i == 0 ? 0.47 : 0.26, -0.055)
          let u = V(0.115, 0, 0.048)
          let v = V(-0.048, 0, 0.115)
          let ice = C(0.61, 0.91, 1, 1)
          ink.quad(base - u, base + v, top + v, top - u, edge, ice)
          ink.quad(base + v, base + u, top + u, top + v, edge, C(0.21, 0.54, 0.72, 1))
          ink.quad(top - u, top + v, top + u, top - v, ice, pearl)
        }
        peak = root + V(0, 0.47, -0.055)
      }
      let ray = 0.14 * gleam * gleam * gleam
      if ray > 0.01 {
        let x = V(ray, 0, 0)
        let y = V(0, ray, 0)
        ink.quad(peak - x, peak + y * 0.18, peak + x, peak - y * 0.18, pearl, pearl)
        ink.quad(peak - y, peak + x * 0.18, peak + y, peak - x * 0.18, pearl, pearl)
      }
    }
  }
}
