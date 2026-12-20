import AVFoundation
import Foundation
import MediaPlayer

/// スリープタイマーの選択肢。
enum TimerChoice: String, CaseIterable, Identifiable {
    case none
    case min15
    case min30
    case min60

    var id: String { rawValue }

    /// タイルに出す文字。数字と ∞ だけ。
    var title: String {
        switch self {
        case .none: return "∞"
        case .min15: return "15"
        case .min30: return "30"
        case .min60: return "60"
        }
    }

    var minutes: Int? {
        switch self {
        case .none: return nil
        case .min15: return 15
        case .min30: return 30
        case .min60: return 60
        }
    }
}

/// タイルを押した結果。画面側が案内を出すために使う。
enum ToggleOutcome {
    case started
    case replaced
    case stopped
    case locked
    case full
}

/// 音を流す。既定は1音だけ。かさねるトグルがオンのときだけ最大3音。
/// 音源はアプリの中だけ。外へ取りに行かない。
@MainActor
final class SoundEngine: ObservableObject {
    @Published private(set) var activeIDs: Set<SoundID> = []
    @Published private(set) var isFadingOut = false
    @Published private(set) var remaining: TimeInterval?
    @Published var errorMessage: String?

    /// かさねる（複数再生）。既定はオフ＝1音だけ。
    @Published var mixMode: Bool {
        didSet {
            defaults.set(mixMode, forKey: Self.mixKey)
            if !mixMode { keepOnlyLatest() }
        }
    }

    @Published var timerChoice: TimerChoice {
        didSet {
            defaults.set(timerChoice.rawValue, forKey: Self.timerKey)
            restartTimer()
        }
    }

    @Published var volume: Double {
        didSet {
            defaults.set(volume, forKey: Self.volumeKey)
            applyVolume()
        }
    }

    /// 音ごとの大きさ（0.2〜1.0）。重ねたときのバランスを取る。
    @Published private(set) var levels: [String: Double] = [:]

    private var players: [SoundID: AVAudioPlayer] = [:]
    /// 鳴らした順（古い→新しい）。1音モードに戻すときに、いちばん新しい音だけ残す。
    private var order: [SoundID] = []
    /// フェードアウト中のプレイヤーの数。0 になってからセッションを閉じる。
    private var fading = 0
    private var scheduleTask: Task<Void, Never>?
    private var tickTask: Task<Void, Never>?
    private var endDate: Date?
    private let defaults: UserDefaults
    private var observers: [NSObjectProtocol] = []

    static let volumeKey = "nenne.volume"
    static let levelsKey = "nenne.levels"
    static let timerKey = "nenne.timer"
    static let mixKey = "nenne.mix"
    /// 流しはじめの、ごく短い立ち上がり。
    static let fadeIn: TimeInterval = 2.0
    /// 1音モードで、前の音と入れかわるときの引き際。
    static let swapFadeOut: TimeInterval = 1.2
    /// 手で止めるときの余韻。
    static let manualFadeOut: TimeInterval = 2.5
    /// タイマーが来たときの、眠りを妨げない引い方。
    static let timerFadeOut: TimeInterval = 8.0

