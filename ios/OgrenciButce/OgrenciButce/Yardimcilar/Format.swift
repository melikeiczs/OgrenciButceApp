import Foundation

// Para, tarih ve simge dönüşümleri. Bütün ekranlar buradaki fonksiyonları kullanır.
enum Format {
    private static let turkce = Locale(identifier: "tr_TR")

    private static let sayi: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = turkce
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static let tamSayi: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = turkce
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f
    }()

    // 1240.5 -> "1.240,50 ₺"
    static func para(_ tutar: Double) -> String {
        "\(sayi.string(from: NSNumber(value: tutar)) ?? "0,00") ₺"
    }

    // 1240.5 -> "1.241 ₺" (kısa gösterim, özet kartları için)
    static func kisaPara(_ tutar: Double) -> String {
        "\(tamSayi.string(from: NSNumber(value: tutar)) ?? "0") ₺"
    }

    // İşaretli: gelir için "+400,00 ₺", gider için "−45,00 ₺"
    static func isaretliPara(_ tutar: Double, gelir: Bool) -> String {
        (gelir ? "+" : "−") + para(abs(tutar))
    }

    // Kullanıcının yazdığı tutarı sayıya çevirir.
    // "6.500" -> 6500, "1.250,50" -> 1250.5, "12,5" -> 12.5, "12.5" -> 12.5
    // Geçersizse ya da boşsa nil döner.
    static func sayiOku(_ metin: String) -> Double? {
        var s = metin
            .replacingOccurrences(of: "₺", with: "")
            .replacingOccurrences(of: " ", with: "")
        if s.isEmpty { return nil }

        if s.contains(",") {
            // Türkçe yazım: nokta binlik, virgül ondalık
            s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if let nokta = s.lastIndex(of: "."),
                  s.filter({ $0 == "." }).count == 1,
                  s.distance(from: nokta, to: s.endIndex) - 1 <= 2 {
            // "12.5" gibi: nokta ondalık sayılır
        } else {
            // "6.500" ya da "1.250.000": noktalar binlik ayırıcı
            s = s.replacingOccurrences(of: ".", with: "")
        }

        guard let sayi = Double(s), sayi >= 0 else { return nil }
        return (sayi * 100).rounded() / 100
    }

    // Düzenleme formuna konacak metin: 1250.5 -> "1250,50", 45 -> "45"
    static func duzenlemeMetni(_ tutar: Double) -> String {
        if tutar == tutar.rounded() { return String(Int(tutar)) }
        return String(format: "%.2f", tutar).replacingOccurrences(of: ".", with: ",")
    }

    // MARK: Tarih

    private static let kisaAylar = ["Oca", "Şub", "Mar", "Nis", "May", "Haz",
                                    "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"]

    // 12 -> "Ara"
    static func kisaAy(_ ay: Int) -> String {
        (1...12).contains(ay) ? kisaAylar[ay - 1] : "\(ay)"
    }

    // Bu ayın bitmesine kaç gün var (bugün dahil)
    static func ayinKalanGunu(_ tarih: Date = Date()) -> Int {
        let takvim = Calendar.current
        let gunSayisi = takvim.range(of: .day, in: .month, for: tarih)?.count ?? 30
        return gunSayisi - takvim.component(.day, from: tarih) + 1
    }

    // Şu anki yıl ve ay
    static func buAy() -> (yil: Int, ay: Int) {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        return (c.year ?? 2026, c.month ?? 1)
    }

    private static let apiTarihi: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let gunAy: DateFormatter = {
        let f = DateFormatter()
        f.locale = turkce
        f.dateFormat = "d MMMM"
        return f
    }()

    private static let ayYil: DateFormatter = {
        let f = DateFormatter()
        f.locale = turkce
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    // Date -> "2026-12-16" (API'ye gönderirken)
    static func apiTarih(_ tarih: Date) -> String { apiTarihi.string(from: tarih) }

    // "2026-12-16" -> Date
    static func tarih(_ metin: String) -> Date? { apiTarihi.date(from: metin) }

    // "2026-12-16" -> "Bugün" / "Dün" / "14 Aralık"
    static func gunAdi(_ metin: String) -> String {
        guard let t = tarih(metin) else { return metin }
        let takvim = Calendar.current
        if takvim.isDateInToday(t) { return "Bugün" }
        if takvim.isDateInYesterday(t) { return "Dün" }
        return gunAy.string(from: t)
    }

    // (2026, 12) -> "Aralık 2026"
    static func ayAdi(yil: Int, ay: Int) -> String {
        let t = Calendar.current.date(from: DateComponents(year: yil, month: ay, day: 1)) ?? Date()
        return ayYil.string(from: t).capitalized(with: turkce)
    }

    // MARK: Simgeler (veritabanındaki ikon adı -> SF Symbols)

    static func sembol(_ ikon: String?) -> String {
        switch ikon {
        case "school": return "graduationcap"
        case "family": return "figure.2.and.child.holdinghands"
        case "work": return "briefcase"
        case "bank": return "building.columns"
        case "add": return "plus.circle"
        case "home": return "house"
        case "restaurant": return "fork.knife"
        case "cart": return "cart"
        case "bus": return "bus"
        case "receipt": return "doc.text"
        case "book": return "book"
        case "movie": return "film"
        case "checkroom": return "tshirt"
        case "health": return "cross.case"
        case "subscriptions": return "repeat"
        case "savings": return "banknote"
        case "coffee": return "cup.and.saucer"
        case "more": return "ellipsis.circle"
        default: return "square.grid.2x2"
        }
    }

    static func hesapSembolu(_ tur: String) -> String {
        switch tur {
        case "nakit": return "banknote"
        case "banka": return "building.columns"
        case "kredi_karti": return "creditcard"
        default: return "ellipsis.circle"
        }
    }

    static func hesapTuruAdi(_ tur: String) -> String {
        switch tur {
        case "nakit": return "Nakit"
        case "banka": return "Banka hesabı"
        case "kredi_karti": return "Kredi kartı"
        default: return "Diğer"
        }
    }
}
