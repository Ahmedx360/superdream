import Foundation
import Metal

/// Shared textures and fracture geometry for the two fire sequences. Files
/// belong to the active title generation. Ordinary attacks need none of them.
struct TakeFire {
  private static let names = ["column", "above", "lick", "puff", "cracks", "stone"]
  private static var root: URL { content.appendingPathComponent("moves") }

  static func available(dragon: Bool) -> Bool {
    var paths = (names + ["plates"]).map { "blast/" + $0 + ".bin" }
    if dragon { paths.append("outrage/dragon.bin") }
    return paths.allSatisfy { FileManager.default.isReadableFile(atPath: root.appendingPathComponent($0).path) }
  }

  let books: [MTLTexture]
  let plates, cells: MTLBuffer
  let shards: Int
  let head: (mesh: MTLBuffer, order: MTLBuffer, corners: Int)?

  /// Publish a complete, immutable set after decoding on a worker queue.
  final class Load: @unchecked Sendable {
    private let lock = NSLock()
    private var result: TakeFire?
    var ready: TakeFire? { lock.withLock { result } }

    init(_ device: MTLDevice, dragon: Bool) {
      let directory = TakeFire.root
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        guard let fire = TakeFire(device, directory, dragon: dragon) else { return }
        self?.lock.withLock { self?.result = fire }
      }
    }
  }

  private init?(_ device: MTLDevice, _ root: URL, dragon: Bool) {
    func words(_ d: Data, _ n: Int) -> [Int] {
      d.withUnsafeBytes { raw in (0..<n).map { Int(raw.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self)) } }
    }
    func book(_ name: String) -> MTLTexture? {
      guard let d = try? Packs.data(root.appendingPathComponent("blast/\(name).bin")), d.count > 32 else { return nil }
      let h = words(d, 5)
      let w = h[0], t = h[1], n = h[2], small = h[3] == 1
      guard (1...2048).contains(w), (1...2048).contains(t), (1...128).contains(n),
        h[3] <= 1, h[4] <= 1, !small || h[4] == 0 else { return nil }
      let row = small ? (w + 5) / 6 * 16 : w * 4
      let size = row * (small ? (t + 5) / 6 : t)
      guard d.count == 32 + size * n, size * n <= 32 * 1024 * 1024 else { return nil }
      let desc = MTLTextureDescriptor()
      desc.textureType = .type2DArray
      desc.pixelFormat = small ? .astc_6x6_ldr : .rgba8Unorm
      (desc.width, desc.height, desc.arrayLength) = (w, t, n)
      desc.usage = .shaderRead
      desc.storageMode = .shared
      guard let x = device.makeTexture(descriptor: desc) else { return nil }
      d.withUnsafeBytes { raw in
        if h[4] == 1 {
          // Planar RGBA with channel-specific steps and differences along each row.
          let from = raw.baseAddress!.assumingMemoryBound(to: UInt8.self), area = w * t
          var flat = [UInt8](repeating: 0, count: size)
          for i in 0..<n {
            flat.withUnsafeMutableBufferPointer { out in
              for c in 0..<4 {
                var last: UInt8 = 0
                for j in 0..<area {
                  last = (j % w == 0 ? 0 : last) &+ from[32 + i * size + c * area + j]
                  out[j * 4 + c] = last &* from[20 + c]
                }
              }
              x.replace(region: MTLRegionMake2D(0, 0, w, t), mipmapLevel: 0, slice: i, withBytes: out.baseAddress!, bytesPerRow: row, bytesPerImage: size)
            }
          }
          return
        }
        for i in 0..<n {
          x.replace(region: MTLRegionMake2D(0, 0, w, t), mipmapLevel: 0, slice: i,
                    withBytes: raw.baseAddress! + 32 + i * size, bytesPerRow: row, bytesPerImage: size)
        }
      }
      return x
    }
    func cut(_ d: Data, _ from: Int, _ count: Int) -> MTLBuffer? {
      guard count > 0, d.count >= from + count else { return nil }
      return d.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress! + from, length: count) }
    }
    guard let stone = try? Packs.data(root.appendingPathComponent("blast/plates.bin")), stone.count > 16 else { return nil }
    let s = words(stone, 2)
    guard s[0].isMultiple(of: 3), 16 + (s[0] + s[1]) * 32 == stone.count else { return nil }
    let start = 16 + s[1] * 32
    guard stone.withUnsafeBytes({ raw in
      (0..<s[0]).allSatisfy { i in
        let cell = raw.loadUnaligned(fromByteOffset: start + 32 * i + 24, as: Float.self)
        return cell >= 0 && cell < Float(s[1]) && cell.rounded() == cell
      }
    }), let cells = cut(stone, 16, s[1] * 32), let plates = cut(stone, start, s[0] * 32) else { return nil }
    (self.cells, self.plates, shards) = (cells, plates, s[0])
    if dragon {
      guard let d = try? Packs.data(root.appendingPathComponent("outrage/dragon.bin")), d.count > 16 else { return nil }
      let m = words(d, 2), offset = 16 + m[0] * 48
      guard m[1].isMultiple(of: 3), offset + m[1] * 4 == d.count,
        d.withUnsafeBytes({ raw in
          (0..<m[1]).allSatisfy { raw.loadUnaligned(fromByteOffset: offset + 4 * $0, as: UInt32.self) < m[0] }
        }), let mesh = cut(d, 16, m[0] * 48), let order = cut(d, offset, m[1] * 4)
      else { return nil }
      head = (mesh, order, m[1])
    } else {
      head = nil
    }
    books = Self.names.compactMap(book)
    guard books.count == Self.names.count else { return nil }
  }
}
