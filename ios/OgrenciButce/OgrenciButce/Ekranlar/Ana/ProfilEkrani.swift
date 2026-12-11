import SwiftUI

/// Profil sekmesi: kullanıcı kartı, hesaplar, kategoriler, rehber, gizlilik, çıkış ve hesap silme
struct ProfilEkrani: View {
    @Environment(AppState.self) private var app

    @State private var hesapSayisi: Int?
    @State private var kategoriSayisi: Int?
    @State private var duzenleAcik = false
    @State private var rehberAcik = false
    @State private var gizlilikAcik = false
    @State private var cikisOnayi = false
    @State private var silmeOnayi = false
    @State private var siliniyor = false
    @State private var hata: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text("Profil")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Tema.yazi)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    kullaniciKarti

                    if let hata { HataKutusu(mesaj: hata) }

                    grup {
                        NavigationLink { HesaplarEkrani() } label: {
                            satir("Hesaplarım", ikon: "wallet.pass",
                                  deger: hesapSayisi.map { "\($0) hesap" }, ok: true)
                        }
                        ayrac
                        NavigationLink { KategorilerEkrani() } label: {
                            satir("Kategoriler", ikon: "square.grid.2x2",
                                  deger: kategoriSayisi.map(String.init), ok: true)
                        }
                        ayrac
                        Button { duzenleAcik = true } label: {
                            satir("Aylık gelir tahmini", ikon: "banknote",
                                  deger: app.kullanici?.aylikGelirTahmini.map(Fmt.paraKisa) ?? "—", ok: true)
                        }
                    }

                    grup {
                        Button { rehberAcik = true } label: {
                            satir("Rehberi tekrar göster", ikon: "sparkles", ok: true)
                        }
                        ayrac
                        Button { gizlilikAcik = true } label: {
                            satir("Gizlilik ve aydınlatma metni", ikon: "lock.shield", ok: true)
                        }
                    }

                    grup {
                        Button { cikisOnayi = true } label: {
                            satir("Çıkış yap", ikon: "rectangle.portrait.and.arrow.right", ok: false)
                        }
                        ayrac
                        Button { silmeOnayi = true } label: {
                            satir("Hesabımı sil", ikon: "trash", ok: false, tehlikeli: true)
                        }
                        .disabled(siliniyor)
                    }

                    Text("Öğrenci Bütçe · sürüm 1.0")
                        .font(.caption)
                        .foregroundStyle(Tema.yaziSoluk)
                        .padding(.top, 4)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .temaZemin()
            .toolbar(.hidden, for: .navigationBar)
            .task(id: app.veriSurumu) { await sayilariYukle() }
        }
        .sheet(isPresented: $duzenleAcik) { ProfilDuzenleEkrani() }
        .sheet(isPresented: $rehberAcik) { RehberEkrani() }
        .sheet(isPresented: $gizlilikAcik) { GizlilikEkrani() }
        .confirmationDialog("Çıkış yapılsın mı?", isPresented: $cikisOnayi, titleVisibility: .visible) {
            Button("Kaydederek çık") { app.cikis(hesabiHatirla: true) }
            Button("Çıkış yap ve bilgilerimi unut", role: .destructive) { app.cikis(hesabiHatirla: false) }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("\"Kaydederek çık\" dersen bir dahaki girişte e-postanı yazmana gerek kalmaz, sadece şifreni girersin.")
        }
        .confirmationDialog("Hesabın kalıcı olarak silinsin mi?", isPresented: $silmeOnayi,
                            titleVisibility: .visible) {
            Button("Hesabımı sil", role: .destructive) { Task { await hesabiSil() } }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Bütün işlemlerin, hesapların, bütçelerin ve hedeflerin silinir. Bu işlem geri alınamaz.")
        }
    }

    // MARK: - Kullanıcı kartı

    private var kullaniciKarti: some View {
        HStack(spacing: 14) {
            ProfilAvatari(foto: app.profilFoto, basHarfler: app.kullanici?.basHarfler ?? "", boyut: 60)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.kullanici?.tamAd ?? "")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Tema.yazi)
                Text(app.kullanici?.eposta ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Tema.yaziSoluk)
                if let uni = app.kullanici?.universiteAdi {
                    Label(uni, systemImage: "graduationcap.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Tema.ana)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button { duzenleAcik = true } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.yazi)
                    .frame(width: 40, height: 40)
                    .background(Tema.zemin, in: Circle())
                    .overlay(Circle().stroke(Tema.kenar, lineWidth: 1))
            }
            .accessibilityLabel("Profili düzenle")
        }
        .temaKart(bosluk: 16, kose: 22)
    }

    // MARK: - Satır ve grup yardımcıları

    private func grup<Icerik: View>(@ViewBuilder _ icerik: () -> Icerik) -> some View {
        VStack(spacing: 0) { icerik() }
            .padding(.horizontal, 14)
            .background(Tema.kart, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tema.kenar, lineWidth: 1))
    }

    private var ayrac: some View {
        Divider().overlay(Color(hex: "#ECE5F5")).padding(.leading, 46)
    }

    private func satir(_ baslik: String, ikon: String, deger: String? = nil,
                       ok: Bool, tehlikeli: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: ikon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tehlikeli ? Tema.gider : Tema.ana)
                .frame(width: 34, height: 34)
                .background(tehlikeli ? Tema.giderZemin : Tema.lavantaAcik,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(baslik)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tehlikeli ? Tema.gider : Tema.yazi)
            Spacer()
            if let deger {
                Text(deger)
                    .font(.subheadline)
                    .foregroundStyle(Tema.yaziSoluk)
            }
            if ok {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(hex: "#B3A8C6"))
            }
        }
        .frame(height: 56)
        .contentShape(Rectangle())
    }

    // MARK: - API

    private func sayilariYukle() async {
        let api = app.api
        do {
            async let h: [Hesap] = api.get("/hesaplar")
            async let k: [Kategori] = api.get("/kategoriler")
            let (hesaplar, kategoriler) = try await (h, k)
            hesapSayisi = hesaplar.count
            kategoriSayisi = kategoriler.count
            hata = nil
        } catch {
            if !Task.isCancelled { hata = error.localizedDescription }
        }
    }

    private func hesabiSil() async {
        siliniyor = true
        do {
            try await app.hesabiSil()     // DELETE /api/auth/ben, sonra çıkış
        } catch {
            hata = error.localizedDescription
            siliniyor = false
        }
    }
}

