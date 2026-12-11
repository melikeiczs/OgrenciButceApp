import SwiftUI

struct KurulumSihirbazi: View {
    @Environment(AppState.self) private var app

    @State private var adim = 0
    @State private var hata: String?
    @State private var gonderiliyor = false
    @State private var sonuc: KurulumYanit?

    // 1. adım
    @State private var gelir = ""
    // 2. adım
    @State private var nakit = ""
    @State private var bankaVar = true
    @State private var bankaAdi = ""
    @State private var bankaBakiye = ""
    // 3. adım
    @State private var kategoriler: [Kategori] = []
    @State private var secili: Set<Int> = []
    @State private var limitler: [Int: String] = [:]
    // 4. adım
    @State private var hedefAdi = ""
    @State private var hedefTutar = ""
    @State private var hedefTarihi = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now

    private let basliklar = [
        "Ayda yaklaşık ne kadar gelirin var?",
        "Şu an elinde ne kadar para var?",
        "En çok nereye harcıyorsun?",
        "Biriktirmek istediğin bir şey var mı?",
    ]
    private let aciklamalar = [
        "Burs, KYK, aile desteği, iş… Hepsinin toplamını yaz. Kesin olması gerekmiyor, sonra değiştirebilirsin.",
        "Cüzdanındaki nakit ve banka hesabındaki parayı yaz. Uygulama bakiyeni buradan başlatır.",
        "Seçtiğin kategorilere aylık bir sınır önereceğiz. Tutarları değiştirebilirsin.",
        "Bir hedef koy, her ay biraz ekleyerek ilerlemeni izle. İstersen boş bırakabilirsin.",
    ]
    /// Ekranda gösterilecek 8 kategori ve önerilen aylık sınırları
    private let onerilenler: [(ad: String, limit: String)] = [
        ("Yemek", "1200"), ("Market", "1200"), ("Ulaşım", "450"), ("Kira / Yurt", "2800"),
        ("Eğlence", "400"), ("Faturalar", "500"), ("Kitap / Kırtasiye", "300"), ("Abonelikler", "150"),
    ]

    var body: some View {
        if let sonuc {
            KurulumHazir(yanit: sonuc)
        } else {
            sihirbaz
        }
    }

    // MARK: - Sihirbaz iskeleti

    private var sihirbaz: some View {
        VStack(spacing: 0) {
            ustCubuk
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("ADIM \(adim + 1) / 4")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Tema.ana)
                    Text(basliklar[adim])
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Tema.yazi)
                        .padding(.top, 6)
                    Text(aciklamalar[adim])
                        .foregroundStyle(Tema.yaziSoluk)
                        .padding(.top, 8)

                    adimIcerigi
                        .padding(.top, 22)

