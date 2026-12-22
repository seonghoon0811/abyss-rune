#!/usr/bin/env python3
"""구글 시트(xlsx로 받은 것)와 게임 데이터(game/data/*.json)를 맞춘다.

    python3 tools/gdd/sync.py 시트.xlsx            # 다른 곳만 알려 줌(아무것도 안 바꿈)
    python3 tools/gdd/sync.py 시트.xlsx --apply    # 시트에서 바뀐 값을 게임 데이터에 넣음
    python3 tools/gdd/sync.py 시트.xlsx --mark     # 지금 상태를 '마지막으로 맞춘 값'으로 적음

원본 규칙: 시트가 기획 원본. 마지막으로 맞춘 값(last_sync.json)과 견주어
  시트만 바뀜 → 게임에 넣음 · 게임만 바뀜 → 시트에 옮길 목록 · 둘 다 바뀜 → 시트 값을 쓰고 따로 알림.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from openpyxl import load_workbook

import paths as P

BASE = Path(__file__).with_name("last_sync.json")
ADDR = "게임 위치"


def read_sheet(xlsx: Path) -> dict[str, tuple[str, object]]:
    """주소 → (탭!칸, 시트 값). 2행 머리글이 #으로 시작하는 칸과 주소 없는 줄은 뺀다."""
    out: dict[str, tuple[str, object]] = {}
    book = load_workbook(xlsx, data_only=True)
    for ws in book.worksheets:
        names = [c.value for c in ws[1]]
        keys = [c.value for c in ws[2]] if ws.max_row >= 2 else []
        if ADDR not in names:
            continue
        addr_col = names.index(ADDR)
        for row in ws.iter_rows(min_row=3):
            addr = row[addr_col].value
            if not addr or ":" not in str(addr):
                continue
            for cell, key in zip(row, keys):
                if not key or str(key).startswith("#"):
                    continue
                full = str(addr) if key == "=" else f"{addr}.{key}"
                where = f"{ws.title}!{cell.coordinate}"
                if full in out and not P.same(out[full][1], cell.value):
                    raise SystemExit(f"같은 값이 두 칸에 다르게 적힘: {out[full][0]} / {where} ({full})")
                out[full] = (where, cell.value)
    return out


def compare(sheet: dict, files: dict, base: dict) -> dict[str, list]:
    res: dict[str, list] = {"sheet": [], "game": [], "both": [], "blank": [], "bad": [], "absent": [], "seen": []}
    for addr, (where, cell) in sheet.items():
        tag, path = addr.split(":", 1)
        if tag not in files:
            fp = P.file_path(tag)
            files[tag] = json.loads(fp.read_text(encoding="utf-8")) if fp.exists() else P.MISSING
        root = files[tag]
        game = P.MISSING if root is P.MISSING else P.get(root, path)
        if game is P.MISSING:
            if cell is not None:
                parent = path.rpartition(".")[0]
                known = root is not P.MISSING and parent and isinstance(P.get(root, parent), dict)
                res["bad" if known else "absent"].append((addr, where, cell, "게임에 없는 칸"))
            continue
        if cell is None:
            if game not in ("", None):
                res["blank"].append((addr, where, None, game))
            continue
        try:
            value = P.from_cell(cell, game)
        except (ValueError, TypeError) as err:
            res["bad"].append((addr, where, cell, str(err)))
            continue
        res["seen"].append(addr)
        if P.same(value, game):
            continue
        old = base.get(addr, P.MISSING)
        if old is not P.MISSING and P.same(old, value):
            res["game"].append((addr, where, value, game))
        elif old is not P.MISSING and P.same(old, game):
            res["sheet"].append((addr, where, value, game))
        else:
            res["both"].append((addr, where, value, game))
    return res


TITLE = {
    "sheet": "시트에서 바뀜 → 게임에 넣을 것",
    "game": "게임에서 바뀜 → 시트에 옮길 것",
    "both": "양쪽 다 바뀜(또는 맞춘 기록 없음) → 시트 값을 씀",
    "blank": "시트가 비어 있음(게임 값은 그대로 둠)",
    "bad": "넣을 수 없는 값",
}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("xlsx", type=Path)
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--mark", action="store_true")
    a = ap.parse_args()
    base = json.loads(BASE.read_text(encoding="utf-8")) if BASE.exists() else {}
    sheet = read_sheet(a.xlsx)
    files: dict = {}
    res = compare(sheet, files, base)
    print(f"견준 칸 {len(res['seen'])} · 아직 게임에 없는 칸(합치기 전) {len(res['absent'])}")
    for kind, title in TITLE.items():
        if res[kind]:
            print(f"\n[{title}] {len(res[kind])}")
            for addr, where, cell, game in res[kind]:
                print(f"  {where}  {addr}: 시트 {cell!r} / 게임 {game!r}")
    if a.apply:
        if res["bad"]:
            print("\n넣을 수 없는 값이 있어 아무것도 바꾸지 않음.")
            return 1
        todo = res["sheet"] + res["both"]
        touched = {addr.split(":", 1)[0] for addr, *_ in todo}
        text = {tag: P.file_path(tag).read_text(encoding="utf-8") for tag in touched}
        for addr, _where, value, _game in todo:
            tag, path = addr.split(":", 1)
            text[tag] = P.replace_text(text[tag], path, value)
        for tag in touched:
            files[tag] = json.loads(text[tag])
            P.file_path(tag).write_text(text[tag], encoding="utf-8")
        print(f"\n게임 데이터에 넣음: {len(todo)}칸 ({', '.join(sorted(touched)) or '없음'})")
    if a.mark:
        left = [k for k in ("sheet", "game", "both", "bad") if res[k]]
        if left and not a.apply:
            print("\n아직 다른 칸이 있어 맞춘 기록을 적지 않음.")
            return 1
        marks = {}
        for addr in sheet:
            tag, path = addr.split(":", 1)
            value = P.MISSING if files[tag] is P.MISSING else P.get(files[tag], path)
            if value is not P.MISSING:
                marks[addr] = value
        for addr, _where, cell, _game in res["game"]:
            marks[addr] = cell
        BASE.write_text(json.dumps(marks, ensure_ascii=False, indent=0, sort_keys=True) + "\n", encoding="utf-8")
        print(f"\n맞춘 기록 {len(marks)}칸 적음")
    return 1 if res["bad"] else 0


if __name__ == "__main__":
    sys.exit(main())
