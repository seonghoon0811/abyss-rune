#!/usr/bin/env python3
"""새 땅에 서는 이름 있는 적(사슬 황무지·무너진 나라의 터 …)과 그 기술·규칙을 balance.json named에 넣는다(g1.3.690).

  python3 tools/named_lands.py        # game 폴더에서. 되풀이해 돌려도 같다. named_more.py 다음, anim/named_anims.py 앞
설계 = 기획서 18 7·8장, 시트 05 「보스패턴」. 동작 = tools/anim/land_clips.gd(판정 때와 닿는 때가 같다), 쓴 것·든 것·진 것 = tools/assets/named_gear_d.py,
소리 = tools/audio/r_named.py, 규칙 = src/sim/foe_rules.gd. 서는 곳은 지도 표식의 mobs(tools/maps/*_maps.py).
"""
import json

from named_cast import BAL
from named_wanderers import arc, fan, line, move, ring, spot

FENCE = {"mesh": "nm_t_chainfence", "how": "rise", "size": 1.0, "hold": 5.0, "straight": True}
TAG = "nm_t_tag"

MOVES = {
    # 사냥개 다루는 가스: 쇠고리 장대. 멀리 찌른 다음은 둘레를 도니 붙어야 산다
    "gas_leash": move("목줄 휘감기", "qg_leash", 2.7, (2, 9), 3, 6, 3.0, [line(1.05, 6.5, 1.3, 0.8, 0.8, "chainlash"), ring(1.95, 2.0, 5.2, 0.9)], [(0.1, 0.8, "in", 1.2)]),
    "gas_three": move("세 번 휘두르기", "qg_three", 3.0, (0, 5), 3, 5, 4.0, [fan(0.9, 3.8, 110, 0.7, ang=-25), fan(1.45, 3.8, 110, 0.7, ang=25), line(2.15, 4.8, 1.7, 1.0, 0.85, "slam")], [(0.1, 0.65, "in", 1.0), (1.05, 1.35, "in", 0.8), (1.6, 2.05, "in", 1.0)]),
    "gas_slam": move("사슬 내리박기", "qg_slam", 2.8, (0, 7), 3, 7, 3.0, [spot(1.2, 1.9, 1.0, 0.9, at=2.6), line(2.0, 4.6, 1.5, 0.8, 0.8, "chainlash", same=True)], [(0.1, 0.75, "in", 1.6), (1.6, 1.95, "out", 1.0)]),
    "gas_hounds": move("개 풀기", "qg_loose", 2.4, (0, 99), 2, 16, 3.0, [spot(1.25, 2.0, 0.6, 0.85)], [(0.1, 0.7, "out", 1.6)])
                  | {"acts": [{"t": 0.3, "do": "say", "when": "whistle"}, {"t": 1.2, "do": "summon", "kind": "chain_hound", "n": 2, "r": 4, "cap": 3}]},
    # 사슬 왕 가르드: 자물쇠 철퇴와 망토의 사슬, 배에 멘 장부
    "gard_whip": move("사슬 채찍 양쪽", "qx_whip", 2.8, (0, 6), 3, 5, 3.0, [fan(0.95, 5.6, 120, 0.8, ang=-35, fx="chainlash"), fan(1.75, 5.6, 120, 0.9, ang=35, fx="chainlash")], [(0.1, 0.7, "in", 1.0), (1.2, 1.6, "in", 0.9)]),
    "gard_price": move("값 매기기", "qx_price", 3.1, (0, 14), 3, 8, 3.0, [spot(round(1.1 + 0.6 * i, 2), r, d, 0.85, on="player", toss=arc(TAG, 0.8 + 0.2 * i, 0.5, how="drop", y=0.0, upright=True)) for i, (r, d) in enumerate(((1.6, 0.6), (1.6, 0.6), (2.3, 0.9)))], [(1.3, 1.65, "left", 0.7), (1.85, 2.2, "right", 0.7)]),
    "gard_snare": move("묶는 사슬", "qx_snare", 2.4, (0, 11), 3, 8, 3.0, [line(1.15, 10.5, 1.2, 0.6, 0.85, "chainlash", slow=0.25, linger=2.0, tick=0.5)], [(0.1, 0.8, "out", 0.8)]),
    "gard_tag": move("값표 박기", "qx_tag", 2.6, (0, 6), 2, 7, 3.0, [spot(1.1, 1.9, 0.8, 0.85, at=2.4, toss=arc(TAG, 1.5, 0.95, how="rise", straight=True)), spot(1.95, 3.0, 1.1, 0.85, "erupt", at=2.4, same=True)], [(0.1, 0.75, "in", 1.4), (1.35, 1.8, "out", 1.4)]),
    "gard_fence": move("사슬 담 세우기", "qx_fence", 3.0, (0, 99), 2, 14, 2.0, [line(1.5, 7.0, 0.9, 0.7, 1.1, "chainlash", ang=a, linger=4.5, tick=0.75, toss=FENCE) for a in (45, 135, 225, 315)]) | {"phase": 2},
    "gard_ledger": move("장부 넘기기", "qx_ledger", 4.0, (0, 99), 3, 16, 2.0, [ring(1.3, 4.0, 9.5, 0.9, 0.95), spot(2.2, 4.4, 0.9, 0.9), ring(3.1, 4.0, 9.5, 1.0, 0.9)]) | {"phase": 2},
}


