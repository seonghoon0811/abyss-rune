#!/usr/bin/env python3
"""쏘고 던지고 뿌린다고 적힌 기술인데 화면에 날아가는 것이 없던 열여덟에 물건을 단다(g1.3.842).

쓰기: python3 tools/named_thrown.py (기술을 만드는 다른 named_*.py를 모두 돌린 뒤). 되풀이해 돌려도 같다.
판정의 때·모양·피해는 건드리지 않는다. 움직임(how)의 뜻은 src/view/toss_fx.gd 머리말."""
from __future__ import annotations

import json
from pathlib import Path

BAL = Path(__file__).resolve().parent.parent / "data" / "balance.json"


def shot(far: float, mesh: str = "shaft", size: float = 1.5, hold: float = 1.0) -> dict:
    """활과 쇠뇌에서 곧게 날아가 박히는 살."""
    return {"mesh": mesh, "how": "spear", "size": size, "lift": 1.35, "out": 0.6, "far": far, "hold": hold}


def pin(hold: float) -> dict:
    """겨눈 자리에 꽂혀, 장판이 남는 동안 서 있는 살."""
    return {"mesh": "shaft", "how": "spear", "size": 1.7, "lift": 1.5, "out": 0.5, "hold": hold}


SNARE = {"mesh": "noose", "how": "leash", "size": 1.0, "far": 10.0, "back": 0.42, "cord": True}
LOOP = {"how": "loop", "lift": 1.6, "cinch": 1.0, "cord": True}
FENCE = {"mesh": "nm_t_chainfence", "how": "rise", "size": 0.92, "row": 2, "straight": True, "hold": 1.7}
GLASS = {"mesh": "glass", "how": "arc", "size": 0.8, "flat": 1.25, "lift": 1.4, "hold": 3.0}


def spray(tone: str, hold: float) -> dict:
    return {"how": "spray", "tone": tone, "lift": 0.9, "out": 0.7, "hold": hold}


# 기술 → {판정 번호: 물건}, "*" = 모든 판정
THROWN = {
    "bw_pair": {"*": shot(14.5)}, "oth_heel": {"*": shot(10.5)},
    "bw_count": {0: shot(15.5), 1: shot(15.5), 2: shot(15.5), 3: shot(15.5, size=2.1)}, "lian_gap": {"*": shot(9.6)}, "bw_nock": {"*": pin(2.0)},
    "ned_step": {"*": shot(13.5)}, "ned_interest": {0: shot(13.5), 1: shot(13.5, size=2.2)}, "ned_long": {"*": shot(17.5, size=2.0)}, "ned_pin": {"*": pin(2.5)},
    "hunt_arrow": {0: {**shot(11.5, "nm_t_crysarrow", 1.5, 1.4), "upright": True}}, "hunt_bow": {1: {**shot(10.5, "nm_t_crysarrow", 1.5), "upright": True}},
    "gard_snare": {"*": SNARE}, "gard_fence": {"*": FENCE}, "link_noose": {0: LOOP},
    "elda_glass": {"*": GLASS}, "deed_pages": {"*": shot(11.0, "pages", 1.25, 0.7)},
    "madin_ash": {0: spray("ash", 2.0)}, "gnaw_spade": {"*": spray("earth", 0.9)},
}


def main() -> None:
    bal = json.loads(BAL.read_text())
    moves = bal["named"]["moves"]
    for name, gear in THROWN.items():
        strikes = moves[name]["strikes"]
        for i, st in enumerate(strikes):
            toss = gear.get(i, gear.get("*"))
            if toss is not None:
                st["toss"] = dict(toss)
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
