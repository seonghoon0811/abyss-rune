#!/usr/bin/env python3
"""마을 사람·길동무의 살아가는 동작 묶음(assets/characters/life_moves.glb)을 굽는다.

성훈 님 12-23 「모션이 너무 갯수도 종류도 부족」「하나의 사이트만이 아니라 여러 사이트에서 가져오라」 — 사람 몸짓 기록(CMU 모션 캡처)과
작가 동작(Mesh2Motion)을 우리 뼈대로 옮겨, 걸음마다 땅에 발을 묶고(mocap.py) 되풀이 이음매를 없앤다.
주인공 동작 묶음(hero_m.glb)과 따로 두고 게임이 켜질 때 합쳐 쓴다(CharacterModel._hero_library). 이름은 l_로 시작한다.

  python3 tools/assets/life_moves.py <bvh 폴더> <mesh2motion glb 폴더(m2m_export.py)> [이름 ...]
  환경 변수 STYLE_DIR(100STYLE json 폴더)·ACCAD_DIR(ACCAD json 폴더)·UAL_DIR(UAL1_Standard.glb·UAL2_Standard.glb가 든 폴더)
  → life_moves.glb + src/view/life_table.gd(걷기 빠르기·되풀이 여부 — 손으로 고치지 않는다)

bvh = CMU Graphics Lab Motion Capture Database(mocap.cs.cmu.edu)를 B. Hahne이 바꾼 BVH, 파일 이름은 「사람_번호.bvh」.
"""
from __future__ import annotations

import copy
import os
import sys
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import carriage as C  # noqa: E402
import glb  # noqa: E402
import mocap as M  # noqa: E402
import mocap_json as J  # noqa: E402
import motion_forge as F  # noqa: E402
import retarget as R  # noqa: E402
import work_moves as L  # noqa: E402

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(GAME, "assets", "characters", "life_moves.glb")
TABLE = os.path.join(GAME, "src", "view", "life_table.gd")
HALF = ("141", "143")      ## 기록이 두 배 빠르게 담긴 사람(걸음 하나가 0.55초) → 반으로 늦춘다

# 걷기·뛰기: 이름 → (기록, 시작초, 끝초, 다듬기). 다듬기: up = 윗몸 세우기(°), arms = 팔 흔들림 줄이기, wide = 발 사이 최소 너비
GAITS = {
    "l_walk_plain": ("35_01", 0, 99, {}),            # 담담한 어른 걸음
    "l_walk_easy": ("104_19", 0, 99, {}),            # 느긋이
    "l_walk_firm": ("07_01", 0, 99, {}),             # 힘 있게
    "l_walk_brisk": ("07_12", 0, 99, {}),            # 바삐
    "l_walk_brisk_b": ("08_08", 0, 99, {}),
    "l_walk_quick": ("82_12", 0, 99, {}),            # 가볍고 빠르게
    "l_walk_slow": ("07_04", 0, 99, {}),
    "l_walk_stroll": ("91_10", 0, 99, {}),           # 어슬렁
    "l_walk_sad": ("91_13", 0, 99, {}),              # 고개 떨군
    "l_walk_down": ("82_10", 0, 99, {}),
    "l_walk_low": ("91_14", 0, 99, {}),
    "l_walk_shy": ("105_20", 0, 99, {}),
    "l_walk_ache": ("91_21", 0, 99, {}),             # 온몸이 쑤시는
    "l_walk_limp": ("91_25", 0, 99, {"up": 14}),     # 한 다리를 끎
    "l_walk_belly": ("91_26", 0, 99, {}),            # 배를 움켜쥠
    "l_walk_wary": ("77_28", 0, 99, {}),             # 살피며
    "l_walk_old": ("137_33", 0, 99, {"up": 24}),     # 굽은 등
    "l_walk_f": ("113_25", 0, 99, {}),
    "l_walk_f_b": ("111_34", 0, 99, {}),
    "l_walk_f_c": ("114_13", 0, 99, {}),
    "l_walk_load": ("113_26", 0, 99, {}),            # 두 손에 짐
    "l_walk_strong": ("137_42", 0, 99, {}),          # 어깨 큰 사람
    "l_walk_stern": ("104_28", 0, 99, {"up": 7}),
    "l_walk_casual": ("91_22", 0, 99, {}),
    "l_walk_b": ("143_32", 0, 99, {}),
    "l_trot": ("16_36", 0, 99, {}),                  # 종종 뛰기 2.8m/s
    "l_run_a": ("35_22", 0, 99, {}),                   # 3.6
    "l_run_b": ("09_06", 0, 99, {}),
    "l_run_fast": ("16_45", 0, 99, {}),              # 4.2
}
# 작가 걷기·뛰기(제자리 고리)
M2M_GAITS = {"l_walk_g": "w_f", "l_walk_formal": "w_formal", "l_walk_happy": "w_happy", "l_walk_relax": "w_relaxed", "l_walk_carry": "w_carry",
             "l_walk_hurt": "w_injured", "l_walk_big": "w_large", "l_walk_drunk": "drunk", "l_run_f": "run_f"}
