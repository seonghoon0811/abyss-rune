"""지상 구역의 장면(12-23 성훈 님 「맵마다 오브젝트를 만들고 배치」, 같은 천막·모닥불이 수백 번 되풀이되던 것을 고침).

전에는 구역 이름을 보이게 하려고 묶음 두세 개를 9m마다 찍었다. 지금은 세 켜로 놓는다.
  BIG  = 무슨 일이 있었는지 읽히는 자리(6~8m). 같은 장면은 같은 장에서 80m 안에 두 번 나오지 않고, 장면끼리도 23m 이상 떨어진다.
  MID  = 구역을 말하는 작은 묶음. 같은 묶음은 34m, 묶음끼리는 13m 이상.
  SOFT = 그 사이를 잇는 땅의 것(바위·그루터기·무너진 돌). 크기와 방향을 매번 달리한다.
불은 사람이나 약탈단이 사는 자리에만 켠다. 망자의 땅과 꺼진 등불의 길에는 켜진 불이 없다."""
import math

W = lambda w: dict(w=w)
FIRE = lambda w=1.5: dict(w=w, fire=True)
C = lambda x, y, a=0, w=.9: ('crate', x, y, a, .5, .9, W(w))
K_ = lambda x, y, w=.75: ('barrel', x, y, 0, .45, 1.0, W(w))
SACK = lambda x, y, a=0: ('sacks', x, y, a, .6, .8)
PACK = lambda x, y, a=0: ('traveler_pack', x, y, a, .6, .6)
TENT = lambda x, y, a: ('camp_tent', x, y, a, 2.0, 2.3)
PINE = lambda k, x, y, a=0: (f'dead_pine_{k}', x, y, a, .45, 7.0)
TREE = lambda k, x, y, a=0: (f'dead_tree_{k}', x, y, a, .45, 6.0)
ROCK = lambda x, y, w=2.0, a=0: ('boulder_big', x, y, a, w * .42, 1.2, W(w))
SOFT_ = lambda m, x, y, a=0, w=None: (m, x, y, a, None, 0, *([W(w)] if w else []))
POLE = lambda x, y: ('banner_pole', x, y, 0, .35, 3.3)
STAKE = lambda x, y, a=0: ('st_stakes', x, y, a, .5, 1.0)
WALL = lambda m, x, y, a=0, r=1.6: (m, x, y, a, r, 1.6)
LIE = lambda x, y, a=0, k='a': (f'ash_lying_{k}', x, y, a, .5, .4)

CRAG = lambda k, x, y, a=0, w=4.6: (f'crag_{k}', x, y, a, w * .3, 1.8, W(w))

TORCH = lambda x, y: ('lv_torch', x, y, 0, .4, 1.7)
FLAG = lambda x, y, a=0: ('lv_standard', x, y, a, .35, 4.0)

