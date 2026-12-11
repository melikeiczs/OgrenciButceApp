import SwiftUI

/// (+) düğmesiyle açılan "Yeni işlem" formu.
/// `duzenlenen` verilirse aynı form "İşlemi düzenle" olarak çalışır (İşlemler ekranında kullanılacak).
struct IslemFormu: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    var duzenlenen: Islem? = nil

    @State private var tur: IslemTuru
    @State private var tutarMetni: String
    @State private var kategoriId: Int?
    @State private var hesapId: Int?
    @State private var tarih: Date
    @State private var not: String

    @State private var kategoriler: [Kategori] = []
    @State private var hesaplar: [Hesap] = []
    @State private var hata: String?
    @State private var kaydediliyor = false
    @FocusState private var tutarOdakta: Bool

    init(tur: IslemTuru, duzenlenen: Islem? = nil) {
        self.duzenlenen = duzenlenen
        if let i = duzenlenen {
            // Düzenlemede alanlar işlemin mevcut bilgileriyle dolu gelir
            _tur = State(initialValue: i.gelirMi ? .gelir : .gider)
            _tutarMetni = State(initialValue: i.tutar.formatted(
                .number.precision(.fractionLength(0...2)).grouping(.never).locale(Fmt.tr)))
            _kategoriId = State(initialValue: i.kategoriId)
            _hesapId = State(initialValue: i.hesapId)
            _tarih = State(initialValue: Fmt.isoTarih(i.islemTarihi))
            _not = State(initialValue: i.aciklama ?? "")
        } else {
            _tur = State(initialValue: tur)
            _tutarMetni = State(initialValue: "")
            _kategoriId = State(initialValue: nil)
            _hesapId = State(initialValue: nil)
            _tarih = State(initialValue: .now)
            _not = State(initialValue: "")
        }
    }

    /// Yazılan tutar geçerli bir sayıya çevrilebiliyorsa o sayı
    private var tutar: Double? {
        guard let t = Fmt.sayi(tutarMetni), t > 0 else { return nil }
        return t
    }

    private var kaydedilebilir: Bool {
        tutar != nil && kategoriId != nil && hesapId != nil && !kaydediliyor
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                baslik
                turSecici.padding(.top, 12)
                tutarAlani.padding(.top, 18)

                bolumBasligi("Kategori").padding(.top, 14)
                kategoriIzgarasi.padding(.top, 8)

                bolumBasligi("Hesap").padding(.top, 14)
                hesapSecici.padding(.top, 8)

                tarihVeNot.padding(.top, 12)

                if let hata {
                    HataKutusu(mesaj: hata).padding(.top, 12)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .temaZemin()
        // Kaydet düğmesi ekranın altında sabit durur
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await kaydet() }
            } label: {
                if kaydediliyor {
                    ProgressView().tint(Tema.anaUstu)
                } else {
                    Text("Kaydet")
                }
            }
            .buttonStyle(AnaDugme())
            .disabled(!kaydedilebilir)
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Tema.zemin)
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .task { await hesaplariYukle() }
        .task(id: tur) { await kategorileriYukle() }
    }

    // MARK: - Başlık ve kapat düğmesi

    private var baslik: some View {
        HStack {
            Text(duzenlenen == nil ? "Yeni işlem" : "İşlemi düzenle")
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

    // MARK: - Gider / Gelir seçici

    private var turSecici: some View {
        HStack(spacing: 4) {
            turDugmesi(.gider, "Gider", renk: Tema.gider, zemin: Tema.giderZemin)
            turDugmesi(.gelir, "Gelir", renk: Tema.gelir, zemin: Tema.gelirZemin)
        }
        .padding(4)
        .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
    }

    private func turDugmesi(_ deger: IslemTuru, _ ad: String, renk: Color, zemin: Color) -> some View {
        let secili = tur == deger
        return Button {
            guard tur != deger else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                tur = deger
                kategoriId = nil      // gelir kategorileri gider kategorilerinden farklı
            }
        } label: {
            Text(ad)
                .font(.system(size: 15, weight: secili ? .bold : .semibold))
                .foregroundStyle(secili ? renk : Tema.yaziSoluk)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(secili ? zemin : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(secili ? .isSelected : [])
    }

    // MARK: - Büyük tutar alanı

    private var tutarAlani: some View {
        VStack(spacing: 2) {
            Text("Tutar")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Tema.yaziSoluk)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TextField("0", text: $tutarMetni)
                    .keyboardType(.decimalPad)
                    .focused($tutarOdakta)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                    .frame(width: 200)
                    .minimumScaleFactor(0.5)
                Text("₺")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Tema.yaziSoluk)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { tutarOdakta = true }
    }

    private func bolumBasligi(_ metin: String) -> some View {
        Text(metin)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Tema.yazi)
    }

    // MARK: - 4 sütunlu kategori ızgarası

    private var kategoriIzgarasi: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(kategoriler) { k in
                let secili = kategoriId == k.kategoriId
                Button {
                    kategoriId = k.kategoriId
                } label: {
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
            if kategoriler.isEmpty && hata == nil {
                ProgressView()
            }
        }
        .frame(minHeight: kategoriler.isEmpty ? 76 : nil)
    }

    // MARK: - Hesap kapsülleri

    private var hesapSecici: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(hesaplar) { h in
                    let secili = hesapId == h.hesapId
                    Button {
                        hesapId = h.hesapId
                    } label: {
                        Label(h.ad, systemImage: hesapIkonu(h.tur))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(secili ? Tema.anaUstu : Tema.yazi)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(secili ? Tema.ana : Tema.kart, in: Capsule())
                            .overlay(Capsule().stroke(secili ? Tema.ana : Tema.kenar, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(secili ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func hesapIkonu(_ tur: String) -> String {
        switch tur {
        case "banka": return "building.columns"
        case "kredi_karti": return "creditcard"
        case "nakit": return "banknote"
        default: return "wallet.pass"
        }
    }

    // MARK: - Tarih ve not

    private var tarihVeNot: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .foregroundStyle(Tema.yaziSoluk)
                Text("Tarih")
                    .foregroundStyle(Tema.yaziSoluk)
                Spacer()
                DatePicker("Tarih", selection: $tarih, in: ...Date.now, displayedComponents: .date)
                    .labelsHidden()
            }
            .frame(height: 52)

            Divider().overlay(Color(hex: "#ECE5F5"))

            HStack(spacing: 12) {
                Image(systemName: "text.alignleft")
                    .foregroundStyle(Tema.yaziSoluk)
                Text("Not")
                    .foregroundStyle(Tema.yaziSoluk)
                TextField("İsteğe bağlı", text: $not)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                    .submitLabel(.done)
            }
            .frame(height: 52)
        }
        .font(.system(size: 15))
        .padding(.horizontal, 14)
        .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
    }

    // MARK: - Veri yükleme ve kaydetme

    private func hesaplariYukle() async {
        do {
            hesaplar = try await app.api.get("/hesaplar")
            // Yeni işlemde ilk hesap (genelde "Nakit") seçili gelir
            if hesapId == nil { hesapId = hesaplar.first?.hesapId }
        } catch {
            hata = error.localizedDescription
        }
    }

    private func kategorileriYukle() async {
        do {
            kategoriler = []
            kategoriler = try await app.api.get("/kategoriler", sorgu: ["tur": tur.rawValue])
        } catch {
            if !Task.isCancelled { hata = error.localizedDescription }
        }
    }

    private func kaydet() async {
        guard let tutar, let kategoriId, let hesapId else { return }
        tutarOdakta = false
        kaydediliyor = true
        hata = nil

        let temizNot = not.trimmingCharacters(in: .whitespacesAndNewlines)
        var govde: [String: Any] = [
            "tur": tur.rawValue,
            "tutar": tutar,
            "kategori_id": kategoriId,
            "hesap_id": hesapId,
            "islem_tarihi": Fmt.isoMetin(tarih),
        ]
        if !temizNot.isEmpty { govde["aciklama"] = temizNot }

        do {
            if let duzenlenen {
                let _: Islem = try await app.api.put("/islemler/\(duzenlenen.islemId)", govde)
            } else {
                let _: Islem = try await app.api.post("/islemler", govde)
            }
            app.veriDegisti()   // Özet ve diğer ekranlar kendini yeniler
            kapat()
        } catch {
            hata = error.localizedDescription
            kaydediliyor = false
        }
    }
}
