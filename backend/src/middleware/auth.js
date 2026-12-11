const jwt = require('jsonwebtoken');

// İstek başlığındaki "Authorization: Bearer <token>" değerini doğrular.
// Geçerliyse req.userId doldurulur; bütün sorgular bu kimlikle sınırlanır.
function auth(req, res, next) {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    return res.status(401).json({ hata: 'Oturum gerekli' });
  }
  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    req.userId = Number(payload.sub);
    next();
  } catch {
    return res.status(401).json({ hata: 'Oturum süresi doldu, tekrar giriş yapın' });
  }
}

module.exports = auth;
