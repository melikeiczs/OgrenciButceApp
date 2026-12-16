import SwiftUI

@main
struct OgrenciButceApp: App {
    @State private var durum = AppState()

    init() {
        Tema.gezintiCubugunuAyarla()
    }

    var body: some Scene {
        WindowGroup {
            KokGorunum()
                .environment(durum)
                .tint(Tema.ana)
        }
    }
}
