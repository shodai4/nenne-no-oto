import Foundation

/// 音の種類。ファイル名は rawValue（Resources/Sounds/<rawValue>.m4a）。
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
    case shushing
    case train
    case car
    case musicBox = "music_box"
    case shower
    case breeze
    case clock

    var fileName: String { rawValue }
    /// 容量を抑えるため AAC（.m4a）で持つ。
    var fileExtension: String { "m4a" }
    var id: String { rawValue }
}

/// 一本の音。表示は名前だけで、説明文は持たせない。
struct NenneSound: Identifiable, Equatable {
    let id: SoundID
    /// タイルに出す名前。2〜6文字。
    let label: String
    let isFree: Bool
    /// 音源ごとの、耳に届く大きさの微調整。
    let gain: Float
}

enum SoundCatalog {
    /// 無料で使える4音。まずこの4つで足りることが多い。
    static let freeIDs: Set<SoundID> = [.whiteNoise, .rain, .heartbeat, .dryer]

    static let all: [NenneSound] = [
        // 音量は音源側でそろえてある（鳴っている時間帯の大きさで統一）。
        // 粒の多い音（しずく・時計・小川など）だけ、聞こえ方に合わせて少し持ち上げる。
        NenneSound(id: .whiteNoise, label: "ホワイト", isFree: true, gain: 1.00),
        NenneSound(id: .pinkNoise, label: "ピンク", isFree: false, gain: 1.00),
        NenneSound(id: .brownNoise, label: "ブラウン", isFree: false, gain: 1.00),
        NenneSound(id: .rain, label: "あめ", isFree: true, gain: 1.00),
        NenneSound(id: .lightRain, label: "こさめ", isFree: false, gain: 1.00),
        NenneSound(id: .waves, label: "なみ", isFree: false, gain: 1.00),
        NenneSound(id: .stream, label: "こがわ", isFree: false, gain: 1.50),
        NenneSound(id: .waterfall, label: "たき", isFree: false, gain: 1.00),
        NenneSound(id: .tapWater, label: "すいどう", isFree: false, gain: 1.90),
        NenneSound(id: .underwater, label: "みずのなか", isFree: false, gain: 1.00),
        NenneSound(id: .nightInsects, label: "むしのこえ", isFree: false, gain: 1.00),
        NenneSound(id: .bonfire, label: "たきび", isFree: false, gain: 1.15),
        NenneSound(id: .dryer, label: "ドライヤー", isFree: true, gain: 1.00),
        NenneSound(id: .vacuum, label: "そうじき", isFree: false, gain: 1.00),
        NenneSound(id: .ventilation, label: "かんき", isFree: false, gain: 1.00),
        NenneSound(id: .fan, label: "せんぷうき", isFree: false, gain: 1.00),
        NenneSound(id: .washingMachine, label: "せんたく", isFree: false, gain: 1.00),
        NenneSound(id: .plasticBag, label: "ビニール", isFree: false, gain: 1.70),
        NenneSound(id: .slurp, label: "ラーメン", isFree: false, gain: 1.00),
        NenneSound(id: .heartbeat, label: "しんおん", isFree: true, gain: 1.00),
        NenneSound(id: .womb, label: "おなか", isFree: false, gain: 1.00),
        NenneSound(id: .shushing, label: "シーシー", isFree: false, gain: 1.00),
        NenneSound(id: .train, label: "でんしゃ", isFree: false, gain: 1.00),
        NenneSound(id: .car, label: "くるま", isFree: false, gain: 1.00),
        NenneSound(id: .musicBox, label: "オルゴール", isFree: false, gain: 1.00),
        NenneSound(id: .shower, label: "シャワー", isFree: false, gain: 1.00),
        NenneSound(id: .breeze, label: "そよかぜ", isFree: false, gain: 1.00),
        NenneSound(id: .clock, label: "とけい", isFree: false, gain: 1.50),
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
}
