import Foundation

/// 「ひらく」シートと、ヘッダー右上に出す状態。
/// 買い切り済み・きょういっぱい・まだ、の3つだけ。
/// 見せかたの分岐をここに集めて、自己テストで確かめる。
enum UnlockPresentation: Equatable {
    /// 買い切りで、すべてひらいている。
    case purchased
    /// 広告を見て、きょういっぱいひらいている。
    case trialActive
    /// まだひらいていない。
    case locked

    static func resolve(isPro: Bool, trialActive: Bool) -> UnlockPresentation {
        if isPro { return .purchased }
        return trialActive ? .trialActive : .locked
    }

    /// ヘッダー右上の、ひと目で分かる短いことば。
    /// きょういっぱいのときは、これまでどおり `TrialStore.label` を出すので nil。
    func badge(_ language: AppLanguage = .current) -> String? {
        switch self {
        case .purchased: return L10n.text("こうにゅうずみ", "Purchased", language: language)
        case .trialActive, .locked: return nil
        }
    }

    /// シートの見出し。まだのときは、これまでどおりボタンだけ。
    func title(_ language: AppLanguage = .current) -> String? {
        switch self {
        case .purchased: return L10n.text("すべて かいほうずみ", "All unlocked", language: language)
        case .trialActive: return L10n.text("きょういっぱい かいほうずみ", "Unlocked for today", language: language)
        case .locked: return nil
        }
    }

    /// 見出しの下の、ひとこと。
    func detail(_ language: AppLanguage = .current) -> String? {
        switch self {
        case .purchased: return L10n.text("すべての おと・かさねが つかえます", "All sounds and mixing included", language: language)
        case .trialActive: return L10n.text("0:00まで すべて つかえます", "Everything works until midnight", language: language)
        case .locked: return nil
        }
    }

    /// 広告を見るボタンは、まだのときだけ。ひらいているときは重ねて出さない。
    var showsAdButton: Bool { self == .locked }

    /// 買い切りのボタンは、買っていないときだけ。
    var showsBuyButton: Bool { self != .purchased }

    /// 「もどす」は、買っていないときだけ。
    var showsRestoreButton: Bool { self != .purchased }
}
