const router = require('express').Router();
const { prosedur } = require('../db');
const { kullaniciGetir } = require('./auth');
const v = require('../validate');

// POST /api/kurulum  -> kayıttan sonraki sihirbaz (stored procedure: sp_ilk_kurulum)
// Her alan isteğe bağlıdır; "Atla" denirse boş gövde gönderilir ve sadece
// kurulum_tamamlandi = 1 yapılır.
// Örnek gövde:
// {
//   "aylik_gelir": 9000,
//   "nakit_bakiye": 500,
//   "banka_adi": "Ziraat Bankası", "banka_bakiye": 3000,
//   "butceler": [{ "kategori_id": 7, "limit_tutar": 3000 }],
//   "hedef": { "ad": "Yaz tatili", "tutar": 15000, "tarih": "2027-06-30" }
// }
router.post('/', async (req, res) => {
  const b = req.body || {};
  const aylikGelir = v.optionalAmount(b.aylik_gelir, 'aylik_gelir');
  const nakit = v.optionalAmount(b.nakit_bakiye, 'nakit_bakiye') ?? 0;
  const bankaAdi = v.text(b.banka_adi, 'banka_adi', { required: false, max: 60 });
  const bankaBakiye = v.optionalAmount(b.banka_bakiye, 'banka_bakiye') ?? 0;

  let butceler = null;
  if (b.butceler !== undefined && b.butceler !== null) {
    if (!Array.isArray(b.butceler)) throw v.bad('butceler bir liste olmalı');
    if (b.butceler.length > 20) throw v.bad('En fazla 20 bütçe girilebilir');
    const liste = b.butceler.map((x) => ({
      kategori_id: v.id(x?.kategori_id, 'kategori_id'),
      limit_tutar: v.amount(x?.limit_tutar, 'limit_tutar'),
    }));
    if (new Set(liste.map((x) => x.kategori_id)).size !== liste.length) {
      throw v.bad('Aynı kategori iki kez seçilmiş');
    }
    if (liste.length) butceler = JSON.stringify(liste);
  }

  let hedefAdi = null, hedefTutar = null, hedefTarihi = null;
  if (b.hedef) {
    hedefAdi = v.text(b.hedef.ad, 'hedef adı', { max: 80 });
    hedefTutar = v.amount(b.hedef.tutar, 'hedef tutarı');
    hedefTarihi = b.hedef.tarih ? v.date(b.hedef.tarih, 'hedef tarihi') : null;
  }

  const { yil, ay } = v.yearMonth({});
  const [ozet] = await prosedur('dbo.sp_ilk_kurulum', {
    kullanici_id: req.userId,
    yil,
    ay,
    aylik_gelir: aylikGelir,
    nakit_bakiye: nakit,
    banka_adi: bankaAdi,
    banka_bakiye: bankaBakiye,
    butceler,
    hedef_adi: hedefAdi,
    hedef_tutar: hedefTutar,
    hedef_tarihi: hedefTarihi,
  });

  res.json({ kullanici: await kullaniciGetir(req.userId), ozet });
});

module.exports = router;
