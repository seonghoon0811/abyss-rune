"""막힌 땅에 길이 난 지역(빛 결정 숲·사슬 황무지…)을 여러 장으로 짓는 틀. 지역마다 다른 것은 Land 하나에 적는다.

들판은 트인 땅에 둔덕이 있고, 이 틀은 거꾸로 막힌 땅(줄기·벼랑)에 길이 있다. 길은 갈라졌다 다시 만나고 사이사이 싸울 빈터가 열린다.
물건은 길 위가 아니라 길에서 파인 자리(화면 위쪽)에 놓아 걸음을 막지 않는다. 장끼리 좌표가 이어져 걸어서 넘어간다."""
import math

import shapely
import shapely.ops
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

import ash_kit as K
import ash_rest as R
import water


class Land:
    """지역 하나.

    zones  구역 id → (이름, 가운데, 빈터 반지름, 공기, 바닥, 무리, 간격, 적, 레벨, 길 폭, 빈터 비율)
    ways   큰길 이름(구역 머리글자_구역) → (점, 폭)
    scenes 구역 → [(파인 자리 반지름, 수, 묶음)…]: 그 구역에만 있는 것
    lay    장 → 손으로 놓는 함수
    side   구역 → 길섶의 낮은 것 넷의 비율, low = 그 넷의 모델
    open   구역 → 외딴 큰 것(줄기·바위 기둥)을 세우지 않는 반지름"""

    def __init__(self, name, pre, ids, zones, ways, bounds, spawn, about, scenes, lay, seed, links, style, cover=lambda z: 'moss', edge=lambda z: None, low=(), side=None, side0=(4, 3, 3, 1), open_=None,
                 lone=(), lone_low=(), lone_r=.8, lean=(), road='trail', litter=None, bare=(), grain=(11, 7, .68, .16), theme=''):
        self.name, self.pre, self.ids, self.zones, self.ways, self.bounds, self.spawn, self.about = name, pre, ids, zones, ways, bounds, spawn, about
        self.scenes, self.lay, self.seed, self.links, self.style, self.cover, self.edge = scenes, lay, seed, links, style, cover, edge
        self.low, self.side, self.side0, self.open, self.lone, self.lone_low, self.lone_r, self.lean, self.road = low, side or {}, side0, open_ or {}, lone, lone_low, lone_r, lean, road
        self.litter = litter or {}                    # 구역(없으면 '') → 빈 바닥에 흩어진 낮은 것(밟고 지나간다)
        self.grain = grain                            # 샛길의 결: 갈림점 흔들림 · 길 휨 · 곧은 이음이 남을 비율 · 빗긴 이음의 비율(도시는 곧은 격자)
        self.theme = theme                            # 'under' = 땅속(하늘이 없고 벽이 천장까지 선다)
        self.bare = bare                              # 가운데를 손으로 놓았거나 싸움터로 비워 둔 구역
        self.C = {k: v[1] for k, v in zones.items()}
        self.land = unary_union([box(*b) for b in bounds.values()])
        self.cells = {k: self.cell(k) for k in zones}
        self.paths = {k: (K.smooth(p), w) for k, (p, w) in ways.items()}

    def ids_in(self, sid):
        """이 장에 드는 구역."""
        b = box(*self.bounds[sid])
        return [k for k in self.zones if b.contains(Point(self.C[k]))]

    def cell(self, k):
        """구역 땅: 다른 구역보다 이 구역 가운데에 가까운 곳(빈터가 넓은 구역일수록 조금 더 가진다)."""
        p = box(*self.land.buffer(200).bounds)
        for j in self.zones:
            if j == k:
                continue
            a, b = self.C[k], self.C[j]
            d = math.dist(a, b)
            t = .5 + (self.zones[k][2] - self.zones[j][2]) / d * .9
            ux, uy = (b[0] - a[0]) / d, (b[1] - a[1]) / d
            m = (a[0] + ux * d * t, a[1] + uy * d * t)
            q = [(m[0] - uy * 4000, m[1] + ux * 4000), (m[0] + uy * 4000, m[1] - ux * 4000)]
            p = p.intersection(Polygon([q[0], q[1], (q[1][0] - ux * 4000, q[1][1] - uy * 4000), (q[0][0] - ux * 4000, q[0][1] - uy * 4000)]))
        return p

    def zone_of(self, p):
        return next((k for k, q in self.cells.items() if q.contains(Point(p))), next(iter(self.zones)))

    def seams(self):
        """큰길이 장의 경계를 넘는 자리 → ash_rest.LINKS와 같은 꼴."""
        out = list(self.links)
        for i, a in enumerate(self.ids):
            for b in self.ids[i + 1:]:
                A, B = box(*self.bounds[a]), box(*self.bounds[b])
                e = A.boundary.intersection(B.boundary)
                if e.length < 1:
                    continue
                for name, (pts, _) in self.paths.items():
                    hit = LineString(pts).intersection(e.buffer(.05))
                    if hit.is_empty:
                        continue
                    q = hit.centroid
                    vert = abs(e.bounds[2] - e.bounds[0]) < 1
                    c = B.centroid
                    d = (1 if c.x > q.x else -1, 0) if vert else (0, 1 if c.y > q.y else -1)
                    ends = [self.pre + n for n in name.split('_') if self.pre + n in self.zones]
                    za, zb = (self.zones[([z for z in ends if S.contains(Point(self.C[z]))] or self.ids_in(i_) or ends)[0]][0] for S, i_ in ((B, b), (A, a)))
                    out.append((a, b, (round(q.x, 1), round(q.y, 1)), d, za + ' 쪽', zb + ' 쪽'))
        return out

    def join_links(self):
        if not any(ln[0] in self.ids and ln[1] in self.ids for ln in R.LINKS):          # 스크립트로 바로 돌리면 지역 파일이 두 번 읽힌다
            R.LINKS += self.seams()

    def build(self, module, only=None):
        """only 장들을 나눠 짓는다. module = 이 지역을 LAND로 적어 둔 파일 이름(일꾼이 다시 읽는다)."""
        import multiprocessing
        only = only or self.ids
        with multiprocessing.Pool(min(3, len(only))) as pool:
            out = pool.map(_one, [(module, i) for i in only], chunksize=1)
        R.LEVELS.update({m['id']: {z['id']: self.zones[z['id']][8] for z in m['zones']} for m in out})
        return out


