import Foundation

/// リワード広告でひらく「1時間おためし」。
/// 期限は端末の中だけに持つ（UserDefaults）。サーバーは使わない。
@MainActor
final class TrialStore: ObservableObject {
    @Published private(set) var expiry: Date?
    /// 残り時間の表示を進めるための、いまの時刻。
    @Published private(set) var now: Date = Date()

    static let duration: TimeInterval = 60 * 60
    private static let key = "nenne.trialExpiry"
    private let defaults: UserDefaults
    private var ticker: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let saved = defaults.object(forKey: Self.key) as? Date, saved > Date() {
            expiry = saved
        } else {
            expiry = nil
            defaults.removeObject(forKey: Self.key)
        }
        startTickerIfNeeded()
    }

    var isActive: Bool {
        guard let expiry else { return false }
        return expiry > now
    }

    /// 残り分数（切り上げ）。おためし中でなければ nil。
    var remainingMinutes: Int? {
        guard let expiry, expiry > now else { return nil }
        return max(1, Int((expiry.timeIntervalSince(now) / 60).rounded(.up)))
    }

    func start() {
        let until = Date().addingTimeInterval(Self.duration)
        expiry = until
        now = Date()
        defaults.set(until, forKey: Self.key)
        startTickerIfNeeded()
        objectWillChange.send()
    }

    private func startTickerIfNeeded() {
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20 * 1_000_000_000)
                guard let self else { return }
                self.now = Date()
                if let expiry = self.expiry, expiry <= self.now {
                    // 期限が来たら、端末に残さない。
                    self.expiry = nil
                    self.defaults.removeObject(forKey: Self.key)
                }
            }
        }
    }
}
