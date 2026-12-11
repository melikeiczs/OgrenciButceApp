// SQL Server bağlantısı ve sorgu yardımcıları
// Rotalar doğrudan mssql paketini değil, buradaki kısa fonksiyonları kullanır:
//   sorgu(sql, params)     -> satır dizisi
//   tekil(sql, params)     -> ilk satır (veya undefined)
//   calistir(sql, params)  -> etkilenen satır sayısı (UPDATE / DELETE)
//   prosedur(ad, params)   -> stored procedure'ün döndürdüğü satırlar
//   islemYap(async tx => {...}) -> transaction (hata olursa her şey geri alınır)
// Parametreler isimle verilir: sorgu('... WHERE kullanici_id = @k', { k: 5 })
const sql = require('mssql');
require('dotenv').config();

const ayarlar = {
  server: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT || 1433),
  user: process.env.DB_USER || 'sa',
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME || 'OgrenciButce',
  options: {
    encrypt: true,
    // Docker'daki SQL Server kendi imzaladığı sertifikayı kullanır
    trustServerCertificate: process.env.DB_TRUST_CERT !== 'false',
  },
  pool: { max: 10, min: 0, idleTimeoutMillis: 30000 },
};

// Bağlantı havuzu bir kez açılır, sonra hep aynısı kullanılır
let havuzSozu = null;
function havuz() {
  if (!havuzSozu) {
    havuzSozu = new sql.ConnectionPool(ayarlar).connect().catch((e) => {
      havuzSozu = null; // bağlantı başarısızsa bir sonraki istekte tekrar dene
      throw e;
    });
  }
  return havuzSozu;
}

// SQL Server'dan gelen değerleri iOS'un beklediği biçime çevirir:
//  - DATE      -> "2026-12-01"  (MySQL'deki dateStrings ayarının karşılığı)
//  - DATETIME2 -> ISO metni
//  - BIGINT    -> sayı (mssql paketi BIGINT'i metin olarak döndürür)
function satirlariDuzenle(recordset) {
  if (!recordset) return [];
  const sutunlar = recordset.columns || {};
  const tarihSutunlari = new Set();
  const bigintSutunlari = new Set();
  for (const [ad, bilgi] of Object.entries(sutunlar)) {
    const tip = bilgi.type;
    const tanim = String(tip?.declaration || '').toLowerCase();
    if (tip === sql.Date || tanim === 'date') tarihSutunlari.add(ad);
    if (tip === sql.BigInt || tanim === 'bigint') bigintSutunlari.add(ad);
  }
  return recordset.map((satir) => {
    const yeni = {};
    for (const [ad, deger] of Object.entries(satir)) {
      if (deger instanceof Date) {
        yeni[ad] = tarihSutunlari.has(ad) ? deger.toISOString().slice(0, 10) : deger.toISOString();
      } else if (bigintSutunlari.has(ad) && deger !== null) {
        yeni[ad] = Number(deger);
      } else {
        yeni[ad] = deger;
      }
    }
    return yeni;
  });
}

function istekHazirla(hedef, params = {}) {
  const istek = hedef.request();
  for (const [ad, deger] of Object.entries(params)) {
    istek.input(ad, deger === undefined ? null : deger);
  }
  return istek;
}

// hedef: transaction içindeysek tx, değilsek havuz
async function sorgu(metin, params, hedef) {
  const h = hedef || (await havuz());
  const sonuc = await istekHazirla(h, params).query(metin);
  return satirlariDuzenle(sonuc.recordset);
}

async function tekil(metin, params, hedef) {
  const satirlar = await sorgu(metin, params, hedef);
  return satirlar[0];
}

async function calistir(metin, params, hedef) {
  const h = hedef || (await havuz());
  const sonuc = await istekHazirla(h, params).query(metin);
  return sonuc.rowsAffected[0] || 0;
}

async function prosedur(ad, params, hedef) {
  const h = hedef || (await havuz());
  const sonuc = await istekHazirla(h, params).execute(ad);
  return satirlariDuzenle(sonuc.recordset);
}

async function islemYap(fn) {
  const tx = new sql.Transaction(await havuz());
  await tx.begin();
  try {
    const sonuc = await fn(tx);
    await tx.commit();
    return sonuc;
  } catch (e) {
    try { await tx.rollback(); } catch { /* zaten geri alınmış olabilir */ }
    throw e;
  }
}

// SQL Server hata numarası (2627: UNIQUE ihlali, 547: FOREIGN KEY ihlali, 50001+: bizim THROW'larımız)
function hataNo(err) {
  return err?.number ?? err?.originalError?.info?.number;
}

module.exports = { sql, havuz, sorgu, tekil, calistir, prosedur, islemYap, hataNo };