def bar(*rows):
    return [[[m, w] for m, w in r] for r in rows]


FOES = {
    "chain_gas": {"name": "사냥개 다루는 가스", "relic": "leashes", "kind": "raider", "tier": "named", "moves": ["gas_leash", "gas_three", "gas_slam", "gas_hounds"], "tint": [0.92, 0.84, 0.74],
                  "build": dict(wide=1.0, tall=1.06, hunch=14, skull=0.96, shoulder=0.03), "cap": "muzzle", "held": "catchpole", "scale": 1.48, "relic_fit": [0.0, 0.0, 0.82],
                  "lines": {"spot": "사흘을 굶겼다. 뼈까지 남기지 마라.", "half": "이 멍청한 것들아, 목을 물라고! 목을!", "death": "안 돼… 나다, 나라고… 물지 마…"},
                  "seq": {"gap": [1.1, 2.0], "phases": [
                      {"at": 1.0, "name": "", "bar": bar([("gas_leash", 1)], [("gas_three", 1)], [("gas_slam", 1), ("gas_leash", 1)], [("gas_hounds", 1)])},
                      {"at": 0.5, "name": "", "open": "gas_hounds", "gap": [0.9, 1.6], "bar": bar([("gas_three", 1)], [("gas_leash", 1), ("gas_slam", 1)], [("gas_slam", 1), ("gas_three", 1)], [("gas_hounds", 1)])}]}},
    "chain_gard": {"name": "사슬 왕 가르드", "relic": "chaincape", "kind": "slaver", "tier": "mid", "moves": ["gard_whip", "gard_price", "gard_snare", "gard_tag", "gard_fence", "gard_ledger"], "tint": [0.86, 0.8, 0.78],
                   "build": dict(wide=1.14, tall=1.06, chest=1.22, hunch=-6, shoulder=0.06), "cap": "tagcrown", "held": "padlock", "scale": 1.56, "relic_fit": [0.0, 0.0, 0.92], "keeper": True, "flees": True, "hp_k": 1.25,
                   "lines": {"spot": "팔 하나에 룬 둘, 등은 넷. 너는 뼈 값만 쳐 주마.", "half": "내 물건에 흠을 내? 네 가죽으로 갚아라!", "death": "잠깐, 잠깐! 값을 불러, 얼마든 줄 테니!"},
                   "seq": {"gap": [1.1, 2.0], "phases": [
                       {"at": 1.0, "name": "", "bar": bar([("gard_whip", 1)], [("gard_price", 1)], [("gard_tag", 1), ("gard_snare", 1)], [("gard_whip", 1), ("gard_snare", 1)], [("gard_tag", 1), ("gard_price", 1)])},
                       {"at": 0.5, "name": "", "open": "gard_fence", "gap": [0.9, 1.6], "bar": bar([("gard_whip", 1), ("gard_tag", 1)], [("gard_ledger", 1)], [("gard_snare", 1), ("gard_price", 1)], [("gard_tag", 1), ("gard_whip", 1)], [("gard_fence", 1)])}]}},
}

# 몸에 박힌 룬 하나(named_wanderers.py HEARTS와 같은 칸)
HEARTS = {
    "chain_gas": ["hunt", "spine_03", [0.0, 1.40, 0.30], [45, 0], 0.24],
    "chain_gard": ["chain", "spine_03", [0.0, 1.46, 0.32], [45, 0], 0.30],
}

RULES = {
    # 개마다 [이름, 목줄 색]. every = 다음 이름까지, hold = 불린 개가 덤비는 동안, stun = 불린 개를 잃고 말을 잃는 동안(초)
    "chain_gas": {"names": {"kind": "chain_hound", "r": 26.0, "first": 1.5, "every": 1.6, "hold": 3.4, "stun": 5.0, "cry": ", 물어!",
                            "list": [["누렁이", [1.0, 0.72, 0.2]], ["흰코", [0.95, 0.95, 0.9]], ["쑥대", [0.3, 0.85, 0.7]], ["보라", [0.7, 0.5, 1.0]], ["이끼", [0.45, 0.8, 0.3]], ["달무리", [0.45, 0.62, 1.0]]]}},
    "chain_gard": {"debt": {"move": "gard_ledger", "full": 5, "off": 2, "max": 3, "again": 15.0, "tear": 4, "slow": 0.2}},
}


def main():
    bal = json.loads(BAL.read_text())
    n = bal["named"]
    n["moves"].update(MOVES)
    n["rules"] = RULES
    for k, f in FOES.items():   # 몸가짐·걸음·동작 표는 anim/named_anims.py가 넣은 것을 지킨다
        n["foes"][k] = {**{q: v for q, v in n["foes"].get(k, {}).items() if q in ("manner", "gaits", "anims")}, **f, "heart": HEARTS[k]}
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
