#!/usr/bin/env python3
"""이름만 빌려 서 있던 자리의 이름 있는 적과 그 기술·규칙을 balance.json named에 넣는다(g1.3.757 셋, g1.3.758 다섯).

  python3 tools/named_posts.py        # game 폴더에서. 되풀이해 돌려도 같다. named_lands.py 다음(그것이 규칙 표를 새로 쓴다), anim/named_anims.py 앞
지도 표식의 이름과 다른 「번호를 부르는 파수병」·「엘다」가 서 있던 자리를 표식에 적힌 바로 그 적으로 채운다.
동작 = tools/anim/post_clips.gd·hold_clips.gd(판정 때와 닿는 때가 같다), 쓴 것·든 것·진 것 = tools/assets/named_gear_l.py·named_gear_m.py, 소리 = tools/audio/r_post.py·r_hold.py,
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

SHADE = dict(mesh="nm_t_shade", how="rise", size=1.0, hold=0.5, straight=True)
HAWK, TRAP, EGG, PLATE = "nm_t_hawk", "nm_t_crystrap", "nm_t_hivecell", "nm_t_numplate"
SHARD = dict(how="drop", y=0.0, upright=True)
CELLS1 = ((2.9, 0), (2.9, 60), (2.9, 120), (2.9, 180), (2.9, 240), (2.9, 300))         # 벌집 한 켜: 가운데 방을 두른 여섯
CELLS2 = tuple((5.8, 60 * k) for k in range(6)), tuple((5.02, 60 * k + 30) for k in range(6))   # 두 켜째: 모서리 여섯 · 변 여섯


def cells(t, spots, dmg=0.7, r=1.45):
    return [spot(t, r, dmg, 0.95, "erupt", at=a, ang=g, same=True) for a, g in spots]


MOVES |= {
    # 균열을 지키는 그림자: 몸이 친 자리를 제 그림자가 한 박자 늦게 다시 친다. 한 번 피한 자리로 돌아가면 맞는다
    "shade_rake": move("그림자째 긋기", "oz_rake", 3.4, (0, 6), 3, 5, 3.0, [fan(1.0, 4.8, 115, 0.7, 0.85, ang=-28), fan(1.65, 4.8, 115, 0.7, 0.85, ang=28), spot(2.5, 2.5, 0.9, 1.0, "crack", at=3.0, same=True, toss=SHADE)], [(0.1, 0.75, "in", 1.3), (1.2, 1.5, "in", 0.8), (1.85, 2.2, "out", 1.4)]),
    "shade_twice": move("같은 자리 다시", "oz_twice", 3.9, (0, 7), 3, 7, 3.0, [spot(1.1, 2.0, 0.8, 0.9, at=2.8, side=2.2), spot(1.7, 2.0, 0.8, 0.9, at=2.8, side=-2.2, same=True), spot(2.5, 2.5, 0.8, 0.95, "crack", at=2.8, side=2.2, same=True, toss=SHADE), spot(3.1, 2.5, 0.8, 0.95, "crack", at=2.8, side=-2.2, same=True, toss=SHADE)], [(0.1, 0.8, "in", 1.3)]),
    "shade_out": move("몸은 안, 그림자는 밖", "oz_out", 3.8, (0, 99), 2, 10, 2.0, [spot(1.3, 3.0, 1.0, 0.95, "swipe"), ring(2.1, 3.0, 7.0, 0.8, 0.9), spot(2.9, 3.0, 1.0, 0.9, "crack")]),
    "shade_sink": move("그림자 속으로", "oz_sink", 3.7, (0, 14), 3, 9, 3.0, [spot(2.0, 2.6, 1.2, 0.95, "crack")] + [spot(2.85, 1.7, 0.7, 0.9, "crack", at=4.2, ang=a, same=True, toss=SHADE) for a in (45, 135, 225, 315)]) | {"away": [{"by": "ground", "out": [0.3, 0.7], "in": [1.8, 1.95], "until": 1.02, "follow": 10.5}]},
    "shade_many": move("셋이 둘러서다", "oz_many", 3.4, (0, 99), 3, 14, 3.0, [spot(1.4, 2.1, 0.9, 1.0, "crack", on="player", at=3.0, ang=a, toss=SHADE) for a in (0, 120, 240)] + [spot(2.4, 2.4, 1.1, 0.95, on="player")]) | {"phase": 2},
    # 결정에 먹힌 사냥꾼: 멀리서는 매와 화살, 붙으면 활대로 치고 물러난다. 박힌 화살은 한 박자 뒤에 결정으로 자란다
    "hunt_hawk": move("매 띄우기", "ov_hawk", 3.2, (3, 14), 3, 7, 4.0, [spot(1.3 + 0.6 * i, 1.8, 0.7, 0.95, on="player", toss=arc(HAWK, 1.0, 0.25, lift=2.6)) for i in range(3)], [(1.4, 1.75, "left", 0.9), (2.0, 2.35, "right", 0.9)]),
    "hunt_arrow": move("자라나는 화살", "ov_arrow", 3.0, (0, 13), 3, 5, 4.0, [line(1.15, 12.0, 1.1, 0.8, 0.9, "rush")] + [spot(round(1.9 + 0.2 * i, 2), 1.7, 0.7, 0.85, "ice", at=3.4 + 3.0 * i, same=True) for i in range(3)], [(0.05, 0.4, "out", 0.8)]),
    "hunt_trap": move("덫 셋 뿌리기", "ov_trap", 2.6, (0, 9), 2, 11, 3.0, [spot(1.2, 1.5, 0.5, 0.9, "ice", at=3.4, ang=a, linger=3.4, tick=0.75, slow=0.25, toss=arc(TRAP, 1.0, 3.2, lift=0.8)) for a in (-60, 0, 60)], [(1.4, 1.9, "out", 2.4)]),
    "hunt_bow": move("활대로 치고 물러나 쏘기", "ov_bow", 2.8, (0, 6), 3, 5, 4.0, [fan(0.95, 4.2, 115, 0.8, 0.8), line(2.0, 11.0, 1.1, 0.9, 0.9, "rush")], [(0.1, 0.7, "in", 1.4), (1.25, 1.62, "out", 3.0)]),
    "hunt_fall": move("하늘로 쏜 다섯 발", "ov_fall", 3.6, (0, 99), 3, 14, 2.0, [spot(round(1.6 + 0.35 * i, 2), 1.8, 0.65, 0.95, "ice", on="player", scatter=3.4 * (i % 2), toss=arc("nm_t_crysarrow", 1.2, 0.6, **SHARD)) for i in range(5)]) | {"phase": 2},
    # 탐식 여왕벌: 바닥이 여섯 모 방으로 갈라져 번갈아 터진다. 터진 방으로 옮겨 서면 산다
    "hive_sting": move("침으로 세 번", "oj_sting", 3.1, (0, 7), 3, 5, 5.0, [line(0.95, 5.0, 1.2, 0.6, 0.8), line(1.5, 5.0, 1.2, 0.6, 0.8), line(2.25, 7.2, 1.6, 1.0, 0.85)], lunges=[(0.8, 0.95, 1.0), (1.34, 1.5, 1.0), (2.08, 2.25, 2.6)]),
    "hive_comb": move("벌집 찍기", "oj_comb", 3.0, (0, 8), 3, 7, 2.0, cells(1.3, CELLS1[::2]) + cells(2.1, CELLS1[1::2] + ((0.0, 0),)), [(0.1, 0.7, "in", 1.4)]),
    "hive_egg": move("알 뱉기", "oj_egg", 3.4, (2, 13), 3, 8, 3.0, [spot(1.15 + 0.5 * i, 1.6, 0.55, 0.9, "splash", on="player", scatter=1.8 * (i % 2), linger=2.0, tick=0.6, slow=0.2, toss=arc(EGG, 1.0, 0.5, lift=1.6)) for i in range(4)], [(1.25, 1.6, "out", 0.9), (2.25, 2.6, "out", 0.9)]),
    "hive_wing": move("날개 바람", "oj_wing", 2.9, (0, 8), 2, 9, 2.0, [fan(1.2, 7.0, 100, 0.7, 1.0, "roar", ang=42), fan(2.0, 7.0, 100, 0.8, 0.85, "roar", ang=-42)], [(0.1, 0.45, "out", 1.0)]),
    "hive_full": move("벌집 가득", "oj_hive", 4.2, (0, 99), 3, 15, 1.0, cells(1.4, ((0.0, 0),) + CELLS2[0]) + cells(2.2, CELLS1) + cells(3.0, ((0.0, 0),) + CELLS2[1])) | {"phase": 2},
    # 번호를 부르는 파수장: 앞 · 뒤 · 오른쪽 · 왼쪽, 홀수 줄 · 짝수 줄. 부르는 차례가 늘 같아 외우면 산다
    "name_rod": move("호명봉 휘둘러 찍기", "ol_rod", 2.7, (0, 6), 3, 5, 3.0, [fan(1.0, 4.8, 115, 0.7, 0.85, ang=20), line(1.8, 6.4, 1.8, 1.0, 0.85, "slam")], [(0.1, 0.75, "in", 1.3), (1.25, 1.65, "in", 1.2)]),
    "name_four": move("넷까지 세기", "ol_four", 4.1, (0, 7), 3, 9, 2.0, [fan(round(1.2 + 0.65 * i, 2), 6.6, 88, 0.8, 0.95, "crack", ang=a, **({"same": True} if i else {})) for i, a in enumerate((0, 180, 90, -90))], [(0.1, 0.8, "in", 1.2)]),
    "name_lane": move("홀수 줄 짝수 줄", "ol_lane", 3.1, (0, 13), 3, 8, 2.0, [line(1.35, 13.0, 1.7, 0.8, 1.0, "crack", side=s) for s in (-4.0, 0.0, 4.0)] + [line(2.2, 13.0, 1.7, 0.8, 0.9, "crack", side=s, same=True) for s in (-2.0, 2.0)]),
    "name_tag": move("번호패 걸기", "ol_tag", 3.8, (2, 13), 3, 8, 3.0, [spot(1.1 + 0.55 * i, 1.6, 0.6, 0.9, on="player", toss=arc(PLATE, 1.0, 1.4 - 0.4 * i, lift=1.4)) for i in range(3)] + [spot(3.0, 3.2, 1.0, 0.8, "erupt", on="prev")], [(1.2, 1.55, "out", 0.8), (1.75, 2.1, "out", 0.8)]),
    "name_all": move("전원 호명", "ol_all", 4.1, (0, 99), 3, 15, 2.0, [fan(1.4, 7.4, 88, 0.8, 1.0, "crack", ang=a) for a in (0, 180)] + [fan(2.2, 7.4, 88, 0.8, 0.8, "crack", ang=a, same=True) for a in (90, -90)] + [ring(3.05, 2.7, 7.4, 1.0, 0.85)]) | {"phase": 2},
    # 수직갱을 떠받치는 자: 등의 돌이 갱의 천장을 받치고 있었다. 천장이 무너질 때는 그의 곁만 무사하다
    "prop_sweep": move("갱목 후리기", "oi_sweep", 3.2, (0, 6), 3, 5, 2.5, [fan(1.1, 5.4, 118, 0.8, 0.9, ang=-24), fan(2.0, 5.4, 118, 0.9, 0.9, ang=24)], [(0.2, 0.85, "in", 1.3), (1.4, 1.8, "in", 1.2)]),
    "prop_shrug": move("어깨 들썩이기", "oi_shrug", 3.6, (0, 13), 3, 8, 2.0, [spot(1.2 + 0.5 * i, 1.8 if i < 3 else 2.6, 0.7 if i < 3 else 1.0, 0.95, "rock", on="player", scatter=2.0 * (i % 2), toss=arc("rock_dark_b", 0.8 if i < 3 else 1.2, 0.6, how="drop", y=0.0)) for i in range(4)]),
    "prop_ram": move("갱목 밀고 들이받기", "oi_ram", 3.1, (2, 10), 3, 6, 3.0, [line(1.35, 8.0, 2.2, 1.1, 1.0, "rush"), fan(2.2, 4.2, 120, 0.8, 0.85, "slam")], lunges=[(1.1, 1.35, 4.6), (2.02, 2.2, 1.2)]),
    "prop_down": move("돌 엎어 내리기", "oi_down", 3.7, (0, 7), 3, 9, 2.0, [line(1.55, 5.6, 3.8, 1.3, 1.15, "slam")] + [line(2.4, 11.0, 1.4, 0.7, 0.85, "crack", ang=a, same=True) for a in (-40, 0, 40)], [(0.2, 1.0, "in", 1.2)]),
    "prop_roof": move("천장을 놓다", "oi_roof", 4.2, (0, 99), 3, 18, 1.0, [ring(1.9, 2.8, 9.5, 1.1, 1.5) | {"fx": "rock"}, spot(2.95, 3.0, 1.0, 0.95)]) | {"phase": 2},
}


FOES |= {
    "hold_shade": {
        "name": "균열을 지키는 그림자", "relic": "cracklamps", "kind": "lunger", "tier": "named", "body": "foe_rune_ash", "moves": ["shade_rake", "shade_twice", "shade_out", "shade_sink", "shade_many"], "tint": [0.30, 0.30, 0.36],
        "build": {"wide": 0.86, "tall": 1.18, "chest": 0.94, "hunch": 12, "chin": -4, "shoulder": 0.02, "skull": 0.92}, "cap": "slithood", "held": "shadehook", "scale": 1.5, "relic_fit": [0.0, 0.0, 0.94], "hp_k": 1.0,
        "lines": {"spot": "내 그림자 밟지 마라. 그놈이 먼저 화낸다.", "half": "일어나라. 너희도 일해.", "death": "그림자만… 두고 가마."},
        "seq": seq([[["shade_rake", 1]], [["shade_sink", 1]], [["shade_twice", 1]], [["shade_out", 1], ["shade_rake", 1]]], [[["shade_twice", 1]], [["shade_rake", 1], ["shade_sink", 1]], [["shade_out", 1]], [["shade_many", 1], ["shade_sink", 1]]], "shade_many"),
    },
    "hold_hunter": {
        "name": "결정에 먹힌 사냥꾼", "relic": "hawkstand", "kind": "shardling", "tier": "named", "body": "foe_rune_dart", "moves": ["hunt_arrow", "hunt_hawk", "hunt_trap", "hunt_bow", "hunt_fall"], "tint": [0.40, 0.39, 0.36],
        "build": {"wide": 0.94, "tall": 1.08, "chest": 1.0, "hunch": 2, "chin": 4, "shoulder": 0.03, "skull": 0.94}, "cap": "crysbrow", "held": "crysbow", "scale": 1.48, "relic_fit": [0.0, 0.0, 0.94], "hp_k": 1.0,
        "lines": {"spot": "움직이지 마. 매가 놀란다.", "half": "손이 굳었군. 그래도 시위는 당겨진다.", "death": "매는… 풀어 줘. 아직 날 수 있어."},
        "seq": seq([[["hunt_arrow", 1]], [["hunt_hawk", 1], ["hunt_bow", 1]], [["hunt_trap", 1]], [["hunt_bow", 1], ["hunt_arrow", 1]]], [[["hunt_bow", 1], ["hunt_hawk", 1]], [["hunt_arrow", 1]], [["hunt_trap", 1], ["hunt_hawk", 1]], [["hunt_fall", 1], ["hunt_bow", 1]]], "hunt_fall"),
    },
    "hold_queen": {
        "name": "탐식 여왕벌", "relic": "queenwings", "kind": "shardling", "tier": "named", "body": "foe_rune_ash", "moves": ["hive_sting", "hive_comb", "hive_egg", "hive_wing", "hive_full"], "tint": [0.46, 0.35, 0.24],
        "build": {"wide": 0.92, "tall": 1.12, "chest": 0.92, "belly": 1.2, "hunch": -8, "chin": 6, "shoulder": -0.02, "skull": 0.96}, "cap": "queenjaw", "held": "queensting", "scale": 1.56, "relic_fit": [0.0, 0.0, 0.92], "hp_k": 1.05,
        "lines": {"spot": "배고파. 애들이 다 배고프대.", "half": "비었어. 방마다 다 비었어. 네가 들어가!", "death": "먹어… 나라도, 먹어…"},
        "seq": seq([[["hive_sting", 1]], [["hive_comb", 1]], [["hive_egg", 1], ["hive_sting", 1]], [["hive_wing", 1]]], [[["hive_sting", 1]], [["hive_comb", 1], ["hive_egg", 1]], [["hive_wing", 1]], [["hive_full", 1], ["hive_sting", 1]]], "hive_full"),
    },
    "hold_number": {
        "name": "번호를 부르는 파수장", "relic": "numrack", "kind": "garrison_husk", "tier": "named", "moves": ["name_rod", "name_four", "name_lane", "name_tag", "name_all"], "tint": [0.84, 0.82, 0.78],
        "build": {"wide": 1.08, "tall": 1.10, "chest": 1.14, "hunch": -6, "shoulder": 0.06, "skull": 0.96}, "cap": "numface", "held": "rollrod", "off": "rollbook", "scale": 1.52, "relic_fit": [0.0, 0.0, 0.94], "hp_k": 1.05,
        "lines": {"spot": "하나, 둘, 셋… 하나가 많다. 너는 몇 번이냐.", "half": "대답이 없다. 전원 다시. 처음부터!", "death": "번호… 이상… 무."},
        "seq": seq([[["name_rod", 1]], [["name_four", 1]], [["name_tag", 1], ["name_rod", 1]], [["name_lane", 1]]], [[["name_lane", 1]], [["name_rod", 1], ["name_tag", 1]], [["name_four", 1]], [["name_all", 1], ["name_rod", 1]]], "name_all"),
    },
    "hold_prop": {
        "name": "수직갱을 떠받치는 자", "relic": "basestone", "kind": "brute", "tier": "named", "body": "foe_rune_host", "moves": ["prop_sweep", "prop_shrug", "prop_ram", "prop_down", "prop_roof"], "tint": [0.70, 0.64, 0.58],
        "build": {"wide": 1.2, "tall": 0.98, "chest": 1.24, "belly": 1.1, "hunch": 20, "chin": -10, "shoulder": 0.06, "skull": 0.86}, "cap": "pitcap", "held": "pitprop", "scale": 1.5, "relic_fit": [0.0, 0.0, 0.92], "hp_k": 1.05,
        "lines": {"spot": "뛰지 마라. 울리면 무너진다.", "half": "팔이 떨린다. 더는… 못 받쳐.", "death": "나가라. 이제… 내려온다."},
        "seq": seq([[["prop_sweep", 1]], [["prop_shrug", 1]], [["prop_ram", 1], ["prop_sweep", 1]], [["prop_down", 1]]], [[["prop_shrug", 1], ["prop_ram", 1]], [["prop_sweep", 1]], [["prop_down", 1]], [["prop_roof", 1], ["prop_sweep", 1]]], "prop_roof"),
    },
}

HEARTS |= {
    "hold_shade": ["echo", "spine_03", [0.0, 1.42, 0.27], [45, 0], 0.18],
    "hold_hunter": ["hunt", "spine_03", [0.0, 1.42, 0.27], [45, 0], 0.18],
    "hold_queen": ["awaken", "spine_03", [0.0, 1.40, 0.27], [45, 0], 0.18],
    "hold_number": ["chain", "spine_03", [0.0, 1.44, 0.30], [45, 0], 0.18],
    "hold_prop": ["endure", "spine_03", [0.0, 1.42, 0.31], [45, 0], 0.20],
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