def _one(job):
    import importlib

    import build_maps
    return sheet(build_maps, importlib.import_module(job[0]).LAND, job[1])


class Trail(K.Sheet):
    """막힌 땅에 길을 내는 장. ways(걷는 땅)를 모아 두었다가 나머지를 모두 막는다."""

    def __init__(self, land, id_):
        super().__init__(id_, land.name, land.seed + int(id_[-2:]))
        self.land = land
        self.open, self.lines = [], []        # 걷는 땅 조각 · 길 가운데 줄 [(LineString, 폭)]

    def put(self, m, c, yaw=0, *a, **k):
        return super().put(m, c, 90 + self.rng.uniform(-14, 14) if m in self.land.lean else yaw, *a, **k)

    def way(self, pts, w):
        ln = LineString(pts)
        self.lines.append((ln, w))
        self.open.append(ln.buffer(w / 2))

    def glade(self, c, r):
        self.open.append(K.lump(c, r / .97, self.rng, 11))

    def islands(self, walk):
        """넓은 데마다 외따로 선 큰 것(줄기·바위 기둥). 길은 비우고, 사이로 5m는 남긴다."""
        if not self.land.lone:
            return
        ways = unary_union([LineString(p).buffer(w / 2 + 3.4) for p, w, _, _ in self.roads.values()])
        deep = walk.buffer(-3.8).difference(ways)
        x0, y0, x1, y1 = walk.bounds
        n = 0
        for _ in range(int(deep.area / 9)):
            c = (self.rng.uniform(x0, x1), self.rng.uniform(y0, y1))
            if not deep.contains(Point(c)) or any(t.contains(Point(c)) for t in self.taken) or any(math.dist(c, m['at']) < 11 for m in self.markers):
                continue
            if self.put(self.rng.choice(self.land.lone), c, self.rng.uniform(0, 360), self.land.lone_r, 9.0):
                self.taken.append(Point(c).buffer(6.5))
                n += 1
                for m in self.land.lone_low:
                    t = self.rng.uniform(0, math.tau)
                    self.put(m, (c[0] + math.cos(t) * 1.7, c[1] + math.sin(t) * 1.7), self.rng.uniform(0, 360))
        print('  외딴 것', self.id, n)


