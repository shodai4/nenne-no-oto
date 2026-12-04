import SwiftUI
import GoogleMobileAds

@main
struct NenneNoOtoApp: App {
    @StateObject private var engine = SoundEngine()
    @StateObject private var pro = ProStore()
    @StateObject private var trial = TrialStore()
    @StateObject private var rewarded = RewardedAdManager()

    init() {
        // Info.plist の UIAppFonts に加えて、起動時にも明示的に登録する。
        BundledFont.registerBundledFonts()
        // AdMob の初期化（アプリIDは Info.plist の GADApplicationIdentifier）。
        GADMobileAds.sharedInstance().start { _ in }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .environmentObject(pro)
                .environmentObject(trial)
                .environmentObject(rewarded)
                // 夜の寝室でまぶしくないよう、端末がライトモードでも濃紺のまま。
                .preferredColorScheme(.dark)
                .task {
                    await pro.start()
                }
        }
    }
}
