import CoreGraphics
import CoreText
import Foundation

private func lettering<T>(_ field: T) -> String {
  withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
}

private func pigment(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
    blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

struct DiplomaInk {
  let page: DiplomaState
  init(_ page: DiplomaState) { self.page = page }

  var description: String {
    if page.designer { return lettering(page.speech) }
    return [
      lettering(page.label), lettering(page.player), lettering(page.citation),
      lettering(page.award), lettering(page.issuer),
    ].joined(separator: " ")
  }

  static func sheet(in space: CGRect) -> CGRect {
    let k = min(space.width / 680, space.height / 480)
    return CGRect(x: space.midX - 320 * k, y: space.midY - 220 * k, width: 640 * k, height: 440 * k)
  }

  func draw(_ c: CGContext, bounds: CGRect, space: CGRect, reduced: Bool, prints: PrintedArt) {
    c.setFillColor(pigment(0))
    c.fill(bounds)
    let rect = Self.sheet(in: space)
    guard page.fade < 16, rect.width > 0 else { return }
    c.saveGState()
    let light = 1 - CGFloat(page.fade) / 16
    c.setAlpha(light)
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    let background = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [pigment(0x285456), pigment(0x081626)] as CFArray, locations: nil)!
    c.drawRadialGradient(
      background, startCenter: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0,
      endCenter: CGPoint(x: rect.midX, y: rect.midY), endRadius: rect.width * 0.8,
      options: .drawsAfterEndLocation)
    if page.designer {
      studio(c, space: space, reduced: reduced)
      c.endTransparencyLayer()
      c.restoreGState()
      return
    }
    c.translateBy(x: rect.minX, y: rect.minY + (reduced ? 0 : rect.height * 0.06 * (1 - light)))
    c.scaleBy(x: rect.width / 640, y: rect.width / 640)
    let press = Engraving(c: c, national: page.national)
    press.printSheet(page, prints)
    if !reduced {
      let phase = CGFloat(page.frame % 240) / 240
      press.glint(phase)
    }
    c.endTransparencyLayer()
    c.restoreGState()
  }
}

private struct Engraving {
  let c: CGContext
  let national: Bool
  let ink = 0x193637, gold = 0xb48338, cream = 0xfff5d8
  var enamel: Int { national ? 0x8c372b : 0x126459 }

  func oval(
    _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ color: Int,
    border: CGFloat = 0
  ) {
    c.setFillColor(pigment(color))
    c.setStrokeColor(pigment(ink))
    c.setLineWidth(border)
    c.addEllipse(in: CGRect(x: x - a, y: y - b, width: 2 * a, height: 2 * b))
    c.drawPath(using: border > 0 ? .fillStroke : .fill)
  }

  func type(
    _ text: String, _ face: String, _ size: CGFloat, _ y: CGFloat, _ width: CGFloat,
    _ color: Int, tracking: CGFloat = 0
  ) {
    let line = CTLineCreateWithAttributedString(
      NSAttributedString(
        string: text,
        attributes: [
          .init(kCTFontAttributeName as String): CTFontCreateWithName(face as CFString, size, nil),
          .init(kCTForegroundColorAttributeName as String): pigment(color),
          .init(kCTKernAttributeName as String): tracking,
        ]))
    let box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    guard box.width > 0 else { return }
    let k = min(1, width / box.width)
    c.saveGState()
    c.translateBy(x: 320 - k * box.midX, y: y + box.midY)
    c.scaleBy(x: k, y: -1)
    c.textMatrix = .identity
    c.textPosition = .zero
    CTLineDraw(line, c)
    c.restoreGState()
  }

