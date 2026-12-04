#!/usr/bin/env python3
"""CC0 の実録音を Wikimedia Commons から探す（候補の一覧を作るだけ）。

各候補はファイルページのライセンス（LicenseShortName）が CC0 であることを
API の extmetadata で確認する。実ファイルの取得は cc0_fetch.py が行う。
"""
from __future__ import annotations

import json
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://commons.wikimedia.org/w/api.php"
UA = {"User-Agent": "nenne-no-oto-cc0-check/1.0 (contact: shodai4)"}

QUERIES = {
    "rain": ["rain ambience", "rainfall sound", "heavy rain", "rain on window"],
    "light_rain": ["light rain", "drizzle sound", "gentle rain"],
    "waves": ["waves beach", "ocean waves sound", "sea waves", "surf beach"],
    "stream": ["stream water sound", "brook creek", "small river water"],
    "waterfall": ["waterfall sound", "waterfall"],
    "tap_water": ["faucet water", "tap water sound", "running water sink"],
    "underwater": ["underwater ambience", "underwater sound", "bubbles water"],
    "night_insects": ["crickets night", "insects night ambience", "cicada sound", "katydid"],
    "bonfire": ["campfire crackling", "bonfire sound", "fire crackling"],
    "dryer": ["hair dryer", "hairdryer sound", "blower"],
    "vacuum": ["vacuum cleaner sound", "vacuum cleaner"],
    "ventilation": ["ventilation fan", "air conditioner sound", "air conditioning hum"],
    "fan": ["electric fan sound", "desk fan", "fan noise"],
    "washing_machine": ["washing machine sound", "washing machine"],
    "plastic_bag": ["plastic bag sound", "rustling plastic", "bag rustle"],
    "heartbeat": ["heartbeat sound", "heart beat", "heart sounds"],
    "train": ["train interior", "train sound railway", "subway interior"],
    "car": ["car interior driving", "car engine sound", "car ride"],
    "music_box": ["music box", "musical box melody", "carillon music box"],
}

SKIP_WORDS = (
    "LL-", "pronunciation", "pronuncia", "spoken", "word", "phrase", "sentence",
    "wiktionary", "voice of", "dialogue", "interview", "speech", "lecture",
)


def fetch_pages(query: str, limit: int = 20) -> dict:
    params = {
        "action": "query",
        "format": "json",
        "generator": "search",
        "gsrsearch": f"filetype:audio {query} incategory:CC-Zero",
        "gsrnamespace": "6",
        "gsrlimit": str(limit),
        "prop": "imageinfo",
        "iiprop": "url|size|mime|extmetadata",
        "iiextmetadatafilter": "LicenseShortName|LicenseUrl|Artist|ImageDescription|DateTimeOriginal",
    }
    url = API + "?" + urllib.parse.urlencode(params)
    for attempt in range(4):
        req = urllib.request.Request(url, headers=UA)
        try:
            with urllib.request.urlopen(req, timeout=40) as r:
                time.sleep(2.0)
                return json.load(r)
        except urllib.error.HTTPError as exc:
            if exc.code != 429 or attempt == 3:
                raise
            time.sleep(8 * (attempt + 1))
    raise RuntimeError("unreachable")


def clean(value) -> str:
    text = str(value or "")
    # 説明は HTML のことがある。タグだけ落とす。
    out, depth = [], 0
    for ch in text:
        if ch == "<":
            depth += 1
        elif ch == ">":
            depth = max(0, depth - 1)
        elif depth == 0:
            out.append(ch)
    return " ".join("".join(out).split())[:160]


def main() -> None:
    wanted = sys.argv[1:] or list(QUERIES)
    result = {}
    for key in wanted:
        rows = []
        seen = set()
        for query in QUERIES[key][:2]:
            try:
                data = fetch_pages(query)
            except Exception as exc:  # noqa: BLE001
                print(f"  ! {key}/{query}: {exc}", file=sys.stderr)
                continue
            for page in (data.get("query", {}).get("pages", {}) or {}).values():
                title = page["title"]
                if title in seen:
                    continue
                info = (page.get("imageinfo") or [{}])[0]
                meta = info.get("extmetadata", {})
                license_name = clean(meta.get("LicenseShortName", {}).get("value"))
                low = title.lower()
                if license_name.lower() not in {"cc0", "public domain"}:
                    continue
                if any(word.lower() in low for word in SKIP_WORDS):
                    continue
                size = info.get("size") or 0
                if size < 60_000 or size > 40_000_000:
                    continue
                seen.add(title)
                rows.append({
                    "title": title,
                    "license": license_name,
                    "license_url": clean(meta.get("LicenseUrl", {}).get("value")),
                    "artist": clean(meta.get("Artist", {}).get("value")),
                    "description": clean(meta.get("ImageDescription", {}).get("value")),
                    "mime": info.get("mime"),
                    "size": size,
                    "url": info.get("url"),
                    "page": "https://commons.wikimedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_")),
                })
        result[key] = rows
        print(f"== {key}: {len(rows)}")
        for i, row in enumerate(rows):
            print(f"  [{i}] {row['title']} | {row['mime']} | {row['size']//1024}KB | {row['artist'][:40]}")
            if row["description"]:
                print(f"      {row['description'][:110]}")
    out = Path("work-cc0-candidates.json")
    out.write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"saved {out}")


if __name__ == "__main__":
    main()
