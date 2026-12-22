#!/usr/bin/env python3
"""파트별로 나뉜 데이터 시트 파일들의 연결을 검사한다(아무것도 안 바꿈).

    python3 tools/gdd/links.py 시트폴더/              # 끊긴 id와 낡은 참조 탭을 알려 줌
    python3 tools/gdd/links.py 시트폴더/ --out 고칠것.json  # 시트에 써 넣을 값도 적음

폴더에는 구글 드라이브 「데이터 시트」의 파일(00~09)을 xlsx로 받아 둔다.
  1. 탭연결의 줄마다 다른 탭을 가리키는 id가 끊기지 않았는지 본다.
  2. 숨긴 「참조_탭」(다른 파일 값의 사본)이 원본 탭과 같은지 본다.
참조 탭을 고치면 그 값을 쓰는 수식도 바뀐다. 고친 뒤 다시 받아 한 번 더 돌려야 끝이다.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from openpyxl.utils import get_column_letter

import book as B

LINKS = "탭연결"
# 두 곳 가운데 하나에만 있으면 되는 칸. (가리키는 탭, 가리키는 칸) → 더 볼 (탭, 칸)
ALSO = {
    ("지역", "id 또는 지도 id"): ("지역", "지도 id"),
    ("사람", "id 또는 인물설정 id"): ("인물설정", "id"),
}
# 지상 던전은 걸어 다니는 들판 지도에서도 들어간다.
ALSO_LINK = {("지상던전_이음", "출발 지도 id"): ("지도구역", "지도 id")}


def column(ws, name: str) -> list:
    head = [c.value for c in ws[1]]
    if name not in head:
        raise SystemExit(f"{ws.title} 탭에 「{name}」 칸이 없음")
    i = head.index(name)
    return [r[i] for r in ws.iter_rows(min_row=3, values_only=True) if r[i] not in (None, "")]


def check_links(tabs: dict) -> list[dict]:
    out = []
    for n, row in enumerate(tabs[LINKS].iter_rows(min_row=3, values_only=True), 3):
        if not row[0]:
            continue
        link, src, col, dst, key = row[:5]
        values = column(tabs[src], col)
        known = {B.norm(v) for v in column(tabs[dst], key.split(" 또는 ")[0])}
        for extra in (ALSO.get((dst, key)), ALSO_LINK.get((src, col))):
            if extra:
                known |= {B.norm(v) for v in column(tabs[extra[0]], extra[1])}
        broken = [v for v in values if B.norm(v) not in known]
        state = "아직 비어 있음" if not values else "끊김" if broken else "맞음"
        out.append({"row": n, "link": link, "from": f"{src}.{col}", "to": f"{dst}.{key}", "broken": broken,
                    "old": list(row[5:9]), "new": [len(values), len(broken), state, broken[0] if broken else ""]})
    return out


def check_refs(books: dict, tabs: dict) -> list[dict]:
    out = []
    for path, book in books.items():
        for ws in book.worksheets:
            if not ws.title.startswith(B.REF):
                continue
            src = tabs.get(ws.title[len(B.REF):])
            if src is None:
                raise SystemExit(f"{path.name}: {ws.title}의 원본 탭이 없음")
            for r in range(1, max(ws.max_row, src.max_row) + 1):
                for c in range(1, max(ws.max_column, src.max_column) + 1):
                    want, have = src.cell(r, c).value, ws.cell(r, c).value
                    if B.norm(want) != B.norm(have):
                        out.append({"file": path.name, "tab": ws.title, "cell": f"{get_column_letter(c)}{r}",
                                    "old": have, "new": "" if want is None else want})
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("xlsx", type=Path, nargs="+")
    ap.add_argument("--out", type=Path)
    a = ap.parse_args()
    books = B.load(a.xlsx)
    tabs = B.tabs(books)
    links = check_links(tabs)
    refs = check_refs(books, tabs)
    bad = [x for x in links if x["broken"]]
    stale = [x for x in links if [B.norm(v) for v in x["old"]] != [B.norm(v) for v in x["new"]]]
    print(f"탭 {len(tabs)} · 연결 {len(links)} · 끊긴 연결 {len(bad)} · 탭연결에 새로 적을 줄 {len(stale)} · 낡은 참조 칸 {len(refs)}")
    for x in bad:
        print(f"  {x['link']} {x['from']} → {x['to']}: {', '.join(map(str, x['broken'][:5]))}")
    for x in refs[:30]:
        print(f"  {x['file']} {x['tab']}!{x['cell']}: {x['old']!r} → {x['new']!r}")
    if len(refs) > 30:
        print(f"  … 그 밖에 {len(refs) - 30}칸")
    if a.out:
        a.out.write_text(json.dumps({"links": stale, "refs": refs}, ensure_ascii=False, indent=1, default=str) + "\n", encoding="utf-8")
    return 1 if bad or refs else 0


if __name__ == "__main__":
    sys.exit(main())
