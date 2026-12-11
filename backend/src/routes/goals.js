const router = require('express').Router();
const { sorgu, tekil, calistir, prosedur } = require('../db');
const v = require('../validate');

const hedefAlanlari = `hedef_id, ad, hedef_tutar, biriken_tutar, hedef_tarihi,
  CAST(ROUND(biriken_tutar * 100.0 / hedef_tutar, 1) AS DECIMAL(7,1)) AS yuzde`;

// GET /api/hedefler
router.get('/', async (req, res) => {
  res.json(await sorgu(
    `SELECT ${hedefAlanlari} FROM dbo.birikim_hedefleri
      WHERE kullanici_id = @k ORDER BY hedef_id`,
    { k: req.userId }
  ));
});

// POST /api/hedefler
router.post('/', async (req, res) => {
  const ad = v.text(req.body.ad, 'ad', { max: 80 });
  const hedef = v.amount(req.body.hedef_tutar, 'hedef_tutar');
  const tarih = req.body.hedef_tarihi ? v.date(req.body.hedef_tarihi, 'hedef_tarihi') : null;
  const yeni = await tekil(
    `INSERT INTO dbo.birikim_hedefleri (kullanici_id, ad, hedef_tutar, hedef_tarihi)
     VALUES (@k, @ad, @hedef, @tarih);
     SELECT CAST(SCOPE_IDENTITY() AS INT) AS id;`,
    { k: req.userId, ad, hedef, tarih }
  );
  res.status(201).json(await tekil(
    `SELECT ${hedefAlanlari} FROM dbo.birikim_hedefleri WHERE hedef_id = @id`,
    { id: yeni.id }
  ));
});

// POST /api/hedefler/:id/ekle  { hesap_id, tutar }  -> stored procedure (transaction)
router.post('/:id/ekle', async (req, res) => {
  const [satir] = await prosedur('dbo.sp_hedefe_para_ekle', {
    kullanici_id: req.userId,
    hedef_id: v.id(req.params.id, 'hedef'),
    hesap_id: v.id(req.body.hesap_id, 'hesap_id'),
    tutar: v.amount(req.body.tutar),
    tarih: v.today(),
  });
  res.json(satir);
});

// DELETE /api/hedefler/:id
router.delete('/:id', async (req, res) => {
  const id = v.id(req.params.id, 'hedef');
  const silinen = await calistir(
    'DELETE FROM dbo.birikim_hedefleri WHERE hedef_id = @id AND kullanici_id = @k',
    { id, k: req.userId }
  );
  if (!silinen) throw v.notFound('Hedef bulunamadı');
  res.status(204).end();
});

module.exports = router;
