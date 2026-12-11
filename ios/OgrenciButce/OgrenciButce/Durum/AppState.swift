import Foundation
import Observation
import UIKit

/// Kurulum sihirbazının API'den aldığı yanıt
struct KurulumYanit: Decodable {
    let kullanici: Kullanici
    let ozet: KurulumOzeti
}

/// sp_ilk_kurulum prosedürünün döndürdüğü özet
struct KurulumOzeti: Decodable {
    let hesapSayisi: Int
    let toplamBakiye: Double
    let butceSayisi: Int
    let hedefSayisi: Int
}

/// "Kaydederek çık" denince telefonda saklanan bilgiler.
/// Şifre ASLA saklanmaz; bir dahaki girişte sadece şifre sorulur.
struct HatirlananHesap: Codable {
    let eposta: String
    let ad: String
    let soyad: String

    var basHarfler: String {
        "\(ad.prefix(1))\(soyad.prefix(1))".uppercased(with: Locale(identifier: "tr_TR"))
    }
}

/// Uygulama genelindeki durum: oturum, kurulum, profil ve veri yenileme
@MainActor
@Observable
final class AppState {
    let api = APIClient()

    var kullanici: Kullanici?
    var yukleniyor = true

    /// Profil fotoğrafı (API'den bir kez indirilir, ekranlar buradan gösterir)
    var profilFoto: UIImage?

    /// İşlem eklenince/silinince artar; ekranlar bunu izleyip verilerini yeniler
    var veriSurumu = 0

    /// Tanıtım ekranları bir kez gösterilsin diye telefonda saklanır
    var tanitimGoruldu = UserDefaults.standard.bool(forKey: "tanitimGoruldu") {
        didSet { UserDefaults.standard.set(tanitimGoruldu, forKey: "tanitimGoruldu") }
    }

    /// "Kaydederek çık" ile hatırlanan hesap (giriş ekranı sadece şifre sorar)
    var hatirlanan: HatirlananHesap? = AppState.hatirlananiOku() {
        didSet { AppState.hatirlananiYaz(hatirlanan) }
    }

    /// Hatırlanan hesabın küçük profil fotoğrafı (giriş ekranında gösterilir)
    var hatirlananFoto: UIImage? = UserDefaults.standard.data(forKey: "hatirlananFoto").flatMap(UIImage.init(data:))

    init() {
        // Token süresi dolarsa (401) sadece oturum kapanır; hatırlanan hesap silinmez
        api.yetkisizOlunca = { [weak self] in
            self?.oturumuKapat()
        }
    }

    /// Uygulama açılınca: Keychain'de token varsa kullanıcıyı getir
    func baslat() async {
        guard yukleniyor else { return }
        if let token = Keychain.oku() {
            api.token = token
            do {
                kullanici = try await api.get("/auth/ben")
                await fotoYenile()
            } catch {
                api.token = nil
                Keychain.sil()
            }
        }
        yukleniyor = false
    }

    func giris(eposta: String, sifre: String) async throws {
        let yanit: AuthYanit = try await api.post("/auth/giris", ["eposta": eposta, "sifre": sifre])
        oturumAc(yanit)
    }

    func kayit(ad: String, soyad: String, eposta: String, sifre: String) async throws {
        let yanit: AuthYanit = try await api.post("/auth/kayit", [
            "ad": ad, "soyad": soyad, "eposta": eposta, "sifre": sifre,
        ])
        oturumAc(yanit)
    }

    /// Sihirbazda "Atla" denince: boş gövdeyle kurulumu bitirip doğrudan ana ekrana geçer
    func kurulumuTamamla(_ govde: [String: Any] = [:]) async throws {
        let yanit: KurulumYanit = try await api.post("/kurulum", govde)
        kullanici = yanit.kullanici
        veriDegisti()
    }

    /// Sihirbazın verisini gönderir ama ana ekrana hemen geçmez
    /// ("Her şey hazır" ekranı önce gösterilsin diye)
    func kurulumuGonder(_ govde: [String: Any]) async throws -> KurulumYanit {
        try await api.post("/kurulum", govde)
    }

    /// "Uygulamaya başla" düğmesine basınca ana ekrana geçer
    func kurulumuBitir(_ yeniKullanici: Kullanici) {
        kullanici = yeniKullanici
        veriDegisti()
    }

    private func oturumAc(_ yanit: AuthYanit) {
        api.token = yanit.token
        Keychain.kaydet(yanit.token)
        kullanici = yanit.kullanici
        tanitimGoruldu = true
        Task { await fotoYenile() }
    }

