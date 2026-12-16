import UIKit

extension UIImage {
    // Profil fotoğrafını göndermeden önce küçültür (uzun kenar en fazla maxKenar piksel).
    // API en fazla 1 MB kabul ediyor; 512 px JPEG genelde 50-100 KB tutar.
    func kucult(maxKenar: CGFloat = 512) -> UIImage {
        let oran = min(1, maxKenar / max(size.width, size.height))
        guard oran < 1 else { return self }
        let yeniBoyut = CGSize(width: (size.width * oran).rounded(), height: (size.height * oran).rounded())
        let ayar = UIGraphicsImageRendererFormat.default()
        ayar.scale = 1
        return UIGraphicsImageRenderer(size: yeniBoyut, format: ayar).image { _ in
            draw(in: CGRect(origin: .zero, size: yeniBoyut))
        }
    }
}
