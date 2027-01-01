#if canImport(ModelImport)
  import ModelImport
#endif
// Fit optional actor motion to the model being imported. Only recognizable
// rigs and topology qualify. Keep unfamiliar meshes and palettes untouched.
import Foundation
import simd

nonisolated enum PersonalFigure {
  typealias V = SIMD3<Float>
  typealias U = SIMD2<Float>
  typealias Skin = SIMD8<UInt8>
  typealias Model = PersonalGLB.Model
  typealias Vertex = GLB.Vertex
  typealias Part = GLB.Part
  typealias Joint = GLB.Joint

  static func prepare(_ model: inout Model, entry: [String: Any]) throws {
    guard entry["shiny"] as? Bool == false, let height = entry["heightDm"] as? Int,
      let id = entry["national"] as? Int, id == 97 || id == 332,
      (model.mesh.high - model.mesh.low).min() > 0, model.mesh.parts.count == 2,
      model.mesh.parts.allSatisfy({ $0.vertices.count < 10_000 && $0.indices.count < 60_000 })
    else { return }
    let grid = Grid(model, height)
    guard grid.rate.isFinite, grid.rate > 0 else { return }
    if id == 332 {
      settleFeetAndThorns(&model, grid)
    } else if model.mesh.joints.isEmpty {
      try fitPendulum(&model, grid, height)
    }
  }

  // Work in the native quantization grid. Duplicate UV seams can then
  // share a single influence row without depending on exporter vertex IDs.
  struct Grid {
    let center: V
    let rate: Float
    init(_ model: Model, _ height: Int) {
      let extent = model.mesh.high - model.mesh.low
      center = (model.mesh.low + model.mesh.high) * 0.5 * V(1, 0, 1) + V(0, model.mesh.low.y, 0)
      let tall = min(2.65, 1.12 * pow(Float(height) / 4, 0.43))
      rate = 768 * min(tall / extent.y, max(2.55, tall * 1.85) / max(extent.x, extent.z))
    }
    func point(_ p: V) -> V { ((p - center) * rate + 0.5).rounded(.down) }
  }

  static func ramp(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
  }

  // Four influences with stable ordering. Put the rounding residual in the
  // largest influence so the integer sum always remains exactly one.
  static func weights(_ entries: [(Int, Float)]) -> Skin {
    let ranked = entries.filter { $0.1 > 0 && $0.1.isFinite }.sorted { a, b in
      a.1 == b.1 ? a.0 < b.0 : a.1 > b.1
    }.prefix(4)
    let total = ranked.reduce(Float.zero) { $0 + $1.1 }
    var row = Skin(repeating: 0)
    var rest = 255
    for (k, pair) in ranked.enumerated() {
      let q = min(255, Int((pair.1 * 255 / total).rounded(.toNearestOrEven)))
      if q > 0 {
        row[k] = UInt8(pair.0)
        row[k + 4] = UInt8(q)
        rest -= q
      }
    }
    row[4] = UInt8(Int(row[4]) + rest)
    return row
  }

  static func influences(_ row: Skin) -> [(Int, Float)] {
    (0..<4).compactMap { k in
      row[k + 4] > 0 ? (Int(row[k]), Float(row[k + 4]) / 255) : nil
    }
  }

  struct Islands {
    var parents: [Int]
    init(_ count: Int) { parents = Array(0..<count) }
    mutating func root(_ index: Int) -> Int {
      var i = index
      while parents[i] != i {
        parents[i] = parents[parents[i]]
        i = parents[i]
      }
      return i
    }
    mutating func join(_ a: Int, _ b: Int) {
      let i = root(a)
      let j = root(b)
      parents[max(i, j)] = min(i, j)
    }
    mutating func groups() -> [[Int]] {
      var islands = [Int: [Int]]()
      for i in parents.indices { islands[root(i), default: []].append(i) }
      return islands.keys.sorted().compactMap { islands[$0] }
    }
  }

  static func settleFeetAndThorns(_ model: inout Model, _ grid: Grid) {
    let joints = model.mesh.joints
    guard joints.count == 41, joints[3].name == "LFoot", joints[10].name == "LArm",
      joints[15].name == "HairA1", joints[40].name == "RHand", model.mesh.parts[0].skinned
    else { return }
    let part = model.mesh.parts[0]
    let vertices = part.vertices
    let indices = part.indices
    let points = vertices.map { grid.point($0.point) }
    let spots = Dictionary(grouping: points.indices) { points[$0] }
    var links = Islands(points.count)
    var faces = [Int](repeating: 0, count: points.count)
    for i in stride(from: 0, to: indices.count, by: 3) {
      let a = Int(indices[i])
      links.join(a, Int(indices[i + 1]))
      links.join(a, Int(indices[i + 2]))
      faces[a] += 1
    }
    var soles = [[Int]]()
    var shafts = [[Int]]()
    var thorns = [[Int]]()
    for group in links.groups() {
      let count = group.reduce(0) { $0 + faces[$1] }
      let bones = Set(group.flatMap { influences(vertices[$0].skin).map { joints[$0.0].name } })
      // A thorn is a triangulated disk with an eight-sided aperture. The
      // small moving jaw plates have the same boundary but different bones.
      if 2 * group.count - count == 10 && group.count >= 12
        && !bones.contains(where: { $0.contains("Jaw") })
      {
        thorns.append(group)
      } else if bones.contains(where: { $0.hasSuffix("Foot") }) {
        if group.contains(where: { points[$0].y == 0 }) {
          soles.append(group)
        } else {
          shafts.append(group)
        }
      }
    }
    guard soles.count == 2, shafts.count == 2, !thorns.isEmpty else { return }
    // A pre-fitted skin has rigid thorns and rigid, foot-only soles.
    // Blending the shaft into those shared seam vertices again would
    // gradually shift the ankle weights on each round trip.
    func rigid(_ group: [Int]) -> Bool {
      guard let first = group.first else { return false }
      return group.allSatisfy { vertices[$0].skin == vertices[first].skin }
    }
    if thorns.allSatisfy(rigid),
      soles.allSatisfy({ sole in
        guard rigid(sole), let first = sole.first else { return false }
        let row = vertices[first].skin
        return row[4] == 255 && joints[Int(row[0])].name.hasSuffix("Foot")
      })
    {
      return
    }
    var bound = [V: Skin]()
    for v in vertices {
      let key = grid.point(v.point)
      if bound[key] == nil { bound[key] = weights(influences(v.skin)) }
    }
    // Fit the tilted ground plane to each sole by least squares. The
    // transition follows the bone length and stays flat at the sole seam.
    for sole in soles {
      let n = Float(sole.count)
      let mean = sole.reduce(V.zero) { $0 + points[$1] } / n
      let side: Float = mean.x > 0 ? 1 : -1
      let prefix = side > 0 ? "L" : "R"
      guard let foot = joints.firstIndex(where: { $0.name == prefix + "Foot" }),
        let shin = joints.firstIndex(where: { $0.name == prefix + "Leg" }),
        let shaft = shafts.first(where: { points[$0[0]].x * side > 0 })
      else { return }
      var xy: Float = 0
      var xx: Float = 0
      for i in sole {
        let d = points[i] - mean
        xy += d.x * d.y
        xx += d.x * d.x
      }
      guard xx > 0 else { return }
      let slope = ((xy / xx) * 1000).rounded() / 1000
      let intercept = (mean.y - slope * mean.x).rounded()
      let length = abs(grid.point(joints[foot].point).y - grid.point(joints[shin].point).y)
      guard length > 12 else { return }
      let near = (length / 20).rounded() * 5
      let far = (length / 5).rounded() * 5
      for i in shaft {
        let p = points[i]
        let height = p.y - slope * p.x - intercept
        let ankle = 1 - ramp(near, far, height)
        var rest = influences(vertices[spots[p]?.first ?? i].skin).filter { $0.0 != foot }
        if rest.isEmpty { rest = [(shin, 1)] }
        let total = rest.reduce(Float.zero) { $0 + $1.1 }
        bound[p] = weights(rest.map { ($0.0, (1 - ankle) * $0.1 / total) } + [(foot, ankle)])
      }
      for i in sole { bound[points[i]] = weights([(foot, 1)]) }
    }
    for thorn in thorns {
      var used = Set<V>()
      var sums = [Int: Float]()
      for i in thorn {
        let point = points[i]
        if used.insert(point).inserted, let row = bound[point] {
          for k in 0..<4 where row[k + 4] > 0 {
            sums[Int(row[k]), default: 0] += Float(row[k + 4])
          }
        }
      }
      let rigid = weights(sums.map { ($0.key, $0.value) })
      for i in thorn { bound[points[i]] = rigid }
    }
    for i in vertices.indices {
      if let row = bound[points[i]] { model.mesh.parts[0].vertices[i].skin = row }
    }
  }
}

