import UIKit
import Metal

private final class HallSky: UIView {
  var scene: (any HallPainting)?
  var layout: HallLayout?
  override func draw(_ rect: CGRect) {
    guard let scene, let layout, let context = UIGraphicsGetCurrentContext() else { return }
    scene.draw(context, layout: layout, reduced: UIAccessibility.isReduceMotionEnabled)
  }
}

private final class HallCanvas: UIView {
  override class var layerClass: AnyClass { CAMetalLayer.self }
  var surface: CAMetalLayer { layer as! CAMetalLayer }
}

private let parchment = UIColor(red: 1, green: 0.96, blue: 0.83, alpha: 1)
private let foil = UIColor(red: 1, green: 0.81, blue: 0.44, alpha: 1)
private let abyss = UIColor(red: 0.023, green: 0.047, blue: 0.125, alpha: 0.97)

@MainActor private func lettering(_ label: UILabel, height: CGFloat, heavy: Bool = false,
                       color: UIColor = parchment, alignment: NSTextAlignment = .center) {
  let family = heavy ? "AvenirNextCondensed-HeavyItalic" : "AvenirNext-DemiBold"
  label.font = UIFont(name: family, size: height) ??
    .systemFont(ofSize: height, weight: heavy ? .heavy : .semibold)
  label.adjustsFontSizeToFitWidth = true
  label.minimumScaleFactor = 0.47
  label.textAlignment = alignment
  label.textColor = color
  label.baselineAdjustment = .alignCenters
  label.shadowColor = UIColor.black.withAlphaComponent(0.48)
  label.shadowOffset = CGSize(width: 0, height: 1)
}

private final class HallSeal: UIView {
  let word = UILabel()
  override init(frame: CGRect) {
    super.init(frame: frame)
    isOpaque = false
    contentMode = .redraw
    addSubview(word)
    word.accessibilityTraits = .header
  }
  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    lettering(word, height: bounds.height * 0.56, heavy: true)
    word.frame = bounds.insetBy(dx: bounds.width*0.16, dy: 0)
    word.layer.shadowColor = abyss.cgColor
    word.layer.shadowOpacity = 0.86
    word.layer.shadowRadius = 6
    word.layer.shadowOffset = .zero
  }

  override func draw(_ rect: CGRect) {
    let w = bounds.width, h = bounds.height
    guard let c = UIGraphicsGetCurrentContext(), w > 0 else { return }
    c.setFillColor(foil.cgColor)
    c.setStrokeColor(foil.cgColor)
    c.setShadow(offset: .zero, blur: 3, color: abyss.cgColor)
    for side in 0...1 {
      c.saveGState()
      if side == 1 { c.translateBy(x: w, y: 0); c.scaleBy(x: -1, y: 1) }
      c.translateBy(x: 0.16*w, y: 0.78*h)
      let size = min(w*0.12, h*0.84)
      c.scaleBy(x: size, y: size)
      c.setLineWidth(0.022)
      c.move(to: .zero)
      c.addQuadCurve(to: CGPoint(x: -0.9, y: -0.64), control: CGPoint(x: -0.64, y: -0.08))
      c.strokePath()
      for i in 0..<5 {
        let d = CGFloat(i) * 0.15 + 0.12
        for lower in [false, true] {
          c.saveGState()
          c.translateBy(x: -d, y: -d*d*0.72)
          c.rotate(by: atan(d*1.44) + (lower ? -0.52 : 0.65))
          c.move(to: .zero)
          c.addQuadCurve(to: CGPoint(x: -0.27, y: 0), control: CGPoint(x: -0.06, y: 0.09))
          c.addQuadCurve(to: .zero, control: CGPoint(x: -0.06, y: -0.09))
          c.fillPath()
          c.restoreGState()
        }
      }
      c.restoreGState()
    }
  }
}

// A narrow hand-cut edge and brass inlay frame both the individual
// inscription and the final trainer record.
private class HallPlate: UIView {
  var upright = false
  override init(frame: CGRect) {
    super.init(frame: frame)
    isOpaque = false
    contentMode = .redraw
    isAccessibilityElement = true
    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOffset = CGSize(width: 0, height: 5)
    layer.shadowRadius = 9
    layer.shadowOpacity = 0.32
  }
  required init?(coder: NSCoder) { fatalError() }

