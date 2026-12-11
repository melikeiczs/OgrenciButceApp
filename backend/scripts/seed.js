// Demo kullanıcı ve son 3 ayın örnek verisini oluşturur.
// Çalıştırma: npm run seed
// Giriş bilgisi: demo@ogrenci.com / Demo1234
// Tekrar çalıştırılırsa eski demo kullanıcıyı silip baştan oluşturur.
const bcrypt = require('bcryptjs');
const { havuz, sorgu, tekil, calistir, prosedur, islemYap } = require('../src/db');
const v = require('../src/validate');

const EPOSTA = 'demo@ogrenci.com';
const SIFRE = 'Demo1234';

const iki = (n) => String(n).padStart(2, '0');
const tarih = (yil, ay, gun) => `${yil}-${iki(ay)}-${iki(gun)}`;

// Ay kaydırma: (2026, 12) -> -1 -> (2026, 11)
function ayKaydir(yil, ay, fark) {
  const d = new Date(yil, ay - 1 + fark, 1);
  return { yil: d.getFullYear(), ay: d.getMonth() + 1 };
}

// Her ay tekrar eden örnek işlemler: [gün, kategori, tür, tutar, hesap, açıklama]
const SABLON = [
  [1,  'KYK Kredisi',       'gelir', 4000, 'banka', 'KYK aylık kredi'],
  [3,  'Aile Desteği',      'gelir', 2500, 'banka', 'Aileden havale'],
  [3,  'Aile Desteği',      'gelir',  500, 'nakit', 'Harçlık'],
  [15, 'Yarı Zamanlı İş',   'gelir', 2200, 'banka', 'Kafe part-time'],
  [2,  'Kira / Yurt',       'gider', 2800, 'banka', 'Yurt ücreti'],
  [5,  'Faturalar',         'gider',  450, 'banka', 'Telefon + internet'],
  [8,  'Abonelikler',       'gider',  120, 'banka', 'Spotify öğrenci'],
  [4,  'Market',            'gider',  380, 'banka', 'Haftalık market'],
  [12, 'Market',            'gider',  290, 'banka', null],
  [21, 'Market',            'gider',  410, 'banka', 'Ay ortası alışveriş'],
  [2,  'Yemek',             'gider',   95, 'nakit', 'Yemekhane'],
  [6,  'Yemek',             'gider',  140, 'nakit', 'Kantin'],
  [9,  'Yemek',             'gider',  210, 'banka', 'Arkadaşlarla yemek'],
  [13, 'Yemek',             'gider',   85, 'nakit', 'Yemekhane'],
  [17, 'Yemek',             'gider',  260, 'banka', 'Kafe'],
  [23, 'Yemek',             'gider',  120, 'nakit', null],
  [27, 'Yemek',             'gider',  175, 'banka', 'Pizza'],
  [3,  'Ulaşım',            'gider',  250, 'banka', 'Akbil dolum'],
  [18, 'Ulaşım',            'gider',  180, 'banka', 'Akbil dolum'],
  [10, 'Kitap / Kırtasiye', 'gider',  320, 'banka', 'Ders kitabı'],
  [14, 'Eğlence',           'gider',  240, 'banka', 'Sinema'],
  [26, 'Eğlence',           'gider',  180, 'banka', 'Konser'],
];

// Aylara göre küçük farklar olsun diye çarpan (en eski ay -> bu ay)
const CARPANLAR = [0.9, 1.08, 1.0];

