#!/usr/bin/env python3
"""기술 진화·룬 변화 줄을 balance.json에 넣는다(g1.3.195).

원본 = 구글 시트 02 「기술_진화」·「기술_룬변화」(기획서 스레드가 만든 기계용 사본 evo_source.txt).
시트 칸(피해·대기·룬빛값·넓이·개수·초·룬빛얻음·방식·동작·이펙트)은 그대로 옮기고,
그 줄이 게임에서 실제로 어떻게 바뀌는지(판정 덧붙이기·고쳐 쓰기)는 아래 SPEC에 적는다.

피해 규칙(시트 진화_낱말): 피해 = 「한 적이 그 기술의 모든 판정을 다 맞을 때」의 합이 원래의 몇 배인가.
판정 수가 늘면 한 대 피해를 나눈다 → hit_k = 피해 × 원래 합 / 새 합.
  · 합 = 판정 mul 모두 더함(탄은 발 수 × 되돌아옴 · 튕김 배수까지, 회오리는 틱 수, 장판은 틱 수, then 사슬 포함).
  · 쓰러뜨려야 생기는 판정(자취 a2 다음 적 찾기)은 세지 않는다 — 한 적이 다 맞을 수 없으므로.
  · 갈래가 벌어져 한 적이 다 맞을 수 없는 진화는 spec real(0~1)로 새 합을 줄인다. 안 그러면 고른 뒤가 원래보다 약했다(g1.3.302).
    거꾸로 원래 기술보다 더 잘 맞는 진화는 1보다 크게 적는다(한 줄기 겁화 · 두 번째 눈).
  · 둘째 단은 첫 단을 대신하므로 잰 배가 첫 단보다 낮으면 안 된다(g1.3.307).
  · 룬 변화 덤(계열 효과)은 따로 더해진다: 피해 = 기술 × (진화 배 + 룬 덤).

쓰는 법: python3 tools/skills/evo_import.py  (game/ 에서) — balance.json을 고쳐 씀, 숫자 배열 꼴 유지.
"""
import copy
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from bdump import dump  # noqa: E402

GAME = os.path.dirname(os.path.dirname(HERE))
BAL = os.path.join(GAME, "data", "balance.json")
SRC = os.path.join(HERE, "evo_source.txt")

EVO_COLS = ["key", "name", "text", "mul", "cd_mul", "cost_add", "r_mul", "count_add", "time", "lumen", "mech", "anim", "fx"]
FAM_COLS = ["fam", "name", "text", "when", "eff", "v", "unit", "r"]
EFF_NAME = {"chain": "chain_bolt"}
GLYPH_BURST = 2.4   # balance glyph.burst_mul 기본값(main에서 읽어 덮음)   # 시트 「chain」(효과 칸) = 번개 튐 — 방식 chain(이음)과 헷갈리지 않게


def num(s, d=0.0):
    s = s.strip()
    if s == "":
        return d
    return float(s)


def parse_source():
    out = {}
    cur = None
    for line in open(SRC, encoding="utf-8"):
        line = line.rstrip("\n")
        if not line or line.startswith("#"):
            continue
        if line.startswith("@"):
            cur = line[1:].strip()
            out[cur] = {"evo": {}, "fam": {}}
            continue
        cells = line.split("|")
        if cells[0] in ("a", "b", "a2", "b2"):
            row = dict(zip(EVO_COLS, cells))
            out[cur]["evo"][cells[0]] = row
        else:
            row = dict(zip(FAM_COLS, cells))
            out[cur]["fam"][cells[0]] = row
    return out


# ------------------------------------------------------------------ 판정 합(한 적이 다 맞을 때)

def strike_sum(d):
    """기술 정의 하나의 판정 mul 합."""
    if d.get("shape") == "spin":
        s0 = d["strikes"][0]
        ticks = math.floor((d["time"] - d.get("first", 0.08)) / d["tick"] + 1e-6) + 1
        tot = ticks * s0.get("mul", 1.0)
        for s in d["strikes"][1:]:
            tot += s.get("mul", 1.0)
        return tot
    tot = 0.0
    for s in d.get("strikes", []):
        tot += one_sum(s)
    return tot


def one_sum(s):
    sh = s.get("shape", "circle")
    if sh == "proj":
        m = s.get("mul", 1.0)
        per = m
        b = s.get("bounce", 0)
        if b > 0:
            bm = s.get("bounce_mul", 1.0)
            per = m * sum(bm ** k for k in range(b + 1))
        if s.get("back"):
            per += s.get("back_mul", m)
        if s.get("hold"):
            h = s["hold"]
            per += h.get("mul", 0.0) * math.floor(h["t"] / h["tick"] + 1e-6) + h.get("end_mul", 0.0)
        if s.get("then_proj"):
            tp = s["then_proj"]
            per += tp.get("mul", 0.0) + tp.get("explode_mul", 0.0)
        if s.get("on_hit_pop"):
            per += s["on_hit_pop"]["mul"]
        if s.get("sky_rain"):   # 꿰뚫린 하늘: 한 적은 떨어지는 살 하나만
            per += s["sky_rain"]["mul"]
        if s.get("star"):   # 샛별: 가장 단단한 적에게서 별이 터짐(+ 초신성 then)
            q = s["star"]
            while q:
                per += q.get("mul", 1.0)
                q = q.get("then")
        if s.get("hop_pop"):
            per += s["hop_pop"]["mul"] * (b + 1)
        if s.get("trail_z") and s["trail_z"].get("mul", 0) > 0:
            tz = s["trail_z"]
            per += tz["mul"] * math.floor(tz["t"] / tz.get("tick", 0.5) + 1e-6)
        if s.get("retrace"):
            per *= 1.0 + s["retrace"]
        if s.get("rehit"):
            per *= 1 + s["rehit"]
        if s.get("split_hop"):
            per = m + 2 * (per - m)
        if s.get("stack_k"):
            pass
        n = s.get("count", 1)
        if s.get("seek_spread"):   # 별찌: 한 적에 max발까지(한 별 = 모두)
            sp = s["seek_spread"]
            n = n if sp.get("one") else min(n, sp.get("max", 3))
        return per * n
    if sh == "zone":
        if s.get("snap"):
            sp = s["snap"]
            t = sp.get("mul", 1.0)
            if sp.get("linger"):
                lg = sp["linger"]
                t += lg["mul"] * math.floor(lg["t"] / lg["tick"] + 1e-6)
            if sp.get("then"):   # 하늘 매듭: 띄운 뒤 꿰뚫는 빛 화살
                t += sp["then"].get("mul", 1.0)
            return t
        t = 0.0
        if s.get("tick", 0) > 0 and s.get("mul", 0) > 0:
            t += s["mul"] * math.floor(min(s["time"], s.get("burn", s["time"])) / s["tick"] + 1e-6)
        if s.get("strings"):   # 하늘을 매는 시위: 쏠 때 떨림 max번 + 스스로 우는 줄 + 튕김 + 마지막 활(한 떨림에 한 적은 한 번)
            sg = s["strings"]
            t += sg["mul"] * sg.get("max", 8)
            if sg.get("auto", 0) > 0:
                t += sg["mul"] * math.floor(s["time"] / sg["auto"] + 1e-6)
            t += sg.get("snap", {}).get("mul", 0.0)
            if sg.get("final"):
                t += sg["final"]["mul"]
        if s.get("end_hit"):   # 광휘의 비: 끝에 굵은 한 줄기
            t += s["end_hit"]["mul"]
        if s.get("end_zone"):   # 하늘 문
            ez = s["end_zone"]
            t += ez["mul"] * math.floor(ez["time"] / ez["tick"] + 1e-6)
        if s.get("count", 1) > 1:   # 세 갈래 볕: 한 적에게 모두 모이면 다 맞음
            t *= s["count"]
        if s.get("glyph"):   # 문자는 읽혀 터짐(glyph.burst_mul) + 진화 덧(가시·불기둥·얼음 담)
            t += GLYPH_BURST
            b = s.get("burst", {})
            if b.get("spike"):
                t += b["spike"]["mul"]
            if b.get("ring"):
                t += b["ring"]["mul"]
            if b.get("pillar"):
                pl = b["pillar"]
                t += pl["mul"] * math.floor(pl["t"] / pl["tick"] + 1e-6)
        if s.get("link_fire"):
            lf = s["link_fire"]
            t += lf["mul"] * math.floor(min(s["time"], s.get("burn", s["time"])) / lf["tick"] + 1e-6)
        return t
    if sh == "ring_wave":
        return s.get("mul", 1.0)
    if sh == "storm":   # 멸망의 화살비: 물결마다 한 번 + 기둥 화살 n(한 적에 모두) + 쉬지 않는 비 + 산만 한 화살
        t = 0.0
        wv = s.get("wave", {})
        t += wv.get("mul", 0.0) * wv.get("n", 1)
        pl = s.get("pillars", {})
        t += pl.get("mul", 0.0) * pl.get("n", 0)
        if s.get("linger"):
            lg = s["linger"]
            t += lg["mul"] * math.floor(lg["time"] / lg["tick"] + 1e-6)
        if s.get("final"):
            t += s["final"]["mul"]
        return t
    if sh == "wake_fires":   # 겁화: 내 자리 + 불 하나에서 벽 둘(한 적이 둘 다 맞음) + 불기둥 하나 — 합친 줄(merge)이면 한 줄 + 터짐
        m = s.get("mul", 3.0)
        if s.get("merge"):
            mg = s["merge"]
            return m * (1 + mg.get("per_fire", 0.35)) + mg.get("pop", {}).get("mul", 0.0)
        t = m * 2 + s.get("pillar", {}).get("mul", 0.0)
        if s.get("back"):
            t += s.get("back_mul", m) * 2
        if s.get("scorch"):
            sc = s["scorch"]
            t += sc.get("mul", 0.0) * math.floor(sc["time"] / sc.get("tick", 0.5) + 1e-6)
        return t
    t = s.get("mul", 1.0)
    q = s.get("then")
    while q:
        t += q.get("mul", 1.0)
        q = q.get("then")
    return t


