#!/usr/bin/env python3
"""Freesound から CC0（Creative Commons 0）の実録音を探す。

- 検索はライセンスを CC0 に絞る（`f=license:"Creative Commons 0"`）。
- 各サウンドのページで、ライセンスのリンクが
  creativecommons.org/publicdomain/zero/1.0/ であることを確認する。
- 確認できたものだけ、試聴用の hq mp3 の URL を候補として書き出す。

使い方: python3 scripts/fs_search.py <キー> [<キー> ...]
       結果は work-cc0-candidates.json（キーごとの候補リスト）に追記。
"""
from __future__ import annotations

import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

UA = {
    "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
                  "(KHTML, like Gecko) Chrome/120 Safari/537.36"
}
CC0_URL = "creativecommons.org/publicdomain/zero/1.0/"
OUT = Path("work-cc0-candidates.json")


def get(url: str, tries: int = 3) -> str:
    for attempt in range(tries):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read().decode("utf-8", "replace")
        except Exception:
            if attempt == tries - 1:
                raise
            time.sleep(3 * (attempt + 1))
    return ""


def search(query: str, limit: int = 20) -> list[tuple[str, str]]:
    params = {
        "q": query,
        "f": 'license:"Creative Commons 0"',
        "s": "score",
    }
    html = get("https://freesound.org/search/?" + urllib.parse.urlencode(params))
    found = []
    seen = set()
    # 検索結果の各行: /people/<user>/sounds/<id>/
    for user, sid in re.findall(r'href="/people/([^/"]+)/sounds/(\d+)/?"', html):
        if sid in seen:
            continue
        seen.add(sid)
        found.append((user, sid))
        if len(found) >= limit:
            break
    return found


def clean(html: str) -> str:
    text = re.sub(r"<[^>]+>", " ", html)
    return " ".join(html_text_unescape(text).split())


def html_text_unescape(text: str) -> str:
    import html as h

    return h.unescape(text)


def page_info(user: str, sid: str) -> dict | None:
    url = f"https://freesound.org/people/{user}/sounds/{sid}/"
    body = get(url)
    if CC0_URL not in body:
        return None
    title_m = re.search(r"<title>Freesound - (.*?)</title>", body, re.S)
    title = clean(title_m.group(1)) if title_m else sid
    hq = re.findall(r"https://cdn\.freesound\.org/previews/[^\"']+-hq\.mp3", body)
    if not hq:
        return None
    # 長さ・サンプルレート・ファイルサイズ・説明・タグ
    dur = re.search(r"([0-9.]+)\s*seconds?", body)
    rate = re.search(r"samplerate[^0-9]{0,40}(\d{4,6})", body, re.I)
    size = re.search(r"filesize[^0-9]{0,40}([0-9.]+)\s*(KB|MB)", body, re.I)
    desc_m = re.search(r'id="soundDescriptionSection".*?<p[^>]*>(.*?)</p>', body, re.S)
    tags = sorted(set(re.findall(r'href="/browse/tags/([^/"]+)/"', body)))
    return {
        "id": sid,
        "user": user,
        "title": title,
        "page": url,
        "license": "CC0",
        "license_url": "https://" + CC0_URL,
        "preview": hq[0],
        "seconds_hint": dur.group(1) if dur else "",
        "samplerate_hint": rate.group(1) if rate else "",
        "size_hint": (size.group(1) + size.group(2)) if size else "",
        "description": clean(desc_m.group(1))[:300] if desc_m else "",
        "tags": [t for t in tags if len(t) < 24][:14],
    }


def main() -> None:
    keys = sys.argv[1:]
    store = json.loads(OUT.read_text()) if OUT.exists() else {}
    for key in keys:
        queries = [key]
        rows = []
        for query in queries[:2]:
            try:
                hits = search(query)
            except Exception as exc:  # noqa: BLE001
                print(f"  ! search {key}: {exc}", file=sys.stderr)
                continue
            for user, sid in hits[:12]:
                if any(r["id"] == sid for r in rows):
                    continue
                time.sleep(1.2)
                try:
                    info = page_info(user, sid)
                except Exception as exc:  # noqa: BLE001
                    print(f"  ! page {sid}: {exc}", file=sys.stderr)
                    continue
                if info:
                    rows.append(info)
        store[key] = rows
        print(f"== {key}: {len(rows)}")
        for row in rows:
            print(f"   [{row['id']}] {row['title'][:64]}")
            print(f"        {row['seconds_hint']}s {row['size_hint']} | {row['description'][:90]}")
        OUT.write_text(json.dumps(store, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"saved {OUT}")


if __name__ == "__main__":
    main()
