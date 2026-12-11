import SwiftUI

/// İşlemler sekmesi: ay seçici, Tümü/Gelir/Gider filtresi, arama,
/// günlere göre gruplanmış liste. Sola kaydırınca silinir, dokununca düzenlenir.
struct IslemlerEkrani: View {
    @Environment(AppState.self) private var app

    private enum Filtre: String, CaseIterable {
        case tumu = "Tümü", gelir = "Gelir", gider = "Gider"
    }

    @State private var donem = Donem.simdi
    @State private var filtre: Filtre = .tumu
    @State private var islemler: [Islem] = []
    @State private var yuklendi = false
    @State private var hata: String?

    @State private var aramaAcik = false
    @State private var aranan = ""
    @FocusState private var aramaOdakta: Bool

    @State private var duzenlenen: Islem?          // dolu olunca düzenleme formu açılır
    @State private var silinecek: Islem?           // dolu olunca onay sorulur

    private struct YuklemeAnahtari: Hashable {
        let donem: Donem
        let filtre: Filtre
        let surum: Int
    }

    var body: some View {
        VStack(spacing: 0) {
            ustBolum
                .padding(.horizontal, 22)
                .padding(.top, 8)

            if let hata {
                HataKutusu(mesaj: hata)
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
            }

            liste
        }
        .temaZemin()
        .task(id: YuklemeAnahtari(donem: donem, filtre: filtre, surum: app.veriSurumu)) {
            await yukle()
        }
        .sheet(item: $duzenlenen) { islem in
            IslemFormu(tur: islem.gelirMi ? .gelir : .gider, duzenlenen: islem)
        }
        .confirmationDialog(
            "Bu işlem silinsin mi?",
            isPresented: Binding(get: { silinecek != nil }, set: { if !$0 { silinecek = nil } }),
            titleVisibility: .visible,
            presenting: silinecek
        ) { islem in
            Button("Sil", role: .destructive) {
                Task { await sil(islem) }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { islem in
            Text("\(baslik(islem)) · \(Fmt.para(islem.tutar)). Hesap bakiyesi de buna göre düzelir.")
        }
    }

    // MARK: - Başlık, arama, ay seçici, filtre

    private var ustBolum: some View {
        VStack(spacing: 12) {
            HStack {
                Text("İşlemler")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        aramaAcik.toggle()
                        if !aramaAcik { aranan = "" }
                    }
                    aramaOdakta = aramaAcik
                } label: {
                    Image(systemName: aramaAcik ? "xmark" : "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tema.yazi)
                        .frame(width: 44, height: 44)
                        .background(Tema.kart, in: Circle())
                        .overlay(Circle().stroke(Tema.kenar, lineWidth: 1))
                }
                .accessibilityLabel(aramaAcik ? "Aramayı kapat" : "İşlemlerde ara")
            }

            if aramaAcik {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Tema.yaziSoluk)
                    TextField("Not, kategori ya da hesap ara", text: $aranan)
                        .focused($aramaOdakta)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .foregroundStyle(Tema.yazi)
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Tema.kart, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            aySecici
            filtreSecici
        }
    }

    private var aySecici: some View {
        HStack {
            Button { donem = donem.kaydir(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 40, height: 40)
            }
            .accessibilityLabel("Önceki ay")
            Spacer()
            Text(donem.baslik)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Tema.yazi)
            Spacer()
            Button { donem = donem.kaydir(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 40, height: 40)
            }
            .disabled(donem.buAyMi)          // gelecek aya geçilmez
            .accessibilityLabel("Sonraki ay")
        }
        .foregroundStyle(Tema.ana)
        .padding(.horizontal, 2)
        .frame(height: 44)
        .background(Tema.kart, in: Capsule())
        .overlay(Capsule().stroke(Tema.kenar, lineWidth: 1))
    }

