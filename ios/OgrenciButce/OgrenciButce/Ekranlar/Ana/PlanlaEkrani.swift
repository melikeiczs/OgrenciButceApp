import SwiftUI

/// Planla sekmesinin iki bölümü
enum PlanlaBolum: Hashable {
    case butceler, hedefler
}

/// Planla sekmesi: üstte Bütçeler / Hedefler seçici.
/// Bütçeler: bu ayın kategori limitleri (vw_butce_durumu view'undan).
/// Hedefler: birikim hedefleri ve "Para ekle" (sp_hedefe_para_ekle prosedürü).
struct PlanlaEkrani: View {
    @Environment(AppState.self) private var app
    @Binding var bolum: PlanlaBolum

    private let donem = Donem.simdi      // bütçeler her zaman bu ay için
    @State private var butceler: [Butce] = []
    @State private var hedefler: [Hedef] = []
    @State private var yuklendi = false
    @State private var hata: String?

    // Açılacak formlar
    @State private var yeniButce = false
    @State private var duzenlenenButce: Butce?
    @State private var yeniHedef = false
    @State private var paraEklenecek: Hedef?
    @State private var silinecekHedef: Hedef?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ustBolum

                if let hata {
                    HataKutusu(mesaj: hata)
                }

                if !yuklendi && hata == nil {
                    ProgressView().padding(.top, 40)
                } else if bolum == .butceler {
                    butceBolumu
                } else {
                    hedefBolumu
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .temaZemin()
        .refreshable { await yukle() }
        .task(id: app.veriSurumu) { await yukle() }
        .sheet(isPresented: $yeniButce) {
            ButceFormu(donem: donem, mevcutKategoriler: Set(butceler.map(\.kategoriId)))
        }
        .sheet(item: $duzenlenenButce) { butce in
            ButceFormu(donem: donem, duzenlenen: butce)
        }
        .sheet(isPresented: $yeniHedef) {
            HedefFormu()
        }
        .sheet(item: $paraEklenecek) { hedef in
            ParaEkleFormu(hedef: hedef)
        }
        .confirmationDialog(
            "Bu hedef silinsin mi?",
            isPresented: Binding(get: { silinecekHedef != nil }, set: { if !$0 { silinecekHedef = nil } }),
            titleVisibility: .visible,
            presenting: silinecekHedef
        ) { hedef in
            Button("Sil", role: .destructive) { Task { await hedefSil(hedef) } }
            Button("Vazgeç", role: .cancel) {}
        } message: { hedef in
            Text("\"\(hedef.ad)\" silinecek. Daha önce ayırdığın paralar işlemlerinde kalır.")
        }
    }

    // MARK: - Başlık, ekle düğmesi, bölüm seçici

