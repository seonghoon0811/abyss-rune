"""하늘·땅속·늦게 터짐·밀려오는 벽(적 장판 스레드 g1.3.225 ReachFx) · 숨등 빛 담기(숨등 스레드) ·
대심연 「모래의 왕국」(PR 22) · 몸 재질별 적 발소리 (g1.3.234).

원칙
- 하늘에서 떨어지는 공격: 「쏘아 올림 → (조용) → 떨어지는 바람 → 땅에 박힘」. 떨어지는 바람은 내려앉기 약 0.5초 전에
  시작해 점점 커지고 낮아진다(도플러). 귀로도 「곧 여기 떨어진다」를 알 수 있어야 한다.
- 땅속을 달려옴: 발밑을 긁는 낮은 우르릉이 커지다가 솟을 때 흙이 터진다. 소리가 화면 장판보다 먼저 「땅이 산다」를 알린다.
- 대심연(기획서 20·시트 12 깊이_고요): 고요가 주인공. 놀래키는 소리 금지, 음악은 전망과 보스에서만, 평소·싸움엔 낮은 맥동만.
  모래의 왕국은 「밤을 잃은 나라」 — 바람이 빈 거리를 쓸고 고운 모래가 흘러내리고, 금빛 창이 아주 작게 웅웅댄다.
- 숨등: 흰빛 「생명의 빛」. 처치 때마다 들리니 아주 작고 짧게, 귀에 걸리지 않는 높이(주인공 룬과 같은 D 5음계).
"""
from __future__ import annotations

import numpy as np

import dsp
import kit
from bank import snd
from dsp import bp, env_exp, env_points, hp, lp, mix, noise, osc, pick, resample_pitch, sec, to_stereo
from r_music import Track, choir, finish, humanize, mtof, piano, strings
from r_world import BED, EMIT, fs_loop, fs_one, scatter, wind_st

PENTA = [62, 64, 67, 69, 71, 74, 76, 79]   # 주인공 룬: D 5음계(장판·적 룬과 반대로 맑게)


def fs(group: str, rng, maxlen: float = 2.0, semis: float = 0.0, thr: float = -30) -> np.ndarray:
    try:
        return fs_one(group, rng, maxlen, semis, thr)
    except (KeyError, IndexError, ValueError):
        return np.zeros(sec(0.2), np.float32)


def doppler(x: np.ndarray, s0: float, s1: float) -> np.ndarray:
    """재생 빠르기를 s0 → s1 반음으로 바꿔 가며 읽음(떨어지며 낮아지는 바람)."""
    n = len(x)
    semis = np.linspace(s0, s1, n)
    rate = 2 ** (semis / 12)
    pos = np.cumsum(rate)
    pos = pos[pos < n - 1]
    return np.interp(pos, np.arange(n), x).astype(np.float32)


def fall_air(rng, dur: float = 0.6, heavy: float = 1.0) -> np.ndarray:
    """위에서 떨어져 내려오는 바람: 진짜 휘두름 녹음을 늘이고 높게 → 낮게, 점점 커짐."""
    x = kit.rec_swoosh(rng, 4, stretch=dur / 0.45 * 1.3)
    x = doppler(x, 5, -3 - 2 * heavy)
    x = dsp.pad(x, sec(dur))[: sec(dur)]
    x = x * env_points(dur, [(0, 0), (dur * 0.7, 0.6), (dur, 1.0)]) ** 1.5
    syn = kit.whoosh(dur, rng, 300 / heavy, 3000 / heavy, 0.92, weight=1 + heavy)
    return mix((x, 0, 1.0), (syn * 0.5, 0, 1.0))


def earth_burst(rng, size: float = 1.0) -> np.ndarray:
    return mix((kit.ground_slam(rng, size), 0, 0.8), (fs("earth", rng, 1.2), 0.0, 0.7), (lp(kit.debris(rng, 1.0, size), 4000) * 0.6, 0.05, 1.0))


# ================================================================== 하늘에서 떨어짐 (sky)

