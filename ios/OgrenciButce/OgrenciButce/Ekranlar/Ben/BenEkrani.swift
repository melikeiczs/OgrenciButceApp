import SwiftUI

// Ben sekmesi (tasarımda P14): profil, hesaplar, kategoriler, gizlilik, çıkış, hesap silme.
struct BenEkrani: View {
    @Environment(AppState.self) private var durum

    @State private var hesapSayisi: Int?
    @State private var kategoriSayisi: Int?
    @State private var cikisSor = false
    @State private var silSor = false
    @State private var siliniyor = false
    @State private var hata: String?

    private var surum: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        List {
            Section {
                SayfaBasligi("Ben")
                    .seffafSatir()
            }

            Section {
                NavigationLink(value: Rota.profil) {
                    HStack(spacing: 16) {
                        ProfilAvatari(foto: durum.profilFoto, basHarf: durum.kullanici?.basHarf ?? "?", boyut: 64)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(durum.kullanici?.tamAd ?? "")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Tema.yazi)
                            Text(durum.kullanici?.eposta ?? "")
                                .font(.subheadline)
                                .foregroundStyle(Tema.ikincil)
                            Text(durum.kullanici?.universiteAdi ?? "Üniversite ekle")
                                .font(.footnote)
                                .foregroundStyle(durum.kullanici?.universiteAdi == nil ? Color(hex: 0x9A5A30) : Tema.ikincil)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .temaSatiri()

            Section {
                NavigationLink(value: Rota.hesaplar) {
                    AyarSatiri(sembol: "creditcard", baslik: "Hesaplar", deger: hesapSayisi.map(String.init))
                }
                NavigationLink(value: Rota.kategoriler) {
                    AyarSatiri(sembol: "square.grid.2x2", baslik: "Kategoriler", deger: kategoriSayisi.map(String.init))
                }
                NavigationLink(value: Rota.profil) {
                    AyarSatiri(sembol: "arrow.up", baslik: "Aylık gelir tahmini",
                               deger: durum.kullanici?.aylikGelirTahmini.map(Format.kisaPara) ?? "Ekle")
                }
            }
            .temaSatiri()

            Section {
                NavigationLink(value: Rota.gizlilik) {
                    AyarSatiri(sembol: "hand.raised", baslik: "Gizlilik ve veriler")
                }
            }
            .temaSatiri()

            Section {
                Button("Çıkış yap") { cikisSor = true }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Tema.ana)
                Button("Hesabı sil", role: .destructive) { silSor = true }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(Tema.tehlike)
                    .disabled(siliniyor)
            } footer: {
                Text("Öğrenci Bütçe · Sürüm \(surum)")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            .temaSatiri()
        }
        .temaListesi()
        .navigationTitle("Ben")
        .toolbar(.hidden, for: .navigationBar)
        .task(id: durum.degisiklik) { await sayilariYukle() }
        .confirmationDialog("Çıkış yap", isPresented: $cikisSor, titleVisibility: .visible) {
            Button("Kaydederek çık") { durum.cikis(hesabiHatirla: true) }
            Button("Çıkış yap ve bilgilerimi unut") { durum.cikis(hesabiHatirla: false) }
        } message: {
            Text("Kaydederek çıkarsan bir dahaki sefere sadece şifren sorulur.")
        }
        .alert("Hesabın silinsin mi?", isPresented: $silSor) {
            Button("Vazgeç", role: .cancel) { }
            Button("Hesabı sil", role: .destructive, action: hesabiSil)
        } message: {
            Text("Bütün işlemlerin, hesapların, bütçelerin, hedeflerin ve profil fotoğrafın kalıcı olarak silinir. Bu işlem geri alınamaz.")
        }
        .hataUyarisi($hata)
    }

    private func sayilariYukle() async {
        let hesaplar: [Hesap]? = try? await APIClient.shared.getir("hesaplar")
        let kategoriler: [Kategori]? = try? await APIClient.shared.getir("kategoriler")
        hesapSayisi = hesaplar?.count
        kategoriSayisi = kategoriler?.count
    }

    private func hesabiSil() {
        siliniyor = true
        Task {
            do {
                try await durum.hesabiSil()
            } catch {
                hata = error.localizedDescription
            }
            siliniyor = false
        }
    }
}
