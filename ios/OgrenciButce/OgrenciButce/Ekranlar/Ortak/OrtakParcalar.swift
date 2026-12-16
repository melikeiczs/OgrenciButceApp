import SwiftUI

// Birden fazla ekranda kullanılan parçalar ve sayfa geçişleri.

// MARK: - Sayfa geçişleri (NavigationStack içinde)

enum Rota: Hashable {
    case islemler
    case islemDetay(Islem)
    case hesaplar
    case kategoriler
    case profil
    case gizlilik
}

extension View {
    // Her sekmenin NavigationStack'inde bir kez kullanılır
    func rotalar() -> some View {
        navigationDestination(for: Rota.self) { rota in
            switch rota {
            case .islemler: IslemlerEkrani()
            case .islemDetay(let islem): IslemDetayEkrani(islem: islem)
            case .hesaplar: HesaplarEkrani()
            case .kategoriler: KategorilerEkrani()
            case .profil: ProfilDuzenleEkrani()
            case .gizlilik: GizlilikEkrani()
            }
        }
    }

    // API'den gelen hatayı uyarı penceresiyle gösterir
    func hataUyarisi(_ hata: Binding<String?>) -> some View {
        alert("Bir sorun oluştu",
              isPresented: Binding(get: { hata.wrappedValue != nil },
                                   set: { if !$0 { hata.wrappedValue = nil } })) {
            Button("Tamam", role: .cancel) { }
        } message: {
            Text(hata.wrappedValue ?? "")
        }
    }
}

// MARK: - Sekme ekranlarının büyük başlığı (sağında isteğe bağlı düğme)
// iOS'un gezinti çubuğundaki büyük başlık yerine sayfanın içine yazılır.

struct SayfaBasligi<Sag: View>: View {
    let baslik: String
    @ViewBuilder var sag: Sag

    var body: some View {
        HStack(alignment: .center) {
            Text(baslik)
                .font(Tema.baslikFontu(34))
                .foregroundStyle(Tema.baslik)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            sag
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

extension SayfaBasligi where Sag == EmptyView {
    init(_ baslik: String) {
        self.baslik = baslik
        self.sag = EmptyView()
    }
}

// Sağ üstteki yuvarlak + düğmesi
struct EkleDugmesi: View {
    let etiket: String
    let eylem: () -> Void

    var body: some View {
        Button(action: eylem) {
            Image(systemName: "plus")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Tema.ana)
                .frame(width: 40, height: 40)
                .background(Tema.ikonZemin, in: Circle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(etiket)
    }
}

// MARK: - İşlem satırı

struct IslemSatiri: View {
    let islem: Islem

    var body: some View {
        HStack(spacing: 12) {
            SimgeKutusu(sembol: Format.sembol(islem.ikon))
            VStack(alignment: .leading, spacing: 2) {
                Text(islem.baslik)
                    .foregroundStyle(Tema.yazi)
                    .lineLimit(1)
                Text("\(islem.kategoriAdi) · \(islem.hesapAdi)")
                    .font(.footnote)
                    .foregroundStyle(Tema.ikincil)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(Format.isaretliPara(islem.tutar, gelir: islem.gelirMi))
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(islem.gelirMi ? Tema.ana : Tema.yazi)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ay değiştirici: ‹ Aralık 2026 ›

struct AyDegistirici: View {
    @Binding var yil: Int
    @Binding var ay: Int

    private var buAyMi: Bool {
        let simdi = Format.buAy()
        return yil == simdi.yil && ay == simdi.ay
    }

    var body: some View {
        HStack {
            Button { kaydir(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Önceki ay")

            Spacer()
            Text(Format.ayAdi(yil: yil, ay: ay))
                .font(.headline)
                .foregroundStyle(Tema.yazi)
            Spacer()

            Button { kaydir(1) } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .disabled(buAyMi)
            .accessibilityLabel("Sonraki ay")
        }
        .buttonStyle(.borderless)
        .fontWeight(.semibold)
    }

    private func kaydir(_ fark: Int) {
        var yeniAy = ay + fark
        var yeniYil = yil
        if yeniAy < 1 { yeniAy = 12; yeniYil -= 1 }
        if yeniAy > 12 { yeniAy = 1; yeniYil += 1 }
        yil = yeniYil
        ay = yeniAy
    }
}

// MARK: - Boş durum

struct BosDurum: View {
    let baslik: String
    let aciklama: String
    var sincap = false

    var body: some View {
        VStack(spacing: 12) {
            if sincap {
                Image("Sincap")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: "tray")
                    .font(.largeTitle)
                    .foregroundStyle(Tema.ucuncul)
            }
            Text(baslik)
                .font(.headline)
                .foregroundStyle(Tema.yazi)
            Text(aciklama)
                .font(.subheadline)
                .foregroundStyle(Tema.ikincil)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 16)
    }
}

// MARK: - Ayar satırı (Ben ekranı): kahve kare simge + başlık + değer

struct AyarSatiri: View {
    let sembol: String
    let baslik: String
    var deger: String? = nil
    var renk: Color = Tema.ana

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: sembol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(renk, in: RoundedRectangle(cornerRadius: 8))
            Text(baslik).foregroundStyle(Tema.yazi)
            Spacer()
            if let deger {
                Text(deger).foregroundStyle(Tema.ikincil).monospacedDigit()
            }
        }
    }
}
