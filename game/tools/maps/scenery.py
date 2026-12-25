"""이름만 있고 비어 있던 구역에 그 이름을 말해 주는 것을 채운다(지하 들판·수도원 바깥·외성 보루 바깥).

지도를 다 지은 뒤 마지막에 부른다. 구역마다 정해 둔 묶음(무덤 한 줄, 밭 한 뙈기, 쌓인 고철 …)을, 가장 가까운 것이 far m보다 먼 빈자리부터 놓는다.
묶음을 놓고도 사람이 지나갈 틈(GAP)으로 모든 땅이 이어져 있을 때만 놓고(벽에는 붙여도 된다), 입구·쉼터·이름 있는 적 둘레는 비워 둔다.
자리는 정해진 순서로 고르므로 언제 다시 지어도 같다."""
import math
import random

from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

import under_village  # noqa: E402

GAP = 2.4                                       # 어디든 이만큼(m)은 지나갈 수 있어야 한다
KEEP = {'exit': 9.0, 'rest': 7.0, 'lamp': 5.0, 'gate': 6.0, 'horde': 6.0, 'reward': 6.0, 'npc': 4.0}    # 표식마다 비워 두는 거리



def berth(k):
    """표식 둘레에 비워 두는 거리. 보스와 이름 있는 적은 싸울 자리가 있어야 한다."""
    if k.get('reward') == 'boss' or any(b[1] == 'named' for b in k.get('mobs', []) if len(b) > 1):
        return 13.0
    return KEEP.get(k['type'], 3.0)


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
    'fell': [[('uv_clod', 0, 0, 20, None), ('grass_tuft', 3.4, 1.6, 0, None)], [('uv_street', 0, 0, 0, None)], [('uv_clod', 0, 0, 160, None), ('dead_tree_a', -3.6, .6, 0, 3.4)],
             [('fallen_log', 0, 0, 30, None), ('stump', 2.6, .8, 0, None)], [('wall_slump', 0, 0, 10, None), ('rubble_a', 2.8, 1.2, 0, None)], [('cart_wreck', 0, 0, 60, None), ('sacks', 2.4, .8, 0, None), ('crate', -2.2, .6, 20, .9)],
             [('uv_house_c', 0, 0, 0, None)], [('curb_stones', 0, 0, 20, None), ('ruin_beam', 1.8, 1.4, 60, None)], [('uv_street', 0, 0, 80, None), ('uv_clod', 5.6, 1.6, 250, None)], [('ash_lying_a', 0, 0, 40, None), ('traveler_pack', 1.6, .6, 0, None)],
             [('dead_tree_b', 0, 0, 0, 4.0), ('grass_tuft', 1.4, 1.0, 0, None), ('grass_tuft', -1.6, .8, 60, None)], [('uv_house_a', 0, 0, 0, None)]],
    'drycrop': [[('garden_rows', 0, 0, 0, None), ('garden_rows', 4.3, 0, 0, None), ('ld_scare', 2.1, -2.2, 0, None)], [('uv_clod', 0, 0, 70, None)], [('st_windbreak', 0, 0, 0, None), ('hay_rot', 2.6, 1.0, 20, None)], [('field_dead', 0, 0, 0, None)],
                [('dead_tree_b', 0, 0, 0, 4.0), ('stump', 2.0, 1.0, 0, None)], [('uv_street', 0, 0, 40, None)], [('ld_wheel', 0, 0, 0, None)], [('fallen_log', 0, 0, 40, None), ('grass_tuft', 1.8, 1.0, 0, None)], [('ld_sheaves', 0, 0, 0, None), ('town_fence', 3.0, .4, 0, None)],
                [('wall_slump', 0, 0, 0, None)], [('garden_rows', 0, 0, 0, None), ('town_fence_b', 0, -2.2, 0, None)]],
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
    # -------------------------------- 무너진 룬 광산(12-24 mine_kit): 구역마다 그때 하던 일로 가른다
    'm_hoist': [[('mk_winch', 0, 0, 0, None), ('crate', 2.6, 1.0, 20, None)], [('mk_board', 0, 0, 0, None)], [('mk_chute', 0, 0, 0, None)], [('mk_crib', 0, 0, 0, None)], [('mine_cart', 0, 0, 30, None), ('sacks', 2.2, .6, 0, None)]],
    'm_face': [[('mk_face', 0, 0, 0, None)], [('mk_chute', 0, 0, 20, None)], [('ore_vein', 0, 0, 0, None), ('crystal_cluster_b', 1.6, 1.0, 40, None)], [('mk_face_b', 0, 0, 340, None)], [('mk_props', 0, 0, 0, None)], [('mk_skip', 0, 0, 0, None)]],
    'm_track': [[('mk_skip', 0, 0, 0, None)], [('mk_crib', 0, 0, 0, None)], [('mk_props', 0, 0, 0, None)], [('mk_skip', 0, 0, 200, None)]],
    'm_dam': [[('mk_dam', 0, 0, 0, None)], [('mk_slabfall', 0, 0, 0, None)], [('mk_dam', 0, 0, 30, None)], [('mk_crib', 0, 0, 0, None)]],
    'm_rest': [[('mk_board', 0, 0, 0, None)], [('mk_plate', 0, 0, 0, None)], [('log_bench', 0, 0, 10, None), ('barrel', 1.8, .4, 0, None)]],
    'm_tally': [[('mk_tally', 0, 0, 0, None)], [('mk_face_b', 0, 0, 0, None)], [('mk_tally', 0, 0, 25, None)], [('mk_slabfall', 0, 0, 40, None)], [('mk_plate', 0, 0, 0, None)]],
    'm_ring': [[('mk_plate', 0, 0, 0, None)], [('mk_face_b', 0, 0, 0, None)], [('mk_crib', 0, 0, 0, None)], [('mk_chute', 0, 0, 0, None)], [('mk_slabfall', 0, 0, 0, None)], [('mk_skip', 0, 0, 60, None)], [('mk_props', 0, 0, 0, None)]],
    'm_seal': [[('mk_slabfall', 0, 0, 0, None)], [('conduit_frag', 0, 0, 30, None), ('rubble_b', 2.4, .8, 0, None)], [('mk_props', 0, 0, 0, None)], [('mk_tally', 0, 0, 0, None)]],
    'm_powder': [[('mk_kegrack', 0, 0, 0, None)], [('mk_kegrack', 0, 0, 0, None), ('crate', 3.0, .6, 20, None)], [('weapon_rack', 0, 0, 0, None)], [('mk_skip', 0, 0, 0, None)]],
    'm_forest': [[('mk_props', 0, 0, 0, None)], [('mk_crib', 0, 0, 0, None)], [('mk_slabfall', 0, 0, 0, None)], [('mine_support', 0, 0, 0, 5.0)], [('mk_crib', 0, 0, 20, None)]],
    'works': [[('wk_rack', 0, 0, 0, None), ('crate', 3.6, 1.2, 20, None)], [('great_conduit', 0, 0, 0, None), ('conduit_frag', 4.8, 1.8, 50, None)], [('wk_line', 0, 0, 0, None), ('ore_pile', 4.2, .8, 0, None)],
              [('mono_fallen', 0, 0, 10, None)], [('column_stub', -2.2, 0, 0, None), ('mono_b', 2.0, 0, 40, None), ('rubble_a', 0, 1.6, 0, None)]],
    'office': [[('wk_counter', 0, 0, 0, None)], [('ab_shelf', 0, 0, 0, None), ('ledger_stone', 2.6, 1.0, 20, None)], [('gk_slab', 0, 0, 0, None), ('rubble_b', 2.6, 1.0, 0, None)], [('st_ringseat', -1.6, 0, 20, None), ('st_ringseat', 1.8, .6, 330, None)]],
    # -------------------------------- 작은 심연(12-23 rift_kit): 구역 이름마다 제 물건
    'torngap': [[('rf_fin_a', 0, 0, 0, None)], [('rf_fin_b', 0, 0, 0, None), ('rubble_b', 2.8, 1.0, 0, None)], [('rf_twist_wall', 0, 0, 0, None)], [('rf_hung', 0, 0, 0, None)], [('rf_throat', 0, 0, 0, None)],
                [('rf_survey', 0, 0, 0, None), ('traveler_pack', 1.6, 1.4, 20, None)], [('broken_column', 0, 0, 20, None), ('conduit_frag', -2.6, 1.2, 60, None)], [('twist_spike', 0, 0, 0, None), ('twist_spike_b', 1.8, 0.8, 40, None)]],
    'whisper': [[('rf_ear', 0, 0, 0, None)], [('rf_throat', 0, 0, 30, None)], [('rf_ear', 0, 0, 40, None), ('ash_kneel', 0.2, 2.9, 180, None)], [('rf_fin_a', 0, 0, 0, None)], [('rf_twist_wall', 0, 0, 14, None)], [('rf_fin_b', 0, 0, 20, None)], [('ash_huddle', 0, 0, 160, None), ('rf_survey', 0, 1.6, 0, None)]],
    'fallen': [[('rf_hung', 0, 0, 0, None)], [('rf_twist_wall', 0, 0, 0, None)], [('gk_slab', 0, 0, 30, None), ('rubble_a', 2.6, 1.0, 0, None)], [('broken_column', 0, 0, 20, None), ('column_stub', 2.8, 0.4, 0, None)], [('rf_fin_b', 0, 0, 0, None)]],
    'wellside': [[('rf_well', 0, 0, 0, None)], [('rf_twist_wall', 0, 0, 0, None)], [('rf_fin_a', 0, 0, 0, None)], [('rf_throat', 0, 0, 0, None)], [('rf_hung', 0, 0, 0, None)]],
    'surveycamp': [[('rf_survey', 0, 0, 0, None), ('crate', 0, 1.6, 20, None)], [('traveler_pack', 0, 0, 0, None), ('lantern', 1.0, 0.4, 0, None), ('sacks', -1.2, 0.3, 0, None)], [('rf_fin_a', 0, 0, 0, None)], [('rf_ear', 0, 0, 0, None)], [('rf_survey', 0, 0, 50, None), ('ledger_stone', -1.4, 1.8, 0, None)]],
    # 가라앉은 마을(rift_01_f4): 창과 문을 틀어막고 버틴 살림 · 결정 균열의 캐던 자리(rift_02_f3·f4)
    'hushed': [[('uv_table', 0, 0, 0, None)], [('sacks', -1.4, 0, 0, None), ('barrel', 0, .2, 0, None), ('crate', 1.3, 0, 20, None)], [('uv_shack', 0, 0, 0, None)], [('ash_kneel', 0, 0, 180, None), ('rubble_b', 2.4, .6, 40, None)], [('town_fence', 0, 0, 0, None), ('town_fence', 2.4, .2, 5, None)], [('dirt_heap', 0, 0, 0, 3.0), ('curb_stones', 2.2, .4, 0, None)], [('cart_wreck', 0, 0, 30, None)], [('log_bench', 0, 0, 12, None), ('lantern', 1.4, .5, 0, None)]],
    'dugglass': [[('rc_columns', 0, 0, 0, None), ('ore_pile', 2.8, .8, 0, None)], [('mk_skip', 0, 0, 20, None)], [('rc_crust', 0, 0, 0, None), ('mk_props', 4.2, .4, 0, None)], [('rc_eaten', 0, 0, 0, None)], [('crate', -.8, 0, 10, None), ('sacks', .7, .3, 0, None), ('rc_blades', 3.0, .4, 0, None)], [('rc_geode', 0, 0, 0, None)]],
    'glass': [[('rc_columns', 0, 0, 0, None)], [('rc_geode', 0, 0, 0, None)], [('rc_bell', 0, 0, 0, None)], [('rc_crust', 0, 0, 0, None), ('rubble_b', 2.6, 0.4, 0, None)], [('rc_blades', 0, 0, 0, None)], [('rc_eaten', 0, 0, 0, None)], [('crystal_cluster_a', 0, 0, 0, None), ('rubble_b', -2.2, 0.8, 0, None)], [('broken_column', 0, 0, 0, None), ('rc_crust', 3.4, 0.8, 0, None)]],
    'edges': [[('rc_blades', 0, 0, 0, None)], [('rc_blades', 0, 0, 40, None), ('rc_crust', 3.4, 1.2, 0, None)], [('rc_crust', 0, 0, 0, None)], [('rc_columns', 0, 0, 0, None)], [('rf_fin_b', 0, 0, 0, None)]],
    'bells': [[('rc_bell', 0, 0, 0, None)], [('rc_bell', 0, 0, 50, None)], [('rc_geode', 0, 0, 0, None)], [('rc_columns', 0, 0, 0, None)], [('rc_crust', 0, 0, 0, None)]],
    'nestside': [[('rc_scale', 0, 0, 0, None)], [('rc_shell', 0, 0, 0, None)], [('rc_geode', 0, 0, 0, None), ('rc_crust', -3.8, 0.6, 0, None)], [('rc_scale', 0, 0, 60, None)], [('rc_eaten', 0, 0, 0, None)], [('rc_shell', 0, 0, 70, None)]],
    'grown': [[('rc_blades', 0, 0, 0, None)], [('rc_eaten', 0, 0, 0, None)], [('rc_columns', 0, 0, 0, None)], [('rc_crust', 0, 0, 0, None)], [('rc_geode', 0, 0, 0, None)]],
    'crypt': [[('column_stub', 0, 0, 0, None), ('rubble_a', 1.8, 1.0, 0, None)], [('broken_column', 0, 0, 30, None), ('crypt_candles', 1.6, 1.4, 0, None)], [('ash_kneel', 0, 0, 0, None), ('crypt_candles', 1.0, 0.8, 0, None)], [('rubble_b', 0, 0, 0, None), ('dirt_heap', 1.6, 0.6, 0, 3.0)]],
}

