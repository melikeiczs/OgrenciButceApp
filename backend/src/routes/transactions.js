const router = require('express').Router();
const { sorgu, tekil, calistir } = require('../db');
const v = require('../validate');

// Hesap ve kategori bu kullanıcıya ait mi (veya sistem kategorisi mi)?
// (Veritabanındaki trg_islem_kontrol da aynı kontrolü yapar; burada önceden
//  yapmak kullanıcıya daha anlaşılır hata mesajı vermek içindir.)
async function sahiplikKontrol(userId, hesapId, kategoriId) {
  const h = await tekil(
    'SELECT 1 AS ok FROM dbo.hesaplar WHERE hesap_id = @h AND kullanici_id = @k',
    { h: hesapId, k: userId }
  );
  if (!h) throw v.bad('Hesap bulunamadı');
  const kat = await tekil(
    `SELECT 1 AS ok FROM dbo.kategoriler
      WHERE kategori_id = @kat AND (kullanici_id IS NULL OR kullanici_id = @k)`,
    { kat: kategoriId, k: userId }
  );
  if (!kat) throw v.bad('Kategori bulunamadı');
}

function govdeOku(body) {
  return {
    hesap_id: v.id(body.hesap_id, 'hesap_id'),
    kategori_id: v.id(body.kategori_id, 'kategori_id'),
    tur: v.type(body.tur),
    tutar: v.amount(body.tutar),
    aciklama: v.text(body.aciklama, 'aciklama', { required: false, max: 255 }),
    islem_tarihi: v.date(body.islem_tarihi, 'islem_tarihi'),
  };
}

function birTane(userId, id) {
  return tekil(
    'SELECT * FROM dbo.vw_islem_detay WHERE islem_id = @id AND kullanici_id = @k',
    { id, k: userId }
  );
}

// GET /api/islemler?yil=2026&ay=12&tur=gider&kategori_id=7&sayfa=1&boyut=50
router.get('/', async (req, res) => {
  const kosullar = ['kullanici_id = @k'];
  const params = { k: req.userId };

  if (req.query.yil || req.query.ay) {
    const { yil, ay } = v.yearMonth(req.query);
    const { baslangic, bitis } = v.monthRange(yil, ay);
    kosullar.push('islem_tarihi >= @baslangic AND islem_tarihi < @bitis');
    Object.assign(params, { baslangic, bitis });
  }
  if (req.query.tur) {
    kosullar.push('tur = @tur');
    params.tur = v.type(req.query.tur);
  }
  if (req.query.kategori_id) {
    kosullar.push('kategori_id = @kat');
    params.kat = v.id(req.query.kategori_id, 'kategori_id');
  }

  const sayfa = Math.max(1, parseInt(req.query.sayfa, 10) || 1);
  const boyut = Math.min(100, Math.max(1, parseInt(req.query.boyut, 10) || 50));
  params.atla = (sayfa - 1) * boyut;
  params.boyut = boyut;

  // MySQL'deki LIMIT/OFFSET yerine SQL Server'da OFFSET ... FETCH NEXT
  res.json(await sorgu(
    `SELECT * FROM dbo.vw_islem_detay
      WHERE ${kosullar.join(' AND ')}
      ORDER BY islem_tarihi DESC, islem_id DESC
      OFFSET @atla ROWS FETCH NEXT @boyut ROWS ONLY`,
    params
  ));
});

// GET /api/islemler/:id
router.get('/:id', async (req, res) => {
  const satir = await birTane(req.userId, v.id(req.params.id, 'islem'));
  if (!satir) throw v.notFound('İşlem bulunamadı');
  res.json(satir);
});

// POST /api/islemler  (bakiye trigger ile güncellenir)
router.post('/', async (req, res) => {
  const d = govdeOku(req.body);
  await sahiplikKontrol(req.userId, d.hesap_id, d.kategori_id);
  const yeni = await tekil(
    `INSERT INTO dbo.islemler (kullanici_id, hesap_id, kategori_id, tur, tutar, aciklama, islem_tarihi)
     VALUES (@k, @hesap_id, @kategori_id, @tur, @tutar, @aciklama, @islem_tarihi);
     SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS id;`,
    { k: req.userId, ...d }
  );
  res.status(201).json(await birTane(req.userId, yeni.id));
});

// PUT /api/islemler/:id
router.put('/:id', async (req, res) => {
  const id = v.id(req.params.id, 'islem');
  const d = govdeOku(req.body);
  await sahiplikKontrol(req.userId, d.hesap_id, d.kategori_id);
  const guncellenen = await calistir(
    `UPDATE dbo.islemler
        SET hesap_id = @hesap_id, kategori_id = @kategori_id, tur = @tur,
            tutar = @tutar, aciklama = @aciklama, islem_tarihi = @islem_tarihi
      WHERE islem_id = @id AND kullanici_id = @k`,
    { id, k: req.userId, ...d }
  );
  if (!guncellenen) throw v.notFound('İşlem bulunamadı');
  res.json(await birTane(req.userId, id));
});

// DELETE /api/islemler/:id
router.delete('/:id', async (req, res) => {
  const id = v.id(req.params.id, 'islem');
  const silinen = await calistir(
    'DELETE FROM dbo.islemler WHERE islem_id = @id AND kullanici_id = @k',
    { id, k: req.userId }
  );
  if (!silinen) throw v.notFound('İşlem bulunamadı');
  res.status(204).end();
});

module.exports = router;
