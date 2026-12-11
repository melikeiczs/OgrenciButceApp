import SwiftUI

/// Uygulamanın bütün renkleri, köşe ölçüleri ve düğme stilleri.
/// Tasarım: "C · Açık Lavanta". Bir rengi değiştirmek için sadece bu dosyayı düzenle.
enum Tema {
    // MARK: - Temel renkler
    static let zemin      = Color(hex: "#F6F2FB")   // ekran arka planı (açık lavanta)
    static let kart       = Color.white             // kartlar ve listeler
    static let kenar      = Color(hex: "#E6DEF2")   // kart kenarlıkları
    static let ana        = Color(hex: "#4A3275")   // mürdüm: düğmeler, vurgular, bakiye kartı
    static let anaUstu    = Color.white             // mürdüm zemin üstündeki yazı
    static let yazi       = Color(hex: "#2A2140")   // normal yazı
    static let yaziSoluk  = Color(hex: "#6B5F80")   // ikincil yazı
    static let lavanta    = Color(hex: "#E4DAF3")   // avatar, vurgu kutuları
    static let lavantaAcik = Color(hex: "#EDE5F8")  // simge zeminleri

    // MARK: - Durum renkleri
    static let gelir      = Color(hex: "#13804F")
    static let gelirZemin = Color(hex: "#DDF6EA")
    static let gider      = Color(hex: "#B4233F")
    static let giderZemin = Color(hex: "#FDE3E8")
    static let uyari      = Color(hex: "#A04A00")   // bütçe "yaklaştı"
    static let uyariZemin = Color(hex: "#FCEBD7")

    // MARK: - Mürdüm bakiye kartının üstündeki renkler
    static let kartUstuSoluk = Color(hex: "#DCD0F0")
    static let gelirAcik     = Color(hex: "#8EF0C4")
    static let giderAcik     = Color(hex: "#FFC2CE")

    // MARK: - Köşe yuvarlaklıkları
    enum Kose {
        static let kucuk: CGFloat = 12
        static let orta: CGFloat  = 18
        static let buyuk: CGFloat = 24
    }
}

// MARK: - "#RRGGBB" biçimindeki rengi Color'a çevirir
extension Color {
    init(hex: String) {
        let temiz = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let deger = UInt64(temiz, radix: 16) ?? 0x607D8B
        self.init(
            red:   Double((deger >> 16) & 0xFF) / 255,
            green: Double((deger >> 8) & 0xFF) / 255,
            blue:  Double(deger & 0xFF) / 255
        )
    }
}

// MARK: - Kısayol görünüm ayarları
extension View {
    /// Beyaz kart: iç boşluk + yuvarlak köşe + ince lavanta kenarlık
    func temaKart(bosluk: CGFloat = 16, kose: CGFloat = Tema.Kose.orta) -> some View {
        self
            .padding(bosluk)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: kose, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: kose, style: .continuous)
                    .stroke(Tema.kenar, lineWidth: 1)
            )
    }

    /// Ekranın tamamını lavanta zeminle kaplar
    func temaZemin() -> some View {
        self
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Tema.zemin.ignoresSafeArea())
    }
}

// MARK: - Düğme stilleri

/// Mürdüm ana düğme ("Devam", "Kaydet", "Kayıt ol")
struct AnaDugme: ButtonStyle {
    @Environment(\.isEnabled) private var aktif

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Tema.anaUstu)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Tema.ana, in: RoundedRectangle(cornerRadius: Tema.Kose.orta, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(aktif ? (configuration.isPressed ? 0.85 : 1) : 0.45)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Yazı görünümlü ikincil düğme ("Zaten hesabım var", "Atla")
struct IkinciDugme: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Tema.ana)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - Önizleme (Xcode'un sağ tarafındaki Canvas'ta görünür)
#Preview("Tema") {
    VStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 6) {
            Text("Toplam bakiye").font(.footnote).foregroundStyle(Tema.kartUstuSoluk)
            Text("6.842,50 ₺").font(.system(size: 38, weight: .bold))
        }
        .foregroundStyle(Tema.anaUstu)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(Tema.ana, in: RoundedRectangle(cornerRadius: Tema.Kose.buyuk, style: .continuous))

        Text("Beyaz kart örneği")
            .foregroundStyle(Tema.yazi)
            .frame(maxWidth: .infinity, alignment: .leading)
            .temaKart()

        Button("Devam") {}.buttonStyle(AnaDugme())
        Button("Zaten hesabım var") {}.buttonStyle(IkinciDugme())
    }
    .padding(22)
    .temaZemin()
}