async function main() {
  const bugun = v.today();
  const simdi = v.yearMonth({});
  const kategoriler = await sorgu(
    'SELECT kategori_id, ad, tur FROM dbo.kategoriler WHERE kullanici_id IS NULL'
  );
  if (!kategoriler.length) throw new Error('Sistem kategorileri yok. Önce 05_varsayilan_veriler.sql çalıştırın.');
  const katId = (ad) => {
    const k = kategoriler.find((x) => x.ad === ad);
    if (!k) throw new Error(`Kategori bulunamadı: ${ad}`);
    return k.kategori_id;
  };

  // 1) Eski demo kullanıcıyı sil
  const eski = await tekil('SELECT kullanici_id FROM dbo.kullanicilar WHERE eposta = @e', { e: EPOSTA });
  if (eski) {
    await islemYap(async (tx) => {
      const p = { k: eski.kullanici_id };
      await calistir('DELETE FROM dbo.islemler WHERE kullanici_id = @k', p, tx);
      await calistir('DELETE FROM dbo.butceler WHERE kullanici_id = @k', p, tx);
      await calistir('DELETE FROM dbo.kullanicilar WHERE kullanici_id = @k', p, tx);
    });
    console.log('Eski demo kullanıcı silindi.');
  }

  // 2) Kayıt (trigger otomatik "Nakit" hesabı açar)
  const hash = await bcrypt.hash(SIFRE, 10);
  const { id: k } = await tekil(
    `INSERT INTO dbo.kullanicilar (ad, soyad, eposta, sifre_hash)
     VALUES (N'Demo', N'Öğrenci', @e, @hash);
     SELECT CAST(SCOPE_IDENTITY() AS INT) AS id;`,
    { e: EPOSTA, hash }
  );

  // 3) Kurulum sihirbazı (sp_ilk_kurulum)
  const limitler = [['Yemek', 1200], ['Market', 1200], ['Ulaşım', 450], ['Eğlence', 400], ['Kira / Yurt', 2800]];
  const hedefAy = ayKaydir(simdi.yil, simdi.ay, 6);
  await prosedur('dbo.sp_ilk_kurulum', {
    kullanici_id: k,
    yil: simdi.yil,
    ay: simdi.ay,
    aylik_gelir: 9200,
    nakit_bakiye: 400,
    banka_adi: 'Ziraat Bankası',
    banka_bakiye: 2500,
    butceler: JSON.stringify(limitler.map(([ad, limit]) => ({ kategori_id: katId(ad), limit_tutar: limit }))),
    hedef_adi: 'Yeni laptop',
    hedef_tutar: 25000,
    hedef_tarihi: tarih(hedefAy.yil, hedefAy.ay, 1),
  });

  const hesaplar = await sorgu('SELECT hesap_id, tur FROM dbo.hesaplar WHERE kullanici_id = @k', { k });
  const hesapId = (tur) => hesaplar.find((h) => h.tur === tur).hesap_id;

  // İkinci hedef
  await calistir(
    `INSERT INTO dbo.birikim_hedefleri (kullanici_id, ad, hedef_tutar, hedef_tarihi)
     VALUES (@k, N'Yaz tatili', 12000, @t)`,
    { k, t: tarih(simdi.ay >= 7 ? simdi.yil + 1 : simdi.yil, 7, 1) }
  );
  const hedefler = await sorgu('SELECT hedef_id, ad FROM dbo.birikim_hedefleri WHERE kullanici_id = @k', { k });
  const laptop = hedefler.find((h) => h.ad === 'Yeni laptop').hedef_id;
  const tatil = hedefler.find((h) => h.ad === 'Yaz tatili').hedef_id;

  // 4) Son 3 ayın işlemleri + önceki ayların bütçeleri + hedeflere aktarım
  let islemSayisi = 0;
  for (let i = 0; i < 3; i++) {
    const { yil, ay } = ayKaydir(simdi.yil, simdi.ay, i - 2);
    const carpan = CARPANLAR[i];

    // Önceki aylara da aynı bütçeleri koy (bu ayınkini sihirbaz koydu)
    if (i < 2) {
      for (const [ad, limit] of limitler) {
        await calistir(
          `INSERT INTO dbo.butceler (kullanici_id, kategori_id, yil, ay, limit_tutar)
           VALUES (@k, @kat, @yil, @ay, @limit)`,
          { k, kat: katId(ad), yil, ay, limit }
        );
      }
    }

    for (const [gun, kategori, tur, tutar, hesap, aciklama] of SABLON) {
      const t = tarih(yil, ay, gun);
      if (t > bugun) continue; // gelecekteki günleri ekleme
      // Sabit tutarlar (kira, kredi, abonelik) değişmez; diğerleri aya göre biraz değişir
      const sabit = ['KYK Kredisi', 'Kira / Yurt', 'Abonelikler', 'Aile Desteği'].includes(kategori);
      const deger = sabit ? tutar : Math.round(tutar * carpan * 100) / 100;
      await calistir(
        `INSERT INTO dbo.islemler (kullanici_id, hesap_id, kategori_id, tur, tutar, aciklama, islem_tarihi)
         VALUES (@k, @h, @kat, @tur, @tutar, @aciklama, @t)`,
        { k, h: hesapId(hesap), kat: katId(kategori), tur, tutar: deger, aciklama, t }
      );
      islemSayisi++;
    }

    // Her ayın 16'sında hedeflere para aktar (transaction'lı prosedür)
    const aktarimGunu = tarih(yil, ay, 16);
    if (aktarimGunu <= bugun) {
      await prosedur('dbo.sp_hedefe_para_ekle', { kullanici_id: k, hedef_id: laptop, hesap_id: hesapId('banka'), tutar: 1500, tarih: aktarimGunu });
      await prosedur('dbo.sp_hedefe_para_ekle', { kullanici_id: k, hedef_id: tatil, hesap_id: hesapId('banka'), tutar: 500, tarih: aktarimGunu });
      islemSayisi += 2;
    }
  }

  const ozet = await sorgu('SELECT ad, bakiye FROM dbo.hesaplar WHERE kullanici_id = @k ORDER BY hesap_id', { k });
  console.log(`✅ Demo kullanıcı hazır: ${EPOSTA} / ${SIFRE}`);
  console.log(`   ${islemSayisi} işlem eklendi.`);
  for (const h of ozet) console.log(`   ${h.ad}: ${h.bakiye} TL`);
}

main()
  .catch((e) => {
    console.error('❌ Seed hatası:', e.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    try { (await havuz()).close(); } catch { /* bağlantı hiç açılmamış olabilir */ }
  });
