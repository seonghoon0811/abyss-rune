"""무너진 나라의 터(r4 해마루) 열 장. 들판의 동쪽 끝 관문(ash_11)과 황무지의 동쪽 관문 길목(chain_07)에서 걸어서 이어지고, 좌표도 하나다.

  hama_01 성문 앞 거리 · 순례자 쉼터      hama_02 첫 등탑      hama_03 잿빛 왕관 숙영지 · 여섯째 성채 배급소 · 공물 창고
  hama_04 기운 등탑 · 기운 골목      hama_05 종 없는 학교 · 마른 우물 길      hama_06 룬 대성당 광장      hama_07 망명 성채 앞 · 해마루 큰길 · 성 뒷길
  hama_08 유리 공방 거리 · 물가 집      hama_09 발굴지 구덩이 · 접힌 거리      hama_10 둘째 등탑 · 두고 간 짐 마당

땅의 까닭: 등탑 스물의 룬이 한 해에 바닥나 구만 명이 짐을 싸서 떠났다. 부서진 것이 아니라 비었다. 비고 나서 대성당 밑 옛 승강로 쪽으로 땅이
주저앉아, 거리의 집이 모두 대성당 쪽으로 기운다(map_view WALL_KITS city.lean). 어느 골목에서나 기운 쪽이 대성당이다.
숲·황무지와 다른 점: 막는 것이 집이고 길이 곧다. 땅이 희고 밟히는 것은 깨진 유리다. 켜진 불은 사람이 숨어 사는 데뿐이다.
적: 떠나지 않은 망자(dead) · 끝나지 않은 명령을 되풀이하는 잿빛 왕관(garrison) · 여섯째 성채 징발군(levy) · 깨어난 고대 기계(vault) · 빈 집을 뒤지는 짐승(scavengers)."""
import math

from shapely.geometry import LineString, Point

import ash_rest as R
import trail_land as T
from trail_land import mark

