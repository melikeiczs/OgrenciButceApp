import SwiftUI
import PhotosUI

// MARK: - Yuvarlak profil resmi: fotoğraf varsa o, yoksa baş harfler

struct ProfilAvatari: View {
    let foto: UIImage?
    let basHarfler: String
    var boyut: CGFloat = 44

    var body: some View {
        Group {
            if let foto {
                Image(uiImage: foto)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(basHarfler)
                    .font(.system(size: boyut * 0.36, weight: .bold))
                    .foregroundStyle(Tema.ana)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Tema.lavanta)
            }
        }
        .frame(width: boyut, height: boyut)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

// MARK: - Profili düzenle (fotoğraf, ad, soyad, üniversite, aylık gelir)

struct ProfilDuzenleEkrani: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var kapat

    @State private var ad = ""
    @State private var soyad = ""
    @State private var gelirMetni = ""
    @State private var universiteId: Int?
    @State private var universiteAdi: String?

    @State private var fotoSecimi: PhotosPickerItem?
    @State private var fotoIsleniyor = false
    @State private var hata: String?
    @State private var kaydediliyor = false
    @State private var hazir = false

    private var gecerli: Bool {
        !ad.trimmingCharacters(in: .whitespaces).isEmpty
            && !soyad.trimmingCharacters(in: .whitespaces).isEmpty
            && (gelirMetni.isEmpty || Fmt.sayi(gelirMetni) != nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    FormBasligi(baslik: "Profili düzenle")

                    fotoBolumu

                    HStack(spacing: 12) {
                        EtiketliAlan(etiket: "Ad", metin: $ad)
                        EtiketliAlan(etiket: "Soyad", metin: $soyad)
                    }

                    // Üniversite seçimi ayrı ekranda (aranabilir liste)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Üniversite")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Tema.yazi)
                        NavigationLink {
                            UniversiteSecici(seciliId: $universiteId, seciliAd: $universiteAdi)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "graduationcap.fill")
                                    .foregroundStyle(Tema.ana)
                                Text(universiteAdi ?? "Seç")
                                    .foregroundStyle(universiteAdi == nil ? Tema.yaziSoluk : Tema.yazi)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Color(hex: "#B3A8C6"))
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 52)
                            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    EtiketliAlan(etiket: "Aylık gelir tahmini (₺)", metin: $gelirMetni,
                                 yerTutucu: "Örn. 9.000", klavye: .decimalPad,
                                 aciklama: "Burs, KYK, harçlık ve maaşının aylık toplamı. Boş bırakabilirsin.")

                    if let hata { HataKutusu(mesaj: hata) }
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            .temaZemin()
            .safeAreaInset(edge: .bottom) {
                FormKaydetDugmesi(aktif: gecerli, calisiyor: kaydediliyor) { await kaydet() }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .onAppear(perform: doldur)
        .onChange(of: fotoSecimi) { _, yeni in
            guard let yeni else { return }
            Task { await fotoYukle(yeni) }
        }
    }

    // MARK: - Fotoğraf