def patch(d, p):
    for path, val in p.items():
        parts = path.split(".")
        cur = d
        for k in parts[:-1]:
            cur = cur[int(k)] if isinstance(cur, list) else cur.setdefault(k, {})
        last = parts[-1]
        if isinstance(cur, list):
            cur[int(last)] = copy.deepcopy(val)
        else:
            cur[last] = copy.deepcopy(val)


SIZE_KEYS = ["radius", "width", "r", "explode_r", "bounce_r", "length"]


def scale(s, k):
    for key in SIZE_KEYS:
        if key in s:
            s[key] = round(s[key] * k, 3)
    for sub in ("snap", "then", "star", "end_hit", "pillars", "strings"):   # ArtForge._scale과 같게
        if isinstance(s.get(sub), dict):
            scale(s[sub], k)


def form(base, spec):
    """ArtForge와 같은 차례로 새 꼴을 만든다: 크기 → 고쳐 쓰기 → 판정 덧붙이기 → 기술 칸."""
    d = copy.deepcopy(base)
    k = spec.get("size", 1.0)
    if k != 1.0:
        for s in d.get("strikes", []):
            scale(s, k)
        if isinstance(d.get("trail"), dict):
            scale(d["trail"], k)
    patch(d, spec.get("patch", {}))
    d.setdefault("strikes", []).extend(copy.deepcopy(spec.get("add", [])))
    for kk, vv in spec.get("defs", {}).items():
        d[kk] = copy.deepcopy(vv)
    return d


def extra_sum(d, spec):
    """strikes 밖에서 생기는 판정(맴돌이 기둥·성벽·뒤 판정·다시 내달리기)."""
    t = spec.get("t_extra", 0.0)
    if d.get("orbit"):
        o = d["orbit"]
        t += o.get("passes", 6) * o["mul"] + o["n"] * o["fly"]["mul"]
    if d.get("wall"):
        w = d["wall"]
        t += w["mul"] * w.get("n", 1)
    for a in d.get("after", []):
        t += a["p"].get("mul", 1.0) * a.get("n", 1)
    return t


# ------------------------------------------------------------------ 줄마다 게임에서 바뀌는 것

def P(**kw):
    return kw


S = {}   # (직업.기술, 키) → spec

# ---- 파수꾼 회리(회오리, 틱 11 × 0.5)
S["berserker.hoeri", "a"] = P(defs={"spin_grow": 0.6}, patch={"trail.every": 0.3})
S["berserker.hoeri", "b"] = P(real=0.85, size=0.85, patch={"tick": 0.1538})
S["berserker.hoeri", "a2"] = P(real=0.9, size=1.15, defs={"orbit": {
    "n": 4, "r": 3.4, "hit_r": 1.3, "w": 4.5, "mul": 0.25, "every": 0.25, "passes": 6,
    "fly": {"speed": 14.0, "range": 9.0, "width": 2.2, "pierce": -1, "mul": 0.5, "knock": 1.0, "style": "fire_pillar"}}},
    note="초 2.2 = 불기둥이 도는 시간(= 회리 도는 시간). 회오리는 약 2초(12-17 성훈 님)라 회리 자체는 늘리지 않음")
S["berserker.hoeri", "b2"] = P(add=[{"t": 0.0, "shape": "circle", "at": 0.0, "radius": 4.4, "mul": 2.5, "knock": 2.2,
                                      "launch": 0.5, "stun": 0.4, "spin_end": True}],
                               defs={"spin_end": {"hit": 0.32, "total": 0.55}})

# ---- 파수꾼 가름(단죄, 300° 한 번 3.0)
S["berserker.gareum", "a"] = P(size=1.25, patch={"strikes.0.angle": 360},
                               add=[{"t": 0.6, "shape": "ring_wave", "r0": 2.0, "r1": 7.5, "speed": 16.0, "width": 1.4,
                                     "mul": 0.6, "knock": 0.8, "look": "moon"}])
S["berserker.gareum", "b"] = P(size=0.85, patch={"strikes.0.angle": 110},
                               defs={"execute": {"below": 0.33, "k": 2.0}})
S["berserker.gareum", "a2"] = P(patch={"strikes.0.angle": 360, "time": 1.3, "cancel": 1.05},
                                add=[{"t": 0.82, "shape": "cone", "length": 4.6, "angle": 360, "mul": 2.0, "knock": 1.2},
                                     {"t": 0.86, "shape": "ring_wave", "r0": 2.0, "r1": 12.0, "speed": 20.0, "width": 1.6,
                                      "mul": 0.9, "knock": 0.8, "look": "moon_big"}])
S["berserker.gareum", "b2"] = P(patch={"strikes.0.angle": 110, "strikes.0.length": 4.0, "time": 1.2, "cancel": 0.98},
                                add=[{"t": 0.8, "shape": "line", "from": 0.0, "length": 5.6, "width": 1.6, "mul": 2.2,
                                      "knock": 1.2, "stun": 0.3, "look": "verdict"}],
                                defs={"execute": {"below": 0.33, "k": 2.0}, "kill_rune": 10.0})

# ---- 파수꾼 너설(대지 분쇄, 바위 셋 0.8·0.9·1.2)
NEO = [{"t": 0.36, "shape": "circle", "at": 1.9, "radius": 1.5, "mul": 0.8, "knock": 0.3, "launch": 0.6},
       {"t": 0.46, "shape": "circle", "at": 3.5, "radius": 1.7, "mul": 0.9, "knock": 0.4, "launch": 0.8},
       {"t": 0.56, "shape": "circle", "at": 5.3, "radius": 2.0, "mul": 1.2, "knock": 0.6, "launch": 1.1}]


