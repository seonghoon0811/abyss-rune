"""땅을 덮은 것(12-23): 고인 물 · 소금 껍질 · 쌓인 재 · 묵은 밭고랑. 이름이 말하는 땅을 발밑에서 바로 보이게 한다.
물은 발목 깊이라 걸어 지나가고, 길·등·불가는 마른 땅으로 남는다. 어느 것도 길을 막지 않는다.

지도 칸 floods = [{kind, at: 왼쪽 위, cell: 칸(m), deg: 고랑 방향, rows: 칸마다 깊이 0~9(글자 하나)}]. 깊이는 물가에서 떨어진 거리라 화면이 물가를 부드럽게 만든다.
"""
import numpy as np
import shapely
from scipy import ndimage
from shapely import affinity
from shapely.geometry import LineString, Point
from shapely.ops import unary_union

CELL = 2.0
DRY = ('fire_pit', 'lv_torch', 'camp_tent', 'st_kiln', 'forge', 'merchant_wagon', 'hay_rot', 'ld_sheaves')     # 물에 잠기면 말이 안 되는 것 둘레는 뭍
WET = {'fd_jetty': 9.5, 'fd_waterlift': 8.0, 'fd_boardwalk': 8.0}          # 물건 → 둘레로 물이 드는 반지름(m)
# 장 → 구역 → (무엇, 덮는 몫 0~1)
COVER = {
    'ash_02': {'m_reed': ('water', .5)},
    'ash_03': {'n_ford': ('water', .42), 'n_field': ('furrow', .9)},
    'ash_04': {'c_town': ('ash', .56), 'c_barr': ('ash', .46), 'c_keep': ('ash', .42), 'c_north': ('ash', .36)},
    'ash_05': {'b_craft': ('ash', .4), 'b_braz': ('ash', .58)},
    'ash_07': {'s_burn': ('ash', .4)},
    'ash_08': {'l_lake': ('water', .84), 'l_ferry': ('water', .55), 'l_low': ('water', .6), 'l_barn': ('ash', .4)},
    'ash_09': {'g_river': ('water', .4), 'g_salt': ('salt', .8), 'g_field': ('furrow', .9)},
}
SIZE = {'water': 5.0, 'salt': 7.0, 'ash': 3.2}                       # 덮인 자리의 크기(칸)


def _noise(shape, seed, size):
    g = ndimage.gaussian_filter(np.random.default_rng(seed).random(shape), size) + .35 * ndimage.gaussian_filter(np.random.default_rng(seed + 1).random(shape), size * .4) * .4
    return g


def _plots(poly, seed, deg):
    """묵은 밭 배미: 비스듬한 격자에 군데군데 빠진 네모."""
    rng = np.random.default_rng(seed)
    x0, y0, x1, y1 = poly.bounds
    c = ((x0 + x1) / 2, (y0 + y1) / 2)
    R = max(x1 - x0, y1 - y0) * .75
    out = []
    y = -R
    while y < R:
        h = rng.uniform(18, 28)
        x = -R + rng.uniform(0, 12)
        while x < R:
            w = rng.uniform(24, 40)
            if rng.random() < .9:
                out.append(shapely.box(c[0] + x, c[1] + y, c[0] + x + w, c[1] + y + h))
            x += w + rng.uniform(3, 6)
        y += h + rng.uniform(3, 5)
    return affinity.rotate(unary_union(out), deg, origin=c)


def flood(s, m, clip):
    want = COVER.get(m['id'], {})
    streams = unary_union(getattr(s, 'streams', []))                  # 정해 둔 물길(굴): 얕아서 걸어 건넌다
    if not want and streams.is_empty:
        return
    x0, y0, x1, y1 = [round(v / CELL) * CELL for v in clip.bounds]
    nx, ny = int((x1 - x0) / CELL) + 1, int((y1 - y0) / CELL) + 1
    X, Y = np.meshgrid(x0 + np.arange(nx) * CELL, y0 + np.arange(ny) * CELL)
    inside = lambda g: shapely.contains_xy(g, X, Y)
    road = unary_union([LineString(p).buffer(w / 2 + 1.0) for p, w, _, _ in s.roads.values()])
    dry = [road] + [Point(k['at']).buffer({'lamp': 6.0, 'exit': 10.0, 'settle': 26.0, 'rest': 8.0}.get(k['type'], 2.5)) for k in m['markers']]
    dry += [Point(p['at']).buffer(4.0) for p in m['props'] if p['m'] in DRY or p.get('fire') or p['m'] == 'npc']
    keep = {'water': inside(unary_union(dry)), 'furrow': inside(road), 'salt': inside(road.buffer(-1.6)), 'ash': inside(road.buffer(-1.2))}
    masks, degs = {}, {}
    left = clip
    for z in s.zones:                                                 # 먼저 적은 구역이 이긴다(ash_kit.build와 같음)
        own = z['poly'].intersection(left)
        left = left.difference(z['poly'])
        if z['id'] not in want or own.is_empty:
            continue
        kind, share = want[z['id']]
        seed = sum(map(ord, z['id']))
        here = inside(own)
        if kind == 'furrow':
            degs[kind] = seed % 50 - 25
            now = here & inside(_plots(own, seed, degs[kind]))
        else:
            n = _noise(X.shape, seed, SIZE[kind])
            now = here & (n < np.quantile(n[here], share))
        if kind == 'water':                                           # 물에 서 있어야 말이 되는 물건: 앞쪽으로 물을 끌어온다
            pools = [Point(p['at'][0] + 2.2, p['at'][1] + 2.2).buffer(WET[p['m']]) for p in m['props'] if p['m'] in WET]
            if pools:
                now |= here & inside(unary_union(pools))
        masks[kind] = masks.get(kind, np.zeros(X.shape, bool)) | now
    if not streams.is_empty:
        masks['water'] = masks.get('water', np.zeros(X.shape, bool)) | inside(streams)
    m['floods'] = []
    for kind, wet in masks.items():
        wet = ndimage.binary_opening(wet & ~keep[kind], iterations=1)     # 한 칸짜리 웅덩이는 버린다
        d = np.clip(np.round(ndimage.distance_transform_edt(wet) * CELL * 1.3 - .6), 0, 9).astype(int)
        d[wet & (d < 1)] = 1
        m['floods'].append(dict(kind=kind, at=[x0, y0], cell=CELL, deg=degs.get(kind, 0), rows=[''.join(map(str, r)) for r in d]))
        print('  땅 덮음 %s %s: %d㎡' % (m['id'], kind, int(wet.sum() * CELL * CELL)))


