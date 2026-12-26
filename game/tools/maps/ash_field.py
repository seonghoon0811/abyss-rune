"""잿빛 들판 큰 판의 땅(걷는 곳·막힌 곳)을 ash_plan.py의 강·길·성벽·자리에서 만든다. 아직 게임의 field_01과 바꾸지 않았다.
  python3 tools/maps/ash_field.py 결과.json        (shapely 필요)

땅의 순서: 판 전체 − 마른 강(건널목만 빼고) − 광맥 등성이 − 벼랑 골 − 길과 자리를 비켜 선 둔덕 = 걷는 곳.
걷는 곳은 지름 150m 안팎의 칸으로 나눠 id를 붙인다(가까운 칸만 불러오기 위해). 이웃한 칸은 조금씩 겹친다.
"""
import json
import math
import random
import sys

from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

import ash_plan as P

TILE = 140.0            # 칸 한 변(m)
LAP = 0.6               # 이웃한 칸이 겹치는 폭
RIVER_W = 26.0
MOUND_GAP = 58.0        # 둔덕을 뿌리는 간격 → 열린 곳이 한 화면(22 x 16m)의 두 배를 넘지 않게
ROAD_W = {'KING': 13, 'TRADE': 10, 'TRADE2': 10, 'PILG': 9, 'LATEN': 9, 'BANK': 8, 'BANKN': 8, 'CRYPT': 8,
          'ORE': 7, 'HOLE': 6, 'FARMR': 6, 'WEST': 6, 'FORD2': 6}
FORDS = [(355, 205), (366, 560), (400, 762)]      # 징검다리
BRIDGE = (380, 420)
PLACE_R = {'camp': 34, 'post': 62, 'farm': 58, 'nfarm': 40, 'forest': 40, 'hanui': 26, 'market': 34, 'barr': 40, 'keep': 78,
           'craft': 34, 'braz': 82, 'crypt': 72, 'late': 78, 'abbey': 60, 'lake': 98, 'hole': 34, 'ore': 40, 'stock': 78, 'fort': 66}