    // MARK: - Profil

    /// PUT /api/auth/ben  (ad, soyad, aylık gelir tahmini, üniversite)
    func profiliGuncelle(ad: String, soyad: String, aylikGelir: Double?, universiteId: Int?) async throws {
        // Boş bırakılan alanlar JSON'da null olarak gider (NSNull)
        var govde: [String: Any] = [
            "ad": ad,
            "soyad": soyad,
            "aylik_gelir_tahmini": NSNull(),
            "universite_id": NSNull(),
        ]
        if let aylikGelir { govde["aylik_gelir_tahmini"] = aylikGelir }
        if let universiteId { govde["universite_id"] = universiteId }
        kullanici = try await api.put("/auth/ben", govde)
    }

    /// PUT /api/auth/ben/foto  (küçültülmüş JPEG, base64 olarak)
    func fotoGuncelle(_ jpeg: Data) async throws {
        kullanici = try await api.put("/auth/ben/foto", ["foto": jpeg.base64EncodedString()])
        profilFoto = UIImage(data: jpeg)
    }

    /// DELETE /api/auth/ben/foto
    func fotoSil() async throws {
        try await api.sil("/auth/ben/foto")
        kullanici = try await api.get("/auth/ben")
        profilFoto = nil
    }

    /// Kullanıcının fotoğrafı varsa API'den indirir
    func fotoYenile() async {
        guard kullanici?.fotoVar == true else {
            profilFoto = nil
            return
        }
        if let veri = try? await api.veriGetir("/auth/ben/foto") {
            profilFoto = UIImage(data: veri)
        }
    }

    // MARK: - Çıkış

    /// hesabiHatirla = true  -> "Kaydederek çık": e-posta, ad ve küçük fotoğraf telefonda kalır
    /// hesabiHatirla = false -> "Çıkış yap": hatırlanan bilgiler de silinir
    func cikis(hesabiHatirla: Bool = false) {
        if hesabiHatirla, let k = kullanici {
            hatirlanan = HatirlananHesap(eposta: k.eposta, ad: k.ad, soyad: k.soyad)
            hatirlananFotoyuKaydet(profilFoto)
        } else {
            hesabiUnut()
        }
        oturumuKapat()
    }

    /// Giriş ekranındaki "Başka bir hesapla giriş yap"
    func hesabiUnut() {
        hatirlanan = nil
        hatirlananFotoyuKaydet(nil)
    }

    private func oturumuKapat() {
        api.token = nil
        Keychain.sil()
        kullanici = nil
        profilFoto = nil
    }

    func hesabiSil() async throws {
        try await api.sil("/auth/ben")
        hesabiUnut()
        oturumuKapat()
    }

    func veriDegisti() {
        veriSurumu += 1
    }

    // MARK: - Telefonda saklama (UserDefaults)

    private func hatirlananFotoyuKaydet(_ foto: UIImage?) {
        let kucuk = foto?.kucult(enFazla: 160).jpegData(compressionQuality: 0.7)
        hatirlananFoto = kucuk.flatMap(UIImage.init(data:))
        UserDefaults.standard.set(kucuk, forKey: "hatirlananFoto")
    }

    private static func hatirlananiOku() -> HatirlananHesap? {
        guard let veri = UserDefaults.standard.data(forKey: "hatirlananHesap") else { return nil }
        return try? JSONDecoder().decode(HatirlananHesap.self, from: veri)
    }

    private static func hatirlananiYaz(_ hesap: HatirlananHesap?) {
        let veri = hesap.flatMap { try? JSONEncoder().encode($0) }
        UserDefaults.standard.set(veri, forKey: "hatirlananHesap")
    }
}

extension UIImage {
    /// Uzun kenarı en fazla `enFazla` piksel olacak şekilde küçültür (oran korunur)
    func kucult(enFazla: CGFloat) -> UIImage {
        let uzun = max(size.width, size.height)
        guard uzun > enFazla else { return self }
        let oran = enFazla / uzun
        let yeniBoyut = CGSize(width: (size.width * oran).rounded(), height: (size.height * oran).rounded())
        let bicim = UIGraphicsImageRendererFormat()
        bicim.scale = 1
        return UIGraphicsImageRenderer(size: yeniBoyut, format: bicim).image { _ in
            draw(in: CGRect(origin: .zero, size: yeniBoyut))
        }
    }
}
