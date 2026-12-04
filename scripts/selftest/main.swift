// 音のカタログと再生モードの自己テスト。CI で swiftc から直接動かす（Xcode は使わない）。
import Foundation

var failures: [String] = []

func check(_ condition: Bool, _ message: String) {
    if !condition { failures.append(message) }
}

// MARK: - カタログ

let all = SoundCatalog.all
check(all.count == 28, "音が28個ではない: \(all.count)")
check(Set(all.map(\.id)).count == all.count, "同じ音が重複している")
check(SoundCatalog.freeIDs.count == 4, "無料の音が4個ではない: \(SoundCatalog.freeIDs.count)")
check(all.filter(\.isFree).count == 4, "isFree の数が4個ではない")
check(all.filter { !$0.isFree }.count == 24, "Proの音が24個ではない")
check(SoundID.allCases.count == 28, "SoundID が28個ではない: \(SoundID.allCases.count)")
check(Set(all.map(\.id)) == Set(SoundID.allCases), "SoundCatalog と SoundID が一致しない")

for sound in all {
    check(sound.label.count <= 6, "名前が6文字を超えている: \(sound.label)")
    check(!sound.label.isEmpty, "名前が空: \(sound.id.rawValue)")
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
check(MixPolicy.decide(tapped: .waves, active: [.rain], mix: false, entitled: false) == .locked,
      "無料でひらいていない音が鳴ってしまう")
check(MixPolicy.decide(tapped: .dryer, active: [.rain], mix: false, entitled: false) == .replace([.rain], .dryer),
      "1音モード：無料の音どうしで入れかわらない")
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
check(MixPolicy.decide(tapped: .waves, active: [], mix: true, entitled: false) == .locked,
      "かさねる：ひらいていない音が鳴ってしまう")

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

if failures.isEmpty {
    print("SELFTEST OK: \(all.count) sounds / free \(SoundCatalog.freeIDs.count) "
          + "/ pro \(all.count - SoundCatalog.freeIDs.count) / wav \(wavs.count) m4a \(m4as.count)")
    exit(0)
} else {
    for failure in failures { print("SELFTEST NG: \(failure)") }
    exit(1)
}
