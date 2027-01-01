import Foundation

#if canImport(UIKit)
  import UIKit
#endif

final class Diploma {
  private(set) var page: DiplomaState?
  var visible: Bool { page != nil }
  private var tap = false, pressed = false

  func sample() {
    var state = DiplomaState()
    guard diplomaRead(&state) else {
      reset()
      return
    }
    if !state.ready && !state.speaking { tap = false }
    if !state.speaking || state.waiting { pressed = false }
    page = state
  }

  func reset() {
    tap = false
    pressed = false
    page = nil
  }

  func press(_ down: Bool) {
    pressed = down && page?.speaking == true
    if pressed { tap = true }
  }

  func dismiss() { tap = page?.ready == true }

  func input(_ pad: Pad) -> Pad {
    defer { tap = false }
    guard pad.keys | pad.digital | pad.taps == 0 else {
      pressed = false
      return pad
    }
    guard tap || pressed, page?.ready == true || page?.speaking == true else { return pad }
    var next = pad
    next.taps = 1
    return next
  }
}

#if canImport(UIKit)
  final class DiplomaHUD: UIView {
    private weak var model: Diploma?
    private var space = CGRect.zero
    private let paper = UIButton(type: .custom)
    private lazy var prints = PrintedArt(root: content)

    private let speech = UIButton(type: .custom)

    init() {
      super.init(frame: .zero)
      isHidden = true
      backgroundColor = .black
      contentMode = .redraw
      paper.addAction(UIAction { [weak self] _ in self?.model?.dismiss() }, for: .touchUpInside)
      speech.addAction(UIAction { [weak self] _ in self?.model?.press(true) }, for: .touchDown)
      speech.addAction(
        UIAction { [weak self] _ in self?.model?.press(false) },
        for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
      addSubview(speech)
      addSubview(paper)
    }

    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen
      space = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
      speech.frame = DiplomaInk.ribbon(in: space)
      paper.frame = DiplomaInk.sheet(in: space)
      setNeedsDisplay()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
      (paper.isEnabled && paper.frame.contains(point))
        || (speech.isEnabled && speech.frame.contains(point))
    }

    func update(_ model: Diploma?) {
      self.model = model
      isHidden = model == nil
      guard let page = model?.page else { return }
      speech.isEnabled = page.speaking
      speech.isHidden = !page.designer
      paper.isHidden = page.designer
      if page.designer { speech.accessibilityLabel = DiplomaInk(page).description }
      if paper.isEnabled != page.ready || (page.ready && paper.accessibilityLabel == nil) {
        paper.isEnabled = page.ready
        paper.accessibilityLabel = page.ready ? DiplomaInk(page).description : nil
        paper.accessibilityHint = "Close diploma"
      }
      setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
      guard let c = UIGraphicsGetCurrentContext(), let page = model?.page else { return }
      DiplomaInk(page).draw(
        c, bounds: bounds, space: space, reduced: UIAccessibility.isReduceMotionEnabled,
        prints: prints)
    }
  }
#endif
