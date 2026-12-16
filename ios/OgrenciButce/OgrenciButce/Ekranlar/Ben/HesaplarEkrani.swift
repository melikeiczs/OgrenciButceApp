import SwiftUI

// Hesaplar (tasarımda P16): toplam bakiye, hesap listesi, yeni hesap.
// Bakiyeler veritabanındaki trigger'larla otomatik güncellenir.
struct HesaplarEkrani: View {
    @Environment(AppState.self) private var durum

    @State private var hesaplar: [Hesap] = []
    @State private var yeniHesap = false
    @State private var hata: String?

    private var toplam: Double { hesaplar.reduce(0) { $0 + $1.bakiye } }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Toplam bakiye").font(.subheadline).foregroundStyle(Tema.ikincil)
                    Text(Format.para(toplam))
                        .font(.system(size: 34, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(toplam < 0 ? Tema.tehlike : Tema.yazi)
                }
                .padding(.vertical, 6)
            }
            .temaSatiri()

            Section {
                ForEach(hesaplar) { h in
                    HStack(spacing: 12) {
                        SimgeKutusu(sembol: Format.hesapSembolu(h.tur), boyut: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(h.ad).foregroundStyle(Tema.yazi)
                            Text(Format.hesapTuruAdi(h.tur)).font(.footnote).foregroundStyle(Tema.ikincil)
                        }
                        Spacer()
                        Text(Format.para(h.bakiye))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .foregroundStyle(h.bakiye < 0 ? Tema.tehlike : Tema.yazi)
                    }
                    .padding(.vertical, 4)
                    .swipeActions {
                        Button(role: .destructive) {
                            sil(h)
                        } label: {
                            Label("Sil", systemImage: "trash")
                        }
                        .tint(Tema.tehlike)
                    }
                }
            } footer: {
                Text("Bakiyeler işlemlerden otomatik hesaplanır. İçinde işlem olan bir hesap silinemez; önce o işlemleri silmen gerekir.")
            }
            .temaSatiri()
        }
        .temaListesi()
        .navigationTitle("Hesaplar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { yeniHesap = true } label: { Image(systemName: "plus") }
                .accessibilityLabel("Hesap ekle")
        }
        .task(id: durum.degisiklik) {
            do {
                hesaplar = try await APIClient.shared.getir("hesaplar")
            } catch {
                hata = error.localizedDescription
            }
        }
        .sheet(isPresented: $yeniHesap) {
            HesapFormu().environment(durum)
        }
        .hataUyarisi($hata)
    }

    private func sil(_ h: Hesap) {
        Task {
            do {
                try await APIClient.shared.calistir("hesaplar/\(h.hesapId)", metot: "DELETE")
                durum.veriDegisti()
            } catch {
                hata = error.localizedDescription
            }
        }
    }
}

// Yeni hesap formu
private struct HesapFormu: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var kapat

    @State private var ad = ""
    @State private var tur = "banka"
    @State private var bakiyeMetni = ""
    @State private var hata: String?
    @State private var kaydediliyor = false

    private let turler = ["nakit", "banka", "kredi_karti", "diger"]
    private var temizAd: String { ad.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Hesap adı (örn. Ziraat, Bonus Kart)", text: $ad)
                    Picker("Tür", selection: $tur) {
                        ForEach(turler, id: \.self) { t in
                            Label(Format.hesapTuruAdi(t), systemImage: Format.hesapSembolu(t)).tag(t)
                        }
                    }
                    HStack {
                        Text("Başlangıç bakiyesi")
                        Spacer()
                        TextField("0", text: $bakiyeMetni)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(maxWidth: 120)
                        Text("₺").foregroundStyle(Tema.ikincil)
                    }
                } footer: {
                    Text("Hesaptaki bugünkü tutar. Sonra girdiğin işlemlerle kendiliğinden değişir.")
                }
                .temaSatiri()

                if let hata {
                    Section { HataMesaji(metin: hata) }.seffafSatir()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Tema.zemin)
            .navigationTitle("Yeni hesap")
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func kaydet() {
        let bakiye = Format.sayiOku(bakiyeMetni) ?? 0
        if !bakiyeMetni.isEmpty && Format.sayiOku(bakiyeMetni) == nil {
            hata = "Geçerli bir tutar yaz."
            return
        }
        kaydediliyor = true
        Task {
            do {
                let _: Hesap = try await APIClient.shared.getir(
                    "hesaplar", metot: "POST",
                    govde: HesapIstegi(ad: temizAd, tur: tur, baslangicBakiye: bakiye))
                durum.veriDegisti()
                kapat()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }
}
