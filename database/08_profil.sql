-- =============================================================
--  Öğrenci Bütçe - SQL Server
--  08) PROFİL: ÜNİVERSİTELER ve PROFİL FOTOĞRAFI
--  schema_mssql.sql (00-05) çalıştırıldıktan SONRA çalıştırılır.
--  Tekrar çalıştırılabilir: var olan tablo/sütun/kayıtları atlar.
--
--  Yeni ilişkiler:
--    universiteler      1 ──< N  kullanicilar         (kullanicilar.universite_id, isteğe bağlı)
--    kullanicilar       1 ──  1  profil_fotograflari  (birincil anahtar aynı zamanda yabancı anahtar)
-- =============================================================
USE OgrenciButce;
GO

-- -------------------------------------------------------------
-- 1) ÜNİVERSİTELER (kaynak: YÖK listesi, 2018 - 206 üniversite)
-- -------------------------------------------------------------
IF OBJECT_ID(N'dbo.universiteler', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.universiteler (
        universite_id  INT IDENTITY(1,1) NOT NULL,
        ad             NVARCHAR(150)  NOT NULL,
        il             NVARCHAR(30)   NOT NULL,

        CONSTRAINT pk_universiteler   PRIMARY KEY (universite_id),
        CONSTRAINT uq_universite_ad   UNIQUE (ad)
    );
END;
GO

-- -------------------------------------------------------------
-- 2) KULLANICILAR tablosuna üniversite sütunu (yabancı anahtar)
--    Üniversite silinirse kullanıcı silinmez, sütunu NULL olur.
-- -------------------------------------------------------------
IF COL_LENGTH(N'dbo.kullanicilar', N'universite_id') IS NULL
BEGIN
    ALTER TABLE dbo.kullanicilar
        ADD universite_id INT NULL
            CONSTRAINT fk_kullanici_universite
            FOREIGN KEY REFERENCES dbo.universiteler(universite_id)
            ON DELETE SET NULL;
END;
GO