# 빨리 달리기: 이름 → (사람·작가 뛰기, 주인공 묶음의 질주, 질주 몫) — 기록실이 좁아 5m/s 넘는 기록이 없다
SPRINTS = {"l_dash_b": ("l_run_fast", "sprint", 0.42), "l_dash_f": ("l_run_f", "sprint", 0.45)}
# 제자리 되풀이: 이름 → (기록, 시작초, 끝초, 짧게는, 길게는). wide = 두 발 사이를 이만큼까지 좁힘
LOOPS = {
    # 서서 기다림
    "l_wait": ("137_28", 8, 26, 6, 14), "l_wait_bus": ("40_10", 16, 52, 8, 16), "l_wait_f": ("137_23", 17, 38, 7, 14),
    "l_wait_young": ("137_19", 28, 44, 6, 14), "l_wait_old": ("137_32", 4, 41, 7, 14), "l_wait_big": ("137_41", 28, 43, 6, 13),
    "l_stand_hip": ("111_28", 8.4, 16, 4, 7.5), "l_stand_calm": ("113_21", 0.6, 11.4, 6, 10.5), "l_stand_shift": ("137_41", 2, 27, 8, 15),
    # 마음
    "l_cold": ("79_68", 2, 8.8, 3, 6.5), "l_cold_b": ("80_41", 2, 7.4, 3, 5.2), "l_cry": ("79_72", 1.2, 7, 3, 5.6), "l_cry_b": ("80_46", 2.4, 11, 4, 8),
    "l_scared": ("79_73", 2.2, 5.6, 1.8, 3.3), "l_laugh": ("80_44", 1.4, 6.8, 2.5, 5.2), "l_upset": ("79_74", 1.6, 7, 3, 5.3),
    # 이야기
    "l_talk_a": ("19_10", 0.6, 15, 6, 12), "l_talk_b": ("80_14", 1.6, 13, 6, 11), "l_talk_argue": ("80_48", 2, 8.4, 3.5, 6.2),
    "l_talk_point": ("13_26", 10, 24, 5, 10),
    # 일
    "l_sweep_b": ("80_19", 3, 13.8, 5, 10),
    "l_dig": ("79_04", 1.2, 6.6, 1.2, 4), "l_plant": ("80_09", 6.4, 11.6, 2.5, 5),
    "l_mix": ("80_16", 2.6, 9.4, 3, 6.4), "l_knead": ("79_14", 0.9, 5, 2, 4), "l_slice": ("79_09", 1, 5.6, 2, 4.4),
    "l_sew": ("80_04", 1.2, 8.6, 3, 7), "l_wash": ("79_90", 1.1, 8.4, 3, 7), "l_wipe": ("79_44", 1.4, 6.4, 2.5, 4.9),
    "l_paint": ("79_43", 1.2, 7, 3, 5.6), "l_saw": ("62_03", 3.4, 9.4, 1.2, 5),
    "l_tap": ("62_07", 2, 6.8, 1.2, 4.6), "l_baby": ("79_89", 1, 6.3, 2.5, 5.2), "l_eat": ("79_42", 0.7, 5.9, 2.5, 5),
    "l_eat_b": ("80_33", 2.5, 13.5, 5, 10), "l_search": ("80_08", 2.2, 4.8, 1.3, 2.5), "l_push_work": ("143_28", 1.8, 7.2, 2.5, 5.2),
}
# 한 번 하고 서기로 돌아가는 몸짓
ONCE = {
    "l_stretch": ("113_23", 0.2, 7.2), "l_yawn": ("143_30", 0.6, 5.4), "l_drink": ("79_38", 0.8, 4.2), "l_pay": ("79_16", 0.6, 5.9),
    "l_shrug": ("141_21", 0.8, 2.6), "l_pick": ("137_27", 5.0, 8.4), "l_pick_f": ("137_22", 5.0, 9.6),
}
# 작가 동작: 이름 → (파일, 되풀이)
M2M = {
    "l_harvest": ("harvest", True), "l_water": ("watering", True), "l_seed": ("plantseed", True),
    "l_grab": ("pickup", False), "l_table": ("table", False), "l_write_sit": ("writing", True),
    "l_reach": ("interact", False), "l_greet": ("greeting", False),
    "l_clap": ("clapping", True), "l_nod": ("nod", False), "l_yes": ("yes", False), "l_sing": ("singing", True), "l_confused": ("confused", False),
    "l_angry": ("angry", True), "l_shiver": ("shiver", True), "l_refuse": ("reject", False), "l_cry_sit": ("crysit", True),
    "l_spent": ("hunched", True), "l_tired_kneel": ("kneeling", True), "l_idle_a": ("idle_a", True), "l_hurt": ("hurt", True),
    "l_listen": ("listening", True), "l_idle_b": ("subtle", True), "l_shake": ("shakeoff", False), "l_torch": ("torch", True), "l_call": ("railcall", False),
    "l_kneel": ("kneel", False), "l_pray": ("pray", True), "l_meditate": ("meditate", True), "l_sleep": ("sleeping", True),
}
## 연장·그릇을 쥔 듯 손가락을 오므릴 일(나머지는 힘 뺀 손)
# ---- 12-23 둘째 묶음(「모션 행동별로 더 추가」): 100STYLE(S:)·ACCAD(A:)·Quaternius(U1:·U2:)와 CMU를 더 깎아 행동마다 늘린다
GAITS |= {n: (f"S:{src}", 1, 30, fix) for n, src, fix in (
    ("l_walk_pocket", "HandsInPockets_FW", {}), ("l_walk_akimbo", "Akimbo_FW", {}), ("l_walk_behind", "ArmsBehindBack_FW", {}),
    ("l_walk_folded", "ArmsFolded_FW", {}), ("l_walk_cross", "Angry_FW", {}), ("l_walk_gloom", "Depressed_FW", {}), ("l_walk_joy", "Elated_FW", {}),
    ("l_walk_stout", "Heavyset_FW", {}), ("l_walk_lame_l", "LimpLeft_FW", {}), ("l_walk_lame_r", "LimpRight_FW", {}),
    ("l_walk_drag", "DragLeftLeg_FW", {}), ("l_walk_monk", "Monk_FW", {}), ("l_walk_aged", "Old_FW", {"up": 10}), ("l_walk_proud", "Proud_FW", {}),
    ("l_walk_rush", "Rushed_FW", {}), ("l_walk_strut", "Strutting_FW", {}), ("l_walk_tail", "Followed_FW", {}), ("l_walk_crowd", "CrowdAvoidance_FW", {}), ("l_walk_neutral", "Neutral_FW", {}),
    ("l_run_rush", "Rushed_FR", {}), ("l_run_plain", "Neutral_FR", {}), ("l_run_joy", "Elated_FR", {}), ("l_run_aged", "Old_FR", {"up": 8}),
    ("l_run_stout", "Heavyset_FR", {}), ("l_run_cover", "ShieldedLeft_FR", {}), ("l_run_dark", "Followed_FR", {}),
    ("l_skip", "Skip_FW", {}), ("l_play_plane", "Aeroplane_FR", {}), ("l_play_super", "Superman_FR", {}), ("l_play_beast", "Dinosaur_FW", {}),
    ("l_play_march", "March_FW", {}))}
