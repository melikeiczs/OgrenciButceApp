-- #############################################################
--  ÖĞRENCİ BÜTÇE — SQL SERVER ŞEMASI (TEK PARÇA)
--  Bu dosya 00-05 arası dosyaların birleşimidir; veritabanını
--  sıfırdan kurar. DİKKAT: mevcut OgrenciButce veritabanını SİLER.
--  Geliştirme sırasında parçalı dosyalar (00-06) kullanılır;
--  bu dosya ders teslimi ve tek seferde kurulum içindir.
-- #############################################################


-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>> 00_veritabani.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>

-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  00) Veritabanını sıfırdan oluşturur
--  DİKKAT: OgrenciButce veritabanı varsa İÇİNDEKİ HER ŞEYLE SİLİNİR.
--  Sadece kurulumda / baştan başlarken çalıştırın.
-- =============================================================
USE master;
GO

IF DB_ID(N'OgrenciButce') IS NOT NULL
BEGIN
    -- Açık bağlantıları kapatıp veritabanını siler
    ALTER DATABASE OgrenciButce SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE OgrenciButce;
END
GO

-- Turkish_CI_AS: Türkçe sıralama, büyük/küçük harf duyarsız (CI), aksan duyarlı (AS)
CREATE DATABASE OgrenciButce COLLATE Turkish_CI_AS;
GO

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>> 01_tablolar.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>

-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  01) TABLOLAR
--  Önce 00_veritabani.sql çalıştırılmış olmalı.
-- =============================================================
USE OgrenciButce;
GO

-- -------------------------------------------------------------
-- 1) KULLANICILAR
-- -------------------------------------------------------------
CREATE TABLE dbo.kullanicilar (
    kullanici_id        INT IDENTITY(1,1) NOT NULL,
    ad                  NVARCHAR(50)   NOT NULL,
    soyad               NVARCHAR(50)   NOT NULL,
    eposta              NVARCHAR(120)  NOT NULL,
    sifre_hash          NVARCHAR(255)  NOT NULL,          -- bcrypt hash, düz şifre ASLA saklanmaz
    para_birimi         CHAR(3)        NOT NULL CONSTRAINT df_kullanici_para DEFAULT 'TRY',
    aylik_gelir_tahmini DECIMAL(12,2)  NULL,              -- kurulum sihirbazında sorulur
    kurulum_tamamlandi  BIT            NOT NULL CONSTRAINT df_kullanici_kurulum DEFAULT 0,
    olusturma_tarihi    DATETIME2(0)   NOT NULL CONSTRAINT df_kullanici_olusturma DEFAULT SYSDATETIME(),

    CONSTRAINT pk_kullanicilar        PRIMARY KEY (kullanici_id),
    CONSTRAINT uq_kullanici_eposta    UNIQUE (eposta),
    CONSTRAINT ck_kullanici_gelir     CHECK (aylik_gelir_tahmini IS NULL OR aylik_gelir_tahmini >= 0)
);
GO

-- -------------------------------------------------------------
-- 2) KATEGORİLER
--    kullanici_id NULL  -> sistem (varsayılan) kategorisi
--    kullanici_id dolu  -> kullanıcının kendi kategorisi
-- -------------------------------------------------------------
CREATE TABLE dbo.kategoriler (
    kategori_id   INT IDENTITY(1,1) NOT NULL,
    kullanici_id  INT            NULL,
    ad            NVARCHAR(60)   NOT NULL,
    tur           NVARCHAR(5)    NOT NULL,                 -- 'gelir' | 'gider'
    ikon          NVARCHAR(40)   NOT NULL CONSTRAINT df_kategori_ikon DEFAULT N'category',
    renk          CHAR(7)        NOT NULL CONSTRAINT df_kategori_renk DEFAULT '#607D8B',

    CONSTRAINT pk_kategoriler      PRIMARY KEY (kategori_id),
    CONSTRAINT fk_kategori_kullanici
        FOREIGN KEY (kullanici_id) REFERENCES dbo.kullanicilar(kullanici_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_kategori         UNIQUE (kullanici_id, ad, tur),
    CONSTRAINT ck_kategori_tur     CHECK (tur IN (N'gelir', N'gider')),
    CONSTRAINT ck_kategori_renk    CHECK (renk LIKE '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]')
);
GO

-- -------------------------------------------------------------
-- 3) HESAPLAR (Nakit, Banka kartı, Yemek kartı ...)
-- -------------------------------------------------------------
CREATE TABLE dbo.hesaplar (
    hesap_id          INT IDENTITY(1,1) NOT NULL,
    kullanici_id      INT            NOT NULL,
    ad                NVARCHAR(60)   NOT NULL,
    tur               NVARCHAR(12)   NOT NULL CONSTRAINT df_hesap_tur DEFAULT N'nakit',
    baslangic_bakiye  DECIMAL(12,2)  NOT NULL CONSTRAINT df_hesap_baslangic DEFAULT 0,
    bakiye            DECIMAL(12,2)  NOT NULL CONSTRAINT df_hesap_bakiye DEFAULT 0,   -- trigger ile güncellenir

    CONSTRAINT pk_hesaplar         PRIMARY KEY (hesap_id),
    CONSTRAINT fk_hesap_kullanici
        FOREIGN KEY (kullanici_id) REFERENCES dbo.kullanicilar(kullanici_id)
        ON DELETE CASCADE,
    CONSTRAINT uq_hesap            UNIQUE (kullanici_id, ad),
    CONSTRAINT ck_hesap_tur        CHECK (tur IN (N'nakit', N'banka', N'kredi_karti', N'diger'))
);
GO

