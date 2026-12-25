"""가까이 선 마른 나무와 그루터기가 같은 모양이 되지 않게 나눠 섞기(g1.3.674, 모델 = tools/assets/snag_kit.py).

debris.py가 땅이 겪은 일에 맞춰 고른 갈래(바람에 누운 것·벼락 맞은 것·탄 것·버들)는 그대로 두고, 흔한 나무 a·b·c와 그루터기만
둘레 40m에서 가장 덜 쓴 것으로 바꾼다. 바람받이는 누운 나무 셋에 하나를 허리 꺾인 나무로, 물가는 버들 넷에 하나를 한 뿌리 여럿으로.
크기도 자리마다 조금씩 다르다. 두 번 돌려도 같은 것이 나온다.

    python3 tools/maps/tree_mix.py [지도…]
"""
import collections
import glob
import json
import os
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps')
TREE = ['dead_tree_a', 'tr_twist', 'dead_tree_b', 'tr_hollow', 'dead_tree_c', 'tr_copse']
STUMP = ['stump', 'sp_rot', 'sp_snapped', 'sp_shoots']
TALL = {'dead_tree_a': 6.0, 'dead_tree_b': 6.0, 'dead_tree_c': 5.6, 'tr_twist': 5.0, 'tr_hollow': 5.8, 'tr_copse': 6.0, 'tr_snap': 3.3}
WIND = -28.0
NEAR = 40
MARK = 'mix'                                 # 이미 섞은 자리


def turn(p, n):
    return int(abs(p['at'][0]) * 17 + abs(p['at'][1]) * 31) % n


def put(m):
    free = [p for p in m.get('props', []) if MARK not in p and not any(k in p for k in ('group', 'after', 'until', 'y'))]
    n = 0
    for kinds in (TREE, STUMP):
        grid = collections.defaultdict(list)
        for p in sorted((p for p in free if p['m'] in kinds[:1] + ['dead_tree_b', 'dead_tree_c'] * (kinds is TREE)), key=lambda p: (round(p['at'][0] / 12), p['at'][1], p['at'][0])):
            x, y = p['at'][:2]
            c, s = (int(x // NEAR), int(y // NEAR)), turn(p, len(kinds))
            by = collections.Counter(k for i in (-1, 0, 1) for j in (-1, 0, 1) for k, u, v in grid[c[0] + i, c[1] + j] if (u - x) ** 2 + (v - y) ** 2 < NEAR ** 2)
            close = {k for i in (-1, 0, 1) for j in (-1, 0, 1) for k, u, v in grid[c[0] + i, c[1] + j] if (u - x) ** 2 + (v - y) ** 2 < 15 ** 2}
            k = min(kinds[s:] + kinds[:s], key=lambda k: (k in close, by[k]))
            grid[c].append((k, x, y))
            if kinds is TREE and 'w' not in p:
                p['h'] = round(TALL[k] * (.82 + .06 * turn(p, 7)), 2)
            n += p['m'] != k
            p['m'], p[MARK] = k, 1
    for p in free:
        if p['m'] == 'tr_wind' and turn(p, 3) == 0 and 'w' not in p:
            p.update(m='tr_snap', h=round(TALL['tr_snap'] * (.9 + .05 * turn(p, 5)), 2), yaw=round(WIND + turn(p, 40) - 20, 1))
            n += 1
        elif p['m'] == 'tr_pollard' and turn(p, 4) == 0 and 'w' not in p:
            p.update(m='tr_copse', h=round(TALL['tr_copse'] * (.8 + .06 * turn(p, 6)), 2))
            n += 1
        if p['m'] in ('tr_wind', 'tr_pollard', 'tr_snap', 'tr_copse'):
            p[MARK] = 1
    return n


def main():
    for i in sys.argv[1:] or sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(OUT, '*.json'))):
        path = os.path.join(OUT, i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        n = put(m)
        if n:
            with open(path, 'w', encoding='utf-8') as f:
                json.dump(m, f, ensure_ascii=False, indent=1)
            print('  마른 나무 %s: %d개를 바꿈' % (i, n))


if __name__ == '__main__':
    main()
