import SwiftUI

/// ひらく（きょういっぱい／買い切り）。文字は短く、選択肢は少なく。
/// 買い切り済み・きょういっぱいのときは、売るものを出さない。
struct UnlockSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var trial: TrialStore
    @EnvironmentObject private var rewarded: RewardedAdManager

    @State private var isShowingAd = false

    private var presentation: UnlockPresentation {
        UnlockPresentation.resolve(isPro: pro.isPro, trialActive: trial.isActive)
    }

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
                .accessibilityLabel(L10n.text("とじる", "Close"))
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            Spacer(minLength: 0)

            VStack(spacing: 14) {
                PixelArtView.mascot(size: 84)

                if let title = presentation.title() {
                    titleBlock(title)
                }

                VStack(spacing: 8) {
                    if presentation.showsAdButton {
                        adButton
                    }
                    if presentation.showsBuyButton {
                        buyButton
                    }
                    if presentation == .purchased {
                        closeButton
                    }
                }

                if presentation.showsRestoreButton {
                    restoreButton
                }

                if let message = pro.message {
                    Text(message)
                        .font(Night.font(10))
                        .foregroundStyle(Night.inkSoft)
                }

                if presentation == .purchased {
                    reviewLink
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Night.canvas)
        .presentationDetents([.medium])
        .presentationDragIndicator(.hidden)
        .presentationBackground(Night.canvas)
        .task {
            // 買ってあるなら、商品も広告も読みにいかない。
            guard !pro.isPro else { return }
            if pro.product == nil { await pro.loadProduct() }
            rewarded.preload()
        }
    }

    // MARK: - 評価

    /// 買った人にだけ、ひかえめに。押したときだけ星を書くページが開く。
    private var reviewLink: some View {
        Button {
            if let url = ReviewGate.writeReviewURL(appStoreID: ReviewPrompt.appStoreID) {
                openURL(url)
            }
        } label: {
            Text(L10n.text("よかったら、評価で応援", "Enjoying it? Leave a review"))
                .font(Night.font(9))
                .foregroundStyle(Night.inkDim)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(minHeight: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L10n.text("よかったら、評価で応援", "Enjoying it? Leave a review"))
    }

    // MARK: - 見出し

    /// 「すべて かいほうずみ」など、いまの状態をひと目で。
    private func titleBlock(_ title: String) -> some View {
        VStack(spacing: 7) {
            Text(title)
                .font(Night.font(presentation == .purchased ? 17 : 15))
                .foregroundStyle(presentation == .purchased ? Night.moon : Night.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let detail = presentation.detail() {
                Text(detail)
                    .font(Night.font(10))
                    .foregroundStyle(Night.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    // MARK: - ボタン

    private var adButton: some View {
        VStack(spacing: 5) {
            Button {
                watchAd()
            } label: {
                HStack(spacing: 9) {
                    PixelSymbol(kind: .play, size: 15, color: Night.moon)
                    Text(adTitle)
                        .font(Night.font(14))
                        .foregroundStyle(Night.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .allowsTightening(true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity)
                .background(Night.panel)
                .overlay(Rectangle().strokeBorder(Night.line, lineWidth: 1))
            }
            .buttonStyle(PressStyle())
            .disabled(rewarded.isLoading || isShowingAd)
            .accessibilityHint(rewarded.status == .unavailable ? L10n.text("もういちど よみこみます", "Tap again to try loading") : "")

            if rewarded.status == .unavailable {
                Text(L10n.text("すこし まって、もういちど", "Please wait, then try again"))
                    .font(Night.font(9))
                    .foregroundStyle(Night.inkDim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 2)
            }
        }
    }

    private var buyButton: some View {
        Button {
            buy()
        } label: {
            HStack(spacing: 9) {
                PixelSymbol(kind: .star, size: 15, color: Night.canvasDeep)
                Text(buyTitle)
                    .font(Night.font(15))
                    .foregroundStyle(Night.canvasDeep)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .allowsTightening(true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(Night.moon)
        }
        .buttonStyle(PressStyle())
        .disabled(pro.isLoading)
    }

    /// 買い切り済みのときの、ただひとつのボタン。
    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Text(L10n.text("とじる", "Close"))
                .font(Night.font(14))
                .foregroundStyle(Night.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Night.panel)
                .overlay(Rectangle().strokeBorder(Night.moon.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    private var restoreButton: some View {
        Button {
            Task { await pro.restore() }
        } label: {
            Text(L10n.text("もどす", "Restore"))
                .font(Night.font(11))
                .foregroundStyle(Night.inkDim)
                .padding(.vertical, 4)
        }
        .buttonStyle(PressStyle())
    }

    // MARK: - ことば

    private var adTitle: String {
        switch rewarded.status {
        case .ready:
            return L10n.text("広告を見て 今日いっぱいつかう", "Watch an ad to use all day")
        case .idle, .loading:
            return L10n.text("よみこみちゅう", "Loading...")
        case .unavailable:
            return L10n.text("いまは みられません", "Not available now")
        }
    }

    /// きょういっぱいのときは「ずっと」ひらく買い切りを、ちいさく勧める。
    private var buyTitle: String {
        let language = AppLanguage.current
        let base = presentation == .trialActive
            ? L10n.text("買い切りで ずっと解放", "Unlock forever", language: language)
            : L10n.text("買い切りで すべて解放", "Unlock all sounds", language: language)
        guard let price = pro.priceText else { return base }
        return language == .ja ? "\(base)（\(price)）" : "\(base) (\(price))"
    }

    // MARK: - 動き

    private func watchAd() {
        guard rewarded.isReady else {
            // 取れていないときは、押し直しで待ち時間を飛ばして読み直す。
            rewarded.preload(force: true)
            return
        }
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