@snd("reach/sky_launch", n=3, cat="tell", vol=-1, max=3, dist=40,
     desc="하늘로 쏘아 올림: 보스가 무언가를 높이 던져 올림 — 무거운 위로 가는 바람 + 손을 떠나는 덜컥(공중 공격의 시작을 귀로)")
def _sky_launch(rng, i):
    up = doppler(kit.rec_swoosh(rng, -2, 1.4), -4, 6)
    return mix((kit.impact(rng, "stone", 0.5) * 0.5, 0, 1.0), (up, 0.03, 1.0),
               (kit.whoosh(0.6, rng, 200, 2600, 0.3, weight=1.8) * 0.6, 0.02, 1.0))


@snd("reach/sky_fall_bone", n=4, cat="tell", vol=1, max=4, dist=30,
     desc="뼈가 떨어져 내려옴(묘역 「뼈 비」): 내려앉기 0.5초 전부터 바람이 커지고 낮아짐 + 뼈끼리 달그락")
def _fall_bone(rng, i):
    return mix((fall_air(rng, 0.55, 0.8), 0, 1.0), (lp(fs("bones", rng, 0.6, 3), 5000) * 0.25, 0.15, 1.0))


@snd("reach/sky_land_bone", n=4, cat="impact", vol=2, max=4, dist=34,
     desc="뼈가 땅에 박힘: 둔한 쿵 + 뼈 무더기가 흩어지며 달그락·흙 튐")
def _land_bone(rng, i):
    return mix((dsp.thump(0.5, 110, 40, 0.14), 0, 1.0), (fs("bones", rng, 1.2, rng.uniform(-2, 1)) * 0.8, 0.0, 1.0),
               (pick("impactWood_heavy", rng) * 0.5 if dsp.names("impactWood_heavy") else kit.impact(rng, "wood", 1.0) * 0.5, 0, 1.0),
               (lp(kit.debris(rng, 0.7, 0.5), 3500) * 0.5, 0.03, 1.0))


@snd("reach/sky_fall_crystal", n=4, cat="tell", vol=0, max=5, dist=30,
     desc="결정이 떨어져 내려옴(결정 균열 「결정 낙하」): 떨어지는 바람 + 결정이 공기를 가르며 우는 높은 울림(내려갈수록 낮아짐)")
def _fall_crystal(rng, i):
    d = 0.55
    sing = kit.glass_hum(d + 0.2, rng, dsp.mtof(rng.choice([86, 88, 91])), 0.4)
    sing = doppler(sing, 2, -4)[: sec(d)] * env_points(d, [(0, 0), (d, 1)]) ** 2
    return mix((fall_air(rng, d, 0.7), 0, 1.0), (sing * 0.35, 0, 1.0))


@snd("reach/sky_land_crystal", n=4, cat="impact", vol=2, max=5, dist=34,
     desc="결정이 땅에 박혀 깨짐: 쿵 + 유리 깨짐 + 파편 짤랑")
def _land_crystal(rng, i):
    return mix((dsp.thump(0.5, 130, 45, 0.12), 0, 1.0), (pick("GLASBrk_", rng) * 0.6, 0, 1.0),
               (kit.shard_tinkle(rng, 0.8, 7) * 0.5, 0.05, 1.0), (lp(kit.debris(rng, 0.6, 0.4), 3000) * 0.4, 0.02, 1.0))


@snd("reach/sky_fall_rock", n=3, cat="tell", vol=1, max=4, dist=30, desc="돌·쇠붙이가 떨어져 내려옴(그 밖의 하늘 공격)")
def _fall_rock(rng, i):
    return fall_air(rng, 0.55, 1.2)


@snd("reach/sky_land_rock", n=3, cat="impact", vol=2, max=4, dist=34, desc="돌이 땅에 박힘: 쿵 + 부서짐")
def _land_rock(rng, i):
    return earth_burst(rng, 0.8)


# ================================================================== 땅속을 달려와 솟음 (under)

@snd("reach/under_run", n=3, cat="tell", vol=1, max=3, dist=30,
     desc="땅속을 달려옴(「땅속의 입」): 발밑을 긁는 낮은 우르릉이 커지다 멎음 — 솟기 직전 한 박 조용")
