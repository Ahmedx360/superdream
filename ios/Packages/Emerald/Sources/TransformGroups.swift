import MetalKit
import simd

/// The pieces of one place: what stands where, its drawing, and which vertices of the
/// meshes belong to it. Finding them takes longer than a frame, so it is done beside the
/// game when the player stands still, and kept for as long as the place stays the same.
final class TransformGroup {
  /// Two cottages may share one mesh, so where it stands is part of the key.
  struct Key: Hashable { let mesh: ObjectIdentifier, vertex: Int, shift: V2 }
  struct Part { let mesh: MTLBuffer; var runs: [Int: Int] }
  /// One loaded mesh at its place. Another list of them needs other vertices.
  struct Sheet: Equatable {
    let id: Int32, mesh: ObjectIdentifier, offset: V2
  }
  let map: UnsafeMutablePointer<TransformMap>, world: OpaquePointer
  var board: [UInt32], roof: [UInt8]
  /// The drawing as it was found. If it changed since, it has to be sent again.
  let drawing: MTLTexture?, from: MTLTexture?
  var changed = false
  let tags: [Key: Int], labels: MTLBuffer?
  fileprivate var sheets: [Sheet]
  let indoor: Bool, hollow: Bool, middle: V2
  private let asked: V2  // where the parts were collected from
  /// The usual colour of each building's roof, for the side of it that was never drawn.
  let tints: [SIMD4<Float>]

  /// Runs away from the main thread, one at a time: the C side has one set of work tables.
  fileprivate init?(_ glance: OpaquePointer, _ at: V2, doors: [Float], parts: [Key: Part], sheets: [Sheet], _ device: MTLDevice) {
    guard let world = transformBoard(glance, at.x, at.y) else { return nil }
    asked = at
    let side = Int(TransformSide), n = Int(TransformSpan)
    var board = [UInt32](repeating: 0, count: side * side), roof = [UInt8](repeating: 0, count: side * side)
    transformFirst(world, &board, &roof)
    var signs = [Float](repeating: 0, count: 128)
    let signCount = transformSigns(world, &signs, 64)
    let map = UnsafeMutablePointer<TransformMap>.allocate(capacity: 1)
    indoor = transformIndoor(world)
    hollow = transformHollow(world)
    transformGroup(map, at.x, at.y, world, doors, Int32(doors.count / 2), signs, signCount, indoor, board)
    var steps = [Int8](repeating: 0, count: 2 * n * n)
    transformCut(map, &board, roof, &steps)
    let small = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Sint, width: n, height: n, mipmapped: false)
    from = device.makeTexture(descriptor: small)
    from?.replace(region: MTLRegionMake2D(0, 0, n, n), mipmapLevel: 0, withBytes: steps, bytesPerRow: 2 * n)

    // Follow every connected part of the nearby meshes.
    var offsets = [Key: Int](), sizes = [Int](), total = 0
    let work = Array(parts)
    for (key, part) in work {
      let runs = part.runs.map { TransformRun(start: $0.key, count: Int32($0.value)) }
      let size = Int(transformVertices(part.mesh.contents().assumingMemoryBound(to: UInt8.self), runs, Int32(runs.count)))
      offsets[key] = total
      sizes.append(size)
      total += (size + 255) & ~255
    }
    labels = device.makeBuffer(length: max(256, total), options: .storageModeShared)
    if let labels {
      let bytes = labels.contents().assumingMemoryBound(to: UInt8.self)
      var sorted = [TransformParts]()
      for (i, (key, part)) in work.enumerated() {
        let runs = part.runs.map { TransformRun(start: $0.key, count: Int32($0.value)) }
        sorted.append(transformSort(map, part.mesh.contents().assumingMemoryBound(to: UInt8.self), key.vertex, runs,
                      Int32(runs.count), Int32(sizes[i]), key.shift.x, key.shift.y, bytes + offsets[key]!))
      }
      transformSettle(map, bytes, total)
      var starts: [UnsafeMutablePointer<UInt8>?] = work.map { bytes + offsets[$0.key]! }
      transformCrown(map, &sorted, &starts, Int32(sorted.count), &board)
    }
    drawing = Self.page(device)
    drawing?.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, withBytes: board, bytesPerRow: side * 4)
    var x: Float = 0, z: Float = 0
    transformMiddle(world, &x, &z)
    tints = Self.tints(map, board)
    (middle, tags, self.sheets) = (V2(x, z), labels == nil ? [:] : offsets, sheets)
    (self.map, self.world, self.board, self.roof) = (map, world, board, roof)
  }
  /// Neighbour maps arrive one after another. Most of them have nothing near enough to matter,
  /// and then what was found stays good.
  fileprivate func holds(_ now: [Sheet], _ parts: (V2) -> [Key: Part]) -> Bool {
    if sheets == now { return true }
    guard !tags.isEmpty else { return false }
    let used = Set(tags.keys.map(\.mesh))
    guard sheets.allSatisfy({ !used.contains($0.mesh) || now.contains($0) }) else { return false }
    let near = parts(asked)
    guard near.count == tags.count, near.keys.allSatisfy({ tags[$0] != nil }) else { return false }
    sheets = now
    return true
  }
  deinit {
    map.deallocate()
    transformBoardFree(world)
  }
  private static func tints(_ map: UnsafePointer<TransformMap>, _ board: [UInt32]) -> [SIMD4<Float>] {
    let side = Int(TransformSide)
    return withUnsafeBytes(of: map.pointee.pieces) { raw in
      raw.bindMemory(to: TransformPiece.self).enumerated().map { i, p in
        guard i > 0, i <= map.pointee.count, p.low < 100, p.right > p.left, p.bottom > p.top else { return .zero }
        var counts = [UInt32: Int]()
        for y in max(0, Int(p.top))..<min(side, Int(p.top) + (Int(p.bottom) - Int(p.top)) * 2 / 5) {
          for x in max(0, Int(p.left))..<min(side, Int(p.right)) where board[y * side + x] >> 24 == i {
            counts[board[y * side + x] & 0xffffff, default: 0] += 1
          }
        }
        // Outlines are common, but no roof is made of them.
        func light(_ c: UInt32) -> Int { Int(c & 255) + Int(c >> 8 & 255) + Int(c >> 16 & 255) }
        let most = counts.filter { light($0.key) > 270 }.max { ($0.value, $0.key) < ($1.value, $1.key) }?.key ?? 0x808080
        func linear(_ v: UInt32) -> Float { pow((Float(v & 255) / 255 + 0.055) / 1.055, 2.4) }
        return SIMD4(linear(most), linear(most >> 8), linear(most >> 16), 1)
      }
    }
  }
  static func page(_ device: MTLDevice) -> MTLTexture? {
    device.makeTexture(descriptor: .texture2DDescriptor(
      pixelFormat: .rgba8Unorm_srgb, width: Int(TransformSide), height: Int(TransformSide), mipmapped: false))
  }
}

