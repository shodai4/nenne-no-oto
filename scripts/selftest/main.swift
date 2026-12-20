// 音のカタログと再生モードの自己テスト。CI で swiftc から直接動かす（Xcode は使わない）。
import Foundation

var failures: [String] = []

func check(_ condition: Bool, _ message: String) {
    if !condition { failures.append(message) }
}

/// 日本語（かな・カナ・漢字）が含まれるか。英語の文面に日本語が混ざっていないかを見る。
func containsJapanese(_ text: String) -> Bool {
    text.unicodeScalars.contains { scalar in
        (0x3040...0x30FF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
            || (0xFF66...0xFF9F).contains(scalar.value)
    }
}

// MARK: - カタログ

let all = SoundCatalog.all
check(all.count == 28, "音が28個ではない: \(all.count)")
check(Set(all.map(\.id)).count == all.count, "同じ音が重複している")
check(SoundCatalog.freeIDs.count == 10, "無料の音が10個ではない: \(SoundCatalog.freeIDs.count)")
check(all.filter(\.isFree).count == 10, "isFree の数が10個ではない")
check(all.filter { !$0.isFree }.count == 18, "Proの音が18個ではない")
// 無料は一覧の上から10個。
check(all.prefix(10).allSatisfy(\.isFree), "上の10個が無料になっていない")
check(all.dropFirst(10).allSatisfy { !$0.isFree }, "11番目以降が無料のままになっている")
check(SoundCatalog.freeIDs == Set(all.prefix(10).map(\.id)), "freeIDs と上の10個が一致しない")
check(SoundID.allCases.count == 28, "SoundID が28個ではない: \(SoundID.allCases.count)")
check(Set(all.map(\.id)) == Set(SoundID.allCases), "SoundCatalog と SoundID が一致しない")

for sound in all {
    check(sound.label.count <= 6, "名前が6文字を超えている: \(sound.label)")
    check(!sound.label.isEmpty, "名前が空: \(sound.id.rawValue)")
    check(!sound.labelEN.isEmpty, "英語の名前が空: \(sound.id.rawValue)")
    check(sound.labelEN.count <= 12, "英語の名前が長すぎる: \(sound.labelEN)")
    check(!containsJapanese(sound.labelEN), "英語の名前になまの日本語が残っている: \(sound.labelEN)")
    check(sound.label(for: .ja) == sound.label, "日本語のタイル名がずれている: \(sound.id.rawValue)")
    check(sound.label(for: .en) == sound.labelEN, "英語のタイル名がずれている: \(sound.id.rawValue)")
    check(sound.gain > 0.3 && sound.gain < 3.0, "音量の微調整が範囲外: \(sound.label) \(sound.gain)")
    let isFree = SoundCatalog.freeIDs.contains(sound.id)
    check(isFree == sound.isFree, "無料/Pro の指定がずれている: \(sound.label)")
    check(SoundCatalog.isUnlocked(sound.id, isPro: true), "Proでひらけない: \(sound.label)")
    check(SoundCatalog.isUnlocked(sound.id, isPro: false) == isFree, "無料の判定がずれている: \(sound.label)")
}

check(SoundCatalog.proVoices == 3, "重ねられる数が3ではない")
check(SoundCatalog.freeVoices == 1, "無料で重ねられる数が1ではない")
check(SoundCatalog.isUnlocked(SoundCatalog.defaultID, isPro: false), "最初の音が無料ではない")

// MARK: - 1音モード／かさねる（MixPolicy）

// 既定は1音。別のタイルを押したら、いま鳴っている音は止まって入れかわる。
check(MixPolicy.decide(tapped: .rain, active: [], mix: false, entitled: true) == .start(.rain),
      "1音モード：何も鳴っていないときに鳴らない")
check(MixPolicy.decide(tapped: .waves, active: [.rain], mix: false, entitled: true) == .replace([.rain], .waves),
      "1音モード：鳴っている音と入れかわらない（Pro）")
// 無料でも、かさねるはひらかない（1音モードのまま）。
check(MixPolicy.decide(tapped: .waves, active: [.rain], mix: false, entitled: false) == .replace([.rain], .waves),
      "1音モード：無料どうしで入れかわらない")
check(MixPolicy.decide(tapped: .tapWater, active: [.rain], mix: false, entitled: false) == .replace([.rain], .tapWater),
      "1音モード：無料の音どうしで入れかわらない")
check(MixPolicy.decide(tapped: .fan, active: [.rain], mix: false, entitled: false) == .locked,
      "1音モード：ひらいていない音が鳴ってしまう")
check(MixPolicy.decide(tapped: .rain, active: [.rain], mix: false, entitled: true) == .stop(.rain),
      "同じタイルをもう一度押しても止まらない（1音モード）")

// かさねるがオンのときだけ、3音まで重なる。
check(MixPolicy.decide(tapped: .waves, active: [.rain], mix: true, entitled: true) == .start(.waves),
      "かさねる：2音目が鳴らない")
check(MixPolicy.decide(tapped: .fan, active: [.rain, .waves], mix: true, entitled: true) == .start(.fan),
      "かさねる：3音目が鳴らない")
check(MixPolicy.decide(tapped: .fan, active: [.rain, .waves, .bonfire], mix: true, entitled: true) == .full,
      "かさねる：4音目が鳴ってしまう")
check(MixPolicy.decide(tapped: .rain, active: [.rain, .waves], mix: true, entitled: true) == .stop(.rain),
      "かさねる：同じタイルをもう一度押しても止まらない")
check(MixPolicy.decide(tapped: .fan, active: [.rain], mix: true, entitled: false) == .locked,
      "かさねる：ひらいていない音が鳴ってしまう")
check(MixPolicy.decide(tapped: .whiteNoise, active: [.rain], mix: true, entitled: false) == .start(.whiteNoise),
      "かさねる：無料でひらいている音が鳴らない")

// 1音モードでは、3音鳴っていても押した1音に入れかわる（全部引く）。
check(MixPolicy.decide(tapped: .waves, active: [.rain, .fan, .bonfire], mix: false, entitled: true)
        == .replace([.rain, .fan, .bonfire], .waves),
      "1音モード：重なったままの音が残る")

// MARK: - 同梱する音源ファイル

// ループの精度が要る音は WAV（PCM）、それ以外は m4a。名前と形式が SoundID とそろっているか。
check(SoundCatalog.loopCriticalIDs.count == 6, "WAV にする音が6個ではない: \(SoundCatalog.loopCriticalIDs.count)")
let soundsDirectory = URL(fileURLWithPath: "Resources/Sounds")
let files = (try? FileManager.default.contentsOfDirectory(atPath: soundsDirectory.path)) ?? []
let wavs = Set(files.filter { $0.hasSuffix(".wav") }.map { String($0.dropLast(4)) })
let m4as = Set(files.filter { $0.hasSuffix(".m4a") }.map { String($0.dropLast(4)) })
check(wavs.count == 6, "wav が6個ではない: \(wavs.count)")
check(m4as.count == 22, "m4a が22個ではない: \(m4as.count)")
check(wavs.isDisjoint(with: m4as), "同じ音が wav と m4a の両方にある")
for sound in all {
    let isLoopCritical = SoundCatalog.isLoopCritical(sound.id)
    check(sound.id.fileExtension == (isLoopCritical ? "wav" : "m4a"),
          "拡張子が違う: \(sound.id.rawValue) \(sound.id.fileExtension)")
    if isLoopCritical {
        check(wavs.contains(sound.id.fileName), "音源がない: \(sound.id.fileName).wav")
    } else {
        check(m4as.contains(sound.id.fileName), "音源がない: \(sound.id.fileName).m4a")
    }
}
check(wavs.union(m4as).count == 28, "音源が28個ではない: \(wavs.union(m4as).count)")

// MARK: - きょういっぱい（リワード広告の期限）

// 日本時間の暦で、日付の境目（0:00）を確かめる。
var tokyo = Calendar(identifier: .gregorian)
tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!

func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int) -> Date {
    tokyo.date(from: DateComponents(year: y, month: mo, day: d,
                                    hour: h, minute: mi, second: s))!
}

