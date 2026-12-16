import SwiftUI

// E-posta ve şifreyle giriş (tasarımda P2)
struct GirisEkrani: View {
    @Environment(AppState.self) private var durum
    @State private var eposta = ""
    @State private var sifre = ""
    @State private var hata: String?
    @State private var yukleniyor = false

    private var gecerli: Bool {
        eposta.contains("@") && !sifre.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BaslikBlogu(baslik: "Giriş yap", aciklama: "Kaldığın yerden devam et.")
                    .padding(.bottom, 8)

                FormGrubu {
                    EtiketliAlan(etiket: "E-posta", metin: $eposta, ornek: "ornek@universite.edu.tr",
                                 klavye: .emailAddress, icerikTuru: .username, buyukHarf: .never)
                    EtiketliAlan(etiket: "Şifre", metin: $sifre, ornek: "Şifren",
                                 gizli: true, icerikTuru: .password, sonAlan: true)
                }

                if Ozellikler.sifreSifirlama {
                    Button("Şifremi unuttum") { }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                if let hata { HataMesaji(metin: hata) }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button("Giriş yap", action: girisYap)
                    .buttonStyle(AnaDugmeStili(yukleniyor: yukleniyor))
                    .disabled(!gecerli || yukleniyor)
                    .opacity(gecerli ? 1 : 0.5)

                if Ozellikler.sosyalGiris {
                    Text("ya da").font(.footnote).foregroundStyle(Tema.ucuncul)
                    SosyalGirisDugmeleri()
                }

                HStack(spacing: 4) {
                    Text("Hesabın yok mu?").foregroundStyle(Tema.ikincil)
                    NavigationLink("Kayıt ol", value: AcilisRota.kayit)
                        .fontWeight(.semibold)
                }
                .font(.subheadline)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(Tema.zemin)
        }
        .background(Tema.zemin)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func girisYap() {
        hata = nil
        yukleniyor = true
        Task {
            do {
                try await durum.girisYap(
                    eposta: eposta.trimmingCharacters(in: .whitespaces).lowercased(),
                    sifre: sifre)
            } catch {
                hata = error.localizedDescription
            }
            yukleniyor = false
        }
    }
}
