#if canImport(ModelImport)
  import ModelImport
#endif
import CoreGraphics
import Foundation
import ImageIO
import simd

#if canImport(CartridgeUI)
  import CartridgeUI
#endif

/// The four regular opening actors share a packed scene with trainers,
/// props and terrain. Get the motion channels from the mounted scene and
/// replace only the requested draw ranges in the new personal overlay.
nonisolated enum PersonalRescue {
  static let ids: Set<Int> = [277, 280, 283, 288]
  typealias Row = [String: Any]
  typealias Model = PersonalGLB.Model
  typealias Part = GLB.Part
  typealias Vertex = GLB.Vertex
  typealias Joint = GLB.Joint
  typealias Skin = SIMD8<UInt8>
  typealias V = SIMD3<Float>
  typealias Failure = PersonalGLB.Failure

  static var incompatible: Failure {
    Failure(
      "This model doesn’t fit the opening battle. Use the regular form with its original body and eye textures."
    )
  }
  static var badScene: Failure {
    Failure(
      "The opening battle data doesn’t match this pack. Keep the installed characters and check the selected model."
    )
  }

  struct Layout {
    let id, offset, eye, count: Int
    let height: Float
    init(_ id: Int) throws {
      self.id = id
      // Match the authored stage scale, two texture sockets and eye slot.
      switch id {
      case 277: (offset, eye, count, height) = (0, 2, 17, 1.38)
      case 280: (offset, eye, count, height) = (2, 2, 31, 1.14)
      case 283: (offset, eye, count, height) = (4, 2, 31, 1.21)
      case 288: (offset, eye, count, height) = (6, 1, 33, 1.02)
      default: throw incompatible
      }
    }

    func channels(_ scene: Row) throws -> [Joint] {
      guard let rigs = scene["rigs"] as? [String: [Row]],
        let items = rigs[String(id)], items.count == count
      else { throw badScene }
      var names = Set<String>()
      return try items.enumerated().map { i, item in
        guard let name = item["name"] as? String, !name.isEmpty, names.insert(name).inserted,
          let parent = item["parent"] as? Int, parent >= -1, parent < i,
          let values = item["pivot"] as? [NSNumber], values.count == 3
        else { throw badScene }
        let point = V(values.map(\.floatValue))
        guard simd_length_squared(point) < 16 else { throw badScene }
        return Joint(name: name, parent: parent, point: point)
      }
    }
  }

  static func read(_ file: URL, limit: Int) throws -> Data {
    let info = try file.resourceValues(forKeys: [
      .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
    ])
    guard info.isRegularFile == true, info.isSymbolicLink != true,
      let size = info.fileSize, (1...limit).contains(size)
    else { throw badScene }
    let data = try Data(contentsOf: file, options: .mappedIfSafe)
    guard data.count == size else { throw badScene }
    return data
  }

  static func scene(_ directory: URL) throws -> Row {
    let raw = try read(directory.appendingPathComponent("scene.json"), limit: 1 << 20)
    guard let row = try JSONSerialization.jsonObject(with: raw) as? Row else { throw badScene }
    return row
  }

  struct Box {
    var low = V(repeating: .infinity), high = V(repeating: -.infinity)
    var span: V { high - low }
    var mid: V { (low + high) * 0.5 }
    mutating func add(_ point: V) {
      low = simd_min(low, point)
      high = simd_max(high, point)
    }
    init() {}
    init(_ part: Part) {
      for v in part.vertices { add(v.point) }
    }
  }

  static func prepare(_ model: inout Model, entry: Row, root: URL) throws {
    guard let id = entry["species"] as? Int, ids.contains(id),
      entry["key"] as? String == String(id)
    else { return }
    let layout = try Layout(id)
    guard entry["actor"] as? Int == id, entry["shiny"] as? Bool == false,
      entry["form"] as? String == "normal", model.mesh.textures.count == 2,
      (2...4).contains(model.mesh.parts.count),
      model.mesh.parts.allSatisfy({
        (1...2).contains($0.texture) && (3...12000).contains($0.vertices.count)
      }),
      model.mesh.textures.allSatisfy({ !$0.mirrorX && !$0.mirrorY }),
      model.mesh.parts.filter({ $0.texture == layout.eye }).count == 1,
      let eyes = model.mesh.parts.first(where: { $0.texture == layout.eye })
    else { throw incompatible }
    let rest = try layout.channels(scene(root.appendingPathComponent("rescue")))
    guard let head = rest.firstIndex(where: { $0.name == "Head" }) else { throw badScene }
    var body = model.mesh.parts.filter { $0.texture != layout.eye }
    var closed: Part?
    if id == 280, body.count > 1 {
      // The exporter includes separate open and shut bill shells. The
      // animated jaw needs only the shallower, closed shell, never both.
      body.sort { $0.vertices.count > $1.vertices.count }
      guard (2...3).contains(body.count), body[0].vertices.count > 4 * body[1].vertices.count else {
        throw incompatible
      }
      closed = body.dropFirst().min { Box($0).span.z < Box($1).span.z }
      body = [body[0]]
    }
    guard body.count == 1, let main = body.first else { throw incompatible }

    var bounds = Box(main)
    for part in [eyes, closed].compactMap({ $0 }) {
      for v in part.vertices { bounds.add(v.point) }
    }
    let height = bounds.span.y
    guard height > 0, height.isFinite else { throw incompatible }
    let scale = layout.height / height
    let center = V(bounds.mid.x, bounds.low.y, bounds.mid.z)
    let extent = bounds.span * scale
    guard scale.isFinite, extent.min() > 0.2, extent.max() < 2.3 else { throw incompatible }
    func placed(_ input: Part) -> Part {
      let vertices = input.vertices.map { v -> Vertex in
        var copy = v
        // The original rescue packet uses integer truncation for its
        // quantized grid. Do this only for linked actors, before fitting.
        copy.point = (((v.point - center) * scale) * 768).rounded(.towardZero) / 768
        copy.uv = (v.uv * 1024).rounded(.towardZero) / 1024
        copy.normal = ((v.normal * 127 + 128).rounded(.towardZero) - 128) / 127
        return copy
      }
      return Part(vertices: vertices, indices: input.indices, skinned: true, texture: input.texture)
    }
    var face = placed(eyes)
    let eyeBox = Box(face)
    guard eyeBox.low.x < 0, eyeBox.high.x > 0, eyeBox.mid.z > 0, eyeBox.span.y > 0,
      eyeBox.mid.y > layout.height * 0.3 && eyeBox.mid.y < layout.height * 0.9
    else { throw incompatible }
    if id == 277 {
      // Treecko's first eye column starts at the last row. Its seams
      // deliberately extend a few texels past the wrap boundary.
      let u = face.vertices.map(\.uv)
      guard u.allSatisfy({ (0...0.5).contains($0.x) && (0.73...1.02).contains($0.y) }),
        let start = u.map(\.y).min(), let end = u.map(\.y).max(), end - start > 0.20
      else { throw incompatible }
    } else {
      guard PersonalFinish.paired(face) != nil else { throw incompatible }
    }
    var actor = placed(main)
    let fitter = Fit(layout: layout, bones: rest)
    try Task.checkCancellation()
    switch id {
    case 277:
      guard model.mesh.joints.isEmpty else { throw incompatible }
      try fitter.tree(&actor)
    case 280:
      guard let closed, model.mesh.joints.contains(where: { $0.name == "Jaw" }) else {
        throw incompatible
      }
      actor = try fitter.chick(actor, mouth: placed(closed))
    case 283:
      guard model.mesh.joints.contains(where: { $0.name == "Feeler1" }) else { throw incompatible }
      try fitter.fin(&actor)
    case 288:
      let names = Dictionary(
        uniqueKeysWithValues: rest.enumerated().map { ($0.element.name, $0.offset) })
      guard model.mesh.joints.count == rest.count, main.skinned && eyes.skinned else {
        throw incompatible
      }
      let remap = try model.mesh.joints.map { joint -> UInt8 in
        guard let index = names[joint.name],
          simd_distance((joint.point - center) * scale, rest[index].point) < 0.04
        else { throw incompatible }
        return UInt8(index)
      }
      func reorder(_ part: inout Part) throws {
        for i in part.vertices.indices {
          let row = part.vertices[i].skin
          for k in 0..<4 {
            guard Int(row[k]) < remap.count else { throw incompatible }
            part.vertices[i].skin[k] = row[k + 4] > 0 ? remap[Int(row[k])] : 0
          }
        }
      }
      try reorder(&actor)
      try reorder(&face)
    default: throw incompatible
    }
    if id != 288 {
      let rigid = PersonalFigure.weights([(head, 1)])
      for i in face.vertices.indices { face.vertices[i].skin = rigid }
    }
    model.mesh.parts = layout.eye == 1 ? [face, actor] : [actor, face]
    model.mesh.joints = rest
    model.mesh.low = V(-extent.x / 2, 0, -extent.z / 2)
    model.mesh.high = V(extent.x / 2, extent.y, extent.z / 2)
    model.fitted = true
    let size = max(eyeBox.span.x * 2, extent.y * 0.65)
    model.portrait = .init(
      center: eyeBox.mid * 0.70 + rest[head].point * 0.30, size: size)
  }
}

