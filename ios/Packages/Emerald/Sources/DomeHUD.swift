import UIKit

private final class DomeBoard: UIControl {
  weak var model: Dome?
  var chart: DomeChart { DomeChart(size: bounds.size) }

  override func draw(_ rect: CGRect) {
    guard let p = model?.page, let c = UIGraphicsGetCurrentContext() else { return }
    chart.draw(c, p, previous: model?.outgoing, reduceMotion: UIAccessibility.isReduceMotionEnabled)
  }

  override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
    super.endTracking(touch, with: event)
    guard let touch, let p = model?.page,
      let action = chart.hit(touch.location(in: self), p)
    else { return }
    model?.tap(action)
  }
}

final class DomeHUD: ArcadeBezel {
  private let board = DomeBoard()

  override init(frame: CGRect) {
    super.init(frame: frame)
    board.contentMode = .redraw
    board.isOpaque = false
    addSubview(board)
  }
  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    board.frame = CGRect(
      x: area.minX, y: area.minY + 36, width: area.width, height: max(0, area.height - 36))
  }

  func update(_ model: Dome?) {
    board.model = model
    guard let p = model?.page else {
      isHidden = true
      return
    }
    isHidden = false
    title.text = "BATTLE DOME"
    if p.state.results {
      ledger.text = "Round \(p.state.round) results"
    } else if p.state.card {
      ledger.text = p.state.match ? "Match" : "Trainer"
    } else {
      ledger.text =
        p.seeds.contains(where: { $0.wins == 4 }) ? "Results" : "Round \(p.state.round+1)"
    }
    board.setNeedsDisplay()
  }
}