    private var filtreSecici: some View {
        HStack(spacing: 4) {
            ForEach(Filtre.allCases, id: \.self) { f in
                let secili = filtre == f
                Button { filtre = f } label: {
                    Text(f.rawValue)
                        .font(.system(size: 14, weight: secili ? .bold : .semibold))
                        .foregroundStyle(secili ? Tema.anaUstu : Tema.yaziSoluk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(secili ? Tema.ana : .clear,
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(secili ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Tema.kart, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
    }

    // MARK: - Günlere göre gruplanmış liste

    /// Aramaya uyan işlemler
    private var gorunenler: [Islem] {
        let a = aranan.trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty else { return islemler }
        return islemler.filter {
            ($0.aciklama ?? "").localizedCaseInsensitiveContains(a)
                || $0.kategoriAdi.localizedCaseInsensitiveContains(a)
                || $0.hesapAdi.localizedCaseInsensitiveContains(a)
        }
    }

    /// [(gün "2026-12-07", o günün işlemleri)] — en yeni gün en üstte
    private var gunler: [(tarih: String, islemler: [Islem])] {
        Dictionary(grouping: gorunenler, by: \.islemTarihi)
            .sorted { $0.key > $1.key }
            .map { (tarih: $0.key, islemler: $0.value) }
    }

    @ViewBuilder
    private var liste: some View {
        if !yuklendi && hata == nil {
            ProgressView().frame(maxHeight: .infinity)
        } else if gunler.isEmpty {
            bosDurum
        } else {
            List {
                ForEach(gunler, id: \.tarih) { gun in
                    Section {
                        ForEach(gun.islemler) { islem in
                            IslemListeSatiri(islem: islem)
                                .contentShape(Rectangle())
                                .onTapGesture { duzenlenen = islem }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button {
                                        silinecek = islem
                                    } label: {
                                        Label("Sil", systemImage: "trash")
                                    }
                                    .tint(Tema.gider)
                                }
                                .listRowBackground(Tema.kart)
                                .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14))
                                .listRowSeparatorTint(Color(hex: "#ECE5F5"))
                        }
                    } header: {
                        gunBasligi(gun.tarih, gun.islemler)
                    }
                }

                Text("Silmek için sola kaydır, düzenlemek için dokun")
                    .font(.caption)
                    .foregroundStyle(Tema.yaziSoluk)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(14)
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 12, for: .scrollContent)
            .refreshable { await yukle() }
        }
    }

    /// "Bugün · 7 Aralık" ve o günün net tutarı
    private func gunBasligi(_ tarihMetni: String, _ gunIslemleri: [Islem]) -> some View {
        let tarih = Fmt.isoTarih(tarihMetni)
        let gun = tarih.formatted(.dateTime.day().month(.wide).locale(Fmt.tr))
        let takvim = Calendar.current
        let baslik = takvim.isDateInToday(tarih) ? "Bugün · \(gun)"
            : takvim.isDateInYesterday(tarih) ? "Dün · \(gun)"
            : gun
        let net = gunIslemleri.reduce(0) { $0 + ($1.gelirMi ? $1.tutar : -$1.tutar) }

        return HStack {
            Text(baslik)
            Spacer()
            Text((net >= 0 ? "+" : "−") + Fmt.paraKisa(abs(net)))
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Tema.yaziSoluk)
        .textCase(nil)
    }

    private var bosDurum: some View {
        VStack(spacing: 8) {
            Image(systemName: aranan.isEmpty ? "tray" : "magnifyingglass")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Tema.ana)
                .frame(width: 52, height: 52)
                .background(Tema.lavantaAcik, in: Circle())
            Text(aranan.isEmpty ? "Bu ay işlem yok" : "Sonuç bulunamadı")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tema.yazi)
            Text(aranan.isEmpty
                 ? "Ortadaki + düğmesiyle yeni bir gelir ya da gider ekleyebilirsin."
                 : "Farklı bir kelimeyle aramayı dene.")
                .font(.subheadline)
                .foregroundStyle(Tema.yaziSoluk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .temaKart(bosluk: 20, kose: 22)
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func baslik(_ islem: Islem) -> String {
        if let a = islem.aciklama, !a.isEmpty { return a }
        return islem.kategoriAdi
    }

    // MARK: - API

    private func yukle() async {
        var sorgu = donem.sorgu
        sorgu["boyut"] = "100"
        if filtre == .gelir { sorgu["tur"] = "gelir" }
        if filtre == .gider { sorgu["tur"] = "gider" }
        do {
            islemler = try await app.api.get("/islemler", sorgu: sorgu)
            hata = nil
        } catch {
            if !Task.isCancelled { hata = error.localizedDescription }
        }
        yuklendi = true
    }

    private func sil(_ islem: Islem) async {
        do {
            try await app.api.sil("/islemler/\(islem.islemId)")
            withAnimation { islemler.removeAll { $0.id == islem.id } }
            app.veriDegisti()          // Özet ve bakiye de yenilensin
        } catch {
            hata = error.localizedDescription
        }
    }
}

// MARK: - Listedeki tek satır: başlık, "Kategori · Hesap", tutar

struct IslemListeSatiri: View {
    let islem: Islem

    var body: some View {
        HStack(spacing: 12) {
            KategoriIkon(ikon: islem.ikon, renk: islem.renk)
            VStack(alignment: .leading, spacing: 2) {
                Text(islem.aciklama?.isEmpty == false ? islem.aciklama! : islem.kategoriAdi)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                    .lineLimit(1)
                Text("\(islem.kategoriAdi) · \(islem.hesapAdi)")
                    .font(.caption)
                    .foregroundStyle(Tema.yaziSoluk)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text((islem.gelirMi ? "+" : "−") + Fmt.paraKisa(islem.tutar))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(islem.gelirMi ? Tema.gelir : Tema.gider)
        }
        .frame(height: 58)
    }
}
