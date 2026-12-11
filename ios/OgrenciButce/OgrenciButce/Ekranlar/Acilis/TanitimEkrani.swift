import SwiftUI

/// Oturum yokken görünen akış: Tanıtım → Kayıt / Giriş
enum KarsilamaHedef: Hashable {
    case kayit, giris
}

struct KarsilamaAkisi: View {
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationStack {
            Group {
                if app.tanitimGoruldu {
                    GirisEkrani(geriVar: false)   // tanıtımı görmüş kullanıcı doğrudan girişe gelir
                } else {
                    TanitimEkrani()
                }
            }
            .navigationDestination(for: KarsilamaHedef.self) { hedef in
                switch hedef {
                case .kayit: KayitEkrani()
                case .giris: GirisEkrani()
                }
            }
        }
    }
}

struct TanitimEkrani: View {
    @Environment(AppState.self) private var app
    @State private var sayfa = 0

    private let sayfalar: [(baslik: String, aciklama: String)] = [
        ("Paranı takip et",
         "Burs, KYK, harçlık ya da maaş… Gelen ve giden her kuruşu tek yerde gör, ay sonunu sürprizsiz geçir."),
        ("Bütçe koy, sınırı aşma",
         "Her kategoriye aylık bir sınır belirle. Yaklaşınca ve aşınca uygulama seni uyarsın."),
        ("Hedefine biriktir",
         "Laptop, tatil ya da acil durum fonu… Hedefini koy, her ay biraz ekle, ilerlemeni izle."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Logo()
                Spacer()
                Button("Atla") { app.tanitimGoruldu = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tema.ana)
                    .frame(height: 44)
            }

            TabView(selection: $sayfa) {
                ForEach(sayfalar.indices, id: \.self) { i in
                    TanitimSayfasi(no: i, baslik: sayfalar[i].baslik, aciklama: sayfalar[i].aciklama)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: 4) {
                if sayfa < sayfalar.count - 1 {
                    Button("Devam") {
                        withAnimation { sayfa += 1 }
                    }
                    .buttonStyle(AnaDugme())
                } else {
                    NavigationLink("Hesap oluştur", value: KarsilamaHedef.kayit)
                        .buttonStyle(AnaDugme())
                }
                NavigationLink("Zaten hesabım var", value: KarsilamaHedef.giris)
                    .buttonStyle(IkinciDugme())
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 8)
        .temaZemin()
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Bir tanıtım sayfası: çizim + noktalar + başlık + açıklama
struct TanitimSayfasi: View {
    let no: Int
    let baslik: String
    let aciklama: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            sahne
                .frame(maxWidth: .infinity)
                .frame(height: 380)
            SayfaNoktalari(aktif: no, toplam: 3)
                .padding(.top, 8)
            Text(baslik)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Tema.yazi)
            Text(aciklama)
                .font(.body)
                .foregroundStyle(Tema.yaziSoluk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var sahne: some View {
        switch no {
        case 0: TakipSahnesi()
        case 1: ButceSahnesi()
        default: HedefSahnesi()
        }
    }
}

struct SayfaNoktalari: View {
    let aktif: Int
    let toplam: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<toplam, id: \.self) { i in
                Capsule()
                    .fill(i == aktif ? Tema.ana : Color(hex: "#D4C7E8"))
                    .frame(width: i == aktif ? 22 : 8, height: 8)
            }
        }
    }
}

// MARK: - Tanıtım çizimleri

/// Küçük beyaz bilgi kartı ("+4.000 KYK" gibi)
struct MiniKart: View {
    let ikon: String
    let metin: String
    let metinRengi: Color
    let ikonRengi: Color
    let ikonZemini: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: ikon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(ikonRengi)
                .frame(width: 28, height: 28)
                .background(ikonZemini, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(metin)
                .font(.footnote.bold())
                .foregroundStyle(metinRengi)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
        .shadow(color: Tema.ana.opacity(0.12), radius: 15, y: 10)
    }
}

/// Basit etiket ("Ulaşımda sınırı aştın" gibi)
struct Etiket: View {
    let metin: String
    let renk: Color
    let zemin: Color

    var body: some View {
        Text(metin)
            .font(.footnote.bold())
            .foregroundStyle(renk)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(zemin, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: Tema.ana.opacity(0.10), radius: 12, y: 8)
    }
}

