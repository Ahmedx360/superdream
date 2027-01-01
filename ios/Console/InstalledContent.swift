import Compression
import CryptoKit
import Foundation

/// Only the pointer changes at activation. A session keeps its selected generation URL.
/// Older offline installers wrote just version, revision and generation.
enum InstalledContent {
  struct Selection: Codable, Sendable, Equatable {
    let generation, base: String
    let layers: [String]

    func check() throws {
      guard digest(generation), digest(base), layers.count <= 4,
        layers.allSatisfy({ digest($0) }), Set(layers).count == layers.count,
        !layers.isEmpty || generation == base else { throw CocoaError(.fileReadCorruptFile) }
    }
  }

  struct Pointer: Codable, Sendable {
    let version: Int
    let revision, generation: String
    let base: String?
    let layers: [String]?
    let previous: Selection?
    var disabled: Bool?
    var graphicsVersion: Int?
    var current: Selection {
      Selection(generation: generation, base: base ?? generation, layers: layers ?? [])
    }
  }

  static func digest(_ value: String, length: Int = 64) -> Bool {
    value.utf8.count == length && value.utf8.allSatisfy {
      (48...57).contains($0) || (97...102).contains($0)
    }
  }

  static func store(_ revision: String, storage: URL) throws -> URL {
    guard storage.isFileURL, digest(revision, length: 40) else { throw CocoaError(.fileReadInvalidFileName) }
    let url = storage.resolvingSymlinksInPath().appendingPathComponent("Packs/\(revision)", isDirectory: true)
    try checkPath(url.deletingLastPathComponent())
    try checkPath(url)
    return url
  }

  /// Reject links even when the destination does not exist yet.
  static func checkPath(_ url: URL) throws {
    var info = stat()
    if lstat(url.path, &info) == 0 {
      if (info.st_mode & S_IFMT) == S_IFLNK { throw CocoaError(.fileReadInvalidFileName) }
    } else if errno != ENOENT { throw CocoaError(.fileReadUnknown) }
  }

  static func pointer(_ revision: String, in store: URL) throws -> Pointer? {
    let url = store.appendingPathComponent("active.json")
    try checkPath(url)
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
    guard info.isRegularFile == true, (info.fileSize ?? .max) < 4096 else { throw CocoaError(.fileReadCorruptFile) }
    let record = try JSONDecoder().decode(Pointer.self, from: Data(contentsOf: url))
    guard record.revision == revision, record.version == 1 else { throw CocoaError(.fileReadCorruptFile) }
    try record.current.check()
    try record.previous?.check()
    return record
  }

  static func folder(_ generation: String, in store: URL) throws -> URL {
    guard digest(generation) else { throw CocoaError(.fileReadInvalidFileName) }
    let url = store.appendingPathComponent("generations/\(generation)", isDirectory: true)
    try checkPath(url.deletingLastPathComponent())
    try checkPath(url)
    return url
  }

  static func root(for revision: String, storage: URL = .applicationSupportDirectory) throws -> URL? {
    let directory = try store(revision, storage: storage)
    guard let info = try pointer(revision, in: directory), info.disabled != true else { return nil }
    let root = try folder(info.generation, in: directory)
    guard try root.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return root
  }
}

extension InstalledContent {
  // Game packages link statically into this executable. Hash once per process
  // so a locally rebuilt validator invalidates receipts even at the same version.
  private static let validatorBuild: Data? = {
    guard let url = Bundle.main.executableURL,
      let handle = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { try? handle.close() }
    var digest = SHA256()
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    digest.update(data: Data("Prism validation 1\0\(version)\0".utf8))
    do {
      while let bytes = try handle.read(upToCount: 1 << 20), !bytes.isEmpty {
        digest.update(data: bytes)
      }
      return Data(digest.finalize())
    } catch { return nil }
  }()

  // Only for app-owned immutable generations. The installer validates incoming
  // data in full. Receipts live outside all pack and overlay trees. Check every
  // entry, since changing a file in place need not change its parent directory.
  private static func fingerprint(
    _ root: URL, revision: String, build: Data, checkFile: ((String, stat) throws -> Void)? = nil
  ) throws
    -> (receipt: Data, contents: Data)
  {
    var contents = SHA256()
    var hash = SHA256()
    hash.update(data: build)
    hash.update(data: Data((revision + root.lastPathComponent).utf8))
    let fm = FileManager.default
    func visit(_ path: String, relative: String, depth: Int) throws {
      try Task.checkCancellation()
      var info = stat()
      guard depth <= 8, lstat(path, &info) == 0 else { throw CocoaError(.fileReadCorruptFile) }
      let type = info.st_mode & S_IFMT
      guard type == S_IFDIR || (depth > 0 && type == S_IFREG) else {
        throw CocoaError(.fileReadInvalidFileName)
      }
      if type == S_IFREG { try checkFile?(String(relative.dropFirst()), info) }
      // NUL cannot appear in a path. ctime catches writes with restored mtime.
      let key = "\(relative)\0\(info.st_dev):\(info.st_ino):\(info.st_mode):\(info.st_size):"
        + "\(info.st_mtimespec.tv_sec):\(info.st_mtimespec.tv_nsec):"
      let shared = Data(key.utf8)
      contents.update(data: shared)
      hash.update(data: shared)
      hash.update(data: Data("\(info.st_ctimespec.tv_sec):\(info.st_ctimespec.tv_nsec)\n".utf8))
      if type == S_IFDIR {
        for name in try fm.contentsOfDirectory(atPath: path).sorted() {
          try visit(path + "/" + name, relative: relative + "/" + name, depth: depth + 1)
        }
      }
    }
    try visit(root.path, relative: "", depth: 0)
    return (Data(hash.finalize()), Data(contents.finalize()))
  }

