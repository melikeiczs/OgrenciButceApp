import SwiftUI

@main
struct OgrenciButceApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            KokEkran()
                .environment(app)
                .environment(\.locale, Locale(identifier: "tr_TR"))
                .preferredColorScheme(.light)   // tasarım açık temaya göre
                .tint(Tema.ana)
        }
    }
}

/// Oturum ve kurulum durumuna göre hangi ekranın görüneceğine karar verir
struct KokEkran: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Group {
            if app.yukleniyor {
                ProgressView().temaZemin()
            } else if let kullanici = app.kullanici {
                if kullanici.kurulumTamamlandi {
                    AnaSekmeler()
                } else {
                    KurulumSihirbazi()
                }
            } else {
                KarsilamaAkisi()
            }
        }
        .animation(.easeInOut, value: app.kullanici?.kullaniciId)
        .task { await app.baslat() }
    }
}
