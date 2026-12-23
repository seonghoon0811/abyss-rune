"""되풀이가 가장 많던 돌무더기·울타리·그루터기를 땅이 겪은 일에 맞는 것으로 바꾼다(12-24, 모델은 tools/assets/debris_kit.py).

자리와 크기는 그대로 두고 모델만 바꾸므로 길은 거의 달라지지 않는다. 옛 모델도 넷에 하나쯤 남는다."""
from shapely.geometry import LineString, Point, Polygon, box

OLD = 'rubble_a'
KIND = {                                    # 무엇이 무너졌나 → 고를 모델(많이 나올수록 여러 번)
    'town': ('rb_brick', 'rb_brick', 'rb_slab', OLD), 'keep': ('rb_slab', 'rb_slab', 'rb_brick', OLD), 'wild': ('rb_shale', 'rb_shale', 'rb_shale', OLD),
    'burnt': ('rb_burnt', 'rb_burnt', 'rb_shale', OLD), 'grave': ('rb_grave', 'rb_grave', 'rb_slab', OLD)}
FENCE = {                                   # 울타리: 누가 마지막으로 썼나
    'used': ('fn_mended', 'fn_mended', 'town_fence', 'fn_wattle'), 'left': ('town_fence', 'fn_bare', 'fn_wattle', 'town_fence', 'fn_bare'), 'gone': ('fn_bare', 'fn_bare', 'town_fence'), 'reed': ('fn_wattle', 'fn_wattle', 'fn_bare', 'town_fence')}
STUMP = {'cut': ('sp_axed', 'sp_axed', 'stump'), 'blown': ('sp_uprooted', 'stump', 'sp_axed'), 'mix': ('stump', 'sp_axed', 'sp_uprooted')}

# 장 → (기본, 구역마다 다른 것). 값 = (돌무더기, 울타리, 그루터기)
LAND = {
    'ash_01': (('wild', 'left', 'cut'), {'z13': ('wild', 'used', 'cut'), 'w_ham': ('town', 'used', 'cut'), 'w_burn': ('burnt', 'gone', 'cut'), 'w_war': ('keep', 'gone', 'cut'), 'w_hunt': ('wild', 'left', 'mix')}),
    'ash_02': (('wild', 'left', 'cut'), {'m_light': ('wild', 'used', 'cut'), 'z11': ('town', 'used', 'cut'), 'm_wall': ('keep', 'gone', 'cut'), 'm_hill': ('grave', 'gone', 'mix'), 'm_gate': ('keep', 'gone', 'cut'), 'm_reed': ('wild', 'reed', 'mix'), 'm_farm': ('town', 'gone', 'cut')}),
    'ash_03': (('wild', 'left', 'mix'), {'n_wind': ('wild', 'gone', 'blown'), 'n_field': ('wild', 'left', 'cut')}),
    'ash_04': (('keep', 'gone', 'cut'), {'c_town': ('town', 'gone', 'cut'), 'c_barr': ('town', 'gone', 'cut')}),
    'ash_05': (('town', 'gone', 'cut'), {'b_crypt': ('grave', 'gone', 'cut'), 'b_braz': ('keep', 'gone', 'cut'), 'b_out': ('wild', 'gone', 'mix')}),
    'ash_06': (('wild', 'gone', 'mix'), {'e_abbey': ('grave', 'gone', 'cut'), 'e_dig': ('keep', 'gone', 'cut')}),
    'ash_07': (('wild', 'gone', 'blown'), {'s_burn': ('burnt', 'gone', 'cut'), 's_fort': ('keep', 'gone', 'cut'), 's_stock': ('wild', 'gone', 'cut')}),
    'ash_08': (('wild', 'reed', 'blown'), {'l_barn': ('burnt', 'gone', 'cut'), 'l_lake': ('town', 'reed', 'blown')}),
    'ash_09': (('wild', 'left', 'mix'), {'g_river': ('wild', 'reed', 'mix'), 'g_tower': ('keep', 'gone', 'mix')}),
    'ash_10': (('wild', 'left', 'cut'), {}),
}


def _shape(a):
    if a['shape'] == 'circle':
        return Point(a['c']).buffer(a['r'])
    if a['shape'] == 'rect':
        return box(*a['min'], *a['max'])
    if a['shape'] == 'path':
        return LineString(a['pts']).buffer(a.get('w', 4) / 2)
    return Polygon(a['pts']).buffer(0)


def vary(m):
    if m['id'] not in LAND:
        return
    base, own = LAND[m['id']]
    areas = {a['id']: a for a in m['areas']}
    zones = [(z['id'], [_shape(areas[i]).buffer(3) for i in z.get('areas', []) if i in areas]) for z in m['zones'] if z['id'] in own]
    n = 0
    for p in m['props']:
        if p['m'] not in (OLD, 'town_fence', 'stump') or any(k in p for k in ('group', 'after', 'until')):
            continue
        at = Point(p['at'][:2])
        rub, fen, stu = next((own[i] for i, polys in zones if any(q.contains(at) for q in polys)), base)
        pick = KIND[rub] if p['m'] == OLD else FENCE[fen] if p['m'] == 'town_fence' else STUMP[stu]
        k = pick[(int(abs(p['at'][0]) * 13 + abs(p['at'][1]) * 29) // 3) % len(pick)]
        if k != p['m']:
            if p['m'] == 'stump' and 'w' in p:                         # 옛 그루터기 1.6m에 맞춘 너비를 새것의 비로 옮긴다
                p['w'] = round(p['w'] * (1.98 if k == 'sp_axed' else 2.67) / 1.59, 2)
            p['m'] = k
            n += 1
    print(f'  무너진 것·울타리·그루터기 {m["id"]}: {n}개를 땅에 맞춰 바꿈')