BIG = {
    # 여섯째 징발군(12-23): 어디에 서든 줄이 맞는다
    'levy': [
        [('lv_tent', -3.4, 0, 90, 2.0, 2.2), ('lv_tent', 2.0, 0, 90, 2.0, 2.2), TORCH(-.7, 4.0), ('lv_spears', 5.2, 3.4, 0, .7, 2.0)],
        [('lv_wagon', 0, 0, 0, 1.4, 2.2), ('lv_wagon', 0, 3.4, 0, 1.4, 2.2), ('lv_cases', -4.4, 1.6, 90, 1.0, 1.0), FLAG(4.6, 1.6)],
        [('lv_shields', 0, 0, 0, 1.2, 1.4), ('lv_shields', 4.0, 0, 0, 1.2, 1.4), TORCH(2.0, 2.4), ('lv_cases', -3.6, .6, 80, 1.0, 1.0)],
    ],
    # 달아난 이들의 굴: 낮은 천막과 켜진 불, 숨어 사는 살림
    'cave': [
        [('fire_pit', 0, 0, 0, .8, .5, FIRE()), SOFT_('log_bench', 0, 2.3, 0), SOFT_('log_bench', 2.3, .2, 90), TENT(-4.6, -1.6, 70), ('laundry_line', 3.6, -3.4, 25, .4, 1.6), SACK(-2.4, 3.6, 20), PACK(-1.4, -3.2, 60)],
        [('st_windbreak', 0, -2.6, 0, 1.0, 1.6), ('cauldron', 0, 0, 0, .8, 1.4), ('firewood', 2.6, .6, 80, .8, .8), PACK(-2.4, 1.2, 10), PACK(-3.0, -.6, 100), ('ash_huddle', 1.6, 2.4, 200, .5, 1.0)],
        [('cart_wreck', 0, 0, 20, 1.5, 1.2), TENT(-5.0, 1.0, 110), C(2.8, 1.6, 20), C(3.5, .8, 50), K_(2.2, -1.8), SOFT_('fallen_log', -1, 3.8, 15)],
        [ROCK(-2.6, -1.6, 3.6), ROCK(.9, -2.8, 2.6, 60), ('hide_rack', 2.6, .4, 70, .8, 1.8), PACK(-.6, 1.4, 30), SOFT_('stump', 1.0, 2.6)],
    ],
    # 까마귀 벼랑·성벽 밖: 까마귀가 모이는 까닭(주검, 말라 죽은 나무, 버린 짐)
    'crow': [
        [TREE('a', 0, 0), TREE('c', 3.6, 2.2, 120), ('nm_crowpole', 1.8, -1.8, 40, .5, 3.0), LIE(-1.8, 1.8, 30), LIE(.8, 3.2, 200, 'b'), PACK(-3.0, -.4, 80)],
        [('cart_wreck', 0, 0, 200, 1.5, 1.2), ('ash_crawl', 2.8, 1.8, 140, .5, .5), LIE(-2.4, 2.0, 60), ('nm_crowpole', -2.6, -1.8, 0, .5, 3.0), SACK(2.6, -1.6, 40)],
        [CRAG('c', 0, 0, 60, 5.4), CRAG('a', 3.8, 1.6, 100, 3.6), ROCK(-2.2, 2.4, 1.8, 140), TREE('b', -3.4, -1.0, 60), SOFT_('stump', 2.0, 3.4)],
        [('grave_mound', 0, 0, 10, .6, .5), ('grave_mound', 2.8, .6, -8, .6, .5), ('grave_marker', -1.0, 0, 60, .25, 1.1), SOFT_('dirt_heap', -3.0, 2.0, 0, 3.0), TREE('c', 4.6, -1.8)],
    ],
    # 꺼진 등불의 길: 등이 줄지어 섰으나 하나도 켜지지 않았다. 순례자가 두고 간 것
    'abbey': [
        [('pilgrim_shrine', 0, 0, 0, 1.0, 2.0), SOFT_('flagstones', -.8, 2.0, 0), SOFT_('flagstones', 1.6, 2.4, 80), ('ab_urns', -2.6, .4, 0, .7, .9), ('ash_kneel', 0, 2.6, 180, .5, 1.0), ('ash_kneel', 1.7, 3.4, 190, .5, 1.0)],
        [('ab_lamppost', -3, 0, 45, .35, 3.0), ('ab_lamppost', 3, 0, 45, .35, 3.0), SOFT_('curb_stones', 0, -.6, 0), SOFT_('ab_drift', -2.6, 1.4, 30), ('ab_lampshelf', 0, -2.6, 0, .9, 1.6)],
        [('ab_fallring', 0, 0, 40, 1.4, .8), ('ab_pillar', -3.4, -1.6, 0, .6, 3.6), SOFT_('rubble_a', 2.8, 1.8, 60), SOFT_('ab_drift', -.4, 3.0, 100)],
        [('st_windbreak', 0, -2.2, 0, 1.0, 1.6), PACK(-1.6, .4, 20), PACK(1.4, 0, 100), ('ash_huddle', -.2, -.6, 180, .5, 1.0), ('ab_urns', 3.2, .8, 0, .7, .9), SOFT_('log_bench', .4, 2.4, 10)],
    ],
    # 고대 유적 발굴지: 파헤치다 만 구덩이, 비계, 반쯤 드러난 고대 물건
    'dig': [
        [SOFT_('dirt_heap', -4.2, 0, 0, 4.6), SOFT_('dirt_heap', 1.0, -4.0, 70, 3.6), ('rt_shard', 0, 0, 20, 1.2, 4.0, W(2.0)), ('scaffold', 3.8, .6, 80, 1.4, 3.0), C(.4, 3.4, 15), ('mr_pick', 1.6, 3.0, 40, None, 0)],
        [('anc_conduit', 0, 0, 0, 1.4, 1.6, W(8.0)), SOFT_('dirt_heap', 1.8, 3.4, 20, 3.4), ('mine_cart', -3.4, 2.8, 70, .9, 1.0), SOFT_('ruin_beam', 4.4, 2.2, 50)],
        [('st_maptable', 0, 0, 10, 1.0, 1.0), ('scaffold', -4.4, -.8, 95, 1.4, 3.0), C(2.2, .8, 20), C(2.9, .1, 60), SACK(1.6, -1.8, 70), SOFT_('conduit_frag', -1.4, 3.2, 30, 3.0)],
        [('co_slug', 0, 0, 30, 1.0, 1.2, W(2.2)), SOFT_('rubble_a', 2.6, 1.2, 20), SOFT_('dirt_heap', -2.6, 2.0, 40, 3.8), ('mine_support', .4, -2.8, 0, 1.2, 2.4)],
    ],
    # 광석장: 싣다 만 수레와 무너진 갱목
    'ore': [
        [SOFT_('mine_rail', 0, -2.4, 0), SOFT_('mine_rail', 0, 0, 0), SOFT_('mine_rail', 0, 2.4, 0), ('mine_cart', 0, .4, 0, .9, 1.0), ('mine_cart', 2.6, 3.0, 70, .9, 1.0), ('ore_pile', -2.8, .8, 20, 1.1, .9), ('ore_pile', -2.4, -2.0, 90, 1.0, .9)],
        [('mine_support', 0, 0, 10, 1.4, 2.6), SOFT_('ruin_beam', 1.4, 1.8, 60), SOFT_('ruin_beam', -1.6, 1.4, 110), ('rock_dark_a_lo', 3.4, -1.0, 40, 1.4, 1.8, W(3.4)), LIE(.2, 2.8, 70), ('ore_pile', -3.6, -.6, 0, 1.1, .9)],
        [('st_sorter', 0, 0, 0, 1.2, 1.6), ('ore_pile', 3.0, .4, 10, 1.1, .9), SACK(-2.4, .8, 0), SACK(-2.8, -.6, 80), K_(-1.0, -1.8), ('st_stove', 1.4, -2.2, 0, .5, 1.2)],
        [('rock_dark_b_lo', 0, 0, 0, 2.0, 2.4, W(4.6)), ('ore_vein', 2.8, 1.8, 40, 1.0, .7), ('scaffold', -3.6, 1.0, 80, 1.4, 3.0), SOFT_('dirt_heap', 1.0, 3.6, 0, 3.0)],
    ],
    # 약탈단: 켜진 불, 우리, 빼앗은 짐더미
    'chain': [
        [('fire_pit', 0, 0, 0, .8, .5, FIRE()), TENT(-4.6, .4, 85), TENT(.4, -4.8, 5), SOFT_('log_bench', 1.8, 1.6, 40), ('weapon_rack', 4.0, -1.4, 80, 1.0, 2.0), POLE(3.4, 3.2)],
        [('cage', 0, 0, 0, 1.1, 2.0), ('cage', 2.8, .3, 5, 1.1, 2.0), ('nm_debts', -2.6, .8, 60, .6, 1.4), ('fire_pit', .8, 3.6, 0, .8, .5, FIRE(1.3)), C(4.6, 2.2, 30)],
        [('merchant_wagon', 0, 0, 80, 1.7, 2.2), C(3.0, -1.0, 10), C(3.0, .2, 14), C(3.9, -.4, 60), K_(2.8, 1.8), SACK(-3.2, .8, 30), SACK(-3.4, -.8, 80), ('palisade', 0, -4.0, 0, 1.2, 2.4)],
        [('palisade', -2.1, 0, 0, 1.2, 2.4), ('palisade', 2.1, .3, 8, 1.2, 2.4), STAKE(-1.4, 2.0, 5), STAKE(3.2, 2.2, -8), POLE(0, -1.4), LIE(.4, 3.8, 100)],
    ],
    # 외성 보루 앞: 막다 무너진 싸움터
    'fort': [
        [WALL('fort_wall_low', -2.2, 0, 0), WALL('fort_wall_low', 2.2, .4, 9), LIE(-1.4, 2.4, 20), LIE(1.6, 2.8, 170, 'b'), ('weapon_rack', 0, -2.2, 0, 1.0, 2.0), SOFT_('rubble_a', 4.6, 1.8, 40)],
        [('ld_barricade', 0, 0, 0, 1.8, 1.7), STAKE(0, 2.4, 0), STAKE(4.2, 2.0, -20), ('ash_crawl', -2.6, 2.6, 200, .5, .5), POLE(-3.2, -1.0), SOFT_('dirt_heap', 3.8, -1.8, 0, 3.0)],
        [('bw_shield', -1.8, 0, 0, .5, 2.4), ('bw_shield', 0, .1, 3, .5, 2.4), ('bw_shield', 1.8, 0, -2, .5, 2.4), LIE(0, -1.8, 10), ('ash_kneel', -2.0, -1.4, 0, .5, 1.0), SOFT_('rubble_b', 3.6, 2.2, 60)],
        [('ruin_wall_half', 0, 0, 0, 1.6, 2.4), SOFT_('rubble_b', 1.4, 2.6, 20), SOFT_('ruin_beam', -2.4, 2.2, 70), ('ash_huddle', -1.8, 1.2, 0, .5, 1.0)],
    ],
    'cliff': [
        [CRAG('b', 0, 0, 20, 6.0), ROCK(4.2, 1.4, 2.2, 50), SOFT_('rubble_a', -2.8, 2.2, 30), TREE('b', -3.2, -1.4)],
        [('cairn', 0, 0, 0, .7, 1.5), PACK(1.8, .8, 40), LIE(-1.6, 1.6, 120), ROCK(-3.2, -.6, 2.6)],
        [('mine_support', 0, 0, 0, 1.4, 2.6), SOFT_('fallen_log', 1.6, 2.2, 70), ROCK(3.4, -.8, 3.0, 20), SOFT_('rubble_b', -2.4, 1.8, 110)],
        [TREE('c', 0, 0), TREE('a', 3.8, 1.4, 60), SOFT_('stump', -2.0, 1.6), ROCK(1.4, -2.6, 3.0, 130)],
    ],
    'sunk': [
        [('sunken_house', 0, 0, 0, 2.6, 2.0), ('ld_boat', 5.4, 1.6, 40, 1.2, 1.2), SOFT_('town_fence_b', -4.4, 2.0, 80), K_(3.4, -2.4)],
        [('st_house_stub', 0, 0, 0, 2.6, 2.0), SOFT_('ruin_beam', 4.2, 1.0, 30), ('ab_bed', -4.0, 1.8, 40, .9, .7), SOFT_('fallen_log', 3.6, 3.4, 120)],
        [('town_well', 0, 0, 0, 1.6, 2.4), SOFT_('flagstones', 2.6, .8, 0), SOFT_('town_fence', -3.8, 1.0, 85), ('ash_huddle', 1.4, 2.6, 190, .5, 1.0), TREE('b', -2.8, -2.8)],
        [('ld_nets', 0, 0, 0, 1.0, 1.9), ('ld_boat', .6, 3.2, 95, 1.2, 1.2), K_(3.0, 0), K_(3.6, .9), SACK(-2.6, 1.0, 60)],
    ],
    # 나루·여울·갈대밭
    'ford': [
        [('ld_boat', 0, 0, 80, 1.2, 1.2), ('ld_nets', -3.2, 1.8, 20, 1.0, 1.9), K_(2.8, .8), SOFT_('fallen_log', 1.8, 3.0, 20)],
        [ROCK(0, 0, 3.4), ROCK(2.8, .8, 2.2, 40), ROCK(4.6, 2.2, 1.6, 100), ('cairn', -2.4, .6, 0, .6, 1.5), SOFT_('stump', -1.0, 2.8)],
        [('st_windbreak', 0, 0, 0, 1.0, 1.6), ('hide_rack', 3.8, 1.0, 100, .8, 1.8), ('firewood', -3.2, 1.0, 20, .8, .8), PACK(.4, 1.8, 0)],
        [TREE('a', 0, 0), SOFT_('fallen_log', 2.0, 1.4, 50), ('ld_boat', -3.2, 2.2, 160, 1.2, 1.2), ROCK(3.0, -1.6, 2.0)],
    ],
    'wind': [
        [('st_windbreak', 0, 0, 0, 1.0, 1.6), ('st_windbreak', 4.4, 1.8, 40, 1.0, 1.6), PACK(1.0, 1.8, 0), ('firewood', -2.6, 1.6, 70, .8, .8), POLE(-3.4, -1.0)],
        [TREE('c', 0, 0), SOFT_('fallen_log', 2.2, 1.0, 10), SOFT_('fallen_log', 1.6, 2.6, 16), ROCK(-2.8, 1.2, 2.8)],
        [('cairn', 0, 0, 0, .7, 1.5), ('cairn', 2.6, -.8, 40, .7, 1.5), ('cairn', 4.8, -2.2, 80, .7, 1.5), ROCK(-2.4, 1.0, 2.2, 80)],
    ],
    # 숲
    'pine': [
        [PINE('a', 0, 0), PINE('c', 4.0, 1.8, 80), PINE('b', -3.6, 2.4, 160), SOFT_('fallen_log', .8, 3.2, 20), SOFT_('stump', -1.8, -2.4), ('rock_moss_set', 2.4, -3.4, 0, 1.4, 1.0, W(4.0))],
        [SOFT_('stump', 0, 0), SOFT_('stump', 2.4, 1.0), SOFT_('stump', -1.6, 2.2), ('firewood', 1.2, 3.0, 30, .8, .8), SOFT_('fallen_log', -3.0, -.8, 80), PINE('b', 4.6, -2.0)],
        [('rock_moss_set', 0, 0, 0, 2.0, 1.4, W(6.0)), PINE('a', -4.4, 1.0, 50), TREE('a', 4.0, 2.2)],
    ],
    'hut': [
        [('fire_pit', 0, 0, 0, .8, .5, FIRE(1.4)), ('hide_rack', -2.8, -1.0, 80, .8, 1.8), ('hide_rack', -2.4, 1.8, 110, .8, 1.8), SOFT_('log_bench', 2.0, .6, 85), PINE('b', 4.6, -2.4), ('firewood', .6, -2.8, 10, .8, .8)],
        [('cage', 0, 0, 0, 1.1, 2.0), PACK(2.4, .4, 40), SOFT_('stump', -2.2, 1.4), PINE('c', -4.0, -1.8), PINE('a', 3.8, 3.0, 90)],
        [('rock_moss_set', 0, 0, 40, 1.8, 1.4, W(5.0)), ('st_windbreak', 3.8, 1.6, 60, 1.0, 1.6), LIE(1.4, 3.0, 40), PINE('a', -4.2, 2.0)],
    ],
    # 성읍
    'town': [
        [('st_house_stub', 0, 0, 0, 2.6, 2.4), ('st_stove', 4.0, .4, 0, .5, 1.2), SOFT_('ruin_beam', -3.8, 2.2, 60), ('ash_huddle', 3.6, 2.4, 200, .5, 1.0), SOFT_('rubble_a', -4.0, -1.6, 0)],
        [('st_longtable', 0, 0, 0, 1.3, .8), ('ash_huddle', 1.2, 1.8, 180, .5, 1.0), ('ash_lying_b', -2.6, 1.2, 60, .5, .4), ('town_lamp_b', 3.6, -1.8, 20, .8, 1.4), SACK(-3.0, -1.0, 0)],
        [('town_well', 0, 0, 0, 1.6, 2.4), SOFT_('flagstones', 2.4, 1.2, 20), SOFT_('flagstones', -2.2, 1.8, 90), ('ash_kneel', 2.0, -1.0, 240, .5, 1.0), SOFT_('rubble_b', -3.4, -2.2, 30)],
        [('ruin_wall_window', 0, 0, 0, 1.6, 3.0), ('ab_bed', -1.2, 2.0, 90, .9, .7), ('ab_shelf', 2.4, 1.0, 0, .9, 2.0), SOFT_('rubble_a', 3.0, 3.0, 70)],
        [('cart_wreck', 0, 0, 40, 1.5, 1.2), LIE(2.6, 1.4, 20), ('ash_crawl', -2.4, 2.0, 160, .5, .5), C(1.6, -2.2, 30), PACK(3.6, -.8, 90)],
    ],
    'barrack': [
        [('ab_bed', -2.4, 0, 0, .9, .7), ('ab_bed', 0, .1, 3, .9, .7), ('ab_bed', 2.4, 0, -4, .9, .7), LIE(-1.2, 2.6, 80), ('weapon_rack', 4.6, .4, 85, 1.0, 2.0), C(-4.2, -.4, 10)],
        [('st_maptable', 0, 0, 20, 1.0, 1.0), POLE(-2.4, -1.4), ('ash_kneel', 1.8, 1.0, 250, .5, 1.0), C(-1.6, 2.2, 40), K_(2.6, -1.4), SOFT_('ruin_beam', -3.4, 1.6, 100)],
        [('ruin_wall_half', 0, -1.4, 0, 1.6, 2.4), ('bw_shield', -1.4, 1.0, 10, .5, 2.4), ('bw_shield', .5, .8, -4, .5, 2.4), LIE(2.8, 1.8, 30, 'b'), ('weapon_rack', -4.0, .8, 100, 1.0, 2.0)],
        [('ld_barricade', 0, 0, 0, 1.8, 1.7), LIE(-1.8, 2.0, 20), LIE(1.0, 2.8, 210), SOFT_('rubble_b', 3.8, -.6, 60)],
    ],
    'keep': [
        [('great_pillar', 0, 0, 0, 2.2, 4.8, W(4.6)), ('broken_column', 4.0, 1.8, 50, 1.0, 1.8), SOFT_('rubble_b', -3.4, 2.4, 20), SOFT_('flagstones', 1.6, 3.6, 0)],
        [('statue_buried', 0, 0, 40, 1.0, 2.8), ('column_stub', -2.8, .6, 0, .6, 1.8), ('column_stub', 3.0, .4, 0, .6, 1.2, W(.9)), SOFT_('flagstones', 0, 2.6, 0), ('ash_kneel', -.8, 3.8, 180, .5, 1.0)],
        [('ruin_wall_window', 0, 0, 0, 1.6, 3.0), ('wall_slump', 4.4, .8, 40, 1.4, 1.8), SOFT_('rubble_a', -3.4, 1.6, 0), SOFT_('ruin_beam', .8, 2.4, 70)],
        [('rt_shard', 0, 0, 0, 1.4, 6.0, W(2.4)), SOFT_('rubble_b', 2.8, 1.6, 30), SOFT_('dirt_heap', -2.8, 1.8, 10, 3.6)],
    ],
    'craft': [
        [('st_kiln', 0, 0, 0, 2.0, 2.8), ('st_brickrow', 3.8, -.6, 85, 1.1, .6), ('st_brickrow', 5.0, -.4, 88, 1.1, .6), ('firewood', -3.4, .6, 80, .8, .8), LIE(1.2, 3.6, 40)],
        [('smithy', 0, 0, 0, 2.6, 3.0, W(5.0)), ('st_wares', 4.4, 1.8, 20, .9, .6), ('mr_keg', -3.6, 1.6, 0, .35, .6), SOFT_('ruin_beam', 2.6, 4.0, 110)],
        [('nm_t_mill', 0, 0, 0, 1.0, .8, W(1.8)), ('st_sorter', 3.0, .6, 70, 1.0, 1.6), SACK(-2.4, .8, 0), ('ash_huddle', .8, 2.4, 180, .5, 1.0), SOFT_('rubble_a', -3.0, -1.8, 40)],
        [('scaffold', 0, 0, 0, 1.4, 3.0), ('nm_t_block', 2.8, 1.0, 20, .6, .7, W(1.1)), ('nm_t_block', 3.6, .2, 60, .6, .7, W(1.0)), ('hd_copper', -4.0, 1.4, 80, 1.2, 2.0, W(3.6))],
    ],
    # 거대 화로: 꺼진 화로로 불을 나르다 주저앉은 사람들
    'brazier': [
        [('ash_brazier', 0, 0, 0, .8, 1.0), ('ash_kneel', 1.8, .6, 250, .5, 1.0), ('ash_kneel', -1.4, 1.4, 120, .5, 1.0), ('ash_huddle', .2, 2.2, 180, .5, 1.0), SOFT_('curb_stones', 0, -2.2, 0)],
        [('firewood', 0, 0, 0, .9, .8), ('firewood', 2.4, .4, 20, .9, .8), ('firewood', 1.0, 1.8, 80, .9, .8), ('mine_cart', -2.6, .6, 60, .9, 1.0), ('ash_crawl', -1.8, 3.0, 30, .5, .5)],
        [('ld_beacon', 0, 0, 0, 1.7, 3.0), SOFT_('rubble_a', 3.2, 1.2, 40), ('ab_ashvat', -4.0, .8, 60, 1.2, 1.2)],
        [('ab_pillar', -2.6, 0, 0, .6, 3.6), ('ab_pillar', 2.6, 0, 0, .6, 3.6), SOFT_('flagstones', 0, .4, 0), SOFT_('ab_drift', .4, 2.6, 20), ('ash_brazier', 0, -1.6, 0, .8, 1.0)],
    ],
    'grave': [
        [('sarcophagus', 0, 0, 0, 1.4, 1.0), ('ab_urns', 2.6, .6, 0, .7, .9), ('nm_gravestone', -2.4, -.8, 20, .5, 1.1), SOFT_('dirt_heap', .6, 3.0, 10, 3.0)],
        [('grave_mound', -2.4, 0, 0, .6, .5), ('grave_mound', 0, .2, 4, .6, .5), ('grave_mound', 2.4, -.1, -5, .6, .5), ('grave_mound', -1.2, 3.0, 2, .6, .5), ('nm_gravestone', -2.4, -1.4, 0, .5, 1.1), ('nm_gravestone', 2.4, -1.5, 0, .5, 1.1)],
        [('ruin_wall_half', 0, -1.2, 0, 1.6, 2.4), SOFT_('ledger_stone', -1.2, 1.4, 5), SOFT_('ledger_stone', .6, 1.6, -8), ('rune_stone', 3.6, .8, 20, .5, 2.0), TREE('c', -4.0, 1.0)],
        [SOFT_('dirt_heap', 0, 0, 0, 3.6), ('cart_wreck', 3.6, 1.4, 60, 1.5, 1.2), LIE(-2.8, 1.8, 30), LIE(-3.4, .2, 80, 'b'), ('nm_h_shovel', 1.6, 2.0, 0, None, 0)],
    ],
    'stones': [
        [('fallen_bastion', 0, 0, 30, 3.0, 3.0, W(12.0)), SOFT_('rubble_b', 4.8, 3.2, 40)],
        [('ruin_wall_half', 0, 0, 0, 1.6, 2.4), ('wall_slump', 4.4, 1.2, 50, 1.4, 1.8), SOFT_('rubble_b', -2.8, 2.6, 10), LIE(1.0, 2.6, 80)],
        [ROCK(0, 0, 3.8), SOFT_('rubble_b', 2.6, 2.0, 60), SOFT_('ruin_beam', -2.4, 1.8, 20), ('weapon_rack', -3.2, -.8, 90, 1.0, 2.0)],
    ],
    'tower': [
        [('st_oilstand', 0, 0, 0, 1.0, 1.6), K_(2.8, .4), K_(3.4, 1.2), ('ld_ladder', -3.4, .8, 40, 1.0, 1.4), SOFT_('rubble_a', .8, 3.0, 20)],
        [('st_lamptower_b', 0, 0, 0, 1.4, 1.4), SOFT_('rubble_a', 2.8, 1.8, 60), ('ash_kneel', -1.6, 2.2, 200, .5, 1.0), ROCK(-3.6, -.8, 2.4)],
        [('st_windbreak', 0, 0, 0, 1.0, 1.6), ('firewood', 3.4, .8, 40, .8, .8), PACK(.4, 1.8, 10), ('cairn', -3.6, 1.0, 0, .7, 1.5)],
    ],
    # 소금 마른 못: 물이 빠진 바닥에 남은 배와 소금 긁던 자리
    'salt': [
        [('ld_boat', 0, 0, 30, 1.2, 1.2), SOFT_('dirt_heap', 3.4, 1.4, 0, 3.0), ROCK(-3.2, 1.0, 2.0), SOFT_('fallen_log', -.6, 3.2, 70)],
        [('st_sorter', 0, 0, 0, 1.2, 1.6), SACK(2.8, .2, 0), SACK(3.4, 1.6, 40), SACK(2.0, 1.8, 90), SOFT_('dirt_heap', -3.4, 1.2, 60, 3.0)],
        [ROCK(0, 0, 3.0), ROCK(2.6, 1.6, 1.8, 50), ROCK(-2.2, 1.4, 1.5, 110), TREE('b', 3.8, -1.8)],
        [STAKE(0, 0, 0), STAKE(4.4, .4, 8), ('ld_nets', 1.8, 2.8, 10, 1.0, 1.9), LIE(-2.0, 2.4, 40)],
    ],
    'shepherd': [
        [SOFT_('st_fence', 0, -3.4, 0), SOFT_('st_fence', -3.6, -.6, 90), SOFT_('st_fence', 3.6, -.6, 90), ('hay_rot', 0, -.8, 20, 1.1, 1.8, W(2.4)), ('st_windbreak', .8, 2.8, 5, 1.0, 1.6)],
        [('fire_pit', 0, 0, 0, .8, .5, FIRE(1.3)), ('st_windbreak', 0, -2.8, 0, 1.0, 1.6), SOFT_('log_bench', 2.0, .4, 80), PACK(-2.2, .8, 40), ('lk_crook', -1.2, -2.0, 10, None, 0)],
        [TREE('a', 0, 0), LIE(1.8, 1.4, 70), SOFT_('st_fence', -2.8, 2.2, 30), ROCK(2.6, -1.8, 2.2)],
        [('cairn', 0, 0, 0, .7, 1.5), ROCK(2.6, .8, 3.0), ROCK(-2.0, 1.6, 1.8, 70), SOFT_('stump', .6, 2.8)],
    ],
    'quarry': [
        [('nm_quarry', 0, 0, 0, 1.0, 1.3, W(2.4)), ('scaffold', 3.4, 0, 85, 1.4, 3.0), ('nm_t_block', -2.4, 1.0, 20, .7, .8, W(1.3)), ('nm_t_block', -2.6, 2.6, 50, .7, .8, W(1.1)), SOFT_('rubble_a', 1.2, 2.8, 30)],
        [('great_pillar', 0, 0, 0, 2.0, 4.0, W(4.0)), ('scaffold', -4.2, .6, 95, 1.4, 3.0), SOFT_('rubble_b', 2.8, 2.6, 20)],
        [('mine_cart', 0, 0, 20, .9, 1.0), ('nm_t_block', .2, 2.0, 0, .7, .8, W(1.3)), ROCK(3.2, .6, 3.6), SOFT_('ruin_beam', -2.4, .8, 70), SOFT_('ruin_beam', -2.8, 1.6, 74)],
    ],
    'burnt': [
        [('st_house_stub', 0, 0, 0, 2.6, 2.4), SOFT_('ruin_beam', 3.8, 1.4, 40), SOFT_('ruin_beam', 4.2, 2.6, 80), ('ab_drift', -4.0, 1.6, 20, None, 0), LIE(1.6, 4.6, 200)],
        [TREE('b', 0, 0), TREE('c', 3.4, 1.6, 90), SOFT_('stump', -2.0, 1.8), SOFT_('fallen_log', 1.0, 3.2, 30), ('ab_drift', -2.6, -1.4, 80, None, 0)],
        [('cart_wreck', 0, 0, 100, 1.5, 1.2), ('ab_drift', 2.8, 1.0, 0, None, 0), ('ash_crawl', -2.8, 1.8, 210, .5, .5), K_(1.6, -2.0)],
    ],
    # 끊긴 상단길(ash_02): 습격당한 수레들
    'cart': [
        [('merchant_wagon', 0, 0, 70, 1.7, 2.2), ('merchant_tent', 4.4, 1.0, 20, 1.6, 2.2), C(-3.2, .8, 10), C(-3.0, 2.0, 50), LIE(1.0, 3.2, 40), K_(2.2, -2.2)],
        [('cart_wreck', 0, 0, 10, 1.5, 1.2), ('st_wares', 3.4, .8, 40, 1.0, .6), ('ash_crawl', -2.6, 2.2, 200, .5, .5), PACK(1.2, 2.8, 70), SOFT_('ruin_beam', -3.0, -1.0, 30)],
        [('palisade', 0, 0, 0, 1.2, 2.4), ('nm_debts', 2.8, .6, 20, .7, 1.4), ('fire_pit', 0, 2.8, 0, .8, .5, FIRE(1.4)), C(-2.6, 1.6, 0), C(-3.4, 2.2, 45)],
        [STAKE(-2.2, 0, 10), STAKE(2.4, .2, -8), LIE(-.8, 2.0, 70), SACK(2.0, 2.2, 0), SACK(3.2, 2.8, 70), TREE('c', -4.2, -1.4)],
    ],
}

