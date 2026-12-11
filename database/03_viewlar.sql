-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  03) VIEW'LAR (raporlama için hazır sorgular)
--  Önce 01_tablolar.sql çalıştırılmış olmalı.
--
--  View = kaydedilmiş bir SELECT sorgusu. Tablo gibi sorgulanır
--  ama veri tutmaz; her çağrıldığında güncel veriyi hesaplar.
--  Not: SQL Server'da view içinde ORDER BY kullanılamaz;
--  sıralama, view'u sorgularken yapılır.
-- =============================================================
USE OgrenciButce;
GO

-- -------------------------------------------------------------
-- 1) Aylık özet: kullanıcı ve ay bazında gelir, gider, net
--    Kullanım: Özet ekranı ve aylık trend grafiği
-- -------------------------------------------------------------
CREATE OR ALTER VIEW dbo.vw_aylik_ozet
AS
SELECT  kullanici_id,
        YEAR(islem_tarihi)  AS yil,
        MONTH(islem_tarihi) AS ay,
        SUM(CASE WHEN tur = N'gelir' THEN tutar ELSE 0 END)      AS toplam_gelir,
        SUM(CASE WHEN tur = N'gider' THEN tutar ELSE 0 END)      AS toplam_gider,
        SUM(CASE WHEN tur = N'gelir' THEN tutar ELSE -tutar END) AS net,
        COUNT(*)                                                 AS islem_sayisi
FROM    dbo.islemler
GROUP BY kullanici_id, YEAR(islem_tarihi), MONTH(islem_tarihi);
GO

-- -------------------------------------------------------------
-- 2) Bütçe durumu: limit, harcanan, kalan, yüzde ve durum
--    Kullanım: Planla > Bütçe ekranı
--    Ayın işlemlerini bulmak için YEAR()/MONTH() yerine tarih
--    aralığı kullanılıyor; böylece islem_tarihi indeksi işe yarar.
-- -------------------------------------------------------------
CREATE OR ALTER VIEW dbo.vw_butce_durumu
AS
SELECT  b.butce_id,
        b.kullanici_id,
        b.kategori_id,
        k.ad    AS kategori_adi,
        k.ikon,
        k.renk,
        b.yil,
        b.ay,
        b.limit_tutar,
        ISNULL(SUM(i.tutar), 0)                 AS harcanan,
        b.limit_tutar - ISNULL(SUM(i.tutar), 0) AS kalan,
        CAST(ROUND(ISNULL(SUM(i.tutar), 0) * 100.0 / b.limit_tutar, 1) AS DECIMAL(7,1)) AS yuzde,
        CASE
            WHEN ISNULL(SUM(i.tutar), 0) > b.limit_tutar          THEN N'asildi'
            WHEN ISNULL(SUM(i.tutar), 0) >= b.limit_tutar * 0.8   THEN N'yaklasti'
            ELSE N'normal'
        END AS durum
FROM    dbo.butceler b
JOIN    dbo.kategoriler k ON k.kategori_id = b.kategori_id
LEFT JOIN dbo.islemler i
       ON  i.kullanici_id = b.kullanici_id
       AND i.kategori_id  = b.kategori_id
       AND i.tur = N'gider'
       AND i.islem_tarihi >= DATEFROMPARTS(b.yil, b.ay, 1)
       AND i.islem_tarihi <  DATEADD(MONTH, 1, DATEFROMPARTS(b.yil, b.ay, 1))
GROUP BY b.butce_id, b.kullanici_id, b.kategori_id, k.ad, k.ikon, k.renk,
         b.yil, b.ay, b.limit_tutar;
GO

-- -------------------------------------------------------------
-- 3) İşlem detayı: işlemler + kategori ve hesap adları
--    Kullanım: İşlemler listesi, son işlemler, işlem düzenleme
-- -------------------------------------------------------------
CREATE OR ALTER VIEW dbo.vw_islem_detay
AS
SELECT  i.islem_id,
        i.kullanici_id,
        i.tur,
        i.tutar,
        i.aciklama,
        i.islem_tarihi,
        i.kategori_id,
        k.ad   AS kategori_adi,
        k.ikon,
        k.renk,
        i.hesap_id,
        h.ad   AS hesap_adi
FROM    dbo.islemler i
JOIN    dbo.kategoriler k ON k.kategori_id = i.kategori_id
JOIN    dbo.hesaplar    h ON h.hesap_id    = i.hesap_id;
GO

-- Kontrol: oluşan view'lar (3 satır olmalı)
SELECT name AS view_adi FROM sys.views ORDER BY name;
GO