def smooth(pts, n=6):
    """길이 꺾이지 않고 굽게(캣멀 롬)."""
    if len(pts) < 3:
        return list(pts)
    out, q = [], [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t
                                   + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return out + [pts[-1]]


def blob(c, r, rng):
    n = 9
    return Polygon([(c[0] + r * rng.uniform(.75, 1.2) * math.cos(i * 2 * math.pi / n),
                     c[1] + r * rng.uniform(.75, 1.2) * math.sin(i * 2 * math.pi / n)) for i in range(n)]).buffer(2).buffer(0)


def polys(g):
    if g.is_empty:
        return []
    return [p for p in getattr(g, 'geoms', [g]) if p.geom_type == 'Polygon']


def no_holes(p):
    """구멍 있는 다각형을 구멍을 지나는 세로줄로 갈라 구멍 없는 조각들로."""
    if not p.interiors:
        return [p]
    x = p.interiors[0].centroid.x
    x0, y0, x1, y1 = p.bounds
    out = []
    for half in (box(x0 - 1, y0 - 1, x + LAP / 2, y1 + 1), box(x - LAP / 2, y0 - 1, x1 + 1, y1 + 1)):
        for q in polys(p.intersection(half)):
            out += no_holes(q)
    return out


def pts_of(p):
    return [[round(x, 1), round(y, 1)] for x, y in list(p.simplify(.35).exterior.coords)[:-1]]


def build(seed=7):
    rng = random.Random(seed)
    roads = {k: LineString(smooth(getattr(P, k))).buffer(w / 2) for k, w in ROAD_W.items()}
    road = unary_union(list(roads.values()))
    places = {k: Point(P.P[k]).buffer(r) for k, r in PLACE_R.items()}
    keep_clear = unary_union([road.buffer(9)] + list(places.values()) + [Point(a).buffer(12) for a in P.LAMPS] + [Point(a).buffer(13) for a, _ in P.SPOT])
    # 판의 가장자리는 곧은 선이 아니게
    rim = [blob((x, y), rng.uniform(16, 30), rng) for x, y in
           [(i * 34, e) for e in (0, P.HH) for i in range(int(P.WW / 34) + 2)] + [(e, i * 34) for e in (0, P.WW) for i in range(int(P.HH / 34) + 2)]]
    land = box(0, 0, P.WW, P.HH).difference(unary_union(rim).difference(road.buffer(5)))
    river = LineString(smooth(P.RIVER)).buffer(RIVER_W / 2)
    cross = unary_union([LineString(smooth(P.KING)).buffer(7).intersection(Point(P.q(*BRIDGE)).buffer(34))]
                        + [road.buffer(1).intersection(Point(P.q(*f)).buffer(38)) for f in FORDS])
    lake = Point(P.P['lake']).buffer(92)
    river = river.difference(cross).difference(lake)
    wall_line = LineString(P.WALL)
    town = Polygon(P.WALL)
    ridge = LineString(smooth(P.RIDGE)).buffer(20).difference(places['ore'])
    ravine = LineString(smooth(P.RAVINE)).buffer(18)
    mounds = []
    y = MOUND_GAP * .5
    row = 0
    while y < P.HH:
        x = MOUND_GAP * (.25 + .5 * (row % 2))
        while x < P.WW:
            c = (x + rng.uniform(-11, 11), y + rng.uniform(-9, 9))
            m = blob(c, rng.uniform(10, 19), rng).difference(keep_clear)
            if not town.buffer(14).contains(Point(c)):
                mounds += [q for q in polys(m.buffer(-1.5).buffer(1.5)) if q.area > 40]
            x += MOUND_GAP
        y += MOUND_GAP * .86
        row += 1
    solid = unary_union([river, ridge, ravine] + mounds).difference(road.buffer(1.5).difference(river.buffer(1)))
    walk = unary_union([land.difference(solid), road.intersection(box(0, 0, P.WW, P.HH)).difference(river)])
    walk = walk.buffer(-1.2).buffer(1.2)                      # 몸이 못 지나는 실틈을 메운다
    spawn = Point(P.P['camp'])
    walk = next(p for p in sorted(polys(walk), key=lambda p: -p.area) if p.contains(spawn))
    areas = []
    for j in range(math.ceil(P.HH / TILE)):
        for i in range(math.ceil(P.WW / TILE)):
            cell = box(i * TILE - LAP / 2, j * TILE - LAP / 2, (i + 1) * TILE + LAP / 2, (j + 1) * TILE + LAP / 2)
            n = 0
            for p in polys(walk.intersection(cell)):
                for q in no_holes(p):
                    pts = pts_of(q)
                    if len(pts) >= 3 and q.area > 1.0:
                        areas.append({'shape': 'poly', 'pts': pts, 'look': 'grass', 'id': f'g{i:02d}{j:02d}_{n}'})
                        n += 1
    for k, w in ROAD_W.items():
        for m, piece in enumerate(getattr(LineString(smooth(getattr(P, k))).difference(river.buffer(.2)), 'geoms', [LineString(smooth(getattr(P, k)))])):
            areas.append({'shape': 'path', 'pts': [[round(x, 1), round(y, 1)] for x, y in piece.coords], 'w': w,
                          'look': 'road' if w >= 9 else 'trail', 'id': f'road_{k.lower()}_{m}'})
    gates = unary_union([Point(P.q(690, 345)).buffer(13), Point(P.q(1005, 180)).buffer(13), LineString(P.BREACH).buffer(9)])
    blocks = [{'shape': 'poly', 'pts': pts_of(q), 'look': 'rampart', 'h': 6.0}
              for w in polys(wall_line.buffer(2.6).difference(gates)) for q in no_holes(w)]
    return {'_note': '잿빛 들판 큰 판의 땅(ash_field.py가 만든 시험 지도, 게임에 안 이음).', 'id': 'test_ash', 'name': '잿빛 들판 큰 판', 'kind': 'field',
            'spawn': [round(v, 1) for v in P.P['camp']], 'theme': 'field', 'dark': False, 'faction': '', 'boss_name': '', 'depth': '지상', 'about': '',
            'areas': areas, 'blocks': blocks, 'landmarks': [],
            'markers': [{'id': k, 'type': 'exit', 'to': 'test_ash', 'at': [round(v, 1) for v in P.P[k]], 'r': 1.5, 'name': k}
                        for k in PLACE_R if k != 'camp'],
            'zones': [{'id': 't', 'name': '시험', 'areas': [a['id'] for a in areas], 'packs': 0}], 'props': []}, walk


if __name__ == '__main__':
    m, walk = build()
    with open(sys.argv[1], 'w', encoding='utf-8') as f:
        json.dump(m, f, ensure_ascii=False)
    print('걷는 곳 %.0f㎡ (판의 %.0f%%) · 바닥 %d · 막힘 %d' % (walk.area, 100 * walk.area / (P.WW * P.HH), len(m['areas']), len(m['blocks'])))
