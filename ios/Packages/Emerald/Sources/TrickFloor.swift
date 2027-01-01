import simd

extension TrickFloor {
  // The workshop pack already supplies the brass studs and wooden rings.
  // Paint the bank and direction on their upper faces, above the bevels.
  func draw(_ ink: inout BattleInk, field: Follow, quiet: Bool) {
    guard field.width == 15, field.height == 22 else { return }
    typealias V = SIMD3<Float>
    typealias C = SIMD4<Float>
    if map == TrickIce {
      guard sliding, !quiet else { return }
      let yaw = Pose.angle(field.face)
      let forward = V(sin(yaw), 0, cos(yaw))
      let across = V(forward.z, 0, -forward.x)
      let feet = V(field.position.x, 0.036, field.position.y)
      for side: Float in [-1, 1] {
        let p = feet + across * (0.115 * side)
        ink.strip(
          [p - forward * 0.79, p - forward * 0.23, p],
          [across * 0.01, across * 0.061, across * 0.028], C(0.5, 0.89, 1, 0.76), 1)
      }
      return
    }
    guard map == TrickWheels else { return }
    let cells = field.cells
    func tile(_ i: Int) -> Int { Int(cells[i] & 0xfff) }
    // The slide begins with a facing lock. Action 148 precedes the first pixel.
    // Use the moving sprite, never elapsed time since the switch was pressed.
    var travel: Float = phase == OrbitTurn ? 1 : 0
    if phase == OrbitSlide {
      travel = 1
      for a in field.others where (0..<15).contains(a.tx) && (0..<22).contains(a.tz) {
        let code = tile(Int(a.tz * 15 + a.tx)) - 0x298
        guard code >= 0, code / 8 + 1 == bank, code % 8 < 4 else { continue }
        if a.action == 148 { travel = 0 }
        if (8...11).contains(a.action) { travel = a.phase }
      }
    }
    for i in cells.indices {
      let code = tile(i)
      guard (0x298...0x2b4).contains(code) else { continue }
      let button = code % 8 == 4
      if !button {
        guard code % 8 == 1, i % 15 < 14, i / 15 < 21,
          tile(i + 1) == code + 1, tile(i + 15) == code - 1, tile(i + 16) == code + 2
        else { continue }
      }
      let group = (code - 0x298) / 8 + 1
      let active = group == bank
      let tint = OrbitGym.colors[group].glow
      let point = V2(Float(i % 15), Float(i / 15)) + V2(repeating: button ? 0 : 0.5)
      let center = V(point.x, button ? 0.105 : 0.056, point.y)
      let radius: Float = button ? 0.31 : 0.75
      let width: Float = button ? 0.047 : 0.065
      let shift: Float = active && !quiet ? travel * .pi / 2 : 0
      for quarter in 0..<4 {
        let angle = Float(quarter) * .pi / 2 - shift
        var points = [V]()
        var widths = [V]()
        for j in 0...8 {
          let a = angle + 0.64 - 0.15 * Float(j)
          let radial = V(cos(a), 0, sin(a))
          points.append(center + radius * radial)
          let tip: Float = button ? 1 : (j == 8 ? 0.06 : j == 7 ? 2 : 0.67)
          widths.append(radial * (width * tip))
        }
        ink.strip(points, widths, tint, 0)
        if active {
          ink.strip(points, widths.map { $0 * 1.9 }, C(1, 0.89, 0.61, 0.94), 1)
        }
      }
    }
  }
}
