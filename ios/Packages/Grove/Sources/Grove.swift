import Meadow
import MetalCore
import MetalKit
import UIKit

private typealias Matrix = simd_float4x4

private func projection(_ eye: V, center: V, width: Float, aspect: Float) -> Matrix {
  let z = normalize(eye - center)
  let x = normalize(cross(V(0, 1, 0), z))
  let y = cross(z, x)
  let view = Matrix(rows: [
    SIMD4<Float>(x, -dot(x, eye)), SIMD4<Float>(y, -dot(y, eye)),
    SIMD4<Float>(z, -dot(z, eye)), SIMD4<Float>(0, 0, 0, 1),
  ])
  let orthographic = Matrix(diagonal: SIMD4<Float>(2 / width, 2 * aspect / width, -1 / 40, 1))
  return orthographic * view
}

private func hinge(_ center: V, _ angle: Float) -> Matrix {
  var m = Matrix(simd_quatf(angle: angle, axis: V(0, 0, 1)))
  m.columns.3 = SIMD4<Float>(center, 1) - m * SIMD4<Float>(center, 0)
  return m
}

private struct Garden {
  let engine: RenderDevice
  let shadows: ShadowMap
  let models: GroveMeshes
  let material, normals, casting: MTLRenderPipelineState
  let white: MTLTexture

  init(device: MTLDevice, samples: Int, palette: Blossom) throws {
    let gpu = try RenderDevice(device, samples: samples)
    engine = gpu
    shadows = try ShadowMap(device: device, size: 1536)
    models = try GroveMeshes(device, flower: palette)
    material = try MeadowStyle.pipeline(.surface, on: gpu)
    normals = try MeadowStyle.pipeline(.normals, on: gpu)
    casting = try MeadowStyle.pipeline(.shadow, on: gpu)
    let desc = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
    guard let solid = device.makeTexture(descriptor: desc) else {
      throw RenderDevice.Failure.allocation
    }
    var pixel = UInt32.max
    solid.replace(
      region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &pixel, bytesPerRow: 4)
    white = solid
  }

  func draw(
    _ view: MTKView, state: GardenState, time: Float, yaw: Float, width: Float,
    trail: Point, inspecting: Bool, pulse: Float
  ) {
    guard let pass = view.currentRenderPassDescriptor, let target = view.currentDrawable,
      let buffer = engine.beginFrame()
    else { return }
    let aspect = Float(view.bounds.width / view.bounds.height)
    let eye = V(0, 7.65, 8)
    var frame = MeadowFrame()
    frame.eye = SIMD4<Float>(eye, 1)
    frame.clip = projection(eye, center: V(0, 0.65, 0), width: width, aspect: aspect)
    frame.light = projection(V(7, 14, 5), center: .zero, width: 15, aspect: 1)
    let bee = state.position
    let lift = 0.74 + 0.085 * sin(time * 5) + 0.22 * pulse
    frame.player = SIMD4<Float>(bee.x, bee.y, time, aspect)
    frame.contacts.0 = SIMD4<Float>(bee.x, bee.y, 4.2, 0.48 - 0.17 * pulse)
    frame.contacts.1 = SIMD4<Float>(state.target.x, state.target.y, 6.5, 0.36)
    frame.turf.direction.w = -2
    frame.turf.tracks.0 = SIMD4<Float>(bee.x, bee.y, 0.91, 0.73)
    frame.turf.tracks.1 = SIMD4<Float>(trail.x, trail.y, 0.46, 0.68)
    frame.turf.fronts.0 = SIMD4<Float>(bee.x, bee.y, (1 - pulse) * 2, pulse)
    let wing = 0.34 + sin(time * 34) * 0.75
    let roll = hinge(.zero, 0.058 * sin(time * 4))
    let bones = [
      roll, roll * hinge(V(-0.17, 0.20, 0), -wing), roll * hinge(V(0.17, 0.20, 0), wing),
    ]
    func encode(_ pass: MTLRenderPassDescriptor, _ shadow: Bool) {
      guard let enc = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
      enc.label = shadow ? "Grove shadows" : "Grove sunlight"
      enc.setRenderPipelineState(shadow ? casting : inspecting ? normals : material)
      enc.setDepthStencilState(engine.depth)
      frame.bind(enc, casting: shadow)
      if shadow {
        enc.setDepthBias(0.00008, slopeScale: 1.4, clamp: 0.002)
      } else {
        enc.setFragmentTexture(white, index: 0)
        enc.setFragmentTexture(shadows.texture, index: 2)
      }
      func draw(
        _ model: Model, _ kind: UInt32, at point: Point = .zero, heading: Float = 0,
        lift: Float = 0, joints: [Matrix] = []
      ) {
        var draw = MeadowDraw(flags: SIMD4(kind, 0, joints.isEmpty ? 0 : 1, shadow ? 1 : 0))
        draw.pose = SIMD4<Float>(point.x, point.y, heading, 0)
        draw.motion.x = lift
        if kind == 6 { draw.action.z = 1 }
        if let skin = model.skin {
          MeshSlice.bindSkin(enc, buffer: skin, offset: 0, joints: joints)
          draw.action.w = 1
        }
        draw.encode(enc, mesh: model.slice)
      }
      // Keep the shader's required palette and skin bindings valid for static
      // geometry too. No skin index is fetched for a non-skinned draw.
      draw(models.pollinator, 8, at: bee, heading: yaw, lift: lift, joints: bones)
      draw(models.blossom, 8, at: state.target, joints: [hinge(.zero, sin(time * 2.5) * 0.10)])
      draw(models.garden, 1)
      if !shadow {
        draw(models.floor, 1)
        draw(models.grass, 6)
      }
      enc.endEncoding()
    }
    encode(shadows.pass(), true)
    encode(pass, false)
    buffer.present(target)
    buffer.commit()
  }
}