// The static two-material export contains a separate weight and string,
// both lying on the floor. Locate them and the eye island from connectivity
// and dimensions. The actor solver expects a fixed order of motion channels.
extension PersonalFigure {
  private enum Region { case torso, collar, head, eye, string, weight }

  private struct Bounds {
    var low = V(repeating: .infinity), high = V(repeating: -.infinity)
    var span: V { high - low }
    var mid: V { (low + high) * 0.5 }
    mutating func include(_ point: V) {
      low = simd_min(low, point)
      high = simd_max(high, point)
    }
  }

  private struct Triangle {
    var a, b, c: Vertex
    var region: Region
    let part: Int
    var area: V { simd_cross(b.point - a.point, c.point - a.point) }
  }

  private struct Selection {
    let torso, head, ring, string: Bounds
    let height: Float
    let faces: [Triangle]
  }

  private static func sections(_ model: Model, _ grid: Grid) -> Selection? {
    guard model.mesh.textures.count == 2, model.mesh.parts[0].texture == 1,
      model.mesh.parts[1].texture == 2
    else {
      return nil
    }
    let total = model.mesh.parts.reduce(0) { $0 + $1.vertices.count }
    var links = Islands(total)
    var paint = Islands(total)
    var surface = [V: Int]()
    var patches = [U: Int]()
    var points = [V]()
    var seen = Set<SIMD3<Int>>()
    var faces = [Triangle]()
    var groups = [Int]()
    var cells = [Int]()
    let offsets: [V] = [
      .zero, V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0), V(0, 0, 1), V(0, 0, -1),
    ]
    for (slot, part) in model.mesh.parts.enumerated() {
      var corners = part.vertices
      var ids = [Int]()
      var uv = [Int]()
      for i in corners.indices {
        let p = grid.point(corners[i].point)
        guard simd_reduce_max(abs(p)) < 4096 else { return nil }
        let id = offsets.compactMap { surface[p + $0] }.min() ?? points.count
        if id == points.count { points.append(p) }
        surface[p] = id
        ids.append(id)
        corners[i].point = points[id]
        if slot == 1 {
          let texel = (corners[i].uv * 1024).rounded(.toNearestOrEven)
          if patches[texel] == nil { patches[texel] = patches.count }
          uv.append(patches[texel] ?? 0)
        }
      }
      for i in stride(from: 0, to: part.indices.count, by: 3) {
        let a = Int(part.indices[i])
        let b = Int(part.indices[i + 1])
        let c = Int(part.indices[i + 2])
        let face = Triangle(a: corners[a], b: corners[b], c: corners[c], region: .torso, part: slot)
        let ordered = [ids[a], ids[b], ids[c]].sorted()
        guard simd_dot(face.area, face.a.normal + face.b.normal + face.c.normal) > 0,
          seen.insert(SIMD3(ordered[0], ordered[1], ordered[2])).inserted
        else { continue }
        links.join(ids[a], ids[b])
        links.join(ids[a], ids[c])
        if slot == 1 {
          paint.join(uv[a], uv[b])
          paint.join(uv[a], uv[c])
        }
        cells.append(slot == 1 ? uv[a] : -1)
        faces.append(face)
        groups.append(ids[a])
      }
    }
    guard (500...5000).contains(faces.count) else { return nil }
    var pieces = [Int: Bounds]()
    var maps = [Int: Bounds]()
    for i in faces.indices {
      let group = links.root(groups[i])
      groups[i] = group
      if cells[i] >= 0 { cells[i] = paint.root(cells[i]) }
      for v in [faces[i].a, faces[i].b, faces[i].c] {
        pieces[group, default: Bounds()].include(v.point)
        if cells[i] >= 0 { maps[cells[i], default: Bounds()].include(v.point) }
      }
    }
    guard pieces.count == 5, let body = pieces.max(by: { $0.value.span.x < $1.value.span.x }),
      let face = pieces.max(by: { $0.value.high.y < $1.value.high.y }),
      let disk = pieces.min(by: { $0.value.low.y < $1.value.low.y }),
      let cord = pieces.sorted(by: { $0.key < $1.key }).first(where: {
        $0.key != disk.key && $0.value.low.y < body.value.low.y
      }),
      Set([body.key, face.key, cord.key, disk.key]).count == 4
    else { return nil }
    let height = face.value.high.y - body.value.low.y
    guard height > 0, body.value.span.x > height, body.value.low.y > 0,
      disk.value.span.x > 0, disk.value.span.y > 0, cord.value.span.y > disk.value.span.y,
      disk.value.span.x < height / 5, face.value.span.z > height / 4,
      let eyes = maps.sorted(by: { $0.key < $1.key }).first(where: {
        $0.value.low.z > 0 && $0.value.span.x > face.value.span.x * 0.7
          && $0.value.span.y < height / 8
      })
    else { return nil }
    for i in faces.indices {
      if groups[i] == disk.key {
        faces[i].region = .weight
      } else if groups[i] == cord.key {
        faces[i].region = .string
      } else if groups[i] == face.key {
        faces[i].region = cells[i] == eyes.key ? .eye : .head
      } else if groups[i] != body.key {
        faces[i].region = .collar
      }
    }
    guard (1...100).contains(faces.filter({ $0.region == .eye }).count),
      faces.filter({ $0.region == .weight || $0.region == .string }).count <= 192
    else { return nil }
    return Selection(
      torso: body.value, head: face.value, ring: disk.value,
      string: cord.value, height: height, faces: faces)
  }

  // Cubic edge midpoint interpolation preserves the original silhouette
  // while smoothing the very coarse faceted body. UVs stay on the same chart.
  private static func refine(_ source: [Triangle], selection s: Selection, detailOnly: Bool) throws
    -> [Triangle]
  {
    let floor = s.torso.low.y
    var normals = [V: V]()
    for f in source {
      let u = f.area
      guard simd_length_squared(u) > 0 else { continue }
      let normal = simd_normalize(u)
      func add(_ a: V, _ b: V, _ c: V) {
        let v = simd_dot(simd_normalize(b - a), simd_normalize(c - a))
        normals[a, default: .zero] += normal * acos(max(-1, min(1, v)))
      }
      add(f.a.point, f.b.point, f.c.point)
      add(f.b.point, f.c.point, f.a.point)
      add(f.c.point, f.a.point, f.b.point)
    }
    func smooth(_ v: Vertex) -> Vertex {
      var value = v
      if let n = normals[v.point], simd_length_squared(n) > 0.000001 {
        value.normal = simd_normalize(n)
      }
      return value
    }
    func bisect(_ a: Vertex, _ b: Vertex, _ region: Region) -> Vertex {
      let limit: Float = region == .collar ? 0.07 : 0.14
      let d = b.point - a.point
      let n = a.normal
      let m = b.normal
      let bend = (simd_dot(d, m) * m - simd_dot(d, n) * n) / 8
      let cap = simd_length(d) * limit
      let t = min(1, cap / max(0.00001, simd_length(bend)))
      var v = a
      v.point = (a.point + b.point) * 0.5
      if region == .weight {
        // Interpolate the supplied eight-sided rim in polar coordinates
        // so its hole stays round and its original paint remains aligned.
        let u = U(a.point.x - s.ring.mid.x, a.point.y - s.ring.mid.y)
        let w = U(b.point.x - s.ring.mid.x, b.point.y - s.ring.mid.y)
        let left = simd_length(u)
        let right = simd_length(w)
        if min(left, right) > 0 {
          let direction = u / left + w / right
          if simd_length_squared(direction) > 0.0001 {
            let offset = simd_normalize(direction) * ((left + right) * 0.5)
            v.point.x = s.ring.mid.x + offset.x
            v.point.y = s.ring.mid.y + offset.y
          }
        }
      } else if region != .string {
        if max(a.point.y, b.point.y) > floor + 2 { v.point += t * bend }
        v.point.y = max(floor, v.point.y)
      }
      if a.point.x == 0 && b.point.x == 0 { v.point.x = 0 }
      v.uv = (a.uv + b.uv) * 0.5
      v.color = (a.color + b.color) * 0.5
      let average = n + m
      v.normal = simd_length_squared(average) > 0.000001 ? simd_normalize(average) : n
      return v
    }
    var out = [Triangle]()
    for (i, f) in source.enumerated() {
      if i % 512 == 0 { try Task.checkCancellation() }
      let a = smooth(f.a)
      let b = smooth(f.b)
      let c = smooth(f.c)
      func push(_ a: Vertex, _ b: Vertex, _ c: Vertex) {
        out.append(Triangle(a: a, b: b, c: c, region: f.region, part: f.part))
      }
      if detailOnly && (f.region == .torso || f.region == .collar) {
        push(a, b, c)
        continue
      }
      let ab = bisect(a, b, f.region)
      let bc = bisect(b, c, f.region)
      let ca = bisect(c, a, f.region)
      push(a, ab, ca)
      push(ab, b, bc)
      push(ca, bc, c)
      push(ab, bc, ca)
    }
    return out
  }
}

