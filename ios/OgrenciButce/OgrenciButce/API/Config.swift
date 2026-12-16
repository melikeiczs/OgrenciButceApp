import Foundation

// Uygulamanın konuşacağı API adresi.
// DEBUG: Xcode'dan simülatörde çalıştırırken (API Mac'te, 127.0.0.1:3000)
// Release: App Store sürümü (sunucu adresi yayına çıkınca değişecek)
enum Config {
    #if DEBUG
    static let apiAdresi = URL(string: "http://127.0.0.1:3000/api")!
    #else
    static let apiAdresi = URL(string: "https://ornek-sunucu.com/api")!
    #endif
}

// Tasarımda olan ama API'si henüz yazılmamış özellikler.
// API hazır olunca buradan true yapılır, ekranlarda kendiliğinden görünür.
enum Ozellikler {
    static let sosyalGiris = false      // Apple ile / Google ile giriş
    static let sifreSifirlama = false   // "Şifremi unuttum"
}
