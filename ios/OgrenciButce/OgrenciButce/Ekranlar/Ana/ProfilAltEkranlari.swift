import SwiftUI

// Profil'den açılan alt ekranlar:
//  - HesaplarEkrani + HesapFormu        (GET, POST, DELETE /api/hesaplar)
//  - KategorilerEkrani + KategoriFormu  (GET, POST, DELETE /api/kategoriler)

/// "nakit" -> "Nakit", "kredi_karti" -> "Kredi kartı"
func hesapTuruAdi(_ tur: String) -> String {
    switch tur {
    case "nakit": return "Nakit"
    case "banka": return "Banka"
    case "kredi_karti": return "Kredi kartı"
    default: return "Diğer"
    }
}

func hesapTuruIkonu(_ tur: String) -> String {
    switch tur {
    case "banka": return "building.columns"
    case "kredi_karti": return "creditcard"
    case "nakit": return "banknote"
    default: return "wallet.pass"
    }
}

// MARK: - HESAPLAR

struct HesaplarEkrani: View {
    @Environment(AppState.self) private var app

    @State private var hesaplar: [Hesap] = []
    @State private var yuklendi = false
    @State private var hata: String?
    @State private var yeniHesap = false
    @State private var silinecek: Hesap?

    var body: some View {
        List {
            if let hata {
                HataKutusu(mesaj: hata)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            Section {
                ForEach(hesaplar) { h in
                    HStack(spacing: 12) {
                        Image(systemName: hesapTuruIkonu(h.tur))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tema.ana)
                            .frame(width: 36, height: 36)
                            .background(Tema.lavantaAcik, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(h.ad)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Tema.yazi)
                            Text(hesapTuruAdi(h.tur))
                                .font(.caption)
                                .foregroundStyle(Tema.yaziSoluk)
                        }
                        Spacer()
                        Text(Fmt.para(h.bakiye))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(h.bakiye < 0 ? Tema.gider : Tema.yazi)
                    }
                    .frame(minHeight: 52)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button { silinecek = h } label: { Label("Sil", systemImage: "trash") }
                            .tint(Tema.gider)
                    }
                    .listRowBackground(Tema.kart)
                    .listRowSeparatorTint(Color(hex: "#ECE5F5"))
                }
            } footer: {
                if yuklendi {
                    Text("Bakiyeler işlemlerle otomatik güncellenir. İçinde işlem olan hesap silinemez.")
                        .foregroundStyle(Tema.yaziSoluk)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Tema.zemin.ignoresSafeArea())
        .overlay { if !yuklendi { ProgressView() } }
        .navigationTitle("Hesaplarım")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { yeniHesap = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Hesap ekle")
            }
        }
        .task(id: app.veriSurumu) { await yukle() }
        .refreshable { await yukle() }
        .sheet(isPresented: $yeniHesap) { HesapFormu() }
        .confirmationDialog(
            "Bu hesap silinsin mi?",
            isPresented: Binding(get: { silinecek != nil }, set: { if !$0 { silinecek = nil } }),
            titleVisibility: .visible,
            presenting: silinecek
        ) { h in
            Button("Sil", role: .destructive) { Task { await sil(h) } }
            Button("Vazgeç", role: .cancel) {}
        } message: { h in
            Text("\"\(h.ad)\" silinecek.")
        }
    }

    private func yukle() async {
        do {
            hesaplar = try await app.api.get("/hesaplar")
            hata = nil
        } catch {
            if !Task.isCancelled { hata = error.localizedDescription }
        }
        yuklendi = true
    }

    private func sil(_ h: Hesap) async {
        do {
            try await app.api.sil("/hesaplar/\(h.hesapId)")
            app.veriDegisti()
        } catch {
            // Örn. "Bu hesapta işlemler var, önce onları silin" (veritabanındaki FK hatası 547)
            hata = error.localizedDescription
        }
    }
}