def trod(m, pts, wide):
    """줄지어 지나간 자리: 곧은 흙길 하나에 장화 자국과 수레바퀴 골. deg = 길 방향, line = 길 위의 한 점."""
    cell = .5
    L = LineString(pts)
    x0, y0, x1, y1 = [round(v) for v in L.buffer(wide).bounds]
    X, Y = np.meshgrid(np.arange(x0, x1 + cell, cell), np.arange(y0, y1 + cell, cell))
    d = wide / 2 - shapely.distance(L, shapely.points(X, Y))
    k = np.clip(np.round(d * 6), 0, 9).astype(int)
    a, b = pts[0], pts[-1]
    m.setdefault('floods', []).append(dict(kind='trod', at=[x0, y0], cell=cell, deg=round(float(np.degrees(np.arctan2(b[1] - a[1], b[0] - a[0]))), 2), line=[a[0], a[1]], rows=[''.join(map(str, r)) for r in k]))


POOLS = {'kp_shallow': 'water', 'cs_ice': 'ice'}                      # 도면에 찍은 자리 표시 → 까는 것
UNDER = {'cg_frostpipe': 'ice', 'oc_drowncart': 'water', 'oa_wellfall': 'water', 'ob_tank': 'water', 'oc_aqueduct': 'water'}   # 이 물건 밑에도 깐다(물건은 그대로)
FINE = 1.0                                                           # 그 칸(m)


def pools(m):
    """방 안의 고인 물과 언 바닥."""
    for kind in ('water', 'ice'):
        _pool(m, kind)


def _pool(m, kind):
    """고인 물(12-24): 도면이 찍은 자리마다 울퉁불퉁한 물을 번지게 하고, 가까운 것은 하나로 잇는다. 판때기 모델을 깔면 까만 구멍으로 보였다."""
    marks = [k for k, v in POOLS.items() if v == kind]
    spots = [p['at'] for p in m['props'] if p['m'] in marks or UNDER.get(p['m']) == kind]
    laid = any(f['kind'] == kind for f in m.get('floods', []))
    if not spots or (laid and not any(p['m'] in marks for p in m['props'])):   # 지은 지도에 다시 돌리면 이미 깔려 있다
        return
    import scenery
    m['props'] = [p for p in m['props'] if p['m'] not in marks]
    room = unary_union([scenery.shape(a) for a in m['areas']]).buffer(.6)
    dry = unary_union([Point(k['at']).buffer({'exit': 5.0, 'rest': 6.5, 'spawn': 0}.get(k['type'], 1.8)) for k in m['markers']] + [Point(m['spawn']).buffer(5.0)]
                      + [Point(p['at']).buffer(3.5) for p in m['props'] if p['m'] in DRY or p.get('fire') or p['m'] == 'npc'])
    x0, y0 = [min(p[k] for p in spots) - 9 for k in (0, 1)]
    nx, ny = [int((max(p[k] for p in spots) + 9 - v) / FINE) + 1 for k, v in ((0, x0), (1, y0))]
    X, Y = np.meshgrid(x0 + np.arange(nx) * FINE, y0 + np.arange(ny) * FINE)
    seed = sum(map(ord, m['id']))
    wave = _noise(X.shape, seed, 2.4)
    wave = (wave - wave.mean()) / wave.std()
    near = np.min([np.hypot(X - x, Y - y) / (4.6 + 1.6 * ((i * 37) % 10) / 10) for i, (x, y) in enumerate(spots)], axis=0)
    wet = (near + .22 * wave < 1) & shapely.contains_xy(room, X, Y) & ~shapely.contains_xy(dry, X, Y)
    deep = np.clip(np.ceil(ndimage.distance_transform_edt(np.pad(wet, 1))[1:-1, 1:-1] * 2.4), 0, 9).astype(int)
    m.setdefault('floods', []).append({'kind': kind, 'at': [round(x0, 2), round(y0, 2)], 'cell': FINE, 'deg': 0, 'rows': [''.join(map(str, r)) for r in deep]})
    print('  %s %s: 자리 %d, 덮은 넓이 %d㎡' % ({'water': '고인 물', 'ice': '언 바닥'}[kind], m['id'], len(spots), wet.sum() * FINE ** 2))


if __name__ == '__main__':                                           # python3 tools/maps/water.py 지도…   지어 둔 지도의 고인 물만 다시
    import json
    import os
    import sys
    for i in sys.argv[1:]:
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps', i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        pools(m)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)
