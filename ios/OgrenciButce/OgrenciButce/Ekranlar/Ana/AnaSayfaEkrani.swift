import SwiftUI

// Ana Sayfa (tasarımda P6): günlük harcama limiti, bu ayın özeti,
// aşılan bütçe uyarısı ve son işlemler.
struct AnaSayfaEkrani: View {
    @Environment(AppState.self) private var durum
    let planaGit: () -> Void

    @State private var ozet: Ozet?
    @State private var butceler: [Butce] = []
    @State private var hata: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                baslik

                if let ozet {
                    limitKarti(ozet)
                    if let uyari = butceUyarisi { uyariSatiri(uyari) }
                    sonIslemler(ozet.sonIslemler)
                } else if hata == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 48)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .background(Tema.zemin)
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await yukle() }
        .task(id: durum.degisiklik) { await yukle() }
        .hataUyarisi($hata)
    }

    // MARK: Başlık: tarih, "Merhaba, Ad", profil fotoğrafı

    private var baslik: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "tr_TR")))
                        .uppercased(with: Locale(identifier: "tr_TR")))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.ikincil)
                Text("Merhaba, \(durum.kullanici?.ad ?? "")")
                    .font(Tema.baslikFontu(30))
                    .foregroundStyle(Tema.baslik)
            }
            Spacer()
            NavigationLink(value: Rota.profil) {
                ProfilAvatari(foto: durum.profilFoto, basHarf: durum.kullanici?.basHarf ?? "?", boyut: 44)
            }
            .accessibilityLabel("Profil")
        }
        .padding(.top, 16)
    }

    // MARK: Günlük limit kartı

    private func limitKarti(_ ozet: Ozet) -> some View {
        let gelir = durum.kullanici?.aylikGelirTahmini ?? ozet.toplamGelir
        let kalan = gelir - ozet.toplamGider
        let gun = Format.ayinKalanGunu()
        let gunluk = max(0, kalan) / Double(gun)
        let oran = gelir > 0 ? ozet.toplamGider / gelir : 0

        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Bugün harcayabileceğin")
                    .font(.subheadline)
                    .foregroundStyle(Tema.ikincil)
                Text(Format.para(gunluk))
                    .font(.system(size: 40, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.yazi)
                    .contentTransition(.numericText())
                Text(gelir > 0
                     ? "Ay sonuna \(gun) gün · \(Format.kisaPara(max(0, kalan))) harcanabilir"
                     : "Aylık gelirini Ben › Profil'den girersen günlük limitin hesaplanır.")
                    .font(.footnote)
                    .foregroundStyle(Tema.ikincil)
            }

            if gelir > 0 {
                IlerlemeCubugu(oran: oran, renk: oran > 1 ? Tema.tehlike : Tema.ana)
            }

            HStack(spacing: 0) {
                ozetSutunu("Gelir", Format.kisaPara(ozet.toplamGelir), renk: Tema.yazi)
                Divider().overlay(Tema.ayirac).padding(.trailing, 12)
                ozetSutunu("Gider", Format.kisaPara(ozet.toplamGider), renk: Tema.yazi)
                Divider().overlay(Tema.ayirac).padding(.trailing, 12)
                ozetSutunu("Net", (ozet.net >= 0 ? "+" : "−") + Format.kisaPara(abs(ozet.net)),
                           renk: ozet.net >= 0 ? Tema.ana : Tema.tehlike)
            }
            .padding(.top, 16)
            .overlay(alignment: .top) { Rectangle().fill(Tema.ayirac).frame(height: 0.5) }
            .fixedSize(horizontal: false, vertical: true)
        }
        .kart()
    }

    private func ozetSutunu(_ ad: String, _ deger: String, renk: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(ad).font(.footnote).foregroundStyle(Tema.ikincil)
            Text(deger)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(renk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Bütçe uyarısı

    private var butceUyarisi: Butce? {
        butceler.first(where: { $0.durum == "asildi" }) ?? butceler.first(where: { $0.durum == "yaklasti" })
    }

    private func uyariSatiri(_ b: Butce) -> some View {
        Button(action: planaGit) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(b.asildi ? Tema.tehlike : Tema.ana)
                    .frame(width: 32, height: 32)
                    .background((b.asildi ? Color(hex: 0xF3DDD0) : Tema.ikonZemin),
                                in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 1) {
                    Text(b.asildi ? "\(b.kategoriAdi) bütçesi aşıldı" : "\(b.kategoriAdi) bütçesi dolmak üzere")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Tema.yazi)
                    Text("\(Format.kisaPara(b.harcanan)) / \(Format.kisaPara(b.limitTutar)) · Bütçelere git")
                        .font(.footnote)
                        .foregroundStyle(Tema.ikincil)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(hex: 0xB9A797))
            }
            .kart(ic: 12)
        }
        .buttonStyle(.plain)
    }

    // MARK: Son işlemler

    private func sonIslemler(_ islemler: [Islem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Son işlemler")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Tema.yazi)
                Spacer()
                NavigationLink("Tümü", value: Rota.islemler)
            }
            .padding(.horizontal, 4)

            if islemler.isEmpty {
                BosDurum(baslik: "Henüz işlem yok",
                         aciklama: "İlk harcamanı ya da gelirini alttaki + ile ekle.",
                         sincap: true)
                    .kart()
            } else {
                VStack(spacing: 0) {
                    ForEach(islemler) { islem in
                        NavigationLink(value: Rota.islemDetay(islem)) {
                            IslemSatiri(islem: islem)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        if islem.id != islemler.last?.id {
                            Rectangle().fill(Tema.ayirac).frame(height: 0.5).padding(.leading, 64)
                        }
                    }
                }
                .background(Tema.kart, in: RoundedRectangle(cornerRadius: Tema.kartKose))
            }
        }
    }

    // MARK: Veri

    private func yukle() async {
        let simdi = Format.buAy()
        let sorgu = ["yil": "\(simdi.yil)", "ay": "\(simdi.ay)"]
        do {
            ozet = try await APIClient.shared.getir("raporlar/ozet", sorgu: sorgu)
            butceler = (try? await APIClient.shared.getir("butceler", sorgu: sorgu)) ?? []
        } catch {
            hata = error.localizedDescription
        }
    }
}
