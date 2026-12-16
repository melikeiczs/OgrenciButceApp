import SwiftUI

// Giriş yaptıktan sonraki ana iskelet: 4 sekme + ortada (+) düğmesi.
// iOS'un standart sekme çubuğunda ortaya "işlem ekle" düğmesi koyulamadığı için
// alt menüyü kendimiz çiziyoruz.
enum Sekme: Hashable {
    case anaSayfa, istatistik, plan, ben
}

struct AnaSekmeler: View {
    @Environment(AppState.self) private var durum
    @State private var sekme: Sekme = .anaSayfa
    @State private var yeniIslem = false

    var body: some View {
        Group {
            switch sekme {
            case .anaSayfa:
                NavigationStack {
                    AnaSayfaEkrani(planaGit: { sekme = .plan })
                        .rotalar()
                }
            case .istatistik:
                NavigationStack {
                    IstatistikEkrani()
                        .rotalar()
                }
            case .plan:
                NavigationStack {
                    PlanEkrani()
                        .rotalar()
                }
            case .ben:
                NavigationStack {
                    BenEkrani()
                        .rotalar()
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AltMenu(sekme: $sekme) { yeniIslem = true }
        }
        .sheet(isPresented: $yeniIslem) {
            IslemFormu(duzenlenen: nil)
                .environment(durum)
        }
    }
}

private struct AltMenu: View {
    @Binding var sekme: Sekme
    let ekle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            sekmeDugmesi(.anaSayfa, "Ana Sayfa", "house", "house.fill")
            sekmeDugmesi(.istatistik, "İstatistik", "chart.bar", "chart.bar.fill")

            Button(action: ekle) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Tema.ana, in: Circle())
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("İşlem ekle")

            sekmeDugmesi(.plan, "Plan", "target", "target")
            sekmeDugmesi(.ben, "Ben", "person", "person.fill")
        }
        .padding(.top, 6)
        .padding(.horizontal, 8)
        .background {
            Color(hex: 0xFAF5EF).opacity(0.97)
                .overlay(alignment: .top) {
                    Rectangle().fill(Color(hex: 0xE2D2C1)).frame(height: 0.5)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func sekmeDugmesi(_ hedef: Sekme, _ ad: String, _ sembol: String, _ doluSembol: String) -> some View {
        let secili = sekme == hedef
        return Button {
            sekme = hedef
        } label: {
            VStack(spacing: 2) {
                Image(systemName: secili ? doluSembol : sembol)
                    .font(.system(size: 21, weight: secili ? .semibold : .regular))
                    .frame(height: 26)
                Text(ad)
                    .font(.system(size: 10, weight: secili ? .semibold : .medium))
            }
            .foregroundStyle(secili ? Tema.ana : Tema.ucuncul)
            .frame(maxWidth: .infinity, minHeight: 48)
        }
        .accessibilityAddTraits(secili ? .isSelected : [])
    }
}
