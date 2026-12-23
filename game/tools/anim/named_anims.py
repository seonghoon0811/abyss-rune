#!/usr/bin/env python3
"""이름 있는 적의 몸가짐과 기술 동작을 balance.json named.foes에 넣는다(g1.3.302).

보스 몸마다 짠 동작(boss_moves.res) 가운데 그 사람이 지닌 물건과 몸에 맞는 것을 고르고, 동작이 닿는 순간을 기술의 판정 순간에 맞춘다.
  python3 tools/anim/named_anims.py        # game 폴더에서
HIT = 동작마다 몸이 닿는 순간(초, boss.moves의 판정과 같음).
MOVES = 사람마다 {기술: [(동작, 닿는 순간 번호, 판정 초)…]}.
"""
import json
from pathlib import Path

BAL = Path(__file__).resolve().parents[2] / "data" / "balance.json"

HIT = {
    "g_sweep": [0.96, 1.76, 3.0], "g_slab": [1.46, 1.95], "g_throw": [1.95], "g_knock": [1.1, 2.0, 2.9], "g_stomp": [0.95],
    "g_leap": [1.55], "g_hammer": [1.25, 2.05, 2.9], "g_break": [1.62], "gf_flail": [0.85, 1.4, 1.95, 2.85], "gf_push": [0.97],
    "mr_swing": [1.0, 1.75, 2.65], "mr_pick": [1.3, 2.9], "mr_chain": [1.05], "mr_ram": [1.2, 1.62], "mr_quake": [1.25, 1.95, 2.6],
    "mr_whirl": [1.25], "mr_order": [3.6], "mf_rage": [0.85, 1.5, 2.15, 3.1],
    "cl_vent": [1.2, 2.2, 3.1], "cl_over": [1.3, 2.0, 2.7], "cl_press": [1.0, 1.75, 2.9],
    "lk_swing": [0.95, 1.7, 2.75], "lk_hook": [1.0, 1.8], "lk_plant": [1.1, 2.1], "lk_spark": [2.0, 2.55, 3.1], "lk_shine": [1.7, 2.6],
    "lk_call": [2.6], "lk_pour": [1.5, 2.3, 3.1], "lf_flurry": [0.8, 1.4, 2.0, 3.0], "lf_dash": [1.2],
    # 손에 쥔 것마다 짠 공격(tools/anim/weapon_clips.gd): 닿는 때가 기술의 판정 때와 같아 제 빠르기로 튼다
    "wc_sweep": [1.0], "wc_call": [1.1], "wc_rain": [0.95, 1.4, 1.85, 2.3], "wk_swing2": [0.8, 1.35], "wk_splash": [1.0], "wk_spin": [0.95, 1.45, 1.95],
    "ws_lash3": [0.85, 1.25, 1.78], "ws_row": [0.95, 1.59, 2.3], "ws_toss": [1.1, 1.75], "ws_wake": [1.1],
}

CLIPS = {"g": "g", "gf": "g", "mr": "mr", "mf": "mr", "lk": "lk", "lf": "lk", "wd": "g", "wo": "mr"}
RUNS = {"wd": "wd_run", "wo": "wo_run"}   # 맞고 쓰러지는 몸짓은 빌리고 달리기는 제 것