# 큰 돌(12-23, 그림 R03): 통돌 기둥과 룬 문. 옛 사람들이 살던 자리(지하 석축·묘소)에만 선다. 광산·공방·균열에는 제 물건이 따로 있다
RECIPES['monolith'] = [[('mono_a', 0, 0, 0, None), ('mono_hearth', 1.9, 1.9, 12, None)], [('mono_b', 0, 0, 30, None), ('rubble_b', -2.4, 1.6, 0, None)], [('mono_a', -2.9, 0, 10, None), ('mono_b', 2.9, .3, 200, None), ('mono_hearth', 0, 1.0, 0, None)],
                       [('mono_fallen', 0, 0, 14, None)], [('mono_b', -2.2, 0, 120, None), ('mono_c', 2.2, .6, 40, None)]]
RECIPES['runegate'] = [[('mono_gate', 0, 0, 0, None), ('mono_step', 0, 1.5, 0, None), ('mono_hearth', -4.9, 1.4, 20, None), ('mono_hearth', 4.9, 1.2, 340, None)]]
WIDE = {'mk_crib': 1.5, 'mk_props': 2.4, 'mk_slabfall': 2.5, 'mk_winch': 1.9, 'mk_dam': 2.6, 'mk_face': 2.4, 'mk_face_b': 2.4, 'mk_tally': 2.0, 'mk_board': 1.3, 'mk_chute': 2.5, 'mk_plate': 1.4, 'mk_skip': 1.6, 'mk_kegrack': 1.8,
        'rf_fin_a': 2.3, 'rf_fin_b': 2.1, 'rf_ear': 2.3, 'rf_throat': 2.2, 'rf_hung': 2.8, 'rf_twist_wall': 2.5, 'rf_well': 2.0, 'rf_survey': 2.2, 'rc_blades': 1.7, 'rc_columns': 1.6, 'rc_geode': 1.9, 'rc_bell': 1.8, 'rc_crust': 1.6, 'rc_scale': 2.6, 'rc_eaten': 2.2, 'rc_shell': 2.3,
        'uv_house_a': 6.0, 'uv_house_c': 5.0, 'uv_street': 3.6, 'uv_clod': 2.8, 'ld_wheel': 2.4, 'wk_rack': 2.8, 'wk_line': 3.0, 'wk_counter': 2.8, 'great_conduit': 2.6, 'mono_gate': 3.7, 'mono_step': 2.6, 'mono_fallen': 3.0, 'mono_c': 2.4, 'mono_a': 1.6, 'mono_b': 1.6}      # 놓을 자리를 잴 때의 반지름