def _under_run(rng, i):
    d = 1.0
    rum = lp(noise(d, rng, "brown"), 160) * env_points(d, [(0, 0), (0.85, 1.0), (0.9, 0.1), (d, 0)]) * 1.6
    grit = bp(fs("earth", rng, 1.2, -6), 150, 1800)
    grit = dsp.pad(grit, sec(d))[: sec(d)] * env_points(d, [(0, 0), (0.85, 1), (0.9, 0), (d, 0)])
    scrape = kit.stone_scrape(rng, 0.85, -14) * 0.5
    return mix((rum, 0, 1.0), (grit * 0.7, 0, 1.0), (scrape, 0, 1.0))


@snd("reach/under_burst", n=3, cat="impact", vol=3, max=3, dist=36,
     desc="땅이 터지며 입이 솟아 다묾: 흙 터짐 + 젖은 살이 콱 닫힘 + 낮은 숨")
def _under_burst(rng, i):
    snap = mix((kit.impact(rng, "flesh", 1.2), 0, 1.0), (resample_pitch(pick("ANMLDog_DogBark", rng)[: sec(0.25)], -9) * 0.4, 0, 1.0))
    breath = lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.2, 0.8), 900) * 0.4
    return mix((earth_burst(rng, 1.1), 0, 1.0), (snap, 0.06, 1.0), (dsp.pshift(breath, -6), 0.25, 1.0))


# ================================================================== 박힌 뒤 늦게 터짐 (fuse)

@snd("reach/fuse_plant", n=3, cat="tell", vol=0, max=4, dist=28,
     desc="화약이 박힘(「늦게 터지는 화약」): 땅에 툭 박히는 쇠 + 심지가 치익 타들어 감(터질 때까지 이어짐)")
def _fuse_plant(rng, i):
    d = 1.15
    sz = fs("fuse", rng, 1.5)
    sz = np.tile(sz, int(np.ceil(sec(d) / max(len(sz), 1))) + 1)[: sec(d)] if len(sz) else np.zeros(sec(d), np.float32)
    sz = hp(sz, 900) * env_points(d, [(0, 0), (0.05, 1), (d - 0.05, 1.2), (d, 0)])
    return mix((resample_pitch(pick("metalClick", rng), -6) * 0.6, 0, 1.0), (kit.impact(rng, "wood", 0.4) * 0.4, 0, 1.0), (sz * 0.5, 0.04, 1.0))


@snd("reach/fuse_blast", n=3, cat="impact", vol=3, max=4, dist=40, desc="늦게 터진 화약: 마른 폭발 + 흙·돌 비")
def _fuse_blast(rng, i):
    boom = fs("deep_boom", rng, 1.5)
    return mix((dsp.thump(1.0, 90, 30, 0.3), 0, 1.0), (boom * 0.6, 0, 1.0), (kit.ember_burst(rng, 0.6) * 0.5, 0, 1.0),
               (earth_burst(rng, 0.9) * 0.7, 0.02, 1.0))


# ================================================================== 빈틈 있는 벽이 밀려옴 (wall)

@snd("reach/wall_rise", n=2, cat="tell", vol=1, max=2, dist=40,
     desc="룬 벽이 솟아 밀려옴(「밀려오는 룬 벽」): 돌이 땅을 밀고 올라오는 갈림 + 어긋난 룬 음이 벽 따라 우는 소리(2초) — 빈틈 쪽은 조용")
def _wall_rise(rng, i):
    d = 2.2
    grind = mix((kit.stone_scrape(rng, d, -16), 0, 1.0), (lp(noise(d, rng, "brown"), 120) * 0.8, 0, 1.0))
    grind = grind * env_points(d, [(0, 0), (0.2, 1), (d - 0.3, 0.8), (d, 0)])
    a = kit.glass_hum(d, rng, dsp.mtof(57), 0.4)
    b = kit.glass_hum(d, rng, dsp.mtof(57.5), 0.4)
    rune = (a + b) * 0.5 * env_points(d, [(0, 0), (0.4, 1), (d, 0)])
    return mix((dsp.thump(0.6, 70, 30, 0.2), 0, 1.0), (grind, 0, 1.0), (rune * 0.4, 0.1, 1.0))


