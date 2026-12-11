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