struct TakipSahnesi: View {
    var body: some View {
        ZStack {
            Circle().fill(Tema.lavanta).frame(width: 280, height: 280)

            VStack(alignment: .leading, spacing: 6) {
                Text("Toplam bakiye")
                    .font(.caption)
                    .foregroundStyle(Tema.kartUstuSoluk)
                Text("6.842,50 ₺")
                    .font(.system(size: 30, weight: .bold))
                HStack(spacing: 16) {
                    Text("+9.200").foregroundStyle(Tema.gelirAcik)
                    Text("−6.195").foregroundStyle(Tema.giderAcik)
                }
                .font(.footnote.bold())
            }
            .foregroundStyle(Tema.anaUstu)
            .padding(18)
            .frame(width: 240, alignment: .leading)
            .background(Tema.ana, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Tema.ana.opacity(0.28), radius: 17, y: 14)

            MiniKart(ikon: "building.columns.fill", metin: "+4.000 KYK",
                     metinRengi: Tema.gelir, ikonRengi: Tema.gelir, ikonZemini: Tema.gelirZemin)
                .offset(x: 70, y: -125)
            MiniKart(ikon: "fork.knife", metin: "−140 Kantin",
                     metinRengi: Tema.gider, ikonRengi: Color(hex: "#B85C0E"), ikonZemini: Color(hex: "#FCE9D9"))
                .offset(x: -85, y: 110)
            MiniKart(ikon: "bus.fill", metin: "−250 Akbil",
                     metinRengi: Tema.gider, ikonRengi: Color(hex: "#1F5AB5"), ikonZemini: Color(hex: "#E4ECFB"))
                .offset(x: 80, y: 150)
        }
    }
}

struct ButceSahnesi: View {
    var body: some View {
        ZStack {
            Circle().fill(Tema.lavanta).frame(width: 280, height: 280)

            VStack(alignment: .leading, spacing: 14) {
                Text("Aralık bütçen").font(.subheadline.bold())
                cubuk("Yemek", oran: 0.86, renk: Color(hex: "#E07A1F"), yazi: "%86", yaziRengi: Tema.uyari)
                cubuk("Ulaşım", oran: 1.0, renk: Tema.gider, yazi: "%118", yaziRengi: Tema.gider)
                cubuk("Market", oran: 0.54, renk: Tema.ana, yazi: "%54", yaziRengi: Tema.yaziSoluk)
            }
            .foregroundStyle(Tema.yazi)
            .padding(18)
            .frame(width: 270)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
            .shadow(color: Tema.ana.opacity(0.12), radius: 15, y: 10)

            Etiket(metin: "Ulaşımda sınırı aştın", renk: Tema.gider, zemin: Tema.giderZemin)
                .offset(x: 60, y: -120)
            Etiket(metin: "Yemekte sınıra yaklaştın", renk: Tema.uyari, zemin: Tema.uyariZemin)
                .offset(x: -50, y: 125)
        }
    }

    private func cubuk(_ ad: String, oran: CGFloat, renk: Color, yazi: String, yaziRengi: Color) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(ad).font(.footnote.weight(.semibold))
                Spacer()
                Text(yazi).font(.footnote.bold()).foregroundStyle(yaziRengi)
            }
            ZStack(alignment: .leading) {
                Capsule().fill(Tema.lavantaAcik)
                Capsule().fill(renk).frame(width: 234 * oran)
            }
            .frame(height: 8)
        }
    }
}

struct HedefSahnesi: View {
    var body: some View {
        ZStack {
            Circle().fill(Tema.lavanta).frame(width: 280, height: 280)

            VStack(spacing: 10) {
                ZStack {
                    Circle().stroke(Tema.lavantaAcik, lineWidth: 12)
                    Circle()
                        .trim(from: 0, to: 0.4)
                        .stroke(Tema.ana, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("%40").font(.title2.bold())
                }
                .frame(width: 120, height: 120)
                Label("Yeni laptop", systemImage: "laptopcomputer")
                    .font(.headline)
                Text("10.000 / 25.000 ₺")
                    .font(.footnote)
                    .foregroundStyle(Tema.yaziSoluk)
            }
            .foregroundStyle(Tema.yazi)
            .padding(20)
            .frame(width: 240)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
            .shadow(color: Tema.ana.opacity(0.12), radius: 15, y: 10)

            Etiket(metin: "+1.500 ₺ eklendi", renk: Tema.gelir, zemin: Tema.gelirZemin)
                .offset(x: 85, y: 150)
        }
    }
}

#Preview {
    KarsilamaAkisi()
        .environment(AppState())
}