let day = date(2026, 12, 5, 0, 0, 0)
let endOfDec5 = TrialWindow.endOfDay(for: day, calendar: tokyo)
check(endOfDec5 == date(2026, 12, 6, 0, 0, 0),
      "期限が翌日の0:00になっていない: \(endOfDec5)")

// 同じ日のうちは、いつ見ても「その日の終わり」が期限になる（残り時間が減らない）。
for hour in [0, 9, 12, 23] {
    let seen = date(2026, 12, 5, hour, 30, 0)
    check(TrialWindow.endOfDay(for: seen, calendar: tokyo) == endOfDec5,
          "同じ日なのに期限がちがう: \(hour)時")
}

// 見た直後から 23:59:59 までは、ひらいている。
check(TrialWindow.isActive(expiry: endOfDec5, now: date(2026, 12, 5, 0, 0, 0)),
      "見た直後に閉じている")
check(TrialWindow.isActive(expiry: endOfDec5, now: date(2026, 12, 5, 23, 59, 59)),
      "23:59:59 で閉じている")
// 0:00:00 になったら、閉じる。
check(!TrialWindow.isActive(expiry: endOfDec5, now: date(2026, 12, 6, 0, 0, 0)),
      "0:00:00 でもまだひらいている")
check(!TrialWindow.isActive(expiry: endOfDec5, now: date(2026, 12, 6, 0, 0, 1)),
      "日付が変わったのに閉じていない")
