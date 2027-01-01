import CryptoKit
import Foundation
import ImageIO
import simd

public enum ImportError: String, LocalizedError {
  case unsupported = "Choose a supported cartridge or a matching .prism pack."
  case invalidModel = "A model is incomplete, damaged or has the wrong skeleton."
  case invalidPack = "This pack is incomplete, damaged or incompatible."
  case needsBase = "Install the complete base pack before replacements."
  case snapshot = "Cannot restore this session. The original save is intact."
  case occupied = "Close the active cartridge first."
  public var errorDescription: String? { rawValue }
}

func hash(_ data: Data) -> String {
  SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

public struct Joint: Decodable {
  public let name: String, parent: Int, pivot: SIMD3<Float>
}

public struct Part: Decodable {
  public let vertex: Int, stride: Int, start: Int, count: Int, skin: Int, tex: Int
  let actor: Int, poses: Int, material: Int
}

public final class Model {
  public let parts: [Part], joints: [Joint], mesh: Data, images: [CGImage]
  public let fingerprint: String
  private struct Header: Decodable {
    let bytes: Int, textures: Int, chunks: [Part], rigs: [String: [Joint]]
  }

  // Check every offset before it reaches a graphics API.
  init(slot: Int, bind: String, entry: [String: Any]) throws {
    let bad = ImportError.invalidModel
    guard entry.count == 5, let json = entry["header"] as? Data, json.count <= 65536,
      let bytes = entry["mesh"] as? Data, bytes.count <= 8_388_608,
      let textures = entry["textures"] as? [Data], (1...4).contains(textures.count),
      let digest = entry["hash"] as? String,
      let header = try? JSONDecoder().decode(Header.self, from: json),
      header.bytes == bytes.count, header.textures == textures.count + 1,
      header.chunks.count == textures.count, header.rigs.count == 1,
      let rig = header.rigs[String(slot)], (4...128).contains(rig.count)
    else { throw bad }
    let signature = try rig.enumerated().map { i, joint -> String in
      let p = joint.pivot
      guard joint.parent >= -1, joint.parent < i, simd_length(p) < 20,
        joint.name.range(of: "^[A-Za-z0-9_]+$", options: .regularExpression) != nil
      else { throw bad }
      let xyz = [p.x, p.y, p.z].map { String(Int(($0 * 1000).rounded())) }.joined(separator: ",")
      return "\(joint.name)/\(joint.parent)/\(xyz)"
    }.joined(separator: "\n")
    guard hash(Data(signature.utf8)) == bind,
      hash(Data(([json, bytes] + textures).map(hash).joined().utf8)) == digest
    else { throw bad }

    var cursor = 0, used = Set<UInt8>()
    for (index, part) in header.chunks.enumerated() {
      guard part.actor == slot, part.poses == 1, part.material == 8,
        part.tex == index + 1, part.vertex == cursor, part.stride.isMultiple(of: 20),
        (60...bytes.count).contains(part.stride), part.start == cursor + part.stride,
        (3...600_000).contains(part.count), part.count.isMultiple(of: 3),
        part.skin == part.start + 4 * part.count
      else { throw bad }
      let n = part.stride / 20
      cursor = part.skin + n * 8
      guard cursor <= bytes.count else { throw bad }
      try bytes.withUnsafeBytes { (buf: UnsafeRawBufferPointer) in
        for i in 0..<part.count {
          let vertex = buf.loadUnaligned(fromByteOffset: part.start + 4 * i, as: UInt32.self)
          guard vertex < n else { throw bad }
        }
        for i in 0..<n {
          var sum = 0
          for k in 0..<4 {
            let pos = part.skin + i * 8 + k
            guard buf[pos] < rig.count else { throw bad }
            let weight = buf[pos + 4]
            if weight > 0 { used.insert(buf[pos]) }
            sum += Int(weight)
          }
          guard (254...256).contains(sum) else { throw bad }
        }
      }
    }
    guard cursor == bytes.count, used.count >= 6 else { throw bad }
    images = try textures.map { data in
      guard data.count <= 8_388_608, let src = CGImageSourceCreateWithData(data as CFData, nil),
        CGImageSourceGetType(src) as String? == "public.png", CGImageSourceGetCount(src) == 1,
        let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any],
        let w = props[kCGImagePropertyPixelWidth as String] as? Int,
        let h = props[kCGImagePropertyPixelHeight as String] as? Int,
        (8...2048).contains(w), (8...2048).contains(h),
        let image = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary),
        CGImageSourceGetStatusAtIndex(src, 0) == .statusComplete else { throw bad }
      return image
    }
    parts = header.chunks
    mesh = bytes
    joints = rig
    fingerprint = digest
  }
}