# ================================================================== 새 보스 기술(g1.3.225) 몸짓 소리

def _pound(rng, n: int = 2, gap: float = 0.55) -> np.ndarray:
    return mix(*[(kit.ground_slam(rng, 0.9), k * gap, 1.0) for k in range(n)])


@snd("boss/move_bone_rain", n=2, cat="boss", vol=2, max=1, dist=50, desc="뼈 비: 땅을 두 번 치자 묻힌 뼈들이 하늘로 튀어 오름(달그락 + 쏘아 올림)")
def _bone_rain(rng, i):
    return mix((_pound(rng), 0, 1.0), (fs("bones", rng, 1.5, 2) * 0.6, 0.6, 1.0), (_sky_launch(rng, 0), 0.65, 0.8))


@snd("boss/move_crystal_fall", n=2, cat="boss", vol=2, max=1, dist=50, desc="결정 낙하: 결정 무리가 높게 울리며 차올라 → 하늘로 흩어짐")
def _crystal_fall(rng, i):
    swell = kit.glass_hum(1.3, rng, dsp.mtof(81), 0.6) * env_points(1.3, [(0, 0), (1.1, 1), (1.3, 0)])
    return mix((swell * 0.5, 0, 1.0), (kit.shard_tinkle(rng, 1.0, 9) * 0.5, 0.9, 1.0), (_sky_launch(rng, 1), 1.0, 0.8))


@snd("boss/move_rune_tide", n=2, cat="boss", vol=2, max=1, dist=50, desc="밀려오는 룬 벽: 두 손으로 땅을 두 번 내려침 + 룬이 땅속으로 번짐")
def _rune_tide(rng, i):
    return mix((_pound(rng, 2, 0.6), 0, 1.0), (kit.ancient_hum(1.4, rng, 41.2, 3) * env_exp(1.4, 0.6) * 0.6, 0.6, 1.0))


@snd("boss/move_under_maw", n=2, cat="boss", vol=2, max=1, dist=50, desc="땅속의 입: 땅을 치자 발밑 깊은 곳에서 무언가 깨어나 꿈틀(낮은 숨·긁힘)")
def _under_maw(rng, i):
    breath = dsp.pshift(lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.3, 1.2), 700), -9) * 0.5
    return mix((_pound(rng, 2, 0.6), 0, 1.0), (breath, 0.7, 1.0), (_under_run(rng, 0) * 0.5, 0.9, 1.0))


@snd("boss/move_late_charge", n=2, cat="boss", vol=2, max=1, dist=50, desc="늦게 터지는 화약: 화약 주머니를 털어 던짐(가죽·쇠 짤랑) + 심지에 불 붙는 치익")
def _late_charge(rng, i):
    return mix((pick("CLOTHMvmt_MovementWithGear", rng)[: sec(0.6)] * 0.6, 0, 1.0), (kit.chain_rattle(rng, 0.4) * 0.3, 0.05, 1.0),
               (hp(fs("fuse", rng, 0.6), 1200) * 0.5, 0.25, 1.0), (kit.whoosh(0.4, rng, 300, 2600, 0.5), 0.4, 0.8))


# ================================================================== 숨등(흰빛 생명의 빛)

def _breath_air(rng, dur: float, up: bool = True) -> np.ndarray:
    """빛이 몸으로 스며드는 숨: 작은 휘두름 녹음을 거꾸로 + 높게(들이쉼처럼)."""
    x = kit.rec_swoosh(rng, 7, 0.8)
    x = x[::-1].copy() if up else x
    x = hp(dsp.pad(x, sec(dur))[: sec(dur)], 1500)
    return x * env_points(dur, [(0, 0), (dur * 0.8, 1), (dur, 0)])