SOFT = {
    'rock': [
        lambda r: [CRAG(r.choice('abc'), 0, 0, 0, r.uniform(3.2, 6.4))],
        lambda r: [CRAG(r.choice('abc'), 0, 0, 0, r.uniform(3.0, 4.6)), TREE(r.choice('abc'), 2.6, 1.8)],
        lambda r: [TREE(r.choice('abc'), 0, 0), SOFT_('rubble_a', 1.8, 1.2, 40, r.uniform(1.8, 3.0))],
        lambda r: [SOFT_('rubble_a', 0, 0, 0, r.uniform(2.0, 3.8)), SOFT_('stump', 2.2, 1.4)],
        lambda r: [TREE(r.choice('abc'), 0, 0), TREE(r.choice('abc'), 3.0, 1.2, 100), SOFT_('fallen_log', 1.6, 2.6, r.uniform(0, 90))],
        lambda r: [SOFT_('dirt_heap', 0, 0, 0, r.uniform(3.0, 5.4)), SOFT_('stump', 2.8, 1.0)],
    ],
    'wood': [
        lambda r: [PINE(r.choice('abc'), 0, 0), PINE(r.choice('abc'), r.uniform(2.6, 4.2), r.uniform(1, 2.6), 90)],
        lambda r: [PINE(r.choice('abc'), 0, 0), SOFT_('fallen_log', 1.8, 1.6, r.uniform(0, 90)), SOFT_('stump', -1.8, 1.0)],
        lambda r: [('rock_moss_set', 0, 0, 0, 1.4, 1.0, W(r.uniform(3.0, 5.0)))],
        lambda r: [PINE('a', 0, 0), PINE('b', -2.8, 1.8, 40), PINE('c', 2.4, 2.8, 100), SOFT_('stump', .8, -2.0)],
    ],
    'ruin': [
        lambda r: [SOFT_('rubble_b', 0, 0, 0, r.uniform(2.6, 5.0)), SOFT_('ruin_beam', 1.6, 1.6, r.uniform(0, 90))],
        lambda r: [('column_stub', 0, 0, 0, .6, 1.2, W(r.uniform(.7, 1.1))), SOFT_('rubble_a', 1.8, 1.0, 40, r.uniform(1.8, 3.0))],
        lambda r: [('wall_slump', 0, 0, 0, 1.3, 1.6, W(r.uniform(2.4, 3.4)))],
        lambda r: [SOFT_('flagstones', 0, 0, 0), SOFT_('curb_stones', 1.4, 1.6, r.uniform(-20, 20)), SOFT_('rubble_a', -2.0, .8, 0, 2.0)],
        lambda r: [('ruin_wall_low', 0, 0, 0, 1.4, 1.0), SOFT_('rubble_a', 1.8, 1.8, 70, 2.4)],
        lambda r: [TREE(r.choice('abc'), 0, 0), SOFT_('rubble_a', -1.8, 1.2, 0, 2.2)],
    ],
}
SOIL = {k: 'ruin' for k in ('town', 'barrack', 'keep', 'craft', 'brazier', 'stones', 'fort', 'abbey', 'dig', 'grave')} | {'pine': 'wood', 'hut': 'wood', 'sunk': 'wood', 'ford': 'wood'}
OWN, TWIN, MID, MID_TWIN = 23.0, 80.0, 13.0, 34.0


