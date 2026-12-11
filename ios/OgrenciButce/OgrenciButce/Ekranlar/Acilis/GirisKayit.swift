import SwiftUI

struct KayitEkrani: View {
    @Environment(AppState.self) private var app
    @State private var ad = ""
    @State private var soyad = ""
    @State private var eposta = ""
    @State private var sifre = ""
    @State private var onay = false
    @State private var hata: String?
    @State private var gonderiliyor = false

    private var gecerli: Bool {
        !ad.trimmingCharacters(in: .whitespaces).isEmpty
        && !soyad.trimmingCharacters(in: .whitespaces).isEmpty
        && eposta.contains("@")
        && sifre.count >= 8
        && onay
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                GeriDugmesi()

                Text("Hesabını oluştur")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                    .padding(.top, 18)
                Text("Bir dakikanı alacak. Sonra birkaç soruyla bütçeni birlikte kuracağız.")
                    .foregroundStyle(Tema.yaziSoluk)
                    .padding(.top, 6)

                HStack(spacing: 12) {
                    EtiketliAlan(etiket: "Ad", metin: $ad)
                    EtiketliAlan(etiket: "Soyad", metin: $soyad)
                }
                .padding(.top, 22)

                EtiketliAlan(etiket: "E-posta", metin: $eposta,
                             yerTutucu: "ornek@ogrenci.com", klavye: .emailAddress)
                    .padding(.top, 14)

                EtiketliAlan(etiket: "Şifre", metin: $sifre, gizli: true,
                             aciklama: "En az 8 karakter")
                    .padding(.top, 14)

                Toggle(isOn: $onay) {
                    Text("Aydınlatma metnini okudum, kişisel verilerimin işlenmesini kabul ediyorum.")
                        .font(.footnote)
                        .foregroundStyle(Tema.yaziSoluk)
                }
                .toggleStyle(OnayKutusu())
                .padding(.top, 16)

                if let hata {
                    HataKutusu(mesaj: hata).padding(.top, 14)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    Task { await kaydol() }
                } label: {
                    if gonderiliyor { ProgressView().tint(Tema.anaUstu) } else { Text("Kayıt ol") }
                }
                .buttonStyle(AnaDugme())
                .disabled(!gecerli || gonderiliyor)

                HStack(spacing: 4) {
                    Text("Hesabın var mı?").foregroundStyle(Tema.yaziSoluk)
                    NavigationLink("Giriş yap", value: KarsilamaHedef.giris)
                        .fontWeight(.bold)
                        .foregroundStyle(Tema.ana)
                }
                .font(.subheadline)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(Tema.zemin)
        }
        .temaZemin()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func kaydol() async {
        gonderiliyor = true
        hata = nil
        do {
            try await app.kayit(
                ad: ad.trimmingCharacters(in: .whitespaces),
                soyad: soyad.trimmingCharacters(in: .whitespaces),
                eposta: eposta.trimmingCharacters(in: .whitespaces),
                sifre: sifre
            )
        } catch {
            hata = error.localizedDescription
        }
        gonderiliyor = false
    }
}

struct GirisEkrani: View {
    var geriVar = true

    @Environment(AppState.self) private var app
    @State private var eposta = ""
    @State private var sifre = ""
    @State private var hata: String?
    @State private var gonderiliyor = false
    @FocusState private var sifreOdakta: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if geriVar {
                    GeriDugmesi()
                } else {
                    Logo().frame(height: 44)
                }

                if let h = app.hatirlanan {
                    hatirlananBolum(h)
                } else {
                    normalBolum
                }

                if let hata {
                    HataKutusu(mesaj: hata).padding(.top, 14)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    Task { await girisYap() }
                } label: {
                    if gonderiliyor { ProgressView().tint(Tema.anaUstu) } else { Text("Giriş yap") }
                }
                .buttonStyle(AnaDugme())
                .disabled(gonderilecekEposta.isEmpty || sifre.isEmpty || gonderiliyor)

                if app.hatirlanan != nil {
                    // Hatırlanan hesap yerine başka biriyle girmek için
                    Button("Başka bir hesapla giriş yap") {
                        withAnimation { app.hesabiUnut() }
                        sifre = ""
                        hata = nil
                    }
                    .buttonStyle(IkinciDugme())
                } else {
                    HStack(spacing: 4) {
                        Text("Hesabın yok mu?").foregroundStyle(Tema.yaziSoluk)
                        NavigationLink("Kayıt ol", value: KarsilamaHedef.kayit)
                            .fontWeight(.bold)
                            .foregroundStyle(Tema.ana)
                    }
                    .font(.subheadline)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(Tema.zemin)
        }
        .temaZemin()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            // Hatırlanan hesap varsa doğrudan şifre alanına odaklan
            if app.hatirlanan != nil { sifreOdakta = true }
        }
    }

    /// Hatırlanan hesap varsa e-posta alanı gösterilmez, oradaki e-posta kullanılır
    private var gonderilecekEposta: String {
        app.hatirlanan?.eposta ?? eposta.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Normal giriş (e-posta + şifre)

    private var normalBolum: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tekrar hoş geldin")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Tema.yazi)
                .padding(.top, 18)
            Text("Bütçene kaldığın yerden devam etmek için giriş yap.")
                .foregroundStyle(Tema.yaziSoluk)
                .padding(.top, 6)

            EtiketliAlan(etiket: "E-posta", metin: $eposta,
                         yerTutucu: "ornek@ogrenci.com", klavye: .emailAddress)
                .padding(.top, 22)
            EtiketliAlan(etiket: "Şifre", metin: $sifre, gizli: true)
                .padding(.top, 14)
        }
    }

    // MARK: - Hatırlanan hesap ("Kaydederek çık" sonrası): sadece şifre

    private func hatirlananBolum(_ h: HatirlananHesap) -> some View {
        VStack(spacing: 0) {
            ProfilAvatari(foto: app.hatirlananFoto, basHarfler: h.basHarfler, boyut: 88)
                .padding(.top, 28)
            Text("Tekrar hoş geldin, \(h.ad)")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tema.yazi)
                .multilineTextAlignment(.center)
                .padding(.top, 16)
            Text(h.eposta)
                .font(.subheadline)
                .foregroundStyle(Tema.yaziSoluk)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 6) {
                Text("Şifre")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Tema.yazi)
                SecureField("Şifreni gir", text: $sifre)
                    .focused($sifreOdakta)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit { Task { await girisYap() } }
                    .foregroundStyle(Tema.yazi)
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .background(Tema.kart, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
            }
            .padding(.top, 28)
        }
        .frame(maxWidth: .infinity)
    }

    private func girisYap() async {
        guard !gonderilecekEposta.isEmpty, !sifre.isEmpty, !gonderiliyor else { return }
        gonderiliyor = true
        hata = nil
        do {
            try await app.giris(eposta: gonderilecekEposta, sifre: sifre)
        } catch {
            hata = error.localizedDescription
        }
        gonderiliyor = false
    }
}
