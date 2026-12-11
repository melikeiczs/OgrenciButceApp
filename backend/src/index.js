require('dotenv').config();
const express = require('express');
const cors = require('cors');
const { tekil, hataNo } = require('./db');
const auth = require('./middleware/auth');

if (!process.env.JWT_SECRET) {
  console.error('HATA: .env dosyasında JWT_SECRET tanımlı değil');
  process.exit(1);
}

const app = express();
app.use(cors());
// Profil fotoğrafı base64 olarak geldiği için sınır 2 MB (fotoğraf en fazla 1 MB)
app.use(express.json({ limit: '2mb' }));

// Sağlık kontrolü (API ve veritabanı ayakta mı?)
app.get('/api/saglik', async (req, res) => {
  await tekil('SELECT 1 AS ok');
  res.json({ durum: 'ok', veritabani: 'SQL Server' });
});

app.use('/api/auth', require('./routes/auth'));
app.use('/api/kurulum', auth, require('./routes/setup'));
app.use('/api/kategoriler', auth, require('./routes/categories'));
app.use('/api/hesaplar', auth, require('./routes/accounts'));
app.use('/api/islemler', auth, require('./routes/transactions'));
app.use('/api/butceler', auth, require('./routes/budgets'));
app.use('/api/hedefler', auth, require('./routes/goals'));
app.use('/api/raporlar', auth, require('./routes/reports'));
app.use('/api/universiteler', auth, require('./routes/universities'));

app.use((req, res) => res.status(404).json({ hata: 'Adres bulunamadı' }));

// Merkezi hata yakalayıcı (Express 5 async hataları otomatik buraya iletir)
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err.status) return res.status(err.status).json({ hata: err.message });
  if (err.type === 'entity.parse.failed') return res.status(400).json({ hata: 'Geçersiz JSON' });

  const no = hataNo(err);
  // Trigger ve prosedürlerdeki THROW 50001... hataları: mesaj doğrudan kullanıcıya gider
  if (no >= 50000 && no < 51000) return res.status(400).json({ hata: err.message });
  if (no === 2627 || no === 2601) return res.status(400).json({ hata: 'Bu kayıt zaten var' });
  if (no === 547) return res.status(400).json({ hata: 'Bu kayıt başka kayıtlarda kullanıldığı için işlem yapılamadı' });
  if (['ELOGIN', 'ESOCKET', 'ETIMEOUT', 'ECONNCLOSED'].includes(err.code)) {
    console.error('Veritabanı bağlantı hatası:', err.message);
    return res.status(503).json({ hata: 'Veritabanına bağlanılamadı' });
  }
  console.error(err);
  res.status(500).json({ hata: 'Sunucu hatası' });
});

const port = Number(process.env.PORT || 3000);
const host = process.env.HOST || '127.0.0.1';
app.listen(port, host, () => console.log(`API çalışıyor: http://${host}:${port}/api`));
