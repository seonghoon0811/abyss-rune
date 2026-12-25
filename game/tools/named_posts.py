#!/usr/bin/env python3
"""이름만 빌려 서 있던 자리의 이름 있는 적과 그 기술·규칙을 balance.json named에 넣는다(g1.3.750).

  python3 tools/named_posts.py        # game 폴더에서. 되풀이해 돌려도 같다. named_lands.py 다음(그것이 규칙 표를 새로 쓴다), anim/named_anims.py 앞
지도 표식의 이름과 다른 「번호를 부르는 파수병」·「엘다」가 서 있던 자리를 표식에 적힌 바로 그 적으로 채운다.
동작 = tools/anim/post_clips.gd(판정 때와 닿는 때가 같다), 쓴 것·든 것·진 것 = tools/assets/named_gear_l.py, 소리 = tools/audio/r_post.py,
규칙 = src/sim/foe_rules.gd. 서는 곳은 지도 표식의 mobs(tools/maps/*_maps.py).
"""
import json

from named_cast import BAL
from named_wanderers import arc, fan, line, move, ring, spot

WEIGHT = "nm_t_counter"
DISH = "nm_t_lampdish"
OIL = dict(slow=0.25)                       # 부은 기름: 다치기보다 발이 미끄럽다
BURN = dict(linger=2.0, tick=0.5)
FALL = dict(how="drop", y=0.0, upright=True)


def weights(t, spots, r=1.9, dmg=0.8):
    """승강로 천장에서 한꺼번에 떨어지는 균형추. spots = (앞으로 m, 각)."""
    return [spot(t, r, dmg, 1.0, at=a, ang=g, toss=arc(WEIGHT, 1.0, 0.7, **FALL)) for a, g in spots]


