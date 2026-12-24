"""빛 결정 숲(r2) 여섯 장. 잿빛 들판 북쪽 끝(숲 어귀, ash_03)에서 걸어서 이어지고, 좌표도 들판과 하나다.

  wood_01 숲 어귀 · 빛나는 이끼 길      wood_02 푸른숨 마을          wood_03 이끼 낀 거목
  wood_04 사냥꾼의 나무다리 · 거꾸로 비친 못      wood_05 이벤의 막사 · 바람 능선      wood_06 뿌리 굴 들머리 · 소리 없는 숲 · 도관이 새는 비탈

땅의 까닭: 땅 밑 고대 도관이 북쪽 끝(도관이 새는 비탈)에서 터졌다. 새는 빛을 뿌리가 빨아올려 숲이 해마다 스무 걸음씩 남쪽,
사람 쪽으로 걸어온다. 그래서 집과 길은 뿌리에 들렸고, 나무는 모두 빛 쪽으로 기울었다.
들판과 다른 점: 들판은 트인 땅에 둔덕이 있고, 숲은 막힌 땅에 길이 있다. 줄기 덩이 사이로 폭 8~11m 길이 갈라졌다 다시 만나고
싸울 만한 빈터가 사이사이 열린다. 물건은 길 위가 아니라 길에서 파인 자리(화면 위쪽)에 놓아 걸음을 막지 않는다.
적: 빛을 마신 짐승(glade) · 이벤이 굴레를 씌운 짐승(bridled). 도관에 가까울수록 세다."""
import math
import random

import shapely
import shapely.ops
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

import ash_kit as K
import ash_rest as R
import water

IDS = ('wood_01', 'wood_02', 'wood_03', 'wood_04', 'wood_05', 'wood_06')
MOUTH = (103.0, -692.0)          # 들판(ash_03)에서 넘어오는 자리
W = lambda w: dict(w=w)

# 구역: id → (이름, 가운데, 빈터 반지름, 공기, 바닥, 무리, 간격, 적, 레벨, 길 폭, 빈터 비율)
ZONES = {
    't_gate': ('숲 어귀', (103, -775), 17, 'wood', 'wood', 13, 27, 'glade', [19, 20], (8.0, 10.5), .22),
    't_glow': ('빛나는 이끼 길', (-212, -1165), 20, 'woodglow', 'wood', 24, 26, 'glade', [19, 21], (8.0, 10.5), .28),
    't_blue': ('푸른숨 마을', (598, -985), 34, 'woodblue', 'wood', 6, 40, 'glade', [20, 20], (8.5, 11.0), .25),
    't_giant': ('이끼 낀 거목', (-392, -1682), 30, 'wood', 'wood', 26, 27, 'glade', [20, 22], (9.0, 12.0), .30),
    't_hunt': ('사냥꾼의 나무다리', (283, -1458), 21, 'wood', 'wood', 24, 26, 'glade', [20, 22], (8.0, 10.0), .24),
    't_pond': ('거꾸로 비친 못', (640, -1840), 24, 'woodblue', 'wood', 22, 27, 'glade', [21, 22], (8.5, 11.0), .28),
    't_spring': ('뿌리 굴 들머리', (-9, -1975), 22, 'woodglow', 'wood', 18, 27, 'glade', [21, 22], (8.0, 10.5), .26),
    't_iben': ('이벤의 막사', (-392, -2335), 31, 'wooddusk', 'wood', 28, 25, 'bridled', [22, 24], (9.0, 12.0), .32),
    't_quiet': ('소리 없는 숲', (553, -2380), 24, 'woodpale', 'ash', 18, 30, 'glade', [22, 23], (9.5, 12.5), .30),
    't_ridge': ('바람 능선', (-797, -2020), 24, 'crow', 'trail', 13, 29, 'bridled', [23, 24], (11.0, 14.0), .34),
    't_edge': ('도관이 새는 비탈', (13, -2585), 25, 'woodglow', 'wood', 22, 26, 'glade', [23, 24], (9.0, 11.5), .30),
}
C = {k: v[1] for k, v in ZONES.items()}
# 큰길: 구역 사이를 잇는 옛 순찰길(폭 m). 장의 경계를 넘는 자리가 이음매가 된다
WAYS = {
    'mouth': ([(103, -655), MOUTH, (98, -735), C['t_gate']], 9.0),
    'gate_glow': ([C['t_gate'], (30, -850), (-66, -905), (-95, -1000), (-170, -1080), C['t_glow']], 8.0),
    'gate_blue': ([C['t_gate'], (190, -830), (262, -905), (330, -920), (430, -905), (520, -950), C['t_blue']], 8.0),
    'glow_giant': ([C['t_glow'], (-290, -1240), (-300, -1330), (-370, -1420), (-330, -1540), C['t_giant']], 8.0),
    'glow_hunt': ([C['t_glow'], (-90, -1215), (0, -1280), (72, -1330), (130, -1400), C['t_hunt']], 7.5),
    'giant_hunt': ([C['t_giant'], (-280, -1640), (-160, -1590), (-60, -1572), (60, -1530), (170, -1500), C['t_hunt']], 7.5),
    'hunt_pond': ([C['t_hunt'], (380, -1520), (430, -1640), (540, -1700), (570, -1790), (640, -1802)], 7.5),
    'giant_spring': ([C['t_giant'], (-300, -1760), (-190, -1820), (-140, -1930), (-70, -1950), C['t_spring']], 8.0),
    'giant_ridge': ([C['t_giant'], (-500, -1720), (-600, -1810), (-730, -1850), (-752, -1930), C['t_ridge']], 7.5),
    'pond_spring': ([(560, -1840), (420, -1810), (300, -1870), (190, -1930), (90, -1945), C['t_spring']], 7.5),
    'spring_iben': ([C['t_spring'], (-60, -2060), (-130, -2130), (-200, -2165), (-290, -2230), C['t_iben']], 8.0),
    'iben_ridge': ([C['t_iben'], (-500, -2280), (-580, -2160), (-700, -2110), C['t_ridge']], 7.5),
    'iben_edge': ([C['t_iben'], (-330, -2430), (-200, -2478), (-90, -2540), C['t_edge']], 8.0),
    'pond_quiet': ([(690, -1802), (720, -1860), (680, -1930), (600, -2040), (640, -2170), (560, -2280), C['t_quiet']], 7.5),
    'quiet_edge': ([C['t_quiet'], (440, -2450), (330, -2430), (220, -2520), (110, -2570), C['t_edge']], 7.5),
}
BOUNDS = {'wood_01': (-480, -1330, 330, -700), 'wood_02': (330, -1250, 830, -740), 'wood_03': (-900, -1930, -60, -1330),
          'wood_04': (-60, -1930, 830, -1330), 'wood_05': (-900, -2700, -200, -1930), 'wood_06': (-200, -2700, 830, -1930)}
