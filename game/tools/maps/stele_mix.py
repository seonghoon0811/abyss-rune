"""룬 비석 나눠 섞기(g1.3.672): 같은 돌 하나가 200곳에 서던 것을 새긴 룬이 다른 여섯으로.

가까이 선 비석끼리는 다른 것이 되게, 자리 차례대로 둘레 40m에서 가장 덜 쓴 것을 고른다. 모델 = tools/assets/stele_kit.py.

    python3 tools/maps/stele_mix.py [지도…]
"""
import collections
import glob
import json
import os
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps')
KINDS = ['rune_stone'] + ['rune_stone_' + r for r in ('awaken', 'bladewind', 'hunt', 'riposte', 'runelight')]
OLD = 'rune_stone_burst'                                      # 새기면 짐승 발자국으로 보여 뺀 것. 옛 지도에 남아 있으면 바꾼다
NEAR = 40


def put(m):
    mine = sorted((p for p in m.get('props', []) if p['m'] in KINDS or p['m'] == OLD), key=lambda p: (p['at'][0], p['at'][1]))
    used, done = collections.Counter(), []
    for p in mine:
        x, y = p['at'][:2]
        by = collections.Counter(q['m'] for q in done if (q['at'][0] - x) ** 2 + (q['at'][1] - y) ** 2 < NEAR ** 2)
        turn = int(abs(x * 7.3 + y * 13.7)) % len(KINDS)
        p['m'] = min(KINDS[turn:] + KINDS[:turn], key=lambda k: (by[k], used[k]))
        used[p['m']] += 1
        done.append(p)
    return len(mine)


def main():
    for i in sys.argv[1:] or sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(OUT, '*.json'))):
        path = os.path.join(OUT, i + '.json')
        with open(path, encoding='utf-8') as f:
            text = f.read()
        if '"rune_stone' not in text:
            continue
        m = json.loads(text)
        n = put(m)
        if n:
            with open(path, 'w', encoding='utf-8') as f:
                json.dump(m, f, ensure_ascii=False, indent=1)
            print('  룬 비석 %s: %d개' % (i, n))


if __name__ == '__main__':
    main()
