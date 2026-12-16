import SwiftUI

// Tasarımdaki renkler ve yazı tipleri tek yerde.
// Bir rengi değiştirmek istersen sadece buradan değiştirmen yeterli.
enum Tema {
    // Renkler (tasarım tuvalindeki "Profesyonel sürüm" ile aynı)
    static let zemin = Color(hex: 0xF7F1EA)       // ekran arka planı
    static let kart = Color(hex: 0xFFFCF8)        // kartlar ve listeler
    static let ana = Color(hex: 0x6B3F24)         // düğmeler, vurgu
    static let baslik = Color(hex: 0x4E2C18)      // büyük başlıklar
    static let yazi = Color(hex: 0x2E1F15)        // normal yazı
    static let ikincil = Color(hex: 0x7A6555)     // açıklamalar
    static let ucuncul = Color(hex: 0x9C8878)     // pasif sekmeler
    static let ikonZemin = Color(hex: 0xEFE3D6)   // simge kutuları, çubuk zemini
    static let ayirac = Color(hex: 0xE6D6C6)      // ince çizgiler
    static let kontrolZemin = Color(hex: 0xEDE2D6) // seçici, arama kutusu
    static let tehlike = Color(hex: 0xA3362A)     // sil, aşıldı

    // Köşe yuvarlaklıkları: sadece iki değer
    static let kartKose: CGFloat = 16
    static let dugmeKose: CGFloat = 12

    // Başlıklar: tasarımdaki Fraunces yerine şimdilik iOS'un kendi serif yazı tipi (New York).
    // Fraunces'ı projeye eklediğimizde sadece bu satır değişecek.
    static func baslikFontu(_ boyut: CGFloat) -> Font {
        .system(size: boyut, weight: .semibold, design: .serif)
    }

    // İstatistik grafiği için koyudan açığa kahve tonları
    static let grafikRenkleri: [Color] = [
        Color(hex: 0x4E2C18), Color(hex: 0x7B4A2C), Color(hex: 0xA8774F),
        Color(hex: 0xCFA984), Color(hex: 0xE5D0BB), Color(hex: 0x8C6A55),
    ]

    // Üstteki gezinti çubuğu: büyük başlıklar serif ve koyu kahve.
    // Uygulama açılırken bir kez çağrılır (OgrenciButceApp).
    static func gezintiCubugunuAyarla() {
        let serif = UIFont.systemFont(ofSize: 34, weight: .semibold).fontDescriptor
            .withDesign(.serif) ?? UIFont.systemFont(ofSize: 34, weight: .semibold).fontDescriptor

        let gorunum = UINavigationBarAppearance()
        gorunum.configureWithTransparentBackground()
        gorunum.backgroundColor = UIColor(zemin)
        gorunum.largeTitleTextAttributes = [
            .font: UIFont(descriptor: serif, size: 34),
            .foregroundColor: UIColor(baslik),
        ]
        gorunum.titleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold),
            .foregroundColor: UIColor(yazi),
        ]
        UINavigationBar.appearance().standardAppearance = gorunum
        UINavigationBar.appearance().scrollEdgeAppearance = gorunum
        UINavigationBar.appearance().compactAppearance = gorunum
    }
}

// MARK: - Liste görünümü

extension View {
    // Listenin arka planı: krem zemin, iOS'un gri zemini yerine
    func temaListesi() -> some View {
        self
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .listSectionSpacing(16)
    }

    // Liste satırı: açık kart rengi, ince kahve ayırıcı
    func temaSatiri() -> some View {
        self
            .listRowBackground(Tema.kart)
            .listRowSeparatorTint(Tema.ayirac)
    }

    // Listede arka planı olmayan satır (seçici, ay değiştirici gibi)
    func seffafSatir() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
    }
}

extension Color {
    // Color(hex: 0x6B3F24)
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Ortak parçalar

// Ana düğme: koyu kahve zemin, beyaz yazı
struct AnaDugmeStili: ButtonStyle {
    var yukleniyor = false

    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            if yukleniyor {
                ProgressView().tint(.white)
            } else {
                configuration.label
            }
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(Tema.ana.opacity(configuration.isPressed ? 0.85 : 1),
                    in: RoundedRectangle(cornerRadius: Tema.dugmeKose))
    }
}

// Kart görünümü: açık zemin, 16 köşe
struct KartModifier: ViewModifier {
    var ic: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(ic)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: Tema.kartKose))
    }
}

extension View {
    func kart(ic: CGFloat = 16) -> some View { modifier(KartModifier(ic: ic)) }
}

// Kategori ya da hesap simgesi: açık kahve kutu içinde SF Symbol
struct SimgeKutusu: View {
    let sembol: String
    var boyut: CGFloat = 36

    var body: some View {
        Image(systemName: sembol)
            .font(.system(size: boyut * 0.5, weight: .medium))
            .foregroundStyle(Tema.ana)
            .frame(width: boyut, height: boyut)
            .background(Tema.ikonZemin, in: RoundedRectangle(cornerRadius: boyut * 0.28))
    }
}

// İnce ilerleme çubuğu (bütçe, hedef)
struct IlerlemeCubugu: View {
    let oran: Double        // 0...1
    var renk: Color = Tema.ana
    var yukseklik: CGFloat = 6

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Tema.ikonZemin)
                Capsule().fill(renk)
                    .frame(width: g.size.width * min(max(oran, 0), 1))
            }
        }
        .frame(height: yukseklik)
    }
}
