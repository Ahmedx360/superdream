import Foundation

final class DexViewer {
  enum Action { case back, other, size, replay }
  private(set) var state: DexViewerState?
  private(set) var trace = [Int8]()
  private(set) var cells = [Int]()
  private(set) var points = [CGPoint]()
  private(set) var pins = [FlyMap.Pin]()
  private(set) var sections = [UInt8]()
  private var key: Int32 = 0
  var visible: Bool { state != nil }

  func reset() {
    state = nil
    key = 0
    trace.removeAll()
    cells.removeAll()
    points.removeAll()
    pins.removeAll()
    sections.removeAll()
  }

  func sample() {
    var next = DexViewerState()
    guard dexViewerRead(&next) else {
      if visible { reset() }
      return
    }
    if next.species != state?.species || next.cry != state?.cry || next.size != state?.size {
      reset()
    }
    if !next.ready { key = 0 }
    if next.cry {
      // The game draws two columns per update. Don't join discontinuous saves,
      // repeat a pair on a paused frame or display the last buffer at rest.
      if next.frame != state?.frame {
        if let old = state, old.frame &+ 1 != next.frame { trace.removeAll() }
        if next.loaded {
          trace.append(next.sounding ? next.samples.0 : 0)
          trace.append(next.sounding ? next.samples.1 : 0)
          if trace.count > 128 { trace.removeFirst(2) }
        }
      }
    } else if !next.size && sections.isEmpty {
      var raw = [FlightPin](repeating: FlightPin(), count: 17)
      sections = [UInt8](repeating: 0, count: 420)
      guard regionChart(&raw, &sections) else {
        reset()
        return
      }
      pins = raw.enumerated().map { i, pin in
        FlyMap.Pin(
          index: i, id: Int(pin.section), x: Int(pin.x), y: Int(pin.y),
          width: Int(pin.width), height: Int(pin.height),
          name: withUnsafeBytes(of: pin.name) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
          })
      }
    }
    if !next.cry && !next.size && next.loaded {
      cells = withUnsafeBytes(of: next.habitat) { bits in bits.indices.filter { bits[$0] != 0 } }
      points = withUnsafeBytes(of: next.points) { bytes in
        (0..<Int(next.landmarks)).map { i in
          CGPoint(x: CGFloat(bytes[i * 2]) / 2, y: CGFloat(bytes[i * 2 + 1]) / 2)
        }
      }
    }
    state = next
  }

  func select(_ action: Action) {
    guard let s = state, s.ready else { return }
    switch action {
    case .back: key = 2
    case .other: key = s.cry || s.size ? 32 : 16
    case .size: if s.cry && s.caught { key = 16 }
    case .replay: if s.cry && s.replay { key = 1 }
    }
  }

  func input(_ pad: Pad) -> Pad {
    defer { key = 0 }
    guard state?.ready == true, pad.keys == 0, pad.taps == 0, pad.digital == 0 else { return pad }
    var out = pad
    out.taps = key
    return out
  }
}

