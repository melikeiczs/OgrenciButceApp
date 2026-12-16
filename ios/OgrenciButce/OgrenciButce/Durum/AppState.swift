import SwiftUI

// "Kaydederek çık" ile telefonda hatırlanan hesap.
// Şifre ASLA saklanmaz; sadece e-posta, ad ve küçük fotoğraf.
struct HatirlananHesap: Codable, Equatable {
    let eposta: String
    let ad: String
    var foto: Data?
}

// Uygulamanın genel durumu: kim giriş yaptı, hangi ana ekran gösterilecek.
// Bütün ekranlar buna @Environment(AppState.self) ile ulaşır.
@Observable
final class AppState {
    enum AnaEkran {
        case yukleniyor   // açılışta token kontrol ediliyor
        case acilis       // giriş yapılmamış: Tanıtım / Giriş / Kayıt
        case kurulum      // yeni kayıt: kurulum sihirbazı
        case uygulama     // sekmeli ana uygulama
    }

    var ekran: AnaEkran = .yukleniyor
    var kullanici: Kullanici?
    var profilFoto: Data?
    var hatirlananHesap: HatirlananHesap?

    // Bir işlem/bütçe/hedef/hesap eklenince ya da silinince artar.
    // Ekranlar .task(id: durum.degisiklik) ile buna bakar ve verisini yeniler.
    var degisiklik = 0

    @MainActor
    func veriDegisti() { degisiklik += 1 }

    private let api = APIClient.shared
    private let hatirlamaAnahtari = "hatirlananHesap"

    init() {
        if let veri = UserDefaults.standard.data(forKey: hatirlamaAnahtari) {
            hatirlananHesap = try? JSONDecoder().decode(HatirlananHesap.self, from: veri)
        }
        api.oturumBittiginde = { [weak self] in
            Task { @MainActor in self?.oturumuKapat() }
        }
    }

    // Uygulama açılınca: kayıtlı token varsa kullanıcıyı getir
    @MainActor
    func baslat() async {
        guard let token = Keychain.tokenOku() else {
            ekran = .acilis
            return
        }
        api.token = token
        do {
            let k: Kullanici = try await api.getir("auth/ben")
            girisYapildi(k)
            await fotoYenile()
        } catch {
            // Sunucuya ulaşılamadıysa da giriş ekranına dön; token silinmez,
            // 401 geldiyse oturumBittiginde zaten silmiştir.
            ekran = .acilis
        }
    }

    // MARK: Giriş / kayıt

    @MainActor
    func girisYap(eposta: String, sifre: String) async throws {
        let cevap: OturumCevabi = try await api.getir(
            "auth/giris", metot: "POST",
            govde: GirisIstegi(eposta: eposta, sifre: sifre))
        oturumuAc(cevap)
        await fotoYenile()
    }

    @MainActor
    func kayitOl(ad: String, soyad: String, eposta: String, sifre: String) async throws {
        let cevap: OturumCevabi = try await api.getir(
            "auth/kayit", metot: "POST",
            govde: KayitIstegi(ad: ad, soyad: soyad, eposta: eposta, sifre: sifre))
        oturumuAc(cevap)
    }

    // Kurulum sihirbazı (boş istek = "Şimdilik atla")
    @MainActor
    func kurulumuTamamla(_ istek: KurulumIstegi) async throws {
        let cevap: KurulumCevabi = try await api.getir("kurulum", metot: "POST", govde: istek)
        kullanici = cevap.kullanici
        ekran = .uygulama
    }

    // MARK: Çıkış

    // hesabiHatirla true ise sonraki girişte sadece şifre sorulur
    @MainActor
    func cikis(hesabiHatirla: Bool) {
        if hesabiHatirla, let k = kullanici {
            hatirla(HatirlananHesap(eposta: k.eposta, ad: k.ad, foto: profilFoto))
        } else {
            hesabiUnut()
        }
        oturumuKapat()
    }

    @MainActor
    func hesabiUnut() {
        hatirlananHesap = nil
        UserDefaults.standard.removeObject(forKey: hatirlamaAnahtari)
    }

    @MainActor
    func hesabiSil() async throws {
        try await api.calistir("auth/ben", metot: "DELETE")
        hesabiUnut()
        oturumuKapat()
    }

    // MARK: Profil

    @MainActor
    func profiliGuncelle(ad: String, soyad: String, aylikGelir: Double?, universiteId: Int?) async throws {
        kullanici = try await api.getir(
            "auth/ben", metot: "PUT",
            govde: ProfilIstegi(ad: ad, soyad: soyad, aylikGelirTahmini: aylikGelir, universiteId: universiteId))
    }

    // Fotoğraf JPEG olarak gönderilir (küçültme işini ekran yapar)
    @MainActor
    func fotoGuncelle(_ jpeg: Data) async throws {
        struct FotoIstegi: Encodable { let foto: String }
        kullanici = try await api.getir(
            "auth/ben/foto", metot: "PUT",
            govde: FotoIstegi(foto: jpeg.base64EncodedString()))
        profilFoto = jpeg
    }

    @MainActor
    func fotoSil() async throws {
        kullanici = try await api.getir("auth/ben/foto", metot: "DELETE")
        profilFoto = nil
    }

    @MainActor
    func fotoYenile() async {
        guard kullanici?.fotoVar == true else {
            profilFoto = nil
            return
        }
        profilFoto = try? await api.veriGetir("auth/ben/foto")
    }

    // MARK: Yardımcılar

    @MainActor
    private func oturumuAc(_ cevap: OturumCevabi) {
        Keychain.tokenKaydet(cevap.token)
        api.token = cevap.token
        girisYapildi(cevap.kullanici)
    }

    @MainActor
    private func girisYapildi(_ k: Kullanici) {
        kullanici = k
        ekran = k.kurulumTamamlandi ? .uygulama : .kurulum
    }

    @MainActor
    private func oturumuKapat() {
        Keychain.tokenSil()
        api.token = nil
        kullanici = nil
        profilFoto = nil
        ekran = .acilis
    }

    private func hatirla(_ hesap: HatirlananHesap) {
        hatirlananHesap = hesap
        if let veri = try? JSONEncoder().encode(hesap) {
            UserDefaults.standard.set(veri, forKey: hatirlamaAnahtari)
        }
    }
}
