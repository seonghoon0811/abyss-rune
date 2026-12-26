"""새 무기 아홉의 진화 스펙 — evo_import.py가 S·F에 더한다(g1.3.326 검과 방패부터).

줄 원본 = 시트 02 「기술_진화」·「기술_룬변화」의 그 무기 줄(evo_source.txt의 @berserker.<기술> 묶음으로 옮김).
스펙 꼴은 evo_import.py 머리말과 같다: size 크기 · patch 고쳐 쓰기 · add 판정 덧붙이기 · defs 기술 칸(strikes를 통째로 바꿀 수도) ·
real 한 적이 실제로 맞는 몫 · t_extra strikes 밖에서 생기는 판정 합(다시 쓰기·남는 길·고리).
둘째 단(a2·b2)은 첫 단(a·b)을 대신하므로 첫 단의 바뀜을 품는다.
"""


def _line(t, mul, length=6.0, width=2.4, knock=0.9, frm=0.3, **kw):
    d = {"t": t, "shape": "line", "from": frm, "length": length, "width": width, "mul": mul, "knock": knock}
    d.update(kw)
    return d


def _gates(n, r, t0, dt, mul=0.25):
    import math
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        out.append({"t": round(t0 + dt * i, 3), "shape": "circle", "at": round(r * math.cos(a), 2), "side": round(r * math.sin(a), 2),
                    "radius": 2.0, "mul": mul, "knock": 0.6, "look": "gate"})
    return out


# (기술, 갈래) → real. evo_bot(seeds 2)으로 잰 뒤 채움(스펙에 적은 real을 덮음, 12-23 g1.3.326).
# 셈: 적 하나(3m)·무리 둘 다 시트 배의 0.95 아래면 큰 쪽이 시트 배가 되게 낮추고, 둘 다 1.25배 위면 둘의 기하 평균이 시트 배가 되게 올림.
REAL_SNS = {
    ("dolpalmae", "a"): 0.714,    # 적이 여섯보다 적으면 늘어난 튕김이 갈 데가 없음(잰 배 0.71·0.71)
    ("dolpalmae", "b"): 1.574,    # 박혀 가는 몫이 한 적에 다 들어감(1.76·1.27)
    ("dolpalmae", "b2"): 2.99,    # 받아 찍기가 가까운 적에 다 들어감(4.63·3.90)
    ("doechigi", "a2"): 0.741,    # 두 번 막아도 조각은 한두 개만 맞음(1.00·0.88, --block)
    ("barammaki", "b2"): 0.646,   # 넘어뜨림은 벽 앞 너비 6m(1.29·1.42·1.26·1.93, --shoot) + 갈래 맞춤 0.94(g1.3.330) → 1.33·1.47·1.31·2.02
    ("songgot", "a"): 0.878,      # 아홉 칼 가운데 한 적에 셋 남짓(0.79·0.78)
    ("dadeumi", "a2"): 0.852,     # 작은 방패 둘은 앞쪽이라 가까운 적은 하나만(1.15·0.97)
    ("doldam", "a2"): 0.39,       # 여덟 쪽이 가까이서 겹침(2.11·1.72, --block)
    ("doldam", "b2"): 1.127,      # 되쏘기 넷 가운데 한 적에 둘 남짓(1.17·0.94, --block)
    ("bitjang", "a"): 0.867,      # 넓어진 문 열둘은 한 적에 하나(0.78·0.78)
    ("bitjang", "a2"): 0.944,     # (1.34·1.26)
    ("bitgil", "b"): 0.878,       # 빨라지면 스치는 수가 줆(1.01·0.73)
    ("mulkko", "a"): 0.6,         # 늘어난 두 마디는 다른 적 몫(0.60·0.42)
    ("mulkko", "a2"): 0.625,      # (0.80·0.79)
    ("mulkko", "b2"): 0.667,      # (0.55·1.08)
    # g1.3.330 밸런스 12-23: 한 점·심장 꿰기는 잰 배를 1.35·1.65로(시트 배도 그 값), 갈라진 원반은 1.5배
    ("songgot", "b"): 1.548,      # 칼이 한 적에 다 모임(3m 2.09 → 1.35)
    ("songgot", "b2"): 1.535,     # (3m 2.53 → 1.65)
    ("dolpalmae", "a2"): 0.667,   # 1.5배(적 하나 0.58·흩어진 무리 0.76이 첫 단보다 약함)
    ("barammaki", "a2"): 0.579,   # 밀고 가며 치는 벽(0.72·0.65·0.80·1.17, --shoot) + 갈래 맞춤 1.08 → 벽이 몸을 막게 한 뒤 잼 1.42·1.30·1.39·2.09
    ("bitjang", "b2"): 0.943,     # 좁힌 감옥(1.53·1.45·1.66·1.15)
    ("mulkko", "b"): 2.866,       # 꿰뚫고 첫 적 세 번(3.62·-·3.00·1.94)
    ("mulkko", "b2"): 3.79,       # 겨눈 자리로 모이는 세 문(7.29·-·11.63·4.19)
}


