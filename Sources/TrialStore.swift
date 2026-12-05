import Foundation

/// リワード広告でひらく「きょういっぱい」。
/// 期限は端末の中だけに持つ（UserDefaults）。サーバーは使わない。
@MainActor
final class TrialStore: ObservableObject {
    @Published private(set) var expiry: Date?
    /// 期限の表示を進めるための、いまの時刻。
    @Published private(set) var now: Date = Date()

    private static let key = "nenne.trialExpiry"
    private let defaults: UserDefaults
    private let calendar: Calendar
    private var ticker: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        let current = Date()
        if let saved = defaults.object(forKey: Self.key) as? Date,
           TrialWindow.isActive(expiry: saved, now: current) {
            expiry = saved
        } else {
            expiry = nil
            defaults.removeObject(forKey: Self.key)
        }
        startTickerIfNeeded()
    }

    var isActive: Bool {
        TrialWindow.isActive(expiry: expiry, now: now)
    }

    /// ヘッダーに出す「きょういっぱい」。ひらいていなければ nil。
    var label: String? {
        TrialWindow.label(expiry: expiry, now: now)
    }

    /// 広告を見たときに呼ぶ。期限は「きょうの終わり（翌 0:00）」。
    func start(now current: Date = Date()) {
        let until = TrialWindow.endOfDay(for: current, calendar: calendar)
        expiry = until
        now = current
        defaults.set(until, forKey: Self.key)
        startTickerIfNeeded()
        objectWillChange.send()
    }

    /// 0:00 になったら閉じる。20秒ごとに進めつつ、期限が近ければそこまでで起きる。
    private func startTickerIfNeeded() {
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let current = Date()
                self.now = current
                if let expiry = self.expiry, !TrialWindow.isActive(expiry: expiry, now: current) {
                    // 期限が来たら、端末に残さない。
                    self.expiry = nil
                    self.defaults.removeObject(forKey: Self.key)
                    self.ticker = nil
                    return
                }
                let untilExpiry = self.expiry.map { $0.timeIntervalSince(current) } ?? 20
                let wait = min(20.0, max(0.2, untilExpiry))
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
        }
    }
}
