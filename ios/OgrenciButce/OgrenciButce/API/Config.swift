import Foundation

enum Config {
    /// API adresi
    /// - Simülatör: Mac'te çalışan API'ye localhost ile ulaşır
    /// - App Store sürümü: ileride HTTPS'li gerçek sunucu adresi yazılacak
    #if DEBUG
    static let apiAdresi = "http://localhost:3000/api"
    #else
    static let apiAdresi = "https://api.alanadiniz.com/api"
    #endif
}