def add_sns(S, F, P):
    B = "berserker."

    # ---- 성광 연격(부채꼴 파도 넷: 0.826 × 3 + 1.652 = 4.13)
    k = B + "hwimori"
    wide = {"strikes.0.angle": 200, "strikes.1.angle": 200, "strikes.2.angle": 200, "strikes.3.angle": 240}
    S[k, "a"] = P(size=1.1, patch=wide)
    S[k, "b"] = P(patch={"strikes.0": _line(0.22, 0.826), "strikes.1": _line(0.6, 0.826), "strikes.2": _line(0.98, 0.826),
                         "strikes.3": _line(1.36, 1.652, length=8.5, width=3.0, knock=1.6, stun=0.2)})
    S[k, "a2"] = P(size=1.1, patch=dict(wide, time=2.36, cancel=2.1),
                   add=[{"t": t, "shape": "cone", "length": 5.5, "angle": 200, "mul": 0.826, "knock": 0.7, "look": "wave_more"}
                        for t in (1.66, 1.9, 2.14)],
                   note="네 번째 뒤 저절로 이어지는 파도 셋(0.24초 사이)")
    S[k, "b2"] = P(defs={"strikes": [
        _line(0.22, 0.3, length=3.0, knock=0.2, look="wave_gather"), _line(0.6, 0.3, length=3.0, knock=0.2, look="wave_gather"),
        _line(0.98, 0.3, length=3.0, knock=0.2, look="wave_gather"),
        _line(1.36, 2.2, length=9.0, width=5.0, knock=2.2, frm=2.5, stun=0.4, look="tidal_wall"),
        {"t": 1.52, "shape": "circle", "at": 6.0, "radius": 3.0, "mul": 1.2, "knock": 1.0, "launch": 0.8, "look": "tidal_fall"}]},
        note="앞 셋은 작게 모이고(파도가 뭉침) 넷째가 너비 5m 성벽 파도 + 무너지는 자리 원(12-23 g1.3.330 좁힘 — 넓게는 a2 몫)")

    # ---- 파쇄 원반(튕김 5 × 0.5 + 받기 0.75 = 3.75)
    k = B + "dolpalmae"
    S[k, "a"] = P(patch={"strikes.0.bounce": 8, "strikes.0.bounce_r": 12.0})
    grind = {"on_hit": True, "t": 1.0, "tick": 0.2, "r": 1.8, "mul": 0.3, "look": "grind"}
    S[k, "b"] = P(patch={"strikes.0.bounce": 0, "strikes.0.hold": grind}, note="첫 적에 박혀 1초(0.2초마다) 갈고 돌아와 받기")
    S[k, "a2"] = P(patch={"strikes.0.bounce": 8, "strikes.0.bounce_r": 12.0,
                          "strikes.0.hop_pop": {"r": 2.2, "mul": 0.3, "look": "split_disc"}},
                   note="튈 때마다 갈라져 나온 빛 원반이 그 둘레를 침")
    S[k, "b2"] = P(patch={"strikes.0.bounce": 0, "strikes.0.hold": grind,
                          "strikes.0.catch": {"r": 4.5, "mul": 2.2, "knock": 1.5, "launch": 0.6, "stun": 0.4, "look": "catch_slam"}},
                   note="받는 순간 그대로 내리찍기(둘레 4.5m)")

    # ---- 반격의 섬광(막고 되베기 3.3)
    k = B + "doechigi"
    S[k, "a"] = P(size=1.1, patch={"strikes.0.angle": 360})
    S[k, "b"] = P(real=1.3, patch={"strikes.0.per_block": 0.15, "strikes.0.block_cap": 4},
                  note="막은 만큼(한 번 +15%, 넷까지) — 두 번 막을 때 시트 1.3배가 되게 real 1.3")
    shards = {"t": 0.52, "shape": "proj", "count": 6, "spread": 70, "speed": 22.0, "range": 9.0, "width": 1.2, "pierce": 0,
              "mul": 0.35, "knock": 0.4, "style": "light_shard", "need_block": True}
    S[k, "a2"] = P(size=1.1, patch={"strikes.0.angle": 360}, add=[shards], note="막은 것이 있을 때만 조각 여섯")
    cut = {"shape": "cone", "length": 7.0, "angle": 180, "mul": 3.3, "knock": 0.6, "no_block": {"length": 3.5},
           "per_block": 0.15, "block_cap": 4}
    S[k, "b2"] = P(real=1.3, patch={"strikes.0.per_block": 0.15, "strikes.0.block_cap": 4, "strikes.0.stun": 1.0,
                                    "strikes.0.knock": 0.0, "time": 1.0, "cancel": 0.9},
                   add=[dict(cut, t=0.62, knock=0.0), dict(cut, t=0.76, knock=1.4)],
                   note="첫 칼이 1초 멎게 하고(밀지 않음) 두 번 더, 마지막에 밀어냄")

    # ---- 성문 돌진(길 0.85 + 끝 2.0 = 2.85)
    k = B + "milmul"
    S[k, "a"] = P(patch={"strikes.0.width": 7.5, "strikes.1.radius": 4.0})
    wedge = {"t": 0.56, "shape": "line", "from": 0.0, "length": 7.0, "width": 2.4, "mul": 2.0, "knock": 2.4, "stun": 0.3}
    S[k, "b"] = P(patch={"strikes.0.width": 3.0, "strikes.1": wedge})
    S[k, "a2"] = P(patch={"strikes.0.width": 7.5, "strikes.1.radius": 4.0},
                   defs={"after": [{"t": 2.5 + 0.2 * j, "at": "self", "off": [2.25 * (j + 1), 0.0],
                                    "p": {"shape": "circle", "radius": 2.6, "mul": 0.5, "knock": 1.0, "launch": 0.4, "look": "gate_left"}}
                                   for j in range(3)]},
                   note="달린 길(쓴 자리에서 2.25·4.5·6.75m)에 문 셋, 2초 뒤부터 차례로")
    S[k, "b2"] = P(patch={"strikes.0.width": 3.0, "strikes.1": wedge, "time": 1.2, "cancel": 1.1},
                   defs={"hop": {"from": 0.58, "to": 0.88, "dist": 4.0}, "iframe": 0.9},
                   add=[{"t": 0.92, "shape": "circle", "radius": 4.0, "mul": 3.0, "knock": 2.0, "stun": 0.5, "launch": 0.5,
                         "look": "gate_slam"}],
                   note="끝에서 4m 더 뛰어올라 내리찍기")

    # ---- 천벽(세우기 0.75 + 쏟아짐 0.9 × 3 = 3.45)
    k = B + "barammaki"
    plant = {"t": 0.45, "shape": "cone", "length": 4.8, "angle": 200, "mul": 0.75, "knock": 1.6}
    arc = {"strikes.0": plant, "strikes.1.off": [3.0, 0.0], "strikes.1.r": 4.5, "strikes.1.wall.arc": 180,
           "strikes.1.wall.arc_r": 4.5, "strikes.1.wall.shatter.angle": 100}
    S[k, "a"] = P(patch=arc, note="벽이 나를 감싼 반원(반지름 4.5m), 부서지면 그 자리에서 바깥으로")
    layer2 = {"t": 0.45, "shape": "zone", "kind": "wall", "off": [3.0, 0.0], "r": 4.0, "time": 4.0,
              "wall": {"w": 8.0, "n": 3, "gap": 0.3, "shatter": {"length": 7.0, "angle": 70, "mul": 0.9, "knock": 1.0}}}
    S[k, "b"] = P(add=[layer2], note="1.2m 뒤에 한 겹 더 — 치면 두 겹이 다 쏟아짐")
    S[k, "a2"] = P(patch=dict(arc, **{"strikes.1.drift": 3.0, "strikes.1.drift_m": 9.0, "strikes.1.tick": 0.5,
                                      "strikes.1.mul": 0.45, "strikes.1.knock": 0.0}),
                   note="벽이 3초 동안 9m 나아가며 앞에 닿은 적을 함께 밀고 가고 0.5초마다 벽 앞을 침(무거운 몸·막힌 땅에 걸리면 그 자리에 섬, 12-23 g1.3.330)")
    fall = {"time": 0.7, "cancel": 0.6, "strikes": [
        {"t": 0.3, "shape": "line", "from": 3.0, "length": 8.0, "width": 6.0, "mul": 3.0, "knock": 3.0, "stun": 0.5,
         "fell_walls": True, "look": "wall_fall"}]}
    S[k, "b2"] = P(add=[layer2], defs={"recast": {"n": 1, "window": 4.0, "final": fall}}, t_extra=3.0,
                   note="4초 안에 한 번 더 쓰면(룬빛 안 씀) 벽이 앞으로 넘어짐")

    # ---- 백광 천격(부채 찌르기 6 × 0.5 + 가운데 1.43 = 4.43)
    k = B + "songgot"
    nine = [_line(round(0.18 + 0.07 * i, 2), 0.5, length=8.0, width=1.6, knock=0.3, frm=0.6, turn=-48 + 12 * i) for i in range(9)]
    last = _line(0.85, 1.43, length=12.0, width=2.4, knock=1.2, frm=0.6, stun=0.25)
    S[k, "a"] = P(defs={"strikes": nine + [last]})
    one = {f"strikes.{i}.turn": 0 for i in range(6)}
    S[k, "b"] = P(patch=one, note="여섯 칼이 모두 가운데로")
    S[k, "a2"] = P(defs={"strikes": nine + [last] + [
        {"t": 0.75, "shape": "zone", "kind": "rune", "off": [4.5, 0.0], "r": 3.5, "time": 2.0, "tick": 0.5, "mul": 0.2,
         "look": "hanging_blades"}]}, note="찌른 칼들이 앞 4.5m에 2초 남아 0.5초마다")
    S[k, "b2"] = P(patch=dict(one, **{"strikes.6.then": {"delay": 0.3, "shape": "circle", "at": 8.0, "radius": 3.0, "mul": 2.0,
                                                         "knock": 1.0, "launch": 0.8, "look": "heart_burst"}}),
                   note="마지막 칼을 비틀어 8m 자리에서 터뜨림")

    # ---- 거인의 방패(내려찍기 5.7, 자국 3초)
    k = B + "dadeumi"
    S[k, "a"] = P(size=1.15, patch={"strikes.1.time": 4.0})
    edge = {"strikes.0.radius": 3.0, "strikes.0.break": 4.5, "strikes.1.r": 3.0}
    S[k, "b"] = P(patch=edge)
    S[k, "a2"] = P(size=1.15, patch={"strikes.1.time": 4.0, "time": 1.36, "cancel": 1.2},
                   add=[{"t": 0.86, "shape": "circle", "at": 4.5, "radius": 3.5, "mul": 1.5, "knock": 1.2, "stun": 0.3, "look": "small_shield"},
                        {"t": 1.06, "shape": "circle", "at": 8.5, "radius": 3.5, "mul": 1.5, "knock": 1.2, "stun": 0.3, "look": "small_shield"}])
    S[k, "b2"] = P(patch=edge, add=[{"t": 0.66, "shape": "zone", "kind": "press", "r": 3.0, "time": 1.0, "tick": 0.25, "mul": 0.2,
                                     "slow": 0.7, "end_hit": {"radius": 5.0, "mul": 2.0, "knock": 2.0, "launch": 0.6, "stun": 0.3,
                                                              "look": "shield_break"}}],
                   note="1초 동안 짓누르고(0.25초마다) 깨지며 둘레 5m")

    # ---- 백벽 검무(부채 5 × 0.62 + 닫힘 1.4 = 4.5)
    k = B + "moli"
    S[k, "a"] = P(size=1.25)
    narrow = {}
    for i in range(5):
        narrow.update({f"strikes.{i}.angle": 60, f"strikes.{i}.turn": 0, f"strikes.{i}.length": 7.0})
    S[k, "b"] = P(patch=narrow)
    S[k, "a2"] = P(size=1.25, add=[{"t": 0.9, "shape": "zone", "kind": "rune", "follow": True, "r": 3.5, "time": 3.0, "tick": 0.5,
                                    "mul": 0.25, "look": "plate_ring"}], note="끝난 뒤 판이 나를 따라 3초 더 돔")
    S[k, "b2"] = P(patch=dict(narrow, **{"strikes.5": {"t": 0.9, "shape": "circle", "aim": True, "radius": 3.5, "mul": 2.6,
                                                       "knock": 0.3, "stun": 0.6, "look": "fortress_close"}}),
                   defs={"aim": 7.0}, note="커서 자리(7m까지)의 적을 둘러싸고 닫힘")

    # ---- 불락의 성벽(앞 막기 1.2 + 쏘아 보냄 4.2, 막은 만큼 +20%)
    k = B + "doldam"
    ring = {"t": 0.8, "shape": "circle", "radius": 7.0, "mul": 4.2, "knock": 3.0, "stun": 0.5, "per_block": 0.2, "block_cap": 8}
    S[k, "a"] = P(patch={"guard_arc": 360, "strikes.0.angle": 360, "strikes.1": ring})
    S[k, "b"] = P(real=1.3, patch={"strikes.1.per_block": 0.4}, note="막을 때 +40%(두 배 빠르기) — 세 번 막을 때 시트 1.3배")
    piece = {"t": 0.8, "shape": "line", "from": 0.5, "length": 12.6, "width": 4.0, "mul": 4.2, "knock": 3.0, "stun": 0.5,
             "per_block": 0.2, "block_cap": 8}
    S[k, "a2"] = P(real=0.25, patch={"guard_arc": 360, "strikes.0.angle": 360, "strikes.1": dict(piece, turn=0)},
                   add=[dict(piece, turn=45 * j) for j in range(1, 8)], note="여덟 쪽(45°마다) — 한 적은 한 쪽")
    S[k, "b2"] = P(real=1.3, patch={"strikes.1.per_block": 0.4, "time": 1.8, "cancel": 1.7},
                   add=[{"t": t, "shape": "proj", "count": 2, "spread": 16, "speed": 24.0, "range": 12.0, "width": 1.4, "pierce": -1,
                         "mul": 0.4, "knock": 0.5, "style": "wall_shot"} for t in (0.95, 1.2, 1.45, 1.7)],
                   note="쏘아 보낸 뒤 1초 동안 되쏘기 넷(둘씩)")

    # ---- 봉쇄 성채(문 8 × 0.25 + 가둠 0.3 × 8 + 쓰러짐 2.35 = 6.75)
    k = B + "bitjang"

    def cage(r, tick):
        return {"t": 0.7, "shape": "zone", "kind": "cage", "r": r, "time": 4.0, "tick": tick, "mul": 0.3, "slow": 0.6,
                "end_hit": {"radius": r, "mul": 2.35, "knock": 1.5, "stun": 0.4}}
    S[k, "a"] = P(defs={"strikes": _gates(12, 10.0, 0.3, 0.035) + [cage(11.25, 0.5)]})
    S[k, "b"] = P(defs={"strikes": _gates(8, 4.0, 0.3, 0.05) + [cage(5.0, 0.25)]}, note="반지름 5m(문은 4m), 빛줄기 0.25초마다")
    S[k, "a2"] = P(defs={"strikes": _gates(12, 10.0, 0.3, 0.035) + [cage(11.25, 0.5)],
                         "after": [{"t": 1.7 + j, "at": "self", "p": {"shape": "circle", "radius": 3.5, "mul": 1.0, "knock": 0.5,
                                                                    "stun": 0.3, "look": "bar_fall"}} for j in range(3)]},
                   note="가둔 동안 1초마다 가운데로 문 하나")
    dark = dict(cage(5.0, 0.25), vuln=0.15)
    S[k, "b2"] = P(defs={"strikes": _gates(8, 4.0, 0.3, 0.05) + [dark],
                         "after": [{"t": 4.75, "at": "self", "p": {"shape": "circle", "radius": 2.5, "mul": 3.0, "knock": 1.0,
                                                                 "stun": 0.4, "look": "one_point"}}]},
                   note="안이 어스름(받는 피해 +15%), 끝에 한 점")

    # ---- 빛길 활강(스치면 0.6, 같은 적 0.8초마다 × 5 + 차 올림 2.4 = 5.4)
    k = B + "bitgil"
    road = {"kind": "rune", "r": 1.6, "time": 3.0, "tick": 0.5, "burn": 3.0, "mul": 0.1, "light": True, "every": 0.3}
    S[k, "a"] = P(size=1.15, defs={"trail": road}, t_extra=0.6, note="길(0.3초마다 반지름 1.6m)이 3초 남아 0.5초마다 0.1")
    S[k, "b"] = P(size=0.85, defs={"move_k": 2.6}, patch={"strikes.0.knock": 2.5, "strikes.0.launch": 1.4})
    S[k, "a2"] = P(size=1.15, defs={"trail": road, "loop": {"mul": 2.5, "close": 4.0, "min_len": 10.0}}, t_extra=0.6,
                   note="달린 길이 10m 넘게 돌아 처음 자리 4m 안으로 오면 그 고리 안이 터짐(2.5) — 고리를 그려야 나므로 합에서 뺌")
    S[k, "b2"] = P(size=0.85, defs={"move_k": 2.6},
                   patch={"strikes.0.knock": 2.5, "strikes.0.launch": 1.4, "spin_end": {"hit": 0.35, "total": 0.6, "leap": 4.0},
                          "strikes.1": {"t": 0.0, "spin_end": True, "shape": "circle", "at": 0.0, "radius": 4.5, "mul": 3.0,
                                        "knock": 2.0, "launch": 0.8, "stun": 0.4, "look": "meteor_shield"}},
                   note="끝에 4m 뛰어 방패째 떨어짐(차 올림 대신)")

    # ---- 삼연 돌파(꺾인 길 3마디 × (0.6 + 1.65) = 6.75)
    k = B + "mulkko"
    five = {"zig.n": 5, "time": 1.64, "cancel": 1.56, "iframe": 0.98, "strikes.0.t": 1.0, "strikes.1.t": 1.36}
    S[k, "a"] = P(patch=five)
    S[k, "b"] = P(patch={"zig.turn": 0.0, "strikes.0.width": 3.4, "strikes.1.width": 3.4, "strikes.0.ram": 3, "strikes.1.ram": 3},
                  note="꺾지 않고 27m 한 줄, 처음 부딪힌 적은 세 마디 몫을 다 맞음(밸런스 12-23)")
    S[k, "a2"] = P(patch=dict(five, **{"strikes.1.star": {"width": 2.4, "mul": 0.6, "knock": 0.6}}),
                   note="하나 건너 꺾인 자리끼리 이은 빛줄 넷")
    S[k, "b2"] = P(patch={"zig.turn": 0.0, "strikes.0.width": 3.4, "strikes.0.ram": 3,
                          "strikes.1": {"t": 1.0, "shape": "circle", "radius": 2.5, "mul": 3.5, "knock": 2.0, "launch": 1.0,
                                        "stun": 0.4, "aim": True, "look": "three_gates"}},
                   defs={"execute": {"below": 0.33, "k": 2.0}, "aim": 27.0},
                   note="세 문이 겨눈 자리(커서, 27m까지)로 모여 부딪침 + 생명 33% 아래 두 배(밸런스 12-23)")

    # ---- 잰 몫(tests/evo_bot.gd --weapon=sns, 막는 기술은 --block, 천벽은 --shoot): 한 적이 실제로 맞는 몫
    for (aid, key), r in REAL_SNS.items():
        S[B + aid, key]["real"] = r

    # ---- 룬 변화: 꺾인 자리마다(삼연 돌파 끝 효과)
    for fam in ("ember", "blade", "bolt"):
        F[B + "mulkko", fam] = {"at": "zig"}


# ------------------------------------------------------------------ 양손도끼(ga, g1.3.328)

