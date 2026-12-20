import Foundation

/// 音の種類。ファイル名は rawValue（Resources/Sounds/<rawValue>.m4a、
/// ループ精度が要る音だけ <rawValue>.wav）。
enum SoundID: String, CaseIterable, Codable, Identifiable {
    case whiteNoise = "white_noise"
    case pinkNoise = "pink_noise"
    case brownNoise = "brown_noise"
    case rain
    case lightRain = "light_rain"
    case waves
    case stream
    case waterfall
    case tapWater = "tap_water"
    case underwater
    case nightInsects = "night_insects"
    case bonfire
    case dryer
    case vacuum
    case ventilation
    case fan
    case washingMachine = "washing_machine"
    case plasticBag = "plastic_bag"
    case slurp
    case heartbeat
    case womb
    case boat
    case train
    case car
    case musicBox = "music_box"
    case shower
    case breeze
    case clock

    var fileName: String { rawValue }
    /// ループの精度が要る音は WAV（PCM）。AAC の詰め物で継ぎ目がずれない。
    var fileExtension: String { SoundCatalog.isLoopCritical(self) ? "wav" : "m4a" }
    var id: String { rawValue }
}

/// 一本の音。表示は名前だけで、説明文は持たせない。
struct NenneSound: Identifiable, Equatable {
    let id: SoundID
    /// タイルに出す名前（日本語）。2〜6文字。
    let label: String
    /// タイルに出す名前（英語）。1行に収まる長さにする。
    let labelEN: String
    let isFree: Bool
    /// 音源ごとの、耳に届く大きさの微調整。
    let gain: Float

    /// その言語でのタイルの名前。
    func label(for language: AppLanguage) -> String {
        language == .ja ? label : labelEN
    }
}

enum SoundCatalog {
    /// 無料で使える10音。一覧の上のほうに並ぶ、まずよく使う音。
    static let freeIDs: Set<SoundID> = [
        .whiteNoise, .pinkNoise, .brownNoise, .rain, .lightRain,
        .waves, .stream, .waterfall, .tapWater, .underwater,
    ]

    static let all: [NenneSound] = [
        // 音量は音源側でそろえてある（鳴っている時間帯の大きさで統一）。
        // 粒の多い音（しずく・時計・小川など）だけ、聞こえ方に合わせて少し持ち上げる。
        NenneSound(id: .whiteNoise, label: "ホワイト", labelEN: "White Noise", isFree: true, gain: 1.00),
        NenneSound(id: .pinkNoise, label: "ピンク", labelEN: "Pink Noise", isFree: true, gain: 1.00),
        NenneSound(id: .brownNoise, label: "ブラウン", labelEN: "Brown Noise", isFree: true, gain: 1.00),
        NenneSound(id: .rain, label: "あめ", labelEN: "Rain", isFree: true, gain: 1.00),
        NenneSound(id: .lightRain, label: "こさめ", labelEN: "Light Rain", isFree: true, gain: 1.00),
        NenneSound(id: .waves, label: "なみ", labelEN: "Waves", isFree: true, gain: 1.00),
        NenneSound(id: .stream, label: "おがわ", labelEN: "Stream", isFree: true, gain: 1.50),
        NenneSound(id: .waterfall, label: "たき", labelEN: "Waterfall", isFree: true, gain: 1.00),
        NenneSound(id: .tapWater, label: "すいどう", labelEN: "Tap Water", isFree: true, gain: 1.90),
        NenneSound(id: .underwater, label: "みずのなか", labelEN: "Underwater", isFree: true, gain: 1.00),
        NenneSound(id: .nightInsects, label: "むしのこえ", labelEN: "Crickets", isFree: false, gain: 1.00),
        NenneSound(id: .bonfire, label: "たきび", labelEN: "Bonfire", isFree: false, gain: 1.15),
        NenneSound(id: .dryer, label: "ドライヤー", labelEN: "Hair Dryer", isFree: false, gain: 1.00),
        NenneSound(id: .vacuum, label: "そうじき", labelEN: "Vacuum", isFree: false, gain: 1.00),
        NenneSound(id: .ventilation, label: "かんき", labelEN: "Vent Fan", isFree: false, gain: 1.00),
        NenneSound(id: .fan, label: "せんぷうき", labelEN: "Fan", isFree: false, gain: 1.00),
        NenneSound(id: .washingMachine, label: "せんたく", labelEN: "Washer", isFree: false, gain: 1.00),
        NenneSound(id: .plasticBag, label: "ビニール", labelEN: "Plastic Bag", isFree: false, gain: 1.40),
        NenneSound(id: .slurp, label: "ラーメン", labelEN: "Ramen", isFree: false, gain: 1.80),
        NenneSound(id: .heartbeat, label: "しんおん", labelEN: "Heartbeat", isFree: false, gain: 1.00),
        NenneSound(id: .womb, label: "たいどう", labelEN: "Womb Sound", isFree: false, gain: 1.00),
        NenneSound(id: .boat, label: "ふね", labelEN: "Boat", isFree: false, gain: 1.10),
        NenneSound(id: .train, label: "でんしゃ", labelEN: "Train", isFree: false, gain: 1.00),
        NenneSound(id: .car, label: "くるま", labelEN: "Car", isFree: false, gain: 1.00),
        NenneSound(id: .musicBox, label: "オルゴール", labelEN: "Music Box", isFree: false, gain: 1.00),
        NenneSound(id: .shower, label: "シャワー", labelEN: "Shower", isFree: false, gain: 1.00),
        NenneSound(id: .breeze, label: "そよかぜ", labelEN: "Breeze", isFree: false, gain: 1.00),
        NenneSound(id: .clock, label: "とけい", labelEN: "Clock", isFree: false, gain: 1.50),
    ]

