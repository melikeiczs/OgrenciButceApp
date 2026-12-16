import SwiftUI

// Kategoriler (tasarımda P17): kendi kategorilerin (silinebilir) ve varsayılanlar (herkese ortak).
struct KategorilerEkrani: View {
    @Environment(AppState.self) private var durum

    @State private var tur = "gider"
    @State private var kategoriler: [Kategori] = []
    @State private var yeniKategori = false
    @State private var hata: String?

    private var ozel: [Kategori] { kategoriler.filter { $0.tur == tur && !$0.sistem } }
    private var varsayilan: [Kategori] { kategoriler.filter { $0.tur == tur && $0.sistem } }

    var body: some View {
        List {
            Section {
                Picker("Tür", selection: $tur) {
                    Text("Gider").tag("gider")
                    Text("Gelir").tag("gelir")
                }
                .pickerStyle(.segmented)
                .seffafSatir()
            }

            Section("Senin kategorilerin") {
                if ozel.isEmpty {
                    Text("Henüz eklemedin. Sağ üstteki + ile ekleyebilirsin.")
                        .font(.subheadline)
                        .foregroundStyle(Tema.ikincil)
                }
                ForEach(ozel) { k in
                    kategoriSatiri(k)
                        .swipeActions {
                            Button(role: .destructive) {
                                sil(k)
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                            .tint(Tema.tehlike)
                        }
                }
            }
            .temaSatiri()

            Section {
                ForEach(varsayilan) { k in kategoriSatiri(k) }
            } header: {
                Text("Varsayılan")
            } footer: {
                Text("Varsayılan kategoriler herkes için ortaktır, silinemez. Kendi kategorini silmek için sola kaydır; içinde işlem varsa silinemez.")
            }
            .temaSatiri()
        }
        .temaListesi()
        .navigationTitle("Kategoriler")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { yeniKategori = true } label: { Image(systemName: "plus") }
                .accessibilityLabel("Kategori ekle")
        }
        .task(id: durum.degisiklik) {
            do {
                kategoriler = try await APIClient.shared.getir("kategoriler")
            } catch {
                hata = error.localizedDescription
            }
        }
        .sheet(isPresented: $yeniKategori) {
            KategoriFormu(tur: tur).environment(durum)
        }
        .hataUyarisi($hata)
    }

    private func kategoriSatiri(_ k: Kategori) -> some View {
        HStack(spacing: 12) {
            SimgeKutusu(sembol: Format.sembol(k.ikon), boyut: 32)
            Text(k.ad).foregroundStyle(Tema.yazi)
        }
    }

    private func sil(_ k: Kategori) {
        Task {
            do {
                try await APIClient.shared.calistir("kategoriler/\(k.kategoriId)", metot: "DELETE")
                durum.veriDegisti()
            } catch {
                hata = error.localizedDescription
            }
        }
    }
}

// Yeni kategori: ad ve simge seçimi
private struct KategoriFormu: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var kapat

    @State var tur: String
    @State private var ad = ""
    @State private var ikon = "category"
    @State private var hata: String?
    @State private var kaydediliyor = false

    // Veritabanına yazılan ikon adları (Format.sembol bunları SF Symbols'e çevirir)
    private let ikonlar = ["restaurant", "coffee", "cart", "bus", "home", "receipt",
                           "book", "school", "movie", "checkroom", "health", "subscriptions",
                           "work", "family", "bank", "savings", "add", "category"]
    private var temizAd: String { ad.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Kategori adı (örn. Kahve)", text: $ad)
                    Picker("Tür", selection: $tur) {
                        Text("Gider").tag("gider")
                        Text("Gelir").tag("gelir")
                    }
                }
                .temaSatiri()

                Section("Simge") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(ikonlar, id: \.self) { i in
                            let secili = ikon == i
                            Button {
                                ikon = i
                            } label: {
                                Image(systemName: Format.sembol(i))
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(secili ? .white : Tema.ana)
                                    .frame(width: 44, height: 44)
                                    .background(secili ? Tema.ana : Tema.ikonZemin,
                                                in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.borderless)
                            .accessibilityAddTraits(secili ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
                .temaSatiri()

                if let hata {
                    Section { HataMesaji(metin: hata) }.seffafSatir()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .navigationTitle("Yeni kategori")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { kapat() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: kaydet)
                        .fontWeight(.semibold)
                        .disabled(temizAd.isEmpty || kaydediliyor)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func kaydet() {
        kaydediliyor = true
        Task {
            do {
                let _: Kategori = try await APIClient.shared.getir(
                    "kategoriler", metot: "POST",
                    govde: KategoriIstegi(ad: temizAd, tur: tur, ikon: ikon, renk: "#7B4A2C"))
                durum.veriDegisti()
                kapat()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }
}
