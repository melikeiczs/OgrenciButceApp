import SwiftUI

// "Kaydederek çık" yapılmışsa açılışta bu ekran gelir (tasarımda P4).
// E-posta hatırlanır, sadece şifre sorulur.
struct TekrarHosgeldinEkrani: View {
    @Environment(AppState.self) private var durum
    let hesap: HatirlananHesap
    let baskaHesap: () -> Void

    @State private var sifre = ""
    @State private var hata: String?
    @State private var yukleniyor = false

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                VStack(spacing: 16) {
                    ProfilAvatari(foto: hesap.foto,
                                  basHarf: String(hesap.ad.prefix(1)).uppercased(),
                                  boyut: 96)
                    VStack(spacing: 4) {
                        Text("Tekrar hoş geldin, \(hesap.ad)")
                            .font(Tema.baslikFontu(28))
                            .foregroundStyle(Tema.baslik)
                            .multilineTextAlignment(.center)
                        Text(hesap.eposta)
                            .font(.subheadline)
                            .foregroundStyle(Tema.ikincil)
                    }
                }
                .padding(.top, 72)

                VStack(spacing: 16) {
                    FormGrubu {
                        EtiketliAlan(etiket: "Şifre", metin: $sifre, ornek: "Şifreni gir",
                                     gizli: true, icerikTuru: .password, sonAlan: true)
                    }
                    if let hata { HataMesaji(metin: hata) }
                    Button("Giriş yap", action: girisYap)
                        .buttonStyle(AnaDugmeStili(yukleniyor: yukleniyor))
                        .disabled(sifre.isEmpty || yukleniyor)
                        .opacity(sifre.isEmpty ? 0.5 : 1)
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button("Başka bir hesapla giriş yap", action: baskaHesap)
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .padding(.bottom, 8)
        }
        .background(Tema.zemin)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func girisYap() {
        hata = nil
        yukleniyor = true
        Task {
            do {
                try await durum.girisYap(eposta: hesap.eposta, sifre: sifre)
            } catch {
                hata = error.localizedDescription
            }
            yukleniyor = false
        }
    }
}