MOVES = {
    # 하층 승강로 파수병: 승강기의 줄을 쥐고 있다. 줄에 달린 균형추를 휘두르고, 줄을 놓아 위의 추를 떨군다
    "lift_swing": move("균형추 후리기", "vw_swing", 3.3, (0, 6), 3, 5, 3.0, [fan(1.0, 4.8, 120, 0.7, 0.85, ang=-32), fan(1.75, 4.8, 120, 0.7, 0.85, ang=32), line(2.5, 5.6, 1.8, 1.1, 0.85, "slam")], [(0.1, 0.75, "in", 1.2), (1.2, 1.55, "in", 0.8), (1.95, 2.3, "in", 1.0)]),
    "lift_drop": move("줄 놓아 떨구기", "vw_drop", 3.4, (0, 13), 3, 8, 2.0, [spot(t, r, d, 0.95, on="player", toss=arc(WEIGHT, z, 0.7, **FALL)) for t, r, d, z in ((1.3, 1.8, 0.7, 0.9), (1.9, 1.8, 0.7, 0.9), (2.6, 2.6, 1.1, 1.3))]),
    "lift_toll": move("통행세 함 들이밀기", "vw_toll", 2.7, (0, 8), 3, 6, 3.0, [line(1.15, 6.0, 2.0, 0.8, 0.85, "rush"), spot(1.95, 2.4, 1.0, 0.85, at=1.8)], lunges=[(0.92, 1.15, 3.0), (1.72, 1.95, 0.8)]),
    "lift_sink": move("승강대 내려앉히기", "vw_sink", 3.0, (0, 99), 2, 11, 2.0, [spot(1.3, 3.4, 1.0, 0.95), ring(2.15, 3.4, 7.0, 0.8, 0.9)], [(0.1, 0.8, "in", 1.4)]),
    "lift_rows": move("매단 추 모두 풀기", "vw_rows", 3.6, (0, 99), 3, 14, 2.0, weights(1.4, ((3.4, -60), (3.4, 0), (3.4, 60), (6.6, -28), (6.6, 28))) + [s | {"same": True} for s in weights(2.4, ((3.4, -30), (3.4, 30), (6.6, -56), (6.6, 0), (6.6, 56)))]) | {"phase": 2},
    # 등잔에 기름을 붓는 파수병: 먼저 기름을 긋고, 그은 자리에 불을 붙인다. 기름 자리만 벗어나면 불은 닿지 않는다
    "oil_line": move("기름 긋고 불붙이기", "oq_line", 3.4, (0, 10), 3, 6, 3.0, [line(t, 9.0, 1.5, 0.25, 0.85, "splash", ang=a, **({"same": True} if t > 1.0 else {}), **OIL) for t, a in ((1.0, -24), (1.4, 24))] + [line(2.35, 9.0, 1.7, 0.9, 0.9, "erupt", ang=a, same=True, **BURN) for a in (-24, 24)], [(0.1, 0.72, "in", 1.2)]),
    "oil_swing": move("기름통 후려치기", "oq_swing", 2.7, (0, 5), 3, 5, 4.0, [fan(0.95, 4.4, 115, 0.7, 0.8, ang=24), fan(1.7, 4.6, 115, 0.8, 0.8, ang=-24)], [(0.1, 0.7, "in", 1.3), (1.15, 1.5, "in", 0.9)]),
    "oil_dish": move("켜진 등잔 던지기", "oq_dish", 3.1, (2, 13), 3, 7, 4.0, [spot(1.05 + 0.6 * i, 1.7, 0.6, 0.9, "erupt", on="player", scatter=1.2 * (i % 2), toss=arc(DISH, 1.0, 0.3, lift=1.3), **BURN) for i in range(3)], [(1.2, 1.5, "out", 1.0), (1.8, 2.1, "out", 1.0)]),
    "oil_moat": move("둘레에 부어 태우기", "oq_moat", 3.6, (0, 99), 2, 12, 2.0, [ring(1.3, 2.6, 5.2, 0.25, 0.95) | {"fx": "splash"} | OIL, ring(2.35, 2.6, 5.2, 1.0, 0.9) | {"fx": "erupt"} | BURN]),
    "oil_cross": move("네 갈래로 부어 태우기", "oq_cross", 4.4, (0, 99), 3, 14, 2.0, [line(1.3, 8.5, 1.5, 0.25, 0.95, "splash", ang=a, **OIL) for a in (0, 90, 180, 270)] + [line(2.3, 8.5, 1.7, 0.9, 0.9, "erupt", ang=a, same=True, **BURN) for a in (0, 90, 180, 270)] + [line(3.3, 8.5, 1.7, 0.9, 0.95, "erupt", ang=a, same=True) for a in (45, 135, 225, 315)], [(0.1, 0.8, "in", 1.4)]) | {"phase": 2},
    # 명령을 기다리는 기관: 앞면·옆면·네 방향, 규격대로만 친다. 몸은 흔들리지 않고 판정은 늘 반듯하다
    "order_stamp": move("규격대로 세 번 찍기", "cq_stamp", 3.4, (0, 7), 3, 5, 3.0, [spot(1.1, 1.9, 0.7, 0.85, at=3.0, side=-1.9), spot(1.75, 1.9, 0.7, 0.85, at=3.0, side=1.9, same=True), spot(2.5, 2.7, 1.1, 0.85, at=3.0)], [(0.1, 0.8, "in", 1.2)]),
    "order_vent": move("양옆으로 김 빼기", "cq_vent", 3.0, (0, 6), 3, 7, 1.5, [fan(1.2, 5.6, 110, 0.8, 0.9, "erupt", ang=a) for a in (-90, 90)] + [fan(2.1, 5.6, 80, 0.8, 0.9, "erupt", ang=a, same=True) for a in (0, 180)], [(0.1, 0.8, "in", 1.5)]),
    "order_align": move("네 방향 맞추기", "cq_align", 3.3, (0, 99), 2, 10, 2.0, [line(1.3, 9.0, 1.6, 0.8, 0.95, "crack", ang=a) for a in (0, 90, 180, 270)] + [line(2.25, 9.0, 1.6, 0.8, 0.9, "crack", ang=a, same=True) for a in (45, 135, 225, 315)], [(0.1, 0.8, "in", 1.2)]),
    "order_go": move("명령 받음", "cq_go", 2.9, (0, 12), 3, 8, 5.0, [line(1.6, 9.0, 1.9, 1.1, 0.95, "rush"), spot(2.05, 2.4, 0.7, 0.85, at=1.2, same=True)], lunges=[(1.36, 1.6, 4.6)]),
    "order_again": move("같은 명령 되풀이", "cq_again", 4.2, (0, 99), 3, 14, 2.0, [spot(round(1.2 + 0.45 * i, 2), 2.3, 0.7, 0.9, at=3.2, ang=a, **({"same": True} if i else {})) for i, a in enumerate((0, 90, 180, 270))] + [ring(3.3, 2.4, 7.0, 0.9, 0.95)]) | {"phase": 2},
}


def seq(first, second, opener):
    return {"gap": [1.0, 1.8], "phases": [{"at": 1.0, "name": "", "bar": first}, {"at": 0.5, "name": "", "open": opener, "gap": [0.8, 1.4], "bar": second}]}


