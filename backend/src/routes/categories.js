const router = require('express').Router();
const { sorgu, tekil, calistir, islemYap, hataNo } = require('../db');
const v = require('../validate');

// GET /api/kategoriler?tur=gider  -> sistem + kullanıcının kendi kategorileri
router.get('/', async (req, res) => {
  const params = { k: req.userId };
  let metin = `SELECT kategori_id, ad, tur, ikon, renk,
                      CAST(CASE WHEN kullanici_id IS NULL THEN 1 ELSE 0 END AS BIT) AS sistem
                 FROM dbo.kategoriler
                WHERE (kullanici_id IS NULL OR kullanici_id = @k)`;
  if (req.query.tur) {
    metin += ' AND tur = @tur';
    params.tur = v.type(req.query.tur);
  }
  metin += ' ORDER BY tur, sistem DESC, ad';
  res.json(await sorgu(metin, params));
});

// POST /api/kategoriler
router.post('/', async (req, res) => {
  const ad = v.text(req.body.ad, 'ad', { max: 60 });
  const tur = v.type(req.body.tur);
  const ikon = v.text(req.body.ikon, 'ikon', { required: false, max: 40 }) || 'category';
  const renk = v.text(req.body.renk, 'renk', { required: false, max: 7 }) || '#607D8B';
  if (!/^#[0-9A-Fa-f]{6}$/.test(renk)) throw v.bad('renk #RRGGBB biçiminde olmalı');
  try {
    const yeni = await tekil(
      `INSERT INTO dbo.kategoriler (kullanici_id, ad, tur, ikon, renk)
       VALUES (@k, @ad, @tur, @ikon, @renk);
       SELECT CAST(SCOPE_IDENTITY() AS INT) AS id;`,
      { k: req.userId, ad, tur, ikon, renk }
    );
    res.status(201).json({ kategori_id: yeni.id, ad, tur, ikon, renk, sistem: false });
  } catch (e) {
    if (hataNo(e) === 2627 || hataNo(e) === 2601) throw v.bad('Bu isimde bir kategori zaten var');
    throw e;
  }
});

// DELETE /api/kategoriler/:id  (sadece kullanıcının kendi kategorisi, içinde işlem yoksa)
// Bu kategoriye konmuş bütçeler de silinir (aynı transaction içinde).
router.delete('/:id', async (req, res) => {
  const id = v.id(req.params.id, 'kategori');
  try {
    const silinen = await islemYap(async (tx) => {
      const p = { id, k: req.userId };
      await calistir('DELETE FROM dbo.butceler WHERE kategori_id = @id AND kullanici_id = @k', p, tx);
      return calistir('DELETE FROM dbo.kategoriler WHERE kategori_id = @id AND kullanici_id = @k', p, tx);
    });
    if (!silinen) throw v.notFound('Kategori bulunamadı veya sistem kategorisi');
    res.status(204).end();
  } catch (e) {
    if (hataNo(e) === 547) throw v.bad('Bu kategoride işlemler var, önce onları silin');
    throw e;
  }
});

module.exports = router;
