# Öğrenci Bütçe

Üniversite öğrencileri için bütçe takip uygulaması. Öğrenci gelir ve giderlerini kaydeder, kategorilere aylık limit koyar, birikim hedeflerine para ayırır. Proje bir **veritabanı dersi** kapsamında geliştirildi; ağırlık ilişkisel veritabanı tasarımındadır.

```
iPhone uygulaması (SwiftUI)  ──HTTP/JSON──▶  REST API (Node.js + Express)  ──SQL──▶  Microsoft SQL Server 2022
```

Uygulama veritabanına doğrudan bağlanmaz; bütün erişim JWT ile korunan API üzerinden yapılır.

## Özellikler

- Kayıt, giriş, "kaydederek çık" (sonraki girişte sadece şifre), hesabı kalıcı silme
- İlk açılışta tanıtım ve kurulum sihirbazı (aylık gelir, hesaplar, önerilen bütçe limitleri, ilk hedef)
- Hesaplar (nakit, banka, kredi kartı); bakiye işlemlerle otomatik güncellenir
- Gelir/gider işlemleri, arama ve filtreleme, düzenleme ve silme
- Hazır ve kullanıcıya ait kategoriler
- Kategori bazında aylık bütçe limitleri: Yolunda / Yaklaştı / Aşıldı
- Birikim hedefleri ve hedefe para aktarma
- Profil: fotoğraf, üniversite seçimi (206 üniversite), aylık gelir tahmini

## Klasör yapısı

```
OgrenciButceApp/
├── database/   SQL Server betikleri (tablolar, trigger, view, stored procedure, örnek veri)
├── backend/    Node.js REST API
└── ios/        SwiftUI iOS uygulaması (Xcode projesi)
```

## Veritabanı tasarımı

8 tablo: `kullanicilar`, `universiteler`, `profil_fotograflari`, `hesaplar`, `kategoriler`, `islemler`, `butceler`, `birikim_hedefleri`.

| İlişki | Tür |
| --- | --- |
| universiteler → kullanicilar | 1 : N (isteğe bağlı, ON DELETE SET NULL) |
| kullanicilar → profil_fotograflari | 1 : 1 (zayıf varlık, ON DELETE CASCADE) |
| kullanicilar → hesaplar, kategoriler, birikim_hedefleri | 1 : N (ON DELETE CASCADE) |
| hesaplar → islemler, kategoriler → islemler | 1 : N (NO ACTION) |
| kullanicilar ↔ kategoriler | M : N → `butceler` tablosu (yıl, ay, limit) |

Kullanılan veritabanı nesneleri:

- **Kısıtlar:** PRIMARY KEY, FOREIGN KEY, UNIQUE, CHECK, DEFAULT
- **Trigger'lar:** hesap bakiyesini otomatik güncelleme, işlem/kategori türü ve sahiplik kontrolü, yeni kullanıcıya "Nakit" hesabı açma
- **View'lar:** `vw_aylik_ozet`, `vw_butce_durumu`, `vw_islem_detay`
- **Stored procedure'ler:** `sp_kategori_dagilimi`, `sp_hedefe_para_ekle` (TRANSACTION örneği), `sp_ilk_kurulum` (OPENJSON örneği)

## Kurulum

### 1. SQL Server (Docker)

macOS'ta SQL Server Docker konteynerinde çalışır (Apple Silicon'da Docker Desktop'ta Rosetta açık olmalı):

```bash
docker run --platform linux/amd64 -e "ACCEPT_EULA=Y" -e "MSSQL_SA_PASSWORD=<GüçlüBirŞifre>" \
  -p 1433:1433 --name ogrenci-sql --restart unless-stopped \
  -d mcr.microsoft.com/mssql/server:2022-latest
```

### 2. Veritabanı

`database/schema_mssql.sql` veritabanını sıfırdan kurar (00–05 betiklerinin tamamı), ardından `08_profil.sql` üniversite ve profil fotoğrafı tablolarını ekler. VS Code'da **SQL Server (mssql)** eklentisiyle ya da komut satırından çalıştırılabilir:

```bash
docker cp database/schema_mssql.sql ogrenci-sql:/tmp/
docker cp database/08_profil.sql ogrenci-sql:/tmp/
docker exec -u 0 ogrenci-sql chmod 644 /tmp/schema_mssql.sql /tmp/08_profil.sql
docker exec ogrenci-sql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P '<GüçlüBirŞifre>' -C -i /tmp/schema_mssql.sql
docker exec ogrenci-sql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P '<GüçlüBirŞifre>' -C -i /tmp/08_profil.sql
```

### 3. API

```bash
cd backend
cp .env.example .env      # DB_PASSWORD ve JWT_SECRET değerlerini doldur
npm install
npm run seed              # demo kullanıcı ve son 3 ayın örnek verileri
npm run dev               # http://localhost:3000/api
```

Çalıştığını kontrol etmek için: `http://localhost:3000/api/saglik`

### 4. iOS uygulaması

`ios/OgrenciButce/OgrenciButce.xcodeproj` dosyasını Xcode'da açıp bir iPhone simülatöründe çalıştır (**Cmd+R**). Simülatör API'ye `localhost` üzerinden bağlanır.

**Demo hesap:** `demo@ogrenci.com` / `Demo1234`

## API uç noktaları

Tümü `/api` altında. `auth/kayit` ve `auth/giris` dışındakiler `Authorization: Bearer <token>` ister.

| Yol | Açıklama |
| --- | --- |
| `POST /auth/kayit`, `POST /auth/giris` | Kayıt ve giriş |
| `GET / PUT / DELETE /auth/ben` | Profil, profil güncelleme, hesabı silme |
| `GET / PUT / DELETE /auth/ben/foto` | Profil fotoğrafı |
| `POST /kurulum` | İlk kurulum sihirbazı |
| `/hesaplar`, `/kategoriler`, `/islemler` | Hesaplar, kategoriler, işlemler |
| `/butceler`, `/hedefler`, `POST /hedefler/:id/ekle` | Bütçeler, hedefler, hedefe para ekleme |
| `/raporlar/ozet`, `/raporlar/kategori`, `/raporlar/aylik` | Özet ve raporlar |
| `GET /universiteler?ara=` | Üniversite listesi |

## Teknolojiler

- **Veritabanı:** Microsoft SQL Server 2022 (Docker), collation `Turkish_CI_AS`
- **API:** Node.js 20+, Express 5, `mssql`, `bcryptjs`, `jsonwebtoken`
- **iOS:** Swift 5, SwiftUI, iOS 17+, dış kütüphane yok
