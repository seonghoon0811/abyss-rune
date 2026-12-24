"""이름만 있고 비어 있던 구역에 그 이름을 말해 주는 것을 채운다(지하 들판·수도원 바깥·외성 보루 바깥).

지도를 다 지은 뒤 마지막에 부른다. 구역마다 정해 둔 묶음(무덤 한 줄, 밭 한 뙈기, 쌓인 고철 …)을, 가장 가까운 것이 far m보다 먼 빈자리부터 놓는다.
묶음을 놓고도 사람이 지나갈 틈(GAP)으로 모든 땅이 이어져 있을 때만 놓고(벽에는 붙여도 된다), 입구·쉼터·이름 있는 적 둘레는 비워 둔다.
자리는 정해진 순서로 고르므로 언제 다시 지어도 같다."""
import math
import random

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

GAP = 2.4                                       # 어디든 이만큼(m)은 지나갈 수 있어야 한다
KEEP = {'exit': 9.0, 'rest': 7.0, 'lamp': 5.0, 'gate': 6.0, 'horde': 6.0, 'reward': 6.0, 'npc': 4.0}    # 표식마다 비워 두는 거리


# ---------------------------------------------------------------- 묶음: (모델, 화면 오른쪽 m, 화면 아래 m, 돌림, 너비 또는 None)
def _rows(model, nx, ny, dx, dy, deg=0, w=None, mark=None):
    out = []
    for j in range(ny):
        for i in range(nx):
            x, y = (i - (nx - 1) / 2) * dx, (j - (ny - 1) / 2) * dy
            out.append((model, x, y, deg, w))
            if mark:
                out.append((mark, x, y - 0.95, 0, None))
    return out


GRAVES = [_rows('grave_mound', 2, 2, 2.3, 3.0, 90, None, 'grave_marker'), _rows('grave_mound', 3, 1, 2.3, 3.0, 90, None, 'grave_marker'), _rows('grave_mound', 4, 2, 2.3, 3.0, 90, None, 'grave_marker'), _rows('grave_mound', 3, 3, 2.3, 3.0, 90, None, 'grave_marker'),
          _rows('grave_mound', 3, 1, 2.3, 3.0, 90, None, 'nm_gravestone') + [('crypt_candles', 0, 1.9, 0, None)]]
PLOT = [_rows('garden_rows', 1, 2, 4.3, 2.7) + [('ld_scare', 2.9, 0, 0, None)], _rows('garden_rows', 2, 3, 4.3, 2.7) + [('ld_scare', 0, -4.6, 0, None)], _rows('garden_rows', 2, 2, 4.3, 2.7) + [('hay_rot', 5.4, 0, 20, None)],
        _rows('field_dead', 1, 1, 1, 1) + [('ld_sheaves', 4.2, 1.2, 30, None), ('town_fence', 0, 3.6, 0, None)]]