FOES = {
    "post_lift": {
        "name": "하층 승강로 파수병", "relic": "tollchest", "kind": "warden", "tier": "named", "body": "foe_seven", "moves": ["lift_swing", "lift_drop", "lift_toll", "lift_sink", "lift_rows"], "tint": [0.74, 0.76, 0.70],
        "build": {"wide": 1.16, "tall": 1.04, "chest": 1.18, "belly": 1.06, "hunch": 8, "shoulder": 0.07, "skull": 0.9}, "cap": "sheave", "held": "counter", "scale": 1.34, "relic_fit": [0.0, 0.0, 0.84], "hp_k": 1.0,
        "lines": {"spot": "내려가는 값. 함에 넣어라. 없으면 몸으로 낸다.", "half": "줄을 놓는다. 밑에 선 자는 알아서 비켜라.", "death": "추가… 가볍다. 누가 내린… 거지."},
        "seq": seq([[["lift_swing", 1]], [["lift_drop", 1]], [["lift_toll", 1]], [["lift_sink", 1], ["lift_swing", 1]]], [[["lift_drop", 1]], [["lift_swing", 1], ["lift_toll", 1]], [["lift_sink", 1]], [["lift_rows", 1], ["lift_toll", 1]]], "lift_rows"),
    },
    "post_oil": {
        "name": "등잔에 기름을 붓는 파수병", "relic": "oiljars", "kind": "warden", "tier": "named", "body": "foe_seven", "moves": ["oil_line", "oil_swing", "oil_dish", "oil_moat", "oil_cross"], "tint": [0.80, 0.70, 0.56],
        "build": {"wide": 0.96, "tall": 1.14, "chest": 1.0, "hunch": 2, "chin": -6, "shoulder": 0.0, "skull": 0.94}, "cap": "wickdish", "held": "oilcan", "scale": 1.34, "relic_fit": [0.0, 0.0, 0.86], "hp_k": 0.95,
        "lines": {"spot": "꺼진 등이 하나 더 있군. 기름을 부어 주마.", "half": "모자라. 여기까지 다 적셔야 켜진다.", "death": "불이… 옮겨붙지 않게… 뚜껑을…"},
        "seq": seq([[["oil_line", 1]], [["oil_swing", 1]], [["oil_dish", 1]], [["oil_moat", 1], ["oil_line", 1]]], [[["oil_line", 1], ["oil_dish", 1]], [["oil_swing", 1]], [["oil_moat", 1]], [["oil_cross", 1], ["oil_swing", 1]]], "oil_cross"),
    },
    "post_order": {
        "name": "명령을 기다리는 기관", "relic": "ordertape", "kind": "warden", "tier": "named", "body": "foe_seven", "moves": ["order_stamp", "order_vent", "order_align", "order_go", "order_again"], "tint": [0.66, 0.72, 0.78],
        "build": {"wide": 1.22, "tall": 1.08, "chest": 1.26, "belly": 0.96, "hunch": -6, "shoulder": 0.09, "shrug": 0.03, "skull": 0.84}, "cap": "dialface", "held": "press", "scale": 1.36, "relic_fit": [0.0, 0.0, 0.88], "hp_k": 1.05,
        "lines": {"spot": "명령 없음. 출입자 있음. 마지막 명령을 다시 따른다.", "half": "명령 없음. 같은 일을 되풀이한다.", "death": "명령… 받지 못함. 대기를… 계속…"},
        "seq": seq([[["order_stamp", 1]], [["order_vent", 1]], [["order_go", 1]], [["order_align", 1], ["order_stamp", 1]]], [[["order_go", 1]], [["order_align", 1], ["order_vent", 1]], [["order_stamp", 1]], [["order_again", 1], ["order_go", 1]]], "order_again"),
    },
}

HEARTS = {
    "post_lift": ["chain", "spine_03", [0.0, 1.46, 0.31], [45, 0], 0.16],
    "post_oil": ["lamp", "spine_03", [0.0, 1.46, 0.30], [45, 0], 0.16],
    "post_order": ["echo", "spine_03", [0.0, 1.48, 0.33], [45, 0], 0.17],
}

RULES = {
    # 떨굴 줄을 쥔 동안(moves) 체력의 share만큼 맞으면 줄을 놓친다: 남은 추는 제 머리로 떨어지고 t초 주저앉는다. again = 다음에 또 놓치기까지
    "post_lift": {"rope": {"moves": ["lift_drop", "lift_rows"], "share": 0.05, "t": 2.8, "again": 12.0}},
    # 기술 every개를 마칠 때마다 다음 명령을 기다리며 t초 서 있다.
    "post_order": {"wait": {"every": 5, "t": 3.2, "say": ["다음 명령 대기.", "명령 없음.", "대기."]}},
}


def main():
    bal = json.loads(BAL.read_text())
    n = bal["named"]
    n["moves"].update(MOVES)
    n["rules"].update(RULES)
    for k, f in FOES.items():   # 몸가짐·걸음·동작 표는 anim/named_anims.py가 넣은 것을 지킨다
        n["foes"][k] = {**{q: v for q, v in n["foes"].get(k, {}).items() if q in ("manner", "gaits", "anims")}, **f, "heart": HEARTS[k]}
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