def trails(s, b):
    """줄기 덩이 사이 길: 흔들린 격자의 점들을 이웃끼리 잇되 셋 가운데 하나는 끊어, 갈라졌다 다시 만나게 한다."""
    r = s.rng
    x0, y0, x1, y1 = b
    G = 43.0
    shake, bend, keep, slant = s.land.grain
    nx, ny = round((x1 - x0 - 44) / G), round((y1 - y0 - 44) / G)
    gx, gy = (x1 - x0 - 44) / nx, (y1 - y0 - 44) / ny
    N = {(i, j): (x0 + 22 + (i + .5) * gx + r.uniform(-shake, shake), y0 + 22 + (j + .5) * gy + r.uniform(-shake, shake)) for i in range(nx) for j in range(ny)}
    for (i, j), p in N.items():
        z = s.land.zones[s.land.zone_of(p)]
        if r.random() < z[10]:
            s.glade(p, r.uniform(9.5, 15.5))
        for q in ((i + 1, j), (i, j + 1), (i + 1, j + 1) if (i + j) % 2 else (i - 1, j + 1)):
            if q in N and r.random() < (keep if q[0] == i or q[1] == j else slant):
                a, c = p, N[q]
                L = math.dist(a, c)
                n = ((a[1] - c[1]) / L, (c[0] - a[0]) / L)
                k = r.uniform(-bend, bend)
                m = ((a[0] + c[0]) / 2 + n[0] * k, (a[1] + c[1]) / 2 + n[1] * k)
                s.way(K.smooth([a, m, c]), r.uniform(*z[9]))


def pockets(s, clip):
    """장면 자리: 길 옆(화면 위쪽)을 파고 그 안에 놓는다. 길은 그대로 비고, 물건은 줄기·벼랑에 가리지 않는다."""
    r = s.rng
    out = []
    busy = [Point(m['at']).buffer(9) for m in s.markers] + s.taken
    lines = [(LineString(p), w) for p, w, _, _ in s.roads.values()] + s.lines
    for z in s.land.zones:
        ground = s.land.cells[z].intersection(clip).buffer(-6)
        if ground.is_empty or z not in s.land.scenes or ground.area < 3000:
            continue
        near = [(ln, w) for ln, w in lines if ln.intersects(ground)]
        big = [(ln, w) for ln, w in lines[:len(s.roads)] if ln.intersects(ground)]            # 사람이 먼저 걷는 큰길에 절반을 놓는다
        share = ground.area / s.land.cells[z].intersection(s.land.land).area
        jobs = [(rad, g, k) for k, (rad, n, g) in enumerate(s.land.scenes[z]) for _ in range(max(1, round(n * share)) if share > .12 else round(n * share))]
        gap = math.sqrt(ground.area / max(1, len(jobs))) * .72
        for k in range(3):                              # 같은 장면이 이어 나오지 않게 섞는다
            r.shuffle(jobs)
        put = []
        for rad, g, kind in jobs:
            for t in range(900):
                ln, w = r.choice(big if big and r.random() < .5 else near)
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
        print('  장면 %s %s: %d/%d' % (s.id, s.land.zones[z][0], len(put), len(jobs)))
    return out


def mark(s, i, at, name, r=2.0, **kw):
    """이야기 자리(스토리 스레드가 퀘스트에서 부르는 표식)."""
    s.markers.append(dict(id=i, type='spot', at=[float(at[0]), float(at[1])], name=name, **kw))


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