BIG = {'under_01': [('u6', 'runegate', 60), ('u6', 'monolith', 16), ('u10', 'monolith', 28), ('u8', 'monolith', 32), ('u1', 'monolith', 30)],
       'dungeon_01': [('c6', 'runegate', 60)] + [(c, 'monolith', 13) for c in ('c2', 'c3', 'c5', 'c6', 'c7')],
       'dungeon_01_f2': [('d10', 'runegate', 60), ('d10', 'monolith', 15), ('d11', 'monolith', 14), ('d12', 'monolith', 13)]}

FLAT = ('graves', 'terrace', 'deadcrop')        # 밟고 지나가는 것(무덤·밭고랑): 길을 막지 않으니 틈을 재지 않고 표식에도 더 가까이 둔다

# 지도 → 구역 → (묶음, 이만큼 넘게 비면 더 놓는다 m)
PLAN = {
    'under_01': {'u1': ('fell', 11), 'u9': ('drycrop', 10), 'u11': ('shroom', 8), 'u3': ('root', 9), 'u8': ('market', 9), 'u10': ('canal', 11), 'u6': ('ancient', 10), 'u5': ('miner', 10), 'u4': ('spring', 9), 'u7': ('ancient', 10)},
    'dungeon_01': dict.fromkeys(('c1', 'c2', 'c3', 'c4', 'c7', 'c8'), ('crypt', 8)),
    'dungeon_01_f2': {'d10': ('crypt', 9), 'd12': ('crypt', 8)},
    'dungeon_02': {'m1': ('m_hoist', 9), 'm2': ('m_face', 9), 'm3': ('m_track', 9), 'm4': ('m_dam', 9), 'm5': ('m_rest', 9), 'm6': ('m_tally', 9), 'm7': ('m_ring', 10), 'm8': ('m_seal', 9), 'm9': ('m_hoist', 9), 'm10': ('m_powder', 9)},
    'dungeon_02_f2': {'n0': ('m_hoist', 9), 'n1': ('m_forest', 9), 'n2': ('m_rest', 9), 'n3': ('m_face', 9), 'n4': ('m_ring', 10), 'n5': ('m_dam', 9)},
    'dungeon_03': dict(dict.fromkeys(('v1', 'v4', 'v6', 'v7', 'v8'), ('works', 12)), v2=('office', 13), v3=('office', 13), v5=('office', 11)),
    'dungeon_03_f2': dict(dict.fromkeys(('h0', 'h8', 'h9', 'h11', 'h12'), ('works', 12)), h10=('office', 12)),
    'rift_01': {'r1': ('torngap', 9), 'r2': ('surveycamp', 9), 'r3': ('whisper', 9), 'r4': ('torngap', 9), 'r5': ('whisper', 9), 'r6': ('fallen', 9), 'r7': ('torngap', 9), 'r8': ('surveycamp', 9)},
    'rift_01_f2': {'s0': ('torngap', 9), 's9': ('whisper', 9), 's10': ('whisper', 9), 's11': ('torngap', 9), 's12': ('wellside', 9), 's13': ('fallen', 9), 's14': ('torngap', 9), 's15': ('surveycamp', 9)},
    'rift_01_f3': {'t1': ('surveycamp', 9), 't2': ('whisper', 9), 't3': ('torngap', 9), 't4': ('whisper', 9), 't5': ('fallen', 9), 't6': ('surveycamp', 9), 't7': ('torngap', 9), 't8': ('fallen', 9)},
    'rift_01_f4': {'w1': ('fallen', 9), 'w2': ('hushed', 13), 'w3': ('wellside', 9), 'w4': ('hushed', 12), 'w5': ('whisper', 9), 'w6': ('hushed', 9), 'w7': ('hushed', 12), 'w8': ('fallen', 9)},
    'rift_02': {'c1': ('glass', 9), 'c2': ('bells', 9), 'c3': ('grown', 9), 'c4': ('glass', 9), 'c5': ('edges', 9), 'c6': ('bells', 9), 'c7': ('nestside', 9), 'c8': ('nestside', 9)},
    'rift_02_f2': {'e0': ('glass', 9), 'e8': ('edges', 9), 'e9': ('nestside', 9), 'e10': ('bells', 9), 'e11': ('glass', 9), 'e12': ('grown', 9), 'e13': ('surveycamp', 9), 'e14': ('nestside', 9), 'e15': ('glass', 9)},
    'rift_02_f3': {'g1': ('glass', 9), 'g2': ('dugglass', 9), 'g3': ('dugglass', 9), 'g4': ('bells', 9), 'g5': ('glass', 9), 'g6': ('grown', 9), 'g7': ('dugglass', 9), 'g8': ('nestside', 9)},
    'rift_02_f4': {'q1': ('glass', 9), 'q2': ('grown', 9), 'q3': ('bells', 9), 'q4': ('bells', 9), 'q5': ('dugglass', 9), 'q6': ('nestside', 9), 'q7': ('edges', 9), 'q8': ('dugglass', 9), 'q9': ('nestside', 9)},
}


