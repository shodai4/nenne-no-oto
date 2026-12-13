import StoreKit
import SwiftUI
import UIKit

/// 評価のお願い。ためた回数と日付は端末の中だけに残す（サーバーは使わない）。
/// 出すタイミングは ReviewGate が決め、ここは覚えることと、実際に出すことだけを持つ。
@MainActor
final class ReviewPrompt: ObservableObject {
    static let appStoreID = "6842859186"

    private static let playsKey = "nenne.reviewPlays"
    private static let firstDayKey = "nenne.reviewFirstDay"
    private static let askedKey = "nenne.reviewAskedVersion"

    private let defaults: UserDefaults
    private let calendar: Calendar
    /// いま鳴りはじめた時刻。鳴っていなければ nil。
    private var playStartedAt: Date?
    /// 呼び出し側が「いまは出さないでほしい」と言っているあいだは聞かない（シートが重なるとき）。
    var isSuppressed = false

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var gate: ReviewGate {
        ReviewGate(
            version: version,
            askedVersion: defaults.string(forKey: Self.askedKey),
            plays: defaults.integer(forKey: Self.playsKey),
            firstDay: defaults.object(forKey: Self.firstDayKey) as? Date,
            now: Date(),
            calendar: calendar
        )
    }

    /// 起動したとき。初めての日は覚えるだけ。
    func noteLaunch() {
        if defaults.object(forKey: Self.firstDayKey) == nil {
            defaults.set(Date(), forKey: Self.firstDayKey)
            return
        }
        askIfReady()
    }

    /// 音が鳴りはじめたとき。
    func notePlayStarted(now: Date = Date()) {
        playStartedAt = now
    }

    /// 音が止まったとき（すべて止まりきったところ）。
    func notePlaybackEnded(now: Date = Date()) {
        guard let started = playStartedAt else { return }
        playStartedAt = nil
        guard ReviewGate.countsAsPlay(seconds: now.timeIntervalSince(started)) else { return }
        defaults.set(defaults.integer(forKey: Self.playsKey) + 1, forKey: Self.playsKey)
        askIfReady()
    }

    /// 条件がそろっていれば、星のお願いを出す。版ごとに1回だけ。
    private func askIfReady() {
        guard !isSuppressed, gate.shouldAsk else { return }
        // 出せない場面（画面が前面にない）では、聞いたことにしないで次に回す。
        guard let scene = Self.activeWindowScene else { return }
        defaults.set(version, forKey: Self.askedKey)
        SKStoreReviewController.requestReview(in: scene)
    }

    private static var activeWindowScene: UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
    }
}
