import UIKit

/// The switch for screens with no place to join, such as the bag or the party.
/// The old view opens from the middle in cartridge-sized cells and is gone in a
/// third of a second. It is one snapshot under a tiny mask; nothing stays behind.
final class TransformCurtain {
  private let cover: UIView
  private static let steps = 16

  init?(over view: UIView) {
    guard view.window != nil, let cover = view.snapshotView(afterScreenUpdates: false) else { return nil }
    cover.frame = view.bounds
    cover.isUserInteractionEnabled = false
    view.addSubview(cover)
    self.cover = cover
  }
  /// Call once the new side has been laid out underneath.
  func open() {
    let cover = cover
    if UIAccessibility.isReduceMotionEnabled {
      UIView.animate(withDuration: 0.22) { cover.alpha = 0 } completion: { _ in cover.removeFromSuperview() }
      return
    }
    let size = cover.bounds.size
    let cell = max(size.width, size.height) / 72
    let columns = Int((size.width / cell).rounded(.up)), rows = Int((size.height / cell).rounded(.up))
    let mask = CALayer()
    mask.frame = CGRect(x: 0, y: 0, width: CGFloat(columns) * cell, height: CGFloat(rows) * cell)
    mask.magnificationFilter = .nearest
    let frames = (0..<Self.steps).compactMap { Self.mask(columns, rows, Float($0) / Float(Self.steps - 1)) }
    mask.contents = frames.last
    cover.layer.mask = mask
    let run = CAKeyframeAnimation(keyPath: "contents")
    run.values = frames
    run.calculationMode = .discrete
    run.duration = 0.34
    run.timingFunction = CAMediaTimingFunction(name: .easeOut)
    CATransaction.begin()
    CATransaction.setCompletionBlock { cover.removeFromSuperview() }
    mask.add(run, forKey: nil)
    CATransaction.commit()
  }
  private static func mask(_ w: Int, _ h: Int, _ t: Float) -> CGImage? {
    let order: [Float] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    let reach = 0.5 * hypot(Float(w), Float(h))
    for y in 0..<h {
      for x in 0..<w {
        let d = hypot(Float(x) + 0.5 - Float(w) / 2, Float(y) + 0.5 - Float(h) / 2) / reach
        if d * 0.72 + order[(y & 3) * 4 + (x & 3)] / 16 * 0.26 > t * 1.02 {
          for i in 0..<4 { bytes[(y * w + x) * 4 + i] = 255 }
        }
      }
    }
    guard let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
    return CGImage(
      width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data,
      decode: nil, shouldInterpolate: false, intent: .defaultIntent)
  }
}
