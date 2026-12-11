import SwiftUI

/// Alt menüdeki sekmeler
enum Sekme: Hashable {
    case ozet, islemler, planla, profil
}

/// (+) formu hangi türle açılsın ("Gelir ekle" / "Gider ekle" kısayolları için)
enum IslemTuru: String, Identifiable {
    case gelir, gider
    var id: String { rawValue }
}

/// Giriş yapmış ve kurulumu bitirmiş kullanıcının gördüğü ana yapı:
/// seçili sekmenin ekranı + altta yüzen kapsül menü
struct AnaSekmeler: View {
    @State private var secili: Sekme = .ozet
    @State private var yeniIslem: IslemTuru? = nil   // dolu olunca (+) formu açılır
    @State private var planlaBolum: PlanlaBolum = .butceler

    var body: some View {
        Group {
            switch secili {
            case .ozet:
                OzetEkrani(
                    islemEkle: { tur in yeniIslem = tur },
                    sekmeAc: { sekme in
                        // Özet'teki "Hedefler" kısayolu ve hedef kartı Planla'nın Hedefler bölümünü açar
                        if sekme == .planla { planlaBolum = .hedefler }
                        secili = sekme
                    }
                )
            case .islemler:
                IslemlerEkrani()
            case .planla:
                PlanlaEkrani(bolum: $planlaBolum)
            case .profil:
                ProfilEkrani()
            }
        }
        // Menü ekranın altına yerleşir; kaydırılan içerik menünün arkasından geçer
        .safeAreaInset(edge: .bottom) {
            OzelAltMenu(secili: $secili) { yeniIslem = .gider }
                .padding(.bottom, 4)
        }
        .sheet(item: $yeniIslem) { tur in
            IslemFormu(tur: tur)
        }
    }
}

// MARK: - Yüzen kapsül alt menü

struct OzelAltMenu: View {
    @Binding var secili: Sekme
    let ekle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            sekmeDugmesi(.ozet, "Özet", "house")
            sekmeDugmesi(.islemler, "İşlemler", "list.bullet")

            // Ortadaki mürdüm (+) düğmesi
            Button(action: ekle) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Tema.anaUstu)
                    .frame(width: 54, height: 54)
                    .background(Tema.ana, in: Circle())
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("İşlem ekle")

            sekmeDugmesi(.planla, "Planla", "target")
            sekmeDugmesi(.profil, "Profil", "person")
        }
        .padding(.horizontal, 6)
        .frame(height: 68)
        .background(Tema.kart, in: Capsule())
        .overlay(Capsule().stroke(Tema.kenar, lineWidth: 1))
        .shadow(color: Tema.ana.opacity(0.14), radius: 15, y: 10)
        .padding(.horizontal, 16)
    }

    private func sekmeDugmesi(_ sekme: Sekme, _ baslik: String, _ ikon: String) -> some View {
        let aktif = secili == sekme
        return Button { secili = sekme } label: {
            VStack(spacing: 3) {
                Image(systemName: ikon)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(height: 22)
                Text(baslik)
                    .font(.system(size: 10, weight: .bold))
                // Seçili sekmenin altındaki küçük çizgi
                Capsule()
                    .fill(aktif ? Tema.ana : .clear)
                    .frame(width: 16, height: 3)
            }
            .foregroundStyle(aktif ? Tema.ana : Color(hex: "#7A6E8E"))
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(aktif ? .isSelected : [])
    }
}
