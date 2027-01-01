import Foundation

final class Braille {
  private(set) var page: BrailleState?
  private(set) var age: UInt32 = 0
  private var start: UInt32 = 0
  private var pulse: Int32 = 0
  var visible: Bool { page != nil }

  func reset() {
    page = nil
    pulse = 0
    age = 0
  }

  func sample() {
    var next = BrailleState()
    guard
      brailleRead(
        &next, page?.map ?? -1, (page?.rows ?? 0) > 0,
        page?.opening == true)
    else {
      reset()
      return
    }
    if page?.map != next.map || page?.rows != next.rows || page?.opening != next.opening {
      start = next.frame
      pulse = 0
    }
    age = next.frame &- start
    // Door commits can be a single tick. Let the dust settle only while
    // idle on the same open doorway. Never hold movement for the effect.
    if next.opening && age >= 36 {
      reset()
      return
    }
    if !next.waiting { pulse = 0 }
    page = next
  }

  func tap(back: Bool) {
    if page?.waiting == true { pulse = back ? 2 : 1 }
  }

  func input(_ pad: Pad) -> Pad {
    defer { pulse = 0 }
    if pad.keys | pad.taps | pad.digital != 0 {
      if page?.opening == true { reset() }
      return pad
    }
    var result = pad
    result.taps = pulse
    return result
  }
}

#if canImport(UIKit)
  import UIKit

  final class BrailleHUD: UIView {
    private weak var model: Braille?
    private var space = CGRect.zero
    private let tablet = UIButton(type: .custom)
    private let back = UIButton(type: .custom)

    init() {
      super.init(frame: .zero)
      isHidden = true
      isOpaque = true
      contentMode = .redraw
      for button in [tablet, back] {
        let close = button === back
        button.accessibilityLabel = close ? "Back" : "Continue"
        button.addAction(
          UIAction { [weak self] _ in self?.model?.tap(back: close) },
          for: .touchUpInside)
        addSubview(button)
      }
    }

    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.screen
      space = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
      back.frame = BrailleInk.back(in: space)
      setNeedsDisplay()
    }

    func update(_ model: Braille?) {
      self.model = model
      isHidden = model == nil
      guard let page = model?.page else { return }
      tablet.frame = BrailleInk.slab(page, in: space)
      tablet.isHidden = !page.waiting
      back.isHidden = !page.waiting
      setNeedsDisplay()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
      !tablet.isHidden && (tablet.frame.contains(point) || back.frame.contains(point))
    }

    override func draw(_ rect: CGRect) {
      guard let model, let page = model.page, let c = UIGraphicsGetCurrentContext() else { return }
      BrailleInk(page: page, age: model.age).draw(
        c, bounds: bounds, space: space, reduced: UIAccessibility.isReduceMotionEnabled)
    }
  }
#endif