def sheet(b, L, sid):
    K.B = b
    s = Trail(L, sid)
    s.quiet, s.gates = [], []
    B0 = L.bounds[sid]
    X0, Y0, X1, Y1 = B0
    here = box(*B0)
    for k, (pts, w) in L.paths.items():
        for n, ln in enumerate(K.lines(LineString(pts).intersection(here.buffer(38, join_style=2)))):
            if ln.length > 12:
                s.road(f'{k}{n or ""}', list(ln.coords), w, L.road, L.style, soft=False)
    s.taken += [Point(at).buffer(17) for a, b_, at, *_ in R.LINKS if sid in (a, b_)]
    for z in L.zones:
        name, c, rad, air, look, packs, gap, fac, lv, _, _ = L.zones[z]
        part = L.cells[z].intersection(here)
        if part.area < 400:
            continue
        n = max(1, round(packs * part.area / L.cells[z].intersection(L.land).area))
        s.zone(z, name, list(part.exterior.coords)[:-1], look, L.edge(z) or L.style, L.cover(z), air=air, gap=gap, packs=n, faction=fac)
        if here.contains(Point(c)):
            s.glade(c, rad)
    s.zones[-1]['poly'] = here.buffer(40, join_style=2)
    L.lay[sid](s)
    for z in L.zones:
        if here.contains(Point(L.C[z])) and z not in L.bare:
            court(s, z, L.C[z], L.zones[z][2])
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
    over = unary_union([LineString(p).buffer(w / 2) for k, (p, w, _, _) in s.roads.items() if k.startswith('x_')])          # 물·틈을 건너는 다리
    pond = unary_union([LineString(q['pts']).buffer(q['w'] / 2) for q in s.rivers]) if s.rivers else Polygon()
    walk = unary_union(s.open + [roads] + [Point(m['at']).buffer(8) for m in s.markers if m['type'] in ('reward', 'lamp')]).buffer(1.2).buffer(-1.2).intersection(clip)
    walk = join(s, unary_union([walk.difference(pond), over]), roads.difference(pond), clip)
    walk = unary_union([walk.difference(pond), over])                                              # 틈을 가로질러 이은 토막은 다시 끊는다
    main = [p for p in K.polys(walk) if p.intersects(roads)]                                      # 그래도 닿지 않는 부스러기는 막힌 땅으로 돌린다
    s.solid.append(clip.buffer(60).difference(unary_union(main)))
    for c, g in scenes:
        s.puts(g, c, s.rng.uniform(-14, 14))
        s.taken.append(Point(c).buffer(2.5))
    R.fill_lamps(s, clip)
    s.islands(unary_union(main).difference(unary_union([Point(L.C[z]).buffer(r) for z, r in L.open.items()])))
    dress(s, unary_union(main))
    litter(s, unary_union(main))
    m = s.build(L.spawn[sid], L.about[sid], clip)
    for z in m['zones']:
        z['kind'] = L.style
    if s.gates:
        m['gates'] = s.gates                         # 이야기가 열어 줄 때까지 길을 막는 것
    if L.theme:
        m.update(theme=L.theme, depth='지하')
    water.flood(s, m, clip)
    lone = [p for p in m['markers'] if p['type'] in ('reward', 'spot', 'lamp') and not unary_union(main).buffer(1).contains(Point(p['at']))]
    if lone:
        raise RuntimeError(f'{sid}: 막힌 땅에 갇힌 표식 {[p["id"] for p in lone]}')
    print(sid, '걷는 땅 %d%% · 물건 %d' % (100 * unary_union(main).area / here.area, len(m['props'])))
    return m


def court(s, z, c, rad):
    """구역 가운데: 그 구역의 장면 셋을 화면 위쪽 반원에 둘러 세운다. 구역 이름이 뜨는 자리에서 그곳의 물건이 바로 보여야 한다."""
    jobs = [j for j in s.land.scenes.get(z, ()) if j[0] <= 4.0]
    s.rng.shuffle(jobs)
    for (r, _, g), a in zip(jobs[:3], (178, 225, 272)):
        t = math.radians(a + s.rng.uniform(-9, 9))
        d = min(rad - 2, 8.5) + r * .5
        q = (c[0] + math.cos(t) * d, c[1] + math.sin(t) * d)
        if any(k.intersects(Point(q).buffer(r * .8)) for k in s.taken) or any(LineString(p).distance(Point(q)) < w / 2 + r * .5 for p, w, _, _ in s.roads.values()):
            continue
        s.puts(g, q, s.rng.uniform(-14, 14))
        s.taken.append(Point(q).buffer(r))


def litter(s, walk, only=None):
    """빈 바닥에 흩어진 낮은 것: 길을 뺀 넓은 데마다 8m에 하나꼴."""
    r = s.rng
    ways = unary_union([LineString(p).buffer(w / 2 - .8) for p, w, _, _ in s.roads.values()])
    deep = walk.buffer(-1.6).difference(ways)
    x0, y0, x1, y1 = walk.bounds
    shapely.prepare(deep)
    seen = {}
    for _ in range(int(deep.area / 14)):
        c = (r.uniform(x0, x1), r.uniform(y0, y1))
        k = (int(c[0] // 7), int(c[1] // 7))
        if k in seen or not deep.contains(Point(c)):
            continue
        kinds = only or s.land.litter.get(s.land.zone_of(c), s.land.litter.get('', ()))
        if not kinds or any(t.contains(Point(c)) for t in s.taken) or any(math.dist(c, m['at']) < 2.5 for m in s.markers):
            continue
        seen[k] = 1
        m = r.choice(kinds)
        m, w = m if isinstance(m, tuple) else (m, None)
        s.put(m, c, r.uniform(0, 360), None, 0, **({'w': round(w * r.uniform(.8, 1.25), 2)} if w else {}))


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
        k = s.land.side.get(s.land.zone_of(c), s.land.side0)
        if r.random() * 11 > sum(k):
            continue
        s.put(r.choices(s.land.low, k)[0], c, r.uniform(0, 360))
