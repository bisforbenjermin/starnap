import SwiftUI
import SkyOverlay

/// Scaffold only. P2b replaces this with the live AR sky view.
struct ContentView: View {
    var body: some View {
        SkyARView()
            .ignoresSafeArea()
    }
}
