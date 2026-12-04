#!/usr/bin/env python3
"""OpenGameArt から CC0 の音を探す（候補出し）。

検索はライセンス CC0（tid=4）・音声（tid=13）で絞り、各コンテンツページで
ライセンス名が CC0 であることを確認してから、音声ファイルの URL を拾う。
"""
from __future__ import annotations

import html
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

BASE = "https://opengameart.org"
UA = {"User-Agent": "Mozilla/5.0 (nenne-no-oto sound check)"}


def get(url: str) -> str:
    for attempt in range(3):
        req = urllib.request.Request(url, headers=UA)
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read().decode("utf-8", "replace")
        except Exception:
            if attempt == 2:
                raise
            time.sleep(4)
    return ""


def search(keys: str) -> list[str]:
    query = urllib.parse.urlencode({
        "keys": keys,
        "field_art_type_tid[]": "13",
        "field_art_licenses_tid[]": "4",
    })
    page = get(f"{BASE}/art-search-advanced?{query}")
    links = []
    for href in re.findall(r'href="(/content/[^"#?]+)"', page):
        if href not in links and "/content/faq" not in href:
            links.append(href)
    return links


def page_info(path: str) -> dict | None:
    page = get(BASE + path)
    licenses = set(re.findall(r"<div class='license-name'>([^<]+)</div>", page))
    if not any(name.strip().upper().startswith("CC0") for name in licenses):
        return None
    title = re.search(r"<title>([^<]+)</title>", page)
    files = re.findall(r"data-mp3-url='([^']+)'", page)
    zips = re.findall(r"href='(https://opengameart\.org/sites/default/files/[^']+\.(?:zip|ogg|wav|mp3|flac))'", page)
    body = re.search(r'<div class="field field-name-body.*?</div>', page, re.S)
    text = ""
    if body:
        text = re.sub(r"<[^>]+>", " ", body.group(0))
        text = " ".join(html.unescape(text).split())[:300]
    return {
        "path": path,
        "title": html.unescape(title.group(1)) if title else path,
        "licenses": sorted(licenses),
        "files": sorted(set(files) | set(zips)),
        "desc": text,
    }


def main() -> None:
    keys = sys.argv[1:] or ["rain"]
    out = Path("work-oga.json")
    import json
    store = json.loads(out.read_text()) if out.exists() else {}
    for key in keys:
        if key in store:
            continue
        links = search(key)[:6]
        rows = []
        for path in links:
            try:
                info = page_info(path)
            except Exception as exc:  # noqa: BLE001
                print(f"  ! {path}: {exc}", file=sys.stderr)
                continue
            if info:
                rows.append(info)
        store[key] = rows
        print(f"== {key}: {len(rows)}")
        for row in rows:
            print(f"   {row['title'][:70]} | {row['licenses']} | {len(row['files'])} files")
            print(f"      {row['desc'][:120]}")
            for f in row["files"][:3]:
                print(f"      {f}")
        out.write_text(json.dumps(store, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
