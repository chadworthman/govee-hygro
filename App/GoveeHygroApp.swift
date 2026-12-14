import SwiftUI

@main
struct GoveeHygroApp: App {
    var body: some Scene {
        WindowGroup {
            Text("Right-click the desktop → Edit Widgets → Hygro")
                .font(.system(.body, design: .monospaced))
                .padding(24)
        }
        .windowResizability(.contentSize)
    }
}
