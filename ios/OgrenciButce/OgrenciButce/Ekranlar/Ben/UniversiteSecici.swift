import SwiftUI

// Aranabilir üniversite listesi (GET /api/universiteler?ara=...).
// Seçilince geri döner; "Seçimi kaldır" ile üniversite boşaltılabilir.
struct UniversiteSecici: View {
    @Environment(\.dismiss) private var geri
    let secildi: (Universite?) -> Void

    @State private var ara = ""
    @State private var liste: [Universite] = []
    @State private var yukleniyor = true

    var body: some View {
        List {
            Section {
                Button("Seçimi kaldır") {
                    secildi(nil)
                    geri()
                }
                .foregroundStyle(Tema.ikincil)
            }
            .temaSatiri()

            Section {
                if yukleniyor && liste.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if liste.isEmpty {
                    Text("Sonuç yok").foregroundStyle(Tema.ikincil)
                }
                ForEach(liste) { u in
                    Button {
                        secildi(u)
                        geri()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(u.ad).foregroundStyle(Tema.yazi)
                            if let il = u.il {
                                Text(il).font(.footnote).foregroundStyle(Tema.ikincil)
                            }
                        }
                    }
                }
            }
            .temaSatiri()
        }
        .temaListesi()
        .searchable(text: $ara, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Üniversite ya da il ara")
        .navigationTitle("Üniversite")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: ara) {
            // Her tuşta değil, yazmayı bırakınca ara
            if !ara.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            if Task.isCancelled { return }
            yukleniyor = true
            liste = (try? await APIClient.shared.getir(
                "universiteler", sorgu: ara.isEmpty ? [:] : ["ara": ara])) ?? []
            yukleniyor = false
        }
    }
}
