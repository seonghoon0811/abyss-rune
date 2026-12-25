#!/usr/bin/env python3
"""새 땅에 서는 이름 있는 적(사슬 황무지·무너진 나라의 터 …)과 그 기술·규칙을 balance.json named에 넣는다(g1.3.690).

  python3 tools/named_lands.py        # game 폴더에서. 되풀이해 돌려도 같다. named_more.py 다음, anim/named_anims.py 앞
설계 = 기획서 18 7·8장, 시트 05 「보스패턴」. 동작 = tools/anim/land_clips.gd·hama_clips.gd·glim_clips.gd(판정 때와 닿는 때가 같다), 쓴 것·든 것·진 것 = tools/assets/named_gear_d.py·named_gear_e.py·named_gear_j.py,
짐승 몸 = tools/assets/rust_body.py·rust_clips.py, 기관 홀의 몸 = cog_body.py·cog_clips.py, 소리 = tools/audio/r_named.py, 규칙 = src/sim/foe_rules.gd. 서는 곳은 지도 표식의 mobs(tools/maps/*_maps.py).
"""
import json

from named_cast import BAL
from named_wanderers import arc, fan, line, move, ring, spot

FENCE = {"mesh": "nm_t_chainfence", "how": "rise", "size": 1.0, "hold": 5.0, "straight": True}
TAG = "nm_t_tag"
BANNER = "nm_t_banner"
ROE = "nm_t_roe"
OIL = "oil"
SAFE = {"safe": []}                 # 규칙이 비워 둔 자리를 채운다


def dip(t0, t1, until, follow):
    """물속으로 꺼졌다 다른 자리에서 나온다."""
    return {"away": [{"by": "ground", "out": [0.2, t0], "in": [t1, round(t1 + 0.15, 2)], "until": until, "follow": follow}]}


# 이 몸을 쓰는 이름 있는 적뿐인 종류(tools/assets/rust_body.py·cog_body.py)
KINDS = {
    "rust_mother": {"name": "녹물 어미", "role": "이름 있는 적(잠긴 수로)", "radius": 1.05, "height": 2.0, "hp": 240, "speed": 1.0, "run": 4.0, "aggro": 15, "leash": 32, "reach": 2.6, "arc": 100, "windup": 0.8, "recover": 1.1, "cd": 2.2, "dmg": 12, "exp": 40,
                    "scale": 1.45, "body": "rust_mother", "crystals": False, "atk": ["rz_wave", 0.9, 3.0], "stride": [0.84, 3.06], "wisp": "1a0d05"},
    "puff_lamp": {"name": "부푼 포자등", "role": "이름 있는 적(잠긴 수로)", "radius": 0.6, "height": 2.2, "hp": 140, "speed": 1.4, "run": 3.6, "aggro": 14, "leash": 30, "reach": 2.0, "arc": 100, "windup": 0.8, "recover": 1.0, "cd": 2.2, "dmg": 10, "exp": 30,
                  "scale": 1.2, "body": "puff_lamp", "fly": 0.15, "crystals": False, "atk": ["pz_swell", 1.2, 2.6], "stride": [1.4, 3.6], "wisp": "151005"},
    "half_giant": {"name": "깨다 만 거상", "role": "이름 있는 적(고대 룬 기관 홀)", "radius": 1.6, "height": 3.8, "hp": 420, "speed": 1.1, "run": 2.9, "aggro": 16, "leash": 34, "reach": 3.4, "arc": 100, "windup": 0.9, "recover": 1.2, "cd": 2.4, "dmg": 20, "exp": 60,
                   "scale": 1.55, "body": "half_giant", "crystals": False, "atk": ["hz_palm", 1.4, 3.2], "stride": [0.87, 2.04], "wisp": "14120e"},
    "grease_unit": {"name": "기름칠하는 기계", "role": "이름 있는 적(고대 룬 기관 홀)", "radius": 0.8, "height": 2.4, "hp": 310, "speed": 1.5, "run": 4.2, "aggro": 14, "leash": 32, "reach": 2.6, "arc": 100, "windup": 0.8, "recover": 1.0, "cd": 2.2, "dmg": 16, "exp": 45,
                    "scale": 1.15, "body": "grease_unit", "crystals": False, "atk": ["gz_arc", 1.2, 2.9], "stride": [1.5, 4.2], "wisp": "0d0c0a"},
    "frost_lamp": {"name": "서리 등", "role": "이름 있는 적(얼음 갇힌 저수조)", "radius": 0.6, "height": 2.6, "hp": 300, "speed": 1.4, "run": 3.9, "aggro": 14, "leash": 30, "reach": 2.2, "arc": 100, "windup": 0.8, "recover": 1.0, "cd": 2.2, "dmg": 16, "exp": 45,
                   "scale": 1.2, "body": "frost_lamp", "crystals": False, "atk": ["fz_ring", 1.3, 2.5], "stride": [1.4, 3.9], "wisp": "0b1014"},
}

