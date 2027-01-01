import CoreGraphics
import Foundation
import ImageIO

/// Static ink layers only. All type, foil, highlights and animation stay live.
/// An owner is scoped to one mounted game. A different overlay cannot reuse
/// cached images from a previous launch.
nonisolated final class PrintedArt {
  enum Plate: String, CaseIterable {
    case cardA = "card-a"
    case cardB = "card-b"
    case awardA = "award-a"
    case awardB = "award-b"
    case sealA = "seal-a"
    case sealB = "seal-b"
    case crest
    case badge1 = "badge-1"
    case badge2 = "badge-2"
    case badge3 = "badge-3"
    case badge4 = "badge-4"
    case badge5 = "badge-5"
    case badge6 = "badge-6"
    case badge7 = "badge-7"
    case badge8 = "badge-8"

    static let badges: [Self] = [
      .badge1, .badge2, .badge3, .badge4, .badge5, .badge6, .badge7, .badge8,
    ]

    var path: String { "paper/" + rawValue + ".png" }

    var frame: CGRect {
      switch self {
      case .cardA, .cardB: CGRect(x: 304, y: 0, width: 336, height: 336)
      case .awardA, .awardB: CGRect(x: -72, y: -90, width: 144, height: 144)
      case .crest, .sealA, .sealB: CGRect(x: -20, y: -20, width: 40, height: 40)
      default: CGRect(x: -24, y: -24, width: 48, height: 48)
      }
    }

    var side: Int { Int(frame.width) * 5 }

    /// Verify the print can be decoded and has both ink and clear margins.
    /// A valid PNG can still be an empty layer or an opaque square.
    func hasInk(_ data: Data) -> Bool {
      let n = 64
      guard let cg = image(data),
        let mask = CGContext(
          data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue),
        let bytes = mask.data?.assumingMemoryBound(to: UInt8.self)
      else { return false }
      mask.clear(CGRect(x: 0, y: 0, width: n, height: n))
      mask.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
      var visible = false
      var clear = false
      for i in stride(from: 3, to: n * n * 4, by: 4) {
        visible = visible || bytes[i] > 16
        clear = clear || bytes[i] == 0
        if visible && clear { return true }
      }
      return false
    }

    func image(_ bytes: Data) -> CGImage? {
      guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
        CGImageSourceGetCount(source) == 1,
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
        image.width == side, image.height == side,
        CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
      else { return nil }
      return image
    }
  }

  private let root: URL
  private let cache = NSCache<NSString, CGImage>()

  init(root: URL) {
    self.root = root
    cache.totalCostLimit = 16 << 20
  }

  private func image(_ plate: Plate) -> CGImage? {
    let key = plate.rawValue as NSString
    if let hit = cache.object(forKey: key) { return hit }
    guard
      let bytes = try? Data(
        contentsOf: root.appendingPathComponent(plate.path), options: .mappedIfSafe),
      let image = plate.image(bytes)
    else { return nil }
    cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
    return image
  }

  func draw(_ plate: Plate, in c: CGContext) {
    guard let image = image(plate) else { return }
    let box = plate.frame
    c.saveGState()
    c.interpolationQuality = .high
    c.translateBy(x: box.minX, y: box.maxY)
    c.scaleBy(x: 1, y: -1)
    c.draw(image, in: CGRect(origin: .zero, size: box.size))
    c.restoreGState()
  }
}
