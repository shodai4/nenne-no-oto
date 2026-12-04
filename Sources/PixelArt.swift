import SwiftUI

/// 16x16 などのドット絵を、にじませずに描く。
/// 実寸は `size`（pt）で、1マスを整数倍に丸めてから中央に置く。
struct PixelArtView: View {
    let rows: [String]
    var size: CGFloat
    var opacity: Double = 1
    var tint: Color? = nil

    var body: some View {
        Canvas { context, canvasSize in
            let columns = rows.map(\.count).max() ?? 0
            let lineCount = rows.count
            guard columns > 0, lineCount > 0 else { return }

            // 1マスを整数倍にして、ドットの大きさをそろえる。
            let pixel = max(1, (min(canvasSize.width / CGFloat(columns), canvasSize.height / CGFloat(lineCount))).rounded(.down))
            let width = pixel * CGFloat(columns)
            let height = pixel * CGFloat(lineCount)
            let originX = ((canvasSize.width - width) / 2).rounded()
            let originY = ((canvasSize.height - height) / 2).rounded()

            for (rowIndex, row) in rows.enumerated() {
                for (columnIndex, character) in row.enumerated() {
                    let color: Color
                    if let tint {
                        color = tint
                    } else if let paletteColor = PixelArtData.palette[character] {
                        color = paletteColor
                    } else {
                        continue
                    }
                    let rect = CGRect(
                        x: originX + pixel * CGFloat(columnIndex),
                        y: originY + pixel * CGFloat(rowIndex),
                        width: pixel,
                        height: pixel
                    )
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .frame(width: size, height: size)
        .opacity(opacity)
    }
}

extension PixelArtView {
    /// 音のアイコン。
    init(sound: SoundID, size: CGFloat, opacity: Double = 1, tint: Color? = nil) {
        self.init(rows: PixelArtData.icons[sound.rawValue] ?? [], size: size, opacity: opacity, tint: tint)
    }

    /// ヘッダーのマスコット。
    static func mascot(size: CGFloat) -> PixelArtView {
        PixelArtView(rows: PixelArtData.mascot, size: size)
    }
}

/// 小さな記号（■・▶・★ など）をドットで描くための図形。
struct PixelSymbol: View {
    enum Kind {
        case stop
        case play
        case star
        case clock
        case speaker
        case stack
    }

    let kind: Kind
    var size: CGFloat
    var color: Color

    var body: some View {
        Canvas { context, canvasSize in
            let unit = max(1, (canvasSize.width / 12).rounded(.down))
            let width = unit * 12
            let height = unit * 12
            let ox = ((canvasSize.width - width) / 2).rounded()
            let oy = ((canvasSize.height - height) / 2).rounded()

            func block(_ column: Int, _ row: Int, _ w: Int = 1, _ h: Int = 1) {
                let rect = CGRect(
                    x: ox + unit * CGFloat(column),
                    y: oy + unit * CGFloat(row),
                    width: unit * CGFloat(w),
                    height: unit * CGFloat(h)
                )
                context.fill(Path(rect), with: .color(color))
            }

            switch kind {
            case .stop:
                for row in 2...9 {
                    for column in 2...9 {
                        block(column, row)
                    }
                }
            case .play:
                for row in 2...9 {
                    let span = 5 - abs(row - 5)
                    for column in 2...(2 + span) {
                        block(column, row)
                    }
                }
            case .star:
                let points = [
                    ".....4......",
                    "....444.....",
                    "....444.....",
                    "44444444444.",
                    ".444444444..",
                    "..44444444..",
                    "...444444...",
                    "..44444444..",
                    "..44444444..",
                    ".444....444.",
                    "44........44",
                    "............",
                ]
                for (row, line) in points.enumerated() {
                    for (column, character) in line.enumerated() where character == "4" {
                        block(column, row)
                    }
                }
            case .clock:
                let clock = [
                    "....####....",
                    "..##....##..",
                    ".#........#.",
                    "#..........#",
                    "#..........#",
                    "#....##....#",
                    "#....#.....#",
                    "#....##....#",
                    "#..........#",
                    ".#........#.",
                    "..##....##..",
                    "....####....",
                ]
                for (row, line) in clock.enumerated() {
                    for (column, character) in line.enumerated() where character == "#" {
                        block(column, row)
                    }
                }
            case .speaker:
                let art = [
                    "............",
                    "......5.....",
                    ".....55..5..",
                    "5555555.5.5.",
                    "5555555.5.5.",
                    "5555555.5.5.",
                    ".....55..5..",
                    "......5.....",
                    "............",
                    "............",
                    "............",
                    "............",
                ]
                for (row, line) in art.enumerated() {
                    for (column, character) in line.enumerated() where character == "5" {
                        block(column, row)
                    }
                }
            case .stack:
                // ずらして重ねた3枚＝「かさねる」。
                for deck in 0..<3 {
                    let x = 1 + deck * 2
                    let y = 1 + deck * 2
                    for row in 0..<4 {
                        for column in x..<(x + 4) {
                            block(column, y + row)
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
    }
}
