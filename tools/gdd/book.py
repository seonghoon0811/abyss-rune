"""파트별로 나뉜 데이터 시트(xlsx 여러 개)를 한 묶음처럼 읽는다."""
from __future__ import annotations

from pathlib import Path

from openpyxl import load_workbook

REF = "참조_"  # 다른 파일 값의 사본. 원본이 아니다.
HOME = "처음"  # 파일마다 있는 안내 탭.


def load(paths: list[Path]) -> dict:
    """파일이나 폴더를 받아 {경로: 통합 문서}. 수식은 셈한 값으로 읽는다."""
    files = [f for p in paths for f in (sorted(p.glob("*.xlsx")) if p.is_dir() else [p])]
    if not files:
        raise SystemExit("xlsx 파일이 없음")
    return {f: load_workbook(f, data_only=True) for f in files}


def tabs(books: dict) -> dict:
    """{탭 이름: 탭}. 참조 탭과 안내 탭은 빼고, 같은 이름이 두 파일에 있으면 멈춘다."""
    out: dict = {}
    for path, book in books.items():
        for ws in book.worksheets:
            if ws.title.startswith(REF) or ws.title == HOME:
                continue
            if ws.title in out:
                raise SystemExit(f"「{ws.title}」 탭이 두 파일에 있음({path.name})")
            out[ws.title] = ws
    return out


def norm(value):
    """견줄 때 쓰는 값. 빈칸은 모두 같고 숫자는 셋째 자리까지 본다."""
    if value is None or value == "":
        return ""
    try:
        return round(float(value), 3)
    except (TypeError, ValueError):
        return str(value).strip()