    static func sound(_ id: SoundID) -> NenneSound {
        all.first { $0.id == id } ?? all[0]
    }

    static func isUnlocked(_ id: SoundID, isPro: Bool) -> Bool {
        isPro || freeIDs.contains(id)
    }

    /// 最初に流す音。雨音は、どの家庭でも通りやすい。
    static let defaultID: SoundID = .rain

    /// 無料で重ねられる数／Pro で重ねられる数。
    static let freeVoices = 1
    static let proVoices = 3

    /// 拍（周期）をずらさずにループさせたい音。WAV（PCM）で同梱する。
    /// AAC は端に詰め物が入り、何周も繰り返すと拍がずれていくため。
    static let loopCriticalIDs: Set<SoundID> = [
        .clock, .heartbeat, .nightInsects, .tapWater, .musicBox, .womb,
    ]

    static func isLoopCritical(_ id: SoundID) -> Bool {
        loopCriticalIDs.contains(id)
    }
}

/// タイルを押したときに、どうなるか。画面と自己テストの両方から使う。
enum PlayDecision: Equatable {
    /// 何も鳴っていないので、そのまま鳴らす。
    case start(SoundID)
    /// いま鳴っている音を止めて、これを鳴らす（1音モードの入れ替え）。
    case replace(Set<SoundID>, SoundID)
    /// 同じタイルをもう一度押したので止める。
    case stop(SoundID)
    /// まだひらいていない音。
    case locked
    /// 重ねられる上限（3音）に達している。
    case full
}

/// 再生モードの決まりごと。
/// 既定は「1音だけ」。かさねるトグルがオンのときだけ、Pro の上限まで重ねる。
enum MixPolicy {
    static func decide(tapped id: SoundID, active: [SoundID], mix: Bool,
                       entitled: Bool) -> PlayDecision {
        guard SoundCatalog.isUnlocked(id, isPro: entitled) else { return .locked }
        if active.contains(id) { return .stop(id) }
        if !mix {
            return active.isEmpty ? .start(id) : .replace(Set(active), id)
        }
        if active.count >= SoundCatalog.proVoices { return .full }
        return .start(id)
    }
}