# 걸음 묶음 · 빠르기 · 기술 사이에 하는 일. look/stare = 그 사람의 버릇.
MANNER = {
    "abbey_dor": [("g", 1.5, "press3 circle2 stare2", {"stare": "g_look"})],                  # 맷돌이 무거워 느리게 밀고 들어옴
    "abbey_boos": [("wo", 1.5, "press3 circle2 look2", {"look": "mr_bark"})],                 # 줄을 서라고 부름
    "abbey_mion": [("lk", 1.6, "back3 circle3 stare2", {"stare": "lk_cup"})],                 # 물러나 손에 든 것을 셈
    "abbey_kaz": [("gf", 2.4, "circle4 back2 press2", {})],                                   # 담을 넘던 사람: 쉬지 않고 돎
    "abbey_odan": [("lk", 1.5, "circle3 back2 look3", {"look": "lk_look"})],                  # 까마귀를 올려다봄
    "abbey_ben": [("wd", 1.6, "press3 circle2 look2", {"look": "g_look"})],                    # 묏자리를 돌아봄
    "abbey_hagen": [("gf", 1.7, "circle3 press2 stare2", {})],                                # 고리등이 기울지 않게 꼿꼿이
    "abbey_yurie": [("lk", 1.5, "back3 circle2 stare3", {"stare": "lk_cup"})],                # 손에서 심지를 꼼
    "abbey_ire": [("lf", 1.8, "circle3 look2 back2", {"look": "lf_look"})],                   # 난간 너머를 살핌
    "abbey_morte": [("lk", 1.5, "back3 circle2 stare3", {"stare": "lk_cup"})],                # 재를 뭉침
    "abbey_ember": [("gf", 1.8, "press3 circle2 back2", {}), ("mf", 2.4, "press4 circle3", {})],   # 배 속의 불을 못 견뎌 갈수록 달려듦
    "abbey_moog": [("mr", 1.6, "press3 stare3 circle2", {"stare": "mr_tap"}), ("mf", 2.3, "press4 circle2", {})],   # 돌결을 두드려 봄
    "abbey_26": [("g", 1.6, "press2 stare3 circle2", {"stare": "g_look"}), ("gf", 2.1, "press3 circle3", {})],
    "elda": [("mf", 1.7, "press3 back2 circle2", {})],                                        # 등을 보이려고 다가왔다 비틀거리며 물러남
    "bren": [("mr", 1.8, "circle3 look2 back2 press1", {"look": "mr_bark"})],                 # 사람들 쪽에 대고 소리침
    "wax_priest": [("lk", 1.4, "back2 circle2 stare3", {"stare": "lk_cup"})],                 # 촛불을 손으로 가림
    "orban": [("lk", 1.6, "circle3 press2 stare3", {"stare": "lk_look"}), ("lf", 2.0, "press3 circle3 look2", {"look": "lf_look"})],   # 제가 올린 불빛을 올려다보며 셈
    "xbow_ned": [("mr", 2.0, "back4 circle3 look1", {"look": "mr_bark"})],                    # 거리를 벌리며 빚을 부름
}

