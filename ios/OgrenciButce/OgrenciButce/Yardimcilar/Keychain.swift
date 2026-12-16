import Foundation
import Security

// Giriş anahtarı (JWT) iPhone'un şifreli Anahtar Zinciri'nde (Keychain) saklanır.
// UserDefaults'a yazmıyoruz, çünkü orası şifreli değil.
enum Keychain {
    private static let servis = "OgrenciButce"
    private static let hesap = "jwt"

    static func tokenKaydet(_ token: String) {
        tokenSil()
        let sorgu: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servis,
            kSecAttrAccount as String: hesap,
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemAdd(sorgu as CFDictionary, nil)
    }

    static func tokenOku() -> String? {
        let sorgu: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servis,
            kSecAttrAccount as String: hesap,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var sonuc: AnyObject?
        guard SecItemCopyMatching(sorgu as CFDictionary, &sonuc) == errSecSuccess,
              let veri = sonuc as? Data else { return nil }
        return String(data: veri, encoding: .utf8)
    }

    static func tokenSil() {
        let sorgu: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servis,
            kSecAttrAccount as String: hesap,
        ]
        SecItemDelete(sorgu as CFDictionary)
    }
}
