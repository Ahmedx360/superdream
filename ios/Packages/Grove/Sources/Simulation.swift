import simd

// Pixel coordinates relative to the center of the cartridge display.
struct GardenState {
  var bee = SIMD2<Int>.zero
  var flower = SIMD2<Int>(34, 26)
  var position: Point { Point(bee) / 24 }
  var target: Point { Point(flower) / 24 }

  func keys(toward point: Point?) -> Int32 {
    guard let point else { return 0 }
    let delta = point - Point(bee)
    let h = delta.x > 0.5 ? 16 : delta.x < -0.5 ? 32 : 0
    let v = delta.y > 0.5 ? 128 : delta.y < -0.5 ? 64 : 0
    return Int32(h | v)
  }

  // Standalone graphics sample. The cartridge package replaces this function
  // with an actual frame of the independently assembled homebrew game.
  mutating func step(_ input: Int32) {
    if input & 16 != 0 { bee.x = min(44, bee.x + 1) }
    if input & 32 != 0 { bee.x = max(-44, bee.x - 1) }
    if input & 64 != 0 { bee.y = max(-36, bee.y - 1) }
    if input & 128 != 0 { bee.y = min(36, bee.y + 1) }
    if abs(bee.x - flower.x) <= 8 && abs(bee.y - flower.y) <= 8 {
      flower = SIMD2(flower.y > 0 ? flower.x : -flower.x, -flower.y)
    }
  }
}
