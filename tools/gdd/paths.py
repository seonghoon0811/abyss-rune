"""시트 칸 ↔ 게임 데이터 자리 이름(주소) 규칙.

주소 = "<파일>:<점 경로>" (예: balance:enemies.husk.hp). 경로 토막이 숫자면 목록의 몇 번째,
"@이름"이면 목록에서 id가 그 이름인 것(예: world:nodes.@r1, maps/field_01:zones.@z5).
"""
from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "game" / "data"
MISSING = object()


def file_path(tag: str) -> Path:
    path = (DATA / f"{tag}.json").resolve()
    if DATA.resolve() not in path.parents:
        raise ValueError(f"게임 데이터 폴더 밖의 파일: {tag}")
    return path


def step(node: Any, part: str) -> Any:
    if isinstance(node, dict):
        return node.get(part, MISSING)
    if isinstance(node, list):
        if part.startswith("@"):
            return next((x for x in node if isinstance(x, dict) and x.get("id") == part[1:]), MISSING)
        if part.isdigit() and int(part) < len(node):
            return node[int(part)]
    return MISSING


def get(root: Any, path: str) -> Any:
    node = root
    for part in path.split("."):
        node = step(node, part)
        if node is MISSING:
            return MISSING
    return node


def _skip(text: str, i: int) -> int:
    while text[i] in " \t\r\n":
        i += 1
    return i


def _children(text: str, i: int):
    """i에서 시작하는 묶음의 (이름 또는 번호, 값 시작, 값 끝)을 차례로 낸다."""
    dec = json.JSONDecoder()
    close = "}" if text[i] == "{" else "]"
    is_map, n = text[i] == "{", 0
    i = _skip(text, i + 1)
    while text[i] != close:
        key: Any = n
        if is_map:
            key, i = dec.raw_decode(text, i)
            i = _skip(text, _skip(text, i) + 1)
        _value, end = dec.raw_decode(text, i)
        yield key, i, end
        n += 1
        i = _skip(text, end)
        if text[i] == ",":
            i = _skip(text, i + 1)


def replace_text(text: str, path: str, value: Any) -> str:
    """파일 글에서 그 값 자리만 갈아 끼운다(줄바꿈·들여쓰기·다른 값은 그대로)."""
    start, end = _skip(text, 0), len(text)
    for part in path.split("."):
        if text[start] not in "{[":
            raise KeyError(path)
        for key, lo, hi in _children(text, start):
            if part.startswith("@"):
                item = json.loads(text[lo:hi])
                hit = isinstance(item, dict) and item.get("id") == part[1:]
            else:
                hit = str(key) == part
            if hit:
                start, end = lo, hi
                break
        else:
            raise KeyError(path)
    return text[:start] + json.dumps(value, ensure_ascii=False) + text[end:]


def to_cell(value: Any) -> Any:
    if value is MISSING or value is None:
        return None
    if isinstance(value, (list, dict)):
        return json.dumps(value, ensure_ascii=False)
    return value


def from_cell(cell: Any, old: Any) -> Any:
    """시트 값을 게임 데이터의 원래 꼴(참거짓·정수·소수·글·목록)로 되돌린다."""
    if isinstance(old, (list, dict)):
        value = json.loads(str(cell))
        if type(value) is not type(old):
            raise ValueError(f"{cell!r}: {type(old).__name__} 꼴이 아님")
        return value
    if isinstance(old, bool):
        if isinstance(cell, bool):
            return cell
        if str(cell).strip().upper() in ("TRUE", "FALSE"):
            return str(cell).strip().upper() == "TRUE"
        raise ValueError(f"{cell!r}: TRUE/FALSE가 아님")
    if isinstance(old, (int, float)):
        if isinstance(cell, bool):
            raise ValueError(f"{cell!r}: 숫자가 아님")
        num = float(cell)
        return int(num) if num.is_integer() and isinstance(old, int) else num
    if isinstance(old, str):
        return str(int(cell)) if isinstance(cell, float) and cell.is_integer() else str(cell)
    if isinstance(cell, float) and cell.is_integer():
        return int(cell)
    return cell


def same(a: Any, b: Any) -> bool:
    if isinstance(a, bool) != isinstance(b, bool):
        return False
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return abs(a - b) < 1e-9
    return a == b
