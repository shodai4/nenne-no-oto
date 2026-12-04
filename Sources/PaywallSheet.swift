import SwiftUI

/// 買い切りの案内。文字は少なく、アイコンと短い言葉だけ。
struct PaywallSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var pro: ProStore

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    PixelSymbol(kind: .stop, size: 14, color: Night.inkDim)
                        .frame(width: 36, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("とじる")
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            VStack(spacing: 18) {
                PixelArtView.mascot(size: 96)

                VStack(spacing: 12) {
                    row(icons: [.pinkNoise, .waves, .bonfire], title: "ぜんぶの おと")
                    row(icons: [.rain, .heartbeat, .musicBox], title: "3つまで かさねる")
                    row(icons: [.whiteNoise, .dryer], title: "こうこく なし", extra: nil)
                }

                Button {
                    Task { await pro.purchase() }
                } label: {
                    HStack(spacing: 8) {
                        PixelSymbol(kind: .star, size: 16, color: Night.canvasDeep)
                        Text(priceLine)
                            .font(Night.font(17))
                            .foregroundStyle(Night.canvasDeep)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Night.moon)
                }
                .buttonStyle(PressStyle())
                .disabled(pro.isLoading)

                Button {
                    Task { await pro.restore() }
                } label: {
                    Text("もどす")
                        .font(Night.font(12))
                        .foregroundStyle(Night.inkDim)
                        .padding(.vertical, 6)
                }
                .buttonStyle(PressStyle())

                if let message = pro.message {
                    Text(message)
                        .font(Night.font(11))
                        .foregroundStyle(Night.inkSoft)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Night.canvas)
        .presentationDetents([.medium])
        .presentationDragIndicator(.hidden)
        .presentationBackground(Night.canvas)
        .task {
            if pro.product == nil { await pro.loadProduct() }
        }
    }

    private var priceLine: String {
        if pro.hasPurchased { return "ひらいた" }
        if let price = pro.priceText { return "ひらく  \(price)" }
        return "ひらく"
    }

    private func row(icons: [SoundID], title: String, extra: String? = nil) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: -2) {
                ForEach(icons) { id in
                    PixelArtView(sound: id, size: 26)
                }
            }
            .frame(width: 84, alignment: .leading)

            Text(title)
                .font(Night.font(13))
                .foregroundStyle(Night.ink)
            Spacer(minLength: 0)
            PixelSymbol(kind: .star, size: 12, color: Night.moon.opacity(0.7))
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    PaywallSheet()
        .environmentObject(ProStore())
        .preferredColorScheme(.dark)
}
