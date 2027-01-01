import Foundation
import simd

/// The raised ground behind jump-down ledges, as ledgeLand.mjs built it.
/// Presentation only: the cartridge knows nothing of it.
struct LedgeRelief: Decodable {
  let rate: Int
  /// x + z * width of every tile that rises, then (rate + 1)² heights each.
  let tiles: [Int]
  let heights: Data

  func height(_ p: V2, width: Int) -> Float {
    let x = Int(p.x.rounded()), z = Int(p.y.rounded())
    guard x >= 0, x < width, z >= 0, let k = tiles.firstIndex(of: x + z * width) else { return 0 }
    let n = rate + 1, u = (p.x - Float(x) + 0.5) * Float(rate), v = (p.y - Float(z) + 0.5) * Float(rate)
    let i = min(rate - 1, max(0, Int(u))), j = min(rate - 1, max(0, Int(v)))
    guard heights.count >= (k + 1) * n * n else { return 0 }
    func at(_ i: Int, _ j: Int) -> Float { Float(heights[heights.startIndex + k * n * n + j * n + i]) / 255 }
    let a = u - Float(i), b = v - Float(j)
    return (at(i, j) * (1 - a) + at(i + 1, j) * a) * (1 - b) + (at(i, j + 1) * (1 - a) + at(i + 1, j + 1) * a) * b
  }
}

extension Pose {
  /// How high the ground lies under this actor. Someone in the air over a lip
  /// travels from the ground they left to the ground they will land on.
  func ground(_ height: (V2) -> Float) -> Float {
    guard leap.z >= 0 else { return height(position) }
    let way = V2(leap.x, leap.y)
    let from = height(position - way * (2 * leap.z)), to = height(position + way * (2 * (1 - leap.z)))
    return from + (to - from) * leap.z
  }
}

extension RegionStream {
  /// Height of the ground at a point of the current map, neighbours included.
  func ground(_ p: V2) -> Float {
    for part in loaded {
      guard let relief = part.map.relief else { continue }
      let q = p - part.offset
      if q.x > -0.5, q.y > -0.5, q.x < Float(part.map.width) - 0.5, q.y < Float(part.map.height) - 0.5 {
        return relief.height(q, width: part.map.width)
      }
    }
    return 0
  }
}