def _rise(pts, t0, dt, r=1.3, mul=0.6, look="pillar_rise"):
    return [{"t": round(t0 + dt * i, 3), "shape": "circle", "at": float(p[0]), "side": float(p[1]), "radius": r, "mul": mul,
             "launch": 0.8, "stun": 0.3, "look": look} for i, p in enumerate(pts)]


def _pillars(pts, at, r, shatter, chain_r=3.2):
    return {"t": 0.55, "shape": "zone", "kind": "pillars", "off": [at, 0.0], "r": r, "time": 6.0,
            "posts": {"pts": [[round(p[0] - at, 2), float(p[1])] for p in pts], "r": 1.0, "arm": 0.4, "chain_r": chain_r,
                      "chain_t": 0.12, "shatter": shatter}}


def _stroke(t, a, b, mul, width=1.6, **kw):
    d = {"t": t, "shape": "stroke", "a": a, "b": b, "width": width, "mul": mul}
    d.update(kw)
    return d


POSTS12 = [[3, 0], [4.5, -2], [4.5, 2], [6, -4], [6, 0], [6, 4], [7.5, -2], [7.5, 2], [9, -4.5], [9, 0], [9, 4.5], [10.5, 0]]
POSTS3 = [[3.5, 0], [6, -2.5], [6, 2.5]]
SHATTER = {"length": 6.0, "angle": 50, "mul": 0.4, "knock": 1.2}
SHATTER_B = {"length": 8.0, "angle": 70, "mul": 1.6, "knock": 2.0, "stun": 0.3}
NEO_HIT = {"t": 0.5, "shape": "circle", "at": 1.5, "radius": 2.5, "mul": 2.0, "knock": 0.3, "stun": 0.3, "break": 2.0}

# (기술, 갈래) → real. evo_bot(seeds 2, 흩어진 열넷 wide 포함)으로 잰 뒤 채움(12-23 g1.3.328). 셈은 REAL_SNS와 같고, 더해서
# ① 처형(execute)은 봇이 못 봄 → 그 몫을 real에 넣음(생명 20% 아래 네 배 = 1.18 · 25% 아래 두 배 = 1.14 · 30% 아래 두 배 = 1.18)
# ② 갈래 맞춤(밸런스 12-23 「두 갈래 가운데 하나가 네 자리 모두 약한 줄이 없게」): 넓은 갈래가 흩어진 열넷에서 이기도록 조금 올리거나
#    좁은 갈래를 조금 내림. 괄호 = 잰 배(3m · 6m · 무리 · 흩어진 열넷, real 1일 때).
REAL_GA = {
    ("jangjak", "a"): 0.92,       # 갈래 맞춤(0.90·0.52·0.75·0.93) — b보다 흩어진 열넷에서 셈
    ("jangjak", "b"): 1.18,       # 처형 몫(1.20 모든 자리, 처형 빼고)
    ("jangjak", "b2"): 0.804,     # 처형 몫 넣고도 3m·무리 둘 다 낮음(0.92·1.35·0.61·0.68)
    ("gorang", "a"): 0.845,       # 가지는 옆 적 몫(0.63·0.63·0.76·0.70)
    ("gorang", "a2"): 0.914,      # (0.99·0.99·1.17·1.34)
    ("gorang", "b2"): 0.697,      # 뒤집히는 옆 땅은 가운데 적에 안 닿음(0.99·0.99·0.92·0.92)
    ("seongkeum", "a2"): 0.875,   # (1.12·1.12·0.94·1.32)
    ("maetdol", "b2"): 0.908,     # (1.29·1.29·1.16·2.17)
    ("geuruteogi", "a2"): 0.734,  # 바위 비 여덟 가운데 한 적에 하나 남짓(0.94·0.89·0.93·1.16)
    ("byeorang", "b"): 1.654,     # 모은 힘 + 커서 자리 봉우리가 한 적에 다 들어감(2.15·2.15·2.15·1.07)
    ("byeorang", "b2"): 1.717,    # 처형 몫 1.14 넣음(2.68·2.68·2.21·1.15)
    ("goljjagi", "a2"): 0.885,    # (1.08·0.89·0.97·0.96)
    ("neodeol", "a"): 0.833,      # 갈래 맞춤(0.58·0.58·0.89·1.00, --shoot) — 기둥 열둘은 흩어진 적 몫
    ("neodeol", "b"): 1.111,      # 갈래 맞춤(1.38·1.80·1.13·1.21, --shoot)
    ("neodeol", "b2"): 2.2,       # 돌관 + 처형 몫 1.18이 한 적에 다 들어감(2.70·5.35·3.40·2.40, --shoot)
    ("supgil", "b"): 1.053,       # 갈래 맞춤(1.08·1.03·1.61·1.20) — 짧게 가서 무리를 여러 번 후림
    ("supgil", "b2"): 1.19,       # 갈래 맞춤(1.98·1.73·2.54·1.98)
}


