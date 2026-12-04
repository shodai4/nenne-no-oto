#!/usr/bin/env python3
"""候補の hq mp3（試聴用）を sound-src2 に落とす。

使い方: python3 scripts/fs_fetch.py <キー> <id> [<id> ...]
       候補の対応表は work-cc0-candidates.json（fs_search.py の出力）。
"""
from __future__ import annotations

import json
import sys
import urllib.request
from pathlib import Path

UA = {"User-Agent": "Mozilla/5.0 (nenne-no-oto build)"}
OUT = Path("/workspace/sound-src2")


def main() -> None:
    store = json.loads(Path("work-cc0-candidates.json").read_text())
    key = sys.argv[1]
    wanted = sys.argv[2:]
    rows = {r["id"]: r for r in store[key] if isinstance(r, dict) and "id" in r}
    OUT.mkdir(parents=True, exist_ok=True)
    for sid in wanted:
        row = rows[sid]
        dest = OUT / f"{key}-{sid}-{row['user'].split('%')[0]}.mp3"
        if dest.exists():
            print("skip", dest.name)
            continue
        req = urllib.request.Request(row["preview"], headers=UA)
        data = urllib.request.urlopen(req, timeout=120).read()
        dest.write_bytes(data)
        print(f"ok {dest.name} {len(data)//1024}KB  {row['title'][:50]}")


if __name__ == "__main__":
    main()
