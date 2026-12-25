#!/usr/bin/env python3
"""던전과 균열 깊은 곳에 서는 이름 있는 적 넷과 그 기술을 balance.json named에 넣는다(g1.3.563).

  python3 tools/named_deep.py        # game 폴더에서. 되풀이해 돌려도 같다. 차례: named_cast → named_wanderers → named_deep → anim/named_anims
「갱도의 마지막 광부」가 두 층, 「뒤틀린 순례자 엘다」가 두 층에 되풀이해 서 있던 자리. 서는 곳 = named_cast.py POSTS.
동작 = tools/anim/own_clips_c.gd(판정 때와 닿는 때가 같다), 머리·든 것·진 것 = tools/assets/named_gear_c.py.
흐린 몸 = 타격의 shade(그 자리에서 같은 동작을 하는 그림자가 먼저 달린다).
"""
import json
import math

from named_cast import BAL, ROCK
from named_wanderers import arc, fan, line, move, ring, spot


def ghost(clip, hit): return {"clip": clip, "hit": hit}


def zigzag(n, gap):
    """심지가 타 들어가는 길: 앞으로 나아가며 좌우로 꺾이는 자리 n개 [앞 m, 옆 m]."""
    return [(1.9 + gap * i, (0.0, 1.3, 0.0, -1.3)[i % 4]) for i in range(n)]