// 期限がなければ、いつでも閉じている。
check(!TrialWindow.isActive(expiry: nil, now: date(2026, 12, 5, 12, 0, 0)),
      "期限がないのにひらいている")

// 23:59 に見ると、残りは1分だけ（それでも同じ日の終わりが期限）。
let late = date(2026, 12, 5, 23, 59, 0)
let lateExpiry = TrialWindow.endOfDay(for: late, calendar: tokyo)
check(lateExpiry == endOfDec5, "23:59に見たときの期限が翌日0:00ではない")
check(TrialWindow.isActive(expiry: lateExpiry, now: late), "23:59に見た直後に閉じている")
check(!TrialWindow.isActive(expiry: lateExpiry, now: date(2026, 12, 6, 0, 0, 0)),
      "23:59に見たあと、0:00で閉じていない")

// ヘッダーのことば。ひらいているときだけ出る。
check(TrialWindow.label(expiry: endOfDec5, now: date(2026, 12, 5, 20, 0, 0), language: .ja) == "きょういっぱい",
      "ヘッダーの表示がちがう")
check(TrialWindow.label(expiry: endOfDec5, now: date(2026, 12, 5, 20, 0, 0), language: .en) == "All day",
      "英語のヘッダーの表示がちがう")
check(TrialWindow.label(expiry: endOfDec5, now: date(2026, 12, 6, 0, 0, 0)) == nil,
      "日付が変わってもヘッダーに出ている")
check(TrialWindow.label(expiry: endOfDec5, now: date(2026, 12, 6, 0, 0, 0), language: .en) == nil,
      "英語でも日付が変わったらヘッダーに出ていない")

// MARK: - ひらくシートの見せかた（買い切り済み／きょういっぱい／まだ）

let bought = UnlockPresentation.resolve(isPro: true, trialActive: false)
let trialState = UnlockPresentation.resolve(isPro: false, trialActive: true)
let lockedState = UnlockPresentation.resolve(isPro: false, trialActive: false)

