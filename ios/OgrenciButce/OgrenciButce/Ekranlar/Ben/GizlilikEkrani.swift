import SwiftUI

// Gizlilik ve veriler (tasarımda P19, KVKK):
// işlenen veriler, Aydınlatma Metni, Kullanım Koşulları, verilerimi indir (CSV),
// isteğe bağlı açık rıza (istediği zaman geri alınabilir).
struct GizlilikEkrani: View {
    @AppStorage("analizRizasi") private var analizRizasi = false
    @State private var csvAdresi: URL?
    @State private var hazirlaniyor = false
    @State private var hata: String?

    var body: some View {
        List {
            Section {
                bilgi("person", "Hesap bilgileri", "Ad, e-posta, üniversite, profil fotoğrafı")
                bilgi("banknote", "Finansal kayıtlar", "Girdiğin işlemler, hesaplar, bütçeler ve hedefler")
                bilgi("clock", "Saklama süresi", "Hesabını silene kadar. Silince hepsi kalıcı olarak silinir.")
            } header: {
                Text("İşlediğimiz veriler")
            } footer: {
                Text("Verilerin satılmaz, reklam için kullanılmaz. Banka hesabına bağlanmayız; sadece senin girdiğin kayıtlar tutulur.")
            }
            .temaSatiri()

            Section {
                NavigationLink("Aydınlatma Metni") {
                    MetinEkrani(baslik: "Aydınlatma Metni", metin: Hukuk.aydinlatma)
                }
                NavigationLink("Kullanım Koşulları") {
                    MetinEkrani(baslik: "Kullanım Koşulları", metin: Hukuk.kosullar)
                }
                if let csvAdresi {
                    ShareLink(item: csvAdresi) {
                        Label("Verilerimi indir (CSV hazır)", systemImage: "square.and.arrow.up")
                    }
                } else {
                    Button(action: csvHazirla) {
                        HStack {
                            Text("Verilerimi indir").foregroundStyle(Tema.yazi)
                            Spacer()
                            if hazirlaniyor { ProgressView() } else { Text("CSV").foregroundStyle(Tema.ikincil) }
                        }
                    }
                    .disabled(hazirlaniyor)
                }
            }
            .temaSatiri()

            Section {
                Toggle("Anonim kullanım verileri", isOn: $analizRizasi)
                    .tint(Tema.ana)
            } footer: {
                Text("Açık rızan isteğe bağlı. İstediğin zaman buradan geri alabilirsin.")
            }
            .temaSatiri()
        }
        .temaListesi()
        .navigationTitle("Gizlilik ve veriler")
        .navigationBarTitleDisplayMode(.inline)
        .hataUyarisi($hata)
    }

    private func bilgi(_ sembol: String, _ baslik: String, _ aciklama: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SimgeKutusu(sembol: sembol, boyut: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(baslik).font(.subheadline.weight(.semibold))
                Text(aciklama).font(.footnote).foregroundStyle(Tema.ikincil)
            }
        }
        .padding(.vertical, 2)
    }

    // Bütün işlemleri sayfa sayfa çekip CSV dosyası hazırlar
    private func csvHazirla() {
        hazirlaniyor = true
        Task {
            defer { hazirlaniyor = false }
            do {
                var hepsi: [Islem] = []
                var sayfa = 1
                while true {
                    let parca: [Islem] = try await APIClient.shared.getir(
                        "islemler", sorgu: ["sayfa": "\(sayfa)", "boyut": "100"])
                    hepsi += parca
                    if parca.count < 100 { break }
                    sayfa += 1
                }
                var satirlar = ["tarih;tur;tutar;kategori;hesap;aciklama"]
                for i in hepsi {
                    let aciklama = (i.aciklama ?? "").replacingOccurrences(of: ";", with: ",")
                    let tutar = String(format: "%.2f", i.tutar).replacingOccurrences(of: ".", with: ",")
                    satirlar.append("\(i.islemTarihi);\(i.tur);\(tutar);\(i.kategoriAdi);\(i.hesapAdi);\(aciklama)")
                }
                let adres = FileManager.default.temporaryDirectory.appendingPathComponent("ogrenci-butce-islemler.csv")
                // Excel'in Türkçe karakterleri doğru açması için başa BOM ekleniyor
                try ("\u{FEFF}" + satirlar.joined(separator: "\n")).write(to: adres, atomically: true, encoding: .utf8)
                csvAdresi = adres
            } catch {
                hata = error.localizedDescription
            }
        }
    }
}

// Uzun metin sayfası (Aydınlatma Metni, Kullanım Koşulları)
private struct MetinEkrani: View {
    let baslik: String
    let metin: String

    var body: some View {
        ScrollView {
            Text(metin)
                .font(.subheadline)
                .foregroundStyle(Tema.yazi)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
        .background(Tema.zemin)
        .navigationTitle(baslik)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Hukuki metinler: TASLAK. Yayından önce bir uzmana kontrol ettirilmeli,
// köşeli parantezli yerler doldurulmalı.
enum Hukuk {
    static let aydinlatma = """
    Bu metin 6698 sayılı Kişisel Verilerin Korunması Kanunu kapsamında hazırlanmış bir TASLAKTIR.

    Veri sorumlusu: [AD SOYAD / ŞİRKET], [İLETİŞİM E-POSTASI]

    İşlenen veriler: ad, soyad, e-posta adresi, şifrenin geri döndürülemez özeti, üniversite, profil fotoğrafı ve uygulamaya girdiğin gelir, gider, hesap, bütçe ve hedef kayıtları.

    Amaç: hesabını oluşturmak, bütçe takibi hizmetini sunmak ve güvenliği sağlamak.

    Hukuki sebep: sözleşmenin kurulması ve ifası (KVKK m.5/2-c). Anonim kullanım verileri yalnızca açık rızanla işlenir.

    Aktarım: verilerin üçüncü kişilere satılmaz. Sunucu hizmeti [SUNUCU SAĞLAYICI, ÜLKE] üzerinden sağlanır.

    Saklama süresi: hesabın açık olduğu sürece. Hesabını sildiğinde verilerin kalıcı olarak silinir.

    Hakların (KVKK m.11): verilerinin işlenip işlenmediğini öğrenme, düzeltilmesini veya silinmesini isteme ve diğer hakların için [İLETİŞİM E-POSTASI] adresine yazabilirsin.
    """

    static let kosullar = """
    Bu metin bir TASLAKTIR.

    Öğrenci Bütçe, kişisel bütçe takibi için bir araçtır; finansal danışmanlık vermez ve banka hesaplarına bağlanmaz.

    Girdiğin bilgilerin doğruluğundan sen sorumlusun. Hesabını istediğin zaman Ben › Hesabı sil ile kapatabilirsin.

    Sorular için: [İLETİŞİM E-POSTASI]
    """
}