extension PersonalFigure {
  static var pendulumRig: SkinLayout {
    SkinLayout(Pose(unit: V(repeating: 1), floor: .zero).bones)
  }

  private struct Pose {
    let scale: V, base: V
    var bones: [Joint] = []

    init(_ s: Selection) {
      self.init(
        unit: V(s.torso.span.x * 0.5, s.height, s.head.high.z),
        floor: V(0, s.torso.low.y, 0))
    }

    init(unit: V, floor: V) {
      // Bind in units of reach, standing height and depth. These channel
      // names, hierarchy and order are the motion contract used by HypnoRig.
      base = floor
      scale = unit
      func add(_ name: String, _ parent: Int, _ offset: V) {
        bones.append(Joint(name: name, parent: parent, point: floor + offset * unit))
      }
      let hips = V(0, 0.282, -0.33)
      let chest = V(0, 0.475, -0.38)
      add("Hips", -1, hips)
      add("Waist", 0, V(0, 0.365, chest.z))
      add("Belly", 1, V(0, 0.38, -0.21))
      add("Chest", 1, chest)
      add("Ruff", 3, V(0, 0.61, 0.07))
      add("Mane", 3, V(0, 0.66, -0.56))
      add("Neck", 3, V(0, 0.625, -0.28))
      add("Head", 6, V(0, 0.68, -0.16))
      add("Nose", 7, V(0, 0.70, 0.60))
      add("NoseTip", 8, V(0, 0.65, 0.825))

      for (name, side) in [("L", Float(1)), ("R", Float(-1))] {
        let i = bones.count
        func limb(_ channel: String, _ parent: Int, _ x: Float, _ y: Float, _ z: Float) {
          add(name + channel, parent, V(side * x, y, z))
        }
        limb("Ear", 7, 0.135, 0.875, -0.025)
        limb("EarTip", i, 0.175, 0.935, -0.11)
        limb("Clavicle", 3, 0.13, 0.60, chest.z)
        limb("Arm", i + 2, 0.245, 0.598, -0.375)
        limb("ForeArm", i + 3, 0.485, 0.591, -0.36)
        limb("Hand", i + 4, 0.725, 0.588, -0.32)
        limb("Thumb", i + 5, 0.76, 0.56, 0.01)
        limb("Index", i + 5, 0.84, 0.598, -0.13)
        limb("IndexTip", i + 7, 0.91, 0.593, -0.14)
        limb("Fingers", i + 5, 0.84, 0.596, -0.425)
        limb("FingerTips", i + 9, 0.905, 0.591, -0.425)
        limb("Thigh", 0, 0.13, 0.275, -0.32)
        limb("Shin", i + 11, 1 / 7, 1 / 6, -0.075)
        limb("Foot", i + 12, 1 / 7, 0.056, -0.305)
        limb("Toes", i + 13, 1 / 7, 0.019, 0.12)
      }
      let grip = V(0.915, 0.558, -0.075)
      for link in 0..<6 {
        let name = link == 5 ? "Ring" : "Cord\(link + 1)"
        add(name, link == 0 ? 15 : 39 + link, grip - V(0, Float(link) / 20, 0))
      }
      for look in [
        "LSly", "RSly", "LAside", "RAside", "Heavy", "Shut",
        "Glare", "Wide", "Trance", "Pleased", "Wince",
      ] {
        add(look, 7, V(0, 0.758, 0.32))
      }
    }

