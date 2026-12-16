import SwiftUI

// Bir gider kategorisine aylık sınır koyar. Aynı kategoride bütçe varsa API sınırı günceller.
struct ButceFormu: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var kapat

    let yil: Int
    let ay: Int
    let mevcut: [Butce]

    @State private var kategoriler: [Kategori] = []
    @State private var kategoriId: Int?
    @State private var limitMetni = ""
    @State private var hata: String?
    @State private var kaydediliyor = false

    private var limit: Double? { Format.sayiOku(limitMetni) }
    private var mevcutButce: Butce? { mevcut.first(where: { $0.kategoriId == kategoriId }) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Kategori", selection: $kategoriId) {
                        Text("Seç").tag(Int?.none)
                        ForEach(kategoriler) { k in
                            Label(k.ad, systemImage: Format.sembol(k.ikon)).tag(Optional(k.kategoriId))
                        }
                    }
                    HStack {
                        Text("Aylık sınır")
                        Spacer()
                        TextField("0", text: $limitMetni)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                        Text("₺").foregroundStyle(Tema.ikincil)
                    }
                } footer: {
                    if let mevcutButce {
                        Text("Bu kategoride \(Format.kisaPara(mevcutButce.limitTutar)) bütçe var; kaydedince yeni sınırla değişir.")
                    } else {
                        Text("\(Format.ayAdi(yil: yil, ay: ay)) için geçerli.")
                    }
                }
                .temaSatiri()

                if let hata {
                    Section { HataMesaji(metin: hata) }.seffafSatir()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .navigationTitle("Bütçe ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { kapat() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: kaydet)
                        .fontWeight(.semibold)
                        .disabled(kategoriId == nil || (limit ?? 0) <= 0 || kaydediliyor)
                }
            }
            .task {
                // Bütçe sadece gider kategorilerine konabilir ("Birikim" hariç: o hedeflerden gelir)
                let liste: [Kategori] = (try? await APIClient.shared.getir("kategoriler", sorgu: ["tur": "gider"])) ?? []
                kategoriler = liste.filter { $0.ikon != "savings" }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func kaydet() {
        guard let kategoriId, let limit, limit > 0 else { return }
        kaydediliyor = true
        Task {
            do {
                let _: Butce = try await APIClient.shared.getir(
                    "butceler", metot: "POST",
                    govde: ButceIstegi(kategoriId: kategoriId, limitTutar: limit, yil: yil, ay: ay))
                durum.veriDegisti()
                kapat()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }
}
