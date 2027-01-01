import CoreGraphics
import CoreText
import Foundation

// Draw in points with a top-left origin, including in the desktop proof.
struct RecordSheet {
  let ink, paper, mint, gold: CGColor

  func draw(_ page: FrontierRecords.Page, in box: CGRect, on c: CGContext) {
    guard box.width > 0, box.height > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.translateBy(x: box.minX, y: box.minY)
    let w = box.width
    let h = page.results.isEmpty ? min(108, box.height / 3) : min(144, box.height / 2)
    c.translateBy(x: 0, y: (box.height - h * (page.results.isEmpty ? 3 : 2)) / 2)

    func label(
      _ text: String, _ color: CGColor, _ size: CGFloat, x: CGFloat, width: CGFloat,
      align: CGFloat = 0, y: CGFloat = 0.5
    ) {
      let font = CTFontCreateWithName("AvenirNextCondensed-HeavyItalic" as CFString, size, nil)
      let line = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: text,
          attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
          ]))
      let length = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      let scale = min(1, width / max(1, length))
      c.saveGState()
      c.translateBy(x: x + (width - length * scale) * align, y: h * y)
      c.scaleBy(x: scale, y: -scale)
      c.textMatrix = .identity
      c.textPosition = CGPoint(x: 0, y: -(CTFontGetAscent(font) - CTFontGetDescent(font)) / 2)
      CTLineDraw(line, c)
      c.restoreGState()
    }

    for row in page.results {
      let slot = w / CGFloat(row.cells.count)
      let band = CGRect(x: 0, y: h * 0.05, width: w, height: h * 0.9)
      c.setFillColor(paper.copy(alpha: 0.085)!)
      c.addPath(CGPath(roundedRect: band, cornerWidth: 8, cornerHeight: 8, transform: nil))
      c.fillPath()
      c.setFillColor(mint.copy(alpha: 0.36)!)
      for x in [w * 0.06, w * 0.68] {
        c.fill(CGRect(x: x, y: h * 0.19, width: w * 0.26, height: 1))
      }
      label(row.level, mint, min(20, h * 0.19), x: w * 0.35, width: w * 0.30, align: 0.5, y: 0.19)
      // Factory has paired streak and rental figures. Keep the metric beside
      // each value so the reading order is identical in every orientation.
      for (i, cell) in row.cells.enumerated() {
        let x = slot * CGFloat(i)
        let width = max(1, slot - 12)
        let color = i.isMultiple(of: 2) ? paper : gold
        if i > 0 {
          c.setFillColor(paper.copy(alpha: 0.16)!)
          c.fill(CGRect(x: x, y: h * 0.37, width: 1, height: h * 0.48))
        }
        label(cell.label, color, min(17, h * 0.17), x: x + 6, width: width, align: 0.5, y: 0.39)
        label(
          String(cell.score), color, min(34, h * 0.31), x: x + 6, width: width, align: 0.5, y: 0.62)
        label(cell.metric, mint, min(16, h * 0.15), x: x + 6, width: width, align: 0.5, y: 0.83)
      }
      c.translateBy(x: 0, y: h)
    }
    for (i, rank) in page.ranks.enumerated() {
      let color = [gold, paper, mint][i]
      let radius = min(h * 0.32, w * 0.075)
      let center = radius + 6
      let start = center + radius + 10
      let band = CGRect(x: center, y: h * 0.10, width: w - center - 4, height: h * 0.80)
      c.setFillColor(paper.copy(alpha: 0.085)!)
      c.addPath(CGPath(roundedRect: band, cornerWidth: 8, cornerHeight: 8, transform: nil))
      c.fillPath()
      // Folded ribbon under a stamped medal. Empty positions keep their rank.
      c.setFillColor(color.copy(alpha: 0.48)!)
      c.move(to: CGPoint(x: center - radius, y: h / 2))
      c.addLine(to: CGPoint(x: center - radius * 0.8, y: h / 2 + radius * 1.42))
      c.addLine(to: CGPoint(x: center, y: h / 2 + radius))
      c.addLine(to: CGPoint(x: center + radius * 0.8, y: h / 2 + radius * 1.42))
      c.addLine(to: CGPoint(x: center + radius, y: h / 2))
      c.fillPath()
      let disc = CGRect(x: 6, y: h / 2 - radius, width: radius * 2, height: radius * 2)
      c.setStrokeColor(color)
      c.setLineWidth(1.5)
      c.strokeEllipse(in: disc)
      c.setFillColor(rank.score == 0 ? ink : color)
      c.fillEllipse(in: disc.insetBy(dx: 2, dy: 2))
      label(
        String(i + 1), rank.score == 0 ? color : ink, radius * 1.23,
        x: 6, width: 2 * radius, align: 0.5)
      let space = w - start - 15
      if rank.score > 0 {
        label(rank.name, paper, min(27, h * 0.45), x: start, width: space * 0.40)
        label(
          page.metric, mint, min(19, h * 0.35), x: start + space * 0.42,
          width: space * 0.36, align: 1)
        label(
          String(rank.score), gold, min(30, h * 0.49), x: start + space * 0.80,
          width: space * 0.20, align: 1)
      } else {
        label("—", paper, min(25, h * 0.42), x: start, width: space)
      }
      c.translateBy(x: 0, y: h)
    }
  }
}