extension PersonalRescue {
  // Unlike ordinary dex appearances the opening actor always applies
  // expression offsets. Reject an incompatible or empty sheet before
  // assembling it. Inspect a small thumbnail, never rewrite any pixels.
  static func checkEyes(_ data: Data, id: Int) throws {
    let missing = Failure(
      "The opening battle needs a full sheet of eye expressions. Choose a model with its original eye texture."
    )
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      CGImageSourceGetCount(source) == 1, CGImageSourceGetType(source) as String? == "public.png",
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let w = properties[kCGImagePropertyPixelWidth] as? Int,
      let h = properties[kCGImagePropertyPixelHeight] as? Int,
      (32...4096).contains(w), (32...4096).contains(h), h.isMultiple(of: 4),
      w * (id == 277 ? 2 : 1) == h,
      let image = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceThumbnailMaxPixelSize: 256,
        ] as CFDictionary), image.width <= 256, image.height <= 256,
      let space = CGColorSpace(name: CGColorSpace.sRGB)
    else { throw missing }
    let width = image.width
    let height = image.height
    var rgba = [UInt8](repeating: 0, count: width * height * 4)
    try rgba.withUnsafeMutableBytes { pointer in
      let info = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
      guard
        let context = CGContext(
          data: pointer.baseAddress, width: width, height: height,
          bitsPerComponent: 8, bytesPerRow: 4 * width, space: space, bitmapInfo: info)
      else { throw missing }
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    let window = PersonalFinish.Window(low: SIMD2(0.02, 0.02), high: SIMD2(0.48, 0.23))
    guard window.populated(.init(width: width, height: height, rgba: rgba)) else { throw missing }
  }

  // A scene can put a skin at the end of the file, away from its vertices.
  // Remove exactly the three referenced spans of each replaced draw. All
  // other draws keep their existing ranges relative to one another.
  private static func spans(_ chunk: Row, limit: Int) throws -> [Range<Int>] {
    guard let vertex = chunk["vertex"] as? Int, let start = chunk["start"] as? Int,
      let count = chunk["count"] as? Int, let stride = chunk["stride"] as? Int,
      let skin = chunk["skin"] as? Int, chunk["poses"] as? Int == 1,
      vertex >= 0, start > vertex, start <= limit, stride == start - vertex, stride % 20 == 0,
      count > 0, count % 3 == 0, count <= (limit - start) / 4,
      skin >= 0, skin <= limit - (stride / 20) * 8
    else { throw badScene }
    return [vertex..<start, start..<(start + count * 4), skin..<(skin + stride / 20 * 8)]
  }

  private static func relocate(_ chunk: Row, _ location: (Int) throws -> Int) throws -> Row {
    var value = chunk
    for field in ["vertex", "start", "skin"] {
      if let position = chunk[field] as? Int { value[field] = try location(position) }
    }
    return value
  }

  // New actors are written first. Walk the original scene a block at a time
  // so even an expanded opening scene need not be copied into a new buffer.
  private static func retain(
    _ file: URL, size: Int, excluding removed: [Range<Int>], output: FileHandle
  ) throws {
    var cursor = 0
    var skip = 0
    func append(_ data: Data) throws {
      try Task.checkCancellation()
      let end = cursor + data.count
      let origin = cursor - data.startIndex
      guard end <= size else { throw badScene }
      while cursor < end {
        if skip < removed.count, removed[skip].contains(cursor) {
          cursor = min(end, removed[skip].upperBound)
          if cursor == removed[skip].upperBound { skip += 1 }
        } else {
          let finish = skip < removed.count ? min(end, removed[skip].lowerBound) : end
          guard finish > cursor else { throw badScene }
          try output.write(contentsOf: data[(cursor - origin)..<(finish - origin)])
          cursor = finish
        }
      }
    }
    let bytes = try read(file, limit: 128 << 20)
    if let compact = try CompactAsset(bytes, limit: 128 << 20) {
      guard compact.count == size else { throw badScene }
      try compact.each(append)
    } else {
      guard bytes.count == size else { throw badScene }
      for start in stride(from: 0, to: bytes.count, by: 4 << 20) {
        try append(bytes[start..<min(bytes.count, start + (4 << 20))])
      }
    }
    guard skip == removed.count, cursor == size else { throw badScene }
  }

  private static func include(
    _ id: Int, _ model: URL, _ stage: URL, _ target: FileHandle, _ installed: inout Row
  ) throws -> [Row] {
    let layout = try Layout(id)
    let saved = try scene(model)
    let rest = try layout.channels(installed)
    let converted = try layout.channels(saved)
    guard
      zip(rest, converted).allSatisfy({ first, next in
        first.name == next.name && first.parent == next.parent
          && simd_distance(first.point, next.point) < 0.001
      }), let draws = saved["chunks"] as? [Row], draws.count == 2,
      saved["textures"] as? Int == 3
    else { throw incompatible }
    // Prepared and downloadable stages may quantize pivots differently.
    // Once the hierarchy and tolerance match, keep this actor's exact bind
    // points in both scenes. Other actors keep their own rig and artwork.
    let key = String(id)
    guard var rigs = installed["rigs"] as? [String: [Row]],
      let actor = (saved["rigs"] as? [String: [Row]])?[key]
    else { throw incompatible }
    rigs[key] = actor
    installed["rigs"] = rigs
    let geometry = try read(model.appendingPathComponent("scene.bin"), limit: 8 << 20)
    guard geometry.count == saved["bytes"] as? Int else { throw badScene }
    let base = Int(try target.offset())
    var linked = [Row]()
    for (i, draw) in draws.enumerated() {
      guard draw["actor"] as? Int == id, draw["tex"] as? Int == i + 1,
        draw["material"] as? Int == 8
      else { throw badScene }
      _ = try spans(draw, limit: geometry.count)
      var chunk = try relocate(draw) { base + $0 }
      chunk["tex"] = layout.offset + i + 1
      linked.append(chunk)
      let image = try read(model.appendingPathComponent("t\(i + 1).png"), limit: 24 << 20)
      if i + 1 == layout.eye { try checkEyes(image, id: id) }
      try image.write(
        to: stage.appendingPathComponent("t\(layout.offset + i + 1).png"),
        options: .withoutOverwriting)
    }
    let face = try read(model.appendingPathComponent("face.png"), limit: 1 << 20)
    try face.write(to: stage.appendingPathComponent("face\(id).png"), options: .withoutOverwriting)
    try target.write(contentsOf: geometry)
    return linked
  }

  static func link(models: [String: URL], root: URL, to folder: URL) throws {
    let selected = ids.filter { models[String($0)] != nil }
    guard !selected.isEmpty else { return }
    try Task.checkCancellation()
    let fm = FileManager.default
    let current = root.appendingPathComponent("rescue")
    let stage = folder.appendingPathComponent(".opening-" + UUID().uuidString, isDirectory: true)
    try fm.createDirectory(at: stage, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: stage) }
    var header = try scene(current)
    guard let chunks = header["chunks"] as? [Row], let size = header["bytes"] as? Int,
      (1...(128 << 20)).contains(size)
    else { throw badScene }
    let file = stage.appendingPathComponent("scene.bin")
    try Data().write(to: file, options: .withoutOverwriting)
    let handle = try FileHandle(forWritingTo: file)
    defer { try? handle.close() }
    var replacement = [Int: [Row]]()
    var removed = [Range<Int>]()
    for id in selected.sorted() {
      try Task.checkCancellation()
      let layout = try Layout(id)
      let old = chunks.filter { $0["actor"] as? Int == id }
      let slots = Set(old.compactMap { $0["tex"] as? Int })
      guard slots == [layout.offset + 1, layout.offset + 2] else { throw badScene }
      for draw in old { removed.append(contentsOf: try spans(draw, limit: size)) }
      // Always consume the staged, validated dex copy, never reopen the
      // user-provided model or a mutable cache during pack assembly.
      let model = folder.appendingPathComponent("dex/\(id)")
      replacement[id] = try include(id, model, stage, handle, &header)
    }
    removed.sort { $0.lowerBound < $1.lowerBound }
    guard zip(removed, removed.dropFirst()).allSatisfy({ $0.upperBound <= $1.lowerBound }) else {
      throw badScene
    }
    let added = Int(try handle.offset())
    let bytes = size + added - removed.reduce(0) { $0 + $1.count }
    guard (1...(128 << 20)).contains(bytes) else { throw badScene }
    var output = [Row]()
    for chunk in chunks {
      guard let actor = chunk["actor"] as? Int else { throw badScene }
      if selected.contains(actor) {
        if let list = replacement.removeValue(forKey: actor) { output.append(contentsOf: list) }
        continue
      }
      let moved = try relocate(chunk) { index in
        guard (0..<size).contains(index) else { throw badScene }
        var position = index + added
        for span in removed {
          guard !span.contains(index) else { throw badScene }
          if index < span.lowerBound { break }
          position -= span.count
        }
        return position
      }
      output.append(moved)
    }
    guard replacement.isEmpty else { throw badScene }
    try retain(
      current.appendingPathComponent("scene.bin"), size: size, excluding: removed, output: handle)
    guard try handle.offset() == UInt64(bytes) else { throw badScene }
    try handle.close()
    header["chunks"] = output
    header["bytes"] = bytes
    let metadata = try JSONSerialization.data(
      withJSONObject: header, options: [.sortedKeys, .withoutEscapingSlashes])
    try metadata.write(to: stage.appendingPathComponent("scene.json"), options: .withoutOverwriting)
    try Task.checkCancellation()
    try fm.moveItem(at: stage, to: folder.appendingPathComponent("rescue"))
  }
}
