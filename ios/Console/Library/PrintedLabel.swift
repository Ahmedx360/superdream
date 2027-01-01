import CoreGraphics
import CoreText
import Foundation
import Metal
import UIKit

/// The lettering of every screen around the game: Helvetica Neue, as printed on a cartridge and its box.
enum Lettering {
  static func font(_ size: CGFloat, medium: Bool = true) -> CTFont {
    let name = medium ? "HelveticaNeue-Medium" : "HelveticaNeue"
    let f = CTFontCreateWithName(name as CFString, size, nil)
    if CTFontCopyFamilyName(f) as String == "Helvetica Neue" { return f }  // not on this system: the system's own face
    return CTFontCreateUIFontForLanguage(medium ? .emphasizedSystem : .system, size, nil) ?? f
  }
  static func line(_ s: String, _ size: CGFloat, _ color: CGColor, medium: Bool = true, kern: CGFloat = -0.018)
    -> CTLine
  {
    CTLineCreateWithAttributedString(
      NSAttributedString(
        string: s,
        attributes: [
          .init(kCTFontAttributeName as String): font(size, medium: medium),
          .init(kCTKernAttributeName as String): kern * size, .init(kCTForegroundColorAttributeName as String): color,
        ]))
  }
  static func width(_ l: CTLine) -> CGFloat { CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil)) }
}
/// A label, set in millimetres. One millimetre is 3.8 points on the page.
struct PrintedLabel {
  static let dot: CGFloat = 18, large: CGFloat = 4.9, least: CGFloat = 3.6, small: CGFloat = 3.0, side: CGFloat = 1.9
  let size: CGSize, name: [String], type: CGFloat, second: String?, band: CGFloat
  /// The name on one line, smaller if it must be, never under 3.6 mm (13.7 points); then on two; only then shortened.
  init(_ title: String, second: String?, size: CGSize) {
    let room = size.width - PrintedLabel.side * 2
    let ink = CGColor(gray: 0, alpha: 1)
    func w(_ s: String, _ t: CGFloat) -> CGFloat { Lettering.width(Lettering.line(s, t * 100, ink)) / 100 }
    var t = PrintedLabel.large
    var lines = [title]
    let one = w(title, t)
    if one > room { t = PrintedLabel.large * room / one }
    if t < PrintedLabel.least {  // two lines, as even as the words allow
      let words = title.split(separator: " ").map(String.init)
      t = 4.1
      var best = CGFloat.infinity
      for k in 1..<max(2, words.count) where words.count > 1 {
        let a = words[..<k].joined(separator: " ")
        let b = words[k...].joined(separator: " ")
        let m = max(w(a, 1), w(b, 1))
        if m < best {
          best = m
          lines = [a, b]
        }
      }
      if lines.count == 1 { best = w(title, 1) }
      t = max(PrintedLabel.least, min(t, room / best))
      if lines.contains(where: { w($0, t) > room }) {  // too long for two lines: fill the first, shorten only the second
        var first = ""
        var rest = words[...]
        while let n = rest.first, w(first.isEmpty ? n : first + " " + n, t) <= room {
          first += (first.isEmpty ? "" : " ") + n
          rest = rest.dropFirst()
        }
        func cut(_ l: String) -> String {
          var s = l
          while w(s, t) > room, s.count > 2 {
            s = String(s.dropLast(s.hasSuffix("…") ? 2 : 1)).trimmingCharacters(in: .whitespaces) + "…"
          }
          return s
        }
        lines = first.isEmpty ? [cut(title)] : [first, cut(rest.joined(separator: " "))]
      }
    }
    self.size = size
    name = lines
    type = t
    self.second = second
    band =
      1.55 + t * 0.72 + CGFloat(lines.count - 1) * t * 1.06 + (second == nil ? 0 : PrintedLabel.small * 1.36) + 1.65
  }
  func draw(_ c: CGContext, _ color: CGColor) {
    let k = PrintedLabel.dot
    var y: CGFloat = 1.75
    if let second {
      c.textPosition = CGPoint(x: PrintedLabel.side * k, y: y * k)
      CTLineDraw(Lettering.line(second, PrintedLabel.small * k, color, kern: -0.008), c)
      y += PrintedLabel.small * 1.36
    }
    for l in name.reversed() {
      c.textPosition = CGPoint(x: PrintedLabel.side * k, y: y * k)
      CTLineDraw(Lettering.line(l, type * k, color), c)
      y += type * 1.06
    }
  }
}