  func printSheet(_ page: DiplomaState, _ prints: PrintedArt) {
    let sheet = CGRect(x: 0, y: 0, width: 640, height: 440)
    c.setLineJoin(.round)
    c.setLineCap(.round)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: 6), blur: 13, color: pigment(0, 0.48))
    c.setFillColor(pigment(cream))
    c.fill(sheet)
    c.restoreGState()
    let wash = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [
        pigment(national ? 0xffe6a8 : 0xe2ebce), pigment(0xfffae9), pigment(0xf6e3bc),
      ] as CFArray, locations: nil)!
    c.saveGState()
    c.clip(to: sheet)
    c.drawLinearGradient(
      wash, start: .zero, end: CGPoint(x: 160, y: 440), options: .drawsAfterEndLocation)
    c.restoreGState()
    for (inset, weight, color) in [(8.0, 5.0, enamel), (15, 2, gold), (21, 1, gold)] {
      c.setStrokeColor(pigment(color))
      c.stroke(sheet.insetBy(dx: inset, dy: inset), width: weight)
    }
    for side in [-1, 1] {
      c.saveGState()
      c.translateBy(x: 320, y: 0)
      c.scaleBy(x: CGFloat(side), y: 1)
      laurel()
      c.translateBy(x: 0, y: 440)
      c.scaleBy(x: 1, y: -1)
      laurel()
      c.restoreGState()
    }
    type("Diploma", "SnellRoundhand-Bold", 68, 69, 310, enamel)
    type(lettering(page.label), "AvenirNext-DemiBold", 16, 125, 190, gold, tracking: 3)
    type(lettering(page.player), "Baskerville-BoldItalic", 45, 165, 400, ink)
    c.setStrokeColor(pigment(gold))
    c.strokeLineSegments(between: [CGPoint(x: 162, y: 194), CGPoint(x: 478, y: 194)])
    for (i, line) in lettering(page.citation).split(separator: "\n").enumerated() {
      type(String(line), "Baskerville", 26, 220 + CGFloat(i) * 29, 370, ink)
    }
    type(lettering(page.award), "Baskerville-Bold", 28, 316, 360, enamel, tracking: 1)
    type(lettering(page.issuer), "Baskerville-Italic", 23, 359, 268, ink, tracking: 2)
    seal(prints)
    c.saveGState()
    c.translateBy(x: national ? 102 : 538, y: 311)
    c.rotate(by: national ? -0.16 : 0.16)
    prints.draw(.awardA, in: c)
    c.restoreGState()
    if national {
      c.saveGState()
      c.translateBy(x: 536, y: 305)
      c.rotate(by: 0.12)
      prints.draw(.awardB, in: c)
      c.restoreGState()
    }
  }

  func laurel() {
    c.setStrokeColor(pigment(gold))
    c.setLineWidth(2)
    c.move(to: CGPoint(x: 128, y: 72))
    c.addCurve(
      to: CGPoint(x: 279, y: 131), control1: CGPoint(x: 186, y: 63),
      control2: CGPoint(x: 298, y: -12))
    c.strokePath()
    for i in 0..<9 {
      let t = CGFloat(i) / 8
      c.saveGState()
      c.translateBy(x: 165 + t * 119, y: 59 - 18 * sin(t * 4.4))
      c.rotate(by: t * t * 2 - 0.36)
      for sign: CGFloat in [-1, 1] {
        c.saveGState()
        c.rotate(by: sign * 0.72)
        oval(10, 0, 10, 3, i % 3 == 0 ? enamel : gold)
        c.restoreGState()
      }
      c.restoreGState()
    }
    oval(280, 130, 5, 5, gold)
  }

  func seal(_ prints: PrintedArt) {
    c.saveGState()
    c.translateBy(x: 320, y: 406)
    for _ in 0..<24 {
      oval(0, -26, 6, 6, gold)
      c.rotate(by: .pi / 12)
    }
    oval(0, 0, 28, 28, 0xffda7c)
    oval(0, 0, 23, 23, enamel)
    prints.draw(national ? .sealB : .sealA, in: c)
    c.restoreGState()
  }

  func glint(_ phase: CGFloat) {
    for (x, y, delay) in [(301.0, 385.0, 0.0), (340, 423, 0.08), (41, 41, 0.48), (599, 41, 0.52)] {
      let k = max(0, 1 - abs(phase - delay - 0.12) * 10)
      if k == 0 { continue }
      c.saveGState()
      c.translateBy(x: x, y: y)
      c.rotate(by: k * 0.6)
      oval(0, 0, 14 * k, 2 * k, 0xfffdea)
      oval(0, 0, 2 * k, 14 * k, 0xfffdea)
      c.restoreGState()
    }
  }

  // Small marginal illustrations drawn in local pen coordinates.
  func contour(_ color: Int, _ x: CGFloat, _ y: CGFloat, _ strokes: [CGFloat]...) {
    c.setStrokeColor(pigment(ink))
    c.setFillColor(pigment(color))
    c.setLineWidth(3)
    c.move(to: CGPoint(x: x, y: y))
    for s in strokes {
      let end = CGPoint(x: s[0], y: s[1])
      if s.count == 2 {
        c.addLine(to: end)
      } else {
        c.addQuadCurve(to: end, control: CGPoint(x: s[2], y: s[3]))
      }
    }
    c.closePath()
    c.drawPath(using: .fillStroke)
  }
}

// A cutaway to the designer's worktable while his field script has the floor.
extension DiplomaInk {
  static func ribbon(in space: CGRect) -> CGRect {
    let w = min(620, space.width - 6)
    let h = min(108, max(78, space.height * 0.28))
    return CGRect(x: space.midX - w / 2, y: space.maxY - h - 6, width: w, height: h)
  }

