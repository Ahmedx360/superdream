#if canImport(ModelImport)
  import ModelImport
#endif
// Qualify the source's own eye and iris atlas before handing its label to
// the animation system. A mislabeled model remains a static, full-body fit.
import Foundation
import simd

nonisolated enum PersonalFinish {
  typealias V = SIMD3<Float>
  typealias U = SIMD2<Float>
  typealias Model = PersonalGLB.Model
  typealias Part = GLB.Part

  struct Frame {
    let center: V
    let size: Float
  }

  struct Window {
    let low, high: U

    // Check each destination the animator can select, not the red spare
    // cell. A blank or transparent frame means the input stays static.
    func populated(_ pixels: GLB.Pixels) -> Bool {
      let w = pixels.width
      let h = pixels.height
      let edge = U(Float(w), Float(h))
      let lo = low * edge
      let hi = high * edge
      for k in 0..<7 {
        let originX = k % 2 * (w / 2)
        let originY = k / 2 * (h / 4)
        var dark = 255
        var light = 0
        let stepX = max(1, Int(hi.x - lo.x) / 48)
        let stepY = max(1, Int(hi.y - lo.y) / 24)
        for y in stride(from: Int(lo.y), through: Int(hi.y), by: stepY) {
          for x in stride(from: Int(lo.x), through: Int(hi.x), by: stepX) {
            let p = 4 * ((y + originY) * w + x + originX)
            if pixels.rgba[p + 3] < 128 { continue }
            let luma =
              (Int(pixels.rgba[p]) + 2 * Int(pixels.rgba[p + 1]) + Int(pixels.rgba[p + 2])) / 4
            dark = min(dark, luma)
            light = max(light, luma)
          }
        }
        if light - dark < 10 { return false }
      }
      return true
    }
  }

  enum Sheet {
    case pair(Int, Window)
    case iris(Int)

    func name(_ image: String?, pixels: GLB.Pixels) -> String? {
      guard pixels.width == pixels.height, pixels.width >= 32, pixels.width.isMultiple(of: 4),
        let label = GLB.Texture.label(image)
      else { return nil }
      let id: Int
      let suffix: String
      switch self {
      case .pair(let n, let window):
        guard window.populated(pixels) else { return nil }
        id = n
        suffix = "_Eye1"
      case .iris(let n):
        id = n
        suffix = "_Iris1"
      }
      let stem = label.hasSuffix(".png") ? String(label.dropLast(4)) : label
      guard stem.hasPrefix(String(format: "pm%04d_", id)), stem.hasSuffix(suffix) else {
        return nil
      }
      return label
    }
  }

  // SpeciesAppearance shifts the packed coordinates by integral cells.
  // Check that the *whole* rest island is inside the first of the 2x4
  // cells, including its margin. Negative integer repeats are common.
  static func paired(_ part: Part) -> Window? {
    guard let first = part.vertices.first else { return nil }
    let origin = U(floor(first.uv.x), floor(first.uv.y))
    var low = U(repeating: 1)
    var high = U.zero
    for v in part.vertices {
      let p = v.uv - origin
      guard p.x >= 1 / 1024, p.y >= 1 / 1024, p.x <= 511 / 1024, p.y <= 255 / 1024
      else { return nil }
      low = simd_min(low, p)
      high = simd_max(high, p)
    }
    let span = high - low
    return span.x > 0.25 && span.y > 0.04 ? Window(low: low, high: high) : nil
  }

  private static func frame(_ model: Model, _ eye: Part, _ head: Int, parked: Bool) -> Frame? {
    var left = Float.infinity
    var right = -Float.infinity
    for part in model.mesh.parts {
      for v in part.vertices where v.skin[0] == head {
        left = min(left, v.point.x)
        right = max(right, v.point.x)
      }
    }
    var low = V(repeating: .infinity)
    var high = V(repeating: -.infinity)
    for v in eye.vertices where !parked || v.skin[0] == 46 || v.skin[0] == 47 {
      low = simd_min(low, v.point)
      high = simd_max(high, v.point)
    }
    let reach = high.x - low.x
    let face = right - left
    let size = max(2.5 * reach, 1.4 * face)
    guard reach > 0, face > 0, size.isFinite, size < (model.mesh.high - model.mesh.low).max(),
      size > (model.mesh.high - model.mesh.low).max() / 10
    else { return nil }
    // Center between the visible eyes and the skull to leave room for a
    // nose or jaw. Keep headwear and shoulders in the thumbnail where possible.
    let middle = 0.5 * (low + high)
    let center = middle * 0.75 + model.mesh.joints[head].point * 0.25 - V(0, 0.03 * size, 0)
    return Frame(center: center, size: size)
  }

  static func apply(_ model: inout Model, entry: [String: Any]) {
    guard entry["shiny"] as? Bool == false, entry["form"] as? String == "normal",
      let id = entry["national"] as? Int, [97, 130, 332, 384].contains(id),
      model.mesh.parts.count == model.mesh.textures.count,
      model.mesh.parts.allSatisfy({ $0.skinned && $0.texture > 0 }),
      Set(model.mesh.parts.map(\.texture)).count == model.mesh.parts.count,
      let head = model.mesh.joints.firstIndex(where: { $0.name == "Head" })
    else { return }
    let bones = Set(model.mesh.joints.map(\.name))
    switch id {
    case 97:
      guard model.mesh.joints.count == 57, model.mesh.parts.count == 2,
        model.mesh.joints[45].name == "Ring", model.mesh.joints[56].name == "Wince"
      else { return }
      // This actor switches parked meshes rather than scrolling a sheet.
      model.portrait = frame(model, model.mesh.parts[1], head, parked: true)
      return
    case 130:
      guard model.mesh.joints.count == 40, model.mesh.parts.count == 4,
        bones.isSuperset(of: ["UpperBeak", "LowerBeak", "LFeelerA1"])
      else { return }
    case 332:
      guard model.mesh.joints.count == 41, model.mesh.parts.count == 2,
        bones.isSuperset(of: ["HairA1", "RootJaw", "LShoulder"])
      else { return }
    default:
      guard model.mesh.joints.count == 56, model.mesh.parts.count == 4,
        bones.isSuperset(of: ["Spine35", "Jaw", "RBarbel"])
      else { return }
    }
    let candidates = model.mesh.parts.compactMap { part -> (Part, Window)? in
      let atlas = model.mesh.textures[part.texture - 1]
      guard !atlas.mirrorX, !atlas.mirrorY, atlas.materials.count == 1, let window = paired(part)
      else { return nil }
      return (part, window)
    }
    guard candidates.count == 1, let (eyes, window) = candidates.first else { return }
    model.portrait = frame(model, eyes, head, parked: false)
    if id == 130 {
      // A separate iris must stay registered to its lids. The game disables
      // eye UV offsets on this actor, so do not mark the lid sheet as tiled.
      for slot in model.mesh.textures.indices where slot != eyes.texture - 1 {
        model.sheets[slot] = .iris(id)
      }
    } else {
      model.sheets[eyes.texture - 1] = .pair(id, window)
    }
  }
}