def turned(strikes, deg, k=1.0):
    out = []
    for s in strikes:
        c = copy.deepcopy(s)
        scale(c, k)
        c["turn"] = deg
        c["split_of"] = True
        out.append(c)
    return out


S["berserker.neoseol", "a"] = P(real=0.75, size=1.15, add=turned(NEO, 30, 1.15) + turned(NEO, -30, 1.15))
S["berserker.neoseol", "b"] = P(real=0.8, size=0.9, patch={"time": 1.05, "cancel": 0.86},
                                add=[{"t": 0.66, "shape": "circle", "at": 7.1, "radius": 2.2, "mul": 1.3, "knock": 0.7, "launch": 1.2},
                                     {"t": 0.76, "shape": "circle", "at": 8.9, "radius": 2.5, "mul": 1.5, "knock": 0.8, "launch": 1.3}])
S["berserker.neoseol", "a2"] = P(size=1.25, add=turned(NEO, 30, 1.25) + turned(NEO, -30, 1.25),
                                 defs={"wall": {"t": 3.0, "r": 2.4, "mul": 1.0, "knock": 1.2, "launch": 0.6, "n": 1}})
S["berserker.neoseol", "b2"] = P(size=1.1, patch={"time": 1.15, "cancel": 0.95},
                                 add=[{"t": 0.78, "shape": "cone", "length": 7.5, "angle": 70, "mul": 1.0, "knock": 1.4, "look": "stone_rain"},
                                      {"t": 0.9, "shape": "cone", "length": 8.5, "angle": 60, "mul": 1.0, "knock": 1.4, "look": "stone_rain"}])

# ---- 파수꾼 치달음(성문 돌파, 길 1.0 + 올려 베기 1.9)
S["berserker.chidaleum", "a"] = P(size=1.35, patch={"strikes.0.side_knock": True, "strikes.0.knock": 3.4})
S["berserker.chidaleum", "b"] = P(defs={"recast": {"n": 1, "window": 3.0}}, t_extra=2.9)
S["berserker.chidaleum", "a2"] = P(size=1.2, patch={"time": 1.1, "cancel": 0.9},
                                   add=[{"t": 0.62, "shape": "proj", "count": 1, "spread": 0, "speed": 20.0, "range": 10.0,
                                         "width": 5.0, "pierce": -1, "mul": 1.4, "knock": 2.0, "style": "gate_wave"}])
S["berserker.chidaleum", "b2"] = P(defs={"recast": {"n": 2, "window": 3.0, "final": {
    "leap": 7.0, "leap_min": 2.5, "leap_from": 0.1, "leap_to": 0.45, "time": 0.95, "cancel": 0.8,
    "dash": None, "strikes": [{"t": 0.46, "shape": "circle", "at": 0.0, "radius": 3.6, "mul": 2.6, "knock": 2.4,
                               "stun": 0.5, "launch": 0.4, "look": "slam"}]}},
    "path_fire": {"r": 1.3, "time": 2.5, "every": 1.6, "mul": 0.0}}, t_extra=2.9 + 2.6)

# ---- 파수꾼 팽이(선회검, 나갔다 돌아옴 1.2 + 1.2)
S["berserker.paengi", "a"] = P(real=0.85, size=1.1, patch={"strikes.0.count": 2, "strikes.0.spread": 24,
                                               "strikes.0.styles": ["spin_blade", "spin_blade_light"]})
S["berserker.paengi", "b"] = P(patch={"strikes.0.hold": {"t": 1.0, "tick": 0.2, "r": 1.8, "mul": 0.3}})
S["berserker.paengi", "a2"] = P(size=1.25, patch={"strikes.0.count": 4, "strikes.0.spread": 44,
                                                "strikes.0.styles": ["spin_blade_light", "spin_blade_light", "spin_blade", "spin_blade_light"]})
S["berserker.paengi", "b2"] = P(real=0.85, size=1.35, patch={
    "strikes.0.back": False, "strikes.0.hold": {"t": 0.5, "tick": 0.25, "r": 2.0, "mul": 0.3},
    "strikes.0.then_proj": {"speed": 7.0, "range": 10.5, "width": 3.0, "pierce": -1, "mul": 0.5, "knock": 0.8,
                            "explode_r": 3.2, "explode_mul": 2.0, "style": "sun_roll"}})

# ---- 파수꾼 칼바람(검풍 일섬, 0.9 + 0.9 + 1.6)
S["berserker.kalbaram", "a"] = P(size=1.1, patch={"strikes.2.count": 3, "strikes.2.spread": 40})
S["berserker.kalbaram", "b"] = P(size=0.9, patch={"strikes.1.style": "crescent", "strikes.0.t": 0.25, "strikes.1.t": 0.4,
                                                  "strikes.2.t": 0.58, "time": 1.05, "cancel": 0.85})
S["berserker.kalbaram", "a2"] = P(patch={"strikes.2.hold": {"t": 2.0, "tick": 0.25, "r": 2.4, "mul": 0.2, "look": "vortex"}})
S["berserker.kalbaram", "b2"] = P(patch={"strikes.2": {"t": 1.25, "shape": "proj", "count": 1, "spread": 0, "speed": 22.0,
                                                       "range": 20.0, "width": 5.5, "pierce": -1, "mul": 3.0, "knock": 2.4,
                                                       "stun": 0.5, "style": "sky_split",
                                                       "trail_z": {"every": 1.4, "r": 1.2, "t": 2.0, "tick": 0.5, "mul": 0.0,
                                                                   "kind": "crack"}},
                                         "time": 1.7, "cancel": 1.4})

# ---- 파수꾼 메(파성추, 4.2 + then 0.8)
S["berserker.me", "a"] = P(patch={"strikes.0.then.radius": 7.3,
                                  "strikes.0.then.then": {"delay": 0.22, "shape": "circle", "at": 1.6, "radius": 9.0, "mul": 0.8,
                                                          "knock": 1.0, "break": 1.0}})
S["berserker.me", "b"] = P(size=0.75, patch={"strikes.0.break": 4.5, "strikes.0.then.break": 2.25})
S["berserker.me", "a2"] = P(patch={"strikes.0.then.radius": 6.5,
                                   "strikes.0.then.then": {"delay": 0.22, "shape": "circle", "at": 1.6, "radius": 8.0, "mul": 0.8,
                                                           "knock": 1.2, "break": 1.0,
                                                           "then": {"delay": 0.22, "shape": "circle", "at": 1.6, "radius": 9.6,
                                                                    "mul": 0.9, "knock": 1.6, "launch": 1.2, "break": 1.0}}})
S["berserker.me", "b2"] = P(patch={"strikes.0.at": 0.0, "strikes.0.t": 0.9},
                            defs={"leap": 7.5, "leap_min": 3.0, "leap_from": 0.25, "leap_to": 0.85, "guard": 0.85,
                                 "guard_reduce": 0.4, "land_fire": {"kind": "fire", "r": 3.0, "time": 2.0, "tick": 0.5,
                                                                    "mul": 0.1, "light": True}},
                            t_extra=0.4)

# ---- 파수꾼 도리깨(잿불 난무, 0.6×3 + 0.7 + 1.8)
S["berserker.dorikkae", "a"] = P(patch={
    "strikes.0.length": 3.2, "strikes.0.angle": 150, "strikes.1.length": 3.6, "strikes.1.angle": 165,
    "strikes.2.length": 4.0, "strikes.2.angle": 180, "strikes.3.length": 4.6, "strikes.3.angle": 200,
    "strikes.4.radius": 4.4, "dash": 4.7})