SPAWN = {'wood_01': (103.0, -712.0), 'wood_02': (352.0, -918.0), 'wood_03': (-306.0, -1350.0), 'wood_04': (84.0, -1346.0), 'wood_05': (-750.0, -1952.0), 'wood_06': (-138.0, -1948.0)}
ABOUT = {
    'wood_01': '들판이 끝나는 데서 숲이 시작된다. 해마다 스무 걸음씩 물러난 사람들의 경고판과 뿌리에 들린 집이 남아 있다.',
    'wood_02': '숲 안에 남기로 한 사람들의 마을. 등을 켜지 않고 이끼를 길러 산다.',
    'wood_03': '숲에서 가장 오래된 나무 셋이 선 자리. 줄기 위로 사냥꾼들이 놓은 마루가 걸려 있다.',
    'wood_04': '사냥꾼들이 땅을 버리고 나무 위로 다니던 숲과, 지금은 없는 등탑이 비치는 못.',
    'wood_05': '짐승을 길들이는 이벤의 막사. 서쪽 능선에는 바람을 막을 나무가 없다.',
    'wood_06': '물이 뿌리를 타고 거꾸로 오르는 굴의 들머리. 북쪽 끝에서 땅 밑 도관이 샌다.'}


def ids_in(sid):
    """이 장에 드는 구역."""
    b = box(*BOUNDS[sid])
    return [k for k in ZONES if b.contains(Point(C[k]))]


def cell(k):
    """구역 땅: 다른 구역보다 이 구역 가운데에 가까운 곳(빈터가 넓은 구역일수록 조금 더 가진다)."""
    p = box(-1100, -2900, 1000, -560)
    for j in ZONES:
        if j == k:
            continue
        a, b = C[k], C[j]
        d = math.dist(a, b)
        t = .5 + (ZONES[k][2] - ZONES[j][2]) / d * .9
        ux, uy = (b[0] - a[0]) / d, (b[1] - a[1]) / d
        m = (a[0] + ux * d * t, a[1] + uy * d * t)
        q = [(m[0] - uy * 4000, m[1] + ux * 4000), (m[0] + uy * 4000, m[1] - ux * 4000)]
        p = p.intersection(Polygon([q[0], q[1], (q[1][0] - ux * 4000, q[1][1] - uy * 4000), (q[0][0] - ux * 4000, q[0][1] - uy * 4000)]))
    return p


CELLS = {k: cell(k) for k in ZONES}
PATHS = {k: (K.smooth(p), w) for k, (p, w) in WAYS.items()}


def seams():
    """큰길이 장의 경계를 넘는 자리 → ash_rest.LINKS와 같은 꼴."""
    out = [('ash_03', 'wood_01', MOUTH, (0, -1), '빛 결정 숲', '잿빛 들판')]
    ids = list(BOUNDS)
    for i, a in enumerate(ids):
        for b in ids[i + 1:]:
            A, B = box(*BOUNDS[a]), box(*BOUNDS[b])
            e = A.boundary.intersection(B.boundary)
            for name, (pts, _) in PATHS.items():
                hit = LineString(pts).intersection(e.buffer(.05))
                if hit.is_empty:
                    continue
                q = hit.centroid
                vert = abs(e.bounds[2] - e.bounds[0]) < 1
                c = B.centroid
                d = (1 if c.x > q.x else -1, 0) if vert else (0, 1 if c.y > q.y else -1)
                za, zb = (next(ZONES[z][0] for z in s) for s in ([z for z in ('t_' + n for n in name.split('_')) if B.contains(Point(C[z]))] or ids_in(b),
                                                              [z for z in ('t_' + n for n in name.split('_')) if A.contains(Point(C[z]))] or ids_in(a)))
                out.append((a, b, (round(q.x, 1), round(q.y, 1)), d, za + ' 쪽', zb + ' 쪽'))
    return out


if not any(ln[1] == 'wood_01' for ln in R.LINKS):          # 스크립트로 바로 돌리면 이 파일이 두 번 읽힌다
    R.LINKS += seams()

