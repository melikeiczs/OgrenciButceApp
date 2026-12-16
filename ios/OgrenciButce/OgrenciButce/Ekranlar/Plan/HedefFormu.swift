import SwiftUI

// Yeni birikim hedefi
struct HedefFormu: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var kapat

    @State private var ad = ""
    @State private var tutarMetni = ""
    @State private var tarihVar = true
    @State private var tarih = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var hata: String?
    @State private var kaydediliyor = false

    private var tutar: Double? { Format.sayiOku(tutarMetni) }
    private var temizAd: String { ad.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Hedefin adı (örn. Yeni laptop)", text: $ad)
                    HStack {
                        Text("Tutar")
                        Spacer()
                        TextField("0", text: $tutarMetni)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                        Text("₺").foregroundStyle(Tema.ikincil)
                    }
                }
                .temaSatiri()

                Section {
                    Toggle("Hedef tarihi", isOn: $tarihVar.animation())
                        .tint(Tema.ana)
                    if tarihVar {
                        DatePicker("Tarih", selection: $tarih, in: Date()..., displayedComponents: .date)
                            .environment(\.locale, Locale(identifier: "tr_TR"))
                    }
                } footer: {
                    Text("Tarih koyarsan ayda ne kadar ayırman gerektiğini hesaplarız.")
                }
                .temaSatiri()

                if let hata {
                    Section { HataMesaji(metin: hata) }.seffafSatir()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .navigationTitle("Yeni hedef")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { kapat() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: kaydet)
                        .fontWeight(.semibold)
                        .disabled(temizAd.isEmpty || (tutar ?? 0) <= 0 || kaydediliyor)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func kaydet() {
        guard let tutar, tutar > 0, !temizAd.isEmpty else { return }
        kaydediliyor = true
        Task {
            do {
                let _: Hedef = try await APIClient.shared.getir(
                    "hedefler", metot: "POST",
                    govde: HedefIstegi(ad: temizAd, hedefTutar: tutar,
                                       hedefTarihi: tarihVar ? Format.apiTarih(tarih) : nil))
                durum.veriDegisti()
                kapat()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }
}