/// Keeps the groups of this place and the two before it, which are mostly the other side of a door.
final class TransformGroups {
  private static let most = 3
  private let device: MTLDevice
  private let queue = DispatchQueue(label: "transform.groups", qos: .userInitiated)
  private var kept = [TransformGroup](), round = 0
  private(set) var busy = false
  private var hurried = false
  init(_ device: MTLDevice) { self.device = device }

  /// A group that still holds: same place, same blocks, same meshes, and near enough to
  /// its middle that the drawing reaches past the screen.
  func find(_ at: V2, within: Float, _ sheets: [TransformGroup.Sheet],
            _ parts: (V2) -> [TransformGroup.Key: TransformGroup.Part] = { _ in [:] }) -> TransformGroup? {
    guard let i = kept.firstIndex(where: {
      max(abs($0.middle.x - at.x), abs($0.middle.y - at.y)) <= within && $0.holds(sheets, parts) && transformFresh($0.world)
    }) else { return nil }
    let found = kept.remove(at: i)
    kept.append(found)
    return found
  }
  /// The caller asks again when it is done. Only the glance at the game happens here.
  func request(_ at: V2, doors: [V2], parts: [TransformGroup.Key: TransformGroup.Part], sheets: [TransformGroup.Sheet], urgent: Bool) {
    guard !busy, let glance = transformGlance() else { return }
    busy = true
    hurried = urgent
    let asked = CACurrentMediaTime()
    let round = round, device = device, doors = doors.flatMap { [$0.x, $0.y] }
    queue.async(qos: urgent ? .userInteractive : .userInitiated, flags: urgent ? .enforceQoS : []) { [weak self] in
      #if DEBUG
        // For trying a device that is too busy: -FlipDelay SECONDS
        Thread.sleep(forTimeInterval: UserDefaults.standard.double(forKey: "FlipDelay"))
      #endif
      let made = TransformGroup(glance, at, doors: doors, parts: parts, sheets: sheets, device)
      DispatchQueue.main.async {
        guard let self, self.round == round else { return }
        self.busy = false
        NSLog("Flip: pieces %@ after %.0f ms", made == nil ? "failed" : "found", (CACurrentMediaTime() - asked) * 1000)
        guard let made else { return }
        self.kept.append(made)
        self.kept.removeFirst(max(0, self.kept.count - Self.most))
      }
    }
  }
  /// Somebody waits. Lifts what is already under way above the rest of a busy device.
  func hurry() {
    guard busy, !hurried else { return }
    hurried = true
    queue.async(qos: .userInteractive, flags: .enforceQoS) {}
  }
  /// Memory is short. A change under way keeps its own.
  func trim() { kept = [] }
  /// The cartridge is about to be put away, and with it what a grouping reads.
  func forget() {
    queue.sync {}
    round += 1
    busy = false
    kept = []
  }
}
