"""잿빛 들판 큰 판의 장(지도 한 장)을 짓는 도우미. ash_west.py 같은 장 파일이 쓴다.

장 하나 = 구역(zone) 여러 개 + 그 위에 놓인 길·밭·집·담. 걷는 곳은 구역 다각형에서 강·둔덕·밭둑을 뺀 나머지이고,
물건은 낱개로 뿌리지 않고 여기 있는 묶음(밭 한 배미, 농가 한 채, 울타리 한 줄, 다리 하나)으로만 놓는다.
묶음은 길과 이미 놓인 것을 비켜 선다(free).

좌표는 큰 판 하나의 전체 좌표다: 야영지 가운데가 (-14, -12)이고 옛 야영지 좌표와 같다. 원본 자리(ash_plan)는 at()으로 바꾼다.
"""
import math
import random

from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

K = 1.8                                  # 2,160 x 1,656m (성훈 님 12-22 「A안으로 가고 더 크게 지어」)
OFF = (130 * K + 14, 430 * K + 12)       # 야영지 가운데 = 옛 좌표 (-14, -12)
TILE = 140.0
LAP = 0.6
B = None                                 # build_maps 모듈(ash_west.build가 넣는다)

FENCE_L, WALL_L = 5.2, 4.7
TREES = ['dead_tree_a', 'dead_tree_b', 'dead_tree_c']


def at(x, y):
    """기획 좌표(ash_plan 단위) → 큰 판 전체 좌표(m)."""
    return (round(x * K - OFF[0], 1), round(y * K - OFF[1], 1))


def smooth(pts, n=6):
    if len(pts) < 3:
        return [tuple(p) for p in pts]
    out, q = [], [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(tuple(round(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t
                                         + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3), 2) for j in (0, 1)))
    return out + [tuple(pts[-1])]


def polys(g):
    if g.is_empty:
        return []
    return [p for p in getattr(g, 'geoms', [g]) if p.geom_type == 'Polygon']


def lines(g):
    if g.is_empty:
        return []
    return [p for p in getattr(g, 'geoms', [g]) if p.geom_type == 'LineString' and p.length > 1.0]


def no_holes(p):
    """구멍 있는 다각형을 구멍을 지나는 세로줄로 갈라 구멍 없는 조각들로."""
    # 겹침(LAP)보다 좁은 구멍은 갈라도 양쪽에 그대로 남아 끝없이 갈라진다 → 메운다(발에 걸리는 부스러기이기도 하다)
    p = Polygon(p.exterior, [h for h in p.interiors if h.bounds[2] - h.bounds[0] > LAP * 1.5 and Polygon(h).area > 1.5])
    if not p.interiors:
        return [p]
    x = p.interiors[0].centroid.x
    x0, y0, x1, y1 = p.bounds
    out = []
    for half in (box(x0 - 1, y0 - 1, x + LAP / 2, y1 + 1), box(x - LAP / 2, y0 - 1, x1 + 1, y1 + 1)):
        for q in polys(p.intersection(half)):
            out += no_holes(q)
    return out


def pts_of(p, tol=.3):
    return [[round(x, 1), round(y, 1)] for x, y in list(p.simplify(tol).exterior.coords)[:-1]]


def turn(p, c, deg):
    """c를 중심으로 deg도(화면에서 시계 방향) 돌린 점."""
    a = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))


def ends(s, road, at_, ahead=34.0, wide=13.0):
    """다른 장으로 이어지는 길 끝: 경계 너머 겹쳐 짓는 길 토막(양옆 땅까지). clip에 더한다."""
    line = LineString(s.roads[road][0])
    return [line.intersection(Point(at_).buffer(ahead)).buffer(wide, cap_style=2)]


def lump(c, r, rng, n=9):
    return Polygon([(c[0] + r * rng.uniform(.75, 1.2) * math.cos(i * math.tau / n),
                     c[1] + r * rng.uniform(.75, 1.2) * math.sin(i * math.tau / n)) for i in range(n)]).buffer(1.5).buffer(0)