# 물러서기·비켜서기: 이름 → (기록, 시작, 끝, way) — 보는 쪽은 그대로, 발만 뒤·옆으로
SHIFTS = {"l_back": ("S:Neutral_BW", 1, 30, "b"), "l_back_fear": ("S:Followed_BW", 1, 30, "b"),
          "l_back_run": ("S:Rushed_BR", 1, 30, "b"),}
LOOPS |= {n: (f"S:{src}", 1, 45, 6, 14) for n, src in (
    ("l_wait_pocket", "HandsInPockets_ID"), ("l_wait_akimbo", "Akimbo_ID"), ("l_wait_behind", "ArmsBehindBack_ID"), ("l_wait_folded", "ArmsFolded_ID"),
    ("l_wait_cross", "Angry_ID"), ("l_wait_gloom", "Depressed_ID"), ("l_wait_joy", "Elated_ID"), ("l_wait_stout", "Heavyset_ID"), ("l_wait_monk", "Monk_ID"), ("l_wait_aged", "Old_ID"), ("l_wait_proud", "Proud_ID"), ("l_wait_rush", "Rushed_ID"),
    ("l_wait_strut", "Strutting_ID"), ("l_wait_watch", "Followed_ID"), ("l_wait_crowd", "CrowdAvoidance_ID"),
    ("l_wait_neutral", "Neutral_ID"), ("l_wait_drunk", "Drunk_ID"), ("l_wait_sky", "LookUp_ID"),
    ("l_crouch_fear", "Crouched_ID"), ("l_guard_face", "ShieldedLeft_ID"))}
LOOPS |= {
    "l_wary": ("140_06", 0, 60, 3, 9), "l_wary_b": ("140_07", 0, 60, 3, 9), "l_chair_chin": ("13_05", 0, 60, 5, 12), "l_chair_think": ("13_06", 0, 60, 5, 12),
    "l_chair_talk": ("18_12", 0, 60, 5, 12), "l_chair_talk_b": ("19_12", 0, 60, 5, 12),
    "l_chair_weep": ("22_03", 0, 60, 4, 11), "l_tidy": ("62_11", 0, 60, 4, 11), "l_pry": ("62_09", 0, 60, 3, 8),
    "l_scoop": ("02_06", 0, 60, 2, 7), "l_crouch": ("A:Female1_A07_Crouch", 3.4, 5.0, 1.2, 1.6), "l_crouch_b": ("A:Male1_A7_Crouch", 1.9, 3.5, 1.1, 1.6),
}
ONCE |= { "l_up_ground": ("114_11", 14.4, 20.8), "l_up_sit": ("113_08", 11.2, 13.8),
    "l_bow": ("A:Male2_D7_WalkToBow", 2.45, 5.2), "l_sip": ("137_26", 6.6, 13),
    "l_sip_b": ("137_35", 6.8, 19), "l_chug": ("80_29", 0, 99), "l_comfort_kneel": ("23_03", 0.7, 4.6),
    "l_squat_pick": ("26_09", 0, 99), "l_lift_box": ("A:Male1_A5_PickUpBox", 0, 99), "l_lift_box_f": ("A:Female1_A05_PickUpBox", 0, 99),
    "l_crouch_down": ("A:Male1_A7_Crouch", 0.5, 2.3), "l_crouch_up": ("A:Male1_A7_Crouch", 3.2, 5.0), "l_crouch_down_f": ("A:Female1_A07_Crouch", 1.9, 3.7),
    "l_kneel_down": ("23_03", 0, 1.9), "l_kneel_up": ("23_03", 3.4, 5.3), "l_sit_down": ("113_08", 0.4, 3.1),
    "l_chest": ("U2:Chest_Open", 0, 99),
}
# 하던 자세 그대로(무릎 꿇거나 앉은 채) 손일·이야기만 바꾼다: 이름 → (아랫몸, 윗몸)
GRAFT = {f"l_kn_{k}": ("kneel_fix", v) for k, v in {
    "sew": "l_sew", "mix": "l_mix", "knead": "l_knead", "wipe": "l_wipe", "wash": "l_wash", "slice": "l_slice", "search": "l_search", "tap": "l_tap", "scoop": "l_scoop",
    "tidy": "l_tidy", "rest": "l_stand_calm", "look": "look_around", "talk": "l_talk_a", "eat": "l_eat", "fear": "l_scared"}.items()}
# 땅바닥에 앉은 다리 셋(12-24): 예전엔 모두 두 다리를 벌려 뻗어 한 다리가 뜬 것처럼 보였다. 한 사람은 늘 같은 다리로 앉는다(LifeMoves.on_ground).
SEATS = {"l_seat_half": "l_sg_", "l_seat_cross": "l_sx_", "l_seat_side": "l_ss_"}     ## 한 무릎 세움 / 책상다리 / 두 무릎을 옆으로 모음(긴 치마)
for _low, _pre in SEATS.items():
    GRAFT |= {_pre + k: (_low, v) for k, v in {
        "idle": "l_wait_neutral", "sew": "l_sew", "eat": "l_eat_b", "talk": "l_talk_b", "talk_b": "l_talk_a", "cold": "l_cold_b", "laugh": "l_laugh", "slice": "l_slice", "rest": "l_wait_f",
        "look": "look_around", "gloom": "l_wait_gloom", "fear": "l_scared", "cry": "l_cry"}.items()}
