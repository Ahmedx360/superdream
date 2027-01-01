import Metal
import UIKit

/// The cartridge's small pictures, redrawn with smooth edges at the size a real reel or wheel needs.
/// Fit contours to the live palette rather than enlarging the stair steps of the source grid.
enum ArcadeArt {
  static func smooth(_ pixels: Data, side: Int, to size: Int, spread: Float = 0.68) -> [UInt8] {
    let source = pixels.withUnsafeBytes { Array($0.bindMemory(to: UInt32.self)) }
    guard source.count == side * side else { return [UInt8](repeating: 0, count: size * size * 4) }
    var palette = [UInt32]()
    var index = [Int](repeating: 0, count: source.count)
    for (i, raw) in source.enumerated() {
      let c = raw >> 24 < 128 ? 0 : raw | 0xFF00_0000
      if let k = palette.firstIndex(of: c) {
        index[i] = k
      } else {
        index[i] = palette.count
        palette.append(c)
      }
    }
    func channel(_ c: UInt32, _ n: Int) -> Float { Float(c >> UInt32(8 * n) & 255) }
    let count = palette.count
    // Colours close to each other are shades of one thing and may run together.
    var kin = [Float](repeating: 0, count: count * count)
    var dark = [Float](repeating: 1, count: count)
    for a in 0..<count {
      if palette[a] != 0,
        channel(palette[a], 0) + channel(palette[a], 1) + channel(palette[a], 2) < 190
      {
        dark[a] = 1.12
      }
      for b in 0..<count where palette[a] != 0 && palette[b] != 0 {
        let d = (0..<3).reduce(Float(0)) {
          $0 + pow(channel(palette[a], $1) - channel(palette[b], $1), 2)
        }.squareRoot()
        kin[a * count + b] = max(0, 1 - d / 95)
      }
    }
    // A single-pixel eye or glint needs a smaller brush than the contour around it. Score
    // isolated marks separately. Neighbouring pixels on a long stroke get no such boost.
    let border = palette.firstIndex { c in
      (0..<3).allSatisfy { channel(c, $0) > 231 }
    }
    let ink = dark.firstIndex { $0 > 1 }
    let sticker = side == 16 && border != nil && ink != nil
    let clear = palette.firstIndex(of: 0)
    var gain = [Float](repeating: 1, count: source.count)
    let original = index
    for i in original.indices where original[i] != clear {
      let x = i % side
      let y = i / side
      var same = 0
      var touchingInk = 0
      for v in max(0, y - 1)...min(side - 1, y + 1) {
        for u in max(0, x - 1)...min(side - 1, x + 1) {
          let neighbor = original[v * side + u]
          if neighbor == original[i] { same += 1 }
          if neighbor == ink { touchingInk += 1 }
        }
      }
      if sticker {
        let c = palette[index[i]]
        let r = channel(c, 0)
        let g = channel(c, 1)
        let b = channel(c, 2)
        if let ink, index[i] != border, index[i] != ink, touchingInk >= 2,
          max(r, g, b) - min(r, g, b) <= 30
        {
          // A grey bridge between two dark strokes is partial coverage.
          // Preserve it as such instead of enlarging it into a grey dot.
          index[i] = ink
          gain[i] = 0.64
        } else {
          gain[i] = same == 1 ? 1.65 : same == 2 ? 1.21 : 1
        }
      } else if spread > 0.6 {
        gain[i] = same == 1 ? 2.95 : same == 2 ? 1.65 : 1
      }
    }

    // The kernel is separable and identical on the two axes. Precompute it once. Sample
    // transparently past the edge so an ear at the edge of the tile stays rounded.
    let fine = 2
    let big = size * fine
    var kernels = [[(Int, Float, Float)]]()
    for i in 0..<big {
      let pos = (Float(i) + 0.5) / Float(big) * Float(side) - 0.5
      let center = Int(pos.rounded())
      var taps = [(Int, Float, Float)]()
      var total: Float = 0
      var area: Float = 0
      for j in (center - 3)...(center + 3) {
        let d = (Float(j) - pos) / spread
        let w = exp(-0.5 * d * d)
        let contour = sticker ? exp(-0.5 * d * d * 0.50) : w
        total += w
        area += contour
        if j >= 0 && j < side { taps.append((j, w, contour)) }
      }
      kernels.append(taps.map { ($0.0, $0.1 / total, $0.2 / area) })
    }
    var large = [Float](repeating: 0, count: size * size * 4)
    var weight = [Float](repeating: 0, count: count)
    for y in 0..<big {
      for x in 0..<big {
        for i in 0..<count { weight[i] = 0 }
        var silhouette: Float = 0
        for (v, fy, ay) in kernels[y] {
          for (u, fx, ax) in kernels[x] {
            let i = v * side + u
            let k = index[i]
            if k == clear { continue }
            let w = fx * fy
            weight[k] += w * gain[i]
            if !sticker || k != border { silhouette += ax * ay }
          }
        }
        guard silhouette >= (sticker ? 0.19 : 0.46) else { continue }
        var best = 0
        var top: Float = -1
        for i in 0..<count where weight[i] * dark[i] > top {
          (best, top) = (i, weight[i] * dark[i])
        }
        // The tiny badges have a paper rim. Use two contours of the *same* field for
        // the rim and the ink so their separation is uniform, even at diagonal strokes.
        if sticker, let border, silhouette < 0.45 {
          best = border
          weight[border] = max(weight[border], 0.6)
        } else if sticker, let ink, silhouette < 0.68, weight[ink] > 0.06 {
          best = ink
        }
        var sum = SIMD4<Float>.zero
        for i in 0..<count where kin[best * count + i] > 0 {
          let w = weight[i] * kin[best * count + i]
          let c = palette[i]
          sum += SIMD4(channel(c, 0), channel(c, 1), channel(c, 2), 1) * w
        }
        let at = (y / fine * size + x / fine) * 4
        for k in 0..<3 { large[at + k] += sum[k] / sum.w }
        large[at + 3] += 255
      }
    }
    let share = 1 / Float(fine * fine)
    return large.map { UInt8(min(255, max(0, $0 * share + 0.5))) }  // premultiplied
  }

