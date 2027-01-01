import Foundation

/// Only the title knows which forms belong to its roster. Reject unsupported
/// forms before counting candidates so they cannot veto a regular model.
nonisolated struct PersonalModelNames {
  private static let otherForms: Set<String> = [
    "mega", "megax", "megay", "gmax", "gigantamax", "alola", "alolan",
    "galar", "galarian", "hisui", "hisuian", "paldea", "paldean",
    "primal", "shadow", "fusion", "origin", "unique",
  ]
  private var aliases: [String: Set<String>] = [:]

  mutating func add(key: String, name: String, national: Int, form: String, shiny: Bool) {
    let number = String(national)
    var forms = [form]
    if form == "normal" && national != 386 || national == 201
      || form == "speed"
    {
      forms.append("")
    }
    if national == 386,
      let formIndex = ["normal", "attack", "defense", "speed"].firstIndex(of: form)
    {
      forms.append(String(formIndex))
      forms.append(form + "form")
    }
    for prefix in [number, name, number + name] {
      for form in forms {
        let value = Self.token(prefix + form + (shiny ? "shiny" : ""))
        aliases[value, default: []].insert(key)
      }
    }
  }

  private static func token(_ raw: String) -> String {
    let simple = raw.replacingOccurrences(of: "♀", with: "f").replacingOccurrences(
      of: "♂", with: "m"
    )
    .decomposedStringWithCompatibilityMapping.lowercased()
    .filter { $0.isASCII && ($0.isNumber || $0.isLetter) }
    return String(simple.drop(while: { $0 == "0" }))
  }

  func propose(_ path: String) -> [String] {
    let file = URL(fileURLWithPath: path)
    let stem = file.deletingPathExtension().lastPathComponent
    let folders = path.split(separator: "/").dropLast().map { Self.token(String($0)) }
    let groups = folders.map { $0.replacingOccurrences(of: "shiny", with: "") }
    guard Self.otherForms.isDisjoint(with: groups) else { return [] }
    if let group = groups.last, ["x", "y", "sx", "sy", "za", "sza"].contains(group) {
      return []
    }
    let shiny = folders.contains("shiny") || folders.contains("multishinyform")
    var name = Self.token(stem)
    if name.hasPrefix("shiny") { name = String(name.dropFirst(5)) + "shiny" }
    // A loose 386 defaults to the game's speed form. In a structured
    // collection the regular and shiny folders contain the normal form,
    // with speed supplied separately alongside attack and defense.
    if name == "386", folders.last == "regular" || folders.last == "shiny" {
      name += "normal"
    }
    if shiny && !name.hasSuffix("shiny") { name += "shiny" }
    return aliases[name]?.sorted() ?? []
  }
}
