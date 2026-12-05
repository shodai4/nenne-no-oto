import Foundation
import UIKit
import GoogleMobileAds

/// きょういっぱい、ひらくためのリワード広告。
/// 全画面広告はこのユーザーが自分で選んだときだけ出す（勝手には出さない）。
///
/// 読み込みに失敗しても「よみこみちゅう」のまま固まらないよう、
/// 少しずつ間隔をあけて自動で読み直し、だめなときは画面側で
/// 「いまは みられません」と出して、もう一度押せるようにしている。
final class RewardedAdManager: NSObject, ObservableObject, GADFullScreenContentDelegate {
    /// ねんねの音_リワード_1時間（AdMob上のユニット名。いまは「きょういっぱい」をひらく）
    static let adUnitID = "ca-app-pub-5739782559889389/5855277422"

    enum Status: Equatable {
        /// まだ読み込みを始めていない。
        case idle
        /// 読み込み中。
        case loading
        /// 押せばすぐ出せる。
        case ready
        /// 何度か試して取れなかった。少し待ってから、また読み直す。
        case unavailable
    }

    @Published private(set) var status: Status = .idle

    var isReady: Bool { status == .ready }
    var isLoading: Bool { status == .loading }

    private var ad: GADRewardedAd?
    private var onReward: (() -> Void)?
    private var onDismiss: (() -> Void)?

    private var retryWork: DispatchWorkItem?
    private var retryIndex = 0
    /// SDK の準備待ちを数えた回数（待ちすぎたら普通の再試行に切り替える）。
    private var initWaits = 0

    /// 失敗したときの読み直し間隔（秒）。だんだん延ばす。
    private let retryDelays: [TimeInterval] = [4, 12, 30, 60, 120]

    /// 先に読み込んでおく。押した瞬間に始められるように。
    /// - Parameter force: 失敗後にユーザーが押し直したときは、待ち時間を飛ばしてすぐ試す。
    func preload(force: Bool = false) {
        if force {
            retryWork?.cancel()
            retryWork = nil
            retryIndex = 0
            if status == .unavailable { status = .idle }
        }
        guard ad == nil, status != .loading, retryWork == nil else { return }
        load()
    }

    /// 見せる。見終わって報酬の条件を満たしたときだけ onReward を呼ぶ。
    func present(onReward: @escaping () -> Void, onDismiss: (() -> Void)? = nil) {
        guard let ad else {
            // まだ取れていない。取り直しを始めて、画面には「みられません」を出させる。
            preload(force: true)
            onDismiss?()
            return
        }
        guard let root = Self.rootViewController else {
            onDismiss?()
            return
        }
        self.onReward = onReward
        self.onDismiss = onDismiss
        self.ad = nil
        status = .idle
        ad.present(fromRootViewController: root) { [weak self] in
            self?.onReward?()
            self?.onReward = nil
        }
    }

    // MARK: - 読み込み

    private func load() {
        retryWork?.cancel()
        retryWork = nil
        guard ad == nil else { return }

        // 起動直後はまだ SDK の準備が終わっていないことがある。
        // そのまま読みにいくと必ず失敗するので、終わるまで少し待つ。
        if GADMobileAds.sharedInstance().initializationStatus == nil, initWaits < 25 {
            initWaits += 1
            status = .loading
            scheduleRetry(after: 0.4, advance: false)
            return
        }
        initWaits = 0

        status = .loading
        GADRewardedAd.load(withAdUnitID: Self.adUnitID, request: GADRequest()) { [weak self] ad, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    print("RewardedAd load failed: \(error.localizedDescription)")
                    self.ad = nil
                    self.status = .unavailable
                    self.scheduleRetry(after: self.currentDelay(), advance: true)
                    return
                }
                guard let ad else {
                    self.status = .unavailable
                    self.scheduleRetry(after: self.currentDelay(), advance: true)
                    return
                }
                ad.fullScreenContentDelegate = self
                self.ad = ad
                self.status = .ready
                self.retryIndex = 0
            }
        }
    }

    private func currentDelay() -> TimeInterval {
        retryDelays[min(retryIndex, retryDelays.count - 1)]
    }

    private func scheduleRetry(after seconds: TimeInterval, advance: Bool) {
        retryWork?.cancel()
        if advance { retryIndex += 1 }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.retryWork = nil
            self.load()
        }
        retryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    // MARK: - GADFullScreenContentDelegate

    func adWillDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        onDismiss?()
        onDismiss = nil
    }

    func adDidDismissFullScreenContent(_ ad: GADFullScreenPresentingAd) {
        preload()
    }

    func ad(_ ad: GADFullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("RewardedAd present failed: \(error.localizedDescription)")
        onDismiss?()
        onDismiss = nil
        preload()
    }

    private static var rootViewController: UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
    }
}