    private var ustBolum: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Planla")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                Spacer()
                Button {
                    if bolum == .butceler { yeniButce = true } else { yeniHedef = true }
                } label: {
                    Label(bolum == .butceler ? "Bütçe" : "Hedef", systemImage: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Tema.anaUstu)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(Tema.ana, in: Capsule())
                }
                .accessibilityLabel(bolum == .butceler ? "Bütçe ekle" : "Hedef ekle")
            }

            HStack(spacing: 4) {
                bolumDugmesi(.butceler, "Bütçeler")
                bolumDugmesi(.hedefler, "Hedefler")
            }
            .padding(4)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
        }
    }

    private func bolumDugmesi(_ deger: PlanlaBolum, _ ad: String) -> some View {
        let secili = bolum == deger
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { bolum = deger }
        } label: {
            Text(ad)
                .font(.system(size: 14, weight: secili ? .bold : .semibold))
                .foregroundStyle(secili ? Tema.anaUstu : Tema.yaziSoluk)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(secili ? Tema.ana : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(secili ? .isSelected : [])
    }

    // MARK: - BÜTÇELER

    @ViewBuilder
    private var butceBolumu: some View {
        if butceler.isEmpty {
            bosKart(
                ikon: "chart.bar",
                baslik: "Bu ay için bütçe yok",
                metin: "Yemek, ulaşım gibi kategorilere aylık sınır koy; yaklaşınca ve aşınca burada görürsün.",
                dugme: "Bütçe ekle"
            ) { yeniButce = true }
        } else {
            butceOzetKarti
            ForEach(butceler) { butce in
                Button { duzenlenenButce = butce } label: {
                    ButceKarti(butce: butce)
                }
                .buttonStyle(.plain)
            }
            Text("Limiti değiştirmek ya da silmek için karta dokun")
                .font(.caption)
                .foregroundStyle(Tema.yaziSoluk)
                .padding(.top, 2)
        }
    }

    private var butceOzetKarti: some View {
        let limit = butceler.reduce(0) { $0 + $1.limitTutar }
        let harcanan = butceler.reduce(0) { $0 + $1.harcanan }
        let oran = limit > 0 ? min(harcanan / limit, 1) : 0
        let ayAdi = Fmt.ayYil(donem.yil, donem.ay).components(separatedBy: " ").first ?? ""

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(ayAdi) bütçesi")
                    .font(.footnote)
                    .foregroundStyle(Tema.kartUstuSoluk)
                Spacer()
                Text("\(kalanGun) gün kaldı")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.14), in: Capsule())
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.paraKisa(harcanan))
                    .font(.system(size: 30, weight: .bold))
                Text("/ \(Fmt.paraKisa(limit)) harcandı")
                    .font(.subheadline)
                    .foregroundStyle(Tema.kartUstuSoluk)
            }
            Capsule()
                .fill(.white.opacity(0.2))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule().fill(.white).frame(width: geo.size.width * oran)
                    }
                }
        }
        .foregroundStyle(Tema.anaUstu)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(Tema.ana, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// Ayın bitmesine kaç gün var (bugün dahil değil)
    private var kalanGun: Int {
        let takvim = Calendar.current
        let gunSayisi = takvim.range(of: .day, in: .month, for: .now)?.count ?? 30
        return gunSayisi - takvim.component(.day, from: .now)
    }

    // MARK: - HEDEFLER

    @ViewBuilder
    private var hedefBolumu: some View {
        if hedefler.isEmpty {
            bosKart(
                ikon: "target",
                baslik: "Henüz hedefin yok",
                metin: "Laptop, tatil ya da acil durum fonu… Bir hedef koy, her ay ne kadar ayırman gerektiğini hesaplayalım.",
                dugme: "Hedef ekle"
            ) { yeniHedef = true }
        } else {
            ForEach(hedefler) { hedef in
                HedefKarti(hedef: hedef) {
                    paraEklenecek = hedef
                }
                .contextMenu {
                    Button("Hedefi sil", systemImage: "trash", role: .destructive) {
                        silinecekHedef = hedef
                    }
                }
            }
            Text("Silmek için karta basılı tut")
                .font(.caption)
                .foregroundStyle(Tema.yaziSoluk)
                .padding(.top, 2)
        }
    }

    // MARK: - Boş durum kartı

    private func bosKart(ikon: String, baslik: String, metin: String, dugme: String,
                         eylem: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Image(systemName: ikon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Tema.ana)
                .frame(width: 52, height: 52)
                .background(Tema.lavantaAcik, in: Circle())
            Text(baslik)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tema.yazi)
            Text(metin)
                .font(.subheadline)
                .foregroundStyle(Tema.yaziSoluk)
                .multilineTextAlignment(.center)
            Button(dugme, action: eylem)
                .buttonStyle(AnaDugme())
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .temaKart(bosluk: 20, kose: 22)
        .padding(.top, 4)
    }

    // MARK: - API

    private func yukle() async {
        let api = app.api
        let sorgu = donem.sorgu
        do {
            async let b: [Butce] = api.get("/butceler", sorgu: sorgu)
            async let h: [Hedef] = api.get("/hedefler")
            (butceler, hedefler) = try await (b, h)
            hata = nil
        } catch {
            if !Task.isCancelled { hata = error.localizedDescription }
        }
        yuklendi = true
    }

    private func hedefSil(_ hedef: Hedef) async {
        do {
            try await app.api.sil("/hedefler/\(hedef.hedefId)")
            app.veriDegisti()
        } catch {
            hata = error.localizedDescription
        }
    }
}

// MARK: - Tek bütçe kartı: simge, ad, durum etiketi, ilerleme çubuğu

struct ButceKarti: View {
    let butce: Butce