def add_ga(S, F, P):
    B = "berserker."

    # ---- 바위 도리깨(고리 셋 1.5·1.6·1.7 + 터짐 2.08 = 6.88)
    k = B + "baramgaebi"
    outer = [{"t": t, "shape": "ring", "radius": r, "width": 2.0, "mul": 0.6, "knock": 0.5, "look": "rock_ring_outer"}
             for t, r in ((0.42, 5.0), (1.07, 6.4), (1.72, 7.8))]
    S[k, "a"] = P(size=1.1, add=outer, note="바깥에 엇갈려 도는 바위 한 겹(고리 너비 2m)")
    heavy = {"time": 1.4, "cancel": 1.25, "strikes": [
        {"t": 0.6, "shape": "circle", "radius": 5.0, "mul": 4.8, "knock": 1.2, "stun": 0.3, "look": "heavy_wheel"},
        {"t": 1.1, "shape": "circle", "radius": 6.5, "mul": 2.08, "knock": 1.4, "stun": 0.25, "look": "rock_burst"}]}
    S[k, "b"] = P(defs=heavy, note="한 바퀴(0.6초)에 크게 + 터짐")
    S[k, "a2"] = P(size=1.1, add=outer + [{"t": 2.25, "shape": "zone", "kind": "rock_storm", "follow": True, "r": 5.5, "time": 2.0,
                                           "tick": 0.5, "mul": 0.4, "look": "rock_storm"}],
                   note="끝난 뒤 바위 고리가 나를 따라 2초 더(0.5초마다)")
    S[k, "b2"] = P(defs=dict(heavy, time=1.6, cancel=1.45, strikes=[heavy["strikes"][0],
                   {"t": 1.1, "shape": "proj", "count": 1, "spread": 0, "speed": 16.0, "range": 12.0, "width": 3.5, "pierce": -1,
                    "mul": 2.0, "back": True, "back_mul": 2.0, "knock": 0.8, "style": "thrown_axe"}]),
                   note="마지막 바퀴에서 도끼를 놓음(12m 꿰뚫고 돌아옴)")

    # ---- 장작 패기(내려찍기 4.0 + 균열 2.25 = 6.25, 쓰러뜨리면 둘로 갈라짐)
    k = B + "jangjak"
    split = {"n": 2, "spread": 40, "length": 5.0, "width": 1.6, "mul": 1.2, "knock": 1.5}
    crack = {"t": 0.66, "shape": "line", "from": 1.0, "length": 9.0, "width": 2.4, "mul": 2.25, "knock": 0.8, "look": "crack",
             "kill_split": split}
    side = [dict(crack, turn=30, width=3.0, look="crack_side"), dict(crack, turn=-30, width=3.0, look="crack_side")]
    S[k, "a"] = P(add=side, note="균열 셋(±30°, 옆 둘은 너비 3m)")
    narrow = {"strikes.0.radius": 1.6, "strikes.1.width": 1.4}
    S[k, "b"] = P(defs={"execute": {"below": 0.2, "k": 4.0}}, patch=narrow,
                  note="생명 20% 아래는 네 배(보통 적은 한 번에), 찍는 자리·균열이 좁아짐(1.6m·1.4m)")
    S[k, "a2"] = P(add=side + [
        {"t": 0.85, "shape": "cone", "length": 9.0, "angle": 50, "mul": 1.0, "launch": 1.2, "look": "ground_lift"},
        {"t": 1.25, "shape": "cone", "length": 9.0, "angle": 50, "mul": 1.5, "knock": 1.5, "stun": 0.3, "look": "ground_drop"}],
                   patch={"time": 1.5, "cancel": 1.35}, note="균열 사이 땅이 솟았다(띄움) 꺼짐")
    hit0 = {"t": 0.6, "shape": "circle", "at": 2.0, "radius": 2.0, "mul": 4.0, "knock": 1.0, "stun": 0.4, "kill_split": split}
    S[k, "b2"] = P(defs={"execute": {"below": 0.2, "k": 4.0}}, patch=dict(narrow, time=1.55, cancel=1.38),
                   add=[dict(hit0, t=1.0, radius=1.6, look="second_beat"), dict(crack, t=1.06, width=1.4, look="second_beat")],
                   note="같은 자리에 한 번 더 찍음")

    # ---- 불고랑(돌진 길 1.6 + 쳐올림 1.0 + 녹은 골 2.9 = 5.5)
    k = B + "gorang"
    branch = [_stroke(0.9, [-x, 0.0], [-x + 2.5, s * 5.0], 0.6, width=2.0, launch=0.6, look="furrow_branch")
              for x in (8.0, 4.0) for s in (1, -1)]
    S[k, "a"] = P(add=branch, note="골에서 가지 넷이 옆으로(뒤 8m·4m 자리에서 ±5m)")
    deep = {"strikes.0.width": 2.0, "strikes.2.width": 2.0, "strikes.2.launch": 1.8, "strikes.2.knock": 0.6, "strikes.1.launch": 1.2}
    S[k, "b"] = P(patch=deep, note="골 너비 2m, 띄움 1.8")
    S[k, "a2"] = P(add=branch + [{"t": 0.86, "shape": "zone", "kind": "magma", "on_path": True, "r": 2.4, "time": 4.0, "tick": 0.5,
                                  "mul": 0.25, "look": "magma_river"}], note="달려온 길 전체에 녹은 강 4초")
    S[k, "b2"] = P(patch=deep, add=[_stroke(0.95, [-10.0, s * 2.5], [0.5, s * 2.5], 1.2, width=2.5, knock=1.0, stun=0.3,
                                            look="strata_flip") for s in (1, -1)],
                   note="골 양옆(±2.5m) 땅이 뒤집혀 덮침")

    # ---- 별내림(떨어짐 1.9 + 튀어 다시 2.85 = 4.75)
    k = B + "seongkeum"
    third = {"t": 1.25, "shape": "circle", "radius": 5.0, "mul": 2.0, "knock": 1.6, "stun": 0.35, "look": "third_fall"}
    hops = [{"from": 0.5, "to": 0.8, "dist": 1.5}, {"from": 0.9, "to": 1.2, "dist": 1.5}]
    S[k, "a"] = P(size=1.15, defs={"hop": hops}, patch={"time": 1.5, "cancel": 1.38}, add=[third],
                  note="한 번 더 튀어 세 번째 떨어짐(충격 1.15배 넓음)")
    S[k, "b"] = P(defs={"hop": None, "time": 0.8, "cancel": 0.7, "strikes": [
        {"t": 0.45, "shape": "circle", "radius": 3.0, "mul": 4.75, "knock": 1.6, "stun": 0.4, "launch": 0.6, "look": "heavy_star"}]},
                  note="한 번만 좁게(3m) 떨어짐")
    S[k, "a2"] = P(size=1.15, defs={"hop": hops}, patch={"time": 1.5, "cancel": 1.38},
                   add=[third, {"t": 1.35, "shape": "path", "width": 2.5, "ahead": 0.0, "mul": 1.0, "knock": 0.4, "look": "star_trail"}],
                   note="뛴 자리부터 내린 자리까지 이어 터짐")
    S[k, "b2"] = P(defs={"hop": None, "leap_to": 1.1, "iframe": 1.15, "time": 1.45, "cancel": 1.35, "strikes": [
        {"t": 1.15, "shape": "circle", "radius": 3.0, "mul": 4.75, "knock": 2.0, "stun": 0.5, "launch": 0.6, "look": "meteor"},
        {"t": 1.3, "shape": "circle", "radius": 4.0, "mul": 1.0, "knock": 1.0, "look": "meteor_shock"}]},
                   note="1초 동안 하늘에(맞지 않음) → 바위를 두르고 떨어짐")

    # ---- 맷돌 던지기(굴러감 1.75 + 갈기 0.5 × 4 + 돌아옴 2.0 = 5.75)
    k = B + "maetdol"
    small = {"t": 0.45, "shape": "proj", "count": 1, "spread": 0, "turn": 12, "speed": 14.0, "range": 10.0, "width": 2.4, "pierce": -1,
             "mul": 1.0, "back": True, "back_mul": 1.0, "knock": 0.4, "style": "spin_blade_small"}
    S[k, "a"] = P(add=[small], note="작은 바퀴가 12° 옆으로 함께")
    S[k, "b"] = P(patch={"strikes.0.hold.t": 2.0}, note="끝에서 2초 갈기")
    S[k, "a2"] = P(add=[small], patch={"strikes.0.trail_z": {"every": 1.4, "kind": "spark", "r": 1.4, "t": 2.0, "tick": 0.5, "mul": 0.3}},
                   note="큰 바퀴가 지난 자리 1.4m마다 번개 자국 2초")
    S[k, "b2"] = P(defs={"dash": 10.0, "dash_from": 0.3, "dash_to": 1.0, "iframe": 1.0, "time": 1.4, "cancel": 1.25, "strikes": [
        {"t": 0.65, "shape": "path", "width": 3.5, "ahead": 1.0, "mul": 1.5, "knock": 0.5, "look": "wheel_ride"},
        {"t": 1.0, "shape": "path", "width": 3.5, "ahead": 1.0, "mul": 1.5, "knock": 0.5, "look": "wheel_ride"},
        {"t": 1.1, "shape": "circle", "radius": 3.5, "mul": 2.75, "knock": 2.0, "stun": 0.4, "look": "wheel_slam"}]},
                   note="바퀴를 타고 10m(0.3~1.0초) 갈며 나아가 끝에서 찍음")

    # ---- 그루터기 뽑기(띄움 2.4 + 덮침 4.98 = 7.38)
    k = B + "geuruteogi"
    wide = {"strikes.0.angle": 160, "strikes.1.angle": 160}
    S[k, "a"] = P(size=1.15, patch=wide)
    lift = {"t": 0.5, "shape": "cone", "length": 4.0, "angle": 80, "mul": 1.5, "launch": 1.0, "stun": 0.3, "look": "slab_lift"}
    slab = {"t": 0.95, "shape": "proj", "count": 1, "spread": 0, "speed": 18.0, "range": 14.0, "width": 3.0, "pierce": 0, "mul": 3.48,
            "explode_r": 3.5, "explode_mul": 2.0, "knock": 2.0, "style": "slab"}
    S[k, "b"] = P(defs={"strikes": [lift, slab]}, note="한 덩이로 뭉쳐 14m 던짐(첫 적에 부딪혀 둘레 3.5m)")
    rain_pts = [(3, -2), (4, 2), (5, -3.5), (5.5, 0.5), (6.5, -1), (7, 3), (8, -2.5), (8.5, 1)]
    S[k, "a2"] = P(size=1.15, patch=wide, defs={"after": [
        {"t": round(1.2 + 0.125 * j, 3), "at": "self", "off": [x, y],
         "p": {"shape": "circle", "radius": 1.8, "mul": 0.5, "knock": 0.5, "stun": 0.2, "look": "slab_rain"}}
        for j, (x, y) in enumerate(rain_pts)]}, note="날아간 땅이 1초 동안 여덟 덩이로 쏟아짐")
    S[k, "b2"] = P(defs={"hop": {"from": 0.55, "to": 0.9, "dist": 4.0}, "iframe": 0.95, "time": 1.6, "cancel": 1.45, "strikes": [
        {"t": 0.5, "shape": "cone", "length": 7.0, "angle": 100, "mul": 2.4, "knock": 0.3, "stun": 0.5, "launch": 1.4, "look": "upheave"},
        {"t": 1.0, "shape": "circle", "radius": 4.5, "mul": 4.98, "knock": 3.0, "stun": 0.5, "look": "sky_step_slam"},
        dict(slab, t=1.15, mul=2.0, explode_mul=1.5)]},
                   note="떠오른 땅을 밟고 4m 올라 내리찍고, 남은 덩이를 던짐")

    # ---- 벼랑 쪼개기(큰 도끼 4.5 + 봉우리 넷 × 1.25 = 9.5)
    k = B + "byeorang"
    axe = {"t": 1.0, "shape": "line", "from": 2.0, "length": 12.0, "width": 5.0, "mul": 4.5, "knock": 1.0, "stun": 0.5, "break": 3.0}
    ridge = [dict(axe, width=4.0, turn=s * 28, look="ridge_side") for s in (1, -1)]
    S[k, "a"] = P(add=ridge, note="틈 셋(±28°, 옆 둘은 너비 4m)")
    big = {"t": 1.2, "shape": "circle", "aim": True, "radius": 2.5, "mul": 5.0, "knock": 1.0, "launch": 1.5, "stun": 0.4, "look": "one_peak"}
    S[k, "b"] = P(defs={"aim": 12.0, "charge": {"at": 0.7, "max": 1.0, "k": 0.6}, "strikes": [dict(axe, width=3.5, look="giant_axe"), big]},
                  t_extra=5.7,
                  note="0.7초부터 누르고 있으면 1초까지 모음(+60%) — 합은 끝까지 모은 값(9.5 × 1.6)")
    S[k, "a2"] = P(add=ridge, defs={"after": [
        {"t": 1.9, "at": "self", "off": [x + 1.5, 0.0], "n": 3, "every": 0.6,
         "p": {"shape": "circle", "radius": 2.5, "mul": 0.6, "knock": 0.3, "launch": 0.6, "look": "peak_echo"}}
        for x in (3.0, 6.0, 9.0, 12.0)]}, note="봉우리 넷이 2초 동안 세 번 더 솟음")
    S[k, "b2"] = P(defs={"aim": 12.0, "charge": {"at": 0.7, "max": 1.0, "k": 0.6}, "execute": {"below": 0.25, "k": 2.0}, "time": 1.95,
                         "cancel": 1.85, "strikes": [dict(axe, width=3.5, look="giant_axe"), big,
                                     dict(axe, t=1.6, mul=2.5, width=3.0, knock=0.0, stun=0.6, look="cliff_close")]}, t_extra=7.2,
                   note="벌어진 틈이 닫혀 안을 파묻음 + 생명 25% 아래 두 배")

    # ---- 우레 셋(울림 1.5 + 바위 2.0 + 벼락 4.0 = 7.5, 셋째를 박자에 다시 누르면 1.3배)
    k = B + "ure"
    S[k, "a"] = P(size=1.3, note="울림·바위·벼락이 모두 1.3배 넓게(셋째 벼락 15.6m)")
    S[k, "b"] = P(defs={"beat": None, "time": 1.25, "cancel": 1.1, "strikes": [
        {"t": 1.0, "shape": "circle", "radius": 6.0, "mul": 7.5, "knock": 1.2, "stun": 0.5, "break": 2.0, "look": "sky_bolt_big"}]},
                  note="세 박자를 한 번에(박자 없음, 반지름 6m)")
    S[k, "a2"] = P(size=1.3, add=[{"t": 1.5, "shape": "zone", "kind": "thunder_cloud", "follow": True, "r": 8.0, "time": 3.0, "tick": 0.6,
                         "tick_one": 8.0, "mul": 0.6, "look": "thunder_cloud"}],
                   note="머리 위 먹구름 3초, 0.6초마다 가장 가까운 적에 벼락")
    S[k, "b2"] = P(defs={"beat": None, "time": 1.45, "cancel": 1.3, "strikes": [
        {"t": 1.0, "shape": "circle", "radius": 6.0, "mul": 7.5, "knock": 1.2, "stun": 0.5, "break": 2.0, "look": "sky_bolt_big"},
        {"t": 1.2, "shape": "proj", "count": 1, "spread": 0, "speed": 30.0, "range": 16.0, "width": 2.5, "pierce": -1, "mul": 3.0,
         "knock": 1.0, "style": "bolt_spear"}]}, note="모은 벼락을 도끼에 붙잡아 앞으로 16m 내던짐")

    # ---- 거신의 팔(휩쓸기 2.5·2.75·3.75 = 9, 맞힌 적마다 넓어짐)
    k = B + "areumdeuri"
    left = {"t": 1.45, "shape": "circle", "radius": 9.0, "mul": 2.5, "knock": 1.2, "look": "left_arm"}
    S[k, "a"] = P(add=[left], patch={"time": 1.85, "cancel": 1.65}, note="왼팔이 반대로 한 번 더")
    grip = {"grow_hit": {"k": 0.0, "dmg": 0.08, "cap": 0.6}, "strikes": [
        {"t": 0.45, "shape": "cone", "length": 4.0, "angle": 100, "mul": 2.5, "knock": 0.6},
        {"t": 0.85, "shape": "cone", "length": 6.5, "angle": 100, "mul": 2.75, "knock": 0.8},
        {"t": 1.25, "shape": "cone", "length": 9.0, "angle": 100, "mul": 3.75, "knock": 1.6, "stun": 0.3, "break": 2.0}]}
    S[k, "b"] = P(defs=grip, note="앞 100°만, 맞힌 적 하나마다 피해 +8%(최대 +60%)")
    S[k, "a2"] = P(add=[left, {"t": 1.5, "shape": "zone", "kind": "giant_arm", "follow": True, "r": 3.0, "time": 4.0,
                               "echo_combo": {"length": 7.0, "angle": 140, "mul": 1.0, "knock": 0.8}}],
                   patch={"time": 1.85, "cancel": 1.65}, t_extra=4.0, note="팔이 4초 남아 평타마다 7m 140° 함께 휩쓺(넷 셈)")
    S[k, "b2"] = P(defs=dict(grip, time=1.85, cancel=1.7, strikes=grip["strikes"] + [
        {"t": 1.5, "shape": "circle", "at": 6.0, "radius": 5.0, "mul": 5.0, "knock": 2.0, "stun": 0.5, "look": "giant_fist"}]),
                   note="끝에 거신의 주먹(앞 6m 반지름 5m)")

    # ---- 숲길 내기(후림 넷 × 1.8 + 내려찍기 4.05 = 11.25)
    k = B + "supgil"

    def sweep(i, t, ln=8.0):
        return {"t": t, "shape": "cone", "length": ln, "angle": 180, "turn": 20 if i % 2 == 0 else -20, "mul": 1.8, "knock": 0.9}
    smash = {"shape": "circle", "at": 3.5, "radius": 4.5, "mul": 4.05, "knock": 2.0, "stun": 0.4, "break": 2.5, "look": "overhead_smash"}
    six = [dict(sweep(i, round(0.4 + 0.35 * i, 2), 8.0 + 0.4 * i), angle=220) for i in range(6)]
    S[k, "a"] = P(defs={"dash": 20.0, "dash_to": 2.15, "time": 2.6, "cancel": 2.45, "strikes": six + [dict(smash, t=2.35)]},
                  note="여섯 걸음 20m, 날이 8m → 10m")
    fall = {"delay": 0.25, "shape": "circle", "at": 3.0, "radius": 1.8, "mul": 0.8, "stun": 0.3, "look": "ground_collapse"}
    four_b = {f"strikes.{i}.then": fall for i in range(4)}
    four_b.update({f"strikes.{i}.angle": 100 for i in range(4)})
    S[k, "b"] = P(patch=dict(four_b, dash=9.0), note="9m만 가되 앞 100°로 좁게 후리고 그때마다 앞 3m 땅이 꺼짐")
    S[k, "a2"] = P(defs={"dash": 20.0, "dash_to": 2.15, "time": 2.6, "cancel": 2.45, "strikes": six + [dict(smash, t=2.35)],
                         "trail": {"kind": "gale", "r": 3.0, "time": 3.0, "tick": 0.5, "burn": 3.0, "mul": 0.15, "every": 0.3}},
                   t_extra=1.8, note="후린 자리마다 칼바람 3초(한 적은 둘 남짓)")
    S[k, "b2"] = P(patch=dict(four_b, dash=9.0, time=2.1, cancel=1.95, **{"strikes.4": {
        "t": 1.75, "shape": "line", "from": 1.0, "length": 14.0, "width": 5.0, "mul": 6.0, "knock": 2.5, "stun": 0.6, "break": 4.0,
        "look": "mountain_axe"}}), note="마지막에 너비 5m 14m 도끼")

    # ---- 돌기둥 처형장(내려찍기 2.0 + 솟음 7 × 0.6 + 깨짐 7 × 0.4 = 9)
    k = B + "neodeol"
    S[k, "a"] = P(defs={"strikes": [NEO_HIT, _pillars(POSTS12, 6.5, 6.0, SHATTER)] + _rise(POSTS12, 0.58, 0.02, r=1.8)},
                  note="기둥 열둘(앞 3~10.5m, 옆 ±4.5m)")
    S[k, "b"] = P(defs={"strikes": [NEO_HIT, _pillars(POSTS3, 5.0, 4.5, SHATTER_B)] + _rise(POSTS3, 0.58, 0.04, r=1.0, mul=1.2)},
                  note="기둥 셋, 깨지면 8m 70°")
    S[k, "a2"] = P(defs={"strikes": [NEO_HIT, _pillars(POSTS12, 6.5, 6.0, SHATTER, chain_r=99.0)] + _rise(POSTS12, 0.58, 0.02, r=1.8)},
                   note="하나를 깨면 열둘이 차례로(0.12초마다)")
    S[k, "b2"] = P(defs={"aim": 8.0, "execute": {"below": 0.3, "k": 2.0}, "strikes": [
        NEO_HIT, _pillars(POSTS3, 5.0, 4.5, SHATTER_B)] + _rise(POSTS3, 0.58, 0.04, r=1.0, mul=1.2) + [
        {"t": 0.9, "shape": "circle", "aim": True, "radius": 2.5, "mul": 3.5, "knock": 0.0, "stun": 0.8, "look": "stone_coffin"}]},
                   note="커서 자리(8m까지)의 적을 기둥이 둘러 닫힘 + 생명 30% 아래 두 배")

    # ---- 심연 개방(틈 2.0 + 갈림 0.5 × 10 + 닫힘 4.25 = 11.25)
    k = B + "goljjagi"
    wide_rift = {"strikes.1.time": 7.0, "strikes.0.from": 3.6, "strikes.1.off": [3.6, 0.0]}   # 넓어진 반폭만큼 앞에서(몸 뒤로 안 번지게)
    S[k, "a"] = P(size=1.2, patch=wide_rift, note="틈 1.2배, 7초")
    narrow = {"strikes.0.width": 4.0, "strikes.1.r": 2.0, "strikes.1.fall.below": 0.3}
    S[k, "b"] = P(patch=narrow, note="틈 너비 4m, 생명 30% 아래 보통 적이 떨어짐")
    cracks = [_stroke(0.7, [x, 0.0], [x + 2.0, s * w], 0.8, stun=0.2, look="crack_branch")
              for x, w in ((4.0, 4.0), (9.0, 4.5), (14.0, 5.0)) for s in (1, -1)]
    S[k, "a2"] = P(size=1.2, patch=wide_rift, add=cracks, note="틈에서 작은 금 여섯")
    S[k, "b2"] = P(patch=narrow, defs={"after": [{"t": 5.3, "at": "self", "p": {
        "shape": "line", "from": 3.0, "length": 16.0, "width": 4.0, "mul": 3.0, "knock": 0.0, "stun": 0.5, "look": "abyss_breath"}}]},
                   note="닫히기 앞서 틈 위로 빛기둥(5.3초)")

    for (aid, key), r in REAL_GA.items():
        S[B + aid, key]["real"] = r


