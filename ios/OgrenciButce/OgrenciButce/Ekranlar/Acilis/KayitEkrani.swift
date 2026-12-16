import SwiftUI

// Yeni hesap (tasarımda P3).
// KVKK: aydınlatma bilgisi metin olarak verilir; açık rıza ayrı ve isteğe bağlıdır.
struct KayitEkrani: View {
    @Environment(AppState.self) private var durum
    @State private var ad = ""
    @State private var soyad = ""
    @State private var eposta = ""
    @State private var sifre = ""
    @AppStorage("analizRizasi") private var analizRizasi = false
    @State private var hata: String?
    @State private var yukleniyor = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BaslikBlogu(baslik: "Hesap oluştur", aciklama: "Bir dakikadan kısa sürer.")
                    .padding(.bottom, 8)

                FormGrubu {
                    EtiketliAlan(etiket: "Ad", metin: $ad, ornek: "Adın",
                                 icerikTuru: .givenName, buyukHarf: .words)
                    EtiketliAlan(etiket: "Soyad", metin: $soyad, ornek: "Soyadın",
                                 icerikTuru: .familyName, buyukHarf: .words)
                    EtiketliAlan(etiket: "E-posta", metin: $eposta, ornek: "ornek@universite.edu.tr",
                                 klavye: .emailAddress, icerikTuru: .emailAddress, buyukHarf: .never,
                                 sonAlan: true)
                }

                VStack(spacing: 6) {
                    FormGrubu {
                        EtiketliAlan(etiket: "Şifre", metin: $sifre, ornek: "En az 8 karakter",
                                     gizli: true, icerikTuru: .newPassword, sonAlan: true)
                    }
                    DipNot("En az 8 karakter olmalı.")
                }

                // İsteğe bağlı açık rıza: varsayılan olarak işaretsiz
                Button {
                    analizRizasi.toggle()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: analizRizasi ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(analizRizasi ? Tema.ana : Color(hex: 0xB9A797))
                        Text("Uygulamayı geliştirmek için anonim kullanım verilerimin işlenmesine açık rıza veriyorum. \(Text("(İsteğe bağlı, istediğin zaman geri alabilirsin.)").foregroundStyle(Tema.ikincil))")
                            .foregroundStyle(Tema.yazi)
                    }
                    .font(.footnote)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 4)
                }
                .accessibilityAddTraits(analizRizasi ? .isSelected : [])

                Text("Kayıt olarak **Kullanım Koşulları**'nı kabul etmiş olursun. Kişisel verilerin **Aydınlatma Metni**'ne göre işlenir.")
                    .font(.footnote)
                    .foregroundStyle(Tema.ikincil)
                    .padding(.horizontal, 4)

                if let hata { HataMesaji(metin: hata) }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button("Hesap oluştur", action: kayitOl)
                    .buttonStyle(AnaDugmeStili(yukleniyor: yukleniyor))
                    .disabled(yukleniyor)

                HStack(spacing: 4) {
                    Text("Zaten hesabın var mı?").foregroundStyle(Tema.ikincil)
                    NavigationLink("Giriş yap", value: AcilisRota.giris)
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

    // Önce telefonda kontrol et, sorun yoksa API'ye gönder
    private func kayitOl() {
        let temizAd = ad.trimmingCharacters(in: .whitespaces)
        let temizSoyad = soyad.trimmingCharacters(in: .whitespaces)
        let temizEposta = eposta.trimmingCharacters(in: .whitespaces).lowercased()

        if temizAd.isEmpty || temizSoyad.isEmpty {
            hata = "Adını ve soyadını yaz."
            return
        }
        if temizEposta.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) == nil {
            hata = "Geçerli bir e-posta adresi yaz."
            return
        }
        if sifre.count < 8 {
            hata = "Şifre en az 8 karakter olmalı."
            return
        }

        hata = nil
        yukleniyor = true
        Task {
            do {
                try await durum.kayitOl(ad: temizAd, soyad: temizSoyad, eposta: temizEposta, sifre: sifre)
            } catch {
                hata = error.localizedDescription
            }
            yukleniyor = false
        }
    }
}