F4 = "gf_flail"
MOVES = {
    "abbey_dor": {"nm_swing2": [("g_sweep", 0, .8), ("g_sweep", 1, 1.35)], "mill_roll": [("gf_push", 0, .95), ("gf_push", 0, 2.1)],
                  "mill_drop": [("g_slab", 0, 1.0), ("g_slab", 1, 1.55)]},
    "abbey_boos": {"nm_swing2": [("wk_swing2", 0, 0.8), ("wk_swing2", 1, 1.35)],
                  "ladle_splash": [("wk_splash", 0, 1.0)],
                  "pot_spin": [("wk_spin", 0, 0.95), ("wk_spin", 1, 1.45), ("wk_spin", 2, 1.95)]},
    "abbey_mion": {"tally": [("lk_spark", 0, .9), ("lk_spark", 1, 1.4), ("lk_spark", 2, 1.8), ("lk_plant", 0, 3.0)],
                   "page_fan": [("lk_swing", 0, 1.0), ("lk_swing", 1, 1.6)], "step_back": [("lk_hook", 0, 1.25)]},
    "abbey_kaz": {"pounce": [("g_leap", 0, 1.3)], "pounce_on": [("g_leap", 0, 1.3), (F4, 1, 1.8)],
                  "hook_rake": [(F4, 0, .8), (F4, 1, 1.1), (F4, 2, 1.55)]},
    "abbey_odan": {"pole_sweep": [("wc_sweep", 0, 1.0)],
                  "crow_call": [("wc_call", 0, 1.1)],
                  "feather_rain": [("wc_rain", 0, 0.95), ("wc_rain", 1, 1.4), ("wc_rain", 2, 1.85), ("wc_rain", 3, 2.3)]},
    "abbey_ben": {"lash3": [("ws_lash3", 0, 0.85), ("ws_lash3", 1, 1.25), ("ws_lash3", 2, 1.78)],
                  "grave_row": [("ws_row", 0, 0.95), ("ws_row", 1, 1.59), ("ws_row", 2, 2.3)],
                  "stone_toss": [("ws_toss", 0, 1.1), ("ws_toss", 1, 1.75)],
                  "grave_wake": [("ws_wake", 0, 1.1)]},
    "abbey_hagen": {"lash3": [(F4, 0, .85), (F4, 1, 1.25), (F4, 2, 1.78)], "ring_throw": [("mr_whirl", 0, 1.0), ("mr_whirl", 0, 2.0)],
                    "ring_dance": [("mr_whirl", 0, 1.0), ("g_stomp", 0, 1.7), ("mr_whirl", 0, 2.4)], "charge_s": [("mr_ram", 0, .82)]},
    "abbey_yurie": {"wick_net": [("lk_swing", 0, 1.0), ("lk_swing", 1, 1.7)], "wick_pull": [("lk_hook", 0, 1.0)],
                    "wick_knot": [("lk_shine", 0, 1.0), ("lk_shine", 1, 1.6)], "wick_burn": [("lk_pour", 0, .9), ("lk_pour", 1, 1.5), ("lk_pour", 2, 2.2)]},
    "abbey_ire": {"beam_sweep": [("lk_swing", 0, 1.0), ("lk_swing", 1, 2.1)], "light_step": [("lf_dash", 0, 1.15), ("lf_flurry", 0, 1.6)],
                  "lamp_flash": [("lk_plant", 0, 1.1), ("lk_plant", 1, 2.0)], "nm_swing2": [("lf_flurry", 0, .8), ("lf_flurry", 1, 1.35)]},
    "abbey_morte": {"ash_mold": [("lk_call", 0, 1.1)], "ash_pool": [("lk_spark", 0, 1.0), ("lk_spark", 1, 1.6), ("lk_spark", 2, 1.9)],
                    "ash_wall": [("lk_plant", 0, 1.0), ("gf_push", 0, 1.9)], "nm_swing2": [("lk_swing", 0, .8), ("lk_swing", 1, 1.35)]},
    "abbey_ember": {"lash3": [(F4, 0, .85), (F4, 1, 1.25), (F4, 2, 1.78)], "smash_s": [("mf_rage", 0, 1.1)],
                    "ember_breath": [("cl_vent", 0, 1.0), ("cl_vent", 1, 1.9), ("cl_vent", 2, 2.6)], "ember_steps": [("mr_ram", 0, .95)],
                    "ember_rain": [("cl_over", 0, 1.0), ("cl_over", 1, 1.8), ("cl_over", 2, 2.6)],
                    "ember_core": [("cl_vent", 0, 1.0), ("cl_vent", 1, 2.0), ("cl_vent", 2, 2.9)], "roar": [("cl_over", 0, 1.05)]},
    "abbey_moog": {"chisel3": [("mr_quake", 0, .95), ("mr_quake", 1, 1.65), ("mr_quake", 2, 2.45)], "boulder": [("g_throw", 0, 1.2)],
                   "grain_split": [("mr_pick", 0, 1.1), ("mr_pick", 1, 2.2)], "stone_ring": [("g_stomp", 0, 1.1), ("mr_pick", 0, 2.5)],
                   "quarry_fall": [("g_hammer", 0, 1.0), ("g_hammer", 1, 1.7), ("g_hammer", 2, 2.54)],
                   "lash3": [("mr_swing", 0, .85), ("mr_swing", 1, 1.25), ("mr_swing", 2, 1.78)], "roar": [("g_stomp", 0, 1.05)]},
    "abbey_26": {"nm_swing2": [(F4, 0, .8), (F4, 1, 1.35)], "many_hands": [("gf_push", 0, 1.05), ("gf_push", 0, 1.6)],
                 "chorus": [("g_stomp", 0, 1.0), ("g_stomp", 0, 1.8), ("g_stomp", 0, 2.7)], "name_call": [("lk_call", 0, 1.2)],
                 "hush": [("lk_plant", 0, 1.3), ("lk_plant", 1, 2.4)], "last_name": [("g_hammer", 0, 1.2), ("g_hammer", 1, 2.0), ("g_slab", 0, 3.0)],
                 "roar": [("lk_call", 0, 1.05)], "nm_two": [("lk_call", 0, 1.1), ("g_leap", 0, 3.6)]},
    "elda": {"elda_glass": [("mr_whirl", 0, 1.1)], "elda_stumble": [(F4, 0, 1.0), (F4, 1, 1.75), ("mf_rage", 2, 2.5)]},
    "orban": {"orban_pot": [("lk_spark", 0, 1.7), ("lk_spark", 1, 2.45)], "orban_rake": [("lk_swing", 0, .95), ("lk_swing", 1, 1.7)],
              "orban_three": [("lk_call", 0, 1.4)], "orban_two": [("lk_plant", 0, .95), ("g_stomp", 0, 3.6)]},
    "bren": {"bren_chain": [("mr_whirl", 0, 1.2)], "lash3": [("mr_chain", 0, .85), ("mr_swing", 1, 1.25), ("mr_swing", 2, 1.78)], "smash_s": [("mr_pick", 0, 1.1)]},
    "wax_priest": {"wax_line": [("lk_pour", 0, 1.2)], "wax_candle": [("lk_spark", 0, 1.3), ("lk_spark", 1, 1.8), ("lk_spark", 2, 2.3)]},
}