# ================================================================== 쌍도끼(da, g1.3.336) — 시트 02 기술_진화 147~194행 · 기술_룬변화 183~242행
# 합 셈: 상처 터뜨림 per_wound × 셈 기준 상처 다섯(kits.da.wounds.ref) · 금 crack.mul × (1 + wound_add) · 장단 echo_combo n_ref번.
# 다시 쓰기(쏜살)는 한 번 쓴 합이 기준이라 늘어난 번은 t_extra(= 한 번 합 × 늘어난 몫)로 셈.

# (기술, 갈래) → real. evo_bot `--weapon=da --wounds=5`(+ 금·장단은 --shoot)으로 잰 뒤 채움.
# 상처는 과녁마다 다섯을 미리 쌓고 잼(--wounds=5) — 기술 제 판정도 상처를 내므로 터뜨리는 몫은 셈(다섯)보다 큼(최대 열).
# 갈래 맞춤 = 같은 단 두 갈래가 서로 모든 자리에서 약하지 않게(밸런스 규칙 ②), 둘째 단이 첫 단보다 모든 자리에서 약하지 않게(③).
# 무아지경(sinbaram)은 잔상·대기·칼바람·늘어남이 다른 기술·움직임·처치 몫이라 봇이 못 봄 → real 없음(시트 배를 그대로 한 대에).
REAL_DA = {
    ("mulre", "b"): 0.678,        # 아홉 바퀴가 한 적에 다 들지 않음(0.72·0.71·0.89) → 0.746, 밸런스 12-23 × 1.1배 세게(좁은 쪽이 적 하나에 a보다 세게)
    ("mulre", "b2"): 0.856,       # (1.29·1.06·1.29) → 0.942, 밸런스 12-23 × 1.1배 세게
    ("gawi", "a"): 0.726,         # 세 X가 같은 때 닿아 상처는 하나만 터짐(0.67·0.60·0.73) + 갈래 맞춤
    ("gawi", "b"): 1.075,         # 갈래 맞춤(0.97·1.00·1.06)
    ("gawi", "a2"): 0.685,        # 찢긴 길(1.05·0.91·1.15) + 끝맺는 이빨과 갈래 맞춤
    ("gawi", "b2"): 1.17,         # 제 엇갈림이 낸 상처까지 터뜨림(1.75·1.80·1.95)
    ("ssonsal", "a"): 0.953,      # 갈래 맞춤(1.01·1.08·0.99) — 두 갈래 꼴이 비슷해 좁은 틈에서 맞춤
    ("ssonsal", "b"): 1.111,      # (1.15·1.29·1.15)
    ("ssonsal", "a2"): 1.003,     # 안쪽 터짐(1.06·1.10·0.98) → 0.752, 밸런스 12-23 무기 봇에서 네 자리 2.0 안팎 → × 0.75배
    ("ssonsal", "b2"): 1.18,      # 처형(20% 아래 ×4) 몫
    ("jebi", "b2"): 0.813,        # 만나는 자리를 커서 거리로(g1.3.345) 뒤 0.897에서 1.35·1.35·0.71·1.95로 a2에 다 짐 → 밸런스 12-23 1.1배 세게(g1.3.346)
    ("talchum", "a2"): 0.798,     # 갈래 맞춤(1.13·1.13·1.03)
    ("talchum", "b2"): 1.153,     # 열여섯 번이 낸 상처를 끝에 벌림(1.58·1.81·1.77)
    ("bukchum", "b"): 0.874,      # 빨라진 박자가 5초에 열둘을 다 못 침(0.81·0.83·0.83, --shoot)
    ("bukchum", "b2"): 0.897,     # (1.14·1.21·1.24, --shoot)
    ("saengchaegi", "a"): 0.825,  # 번지는 금은 쓰러져야 보임 + 깊은 금과 갈래 맞춤(0.95 모든 자리, --shoot)
    ("saengchaegi", "b"): 0.721,  # 상처는 열까지라 여섯씩 다 쌓이지 않음(0.89·0.86·0.81, --shoot)
    ("saengchaegi", "b2"): 0.851,  # (1.31·1.25·1.89, --shoot)
    ("noeul", "a"): 0.893,        # 밸런스 12-23: b에게 늘 지거나 비김 → 1.12배 세게(적 하나 1.13 대 1.01)
    ("noeul", "b"): 1.037,        # (1.05·1.05·1.12, --shoot)
    ("noeul", "a2"): 0.959,       # (1.36·1.18·1.03, --shoot)
    ("noeul", "b2"): 1.182,       # 처형(25% 아래 ×2) 몫 1.14 + 갈래 맞춤
}


def _da_spins(ts, r, n_after, mul=0.4):
    out = []
    for t in ts:
        s = {"t": t, "shape": "circle", "radius": r, "mul": mul, "knock": 0.1}
        cur = s
        for _ in range(n_after):
            cur["then"] = {"delay": 0.25, "shape": "circle", "radius": r, "mul": 0.15, "look": "afterimage"}
            cur = cur["then"]
        out.append(s)
    return out