RECIPES = {
    # -------------------------------- 꺼진 들판 밑
    'fell': [[('dirt_heap', 0, 0, 20, 7.0), ('ruin_beam', 3.4, 1.6, 40, None), ('hay_rot', -3.6, 1.8, 0, None), ('town_fence_b', 1.0, 3.6, 24, None)],
             [('dirt_heap', 0, 0, 200, 6.0), ('cart_wreck', 3.6, 1.0, 60, None), ('dead_tree_a', -3.0, -0.8, 0, 3.4)],
             [('sunken_house', 0, 0, 20, None), ('rubble_a', 4.8, 2.0, 0, None), ('sacks', -4.4, 2.4, 0, None)],
             [('fallen_log', 0, 0, 30, None), ('dirt_heap', -2.4, -1.8, 90, 4.4), ('grass_tuft', 2.4, 1.2, 0, None), ('grass_tuft', -1.2, 2.2, 0, None)]],
    'deadcrop': PLOT,
    'shroom': [[('big_shroom_b', 0, 0, 40, 3.6), ('glow_shrooms', 1.6, 1.4, 0, None)], [('big_shroom_a', -2.6, -1.0, 0, 5.2), ('big_shroom_b', 2.2, 0.6, 60, 4.2), ('glow_shrooms', 0.0, 2.4, 0, None), ('glow_shrooms', -4.0, 1.6, 90, None)],
               [('big_shroom_b', 0, 0, 0, 5.0), ('glow_shrooms', 2.4, 1.6, 30, None), ('glow_shrooms', -2.2, 1.8, 120, None)],
               [('big_shroom_a', 0, 0, 120, 6.0), ('big_shroom_b', -3.8, 1.8, 0, 3.0), ('glow_shrooms', 3.0, 1.4, 0, None)]],
    'root': [[('hang_roots', 0, 0, 0, 5.0), ('hang_roots', 3.2, 1.0, 70, 4.0), ('glow_shrooms', -2.4, 2.0, 0, None)],
             [('dead_tree_b', 0, 0, 0, 4.0), ('hang_roots', -2.6, 0.8, 40, 4.2), ('fallen_log', 2.8, 1.8, 20, None)]],
    'market': [[('merchant_tent', 0, 0, 0, None), ('st_wares', 3.8, 0.8, 0, None), ('crate', -3.0, 1.0, 20, None), ('sacks', 1.0, 2.6, 0, None)],
               [('merchant_wagon', 0, 0, 70, None), ('barrel', 2.8, 1.0, 0, None), ('crate', 3.4, -0.4, 30, None), ('st_wares', -3.0, 1.8, 20, None)],
               [('merchant_tent', -2.6, 0, 10, None), ('merchant_tent', 2.6, 0.2, 350, None), ('rubble_a', 0, 2.6, 0, None)],
               [('ruin_wall_low', 0, 0, 0, None), ('ruin_beam', 2.4, 1.6, 40, None), ('st_wares', -2.6, 1.8, 0, None)]],
    'canal': [[('great_conduit', 0, 0, 0, None), ('conduit_frag', 5.4, 2.2, 40, None)], [('cave_pool', 0, 0, 0, None), ('conduit_frag', -3.0, 1.8, 70, None)],
              [('anc_conduit', 0, 0, 0, None), ('rubble_b', 3.0, 1.2, 0, None)]],
    'ancient': [[('broken_column', 0, 0, 0, None), ('column_stub', 3.0, 0.4, 0, None), ('rubble_b', 1.2, 2.0, 0, None)], [('gk_slab', 0, 0, 20, None), ('conduit_frag', 3.0, 1.4, 60, None)],
                [('column_stub', -2.8, 0, 0, None), ('broken_column', 0, 0, 40, None), ('column_stub', 2.8, 0, 0, None)]],
    'miner': [[('mine_cart', 0, 0, 80, None), ('ore_pile', 2.4, 0.6, 0, None), ('ore_pile', -2.2, 0.8, 60, None)], [('camp_tent', 0, 0, 0, None), ('fire_pit', 0.6, 3.2, 0, 1.6), ('crate', -2.8, 1.0, 20, None)],
              [('mine_support', 0, 0, 0, None), ('ore_pile', 2.8, 1.2, 0, None), ('sacks', -2.4, 1.0, 0, None)]],
    'spring': [[('cave_pool', 0, 0, 0, None), ('glow_shrooms', 3.0, 1.2, 0, None), ('rock_moss_set', -3.0, 0.4, 0, None)], [('glow_shrooms', 0, 0, 0, None), ('rock_moss_set', 2.2, 0.6, 40, None)]],
    # -------------------------------- 수도원 바깥
    'graves': GRAVES,
    'lamphill': [[('ab_lamppost', 0, 0, 0, None), ('ash_kneel', 0.4, 1.6, 180, None)], _rows('ab_lamppost', 3, 1, 3.4, 1) + [('ash_kneel', 0, 1.8, 180, None)], [('ab_lampshelf', 0, 0, 0, None), ('ab_lamppost', 2.8, 0.4, 0, None), ('ash_huddle', -2.4, 1.0, 160, None)],
                 [('ab_sunring', 0, 0, 0, None), ('ab_lamppost', -3.0, 0.6, 0, None), ('ab_lamppost', 3.0, 0.6, 0, None)]],
    'stairs': [[('ab_slab', 0, 0, 0, None), ('ab_slab', 1.2, 2.2, 12, None), ('ash_crawl', -2.8, 1.4, 60, None)], [('ab_lamppost', 0, 0, 0, None), ('traveler_pack', 1.6, 0.8, 30, None), ('ash_kneel', -1.6, 0.8, 200, None)]],
    'terrace': [_rows('garden_rows', 1, 2, 4.3, 2.8), _rows('garden_rows', 3, 2, 4.3, 2.8), _rows('garden_rows', 2, 2, 4.3, 2.8) + [('ld_scare', 0, 3.6, 0, None)]],
    # -------------------------------- 외성 보루 바깥
    'court': [[('lv_cases', 0, 0, 0, None), ('lv_shields', 3.8, 0, 0, None), ('lv_spears', -3.0, 0.4, 0, None)], [('fire_pit', 0, 0, 0, 1.6), ('log_bench', -1.8, 0.8, 50, None), ('log_bench', 1.8, 0.8, 310, None), ('lv_standard', 0, -2.4, 0, None)],
              [('lv_shields', -2.0, 0, 0, None), ('lv_shields', 2.0, 0, 0, None), ('lv_cases', 0, 2.8, 0, None)]],   # 외성 보루 아래 마당 = 여섯째 징발군의 본영(12-23)
    'scrap': [[('bw_cover_a', -1.8, -0.6, 10, None), ('bw_cover_a', 1.6, 0.0, 340, None), ('bw_cover_c', 0.2, 1.8, 60, None), ('conduit_frag', 3.8, 1.4, 20, None)],
              [('merchant_wagon', 0, 0, 40, None), ('bw_cover_c', 3.4, 0.8, 20, None), ('bw_cover_b', -3.2, 1.0, 0, None)], [('scaffold', 0, 0, 0, None), ('bw_cover_a', 3.4, 1.0, 40, None), ('conduit_frag', -3.0, 1.4, 70, None), ('ore_pile', 0.6, 2.8, 0, None)]],
    'shields': [[('bw_shield', -2.0, 0, 20, 1.5), ('bw_shield', 0, -0.6, 340, 1.8), ('bw_shield', 2.0, 0.2, 10, 1.4), ('bw_shield', 0.6, 1.8, 30, 1.2), ('dirt_heap', 0, 0.6, 0, 3.6)],
                [('bw_shield', -3.0, 0, 0, 1.5), ('bw_shield', -1.0, 0, 6, 1.6), ('bw_shield', 1.0, 0, 354, 1.5), ('bw_shield', 3.0, 0, 3, 1.6)], [('bw_shield', 0, 0, 30, 1.9), ('bw_shield', 1.8, 1.2, 60, 1.3), ('rubble_a', -2.0, 0.8, 0, None)]],
    'torn': [[('scaffold', 0, 0, 0, None), ('ab_rib', 3.6, 0.8, 30, None), ('rubble_a', -2.6, 1.2, 0, None)], [('bw_cover_c', 0, 0, 20, None), ('rubble_a', 2.4, 1.0, 0, None), ('mine_cart', -3.0, 0.6, 70, None)]],
    # -------------------------------- 넓힌 던전(12-23): 벽가 무더기 사이의 빈 가운데에 그 방에서 하던 일의 흔적
    'dig': [[('ore_pile', 0, 0, 0, None), ('mine_cart', 2.6, 0.8, 70, None), ('rubble_a', -2.2, 1.2, 0, None)], [('mine_support', 0, 0, 0, 5.0), ('ruin_beam', 2.6, 1.4, 30, None), ('rubble_b', -2.4, 1.0, 0, None)],
            [('dirt_heap', 0, 0, 40, 4.4), ('ore_pile', 2.8, 1.0, 0, None), ('lantern', -2.4, 1.2, 0, None)], [('crate', -0.8, 0, 10, None), ('barrel', 0.6, 0.4, 0, None), ('sacks', 1.8, -0.4, 0, None)],
            [('ore_vein', 0, 0, 0, None), ('crystal_cluster_b', 1.6, 1.0, 40, None), ('ore_pile', -2.2, 0.6, 0, None)]],
    'props': [[('mine_support', 0, 0, 0, 6.0)], [('mine_support', 0, 0, 90, 6.0), ('rubble_a', 2.4, 1.4, 0, None)], [('ore_pile', 0, 0, 0, None), ('ruin_beam', 2.2, 0.8, 50, None)]],
    'works': [[('conduit_frag', 0, 0, 20, None), ('rubble_b', 2.6, 1.0, 0, None), ('column_stub', -2.8, 0.2, 0, None)], [('st_sorter', 0, 0, 0, None), ('ore_pile', 2.6, 0.6, 0, None), ('crate', -2.2, 0.4, 10, None)],
              [('great_conduit', 0, 0, 0, None), ('conduit_frag', 4.8, 1.8, 50, None)], [('gk_slab', 0, 0, 0, None), ('conduit_frag', 2.8, 1.2, 70, None)], [('column_stub', -2.2, 0, 0, None), ('column_stub', 2.2, 0, 0, None), ('rubble_a', 0, 1.6, 0, None)]],
    'torngap': [[('twist_spike', 0, 0, 0, None), ('twist_spike_b', 1.8, 0.8, 40, None), ('rubble_b', -2.0, 1.0, 0, None)], [('broken_column', 0, 0, 20, None), ('column_stub', 2.8, 0.4, 0, None), ('conduit_frag', -2.6, 1.2, 60, None)],
                [('twist_spike_b', 0, 0, 80, None), ('hang_roots', 2.4, 0.6, 30, None), ('glow_shrooms', -1.8, 1.2, 0, None)], [('gk_slab', 0, 0, 30, None), ('twist_spike', 2.8, 1.0, 10, None)]],
    'glass': [[('crystal_cluster_a', 0, 0, 0, None), ('crystal_cluster_b', 1.8, 0.8, 50, None), ('rubble_b', -2.2, 0.8, 0, None)], [('crystal_cluster_b', 0, 0, 0, None), ('crystal_cluster_a', -2.0, 0.6, 110, None), ('dirt_heap', 2.4, 0.4, 0, 3.4)],
              [('crystal_cluster_a', 0, 0, 60, None), ('broken_column', 2.8, 0.8, 0, None)]],
    'crypt': [[('column_stub', 0, 0, 0, None), ('rubble_a', 1.8, 1.0, 0, None)], [('broken_column', 0, 0, 30, None), ('crypt_candles', 1.6, 1.4, 0, None)], [('ash_kneel', 0, 0, 0, None), ('crypt_candles', 1.0, 0.8, 0, None)], [('rubble_b', 0, 0, 0, None), ('dirt_heap', 1.6, 0.6, 0, 3.0)]],
}