IDS = tuple(f'hama_{k:02d}' for k in range(1, 11))
WEST, SOUTH = (2300.0, -14.0), (2900.0, 2449.0)
MINSTER = (3960.0, 1400.0)
W = lambda w: dict(w=w)
ZONES = {
    'k_gate': ('성문 앞 거리', (2500, 20), 22, 'hama', 'hama', 20, 25, 'garrison', [27, 28], (7.0, 9.0), .20),
    'k_rest': ('순례자 쉼터', (2740, 270), 20, 'hamawarm', 'hama', 8, 27, 'dead', [27, 28], (6.5, 8.5), .22),
    'k_tw1': ('첫 등탑', (3210, 830), 26, 'hama', 'hama', 26, 25, 'garrison', [29, 31], (7.0, 9.5), .22),
    'k_ration': ('여섯째 성채 배급소', (3790, 420), 26, 'hamadusk', 'hama', 20, 26, 'levy', [30, 31], (7.5, 10.0), .24),
    'k_camp': ('잿빛 왕관 숙영지', (3740, 850), 32, 'hamadusk', 'hama', 24, 25, 'garrison', [31, 33], (8.0, 10.5), .30),
    'k_store': ('왕관의 공물 창고', (4100, 660), 26, 'hamadusk', 'hama', 16, 25, 'garrison', [31, 33], (7.0, 9.5), .22),
    'k_tw3': ('기운 등탑', (4640, 720), 28, 'hamacold', 'hama', 22, 26, 'vault', [32, 33], (7.0, 9.5), .26),
    'k_slope': ('기운 골목', (4420, 960), 20, 'hama', 'hama', 16, 26, 'scavengers', [31, 32], (5.5, 7.5), .16),
    'k_school': ('종 없는 학교', (3390, 1310), 23, 'hama', 'hama', 20, 26, 'dead', [28, 30], (7.0, 9.0), .22),
    'k_well': ('마른 우물 길', (3080, 1600), 21, 'hama', 'hama', 18, 27, 'dead', [28, 29], (6.0, 8.0), .20),
    'k_spire': ('룬 대성당 광장', (3930, 1430), 40, 'hamabell', 'hama', 34, 24, 'garrison', [32, 34], (9.0, 13.0), .32),
    'k_street': ('해마루 큰길', (3400, 1960), 24, 'hama', 'hama', 24, 25, 'dead', [27, 29], (7.0, 9.5), .20),
    'k_hanui': ('망명 성채 앞', (3130, 2330), 26, 'hamawarm', 'hama', 3, 34, 'dead', [27, 28], (7.5, 10.0), .24),
    'k_back': ('성 뒷길', (3410, 2370), 18, 'hamacold', 'hama', 12, 26, 'dead', [28, 29], (5.0, 6.5), .12),
    'k_glass': ('유리 공방 거리', (3880, 2040), 24, 'hamacold', 'hama', 26, 25, 'garrison', [29, 31], (6.5, 9.0), .20),
    'k_shore': ('물가 집', (3850, 2400), 20, 'hamacold', 'hama', 14, 27, 'dead', [29, 30], (6.5, 8.5), .20),
    'k_dig': ('발굴지 구덩이', (4620, 1370), 30, 'hama', 'hama', 26, 26, 'vault', [29, 31], (8.0, 10.5), .30),
    'k_fold': ('접힌 거리', (4450, 1690), 20, 'hamabell', 'hama', 16, 26, 'vault', [32, 33], (5.5, 7.5), .16),
    'k_tw2': ('둘째 등탑', (4600, 2050), 26, 'hamacold', 'hama', 24, 26, 'scavengers', [30, 32], (7.0, 9.5), .24),
    'k_leave': ('두고 간 짐 마당', (4450, 2420), 28, 'hama', 'hama', 14, 28, 'dead', [29, 31], (7.5, 10.0), .30),
}
C = {k: v[1] for k, v in ZONES.items()}
WAYS = {
    'gate_in': ([(2262, -16), WEST, (2380, -8), C['k_gate']], 12.0),
    'gate_rest': ([C['k_gate'], (2600, 70), (2660, 170), C['k_rest']], 10.0),
    'rest_tw1': ([C['k_rest'], (2820, 330), (2900, 400), (2980, 520), (3080, 680), C['k_tw1']], 10.0),
    'tw1_camp': ([C['k_tw1'], (3360, 850), (3560, 860), C['k_camp']], 10.0),
    'camp_ration': ([C['k_camp'], (3750, 700), (3780, 560), C['k_ration']], 9.0),
    'camp_store': ([C['k_camp'], (3880, 820), (3980, 740), C['k_store']], 9.0),
    'store_tw3': ([C['k_store'], (4240, 650), (4420, 660), C['k_tw3']], 9.0),
    'tw3_slope': ([C['k_tw3'], (4560, 850), (4500, 920), C['k_slope']], 7.5),
    'slope_dig': ([C['k_slope'], (4470, 1040), (4500, 1100), (4560, 1240), C['k_dig']], 8.0),
    'camp_spire': ([C['k_camp'], (3800, 980), (3850, 1100), (3890, 1260), C['k_spire']], 13.0),
    'tw1_school': ([C['k_tw1'], (3240, 980), (3300, 1100), (3350, 1210), C['k_school']], 9.5),
    'school_spire': ([C['k_school'], (3560, 1370), (3740, 1420), C['k_spire']], 13.0),
    'school_well': ([C['k_school'], (3270, 1410), (3160, 1500), C['k_well']], 8.0),
    'well_street': ([C['k_well'], (3130, 1720), (3220, 1840), (3300, 1910), C['k_street']], 9.0),
    'school_street': ([C['k_school'], (3400, 1500), (3396, 1680), (3400, 1840), C['k_street']], 14.0),
    'street_hanui': ([C['k_street'], (3330, 2080), (3240, 2200), C['k_hanui']], 10.0),
    'hanui_south': ([C['k_hanui'], (3040, 2400), (2960, 2440), SOUTH, (2862, 2452)], 9.0),
    'hanui_back': ([C['k_hanui'], (3220, 2390), (3320, 2392), C['k_back']], 6.5),
    'back_street': ([C['k_back'], (3440, 2240), (3430, 2100), C['k_street']], 6.5),
    'street_glass': ([C['k_street'], (3560, 1990), (3720, 2010), C['k_glass']], 14.0),
    'glass_shore': ([C['k_glass'], (3860, 2160), (3830, 2280), C['k_shore']], 8.0),
    'back_shore': ([C['k_back'], (3560, 2400), (3700, 2410), C['k_shore']], 7.0),
    'spire_glass': ([C['k_spire'], (3930, 1600), (3920, 1840), C['k_glass']], 11.0),
    'spire_dig': ([C['k_spire'], (4120, 1440), (4300, 1420), (4460, 1380), C['k_dig']], 10.0),
    'dig_fold': ([C['k_dig'], (4590, 1520), (4520, 1610), C['k_fold']], 8.0),
    'fold_tw2': ([C['k_fold'], (4470, 1780), (4500, 1840), (4550, 1950), C['k_tw2']], 8.0),
    'glass_tw2': ([C['k_glass'], (4060, 2060), (4240, 2070), (4420, 2060), C['k_tw2']], 10.0),
    'tw2_leave': ([C['k_tw2'], (4570, 2190), (4500, 2310), C['k_leave']], 9.0),
    'shore_leave': ([C['k_shore'], (3990, 2390), (4240, 2400), C['k_leave']], 8.0),
}
BOUNDS = {'hama_01': (2300, -260, 2900, 500), 'hama_02': (2900, 200, 3560, 1100), 'hama_03': (3560, 200, 4240, 1100), 'hama_04': (4240, 440, 4900, 1100), 'hama_05': (2900, 1100, 3560, 1840),
          'hama_06': (3560, 1100, 4300, 1840), 'hama_07': (2900, 1840, 3560, 2620), 'hama_08': (3560, 1840, 4240, 2620), 'hama_09': (4300, 1100, 4900, 1840), 'hama_10': (4240, 1840, 4900, 2620)}
SPAWN = {'hama_01': (2326.0, -13.0), 'hama_02': (2924.0, 436.0), 'hama_03': (3584.0, 860.0), 'hama_04': (4264.0, 652.0), 'hama_05': (3316.0, 1130.0), 'hama_06': (3584.0, 1376.0), 'hama_07': (2926.0, 2446.0),
         'hama_08': (3584.0, 1994.0), 'hama_09': (4324.0, 1418.0), 'hama_10': (4264.0, 2070.0)}
