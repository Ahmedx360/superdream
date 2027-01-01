import SwiftUI

@main
struct GroveDemo: App {
  var body: some Scene {
    WindowGroup { MeadowView().ignoresSafeArea().statusBarHidden() }
  }
}

private struct MeadowView: UIViewControllerRepresentable {
  func makeUIViewController(context: Context) -> GroveController { GroveController() }
  func updateUIViewController(_ controller: GroveController, context: Context) {}
}