# 길가: 길만 보고 걸어도 어디인지 안다. (사이 m, 길 가장자리에서 m, 빠진 비율, 이어 설 물건들). 줄은 군데군데 끊긴다
ROADSIDE = {
    'levy': (9.0, 1.6, .0, [('lv_standard', .35, 4.0, 0), ('lv_torch', .4, 1.7, 0)]),
    'abbey': (10.5, 1.3, .18, [('ab_lamppost', .4, 3.0, 1.35), ('ab_lamppost', .4, 3.0, 1.35), ('ab_lampshelf', .9, 1.8, 0), ('ab_urns', .7, .9, 0)]),
    'grave': (7.0, 1.6, .2, [('nm_gravestone', .5, 1.1, 1.5), ('grave_marker', .3, 1.1, 1.0), ('grave_slab', .4, 1.1, 1.2), ('grave_mound', .6, .5, 0)]),
    'chain': (9.0, 1.6, .3, [('palisade', 1.2, 2.4, 0), ('st_stakes', .5, 1.0, 0), ('banner_pole', .35, 3.3, 0), ('crate', .5, .9, 1.1)]),
    'fort': (8.5, 1.8, .25, [('ld_barricade', 1.8, 1.7, 0), ('st_stakes', .5, 1.0, 0), ('bw_shield', .5, 2.4, 0), ('rubble_b', None, 0, 0), ('weapon_rack', 1.0, 2.0, 0)]),
    'town': (11.0, 1.4, .3, [('town_lamp', .5, 3.4, 0), ('rubble_a', None, 0, 0), ('town_lamp_b', 1.0, 1.4, 0), ('st_wares', 1.0, .6, 0)]),
    'barrack': (10.0, 1.4, .3, [('weapon_rack', 1.0, 2.0, 0), ('banner_pole', .35, 3.3, 0), ('town_lamp', .5, 3.4, 0), ('rubble_b', None, 0, 0)]),
    'keep': (10.0, 2.0, .2, [('column_stub', .6, 1.8, 1.2), ('broken_column', 1.0, 1.8, 0), ('ab_pillar', .6, 3.6, 0)]),
    'stones': (9.0, 1.8, .3, [('wall_slump', 1.4, 1.8, 0), ('rubble_b', None, 0, 0), ('ruin_wall_low', 1.4, 1.0, 0)]),
    'craft': (10.0, 1.5, .3, [('town_lamp', .5, 3.4, 0), ('st_wares', 1.0, .6, 0), ('st_brickrow', 1.1, .6, 0), ('barrel', .45, 1.0, .9)]),
    'brazier': (11.0, 1.8, .15, [('ab_pillar', .6, 3.6, 0), ('ash_brazier', .8, 1.0, 0), ('ab_pillar', .6, 3.6, 0), ('firewood', .9, .8, 0)]),
    'ore': (8.0, 1.8, .3, [('ore_pile', 1.0, .9, 0), ('mine_cart', .9, 1.0, 1.7), ('crag_a', 1.4, 1.4, 3.8), ('ruin_beam', None, 0, 0)]),
    'dig': (10.0, 2.4, .3, [('dirt_heap', None, 0, 4.6), ('anc_conduit', 1.2, 1.0, 5.0), ('scaffold', 1.4, 3.0, 0), ('conduit_frag', None, 0, 0)]),
    'crow': (12.0, 2.0, .25, [('dead_tree_a', .45, 6.0, 0), ('nm_crowpole', .5, 1.0, 2.2), ('dead_tree_c', .45, 6.0, 0), ('crag_c', 1.4, 1.6, 4.2)]),
    'cliff': (9.0, 2.2, .2, [('crag_b', 1.8, 2.0, 5.2), ('crag_c', 1.6, 1.8, 4.4), ('dead_tree_b', .45, 6.0, 0), ('crag_a', 1.6, 1.8, 4.8)]),
    'cave': (13.0, 1.8, .4, [('crag_a', 1.4, 1.6, 4.0), ('traveler_pack', .6, .6, 0), ('dead_tree_b', .45, 6.0, 0), ('fallen_log', None, 0, 0)]),
    'pine': (7.0, 2.4, .25, [('dead_pine_a', .45, 7.0, 0), ('dead_pine_b', .45, 7.0, 0), ('stump', None, 0, 0), ('dead_pine_c', .45, 7.0, 0)]),
    'hut': (8.0, 2.4, .3, [('dead_pine_c', .45, 7.0, 0), ('hide_rack', .8, 1.8, 0), ('dead_pine_b', .45, 7.0, 0), ('fallen_log', None, 0, 0)]),
    'wind': (12.0, 1.6, .3, [('cairn', .7, 1.5, 0), ('banner_pole', .35, 3.3, 0), ('crag_c', 1.4, 1.6, 3.8)]),
    'ford': (11.0, 1.8, .3, [('boulder_big', .8, 1.2, 1.9), ('ld_nets', 1.0, 1.9, 0), ('dead_tree_a', .45, 6.0, 0), ('fallen_log', None, 0, 0)]),
    'sunk': (10.0, 1.6, .3, [('town_fence_b', None, 0, 0), ('town_lamp_b', 1.0, 1.4, 0), ('dead_tree_b', .45, 6.0, 0), ('st_house_stub', 2.6, 2.0, 0)]),
    'tower': (12.0, 1.5, .25, [('town_lamp', .5, 3.4, 0), ('st_lamptower_b', 1.4, 1.4, 0), ('cairn', .7, 1.5, 0)]),
    'salt': (9.0, 1.8, .3, [('st_stakes', .5, 1.0, 0), ('dirt_heap', None, 0, 3.4), ('boulder_big', .8, 1.2, 1.8), ('sacks', .6, .8, 0)]),
    'shepherd': (7.5, 1.4, .3, [('st_fence', None, 0, 0), ('st_fence', None, 0, 0), ('hay_rot', 1.1, 1.8, 2.4), ('cairn', .7, 1.5, 0)]),
    'quarry': (9.0, 1.8, .3, [('nm_t_block', .7, .8, 1.3), ('crag_b', 1.6, 1.8, 4.4), ('nm_quarry', .9, 1.3, 2.0), ('rubble_a', None, 0, 0)]),
    'burnt': (9.5, 1.8, .3, [('dead_tree_b', .45, 6.0, 0), ('town_fence', None, 0, 0), ('dead_tree_c', .45, 6.0, 0), ('ruin_beam', None, 0, 0)]),
}
BESIDE = ('palisade', 'st_stakes', 'ld_barricade', 'town_fence', 'town_fence_b', 'st_fence', 'ab_lampshelf', 'weapon_rack', 'ruin_wall_low', 'wall_slump', 'anc_conduit', 'rubble_b', 'ld_nets', 'st_brickrow', 'bw_shield')     # 길을 따라 눕는 것


