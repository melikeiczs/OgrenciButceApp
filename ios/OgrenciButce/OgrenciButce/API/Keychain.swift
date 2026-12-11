import Foundation
import Security

/// Oturum anahtarını iPhone'un güvenli kasasında (Keychain) saklar
enum Keychain {
    private static let servis = "com.melike.OgrenciButce"
    private static let hesap = "oturumAnahtari"

    static func kaydet(_ token: String) {
        sil()   // varsa eskisini kaldır
        let sorgu: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servis,
            kSecAttrAccount as String: hesap,
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemAdd(sorgu as CFDictionary, nil)
    }

    static func oku() -> String? {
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

    static func sil() {
        let sorgu: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servis,
            kSecAttrAccount as String: hesap,
        ]
        SecItemDelete(sorgu as CFDictionary)
    }
}
