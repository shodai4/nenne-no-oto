import Foundation

/// 評価のお願いを出すかどうか。決めるのは端末の中だけ。
/// 出すのは「3回目の再生のおわり」か「2日目の起動」のどちらか早いほう。
/// 同じ版では1回だけ。出しすぎないための線引きをここに集めて、自己テストで確かめる。
struct ReviewGate {
    /// 出すまでの、きちんと鳴らした回数。
    static let playsBeforeAsking = 3
    /// 1回と数えるのに必要な再生の長さ（秒）。開いてすぐ止めただけは数えない。
    static let minPlaySeconds: TimeInterval = 60

    /// いまの版（CFBundleShortVersionString）。
    var version: String
    /// もう聞いた版。まだなら nil。
    var askedVersion: String?
    /// きちんと鳴らした回数。
    var plays: Int
    /// 初めて開いた日。まだなら nil。
    var firstDay: Date?
    /// いまの時刻。
    var now: Date
    /// 日の境目を決める暦。
    var calendar: Calendar

    /// そろそろ聞いてよいか。版ごとに1回だけ。
    var shouldAsk: Bool {
        if askedVersion == version { return false }
        if plays >= Self.playsBeforeAsking { return true }
        guard let firstDay else { return false }
        return !calendar.isDate(firstDay, inSameDayAs: now)
    }

    /// その長さの再生を、1回と数えるか。
    static func countsAsPlay(seconds: TimeInterval) -> Bool {
        seconds >= minPlaySeconds
    }

    /// 星を書くページ。押したときだけ開く（勝手に出さない）。
    static func writeReviewURL(appStoreID: String) -> URL? {
        URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")
    }
}