@snd("hero/breath_take", n=6, cat="ui", bus="SFX", vol=-12, max=3, pos=False,
     desc="쓰러뜨린 적의 빛이 날아와 숨등에 담김: 아주 작은 맑은 음 하나 + 스며드는 숨(자주 들리니 작고 짧게)")
def _breath_take(rng, i):
    m = PENTA[[3, 4, 5, 6, 5, 7][i % 6]]
    tone = kit.glass_hum(0.5, rng, dsp.mtof(m), 0.2) * env_exp(0.5, 0.18, 0.01)
    return mix((_breath_air(rng, 0.25), 0, 0.6), (tone * 0.5, 0.2, 1.0))


@snd("hero/breath_take_big", n=3, cat="ui", bus="SFX", vol=-6, max=2, pos=False,
     desc="정예·네임드·보스의 빛이 담김: 두세 음이 이어 올라가며 숨등이 크게 들이쉼")
def _breath_take_big(rng, i):
    notes = [[67, 71, 74], [69, 74, 79], [64, 69, 76]][i % 3]
    parts = [(kit.glass_hum(0.9, rng, dsp.mtof(m), 0.25) * env_exp(0.9, 0.3, 0.01) * 0.45, 0.25 + k * 0.09, 1.0) for k, m in enumerate(notes)]
    return mix((_breath_air(rng, 0.4), 0, 0.8), *parts)


@snd("hero/breath_full", n=1, cat="ui", bus="UI", vol=-8, max=1, pos=False,
     desc="숨등이 가득 참: 흰빛이 고리 끝까지 차오르며 맑은 화음이 한 번 고요히 울림")
def _breath_full(rng, i):
    tr = Track(2.4)
    for k, m in enumerate([62, 69, 74, 78]):
        tr.add(piano(m + 12, 0.25, 2.0, rng), humanize(k * 0.07, rng, 0.004), 0.5, 0.2)
    y = finish(tr, "hall", 0.4, loop=False)
    y = y.mean(axis=1) if y.ndim == 2 else y
    hum = kit.glass_hum(2.0, rng, dsp.mtof(74), 0.15) * env_points(2.0, [(0, 0), (0.2, 1), (2.0, 0)])
    return mix((y, 0, 1.0), (hum * 0.25, 0, 1.0))


@snd("hero/breath_refill", n=2, cat="ui", bus="UI", vol=-6, max=1, pos=False,
     desc="등불·거점에서 숨등을 다시 채움: 큰 불의 빛이 흘러 들어오는 따뜻한 쏴아 + 고리가 맑게 닫힘")
def _breath_refill(rng, i):
    d = 1.4
    flow = mix((kit.fire_whoosh(rng, d, 0.4) * 0.4, 0, 1.0), (_breath_air(rng, 1.0), 0.1, 0.8))
    ring = kit.glass_hum(1.4, rng, dsp.mtof(74), 0.2) * env_exp(1.4, 0.5, 0.01)
    return mix((flow, 0, 1.0), (pick("metalLatch", rng) * 0.25, 1.0, 1.0), (ring * 0.4, 1.0, 1.0))


# ================================================================== 대심연 「모래의 왕국」

def _sand_trickle(rng):
    return lp(fs("sand", rng, 3.0, rng.uniform(-3, 2), -36), 7000)


def _low_pulse(rng):
    """깊이_고요의 「낮은 맥동」: 아주 먼 데서 오는 한 번의 둥 — 놀라게 하지 않게 천천히 커짐."""
    d = 3.0
    p = lp(dsp.thump(d, 46, 32, 0.9), 120) * env_points(d, [(0, 0), (0.25, 1), (d, 0)])
    return p


@snd("amb/bed/abyss_sand", n=1, cat="amb", bus="Ambience", pos=False, loop=True,
     desc="대심연 모래의 왕국: 빈 거리를 쓰는 아주 낮은 바람 + 처마에서 흘러내리는 고운 모래 + 먼 데서 낮은 맥동 — 고요가 주인공, 놀래키는 소리 없음")
