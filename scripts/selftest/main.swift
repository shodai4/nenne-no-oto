// 音のカタログの自己テスト。CI で swiftc から直接動かす（Xcode は使わない）。
import Foundation

var failures: [String] = []

func check(_ condition: Bool, _ message: String) {
    if !condition { failures.append(message) }
}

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

// 音源ファイルの名前が SoundID とそろっているか（リポジトリ内のファイルを見る）。
let soundsDirectory = URL(fileURLWithPath: "Resources/Sounds")
let files = (try? FileManager.default.contentsOfDirectory(atPath: soundsDirectory.path)) ?? []
let audioNames = Set(files.filter { $0.hasSuffix(".m4a") }.map { String($0.dropLast(4)) })
check(audioNames.count == 28, "m4a が28個ではない: \(audioNames.count)")
for sound in all {
    check(audioNames.contains(sound.id.fileName), "音源がない: \(sound.id.fileName).m4a")
    check(sound.id.fileExtension == "m4a", "拡張子が m4a ではない: \(sound.id.rawValue)")
}

if failures.isEmpty {
    print("SELFTEST OK: \(all.count) sounds / free \(SoundCatalog.freeIDs.count) / pro \(all.count - SoundCatalog.freeIDs.count)")
    exit(0)
} else {
    for failure in failures { print("SELFTEST NG: \(failure)") }
    exit(1)
}
