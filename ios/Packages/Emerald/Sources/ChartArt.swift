import CoreGraphics
import Foundation

// Optional artwork in an immutable generation. Geometry only, in chart coordinates.
nonisolated struct ChartArt: Decodable {
  static let file = "paper/charts.json"
  static let byteLimit = 16 * 1024

  private let version: Int
  let mainland, shore, inlet, spur: [CGFloat]
  let islands, reefs, woods, peaks, lagoon: [[CGFloat]]
  let seaColumn, laneRows: Int
  // Each lane gives a fixed row or column and an inclusive range of edge starts.
  let horizontal, vertical: [[Int]]

  static func decode(_ data: Data) throws -> Self {
    let invalid = CocoaError(.fileReadCorruptFile)
    guard data.count <= byteLimit else { throw invalid }
    let art = try JSONDecoder().decode(Self.self, from: data)
    func polygon(_ p: [CGFloat], _ width: CGFloat, _ height: CGFloat) -> Bool {
      (6...256).contains(p.count) && p.count.isMultiple(of: 2)
        && stride(from: 0, to: p.count, by: 2).allSatisfy {
          (-2...width).contains(p[$0]) && (-2...height).contains(p[$0 + 1])
        }
    }
    func marks(_ rows: [[CGFloat]], _ size: Int) -> Bool {
      (1...32).contains(rows.count)
        && rows.allSatisfy {
          $0.count == size && (-2...29).contains($0[0]) && (-2...16).contains($0[1])
            && $0.dropFirst(2).allSatisfy { $0 > 0 && $0 <= 3 }
        }
    }
    func lanes(_ rows: [[Int]], _ width: Int, _ height: Int) -> Bool {
      (1...16).contains(rows.count)
        && rows.allSatisfy {
          $0.count == 3 && (0..<height).contains($0[0])
            && 0 <= $0[1] && $0[1] <= $0[2] && $0[2] < width
        }
    }
    guard art.version == 1, polygon(art.mainland, 29, 16),
      (1...16).contains(art.islands.count),
      art.islands.allSatisfy({ polygon($0, 29, 16) }),
      marks(art.reefs, 4), marks(art.woods, 3), marks(art.peaks, 3),
      art.lagoon.count == 2, marks(art.lagoon, 4),
      polygon(art.shore, 160, 112), polygon(art.inlet, 160, 112),
      (0..<28).contains(art.seaColumn), (1...15).contains(art.laneRows),
      lanes(art.horizontal, 28, 15), lanes(art.vertical, 15, 28),
      art.spur.count == 4, art.spur.allSatisfy({ (0...27).contains($0) }),
      art.spur[1] <= 14, art.spur[3] <= 14
    else { throw invalid }
    return art
  }
}

extension ChartArt {
  private static func load(_ root: URL) -> Self? {
    guard let handle = try? FileHandle(forReadingFrom: root.appendingPathComponent(file)) else {
      return nil
    }
    defer { try? handle.close() }
    guard let data = try? handle.read(upToCount: byteLimit + 1) else { return nil }
    return try? decode(data)
  }

  #if EMERALD_PACKAGE
    private static let cache = GenerationValue(load)
    static var current: Self? { cache.value(at: content) }
  #elseif targetEnvironment(macCatalyst)
    static let current = load(content)
  #else
    static let current: Self? = nil
  #endif
}
