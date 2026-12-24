"""지역 하나만 다시 짓고 들판 색인·레벨 표까지 맞춘다. 끝엔 build_maps.py 전체를 돌릴 것.

    python3 tools/maps/remake.py forest_maps [장…]"""
import importlib
import json
import os
import sys

import build_maps as b
import field_index

LANDS = ('forest_maps', 'chain_maps', 'heama_maps', 'glim_maps', 'cog_maps')      # 틀(trail_land)로 짓는 지역 파일


def path(i):
    return os.path.join(b.OUT, i + '.json')


def save(m):
    json.dump(m, open(path(m['id']), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)


def land(module):
    L = importlib.import_module(module).LAND
    for m in L.build(module, tuple(a for a in sys.argv[1:] if a in L.ids)):
        b.fit_rocks(m)
        save(m)
    lands = [importlib.import_module(k).LAND for k in LANDS]
    if module == 'forest_maps':
        import spring_maps
        save(spring_maps.build(b))
    ids = [f'ash_{k:02d}' for k in range(1, 12)] + [i for q in lands for i in q.ids] + ['spring_01']
    maps = [json.load(open(path(i), encoding='utf-8')) for i in ids if os.path.exists(path(i))]
    field_index.join(maps)
    for m in maps:
        if m['id'] == 'spring_01':
            save(m)
    field_index.write(maps, os.path.join(b.OUT, '..', 'field.json'))
    R = importlib.import_module('ash_rest')
    for q in lands:
        R.LEVELS.update({m['id']: {z['id']: q.zones[z['id']][8] for z in m['zones']} for m in maps if m['id'] in q.ids})
    R.write_levels(os.path.join(b.OUT, '..', 'world.json'))


if __name__ == '__main__':
    land(sys.argv[1])