struct HesapFormu: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    @State private var ad = ""
    @State private var tur = "banka"
    @State private var bakiyeMetni = ""
    @State private var hata: String?
    @State private var calisiyor = false

    private let turler = ["nakit", "banka", "kredi_karti", "diger"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FormBasligi(baslik: "Yeni hesap")

                EtiketliAlan(etiket: "Hesap adı", metin: $ad, yerTutucu: "Örn. Ziraat Bankası")

                Text("Tür")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.yazi)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                    ForEach(turler, id: \.self) { t in
                        let secili = tur == t
                        Button { tur = t } label: {
                            Label(hesapTuruAdi(t), systemImage: hesapTuruIkonu(t))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(secili ? Tema.anaUstu : Tema.yazi)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(secili ? Tema.ana : Tema.kart, in: Capsule())
                                .overlay(Capsule().stroke(secili ? Tema.ana : Tema.kenar, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(secili ? .isSelected : [])
                    }
                }

                EtiketliAlan(etiket: "Şu anki bakiye (₺)", metin: $bakiyeMetni, yerTutucu: "0",
                             klavye: .decimalPad,
                             aciklama: "Başlangıç bakiyesi. Sonraki işlemler bakiyeyi otomatik günceller.")

                if let hata { HataKutusu(mesaj: hata) }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .temaZemin()
        .safeAreaInset(edge: .bottom) {
            FormKaydetDugmesi(aktif: !ad.trimmingCharacters(in: .whitespaces).isEmpty,
                              calisiyor: calisiyor) { await kaydet() }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }

    private func kaydet() async {
        calisiyor = true
        hata = nil
        do {
            let _: Hesap = try await app.api.post("/hesaplar", [
                "ad": ad.trimmingCharacters(in: .whitespaces),
                "tur": tur,
                "baslangic_bakiye": Fmt.sayi(bakiyeMetni) ?? 0,
            ])
            app.veriDegisti()
            kapat()
        } catch {
            hata = error.localizedDescription
            calisiyor = false
        }
    }
}

// MARK: - KATEGORİLER

struct KategorilerEkrani: View {
    @Environment(AppState.self) private var app

    @State private var tur: IslemTuru = .gider
    @State private var kategoriler: [Kategori] = []
    @State private var yuklendi = false
    @State private var hata: String?
    @State private var yeniKategori = false
    @State private var silinecek: Kategori?

    private var sistem: [Kategori] { kategoriler.filter(\.sistem) }
    private var benim: [Kategori] { kategoriler.filter { !$0.sistem } }

    var body: some View {
        List {
            Picker("Tür", selection: $tur) {
                Text("Gider").tag(IslemTuru.gider)
                Text("Gelir").tag(IslemTuru.gelir)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if let hata {
                HataKutusu(mesaj: hata)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            Section("Benim kategorilerim") {
                if benim.isEmpty && yuklendi {
                    Text("Henüz kendi kategorin yok. Sağ üstteki + ile ekleyebilirsin.")
                        .font(.subheadline)
                        .foregroundStyle(Tema.yaziSoluk)
                }
                ForEach(benim) { k in
                    kategoriSatiri(k)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button { silinecek = k } label: { Label("Sil", systemImage: "trash") }
                                .tint(Tema.gider)
                        }
                }
            }
            .listRowBackground(Tema.kart)

            Section("Hazır kategoriler") {
                ForEach(sistem) { k in kategoriSatiri(k) }
            }
            .listRowBackground(Tema.kart)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Tema.zemin.ignoresSafeArea())
        .overlay { if !yuklendi { ProgressView() } }
        .navigationTitle("Kategoriler")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { yeniKategori = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Kategori ekle")
            }
        }
        .task(id: YuklemeAnahtari(tur: tur, surum: app.veriSurumu)) { await yukle() }
        .sheet(isPresented: $yeniKategori) { KategoriFormu(tur: tur) }
        .confirmationDialog(
            "Bu kategori silinsin mi?",
            isPresented: Binding(get: { silinecek != nil }, set: { if !$0 { silinecek = nil } }),
            titleVisibility: .visible,
            presenting: silinecek
        ) { k in
            Button("Sil", role: .destructive) { Task { await sil(k) } }
            Button("Vazgeç", role: .cancel) {}
        } message: { k in
            Text("\"\(k.ad)\" ve ona konmuş bütçeler silinir. İçinde işlem olan kategori silinemez.")
        }
    }

    private struct YuklemeAnahtari: Hashable {
        let tur: IslemTuru
        let surum: Int
    }

    private func kategoriSatiri(_ k: Kategori) -> some View {
        HStack(spacing: 12) {
            KategoriIkon(ikon: k.ikon, renk: k.renk, boyut: 34)
            Text(k.ad)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tema.yazi)
        }
        .frame(minHeight: 44)
    }

    private func yukle() async {
        do {
            kategoriler = try await app.api.get("/kategoriler", sorgu: ["tur": tur.rawValue])
            hata = nil
        } catch {
            if !Task.isCancelled { hata = error.localizedDescription }
        }
        yuklendi = true
    }

    private func sil(_ k: Kategori) async {
        do {
            try await app.api.sil("/kategoriler/\(k.kategoriId)")
            app.veriDegisti()
        } catch {
            hata = error.localizedDescription
        }
    }
}