# 룬 대성당(12-24 minster_kit): 본당은 치운 의자와 군대의 짐, 종탑은 줄과 종, 납골당은 매달린 계단과 앉은 관, 기단은 접힌 판만
RECIPES['pews'] = [[('ms_bench', 0, 0, 0, None), ('ms_bench', .4, 1.5, 6, None), ('ms_bench', -.2, 3.0, 355, None)], [('hm_crowntent', 0, 0, 0, None), ('crate', 3.6, .8, 20, .9)], [('ms_bench', 0, 0, 70, None), ('ms_bench', 1.4, .5, 82, None), ('sacks', -1.6, .8, 0, None)],
                   [('ms_slump', 0, 0, 0, None), ('rubble_b', 3.0, 1.2, 0, None)], [('hm_standard', 0, 0, 0, None), ('lv_cases', 2.0, .6, 0, None)], [('ash_kneel', 0, 0, 180, None), ('ms_bench', 0, 1.8, 0, None)]]
RECIPES['ropes'] = [[('ms_smallbell', 0, 0, 0, None)], [('ms_slump', 0, 0, 0, None)], [('ms_bench', 0, 0, 20, None), ('traveler_pack', 1.6, 1.0, 40, None)], [('ms_textwall', 0, 0, 0, None)]]
RECIPES['ration'] = [[('ms_store', 0, 0, 0, None), ('sacks', 3.2, .8, 0, None)], [('ms_bench', 0, 0, 0, None), ('barrel', 2.9, .2, 0, None)], [('sacks', -1.0, 0, 0, None), ('sacks', .6, .3, 60, None), ('crate', 2.0, 0, 15, .9)]]
RECIPES['sitting'] = [[('ms_tomb', 0, 0, 0, None)], [('ms_hung', 0, 0, 0, None)], [('ms_tomb', -1.6, 0, 6, None), ('ms_tomb', 1.6, .2, 354, None)], [('ms_slump', 0, 0, 0, None)], [('ms_textwall', 0, 0, 0, None)]]
RECIPES['folded'] = [[('ms_slump', 0, 0, 0, None)], [('ms_rib', -1.6, 0, 0, None), ('ms_rib', 1.6, .2, 180, None)], [('ms_hung', 0, 0, 0, None)], [('ms_textwall', 0, 0, 12, None), ('rubble_b', 3.0, 1.0, 0, None)]]
PLAN.update({'cathedral_01': dict(m1=('pews', 13), m2=('pews', 15), m3=('ropes', 13), m4=('folded', 13), m5=('ropes', 13), m6=('ration', 12), m7=('folded', 14), m8=('pews', 14), m9=('folded', 13)),
             'cathedral_02': dict(t1=('ropes', 12), t2=('ropes', 11), t3=('ropes', 11), t4=('folded', 11)),
             'cathedral_03': dict(c1=('folded', 12), c2=('sitting', 13), c3=('sitting', 14), c4=('folded', 12), c5=('folded', 13), c6=('sitting', 12)),
             'cathedral_04': dict(p1=('folded', 12), p2=('folded', 14), p4=('folded', 14))})