S["berserker.dorikkae", "b"] = P(size=0.9, patch={
    "strikes.0.t": 0.12, "strikes.1.t": 0.24, "strikes.2.t": 0.36, "strikes.3.t": 0.48, "strikes.4.t": 0.95, "dash": 2.4},
    add=[{"t": 0.6, "shape": "cone", "length": 2.9, "angle": 150, "mul": 0.6, "knock": 0.3},
         {"t": 0.72, "shape": "cone", "length": 3.1, "angle": 160, "mul": 0.6, "knock": 0.4}])
S["berserker.dorikkae", "a2"] = P(size=1.25, add=[{"t": 0.95, "shape": "ring_wave", "r0": 3.0, "r1": 9.0, "speed": 16.0,
                                                   "width": 1.6, "mul": 1.0, "knock": 1.4, "look": "fire_ring"}])
S["berserker.dorikkae", "b2"] = P(defs={"extend": {"need": 8, "per_hit": 10.0, "max": 0.9}, "kill_rune": 8.0},
                                  add=[{"t": 1.1, "shape": "cone", "length": 3.4, "angle": 170, "mul": 0.6, "knock": 0.3},
                                       {"t": 1.22, "shape": "cone", "length": 3.4, "angle": 170, "mul": 0.6, "knock": 0.3},
                                       {"t": 1.34, "shape": "cone", "length": 3.6, "angle": 180, "mul": 0.6, "knock": 0.3},
                                       {"t": 1.46, "shape": "cone", "length": 3.6, "angle": 180, "mul": 0.6, "knock": 0.4},
                                       {"t": 1.7, "shape": "circle", "at": 1.0, "radius": 4.6, "mul": 2.6, "knock": 2.4,
                                        "stun": 0.6, "look": "slam"}],
                                  note="맞힌 수 8 넘으면 네 번 더 치고 크게 내리찍음(0.9초 늘어남)")

# ---- 대검 전직(g1.3.289) 화톳지기 잿불 제단(박기 1.2 + 제단 0.35 × 12틱 + 불기둥 0.3 × 6)
def pil(k, n, R, r=1.2, mul=0.3, t=1.0):
    a = 2 * math.pi * k / n
    return {"t": t, "shape": "circle", "at": round(R * math.cos(a), 2), "side": round(R * math.sin(a), 2), "radius": r,
            "mul": mul, "knock": 2.0, "launch": 0.6}


S["berserker.hwatotbul", "a"] = P(size=1.15, patch={f"strikes.{2 + k}": pil(k, 9, 3.68, 1.38) for k in range(6)},
                                  add=[pil(k, 9, 3.68, 1.38) for k in range(6, 9)],
                                  note="불기둥 아홉이 3.7m 둘레에(울타리)")
S["berserker.hwatotbul", "b"] = P(size=1.25, patch={"strikes.1.follow": True},
                                  note="제단이 몸을 따라옴 — 그동안 쓰는 대검 기술은 늘 불길을 끌고 나감")
GEYSER = {"delay": 2.0, "shape": "circle", "at": 0.0, "radius": 2.4, "mul": 0.9, "knock": 1.2, "launch": 1.0, "look": "fire_geyser"}
S["berserker.hwatotbul", "a2"] = P(size=1.12, patch={"strikes.0.then": dict(GEYSER, then=dict(GEYSER, then=dict(GEYSER)))},
                                   note="제단 가운데서 2초마다 불기둥(2·4·6초)")
S["berserker.hwatotbul", "b2"] = P(patch={"strikes.1.time": 1.6, "time": 1.55, "cancel": 1.32},
                                   add=[{"t": 1.3, "shape": "line", "from": 0.5, "length": 12.0, "width": 3.6, "mul": 2.6,
                                         "knock": 2.0, "launch": 0.6, "break": 1.5, "look": "fire_surge"}],
                                   note="칼을 뽑아 올리면 제단 불이 칼에 감겨 앞 12m로 뿜어짐(제단은 곧 꺼짐)")

# ---- 대검 전직 화톳지기 겁화(휩쓸기 1.5 + 벽 3.0 × 둘 + 불기둥 1.5)
S["berserker.deulbul", "a"] = P(patch={"strikes.1.back": True}, note="벽이 9m 끝에서 안으로 조여 오며 한 번 더")
MERGE = {"length": 14.0, "per_len": 3.0, "width": 3.2, "per_fire": 0.35, "delay": 0.12}
S["berserker.deulbul", "b"] = P(real=1.62, patch={"strikes.1.merge": MERGE}, note="불마다 길이 +3m·너비 +0.6m·피해 +35%인 앞 한 줄")
S["berserker.deulbul", "a2"] = P(patch={"strikes.1.r1": 11.6, "strikes.1.scorch": {"r": 8.0, "time": 3.0, "tick": 0.5, "burn": 3.0, "mul": 0.1}},
                                 note="벽이 11.6m까지, 지난 자리 8m가 3초 탐")
S["berserker.deulbul", "b2"] = P(patch={"strikes.1.merge": dict(MERGE, speed=30.0, pop={"radius": 4.5, "mul": 3.0, "knock": 2.2,
                                                                                         "launch": 0.8, "break": 2.0})},
                                 note="합친 줄 끝에서 불의 파도가 4.5m를 덮쳐 터짐")

# ---- 대검 전직 가름꾼 일도양단(0.6 + 0.3초 뒤 6.6)
CUT = {"shape": "cone", "length": 6.0, "angle": 150, "mul": 6.6, "knock": 1.0, "break": 2.0, "look": "late_cut"}
S["berserker.hankal", "a"] = P(size=1.25, patch={"strikes.0.angle": 200, "strikes.0.then.angle": 200})
S["berserker.hankal", "b"] = P(patch={"strikes.0.then.delay": 1.0}, note="갈라지기까지 1초")
S["berserker.hankal", "a2"] = P(patch={"strikes.0.then.then": {"delay": 0.15, "shape": "cone", "length": 11.0, "angle": 50,
                                                               "mul": 1.6, "knock": 1.2, "look": "late_cut_far"}},
                                note="갈라진 뒤 칼금이 뒤로 11m 더 뻗음")
S["berserker.hankal", "b2"] = P(patch={"strikes.0.stun": 1.0, "strikes.0.then.delay": 1.0, "strikes.0.then.mul": 19.8,
                                       "strikes.0.then.look": "late_cut_three"},
                                add=[{"t": 0.62, "shape": "cone", "length": 6.0, "angle": 150, "mul": 0.6, "knock": 0.0, "stun": 1.0},
                                     {"t": 0.76, "shape": "cone", "length": 6.0, "angle": 150, "mul": 0.6, "knock": 0.0, "stun": 1.0}],
                                note="1초 멎은 동안 세 번 베고 1.48초에 세 칼 몫이 한꺼번에 갈라짐")

# ---- 대검 전직 가름꾼 천지 양단(줄 24m 3.0 + 0.4초 뒤 6.0)
SKY = {"t": 0.62, "shape": "line", "from": 0.5, "length": 24.0, "width": 3.0, "mul": 3.0, "knock": 0.4,
       "then": {"delay": 0.4, "shape": "line", "from": 0.5, "length": 24.0, "width": 3.4, "mul": 6.0, "knock": 1.6, "launch": 0.6,
                "break": 2.5, "look": "sky_rift"}}
S["berserker.gareuma", "a"] = P(patch={"strikes.0.turn": -12}, add=[dict(copy.deepcopy(SKY), t=0.78, turn=12)],
                                note="반대로 한 번 더 그어 두 틈이 엇갈림(±12°)")