def add_da(S, F, P):
    import copy
    import json
    import math
    import os
    B = "berserker."
    bal = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "balance.json")
    A = json.load(open(bal, encoding="utf-8"))["classes"]["berserker"]["arts"]

    def st(aid):
        return copy.deepcopy(A[aid]["strikes"])

    # ---- 엇갈린 물레(다섯 바퀴 0.4 + 잔상 둘 0.15 + 미끄러져 멈춤 0.24 = 3.74)
    k = B + "mulre"
    ts5 = [s["t"] for s in A["mulre"]["strikes"][:5]]
    stop = A["mulre"]["strikes"][5]
    stop_a = dict(copy.deepcopy(stop), radius=round(stop["radius"] * 1.15, 3))
    ts9 = [round(0.15 + 0.135 * i, 3) for i in range(9)]
    spin_a = _da_spins(ts5, 3.45, 3) + [stop_a]
    spin_b = _da_spins(ts9, 3.0, 2) + [copy.deepcopy(stop)]
    S[k, "a"] = P(defs={"strikes": spin_a}, note="둘레 1.15배, 잔상 셋")
    S[k, "b"] = P(defs={"strikes": spin_b}, note="아홉 바퀴(잔상 둘씩)로 잘게")
    S[k, "a2"] = P(defs={"strikes": spin_a + [
        {"t": 1.4, "shape": "zone", "kind": "afterimage_dance", "r": 3.5, "time": 2.0, "tick": 0.25, "mul": 0.15}]},
                   note="a + 끝난 자리에 잔상이 2초 더 돎(0.25초마다)")
    S[k, "b2"] = P(defs={"time": 1.75, "cancel": 1.6, "strikes": spin_b + [
        {"t": 1.55, "shape": "circle", "radius": 3.5, "mul": 0.5, "knock": 0.6, "per_wound": 0.2, "consume": True, "look": "cross_cut"}]},
                   note="b + 끝에 엇갈려 베며 상처를 모두 터뜨림")

    # ---- 엇날 가위(엇갈림 0.8 × 2 + 나는 X 1.0 + 상처 0.16 × 5 = 3.4)
    k = B + "gawi"
    gx = st("gawi")
    X = gx[2]
    side_x = []
    for d in (25, -25):
        c = copy.deepcopy(X)
        c["turn"] = d
        c["split_of"] = True
        side_x.append(c)
    S[k, "a"] = P(add=side_x, note="X 셋이 부채꼴(±25°)로 날아감")
    stay = {"t": 0.5, "shape": "cone", "length": 5.0, "angle": 90, "mul": 0.4, "knock": 0.1, "look": "x_stay",
            "then": {"delay": 1.0, "shape": "circle", "at": 2.5, "radius": 3.0, "mul": 1.2, "knock": 0.6,
                     "per_wound": 0.16, "wound_need": 5, "consume": True, "look": "x_burst"}}
    S[k, "b"] = P(patch={"strikes.2": stay}, note="X가 날아가지 않고 앞 2.5m에 박혀 1초 뒤 터짐(상처 다섯이면 터뜨림)")
    torn = [{"t": 0.55, "shape": "zone", "kind": "torn_sky", "off": [3.0, 0.0], "turn": d, "length": 8.0, "r": 2.5, "time": 2.5,
             "tick": 0.5, "mul": 0.2} for d in (0, 25, -25)]
    S[k, "a2"] = P(add=side_x + torn, note="a + X 셋이 지난 길(너비 5m)이 2.5초 동안 찢겨 있음(0.5초마다)")
    big = copy.deepcopy(stay)
    big["then"].update({"radius": 3.0, "mul": 1.5, "knock": 1.0, "per_wound": 0.3, "wound_need": 1, "look": "x_burst_big"})
    S[k, "b2"] = P(patch={"strikes.2": big}, note="b + 상처가 하나라도 있으면 모두 태워 X 하나에")

    # ---- 야성 해방(발톱 0.274 × 12 + 뜯어 올림 0.808 = 4.1, 밸런스 12-23 1.1초)
    k = B + "nanjang"
    nk = st("nanjang")
    claws, fin = nk[:12], nk[12]
    more = []
    for i in range(6):
        c = copy.deepcopy(claws[-1])
        c["t"] = round(claws[-1]["t"] + 0.047 * (i + 1), 3)
        more.append(c)
    fin_a = dict(copy.deepcopy(fin), t=1.2)
    long_a = {"time": 1.4, "cancel": 1.3, "dash_to": 1.15}
    S[k, "a"] = P(defs=dict(long_a, strikes=claws + more + [fin_a]), note="발톱 여섯 더(열여덟), 1.4초")
    gouge = [{"t": claws[i]["t"], "shape": "line", "from": 0.3, "length": 5.5, "width": 2.0, "mul": 0.4, "knock": 0.3, "look": "gouge"}
             for i in range(1, 12, 2)]
    S[k, "b"] = P(defs={"strikes": gouge + [fin]}, note="발톱이 여섯으로 줄고 한 번마다 5.5m 땅이 팸")
    S[k, "a2"] = P(defs=dict(long_a, strikes=claws + more + [fin_a], kill_turn={"r": 6.0, "n": 4}),
                   note="a + 쓰러뜨리면 6m 안 가장 가까운 적 쪽으로 틀어 나아감(네 번까지)")
    S[k, "b2"] = P(defs={"time": 1.2, "cancel": 1.1, "strikes": gouge + [fin, {
        "t": 1.0, "shape": "circle", "radius": 3.5, "mul": 0.6, "knock": 1.0, "per_wound": 0.15, "consume": True, "look": "roar"}]},
                   note="b + 끝에 외쳐 둘레 3.5m 상처를 모두 터뜨림(제 발톱이 낸 상처까지 열 남짓)")

    # ---- 쏜살(스침 0.5 + 벌어지는 줄 0.36 = 한 번 0.86, 세 번)
    k = B + "ssonsal"
    one = 0.86
    rc = copy.deepcopy(A["ssonsal"]["recast"])
    rc5 = dict(copy.deepcopy(rc), n=4, window=6.0)
    S[k, "a"] = P(defs={"recast": rc5}, t_extra=round(one * (5 / 3 - 1), 3), note="다섯 번까지(6초 안)")
    S[k, "b"] = P(defs={"dash": 16.0}, note="한 번에 16m")
    rc5b = copy.deepcopy(rc5)
    for s in rc5b["final"]["strikes"]:
        if s.get("pop_zones"):
            s["pop_zones"] = {"mul": 1.5, "knock": 0.8}
    S[k, "a2"] = P(defs={"recast": rc5b}, t_extra=round((5 * one + 1.5) / 3 - one, 3),
                   note="a + 줄이 셋 넘게 남았으면 그 안쪽이 통째로 벌어짐(1.5)")
    S[k, "b2"] = P(defs={"dash": 16.0, "execute": {"below": 0.2, "k": 4.0}}, note="b + 생명 20% 아래는 네 배")

    # ---- 쌍익 투척(날개 0.35 × 2 + 소용돌이 0.3 × 6 + 돌아옴 0.63 = 3.13)
    k = B + "jebi"
    wings2 = [{"t": 0.32, "shape": "stroke", "a": [1.0, sd * 4.0], "b": [6.0, sd * 1.0], "width": 2.0, "mul": 0.35, "look": "wing_ghost",
               "meet": True} for sd in (1, -1)]
    S[k, "a"] = P(add=wings2, note="잔상 날개 둘이 더 크게 휘어 남")
    S[k, "b"] = P(patch={"strikes.2.time": 3.0}, note="만나서 3초 돎")
    burst8 = [{"t": 0.5, "shape": "stroke", "a": [6.0, 0.0],
               "b": [round(6.0 + 7.0 * math.cos(math.tau * i / 8), 2), round(7.0 * math.sin(math.tau * i / 8), 2)],
               "width": 2.0, "mul": 0.3, "knock": 0.4, "look": "wing_burst", "meet": True} for i in range(8)]
    S[k, "a2"] = P(add=wings2 + burst8, note="a + 만난 자리(커서 3~6m)에서 빛이 여덟 쪽으로 7m")
    S[k, "b2"] = P(defs={"time": 1.1, "cancel": 1.0, "leap": 6.0, "leap_min": 3.0, "leap_from": 0.5, "leap_to": 0.85},   # 만나는 자리(커서 3~6m)로
                   patch={"strikes.2.time": 3.0},
                   add=[{"t": 0.9, "shape": "circle", "radius": 3.0, "mul": 1.5, "knock": 1.2, "look": "wing_slam"}],
                   note="b + 만난 자리로 뛰어 두 도끼를 받아 내리찍음")

    # ---- 상흔 개화(꽃 1.21 + 상처 0.56 × 5 = 4.01)
    k = B + "bongsunga"
    S[k, "a"] = P(patch={"strikes.0.wound_spread": {"r": 8.0, "n": 4, "mul": 0.2, "add": 2}}, note="꽃잎이 8m·넷에게, 상처 셋씩")
    S[k, "b"] = P(patch={"strikes.0.gather": True, "strikes.0.gather_max": 30},
                  note="둘레 상처를 가장 상처가 많은 적 하나에게 모아(서른까지) 그 적만 핌")
    S[k, "a2"] = P(patch={"strikes.0.wound_spread": {"r": 8.0, "n": 4, "mul": 0.2, "add": 2}},
                   add=[{"t": 0.55, "shape": "zone", "kind": "bloom_field", "r": 9.0, "time": 3.0, "tick": 0.5, "mul": 0.15,
                         "tick_one": 9.0, "tick_spread": True}], note="a + 꽃이 3초 남아 0.5초마다 꽃잎 하나씩 돌아가며")
    S[k, "b2"] = P(defs={"time": 1.1, "cancel": 1.0}, patch={"strikes.0.gather": True, "strikes.0.gather_max": 30},
                   add=[{"t": 0.95, "shape": "circle", "radius": 11.0, "mul": 1.2, "knock": 0.6, "look": "bloom_big"}],
                   note="b + 꽃이 진 자리에서 11m 큰 꽃이 한 번 더")

    # ---- 거수 사냥(타고 베기 0.3 × 10 + 머리 2.17 = 5.17)
    k = B + "ttakttaguri"
    tk = st("ttakttaguri")
    cut, head = tk[0], tk[10]
    cuts14 = [dict(copy.deepcopy(cut), t=round(0.36 + 0.045 * i, 3)) for i in range(14)]
    head_b = dict(copy.deepcopy(head), t=1.1, mul=round(2.17 * 1.6, 3), radius=3.0)   # 급소: 좁고 세게
    S[k, "a"] = P(size=1.2, defs={"reset_on_kill": True}, note="베기 둘레 1.2배 + 쓰러뜨리면 대기 없이 다음 큰 적에게")
    S[k, "b"] = P(defs={"time": 1.3, "cancel": 1.22, "strikes": cuts14 + [head_b]}, note="열네 번 타고 베고 머리 찌르기 1.6배(둘레 3m로 좁게)")
    S[k, "a2"] = P(size=1.2, defs={"reset_on_kill": True}, add=[
        {"t": 0.95, "shape": "circle", "radius": 7.0, "mul": 0.8, "knock": 1.0, "look": "giant_fall"}], note="a + 내려설 때 7m 충격")
    stabs = [{"t": t, "shape": "circle", "radius": 2.0, "mul": 0.8, "knock": 0.1, "look": "nape_stab"} for t in (1.3, 1.55, 1.8)]
    S[k, "b2"] = P(defs={"time": 1.95, "cancel": 1.85, "strikes": cuts14 + [head_b] + stabs}, note="b + 머리 찌르기 세 번 더(1초)")

    # ---- 탈춤(틱 0.24 × 12 + 끝 1.2 = 4.08)
    k = B + "talchum"
    S[k, "a"] = P(patch={"strikes.0.tick": 0.15}, note="스무 번(0.15초마다)")
    S[k, "b"] = P(patch={"strikes.0.tick": 0.1875, "strikes.0.tick_spread": False, "strikes.0.end_hit.radius": 4.0},
                  note="한 적 둘레에서만 열여섯 번, 끝도 내 둘레 4m")
    S[k, "a2"] = P(patch={"strikes.0.tick": 0.15, "strikes.0.end_zone": {
        "kind": "ghost_march", "r": 3.0, "time": 2.0, "tick": 0.25, "mul": 0.15, "drift": 5.0, "drift_m": 10.0}},
                   note="a + 끝난 뒤 잔상 행렬이 2초 동안 10m 걸어가며 벰")
    S[k, "b2"] = P(patch={"strikes.0.tick": 0.1875, "strikes.0.tick_spread": False, "strikes.0.end_hit": {
        "mul": 1.2, "radius": 14.0, "per_wound": 0.2, "consume": True, "look": "mask_laugh"}},
                   note="b + 끝에 큰 탈이 14m 안 상처를 모두 벌림")

    # ---- 광란의 장단(맞부딪침 0.8 + 울림 0.4 × 8 + 큰 울림 0.9 = 4.9)
    k = B + "bukchum"
    wide = {"strikes.1.r": 5.5, "strikes.1.echo_combo.radius": 5.5, "strikes.1.echo_combo.big.radius": 11.0}
    fast = {"strikes.1.echo_combo.quick0": 0.15, "strikes.1.echo_combo.quick_max": 0.45, "strikes.1.echo_combo.n_ref": 12}
    S[k, "a"] = P(patch=wide, note="울림 5.5m · 큰 울림 11m")
    S[k, "b"] = P(patch=fast, note="처음부터 15% 빠르고(45%까지) 5초에 열두 번")
    S[k, "a2"] = P(patch=dict(wide, **{"strikes.1.echo_combo.kill_ext": 0.4, "strikes.1.echo_combo.kill_max": 2.0}),
                   note="a + 쓰러뜨릴 때마다 0.4초(2초까지) 길어짐")
    S[k, "b2"] = P(patch=dict(fast, **{"strikes.1.end_hit": {"mul": 0.15, "per_beat": True, "radius": 6.0, "knock": 0.8,
                                                              "look": "last_drum"}}),
                   note="b + 끝날 때 친 박자마다 0.15를 6m에 한 번에")

    # ---- 무아지경(돌풍 3.0 + 끝 3.12 = 6.12) — 잔상·대기는 다른 기술 몫이라 봇이 못 봄(시트 배를 그대로 한 대에)
    k = B + "sinbaram"
    tr = copy.deepcopy(A["sinbaram"]["trance"])
    S[k, "a"] = P(defs={"trance": dict(tr, n=2)}, note="잔상 둘(0.25·0.45초 뒤)")
    S[k, "b"] = P(defs={"trance": dict(tr, t=4.5, cd_k=3.0)}, patch={"strikes.1.time": 4.5}, note="4.5초, 대기 세 배")
    S[k, "a2"] = P(defs={"trance": dict(tr, n=2, trail={"every": 1.5, "r": 2.0, "time": 2.0, "tick": 0.5, "mul": 0.12})}, t_extra=1.0,
                   note="a + 1.5m 움직일 때마다 칼바람 2초(한 적이 둘쯤 = t_extra 1.0)")
    S[k, "b2"] = P(defs={"trance": dict(tr, t=4.5, cd_k=3.0, kill_ext=0.3, ext_max=3.0)}, patch={"strikes.1.time": 4.5},
                   note="b + 쓰러뜨릴 때마다 0.3초(3초까지) 길어짐")

    # ---- 천 개의 상처(돌기 1.0 + 금 1.3 × 3 = 4.9)
    k = B + "saengchaegi"
    spread = {"r": 4.0, "n": 4, "add": 2}
    S[k, "a"] = P(patch={"strikes.0.crack.spread": spread}, note="금 간 적이 쓰러지면 4m 안 넷에게 금과 상처 둘")
    S[k, "b"] = P(patch={"strikes.0.wound_add": 5}, note="상처 여섯씩")
    S[k, "a2"] = P(patch={"strikes.0.crack.spread": spread, "strikes.0.crack.shatter": {"r": 2.5, "mul": 0.25}},
                   note="a + 터진 금이 2.5m 안 금 간 적까지 0.25(밸런스 12-23: 0.5면 무리 2.57)")
    S[k, "b2"] = P(patch={"strikes.0.wound_add": 5, "strikes.0.crack.end_k": 1.0}, note="b + 6초 끝에 남은 금이 모두 터짐")

    # ---- 마지막 황혼(황혼 1.62 + 상처 0.6 × 5 + 빛 1.5 = 6.12)
    k = B + "noeul"
    dusk = {"t": 1.0, "shape": "zone", "kind": "long_dusk", "follow": True, "r": 14.0, "time": 3.0, "tick": 0.5, "mul": 0.3,
            "tick_q": {"wounded_only": True, "per_wound": 0.4, "consume": True}}
    S[k, "a"] = P(add=[dusk], note="3초 더(0.5초마다) 상처 난 적만 0.3 + 새 상처 터뜨림")
    once = [{"t": 0.6, "shape": "circle", "radius": 14.0, "mul": 3.12, "knock": 1.0, "wounded_only": True, "per_wound": 0.6,
             "consume": True, "look": "dusk_once"}]
    S[k, "b"] = P(defs={"time": 0.8, "cancel": 0.7, "strikes": once}, note="한 박자(0.6초)에 상처 난 적 모두")
    S[k, "a2"] = P(patch={"strikes.0.kill_jump": {"r": 6.0, "n": 6, "mul": 0.8}}, add=[dusk],
                   note="a + 쓰러진 적의 빛이 6m 안 다음 적에게 0.8(여섯 번까지)")
    S[k, "b2"] = P(defs={"time": 0.8, "cancel": 0.7, "strikes": once, "execute": {"below": 0.25, "k": 2.0},
                         "after": [{"t": 1.1, "at": "self", "p": {"shape": "circle", "radius": 14.0, "mul": 1.0, "knock": 0.6,
                                                                "look": "after_dusk"}}]},
                   note="b + 0.5초 뒤 어둠 속에서 14m 모두 한 번 더 · 생명 25% 아래 두 배")

    for (aid, key), r in REAL_DA.items():
        S[B + aid, key]["real"] = r