def fit(seq):
    """동작의 닿는 순간을 판정 순간에 맞춘 [[시작, 동작, 빠르기, 처음 자리]]. 같은 동작이 이어지면 빠르기만 바꾼다."""
    out, prev_t, prev_clip, prev_hit = [], 0.0, "", 0.0
    for clip, i, t in seq:
        hit = HIT[clip][i]
        if clip == prev_clip and hit > prev_hit and 0.55 <= (hit - prev_hit) / (t - prev_t) <= 2.2:
            out.append([round(prev_t + 0.02, 2), clip, round((hit - prev_hit) / (t - prev_t), 2), -1])
        else:
            start = 0.0 if not out else prev_t + 0.16   # 앞 타격이 닿고 잠깐 뒤에 다음 준비로 넘어간다
            span = t - start
            rate = min(max(hit / span, 0.7), 1.3)
            out.append([round(start, 2), clip, round(rate, 2), round(max(hit - span * rate, 0.0), 2)])
        prev_t, prev_clip, prev_hit = t, clip, hit
    out.append([round(prev_t + 0.02, 2), prev_clip, 1.0, -1])   # 거두는 몸짓은 제 빠르기로
    return out


def manner(foe):
    ph = []
    for loco, speed, acts, gest in MANNER[foe]:
        ph.append({"loco": loco, "speed": speed, "time": [0.7, 1.3], "acts": [[a[:-1], int(a[-1])] for a in acts.split()], "gest": gest})
    own = ph[0]["loco"]
    c = CLIPS[own]
    return {"turn": 3.4, "walk_in": 4.5, "gest_t": 1.2, "reel": {"at": 0.09, "win": 1.6, "cd": 6.0, "t": 0.8, "back": 1.2, "gest": c + "_reel"},
            "clips": {k: RUNS.get(own, c + "_run") if k == "run" else f"{c}_{k}" for k in ("run", "fall", "kneel", "end")}, "phases": ph}


def main():
    bal = json.loads(BAL.read_text())
    foes = bal["named"]["foes"]
    for foe in MANNER:
        foes[foe]["manner"] = manner(foe)
        if foe in MOVES:
            foes[foe]["anims"] = {m: fit(s) for m, s in MOVES[foe].items()}
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(MANNER), "명 몸가짐 ·", sum(len(v) for v in MOVES.values()), "기술 동작")


if __name__ == "__main__":
    main()