MOVES = {
    # 사냥개 다루는 가스: 쇠고리 장대. 멀리 찌른 다음은 둘레를 도니 붙어야 산다
    "gas_leash": move("목줄 휘감기", "qg_leash", 2.7, (2, 9), 3, 6, 3.0, [line(1.05, 6.5, 1.3, 0.8, 0.8, "chainlash"), ring(1.95, 2.0, 5.2, 0.9)], [(0.1, 0.8, "in", 1.2)]),
    "gas_three": move("세 번 휘두르기", "qg_three", 3.0, (0, 5), 3, 5, 4.0, [fan(0.9, 3.8, 110, 0.7, ang=-25), fan(1.45, 3.8, 110, 0.7, ang=25), line(2.15, 4.8, 1.7, 1.0, 0.85, "slam")], [(0.1, 0.65, "in", 1.0), (1.05, 1.35, "in", 0.8), (1.6, 2.05, "in", 1.0)]),
    "gas_slam": move("사슬 내리박기", "qg_slam", 2.8, (0, 7), 3, 7, 3.0, [spot(1.2, 1.9, 1.0, 0.9, at=2.6), line(2.0, 4.6, 1.5, 0.8, 0.8, "chainlash", same=True)], [(0.1, 0.75, "in", 1.6), (1.6, 1.95, "out", 1.0)]),
    "gas_hounds": move("개 풀기", "qg_loose", 2.4, (0, 99), 2, 16, 3.0, [spot(1.25, 2.0, 0.6, 0.85)], [(0.1, 0.7, "out", 1.6)])
                  | {"acts": [{"t": 0.3, "do": "say", "when": "whistle"}, {"t": 1.2, "do": "summon", "kind": "chain_hound", "n": 2, "r": 4, "cap": 3}]},
    # 값 매기는 보른: 자물쇠 철퇴와 망토의 사슬, 배에 멘 장부
    "tally_whip": move("사슬 채찍 양쪽", "qx_whip", 2.8, (0, 6), 3, 5, 3.0, [fan(0.95, 5.6, 120, 0.8, ang=-35, fx="chainlash"), fan(1.75, 5.6, 120, 0.9, ang=35, fx="chainlash")], [(0.1, 0.7, "in", 1.0), (1.2, 1.6, "in", 0.9)]),
    "tally_price": move("값 매기기", "qx_price", 3.1, (0, 14), 3, 8, 3.0, [spot(round(1.1 + 0.6 * i, 2), r, d, 0.85, on="player", toss=arc(TAG, 0.8 + 0.2 * i, 0.5, how="drop", y=0.0, upright=True)) for i, (r, d) in enumerate(((1.6, 0.6), (1.6, 0.6), (2.3, 0.9)))], [(1.3, 1.65, "left", 0.7), (1.85, 2.2, "right", 0.7)]),
    "tally_snare": move("묶는 사슬", "qx_snare", 2.4, (0, 11), 3, 8, 3.0, [line(1.15, 10.5, 1.2, 0.6, 0.85, "chainlash", slow=0.25, linger=2.0, tick=0.5)], [(0.1, 0.8, "out", 0.8)]),
    "tally_tag": move("값표 박기", "qx_tag", 2.6, (0, 6), 2, 7, 3.0, [spot(1.1, 1.9, 0.8, 0.85, at=2.4, toss=arc(TAG, 1.5, 0.95, how="rise", straight=True)), spot(1.95, 3.0, 1.1, 0.85, "erupt", at=2.4, same=True)], [(0.1, 0.75, "in", 1.4), (1.35, 1.8, "out", 1.4)]),
    "tally_fence": move("사슬 담 세우기", "qx_fence", 3.0, (0, 99), 2, 14, 2.0, [line(1.5, 7.0, 0.9, 0.7, 1.1, "chainlash", ang=a, linger=4.5, tick=0.75, toss=FENCE) for a in (45, 135, 225, 315)]) | {"phase": 2},
    "tally_ledger": move("장부 넘기기", "qx_ledger", 4.0, (0, 99), 3, 16, 2.0, [ring(1.3, 4.0, 9.5, 0.9, 0.95), spot(2.2, 4.4, 0.9, 0.9), ring(3.1, 4.0, 9.5, 1.0, 0.9)]) | {"phase": 2},
    # 깃발 없는 기수: 등이 셋이던 방에서 배운 버릇. 그림자 셋(shade 0~2)은 늘 땅의 같은 쪽을 가리킨다 — 꽂으면 그 셋을 따라 갈라지고, 깃발도 그 끝에 떨어진다
    "flag_plant": move("깃대 꽂기", "qf_plant", 2.8, (0, 9), 3, 6, 2.0, [spot(1.0, 2.1, 0.9, 0.85)] + [line(1.95, 7.0, 1.3, 0.8, 0.9, "rune_beam") | {"shade": k} for k in range(3)]),
    "flag_sweep": move("깃대 넓게 쓸기", "qf_sweep", 2.8, (0, 7), 3, 6, 3.0, [ring(1.2, 2.2, 5.6, 0.9), spot(2.0, 2.3, 0.9, 0.8, "erupt")], [(0.1, 0.75, "in", 1.2)]),
    "flag_call": move("없는 깃발을 올리다", "qf_call", 3.8, (0, 99), 2, 13, 3.0, [spot(t, 2.4, 0.8, 0.9, "rune_burst", at=4.6, toss=arc(BANNER, 1.0, 0.7, how="drop", y=0.0, upright=True)) | {"shade": k} for k, t in enumerate((1.2, 1.75, 2.3))]
                      + [spot(3.0, 2.0, 1.0, 0.95, "rune_burst", on="player", toss=arc(BANNER, 1.15, 0.7, how="drop", y=0.0, upright=True))], [(2.4, 2.9, "out", 1.1)]),
    "flag_march": move("빈 깃대 앞세워 세 걸음", "qf_march", 3.7, (0, 11), 3, 8, 4.0, [line(1.05, 4.6, 1.2, 0.7, 0.85, "rush"), line(1.85, 4.6, 1.2, 0.8, 0.75, "rush"), line(2.75, 6.4, 1.4, 1.0, 0.85, "rush")], [(0.8, 1.05, "in", 2.2), (1.56, 1.85, "in", 2.2), (2.44, 2.75, "in", 2.6)]),
    # 할베르: 방패를 든 동안은 앞을 막고 밀고 들어온다. 무덤 곁에서는 모서리만 쓴다
    "halb_wall": move("방패로 밀고 들어오기", "qe_wall", 2.6, (0, 9), 3, 6, 2.0, [line(1.2, 6.4, 2.6, 0.9, 0.95, "rush")], [(0.1, 0.8, "out", 0.8), (0.95, 1.5, "in", 4.6)]) | {"brace": [0.3, 1.9, 130, 0.25]},
    "halb_ram": move("모서리로 후려치기", "qe_edge", 2.4, (0, 5), 3, 4, 5.0, [fan(0.95, 3.7, 110, 0.7, ang=-30), fan(1.6, 3.7, 110, 0.8, ang=30)], [(0.1, 0.7, "in", 1.2), (1.1, 1.45, "in", 0.8)]),
    "halb_plant": move("방패를 땅에 박다", "qe_plant", 2.9, (0, 99), 2, 10, 2.0, [fan(1.3, 8.0, 120, 1.1, 1.0, fx="erupt"), spot(1.3, 2.2, 1.1, 1.0, at=0.4, same=True)], [(0.1, 0.8, "in", 1.0)]) | {"brace": [1.3, 2.4, 150, 0.2]},
    "halb_bar": move("넓은 칼 돌려 치기", "qe_bar", 2.8, (0, 6), 3, 5, 3.0, [fan(1.05, 4.8, 120, 0.8, 0.85, ang=-40), fan(1.9, 4.8, 120, 0.9, 0.85, ang=40)], [(0.1, 0.8, "in", 1.0), (1.4, 1.75, "in", 1.0)]),
    "halb_oath": move("맹세 읊기", "qn_oath", 4.0, (0, 99), 3, 14, 2.0, [ring(1.35, 4.2, 9.5, 0.9, 0.95), spot(2.25, 4.6, 0.9, 0.9), ring(3.1, 3.0, 8.5, 1.0, 0.85)], []) | {"phase": 2},
    "halb_rush": move("달려들어 세 번 베기", "qn_rush", 3.0, (0, 9), 3, 5, 5.0, [fan(0.85, 3.8, 110, 0.7, 0.75, ang=15), fan(1.3, 3.8, 110, 0.7, 0.75, ang=-15), line(2.05, 5.6, 1.8, 1.0, 0.8, "slam")], [(0.45, 0.8, "in", 3.0), (1.0, 1.25, "in", 1.2), (1.7, 2.0, "in", 1.4)]) | {"phase": 2},
    "halb_shards": move("방패 조각 쳐 보내기", "qn_shards", 2.7, (0, 13), 3, 7, 4.0, [spot(t, 1.7, d, 0.85, on="player", scatter=sc, toss=arc("nm_t_doorshard", 1.0, 0.45, lift=1.4)) for t, d, sc in ((1.15, 0.6, 0.0), (1.5, 0.6, 2.4), (1.85, 0.8, 0.0))], [(0.1, 0.7, "out", 1.6)]) | {"phase": 2},
    "halb_cross": move("옆으로 흘리고 되치기", "qn_cross", 2.6, (0, 7), 3, 5, 4.0, [fan(1.1, 4.0, 120, 0.8, 0.85), line(1.7, 7.0, 1.3, 1.0, 0.75, "rush")], [(0.3, 0.75, "left", 1.6), (1.46, 1.7, "in", 1.4)]) | {"phase": 2},
    # 길 잃은 등짐꾼: 짐이 그를 끌고 다닌다. 던지고 나면 빈손이고, 비틀거림은 늘 한 번 더 온다
    "pack_throw": move("등짐 던지기", "pk_throw", 3.0, (0, 12), 3, 6, 3.0, [spot(1.35, 2.3, 1.0, 1.0, on="player", toss=arc("nm_t_bale", 1.15, 1.2, lift=2.4))], [(1.4, 1.75, "in", 0.9)]),
    "pack_lamp": move("등 흔들며 길 찾기", "pk_lamp", 2.8, (0, 7), 2, 7, 3.0, [fan(1.1, 6.4, 80, 0.7, 0.85, ang=32, fx="rune_beam"), fan(1.95, 6.4, 80, 0.8, 0.8, ang=-32, fx="rune_beam")], [(0.1, 0.75, "in", 1.0), (1.3, 1.65, "in", 0.7)]),
    "pack_stagger": move("등짐에 눌려 비틀거리기", "pk_stagger", 3.2, (0, 9), 3, 7, 3.0, [line(1.15, 5.0, 1.9, 0.9, 0.9, "rush"), line(2.0, 5.6, 2.1, 1.1, 0.8, "slam")], lunges=[(0.92, 1.15, 3.0), (1.74, 2.0, 3.4)]),
    # 셋째 줄 방패: 줄을 맞춰 걷던 걸음 그대로 싸운다
    "row_step": move("줄 맞춰 한 걸음", "ln_step", 3.3, (0, 8), 3, 5, 3.0, [line(1.1, 4.4, 1.5, 0.6, 0.85, "rush"), line(1.8, 4.4, 1.5, 0.7, 0.7 + 0.05, "rush"), line(2.5, 5.6, 1.6, 1.0, 0.8, "rush")], [(0.85, 1.1, "in", 1.3), (1.55, 1.8, "in", 1.3), (2.22, 2.5, "in", 2.2)]) | {"brace": [0.3, 2.5, 110, 0.3]},
    "row_edge": move("방패 쐐기로 찍고 젖히기", "ln_edge", 2.5, (0, 4.5), 3, 5, 4.0, [spot(0.95, 1.9, 0.8, 0.8, at=1.7), fan(1.65, 3.9, 115, 0.8, ang=20)], [(0.1, 0.7, "in", 1.2)]),
    "row_cut": move("세 번 베기", "ln_cut", 3.0, (0, 6), 3, 5, 4.0, [fan(0.9, 3.8, 110, 0.6, 0.8, ang=14), fan(1.4, 3.8, 110, 0.6, 0.75, ang=-14), line(2.1, 5.2, 1.7, 1.0, 0.85, "slam")], [(0.55, 0.85, "in", 1.2), (1.1, 1.35, "in", 0.8), (1.8, 2.05, "in", 1.4)]),
    "row_brace": move("빈 옆자리를 메우다", "ln_brace", 3.0, (0, 6), 2, 8, 2.0, [fan(1.15, 4.0, 120, 0.9, 1.0, ang=-80, fx="slam"), line(2.1, 5.0, 2.4, 1.0, 0.9, "rush")], [(0.1, 0.8, "in", 0.8), (1.85, 2.1, "in", 1.8)]) | {"brace": [1.5, 2.5, 120, 0.3]},
    "row_call": move("줄을 부르다", "ln_call", 3.1, (0, 99), 2, 12, 2.0, [spot(1.3, 1.5, 0.9, 1.0, at=3.0, side=q, toss=arc("nm_o_rowshield", 1.5, 1.1, how="drop", y=1.2, upright=True)) for q in (-3.4, 0.0, 3.4)]
                     + [spot(2.2, 1.5, 0.9, 1.0, at=5.6, side=q, toss=arc("nm_o_rowshield", 1.5, 0.8, how="drop", y=1.2, upright=True)) for q in (-1.7, 1.7)] + [spot(2.2, 2.0, 0.8, 0.9)]) | {"phase": 2},
    # 녹물 어미: 물알(roe 0 왼앞 · 1 오른앞 · 2 왼뒤 · 3 오른뒤)이 남은 만큼 물결 줄이 는다. 줄 사이 마른 자리가 늘 있다
    "rust_wave": move("녹물 밀어 올리기", "rz_wave", 3.0, (0, 12), 3, 7, 3.0, [line(0.9, 11.0, 1.4, 0.7, 0.85, "splash")] + [line(0.9, 11.0, 1.4, 0.7, 0.85, "splash", ang=a) | {"roe": k} for a, k in ((-40, 0), (40, 1))]
                      + [line(1.5, 11.0, 1.4, 0.7, 0.8, "splash", ang=-20, same=True), line(1.5, 11.0, 1.4, 0.7, 0.8, "splash", ang=20, same=True) | {"roe": 3}]
                      + [line(2.1, 12.0, 1.7, 0.9, 0.85, "splash", same=True)] + [line(2.1, 12.0, 1.7, 0.9, 0.85, "splash", ang=a, same=True) | {"roe": k} for a, k in ((-40, 2), (40, 3))]),
    "rust_dive": move("녹물 속으로", "rz_dive", 3.2, (0, 14), 3, 8, 3.0, [spot(2.0, 2.7, 1.2, 0.95, "splash")]) | dip(0.6, 1.85, 1.02, 10.5),
    "rust_brood": move("물알 터뜨리기", "rz_brood", 4.3, (0, 99), 2, 13, 2.0, [spot(t, 2.3, 0.8, 0.9, "splash", at=a, side=q, toss=arc(ROE, 1.15, 0.5, lift=1.5)) | {"roe": k} for t, a, q, k in ((1.1, 1.8, -3.0, 0), (1.8, 1.8, 3.0, 1), (2.5, -1.6, -3.0, 2), (3.2, -1.6, 3.0, 3))]
                       + [spot(3.2, 1.9, 0.8, 0.9, "splash", at=2.6)]),
    "rust_tongue": move("녹물 묻은 혀로 훑기", "rz_tongue", 2.8, (0, 6.5), 3, 7, 3.0, [line(0.85, 6.4, 1.1, 0.7, 0.8, "rush"), fan(1.6, 5.4, 115, 0.9, 0.8, ang=22)], [(0.1, 0.65, "in", 1.0)]),
    # 부푼 포자등: 제 빛이 닿는 데까지가 위험하다
    "glow_swell": move("부풀어 비추기", "pz_swell", 2.6, (0, 9), 3, 7, 3.0, [spot(1.2, 4.0, 1.0, 1.0, "rune_burst")], [(0.1, 0.65, "in", 1.4)]),
    "glow_drift": move("떠서 다가오기", "pz_drift", 2.2, (0, 12), 3, 6, 3.0, [line(1.15, 5.4, 1.8, 0.6, 0.85, "rush"), line(1.4, 5.4, 1.8, 0.4, 0.8, "tendril", same=True, linger=2.4, tick=0.6)], lunges=[(0.78, 1.18, 4.4)]),
    # 기름칠하는 기계: 뿌린 기름 위를 미끄러지다 담에 박히면 스스로 못 나온다
    "grease_arc": move("기름칠 팔 돌리기", "gz_arc", 2.9, (0, 7), 3, 6, 3.0, [ring(1.2, 2.3, 5.6, 0.9, 0.9), spot(2.1, 2.7, 0.8, 0.8, "swipe")], [(0.5, 0.95, "in", 1.2)]),
    "grease_slip": move("미끄러져 들이받기", "gz_slip", 2.6, (3, 13), 3, 7, 3.0, [line(1.3, 11.0, 2.1, 1.1, 1.0, "rush")], lunges=[(1.28, 1.54, 5.0), (1.54, 1.8, 5.0)]),
    "grease_spark": move("기름 끼얹고 불씨 긁기", "gz_spark", 2.6, (0, 14), 3, 9, 4.0, [spot(1.05 + 0.25 * i, 2.5, 0.8, 0.6, "blast", at=4.6, side=q, fuse=0.85, linger=1.6, tick=0.5, toss=arc(OIL, 0.8, 0.85, lift=1.6, flat=4.4)) for i, q in enumerate((-4.2, 0.0, 4.2))]
                         + [line(1.7, 6.6, 1.1, 0.7, 0.8, "rush")]),
    # 서리 등: 제가 얼린 바닥에는 저도 미끄러진다(FoeRules rime)
    "frost_hop": move("얼음 디딤 세 번", "fz_hop", 3.3, (0, 12), 3, 6, 7.0, [spot(t, 1.9, 0.75, 0.75, "ice", at=4.0) for t in (1.1, 1.85, 2.6)], lunges=[(0.72, 1.08, 4.0), (1.47, 1.83, 4.0), (2.22, 2.58, 4.0)]),
    "frost_ring": move("서리 테두리", "fz_ring", 2.5, (0, 9), 3, 9, 2.0, [ring(1.3, 2.8, 5.0, 0.9, 1.0) | {"fx": "ice", "slow": 0.2}]),
    "frost_beam": move("언 불빛 쏘기", "fz_beam", 2.9, (0, 13), 3, 8, 2.0, [line(t, 11.0, 1.4, 0.7, 0.8, "rune_beam", ang=a, same=i > 0) for i, (t, a) in enumerate(((1.3, 32), (1.7, 0), (2.1, -32)))], [(0.1, 0.45, "out", 1.0)]),
    # 얼음 낚는 자: 뚫은 구멍 곁에서 기술을 쓰면 입질로 안다(FoeRules holes)
    "hole_line": move("얼음 구멍 잇기", "iz_holes", 3.0, (0, 12), 3, 7, 3.0, [spot(round(1.1 + 0.35 * i, 2), 1.5, 0.7, 0.85, "erupt", at=2.0 + 2.3 * i) for i in range(4)]),
    "hole_hook": move("낚싯바늘 던지기", "iz_hook", 2.9, (0, 13), 3, 7, 3.0, [line(1.2, 11.0, 1.2, 0.8, 0.9, "rush", slow=0.2, toss=arc("nm_t_icehook", 1.0, how="leash", far=10.5, back=0.8)), line(2.0, 11.0, 1.9, 0.7, 0.75, "swipe", same=True)], [(0.1, 0.4, "left", 1.0)]),
    "hole_wait": move("입질 기다리기", "iz_wait", 3.3, (0, 99), 2, 14, 1.0, [spot(2.3, 4.6, 1.2, 1.4, "erupt")]),
    "angler_slab": move("얼음장 뒤집기", "iz_slab", 2.9, (0, 7), 3, 8, 3.0, [fan(1.3, 5.0, 100, 1.0, 0.95, "ice"), line(2.0, 8.0, 3.2, 1.0, 0.8, "slam")], [(0.05, 0.35, "in", 1.1), (1.5, 2.0, "in", 2.0)]),
    "angler_lamp": move("가라앉은 등 던지기", "iz_lamp", 2.2, (0, 14), 3, 8, 4.0, [spot(1.55, 2.6, 0.9, 0.75, "blast", on="player", fuse=0.8, toss=arc("nm_t_drownlamp", 1.0, 0.8, lift=2.2))], [(1.2, 1.7, "out", 1.4)]),
    # 깨다 만 거상: 두 손이 발이다. 오른쪽(다듬은 쪽)에서는 룬이, 왼쪽(자연석)에서는 돌이 나온다. safe = 등짐 곁(FoeRules bales)
    "half_palm": move("한 손으로 막기", "hz_palm", 3.2, (0, 10), 3, 7, 3.0, [spot(1.4, 3.0, 1.2, 1.1, at=3.6) | SAFE, ring(2.2, 3.0, 5.8, 0.8, 0.8) | {"at": 3.6} | SAFE], [(0.35, 1.2, "in", 1.4)]),
    "half_rake": move("폈다가 쥐기", "hz_rake", 3.4, (0, 10), 3, 9, 2.0, [line(1.3, 9.0, 1.25, 0.7, 1.0, "crack", ang=a) | SAFE for a in (-56, -28, 0, 28, 56)] + [spot(2.3, 2.7, 1.2, 0.95, at=3.4) | SAFE], [(0.3, 1.1, "out", 0.9), (1.8, 2.25, "in", 1.3)]),
    "half_sweep": move("밑돌째 돌아 쓸기", "hz_sweep", 3.0, (0, 8), 3, 8, 2.0, [ring(1.45, 3.0, 7.6, 1.0, 1.1) | {"fx": "swipe"} | SAFE], [(0.2, 1.0, "in", 1.2)]),
    "half_haul": move("몸을 끌고 가다", "hz_haul", 3.3, (4, 16), 3, 6, 3.0, [line(1.3, 4.4, 3.4, 0.8, 0.95, "crack") | SAFE, spot(2.3, 3.6, 1.1, 0.95, at=0.6) | SAFE], lunges=[(0.95, 1.3, 3.2), (1.95, 2.3, 3.8)]),
    "half_core": move("반쪽 룬 쏘기", "hz_core", 3.4, (0, 14), 3, 11, 1.0, [line(round(1.5 + 0.25 * i, 2), 12.0, 1.5, 0.8, 1.0, "rune_beam", ang=a, same=i > 0) for i, a in enumerate((72, 50, 28, 6, -16))], [(0.05, 0.48, "out", 1.0)]),
    "half_sway": move("어쩔 줄 모르기", "hz_sway", 3.7, (0, 99), 2, 13, 1.0, [fan(1.3, 7.0, 120, 0.9, 1.0, "slam", ang=62) | SAFE, fan(2.3, 7.0, 120, 0.9, 0.95, "slam", ang=-62, same=True) | SAFE]) | {"phase": 2},
    "half_elbow": move("돌 팔꿈치 내리찍기", "hz_elbow", 3.0, (0, 9), 3, 7, 3.0, [spot(1.2, 2.8, 1.1, 1.0, at=2.8, side=-1.0) | SAFE]
                       + [spot(round(1.95 + 0.2 * i, 2), 1.8, 0.6, 0.9, "rock", on="player", scatter=sc, toss=arc("rock_dark_b", 0.9, 0.5, lift=2.0)) | SAFE for i, sc in enumerate((0.0, 3.2, 3.2, 3.2))], [(0.2, 0.95, "in", 1.2)]) | {"phase": 2},
    "half_rise": move("밑돌을 들어 깨뜨리기", "hz_rise", 3.7, (0, 99), 2, 24, 1.0, [spot(2.0, 5.2, 1.2, 1.2, "erupt") | SAFE] + [spot(round(2.7 + 0.25 * i, 2), 2.0, 0.7, 0.95, "rock", on="player", scatter=sc, toss=arc("rock_dark_b", 1.1, 0.5, how="drop", y=0.0)) | SAFE for i, sc in enumerate((0.0, 2.6, 0.0))]) | {"phase": 2},
    "glow_blink": move("꺼졌다 물 위에 다시 켜지기", "pz_blink", 3.0, (0, 12), 3, 10, 3.0, [spot(1.75, 2.9, 0.9, 0.95, "rune_burst"), ring(2.45, 2.9, 5.2, 0.7, 0.8)]) | dip(0.42, 1.55, 0.78, 10.0),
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
    "chain_tally": {"name": "값 매기는 보른", "relic": "chaincape", "kind": "slaver", "tier": "mid", "moves": ["tally_whip", "tally_price", "tally_snare", "tally_tag", "tally_fence", "tally_ledger"], "tint": [0.86, 0.8, 0.78],
                   "build": dict(wide=1.14, tall=1.06, chest=1.22, hunch=-6, shoulder=0.06), "cap": "tagcrown", "held": "padlock", "scale": 1.56, "relic_fit": [0.0, 0.0, 0.92], "keeper": True, "flees": True, "hp_k": 1.25,
                   "lines": {"spot": "팔 하나에 룬 둘, 등은 넷. 너는 뼈 값만 쳐 주마.", "half": "내 물건에 흠을 내? 네 가죽으로 갚아라!", "death": "잠깐, 잠깐! 값을 불러, 얼마든 줄 테니!"},
                   "seq": {"gap": [1.1, 2.0], "phases": [
                       {"at": 1.0, "name": "", "bar": bar([("tally_whip", 1)], [("tally_price", 1)], [("tally_tag", 1), ("tally_snare", 1)], [("tally_whip", 1), ("tally_snare", 1)], [("tally_tag", 1), ("tally_price", 1)])},
                       {"at": 0.5, "name": "", "open": "tally_fence", "gap": [0.9, 1.6], "bar": bar([("tally_whip", 1), ("tally_tag", 1)], [("tally_ledger", 1)], [("tally_snare", 1), ("tally_price", 1)], [("tally_tag", 1), ("tally_whip", 1)], [("tally_fence", 1)])}]}},
    "hama_flagless": {"name": "깃발 없는 기수", "relic": "flagcase", "kind": "crown_spear", "tier": "named", "moves": ["flag_plant", "flag_sweep", "flag_call", "flag_march"], "tint": [0.88, 0.86, 0.9],
                      "build": dict(wide=0.96, tall=1.08, hunch=-4), "cap": "plumeless", "held": "flagpole", "scale": 1.46, "relic_fit": [0.0, 0.0, 0.92], "hp_k": 1.5,
                      "lines": {"spot": "깃발 아래 서라! …깃발이, 어디 갔지.", "half": "봐라, 아직 펄럭이고 있다. 저 소리가 안 들리나!", "death": "줄을… 맞춰라. 왕께서 보신다…"},
                      "seq": {"gap": [1.1, 2.0], "phases": [
                          {"at": 1.0, "name": "", "bar": bar([("flag_march", 1)], [("flag_plant", 1)], [("flag_sweep", 1)], [("flag_call", 1)])},
                          {"at": 0.5, "name": "", "open": "flag_call", "gap": [0.9, 1.6], "bar": bar([("flag_sweep", 1), ("flag_march", 1)], [("flag_plant", 1)], [("flag_march", 1), ("flag_sweep", 1)], [("flag_call", 1)])}]}},
    "hama_halb": {"name": "방패 든 맹세꾼 할베르", "relic": "oathspade", "kind": "crown_spear", "tier": "mid", "moves": ["halb_wall", "halb_ram", "halb_plant", "halb_bar", "halb_oath", "halb_rush", "halb_shards", "halb_cross"], "tint": [0.92, 0.88, 0.8],
                  "build": dict(wide=1.12, tall=1.04, chest=1.12, shoulder=0.04), "cap": "oathband", "held": "gravesword", "off": "oathdoor", "scale": 1.56, "relic_fit": [0.0, 0.0, 0.92], "keeper": True, "hp_k": 1.2,
                  "lines": {"spot": "거기 멈춰라. 그 앞은 사람이 누운 자리다.", "half": "맹세는 여기까지다. 이제 내 손으로 막겠다.", "death": "방패를… 저 돌에 기대 다오."},
                  "seq": {"gap": [1.1, 2.0], "phases": [
                      {"at": 1.0, "name": "", "bar": bar([("halb_wall", 1)], [("halb_ram", 1), ("halb_bar", 1)], [("halb_plant", 1)], [("halb_bar", 1), ("halb_wall", 1)], [("halb_ram", 1)])},
                      {"at": 0.5, "name": "", "gap": [0.8, 1.4], "bar": bar([("halb_rush", 1)], [("halb_cross", 1), ("halb_shards", 1)], [("halb_rush", 1), ("halb_cross", 1)], [("halb_shards", 1)], [("halb_oath", 1)])}]}},
    "glim_pack": {"name": "길 잃은 등짐꾼", "relic": "packtower", "kind": "miner", "tier": "minor", "moves": ["pack_throw", "pack_lamp", "pack_stagger"], "tint": [0.92, 0.88, 0.8],
                  "build": dict(wide=1.0, tall=1.0, hunch=10), "cap": "browstrap", "held": "waylamp", "hp_k": 1.4, "scale": 1.42, "relic_fit": [0.0, 0.0, 0.94],
                  "lines": {"spot": "여기가 몇째 갈림길이오? 방금도… 여기였는데.", "half": "짐은 안 되오! 이건 다 임자가 있소!", "death": "열째 짐… 거기… 그대로 있을 거요…"}},
    "glim_row": {"name": "셋째 줄 방패", "relic": "rowlinks", "kind": "garrison_husk", "tier": "named", "moves": ["row_step", "row_edge", "row_cut", "row_brace", "row_call"], "tint": [0.9, 0.9, 0.94],
                 "build": dict(wide=1.05, tall=1.04, chest=1.06), "cap": "rowhelm", "held": "rowblade", "off": "rowshield", "hp_k": 1.1, "scale": 1.5, "relic_fit": [0.0, 0.0, 0.94],
                 "lines": {"spot": "셋째 줄, 간격 좁혀라.", "half": "왼쪽! 왼쪽이 비었다! 누구 없나!", "death": "…해산. 다들, 수고했다."},
                 "seq": {"gap": [1.0, 1.8], "phases": [
                     {"at": 1.0, "name": "", "bar": bar([("row_step", 1)], [("row_edge", 1), ("row_cut", 1)], [("row_brace", 1)], [("row_cut", 1), ("row_edge", 1)])},
                     {"at": 0.5, "name": "", "open": "row_call", "gap": [0.9, 1.5], "bar": bar([("row_step", 1)], [("row_cut", 1), ("row_edge", 1)], [("row_brace", 1), ("row_step", 1)], [("row_call", 1)])}]}},
    "rust_mother": {"name": "녹물 어미", "kind": "rust_mother", "tier": "named", "beast": True, "moves": ["rust_wave", "rust_tongue", "rust_brood", "rust_dive"], "no_crown": True, "scale": 1.45, "hp_k": 1.1, "lines": {}, "edge": [0.86, 0.62, 0.42, 0.26, 0.08],
                    "seq": {"gap": [1.0, 1.9], "phases": [
                        {"at": 1.0, "name": "", "bar": bar([("rust_wave", 1)], [("rust_tongue", 1)], [("rust_wave", 1), ("rust_tongue", 1)], [("rust_dive", 1)])},
                        {"at": 0.5, "name": "", "open": "rust_brood", "gap": [0.8, 1.6], "bar": bar([("rust_wave", 1)], [("rust_dive", 1)], [("rust_tongue", 1), ("rust_wave", 1)], [("rust_brood", 1)])}]}},
    "glow_puff": {"name": "부푼 포자등", "kind": "puff_lamp", "tier": "minor", "beast": True, "moves": ["glow_swell", "glow_drift", "glow_blink"], "no_crown": True, "scale": 1.2, "lines": {}, "edge": [0.90, 0.80, 0.52, 0.22, 0.05]},
    "cog_grease": {"name": "기름칠하는 기계", "kind": "grease_unit", "tier": "minor", "beast": True, "moves": ["grease_arc", "grease_slip", "grease_spark"], "no_crown": True, "scale": 1.15, "lines": {}, "edge": [0.95, 0.62, 0.20, 0.30, 0.10]},
    "cis_frost": {"name": "서리 등", "kind": "frost_lamp", "tier": "minor", "beast": True, "moves": ["frost_hop", "frost_ring", "frost_beam"], "no_crown": True, "scale": 1.2, "lines": {}, "edge": [0.70, 0.88, 1.0, 0.60, 0.25]},
    "cis_angler": {"name": "얼음 낚는 자", "relic": "lampcatch", "kind": "raider", "tier": "named", "moves": ["hole_line", "hole_hook", "hole_wait", "angler_slab", "angler_lamp"], "tint": [0.86, 0.92, 0.98],
                   "build": dict(wide=1.06, tall=1.0, hunch=12), "cap": "frosthood", "held": "auger", "hp_k": 1.1, "scale": 1.46, "relic_fit": [0.0, 0.0, 0.94],
                   "lines": {"spot": "쉿. 발소리 죽여. 밑에서 듣는다.", "half": "물었다! 이번엔 진짜라고!", "death": "…제일 큰 놈이, 아직 밑에…"},
                   "seq": {"gap": [1.0, 1.8], "phases": [
                       {"at": 1.0, "name": "", "bar": bar([("hole_line", 1)], [("hole_hook", 1), ("angler_lamp", 1)], [("angler_slab", 1)], [("hole_wait", 1), ("hole_hook", 1)])},
                       {"at": 0.5, "name": "", "open": "hole_wait", "gap": [0.9, 1.5], "bar": bar([("hole_line", 1)], [("angler_lamp", 1), ("angler_slab", 1)], [("hole_hook", 1), ("hole_line", 1)], [("hole_wait", 1)])}]}},
    "cog_half": {"name": "깨다 만 거상", "kind": "half_giant", "tier": "mid", "beast": True, "hp_k": 1.25, "moves": ["half_palm", "half_rake", "half_sweep", "half_haul", "half_core", "half_sway", "half_elbow", "half_rise"], "no_crown": True, "scale": 1.55, "lines": {}, "edge": [1.0, 0.90, 0.64, 0.40, 0.18],
                 "seq": {"gap": [1.1, 2.0], "phases": [
                     {"at": 1.0, "name": "", "bar": bar([("half_haul", 1)], [("half_palm", 1), ("half_rake", 1)], [("half_sweep", 1)], [("half_core", 1), ("half_palm", 1)])},
                     {"at": 0.5, "name": "", "open": "half_rise", "gap": [0.9, 1.7], "bar": bar([("half_haul", 1)], [("half_sway", 1), ("half_elbow", 1)], [("half_rake", 1), ("half_palm", 1)], [("half_core", 1), ("half_sweep", 1)], [("half_elbow", 1), ("half_sway", 1)])}]}},
}

