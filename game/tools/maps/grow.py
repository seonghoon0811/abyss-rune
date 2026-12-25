"""다 지은 지도를 넓힌다(성훈 님 12-23 「맵이 아직도 크기가 작은 느낌인데」).

가로세로를 그냥 늘리면 천막과 밥상 사이가 벌어지고, 벽에 기댄 관이 벽에서 떨어진다. 그래서
 - 방과 굴의 테두리는 k배로 옮긴다(굴은 테두리를 다시 울퉁불퉁하게).
 - 가까이 붙어 있던 것(마을 하나, 야영 자리 하나, 문과 그 앞에 서는 자리)은 한 덩어리로 옮긴다. 덩어리 안의 거리는 그대로다.
 - 벽에 붙어 있던 덩어리는 새 벽까지의 거리도 그대로 둔다.
 - 보스 방(keep)은 크기를 바꾸지 않고 자리만 옮긴다. 보스 규칙과 싸움 시간이 그 크기에 맞춰져 있다.
다른 지도가 이 지도로 들여보내는 자리(arrive)도 함께 옮긴다. 옮긴 뒤 빈자리는 scenery.fill이 채운다."""
import copy
import math

import random

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import nearest_points, split, unary_union

from scenery import berth, shape, turn

NEAR = 3.2                    # 이보다 가까우면 한 덩어리
AT_WALL = 4.0                 # 벽에서 이 안이면 벽까지의 거리를 지킨다

