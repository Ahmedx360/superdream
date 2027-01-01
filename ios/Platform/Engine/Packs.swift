import Foundation

public struct Contract {
  public let revision: String
  public let fieldColors: Int
  public let binds: [Int: String]
  public let traits: [Int: [String]]
  let variants: [Int: Variant]
  public init(revision: String, fieldColors: Int, binds: [Int: String], traits: [Int: [String]],
              variants: [Int: Variant] = [:]) {
    precondition(Set(binds.keys).isDisjoint(with: variants.keys))
    self.variants = variants
    precondition(Set(binds.keys) == Set(traits.keys))
    self.fieldColors = fieldColors
    self.traits = traits
    self.revision = revision
    self.binds = binds
  }
}

public struct FieldStyle: Decodable {
  public let colors: [UInt32]
  public let scale: Float
}

public struct Snapshot {
  public let style: FieldStyle
  public let models: [Int: Model]
  public let sources: [Int: String]
  public let warnings: [String]
  let pages: ModelPages
  public func model(_ slot: Int) -> Model? { models[slot] ?? pages.value(slot) }
}

private struct Layer {
  let style: FieldStyle?
  let base: Bool, models: [Int: Model]
  var records = [Int: Record]()
  init(_ bytes: Data, for contract: Contract, installing: Bool = false) throws {
    if bytes.starts(with: Archive.magic) {
      let index = try Archive(bytes, contract: contract)
      base = index.base
      style = index.style
      var pinned = [Int: Model]()
      for (slot, record) in index.records {
        if contract.binds[slot] != nil {
          pinned[slot] = try record.decode()
        } else {
          if installing { _ = try autoreleasepool { try record.decode() } }
          records[slot] = record
        }
      }
      models = pinned
      return
    }
    guard bytes.count <= 33_554_432 else { throw ImportError.invalidPack }
    guard bytes.starts(with: Data("bplist00".utf8)),
      let root = try PropertyListSerialization.propertyList(from: bytes, format: nil) as? [String: Any],
      let version = root["version"] as? Int,
      let revision = root["revision"] as? String, revision == contract.revision,
      let base = root["base"] as? Bool, root.count == (base ? 5 : 4),
      version == 3 || (!base && version == 2),
      let entries = root["entries"] as? [String: [String: Any]], !entries.isEmpty,
      !base || entries.count == contract.binds.count
    else { throw ImportError.invalidPack }
    if base {
      guard let data = root["style"] as? Data, data.count <= 4096,
        let style = try? JSONDecoder().decode(FieldStyle.self, from: data),
        style.colors.count == contract.fieldColors, style.colors.allSatisfy({ $0 <= 0xffffff }),
        (0.75...1.25).contains(style.scale) else { throw ImportError.invalidPack }
      self.style = style
    } else { style = nil }
    var models = [Int: Model]()
    for (key, entry) in entries {
      guard let slot = Int(key), String(slot) == key, let bind = contract.binds[slot],
        let traits = entry["traits"] as? [String], traits == contract.traits[slot] else {
        throw ImportError.invalidPack
      }
      models[slot] = try Model(slot: slot, bind: bind, entry: entry)
    }
    self.base = base
    self.models = models
  }
}

// The library owner serializes installs. Write immutable blobs before the
// small activation record changes. Live sessions own their decoded models.
public struct PackStore {
  public let root: URL
  public let contract: Contract
  private let fm = FileManager.default
  private var index: URL { root.appendingPathComponent("active.json") }
  public init(directory: URL, contract: Contract) {
    root = directory.appendingPathComponent("Packs").appendingPathComponent(contract.revision)
    self.contract = contract
  }
  private func blob(_ id: String) -> URL { root.appendingPathComponent(id + ".prism") }
  private struct Active: Codable {
    var base: String?
    var overlays: [String] = []
  }
  private func active() throws -> Active {
    guard fm.fileExists(atPath: index.path) else { return Active() }
    let state = try JSONDecoder().decode(Active.self, from: Data(contentsOf: index))
    let keys = state.overlays + [state.base].compactMap { $0 }
    guard keys.count <= 5,
      keys.allSatisfy({ $0.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil })
    else { throw ImportError.invalidPack }
    return state
  }
  private func save(_ active: Active) throws {
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    try JSONEncoder().encode(active).write(to: index, options: .atomic)
  }
  private func read(_ url: URL) throws -> Data {
    let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard info.isRegularFile == true, info.isSymbolicLink != true, let count = info.fileSize,
      (8...536_870_912).contains(count) else { throw ImportError.invalidPack }
    let data = try Data(contentsOf: url, options: .mappedIfSafe)
    guard data.count == count else { throw ImportError.invalidPack }
    return data
  }
  private func checked(_ id: String, base: Bool) throws -> Layer {
    let data = try read(blob(id))
    guard hash(data) == id else { throw ImportError.invalidPack }
    let layer = try Layer(data, for: contract)
    guard layer.base == base else { throw ImportError.invalidPack }
    return layer
  }
  @discardableResult
  public func install(_ url: URL) throws -> String {
    let data = try read(url)
    let layer = try Layer(data, for: contract, installing: true)
    let id = hash(data)
    var next = try active()
    if layer.base {
      next.base = id
    } else {
      guard let base = next.base else { throw ImportError.needsBase }
      let original = try checked(base, base: true)
      guard layer.records.keys.allSatisfy({ original.records[$0] != nil }) else { throw ImportError.invalidPack }
      next.overlays.removeAll { $0 == id }
      guard next.overlays.count < 4 else { throw ImportError.invalidPack }
      next.overlays.insert(id, at: 0)
    }
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    try data.write(to: blob(id), options: .atomic)
    try save(next)
    return id
  }
  public func disable(_ id: String? = nil) throws {
    var next = try active()
    next.overlays.removeAll { id == nil || id == $0 }
    try save(next)
  }
  public func snapshot() throws -> Snapshot? {
    let state = try active()
    guard let base = state.base else { return nil }
    let foundation = try checked(base, base: true)
    guard let style = foundation.style else { throw ImportError.invalidPack }
    var models = foundation.models
    var records = foundation.records
    var sources = models.mapValues { _ in base }, warnings = [String]()
    for slot in records.keys { sources[slot] = base }
    for id in state.overlays.reversed() {
      do {
        let layer = try checked(id, base: false)
        for (slot, record) in layer.records where foundation.records[slot] != nil {
          records[slot] = record
          sources[slot] = id
        }
        for (slot, model) in layer.models {
          models[slot] = model
          sources[slot] = id
        }
      } catch { warnings.append("Skipped damaged replacement \(id.prefix(8)).") }
    }
    return Snapshot(style: style, models: models, sources: sources, warnings: warnings, pages: ModelPages(records))
  }
}