def roadside(s, sig):
    from shapely.geometry import LineString, Point
    r, n = s.rng, 0
    for k, (pts, w, _, _) in s.roads.items():
        if k.startswith('x_'):
            continue
        line = LineString(pts)
        for side in (-1, 1):
            d, turn = r.uniform(3, 9), r.randrange(8)
            while d < line.length - 3:
                p, q = line.interpolate(d), line.interpolate(min(line.length, d + .6))
                z = next((z['id'] for z in s.zones if z['poly'].contains(p)), None)
                row = ROADSIDE.get(sig.get(z))
                if row is None:
                    d += 8
                    continue
                gap, off, miss, kinds = row
                ax, ay = q.x - p.x, q.y - p.y
                m = math.hypot(ax, ay) or 1
                model, rad, h, wid = kinds[turn % len(kinds)]
                out = side * (w / 2 + off + (rad or .6) + r.uniform(-.2, .5))
                c = (p.x - ay / m * out, p.y + ax / m * out)
                yaw = -math.degrees(math.atan2(ay, ax)) + r.uniform(-7, 7) if model in BESIDE else r.uniform(0, 360)
                if r.random() > miss and s.free(c, max(rad or 0, 1.1)):
                    s.put(model, c, yaw, rad, h, **(W(wid) if wid else {}))
                    s.taken.append(Point(c).buffer(1.1))
                    n += 1
                turn += 1
                d += gap * r.uniform(.8, 1.25)
    return n


