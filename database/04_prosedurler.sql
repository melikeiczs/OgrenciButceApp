-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  04) STORED PROCEDURE'LER
--  Önce 01, 02 ve 03 çalıştırılmış olmalı.
--
--  Hata numaraları (API bunları kullanıcıya 400 olarak döndürür):
--    50001-50003  trigger'lar (02_triggerlar.sql)
--    50010-50013  sp_hedefe_para_ekle
--    50020-50023  sp_ilk_kurulum
--
--  Not: Docker'daki SQL Server UTC saatiyle çalışır (Türkiye'den
--  3 saat geri). Bu yüzden "bugün" ve "bu ay" bilgisi API'den
--  parametre olarak gönderilir.
-- =============================================================
USE OgrenciButce;
GO

-- -------------------------------------------------------------
-- 1) Kategori dağılımı: bir ayda hangi kategoriye ne kadar
--    harcandı / ne kadar gelir geldi, toplamın yüzde kaçı
--    Kullanım: Özet ekranındaki halka grafik
-- -------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_kategori_dagilimi
    @kullanici_id INT,
    @yil          SMALLINT,
    @ay           TINYINT,
    @tur          NVARCHAR(5) = N'gider'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @baslangic DATE = DATEFROMPARTS(@yil, @ay, 1);
    DECLARE @bitis     DATE = DATEADD(MONTH, 1, @baslangic);

    SELECT  k.kategori_id,
            k.ad   AS kategori_adi,
            k.ikon,
            k.renk,
            SUM(i.tutar) AS toplam,
            COUNT(*)     AS islem_sayisi,
            -- SUM(...) OVER (): bütün kategorilerin genel toplamı (pencere fonksiyonu)
            CAST(ROUND(SUM(i.tutar) * 100.0 / SUM(SUM(i.tutar)) OVER (), 1) AS DECIMAL(5,1)) AS yuzde
    FROM    dbo.islemler i
    JOIN    dbo.kategoriler k ON k.kategori_id = i.kategori_id
    WHERE   i.kullanici_id = @kullanici_id
      AND   i.tur = @tur
      AND   i.islem_tarihi >= @baslangic
      AND   i.islem_tarihi <  @bitis
    GROUP BY k.kategori_id, k.ad, k.ikon, k.renk
    ORDER BY toplam DESC;
END;
GO

-- -------------------------------------------------------------
-- 2) Birikim hedefine para ekle (TRANSACTION örneği)
--    İki iş birlikte yapılır, biri başarısız olursa ikisi de geri alınır:
--      a) hedefin biriken tutarı artar
--      b) seçilen hesaptan "Birikim" kategorisinde gider düşülür
--         (bakiye trigger ile otomatik azalır)
-- -------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_hedefe_para_ekle
    @kullanici_id INT,
    @hedef_id     INT,
    @hesap_id     INT,
    @tutar        DECIMAL(12,2),
    @tarih        DATE = NULL          -- boşsa bugünün tarihi
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   -- herhangi bir hatada transaction'ı otomatik geri al

    BEGIN TRY
        IF @tutar IS NULL OR @tutar <= 0
            THROW 50013, N'Tutar sıfırdan büyük olmalı', 1;

        BEGIN TRAN;

        IF NOT EXISTS (SELECT 1 FROM dbo.hesaplar
                        WHERE hesap_id = @hesap_id AND kullanici_id = @kullanici_id)
            THROW 50011, N'Hesap bulunamadı', 1;

        DECLARE @kategori_id INT = (
            SELECT kategori_id FROM dbo.kategoriler
             WHERE kullanici_id IS NULL AND ad = N'Birikim' AND tur = N'gider');
        IF @kategori_id IS NULL
            THROW 50012, N'Birikim kategorisi bulunamadı', 1;

        UPDATE dbo.birikim_hedefleri
           SET biriken_tutar = biriken_tutar + @tutar
         WHERE hedef_id = @hedef_id AND kullanici_id = @kullanici_id;

        IF @@ROWCOUNT = 0
            THROW 50010, N'Hedef bulunamadı', 1;

        INSERT INTO dbo.islemler (kullanici_id, hesap_id, kategori_id, tur, tutar, aciklama, islem_tarihi)
        VALUES (@kullanici_id, @hesap_id, @kategori_id, N'gider', @tutar,
                N'Birikim hedefine aktarım', ISNULL(@tarih, CAST(SYSDATETIME() AS DATE)));

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;   -- hatayı API'ye ilet
    END CATCH;

    -- Güncel hedef bilgisini döndür
    SELECT hedef_id, ad, hedef_tutar, biriken_tutar, hedef_tarihi,
           CAST(ROUND(biriken_tutar * 100.0 / hedef_tutar, 1) AS DECIMAL(7,1)) AS yuzde
      FROM dbo.birikim_hedefleri
     WHERE hedef_id = @hedef_id;
END;
GO

