import SwiftUI

// Uygulamayı ilk açan kişinin gördüğü ekran (tasarımda P1).
// Sincap sadece burada görünür.
struct TanitimEkrani: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            Image("Sincap")
                .resizable()
                .scaledToFit()
                .frame(width: 220, height: 220)
                .accessibilityHidden(true)

            Text("Öğrenci Bütçe")
                .font(Tema.baslikFontu(34))
                .foregroundStyle(Tema.baslik)
                .padding(.top, 24)

            Text("Harcamalarını takip et, bütçeni planla, hedeflerin için biriktir.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Tema.ikincil)
                .padding(.top, 8)
                .padding(.horizontal, 40)

            Spacer(minLength: 24)

            VStack(spacing: 8) {
                if Ozellikler.sosyalGiris {
                    SosyalGirisDugmeleri()
                }

                NavigationLink(value: AcilisRota.kayit) {
                    Text(Ozellikler.sosyalGiris ? "E-postayla kayıt ol" : "Hesap oluştur")
                }
                .buttonStyle(AnaDugmeStili())

                NavigationLink(value: AcilisRota.giris) {
                    Text("Zaten hesabım var")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }

                Text("Devam ederek **Kullanım Koşulları**'nı kabul etmiş olursun. Verilerin **Aydınlatma Metni**'ne göre işlenir.")
                    .font(.caption)
                    .foregroundStyle(Tema.ikincil)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // Sincabın arkasındaki çok hafif, kenarı belirsiz ışık
            ZStack {
                Tema.zemin
                RadialGradient(colors: [Color(hex: 0xEAD6C3).opacity(0.7), .clear],
                               center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: 280)
            }
            .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

// Apple ve Google ile giriş düğmeleri (Ozellikler.sosyalGiris açılınca görünür)
struct SosyalGirisDugmeleri: View {
    var body: some View {
        VStack(spacing: 8) {
            Button {
                // Sign in with Apple: API'si yazılınca bağlanacak
            } label: {
                Label("Apple ile devam et", systemImage: "apple.logo")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(.black, in: RoundedRectangle(cornerRadius: Tema.dugmeKose))
            }
            Button {
                // Google ile giriş: API'si yazılınca bağlanacak
            } label: {
                Text("Google ile devam et")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Tema.yazi)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(.white, in: RoundedRectangle(cornerRadius: Tema.dugmeKose))
                    .overlay(RoundedRectangle(cornerRadius: Tema.dugmeKose).stroke(Color(hex: 0xD9C6B4), lineWidth: 0.5))
            }
        }
    }
}