  override func draw(_ rect: CGRect) {
    let w = bounds.width, h = bounds.height
    guard let c = UIGraphicsGetCurrentContext(), w > 0, h > 0 else { return }
    let edge = min(w*0.072, h*0.2)
    let outline = UIBezierPath()
    outline.move(to: CGPoint(x: 1+edge, y: 1))
    outline.addLine(to: CGPoint(x: w-1, y: 1))
    outline.addLine(to: CGPoint(x: w-1, y: h-1-edge))
    outline.addLine(to: CGPoint(x: w-1-edge, y: h-1))
    outline.addLine(to: CGPoint(x: 1, y: h-1))
    outline.addLine(to: CGPoint(x: 1, y: edge+1))
    outline.close()
    c.saveGState()
    outline.addClip()
    let blue = UIColor(red: 0.033, green: 0.16, blue: 0.25, alpha: 0.97)
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                              colors: [abyss.cgColor, blue.cgColor, abyss.cgColor] as CFArray, locations: nil)!
    c.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: w, y: h), options: [])
    c.setFillColor(parchment.withAlphaComponent(0.045).cgColor)
    for i in 0..<3 {
      let d = CGFloat(i)*edge*0.8
      c.move(to: CGPoint(x: w-d, y: 0))
      c.addLine(to: CGPoint(x: w-d-edge*0.42, y: 0))
      c.addLine(to: CGPoint(x: w-d-edge*2.42, y: h))
      c.addLine(to: CGPoint(x: w-d-edge*2, y: h))
      c.fillPath()
    }
    c.setFillColor(foil.cgColor)
    c.fill(CGRect(x: 0, y: 0, width: w*0.45, height: 2.8))
    c.fill(CGRect(x: w*0.55, y: h-2.8, width: w*0.45, height: 3))
    if upright {
      c.setFillColor(foil.withAlphaComponent(0.58).cgColor)
      c.fill(CGRect(x: w*0.10, y: h*0.506, width: w*0.80, height: 1))
      c.translateBy(x: w*0.81, y: h*0.17)
      c.rotate(by: .pi/4)
      c.setStrokeColor(foil.cgColor)
      c.stroke(CGRect(x: -edge*0.54, y: -edge*0.54, width: edge*1.08, height: edge*1.08))
      c.fill(CGRect(x: -edge*0.27, y: -edge*0.27, width: edge*0.54, height: edge*0.54))
    }
    c.restoreGState()
    foil.setStroke()
    outline.lineWidth = 1.4
    outline.stroke()
    layer.shadowPath = outline.cgPath
  }
}

private final class HallRecordView: HallPlate {
  private let name = UILabel(), caption = UILabel()
  private let keys = [UILabel(), UILabel()], values = [UILabel(), UILabel()]

  override init(frame: CGRect) {
    super.init(frame: frame)
    upright = true
    for label in [name, caption] + keys + values { addSubview(label) }
    accessibilityIdentifier = "Hall of Fame trainer"
  }
  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    let h = bounds.height, w = bounds.width
    caption.frame = CGRect(x: w*0.1, y: h*0.074, width: w*0.55, height: h*0.16)
    lettering(caption, height: h*0.092, color: foil, alignment: .left)
    name.frame = CGRect(x: w*0.1, y: h*0.205, width: w*0.8, height: h*0.28)
    lettering(name, height: h*0.24, heavy: true, alignment: .left)
    for i in 0...1 {
      let y = h * (0.54 + CGFloat(i)*0.183)
      keys[i].frame = CGRect(x: w*0.1, y: y, width: w*0.31, height: h*0.20)
      values[i].frame = CGRect(x: w*0.43, y: y, width: w*0.46, height: h*0.20)
      lettering(keys[i], height: h*0.093, color: foil, alignment: .left)
      lettering(values[i], height: h*0.146, alignment: .right)
      values[i].font = .monospacedDigitSystemFont(ofSize: h*0.14, weight: .bold)
    }
  }

  func display(_ page: HallPage) {
    caption.text = page.caption
    name.text = page.trainer
    let rows = page.rows
    for (i, pair) in rows.enumerated() {
      keys[i].text = pair.0
      values[i].text = pair.1
    }
    accessibilityLabel = ([page.trainer] + rows.map { "\($0.0) \($0.1)" }).joined(separator: ", ")
  }
}

