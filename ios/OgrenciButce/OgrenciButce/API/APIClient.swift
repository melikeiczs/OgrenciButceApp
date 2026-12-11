import Foundation

/// API'den gelen hata (ör. "E-posta veya şifre hatalı")
struct APIHatasi: LocalizedError {
    let mesaj: String
    var durumKodu: Int? = nil
    var errorDescription: String? { mesaj }
}

/// Node.js API ile konuşan sınıf. JSON gönderir, JWT token ile yetkilendirir.
final class APIClient {
    var token: String?

    /// Token geçersiz olursa (401) çağrılır; kullanıcı giriş ekranına döner
    var yetkisizOlunca: (() -> Void)?

    private let oturum: URLSession = {
        let ayar = URLSessionConfiguration.default
        ayar.timeoutIntervalForRequest = 15
        return URLSession(configuration: ayar)
    }()

    /// API'deki "kategori_adi" gibi alanları Swift'te "kategoriAdi" olarak okur
    private let cozucu: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    // MARK: - Kullanılacak metotlar

    func get<T: Decodable>(_ yol: String, sorgu: [String: String] = [:]) async throws -> T {
        try coz(try await istek("GET", yol, sorgu: sorgu))
    }

    func post<T: Decodable>(_ yol: String, _ govde: [String: Any] = [:]) async throws -> T {
        try coz(try await istek("POST", yol, govde: govde))
    }

    func put<T: Decodable>(_ yol: String, _ govde: [String: Any]) async throws -> T {
        try coz(try await istek("PUT", yol, govde: govde))
    }

    func sil(_ yol: String) async throws {
        _ = try await istek("DELETE", yol)
    }

    /// JSON değil ham veri döndüren adresler için (ör. profil fotoğrafı)
    func veriGetir(_ yol: String) async throws -> Data {
        try await istek("GET", yol)
    }

    // MARK: - İç işleyiş

    private func istek(_ metot: String, _ yol: String,
                       sorgu: [String: String] = [:], govde: [String: Any]? = nil) async throws -> Data {
        guard var parcalar = URLComponents(string: Config.apiAdresi + yol) else {
            throw APIHatasi(mesaj: "Geçersiz adres")
        }
        if !sorgu.isEmpty {
            parcalar.queryItems = sorgu.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let adres = parcalar.url else { throw APIHatasi(mesaj: "Geçersiz adres") }

        var istek = URLRequest(url: adres)
        istek.httpMethod = metot
        istek.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token {
            istek.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let govde {
            istek.httpBody = try JSONSerialization.data(withJSONObject: govde)
        }

        let veri: Data
        let yanit: URLResponse
        do {
            (veri, yanit) = try await oturum.data(for: istek)
        } catch {
            throw APIHatasi(mesaj: "Sunucuya bağlanılamadı. İnternet bağlantını kontrol et.")
        }

        let kod = (yanit as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(kod) { return veri }

        // API hataları { "hata": "mesaj" } biçiminde gelir
        let json = (try? JSONSerialization.jsonObject(with: veri)) as? [String: Any]
        let mesaj = json?["hata"] as? String ?? "Beklenmeyen hata (\(kod))"
        if kod == 401, token != nil { yetkisizOlunca?() }
        throw APIHatasi(mesaj: mesaj, durumKodu: kod)
    }

    private func coz<T: Decodable>(_ veri: Data) throws -> T {
        do {
            return try cozucu.decode(T.self, from: veri)
        } catch {
            #if DEBUG
            print("JSON çözümleme hatası:", error)
            #endif
            throw APIHatasi(mesaj: "Sunucudan gelen veri okunamadı")
        }
    }
}
