import Foundation

// API'den gelen JSON'ların Swift karşılıkları.
// Alan adları otomatik çevrilir: "kullanici_id" -> kullaniciId (APIClient'taki ayar).
// Tutarlar SQL Server'da DECIMAL(12,2); burada Double olarak tutuluyor.

struct Kullanici: Codable, Equatable {
    let kullaniciId: Int
    let ad: String
    let soyad: String
    let eposta: String
    let paraBirimi: String?
    let aylikGelirTahmini: Double?
    let kurulumTamamlandi: Bool
    let olusturmaTarihi: String?
    let universiteId: Int?
    let universiteAdi: String?
    let fotoVar: Bool
    let fotoTarihi: String?

    var tamAd: String { "\(ad) \(soyad)" }
    var basHarf: String { String(ad.prefix(1)).uppercased() }
}

struct OturumCevabi: Decodable {
    let token: String
    let kullanici: Kullanici
}

struct Kategori: Codable, Identifiable, Hashable {
    let kategoriId: Int
    let ad: String
    let tur: String          // "gelir" | "gider"
    let ikon: String?
    let renk: String?
    let sistem: Bool         // true: herkese ortak, silinemez

    var id: Int { kategoriId }
}

struct Hesap: Codable, Identifiable, Hashable {
    let hesapId: Int
    let ad: String
    let tur: String          // "nakit" | "banka" | "kredi_karti" | "diger"
    let baslangicBakiye: Double
    let bakiye: Double

    var id: Int { hesapId }
}

struct Islem: Codable, Identifiable, Hashable {
    let islemId: Int
    let tur: String
    let tutar: Double
    let aciklama: String?
    let islemTarihi: String  // "2026-12-16"
    let kategoriId: Int
    let kategoriAdi: String
    let ikon: String?
    let renk: String?
    let hesapId: Int
    let hesapAdi: String

    var id: Int { islemId }
    var gelirMi: Bool { tur == "gelir" }
    var baslik: String {
        if let aciklama, !aciklama.isEmpty { return aciklama }
        return kategoriAdi
    }
}

struct Butce: Codable, Identifiable, Hashable {
    let butceId: Int
    let kategoriId: Int
    let kategoriAdi: String
    let ikon: String?
    let renk: String?
    let yil: Int
    let ay: Int
    let limitTutar: Double
    let harcanan: Double
    let kalan: Double
    let yuzde: Double
    let durum: String        // "normal" | "yaklasti" | "asildi"

    var id: Int { butceId }
    var asildi: Bool { durum == "asildi" }
}

struct Hedef: Codable, Identifiable, Hashable {
    let hedefId: Int
    let ad: String
    let hedefTutar: Double
    let birikenTutar: Double
    let hedefTarihi: String?
    let yuzde: Double

    var id: Int { hedefId }
    var tamamlandi: Bool { birikenTutar >= hedefTutar }
}

struct Ozet: Decodable {
    let yil: Int
    let ay: Int
    let toplamBakiye: Double
    let toplamGelir: Double
    let toplamGider: Double
    let net: Double
    let sonIslemler: [Islem]
}

struct KategoriDagilimi: Decodable, Identifiable {
    let kategoriId: Int
    let kategoriAdi: String
    let ikon: String?
    let renk: String?
    let toplam: Double
    let islemSayisi: Int
    let yuzde: Double

    var id: Int { kategoriId }
}

struct AylikOzet: Decodable, Identifiable {
    let yil: Int
    let ay: Int
    let toplamGelir: Double
    let toplamGider: Double
    let net: Double

    var id: String { "\(yil)-\(ay)" }
}

struct Universite: Decodable, Identifiable, Hashable {
    let universiteId: Int
    let ad: String
    let il: String?

    var id: Int { universiteId }
}

// MARK: - API'ye gönderilen gövdeler

struct GirisIstegi: Encodable {
    let eposta: String
    let sifre: String
}

struct KayitIstegi: Encodable {
    let ad: String
    let soyad: String
    let eposta: String
    let sifre: String
}

struct IslemIstegi: Encodable {
    let hesapId: Int
    let kategoriId: Int
    let tur: String
    let tutar: Double
    let aciklama: String?
    let islemTarihi: String
}

struct ProfilIstegi: Encodable {
    let ad: String
    let soyad: String
    let aylikGelirTahmini: Double?
    let universiteId: Int?
}

struct KurulumIstegi: Encodable {
    struct ButceSecimi: Encodable {
        let kategoriId: Int
        let limitTutar: Double
    }
    struct HedefSecimi: Encodable {
        let ad: String
        let tutar: Double
        let tarih: String?
    }

    var aylikGelir: Double?
    var nakitBakiye: Double?
    var bankaAdi: String?
    var bankaBakiye: Double?
    var butceler: [ButceSecimi]?
    var hedef: HedefSecimi?
}

struct KurulumCevabi: Decodable {
    let kullanici: Kullanici
}

struct ButceIstegi: Encodable {
    let kategoriId: Int
    let limitTutar: Double
    let yil: Int
    let ay: Int
}

struct HedefIstegi: Encodable {
    let ad: String
    let hedefTutar: Double
    let hedefTarihi: String?
}

struct ParaEkleIstegi: Encodable {
    let hesapId: Int
    let tutar: Double
}

struct HesapIstegi: Encodable {
    let ad: String
    let tur: String
    let baslangicBakiye: Double
}

struct KategoriIstegi: Encodable {
    let ad: String
    let tur: String
    let ikon: String
    let renk: String
}
