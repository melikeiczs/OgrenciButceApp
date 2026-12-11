const router = require('express').Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { sorgu, tekil, calistir, islemYap, hataNo } = require('../db');
const auth = require('../middleware/auth');
const v = require('../validate');

function makeToken(userId) {
  return jwt.sign({ sub: userId }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || '30d',
  });
}

// Kullanıcı bilgisi + üniversite adı + fotoğrafı var mı?
// İki LEFT JOIN: üniversite seçilmemiş ya da fotoğraf yüklenmemiş kullanıcılar da gelsin diye.
function kullaniciGetir(id, hedef) {
  return tekil(
    `SELECT k.kullanici_id, k.ad, k.soyad, k.eposta, k.para_birimi,
            k.aylik_gelir_tahmini, k.kurulum_tamamlandi, k.olusturma_tarihi,
            k.universite_id, u.ad AS universite_adi,
            CAST(CASE WHEN f.kullanici_id IS NULL THEN 0 ELSE 1 END AS BIT) AS foto_var,
            f.guncelleme_tarihi AS foto_tarihi
       FROM dbo.kullanicilar k
       LEFT JOIN dbo.universiteler u        ON u.universite_id = k.universite_id
       LEFT JOIN dbo.profil_fotograflari f  ON f.kullanici_id  = k.kullanici_id
      WHERE k.kullanici_id = @id`,
    { id },
    hedef
  );
}

// POST /api/auth/kayit
router.post('/kayit', async (req, res) => {
  const ad = v.text(req.body.ad, 'ad', { max: 50 });
  const soyad = v.text(req.body.soyad, 'soyad', { max: 50 });
  const eposta = v.text(req.body.eposta, 'eposta', { max: 120 }).toLowerCase();
  const sifre = String(req.body.sifre || '');

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(eposta)) throw v.bad('Geçerli bir e-posta girin');
  if (sifre.length < 8) throw v.bad('Şifre en az 8 karakter olmalı');

  const hash = await bcrypt.hash(sifre, 10);
  try {
    // Kayıt sonrası trigger otomatik "Nakit" hesabı açar
    const yeni = await tekil(
      `INSERT INTO dbo.kullanicilar (ad, soyad, eposta, sifre_hash)
       VALUES (@ad, @soyad, @eposta, @hash);
       SELECT CAST(SCOPE_IDENTITY() AS INT) AS id;`,
      { ad, soyad, eposta, hash }
    );
    const kullanici = await kullaniciGetir(yeni.id);
    res.status(201).json({ token: makeToken(yeni.id), kullanici });
  } catch (e) {
    if (hataNo(e) === 2627 || hataNo(e) === 2601) throw v.bad('Bu e-posta zaten kayıtlı');
    throw e;
  }
});

// POST /api/auth/giris
router.post('/giris', async (req, res) => {
  const eposta = String(req.body.eposta || '').trim().toLowerCase();
  const sifre = String(req.body.sifre || '');
  const satir = await tekil(
    'SELECT kullanici_id, sifre_hash FROM dbo.kullanicilar WHERE eposta = @eposta',
    { eposta }
  );
  if (!satir || !(await bcrypt.compare(sifre, satir.sifre_hash))) {
    return res.status(401).json({ hata: 'E-posta veya şifre hatalı' });
  }
  const kullanici = await kullaniciGetir(satir.kullanici_id);
  res.json({ token: makeToken(satir.kullanici_id), kullanici });
});

// GET /api/auth/ben
router.get('/ben', auth, async (req, res) => {
  const kullanici = await kullaniciGetir(req.userId);
  if (!kullanici) throw v.notFound('Kullanıcı bulunamadı');
  res.json(kullanici);
});

