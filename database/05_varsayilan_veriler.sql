-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  05) VARSAYILAN (SİSTEM) KATEGORİLERİ
--  kullanici_id = NULL -> herkesin gördüğü sistem kategorileri.
--  ikon adları iOS'ta SF Symbols'e çevrilir (Format.swift > sfSembol).
--  Tekrar çalıştırılırsa aynı kategorileri ikinci kez eklemez.
-- =============================================================
USE OgrenciButce;
GO

INSERT INTO dbo.kategoriler (kullanici_id, ad, tur, ikon, renk)
SELECT NULL, v.ad, v.tur, v.ikon, v.renk
  FROM (VALUES
        (N'Burs',              N'gelir', N'school',        '#2E7D32'),
        (N'Aile Desteği',      N'gelir', N'family',        '#388E3C'),
        (N'Yarı Zamanlı İş',   N'gelir', N'work',          '#43A047'),
        (N'KYK Kredisi',       N'gelir', N'bank',          '#66BB6A'),
        (N'Diğer Gelir',       N'gelir', N'add',           '#81C784'),
        (N'Kira / Yurt',       N'gider', N'home',          '#C62828'),
        (N'Yemek',             N'gider', N'restaurant',    '#EF6C00'),
        (N'Market',            N'gider', N'cart',          '#F9A825'),
        (N'Ulaşım',            N'gider', N'bus',           '#1565C0'),
        (N'Faturalar',         N'gider', N'receipt',       '#6A1B9A'),
        (N'Kitap / Kırtasiye', N'gider', N'book',          '#00838F'),
        (N'Eğlence',           N'gider', N'movie',         '#AD1457'),
        (N'Giyim',             N'gider', N'checkroom',     '#5D4037'),
        (N'Sağlık',            N'gider', N'health',        '#D32F2F'),
        (N'Abonelikler',       N'gider', N'subscriptions', '#455A64'),
        (N'Birikim',           N'gider', N'savings',       '#00695C'),
        (N'Diğer Gider',       N'gider', N'more',          '#757575')
       ) AS v (ad, tur, ikon, renk)
 WHERE NOT EXISTS (
        SELECT 1 FROM dbo.kategoriler k
         WHERE k.kullanici_id IS NULL AND k.ad = v.ad AND k.tur = v.tur
       );
GO

-- Kontrol: 5 gelir + 12 gider = 17 sistem kategorisi
SELECT tur, COUNT(*) AS adet
  FROM dbo.kategoriler
 WHERE kullanici_id IS NULL
 GROUP BY tur;

SELECT kategori_id, ad, tur, ikon, renk
  FROM dbo.kategoriler
 WHERE kullanici_id IS NULL
 ORDER BY tur, kategori_id;
GO