  static let cell = 256
  /// A sheet of 8 x 4 cells with mipmaps.
  static func sheet(_ device: MTLDevice, _ cells: [Int: [UInt8]], cell: Int = cell) -> MTLTexture? {
    let d = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba8Unorm_srgb, width: cell * 8, height: cell * 4, mipmapped: true)
    d.mipmapLevelCount = 6
    d.usage = .shaderRead
    guard let texture = device.makeTexture(descriptor: d) else { return nil }
    let empty = [UInt8](repeating: 0, count: cell * cell * 4)
    for i in 0..<32 {
      var level = cells[i] ?? empty
      var size = cell
      // Every cell shrinks on its own, so neighbours never bleed into each other.
      for m in 0..<6 {
        level.withUnsafeBytes {
          texture.replace(
            region: MTLRegionMake2D(i % 8 * size, i / 8 * size, size, size), mipmapLevel: m,
            withBytes: $0.baseAddress!, bytesPerRow: size * 4)
        }
        let half = size / 2
        var next = [UInt8](repeating: 0, count: half * half * 4)
        for y in 0..<half {
          for x in 0..<half {
            for c in 0..<4 {
              let a = (2 * y * size + 2 * x) * 4 + c
              next[(y * half + x) * 4 + c] = UInt8(
                (Int(level[a]) + Int(level[a + 4]) + Int(level[a + size * 4])
                  + Int(level[a + size * 4 + 4]) + 2) / 4)
            }
          }
        }
        (level, size) = (next, half)
      }
    }
    return texture
  }

  enum Word: Int, CaseIterable {
    case one, two, three, credit, payout, info, quit, bet, max, spin, balls, times3, times4, times6,
      times12, spent
    var text: String {
      [
        "1", "2", "3", "CREDIT", "PAYOUT", "INFO", "QUIT", "BET 1", "MAX BET", "SPIN", "BALLS",
        "×3", "×4", "×6", "×12", "–",
      ][rawValue]
    }
  }
  /// The lettering on the machines, engraved once.
  static func lettering(_ device: MTLDevice, cabinet: Bool = false) -> MTLTexture? {
    let side = 320
    var cells = [Int: [UInt8]]()
    for word in Word.allCases {
      let numeral = word.rawValue < 3
      var bytes = [UInt8](repeating: 0, count: side * side * 4)
      bytes.withUnsafeMutableBytes { raw in
        guard
          let c = CGContext(
            data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        c.translateBy(x: 0, y: CGFloat(side))
        c.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(c)
        let point: CGFloat
        let face: String
        if cabinet {
          point = numeral ? 211 : word == .max ? 68 : 78
          face = "AvenirNextCondensed-HeavyItalic"
        } else {
          point = numeral ? 200 : 78
          face = "AvenirNextCondensed-Bold"
        }
        let font =
          UIFont(name: face, size: point) ?? UIFont.systemFont(ofSize: point, weight: .bold)
        let text = NSAttributedString(
          string: word.text,
          attributes: [
            .font: font, .foregroundColor: UIColor.white, .kern: numeral ? 0 : 4,
          ])
        let size = text.size()
        text.draw(
          at: CGPoint(x: (CGFloat(side) - size.width) / 2, y: (CGFloat(side) - size.height) / 2))
        UIGraphicsPopContext()
      }
      cells[word.rawValue] = bytes
    }
    return sheet(device, cells, cell: side)
  }
}
