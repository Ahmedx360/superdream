import Foundation

/// Optional vector artwork in the mounted generation. Distances are measured on
/// a unit sphere for enamel, in world units on courts and in radii on the HUD.
nonisolated struct Markings: Decodable {
  static let file = "paper/markings.json"
  static let byteLimit = 16 * 1024

  struct Seal: Decodable {
    struct Stroke: Decodable {
      let line: SIMD3<Double>?  // inner radius, outer radius, angle in radians
      let arc: SIMD3<Double>?  // radius, start and end in radians
    }
    let width: Double
    let strokes: [Stroke]
  }

  private struct Coat: Decodable {
    struct Spot: Decodable {
      let color, normal: SIMD3<Float>
      let fade: SIMD2<Float>
    }
    struct Stripe: Decodable {
      let color: SIMD3<Float>?  // nil retains the model pigment
      let limits: SIMD4<Float>
      let start: SIMD2<Float>?
    }
    struct Print: Decodable {
      let color: SIMD3<Float>
      let y, edge, end: Float
      let rect, line: SIMD4<Float>
    }
    let base: SIMD3<Float>
    let spot: Spot?
    let stripe: Stripe?
    let print: Print?
  }

  private struct Inlay: Decodable {
    let fill: SIMD4<Float>
    let rim: SIMD2<Float>?
    let wires: SIMD4<Float>?
    let positive, negative: SIMD3<Float>
  }

  private struct Marquetry: Decodable {
    let edge, rings, inlay: SIMD4<Float>
    let pin: Float
  }

  private let version: Int
  private let coats: [Coat?]?
  private let canopy, turbine: Inlay?
  private let balance: Marquetry?
  private let plaque: [SIMD2<Float>]?
  let seal: Seal?

  static func decode(_ bytes: Data) throws -> Self {
    let invalid = CocoaError(.fileReadCorruptFile)
    guard bytes.count <= byteLimit else { throw invalid }
    let art = try JSONDecoder().decode(Self.self, from: bytes)
    guard art.version == 1, (art.coats?.count ?? 0) <= 3 else { throw invalid }
    for coat in art.coats ?? [] {
      guard let coat else { continue }
      if let spot = coat.spot {
        guard (spot.normal * spot.normal).sum() > 0.0001, spot.fade.x < spot.fade.y
        else { throw invalid }
      }
      if let stripe = coat.stripe {
        let v = stripe.limits
        guard v.x < v.y, v.y <= v.w, v.w < v.z else { throw invalid }
        if let p = stripe.start, p.x >= p.y { throw invalid }
      }
      if let p = coat.print, p.edge < 0.0001 || p.rect.z <= 0 || p.rect.w <= 0 || p.line.w <= 0 {
        throw invalid
      }
    }
    if let a = art.canopy, a.rim == nil || a.wires != nil { throw invalid }
    if let a = art.turbine, a.wires == nil || a.rim != nil { throw invalid }
    if let p = art.plaque {
      guard (3...8).contains(p.count) else { throw invalid }
      for i in p.indices {
        let d = p[i] - p[(i + 1) % p.count]
        guard (d * d).sum() > 0.000001 else { throw invalid }
      }
    }
    if let seal = art.seal {
      guard (0.001...0.5).contains(seal.width), (1...32).contains(seal.strokes.count) else {
        throw invalid
      }
      for step in seal.strokes {
        guard (step.line == nil) != (step.arc == nil), let s = step.line ?? step.arc,
          (0...1).contains(s.x), abs(s.z) <= 16,
          step.line == nil ? abs(s.y) <= 16 : (0...1).contains(s.y)
        else { throw invalid }
      }
    }
    for row in art.uniforms where row.min() < -8 || row.max() > 8 { throw invalid }
    return art
  }

  // Only validated, finite values get packed. No arbitrary offsets are
  // consumed by Metal. See marks::Sheet for the corresponding layout.
  var uniforms: [SIMD4<Float>] {
    typealias Row = SIMD4<Float>
    var rows = [Row]()
    rows.reserveCapacity(50)
    for i in 0..<3 {
      guard let coats, i < coats.count, let c = coats[i] else {
        rows += Array(repeating: .zero, count: 10)
        continue
      }
      rows.append(Row(c.base, 1))
      let spot = c.spot
      let stripe = c.stripe
      let p = c.print
      rows.append(Row(spot?.color ?? .zero, spot?.fade.x ?? 0))
      rows.append(Row(spot?.normal ?? .zero, spot?.fade.y ?? 0))
      rows.append(Row(stripe?.color ?? .zero, stripe?.color == nil ? 0 : 1))
      rows.append(stripe?.limits ?? .zero)
      rows.append(Row(lowHalf: stripe?.start ?? .zero, highHalf: .zero))
      rows.append(Row(p?.color ?? .zero, p?.edge ?? 0))
      rows.append(p?.rect ?? .zero)
      rows.append(p?.line ?? .zero)
      rows.append(Row(p?.y ?? 0, p?.end ?? 0, 0, 0))
    }
    for a in [canopy, turbine] {
      rows.append(a?.fill ?? .zero)
      rows.append(a?.wires ?? Row(lowHalf: a?.rim ?? .zero, highHalf: .zero))
      rows.append(Row(a?.positive ?? .zero, a == nil ? 0 : 1))
      rows.append(Row(a?.negative ?? .zero, 0))
    }
    rows.append(balance?.edge ?? .zero)
    rows.append(balance?.rings ?? .zero)
    rows.append(balance?.inlay ?? .zero)
    rows.append(Row(balance?.pin ?? 0, 0, 0, balance == nil ? 0 : 1))
    for i in 0..<8 {
      guard let plaque, i < plaque.count else {
        rows.append(.zero)
        continue
      }
      rows.append(Row(plaque[i].x, plaque[i].y, i == 0 ? Float(plaque.count) : 0, 0))
    }
    assert(rows.count == 50)
    return rows
  }

  private static func load(_ root: URL) -> Self? {
    guard let handle = try? FileHandle(forReadingFrom: root.appendingPathComponent(file)) else {
      return nil
    }
    defer { try? handle.close() }
    guard let bytes = try? handle.read(upToCount: byteLimit + 1) else { return nil }
    return try? decode(bytes)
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