class Dresser:
    """한 장에 놓은 장면을 기억하고, 그 자리에 어울리는 켜를 골라 놓는다."""

    def __init__(self, s):
        self.s, self.big, self.mid, self.last = s, [], [], []

    def put(self, sig, c, small=()):
        """c에 하나. 놓았으면 True. small = 구역을 말하는 작은 묶음."""
        s, r = self.s, self.s.rng
        far = lambda log, own, twin, k: all(d > own and (q != k or d > twin) for q, d in ((q, math.dist(p, c)) for q, p in log))
        pool = [i for i in range(len(BIG.get(sig, ()))) if far(self.big, OWN, TWIN, (sig, i))]
        if pool and s.free(c, 5.8):
            i = r.choice(pool)
            s.puts(BIG[sig][i], c, r.uniform(0, 360))
            s.taken.append(_disc(c, 5.2))
            self.big.append(((sig, i), c))
            return True
        if not s.free(c, 1.8):
            return False
        pool = [i for i in range(len(small)) if far(self.mid, MID, MID_TWIN, (sig, i))]
        if pool and all(math.dist(p, c) > 11 for _, p in self.big):
            i = r.choice(pool)
            s.puts(small[i], c, r.uniform(0, 360))
            self.mid.append(((sig, i), c))
            return True
        soil = SOFT[SOIL.get(sig, 'rock')]
        near = {k for k, p in self.last if math.dist(p, c) < 17}
        i = r.choice([k for k in range(len(soil)) if k not in near] or list(range(len(soil))))
        s.puts(soil[i](r), c, r.uniform(0, 360))
        self.last.append((i, c))
        return True