GRAFT |= {f"l_si_{k}": ("sit_idle", v) for k, v in {"sew": "l_sew", "eat": "l_eat", "talk": "l_talk_a", "look": "look_around", "mix": "l_mix", "laugh": "l_laugh", "think": "l_chair_think",
    "talk_b": "l_chair_talk_b", "weep": "l_chair_weep", "fear": "l_scared"}.items()}
GRAFT |= {"l_cower": ("l_crouch", "l_scared"), "l_cower_b": ("l_crouch_b", "l_guard_face")}
# 자세를 바꾸는 동작: 몸이 옮겨 간 만큼(SHIFT)은 동작에서 빼고 게임이 사람 자리를 같은 곡선으로 옮긴다(발은 그 자리에 붙어 있다)
TRANS = ["l_up_ground", "l_up_sit", "l_sit_down", "l_kneel_down", "l_kneel_up", "l_crouch_down", "l_crouch_down_f", "l_crouch_up"]
# 짐 들기·내려놓기: 0.34m 위에 놓인 폭 0.5m 상자를 두 손으로. 기록은 손 사이가 상자보다 좁아 손만 상자 옆으로 옮긴다
LIFT = {"l_box_up": False, "l_box_down": True}     ## 이름 → 거꾸로 감는가
BOX_W = 0.5
BOX_KEYS = [(0.0, (0, 0.52, 0.72)), (2.0, (0, 0.52, 0.72)), (2.7, (0, 0.80, 0.52)), (3.5, (0, 1.03, 0.42))]   ## 상자 가운데(초, 옆·높이·앞)
BOX_TOUCH = 1.75           ## 상자를 잡는 때(초) — npc_work.gd TOUCH와 같게
PARTS = [*SEATS, "l_chair_chin", "l_chair_think", "l_chair_talk", "l_chair_talk_b", "l_chair_weep", "l_crouch", "l_crouch_b"]   ## 얹는 데만 쓰고 게임에는 안 넣는다
PROP = ["l_spent", "l_tired_kneel", "l_kneel"]     ## 손으로 땅이나 무릎을 짚는 자세 — 손목이 젖혀진 것이 맞다
FIST = ["l_sweep_b", "l_dig", "l_slice", "l_sew", "l_paint", "l_saw", "l_tap", "l_eat", "l_eat_b", "l_drink", "l_push_work",
        "l_mix", "l_scoop", "l_pry", "l_sip", "l_sip_b", "l_chug", "l_walk_stern", "l_talk_argue", "l_cold", "l_cold_b", "l_angry"]
STAND = ["l_idle_a", "l_idle_b", "l_shake", "l_torch", "l_listen", "l_reach", "l_table", "l_water"]   ## 싸움 자세처럼 벌린 다리를 모을 작가 동작
BENT = {"l_wait_old": 20}  ## 너무 굽은 등을 세우는 각(°)
STANCE_MAX = 0.36          ## 제자리 일에서 두 발목 사이 옆 너비 위쪽 끝(m) — 기록한 사람이 다리를 크게 벌리고 선 것을 고친다


def _bvh(d: str, src: str, t0: float, t1: float) -> F.Clip:
    """기록 하나를 우리 뼈대로. S: = 100STYLE, A: = ACCAD, U1:·U2: = Quaternius, 나머지는 CMU."""
    if src.startswith("S:"):
        return J.load(os.path.join(os.environ["STYLE_DIR"], src[2:].rsplit("_", 1)[0], src[2:] + ".json.gz"), t0, t1)
    if src.startswith("A:"):
        return J.load(os.path.join(os.environ["ACCAD_DIR"], src[2:].split("_")[0] + "_bvh", src[2:] + ".json.gz"), t0, t1)
    if src.startswith("U"):
        k, name = src.split(":")
        g = glb.GltfIn(os.path.join(os.environ["UAL_DIR"], f"UAL{k[1]}_Standard.glb"))
        return _take(g, [a["name"] for a in g.j["animations"]].index(name))
    m = M.load(os.path.join(d, src + ".bvh"))
    if src.split("_")[0] in HALF:
        return F.speed(M.retarget(m, t0 * 0.5, t1 * 0.5), 0.5)
    return M.retarget(m, t0, t1)


def narrow(c: F.Clip, most: float) -> F.Clip:
    """두 발이 most보다 벌어져 있으면 그 자리 발목을 가운데로 모은다(온 동작에 같은 양 → 발이 미끄러지지 않음)."""
    _, P = F.fk(c)
    d = P["foot_l"] - P["foot_r"]
    d[:, 1] = 0
    gap = float(np.median(np.linalg.norm(d, axis=-1)))
    if gap <= most:
        return c
    u = np.median(d, axis=0) / gap
    k = (gap - most) * 0.5
    # 다리를 벌린 사람은 한쪽 다리에 몸을 실은 채 기록됐다 → 모은 두 발을 골반 밑으로 옮긴다(안 그러면 비스듬히 기운다)
    mid = (P["foot_l"] + P["foot_r"]) * 0.5
    off = np.median(P["pelvis"] - mid, axis=0) - np.array([0.0, 0.0, 0.055])
    off[1] = 0.0
    out = M.legs(c, "l", P["foot_l"] - u * k + off)
    out = M.legs(out, "r", P["foot_r"] + u * k + off)
    # 다리가 모이면 그만큼 골반이 설 수 있다: 다시 무릎이 살짝 굽은 높이까지 올림
    L = 0.88
    rise = min(0.05, L - float(np.sqrt(max(L * L - (gap * 0.5) ** 2, 0))))
    return M.pin(M.yaw_by(out, np.array(0.0), np.array([[0.0, 0.0, 0.0]]))) if rise < 0.004 else F.plant(out, F.move(out, "pelvis", [(0.0, (0, rise, 0))]))


