"""보스 일곱의 「그 싸움에만 있는 규칙」 소리 (g1.3.314, 몬스터·보스 스레드 요청 — 시트 05 보스_게임판·보스_고유규칙, BossRules).

이 소리들은 꾸밈이 아니라 규칙을 알려 준다. 화면을 안 봐도 귀로 다음 할 일을 알 수 있어야 한다.
- 문지기의 세 번 두드리기: 두드릴 때마다 고리가 한 겹 바깥으로 번진다 → 「쿵 · 쿵 · 쿵」 세 번이 판정과 같은 박자(1.1 · 2.0 · 2.9초),
  갈수록 낮고 크게, 땅 울림이 바깥으로 길게 남는다.
- 드랄의 교대 나팔: 종이 아니라 일터의 긴 나팔(배·공장 뱃고동 녹음을 낮게). 울리기 3초 전 먼 데서 짧게 한 번(「곧 교대」),
  울릴 때 두 번 길게. 그 순간 계단 앞 룬에 서 있으면 문짝을 내린다.
- 균열의 어미의 사람 목소리 흉내: 바닥 밑에서 들리는 사람 목소리(진짜 사람 녹음, 말은 알아듣지 못할 만큼 흙에 묻힘).
  목소리가 난 쪽이 아니라 「나지 않은 쪽」에서 솟으므로, 어느 쪽에서 났는지가 또렷해야 한다(가운데 소리를 지킴).
- 결정 포식자가 기둥을 뜯어 먹음: 이빨이 결정을 깨물어 부수고 씹는다(얼음·유리 깨지는 녹음 + 씹는 녹음을 낮게). 껍질이 한 겹 붙는 소리,
  돌진이 기둥에 부딪혀 기둥이 부서지고 껍질이 떨어지는 소리.
- 오르엔이 등을 끔: 불꽃을 덮어 끄는 숨 + 쇠 덮개 딸깍, 등 웅웅임이 뚝 그친다. 다시 켜질 때는 반대로 불이 붙어 오른다.
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, pick, resample_pitch, sec
from r_reach import doppler, earth_burst, fs


def _fs_or(group: str, rng, maxlen: float, semis: float, alt) -> np.ndarray:
    x = fs(group, rng, maxlen, semis)
    return x if np.abs(x).max() > 1e-4 else alt()


def _rumble(rng, dur: float, size: float = 1.0) -> np.ndarray:
    """바닥을 타고 바깥으로 번지는 낮은 울림(진짜 흙·돌 녹음을 낮게 늘임)."""
    x = fs("earth", rng, dur * 0.6, -6)
    x = dsp.stretch(x, 1.6) if len(x) > sec(0.2) else noise(dur, rng, "brown") * 0.3
    x = lp(dsp.pad(x, sec(dur))[: sec(dur)], 700 / size)
    return x * env_points(dur, [(0, 0.0), (0.05, 1.0), (dur * 0.4, 0.55), (dur, 0.0)])


def _verb(x: np.ndarray, kind: str, wet: float) -> np.ndarray:
    """dsp.reverb는 앞의 조용한 데를 깎는다 → 박자에 맞춘 소리는 깎인 만큼 앞을 다시 채움."""
    y = dsp.reverb(x, kind, wet)
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    b = np.abs(y).max()
    idx = np.nonzero(a > 10 ** (-70 / 20) * b)[0]
    lead = max(0, int(idx[0]) - sec(0.002)) if len(idx) else 0
    return np.concatenate([np.zeros((lead, 2), np.float32), y]) if lead else y


# ================================================================== 문지기: 세 번 두드리기 (gk_knock)

def _knock(rng, k: int) -> np.ndarray:
    """묘문 돌판을 주먹(쇠고랑 감은 팔)으로 두드림: 진짜 문 두드리는 녹음을 크게 낮춤 + 돌 쿵 + 쇠고랑 덜컥."""
    semis = -8 - 2 * k + rng.uniform(-0.5, 0.5)
    real = _fs_or("knock_door", rng, 0.35, semis, lambda: kit.impact(rng, "stone", 1.2))
    real = dsp.fade(real[: sec(0.35)], 0.001, 0.08)
    body = dsp.thump(0.7 + 0.15 * k, 95 - 10 * k, 32, 0.16 + 0.04 * k)
    stone = kit.impact(rng, "stone", 1.0 + 0.3 * k)
    chain = lp(kit.chain_rattle(rng, 0.45), 3500) * 0.35
    hit = mix((real, 0, 1.0), (body, 0, 0.9 + 0.1 * k), (stone, 0.0, 0.55), (chain, 0.02, 1.0))
    ring = _rumble(rng, 0.9 + 0.25 * k, 1.0 + 0.3 * k)
    return mix((hit, 0, 1.0), (ring, 0.04, 0.6 + 0.15 * k))


@snd("boss/move_gk_knock", n=3, cat="boss", vol=2, max=1, dist=60,
     tags=["timed"],
     desc="문지기 「세 번 두드리기」: 판정 박자(1.1·2.0·2.9초)에 묘문을 쿵·쿵·쿵, 갈수록 낮고 크게 + 땅 울림이 바깥으로 번짐")
def _gk_knock(rng, i):
    lift = kit.rec_swoosh(rng, -6, 1.3) * 0.35
    out = [(lp(kit.chain_rattle(rng, 0.6), 3000) * 0.3, 0.15, 1.0), (lift, 0.7, 1.0)]
    for k, t in enumerate((1.1, 2.0, 2.9)):
        out.append((_knock(rng, k), t - 0.01, 0.75 + 0.15 * k))
        if k < 2:
            out.append((kit.rec_swoosh(rng, -7, 1.2) * 0.25, t + 0.45, 1.0))
    return _verb(mix(*out), "crypt", 0.22)


# ================================================================== 드랄: 교대 나팔 (relay_lit · relay_bell)

def _horn(rng, dur: float, semis: float) -> np.ndarray:
    """긴 일터 나팔: 뱃고동·안개 나팔 녹음의 가운데(떨리는 몸통)를 골라 늘이고, 앞뒤를 부드럽게."""
    try:
        x = kit.seg("FSship_horn_", rng, -28, 0.6, 9.0)
    except (KeyError, IndexError, ValueError):
        x = np.zeros(0, np.float32)
    if len(x) < sec(0.6):
        f = dsp.mtof(43 + semis)
        x = sum(dsp.osc(f * h, dur, "saw") * (0.5 / h) for h in (1, 2, 3)) * env_points(dur, [(0, 0), (0.15, 1), (dur - 0.3, 0.9), (dur, 0)])
        return lp(x, 1200)
    x = resample_pitch(x, semis)
    if len(x) < sec(dur):
        x = dsp.stretch(x, dur / (len(x) / dsp.SR) * 1.05)
    s = rng.uniform(0, max(0.0, len(x) / dsp.SR - dur))
    x = kit.cut(x, s, s + dur)
    x = lp(hp(x, 60), 2400)
    return dsp.pad(x, sec(dur))[: sec(dur)] * env_points(dur, [(0, 0), (0.18, 1.0), (dur - 0.45, 0.85), (dur, 0)])


@snd("boss/rule_relay_lit", n=3, cat="tell", vol=-3, max=1, dist=80,
     desc="드랄 「교대 나팔」 3초 전: 저 위 계단 쪽에서 짧게 한 번 — 「곧 교대」(계단 앞 룬이 켜짐과 함께)")
def _relay_lit(rng, i):
    h = _horn(rng, 1.3, rng.uniform(-5, -3))
    return dsp.reverb(lp(h, 1500) * 0.8, "hall", 0.45, 0.04)


@snd("boss/rule_relay_bell", n=3, cat="boss", vol=1, max=1, dist=90, pos=False,
     desc="드랄 「교대 나팔」: 일터의 긴 나팔 두 번(종소리 아님) — 이때 계단 앞 룬에 서 있으면 문짝을 내린다")
def _relay_bell(rng, i):
    s = rng.uniform(-6, -4)
    a = _horn(rng, 1.6, s)
    b = _horn(rng, 2.4, s - 0.3)
    x = mix((a, 0, 1.0), (b, 1.9, 1.0))
    return dsp.reverb(x, "hall", 0.4, 0.03)


@snd("boss/rule_relay_took", n=2, cat="impact", vol=0, max=1, dist=40,
     desc="교대를 받음: 드랄이 문짝을 바닥에 내려놓음 — 무거운 쇠 문짝이 돌에 닿는 쿵 + 쇠고리 덜컥")
def _relay_took(rng, i):
    return mix((dsp.thump(0.8, 90, 30, 0.2), 0, 1.0), (kit.impact(rng, "metal", 1.4), 0.0, 0.7),
               (lp(kit.chain_rattle(rng, 0.7), 3000) * 0.5, 0.06, 1.0), (_rumble(rng, 0.8), 0.03, 0.5))


# ================================================================== 균열의 어미: 아는 목소리 (rift_voice · rm_call)

def _voice(rng, i: int) -> np.ndarray:
    """바닥 밑에서 들리는 사람 목소리: 진짜 사람 녹음(외침·신음·흥얼거림)을 흙에 묻은 듯 거르고, 끝을 조금 어긋나게 늘어뜨림."""
    kind = i % 4
    if kind == 0:
        x = _fs_or("voice_call", rng, 2.0, rng.uniform(-1.5, 0.5), lambda: kit.seg("VOXFem_Female01Hurt", rng, -32, 0.12, 1.5))
    elif kind == 1:
        x = kit.seg("VOXFem_Female0%dHurt" % (1 + rng.integers(2)), rng, -32, 0.12, 1.5)
    elif kind == 2:
        x = _fs_or("voice_hum", rng, 1.6, rng.uniform(-1, 1), lambda: kit.seg("VOXFem_Female01Hurt", rng, -32, 0.12, 1.5))
    else:
        x = kit.seg("VOXMale_Male0%dHurt" % (1 + rng.integers(2)), rng, -32, 0.12, 1.5)
    x = dsp.fade(x, 0.01, 0.12)
    # 끝 0.4초를 아주 조금 늘이며 낮춤(사람 같은데 어딘가 틀림)
    n = len(x)
    tail = sec(min(0.4, n / dsp.SR * 0.4))
    if tail > sec(0.1):
        x = np.concatenate([x[: n - tail], doppler(x[n - tail:], 0, -2.5)])
    # 흙에 묻힘: 높은 데를 깎되 말 몸통(300~1600Hz)은 지켜 방향이 또렷하게
    x = lp(hp(x, 180), 2200) + bp(x, 400, 1400) * 0.35
    pre = lp(x[::-1][: sec(0.35)], 1500) * env_points(0.35, [(0, 0), (0.3, 0.25), (0.35, 0)])[: len(x[::-1][: sec(0.35)])]
    out = mix((pre, 0, 0.6), (x, 0.3, 1.0))
    return dsp.reverb(out, "rift", 0.25, 0.02)


@snd("boss/rule_rift_voice", n=8, cat="voice", bus="Voice", vol=2, max=3, dist=26,
     desc="균열의 어미 「아는 목소리」: 바닥 밑 한쪽에서 사람 목소리(진짜 사람 녹음, 흙에 묻힘). 어미는 이 소리가 나지 않은 쪽에서 솟는다")
def _rift_voice(rng, i):
    return _voice(rng, i)


@snd("boss/move_rm_call", n=3, cat="boss", vol=0, max=1, dist=50,
     tags=["timed"],
     desc="균열의 어미가 바닥 밑으로 꺼짐: 여섯 다리가 흙을 긁고 몸이 빨려 들어가는 소리, 뒤는 조용(목소리를 들으라고)")
def _rm_call(rng, i):
    dig = mix(*[(lp(fs("earth", rng, 0.4, rng.uniform(-4, 0)), 3500) * 0.6, 0.12 * k + rng.uniform(0, 0.05), 1.0) for k in range(6)])
    sink = doppler(lp(fs("sand", rng, 1.2, -3), 2000), 0, -5)
    breath = kit.creature_vox(rng, "FSbreath_beast_", -5) * 0.4 if dsp.names("FSbreath_beast_") else np.zeros(1, np.float32)
    gulp = dsp.thump(0.6, 70, 28, 0.22)
    x = mix((dig, 0.05, 1.0), (sink * 0.8, 0.5, 1.0), (lp(breath, 1500), 0.2, 1.0), (gulp, 1.05, 0.8), (_rumble(rng, 1.4, 1.3), 1.0, 0.45))
    return dsp.fade(x, 0.002, 0.4)


@snd("boss/move_rm_call2", n=2, cat="boss", vol=0, max=1, dist=50,
     tags=["timed"],
     desc="균열의 어미 「두 목소리」: 꺼지는 소리는 같고, 흙 속에서 한 번 더 크게 꿈틀")
def _rm_call2(rng, i):
    return mix((_rm_call(rng, i), 0, 1.0), (_rumble(rng, 1.0, 1.6), 1.4, 0.4))


# ================================================================== 결정 포식자: 기둥 씹어 먹기 (cp_eat · vein_down · boss_shell)

def _crunch(rng, size: float = 1.0) -> np.ndarray:
    ice = _fs_or("ice_crunch", rng, 0.9, rng.uniform(-7, -4) - 2 * size, lambda: kit.impact(rng, "crystal", 1.2))
    glass = pick("impactGlass_heavy", rng) if dsp.names("impactGlass_heavy") else kit.impact(rng, "crystal", 1.0)
    glass = resample_pitch(glass, -5)
    return mix((ice, 0, 1.0), (glass, 0.0, 0.5), (dsp.thump(0.35, 120, 45, 0.08), 0, 0.6 * size),
               (kit.shard_tinkle(rng, 0.7, 5) * 0.25, 0.05, 1.0))


def _chew(rng, dur: float) -> np.ndarray:
    x = _fs_or("chew", rng, dur, rng.uniform(-10, -8), lambda: noise(dur, rng, "pink") * 0.1)
    x = lp(dsp.pad(x, sec(dur))[: sec(dur)], 2500)
    grains = mix(*[(_fs_or("ice_crunch", rng, 0.25, rng.uniform(-9, -5), lambda: np.zeros(1, np.float32)) * 0.35,
                    rng.uniform(0, dur - 0.2), 1.0) for _ in range(5)])
    return mix((x, 0, 1.0), (grains, 0, 1.0))


@snd("boss/move_cp_eat", n=3, cat="boss", vol=1, max=1, dist=55,
     tags=["timed"],
     desc="결정 포식자 「결정 씹어 먹기」: 기둥 앞에서 킁킁·턱 벌림 → 2.3초에 이빨이 결정을 깨물어 부숨 → 우적우적 씹음(껍질이 한 겹 붙음)")
def _cp_eat(rng, i):
    sniff = kit.creature_vox(rng, "FSbreath_beast_", -6) if dsp.names("FSbreath_beast_") else noise(0.6, rng, "pink") * 0.1
    growl = kit.creature_vox(rng, "FSgrowl_big_", -7) if dsp.names("FSgrowl_big_") else noise(0.6, rng, "brown") * 0.2
    sniff = dsp.fade(lp(sniff, 2500)[: sec(0.9)], 0.02, 0.3)
    growl = dsp.fade(lp(growl, 1800)[: sec(0.7)], 0.05, 0.25)
    x = mix((sniff, 0.3, 0.22), (growl, 1.5, 0.25), (_crunch(rng, 1.2), 2.28, 1.3), (_chew(rng, 0.75), 2.5, 0.5))
    return dsp.fade(x, 0.002, 0.15)


@snd("boss/rule_vein_eat", n=3, cat="impact", vol=-1, max=2, dist=40,
     desc="뜯어 먹힌 결정 기둥이 무너져 내림: 밑동이 갈라지는 소리 + 조각이 흘러내림(먹힌 자리)")
def _vein_eat(rng, i):
    return mix((_crunch(rng, 0.8), 0, 0.6), (lp(kit.debris(rng, 0.9, 0.6), 5000) * 0.5, 0.05, 1.0),
               (kit.shard_tinkle(rng, 0.9, 7) * 0.4, 0.1, 1.0))


@snd("boss/rule_vein_crash", n=3, cat="boss", vol=2, max=1, dist=60,
     desc="돌진이 결정 기둥에 부딪힘: 기둥이 통째로 부서지는 큰 깨짐 + 둔한 몸 쿵 + 조각 비(그 뒤 포식자가 휘청임)")
def _vein_crash(rng, i):
    body = mix((dsp.thump(0.9, 85, 28, 0.25), 0, 1.0), (kit.impact(rng, "stone", 1.6), 0, 0.6))
    return mix((body, 0, 1.0), (_crunch(rng, 1.6), 0.0, 1.0), (_crunch(rng, 1.0), 0.12, 0.6),
               (kit.shard_tinkle(rng, 1.5, 12) * 0.5, 0.15, 1.0), (lp(kit.debris(rng, 1.4, 1.2), 5000) * 0.6, 0.08, 1.0))


@snd("boss/rule_shell_up", n=3, cat="enemy_act", vol=-2, max=1, dist=35,
     desc="결정 껍질이 한 겹 붙음: 몸 위로 결정이 돋으며 삐걱·사각 굳는 소리(덜 아프게 된다는 신호)")
def _shell_up(rng, i):
    grow = doppler(_fs_or("ice_crunch", rng, 0.7, -3, lambda: kit.shard_tinkle(rng, 0.6, 5)), -3, 2)
    return mix((lp(grow, 6000) * 0.7, 0, 1.0), (kit.shard_tinkle(rng, 0.6, 6) * 0.45, 0.15, 1.0),
               (bp(noise(0.5, rng, "pink"), 2000, 7000) * env_points(0.5, [(0, 0), (0.3, 0.2), (0.5, 0)]), 0.05, 1.0))


@snd("boss/rule_shell_off", n=3, cat="impact", vol=1, max=1, dist=45,
     desc="껍질이 벗겨져 떨어짐: 결정판이 쩍 갈라져 바닥에 와르르(이제 잘 들어간다는 신호)")
def _shell_off(rng, i):
    return mix((_crunch(rng, 1.0), 0, 0.8), (lp(kit.debris(rng, 1.0, 0.8), 6000) * 0.7, 0.08, 1.0),
               (kit.shard_tinkle(rng, 1.1, 10) * 0.55, 0.12, 1.0))


# ================================================================== 오르엔: 등 끄기 (lk_snuff · lamp_set · lamp_warm)

def _flame_out(rng) -> np.ndarray:
    blow = _fs_or("candle_out", rng, 0.8, rng.uniform(-6, -4), lambda: bp(noise(0.5, rng, "pink"), 300, 2500) * 0.3)
    gutter = kit.fire_whoosh(rng, 0.5, 0.05)[::-1] * env_points(0.5, [(0, 0.2), (0.35, 0.6), (0.5, 0)])[: sec(0.5)]
    cap = kit.impact(rng, "metal", 0.6) * 0.5
    return mix((lp(gutter, 4000), 0, 0.7), (blow, 0.25, 1.0), (cap, 0.42, 1.0), (dsp.thump(0.3, 140, 60, 0.06), 0.42, 0.4))


@snd("boss/rule_lamp_snuff", n=4, cat="interact", vol=2, max=2, dist=45,
     desc="오르엔이 뜰의 등을 끔: 불꽃이 덮개 밑에서 숨 막혀 꺼짐 + 쇠 덮개 딸깍 + 연기 새는 소리(그 빛이 등 틀에 쌓인다)")
def _lamp_snuff(rng, i):
    smoke = bp(noise(1.0, rng, "pink"), 800, 5000) * env_points(1.0, [(0, 0), (0.1, 0.12), (1.0, 0)])
    return mix((_flame_out(rng), 0, 1.0), (smoke, 0.5, 1.0))


@snd("boss/rule_lamp_relight", n=3, cat="interact", vol=0, max=2, dist=40,
     desc="꺼진 등이 다시 켜짐: 심지에 불이 옮아 붙어 솟음 — 그러면 오르엔이 순번을 바로잡으러 그 등부터 다시 끄러 온다")
def _lamp_relight(rng, i):
    return mix((kit.fire_whoosh(rng, 0.8, 0.1), 0, 1.0), (kit.ember_burst(rng, 0.6) * 0.5, 0.05, 1.0),
               (kit.impact(rng, "metal", 0.4) * 0.3, 0.0, 1.0))


@snd("boss/rule_lamp_warm", n=3, cat="interact", vol=-6, max=1, dist=20,
     desc="꺼진 등 곁에 섬: 심지가 데워지며 불씨가 살아나는 작은 소리(1초 서 있으면 다시 켜짐)")
def _lamp_warm(rng, i):
    x = kit.ember_burst(rng, 1.0)
    rise = bp(noise(1.0, rng, "pink"), 400, 3000) * env_points(1.0, [(0, 0), (0.95, 0.25), (1.0, 0)])
    return mix((x * 0.6, 0, 1.0), (rise, 0, 1.0))


@snd("boss/move_lk_snuff", n=3, cat="boss", vol=0, max=1, dist=50,
     tags=["timed"],
     desc="오르엔 「등 끄기」: 등 틀을 들어 덮개를 내리고(1.5초에 등이 꺼짐) 거둔 빛이 등 틀로 빨려 듦 → 2.4초에 틀째로 쿵(곁에 서 있으면 맞음)")
def _lk_snuff(rng, i):
    creak = _fs_or("lantern_creak", rng, 0.8, -4, lambda: kit.stone_scrape(rng, 0.6, -2) * 0.5)
    chain = lp(kit.chain_rattle(rng, 0.7), 3500) * 0.35
    draw = doppler(kit.fire_whoosh(rng, 0.7, 0.6)[::-1], -2, 3)
    slam = mix((dsp.thump(0.7, 100, 32, 0.18), 0, 1.0), (kit.impact(rng, "metal", 1.3), 0, 0.7), (kit.ember_burst(rng, 0.5), 0.02, 0.5))
    x = mix((creak * 0.6, 0.2, 1.0), (chain, 0.6, 1.0), (draw, 1.55, 0.8), (kit.rec_swoosh(rng, -6, 1.2) * 0.4, 2.0, 1.0),
            (slam, 2.38, 1.0), (_rumble(rng, 0.8), 2.42, 0.5))
    return dsp.fade(x, 0.002, 0.2)