# ------------------------------------------------------------------ 물건
T_ = lambda k, x, y, a=0: (f'wd_tree_{k}', x, y, a, .7, 9.0)
FERN = lambda x, y, a=0: ('wd_fern', x, y, a, None, 0)
FERNS = lambda x, y, a=0: ('wd_fern_b', x, y, a, None, 0)
BED = lambda x, y, a=0: ('wd_mossbed', x, y, a, None, 0)
SAP = lambda x, y, a=0: ('wd_sapling', x, y, a, None, 0)
CRY = lambda x, y, a=0, w=None: ('wd_crystal', x, y, a, .8, 1.9, *([W(w)] if w else []))
CRATE = lambda x, y, a=0: ('crate', x, y, a, .5, .9, W(.9))
# 구역마다 그 자리에만 있는 것(장면) — [파인 자리의 반지름, 수, 묶음…]. 수는 그 구역 땅에 고르게 나눠 놓는다
SCENES = {
    't_gate': [(4.6, 4, [('wd_house', 0, 0, 40, 3.2, 3.0), FERNS(3.8, 2.4), SAP(-3.6, 2.2)]), (2.6, 7, [('wd_sign', 0, 0, 45, .9, 2.0), FERN(1.8, .4)]), (3.0, 5, [('wd_trap', 0, 0, 30, 1.2, 2.0), FERN(-1.8, 1)]),
               (3.4, 6, [('wd_paving', 0, 0, 20, None, 0), BED(2.6, 1.6)]), (2.6, 4, [('st_house_stub', 0, 0, 30, 2.4, 2.4), SAP(1.4, 1.2), BED(-1.8, 1.6)])],
    't_glow': [(3.6, 13, [('wd_leak', 0, 0, 15, None, 0), SAP(2.4, 1.8), BED(-2.2, 1.4)]), (2.8, 12, [CRY(0, 0, 30), BED(1.6, 1.2), FERN(-1.7, .8)]), (3.4, 9, [('wd_paving', 0, 0, 60, None, 0), FERN(2.0, 1.8)]),
               (2.8, 7, [('conduit_frag', 0, 0, 30, 1.2, .8), CRY(1.8, .6, 0, 1.2), BED(-1.4, 1.2)])],
    't_blue': [(2.6, 7, [('wd_mossrack', 0, 0, 40, 1.0, 1.6), BED(2.0, .8)]), (3.2, 5, [('wd_fallen', 0, 0, 20, None, 0)]), (2.8, 5, [CRY(0, 0, 0, 1.6), SAP(1.8, 1)])],
    't_giant': [(4.8, 14, [('wd_fallen', 0, 0, 25, 1.2, 1.4), FERNS(1.5, 2.4), FERN(-2.6, 2.0)]), (3.4, 8, [('wd_walk', 0, 0, 45, .9, 9.0), FERN(2.2, 1.4)]), (3.6, 12, [('wd_rootwall', 0, 0, 30, 1.2, 1.5), BED(2.4, 1.4)]),
                (2.4, 9, [BED(0, 0), BED(1.4, .8, 90), SAP(-1.2, .8)])],
    't_hunt': [(3.4, 15, [('wd_walk', 0, 0, 45, .9, 9.0), CRATE(1.8, 1.4, 20), FERN(-2.0, 1.2)]), (3.2, 8, [('wd_walk_cut', 0, 0, 30, None, 0), FERN(1.6, 1.8)]), (3.0, 10, [('wd_trap', 0, 0, 40, 1.2, 2.0), FERN(1.8, 1.2)]),
               (2.6, 6, [('hide_rack', 0, 0, 40, .8, 1.8), CRATE(1.8, .4, 10)]), (3.4, 8, [('wd_rootwall', 0, 0, 20, 1.2, 1.5)])],
    't_pond': [(3.6, 11, [('wd_rootwall', 0, 0, 50, 1.2, 1.5), BED(2.0, 1.6)]), (3.0, 9, [('conduit_frag', 0, 0, 60, 1.2, .8), FERNS(1.6, 1.4)]), (2.8, 9, [CRY(0, 0, 60, 1.8), BED(1.6, 1.2)]), (3.2, 7, [('wd_paving', 0, 0, 110, None, 0)])],
    't_spring': [(3.8, 11, [('wd_rootarch', 0, -.6, 20, None, 0), BED(-1.6, 1.0), FERN(1.6, 1.2)]), (3.6, 10, [('wd_rootwall', 0, 0, 35, 1.2, 1.5), SAP(2.2, 1.4)]), (2.8, 7, [('glow_shrooms', 0, 0, 0, None, 0), BED(1.4, .8), FERN(-1.5, .8)]),
                 (3.4, 6, [('wd_leak', 0, 0, 70, None, 0), CRY(1.8, 1.4, 0, 1.1)])],
    't_iben': [(4.4, 9, [('wd_pen', 0, 0, 30, 2.4, 2.4), ('hay_rot', 3.0, 1.6, 20, None, 0, W(1.8))]), (3.0, 11, [('wd_bridle', 0, 0, 45, 1.2, 1.8), CRATE(2.0, .8, 30)]), (3.6, 9, [('camp_tent', 0, 0, 40, 2.0, 2.3), CRATE(2.4, 1.2, 10), ('sacks', -2.2, 1.4, 30, .6, .8)]),
               (2.4, 7, [('ht_den', 0, 0, 30, None, 0)]), (3.2, 7, [('wd_rootwall', 0, 0, 20, 1.2, 1.5)])],
    't_quiet': [(3.4, 13, [CRY(0, 0, 0), CRY(1.9, .9, 0, 1.6), CRY(-1.7, 1.0, 0, 1.2)]), (2.8, 9, [('ash_kneel', 0, 0, 40, .5, 1.0), CRY(1.3, -.5, 0, 1.1)]), (3.0, 7, [('traveler_pack', 0, 0, 20, .5, .6), ('sacks', 1.2, .6, 40, .6, .8), CRY(-1.6, -.4, 0, 1.4)]),
                (3.8, 7, [('wd_fallen', 0, 0, 0, 1.2, 1.4)])],
    't_ridge': [(3.0, 10, [('banner_pole', 0, 0, 0, .35, 3.3), ('cairn', 1.6, .8, 0, .6, 1.5)]), (3.2, 10, [('st_windbreak', 0, 0, 30, 1.0, 1.6), ('traveler_pack', 1.6, .8, 0, .5, .6)]), (3.4, 9, [('crag_a', 0, 0, 20, 1.6, 1.8, W(4.4))]),
                (2.8, 6, [('wd_bridle', 0, 0, 45, 1.2, 1.8)])],
    't_edge': [(3.8, 17, [('wd_leak', 0, 0, 25, None, 0), CRY(2.6, 1.2, 20, 1.6), SAP(-2.4, 1.2)]), (3.8, 9, [('great_conduit', 0, 0, 30, 1.6, 1.6), BED(2.2, 1.8)]), (3.0, 10, [CRY(0, 0, 0), CRY(-1.6, 1.0, 0, 1.3)]), (3.2, 7, [('anc_conduit', 0, 0, 60, 1.2, 1.0), FERN(1.8, 1.4)])],
}


LEAN = ('wd_crystal', 'wd_sapling', 'wd_tree_a', 'wd_tree_b', 'wd_tree_c')      # 빛 쪽(북)으로 자란 것: 어디에 놓든 같은 쪽을 본다