    private var fotoBolumu: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                ProfilAvatari(foto: app.profilFoto, basHarfler: app.kullanici?.basHarfler ?? "", boyut: 96)
                    .overlay {
                        if fotoIsleniyor {
                            Circle().fill(.black.opacity(0.35))
                            ProgressView().tint(.white)
                        }
                    }
                PhotosPicker(selection: $fotoSecimi, matching: .images) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tema.anaUstu)
                        .frame(width: 32, height: 32)
                        .background(Tema.ana, in: Circle())
                        .overlay(Circle().stroke(Tema.zemin, lineWidth: 3))
                }
                .accessibilityLabel("Fotoğraf seç")
            }

            HStack(spacing: 18) {
                PhotosPicker(selection: $fotoSecimi, matching: .images) {
                    Text(app.profilFoto == nil ? "Fotoğraf ekle" : "Fotoğrafı değiştir")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Tema.ana)
                }
                if app.profilFoto != nil {
                    Button("Kaldır", role: .destructive) {
                        Task { await fotoKaldir() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tema.gider)
                }
            }
            .disabled(fotoIsleniyor)
        }
        .frame(maxWidth: .infinity)
    }

    /// Seçilen fotoğrafı 512 piksele küçültüp JPEG olarak API'ye gönderir
    private func fotoYukle(_ secim: PhotosPickerItem) async {
        fotoIsleniyor = true
        hata = nil
        defer {
            fotoIsleniyor = false
            fotoSecimi = nil
        }
        do {
            guard let veri = try await secim.loadTransferable(type: Data.self),
                  let resim = UIImage(data: veri),
                  let jpeg = resim.kucult(enFazla: 512).jpegData(compressionQuality: 0.75)
            else {
                hata = "Fotoğraf okunamadı"
                return
            }
            try await app.fotoGuncelle(jpeg)
        } catch {
            hata = error.localizedDescription
        }
    }

    private func fotoKaldir() async {
        fotoIsleniyor = true
        hata = nil
        do {
            try await app.fotoSil()
        } catch {
            hata = error.localizedDescription
        }
        fotoIsleniyor = false
    }

    // MARK: - Bilgiler

    private func doldur() {
        guard !hazir, let k = app.kullanici else { return }
        ad = k.ad
        soyad = k.soyad
        universiteId = k.universiteId
        universiteAdi = k.universiteAdi
        if let g = k.aylikGelirTahmini {
            gelirMetni = g.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Fmt.tr))
        }
        hazir = true
    }

    private func kaydet() async {
        kaydediliyor = true
        hata = nil
        do {
            try await app.profiliGuncelle(
                ad: ad.trimmingCharacters(in: .whitespaces),
                soyad: soyad.trimmingCharacters(in: .whitespaces),
                aylikGelir: gelirMetni.isEmpty ? nil : Fmt.sayi(gelirMetni),
                universiteId: universiteId
            )
            kapat()
        } catch {
            hata = error.localizedDescription
            kaydediliyor = false
        }
    }
}

// MARK: - Aranabilir üniversite listesi (GET /api/universiteler)

struct UniversiteSecici: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var geri

    @Binding var seciliId: Int?
    @Binding var seciliAd: String?

    @State private var universiteler: [Universite] = []
    @State private var aranan = ""
    @State private var hata: String?

    /// Ad ya da ile göre arama (Türkçe harf ve büyük/küçük harf duyarsız)
    private var sonuclar: [Universite] {
        let a = aranan.trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty else { return universiteler }
        return universiteler.filter {
            $0.ad.localizedStandardContains(a) || $0.il.localizedStandardContains(a)
        }
    }

    var body: some View {
        List {
            if let hata {
                HataKutusu(mesaj: hata)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            if aranan.isEmpty && seciliId != nil {
                Button {
                    sec(nil)
                } label: {
                    Label("Üniversite seçimini kaldır", systemImage: "xmark.circle")
                        .foregroundStyle(Tema.gider)
                }
                .listRowBackground(Tema.kart)
            }

            Section {
                ForEach(sonuclar) { u in
                    Button {
                        sec(u)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(u.ad)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Tema.yazi)
                                Text(u.il)
                                    .font(.caption)
                                    .foregroundStyle(Tema.yaziSoluk)
                            }
                            Spacer()
                            if u.universiteId == seciliId {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Tema.ana)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Tema.kart)
                }
            } footer: {
                if !universiteler.isEmpty {
                    Text(sonuclar.isEmpty ? "Sonuç bulunamadı." : "\(sonuclar.count) üniversite")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Tema.zemin.ignoresSafeArea())
        .overlay { if universiteler.isEmpty && hata == nil { ProgressView() } }
        .searchable(text: $aranan, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Üniversite ya da il ara")
        .navigationTitle("Üniversite seç")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await yukle() }
    }

    private func sec(_ u: Universite?) {
        seciliId = u?.universiteId
        seciliAd = u?.ad
        geri()
    }

    private func yukle() async {
        guard universiteler.isEmpty else { return }
        do {
            universiteler = try await app.api.get("/universiteler")
        } catch {
            hata = error.localizedDescription
        }
    }
}