RIFT = {"delay": 0.33, "shape": "line", "from": 0.5, "length": 27.6, "width": 2.8, "mul": 0.4, "knock": 0.0, "look": "rift_open"}
S["berserker.gareuma", "b"] = P(patch={"strikes.0.width": 2.4, "strikes.0.length": 27.6, "strikes.0.then.width": 2.8,
                                       "strikes.0.then.length": 27.6, "strikes.0.then.then": dict(RIFT, then=dict(RIFT, then=dict(RIFT)))},
                                note="좁고 길게, 틈이 1초 더 열려 0.33초마다 벰")
S["berserker.gareuma", "a2"] = P(size=1.29, add=[{"t": round(1.1 + 0.05 * k, 2), "shape": "circle", "at": round(0.5 + 31.0 * (k + 0.5) / 6, 2),
                                                 "radius": 1.8, "mul": 0.4, "knock": 0.3, "look": "sky_shard"} for k in range(6)],
                                 note="틈을 따라 허공 조각 여섯")
S["berserker.gareuma", "b2"] = P(patch={"strikes.0.then.then": {"delay": 1.0, "shape": "line", "from": 0.5, "length": 24.0, "width": 3.4,
                                                                "mul": 4.0, "knock": 1.0, "break": 1.5, "look": "rift_close"}},
                                 note="1초 뒤 틈이 닫히며 그 위를 한 번 더")

# ---- 길잡이 돌개(폭풍을 꿰는 살 2.6 + 끝 회오리 4 × 0.25, g1.3.294 시트 고침)
DOL = {"t": 0.42, "shape": "proj", "count": 1, "spread": 0, "speed": 17, "range": 16, "width": 4.0, "pierce": -1, "mul": 2.6,
       "knock": 2.4, "stun": 0.2, "side_knock": True, "style": "arrow_whirl",
       "hold": {"t": 1.0, "tick": 0.25, "r": 2.0, "mul": 0.25, "look": "whirl"}}
S["hunter.dolgae", "a"] = P(real=0.42, add=[dict(copy.deepcopy(DOL), turn=tr, width=2.0, knock=1.6,
                                      hold={"t": 0.5, "tick": 0.25, "r": 1.4, "mul": 0.25, "look": "whirl"}) for tr in (14.0, -14.0)],
                            note="작은 회오리 둘이 좌우 14°로")
S["hunter.dolgae", "b"] = P(patch={"strikes.0.width": 2.6, "strikes.0.range": 30, "strikes.0.speed": 24, "strikes.0.hold": {}},
                            note="끝에 머물지 않고 30m를 꿰뚫음")
S["hunter.dolgae", "a2"] = P(patch={"strikes.0.hold": {"t": 3.0, "tick": 0.25, "r": 2.4, "mul": 0.25, "look": "whirl_pillar"}})
S["hunter.dolgae", "b2"] = P(real=0.8, patch={"strikes.0.hold": {"t": 0.5, "tick": 0.25, "r": 2.4, "mul": 0.25, "end_mul": 1.0, "end_stun": 0.3,
                                                      "look": "whirl"},
                                    "strikes.0.back": True, "strikes.0.back_mul": 1.6},
                             note="끝에서 0.5초 갈고 터진 뒤 되돌아오며 다시 벰")

# ---- 길잡이 빗살(갈래바람 5 × 1.5)
S["hunter.bitsal", "a"] = P(real=0.75, patch={"strikes.0.count": 8, "strikes.0.spread": 70})
S["hunter.bitsal", "b"] = P(patch={"strikes.0.spread": 10, "strikes.0.pierce": 0})
S["hunter.bitsal", "a2"] = P(real=0.7, patch={"strikes.0.spread": 70, "time": 0.7, "cancel": 0.52},
                             add=[{"t": 0.44, "shape": "proj", "count": 5, "spread": 70, "speed": 34, "range": 15, "width": 0.55,
                                   "pierce": 0, "mul": 1.5, "knock": 1.6, "style": "arrow", "sweep": -1}])
S["hunter.bitsal", "b2"] = P(patch={"strikes.0.spread": 37,
                                    "strikes.0.on_hit_pop": {"delay": 0.6, "r": 1.6, "mul": 0.5, "look": "hive"}})

# ---- 길잡이 소나기(질풍 연사 0.62 × 7 + 창 1.0, g1.3.294 — 뒤 화살일수록 굵음)
def rapid(t, turn, width=0.5, mul=0.62, **kw):
    s = {"t": t, "shape": "proj", "count": 1, "spread": 0, "turn": turn, "speed": 44, "range": 15, "width": width,
         "pierce": 0, "mul": mul, "knock": 0.12, "style": "arrow_rapid"}
    s.update(kw)
    return s


SPEAR = {"t": 1.133, "shape": "proj", "count": 1, "spread": 0, "turn": 0.0, "speed": 56, "range": 15, "width": 1.6, "pierce": -1,
         "mul": 1.0, "knock": 1.2, "stun": 0.2, "style": "arrow_spear"}
SWEEP = [-30, -24, -18, -12, -6, 0, 6, 12, 18, 24, 30]
S["hunter.sonagi", "a"] = P(real=0.6, patch={"strikes": [rapid(round(0.2 + 0.09 * i, 3), float(tr), round(0.5 + 0.05 * i, 2)) for i, tr in enumerate(SWEEP)] +
                                   [dict(SPEAR, t=1.2)],
                                   "time": 1.36, "cancel": 1.28},
                            note="열한 발이 왼쪽에서 오른쪽으로 앞 60°를 훑고 창")
S["hunter.sonagi", "b"] = P(patch={"strikes": [rapid(round(0.2 + 0.105 * i, 3), 0.0, round(0.5 + 0.06 * i, 2), seek=True, turn_rate=10.0)
                                               for i in range(9)] + [dict(SPEAR, t=1.15, seek=True, turn_rate=10.0)]},
                            note="열 발이 모두 표식 적(없으면 커서 곁 적)을 쫓음")
S["hunter.sonagi", "a2"] = P(defs={"walk_k": 0.6},
                             patch={"strikes": [rapid(round(0.2 + 0.12 * i, 3), [0.0, -4.0, 3.0, -2.0, 4.0][i % 5], round(0.5 + 0.05 * i, 2))
                                                for i in range(15)] + [dict(SPEAR, t=2.0)],
                                    "time": 2.15, "cancel": 2.05},
                             note="걸으면서 열다섯 발 + 창")
S["hunter.sonagi", "b2"] = P(patch={"strikes.7.width": 2.2,
                                    "strikes.7.on_hit_pop": {"delay": 0.3, "r": 2.8, "mul": 1.8, "first": True, "knock": 1.2, "look": "spout"}},
                             note="창이 처음 맞힌 자리에서 용오름처럼 한 번 터짐")

# ---- 길잡이 봉화(1.6 + 빛 장판)
S["hunter.hwae", "a"] = P(size=1.4, patch={"strikes.1.time": 10.0, "strikes.1.rune_ps": 0.6, "strikes.0.radius": 2.2})
S["hunter.hwae", "b"] = P(size=0.8, patch={"strikes.0.radius": 3.4, "strikes.0.mul": 2.6, "strikes.0.knock": 1.4,
                                            "strikes.1.time": 5.0})
S["hunter.hwae", "a2"] = P(patch={"strikes.1.time": 11.0, "strikes.1.r": 6.0},
                           add=[{"t": 0.34, "shape": "zone", "kind": "flare", "aim": True, "side": 4.5, "r": 3.5, "time": 11.0,
                                 "light": True, "vuln": 0.15, "slow": 0.25, "small": True},
                                {"t": 0.34, "shape": "zone", "kind": "flare", "aim": True, "side": -4.5, "r": 3.5, "time": 11.0,
                                 "light": True, "vuln": 0.15, "slow": 0.25, "small": True}],
                           defs={"after": [{"t": 1.0, "every": 1.0, "n": 10, "at": "aim",
                                           "p": {"shape": "line", "from": -4.5, "length": 4.5, "width": 1.2, "mul": 0.15,
                                                 "side_dir": True, "look": "flare_link"}}],
                                "kill_rune": 10.0})