    private var durum: (metin: String, renk: Color, zemin: Color) {
        switch butce.durum {
        case .asildi:   return ("Aşıldı", Tema.gider, Tema.giderZemin)
        case .yaklasti: return ("Yaklaştı", Tema.uyari, Tema.uyariZemin)
        case .normal:   return ("Yolunda", Tema.ana, Tema.lavantaAcik)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                KategoriIkon(ikon: butce.ikon, renk: butce.renk, boyut: 34)
                Text(butce.kategoriAdi)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                Spacer()
                Text(durum.metin)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(durum.renk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(durum.zemin, in: Capsule())
            }

            Capsule()
                .fill(Color(hex: "#EFE9F7"))
                .frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule()
                            .fill(durum.renk)
                            .frame(width: geo.size.width * min(butce.yuzde / 100, 1))
                    }
                }

            HStack {
                HStack(spacing: 0) {
                    Text(Fmt.paraKisa(butce.harcanan)).bold().foregroundStyle(Tema.yazi)
                    Text(" / \(Fmt.paraKisa(butce.limitTutar))")
                }
                Spacer()
                Text("%\(Int(butce.yuzde.rounded()))")
            }
            .font(.caption)
            .foregroundStyle(Tema.yaziSoluk)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Tema.kart, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

// MARK: - Tek hedef kartı: halka, ad, tutarlar, aylık öneri, "Para ekle"

struct HedefKarti: View {
    let hedef: Hedef
    let paraEkle: () -> Void

    private var oran: Double { min(max(hedef.yuzde / 100, 0), 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                // İlerleme halkası
                ZStack {
                    Circle().stroke(Tema.lavantaAcik, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: oran)
                        .stroke(hedef.tamamlandi ? Tema.gelir : Tema.ana,
                                style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("%\(Int(hedef.yuzde.rounded()))")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tema.yazi)
                }
                .frame(width: 62, height: 62)

                VStack(alignment: .leading, spacing: 3) {
                    Label(hedef.ad, systemImage: hedef.tamamlandi ? "checkmark.seal.fill" : "target")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tema.yazi)
                    HStack(spacing: 0) {
                        Text(Fmt.paraKisa(hedef.birikenTutar)).bold().foregroundStyle(Tema.yazi)
                        Text(" / \(Fmt.paraKisa(hedef.hedefTutar))").foregroundStyle(Tema.yaziSoluk)
                    }
                    .font(.subheadline)
                    if let t = hedef.hedefTarihi {
                        Text("Hedef tarih: \(Fmt.ayYil(Fmt.isoTarih(t)))")
                            .font(.caption)
                            .foregroundStyle(Tema.yaziSoluk)
                    }
                }
                Spacer(minLength: 0)
            }

            Text(oneri)
                .font(.footnote)
                .foregroundStyle(Tema.yazi)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Tema.zemin, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if !hedef.tamamlandi {
                Button(action: paraEkle) {
                    Label("Para ekle", systemImage: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Tema.ana)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Tema.lavantaAcik, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Tema.kart, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
    }

    /// "Zamanında ulaşmak için ayda ~3.670 ₺ ayırman gerekiyor."
    private var oneri: AttributedString {
        let kalan = hedef.hedefTutar - hedef.birikenTutar
        if hedef.tamamlandi {
            return AttributedString("Tebrikler, hedefine ulaştın!")
        }
        guard let t = hedef.hedefTarihi else {
            return kalinli("Hedefe ", Fmt.paraKisa(kalan), " kaldı. Tarih koymadın; düzenli küçük tutarlar ekleyerek ilerleyebilirsin.")
        }
        let tarih = Fmt.isoTarih(t)
        let ay = Calendar.current.dateComponents([.month], from: .now, to: tarih).month ?? 0
        if tarih < .now {
            return kalinli("Hedef tarihi geçti. Kalan tutar: ", Fmt.paraKisa(kalan), ".")
        }
        let aylik = kalan / Double(max(ay, 1))
        return kalinli("Zamanında ulaşmak için ayda ", "~" + Fmt.paraKisa(aylik), " ayırman gerekiyor.")
    }

    private func kalinli(_ once: String, _ kalin: String, _ sonra: String) -> AttributedString {
        var k = AttributedString(kalin)
        k.font = .footnote.bold()
        return AttributedString(once) + k + AttributedString(sonra)
    }
}

extension Fmt {
    /// Date -> "Haziran 2027"
    static func ayYil(_ tarih: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: tarih)
        return ayYil(c.year ?? 2026, c.month ?? 1)
    }
}
