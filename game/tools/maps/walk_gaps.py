"""이어진 들판끼리 걸어서 넘어가는 자리(표식 walk)를 비운다(12-26).

두 장의 물건은 서로 모르고 뿌려지므로, 넘어간 쪽 땅에 물건이 서 있으면 몸이 옆으로 밀린다. 표식 앞뒤 AHEAD, 좌우 SIDE 안에
몸을 막는 물건이 닿으면 양쪽 장에서 모두 뺀다. 그 밖(half까지)에는 길목을 알리는 돌기둥과 등이 서 있으므로 둔다. 이야기로 켜지는 것과 사람은 건드리지 않는다. test_walks가 지켜본다.

    python3 tools/maps/walk_gaps.py        다 지은 지도에 다시 맞춘다"""
import glob
import json
import os

from shapely import affinity
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data')
AHEAD, SIDE, BODY = 2.5, 3.0, .5        # 표식 앞뒤·좌우로 비울 거리, 걷는 몸의 반 너비(m)
STAY = ('group', 'after', 'until', 'set', 'wild', 'glow')


def gap(k):
    (x, y), (dx, dy), h = k['at'][:2], k['dir'], min(SIDE, k['half'])
    return Polygon([(x + dx * a * AHEAD - dy * s * h, y + dy * a * AHEAD + dx * s * h) for a, s in ((-1, -1), (1, -1), (1, 1), (-1, 1))]).buffer(BODY)


def clear(maps):
    with open(os.path.join(DATA, 'footprints.json'), encoding='utf-8') as f:
        feet = json.load(f)
    by, ways = {m['id']: m for m in maps}, {}
    for m in maps:
        for k in m.get('markers', []):
            if k['type'] == 'walk':
                for i in (m['id'], k['to']):
                    ways.setdefault(i, []).append(gap(k))
    out = {}
    for i, gaps in ways.items():
        way, gone = unary_union(gaps), []
        for p in by[i]['props']:
            f = feet.get(p['m'], {})
            if not f.get('s') or p['m'] == 'npc' or any(k in p for k in STAY):
                continue
            size = p['w'] / f['base'] if 'w' in p else 1.0
            body = affinity.scale(unary_union([box(*b) for b in f['s']]), size, size, origin=(0, 0))
            if way.intersects(affinity.translate(affinity.rotate(body, -p.get('yaw', 45), origin=(0, 0)), *p['at'][:2])):
                gone.append(p)
        if gone:
            by[i]['props'] = [p for p in by[i]['props'] if not any(p is g for g in gone)]
            out[i] = [(p['m'], p['at']) for p in gone]
            print('  길목 비움 %s: %s' % (i, ' '.join(m for m, _ in out[i])))
    return out


if __name__ == '__main__':
    every = {}
    for path in glob.glob(os.path.join(DATA, 'maps', '*.json')):
        with open(path, encoding='utf-8') as fh:
            every[path] = json.load(fh)
    done = clear(list(every.values()))
    for path, land in every.items():
        if land['id'] in done:
            with open(path, 'w', encoding='utf-8') as fh:
                json.dump(land, fh, ensure_ascii=False, indent=1)
