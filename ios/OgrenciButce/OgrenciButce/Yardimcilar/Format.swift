import SwiftUI

/// Para ve tarih biçimlendirme yardımcıları
enum Fmt {
    static let tr = Locale(identifier: "tr_TR")

    /// 6842.5 -> "6.842,50 ₺"
    static func para(_ deger: Double) -> String {
        deger.formatted(.currency(code: "TRY").locale(tr))
    }

    /// 6842.5 -> "6.843 ₺" (kuruşsuz, kartlarda kısa gösterim için)
    static func paraKisa(_ deger: Double) -> String {
        deger.formatted(.currency(code: "TRY").precision(.fractionLength(0)).locale(tr))
    }

    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let ayYilBicimi: DateFormatter = {
        let f = DateFormatter()
        f.locale = tr
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    /// "2026-12-07" -> Date
    static func isoTarih(_ metin: String) -> Date { iso.date(from: metin) ?? .now }
    /// Date -> "2026-12-07" (API'ye gönderirken)
    static func isoMetin(_ tarih: Date) -> String { iso.string(from: tarih) }

    /// "7 Ara 2026"
    static func tarihKisa(_ tarih: Date) -> String {
        tarih.formatted(.dateTime.day().month(.abbreviated).year().locale(tr))
    }

    /// (2026, 12) -> "Aralık 2026"
    static func ayYil(_ yil: Int, _ ay: Int) -> String {
        let tarih = Calendar.current.date(from: DateComponents(year: yil, month: ay, day: 1)) ?? .now
        return ayYilBicimi.string(from: tarih).capitalized(with: tr)
    }

    /// "1.250,50" ve "1250.50" yazımlarını sayıya çevirir
    static func sayi(_ metin: String) -> Double? {
        let t = metin.trimmingCharacters(in: .whitespaces)
        let s = t.contains(",")
            ? t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            : t
        return Double(s)
    }
}

/// Veritabanındaki ikon adlarını SF Symbols karşılıklarına çevirir
func sfSembol(_ ikon: String) -> String {
    switch ikon {
    case "school": return "graduationcap.fill"
    case "family": return "figure.2.and.child.holdinghands"
    case "work": return "briefcase.fill"
    case "bank": return "building.columns.fill"
    case "add": return "plus.circle.fill"
    case "home": return "house.fill"
    case "restaurant": return "fork.knife"
    case "cart": return "cart.fill"
    case "bus": return "bus.fill"
    case "receipt": return "doc.text.fill"
    case "book": return "book.fill"
    case "movie": return "film.fill"
    case "checkroom": return "tshirt.fill"
    case "health": return "cross.case.fill"
    case "subscriptions": return "play.rectangle.fill"
    case "savings": return "banknote.fill"
    case "more": return "ellipsis.circle.fill"
    default: return "tag.fill"
    }
}

/// Seçili ay (ay seçicilerde kullanılır)
struct Donem: Hashable {
    var yil: Int
    var ay: Int

    static var simdi: Donem {
        let c = Calendar.current.dateComponents([.year, .month], from: .now)
        return Donem(yil: c.year!, ay: c.month!)
    }

    func kaydir(_ fark: Int) -> Donem {
        let takvim = Calendar.current
        let baslangic = takvim.date(from: DateComponents(year: yil, month: ay, day: 1))!
        let yeni = takvim.date(byAdding: .month, value: fark, to: baslangic)!
        let c = takvim.dateComponents([.year, .month], from: yeni)
        return Donem(yil: c.year!, ay: c.month!)
    }

    var sorgu: [String: String] { ["yil": String(yil), "ay": String(ay)] }
    var baslik: String { Fmt.ayYil(yil, ay) }
    var buAyMi: Bool { self == .simdi }
}