ABOUT = {
    'hama_01': '들판의 관문 너머 첫 거리. 가게마다 덧문을 내리고 차양을 접었다. 떠난 사람들이 잠그고 간 그대로다.',
    'hama_02': '도시를 비추던 등탑 스물 가운데 첫째. 심지방 문이 뜯겼고 잿빛 왕관이 심지를 빼 가고 있다.',
    'hama_03': '왕이 죽은 줄 모르는 군대의 숙영지. 그 뒤 창고에 하늬재에서 빼앗은 공물이 쌓였고, 북쪽엔 여섯째 성채의 배급 줄이 선다.',
    'hama_04': '등탑이 하루 한 뼘씩 눕는 비탈. 골목의 집들도 같은 쪽으로 기울었다.',
    'hama_05': '날마다 켜진 등탑을 세던 학교와, 두레박이 걸린 채 마른 우물 길.',
    'hama_06': '솔렌의 룬 대성당 앞 광장. 도시의 모든 길이 이쪽으로 기울어 내려온다.',
    'hama_07': '하늬재 백성이 숨어 사는 옛 성채 앞. 바깥 거리는 비었고 뒷길의 등은 꺼져 있다.',
    'hama_08': '깨진 유리가 하늘빛을 되비추는 공방 거리. 아래로 내려가면 배를 띄우던 물가다.',
    'hama_09': '도시 한가운데를 파낸 구덩이. 바닥에서 번호 부르는 소리가 올라온다. 남쪽 거리는 집이 서로에게 기대 접혔다.',
    'hama_10': '누군가 꼭대기에서 불을 켰다 끄는 둘째 등탑과, 데리러 오겠다던 짐이 줄 맞춰 남은 마당.'}

