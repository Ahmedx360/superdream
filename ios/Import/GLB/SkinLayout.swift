import simd

/// A motion channel is identified by its name *and* its parent. A skin
/// palette, scene traversal and the animator can all use different orders.
/// Keep the source pivots and normalized influence bytes, changing only IDs.
public nonisolated struct SkinLayout {
  public typealias V = SIMD3<Float>
  public typealias Joint = GLB.Joint
  private var channels: [(name: String, parent: Int)] = []

  public init(_ joints: [Joint] = []) {
    channels = joints.map { ($0.name, $0.parent) }
  }

  @discardableResult
  public mutating func chain(_ names: [String], from parent: Int = -1) -> Int {
    var p = parent
    for name in names {
      channels.append((name, p))
      p = channels.count - 1
    }
    return p
  }

  /// Return weighted centers in channel order. On failure don't change the
  /// model, even if the bad influence is on the last vertex of the last draw.
  public func align(
    _ model: inout GLB.Mesh, controls: Set<String> = [], coincident: Set<String> = []
  ) -> [V]? {
    let n = channels.count
    let size = model.high - model.low
    guard (1...256).contains(n), model.joints.count == n,
      size.min() > 0, size.max().isFinite, !model.parts.isEmpty
    else { return nil }
    var index = [String: Int]()
    for (i, channel) in channels.enumerated() {
      guard !channel.name.isEmpty, (-1..<i).contains(channel.parent),
        index.updateValue(i, forKey: channel.name) == nil
      else { return nil }
    }
    var map = [Int]()
    for bone in model.joints {
      guard let slot = index.removeValue(forKey: bone.name) else { return nil }
      map.append(slot)
    }
    var ordered = model.joints
    for (i, bone) in model.joints.enumerated() {
      guard (-1..<n).contains(bone.parent) else { return nil }
      let parent = bone.parent == -1 ? -1 : map[bone.parent]
      let rel = (bone.point - model.low) / size
      guard channels[map[i]].parent == parent, simd_length_squared(rel).isFinite,
        rel.min() >= -0.1, rel.max() <= 1.1
      else { return nil }
      ordered[map[i]] = Joint(name: bone.name, parent: parent, point: bone.point)
    }
    // Only intentional pivot sharing may have zero reach. Several motion
    // solvers normalize the limb direction before constructing a rotation.
    for joint in ordered where joint.parent >= 0 {
      let span = simd_distance(joint.point, ordered[joint.parent].point) / size.max()
      if coincident.contains(joint.name) {
        guard span < 0.01 else { return nil }
      } else {
        guard (0.001...0.4).contains(span) else { return nil }
      }
    }

    // These are compact, locally deforming skins. A valid byte sum alone
    // would let an arm drive a foot, or a single bone drive the entire body.
    var totals = [Float](repeating: 0, count: n)
    var centers = [V](repeating: .zero, count: n)
    for part in model.parts {
      guard part.skinned, !part.vertices.isEmpty else { return nil }
      for vertex in part.vertices {
        let row = vertex.skin
        var sum = 0
        for k in 0..<4 {
          let id = Int(row[k])
          guard id < n else { return nil }
          if row[k + 4] == 0 { continue }
          for j in 0..<k where row[j + 4] != 0 && row[j] == row[k] { return nil }
          let slot = map[id]
          let offset = (vertex.point - ordered[slot].point) / size.max()
          guard simd_length_squared(offset) <= 0.4 * 0.4 else { return nil }
          sum += Int(row[k + 4])
          totals[slot] += Float(row[k + 4])
          centers[slot] += offset * Float(row[k + 4])
        }
        guard sum == 255 else { return nil }
      }
    }
    for i in channels.indices {
      if controls.contains(channels[i].name) {
        guard totals[i] == 0 else { return nil }
        centers[i] = ordered[i].point
      } else {
        guard totals[i] >= 128 else { return nil }
        let offset = centers[i] / totals[i] * size.max()
        guard simd_length_squared(offset / size) <= 0.25 * 0.25 else { return nil }
        centers[i] = ordered[i].point + offset
      }
    }
    if map != Array(channels.indices) {
      model.joints = ordered
      for p in model.parts.indices {
        for v in model.parts[p].vertices.indices {
          var row = model.parts[p].vertices[v].skin
          for k in 0..<4 {
            row[k] = row[k + 4] == 0 ? 0 : UInt8(map[Int(row[k])])
          }
          model.parts[p].vertices[v].skin = row
        }
      }
    }
    return centers
  }
}