WIDE.update(ms_bench=1.8, ms_slump=2.2, ms_textwall=2.1, ms_store=2.3, ms_tomb=1.3, ms_hung=2.1, ms_rib=1.1, ms_smallbell=1.8, hm_crowntent=2.7, hm_standard=.9)

# 묻힌 외곽 도시의 던전 셋(12-24 keep_kit): 요새는 침상과 짐, 수로는 관과 물, 성소는 신과 끈 등
RECIPES['post'] = [[('kp_bunk', 0, 0, 0, None)], [('weapon_rack', 0, 0, 0, None), ('crate', 1.8, .4, 20, .9)], [('crate', 0, 0, 10, .9), ('crate', 1.1, .3, 40, .9), ('barrel', -1.2, .2, 0, .75)], [('gl_wagon_empty', 0, 0, 8, None)]]
RECIPES['flow'] = [[('kp_shallow', 0, 0, 0, None)], [('gl_boat', 0, 0, 30, None)], [('barrel', 0, 0, 0, .75), ('barrel', 1.0, .3, 0, .75), ('sacks', -1.3, .4, 0, None)], [('gl_low', 0, 0, 0, 2.8), ('glow_shrooms', 2.0, .8, 0, None)]]
RECIPES['vow'] = [[('gl_shoes', 0, 0, 0, None)], [('gl_snuffed', 0, 0, 0, None)], [('ash_kneel', 0, 0, 180, None), ('ash_huddle', 1.4, .4, 190, None), ('gl_shoes', .4, 1.8, 0, None)], [('kp_pallet', 0, 0, 0, None)]]
PLAN.update({'fort_01': dict(f1=('post', 13), f3=('post', 14), f4=('post', 13), f7=('post', 14), f8=('post', 13), f9=('post', 13), f10=('post', 13), f12=('post', 13)),
             'aqueduct_01': dict.fromkeys(('w1', 'w2', 'w3', 'w4', 'w5', 'w6', 'w7', 'w8', 'w10', 'w11', 'w12'), ('flow', 13)),
             'shrine_01': dict.fromkeys(('s1', 's2', 's3', 's4', 's5', 's6'), ('vow', 12)), 'shrine_02': dict.fromkeys(('h1', 'h7', 'h8', 'h9', 'h10', 'h11', 'h12'), ('vow', 13))})
