#if canImport(ModelImport)
  import ModelImport
#endif
import Foundation
import simd

/// Recreate the hovering pose on the customer's straight, segmented mesh.
/// The battle animator and the converter share one curve, including tangent
/// frames. No mesh, UV map or palette is supplied by the preparation code.
nonisolated struct PersonalCoil {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias Vertex = GLB.Vertex
  private typealias Part = GLB.Part
  private typealias Bone = GLB.Joint
  private typealias Weight = (Int, Float)
  private let count = 36
  private let step: Float = 0.1225
  private let scale: Float = 1.3
  private let anchor = 4
  private let head: Float = 1.865
  private let axis: Float
  private let nodes: [V]
  private let turns: [Q]
  private var newRig = [Bone]()
  private var seats = [Position]()
  private var arms = [Int: Int]()
  private var skull = 0
  private var jaw = 0
  private var jawIndex = 0
  private var crest = [Int]()
  private var sculpture = false

  private struct Position {
    let point: V
    let turn: Q
    let offset: V

    func apply(_ p: V) -> V {
      point + turn.act((p - offset) * 1.3)
    }
  }

  private struct Corner {
    let p: V
    let n: V
    let uv: SIMD2<Float>
    let tint: V
    let weights: [Weight]
  }

  private var invalid: PersonalGLB.Failure {
    PersonalGLB.Failure(
      "This long-body model needs a compatible skeleton and clean triangle geometry.")
  }

  // Fail closed on unrelated rigs even when a filename has been reassigned.
  static func fit(_ model: inout PersonalGLB.Model, entry: [String: Any]) throws {
    guard entry["national"] as? Int == 384, entry["shiny"] as? Bool == false,
      model.mesh.joints.count == 41, model.mesh.parts.allSatisfy({ $0.skinned }),
      model.mesh.parts.reduce(0, { $0 + $1.vertices.count }) < 24_000,
      Set(model.mesh.joints.map(\.name)).count == model.mesh.joints.count
    else { return }
    let size = model.mesh.high - model.mesh.low
    let center = V(
      (model.mesh.high.x + model.mesh.low.x) * 0.5, model.mesh.low.y,
      (model.mesh.high.z + model.mesh.low.z) * 0.5)
    let factor = min(2.65 / size.y, (2.65 * 1.85) / max(size.x, size.z))
    guard factor.isFinite, factor > 0, size.z > size.x * 3, size.z > size.y * 5 else { return }
    let source = model.mesh.joints.map {
      Bone(name: $0.name, parent: $0.parent, point: ($0.point - center) * factor)
    }
    let pivots = Dictionary(uniqueKeysWithValues: source.map { ($0.name, $0.point) })
    guard let axis = pivots["Waist"]?.y, abs(axis - 0.3) < 0.04,
      let rear = pivots["Tail15"], rear.z < -2, let face = pivots["Head"], face.z > 1.8,
      let jaw = source.firstIndex(where: { $0.name == "Jaw" }),
      [1, 4, 8, 12].allSatisfy({ pivots["Tail" + String($0)] != nil })
    else { return }

    var fitting = Self(axis: axis)
    try fitting.layout(pivots, source, jaw)
    try fitting.finish(&model, center, factor)
  }

  // The single-surface palette export has no bind joints. Locate limbs
  // and undo the display pose first. The existing motion solver, curve,
  // subdivision, storage budget and final skin checks remain shared.
  static func fitSculpture(_ model: inout PersonalGLB.Model) throws -> Bool {
    let axis: Float = 0.3
    guard let profile = try PersonalGLBCoilProfile(model.mesh, axis: axis) else { return false }
    var fitting = Self(axis: axis)
    fitting.sculpture = true
    try fitting.layout(profile.pivots, [], 0)
    model.mesh.parts = [profile.part]
    try fitting.finish(&model, .zero, 1)
    return true
  }

  private func finish(_ model: inout PersonalGLB.Model, _ center: V, _ factor: Float) throws {
    var made = PersonalGLB.Model()
    made.mesh.textures = model.mesh.textures
    made.mesh.joints = newRig
    made.fitted = true
    var budget = 8 << 20
    for part in model.mesh.parts {
      try Task.checkCancellation()
      let result = try bend(part, center, factor)
      budget -= result.vertices.count * 28 + result.indices.count * 4
      guard budget >= 0 else { throw invalid }
      made.mesh.parts.append(result)
      for v in result.vertices {
        made.mesh.low = simd_min(made.mesh.low, v.point)
        made.mesh.high = simd_max(made.mesh.high, v.point)
      }
    }
    model = made
  }

  private init(axis: Float) {
    self.axis = axis
    let rest = RayquazaRig.bindCurve
    nodes = rest.nodes
    turns = rest.turns
  }

  @discardableResult
  private mutating func add(_ name: String, _ parent: Int, _ point: V, _ seat: Position) -> Int {
    newRig.append(Bone(name: name, parent: parent, point: seat.apply(point)))
    seats.append(seat)
    return seats.count - 1
  }

  private mutating func layout(_ pivots: [String: V], _ rig: [Bone], _ jawSource: Int) throws {
    let up = V(1, 0, 0)
    jawIndex = jawSource
    for i in 0..<count {
      let offset = V(0, axis, head - step * Float(i))
      add(
        "Spine" + String(i), i - 1, offset,
        Position(point: nodes[i], turn: turns[i], offset: offset))
    }
    let origin = V(0, axis, head)
    let gaze = RayquazaRig.bindCurve.gaze
    skull = add("Head", 0, origin, Position(point: nodes[0], turn: gaze, offset: origin))
    guard let jawPivot = pivots["Jaw"] else { throw invalid }
    let hinge = sculpture ? jawPivot : V(0, jawPivot.y, 2.1)
    let chin = Position(
      point: seats[skull].apply(hinge), turn: gaze * Q(angle: -0.07, axis: up), offset: hinge)
    jaw = add("Jaw", skull, hinge, chin)
    for side in ["L", "R"] {
      let sign: Float = side == "L" ? 1 : -1
      var parent = anchor
      var pose = seats[anchor]
      let labels = ["Arm", "ForeArm", "Hand"]
      for i in labels.indices {
        let key = side + labels[i]
        guard let p = pivots[key] else { throw invalid }
        let rotation: Q
        if i < 2 {
          guard let next = pivots[side + labels[i + 1]], length(next - p) > 1e-4 else {
            throw invalid
          }
          let aim = i == 0 ? V(0.72 * sign, -0.52, -0.42) : V(0.33 * sign, -0.87, 0.30)
          rotation = turns[anchor] * Q(from: normalize(next - p), to: normalize(aim))
        } else {
          rotation = pose.turn * Q(angle: 0.3, axis: V(0, 0, sign))
        }
        pose = Position(point: pose.apply(p), turn: rotation, offset: p)
        parent = add(side + ["Arm", "Fore", "Hand"][i], parent, p, pose)
        if let index = rig.firstIndex(where: { $0.name == key }) { arms[index] = parent }
      }
      for digit in ["A", "B", "C"] {
        let name = side + "Finger" + digit
        guard let base = pivots[name + "1"] else { throw invalid }
        let id = add(side + "Claw" + digit, parent, base, pose)
        for (j, bone) in rig.enumerated() where bone.name.hasPrefix(name) { arms[j] = id }
      }
    }
    for side in ["L", "R"] {
      let sign: Float = side == "L" ? 1 : -1
      let seat = seats[skull]
      let id = add(side + "Horn", skull, V(0.115 * sign, 0.42, 2.05), seat)
      add(side + "HornTip", id, V(0.285 * sign, 0.56, 1.98), seat)
      add(side + "Barbel", skull, V(0.115 * sign, 0.27, 2.06), seat)
      crest.append(id)
    }
  }

  private func ramp(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)
  }

  private func weights(_ v: Corner) -> [Weight] {
    if sculpture {
      // The profile assigns the terminal channels directly. The remaining
      // share, including a soft shoulder seam, travels along the same spine.
      var local = v.weights.filter { $0.0 >= count }.sorted { $0.0 < $1.0 }
      if local.isEmpty { return spine(v.p.z) }
      let rest = 1 - min(1, local.reduce(Float.zero) { $0 + $1.1 })
      if rest > 0 {
        for (id, weight) in spine(v.p.z) {
          if let index = local.firstIndex(where: { $0.0 == id }) {
            local[index].1 += weight * rest
          } else {
            local.append((id, weight * rest))
          }
        }
      }
      return PersonalFigure.influences(PersonalFigure.weights(local))
    }
    var hand = [Int: Float]()
    var jawWeight: Float = 0
    for (id, f) in v.weights {
      if let mapped = arms[id] { hand[mapped, default: 0] += f }
      if id == jawIndex { jawWeight += f }
    }
    if !hand.isEmpty { return hand.keys.sorted().map { ($0, hand[$0] ?? 0) } }
    if jawWeight > 0 { return [(skull, 1 - jawWeight), (jaw, jawWeight)] }
    let p = v.p
    let x = abs(p.x)
    if p.z > 1.9 && x > 0.115 && (p.y > 0.39 || p.y < 0.29) {
      let id = crest[p.x > 0 ? 0 : 1]
      let free = ramp(x, 0.115, 0.16)
      if p.y > 0.39 {
        let tip = ramp(x, 0.2, 0.37) * free
        return [(skull, 1 - free), (id, free - tip), (id + 1, tip)]
      }
      return [(skull, 1 - free), (id + 2, free)]
    }

    return spine(p.z)
  }

  private func spine(_ z: Float) -> [Weight] {
    let share = ramp(z, 1.79, 2.02)
    if share == 1 { return [(skull, 1)] }
    let last = count - 1
    let position = max(0, min(Float(last), (head - z) / step))
    var blend: [Weight]
    if position < 0.5 {
      let t = 0.5 * ramp(position, 0, 1)
      blend = [(0, 1 - t), (1, t)]
    } else if position > Float(last) - 0.5 {
      let t = ramp(position, Float(last - 1), Float(last))
      blend = [(last - 1, 1 - t), (last, t)]
    } else {
      let j = max(1, min(last - 1, Int(position.rounded())))
      let u = max(-0.5, min(0.5, position - Float(j)))
      let a = 0.5 - u
      let b = 0.5 + u
      blend = [(j - 1, a * a * 0.5), (j, 0.75 - u * u), (j + 1, b * b * 0.5)]
    }
    if share == 0 { return blend }
    return blend.map { ($0.0, $0.1 * (1 - share)) } + [(skull, share)]
  }

  private func bend(_ part: Part, _ center: V, _ factor: Float) throws -> Part {
    var vertices = [Corner]()
    for vertex in part.vertices {
      var weights = [Weight]()
      for j in 0..<4 where vertex.skin[j + 4] > 0 {
        weights.append((Int(vertex.skin[j]), Float(vertex.skin[j + 4]) / 255))
      }
      let p = ((vertex.point - center) * factor * 768 + V(repeating: 0.5)).rounded(.down) / 768
      let normal = normalize((vertex.normal * 127 + V(repeating: 0.5)).rounded(.down))
      let uv = (vertex.uv * 1024 + SIMD2<Float>(repeating: 0.5)).rounded(.down) / 1024
      vertices.append(Corner(p: p, n: normal, uv: uv, tint: vertex.color, weights: weights))
    }
    var tris = part.indices.map(Int.init)
    for n in 0..<70 {
      try Task.checkCancellation()
      let z = 1.86 - Float(n) * step / 2
      try split(&vertices, &tris, at: z, horns: false)
    }
    for plane: Float in [0.165, 0.215, 0.265, 0.315, 0.365, 0.415] {
      try split(&vertices, &tris, at: plane, horns: true)
    }
    return try Part(
      vertices: vertices.map(transform), indices: tris.map(UInt32.init), skinned: true,
      texture: part.texture)
  }

  // Subdivide long triangles at half-link intervals. Work in a consistent
  // direction on each edge so UV seams remain closed once the body bends.
  private func split(_ vertices: inout [Corner], _ tris: inout [Int], at plane: Float, horns: Bool)
    throws
  {
    var cuts = [SIMD2<Int32>: Int]()
    var result = [Int]()
    result.reserveCapacity(tris.count)
    func field(_ v: Corner) -> Float { horns ? abs(v.p.x) : v.p.z }
    func side(_ i: Int) -> Int {
      let d = field(vertices[i]) - plane
      return abs(d) < 0.001 ? 0 : d < 0 ? -1 : 1
    }
    func eligible(_ i: Int) -> Bool {
      let x = vertices[i]
      return horns ? abs(x.p.x) > 0.13 && x.p.z > 1.9 : x.weights.contains { arms[$0.0] != nil }
    }
    func cut(_ i: Int, _ j: Int) throws -> Int {
      let key = SIMD2(Int32(min(i, j)), Int32(max(i, j)))
      if let id = cuts[key] { return id }
      guard vertices.count < 96_000 else { throw invalid }
      var a = vertices[i]
      var b = vertices[j]
      let l = (a.p.x, a.p.y, a.p.z, a.uv.x, a.uv.y)
      let r = (b.p.x, b.p.y, b.p.z, b.uv.x, b.uv.y)
      if l > r { swap(&a, &b) }
      let t = (plane - field(a)) / (field(b) - field(a))
      let normal = a.n + (b.n - a.n) * t
      var bones = [Int: Float]()
      for (id, f) in a.weights { bones[id, default: 0] += (1 - t) * f }
      for (id, f) in b.weights { bones[id, default: 0] += t * f }
      let k = vertices.count
      let tint = sculpture ? a.tint + (b.tint - a.tint) * t : a.tint
      let v = Corner(
        p: a.p + (b.p - a.p) * t, n: length_squared(normal) > 1e-8 ? normalize(normal) : a.n,
        uv: a.uv + (b.uv - a.uv) * t, tint: tint, weights: bones.map { ($0.key, $0.value) })
      vertices.append(v)
      cuts[key] = k
      return k
    }
    for start in stride(from: 0, to: tris.count, by: 3) {
      let a = tris[start]
      let b = tris[start + 1]
      let c = tris[start + 2]
      let x = side(a)
      let y = side(b)
      let z = side(c)
      // On a continuous sculpture every shared edge must receive the
      // same cuts, even when the opposite corner belongs to a limb.
      if min(x, y, z) != -1 || max(x, y, z) != 1
        || (!sculpture && (eligible(a) || eligible(b) || eligible(c)) != horns)
      {
        result.append(a)
        result.append(b)
        result.append(c)
        continue
      }
      guard result.count < 512_000 else { throw invalid }
      let pivot: Int
      let first: Int
      let second: Int
      if x == 0 || y == z {
        (pivot, first, second) = (a, b, c)
      } else if y == 0 || x == z {
        (pivot, first, second) = (b, c, a)
      } else {
        (pivot, first, second) = (c, a, b)
      }
      if x * y * z == 0 {
        let mid = try cut(first, second)
        result += [pivot, first, mid, pivot, mid, second]
      } else {
        let lo = try cut(pivot, first)
        let hi = try cut(pivot, second)
        result += [pivot, lo, hi, lo, first, second, lo, second, hi]
      }
    }
    tris = result
  }

  private func tube(_ v: Corner) -> (V, V) {
    let s = (head - v.p.z) / step
    let i = max(0, min(count - 2, Int(floor(s))))
    let u = s - Float(i)
    let a = nodes[i]
    let b = nodes[i + 1]
    let q = simd_slerp(turns[i], turns[i + 1], u)
    let center: V
    if u < 0 || u > 1 {
      let id = u < 0 ? i : i + 1
      center = nodes[id] + turns[id].act(V(0, 0, -(s - Float(id)) * step * scale))
    } else {
      let w = u * u * (3 - 2 * u)
      let p = max(0, i - 1)
      let n = min(count - 1, i + 2)
      let ta = (b - nodes[p]) / Float(i + 1 - p)
      let tb = (nodes[n] - a) / Float(n - i)
      center = a * (1 - w) + b * w + ta * (u * (1 - u) * (1 - u)) - tb * (u * u * (1 - u))
    }
    return (center + q.act(V(v.p.x, v.p.y - axis, 0) * scale), q.act(v.n))
  }

  private func transform(_ v: Corner) throws -> Vertex {
    var skin = SIMD8<UInt8>.zero
    var index = 0
    var total: Float = 0
    var assigned = 0
    var point = V.zero
    var normal = V.zero
    var body: Float = 0
    for (id, weight) in weights(v) {
      guard weight.isFinite, weight >= -1e-5, weight <= 1.00001 else { throw invalid }
      total += weight
      if id < count {
        body += weight
      } else {
        point += seats[id].apply(v.p) * weight
        normal += seats[id].turn.act(v.n) * weight
      }
      let byte = Int((255 * total).rounded()) - assigned
      if byte == 0 { continue }
      guard index < 4, let value = UInt8(exactly: byte) else { throw invalid }
      skin[index] = UInt8(id)
      skin[index + 4] = value
      assigned += byte
      index += 1
    }
    if body > 0 {
      let (p, n) = tube(v)
      point += p * body
      normal += n * body
    }
    guard index > 0, abs(total - 1) < 0.006, length_squared(normal) > 1e-12,
      let first = UInt8(exactly: Int(skin[4]) + 255 - assigned)
    else { throw invalid }
    skin[4] = first
    return Vertex(point: point, normal: normalize(normal), uv: v.uv, color: v.tint, skin: skin)
  }
}
