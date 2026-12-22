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
    ("barammaki", "b2"): 0.669,   # 넘어뜨림은 벽 앞만(0.86·0.89, --shoot)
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
        _line(1.36, 2.2, length=9.0, width=8.0, knock=2.2, frm=0.0, stun=0.4, look="tidal_wall"),
        {"t": 1.52, "shape": "circle", "at": 6.0, "radius": 4.0, "mul": 1.2, "knock": 1.0, "launch": 0.8, "look": "tidal_fall"}]},
        note="앞 셋은 작게 모이고(파도가 뭉침) 넷째가 너비 8m 성벽 파도 + 무너지는 자리 원")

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
                                      "strikes.1.mul": 0.15, "strikes.1.knock": 1.5}),
                   note="벽이 3초 동안 9m 나아가며 0.5초마다 닿은 적을 밀어냄")
    fall = {"time": 0.7, "cancel": 0.6, "strikes": [
        {"t": 0.3, "shape": "line", "from": 1.0, "length": 8.0, "width": 10.0, "mul": 3.0, "knock": 3.0, "stun": 0.5,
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
    S[k, "a"] = P(patch={"strikes.0.angle": 360, "strikes.1": ring})
    S[k, "b"] = P(real=1.3, patch={"strikes.1.per_block": 0.4}, note="막을 때 +40%(두 배 빠르기) — 세 번 막을 때 시트 1.3배")
    piece = {"t": 0.8, "shape": "line", "from": 0.5, "length": 12.6, "width": 4.0, "mul": 4.2, "knock": 3.0, "stun": 0.5,
             "per_block": 0.2, "block_cap": 8}
    S[k, "a2"] = P(real=0.25, patch={"strikes.0.angle": 360, "strikes.1": dict(piece, turn=0)},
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
    S[k, "b"] = P(defs={"strikes": _gates(8, 5.0, 0.3, 0.05) + [cage(6.0, 0.25)]}, note="반지름 5m, 빛줄기 0.25초마다")
    S[k, "a2"] = P(defs={"strikes": _gates(12, 10.0, 0.3, 0.035) + [cage(11.25, 0.5)],
                         "after": [{"t": 1.7 + j, "at": "self", "p": {"shape": "circle", "radius": 3.5, "mul": 1.0, "knock": 0.5,
                                                                    "stun": 0.3, "look": "bar_fall"}} for j in range(3)]},
                   note="가둔 동안 1초마다 가운데로 문 하나")
    dark = dict(cage(6.0, 0.25), vuln=0.15)
    S[k, "b2"] = P(defs={"strikes": _gates(8, 5.0, 0.3, 0.05) + [dark],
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
    S[k, "b"] = P(patch={"zig.turn": 0.0, "strikes.0.width": 3.4, "strikes.1.width": 3.4}, note="꺾지 않고 27m 한 줄")
    S[k, "a2"] = P(patch=dict(five, **{"strikes.1.star": {"width": 2.4, "mul": 0.6, "knock": 0.6}}),
                   note="하나 건너 꺾인 자리끼리 이은 빛줄 넷")
    S[k, "b2"] = P(patch={"zig.turn": 0.0, "strikes.0.width": 3.4,
                          "strikes.1": {"t": 1.0, "shape": "circle", "radius": 4.5, "mul": 3.5, "knock": 2.0, "launch": 1.0,
                                        "stun": 0.4, "look": "three_gates"}},
                   defs={"execute": {"below": 0.33, "k": 2.0}}, note="세 문이 끝자리로 모여 부딪침 + 생명 33% 아래 두 배")

    # ---- 잰 몫(tests/evo_bot.gd --weapon=sns, 막는 기술은 --block, 천벽은 --shoot): 한 적이 실제로 맞는 몫
    for (aid, key), r in REAL_SNS.items():
        S[B + aid, key]["real"] = r

    # ---- 룬 변화: 꺾인 자리마다(삼연 돌파 끝 효과)
    for fam in ("ember", "blade", "bolt"):
        F[B + "mulkko", fam] = {"at": "zig"}