# 큰 돌(12-23, 그림 R03): 통돌 기둥과 룬 문. 옛 사람들이 살던 자리(지하 석축·묘소)에만 선다. 광산·공방·균열에는 제 물건이 따로 있다
RECIPES['monolith'] = [[('mono_a', 0, 0, 0, None), ('mono_hearth', 1.9, 1.9, 12, None)], [('mono_b', 0, 0, 30, None), ('rubble_b', -2.4, 1.6, 0, None)], [('mono_a', -2.9, 0, 10, None), ('mono_b', 2.9, .3, 200, None), ('mono_hearth', 0, 1.0, 0, None)],
                       [('mono_fallen', 0, 0, 14, None)], [('mono_b', -2.2, 0, 120, None), ('mono_c', 2.2, .6, 40, None)]]
RECIPES['runegate'] = [[('mono_gate', 0, 0, 0, None), ('mono_step', 0, 1.5, 0, None), ('mono_hearth', -4.9, 1.4, 20, None), ('mono_hearth', 4.9, 1.2, 340, None)]]
WIDE = {'mono_gate': 3.7, 'mono_step': 2.6, 'mono_fallen': 3.0, 'mono_c': 2.4, 'mono_a': 1.6, 'mono_b': 1.6}      # 놓을 자리를 잴 때의 반지름
BIG = {'under_01': [('u6', 'runegate', 60), ('u6', 'monolith', 16), ('u10', 'monolith', 28), ('u8', 'monolith', 32), ('u1', 'monolith', 30)],
       'dungeon_01': [('c6', 'runegate', 60)] + [(c, 'monolith', 13) for c in ('c2', 'c3', 'c5', 'c6', 'c7')],
       'dungeon_01_f2': [('d10', 'runegate', 60), ('d10', 'monolith', 15), ('d11', 'monolith', 14), ('d12', 'monolith', 13)]}