-- -------------------------------------------------------------
-- 3) PROFİL FOTOĞRAFLARI (kullanıcı ile bire bir ilişki)
--    Fotoğraf ayrı tabloda tutulur; böylece kullanicilar tablosu
--    her sorguda büyük resim verisini taşımaz.
--    Kullanıcı silinince fotoğrafı da CASCADE ile silinir.
-- -------------------------------------------------------------
IF OBJECT_ID(N'dbo.profil_fotograflari', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.profil_fotograflari (
        kullanici_id       INT             NOT NULL,
        foto               VARBINARY(MAX)  NOT NULL,              -- JPEG baytları
        icerik_turu        VARCHAR(20)     NOT NULL CONSTRAINT df_foto_tur DEFAULT 'image/jpeg',
        guncelleme_tarihi  DATETIME2(0)    NOT NULL CONSTRAINT df_foto_tarih DEFAULT SYSDATETIME(),

        CONSTRAINT pk_profil_fotograflari PRIMARY KEY (kullanici_id),
        CONSTRAINT fk_foto_kullanici
            FOREIGN KEY (kullanici_id) REFERENCES dbo.kullanicilar(kullanici_id)
            ON DELETE CASCADE,
        CONSTRAINT ck_foto_tur    CHECK (icerik_turu IN ('image/jpeg', 'image/png')),
        CONSTRAINT ck_foto_boyut  CHECK (DATALENGTH(foto) <= 1048576)     -- en fazla 1 MB
    );
END;
GO

-- -------------------------------------------------------------
-- 4) ÜNİVERSİTE LİSTESİ
--    Sadece tabloda olmayanlar eklenir (NOT EXISTS), tekrar çalıştırmak güvenli.
-- -------------------------------------------------------------
INSERT INTO dbo.universiteler (ad, il)
SELECT v.ad, v.il
FROM (VALUES
    (N'Abdullah Gül Üniversitesi', N'Kayseri'),
    (N'Acıbadem Mehmet Ali Aydınlar Üniversitesi', N'İstanbul'),
    (N'Adana Bilim ve Teknoloji Üniversitesi', N'Adana'),
    (N'Adıyaman Üniversitesi', N'Adıyaman'),
    (N'Afyon Kocatepe Üniversitesi', N'Afyonkarahisar'),
    (N'Afyonkarahisar Sağlık Bilimleri Üniversitesi', N'Afyonkarahisar'),
    (N'Akdeniz Üniversitesi', N'Antalya'),
    (N'Aksaray Üniversitesi', N'Aksaray'),
    (N'Alanya Alaaddin Keykubat Üniversitesi', N'Antalya'),
    (N'Alanya Hamdullah Emin Paşa Üniversitesi', N'Antalya'),
    (N'Altınbaş Üniversitesi', N'İstanbul'),
    (N'Amasya Üniversitesi', N'Amasya'),
    (N'Anadolu Üniversitesi', N'Eskişehir'),
    (N'Anka Teknoloji Üniversitesi', N'Ankara'),
    (N'Ankara Hacı Bayram Veli Üniversitesi', N'Ankara'),
    (N'Ankara Medipol Üniversitesi', N'Ankara'),
    (N'Ankara Müzik ve Güzel Sanatlar Üniversitesi', N'Ankara'),
    (N'Ankara Sosyal Bilimler Üniversitesi', N'Ankara'),
    (N'Ankara Yıldırım Beyazıt Üniversitesi', N'Ankara'),
    (N'Ankara Üniversitesi', N'Ankara'),
    (N'Antalya Akev Üniversitesi', N'Antalya'),
    (N'Antalya Bilim Üniversitesi', N'Antalya'),
    (N'Ardahan Üniversitesi', N'Ardahan'),
    (N'Artvin Çoruh Üniversitesi', N'Artvin'),
    (N'Atatürk Üniversitesi', N'Erzurum'),
    (N'Ataşehir Adıgüzel Meslek Yüksekokulu', N'İstanbul'),
    (N'Atılım Üniversitesi', N'Ankara'),
    (N'Avrasya Üniversitesi', N'Trabzon'),
    (N'Avrupa Meslek Yüksekokulu', N'İstanbul'),
    (N'Aydın Adnan Menderes Üniversitesi', N'Aydın'),
    (N'Ağrı İbrahim Çeçen Üniversitesi', N'Ağrı'),
    (N'Bahçeşehir Üniversitesi', N'İstanbul'),
    (N'Balıkesir Üniversitesi', N'Balıkesir'),
    (N'Bandırma Onyedi Eylül Üniversitesi', N'Balıkesir'),
    (N'Bartın Üniversitesi', N'Bartın'),
    (N'Batman Üniversitesi', N'Batman'),
    (N'Bayburt Üniversitesi', N'Bayburt'),
    (N'Başkent Üniversitesi', N'Ankara'),
    (N'Beykent Üniversitesi', N'İstanbul'),
    (N'Beykoz Üniversitesi', N'İstanbul'),
    (N'Bezm-i Âlem Vakıf Üniversitesi', N'İstanbul'),
    (N'Bilecik Şeyh Edebali Üniversitesi', N'Bilecik'),
    (N'Bingöl Üniversitesi', N'Bingöl'),
    (N'Biruni Üniversitesi', N'İstanbul'),
    (N'Bitlis Eren Üniversitesi', N'Bitlis'),
    (N'Bolu Abant İzzet Baysal Üniversitesi', N'Bolu'),
    (N'Boğaziçi Üniversitesi', N'İstanbul'),
    (N'Burdur Mehmet Akif Ersoy Üniversitesi', N'Burdur'),
    (N'Bursa Teknik Üniversitesi', N'Bursa'),
    (N'Bursa Uludağ Üniversitesi', N'Bursa'),
    (N'Dicle Üniversitesi', N'Diyarbakır'),
    (N'Dokuz Eylül Üniversitesi', N'İzmir'),
    (N'Doğuş Üniversitesi', N'İstanbul'),
    (N'Düzce Üniversitesi', N'Düzce'),
    (N'Ege Üniversitesi', N'İzmir'),
    (N'Erciyes Üniversitesi', N'Kayseri'),
    (N'Erzincan Binali Yıldırım Üniversitesi', N'Erzincan'),
    (N'Erzurum Teknik Üniversitesi', N'Erzurum'),
    (N'Eskişehir Osmangazi Üniversitesi', N'Eskişehir'),
    (N'Eskişehir Teknik Üniversitesi', N'Eskişehir'),
    (N'Faruk Saraç Tasarım Meslek Yüksekokulu', N'Bursa'),
    (N'Fatih Sultan Mehmet Vakıf Üniversitesi', N'İstanbul'),
    (N'Fenerbahçe Üniversitesi', N'İstanbul'),
    (N'Fırat Üniversitesi', N'Elazığ'),
    (N'Galatasaray Üniversitesi', N'İstanbul'),
    (N'Gazi Üniversitesi', N'Ankara'),
    (N'Gaziantep Bilim ve Teknoloji Üniversitesi', N'Gaziantep'),
    (N'Gaziantep Üniversitesi', N'Gaziantep'),
    (N'Gebze Teknik Üniversitesi', N'Kocaeli'),
    (N'Giresun Üniversitesi', N'Giresun'),
    (N'Gümüşhane Üniversitesi', N'Gümüşhane'),
    (N'Hacettepe Üniversitesi', N'Ankara'),
    (N'Hakkari Üniversitesi', N'Hakkari'),
    (N'Haliç Üniversitesi', N'İstanbul'),
    (N'Harran Üniversitesi', N'Şanlıurfa'),
    (N'Hasan Kalyoncu Üniversitesi', N'Gaziantep'),
    (N'Hatay Mustafa Kemal Üniversitesi', N'Hatay'),
    (N'Hitit Üniversitesi', N'Çorum'),
    (N'Isparta Uygulamalı Bilimler Üniversitesi', N'Isparta'),
    (N'Iğdır Üniversitesi', N'Iğdır'),
    (N'Işık Üniversitesi', N'İstanbul'),
    (N'KTO Karatay Üniversitesi', N'Konya'),
    (N'Kadir Has Üniversitesi', N'İstanbul'),
    (N'Kafkas Üniversitesi', N'Kars'),
    (N'Kahramanmaraş Sütçü İmam Üniversitesi', N'Kahramanmaraş'),
    (N'Kahramanmaraş İstiklal Üniversitesi', N'Kahramanmaraş'),
    (N'Kapadokya Üniversitesi', N'Nevşehir'),
    (N'Karabük Üniversitesi', N'Karabük'),
    (N'Karadeniz Teknik Üniversitesi', N'Trabzon'),
    (N'Karamanoğlu Mehmetbey Üniversitesi', N'Karaman'),
    (N'Kastamonu Üniversitesi', N'Kastamonu'),
    (N'Kayseri Üniversitesi', N'Kayseri'),
    (N'Kilis 7 Aralık Üniversitesi', N'Kilis'),
    (N'Kocaeli Üniversitesi', N'Kocaeli'),
    (N'Konya Gıda ve Tarım Üniversitesi', N'Konya'),
    (N'Konya Teknik Üniversitesi', N'Konya'),
    (N'Koç Üniversitesi', N'İstanbul'),
    (N'Kütahya Dumlupınar Üniversitesi', N'Kütahya'),
    (N'Kütahya Sağlık Bilimleri Üniversitesi', N'Kütahya'),
    (N'Kırklareli Üniversitesi', N'Kırklareli'),
    (N'Kırıkkale Üniversitesi', N'Kırıkkale'),
    (N'Kırşehir Ahi Evran Üniversitesi', N'Kırşehir'),
    (N'Lokman Hekim Üniversitesi', N'Ankara'),
    (N'MEF Üniversitesi', N'İstanbul'),
    (N'Malatya Turgut Özal Üniversitesi', N'Malatya'),
    (N'Maltepe Üniversitesi', N'İstanbul'),
    (N'Manisa Celâl Bayar Üniversitesi', N'Manisa'),
    (N'Mardin Artuklu Üniversitesi', N'Mardin'),
    (N'Marmara Üniversitesi', N'İstanbul'),
    (N'Mersin Üniversitesi', N'Mersin'),
    (N'Mimar Sinan Güzel Sanatlar Üniversitesi', N'İstanbul'),
    (N'Munzur Üniversitesi', N'Tunceli'),
    (N'Muğla Sıtkı Koçman Üniversitesi', N'Muğla'),
    (N'Muş Alparslan Üniversitesi', N'Muş'),
    (N'Necmettin Erbakan Üniversitesi', N'Konya'),
    (N'Nevşehir Hacı Bektaş Veli Üniversitesi', N'Nevşehir'),
    (N'Niğde Ömer Halisdemir Üniversitesi', N'Niğde'),
    (N'Nişantaşı Üniversitesi', N'İstanbul'),
    (N'Nuh Naci Yazgan Üniversitesi', N'Kayseri'),
    (N'OSTİM Teknik Üniversitesi', N'Ankara'),
    (N'Ondokuz Mayıs Üniversitesi', N'Samsun'),
    (N'Ordu Üniversitesi', N'Ordu'),
    (N'Orta Doğu Teknik Üniversitesi', N'Ankara'),
    (N'Osmaniye Korkut Ata Üniversitesi', N'Osmaniye'),
    (N'Pamukkale Üniversitesi', N'Denizli'),
    (N'Piri Reis Üniversitesi', N'İstanbul'),
    (N'Recep Tayyip Erdoğan Üniversitesi', N'Rize'),
    (N'SANKO Üniversitesi', N'Gaziantep'),
    (N'Sabancı Üniversitesi', N'İstanbul'),
    (N'Sakarya Uygulamalı Bilimler Üniversitesi', N'Sakarya'),
    (N'Sakarya Üniversitesi', N'Sakarya'),
    (N'Samsun Üniversitesi', N'Rize'),
    (N'Sağlık Bilimleri Üniversitesi', N'İstanbul'),
    (N'Selçuk Üniversitesi', N'Konya'),
    (N'Semerkand Bilim ve Medeniyet Üniversitesi', N'İstanbul'),
    (N'Siirt Üniversitesi', N'Siirt'),
    (N'Sinop Üniversitesi', N'Sinop'),
    (N'Sivas Bilim ve Teknoloji Üniversitesi', N'Sivas'),
    (N'Sivas Cumhuriyet Üniversitesi', N'Sivas'),
    (N'Süleyman Demirel Üniversitesi', N'Isparta'),
    (N'TED Üniversitesi', N'Ankara'),
    (N'TOBB Ekonomi ve Teknoloji Üniversitesi', N'Ankara'),
    (N'Tarsus Üniversitesi', N'Mersin'),
    (N'Tekirdağ Namık Kemal Üniversitesi', N'Tekirdağ'),
    (N'Tokat Gaziosmanpaşa Üniversitesi', N'Tokat'),
    (N'Toros Üniversitesi', N'Mersin'),
    (N'Trabzon Üniversitesi', N'Trabzon'),
    (N'Trakya Üniversitesi', N'Edirne'),
    (N'Türk Hava Kurumu Üniversitesi', N'Ankara'),
    (N'Türk-Alman Üniversitesi', N'İstanbul'),
    (N'Türk-Japon Bilim ve Teknoloji Üniversitesi', N'İstanbul'),
    (N'Türkiye Uluslararası İslam, Bilim ve Teknoloji Üniversitesi', N'İstanbul'),
    (N'Ufuk Üniversitesi', N'Ankara'),
    (N'Uşak Üniversitesi', N'Uşak'),
    (N'Van Yüzüncü Yıl Üniversitesi', N'Van'),
    (N'Yalova Üniversitesi', N'Yalova'),
    (N'Yaşar Üniversitesi', N'İzmir'),
    (N'Yeditepe Üniversitesi', N'İstanbul'),
    (N'Yozgat Bozok Üniversitesi', N'Yozgat'),
    (N'Yüksek İhtisas Üniversitesi', N'Ankara'),
    (N'Yıldız Teknik Üniversitesi', N'İstanbul'),
    (N'Zonguldak Bülent Ecevit Üniversitesi', N'Zonguldak'),
    (N'Çanakkale Onsekiz Mart Üniversitesi', N'Çanakkale'),
    (N'Çankaya Üniversitesi', N'Ankara'),
    (N'Çankırı Karatekin Üniversitesi', N'Çankırı'),
    (N'Çağ Üniversitesi', N'Mersin'),
    (N'Çukurova Üniversitesi', N'Adana'),
    (N'Özyeğin Üniversitesi', N'İstanbul'),
    (N'Üsküdar Üniversitesi', N'İstanbul'),
    (N'İbn Haldun Üniversitesi', N'İstanbul'),
    (N'İhsan Doğramacı Bilkent Üniversitesi', N'Ankara'),
    (N'İnönü Üniversitesi', N'Malatya'),
    (N'İskenderun Teknik Üniversitesi', N'Hatay'),
    (N'İstanbul 29 Mayıs Üniversitesi', N'İstanbul'),
    (N'İstanbul Arel Üniversitesi', N'İstanbul'),
    (N'İstanbul Atlas Üniversitesi', N'İstanbul'),
    (N'İstanbul Aydın Üniversitesi', N'İstanbul'),
    (N'İstanbul Ayvansaray Üniversitesi', N'İstanbul'),
    (N'İstanbul Bilgi Üniversitesi', N'İstanbul'),
    (N'İstanbul Bilim Üniversitesi', N'İstanbul'),
    (N'İstanbul Esenyurt Üniversitesi', N'İstanbul'),
    (N'İstanbul Gedik Üniversitesi', N'İstanbul'),
    (N'İstanbul Gelişim Üniversitesi', N'İstanbul'),
    (N'İstanbul Kent Üniversitesi', N'İstanbul'),
    (N'İstanbul Kültür Üniversitesi', N'İstanbul'),
    (N'İstanbul Medeniyet Üniversitesi', N'İstanbul'),
    (N'İstanbul Medipol Üniversitesi', N'İstanbul'),
    (N'İstanbul Okan Üniversitesi', N'İstanbul'),
    (N'İstanbul Rumeli Üniversitesi', N'İstanbul'),
    (N'İstanbul Sabahattin Zaim Üniversitesi', N'İstanbul'),
    (N'İstanbul Teknik Üniversitesi', N'İstanbul'),
    (N'İstanbul Ticaret Üniversitesi', N'İstanbul'),
    (N'İstanbul Yeni Yüzyıl Üniversitesi', N'İstanbul'),
    (N'İstanbul Üniversitesi', N'İstanbul'),
    (N'İstanbul Üniversitesi - Cerrahpaşa', N'İstanbul'),
    (N'İstanbul Şehir Üniversitesi', N'İstanbul'),
    (N'İstanbul Şişli Meslek Yüksekokulu', N'İstanbul'),
    (N'İstinye Üniversitesi', N'İstanbul'),
    (N'İzmir Bakırçay Üniversitesi', N'İzmir'),
    (N'İzmir Demokrasi Üniversitesi', N'İzmir'),
    (N'İzmir Ekonomi Üniversitesi', N'İzmir'),
    (N'İzmir Katip Çelebi Üniversitesi', N'İzmir'),
    (N'İzmir Kavram Meslek Yüksekokulu', N'İstanbul'),
    (N'İzmir Tınaztepe Üniversitesi', N'İzmir'),
    (N'İzmir Yüksek Teknoloji Enstitüsü', N'İzmir'),
    (N'Şırnak Üniversitesi', N'Şırnak')
) AS v(ad, il)
WHERE NOT EXISTS (SELECT 1 FROM dbo.universiteler u WHERE u.ad = v.ad);
GO

-- -------------------------------------------------------------
-- 5) KONTROL
-- -------------------------------------------------------------
SELECT COUNT(*) AS universite_sayisi FROM dbo.universiteler;

SELECT TOP (10) il, COUNT(*) AS universite_sayisi
FROM dbo.universiteler
GROUP BY il
ORDER BY universite_sayisi DESC;
GO
