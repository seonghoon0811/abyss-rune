"""네임드가 지닌 물건(g1.3.210) — abbey_kit.makers()가 더한다. 수도원의 이름 있는 망자마다 하던 일의 물건을 몸에 지고 있다.

좌표: 원점 = 등뼈(spine_03, 땅에서 약 1.31m), 앞 = -y, 등 = +y, 위 = +z. 어깨 약 z 0.14, 정수리 약 z 0.5, 등 겉면 약 y 0.13.
멀리서 실루엣으로 읽혀야 하므로 몸보다 넓거나 높게, 덩어리는 둘셋으로."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector, noise

import abbey_kit as A

UP = Vector((0, 0, 1))
def V(*a): return Vector(a)
def _beam(bm, p, q, w, h, m): A.C._beam(bm, V(*p), V(*q), w, h, m)
def _at(bm, before, m): A._xf(bm, before, m)
def _rot(ax, d): return Matrix.Rotation(math.radians(d), 4, ax)
def _T(*p): return Matrix.Translation(p)


def _tube(bm, prof, mat, n=24, at=(0, 0), cap0=True, cap1=True):   # 여섯 모 이하는 일부러 각진 것(결정), 나머지는 둥글게
    A._tube(bm, prof, mat, n if n <= 6 else max(n, 16), at, cap0, cap1)
def _hoop(bm, r0, r1, z0, z1, mat, n=12, at=(0, 0)): A._hoop(bm, r0, r1, z0, z1, mat, n if n <= 6 else max(n, 18), at)


# 겉면 다듬기(g1.3.489): 재질마다 [흔들림 m, 흔들림 결 1/m, 나누는 길이 m]. 칼로 자른 상자처럼 보이지 않게 이 빠지고 휘고 모서리가 닳는다.
ROUGH = {A.ST: (.013, 7.0, .11), A.RS: (.016, 6.0, .11), A.BK: (.010, 8.0, .11), A.WD: (.007, 4.0, .15), A.IR: (.004, 6.0, .16),
         A.AL: (.003, 5.0, .16), A.GG: (.002, 6.0, .2), A.UR: (.006, 5.0, .12), A.CL: (.012, 5.0, .10), A.GC: (.010, 6.0, .10), A.PA: (.006, 9.0, .10), len(A.MATS): (.006, 6.0, .14)}


def _islands(bm) -> list:
    seen, out = set(), []
    for f0 in bm.faces:
        if f0 in seen: continue
        seen.add(f0); todo, isl = [f0], []
        while todo:
            f = todo.pop(); isl.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); todo.append(g)
        out.append(isl)
    return out


def _carve(bm) -> None:
    """덩어리마다 나누고 흔들고 모서리를 깎는다. 깎은 면에는 wear = 1을 적어 게임 셰이더가 닳은 자리로 그린다."""
    bm.verts.ensure_lookup_table(); bm.normal_update()
    wear = bm.faces.layers.float.new("wear")
    for isl in _islands(bm):
        mat = isl[0].material_index
        if mat not in ROUGH: continue
        amp, freq, cut = ROUGH[mat]
        vs = list({v for f in isl for v in f.verts})
        ext = sorted(max(v.co[i] for v in vs) - min(v.co[i] for v in vs) for i in range(3))
        thin = min(min(e.calc_length() for f in isl for e in f.edges), .2)     # 가장 짧은 변 = 얇은 쪽
        if ext[2] < .09: continue                                             # 못·사슬 마디·알갱이는 그대로
        es = {e for f in isl for e in f.edges}
        for _ in range(3):
            long = [e for e in es if e.is_valid and e.calc_length() > cut * 1.5]
            if not long: break
            r = bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
            es |= {g for g in r["geom"] if isinstance(g, bmesh.types.BMEdge)}
        es = {e for e in es if e.is_valid}
        vs = list({v for e in es for v in e.verts})
        a = min(amp, thin * .22)
        for v in vs: v.co += noise.noise_vector(v.co * freq) * a
        bm.normal_update()
        off = min(.011 if mat in (A.ST, A.RS, A.BK) else .006, thin * .24)
        sharp = [e for e in es if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(38)]
        if sharp:
            r = bmesh.ops.bevel(bm, geom=sharp, offset=off, segments=1, affect='EDGES', clamp_overlap=True)
            for f in r["faces"]: f[wear] = 1.0


def _smooth(o):
    """둥근 것은 매끈하게, 각진 모서리는 각지게."""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()
    for f in bm.faces: f.smooth = True
    for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0.0) < math.radians(30)
    bm.to_mesh(o.data); bm.free()
    return o


def _done(name, bm): _carve(bm); return _smooth(A._done(name, bm))


def _straps(bm, m=None):                      # 앞가슴을 가로지르는 끈 둘(짐이 떠 보이지 않게)
    m = A.WD if m is None else m
    for s in (-1, 1):
        pts = [(s * .15, .12, .13), (s * .15, .02, .2), (s * .14, -.12, .1), (s * .1, -.16, -.12), (s * .16, .02, -.3), (s * .12, .12, -.25)]
        for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .05, .02, m)


def nm_millstone(s):
    bm = bmesh.new(); b = set(bm.verts)
    _tube(bm, [(-.09, .5), (-.07, .54), (.07, .54), (.09, .5)], A.ST, 20)
    _hoop(bm, .1, .17, .08, .12, A.IR, 8); _hoop(bm, .53, .57, -.03, .03, A.IR, 16)
    for k in range(10): d = V(math.cos(math.tau * k / 10), math.sin(math.tau * k / 10), 0); A.C._beam(bm, d * .2 + UP * .092, d * .47 + UP * .092, .025, .02, A.DK)
    _at(bm, b, _T(.05, .3, .02) @ _rot('Y', 8) @ _rot('X', -82)); _straps(bm)
    _beam(bm, (-.5, .2, .16), (.5, .2, .2), .07, .07, A.WD)
    return _done('nm_millstone', bm)


def nm_pot(s):
    bm = bmesh.new(); b = set(bm.verts); rng = random.Random(s)
    _tube(bm, [(-.36, .16), (-.28, .34), (-.05, .4), (.18, .36), (.24, .4), (.28, .4)], A.IR, 16, (0, 0), True, False)
    _tube(bm, [(.19, .34), (.2, .02)], A.AS, 14)
    for a in (0, math.pi): _beam(bm, (math.cos(a) * .38, 0, .12), (math.cos(a) * .52, 0, .16), .05, .05, A.IR)
    for k in range(5): A.K2._rock(bm, rng, V(rng.uniform(-.2, .2), rng.uniform(-.2, .2), .22), V(.08, .07, .05), A.WA)
    _at(bm, b, _T(0, .44, .1) @ _rot('X', -14))
    _straps(bm)   # 국자는 손에(nm_h_ladle)
    return _done('nm_pot', bm)


def nm_ledger(s):
    """돌 명부 셋을 부챗살로 진 서기: 셈 금이 금빛으로."""
    bm = bmesh.new(); rng = random.Random(s)
    for i, (x, a, h) in enumerate(((-.3, 24, .95), (.3, -24, .88), (0, 0, 1.15))):
        b = set(bm.verts); A._box(bm, (0, 0, h / 2), (.36, .06, h), A.BK if i == 2 else A.ST, 0, .02)
        for r in range(int(h / .13) - 1):
            for c in range(rng.randint(2, 5)): x0 = -.13 + c * .055; A.T._strip(bm, V(x0, .034, .1 + r * .13), V(x0, .034, .18 + r * .13), V(0, 1, 0), .016, A.GG if i == 2 else A.CI)
        _at(bm, b, _T(x * .5, .2 + .05 * (i == 2), -.32) @ _rot('Y', -a) @ _rot('X', -7))
    _straps(bm, A.GC); _beam(bm, (-.3, .19, 0), (.3, .19, 0), .05, .04, A.AL)
    return _done('nm_ledger', bm)


def nm_climber(s):
    """담을 넘으려던 순례자: 등에 말뚝 다발과 밧줄 똬리."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(6):
        a = math.radians(-50 + 20 * k); l = rng.uniform(.75, 1.05); _beam(bm, (math.sin(a) * -.12, .18, -.28), (math.sin(a) * l, .24 + rng.uniform(-.04, .05), -.28 + math.cos(a) * l), .045, .045, A.WD)
        _beam(bm, (math.sin(a) * l, .24, -.28 + math.cos(a) * l), (math.sin(a) * (l + .16), .24, -.28 + math.cos(a) * (l + .16)), .03, .03, A.IR)
    for k in range(3):
        b = set(bm.verts); _hoop(bm, .17, .215, -.02, .02, A.GC, 14); _at(bm, b, _T(.02 * k, .27 + .035 * k, -.12) @ _rot('X', 84 + 5 * k))
    _straps(bm, A.GC)
    return _done('nm_climber', bm)