// The same controller is used with a real cartridge and by the ROM-free scene.
@MainActor public final class GroveController: UIViewController, MTKViewDelegate {
  var openShelf: (() -> Void)?
  var cartridge: ((Int32) -> GardenState?)?
  var save: (() throws -> Void)?
  var finish: (() throws -> Void)?
  var failure: Error?
  var flower = Blossom.sunrise
  private var garden: Garden?
  private var screen: MTKView?
  private var state = GardenState()
  private var elapsed: Double = 0
  private var last: CFTimeInterval?
  private var remainder: Double = 0
  private var trail = Point.zero
  private var yaw: Float = 0.55
  private var pulse: Float = 0
  private var destination: Point?
  private var inspecting = false
  private var visits = 0
  private let counter = UILabel()
  private let mode = UIButton(type: .system)
  private var width: Float { max(5.8, 5.7 * Float(view.bounds.width / max(1, view.bounds.height))) }

  public override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    do {
      if let failure { throw failure }
      guard let device = MTLCreateSystemDefaultDevice() else {
        throw RenderDevice.Failure.unavailable
      }
      let surface = MTKView(frame: view.bounds, device: device)
      surface.colorPixelFormat = .bgra8Unorm_srgb
      surface.depthStencilPixelFormat = .depth32Float
      surface.sampleCount = device.supportsTextureSampleCount(4) ? 4 : 1
      surface.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      surface.preferredFramesPerSecond = 60
      garden = try Garden(device: device, samples: surface.sampleCount, palette: flower)
      screen = surface
      view.addSubview(surface)
      surface.delegate = self
      surface.addGestureRecognizer(
        UITapGestureRecognizer(target: self, action: #selector(steer(_:))))
      surface.addGestureRecognizer(
        UIPanGestureRecognizer(target: self, action: #selector(steer(_:))))
      NotificationCenter.default.addObserver(
        self, selector: #selector(suspend),
        name: UIApplication.willResignActiveNotification, object: nil)
      NotificationCenter.default.addObserver(
        self, selector: #selector(foreground),
        name: UIApplication.didBecomeActiveNotification, object: nil)
    } catch { showFailure(error) }
    func place(
      _ button: UIButton, _ symbol: String, _ label: String, _ invoke: @escaping () -> Void
    ) {
      button.setImage(UIImage(systemName: symbol), for: .normal)
      button.accessibilityLabel = label
      button.tintColor = .white
      button.backgroundColor = UIColor(red: 0.05, green: 0.18, blue: 0.19, alpha: 0.68)
      button.layer.cornerRadius = 22
      button.addAction(UIAction { _ in invoke() }, for: .touchUpInside)
      button.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(button)
      NSLayoutConstraint.activate([
        button.widthAnchor.constraint(equalToConstant: 44),
        button.heightAnchor.constraint(equalToConstant: 44),
        button.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
      ])
    }
    if let openShelf {
      let shelf = UIButton(type: .system)
      place(shelf, "square.grid.2x2.fill", "Library") { [weak self] in
        self?.suspend()
        openShelf()
      }
      shelf.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16)
        .isActive = true
    }
    place(mode, "cube", "Inspect normals") { [weak self] in
      guard let self else { return }
      self.inspecting.toggle()
      self.mode.accessibilityValue = self.inspecting ? "Normals" : "Sunlight"
      self.mode.setImage(
        UIImage(systemName: self.inspecting ? "sun.max.fill" : "cube"), for: .normal)
    }
    mode.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16)
      .isActive = true
    if failure == nil {
      counter.text = "  Guide the bee to the flower  "
      counter.font = .systemFont(ofSize: 15, weight: .semibold)
      counter.backgroundColor = mode.backgroundColor
      counter.textColor = .white
      counter.layer.cornerRadius = 16
      counter.clipsToBounds = true
      counter.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(counter)
      NSLayoutConstraint.activate([
        counter.bottomAnchor.constraint(
          equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -14),
        counter.heightAnchor.constraint(equalToConstant: 32),
        counter.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      ])
    }
  }

  private func showFailure(_ error: Error) {
    failure = error
    let label = UILabel(frame: view.bounds.insetBy(dx: 24, dy: 90))
    label.textColor = .white
    label.numberOfLines = 0
    label.text = "Grove could not open. \(error)"
    view.addSubview(label)
  }

  @objc private func steer(_ gesture: UIGestureRecognizer) {
    let pixel = gesture.location(in: view)
    let ndc = Point(Float(pixel.x - view.bounds.midX), Float(pixel.y - view.bounds.midY))
    destination = ndc * Point(1, 1.5186) * (width / Float(view.bounds.width)) * 24
  }
  @objc private func suspend() {
    screen?.isPaused = true
    do { try save?() } catch { showFailure(error) }
  }
  @objc private func foreground() {
    if view.window != nil && presentedViewController == nil { play() }
  }
  func play() {
    guard failure == nil else { return }
    last = nil
    screen?.isPaused = false
  }
  func close() throws {
    screen?.isPaused = true
    try finish?()
    NotificationCenter.default.removeObserver(self)
    finish = nil
    save = nil
    cartridge = nil
  }
  public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
  public func draw(in view: MTKView) {
    let now = CACurrentMediaTime()
    let dt = min(0.1, now - (last ?? now))
    last = now
    elapsed += dt
    remainder += dt * 59.7275
    while remainder >= 1 {
      remainder -= 1
      let previous = state
      let keys = state.keys(toward: destination)
      if let cartridge {
        if let sample = cartridge(keys) { state = sample }
      } else {
        state.step(keys)
      }
      if state.flower != previous.flower {
        visits += 1
        counter.text = "  Pollinated  ·  \(visits)  "
        pulse = 1
      }
      pulse = max(0, pulse - 0.025)
      let delta = state.position - previous.position
      let heading = delta == .zero ? 0.55 + 0.28 * sin(Float(elapsed) * 2) : atan2(delta.x, delta.y)
      yaw += atan2(sin(heading - yaw), cos(heading - yaw)) * 0.15
      trail += (state.position - trail) * 0.12
    }
    garden?.draw(
      view, state: state, time: Float(elapsed), yaw: yaw, width: width,
      trail: trail, inspecting: inspecting, pulse: pulse)
  }
}