#if canImport(UIKit)
  import UIKit

  private let ink = UIColor(red: 0.025, green: 0.055, blue: 0.102, alpha: 1)
  private let paper = UIColor(red: 1, green: 0.977, blue: 0.9, alpha: 1)
  private let sun = UIColor(red: 1, green: 0.82, blue: 0.32, alpha: 1)
  private let sea = UIColor(red: 0.50, green: 0.96, blue: 0.83, alpha: 1)

  private func headline(_ size: CGFloat) -> UIFont {
    UIFont(name: "AvenirNextCondensed-HeavyItalic", size: size) ?? .boldSystemFont(ofSize: size)
  }

  @MainActor private func button(_ text: String) -> UIButton {
    let b = UIButton(type: .system)
    b.setTitle(text, for: .normal)
    b.titleLabel?.font = headline(18)
    b.titleLabel?.adjustsFontSizeToFitWidth = true
    b.setTitleColor(paper, for: .normal)
    b.setTitleColor(paper.withAlphaComponent(0.45), for: .disabled)
    b.layer.cornerRadius = 11
    b.backgroundColor = sea.withAlphaComponent(0.12)
    return b
  }

  // Shared by ordinary and filtered entries. Follow the game's horizontal
  // cursor even when the user navigates by physical keys.
  final class DexViewerTabs: UIView {
    var choose: ((Int) -> Void)?
    private var selection: Int?
    private var owned = false
    private let tabs = ["AREA", "CRY", "SIZE", "LIST"].map { button($0) }

    override init(frame: CGRect) {
      super.init(frame: frame)
      for (i, tab) in tabs.enumerated() {
        addSubview(tab)
        tab.addAction(UIAction { [weak self] _ in self?.choose?(i) }, for: .touchUpInside)
      }
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(_ index: Int?, ready: Bool, caught: Bool) {
      isHidden = index == nil
      isUserInteractionEnabled = ready
      guard let index, index != selection || owned != caught else { return }
      selection = index
      owned = caught
      for (i, tab) in tabs.enumerated() {
        tab.isEnabled = i != 2 || caught
        let selected = i == index
        tab.accessibilityTraits = selected ? [.button, .selected] : [.button]
        tab.backgroundColor = selected ? sun : sea.withAlphaComponent(0.12)
        tab.setTitleColor(selected ? ink : paper, for: .normal)
        tab.setTitleColor((selected ? ink : paper).withAlphaComponent(0.52), for: .disabled)
      }
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      let w = bounds.width / 4
      for (i, tab) in tabs.enumerated() {
        tab.frame = CGRect(x: CGFloat(i) * w + 2, y: 2, width: w - 4, height: bounds.height - 4)
      }
    }
  }

  private final class DexPlate: UIView {
    weak var model: DexViewer?
    private var chart: UIImage?
    private var printedSize = CGSize.zero
    private let comparison = DexSize()
    func clear() { chart = nil }

    override func draw(_ rect: CGRect) {
      guard let model, let s = model.state, let c = UIGraphicsGetCurrentContext(),
        bounds.width > 0, bounds.height > 0
      else { return }
      if s.size {
        comparison.draw(c, bounds, s, root: content)
      } else if s.cry {
        scope(c, model.trace)
      } else if !model.sections.isEmpty {
        if chart == nil || printedSize != bounds.size {
          printedSize = bounds.size
          chart = UIGraphicsImageRenderer(size: bounds.size).image { context in
            var map = FlyChart(context.cgContext, size: bounds.size)
            map.printMap(model.pins, sections: model.sections, mask: 0)
          }
        }
        chart?.draw(in: bounds)
        let unit = bounds.width / FlyChart.size.width
        c.scaleBy(x: unit, y: unit)
        c.translateBy(x: FlyChart.inset.x, y: FlyChart.inset.y)
        let pulse =
          UIAccessibility.isReduceMotionEnabled
          ? 0.5 : (1 - cos(CGFloat(s.frame % 72) * .pi / 36)) / 2
        c.setFillColor(sun.withAlphaComponent(0.62 + pulse * 0.3).cgColor)
        c.setStrokeColor(ink.withAlphaComponent(0.7).cgColor)
        c.setLineWidth(0.065)
        for i in model.cells {
          let cell = CGRect(x: CGFloat(i % 28) - 0.5, y: CGFloat(i / 28) - 0.5, width: 1, height: 1)
          c.fill(cell)
          c.stroke(cell)
        }
        for point in model.points {
          c.setLineWidth(0.14)
          c.setStrokeColor(sun.cgColor)
          let r = 0.62 + pulse * 0.25
          c.strokeEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r))
          c.setFillColor(paper.cgColor)
          c.setStrokeColor(ink.cgColor)
          let dot = CGRect(x: point.x - 0.38, y: point.y - 0.38, width: 0.76, height: 0.76)
          c.fillEllipse(in: dot)
          c.strokeEllipse(in: dot)
        }
      }
    }

    private func scope(_ c: CGContext, _ trace: [Int8]) {
      let box = bounds.insetBy(dx: 10, dy: 10)
      guard box.width > 0, box.height > 0 else { return }
      c.setStrokeColor(sea.withAlphaComponent(0.14).cgColor)
      c.setLineWidth(1)
      for i in 0...16 {
        let x = box.minX + box.width * CGFloat(i) / 16
        c.move(to: CGPoint(x: x, y: box.minY))
        c.addLine(to: CGPoint(x: x, y: box.maxY))
      }
      for j in 0...8 {
        let y = box.minY + box.height * CGFloat(j) / 8
        c.move(to: CGPoint(x: box.minX, y: y))
        c.addLine(to: CGPoint(x: box.maxX, y: y))
      }
      c.strokePath()
      guard !trace.isEmpty else { return }
      let path = UIBezierPath()
      path.lineJoinStyle = .round
      for (i, sample) in trace.enumerated() {
        let x = box.maxX - CGFloat(trace.count - 1 - i) * box.width / 127
        let y = box.midY - CGFloat(sample) * box.height / 256
        if i == 0 {
          path.move(to: CGPoint(x: x, y: y))
        } else {
          path.addLine(to: CGPoint(x: x, y: y))
        }
      }
      sea.withAlphaComponent(0.16).setStroke()
      path.lineWidth = 7
      path.stroke()
      sea.setStroke()
      path.lineWidth = 2.2
      path.stroke()
      sun.setFill()
      c.fillEllipse(
        in: CGRect(x: path.currentPoint.x - 4, y: path.currentPoint.y - 4, width: 8, height: 8))
    }
  }

  final class DexViewerHUD: UIView {
    private let plate = DexPlate(), title = UILabel(), caption = UILabel()
    private let back = button("‹  INFO"), other = button(""), replay = button("▶  PLAY CRY")
    private var space = CGRect.zero
    private var cry: Bool?
    private var size = false
    private let compare = button("SIZE  ›")

    override init(frame: CGRect) {
      super.init(frame: frame)
      isHidden = true
      clipsToBounds = true
      backgroundColor = ink
      plate.backgroundColor = UIColor(red: 0.035, green: 0.16, blue: 0.2, alpha: 1)
      plate.clipsToBounds = true
      plate.layer.cornerRadius = 16
      plate.contentMode = .redraw
      for label in [title, caption] {
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.textColor = paper
      }
      title.font = headline(25)
      caption.font = headline(18)
      caption.textColor = sun
      replay.backgroundColor = sun
      replay.setTitleColor(ink, for: .normal)
      replay.setTitleColor(ink.withAlphaComponent(0.5), for: .disabled)
      for v in [plate, title, caption, back, other, replay, compare] as [UIView] { addSubview(v) }
      for (control, action) in [
        (back, DexViewer.Action.back), (other, .other), (replay, .replay), (compare, .size),
      ] {
        control.addAction(
          UIAction { [weak self] _ in self?.plate.model?.select(action) },
          for: .touchUpInside)
      }
    }
    required init?(coder: NSCoder) { fatalError() }

    func arrange(_ layout: Layout, available: CGRect) {
      frame = layout.mode == .field ? available : layout.screen
      space = available.offsetBy(dx: -frame.minX, dy: -frame.minY).insetBy(dx: 8, dy: 5)
      if space.width > 720 { space = space.insetBy(dx: (space.width - 720) / 2, dy: 0) }
      setNeedsLayout()
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      guard let cry, space.width > 0, space.height > 98 else { return }
      let w = min(92, space.width * 0.23)
      back.frame = CGRect(x: space.minX, y: space.minY, width: w, height: 44)
      other.frame = CGRect(x: space.maxX - w, y: space.minY, width: w, height: 44)
      title.frame = CGRect(
        x: back.frame.maxX + 4, y: space.minY, width: space.width - 2 * w - 8, height: 44)
      let body = space.insetBy(dx: 0, dy: 49)
      if cry || size {
        let h = min(240, body.height)
        plate.frame = CGRect(x: body.minX, y: body.midY - h / 2, width: body.width, height: h)
      } else {
        let unit = min(body.width / FlyChart.size.width, body.height / FlyChart.size.height)
        let w = unit * FlyChart.size.width
        let h = unit * FlyChart.size.height
        plate.frame = CGRect(x: body.midX - w / 2, y: body.midY - h / 2, width: w, height: h)
      }
      caption.frame = CGRect(x: space.minX, y: plate.frame.maxY + 5, width: space.width, height: 44)
      compare.frame = CGRect(x: space.maxX - w, y: caption.frame.minY, width: w, height: 44)
      let room = compare.isHidden ? space.width : space.width - w - 6
      let width = min(198, room)
      replay.frame = CGRect(
        x: min(space.midX - width / 2, space.minX + room - width),
        y: caption.frame.minY, width: width, height: 44)
    }

    func update(_ model: DexViewer?) {
      guard let model, let s = model.state else {
        isHidden = true
        plate.model = nil
        plate.clear()
        cry = nil
        return
      }
      isHidden = false
      plate.model = model
      let showSizeButton = s.cry && s.caught
      if cry != s.cry || size != s.size || compare.isHidden == showSizeButton {
        size = s.size
        compare.isHidden = !showSizeButton
        cry = s.cry
        other.setTitle(s.size ? "‹  CRY" : s.cry ? "‹  AREA" : "CRY  ›", for: .normal)
        replay.isHidden = !s.cry
        caption.isHidden = s.cry
        setNeedsLayout()
      }
      let name = withUnsafeBytes(of: s.name) {
        String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
      }
      title.text = name + (s.size ? "  /  SIZE" : s.cry ? "  /  CRY" : "  /  AREA")
      back.isEnabled = s.ready
      other.isEnabled = s.ready
      replay.isEnabled = s.ready && s.replay
      compare.isEnabled = s.ready
      if s.size {
        caption.text = DexSize.caption(s)
      } else if !s.cry {
        caption.text =
          !s.loaded
          ? nil
          : model.cells.isEmpty && model.points.isEmpty
            ? "AREA UNKNOWN" : "HOENN  ·  KNOWN HABITAT"
      }
      // Keep geography and the empty scope visible as the tasks build.
      // Habitat and samples arrive only once their respective owners do.
      let fade = min(1, CGFloat(s.dim) / 16)
      plate.alpha = 1 - 0.65 * fade
      plate.setNeedsDisplay()
    }
  }
#endif
