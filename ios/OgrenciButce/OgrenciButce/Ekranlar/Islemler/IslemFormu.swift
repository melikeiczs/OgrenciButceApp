import SwiftUI

// Yeni işlem ekleme ve düzenleme (tasarımda P8). Alttan açılan sayfa.
// duzenlenen nil ise yeni işlem (POST), doluysa düzenleme (PUT).
struct IslemFormu: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var kapat

    let duzenlenen: Islem?

    @State private var tur: String
    @State private var tutarMetni: String
    @State private var kategoriId: Int?
    @State private var hesapId: Int?
    @State private var tarih: Date
    @State private var aciklama: String

    @State private var kategoriler: [Kategori] = []
    @State private var hesaplar: [Hesap] = []
    @State private var butceler: [Butce] = []
    @State private var hata: String?
    @State private var kaydediliyor = false
    @State private var kaydedildi = false
    @FocusState private var tutarOdakta: Bool

    init(duzenlenen: Islem?, tur: String = "gider") {
        self.duzenlenen = duzenlenen
        _tur = State(initialValue: duzenlenen?.tur ?? tur)
        _tutarMetni = State(initialValue: duzenlenen.map { Format.duzenlemeMetni($0.tutar) } ?? "")
        _kategoriId = State(initialValue: duzenlenen?.kategoriId)
        _hesapId = State(initialValue: duzenlenen?.hesapId)
        _tarih = State(initialValue: duzenlenen.flatMap { Format.tarih($0.islemTarihi) } ?? Date())
        _aciklama = State(initialValue: duzenlenen?.aciklama ?? "")
    }

    private var turKategorileri: [Kategori] {
        kategoriler.filter { $0.tur == tur }
    }

    private var tutar: Double? { Format.sayiOku(tutarMetni) }

    private var kaydedilebilir: Bool {
        (tutar ?? 0) > 0 && kategoriId != nil && hesapId != nil && !kaydediliyor
    }

    // Seçili gider kategorisinin bu ayki bütçesi varsa kaydettikten sonra ne kalacağı
    private var butceNotu: String? {
        guard tur == "gider", let kategoriId,
              let b = butceler.first(where: { $0.kategoriId == kategoriId }) else { return nil }
        let eski = (duzenlenen?.kategoriId == kategoriId) ? (duzenlenen?.tutar ?? 0) : 0
        let kalan = b.kalan + eski - (tutar ?? 0)
        return kalan >= 0
            ? "\(b.kategoriAdi) bütçenden düşülecek. Kaydettikten sonra bu ay \(Format.kisaPara(kalan)) kalır."
            : "\(b.kategoriAdi) bütçen \(Format.kisaPara(-kalan)) aşılacak."
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Tür", selection: $tur) {
                        Text("Gider").tag("gider")
                        Text("Gelir").tag("gelir")
                    }
                    .pickerStyle(.segmented)
                }
                .seffafSatir()

                Section {
                    VStack(spacing: 4) {
                        Text("Tutar")
                            .font(.footnote)
                            .foregroundStyle(Tema.ikincil)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            TextField("0", text: $tutarMetni)
                                .keyboardType(.decimalPad)
                                .focused($tutarOdakta)
                                .multilineTextAlignment(.trailing)
                                .fixedSize()
                            Text("₺").foregroundStyle(Tema.ikincil)
                        }
                        .font(.system(size: 52, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.yazi)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                    .onTapGesture { tutarOdakta = true }
                }
                .seffafSatir()

                Section {
                    Picker("Kategori", selection: $kategoriId) {
                        Text("Seç").tag(Int?.none)
                        ForEach(turKategorileri) { k in
                            Label(k.ad, systemImage: Format.sembol(k.ikon)).tag(Optional(k.kategoriId))
                        }
                    }
                    Picker("Hesap", selection: $hesapId) {
                        Text("Seç").tag(Int?.none)
                        ForEach(hesaplar) { h in
                            Text(h.ad).tag(Optional(h.hesapId))
                        }
                    }
                    DatePicker("Tarih", selection: $tarih, in: ...Date(), displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "tr_TR"))
                    TextField("Açıklama (isteğe bağlı)", text: $aciklama)
                } footer: {
                    if let butceNotu { Text(butceNotu) }
                }
                .temaSatiri()

                if let hata {
                    Section { HataMesaji(metin: hata) }
                        .seffafSatir()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .navigationTitle(duzenlenen == nil ? "Yeni işlem" : "İşlemi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { kapat() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if kaydediliyor {
                        ProgressView()
                    } else {
                        Button("Kaydet", action: kaydet)
                            .fontWeight(.semibold)
                            .disabled(!kaydedilebilir)
                    }
                }
            }
            .onChange(of: tur) {
                if let k = kategoriId, !turKategorileri.contains(where: { $0.kategoriId == k }) {
                    kategoriId = nil
                }
            }
            .task { await yukle() }
            .sensoryFeedback(.success, trigger: kaydedildi)
        }
        .presentationDragIndicator(.visible)
    }

    private func yukle() async {
        let simdi = Format.buAy()
        do {
            kategoriler = try await APIClient.shared.getir("kategoriler")
            hesaplar = try await APIClient.shared.getir("hesaplar")
            butceler = (try? await APIClient.shared.getir(
                "butceler", sorgu: ["yil": "\(simdi.yil)", "ay": "\(simdi.ay)"])) ?? []
            // Yeni işlemde ilk hesabı (genelde Nakit) seçili getir
            if hesapId == nil { hesapId = hesaplar.first?.hesapId }
            if duzenlenen == nil { tutarOdakta = true }
        } catch {
            hata = error.localizedDescription
        }
    }

    private func kaydet() {
        guard let tutar, tutar > 0, let kategoriId, let hesapId else { return }
        let temizAciklama = aciklama.trimmingCharacters(in: .whitespaces)
        let istek = IslemIstegi(hesapId: hesapId, kategoriId: kategoriId, tur: tur, tutar: tutar,
                                aciklama: temizAciklama.isEmpty ? nil : temizAciklama,
                                islemTarihi: Format.apiTarih(tarih))
        hata = nil
        kaydediliyor = true
        Task {
            do {
                if let duzenlenen {
                    let _: Islem = try await APIClient.shared.getir(
                        "islemler/\(duzenlenen.islemId)", metot: "PUT", govde: istek)
                } else {
                    let _: Islem = try await APIClient.shared.getir("islemler", metot: "POST", govde: istek)
                }
                kaydedildi = true
                durum.veriDegisti()
                kapat()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }
}
