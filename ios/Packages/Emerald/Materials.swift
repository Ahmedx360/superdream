import Foundation
import Meadow
import MetalCore

/// Check a generation before publishing its controller. The immutable v1
/// scene format predates explicit style IDs. Its slot zero is the light bake.
enum Materials {
  private struct Binding: Decodable { let tex: Int, material: UInt32 }
  private struct Metadata: Decodable {
    let layout: MaterialLayout?
    let chunks: [Binding]
    let textures: Int?
  }
  private static let original = MaterialLayout(MeadowStyle.self)
  private static func read(_ file: URL, inherited: Int? = nil) throws -> Int {
    let bytes = try Data(contentsOf: file, options: .mappedIfSafe)
    let meta = try JSONDecoder().decode(Metadata.self, from: bytes)
    guard let count = inherited ?? meta.textures, !meta.chunks.isEmpty,
          meta.chunks.allSatisfy({ (0...14).contains($0.material) || (41...47).contains($0.material)
            || (60...83).contains($0.material) || (inherited != nil && ((48...49).contains($0.material)
              || (20...26).contains($0.material)
              || (31...34).contains($0.material) || (1130...1134).contains($0.material))) })
    else { throw CocoaError(.fileReadCorruptFile) }
    try (meta.layout ?? original).validate(for: MeadowStyle.self, textures: count, slots: meta.chunks.lazy.map(\.tex))
    if inherited == nil {
      let folder = file.deletingLastPathComponent()
      for i in 1..<count {
        let url = folder.appendingPathComponent("t\(i).png")
        let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
        guard info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? 0) > 0
        else { throw CocoaError(.fileReadCorruptFile) }
      }
    }
    return count
  }

  static func validate(_ directory: URL) throws {
    try MeadowStyle.validateLayout()
    let root = directory.appendingPathComponent("scene.json")
    let textures = try read(root)
    var failure: Error?
    guard let files = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isSymbolicLinkKey],
      errorHandler: { _, error in failure = error; return false }) else { throw CocoaError(.fileReadUnknown) }
    for case let url as URL in files {
      guard try url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
        throw CocoaError(.fileReadInvalidFileName)
      }
      if url.lastPathComponent == "scene.json" {
        if url != root { _ = try read(url) }
      } else if files.level > 1 && url.pathExtension == "json" {
        // A generation may itself be named "base". Root metadata does
        // not describe meshes using the town's texture slots.
        let folder = url.deletingLastPathComponent().lastPathComponent
        if folder == "regions" || folder == "far" || folder == "base" {
          _ = try read(url, inherited: textures)
        }
      }
    }
    if let failure { throw failure }
  }
}
