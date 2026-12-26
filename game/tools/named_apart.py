#!/usr/bin/env python3
"""서로 다른 적이 똑같은 별 모양(네 갈래 뒤 빗금 네 갈래)을 치던 것을 저마다의 모양으로 가른다(g1.3.924).

태엽을 감는 이: 네 갈래로 튀어 나간 태엽이 되감기며 둘레를 친다. 사슬을 먹은 자: 앞으로 토하고, 몸을 비틀어 뒤로 토한다.
때는 몸동작(nz_spring, qk_burst)의 두 번과 같다. named_fourth.py 다음, named_thrown.py 앞에 돌린다. 되풀이해 돌려도 같다."""
from __future__ import annotations

import json
import os
from pathlib import Path

BAL = Path(__file__).resolve().parent.parent / "data" / "balance.json"


def lines(t: float, length: float, width: float, dmg: float, lead: float, fx: str, angs: tuple[int, ...]) -> list[dict]:
    return [{"t": t, "lead": lead, "shape": "line", "length": length, "width": width, "dmg": dmg, "fx": fx, "ang": a} | ({"same": True} if i else {}) for i, a in enumerate(angs)]


def main() -> None:
    data = json.loads(BAL.read_text(encoding="utf8"))
    moves = data["named"]["moves"]
    spring, burst = moves["bw_spring"], moves["link_burst"]
    dmg = spring["strikes"][0]["dmg"]
    spring["strikes"] = lines(1.2, 13, 1.2, dmg, 0.9, "rush", (0, 90, 180, 270)) + [
        {"t": 2.0, "lead": 0.95, "shape": "ring", "r0": 2.4, "r": 5.4, "dmg": dmg, "fx": "chainsweep"}]
    dmg = burst["strikes"][0]["dmg"]
    burst["strikes"] = lines(1.2, 6.4, 1.1, dmg, 0.9, "chainlash", (0, -28, 28, -56, 56)) + [s | {"same": True} for s in lines(2.1, 5.5, 1.1, dmg, 0.85, "chainlash", (180, 140, 220, 100, 260))]   # 첫 갈래를 토한 몸 그대로: 등 뒤로 피한 이가 앞으로 돌아와야 한다
    tmp = BAL.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    os.replace(tmp, BAL)


if __name__ == "__main__":
    main()
