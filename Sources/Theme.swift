import SwiftUI

// 夜の寝室のための見た目。濃紺の地に、月あかり色の線。
// 文字はドット絵フォント DotGothic16（SIL OFL 1.1）で統一する。

extension Color {
    init(hex: Int, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

enum Night {
    /// 画面の地。暗い部屋で目が痛くならない濃紺。
    static let canvas = Color(hex: 0x0A1026)
    static let canvasDeep = Color(hex: 0x070B1A)
    /// タイル・パネルの面。
    static let panel = Color(hex: 0x141C38)
    static let panelSoft = Color(hex: 0x1C2648)
    static let panelOn = Color(hex: 0x2B2A4A)
    /// 枠線。
    static let line = Color(hex: 0x27315A)
    static let lineSoft = Color(hex: 0x1B2444)
    /// 文字。
    static let ink = Color(hex: 0xE8EDFF)
    static let inkSoft = Color(hex: 0x97A3C9)
    static let inkDim = Color(hex: 0x5D6892)
    /// 月あかりのアクセント。
    static let moon = Color(hex: 0xF3CE84)
    static let moonSoft = Color(hex: 0x4A3F55)
    /// 水・音の色。
    static let aqua = Color(hex: 0x8FD3EA)

    static var fontName: String { BundledFont.postScriptName }

    static func font(_ size: CGFloat) -> Font {
        .custom(fontName, size: size)
    }
}

// MARK: - 面と枠

/// 二重枠のパネル。レトロゲームのウィンドウ。
struct NightPanel<Content: View>: View {
    var fill: Color = Night.panel
    var padding: CGFloat = 12
    var glow: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(fill)
            .overlay(Rectangle().strokeBorder(Night.line, lineWidth: 1))
            .overlay(
                Rectangle()
                    .strokeBorder(Night.lineSoft, lineWidth: 1)
                    .padding(2)
            )
            .shadow(color: glow ? Night.moon.opacity(0.22) : .clear, radius: 6)
    }
}

/// 小さな四角のボタン（タイマーなど）。
struct NightChip: View {
    let title: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Night.font(15))
                .foregroundStyle(selected ? Night.canvasDeep : Night.inkSoft)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(selected ? Night.moon : Night.panelSoft)
                .overlay(Rectangle().strokeBorder(selected ? Night.moon : Night.line, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .offset(y: configuration.isPressed ? 1 : 0)
    }
}
