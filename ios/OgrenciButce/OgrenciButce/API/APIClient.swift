import Foundation

// API'den gelen hata. Sunucu { "hata": "..." } gönderir; o mesaj kullanıcıya gösterilir.
struct APIHatasi: LocalizedError {
    let mesaj: String
    let durumKodu: Int

    var errorDescription: String? { mesaj }
    var oturumBitti: Bool { durumKodu == 401 }
}

private struct HataGovdesi: Decodable {
    let hata: String
}

// Bütün ağ istekleri buradan geçer.
// - Alan adları otomatik çevrilir: Swift'teki "islemTarihi" <-> API'deki "islem_tarihi"
// - Giriş yapılmışsa her isteğe "Authorization: Bearer <token>" eklenir
final class APIClient {
    static let shared = APIClient()

    // Giriş yapınca AppState doldurur, çıkışta boşaltır
    var token: String?

    // Sunucu 401 döndürürse (oturum süresi doldu) AppState'e haber vermek için
    var oturumBittiginde: (() -> Void)?

    private let oturum: URLSession = {
        let ayar = URLSessionConfiguration.default
        ayar.timeoutIntervalForRequest = 20
        return URLSession(configuration: ayar)
    }()

    private let cozucu: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private let kodlayici: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    private init() {}

    // JSON döndüren istekler. Örnek:
    //   let hesaplar: [Hesap] = try await APIClient.shared.getir("hesaplar")
    func getir<T: Decodable>(
        _ yol: String,
        metot: String = "GET",
        sorgu: [String: String] = [:],
        govde: (any Encodable)? = nil
    ) async throws -> T {
        let veri = try await gonder(yol, metot: metot, sorgu: sorgu, govde: govde)
        do {
            return try cozucu.decode(T.self, from: veri)
        } catch {
            #if DEBUG
            print("Çözümleme hatası (\(yol)):", error)
            #endif
            throw APIHatasi(mesaj: "Sunucudan beklenmeyen bir cevap geldi", durumKodu: 0)
        }
    }

    // Cevabı önemsiz olan istekler (DELETE gibi, 204 döner)
    func calistir(_ yol: String, metot: String, govde: (any Encodable)? = nil) async throws {
        _ = try await gonder(yol, metot: metot, sorgu: [:], govde: govde)
    }

    // Ham veri (profil fotoğrafı gibi)
    func veriGetir(_ yol: String) async throws -> Data {
        try await gonder(yol, metot: "GET", sorgu: [:], govde: nil)
    }

    private func gonder(
        _ yol: String,
        metot: String,
        sorgu: [String: String],
        govde: (any Encodable)?
    ) async throws -> Data {
        var adres = Config.apiAdresi.appending(path: yol)
        if !sorgu.isEmpty {
            adres = adres.appending(queryItems: sorgu
                .sorted { $0.key < $1.key }
                .map { URLQueryItem(name: $0.key, value: $0.value) })
        }

        var istek = URLRequest(url: adres)
        istek.httpMethod = metot
        istek.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token {
            istek.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let govde {
            istek.setValue("application/json", forHTTPHeaderField: "Content-Type")
            istek.httpBody = try kodlayici.encode(govde)
        }

        let veri: Data
        let yanit: URLResponse
        do {
            (veri, yanit) = try await oturum.data(for: istek)
        } catch {
            throw APIHatasi(mesaj: "Sunucuya bağlanılamadı. İnternet bağlantını kontrol et.", durumKodu: 0)
        }

        let kod = (yanit as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(kod) else {
            let mesaj = (try? cozucu.decode(HataGovdesi.self, from: veri))?.hata ?? "Bir hata oluştu (\(kod))"
            if kod == 401, token != nil {
                oturumBittiginde?()
            }
            throw APIHatasi(mesaj: mesaj, durumKodu: kod)
        }
        return veri
    }
}