# ------------------------------------------------------------------ 물건
SLAB = lambda x, y, a=0, w=1.8: ('hm_slab', x, y, a, None, 0, W(w))
SHARD = lambda x, y, a=0, w=1.9: ('hm_shard', x, y, a, None, 0, W(w))
CRATE = lambda x, y, a=0: ('crate', x, y, a, .5, .9, W(.9))
LAMP = lambda x, y, a=0: ('hm_lamp', x, y, a, .5, 4.5)
PACKS = lambda x, y, a=0: ('hm_packs', x, y, a, 1.2, .8)
CRACK = lambda x, y, a=0: ('hm_crack', x, y, a, None, 0)
STD = lambda x, y, a=0: ('hm_standard', x, y, a, .5, 5.0)
SCENES = {
    'k_gate': [(3.2, 8, [('hm_ledger', 0, 0, 40, 1.1, 1.0), SHARD(2.4, 1.0)]), (2.8, 8, [LAMP(0, 0), SLAB(1.6, 1.0)]), (3.2, 6, [STD(0, 0, 40), ('weapon_rack', 1.8, .6, 30, .6, 2.0)]), (3.0, 5, [PACKS(0, 0, 45), LAMP(-2.4, .2)])],
    'k_rest': [(3.2, 7, [PACKS(0, 0, 40), ('hm_shard', 2.4, .9, 0, None, 0)]), (2.8, 6, [LAMP(0, 0), CRATE(1.6, .4, 20)]), (3.0, 5, [('hm_ledger', 0, 0, 45, 1.1, 1.0), SLAB(2.2, 1.2)])],
    'k_tw1': [(3.2, 9, [STD(0, 0, 40), CRATE(1.6, .6, 10), CRATE(2.6, .2, 40)]), (4.0, 7, [CRACK(0, 0, 30), LAMP(1.4, -1.6)]), (3.4, 8, [('hm_ledger', 0, 0, 40, 1.1, 1.0), SHARD(-2.2, 1.0)]), (3.0, 7, [('weapon_rack', 0, 0, 40, .6, 2.0), SLAB(1.9, .9)])],
    'k_ration': [(3.4, 9, [('hm_ration', 0, 0, 40, 1.5, 2.6)]), (3.0, 8, [('sacks', 0, 0, 0, .6, .8), CRATE(1.4, .5, 20), ('barrel', -1.2, .4, 0, .45, 1.0, W(.75))]), (3.2, 6, [PACKS(0, 0, 45), ('ash_huddle', 2.0, 1.0, 200, .5, 1.0)]), (2.8, 6, [LAMP(0, 0), SLAB(1.6, 1.2)])],
    'k_camp': [(3.8, 14, [('hm_crowntent', 0, 0, 40, 1.8, 2.2), ('weapon_rack', 3.0, 1.2, 60, .6, 2.0)]), (3.0, 10, [STD(0, 0, 40), CRATE(1.7, .6, 10)]), (3.0, 7, [('weapon_rack', 0, 0, 30, .6, 2.0), ('weapon_rack', 1.9, .5, 50, .6, 2.0)]), (2.6, 5, [LAMP(0, 0), SLAB(1.4, 1)])],
    'k_store': [(3.2, 11, [CRATE(0, 0, 10), CRATE(1.1, .2, 40), ('sacks', -1.3, .3, 0, .6, .8), ('barrel', 2.2, .6, 0, .45, 1.0, W(.75))]), (3.0, 7, [STD(0, 0, 40), PACKS(2.0, 1.0, 40)]), (3.4, 6, [('cart_wreck', 0, 0, 40, 1.3, 1.2), CRATE(2.0, .8, 20)])],
    'k_tw3': [(4.2, 13, [CRACK(0, 0, 45), CRACK(1.8, 2.0, 60)]), (3.2, 8, [('hm_hoist', 0, -.6, 40, 1.0, 4.4)]), (2.8, 8, [LAMP(0, 0, 90), SLAB(1.6, .8, 0, 2.6)]), (3.2, 7, [SLAB(0, 0, 0, 3.2), SHARD(2.2, 1.0)])],
    'k_slope': [(4.0, 8, [CRACK(0, 0, 40), SHARD(1.2, 1.8)]), (3.2, 6, [PACKS(0, 0, 40), SLAB(2.2, 1.0)]), (2.8, 6, [LAMP(0, 0, 40), SLAB(-1.6, 1.0)])],
    'k_school': [(3.8, 7, [('hm_school', 0, 0, 40, 2.4, 3.0)]), (3.0, 8, [PACKS(0, 0, 45), SHARD(2.0, 1.0)]), (2.8, 8, [LAMP(0, 0), SLAB(1.6, 1.0)]), (3.2, 5, [('hm_ledger', 0, 0, 40, 1.1, 1.0), SHARD(2.3, .8)])],
    'k_well': [(3.4, 10, [('hm_well', 0, 0, 30, 1.6, 1.6), SLAB(2.4, 1.6)]), (2.8, 8, [LAMP(0, 0), ('barrel', 1.4, .6, 0, .45, 1.0, W(.75))]), (3.2, 6, [CRACK(0, 0, 30)])],
    'k_spire': [(3.6, 14, [('hm_bell', 0, 0, 40, 1.6, 2.4), SLAB(2.6, 1.4)]), (3.0, 10, [STD(0, 0, 40), ('weapon_rack', 1.8, .6, 30, .6, 2.0)]), (4.0, 10, [CRACK(0, 0, 40), SLAB(1.4, 2.0, 0, 2.6)]), (2.8, 8, [LAMP(0, 0), SHARD(1.6, 1.0)])],
    'k_street': [(3.2, 14, [('hm_ledger', 0, 0, 40, 1.1, 1.0), SHARD(2.3, .9)]), (2.8, 12, [LAMP(0, 0), SLAB(1.6, .9)]), (3.2, 7, [PACKS(0, 0, 45), CRATE(2.2, .6, 20)]), (4.0, 6, [CRACK(0, 0, 40)])],
    'k_hanui': [(3.0, 5, [('hm_packs', 0, 0, 45, 1.2, .8), CRATE(2.1, .4, 20)]), (2.8, 6, [('firewood', 0, 0, 30, .8, .8), ('barrel', 1.6, .4, 0, .45, 1.0, W(.75))]), (3.2, 5, [('hd_lampbed', 0, 0, 40, None, 0)])],
    'k_back': [(2.8, 7, [LAMP(0, 0), SLAB(1.6, .9)]), (3.0, 5, [PACKS(0, 0, 45)]), (3.8, 4, [CRACK(0, 0, 40)])],
    'k_glass': [(3.8, 9, [('hm_kiln', 0, 0, 40, 2.2, 3.0), SHARD(3.0, 1.6)]), (3.2, 12, [('hm_panes', 0, 0, 40, 1.5, 2.4), SHARD(2.2, 1.2)]), (3.0, 11, [SHARD(0, 0, 0, 3.0), SHARD(1.9, .9, 70, 2.2), LAMP(-1.6, -.6)])],
    'k_shore': [(3.6, 6, [('hm_oarhouse', 0, -.8, 40, 2.8, 3.2)]), (3.2, 7, [('ld_boat', 0, 0, 60, 1.2, 1.2), SLAB(2.2, 1.0)]), (2.8, 6, [LAMP(0, 0), ('barrel', 1.5, .5, 0, .45, 1.0, W(.75))])],
    'k_dig': [(3.6, 13, [('hm_hoist', 0, -.4, 40, 1.0, 4.4)]), (3.4, 10, [('conduit_frag', 0, 0, 60, 1.2, .8), SLAB(2.0, 1.2)]), (3.2, 9, [CRATE(0, 0, 10), ('mk_kegrack', 1.8, .4, 40, 1.2, 1.4), SLAB(-1.8, 1)]), (4.0, 6, [CRACK(0, 0, 40)])],
    'k_fold': [(4.0, 10, [CRACK(0, 0, 40), SLAB(1.4, 1.8, 0, 3.0)]), (3.6, 6, [('hm_bell', 0, 0, 40, 1.6, 2.4), SLAB(2.6, 1.4)]), (3.0, 6, [SHARD(0, 0, 0, 2.8), LAMP(-1.6, -.4)])],
    'k_tw2': [(3.2, 9, [PACKS(0, 0, 45), SLAB(2.2, .9)]), (2.8, 10, [LAMP(0, 0), SHARD(1.6, .9)]), (3.2, 8, [('hm_ledger', 0, 0, 40, 1.1, 1.0), CRATE(-2.0, .4, 20)]), (4.0, 6, [CRACK(0, 0, 40)])],
    'k_leave': [(3.4, 15, [PACKS(-1.8, 0, 45), PACKS(1.8, 0, 45), PACKS(0, 1.8, 45)]), (3.4, 6, [('cart_wreck', 0, 0, 40, 1.3, 1.2), PACKS(2.4, 1.2, 50)]), (2.8, 6, [LAMP(0, 0), SLAB(1.6, .9)])],
}
LITTER = {'': (('hm_shard', 1.4), ('hm_slab', 1.3), ('hm_shard', 1.9), ('hm_slab', .9)), 'k_glass': (('hm_shard', 2.4), ('hm_shard', 1.7), ('hm_shard', 2.9)), 'k_dig': (('hm_slab', 1.6), ('hm_slab', 1.1), 'curb_stones'),
          'k_hanui': (('hm_slab', .9), 'hay_rot'), 'k_shore': (('hm_slab', 1.2), 'curb_stones')}


