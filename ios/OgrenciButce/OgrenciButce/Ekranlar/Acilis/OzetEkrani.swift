import SwiftUI

/// Özet sekmesi: bakiye kartı, kısayollar, bu ayki harcama dağılımı ve son işlemler
struct OzetEkrani: View {
    @Environment(AppState.self) private var app

    /// "Gelir ekle" / "Gider ekle" kısayolları (+) formunu bu türle açar
    var islemEkle: (IslemTuru) -> Void = { _ in }
    /// "Hedefler", "Detay" gibi bağlantılar başka sekmeye geçirir
    var sekmeAc: (Sekme) -> Void = { _ in }

    @State private var donem = Donem.simdi
    @State private var ozet: Ozet?
    @State private var dagilim: [KategoriToplam] = []
    @State private var hedefler: [Hedef] = []
    @State private var hata: String?

    /// Ay değişince ya da bir işlem eklenince (veriSurumu artınca) veriler yeniden yüklenir
    private struct YuklemeAnahtari: Hashable {
        let donem: Donem
        let surum: Int
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ustBolum
                bakiyeKarti
                kisayollar

                if let hata {
                    HataKutusu(mesaj: hata)
                }

                if let ozet {
                    if ozet.sonIslemler.isEmpty {
                        bosDurum
                        if let hedef = hedefler.first {
                            hedefKarti(hedef)
                        }
                    } else {
                        harcamaKarti
                        sonIslemler(ozet.sonIslemler)
                    }
                } else if hata == nil {
                    ProgressView().padding(.top, 30)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .temaZemin()
        .refreshable { await yukle() }
        .task(id: YuklemeAnahtari(donem: donem, surum: app.veriSurumu)) {
            await yukle()
        }
    }

    // MARK: - Üst kısım: avatar, selam, ay seçici

    private var ustBolum: some View {
        HStack(spacing: 12) {
            ProfilAvatari(foto: app.profilFoto, basHarfler: app.kullanici?.basHarfler ?? "", boyut: 44)

            VStack(alignment: .leading, spacing: 1) {
                Text(selam)
                    .font(.footnote)
                    .foregroundStyle(Tema.yaziSoluk)
                Text(app.kullanici?.tamAd ?? "")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                    .lineLimit(1)
            }
            Spacer()

            // Takvim düğmesi: son 12 aydan birini seçtirir
            Menu {
                ForEach(0..<12, id: \.self) { i in
                    let d = Donem.simdi.kaydir(-i)
                    Button {
                        donem = d
                    } label: {
                        if d == donem {
                            Label(d.baslik, systemImage: "checkmark")
                        } else {
                            Text(d.baslik)
                        }
                    }
                }
            } label: {
                Image(systemName: "calendar")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                    .frame(width: 44, height: 44)
                    .background(Tema.kart, in: Circle())
                    .overlay(Circle().stroke(Tema.kenar, lineWidth: 1))
            }
            .accessibilityLabel("Ay seç")
        }
    }

