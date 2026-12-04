import Foundation
import CoreText
import UIKit

/// バンドルした DotGothic16 を起動時に登録して、
/// 実際に使える PostScript 名を返す。
///
/// Info.plist の `UIAppFonts` だけで頼ると、フォントがサブディレクトリに入ったときや
/// 名前が食い違ったときに「黙ってシステムフォントに戻る」ため、
/// バンドル内の実ファイルを探して `CTFontManagerRegisterFontsForURL` で登録し、
/// `CTFontDescriptor` から本物の PostScript 名を取り出す。
enum BundledFont {
    /// ファイル名（拡張子なし）と拡張子。セルフテストもこの値と突き合わせる。
    static let fileName = "DotGothic16-Regular"
    static let fileExtension = "ttf"
    static var bundledFileName: String { "\(fileName).\(fileExtension)" }

    /// 実際に `Font.custom` へ渡す PostScript 名。登録に成功したら本物の名前に置き換わる。
    private(set) static var postScriptName: String = fileName

    /// 自己診断の記録（コンソールログ用）。
    private(set) static var diagnostics: String = "未登録"

    /// 起動時に一度だけ呼ぶ。登録できた PostScript 名を返す。
    @discardableResult
    static func registerBundledFonts() -> String {
        var notes: [String] = []

        let urls = candidateURLs()
        notes.append("候補\(urls.count)件")

        for url in urls {
            var error: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                notes.append("登録OK:\(url.lastPathComponent)")
            } else if let error {
                // 既に登録済み（code 105）などは致命ではない。
                notes.append("登録スキップ(code \(CFErrorGetCode(error.takeRetainedValue()))):\(url.lastPathComponent)")
            } else {
                notes.append("登録スキップ:\(url.lastPathComponent)")
            }
        }

        if let name = resolvedPostScriptName(from: urls.first) {
            postScriptName = name
            notes.append("名前=\(name)")
        } else {
            notes.append("名前=取得できず既定値")
        }

        let resolved = UIFont(name: postScriptName, size: 12) != nil
        notes.append("UIFont=\(resolved ? "OK" : "NG")")
        if !resolved, let fallback = CTFontManagerCopyAvailablePostScriptNames() as? [String],
           let name = fallback.first(where: { $0.localizedCaseInsensitiveContains("DotGothic16") }) {
            postScriptName = name
            notes.append("代替名=\(name)")
        }

        diagnostics = notes.joined(separator: " ")
        return postScriptName
    }

    /// バンドル内のフォントファイル（ルート直下と `Fonts/` の両方を見る）。
    private static func candidateURLs() -> [URL] {
        var urls: [URL] = []

        func add(_ url: URL?) {
            guard let url, urls.contains(where: { $0.path == url.path }) == false else { return }
            urls.append(url)
        }

        let directories: [String?] = [nil, "Fonts"]
        for directory in directories {
            add(Bundle.main.url(forResource: fileName, withExtension: fileExtension, subdirectory: directory))
        }

        // XcodeGen の resources 配置がディレクトリ参照になっても拾えるように実パスでも探す。
        if let resourceRoot = Bundle.main.resourceURL {
            for directory in [resourceRoot, resourceRoot.appendingPathComponent("Fonts")] {
                let url = directory.appendingPathComponent(bundledFileName)
                if FileManager.default.fileExists(atPath: url.path) {
                    add(url)
                }
            }
        }

        return urls
    }

    /// フォントファイルそのものから PostScript 名を取る（取れなければ登録済みの名前から探す）。
    private static func resolvedPostScriptName(from url: URL?) -> String? {
        if let url,
           let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
           let descriptor = descriptors.first,
           let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String,
           !name.isEmpty {
            return name
        }

        let names = CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? []
        return names.first { $0.localizedCaseInsensitiveContains("DotGothic16") }
    }
}
