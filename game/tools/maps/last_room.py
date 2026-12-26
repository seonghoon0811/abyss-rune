"""던전 마지막 방의 둘레(12-25). 싸움터를 넓히고 나니 지름 80m 방에 물건이 열도 안 되어, 이야기의 끝이 빈 마당으로 보였다.

싸울 가운데는 비우고 벽 앞 띠(벽에서 안쪽 11m까지)에 그 방의 주인이 해 온 일을 놓는다. 벌집만 알 무더기 몇이 싸움터 안까지 나와 있다.
방마다 이야기가 일어난 쪽을 정해 그쪽은 빽빽하고 반대쪽은 성기다(기획서 29 「기운 쪽」). 키 큰 것은 화면 위쪽 반에만 둔다(아래쪽에 두면 싸움을 가린다).
구역마다 하나뿐인 「제 물건」(own_room.py)은 여기에 쓰지 않는다. 다 지은 지도에 돌린다(다시 돌려도 겹치지 않는다).

    python3 tools/maps/last_room.py [지도…]"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapely import affinity  # noqa: E402
from shapely.geometry import LineString, Point, box  # noqa: E402
from shapely.ops import unary_union  # noqa: E402

import scenery  # noqa: E402
import water  # noqa: E402
from first_sight import FLAME, HUNG, LITTER, WIDE  # noqa: E402
from scenery import berth, shape, turn  # noqa: E402

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data')
BAND = 11.0                # 벽에서 이만큼까지가 띠. 그 안쪽은 싸움터
PITCH = 1.5                # 벌집 칸 사이(m): tools/assets/comb_kit.py와 같은 값
LOW = 1.75                 # 화면 아래쪽 반에 놓아도 되는 키(m)

# 지도 → (보스 표식, [(물건, 화면 각도: 오른쪽 0·위 90·왼쪽 180·아래 270, 벽에서 떨어진 거리, 더 돌리기[, 불])])
ROOMS = {
    # 얼음 군주: 금 간 벽을 손으로 메운 일꾼들. 금은 위쪽 벽에서 왼쪽으로 벌어졌고 물은 왼쪽 관에서 샌다
    'cistern_01': ('m12b_boss', [('cs_growth', 104, 2, 0), ('hr_c_ice', 118, 2, 0), ('cs_growth', 130, 1.5, 0), ('hr_c_ice', 142, 2, 8), ('cs_hand', 153, 3, 0), ('hr_c_pipes', 165, 2, 0), ('hr_c_tank', 177, 2, 0),
                                 ('hr_c_fins', 76, 1.5, 0), ('hr_c_fins', 62, 2, 0), ('hr_c_ice', 48, 2, -8), ('hr_c_tank', 22, 2, 0), ('cg_frostpipe', 8, 2.4, 0), ('lw_i_burst', 124, 7, 10), ('lw_i_burst', 136, 7, -20), ('lw_i_burst', 159, 7, 30),
                                 ('lw_i_floe', 84, 7, 30), ('cs_plates', 192, 3, 0), ('lw_i_burst', 206, 3, 10), ('crate', 222, 3, 0), ('lw_i_floe', 246, 3, 0), ('cs_plates', 316, 3, 0), ('lw_i_burst', 338, 3, 0), ('ash_brazier', 69, 6, 0, 1), ('ash_brazier', 171, 7, 0, 1)]),
    # 왕 바르곤: 신하를 다 묻고 저만 눕지 못했다. 왕의 관(위쪽)으로 기둥이 모이고 신하의 관이 줄지어 그를 본다
    'tomb_01': ('m13_king', [('tb_pillar', 66, 3, 0), ('tb_pillar', 114, 3, 0), ('tb_pillar', 44, 3, 0), ('tb_pillar', 136, 3, 0), ('tb_patch', 78, 1.5, 0), ('tb_patch', 102, 1.5, 0), ('hr_t_names', 55, 1.5, 0), ('hr_t_names', 125, 1.5, 0),
                             ('tb_oaths', 90, 1.5, 0), ('hr_t_tier', 30, 2, 0), ('hr_t_tier', 150, 2, 0), ('hr_t_tier', 165, 2, 0), ('hr_t_fallen', 14, 2.4, 0), ('tb_coffin', 184, 3, 90), ('tb_coffin', 191, 3, 90), ('tb_coffin', 198, 3, 84), ('tb_open', 206, 3, 100),
                             ('tb_coffin', 356, 3, 90), ('tb_coffin', 349, 3, 90), ('tb_coffin', 342, 3, 97), ('lw_t_cracked', 228, 3, 20), ('lw_t_shroud', 318, 3, 0), ('lw_t_tools', 262, 3, 0), ('ash_brazier', 72, 7, 0, 1), ('ash_brazier', 108, 7, 0, 1)]),
    # 수로의 포식자: 빛 도관을 물어뜯는다. 왼쪽 위에서 관을 뜯어 끌고 내려왔고, 뜯긴 관에서 남은 빛이 샌다
    'aqueduct_01': ('m10a_lord', [('hr_a_arch', 128, 2, 0), ('hr_a_pipe', 142, 2, 12), ('hr_a_pipe', 134, 7, 40), ('hr_a_gate', 156, 1.5, 0), ('kp_pipes', 170, 3, 30), ('hr_a_arch', 98, 2, 0), ('kp_sample', 88, 2, 0), ('kp_valve', 78, 2.4, 0), ('hr_a_pipe', 64, 2, 0),
                                  ('hr_a_gate', 48, 1.5, 0), ('gl_wellgrate', 32, 2, 0), ('hr_a_arch', 18, 2, 0), ('gl_sluice', 6, 2, 0), ('lw_w_valve', 148, 8, 0), ('hr_a_basin', 190, 3, 0), ('kp_basin', 214, 2.4, 0), ('gl_boat', 236, 3, 30), ('barrel', 242, 3, 0), ('lw_w_yoke', 262, 3, 0), ('conduit_frag', 252, 5, 0), ('conduit_frag', 202, 6, 40), ('conduit_frag', 312, 5, 70),
                                  ('gl_boat', 300, 3, -20), ('lw_w_valve', 324, 3, 0), ('kp_basin', 342, 2.4, 0), ('gl_conduits', 113, 2, 0, [2.4, 5.0, 18.0, 'ember', 1.4]), ('gl_conduits', 40, 2, 0, [2.4, 5.0, 18.0, 'ember', 1.4]), ('gl_conduits', 176, 2, 0, [2.4, 5.0, 18.0, 'ember', 1.4])]),
    # 빈 군체의 둥지: 가장 오래된 벌집은 오른쪽 위. 알은 그 밑에 쌓였다
    'rift_04_f3': ('m17_swarm', [('bh_wall_a', 90, 1.2, 0), ('bh_wall_b', 72, 1.2, 0), ('ec_hive', 56, 4, 0), ('bh_wall_a', 38, 1.2, 0), ('ec_name', 24, 2, 0), ('bh_wall_b', 12, 1.2, 0), ('ec_mural', 108, 1.5, 0), ('bh_wall_b', 122, 1.2, 0), ('ec_hive', 138, 4, 0),
                                 ('bh_wall_a', 156, 1.2, 0), ('ec_name', 172, 2, 0), ('ec_pack', 64, 8.6, 20), ('bh_brood', 98, 7, 0), ('bh_brood', 46, 9, 30), ('bh_brood', 150, 9, 0), ('bh_brood', 188, 4, 0), ('ec_eggs', 80, 7, 30), ('ec_spears', 2, 2, 0),
                                 ('ec_eggs', 204, 3, 0), ('lw_e_gnaw', 214, 3, 0), ('bh_brood', 228, 4, 0), ('lw_e_comb', 246, 3, 0), ('ec_eggs', 262, 3, 50), ('ec_husks', 280, 3, 0), ('bh_brood', 300, 4, 0), ('lw_e_gnaw', 316, 3, 0), ('ec_eggs', 328, 3, 0), ('bh_brood', 344, 4, 0),
                                 ('ec_eggs', 58, 17, 0), ('ec_eggs', 70, 19, 50), ('lw_e_comb', 62, 21, 20), ('ec_eggs', 140, 18, 0), ('lw_e_gnaw', 152, 17, 30), ('ec_eggs', 200, 17, 70), ('lw_e_comb', 212, 18, 0), ('ec_eggs', 296, 18, 0), ('ec_eggs', 306, 20, 60), ('lw_e_gnaw', 10, 18, 0)]),
    # 짐 아홉을 세는 수비대장: 짐수레가 왼쪽에 서 있고, 위쪽 담에는 점호판과 이름, 오른쪽은 아무도 안 온 자리
    'fort_01': ('m09_lord', [('lv_spears', 90, 1.5, 0), ('gl_names', 78, 1.5, 0), ('kp_bunk', 66, 2, 0), ('gl_signal', 102, 2, 0), ('lv_spears', 112, 1.5, 0), ('gl_names', 124, 1.5, 0), ('lv_spears', 54, 1.5, 0), ('kp_mirror', 40, 1.5, 0), ('gl_roll', 84, 6, 0),
                             ('kp_mirror', 26, 1.5, 0), ('lv_spears', 12, 1.5, 0), ('kp_bunk', 0, 2, 0), ('lv_shields', 58, 5, 0), ('lw_b_drum', 104, 6, 0), ('lw_b_shields', 46, 6, 0), ('crate', 160, 7, 0), ('crate', 163, 7.6, 20), ('lw_b_wickbox', 172, 8, 0), ('lw_b_wickbox', 196, 7, 10), ('crate', 216, 7, 0),
                             ('lv_cases', 286, 3, 0), ('lw_b_drum', 312, 3, 0), ('lv_shields', 332, 3, 0), ('lw_b_shields', 346, 3, 0), ('ash_brazier', 72, 6, 0, 1), ('ash_brazier', 118, 6, 0, 1)]),
    # 마흔한 손의 거상: 부어 만들다 만 어깨와 손이 위쪽 틀에 걸렸고 쇳물은 오른쪽 위 가마에서 왔다
    'foundry_01': ('m12a_boss', [('fy_shoulder', 100, 3, 0), ('fy_palm', 116, 2, 0), ('fy_hand', 128, 2, 0), ('cg_frame', 86, 2, 0), ('hr_f_finger', 140, 3, 0), ('fy_hung', 108, 8, 0), ('hr_f_pour', 64, 2, 0), ('fy_furnace', 48, 5, 0), ('hr_f_press', 30, 2.4, 0), ('hr_f_rack', 16, 2, 0),
                                 ('hr_f_rack', 156, 2, 0), ('fy_hand', 170, 2, 0), ('hr_f_press', 74, 2.4, 0), ('fy_mold', 58, 8, 0), ('cg_parts', 122, 8, 30), ('fy_bowls', 36, 8, 0), ('lw_m_plates', 192, 3, 0), ('lw_m_slag', 204, 3, 0), ('lw_m_casing', 226, 3, 0), ('fy_bowls', 250, 3, 0),
                                 ('lw_m_plates', 310, 3, 0), ('lw_m_casing', 330, 3, 0), ('lw_m_slag', 346, 3, 0)]),
    # 잿불을 삼킨 것: 통째로 삼킨 마을의 골목. 위쪽은 녹아 붙은 집, 왼쪽은 거꾸로 박힌 집
    'rift_03_f3': ('m16b_boss', [('er_melt', 100, 1.6, 0), ('er_tall', 90, 1.6, 0), ('er_round', 80, 1.6, 0), ('er_melt', 68, 1.6, 0), ('er_arch', 56, 2, 0), ('er_tall', 45, 1.6, 0), ('er_shop', 33, 2, 0), ('er_low', 20, 1.6, 0), ('er_tall', 8, 1.6, 0), ('em_upside', 112, 1.6, 0), ('er_low', 122, 1.6, 0),
                                 ('em_upside', 134, 1.6, 0), ('em_window', 146, 1.6, 0), ('er_round', 170, 1.6, 0), ('em_signs', 74, 6, 0), ('em_bread', 38, 6, 0), ('em_table', 62, 7, 20), ('em_signs', 118, 6, 0), ('em_table', 196, 3, 10), ('lw_a_dishes', 206, 3, 0), ('lw_a_bricks', 230, 3, 0), ('em_swallow', 262, 4, 0),
                                 ('lw_a_stool', 292, 3, 0), ('em_table', 316, 3, -20), ('lw_a_bricks', 340, 3, 0)]),
    # 등을 끄는 사제장: 끄는 도구와 거둔 심지는 왼쪽 위 높은 심지 곁, 무릎 꿇던 자리는 아래쪽
    'shrine_02': ('m10b_down', [('hr_s_lamps', 122, 1.8, 0), ('kp_wicks', 134, 1.6, 0), ('kp_lever', 144, 2, 0), ('hr_s_lamps', 156, 1.8, 0), ('hr_s_curtain', 108, 1.5, 0), ('kp_drape', 94, 1.8, 0), ('hr_s_curtain', 80, 1.5, 0), ('hr_s_wall', 66, 1.5, 0), ('kp_drape', 52, 1.8, 0),
                                ('kp_wicks', 38, 1.6, 0), ('hr_s_wall', 24, 1.5, 0), ('kp_sample', 10, 2, 0), ('hr_s_benches', 128, 7, 0), ('gl_snuffed', 148, 7, 0), ('gl_snuffed', 86, 6, 0), ('hr_s_benches', 200, 3, 0), ('hr_s_benches', 218, 3, 0), ('ash_kneel', 210, 6.4, 0), ('gl_snuffed', 240, 3, 0),
                                ('hr_s_benches', 304, 3, 0), ('hr_s_benches', 322, 3, 0), ('gl_shoes', 312, 6, 0), ('gl_snuffed', 344, 3, 0)]),
    # 고대 기단: 고리를 떠받친 자리. 뒷벽의 글이 무너져 왼쪽으로 쏟아졌다
    'cathedral_04': ('m07_guard', [('ms_textwall', 90, 1.6, 0), ('ms_rib', 80, 2, 0), ('ms_names', 70, 1.6, 0), ('ms_rib', 60, 2, 0), ('ms_textwall', 50, 1.6, 0), ('ms_rib', 100, 2, 0), ('ms_slump', 111, 1.8, 0), ('hr_m_fallen', 122, 2.4, 10), ('ms_slump', 134, 1.8, 0), ('ms_rib', 146, 2, 0),
                                   ('hr_m_rune', 158, 1.5, 0), ('hr_m_fallen', 170, 2.4, -10), ('hr_m_rune', 36, 1.5, 0), ('ms_rib', 24, 2, 0), ('ms_names', 12, 1.6, 0), ('ms_slump', 128, 7, 30), ('ms_bench', 190, 3, 0), ('ms_bench', 204, 3, 6), ('rubble_b', 222, 3, 0), ('ms_bench', 296, 3, 0), ('ms_bench', 314, 3, 0),
                                   ('rubble_b', 336, 3, 0)]),
    # 봉인된 하강로: 문을 지키던 사람들이 떠난 줄 말뚝과 이름. 산 사람이 버틴 흔적은 오른쪽 위 등불 쪽
    'seal_01': ('m19_warden', [('gl_conduits', 118, 3, 0), ('ec_name', 132, 2, 0), ('gl_names', 142, 1.6, 0), ('ec_name', 152, 2, 0), ('gl_names', 162, 3, 0), ('ec_mural', 104, 1.6, 0), ('gl_names', 92, 1.6, 0), ('ec_name', 82, 2, 0), ('gl_conduits', 70, 3, 0), ('gl_conduits', 56, 2, 0), ('gl_names', 44, 1.6, 0),
                               ('gl_stall', 34, 2, 0), ('ec_spears', 126, 7, 0), ('ec_spears', 98, 7, 0), ('gl_shoes', 88, 6, 0), ('gl_snuffed', 62, 7, 0), ('sl_sleep', 188, 3, 0), ('sl_sleep', 192, 3, 4), ('sl_sleep', 196, 3, -4), ('gl_shoes', 200, 4, 0), ('gl_snuffed', 220, 3, 0), ('ec_husks', 244, 3, 0),
                               ('sl_sleep', 308, 3, 0), ('sl_sleep', 312, 3, 5), ('gl_shoes', 317, 3, 0), ('gl_snuffed', 338, 3, 0), ('traveler_pack', 24, 3, 0)]),
    # 파수 거상의 원판: 거상을 깎고 새기던 틀. 새김 틀이 왼쪽 위에 몰려 있다
    'dungeon_03_f2': ('boss', [('rt_ring_inner', 90, 1.4, 0), ('wk_rack', 116, 1.8, 0), ('wk_counter', 140, 1.8, 0), ('wk_rack', 160, 1.8, 0), ('rt_ring_inner', 58, 1.4, 0), ('rt_core', 74, 2, 0), ('wk_rack', 34, 1.8, 0), ('rt_core', 104, 2, 0), ('wk_line', 200, 2.4, 0), ('rubble_b', 236, 2.4, 0), ('wk_line', 330, 2.4, 0)]),
}

# 싸움터 바닥: 밟고 지나가는 낮은 것만(길도 공격도 안 막는다). 기운 쪽 각도로 몰리고, 줄은 (물건, 각도, 안쪽 거리, 바깥 거리, 몇 개, 옆으로 벌림)
# 등을 끄는 교단의 성소에는 켜진 초를 두지 않는다. 재 자락(ab_drift)은 넓은 돌바닥에서 연기로 보여 쓰지 않는다
# 웅덩이 = (무엇, [(각도, 가운데서 거리)])
# comb = 벌집 바닥: 여섯모 조각을 이가 맞게 이어 깐다. 값은 가운데에 비워 두는 반지름(봉인이 드러나는 자리)
FLOOR = {
    'cistern_01': dict(lean=125, scatter=[('lw_i_drift', 20), ('cs_raft', 6), ('lw_w_net', 4), ('rb_brick', 6)], pool=('ice', [(100, 9), (104, 16), (112, 22), (150, 12), (156, 19), (30, 13), (20, 20), (225, 11), (232, 18), (290, 15), (320, 21)])),
    'aqueduct_01': dict(lean=135, scatter=[('lw_w_net', 7), ('lw_w_yoke', 7), ('lw_m_rods', 10), ('rb_brick', 12), ('gl_shoes', 3)], pool=('water', [(134, 23), (136, 17), (140, 11), (150, 6), (200, 9), (215, 15), (60, 12), (40, 19), (300, 14), (285, 21), (335, 10)])),
    'tomb_01': dict(lean=90, scatter=[('hm_crack', 8), ('rb_brick', 7), ('ledger_stone', 9), ('grave_mound', 4)], line=[('crypt_candles', 90, 5, 26, 6, 5.0), ('crypt_candles', 90, 5, 26, 6, -5.0)]),
    'rift_04_f3': dict(lean=52, scatter=[('ec_husks', 16), ('lw_e_legs', 14), ('lw_e_silt', 18)], comb=8.0),
    'fort_01': dict(lean=150, scatter=[('lw_b_shields', 5), ('kp_pallet', 5), ('rb_brick', 6), ('hm_crack', 6)], line=[('gl_shoes', 90, 14, 14.1, 1, 0), ('gl_shoes', 90, 14, 14.1, 1, 3), ('gl_shoes', 90, 14, 14.1, 1, -3), ('gl_shoes', 90, 14, 14.1, 1, 6), ('gl_shoes', 90, 14, 14.1, 1, -6), ('gl_shoes', 90, 14, 14.1, 1, 9), ('gl_shoes', 90, 14, 14.1, 1, -9),
                                                                                                                  ('gl_shoes', 90, 14, 14.1, 1, 12), ('gl_shoes', 90, 14, 14.1, 1, -12)]),      # 점호 줄 아홉 자리. 신만 남았다
    'foundry_01': dict(lean=80, scatter=[('lw_m_rods', 10), ('lw_m_feed', 9), ('rb_brick', 9), ('lw_m_track', 5)]),
    'rift_03_f3': dict(lean=100, scatter=[('lw_a_dishes', 7), ('lw_h_tiles', 12), ('rb_brick', 10), ('nm_w_bedding', 3), ('st_pail', 3), ('gl_shoes', 4)]),
    'shrine_02': dict(lean=130, scatter=[('hm_crack', 6), ('gl_shoes', 6), ('kp_pallet', 5), ('rb_brick', 4)], line=[('gl_shoes', 132, 6, 22, 5, 3.6), ('gl_shoes', 132, 6, 22, 5, -3.6)]),
    'cathedral_04': dict(lean=125, scatter=[('rb_brick', 14), ('lw_g_ridge', 7), ('lw_c_scree', 9), ('hm_crack', 6)]),
    'seal_01': dict(lean=125, scatter=[('hm_crack', 8), ('ec_husks', 8), ('gl_shoes', 7), ('rb_brick', 9), ('lw_e_silt', 6)]),
    'dungeon_03_f2': dict(lean=125, scatter=[('rb_brick', 6), ('lw_m_rods', 4), ('lw_m_feed', 4)]),
}


def _ground(feet, model, at, yaw):
    """물건이 차지하는 땅. 밟고 지나가는 낮은 것은 그림이 겹치지 않을 만큼만."""
    s = feet.get(model, {}).get('s') or [[-.7, -.7, .7, .7]]
    g = unary_union([box(*b) for b in s]).convex_hull.buffer(.25)
    return affinity.translate(affinity.rotate(g, -yaw, origin=(0, 0)), at[0], at[1])


def put(m, prop):
    room = ROOMS.get(m['id'])
    if not room:
        return
    with open(os.path.join(DATA, 'footprints.json'), encoding='utf-8') as f:
        feet = json.load(f)
    boss, scene = room
    m['props'] = [p for p in m['props'] if not p.get('rim')]
    walk = unary_union([shape(a) for a in m['areas']]).buffer(.05)
    mark = next(k['at'] for k in m['markers'] if k['id'] == boss)
    ring = min((a for a in m['areas'] if a['shape'] == 'circle' and a['r'] > 12), key=lambda a: math.dist(a['c'], mark), default=None)
    c, far = Point(ring['c']), ring['r']
    near = c.buffer(far + 14)
    low = [(p, _ground(feet, p['m'], p['at'], p.get('yaw', 45))) for p in m['props'] if p['m'].startswith(LITTER) and 'after' not in p and near.contains(Point(p['at']))]
    lows = {id(p) for p, _ in low}
    solid = [shape(b) for b in m['blocks']] + [_ground(feet, p['m'], p['at'], p.get('yaw', 45)) for p in m['props'] if p['m'] in feet and p['m'] != 'npc' and id(p) not in lows and near.contains(Point(p['at']))]
    shut = unary_union([g for g in solid if g.intersects(near)] + [Point(k['at']).buffer(min(berth(k), 6.0)) for k in m['markers'] if k['id'] != boss and near.contains(Point(k['at']))]
                       + [Point(q['at']).buffer(1.6) for q in m['props'] if q['m'] == 'npc'])
    lane = near.intersection(walk).difference(unary_union([g for g in solid if g.intersects(near)])).buffer(-scenery.GAP / 2)

    def cut_off(q):
        return sum(g.area for g in getattr(q, 'geoms', [q]) if g.distance(c) > .1)
    cut, gone, n, miss = cut_off(lane), set(), 0, []
    g = random.Random(m['id'])
    for model, ang, inset, deg, *lit in scene:
        if model not in feet:
            raise RuntimeError('마지막 방에 없는 모델 ' + model)
        tall = feet[model].get('y', 1.0) > LOW
        for step, slide in sorted(((s, i * 1.0) for s in range(-8, 9) for i in range(6)), key=lambda q: abs(q[0]) + q[1] * 1.5):
            th = ang + step * 1.4 + g.uniform(-.5, .5)
            if tall and math.sin(math.radians(th)) < -.12:
                continue
            dx, dy = turn(math.cos(math.radians(th)), -math.sin(math.radians(th)), 0)
            out = LineString([c, (c.x + dx * (far + 30), c.y + dy * (far + 30))]).intersection(walk.boundary)
            d = c.distance(out) if not out.is_empty else 1e9
            if d > far + 5:                                   # 드나드는 길목
                continue
            r = d - inset - slide
            if d - r > max(BAND, inset + 2.5):
                continue
            at = (round(c.x + dx * r, 2), round(c.y + dy * r, 2))
            yaw = round((45 + th - 90 + deg) % 360, 1)          # 앞면이 방 가운데를 본다
            q = _ground(feet, model, at, yaw)
            if not walk.contains(q) or shut.intersects(q):
                continue
            left = lane.difference(q.buffer(scenery.GAP / 2))
            if cut_off(left) > cut + 14.0:
                continue
            m['props'].append(prop(model, at, yaw, rim=1, **({'glow': HUNG[model] if lit[0] == 1 else lit[0]} if lit else {}), **({'blaze': FLAME[model]} if lit and model in FLAME else {}), **({'w': WIDE[model]} if model in WIDE else {})))
            lane, shut, n = left, shut.union(q), n + 1
            gone |= {id(p) for p, b in low if b.intersects(q)}
            break
        else:
            miss.append(model)
    m['props'] = [p for p in m['props'] if id(p) not in gone]
    flat = _floor(m, prop, feet, c, far, walk, shut, g)
    print('  마지막 방 %s: 둘레 %d개, 바닥 %d개%s' % (m['id'], n, flat, ', 못 놓음 ' + ' '.join(miss) if miss else ''))


def _floor(m, prop, feet, c, far, walk, shut, g):
    """싸움터 바닥에 낮은 것과 웅덩이를 깐다. 놓은 수를 돌려준다."""
    plan = FLOOR.get(m['id'], {})
    n, taken = 0, []

    def lay(model, x, y, yaw):
        at = (round(x, 2), round(y, 2))
        q = _ground(feet, model, at, yaw)
        if feet.get(model, {}).get('s') or not walk.contains(q) or shut.intersects(q) or any(math.dist(at, t) < 2.4 for t in taken):
            return 0
        taken.append(at)
        m['props'].append(prop(model, at, yaw, rim=1, **({'w': WIDE[model]} if model in WIDE else {})))
        return 1
    for model, ang, a, b, many, aside in plan.get('line', []):
        ux, uy = turn(math.cos(math.radians(ang)), -math.sin(math.radians(ang)), 0)
        for i in range(many):
            r = a + (b - a) * i / max(1, many - 1)
            n += lay(model, c.x + ux * r - uy * aside, c.y + uy * r + ux * aside, round((ang - 45) % 360, 1))
    for model, many in plan.get('scatter', []):
        got = 0
        for _ in range(many * 12):
            th = math.radians(g.gauss(plan['lean'], 55) if g.random() < .6 else g.uniform(0, 360))
            r = max(4.0, far - BAND) * math.sqrt(g.uniform(.03, 1))
            dx, dy = turn(math.cos(th), -math.sin(th), 0)
            got += lay(model, c.x + dx * r, c.y + dy * r, g.choice((0, 15, 40, 45, 70, 110, 160, 200, 250, 300)))
            if got >= many:
                break
        n += got
    if 'comb' in plan:
        n += _comb(m, prop, c, far, plan['comb'], g)
    m['floods'] = [f for f in m.get('floods', []) if not f.get('rim')]
    if 'pool' in plan:
        kind, spots = plan['pool']
        mark = next(k for k, v in water.POOLS.items() if v == kind)
        at = [turn(math.cos(math.radians(a)) * r, -math.sin(math.radians(a)) * r, 0) for a, r in spots]
        t = dict(m, floods=[], props=[p for p in m['props'] if water.UNDER.get(p['m']) != kind] + [dict(m=mark, at=[c.x + x, c.y + y]) for x, y in at])
        water._pool(t, kind)
        m['floods'] += [dict(f, rim=1) for f in t['floods']]
    return n


def _comb(m, prop, c, far, bare, g):
    """벌집 바닥. 조각은 한 변이 네 칸인 육각형(37칸)이라 (4, 3)칸씩 옮기면 빈틈없이 이어진다. 지도 축에 맞춰 깔고 60도씩 돌려 되풀이를 숨긴다."""
    step = PITCH * math.sqrt(37)
    tilt = math.atan2(3 * math.sqrt(3) / 2, 4 + 3 / 2)
    n = 0
    for i in range(-8, 9):
        for j in range(-8, 9):
            u, v = i + j / 2, j * math.sqrt(3) / 2
            x = step * (u * math.cos(tilt) - v * math.sin(tilt))
            y = step * (u * math.sin(tilt) + v * math.cos(tilt))
            r = math.hypot(x, y)
            if r < bare or r > far - 1.0:
                continue
            kind = 'bh_floor_b' if r < 20 and g.random() < .7 else g.choice(('bh_floor_a', 'bh_floor_c', 'bh_floor_a', 'bh_floor_b'))      # 가운데로 갈수록 밟혀 닳았다
            m['props'].append(prop(kind, (round(c.x + x, 2), round(c.y - y, 2)), 60 * g.randrange(6), rim=1))
            n += 1
    return n


def main():
    from build_maps import prop
    for i in sys.argv[1:] or sorted(ROOMS):
        path = os.path.join(DATA, 'maps', i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        put(m, prop)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
