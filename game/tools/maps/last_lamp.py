"""던전의 귀환 등불(12-24, 기획서 01 「지면 보스 앞에서 다시」).

쓰러지면 켜 둔 등불 가운데 가장 가까운 곳에서 일어난다. 그런데 새 던전의 쉼터에는 화로만 있고 등불이 없어 늘 던전 입구에서 다시 섰다.
쉼터마다 등불을 세우고, 보스·중간 보스 자리에서 걸어서 15초 안에 등불이 없으면 들어가는 길목에 하나를 더 세운다.

    python3 tools/maps/last_lamp.py [지도…]      지어 둔 지도 파일에 다시 놓기"""
import heapq
import json
import math
import os
import sys

import numpy as np
import shapely
from shapely.geometry import Point
from shapely.ops import unary_union

import scenery

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps')
STEP, SPEED = 1.0, 6.4                                                    # 걸음 칸(m), 주인공 걸음(m/초, balance player.speed)
FAR, WANT, CLEAR = 15.0 * SPEED, 40.0, 27.0                               # 이보다 멀면 하나 더 · 보스에서 이만큼 앞 · 싸움터(22m) 밖
MINE = 'lamp_rest', 'lamp_last'
# 보스·중간 보스가 서는 자리(게임이 표식 밖에서 세우는 것). 새 던전은 도면의 *_arena 표식을 쓴다.
FOES = {'dungeon_01_f2': [(358.6, -180.0)], 'dungeon_02_f2': [(83.9, 59.5)], 'dungeon_03_f2': [(99.6, 52.8)], 'rift_01_f2': [(118.9, 156.5)], 'rift_02_f2': [(25.3, 201.7)],
        'monastery_01': [(11.7, 5.7), (-9.9, -72.0), (-65.1, -86.1)], 'monastery_03': [(29.0, -12.6)], 'bulwark_01': [(75.6, 3.0), (-50.0, -0.5)], 'bulwark_02': [(-47.7, -56.2)], 'bulwark_03': [(8.0, 11.0)]}


def _walk(open_, start):
    """한 점에서 칸마다의 걸은 거리와 온 칸."""
    far, came, heap = np.full(open_.shape, np.inf), {}, [(0.0, start)]
    far[start] = 0
    while heap:
        d, (j, i) = heapq.heappop(heap)
        if d > far[j, i]:
            continue
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                b, a = j + dj, i + di
                if (dj or di) and 0 <= b < open_.shape[0] and 0 <= a < open_.shape[1] and open_[b, a] and d + math.hypot(dj, di) * STEP < far[b, a] - 1e-9:
                    far[b, a] = d + math.hypot(dj, di) * STEP
                    came[b, a] = (j, i)
                    heapq.heappush(heap, (far[b, a], (b, a)))
    return far, came


def put(m, prop):
    rests = [k for k in m['markers'] if k['type'] == 'rest']
    foes = FOES.get(m['id'], []) + [tuple(k['at']) for k in m['markers'] if k.get('id', '').endswith('_arena')]
    if m.get('kind') != 'dungeon' and m['id'] not in FOES or not (rests or foes):
        return
    m['props'] = [p for p in m['props'] if not str(p.get('id', '')).startswith(MINE)]
    m['markers'] = [k for k in m['markers'] if not str(k.get('id', '')).startswith(MINE)]
    room = unary_union([scenery.shape(a) for a in m['areas']]).buffer(.05).difference(unary_union([scenery.shape(b) for b in m['blocks']]))
    solid = unary_union([Point(p['at']).buffer(p['r']) for p in m['props'] if p.get('r')] + [Point(l['at']).buffer(l.get('r', 2.0)) for l in m.get('landmarks', []) if l.get('solid', True) and 'at' in l])
    free = room.difference(solid)
    x0, y0, x1, y1 = room.bounds
    X, Y = np.meshgrid(np.arange(x0, x1, STEP), np.arange(y0, y1, STEP))
    open_ = shapely.contains_xy(free.buffer(-.5), X, Y)
    # 등불이 설 수 있는 자리: 둘레 1.5m가 비고, 지나갈 틈은 남고, 다른 표식을 가리지 않는다
    busy = unary_union([Point(k['at']).buffer(3.2) for k in m['markers'] if k['type'] != 'light'] + [Point(p['at']).buffer(1.2) for p in m['props']] + [Point(d['at']).buffer(d['w']) for d in m.get('doors', []) if 'at' in d])
    stand = shapely.contains_xy(free.buffer(-1.5).difference(busy), X, Y)

    def cell(c):
        near = np.where(open_, np.hypot(X - c[0], Y - c[1]), np.inf)
        return np.unravel_index(int(np.argmin(near)), near.shape)

    def lamp(id_, at, name):
        m['props'].append(prop('rune_lamp', at, 45, r=.45, h=2.6, lit=False, id=id_))
        m['markers'].append(dict(id=id_, type='lamp', at=list(at), r=2.8, name=name))
        stand[np.hypot(X - at[0], Y - at[1]) < 6] = False

    def at(j, i):
        return round(float(X[j, i]), 2), round(float(Y[j, i]), 2)

    for n, k in enumerate(rests):
        far, _ = _walk(open_, cell(k['at']))
        score = np.where(stand & (far < 24), np.abs(far - 5.0), np.inf)
        if not np.isfinite(score).any():
            raise RuntimeError('%s 쉼터 %s: 등불을 세울 자리가 없다' % (m['id'], k['name']))
        c = at(*np.unravel_index(int(np.argmin(score)), score.shape))
        lamp('lamp_rest%s' % (n or ''), c, k['name'])
    lamps = [k['at'] for k in m['markers'] if k['type'] == 'lamp'] + [m['spawn']]
    for n, f in enumerate(foes):
        far, came = _walk(open_, cell(f))
        was = min(far[cell(c)] for c in lamps)
        if was <= FAR:
            continue
        way, c = [], cell(m['spawn'])                                      # 입구에서 보스까지 가는 길
        while c in came:
            way.append(c)
            c = came[c]
        way = [w for w in way if CLEAR < far[w] < FAR]
        if not way:
            raise RuntimeError('%s: 보스 자리 %s에 이르는 길이 없다' % (m['id'], f))
        W = np.array([(X[w], Y[w]) for w in way])
        score = np.where(stand & (far > CLEAR) & (far < FAR), np.abs(far - WANT), np.inf)
        for j, i in zip(*np.where(np.isfinite(score))):
            off = np.hypot(W[:, 0] - X[j, i], W[:, 1] - Y[j, i]).min()
            score[j, i] += 200 if off > 7 else 4 * abs(off - 2.5)           # 길 옆에 서서 지나가면 켜진다
        c = at(*np.unravel_index(int(np.argmin(score)), score.shape))
        zone = next((z['name'] for z in m['zones'] if any(scenery.shape(a).buffer(.5).contains(Point(c)) for a in m['areas'] if a['id'] in z.get('areas', []))), m['name'])
        lamp('lamp_last%s' % (n or ''), c, zone)
        lamps.append(list(c))
        print('  보스 앞 등불 %s %s: %d초에서 %d초로' % (m['id'], zone, was / SPEED, far[cell(c)] / SPEED))


def main():
    from build_maps import prop
    for i in sys.argv[1:] or sorted(f[:-5] for f in os.listdir(OUT) if f.endswith('.json')):
        path = os.path.join(OUT, i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        if 'markers' not in m or 'areas' not in m:
            continue
        put(m, prop)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