FLAT = ('graves', 'terrace', 'deadcrop')        # 밟고 지나가는 것(무덤·밭고랑): 길을 막지 않으니 틈을 재지 않고 표식에도 더 가까이 둔다

# 지도 → 구역 → (묶음, 이만큼 넘게 비면 더 놓는다 m)
PLAN = {
    'under_01': {'u1': ('fell', 9), 'u9': ('deadcrop', 9), 'u11': ('shroom', 8), 'u3': ('root', 9), 'u8': ('market', 9), 'u10': ('canal', 11), 'u6': ('ancient', 10), 'u5': ('miner', 10), 'u4': ('spring', 9), 'u2': ('fell', 11), 'u7': ('ancient', 10)},
    'dungeon_01': dict.fromkeys(('c1', 'c2', 'c3', 'c4', 'c7', 'c8'), ('crypt', 8)),
    'dungeon_01_f2': {'d10': ('crypt', 9), 'd12': ('crypt', 8)},
    'dungeon_02': dict(dict.fromkeys(('m1', 'm2', 'm4', 'm5', 'm6', 'm7', 'm8', 'm9', 'm10'), ('dig', 9)), m3=('props', 9)),
    'dungeon_02_f2': dict(dict.fromkeys(('n0', 'n2', 'n3', 'n4', 'n5'), ('dig', 9)), n1=('props', 9)),
    'dungeon_03': dict.fromkeys(('v1', 'v2', 'v3', 'v4', 'v5', 'v6', 'v7', 'v8'), ('works', 10)),
    'dungeon_03_f2': dict.fromkeys(('h0', 'h8', 'h9', 'h10', 'h11', 'h12'), ('works', 10)),
    'rift_01': dict.fromkeys(('r1', 'r2', 'r3', 'r4', 'r5', 'r6', 'r7', 'r8'), ('torngap', 9)),
    'rift_01_f2': dict.fromkeys(('s0', 's9', 's10', 's11', 's12', 's13', 's14', 's15'), ('torngap', 9)),
    'rift_02': dict.fromkeys(('c1', 'c2', 'c3', 'c4', 'c5', 'c6', 'c7', 'c8'), ('glass', 9)),
    'rift_02_f2': dict.fromkeys(('e0', 'e8', 'e9', 'e10', 'e11', 'e12', 'e13', 'e14', 'e15'), ('glass', 9)),
    'monastery_01': {'m3': ('graves', 5), 'm18': ('lamphill', 7), 'm14': ('stairs', 10), 'm16': ('terrace', 9)},
    'bulwark_01': {'b3': ('court', 15), 'b10': ('scrap', 10), 'b11': ('shields', 9), 'b12': ('torn', 11), 'b13': ('terrace', 9)},
}


