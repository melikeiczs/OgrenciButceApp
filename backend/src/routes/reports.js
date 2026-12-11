const router = require('express').Router();
const { sorgu, tekil, prosedur } = require('../db');
const v = require('../validate');

// GET /api/raporlar/ozet?yil=2026&ay=12
// Özet ekranı için: toplam bakiye, bu ayki gelir/gider/net, son 5 işlem
router.get('/ozet', async (req, res) => {
  const { yil, ay } = v.yearMonth(req.query);
  const p = { k: req.userId, yil, ay };

  const bakiye = await tekil(
    'SELECT ISNULL(SUM(bakiye), 0) AS toplam_bakiye FROM dbo.hesaplar WHERE kullanici_id = @k', p
  );
  const aylik = await tekil(
    `SELECT toplam_gelir, toplam_gider, net FROM dbo.vw_aylik_ozet
      WHERE kullanici_id = @k AND yil = @yil AND ay = @ay`, p
  );
  const son = await sorgu(
    `SELECT TOP (5) * FROM dbo.vw_islem_detay
      WHERE kullanici_id = @k
      ORDER BY islem_tarihi DESC, islem_id DESC`, p
  );

  res.json({
    yil,
    ay,
    toplam_bakiye: bakiye.toplam_bakiye,
    toplam_gelir: aylik?.toplam_gelir ?? 0,
    toplam_gider: aylik?.toplam_gider ?? 0,
    net: aylik?.net ?? 0,
    son_islemler: son,
  });
});

// GET /api/raporlar/kategori?yil=2026&ay=12&tur=gider  -> stored procedure
router.get('/kategori', async (req, res) => {
  const { yil, ay } = v.yearMonth(req.query);
  const tur = v.type(req.query.tur || 'gider');
  res.json(await prosedur('dbo.sp_kategori_dagilimi', {
    kullanici_id: req.userId, yil, ay, tur,
  }));
});

// GET /api/raporlar/aylik?adet=6  -> son N ayın gelir/gider trendi
router.get('/aylik', async (req, res) => {
  const adet = Math.min(24, Math.max(1, parseInt(req.query.adet, 10) || 6));
  const satirlar = await sorgu(
    `SELECT TOP (@adet) yil, ay, toplam_gelir, toplam_gider, net
       FROM dbo.vw_aylik_ozet
      WHERE kullanici_id = @k
      ORDER BY yil DESC, ay DESC`,
    { k: req.userId, adet }
  );
  res.json(satirlar.reverse());
});

module.exports = router;
