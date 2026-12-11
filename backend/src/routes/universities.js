const router = require('express').Router();
const { sorgu } = require('../db');

// GET /api/universiteler?ara=boğaziçi
// Profil düzenlemedeki üniversite seçici için. "ara" boşsa hepsi (206) gelir.
// Aranan kelime hem üniversite adında hem ilde aranır (Turkish_CI_AS: büyük/küçük harf duyarsız).
router.get('/', async (req, res) => {
  const ara = String(req.query.ara || '').trim().slice(0, 50);
  const satirlar = ara
    ? await sorgu(
        `SELECT universite_id, ad, il FROM dbo.universiteler
          WHERE ad LIKE @desen OR il LIKE @desen
          ORDER BY ad`,
        { desen: `%${ara}%` }
      )
    : await sorgu('SELECT universite_id, ad, il FROM dbo.universiteler ORDER BY ad');
  res.json(satirlar);
});

module.exports = router;