  private func studio(_ c: CGContext, space: CGRect, reduced: Bool) {
    let band = Self.ribbon(in: space)
    let k = min(space.width / 540, (band.minY - space.minY + 6) / 285)
    guard k > 0 else { return }
    let frame = reduced ? 0 : CGFloat(page.frame % 360)
    let pen = Engraving(c: c, national: false)
    c.saveGState()
    c.translateBy(x: space.midX, y: band.minY + 8)
    c.scaleBy(x: k, y: k)
    pen.portrait(frame, talking: page.speaking && !page.waiting)
    c.restoreGState()

    c.saveGState()
    c.translateBy(x: band.minX, y: band.minY)
    let w = band.width
    let h = band.height
    let path = CGMutablePath()
    path.addLines(between: [
      CGPoint(x: 9, y: 5), CGPoint(x: w, y: 0),
      CGPoint(x: w - 10, y: h - 6), CGPoint(x: 0, y: h),
    ])
    path.closeSubpath()
    c.setFillColor(pigment(0x081329))
    c.addPath(path)
    c.fillPath()
    c.setStrokeColor(pigment(0xffd054))
    c.setLineWidth(3)
    c.strokeLineSegments(between: [CGPoint(x: 1, y: h), CGPoint(x: w * 0.74, y: h - 5)])
    let size = min(22, h * 0.23)
    let words = lettering(page.speech).components(separatedBy: "\n")
    for (i, word) in words.enumerated() where !word.isEmpty {
      let font = CTFontCreateWithName("AvenirNext-DemiBold" as CFString, size, nil)
      let line = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: word,
          attributes: [
            .init(kCTFontAttributeName as String): font,
            .init(kCTForegroundColorAttributeName as String): pigment(0xfff9e5),
          ]))
      c.saveGState()
      c.translateBy(x: 22, y: h * 0.46 + CGFloat(i) * size * 1.32)
      c.scaleBy(x: min(1, (w - 54) / CTLineGetTypographicBounds(line, nil, nil, nil)), y: -1)
      c.textMatrix = .identity
      c.textPosition = .zero
      CTLineDraw(line, c)
      c.restoreGState()
    }
    if page.waiting {
      let y = h - 23 + 2 * sin(frame * .pi / 18)
      c.setFillColor(pigment(0xffd054))
      c.addLines(between: [
        CGPoint(x: w - 34, y: y), CGPoint(x: w - 20, y: y),
        CGPoint(x: w - 27, y: y + 7),
      ])
      c.fillPath()
    }
    c.restoreGState()
  }
}

extension Engraving {
  func portrait(_ frame: CGFloat, talking: Bool) {
    let skin = 0xf6b37e
    c.setLineJoin(.round)
    // Brass-framed window looking out over the harbor.
    oval(0, -121, 166, 152, 0xc89346, border: 5)
    oval(0, -121, 155, 143, 0xffdf9c)
    oval(91, -173, 26, 26, 0xfffae9)
    contour(0x66b5b2, -154, -115, [154, -115], [132, -51, 151, -75], [-134, -51])
    for i in 0..<5 {
      let x = CGFloat(i % 2 == 0 ? 109 : -110) + 6 * sin(frame * .pi / 90 + CGFloat(i))
      oval(x, -108 + CGFloat(i) * 11, 18, 2, 0xffedbb)
    }
    contour(0x378580, -108, -43, [-41, -108, -98, -107], [45, -108], [108, -43, 98, -107])
    c.saveGState()
    c.translateBy(x: 0, y: -158 + 2 * sin(frame * .pi / 60))
    for side: CGFloat in [-1, 1] {
      oval(61 * side, 3, 14, 17, skin, border: 4)
    }
    oval(0, 0, 63, 70, skin, border: 4)
    contour(
      ink, -61, 3, [-68, -56, -75, -27], [-81, -51], [-32, -83, -65, -80],
      [-47, -92], [46, -76, 23, -103], [65, 0, 82, -61], [36, -39], [-39, -29, 13, -23])
    for x: CGFloat in [-26, 26] {
      oval(x, 0, 22, 17, 0xffedc3, border: 4)
      oval(x, 0, 4, frame > 175 && frame < 182 ? 1 : 8, ink)
      oval(x * 1.34, 25, 10, 4, 0xe78961)
    }
    oval(0, -2, 6, 2, ink)
    contour(
      ink, -14, 34, [14, 34, 0, 39], [0, talking ? 45 + 4 * sin(frame * .pi / 6) : 41, 11, 42])
    c.restoreGState()
    contour(0x975638, -234, -55, [234, -55], [260, 0], [-260, 0])
    contour(cream, -101, -46, [68, -43], [119, -9], [-68, -10])
    for i in 0..<3 {
      let y = CGFloat(-71 - i * 22)
      contour(i == 1 ? gold : enamel, 120, y, [218, y - 4], [219, y + 16], [121, y + 19])
      oval(171, y + 7, 35, 3, cream)
    }
    oval(-141, -72, 21, 34, ink)
    oval(-141, -98, 18, 7, gold)
    contour(cream, -141, -96, [-207, -197, -209, -113], [-141, -96, -138, -169])
    oval(-61, -56, 24, 14, skin, border: 4)
    oval(61, -56, 24, 14, skin, border: 4)
  }
}
