"""보루·수도원의 휑한 방(12-25). 「제 물건」 하나와 기둥 몇 개뿐이라 방 이름을 지우면 어디인지 알 수 없던 곳에, 그 방에서 하던 일의 살림을 놓는다.

자리는 화면으로 본 방의 테두리 안 비율(-1~1, 오른쪽·아래가 +)로 적고 가장 가까운 빈자리에 앉힌다. 'w'를 붙이면 벽에 등을 대고 방 안을 본다.
다른 방의 「제 물건」(own_room.py)은 쓰지 않는다. 길이 끊기는 자리는 버린다. 다 지은 지도에 돌린다(다시 돌려도 겹치지 않는다).

    python3 tools/maps/room_sets.py [지도…]"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shapely.geometry import Point  # noqa: E402
from shapely.ops import nearest_points, unary_union  # noqa: E402

import room_heaps  # noqa: E402
import scenery  # noqa: E402
from first_sight import FLAME, HUNG, LITTER, WIDE  # noqa: E402
from last_room import _ground  # noqa: E402
from scenery import berth, shape, turn  # noqa: E402

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data')
REACH = 26                  # 적은 자리에서 이만큼까지 찾는다(1.1m 칸). 담을 따라 휜 방은 테두리 가운데가 방 밖이다
HEAP_REACH = 3              # 무더기의 물건은 제 무더기를 떠나지 않는다. 3.3m 안에 못 놓으면 뺀다

# 지도 → 구역 → [(물건, 가로, 세로, 돌리기 또는 'w'[, 불])]
SETS = {
    'bulwark_01': {
        # 문은 밖으로 밀려 부서졌다: 안에서 버틴 짐과 방패
        'b2': [('bw_cover_a', -.3, .1, 10), ('bw_cover_b', .35, .1, -12), ('crate', -.5, .4, 20), ('sacks', .5, .45, 0), ('lv_shields', 0, -.5, 'w'), ('rb_brick', -.2, .6, 0), ('lw_b_shields', .2, -.1, 40)],
        # 말은 다 끌려갔고 칸막이와 여물, 두고 간 수레만
        'b4': [('hay_rot', -.6, -.3, 20), ('sacks', -.3, -.6, 'w'), ('barrel', .5, -.6, 'w'), ('ab_partition', .1, -.4, 'w'), ('lv_wagon', .5, .2, 25), ('st_trough', -.1, .4, 0), ('garden_rows', .7, .5, 0), ('lw_b_drum', .2, .7, 0)],
        # 두 줄 침상 사이의 살림. 마지막 밤에 침상 하나로 문을 막았다
        'b5': [('ab_wickrack', -.7, -.4, 'w'), ('lv_cases', -.2, -.5, 'w'), ('ab_shelf', .3, -.6, 'w'), ('lw_b_wickbox', .1, .2, 20), ('ab_hearth', .6, -.4, 'w'), ('sacks', -.5, .4, 0), ('crypt_candles', 0, 0, 0)],
        # 구호소: 눕힐 자리와 씻는 물, 태운 천
        'b7': [('ab_bed', -.4, -.3, 90), ('ab_bed', -.1, -.5, 90), ('ab_shelf', .3, -.6, 'w'), ('kp_basin', .3, .1, 0), ('lw_h_awning', -.5, .2, 0), ('ash_brazier', .1, .3, 0, 1), ('lw_b_wickbox', .5, .3, 0), ('nm_w_bedding', -.2, .3, 20)],
        # 무기고: 비어 가는 시렁, 바닥에 쏟아진 살
        'b8': [('lv_spears', -.5, -.3, 0), ('lv_spears', .5, -.4, 0), ('lv_cases', -.2, -.6, 'w'), ('lv_shields', .2, -.6, 'w'), ('nm_c_arrows', .1, .1, 30), ('nm_c_arrows', -.3, .3, 80), ('lw_b_shields', .4, .3, 0), ('crate', -.6, .1, 0), ('lw_b_drum', .6, .1, 0), ('weapon_rack', -.25, -.25, 0), ('weapon_rack', 0, -.25, 0), ('weapon_rack', .25, -.25, 0), ('weapon_rack', -.25, .15, 0), ('weapon_rack', .05, .15, 0), ('lw_b_shields', .15, 0, 20), ('lw_b_shields', -.15, -.05, 70), ('lw_b_shields', .35, .1, 40), ('lv_shields', -.4, 0, 0), ('lv_cases', .3, .35, 15), ('lw_m_rods', 0, .3, 30)],
        # 문서고: 태우다 만 문서 더미
        'b9': [('ab_lectern', -.1, 0, 0), ('ab_desk', .3, -.3, 'w'), ('crate', -.3, .3, 15), ('crypt_candles', .2, .2, 0), ('sacks', .4, .5, 0), ('ash_brazier', -.2, .15, 0, 1)],
        # 고철 야적장: 달아 보고 쌓은 더미
        'b10': [('lw_m_plates', -.2, -.4, 0), ('lw_m_plates', .1, -.1, 40), ('lw_m_casing', .3, .2, 0), ('cg_parts', -.1, .3, 20), ('lw_m_rods', 0, .1, 0), ('lv_wagon', .2, -.5, 20), ('lw_b_shields', -.3, .5, 0), ('lv_spears', .4, -.2, 0), ('crate', .1, .6, 0), ('lv_cases', -.3, .1, 10), ('lw_m_plates', -.1, .7, 70)],
        'b11': [('bw_cover_b', -.4, -.2, 0), ('lw_b_shields', .1, 0, 20), ('lw_b_shields', -.2, .3, 60), ('lw_b_shields', .4, .3, 0), ('lv_standard', 0, -.5, 0), ('lv_standard', -.5, .2, 0)],
        # 뜯긴 담: 돌을 빼 간 비계와 나르던 수레
        'b12': [('scaffold', -.5, -.3, 0), ('lv_wagon', -.2, .1, 20), ('rubble_b', .1, -.2, 0), ('rubble_b', -.6, .1, 40), ('st_pallet', 0, .3, 0), ('rb_brick', .3, 0, 0), ('rb_brick', -.3, -.1, 30), ('bw_cover_c', .5, .2, 0), ('mk_winch', .3, -.3, 0), ('lantern', -.1, 0, 0), ('crate', .4, .4, 20)],
        'b13': [('garden_rows', -.3, -.3, 0), ('field_dead', .3, .1, 0), ('sacks', .4, -.3, 0), ('barrel', -.5, .2, 0), ('st_handcart', .1, .4, 20), ('st_trough', -.2, .5, 0), ('hay_rot', .5, .5, 0)],
    },
    'bulwark_02': {
        'u0': [('crate', -.4, -.2, 'w'), ('lv_spears', .3, -.4, 0), ('sacks', .3, .3, 0), ('lw_b_wickbox', -.2, .4, 0)],
        # 담 위 길: 자리마다 지키던 사람의 것
        'u1': [('lv_shields', -.6, 0, 'w'), ('lv_cases', -.3, 0, 'w'), ('sacks', 0, 0, 'w'), ('lv_spears', .2, 0, 0), ('lw_b_drum', .4, 0, 0), ('ash_brazier', -.45, .1, 0, 1), ('lv_shields', .6, 0, 'w'), ('lw_b_shields', .1, .1, 0)],
        'u2': [('rubble_b', -.4, -.2, 0), ('scaffold', .4, -.4, 0), ('lv_spears', .1, -.2, 0), ('rb_brick', .1, .3, 0), ('lv_cases', -.3, .3, 0), ('lw_b_shields', .3, .2, 0)],
        # 성문 위: 떨어뜨릴 돌과 끓일 솥
        'u3': [('rubble_b', -.3, -.3, 0), ('rubble_b', .1, 0, 50), ('ash_brazier', -.1, -.1, 0, 1), ('kp_pots', .3, .2, 'w'), ('sacks', .5, .4, 0), ('lv_spears', -.5, -.4, 0), ('lw_b_drum', .4, .1, 0)],
        'u4': [('lv_spears', 0, -.5, 0), ('lv_cases', 0, -.2, 'w'), ('lv_shields', .1, .2, 'w'), ('sacks', 0, .4, 0), ('nm_c_arrows', -.1, 0, 0), ('lw_b_wickbox', .1, .6, 0), ('ash_brazier', .1, -.35, 0, 1)],
        # 신호 봉화: 땔감과 한 번도 안 켠 까닭
        'u5': [('firewood', -.3, -.2, 0), ('firewood', -.4, .1, 30), ('barrel', .4, -.3, 0), ('camp_tent', .4, .3, -20), ('lv_shields', -.1, -.6, 'w'), ('lv_cases', .1, .5, 0), ('lw_b_drum', -.2, .4, 0)],
        # 명령을 쥔 방
        'u6': [('ab_desk', .2, -.4, 'w'), ('lv_standard', -.3, -.5, 0), ('lv_standard', .4, -.3, 0), ('lv_cases', -.4, .2, 0), ('crypt_candles', .1, 0, 0), ('ab_lectern', -.1, -.1, 0)],
        # 위 마당: 점호를 서던 바닥, 가장자리에 천막과 무기
        'u7': [('lv_tent', -.5, -.3, 15), ('lv_tent', .5, -.3, -15), ('weapon_rack', 0, -.7, 'w'), ('weapon_rack', -.25, -.6, 'w'), ('lv_spears', .3, -.55, 0), ('fire_pit', -.3, 0, 0, 1), ('log_bench', -.35, .12, 20), ('lv_cases', .5, .1, 0), ('lw_b_drum', .2, .4, 0), ('sacks', -.5, .3, 0), ('crate', .55, .3, 20), ('lv_shields', .3, .6, 0), ('lw_b_shields', -.1, .3, 0), ('rb_brick', -.2, .6, 0)],
        'u8': [('bw_cover_a', 0, -.4, 'w'), ('lv_shields', 0, 0, 'w'), ('lv_spears', 0, .3, 0), ('lv_torch', 0, -.15, 0, 1), ('sacks', .1, .5, 0), ('lw_b_wickbox', -.1, .15, 0)],
        # 교대조 막사: 침상 사이 궤와 화덕
        'u9': [('ab_hearth', 0, -.5, 'w'), ('lv_cases', -.3, -.3, 'w'), ('lv_cases', .3, -.3, 'w'), ('ab_table', 0, 0, 0), ('ab_shelf', -.5, 0, 'w'), ('nm_w_bedding', .2, .2, 30), ('nm_w_bedding', -.2, .3, 80), ('sacks', .5, .1, 0), ('lw_b_wickbox', .1, .4, 0), ('crypt_candles', .05, .1, 0), ('ab_bed', .4, .4, 0)],
        # 지붕 꺼진 홀: 내려앉은 들보와 잔칫상
        'u10': [('ab_table', -.2, -.1, 0), ('ab_table', .2, .1, 0), ('ruin_beam', 0, .2, 30), ('ruin_beam', -.3, .4, -20), ('rubble_b', .3, -.3, 0), ('rubble_b', -.4, .1, 40), ('rb_brick', .1, -.2, 0), ('rb_brick', .3, .4, 60), ('ab_hearth', 0, -.6, 'w'), ('lv_standard', -.3, -.5, 0), ('lv_standard', .3, -.5, 0), ('barrel', .5, 0, 0)],
        'u11': [('scaffold', -.2, -.3, 0), ('rubble_b', .2, -.4, 0), ('rb_brick', 0, .1, 0), ('crate', -.2, .3, 0), ('lv_spears', .2, .2, 0), ('ruin_beam', 0, -.1, 40), ('lw_b_shields', .1, .5, 0)],
    },
    'bulwark_03': {
        'i0': [('crate', .2, -.2, 'w'), ('sacks', -.3, .2, 0), ('conduit_frag', .2, .3, 0)],
        'i2': [('mk_props', -.2, -.3, 0), ('rubble_b', .2, -.2, 0), ('st_pail', 0, .2, 0), ('rb_brick', .1, .4, 0), ('lantern', -.3, .1, 0), ('lw_m_slag', .3, .3, 0)],
        # 태엽 고치던 방
        'i3': [('ab_desk', 0, -.4, 'w'), ('cg_parts', -.2, .1, 20), ('lw_m_rods', .2, .2, 0), ('crate', .4, 0, 0), ('lw_m_casing', -.3, .4, 0), ('crypt_candles', .1, 0, 0)],
        # 첫 나팔의 방: 바람을 모으던 관
        'i4': [('conduit_frag', -.2, .1, 0), ('conduit_frag', .3, .3, 60), ('ab_lectern', 0, 0, 0), ('lw_m_plates', .3, -.3, 'w'), ('kp_valve', -.4, -.2, 'w'), ('crypt_candles', -.1, .15, 0)],
        'i5': [('cg_parts', .4, .4, 20), ('lw_m_casing', -.5, .3, 0), ('lw_m_rods', .1, .6, 0), ('great_conduit', 0, -.8, 'w'), ('kp_valve', .6, -.2, 'w'), ('kp_valve', -.6, -.2, 'w'), ('lw_m_feed', -.2, .5, 0), ('lw_m_plates', .55, .1, 0)],
    },
    'monastery_01': {
        # 무너진 담길: 담을 넘다 두고 간 짐과 들어 올리던 돌
        'm2': [('st_brickrow', -.3, .1, 10), ('nm_h_shovel', .2, .3, 30), ('st_pail', -.1, .4, 0), ('lw_g_planks', .35, -.1, 40), ('rb_slab', 0, -.3, 0)],
        # 곳간과 부엌: 설거지하다 만 통과 매달아 말리던 채반
        'm5': [('lw_f_jars', -.4, .2, 0), ('lw_a_dishes', .1, .1, 0), ('st_pail', .3, .3, 0), ('lw_f_creel', -.2, -.4, 'w'), ('kp_pots', .4, -.4, 'w'), ('lw_f_burst', -.1, .5, 20), ('lw_a_stool', .25, .05, 40)],
        # 식당: 상마다 엎힌 걸상과 그릇. 먹다 말고 일어섰다
        'm6': [('lw_a_stool', -.3, .1, 0), ('lw_a_stool', .1, .25, 70), ('lw_a_stool', .35, -.05, 130), ('lw_a_dishes', -.1, -.1, 0), ('lw_a_dishes', .25, .4, 60), ('lw_a_dishes', -.4, .4, 20), ('lw_f_jars', .5, .2, 0), ('st_pail', -.55, -.1, 0)],
        # 등불 언덕: 등을 닦고 심지를 갈던 자리
        'm18': [('ab_wickrack', -.3, -.2, 0), ('kp_wicks', .1, .1, 0), ('lw_a_stool', -.15, 0, 40), ('st_pail', .2, .3, 0), ('nm_w_tools', -.4, .3, 0), ('kp_wicks', .45, -.1, 30), ('st_oilstand', -.05, .5, 0), ('lw_b_wickbox', .35, .4, 0)],
        # 원장의 집: 태우려고 꺼내 놓은 장부
        'm19': [('ledger_stone', .1, .2, 0), ('ab_urns', -.4, .1, 0), ('lw_a_stool', 0, 0, 30), ('lw_a_dishes', .35, .3, 0), ('st_pail', -.2, .4, 0), ('nm_w_bedding', -.3, -.2, 20)],
        'm13': [('ab_urns', -.2, .2, 0), ('ab_urns', .2, -.1, 0), ('ab_niche', 0, -.6, 'w'), ('sarcophagus', .2, .3, 90), ('crypt_candles', -.1, -.2, 0)],
        'm15': [('sacks', -.4, -.2, 0), ('barrel', .3, -.4, 'w'), ('hay_rot', .4, .3, 0), ('ab_table', 0, 0, 0), ('crate', -.2, .4, 0), ('lw_f_jars', .15, .25, 0), ('lw_f_jars', -.35, .15, 60), ('lw_f_burst', -.15, -.3, 0), ('lw_f_creel', .5, 0, 0), ('st_pail', .05, .5, 0), ('lw_a_stool', .2, -.15, 0)],
        # 계단밭: 갈다 만 이랑
        'm16': [('garden_rows', -.1, -.4, 0), ('garden_rows', .1, 0, 0), ('st_handcart', -.2, .3, 20), ('sacks', .3, .3, 0), ('field_dead', 0, .5, 0), ('st_trough', .2, -.6, 0)],
    },
    'monastery_02': {
        't1': [('ab_wickrack', -.3, -.4, 'w'), ('barrel', .4, 0, 'w'), ('crypt_candles', .1, .3, 0), ('sacks', -.3, .3, 0)],
        # 바깥 난간: 등을 지키던 사람의 자리
        't2': [('ab_wickrack', -.6, -.3, 'w'), ('ash_kneel', .4, -.5, 0), ('crate', -.7, .1, 'w'), ('ab_lamppost', 0, -.8, 0), ('ab_lamppost', .7, -.1, 0), ('barrel', .7, .2, 'w'), ('ab_drift', -.4, .5, 0), ('sacks', .3, .7, 'w')],
        't3': [('ruin_beam', -.1, 0, 0), ('rb_brick', .2, 0, 0), ('lw_g_planks', -.3, .1, 30), ('ab_lamppost', .4, -.2, 0), ('rubble_b', -.5, 0, 0), ('nm_w_tools', .1, .3, 0), ('lw_m_cable', -.1, -.3, 0)],
    },
    'monastery_03': {
        's1': [('lw_f_jars', .3, .3, 0), ('st_pail', -.1, .2, 0), ('ab_urns', .2, .1, 'w'), ('ab_shelf', 0, -.4, 'w'), ('sacks', -.3, .2, 'w'), ('ab_drift', .1, .4, 0)],
        # 재 빚는 방: 체와 물, 말리는 상
        's3': [('ab_table', .1, .1, 0), ('ab_urnrack', 0, -.5, 'w'), ('ab_urns', -.3, .3, 'w'), ('kp_basin', .3, .4, 0), ('sacks', -.2, -.2, 'w'), ('ab_drift', .2, -.2, 0)],
        's4': [('sacks', -.2, .1, 'w'), ('barrel', .2, -.2, 'w'), ('crate', 0, .3, 0), ('ab_urns', .3, .3, 'w'), ('hay_rot', -.4, -.1, 'w'), ('lw_f_burst', -.1, .2, 40), ('lw_f_jars', .35, .05, 80)],
        's5': [('ab_lectern', 0, 0, 0), ('crypt_candles', .2, .1, 0), ('ab_drift', -.1, .4, 0)],
        's6': [('ab_urns', .2, .2, 'w'), ('rubble_b', -.3, .1, 'w'), ('ab_drift', .4, 0, 0), ('ab_niche', 0, -.5, 'w'), ('barrel', -.4, -.1, 'w')],
    },
    'fort_01': {
        # 첫 짐이 지나는 길·방패 닦는 회랑
        'f2': [('lv_cases', -.4, -.2, 'w'), ('sacks', .1, -.1, 'w'), ('lw_b_wickbox', .4, .1, 0), ('gl_wagon_empty', -.2, .2, 0), ('lv_shields', .3, -.3, 'w'), ('lw_b_drum', -.1, .1, 0)],
        # 부엌: 식지 않은 화덕과 긴 상, 삼백 명 몫의 솥
        'f5': [('kp_pots', -.3, -.4, 'w'), ('kp_pots', .3, -.5, 'w'), ('st_stove', 0, -.5, 'w', 1), ('st_longtable', .1, .1, 0), ('sacks', -.5, 0, 'w'), ('barrel', .5, -.2, 'w'), ('lw_a_dishes', -.15, .2, 0), ('st_pail', .25, -.15, 0), ('kp_basin', -.3, .3, 0), ('lw_a_stool', .1, .3, 30), ('lw_a_stool', .35, .1, 0), ('lw_f_jars', -.45, .2, 0), ('lw_f_burst', .45, .3, 0), ('lw_f_creel', -.1, .45, 0), ('lw_a_dishes', .3, .4, 50)],
        'f6': [('lv_shields', -.4, -.1, 'w'), ('lv_shields', .1, .1, 'w'), ('kp_basin', 0, 0, 0), ('lw_b_shields', .2, .1, 0), ('lw_b_shields', -.2, -.1, 40), ('kp_wicks', .4, .2, 'w'), ('lv_spears', -.6, -.2, 0), ('crate', .5, .4, 0), ('st_pail', .05, .05, 0)],
    },
    'hanui_hold': {
        # 성채로 오르는 길: 오르다 쉬는 자리
        'h0': [('st_handcart', -.3, .1, 20), ('lw_f_creel', .1, .3, 0), ('lw_h_bollards', .4, -.1, 0), ('st_pail', -.1, .4, 0)],
        # 곳간: 됫박으로 나누는 곡식과 물단지
        'h7': [('lw_f_jars', -.3, .3, 0), ('lw_f_creel', .3, .3, 0), ('lw_f_jars', .1, -.3, 60), ('st_pail', .4, 0, 0)],
    },
    'dungeon_01': {
        'c9s': [('grave_mound', -.3, .2, 0), ('ab_urns', .3, -.2, 'w'), ('lw_t_shroud', -.1, -.3, 20), ('ledger_stone', .2, .3, 0), ('rb_brick', -.45, -.1, 0), ('gl_shoes', .05, .1, 0)],
    },
    'dungeon_01_f2': {
        # 문지기의 둥근 방: 지키다 앉은 자리 둘레로 못 들인 이들의 것
        'd13': [('gl_shoes', -.4, .3, 0), ('ab_urns', .45, -.3, 0), ('ledger_stone', -.5, -.2, 20), ('ab_urns', -.35, -.5, 0), ('lw_t_shroud', .5, .3, 30), ('rb_brick', .3, .5, 0), ('ledger_stone', .15, -.6, 60)],
    },
    'dungeon_02': {
        # 쉼터 칸: 밥 먹고 눕던 자리
        'm5': [('nm_w_bedding', -.3, .3, 0), ('nm_w_bedding', -.1, .45, 10), ('mr_helm', .1, .2, 0), ('mr_pick', .3, .3, 40), ('lw_a_dishes', 0, -.2, 0), ('lw_f_creel', -.4, .1, 0), ('st_pail', .4, -.1, 0)],
        # 갱구: 드나들며 갈아 쥐던 연장
        'm1': [('mr_pick', -.2, .1, 0), ('mr_helm', -.1, .25, 40), ('lw_m_cable', .3, .2, 0), ('nm_h_shovel', .1, .4, 20), ('mr_keg', -.4, .3, 0), ('mk_plate', .4, -.1, 0)],
    },
    'dungeon_02_f2': {
        'n2': [('nm_w_bedding', -.2, .2, 0), ('mr_helm', .1, .1, 0), ('mr_pick', .3, .3, 0), ('lw_a_dishes', -.05, .4, 0), ('mk_tally', .3, -.4, 'w'), ('st_pail', -.35, .05, 0)],
    },
    'dungeon_03_f2': {
        # 꺼진 회로실: 덮개를 열고 들여다보던 자리
        'h12': [('lw_m_plates', -.2, .1, 0), ('nm_w_tools', 0, .25, 0), ('lw_m_cable', .3, .1, 0), ('lw_m_rods', -.4, .3, 40), ('lw_a_stool', .1, .05, 0), ('lw_m_feed', .2, .4, 10), ('lw_m_casing', .45, -.1, 0)],
        # 공방장 방 앞: 만나 주기를 기다리던 이들
        'h14': [('lw_a_stool', -.2, .1, 0), ('lw_a_stool', .1, .3, 60), ('lw_a_dishes', -.05, .3, 0), ('nm_w_bedding', .35, .2, 0), ('lw_f_creel', .2, -.1, 0), ('nm_w_tools', -.4, .2, 0)],
    },
    # 균열·대성당·묘역·저수조에서 넓이에 견줘 가장 성기던 곳(12-25에 셈)
    'rift_04_f2': {
        # 알집: 가운데 알더미를 둘러 갉아 낸 껍질 고리, 바깥으로 갈수록 빈 허물
        'o9': [('ec_eggs', -.1, -.2, 0), ('ec_eggs', .12, -.1, 60), ('ec_eggs', -.2, .15, 130), ('ec_eggs', .25, .2, 200), ('ec_eggs', 0, .3, 20), ('ec_hive', -.4, -.4, 0), ('ec_hive', .4, -.45, 30), ('ec_husks', -.45, .1, 0), ('ec_husks', .45, 0, 70), ('ec_husks', .1, -.5, 140), ('ec_husks', -.1, .55, 0), ('lw_e_comb', -.3, -.1, 0), ('lw_e_comb', .3, .4, 50), ('lw_e_gnaw', -.55, -.15, 0), ('lw_e_gnaw', .55, .25, 90), ('lw_e_legs', .05, .08, 30), ('lw_e_legs', -.35, .4, 100), ('lw_e_silt', .2, -.3, 0), ('ec_pack', .6, -.2, 20), ('ec_spears', .55, -.3, 0)],
    },
    'rift_03_f3': {
        # 하늬재의 창: 창 앞에 줄 선 식탁과 의자, 밥상은 차려졌고 사람은 없다
        'e13': [('em_table', -.2, -.15, 0), ('em_table', .1, -.2, 0), ('em_table', .35, .1, 20), ('em_bread', -.1, .1, 0), ('em_window', -.4, -.4, 0), ('em_window', .3, -.45, 0), ('em_signs', .5, -.2, 0), ('em_fire', 0, .15, 0, 1), ('em_upside', -.5, .15, 30), ('lw_a_dishes', -.25, 0, 0), ('lw_a_dishes', .15, 0, 60), ('lw_a_stool', -.05, -.05, 0), ('lw_a_stool', .25, -.05, 90), ('lw_a_stool', .4, .25, 20), ('lw_a_bricks', -.35, .35, 0), ('lw_a_bricks', .1, .45, 70), ('em_swallow', .55, .35, 0), ('er_melt', -.55, -.15, 0)],
    },
    'rift_03_f2': {
        # 문짝 없는 집: 떼어 낸 문짝 대신 살림이 길로 나와 있다
        'e11': [('em_table', -.3, -.1, 0), ('em_table', .3, .15, 30), ('lw_a_stool', -.22, 0, 0), ('lw_a_stool', .22, .1, 40), ('lw_a_dishes', -.35, 0, 0), ('lw_a_dishes', .4, .25, 0), ('em_window', .1, -.4, 0), ('em_window', -.45, -.35, 0), ('em_signs', .05, 0, 0), ('em_upside', .5, -.25, 0), ('lw_a_bricks', -.1, .3, 0), ('lw_a_bricks', .15, -.15, 50), ('em_bread', -.05, -.2, 0), ('em_house', -.55, .2, 0), ('er_round', .6, .35, 0), ('lw_e_silt', 0, .45, 0)],
        # 창백한 무리의 불가: 빼앗은 문짝과 살림을 태우는 자리
        'e12': [('em_fire', -.3, .2, 0, 1), ('em_fire', .35, -.2, 0, 1), ('ec_spears', .2, .1, 0), ('ec_pack', -.15, -.15, 20), ('ec_pack', .4, .1, 100), ('lw_a_stool', .05, .1, 0), ('lw_a_stool', -.1, .15, 60), ('lw_a_stool', .12, -.1, 120), ('ec_husks', -.45, -.2, 0), ('em_table', .5, .35, 40), ('lw_a_bricks', -.35, .4, 0), ('ash_crawl', .25, .35, 0), ('lw_a_dishes', 0, -.3, 0), ('ec_name', -.55, .05, 0)],
    },
    'cathedral_02': {
        # 큰 종 아래: 떨어진 종을 향해 줄지은 긴 의자, 종 줄은 끊겨 똬리를 틀었다
        't5': [('ms_bench', -.35, .15, 0), ('ms_bench', -.1, .2, 0), ('ms_bench', .15, .2, 0), ('ms_bench', .4, .15, 0), ('ms_bench', -.3, .4, 8), ('ms_bench', .05, .45, -6), ('ms_bellrope', -.2, -.15, 0), ('ms_bellrope', .25, -.1, 60), ('ms_smallbell', -.45, -.2, 0), ('ms_smallbell', .45, -.25, 30), ('ms_smallbell', .3, .05, 0), ('ms_winch', .6, -.1, 0), ('ms_lampstore', -.6, .05, 0), ('ms_names', -.1, -.55, 'w'), ('ms_deadrune', .5, -.5, 'w'), ('rubble_b', .1, -.2, 0), ('rb_brick', -.15, .05, 0), ('rb_brick', .35, .35, 40)],
    },
    'tomb_01': {
        # 백성의 관을 지키는 병사들이 서는 자리: 가운데는 싸울 바닥으로 비우고 버섯 두둑이 빙 두른다
        't3': [('big_shroom_a', -.378, -.456, 0), ('gl_mushbed', -.316, -.47, 0), ('gl_mushbed', -.24, -.449, 0), ('glow_shrooms', -.21, -.336, 60), ('glow_shrooms', -.412, -.344, 200),
               ('big_shroom_b', -.199, -.267, 40), ('gl_mushbed', -.406, -.241, 0), ('glow_shrooms', -.272, -.19, 110)],
        # 아이들 칸: 작은 관 사이에 두고 간 그릇과 신, 문은 어른이 막아섰다
        't8': [('tb_child', -.3, -.2, 0), ('tb_child', -.1, -.25, 0), ('tb_child', .12, -.2, 0), ('tb_child', .32, -.1, 10), ('tb_child', -.2, .15, 0), ('tb_child', .2, .2, -8), ('lw_t_shroud', 0, 0, 30), ('lw_t_shroud', -.35, .3, 100), ('lw_t_cracked', .4, .25, 0), ('gl_shoes', -.05, .1, 0), ('gl_shoes', .28, .05, 60), ('crypt_candles', -.18, -.05, 0), ('crypt_candles', .05, .28, 0), ('ab_urns', .45, -.3, 0), ('ab_urnrack', -.5, -.35, 'w'), ('tb_seats', .55, .1, 0), ('ash_kneel', .02, -.4, 0)],
        # 갈라진 바닥: 아래로 빠진 관과 급히 덧댄 널, 줄로 건너던 자국
        't14': [('tb_open', -.2, -.1, 20), ('tb_open', .3, .1, -30), ('tb_coffin', .1, -.3, 50), ('lw_t_cracked', 0, 0, 0), ('lw_t_cracked', -.3, .3, 70), ('lw_t_cracked', .4, -.2, 140), ('hr_t_fallen', -.45, .05, 0), ('lw_t_tools', .15, .25, 0), ('lw_g_planks', -.05, .15, 20), ('lw_g_planks', .2, -.05, 80), ('lw_t_shroud', .45, .3, 0), ('rubble_b', -.35, -.3, 0), ('lantern', .05, .1, 0)],
    },
    'cistern_01': {
        # 미끄러운 물길: 얼어붙은 물마개와 미끄러지며 놓친 짐
        'c3': [('cs_plug', -.3, -.2, 0), ('cs_plug', .35, .1, 40), ('lw_w_valve', 0, -.4, 'w'), ('lw_w_valve', .5, -.3, 'w'), ('cg_frostpipe', -.5, .1, 'w'), ('hr_c_ice', .15, -.15, 0), ('hr_c_ice', -.15, .3, 60), ('lw_w_net', .1, .15, 0), ('lw_w_net', -.4, .4, 80), ('lw_i_burst', .25, .35, 0), ('cs_hand', -.1, -.1, 20), ('lw_w_yoke', .4, .4, 0), ('nm_h_oar', .05, .3, 50), ('cs_well', .6, .2, 0)],
        # 배수 미끄럼길: 물이 빠지다 얼어 층이 진 바닥, 벽에는 마개 바퀴
        'c10': [('lw_w_valve', -.4, -.4, 'w'), ('lw_w_valve', .2, -.5, 'w'), ('cs_growth', -.2, .1, 0), ('cs_growth', .3, .2, 90), ('cs_growth', .05, -.2, 40), ('hr_c_fins', .5, -.1, 0), ('cs_plates', -.1, .35, 0), ('cs_plates', .4, .4, 60), ('lw_w_net', -.35, .25, 0), ('lw_w_yoke', .1, .1, 0), ('cs_hand', -.5, 0, 0), ('nm_h_oar', .25, 0, 20), ('lw_i_burst', -.25, -.15, 0)],
    },
    'rift_02_f2': {
        # 결정 숲 빈터: 밑동만 남기고 베어 간 결정, 두고 간 연장
        'e16': [('rc_blades', -.4, -.3, 0), ('rc_blades', .4, -.3, 60), ('rc_shell', -.2, .3, 0), ('rc_crust', .25, .3, 40), ('rc_eaten', .5, .1, 0), ('rc_eaten', -.5, .1, 90), ('rc_columns', -.1, -.55, 0), ('rc_geode', .15, -.5, 0), ('mr_pick', .1, .1, 0), ('mr_helm', -.05, .2, 40), ('mk_plate', .3, 0, 20), ('rb_shale', -.3, 0, 0), ('rb_shale', .2, .45, 70)],
    },
    'rift_01_f2': {
        # 균열의 심장: 재러 온 사람들의 기구가 심장 쪽으로 빨려 기울었다
        's16': [('rf_twist_wall', -.5, -.35, 0), ('rf_twist_wall', .5, -.4, 0), ('rf_fin_b', -.3, -.55, 0), ('rf_fin_b', .35, -.55, 0), ('rf_survey', .3, .2, 30), ('rf_ear', -.45, .15, 0), ('rf_hung', .1, -.6, 0), ('rb_shale', -.15, .25, 0), ('rb_shale', .2, -.15, 60), ('rb_slab', .4, .4, 0), ('rb_slab', -.35, .4, 80), ('rt_shard', .55, .05, 0), ('rt_shard', -.2, -.25, 40), ('lw_m_cable', 0, .35, 0)],
    },
}


# 넓은 균열의 방은 하나씩 흩으면 여전히 비어 보인다: 한 무더기로 모인 것을 여러 자리에. (지도, 구역) → ([(물건, 오른쪽 m, 아래 m, 돌리기)], [(가로, 세로 비율)])
HEAPS = {
    # 알밭: 알 여럿이 엉겨 붙고 둘레에 갉은 껍질과 다리
    ('rift_04_f2', 'o9'): ([('ec_eggs', 0, 0, 0), ('ec_eggs', 2.9, .6, 80), ('ec_eggs', -1.2, 2.6, 200), ('ec_eggs', 1.8, 3.0, 140), ('ec_husks', -4.2, 1.0, 0), ('ec_husks', 4.6, 3.4, 60), ('lw_e_comb', -3.0, -1.8, 20), ('lw_e_legs', 3.6, -2.4, 0), ('lw_e_gnaw', -4.4, 4.6, 40), ('lw_e_silt', .6, 5.6, 0), ('ec_husks', .4, -4.0, 120)],
                           [(0, -.02), (-.3, -.35), (.32, -.3), (-.42, .2), (.4, .25), (0, .5), (0, -.6), (-.6, -.1), (.62, -.05)]),
    # 하늬재의 창: 창가마다 차려진 밥상
    ('rift_03_f3', 'e13'): ([('em_table', 0, 0, 0), ('lw_a_stool', 1.9, .5, 60), ('lw_a_stool', -1.9, .3, 200), ('lw_a_dishes', .6, 2.4, 0), ('em_window', -3.4, -3.2, 0), ('lw_a_bricks', 3.8, -1.6, 20), ('lw_h_tiles', -3.4, 3.0, 0), ('gl_shoes', 3.0, 3.4, 40)],
                            [(-.35, -.3), (.05, -.4), (.4, -.25), (-.5, .1), (.5, .2), (-.15, .35), (.2, .5)]),
    # 문짝 없는 집: 집집이 길에 내놓은 살림
    ('rift_03_f2', 'e11'): ([('em_bread', 0, -1.2, 0), ('lw_a_stool', 1.6, 1.0, 30), ('lw_a_dishes', -1.4, 1.4, 0), ('em_table', 4.0, .6, 60), ('lw_a_bricks', -4.0, 0, 0), ('lw_h_tiles', 1.0, 3.6, 0), ('nm_w_bedding', -3.2, 3.6, 20)],
                            [(-.4, -.35), (0, -.3), (.4, -.4), (-.5, .15), (.45, .1), (-.1, .4), (.3, .5)]),
    # 창백한 무리의 불가: 뜯어 온 것을 쌓아 둔 자리
    ('rift_03_f2', 'e12'): ([('ec_pack', 0, 0, 0), ('ec_husks', 3.0, 1.2, 40), ('lw_a_stool', -2.2, 1.0, 0), ('lw_a_bricks', 1.2, 3.6, 0), ('nm_w_bedding', -2.6, 3.4, 60), ('lw_e_legs', 3.8, -2.0, 0), ('ash_crawl', -4.6, -.8, 30)],
                            [(-.35, -.25), (.15, -.35), (.45, -.05), (-.45, .25), (.1, .4)]),
}


TILT = (0.0, .35, -.3, .6, -.55)       # 무더기를 조금씩 돌려 앉힌다(라디안). 크게 돌리면 화면에서 뒷모습이 보인다


def maps():
    return sorted(set(SETS) | {i for i, _ in room_heaps.ROOMS})


def put(m, prop):
    plan = SETS.get(m['id'], {})
    if m['id'] not in maps():
        return
    with open(os.path.join(DATA, 'footprints.json'), encoding='utf-8') as f:
        feet = json.load(f)
    m['props'] = [p for p in m['props'] if not p.get('fill')]
    for p in m['props']:                                                   # 도면이 놓은 불가에도 진짜 불꽃을 올린다
        if p['m'] == 'em_fire':
            p.setdefault('blaze', FLAME['em_fire'])
    shapes = {a['id']: shape(a) for a in m['areas']}
    walk = unary_union(list(shapes.values())).buffer(.05)
    low = [(p, _ground(feet, p['m'], p['at'], p.get('yaw', 45))) for p in m['props'] if p['m'].startswith(LITTER) and 'after' not in p]
    lows = {id(p) for p, _ in low}
    solid = [shape(b) for b in m['blocks']] + [_ground(feet, p['m'], p['at'], p.get('yaw', 45)) for p in m['props'] if p['m'] in feet and p['m'] != 'npc' and id(p) not in lows]
    keep = [Point(k['at']).buffer(min(berth(k), 5.0)) for k in m['markers'] if k.get('at')] + [Point(q['at']).buffer(1.6) for q in m['props'] if q['m'] == 'npc'] + [Point(m['spawn']).buffer(5.0)]
    n, miss, gone = 0, [], set()
    for z in m['zones']:
        scene = plan.get(z['id'], ())
        heaps = room_heaps.ROOMS.get((m['id'], z['id']))
        if not scene and not heaps:
            continue
        room = unary_union([shapes[i] for i in z['areas'] if i in shapes])
        ring = [((x - y) * .7071, (x + y) * .7071) for q in getattr(room, 'geoms', [room]) for x, y in q.exterior.coords]
        x0, x1, y0, y1 = min(p[0] for p in ring), max(p[0] for p in ring), min(p[1] for p in ring), max(p[1] for p in ring)
        near = room.buffer(14)
        shut = unary_union([g for g in solid + keep if g.intersects(near)])
        open_ = near.intersection(walk).difference(unary_union([g for g in solid if g.intersects(near)])).buffer(-scenery.GAP / 2)
        parts = len([q for q in getattr(open_, 'geoms', [open_]) if q.area > 6])
        inner = room.buffer(-.2)
        mid, half = ((x0 + x1) / 2, (y0 + y1) / 2), ((x1 - x0) / 2, (y1 - y0) / 2)
        spread = [(model, mid[0] + fx * half[0], mid[1] + fy * half[1], deg, lit) for model, fx, fy, deg, *lit in scene]
        heap, at = HEAPS.get((m['id'], z['id']), ((), ()))
        for i, (fx, fy) in enumerate(at):                                   # 무더기마다 돌려서 같은 모양이 되풀이되지 않게
            c, s = math.cos(i * 1.9), math.sin(i * 1.9)
            spread += [(model, mid[0] + fx * half[0] + dx * c - dy * s, mid[1] + fy * half[1] + dx * s + dy * c, (deg + i * 109) % 360, ()) for model, dx, dy, deg in heap[i % 2:] + heap[:i % 2]]
        for i, (px, py) in enumerate(room_heaps.spots(room, solid + keep) if heaps else ()):      # 넓은 방의 무더기: 가장 빈 자리부터 돌아가며
            hx, hy, c, s, tilt = (px - py) * .7071, (px + py) * .7071, math.cos(TILT[i % 5]), math.sin(TILT[i % 5]), math.degrees(TILT[i % 5])
            spread += [(model, hx + dx * c - dy * s, hy + dx * s + dy * c, deg - tilt, None) for model, dx, dy, deg in heaps[i % len(heaps)]]
        for model, sx, sy, deg, lit in spread:
            if model not in feet and model not in ('kp_pallet',):
                raise RuntimeError('방 살림에 없는 모델 ' + model)
            spots, reach = [], REACH if lit is not None else HEAP_REACH
            for i in range(-reach, reach + 1):
                for j in range(-reach, reach + 1):
                    q = turn(sx + i * 1.1, sy + j * 1.1, 0)
                    d = math.hypot(i, j) * 1.1
                    if inner.contains(Point(q)):
                        spots.append((d + (walk.boundary.distance(Point(q)) * 1.6 if deg == 'w' else 0), q))
            for _, q in sorted(spots):
                yaw = 45 + (deg if deg != 'w' else 0)
                if deg == 'w':                                              # 가장 가까운 벽을 등진다. 카메라 쪽 벽이면 놓지 않는다(뒷모습만 보인다)
                    b = nearest_points(walk.boundary, Point(q))[0]
                    away = (q[0] - b.x, q[1] - b.y)
                    if away[0] + away[1] < -.2 * math.hypot(*away):
                        continue
                    yaw = math.degrees(math.atan2(*away))
                at, yaw = (round(q[0], 2), round(q[1], 2)), round(yaw % 360, 1)
                g = _ground(feet, model, at, yaw)
                if not walk.contains(g) or shut.intersects(g):
                    continue
                left = open_
                if feet[model].get('s'):
                    left = open_.difference(g.buffer(scenery.GAP / 2))
                    if len([t for t in getattr(left, 'geoms', [left]) if t.area > 6]) > parts:          # 방이 둘로 갈리면 놓지 않는다
                        continue
                m['props'].append(prop(model, at, yaw, fill=1, **({'glow': HUNG.get(model, [1.2, 4.0, 14.0, 'ember'])} if lit else {}), **({'blaze': FLAME[model]} if lit and model in FLAME else {}), **({'w': WIDE[model]} if model in WIDE else {})))
                open_, shut, n = left, shut.union(g), n + 1
                solid.append(g)
                gone |= {id(p) for p, b in low if b.intersects(g)}
                break
            else:
                miss.append(z['id'] + '/' + model)
    m['props'] = [p for p in m['props'] if id(p) not in gone]
    print('  방 살림 %s: %d개 놓음%s' % (m['id'], n, ', 못 놓음 ' + ' '.join(miss) if miss else ''))


def main():
    from build_maps import prop
    for i in sys.argv[1:] or maps():
        path = os.path.join(DATA, 'maps', i + '.json')
        with open(path, encoding='utf-8') as f:
            m = json.load(f)
        put(m, prop)
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