def ground(c: F.Clip) -> F.Clip:
    """제자리 동작: 두 발목을 저마다 쉬는 높이로 내리고 발바닥을 바닥과 나란히."""
    _, Rp = M._rest()
    for s in ("l", "r"):
        _, P = F.fk(c)
        ft = P[f"foot_{s}"].copy()
        ft[:, 1] -= float(np.percentile(ft[:, 1], 25)) - Rp[f"foot_{s}"][1]
        c = M.legs(c, s, ft)
    return M.flat(c)


def from_pass(c: F.Clip) -> F.Clip:
    """고리를 왼발이 오른발을 앞질러 지나는 순간에서 시작하게 돌린다 — 모든 걸음이 같은 발로 시작해야 걷다 뛸 때 발이 안 꼬인다."""
    X = M._local(c)
    lead = X[:, M.JOINTS.index("foot_l"), 2] - X[:, M.JOINTS.index("foot_r"), 2]
    k = next((i for i in range(1, c.T) if lead[i - 1] <= 0 < lead[i]), 0)
    if not 1 < k < c.T - 1:
        return c
    out = F._resample(c, np.mod(c.times + c.times[k], c.length))
    out.times = c.times.copy()
    for d in (out.rot, out.pos):
        for b in d:
            d[b][-1] = d[b][0]
    return out


def face_ahead(c: F.Clip) -> F.Clip:
    """걸을 때 고개가 늘 한쪽으로 돌아가 있거나 기울어 있으면 그 평균만 되돌린다(까딱임은 남김)."""
    G, _ = F.fk(c)
    q = F.qmul(G["Head"], np.repeat(F.qinv(M._rest()[0]["Head"])[None], c.T, 0))
    z = F.qrot(q, np.repeat([[0, 0, 1.0]], c.T, 0)).mean(0)
    x = F.qrot(q, np.repeat([[1.0, 0, 0]], c.T, 0)).mean(0)
    yaw = np.degrees(np.arctan2(z[0], z[2]))
    roll = np.degrees(np.arctan2(x[1], np.hypot(x[0], x[2])))
    for b, k in (("neck_01", 0.45), ("Head", 0.45)):
        c = F.turn(c, b, [(0.0, (0, -yaw * k, -roll * k))])
    return c


def upright(c: F.Clip, deg: float) -> F.Clip:
    """윗몸을 deg° 세우고 고개는 그 60%를 되돌려 앞을 보게."""
    c = F.turn_spread(c, ["spine_01", "spine_02", "spine_03"], [(0.0, (-deg, 0, 0))])
    return F.turn(c, "neck_01", [(0.0, (deg * 0.4, 0, 0))])


def _turn_to(d0, h0, d1, h1) -> np.ndarray:
    """d0 → d1, h0 → h1(d에 수직인 몫만)로 옮기는 회전."""
    def m(d, h):
        d = d / np.linalg.norm(d)
        h = h - d * (h @ d)
        h = h / np.linalg.norm(h)
        return np.stack([d, h, np.cross(d, h)], 1)
    return F._mat2q((m(np.asarray(d1, float), np.asarray(h1, float)) @ m(np.asarray(d0, float), np.asarray(h0, float)).T)[None])[0]


REST = {"l_seat_half": ((0.30, 0.20, 0.20), (-0.17, 0.42, 0.21)), "l_seat_cross": ((0.27, 0.20, 0.24), (-0.27, 0.20, 0.24)),
        "l_seat_side": ((0.10, 0.21, 0.30), (-0.03, 0.22, 0.28))}      ## 쉬는 손이 놓이는 자리(왼, 오른): 골반 바닥점에서


def hands_down(c: F.Clip, low: str) -> F.Clip:
    """바닥에 앉아 팔을 늘어뜨리면 손이 땅에 박힌다 → 낮게 내려온 손은 허벅지나 무릎 위에 얹는다."""
    _, P = F.fk(c)
    o = P["pelvis"][0] * np.array([1.0, 0, 1.0])
    for k, s in enumerate("lr"):
        at = o + np.array(REST[low][k])
        y = P[f"hand_{s}"][:, 1]
        w = F._smooth((0.40 + 0.5 * (at[1] - 0.2) - y) / 0.16)
        w = M.smooth(w[:, None], 9)[:, 0]
        c = F.reach(c, s, [(t, tuple(at), float(v)) for t, v in zip(c.times, w)], pole=(0.8 if s == "l" else -0.8, -0.5, -0.7))
    for d in (c.rot, c.pos):
        for b in d:
            d[b][-1] = d[b][0]
    return c


