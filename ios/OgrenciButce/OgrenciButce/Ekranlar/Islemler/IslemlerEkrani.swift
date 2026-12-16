import SwiftUI

// Bütün işlemler (tasarımda P7): ay, tür ve kategoriye göre filtre, arama,
// günlere göre gruplu liste. Satırı sola kaydır: Düzenle / Sil.
struct IslemlerEkrani: View {
    @Environment(AppState.self) private var durum

    @State private var yil = Format.buAy().yil
    @State private var ay = Format.buAy().ay
    @State private var tur = ""                 // "" = tümü, "gider", "gelir"
    @State private var kategoriId: Int?
    @State private var arama = ""

    @State private var islemler: [Islem] = []
    @State private var kategoriler: [Kategori] = []
    @State private var yuklendi = false
    @State private var duzenlenen: Islem?
    @State private var silinecek: Islem?
    @State private var hata: String?

    // Filtre değişince ya da veri değişince yeniden yüklemek için
    private var yuklemeAnahtari: String {
        "\(yil)-\(ay)-\(tur)-\(kategoriId ?? 0)-\(durum.degisiklik)"
    }

    // Arama telefonda yapılır (açıklama ve kategori adında)
    private var gosterilen: [Islem] {
        let a = arama.trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty else { return islemler }
        return islemler.filter {
            ($0.aciklama ?? "").localizedCaseInsensitiveContains(a) ||
            $0.kategoriAdi.localizedCaseInsensitiveContains(a)
        }
    }

    // Aynı günün işlemleri bir arada (liste zaten tarihe göre sıralı gelir)
    private var gunler: [(tarih: String, islemler: [Islem])] {
        var sonuc: [(tarih: String, islemler: [Islem])] = []
        for islem in gosterilen {
            if let son = sonuc.indices.last, sonuc[son].tarih == islem.islemTarihi {
                sonuc[son].islemler.append(islem)
            } else {
                sonuc.append((tarih: islem.islemTarihi, islemler: [islem]))
            }
        }
        return sonuc
    }

    private var turKategorileri: [Kategori] {
        tur.isEmpty ? kategoriler : kategoriler.filter { $0.tur == tur }
    }

    var body: some View {
        List {
            Section {
                AyDegistirici(yil: $yil, ay: $ay)
                    .seffafSatir()

                Picker("Tür", selection: $tur) {
                    Text("Tümü").tag("")
                    Text("Gider").tag("gider")
                    Text("Gelir").tag("gelir")
                }
                .pickerStyle(.segmented)
                .seffafSatir()
                .padding(.bottom, 8)

                Menu {
                    Picker("Kategori", selection: $kategoriId) {
                        Text("Bütün kategoriler").tag(Int?.none)
                        ForEach(turKategorileri) { k in
                            Label(k.ad, systemImage: Format.sembol(k.ikon)).tag(Optional(k.kategoriId))
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(kategoriler.first(where: { $0.kategoriId == kategoriId })?.ad ?? "Bütün kategoriler")
                        Image(systemName: "chevron.down").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(kategoriId == nil ? Tema.kart : Tema.ikonZemin, in: Capsule())
                }
                .seffafSatir()
            }

            if yuklendi && gosterilen.isEmpty {
                Section {
                    BosDurum(baslik: "İşlem bulunamadı",
                             aciklama: arama.isEmpty ? "Bu ay için kayıt yok. + ile yeni işlem ekleyebilirsin."
                                                     : "Aramanı değiştirip tekrar dene.")
                }
                .temaSatiri()
            }

            ForEach(gunler, id: \.tarih) { gun in
                Section {
                    ForEach(gun.islemler) { islem in
                        NavigationLink(value: Rota.islemDetay(islem)) {
                            IslemSatiri(islem: islem)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                silinecek = islem
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                            .tint(Tema.tehlike)
                            Button {
                                duzenlenen = islem
                            } label: {
                                Label("Düzenle", systemImage: "pencil")
                            }
                            .tint(Color(hex: 0x8C6A55))
                        }
                    }
                } header: {
                    HStack {
                        Text(Format.gunAdi(gun.tarih).uppercased(with: Locale(identifier: "tr_TR")))
                        Spacer()
                        Text(gunToplami(gun.islemler)).monospacedDigit()
                    }
                }
                .temaSatiri()
            }
        }
        .temaListesi()
        .searchable(text: $arama, prompt: "Ara")
        .navigationTitle("İşlemler")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: tur) {
            // Seçili kategori yeni türe uymuyorsa filtreyi kaldır
            if let k = kategoriId, !turKategorileri.contains(where: { $0.kategoriId == k }) {
                kategoriId = nil
            }
        }
        .task(id: yuklemeAnahtari) { await yukle() }
        .sheet(item: $duzenlenen) { islem in
            IslemFormu(duzenlenen: islem).environment(durum)
        }
        .confirmationDialog("İşlem silinsin mi?",
                            isPresented: Binding(get: { silinecek != nil }, set: { if !$0 { silinecek = nil } }),
                            titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                if let islem = silinecek { sil(islem) }
            }
        } message: {
            Text("Hesap bakiyesi de buna göre güncellenir.")
        }
        .hataUyarisi($hata)
    }

    private func gunToplami(_ liste: [Islem]) -> String {
        let net = liste.reduce(0.0) { $0 + ($1.gelirMi ? $1.tutar : -$1.tutar) }
        return Format.isaretliPara(net, gelir: net >= 0)
    }

    private func yukle() async {
        var sorgu = ["yil": "\(yil)", "ay": "\(ay)", "boyut": "100"]
        if !tur.isEmpty { sorgu["tur"] = tur }
        if let kategoriId { sorgu["kategori_id"] = "\(kategoriId)" }
        do {
            if kategoriler.isEmpty {
                kategoriler = try await APIClient.shared.getir("kategoriler")
            }
            islemler = try await APIClient.shared.getir("islemler", sorgu: sorgu)
        } catch {
            hata = error.localizedDescription
        }
        yuklendi = true
    }

    private func sil(_ islem: Islem) {
        Task {
            do {
                try await APIClient.shared.calistir("islemler/\(islem.islemId)", metot: "DELETE")
                durum.veriDegisti()
            } catch {
                hata = error.localizedDescription
            }
        }
    }
}
