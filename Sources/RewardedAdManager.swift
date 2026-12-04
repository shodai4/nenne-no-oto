import Foundation
import UIKit
import GoogleMobileAds

/// 1時間おためしのためのリワード広告。
/// 全画面広告はこのユーザーが自分で選んだときだけ出す（勝手には出さない）。
final class RewardedAdManager: NSObject, ObservableObject, GADFullScreenContentDelegate {
    /// ねんねの音_リワード_1時間
    static let adUnitID = "ca-app-pub-5739782559889389/5855277422"

    @Published private(set) var isReady = false
    @Published private(set) var isLoading = false

    private var ad: GADRewardedAd?
    private var onReward: (() -> Void)?
    private var onDismiss: (() -> Void)?

    /// 先に読み込んでおく。押した瞬間に始められるように。
    func preload() {
        guard ad == nil, !isLoading else { return }
        isLoading = true
        GADRewardedAd.load(withAdUnitID: Self.adUnitID, request: GADRequest()) { [weak self] ad, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                if let error {
                    print("RewardedAd load failed: \(error.localizedDescription)")
                    self.isReady = false
                    return
                }
                ad?.fullScreenContentDelegate = self
                self.ad = ad
                self.isReady = ad != nil
            }
        }
    }

    /// 見せる。見終わって報酬の条件を満たしたときだけ onReward を呼ぶ。
    func present(onReward: @escaping () -> Void, onDismiss: (() -> Void)? = nil) {
        guard let ad else {
            preload()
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
        isReady = false
        ad.present(fromRootViewController: root) { [weak self] in
            self?.onReward?()
            self?.onReward = nil
        }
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
