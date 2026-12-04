import SwiftUI
import UIKit
import GoogleMobileAds

/// 画面の一番下に置く AdMob バナー。高さは 50pt 固定で、縦に伸びないようにする。
/// 広告が来るまでは地の色のまま（灰色の箱を出さない）。
struct BannerAdView: UIViewRepresentable {
    /// 下に足す高さ。必ず有限値にする。
    static let height: CGFloat = 50
    /// ねんねの音_バナー_下部
    static let adUnitID = "ca-app-pub-5739782559889389/5771728976"

    func makeUIView(context: Context) -> GADBannerView {
        let banner = GADBannerView(adSize: GADAdSizeBanner)
        banner.adUnitID = Self.adUnitID
        banner.rootViewController = Self.rootViewController
        banner.backgroundColor = UIColor(Night.canvasDeep)
        banner.alpha = 0
        banner.delegate = context.coordinator
        banner.load(GADRequest())
        return banner
    }

    func updateUIView(_ uiView: GADBannerView, context: Context) {
        if uiView.rootViewController == nil {
            uiView.rootViewController = Self.rootViewController
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, GADBannerViewDelegate {
        func bannerViewDidReceiveAd(_ bannerView: GADBannerView) {
            UIView.animate(withDuration: 0.3) {
                bannerView.alpha = 1
            }
        }

        func bannerView(_ bannerView: GADBannerView, didFailToReceiveAdWithError error: Error) {
            // 出せないときは、何も置かない（灰色の箱を残さない）。
            bannerView.alpha = 0
        }
    }

    /// バナーを出す元の画面。SwiftUI のウィンドウの根から引く。
    private static var rootViewController: UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
    }
}