MOVES = {
    # 톨: 파던 박자가 몸에 남았다
    "tol_pick": move("박자 맞춰 찍기", "qt_pick", 3.5, (0, 6), 3, 5, 4.0, [spot(1.0, 1.5, 0.7, 0.8, at=2.1), spot(1.55, 1.5, 0.7, 0.8, at=2.7), line(2.4, 6.2, 1.8, 1.2, 0.95, "crack")], [(0.5, 0.95, "in", 0.9), (1.2, 1.5, "in", 0.8), (1.9, 2.35, "in", 1.2)]),
    "tol_dig": move("옆으로 파 들어가기", "qt_dig", 2.8, (0, 5), 3, 6, 4.0, [fan(1.05, 4.4, 115, 0.9, 0.85, ang=18), spot(1.95, 2.0, 1.0, 0.85, at=2.2)], [(0.6, 1.0, "in", 0.8), (1.3, 1.85, "left", 1.8)]),
    "tol_shove": move("비키라고 떠밀기", "qt_shove", 2.6, (0, 3.6), 3, 6, 5.0, [fan(0.95, 3.4, 90, 0.7, 0.8, push=1.6), line(1.75, 4.0, 1.4, 0.9, 0.8)], [(0.65, 0.92, "in", 1.2), (1.4, 1.72, "in", 1.2)]),
    "tol_hear": move("벽 너머 듣기", "qt_hear", 3.5, (0, 14), 2, 12, 1.5, [spot(round(1.4 + 0.45 * i, 2), 1.5 if i < 3 else 2.1, 0.7 if i < 3 else 1.0, 0.95, on="player", scatter=(0.0, 1.6, 0.6, 0.0)[i], toss=arc(ROCK, 1.5 if i < 3 else 2.1, 0.0, how="drop")) for i in range(4)]),
    # 오드: 심지는 꺾인 길로 탄다
    "odd_fuse": move("심지 길 깔기", "qu_fuse", 3.0, (2, 11), 3, 7, 3.0, [spot(round(1.3 + 0.2 * i, 2), 1.25, 0.7, round(0.85 + 0.06 * i, 2), "erupt", at=a, side=s) for i, (a, s) in enumerate(zigzag(6, 1.7))], [(0.35, 1.1, "left", 1.8), (1.35, 2.1, "out", 2.4)]),
    "odd_pocket": move("주머니째 던지기", "qu_pocket", 2.7, (3, 13), 3, 7, 5.0, [spot(1.7, 2.2, 1.0, 0.95, "erupt", on="player", toss=arc("nm_t_pouch", 2.2, 0.5)), *[spot(2.3, 1.0, 0.5, 0.75, "erupt", on="player", scatter=2.6) for _ in range(3)]], [(0.3, 0.95, "in", 1.8), (1.75, 2.35, "out", 2.0)]),
    "odd_wall": move("벽 무너뜨리기", "qu_wall", 2.9, (0, 10), 2, 11, 1.5, [spot(round(1.55 + 0.12 * abs(i), 2), 1.35, 0.9, 1.0, at=4.4, side=round(2.1 * i, 1), toss=arc(ROCK, 1.6, 0.0, how="drop")) for i in (-2, -1, 1, 2)] + [line(1.55, 3.2, 1.6, 0.9, 1.0, "crack")], [(0.3, 0.75, "in", 1.4), (1.65, 2.4, "out", 2.6)]),
    "odd_ram": move("다짐 막대로 찌르기", "qu_ram", 2.9, (0, 5), 3, 5, 5.0, [line(0.95, 4.4, 1.0, 0.5, 0.78), line(1.35, 4.4, 1.0, 0.5, 0.78), line(2.0, 6.4, 1.3, 1.0, 0.85)], lunges=[(0.8, 0.95, 0.5), (1.2, 1.35, 0.5), (1.82, 2.0, 1.6)]),
    # 두 번 죽은 거구: 흐린 몸이 0.75초 앞서 같은 짓을 한다
    "twice_ghost": move("먼저 달리는 흐린 몸", "qd_ghost", 3.2, (2, 10), 3, 6, 4.0, [line(1.3, 7.5, 1.9, 0.7, 1.0, shade=ghost("qd_ghost", 2.05)), line(2.05, 7.5, 1.9, 1.1, 0.8)], lunges=[(1.88, 2.1, 4.0)]),
    "twice_slam": move("제 무덤에 말뚝 박기", "qd_slam", 2.8, (0, 5), 3, 6, 3.0, [spot(1.25, 2.3, 1.1, 0.95, at=2.2), spot(2.0, 2.1, 0.8, 0.85, on="player", shade=ghost("qd_slam", 1.25))], [(0.6, 1.2, "in", 1.4)]),
    "twice_split": move("갈라져 덮치기", "qd_split", 3.7, (0, 12), 2, 11, 3.0, [line(1.75, 10, 1.8, 0.7, 1.0, ang=70, at=-5, on="player", shade=ghost("qd_ghost", 2.05)), line(2.25, 10, 1.8, 0.7, 1.0, ang=-70, at=-5, on="player", shade=ghost("qd_ghost", 2.05)), fan(2.85, 5.0, 120, 1.1, 0.9)], [(1.6, 2.75, "in", 4.0)]),
    "twice_rise": move("죽은 척 일어나기", "qd_rise", 3.6, (0, 99), 2, 14, 1.0, [spot(2.1, 2.8, 1.2, 1.1), ring(2.75, 2.8, 5.4, 0.8, 0.95)]),
    # 조사대장: 밧줄, 측량 줄, 대원 여섯의 방울
    "rope_ward": move("밧줄 치기", "qs_rope", 2.9, (0, 9), 3, 6, 3.0, [line(1.05, 8.0, 1.5, 0.8, 0.85, "chainlash", side=-1.9), line(1.05, 8.0, 1.5, 0.8, 0.85, "chainlash", side=1.9), line(1.9, 8.5, 1.8, 1.0, 0.85, "chainlash")], [(1.4, 1.8, "in", 1.0)]),
    "surv_turn": move("측량대 돌리기", "qs_turn", 2.7, (0, 4.6), 3, 5, 4.0, [fan(1.0, 4.6, 120, 0.8, 0.82), fan(1.8, 4.8, 120, 0.9, 0.82)], [(0.6, 0.95, "in", 1.0), (1.3, 1.75, "in", 1.4)]),
    "surv_line": move("측량 줄 긋기", "qs_line", 3.2, (2, 14), 3, 8, 3.0, [line(1.35, 11, 1.2, 0.7, 0.95, "crack", ang=45, at=-5.5, on="player"), line(1.35, 11, 1.2, 0.7, 0.95, "crack", ang=-45, at=-5.5, on="player"), line(2.25, 11, 1.2, 0.8, 0.9, "crack", at=-5.5, on="player"), line(2.25, 11, 1.2, 0.8, 0.9, "crack", ang=90, at=-5.5, on="player")]),
    "surv_call": move("대원 부르기", "qs_call", 2.4, (0, 16), 2, 18, 2.0, [ring(1.2, 1.4, 3.8, 0.5, 0.9)]) | {"first_cd": 6.0, "acts": [{"t": 1.1, "do": "summon", "kind": "shardling", "n": 3, "r": 4.0, "cap": 4}]},
    "bells_six": move("방울 여섯", "qs_bells", 4.1, (0, 12), 3, 11, 1.0, [spot(round(1.05 + 0.28 * i, 2), 1.7, 0.7, 0.9, "erupt", at=round(4.2 * math.cos(math.radians(60 * i - 90)), 2), side=round(4.2 * math.sin(math.radians(60 * i - 90)), 2)) for i in range(6)] + [spot(3.2, 2.6, 1.2, 1.0)]) | {"phase": 2},
    "surv_lamp": move("등불 던지기", "qs_lamp", 2.6, (3, 13), 3, 7, 4.0, [spot(1.6, 1.5, 0.7, 0.85, "erupt", on="player", linger=2.2, tick=0.5, toss=arc("vial", 1.3, 0.2)), spot(2.2, 1.5, 0.7, 0.85, "erupt", on="player", scatter=1.4, linger=2.2, tick=0.5, toss=arc("vial", 1.3, 0.2))], [(1.6, 2.1, "out", 1.2)]),
}


