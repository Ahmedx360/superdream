import Foundation

/// Flat vector cels. The package owns every pivot, transform and animation clock.
/// Packs can only change the paint inside the fixed slots.
nonisolated struct OpeningArt: Decodable {
  static let file = "opening.json"
  static let byteLimit = 512 * 1024

  enum Cel: String, CaseIterable {
    case titleBody, titleFin, titleScale, titleFace, emblem
    case token, companion, hostBody, hostFace, hostBlink, hostHand
    case explorerABody, explorerAFace, explorerABlink
    case explorerBBody, explorerBFace, explorerBBlink
  }

  struct Stroke: Decodable {
    enum Kind: String, Decodable { case poly, curve, oval }
    let kind: Kind
    let color: Int
    let points: [CGFloat]
    let edge: CGFloat
    let alpha: CGFloat?
    let mirror: Bool?

    fileprivate var valid: Bool {
      guard (0...0xffffff).contains(color), (0...12).contains(edge),
        (0...1).contains(alpha ?? 1), points.count <= 160,
        points.allSatisfy({ abs($0) <= 512 })
      else { return false }
      switch kind {
      case .poly: return points.count >= 6 && points.count.isMultiple(of: 2)
      case .curve: return points.count >= 6 && points.count % 4 == 2
      case .oval: return points.count == 4 && points[2] > 0 && points[3] > 0
      }
    }
  }

  // Validate the legacy format for already installed packs, without
  // exposing obsolete labels to the painter or accessibility.
  private let heading, title, subtitle, studio: String?
  private let version: Int
  private let cels: [String: [Stroke]]

  subscript(_ cel: Cel) -> [Stroke] { cels[cel.rawValue] ?? [] }

  static func decode(_ data: Data) throws -> OpeningArt {
    let invalid = CocoaError(.fileReadCorruptFile)
    guard data.count <= byteLimit else { throw invalid }
    let art = try JSONDecoder().decode(Self.self, from: data)
    guard art.cels.count == Cel.allCases.count else { throw invalid }
    let labels = [art.heading, art.title, art.subtitle, art.studio].compactMap { $0 }
    if art.version == 1 {
      guard labels.count == 4, (2...10).contains(art.studio?.count ?? 0),
        labels.allSatisfy({ text in
          (1...24).contains(text.utf8.count)
            && text.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains)
            && text.unicodeScalars.allSatisfy {
              CharacterSet.alphanumerics.contains($0) || " .’-".unicodeScalars.contains($0)
            }
        })
      else { throw invalid }
    } else if art.version != 2 || !labels.isEmpty {
      throw invalid
    }
    for cel in Cel.allCases {
      let strokes = art[cel]
      guard (1...150).contains(strokes.count), strokes.allSatisfy(\.valid),
        strokes.contains(where: { ($0.alpha ?? 1) > 0 })
      else { throw invalid }
    }
    return art
  }

  static func load(from root: URL) throws -> OpeningArt {
    let url = root.appendingPathComponent(file)
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    return try decode(handle.read(upToCount: byteLimit + 1) ?? Data())
  }
}
