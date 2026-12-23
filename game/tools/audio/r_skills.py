"""스킬·자동 스킬(직업 3종) + 룬 문자 전투(가름) + 직업 장치(표식·등불막·새긴 문자).

컨셉 대조(직업-3종-스킬-기준서-v2 · 룬-문자-스킬-기준서-v3):
- 파수꾼 「태워서 지킨다」: 대검의 무게(낮은 바람·쿵) + 불씨가 타는 결. 룬빛은 마지막에만.
- 길잡이 「밝혀서 쫓는다」: 활대·시위·깃 바람 + 빛 화살(맑고 높은 종, 신호탄 쉿).
- 점등사 「읽고 새긴다」: 새기는 긁힘(돌·쇠 위 철필) + 등불 유리 웅웅 + 서리(얼음 갈라짐)·잿불(숯).
- 룬빛 음은 D 단조 5음계. 적 예고 음색(금관 으르렁)은 쓰지 않는다.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from r_world import fire_real
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec

# ================================================================== 파수꾼(대검)


@snd("skill/berserker/q_spin_start", n=3, cat="skill", max=1, desc="Q 회오리 시작: 몸을 감았다 푸는 무거운 바람 + 불씨 일어남")
def _q_start(rng, i):
    return mix((kit.whoosh(0.5, rng, 120, 800, 0.75, weight=2.5, ring=0.6), 0, 1.0), (kit.ember_burst(rng, 0.5) * 0.5, 0.35, 1.0),
               (pick("CLOTHMvmt_MovementWithGear", rng) * 0.6, 0, 1.0))


@snd("skill/berserker/q_spin_loop", n=1, cat="skill", vol=-2, max=1, loop=True, desc="Q 회오리 도는 동안(0.2초마다 한 바퀴 — 반복): 대검이 원을 그리는 바람 + 잿불 꼬리")
def _q_loop(rng, i):
    d = 4.0
    rev = 0.2 * 2   # 한 바퀴 0.4초(판정 0.2초 두 번에 한 바퀴)
    y = np.zeros(sec(d), dtype=np.float32)
    k = 0
    while k * rev < d:
        w = kit.whoosh(rev * 1.1, rng, 180, 1500, 0.55, weight=2.0, ring=0.5)
        s = sec(k * rev)
        e = min(len(y), s + len(w))
        y[s:e] += w[: e - s]
        if s + len(w) > len(y):   # 끝을 넘친 꼬리는 처음으로 감아 붙임(반복 이음매가 안 튀게)
            y[: s + len(w) - len(y)] += w[e - s:]
        k += 1
    xf = sec(0.3)
    fire = fire_real(d + 0.3, rng, 0.8) * 0.35
    head = fire[:xf] * np.linspace(0, 1, xf) + fire[sec(d):sec(d) + xf] * np.linspace(1, 0, xf)
    fire = np.concatenate([head, fire[xf:sec(d)]])
    return y + fire


@snd("skill/berserker/q_spin_end", n=2, cat="skill", max=1, desc="Q 회오리 끝: 칼을 멈추며 끌리는 소리 + 숨")
def _q_end(rng, i):
    return mix((kit.whoosh(0.35, rng, 900, 200, 0.2, weight=2), 0, 1.0), (kit.stone_scrape(rng, 0.4, -6) * 0.5, 0.15, 1.0))


@snd("skill/berserker/q_trail", n=4, cat="emit", vol=-8, max=3, desc="Q 지나간 자리 잿불 자국이 붙음(지글)")
def _q_trail(rng, i):
    d = 1.2
    return mix((kit.fire_whoosh(rng, 0.6, 0.05) * 0.5, 0, 1.0), (fire_real(d, rng, 0.4) * env_points(d, [(0, 1), (d, 0)]), 0, 1.0))


@snd("skill/berserker/w_windup", n=3, cat="skill", max=1, desc="W 처형 베기: 대검을 어깨 뒤로 크게 감음(가죽 삐걱 + 낮게 끌어올리는 바람)")
def _w_wind(rng, i):
    d = 0.4
    lift = kit.whoosh(d, rng, 100, 500, 0.8, weight=2.5) * 0.7
    leather = resample_pitch(pick("handleSmallLeather", rng), -3) * 0.6
    return mix((lift, 0, 1.0), (leather, 0, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng) * 0.5, 0.05, 1.0))


@snd("skill/berserker/w_sweep", n=4, cat="skill_big", max=1, desc="W 처형 베기 휩쓸기(300°): 길고 두꺼운 바람 + 불씨 꼬리 + 쇠 울림")
def _w_sweep(rng, i):
    d = 0.75
    w = kit.whoosh(d, rng, 110, 1600, 0.45, weight=3.2, ring=1.0, q=1.2)
    r = kit.rec_swoosh(rng, -9, 1.6) * 0.8
    fire = kit.ember_burst(rng, 0.8) * 0.45
    return mix((w, 0, 1.0), (r, 0.05, 1.0), (fire, 0.25, 1.0), (dsp.thump(0.4, 90, 40, 0.1), 0.3, 0.5))


@snd("skill/berserker/w_reset", n=1, cat="rune", vol=-2, max=1, pos=False, desc="W 처치로 재사용 대기 풀림: 칼날이 잿불로 다시 달아오름")
def _w_reset(rng, i):
    return mix((kit.fire_whoosh(rng, 0.6, 0.06) * 0.6, 0, 1.0), (kit.rune_chime(rng, [69, 74], 0.9, 0.7, 0.05) * 0.45, 0.02, 1.0))


@snd("skill/berserker/e_guard", n=3, cat="skill", max=1, desc="E 잿빛 방벽 세움: 대검을 앞에 꽂듯 세움(쇠 쿵 + 재가 막처럼 일어남)")
def _e_guard(rng, i):
    plant = mix((resample_pitch(pick("impactPlate_heavy", rng), -6), 0, 1.0), (dsp.thump(0.4, 100, 40, 0.1), 0, 0.8))
    ash = bp(noise(0.9, rng, "pink"), 300, 2500) * env_points(0.9, [(0, 0), (0.08, 1), (0.9, 0)]) * 0.5
    hum = dsp.drone(0.9, rng, 55, 0.6, 3) * env_points(0.9, [(0, 0), (0.1, 0.6), (0.9, 0.2)]) * 0.4
    return mix((plant, 0, 1.0), (ash, 0, 1.0), (hum, 0.02, 1.0))


@snd("skill/berserker/e_block", n=6, cat="impact", vol=1, max=3, desc="E 버티는 동안 막음: 적 공격이 칼등에 맞고 튕김(쇠 + 불씨 튐)")
def _e_block(rng, i):
    return mix((resample_pitch(pick("impactMetal_heavy", rng), -3), 0, 1.0), (pick("WEAPSwrd_SwordClash", rng) * 0.5, 0, 1.0),
               (kit.ember_burst(rng, 0.4) * 0.5, 0.01, 1.0), (dsp.thump(0.3, 120, 50, 0.07), 0, 0.6))


@snd("skill/berserker/e_counter", n=3, cat="skill_big", max=1, desc="E 받아치기: 막은 힘을 둘레로 터뜨림(쿵 + 둥근 바람 + 재 폭풍)")
def _e_counter(rng, i):
    ring = kit.whoosh(0.55, rng, 150, 1800, 0.25, weight=2.8, ring=0.7)
    return mix((ring, 0, 1.0), (kit.ground_slam(rng, 0.8), 0.05, 0.8), (kit.ember_burst(rng, 0.9) * 0.6, 0.05, 1.0))


@snd("skill/berserker/r_jump", n=3, cat="skill", max=1, desc="R 도약: 땅을 박차고 뛰어오름(흙 차임 + 망토 펄럭 + 위로 솟는 바람)")
def _r_jump(rng, i):
    push = mix((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -3), 0, 1.0), (kit.debris(rng, 0.6, 0.3) * 0.5, 0, 1.0))
    rise = kit.whoosh(0.6, rng, 300, 1800, 0.35, weight=1.5)
    flap = resample_pitch(pick("CLOTHFlp_FlagFlapping", rng)[: sec(0.6)], -2) * 0.4
    return mix((push, 0, 1.0), (rise, 0.02, 1.0), (dsp.fade(flap, 0.05, 0.2), 0.05, 1.0))


@snd("skill/berserker/r_slam", n=4, cat="skill_big", vol=3, max=1, desc="R 내려찍기 착지: 큰 쿵 + 땅 갈라짐 + 충격파 + 흙비")
def _r_slam(rng, i):
    shock = kit.whoosh(0.8, rng, 80, 700, 0.15, weight=3.5) * 0.8
    return mix((kit.ground_slam(rng, 1.4), 0, 1.0), (shock, 0.02, 1.0), (kit.ember_burst(rng, 0.9) * 0.6, 0.02, 1.0),
               (kit.debris(rng, 1.8, 1.2) * 0.7, 0.25, 1.0))


@snd("skill/berserker/ult_gather", n=2, cat="skill_big", max=1, desc="F 룬 해방 모음: 칼을 머리 위로 — 룬빛이 빨려들며 낮은 화음이 차오름")
def _ult_gather(rng, i):
    d = 1.3
    rise = dsp.drone(d, rng, 73.4, 0.3, 5) * env_points(d, [(0, 0), (d, 1)]) * 0.7
    suck = kit.whoosh(d, rng, 4000, 400, 0.85, q=2) * 0.6
    ch = dsp.pad(kit.rune_chime(rng, [50, 57, 62, 65, 69], d, 0.8, 0.18), sec(d + 0.8)) * env_points(d + 0.8, [(0, 0.3), (d, 1), (d + 0.8, 0)]) * 0.5
    return mix((rise, 0, 1.0), (suck, 0, 1.0), (ch, 0, 1.0))


@snd("skill/berserker/ult_strike", n=2, cat="skill_big", vol=4, max=1, desc="F 룬 해방 내려벰: 땅까지 베어 룬 원이 새겨짐(거대한 쿵 + 룬 종)")
def _ult_strike(rng, i):
    return mix((kit.whoosh(0.4, rng, 200, 2500, 0.6, weight=3, ring=1.2), 0, 1.0), (kit.ground_slam(rng, 1.6), 0.3, 1.0),
               (kit.rune_chime(rng, [38, 50, 57, 62, 74], 3.0, 1.0, 0.0) * 0.8, 0.3, 1.0), (kit.ember_burst(rng, 1.0) * 0.6, 0.3, 1.0))


@snd("skill/berserker/ult_blast", n=2, cat="skill_big", vol=4, max=1, desc="F 룬 원이 다시 크게 터짐(빛 폭발 + 낮은 울림이 퍼짐)")
def _ult_blast(rng, i):
    d = 2.6
    boom = dsp.thump(d, 70, 22, 0.6) * 1.2
    air = bp(noise(d, rng, "pink"), 200, 6000) * env_exp(d, 0.4) * 0.8
    glass = kit.shard_tinkle(rng, 1.5, 14) * 0.5
    choir = dsp.drone(d, rng, 146.8, 0.2, 5) * env_exp(d, 0.9) * 0.4
    return mix((boom, 0, 1.0), (air, 0, 1.0), (glass, 0.05, 1.0), (choir, 0, 1.0), (kit.debris(rng, 2.0, 1.4) * 0.6, 0.1, 1.0))


@snd("skill/berserker/upheaval", n=3, cat="skill_big", max=1, desc="(예비) 대지 가르기: 칼끝으로 땅을 갈라 앞으로 균열이 달림")
def _upheaval(rng, i):
    d = 1.4
    run = np.zeros(sec(d), dtype=np.float32)
    for k in range(7):
        c = resample_pitch(pick("impactMining", rng), -8 + k * 0.5) * (1 - k * 0.08)
        s = sec(k * 0.12)
        run[s:s + len(c)] += c[: len(run) - s]
    return mix((kit.ground_slam(rng, 1.0), 0, 0.9), (run, 0.05, 1.0), (kit.debris(rng, 1.5, 1.0) * 0.5, 0.2, 1.0))


# ---------------------------------------------------------------- 룬 문자 전투(가름 — 시험 중)

@snd("rune/glyph_stroke", n=8, cat="rune", max=3, desc="룬 문자 한 획: 칼날이 허공에 빛 글자를 긋는 긁힘 + 획 끝 맑은 음(획마다 음이 다름)")
def _stroke(rng, i):
    d = 0.45
    sc = kit.stone_scrape(rng, d, 6) * 0.35
    light = kit.whoosh(d, rng, 1800, 6000, 0.6, q=3) * 0.5
    note = dsp.PENTA_D[i % 5] + 12
    return mix((sc, 0, 1.0), (light, 0, 1.0), (kit.rune_chime(rng, [note], 0.8, 1.0) * 0.45, d * 0.7, 1.0))


@snd("rune/glyph_seal", n=3, cat="rune", vol=2, max=1, desc="룬 문자 다 새김(인장): 획들이 한 글자로 잠기며 화음")
def _seal(rng, i):
    notes = [62, 69, 74, 77] if i != 2 else [62, 67, 74, 79]
    return mix((kit.rune_chime(rng, notes, 1.8, 1.0, 0.03) * 0.7, 0, 1.0), (dsp.thump(0.5, 140, 60, 0.1) * 0.5, 0, 1.0),
               (kit.shard_tinkle(rng, 1.0, 6) * 0.3, 0.05, 1.0))


@snd("rune/glyph_fly", n=3, cat="rune", max=2, desc="새긴 글자가 탄으로 날아가 벰(빛 칼바람)")
def _glyph_fly(rng, i):
    return mix((kit.whoosh(0.5, rng, 600, 5000, 0.3, q=2, ring=0.8), 0, 1.0), (kit.glass_hum(0.5, rng, 587) * env_exp(0.5, 0.15) * 0.3, 0, 1.0))


@snd("rune/glyph_read", n=4, cat="rune", vol=1, max=2, desc="새겨 둔 문자를 읽어 터뜨림(빛이 갈라지며 터짐)")
def _glyph_read(rng, i):
    return mix((kit.rune_chime(rng, [74, 81, 86], 1.0, 1.2, 0.02) * 0.5, 0, 1.0), (kit.ember_burst(rng, 0.6) * 0.6, 0, 1.0),
               (dsp.thump(0.4, 150, 50, 0.08), 0, 0.6))


# ---------------------------------------------------------------- 파수꾼 자동 스킬(검·룬)

@snd("auto/afterimage", n=4, cat="skill", vol=-4, max=2, desc="잔영 베기: 룬빛 칼 잔상이 같은 궤적을 다시 벰(유리 같은 바람)")
def _afterimage(rng, i):
    return mix((kit.whoosh(0.4, rng, 900, 4500, 0.45, q=2.2) * 0.8, 0, 1.0), (kit.rune_chime(rng, None, 0.6, 0.9) * 0.3, 0.15, 1.0))


@snd("auto/blades_loop", n=1, cat="skill", vol=-12, max=1, loop=True, desc="룬 칼날 3자루가 몸 둘레를 도는 동안(낮은 웅웅 + 맴도는 바람)")
def _blades_loop(rng, i):
    d = 6.0
    spin = 4.2 / (2 * np.pi) * 3   # 칼 3자루가 지나가는 빈도(Hz)
    t = dsp.t_axis(d)
    am = 0.5 + 0.5 * np.cos(2 * np.pi * spin * t) ** 8
    air = bp(noise(d, rng, "pink"), 800, 3500) * am * 0.5
    hum = kit.glass_hum(d, rng, dsp.mtof(57), 0.3) * 0.3
    return air + hum


@snd("auto/blade_hit", n=5, cat="impact", vol=-4, max=3, desc="룬 칼날이 적을 스침")
def _blade_hit(rng, i):
    return mix((kit.blade_hit(rng, "flesh", 0.5) * 0.6, 0, 1.0), (kit.rune_chime(rng, None, 0.4, 1.0) * 0.3, 0, 1.0))


@snd("auto/wave", n=4, cat="skill", vol=-3, max=2, desc="검기(파동 룬): 칼바람이 앞으로 날아감")
def _wave(rng, i):
    return mix((kit.whoosh(0.7, rng, 400, 3000, 0.25, q=1.8, ring=0.6), 0, 1.0), (kit.ember_burst(rng, 0.4) * 0.3, 0, 1.0))


@snd("auto/burst", n=4, cat="skill", vol=-1, max=2, desc="처치 폭발(룬 파열): 쓰러진 자리에서 룬빛이 터짐")
def _burst(rng, i):
    return mix((dsp.thump(0.6, 130, 40, 0.15), 0, 0.9), (kit.ember_burst(rng, 0.8), 0, 1.0), (kit.shard_tinkle(rng, 0.6, 5) * 0.4, 0, 1.0))


# ------------------------------------------------------------------ 파수꾼 몸 기술 여섯(g1.3.181 기술 → g1.3.193 소리)
# 대검의 무게(낮은 바람·쿵) + 땅(돌·흙) + 불씨. 기술마다 한 번에 알아듣는 몸짓 소리를 하나씩 둔다.


@snd("skill/berserker/neoseol_drive", n=2, cat="skill", max=1, desc="대지 분쇄: 대검을 앞 땅에 내리박아 끌어 올림(쇠가 돌을 긁는 끌림 + 묵직한 박힘)")
def _neoseol_drive(rng, i):
    bite = mix((kit.ground_slam(rng, 0.6), 0, 0.9), (resample_pitch(pick("impactMetal_heavy", rng), -5) * 0.5, 0, 1.0))
    drag = kit.stone_scrape(rng, 0.45, -7) * 0.7
    lift = kit.whoosh(0.35, rng, 120, 700, 0.6, weight=2.4) * 0.6
    return mix((kit.whoosh(0.25, rng, 300, 1200, 0.8, weight=2.0) * 0.5, 0, 1.0), (bite, 0.2, 1.0), (drag, 0.24, 1.0), (lift, 0.32, 1.0))


@snd("skill/berserker/neoseol_rock", n=4, cat="skill_big", max=3, desc="대지 분쇄: 칼끝 줄을 따라 바위가 땅을 찢고 솟음(갈라짐 + 돌 부서짐 + 흙비)")
def _neoseol_rock(rng, i):
    crack = hp(noise(0.08, rng), 900) * env_exp(0.08, 0.015) * 1.2
    rise = resample_pitch(pick("impactMining", rng), rng.uniform(-6, -2)) * 0.9
    boom = dsp.thump(0.5, 110, 40, 0.12) * 0.8
    return mix((crack, 0, 1.0), (boom, 0, 1.0), (rise, 0.01, 1.0), (kit.debris(rng, 0.9, 0.7) * 0.6, 0.05, 1.0))


@snd("skill/berserker/chidaleum_rush", n=2, cat="skill", max=1, desc="성문 돌파: 대검을 앞세워 8m를 내달림(쿵쿵 박차는 발 + 낮게 밀리는 바람 + 갑옷)")
def _chidaleum_rush(rng, i):
    parts = [(kit.whoosh(0.5, rng, 90, 600, 0.5, weight=3.0) * 0.8, 0.05, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng) * 0.6, 0, 1.0)]
    for k in range(4):
        parts.append((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -4 + rng.uniform(-1, 1)) * 0.8, k * 0.11, 1.0))
    parts.append((resample_pitch(pick("METLImpt_MetalObjDrop", rng), -6) * 0.25, 0.2, 1.0))
    return mix(*parts)


@snd("skill/berserker/chidaleum_rise", n=3, cat="skill_big", max=1, desc="성문 돌파 끝: 아래에서 위로 크게 올려 베어 띄움(솟는 바람 + 쇠 울림 + 불씨 튐)")
def _chidaleum_rise(rng, i):
    up = kit.whoosh(0.45, rng, 150, 2600, 0.45, weight=2.6, ring=0.9)
    return mix((up, 0, 1.0), (resample_pitch(pick("FGHTImpt_PunchHardest", rng), -6) * 0.6, 0.18, 1.0),
               (kit.ember_burst(rng, 0.6) * 0.5, 0.2, 1.0), (dsp.thump(0.3, 140, 60, 0.07) * 0.6, 0.18, 1.0))


@snd("skill/berserker/paengi_throw", n=2, cat="skill", max=1, desc="선회검: 대검을 팽이처럼 돌려 던짐 — 날아가고 되돌아오는 동안 쇳날이 공기를 가르는 붕붕(약 1초)")
def _paengi_throw(rng, i):
    d = 1.0
    rate = rng.uniform(11, 13)   # 초당 회전
    t = dsp.t_axis(d)
    whirl = bp(noise(d, rng, "pink"), 250, 2200) * (0.35 + 0.65 * np.abs(np.sin(np.pi * rate * t))) ** 2
    near = env_points(d, [(0, 0.3), (0.1, 1.0), (0.45, 0.45), (0.55, 0.45), (0.9, 1.0), (d, 0.4)])   # 멀어졌다 돌아옴
    ring = osc(dsp.glide(330, 300, d, 1), d) * 0.05 * near
    return mix((kit.whoosh(0.3, rng, 200, 1500, 0.4, weight=2.4) * 0.6, 0, 1.0), (whirl * near * 0.7, 0.05, 1.0), (ring, 0.05, 1.0))


@snd("skill/berserker/paengi_catch", n=2, cat="skill", max=1, desc="선회검: 되돌아온 칼을 손으로 받음(자루 잡는 쇳소리 + 가죽 + 짧은 숨)")
def _paengi_catch(rng, i):
    return mix((resample_pitch(pick("impactMetal_heavy", rng), -2) * 0.6, 0, 1.0), (resample_pitch(pick("handleSmallLeather", rng), -2) * 0.6, 0.01, 1.0),
               (pick("WEAPSwrd_SwordScrape", rng)[: sec(0.25)] * 0.3, 0.02, 1.0))


@snd("skill/berserker/kalbaram_wave", n=4, cat="skill", max=2, desc="검풍 일섬: 잿불 초승달 검기가 날아감(넓게 찢는 바람 + 불꽃 꼬리)")
def _kalbaram_wave(rng, i):
    cut = kit.whoosh(0.55, rng, 250, 3200, 0.25, weight=2.0, ring=0.7)
    return mix((cut, 0, 1.0), (kit.fire_whoosh(rng, 0.7, 0.05) * 0.55, 0.03, 1.0), (bp(noise(0.5, rng), 2500, 7000) * env_exp(0.5, 0.15) * 0.15, 0.03, 1.0))


@snd("skill/berserker/kalbaram_big", n=2, cat="skill_big", vol=2, max=1, desc="검풍 일섬 셋째: 위에서 내려 그은 큰 검기(낮고 두꺼운 칼바람 + 불 포효)")
def _kalbaram_big(rng, i):
    cut = kit.whoosh(0.8, rng, 120, 2400, 0.3, weight=3.2, ring=1.1)
    return mix((cut, 0, 1.0), (kit.fire_whoosh(rng, 1.0, 0.08) * 0.8, 0.02, 1.0), (dsp.thump(0.4, 120, 45, 0.1) * 0.6, 0, 1.0))


@snd("skill/berserker/me_gather", n=2, cat="skill_big", max=1, desc="파성추: 대검을 머리 위로 들고 0.8초 불씨를 모음(낮게 차오르는 불 + 쇠가 달아오름)")
def _me_gather(rng, i):
    d = 0.9
    roar = fire_real(d, rng, 1.2) * env_points(d, [(0, 0.1), (d, 1.0)]) * 0.7
    heat = osc(dsp.glide(70, 110, d, -2), d, "saw")
    heat = lp(heat, 400) * env_points(d, [(0, 0), (d, 0.25)])
    lift = kit.whoosh(0.4, rng, 150, 900, 0.7, weight=2.4) * 0.6
    return mix((lift, 0, 1.0), (pick("CLOTHMvmt_MovementWithGear", rng) * 0.4, 0, 1.0), (roar, 0.05, 1.0), (heat, 0.05, 1.0))


@snd("skill/berserker/me_slam", n=3, cat="skill_big", vol=4, max=1, desc="파성추 내리찍음: 성벽을 치는 쇠메(가장 큰 쿵 + 땅 무너짐 + 불씨) → 땅이 한 번 더 울림")
def _me_slam(rng, i):
    after = mix((dsp.thump(1.0, 60, 24, 0.4) * 0.9, 0, 1.0), (kit.debris(rng, 1.6, 1.3) * 0.6, 0, 1.0))
    return mix((kit.ground_slam(rng, 1.8), 0, 1.1), (kit.whoosh(0.9, rng, 70, 600, 0.1, weight=3.8) * 0.8, 0.01, 1.0),
               (kit.ember_burst(rng, 1.0) * 0.6, 0.02, 1.0), (after, 0.42, 1.0))


@snd("skill/berserker/dorikkae_chop", n=5, cat="skill", max=2, desc="잿불 난무: 도리깨질하듯 빠르게 내리침(짧고 무거운 바람 + 땅 탁 + 불씨)")
def _dorikkae_chop(rng, i):
    return mix((kit.whoosh(0.22, rng, 200, 1800, 0.7, weight=2.2), 0, 1.0), (dsp.thump(0.25, 150, 55, 0.06) * 0.8, 0.14, 1.0),
               (resample_pitch(pick("impactMining", rng), -4) * 0.35, 0.14, 1.0), (kit.ember_burst(rng, 0.35) * 0.35, 0.15, 1.0))


@snd("skill/berserker/dorikkae_sweep", n=2, cat="skill_big", vol=2, max=1, desc="잿불 난무 마무리: 몸을 한 바퀴 돌려 크게 휩쓺(둥근 큰 바람 + 잿불 포효)")
def _dorikkae_sweep(rng, i):
    return mix((kit.whoosh(0.6, rng, 120, 2000, 0.5, weight=3.0, ring=1.0), 0, 1.0), (kit.fire_whoosh(rng, 0.8, 0.1) * 0.7, 0.05, 1.0),
               (pick("CLOTHMvmt_MovementWithGear", rng) * 0.5, 0, 1.0))


# ================================================================== 길잡이(활)

@snd("skill/hunter/q_fan", n=3, cat="skill", max=1, desc="Q 갈래 화살: 다섯 대를 한꺼번에 놓음(시위 여럿 + 깃 바람 부채)")
def _hq(rng, i):
    parts = [(kit.whoosh(0.2, rng, 600, 2500, 0.8) * 0.5, 0, 1.0)]
    for k in range(5):
        parts.append((kit.whoosh(0.4, rng, 1500, 4500 + 300 * k, 0.25, q=3) * 0.35, 0.2 + k * 0.012, 1.0))
    parts.append((_twang(rng, 1.3), 0.2, 1.2))
    return mix(*parts)


def _twang(rng, power: float = 1.0) -> np.ndarray:
    f = rng.uniform(85, 110) / power ** 0.3
    tw = (osc(f, 0.4) + 0.5 * osc(f * 2.01, 0.4) + 0.2 * osc(f * 3.05, 0.4)) * env_exp(0.4, 0.08) * 0.5
    snap = bp(noise(0.05, rng), 800, 4000) * env_exp(0.05, 0.008) * 1.2
    return mix((snap, 0, 1.0), (tw, 0, 1.0), (dsp.thump(0.2, 170, 70, 0.04), 0, 0.6 * power))


@snd("skill/hunter/w_flare_shot", n=3, cat="skill", max=1, desc="W 신호 화살 쏨: 하늘로 솟는 빛 화살(쉿 하고 올라감)")
def _hw_shot(rng, i):
    d = 1.0
    rise = kit.whoosh(d, rng, 800, 6000, 0.7, q=3) * 0.7
    fizz = hp(noise(d, rng), 3000) * env_points(d, [(0, 0), (0.1, 0.4), (d, 0)]) * 0.2
    return mix((_twang(rng), 0, 1.0), (rise, 0.02, 1.0), (fizz, 0.02, 1.0))


@snd("skill/hunter/w_flare_land", n=2, cat="skill_big", max=1, desc="W 신호 화살 꽂힘: 신호탄이 확 피어남(밝은 쉿 + 맑은 화음)")
def _hw_land(rng, i):
    pop = mix((dsp.thump(0.4, 200, 60, 0.07), 0, 1.0), (bp(noise(0.8, rng), 1500, 9000) * env_exp(0.8, 0.25) * 0.7, 0, 1.0))
    return mix((pop, 0, 1.0), (kit.rune_chime(rng, [74, 81, 86, 89], 2.0, 1.2, 0.04) * 0.4, 0.02, 1.0),
               (kit.fire_whoosh(rng, 0.8, 0.05) * 0.5, 0, 1.0))


@snd("skill/hunter/w_flare_loop", n=1, cat="emit", vol=-10, max=2, loop=True, dist=20, desc="W 신호탄이 타는 동안(마그네슘 불꽃 지글 — 반복)")
def _hw_loop(rng, i):
    d = 6.0
    sizzle = hp(noise(d, rng), 2500) * (0.6 + 0.4 * dsp.lfo_noise(d, 6, rng)) * 0.25
    return sizzle + dsp.crackle(d, rng, 35, 1.4) * 0.6 + kit.glass_hum(d, rng, dsp.mtof(86), 0.4) * 0.05


@snd("skill/hunter/e_leap_shot", n=3, cat="skill", max=1, desc="E 물러서며 쏘기: 뒤로 뛰는 발 + 망토 + 세 대 연달아 놓음")
def _he(rng, i):
    parts = [(resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -1), 0, 0.8), (pick("CLOTHMvmt_", rng), 0.02, 0.8),
             (kit.whoosh(0.4, rng, 300, 1800, 0.4, weight=1.4) * 0.6, 0, 1.0)]
    for k in range(3):
        parts.append((_twang(rng, 0.9) * 0.8, 0.12 + k * 0.07, 1.0))
    parts.append((resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -2), 0.45, 0.7))
    return mix(*parts)


@snd("skill/hunter/r_draw", n=2, cat="skill", max=1, desc="R 관통 사격 당김: 활을 끝까지 — 활대가 길게 삐걱이며 긴장")
def _hr_draw(rng, i):
    d = 0.7
    cr = resample_pitch(pick("WOODFric_CreaksCreepy_", rng), 2)
    cr = dsp.fade(cr[: sec(d)], 0.05, 0.1) * 0.6
    tense = osc(dsp.glide(300, 520, d, -2), d) * env_points(d, [(0, 0), (d, 0.15)])
    return mix((cr, 0, 1.0), (tense, 0, 1.0), (bp(noise(d, rng), 2000, 5000) * env_points(d, [(0, 0), (d, 0.2)]), 0, 1.0))


@snd("skill/hunter/r_release", n=3, cat="skill_big", vol=2, max=1, desc="R 관통 사격 놓음: 큰 화살이 공기를 찢고 곧게 꿰뚫어 감")
def _hr_rel(rng, i):
    tear = kit.whoosh(0.7, rng, 500, 7000, 0.12, q=1.5) * 0.9
    crack = hp(noise(0.03, rng), 2000) * env_exp(0.03, 0.005) * 1.5   # 음속 딱
    return mix((_twang(rng, 2.0), 0, 1.3), (crack, 0.02, 1.0), (tear, 0.01, 1.0), (dsp.thump(0.3, 120, 50, 0.08), 0, 0.7))


@snd("skill/hunter/ult_launch", n=2, cat="skill_big", max=1, desc="F 새벽 화살비: 하늘 높이 한 묶음을 쏘아 올림")
def _hu_launch(rng, i):
    return mix((_twang(rng, 1.8), 0, 1.0), (kit.whoosh(1.2, rng, 600, 5000, 0.75, q=2.5), 0.02, 0.9),
               (kit.rune_chime(rng, [62, 69, 74], 1.4, 1.0, 0.2) * 0.3, 0.6, 1.0))


@snd("skill/hunter/ult_rain_loop", n=1, cat="skill_big", vol=-3, max=1, loop=True, desc="F 화살비가 쏟아지는 동안(빛 화살이 촘촘히 떨어져 박힘 — 반복)")
def _hu_rain(rng, i):
    d = 3.0
    y = np.zeros(sec(d), dtype=np.float32)
    t = 0.0
    while t < d - 0.4:
        t += rng.exponential(0.045)
        w = kit.whoosh(0.25, rng, 2500, 6000, 0.7, q=3) * rng.uniform(0.15, 0.4)
        hit = resample_pitch(pick("impactWood_light", rng), rng.uniform(0, 5)) * rng.uniform(0.1, 0.3)
        s = sec(t)
        for x, o in ((w, 0), (hit, sec(0.18))):
            e = min(len(y), s + o + len(x))
            y[s + o:e] += x[: e - s - o]
    glow = kit.glass_hum(d, rng, dsp.mtof(74), 0.5) * 0.08
    return y + glow


@snd("skill/hunter/mark_set", n=3, cat="rune", vol=-2, max=2, desc="사냥감 표식 붙음: 맑은 딸깍 + 위로 올라가는 두 음")
def _mark(rng, i):
    return mix((resample_pitch(pick("metalLatch", rng), 4) * 0.4, 0, 1.0), (kit.rune_chime(rng, [69, 76], 0.9, 1.0, 0.06) * 0.5, 0.01, 1.0))


@snd("skill/hunter/mark_hop", n=3, cat="rune", vol=-3, max=2, desc="표식이 다음 사냥감으로 옮겨 감(빛이 휙 건너뜀)")
def _mark_hop(rng, i):
    return mix((kit.whoosh(0.3, rng, 1500, 5000, 0.4, q=3) * 0.6, 0, 1.0), (kit.rune_chime(rng, [76], 0.6, 1.0) * 0.4, 0.2, 1.0))


@snd("skill/hunter/mark_clear", n=1, cat="rune", vol=-8, max=1, desc="표식 사라짐")
def _mark_clear(rng, i):
    return kit.rune_chime(rng, [69, 62], 0.6, 0.6, 0.08) * 0.4


@snd("auto/hunter/seek_arrow", n=4, cat="skill", vol=-4, max=3, desc="(길잡이) 파동 룬: 휘어 날아가는 깃 화살")
def _seek(rng, i):
    d = 0.6
    w = kit.whoosh(d, rng, 1800, 3800, 0.5, q=3)
    return w * (0.8 + 0.2 * osc(rng.uniform(5, 9), d))


@snd("auto/hunter/shadow_arrow", n=3, cat="skill", vol=-5, max=2, desc="(길잡이) 잔영 룬: 그림자 화살이 같은 길로(낮고 속삭이는 바람)")
def _shadow(rng, i):
    return lp(kit.whoosh(0.5, rng, 600, 2400, 0.3, q=2), 3000) * 0.9


@snd("auto/hunter/chain_bolt", n=5, cat="skill", vol=-2, max=3, desc="(길잡이) 사슬 룬: 치명타에서 번개가 둘에게 튐(딱 찢는 빛)")
def _chain(rng, i):
    d = 0.4
    crack = hp(noise(d, rng), 1200) * env_exp(d, 0.04) * (0.5 + 0.5 * (rng.random(sec(d)) > 0.7))
    buzz = bp(osc(rng.uniform(55, 70), d, "saw"), 300, 3000) * env_exp(d, 0.1) * 0.4
    return mix((crack, 0, 1.0), (buzz, 0, 1.0), (crack[::-1][: sec(0.2)] * 0.4, 0.1, 1.0))


@snd("auto/hunter/trap_set", n=2, cat="rune", vol=-6, max=2, desc="(길잡이) 덫 룬 놓임(땅에 작은 빛 고리가 찰칵)")
def _trap_set(rng, i):
    return mix((resample_pitch(pick("metalLatch", rng), 2) * 0.5, 0, 1.0), (kit.rune_chime(rng, [57], 0.5, 0.8) * 0.3, 0, 1.0))


@snd("auto/hunter/trap_blast", n=3, cat="skill", max=2, desc="(길잡이) 덫 룬 터짐")
def _trap_blast(rng, i):
    # g1.3.234: 띠 잡음 「퍽」(합성) → 진짜 낮은 충격 녹음 + 흙 튐, 룬 음은 그대로
    from r_world import fs_one
    try:
        boom = fs_one("deep_boom", rng, 1.0, rng.uniform(1, 4))
    except (KeyError, IndexError, ValueError):
        boom = bp(noise(0.5, rng), 500, 5000) * env_exp(0.5, 0.1)
    return mix((dsp.thump(0.5, 150, 45, 0.12), 0, 1.0), (boom * 0.6, 0, 1.0), (kit.debris(rng, 0.5, 0.4) * 0.4, 0.02, 1.0),
               (kit.rune_chime(rng, [57, 64], 0.6, 0.8) * 0.3, 0, 1.0))


# ------------------------------------------------------------------ 길잡이 활 기술 여섯(g1.3.189 기술 → g1.3.193 소리)
# 활대·시위·깃 바람 + 빛 화살. 바람을 다루는 기술은 바람 소리를 앞에 둔다.


@snd("skill/hunter/sonagi_shot", n=6, cat="weapon", vol=-1, max=3, desc="질풍 연사: 반쯤 눕힌 활로 짧게 당겨 놓기를 쉬지 않고(가볍고 빠른 퉁 + 깃 바람)")
def _sonagi_shot(rng, i):
    return mix((_twang(rng, 0.7) * 0.8, 0, 1.0), (kit.whoosh(0.2, rng, 1800, 5200, 0.2, q=3) * 0.5, 0.01, 1.0),
               (resample_pitch(pick("creak", rng), 6)[: sec(0.08)] * 0.15, 0, 1.0))


@snd("skill/hunter/deot_plant", n=2, cat="skill", max=2, desc="바람 덫 놓기: 빛 화살이 땅에 탁 꽂히고 바람 고리가 감김(꽂힘 + 찰칵 + 낮은 바람)")
def _deot_plant(rng, i):
    stab = resample_pitch(pick("impactWood_light", rng), -2) * 0.8
    click = resample_pitch(pick("metalClick", rng), 3) * 0.35
    curl = kit.whoosh(0.6, rng, 400, 1400, 0.5, q=2) * 0.35
    return mix((kit.whoosh(0.18, rng, 2000, 5000, 0.6, q=3) * 0.4, 0, 1.0), (stab, 0.12, 1.0), (click, 0.16, 1.0), (curl, 0.18, 1.0))


@snd("skill/hunter/deot_snap", n=3, cat="skill_big", max=2, desc="바람 덫이 밟혀 터짐: 바람이 휘감아 오르며 묶음(소용돌이 쉭 + 조이는 삐걱 + 쿵)")
def _deot_snap(rng, i):
    d = 0.8
    swirl = bp(noise(d, rng, "pink"), 500, 4000) * env_points(d, [(0, 0), (0.08, 1), (d, 0)])
    swirl = swirl * (0.6 + 0.4 * osc(dsp.glide(8, 18, d, -1), d))
    tie = resample_pitch(pick("WOODFric_CreaksCreepy_", rng), 4)[: sec(0.4)]
    return mix((dsp.thump(0.35, 160, 60, 0.08) * 0.8, 0, 1.0), (swirl * 0.7, 0, 1.0), (dsp.fade(tie, 0.01, 0.15) * 0.5, 0.1, 1.0),
               (kit.rune_chime(rng, [74, 81], 0.8, 1.0, 0.05) * 0.2, 0.05, 1.0))


@snd("skill/hunter/dolgae_release", n=2, cat="skill_big", max=1, desc="회오리 화살: 몸을 비틀어 놓은 화살이 바람을 감고 천천히 돌며 뚫고 나감(퉁 + 맴도는 회오리 약 1초)")
def _dolgae(rng, i):
    d = 1.1
    t = dsp.t_axis(d)
    spin = bp(noise(d, rng, "pink"), 300, 3500) * (0.45 + 0.55 * np.abs(np.sin(np.pi * 6.0 * t))) * env_points(d, [(0, 0), (0.08, 1), (0.8, 0.8), (d, 0)])
    howl = osc(dsp.glide(420, 300, d, 1), d) * 0.04 * env_points(d, [(0, 0), (0.1, 1), (d, 0)])
    return mix((_twang(rng, 1.4), 0, 1.0), (spin * 0.8, 0.02, 1.0), (howl, 0.02, 1.0), (kit.whoosh(0.5, rng, 200, 1500, 0.3, weight=1.8) * 0.5, 0, 1.0))


@snd("skill/hunter/mulsujebi_shot", n=2, cat="skill", max=1, desc="도탄 사격: 몸을 낮추고 거의 눕혀 낮게 놓음(낮은 퉁 + 땅을 스치는 바람)")
def _mulsujebi_shot(rng, i):
    return mix((_twang(rng, 1.1), 0, 1.0), (kit.whoosh(0.35, rng, 900, 3200, 0.2, q=2.5) * 0.5, 0.01, 1.0),
               (resample_pitch(pick("FEETHmn_ShoeDirtLand", rng), -2) * 0.35, 0, 1.0))


@snd("skill/hunter/mulsujebi_skip", n=5, cat="impact", max=3, pitch=0.04, desc="도탄 사격: 화살이 적에게 맞고 다음 적으로 튕김(탁 튀는 소리 + 물수제비 같은 맑은 퐁 — 튈수록 높아짐)")
def _mulsujebi_skip(rng, i):
    tick = resample_pitch(pick("impactWood_light", rng), 4) * 0.6
    plip = osc(dsp.glide(900, 1500, 0.12, -1), 0.12) * env_exp(0.12, 0.04) * 0.25
    return mix((tick, 0, 1.0), (plip, 0.005, 1.0), (kit.whoosh(0.25, rng, 2000, 5000, 0.15, q=3) * 0.4, 0.01, 1.0))


@snd("skill/hunter/maenun_draw", n=2, cat="skill", max=1, desc="매의 눈: 활을 머리 위로 들었다 내리며 끝까지 당기고 숨을 멈춤(긴 삐걱 + 빛이 모이는 높은 울림 1초)")
def _maenun_draw(rng, i):
    d = 1.0
    cr = resample_pitch(pick("WOODFric_CreaksCreepy_", rng), 1)
    cr = dsp.fade(cr[: sec(d)], 0.05, 0.1) * 0.55
    gather = kit.glass_hum(d, rng, dsp.mtof(81), 0.6) * env_points(d, [(0, 0), (d, 0.3)])
    tense = osc(dsp.glide(260, 640, d, -2), d) * env_points(d, [(0, 0), (d, 0.12)])
    return mix((pick("CLOTHMvmt_", rng) * 0.4, 0, 1.0), (cr, 0.1, 1.0), (gather, 0, 1.0), (tense, 0, 1.0))


@snd("skill/hunter/maenun_loose", n=2, cat="skill_big", vol=4, max=1, desc="매의 눈 놓음: 큰 빛 화살이 공기를 찢고 26m를 꿰뚫음(큰 퉁 + 음속 딱 + 매 울음 같은 높은 찢김)")
def _maenun_loose(rng, i):
    tear = kit.whoosh(0.9, rng, 600, 8000, 0.08, q=1.4)
    crack = hp(noise(0.03, rng), 2500) * env_exp(0.03, 0.004) * 1.8
    cry = osc(dsp.glide(2600, 1700, 0.45, 2), 0.45) * env_points(0.45, [(0, 0), (0.04, 1), (0.45, 0)]) * 0.12
    return mix((_twang(rng, 2.4), 0, 1.4), (crack, 0.015, 1.0), (tear, 0.01, 1.0), (cry, 0.03, 1.0), (dsp.thump(0.4, 110, 40, 0.1), 0, 0.8))


@snd("skill/hunter/jachwi_launch", n=3, cat="skill", max=2, desc="바람의 추적: 하늘로 비스듬히 쏘아 올림(퉁 + 솟구치는 깃 바람)")
def _jachwi_launch(rng, i):
    return mix((_twang(rng, 1.0), 0, 1.0), (kit.whoosh(0.7, rng, 900, 5200, 0.6, q=2.5) * 0.6, 0.01, 1.0))


@snd("skill/hunter/jachwi_dive", n=3, cat="skill", max=3, desc="바람의 추적: 휘어 돌아온 화살이 표식 적에게 내리꽂힘(내려오는 휘파람 + 박힘)")
def _jachwi_dive(rng, i):
    d = 0.35
    whistle = osc(dsp.glide(2400, 1100, d, 1), d) * env_points(d, [(0, 0), (0.2, 1), (d, 0.3)]) * 0.08
    air = kit.whoosh(d, rng, 3000, 1200, 0.8, q=3) * 0.5
    return mix((whistle, 0, 1.0), (air, 0, 1.0), (resample_pitch(pick("impactWood_light", rng), -1) * 0.6, d - 0.02, 1.0),
               (kit.rune_chime(rng, [76], 0.5, 1.0, 0.0) * 0.15, d, 1.0))


# ================================================================== 점등사(등불·문자)

def _scribe(rng, dur: float = 0.5) -> np.ndarray:
    """철필로 돌에 글자를 새기는 긁힘(짧은 획 여럿)."""
    y = np.zeros(sec(dur), dtype=np.float32)
    t = 0.0
    while t < dur - 0.08:
        L = rng.uniform(0.04, 0.12)
        sc = kit.stone_scrape(rng, L, rng.uniform(4, 9)) * rng.uniform(0.3, 0.6)
        s = sec(t)
        y[s:s + len(sc)] += sc[: len(y) - s]
        t += L + rng.uniform(0.0, 0.05)
    return hp(y, 400)


@snd("skill/mage/q_frost_write", n=3, cat="skill", max=1, desc="Q 서리 문자 새김: 철필 긁힘 + 차가운 유리 음 + 서리 내려앉음")
def _mq(rng, i):
    d = 0.8
    frost = hp(noise(d, rng), 4000) * env_points(d, [(0, 0), (0.3, 0.3), (d, 0)]) * 0.3
    return mix((_scribe(rng, 0.45), 0, 1.0), (kit.rune_chime(rng, [74, 77], 1.0, 1.1, 0.1) * 0.35, 0.3, 1.0), (frost, 0.1, 1.0))


def _ice_crack(rng, dur: float = 0.7, size: float = 1.0) -> np.ndarray:
    """얼음이 갈라지고 굳는 소리: 높은 딱딱 + 유리 튕김."""
    y = np.zeros(sec(dur), dtype=np.float32)
    for _ in range(int(8 * size)):
        c = resample_pitch(pick("impactGlass_", rng), rng.uniform(3, 10)) * rng.uniform(0.1, 0.45)
        s = sec(rng.uniform(0, dur * 0.5) ** 1.5)
        e = min(len(y), s + len(c))
        y[s:e] += c[: e - s]
    snap = hp(noise(dur, rng), 3000) * env_exp(dur, 0.05) * 0.5
    return y + snap


@snd("skill/mage/q_frost_burst", n=4, cat="skill_big", max=2, desc="Q 서리 문자 터짐: 얼음이 사방으로 갈라져 묶음")
def _mq_burst(rng, i):
    return mix((dsp.thump(0.5, 160, 50, 0.1), 0, 0.8), (_ice_crack(rng, 1.0, 1.4), 0, 1.0),
               (kit.whoosh(0.5, rng, 2500, 800, 0.1, q=1.5) * 0.6, 0, 1.0), (kit.shard_tinkle(rng, 1.0, 8) * 0.4, 0.05, 1.0))


@snd("skill/mage/w_ember_write", n=3, cat="skill", max=1, desc="W 잿불 문자 새김: 철필 긁힘 + 숯이 달아오름")
def _mw(rng, i):
    return mix((_scribe(rng, 0.45), 0, 1.0), (kit.fire_whoosh(rng, 0.7, 0.3) * 0.6, 0.15, 1.0))


@snd("skill/mage/w_ember_burn_loop", n=1, cat="emit", vol=-6, max=2, loop=True, dist=18, desc="W 잿불 문자 위가 타오르는 동안(반복)")
def _mw_loop(rng, i):
    return fire_real(5.0, rng, 1.0)


@snd("skill/mage/w_ember_burst", n=4, cat="skill_big", max=2, desc="W 잿불 문자 덮쳐 크게 터짐(밀쳐냄)")
def _mw_burst(rng, i):
    return mix((dsp.thump(0.7, 120, 35, 0.2), 0, 1.0), (kit.ember_burst(rng, 1.0), 0, 1.0), (kit.fire_whoosh(rng, 1.0, 0.04) * 0.7, 0, 1.0))


@snd("skill/mage/e_lamp_place", n=3, cat="skill", max=1, desc="E 등불 결계: 학원식 룬 등불을 땅에 세움(쇠 받침 쿵 + 심지 켜짐 + 유리 웅)")
def _me(rng, i):
    base = mix((resample_pitch(pick("METLImpt_MetalObjDrop", rng), -4), 0, 1.0), (dsp.thump(0.3, 130, 60, 0.07), 0, 0.6))
    return mix((base, 0, 1.0), (kit.fire_whoosh(rng, 0.8, 0.12) * 0.6, 0.15, 1.0),
               (kit.glass_hum(1.2, rng, dsp.mtof(62), 0.6) * env_points(1.2, [(0, 0), (0.3, 0.6), (1.2, 0.3)]), 0.2, 1.0))


@snd("skill/mage/e_lamp_loop", n=1, cat="emit", vol=-10, max=2, loop=True, dist=20, desc="E 등불 결계가 켜진 동안(유리 웅웅 + 작은 불꽃 — 반복)")
def _me_loop(rng, i):
    d = 6.0
    return kit.glass_hum(d, rng, dsp.mtof(62), 0.45) * 0.4 + fire_real(d, rng, 0.3) * 0.6


@snd("skill/mage/e_lamp_end", n=1, cat="skill", vol=-4, max=1, desc="E 등불 결계 꺼짐(심지 쉭 + 유리 음 내려감)")
def _me_end(rng, i):
    hiss = bp(noise(0.6, rng), 1500, 6000) * env_points(0.6, [(0, 0), (0.05, 1), (0.6, 0)]) * 0.4
    return mix((hiss, 0, 1.0), (kit.rune_chime(rng, [69, 62], 1.0, 0.6, 0.12) * 0.35, 0, 1.0))


@snd("skill/mage/r_chant", n=2, cat="skill_big", max=1, desc="R 서리 낭독: 지팡이 땅 짚음 + 문자를 읊는 낮은 숨소리 화음 + 서리 파동")
def _mr(rng, i):
    tap = mix((resample_pitch(pick("impactWood_heavy", rng), -3), 0, 1.0), (dsp.thump(0.4, 120, 45, 0.1), 0, 0.7))
    d = 1.5
    # 읊조림: 남자 숨소리를 낮추고 늘려 겹친 '말 아닌 낭독' + 띠 거르개 모음
    who = kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.25, 1.2)
    chant = dsp.stretch(dsp.pshift(who, -5), 1.6)
    chant = dsp.peak_eq(dsp.peak_eq(chant, 500, 8, 3), 1200, 6, 3) * 0.5
    wave = kit.whoosh(0.9, rng, 3000, 600, 0.15, q=1.2) * 0.7
    return mix((tap, 0, 1.0), (chant, 0.05, 1.0), (kit.rune_chime(rng, [62, 65, 69], d, 0.8, 0.1) * 0.4, 0.1, 1.0),
               (wave, 0.4, 1.0), (_ice_crack(rng, 1.0, 1.0) * 0.7, 0.45, 1.0))


@snd("skill/mage/ult_summon", n=2, cat="skill_big", max=1, desc="F 대일몰 부름: 하늘에서 잿불 덩이가 내려옴(낮게 차오르는 불 소리 + 떨어지는 바람)")
def _mu_sum(rng, i):
    d = 1.6
    roar = fire_real(d, rng, 2.0) * env_points(d, [(0, 0), (d, 1)])
    fall = kit.whoosh(d, rng, 2500, 200, 0.9, weight=2.5) * 0.8
    sub = osc(dsp.glide(60, 35, d, -1.5), d) * env_points(d, [(0, 0), (d, 0.6)])
    return mix((roar, 0, 1.0), (fall, 0, 1.0), (sub, 0, 1.0))


@snd("skill/mage/ult_impact", n=2, cat="skill_big", vol=5, max=1, desc="F 대일몰 떨어짐: 7m 큰 폭발(쿵 + 불 폭풍 + 흙비)")
def _mu_imp(rng, i):
    d = 2.5
    blast = bp(noise(d, rng, "pink"), 120, 5000) * env_exp(d, 0.35)
    return mix((dsp.thump(d, 60, 20, 0.7) * 1.3, 0, 1.0), (blast, 0, 0.9), (kit.ember_burst(rng, 1.4), 0, 1.0),
               (kit.fire_whoosh(rng, 1.5, 0.02), 0, 0.8), (kit.debris(rng, 2.2, 1.5) * 0.6, 0.15, 1.0))


@snd("skill/mage/ult_burn_loop", n=1, cat="emit", vol=-4, max=1, loop=True, dist=26, desc="F 대일몰 자리가 3초 불타는 동안(반복)")
def _mu_loop(rng, i):
    return fire_real(5.0, rng, 2.2)


@snd("skill/mage/ward_absorb", n=5, cat="impact", vol=-2, max=3, pos=False, desc="등불막이 맞음을 받아냄(유리막 웅 하고 튕김)")
def _ward_abs(rng, i):
    return mix((resample_pitch(pick("impactGlass_medium", rng), -5) * 0.5, 0, 1.0),
               (kit.glass_hum(0.5, rng, dsp.mtof(69), 9) * env_exp(0.5, 0.15) * 0.5, 0, 1.0))


@snd("skill/mage/ward_break", n=2, cat="skill_big", max=1, pos=False, desc="등불막 깨짐(유리 와장창 + 불빛 꺼짐)")
def _ward_break(rng, i):
    return mix((pick("GLASBrk_WindowPaneSmallBreak", rng) * 0.8, 0, 1.0), (kit.shard_tinkle(rng, 1.0, 10) * 0.6, 0, 1.0),
               (kit.rune_chime(rng, [65, 58], 0.8, 0.6, 0.1) * 0.3, 0.05, 1.0))


@snd("skill/mage/ward_full", n=1, cat="rune", vol=-8, max=1, pos=False, desc="등불막 다시 가득")
def _ward_full(rng, i):
    return kit.rune_chime(rng, [62, 69, 74], 1.0, 0.8, 0.05) * 0.4


@snd("auto/mage/book_bolt", n=4, cat="skill", vol=-5, max=3, desc="(점등사) 파동 룬: 어깨 위 책이 넘겨지며 룬 탄 둘")
def _book(rng, i):
    page = pick("bookFlip", rng) * 0.6
    return mix((page, 0, 1.0), (kit.rune_chime(rng, None, 0.4, 0.9) * 0.3, 0.05, 1.0), (kit.whoosh(0.3, rng, 800, 3000, 0.3, q=2.5) * 0.4, 0.06, 1.0))


@snd("auto/mage/spark_jump", n=4, cat="skill", vol=-4, max=2, desc="(점등사) 파열 룬: 불씨가 튀어 옆 적에게 옮겨 붙음")
def _spark(rng, i):
    return mix((kit.ember_burst(rng, 0.5), 0, 1.0), (kit.whoosh(0.3, rng, 1000, 3500, 0.5, q=3) * 0.4, 0.02, 1.0))


@snd("auto/mage/orbit_loop", n=1, cat="skill", vol=-14, max=1, loop=True, desc="(점등사) 궤도 룬: 작은 등불 둘이 몸 둘레를 도는 동안")
def _orbit(rng, i):
    d = 6.0
    t = dsp.t_axis(d)
    am = 0.6 + 0.4 * np.cos(2 * np.pi * 1.3 * t) ** 6
    return fire_real(d, rng, 0.25) * am + kit.glass_hum(d, rng, dsp.mtof(74), 1.3) * 0.08


@snd("auto/mage/frost_glyph", n=2, cat="rune", vol=-6, max=2, desc="(점등사) 덫 룬: 점멸 자리에 작은 서리 문자")
def _fglyph(rng, i):
    return mix((_scribe(rng, 0.25) * 0.6, 0, 1.0), (kit.rune_chime(rng, [77], 0.6, 1.1) * 0.3, 0.1, 1.0))


@snd("skill/zone_slow_loop", n=1, cat="emit", vol=-16, max=2, loop=True, dist=18, desc="느려지는 자리(서리·빛 장판) 위의 낮은 쉬익(반복)")
def _zone_loop(rng, i):
    d = 5.0
    return bp(noise(d, rng, "pink"), 3000, 9000) * (0.5 + 0.5 * dsp.lfo_noise(d, 1.5, rng)) * 0.3 + kit.glass_hum(d, rng, dsp.mtof(81), 0.3) * 0.03


# ================================================================== 공통: 스킬 막힘·준비

@snd("skill/no_rune", n=2, cat="ui", bus="UI", vol=-6, pos=False, desc="룬빛 모자람: 꺼진 심지 픽")
def _no_rune(rng, i):
    return mix((bp(noise(0.25, rng), 400, 2000) * env_exp(0.25, 0.05) * 0.5, 0, 1.0), (resample_pitch(pick("metalClick", rng), -6) * 0.4, 0, 1.0))


@snd("skill/cooldown_ready", n=1, cat="ui", bus="UI", vol=-14, pos=False, desc="큰 기술(F) 다시 쓸 수 있음: 작은 불씨 화음")
def _cd_ready(rng, i):
    return kit.rune_chime(rng, [74, 81], 0.8, 0.9, 0.04) * 0.4