check(bought == .purchased, "買い切り済みが「まだ」になっている")
check(trialState == .trialActive, "きょういっぱいが「まだ」になっている")
check(lockedState == .locked, "まだの判定がちがう")
// 買ったあとに広告を見ても、買い切り済みが勝つ。
check(UnlockPresentation.resolve(isPro: true, trialActive: true) == .purchased,
      "買い切り済みなのに、きょういっぱいの表示になっている")

// ヘッダー右上。
check(bought.badge(.ja) == "こうにゅうずみ", "購入済みのバッジがちがう")
check(bought.badge(.en) == "Purchased", "英語の購入済みバッジがちがう")
check(trialState.badge() == nil && lockedState.badge() == nil, "購入していないのにバッジが出る")

// シートの見出しとボタン。
check(bought.title(.ja) == "すべて かいほうずみ", "購入済みの見出しがちがう")
check(trialState.title(.ja) == "きょういっぱい かいほうずみ", "きょういっぱいの見出しがちがう")
check(lockedState.title() == nil, "まだなのに見出しが出る")
check(bought.title(.en) == "All unlocked", "英語の購入済みの見出しがちがう")
check(trialState.title(.en) == "Unlocked for today", "英語のきょういっぱいの見出しがちがう")
check(lockedState.title(.en) == nil, "英語でも、まだのときに見出しが出る")
check(!bought.showsAdButton && !bought.showsBuyButton && !bought.showsRestoreButton,
      "購入済みなのに、広告・買い切り・もどすが出る")
check(!trialState.showsAdButton, "きょういっぱいなのに、広告ボタンが重なって出る")
check(trialState.showsBuyButton && trialState.showsRestoreButton,
      "きょういっぱいのとき、買い切り・もどすが出ない")
check(lockedState.showsAdButton && lockedState.showsBuyButton && lockedState.showsRestoreButton,
      "まだのとき、広告・買い切り・もどすが出ない")

// シートの文字は、1行に収まる長さにしておく（日本語は18字、英語は40字）。
for language in AppLanguage.allCases {
    let limit = language == .ja ? 18 : 40
    let sheetTexts = [bought.title(language), bought.detail(language),
                      trialState.title(language), trialState.detail(language)].compactMap { $0 }
    check(sheetTexts.count == 4, "\(language.rawValue) のシートの文字が足りない")
    for text in sheetTexts {
        check(text.count <= limit, "\(language.rawValue) のシートの文字が長い: \(text)")
        if language == .en {
            check(!containsJapanese(text), "英語のシートに日本語が残っている: \(text)")
        }
    }
}

// MARK: - 評価のお願い（ReviewGate）

// 1回と数えるのは、1分以上鳴っていたときだけ。
check(!ReviewGate.countsAsPlay(seconds: 0), "開いてすぐ止めたのを1回と数えている")
check(!ReviewGate.countsAsPlay(seconds: 59.9), "59.9秒を1回と数えている")
check(ReviewGate.countsAsPlay(seconds: 60), "60秒を1回と数えていない")
check(ReviewGate.countsAsPlay(seconds: 60 * 30), "30分を1回と数えていない")

let firstDay = date(2026, 12, 10, 22, 0, 0)
let nextDay = date(2026, 12, 11, 9, 0, 0)

func gate(version: String = "1.1.0", asked: String? = nil, plays: Int = 0,
          first: Date? = firstDay, now: Date = firstDay) -> ReviewGate {
    ReviewGate(version: version, askedVersion: asked, plays: plays,
               firstDay: first, now: now, calendar: tokyo)
}

