import SwiftUI

// Kayıttan sonraki 3 adımlı sihirbaz (tasarımda P5).
// Hepsi tek seferde POST /api/kurulum ile gönderilir (stored procedure: sp_ilk_kurulum).
// 1) Aylık gelir  2) Nakit ve banka bakiyesi  3) İlk birikim hedefi (isteğe bağlı)
struct KurulumEkrani: View {
    @Environment(AppState.self) private var durum

    @State private var adim = 1
    private let adimSayisi = 3

    @State private var aylikGelir = ""
    @State private var nakit = ""
    @State private var bankaAdi = ""
    @State private var bankaBakiye = ""
    @State private var hedefAdi = ""
    @State private var hedefTutar = ""
    @State private var hedefTarihVar = false
    @State private var hedefTarihi = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()

    @State private var hata: String?
    @State private var yukleniyor = false

    var body: some View {
        VStack(spacing: 0) {
            ustSerit
                .padding(.horizontal, 16)
                .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    switch adim {
                    case 1: gelirAdimi
                    case 2: hesapAdimi
                    default: hedefAdimi
                    }
                    if let hata { HataMesaji(metin: hata) }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button(adim == adimSayisi ? "Bitir" : "Devam et", action: ileri)
                    .buttonStyle(AnaDugmeStili(yukleniyor: yukleniyor))
                    .disabled(yukleniyor)
                Button("Şimdilik atla") { gonder(KurulumIstegi()) }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .disabled(yukleniyor)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(Tema.zemin)
        }
        .background(Tema.zemin)
        .animation(.easeInOut(duration: 0.2), value: adim)
    }

    // Geri oku + 3 parçalı ilerleme çizgisi + "2 / 3"
    private var ustSerit: some View {
        HStack(spacing: 12) {
            Button {
                hata = nil
                adim -= 1
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .opacity(adim > 1 ? 1 : 0)
            .disabled(adim == 1)
            .accessibilityLabel("Geri")

            HStack(spacing: 6) {
                ForEach(1...adimSayisi, id: \.self) { i in
                    Capsule()
                        .fill(i <= adim ? Tema.ana : Tema.ayirac)
                        .frame(height: 4)
                }
            }

            Text("\(adim) / \(adimSayisi)")
                .font(.footnote)
                .foregroundStyle(Tema.ikincil)
                .monospacedDigit()
                .frame(width: 36, alignment: .trailing)
        }
    }

    // MARK: Adımlar

    private var gelirAdimi: some View {
        VStack(alignment: .leading, spacing: 24) {
            BaslikBlogu(baslik: "Ayda ne kadar paran oluyor?",
                        aciklama: "Burs, KYK, aile desteği ve iş gelirlerinin toplamı. Günlük harcama limitin buna göre hesaplanır.")
            FormGrubu {
                TutarAlani(etiket: "Aylık gelir", metin: $aylikGelir, sonAlan: true)
            }
        }
    }

    private var hesapAdimi: some View {
        VStack(alignment: .leading, spacing: 24) {
            BaslikBlogu(baslik: "Paran nerede duruyor?",
                        aciklama: "Bugünkü tutarları yaz. Bakiyeler, işlem girdikçe kendiliğinden güncellenir.")
            VStack(spacing: 6) {
                FormGrubu {
                    TutarAlani(etiket: "Nakit", metin: $nakit)
                    EtiketliAlan(etiket: "Banka adı", metin: $bankaAdi, ornek: "Örn. Ziraat",
                                 buyukHarf: .words)
                    TutarAlani(etiket: "Banka bakiyesi", metin: $bankaBakiye, sonAlan: true)
                }
                DipNot("Toplam: \(Format.para(toplamBakiye)). Başka hesapları (kredi kartı gibi) sonra Ben › Hesaplar'dan ekleyebilirsin.")
            }
        }
    }

    private var hedefAdimi: some View {
        VStack(alignment: .leading, spacing: 24) {
            BaslikBlogu(baslik: "Bir hedefin var mı?",
                        aciklama: "Yeni bir laptop, yaz tatili… İstersen şimdi ekle, istersen sonra.")
            FormGrubu {
                EtiketliAlan(etiket: "Hedef", metin: $hedefAdi, ornek: "Örn. Yeni laptop", buyukHarf: .sentences)
                TutarAlani(etiket: "Tutar", metin: $hedefTutar)
                Toggle("Hedef tarihi", isOn: $hedefTarihVar.animation())
                    .tint(Tema.ana)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                if hedefTarihVar {
                    DatePicker("Tarih", selection: $hedefTarihi, in: Date()..., displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "tr_TR"))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                }
            }
        }
    }

    // MARK: İşlemler

    private var toplamBakiye: Double {
        (Format.sayiOku(nakit) ?? 0) + (Format.sayiOku(bankaBakiye) ?? 0)
    }

    private func ileri() {
        hata = nil
        switch adim {
        case 1:
            if !aylikGelir.isEmpty && Format.sayiOku(aylikGelir) == nil {
                hata = "Geçerli bir tutar yaz. Örn. 6.500"
                return
            }
        case 2:
            if (!nakit.isEmpty && Format.sayiOku(nakit) == nil) ||
               (!bankaBakiye.isEmpty && Format.sayiOku(bankaBakiye) == nil) {
                hata = "Tutarları kontrol et."
                return
            }
            if !bankaBakiye.isEmpty && bankaAdi.trimmingCharacters(in: .whitespaces).isEmpty {
                hata = "Banka bakiyesi için banka adını da yaz."
                return
            }
        default:
            break
        }

        if adim < adimSayisi {
            adim += 1
        } else {
            gonder(istekHazirla())
        }
    }

    private func istekHazirla() -> KurulumIstegi {
        var istek = KurulumIstegi()
        istek.aylikGelir = Format.sayiOku(aylikGelir)
        istek.nakitBakiye = Format.sayiOku(nakit)

        let banka = bankaAdi.trimmingCharacters(in: .whitespaces)
        if !banka.isEmpty {
            istek.bankaAdi = banka
            istek.bankaBakiye = Format.sayiOku(bankaBakiye) ?? 0
        }

        let hedef = hedefAdi.trimmingCharacters(in: .whitespaces)
        if !hedef.isEmpty, let tutar = Format.sayiOku(hedefTutar), tutar > 0 {
            istek.hedef = .init(ad: hedef, tutar: tutar,
                                tarih: hedefTarihVar ? Format.apiTarih(hedefTarihi) : nil)
        }
        return istek
    }

    private func gonder(_ istek: KurulumIstegi) {
        yukleniyor = true
        Task {
            do {
                try await durum.kurulumuTamamla(istek)
            } catch {
                hata = error.localizedDescription
            }
            yukleniyor = false
        }
    }
}