    // Blend each articulated feature into its neighbour, keeping the two
    // sides of a UV seam attached even when the normals or pigments differ.
    func bind(_ p: V, _ region: Region) -> Skin {
      let unit = (p - base) / scale
      let x = abs(unit.x)
      let y = unit.y
      let z = unit.z
      let i = unit.x >= 0 ? 10 : 25
      switch region {
      case .head:
        // Project along the ear instead of applying a horizontal cutoff
        // through a sloped feature. The tip also lags the base of the nose.
        let ray = bones[i + 1].point - bones[i].point
        let along = simd_dot(p - bones[i].point, ray) / simd_length_squared(ray)
        let ear = x > 0.10 ? ramp(-0.05, 0.6, along) : 0
        let outer = ramp(0.6, 1.45, along)
        let nose = y < 0.75 && x < 0.11 ? ramp(0.645, 0.83, z) : 0
        let tip = ramp(0.83, 0.97, z) * (1 - ramp(0.625, 0.69, y))
        return weights([
          (7, 1 - ear - nose), (i, ear * (1 - outer)), (i + 1, ear * outer),
          (8, nose * (1 - tip)), (9, nose * tip),
        ])
      case .collar:
        // Follow the conical surface from the neck out over each shoulder.
        let distance = simd_length(U(p.x, p.z - bones[2].point.z)) / scale.x
        let neck = 0.55 * ramp(0.60, 2 / 3, y + z / 14) * (1 - ramp(0.22, 0.28, distance))
        let loose = (1 - neck) * ramp(0.175, 0.30, distance)
        let blade = loose * 0.55 * ramp(0.15, 0.27, x)
        let fluff = loose - blade
        let front = ramp(-0.38, 0.07, z)
        return weights([
          (6, neck), (3, 1 - neck - loose), (i + 2, blade),
          (4, fluff * front), (5, fluff * (1 - front)),
        ])
      default: break
      }
      if x > 0.35 && y > 0.4 {
        if x < 0.69 {
          let bend = ramp(0.43, 0.54, x)
          return weights([(i + 3, 1 - bend), (i + 4, bend)])
        }
        let hand = ramp(0.70, 0.755, x)
        let thumb = hand * ramp(0.73, 0.765, x) * ramp(-0.015, 0.14, z)
        let finger = ramp(0.82, 0.87, x) * (hand - thumb)
        let group = z > -0.22 ? i + 7 : i + 9
        let tip = ramp(0.885, 0.93, x)
        return weights([
          (i + 4, 1 - hand), (i + 5, hand - thumb - finger),
          (i + 6, thumb), (group, finger * (1 - tip)), (group + 1, finger * tip),
        ])
      }
      if y < 0.235 {
        // An angled plane through the ankle keeps the top of the foot rigid
        // and shifts the crease forward at the knee.
        let foot = 1 - ramp(0.02, 0.076, y - max(0, z + 0.10) * 0.12)
        let toes = foot * ramp(0.10, 0.22, z)
        let shin = (1 - foot) * (1 - ramp(0.115, 0.22, y - (z + 0.075) * 0.13))
        let thigh = 1 - foot - shin
        let hip = thigh * ramp(0.19, 1 / 3, y) * (1 - 0.5 * ramp(0.05, 0.23, x))
        return weights([
          (i + 14, toes), (i + 13, foot - toes), (i + 12, shin),
          (i + 11, thigh - hip), (0, hip),
        ])
      }
      let arm = ramp(0.20, 0.30, x) * ramp(0.475, 0.54, y)
      let blade = (1 - arm) * 0.70 * ramp(0.08, 0.22, x) * ramp(0.475, 0.565, y)
      let core = 1 - arm - blade
      let thigh =
        core * (1 - ramp(0.20, 0.34, y)) * ramp(0.005, 0.085, x)
        * (0.55 + 0.45 * ramp(0.05, 0.185, x))
      let middle = core - thigh
      let breathe = 0.8 * ramp(-0.42, 0, z) * (1 - ramp(0.09, 0.22, x))
      let belly = middle * breathe * ramp(0.275, 0.35, y) * (1 - ramp(0.41, 0.50, y))
      let ribs = ramp(0.41, 0.52, y)
      let waist = ramp(0.275, 0.40, y)
      let trunk = middle - belly
      return weights([
        (0, trunk * (1 - waist)), (1, trunk * waist * (1 - ribs)),
        (2, belly), (3, trunk * waist * ribs), (i + 11, thigh),
        (i + 2, blade), (i + 3, arm),
      ])
    }
  }
}

