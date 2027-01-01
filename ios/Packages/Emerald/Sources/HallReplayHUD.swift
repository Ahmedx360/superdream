import Metal
import UIKit

private final class ReplayCanvas: UIView {
  override class var layerClass: AnyClass { CAMetalLayer.self }
  var surface: CAMetalLayer { layer as! CAMetalLayer }
}

private final class ReplayInk: UIView {
  var layout: HallReplayLayout?
  var page: HallReplay.Page?

  override func draw(_ rect: CGRect) {
    guard let page, let layout, let c = UIGraphicsGetCurrentContext() else { return }
    layout.draw(c, page: page, reduced: UIAccessibility.isReduceMotionEnabled)
  }
}

final class HallReplayHUD: UIView {
  private let backdrop = UIView(), canvas = ReplayCanvas(), ink = ReplayInk()
  private weak var model: HallReplay?
  private var stage: HallStage?
  private var cast: HallCast?
  private var requested = [HallCard]()
  private let loading = DispatchQueue(label: "hall.replay", qos: .userInitiated)
  private var preparing = false, failed = false

  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    backdrop.isHidden = true
    backdrop.isUserInteractionEnabled = false
    backdrop.backgroundColor = UIColor(red: 0.024, green: 0.047, blue: 0.126, alpha: 1)
    canvas.surface.pixelFormat = .bgra8Unorm_srgb
    canvas.surface.framebufferOnly = true
    ink.isOpaque = false
    ink.contentMode = .redraw
    backdrop.addSubview(canvas)
    backdrop.addSubview(ink)
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
  }
  required init?(coder: NSCoder) { fatalError() }

  override func didMoveToSuperview() {
    super.didMoveToSuperview()
    backdrop.removeFromSuperview()
    if let host = superview, let deck = host.subviews.first(where: { $0 is Controls }) {
      host.insertSubview(backdrop, belowSubview: deck)
    } else if superview != nil {
      insertSubview(backdrop, at: 0)
    }
  }

  func arrange(_ layout: Layout, available: CGRect) {
    frame = layout.screen
    let area = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
    backdrop.frame = backdrop.superview === self ? bounds : frame
    canvas.frame = bounds
    ink.frame = bounds
    ink.layout = HallReplayLayout(bounds: bounds, area: area)
    guard !bounds.isEmpty else { return }
    let scale = min(traitCollection.displayScale, sqrt(1_800_000 / (bounds.width * bounds.height)))
    canvas.surface.drawableSize = CGSize(
      width: ceil(bounds.width * scale), height: ceil(bounds.height * scale))
  }

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    guard let page = ink.page else { return false }
    return ink.layout?.action(at: point, page: page) != nil
  }

  @objc private func tapped(_ tap: UITapGestureRecognizer) {
    guard let page = ink.page,
      let action = ink.layout?.action(at: tap.location(in: self), page: page)
    else { return }
    model?.tap(action, shown: page)
  }

  // Compile during the PC wipe. Keep at most one team in flight and
  // discard late loads when a player skips through several records.
  private func prepare(_ page: HallPage) {
    if !page.team.isEmpty && requested != page.team {
      requested = page.team
      cast = nil
      failed = false
    }
    guard !failed, !preparing, let device = canvas.surface.device else { return }
    if stage == nil {
      preparing = true
      loading.async { [weak self] in
        let result = try? HallStage(device)
        DispatchQueue.main.async { [weak self] in
          guard let self else { return }
          if self.model != nil {
            self.stage = result
            self.failed = result == nil
          }
          self.preparing = false
        }
      }
    } else if !page.team.isEmpty && cast == nil {
      preparing = true
      loading.async { [weak self, root = content] in
        let result = try? HallCast(device, root: root, page: page)
        DispatchQueue.main.async { [weak self] in
          guard let self else { return }
          if self.requested == page.team {
            self.cast = result
            self.failed = result == nil
          }
          self.preparing = false
        }
      }
    }
  }

  func update(_ input: HallReplay?) {
    guard let input, let page = input.page, let layout = ink.layout else {
      if model != nil {
        model = nil
        isHidden = true
        backdrop.isHidden = true
        ink.page = nil
        requested = []
        cast = nil
        stage = nil
        failed = false
      }
      return
    }
    if model == nil { canvas.surface.device = MTLCreateSystemDefaultDevice() }
    model = input
    isHidden = false
    backdrop.isHidden = false
    ink.page = page
    ink.setNeedsDisplay()
    prepare(page.portrait)
    guard let stage, page.portrait.team.isEmpty || cast != nil,
      let drawable = canvas.surface.nextDrawable(),
      let command = stage.encode(
        page.portrait, cast: page.portrait.team.isEmpty ? nil : cast,
        layout: layout.hall, reduced: UIAccessibility.isReduceMotionEnabled, into: drawable.texture)
    else {
      canvas.isHidden = true
      return
    }
    command.present(drawable)
    command.commit()
    canvas.isHidden = false
  }
}
