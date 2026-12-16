import SwiftUI

// Hedefe para ekleme (tasarımda P13).
// API'de sp_hedefe_para_ekle prosedürü çalışır: hedefin biriken tutarı artar,
// seçilen hesaptan aynı tutarda "Birikim" gideri düşülür (tek transaction).
struct ParaEkleFormu: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var kapat

    let hedef: Hedef

    @State private var tutarMetni = ""
    @State private var hesaplar: [Hesap] = []
    @State private var hesapId: Int?
    @State private var hata: String?
    @State private var kaydediliyor = false
    @State private var eklendi = false

    private let hizliTutarlar: [Double] = [100, 250, 500, 1000]
    private var tutar: Double? { Format.sayiOku(tutarMetni) }
    private var secilenHesap: Hesap? { hesaplar.first(where: { $0.hesapId == hesapId }) }

    private var yeniYuzde: Int {
        guard hedef.hedefTutar > 0 else { return 0 }
        return Int(((hedef.birikenTutar + (tutar ?? 0)) / hedef.hedefTutar * 100).rounded())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(hedef.ad).fontWeight(.semibold)
                            Spacer()
                            Text("\(Format.kisaPara(hedef.birikenTutar)) / \(Format.kisaPara(hedef.hedefTutar))")
                                .foregroundStyle(Tema.ikincil)
                                .monospacedDigit()
                        }
                        .font(.subheadline)
                        IlerlemeCubugu(oran: hedef.yuzde / 100, yukseklik: 4)
                    }
                    .padding(.vertical, 4)
                }
                .temaSatiri()

                Section {
                    VStack(spacing: 12) {
                        Text("Eklenecek tutar").font(.footnote).foregroundStyle(Tema.ikincil)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            TextField("0", text: $tutarMetni)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .fixedSize()
                            Text("₺").foregroundStyle(Tema.ikincil)
                        }
                        .font(.system(size: 48, weight: .bold))
                        .monospacedDigit()

                        HStack(spacing: 8) {
                            ForEach(hizliTutarlar, id: \.self) { t in
                                let secili = tutar == t
                                Button {
                                    tutarMetni = Format.duzenlemeMetni(t)
                                } label: {
                                    Text(Format.kisaPara(t).replacingOccurrences(of: " ₺", with: ""))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(secili ? .white : Tema.yazi)
                                        .frame(maxWidth: .infinity, minHeight: 36)
                                        .background(secili ? Tema.ana : Tema.kart, in: Capsule())
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .seffafSatir()

                Section {
                    ForEach(hesaplar) { h in
                        Button {
                            hesapId = h.hesapId
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(h.ad).foregroundStyle(Tema.yazi)
                                    Text(Format.para(h.bakiye))
                                        .font(.footnote)
                                        .foregroundStyle(Tema.ikincil)
                                        .monospacedDigit()
                                }
                                Spacer()
                                if h.hesapId == hesapId {
                                    Image(systemName: "checkmark")
                                        .fontWeight(.semibold)
                                        .foregroundStyle(Tema.ana)
                                }
                            }
                        }
                        .accessibilityAddTraits(h.hesapId == hesapId ? .isSelected : [])
                    }
                } header: {
                    Text("Hangi hesaptan?")
                } footer: {
                    if let secilenHesap, let tutar, tutar > 0 {
                        Text("\(secilenHesap.ad) hesabından \(Format.kisaPara(tutar)) düşülür ve “Birikim” gideri olarak kaydedilir. Hedefin %\(yeniYuzde)'ye çıkar.")
                    }
                }
                .temaSatiri()

                if let hata {
                    Section { HataMesaji(metin: hata) }.seffafSatir()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .navigationTitle("Hedefe para ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { kapat() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ekle", action: ekle)
                        .fontWeight(.semibold)
                        .disabled(hesapId == nil || (tutar ?? 0) <= 0 || kaydediliyor)
                }
            }
            .task {
                hesaplar = (try? await APIClient.shared.getir("hesaplar")) ?? []
                // Bakiyesi en yüksek hesap seçili gelsin
                hesapId = hesaplar.max(by: { $0.bakiye < $1.bakiye })?.hesapId
            }
            .sensoryFeedback(.success, trigger: eklendi)
        }
        .presentationDragIndicator(.visible)
    }

    private func ekle() {
        guard let hesapId, let tutar, tutar > 0 else { return }
        kaydediliyor = true
        Task {
            do {
                let _: Hedef = try await APIClient.shared.getir(
                    "hedefler/\(hedef.hedefId)/ekle", metot: "POST",
                    govde: ParaEkleIstegi(hesapId: hesapId, tutar: tutar))
                eklendi = true
                durum.veriDegisti()
                kapat()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }
}
