#if canImport(ModelImport)
  import ModelImport
#endif
import simd

/// The title animates numbered channels, not arbitrary glTF clips. Build
/// those channel relations from the solvers. Never infer a match just from
/// a file name, a joint count, or the color of an atlas.
nonisolated enum PersonalGLBRetarget {
  typealias V = SIMD3<Float>
  typealias Model = PersonalGLB.Model
  typealias Rig = SkinLayout

  static func prepare(_ model: inout Model, entry: [String: Any]) throws -> Bool {
    guard let species = entry["species"] as? Int,
      let national = [97: 97, 130: 130, 345: 332, 406: 384][species]
    else {
      // Only regular opening actors have already gone through a separate
      // fitter. A shiny slot can have a completely different source rig.
      return model.fitted
    }
    guard entry["national"] as? Int == national, entry["form"] as? String == "normal",
      entry["shiny"] is Bool, let height = entry["heightDm"] as? Int
    else { return false }
    // Both palettes use the regular actor's choreography. Leave the real
    // catalog identity and every supplied material with the original entry.
    var standard = entry
    standard["shiny"] = false
    var fit = model
    switch national {
    case 97:
      bodyFirst(&fit)
      if fit.mesh.joints.isEmpty { try PersonalFigure.prepare(&fit, entry: standard) }
      guard let skin = PersonalFigure.pendulumRig.align(&fit.mesh),
        pendulum(fit, skin, height)
      else { return false }
    case 130:
      guard let skin = seaRig.align(&fit.mesh), sea(fit, skin) else { return false }
    case 332:
      guard let skin = thornRig.align(&fit.mesh, controls: ["RootJaw"], coincident: ["RootJaw"]),
        upright(fit, skin, legs: [1, 4], arms: [10, 38], head: 14),
        simd_distance(fit.mesh.joints[0].point, fit.mesh.joints[7].point)
          < (fit.mesh.high - fit.mesh.low).max() * 0.03,
        fit.mesh.joints[16].point.y > fit.mesh.joints[15].point.y,
        fit.mesh.joints[15].point.y > fit.mesh.joints[14].point.y
      else { return false }
      bodyFirst(&fit)
      try PersonalFigure.prepare(&fit, entry: standard)
    default:
      if fit.mesh.joints.isEmpty, entry["shiny"] as? Bool == true {
        do {
          guard try PersonalCoil.fitSculpture(&fit) else { return false }
        } catch is PersonalGLB.Failure {
          // Unsupported geometry is still the user's valid static model.
          return false
        }
      } else if fit.mesh.joints.count == 41 {
        guard let skin = straightRig.align(&fit.mesh, coincident: ["Hips", "Spine1"]),
          straight(fit, skin)
        else { return false }
        try PersonalCoil.fit(&fit, entry: standard)
      }
      guard let skin = coilRig.align(&fit.mesh, coincident: ["Head"]), coil(&fit, skin) else {
        return false
      }
    }
    PersonalFinish.apply(&fit, entry: standard)
    model = fit
    return true
  }

  // Exporters may enumerate the face before the body. Keep the association
  // of each draw, UVs, source image, sampler and every user material intact.
  private static func bodyFirst(_ model: inout Model) {
    guard model.mesh.parts.count == 2, model.mesh.textures.count == 2,
      model.mesh.parts[0].texture == 1, model.mesh.parts[1].texture == 2
    else { return }
    func span(_ part: GLB.Part) -> Float {
      var low = Float.infinity
      var high = -Float.infinity
      for v in part.vertices {
        low = min(low, v.point.x)
        high = max(high, v.point.x)
      }
      return high - low
    }
    guard span(model.mesh.parts[1]) > 2 * span(model.mesh.parts[0]) else { return }
    model.mesh.textures.swapAt(0, 1)
    model.mesh.parts = model.mesh.parts.reversed().enumerated().map { i, part in
      GLB.Part(
        vertices: part.vertices, indices: part.indices, skinned: part.skinned, texture: i + 1)
    }
  }

  private static func series(_ stem: String, _ range: ClosedRange<Int>) -> [String] {
    range.map { stem + String($0) }
  }

  // Two independent roots turn about the same point during the breach.
  // The fins interrupt the order of the tail and neck, not their chains.
  static var seaRig: Rig {
    var rig = Rig()
    let tail = rig.chain(["Hips"] + series("Tail", 1...3))
    rig.chain(["FeelerD"], from: tail)
    let middle = rig.chain(series("Tail", 4...5), from: tail)
    rig.chain(["FeelerE"], from: middle)
    rig.chain(series("Tail", 6...9), from: middle)
    let spine = rig.chain(series("Spine", 1...5))
    rig.chain(["FeelerC"], from: spine)
    let neck = rig.chain(["Neck"], from: spine)
    rig.chain(["FeelerB"], from: neck)
    let head = rig.chain(["Head"], from: neck)
    for side in ["L", "R"] {
      rig.chain([side + "Ear"], from: head)
      rig.chain(series(side + "FeelerA", 1...6), from: head)
    }
    let beak = rig.chain(["UpperBeak"], from: head)
    rig.chain(["LowerBeak", "Tongue1", "Tongue2"], from: beak)
    rig.chain(["Teeth"], from: beak)
    return rig
  }

  static var thornRig: Rig {
    var rig = Rig()
    let hips = rig.chain(["Hips"])
    for side in ["L", "R"] {
      rig.chain(["Thigh", "Leg", "Foot"].map { side + $0 }, from: hips)
    }
    let chest = rig.chain(["Spine1", "Spine2"])
    func arm(_ side: String) {
      rig.chain(["Shoulder", "Arm", "ForeArm", "Hand"].map { side + $0 }, from: chest)
    }
    arm("L")
    let head = rig.chain(["Neck", "Head"], from: chest)
    let cap = rig.chain(["HairA1"], from: head)
    rig.chain(["HairA2"], from: cap)
    for corner in ["HairB", "HairC", "LHair", "RHair"] {
      rig.chain(series(corner, 1...3), from: cap)
    }
    let mouth = rig.chain(["RootJaw"], from: head)
    for plate in ["JawA", "LJawB", "LJawC", "LJawD", "RJawB", "RJawC", "RJawD"] {
      rig.chain([plate], from: mouth)
    }
    arm("R")
    return rig
  }

  static var straightRig: Rig {
    var rig = Rig()
    let root = rig.chain(["Waist"])
    rig.chain(["Hips"] + series("Tail", 1...15), from: root)
    let chest = rig.chain(["Spine1", "Spine2"], from: root)
    for side in ["L", "R"] {
      let hand = rig.chain(["Arm", "ForeArm", "Hand"].map { side + $0 }, from: chest)
      for digit in ["A", "B", "C"] {
        rig.chain(series(side + "Finger" + digit, 1...2), from: hand)
      }
    }
    rig.chain(["Neck1", "Neck2", "Head", "Jaw"], from: chest)
    return rig
  }

  static var coilRig: Rig {
    var rig = Rig()
    rig.chain(series("Spine", 0...35))
    let head = rig.chain(["Head"], from: 0)
    rig.chain(["Jaw"], from: head)
    for side in ["L", "R"] {
      let hand = rig.chain(["Arm", "Fore", "Hand"].map { side + $0 }, from: 4)
      for digit in ["A", "B", "C"] { rig.chain([side + "Claw" + digit], from: hand) }
    }
    for side in ["L", "R"] {
      rig.chain([side + "Horn", side + "HornTip"], from: head)
      rig.chain([side + "Barbel"], from: head)
    }
    return rig
  }

  // Test pivot order and the actual region each channel moves. All
  // distances are fractions of the input's size, independent of its units.
  private static func sea(_ model: Model, _ skin: [V]) -> Bool {
    let size = model.mesh.high - model.mesh.low
    let p = model.mesh.joints.map { ($0.point - model.mesh.low) / size }
    guard size.z > size.x, size.z > size.y, size.y > 0.3 * size.z,
      simd_distance(p[0], p[12]) < 0.03, p[0].y < 0.3, p[11].z < 0.2,
      p[20].z > 0.7, p[20].y > 0.5, p[35].y > p[36].y,
      skin[35].y > skin[36].y
    else { return false }
    for i in [1, 2, 3, 5, 6, 8, 9, 10, 11] {
      let j = model.mesh.joints[i].parent
      guard p[i].z < p[j].z, skin[i].z < skin[j].z else { return false }
    }
    for i in [13, 14, 15, 16, 18] where p[i].y <= p[model.mesh.joints[i].parent].y { return false }
    return p[27].x > 0.8 && p[34].x < 0.2 && skin[27].x > skin[34].x
  }

  private static func upright(
    _ model: Model, _ skin: [V], legs: [Int], arms: [Int], head: Int
  ) -> Bool {
    let size = model.mesh.high - model.mesh.low
    let p = model.mesh.joints.map { ($0.point - model.mesh.low) / size }
    guard size.x > 0.6 * size.y, size.x < 2 * size.y, size.y > size.z,
      p[head].y > 0.5, p[head].y > p[0].y, skin[head].y > skin[0].y
    else { return false }
    for side in 0...1 {
      let sign: Float = side == 0 ? 1 : -1
      let leg = legs[side]
      let arm = arms[side]
      guard p[leg + 2].y < 0.2, (p[leg + 2].x - p[0].x) * sign > 0.02,
        (p[arm + 2].x - p[0].x) * sign > 0.2, skin[arm + 2].y > skin[leg].y
      else { return false }
      for k in 0...1 {
        let l = leg + k
        let a = arm + k
        guard p[l].y - p[l + 1].y > 0.025, skin[l].y > skin[l + 1].y,
          (p[a + 1].x - p[a].x) * sign > 0.025, (skin[a + 1].x - skin[a].x) * sign > 0
        else { return false }
      }
    }
    return true
  }

  private static func pendulum(_ model: Model, _ skin: [V], _ height: Int) -> Bool {
    guard upright(model, skin, legs: [21, 36], arms: [13, 28], head: 7),
      skin[45].x > skin[15].x, skin[45].y < skin[15].y, skin[46].x > skin[47].x
    else { return false }
    for i in 41...45 where model.mesh.joints[i].point.y >= model.mesh.joints[i - 1].point.y {
      return false
    }
    // HypnoRig restores the hidden eyes by one fixed world translation.
    // A similarly named rig with all looks stacked on the face is unsafe.
    let rate = PersonalFigure.Grid(model, height).rate
    guard rate.isFinite, rate > 0 else { return false }
    let middle = (skin[46] + skin[47]) * 0.5
    for i in 48...56 {
      let open = i < 50 ? skin[i - 2] : middle
      guard simd_distance((open - skin[i]) * rate, V(0, 185, 160)) < 24 else { return false }
    }
    return true
  }

  private static func straight(_ model: Model, _ skin: [V]) -> Bool {
    let size = model.mesh.high - model.mesh.low
    let p = model.mesh.joints.map { ($0.point - model.mesh.low) / size }
    for i in 2...16 {
      guard p[i].z < p[i - 1].z, abs(p[i].y - p[0].y) < 0.06,
        abs(p[i].x - p[0].x) < 0.06, skin[i].z < skin[i - 1].z
      else { return false }
    }
    return p[21].x > p[20].x && p[20].x > p[19].x
      && p[30].x < p[29].x && p[29].x < p[28].x
      && skin[21].x > skin[30].x && skin[40].z > skin[39].z
  }

  private static func coil(_ model: inout Model, _ skin: [V]) -> Bool {
    let rest = RayquazaRig.bindCurve.nodes
    let p = model.mesh.joints.map(\.point)
    guard rest.count == 36, skin[40].x > skin[46].x,
      p[40].x > p[39].x, p[39].x > p[38].x, p[46].x < p[45].x, p[45].x < p[44].x
    else { return false }
    // A pre-fitted model must already follow the animator's bind curve.
    // Allow a different global scale and translation, never a new pose.
    let scale = simd_distance(rest[0], rest[18]) / simd_distance(p[0], p[18])
    guard scale.isFinite, scale > 0 else { return false }
    for i in 0...36 {
      let delta = rest[i == 36 ? 0 : i] - rest[4]
      guard simd_distance((p[i] - p[4]) * scale, delta) < 0.02 else { return false }
    }
    guard !model.fitted else { return true }
    func placed(_ v: V) -> V { (v - p[4]) * scale }
    model.mesh.low = placed(model.mesh.low)
    model.mesh.high = placed(model.mesh.high)
    model.mesh.joints = model.mesh.joints.map {
      GLB.Joint(name: $0.name, parent: $0.parent, point: placed($0.point))
    }
    for i in model.mesh.parts.indices {
      for j in model.mesh.parts[i].vertices.indices {
        model.mesh.parts[i].vertices[j].point = placed(model.mesh.parts[i].vertices[j].point)
      }
    }
    model.fitted = true
    return true
  }
}
