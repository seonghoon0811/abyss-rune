"""다 지은 지도를 넓힌다(성훈 님 12-23 「맵이 아직도 크기가 작은 느낌인데」).

가로세로를 그냥 늘리면 천막과 밥상 사이가 벌어지고, 벽에 기댄 관이 벽에서 떨어진다. 그래서
 - 방과 굴의 테두리는 k배로 옮긴다(굴은 테두리를 다시 울퉁불퉁하게).
 - 가까이 붙어 있던 것(마을 하나, 야영 자리 하나, 문과 그 앞에 서는 자리)은 한 덩어리로 옮긴다. 덩어리 안의 거리는 그대로다.
 - 벽에 붙어 있던 덩어리는 새 벽까지의 거리도 그대로 둔다.
 - 보스 방(keep)은 크기를 바꾸지 않고 자리만 옮긴다. 보스 규칙과 싸움 시간이 그 크기에 맞춰져 있다.
다른 지도가 이 지도로 들여보내는 자리(arrive)도 함께 옮긴다. 옮긴 뒤 빈자리는 scenery.fill이 채운다."""
import math

import random

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import nearest_points, split, unary_union

from scenery import shape

NEAR = 3.2                    # 이보다 가까우면 한 덩어리
AT_WALL = 4.0                 # 벽에서 이 안이면 벽까지의 거리를 지킨다

#          k: 배율, way: 길 너비 배율, wave: 테두리를 흔드는 폭(m, 0 = 자로 그은 벽), keep: 크기를 바꾸지 않는 방, packs: 무리 수 배율
SIZE = {
    'under_01': dict(k=3.0, way=1.75, wave=2.4, isle=1700.0, keep=(), shafts=46.0),
    'dungeon_01': dict(k=1.35, way=1.2, wave=0, keep=()),
    'dungeon_01_f2': dict(k=1.35, way=1.2, wave=0, keep=('d13',)),
    'dungeon_02': dict(k=1.6, way=1.25, wave=0.9, keep=(), packs=1.7),
    'dungeon_02_f2': dict(k=1.6, way=1.25, wave=0.9, keep=('BOSS',), packs=1.7),
    'dungeon_03': dict(k=1.6, way=1.25, wave=0, keep=(), packs=1.7),
    'dungeon_03_f2': dict(k=1.6, way=1.25, wave=0, keep=('BOSS',), packs=1.7),
    'rift_01': dict(k=1.6, way=1.25, wave=1.0, keep=(), packs=1.7),
    'rift_01_f2': dict(k=1.6, way=1.25, wave=1.0, keep=('BOSS',), packs=1.7),
    'rift_02': dict(k=1.6, way=1.25, wave=0.9, keep=(), packs=1.7),
    'rift_02_f2': dict(k=1.6, way=1.25, wave=0.9, keep=('BOSS',), packs=1.7),
}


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
    for b in m['blocks']:
        out.append(Slot(b, ['c']) if 'c' in b else Slot(b['pts'], list(range(len(b['pts'])))) if 'pts' in b else Slot(b, ['min', 'max']))
    for k in m['markers']:
        s = Slot(k, [n for n in ('at', 'home', 'back_at') if k.get(n)])
        out.append(s)
        if k['type'] == 'exit':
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
        reach = 6.5 if id(slots[i]) in far else NEAR                 # 문 앞에 서는 자리와 문틀은 문과 함께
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


def grow(m, maps):
    S = SIZE.get(m['id'])
    if not S:
        return
    k, rng = S['k'], random.Random(m['id'] + '넓힘')
    old = unary_union([shape(a) for a in m['areas']])
    still = []
    boss = [x['at'] for x in m['markers'] if x['type'] == 'reward' and x.get('reward') == 'boss']
    for a in m['areas']:
        if a['id'] in S['keep'] or ('BOSS' in S['keep'] and a['shape'] != 'path' and boss and shape(a).contains(Point(boss[0]))):
            g = shape(a)
            still.append((a['id'], g.buffer(.4), (g.centroid.x, g.centroid.y)))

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
    line0, line1 = old.boundary, new.boundary
    slots, tied = _slots(m, [o for o in maps if o is not m and 'markers' in o])
    rails = [p for p in m['props'] if p['m'] == 'mine_rail']
    was = [p['at'] for p in rails]
    lone = {id(p) for p in rails}
    slots = [s for s in slots if id(s.box) not in lone]
    for ids in _groups(slots, tied):
        pts = [q for i in ids for q in slots[i].get()]
        fixed = [q for q in pts if any(g.contains(Point(q)) for _, g, _ in still)]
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
    for x in m['markers']:                                               # 벽 속에 걸쳐 있던 보상 자리는 안으로
        if x['type'] == 'reward' and not new.contains(Point(x['at'])):
            q = nearest_points(new.buffer(-3.0), Point(x['at']))[0]
            x['at'] = _r2((q.x, q.y))
    more = []
    for i, p in enumerate(rails):                                        # 광차 선로: 벌어진 사이에 같은 토막을 더 깐다
        p['at'] = _r2(T(p['at']))
        if i and math.dist(was[i], was[i - 1]) < 3.4:
            a, b = rails[i - 1]['at'], p['at']
            n = round(math.dist(a, b) / 2.4)
            more += [dict(p, at=_r2((a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n))) for j in range(1, n)]
    m['props'] += more
    for r in m.get('bells', {}).get('rooms', []):
        for w in r['waves']:
            if w.get('r'):
                w['r'] = round(w['r'] * k, 1)
    for z in m['zones']:
        if z.get('packs') and S.get('packs'):
            z['packs'] = round(z['packs'] * S['packs'])
    busy = unary_union([Point(q).buffer(1.5) for s in slots for q in s.get()])
    if S.get('isle'):
        _dig(m, S, line1, busy, S['isle'], rng)
    if S.get('shafts'):
        _shafts(m, S['shafts'], busy, rng)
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