class Wood(K.Sheet):
    """막힌 숲에 길을 내는 장. ways(걷는 땅)를 모아 두었다가 나머지를 모두 막는다."""

    def __init__(self, id_, seed):
        super().__init__(id_, '빛 결정 숲', seed)
        self.open, self.lines = [], []        # 걷는 땅 조각 · 길 가운데 줄 [(LineString, 폭)]

    def put(self, m, c, yaw=0, *a, **k):
        return super().put(m, c, 90 + self.rng.uniform(-14, 14) if m in LEAN else yaw, *a, **k)

    def way(self, pts, w):
        ln = LineString(pts)
        self.lines.append((ln, w))
        self.open.append(ln.buffer(w / 2))

    def glade(self, c, r):
        self.open.append(K.lump(c, r / .97, self.rng, 11))

    def islands(self, walk):
        """숲 바닥 안의 줄기: 넓은 데마다 외따로 선 나무. 길은 비우고, 나무 사이로 5m는 남긴다."""
        ways = unary_union([LineString(p).buffer(w / 2 + 3.4) for p, w, _, _ in self.roads.values()])
        deep = walk.buffer(-3.8).difference(ways)
        x0, y0, x1, y1 = walk.bounds
        n = 0
        for _ in range(int(deep.area / 9)):
            c = (self.rng.uniform(x0, x1), self.rng.uniform(y0, y1))
            if not deep.contains(Point(c)) or any(t.contains(Point(c)) for t in self.taken) or any(math.dist(c, m['at']) < 11 for m in self.markers):
                continue
            if self.put(self.rng.choice(('wd_tree_a', 'wd_tree_b', 'wd_tree_c')), c, 0, .8, 9.0):
                self.taken.append(Point(c).buffer(6.5))
                n += 1
                for k in range(3):
                    t = self.rng.uniform(0, math.tau)
                    self.put(('wd_fern', 'wd_mossbed', 'wd_fern_b')[k], (c[0] + math.cos(t) * 1.7, c[1] + math.sin(t) * 1.7), self.rng.uniform(0, 360))
        print('  외딴 줄기', self.id, n)


def zone_of(p):
    return next((k for k, q in CELLS.items() if q.contains(Point(p))), 't_gate')


def trails(s, b):
    """줄기 덩이 사이 길: 흔들린 격자의 점들을 이웃끼리 잇되 셋 가운데 하나는 끊어, 갈라졌다 다시 만나게 한다."""
    r = s.rng
    x0, y0, x1, y1 = b
    G = 43.0
    nx, ny = round((x1 - x0 - 44) / G), round((y1 - y0 - 44) / G)
    gx, gy = (x1 - x0 - 44) / nx, (y1 - y0 - 44) / ny
    N = {(i, j): (x0 + 22 + (i + .5) * gx + r.uniform(-11, 11), y0 + 22 + (j + .5) * gy + r.uniform(-11, 11)) for i in range(nx) for j in range(ny)}
    for (i, j), p in N.items():
        z = ZONES[zone_of(p)]
        if r.random() < z[10]:
            s.glade(p, r.uniform(9.5, 15.5))
        for q in ((i + 1, j), (i, j + 1), (i + 1, j + 1) if (i + j) % 2 else (i - 1, j + 1)):
            if q in N and r.random() < (.68 if q[0] == i or q[1] == j else .16):
                a, c = p, N[q]
                L = math.dist(a, c)
                n = ((a[1] - c[1]) / L, (c[0] - a[0]) / L)
                k = r.uniform(-7, 7)
                m = ((a[0] + c[0]) / 2 + n[0] * k, (a[1] + c[1]) / 2 + n[1] * k)
                s.way(K.smooth([a, m, c]), r.uniform(*z[9]))


def pockets(s, clip):
    """장면 자리: 길 옆(화면 위쪽)을 파고 그 안에 놓는다. 길은 그대로 비고, 물건은 줄기에 가리지 않는다."""
    r = s.rng
    out = []
    busy = [Point(m['at']).buffer(9) for m in s.markers] + s.taken
    lines = [(LineString(p), w) for p, w, _, _ in s.roads.values()] + s.lines
    for z in ZONES:
        ground = CELLS[z].intersection(clip).buffer(-6)
        if ground.is_empty or z not in SCENES or ground.area < 3000:
            continue
        near = [(ln, w) for ln, w in lines if ln.intersects(ground)]
        share = ground.area / CELLS[z].intersection(LAND).area
        jobs = [(rad, g, k) for k, (rad, n, g) in enumerate(SCENES[z]) for _ in range(max(1, round(n * share)) if share > .12 else round(n * share))]
        gap = math.sqrt(ground.area / max(1, len(jobs))) * .72
        for k in range(3):                              # 같은 장면이 이어 나오지 않게 섞는다
            r.shuffle(jobs)
        put = []
        for rad, g, kind in jobs:
            for t in range(900):
                ln, w = near[r.randrange(len(near))]
                d = r.uniform(3, max(3.1, ln.length - 3))
                a, b = ln.interpolate(d - 1), ln.interpolate(d + 1)
                L = math.hypot(b.x - a.x, b.y - a.y) or 1
                nx, ny = -(b.y - a.y) / L, (b.x - a.x) / L
                if nx + ny > 0:                         # 화면 위쪽 = (-x, -y)
                    nx, ny = -nx, -ny
                if nx + ny > -.35:
                    continue
                q = ln.interpolate(d)
                c = (q.x + nx * (w / 2 + rad * .72), q.y + ny * (w / 2 + rad * .72))
                gg = gap * (1 - .5 * t / 900)
                if not ground.contains(Point(c)) or any(math.dist(c, e) < (gg if kk != kind else gg * 1.7) for e, kk in put) or any(b_.intersects(Point(c).buffer(rad + 1)) for b_ in busy):
                    continue
                if any(l2.distance(Point(c)) < w2 / 2 + rad * .55 for l2, w2 in lines if l2 is not ln):
                    continue                            # 다른 길을 막지 않는다
                put.append((c, kind))
                busy.append(Point(c).buffer(rad + 1))
                s.open.append(K.lump(c, rad + .8, r, 9))
                out.append((c, g))
                break
        print('  장면 %s %s: %d/%d' % (s.id, ZONES[z][0], len(put), len(jobs)))
    return out


LAND = unary_union([box(*b) for b in BOUNDS.values()])


def mark(s, i, at, name, r=2.0, **kw):
    """이야기 자리(스토리 스레드가 퀘스트에서 부르는 표식)."""
    s.markers.append(dict(id=i, type='spot', at=[float(at[0]), float(at[1])], name=name, **kw))


