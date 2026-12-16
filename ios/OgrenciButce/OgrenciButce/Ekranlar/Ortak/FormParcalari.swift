import SwiftUI

// Formlarda tekrar tekrar kullanılan küçük parçalar.

// Büyük başlık + altında açıklama (Giriş, Kayıt, Kurulum ekranlarının üstü)
struct BaslikBlogu: View {
    let baslik: String
    var aciklama: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(baslik)
                .font(Tema.baslikFontu(34))
                .foregroundStyle(Tema.baslik)
                .fixedSize(horizontal: false, vertical: true)
            if let aciklama {
                Text(aciklama)
                    .foregroundStyle(Tema.ikincil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// Alanları tek kartta toplar (iOS Ayarlar'daki gruplar gibi)
struct FormGrubu<Icerik: View>: View {
    @ViewBuilder var icerik: Icerik

    var body: some View {
        VStack(spacing: 0) { icerik }
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: Tema.kartKose))
    }
}

// Üstünde küçük etiketi olan yazı alanı. gizli: true ise şifre alanı olur.
struct EtiketliAlan: View {
    let etiket: String
    @Binding var metin: String
    var ornek: String = ""
    var gizli = false
    var klavye: UIKeyboardType = .default
    var icerikTuru: UITextContentType? = nil
    var buyukHarf: TextInputAutocapitalization = .sentences
    var sonAlan = false

    @State private var goster = false

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(etiket)
                    .font(.footnote)
                    .foregroundStyle(Tema.ikincil)
                Group {
                    if gizli && !goster {
                        SecureField(ornek, text: $metin)
                    } else {
                        TextField(ornek, text: $metin)
                    }
                }
                .keyboardType(klavye)
                .textContentType(icerikTuru)
                .textInputAutocapitalization(gizli ? .never : buyukHarf)
                .autocorrectionDisabled(gizli || klavye == .emailAddress)
                .foregroundStyle(Tema.yazi)
            }
            if gizli {
                Button {
                    goster.toggle()
                } label: {
                    Image(systemName: goster ? "eye.slash" : "eye")
                        .foregroundStyle(Tema.ikincil)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(goster ? "Şifreyi gizle" : "Şifreyi göster")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, gizli ? 4 : 16)
        .padding(.vertical, gizli ? 2 : 10)
        .overlay(alignment: .bottom) {
            if !sonAlan {
                Rectangle().fill(Tema.ayirac).frame(height: 0.5).padding(.leading, 16)
            }
        }
    }
}

// Tutar alanı: sağında ₺ işareti, sayı klavyesi
struct TutarAlani: View {
    let etiket: String
    @Binding var metin: String
    var sonAlan = false

    var body: some View {
        HStack {
            Text(etiket).foregroundStyle(Tema.yazi)
            Spacer()
            TextField("0", text: $metin)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(maxWidth: 140)
            Text("₺").foregroundStyle(Tema.ikincil)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) {
            if !sonAlan {
                Rectangle().fill(Tema.ayirac).frame(height: 0.5).padding(.leading, 16)
            }
        }
    }
}

// Grubun altındaki küçük açıklama
struct DipNot: View {
    let metin: String

    init(_ metin: String) { self.metin = metin }

    var body: some View {
        Text(metin)
            .font(.footnote)
            .foregroundStyle(Tema.ikincil)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct HataMesaji: View {
    let metin: String

    var body: some View {
        Label(metin, systemImage: "exclamationmark.circle")
            .font(.footnote)
            .foregroundStyle(Tema.tehlike)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// Profil fotoğrafı ya da baş harf
struct ProfilAvatari: View {
    var foto: Data?
    var basHarf: String
    var boyut: CGFloat = 44

    var body: some View {
        Group {
            if let foto, let resim = UIImage(data: foto) {
                Image(uiImage: resim).resizable().scaledToFill()
            } else {
                Text(basHarf)
                    .font(Tema.baslikFontu(boyut * 0.4))
                    .foregroundStyle(Tema.ana)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: 0xE9D9C9))
            }
        }
        .frame(width: boyut, height: boyut)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