def outpost(s, road, d):
    """징발군의 길목 초소. 길을 이동 벽으로 반쯤 막고 양쪽에 천막·깃대·횃불을 마주 세운다. d = 길을 따라 몇 m 되는 곳."""
    from shapely.geometry import LineString
    line, w = LineString(s.roads[road][0]), s.roads[road][1] / 2
    p, q = line.interpolate(d - 1), line.interpolate(d + 1)
    ux, uy = (q.x - p.x) / 2, (q.y - p.y) / 2
    c = line.interpolate(d)
    yaw = -math.degrees(math.atan2(uy, ux))
    at = lambda a, b: (c.x + ux * a - uy * b, c.y + uy * a + ux * b)       # a = 길을 따라, b = 길 옆으로
    for m, a, b, t, r, h in (('lv_pale', -9, w + .4, 90, 1.6, 1.7), ('lv_pale', -9, -w - .4, 90, 1.6, 1.7), ('lv_pale', 9, w + .4, 270, 1.6, 1.7), ('lv_pale', 9, -w - .4, 270, 1.6, 1.7),
                             ('lv_torch', -6.4, w + 1.4, 0, .4, 1.7), ('lv_torch', 6.4, -w - 1.4, 0, .4, 1.7), ('lv_standard', -6.4, -w - 1.4, 90, .35, 4.0), ('lv_standard', 6.4, w + 1.4, 270, .35, 4.0),
                             ('lv_tent', -3.6, w + 6.4, 90, 2.0, 2.2), ('lv_tent', 2.0, w + 6.4, 90, 2.0, 2.2), ('lv_tent', 7.6, w + 6.4, 90, 2.0, 2.2),
                             ('lv_shields', -2.0, -w - 3.6, 180, 1.2, 1.4), ('lv_spears', 1.4, -w - 3.4, 0, .7, 2.0), ('lv_cases', 5.0, -w - 4.6, 0, 1.0, 1.0), ('lv_wagon', -1.0, -w - 8.0, 0, 1.4, 2.2)):
        s.put(m, at(a, b), yaw + t, r, h, force=True)
    s.taken.append(_disc((c.x, c.y), 15))


def tally_yard(s, c):
    """끌려온 사람을 세어 보내는 마당(ash_06 길목 초소, 셈판 둘레): 셈하는 책상, 다음 수레를 기다리는 우리 둘(사람이 갇혀 있고 부수면 풀린다),
    룬을 뽑는 틀, 빼앗은 짐더미가 한 화면에 이어 보이게 한다. 가운데 흙길(water.trod)은 걸어 다니게 비운다."""
    import build_maps
    put = lambda m, x, y, yaw, r, h, **kw: s.put(m, (c[0] + x, c[1] + y), yaw, r, h, force=True, **kw)
    for m, x, y, yaw, r, h in (
            ('st_maptable', -1.9, -1.9, 40, .8, 1.0), ('log_bench', -3.0, -3.0, 40, None, 0), ('lv_torch', .4, -2.6, 0, .4, 1.7), ('lv_standard', 4.6, -5.6, -30, .35, 4.0),   # 셈하는 책상, 군대 깃대
            ('lv_torch', 3.0, 8.9, 0, .4, 1.7), ('lv_torch', 6.9, 1.2, 0, .4, 1.7), ('st_stakes', -2.6, 9.0, -45, .5, 1.0),
            ('lv_frame', 7.6, -2.2, 200, 1.1, 2.4), ('lv_cases', 9.6, -.2, 80, 1.0, 1.0), ('barrel', 5.6, -3.4, 0, .4, .9),                                                   # 룬을 뽑는 틀과 담는 상자
            ('sacks', 1.9, 3.4, 20, .7, .9), ('traveler_pack', .3, 4.4, 70, None, 0), ('traveler_pack', 6.0, 5.6, 150, None, 0), ('crate', 7.2, 4.6, 25, .5, .5)):         # 빼앗은 짐
        put(m, x, y, yaw, r, h)
    for id_, x, y, yaw, body, anim, tint, name, lines in (
            ('cage_post_a', 3.2, 5.9, 35, 'npc_m2', 'sit_ground', [.62, .55, .48], '우리에 묶인 사람', ['키 큰 친구는 어제 실려 갔소.', '난 힘이 없다고 남겨 두더군.']),
            ('cage_post_b', .2, 8.0, 55, 'npc_f3', 'sit_idle', [.5, .53, .5], '우리에 갇힌 사람', ['다음 수레가 우리 차례래요.', '저 틀에 앉은 사람은 못 걸었어요.'])):
        at = (c[0] + x, c[1] + y)
        s.find(id_, 'cage', at, '징발군의 우리', text='우리 문이 열렸다. 갇혔던 사람이 고맙다고 하고 서쪽 길로 떠났다', yaw=yaw)
        s.props.append(build_maps.npc(body, anim, (at[0] + .25, at[1] + .35) if id_ == 'cage_post_b' else (at[0] + 1.5, at[1] + .7), (at[0] + 5, at[1] + 3), name=name, tint=tint, routine=['tired'], until=id_, lines=lines))