# 몸에 박힌 룬 하나(named_wanderers.py HEARTS와 같은 칸)
HEARTS = {
    "chain_gas": ["hunt", "spine_03", [0.0, 1.40, 0.30], [45, 0], 0.24],
    "chain_tally": ["chain", "spine_03", [0.0, 1.46, 0.32], [45, 0], 0.30],
    "hama_flagless": ["echo", "spine_03", [0.0, 1.40, 0.30], [45, 0], 0.24],
    "glim_pack": ["burst", "spine_03", [0.0, 1.32, 0.30], [40, 0], 0.22],
    "glim_row": ["sweep", "spine_03", [0.0, 1.42, 0.30], [45, 0], 0.24],
    "rust_mother": ["gust", "body", [0.0, 1.06, -0.42], [-35, 180], 0.26],
    "glow_puff": ["lamp", "cap", [0.0, 1.62, 0.36], [30, 0], 0.18],
    "cog_grease": ["gust", "body", [0.0, 1.20, -0.30], [-35, 180], 0.18],
    "cis_frost": ["lamp", "body", [0.0, 1.90, 0.40], [20, 0], 0.17],
    "cis_angler": ["echo", "spine_03", [0.0, 1.38, 0.30], [45, 0], 0.22],
    "cog_half": ["awaken", "chest", [-0.30, 1.72, 0.44], [10, 0], 0.22],
    "hama_halb": ["endure", "spine_03", [0.0, 1.42, 0.30], [45, 0], 0.26],
}