# ------------------------------------------------------------------ 쌍석궁(hx, g1.3.353)
# 기본 판정은 351 밸런스(피해 ×1.097) 뒤 balance.json에서 읽음. 쓰러뜨려야 나는 몫(꺼지지 않는 방아쇠의 늘어난 살)은 합에 안 넣음(ext_only).
# 봇이 못 보는 몫: 달려야 커지는 바람(폭풍의 질주자) · 적이 밟아야 터지는 뇌관(연쇄 뇌관) · 다른 탄으로 쏘아야 터지는 별·유탄은
# real 없이 시트 배 그대로(밸런스 스레드에 알림).
REAL_HX = {
    ("buchaetsal", "a"): 0.75,    # 둘레 30°씩이라 한 적엔 몇 발만 — 0.922(한 대 0.976)는 「넓게」가 네 자리 모두 진화 전보다 약해 밸런스 스레드 셈 한 대 1.2(12-23)
    ("jangdaebi", "a"): 0.818,    # 줄기 둘이 벌어져 한 적엔 한 줄기만 — 한 대 0.45 → 0.55(밸런스 스레드 12-23, 네 자리 모두 진화 전보다 약했음)
    ("jangdaebi", "a2"): 0.879,   # a와 같은 꼴 + 줄 터짐 — 한 대 0.457 → 0.52(밸런스 스레드 12-23)
    ("buchaetsal", "b"): 1.532,   # 한 줄로 모아 꿰뚫음(1.41·2.18·1.73·1.26) → 적 하나·무리 기하 평균 1.15
    ("buchaetsal", "a2"): 0.918,  # a와 같은 꼴(0.80·1.24·1.24·1.28) — 쓰러뜨려 늘어난 살은 봇이 못 봄(더 셈)
    ("buchaetsal", "b2"): 1.654,  # 빛 포가 모두 꿰뚫음(1.74·2.69·2.49·3.17) → 기하 평균 1.42
    ("bamsongi", "b2"): 1.176,    # 처형(30% 아래 ×2) 몫
    ("twibap", "b"): 0.915,       # 받는 두 발 가운데 한 발이 비낌(1.19 모든 자리) → 1.3
    ("twibap", "a2"): 0.882,      # 갈래: b2(1.32·1.32·4.37·35.5)가 네 자리 모두 셌음(1.20·1.04·2.61·13.0) → 3m 적 하나에서 a2가 앞서게
    ("jaengeoleum", "a2"): 1.042, # 갈래: 꿰뚫는 a2(1.48·1.48·3.09·2.34)가 b2(1.46·1.46·1.46·1.42)를 네 자리 모두 이김 → 적 하나는 b2가 앞서게
    ("baramkkot", "b2"): 1.176,   # 처형(30% 아래 ×2) 몫
}


def _hx_ring(n, r, turn):
    """둘레 사방(빈틈 한 칸)으로 n개 — 하나가 커서 쪽에 오게 반 칸 틂(성좌 난사 351)."""
    step = 360.0 / n
    return {"spread": round(360.0 - step, 3), "turn": round(step / 2.0 if turn is None else turn, 3), "r": r}


