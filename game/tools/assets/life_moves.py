#!/usr/bin/env python3
"""마을 사람·길동무의 살아가는 동작 묶음(assets/characters/life_moves.glb)을 굽는다.

성훈 님 12-23 「모션이 너무 갯수도 종류도 부족」「하나의 사이트만이 아니라 여러 사이트에서 가져오라」 — 사람 몸짓 기록(CMU 모션 캡처)과
작가 동작(Mesh2Motion)을 우리 뼈대로 옮겨, 걸음마다 땅에 발을 묶고(mocap.py) 되풀이 이음매를 없앤다.
주인공 동작 묶음(hero_m.glb)과 따로 두고 게임이 켜질 때 합쳐 쓴다(CharacterModel._hero_library). 이름은 l_로 시작한다.

  python3 tools/assets/life_moves.py <bvh 폴더> <mesh2motion glb 폴더(m2m_export.py)> [이름 ...]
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
import glb  # noqa: E402
import mocap as M  # noqa: E402
import motion_forge as F  # noqa: E402
import retarget as R  # noqa: E402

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
    "l_sweep": ("79_55", 1.4, 4.6, 1.5, 3.1), "l_sweep_b": ("80_19", 3, 13.8, 5, 10), "l_rake": ("80_34", 1.8, 9.4, 3, 7),
    "l_dig": ("79_04", 1.2, 6.6, 1.2, 4), "l_plant": ("80_09", 6.4, 11.6, 2.5, 5),
    "l_mix": ("80_16", 2.6, 9.4, 3, 6.4), "l_knead": ("79_14", 0.9, 5, 2, 4), "l_slice": ("79_09", 1, 5.6, 2, 4.4),
    "l_sew": ("80_04", 1.2, 8.6, 3, 7), "l_wash": ("79_90", 1.1, 8.4, 3, 7), "l_wipe": ("79_44", 1.4, 6.4, 2.5, 4.9),
    "l_paint": ("79_43", 1.2, 7, 3, 5.6), "l_chop": ("80_71", 2.6, 8.4, 1.5, 5.5), "l_saw": ("62_03", 3.4, 9.4, 1.2, 5),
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
    "l_harvest": ("harvest", True), "l_water": ("watering", True), "l_seed": ("plantseed", True), "l_shovel": ("dig", True), "l_mine": ("mining", True),
    "l_rope": ("ropepull", True), "l_push": ("push", True), "l_grab": ("pickup", False), "l_table": ("table", False), "l_write_sit": ("writing", True),
    "l_hammer_m": ("hammering", True), "l_reach": ("interact", False), "l_split": ("chopwood", True), "l_greet": ("greeting", False),
    "l_clap": ("clapping", True), "l_nod": ("nod", False), "l_yes": ("yes", False), "l_sing": ("singing", True), "l_confused": ("confused", False),
    "l_angry": ("angry", True), "l_shiver": ("shiver", True), "l_refuse": ("reject", False), "l_cry_sit": ("crysit", True),
    "l_spent": ("hunched", True), "l_tired_kneel": ("kneeling", True), "l_idle_a": ("idle_a", True), "l_hurt": ("hurt", True),
    "l_listen": ("listening", True), "l_idle_b": ("subtle", True), "l_shake": ("shakeoff", False), "l_torch": ("torch", True), "l_call": ("railcall", False),
    "l_kneel": ("kneel", False), "l_pray": ("pray", True), "l_meditate": ("meditate", True), "l_sleep": ("sleeping", True),
}
## 연장·그릇을 쥔 듯 손가락을 오므릴 일(나머지는 힘 뺀 손)
FIST = ["l_sweep", "l_sweep_b", "l_rake", "l_dig", "l_slice", "l_sew", "l_paint", "l_chop", "l_saw", "l_tap", "l_eat", "l_eat_b", "l_drink", "l_push_work",
        "l_mix", "l_walk_stern", "l_talk_argue", "l_cold", "l_cold_b", "l_angry"]
STAND = ["l_idle_a", "l_idle_b", "l_shake", "l_torch", "l_listen", "l_reach", "l_table", "l_water"]   ## 싸움 자세처럼 벌린 다리를 모을 작가 동작
BENT = {"l_wait_old": 20}  ## 너무 굽은 등을 세우는 각(°)
STANCE_MAX = 0.36          ## 제자리 일에서 두 발목 사이 옆 너비 위쪽 끝(m) — 기록한 사람이 다리를 크게 벌리고 선 것을 고친다


def _bvh(d: str, src: str, t0: float, t1: float) -> F.Clip:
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


def _m2m(d: str, name: str) -> F.Clip:
    t, rot, pos = R.retarget(glb.GltfIn(os.path.join(d, name + ".glb")), F.base())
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
    elif name in ONCE:
        src, t0, t1 = ONCE[name]
        c = ground(narrow(M.stay(_bvh(bvh, src, t0, t1), loop=False), STANCE_MAX))
        loop = False
    else:
        f, loop = M2M[name]
        c = _m2m(m2m, f)
        if name in STAND:
            c = narrow(c, STANCE_MAX)
    if name in BENT:
        c = upright(c, BENT[name])
    if name in FIST:
        for s in "lr":
            c = F.copy_fingers(c, s, F.load("sprint"), 0.1)
    _, P = F.fk(c)
    low = min(P[b][:, 1].min() for b in ("ball_l", "ball_r", "foot_l", "foot_r"))
    gap = float(M._local(c)[0].__sub__(M._local(c)[-1]).__abs__().max())
    note = f"{c.length:5.2f}초 {v:4.2f}m/s 미끄러짐 {M.slide(c, v):.2f} 발바닥 {low:+.2f} 이음매 {gap if loop else 0:.3f}"
    return name, c, loop, v, note


def write(clips: list[tuple]) -> None:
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
    for name, c, _loop, _v, _n in clips:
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
    o.write(OUT)
    print(len(clips), "동작 →", os.path.normpath(OUT), f"{os.path.getsize(OUT) / 1e6:.1f} MB")
    with open(TABLE, "w") as f:
        f.write("class_name LifeTable\n## tools/assets/life_moves.py가 쓴 표(손으로 고치지 않는다): 살아가는 동작 묶음(life_moves.glb)의 걸음 빠르기와 되풀이 여부.\n\n")
        f.write("## 걷기·뛰기가 1배로 돌 때 땅 빠르기(m/s)\nconst STRIDE := {\n")
        for name, _c, _l, v, _n in clips:
            if v > 0:
                f.write(f'\t"{name}": {v:.2f},\n')
        f.write("}\n## 한 번 하고 끝나는 몸짓(나머지는 되풀이)\nconst ONCE: Array[String] = [")
        f.write(", ".join(f'"{n}"' for n, _c, lo, _v, _t in clips if not lo) + "]\n")


def main() -> None:
    bvh, m2m = sys.argv[1], sys.argv[2]
    names = [*GAITS, *M2M_GAITS, *SPRINTS, *LOOPS, *ONCE, *M2M]
    only = sys.argv[3:]
    with Pool(min(4, os.cpu_count() or 1)) as p:
        clips = p.map(make, [(n, bvh, m2m) for n in names if not only or n in only], chunksize=2)
    for name, _c, _l, _v, note in clips:
        print(f"  {name:16s} {note}")
    if not only:
        write(clips)


if __name__ == "__main__":
    main()