// MARK: - Rehberi tekrar göster (tanıtım sayfaları)

struct RehberEkrani: View {
    @Environment(\.dismiss) private var kapat
    @State private var sayfa = 0

    private let sayfalar: [(baslik: String, aciklama: String)] = [
        ("Paranı takip et",
         "Gelir ya da gider eklemek için alttaki + düğmesine dokun. Bakiyen otomatik güncellenir."),
        ("Bütçe koy, sınırı aşma",
         "Planla → Bütçeler'den kategorilere aylık sınır koy. %80'e gelince \"Yaklaştı\", geçince \"Aşıldı\" görürsün."),
        ("Hedefine biriktir",
         "Planla → Hedefler'den bir hedef oluştur ve \"Para ekle\" ile birikimini büyüt."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Logo()
                Spacer()
                Button("Kapat") { kapat() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tema.ana)
                    .frame(height: 44)
            }

            TabView(selection: $sayfa) {
                ForEach(sayfalar.indices, id: \.self) { i in
                    TanitimSayfasi(no: i, baslik: sayfalar[i].baslik, aciklama: sayfalar[i].aciklama)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            Button(sayfa < sayfalar.count - 1 ? "Devam" : "Anladım") {
                if sayfa < sayfalar.count - 1 {
                    withAnimation { sayfa += 1 }
                } else {
                    kapat()
                }
            }
            .buttonStyle(AnaDugme())
        }
        .padding(.horizontal, 22)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .temaZemin()
    }
}

// MARK: - Gizlilik ve aydınlatma metni (KVKK)

struct GizlilikEkrani: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                FormBasligi(baslik: "Gizlilik")
                Group {
                    Text("Hangi verileri topluyoruz?").font(.headline)
                    Text("Adın, soyadın, e-posta adresin ve uygulamaya kendi girdiğin gelir, gider, hesap, bütçe ve hedef bilgileri.")
                    Text("Ne için kullanıyoruz?").font(.headline)
                    Text("Sadece sana bütçe özetlerini ve raporlarını göstermek için. Verilerin üçüncü kişilerle paylaşılmaz, reklam için kullanılmaz.")
                    Text("Banka bilgilerin").font(.headline)
                    Text("Uygulama bankana bağlanmaz. Kart ya da şifre bilgisi istemez ve saklamaz.")
                    Text("Haklarının kullanımı").font(.headline)
                    Text("6698 sayılı KVKK kapsamındaki haklarını kullanabilirsin. Profil → Hesabımı sil ile bütün verilerin kalıcı olarak silinir.")
                }
                .foregroundStyle(Tema.yazi)
                .font(.subheadline)

                Text("Bu metin taslaktır; uygulama yayınlanmadan önce hukuki olarak gözden geçirilmelidir.")
                    .font(.caption)
                    .foregroundStyle(Tema.yaziSoluk)
                    .padding(.top, 6)
            }
            .padding(22)
        }
        .temaZemin()
        .presentationDragIndicator(.visible)
    }
}