def shape(s):
    if s['shape'] == 'circle':
        d = Point(s['c']).buffer(s['r'])
        return d.difference(Point(s['c']).buffer(s['r0'])) if s.get('r0') else d
    if s['shape'] == 'path':
        return LineString(s['pts']).buffer(s['w'] / 2)
    return Polygon(s['pts']).buffer(0)


def turn(x, y, deg):
    """화면(오른쪽 x, 아래 y)에서 deg만큼 돌린 뒤 지도 좌표로."""
    a = math.radians(deg)
    x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
    return (x + y) * math.sqrt(.5), (y - x) * math.sqrt(.5)


def _parts(g):
    return sum(1 for one in getattr(g, 'geoms', [g]) if one.area > 1.0)


# 바닥 화로(그림 R03, 디아블로4 「빛으로 길을 넌지시 알린다」): 지도 → (화로 사이 m, 두지 않는 구역). 스스로 빛나는 버섯 숲과 샘에는 두지 않는다
FIRES = {'under_01': (30, ('u11', 'u4')), 'dungeon_01': (24, ()), 'dungeon_01_f2': (24, ('d13',)), 'dungeon_02': (32, ()), 'dungeon_02_f2': (30, ('n4', 'n6')),
         'dungeon_03': (34, ()), 'dungeon_03_f2': (32, ('h13',)), 'rift_01': (36, ()), 'rift_01_f2': (30, ('s16',)), 'rift_02': (34, ()), 'rift_02_f2': (34, ('e16',))}