WIDE.update(kp_bunk=1.6, gl_wagon_empty=3.0, gl_boat=1.7, gl_low=1.5, gl_shoes=1.9, gl_snuffed=1.8, kp_pallet=2.2, kp_shallow=3.0)

# 기관 홀의 던전 셋(12-24 realm_kit): 공장은 버린 부품과 쇠팔, 저수조는 언 바닥과 뗏목, 묘역은 관
RECIPES['works5'] = [[('cg_low', 0, 0, 0, 3.0)], [('cg_parts', 0, 0, 0, None)], [('cg_arm', 0, 0, 0, None), ('cg_low', 2.0, .8, 40, 2.2)], [('cg_low', 0, 0, 90, 2.4), ('crate', 1.8, .3, 20, .9)]]
RECIPES['frozen'] = [[('cs_ice', 0, 0, 0, None)], [('cs_raft', 0, 0, 30, None)], [('cs_ice', 0, 0, 90, None), ('crate', .6, .3, 20, .9)], [('cg_low', 0, 0, 0, 2.6)]]
RECIPES['coffins'] = [[('tb_open', 0, 0, 0, None)], [('tb_coffin', 0, 0, 0, None)], [('rubble_b', 0, 0, 0, 2.4), ('tb_coffin', 2.6, .6, 12, None)]]
PLAN.update({'foundry_01': dict.fromkeys(('y1', 'y2', 'y3', 'y4', 'y6', 'y7', 'y8', 'y10', 'y11'), ('works5', 13)),
             'cistern_01': dict.fromkeys(('c1', 'c2', 'c3', 'c4', 'c5', 'c6', 'c7', 'c8', 'c9', 'c10', 'c11', 'c12'), ('frozen', 13)),
             'tomb_01': dict(t1=('coffins', 14), t4=('coffins', 14), t7=('coffins', 15), t10=('coffins', 14))})