# ------------------------------------------------------------------ 장마다 손으로 놓는 자리
def gate(s):
    s.lamp('t_lamp_mouth', (116, -738), '숲 어귀')
    # 도브의 움막: 어귀 서쪽, 길에서 스무 걸음 들어간 자리
    hut = (22, -822)
    s.way([(58, -812), (36, -808), hut], 7.0), s.glade((26, -815), 10)
    s.puts([('wd_hut', 0, -1.2, 45, 3.0, 2.6), ('wd_trap', -6.2, 4.0, 20, 1.2, 2.0), ('hide_rack', 6.0, 2.2, 70, .8, 1.8), ('firewood', 4.4, -3.4, 20, .8, .8)], hut)
    s.taken.append(Point(hut).buffer(8))
    mark(s, 'dove_hut', (27, -813), '도브의 움막')
    s.lamp('t_lamp_hut', (40, -802), '도브의 움막')
    # 경고판: 물러난 햇수만큼 길을 따라 세 자리
    for c, y in (((112, -716), 30), ((90, -752), 60), ((126, -792), 45)):
        s.put('wd_sign', c, y, .9, 2.0, force=True)
        s.taken.append(Point(c).buffer(2.4))
    s.find('t_stele_gate', 'stele', (84, -742), '물러난 자리의 기록', '물러난 자리의 기록 탁본', '판자마다 해가 다르다. 「여기까지.」 「여기까지.」 「여기까지.」 맨 위 판자의 글씨만 아직 젖어 있다.', yaw=45, look='stele_ledger')
    # 약초꾼 자리와 덮을 수 있는 결정 셋(q_s27)
    herb = (-128, -1010)
    s.glade(herb, 13), s.way([(-95, -1000), herb], 7)
    s.puts([('wd_mossrack', -3.4, -3.0, 40, 1.0, 1.6), ('st_windbreak', 1.6, -5.2, 45, 1.0, 1.6), ('traveler_pack', 3.0, -3.4, 20, .5, .6), ('sacks', 4.2, -2.6, 60, .6, .8)], herb)
    s.taken.append(Point(herb).buffer(7))
    mark(s, 'herb_camp', herb, '약초꾼 자리')
    for k, c in enumerate(((-30, -905), (-196, -1098), (-262, -1206))):
        s.glade((c[0] + 2.5, c[1] + 2.5), 9)
        near = min(WAYS, key=lambda w: LineString(PATHS[w][0]).distance(Point(c)))
        q = LineString(PATHS[near][0])
        q = q.interpolate(q.project(Point(c)))
        s.way([(q.x, q.y), (c[0] + 3, c[1] + 3)], 7)
        s.put('wd_crystal', c, 20, .8, 1.9, force=True, w=3.0)
        s.taken.append(Point(c).buffer(3))
        mark(s, f'cover_crystal_{k + 1}', (c[0] + 1.6, c[1] + 1.6), '빛 결정')
    R.pack(s, 't_elite_gate', (196, -1010), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='약초꾼이 버린 짐')
    R.pack(s, 't_elite_glow', (-380, -1080), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='뿌리에 감긴 짐')
    R.pack(s, 't_altar_glow', (-90, -1290), 'rune_altar', '룬 제단')


def village(s):
    """푸른숨 마을: 이끼 마당을 둘러 엮은 집 일곱. 등을 켜지 않으므로 마당 가운데 이끼 방석과 결정 하나가 빛의 전부다."""
    c = C['t_blue']
    s.glade((c[0] + 2, c[1] + 3), 27)
    for x, y, a, big in ((-13, -8, 60, 1), (-5, -16, 35, 1), (7, -15, 10, 1), (16, -7, -20, 1), (-19, 4, 80, 1), (20, 7, -40, 0), (-14, 17, 60, 0)):
        s.put('wd_weave', (c[0] + x, c[1] + y), a, 2.5, 3.0, force=True)
        s.taken.append(Point(c[0] + x, c[1] + y).buffer(4.6))
    s.puts([('wd_crystal', 0, -2, 20, .8, 1.9), ('wd_mossbed', 2.6, .4, 0, None, 0), ('wd_mossbed', -2.4, .8, 80, None, 0), ('wd_mossbed', .6, 2.6, 140, None, 0), ('log_bench', 4.4, 3.4, 40, None, 0), ('log_bench', -4.2, 3.6, 130, None, 0),
            ('wd_mossrack', -8.5, -1.5, 50, 1.0, 1.6), ('wd_mossrack', 9, -5, 20, 1.0, 1.6), ('wd_mossrack', 10, 9, 60, 1.0, 1.6), ('barrel', -9.5, 8, 0, .45, 1.0, W(.75)), ('barrel', -8.6, 8.8, 0, .45, 1.0, W(.75)), ('sacks', 13, 1, 30, .6, .8), ('hide_rack', 1, 14, 30, .8, 1.8), ('traveler_pack', -11, 12, 0, .5, .6)], c)
    s.taken.append(Point(c).buffer(9))
    mark(s, 'glow_village', (c[0] + 4, c[1] + 6), '푸른숨 마을')
    s.lamp('t_lamp_blue', (c[0] - 33, c[1] + 14), '푸른숨 마을 밖')
    s.quiet = [Point(c).buffer(74)]
    R.pack(s, 't_elite_blue', (760, -1140), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='마을을 떠난 이의 짐')


def giants(s):
    c = C['t_giant']
    for i, (x, y, m, a) in enumerate(((-16, -20, 'giant_tree_a', 20), (-128, 92, 'giant_tree_b', 80), (118, -96, 'giant_tree_c', 140), (-236, -40, 'giant_tree_a', 200), (40, 196, 'giant_tree_b', 300))):
        q = (c[0] + x, c[1] + y)
        s.landmarks.append(dict(id=f'giant_{i}', look='giant_tree', at=[round(q[0], 1), round(q[1], 1)], r=2.6, h=22, model=m, yaw=a, name='이끼 낀 거목'))
        s.glade((q[0] + 5, q[1] + 5), 19)
        near = LineString(PATHS['glow_giant' if y > 0 else 'giant_ridge' if x < -100 else 'giant_spring'][0])
        p = near.interpolate(near.project(Point(q)))
        s.way([(p.x, p.y), (q[0] + 8, q[1] + 8)], 9)
        s.taken.append(Point(q).buffer(9.5))
        for k in range(5):
            t = k * 1.26 + i
            d = 10.5 + (k % 3)
            s.puts([(('wd_mossbed', 'wd_fern_b', 'wd_fern', 'wd_sapling', 'wd_fern_b')[k], 0, 0, k * 70, None, 0)], (q[0] + math.cos(t) * d, q[1] + math.sin(t) * d))
    s.lamp('t_lamp_giant', (c[0] + 20, c[1] + 14), '이끼 낀 거목')
    R.pack(s, 't_elite_giant', (-620, -1500), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='마루에서 떨어진 짐')
    R.pack(s, 't_altar_giant', (-180, -1440), 'rune_altar', '룬 제단')
    R.pack(s, 't_elite_giant2', (-820, -1560), 'elite_chest', '정예 무리', look='cart_pile', cache_name='이끼 덮인 수레')


