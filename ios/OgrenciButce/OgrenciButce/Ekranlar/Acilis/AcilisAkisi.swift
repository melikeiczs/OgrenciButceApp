import SwiftUI

// Giriş yapılmamışken görülen ekranlar arasında geçiş.
// Hatırlanan hesap varsa "Tekrar hoş geldin", yoksa Tanıtım ekranıyla başlar.
enum AcilisRota: Hashable {
    case giris
    case kayit
}

struct AcilisAkisi: View {
    @Environment(AppState.self) private var durum
    @State private var yol: [AcilisRota] = []

    var body: some View {
        NavigationStack(path: $yol) {
            Group {
                if let hesap = durum.hatirlananHesap {
                    TekrarHosgeldinEkrani(hesap: hesap) {
                        // "Başka bir hesapla giriş yap"
                        durum.hesabiUnut()
                        yol = [.giris]
                    }
                } else {
                    TanitimEkrani()
                }
            }
            .navigationDestination(for: AcilisRota.self) { rota in
                switch rota {
                case .giris: GirisEkrani()
                case .kayit: KayitEkrani()
                }
            }
        }
    }
}
