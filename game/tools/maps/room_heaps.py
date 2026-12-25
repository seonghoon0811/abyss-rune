"""넓은 지하 방의 무더기(g1.3.781). 방 하나가 5천~1만 8천 ㎡인데 물건은 120㎡에 하나뿐이라, 하나씩 흩어 놓으면 어디까지 걸어도 빈 바닥이었다.
그 방에서 하던 일을 대여섯 개가 모인 한 무더기로 적어 두고, 지금 가장 비어 있는 자리부터 채운다(room_sets.py가 부른다).

무더기 = [(물건, 오른쪽 m, 아래 m, 돌리기)]. 자리마다 다음 무더기를 돌려 앉히므로 같은 모양이 이어지지 않는다.
한 방에 큰 물건(키 2m 넘는 것)은 무더기마다 하나까지만: 화면을 가린다. 빛나는 것은 넣지 않는다."""
import math

from shapely.geometry import Point

CLEAR = 4.5                 # 무더기 가운데에서 가장 가까운 선 물건까지
APART = 12.0                # 무더기끼리. 그 사이로 무리 하나가 싸울 바닥이 남는다
EACH = 420.0                # 무더기 하나가 맡는 넓이(㎡). 한 화면이 900㎡쯤이라 어디에 서도 두 무더기는 보인다

