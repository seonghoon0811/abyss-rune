"""되풀이가 가장 많던 여덟 가지(돌무더기·울타리·그루터기, 길 턱돌·통나무·마른 나무·큰 바위·흙더미)를 땅이 겪은 일에 맞는 것으로 바꾼다(12-24, 모델은 tools/assets/debris_kit.py·wild_kit.py).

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

# 다음으로 많던 다섯(모델은 tools/assets/wild_kit.py). 갈래 = (길 턱돌, 통나무, 마른 나무, 큰 바위, 흙더미)
A, B_, C = 'dead_tree_a', 'dead_tree_b', 'dead_tree_c'
CURB = {'used': ('cb_rut', 'cb_rut', 'curb_stones'), 'robbed': ('cb_dug', 'cb_rut', 'cb_dug', 'curb_stones'), 'sunk': ('cb_sunk', 'cb_sunk', 'cb_dug', 'curb_stones'), 'rune': ('cb_alloy', 'curb_stones', 'cb_alloy', 'cb_dug')}
LOG = {'wood': ('lg_hollow', 'lg_split', 'fallen_log', 'lg_hollow'), 'cut': ('lg_sawn', 'lg_split', 'fallen_log', 'lg_sawn'), 'water': ('lg_drift', 'lg_hollow', 'lg_drift', 'fallen_log')}
TREE = {'field': (A, 'tr_pollard', B_, 'tr_bolt', C, 'tr_pollard', A), 'wind': ('tr_wind', 'tr_wind', A, 'tr_bolt', 'tr_wind'), 'burnt': ('tr_char', 'tr_char', 'tr_char', 'tr_bolt', B_),
        'water': ('tr_pollard', A, 'tr_pollard', 'tr_bolt', C), 'waste': (A, 'tr_bolt', B_, 'tr_char', C, 'tr_wind')}
ROCK = {'frost': ('bo_split', 'boulder_big', 'bo_scale'), 'river': ('bo_worn', 'bo_worn', 'boulder_big', 'bo_split'), 'cliff': ('bo_scale', 'bo_split', 'bo_scale', 'boulder_big')}
HEAP = {'dig': ('ht_pit', 'ht_pit', 'dirt_heap'), 'ash': ('ht_ash', 'ht_ash', 'dirt_heap'), 'beast': ('ht_den', 'ht_pit', 'ht_den', 'dirt_heap'), 'mix': ('dirt_heap', 'ht_pit', 'ht_den')}
WIND = -28.0                                # 들판 바람이 미는 쪽(도). 바람에 누운 나무는 어디서나 같은 쪽을 본다
WILD = {
    'ash_01': (('used', 'cut', 'field', 'frost', 'mix'), {'w_burn': ('used', 'cut', 'burnt', 'frost', 'ash'), 'w_hunt': ('used', 'wood', 'waste', 'frost', 'beast'), 'w_bridge': ('rune', 'water', 'water', 'river', 'mix'), 'w_beacon': ('rune', 'cut', 'wind', 'cliff', 'ash')}),
    'ash_02': (('used', 'cut', 'field', 'frost', 'mix'), {'m_gate': ('robbed', 'cut', 'field', 'frost', 'ash'), 'm_wall': ('robbed', 'cut', 'burnt', 'frost', 'dig'), 'm_reed': ('sunk', 'water', 'water', 'river', 'mix'), 'm_hill': ('rune', 'wood', 'wind', 'cliff', 'dig'), 'm_cross': ('rune', 'cut', 'field', 'frost', 'mix')}),
    'ash_03': (('used', 'wood', 'waste', 'frost', 'beast'), {'n_ford': ('sunk', 'water', 'water', 'river', 'mix'), 'n_wind': ('used', 'wood', 'wind', 'cliff', 'beast'), 'n_field': ('used', 'cut', 'field', 'frost', 'mix')}),
    'ash_04': (('robbed', 'cut', 'burnt', 'frost', 'dig'), {'c_keep': ('rune', 'cut', 'waste', 'cliff', 'dig'), 'c_town': ('robbed', 'cut', 'field', 'frost', 'ash')}),
    'ash_05': (('robbed', 'cut', 'field', 'frost', 'mix'), {'b_braz': ('rune', 'cut', 'burnt', 'cliff', 'ash'), 'b_crypt': ('robbed', 'wood', 'waste', 'frost', 'dig'), 'b_out': ('used', 'wood', 'wind', 'cliff', 'beast')}),
    'ash_06': (('used', 'wood', 'waste', 'cliff', 'beast'), {'e_abbey': ('rune', 'wood', 'field', 'frost', 'dig'), 'e_crow': ('used', 'wood', 'wind', 'cliff', 'beast'), 'e_dig': ('rune', 'cut', 'waste', 'cliff', 'dig')}),
    'ash_07': (('used', 'wood', 'waste', 'cliff', 'mix'), {'s_burn': ('used', 'cut', 'burnt', 'frost', 'ash'), 's_stock': ('robbed', 'cut', 'waste', 'frost', 'ash'), 's_cliff': ('used', 'wood', 'wind', 'cliff', 'beast'), 's_ore': ('rune', 'cut', 'waste', 'cliff', 'dig'), 's_fort': ('rune', 'cut', 'burnt', 'frost', 'ash')}),
    'ash_08': (('sunk', 'water', 'water', 'river', 'mix'), {'l_barn': ('used', 'cut', 'burnt', 'frost', 'ash')}),
    'ash_09': (('used', 'wood', 'wind', 'frost', 'beast'), {'g_river': ('sunk', 'water', 'water', 'river', 'mix'), 'g_field': ('used', 'cut', 'field', 'frost', 'mix'), 'g_quarry': ('robbed', 'cut', 'waste', 'cliff', 'dig')}),
    'ash_10': (('rune', 'cut', 'field', 'frost', 'mix'), {'p_pass': ('rune', 'wood', 'wind', 'cliff', 'mix'), 'p_dark': ('rune', 'wood', 'waste', 'frost', 'dig')}),
}
KINDS = ((('curb_stones',), CURB), (('fallen_log',), LOG), ((A, B_, C), TREE), (('boulder_big',), ROCK), (('dirt_heap',), HEAP))
SIZE = {'dirt_heap': 6.2, 'ht_pit': 3.95, 'ht_ash': 4.4, 'ht_den': 4.1}       # w를 옮길 때의 비(흙더미는 새것이 옹골차다)


def _shape(a):
    if a['shape'] == 'circle':
        return Point(a['c']).buffer(a['r'])
    if a['shape'] == 'rect':
        return box(*a['min'], *a['max'])
    if a['shape'] == 'path':
        return LineString(a['pts']).buffer(a.get('w', 4) / 2)
    return Polygon(a['pts']).buffer(0)


def _wild(p, land, zones):
    """길 턱돌·통나무·마른 나무·큰 바위·흙더미 하나를 그 땅이 겪은 일에 맞는 것으로. 바꾸었으면 1."""
    if any(k in p for k in ('group', 'after', 'until')):
        return 0
    at = Point(p['at'][:2])
    kind = next((own for own, polys in zones if any(q.contains(at) for q in polys)), WILD[land][0])
    i = next(i for i, (olds, _) in enumerate(KINDS) if p['m'] in olds)
    pick = KINDS[i][1][kind[i]]
    k = pick[(int(abs(p['at'][0]) * 17 + abs(p['at'][1]) * 31) // 5) % len(pick)]
    if k == p['m']:
        return 0
    if 'w' in p and k in SIZE:
        p['w'] = round(p['w'] * SIZE[k] / SIZE['dirt_heap'], 2)
    elif 'w' in p and p['m'] in (A, B_, C):
        p['w'] = round(p['w'] * {'tr_wind': 1.6, 'tr_bolt': 1.55, 'tr_char': .8, 'tr_pollard': .68}.get(k, 1), 2)
    if k == 'tr_wind':
        p['yaw'] = round(WIND + (p['yaw'] % 24) - 12, 1)
    p['m'] = k
    return 1


def vary(m):
    if m['id'] not in LAND:
        return
    base, own = LAND[m['id']]
    areas = {a['id']: a for a in m['areas']}
    zones = [(z['id'], [_shape(areas[i]).buffer(3) for i in z.get('areas', []) if i in areas]) for z in m['zones'] if z['id'] in own]
    wild = [(own, [_shape(areas[i]).buffer(3) for i in z.get('areas', []) if i in areas]) for z in m['zones'] for own in [WILD[m['id']][1].get(z['id'])] if own]
    n = 0
    for p in m['props']:
        if any(p['m'] in olds for olds, _ in KINDS):
            n += _wild(p, m['id'], wild)
            continue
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
    print(f'  흔한 물건 {m["id"]}: {n}개를 땅에 맞춰 바꿈')