def nm_crowpole(s):
    """까마귀 먹이꾼의 깃 어깨 덧옷(먹이 장대는 g1.3.405부터 손에 쥔다 — nm_h_crowpole)."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):                                                                         # 깃 어깨 덧옷
        a = math.radians(-80 + 20 * k); _beam(bm, (math.sin(a) * .16, .1, .16), (math.sin(a) * .46, .22, .1 - .2 * math.cos(a) + rng.uniform(-.05, .05)), .1, .02, A.BK)
    _straps(bm)
    return _done('nm_crowpole', bm)


def nm_gravestone(s):
    bm = bmesh.new()
    for x, a, h, m in ((-.2, 9, 1.05, A.ST), (.24, -13, .85, A.RS)):
        b = set(bm.verts); A._box(bm, (0, 0, h / 2), (.42, .13, h), m, 0, .04); A._eclipse(bm, _T(0, .07, h * .72) @ _rot('X', -90), .13)
        for r in range(3): A.T._strip(bm, V(-.13, .068, .16 + r * .09), V(.13 - .05 * r, .068, .16 + r * .09), V(0, 1, 0), .02, A.DK)
        _at(bm, b, _T(x, .22, -.42) @ _rot('Y', a) @ _rot('X', -6))
    for z in (-.18, .14): _beam(bm, (-.46, .3, z), (.48, .3, z + .03), .035, .02, A.IR)
    _straps(bm, A.IR)   # 삽은 손에(nm_h_shovel)
    return _done('nm_gravestone', bm)


def nm_halo(s):
    """떨어진 고리등이 어깨에 걸린 채: 켜진 초 여덟."""
    bm = bmesh.new(); rng = random.Random(s); b = set(bm.verts)
    _hoop(bm, .66, .78, -.04, .05, A.AL, 16)
    for k in range(4): d = V(math.cos(math.tau * (k + .5) / 4), math.sin(math.tau * (k + .5) / 4), 0); A.C._beam(bm, d * .2, d * .68, .06, .04, A.AL)
    for k in range(9):
        a = math.tau * k / 9; x, y = math.cos(a) * .72, math.sin(a) * .72; _tube(bm, [(.05, .05), (.08, .07)], A.IR, 7, (x, y)); A._candle(bm, x, y, .08, rng.uniform(.1, .24), k % 4 != 3)
    _at(bm, b, _T(0, .03, .2) @ _rot('X', -9) @ _rot('Y', 7))
    p = V(.5, .5, .2)
    for k in range(8): q = p + V(rng.uniform(-.02, .03), .015, -.1); A.C._beam(bm, p, q, .03, .05 if k % 2 else .025, A.IR); p = q
    return _done('nm_halo', bm)


def nm_wick(s):
    """심지 다발 여섯이 공작 꼬리처럼 펼쳐지고 끝마다 불씨."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):
        a = math.radians(-72 + 18 * k); l = 1.0 - .1 * abs(k - 4) / 2; p = V(math.sin(a) * .1, .18, -.1)
        for i in range(4):
            q = V(math.sin(a) * l * (i + 1) / 4, .18 + .1 * math.sin(i * .9), -.1 + math.cos(a) * l * (i + 1) / 4 - .02 * i * i); A.C._beam(bm, p, q, .06 - .008 * i, .06 - .008 * i, A.PA if k % 2 else A.WX); p = q
        _tube(bm, [(p.z, .012), (p.z + .06, .035), (p.z + .15, .004)], A.FL, 6, (p.x, p.y))
    b = set(bm.verts); _hoop(bm, .13, .2, -.03, .04, A.AL, 12); _at(bm, b, _T(0, .2, -.05) @ _rot('X', 90))
    for k in range(5): _beam(bm, (-.2 + .1 * k, .17, -.18), (-.24 + .12 * k, .24, -.75 - .06 * (k % 2)), .05, .03, A.PA)
    _straps(bm, A.GC)
    return _done('nm_wick', bm)


def nm_watchlamp(s):
    """꺼지지 않은 파수 등불: 등 뒤 합금 늑골 끝에 걸린 큰 등."""
    bm = bmesh.new()
    pts = [(0, .16, -.3), (0, .32, .3), (0, .34, .85), (0, .16, 1.2), (0, -.12, 1.3)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .1, .08, A.AL)
    _beam(bm, (0, -.12, 1.3), (0, -.12, 1.16), .02, .02, A.IR); at = (0, -.12)
    _tube(bm, [(1.1, .2), (1.16, .13)], A.AL, 8, at); _tube(bm, [(.72, .18), (.78, .2)], A.AL, 8, at); _tube(bm, [(.79, .08), (.94, .14), (1.08, .07)], A.EM, 8, at)
    for k in range(6): a = math.tau * k / 6; _beam(bm, (math.cos(a) * .17, -.12 + math.sin(a) * .17, .78), (math.cos(a) * .17, -.12 + math.sin(a) * .17, 1.1), .025, .025, A.AL)
    for z in (-.1, .16): _beam(bm, (-.3, .2, z), (.3, .2, z), .08, .05, A.AL)
    for x in (-.3, .3): _beam(bm, (x, .2, -.12), (x * 1.5, .12, .3), .08, .06, A.AL)
    _straps(bm, A.GC)
    return _done('nm_watchlamp', bm)