def convoy(s, road, spots):
    """보루로 가는 호송 수레: 길가에 멈춰 선 수레와 앞뒤의 깃대·횃불. spots = [(길을 따라 m, 어느 옆)…]"""
    from shapely.geometry import LineString
    line, w = LineString(s.roads[road][0]), s.roads[road][1] / 2
    for d, side in spots:
        p, q = line.interpolate(d), line.interpolate(d + 1)
        ux, uy = q.x - p.x, q.y - p.y
        yaw = -math.degrees(math.atan2(uy, ux))
        for m, a, b, r, h in (('lv_wagon', 0, 1.9, 1.4, 2.2), ('lv_wagon', 6.6, 2.1, 1.4, 2.2), ('lv_standard', 11.2, 1.4, .35, 4.0), ('lv_torch', -4.2, 1.6, .4, 1.7)):
            at = (p.x + ux * a - uy * side * (w + b), p.y + uy * a + ux * side * (w + b))
            if s.free(at, r):
                s.put(m, at, yaw + (0 if side > 0 else 0), r, h)


class Late:
    """다 지은 장에 뒤늦게 더하기(put·find만). 꾸밈을 뿌리기 전에 더하면 그 장의 물건 자리가 모두 바뀐다. 겹치는 물건은 스스로 피해야 한다."""
    def __init__(self, m):
        self.props, self.markers = m['props'], m['markers']

    def put(self, m, c, yaw=45, r=None, h=1.5, force=False, **kw):
        import build_maps
        if r is not None:
            kw.update(r=r, h=h)
        self.props.append(build_maps.prop(m, c, round(yaw, 1), **kw))

    def find(self, *a, **kw):
        import build_maps
        self.markers.append(build_maps.find(*a, **kw))


def stuck_convoy(s, c):
    """바퀴가 빠져 벼랑길에 선 호송(ash_07, 부탁 「호송을 끊다」). 길가의 수레 둘은 convoy가 놓은 그대로 두고, 무게를 덜려고 길에 내려놓은 우리 둘과
    풀어 놓은 짐, 지키는 조 둘을 더한다. 부탁을 들은 뒤에만 사람과 병사가 있다. c = 수레 옆 길 한가운데, 북쪽에서 내려오는 길."""
    import build_maps
    at = lambda x, y: (c[0] + x, c[1] + y)
    for m, x, y, yaw, r, h in (('crate', -2.3, -1.9, 20, .5, .9), ('sacks', -2.0, 4.6, 70, .7, .9), ('traveler_pack', 1.0, 7.4, 30, None, 0), ('traveler_pack', 2.2, 1.9, 140, None, 0),
                               ('lv_torch', 3.6, -3.4, 0, .4, 1.7), ('lv_torch', 2.9, 10.4, 0, .4, 1.7), ('lv_torch', 3.4, -12.6, 0, .4, 1.7), ('lv_cases', -1.9, 13.6, 80, 1.0, 1.0)):
        s.put(m, at(x, y), yaw, r, h, force=True)
    on, off = 'l02_ask', 'l02_ask&!q_l02'
    for id_, x, y, yaw, who in (('cage_convoy_a', 3.3, -.6, 100, (('npc_m4', 'sit_ground', [.55, .5, .46], '우리에 갇힌 사람', ['바퀴 고치면 바로 떠난대요.', '문만 열어 주시면 걸을 수 있어요.'], .1, .1),)),
                                ('cage_convoy_b', 2.6, 5.0, 80, (('npc_f', 'sit_ground', [.5, .47, .44], '우리에 갇힌 사람', ['여긴 넷이에요.', '한 사람은 어제부터 못 일어나요.'], -.4, .25),
                                                                ('npc_m2', 'sit_ground', [.48, .5, .47], '못 일어나는 사람', None, .45, -.3)))):
        q = at(x, y)
        s.find(id_, 'cage', q, '호송 우리', text='자물쇠가 떨어졌다. 안에 있던 사람들이 서로 붙잡고 나왔다', yaw=yaw)
        s.markers[-1]['after'] = on
        for body, anim, tint, name, lines, dx, dy in who:
            s.props.append(build_maps.npc(body, anim, (q[0] + dx, q[1] + dy), at(-2, y), name=name, tint=tint, routine=['tired'], after=on + '&!' + id_, lines=lines))
    out = 'cage_convoy_a&cage_convoy_b&!later:q_l02'
    s.props += [build_maps.npc('npc_f', 'idle', at(-.7, 4.4), at(0, -2), name='수레에서 풀려난 사람', tint=[.5, .47, .44], routine=['tired', 'look_around'], after=out, talk='convoy_free'),
                build_maps.npc('npc_m4', 'crouch', at(-1.6, 6.6), at(.2, 7.4), name='짐을 챙기는 사람', tint=[.55, .5, .46], after=out, lines=['제 짐이 여기 다 있네요.', '업고 갈 테니 등만 빌려주세요.']),
                build_maps.npc('npc_m2', 'sit_ground', at(.4, 8.6), at(0, 0), name='못 일어나는 사람', tint=[.48, .5, .47], after=out),
                build_maps.npc('npc_coat_m', 'look_around', (1611.8, 455.0), at(0, 0), name='에른', tint=[.9, .88, .8], routine=['idle'], after='q_l01&!later:q_l02', talk='eren')]
    s.find('l02_log', 'remains', at(-.1, 14.0), '기록병의 장부', '기록병의 장부', '「사람 여덟, 수레 둘. 바퀴 하나 빠짐. 키 큰 자는 조장이 먼저 데려감.」 아래에 다른 줄이 있다. 「혼자 다니며 우리를 여는 자가 있음. 잡으면 룬부터 잴 것.」', look='tally_board', yaw=80, flag='item_levy_log')
    s.markers[-1]['after'] = on
    face = dict(cols=3, gap=1.7, face=-90)
    s.markers.append(dict(id='l02_front', type='reward', reward='levy', at=[float(c[0]), float(c[1] - 14)], name='', faction='levy', need=off, stand=dict(face),
                          mobs=[['levy_shield', ''], ['levy_shield', ''], ['levy_shield', ''], ['levy_bow', ''], ['levy_catch', '']]))
    s.markers.append(dict(id='l02_rear', type='reward', reward='levy', at=[float(c[0]), float(c[1] + 11)], name='', faction='levy', need='l02_ask&!l02_won', flag='l02_won', stand=dict(face),
                          mobs=[['levy_shield', ''], ['levy_chief', ''], ['levy_shield', ''], ['levy_bow', ''], ['levy_draw', ''], ['levy_clerk', '']]))


def _disc(c, d):
    from shapely.geometry import Point
    return Point(c).buffer(d)
