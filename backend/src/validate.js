// Basit doğrulama yardımcıları

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const bad = (msg) => new HttpError(400, msg);
const notFound = (msg = 'Kayıt bulunamadı') => new HttpError(404, msg);

// Sıfırdan büyük tutar (işlem, bütçe limiti, hedef)
function amount(v, field = 'tutar') {
  const n = Number(v);
  if (!Number.isFinite(n) || n <= 0) throw bad(`${field} sıfırdan büyük bir sayı olmalı`);
  if (n > 9999999999) throw bad(`${field} çok büyük`);
  return Math.round(n * 100) / 100;
}

// Boş bırakılabilen, sıfır veya pozitif tutar (başlangıç bakiyesi, aylık gelir)
function optionalAmount(v, field) {
  if (v === undefined || v === null || v === '') return null;
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) throw bad(`${field} sıfır veya pozitif bir sayı olmalı`);
  if (n > 9999999999) throw bad(`${field} çok büyük`);
  return Math.round(n * 100) / 100;
}

function id(v, field) {
  const n = Number(v);
  if (!Number.isInteger(n) || n <= 0) throw bad(`${field} geçersiz`);
  return n;
}

function date(v, field = 'tarih') {
  if (typeof v !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(v) || isNaN(Date.parse(v))) {
    throw bad(`${field} YYYY-AA-GG biçiminde olmalı`);
  }
  return v;
}

function type(v) {
  if (v !== 'gelir' && v !== 'gider') throw bad("tur 'gelir' veya 'gider' olmalı");
  return v;
}

function text(v, field, { required = true, max = 255 } = {}) {
  if (v === undefined || v === null || v === '') {
    if (required) throw bad(`${field} zorunlu`);
    return null;
  }
  const s = String(v).trim();
  if (!s) {
    if (required) throw bad(`${field} zorunlu`);
    return null;
  }
  if (s.length > max) throw bad(`${field} en fazla ${max} karakter olabilir`);
  return s;
}

function yearMonth(q) {
  const now = new Date();
  const yil = q.yil ? Number(q.yil) : now.getFullYear();
  const ay = q.ay ? Number(q.ay) : now.getMonth() + 1;
  if (!Number.isInteger(yil) || yil < 2000 || yil > 2100) throw bad('yil geçersiz');
  if (!Number.isInteger(ay) || ay < 1 || ay > 12) throw bad('ay 1-12 arasında olmalı');
  return { yil, ay };
}

const iki = (n) => String(n).padStart(2, '0');

// Bugünün tarihi, Mac'in saat dilimine göre ("2026-12-07").
// SQL Server konteyneri UTC'de çalıştığı için "bugün" bilgisini API veriyor.
function today() {
  const d = new Date();
  return `${d.getFullYear()}-${iki(d.getMonth() + 1)}-${iki(d.getDate())}`;
}

// Bir ayın ilk günü ve bir sonraki ayın ilk günü: tarih >= baslangic AND tarih < bitis
function monthRange(yil, ay) {
  const sonrakiYil = ay === 12 ? yil + 1 : yil;
  const sonrakiAy = ay === 12 ? 1 : ay + 1;
  return { baslangic: `${yil}-${iki(ay)}-01`, bitis: `${sonrakiYil}-${iki(sonrakiAy)}-01` };
}

module.exports = {
  HttpError, bad, notFound, amount, optionalAmount, id, date, type, text,
  yearMonth, today, monthRange,
};