  /// Inventory receipts always use the strict stamp, even after app updates.
  static func inventoryStamp(
    _ directory: URL, revision: String, checkFile: ((String, stat) throws -> Void)? = nil
  ) throws -> Data {
    try fingerprint(
      directory, revision: revision, build: Data("inventory".utf8), checkFile: checkFile
    ).receipt
  }

  /// Bind the exact checked paths, sizes and logical digests to this build and
  /// installed tree. The single-file generation ID alone omits the filename.
  static func inventoryReceipt(_ entries: Data, stamp: Data) -> Data? {
    guard let validatorBuild else { return nil }
    var hash = SHA256()
    hash.update(data: Data("base inventory 1\0".utf8))
    hash.update(data: validatorBuild)
    hash.update(data: stamp)
    hash.update(data: entries)
    return Data(hash.finalize())
  }

  static func validatedRoot(for revision: String, storage: URL = .applicationSupportDirectory,
                            validate: (URL) throws -> Void) throws -> URL? {
    guard let directory = try root(for: revision, storage: storage) else { return nil }
    guard let build = validatorBuild else {
      try validate(directory)
      return directory
    }
    let receipt = storage.appendingPathComponent("validation-" + revision + ".stamp")
    var before = try fingerprint(directory, revision: revision, build: build)
    var info = stat()
    let hit = lstat(receipt.path, &info) == 0 && info.st_mode & S_IFMT == S_IFREG
      && info.st_size == before.receipt.count && (try? Data(contentsOf: receipt)) == before.receipt
    if !hit {
      try validate(directory)
      let after = try fingerprint(directory, revision: revision, build: build)
      if after.receipt != before.receipt {
        // iOS can change only ctime across hundreds of files during an app
        // update. Retry once, requiring a complete, stable validation. Never
        // reuse a receipt based on the less restrictive comparison.
        guard after.contents == before.contents,
              try root(for: revision, storage: storage) == directory
        else { throw CocoaError(.fileReadCorruptFile) }
        // Provisioning can still be changing ctime after several seconds.
        // Let those writes settle off the main thread before paying for the
        // single retry. A moving target never receives a validation receipt.
        before = after
        for delay in [0.35, 0.75, 1.5, 3, 5, 8, 10] {
          try Task.checkCancellation()
          Thread.sleep(forTimeInterval: delay)
          let next = try fingerprint(directory, revision: revision, build: build)
          guard next.contents == before.contents else { throw CocoaError(.fileReadCorruptFile) }
          if next.receipt == before.receipt { break }
          before = next
        }
        try validate(directory)
        guard try fingerprint(directory, revision: revision, build: build).receipt == before.receipt
        else { throw CocoaError(.fileReadCorruptFile) }
      }
    }
    guard let selected = try root(for: revision, storage: storage) else { return nil }
    guard selected == directory else { throw CocoaError(.fileReadCorruptFile) }
    if !hit, (try? checkPath(receipt)) != nil {
      // A missing, damaged or unwritable receipt only costs another validation.
      try? before.receipt.write(to: receipt, options: .atomic)
    }
    return selected
  }
}

/// An independently readable binary asset. The logical file identity always
/// refers to its expanded data, whether installed from Files or a download.
public struct CompactAsset: Sendable {
  private static let marker = Data("SDBLOCK1".utf8)
  private static let blockSize = 4 << 20
  private struct Block: Sendable {
    let range: Range<Int>, mode: Int, offset: Int, count: Int
  }
  private let file: Data
  private let blocks: [Block]
  public let count: Int