# ------------------------------------------------------------------ 장마다
def tower(s, z, n, name, lean=False):
    """꺼진 등탑: 화면 위쪽에 탑을 세우고 발치에 다시 불 붙일 그릇(landmark brazier)."""
    c = C[z]
    at = (c[0] - 12.0, c[1] - 12.0)
    s.put('hm_tower_lean' if lean else 'hm_tower', at, 45, 4.4, 15.0, force=True)
    s.taken.append(Point(at).buffer(8))
    fire = (c[0] - 2.0, c[1] - 9.0)
    s.landmarks.append(dict(id=f'hama_beacon_{n}', look='brazier', at=list(fire), r=2.6, h=3.0, name=name, flag=f'hama_tower_{n}'))
    s.taken.append(Point(fire).buffer(4.5))
    mark(s, f'hama_tower_{n}', (c[0] + .5, c[1] - 4.0), name)


def entry(s):
    c = C['k_gate']
    s.put('hm_gate', (2404, -7), 90, None, 0)
    s.blocks += [dict(shape='circle', c=[2404, -7 + y], r=2.6, look='prop', h=9.0) for y in (-7.6, 7.6)]
    s.taken.append(Point(2404, -7).buffer(13))
    mark(s, 'hama_gate_street', c, '성문 앞 거리', r=20.0)
    s.lamp('k_lamp_gate', (2352, 8), '무너진 나라의 성문')
    s.find('k_stele_gate', 'stele', (c[0] - 11, c[1] - 11), '성문의 마지막 고시', '성문의 마지막 고시 탁본', '「스물째 등탑이 꺼졌다. 짐은 한 사람에 하나. 문은 잠그고 갈 것. 돌아와서 연다.」', yaw=45, look='stele_ledger')
    q = C['k_rest']
    s.puts([('hm_shelter', -5, -11, 45, 3.4, 3.4), LAMP(6, -10), PACKS(9, -5, 40), ('fire_pit', 1.5, -5.5, 0, .8, .5, dict(w=1.5, fire=True)), ('log_bench', 4.2, -4.4, 30, None, 0)], q)
    s.taken.append(Point(q[0] - 3, q[1] - 8).buffer(9))
    mark(s, 'pilgrim_rest', (q[0] + 3, q[1] - 1), '순례자 쉼터')
    s.lamp('pilgrim_lamp', (q[0] + 8, q[1] + 6), '순례자 쉼터')
    R.pack(s, 'k_elite_gate', (2440, 230), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='잠근 가게의 돈 통')
    R.pack(s, 'k_altar_gate', (2640, -110), 'rune_altar', '룬 제단')


def first(s):
    tower(s, 'k_tw1', 1, '첫 등탑')
    c = C['k_tw1']
    s.lamp('k_lamp_tw1', (c[0] + 16, c[1] + 14), '첫 등탑')
    s.find('k_stele_wick', 'stele', (c[0] + 9, c[1] - 10), '심지방 당번표', '심지방 당번표', '당번 이름이 서른 줄. 마지막 줄만 글씨가 다르다. 「교대할 사람이 없다. 내일도 내가 선다.」 그 아래 날짜가 아흔하루 이어진다.', yaw=45, look='stele_ledger')
    for i, at in enumerate(((3060, 960), (3420, 620), (3040, 380))):
        R.pack(s, f'k_elite_tw{i + 1}', at, 'elite_chest', '정예 무리', look=('traveler_pack', 'cart_pile', 'traveler_pack')[i], cache_name=('등지기의 옷 보따리', '심지를 싣던 수레', '문턱에 숨긴 주머니')[i])
    R.pack(s, 'k_altar_tw1', (3400, 1000), 'rune_altar', '룬 제단')