/// Labels, moulded names and the look of each cartridge.
enum Cartridges {
  static func shell(_ g: Cartridge) -> Shell {
    switch g.url.pathExtension.lowercased() {
    case "gb": return .gb
    case "gbc": return .gbc
    default: return .gba
    }
  }
  static func plastic(_ g: Cartridge) -> Vec3 {
    if g.label != nil { return [0.004, 0.16, 0.085] }
    switch shell(g) {
    case .gb: return [0.42, 0.41, 0.39]
    case .gbc: return [0.028, 0.028, 0.032]
    case .gba: return [0.055, 0.052, 0.065]
    }
  }
  /// What it lends the lens as it passes.
  static func tone(_ g: Cartridge) -> Vec3 {
    if g.label != nil { return [0.35, 0.75, 0.40] }
    let c = plastic(g)
    return c / max(0.05, c.max()) * 0.6
  }
  /// The second line of a label. The same words the library has always used.
  static func note(_ g: Cartridge) -> String? {
    g.study ? g.previewSubtitle : g.label
  }
  static func spoken(_ g: Cartridge) -> String {
    g.study ? g.previewSubtitle : g.console + " · " + (g.label ?? "Original")
  }
  private static let papers: [(UIColor, UIColor)] = [
    (0xcc5440, 0xfcf2e0), (0x29406f, 0xede8d1), (0xe2d9c2, 0x1c2a26), (0x3f6b58, 0xf0ecd6), (0xd9a441, 0x2a1c14),
    (0x6a3b66, 0xf5e6ea),
  ].map { (ink($0.0), ink($0.1)) }
  private static func ink(_ h: Int) -> UIColor {
    UIColor(red: CGFloat(h >> 16) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
  }
  static func texture(
    _ d: MTLDevice, _ q: MTLCommandQueue, _ w: Int, _ h: Int, _ format: MTLPixelFormat, _ draw: (CGContext) -> Void
  ) -> MTLTexture? {
    guard
      let c = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    draw(c)
    let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: true)
    guard let out = d.makeTexture(descriptor: t), let b = q.makeCommandBuffer(), let e = b.makeBlitCommandEncoder()
    else { return nil }
    out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: c.data!, bytesPerRow: w * 4)
    e.generateMipmaps(for: out)
    e.endEncoding()
    b.commit()
    return out
  }
  /// The console's name for the mould. Several faint passes give the wall its slope.
  static func mould(_ s: Shell, _ d: MTLDevice, _ q: MTLCommandQueue) -> MTLTexture? {
    let word = ["gba": "GBA", "gb_": "GB", "gbc": "GBC"][s.rawValue]!
    let mm: CGFloat = s == .gba ? 3 : 4.7
    return texture(d, q, 1200, 240, .rgba8Unorm) { c in
      for (r, a) in [(CGFloat(3), CGFloat(0.16)), (2, 0.2), (1, 0.3), (0, 0.9)] {
        for i in 0..<(r == 0 ? 1 : 12) {
          let t = CGFloat(i) * .pi / 6
          let l = Lettering.line(word, mm * 40, CGColor(gray: 1, alpha: r == 0 ? a : a / 3), kern: 0.10)
          c.textPosition = CGPoint(x: 600 - Lettering.width(l) / 2 + r * cos(t), y: 120 - mm * 40 * 0.357 + r * sin(t))
          CTLineDraw(l, c)
        }
      }
    }
  }
  /// Colours and print of one label, and where it is foil: a game whose own world stands above the device.
  static func label(_ g: Cartridge, picture: CGImage?, _ d: MTLDevice, _ q: MTLCommandQueue) -> (
    MTLTexture?, MTLTexture?
  ) {
    let s = shell(g)
    let l = PrintedLabel(
      g.coverTitle, second: note(g), size: CGSize(width: CGFloat(s.label.y * 2), height: CGFloat(s.label.z * 2)))
    let w = Int(CGFloat(s.label.y * 2) * PrintedLabel.dot)
    let h = Int(l.size.height * PrintedLabel.dot)
    let foil = picture != nil
    let paper = papers[(Int(g.digest.prefix(4), radix: 16) ?? 0) % papers.count]
    let band = l.band * PrintedLabel.dot
    let art = texture(d, q, w, h, .rgba8Unorm_srgb) { c in
      c.setFillColor(paper.0.cgColor)
      c.fill(CGRect(x: 0, y: 0, width: w, height: h))
      if let image = picture {
        let room = CGFloat(h) - band
        let z = max(CGFloat(w) / CGFloat(image.width), room / CGFloat(image.height))
        let iw = CGFloat(image.width) * z
        let ih = CGFloat(image.height) * z
        c.saveGState()
        c.clip(to: CGRect(x: 0, y: band, width: CGFloat(w), height: room))
        c.interpolationQuality = .high
        c.draw(image, in: CGRect(x: (CGFloat(w) - iw) / 2, y: band + (room - ih) * 0.45, width: iw, height: ih))
        c.restoreGState()
      }
      if !foil { l.draw(c, paper.1.cgColor) }
    }
    guard foil else { return (art, nil) }
    return (
      art,
      texture(d, q, w, h, .rgba8Unorm) { c in
        c.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        c.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        c.fill(CGRect(x: 0, y: 0, width: CGFloat(w), height: band))
        l.draw(c, CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1))
      }
    )
  }
}