def seat(kind: str) -> F.Clip:
    """sit_ground의 골반 위에 다리를 새로 접는다. 발목 자리·무릎이 향할 쪽·발끝이 향할 쪽·발등이 향할 쪽은 골반 바닥점에서(왼쪽 x, 위 y, 앞 z)."""
    c = F.load("sit_ground").copy()
    c = M.yaw_by(c, -F.hip_yaw(c))
    pose = {
        "l_seat_half": {"r": ((-0.17, 0.09, 0.47), (-0.25, 1.0, 0.1), (-0.25, 0.0, 1.0), (0, 1, 0)),
                        "l": ((-0.05, 0.075, 0.30), (1.0, 0.16, 0.45), (-0.93, -0.05, 0.30), (0.25, 0.25, 1.0))},
        "l_seat_cross": {"r": ((0.10, 0.075, 0.36), (-1.0, 0.18, 0.45), (0.95, -0.05, 0.25), (-0.25, 0.3, 1.0)),
                         "l": ((-0.10, 0.075, 0.24), (1.0, 0.18, 0.45), (-0.95, -0.05, 0.25), (0.25, 0.3, 1.0))},
        "l_seat_side": {"l": ((-0.24, 0.075, 0.28), (0.75, -0.06, 1.0), (-1.0, -0.05, -0.15), (-0.1, 0.35, 1.0)),
                        "r": ((-0.44, 0.075, -0.06), (-0.55, -0.06, 1.0), (-0.75, -0.05, -0.65), (-0.6, 0.35, 0.7))}}[kind]
    Gr, Pr = M._rest()
    G, P = F.fk(c)
    o = P["pelvis"][0] * np.array([1.0, 0, 1.0])
    for s, (at, pole, toe, top) in pose.items():
        th, ca, ft, ba = (f"{b}_{s}" for b in ("thigh", "calf", "foot", "ball"))
        S, W = P[th][0], o + np.array(at)
        a, b = np.linalg.norm(Pr[ca] - Pr[th]), np.linalg.norm(Pr[ft] - Pr[ca])
        u = W - S
        d = min(np.linalg.norm(u), (a + b) * 0.99)
        u = u / np.linalg.norm(u)
        p = np.array(pole, float)
        p = p - u * (p @ u)
        p /= np.linalg.norm(p)
        k = (a * a + d * d - b * b) / (2 * a * d)
        E = S + u * a * k + p * a * np.sqrt(max(1 - k * k, 0))
        h = -np.cross(u, p)
        x = np.array([1.0, 0, 0])
        gt = F.qmul(_turn_to(Pr[ca] - Pr[th], x, E - S, h), Gr[th])
        gc = F.qmul(_turn_to(Pr[ft] - Pr[ca], x, W - E, h), Gr[ca])
        flat = (Pr[ba] - Pr[ft]) * np.array([1.0, 0, 1.0])
        gf = F.qmul(_turn_to(flat, (0, 1.0, 0), toe, top), Gr[ft])
        c.rot[th] = F.qnorm(F.qmul(F.qinv(G["pelvis"]), np.repeat(gt[None], c.T, 0)))
        c.rot[ca] = np.repeat(F.qnorm(F.qmul(F.qinv(gt), gc))[None], c.T, 0)
        c.rot[ft] = np.repeat(F.qnorm(F.qmul(F.qinv(gc), gf))[None], c.T, 0)
        c.rot[ba] = np.repeat(F._rest(ba)[0][None], c.T, 0)
    return c


def graft(low: F.Clip, up: F.Clip) -> F.Clip:
    """low의 골반·다리 위에 up의 윗몸을 얹는다. 허리에서 어깨로 갈수록 up의 자세를 따른다(앉은 등에서 갑자기 꺾이지 않게)."""
    n = max(1, round(up.length / low.length))
    base = F._resample(low, np.mod(up.times * n * low.length / up.length, low.length))
    base.times = up.times.copy()
    up = M.yaw_by(up, np.array(float(np.median(F.hip_yaw(base))) - float(np.median(F.hip_yaw(up)))))
    A, _ = F.fk(base)
    B, _ = F.fk(up)
    out = base.copy()
    par = F._parent_names()
    legs = ("thigh", "calf", "foot", "ball")
    for b in up.rot:
        if b not in ("root", "pelvis") and not b.startswith(legs):
            out.rot[b] = up.rot[b].copy()
            out.pos[b] = up.pos[b].copy()
    at = A["pelvis"]
    for b, k in (("spine_01", 0.35), ("spine_02", 0.7), ("spine_03", 0.92)):
        q = np.where((A[b] * B[b]).sum(-1, keepdims=True) < 0, -B[b], B[b])
        g = F.qslerp(A[b], q, np.full(up.T, k))
        assert par[b] in ("pelvis", "spine_01", "spine_02")
        out.rot[b] = F.qnorm(F.qmul(F.qinv(at), g))
        at = g
    for d in (out.rot, out.pos):
        for b in d:
            d[b][-1] = d[b][0]
    return out


def pull_shift(c: F.Clip) -> tuple[F.Clip, tuple]:
    """처음부터 끝까지 골반이 옮겨 가고 돈 만큼을 부드러운 곡선(3k²−2k³)으로 빼낸다. 돌려주는 것: (제자리 동작, (옆 m, 앞 m, 왼쪽으로 돈 °))."""
    _, P = F.fk(c)
    p0 = P["pelvis"][0] * np.array([1.0, 0.0, 1.0])
    d = (P["pelvis"][-1] - P["pelvis"][0]) * np.array([1.0, 0.0, 1.0])
    y = F.hip_yaw(c)
    turn = float(y[-1] - y[0])
    k = c.times / c.length
    k = k * k * (3 - 2 * k)
    c = M.yaw_by(c, np.array(0.0), -p0[None] - d[None] * k[:, None])
    return M.yaw_by(c, -turn * k), (float(d[0]), float(d[2]), turn)


def lift(c: F.Clip, load: F.Clip) -> F.Clip:
    """두 손을 상자 양옆에 붙인다. 손의 방향은 짐을 안고 걷는 동작에서."""
    G, P = F.fk(load)
    for s, x in (("l", 1.0), ("r", -1.0)):
        off = np.median(P[f"hand_{s}"] - (P["middle_01_l"] + P["middle_01_r"]) * 0.5, axis=0)   # 걷는 동작에서 상자 가운데 → 손목
        off[0] = x * max(abs(off[0]), BOX_W * 0.5 + 0.03)
        keys = [(t, tuple(np.array(at) + off), 1.0) for t, at in BOX_KEYS]
        keys = [(BOX_TOUCH - 0.75, keys[0][1], 0.0), (BOX_TOUCH, keys[0][1], 1.0)] + keys[1:]
        c = F.grip(c, s, load, 0.3, [(BOX_TOUCH - 0.75, 0.0), (BOX_TOUCH, 1.0)])
        c = F.reach(c, s, keys, pole=(x * 0.7, -1.0, -0.6))
        c = F.copy_fingers(c, s, load, 0.3)
    return c


SAW = (0.0, -0.07, 0.24)     ## 톱을 한 번 미는 거리(옆·높이·앞, m)
SAW_STROKES = 4