# 7막의 땅(12-24 last_kit): 거리는 가판과 식탁, 굴은 껍질과 알집과 창
RECIPES['evening'] = [[('em_bread', 0, 0, 0, None)], [('em_table', 0, 0, 0, None)], [('em_signs', 0, 0, 0, None), ('crate', 1.6, .3, 20, .9)], [('barrel', 0, 0, 0, .75), ('crate', 1.1, .3, 30, .9), ('sacks', -1.4, .4, 0, None)]]
RECIPES['gnawed'] = [[('ec_husks', 0, 0, 0, None)], [('ec_eggs', 0, 0, 0, None), ('ec_husks', 2.2, .9, 60, None)], [('ec_spears', 0, 0, 0, None)], [('ec_husks', 0, 0, 120, None), ('cave_rock_b', 2.0, .4, 40, 1.8)]]
PLAN.update({'rift_03': dict.fromkeys(('e1', 'e2', 'e3', 'e4', 'e5'), ('evening', 14)), 'rift_03_f2': dict.fromkeys(('e6', 'e7', 'e8', 'e9', 'e10'), ('evening', 14)), 'rift_03_f3': dict.fromkeys(('e14', 'e15', 'e15b'), ('evening', 14)),
             'rift_04': dict.fromkeys(('o1', 'o2', 'o3', 'o4', 'o5', 'o6'), ('gnawed', 13)), 'rift_04_f2': dict.fromkeys(('o7', 'o8', 'o10', 'o11', 'o12'), ('gnawed', 13)), 'rift_04_f3': dict.fromkeys(('o13', 'o14', 'o15'), ('gnawed', 14)),
             'rift_03_f4': dict.fromkeys(('e17', 'e18', 'e19', 'e20', 'e21', 'e23'), ('evening', 14)), 'rift_04_f4': dict.fromkeys(('o17', 'o18', 'o19', 'o20', 'o21', 'o22', 'o24'), ('gnawed', 13))})
WIDE.update(em_bread=1.6, em_table=1.6, em_signs=1.3, ec_husks=2.0, ec_eggs=1.6, ec_spears=1.9)
# 넓힌 4·5막 던전(12-25): 손으로 줄 맞춰 놓은 방은 넓히면 사이가 비었다. 방마다 그 방의 사람과 일에 맞는 것으로 잇는다
RECIPES['loaves'] = [[('tb_coffin', -1.7, 0, 0, None), ('tb_coffin', 1.7, 0, 0, None)], [('tb_open', 0, 0, 0, None), ('sacks', 2.4, .3, 20, 1.0)], [('tb_coffin', 0, 0, 0, None), ('barrel', 2.2, -.2, 0, 1.0)]]
RECIPES['sporebeds'] = [[('gl_mushbed', 0, 0, 0, None)], [('tb_coffin', 0, 0, 0, None), ('glow_shrooms', 2.0, .4, 40, None)], [('tb_open', 0, 0, 0, None), ('glow_shrooms', -2.2, .2, 110, None)]]
RECIPES['ranks'] = [[('tb_coffin', -1.7, 0, 0, None), ('tb_coffin', 1.7, 0, 0, None)], [('tb_coffin', 0, 0, 0, None), ('weapon_rack', 2.8, 0, 0, None)], [('tb_open', 0, 0, 0, None), ('bw_shield', 2.3, .2, 20, 1.5)]]
RECIPES['lastward'] = [[('tb_coffin', -3.2, 0, 0, None), ('tb_coffin', 0, 0, 0, None), ('tb_coffin', 3.2, 0, 0, None)], [('tb_open', -1.8, 0, 0, None), ('tb_coffin', 1.8, 0, 0, None)], [('rubble_b', 0, 0, 0, 2.4), ('tb_open', 2.8, .5, 14, None)]]
RECIPES['queens'] = [[('tb_pillar', 0, 0, 0, None)], [('tb_coffin', 0, 0, 0, None), ('tb_pillar', 2.4, 0, 0, None)], [('tb_open', 0, 0, 0, None)]]
RECIPES['moulds'] = [[('fy_mold', 0, 0, 0, None)], [('fy_mold', -1.4, 0, 0, None), ('cg_low', 2.2, .4, 30, 2.4)], [('cg_low', 0, 0, 90, 2.4)]]
RECIPES['hands'] = [[('cg_finger', 0, 0, 0, None)], [('cg_finger', -1.6, 0, 0, None), ('cg_finger', 1.6, .3, 15, None)], [('cg_parts', 0, 0, 0, None)]]
RECIPES['bunks'] = [[('kp_bunk', 0, 0, 0, None)], [('kp_bunk', 0, 0, 0, None), ('crate', 2.4, .3, 25, .9)], [('barrel', 0, 0, 0, 1.0), ('crate', 1.3, .4, 15, .9)]]
RECIPES['drowned'] = [[('kp_roof', 0, 0, 0, None)], [('gl_low', 0, 0, 0, None), ('barrel', 2.0, .4, 0, 1.0)], [('kp_shallow', 0, 0, 0, None)], [('gl_boat', 0, 0, 0, None)]]
for _i, _z in {'tomb_01': dict(t2=('loaves', 15), t3=('sporebeds', 15), t5=('ranks', 16), t6=('coffins', 15), t9=('queens', 15), t11=('lastward', 15), t12=('lastward', 17)),
               'foundry_01': dict(y5=('bunks', 14), y9=('moulds', 14), y12=('hands', 14)), 'aqueduct_01': dict(w9=('drowned', 14))}.items():
    PLAN[_i].update(_z)