                    if let hata {
                        HataKutusu(mesaj: hata).padding(.top, 14)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 22)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                ileri()
            } label: {
                if gonderiliyor {
                    ProgressView().tint(Tema.anaUstu)
                } else {
                    Text(adim == 3 ? "Kurulumu bitir" : "Devam")
                }
            }
            .buttonStyle(AnaDugme())
            .disabled(gonderiliyor)
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(Tema.zemin)
        }
        .temaZemin()
        .task { await kategorileriYukle() }
    }

    private var ustCubuk: some View {
        HStack(spacing: 12) {
            if adim > 0 {
                Button {
                    withAnimation { adim -= 1 }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tema.yazi)
                        .frame(width: 44, height: 44)
                        .background(Tema.kart, in: Circle())
                        .overlay(Circle().stroke(Tema.kenar, lineWidth: 1))
                }
                .accessibilityLabel("Önceki adım")
            } else {
                Color.clear.frame(width: 44, height: 44)
            }

            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule()
                        .fill(i <= adim ? Tema.ana : Color(hex: "#DDD2EC"))
                        .frame(height: 6)
                }
            }

            Button("Atla") {
                Task { await hepsiniAtla() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Tema.ana)
            .frame(height: 44)
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
    }

    @ViewBuilder private var adimIcerigi: some View {
        switch adim {
        case 0: gelirAdimi
        case 1: paraAdimi
        case 2: kategoriAdimi
        default: hedefAdimi
        }
    }

    // MARK: - 1. Gelir

    private var gelirAdimi: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Aylık toplam gelir")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Tema.yaziSoluk)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TextField("0", text: $gelir)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                Text("₺")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Tema.yaziSoluk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .temaKart(bosluk: 20, kose: 22)
    }

    // MARK: - 2. Eldeki para

    private var paraAdimi: some View {
        VStack(spacing: 10) {
            hesapSatiri(ikon: "banknote.fill", ikonRengi: Color(hex: "#8A5A12"),
                        zemin: Color(hex: "#F2EAD9"), tutar: $nakit) {
                Text("Nakit").font(.body.weight(.bold))
                Text("Cüzdanındaki para").font(.caption).foregroundStyle(Tema.yaziSoluk)
            }

            if bankaVar {
                hesapSatiri(ikon: "building.columns.fill", ikonRengi: Tema.gelir,
                            zemin: Tema.gelirZemin, tutar: $bankaBakiye) {
                    TextField("Banka adı", text: $bankaAdi)
                        .font(.body.weight(.bold))
                        .textInputAutocapitalization(.words)
                    Button("Kaldır") { bankaVar = false }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Tema.gider)
                }
            } else {
                Button {
                    bankaVar = true
                } label: {
                    Label("Banka hesabı ekle", systemImage: "plus")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Tema.ana)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color(hex: "#C9BBDF"), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                        )
                }
            }

            HStack {
                Text("Başlangıç bakiyen").font(.subheadline.weight(.semibold))
                Spacer()
                Text(Fmt.paraKisa(baslangicToplami)).font(.title3.bold())
            }
            .foregroundStyle(Tema.yazi)
            .padding(16)
            .background(Tema.lavanta, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.top, 8)
        }
    }

    private var baslangicToplami: Double {
        (Fmt.sayi(nakit) ?? 0) + (bankaVar ? (Fmt.sayi(bankaBakiye) ?? 0) : 0)
    }

    private func hesapSatiri<Baslik: View>(ikon: String, ikonRengi: Color, zemin: Color,
                                           tutar: Binding<String>,
                                           @ViewBuilder baslik: () -> Baslik) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ikon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ikonRengi)
                .frame(width: 42, height: 42)
                .background(zemin, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                baslik()
            }
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                TextField("0", text: tutar)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text("₺")
            }
            .font(.system(size: 17, weight: .bold))
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(Tema.zemin, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .foregroundStyle(Tema.yazi)
        .temaKart(bosluk: 14)
    }

    // MARK: - 3. Kategori bütçeleri

    private var gosterilenKategoriler: [Kategori] {
        onerilenler.compactMap { oneri in
            kategoriler.first { $0.ad == oneri.ad && $0.sistem }
        }
    }

    private var seciliKategoriler: [Kategori] {
        gosterilenKategoriler.filter { secili.contains($0.id) }
    }

    private var kategoriAdimi: some View {
        VStack(alignment: .leading, spacing: 0) {
            if kategoriler.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(gosterilenKategoriler) { k in
                        KategoriSecimKutusu(kategori: k, secili: secili.contains(k.id)) {
                            sec(k)
                        }
                    }
                }

                if !seciliKategoriler.isEmpty {
                    Text("Önerilen aylık sınırlar")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Tema.yazi)
                        .padding(.top, 18)
                        .padding(.bottom, 6)
                    VStack(spacing: 0) {
                        ForEach(seciliKategoriler) { k in
                            HStack {
                                Text(k.ad).font(.body.weight(.semibold))
                                Spacer()
                                HStack(spacing: 4) {
                                    TextField("0", text: limitBaglantisi(k.id))
                                        .keyboardType(.numberPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(width: 70)
                                    Text("₺")
                                }
                                .font(.body.bold())
                                .padding(.horizontal, 10)
                                .frame(height: 36)
                                .background(Tema.zemin, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .foregroundStyle(Tema.yazi)
                            .frame(height: 52)
                            if k.id != seciliKategoriler.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .temaKart(bosluk: 0)
                }
            }
        }
    }

    private func limitBaglantisi(_ id: Int) -> Binding<String> {
        Binding(
            get: { limitler[id] ?? "" },
            set: { limitler[id] = $0 }
        )
    }

    private func sec(_ k: Kategori) {
        if secili.contains(k.id) {
            secili.remove(k.id)
        } else {
            secili.insert(k.id)
            if limitler[k.id] == nil {
                limitler[k.id] = onerilenler.first { $0.ad == k.ad }?.limit ?? ""
            }
        }
    }

    // MARK: - 4. Hedef

    private var hedefAdimi: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    hedefOnerisi("Laptop", ikon: "laptopcomputer")
                    hedefOnerisi("Tatil", ikon: "airplane")
                    hedefOnerisi("Telefon", ikon: "iphone")
                }
                hedefOnerisi("Acil durum fonu", ikon: "shield.fill")
            }

            EtiketliAlan(etiket: "Hedefin adı", metin: $hedefAdi, yerTutucu: "Ör. Yeni laptop")
                .padding(.top, 18)

            HStack(alignment: .top, spacing: 12) {
                EtiketliAlan(etiket: "Tutar (₺)", metin: $hedefTutar,
                             yerTutucu: "25000", klavye: .decimalPad)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ne zamana?")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Tema.yazi)
                    DatePicker("", selection: $hedefTarihi, in: Date.now..., displayedComponents: .date)
                        .labelsHidden()
                        .frame(height: 52)
                }
            }
            .padding(.top, 12)

            if let aylik = aylikGereken {
                Text("Ayda **~\(Fmt.paraKisa(aylik))** ayırırsan \(Fmt.tarihKisa(hedefTarihi)) tarihinde hedefine ulaşırsın.")
                    .font(.subheadline)
                    .foregroundStyle(Tema.yazi)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Tema.lavanta, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.top, 16)
            }
        }
    }

    private func hedefOnerisi(_ ad: String, ikon: String) -> some View {
        let seciliMi = hedefAdi == ad
        return Button {
            hedefAdi = ad
        } label: {
            Label(ad, systemImage: ikon)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(height: 40)
                .foregroundStyle(seciliMi ? Tema.anaUstu : Tema.yazi)
                .background(seciliMi ? Tema.ana : Tema.kart, in: Capsule())
                .overlay(Capsule().stroke(seciliMi ? Tema.ana : Tema.kenar, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var aylikGereken: Double? {
        guard !hedefAdi.trimmingCharacters(in: .whitespaces).isEmpty,
              let tutar = Fmt.sayi(hedefTutar), tutar > 0 else { return nil }
        let ay = Calendar.current.dateComponents([.month], from: .now, to: hedefTarihi).month ?? 1
        return tutar / Double(max(1, ay))
    }

    // MARK: - İşlemler

    private func ileri() {
        hata = nil
        if adim < 3 {
            withAnimation { adim += 1 }
        } else {
            Task { await gonder() }
        }
    }

    private func kategorileriYukle() async {
        guard kategoriler.isEmpty else { return }
        do {
            kategoriler = try await app.api.get("/kategoriler", sorgu: ["tur": "gider"])
            // Öğrencilerin en sık seçtiği üç kategori hazır seçili gelsin
            for k in gosterilenKategoriler.prefix(3) {
                sec(k)
            }
        } catch {
            hata = error.localizedDescription
        }
    }

    private func gonder() async {
        var govde: [String: Any] = [:]
        if let g = Fmt.sayi(gelir) { govde["aylik_gelir"] = g }
        govde["nakit_bakiye"] = Fmt.sayi(nakit) ?? 0

        let banka = bankaAdi.trimmingCharacters(in: .whitespaces)
        if bankaVar, !banka.isEmpty {
            govde["banka_adi"] = banka
            govde["banka_bakiye"] = Fmt.sayi(bankaBakiye) ?? 0
        }

        let butceler: [[String: Any]] = seciliKategoriler.compactMap { k in
            guard let limit = Fmt.sayi(limitler[k.id] ?? ""), limit > 0 else { return nil }
            return ["kategori_id": k.id, "limit_tutar": limit]
        }
        if !butceler.isEmpty { govde["butceler"] = butceler }

        let hedef = hedefAdi.trimmingCharacters(in: .whitespaces)
        if !hedef.isEmpty, let tutar = Fmt.sayi(hedefTutar), tutar > 0 {
            govde["hedef"] = ["ad": hedef, "tutar": tutar, "tarih": Fmt.isoMetin(hedefTarihi)]
        }

        gonderiliyor = true
        do {
            let yanit = try await app.kurulumuGonder(govde)
            withAnimation { sonuc = yanit }
        } catch {
            hata = error.localizedDescription
        }
        gonderiliyor = false
    }

    private func hepsiniAtla() async {
        do {
            try await app.kurulumuTamamla()
        } catch {
            hata = error.localizedDescription
        }
    }
}

/// 3. adımdaki seçilebilir kategori kutucuğu
struct KategoriSecimKutusu: View {
    let kategori: Kategori
    let secili: Bool
    let sec: () -> Void

    var body: some View {
        Button(action: sec) {
            VStack(spacing: 6) {
                KategoriIkon(ikon: kategori.ikon, renk: kategori.renk, boyut: 34)
                Text(kategori.ad.components(separatedBy: " / ").first ?? kategori.ad)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(Tema.yazi)
            .frame(maxWidth: .infinity)
            .frame(height: 82)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(secili ? Tema.ana : Tema.kenar, lineWidth: secili ? 2 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if secili {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Tema.ana)
                        .padding(5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(secili ? .isSelected : [])
    }
}

/// "Her şey hazır" ekranı
struct KurulumHazir: View {
    @Environment(AppState.self) private var app
    let yanit: KurulumYanit

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "checkmark")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Tema.anaUstu)
                .frame(width: 92, height: 92)
                .background(Tema.ana, in: Circle())
                .padding(12)
                .background(Tema.lavanta, in: Circle())
                .padding(.top, 50)

            Text("Her şey hazır, \(yanit.kullanici.ad)!")
                .font(.system(size: 30, weight: .bold))
                .multilineTextAlignment(.center)
                .padding(.top, 22)
            Text("Bütçen kuruldu. Bunları istediğin zaman Planla ve Profil'den değiştirebilirsin.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Tema.yaziSoluk)
                .padding(.top, 8)

            VStack(spacing: 0) {
                ozetSatiri("wallet.pass.fill", "\(yanit.ozet.hesapSayisi) hesap · \(Fmt.paraKisa(yanit.ozet.toplamBakiye)) bakiye")
                Divider()
                ozetSatiri("chart.pie.fill", "\(yanit.ozet.butceSayisi) kategori bütçesi")
                Divider()
                ozetSatiri("target", yanit.ozet.hedefSayisi > 0 ? "\(yanit.ozet.hedefSayisi) birikim hedefi" : "Henüz hedef yok")
            }
            .padding(.horizontal, 16)
            .temaKart(bosluk: 0, kose: 20)
            .padding(.top, 26)

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Tema.anaUstu)
                    .frame(width: 26, height: 26)
                    .background(Tema.ana, in: Circle())
                Text("İpucu: İlk harcamanı eklemek için alttaki **+** düğmesine dokun.")
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(Tema.lavanta, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.top, 16)

            Spacer()

            Button("Uygulamaya başla") {
                app.kurulumuBitir(yanit.kullanici)
            }
            .buttonStyle(AnaDugme())
            .padding(.bottom, 8)
        }
        .foregroundStyle(Tema.yazi)
        .padding(.horizontal, 22)
        .temaZemin()
    }

    private func ozetSatiri(_ ikon: String, _ metin: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ikon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tema.ana)
                .frame(width: 30, height: 30)
                .background(Tema.lavantaAcik, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(metin).font(.body.weight(.semibold))
            Spacer()
        }
        .frame(height: 50)
    }
}
