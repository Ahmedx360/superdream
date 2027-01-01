import Metal

// Sample after handoff.hold so the outgoing field keeps its own pool of
// light through a fade. Each fresh sample comes entirely from the core.
struct DojoLight {
  static let map = Int32(DojoLightMap)
  private(set) var state: DojoLightState?

  mutating func sample(map: Int32) {
    var live = DojoLightState()
    state = dojoLightRequired(map) && dojoLightRead(&live) && live.map == map ? live : nil
  }

  // In EmeraldProfile's field guard use this in place of the Gym-only check.
  // An inconsistent header on a dark floor must fall back to Original.
  func available(on map: Int32) -> Bool {
    if let state { return state.map == map }
    return !dojoLightRequired(map)
  }

  var revealing: Bool { state?.revealing == true }

  // On the field, use this clear colour outside the cave mesh. Alpha zero
  // keeps the indoor lens from tracing the far wall through the darkness.
  var caveBackdrop: MTLClearColor? {
    guard let state, state.map != Self.map, state.radiusPixels < Float(DojoLightClear) else {
      return nil
    }
    return MTLClearColorMake(Double(DOJO_INK_R), Double(DOJO_INK_G), Double(DOJO_INK_B), 0)
  }

  // Follow the rendered hero through fractional steps and camera pans.
  // Both caves and the Gym use Frame.dojo in tiles.
  func uniform(hero: SIMD2<Float>?) -> SIMD4<Float> {
    guard let hero, let state, state.radiusPixels < Float(DojoLightClear) else { return .zero }
    // HM05 stops at 4.5 tiles with the same opaque outer darkness. Only
    // the leader's reveal reaches the smooth release across the frustum.
    let t = max(0, (state.radiusPixels - 120) / (Float(DojoLightClear) - 120))
    return SIMD4(hero.x, hero.y, state.radiusPixels / 16, 1 - t * t * (3 - 2 * t))
  }
}