# (지도, 구역) → 무더기들
ROOMS = {
    # ── 얼음 저수조: 얼어붙기 전까지 물을 다스리던 일 ──
    # 캐 내려오던 갱도가 얼었다. 관을 갈려고 풀어 둔 쇠줄
    ('cistern_01', 'c1'): [[('lw_i_burst', 0, 0, 0), ('lw_m_cable', 3.0, 1.0, 40), ('nm_w_tools', .6, 2.4, 0), ('lw_i_drift', -2.8, 1.4, 0), ('lw_i_drift', 2.2, -2.4, 0)],
                           [('cg_frostpipe', 0, 0, 0), ('lw_i_burst', 2.2, 2.8, 70), ('lw_i_floe', -2.8, 2.4, 0), ('lw_w_valve', -1.0, 3.0, 0)]],
    # 마개를 틀어막던 자리: 물지게와 그물, 떼어 낸 옛 마개
    ('cistern_01', 'c2'): [[('cs_plug', 0, 0, 0), ('lw_w_valve', 2.8, .6, 0), ('lw_w_valve', 2.4, 1.9, 80), ('nm_w_tools', -2.6, 1.2, 0), ('lw_i_floe', -1.0, -3.0, 0), ('lw_w_net', .4, 2.9, 0)],
                           [('lw_w_yoke', 0, 0, 0), ('lw_w_yoke', 1.6, .8, 50), ('st_pail', -1.0, 1.2, 0), ('lw_w_net', -2.4, -.4, 30), ('lw_i_burst', 2.4, -2.2, 0), ('lw_i_drift', -1.6, 3.0, 0)]],
    ('cistern_01', 'c3'): [[('lw_w_net', 0, 0, 0), ('lw_w_yoke', 2.0, .6, 30), ('lw_i_floe', -2.4, .8, 0), ('nm_h_oar', .6, 2.0, 40), ('lw_i_drift', 1.0, -2.4, 0)],
                           [('lw_i_burst', 0, 0, 0), ('lw_i_burst', 3.0, 1.6, 70), ('lw_w_valve', .8, 2.2, 0), ('lw_i_floe', -2.6, 1.8, 40)]],
    # 두 집 아이가 자란 벽: 작은 걸상과 큰 단지, 두고 간 그릇
    ('cistern_01', 'c4'): [[('lw_a_stool', 0, 0, 0), ('lw_a_stool', 1.4, .8, 60), ('lw_a_dishes', -1.2, 1.2, 0), ('lw_f_jars', 2.6, -1.0, 0), ('lw_i_drift', -2.6, -.8, 0), ('nm_w_bedding', .6, 3.0, 20)],
                           [('lw_f_jars', 0, 0, 0), ('lw_w_yoke', 1.8, 1.0, 0), ('st_pail', -1.2, 1.4, 0), ('lw_i_floe', -2.6, -1.0, 0)]],
    # 뗏목을 저어 건너던 물: 노와 짐, 건너다 갇힌 판
    ('cistern_01', 'c5'): [[('cs_raft', 0, 0, 0), ('nm_h_oar', 2.8, .4, 20), ('lw_w_net', 2.6, 1.8, 0), ('lw_i_floe', -3.0, 1.6, 0), ('lw_w_yoke', -1.0, 2.8, 40), ('lw_i_floe', 1.6, -3.0, 80)],
                           [('lw_i_floe', 0, 0, 0), ('lw_i_floe', 2.6, 1.0, 100), ('lw_i_floe', -1.8, 2.4, 200), ('lw_i_drift', 3.4, -1.6, 0), ('nm_h_oar', .4, 2.8, 70), ('st_pail', -2.6, -.6, 0)],
                           [('hr_c_ice', 0, 0, 0), ('nm_h_sawblade', .4, 2.4, 0), ('lw_i_burst', 4.2, 1.8, 0), ('lw_w_net', -3.6, 2.0, 0), ('st_pail', 2.2, 2.4, 0)]],
    # 거인이 얼음을 깨고 나온 바닥: 사방으로 들린 판과 튀어 나간 관
    ('cistern_01', 'c6'): [[('lw_i_floe', 0, 0, 0), ('lw_i_floe', 2.2, 1.4, 60), ('lw_i_floe', -2.0, 1.8, 140), ('lw_i_floe', .4, -2.4, 220), ('lw_i_burst', 4.0, -1.0, 0), ('rb_slab', -3.8, -.8, 0)],
                           [('lw_i_burst', 0, 0, 0), ('lw_m_feed', 1.0, 2.4, 20), ('lw_w_valve', -2.4, .8, 0), ('lw_i_floe', 3.4, 0, 40), ('rb_slab', -1.6, -2.6, 50)]],
    # 식힘 책임이 새기다 만 쇠 장: 못과 정, 식히는 날개를 재던 자리
    ('cistern_01', 'c7'): [[('cs_plates', 0, 0, 0), ('nm_w_tools', 1.0, 1.8, 0), ('lw_a_stool', -1.2, 1.8, 0), ('lw_m_rods', 3.4, .6, 30), ('lw_i_drift', -3.2, .8, 0)],
                           [('ab_desk', 0, 0, 0), ('lw_a_stool', .4, 1.8, 0), ('lw_m_plates', 3.0, .4, 20), ('lw_w_valve', -2.0, 1.4, 0), ('lw_i_drift', -2.4, -1.6, 0)]],
    # 여섯 마개로 물길을 나누던 홀: 마개마다 돌리던 손바퀴와 이어진 관
    ('cistern_01', 'c8'): [[('cs_plug', 0, 0, 0), ('cg_frostpipe', 1.0, 3.8, 0), ('lw_w_valve', 2.8, .4, 40), ('lw_i_floe', -3.0, 1.2, 0), ('lw_i_burst', -3.6, 4.0, 60), ('nm_w_tools', 2.8, -1.6, 0)],
                           [('lw_i_burst', 0, 0, 0), ('lw_m_feed', .6, 2.0, 0), ('lw_m_feed', 4.6, 2.6, 10), ('lw_w_valve', -2.2, .6, 0), ('lw_i_drift', 3.2, -1.2, 0), ('lw_w_yoke', -2.4, 2.8, 0)],
                           [('hr_c_ice', 0, 0, 0), ('nm_h_sawblade', -1.0, 2.4, 0), ('st_handcart', 4.4, 1.6, 20), ('lw_i_floe', 1.6, 2.8, 0), ('lw_i_drift', -4.0, 1.0, 0)]],
    # 얼음을 켜 나르던 곳: 톱과 썰매 대신 쓰던 손수레
    ('cistern_01', 'c9'): [[('hr_c_ice', 0, 0, 0), ('nm_h_sawblade', 0, 2.4, 0), ('st_handcart', 4.4, 1.0, 10), ('lw_i_floe', -3.8, 1.8, 0), ('lw_i_drift', 2.2, -2.8, 0)],
                           [('lw_i_floe', 0, 0, 0), ('lw_i_floe', 2.4, 1.2, 80), ('lw_i_burst', -2.6, 1.4, 0), ('lw_i_drift', .6, -2.6, 0), ('nm_h_sawblade', 1.0, 2.8, 60), ('lw_m_cable', -2.8, -2.0, 0)]],
    ('cistern_01', 'c10'): [[('lw_i_floe', 0, 0, 0), ('lw_w_net', 1.8, 1.4, 0), ('lw_i_burst', -2.8, .8, 40), ('lw_w_valve', .6, -2.0, 0)],
                            [('lw_w_yoke', 0, 0, 0), ('nm_h_oar', 1.4, 1.6, 30), ('lw_i_floe', -2.2, 1.0, 120), ('lw_i_drift', 2.6, -1.0, 0), ('st_pail', -1.0, -1.4, 0)]],
    # 벽 속 스물셋을 보러 오던 이들이 두고 간 것
    ('cistern_01', 'c11'): [[('crypt_candles', 0, 0, 0), ('gl_shoes', .4, 2.2, 0), ('lw_a_dishes', -1.8, .4, 0), ('lw_f_jars', 2.4, -.4, 0), ('lw_i_drift', -2.8, -1.6, 0)],
                            [('nm_w_bedding', 0, 0, 0), ('nm_w_bedding', 2.2, .6, 25), ('lw_a_stool', -1.6, 1.0, 0), ('st_pail', 1.0, 2.2, 0), ('lw_a_dishes', -.6, 2.4, 0), ('lw_i_floe', 3.8, -1.8, 0)],
                            [('ash_kneel', 0, 0, 0), ('crypt_candles', 1.4, .8, 0), ('lw_w_yoke', -1.6, 1.0, 20), ('lw_i_drift', 2.8, -1.4, 0), ('lw_i_burst', -3.0, -1.6, 0)]],
    # 단지기: 물단지를 채워 줄 세우던 우물가
    ('cistern_01', 'c12'): [[('lw_f_jars', 0, 0, 0), ('lw_f_jars', 2.2, .4, 70), ('lw_f_jars', .8, 2.0, 150), ('lw_w_yoke', -1.8, 1.0, 0), ('lw_i_drift', -2.4, -1.4, 0)],
                            [('lw_w_yoke', 0, 0, 0), ('st_pail', 1.2, .8, 0), ('st_pail', 1.8, -.4, 0), ('lw_f_jars', -1.8, .8, 0), ('lw_i_floe', 2.6, 2.0, 0)]],
    # ── 왕실 묘역: 구역마다 묻힌 이가 하던 일 ──
    # 빵 굽는 이들: 관 곁에 밀가루 자루와 반죽하던 상
    ('tomb_01', 't2'): [[('lw_f_burst', 0, 0, 0), ('sacks', 1.8, .4, 0), ('lw_a_dishes', -1.4, 1.0, 0), ('tb_coffin', .4, 3.0, 0), ('lw_f_jars', 2.6, 2.2, 0)],
                        [('st_longtable', 0, 0, 0), ('lw_a_dishes', -.4, 1.6, 30), ('lw_a_stool', 1.4, 1.6, 0), ('lw_f_jars', -2.8, .6, 0), ('lw_f_burst', 3.2, .8, 40)]],
    # 버섯밭지기: 거름과 채반이 무덤까지 따라왔다
    ('tomb_01', 't3'): [[('lw_g_racks', 0, 0, 0), ('lw_g_compost', 2.8, .6, 0), ('nm_h_shovel', 1.2, 2.0, 0), ('lw_f_creel', -1.8, 1.4, 0)],
                        [('lw_g_compost', 0, 0, 0), ('lw_g_compost', 2.4, 1.0, 80), ('lw_f_creel', -1.8, .8, 40), ('lw_t_shroud', .4, 3.2, 0)]],
    # 왕이 손수 덮던 관: 덮을 천과 뚜껑을 옮기던 널
    ('tomb_01', 't4'): [[('lw_t_shroud', 0, 0, 0), ('lw_t_shroud', 0, 2.2, 4), ('lw_t_shroud', 0, 4.4, -3), ('nm_w_bedding', 2.4, 1.0, 0), ('crypt_candles', 2.2, 3.2, 0)],
                        [('tb_open', 0, 0, 0), ('lw_g_planks', 2.6, 1.6, 20), ('nm_w_tools', -1.8, 1.4, 0), ('crypt_candles', .2, 1.9, 0)]],
    # 병사들: 관마다 제 방패와 화살을 앞에 놓고 줄을 맞췄다
    ('tomb_01', 't5'): [[('lw_t_shroud', 0, 0, 0), ('bw_shield', 0, 1.7, 0), ('lw_t_shroud', 3.6, 0, 0), ('nm_c_arrows', 3.4, 1.7, 0), ('lw_t_shroud', -3.6, 0, 0), ('bw_shield', -3.6, 1.7, 0)],
                        [('weapon_rack', 0, 0, 0), ('nm_c_arrows', 1.6, 1.4, 30), ('nm_c_arrows', -1.6, 1.2, 0), ('tb_coffin', .4, 3.0, 0), ('bw_shield', 2.6, -.6, 40)],
                        [('tb_coffin', 0, 0, 0), ('tb_coffin', 0, 2.4, 0), ('tb_coffin', 0, 4.8, 0), ('nm_c_arrows', 2.0, .6, 0), ('bw_shield', 2.0, 2.6, 0), ('nm_c_arrows', 2.0, 4.6, 0)]],
    # 기록고: 읽던 상과 내려놓은 돌 장부
    ('tomb_01', 't6'): [[('ab_desk', 0, 0, 0), ('lw_a_stool', .3, 1.8, 0), ('ledger_stone', 2.6, .6, 20), ('crypt_candles', -1.8, .8, 0), ('ab_urns', -2.6, -.8, 0)],
                        [('ledger_stone', 0, 0, 0), ('ledger_stone', 1.8, 1.2, 50), ('nm_w_tools', -1.4, 1.2, 0), ('lw_g_planks', .4, 3.0, 0)]],
    ('tomb_01', 't7'): [[('ab_lectern', 0, 0, 0), ('ledger_stone', 2.2, .4, 10), ('ledger_stone', 2.6, 2.0, 60), ('crypt_candles', -1.4, 1.0, 0), ('lw_a_stool', .2, 1.8, 0), ('ab_urns', -2.8, -.4, 0)],
                        [('ab_desk', 0, 0, 0), ('lw_a_stool', .3, 1.8, 0), ('ledger_stone', -2.6, .8, 30), ('nm_w_tools', 2.2, 1.0, 0), ('crypt_candles', 2.4, -.6, 0)],
                        [('tb_oaths', 0, 0, 0), ('ledger_stone', .6, 2.2, 0), ('ledger_stone', -1.6, 2.4, 70), ('ledger_stone', 2.8, 2.8, 130), ('crypt_candles', -3.4, 1.0, 0)]],
    ('tomb_01', 't8'): [[('lw_t_shroud', 0, 0, 0), ('gl_shoes', .2, 2.0, 0), ('crypt_candles', 2.2, .6, 0), ('lw_a_dishes', -2.2, 1.0, 0)],
                        [('nm_w_bedding', 0, 0, 0), ('lw_a_stool', 1.8, .6, 0), ('lw_a_dishes', .4, 1.8, 0), ('ab_urns', -2.2, -.2, 0)]],
    # 두 왕비: 무엇이든 한 쌍으로 놓았다
    ('tomb_01', 't9'): [[('ab_shelf', 0, 0, 0), ('crypt_candles', -2.4, 1.0, 0), ('crypt_candles', 2.4, 1.0, 0), ('lw_f_jars', -1.6, 2.6, 0), ('lw_f_jars', 1.6, 2.6, 0)],
                        [('tb_coffin', -1.8, 0, 90), ('tb_coffin', 1.8, 0, 90), ('nm_w_bedding', 0, 2.4, 0), ('crypt_candles', 0, -1.4, 0), ('ab_urns', -3.8, .4, 0), ('ab_urns', 3.8, .4, 0)],
                        [('lw_t_shroud', -1.8, 0, 90), ('lw_t_shroud', 1.8, 0, 90), ('lw_a_dishes', -1.0, 2.4, 0), ('lw_a_dishes', 1.0, 2.4, 0), ('crypt_candles', 0, 0, 0)]],
    # 벽을 메우던 이들: 비계와 돌 나르던 수레
    ('tomb_01', 't10'): [[('scaffold', 0, 0, 0), ('st_brickrow', 3.0, 1.6, 0), ('nm_w_tools', .4, 2.6, 0), ('st_pail', -1.8, 2.2, 0), ('rb_brick', -3.0, .8, 0)],
                         [('st_handcart', 0, 0, 0), ('rb_brick', 2.4, .4, 0), ('st_brickrow', .4, 2.4, 20), ('lw_g_planks', -2.8, 1.2, 40), ('st_pail', 2.0, 2.2, 0)]],
    ('tomb_01', 't11'): [[('ash_kneel', 0, 0, 0), ('crypt_candles', 1.4, .8, 0), ('lw_a_stool', -1.4, 1.0, 0), ('nm_h_shovel', 2.0, 2.0, 0)],
                         [('nm_h_shovel', 0, 0, 0), ('lw_t_shroud', 1.6, 1.6, 20), ('st_pail', -1.4, .8, 0), ('crypt_candles', 3.4, .4, 0)]],
    # 마지막 구역: 아직 이름이 없는 관을 미리 짜던 곳
    ('tomb_01', 't12'): [[('tb_open', 0, 0, 0), ('tb_open', 0, 2.8, 0), ('tb_open', 0, 5.6, 0), ('lw_g_planks', 3.0, 1.0, 30), ('nm_w_tools', 2.4, 3.6, 0)],
                         [('lw_t_tools', 0, 0, 0), ('st_brickrow', 2.8, .8, 0), ('lw_a_stool', .4, 1.8, 0), ('nm_w_tools', -1.8, 1.2, 0), ('st_handcart', -3.4, 2.8, 20)],
                         [('st_pallet', 0, 0, 0), ('lw_g_planks', 2.2, 1.4, 60), ('lw_t_tools', -.4, 2.8, 0), ('rb_brick', -2.6, .8, 0), ('st_pail', 2.0, -.8, 0)],
                         [('lw_t_cracked', 0, 0, 0), ('rubble_b', 2.6, 1.0, 0), ('hm_crack', .4, 2.8, 0), ('lw_t_cracked', -2.8, 2.0, 70)]],
    # ── 잠긴 아랫거리: 물이 들기 전까지 살던 살림 ──
    ('aqueduct_01', 'w9'): [[('lw_h_tiles', 0, 0, 0), ('lw_f_jars', 2.0, .6, 0), ('lw_a_stool', -1.2, 1.4, 0), ('nm_w_bedding', .8, 2.6, 20), ('lw_g_silt', -2.8, -.6, 0)],
                            [('lw_w_net', 0, 0, 0), ('nm_h_oar', 1.4, 1.2, 20), ('st_pail', -1.4, .8, 0), ('lw_f_creel', 2.6, -.6, 0), ('lw_g_silt', .4, 3.0, 0)],
                            [('st_longtable', 0, 0, 0), ('lw_a_dishes', -.6, 1.6, 0), ('lw_a_stool', 1.6, 1.6, 40), ('lw_h_tiles', -3.4, 1.0, 0), ('lw_f_jars', 3.4, .4, 0)],
                            [('lw_g_beams', 0, 0, 0), ('lw_h_tiles', 2.4, 1.8, 0), ('lw_f_creel', -.6, 3.0, 0), ('lw_g_silt', -3.0, 1.2, 0)]],
    # ── 거상 공장 ──
    ('foundry_01', 'y5'): [[('lw_a_stool', 0, 0, 0), ('lw_a_stool', 1.6, .6, 70), ('lw_a_dishes', .6, 1.8, 0), ('nm_w_bedding', -2.0, 1.0, 0), ('st_pail', -1.4, 2.6, 0)],
                           [('nm_w_bedding', 0, 0, 0), ('nm_w_bedding', 0, 2.0, 0), ('nm_w_bedding', 0, 4.0, 0), ('lw_f_creel', 1.8, 1.0, 0), ('nm_w_tools', 1.8, 3.0, 0)]],
    # 못 쓰는 거푸집을 세워 둔 자리: 털어 낸 찌꺼기와 부러진 심
    ('foundry_01', 'y9'): [[('lw_m_slag', 0, 0, 0), ('lw_m_slag', 2.6, 1.0, 80), ('lw_m_rods', -2.6, 1.4, 0), ('nm_h_shovel', .4, 2.4, 0), ('lw_m_feed', 1.0, -2.0, 0)],
                           [('lw_m_casing', 0, 0, 0), ('lw_m_rods', 2.8, .8, 40), ('nm_w_tools', -1.8, 1.0, 0), ('lw_m_cable', .4, 3.0, 0), ('lw_m_slag', -2.8, -1.4, 0)],
                           [('st_handcart', 0, 0, 0), ('lw_m_slag', 2.6, .6, 0), ('lw_m_plates', .4, 2.8, 0), ('nm_h_shovel', -1.6, 1.6, 40)]],
    # 마흔한 개의 손: 손마디를 끌어다 맞추던 자리
    ('foundry_01', 'y12'): [[('lw_m_cable', 0, 0, 0), ('lw_m_rods', 3.0, .4, 20), ('nm_w_tools', .6, 2.4, 0), ('lw_m_plates', -3.0, 1.2, 0), ('lw_a_stool', 2.2, 2.6, 0)],
                            [('cg_low', 0, 0, 0), ('lw_m_feed', .6, 2.2, 0), ('lw_m_slag', -2.8, .8, 0), ('lw_m_cable', 3.4, -.4, 0)],
                            [('cg_arm', 0, 0, 0), ('lw_m_rods', 2.8, 1.4, 60), ('lw_m_casing', -2.8, 1.6, 0), ('nm_w_tools', .4, 3.0, 0)],
                            [('st_handcart', 0, 0, 0), ('cg_low', 2.8, 1.0, 40), ('lw_m_plates', -.6, 3.0, 20), ('lw_m_cable', -3.0, -.4, 0)]],
    # ── 솔렌의 룬 대성당 ──
    # 왕들의 자리: 앉혀 묻은 왕마다 백성이 바치고 간 것
    ('cathedral_03', 'c3'): [[('crypt_candles', 0, 0, 0), ('ab_urns', 1.8, .4, 0), ('lw_a_dishes', -1.4, 1.0, 0), ('ash_kneel', .4, 2.2, 0), ('lw_f_jars', -2.6, -.4, 0)],
                             [('ms_bench', 0, 0, 0), ('ms_bench', 0, 2.4, 6), ('lw_a_dishes', .4, 4.4, 0), ('crypt_candles', 3.2, 1.0, 0)],
                             [('ms_smallbell', 0, 0, 0), ('lw_h_tiles', 2.4, 1.6, 0), ('ab_urns', -2.4, 1.0, 0), ('rb_brick', .2, 3.0, 0)]],
    # 종지기의 회랑: 갈아 끼우려던 종줄과 닦던 종
    ('cathedral_01', 'm3'): [[('ms_smallbell', 0, 0, 0), ('nm_w_tools', .4, 1.8, 0), ('st_pail', -1.6, 1.2, 0), ('lw_m_cable', 3.4, .6, 0)],
                             [('ms_bellrope', 0, 0, 0), ('lw_a_stool', 2.2, .8, 0), ('st_pail', -.6, 1.8, 0), ('lw_a_dishes', -2.0, .6, 0)]],
    ('cathedral_01', 'm4'): [[('lw_a_bricks', 0, 0, 0), ('lw_h_tiles', 2.4, .8, 0), ('ash_kneel', -1.8, .8, 0), ('crypt_candles', -.6, 2.0, 0)],
                             [('ms_bench', 0, 0, 0), ('lw_a_dishes', .4, 2.0, 0), ('lw_a_bricks', -2.8, 1.2, 40)]],
    # 대성당 곳간: 자루만이 아니라 단지와 됫박, 쏟긴 낟알
    ('cathedral_01', 'm6'): [[('lw_f_jars', 0, 0, 0), ('lw_f_jars', 1.8, .8, 70), ('lw_f_burst', -2.0, 1.0, 0), ('lw_f_creel', .4, 2.4, 0), ('st_pail', -1.0, -1.2, 0)],
                             [('st_handcart', 0, 0, 0), ('lw_f_burst', 2.4, .6, 30), ('lw_f_creel', -1.8, 1.0, 0), ('lw_f_jars', .4, 2.6, 0)]],
    ('cathedral_01', 'm7'): [[('ms_bench', 0, 0, 0), ('ledger_stone', .4, 1.8, 0), ('crypt_candles', 2.8, .4, 0), ('lw_h_tiles', -2.8, 1.0, 0)],
                             [('ab_lectern', 0, 0, 0), ('ledger_stone', 1.8, .8, 40), ('lw_a_bricks', -1.8, 1.2, 0), ('ash_kneel', .4, 2.0, 0)]],
    # 첫째 참: 오르다 쉬던 순례자
    ('cathedral_02', 't2'): [[('nm_w_bedding', 0, 0, 0), ('lw_f_jars', 1.4, .8, 0), ('lw_a_dishes', -1.4, .8, 0), ('lw_f_creel', .4, 2.2, 0)],
                             [('lw_a_stool', 0, 0, 0), ('lw_a_dishes', .6, 1.6, 0), ('crypt_candles', -1.6, .4, 0), ('st_pail', 2.0, -.4, 0)]],
    # 거꾸로 선 회랑: 천장에 붙어 있던 것이 다 떨어졌다
    ('cathedral_03', 'c2'): [[('lw_h_tiles', 0, 0, 0), ('rb_brick', 2.0, 1.0, 0), ('ms_slump', -1.0, -3.0, 0), ('lw_a_bricks', -2.0, 1.4, 0)],
                             [('ms_bench', 0, 0, 0), ('lw_a_bricks', 1.0, 2.0, 30), ('lw_h_tiles', -2.8, 1.4, 60), ('crypt_candles', 3.0, .4, 0)]],
    ('cathedral_02', 't5'): [[('ms_bench', 0, 0, 0), ('lw_h_tiles', 1.0, 2.0, 0), ('rb_brick', -2.8, 1.0, 0), ('lw_a_bricks', 3.2, .8, 0)],
                             [('crypt_candles', 0, 0, 0), ('lw_a_dishes', .4, 2.0, 0), ('lw_a_bricks', -2.0, .4, 0), ('lw_h_tiles', 2.4, -.8, 40)]],
    # ── 봉인된 하강로: 문이 열리기를 기다리며 눕던 사람들 ──
    ('seal_01', 'v2'): [[('nm_w_bedding', 0, 0, 0), ('nm_w_bedding', 0, 2.0, 0), ('nm_w_bedding', 0, 4.0, 0), ('gl_shoes', 2.8, 1.0, 90), ('lw_a_dishes', -2.0, 1.4, 0), ('st_pail', -1.8, 3.4, 0)],
                        [('nm_w_bedding', 0, 0, 0), ('lw_a_stool', 1.8, .4, 0), ('lw_f_jars', -1.8, .8, 0), ('st_pail', .4, 1.8, 0), ('ash_lying_a', 2.6, 2.4, 0)]],
}


def spots(room, stood):
    """방 안에서 지금 가장 비어 있는 자리를 하나씩 고른다. stood = 이미 선 것의 바닥 모양들."""
    x0, y0, x1, y1 = room.bounds
    count = round(room.area / EACH)
    near = [g for g in stood if g.distance(room) < 12]
    free = []
    for i in range(int((x1 - x0) / 2.5) + 1):
        for j in range(int((y1 - y0) / 2.5) + 1):
            p = Point(x0 + i * 2.5, y0 + j * 2.5)
            if room.contains(p) and room.boundary.distance(p) > 3.0:
                d = min((g.distance(p) for g in near), default=99.0)
                if d >= CLEAR:
                    free.append([min(d, room.boundary.distance(p) * 1.6), p.x, p.y])
    out = []
    while free and len(out) < count:
        _, x, y = max(free)
        out.append((x, y))
        for q in free:
            q[0] = min(q[0], math.hypot(q[1] - x, q[2] - y))
        free = [q for q in free if math.hypot(q[1] - x, q[2] - y) >= APART]
    return out
