import SwiftUI

// Plan sekmesi (tasarımda P11 ve P12): üstte Bütçeler / Hedefler seçici.
// Sağ üstteki + seçili bölüme göre bütçe ya da hedef ekler.
struct PlanEkrani: View {
    enum Bolum: Hashable { case butceler, hedefler }

    @Environment(AppState.self) private var durum
    @State private var bolum: Bolum = .butceler

    @State private var yil = Format.buAy().yil
    @State private var ay = Format.buAy().ay
    @State private var butceler: [Butce] = []
    @State private var hedefler: [Hedef] = []
    @State private var yuklendi = false

    @State private var butceEkle = false
    @State private var hedefEkle = false
    @State private var paraEklenecek: Hedef?
    @State private var hata: String?

    var body: some View {
        List {
            Section {
                SayfaBasligi(baslik: "Plan") {
                    EkleDugmesi(etiket: bolum == .butceler ? "Bütçe ekle" : "Hedef ekle") {
                        if bolum == .butceler { butceEkle = true } else { hedefEkle = true }
                    }
                }
                .seffafSatir()

                Picker("Bölüm", selection: $bolum) {
                    Text("Bütçeler").tag(Bolum.butceler)
                    Text("Hedefler").tag(Bolum.hedefler)
                }
                .pickerStyle(.segmented)
                .seffafSatir()
            }

            switch bolum {
            case .butceler: butceBolumu
            case .hedefler: hedefBolumu
            }
        }
        .temaListesi()
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(yil)-\(ay)-\(durum.degisiklik)") { await yukle() }
        .sheet(isPresented: $butceEkle) {
            ButceFormu(yil: yil, ay: ay, mevcut: butceler).environment(durum)
        }
        .sheet(isPresented: $hedefEkle) {
            HedefFormu().environment(durum)
        }
        .sheet(item: $paraEklenecek) { hedef in
            ParaEkleFormu(hedef: hedef).environment(durum)
        }
        .hataUyarisi($hata)
    }

    // MARK: Bütçeler

    @ViewBuilder
    private var butceBolumu: some View {
        Section {
            AyDegistirici(yil: $yil, ay: $ay)
                .seffafSatir()
        }

        if yuklendi && butceler.isEmpty {
            Section {
                BosDurum(baslik: "Bu ay için bütçe yok",
                         aciklama: "Yemek, ulaşım gibi kategorilere aylık sınır koy; aşmak üzereyken haber verelim.")
            }
            .temaSatiri()
        } else if !butceler.isEmpty {
            Section {
                butceOzeti
            }
            .temaSatiri()

            Section {
                ForEach(butceler) { b in
                    ButceSatiri(butce: b)
                        .swipeActions {
                            Button(role: .destructive) {
                                sil("butceler/\(b.butceId)")
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                            .tint(Tema.tehlike)
                        }
                }
            } footer: {
                Text("Silmek için satırı sola kaydır. Aynı kategoriye yeniden bütçe eklersen sınır güncellenir.")
            }
            .temaSatiri()
        }
    }

    private var butceOzeti: some View {
        let limit = butceler.reduce(0) { $0 + $1.limitTutar }
        let harcanan = butceler.reduce(0) { $0 + $1.harcanan }
        let simdi = Format.buAy()
        let buAy = yil == simdi.yil && ay == simdi.ay
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(Format.ayAdi(yil: yil, ay: ay)) bütçesi")
                    .font(.subheadline)
                    .foregroundStyle(Tema.ikincil)
                Spacer()
                if buAy {
                    Text("\(Format.ayinKalanGunu()) gün kaldı")
                        .font(.footnote)
                        .foregroundStyle(Tema.ikincil)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Format.kisaPara(harcanan))
                    .font(.system(size: 28, weight: .bold))
                    .monospacedDigit()
                Text("/ \(Format.kisaPara(limit))")
                    .foregroundStyle(Tema.ikincil)
                    .monospacedDigit()
            }
            IlerlemeCubugu(oran: limit > 0 ? harcanan / limit : 0,
                           renk: harcanan > limit ? Tema.tehlike : Tema.ana)
        }
        .padding(.vertical, 6)
    }

    // MARK: Hedefler

    @ViewBuilder
    private var hedefBolumu: some View {
        let aktif = hedefler.filter { !$0.tamamlandi }
        let biten = hedefler.filter { $0.tamamlandi }

        if yuklendi && hedefler.isEmpty {
            Section {
                BosDurum(baslik: "Henüz hedefin yok",
                         aciklama: "Yeni bir laptop, yaz tatili… Bir hedef ekle, kuruş kuruş biriktir.",
                         sincap: true)
            }
            .temaSatiri()
        }

        ForEach(aktif) { hedef in
            Section {
                HedefKarti(hedef: hedef) { paraEklenecek = hedef }
                    .swipeActions {
                        Button(role: .destructive) {
                            sil("hedefler/\(hedef.hedefId)")
                        } label: {
                            Label("Sil", systemImage: "trash")
                        }
                        .tint(Tema.tehlike)
                    }
            }
            .temaSatiri()
        }

        if !biten.isEmpty {
            Section("Tamamlananlar") {
                ForEach(biten) { hedef in
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Tema.ana, in: Circle())
                        Text(hedef.ad)
                        Spacer()
                        Text(Format.kisaPara(hedef.hedefTutar))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            sil("hedefler/\(hedef.hedefId)")
                        } label: {
                            Label("Sil", systemImage: "trash")
                        }
                        .tint(Tema.tehlike)
                    }
                }
            }
            .temaSatiri()
        }
    }

    // MARK: Veri

    private func yukle() async {
        do {
            butceler = try await APIClient.shared.getir("butceler", sorgu: ["yil": "\(yil)", "ay": "\(ay)"])
            hedefler = try await APIClient.shared.getir("hedefler")
        } catch {
            hata = error.localizedDescription
        }
        yuklendi = true
    }

    private func sil(_ yol: String) {
        Task {
            do {
                try await APIClient.shared.calistir(yol, metot: "DELETE")
                durum.veriDegisti()
            } catch {
                hata = error.localizedDescription
            }
        }
    }
}

