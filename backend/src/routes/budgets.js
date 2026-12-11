const router = require('express').Router();
const { sorgu, tekil, calistir } = require('../db');
const v = require('../validate');

// GET /api/butceler?yil=2026&ay=12  -> limit, harcanan, kalan, yüzde, durum
router.get('/', async (req, res) => {
  const { yil, ay } = v.yearMonth(req.query);
  res.json(await sorgu(
    `SELECT * FROM dbo.vw_butce_durumu
      WHERE kullanici_id = @k AND yil = @yil AND ay = @ay
      ORDER BY yuzde DESC`,
    { k: req.userId, yil, ay }
  ));
});

// POST /api/butceler  -> aynı kategori ve ay için bütçe varsa günceller, yoksa ekler
router.post('/', async (req, res) => {
  const kategoriId = v.id(req.body.kategori_id, 'kategori_id');
  const limit = v.amount(req.body.limit_tutar, 'limit_tutar');
  const { yil, ay } = v.yearMonth(req.body);
  const p = { k: req.userId, kat: kategoriId, yil, ay, limit };

  const kat = await tekil(
    `SELECT tur FROM dbo.kategoriler
      WHERE kategori_id = @kat AND (kullanici_id IS NULL OR kullanici_id = @k)`,
    p
  );
  if (!kat) throw v.bad('Kategori bulunamadı');
  if (kat.tur !== 'gider') throw v.bad('Bütçe sadece gider kategorilerine konabilir');

  // MySQL'deki "ON DUPLICATE KEY UPDATE" yerine
  await calistir(
    `IF EXISTS (SELECT 1 FROM dbo.butceler
                 WHERE kullanici_id = @k AND kategori_id = @kat AND yil = @yil AND ay = @ay)
         UPDATE dbo.butceler SET limit_tutar = @limit
          WHERE kullanici_id = @k AND kategori_id = @kat AND yil = @yil AND ay = @ay;
     ELSE
         INSERT INTO dbo.butceler (kullanici_id, kategori_id, yil, ay, limit_tutar)
         VALUES (@k, @kat, @yil, @ay, @limit);`,
    p
  );
  res.status(201).json(await tekil(
    `SELECT * FROM dbo.vw_butce_durumu
      WHERE kullanici_id = @k AND kategori_id = @kat AND yil = @yil AND ay = @ay`,
    p
  ));
});

// DELETE /api/butceler/:id
router.delete('/:id', async (req, res) => {
  const id = v.id(req.params.id, 'butce');
  const silinen = await calistir(
    'DELETE FROM dbo.butceler WHERE butce_id = @id AND kullanici_id = @k',
    { id, k: req.userId }
  );
  if (!silinen) throw v.notFound('Bütçe bulunamadı');
  res.status(204).end();
});

module.exports = router;