    /// Saate göre "Günaydın" / "İyi günler" / "İyi akşamlar"
    private var selam: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: return "Günaydın"
        case 12..<18: return "İyi günler"
        default: return "İyi akşamlar"
        }
    }

    // MARK: - Mürdüm bakiye kartı

    private var bakiyeKarti: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Toplam bakiye")
                    .font(.footnote)
                    .foregroundStyle(Tema.kartUstuSoluk)
                Spacer()
                Text(donem.baslik)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.14), in: Capsule())
            }

            Text(Fmt.para(ozet?.toplamBakiye ?? 0))
                .font(.system(size: 38, weight: .bold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            HStack(spacing: 22) {
                kartRakami("Gelir", "+" + Fmt.paraKisa(ozet?.toplamGelir ?? 0), Tema.gelirAcik)
                kartRakami("Gider", "−" + Fmt.paraKisa(ozet?.toplamGider ?? 0), Tema.giderAcik)
            }
        }
        .foregroundStyle(Tema.anaUstu)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.ana, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func kartRakami(_ baslik: String, _ deger: String, _ renk: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(baslik).font(.footnote).foregroundStyle(Tema.kartUstuSoluk)
            Text(deger).font(.system(size: 16, weight: .bold)).foregroundStyle(renk)
        }
    }

    // MARK: - Üç kısayol

    private var kisayollar: some View {
        HStack(spacing: 10) {
            kisayol("Gelir ekle", ikon: "plus", renk: Tema.gelir, zemin: Tema.gelirZemin) {
                islemEkle(.gelir)
            }
            kisayol("Gider ekle", ikon: "minus", renk: Tema.gider, zemin: Tema.giderZemin) {
                islemEkle(.gider)
            }
            kisayol("Hedefler", ikon: "target", renk: Tema.ana, zemin: Tema.lavantaAcik) {
                sekmeAc(.planla)
            }
        }
    }

    private func kisayol(_ baslik: String, ikon: String, renk: Color, zemin: Color,
                         eylem: @escaping () -> Void) -> some View {
        Button(action: eylem) {
            VStack(spacing: 6) {
                Image(systemName: ikon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(renk)
                    .frame(width: 30, height: 30)
                    .background(zemin, in: Circle())
                Text(baslik)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Tema.yazi)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: Tema.Kose.orta, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tema.Kose.orta, style: .continuous)
                    .stroke(Tema.kenar, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bu ayki harcamalar (renkli çubuk + açıklama)

    /// İlk 3 kategori ayrı, kalanlar "Diğer" olarak birleşir
    private var dilimler: [(ad: String, renk: Color, toplam: Double)] {
        var liste = dagilim.prefix(3).map { (ad: $0.kategoriAdi, renk: Color(hex: $0.renk), toplam: $0.toplam) }
        let kalan = dagilim.dropFirst(3).reduce(0) { $0 + $1.toplam }
        if kalan > 0 {
            liste.append((ad: "Diğer", renk: Color(hex: "#B9A6DB"), toplam: kalan))
        }
        return liste
    }

    private var harcamaKarti: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(donem.buAyMi ? "Bu ayki harcamalar" : "\(donem.baslik) harcamaları")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                Spacer()
                Button("Detay") { sekmeAc(.islemler) }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.ana)
            }

            if dilimler.isEmpty {
                Text("Bu ay henüz harcama yok.")
                    .font(.subheadline)
                    .foregroundStyle(Tema.yaziSoluk)
            } else {
                let toplam = dilimler.reduce(0) { $0 + $1.toplam }
                let bosluk: CGFloat = 3

                // Çubuk: her kategori, harcamadaki payı kadar yer kaplar
                GeometryReader { geo in
                    let kullanilabilir = geo.size.width - bosluk * CGFloat(dilimler.count - 1)
                    HStack(spacing: bosluk) {
                        ForEach(dilimler.indices, id: \.self) { i in
                            Rectangle()
                                .fill(dilimler[i].renk)
                                .frame(width: max(4, kullanilabilir * dilimler[i].toplam / toplam))
                        }
                    }
                }
                .frame(height: 12)
                .clipShape(Capsule())

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())],
                          alignment: .leading, spacing: 8) {
                    ForEach(dilimler.indices, id: \.self) { i in
                        HStack(spacing: 7) {
                            Circle().fill(dilimler[i].renk).frame(width: 9, height: 9)
                            Text(dilimler[i].ad).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(Fmt.paraKisa(dilimler[i].toplam)).bold()
                        }
                        .font(.footnote)
                        .foregroundStyle(Tema.yazi)
                    }
                }
            }
        }
        .temaKart(bosluk: 18, kose: 22)
    }

    // MARK: - Son işlemler

    private func sonIslemler(_ islemler: [Islem]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Son işlemler")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tema.yazi)
            ForEach(islemler) { islem in
                IslemSatiri(islem: islem)
                if islem.id != islemler.last?.id {
                    Divider().overlay(Color(hex: "#ECE5F5"))
                }
            }
        }
        .padding(.top, 2)
    }

    // MARK: - Hiç işlem yokken

    private var bosDurum: some View {
        VStack(spacing: 8) {
            Image(systemName: "list.bullet")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Tema.ana)
                .frame(width: 52, height: 52)
                .background(Tema.lavantaAcik, in: Circle())
            Text("Henüz işlem yok")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tema.yazi)
            Text("İlk harcamanı ya da gelirini eklediğinde harcama dağılımın ve son işlemlerin burada görünecek.")
                .font(.subheadline)
                .foregroundStyle(Tema.yaziSoluk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .temaKart(bosluk: 20, kose: 22)
    }

    private func hedefKarti(_ hedef: Hedef) -> some View {
        Button { sekmeAc(.planla) } label: {
            HStack(spacing: 12) {
                Image(systemName: "target")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tema.ana)
                    .frame(width: 40, height: 40)
                    .background(Tema.lavantaAcik, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(hedef.ad)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Tema.yazi)
                    Text("\(Fmt.paraKisa(hedef.birikenTutar)) / \(Fmt.paraKisa(hedef.hedefTutar)) · Planla'da")
                        .font(.footnote)
                        .foregroundStyle(Tema.yaziSoluk)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(hex: "#B3A8C6"))
            }
            .temaKart(bosluk: 16, kose: 22)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Veri yükleme

    private func yukle() async {
        let api = app.api
        let sorgu = donem.sorgu
        do {
            // Üç istek aynı anda gönderilir, hepsi gelince ekran güncellenir
            async let o: Ozet = api.get("/raporlar/ozet", sorgu: sorgu)
            async let d: [KategoriToplam] = api.get(
                "/raporlar/kategori",
                sorgu: sorgu.merging(["tur": "gider"]) { $1 }
            )
            async let h: [Hedef] = api.get("/hedefler")
            (ozet, dagilim, hedefler) = try await (o, d, h)
            hata = nil
        } catch {
            // Ay hızlıca değişince eski istek iptal olur; o zaman hata gösterme
            if !Task.isCancelled {
                hata = error.localizedDescription
            }
        }
    }
}

// MARK: - Tek işlem satırı (İşlemler ekranında da kullanılacak)

struct IslemSatiri: View {
    let islem: Islem

    var body: some View {
        HStack(spacing: 12) {
            KategoriIkon(ikon: islem.ikon, renk: islem.renk)
            VStack(alignment: .leading, spacing: 2) {
                Text(baslik)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                    .lineLimit(1)
                Text("\(islem.kategoriAdi) · \(tarihMetni)")
                    .font(.footnote)
                    .foregroundStyle(Tema.yaziSoluk)
            }
            Spacer()
            Text((islem.gelirMi ? "+" : "−") + Fmt.paraKisa(islem.tutar))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(islem.gelirMi ? Tema.gelir : Tema.gider)
        }
        .frame(minHeight: 54)
    }

    /// Açıklama yazılmışsa o, yoksa kategori adı
    private var baslik: String {
        if let a = islem.aciklama, !a.isEmpty { return a }
        return islem.kategoriAdi
    }

    /// "Bugün", "Dün" ya da "7 Ara"
    private var tarihMetni: String {
        let tarih = Fmt.isoTarih(islem.islemTarihi)
        let takvim = Calendar.current
        if takvim.isDateInToday(tarih) { return "Bugün" }
        if takvim.isDateInYesterday(tarih) { return "Dün" }
        return tarih.formatted(.dateTime.day().month(.abbreviated).locale(Fmt.tr))
    }
}
