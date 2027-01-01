// Standalone macOS tool. Validate the same assembled data as the game before
// committing a local personal overlay. This is never linked into the app.
import Foundation

@main enum CheckModels {
  static func main() {
    do {
      try ArtworkCheck.validate(URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true))
    } catch {
      FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
      exit(1)
    }
  }
}
