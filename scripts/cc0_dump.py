#!/usr/bin/env python3
"""Commons の CC0 音声を、単語ごとに拾って一覧にする（下調べ用）。"""
from __future__ import annotations

import json
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://commons.wikimedia.org/w/api.php"
UA = {"User-Agent": "nenne-no-oto-cc0-check/1.0 (contact: shodai4)"}

WORDS = [
    "rain", "drizzle", "thunder", "waves", "ocean", "sea", "stream", "river",
    "creek", "waterfall", "water", "faucet", "tap", "shower", "underwater",
    "crickets", "insects", "frogs", "fire", "campfire", "crackling",
    "hairdryer", "dryer", "vacuum", "fan", "air", "washing", "laundry",
    "plastic", "heartbeat", "heart", "train", "railway", "car", "engine",
    "musicbox", "bird", "birds", "wind", "clock", "lullaby", "humming",
    "library", "footsteps", "sand", "storm", "womb", "shush", "breeze",
]

SKIP = ("ll-", "pronunciation", "wiktionary", "spoken", "phrase", "sentence",
        "interview", "lecture", "podcast", "episode", "sermon", "radio")


def api(params: dict) -> dict:
    url = API + "?" + urllib.parse.urlencode(params)
    for attempt in range(4):
        req = urllib.request.Request(url, headers=UA)
        try:
            with urllib.request.urlopen(req, timeout=40) as r:
                data = json.load(r)
            time.sleep(1.6)
            return data
        except urllib.error.HTTPError as exc:
            if exc.code != 429 or attempt == 3:
                raise
            time.sleep(6 * (attempt + 1))
    return {}


def clean(value) -> str:
    text, out, depth = str(value or ""), [], 0
    for ch in text:
        if ch == "<":
            depth += 1
        elif ch == ">":
            depth = max(0, depth - 1)
        elif depth == 0:
            out.append(ch)
    return " ".join("".join(out).split())[:200]


def main() -> None:
    store = Path("work-cc0-dump.json")
    data = json.loads(store.read_text()) if store.exists() else {}
    for word in WORDS:
        if word in data:
            continue
        try:
            res = api({
                "action": "query", "format": "json", "generator": "search",
                "gsrsearch": f"filetype:audio {word} incategory:CC-Zero",
                "gsrnamespace": "6", "gsrlimit": "30", "prop": "imageinfo",
                "iiprop": "url|size|mime|extmetadata",
                "iiextmetadatafilter": "LicenseShortName|Artist|ImageDescription",
            })
        except Exception as exc:  # noqa: BLE001
            print(f"! {word}: {exc}", file=sys.stderr)
            continue
        rows = []
        for page in (res.get("query", {}).get("pages", {}) or {}).values():
            info = (page.get("imageinfo") or [{}])[0]
            meta = info.get("extmetadata", {})
            license_name = clean(meta.get("LicenseShortName", {}).get("value"))
            title = page["title"]
            low = title.lower()
            if license_name.lower() not in {"cc0", "public domain"}:
                continue
            if any(s in low for s in SKIP):
                continue
            size = info.get("size") or 0
            if size < 50_000 or size > 60_000_000:
                continue
            rows.append({
                "title": title, "license": license_name,
                "artist": clean(meta.get("Artist", {}).get("value")),
                "desc": clean(meta.get("ImageDescription", {}).get("value")),
                "mime": info.get("mime"), "size": size, "url": info.get("url"),
                "page": "https://commons.wikimedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_")),
            })
        data[word] = rows
        print(f"== {word}: {len(rows)}")
        for row in rows[:6]:
            print(f"   {row['title'][:70]} | {row['size']//1024}KB | {row['desc'][:80]}")
        store.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print("saved", store)


if __name__ == "__main__":
    main()