def yaw_of(a, b):
    """긴 축(모델 +x)이 a→b를 따라가는 yaw."""
    return round(math.degrees(-math.atan2(b[1] - a[1], b[0] - a[0])), 1)


class Sheet:
    def __init__(self, id_, name, seed):
        self.id, self.name = id_, name
        self.rng = random.Random(seed)
        self.zones, self.areas, self.blocks, self.landmarks, self.props, self.markers, self.rivers = [], [], [], [], [], [], []
        self.solid = []            # 걷는 곳에서 뺄 것(강·둔덕·밭둑)
        self.roads = {}            # id → (꺾은선, 폭, 바닥, 가장자리)
        self.crops = []            # 곡식밭(화면이 이랑을 따라 곡식을 세운다)
        self.plots = []            # 밭 배미 [(다각형, 바닥, 덮개)]
        self.taken = []            # 이미 놓인 자리(shapely)
        self.cuts = []             # 밭둑을 튼 자리(걷는 곳)
        self.nogo = []             # 물건을 두지 않을 곳(길 가운데)

    # ------------------------------------------------------------ 땅
    def zone(self, id_, name, pts, look='grass', edge='farm', cover='grass', **kw):
        self.zones.append(dict(id=id_, name=name, poly=Polygon(pts), look=look, edge=edge, cover=cover, kw=kw))

    def road(self, id_, pts, w, look='trail', edge=None, soft=True):
        pts = smooth(pts) if soft else [tuple(p) for p in pts]
        self.roads[id_] = (pts, w, look, edge)
        self.nogo.append(LineString(pts).buffer(w / 2 + .3))
        return pts

    def river(self, id_, pts, w, depth, water):
        pts = smooth(pts, 8)
        self.rivers.append(dict(id=id_, pts=[[round(x, 1), round(y, 1)] for x, y in pts], w=w, depth=depth, water=water))
        self.solid.append(LineString(pts).buffer(w / 2))
        return pts

    def mound(self, c, r):
        self.solid.append(lump(c, r, self.rng))

    def bank(self, pts, w=5.0):
        """밭둑·흙둑: 걷지 못하는 낮은 둔덕 한 줄(가장자리 꾸밈이 울타리·나무를 세운다)."""
        self.solid.append(LineString(pts).buffer(w / 2, join_style=1))

    # ------------------------------------------------------------ 물건
    def free(self, c, r, road=True):
        d = Point(c).buffer(max(r, .2))
        if road and any(g.intersects(d) for g in self.nogo):
            return False
        return not any(g.intersects(d) for g in self.taken) and not any(g.intersects(d) for g in self.solid)

    def put(self, m, c, yaw=45, r=None, h=1.5, force=False, claim=None, **kw):
        """물건 하나. 막는 것(r)은 놓을 자리가 비었을 때만 놓는다. 돌려주는 값 = 놓았나."""
        if r is not None and not force and not self.free(c, r):
            return False
        if r is not None:
            kw.update(r=r, h=h)
        self.props.append(B.prop(m, c, round(yaw, 1), **kw))
        if r is not None or claim:
            self.taken.append(Point(c).buffer(claim or r))
        return True

    def puts(self, items, c=(0, 0), deg=0.0):
        """묶음: [(모델, x, y, yaw, r, h, {그 밖})…]을 c에 deg도 돌려 놓는다."""
        for it in items:
            m, x, y, yaw, r, h = it[:6]
            self.put(m, turn((c[0] + x, c[1] + y), c, deg), yaw - deg, r, h, force=True, **(it[6] if len(it) > 6 else {}))

    def block(self, d, geom=None):
        self.blocks.append(d)
        if geom is not None:
            self.taken.append(geom)

    def wall(self, pts, h, w=.8, look='ruin'):
        self.block(B.path(pts, w, look, h=h), LineString(pts).buffer(w / 2 + .2))

    def fence(self, a, b, model='st_fence', skip=(), miss=0.0):
        """a→b 울타리 한 줄. 막는 것은 토막마다. miss = 부러져 없어진 토막의 비율."""
        n = max(1, round(math.dist(a, b) / FENCE_L))
        yaw = yaw_of(a, b)
        for i in range(n):
            if i in skip or self.rng.random() < miss:
                continue
            c = (a[0] + (b[0] - a[0]) * (i + .5) / n, a[1] + (b[1] - a[1]) * (i + .5) / n)
            if not self.free(c, .5):
                continue
            self.props.append(B.prop(model, c, yaw))
            p, q = [(a[0] + (b[0] - a[0]) * t / n, a[1] + (b[1] - a[1]) * t / n) for t in (i + .04, i + .96)]
            self.block(B.path([p, q], .35, 'prop', h=1.2), LineString([p, q]).buffer(.3))

    def lamp(self, id_, c, name, lit=False):
        self.put('rune_lamp', c, 45, .45, 2.6, force=True, lit=lit, id=id_)
        self.markers.append(dict(id=id_, type='lamp', at=[c[0], c[1]], r=2.8, name=name))

    def light(self, c):
        """길가에 켜진 작은 룬 등불(귀환 자리는 아님)."""
        self.put('rune_lamp', c, 45, .45, 2.6, force=True, lit=True)

    # ------------------------------------------------------------ 밭
    def fields(self, c, deg, nx, ny, w, h, kinds, gap=5.0, drop=()):
        """밭 배미 격자. kinds(i, j, rng) → 종류. 배미 사이는 밭둑(못 걷는 둔덕)이고 배미마다 트인 목이 있다.
        돌려주는 값 = 배미 [(i, j, 가운데, 종류)]."""
        rng = self.rng
        W, H = nx * (w + gap), ny * (h + gap)
        whole = Polygon([turn((c[0] + sx * W / 2, c[1] + sy * H / 2), c, deg) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        road = unary_union([LineString(p).buffer(w_ / 2 + 2.0) for p, w_, _, _ in self.roads.values()])
        cells, out = [], []
        for j in range(ny):
            for i in range(nx):
                if (i, j) in drop:
                    continue
                x0, y0 = c[0] - W / 2 + i * (w + gap) + gap / 2, c[1] - H / 2 + j * (h + gap) + gap / 2
                m = (x0 + w / 2, y0 + h / 2)
                cs = [turn((x0 + dx * w + rng.uniform(-1.2, 1.2), y0 + dy * h + rng.uniform(-1.2, 1.2)), c, deg) for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))]
                p = Polygon(cs).buffer(-2).buffer(2)
                cells.append(p)
                out.append((i, j, turn(m, c, deg), kinds(i, j, rng), p))
                # 트인 목: 오른쪽·아래쪽 이웃과 바깥으로
                for dx, dy in ((1, 0), (0, 1), (-1, 0), (0, -1)):
                    if (dx < 0 and i > 0) or (dy < 0 and j > 0):
                        continue
                    inner = 0 <= i + dx < nx and 0 <= j + dy < ny
                    if rng.random() < (.86 if inner else .7):
                        t = rng.uniform(-.28, .28)
                        g = (m[0] + dx * (w / 2 + gap / 2) + (t * w if dy else 0), m[1] + dy * (h / 2 + gap / 2) + (t * h if dx else 0))
                        gw = rng.uniform(5.5, 9.0)
                        a = turn((g[0] - dx * (gap / 2 + 1.5), g[1] - dy * (gap / 2 + 1.5)), c, deg)
                        b = turn((g[0] + dx * (gap / 2 + 1.5), g[1] + dy * (gap / 2 + 1.5)), c, deg)
                        cells.append(LineString([a, b]).buffer(gw / 2, cap_style=2))
        self.solid.append(whole.difference(unary_union(cells)).difference(road).buffer(-.6).buffer(.6))
        for _, _, _, kind, p in out:
            if kind not in ('grass', 'copse', 'yard'):
                self.plots.append((p.buffer(-.6), 'char' if kind == 'burn' else 'farm', ''))
        self.taken_plots = out
        for i, j, m, kind, p in out:              # 길에 붙은 배미는 길 쪽으로도 트여 있다(수레가 드나들던 목). 돌아 들어가는 막힌 배미가 없게
            q, d = min(((LineString(r_[0]), LineString(r_[0]).distance(p)) for r_ in self.roads.values()), key=lambda t: t[1])
            if .1 < d < 16:
                a = q.interpolate(q.project(Point(m)))
                self.cuts.append(LineString([(a.x, a.y), m]).buffer(2.8))
        for i, j, m, kind, p in out:
            self.plot(kind, m, deg, w, h, p)
        return out

    def plot(self, kind, m, deg, w, h, p):
        """밭 한 배미를 채운다: 이랑은 늘 밭의 긴 쪽으로 눕고, 한 배미에는 한 가지 쓰임만 있다."""
        rng = self.rng
        here = lambda x, y: turn((m[0] + x, m[1] + y), m, deg)
        hw, hh = w / 2 - 2.4, h / 2 - 2.4
        if kind in ('grain', 'stubble', 'dead', 'burn'):
            q = p.buffer(-2.2)
            if q.geom_type == 'Polygon' and not q.is_empty:
                self.crops.append(dict(pts=pts_of(q), deg=round(deg, 1), kind='char' if kind == 'burn' else kind))
        if kind == 'grain':                       # 지금 일구는 밭: 서 있는 곡식, 가장자리에 벤 단, 가운데 헌 옷
            self.light(m)                          # 해가 없어 등불 둘레에서만 자란다(map_view LIVE_R) — 배미 가운데에 밭 등
            self.put('ld_scare', here(rng.uniform(-hw, hw) * .4, rng.uniform(-hh, hh) * .4), rng.uniform(0, 360), .3, 2.0)
            for x, y in ((-hw + 1.5, hh - 1), (-hw + 5, hh - .6), (hw - 2, -hh + 1)):
                self.put('ld_sheaves', here(x, y), rng.uniform(0, 360), .9, 1.4)
        elif kind == 'garden':                    # 집 곁 텃밭
            y = -hh + 1
            while y < hh:
                x = -hw + 2.4
                while x < hw - 1:
                    q = here(x, y)
                    if self.free(q, .4):
                        self.put('garden_rows', q, -deg, w=4.3, sunk=True)
                    x += 4.5
                y += 4.0
        elif kind in ('dead', 'stubble'):         # 말라 죽은 밭 / 그루터기만 남은 밭
            y = -hh + 3
            while y < hh - 1:
                x = -hw + 4
                while x < hw - 2:
                    q = here(x + rng.uniform(-.4, .4), y)
                    if (kind == 'dead' and rng.random() < .3) and self.free(q, .6):
                        self.put('field_dead', q, -deg + rng.uniform(-3, 3), w=8.2)
                    x += 8.6
                y += 6.6
            if kind == 'dead' and rng.random() < .6:
                self.put('ld_scare', here(rng.uniform(-hw, hw) * .5, rng.uniform(-hh, hh) * .5), rng.uniform(0, 360), .3, 2.0)
            for _ in range(3 if kind == 'stubble' else 1):
                self.put('ld_sheaves' if kind == 'stubble' and rng.random() < .5 else 'hay_rot', here(rng.uniform(-hw, hw) * .8, rng.uniform(-hh, hh) * .8), rng.uniform(0, 360), 1.1, 1.8, w=2.7)
        elif kind == 'orchard':                   # 줄 맞춰 심은 과일나무
            y = -hh + 2
            while y < hh:
                x = -hw + 2
                while x < hw:
                    q = here(x + rng.uniform(-.5, .5), y + rng.uniform(-.5, .5))
                    if rng.random() < .93 and self.free(q, .7):
                        if rng.random() < .1:
                            self.put('stump', q, rng.uniform(0, 360), w=1.0)
                        else:                      # 잎이 남은 것 셋에 벗은 것 하나
                            self.put('ld_fruit_a' if rng.random() < .72 else 'ld_fruit_b', q, rng.uniform(0, 360), .4, 3.0, w=rng.uniform(4.0, 4.9))
                    x += 6.6
                y += 6.6
            for x, y in ((-.35, .28), (.42, -.3)):      # 따다 만 자리: 사다리와 광주리
                self.put('ld_ladder', here(hw * x + 3.5, hh * y + 3.3), rng.uniform(0, 360), .9, 3.0)
        elif kind == 'copse':                     # 밭 사이에 남겨 둔 나무숲
            for _ in range(int(w * h / 42)):
                q = here(rng.uniform(-hw, hw), rng.uniform(-hh, hh))
                k = rng.random()
                if k < .7:
                    self.put(rng.choice(TREES), q, rng.uniform(0, 360), .45, 6.0)
                else:
                    self.put('stump' if k < .88 else 'fallen_log', q, rng.uniform(0, 360))
        elif kind == 'pasture':                   # 가축을 매던 풀밭
            cs = [here(x, y) for x, y in ((-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh))]
            for a in range(4):
                self.fence(cs[a], cs[(a + 1) % 4], 'town_fence', miss=.28)
            self.put('hay_rot', here(-hw * .5, -hh * .4), 20, 1.1, 1.8, w=2.7)
            self.put('barrel', here(hw * .4, hh * .3), 0, .5, 1.0, w=.8)
        elif kind == 'burn':                      # 불을 놓아 물러난 밭
            for _ in range(9):
                q = here(rng.uniform(-hw, hw), rng.uniform(-hh, hh))
                self.put(rng.choice(['stump', 'rubble_a', 'dead_tree_c', 'dirt_heap', 'ruin_beam']), q, rng.uniform(0, 360))
            for _ in range(3):
                self.put(rng.choice(['ash_lying_a', 'ash_crawl', 'ash_lying_b']), here(rng.uniform(-hw, hw) * .8, rng.uniform(-hh, hh) * .8), rng.uniform(0, 360), .5, .5)
        elif kind == 'stone':                     # 갈다가 고대 돌이 걸려 나온 밭
            self.put('rt_shard', here(hw * .2, -hh * .3), 200, 1.4, 4.0, w=4.2)
            for x, y, a in ((-.5, .3, 20), (.1, .5, 70), (.7, .2, 140)):
                self.put('conduit_frag', here(hw * x, hh * y), a, 1.4, .8)
            for x, y in ((-.7, -.5), (-.2, -.1), (.6, -.7), (.8, .7)):
                self.put('dirt_heap', here(hw * x, hh * y), 0, .7, .7)

    def patch(self, c, deg, w, h, kind, fence=0, soil=True):
        """밭 배미 하나보다 작은 뙈기: 길과 밭 사이 남은 땅까지 갈아 먹던 자리. 막는 것은 없다."""
        q = Polygon([turn((c[0] + x, c[1] + y), c, deg) for x, y in ((-w / 2, -h / 2), (w * .46, -h * .47), (w / 2, h * .44), (-w * .42, h / 2))])
        if unary_union([q.intersection(g) for g in self.nogo + self.solid]).area > 2:
            return False
        if soil:
            self.plots.append((q, 'char' if kind == 'char' else 'farm', ''))
        self.crops.append(dict(pts=pts_of(q.buffer(-.7)), deg=round(deg, 1), kind=kind))
        for i in range(fence):                    # 넘어가다 만 울타리
            self.put('town_fence', turn((c[0] + (i - (fence - 1) / 2) * 3.4, c[1] + h / 2 + .8), c, deg), -deg + self.rng.uniform(-9, 9))
        return True

    # ------------------------------------------------------------ 집
    # 집마다 하는 일이 다르다: 집 · 곁채 · 마당 물건이 그 일로 이어진다. 마당 앞(+y)에 길로 난 대문이 있고, 집은 뒤에 선다.
    #  (모델, x, y, yaw, 막는 반지름, 높이, {그 밖})
    HOMES = {
        'grain': [('st_house_round', -3, -6, 0, 3.6, 5.0), ('st_house_stub', 7, -5.4, 0, 2.6, 2.4), ('sacks', 3.2, -4.6, 20, .6, .8), ('sacks', 4.0, -3.2, 80, .6, .8),
                  ('cart_wreck', 7.4, 2.6, 75, 1.5, 1.2), ('st_sorter', -7.6, 1.2, 90, .9, 1.2), ('barrel', .8, -2.8, 0, .45, 1.0, dict(w=.75))],
        'herder': [('st_house_long', -4.4, -6, 0, 4.4, 3.4), ('hay_rot', 5, -6.6, 30, 1.2, 1.8, dict(w=2.8)), ('hay_rot', 8.6, -5.4, 80, 1.2, 1.8, dict(w=2.4)),
                   ('barrel', 3.4, 1.2, 0, .5, 1.0, dict(w=.8)), ('stump', -8, .6, 0, .6, .6, dict(w=1.1)), ('firewood', -.2, -2.6, 90, .8, .8)],
        'weaver': [('st_house_long', 3.6, -6, 0, 4.4, 3.4), ('laundry_line', -5, -4, 12, None, 0), ('laundry_line', -5.6, .4, 8, None, 0), ('st_longtable', 5.4, .6, 80, 1.2, .9),
                   ('log_bench', 3.2, .8, 80, None, 0), ('crate', -.6, -2.4, 25, .5, .9, dict(w=.9)), ('st_well', -9, -6.4, 0, 1.6, 2.4)],
        'kiln': [('st_house_round', 4, -6, 0, 3.6, 5.0), ('st_kiln', -5.6, -4.6, 20, 1.8, 2.8), ('st_brickrow', -8.6, .8, 85, 1.1, .6), ('st_brickrow', -6.4, 2.2, 10, 1.1, .6),
                 ('firewood', -1.8, -3.2, 60, .8, .8), ('firewood', -1.2, -5.4, 20, .8, .8), ('dirt_heap', 7.6, 2.2, 0, .7, .7), ('st_windbreak', -10.4, -3, 80, 1.0, 1.6)],
        'tanner': [('st_house_stub', -6, -6, 0, 2.6, 2.4), ('hide_rack', 1, -5.6, 180, .8, 1.8), ('hide_rack', 5.4, -5.2, 170, .8, 1.8), ('hide_rack', 8.6, -1.6, 110, .8, 1.8),
                   ('cauldron', .8, -.6, 0, .7, 1.0), ('barrel', -2.4, -1.4, 0, .45, 1.0, dict(w=.75)), ('barrel', -3.4, -.6, 0, .45, 1.0, dict(w=.75)), ('st_well', -8.6, 2.2, 0, 1.6, 2.4)],
        'elder': [('st_house_round', 0, -6.4, 0, 3.8, 5.0), ('ward_post', -4.6, -1.8, 0, .3, 1.9), ('ward_post', 4.6, -1.8, 0, .3, 1.9), ('st_ringseat', 0, 1.6, 0, 1.2, .7),
                  ('ledger_stone', 8.2, -5, 20, .7, 1.0), ('wayside_shrine', -8.6, -5.4, 30, .65, 1.5), ('st_oilstand', 7.6, 1.6, 200, .6, 1.4)],
    }

    def home(self, c, deg, trade, flip=False, lived=False, front=7.0):
        """집 한 채와 마당(26 x 18m). deg = 대문(+y)이 향하는 쪽을 돌린 각. flip = 좌우를 뒤집는다. trade 'burnt' = 벽만 남은 집.
        front = 집 자리 가운데에서 앞담까지. 7보다 작으면 마을 집: 앞담이 울타리가 아니라 허리 높이 벽돌담이고 대문 앞에 판석을 깐다."""
        f = -1 if flip else 1
        here = lambda x, y: turn((c[0] + x * f, c[1] + y), c, deg)
        if trade == 'burnt':
            self.wall([here(6, -9), here(-6, -9), here(-6, -3)], 3.2)
            self.wall([here(6, -9), here(6, -5.5)], 2.2), self.wall([here(-6, 0), here(-2, 0)], 1.0)
            items = [('ruin_beam', 1, -5, 30, None, 0), ('rubble_a', -3, -6, 0, None, 0), ('st_stove', 4, -7.4, 0, .7, 1.2), ('ash_huddle', -4.2, -4.4, 60, .5, 1.0),
                     ('ruin_beam', 8.4, -2, 100, None, 0), ('barrel', 7.2, -1, 0, .45, 1.0, dict(w=.75))]
        else:
            items = self.HOMES[trade]
        for m, x, y, yaw, r, h, *kw in items:
            self.put(m, here(x, y), yaw * f - deg, r, h, force=True, **(kw[0] if kw else {}))
        miss = .06 if lived else .2
        if front < 7:
            cut = self.rng.uniform(6.5, 9)
            self.wall([here(-13, front), here(-3, front)], 1.1), self.wall([here(3.4, front), here(cut, front)], 1.1)
            self.wall([here(cut + 1.4, front), here(13, front)], .7), self.wall([here(-13, front), here(-13, front - 5)], 1.1)
            self.put('flagstones', here(.2, front + .4), 45 - deg, sunk=True), self.put('flagstones', here(-.6, front - 2.6), 120 - deg, sunk=True)
            self.put('ward_post', here(-2.7, front - .2), -deg, .3, 1.9, force=True)
        else:
            self.fence(here(-13, 7), here(-3, 7), 'town_fence', miss=miss), self.fence(here(3.4, 7), here(13, 7), 'town_fence', miss=miss)
            self.fence(here(-13, 7), here(-13, -9), 'town_fence', miss=miss)
        self.fence(here(13, front), here(13, -9), 'town_fence', miss=miss)
        if trade == 'herder':                     # 가축 우리
            self.fence(here(2, 1.8), here(2, -8), 'st_fence', miss=miss), self.fence(here(2, 1.8), here(12.6, 1.8), 'st_fence', skip=(1,))
        self.taken.append(Point(c).buffer(5))
        self.homes = getattr(self, 'homes', []) + [(c, trade)]

    def farmstead(self, c, deg, kind, name=None):
        """들 가운데 외딴집. kind a·b·c(탄 집)는 옛 이름: 같은 일이 이어 나오지 않게 차례로 고른다."""
        n = len(getattr(self, 'homes', []))
        trade = 'burnt' if kind == 'c' else (('grain', 'kiln', 'elder') if kind == 'a' else ('herder', 'weaver', 'tanner'))[n % 3]
        self.home(c, deg, trade, flip=n % 2 == 1)

    def row(self, model, pts, step, off, yaw_add=0.0, r=None, h=1.5, start=0.0, miss=0.0, face=False, **kw):
        """길을 따라 같은 것을 고른 간격으로(가로수·이정표·난간). off = 길 가운데에서 왼쪽(+)·오른쪽(-)."""
        L = LineString(pts).length
        s = start
        while s < L:
            p, q = B.along(pts, s, off), B.along(pts, min(L, s + .5), off)
            if self.rng.random() >= miss:
                y = (math.degrees(math.atan2(B.along(pts, s, 0)[0] - p[0], B.along(pts, s, 0)[1] - p[1])) if face else yaw_of(p, q)) + yaw_add
                if r is None or self.free(p, r):
                    self.put(model, p, y, r, h, **kw)
            s += step

    # ------------------------------------------------------------ 마무리
    def find(self, *a, **kw):
        m = B.find(*a, **kw)
        self.markers.append(m)
        self.taken.append(Point(m['at']).buffer(1.6))

    def build(self, spawn, about, clip, extra_areas=(), extra_zone=None):
        road_all = unary_union([LineString(p).buffer(w / 2) for p, w, _, _ in self.roads.values()])
        river = unary_union([LineString(r['pts']).buffer(r['w'] / 2) for r in self.rivers])
        cross = unary_union([LineString(p).buffer(w / 2) for k, (p, w, look, _) in self.roads.items() if k.startswith('x_') and look != 'span'])
        solid = unary_union([river, unary_union(self.solid).difference(unary_union(self.cuts))])
        areas, zones, used = [], [], Polygon()
        if extra_zone:
            zones.append(extra_zone)
        for z in self.zones:
            own = z['poly'].intersection(clip).difference(used)
            used = unary_union([used, z['poly']])
            ids = []
            wide = own.buffer(LAP / 2)
            # 길 먼저(바닥 그림은 look 높이로 겹침), 그다음 밭 배미, 마지막에 바탕 땅
            for k, (p, w, look, edge) in self.roads.items():
                seg = LineString(p).intersection(wide)
                if not k.startswith('x_'):
                    seg = seg.difference(river.buffer(-.5))
                for n, ln in enumerate(lines(seg)):
                    areas.append(dict(shape='path', pts=[[round(x, 1), round(y, 1)] for x, y in ln.coords], w=w, look=look,
                                      id=f'{z["id"]}_{k}_{n}', edge=edge or z['edge'], **({'cover': z['cover']} if z['cover'] else {})))
                    ids.append(areas[-1]['id'])
            walk = own.difference(solid)
            walk = unary_union([walk, road_all.intersection(own).difference(river), cross.intersection(own)]).buffer(-1.1).buffer(1.1)
            for n, (p, look, cover) in enumerate(self.plots):
                for m, q in enumerate(polys(p.intersection(walk))):
                    if q.area > 8 and not q.interiors:
                        areas.append(dict(shape='poly', pts=pts_of(q), look=look, id=f'{z["id"]}_f{n}_{m}', edge=z['edge'], **({'cover': cover} if cover else {})))
                        ids.append(areas[-1]['id'])
            x0, y0, x1, y1 = own.bounds
            for j in range(math.floor(y0 / TILE), math.ceil(y1 / TILE)):
                for i in range(math.floor(x0 / TILE), math.ceil(x1 / TILE)):
                    cell = box(i * TILE - LAP / 2, j * TILE - LAP / 2, (i + 1) * TILE + LAP / 2, (j + 1) * TILE + LAP / 2)
                    n = 0
                    for p in polys(walk.intersection(cell)):
                        for q in no_holes(p):
                            q = q.buffer(.2)
                            if q.area > 6:
                                areas.append(dict(shape='poly', pts=pts_of(q), look=z['look'], id=f'{z["id"]}_g{i}_{j}_{n}', edge=z['edge'],
                                                  **({'cover': z['cover']} if z['cover'] else {})))
                                ids.append(areas[-1]['id'])
                                n += 1
            zones.append(dict(id=z['id'], name=z['name'], areas=ids, **z['kw']))
        return dict(_note='tools/maps 생성(ash_kit·%s) — 손으로 고치지 말 것' % self.id, id=self.id, name=self.name, kind='field', spawn=list(spawn),
                    theme='field', dark=False, faction='', boss_name='', depth='지상', about=about, areas=list(extra_areas) + areas,
                    blocks=self.blocks, landmarks=self.landmarks, markers=self.markers, zones=zones, props=self.props, rivers=self.rivers, crops=self.crops)