S["hunter.hwae", "b2"] = P(size=1.1, defs={"after": [
    {"t": 0.8 + 0.5 * i, "at": "aim", "off": [round(3.0 * math.cos(i * 1.047 + 0.5), 2), round(3.0 * math.sin(i * 1.047 + 0.5), 2)],
     "p": {"shape": "circle", "radius": 1.6, "mul": 0.6, "knock": 0.6, "look": "star_fall"}} for i in range(6)] +
    [{"t": 8.0, "at": "aim", "p": {"shape": "circle", "radius": 6.0, "mul": 1.5, "knock": 1.6, "launch": 0.6, "look": "flare_burst"}}]})

# ---- 길잡이 덫(바람 묶는 진 3.6, g1.3.294)
KNOT = {"t": 0.3, "shape": "zone", "kind": "trap", "aim": True, "r": 2.0, "time": 15.0, "arm": 0.4, "max": 9, "light": True,
        "snap": {"radius": 4.0, "mul": 3.6, "root": 2.2, "knock": 0.0, "flare_pop": True}}
S["hunter.deot", "a"] = P(patch={"strikes.0.max": 9, "strikes.0.chain": True},
                          add=[dict(copy.deepcopy(KNOT), side=3.0, chain=True), dict(copy.deepcopy(KNOT), side=-3.0, chain=True)],
                          note="문양 셋을 나란히 — 하나가 터지면 사슬로 이어진 문양이 차례로 터짐")
S["hunter.deot", "b"] = P(size=1.5, patch={"strikes.0.max": 1, "strikes.0.snap.root_heavy": True}, note="하나만, 정예도 온전히 묶음")
S["hunter.deot", "a2"] = P(patch={"strikes.0.snap.linger": {"t": 3.0, "tick": 0.4, "r": 3.0, "mul": 0.25, "look": "wind_cage"}})
S["hunter.deot", "b2"] = P(patch={"strikes.0.snap.launch": 1.2,
                                  "strikes.0.snap.then": {"delay": 0.6, "shape": "circle", "radius": 4.0, "mul": 2.4, "knock": 0.6,
                                                          "stun": 0.3, "look": "sky_knot"}},
                           note="띄운 뒤 0.6초에 빛 화살 하나가 그 자리를 꿰뚫음")

# ---- 길잡이 물수제비(연쇄 번개살 3.6 × 일곱 번 뜀 + 번개 줄, g1.3.294)
S["hunter.mulsujebi", "a"] = P(patch={"strikes.0.split_hop": 3})
S["hunter.mulsujebi", "b"] = P(patch={"strikes.0.bounce": 4, "strikes.0.bounce_mul": 1.25, "strikes.0.width": 1.0})
S["hunter.mulsujebi", "a2"] = P(patch={"strikes.0.trail_z": {"every": 1.2, "r": 1.2, "t": 3.0, "tick": 0.5, "mul": 0.2, "slow": 0.35,
                                                             "kind": "bolt_net"}})
S["hunter.mulsujebi", "b2"] = P(patch={"strikes.0.retrace": 0.6, "strikes.0.retrace_step": 0.0}, note="되짚는 벼락이 한꺼번에")

# ---- 길잡이 매눈(하늘눈의 일격 8.0 한 발)
S["hunter.maenun", "a"] = P(real=1.13, defs={"recast": {"n": 1, "window": 3.0}}, t_extra=8.0, note="3초 안에 한 번 더(룬빛 안 씀)")
S["hunter.maenun", "b"] = P(defs={"charge": {"at": 0.85, "max": 1.0, "k": 0.6}}, t_extra=8.0 * 0.6,
                            note="키를 누르고 있으면 최대 1초 더 당겨 피해 최대 1.6배")
S["hunter.maenun", "a2"] = P(real=0.82, patch={"strikes.0.sky_rain": {"n": 6, "r": 1.6, "mul": 2.0, "delay": 0.3, "step": 0.08, "look": "sky_arrow"}},
                             note="지나온 줄에 하늘 살 여섯(한 적은 하나만 맞음)")
S["hunter.maenun", "b2"] = P(defs={"execute": {"below": 0.3, "k": 3.0}}, note="생명 30% 아래 적은 세 배")

# ---- 길잡이 자취(별의 추격자 2.6 × 열둘, 한 적에 셋까지)
S["hunter.jachwi", "a"] = P(patch={"strikes.0.count": 20, "strikes.0.spread": 200, "strikes.0.range": 40,
                                   "strikes.0.seek_spread": {"r": 22.0, "mark": 3, "max": 3}})
S["hunter.jachwi", "b"] = P(real=0.48, patch={"strikes.0.turn_rate": 14.0, "strikes.0.seek_spread": {"r": 15.0, "one": True}}, note="열둘이 모두 한 적에게")
S["hunter.jachwi", "a2"] = P(patch={"strikes.0.kill_seek": 2}, note="쓰러뜨려야 다음 적을 찾음 → 판정 합에 안 셈")
S["hunter.jachwi", "b2"] = P(patch={"strikes.0.on_hit_pop": {"sync": 2.4, "r": 2.0, "mul": 1.2, "knock": 0.6, "look": "star_grave"}},
                             note="화살이 다 꽂히면(늦어도 쓴 뒤 2.4초) 꽂힌 별이 모두 한꺼번에 터짐")


# ---- 점등사 된서리(서리 각인: 2.2 + 문자 터짐) · 잉걸(잿불 각인: 불탐 틱 + 문자 터짐) — 점등사 다른 몸 기술 여섯은 무기 표 뒤
S["mage.doenseori", "a"] = P(size=1.4, patch={"strikes.1.burst": {"field": {"kind": "frost_field", "r": 4.0, "time": 3.0, "slow": 0.5}}})
S["mage.doenseori", "b"] = P(real=0.85, size=0.85, patch={"strikes.1.burst": {"spike": {"radius": 1.4, "mul": 1.6, "launch": 1.0}}})
S["mage.doenseori", "a2"] = P(size=1.3, patch={"strikes.1.time": 11.0, "strikes.1.max_add": 2, "strikes.1.burst": {"chain_r": 9.0}})
S["mage.doenseori", "b2"] = P(size=1.2, patch={"strikes.1.burst": {"ring": {"n": 6, "r": 3.4, "t": 1.0, "radius": 3.8, "mul": 1.2}}})
S["mage.ingeol", "a"] = P(patch={"strikes.0.burn": 6.0, "strikes.0.time": 10.0, "strikes.0.grow": 0.4})
S["mage.ingeol", "b"] = P(patch={"strikes.0.burn": 2.0, "strikes.0.time": 2.2, "strikes.0.auto_burst": True})
S["mage.ingeol", "a2"] = P(patch={"strikes.0.time": 11.0, "strikes.0.max_add": 1,
                                  "strikes.0.link_fire": {"tick": 0.5, "mul": 0.3, "width": 1.4, "range": 12.0}})
S["mage.ingeol", "b2"] = P(size=1.2, patch={"strikes.0.burst": {"pillar": {"t": 2.0, "tick": 0.25, "r": 2.2, "mul": 0.3}}})



# ------------------------------------------------------------------ 룬 변화(계열) 줄: 시트 글을 읽어 정한 덧칸