-- -------------------------------------------------------------
-- 4) İŞLEMLER (para girişi / çıkışı)
--    Hesap ve kategori bağlantısı NO ACTION: içinde işlem olan
--    hesap veya kategori silinemez.
-- -------------------------------------------------------------
CREATE TABLE dbo.islemler (
    islem_id          BIGINT IDENTITY(1,1) NOT NULL,
    kullanici_id      INT            NOT NULL,
    hesap_id          INT            NOT NULL,
    kategori_id       INT            NOT NULL,
    tur               NVARCHAR(5)    NOT NULL,
    tutar             DECIMAL(12,2)  NOT NULL,
    aciklama          NVARCHAR(255)  NULL,
    islem_tarihi      DATE           NOT NULL,
    olusturma_tarihi  DATETIME2(0)   NOT NULL CONSTRAINT df_islem_olusturma DEFAULT SYSDATETIME(),

    CONSTRAINT pk_islemler         PRIMARY KEY (islem_id),
    CONSTRAINT fk_islem_kullanici
        FOREIGN KEY (kullanici_id) REFERENCES dbo.kullanicilar(kullanici_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_islem_hesap
        FOREIGN KEY (hesap_id) REFERENCES dbo.hesaplar(hesap_id),        -- NO ACTION
    CONSTRAINT fk_islem_kategori
        FOREIGN KEY (kategori_id) REFERENCES dbo.kategoriler(kategori_id),  -- NO ACTION
    CONSTRAINT ck_islem_tur        CHECK (tur IN (N'gelir', N'gider')),
    CONSTRAINT ck_islem_tutar      CHECK (tutar > 0)
);
GO

-- Kullanıcının belirli bir aydaki işlemlerini hızlı bulmak için
CREATE INDEX ix_islem_kullanici_tarih ON dbo.islemler (kullanici_id, islem_tarihi);
GO

-- -------------------------------------------------------------
-- 5) BÜTÇELER (kategori bazlı aylık harcama limiti)
--    NOT: SQL Server aynı tabloya birden fazla CASCADE yolu kabul etmez.
--    Kullanıcı silinince bütçeler doğrudan silinir (CASCADE);
--    kategori bağlantısı NO ACTION. Kategori silinirken bütçeleri
--    API önce siler.
-- -------------------------------------------------------------
CREATE TABLE dbo.butceler (
    butce_id      INT IDENTITY(1,1) NOT NULL,
    kullanici_id  INT            NOT NULL,
    kategori_id   INT            NOT NULL,
    yil           SMALLINT       NOT NULL,
    ay            TINYINT        NOT NULL,
    limit_tutar   DECIMAL(12,2)  NOT NULL,

    CONSTRAINT pk_butceler         PRIMARY KEY (butce_id),
    CONSTRAINT fk_butce_kullanici
        FOREIGN KEY (kullanici_id) REFERENCES dbo.kullanicilar(kullanici_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_butce_kategori
        FOREIGN KEY (kategori_id) REFERENCES dbo.kategoriler(kategori_id),  -- NO ACTION
    CONSTRAINT uq_butce            UNIQUE (kullanici_id, kategori_id, yil, ay),
    CONSTRAINT ck_butce_ay         CHECK (ay BETWEEN 1 AND 12),
    CONSTRAINT ck_butce_yil        CHECK (yil BETWEEN 2000 AND 2100),
    CONSTRAINT ck_butce_limit      CHECK (limit_tutar > 0)
);
GO

-- -------------------------------------------------------------
-- 6) BİRİKİM HEDEFLERİ ("Yaz tatili", "Laptop" ...)
-- -------------------------------------------------------------
CREATE TABLE dbo.birikim_hedefleri (
    hedef_id       INT IDENTITY(1,1) NOT NULL,
    kullanici_id   INT            NOT NULL,
    ad             NVARCHAR(80)   NOT NULL,
    hedef_tutar    DECIMAL(12,2)  NOT NULL,
    biriken_tutar  DECIMAL(12,2)  NOT NULL CONSTRAINT df_hedef_biriken DEFAULT 0,
    hedef_tarihi   DATE           NULL,

    CONSTRAINT pk_birikim_hedefleri PRIMARY KEY (hedef_id),
    CONSTRAINT fk_hedef_kullanici
        FOREIGN KEY (kullanici_id) REFERENCES dbo.kullanicilar(kullanici_id)
        ON DELETE CASCADE,
    CONSTRAINT ck_hedef_tutar      CHECK (hedef_tutar > 0),
    CONSTRAINT ck_hedef_biriken    CHECK (biriken_tutar >= 0)
);
GO

-- Kontrol: oluşan tablolar
SELECT name AS tablo FROM sys.tables ORDER BY name;

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>> 02_triggerlar.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>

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



-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>> 03_viewlar.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>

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

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>> 04_prosedurler.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>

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

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>> 05_varsayilan_veriler.sql
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>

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
