import SwiftUI
import Charts

// İstatistik (tasarımda P10): kategori dağılımı (halka grafik, sp_kategori_dagilimi)
// ve son 6 ayın gelir-gider çubukları (vw_aylik_ozet).
struct IstatistikEkrani: View {
    @Environment(AppState.self) private var durum

    @State private var yil = Format.buAy().yil
    @State private var ay = Format.buAy().ay
    @State private var tur = "gider"
    @State private var dagilim: [KategoriDagilimi] = []
    @State private var aylik: [AylikOzet] = []
    @State private var yuklendi = false
    @State private var hata: String?

    private var toplam: Double { dagilim.reduce(0) { $0 + $1.toplam } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SayfaBasligi("İstatistik")
                AyDegistirici(yil: $yil, ay: $ay)

                Picker("Tür", selection: $tur) {
                    Text("Gider").tag("gider")
                    Text("Gelir").tag("gelir")
                }
                .pickerStyle(.segmented)

                dagilimKarti
                aylikKart
                if let yorum { yorumSatiri(yorum.metin, azaldi: yorum.azaldi) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .background(Tema.zemin)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(yil)-\(ay)-\(tur)-\(durum.degisiklik)") { await yukle() }
        .hataUyarisi($hata)
    }

    // MARK: Halka grafik + açıklama

    private var dagilimKarti: some View {
        Group {
            if yuklendi && dagilim.isEmpty {
                BosDurum(baslik: "Bu ay \(tur == "gider" ? "gider" : "gelir") yok",
                         aciklama: "İşlem ekledikçe dağılım burada görünecek.")
            } else {
                HStack(spacing: 16) {
                    ZStack {
                        Chart(Array(dagilim.enumerated()), id: \.element.id) { sira, d in
                            SectorMark(angle: .value("Tutar", d.toplam),
                                       innerRadius: .ratio(0.66),
                                       angularInset: 1.5)
                                .foregroundStyle(renk(sira))
                                .cornerRadius(2)
                        }
                        .chartLegend(.hidden)
                        VStack(spacing: 0) {
                            Text("Toplam").font(.caption2).foregroundStyle(Tema.ikincil)
                            Text(Format.kisaPara(toplam))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .minimumScaleFactor(0.7)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 24)
                    }
                    .frame(width: 140, height: 140)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(dagilim.prefix(6).enumerated()), id: \.element.id) { sira, d in
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(renk(sira))
                                    .frame(width: 10, height: 10)
                                Text(d.kategoriAdi)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text("%\(Int(d.yuzde.rounded()))")
                                    .foregroundStyle(Tema.ikincil)
                                    .monospacedDigit()
                            }
                            .font(.footnote)
                        }
                    }
                }
            }
        }
        .kart()
    }

    private func renk(_ sira: Int) -> Color {
        Tema.grafikRenkleri[sira % Tema.grafikRenkleri.count]
    }

    // MARK: Son 6 ay

    private var aylikKart: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Son 6 ay").font(.subheadline.weight(.semibold))
                Spacer()
                lejant("Gelir", Color(hex: 0xCFA984))
                lejant("Gider", Tema.ana)
            }
            if aylik.isEmpty {
                Text("Henüz yeterli veri yok.")
                    .font(.footnote)
                    .foregroundStyle(Tema.ikincil)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                Chart(aylik) { a in
                    BarMark(x: .value("Ay", Format.kisaAy(a.ay)), y: .value("Tutar", a.toplamGelir))
                        .foregroundStyle(by: .value("Tür", "Gelir"))
                        .position(by: .value("Tür", "Gelir"))
                        .cornerRadius(3)
                    BarMark(x: .value("Ay", Format.kisaAy(a.ay)), y: .value("Tutar", a.toplamGider))
                        .foregroundStyle(by: .value("Tür", "Gider"))
                        .position(by: .value("Tür", "Gider"))
                        .cornerRadius(3)
                }
                .chartForegroundStyleScale(["Gelir": Color(hex: 0xCFA984), "Gider": Tema.ana])
                .chartLegend(.hidden)
                .chartYAxis {
                    AxisMarks(position: .leading) { deger in
                        AxisGridLine().foregroundStyle(Tema.ayirac)
                        AxisValueLabel {
                            if let v = deger.as(Double.self) {
                                Text(v >= 1000 ? "\(Int(v / 1000))b" : "\(Int(v))")
                            }
                        }
                    }
                }
                .frame(height: 160)
            }
        }
        .kart()
    }

    private func lejant(_ ad: String, _ renk: Color) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(renk).frame(width: 8, height: 8)
            Text(ad)
        }
        .font(.caption)
        .foregroundStyle(Tema.ikincil)
    }

    // MARK: Tek satırlık yorum: bu ayın gideri geçen aya göre

    private var yorum: (metin: String, azaldi: Bool)? {
        guard let bu = aylik.first(where: { $0.yil == yil && $0.ay == ay }) else { return nil }
        let oncekiAy = ay == 1 ? 12 : ay - 1
        let oncekiYil = ay == 1 ? yil - 1 : yil
        guard let onceki = aylik.first(where: { $0.yil == oncekiYil && $0.ay == oncekiAy }) else { return nil }
        let fark = bu.toplamGider - onceki.toplamGider
        if abs(fark) < 1 { return ("Geçen ayla aynı tutarda harcadın.", true) }
        return fark < 0
            ? ("Geçen aya göre **\(Format.kisaPara(-fark)) daha az** harcadın.", true)
            : ("Geçen aya göre **\(Format.kisaPara(fark)) daha fazla** harcadın.", false)
    }

    private func yorumSatiri(_ metin: String, azaldi: Bool) -> some View {
        HStack(spacing: 12) {
            SimgeKutusu(sembol: azaldi ? "arrow.down" : "arrow.up", boyut: 32)
            Text(.init(metin))
                .font(.subheadline)
                .foregroundStyle(Tema.yazi)
            Spacer(minLength: 0)
        }
        .kart(ic: 12)
    }

    // MARK: Veri

    private func yukle() async {
        do {
            dagilim = try await APIClient.shared.getir(
                "raporlar/kategori", sorgu: ["yil": "\(yil)", "ay": "\(ay)", "tur": tur])
            aylik = try await APIClient.shared.getir("raporlar/aylik", sorgu: ["adet": "6"])
        } catch {
            hata = error.localizedDescription
        }
        yuklendi = true
    }
}