def saw(c: F.Clip) -> F.Clip:
    """기록 속 톱질은 손이 거의 안 움직인다 → 골반과 허리로 밀고 당기고 오른손이 그 끝에서 크게 오간다. 왼손은 널을 누른 채."""
    half = c.length / (SAW_STROKES * 2)
    way = [(k * half, 0.5 if k % 2 else -0.5) for k in range(SAW_STROKES * 2 + 1)]
    _, P = F.fk(c)
    at, left = P["hand_r"].mean(axis=0), P["hand_l"].mean(axis=0)
    c = F.plant(c, F.move(c, "pelvis", [(t, (0, -0.03 - w * 0.03, w * 0.09)) for t, w in way]))
    c = F.turn_spread(c, ["spine_01", "spine_02", "spine_03"], [(t, (w * 9.0, w * 20.0, 0)) for t, w in way])
    c = F.turn_spread(c, ["neck_01", "Head"], [(t, (-w * 6.0, -w * 16.0, 0)) for t, w in way])
    c = F.reach(c, "l", [(0, tuple(left), 1.0)], pole=(0.7, -0.6, -0.6))
    return F.reach(c, "r", [(t, tuple(at + np.array(SAW) * w), 1.0) for t, w in way], pole=(-0.5, -0.4, -1.0))


def _m2m(d: str, name: str) -> F.Clip:
    return _take(glb.GltfIn(os.path.join(d, name + ".glb")), 0)


def _take(g: glb.GltfIn, k: int) -> F.Clip:
    t, rot, pos = R.retarget(g, F.base(), k)
    T = len(t)
    for b in F._skel():
        r0, p0 = F._rest(b)
        rot.setdefault(b, np.repeat(r0[None], T, 0))
        pos.setdefault(b, np.repeat(p0[None], T, 0))
    c = F.Clip(t, {b: rot[b] for b in F._skel()}, {b: pos[b] for b in F._skel()})
    return F._resample(c, np.linspace(0, c.length, int(round(c.length * F.FPS)) + 1))


def make(job) -> tuple:
    """(이름, Clip, 되풀이, 걸음 빠르기 m/s, 확인 글)."""
    name, bvh, m2m = job
    v = 0.0
    loop = True
    M._FINGERS = _m2m(m2m, "subtle")     # 힘 뺀 손
    if name in GAITS:
        src, t0, t1, fix = GAITS[name]
        half = src.split("_")[0] in HALF
        c, v = M.cycle(_bvh(bvh, src, t0, t1))
        if fix.get("up"):
            c = upright(c, fix["up"])
        c = face_ahead(c)
        if v > 2.5:       # 뛸 때는 손을 가볍게 쥔다
            for s in "lr":
                c = F.copy_fingers(c, s, F.load("sprint"), 0.1)
        c = from_pass(c)
    elif name in SHIFTS:
        src, t0, t1, way = SHIFTS[name]
        c, v = M.cycle(_bvh(bvh, src, t0, t1), way=way)
        if way == "b":
            c = from_pass(c)
    elif name in SEATS:
        c = seat(name)
    elif name in GRAFT:
        low, up = GRAFT[name]
        c = graft(*[make((n, bvh, m2m))[1] if n.startswith("l_") else F.load(n) for n in (low, up)])
        if low in SEATS:
            c = hands_down(c, low)
    elif name in SPRINTS:
        a, b, w = SPRINTS[name]
        c = F.blend_loops(make((a, bvh, m2m))[1], F.load(b), w)
        v = F.ground_speed(c)
        c = from_pass(c)
    elif name in M2M_GAITS:
        c = _m2m(m2m, M2M_GAITS[name])
        v = F.ground_speed(c)
        c = M.pin(c, np.array([0, 0, -v]), loop=True, v=0.3 + 0.35 * v, h=0.045)
        c = from_pass(c)
    elif name in LOOPS:
        src, t0, t1, lo, hi = LOOPS[name]
        c = M.stay(M.place(M.best_loop(_bvh(bvh, src, t0, t1), lo, hi)))
        c = ground(narrow(c, STANCE_MAX))
        if name == "l_saw":
            c = saw(c)
    elif name in ONCE:
        src, t0, t1 = ONCE[name]
        c = ground(narrow(M.stay(_bvh(bvh, src, t0, t1), loop=False), STANCE_MAX))
        loop = False
    elif name == "l_stand_load":     # 짐을 안고 멈춰 섬: 서기 위에 짐 안은 윗몸을 굳혀 얹는다(숨은 다리와 허리에서)
        low = make(("l_stand_calm", bvh, m2m))[1]
        c = graft(low, F.hold(make(("l_walk_load", bvh, m2m))[1], 0.3, low.length))
    elif name in LIFT:
        src, t0, _ = ONCE["l_lift_box_f"]
        c = ground(narrow(M.stay(_bvh(bvh, src, t0, 99), loop=False), STANCE_MAX))
        c = lift(F.seg(c, 1.2, 4.8), make(("l_walk_load", bvh, m2m))[1])
        if LIFT[name]:
            back = c.copy()
            for tab in (back.rot, back.pos):
                for b in tab:
                    tab[b] = tab[b][::-1].copy()
            c = back
        loop = False
    elif name in L.NAMES:
        c, loop = L.make(name, lambda n: make((n, bvh, m2m))[1])
        if name.startswith("l_walk"):
            v = F.ground_speed(c)
    else:
        f, loop = M2M[name]
        c = _m2m(m2m, f)
        if name in STAND:
            c = narrow(c, STANCE_MAX)
    if name in BENT:
        c = upright(c, BENT[name])
    was = C.note(c)
    if name in GAITS or name in M2M_GAITS or name in SHIFTS or name in LOOPS or name in ONCE or name in M2M:
        src = (GAITS.get(name) or SHIFTS.get(name) or LOOPS.get(name) or ONCE.get(name) or ("",))[0]
        lying = name in TRANS or name in PROP or name in ("l_meditate", "l_sleep", "l_cry_sit", "l_write_sit", "l_pray") or name.startswith(("l_chair", "l_crouch"))
        if name not in ("l_sleep",) and name not in TRANS:
            c = C.settle(name, c, src.startswith("S:"), (name in LOOPS or name in ONCE or name in STAND) and not lying,
                         name in M2M or name in M2M_GAITS, v if name not in SHIFTS else 0.0)
    if name in FIST:
        for s in "lr":
            c = L.fist(c, s)
    c = L.ease_wrists(c, 52.0, 42.0) if name in L.TOOL_CLIPS else L.ease_wrists(c, 78.0 if name in PROP else 50.0)
    _, P = F.fk(c)
    low = min(P[b][:, 1].min() for b in ("ball_l", "ball_r", "foot_l", "foot_r"))
    gap = float(M._local(c)[0].__sub__(M._local(c)[-1]).__abs__().max())
    note = f"{c.length:5.2f}초 {v:4.2f}m/s 미끄러짐 {M.slide(c, -v if name in SHIFTS else v):.2f} 발바닥 {low:+.2f} 옮겨감 {np.hypot(*(P["pelvis"][-1] - P["pelvis"][0])[[0, 2]]) if not loop else 0:.2f} 이음매 {gap if loop else 0:.3f}\n      전 {was}\n      후 {C.note(c)}"
    return name, c, loop, v, note