// MARK: - Bütçe satırı

private struct ButceSatiri: View {
    let butce: Butce

    private var durumMetni: String {
        if butce.asildi { return "\(Format.kisaPara(-butce.kalan)) aşıldı" }
        if butce.kalan <= 0 { return "Doldu" }
        return "\(Format.kisaPara(butce.kalan)) kaldı"
    }

    var body: some View {
        HStack(spacing: 12) {
            SimgeKutusu(sembol: Format.sembol(butce.ikon))
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(butce.kategoriAdi).foregroundStyle(Tema.yazi)
                    Spacer()
                    Text(durumMetni)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(butce.asildi ? Tema.tehlike : Tema.yazi)
                }
                IlerlemeCubugu(oran: butce.yuzde / 100,
                               renk: butce.asildi ? Tema.tehlike : Tema.ana,
                               yukseklik: 4)
                Text("\(Format.kisaPara(butce.harcanan)) / \(Format.kisaPara(butce.limitTutar))")
                    .font(.footnote)
                    .foregroundStyle(Tema.ikincil)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Hedef kartı

private struct HedefKarti: View {
    let hedef: Hedef
    let paraEkle: () -> Void

    // Hedef tarihine kadar ayda ne kadar ayırmalı?
    private var ipucu: String? {
        guard let metin = hedef.hedefTarihi, let tarih = Format.tarih(metin) else { return nil }
        let ay = max(1, Calendar.current.dateComponents([.month], from: Date(), to: tarih).month ?? 1)
        let kalan = max(0, hedef.hedefTutar - hedef.birikenTutar)
        return "Ayda \(Format.kisaPara((kalan / Double(ay)).rounded(.up))) ayırırsan zamanında biter."
    }

    private var tarihMetni: String {
        guard let metin = hedef.hedefTarihi, let tarih = Format.tarih(metin) else { return "Tarih yok" }
        return "Hedef: " + tarih.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "tr_TR")))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SimgeKutusu(sembol: "target", boyut: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hedef.ad).font(.body.weight(.semibold))
                    Text(tarihMetni).font(.footnote).foregroundStyle(Tema.ikincil)
                }
                Spacer()
                Text("%\(Int(hedef.yuzde.rounded()))")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Tema.ana)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Format.kisaPara(hedef.birikenTutar))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Text("/ \(Format.kisaPara(hedef.hedefTutar))")
                        .foregroundStyle(Tema.ikincil)
                        .monospacedDigit()
                }
                IlerlemeCubugu(oran: hedef.yuzde / 100)
            }

            HStack(spacing: 12) {
                if let ipucu {
                    Text(ipucu)
                        .font(.footnote)
                        .foregroundStyle(Tema.ikincil)
                }
                Spacer(minLength: 0)
                Button("Para ekle", action: paraEkle)
                    .buttonStyle(.borderless)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tema.baslik)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Tema.ikonZemin, in: RoundedRectangle(cornerRadius: Tema.dugmeKose))
            }
        }
        .padding(.vertical, 8)
    }
}
