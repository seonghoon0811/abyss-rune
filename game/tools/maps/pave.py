"""사람이 지은 던전의 방바닥(12-24): 던전 바닥은 지도 전체가 한 질감이라 대성당 본당도 부엌도 같은 돌바닥으로 보였다.
방마다 쓰임에 맞는 바닥(hall_floor.gdshader의 무늬)을 지도 칸 floors로 깐다 — HallView._floor_disc가 그린다.

PLAN: 지도 → 구역 → (무늬, 재가 덮은 정도). 여기 없는 구역은 까닭이 있어 비운 곳이다:
흙밭·버섯밭·무너진 굴(다듬은 바닥이 없던 곳), 물이나 얼음이 바닥인 곳.
  slab 큰 판석(길·일하는 방) · ring 고리 판석(가운데가 있는 방) · altar 검은 고리 판석(왕·제의)
  ancient 이음매 없는 고대 바닥 · plank 널(자는 방·글 쓰는 방) · brick 재벽돌(부엌·골목·백성의 자리)
혼자 돌리면 만들어 둔 지도 파일에 바닥만 다시 적는다: python3 pave.py [지도 id…]"""
import json
import os
import sys

PLAN = {
    'cathedral_01': {'m1': ('ring', .3), 'm2': ('altar', .22), 'm3': ('slab', .35), 'm4': ('slab', .25), 'm5': ('ring', .4), 'm6': ('brick', .4), 'm7': ('ancient', .3), 'm8': ('altar', .3), 'm9': ('slab', .6)},
    'cathedral_02': {'t1': ('ring', .35), 't2': ('slab', .4), 't3': ('slab', .5), 't4': ('slab', .55), 't5': ('altar', .3)},
    'cathedral_03': {'c1': ('slab', .5), 'c2': ('slab', .4), 'c3': ('altar', .3), 'c4': ('brick', .4), 'c5': ('ring', .3), 'c6': ('slab', .6)},
    'cathedral_04': {'p1': ('slab', .5), 'p2': ('ancient', .45), 'p3': ('ancient', .25), 'p4': ('ancient', .35)},
    'fort_01': {'f1': ('slab', .35), 'f2': ('slab', .5), 'f4': ('plank', .3), 'f5': ('brick', .35), 'f6': ('slab', .3), 'f7': ('brick', .5), 'f8': ('slab', .4), 'f9': ('slab', .55), 'f11': ('slab', .5), 'f12': ('plank', .35), 'f13': ('ring', .35)},
    'aqueduct_01': {'w1': ('slab', .3), 'w3': ('ring', .25), 'w4': ('slab', .35), 'w6': ('ancient', .4), 'w9': ('brick', .4)},
    'shrine_01': {'s1': ('slab', .45), 's2': ('ring', .35), 's3': ('slab', .5), 's4': ('altar', .3), 's5': ('plank', .4)},
    'shrine_02': {'h1': ('slab', .5), 'h7': ('altar', .4), 'h8': ('brick', .5), 'h9': ('plank', .3), 'h10': ('slab', .4), 'h12': ('ring', .4), 'h13': ('altar', .2)},
    'foundry_01': {'y1': ('slab', .5), 'y2': ('ancient', .45), 'y3': ('ancient', .4), 'y4': ('slab', .4), 'y5': ('plank', .5), 'y7': ('brick', .55), 'y8': ('ancient', .45), 'y10': ('ancient', .4), 'y11': ('slab', .5), 'y12': ('ancient', .5), 'y13': ('ancient', .25)},
    'cistern_01': {'c2': ('ring', .3), 'c4': ('slab', .35), 'c7': ('plank', .35), 'c8': ('ancient', .3), 'c11': ('slab', .4)},
    'tomb_01': {'t1': ('slab', .4), 't2': ('brick', .4), 't4': ('altar', .35), 't5': ('slab', .45), 't6': ('plank', .35), 't7': ('altar', .2), 't8': ('brick', .35), 't9': ('altar', .25), 't11': ('ring', .4), 't12': ('slab', .55), 't13': ('altar', .15)},
    'rift_03': {'e1': ('brick', .35), 'e2': ('brick', .45), 'e3': ('brick', .3), 'e4': ('ring', .35), 'e5': ('plank', .3)},
    'rift_03_f2': {'e6': ('brick', .4), 'e7': ('slab', .35), 'e8': ('ring', .55), 'e9': ('plank', .35), 'e10': ('brick', .4), 'e11': ('plank', .5)},
    'rift_03_f3': {'e13': ('slab', .35), 'e14': ('brick', .5), 'e15': ('slab', .5), 'e15b': ('slab', .5), 'e16': ('ring', .45)},
    'rift_01_f4': {'w2': ('slab', .6), 'w4': ('plank', .45), 'w6': ('brick', .4), 'w7': ('slab', .55)},
    'rift_03_f4': {'e17': ('slab', .4), 'e18': ('ring', .35), 'e19': ('brick', .4), 'e20': ('plank', .4), 'e21': ('slab', .35), 'e22': ('plank', .3), 'e23': ('brick', .5)},
    'seal_01': {'v1': ('slab', .6), 'v2': ('ancient', .2)},
}
LIFT, STEP = 0.03, 0.004   # 맞닿은 방끼리 같은 높이면 겹친 데가 깜빡인다 → 네 켜로 나눈다


def put(m):
    plan = PLAN.get(m['id'])
    if not plan:
        return
    by = {a.get('id'): a for a in m['areas']}
    zones = {z['id'] for z in m['zones']}
    if set(plan) - zones:
        raise RuntimeError(f"{m['id']}: 없는 구역 {sorted(set(plan) - zones)}")
    out = []
    for z in m['zones']:
        if z['id'] not in plan:
            continue
        style, ash = plan[z['id']]
        for name in z['areas']:
            a = by[name]
            if a['shape'] == 'path':
                continue
            f = dict(style=style, ash=ash, y=round(LIFT + STEP * (len(out) % 4), 3))
            if a['shape'] == 'circle':
                c = a.get('at') or a.get('c')
                f.update(at=[c[0], c[1]], r=a['r'])
            else:
                n = len(a['pts'])
                f.update(at=[round(sum(p[0] for p in a['pts']) / n, 2), round(sum(p[1] for p in a['pts']) / n, 2)], pts=a['pts'])
            out.append(f)
    m['floors'] = out


if __name__ == '__main__':
    maps = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps')
    for i in sys.argv[1:] or PLAN:
        p = os.path.join(maps, i + '.json')
        with open(p, encoding='utf-8') as f:
            d = json.load(f)
        put(d)
        with open(p, 'w', encoding='utf-8') as f:
            json.dump(d, f, ensure_ascii=False, indent=1)
        print(i, len(d['floors']))
