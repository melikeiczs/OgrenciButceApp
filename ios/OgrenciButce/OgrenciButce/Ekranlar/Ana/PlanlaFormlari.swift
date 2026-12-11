import SwiftUI

// Planla sekmesinden açılan üç form:
//  - ButceFormu:    bütçe ekle / limiti değiştir / sil   (POST, DELETE /api/butceler)
//  - HedefFormu:    yeni birikim hedefi                  (POST /api/hedefler)
//  - ParaEkleFormu: hedefe para aktar                    (POST /api/hedefler/:id/ekle → sp_hedefe_para_ekle)

// MARK: - Ortak parçalar

/// Formların üstündeki başlık + kapat (✕) düğmesi
struct FormBasligi: View {
    let baslik: String
    @Environment(\.dismiss) private var kapat

    var body: some View {
        HStack {
            Text(baslik)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Tema.yazi)
            Spacer()
            Button { kapat() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                    .frame(width: 44, height: 44)
                    .background(Tema.kart, in: Circle())
                    .overlay(Circle().stroke(Tema.kenar, lineWidth: 1))
            }
            .accessibilityLabel("Kapat")
        }
    }
}

/// Formların altında sabit duran mürdüm "Kaydet" düğmesi
struct FormKaydetDugmesi: View {
    var baslik = "Kaydet"
    let aktif: Bool
    let calisiyor: Bool
    let eylem: () async -> Void

    var body: some View {
        Button {
            Task { await eylem() }
        } label: {
            if calisiyor {
                ProgressView().tint(Tema.anaUstu)
            } else {
                Text(baslik)
            }
        }
        .buttonStyle(AnaDugme())
        .disabled(!aktif || calisiyor)
        .padding(.horizontal, 22)
        .padding(.vertical, 8)
        .background(Tema.zemin)
    }
}

// MARK: - Bütçe formu

