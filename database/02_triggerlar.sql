-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  02) TRIGGER'LAR
--  Önce 01_tablolar.sql çalıştırılmış olmalı.
--
--  MySQL'den farkı: SQL Server trigger'ı her satır için değil,
--  komut başına BİR KEZ çalışır. Etkilenen bütün satırlar
--  "inserted" (yeni hâl) ve "deleted" (eski hâl) adlı sanal
--  tablolarda gelir. Bu yüzden trigger'lar küme mantığıyla yazılır.
-- =============================================================
USE OgrenciButce;
GO

-- -------------------------------------------------------------
-- 1) Yeni hesap açılınca bakiye = başlangıç bakiyesi
-- -------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_hesap_baslangic
ON dbo.hesaplar
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE h
       SET h.bakiye = i.baslangic_bakiye
      FROM dbo.hesaplar h
      JOIN inserted i ON i.hesap_id = h.hesap_id;
END;
GO

-- -------------------------------------------------------------
-- 2) İşlem kontrolü (ekleme ve güncellemede)
--    a) İşlemin türü, kategorinin türüyle aynı olmalı
--       (gider kategorisine gelir yazılamaz)
--    b) Hesap ve kategori, işlemi yapan kullanıcıya ait olmalı
--       (kategori sistem kategorisi de olabilir)
--    Kural bozulursa THROW ile hata verilir ve komut tamamen geri alınır.
-- -------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_islem_kontrol
ON dbo.islemler
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
          FROM inserted i
          JOIN dbo.kategoriler k ON k.kategori_id = i.kategori_id
         WHERE k.tur <> i.tur
    )
        THROW 50001, N'İşlem türü ile kategori türü uyuşmuyor', 1;

    IF EXISTS (
        SELECT 1
          FROM inserted i
          JOIN dbo.hesaplar h ON h.hesap_id = i.hesap_id
         WHERE h.kullanici_id <> i.kullanici_id
    )
        THROW 50002, N'Hesap bu kullanıcıya ait değil', 1;

    IF EXISTS (
        SELECT 1
          FROM inserted i
          JOIN dbo.kategoriler k ON k.kategori_id = i.kategori_id
         WHERE k.kullanici_id IS NOT NULL
           AND k.kullanici_id <> i.kullanici_id
    )
        THROW 50003, N'Kategori bu kullanıcıya ait değil', 1;
END;
GO

-- -------------------------------------------------------------
-- 3) Hesap bakiyesini işlemlere göre güncelle
--    Tek trigger üç durumu da karşılar:
--      INSERT -> sadece "inserted" dolu  -> yeni etki eklenir
--      DELETE -> sadece "deleted" dolu   -> eski etki geri alınır
--      UPDATE -> ikisi de dolu           -> eski geri alınır, yeni eklenir
--    (İşlemin hesabı değiştirilirse iki hesap da doğru güncellenir.)
--    Gelir bakiyeyi artırır, gider azaltır.
-- -------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_islem_bakiye
ON dbo.islemler
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE h
       SET h.bakiye = h.bakiye + f.fark
      FROM dbo.hesaplar h
      JOIN (
            SELECT hesap_id, SUM(fark) AS fark
              FROM (
                    -- yeni hâl: etkiyi ekle
                    SELECT hesap_id,
                           CASE WHEN tur = N'gelir' THEN tutar ELSE -tutar END AS fark
                      FROM inserted
                    UNION ALL
                    -- eski hâl: etkiyi geri al
                    SELECT hesap_id,
                           CASE WHEN tur = N'gelir' THEN -tutar ELSE tutar END AS fark
                      FROM deleted
                   ) AS degisimler
             GROUP BY hesap_id
           ) AS f ON f.hesap_id = h.hesap_id;
END;
GO

-- -------------------------------------------------------------
-- 4) Yeni kullanıcıya otomatik "Nakit" hesabı aç
-- -------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.trg_kullanici_varsayilan_hesap
ON dbo.kullanicilar
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.hesaplar (kullanici_id, ad, tur, baslangic_bakiye)
    SELECT kullanici_id, N'Nakit', N'nakit', 0
      FROM inserted;
END;
GO


-- =============================================================
--  TEST (her şey bir transaction içinde, sonunda GERİ ALINIR;
--  veritabanında iz bırakmaz)
-- =============================================================
BEGIN TRY
    BEGIN TRAN;

    -- Test kullanıcısı -> otomatik "Nakit" hesabı açılmalı
    INSERT INTO dbo.kullanicilar (ad, soyad, eposta, sifre_hash)
    VALUES (N'Test', N'Kullanıcı', N'test@ornek.com', N'x');
    DECLARE @kullanici INT = SCOPE_IDENTITY();
    DECLARE @hesap INT = (SELECT hesap_id FROM dbo.hesaplar WHERE kullanici_id = @kullanici);

    SELECT N'1) Otomatik hesap (bakiye 0 olmalı)' AS adim, ad, tur, bakiye
      FROM dbo.hesaplar WHERE hesap_id = @hesap;

    -- Test kategorileri
    INSERT INTO dbo.kategoriler (kullanici_id, ad, tur) VALUES (@kullanici, N'Test Gider', N'gider');
    DECLARE @gider INT = SCOPE_IDENTITY();
    INSERT INTO dbo.kategoriler (kullanici_id, ad, tur) VALUES (@kullanici, N'Test Gelir', N'gelir');
    DECLARE @gelir INT = SCOPE_IDENTITY();

    -- Gelir 1000, gider 150 -> bakiye 850
    INSERT INTO dbo.islemler (kullanici_id, hesap_id, kategori_id, tur, tutar, islem_tarihi)
    VALUES (@kullanici, @hesap, @gelir, N'gelir', 1000, '2026-12-01'),
           (@kullanici, @hesap, @gider, N'gider',  150, '2026-12-02');
    SELECT N'2) Gelir 1000 + gider 150 sonrası (850 olmalı)' AS adim, bakiye
      FROM dbo.hesaplar WHERE hesap_id = @hesap;

    -- Gideri 150 -> 100 yap -> bakiye 900
    UPDATE dbo.islemler SET tutar = 100
     WHERE hesap_id = @hesap AND tur = N'gider';
    SELECT N'3) Gider 100''e düşürüldü (900 olmalı)' AS adim, bakiye
      FROM dbo.hesaplar WHERE hesap_id = @hesap;

    -- Gideri sil -> bakiye 1000
    DELETE FROM dbo.islemler
     WHERE hesap_id = @hesap AND tur = N'gider';
    SELECT N'4) Gider silindi (1000 olmalı)' AS adim, bakiye
      FROM dbo.hesaplar WHERE hesap_id = @hesap;

    -- Hatalı işlem: gider kategorisine GELİR yazmaya çalış -> hata vermeli
    INSERT INTO dbo.islemler (kullanici_id, hesap_id, kategori_id, tur, tutar, islem_tarihi)
    VALUES (@kullanici, @hesap, @gider, N'gelir', 50, '2026-12-03');

    -- Buraya gelinirse kontrol trigger'ı çalışmamış demektir
    SELECT N'5) HATA: tür kontrolü çalışmadı!' AS adim;
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SELECT N'5) Tür kontrolü çalıştı (beklenen hata)' AS adim,
           ERROR_NUMBER() AS hata_no,
           ERROR_MESSAGE() AS hata_mesaji;
END CATCH;
GO

-- Test geri alındı mı? (0 olmalı)
SELECT COUNT(*) AS kalan_test_kullanicisi
  FROM dbo.kullanicilar WHERE eposta = N'test@ornek.com';
GO
