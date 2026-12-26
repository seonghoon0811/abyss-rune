#!/usr/bin/env python3
"""사슬 왕 가르드(2막 메인 「사슬 왕의 장부」)를 balance.json named에 넣는다. 되풀이해 돌려도 같다.

  python3 tools/named_chain.py       # game 폴더에서. 그다음 named_builds.py · anim/named_anims.py
동작 = tools/anim/chain_clips.gd, 머리·장대·등짐 = tools/assets/named_gear_g.py. 판정의 때는 그 동작이 닿는 순간과 같다.
wards = 묶인 사람을 앞세우는 규칙: 장부의 방에 선 사슬 말뚝(표식 gard_post_*)이 하나 남을 때마다 가르드가 받는 피해가 k만큼 줄어든다."""
import json

from named_cast import BAL
from named_wanderers import fan, line, move, ring, spot

LASH = "chainlash"
CHAIN = dict(linger=1.7, tick=0.5)


def fence(t, sides):
    return [line(t, 12.0, 1.3, 0.8, 1.0, "crack", side=x, **CHAIN) for x in sides]


MOVES = {
    "gard_whip": move("사슬 후려치기", "gd_whip", 2.6, (0, 6), 3, 5, 5.0, [fan(0.95, 6.0, 150, 0.9, 0.85, LASH, ang=-42), fan(1.75, 6.4, 150, 1.0, 0.8, LASH, ang=42)], lunges=[(0.8, 0.95, 0.8), (1.58, 1.75, 1.2)]),
    "gard_tag": move("값표 박기", "gd_tag", 2.3, (0, 4.6), 3, 6, 6.0, [line(1.1, 5.2, 1.7, 1.3, 0.9, "slam"), spot(1.45, 2.2, 0.5, 0.8, "erupt", at=3.6, linger=2.2, tick=0.5)], lunges=[(0.92, 1.1, 1.6)]),
    "gard_snare": move("올가미 던지기", "gd_snare", 2.7, (3, 11), 3, 7, 6.0, [line(0.95, 11.0, 1.2, 0.6, 0.82, LASH, ang=-9, snare=1.3), line(1.45, 11.0, 1.2, 0.6, 0.8, LASH, ang=9, aim="player", snare=1.3), line(1.95, 12.0, 1.4, 0.9, 0.85, LASH, aim="player", snare=1.6)]),
    "gard_price": move("값 부르기", "gd_price", 3.3, (2, 14), 2, 9, 3.0, [spot(1.0 + 0.5 * i, 1.7, 0.7, 0.95, "ring", on="player") for i in range(3)] + [spot(2.5, 2.6, 1.1, 0.95, "slam", on="player")]),
    "gard_fence": move("사슬 울 세우기", "gd_fence", 3.1, (0, 13), 2, 12, 3.0, fence(1.2, (-6.4, -3.9, -1.4, 5.6)) + fence(2.2, (-5.6, 1.4, 3.9, 6.4))),
    "gard_ledger": move("장부 덮기", "gd_ledger", 3.9, (0, 99), 2, 13, 2.0, [ring(1.2, 3.4, 8.0, 1.0, 1.0), spot(2.1, 3.6, 1.2, 0.85, "slam"), ring(3.0, 3.4, 8.6, 1.1, 0.9)]),
}
MOVES["gard_ledger"]["phase"] = 2
MOVES["gard_ledger"]["first_cd"] = 1.0

POSTS = ["gard_post_1", "gard_post_2", "gard_post_3", "gard_post_4"]
FOES = {
    "gard": {
        "name": "사슬 왕 가르드", "kind": "slaver", "tier": "mid", "moves": list(MOVES), "relic": "chaindrum", "scale": 1.56, "tint": [1.0, 0.86, 0.7], "hp_k": 0.62,
        "wards": {"posts": POSTS, "k": 0.17},
        "lines": {"spot": "앞에 세워! 저놈이 못 치게 물건들부터 앞에 세워!", "ward": "저거 하나가 룬 세 개야! 도로 잡아 와!", "half": "이 장부 한 권이면 천이백 명이 내 거야. 너도 적어 주마!", "death": "발소리도 없는 손님이었어. 사슬 놓는 법을 그냥 가르쳐 주더라고… 그때 알아봤어야…"},
        "no_crown": True,
    },
}


def main():
    bal = json.loads(BAL.read_text())
    nd = bal["named"]
    nd["moves"].update(MOVES)
    for k, v in FOES.items():
        old = nd["foes"].get(k, {})
        nd["foes"][k] = {q: x for q, x in old.items() if q in ("manner", "gaits", "anims", "build", "cap", "held", "heart", "relic_fit")} | v
    bal["interact"]["break_hits"]["post"] = 5
    bal["interact"]["block_r"]["post"] = 0.45
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
