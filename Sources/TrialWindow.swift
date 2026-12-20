import Foundation

/// リワード広告でひらく「きょういっぱい」の期限。
///
/// 期限は「見た日の 23:59:59」ではなく、**翌日の 0:00:00**。
/// 0:00:00 になった瞬間に閉じるので、日付が変わればまたロックにもどる。
/// 時計（Date）から切りはなしてあるので、自己テストで境界を確かめられる。
enum TrialWindow {
    /// その日の終わり＝翌日の 0:00:00。
    /// 夏時間のある地域でも1日ずれないよう、24時間を足すのではなく暦で翌日を出す。
    static func endOfDay(for date: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: date)
        if let next = calendar.date(byAdding: .day, value: 1, to: start) {
            return next
        }
        return start.addingTimeInterval(24 * 60 * 60)
    }

    /// まだひらいているか。期限ちょうど（0:00:00）は、もう閉じている。
    static func isActive(expiry: Date?, now: Date) -> Bool {
        guard let expiry else { return false }
        return expiry > now
    }

    /// ヘッダーに出す、短いことば。ひらいていなければ nil。
    static func label(expiry: Date?, now: Date, language: AppLanguage = .current) -> String? {
        isActive(expiry: expiry, now: now)
            ? L10n.text("きょういっぱい", "All day", language: language)
            : nil
    }
}