  public init?(_ data: Data, limit: Int = 512 << 20) throws {
    guard data.starts(with: Self.marker) else { return nil }
    let corrupt = CocoaError(.fileReadCorruptFile)
    guard data.count >= 18 else { throw corrupt }
    let (size, frames): (Int, [Block]) = try data.withUnsafeBytes { bytes in
      func word(_ at: Int) -> Int {
        Int(UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: at, as: UInt32.self)))
      }
      let size = word(8)
      guard size <= min(limit, 512 << 20), size > bytes.count else { throw corrupt }
      var offset = 0
      var cursor = 12
      var frames = [Block]()
      while offset < size {
        guard cursor <= bytes.count - 5 else { throw corrupt }
        let expected = min(Self.blockSize, size - offset)
        let mode = Int(bytes[cursor])
        let length = word(cursor + 1)
        cursor += 5
        guard (1...expected).contains(length), length <= bytes.count - cursor,
          (mode == 0 && length == expected) || mode == 1 || mode == 20
        else { throw corrupt }
        let start = data.startIndex + cursor
        frames.append(
          Block(range: start..<start + length, mode: mode, offset: offset, count: expected))
        cursor += length
        offset += expected
      }
      guard cursor == bytes.count else { throw corrupt }
      return (size, frames)
    }
    count = size
    file = data
    blocks = frames
  }

  private func read(_ block: Block) throws -> Data {
    try Self.frame(file[block.range], mode: block.mode, expected: block.count)
  }

  public func each(_ receive: (Data) throws -> Void) throws {
    for block in blocks {
      try Task.checkCancellation()
      try autoreleasepool { try receive(read(block)) }
    }
  }

  /// At runtime write directly into the destination (often a shared Metal
  /// buffer). Each worker owns disjoint output and one bounded scratch block.
  public func write(into destination: UnsafeMutableRawBufferPointer) throws {
    guard destination.count == count, let address = destination.baseAddress else {
      throw CocoaError(.fileReadCorruptFile)
    }
    nonisolated(unsafe) let root = address
    let lock = NSLock()
    nonisolated(unsafe) var invalid = false
    let jobs = min(4, blocks.count)
    DispatchQueue.concurrentPerform(iterations: jobs) { worker in
      for i in stride(from: worker, to: blocks.count, by: jobs) {
        let block = blocks[i]
        do {
          try autoreleasepool {
            try read(block).withUnsafeBytes { bytes in
              root.advanced(by: block.offset).copyMemory(
                from: bytes.baseAddress!, byteCount: bytes.count)
            }
          }
        } catch {
          lock.withLock { invalid = true }
          return
        }
      }
    }
    if invalid { throw CocoaError(.fileReadCorruptFile) }
  }

  public func expanded() throws -> Data {
    var result = Data(count: count)
    try result.withUnsafeMutableBytes { try write(into: $0) }
    return result
  }

  static func frame(_ data: Data, mode: Int, expected: Int) throws -> Data {
    guard (1...blockSize).contains(expected), (1...expected).contains(data.count) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    switch mode {
    case 0 where data.count == expected: return data
    case 1: return try decode(data, count: expected)
    case 20: return restore(try decode(data, count: expected), width: mode)
    default: throw CocoaError(.fileReadCorruptFile)
    }
  }

  private static func decode(_ frame: Data, count: Int) throws -> Data {
    // The spare byte distinguishes an oversized stream from an exact fit.
    var bytes = Data(count: count + 1)
    try bytes.withUnsafeMutableBytes { (dst: UnsafeMutableRawBufferPointer) in
      try frame.withUnsafeBytes { (src: UnsafeRawBufferPointer) in
        var stream = compression_stream(
          dst_ptr: dst.bindMemory(to: UInt8.self).baseAddress!, dst_size: dst.count,
          src_ptr: src.bindMemory(to: UInt8.self).baseAddress!, src_size: src.count, state: nil)
        guard
          compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_BROTLI)
            == COMPRESSION_STATUS_OK
        else { throw CocoaError(.fileReadCorruptFile) }
        defer { compression_stream_destroy(&stream) }
        stream.dst_ptr = dst.bindMemory(to: UInt8.self).baseAddress!
        stream.dst_size = dst.count
        stream.src_ptr = src.bindMemory(to: UInt8.self).baseAddress!
        stream.src_size = src.count
        let status = compression_stream_process(
          &stream, Int32(COMPRESSION_STREAM_FINALIZE.rawValue))
        guard status == COMPRESSION_STATUS_END, stream.src_size == 0, stream.dst_size == 1
        else { throw CocoaError(.fileReadCorruptFile) }
      }
    }
    bytes.removeLast()
    return bytes
  }

  /// Undo a byte-plane delta filter. A partial final row is stored unchanged.
  private static func restore(_ planes: Data, width: Int) -> Data {
    let count = planes.count
    let end = count / width * width
    var result = Data(count: count)
    result.withUnsafeMutableBytes { (dst: UnsafeMutableRawBufferPointer) in
      planes.withUnsafeBytes { (src: UnsafeRawBufferPointer) in
        var source = 0
        for lane in 0..<width {
          var value: UInt8 = 0
          var index = lane
          while index < end {
            value &+= src[source]
            dst[index] = value
            source += 1
            index += width
          }
        }
        for index in end..<count { dst[index] = src[index] }
      }
    }
    return result
  }
}
