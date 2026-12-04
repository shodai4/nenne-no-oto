#!/usr/bin/env python3
"""ねんねの音: ドット絵アイコンを定義して、Swift と確認用PNGを書き出す。

- 音ごとのアイコン（16x16）を Sources/PixelArtData.swift に埋め込む
- アプリアイコン（1024px）を Resources/Assets.xcassets に書く
- 確認用に全アイコンの一覧PNGを scripts/preview/icons.png に書く
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SWIFT_OUT = ROOT / "Sources" / "PixelArtData.swift"
ICON_DIR = ROOT / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
PREVIEW = ROOT / "scripts" / "preview" / "icons.png"

SIZE = 16

PALETTE = {
    ".": None,
    "K": 0x171E3C,  # 濃紺の輪郭
    "C": 0x27305C,  # パネルの影
    "k": 0x3B4775,
    "D": 0xC4CADB,  # 明るい灰
    "d": 0x8B93AC,  # 灰
    "W": 0xFFF7E2,  # クリーム
    "Y": 0xFFD75E,  # 黄
    "O": 0xF6A340,  # 橙
    "R": 0xE4654B,  # 珊瑚
    "B": 0x6C8BE0,  # 青
    "L": 0xA8DDF2,  # 水色
    "G": 0x86C48C,  # 緑
    "N": 0xA9784F,  # 茶
    "n": 0xC99B72,  # 薄茶
    "P": 0xF3A9C3,  # 桃
    "S": 0xFFD9B4,  # 肌
    "M": 0xF4E4B6,  # 月
}


def art(rows: list[str]) -> list[str]:
    out = []
    for row in rows:
        if len(row) > SIZE:
            raise SystemExit(f"row too long ({len(row)}): {row}")
        out.append(row.ljust(SIZE, "."))
    if len(out) > SIZE:
        raise SystemExit("too many rows")
    while len(out) < SIZE:
        out.append("." * SIZE)
    return out


STATIC_WHITE = art([
    "................",
    "...W..W....W....",
    ".W...W..W....W..",
    "...W...W..W.W...",
    ".W.W..W...W...W.",
    "W...W..W..W..W..",
    "..W..W...W...W..",
    "W..W..W..W..W...",
    "..W...W..W...W..",
    "W..W..W...W..W..",
    ".W...W.W..W...W.",
    "...W..W..W...W..",
    ".W..W...W..W....",
    "....W..W..W.....",
    "................",
    "................",
])

STATIC_PINK = [r.replace("W", "P") for r in STATIC_WHITE]
STATIC_BROWN = [r.replace("W", "N") for r in STATIC_WHITE]

ICONS: dict[str, list[str]] = {
    "white_noise": STATIC_WHITE,
    "pink_noise": STATIC_PINK,
    "brown_noise": STATIC_BROWN,
    "rain": art([
        "................",
        "................",
        ".....KKKKK......",
        "...KKDDDDDKK....",
        "..KDDDDDDDDDK...",
        ".KDDDDDDDDDDDK..",
        ".KDDDDDDDDDDDK..",
        ".KKDDDDDDDDDKK..",
        "...KKKKKKKKK....",
        "...L..L...L.....",
        "...L..L...L.....",
        "..L...L...L.....",
        "..L...L...L.....",
        "................",
        "................",
        "................",
    ]),
    "light_rain": art([
        "................",
        "................",
        "................",
        "......KKKK......",
        "....KKDDDDKK....",
        "...KDDDDDDDDK...",
        "..KDDDDDDDDDDK..",
        "..KKDDDDDDDDKK..",
        "....KKKKKKKK....",
        ".....L....L.....",
        ".....L....L.....",
        "....L....L......",
        "................",
        "................",
        "................",
        "................",
    ]),
    "waves": art([
        "................",
        "................",
        "................",
        "................",
        "...W...W...W....",
        "..WLW.WLW.WLW...",
        ".WLLLWLLLWLLLW..",
        "WLLLLLLLLLLLLLW.",
        ".KKKKKKKKKKKKK..",
        "...W...W...W....",
        "..WLW.WLW.WLW...",
        ".WLLLWLLLWLLLW..",
        "WLLLLLLLLLLLLLW.",
        ".KKKKKKKKKKKKK..",
        "................",
        "................",
    ]),
    "stream": art([
        "................",
        "..LLLL..........",
        ".LLLLLL.........",
        ".LLLLLLL........",
        "..LLLLLL........",
        "...LLLLLL.......",
        "....LLLLLL......",
        "..GG.LLLLLL.....",
        ".GGGG.LLLLL.....",
        ".GGGGG.LLLLL....",
        "..GGG..LLLLL....",
        ".......LLLLL....",
        "........LLLL....",
        "................",
        "................",
        "................",
    ]),
    "waterfall": art([
        "................",
        "....GGGGGGG.....",
        "...GNNNNNNG.....",
        "....NNNNNN......",
        ".....L.L.L......",
        ".....L.L.L......",
        ".....L.L.L......",
        ".....L.L.L......",
        ".....L.L.L......",
        ".....L.L.L......",
        "....LL.LL.LL....",
        "....LL.LL.LL....",
        "...WLLLLLLLLW...",
        "..WWWWWWWWWWWW..",
        "................",
        "................",
    ]),
    "tap_water": art([
        "................",
        "................",
        ".KKKKKKKKKK.....",
        ".KDDDDDDDDK.....",
        ".KDDDDDDDDK.....",
        ".KDDKKKKKKK.....",
        ".KDDK...........",
        ".KDDK...........",
        "..KKK...........",
        "................",
        ".......L........",
        "......LLL.......",
        ".....LLLLL......",
        "......LLL.......",
        ".......L........",
        "................",
    ]),
    "underwater": art([
        "................",
        ".BBBBBBBBBBBBB..",
        ".WWWWWWWWWWWWW..",
        ".LLLLLLLLLLLLL..",
        "................",
        "....LLL.........",
        "...LLLLL........",
        "...LLLLL........",
        "....LLL.........",
        "..........LLL...",
        ".........LLLLL..",
        ".........LLLLL..",
        "..........LLL...",
        "...LLL..........",
        "..LLLLL.........",
        "...LLL..........",
    ]),
    "night_insects": art([
        ".....MMMMM......",
        "....MMMMMMM.....",
        "...MMMMM........",
        "...MMMM.........",
        "...MMMM.........",
        "...MMMM.........",
        "....MMMMM.......",
        ".....MMMMMM.....",
        "......MMMM......",
        "....K..K..K.....",
        "...K.GG.GG.K....",
        "..K..GGGGG..K...",
        ".....KGGGK......",
        "....K.KGK.K.....",
        "...K...K...K....",
        "................",
    ]),
    "bonfire": art([
        "................",
        ".......Y........",
        "......YYY.......",
        ".....YYYYY......",
        "....YYYOYYY.....",
        "....YYOOOYY.....",
        "...YYYOOOYYY....",
        "...YYOOOOOYY....",
        "...YYOOROOYY....",
        "...YYOORROYY....",
        "...YYOORROYY....",
        "....YYOOOYY.....",
        "....NNNNNNN.....",
        "..NNNNNNNNNNN...",
        ".NNNNNNNNNNNNN..",
        "................",
    ]),
    "dryer": art([
        "................",
        "................",
        "..KKKKKKKKKK....",
        ".KWWWWWWWWWWK...",
        ".KWWWWWWWWWWWK..",
        ".KWWWWWWWWWWK...",
        "..KKKKKKKKKK....",
        "....KK..........",
        "....KKK.........",
        ".....KKK........",
        "......KKK.......",
        "......KK........",
        "................",
        "...L..L..L......",
        "..L..L..L.......",
        "...L..L..L......",
    ]),
    "vacuum": art([
        "................",
        ".......KK.......",
        "......K..K......",
        ".......KK.......",
        ".......KK.......",
        "......KKKK......",
        ".....KDDDDK.....",
        "....KDDDDDDK....",
        "....KDDDDDDK....",
        "....KDDDDDDK....",
        ".....KDDDDK.....",
        "......KDDK......",
        "...KKKKKKKKKK...",
        "..KDDDDDDDDDDK..",
        "..KKK.KK.K.KKK..",
        "................",
    ]),
    "ventilation": art([
        "................",
        "....KKKKKK......",
        "..KKDDDDDDKK....",
        ".KDDKDDDDKDDK...",
        ".KDDDKDDKDDDK...",
        "KDDDDDKKDDDDDK..",
        "KDDDDKDDKDDDDK..",
        "KDDDKDDDDKDDDK..",
        "KDDKDDDDDDKDDK..",
        "KDDDDKDDKDDDDK..",
        ".KDDDDKKDDDDK...",
        ".KDDKDDDDKDDK...",
        "..KKDDDDDDKK....",
        "....KKKKKK......",
        "................",
        "................",
    ]),
    "fan": art([
        "................",
        "................",
        "....KKKKKK......",
        "...KDDDDDDK.....",
        "..KDDDKKDDDK....",
        "..KDDK..KDDK....",
        ".KDDK....KDDK...",
        ".KDDK....KDDK...",
        "..KDDK..KDDK....",
        "..KDDDKKDDDK....",
        "...KDDDDDDK.....",
        "....KKKKKK......",
        "......KK........",
        "......KK........",
        "....KKKKKK......",
        "................",
    ]),
    "washing_machine": art([
        "................",
        "................",
        "...KKKKKKKKKK...",
        "...KDDDDDDDDK...",
        "...KDKKKKKKDK...",
        "...KDKLLLLKDK...",
        "...KDKLLLLKDK...",
        "...KDKLLLLKDK...",
        "...KDKKKKKKDK...",
        "...KDDDDDDDDK...",
        "...KKKKKKKKKK...",
        "................",
        "..L..L....L.....",
        ".L..L....L......",
        "................",
        "................",
    ]),
    "plastic_bag": art([
        "................",
        "....K.....K.....",
        "...K.K...K.K....",
        "...K..KKK..K....",
        "...KKKKKKKKKK...",
        "...KWWWWWWWWK...",
        "...KWWKWWKWWK...",
        "...KWWWWWWWWK...",
        "...KWKWWWWKWK...",
        "...KWWWWWWWWK...",
        "...KWWKWWKWWK...",
        "...KWWWWWWWWK...",
        "...KKKKKKKKKK...",
        "................",
        "................",
        "................",
    ]),
    "slurp": art([
        "................",
        "....W....W......",
        "...W....W.......",
        "....W....W......",
        "................",
        "..K..........K..",
        "...KKKKKKKKKK...",
        "..KNNNNNNNNNNK..",
        "..KYYYYYYYYYYK..",
        "..KYYYYYYYYYYK..",
        "...KNNNNNNNNK...",
        "....KKKKKKKK....",
        "......KKKK......",
        "................",
        "................",
        "................",
    ]),
    "heartbeat": art([
        "................",
        "................",
        "..RRR....RRR....",
        ".RRRRR..RRRRR...",
        "RRRRRRRRRRRRRR..",
        "RRRRRRRRRRRRRR..",
        ".RRRRRRRRRRRR...",
        "..RRWWWRRRRR....",
        "...RWWWRRRR.....",
        "....RRRRRR......",
        ".....RRRR.......",
        "......RR........",
        "................",
        "................",
        "................",
        "................",
    ]),
    "womb": art([
        "................",
        "................",
        "....SSSSSS......",
        "...SSSSSSSS.....",
        "..SSSSSSSSSS....",
        "..SSSSPPSSSS....",
        "..SSSPPPPPSSS...",
        "..SSSPPPPPSSS...",
        "..SSSSPPSSSS....",
        "..SSSSSSSSSS....",
        "...SSSSSSSS.....",
        "....SSSSSS......",
        "................",
        "................",
        "................",
        "................",
    ]),
    "shushing": art([
        "................",
        "................",
        ".....SSSSS......",
        "....SSSSSSS.....",
        "...SSSSSSSSS....",
        "...SS.SSS.SS....",
        "...SSSSSSSSS....",
        "...SSS.O.SSS....",
        "...SSSSSSSSS....",
        "....SSSSSSS.....",
        ".....SSSSS......",
        "................",
        "..L...L...L.....",
        "...L...L...L....",
        "..L...L...L.....",
        "................",
    ]),
    "train": art([
        "................",
        "................",
        "....KKKKKKKK....",
        "...KBBBBBBBBK...",
        "...KBWWBBWWBK...",
        "...KBWWBBWWBK...",
        "...KBBBBBBBBK...",
        "...KBBBBBBBBK...",
        "...KBWWBBWWBK...",
        "...KBBBBBBBBK...",
        "...KKKKKKKKKK...",
        "....KK....KK....",
        "................",
        "................",
        "................",
        "................",
    ]),
    "car": art([
        "................",
        "................",
        "................",
        "................",
        "....KKKKKK......",
        "...KRRRRRRKK....",
        "..KRRRRRRRRRK...",
        ".KKKKKKKKKKKKK..",
        ".KRRRRRRRRRRRK..",
        ".KRRRRRRRRRRRK..",
        ".KKKKKKKKKKKKK..",
        "...KK.....KK....",
        "..KKKK...KKKK...",
        "................",
        "................",
        "................",
    ]),
    "music_box": art([
        "................",
        "..........YY....",
        ".........YYYY...",
        "..........YY....",
        "..........K.....",
        "..........K.....",
        "..........K.....",
        "...KKKKKKKK.....",
        "...KNNNNNNK..K..",
        "...KNNNNNNK.KK..",
        "...KKKKKKKK.KK..",
        "................",
        "......KK........",
        ".....K..K.......",
        "......KK........",
        "................",
    ]),
    # シャワー（ヘッドからお湯）
    "shower": art([
        "................",
        "...DDDDDDDD.....",
        "...D......D.....",
        "....DDDDDD......",
        "..D..D..D..D....",
        "................",
        "...L...L...L....",
        "..L...L...L.....",
        "...L...L...L....",
        "..L...L...L.....",
        "...L...L...L....",
        "..L...L...L.....",
        "...L...L...L....",
        "................",
        "................",
        "................",
    ]),
    # そよかぜ（風の渦）
    "breeze": art([
        "................",
        "....LLLLL.......",
        "...L.....L......",
        "..L.......L.....",
        "..L........L....",
        "...L.......L....",
        "....LLLLLL.L....",
        ".........L......",
        "................",
        "...LLLLLLLL.....",
        "...........L....",
        "..........L.....",
        "...LLLLLLL......",
        "................",
        "................",
        "................",
    ]),
    # とけい（文字ばんと針）
    "clock": art([
        "................",
        ".....DDDDDD.....",
        "...DD......DD...",
        "..D..........D..",
        ".D.....Y......D.",
        ".D.....Y......D.",
        "D......Y.......D",
        "D......YYY.....D",
        "D..............D",
        ".D............D.",
        ".D............D.",
        "..D..........D..",
        "...DD......DD...",
        ".....DDDDDD.....",
        "................",
        "................",
    ]),
}

# ヘッダーのマスコット（ねむい赤ちゃんと月）24x24
MASCOT = [
    "........................",
    "............MMMM........",
    "..........MMMMMMMM......",
    ".........MMMMMMMM.......",
    "........MMMMM...........",
    "........MMMM............",
    "........MMMM............",
    "........MMMMM...........",
    ".........MMMMM..........",
    "..........MMMMM.........",
    "...........MMMM.........",
    "........................",
    "......KKKKKKKKKK........",
    "....KKSSSSSSSSSSKK......",
    "...KSSSSSSSSSSSSSSK.....",
    "..KSSSSSSSSSSSSSSSSK....",
    "..KSSKKKKSSSSKKKKSSK....",
    "..KSSSSSSSSSSSSSSSSK....",
    "..KSSSSSSSSSSSSSSSSK....",
    "..KSSPSSSKKSSSPSSSSK....",
    "...KSSSSSSSSSSSSSSK.....",
    "....KKSSSSSSSSSSKK......",
    "......KKKKKKKKKK........",
    "........................",
]

APP_ICON_SIZE = 32


def app_icon_rows() -> list[str]:
    """アプリアイコン（32x32）。丸を計算で描いて、行のズレを防ぐ。"""
    grid = [["."] * APP_ICON_SIZE for _ in range(APP_ICON_SIZE)]
    cx, cy = APP_ICON_SIZE / 2, APP_ICON_SIZE / 2

    def inside(x: float, y: float, ox: float, oy: float, r: float) -> bool:
        return (x - ox) ** 2 + (y - oy) ** 2 <= r * r

    for y in range(APP_ICON_SIZE):
        for x in range(APP_ICON_SIZE):
            px, py = x + 0.5, y + 0.5
            dist = ((px - cx) ** 2 + (py - cy) ** 2) ** 0.5
            grid[y][x] = "C" if dist < APP_ICON_SIZE * 0.70 else "k"

    # 月（欠けていく三日月）
    for y in range(APP_ICON_SIZE):
        for x in range(APP_ICON_SIZE):
            px, py = x + 0.5, y + 0.5
            if inside(px, py, 11.0, 10.5, 8.2) and not inside(px, py, 15.4, 8.0, 7.0):
                grid[y][x] = "M"

    # 星
    for sx, sy in [(24, 5), (26, 4), (22, 2), (28, 9), (5, 22)]:
        grid[sy][sx] = "W"

    # 赤ちゃんの頭
    for y in range(APP_ICON_SIZE):
        for x in range(APP_ICON_SIZE):
            px, py = x + 0.5, y + 0.5
            if inside(px, py, 18.5, 21.0, 7.9):
                grid[y][x] = "S"
            elif inside(px, py, 18.5, 21.0, 8.7):
                grid[y][x] = "K"

    # 閉じた目・はな・ほっぺ
    for x in range(14, 18):
        grid[20][x] = "K"
    for x in range(20, 24):
        grid[20][x] = "K"
    grid[21][13] = "P"
    grid[21][23] = "P"
    grid[23][18] = "O"
    grid[23][19] = "O"

    return ["".join(row) for row in grid]



def normalize_rows(rows: list[str], size: int) -> list[str]:
    fixed = []
    for row in rows:
        if len(row) > size:
            row = row[:size]
        fixed.append(row.ljust(size, "."))
    while len(fixed) < size:
        fixed.append("." * size)
    return fixed[:size]


def render(rows: list[str], scale: int, background: int | None = None) -> Image.Image:
    h = len(rows)
    w = max(len(r) for r in rows)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            color = PALETTE.get(ch)
            if color is None:
                if background is not None:
                    px[x, y] = (background >> 16 & 0xFF, background >> 8 & 0xFF, background & 0xFF, 255)
                continue
            px[x, y] = (color >> 16 & 0xFF, color >> 8 & 0xFF, color & 0xFF, 255)
    return img.resize((w * scale, h * scale), Image.NEAREST)


def swift_source() -> str:
    lines = [
        "// このファイルは scripts/generate_icons.py が生成します。手で書き換えないこと。",
        "import SwiftUI",
        "",
        "/// 1マスの色。`.` は transparent。",
        "enum PixelArtData {",
        "    static let palette: [Character: Color] = [",
    ]
    for ch, color in PALETTE.items():
        if color is None:
            continue
        r = (color >> 16) & 0xFF
        g = (color >> 8) & 0xFF
        b = color & 0xFF
        lines.append(
            f'        "{ch}": Color(red: {r / 255:.4f}, green: {g / 255:.4f}, blue: {b / 255:.4f}),'
        )
    lines.append("    ]")
    lines.append("")
    lines.append("    /// 音ごとの 16x16 アイコン。")
    lines.append("    static let icons: [String: [String]] = [")
    for name, rows in ICONS.items():
        lines.append(f'        "{name}": [')
        for row in rows:
            lines.append(f'            "{row}",')
        lines.append("        ],")
    lines.append("    ]")
    lines.append("")
    lines.append("    /// ヘッダーのマスコット（ねむい赤ちゃんと月）。")
    lines.append("    static let mascot: [String] = [")
    for row in normalize_rows(MASCOT, 24):
        lines.append(f'        "{row}",')
    lines.append("    ]")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def main() -> int:
    SWIFT_OUT.parent.mkdir(parents=True, exist_ok=True)
    SWIFT_OUT.write_text(swift_source(), encoding="utf-8")

    # 確認用の一覧PNG（5列）
    names = list(ICONS)
    scale = 6
    cell = SIZE * scale + 12
    cols = 5
    rows_count = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows_count * cell), (14, 21, 51, 255))
    for index, name in enumerate(names):
        img = render(ICONS[name], scale)
        x = (index % cols) * cell + 6
        y = (index // cols) * cell + 6
        sheet.alpha_composite(img, (x, y))
    PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PREVIEW)

    # アプリアイコン
    icon_rows = app_icon_rows()
    icon = render(icon_rows, 32, background=0x0E1533)
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    icon.resize((1024, 1024), Image.NEAREST).save(ICON_DIR / "AppIcon.png")
    (ICON_DIR / "Contents.json").write_text(
        json.dumps(
            {
                "images": [
                    {"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}
                ],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )

    # マスコットの確認
    render(normalize_rows(MASCOT, 24), 8).save(PREVIEW.parent / "mascot.png")
    icon.resize((256, 256), Image.NEAREST).save(PREVIEW.parent / "appicon.png")

    print(f"icons: {len(ICONS)} -> {SWIFT_OUT}")
    print(f"preview: {PREVIEW}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