def hunters(s):
    c = C['t_hunt']
    for x, y, a in ((-13, -11, 45), (9, -15, 60)):
        s.put('wd_walk', (c[0] + x, c[1] + y), a, .9, 9.0, force=True)
        s.taken.append(Point(c[0] + x, c[1] + y).buffer(3.4))
    s.puts([('wd_walk_cut', -2, -13, 0, None, 0), ('fire_pit', 6, 2, 0, .8, .5, W(1.4)), ('log_bench', 8.6, 3.4, 30, None, 0), ('hide_rack', -14, 4, 80, .8, 1.8), ('camp_tent', 14, -4, 0, 2.0, 2.3), ('crate', 11, 4, 20, .5, .9, W(.9))], c)
    s.taken.append(Point(c).buffer(9))
    mark(s, 'hunter_camp', c, '사냥꾼 야영 터')
    s.lamp('t_lamp_hunt', (c[0] + 14, c[1] + 12), '사냥꾼의 나무다리')
    # 거꾸로 비친 못: 물가를 한 바퀴 돌 수 있고, 남쪽 물가에 옛 등탑 받침이 선다
    p = C['t_pond']
    s.river('mirror_pond', [(p[0] - 34, p[1] + 2), (p[0] - 8, p[1] - 8), (p[0] + 32, p[1] + 1)], 46.0, 1.6, .5)
    s.open.append(LineString([(p[0] - 34, p[1] + 2), (p[0] - 8, p[1] - 8), (p[0] + 32, p[1] + 1)]).buffer(39))
    st = (p[0] + 2, p[1] + 31)
    s.glade((st[0], st[1] + 4), 14)
    s.put('wd_lampstub', st, 30, 2.4, 2.4, force=True)
    s.taken.append(Point(st).buffer(5))
    mark(s, 'mirror_stub', (st[0] + 4.4, st[1] + 3), '옛 등탑 받침')
    s.find('t_stele_pond', 'stele', (st[0] - 5.6, st[1] + 2.6), '등탑 받침의 글자', '등탑 받침의 글자 탁본', '글자 하나만 남았다. 받침돌에는 「빛」, 못에 비친 돌에는 그 뒤가 이어져 있다. 물이 흔들려 읽을 수 없다.', yaw=45, look='stele_ledger')
    s.lamp('t_lamp_pond', (st[0] + 14, st[1] + 5), '거꾸로 비친 못')
    for x, y in ((-52, 18), (48, -24), (-20, -38), (20, -36)):
        s.put('wd_crystal', (p[0] + x, p[1] + y), 0, .8, 1.9, force=True, w=2.4)
        s.taken.append(Point(p[0] + x, p[1] + y).buffer(2.4))
    R.pack(s, 't_elite_hunt', (120, -1700), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='나무 위 저장고에서 떨어진 짐')
    R.pack(s, 't_elite_pond', (430, -1880), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='젖은 짐')
    R.pack(s, 't_altar_hunt', (520, -1430), 'rune_altar', '룬 제단')


def iben(s):
    c = C['t_iben']
    # 싸움 자리는 가운데 반지름 24m를 비우고, 막사는 화면 위쪽 가장자리에만 늘어선다
    s.glade((c[0], c[1]), 37)
    for m, x, y, a, r, h in (('camp_tent', -27, -17, 60, 2.0, 2.3), ('camp_tent', -20, -25, 40, 2.0, 2.3), ('wd_pen', -9, -30, 30, 2.4, 2.4), ('wd_bridle', 3, -29, 40, 1.2, 1.8), ('wd_pen', 15, -28, 10, 2.4, 2.4), ('wd_bridle', -31, -6, 80, 1.2, 1.8), ('wd_pen', -31, 7, 80, 2.4, 2.4), ('camp_tent', 27, -18, -20, 2.0, 2.3)):
        s.put(m, (c[0] + x, c[1] + y), a, r, h, force=True)
        s.taken.append(Point(c[0] + x, c[1] + y).buffer(r + 1.6))
    s.puts([('fire_pit', -21, -10, 0, .8, .5, dict(w=1.6, fire=True)), ('log_bench', -18.6, -11.4, 60, None, 0), ('crate', -24, -11, 20, .5, .9, W(.9)), ('sacks', -16, -21, 0, .6, .8)], c)
    s.taken.append(Point(c).buffer(26))
    mark(s, 'iben_arena', c, '이벤의 막사')
    s.find('t_rem_iben', 'remains', (c[0] - 24.5, c[1] - 21), '아이 손에 맞춘 피리', '아이 손에 맞춘 피리', '구멍 사이가 좁다. 어른 손가락으로는 불 수 없다. 뒷면에 칼로 새긴 이름을 다시 칼로 긁어 지웠다.', look='traveler_pack', yaw=40)
    s.lamp('t_lamp_iben', (c[0] + 58, c[1] + 62), '이벤의 막사 밖')
    q = C['t_ridge']
    s.lamp('t_lamp_ridge', (q[0] + 12, q[1] + 10), '바람 능선')
    s.puts([('banner_pole', -8, -10, 0, .35, 3.3), ('cairn', -4, -12, 0, .7, 1.5), ('st_windbreak', 8, -12, 40, 1.0, 1.6), ('cairn', 12, -6, 0, .6, 1.5)], q)
    R.pack(s, 't_elite_iben', (-560, -2560), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='이벤이 빼앗은 짐')
    R.pack(s, 't_elite_iben2', (-300, -2060), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='길들이다 만 이의 짐')
    R.pack(s, 't_elite_ridge', (-840, -2240), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='약탈단 척후의 짐')
    R.pack(s, 't_altar_iben', (-700, -2500), 'rune_altar', '룬 제단')


