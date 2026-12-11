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