-- -------------------------------------------------------------
-- 3) İLK KURULUM (kayıttan sonraki sihirbaz)
--    Sihirbazda girilen her şey tek bir TRANSACTION içinde kaydedilir:
--      - aylık gelir tahmini, kurulum_tamamlandi = 1
--      - Nakit hesabının başlangıç bakiyesi
--      - (isteğe bağlı) bir banka hesabı
--      - (isteğe bağlı) seçilen kategoriler için bu ayın bütçeleri
--      - (isteğe bağlı) ilk birikim hedefi
--    Bütçeler JSON olarak gelir, OPENJSON ile tabloya çevrilir:
--      '[{"kategori_id":7,"limit_tutar":3000},{"kategori_id":9,"limit_tutar":800}]'
-- -------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_ilk_kurulum
    @kullanici_id  INT,
    @yil           SMALLINT,
    @ay            TINYINT,
    @aylik_gelir   DECIMAL(12,2) = NULL,
    @nakit_bakiye  DECIMAL(12,2) = 0,
    @banka_adi     NVARCHAR(60)  = NULL,
    @banka_bakiye  DECIMAL(12,2) = 0,
    @butceler      NVARCHAR(MAX) = NULL,
    @hedef_adi     NVARCHAR(80)  = NULL,
    @hedef_tutar   DECIMAL(12,2) = NULL,
    @hedef_tarihi  DATE          = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRAN;

        IF NOT EXISTS (SELECT 1 FROM dbo.kullanicilar WHERE kullanici_id = @kullanici_id)
            THROW 50020, N'Kullanıcı bulunamadı', 1;

        IF EXISTS (SELECT 1 FROM dbo.kullanicilar
                    WHERE kullanici_id = @kullanici_id AND kurulum_tamamlandi = 1)
            THROW 50021, N'Kurulum zaten tamamlanmış', 1;

        -- a) Kullanıcı bilgisi
        UPDATE dbo.kullanicilar
           SET aylik_gelir_tahmini = @aylik_gelir,
               kurulum_tamamlandi  = 1
         WHERE kullanici_id = @kullanici_id;

        -- b) Nakit hesabı (kayıtta trigger ile 0 TL olarak açılmıştı)
        --    UPDATE'in sağ tarafındaki sütunlar ESKİ değerleri verir.
        UPDATE dbo.hesaplar
           SET bakiye           = bakiye + (ISNULL(@nakit_bakiye, 0) - baslangic_bakiye),
               baslangic_bakiye = ISNULL(@nakit_bakiye, 0)
         WHERE kullanici_id = @kullanici_id AND ad = N'Nakit';

        -- c) Banka hesabı (bakiye trigger ile başlangıç bakiyesine eşitlenir)
        IF NULLIF(LTRIM(RTRIM(@banka_adi)), N'') IS NOT NULL
            INSERT INTO dbo.hesaplar (kullanici_id, ad, tur, baslangic_bakiye)
            VALUES (@kullanici_id, LTRIM(RTRIM(@banka_adi)), N'banka', ISNULL(@banka_bakiye, 0));

        -- d) Bütçeler (JSON listesi)
        IF @butceler IS NOT NULL
        BEGIN
            IF ISJSON(@butceler) = 0
                THROW 50022, N'Bütçe listesi geçersiz', 1;

            DECLARE @liste TABLE (kategori_id INT, limit_tutar DECIMAL(12,2));

            INSERT INTO @liste (kategori_id, limit_tutar)
            SELECT kategori_id, limit_tutar
              FROM OPENJSON(@butceler)
              WITH (kategori_id INT           '$.kategori_id',
                    limit_tutar DECIMAL(12,2) '$.limit_tutar');

            -- Her kategori bir GİDER kategorisi olmalı ve bu kullanıcıya (veya sisteme) ait olmalı
            IF EXISTS (
                SELECT 1
                  FROM @liste l
                  LEFT JOIN dbo.kategoriler k
                         ON k.kategori_id = l.kategori_id
                        AND k.tur = N'gider'
                        AND (k.kullanici_id IS NULL OR k.kullanici_id = @kullanici_id)
                 WHERE k.kategori_id IS NULL
            )
                THROW 50023, N'Bütçe sadece gider kategorilerine konabilir', 1;

            INSERT INTO dbo.butceler (kullanici_id, kategori_id, yil, ay, limit_tutar)
            SELECT @kullanici_id, kategori_id, @yil, @ay, limit_tutar
              FROM @liste;
        END;

        -- e) İlk birikim hedefi
        IF NULLIF(LTRIM(RTRIM(@hedef_adi)), N'') IS NOT NULL AND @hedef_tutar IS NOT NULL
            INSERT INTO dbo.birikim_hedefleri (kullanici_id, ad, hedef_tutar, hedef_tarihi)
            VALUES (@kullanici_id, LTRIM(RTRIM(@hedef_adi)), @hedef_tutar, @hedef_tarihi);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH;

    -- Kurulum özeti
    SELECT  u.kullanici_id,
            u.kurulum_tamamlandi,
            u.aylik_gelir_tahmini,
            (SELECT COUNT(*)  FROM dbo.hesaplar          WHERE kullanici_id = u.kullanici_id) AS hesap_sayisi,
            (SELECT SUM(bakiye) FROM dbo.hesaplar        WHERE kullanici_id = u.kullanici_id) AS toplam_bakiye,
            (SELECT COUNT(*)  FROM dbo.butceler          WHERE kullanici_id = u.kullanici_id) AS butce_sayisi,
            (SELECT COUNT(*)  FROM dbo.birikim_hedefleri WHERE kullanici_id = u.kullanici_id) AS hedef_sayisi
      FROM  dbo.kullanicilar u
     WHERE  u.kullanici_id = @kullanici_id;
END;
GO

-- Kontrol: oluşan prosedürler (3 satır olmalı)
SELECT name AS prosedur_adi FROM sys.procedures ORDER BY name;
GO