def north(s):
    # 뿌리 굴 들머리: 큰 뿌리 셋이 겹친 아래로 물이 흘러든다
    c = C['t_spring']
    s.glade((c[0], c[1] + 2), 26)
    for x, y, a, w in ((0, -17, 40, 9.5), (-13, -13, 65, 7.5), (13, -15, 15, 7.5)):
        s.put('wd_rootarch', (c[0] + x, c[1] + y), a, None, 0, w=w)
    s.puts([('wd_rootwall', -21, -8, 80, 1.2, 1.5), ('wd_rootwall', 21, -10, 0, 1.2, 1.5), ('glow_shrooms', -6, -14, 0, None, 0), ('glow_shrooms', 7, -15, 0, None, 0), ('wd_mossbed', -9, -8, 0, None, 0), ('wd_mossbed', 10, -9, 60, None, 0), ('wd_fern_b', 15, -5, 0, None, 0), ('wd_fern_b', -16, -3, 90, None, 0)], c)
    s.taken.append(Point(c[0], c[1] - 14).buffer(12))
    s.landmarks.append(dict(id='spring_hole', look='sinkhole', at=[c[0], c[1] - 13.0], r=4.2, h=8.0, solid=False, name='뿌리 굴 — 뿌리 아래 샘굴로'))
    R.exit_(s, 'spring_hole', 'spring_01', (c[0] + 2, c[1] - 7), '뿌리 굴 — 뿌리 아래 샘굴로', 'sinkhole', arrive=[-4.0, 2.0])
    s.lamp('t_lamp_spring', (c[0] + 16, c[1] + 12), '뿌리 굴 들머리')
    # 뿌리에 감긴 새김판
    t = (96, -2010)
    s.glade((t[0] + 2, t[1] + 3), 11), s.way([(90, -1945), (t[0] + 2, t[1] + 4)], 8)
    s.put('wd_tablet', t, 45, 1.6, 2.8, force=True)
    s.taken.append(Point(t).buffer(3.6))
    s.find('t_stele_root', 'stele', (t[0] + 2.4, t[1] + 2.4), '뿌리에 감긴 새김', '뿌리에 감긴 새김 탁본', '「물은 낮은 데로 흐른다. 여기서는 아니다.」 이어진 줄은 뿌리가 덮었다. 뿌리를 들추면 그 밑도 뿌리다.', yaw=45, look='stele_ledger')
    # 소리 없는 숲: 한쪽으로만 자란 결정, 끌려간 자국 끝의 작은 굴
    q = C['t_quiet']
    s.puts([('wd_crystal', -10, -14, 0, .8, 1.9, W(3.4)), ('wd_crystal', 2, -18, 0, .8, 1.9, W(2.6)), ('wd_crystal', 14, -13, 0, .8, 1.9, W(3.0)), ('ash_kneel', -4, -8, 60, .5, 1.0), ('ash_crawl', 8, -5, 30, .5, .5), ('ht_den', -16, -4, 60, None, 0)], q)
    s.lamp('t_lamp_quiet', (q[0] + 14, q[1] + 14), '소리 없는 숲')
    mark(s, 'quiet_den', (q[0] - 14, q[1] - 2), '끌려간 자국 끝의 굴')
    # 도관이 새는 비탈: 첫 토막과 땅 금
    e = C['t_edge']
    s.puts([('great_conduit', -4, -18, 40, 1.8, 1.8), ('great_conduit', 10, -20, 30, 1.8, 1.8), ('wd_leak', -14, -8, 60, None, 0), ('wd_leak', 6, -10, 20, None, 0), ('wd_leak', 17, -4, 100, None, 0), ('wd_crystal', -10, -16, 0, .8, 1.9, W(3.2)), ('wd_crystal', 18, -14, 0, .8, 1.9)], e)
    s.taken.append(Point(e[0], e[1] - 14).buffer(10))
    mark(s, 'first_leak', e, '고대 도관의 첫 토막')
    s.lamp('t_lamp_edge', (e[0] + 15, e[1] + 14), '도관이 새는 비탈')
    R.pack(s, 't_elite_quiet', (740, -2560), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='끌려간 이의 짐')
    R.pack(s, 't_elite_spring', (300, -2120), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='물에 젖은 짐')
    R.pack(s, 't_elite_edge', (180, -2640), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='도관을 캐던 이의 짐')
    R.pack(s, 't_altar_quiet', (430, -2240), 'rune_altar', '룬 제단')


LAY = {'wood_01': gate, 'wood_02': village, 'wood_03': giants, 'wood_04': hunters, 'wood_05': iben, 'wood_06': north}
water.COVER.update({'wood_04': {'t_pond': ('water', .16)}, 'wood_06': {'t_spring': ('water', .2)}})


def join(s, walk, roads, clip):
    """큰길에서 떨어진 길 토막을 가장 가까운 데로 잇는다(막다른 섬이 남지 않게)."""
    for _ in range(60):
        parts = K.polys(walk)
        main = unary_union([p for p in parts if p.intersects(roads)])
        lone = [p for p in parts if not p.intersects(roads) and p.area > 200]
        if not lone:
            return walk
        p = min(lone, key=lambda q: q.distance(main))
        a, c = shapely.ops.nearest_points(p, main)
        d = max(.1, a.distance(c))
        ux, uy = (c.x - a.x) / d * 6, (c.y - a.y) / d * 6
        walk = unary_union([walk, LineString([(a.x - ux, a.y - uy), (c.x + ux, c.y + uy)]).buffer(s.rng.uniform(4.0, 5.0)).intersection(clip)])
    return walk