# ---- 활 전직(g1.3.297): 별잡이 샛별 저격·하늘을 매는 시위, 빗발꾼 광휘의 비·멸망의 화살비 — 동작·이펙트 빌림(연출 전)
S["hunter.saetbyeol", "a"] = P(patch={"strikes.0.count": 3, "strikes.0.spread": 8}, note="별 셋이 8° 안에 나란히 — 저마다 가장 단단한 적에게서 터짐")
S["hunter.saetbyeol", "b"] = P(patch={"strikes.0.far_k": 1.0, "strikes.0.grow_w": 4.0, "strikes.0.star.radius": 5.0}, t_extra=0.5,
                               note="멀수록 커지는 힘 두 배(끝에서 피해 2배·너비 5배), 터짐 5m — t_extra = 별 피해 2.0 × 늘어난 0.5 × 가운데 거리 반(evo_bot 3·6m 1.15배 → 맞춤)")
S["hunter.saetbyeol", "a2"] = P(patch={"strikes.0.trail_z": {"every": 3.0, "r": 1.6, "t": 3.0, "tick": 0.5, "mul": 0.15, "kind": "star_river"}},
                                note="별빛 강은 3m마다 둘레 1.6m(겹치면 한 적이 여러 번 타서 evo_bot 1.65~1.83배였음)")
S["hunter.saetbyeol", "b2"] = P(patch={"strikes.0.star.then": {"delay": 0.6, "shape": "circle", "radius": 7.0, "mul": 4.0, "knock": 2.6,
                                                                 "stun": 0.6, "break": 2.0, "look": "supernova"}},
                                note="터진 별이 0.6초 뒤 둘레 7m로 다시 터짐")
S["hunter.oejul", "a"] = P(patch={"strikes.0.strings.n": 14, "strikes.0.strings.gap": 2.0}, note="줄 열넷 2m 사이 — 덮는 너비 20.8 → 28m")
S["hunter.oejul", "b"] = P(patch={"strikes.0.strings.n": 4, "strikes.0.strings.gap": 3.6, "strikes.0.strings.width": 3.0,
                                  "strikes.0.strings.snap.mul": 8.0}, note="굵은 줄 넷(3m) 3.6m 사이 — 덮는 너비 20.8 → 14.4m, 겨눈 줄 가운데도 닿음")
S["hunter.oejul", "a2"] = P(patch={"strikes.0.strings.auto": 1.0}, note="쏘지 않아도 1초마다 저절로 떨림(쏠 때 떨림 여덟과 따로)")
S["hunter.oejul", "b2"] = P(patch={"strikes.0.strings.snap.mul": 0.0,
                                   "strikes.0.strings.final": {"speed": 45, "range": 34, "width": 6.0, "pierce": -1, "mul": 7.0, "knock": 3.0,
                                                               "stun": 0.6, "style": "arrow_hawk"}},
                            note="튕기는 대신 줄 끝에서 너비 6m 화살 하나가 줄을 따라 34m를 꿰뚫음")
S["hunter.yeoubi", "a"] = P(size=1.15, patch={"strikes.0.time": 5.0, "strikes.0.burn": 5.0})
S["hunter.yeoubi", "b"] = P(size=0.6, patch={"strikes.0.tick": 0.125})
S["hunter.yeoubi", "a2"] = P(size=0.7, patch={"strikes.0.count": 3, "strikes.0.chase": "enemy", "strikes.0.chase_v": 9.0},
                             note="빛기둥 셋이 저마다 다른 적을 따라감(적이 하나면 셋 모두 그 적)")
S["hunter.yeoubi", "b2"] = P(patch={"strikes.0.end_zone": {"kind": "sky_gate", "r": 7.0, "time": 1.0, "tick": 0.2, "mul": 0.6, "light": True}})
S["hunter.eoksu", "a"] = P(patch={"strikes.1.wave.n": 3}, note="물결 셋이 0.6초 사이로 — 기둥 화살은 마지막 물결 뒤")
S["hunter.eoksu", "b"] = P(patch={"strikes.1.pillars.n": 12})
S["hunter.eoksu", "a2"] = P(patch={"strikes.1.linger": {"kind": "storm_rain", "r": 16.0, "time": 3.0, "tick": 0.5, "mul": 0.25, "delay": 2.4}},
                           note="물결이 지난 뒤 둘레 16m에 3초 더 비")
S["hunter.eoksu", "b2"] = P(patch={"strikes.1.final": {"delay": 3.4, "r": 16.0, "radius": 7.0, "mul": 6.0, "knock": 3.0, "stun": 0.8,
                                                       "break": 4.0, "look": "sky_fall"}},
                            note="기둥 화살 뒤 가장 센 적 하나에 둘레 7m 화살")

