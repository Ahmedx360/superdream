import Foundation
import ImageIO

/// Extra appearances keep independent signatures for distinct authored binds.
/// All bytes of each variant are verified before activation. An open session
/// keeps an immutable file mapping and decodes the visible entries on demand.
public struct Variant {
  let primary: String, alternate: String?, traits: [String], required: Bool
  public init(_ primary: String, _ alternate: String?, _ traits: [String], required: Bool) {
    self.primary = primary
    self.alternate = alternate
    self.traits = traits
    self.required = required
  }
}

struct Record {
  let archive: Data, range: Range<Int>, slot: Int, bind: String, traits: [String]
  func decode() throws -> Model {
    let raw = archive.subdata(in: range)
    guard raw.starts(with: Data("bplist00".utf8)),
      let entry = try PropertyListSerialization.propertyList(from: raw, format: nil) as? [String: Any],
      entry["traits"] as? [String] == traits else { throw ImportError.invalidPack }
    return try Model(slot: slot, bind: bind, entry: entry)
  }
}

struct Archive {
  static let magic = Data("PRSM0004".utf8)
  private struct Directory: Decodable {
    struct Item: Decodable {
      let slot, length: Int
      let bind: String
    }
    let revision: String
    let base: Bool
    let style: FieldStyle?
    let groups: [Item]
  }
  let style: FieldStyle?
  let base: Bool
  var records = [Int: Record]()

  init(_ bytes: Data, contract: Contract) throws {
    let error = ImportError.invalidPack
    guard bytes.count >= 12, bytes.starts(with: Self.magic) else { throw error }
    let length = bytes.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 8, as: UInt32.self))) }
    var pos = 12 + length
    guard length <= 262144, pos < bytes.count,
      let index = try? JSONDecoder().decode(Directory.self, from: bytes.subdata(in: 12..<pos)),
      index.revision == contract.revision, !index.groups.isEmpty,
      index.groups.count <= contract.binds.count + contract.variants.count,
      index.base == (index.style != nil) else { throw error }
    base = index.base
    style = index.style
    if let style {
      guard style.colors.count == contract.fieldColors, style.colors.allSatisfy({ $0 <= 0xffffff }),
        (0.75...1.25).contains(style.scale) else { throw error }
    }
    for item in index.groups {
      let slot = item.slot
      guard records[slot] == nil, (1...33_554_432).contains(item.length),
            item.length <= bytes.count - pos else { throw error }
      let traits: [String]
      if let extra = contract.variants[slot] {
        guard item.bind == extra.primary || (!base && item.bind == extra.alternate) else { throw error }
        traits = extra.traits
      } else {
        guard contract.binds[slot] == item.bind, let known = contract.traits[slot] else { throw error }
        traits = known
      }
      let end = pos + item.length
      records[slot] = Record(archive: bytes, range: pos..<end, slot: slot, bind: item.bind, traits: traits)
      pos = end
    }
    guard pos == bytes.count else { throw error }
    if base {
      guard contract.binds.keys.allSatisfy({ records[$0] != nil }),
        contract.variants.allSatisfy({ !$0.value.required || records[$0.key] != nil }) else { throw error }
    }
  }
}

final class ModelPages {
  let records: [Int: Record]
  private let cache = NSCache<NSNumber, Model>()
  init(_ records: [Int: Record]) {
    self.records = records
    cache.countLimit = 8
    cache.totalCostLimit = 32 * 1024 * 1024
  }
  func value(_ slot: Int) -> Model? {
    let key = NSNumber(value: slot)
    if let current = cache.object(forKey: key) { return current }
    guard let record = records[slot], let model = try? record.decode() else { return nil }
    let cost = model.images.reduce(model.mesh.count) { $0 + $1.bytesPerRow * $1.height }
    cache.setObject(model, forKey: key, cost: cost)
    return model
  }
}