extension PersonalFigure {
  private struct Corner: Hashable {
    let position, normal, color: V
    let uv: U
    let skin: Skin
    init(_ v: Vertex) {
      position = v.point
      normal = v.normal
      color = v.color
      uv = v.uv
      skin = v.skin
    }
  }

  private struct Mesh {
    var indices = [UInt32](), vertices = [Vertex]()
    var lookup = [Corner: UInt32]()

    mutating func append(_ v: Vertex) {
      let key = Corner(v)
      if let index = lookup[key] {
        indices.append(index)
      } else {
        let index = UInt32(vertices.count)
        indices.append(index)
        lookup[key] = index
        vertices.append(v)
      }
    }
  }

  private static func fitPendulum(_ model: inout Model, _ grid: Grid, _ height: Int) throws {
    guard let s = sections(model, grid), s.head.high.z > 0 else { return }
    let pose = Pose(s)
    let once = try refine(s.faces, selection: s, detailOnly: false)
    let faces = try refine(once, selection: s, detailOnly: true)
    var meshes = [Mesh(), Mesh()]
    var bounds = Bounds()
    // The supplied string and weight are in a separate rest pose. Move
    // their existing faces to the index finger. Blend across link joints.
    let ring = pose.bones[45].point
    let grip = pose.bones[40].point
    let radius = s.height * 0.043
    let fit = V(2 * radius / s.ring.span.x, 2 * radius / s.ring.span.y, 2.5)
    for (ordinal, f) in faces.enumerated() {
      if ordinal % 512 == 0 { try Task.checkCancellation() }
      let side = f.a.point.x + f.b.point.x + f.c.point.x > 0 ? 0 : 1
      for look in 0..<(f.region == .eye ? 9 : 1) {
        for var v in [f.a, f.b, f.c] {
          switch f.region {
          case .weight:
            var offset = (v.point - s.ring.mid) * fit
            let size = simd_length(U(offset.x, offset.y))
            if size > 0 {
              let spread = 0.7 + 0.3 * radius / size
              offset.x *= spread
              offset.y *= spread
            }
            v.point = ring - V(0, radius, 0) + offset
            v.normal = simd_normalize(v.normal / fit)
            v.skin = weights([(45, 1)])
          case .string:
            let u = (s.string.high.y - v.point.y) / s.string.span.y
            let offset = (v.point - s.string.mid) * V(0.70, 0, 0.80)
            let along = 1.13 * u - 0.07
            v.point = grip + (ring - grip) * along + offset
            let progress = min(5, max(0, along * 5 - 0.5))
            let k = min(4, Int(progress))
            let t = ramp(0.24, 0.76, progress - Float(k))
            v.skin = weights([(40 + k, 1 - t), (41 + k, t)])
          case .eye:
            // The source supplies an open and a closed half-chart. Use
            // one or the other plus a small glance or eyelid adjustment,
            // without replacing any pixels or loading additional artwork.
            let channel = look < 2 ? 46 + 2 * look + side : 48 + look
            if [51, 55, 56].contains(channel) { v.uv.x += 0.5 }
            if channel == 48 || channel == 49 { v.uv.x += 0.01 }
            if channel == 50 || channel == 53 {
              let middle = floor(v.uv.y) + 0.91
              v.uv.y += (v.uv.y - middle) * (channel == 50 ? 0.16 : -0.14)
            }
            v.skin = weights([(channel, 1)])
          default:
            v.skin = pose.bind(v.point, f.region)
          }
          bounds.include(v.point)
          meshes[f.part].append(v)
        }
      }
    }
    guard meshes.allSatisfy({ !$0.indices.isEmpty }) else { return }
    let bytes = meshes.reduce(0) { $0 + $1.vertices.count * 28 + $1.indices.count * 4 }
    guard bytes <= 8 * PersonalGLB.mib else {
      throw PersonalGLB.Failure("This articulated model exceeds the geometry limit.")
    }
    model.mesh.low = bounds.low
    model.mesh.high = bounds.high
    model.mesh.joints = pose.bones
    // HypnoRig parks inactive expressions inside the head in the bind
    // pose, then restores one during playback with this world-space offset.
    let parked = V(0, 185, 160) / Grid(model, height).rate
    for i in meshes.indices {
      for j in meshes[i].vertices.indices where meshes[i].vertices[j].skin[0] >= 48 {
        meshes[i].vertices[j].point -= parked
      }
      model.mesh.parts[i] = Part(
        vertices: meshes[i].vertices, indices: meshes[i].indices,
        skinned: true, texture: model.mesh.parts[i].texture)
    }
  }
}