    var isPlaying: Bool { !activeIDs.isEmpty }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.volume = defaults.object(forKey: Self.volumeKey) as? Double ?? 0.65
        self.levels = defaults.dictionary(forKey: Self.levelsKey) as? [String: Double] ?? [:]
        self.mixMode = defaults.object(forKey: Self.mixKey) as? Bool ?? false
        let savedTimer = defaults.string(forKey: Self.timerKey).flatMap(TimerChoice.init(rawValue:))
        self.timerChoice = savedTimer ?? .min30
        configureRemoteCommands()
        observeAudioSession()
    }

    // MARK: - 再生

    /// タイルを押したときの入口。押した瞬間から鳴る。
    /// 何が起きるかは MixPolicy が決める（自己テストで確認している）。
    /// かさねるは、ひらいているとき（Pro／おためし中）だけ効く。
    func toggle(_ sound: NenneSound, isPro: Bool) -> ToggleOutcome {
        switch MixPolicy.decide(tapped: sound.id, active: order,
                                mix: mixMode && isPro, entitled: isPro) {
        case .locked:
            return .locked
        case .stop(let id):
            remove(id)
            return .stopped
        case .full:
            return .full
        case .replace(let old, let id):
            fadeOut(old, seconds: Self.swapFadeOut)
            add(id)
            return .replaced
        case .start(let id):
            add(id)
            return .started
        }
    }

    private func add(_ id: SoundID) {
        let sound = SoundCatalog.sound(id)
        do {
            try activateSession()
            guard let url = Self.soundURL(for: sound) else {
                errorMessage = L10n.text("音源が見つかりませんでした。", "Sound file not found.")
                return
            }
            // 既に同じ音が鳴っていたら、作り直さない。
            if let existing = players[id] {
                existing.setVolume(Float(volume * level(for: id)) * sound.gain, fadeDuration: Self.fadeIn)
            } else {
                let player = try AVAudioPlayer(contentsOf: url)
                player.numberOfLoops = -1
                player.volume = 0
                player.prepareToPlay()
                guard player.play() else {
                    errorMessage = L10n.text("音を出せませんでした。", "Could not play the sound.")
                    return
                }
                player.setVolume(Float(volume * level(for: id)) * sound.gain, fadeDuration: Self.fadeIn)
                players[id] = player
            }
            order.removeAll { $0 == id }
            order.append(id)
            activeIDs.insert(id)
            isFadingOut = false
            errorMessage = nil
            restartTimer()
            updateNowPlaying()
        } catch {
            errorMessage = L10n.text("音を出せませんでした。", "Could not play the sound.")
        }
    }

    private func remove(_ id: SoundID) {
        fadeOut([id], seconds: Self.manualFadeOut * 0.6)
        finishIfSilent()
    }

    /// 指定の音を、指定の長さで引かせてから消す。
    private func fadeOut(_ ids: Set<SoundID>, seconds: TimeInterval) {
        for id in ids {
            guard let player = players[id] else {
                activeIDs.remove(id)
                order.removeAll { $0 == id }
                continue
            }
            player.setVolume(0, fadeDuration: seconds)
            players[id] = nil
            activeIDs.remove(id)
            order.removeAll { $0 == id }
            fading += 1
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                player.stop()
                guard let self else { return }
                self.fading = max(0, self.fading - 1)
                self.finishIfSilent()
            }
        }
    }

    /// かさねるを切ったとき、いちばん新しく鳴らした1音だけを残す。
    private func keepOnlyLatest() {
        guard order.count > 1, let latest = order.last else { return }
        let others = Set(order.filter { $0 != latest })
        fadeOut(others, seconds: Self.swapFadeOut)
    }

    /// 手で止める。少しずつ下げてから消す。
    func stopAll() {
        guard !activeIDs.isEmpty else { return }
        isFadingOut = true
        scheduleTask?.cancel()
        scheduleTask = nil
        tickTask?.cancel()
        tickTask = nil
        for (_, player) in players {
            player.setVolume(0, fadeDuration: Self.manualFadeOut)
        }
        let leaving = players
        players.removeAll()
        activeIDs.removeAll()
        order.removeAll()
        endDate = nil
        remaining = nil
        fading += leaving.count
        // ここで scheduleTask を使い回さない（新しい音が鳴りはじめたときに、
        // 古い音の後始末とセッションの閉鎖を取り違えないため）。
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.manualFadeOut * 1_000_000_000))
            for (_, player) in leaving { player.stop() }
            guard let self else { return }
            self.fading = max(0, self.fading - leaving.count)
            if self.players.isEmpty {
                self.isFadingOut = false
                self.remaining = nil
            }
            self.finishIfSilent()
        }
        updateNowPlaying()
    }

    private func finishIfSilent() {
        if players.isEmpty && fading <= 0 {
            deactivateSession()
            updateNowPlaying()
        }
    }

    // MARK: - タイマー

    private func restartTimer() {
        scheduleTask?.cancel()
        scheduleTask = nil
        tickTask?.cancel()
        tickTask = nil

        guard !activeIDs.isEmpty else {
            endDate = nil
            remaining = nil
            return
        }
        guard let minutes = timerChoice.minutes else {
            endDate = nil
            remaining = nil
            return
        }

        let end = Date().addingTimeInterval(TimeInterval(minutes * 60))
        endDate = end
        remaining = end.timeIntervalSinceNow

        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled else { return }
                self.remaining = self.endDate?.timeIntervalSinceNow
            }
        }

        let fadeStart = end.addingTimeInterval(-Self.timerFadeOut)
        scheduleTask = Task { [weak self] in
            let wait = fadeStart.timeIntervalSinceNow
            if wait > 0 {
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
            guard let self, !Task.isCancelled, !self.players.isEmpty else { return }
            self.isFadingOut = true
            for (_, player) in self.players {
                player.setVolume(0, fadeDuration: Self.timerFadeOut)
            }
            try? await Task.sleep(nanoseconds: UInt64(Self.timerFadeOut * 1_000_000_000))
            guard !Task.isCancelled else { return }
            for (_, player) in self.players { player.stop() }
            self.players.removeAll()
            self.activeIDs.removeAll()
            self.order.removeAll()
            self.endDate = nil
            self.remaining = nil
            self.isFadingOut = false
            self.deactivateSession()
            self.updateNowPlaying()
        }
    }

    // MARK: - 音量

    private func applyVolume() {
        for id in activeIDs {
            let sound = SoundCatalog.sound(id)
            players[id]?.setVolume(Float(volume * level(for: id)) * sound.gain, fadeDuration: 0.2)
        }
    }

    /// 音ごとの大きさ。
    func level(for id: SoundID) -> Double {
        levels[id.rawValue] ?? 1.0
    }

    func setLevel(_ value: Double, for id: SoundID) {
        let clamped = min(1.0, max(0.15, value))
        levels[id.rawValue] = clamped
        defaults.set(levels, forKey: Self.levelsKey)
        let sound = SoundCatalog.sound(id)
        players[id]?.setVolume(Float(volume * clamped) * sound.gain, fadeDuration: 0.12)
    }

    // MARK: - オーディオセッション

    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
    }

    private func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    static func soundURL(for sound: NenneSound) -> URL? {
        // ループ精度が要る音は .wav、それ以外は .m4a。
        // 念のため、どちらの形式で入っていても鳴るようにしておく。
        for ext in [sound.id.fileExtension, "wav", "m4a"] {
            if let url = Bundle.main.url(forResource: sound.id.fileName, withExtension: ext, subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: sound.id.fileName, withExtension: ext) {
                return url
            }
        }
        return nil
    }

    // MARK: - 割り込み（電話・イヤホン抜き）

    private func observeAudioSession() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        observers.append(
            center.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: session,
                queue: .main
            ) { [weak self] note in
                let info = note.userInfo
                Task { @MainActor in
                    self?.handleInterruption(info)
                }
            }
        )

        observers.append(
            center.addObserver(
                forName: AVAudioSession.routeChangeNotification,
                object: session,
                queue: .main
            ) { [weak self] note in
                guard
                    let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                    let reason = AVAudioSession.RouteChangeReason(rawValue: raw)
                else { return }
                Task { @MainActor in
                    // イヤホン・Bluetooth が抜けたら、いきなり大音量にならないよう止める。
                    if reason == .oldDeviceUnavailable {
                        self?.stopAll()
                    }
                }
            }
        )
    }

    private func handleInterruption(_ info: [AnyHashable: Any]?) {
        guard
            let raw = info?[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: raw)
        else { return }

        switch type {
        case .began:
            for (_, player) in players { player.pause() }
        case .ended:
            let rawOptions = info?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: rawOptions)
            if options.contains(.shouldResume) {
                try? activateSession()
                for (_, player) in players { player.play() }
            }
        @unknown default:
            break
        }
    }

    // MARK: - ロック画面

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.stopCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                try? self.activateSession()
                self.add(SoundCatalog.defaultID)
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in
                self?.stopAll()
            }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in
                self?.stopAll()
            }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard !activeIDs.isEmpty else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        let language = AppLanguage.current
        let names = SoundCatalog.all
            .filter { activeIDs.contains($0.id) }
            .map { $0.label(for: language) }
            .joined(separator: L10n.text("・", ", ", language: language))
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: names,
            MPMediaItemPropertyArtist: L10n.text("ねんねの音", "Nenne", language: language),
            MPNowPlayingInfoPropertyPlaybackRate: isFadingOut ? 0.0 : 1.0,
            MPNowPlayingInfoPropertyIsLiveStream: true,
        ]
    }
}