// 初めての日は、まだ聞かない（覚えるだけ）。
check(!gate().shouldAsk, "初めて開いた日に聞いている")
// 2日目からは聞いてよい（再生が0回でも）。
check(gate(now: nextDay).shouldAsk, "2日目に聞いていない")
// 同じ日なら、再生が2回ではまだ早い。3回で聞く。
check(!gate(plays: 2).shouldAsk, "同じ日の再生2回で聞いている")
check(gate(plays: 3).shouldAsk, "同じ日でも、再生3回で聞いていない")
// 同じ版では1回だけ。
check(!gate(asked: "1.1.0", plays: 10, now: nextDay).shouldAsk, "同じ版で2回聞いている")
// 版が上がれば、また聞いてよい。
check(gate(version: "1.1.1", asked: "1.1.0", plays: 10, now: nextDay).shouldAsk,
      "版が上がったのに聞いていない")
// 初めての日が分からなければ、日を理由には聞かない（再生の回数だけで決める）。
check(!gate(first: nil, now: date(2026, 12, 20, 9, 0, 0)).shouldAsk,
      "初めての日が分からないのに、日を理由に聞いている")
check(gate(plays: 3, first: nil, now: date(2026, 12, 20, 9, 0, 0)).shouldAsk,
      "初めての日が分からず、再生3回でも聞いていない")
// 星を書くページ。押したときだけ開く。
check(ReviewGate.writeReviewURL(appStoreID: "6842859186")?.absoluteString
        == "https://apps.apple.com/app/id6842859186?action=write-review",
      "星を書くページのURLがちがう")

// MARK: - 言語（日本語／英語）

// 日本語の端末だけ日本語。それ以外の言語は英語にする。
check(AppLanguage.resolve(preferredLanguages: ["ja-JP"]) == .ja, "ja-JP が日本語にならない")
check(AppLanguage.resolve(preferredLanguages: ["ja"]) == .ja, "ja が日本語にならない")
check(AppLanguage.resolve(preferredLanguages: ["ja_JP"]) == .ja, "ja_JP が日本語にならない")
check(AppLanguage.resolve(preferredLanguages: ["en-US"]) == .en, "en-US が英語にならない")
check(AppLanguage.resolve(preferredLanguages: ["en"]) == .en, "en が英語にならない")
check(AppLanguage.resolve(preferredLanguages: ["en-GB"]) == .en, "en-GB が英語にならない")
check(AppLanguage.resolve(preferredLanguages: ["fr-FR"]) == .en, "日本語以外は英語にする")
check(AppLanguage.resolve(preferredLanguages: []) == .ja, "優先言語が取れないときは日本語")
check(AppLanguage.resolve(preferredLanguages: [""]) == .ja, "優先言語が空のときは日本語")
check(L10n.text("あ", "A", language: .ja) == "あ", "日本語のことばが選べない")
check(L10n.text("あ", "A", language: .en) == "A", "英語のことばが選べない")

// 日本語の文面は 1.1.0 までと変えていない（日本語環境の見た目を壊さない）。
check(TrialWindow.label(expiry: endOfDec5, now: date(2026, 12, 5, 20, 0, 0), language: .ja) == "きょういっぱい",
      "日本語のヘッダーが変わっている")
check(bought.badge(.ja) == "こうにゅうずみ" && bought.title(.ja) == "すべて かいほうずみ"
        && bought.detail(.ja) == "すべての おと・かさねが つかえます",
      "日本語の購入済み表示が変わっている")
check(trialState.title(.ja) == "きょういっぱい かいほうずみ"
        && trialState.detail(.ja) == "0:00まで すべて つかえます",
      "日本語のきょういっぱい表示が変わっている")
check(all.prefix(10).map(\.label) == ["ホワイト", "ピンク", "ブラウン", "あめ", "こさめ", "なみ", "おがわ", "たき", "すいどう", "みずのなか"],
      "日本語の無料10音の名前が変わっている")

if failures.isEmpty {
    print("SELFTEST OK: \(all.count) sounds / free \(SoundCatalog.freeIDs.count) "
          + "/ pro \(all.count - SoundCatalog.freeIDs.count) / wav \(wavs.count) m4a \(m4as.count)")
    exit(0)
} else {
    for failure in failures { print("SELFTEST NG: \(failure)") }
    exit(1)
}