def sheet(b, sid):
    K.B = b
    s = Wood(sid, 300 + int(sid[-2:]))
    s.quiet = []
    B0 = BOUNDS[sid]
    X0, Y0, X1, Y1 = B0
    here = box(*B0)
    for k, (pts, w) in PATHS.items():
        for n, ln in enumerate(K.lines(LineString(pts).intersection(here.buffer(38, join_style=2)))):
            if ln.length > 12:
                s.road(f'{k}{n or ""}', list(ln.coords), w, 'trail', 'wood', soft=False)
    s.taken += [Point(at).buffer(17) for a, b_, at, *_ in R.LINKS if sid in (a, b_)]
    for z in ZONES:
        name, c, rad, air, look, packs, gap, fac, lv, _, _ = ZONES[z]
        part = CELLS[z].intersection(here)
        if part.area < 400:
            continue
        n = max(1, round(packs * part.area / CELLS[z].intersection(LAND).area))
        s.zone(z, name, list(part.exterior.coords)[:-1], look, 'rocks' if z == 't_ridge' else 'wood', 'gravel' if z in ('t_ridge', 't_quiet') else 'moss', air=air, gap=gap, packs=n, faction=fac)
        if here.contains(Point(c)):
            s.glade(c, rad)
    s.zones[-1]['poly'] = here.buffer(40, join_style=2)
    LAY[sid](s)
    rim = [K.lump((x, y), s.rng.uniform(11, 19), s.rng) for x, y in [(i, e) for e in (Y0, Y1) for i in range(X0, X1 + 20, 24)] + [(e, i) for e in (X0, X1) for i in range(Y0, Y1 + 20, 24)]]
    ways = unary_union([LineString(p).buffer(w / 2 + 2) for p, w, _, _ in s.roads.values()])
    clip = R.link(s, here.difference(unary_union(rim).difference(ways)))
    seen = set()
    for m in s.markers:                                  # 한 경계를 두 길이 넘으면 id가 겹친다 → 세로 자리까지 적는다
        if m['type'] == 'walk':
            if m['id'] in seen:
                m['id'] += '_%d' % m['at'][1]
            seen.add(m['id'])
    trails(s, B0)
    scenes = pockets(s, clip)
    roads = unary_union([LineString(p).buffer(w / 2) for p, w, _, _ in s.roads.values()])
    pond = unary_union([LineString(q['pts']).buffer(q['w'] / 2) for q in s.rivers]) if s.rivers else Polygon()
    walk = unary_union(s.open + [roads] + [Point(m['at']).buffer(8) for m in s.markers if m['type'] in ('reward', 'lamp')]).buffer(1.2).buffer(-1.2).intersection(clip)
    walk = join(s, walk.difference(pond), roads, clip)
    main = [p for p in K.polys(walk) if p.intersects(roads)]                                      # 그래도 닿지 않는 부스러기는 숲으로 돌린다
    s.solid.append(clip.buffer(60).difference(unary_union(main)))
    for c, g in scenes:
        s.puts(g, c, s.rng.uniform(-14, 14))
        s.taken.append(Point(c).buffer(2.5))
    R.fill_lamps(s, clip)
    s.islands(unary_union(main).difference(unary_union([Point(C[z]).buffer(r) for z, r in OPEN.items()])))
    dress(s, unary_union(main))
    m = s.build(SPAWN[sid], ABOUT[sid], clip)
    for z in m['zones']:
        z['kind'] = 'wood'
    water.flood(s, m, clip)
    lone = [p for p in m['markers'] if p['type'] in ('reward', 'spot', 'lamp') and not unary_union(main).buffer(1).contains(Point(p['at']))]
    if lone:
        raise RuntimeError(f'{sid}: 숲 속에 갇힌 표식 {[p["id"] for p in lone]}')
    print(sid, '걷는 땅 %d%% · 물건 %d' % (100 * unary_union(main).area / here.area, len(m['props'])))
    return m


# 길섶의 낮은 것: 구역마다 다른 비율(고사리 · 고사리 떼 · 이끼 방석 · 어린나무)
SIDE = {'t_glow': (3, 2, 5, 4), 't_giant': (4, 6, 5, 1), 't_quiet': (0, 0, 1, 0), 't_ridge': (0, 0, 1, 0), 't_edge': (2, 1, 3, 6), 't_spring': (4, 4, 5, 2), 't_blue': (3, 3, 6, 1), 't_iben': (3, 1, 2, 1)}


# 줄기를 세우지 않는 곳: 싸움 자리와 마을 마당
OPEN = {'t_iben': 34, 't_blue': 32, 't_spring': 20, 't_hunt': 14, 't_quiet': 14, 't_edge': 16, 't_ridge': 60, 't_gate': 10}


def dress(s, walk):
    r = s.rng
    rim = walk.boundary
    n = int(rim.length / 5.2)
    ways = unary_union([LineString(p).buffer(w / 2 - 1.2) for p, w, _, _ in s.roads.values()])
    for _ in range(n):
        q = rim.interpolate(r.uniform(0, rim.length))
        a = r.uniform(0, math.tau)
        c = (q.x + math.cos(a) * r.uniform(.4, 1.7), q.y + math.sin(a) * r.uniform(.4, 1.7))
        if not walk.contains(Point(c)) or ways.contains(Point(c)) or any(t.contains(Point(c)) for t in s.taken):
            continue
        k = SIDE.get(zone_of(c), (4, 3, 3, 1))
        if r.random() * 11 > sum(k):
            continue
        s.put(r.choices(('wd_fern', 'wd_fern_b', 'wd_mossbed', 'wd_sapling'), k)[0], c, r.uniform(0, 360))


def _one(sid):
    import build_maps as b
    return sheet(b, sid)


def build(b, only=IDS):
    import multiprocessing
    with multiprocessing.Pool(min(3, len(only))) as pool:
        out = pool.map(_one, only, chunksize=1)
    R.LEVELS.update({m['id']: {z['id']: ZONES[z['id']][8] for z in m['zones']} for m in out})
    return out


if __name__ == '__main__':
    # 숲만 다시 짓기: python3 tools/maps/forest_maps.py [장…]  (끝엔 build_maps.py 전체를 돌릴 것)
    import json
    import os
    import sys
    import build_maps as b
    import field_index
    only = tuple(a for a in sys.argv[1:] if a in IDS) or IDS
    import forest_maps as F
    for m in F.build(b, only):
        b.fit_rocks(m)
        json.dump(m, open(os.path.join(b.OUT, m['id'] + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    import spring_maps
    json.dump(spring_maps.build(b), open(os.path.join(b.OUT, 'spring_01.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    maps = [json.load(open(os.path.join(b.OUT, i + '.json'), encoding='utf-8')) for i in [f'ash_{k:02d}' for k in range(1, 12)] + list(IDS) + ['spring_01'] if os.path.exists(os.path.join(b.OUT, i + '.json'))]
    field_index.join(maps)
    json.dump(next(m for m in maps if m['id'] == 'spring_01'), open(os.path.join(b.OUT, 'spring_01.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    field_index.write(maps, os.path.join(b.OUT, '..', 'field.json'))
    R.LEVELS.update({m['id']: {z['id']: ZONES[z['id']][8] for z in m['zones']} for m in maps if m['id'] in IDS})
    F.R.write_levels(os.path.join(b.OUT, '..', 'world.json'))
