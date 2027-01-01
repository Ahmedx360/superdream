import CartridgeUI
import SwiftUI

@main
struct ConsoleApp: App {
  var body: some Scene {
    WindowGroup {
      GameSurface().ignoresSafeArea().statusBarHidden()
    }
  }
}

private struct GameSurface: UIViewControllerRepresentable {
  func makeUIViewController(context: Context) -> UIViewController {
    ConsoleController(packages: installed, downloads: published)
  }
  func updateUIViewController(_ controller: UIViewController, context: Context) {}
}