// PUT /api/auth/ben  -> Profil bilgilerini güncelle
// Gövde: { ad, soyad, aylik_gelir_tahmini (boş olabilir), universite_id (boş olabilir) }
router.put('/ben', auth, async (req, res) => {
  const ad = v.text(req.body.ad, 'ad', { max: 50 });
  const soyad = v.text(req.body.soyad, 'soyad', { max: 50 });
  const gelir = v.optionalAmount(req.body.aylik_gelir_tahmini, 'aylik_gelir_tahmini');
  const uni = req.body.universite_id;
  const universiteId = uni === undefined || uni === null || uni === '' ? null : v.id(uni, 'universite_id');
  try {
    await calistir(
      `UPDATE dbo.kullanicilar
          SET ad = @ad, soyad = @soyad,
              aylik_gelir_tahmini = @gelir, universite_id = @uni
        WHERE kullanici_id = @k`,
      { k: req.userId, ad, soyad, gelir, uni: universiteId }
    );
  } catch (e) {
    // 547: FOREIGN KEY ihlali -> böyle bir üniversite yok
    if (hataNo(e) === 547) throw v.bad('Üniversite bulunamadı');
    throw e;
  }
  res.json(await kullaniciGetir(req.userId));
});

// ---- Profil fotoğrafı (dbo.profil_fotograflari, kullanıcıyla bire bir) ----

// GET /api/auth/ben/foto  -> fotoğrafın kendisi (JPEG baytları)
router.get('/ben/foto', auth, async (req, res) => {
  const satir = await tekil(
    'SELECT foto, icerik_turu FROM dbo.profil_fotograflari WHERE kullanici_id = @k',
    { k: req.userId }
  );
  if (!satir) throw v.notFound('Profil fotoğrafı yok');
  res.set('Content-Type', satir.icerik_turu);
  res.set('Cache-Control', 'private, no-cache');
  res.send(satir.foto);
});

// PUT /api/auth/ben/foto  -> { foto: "<base64 JPEG>" }  Uygulama fotoğrafı küçültüp gönderir.
router.put('/ben/foto', auth, async (req, res) => {
  const metin = String(req.body.foto || '').replace(/^data:image\/\w+;base64,/, '');
  const foto = Buffer.from(metin, 'base64');
  if (foto.length === 0) throw v.bad('Fotoğraf boş');
  if (foto.length > 1024 * 1024) throw v.bad('Fotoğraf en fazla 1 MB olabilir');

  // Dosyanın ilk baytlarından türünü anla (JPEG: FF D8, PNG: 89 50 4E 47)
  let tur;
  if (foto[0] === 0xff && foto[1] === 0xd8) tur = 'image/jpeg';
  else if (foto[0] === 0x89 && foto[1] === 0x50 && foto[2] === 0x4e && foto[3] === 0x47) tur = 'image/png';
  else throw v.bad('Fotoğraf JPEG veya PNG olmalı');

  // Varsa güncelle, yoksa ekle (UPSERT)
  await calistir(
    `UPDATE dbo.profil_fotograflari
        SET foto = @foto, icerik_turu = @tur, guncelleme_tarihi = SYSDATETIME()
      WHERE kullanici_id = @k;
     IF @@ROWCOUNT = 0
         INSERT INTO dbo.profil_fotograflari (kullanici_id, foto, icerik_turu)
         VALUES (@k, @foto, @tur);`,
    { k: req.userId, foto, tur }
  );
  res.json(await kullaniciGetir(req.userId));
});

// DELETE /api/auth/ben/foto
router.delete('/ben/foto', auth, async (req, res) => {
  await calistir('DELETE FROM dbo.profil_fotograflari WHERE kullanici_id = @k', { k: req.userId });
  res.json(await kullaniciGetir(req.userId));
});

// DELETE /api/auth/ben  -> Hesabı kalıcı sil (App Store bu özelliği zorunlu tutar)
// islemler ve butceler, hesap/kategori tablolarına NO ACTION ile bağlı olduğu için
// önce onları siliyoruz; kalan her şey (hesaplar, kategoriler, hedefler) CASCADE ile silinir.
router.delete('/ben', auth, async (req, res) => {
  await islemYap(async (tx) => {
    const p = { k: req.userId };
    await calistir('DELETE FROM dbo.islemler WHERE kullanici_id = @k', p, tx);
    await calistir('DELETE FROM dbo.butceler WHERE kullanici_id = @k', p, tx);
    await calistir('DELETE FROM dbo.kullanicilar WHERE kullanici_id = @k', p, tx);
  });
  res.status(204).end();
});

// Kurulum rotasının da kullanabilmesi için
router.kullaniciGetir = kullaniciGetir;
module.exports = router;