def add_hx(S, F, P):
    import copy
    import json
    import os
    H = "hunter."
    bal = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "balance.json")
    A = json.load(open(bal, encoding="utf-8"))["classes"]["hunter"]["arts"]

    def st(aid):
        return copy.deepcopy(A[aid]["strikes"])

    # ---- 쌍탄 폭주(빛 살 열둘 + 굵은 한 발 2.4)
    k = H + "buchaetsal"
    bs = st("buchaetsal")
    bolts, heavy = bs[:12], bs[12]
    around = [dict(copy.deepcopy(b), turn=float(30 * i), range=12.5) for i, b in enumerate(bolts)]
    focus = [dict(copy.deepcopy(b), turn=0.0, pierce=1, width=0.6) for b in bolts]
    ext = [dict(copy.deepcopy(bolts[i % 12]), t=round(1.5 + 0.1 * i, 2), turn=float(30 * i), range=12.5, ext_only=True) for i in range(6)]
    heavy_end = dict(copy.deepcopy(heavy), at_end=0.15)
    beam = {"t": heavy["t"], "shape": "line", "from": 0.5, "length": 14.0, "width": 2.0, "mul": heavy["mul"], "knock": 1.0,
            "look": "overheat_beam"}
    S[k, "a"] = P(defs={"strikes": around + [heavy]}, note="몸을 돌리며 열두 발을 둘레 전체(30°씩, 12.5m)에, 굵은 한 발은 앞으로")
    S[k, "b"] = P(defs={"strikes": focus + [heavy]}, note="열두 발을 커서 한 줄로 모음(하나씩 꿰뚫음)")
    S[k, "a2"] = P(defs={"strikes": around + ext + [heavy_end], "extend": {"on": "kill", "need": 1, "per_hit": 0.1, "max": 0.6}},
                   note="a + 쓰러뜨릴 때마다 0.1초(0.6초까지) 더 쏨 — 늘어난 동안 0.1초마다 한 발씩 더(여섯까지), 굵은 한 발은 끝에")
    S[k, "b2"] = P(defs={"strikes": focus + [beam]}, note="b + 마지막 한 발이 14m 빛 포(너비 2m, 모두 꿰뚫음)")

    # ---- 유령 보법(바람 0.11 + 잔상 여섯 × (놓일 때 + 끝))
    k = H + "jaengeoleum"
    S[k, "a"] = P(patch={"strikes.1.ghosts.max": 10, "strikes.1.ghosts.every": 0.3, "strikes.1.ghosts.spread": True,
                         "strikes.1.ghosts.shot.pierce": 2, "strikes.1.ghosts.end.pierce": 2},
                  note="잔상 열(0.3초마다), 잔상마다 아직 안 겨눈 적부터 돌아가며, 줄지어 겨눈 살이 셋까지 꿰뚫음")
    fast = {"strikes.1.time": 1.5, "strikes.1.haste": 0.8, "strikes.1.ghosts.every": 0.25}
    S[k, "b"] = P(patch=fast, note="1.5초로 짧고 0.8배 빨라짐, 잔상 여섯(0.25초마다)")
    S[k, "a2"] = P(patch={"strikes.1.ghosts.max": 10, "strikes.1.ghosts.every": 0.3, "strikes.1.ghosts.spread": True,
                          "strikes.1.ghosts.shot.pierce": 2, "strikes.1.ghosts.end.pierce": 2, "strikes.1.ghosts.end.to": "surround",
                          "strikes.1.ghosts.end.ring": 3.0}, note="a + 끝에 잔상들이 가장 가까운 적을 3m로 둘러싸고 쏨")
    S[k, "b2"] = P(patch=dict(fast, **{"strikes.1.ghosts.end.swap": True}), note="b + 끝에 가장 먼 잔상 자리로 옮겨 가 모두 한 번 더")

    # ---- 작열 유탄(유탄 둘 × 세 번 튐)
    k = H + "bulttong"
    gr = st("bulttong")[0]

    def grenades(turns, rk=1.0, **kw):
        out = []
        for tn in turns:
            g = copy.deepcopy(gr)
            g["turn"] = float(tn)
            g["hops"]["rs"] = [round(x * rk, 3) for x in g["hops"]["rs"]]
            g["hops"].update(kw)
            out.append(g)
        return out

    one_total = round(sum(gr["hops"]["muls"]), 3)
    big = copy.deepcopy(gr)
    big["turn"] = 0.0
    big["hops"].update({"pts": [[6.5, 0.0]], "first": 0.4, "rs": [gr["hops"]["rs"][0]], "muls": [round(one_total * 2, 3)], "knock": 1.0,
                        "pop": {"r": 4.5, "k": 1.2, "knock": 1.2}})
    sticky = [{"t": 0.3, "shape": "proj", "count": 1, "spread": 0, "turn": float(tn), "speed": 26, "range": 10, "width": 0.8, "pierce": 0,
               "mul": 0.1, "knock": 0.2, "style": "grenade", "meet": True,
               "on_hit_pop": {"sync": 1.0, "r": round(gr["hops"]["rs"][0] * 1.23, 2), "mul": one_total, "knock": 1.0, "look": "grenade_stick"}} for tn in (6.0, -6.0)]
    S[k, "a"] = P(defs={"strikes": grenades((30, 10, -10, -30), 1.25)}, note="유탄 넷이 흩어져(±10°·±30°), 터짐 1.25배")
    S[k, "b"] = P(defs={"strikes": [big]}, note="유탄 하나가 커서 자리에서 한 번만 세게(둘이 세 번 튄 몫을 한 번에, 눌러 담아 둘레는 첫 튐 2.6m)")
    S[k, "a2"] = P(defs={"strikes": grenades((30, 18, 6, -6, -18, -30), 1.34, chain={"k": 1.0, "reach": 0.5})},
                   note="a + 유탄 여섯(±6°·±18°·±30°, 터짐 1.34배), 쏘아 터뜨린 유탄의 불꽃 안 다른 유탄이 남은 몫 그대로 함께 터짐")
    S[k, "b2"] = P(defs={"strikes": sticky}, note="유탄 둘이 맞힌 적에 붙어 늦어도 1초 뒤 한꺼번에 3.2m(b의 1.23배)로 터짐")

    # ---- 역천 강하(커서 자리 살비 여섯 + 내려섬)
    k = H + "gongjungjebi"
    gj = st("gongjungjebi")
    rain, land = gj[0], gj[6]
    long_rain = [dict(copy.deepcopy(rain), t=round(0.25 + 0.1 * i, 2)) for i in range(14)]
    hang = {"time": 1.95, "cancel": 1.9, "iframe": 1.85, "leap_from": 1.6, "leap_to": 1.85}
    land_a = dict(copy.deepcopy(land), t=1.86)
    land_b = dict(copy.deepcopy(land), radius=3.5, mul=round(land["mul"] * 1.6, 3), knock=1.2, stun=0.3, look="dive_stomp")
    S[k, "a"] = P(defs=dict(hang, strikes=long_rain + [land_a]), note="1초 더 떠서 0.1초마다 열네 번, 1.95초")
    S[k, "b"] = P(defs={"strikes": [copy.deepcopy(s) for s in gj[:6]] + [land_b]}, note="내려설 때 발로 내리찍음(둘레 3.5m, 1.6배)")
    again = [dict(copy.deepcopy(rain), t=round(1.95 + 0.06 * i, 2)) for i in range(6)]
    S[k, "a2"] = P(defs=dict(hang, time=2.55, cancel=2.5, strikes=long_rain + [land_a] + again + [dict(copy.deepcopy(land), t=2.4)]),
                   note="a + 내려선 뒤 한 번 더 같은 자리에 살 여섯 + 내려섬(두 번째 솟는 몸 움직임은 연출 때)")
    halt = {"t": 0.3, "shape": "circle", "radius": 4.0, "spot": True, "mul": 0.2, "knock": 0.0, "stun": 1.0, "look": "sky_halt"}
    fall = {"t": 1.3, "shape": "circle", "radius": 4.0, "spot": True, "mul": round(rain["mul"] * 6, 3), "knock": 1.0, "look": "arrows_fall"}
    S[k, "b2"] = P(defs=dict(hang, strikes=[halt, fall, dict(land_b, t=1.86)]),
                   note="b + 커서 자리 4m 적이 1초 멎고 그동안 모인 살이 한꺼번에 떨어짐")

    # ---- 가시 지옥(쐐기 셋, 하나가 솟으면 셋이 함께 + 꿰인 적을 쏘면 가시가 자람)
    k = H + "bamsongi"
    tr = st("bamsongi")[1]
    line5 = [dict(copy.deepcopy(tr), off=[x, 0.0], max=5) for x in (2.0, 3.5, 5.0, 6.5, 8.0)]
    deep = []
    for s0 in st("bamsongi"):
        s0["snap"]["radius"] = round(s0["snap"]["radius"] * 1.15, 3)
        s0["snap"]["thorn"].update({"t": 4.0, "r": round(s0["snap"]["thorn"]["r"] * 1.3, 3)})
        deep.append(s0)
    spread = {"r": 4.0, "n": 2, "cap": 12, "t": 2.0}
    line5s = copy.deepcopy(line5)
    for s0 in line5s:
        s0["snap"]["thorn"]["spread"] = spread
    S[k, "a"] = P(defs={"strikes": line5}, note="쐐기 다섯이 앞 2~8m 한 줄")
    S[k, "b"] = P(defs={"strikes": deep}, note="가시 둘레 1.15배, 꿰인 시간 4초·다시 자라는 둘레 1.3배")
    S[k, "a2"] = P(defs={"strikes": line5s}, note="a + 다시 자란 가시 둘레 4m 적 둘에게 새 가시(열둘까지)")
    S[k, "b2"] = P(defs={"strikes": copy.deepcopy(deep), "execute": {"below": 0.3, "k": 2.0}},
                   note="b + 생명 30% 아래는 두 배(닫히는 가시)")

    # ---- 광란 탄환(2초 동안 0.1초마다 하나씩 + 받아 두 발)
    k = H + "twibap"
    S[k, "a"] = P(patch={"strikes.0.time": 3.0}, note="3초 동안(서른 발)")
    strong = {"strikes.0.time": 1.0, "strikes.0.end_proj.mul": round(A["twibap"]["strikes"][0]["end_proj"]["mul"] * 3, 3)}
    S[k, "b"] = P(patch=strong, note="1초만 돌고(열 발) 받는 두 발이 세 배")
    ring = {"t": 0.3, "shape": "zone", "kind": "bolt_ring", "follow": True, "r": 6.0, "time": 3.0, "tick": 0.25,
            "mul": A["twibap"]["strikes"][0]["mul"], "knock": 0.05}
    S[k, "a2"] = P(patch={"strikes.0.time": 3.0}, add=[ring], note="a + 머리 위 살의 고리가 나를 따라 둘레 6m를 0.25초마다")
    S[k, "b2"] = P(patch=dict(strong, **{"strikes.0.end_proj.count": 12, "strikes.0.end_proj.spread": 330, "strikes.0.end_proj.turn": 15.0,
                                         "strikes.0.end_proj.pierce": -1}),
                   note="b + 받으며 한 바퀴 돌아 굵은 살 열둘이 둘레를 모두 꿰뚫음")

    # ---- 룬 과충전포(14m 줄기 1.5초)
    k = H + "jangdaebi"
    bm = st("jangdaebi")[0]
    two = [dict(copy.deepcopy(bm), turn=float(d)) for d in (15, -15)]
    sweep = {"every": 0.3, "at": 0.6, "delay": 0.8, "r": 1.5, "line": True, "mul": round(bm["mul"] * 1.2, 3), "max": 5}
    S[k, "a"] = P(defs={"strikes": two}, note="줄기 둘이 커서에서 ±15° 벌어져 따라 돎")
    S[k, "b"] = P(patch={"strikes.0.r": 1.0, "strikes.0.length": 18.0}, note="너비 2m로 가늘고 18m")
    S[k, "a2"] = P(defs={"strikes": [dict(copy.deepcopy(s), sweep_pop=sweep) for s in two]},
                   note="a + 줄기마다 0.3초마다 그때 훑던 줄 전체가 0.8초 뒤 터짐(다섯 번)")
    S[k, "b2"] = P(patch={"strikes.0.r": 1.0, "strikes.0.length": 18.0,
                          "strikes.0.end_hit": {"far": True, "mul": 2.0, "radius": 3.5, "knock": 1.2, "look": "overload"}},
                   note="b + 다 뿜은 뒤 줄기 위 커서 거리(18m까지)에서 3.5m 번개 구가 터짐")

    # ---- 성좌 난사(빛 살 + 별 열둘 · 줄 4초 + 별 쏘기)
    k = H + "geomijul"
    gp, gz = st("geomijul")

    def sky(n, r, links, tick=None, **stk):
        rg = _hx_ring(n, r, None)
        p = dict(copy.deepcopy(gp), count=n, spread=rg["spread"], turn=rg["turn"], range=r)
        z = copy.deepcopy(gz)
        z["stars"].update({"n": n, "spread": rg["spread"], "turn": rg["turn"], "r": r, "link": links}, **stk)
        z["r"] = r + 3.0
        if tick:
            z["tick"] = tick
        return [p, z]

    S[k, "a"] = P(defs={"strikes": sky(18, 9.0, [7, 9])}, note="별 열여덟이 9m에(일곱 칸 건너 + 맞은편)")
    S[k, "b"] = P(defs={"strikes": sky(15, 5.0, [4, 7], tick=0.2)}, note="별 열다섯이 5m에 촘촘히(네 칸·일곱 칸 건너), 0.2초마다")
    S[k, "a2"] = P(defs={"strikes": sky(18, 9.0, [7, 9], spin=30.0)}, note="a + 별자리가 초당 30° 돎")
    S[k, "b2"] = P(defs={"strikes": sky(15, 5.0, [4, 7], tick=0.2, fall={"r": 2.0, "mul": 0.4, "knock": 0.6})},
                   note="b + 끝에 남은 별이 모두 제자리로 떨어짐(2m)")

    # ---- 폭풍의 질주자(달릴수록 세 단계 바람 + 멈추면 터짐)
    k = H + "juldaleum"
    rs = A["juldaleum"]["strikes"][0]["wind"]["rs"]
    wide = {"strikes.0.r": round(rs[0] * 1.25, 3), "strikes.0.wind.rs": [round(x * 1.25, 3) for x in rs]}
    S[k, "a"] = P(patch=wide, note="바람 둘레 1.25배")
    S[k, "b"] = P(patch={"strikes.0.wind.stage_t": 0.7}, note="0.7초마다 한 단계(두 배 빨리)")
    S[k, "a2"] = P(patch=dict(wide, **{"strikes.0.wind.trail": {"every": 1.5, "r": 2.0, "t": 2.0, "tick": 0.5, "mul": 0.12}}),
                   note="a + 달린 길 1.5m마다 바람이 2초 남아 0.5초마다")
    S[k, "b2"] = P(patch={"strikes.0.wind.stage_t": 0.7, "strikes.0.wind.burst.angle": 360}, note="b + 멈출 때 사방으로 터짐")

    # ---- 백 개의 그림자(잔상 스물이 끝날 때 커서 자리로 + 터짐)
    k = H + "baramkkot"
    S[k, "a"] = P(patch={"strikes.0.r": 18.0, "strikes.0.ghosts.max": 26, "strikes.0.ghosts.every": 0.15, "strikes.0.ghosts.r": 18.0,
                         "strikes.0.ghosts.end.spread": True, "strikes.0.ghosts.end.over": 6.0, "strikes.0.end_hit.radius": 6.0},
                  note="잔상 스물여섯(0.15초마다), 18m — 끝에 잔상마다 서로 다른 가까운 적을 겨눔(g1.3.365, 없으면 커서 자리)")
    near = {"strikes.0.ghosts.place": "near", "strikes.0.ghosts.ring": 4.0, "strikes.0.ghosts.max": 24, "strikes.0.ghosts.every": 0.165,
            "strikes.0.ghosts.end.to": "near"}
    S[k, "b"] = P(patch=near, note="잔상 스물넷이 가장 가까운 적 둘레 4m에만, 끝에 그 적에게")
    S[k, "a2"] = P(patch={"strikes.0.r": 18.0, "strikes.0.ghosts.max": 26, "strikes.0.ghosts.every": 0.15, "strikes.0.ghosts.r": 18.0,
                          "strikes.0.ghosts.end.spread": True, "strikes.0.ghosts.end.over": 6.0, "strikes.0.end_hit.radius": 6.0, "strikes.0.ghosts.end.again": 1.0}, note="a + 1초 뒤 잔상들이 한 번 더 쏨")
    S[k, "b2"] = P(patch=dict(near, **{"strikes.0.ghosts.end_dash": {"over": 3.0, "width": 2.0, "mul": 1.2, "knock": 0.6}}),
                   defs={"execute": {"below": 0.3, "k": 2.0}},
                   note="b + 쏘는 동안 잔상들 가운데를 가르며 지나감(1.2) · 생명 30% 아래 두 배")

    # ---- 연쇄 뇌관(뒤로 14m 뇌관 여섯, 마지막이 크게)
    k = H + "olmu"
    ol = st("olmu")
    t0 = ol[0]

    def fuse(n, **kw):
        out = []
        for i in range(n):
            s0 = dict(copy.deepcopy(t0), t=round(0.12 + 0.48 * i / max(n - 1, 1), 3), max=n)
            for kk, vv in kw.items():
                if kk == "snap":
                    s0["snap"].update(vv)
                else:
                    s0[kk] = vv
            out.append(s0)
        return out

    big3 = {"radius": 4.5, "mul": round(t0["snap"]["mul"] * 2.0, 3), "knock": 0.8}
    S[k, "a"] = P(defs={"strikes": fuse(10)}, note="뇌관 열")
    S[k, "b"] = P(defs={"strikes": fuse(3, snap=big3)}, note="뇌관 셋, 4.5m·두 배")
    S[k, "a2"] = P(defs={"strikes": fuse(10, rewind={"gap": 0.12, "r": 3.0, "mul": round(t0["snap"]["mul"] * 0.5, 3)})},
                   note="a + 마지막이 터진 뒤 거꾸로 0.12초마다 한 번 더(반)")
    S[k, "b2"] = P(defs={"strikes": fuse(3, chain_gap=0.0, snap=dict(big3, launch=1.0, then={
        "delay": 0.6, "shape": "circle", "radius": 3.0, "mul": round(t0["snap"]["mul"] * 1.3, 3), "knock": 0.3, "look": "air_shot"}))},
                   note="b + 한꺼번에 터져 띄우고 0.6초 뒤 공중의 적을 쏘아 맞힘")

    # ---- 사냥터 붕괴(문양 스물넷 · 한 적 넷 + 무너짐)
    k = H + "beoljip"
    S[k, "a"] = P(patch={"strikes.0.rings": [[4.0, 8, 0.0], [8.5, 12, 15.0], [13.0, 16, 11.25]]}, note="문양 서른여섯(8·12·16)")
    tight = {"strikes.0.rings": [[2.5, 7, 0.0], [5.0, 9, 20.0], [7.5, 11, 8.0]], "strikes.0.n_ref": 7,
             "strikes.1.r": 9.0, "strikes.1.end_hit.radius": 9.0}
    S[k, "b"] = P(patch=tight, note="문양 스물일곱이 7.5m 안에 겹쳐(한 적 일곱), 무너짐 9m")
    S[k, "a2"] = P(patch={"strikes.0.rings": [[4.0, 8, 0.0], [8.5, 12, 15.0], [13.0, 16, 11.25]],
                          "strikes.0.snap.revive": {"t": 2.0, "life": 3.0, "arm": 0.3}}, note="a + 터진 문양이 2초 뒤 한 번 다시 켜짐(3초)")
    pillar = {"t": 0.5, "shape": "zone", "kind": "sky_pillar", "r": 3.0, "time": 5.3,
              "end_hit": {"mul": 2.5, "radius": 3.5, "knock": 1.5, "launch": 1.0, "look": "sky_pillar"}}
    S[k, "b2"] = P(patch=tight, add=[pillar], note="b + 조여 온 가운데서 불기둥이 치솟음(3.5m, 2.5)")

    for (aid, key), r in REAL_HX.items():
        S[H + aid, key]["real"] = r