def light_up(m, prop):
    """벽에서 3m쯤 떨어진 자리에 화로를 띄엄띄엄 둔다. 켜진 등과 이미 있는 불에서 떨어진 곳부터."""
    if m['id'] not in FIRES:
        return
    gap, dark = FIRES[m['id']]
    areas = {a['id']: shape(a) for a in m['areas']}
    zone = {a: z['id'] for z in m['zones'] for a in z['areas']}
    walk = unary_union(list(areas.values())).buffer(.05)
    ok = unary_union([g for a, g in areas.items() if zone.get(a) not in dark]).intersection(walk.buffer(-2.6)).difference(walk.buffer(-5.0))
    busy = [Point(p['at']).buffer(2.6) for p in m['props'] if p['m'] != 'npc'] + [Point(k['at']).buffer(min(KEEP.get(k['type'], 3.0), 6.0)) for k in m['markers']]
    busy += [Point(m['spawn']).buffer(5.0)] + [Point(v[:2]).buffer(2.6) for r in m.get('bells', {}).get('rooms', []) for v in r['coffins']]
    busy += [Point(w['at']).buffer(3.0) for r in m.get('bells', {}).get('rooms', []) for w in r['waves'] if w.get('at')] + [LineString(g).buffer(2.4) for g in m.get('law', {}).get('grooves', [])]
    ok = ok.difference(unary_union(busy))
    lit = [Point(p['at']) for p in m['props'] if p.get('glow') or p['m'] in ('fire_pit', 'rune_lamp', 'crypt_candles')]
    x0, y0, x1, y1 = ok.bounds
    spots = [p for p in (Point(x0 + i * 2.0, y0 + j * 2.0) for i in range(int((x1 - x0) / 2) + 1) for j in range(int((y1 - y0) / 2) + 1)) if ok.contains(p)]
    n = 0
    near = [min((p.distance(o) for o in lit), default=99.0) for p in spots]
    while spots:
        i = max(range(len(spots)), key=lambda j: near[j])
        if near[i] < gap * .62:
            break
        p = spots[i]
        m['props'].append(prop('ember_slab', _at(p), (45 + (n * 37) % 60 - 30) % 360, r=1.0, h=0.5))
        near = [min(d, q.distance(p)) for d, q in zip(near, spots)]
        n += 1
    print('  화로 %s: %d자리' % (m['id'], n))


def _at(p):
    return round(p.x, 2), round(p.y, 2)


