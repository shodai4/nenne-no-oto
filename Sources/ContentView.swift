import SwiftUI

/// 一枚だけの画面。タイルを押した瞬間に鳴る。
struct ContentView: View {
    @StateObject private var review = ReviewPrompt()
    @EnvironmentObject private var engine: SoundEngine
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var trial: TrialStore
    @EnvironmentObject private var rewarded: RewardedAdManager

    @State private var showUnlock = false
    @State private var toast: String?
    /// 長押しで大きさを調整している音。
    @State private var levelTarget: NenneSound?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 7), count: 4)

    var body: some View {
        ZStack {
            Night.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                soundGrid
                bottomBar
                if !pro.isPro {
                    BannerAdView()
                        .frame(width: 320, height: BannerAdView.height)
                        .frame(maxWidth: .infinity)
                        .background(Night.canvasDeep)
                        .background(Night.canvasDeep.ignoresSafeArea(edges: .bottom))
                }
            }

            if let target = levelTarget {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture { levelTarget = nil }

                levelPanel(target)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.horizontal, 26)
                    .padding(.bottom, 150)
            }

            if let toast {
                Text(toast)
                    .font(Night.font(12))
                    .foregroundStyle(Night.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Night.panelSoft)
                    .overlay(Rectangle().strokeBorder(Night.line, lineWidth: 1))
                    .padding(.bottom, 120)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $showUnlock) {
            UnlockSheet()
        }
        .onAppear {
            rewarded.preload()
            #if DEBUG
            // CI の画面確認用。Debug ビルドだけの入口。
            if ProcessInfo.processInfo.arguments.contains("--smoke-unlock") {
                showUnlock = true
            }
            if ProcessInfo.processInfo.arguments.contains("--smoke-trial") {
                trial.start()
            }
            #endif
        }
        // 音が鳴った時間だけを、評価のお願いの材料にする。
        .onChange(of: engine.isPlaying) { _, playing in
            if playing {
                review.notePlayStarted()
            } else {
                review.notePlaybackEnded()
            }
        }
        // シートが重なっているあいだは聞かない。
        .onChange(of: showUnlock) { _, showing in
            review.isSuppressed = showing
        }
        .task {
            // 起動直後に重ならないよう、画面が落ち着いてから。
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            review.noteLaunch()
        }
    }

    // MARK: - 大きさ

    private func levelPanel(_ sound: NenneSound) -> some View {
        HStack(spacing: 10) {
            PixelArtView(sound: sound.id, size: 24)
            Slider(
                value: Binding(
                    get: { engine.level(for: sound.id) },
                    set: { engine.setLevel($0, for: sound.id) }
                ),
                in: 0.15...1.0
            )
            .tint(Night.moon)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Night.panelSoft)
        .overlay(Rectangle().strokeBorder(Night.moon.opacity(0.6), lineWidth: 1))
    }

    // MARK: - 上

    private var header: some View {
        let presentation = UnlockPresentation.resolve(isPro: pro.isPro, trialActive: trial.isActive)
        return HStack(spacing: 8) {
            PixelArtView.mascot(size: 36)
            Text(L10n.text("ねんねの音", "Nenne"))
                .font(Night.font(13))
                .foregroundStyle(Night.inkSoft)
            Spacer(minLength: 0)
            if presentation == .trialActive, let trialLabel = trial.label {
                Text(trialLabel)
                    .font(Night.font(9))
                    .foregroundStyle(Night.inkDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            mixToggle
            if let badge = presentation.badge() {
                // 買い切り済みは、★の代わりに「こうにゅうずみ」を出す。押すとシート。
                Button {
                    showUnlock = true
                } label: {
                    purchasedBadge(badge)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(badge)
            } else {
                Button {
                    rewarded.preload()
                    showUnlock = true
                } label: {
                    PixelSymbol(kind: .star, size: 18, color: Night.inkDim)
                        .frame(width: 40, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .opacity(0.9)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    /// 右上の「こうにゅうずみ」。月あかりの色の文字で、ひかえめに。
    private func purchasedBadge(_ text: String) -> some View {
        HStack(spacing: 5) {
            PixelSymbol(kind: .star, size: 12, color: Night.moon)
            Text(text)
                .font(Night.font(9))
                .foregroundStyle(Night.moon)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .background(Night.panelSoft)
        .overlay(Rectangle().strokeBorder(Night.moon.opacity(0.55), lineWidth: 1))
        .contentShape(Rectangle())
    }

    // MARK: - かさねる

    /// 1音だけ（既定）とかさねる（3音まで）の切りかえ。
    /// ひらいていないときは、押すと「ひらく」シートを出す。
    private var mixToggle: some View {
        let entitled = pro.isPro || trial.isActive
        let on = entitled && engine.mixMode
        return Button {
            if entitled {
                engine.mixMode.toggle()
            } else {
                rewarded.preload()
                showUnlock = true
            }
        } label: {
            Text(L10n.text("かさねる", "Mix"))
                .font(Night.font(10))
                .foregroundStyle(on ? Night.canvasDeep : (entitled ? Night.inkSoft : Night.inkDim))
                .lineLimit(1)
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
                .background(on ? Night.moon : Night.panelSoft)
                .overlay(Rectangle().strokeBorder(on ? Night.moon : Night.line, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L10n.text("かさねる", "Mix"))
        .accessibilityValue(on ? L10n.text("オン", "On") : L10n.text("オフ", "Off"))
        .opacity(entitled ? 1 : 0.55)
    }

    // MARK: - タイル

    private var soundGrid: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LazyVGrid(columns: columns, spacing: 7) {
                        ForEach(SoundCatalog.all) { sound in
                            tile(sound)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func tile(_ sound: NenneSound) -> some View {
        let isActive = engine.activeIDs.contains(sound.id)
        let isUnlocked = pro.isPro || trial.isActive
        let isLocked = !SoundCatalog.isUnlocked(sound.id, isPro: isUnlocked)

        return Button {
            handle(engine.toggle(sound, isPro: isUnlocked), sound: sound)
        } label: {
            VStack(spacing: 4) {
                PixelArtView(sound: sound.id, size: 34, opacity: isLocked ? 0.35 : 1)
                Text(sound.label(for: AppLanguage.current))
                    .font(Night.font(11))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(isActive ? Night.moon : (isLocked ? Night.inkDim : Night.inkSoft))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(isActive ? Night.panelOn : Night.panel)
            .overlay(
                Rectangle()
                    .strokeBorder(isActive ? Night.moon : Night.line, lineWidth: isActive ? 2 : 1)
            )
            .shadow(color: isActive ? Night.moon.opacity(0.25) : .clear, radius: 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                guard isActive else { return }
                levelTarget = sound
            }
        )
        .accessibilityLabel(sound.label(for: AppLanguage.current))
        .accessibilityValue(isActive ? L10n.text("なっている", "Playing") : "")
    }

    private func handle(_ outcome: ToggleOutcome, sound: NenneSound) {
        switch outcome {
        case .locked:
            rewarded.preload()
            showUnlock = true
        case .full:
            flash(L10n.text("3つまで", "Max 3 sounds"))
        case .started, .replaced, .stopped:
            break
        }
    }

    private func flash(_ text: String) {
        withAnimation(.easeOut(duration: 0.15)) { toast = text }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            withAnimation(.easeIn(duration: 0.2)) {
                if toast == text { toast = nil }
            }
        }
    }

    // MARK: - 下

    private var bottomBar: some View {
        VStack(spacing: 9) {
            HStack(spacing: 6) {
                PixelSymbol(kind: .clock, size: 16, color: Night.inkDim)
                    .padding(.trailing, 2)
                ForEach(TimerChoice.allCases) { choice in
                    NightChip(title: choice.title, selected: engine.timerChoice == choice) {
                        engine.timerChoice = choice
                    }
                }
            }

            HStack(spacing: 10) {
                PixelSymbol(kind: .speaker, size: 17, color: Night.inkDim)
                Slider(value: $engine.volume, in: 0...1)
                    .tint(Night.moon)
                    .frame(maxWidth: .infinity)

                Button {
                    engine.stopAll()
                } label: {
                    PixelSymbol(kind: .stop, size: 18, color: engine.isPlaying ? Night.moon : Night.inkDim)
                        .frame(width: 46, height: 34)
                        .background(engine.isPlaying ? Night.panelSoft : Night.panel)
                        .overlay(
                            Rectangle().strokeBorder(engine.isPlaying ? Night.moon : Night.line, lineWidth: 1)
                        )
                }
                .buttonStyle(PressStyle())
                .disabled(!engine.isPlaying)
                .accessibilityLabel(L10n.text("とめる", "Stop"))
            }
        }
        .padding(.horizontal, 13)
        .padding(.top, 9)
        .padding(.bottom, 7)
        .background(Night.panel.opacity(0.45))
        .overlay(alignment: .top) {
            Rectangle().fill(Night.lineSoft).frame(height: 1)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(SoundEngine())
        .environmentObject(ProStore())
        .environmentObject(TrialStore())
        .environmentObject(RewardedAdManager())
        .preferredColorScheme(.dark)
}
