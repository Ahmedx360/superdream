import simd

// The cartridge's truck task determines every phase. No independently
// advancing timer, so a mid-ride suspend can restore the exact suspension.
struct MovingTruck {
  static let map: Int32 = 0x2819
  var frame: Int32 = -1
  private func ramp(_ start: Int32, _ end: Int32) -> Float {
    let u = min(1, max(0, Float(frame - start) / Float(end - start)))
    return u * u * (3 - 2 * u)
  }
  var opacity: Float { frame < 0 ? 1 : ramp(0, 68) }

  func apply(_ turf: inout BattleInk.Turf, quiet: Bool) {
    guard frame >= 0 else { return }
    let t = Float(frame)
    // Braking covers the last stretch at decreasing speed. The truck
    // faces west, so the road moves right underneath its stationary deck.
    let travel = max(0, 595 - t)
    let distance = travel < 74 ? travel * travel / 148 : travel - 37
    let rough = ramp(86, 123) * (1 - ramp(527, 617))
    let stop = max(0, t - 585)
    let rebound = sin(stop * 0.172) * exp(-stop / 15)
    let heave = rough * (sin(t * 0.155) * 0.029 + sin(t * 0.49) * 0.008)
    let brake = ramp(541, 579) * (1 - ramp(579, 617))
    let roll = heave * 0.24 + 0.018 * brake - 0.012 * rebound
    let sway = rough * sin(t * 0.119) * 0.018 - 0.073 * brake + 0.088 * rebound
    // Material IDs 20–26 are local to the truck pack. A separate marker
    // keeps this independent from all field contacts and battle impulses.
    turf.direction = SIMD4(0, 0, -25, 0)
    turf.tracks.0 = quiet ? .zero : SIMD4(-distance * 0.012, heave + 0.04 * rebound, roll, sway)
    turf.tracks.1 = SIMD4(ramp(742, 852), ramp(779, 861), t, rough)
  }
}