private final class HallRibbon: HallPlate {
  private let heading = UILabel(), detail = UILabel()
  private var hasButton = false
  override init(frame: CGRect) {
    super.init(frame: frame)
    addSubview(heading)
    addSubview(detail)
    accessibilityIdentifier = "Hall of Fame inscription"
  }
  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    let h = bounds.height, w = bounds.width
    let single = detail.isHidden
    let textWidth = w*0.88 - (hasButton ? 38 : 0)
    heading.frame = CGRect(x: w*0.06, y: single ? h*0.17 : h*0.053,
                           width: textWidth, height: single ? h*0.66 : h*0.52)
    detail.frame = CGRect(x: w*0.06, y: h*0.55, width: textWidth, height: h*0.32)
    lettering(heading, height: h*(single ? 0.49 : 0.435), heavy: true)
    lettering(detail, height: h*0.205, color: foil)
  }

  func display(_ page: HallPage) {
    hasButton = page.phase >= HallCongrats
    heading.text = page.heading
    detail.text = page.detail
    detail.isHidden = page.detail.isEmpty
    accessibilityLabel = [page.heading, page.detail].filter { !$0.isEmpty }.joined(separator: ", ")
    setNeedsLayout()
  }
}

final class HallHUD: UIView {
  private let sky = HallSky()
  private let canvas = HallCanvas()
  private let title = HallSeal(), record = HallRecordView(), ribbon = HallRibbon()
  private let advance = UIButton(type: .custom)
  private let fade = UIView()
  private weak var model: HallOfFame?
  private var layout: HallLayout?
  private var displayed: HallPage?
  private var generation = 0
  private var requested = [HallCard]()
  private var female = false
  private var cast: HallCast?
  private var stage: HallStage?
  private let roll = UIStackView()
  private let lines = (0..<CreditLines).map { _ in UILabel() }
  private let loading = DispatchQueue(label: "credits.models", qos: .userInitiated)
  private var journey: HallCast?
  private var needed: [Int32]?
  private var busy = false, waiting = 0
  private var printed: CreditSignal?


  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    canvas.isHidden = true
    sky.isHidden = true
    sky.isUserInteractionEnabled = false
    sky.contentMode = .redraw
    canvas.isUserInteractionEnabled = false
    canvas.accessibilityElementsHidden = true
    canvas.surface.pixelFormat = .bgra8Unorm_srgb
    canvas.surface.framebufferOnly = true
    advance.accessibilityIdentifier = "Hall of Fame continue"
    advance.accessibilityLabel = "Continue to credits"
    advance.setImage(UIImage(systemName: "a.circle.fill", withConfiguration:
      UIImage.SymbolConfiguration(pointSize: 27, weight: .bold)), for: .normal)
    advance.tintColor = foil
    advance.addAction(UIAction { [weak self] _ in
        guard let model = self?.model, model.ready else { return }
      model.advance()
      UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }, for: .touchUpInside)
    fade.isUserInteractionEnabled = false
    roll.axis = .vertical
    roll.distribution = .fillEqually
    roll.isUserInteractionEnabled = false
    roll.isHidden = true
    lines.forEach { roll.addArrangedSubview($0) }
    for v in [title, record, ribbon, advance, roll, fade] { addSubview(v) }
  }
  required init?(coder: NSCoder) { fatalError() }

  override func didMoveToSuperview() {
    super.didMoveToSuperview()
    sky.removeFromSuperview()
    canvas.removeFromSuperview()
    if let host = superview, let deck = host.subviews.first(where: { $0 is Controls }) {
      host.insertSubview(canvas, belowSubview: deck)
      host.insertSubview(sky, belowSubview: deck)
    } else if superview != nil {
      insertSubview(canvas, at: 0)
      insertSubview(sky, at: 0)
    }
  }

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    !advance.isHidden && advance.frame.contains(point)
  }

  func arrange(_ layout: Layout, available: CGRect) {
    frame = layout.screen
    canvas.frame = canvas.superview === self ? bounds : frame
    sky.frame = canvas.frame
    let area = available.offsetBy(dx: -frame.minX, dy: -frame.minY)
    guard area.width >= 200, area.height >= 165, !bounds.isEmpty else {
      sky.isHidden = true
      self.layout = nil
      isHidden = true
      canvas.isHidden = true
      return
    }
    let g = HallLayout(bounds: bounds, area: area)
    self.layout = g
    sky.layout = g
    sky.setNeedsDisplay()
    title.frame = g.title
    record.transform = .identity
    record.frame = g.card
    ribbon.transform = .identity
    ribbon.frame = g.ribbon
    advance.frame = g.advance
    fade.frame = bounds
    roll.frame = g.lines.insetBy(dx: 12, dy: 4)
    printed = nil
    let scale = min(traitCollection.displayScale, sqrt(1_800_000 / (bounds.width*bounds.height)))
    canvas.surface.drawableSize = CGSize(width: ceil(bounds.width*scale), height: ceil(bounds.height*scale))
    displayed = nil
  }

  private func clear() {
    generation += 1
    isHidden = true
    canvas.isHidden = true
    displayed = nil
    requested.removeAll()
    printed = nil
    journey = nil
    needed = nil
    busy = false
    waiting = 0
    roll.isHidden = true
    title.isHidden = false
    model = nil
    stage = nil
    cast = nil
  }

  private func prepareStage(_ model: HallOfFame, female: Bool) {
    if model === self.model && self.female == female { return }
    clear()
    self.model = model
    self.female = female
    guard let device = MTLCreateSystemDefaultDevice() else { return }
    canvas.surface.device = device
    let token = generation
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let stage = try? HallStage(device)
      DispatchQueue.main.async { [weak self] in
        guard let self, self.generation == token else { return }
        self.stage = stage
      }
    }
  }

  // Compile while the sockets are registering. The records become readable
  // only at save time, leaving the save animation to stream the meshes.
  private func prepare(_ page: HallPage, model: HallOfFame) {
    if printed != nil || !requested.isEmpty && requested != page.team { clear() }
    prepareStage(model, female: page.labels.female)
    if page.phase == HallLeave { loadRide([]) }
    guard !page.team.isEmpty, requested.isEmpty, let device = canvas.surface.device else { return }
    requested = page.team
    let token = generation
    DispatchQueue.global(qos: .userInitiated).async { [weak self, root = content] in
      let batch = try? HallCast(device, root: root, page: page)
      DispatchQueue.main.async { [weak self] in
        guard let self, self.generation == token else { return }
        self.cast = batch
      }
    }
  }

  private func loadRide(_ ids: [Int32]) {
    guard !busy, needed != ids, let device = canvas.surface.device else { return }
    let token = generation
    needed = ids
    busy = true
    loading.async { [weak self, previous = journey, female, root = content] in
      let batch = try? HallCast(device, root: root, female: female, needed: ids, previous: previous)
      DispatchQueue.main.async { [weak self] in
        guard let self, self.generation == token else { return }
        self.journey = batch
        self.busy = false
      }
    }
  }

  private func ride(_ credits: CreditFrame, model: HallOfFame) {
    let s = credits.signal
    prepareStage(model, female: s.female)
    cast = nil
    displayed = nil
    loadRide(credits.needed)
    guard printed?.frame != s.frame else { return }
    guard let layout, let stage, let journey, let drawable = canvas.surface.nextDrawable(),
      let command = stage.encode(credits, cast: journey, layout: layout,
        reduced: UIAccessibility.isReduceMotionEnabled, into: drawable.texture) else {
      canvas.isHidden = true
      isHidden = true
      return
    }
    command.present(drawable)
    command.commit()
    canvas.isHidden = false
    isHidden = false
    title.isHidden = true
    ribbon.isHidden = true
    record.isHidden = true
    advance.isHidden = true
    roll.isHidden = credits.lines.isEmpty
    if printed?.page != s.page {
      let size = min(23, roll.bounds.height / CGFloat(CreditLines) * 0.76)
      for (label, row) in zip(lines, credits.lines) {
        lettering(label, height: size, heavy: row.heading, color: row.heading ? foil : parchment)
        label.text = row.text
      }
    }
    roll.alpha = CGFloat(s.ink)/16
    fade.backgroundColor = .black
    fade.alpha = credits.shade
    printed = s
  }

  func update(_ input: HallOfFame?) {
    if let input, let scene = input.painting, layout != nil {
      if sky.scene == nil {
        clear()
        model = input
        title.isHidden = true
        ribbon.isHidden = true
        record.isHidden = true
        fade.alpha = 0
        advance.accessibilityLabel = "Return to title"
      }
      sky.scene = scene
      sky.isHidden = false
      sky.setNeedsDisplay()
      isHidden = false
      advance.isHidden = !input.ready
      return
    }
    if sky.scene != nil {
      sky.isHidden = true
      sky.scene = nil
      advance.accessibilityLabel = "Continue to credits"
      clear()
    }
    if let input, let credits = input.credits { ride(credits, model: input); return }
    guard let input, let page = input.page else {
      // The cartridge blanks the screen while freeing the ceremony. Keep
      // the warmed Metal resources briefly without covering that handoff.
      if displayed?.phase == HallLeave && waiting < 16 {
        isHidden = true
        canvas.isHidden = true
        waiting += 1
        return
      }
      if model != nil || !isHidden { clear() }
      return
    }
    prepare(page, model: input)
    guard let layout, let stage, page.phase < HallSummon || cast != nil else {
      canvas.isHidden = true
      isHidden = true
      return
    }
    let old = displayed
    let s = page.signal
    guard old?.signal.frame != s.frame else { return }
    let quiet = UIAccessibility.isReduceMotionEnabled
    guard let drawable = canvas.surface.nextDrawable(),
      let command = stage.encode(page, cast: cast, layout: layout, reduced: quiet, into: drawable.texture)
    else { return }
    command.present(drawable)
    command.commit()
    displayed = page
    isHidden = false
    canvas.isHidden = false

    let age = CGFloat(page.phaseAge)
    let changed = old?.phase != page.phase || old?.signal.index != s.index
    if changed {
      title.word.text = page.title
      ribbon.display(page)
      ribbon.isHidden = page.heading.isEmpty
    }
    if page.phase >= HallTrainer &&
       (changed || old?.signal.hours != s.hours || old?.signal.minutes != s.minutes) {
      record.display(page)
    }
    let showCard = page.phase >= HallCongrats || (page.phase == HallTrainer && age >= 118)
    record.isHidden = !showCard
    advance.isHidden = !s.ready
    if !quiet {
      let enter = page.phase == HallLeave ? 0 : pow(max(0, 1-age/14), 3)
      ribbon.alpha = 1-enter
      ribbon.transform = CGAffineTransform(translationX: -32*enter, y: 6*enter)
      let slide = page.phase == HallTrainer ? pow(min(1, max(0, 1-(age-118)/31)), 3) : 0
      record.alpha = 1-slide
      record.transform = CGAffineTransform(translationX: -44*slide, y: 0)
    } else {
      ribbon.alpha = 1
      record.alpha = 1
      ribbon.transform = .identity
      record.transform = .identity
    }
    if s.ready && old?.signal.ready != true {
      UIAccessibility.post(notification: .layoutChanged, argument: ribbon)
    }
    fade.backgroundColor = page.phase == HallLeave ? .black : parchment
    let alpha = page.phase == HallSaving ? max(0, 1-age/19) : CGFloat(s.fade)/16
    fade.alpha = quiet && page.phase != HallLeave ? 0 : alpha
  }
}
