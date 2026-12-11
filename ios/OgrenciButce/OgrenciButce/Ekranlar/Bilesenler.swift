import SwiftUI

/// Kategori simgesi: kategori renginin açık tonu üstünde koyu simge
struct KategoriIkon: View {
    let ikon: String
    let renk: String
    var boyut: CGFloat = 38

    var body: some View {
        let c = Color(hex: renk)
        Image(systemName: sfSembol(ikon))
            .font(.system(size: boyut * 0.45, weight: .semibold))
            .foregroundStyle(c)
            .frame(width: boyut, height: boyut)
            .background(c.opacity(0.14), in: RoundedRectangle(cornerRadius: boyut * 0.32, style: .continuous))
    }
}

/// Başlıklı metin kutusu (kayıt, giriş ve kurulum formlarında)
struct EtiketliAlan: View {
    let etiket: String
    @Binding var metin: String
    var yerTutucu: String = ""
    var klavye: UIKeyboardType = .default
    var gizli = false
    var aciklama: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(etiket)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Tema.yazi)
            Group {
                if gizli {
                    SecureField(yerTutucu, text: $metin)
                } else {
                    TextField(yerTutucu, text: $metin)
                        .keyboardType(klavye)
                }
            }
            .textInputAutocapitalization((gizli || klavye == .emailAddress) ? .never : .words)
            .autocorrectionDisabled()
            .foregroundStyle(Tema.yazi)
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Tema.kenar, lineWidth: 1)
            )
            if let aciklama {
                Text(aciklama)
                    .font(.caption)
                    .foregroundStyle(Tema.yaziSoluk)
            }
        }
    }
}

/// Beyaz, yuvarlak geri düğmesi
struct GeriDugmesi: View {
    @Environment(\.dismiss) private var kapat

    var body: some View {
        Button { kapat() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tema.yazi)
                .frame(width: 44, height: 44)
                .background(Tema.kart, in: Circle())
                .overlay(Circle().stroke(Tema.kenar, lineWidth: 1))
        }
        .accessibilityLabel("Geri")
    }
}

/// Kırmızı hata mesajı kutusu
struct HataKutusu: View {
    let mesaj: String

    var body: some View {
        Label(mesaj, systemImage: "exclamationmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Tema.gider)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Tema.giderZemin, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Mürdüm kare içinde simge + uygulama adı
struct Logo: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "banknote.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tema.anaUstu)
                .frame(width: 32, height: 32)
                .background(Tema.ana, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text("Öğrenci Bütçe")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Tema.yazi)
        }
    }
}

/// Kare onay kutusu (KVKK onayı gibi)
struct OnayKutusu: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 22))
                    .foregroundStyle(configuration.isOn ? Tema.ana : Tema.yaziSoluk)
                configuration.label
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }
}
