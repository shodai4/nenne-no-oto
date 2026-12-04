import SwiftUI

/// ひらく（1時間おためし／買い切り）。文字は短く、選択肢は2つだけ。
struct UnlockSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var trial: TrialStore
    @EnvironmentObject private var rewarded: RewardedAdManager

    @State private var isShowingAd = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    PixelSymbol(kind: .stop, size: 13, color: Night.inkDim)
                        .frame(width: 40, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("とじる")
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            Spacer(minLength: 0)

            VStack(spacing: 14) {
                PixelArtView.mascot(size: 84)

                VStack(spacing: 10) {
                    Button {
                        watchAd()
                    } label: {
                        HStack(spacing: 9) {
                            PixelSymbol(kind: .play, size: 15, color: Night.moon)
                            Text(rewarded.isReady ? "どうがで 1じかん" : "よみこみちゅう")
                                .font(Night.font(14))
                                .foregroundStyle(Night.ink)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        .frame(maxWidth: .infinity)
                        .background(Night.panel)
                        .overlay(Rectangle().strokeBorder(Night.line, lineWidth: 1))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(!rewarded.isReady || isShowingAd)

                    Button {
                        buy()
                    } label: {
                        HStack(spacing: 9) {
                            PixelSymbol(kind: .star, size: 15, color: Night.canvasDeep)
                            Text(priceLine)
                                .font(Night.font(15))
                                .foregroundStyle(Night.canvasDeep)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity)
                        .background(Night.moon)
                    }
                    .buttonStyle(PressStyle())
                    .disabled(pro.isLoading)
                }

                Button {
                    Task { await pro.restore() }
                } label: {
                    Text("もどす")
                        .font(Night.font(11))
                        .foregroundStyle(Night.inkDim)
                        .padding(.vertical, 4)
                }
                .buttonStyle(PressStyle())

                if let message = pro.message {
                    Text(message)
                        .font(Night.font(10))
                        .foregroundStyle(Night.inkSoft)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Night.canvas)
        .presentationDetents([.medium])
        .presentationDragIndicator(.hidden)
        .presentationBackground(Night.canvas)
        .task {
            if pro.product == nil { await pro.loadProduct() }
            rewarded.preload()
        }
    }

    private var priceLine: String {
        if let price = pro.priceText { return "\(price) で ずっと" }
        return "ずっと ひらく"
    }

    private func watchAd() {
        isShowingAd = true
        rewarded.present {
            trial.start()
            dismiss()
        } onDismiss: {
            isShowingAd = false
        }
    }

    private func buy() {
        Task {
            await pro.purchase()
            if pro.isPro { dismiss() }
        }
    }
}

#Preview {
    UnlockSheet()
        .environmentObject(ProStore())
        .environmentObject(TrialStore())
        .environmentObject(RewardedAdManager())
        .preferredColorScheme(.dark)
}