RULES = {
    # 개마다 [이름, 목줄 색]. every = 다음 이름까지, hold = 불린 개가 덤비는 동안, stun = 불린 개를 잃고 말을 잃는 동안(초)
    "chain_gas": {"names": {"kind": "chain_hound", "r": 26.0, "first": 1.5, "every": 1.6, "hold": 3.4, "stun": 5.0, "cry": ", 물어!",
                            "list": [["누렁이", [1.0, 0.72, 0.2]], ["흰코", [0.95, 0.95, 0.9]], ["쑥대", [0.3, 0.85, 0.7]], ["보라", [0.7, 0.5, 1.0]], ["이끼", [0.45, 0.8, 0.3]], ["달무리", [0.45, 0.62, 1.0]]]}},
    "chain_tally": {"debt": {"move": "tally_ledger", "full": 5, "off": 2, "max": 3, "again": 15.0, "tear": 4, "slow": 0.2}},
    # 옆자리: 그의 왼쪽(arc = 앞에서 왼쪽으로 잰 각) r 안에 t초 서 있으면, 하던 기술을 마치고 hold초 동안 앞만 본다
    "glim_row": {"beside": {"r": 2.8, "arc": [45, 135], "t": 0.5, "hold": 2.2, "cd": 10.0, "max": 4, "say": ["왔나. 붙어 서라.", "발 맞춰라. 하나, 둘.", "늦었다. 자리 지켜."]}},
    # 그림자 셋의 첫 각(도, 땅의 +x에서)과 길이. 기술의 shade 칸 = 몇째 그림자를 따라가나
    "hama_flagless": {"shade": {"n": 3, "deg": 30.0, "len": 6.2}},
    # 물알: 붙은 쪽에서 hp의 share만큼 때리면 터진다. flinch = 그때 움찔하는 초(기술 도중이면 없다)
    "rust_mother": {"roe": {"share": 0.045, "flinch": 1.3}},
    # 등짐: 처음 선 자리 둘레 r에 셋(도). 곁(near) 안에 선 이는 치지 못한다 — 손을 비키다 reel초 비틀거리고, 그 짐은 터진다. again = 다음 짐이 지켜 주기까지
    "cog_half": {"bales": {"r": 7.0, "deg": [100, 220, 340], "near": 2.0, "reel": 2.6, "again": 14.0}},
    # 서리 테두리가 남은 life초 안에 그 위로 뛰어내리면 미끄러진다
    "cis_frost": {"rime": {"from": "frost_ring", "on": "frost_hop", "life": 12.0, "t": 2.3}},
    # 뚫은 구멍 near 안에서 기술을 쓰면 입질로 안다: t초 등을 보이고 줄을 당긴다. again = 다음 헛입질까지
    "cis_angler": {"holes": {"move": "hole_line", "near": 2.2, "life": 20.0, "t": 2.4, "again": 9.0}},
    # 미끄러지다 담에 막히면 박힌다
    "cog_grease": {"stuck": {"move": "grease_slip", "t": 2.3}},
    # 무덤: 처음 선 자리에서 옮긴 곳, near 안에 서면 only 하나만 쓴다(phase 단계까지). 단계가 넘어가면 방패가 깨진다
    "hama_halb": {"grave": {"at": [0.0, -3.4], "near": 2.0, "only": "halb_ram", "broken": 2.4, "say": "거기서 비켜라. 밟는 자리가 아니다."}},
}


def main():
    bal = json.loads(BAL.read_text())
    n = bal["named"]
    bal["enemies"].update(KINDS)
    n["moves"].update(MOVES)
    n.setdefault("rules", {}).update(RULES)
    for k, f in FOES.items():   # 몸가짐·걸음·동작 표는 anim/named_anims.py가 넣은 것을 지킨다
        n["foes"][k] = {**{q: v for q, v in n["foes"].get(k, {}).items() if q in ("manner", "gaits", "anims")}, **f, "heart": HEARTS[k]}
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