def write(clips: list[tuple], out: str = OUT, table: bool = True) -> None:
    """뼈대와 동작만 담은 glb(몸은 점 하나짜리 — 엔진이 뼈대를 알아보게)."""
    g = F.base()
    o = glb.GlbOut()
    o.j["scene"], o.j["scenes"], o.j["nodes"] = 0, copy.deepcopy(g.j["scenes"][:1]), copy.deepcopy(g.j["nodes"])
    skin = copy.deepcopy(g.j["skins"][0])
    skin["inverseBindMatrices"] = o.accessor(g.accessor(skin["inverseBindMatrices"]).astype(np.float32).reshape(-1, 16))
    o.j["skins"] = [skin]
    first = True
    for n in o.j["nodes"]:
        if "mesh" in n:
            if first:
                n["mesh"], n["skin"], first = 0, 0, False
            else:
                n.pop("mesh")
                n.pop("skin", None)
    dot = np.zeros((3, 3), np.float32)
    dot[1, 0] = dot[2, 1] = 1e-4
    w = np.zeros((3, 4), np.float32)
    w[:, 0] = 1
    o.j["meshes"] = [{"name": "dot", "primitives": [{"attributes": {
        "POSITION": o.accessor(dot, minmax=True), "JOINTS_0": o.accessor(np.zeros((3, 4), np.uint8)), "WEIGHTS_0": o.accessor(w)}}]}]
    node = {n["name"]: i for i, n in enumerate(o.j["nodes"])}
    shift = {}
    for name, c, _loop, _v, _n in clips:
        if name in TRANS:
            c, shift[name] = pull_shift(c)
        ti = o.accessor(c.times.astype(np.float32), minmax=True)
        t0 = o.accessor(c.times[:1].astype(np.float32), minmax=True)
        sam, ch = [], []
        for path, tab in (("rotation", c.rot), ("translation", {"pelvis": c.pos["pelvis"], "root": c.pos["root"]})):
            for b, val in tab.items():
                if "_leaf_" in b or b.startswith("cloak"):
                    continue
                still = np.allclose(val, val[0], atol=1e-4)
                a = val[:1] if still else val
                if path == "rotation":
                    acc = o.accessor(np.round(np.clip(a, -1, 1) * 32767).astype(np.int16), normalized=True)
                else:
                    acc = o.accessor(a.astype(np.float32))
                sam.append({"input": t0 if still else ti, "output": acc, "interpolation": "LINEAR"})
                ch.append({"sampler": len(sam) - 1, "target": {"node": node[b], "path": path}})
        o.add("animations", {"name": name, "samplers": sam, "channels": ch})
    o.write(out)
    print(len(clips), "동작 →", os.path.normpath(out), f"{os.path.getsize(out) / 1e6:.1f} MB")
    if not table:
        return
    with open(TABLE, "w") as f:
        f.write("class_name LifeTable\n## tools/assets/life_moves.py가 쓴 표(손으로 고치지 않는다): 살아가는 동작 묶음(life_moves.glb)의 걸음 빠르기와 되풀이 여부.\n\n")
        f.write("## 걷기·뛰기가 1배로 돌 때 땅 빠르기(m/s)\nconst STRIDE := {\n")
        for name, _c, _l, v, _n in clips:
            if v > 0:
                f.write(f'\t"{name}": {v:.2f},\n')
        f.write("}\n## 한 번 하고 끝나는 몸짓(나머지는 되풀이)\nconst ONCE: Array[String] = [")
        f.write(", ".join(f'"{n}"' for n, _c, lo, _v, _t in clips if not lo) + "]\n")
        f.write("## 자세를 바꾸는 동안 몸이 옮겨 가는 거리와 각(왼쪽 m, 앞 m, 왼쪽으로 라디안 — 3k²−2k³ 곡선)\nconst SHIFT := {\n")
        for name, (x, z, a) in shift.items():
            f.write(f'\t"{name}": Vector3({x:.3f}, {z:.3f}, {np.radians(a):.3f}),\n')
        f.write("}\n")


def main() -> None:
    bvh, m2m = sys.argv[1], sys.argv[2]
    names = [*GAITS, *M2M_GAITS, *SPRINTS, *SHIFTS, *LOOPS, *ONCE, *M2M, *GRAFT, *LIFT, "l_stand_load", *L.NAMES]
    only = sys.argv[3:]
    with Pool(min(4, os.cpu_count() or 1)) as p:
        clips = p.map(make, [(n, bvh, m2m) for n in names if (n not in PARTS if not only else n in only)], chunksize=2)
    for name, _c, _l, _v, note in clips:
        print(f"  {name:16s} {note}")
    if not only:
        write(clips)


if __name__ == "__main__":
    main()
