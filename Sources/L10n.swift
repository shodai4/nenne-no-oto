import Foundation

/// 画面のことばに使う言語。日本語の端末だけ日本語、それ以外は英語で出す。
enum AppLanguage: String, CaseIterable, Equatable {
    case ja
    case en

    /// 端末の優先言語の先頭から決める。
    /// 日本語（ja / ja-JP / ja_JP など）なら日本語、それ以外は英語。
    /// 優先言語が取れないときは、開発地域に合わせて日本語にする。
    static func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard let first = preferredLanguages.first, !first.isEmpty else { return .ja }
        let normalized = first.lowercased()
        if normalized == "ja" || normalized.hasPrefix("ja-") || normalized.hasPrefix("ja_") {
            return .ja
        }
        return .en
    }

    /// 起動中に使う言語。端末の言語を変えると iOS がアプリを終了させるので、一度決めれば足りる。
    static let current: AppLanguage = resolve()
}

/// 日本語と英語の対になる短いことばの表。
/// 日本語の文面は 1.1.0 までと一字も変えない（日本語環境の見た目を壊さない）。
enum L10n {
    static func text(_ ja: String, _ en: String, language: AppLanguage = .current) -> String {
        language == .ja ? ja : en
    }
}