def nm_yoke(s):
    """재 통을 양쪽에 멘 멜대."""
    bm = bmesh.new(); rng = random.Random(s); _beam(bm, (-.95, .1, .2), (.95, .1, .24), .08, .07, A.WD)
    for x, sc in ((-.86, 1.35), (.86, 1.2)):
        for d in (-.12, .12): _beam(bm, (x, .1, .2), (x + d, .1, -.2), .02, .02, A.GC)
        A._urn(bm, rng, x, .1, -.78, sc); A._heap(bm, rng, (x, .1), .17, .17, .1)
    _tube(bm, [(-.3, .2), (.1, .24), (.3, .14), (.34, .17)], A.UR, 12, (0, .36)); _straps(bm, A.GC)
    return _done('nm_yoke', bm)


def nm_ember(s):
    """갈라진 가슴에서 타는 불씨: 앞가슴 숯덩이와 등을 뚫고 나온 숯 가시."""
    bm = bmesh.new(); rng = random.Random(s)
    _tube(bm, [(-.2, .02), (-.1, .13), (.02, .16), (.12, .1), (.18, .02)], A.EM, 8, (0, -.16))
    for k in range(8):
        a = math.tau * k / 8 + .2; d = V(math.cos(a), 0, math.sin(a)); A.K2._rock(bm, rng, d * .2 + V(0, -.17, -.02), V(.1, .09, .1), A.BK)
    for k in range(9):
        x = -.4 + .1 * k; h = .75 - 1.1 * abs(x) + rng.uniform(-.06, .1); lean = x * .7
        _beam(bm, (x * .7, .12, .02), (x + lean * .3, .26, .1 + h * .55), .13, .11, A.BK); _beam(bm, (x + lean * .3, .26, .1 + h * .55), (x + lean * .7, .36, .12 + h), .07, .06, A.BK)
        if k % 2 == 0: _beam(bm, (x * .8, .22, .06), (x + lean * .3, .325, .1 + h * .5), .035, .03, A.EM)
    for x in (-.42, .42): A.K2._rock(bm, rng, V(x, 0, .17), V(.19, .17, .13), A.BK); A.K2._rock(bm, rng, V(x, 0, .25), V(.07, .07, .05), A.EM)
    return _done('nm_ember', bm)


def nm_quarry(s):
    """반쯤 새긴 돌이 어깨와 등에 자란 석공: 끝나지 않은 룬 하나가 금빛."""
    bm = bmesh.new(); rng = random.Random(s); b = set(bm.verts)
    A._box(bm, (0, 0, .5), (.82, .24, 1.05), A.RS, 0, .06); A._box(bm, (.1, .02, 1.05), (.5, .2, .3), A.RS, .1, .05)
    for r0, r1, z0 in ((.2, .25, 0),): _hoop(bm, r0, r1, 0, .02, A.GG, 14); _hs = [v for v in bm.verts if v not in b and abs(v.co.z) <= .03 and v.co.xy.length <= .27 and v.co.xy.length >= .15]
    for v in _hs: v.co = V(v.co.x, .125 + v.co.z, .62 + v.co.y)
    A.T._strip(bm, V(0, .13, .3), V(0, .13, .78), V(0, 1, 0), .045, A.GG); A.T._strip(bm, V(-.22, .13, .3), V(-.05, .13, .4), V(0, 1, 0), .035, A.DK)
    _at(bm, b, _T(0, .3, -.45) @ _rot('X', -10) @ _rot('Y', 5))
    for x, k in ((-.46, 1.15), (.46, .95)):
        A.K2._loft(bm, [[V(math.copysign(cx, x) + math.cos(a) * rx * k + rng.uniform(-.012, .012), cy + math.sin(a) * ry * k + rng.uniform(-.012, .012), z) for a in (.3, 1.4, 2.5, 3.6, 4.6, 5.6)] for cx, cy, rx, ry, z in ((.40, .10, .10, .12, .02), (.45, .07, .17, .20, .08), (.45, .08, .18, .19, .20), (.41, .11, .13, .16, .30), (.36, .15, .06, .09, .36))][::1], A.RS)   # 등판에서 어깨까지 한 덩이로 자란 돌
        for i in range(2): A.K2._rock(bm, rng, V(x + math.copysign(.03, x), .02 + .10 * i, .15 + .08 * i), V(.30 * k, .26 * k, .24 * k), A.RS)
    _straps(bm, A.IR)
    return _done('nm_quarry', bm)


def nm_urns26(s):
    """이름 스물여섯을 새긴 작은 단지들이 등에 산처럼: 앞섶까지 줄줄이."""
    bm = bmesh.new(); rng = random.Random(s); n = 0
    for z in (-.34, -.02, .3, .62): _beam(bm, (-.52 + .1 * max(z, 0), .26, z), (.52 - .1 * max(z, 0), .26, z), .05, .3, A.WD)
    for x in (-.5, .5): _beam(bm, (x, .26, -.36), (x * .82, .26, .95), .06, .06, A.WD)
    for z, c in ((-.33, 7), (-.0, 7), (.32, 6), (.64, 4)):
        for k in range(c): A._urn(bm, rng, (k - (c - 1) / 2) * .145, .26 + (.05 if k % 2 else -.05), z, .52); n += 1
    for k in range(2): A._urn(bm, rng, -.2 + .4 * k, -.18, -.36, .42); n += 1
    assert n == 26, n
    _straps(bm)
    return _done('nm_urns26', bm)


def nm_glass(s):
    """등에 박힌 등불 유리 조각들(굶주린 순례자 엘다): 손이 안 닿는 자리라 아무도 빼 주지 못했다. 빛 도는 큰 조각 셋 + 잔 조각."""
    bm = bmesh.new(); rng = random.Random(s)
    big = ((-.16, .02, -34, 1.1, .3), (.1, .1, 12, 1.35, .34), (.3, -.1, 48, .92, .26), (-.3, -.2, -66, .72, .2), (.02, -.26, -8, .6, .2))
    for i, (x, z, a, h, w) in enumerate(big + tuple((rng.uniform(-.28, .28), rng.uniform(-.34, .14), rng.uniform(-80, 80), rng.uniform(.26, .42), .1) for _ in range(6))):
        b = set(bm.verts); t = .035 if i < 5 else .02; o = rng.uniform(-.25, .25) * w
        A.K2._loft(bm, [[V(-w * .3, -t, -.08), V(w * .3, -t, -.08), V(w * .3, t, -.08), V(-w * .3, t, -.08)], [V(-w * .5, -t, h * .4), V(w * .5, -t, h * .3), V(w * .5, t, h * .3), V(-w * .5, t, h * .4)], [V(o - .01, -t * .4, h), V(o + .02, -t * .4, h * .96), V(o + .02, t * .4, h * .96), V(o - .01, t * .4, h)]], A.LC if i in (0, 1, 2) else A.CI)
        if i < 5: _beam(bm, (-w * .5, 0, h * .36), (o, 0, h), .03, .09, A.AL)   # 창틀이 딸려 온 가장자리
        _at(bm, b, _T(x, .13, z) @ _rot('Y', a) @ _rot('X', -52 + rng.uniform(-8, 8)))
    return _done('nm_glass', bm)