#if canImport(UIKit)
  import UIKit

  private final class RankingBoard: UIView {
    var page: FrontierRecords.Page?
    override func draw(_ rect: CGRect) {
      guard let page, let c = UIGraphicsGetCurrentContext() else { return }
      RecordSheet(
        ink: arcadeInk.cgColor, paper: arcadePaper.cgColor,
        mint: arcadeMint.cgColor, gold: arcadeGold.cgColor
      )
      .draw(page, in: bounds, on: c)
    }
  }

  final class FrontierRecordsHUD: ArcadeBezel {
    private let board = RankingBoard()
    private let action = StartRow()
    private weak var model: FrontierRecords?

    override init(frame: CGRect) {
      super.init(frame: frame)
      board.isOpaque = false
      board.contentMode = .redraw
      board.isAccessibilityElement = true
      addSubview(board)
      addSubview(action)
      action.addAction(
        UIAction { [weak self] _ in
          guard let self, let page = self.board.page else { return }
          self.model?.tap(page)
        }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
      super.layoutSubviews()
      guard !area.isEmpty else { return }
      title.frame.size.width = area.width * 0.69
      ledger.frame = CGRect(x: title.frame.maxX, y: area.minY, width: area.width * 0.31, height: 35)
      let footer = min(64, max(44, area.height * 0.16))
      let width = min(282, area.width)
      action.frame = CGRect(
        x: area.midX - width / 2, y: area.maxY - footer, width: width, height: footer)
      board.frame = CGRect(
        x: area.minX, y: title.frame.maxY, width: area.width,
        height: max(0, action.frame.minY - title.frame.maxY))
    }

    func update(_ model: FrontierRecords?) {
      self.model = model
      isHidden = model?.page == nil
      guard let page = model?.page else {
        board.page = nil
        return
      }
      action.isEnabled = page.ready
      guard board.page != page else { return }
      let turned = board.page?.openLevel != page.openLevel
      board.page = page
      board.setNeedsDisplay()
      if page.results.isEmpty {
      board.accessibilityLabel = page.ranks.enumerated().map { i, row in
        "\(i + 1). " + (row.score == 0 ? "—" : "\(row.name), \(page.metric) \(row.score)")
      }.joined(separator: ", ")
      } else {
        board.accessibilityLabel = page.results.map { row in
          let values = row.cells.map { "\($0.label) \($0.metric) \($0.score)" }
          return ([row.level] + values).joined(separator: ", ")
        }.joined(separator: ". ")
      }
      title.text = page.title
      ledger.text = page.level
      guard turned else { return }
      action.configure(
        title: page.action, symbol: page.last ? "arrow.uturn.backward" : "book",
        selected: true)
      layoutIfNeeded()
      action.paint(after: 0)
      if !UIAccessibility.isReduceMotionEnabled {
        let slide = CABasicAnimation(keyPath: "transform.translation.x")
        slide.fromValue = 16
        slide.toValue = 0
        slide.duration = 0.19
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        board.layer.add(slide, forKey: "turn")
      }
    }
  }
#endif