def _abyss_sand(rng, i):
    d = BED
    wind = wind_st(d, rng, strength=0.35, whistle=0.08, lo=120, hi=900) * 0.55
    deep = np.stack([lp(dsp.wind_bed(d, rng, 0.8, 0.0, 40, 220), 260) for _ in range(2)], axis=1) * 0.9
    sand = scatter(d, rng, _sand_trickle, 0.12, (0.05, 0.14))
    pulse = scatter(d, rng, _low_pulse, 0.07, (0.25, 0.4))
    return mix((wind, 0, 1.0), (deep, 0, 1.0), (dsp.reverb(sand, "hall", 0.5), 0, 1.0), (pulse, 0, 1.0))


@snd("amb/bed/abyss_quiet", n=1, cat="amb", bus="Ambience", pos=False, loop=True,
     desc="대심연 「멈춰 서는 곳」·닫힌 문 앞: 거의 소리가 없음 — 아주 먼 바람과 내 숨만(그 고요로 깊이를 느끼게)")
def _abyss_quiet(rng, i):
    d = BED
    deep = np.stack([lp(dsp.wind_bed(d, rng, 0.6, 0.0, 30, 160), 200) for _ in range(2)], axis=1) * 0.7
    sand = scatter(d, rng, _sand_trickle, 0.03, (0.02, 0.05))
    return mix((deep, 0, 1.0), (dsp.reverb(sand, "hall", 0.6), 0, 1.0))


@snd("emit/abyss_window", n=1, cat="emit", vol=-10, loop=True, max=2, dist=10,
     desc="모래의 왕국 금빛 창: 가까이 가야 들리는 따뜻한 낮은 웅웅 + 아주 작은 유리 떨림(누가 아직 사는 듯)")
def _abyss_window(rng, i):
    d = EMIT
    hum = to_stereo(kit.ancient_hum(d, rng, 98.0, 0.25), 0.3) * 0.25
    g = kit.glass_hum(d, rng, dsp.mtof(62), 0.1)
    return mix((hum, 0, 1.0), (to_stereo(g, 0.4) * 0.08, 0, 1.0))


@snd("world/abyss_window_off", n=2, cat="interact", vol=-2, max=1, dist=24,
     desc="금빛 창을 끔(이 나라의 첫 밤): 유리 속 빛이 숨을 내쉬듯 꺼짐 + 거리 전체가 한 번 가라앉는 낮은 한숨 + 모래가 멎음")
def _window_off(rng, i):
    d = 3.0
    exhale = dsp.pshift(lp(kit.seg("HMNBrth_MaleBreathing", rng, -30, 0.4, 1.4), 1200), -5) * 0.4
    hum = kit.ancient_hum(d, rng, 98.0, 0.2) * env_points(d, [(0, 1), (1.6, 0.2), (d, 0)]) * 0.5
    sigh = lp(noise(d, rng, "brown"), 90) * env_points(d, [(0, 0), (0.8, 1), (d, 0)]) * 0.6
    tink = kit.glass_hum(1.2, rng, dsp.mtof(74), 0.1) * env_exp(1.2, 0.4, 0.005)
    return mix((tink * 0.4, 0, 1.0), (exhale, 0.1, 1.0), (hum, 0, 1.0), (sigh, 0.5, 1.0))


def m_abyss_vista(rng) -> np.ndarray:
    """「발밑의 수도」 전망: 깊이에서 처음 왕국을 내려다볼 때만 흐르는 곡. 낮은 현이 천천히 열리고 합창이 멀리서 겹치며,
    룬 동기(D–A–C–D)를 한 번 바꿔(D–A–B♭–F) 「잃어버린 영광」으로. 북·박자 없음."""
    dur = 48.0
    tr = Track(dur)
    tr.add(strings([mtof(38), mtof(45)], 16.0, rng, 0.25, 6.0), 0, 0.6)
    tr.add(strings([mtof(38), mtof(45), mtof(50), mtof(53)], 18.0, rng, 0.35, 5.0), 12.0, 0.55)
    tr.add(choir([mtof(57), mtof(62), mtof(65)], 16.0, rng, "ah", 5.0), 16.0, 0.35)
    tr.add(strings([mtof(34), mtof(41), mtof(50), mtof(58)], 18.0, rng, 0.3, 5.0), 28.0, 0.55)
    for k, m in enumerate([74, 81, 82, 77]):
        tr.add(piano(m, 0.2, 4.0, rng), humanize(20.0 + k * 1.6, rng), 0.35, 0.3)
    for k, m in enumerate([74, 81, 82, 86]):
        tr.add(piano(m, 0.16, 5.0, rng), humanize(34.0 + k * 1.9, rng), 0.3, 0.3)
    return finish(tr, "hall", 0.6, 5500)


