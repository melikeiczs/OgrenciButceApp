-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  06) GENEL TEST: trigger + view + prosedür birlikte
--  Önce 00-05 arası dosyalar çalıştırılmış olmalı.
--  Her şey bir transaction içinde yapılır ve sonunda GERİ ALINIR;
--  veritabanında iz bırakmaz. İstediğin kadar tekrar çalıştırabilirsin.
-- =============================================================
USE OgrenciButce;
GO

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRAN;

    -- 1) Kayıt: yeni kullanıcı (trigger otomatik "Nakit" hesabı açar)
    INSERT INTO dbo.kullanicilar (ad, soyad, eposta, sifre_hash)
    VALUES (N'Deneme', N'Öğrenci', N'deneme@ornek.com', N'x');
    DECLARE @k INT = SCOPE_IDENTITY();

    -- 2) Kurulum sihirbazı: gelir 9.000, nakit 500, banka 3.000,
    --    Yemek 3.000 ve Ulaşım 800 bütçesi, "Yaz tatili" hedefi
    DECLARE @butceler NVARCHAR(MAX) = (
        SELECT k.kategori_id, v.limit_tutar
          FROM (VALUES (N'Yemek', 3000.00), (N'Ulaşım', 800.00)) AS v (ad, limit_tutar)
          JOIN dbo.kategoriler k
            ON k.ad = v.ad AND k.tur = N'gider' AND k.kullanici_id IS NULL
        FOR JSON PATH
    );
    SELECT N'2a) Sihirbazdan gelen bütçe JSON''u' AS adim, @butceler AS json;

    EXEC dbo.sp_ilk_kurulum
         @kullanici_id = @k, @yil = 2026, @ay = 12,
         @aylik_gelir  = 9000,
         @nakit_bakiye = 500,
         @banka_adi    = N'Ziraat Bankası', @banka_bakiye = 3000,
         @butceler     = @butceler,
         @hedef_adi    = N'Yaz tatili', @hedef_tutar = 15000, @hedef_tarihi = '2027-06-30';
         -- Beklenen: 2 hesap, toplam bakiye 3.500, 2 bütçe, 1 hedef

    DECLARE @nakit INT = (SELECT hesap_id FROM dbo.hesaplar WHERE kullanici_id = @k AND ad = N'Nakit');
    DECLARE @banka INT = (SELECT hesap_id FROM dbo.hesaplar WHERE kullanici_id = @k AND ad = N'Ziraat Bankası');

    -- 3) Aralık ayı işlemleri
    INSERT INTO dbo.islemler (kullanici_id, hesap_id, kategori_id, tur, tutar, aciklama, islem_tarihi)
    SELECT @k, v.hesap_id, k.kategori_id, k.tur, v.tutar, v.aciklama, v.tarih
      FROM (VALUES
            (@banka, N'KYK Kredisi',       4000.00, N'Aralık kredisi',  CAST('2026-12-01' AS DATE)),
            (@nakit, N'Yemek',              185.50, N'Yemekhane',       CAST('2026-12-02' AS DATE)),
            (@banka, N'Yemek',             2400.00, N'Market + kafe',   CAST('2026-12-05' AS DATE)),
            (@banka, N'Ulaşım',             950.00, N'Akbil + taksi',   CAST('2026-12-06' AS DATE)),
            (@banka, N'Kitap / Kırtasiye',  350.00, NULL,               CAST('2026-12-06' AS DATE))
           ) AS v (hesap_id, kategori_adi, tutar, aciklama, tarih)
      JOIN dbo.kategoriler k ON k.ad = v.kategori_adi AND k.kullanici_id IS NULL;

    SELECT N'3) Hesap bakiyeleri (Nakit 314,50 / Ziraat 3.300)' AS adim, ad, baslangic_bakiye, bakiye
      FROM dbo.hesaplar WHERE kullanici_id = @k ORDER BY hesap_id;

    -- 4) View: aylık özet
    SELECT N'4) vw_aylik_ozet (gelir 4.000 / gider 3.885,50 / net 114,50)' AS adim, *
      FROM dbo.vw_aylik_ozet WHERE kullanici_id = @k;

    -- 5) View: bütçe durumu
    SELECT N'5) vw_butce_durumu (Yemek %86,2 yaklasti / Ulaşım %118,8 asildi)' AS adim,
           kategori_adi, limit_tutar, harcanan, kalan, yuzde, durum
      FROM dbo.vw_butce_durumu WHERE kullanici_id = @k ORDER BY yuzde DESC;

    -- 6) View: işlem detayı
    SELECT N'6) vw_islem_detay (5 işlem)' AS adim, islem_tarihi, tur, kategori_adi, hesap_adi, tutar, aciklama
      FROM dbo.vw_islem_detay WHERE kullanici_id = @k ORDER BY islem_tarihi, islem_id;

    -- 7) Prosedür: kategori dağılımı
    --    Beklenen: Yemek %66,5 / Ulaşım %24,5 / Kitap %9,0
    EXEC dbo.sp_kategori_dagilimi @kullanici_id = @k, @yil = 2026, @ay = 12, @tur = N'gider';

    -- 8) Prosedür: hedefe 1.000 TL ekle (bankadan)
    --    Beklenen: biriken 1.000, yüzde 6,7
    DECLARE @hedef INT = (SELECT hedef_id FROM dbo.birikim_hedefleri WHERE kullanici_id = @k);
    EXEC dbo.sp_hedefe_para_ekle
         @kullanici_id = @k, @hedef_id = @hedef, @hesap_id = @banka,
         @tutar = 1000, @tarih = '2026-12-07';

    SELECT N'8) Hedefe aktarım sonrası (Ziraat 2.300 olmalı)' AS adim, ad, bakiye
      FROM dbo.hesaplar WHERE kullanici_id = @k ORDER BY hesap_id;

    -- Test bitti: her şeyi geri al
    ROLLBACK;
    SELECT N'✅ Test tamamlandı, tüm değişiklikler geri alındı' AS sonuc;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SELECT N'❌ Test sırasında hata' AS sonuc,
           ERROR_NUMBER()    AS hata_no,
           ERROR_MESSAGE()   AS hata_mesaji,
           ERROR_PROCEDURE() AS yer,
           ERROR_LINE()      AS satir;
END CATCH;
GO

-- Geri alındı mı? (0 olmalı)
SELECT COUNT(*) AS kalan_deneme_kullanicisi
  FROM dbo.kullanicilar WHERE eposta = N'deneme@ornek.com';
GO