struct KategoriFormu: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    @State private var tur: IslemTuru
    @State private var ad = ""
    @State private var ikon = "more"
    @State private var renk = "#4A3275"
    @State private var hata: String?
    @State private var calisiyor = false

    init(tur: IslemTuru) {
        _tur = State(initialValue: tur)
    }

    // Format.swift'teki sfSembol() eşlemesinde bulunan simge adları
    private let ikonlar = ["restaurant", "cart", "bus", "home", "receipt", "book", "movie",
                           "checkroom", "health", "subscriptions", "school", "work",
                           "family", "bank", "savings", "more"]
    private let renkler = ["#4A3275", "#B4233F", "#E07A1F", "#C99A0E", "#13804F",
                           "#0E6E73", "#1F5AB5", "#A3245F", "#3D4A5C"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                FormBasligi(baslik: "Yeni kategori")

                // Önizleme
                HStack(spacing: 12) {
                    KategoriIkon(ikon: ikon, renk: renk, boyut: 44)
                    Text(ad.isEmpty ? "Kategori adı" : ad)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(ad.isEmpty ? Tema.yaziSoluk : Tema.yazi)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .temaKart(bosluk: 14, kose: 16)

                Picker("Tür", selection: $tur) {
                    Text("Gider").tag(IslemTuru.gider)
                    Text("Gelir").tag(IslemTuru.gelir)
                }
                .pickerStyle(.segmented)

                EtiketliAlan(etiket: "Ad", metin: $ad, yerTutucu: "Örn. Kahve")

                Text("Simge")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.yazi)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                    ForEach(ikonlar, id: \.self) { i in
                        Button { ikon = i } label: {
                            Image(systemName: sfSembol(i))
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(ikon == i ? Tema.anaUstu : Tema.yazi)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(ikon == i ? Tema.ana : Tema.kart,
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(ikon == i ? Tema.ana : Tema.kenar, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("Renk")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.yazi)
                HStack(spacing: 10) {
                    ForEach(renkler, id: \.self) { r in
                        Button { renk = r } label: {
                            Circle()
                                .fill(Color(hex: r))
                                .frame(width: 30, height: 30)
                                .overlay(Circle().stroke(.white, lineWidth: renk == r ? 3 : 0).padding(2))
                                .overlay(Circle().stroke(Color(hex: r), lineWidth: renk == r ? 2 : 0).padding(-2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Renk \(r)")
                    }
                }

                if let hata { HataKutusu(mesaj: hata) }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .temaZemin()
        .safeAreaInset(edge: .bottom) {
            FormKaydetDugmesi(aktif: !ad.trimmingCharacters(in: .whitespaces).isEmpty,
                              calisiyor: calisiyor) { await kaydet() }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }

    private func kaydet() async {
        calisiyor = true
        hata = nil
        do {
            let _: Kategori = try await app.api.post("/kategoriler", [
                "ad": ad.trimmingCharacters(in: .whitespaces),
                "tur": tur.rawValue,
                "ikon": ikon,
                "renk": renk,
            ])
            app.veriDegisti()
            kapat()
        } catch {
            hata = error.localizedDescription    // Örn. "Bu isimde bir kategori zaten var"
            calisiyor = false
        }
    }
}