#          k: 배율, way: 길 너비 배율, wave: 테두리를 흔드는 폭(m, 0 = 자로 그은 벽), keep: 크기를 바꾸지 않는 방, packs: 무리 수 배율,
#          isle: 이 넓이마다 돌아 걷는 바위 기둥 하나, lit: 작은 심연의 안전한 빛을 무엇으로 더 세우나, open: 집 줄로 나누지 않는 광장, homes: 가라앉은 집을 앉힐 구역, rows: 방을 나누는 큰 줄 물건
SIZE = {
    'under_01': dict(k=3.0, way=1.75, wave=2.4, isle=1700.0, keep=(), shafts=46.0),
    'dungeon_01': dict(k=1.35, way=1.2, wave=0, keep=()),
    'dungeon_01_f2': dict(k=1.35, way=1.2, wave=0, keep=('d13',)),
    'dungeon_02': dict(k=1.6, way=1.25, wave=0.9, keep=(), packs=1.7),
    'dungeon_02_f2': dict(k=1.6, way=1.25, wave=0.9, keep=('BOSS',), packs=1.7),
    'dungeon_03': dict(k=1.6, way=1.25, wave=0, keep=(), packs=1.7),
    'dungeon_03_f2': dict(k=1.6, way=1.25, wave=0, keep=('BOSS',), packs=1.7),
    'rift_01': dict(k=2.1, way=1.45, wave=1.0, keep=(), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_01_f2': dict(k=2.1, way=1.45, wave=1.0, keep=('BOSS',), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_01_f3': dict(k=2.1, way=1.45, wave=1.0, keep=(), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_01_f4': dict(k=2.1, way=1.45, wave=0.6, keep=(), homes=('w1', 'w2', 'w4', 'w7', 'w8'), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_02': dict(k=2.1, way=1.45, wave=0.9, keep=(), packs=4.6, isle=1900.0, lit='crystal'),
    'rift_02_f2': dict(k=2.1, way=1.45, wave=0.9, keep=('BOSS',), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_02_f3': dict(k=2.1, way=1.45, wave=0.9, keep=(), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_02_f4': dict(k=2.1, way=1.45, wave=0.9, keep=(), packs=4.4, isle=1900.0, lit='crystal'),
    'rift_03': dict(k=1.55, way=1.2, wave=0, keep=(), packs=5.0, lit='house'),
    'rift_03_f2': dict(k=1.5, way=1.2, wave=0, keep=(), open=('e8',), packs=4.0, lit='house'),
    'rift_03_f3': dict(k=1.5, way=1.2, wave=0, keep=('e16',), packs=5.0, lit='house'),
    'rift_03_f4': dict(k=1.5, way=1.2, wave=0, keep=(), open=('e18',), packs=5.0, lit='house'),
    'rift_04': dict(k=1.55, way=1.25, wave=0.8, keep=(), packs=4.6, isle=1900.0, lit='conduit'),
    'rift_04_f2': dict(k=1.5, way=1.25, wave=0.8, keep=(), packs=4.4, isle=1900.0, lit='conduit'),
    'rift_04_f3': dict(k=1.55, way=1.25, wave=0.8, keep=('o16',), packs=5.0, isle=1900.0, lit='conduit'),
    'rift_04_f4': dict(k=1.6, way=1.25, wave=0, keep=(), packs=5.0, isle=1900.0, lit='conduit'),
    # 4·5막의 던전(12-25): 막 하나를 채울 적이 천 마리쯤 모자랐다. 사람이 지은 곳이라 벽은 반듯하게, 보스가 설 방은 그대로
    'cathedral_01': dict(k=1.45, way=1.15, wave=0, keep=(), packs=3.5, rows='hr_m'),
    'cathedral_02': dict(k=1.3, way=1.15, wave=0, keep=('t5',), packs=3.5),
    'cathedral_03': dict(k=1.45, way=1.15, wave=0, keep=(), packs=3.5, rows='hr_m'),
    'cathedral_04': dict(k=1.45, way=1.15, wave=0, keep=('p3',), packs=5.0, rows='hr_m'),
    'shrine_01': dict(k=1.45, way=1.15, wave=0, keep=(), packs=3.5, rows='hr_s'),
    'shrine_02': dict(k=1.45, way=1.15, wave=0, keep=('h13',), packs=3.5, rows='hr_s'),
    'aqueduct_01': dict(k=1.4, way=1.15, wave=0, keep=('w13',), packs=3.5, rows='hr_a'),
    'foundry_01': dict(k=1.45, way=1.15, wave=0, keep=('y13',), packs=3.8, rows='hr_f'),
    'cistern_01': dict(k=1.45, way=1.15, wave=0, keep=('c13',), packs=4.0, rows='hr_c'),
    'tomb_01': dict(k=1.45, way=1.15, wave=0, keep=('t13',), packs=3.8, rows='hr_t'),
}


# 이야기(*_story.py)가 넓히기 전 땅의 자리로 적힌 지도: 이야기를 먼저 더하고 함께 넓힌다
TOLD = ('cathedral_01', 'cathedral_02', 'cathedral_03', 'cathedral_04', 'shrine_01', 'shrine_02', 'aqueduct_01', 'foundry_01', 'cistern_01', 'tomb_01',
        'rift_03', 'rift_03_f2', 'rift_03_f3', 'rift_04', 'rift_04_f3')
# 이야기가 한 번 넓힌 땅(그때의 크기)의 자리로 적힌 지도: 지금 크기로 넓힌 뒤에 이야기의 자리를 옮긴다
RETOLD = {'rift_01': dict(k=1.6, way=1.25, wave=1.0, keep=()), 'rift_01_f2': dict(k=1.6, way=1.25, wave=1.0, keep=('BOSS',)),
          'rift_02': dict(k=1.6, way=1.25, wave=0.9, keep=()), 'rift_02_f2': dict(k=1.6, way=1.25, wave=0.9, keep=('BOSS',))}


def _r2(p):
    return [round(p[0], 2), round(p[1], 2)]


class Slot:
    """지도 안의 자리 하나(또는 함께 움직이는 자리 여럿)."""
    def __init__(self, box, keys):
        self.box, self.keys = box, keys

    def get(self):
        return [self.box[k][:2] for k in self.keys]

    def move(self, dx, dy):
        for k in self.keys:
            v = self.box[k]
            self.box[k] = _r2((v[0] + dx, v[1] + dy)) + list(v[2:])


def _slots(m, others):
    out, tied = [], []
    for name in ('props', 'landmarks', 'gates'):
        out += [Slot(o, ['at']) for o in m.get(name, [])]
    out += [Slot(w['path'], [i]) for p in m['props'] for w in p.get('walks', []) for i in range(len(w['path']))]
    for b in m['blocks']:
        out.append(Slot(b, ['c']) if 'c' in b else Slot(b['pts'], list(range(len(b['pts'])))) if 'pts' in b else Slot(b, ['min', 'max']))
    for k in m['markers']:
        s = Slot(k, [n for n in ('at', 'home', 'back_at') if k.get(n)])
        out.append(s)
        if k['type'] == 'exit' or k['type'] == 'interact' and k.get('look') == 'none':      # 제 몸이 없는 표식은 곁의 물건을 가리킨다
            tied.append(s)
    out += [Slot(d, [n for n in ('at', 'from') if n in d]) for d in m.get('doors', [])]
    out.append(Slot(m, ['spawn']))
    for g in m.get('groups', []):
        out += [Slot(g['sites'], [i]) for i in range(len(g['sites']))]
    for r in m.get('bells', {}).get('rooms', []):
        out += [Slot(r['coffins'], [i]) for i in range(len(r['coffins']))]
        out += [Slot(w, [n]) for w in r['waves'] for n in ('at', 'p', 'face') if w.get(n)]
    law = m.get('law', {})
    out += [Slot(o, ['at']) for n in ('stones', 'walls') for o in law.get(n, [])]
    out += [Slot(g, [0, 1]) for g in law.get('grooves', [])]
    for o in others:
        for k in o['markers']:
            if k.get('to') == m['id'] and k.get('arrive'):
                out.append(Slot(k, ['arrive']))
    return out, tied


def _groups(slots, tied):
    up = list(range(len(slots)))

    def top(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    pts = [s.get() for s in slots]
    cell = {}
    far = {id(s) for s in tied}
    for i, ps in enumerate(pts):
        reach = 6.5 if id(slots[i]) in far else NEAR                 # 문 앞에 서는 자리와 문틀은 문과 함께, 가리키는 물건은 표식과 함께
        for x, y in ps:
            cell.setdefault((int(x // 6.5), int(y // 6.5)), []).append((x, y, i, reach))
    for (cx, cy), here in cell.items():
        near = [q for dx in (-1, 0, 1) for dy in (-1, 0, 1) for q in cell.get((cx + dx, cy + dy), [])]
        for x, y, i, ri in here:
            for x2, y2, j, rj in near:
                if i < j and math.hypot(x - x2, y - y2) < max(ri, rj):
                    up[top(i)] = top(j)
    out = {}
    for i in range(len(slots)):
        out.setdefault(top(i), []).append(i)
    return list(out.values())


def _rough(pts, amp, closed=True, step=4.0):
    """긴 변을 잘게 나누고 물결 셋으로 흔든다. 같은 자리면 늘 같은 모양."""
    out = []
    n = len(pts)
    for i in range(n if closed else n - 1):
        a, b = pts[i], pts[(i + 1) % n]
        L = math.dist(a, b)
        if L < 0.01:
            continue
        nx, ny = (b[1] - a[1]) / L, -(b[0] - a[0]) / L
        c = max(1, round(L / step))
        for j in range(c):
            f = j / c
            x, y = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f
            w = math.sin(x * .21 + y * .13) + .6 * math.sin(y * .47 - x * .31 + 1.7) + .4 * math.sin(x * .9 + y * .8)
            w *= amp / 1.4 * (1 if closed else min(1, 3 * f * (n - 1 - i - f) if i == n - 2 else 3 * (i + f)))
            out.append(_r2((x + nx * w, y + ny * w)))
    return out if closed else out + [_r2(pts[-1])]


def _dig(m, S, walls, busy, want, rng):
    """넓어진 굴 가운데에 사람이 돌아 걷는 큰 바위 기둥을 남긴다: 테두리에서 기둥만큼 파내고, 기둥을 지나는 금으로 나눠 두 덩이로 적는다."""
    zone = {a: z for z in m['zones'] for a in z['areas']}
    for a in [a for a in m['areas'] if a['shape'] == 'poly' and a['id'] in zone]:
        body = Polygon(a['pts']).buffer(0)
        n = int(body.area / want)
        if n < 1:
            continue
        keep, isles = body.buffer(-9.0), []
        x0, y0, x1, y1 = body.bounds
        for _ in range(4000):
            if len(isles) >= n:
                break
            p, r = Point(rng.uniform(x0, x1), rng.uniform(y0, y1)), rng.uniform(4.0, 7.5)
            if not keep.contains(p.buffer(r)) or p.distance(busy) < r + 7.0 or any(p.distance(q) < r + s + 14.0 for q, s in isles):
                continue
            isles.append((p, r))
        parts = [body]
        for p, r in isles:
            turn, fat = rng.uniform(0, 3.14), rng.uniform(1.0, 1.5)
            ring = [(p.x + r * fat * math.cos(t) * math.cos(turn) - r / fat * math.sin(t) * math.sin(turn), p.y + r * fat * math.cos(t) * math.sin(turn) + r / fat * math.sin(t) * math.cos(turn))
                    for t in (math.tau * i / 14 for i in range(14))]
            hole = Polygon(_rough(ring, .8, step=2.5)).buffer(0)
            cut = LineString([(p.x, y0 - 9), (p.x, y1 + 9)])
            parts = [g for q in parts for g in (split(q, cut).geoms if q.intersects(hole) else [q])]
            parts = [g for q in parts for g in (lambda d: getattr(d, 'geoms', [d]))(q.difference(hole)) if g.area > .5]
        if len(parts) == 1:
            continue
        for i, q in enumerate(parts):
            q = max(getattr(q.buffer(.12, join_style=2), 'geoms', [q.buffer(.12, join_style=2)]), key=lambda g: g.area)
            b = dict(a, pts=[_r2(c) for c in q.exterior.coords[:-1]])
            if i:
                b['id'] = '%s_%d' % (a['id'], i)
                m['areas'].insert(m['areas'].index(a) + i, b)
                zone[a['id']]['areas'].append(b['id'])
            else:
                first = b['pts']
        a['pts'] = first


def _carry(slots, tied, old, new, T, still):
    """가까이 선 것끼리 묶어 옛 땅(old)에서 새 땅(new)으로 옮긴다. 벽에 붙은 것은 벽까지의 거리를, 안의 것은 T의 자리를 지킨다."""
    line0, line1 = old.boundary, new.boundary
    for ids in _groups(slots, tied):
        pts = [q for i in ids for q in slots[i].get()]
        fixed = [q for q in pts if any(g.contains(Point(q)) for g in still)]
        if fixed:
            a, b = fixed[0], T(fixed[0])
        else:
            a = min(pts, key=lambda q: line0.distance(Point(q)))
            d = line0.distance(Point(a))
            if d >= AT_WALL:
                a = (sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts))
            b = T(a)
            if d < AT_WALL:
                inside = old.contains(Point(a))
                for _ in range(3):                                       # 벽이 굽은 곳은 한 번에 안 맞는다
                    p = Point(b)
                    q = nearest_points(line1, p)[0]
                    gap = p.distance(q)
                    if gap < .02:
                        break
                    s = (1 if new.contains(p) == inside else -1) * d / gap
                    b = (q.x + (b[0] - q.x) * s, q.y + (b[1] - q.y) * s)
        dx, dy = b[0] - a[0], b[1] - a[1]
        if not fixed:                                                    # 안에 서 있던 것은 안에 남는다
            inner = [(q, min(.5, line0.distance(Point(q)))) for q in pts if old.contains(Point(q))]
            c = T((sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts)))
            for _ in range(40):
                if all(new.contains(Point(q[0] + dx, q[1] + dy)) and line1.distance(Point(q[0] + dx, q[1] + dy)) > r * .9 for q, r in inner):
                    break
                v = (c[0] - a[0] - dx, c[1] - a[1] - dy)
                n = math.hypot(*v)
                if n < .5:
                    break
                dx, dy = dx + v[0] / n * .5, dy + v[1] / n * .5
        for i in ids:
            slots[i].move(dx, dy)


def _still(m, keep):
    """크기를 바꾸지 않는 방들."""
    boss = [x['at'] for x in m['markers'] if x['type'] == 'reward' and x.get('reward') == 'boss']
    return [a for a in m['areas'] if a['id'] in keep or ('BOSS' in keep and a['shape'] != 'path' and boss and shape(a).contains(Point(boss[0])))]


def grow_all(maps, tell):
    """표에 있는 지도를 모두 넓힌다. tell(지도들) = 이야기의 사람·표식을 더하는 함수. 돌려주는 값 = 이야기를 이미 더한 지도 id."""
    tell([m for m in maps if m['id'] in TOLD])
    for m in maps:
        grow(m, maps, SIZE.get(m['id']), tell if m['id'] in RETOLD else None)
    return {*TOLD, *RETOLD}


def _retell(m, was, tell):
    """이야기를 옛 크기(was)의 자리로 더한 뒤, 새로 더해진 것만 지금 땅으로 옮긴다. 옮긴 자리들을 돌려준다."""
    S = RETOLD[m['id']]
    n, j = len(m['props']), len(m['markers'])
    tell([m])
    a0, a1 = ({a['id']: shape(a) for a in o['areas']} for o in (was, m))
    still = []
    for a in _still(was, S['keep']):
        g, h = a0[a['id']].centroid, a1[a['id']].centroid
        still.append((a0[a['id']].buffer(.4), h.x - g.x, h.y - g.y))
    k = SIZE[m['id']]['k'] / S['k']

    def T(p):
        for g, dx, dy in still:
            if g.contains(Point(p[:2])):
                return p[0] + dx, p[1] + dy
        return p[0] * k, p[1] * k
    new = dict(props=m['props'][n:], markers=m['markers'][j:])
    slots = [Slot(o, ['at']) for o in new['props'] + new['markers']] + [Slot(w['path'], [i]) for p in new['props'] for w in p.get('walks', []) for i in range(len(w['path']))]
    there = {k['id']: k['at'] for k in was['markers']}
    here = {k['id']: k['at'] for k in m['markers'][:j]}
    point = {id(k): k['at'] for k in new['markers'] if k.get('look') == 'none'}
    _carry(slots, [], unary_union(list(a0.values())), unary_union(list(a1.values())), T, [s[0] for s in still])
    for k in new['markers']:                                             # 제 몸이 없는 표식은 곁에 있던 비석에 다시 붙인다
        if id(k) in point:
            a = point[id(k)]
            o = min(there, key=lambda i: math.dist(there[i], a))
            if o in here and math.dist(there[o], a) < 4.5:
                k['at'] = _r2((here[o][0] + a[0] - there[o][0], here[o][1] + a[1] - there[o][1]))
    return slots


def grow(m, maps, S, tell=None):
    if not S:
        return
    if tell:
        older = copy.deepcopy(m)
        grow(older, [], RETOLD[m['id']])
    k, rng = S['k'], random.Random(m['id'] + '넓힘')
    old = unary_union([shape(a) for a in m['areas']])
    still = [(a['id'], g.buffer(.4), (g.centroid.x, g.centroid.y)) for a in _still(m, S['keep']) for g in [shape(a)]]

    def T(p):
        for _, g, c in still:
            if g.contains(Point(p[:2])):
                return c[0] * k + p[0] - c[0], c[1] * k + p[1] - c[1]
        return p[0] * k, p[1] * k
    shut = [Point(d['at']) for n in ('doors', 'gates') for d in m.get(n, []) if 'at' in d]
    one = {s[0] for s in still}
    before = {a['id']: shape(a) for a in m['areas']}
    for a in m['areas']:
        if a['shape'] == 'path':
            before[a['id'] + '#0'], before[a['id'] + '#1'] = (Point(a['pts'][e]).buffer(a['w'] / 2) for e in (0, -1))
    for a in m['areas']:
        g = shape(a)
        if a['shape'] == 'circle':
            a['c'] = _r2(T(a['c']))
            a['r'] = round(a['r'] * (1 if a['id'] in one else k), 2)
        elif a['shape'] == 'path':
            narrow = any(g.distance(p) < 1.0 for p in shut)              # 문이 달린 길은 문 너비 그대로
            a['pts'] = [_r2(T(p)) for p in a['pts']]
            if S.get('isle') and not narrow:
                a['pts'] = _rough(a['pts'], 3.0, False, 9.0)
            a['w'] = round(a['w'] * (1 if narrow else S['way']), 2)
        else:
            a['pts'] = [_r2(T(p)) for p in a['pts']]
            if S['wave'] and a['id'] not in one:
                a['pts'] = _rough(a['pts'], S['wave'])
    _tie(m, before)
    new = unary_union([shape(a) for a in m['areas']])
    slots, tied = _slots(m, [o for o in maps if o is not m and 'markers' in o])
    rails = [p for p in m['props'] if p['m'] in ('mine_rail', 'fy_channel')]
    was = [p['at'] for p in rails]
    lone = {id(p) for p in rails}
    slots = [s for s in slots if id(s.box) not in lone]
    _carry(slots, tied, old, new, T, [g for _, g, _ in still])
    for x in m['markers']:                                               # 벽 속에 걸쳐 있던 보상 자리는 안으로
        if x['type'] == 'reward' and not new.contains(Point(x['at'])):
            q = nearest_points(new.buffer(-3.0), Point(x['at']))[0]
            x['at'] = _r2((q.x, q.y))
    more = []
    for i, p in enumerate(rails):                                        # 광차 선로: 벌어진 사이에 같은 토막을 더 깐다
        p['at'] = _r2(T(p['at']))
        if i and p['m'] == rails[i - 1]['m'] == 'mine_rail' and math.dist(was[i], was[i - 1]) < 3.4:
            a, b = rails[i - 1]['at'], p['at']
            n = round(math.dist(a, b) / 2.4)
            more += [dict(p, at=_r2((a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n))) for j in range(1, n)]
    run = []                                                             # 쇳물 길: 곧은 한 줄을 처음부터 끝까지 다시 고르게 깐다(토막 하나 4m)
    for i, p in enumerate([*rails, None]):
        if run and (p is None or p['m'] != 'fy_channel' or math.dist(was[i], was[i - 1]) > 4.6):
            a, b = run[0]['at'], run[-1]['at']
            n = max(1, round(math.dist(a, b) / 4.1))
            spare = [dict(run[0]) for _ in range(n + 1 - len(run))]
            more += spare
            for j, q in enumerate(run + spare):
                q['at'] = _r2((a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n))
            run = []
        if p and p['m'] == 'fy_channel':
            run.append(p)
    m['props'] += more
    for r in m.get('bells', {}).get('rooms', []):
        for w in r['waves']:
            if w.get('r'):
                w['r'] = round(w['r'] * k, 1)
    for z in m['zones']:
        if z.get('packs') and S.get('packs'):
            z['packs'] = round(z['packs'] * S['packs'])
    if tell:
        slots += _retell(m, older, tell)
    busy = unary_union([Point(q).buffer(1.5) for s in slots for q in s.get()])
    if S.get('isle'):
        _dig(m, S, new.boundary, busy, S['isle'], rng)
    if S.get('shafts'):
        _shafts(m, S['shafts'], busy, rng)
    if S.get('rows'):
        _rows(m, ROWS[S['rows']], set(S['keep']), busy, rng)
    if S.get('lit'):
        _lights(m, S['lit'], set(S['keep']), busy, rng, S)
    print('  넓힘 %s: 걷는 땅 %d → %d㎡' % (m['id'], old.area, unary_union([shape(a) for a in m['areas']]).area))


def _tie(m, before):
    """길 끝이 방에 살짝 걸쳐 있던 곳은 넓히면 벌어진다: 닿아 있던 방 안으로 길을 이어 넣는다."""
    now = {a['id']: shape(a) for a in m['areas']}
    for a in m['areas']:
        if a['shape'] != 'path':
            continue
        first, last = before[a['id'] + '#0'], before[a['id'] + '#1']
        for end, cap in ((0, first), (-1, last)):
            touch = [i for i, g in before.items() if '#' not in i and i != a['id'] and g.intersects(cap)]
            if not touch or any(now[i].buffer(-2.0).contains(Point(a['pts'][end])) for i in touch):
                continue
            p = Point(a['pts'][end])
            room = now[min(touch, key=lambda i: now[i].distance(p))]
            q = nearest_points(room.buffer(-3.0) if not room.buffer(-3.0).is_empty else room, p)[0]
            a['pts'].insert(0 if end == 0 else len(a['pts']), _r2((q.x, q.y)))


def _shafts(m, gap, busy, rng):
    """어두운 빈 굴에 하늘 틈 빛을 더 둔다: 빛과 빛 사이가 gap m를 넘지 않게. 반지름 4m 밑이라 그림자를 만들지 않는다(가볍게)."""
    walk = unary_union([shape(a) for a in m['areas']]).buffer(-6.0)
    lit = [Point(l['at']) for l in m['landmarks'] if l['look'] == 'sky_shaft'] + [Point(k['at']) for k in m['markers'] if k['type'] in ('lamp', 'settle')]
    x0, y0, x1, y1 = walk.bounds
    spots = [p for p in (Point(x0 + i * 5.0, y0 + j * 5.0) for i in range(int((x1 - x0) / 5)) for j in range(int((y1 - y0) / 5))) if walk.contains(p)]
    n = 0
    while spots:
        p = max(spots, key=lambda q: min(q.distance(o) for o in lit))
        if min(p.distance(o) for o in lit) < gap:
            break
        m['landmarks'].append(dict(id='shaft_g%d' % n, look='sky_shaft', at=_r2((p.x, p.y)), r=round(rng.uniform(3.0, 3.9), 1), h=32.0, solid=False, name='굴 천장 틈'))
        lit.append(p)
        n += 1


LIT_GAP = {'crystal': 27.0, 'house': 40.0, 'conduit': 34.0}      # 어디에 서든 이 안에 안전한 빛이 있다(m). 빛 밖에서 12초면 잠식이 가득 찬다
HOUSE, PIPE = (4.8, 1.2, 5.0), (5.2, 1.6, 6.0)                       # 가로, 세로, 높이
LIT_HOUSES = ('er_lit_a', 'em_house', 'er_lit_b')
DARK_HOUSES = ('er_round', 'er_low', 'er_arch', 'er_tall', 'er_shop', 'er_melt', 'em_nodoor')
STREET, DOOR = 17.0, 7.2                                             # 집 줄과 줄 사이, 문과 문 사이


def _stand(m, model, p, size):
    """화면을 보고 선 물건과 그 발자국만 한 막힘."""
    from abbey_maps import Y
    from build_maps import poly, prop
    l, w, h = size
    m['props'].append(prop(model, _r2((p.x, p.y)), Y(0)))
    pts = [_r2((p.x + dx, p.y + dy)) for dx, dy in (turn(x, y, 0) for x, y in ((-l / 2, -w / 2), (l / 2, -w / 2), (l / 2, w / 2), (-l / 2, w / 2)))]
    m['blocks'].append(dict(poly(pts, 'prop'), h=h))


def _lamp_at(m, kind, p):
    """안전한 빛 하나: 결정 무더기, 불 켜진 집, 도관 토막. 빛의 가운데를 돌려준다."""
    from build_maps import prop
    n = len([k for k in m['markers'] if k['type'] == 'light'])
    at, r = p, 7.0
    if kind == 'crystal':
        m['props'].append(prop('crystal_cluster_a' if n % 2 == 0 else 'crystal_cluster_b', _r2((p.x, p.y)), n * 67 % 360, r=.8, h=1.8, pool=[r, 100.5]))
    else:
        dx, dy = turn(0, 3.2, 0)
        at, r = Point(p.x + dx, p.y + dy), 8.0
        _stand(m, LIT_HOUSES[n % 3] if kind == 'house' else 'gl_conduits', p, HOUSE if kind == 'house' else PIPE)
        m['props'].append(dict(m='light_pool', at=_r2((at.x, at.y)), pool=[4.6, .85]))
    m['markers'].append(dict(id='light_%d' % n, type='light', at=_r2((at.x, at.y)), r=r))
    return at


HOMES = ('uv_house_a', 'uv_house_c', 'uv_shack', 'uv_house_b', 'uv_street', 'uv_house_c', 'uv_house_a', 'uv_shack')


def _homes(m, ids, room, rng):
    """통째로 가라앉은 마을: 흙덩이째 내려앉은 집을 옛 골목 간격 그대로 앉힌다."""
    from build_maps import circle, prop
    s, n = math.sqrt(.5), rng.randrange(8)
    zone = {a for z in m['zones'] if z['id'] in ids for a in z['areas']}
    for a in [a for a in m['areas'] if a['id'] in zone and a['shape'] == 'poly']:
        g = shape(a).buffer(-7.5).intersection(room)
        x0, y0, x1, y1 = Polygon([((x - y) * s, (x + y) * s) for x, y in a['pts']]).bounds
        for j in range(int((y1 - y0) / 21.0) + 1):
            for i in range(int((x1 - x0) / 19.0) + 1):
                x, y = x0 + 9 + i * 19.0 + (j % 2) * 8.0 + rng.uniform(-1.5, 1.5), y0 + 9 + j * 21.0 + rng.uniform(-1.5, 1.5)
                p = Point((x + y) * s, (y - x) * s)
                if not g.contains(p) or any(Point(q['at']).distance(p) < 15.0 for q in m['props'] if q['m'][:8] == 'uv_house'):
                    continue
                model = HOMES[n % len(HOMES)]
                n += 1
                m['props'].append(prop(model, _r2((p.x, p.y)), 45 + rng.uniform(-9, 9)))
                m['blocks'].append(circle(_r2((p.x, p.y)), 4.6 if 'house' in model else 2.4, 'prop', h=3.0))


def _streets(m, room, rng, open_):
    """잿불 삼킨 균열: 넓은 구역을 집 앞면이 늘어선 골목으로 나눈다. 두세 집마다 샛길이 나고, 줄마다 한두 집만 불이 켜져 있다."""
    s = math.sqrt(.5)
    zone = {a for z in m['zones'] for a in z['areas']}
    for a in [a for a in m['areas'] if a['id'] in zone and a['shape'] == 'poly']:
        scr = [((x - y) * s, (x + y) * s) for x, y in a['pts']]
        x0, x1, y0, y1 = min(p[0] for p in scr), max(p[0] for p in scr), min(p[1] for p in scr), max(p[1] for p in scr)
        rows = max(0, int((y1 - y0 - 14.0) / STREET))
        for j in (1,) if a['id'] in open_ else range(1, rows + 1):                # 광장은 맨 윗줄에만 집을 세우고 비운다
            left = []
            y, x, run, warm = y0 + (y1 - y0) * j / (rows + 1) + rng.uniform(-2, 2), x0 + rng.uniform(6, 15), rng.randint(2, 4), rng.randint(1, 4)
            while x < x1 - 6.0:
                p = Point((x + y) * s, (y - x) * s)
                if room.contains(p):
                    warm -= 1
                    if warm == 0:
                        _lamp_at(m, 'house', p)
                        warm = rng.randint(5, 8)
                    else:
                        left = left or rng.sample(DARK_HOUSES, len(DARK_HOUSES))      # 일곱을 다 쓰고 나서야 되풀이한다
                        _stand(m, left.pop(), p, HOUSE)
                run -= 1
                x += DOOR if run else DOOR + rng.uniform(7.0, 11.0)
                y += rng.uniform(-.6, .6)
                run = run or rng.randint(2, 4)


ROWS = {'hr_t': ('tier', 'names', 'steps', 'fallen'), 'hr_f': ('pour', 'rack', 'finger', 'press'), 'hr_c': ('tank', 'fins', 'pipes', 'ice'),
        'hr_a': ('gate', 'arch', 'basin', 'pipe'), 'hr_s': ('lamps', 'curtain', 'wall', 'benches'), 'hr_m': ('screen', 'pews', 'rune', 'fallen')}
# 전부터 있던 큰 물건도 줄에 끼운다: 모델과 가로, 세로, 높이
ALSO = {'hr_t': (('tb_oaths', 5.0, 1.5, 4.4), ('tb_patch', 6.8, 2.0, 5.2)), 'hr_f': (('cg_frame', 6.8, 2.1, 6.0), ('fy_furnace', 6.2, 6.2, 6.0)), 'hr_c': (('cs_plates', 3.0, 1.2, 2.2), ('cs_plug', 3.4, 3.0, 1.4)),
        'hr_a': (('gl_conduits', 5.2, 1.6, 6.0), ('kp_pipes', 5.2, 1.9, 5.0)), 'hr_s': (('kp_wicks', 4.8, 1.4, 3.0), ('kp_cell', 4.9, 2.3, 3.2)), 'hr_m': (('ms_store', 4.6, 1.3, 3.0), ('ms_textwall', 4.2, .7, 3.7))}
ROWS = {k: [('%s_%s' % (k, n), 5.7, 2.0, 3.0) for n in v] + list(ALSO[k]) for k, v in ROWS.items()}


def _rows(m, models, still, busy, rng):
    """넓은 방을 그 방에서 하던 일로 나눈다: 큰 물건을 두셋씩 이어 줄을 세우고, 줄 사이로 무리가 설 너비를 남긴다.
    화면의 가로로 세워 앞면이 보이게 한다."""
    s = math.sqrt(.5)
    walk = unary_union([shape(a) for a in m['areas']]).buffer(.05)
    calm = unary_union([shape(a) for a in m['areas'] if a['id'] in still or a['shape'] == 'path'] + [Point(k['at']).buffer(max(10.0, berth(k) + 1.0)) for k in m['markers'] if k['type'] in ('exit', 'reward', 'lamp', 'rest', 'spot', 'interact')]
                       + [Point(m['spawn']).buffer(12.0)])
    room = walk.buffer(-5.5).difference(unary_union([shape(b) for b in m['blocks']]).buffer(4.2)).difference(busy.buffer(2.0)).difference(calm)
    zone = {a for z in m['zones'] for a in z['areas']}
    n = 0
    for a in [a for a in m['areas'] if a['id'] in zone and a['id'] not in still and a['shape'] in ('poly', 'circle')]:
        x0, y0, x1, y1 = (lambda g: g.bounds)(Polygon([((x - y) * s, (x + y) * s) for x, y in shape(a).exterior.coords]))
        lines = max(1, int((y1 - y0 - 10.0) / (14.5 if models[0][0][:4] == 'hr_t' else 17.5)))         # 묘역은 관 사이 골목이 좁다
        mine = [models[(n * 2 + i) % 4] for i in (0, 1)] + [models[4 + n % 2]]                    # 구역마다 큰 것 둘과 끼우는 것 하나: 이웃 구역과 다르게
        for j in range(1, lines + 1):
            t = j
            x, run = x0 + rng.uniform(6.0, 14.0), rng.randint(2, 3)
            y = y0 + (y1 - y0) * j / (lines + 1) + rng.uniform(-1.5, 1.5)
            while x < x1 - 6.0:
                p = Point((x + y) * s, (y - x) * s)
                if room.contains(p):
                    k, t = mine[t % 3], t + 1                                         # 같은 것이 나란히 서지 않게 돌아가며
                    _stand(m, k[0], p, k[1:])
                run -= 1
                x += 6.6 if run else 6.6 + rng.uniform(9.0, 15.0)
                run = run or rng.randint(1, 3)
        n += 1


def _lights(m, kind, still, busy, rng, S):
    """넓어진 균열에 안전한 빛을 더 세운다: 빛에서 가장 먼 자리부터."""
    walk = unary_union([shape(a) for a in m['areas']]).buffer(.05)
    calm = unary_union([shape(a) for a in m['areas'] if a['id'] in still] + [Point(k['at']).buffer(24.0) for k in m['markers'] if k.get('reward') == 'boss']
                       + [Point(k['at']).buffer(7.0) for k in m['markers'] if k['type'] in ('exit', 'reward', 'lamp', 'rest', 'spot')] + [Point(m['spawn']).buffer(9.0)])
    room = walk.buffer(-6.5 if kind == 'house' else -5.0).difference(unary_union([shape(b) for b in m['blocks']]).buffer(4.5)).difference(busy.buffer(2.5)).difference(calm)
    first = len([k for k in m['markers'] if k['type'] == 'light'])
    if kind == 'house':
        _streets(m, room, rng, S.get('open', ()))
        room = room.difference(unary_union([shape(b) for b in m['blocks']]).buffer(4.5))
    if S.get('homes'):
        _homes(m, S['homes'], room, rng)
        room = room.difference(unary_union([shape(b) for b in m['blocks']]).buffer(4.5))
    lit = [Point(k['at']) for k in m['markers'] if k['type'] in ('light', 'lamp', 'rest')]
    x0, y0, x1, y1 = walk.bounds
    spots = [p for p in (Point(x0 + i * 3.0, y0 + j * 3.0) for i in range(int((x1 - x0) / 3)) for j in range(int((y1 - y0) / 3))) if room.contains(p)]
    while spots:
        p = max(spots, key=lambda q: min(q.distance(o) for o in lit))
        if min(p.distance(o) for o in lit) < LIT_GAP[kind]:
            break
        lit.append(_lamp_at(m, kind, p))
        spots = [q for q in spots if q.distance(p) > 5.0]
    print('  빛 자리 %s: %d곳 더' % (m['id'], len([k for k in m['markers'] if k['type'] == 'light']) - first))