def nm_debts(s):
    """빚 받는 네드: 외상 막대(눈금 새긴 나무쪽) 다발을 부채처럼 지고, 허리께에 쇠돈 꾸러미."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):
        a = math.radians(-64 + 16 * k); l = rng.uniform(.8, 1.1); d = V(math.sin(a), 0, math.cos(a)); c = V(0, .2 + .02 * (k % 2), -.3)
        A.C._beam(bm, c + d * .2, c + d * l, .1, .035, A.WD if k % 3 else A.PA)
        for n in range(rng.randint(3, 7)): q = c + d * (l - .08 - n * .07); A.T._strip(bm, q - d.cross(V(0, 1, 0)) * .04 + V(0, .024, 0), q + d.cross(V(0, 1, 0)) * .04 + V(0, .024, 0), V(0, 1, 0), .018, A.DK)
    b = set(bm.verts); _hoop(bm, .3, .34, -.03, .03, A.IR, 8); _at(bm, b, _T(0, .24, -.16) @ _rot('X', 88))
    for x in (-.3, .34):                                                                     # 돈 꾸러미: 가운데 뚫린 쇠돈을 줄에 꿴 것
        for n in range(11): b = set(bm.verts); _tube(bm, [(-.012, .072), (.012, .072)], A.AL if n % 4 else A.GG, 8); _at(bm, b, _T(x + math.sin(n * .5) * .03, .24, -.2 - n * .036) @ _rot('X', rng.uniform(-14, 14)))
    _straps(bm)
    return _done('nm_debts', bm)


def nm_candles(s):
    """촛농 사제: 어깨에서 머리 뒤까지 층층이 켠 초, 굳은 촛농이 등을 타고 흘러내린다."""
    bm = bmesh.new(); rng = random.Random(s)
    for r, z, n, y in ((.52, .06, 9, .16), (.4, .3, 7, .24), (.24, .54, 5, .3)):
        for k in range(n):
            a = math.radians(-78 + 156 * k / (n - 1)); x = math.sin(a) * r; zz = z + math.cos(a) * .1
            _tube(bm, [(zz - .1, .05), (zz - .03, .1), (zz, .1)], A.WX, 8, (x, y)); A._candle(bm, x, y, zz, rng.uniform(.14, .34), k != n // 2 - 1)
        for k in range(n - 1):
            a0, a1 = (math.radians(-78 + 156 * q / (n - 1)) for q in (k, k + 1)); _beam(bm, (math.sin(a0) * r, y, z + math.cos(a0) * .1 - .05), (math.sin(a1) * r, y, z + math.cos(a1) * .1 - .05), .06, .06, A.IR)
    for k in range(13):                                                                        # 흘러내려 굳은 촛농 줄기
        x = -.42 + k * .07 + rng.uniform(-.02, .02); l = rng.uniform(.3, .85); _tube(bm, [(.1 - l, .012), (.1 - l * .85, .04), (.02, .035), (.12, .055)], A.WX, 6, (x, .19 + rng.uniform(-.02, .04)))
    return _done('nm_candles', bm)


# --- 던지고 굴리고 솟는 것(g1.3.212): 기술이 실제로 날리는 물건. 원점 = 물건 한가운데(솟는 비석은 땅), 원판은 눕힌 채(축 = 위)
def nm_t_mill(s):
    bm = bmesh.new()
    _tube(bm, [(-.09, .5), (-.07, .54), (.07, .54), (.09, .5)], A.ST, 20)
    _hoop(bm, .1, .17, -.12, .12, A.IR, 8); _hoop(bm, .53, .57, -.03, .03, A.IR, 16)
    for k in range(10):
        d = V(math.cos(math.tau * k / 10), math.sin(math.tau * k / 10), 0)
        for z in (-.092, .092): A.C._beam(bm, d * .2 + UP * z, d * .47 + UP * z, .025, .02, A.DK)
    return _done('nm_t_mill', bm)


def nm_t_ring(s):
    bm = bmesh.new(); rng = random.Random(s)
    _hoop(bm, .66, .78, -.04, .05, A.AL, 16)
    for k in range(4): d = V(math.cos(math.tau * (k + .5) / 4), math.sin(math.tau * (k + .5) / 4), 0); A.C._beam(bm, d * .2, d * .68, .06, .04, A.AL)
    for k in range(9): a = math.tau * k / 9; x, y = math.cos(a) * .72, math.sin(a) * .72; _tube(bm, [(.05, .05), (.08, .07)], A.IR, 7, (x, y)); A._candle(bm, x, y, .08, rng.uniform(.1, .24), k % 4 != 3)
    return _done('nm_t_ring', bm)


def nm_t_stone(s):
    bm = bmesh.new(); A._box(bm, (0, 0, .45), (.46, .15, 1.1), A.ST, 0, .05); A._eclipse(bm, _T(0, .08, .72) @ _rot('X', -90), .13)
    for r in range(3): A.T._strip(bm, V(-.13, .078, .2 + r * .09), V(.13 - .05 * r, .078, .2 + r * .09), V(0, 1, 0), .02, A.DK)
    return _done('nm_t_stone', bm)


def nm_t_urn(s):
    bm = bmesh.new(); A._urn(bm, random.Random(s), 0, 0, -.2, 1.5)
    return _done('nm_t_urn', bm)


def nm_t_block(s):
    """다 깎지 못한 룬 벽돌: 한쪽만 다듬어진 돌."""
    bm = bmesh.new(); rng = random.Random(s); A._box(bm, (0, 0, 0), (.62, .5, .5), A.ST, 0, .05)
    for k in range(5): A.K2._rock(bm, rng, V(rng.uniform(-.25, .25), rng.uniform(-.2, .2), rng.uniform(-.25, -.1)), V(.22, .2, .16), A.RS)
    return _done('nm_t_block', bm)


# ---------------------------------------------------------------- 손에 쥔 것(g1.3.405, 성훈 님 12-23 「무기를 정말 들고 있는걸로 가야」)
# 원점 = 오른손이 쥐는 자리, 자루 = +z, 머리가 보는 쪽 = -y(게임에서 +Y·+Z). 몸가짐의 tr·th가 이 틀을 돌린다.

def nm_h_crowpole(s):
    """까마귀 먹이 장대: 굽은 장대 끝 고리에 매단 천 조각과 뼈."""
    bm = bmesh.new(); rng = random.Random(s)
    pts = [(0, .02, -.92), (0, 0, 0), (0, .03, .62), (0, -.08, .98), (0, -.32, 1.1)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .045, .045, A.WD)
    for z in (-.09, .09): _tube(bm, [(z - .02, .034), (z + .02, .034)], A.GC, 8)
    b = set(bm.verts); _hoop(bm, .18, .22, -.02, .02, A.IR, 12); _at(bm, b, _T(0, -.36, .9) @ _rot('Y', 90))
    for k in range(6): A._box(bm, (0, -.2 - k * .064, .7 - .04 * (k % 2)), (.012, .05, rng.uniform(.22, .4)), A.GC if k % 2 else A.PA, 0)
    return _done('nm_h_crowpole', bm)


def nm_h_ladle(s):
    """솥 젓던 긴 국자."""
    bm = bmesh.new()
    _beam(bm, (0, 0, -.4), (0, 0, .82), .042, .042, A.WD)
    for z in (-.36, .74): _tube(bm, [(z - .03, .032), (z + .03, .032)], A.IR, 8)
    b = set(bm.verts); _tube(bm, [(-.09, .05), (-.04, .15), (.07, .18)], A.IR, 12, (0, 0), True, False); _at(bm, b, _T(0, -.1, .9) @ _rot('X', 62))
    return _done('nm_h_ladle', bm)


def nm_h_shovel(s):
    """묘 파는 삽: 넓은 쇠 날."""
    bm = bmesh.new()
    _beam(bm, (0, 0, -.62), (0, 0, .7), .05, .05, A.WD); _beam(bm, (-.1, 0, -.63), (.1, 0, -.63), .045, .045, A.WD)
    _tube(bm, [(.6, .04), (.76, .05)], A.IR, 8)
    A._box(bm, (0, -.02, .92), (.3, .035, .36), A.IR, 0, .012); _beam(bm, (0, -.03, 1.08), (0, -.05, 1.24), .2, .03, A.IR); _beam(bm, (0, -.05, .76), (0, -.05, 1.06), .04, .03, A.IR)
    return _done('nm_h_shovel', bm)


def nm_h_lamppole(s):
    """등불지기의 장대: 머리 위에서 앞으로 굽고, 끝 고리(0, -.36, .98)에 등불(nm_h_lamp)이 매달린다."""
    bm = bmesh.new()
    pts = [(0, .02, -.95), (0, 0, 0), (0, .03, .72), (0, -.08, 1.04), (0, -.36, 1.04)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .045, .045, A.WD)
    for z in (-.86, -.1, .1, .5): _tube(bm, [(z - .025, .034), (z + .025, .034)], A.AL, 8)
    b = set(bm.verts); _hoop(bm, .03, .045, -.01, .01, A.AL, 8); _at(bm, b, _T(0, -.36, 1.0) @ _rot('Y', 90))
    return _done('nm_h_lamppole', bm)


def nm_h_lamp(s):
    """장대 끝 등불: 원점 = 매달린 점, 아래로 늘어진다. 합금 틀 안에 식은 푸른 불."""
    bm = bmesh.new()
    for k in range(3): _beam(bm, (0, 0, -.04 * k), (0, 0, -.04 * k - .035), .024 if k % 2 else .01, .01 if k % 2 else .024, A.IR)
    _tube(bm, [(-.2, .13), (-.12, .03)], A.AL, 8); _tube(bm, [(-.52, .11), (-.48, .13)], A.AL, 8)
    for k in range(4): a = math.tau * (k + .5) / 4; _beam(bm, (math.cos(a) * .11, math.sin(a) * .11, -.48), (math.cos(a) * .11, math.sin(a) * .11, -.2), .018, .018, A.AL)
    _tube(bm, [(-.46, .05), (-.34, .085), (-.22, .03)], A.LC, 6)
    return _done('nm_h_lamp', bm)


RU = len(A.MATS)   # 녹슨 쇠(scrap_rust): 수도원 합금은 어두운 몸 위에서 흰 종이처럼 뜬다(g1.3.479)


def _scrap(name, bm):
    if "scrap_rust" not in A.R.M: A.R.M["scrap_rust"] = A.R._flat_mat("scrap_rust", (0.36, 0.25, 0.18, 1), 0.0, 0.9)
    _carve(bm); return _smooth(A.C._finish(name, bm, A.MATS + ["scrap_rust"], 0.7))


def _links(bm, rng, p, n, w=.05):               # 늘어진 사슬 n마디, 끝 자리를 돌려준다
    for k in range(n):
        q = p + V(rng.uniform(-.012, .012), .004, -.075)
        A.C._beam(bm, p, q, w if k % 2 else .02, .02 if k % 2 else w, A.IR); p = q
    return p


def nm_scrap(s):
    """고철 우두머리의 등짐: 뜯어 낸 쇠판과 수레바퀴, 늘어진 사슬(g1.3.479)."""
    bm = bmesh.new(); rng = random.Random(s)
    for x in (-.24, .24): _beam(bm, (x, .2, -.5), (x * 1.3, .24, .85), .07, .06, A.WD)
    for z in (-.35, .1, .55): _beam(bm, (-.4, .24, z), (.4, .24, z), .06, .05, A.IR)
    for k, (x, z, a, w, h) in enumerate(((-.28, .5, 18, .5, .8), (.3, .35, -24, .46, .9), (.02, .78, 4, .56, .55), (-.1, 0, -10, .6, .5))):
        b = set(bm.verts); A._box(bm, (0, 0, 0), (w, .05, h), RU if k % 2 else A.IR, 0, .015)
        for q in (-1, 1): A._box(bm, (q * w * .36, .035, h * .36), (.05, .03, .05), A.IR, 0)
        _at(bm, b, _T(x, .32 + .05 * k, z) @ _rot('Y', a) @ _rot('X', -5 - 3 * k))
    b = set(bm.verts); _hoop(bm, .36, .44, -.04, .04, A.WD, 14)
    for k in range(5):
        d = V(math.cos(math.tau * k / 5), math.sin(math.tau * k / 5), 0); A.C._beam(bm, d * .05, d * .38, .05, .04, A.WD)
    _at(bm, b, _T(.42, .42, .62) @ _rot('Y', 14) @ _rot('X', 84))
    for x in (-.42, .1, .46): _links(bm, rng, V(x, .42, -.25), 7)
    _straps(bm, A.IR)
    return _scrap('nm_scrap', bm)


def nm_plates(s):
    """껴입은 방패 열두 장: 등과 두 어깨를 비늘처럼 덮는다."""
    bm = bmesh.new(); rng = random.Random(s)
    for r, (n, z, d) in enumerate(((3, -.34, .24), (4, .0, .30), (5, .34, .33))):
        for k in range(n):
            u = (k - (n - 1) / 2) / max(1, (n - 1) / 2); x = u * (.26 + .11 * r); b = set(bm.verts)
            A._tube(bm, [(0, .25), (.035, .24), (.055, .12), (.09, .07), (.10, .03)], RU if (k + r) % 3 else A.WD, 8); A._hoop(bm, .225, .262, -.01, .045, A.IR, 8)
            _at(bm, b, _T(x, d - .16 * u * u * (1 + r * .4) + .02 * (k % 2), z) @ _rot('Z', -u * 48) @ _rot('X', -72 + rng.uniform(-7, 7)))
    _straps(bm, A.IR)
    return _scrap('nm_plates', bm)


def nm_props(s):
    """굴을 받치던 갱목 셋과 작업등, 흙 자루."""
    bm = bmesh.new(); rng = random.Random(s)
    for x0, x1, h in ((-.42, .3, 1.25), (.34, -.34, 1.1), (-.05, .1, 1.45)):
        _beam(bm, (x0, .26, -.55), (x1, .3, h), .13, .12, A.WD); _beam(bm, (x1, .3, h - .1), (x1 * 1.05, .3, h + .02), .16, .15, A.IR)
    b = set(bm.verts); _tube(bm, [(-.3, .1), (-.2, .24), (0, .27), (.18, .2), (.26, .08), (.32, .12)], A.CL, 12); _at(bm, b, _T(.06, .42, -.2) @ _rot('Y', 12))
    for _ in range(6): A.K2._rock(bm, rng, V(rng.uniform(-.12, .2), .42 + rng.uniform(-.08, .1), .12 + rng.uniform(0, .07)), V(.08, .08, .06), A.RS)
    p = V(-.42, .22, .8); _beam(bm, (-.1, .28, .9), p, .05, .04, A.WD); _beam(bm, p, p + V(0, 0, -.12), .02, .02, A.IR)
    _tube(bm, [(.36, .09), (.4, .1), (.66, .1), (.7, .03)], A.IR, 8, (p.x, p.y)); _tube(bm, [(.42, .104), (.62, .104)], A.EM, 8, (p.x, p.y))
    _straps(bm, A.WD)
    return _scrap('nm_props', bm)


def nm_scales(s):
    """통행세를 달던 큰 저울: 한쪽엔 빼앗은 룬 조각, 한쪽엔 추 하나."""
    bm = bmesh.new(); rng = random.Random(s)
    _beam(bm, (0, .24, -.45), (0, .24, 1.12), .09, .08, A.WD)
    _tube(bm, [(1.08, .05), (1.14, .075), (1.28, .01)], A.GG, 6, (0, .24))
    l, r = V(-.82, .24, .92), V(.82, .24, 1.06); A.C._beam(bm, l, r, .07, .06, A.IR)
    for k in range(6):                              # 가로대에 매단 쪽지(받을 몫)
        t = (.12, .24, .36, .62, .74, .86)[k]; c = l.lerp(r, t); h = rng.uniform(.13, .22); _beam(bm, c, c + V(0, .01, -.04 - h), .08, .012, A.PA)
    for e, drop in ((l, .52), (r, .40)):
        c = e + V(0, 0, -drop)
        for k in range(3):
            d = V(math.cos(math.tau * k / 3), math.sin(math.tau * k / 3), 0) * .2; A.C._beam(bm, e, c + d, .012, .012, A.IR)
        _tube(bm, [(c.z - .07, .07), (c.z - .03, .19), (c.z, .24), (c.z + .012, .22)], A.GG, 12, (c.x, c.y))
    a, b = l + V(0, 0, -.50), r + V(0, 0, -.36)
    for _ in range(6): A.K2._rock(bm, rng, a + V(rng.uniform(-.11, .11), rng.uniform(-.11, .11), .02), V(.05, .05, .06), A.LC if rng.random() < .5 else A.RS)
    _tube(bm, [(b.z - .03, .08), (b.z + .08, .065), (b.z + .1, .025), (b.z + .15, .035)], RU, 8, (b.x, b.y))
    _straps(bm, A.WD)
    return _scrap('nm_scales', bm)


def nm_planks(s):
    """뜯어 온 문짝 널판 한 짐과 노루발 지렛대."""
    bm = bmesh.new(); rng = random.Random(s)
    for k in range(9):
        z = -.36 + .1 * k; a = rng.uniform(-.05, .05); w = rng.uniform(.72, .98); x = rng.uniform(-.1, .1)
        _beam(bm, (x - w, .27 + .05 * (k % 3), z - a), (x + w, .27 + .05 * (k % 3), z + a), .035, .15, A.WD)
        if k % 3 == 0: _beam(bm, (x + w - .2, .24, z + a - .05), (x + w - .2, .24, z + a + .06), .09, .03, RU)     # 붙은 채 뜯긴 경첩
    for x in (-.32, .32): _beam(bm, (x, .40, -.46), (x, .40, .56), .05, .03, A.IR)
    pts = [(.36, .46, -.5), (-.28, .46, .72), (-.44, .46, .98), (-.60, .46, 1.0)]
    for p, q in zip(pts, pts[1:]): _beam(bm, p, q, .055, .05, A.IR)
    _straps(bm, A.WD)
    return _scrap('nm_planks', bm)


def nm_bucket(s):
    """뽑아 온 우물 도르래: 기둥 둘, 밧줄 감긴 굴대, 매달린 두레박."""
    bm = bmesh.new(); rng = random.Random(s)
    for x in (-.40, .40): _beam(bm, (x, .3, -.7), (x * .92, .3, .98), .09, .08, A.WD)
    _beam(bm, (-.62, .3, .86), (.66, .3, .86), .06, .06, A.IR)
    b = set(bm.verts); _tube(bm, [(-.32, .10), (.32, .10)], A.WD, 10)
    for k in range(9): z = -.24 + .06 * k; _tube(bm, [(z - .026, .125), (z, .155), (z + .026, .125)], A.CL, 10)
    _at(bm, b, _T(0, .3, .86) @ _rot('Y', 90))
    _beam(bm, (-.62, .3, .86), (-.62, .3, 1.1), .045, .045, A.IR); _beam(bm, (-.62, .3, 1.1), (-.78, .3, 1.1), .045, .045, A.IR)      # 손잡이
    c = V(.62, .3, .16); A.C._beam(bm, V(.62, .3, .86), c + V(0, 0, .3), .03, .03, A.CL)
    for x in (-.16, .16): A.C._beam(bm, c + V(x, 0, .1), c + V(0, 0, .3), .022, .022, A.IR)
    _tube(bm, [(c.z - .22, .12), (c.z + .12, .175), (c.z + .10, .15), (c.z - .1, .12)], A.WD, 12, (c.x, c.y))
    for z, r in ((c.z - .16, .134), (c.z + .06, .172)): _hoop(bm, r - .012, r + .012, z - .02, z + .02, RU, 12, (c.x, c.y))
    _straps(bm, A.WD)
    return _scrap('nm_bucket', bm)


def nm_standard(s):
    """돌아오지 않은 부대의 찢긴 군기와, 임자 없는 투구 셋."""
    bm = bmesh.new(); rng = random.Random(s)
    _beam(bm, (.12, .22, -.5), (.1, .26, 1.75), .06, .06, A.WD)
    _tube(bm, [(1.72, .035), (1.78, .075), (1.88, .06), (2.05, .004)], RU, 6, (.1, .26))
    _beam(bm, (-.32, .27, 1.55), (.52, .27, 1.55), .05, .05, A.IR)
    for k in range(9):                              # 세로로 갈라진 깃발 가닥
        x = -.27 + .092 * k; h = rng.uniform(.45, 1.0); y = .29 + .03 * math.sin(k * 1.7)
        _beam(bm, (x, .28, 1.54), (x + rng.uniform(-.02, .02), y + .05, 1.54 - h * .55), .094, .012, A.GC)
        _beam(bm, (x, y + .05, 1.55 - h * .55), (x + rng.uniform(-.05, .05), y + .02, 1.54 - h), .078, .012, A.GC)
    for x, z in ((-.24, .02), (.02, -.24), (-.22, -.42)):
        b = set(bm.verts); _tube(bm, [(-.02, .19), (.0, .155), (.1, .14), (.17, .085), (.2, .02)], RU, 10)
        _at(bm, b, _T(x, .34, z) @ _rot('X', -52 + rng.uniform(-8, 8)) @ _rot('Z', rng.uniform(0, 60)))
    _straps(bm, A.IR)
    return _scrap('nm_standard', bm)


def nm_logs(s):
    """젖은 장작 지게: 통나무 열둘과 도끼 한 자루."""
    bm = bmesh.new(); rng = random.Random(s)
    for x in (-.34, .34):
        _beam(bm, (x, .2, -.6), (x, .24, .86), .07, .07, A.WD); _beam(bm, (x, .22, -.3), (x, .86, -.22), .06, .06, A.WD); _beam(bm, (x, .84, -.24), (x, .24, .1), .04, .04, A.WD)
    k = 0
    for r, n in enumerate((4, 3, 3, 2)):
        for i in range(n):
            b = set(bm.verts); rr = rng.uniform(.075, .098); h = rng.uniform(.52, .68); _tube(bm, [(-h, rr * .94), (-h + .02, rr), (h - .02, rr), (h, rr * .94)], A.WD, 8)
            _at(bm, b, _T(rng.uniform(-.06, .06), .36 + .16 * i + .06 * (r % 2), -.14 + .175 * r) @ _rot('Y', 90 + rng.uniform(-3, 3)) @ _rot('Z', 37 * k)); k += 1
    _beam(bm, (.44, .3, -.4), (.36, .34, .98), .045, .045, A.WD); _beam(bm, (.36, .34, .9), (.62, .36, .92), .16, .04, RU)
    _straps(bm, A.WD)
    return _scrap('nm_logs', bm)


def nm_collars(s):
    """방울 달린 목줄 걸이: 등에서 두 갈래로 굽은 살에 빈 목줄이 줄줄이."""
    bm = bmesh.new(); rng = random.Random(s)
    for q in (-1, 1):
        pts = [V(q * .06, .22, -.3), V(q * .26, .26, .72), V(q * .44, .26, 1.02), V(q * .76, .24, 1.0), V(q * .98, .22, .8)]
        for i, (p, e) in enumerate(zip(pts, pts[1:])): A.C._beam(bm, p, e, .075 - .012 * i, .06 - .009 * i, A.WD)
        for k, (i, t) in enumerate(((1, .75), (2, .3), (2, .85), (3, 1.0))):
            p = pts[i].lerp(pts[i + 1], t); e = _links(bm, rng, p, 2 + (k * 2 + (q > 0)) % 4, .036)
            b = set(bm.verts); _hoop(bm, .10, .125, -.03, .03, RU, 12); _at(bm, b, _T(e.x, e.y, e.z - .115) @ _rot('Z', rng.uniform(-35, 35)) @ _rot('X', 84))
            _tube(bm, [(e.z - .33, .038), (e.z - .29, .04), (e.z - .25, .02), (e.z - .235, .008)], A.GG, 6, (e.x, e.y))
    _straps(bm, A.WD)
    return _scrap('nm_collars', bm)


def nm_winder(s):
    """태엽 감는 큰 톱니 뭉치: 맞물린 톱니 셋과 등에서 솟은 태엽 열쇠."""
    bm = bmesh.new()

    def gear(x, y, z, r, n, mat):
        b = set(bm.verts); _hoop(bm, r * .66, r, -.04, .04, mat, 16)
        for k in range(n): a = math.tau * k / n; A._box(bm, (math.cos(a) * r * 1.07, math.sin(a) * r * 1.07, 0), (r * .22, r * .24, .07), mat, a)
        for k in range(4): d = V(math.cos(math.tau * k / 4 + .3), math.sin(math.tau * k / 4 + .3), 0); A.C._beam(bm, d * .03, d * r * .7, .05, .05, mat)
        _tube(bm, [(-.07, .06), (.07, .06)], A.GG, 8); _at(bm, b, _T(x, y, z) @ _rot('X', 90))
    gear(-.1, .26, .16, .36, 16, RU); gear(.34, .32, .52, .22, 11, A.IR); gear(.24, .30, -.30, .20, 10, A.IR)
    _beam(bm, (-.1, .2, .16), (-.1, .72, .16), .09, .09, A.IR)
    for x, z in ((-.1, .38), (-.1, -.06)):          # 태엽 열쇠의 두 귀
        b = set(bm.verts); _hoop(bm, .13, .23, -.035, .035, RU, 14); _at(bm, b, _T(x, .74, z) @ _rot('Y', 90))
    _tube(bm, [(.08, .06), (.24, .06)], RU, 8, (-.1, .74))
    _straps(bm, A.IR)
    return _scrap('nm_winder', bm)


def nm_shackles(s):
    """사슬 감독의 족쇄 걸이: 등에서 뿔처럼 벌어진 쇠대에 빈 족쇄가 매달려 있다."""
    bm = bmesh.new(); rng = random.Random(s)
    _beam(bm, (0, .24, -.6), (0, .24, .72), .1, .07, A.IR)
    for q in (-1, 1):
        pts = [V(0, .24, .5), V(q * .42, .28, .86), V(q * .8, .26, .8), V(q * .96, .22, 1.08)]
        for i, (p, e) in enumerate(zip(pts, pts[1:])): A.C._beam(bm, p, e, .08 - .018 * i, .07 - .015 * i, A.IR)
        for k in range(4):
            e = _links(bm, rng, pts[1].lerp(pts[2], k / 3), rng.randint(4, 9))
            b = set(bm.verts); _hoop(bm, .06, .092, -.028, .028, RU, 10); _at(bm, b, _T(e.x, e.y, e.z - .08) @ _rot('X', 84))
    _straps(bm, A.IR)
    return _scrap('nm_shackles', bm)


def nm_horn(s):
    """당직 대장의 소집 나팔: 등에서 어깨 위로 감아 올라 앞을 보고 벌어진 큰 나팔과 당직 패."""
    bm = bmesh.new(); rng = random.Random(s)
    pts = [V(.40 * math.cos(a) - .05, .34 - .004 * k, .28 + .40 * math.sin(a)) for k, a in ((k, math.radians(-60 - 14 * k)) for k in range(17))]
    a, c, d, e = pts[-1], V(.12, .30, .74), V(.24, .16, .92), V(.34, -.16, 1.06)        # 등을 돌아 오른 어깨 위로 넘어온다
    pts += [a * (1 - t) ** 3 + c * 3 * t * (1 - t) ** 2 + d * 3 * t * t * (1 - t) + e * t ** 3 for t in (k / 9 for k in range(1, 10))]
    rows = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); u = t.cross(V(.1, 1, .05)).normalized(); w = t.cross(u)
        rows.append([p + (u * math.cos(g) + w * math.sin(g)) * (.030 + .0018 * i) for g in (math.tau * k / 9 for k in range(9))])
    A.K2._loft(bm, rows, RU, True, True)
    for i in (1, 7, 13, 19): A.K2._loft(bm, [[pts[m] + (q - pts[m]) * g for q in rows[m]] for m, g in ((i, 1.05), (i, 1.4), (i + 1, 1.4), (i + 1, 1.05))], A.GG, True, True)
    b = set(bm.verts); _tube(bm, [(0, .07), (.12, .11), (.22, .19), (.27, .27), (.285, .255), (.2, .15), (.1, .07)], RU, 14); _hoop(bm, .25, .28, .25, .30, A.GG, 14)
    d = (pts[-1] - pts[-2]).normalized(); _at(bm, b, Matrix.Translation(pts[-1]) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4())
    _beam(bm, (-.05, .24, -.5), (-.05, .26, .7), .08, .06, A.IR); _beam(bm, (-.45, .28, .28), (.36, .28, .28), .06, .05, A.IR)
    for k in range(6): x = -.40 + .15 * k; _beam(bm, (x, .30, -.10), (x + rng.uniform(-.02, .02), .34, -.34 - rng.uniform(0, .07)), .10, .02, A.WD)      # 근무자 이름패
    _beam(bm, (-.46, .29, -.10), (.42, .29, -.10), .04, .04, A.IR); _straps(bm, A.IR)
    return _scrap('nm_horn', bm)


def nm_tally(s):
    """화살 세는 틀: 다섯 대씩 묶어 부채처럼 꽂은 화살과 금을 새긴 셈판."""
    bm = bmesh.new(); rng = random.Random(s)
    _beam(bm, (-.42, .24, -.1), (.42, .24, -.1), .08, .06, A.WD); _beam(bm, (-.62, .28, .42), (.62, .28, .42), .05, .05, A.WD)
    for g in range(5):
        a = math.radians(-44 + 22 * g); d, w = V(math.sin(a), .05, math.cos(a)), V(math.cos(a), 0, -math.sin(a)); o = V(-.28 + .14 * g, .27, -.12)
        for k in range(5):
            c = o + w * (k - 2) * .034; ln = rng.uniform(.92, 1.08); A.C._beam(bm, c, c + d * ln, .016, .016, A.WD)
            for q in (-1, 1): A.C._beam(bm, c + d * (ln - .16) + w * q * .012, c + d * (ln - .01) + w * q * .022, .024, .008, A.PA)
        A.C._beam(bm, o + d * .5 - w * .10, o + d * .5 + w * .10, .05, .045, RU)
    b = set(bm.verts); A._box(bm, (0, 0, 0), (.46, .035, .34), A.WD, 0, .01)
    for k in range(9): A._box(bm, (-.18 + .045 * k, .02, .02 if k % 5 != 4 else 0), (.012, .012, .2), A.PA, 0)
    _at(bm, b, _T(0, .36, -.32) @ _rot('X', 6)); _straps(bm, A.WD)
    return _scrap('nm_tally', bm)


MAKERS = [nm_millstone, nm_pot, nm_ledger, nm_climber, nm_crowpole, nm_gravestone, nm_halo, nm_wick, nm_watchlamp, nm_yoke, nm_ember, nm_quarry, nm_urns26, nm_t_mill, nm_t_ring, nm_t_stone, nm_t_urn, nm_t_block, nm_glass, nm_debts, nm_candles, nm_h_crowpole, nm_h_ladle, nm_h_shovel, nm_h_lamppole, nm_h_lamp,
          nm_scrap, nm_plates, nm_props, nm_scales, nm_planks, nm_bucket, nm_standard, nm_logs, nm_collars, nm_winder, nm_shackles, nm_horn, nm_tally]
def makers() -> dict:
    import named_gear   # 머리에 쓴 것과 손에 든 것(g1.3.490)
    import named_gear_b   # 떠도는 사람 아홉(g1.3.556)
    import named_gear_c   # 던전과 균열 깊은 곳의 넷(g1.3.563)
    import named_gear_d   # 새 땅의 이름 있는 적(g1.3.690)
    import named_gear_e   # 무너진 나라의 터(g1.3.691)
    import named_gear_f   # 피리 부는 이벤
    import named_gear_g   # 사슬 왕 가르드
    import named_gear_h   # 불 끄는 마딘
    import named_gear_i   # 잿빛 왕 오슬란
    import named_gear_j   # 대공동 외곽(g1.3.692)
    import named_gear_k   # 얼음 갇힌 저수조(g1.3.695)
    import named_gear_m   # 같은 자리의 나머지 다섯(g1.3.758)
    import named_gear_n   # 짐승과 등의 넷째 기술이 던지는 것(g1.3.803)
    import named_gear_o   # 우두머리급의 다섯째 기술(g1.3.814)
    import named_gear_l   # 이름만 빌려 서 있던 자리(g1.3.750)
    return {f.__name__: (lambda f=f, i=i: f(900 + i)) for i, f in enumerate(MAKERS + named_gear.MAKERS + named_gear_b.MAKERS + named_gear_c.MAKERS + named_gear_f.MAKERS + named_gear_g.MAKERS + named_gear_h.MAKERS + named_gear_i.MAKERS + named_gear_d.MAKERS + named_gear_e.MAKERS + named_gear_j.MAKERS + named_gear_k.MAKERS + named_gear_l.MAKERS + named_gear_m.MAKERS + named_gear_n.MAKERS + named_gear_o.MAKERS)}
