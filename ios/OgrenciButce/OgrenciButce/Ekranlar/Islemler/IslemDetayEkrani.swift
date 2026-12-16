import SwiftUI

// Bir işlemin ayrıntısı (tasarımda P9): bilgiler, kategorinin bu ayki bütçesi,
// sağ üstte Düzenle, altta Sil.
struct IslemDetayEkrani: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var geri

    @State private var islem: Islem
    @State private var butce: Butce?
    @State private var duzenleniyor = false
    @State private var silSor = false
    @State private var hata: String?

    init(islem: Islem) {
        _islem = State(initialValue: islem)
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    SimgeKutusu(sembol: Format.sembol(islem.ikon), boyut: 64)
                    Text(islem.baslik)
                        .font(.body)
                        .foregroundStyle(Tema.ikincil)
                        .padding(.top, 4)
                    Text(Format.isaretliPara(islem.tutar, gelir: islem.gelirMi))
                        .font(.system(size: 40, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(islem.gelirMi ? Tema.ana : Tema.yazi)
                    Text("\(islem.gelirMi ? "Gelir" : "Gider") · \(uzunTarih)")
                        .font(.footnote)
                        .foregroundStyle(Tema.ikincil)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .seffafSatir()

            Section {
                LabeledContent("Kategori", value: islem.kategoriAdi)
                LabeledContent("Hesap", value: islem.hesapAdi)
                LabeledContent("Tarih", value: uzunTarih)
                LabeledContent("Açıklama", value: islem.aciklama ?? "—")
            }
            .temaSatiri()

            if let butce {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("\(butce.kategoriAdi) bütçesi · \(Format.ayAdi(yil: butce.yil, ay: butce.ay))")
                            Spacer()
                            Text("\(Format.kisaPara(butce.harcanan)) / \(Format.kisaPara(butce.limitTutar))")
                                .fontWeight(.semibold)
                                .monospacedDigit()
                        }
                        .font(.subheadline)
                        IlerlemeCubugu(oran: butce.yuzde / 100, renk: butce.asildi ? Tema.tehlike : Tema.ana)
                    }
                    .padding(.vertical, 6)
                }
                .temaSatiri()
            }

            Section {
                Button("İşlemi sil", role: .destructive) { silSor = true }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Tema.tehlike)
            }
            .temaSatiri()
        }
        .temaListesi()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Düzenle") { duzenleniyor = true }
        }
        .sheet(isPresented: $duzenleniyor) {
            IslemFormu(duzenlenen: islem).environment(durum)
        }
        .confirmationDialog("İşlem silinsin mi?", isPresented: $silSor, titleVisibility: .visible) {
            Button("Sil", role: .destructive, action: sil)
        } message: {
            Text("Hesap bakiyesi de buna göre güncellenir.")
        }
        .task(id: durum.degisiklik) { await yenile() }
        .hataUyarisi($hata)
    }

    private var uzunTarih: String {
        guard let t = Format.tarih(islem.islemTarihi) else { return islem.islemTarihi }
        return t.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))
    }

    // Düzenlemeden sonra güncel halini ve bütçe durumunu getir
    private func yenile() async {
        if let guncel: Islem = try? await APIClient.shared.getir("islemler/\(islem.islemId)") {
            islem = guncel
        }
        guard islem.tur == "gider", let t = Format.tarih(islem.islemTarihi) else {
            butce = nil
            return
        }
        let c = Calendar.current.dateComponents([.year, .month], from: t)
        let liste: [Butce] = (try? await APIClient.shared.getir(
            "butceler", sorgu: ["yil": "\(c.year ?? 0)", "ay": "\(c.month ?? 0)"])) ?? []
        butce = liste.first(where: { $0.kategoriId == islem.kategoriId })
    }

    private func sil() {
        Task {
            do {
                try await APIClient.shared.calistir("islemler/\(islem.islemId)", metot: "DELETE")
                durum.veriDegisti()
                geri()
            } catch {
                hata = error.localizedDescription
            }
        }
    }
}