WIDE.update(gl_mushbed=2.7, tb_pillar=1.0, fy_mold=2.2, cg_finger=1.6, kp_roof=2.9, weapon_rack=1.3)
WIDE.update(cg_low=1.6, cg_parts=2.0, cg_arm=1.2, cs_ice=2.9, cs_raft=2.1, tb_open=1.7, tb_coffin=1.4)


def shape(s):
    if s['shape'] == 'circle':
        d = Point(s['c']).buffer(s['r'])
        return d.difference(Point(s['c']).buffer(s['r0'])) if s.get('r0') else d
    if s['shape'] == 'path':
        return LineString(s['pts']).buffer(s['w'] / 2)
    if s['shape'] == 'rect':
        return box(*s['min'], *s['max'])
    return Polygon(s['pts']).buffer(0)


def turn(x, y, deg):
    """화면(오른쪽 x, 아래 y)에서 deg만큼 돌린 뒤 지도 좌표로."""
    a = math.radians(deg)
    x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
    return (x + y) * math.sqrt(.5), (y - x) * math.sqrt(.5)


def _parts(g):
    return sum(1 for one in getattr(g, 'geoms', [g]) if one.area > 1.0)


# 바닥 화로(그림 R03, 디아블로4 「빛으로 길을 넌지시 알린다」): 지도 → (화로 사이 m, 두지 않는 구역). 스스로 빛나는 버섯 숲과 샘에는 두지 않는다
FIRES = {'under_01': (44, ('u11', 'u4', 'u2')), 'dungeon_01': (24, ()), 'dungeon_01_f2': (24, ('d13',)), 'dungeon_02': (32, ()), 'dungeon_02_f2': (30, ('n4', 'n6')),
         'dungeon_03': (52, ()), 'dungeon_03_f2': (48, ('h13',)), 'rift_01': (36, ()), 'rift_01_f2': (30, ('s16',)), 'rift_01_f3': (34, ()), 'rift_01_f4': (32, ()), 'rift_02_f3': (34, ()), 'rift_02_f4': (34, ()), 'rift_02': (34, ()), 'rift_02_f2': (34, ('e16',))}


FIRES.update({'fort_01': (48, ('f13',)), 'aqueduct_01': (54, ('w13',))})      # 성소에는 교단이 켜 둔 등뿐이다
FIRES.update({k: v for k, v in {'tomb_01': (42, ('t13',)), 'foundry_01': (50, ('y13',))}.items() if k not in FIRES})
FIRES.update({'cathedral_01': (44, ()), 'cathedral_02': (36, ('t5',)), 'cathedral_03': (40, ()), 'cathedral_04': (40, ('p3',))})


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
    if m['id'] == 'under_01':
        under_village.build(m, prop, shape, GAP)
    light_up(m, prop)
    plan = BIG.get(m['id'], []) + [(z, *v) for z, v in PLAN.get(m['id'], {}).items()]      # 큰 돌이 먼저 자리를 잡는다
    if not plan:
        return
    rng = random.Random(m['id'] + '꾸밈')
    areas = {a['id']: shape(a) for a in m['areas']}
    solid = [shape(b) for b in m['blocks']] + [Point(p['at']).buffer(max(p.get('r', 0.0), p.get('w', 1.6) * .42)) for p in m['props']]
    walk = unary_union(list(areas.values())).buffer(.05)
    keep = [Point(k['at']).buffer(berth(k)) for k in m['markers']]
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
        used = {k: [0, []] for k in range(len(recipes))}
        n = 0
        for p in spots:
            if near and min(p.distance(o) for o in near) < far * .72:
                continue
            order = sorted(range(len(recipes)), key=lambda k: (used[k][0] + sum(1 for o in used[k][1] if o.distance(p) < far * 3.2) * 4, rng.random()))    # 가까이에 있거나 많이 쓴 묶음은 뒤로
            for t in order:
                rec = recipes[t]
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
                used[t][0] += 1
                used[t][1].append(p)
                break
            if kind == 'runegate' and n:
                break
        seen = sum(1 for p in spots if min(p.distance(o) for o in near) <= far) / max(1, len(spots)) if near else 0
        print('  꾸밈 %s %s: %d묶음, %dm 안에 무언가 보이는 자리 %d%%' % (m['id'], z['name'], n, far, seen * 100))
