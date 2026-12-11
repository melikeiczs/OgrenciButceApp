import Foundation

struct Kullanici: Decodable {
    let kullaniciId: Int
    let ad: String
    let soyad: String
    let eposta: String
    let paraBirimi: String
    let aylikGelirTahmini: Double?
    let kurulumTamamlandi: Bool
    let universiteId: Int?
    let universiteAdi: String?
    let fotoVar: Bool?          // profil_fotograflari tablosunda kaydı var mı
    let fotoTarihi: String?

    var tamAd: String { "\(ad) \(soyad)" }
    var basHarfler: String { "\(ad.prefix(1))\(soyad.prefix(1))".uppercased(with: Locale(identifier: "tr_TR")) }
}

/// dbo.universiteler tablosundaki bir satır
struct Universite: Decodable, Identifiable, Hashable {
    let universiteId: Int
    let ad: String
    let il: String

    var id: Int { universiteId }
}

struct AuthYanit: Decodable {
    let token: String
    let kullanici: Kullanici
}

struct Kategori: Decodable, Identifiable, Hashable {
    let kategoriId: Int
    let ad: String
    let tur: String          // "gelir" | "gider"
    let ikon: String
    let renk: String
    let sistem: Bool

    var id: Int { kategoriId }
}

struct Hesap: Decodable, Identifiable, Hashable {
    let hesapId: Int
    let ad: String
    let tur: String          // "nakit" | "banka" | "kredi_karti" | "diger"
    let baslangicBakiye: Double
    let bakiye: Double

    var id: Int { hesapId }
}

struct Islem: Decodable, Identifiable, Hashable {
    let islemId: Int
    let tur: String
    let tutar: Double
    let aciklama: String?
    let islemTarihi: String  // "2026-12-07"
    let kategoriId: Int
    let kategoriAdi: String
    let ikon: String
    let renk: String
    let hesapId: Int
    let hesapAdi: String

    var id: Int { islemId }
    var gelirMi: Bool { tur == "gelir" }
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

struct KategoriToplam: Decodable, Identifiable {
    let kategoriId: Int
    let kategoriAdi: String
    let ikon: String
    let renk: String
    let toplam: Double
    let islemSayisi: Int
    let yuzde: Double

    var id: Int { kategoriId }
}

/// Veritabanındaki vw_butce_durumu view'unun "durum" sütunu
enum ButceDurumu: String, Decodable {
    case normal, yaklasti, asildi
}

struct Butce: Decodable, Identifiable {
    let butceId: Int
    let kategoriId: Int
    let kategoriAdi: String
    let ikon: String
    let renk: String
    let yil: Int
    let ay: Int
    let limitTutar: Double
    let harcanan: Double
    let kalan: Double
    let yuzde: Double
    let durum: ButceDurumu

    var id: Int { butceId }
}

struct Hedef: Decodable, Identifiable {
    let hedefId: Int
    let ad: String
    let hedefTutar: Double
    let birikenTutar: Double
    let hedefTarihi: String?
    let yuzde: Double

    var id: Int { hedefId }
    var tamamlandi: Bool { birikenTutar >= hedefTutar }
}