def crown(s):
    c = C['k_camp']
    s.puts([('hm_crowntent', -14, -12, 45, 1.8, 2.2), ('hm_crowntent', -5, -18, 45, 1.8, 2.2), ('hm_crowntent', 6, -18, 45, 1.8, 2.2), STD(-9, -13, 40), STD(1, -15, 40), STD(12, -12, 40), ('weapon_rack', 15, -8, 20, .6, 2.0), ('weapon_rack', -17, -5, 70, .6, 2.0)], c)
    s.taken.append(Point(c).buffer(14))
    mark(s, 'crown_camp', c, '잿빛 왕관 숙영지', r=20.0)
    s.lamp('k_lamp_camp', (c[0] + 22, c[1] + 20), '잿빛 왕관 숙영지 밖')
    s.find('k_stele_order', 'stele', (c[0] + 8, c[1] - 9), '왕관의 명령판', '왕관의 명령판 탁본', '「첨탑의 종이 다시 울릴 때까지 대성당에 아무도 들이지 말 것.」 명을 내린 사람 자리에 왕의 이름, 날짜는 서른 해 전.', yaw=45, look='stele_ledger')
    q = C['k_ration']
    s.puts([('hm_ration', -8, -12, 45, 1.5, 2.6), ('hm_ration', -13, -6, 60, 1.5, 2.6), ('sacks', -3, -13, 0, .6, .8), CRATE(-1.4, -13.4, 20), CRATE(0, -13, 50), ('banner_pole', 5, -12, 0, .35, 3.3), ('fire_pit', 9, -8, 0, .8, .5, dict(w=1.6, fire=True))], q)
    s.taken.append(Point(q[0] - 3, q[1] - 6).buffer(12))
    mark(s, 'sixth_ration', (q[0], q[1] - 2), '여섯째 성채 배급소')
    s.lamp('k_lamp_ration', (q[0] + 15, q[1] + 13), '여섯째 성채 배급소')
    t = C['k_store']
    s.puts([(('crate'), -9 + i * 1.3, -12 - (i % 3) * 1.1, i * 23, .5, .9, W(.95)) for i in range(9)] + [('sacks', 5, -12, 0, .6, .8), ('sacks', 6.6, -11, 40, .6, .8), STD(-13, -9, 40), STD(10, -11, 40), ('cart_wreck', 14, -5, 20, 1.3, 1.2)], t)
    s.taken.append(Point(t[0], t[1] - 6).buffer(13))
    mark(s, 'tribute_store', t, '왕관의 공물 창고', r=20.0)
    mark(s, 'ember_bowl', (t[0] + 1.5, t[1] - 9.4), '불씨 그릇')
    s.lamp('k_lamp_store', (t[0] + 16, t[1] + 14), '왕관의 공물 창고 밖')
    R.pack(s, 'n_hama_flagless', (3738, 866), 'named', '깃발 없는 기수', mobs=[['crown_spear', 'named', 'hama_flagless'], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', '']])
    R.pack(s, 'k_elite_camp', (3640, 1000), 'elite_chest', '정예 무리', look='cart_pile', cache_name='왕관의 급료 함')
    R.pack(s, 'k_elite_store', (4160, 900), 'elite_chest', '정예 무리', look='cart_pile', cache_name='세지 않은 공물')
    R.pack(s, 'k_elite_ration', (4000, 330), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='배급표를 꿰맨 자루')
    R.pack(s, 'k_altar_camp', (3620, 640), 'rune_altar', '룬 제단')


def leaning(s):
    tower(s, 'k_tw3', 3, '기운 등탑', lean=True)
    c = C['k_tw3']
    s.lamp('k_lamp_tw3', (c[0] + 16, c[1] + 14), '기운 등탑')
    s.lamp('k_lamp_slope', (C['k_slope'][0] + 11, C['k_slope'][1] + 10), '기운 골목')
    s.find('k_stele_lean', 'stele', (c[0] + 9, c[1] - 9), '기운 각을 재던 눈금', '기운 각을 재던 눈금', '줄마다 손가락 한 마디. 첫 줄 옆에 「괜찮다」, 백 번째 줄 옆에 「아직 괜찮다」. 그 뒤로는 줄만 있다.', yaw=45, look='stele_ledger')
    R.pack(s, 'k_elite_lean', (4760, 960), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='비탈로 굴러온 짐')
    R.pack(s, 'k_elite_slope', (4340, 800), 'elite_chest', '정예 무리', look='cart_pile', cache_name='벽에 낀 수레')
    R.pack(s, 'k_altar_lean', (4460, 560), 'rune_altar', '룬 제단')


def lessons(s):
    c = C['k_school']
    s.puts([('hm_school', -5, -12, 45, 2.4, 3.0), PACKS(5, -11, 45), LAMP(10, -8), LAMP(-14, -4)], c)
    s.taken.append(Point(c[0] - 3, c[1] - 9).buffer(9))
    mark(s, 'hama_school', c, '종 없는 학교')
    s.lamp('k_lamp_school', (c[0] + 13, c[1] + 12), '종 없는 학교')
    s.find('k_stele_count', 'stele', (c[0] + 1.5, c[1] - 9), '등탑 셈 벽', '등탑 셈 벽 탁본', '「오늘 켜진 등탑: 셋.」 아이 글씨. 그 아래 어른 글씨로 「내일은 세지 않아도 된다.」', yaw=45, look='stele_ledger')
    w = C['k_well']
    s.puts([('hm_well', -5, -10, 30, 1.6, 1.6), LAMP(3, -11), SLAB(-1, -8)], w)
    s.taken.append(Point(w[0] - 4, w[1] - 9).buffer(6))
    mark(s, 'dry_well', (w[0] - 2, w[1] - 5), '마른 우물')
    s.lamp('k_lamp_well', (w[0] + 12, w[1] + 11), '마른 우물 길')
    R.pack(s, 'n_hama_halb', (3080, 1612), 'named', '방패 든 맹세꾼 할베르', mobs=[['crown_spear', 'named', 'hama_halb']])
    R.pack(s, 'k_elite_school', (3480, 1480), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='선생의 책 보따리')
    R.pack(s, 'k_elite_well', (3000, 1360), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='우물지기의 두레박 통')
    R.pack(s, 'k_altar_well', (3260, 1700), 'rune_altar', '룬 제단')


def plaza(s):
    """룬 대성당 광장: 밑동이 화면 위쪽 전부를 막아선다. 문 앞 반지름 20m는 근위대와 싸울 빈터."""
    c = C['k_spire']
    at = (c[0] - 22.0, c[1] - 22.0)
    s.glade(c, 42)
    s.put('hm_minster', at, 45, None, 0)
    s.solid.append(LineString([(at[0] - 13, at[1] + 7), (at[0] + 7, at[1] - 13)]).buffer(6.0))
    s.taken.append(Point(at).buffer(17))
    s.taken.append(Point(c).buffer(22))
    s.puts([('hm_bell', 22, -14, 20, 1.6, 2.4), ('hm_bell', -16, 20, 70, 1.6, 2.4), LAMP(26, -4), LAMP(-4, 27), STD(12, -21, 40), STD(-21, 12, 40), CRACK(16, 14, 30), CRACK(4, 20, 60)], c)
    R.exit_(s, 'minster_in', 'cathedral_01', (at[0] + 6.6, at[1] + 6.6), '룬 대성당')
    mark(s, 'cathedral_door', (c[0] - 11.0, c[1] - 11.0), '솔렌의 룬 대성당 문 앞')
    mark(s, 'cathedral_plaza', c, '룬 대성당 광장', r=20.0)
    s.lamp('k_lamp_spire', (c[0] + 26, c[1] + 24), '룬 대성당 광장')
    s.lamp('k_lamp_plaza', (3700, 1500), '대성당으로 가는 큰길')
    s.find('k_stele_spire', 'stele', (c[0] + 9, c[1] - 17), '광장의 셈돌', '광장의 셈돌 탁본', '「대성당은 도시의 무게를 진다. 도시가 비면 대성당은 무엇을 지는가.」 돌이 다섯 도 기울어 있다.', yaw=45, look='stele_ledger')
    for i, at in enumerate(((3700, 1200), (4180, 1240), (4120, 1720), (3680, 1740))):
        R.pack(s, f'k_elite_spire{i + 1}', at, 'elite_chest', '정예 무리', look='traveler_pack' if i % 2 else 'cart_pile', cache_name=('광장 노점의 돈 통', '예물을 싣던 수레', '두고 간 기도 자리', '바퀴 묶은 수레')[i])
    R.pack(s, 'k_altar_spire', (4060, 1180), 'rune_altar', '룬 제단')


def exile(s):
    c = C['k_hanui']
    s.puts([('hd_wall', -21, -10, 80, None, 0), ('hd_gate', -13, -16, 45, None, 0), ('hd_wall', -5, -22, 10, None, 0), ('hd_lamppost', -5, -10, 0, .5, 3.0), ('hd_lamppost', -12, -4, 0, .5, 3.0), CRATE(2, -13, 20), ('firewood', 4.4, -12, 30, .8, .8)], c)
    s.solid += [LineString([(c[0] - 27, c[1] - 5), (c[0] - 17, c[1] - 13)]).buffer(2.4), LineString([(c[0] - 10, c[1] - 20), (c[0] - 1, c[1] - 27)]).buffer(2.4)]
    s.taken.append(Point(c[0] - 10, c[1] - 12).buffer(15))
    R.exit_(s, 'hanui', 'hanui_hold', (c[0] - 11, c[1] - 13.4), '하늬재 망명 성채')
    mark(s, 'hanui_door', (c[0] - 6, c[1] - 7), '하늬재 망명 성채 앞')
    s.lamp('k_lamp_hanui', (c[0] + 14, c[1] + 12), '망명 성채 앞')
    q = C['k_street']
    s.lamp('k_lamp_street', (q[0] + 15, q[1] + 13), '해마루 큰길')
    s.puts([('hm_ledger', -7, -11, 45, 1.1, 1.0), LAMP(-13, -6), LAMP(6, -13), SHARD(1, -10, 0, 2.6)], q)
    s.taken.append(Point(q[0] - 3, q[1] - 9).buffer(8))
    s.find('k_stele_debt', 'stele', (q[0] - 3.4, q[1] - 9.4), '빵집의 외상 장부', '빵집의 외상 장부', '이름 마흔둘. 줄마다 「돌아오면 받음」. 마지막 줄은 빵집 주인의 이름이고 값은 비어 있다.', yaw=45, look='stele_ledger')
    # 성 뒷길: 꺼진 등 넷이 길을 따라 선다
    line = LineString([*s.land.paths['hanui_back'][0][:-1], *s.land.paths['back_street'][0]])
    for i, d in enumerate((60, 150, 250, 350)):
        a, b = line.interpolate(d - 1), line.interpolate(d + 1)
        nx, ny = -(b.y - a.y) / 2, (b.x - a.x) / 2
        if nx + ny > 0:
            nx, ny = -nx, -ny
        p = ((a.x + b.x) / 2 + nx * 5.2, (a.y + b.y) / 2 + ny * 5.2)
        s.open.append(Point(p).buffer(3))
        s.put('hm_lamp', p, 0, .5, 4.5, force=True)
        s.taken.append(Point(p).buffer(2.4))
        mark(s, f'back_lamp_{i + 1}', (p[0] - nx * 2, p[1] - ny * 2), '뒷길의 꺼진 등')
    mark(s, 'hama_back', C['k_back'], '성 뒷길', r=16.0)
    s.lamp('k_lamp_back', (C['k_back'][0] + 10, C['k_back'][1] + 9), '성 뒷길')
    R.pack(s, 'k_elite_street', (3500, 2140), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='가게 뒷문의 짐')
    R.pack(s, 'k_elite_exile', (3000, 2060), 'elite_chest', '정예 무리', look='cart_pile', cache_name='성채까지 못 간 수레')
    R.pack(s, 'k_altar_street', (3130, 1990), 'rune_altar', '룬 제단')


def glass(s):
    s.river('k_canal', [(3480, 2560), (3620, 2530), (3780, 2520), (3940, 2540), (4100, 2530), (4300, 2560)], 24.0, 3.0, 1.0)
    c = C['k_glass']
    s.puts([('hm_kiln', -9, -11, 45, 2.2, 3.0), ('hm_panes', 0, -13, 45, 1.5, 2.4), ('hm_panes', 6, -10, 30, 1.5, 2.4), SHARD(-3, -8, 0, 3.0), SHARD(3, -7, 50, 2.6), LAMP(12, -7)], c)
    s.taken.append(Point(c[0] - 2, c[1] - 9).buffer(11))
    mark(s, 'glass_street', c, '유리 공방 거리')
    s.lamp('k_lamp_glass', (c[0] + 15, c[1] + 13), '유리 공방 거리')
    s.find('k_stele_glass', 'stele', (c[0] + 3, c[1] - 10.4), '가마 곁의 주문장', '가마 곁의 주문장', '「등탑 유리 스무 장.」 열아홉까지 줄을 그었다. 스무째 옆에 「필요 없다고 함」.', yaw=45, look='stele_ledger')
    q = C['k_shore']
    s.puts([('hm_oarhouse', -6, -11, 45, 2.8, 3.2), ('ld_boat', 5, -10, 30, 1.2, 1.2), LAMP(-13, -4)], q)
    s.taken.append(Point(q[0] - 3, q[1] - 9).buffer(9))
    mark(s, 'shore_house', (q[0] - 3, q[1] - 4.6), '물가 집')
    mark(s, 'shore_oars', (q[0] - 6.4, q[1] - 6.8), '벽에 걸린 노')
    s.lamp('k_lamp_shore', (q[0] + 12, q[1] + 11), '물가 집')
    R.pack(s, 'k_elite_glass', (4080, 1920), 'elite_chest', '정예 무리', look='cart_pile', cache_name='유리를 싸던 짚 수레')
    R.pack(s, 'k_elite_glass2', (3660, 2180), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='유리장이의 연장 가방')
    R.pack(s, 'k_altar_glass', (4080, 2220), 'rune_altar', '룬 제단')


def dig(s):
    c = C['k_dig']
    s.landmarks.append(dict(id='hama_pit', look='sinkhole', at=[c[0] - 11.0, c[1] - 12.0], r=5.4, h=9.0, name='발굴지 구덩이'))
    s.taken.append(Point(c[0] - 11, c[1] - 12).buffer(9))
    s.puts([('hm_hoist', 1, -16, 45, 1.0, 4.4), ('hm_hoist', -19, 0, 80, 1.0, 4.4), CRATE(8, -12, 20), ('conduit_frag', 12, -8, 60, 1.2, .8)], c)
    mark(s, 'hama_dig', c, '발굴지 구덩이')
    s.lamp('k_lamp_dig', (c[0] + 18, c[1] + 16), '발굴지 구덩이')
    s.lamp('k_lamp_fold', (C['k_fold'][0] + 11, C['k_fold'][1] + 10), '접힌 거리')
    s.find('k_stele_dig', 'stele', (c[0] + 5, c[1] - 11), '번호표 묶음', '번호표 묶음', '일곱 자리 번호 서른 장. 뒷면마다 사람 이름을 손으로 적어 놓았다. 셋은 「모름」이다.', yaw=45, look='stele_ledger')
    R.pack(s, 'k_elite_dig', (4760, 1220), 'elite_chest', '정예 무리', look='cart_pile', cache_name='발굴꾼의 연장 수레')
    R.pack(s, 'k_elite_fold', (4600, 1770), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='접힌 집 틈의 짐')
    R.pack(s, 'k_altar_dig', (4400, 1240), 'rune_altar', '룬 제단')


def second(s):
    tower(s, 'k_tw2', 2, '둘째 등탑')
    c = C['k_tw2']
    s.lamp('k_lamp_tw2', (c[0] + 16, c[1] + 14), '둘째 등탑')
    q = C['k_leave']
    s.glade(q, 30)
    for i in range(4):                                   # 줄 맞춘 짐: 네 줄 다섯 칸, 군데군데 비었다(데리러 온 집)
        for j in range(5):
            if (i * 5 + j) % 6 != 4:
                p = (q[0] - 17 + j * 5.2 - i * 1.0, q[1] - 17 + i * 4.4)
                s.put('hm_packs', p, 0, 1.2, .8, force=True)
    s.taken.append(Point(q[0] - 8, q[1] - 10).buffer(16))
    mark(s, 'left_packs', (q[0] + 4, q[1] + 2), '두고 간 짐 마당')
    s.lamp('k_lamp_leave', (q[0] + 18, q[1] + 14), '두고 간 짐 마당')
    s.find('k_stele_leave', 'stele', (q[0] + 9, q[1] - 7), '짐 번호판', '짐 번호판 탁본', '「백열 번까지 첫 수레. 나머지는 둘째 수레.」 백열한 번부터 줄이 그대로 서 있다.', yaw=45, look='stele_ledger')
    R.pack(s, 'k_elite_tower2', (4760, 1900), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='숨은 등지기의 기름 통')
    R.pack(s, 'k_elite_leave', (4680, 2500), 'elite_chest', '정예 무리', look='cart_pile', cache_name='둘째 수레')
    R.pack(s, 'k_altar_leave', (4360, 2200), 'rune_altar', '룬 제단')


LAY = dict(zip(IDS, (entry, first, crown, leaning, lessons, plaza, exile, glass, dig, second)))
LAND = T.Land('무너진 나라의 터', 'k_', IDS, ZONES, WAYS, BOUNDS, SPAWN, ABOUT, SCENES, LAY, 700,
              [('ash_11', 'hama_01', WEST, (1, 0), '무너진 나라의 터', '들판의 동쪽 끝'), ('chain_07', 'hama_07', SOUTH, (1, 0), '무너진 나라의 터', '사슬 황무지')], 'city',
              cover=lambda z: '', low=('hm_slab', 'hm_shard', 'curb_stones', 'hm_slab'), side0=(4, 4, 2, 1), open_={'k_spire': 46, 'k_leave': 32}, road='hamaway', litter=LITTER, grain=(3, 0, .74, 0),
              bare=('k_gate', 'k_rest', 'k_tw1', 'k_ration', 'k_camp', 'k_store', 'k_tw3', 'k_school', 'k_well', 'k_spire', 'k_street', 'k_hanui', 'k_glass', 'k_shore', 'k_dig', 'k_tw2', 'k_leave'))
LAND.join_links()

if __name__ == '__main__':
    # 이 지역만 다시 짓기: python3 tools/maps/heama_maps.py [장…]  (끝엔 build_maps.py 전체를 돌릴 것)
    import remake
    remake.land('heama_maps')
