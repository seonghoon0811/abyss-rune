"""들어서자마자 보이는 장면(12-25). 들머리 둘레에는 적을 안 세우느라 물건까지 비워 두어, 첫 화면 135곳 가운데 예순 곳에 볼 것이 셋도 안 됐다.

그 땅에 들어섰다는 것이 한눈에 보이게, 들머리마다 그 땅의 큰 물건 둘과 거기서 벌어진 일의 흔적을 놓는다. 가운데 4.5m와 나가는 길은 비운다.
빛은 등·화로처럼 까닭이 있는 물건에서만 난다. 다 지은 지도에 돌린다(다시 돌려도 겹치지 않는다).

    python3 tools/maps/first_sight.py [지도…]"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapely.geometry import Point, box  # noqa: E402
from shapely.ops import unary_union  # noqa: E402

import scenery  # noqa: E402
from scenery import berth, shape, turn  # noqa: E402

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data')
EMBER, SMALL, RUNE = [3.0, 5.0, 20.0, 'ember'], [1.4, 3.0, 11.0, 'ember'], [1.6, 4.0, 14.0, 'rune']      # [높이, 밝기, 범위, 빛깔(, 앞으로)]
HUNG = {'gl_streetlamp': [1.9, 5.0, 20.0, 'ember', .5], 'hm_lamp': [3.3, 5.0, 18.0, 'ember', .7], 'hd_lamppost': [2.7, 4.0, 14.0, 'ember', .5], 'ash_brazier': [1.9, 4.5, 16.0, 'ember'], 'lv_torch': [2.2, 3.0, 11.0, 'ember']}     # 등갓 속에 빛을 두면 갓 그림자가 화면을 가른다 → 갓 밖에

WIDE = {'crate': .9, 'barrel': .75, 'wd_crystal': 1.3, 'wd_leak': 2.5, 'dirt_heap': 4.0, 'cn_salt': 2.75, 'cn_vein': 2.3, 'glow_shrooms': 1.75, 'gl_low': 1.4}     # 크기를 지정해 쓰는 것
FLAME = {'ash_brazier': [1.0, .9, 1.4], 'lv_torch': [1.55, .22, .55], 'em_fire': [.18, .5, .8]}                              # 불꽃: 높이, 굵기, 키

LITTER = ('lw_', 'curb_stones', 'rubble', 'rb_', 'cn_rubble', 'hm_shard', 'gl_low', 'cg_low', 'wd_mossbed', 'wd_fern', 'wd_sapling', 'cb_', 'glow_shrooms', 'stones')

# 화면 아래쪽 반에 놓는 낮은 것(내 앞을 가리지 않게 무릎 아래만). 앞말로 고른다
FRONT = {'glim_': ('gl_shoes', 'gl_snuffed'), 'chain_': ('cn_dig', 'sacks'), 'cog_': ('cg_parts', 'traveler_pack'), 'hama_': ('hm_packs', 'traveler_pack'), 'wood_': ('st_trough', 'wd_leak'), 'seal_': ('sl_sleep', 'gl_shoes'), 'tomb_': ('tb_coffin', 'crypt_candles'),
         'cathedral_': ('hr_m_pews', 'traveler_pack'), 'cistern_': ('cs_plates', 'cs_raft'), 'foundry_': ('cg_parts', 'fy_mold'), 'aqueduct_': ('hr_a_basin', 'traveler_pack'), 'rift_04': ('ec_husks', 'ec_eggs'), 'rift_03': ('em_table', 'traveler_pack'), 'dungeon_02': ('mk_skip', 'traveler_pack')}

# 지도: {들머리: [(모델, 화면 오른쪽 m, 화면 아래 m, 돌림, 빛)]}. 들머리 '' = 첫 자리, 아니면 그리로 들어오는 '지도/표식'
SIGHT = {
    # 묻힌 외곽 도시: 승강로를 기다리던 줄과, 마지막까지 켜 둔 등
    'glim_01': {'': [('gl_streetlamp', -5.5, -7.5, 0, EMBER), ('gl_fallen', -11.5, -5.5, 12), ('eg_queue', 9.5, -6.5, 80), ('gl_wagon', 11.5, -1.0, -14), ('crate', 7.6, -3.4, 20), ('sacks', -7.8, -2.4, 0), ('gl_shoes', -5.6, -4.6, 0), ('lantern', 6.4, -5.6, 0, SMALL)]},
    'glim_02': {'': [('gl_hut', -10.0, -7.0, 8), ('gl_streetlamp', 5.6, -8.4, 0, EMBER), ('gl_ladder', 10.6, -6.0, 0), ('gl_mushbed', -8.4, -1.4, 0)]},
    'glim_03': {'': [('gl_wagon', -9.6, -5.4, 16), ('gl_roll', 7.8, -5.2, -20), ('gl_streetlamp', -3.8, -8.8, 0, EMBER), ('gl_signal', 11.4, -8.0, -10), ('weapon_rack', 9.8, -1.6, 20), ('gl_wagon_empty', -12.0, .8, 60)],
                'fort_01/back': [('gl_signal', -8.6, -7.0, 10), ('gl_names', 9.0, -7.4, 0), ('lv_torch', 5.6, -5.4, 0, SMALL)]},
    'glim_04': {'': [('gl_shoes', -5.6, -5.0, 0), ('gl_shoes', -7.4, -4.4, 10), ('gl_shoes', -9.2, -5.2, -6), ('gl_streetlamp', 6.4, -8.2, 0), ('gl_snuffed', 8.6, -3.8, 20), ('kp_roof', -10.6, -9.4, 0), ('gl_snuffed', -4.8, -9.6, 0), ('lantern', 5.4, -5.4, 0, SMALL)]},
    'glim_05': {'': [('gl_mushbed', -7.4, -4.6, 0), ('gl_mushbed', -8.6, -7.6, 0), ('gl_hut', 9.2, -7.8, -8), ('glow_shrooms', -5.2, -7.0, 0, RUNE), ('barrel', 6.6, -5.0, 0), ('gl_fallen', -12.4, -11.0, 0), ('gl_mushbed', 9.6, -2.0, 10)]},
    'glim_06': {'': [('gl_conduits', -9.8, -8.0, 0), ('gl_boat', 7.6, -4.4, 30), ('gl_fallen', 11.0, -9.4, -10), ('gl_low', -7.0, -3.0, 40)],
                'cog_01/road_up': [('gl_conduits', 9.0, -8.6, 0), ('gl_fallen', -10.4, -6.6, 14), ('gl_wagon_empty', 7.6, -2.8, 40), ('gl_streetlamp', -4.6, -9.4, 0, EMBER), ('crate', 5.8, -5.2, 30)],
                'aqueduct_01/back': [('gl_boat', -7.6, -4.2, -30), ('gl_conduits', 9.8, -9.0, 0), ('gl_streetlamp', -5.4, -8.6, 0, EMBER)]},
    # 룬 대성당
    'cathedral_04': {'glim_01/lift_up': [('ms_rib', -9.2, -6.8, 0), ('ms_rib', 9.2, -6.8, 180), ('hr_m_fallen', 10.4, -1.6, -16), ('lantern', -5.4, -5.2, 0, SMALL), ('traveler_pack', -6.4, -3.2, 40)]},
    'cathedral_02': {'cathedral_01/up_tower': [('ms_bellrope', -7.6, -6.4, 0), ('ms_smallbell', 7.4, -4.4, -16), ('lantern', 5.0, -5.6, 0, SMALL)]},
    # 사슬 황무지: 끊어진 줄을 맨 자리마다 사람이 다른 이유로 붙어 있다
    'chain_01': {'': [('cn_anchor', -9.2, -6.6, 0), ('cn_windpole', 7.2, -8.0, 0), ('cn_hut', 15.9, -0.9, -12), ('cn_winch', -6.0, -3.2, 20), ('sacks', 11.0, 0.2, 0), ('cn_bigchain', -11.0, -1.0, -20)],
                 'chain_03/new_rope_back': [('cn_winch', -7.0, -4.4, 10), ('cn_windpole', 7.4, -7.4, 0), ('cn_hut', 10.6, -4.8, -10)]},
    'chain_02': {'': [('cn_vein', -7.4, -5.2, 20), ('cn_dig', 7.4, -4.6, 0), ('cn_dig', 9.6, -5.8, 14), ('cn_winch', 10.8, -2.0, -30), ('nm_t_stone', -9.4, -7.8, 0), ('mk_board', 5.6, -8.4, 0)]},
    'chain_03': {'': [('cn_pipe', -11.0, -6.6, 8), ('cn_vein', 8.0, -5.0, -14), ('cn_stack', 10.6, -8.6, 0), ('cn_anchor', 5.0, -10.2, 0), ('cn_dig', -6.2, -2.8, 0)],
                 'chain_01/new_rope': [('cn_winch', 6.6, -4.4, -10), ('cn_windpole', -7.0, -7.6, 0), ('sacks', 7.6, -1.8, 0)]},
    'chain_04': {'': [('cn_stall', -8.0, -5.0, 10), ('cn_prices', 6.6, -7.6, 0), ('cn_cage', 10.0, -4.4, 0), ('lv_wagon', -11.4, -8.6, 24), ('lv_torch', -4.8, -7.4, 0, SMALL), ('crate', -5.6, -3.4, 14)]},
    'chain_05': {'': [('cn_bigchain', -9.6, -5.6, -12), ('cn_house', 10.4, -9.0, 0), ('lv_standard', 5.4, -7.4, 0), ('lv_torch', -4.6, -7.8, 0, SMALL), ('lv_cases', 7.6, -3.2, 20), ('cn_anchor', -11.6, -10.4, 0)]},
    'chain_06': {'': [('cn_windpole', -7.4, -6.2, 0), ('cn_windpole', 5.6, -9.4, 14), ('cn_salt', 7.8, -3.6, 0), ('cn_salt', 10.4, -5.2, 40), ('cn_stack', -11.2, -8.6, 0), ('st_windbreak', 11.4, -.8, 0)]},
    'chain_07': {'': [('cn_prices', -7.6, -6.4, 0), ('lv_wagon', 9.2, -5.4, -20), ('lv_torch', -4.4, -7.8, 0, SMALL), ('cn_stall', -11.0, -3.0, 14)]},
    # 고대 룬 기관 홀
    'cog_01': {'': [('cg_tent', -8.6, -5.6, 14), ('cg_pylon', 10.4, -9.0, 0), ('lantern', -5.8, -5.4, 0, SMALL), ('cg_parts', 7.6, -3.6, 0)],
               'glim_06/road_down': [('cg_pylon', -9.6, -8.0, 0), ('cg_arm', 8.8, -5.4, -20), ('cg_parts', -6.6, -3.4, 10), ('cg_belt', 9.6, -9.6, 0), ('lantern', 5.4, -4.6, 0, SMALL), ('traveler_pack', 6.6, -3.2, 30)]},
    'cog_02': {'': [('cg_frame', -9.4, -7.4, 0), ('cg_arm', 8.6, -5.4, -14), ('cg_belt', 10.0, -9.8, 0), ('lantern', -5.4, -5.0, 0, SMALL)]},
    'cog_03': {'': [('cg_finger', -9.4, -5.0, 16), ('cg_frame', 9.8, -8.6, 0), ('fy_mold', 9.4, -2.6, -10), ('cg_parts', -6.2, -8.4, 0)],
               'foundry_01/back': [('fy_mold', -7.8, -5.4, 10), ('fy_hand', 9.0, -6.0, -14), ('cg_frame', -11.0, -9.8, 0), ('lv_torch', 5.2, -7.6, 0, SMALL)]},
    'cog_04': {'': [('cg_pylon', -9.0, -7.6, 0), ('cg_belt', 9.8, -6.0, 0), ('cg_arm', 8.2, -9.8, 10), ('cg_parts', -6.4, -3.0, 0), ('lantern', 5.4, -4.4, 0, SMALL)]},
    'cog_05': {'': [('cg_frostpipe', -8.4, -5.4, 0), ('cs_plates', 8.2, -7.0, 0), ('cg_frostpipe', 10.4, -2.6, 24), ('cg_pylon', -11.0, -9.8, 0), ('cs_raft', 5.8, -3.6, 0)],
               'cistern_01/back': [('cg_frostpipe', -8.6, -6.0, 10), ('cs_plug', 7.2, -4.6, 0), ('cs_plates', 10.0, -8.2, 0)]},
    'cog_06': {'': [('cg_horn', -8.4, -6.0, 0), ('cg_horn', 8.4, -7.4, 0), ('cg_reason', 10.2, -2.6, -14), ('ash_huddle', -6.4, -3.2, 150)],
               'tomb_01/back': [('ms_tomb', -7.6, -5.0, 0), ('tb_coffin', 7.8, -3.8, 10), ('cg_horn', 9.4, -8.4, 0), ('ash_brazier', -4.8, -8.0, 0, EMBER)]},
    # 무너진 나라의 터: 떠난 사람들이 남긴 줄
    'hama_01': {'': [('hm_well', -8.8, -5.6, 0), ('hm_packs', 6.6, -4.2, 10), ('hm_packs', 8.8, -4.8, 0), ('hm_lamp', 5.4, -8.6, 0, EMBER), ('st_handcart', -7.0, -1.6, 30), ('hm_school', 11.0, -9.4, 0)]},
    'hama_02': {'': [('hm_crowntent', 9.4, -6.2, 0), ('hm_standard', 5.4, -8.2, 0), ('hm_panes', -8.6, -6.4, 0), ('lv_cases', 7.4, -2.4, 14), ('lv_torch', -4.8, -7.6, 0, SMALL), ('barrel', -6.6, -3.0, 0)]},
    'hama_03': {'': [('hm_standard', -5.4, -7.6, 0), ('lv_shields', -8.6, -4.6, 0), ('hm_ration', 9.8, -6.8, 0)]},
    'hama_04': {'': [('hm_lamp', -6.6, -6.8, 14), ('hm_panes', 8.4, -6.0, 0), ('hm_packs', 6.4, -2.8, 0), ('st_handcart', -9.4, -2.6, -20)]},
    'hama_05': {'': [('hm_school', -9.4, -7.0, 0), ('hm_well', 9.6, -5.6, 0)]},
    'hama_06': {'': [('hm_bell', -8.8, -5.4, 0), ('hm_packs', 6.8, -4.2, 0), ('hm_lamp', 5.6, -8.4, 0, EMBER), ('hm_lamp', -5.6, -8.4, 0), ('hm_packs', 9.2, -4.6, 0), ('hm_standard', 11.0, -8.0, 0)]},
    'hama_07': {'': [('hd_lamppost', -5.8, -7.2, 0), ('hd_lampbed', 8.8, -5.2, -10), ('hm_panes', -9.8, -4.4, 0), ('hd_lamppost', 5.8, -8.4, 0, EMBER), ('st_pallet', 7.8, -1.8, 0), ('hm_school', -11.4, -9.8, 0)]},
    'hama_08': {'': [('hm_kiln', -9.0, -6.6, 0), ('hm_panes', 7.4, -5.6, 0), ('hm_panes', 10.6, -5.6, 0), ('hm_hoist', 9.6, -10.4, 0), ('crate', -5.8, -3.6, 20), ('hm_lamp', -4.8, -9.2, 0, EMBER)]},
    'hama_09': {'': [('hm_hoist', 9.4, -7.0, 0), ('hm_packs', -7.0, -4.0, 0), ('hm_bell', -9.8, -7.4, 0), ('lv_torch', 5.2, -5.6, 0, SMALL)]},
    'hama_10': {'': [('hm_packs', -5.8, -4.4, 0), ('hm_packs', -8.2, -4.4, 0), ('hm_packs', -10.6, -4.4, 0), ('hm_packs', -7.0, -6.6, 0), ('hm_packs', -9.4, -6.6, 0), ('hm_lamp', 5.6, -7.4, 0, EMBER), ('hm_standard', 9.8, -8.4, 0), ('st_handcart', 8.4, -3.0, -16)]},
    'hanui_hold': {'': [('hd_lamppost', -5.6, -6.6, 0, EMBER), ('hd_lampbed', -9.4, -4.8, 8), ('st_oilstand', 8.6, -5.2, 0), ('st_wares', 10.8, -2.2, 0), ('hd_lamppost', 5.6, -8.2, 0)]},
    # 빛 결정 숲
    'wood_01': {'': [('wd_rootarch', -10.0, -7.4, 0), ('wd_crystal', 8.0, -5.6, 0, RUNE)]},
    'wood_05': {'': [('wd_pen', -8.8, -5.4, 0), ('wd_bridle', 7.0, -5.0, 0), ('wd_weave', 10.4, -7.6, 80), ('wd_crystal', -5.4, -9.0, 0, RUNE), ('st_trough', -6.0, -2.4, 0)]},
    'wood_06': {'': [('wd_rootarch', -9.6, -7.0, 0), ('wd_leak', 6.8, -4.6, 0), ('wd_crystal', 9.0, -7.6, 0, RUNE), ('wd_fallen', 11.0, -2.0, 70)]},
    # 잿빛 들판과 외성 보루
    'ash_03': {'': [('fd_mirror', -8.0, -5.4, 0), ('st_windbreak', 8.4, -6.2, 0), ('fd_watchpit', 7.0, -2.6, 0)]},
    'ash_04': {'': [('st_lamptower_b', -10.0, -6.2, 0), ('st_handcart', 7.4, -3.8, 20), ('st_sorter', 9.4, -7.4, 0), ('lantern', 5.2, -6.2, 0, SMALL), ('sacks', -6.4, -3.0, 0)]},
    'ash_05': {'dungeon_01/back': [('grave_marker', 6.6, -4.4, 0), ('nm_gravestone', -7.2, -5.4, 0), ('nm_gravestone', 8.8, -5.8, 0), ('ab_lamppost', -5.0, -8.0, 0, EMBER)]},
    'ash_06': {'under_01/up_dig': [('mk_props', -9.0, -5.8, 0), ('dirt_heap', 7.4, -4.4, 0), ('st_handcart', 9.6, -7.0, 20), ('lantern', -5.6, -5.0, 0, SMALL), ('nm_h_shovel', 6.0, -2.6, 0)]},
    'ash_07': {'under_01/up_hole': [('traveler_pack', -5.6, -4.0, 30), ('st_windbreak', -8.8, -6.0, 0), ('lantern', 5.6, -5.0, 0, SMALL), ('sacks', 7.2, -3.6, 0), ('tr_snap', 10.4, -8.0, 0)]},
    'ash_09': {'': [('fd_rack', -7.8, -4.8, 0), ('fd_mirror', 8.2, -6.0, 0), ('st_windbreak', 10.6, -2.4, 0)]},
    'bulwark_01': {'bulwark_02/leap_yard': [('bw_cover_a', -7.4, -4.8, 0), ('lv_standard', 5.6, -7.4, 0), ('lv_cases', 8.2, -4.0, 14), ('lv_torch', -5.0, -7.6, 0, SMALL)],
                   '': [('lv_wagon', 9.6, -6.0, -16), ('bw_cover_b', -8.4, -5.2, 0)]},
    'bulwark_02': {'': [('bw_cover_b', -7.8, -5.0, 0), ('lv_shields', 7.8, -5.4, 0), ('lv_torch', 5.0, -7.4, 0, SMALL)],
                   'bulwark_top/back': [('lv_shields', -7.6, -5.0, 0), ('lv_torch', 5.2, -6.6, 0, SMALL)]},
    'bulwark_03': {'': [('lv_cases', -7.4, -4.4, 0), ('weapon_rack', 7.2, -5.6, 0)]},
    'bulwark_top': {'': [('bw_cover_c', -6.8, -5.0, 0), ('lv_torch', 5.0, -6.0, 0, SMALL), ('traveler_pack', 6.4, -3.4, 30)]},
    # 던전
    'dungeon_02_f2': {'': [('mk_props', -8.4, -6.0, 0), ('mk_skip', 7.0, -4.4, 0), ('mk_crib', 9.4, -7.4, 0), ('lantern', -5.2, -5.0, 0, SMALL)]},
    'dungeon_03': {'': [('wk_rack', -9.0, -6.6, 0), ('wk_line', 8.4, -4.6, 0)]},
    'dungeon_03_f2': {'': [('wk_rack', -8.8, -6.4, 0), ('wk_rig', 9.4, -7.0, 0), ('wk_line', -8.4, -2.4, 0)]},
    'fort_01': {'': [('gl_signal', -8.8, -7.0, 0), ('gl_names', 9.4, -7.6, 0), ('lv_torch', 5.4, -6.0, 0, SMALL)]},
    'foundry_01': {'': [('fy_mold', -8.0, -5.6, 0), ('fy_furnace', 11.4, -9.6, 0), ('ash_brazier', -5.0, -8.4, 0, EMBER)]},
    'cistern_01': {'': [('hr_c_tank', -9.4, -7.6, 0), ('cs_plug', 7.4, -4.8, 0), ('hr_c_ice', 10.0, -8.6, 0), ('cg_frostpipe', -8.4, -2.4, 14), ('ash_brazier', 5.0, -7.2, 0, EMBER)]},
    'aqueduct_01': {'': [('hr_a_arch', -9.4, -7.8, 0), ('hr_a_basin', 9.2, -6.0, 0), ('kp_pipes', 10.6, -10.6, 0), ('lantern', -5.0, -5.0, 0, SMALL)],
                    'rift_04/back': [('hr_a_arch', 9.4, -7.8, 0), ('ec_eggs', -7.2, -4.8, 0), ('ec_husks', 7.0, -3.0, 0), ('lantern', -5.0, -6.4, 0, SMALL)]},
    'tomb_01': {'': [('tb_pillar', -6.6, -6.4, 0), ('tb_pillar', 6.6, -6.4, 0), ('hr_t_tier', -11.6, -9.4, 0), ('tb_open', 9.8, -3.0, 14), ('tb_coffin', -9.4, -2.8, -8), ('ash_brazier', -4.6, -9.4, 0, EMBER), ('ash_brazier', 4.6, -9.4, 0)]},
    'cathedral_01': {'cathedral_02/back': [('ms_bellrope', 8.0, -6.4, 0), ('hr_m_pews', -9.4, -4.6, 0), ('lantern', 5.0, -4.8, 0, SMALL)]},
    'shrine_01': {'': [('ash_kneel', 6.6, -4.2, 0), ('ash_kneel', 8.6, -5.2, 10), ('hr_s_lamps', -9.0, -7.4, 0), ('gl_snuffed', -5.8, -3.4, 0)]},
    'under_01': {'': [('mk_props', -8.8, -6.0, 0), ('st_handcart', 7.6, -4.0, 20), ('lantern', 5.2, -5.6, 0, SMALL)],
                 'dungeon_02/back': [('mk_skip', 8.0, -4.6, 0), ('mk_crib', -8.6, -6.0, 0), ('lantern', -5.2, -4.8, 0, SMALL)]},
    # 작은 심연
    'rift_01': {'': [('rf_survey', 6.6, -4.6, 0), ('traveler_pack', 7.8, -2.4, 30), ('lantern', 5.2, -6.4, 0, SMALL), ('rf_fin_a', -9.4, -7.0, 0)]},
    'rift_02': {'': [('rc_eaten', -7.6, -5.0, 0), ('rc_bell', 8.8, -6.8, 0), ('rc_crust', 6.6, -2.6, 0)]},
    'rift_03': {'': [('em_signs', -7.6, -5.0, 0), ('em_upside', 9.6, -7.6, 0), ('lantern', 5.2, -5.0, 0, SMALL)]},
    'rift_03_f4': {'': [('em_table', -7.0, -4.4, 0), ('em_signs', 7.8, -5.4, 0)]},
    'rift_03_f2': {'': [('em_upside', -9.6, -7.6, 0), ('em_signs', 7.4, -6.0, 0), ('em_table', 9.2, -3.0, 20), ('lantern', -5.2, -5.6, 0, SMALL)]},
    'rift_03_f3': {'': [('em_signs', -7.6, -4.6, 0), ('em_table', 7.6, -3.4, 0)]},
    'rift_04': {'': [('ec_husks', -7.0, -4.4, 0), ('ec_eggs', 7.6, -5.0, 0), ('ec_name', 9.8, -8.4, 0)]},
    'rift_04_f2': {'': [('ec_name', -8.4, -6.6, 0), ('ec_eggs', 7.4, -4.4, 0), ('ec_eggs', 9.4, -6.2, 60), ('ec_spears', 10.6, -2.0, 0), ('ec_husks', -6.6, -2.6, 0), ('lantern', 5.0, -6.6, 0, SMALL)]},
    'rift_04_f3': {'': [('ec_eggs', -7.8, -5.0, 0), ('ec_name', 8.8, -7.4, 0), ('ec_husks', 6.8, -3.0, 0)]},
    'rift_04_f4': {'': [('ec_husks', -7.0, -4.0, 0), ('ec_eggs', 8.4, -5.8, 30), ('ec_spears', -10.0, -7.0, 0)]},
    # 봉인된 하강로: 문까지 못 간 사람들이 신을 벗어 놓고 들머리에서부터 누웠다
    'seal_01': {'': [('sl_sleep', -8.6, -3.6, 0), ('sl_sleep', -10.0, -6.8, 4), ('sl_sleep', 9.0, -4.8, -4), ('sl_sleep', 10.2, -8.0, 0), ('sl_sleep', 8.6, .4, 6), ('gl_streetlamp', -5.4, -8.8, 0, EMBER), ('gl_shoes', -5.4, -3.4, 0), ('gl_shoes', 5.6, -4.8, 8), ('gl_shoes', 5.8, -7.8, 0), ('ec_spears', 6.2, -10.6, 0)]},
}


def _entry(m, key, maps=None):
    if not key:
        return m['spawn']
    frm, mark = key.split('/')
    if maps:
        return next(k['arrive'] for o in maps if o['id'] == frm for k in o['markers'] if k['id'] == mark)
    with open(os.path.join(DATA, 'maps', frm + '.json'), encoding='utf-8') as f:
        return next(k['arrive'] for k in json.load(f)['markers'] if k['id'] == mark)


def put(m, prop, maps=None):
    plan = SIGHT.get(m['id'])
    if not plan:
        return
    with open(os.path.join(DATA, 'footprints.json'), encoding='utf-8') as f:
        feet = json.load(f)
    m['props'] = [p for p in m['props'] if not p.get('sight')]

    def foot(model, x, y, deg, grow=.25):
        """물건 하나가 화면 자리 (x, y)에서 차지하는 땅."""
        s = feet.get(model, {}).get('s') or [[-.7, -.7, .7, .7]]
        a = math.radians(-(45 + deg))
        return unary_union([box(*b) for b in s]).convex_hull.buffer(grow), a

    def ground(model, at, deg):
        from shapely import affinity
        g, a = foot(model, 0, 0, deg)
        return affinity.translate(affinity.rotate(g, math.degrees(a), origin=(0, 0)), at[0], at[1])
    walk = unary_union([shape(a) for a in m['areas']]).buffer(.05)
    low = [(p, ground(p['m'], p['at'], p.get('yaw', 45) - 45)) for p in m['props'] if p['m'].startswith(LITTER) and 'after' not in p]      # 자리를 내주는 부스러기
    gone = {id(p) for p, _ in low}
    solid = [shape(b) for b in m['blocks']] + [ground(p['m'], p['at'], p.get('yaw', 45) - 45) for p in m['props'] if p['m'] in feet and p['m'] != 'npc' and id(p) not in gone]
    gone = set()
    keep = [Point(k['at']).buffer(min(berth(k), 6.0)) for k in m['markers']] + [Point(q['at']).buffer(1.6) for q in m['props'] if q['m'] == 'npc']
    n = miss = 0
    front = next((v for k, v in FRONT.items() if m['id'].startswith(k)), ())
    for key, scene in plan.items():
        scene = scene + [(one, x, y, 25 * i) for i, (one, x, y) in enumerate(zip(front, (-8.5, 7.5), (3.5, 5.0)))]
        c = _entry(m, key, maps)
        near = Point(c).buffer(26)
        shut = unary_union([g for g in solid + keep if g.intersects(near)] + [Point(c).buffer(4.5)])
        lane = near.intersection(walk).difference(unary_union([g for g in solid if g.intersects(near)])).buffer(-scenery.GAP / 2)
        cut = sum(q.area for q in getattr(lane, 'geoms', [lane]) if q.distance(Point(c)) > .1)
        for model, x, y, deg, *lit in scene:
            if model not in feet:
                raise RuntimeError('첫 장면에 없는 모델 ' + model)
            # 적은 자리가 벽이면 화면 안에서 가장 가까운 빈자리로. 들머리가 땅끝이면 장면이 걸을 수 있는 쪽으로 옮겨 앉는다
            tall = feet[model].get('y', 1.0) > 1.6
            spots = sorted(((x + i * 1.2, y + j * 1.2) for i in range(-20, 21) for j in range(-15, 16)), key=lambda q: math.dist(q, (x, y)))
            for sx, sy in spots:
                if abs(sx) > 13.5 or not -12.0 < sy < (-1.0 if tall else 6.5):
                    continue
                dx, dy = turn(sx, sy, 0)
                at = (round(c[0] + dx, 2), round(c[1] + dy, 2))
                g = ground(model, at, deg)
                if not walk.contains(g) or shut.intersects(g):
                    continue
                left = lane.difference(g.buffer(scenery.GAP / 2))
                if sum(q.area for q in getattr(left, 'geoms', [left]) if q.distance(Point(c)) > .1) > cut + 12.0:          # 길이 끊기면 놓지 않는다
                    continue
                m['props'].append(prop(model, at, (45 + deg) % 360, sight=1, **({'glow': HUNG.get(model, lit[0])} if lit else {}), **({'blaze': FLAME[model]} if lit and model in FLAME else {}),
                                       **({'w': WIDE[model]} if model in WIDE else {})))
                lane, shut, n = left, shut.union(g), n + 1
                gone |= {id(p) for p, q in low if q.intersects(g)}
                break
            else:
                miss += 1
    m['props'] = [p for p in m['props'] if id(p) not in gone]
    print('  첫 장면 %s: %d개 놓음%s' % (m['id'], n, ', 못 놓음 %d' % miss if miss else ''))


def main():
    from build_maps import prop
    for i in sys.argv[1:] or sorted(SIGHT):
        path = os.path.join(DATA, 'maps', i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        put(m, prop)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
