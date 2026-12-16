import SwiftUI
import PhotosUI

// Profili düzenle (tasarımda P15): fotoğraf yükle/değiştir/kaldır,
// ad, soyad, üniversite, aylık gelir tahmini.
struct ProfilDuzenleEkrani: View {
    @Environment(AppState.self) private var durum
    @Environment(\.dismiss) private var geri

    @State private var ad = ""
    @State private var soyad = ""
    @State private var gelirMetni = ""
    @State private var universiteId: Int?
    @State private var universiteAdi: String?
    @State private var dolduruldu = false

    @State private var fotoSecimi: PhotosPickerItem?
    @State private var fotoIsleniyor = false
    @State private var kaydediliyor = false
    @State private var hata: String?

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    ZStack(alignment: .bottomTrailing) {
                        ProfilAvatari(foto: durum.profilFoto,
                                      basHarf: durum.kullanici?.basHarf ?? "?",
                                      boyut: 112)
                            .overlay {
                                if fotoIsleniyor {
                                    Circle().fill(.black.opacity(0.35))
                                    ProgressView().tint(.white)
                                }
                            }
                        PhotosPicker(selection: $fotoSecimi, matching: .images) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(Tema.ana, in: Circle())
                                .overlay(Circle().stroke(Tema.zemin, lineWidth: 3))
                        }
                        .accessibilityLabel("Fotoğrafı değiştir")
                    }

                    HStack(spacing: 8) {
                        PhotosPicker("Fotoğrafı değiştir", selection: $fotoSecimi, matching: .images)
                            .fontWeight(.semibold)
                            .frame(minHeight: 44)
                        if durum.kullanici?.fotoVar == true {
                            Button("Kaldır", role: .destructive, action: fotoKaldir)
                                .foregroundStyle(Tema.tehlike)
                                .frame(minHeight: 44)
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.subheadline)
                    .disabled(fotoIsleniyor)

                    Text("JPEG ya da PNG · seçtiğin fotoğraf otomatik küçültülür")
                        .font(.footnote)
                        .foregroundStyle(Tema.ikincil)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .seffafSatir()

            Section {
                satir("Ad") {
                    TextField("Adın", text: $ad).textContentType(.givenName)
                }
                satir("Soyad") {
                    TextField("Soyadın", text: $soyad).textContentType(.familyName)
                }
                satir("E-posta") {
                    Text(durum.kullanici?.eposta ?? "").foregroundStyle(Tema.ucuncul)
                }
            }
            .temaSatiri()

            Section {
                NavigationLink {
                    UniversiteSecici { secilen in
                        universiteId = secilen?.universiteId
                        universiteAdi = secilen?.ad
                    }
                } label: {
                    LabeledContent("Üniversite", value: universiteAdi ?? "Seç")
                }
                HStack {
                    Text("Aylık gelir tahmini")
                    Spacer()
                    TextField("0", text: $gelirMetni)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(maxWidth: 120)
                    Text("₺").foregroundStyle(Tema.ikincil)
                }
            } footer: {
                Text("Burs, KYK ve harçlıkların toplamı. Günlük harcama limitin buna göre hesaplanır.")
            }
            .temaSatiri()
        }
        .temaListesi()
        .navigationTitle("Profili düzenle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if kaydediliyor {
                ProgressView()
            } else {
                Button("Kaydet", action: kaydet)
                    .fontWeight(.semibold)
                    .disabled(ad.trimmingCharacters(in: .whitespaces).isEmpty ||
                              soyad.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear(perform: doldur)
        .onChange(of: fotoSecimi) {
            guard let fotoSecimi else { return }
            fotoYukle(fotoSecimi)
        }
        .hataUyarisi($hata)
    }

    private func satir<Icerik: View>(_ etiket: String, @ViewBuilder icerik: () -> Icerik) -> some View {
        HStack(spacing: 12) {
            Text(etiket)
                .foregroundStyle(Tema.ikincil)
                .frame(width: 80, alignment: .leading)
            icerik()
        }
    }

    // Ekran ilk açıldığında mevcut bilgileri alanlara koy (geri dönüşlerde üstüne yazma)
    private func doldur() {
        guard !dolduruldu, let k = durum.kullanici else { return }
        ad = k.ad
        soyad = k.soyad
        gelirMetni = k.aylikGelirTahmini.map(Format.duzenlemeMetni) ?? ""
        universiteId = k.universiteId
        universiteAdi = k.universiteAdi
        dolduruldu = true
    }

    private func kaydet() {
        let gelir = Format.sayiOku(gelirMetni)
        if !gelirMetni.isEmpty && gelir == nil {
            hata = "Aylık gelir için geçerli bir tutar yaz."
            return
        }
        kaydediliyor = true
        Task {
            do {
                try await durum.profiliGuncelle(
                    ad: ad.trimmingCharacters(in: .whitespaces),
                    soyad: soyad.trimmingCharacters(in: .whitespaces),
                    aylikGelir: gelir,
                    universiteId: universiteId)
                durum.veriDegisti()
                geri()
            } catch {
                hata = error.localizedDescription
            }
            kaydediliyor = false
        }
    }

    // Seçilen fotoğrafı 512 px'e küçültüp JPEG olarak gönder
    private func fotoYukle(_ secim: PhotosPickerItem) {
        fotoIsleniyor = true
        Task {
            defer {
                fotoIsleniyor = false
                fotoSecimi = nil
            }
            guard let veri = try? await secim.loadTransferable(type: Data.self),
                  let resim = UIImage(data: veri),
                  let jpeg = resim.kucult(maxKenar: 512).jpegData(compressionQuality: 0.8) else {
                hata = "Fotoğraf okunamadı. Başka bir fotoğraf dene."
                return
            }
            do {
                try await durum.fotoGuncelle(jpeg)
            } catch {
                hata = error.localizedDescription
            }
        }
    }

    private func fotoKaldir() {
        fotoIsleniyor = true
        Task {
            do {
                try await durum.fotoSil()
            } catch {
                hata = error.localizedDescription
            }
            fotoIsleniyor = false
        }
    }
}