F = {}   # (직업.기술, 계열) → 덧칸
F["berserker.hoeri", "bolt"] = {"every": 4, "n": 3}
F["berserker.hoeri", "shadow"] = {"at": "self"}
F["berserker.hoeri", "frost"] = {"need": 0}
F["berserker.gareum", "ember"] = {"at": "cone", "time": 2.0}
F["berserker.gareum", "blade"] = {"at": "strikes"}
F["berserker.gareum", "frost"] = {"dur": 1.2}
F["berserker.gareum", "bolt"] = {"at": "top3", "n": 3}
F["berserker.gareum", "shadow"] = {"delay": 2.0}
F["berserker.neoseol", "ember"] = {"at": "strikes", "time": 3.0}
F["berserker.neoseol", "bolt"] = {"at": "strikes"}
F["berserker.neoseol", "shadow"] = {"at": "strikes"}
F["berserker.chidaleum", "ember"] = {"time": 3.0}
F["berserker.chidaleum", "blade"] = {"delay": 0.4, "at": "hit_list"}
F["berserker.chidaleum", "frost"] = {"time": 3.0}
F["berserker.chidaleum", "bolt"] = {"at": "self"}
F["berserker.chidaleum", "shadow"] = {"at": "path"}
F["berserker.paengi", "ember"] = {"time": 2.0}
F["berserker.paengi", "frost"] = {"at": "turn"}
F["berserker.paengi", "bolt"] = {"n": 2}
F["berserker.paengi", "shadow"] = {"at": "mirror"}
F["berserker.kalbaram", "ember"] = {}
F["berserker.kalbaram", "blade"] = {"n": 3}
F["berserker.kalbaram", "frost"] = {"need": 3, "slow": 0.3}
F["berserker.kalbaram", "bolt"] = {"at": "each"}
F["berserker.kalbaram", "shadow"] = {"dur": 3.0}
F["berserker.me", "ember"] = {"time": 3.0}
F["berserker.me", "blade"] = {"n": 8}
F["berserker.me", "frost"] = {"break_k": 1.5}
F["berserker.me", "bolt"] = {}
F["berserker.me", "shadow"] = {"time": 4.0}
F["berserker.dorikkae", "ember"] = {"from_i": 3, "when": "hit"}
F["berserker.dorikkae", "frost"] = {"slow": 0.25}
# 대검 전직(g1.3.289): 제단은 주 장판이 효과를 냄(main_zone) · 서리는 제단이 꺼질 때(zone_end) · 칼날은 박기와 기둥마다
F["berserker.hwatotbul", "ember"] = {"at": "main_zone"}
F["berserker.hwatotbul", "blade"] = {"at": "strikes", "n": 4}
F["berserker.hwatotbul", "frost"] = {"at": "zone_end"}
F["berserker.hwatotbul", "bolt"] = {"at": "main_zone", "every_s": 1.0, "n": 3}
F["berserker.hwatotbul", "shadow"] = {"at": "main_zone"}
F["berserker.deulbul", "blade"] = {"at": "srcs"}
F["berserker.deulbul", "frost"] = {"when": "hit"}
F["berserker.deulbul", "bolt"] = {"at": "pillars"}
F["berserker.deulbul", "shadow"] = {"r": 4.0}
F["berserker.hankal", "blade"] = {"when": "last"}
F["berserker.gareuma", "ember"] = {"at": "along", "pts": 5}
F["berserker.gareuma", "blade"] = {"at": "along", "pts": 4, "n": 4}
F["berserker.gareuma", "frost"] = {"at": "along", "pts": 4}
F["berserker.gareuma", "bolt"] = {"at": "along", "pts": 3}
F["berserker.gareuma", "shadow"] = {"at": "along", "pts": 5, "r": 2.0}
F["berserker.dorikkae", "bolt"] = {"every": 2, "n": 1}
F["berserker.dorikkae", "shadow"] = {"at": "last_strike"}
F["hunter.dolgae", "ember"] = {"when": "zone", "time": 2.5}   # 시트 hit — 「지난 길이 탄다」라 지나온 길 장판
F["hunter.dolgae", "blade"] = {"n": 2}
F["hunter.dolgae", "frost"] = {"r": 2.4}
F["hunter.dolgae", "bolt"] = {"n": 2}
F["hunter.dolgae", "shadow"] = {"dur": 3.0}
F["hunter.sonagi", "frost"] = {"need": 8, "slow_step": 0.08}
F["hunter.sonagi", "bolt"] = {"every": 3, "n": 2}
F["hunter.sonagi", "shadow"] = {"delay": 0.8}
F["hunter.deot", "ember"] = {"time": 3.0}
F["hunter.deot", "blade"] = {"n": 6}
F["hunter.deot", "bolt"] = {"n": 3}
F["hunter.mulsujebi", "ember"] = {"time": 1.0}
F["hunter.mulsujebi", "bolt"] = {"n": 1}
F["hunter.mulsujebi", "shadow"] = {"delay": 0.5}
F["hunter.maenun", "bolt"] = {"at": "first"}
F["hunter.jachwi", "blade"] = {"marked": True}
F["hunter.jachwi", "frost"] = {"need": 3}
F["hunter.jachwi", "bolt"] = {"n": 2}
F["hunter.jachwi", "shadow"] = {"delay": 0.6}
F["hunter.saetbyeol", "blade"] = {"n": 4}
F["hunter.yeoubi", "frost"] = {"stay": 2.0}
F["hunter.yeoubi", "bolt"] = {"every_s": 1.0}
F["hunter.eoksu", "blade"] = {"at": "pillars"}
F["hunter.eoksu", "frost"] = {"need": 2}
F["hunter.bitsal", "ember"] = {"at": "proj_outer", "time": 2.5}
F["hunter.bitsal", "frost"] = {"need": 3}
F["hunter.bitsal", "shadow"] = {"delay": 0.5}
F["hunter.hwae", "ember"] = {}
F["hunter.hwae", "blade"] = {}
F["hunter.hwae", "frost"] = {"stay": 3.0, "slow": 0.2}
F["hunter.hwae", "bolt"] = {"every_s": 2.0}
F["hunter.hwae", "shadow"] = {}
F["mage.doenseori", "ember"] = {}
F["mage.doenseori", "blade"] = {"n": 6}
F["mage.doenseori", "frost"] = {"dur": 1.6}
F["mage.doenseori", "shadow"] = {"dur": 3.0}
F["mage.ingeol", "blade"] = {"every_s": 1.0}
F["mage.ingeol", "ember"] = {"same_spot": True}


# ------------------------------------------------------------------ 짓기

def speed_of(anim):
    if anim.startswith("speed:"):
        return round(float(anim.split(":")[1]) - 1.0, 3)
    return 0.0


def build_evo(sid, base, rows):
    t0 = strike_sum(base)
    out = {}
    for key in ("a", "b", "a2", "b2"):
        r = rows[key]
        spec = S.get((sid, key), {})
        new = form(base, spec)
        t1 = strike_sum(new) + extra_sum(new, spec)
        t1 *= spec.get("real", 1.0)   # 갈라져 나가는 진화: 한 적이 실제로 맞는 몫(tests/evo_bot.gd로 잰 값)
        mul = num(r["mul"], 1.0)
        hit_k = round(mul * t0 / t1, 3) if t1 > 0 else mul
        e = {"branch": key[0], "rank": 3 if len(key) == 1 else 5, "name": r["name"], "text": r["text"],
             "mul": mul, "cd_mul": num(r["cd_mul"], 1.0), "cost_add": num(r["cost_add"]), "r_mul": num(r["r_mul"], 1.0),
             "count_add": int(num(r["count_add"])), "time": num(r["time"]), "lumen": num(r["lumen"]),
             "mech": r["mech"], "anim": r["anim"], "fx": r["fx"],
             "hit_k": hit_k, "sum0": round(t0, 3), "sum1": round(t1, 3)}
        sp = speed_of(r["anim"])
        if sp != 0.0:
            e["speed"] = sp
        if spec.get("size", 1.0) != 1.0:
            e["size"] = spec["size"]
        for k2 in ("patch", "add", "defs"):
            if spec.get(k2):
                e["def" if k2 == "defs" else k2] = spec[k2]
        if spec.get("note"):
            e["note"] = spec["note"]
        out[key] = e
    return out


def build_fam(sid, rows):
    out = {}
    for fam in ("ember", "blade", "frost", "bolt", "shadow"):
        r = rows[fam]
        e = {"name": r["name"], "text": r["text"], "when": r["when"], "eff": EFF_NAME.get(r["eff"], r["eff"]),
             "v": num(r["v"]), "unit": r["unit"]}
        if r["r"].strip() != "":
            e["r"] = num(r["r"])
        e.update(F.get((sid, fam), {}))
        out[fam] = e
    return out


def main():
    raw = open(BAL, encoding="utf-8").read()
    bal = json.loads(raw)
    assert dump(bal, raw) == raw, "balance.json 꼴이 bdump와 다름"
    global GLYPH_BURST
    GLYPH_BURST = float(bal["classes"]["mage"].get("glyph", {}).get("burst_mul", 2.4))
    src = parse_source()
    n_evo = n_fam = 0
    for sid, rows in src.items():
        cid, art = sid.split(".")
        arts = bal["classes"].get(cid, {}).get("arts", {})
        if art not in arts:
            print("건너뜀(게임에 아직 없음):", sid)
            continue
        base = {k: v for k, v in arts[art].items() if k not in ("evo", "fam")}
        arts[art]["evo"] = build_evo(sid, base, rows["evo"])
        arts[art]["fam"] = build_fam(sid, rows["fam"])
        n_evo += 4
        n_fam += 5
        for key, e in arts[art]["evo"].items():
            print(f"{sid:22s} {key:2s} {e['name']:10s} 배 {e['mul']:.2f}  합 {e['sum0']:.2f}→{e['sum1']:.2f}  한 대 {e['hit_k']:.3f}")
    # 칼날 돌(시트 03 룬변형 19행, 기획서 스레드 12-22 더함) — 17번째 룬 변형
    mods = bal["mods"]
    if "blade" not in mods:
        items = list(mods.items())
        at = [k for k, _ in items].index("shadow") + 1
        items.insert(at, ("blade", {"group": "elem", "name": "칼날", "how": "한 번 더 베인다", "val_name": "다시 베는 피해 비율",
                                    "min": 0.12, "max": 0.25, "steps": 5, "unit": "비율", "from_lv": 7, "weight": 9,
                                    "text": "반 박자 뒤 {값}로 한 번 더 베임"}))
        bal["mods"] = dict(items)
        bal["mods"]["_note"] = bal["mods"]["_note"].replace("룬 변형 돌 16종", "룬 변형 돌 17종(칼날은 12-22 더함)")
    open(BAL, "w", encoding="utf-8").write(dump(bal, raw))
    print("진화", n_evo, "룬 변화", n_fam)


if __name__ == "__main__":
    main()
