import Foundation

#if canImport(CartridgeUI)
  import CartridgeUI
#endif

/// A phone export contains only the chosen assets. Reconstruct the common
/// catalog and any shared opening scene on the destination, after resolving
/// installed layers in order. Removing a lower layer runs this same code.
nonisolated enum PersonalLayers {
  typealias Row = [String: Any]
  private typealias Table = [String: Row]
  private typealias Failure = PersonalGLB.Failure
  private static let fm = FileManager.default
  private static let mismatch = Failure(
    "The saved model doesn’t match this roster. Prepare it again.")
  private static let catalogPath = "dex/manifest.json"

  private static func read(_ url: URL, limit: Int = 65536) throws -> Row {
    let data = try PersonalRescue.read(url, limit: limit)
    guard let row = try JSONSerialization.jsonObject(with: data) as? Row else { throw mismatch }
    return row
  }

  static func save(_ row: Row, at url: URL) throws {
    let bytes = try JSONSerialization.data(
      withJSONObject: row, options: [.sortedKeys, .withoutEscapingSlashes])
    try bytes.write(to: url, options: .withoutOverwriting)
  }

  private static func actorFiles(_ meta: URL) throws -> [String] {
    guard let count = try read(meta)["textures"] as? Int, (1...64).contains(count) else {
      throw mismatch
    }
    return ["scene.json", "scene.bin", "manifest.json", "face.png"]
      + (1..<count).map { "t\($0).png" }
  }

  private static func copy(_ from: URL, _ to: URL, unpack: Bool = false) throws {
    try Task.checkCancellation()
    let info = try from.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
    guard info.isRegularFile == true, info.isSymbolicLink != true else { throw mismatch }
    if unpack, from.pathExtension == "bin",
      let compact = try CompactAsset(PersonalRescue.read(from, limit: 8 << 20), limit: 8 << 20)
    {
      try compact.expanded().write(to: to, options: .withoutOverwriting)
    } else {
      try fm.copyItem(at: from, to: to)
    }
  }

  /// The console signs no content and never exports an existing private
  /// generation. A selection is a closed list of files from the cache.
  static func archive(_ models: [String: URL], to folder: URL) throws {
    guard !models.isEmpty else { throw Failure("Choose a model to install.") }
    try fm.createDirectory(at: folder, withIntermediateDirectories: false)
    var done = false
    defer { if !done { try? fm.removeItem(at: folder) } }
    let dex = folder.appendingPathComponent("dex")
    try fm.createDirectory(at: dex, withIntermediateDirectories: false)
    for (key, dir) in models {
      guard !key.isEmpty, key.utf8.count < 48,
        key.allSatisfy({
          $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-")
        })
      else { throw mismatch }
      let target = dex.appendingPathComponent(key)
      try fm.createDirectory(at: target, withIntermediateDirectories: false)
      let row = try read(dir.appendingPathComponent("selection.json"))
      guard row["key"] as? String == key else { throw mismatch }
      let paths = try actorFiles(dir.appendingPathComponent("scene.json")) + ["selection.json"]
      for name in paths {
        try copy(dir.appendingPathComponent(name), target.appendingPathComponent(name))
      }
    }
    done = true
  }

  static func prepare(_ view: ArtworkFiles, into folder: URL) throws -> Set<String> {
    let sources = view.sources
    let picks = sources.keys.filter { $0.hasPrefix("dex/") && $0.hasSuffix("/selection.json") }
    guard !picks.isEmpty else { return [] }
    guard picks.count <= 1024, let catalogURL = sources[catalogPath] else { throw mismatch }
    var catalog = try read(catalogURL, limit: 1 << 20)
    guard var packs = catalog["packs"] as? Table, packs.count <= 1024 else { throw mismatch }
    let previous = packs
    let templates = catalog["templates"] as? Table ?? [:]
    // Index these once. A large selection should not rescan the entire
    // installed tree for each character.
    let indexed = Dictionary(grouping: sources.keys.filter { $0.hasPrefix("dex/") }) {
      $0[..<($0.lastIndex(of: "/") ?? $0.endIndex)]
    }
    var consumed = Set(picks)
    var linked = [String: URL]()
    let dex = folder.appendingPathComponent("dex")
    try fm.createDirectory(at: dex, withIntermediateDirectories: false)
    // A later, complete prepared pack can cover an earlier phone selection.
    // Only the winning manifest may provide its character's catalog record.
    var changed = false
    for pick in picks.sorted() {
      try Task.checkCancellation()
      let components = pick.split(separator: "/")
      guard components.count == 3, let choice = sources[pick] else { throw mismatch }
      let key = String(components[1])
      let prefix = "dex/" + key + "/"
      guard let origin = sources[prefix + "manifest.json"]?.deletingLastPathComponent(),
        let scene = sources[prefix + "scene.json"]
      else { throw mismatch }
      let files = try actorFiles(scene)
      for path in indexed[prefix.dropLast()] ?? []
      where path.hasPrefix(prefix + "t") && path.hasSuffix(".png") {
        let name = String(path.dropFirst(prefix.count))
        if !files.contains(name), let slot = Int(name.dropFirst().dropLast(4)),
          (1...63).contains(slot)
        {
          consumed.insert(path)
        }
      }
      guard origin == choice.deletingLastPathComponent() else { continue }
      guard let original = previous[key] else { throw mismatch }
      let row = try read(choice)
      let identity = ["key", "species", "national", "form", "shiny", "actor", "heightDm"]
      for field in identity {
        guard let expected = original[field] as? NSObject, let actual = row[field],
          expected.isEqual(actual)
        else {
          throw mismatch
        }
      }
      for file in files where sources[prefix + file] == nil { throw mismatch }
      packs[key] = row
      changed = true
      if let number = Int(key), PersonalRescue.ids.contains(number) {
        let dir = dex.appendingPathComponent(key)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false)
        for file in files {
          guard let url = sources[prefix + file] else { throw mismatch }
          try copy(url, dir.appendingPathComponent(file), unpack: true)
        }
        linked[key] = dir
      }
    }
    guard changed else {
      try fm.removeItem(at: dex)
      return consumed
    }

    var needed = Table()
    for (key, row) in packs {
      guard let id = row["species"] as? Int, (1...411).contains(id) else { throw mismatch }
      let name = String(id)
      let source = "appearance-v4/" + name
      guard name != key, row["source"] as? String == source,
        packs[name]?["source"] as? String != source,
        needed[name] == nil
      else { continue }
      if let template = templates[name] {
        needed[name] = template
      } else {
        guard let standard = previous[name], standard["source"] as? String == source else {
          throw mismatch
        }
        needed[name] = standard
        let original = view.base.appendingPathComponent("dex/" + name)
        let template = dex.appendingPathComponent(name + "-template")
        try fm.createDirectory(at: template, withIntermediateDirectories: false)
        for file in try actorFiles(original.appendingPathComponent("scene.json")) {
          try copy(original.appendingPathComponent(file), template.appendingPathComponent(file))
        }
      }
    }
    for key in templates.keys where needed[key] == nil {
      let prefix = "dex/" + key + "-template"
      consumed.formUnion(indexed[prefix[...]] ?? [])
    }
    catalog["packs"] = packs
    catalog["templates"] = needed.isEmpty ? nil : needed
    try save(catalog, at: dex.appendingPathComponent("manifest.json"))
    if !linked.isEmpty {
      guard let scene = sources["rescue/scene.json"], let geometry = sources["rescue/scene.bin"]
      else {
        throw mismatch
      }
      let input = folder.appendingPathComponent("source")
      let source = input.appendingPathComponent("rescue")
      try fm.createDirectory(at: source, withIntermediateDirectories: true)
      try copy(scene, source.appendingPathComponent("scene.json"))
      try copy(geometry, source.appendingPathComponent("scene.bin"))
      try PersonalRescue.link(models: linked, root: input, to: folder)
      try fm.removeItem(at: input)
      for actor in linked.values { try fm.removeItem(at: actor) }
    }
    return consumed
  }
}