def fill(m, prop):
    light_up(m, prop)
    plan = BIG.get(m['id'], []) + [(z, *v) for z, v in PLAN.get(m['id'], {}).items()]      # 큰 돌이 먼저 자리를 잡는다
    if not plan:
        return
    rng = random.Random(m['id'] + '꾸밈')
    areas = {a['id']: shape(a) for a in m['areas']}
    solid = [shape(b) for b in m['blocks']] + [Point(p['at']).buffer(max(p.get('r', 0.0), p.get('w', 1.6) * .42)) for p in m['props']]
    walk = unary_union(list(areas.values())).buffer(.05)
    keep = [Point(k['at']).buffer(KEEP.get(k['type'], 3.0)) for k in m['markers']]
    keep += [Point(k['arrive']).buffer(9.0) for k in m['markers'] if 'arrive' in k and k.get('to') == m['id']] + [Point(m['spawn']).buffer(11.0)]
    keep += [Point(v[:2]).buffer(2.4) for r in m.get('bells', {}).get('rooms', []) for v in r['coffins']] + [Point(w['at']).buffer(3.0) for r in m.get('bells', {}).get('rooms', []) for w in r['waves'] if w.get('at')]
    law = m.get('law', {})
    keep += [Point(o['at']).buffer(4.0) for n in ('stones', 'walls') for o in law.get(n, [])] + [LineString(g).buffer(1.6) for g in law.get('grooves', [])] + [Point(p['at']).buffer(2.2) for p in m['props'] if p['m'] == 'mine_rail']
    keep += [Point(l['at']).buffer(l.get('r', 3.0)) for l in m.get('landmarks', []) if l.get('solid', True)] + [Point(d['at']).buffer(d['w'] + 2.0) for d in m.get('doors', []) if 'at' in d]
    keep += [Point(g['at']).buffer(6.0) for g in m.get('gates', []) if 'at' in g] + [Point(p['at']).buffer(3.0) for p in m['props'] if p['m'] == 'npc']
    solid = unary_union(solid)
    ground = {False: walk.buffer(-.4).difference(solid).difference(unary_union(keep)), True: walk.buffer(-.4).difference(solid).difference(unary_union(keep).buffer(-1.6))}
    lane = walk.difference(solid).buffer(-GAP / 2)                       # 사람 가운데가 다닐 수 있는 땅
    parts = _parts(lane)
    zones = {z['id']: z for z in m['zones']}
    for zid, kind, far in plan:
        if zid not in zones:
            continue
        z = zones[zid]
        big = kind in ('monolith', 'runegate')
        zone = unary_union([areas[a] for a in z['areas']])
        near = [Point(p['at']) for p in m['props'] if (p['m'].startswith('mono_') if big else p['m'] != 'npc') and zone.buffer(2).contains(Point(p['at']))]
        x0, y0, x1, y1 = zone.bounds
        spots = []
        step = 2.4 if m['id'] == 'under_01' else 1.6
        for i in range(int((x1 - x0) / step) + 1):
            for j in range(int((y1 - y0) / step) + 1):
                p = Point(x0 + i * step, y0 + j * step)
                if zone.contains(p):
                    spots.append(p)
        rng.shuffle(spots)
        recipes = RECIPES[kind]
        flat = kind in FLAT
        n = 0
        for p in spots:
            if near and min(p.distance(o) for o in near) < far * .72:
                continue
            r0 = rng.randrange(len(recipes))
            for t in range(len(recipes)):
                rec = recipes[(r0 + t) % len(recipes)]
                deg = 0 if flat else rng.uniform(-24, 24)
                pts = [(mo, *turn(x, y, deg), dg - deg, w) for mo, x, y, dg, w in rec]
                hull = unary_union([Point(p.x + x, p.y + y).buffer(WIDE.get(mo, 1.3) if w is None else max(1.0, w * .42)) for mo, x, y, _, w in pts]).convex_hull
                if not ground[flat].contains(hull):
                    continue
                left = lane.difference(hull.buffer(GAP / 2))
                if not flat and _parts(left) > parts:                                    # 길이 끊기면 놓지 않는다
                    continue
                if not flat:
                    lane = left
                    parts = _parts(left)
                for mo, x, y, dg, w in pts:
                    pr = prop(mo, (p.x + x, p.y + y), (45 + dg) % 360)
                    if w:
                        pr['w'] = round(w, 2)
                    m['props'].append(pr)
                    near.append(Point(pr['at']))
                ground = {k: g.difference(hull.buffer(.8)) for k, g in ground.items()}
                n += 1
                break
            if kind == 'runegate' and n:
                break
        seen = sum(1 for p in spots if min(p.distance(o) for o in near) <= far) / max(1, len(spots)) if near else 0
        print('  꾸밈 %s %s: %d묶음, %dm 안에 무언가 보이는 자리 %d%%' % (m['id'], z['name'], n, far, seen * 100))
