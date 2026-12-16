import SwiftUI

// Hangi ana ekranın gösterileceğine AppState karar verir.
struct KokGorunum: View {
    @Environment(AppState.self) private var durum

    var body: some View {
        Group {
            switch durum.ekran {
            case .yukleniyor:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Tema.zemin)
            case .acilis:
                AcilisAkisi()
            case .kurulum:
                KurulumEkrani()
            case .uygulama:
                AnaSekmeler()
            }
        }
        .task { await durum.baslat() }
    }
}