def one(name, kind, tier, tint, moves, gear, build, lines, bars, half, heart, **k):
    relic, cap, held = gear
    bar = lambda rows: [[[m, 1] for m in r] for r in rows]
    return {"name": name, "relic": relic, "kind": kind, "tier": tier, "moves": moves, "tint": tint, "build": build, "cap": cap, "held": held,
            "lines": dict(zip(("spot", "half", "death"), lines)),
            "seq": {"gap": [1.0, 1.8], "phases": [{"at": 1.0, "name": "", "bar": bar(bars)}, {"at": 0.5, "name": "", "open": half[0], "gap": [0.7, 1.4], "bar": bar(half[1])}]}, "heart": heart, **k}


FOES = {
    "mn_tol": one("곡괭이를 놓지 못한 톨", "miner", "named", [0.8, 0.76, 0.7], ["tol_pick", "tol_dig", "tol_shove", "tol_hear"], ("wallslab", "crust", "greatpick"),
                    dict(wide=1.24, tall=0.96, chest=1.32, belly=0.98, hunch=24, side=-8, shoulder=0.1, skull=0.86),
                    ("비켜. 저 안에 사람 있어. 두드리잖아.", "아직 소리 나. 멈추지 마. 더 파!", "단은… 올라갔어? 그럼 됐다."),
                    [["tol_pick"], ["tol_shove"], ["tol_pick", "tol_dig"], ["tol_hear"]], ("tol_hear", [["tol_dig"], ["tol_pick"], ["tol_hear", "tol_shove"]]),
                    ["echo", "spine_03", [-0.10, 1.42, 0.31], [45, -10], 0.27], scale=1.5, relic_fit=[0.0, 0.0, 0.8], hp_k=0.62),
    "fuse_odd": one("심지 묻는 오드", "miner", "named", [0.6, 0.52, 0.45], ["odd_fuse", "odd_pocket", "odd_wall", "odd_ram"], ("kegs", "earhorn", "tamper"),
                    dict(wide=0.86, tall=1.12, chest=0.94, belly=0.84, hunch=30, side=10, cock=14, shoulder=0.0, skull=0.94),
                    ("쉿. 심지 타는 소리가 안 들려. 네가 밟았지?", "다 묻어 버리면 조용해져. 너도, 나도!", "이번 건… 탄다…"),
                    [["odd_fuse"], ["odd_ram"], ["odd_pocket", "odd_fuse"], ["odd_wall"]], ("odd_wall", [["odd_pocket"], ["odd_fuse"], ["odd_ram", "odd_wall"]]),
                    ["burst", "spine_03", [0.0, 1.42, 0.27], [45, 0], 0.25], body="foe_rune_ash", scale=1.62, relic_fit=[0.0, 0.0, 0.84]),
    "twice_dead": one("두 번 죽은 거구", "rift_brute", "named", [0.62, 0.6, 0.66], ["twice_ghost", "twice_slam", "twice_split", "twice_rise"], ("firstbody", "firstface", "gravestake"),
                      dict(wide=1.12, tall=1.06, chest=1.22, belly=1.1, hunch=20, side=-10, chin=8, shoulder=0.08, skull=0.86),
                      ("먼저 간 놈이 등에서 자꾸 운다. 네가 대신 메고 가라.", "한 번 묻어도 안 돼. 두 번 묻어도 안 돼!", "이번엔… 둘 다…"),
                      [["twice_slam"], ["twice_ghost"], ["twice_slam", "twice_split"], ["twice_ghost"]], ("twice_rise", [["twice_split"], ["twice_ghost"], ["twice_slam", "twice_rise"]]),
                      ["awaken", "spine_03", [0.0, 1.42, 0.31], [45, 0], 0.32], body="foe_rune_host", scale=1.62, relic_fit=[0.0, 0.0, 0.92]),
    "survey_chief": one("조사대장", "shardling", "mid", [0.42, 0.38, 0.36], ["rope_ward", "surv_turn", "surv_line", "surv_call", "surv_lamp", "bells_six"], ("bells", "surveyhat", "transit"),
                        dict(wide=0.94, tall=1.16, chest=1.06, hunch=-6, chin=4, shoulder=0.04, skull=0.96),
                        ("여섯이 들어가 여섯이 안 나왔다. 일곱째 자리는 네 거다.", "다 어디 갔어! 방울 울리면 대답을 하라고!", "대원… 전원… 철수…"),
                        [["surv_turn"], ["rope_ward"], ["surv_line", "surv_lamp"], ["surv_call"]], ("bells_six", [["rope_ward"], ["surv_lamp", "surv_line"], ["bells_six"], ["surv_turn"], ["surv_call", "surv_line"]]),
                        ["chain", "spine_03", [0.0, 1.42, 0.29], [45, 0], 0.30], body="foe_rune_ash", scale=1.58, relic_fit=[0.0, 0.0, 0.96], dmg_k=0.7),
}


def main():
    bal = json.loads(BAL.read_text())
    n = bal["named"]
    n["moves"].update(MOVES)
    for k, f in FOES.items():   # 몸가짐·걸음·동작 표는 anim/named_anims.py가 넣은 것을 지킨다
        n["foes"][k] = {**{q: v for q, v in n["foes"].get(k, {}).items() if q in ("manner", "gaits", "anims")}, **f}
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