struct ButceFormu: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    let donem: Donem
    var mevcutKategoriler: Set<Int> = []    // bu ay zaten bütçesi olan kategoriler
    var duzenlenen: Butce? = nil

    @State private var kategoriler: [Kategori] = []
    @State private var kategoriId: Int?
    @State private var limitMetni = ""
    @State private var hata: String?
    @State private var calisiyor = false
    @State private var silmeOnayi = false

    private var limit: Double? {
        guard let l = Fmt.sayi(limitMetni), l > 0 else { return nil }
        return l
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FormBasligi(baslik: duzenlenen == nil ? "Yeni bütçe" : "Bütçeyi düzenle")

                if let b = duzenlenen {
                    // Düzenlemede kategori değişmez, sadece gösterilir
                    HStack(spacing: 12) {
                        KategoriIkon(ikon: b.ikon, renk: b.renk)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.kategoriAdi)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Tema.yazi)
                            Text("\(donem.baslik) · şu ana kadar \(Fmt.paraKisa(b.harcanan)) harcandı")
                                .font(.footnote)
                                .foregroundStyle(Tema.yaziSoluk)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .temaKart(bosluk: 14, kose: 16)
                } else {
                    Text("Kategori")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Tema.yazi)
                    kategoriIzgarasi
                }

                EtiketliAlan(
                    etiket: "Aylık limit (₺)",
                    metin: $limitMetni,
                    yerTutucu: "Örn. 1.500",
                    klavye: .decimalPad,
                    aciklama: "Harcaman limitin %80'ine gelince \"Yaklaştı\", geçince \"Aşıldı\" görünür."
                )

                if let hata { HataKutusu(mesaj: hata) }

                if duzenlenen != nil {
                    Button("Bütçeyi sil", role: .destructive) { silmeOnayi = true }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Tema.gider)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .temaZemin()
        .safeAreaInset(edge: .bottom) {
            FormKaydetDugmesi(aktif: limit != nil && (kategoriId != nil || duzenlenen != nil),
                              calisiyor: calisiyor) { await kaydet() }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .confirmationDialog("Bu bütçe silinsin mi?", isPresented: $silmeOnayi, titleVisibility: .visible) {
            Button("Sil", role: .destructive) { Task { await sil() } }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Sadece limit silinir, işlemlerin olduğu gibi kalır.")
        }
        .task { await hazirla() }
    }

    private var kategoriIzgarasi: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(kategoriler) { k in
                let secili = kategoriId == k.kategoriId
                Button { kategoriId = k.kategoriId } label: {
                    VStack(spacing: 6) {
                        KategoriIkon(ikon: k.ikon, renk: k.renk, boyut: 32)
                        Text(k.ad)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tema.yazi)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity)
                    .frame(height: 76)
                    .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(secili ? Tema.ana : Tema.kenar, lineWidth: secili ? 2 : 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(secili ? .isSelected : [])
            }
        }
        .overlay {
            if kategoriler.isEmpty && hata == nil { ProgressView() }
        }
        .frame(minHeight: kategoriler.isEmpty ? 76 : nil)
    }

    private func hazirla() async {
        if let b = duzenlenen {
            kategoriId = b.kategoriId
            limitMetni = b.limitTutar.formatted(
                .number.precision(.fractionLength(0...2)).grouping(.never).locale(Fmt.tr))
            return
        }
        do {
            let hepsi: [Kategori] = try await app.api.get("/kategoriler", sorgu: ["tur": "gider"])
            // Bu ay zaten bütçesi olan kategoriler listede görünmez
            kategoriler = hepsi.filter { !mevcutKategoriler.contains($0.kategoriId) }
        } catch {
            hata = error.localizedDescription
        }
    }

    private func kaydet() async {
        guard let limit, let kategoriId else { return }
        calisiyor = true
        hata = nil
        do {
            // API aynı kategori + ay için bütçe varsa günceller, yoksa ekler
            let _: Butce = try await app.api.post("/butceler", [
                "kategori_id": kategoriId,
                "limit_tutar": limit,
                "yil": donem.yil,
                "ay": donem.ay,
            ])
            app.veriDegisti()
            kapat()
        } catch {
            hata = error.localizedDescription
            calisiyor = false
        }
    }

    private func sil() async {
        guard let b = duzenlenen else { return }
        calisiyor = true
        do {
            try await app.api.sil("/butceler/\(b.butceId)")
            app.veriDegisti()
            kapat()
        } catch {
            hata = error.localizedDescription
            calisiyor = false
        }
    }
}

// MARK: - Hedef formu

struct HedefFormu: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    @State private var ad = ""
    @State private var tutarMetni = ""
    @State private var tarihVar = false
    @State private var tarih = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now
    @State private var hata: String?
    @State private var calisiyor = false

    private var tutar: Double? {
        guard let t = Fmt.sayi(tutarMetni), t > 0 else { return nil }
        return t
    }

    private var kaydedilebilir: Bool {
        !ad.trimmingCharacters(in: .whitespaces).isEmpty && tutar != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FormBasligi(baslik: "Yeni hedef")

                EtiketliAlan(etiket: "Hedefin adı", metin: $ad, yerTutucu: "Örn. Yeni laptop")
                EtiketliAlan(etiket: "Hedef tutar (₺)", metin: $tutarMetni,
                             yerTutucu: "Örn. 25.000", klavye: .decimalPad)

                VStack(spacing: 0) {
                    Toggle("Hedef tarihi koy", isOn: $tarihVar.animation())
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tema.yazi)
                        .tint(Tema.ana)
                        .frame(height: 52)
                    if tarihVar {
                        Divider().overlay(Color(hex: "#ECE5F5"))
                        DatePicker("Tarih", selection: $tarih, in: Date.now..., displayedComponents: .date)
                            .font(.system(size: 15))
                            .foregroundStyle(Tema.yaziSoluk)
                            .frame(height: 52)
                    }
                }
                .padding(.horizontal, 14)
                .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tema.kenar, lineWidth: 1))

                Text("Tarih koyarsan her ay ne kadar ayırman gerektiğini hesaplarız.")
                    .font(.caption)
                    .foregroundStyle(Tema.yaziSoluk)

                if let hata { HataKutusu(mesaj: hata) }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .temaZemin()
        .safeAreaInset(edge: .bottom) {
            FormKaydetDugmesi(aktif: kaydedilebilir, calisiyor: calisiyor) { await kaydet() }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }

    private func kaydet() async {
        guard let tutar else { return }
        calisiyor = true
        hata = nil
        var govde: [String: Any] = [
            "ad": ad.trimmingCharacters(in: .whitespaces),
            "hedef_tutar": tutar,
        ]
        if tarihVar { govde["hedef_tarihi"] = Fmt.isoMetin(tarih) }
        do {
            let _: Hedef = try await app.api.post("/hedefler", govde)
            app.veriDegisti()
            kapat()
        } catch {
            hata = error.localizedDescription
            calisiyor = false
        }
    }
}

