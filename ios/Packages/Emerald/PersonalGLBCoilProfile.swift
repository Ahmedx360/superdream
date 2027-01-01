import Foundation
import simd

#if canImport(ModelImport)
  import ModelImport
#endif

/// Recognize a single unskinned sculpture displayed along the X axis. This is
/// exclusively a geometry test. The image, UV islands, color values, source
/// vertex order and file name supply no landmarks or animation decisions.
nonisolated struct PersonalGLBCoilProfile {
  typealias V = SIMD3<Float>
  typealias Q = simd_quatf
  let pivots: [String: V]
  let part: GLB.Part

  // Join duplicate positions for measurement only. Leave the original
  // material seams and indexed triangles in place when writing the mesh.
  private struct Surface {
    var points: [V]
    let faces: [Int]

    func groups(_ minimum: Int, _ include: (V) -> Bool) -> [[Int]] {
      let active = points.map(include)
      var links = PersonalFigure.Islands(points.count)
      for i in stride(from: 0, to: faces.count, by: 3) {
        let a = faces[i]
        let b = faces[i + 1]
        let c = faces[i + 2]
        if active[a] && active[b] { links.join(a, b) }
        if active[b] && active[c] { links.join(b, c) }
        if active[c] && active[a] { links.join(c, a) }
      }
      return links.groups().filter { $0.count >= minimum && active[$0[0]] }
    }

    func mean(_ group: [Int]) -> V {
      let sum = group.reduce(SIMD3<Double>.zero) { $0 + SIMD3<Double>(points[$1]) }
      return V(sum / Double(group.count))
    }
  }

  // A texture seam may have two vertex IDs. After welding, its two
  // adjacent triangles must still traverse each edge in opposite directions.
  // This also rules out holes and reversed patches before subdivision.
  static func closed(_ faces: [Int]) -> Bool {
    guard !faces.isEmpty, faces.count.isMultiple(of: 3) else { return false }
    var balance = [SIMD2<Int>: Int]()
    for start in stride(from: 0, to: faces.count, by: 3) {
      var a = faces[start + 2]
      for i in start..<(start + 3) {
        let b = faces[i]
        if a != b {
          let edge = SIMD2(min(a, b), max(a, b))
          balance[edge, default: 0] += a < b ? 1 : -1
        }
        a = b
      }
    }
    return !balance.isEmpty && balance.values.allSatisfy { $0 == 0 }
  }

  init?(_ mesh: GLB.Mesh, axis: Float) throws {
    let size = mesh.high - mesh.low
    guard mesh.joints.isEmpty, mesh.parts.count == 1, let source = mesh.parts.first,
      !source.skinned, mesh.textures.count == 1, source.texture == 1,
      (8000...24000).contains(source.vertices.count),
      (24000...90000).contains(source.indices.count), source.indices.count.isMultiple(of: 3),
      size.min() > 0, size.x.isFinite, size.x > 4 * size.y, size.x > 4 * size.z,
      size.x < 7 * min(size.y, size.z)
    else { return nil }
    // Express measurements in the straight actor's units, facing +Z.
    let half: Float = 2.65 * 1.85 * 0.5
    let scale = 2 * half * 768 / size.x
    let middle = (mesh.high + mesh.low) * 0.5 * V(1, 0, 1) + V(0, mesh.low.y, 0)
    let turn = Q(angle: .pi / 2, axis: V(0, 1, 0))
    var points = [V]()
    var slots = [V: Int]()
    var ids = [Int]()
    var original = [V: Int]()
    var raw = [Int]()
    for v in source.vertices {
      let p = ((v.point - middle) * scale + 0.5).rounded(.down) / 768
      guard simd_length_squared(p) < 9, v.skin == .zero, simd_length_squared(v.normal) > 1e-8
      else { return nil }
      let index = original[v.point] ?? original.count
      original[v.point] = index
      raw.append(index)
      if let id = slots[p] {
        ids.append(id)
      } else {
        ids.append(points.count)
        slots[p] = points.count
        points.append(V(p.z, p.y, -p.x))
      }
    }
    // Check the original edges before rounding. A tiny opening can be
    // smaller than a cell of the renderer's fixed-point position grid.
    guard (4000...12000).contains(points.count), Set(source.indices).count == ids.count,
      source.indices.allSatisfy({ Int($0) < ids.count }),
      Self.closed(source.indices.map { raw[Int($0)] })
    else { return nil }
    let faces = source.indices.map { ids[Int($0)] }
    var surface = Surface(points: points, faces: faces)
    guard surface.groups(1, { _ in true }).count == 1 else { return nil }
    try Task.checkCancellation()

    // Independent hands establish the lateral center and remove roll.
    let hands = surface.groups(300) {
      abs($0.x) > 0.3 && $0.y < 0.4 && (0.9...1.6).contains($0.z)
    }.map(surface.mean).sorted { $0.x < $1.x }
    guard hands.count == 2, hands[0].x < -0.3, hands[1].x > 0.3,
      abs(hands[0].z - hands[1].z) < 0.07, abs(hands[0].y - hands[1].y) < 0.1
    else { return nil }
    let mid = (hands[0] + hands[1]) * 0.5
    let side = hands[1] - hands[0]
    let roll = Q(angle: -atan2(side.y, side.x), axis: V(0, 0, 1))
    surface.points = points.map { roll.act($0 - mid) + V(0, mid.y, mid.z) }
    let p = surface.points
    // A thin tail fan and two separate mouth halves must both be present.
    let tail = surface.groups(1) { $0.z < -2.05 }
    let jaws = surface.groups(16) { $0.z > 2 }.sorted { surface.mean($0).y < surface.mean($1).y }
    guard tail.count == 1, tail[0].count >= 16, jaws.count == 2,
      jaws.allSatisfy({ $0.count > 180 })
    else { return nil }
    let rear = surface.mean(tail[0])
    guard tail[0].allSatisfy({ abs(p[$0].y - rear.y) < 0.06 }),
      tail[0].contains(where: { p[$0].x > 0.25 }),
      tail[0].contains(where: { p[$0].x < -0.25 })
    else { return nil }
    let lower = surface.mean(jaws[0])
    let upper = surface.mean(jaws[1])
    guard upper.y - lower.y > 0.1, upper.z > lower.z, abs(upper.x - lower.x) < 0.05 else {
      return nil
    }
    let mouth = (lower + upper) * 0.5
    let arms = surface.groups(300) {
      abs($0.x) > 0.17 && abs($0.z - mid.z) < 0.19 && $0.y < 0.62
    }.sorted { surface.mean($0).x > surface.mean($1).x }
    let tips = surface.groups(5) {
      abs($0.x) > 0.2 && abs($0.z - mid.z) < 0.18 && $0.y < 0.11
    }
    guard arms.count == 2, tips.count == 6 else { return nil }
    try Task.checkCancellation()

    // Estimate the curved trunk from overlapping, trimmed cross sections.
    // Ignore lateral fins and the two hands, then interpolate along the
    // measured center line before wrapping it over the game's bind curve.
    let step: Float = 0.1225
    let neck = mid.z + 3 * step
    var centers = [Float]()
    for n in 0...30 {
      let z = neck - Float(n) * step
      let values = p.filter { abs($0.x) < 0.16 && abs($0.z - z) < 2 * step }.map(\.y).sorted()
      guard values.count >= 12 else { return nil }
      let lo = values.count / 5
      let trimmed = values[lo..<(values.count - lo)]
      let center = trimmed.reduce(0, +) / Float(trimmed.count)
      guard (0.2...0.7).contains(center),
        abs((centers.last ?? center) - center) < 0.12
      else { return nil }
      centers.append(center)
    }
    let crown = V(0, centers[0], neck)
    let pitch = atan2(crown.y - mouth.y, mouth.z - neck)
    guard (0.2...0.8).contains(pitch) else { return nil }
    let level = Q(angle: -pitch, axis: V(1, 0, 0))
    let nose = jaws[1].map { level.act(p[$0] - crown).z }.max() ?? 0
    guard nose > 0.6, nose < 1.2 else { return nil }
    let headScale = (half - 1.8) / nose
    let shoulder = 1.865 - 4 * step
    func sample(_ z: Float) -> Float {
      let t = max(0, min(30, (neck - z) / step))
      let i = min(29, Int(t))
      return centers[i] + (centers[i + 1] - centers[i]) * (t - Float(i))
    }
    let limbs = Set(arms.joined())
    func place(_ point: V, crest: Bool = false) -> (V, Q) {
      let center = sample(point.z)
      let longitudinal = shoulder + (point.z - mid.z) * (shoulder + half) / (mid.z + half)
      let tube = V(point.x, point.y - center + axis, longitudinal)
      let facing = level.act(point - crown) * headScale + V(0, axis, 1.8)
      let lift = PersonalFigure.ramp(mid.z + 0.1, neck, point.z)
      let front = crest ? 1 : lift
      let tangent = atan2(sample(point.z + step) - sample(point.z - step), 2 * step)
      let alignment = Q(angle: tangent, axis: V(1, 0, 0))
      return (tube + (facing - tube) * front, simd_slerp(alignment, level, front))
    }
    let placed = p.indices.map { i in
      let crest = !limbs.contains(i) && p[i].z > mid.z && abs(p[i].x) > 0.17
      return place(p[i], crest: crest)
    }
    var skin = [SIMD8<UInt8>](repeating: .zero, count: p.count)
    var landmarks = ["Jaw": V(0, axis - 0.04, 2.1)]
    let jaw = Set(jaws[0])
    let ramp = PersonalFigure.ramp
    for i in p.indices {
      let point = p[i]
      let q = placed[i].0
      let x = abs(q.x)
      if jaw.contains(i) {
        let opening = ramp(2, 2.1, point.z)
        skin[i] = PersonalFigure.weights([(36, 1 - opening), (37, opening)])
      } else if point.z > mid.z, x > 0.15 {
        let horn = q.x > 0 ? 50 : 53
        let flare = ramp(0.15, 0.22, x) * (1 - ramp(1.9, 2.15, point.z))
        let high = q.y > axis
        let tip = high ? ramp(0.22, 0.36, x) : 0
        if flare > 0 {
          skin[i] = PersonalFigure.weights([
            (36, 1 - flare), (high ? horn : horn + 2, flare * (1 - tip)), (horn + 1, flare * tip),
          ])
        }
      }
    }
    // The three fingers on each side are separate branches below the
    // palm. Their roots follow the palm continuously at the cut plane.
    for side in 0...1 {
      let name = side == 0 ? "L" : "R"
      let sign: Float = side == 0 ? 1 : -1
      let start = 38 + side * 6
      let arm = arms[side]
      let cluster = Set(arm)
      let claws = tips.filter { cluster.isSuperset(of: $0) }.sorted {
        surface.mean($0).z < surface.mean($1).z
      }
      let upper = arm.filter { p[$0].y > 0.44 }
      let elbow = arm.filter { (0.28...0.39).contains(p[$0].y) }
      let wrist = arm.filter { (0.16...0.21).contains(p[$0].y) }
      guard claws.count == 3, upper.count > 40, elbow.count > 12, wrist.count > 40,
        arm.allSatisfy({ p[$0].x * sign > 0 })
      else { return nil }
      let socket = surface.mean(upper)
      let joint = surface.mean(elbow)
      let palm = surface.mean(wrist)
      landmarks[name + "Arm"] = V(socket.x * 0.6, axis, shoulder)
      landmarks[name + "ForeArm"] = place(joint).0
      landmarks[name + "Hand"] = place(palm).0
      for i in arm {
        let point = p[i]
        let a = ramp(0.17, 0.24, abs(point.x))
        let b = 1 - ramp(joint.y - 0.07, joint.y + 0.07, point.y)
        let c = 1 - ramp(palm.y - 0.05, palm.y + 0.05, point.y)
        skin[i] = PersonalFigure.weights([
          (0, 1 - a), (start, a * (1 - b)), (start + 1, a * (b - c)), (start + 2, a * c),
        ])
      }
      for (k, group) in claws.enumerated() {
        let base = surface.mean(group)
        landmarks[name + "Finger" + ["A", "B", "C"][k] + "1"] = place(V(base.x, 0.11, base.z)).0
        for i in group {
          let grip = 1 - ramp(base.y, 0.11, p[i].y)
          skin[i] = PersonalFigure.weights([(start + 2, 1 - grip), (start + 3 + k, grip)])
        }
      }
    }
    var vertices = source.vertices
    for i in vertices.indices {
      let j = ids[i]
      vertices[i].point = placed[j].0
      vertices[i].normal = placed[j].1.act(roll.act(turn.act(vertices[i].normal)))
      vertices[i].skin = skin[j]
    }
    pivots = landmarks
    part = GLB.Part(
      vertices: vertices, indices: source.indices, skinned: true, texture: source.texture)
  }
}