@snd("music/abyss_vista", n=1, cat="music", bus="Music", pos=False, loop=True, max=1,
     desc="배경음 — 대심연 전망(발밑의 수도를 내려다볼 때만). 평소·싸움에는 음악 없음(깊이_고요 규칙)")
def _vista(rng, i):
    return m_abyss_vista(rng)


@snd("music/sting_abyss_still", n=1, cat="sting", bus="Music", pos=False, max=1,
     desc="대심연 「멈춰 서는 곳」에 들어섬: 아주 낮은 현 한 숨(놀래키지 않게 4초에 걸쳐 열렸다 닫힘)")
def _still(rng, i):
    tr = Track(7.0)
    tr.add(strings([mtof(38), mtof(45), mtof(53)], 6.5, rng, 0.2, 3.0), 0, 0.5)
    return finish(tr, "hall", 0.6, 4000, loop=False)


# ================================================================== 몸 재질별 적 발소리(몬스터 걷는 동작 g1.3.219와 맞춤)

def _scuff(rng, semis: float = 0.0) -> np.ndarray:
    return resample_pitch(pick("FEETHmn_ShoeDirtWalk", rng), semis)


@snd("enemy/step_husk", n=8, cat="foot", vol=-6, max=4, dist=12,
     desc="망자 발소리: 맨발을 끌며 디딤(흙 끌림 + 마른 살) — 걸음마다 무게가 조금씩 다르게")
def _step_husk(rng, i):
    drag = lp(kit.stone_scrape(rng, 0.22, -6), 2500) * 0.3
    return mix((_scuff(rng, -3), 0, 0.8), (drag, 0.02, 1.0), (kit.impact(rng, "flesh", 0.2) * 0.15, 0, 1.0))


@snd("enemy/step_armor", n=8, cat="foot", vol=-5, max=4, dist=14,
     desc="갑옷 입은 적 발소리: 장화 디딤 + 녹슨 쇠·사슬 짤랑(수비대·방패병·사람 적)")
def _step_armor(rng, i):
    clank = fs("armor_step", rng, 0.5)
    return mix((_scuff(rng, -1), 0, 0.8), (clank * 0.6, 0, 1.0), (kit.chain_rattle(rng, 0.25) * 0.15, 0.02, 1.0))


@snd("enemy/step_crystal", n=8, cat="foot", vol=-6, max=4, dist=12,
     desc="결정 몸 발소리: 딱딱한 결정 발끝이 돌을 찍음 + 작은 짤랑")
def _step_crystal(rng, i):
    tick = hp(pick("GLASImpt_", rng)[: sec(0.12)], 1500) * 0.3
    return mix((_scuff(rng, 2) * 0.6, 0, 1.0), (tick, 0, 1.0), (kit.shard_tinkle(rng, 0.25, 2) * 0.15, 0.01, 1.0))


@snd("enemy/step_machine", n=6, cat="foot", vol=-5, max=3, dist=16,
     desc="고대 기계 다리 걸음(g1.3.219 IK 다리): 다리가 들리는 서보 윙 + 쇠발이 땅을 찍는 쿵")
def _step_machine(rng, i):
    servo = resample_pitch(pick("MOTRSrvo_Servo", rng)[: sec(0.3)], rng.uniform(-3, 2)) * 0.3
    return mix((servo, 0, 1.0), (kit.impact(rng, "metal", 0.5) * 0.4, 0.22, 1.0), (dsp.thump(0.3, 90, 40, 0.08) * 0.5, 0.22, 1.0))