// MARK: - Hedefe para ekleme formu

struct ParaEkleFormu: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    let hedef: Hedef

    @State private var tutarMetni = ""
    @State private var hesaplar: [Hesap] = []
    @State private var hesapId: Int?
    @State private var hata: String?
    @State private var calisiyor = false

    private var tutar: Double? {
        guard let t = Fmt.sayi(tutarMetni), t > 0 else { return nil }
        return t
    }

    private var kalan: Double { max(hedef.hedefTutar - hedef.birikenTutar, 0) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FormBasligi(baslik: "Para ekle")

                HStack(spacing: 12) {
                    Image(systemName: "target")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Tema.ana)
                        .frame(width: 40, height: 40)
                        .background(Tema.lavantaAcik, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hedef.ad)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Tema.yazi)
                        Text("\(Fmt.paraKisa(hedef.birikenTutar)) birikti · \(Fmt.paraKisa(kalan)) kaldı")
                            .font(.footnote)
                            .foregroundStyle(Tema.yaziSoluk)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .temaKart(bosluk: 14, kose: 16)

                EtiketliAlan(etiket: "Tutar (₺)", metin: $tutarMetni,
                             yerTutucu: "Örn. 500", klavye: .decimalPad)

                Text("Hangi hesaptan?")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.yazi)

                VStack(spacing: 8) {
                    ForEach(hesaplar) { h in
                        let secili = hesapId == h.hesapId
                        Button { hesapId = h.hesapId } label: {
                            HStack {
                                Image(systemName: secili ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(secili ? Tema.ana : Tema.yaziSoluk)
                                Text(h.ad)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Tema.yazi)
                                Spacer()
                                Text(Fmt.para(h.bakiye))
                                    .font(.subheadline)
                                    .foregroundStyle(Tema.yaziSoluk)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 50)
                            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(secili ? Tema.ana : Tema.kenar, lineWidth: secili ? 2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(secili ? .isSelected : [])
                    }
                }

                Label("Bu tutar seçtiğin hesaptan \"Birikim\" gideri olarak düşülür ve hedefine eklenir.",
                      systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(Tema.yaziSoluk)

                if let hata { HataKutusu(mesaj: hata) }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .temaZemin()
        .safeAreaInset(edge: .bottom) {
            FormKaydetDugmesi(baslik: "Hedefe ekle", aktif: tutar != nil && hesapId != nil,
                              calisiyor: calisiyor) { await kaydet() }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .task { await hesaplariYukle() }
    }

    private func hesaplariYukle() async {
        do {
            hesaplar = try await app.api.get("/hesaplar")
            hesapId = hesaplar.first?.hesapId
        } catch {
            hata = error.localizedDescription
        }
    }

    private func kaydet() async {
        guard let tutar, let hesapId else { return }
        calisiyor = true
        hata = nil
        do {
            // Veritabanında tek transaction: hedef artar + hesaptan gider düşer
            let _: Hedef = try await app.api.post("/hedefler/\(hedef.hedefId)/ekle", [
                "hesap_id": hesapId,
                "tutar": tutar,
            ])
            app.veriDegisti()
            kapat()
        } catch {
            hata = error.localizedDescription
            calisiyor = false
        }
    }
}
