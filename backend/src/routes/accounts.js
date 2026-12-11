const router = require('express').Router();
const { sorgu, tekil, calistir, hataNo } = require('../db');
const v = require('../validate');

const TURLER = ['nakit', 'banka', 'kredi_karti', 'diger'];

// GET /api/hesaplar
router.get('/', async (req, res) => {
  res.json(await sorgu(
    `SELECT hesap_id, ad, tur, baslangic_bakiye, bakiye
       FROM dbo.hesaplar WHERE kullanici_id = @k ORDER BY hesap_id`,
    { k: req.userId }
  ));
});

// POST /api/hesaplar  (bakiye trigger ile başlangıç bakiyesine eşitlenir)
router.post('/', async (req, res) => {
  const ad = v.text(req.body.ad, 'ad', { max: 60 });
  const tur = req.body.tur || 'nakit';
  if (!TURLER.includes(tur)) throw v.bad(`tur şunlardan biri olmalı: ${TURLER.join(', ')}`);
  const baslangic = Number(req.body.baslangic_bakiye || 0);
  if (!Number.isFinite(baslangic)) throw v.bad('baslangic_bakiye sayı olmalı');
  try {
    const yeni = await tekil(
      `INSERT INTO dbo.hesaplar (kullanici_id, ad, tur, baslangic_bakiye)
       VALUES (@k, @ad, @tur, @baslangic);
       SELECT CAST(SCOPE_IDENTITY() AS INT) AS id;`,
      { k: req.userId, ad, tur, baslangic }
    );
    res.status(201).json(await tekil(
      'SELECT hesap_id, ad, tur, baslangic_bakiye, bakiye FROM dbo.hesaplar WHERE hesap_id = @id',
      { id: yeni.id }
    ));
  } catch (e) {
    if (hataNo(e) === 2627 || hataNo(e) === 2601) throw v.bad('Bu isimde bir hesap zaten var');
    throw e;
  }
});

// DELETE /api/hesaplar/:id
router.delete('/:id', async (req, res) => {
  const id = v.id(req.params.id, 'hesap');
  try {
    const silinen = await calistir(
      'DELETE FROM dbo.hesaplar WHERE hesap_id = @id AND kullanici_id = @k',
      { id, k: req.userId }
    );
    if (!silinen) throw v.notFound('Hesap bulunamadı');
    res.status(204).end();
  } catch (e) {
    if (hataNo(e) === 547) throw v.bad('Bu hesapta işlemler var, önce onları silin');
    throw e;
  }
});

module.exports = router;
