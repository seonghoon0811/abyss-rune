"""잿빛 들판 첫 장: 잿불 야영지 → 지키는 밭 → 왕의 다리 → 첫 초소 (큰 판 2,160 x 1,656m 가운데 835 x 412m).

땅의 까닭: 야영지는 고대 룬 고리 터 위에 섰고, 동쪽 큰 강까지가 옛 왕국의 밭이었다. 강에서 고대 수로가 밭으로 물을 댔고
왕의 길이 밭 한가운데를 지나 다리를 건너 초소로 간다. 등불이 꺼지며 사람들은 초소 → 다리 → 밭머리 마을 → 야영지로 차례로 물러났다.
그래서 야영지에서 멀수록 밭이 묵고(일구는 밭 → 그루터기 → 죽은 밭 → 불 놓은 밭), 다리 건너에는 물러나며 싸운 자국이 있고,
초소에는 자리를 뜨지 못한 수비대가 망자로 남았다.
세력: 야영지 둘레 = 사람 / 강 서쪽 = 짐승 / 강 건너 = 등이 꺼진 땅의 망자."""
import math

import numpy as np
import shapely

import ash_kit as K
import settle_maps
from ash_kit import LineString, Point, Polygon, box, turn, unary_union
import zone_own

X0, Y0, X1, Y1 = -76, -222, 760, 190
POST = (612.0, -118.0)
MILL = (203.0, 92.0)
HAM = (192.0, -66.0)
BEACON = (505.0, -186.0)


def roads(s):
    s.road('king_w', [(5, -12), (22, -14), (60, -13), (100, -5), (139, 3), (190, -9), (240, -29), (280, -38), (340, -37), (402, -33)], 9.0, 'road')
    s.road('x_bridge', [(400, -33), (480, -36)], 11.0, 'road', 'ruin', soft=False)
    s.road('king_e', [(478, -36), (530, -53), (575, -71), (606, -78), (650, -86), (700, -101), (762, -117), (800, -120), (840, -104)], 9.0, 'road')
    s.road('north', [(-4, -28), (-6, -46), (4, -90), (26, -150), (36, -224)], 5.5)
    s.road('south', [(-13.5, 2), (-12, 22), (4, 72), (30, 130), (38, 192)], 5.5)
    s.road('mill', [(139, 3), (160, 44), (196, 76), (250, 106), (320, 112), (402, 114)], 5.0)
    s.road('x_aqueduct', [(398, 114), (490, 122)], 4.4, 'stone', 'ruin', soft=False)
    s.road('farside', [(488, 122), (540, 112), (580, 60), (596, -10), (602, -80)], 5.0)
    s.road('lane', [(190, -9), (190, -40), (196, -66), (212, -94)], 5.4, 'road')
    s.road('hamlet', [(190, -9), (190, -40), (196, -66), (226, -118), (292, -146), (350, -122), (392, -80), (398, -34)], 5.0)
    s.road('link_n', [(4, -90), (70, -108), (140, -96), (192, -66)], 4.5)
    s.road('link_s', [(12, 92), (90, 112), (150, 104), (200, 84)], 4.5)
    s.road('beacon', [(488, -40), (520, -96), (506, -170), (560, -186), (628, -172), (642, -224)], 5.0)
    s.road('postern', [(628, -172), (630, -140)], 4.5, soft=False)
    s.road('fareast', [(580, 60), (650, 44), (704, -20), (708, -102)], 5.0)
    s.road('west', [(-24, -6), (-44, -6), (-60, -4), (-96, 2), (-150, -16)], 7.5)       # 서쪽 문 밖: 왕의 길 서쪽 끝(ash_10)에서 들어오는 길
    s.road('post_gate', [(603, -80), (603, -100)], 8.0, 'road', 'ruin', soft=False)
    s.nogo += [box(-40, -40, 9, 14)]


def zones(s):
    dead = dict(faction='dead')
    beasts = dict(faction='beasts')
    s.zone('w_post', '첫 초소', [(566, -150), (658, -150), (658, -88), (566, -88)], 'stone', 'ruin', 'gravel', air='fort', gap=11, packs=5, safe=7,
           hold={'lamp': 'lamp_fort', 'text': '초소의 봉화가 다시 켜졌다. 왕의 길이 강 건너까지 밝아졌다'}, faction='post')
    s.zone('w_bridge', '왕의 다리', [(372, -78), (508, -78), (508, 16), (372, 16)], 'grass', 'ruin', 'moss', air='river', packs=0, faction='strays')
    s.zone('z13', '야영지가 지키는 밭', [(X0, -82), (120, -82), (120, 74), (X0, 74)], 'grass', 'bank', 'grass', air='gold', packs=0, faction='strays')
    s.zone('w_north', '북쪽 밭둑', [(X0, -230), (120, -230), (120, -82), (X0, -82)], 'grass', 'bank', 'grass', air='stubble', gap=21, packs=9, **beasts)
    s.zone('w_south', '남쪽 묵은 밭', [(X0, 74), (120, 74), (120, 200), (X0, 200)], 'grass', 'bank', 'grass', air='stubble', gap=21, packs=8, **beasts)
    s.zone('w_ham', '밭머리 마을', [(120, -230), (300, -230), (300, -24), (120, -24)], 'grass', 'bank', 'grass', air='hamlet', gap=20, packs=13, **beasts)
    s.zone('w_mill', '물레방아 들', [(120, -24), (300, -24), (300, 200), (120, 200)], 'grass', 'bank', 'moss', air='mill', gap=20, packs=12, **beasts)
    s.zone('w_hunt', '사냥꾼 솔숲', [(300, -230), (424, -230), (424, -78), (300, -78)], 'grass', 'forest', 'moss', air='pine', gap=18, packs=9, **beasts)
    s.zone('w_orch', '마른 과수원', [(300, -78), (372, -78), (372, 16), (450, 16), (450, 200), (300, 200)], 'grass', 'bank', 'grass', air='orchard', gap=19, packs=12, **beasts)
    s.zone('w_war', '마지막 방책', [(508, -98), (566, -98), (566, -88), (596, -88), (596, -40), (508, -30)], 'grass', 'ruin', 'grass', air='war', gap=18, packs=4, **dead)
    s.zone('w_beacon', '꺼진 봉화 터', [(424, -230), (668, -230), (668, -78), (424, -78)], 'grass', 'ruin', 'grass', air='beacon', gap=20, packs=8, **dead)
    s.zone('w_burn', '불 놓은 밭', [(450, 16), (508, 16), (508, -40), (560, -40), (560, 200), (450, 200)], 'ash', 'bank', 'gravel', air='burnt', gap=20, packs=8, **dead)
    s.zone('w_east', '초소 너머 들', [(560, -88), (668, -88), (668, -230), (806, -230), (806, 200), (560, 200)], 'grass', 'rocks', 'grass', air='stubble', gap=20, packs=14, **dead)


def camp_land(s):
    """야영지 담 밖: 문 셋으로만 드나든다. 담 둘레는 옛 고리 터의 둔덕."""
    s.solid.append(box(-46, -43, 2.0, 17).buffer(3).difference(box(1.5, -26, 60, -1)))
    s.taken.append(box(-46, -43, 9.5, 17))
    s.markers.append(dict(id='pro_gate', type='spot', at=[-41.0, -6.0], name='서쪽 문 앞'))      # 프롤로그: 문 앞 열 걸음에서 쓰러진다


def fields(s):
    s.mound((166, -101), 6.5), s.mound((183, -112), 4.5), s.mound((692, -117), 5.0), s.mound((727, -86), 5.5)      # 갈림길 둘레 넓은 빈터를 가르는 둔덕
    pick = lambda *k: (lambda i, j, r: r.choice(k))
    # 지키는 밭: 등불이 닿는 데만 일군다
    s.fields((74, -47), 3, 2, 1, 38, 25, lambda i, j, r: ('grain', 'pasture')[i])
    s.fields((66, 35), -4, 2, 2, 40, 25, lambda i, j, r: (('grain', 'grain'), ('pasture', 'yard'))[j][i])
    s.fields((-44, 52), 4, 1, 1, 38, 26, pick('grain'))
    # 한 해 두 해 묵은 밭
    s.fields((-32, -145), -6, 1, 3, 46, 27, lambda i, j, r: ('stubble', 'stubble', 'yard')[j])
    s.fields((78, -165), 5, 2, 3, 36, 27, lambda i, j, r: (('dead', 'stubble'), ('stubble', 'dead'), ('yard', 'stubble'))[j][i])
    s.fields((-34, 126), 7, 1, 3, 46, 27, lambda i, j, r: ('dead', 'dead', 'copse')[j])
    s.fields((92, 152), -5, 2, 2, 38, 27, lambda i, j, r: (('dead', 'pasture'), ('dead', 'dead'))[j][i], drop=())
    s.fields((160, -172), 4, 2, 3, 33, 27, lambda i, j, r: (('copse', 'dead'), ('dead', 'stubble'), ('stubble', 'dead'))[j][i])
    s.fields((272, -72), -7, 2, 2, 34, 25, lambda i, j, r: (('dead', 'stubble'), ('dead', 'stone'))[j][i])
    s.fields((262, -190), 2, 2, 2, 34, 26, lambda i, j, r: (('copse', 'dead'), ('stubble', 'copse'))[j][i])
    s.fields((234, 30), -6, 3, 1, 34, 27, lambda i, j, r: ('stubble', 'dead', 'dead')[i])
    s.fields((180, 152), 6, 2, 2, 34, 27, lambda i, j, r: (('dead', 'pasture'), ('copse', 'stubble'))[j][i])
    s.fields((264, 158), -3, 2, 2, 36, 25, lambda i, j, r: (('dead', 'dead'), ('stubble', 'copse'))[j][i])
    # 마을과 큰길 사이, 물레방아와 수로 사이의 배미: 길에 바로 붙은 좋은 밭부터 일구었다
    s.fields((142, -52), 8, 1, 2, 30, 25, lambda i, j, r: ('stubble', 'dead')[j])
    s.fields((318, -114), -4, 2, 1, 34, 20, lambda i, j, r: ('dead', 'copse')[i])
    s.fields((346, -64), -3, 2, 1, 32, 24, lambda i, j, r: 'orchard')
    s.fields((350, 5), 3, 2, 1, 34, 22, lambda i, j, r: 'orchard')
    s.fields((262, 67), 5, 2, 1, 28, 18, lambda i, j, r: ('stubble', 'dead')[i])
    s.fields((120, 86), 3, 1, 1, 34, 20, pick('dead'))
    # 과수원: 큰길에서 수로 너머까지 한 집의 것(이름처럼 어디서나 줄 맞춘 과일나무가 보이게)
    s.fields((352, 62), 2, 3, 2, 33, 30, lambda i, j, r: 'yard' if (i, j) == (2, 1) else 'orchard')
    s.fields((364, 158), 2, 3, 1, 33, 30, lambda i, j, r: 'orchard')
    # 강 건너: 물러나며 불을 놓은 밭
    s.fields((540, 14), -5, 2, 2, 34, 27, lambda i, j, r: (('burn', 'burn'), ('stone', 'dead'))[j][i])
    s.fields((518, 66), -5, 2, 1, 30, 24, lambda i, j, r: ('burn', 'dead')[i])
    s.fields((640, 104), 4, 3, 3, 35, 27, lambda i, j, r: (('dead', 'burn', 'yard'), ('burn', 'copse', 'dead'), ('dead', 'dead', 'stone'))[j][i])
    s.fields((654, -10), 6, 2, 2, 32, 26, lambda i, j, r: (('burn', 'dead'), ('dead', 'burn'))[j][i])
    s.fields((520, 164), 3, 2, 1, 33, 28, lambda i, j, r: ('copse', 'burn')[i])
    s.fields((708, -180), -6, 2, 2, 34, 28, lambda i, j, r: (('dead', 'copse'), ('burn', 'dead'))[j][i])
    s.fields((570, -208), 0, 2, 1, 34, 20, lambda i, j, r: ('burn', 'copse')[i])


def watch(s):
    """야영지가 지키는 밭: 등주 네 기가 밭 둘레를 지키고 사람들이 낮밤 없이 돈다."""
    npc = K.B.npc
    for c, y in (((38, -30), 200), ((112, -30), 120), ((112, 12), 60), ((36, 66), 20), ((-20, 68), 0)):
        s.put('st_lamptower', c, y, .7, 5.0, force=True, glow=[4.3, 1.3, 11.0, 'ember'])
        s.put('sacks', (c[0] + 1.8, c[1] + .8), 40, .5, .7, force=True)
    for x in (30, 52, 78, 100):
        s.light(K.B.along(s.roads['king_w'][0], x, 6.2))
    s.light((-7.6, -52)), s.light((-10.5, 28)), s.light((1.5, 60))
    # 큰길 끝 경계: 말뚝 방책과 파수
    for x, y, a in ((116, -14, 80), (117, -9.6, 85), (118, 9.4, 95), (118, 14, 100)):
        s.put('st_stakes', (x, y), a, .5, 1.0, force=True, w=4.4)
    s.put('ward_post', (113.5, -6.4), 90, .3, 1.9, force=True), s.put('ward_post', (114.5, 7.2), 90, .3, 1.9, force=True)
    s.put('weapon_rack', (110, -8.4), 200, .6, 2.0, force=True)
    s.put('fire_pit', (108.5, 9.6), 0, .8, .5, force=True, w=1.4, fire=True)
    s.put('log_bench', (106.4, 8.6), 60), s.put('firewood', (106.8, 12.4), 20, .8, .8, force=True)
    s.props += [
        npc('npc_coat_m', 'look_around', (111.6, -4.8), (150, 2), name='밭 파수', hold='lantern', tint=[.7, .62, .5], routine=['idle'],
            lines=['여기까진 우리가 지켜. 저 말뚝부터는 혼자 가지 마.', '길을 따라가면 강이 나와. 다리는 아직 서 있어.', '밭머리 마을 등이 꺼진 지 석 달이야.']),
        npc('npc_coat_f', 'sit_idle', (107.0, 8.2), (108.5, 9.6), name='밭 파수', tint=[.66, .6, .54], routine=['sit_nod'], phase=1.3,
            lines=['들개 발자국은 셋. 어제랑 같네.', '교대하면 순무 하나 남겨 줘.']),
        npc('npc_f4', 'idle', (52.4, -49.8), (55, -50), hold='rake', tint=[.5, .56, .52], phase=.7, lines=['재를 두 치만 걷어 내면 흙이 나와.', '등불 닿는 데까지만 심어. 그 밖엔 싹이 안 나더라.']),
        npc('npc_m2', 'kneel_fix', (84.6, 20.8), (87, 20), tint=[.8, .8, .7], phase=1.8, lines=['싹이 셋. 어제는 둘이었어.']),
        npc('npc_m4', 'tired', (43.0, 24.0), (60, 20), tint=[.72, .7, .62], phase=2.4, routine=['idle'], lines=['물은 수로에서 왔대. 지금은 우물에서 길어.']),
        npc('npc_f', 'kneel_fix', (-40.0, 50.0), (-44, 52), tint=[.9, .82, .7], phase=.2, lines=['남쪽 묵은 밭으로 아이들 보내지 마.'])]
    # 큰길가에서 사람들이 사는 모습: 거둔 것을 싣는 수레 · 새참 자리 · 묻은 이들 곁의 등
    s.puts([('merchant_wagon', 41, -5.4, 100, 1.7, 2.2), ('sacks', 44.4, -4.2, 20, .6, .8), ('sacks', 45.6, -5.0, 70, .6, .8), ('crate', 38.4, -3.6, 15, .5, .9, dict(w=.9)),
            ('st_longtable', 66, -1.6, 8, 1.2, .9), ('log_bench', 66, .6, 0, None, 0), ('cauldron', 70.6, -.4, 0, .7, 1.0), ('barrel', 62.6, -1.4, 0, .45, 1.0, dict(w=.75)),
            ('hay_rot', 86, 3.4, 40, 1.2, 1.8, dict(w=2.8)), ('cart_wreck', 90, 4.6, 200, 1.5, 1.2), ('firewood', 84, -16.4, 80, .8, .8), ('st_windbreak', 97, -14.6, 5, 1.0, 1.6)])
    s.props += [
        *K.B.lading('npc_m3', 'sack', 3, (43.4, -7.9), -90, (48.4, -7.4), 90, tint=[.7, .66, .58], phase=.4, lines=['이거 다 실어도 사흘 치야.', '수레 한 대가 밭머리에서 안 돌아왔어.']),
        npc('npc_m4', 'idle', (86.6, -15.0), (88.6, -14.4), hold='axe', tint=[.66, .62, .56], phase=.6, lines=['젖은 건 따로 쌓아. 연기가 나면 놈들이 봐.']),
        K.B.rounds('npc_f', [('l_harvest', (85.7, -1.2), (83.7, -1.0)), ('l_pick', (83.4, .9), (83.6, -1.0)), ('l_harvest', (87.6, -3.6), (88.6, -6.0))], tint=[.78, .72, .6], lines=['이삭 반은 재야. 그래도 털어야지.']),
        npc('npc_f3', 'talk', (67.4, -3.2), (65.0, -3.4), tint=[.86, .8, .7], phase=1.1, routine=['idle'], lines=['잿물 우려내면 먹을 만해.']),
        npc('npc_m4', 'idle', (65.0, -3.4), (67.4, -3.2), tint=[.62, .66, .6], phase=2.0, routine=['drink', 'look_around'], lines=['어제 강 쪽에서 불빛을 봤어. 하나가 켜졌다 꺼졌대.'])]
    s.put('st_well', (58, -27.5), 20, 1.6, 2.4), s.put('crate', (61, -27), 20, .5, .9, w=.9), s.put('barrel', (55, -28.6), 0, .45, 1.0, w=.75)
    s.farmstead((89.5, 48.4), -4, 'b')


def hamlet(s):
    """밭머리 마을: 큰길에서 갈라진 마을 길 양쪽에 대문을 마주 낸 아홉 집, 가운데 우물 마당.
    큰길 쪽 두 집은 옹기장이와 곡식 집(수레가 드나든다), 우물 마당에는 마을 어른 집, 밭 쪽 끝은 가축과 가죽(냄새 때문에 멀리).
    석 달 전까지 사람이 살았고 지금은 들개가 든다. 북쪽 끝 두 집이 먼저 탔다."""
    x, y = HAM
    lane = s.roads['hamlet'][0]
    s.taken.append(Point(x + 1, y).buffer(5))
    # (마을 길을 따라 간 거리, 왼쪽 -1/오른쪽 1, 하는 일, 뒤집기)
    for d, side, trade, flip in ((17, -1, 'kiln', False), (19, 1, 'grain', True), (42, -1, 'weaver', True), (55, 1, 'elder', False), (83, 1, 'grain', False),
                                 (90, -1, 'herder', False), (110, 1, 'tanner', True), (138, 1, 'burnt', False), (118, -1, 'burnt', True)):
        a, b = K.B.along(lane, d, 0), K.B.along(lane, d + 2, 0)
        t = math.atan2(b[1] - a[1], b[0] - a[0])
        n = (math.cos(t + side * math.pi / 2), math.sin(t + side * math.pi / 2))
        back = 21.0 if trade == 'elder' else 8.0      # 어른 집은 우물 마당 뒤에 물러앉는다
        c = (a[0] + n[0] * back, a[1] + n[1] * back)
        # 대문(+y)이 길을 보게: (0, 1)을 -n으로 돌리는 각
        s.home(c, math.degrees(math.atan2(n[0], -n[1])), trade, flip, front=4.4)
    s.put('st_well', (x + 5.5, y + 4.5), 0, 1.6, 2.4, force=True)
    s.put('st_lamptower_b', (x - 7.5, y + 5), 30, 1.2, 1.4, force=True)
    # 우물 마당: 판석을 깔고, 마지막까지 남은 이가 켜 둔 등 하나가 아직 탄다
    for fx, fy, fa in ((2.6, 1.4, 20), (6.6, .4, 80), (3.4, 5.6, 140), (7.6, 7.4, 200), (-1.8, 3.6, 260), (-2.6, -2.8, 40)):
        s.put('flagstones', (x + fx, y + fy), fa, sunk=True)
    s.light((x + 9.6, y + 6.4))
    s.row('town_lamp', lane, 26, 3.1, 0, .35, 3.4, start=8, face=True)
    s.puts([('cart_wreck', -7, -7, 200, 1.5, 1.2), ('sacks', -9.4, -5.6, 0, .6, .8), ('traveler_pack', -5.8, -9.6, 60, .6, .6), ('ash_kneel', 8.2, 1.6, 220, .5, 1.0)], (x, y))
    s.find('w_rem_well', 'remains', (x + 4.6, y + 5.6), '우물가에 놓고 간 물통', '우물가의 물통',
           '물이 반쯤 찬 통이 셋, 나란히 놓여 있다. 손잡이에 이름을 새겼다. 「먼저 가. 등 심지만 갈고 갈게.」 셋째 통에는 이름이 없다.', look='cellar', yaw=30)
    s.find('w_cache_kiln', 'cache', (168.6, -20.4), '식은 가마 속 단지', yaw=300, look='cellar')
    s.find('w_rub_house', 'rubble', (x + 24, y - 38), '내려앉은 들보 더미', yaw=20)
    s.find('w_hid_house', 'cache', (x + 24, y - 38), '들보에 깔린 함', hidden_by='w_rub_house', yaw=20)


def mill(s):
    """물레방아와 수로: 강물이 끊긴 뒤 방아는 멈췄고, 고대 석관만 줄지어 남아 밭에서 강까지 길을 가리킨다."""
    x, y = MILL
    s.solid.append(Polygon([(x + 5, y + 2), (x + 17, y + 6), (x + 16, y + 13), (x + 3, y + 10)]))
    s.put('ld_wheel', (x + 11.5, y - 1.8), -14, 2.6, 5.0, force=True), s.put('ld_wheel', (336, 103.6), -8, 2.6, 5.0, force=True)
    s.puts([('ab_mill', -3, -6, 20, 2.2, 2.3), ('sacks', 1.6, -7.4, 0, .6, .8), ('sacks', 2.8, -5.8, 60, .6, .8), ('cart_wreck', -11, 3, 80, 1.5, 1.2)], (x, y))
    s.wall([(x - 9, y - 4), (x - 9, y - 13), (x + 6, y - 13)], 3.4)
    s.wall([(x + 6, y - 13), (x + 6, y - 9)], 2.2)
    s.farmstead((x - 36, y + 8), 0, 'a')
    # 수로: 마른 석관이 과수원을 지나 강으로
    line = [(222, 88), (262, 91), (310, 98), (360, 101), (408, 103)]
    n = 0
    while n * 11.6 < LineString(line).length - 6:
        p, q = K.B.along(line, n * 11.6 + .6, 0), K.B.along(line, n * 11.6 + 10.6, 0)
        c = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        if n % 4 != 3 and s.free(c, 1.6):
            s.props.append(K.B.prop('great_conduit', c, K.yaw_of(p, q)))
            s.block(K.B.path([p, q], 1.9, 'prop', h=1.6), LineString([p, q]).buffer(1.4))
        else:
            s.put('conduit_frag', c, K.yaw_of(p, q) + 25, 1.3, .8), s.put('rubble_a', (c[0] + 1.5, c[1] + 2.4), 0)
        n += 1
    s.find('w_stele_mill', 'stele', (x + 12, y - 8), '수로 나눔 비석', '수로 나눔 비석 탁본',
           '「첫 물은 왕의 밭에, 둘째 물은 마을에, 셋째 물은 강 건너 초소에. 등불이 켜진 동안 물은 끊기지 않는다.」 아래에 다른 손으로 새긴 줄. 「물이 끊긴 지 이레.」', yaw=45)
    s.find('w_rem_mill', 'remains', (x + 4, y - 10.6), '방앗간 벽의 셈', '방앗간 벽의 셈',
           '분필로 자루 수를 적었다. 「초소로 보낸 밀. 마흔 자루. 서른하나. 열둘. 이번 달은 셋.」 그 아래 새로 쓴 글. 「내일 다 같이 초소로 간다. 문지기 말대로 등은 끄고 간다.」', look='cellar', yaw=20)
    s.markers.append(dict(id='w_altar_mill', type='reward', reward='rune_altar', at=[272.0, 132.0], name='룬 제단'))


def orchard(s):
    s.farmstead((389.4, 80.8), 2, 'c')
    s.find('w_rem_orch', 'remains', (366, 46), '사다리 밑의 광주리', '사다리 밑의 광주리',
           '광주리 바닥에 마른 잣과 쪽지. 「마지막 나무는 따지 말 것. 누가 돌아오면 먹게.」 나무에는 아무것도 달려 있지 않다.', look='traveler_pack', yaw=60)
    s.find('w_cache_orch', 'cache', (322, 172), '과수원 끝 도구함', yaw=10)
    s.markers.append(dict(id='w_elite_orch', type='reward', reward='elite_chest', at=[352.0, 140.0], name='정예 무리', look='cart_pile', cache_name='과수원 일꾼의 수레'))


def hunters(s):
    """사냥꾼 둔덕: 침엽수가 짙어지는 언덕. 움막 하나와 덫, 가죽 걸이. 숲에서 내려온 짐승의 우두머리가 든 곳."""
    r = s.rng
    c = (318, -158)
    s.puts([('st_house_stub', 0, -5, 0, 2.8, 2.4), ('hide_rack', 6, -3, 200, .8, 1.8), ('hide_rack', -6.4, -2, 160, .8, 1.8), ('fire_pit', 1.5, 3, 0, .8, .5, dict(w=1.4)),
            ('log_bench', -.8, 5, 20, None, 0), ('st_stakes', 9, 3, 100, .5, 1.0), ('firewood', -4.4, 1.5, 70, .8, .8)], c)
    s.taken.append(Point(c).buffer(9))
    s.markers.append(dict(id='w_named_hunt', type='reward', reward='named', at=[376.0, -186.0], name='네임드'))
    zone_own.place(s, s.clip, only='w_hunt')                             # 나무를 채우기 앞서 다락 자리를 낸다
    for _ in range(2200):
        p = (r.uniform(302, 422), r.uniform(-218, -82))
        d = min(LineString(s.roads[k][0]).distance(Point(p)) for k in ('hamlet',))
        if d > 4.0 and s.free(p, 1.35):
            k = r.random()
            m = r.choice(['dead_pine_a', 'dead_pine_b', 'dead_pine_c', 'dead_tree_a'])
            if k < .8:
                s.put(m, p, r.uniform(0, 360), .45, 7.0)
                s.taken[-1] = Point(p).buffer(1.35)
            else:
                s.put(r.choice(['stump', 'fallen_log', 'boulder_big']), p, r.uniform(0, 360), .8, .9)
    s.find('w_rem_hunt', 'remains', (322.6, -153.6), '움막 앞의 덫줄', '움막 앞의 덫줄',
           '덫 열셋을 꿰어 놓은 줄. 열두 개는 닫혔는데 비어 있다. 「놈은 덫을 볼 줄 안다. 큰 놈이 먼저 밟아 보고 무리를 부른다.」', look='traveler_pack', yaw=45)


def bridge(s):
    """왕의 다리: 길이 72m, 반쯤 마른 강 위. 양 끝에 룬 고리 문. 가운데는 물러나던 이들이 짐수레로 막았던 자리."""
    a, b = (407, -33.3), (473, -35.7)
    y = K.yaw_of(a, b)
    s.landmarks.append(dict(id='king_bridge', look='causeway', at=[440.0, -34.5], size=[66.0, 12.6], h=5.2, yaw=y, solid=False, name='왕의 다리', gone=[[-1, 3], [1, 6], [1, 7]]))
    for side in (-1, 1):
        off = side * 6.1
        for i in range(11):
            t0, t1 = i / 11, (i + 1) / 11
            p = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + off) for t in (t0, t1)]
            broken = (side, i) in ((-1, 3), (1, 6), (1, 7))
            if not broken:
                s.block(K.B.path(p, .8, 'prop', h=1.1), LineString(p).buffer(.5))
    for i, t in enumerate((.04, .27, .5, .73, .96)):
        for side in (-1, 1):
            c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + side * 5.1)
            s.put('town_lamp', c, 90 if side < 0 else 270, .4, 3.4, force=True, **(dict(glow=[3.0, 1.2, 9.0, 'rune']) if i < 2 and side < 0 else {}))
    s.put('rt_ring_gate', (400, -33), y + 90), s.put('rt_ring_gate', (481, -36), y + 90)
    for gx, gy in ((400, -33), (481, -36)):
        for d in (-2.3, 2.3):
            s.block(K.B.circle((gx + .1 * d, gy + d), 1.2, 'prop', h=1.6), Point(gx, gy + d).buffer(1.4))
    s.puts([('cart_wreck', 4, 1.8, 100, 1.5, 1.2), ('crate', 1.4, 3.4, 10, .5, .9, dict(w=.9)), ('st_stakes', 10, -2.4, 80, .5, 1.0), ('ash_crawl', -9, -1.2, 270, .5, .5),
            ('ash_lying_a', 13, 2.2, 60, .5, .4), ('banner_pole', 7, -4.4, 90, .35, 3.3)], (440, -34.5))
    # 서쪽 다리목: 통행을 지키던 작은 터 / 동쪽 다리목: 무너진 수비 담
    s.wall([(388, -46), (388, -54), (380, -54)], 3.0), s.wall([(376, -46), (376, -50)], 1.4)
    s.puts([('st_oilstand', 383, -49, 20, .6, 1.4), ('barrel', 385.6, -51.6, 0, .45, 1.0, dict(w=.75)), ('ledger_stone', 380.6, -47.4, 45, None, 0)])
    s.wall([(494, -26), (494, -18), (502, -18)], 2.8), s.wall([(495, -48), (502, -52)], 2.0)
    s.puts([('statue_buried', 390, -21, 60, 1.0, 2.6), ('statue_buried', 493, -47, 300, 1.0, 2.6), ('st_stakes', 499, -31, 95, .5, 1.0), ('st_stakes', 499.6, -41, 85, .5, 1.0),
            ('ash_kneel', 497, -29, 200, .5, 1.0), ('weapon_rack', 497, -21, 180, .6, 2.0)])
    s.find('w_stele_king', 'stele', (389, -40.4), '왕의 다리 비석', '왕의 다리 비석 탁본',
           '「솔렌의 이름으로 이 다리를 잇는다. 등을 든 자는 누구나 건넌다.」 등이라는 글자만 손때로 닳아 반들거린다. 맨 아래 한 줄은 룬이다. 꼬리를 끌며 떨어지는 별.', yaw=45, look='stele_comet', flag='rub_king')
    s.find('w_rem_bridge', 'remains', (447.4, -31), '다리를 막은 수레', '다리를 막은 수레',
           '바퀴를 일부러 부쉈다. 초소 쪽에서 끌어다 놓은 자국이 있다. 난간 뒤에 화살통이 비어 있고, 바닥에 박힌 화살은 모두 밭머리 쪽을 향한다.', look='cart_pile', yaw=100)
    s.wall([(404, 111.6), (424, 112.8)], .8), s.wall([(450, 121.0), (484, 124.4)], .8)
    s.puts([('cairn', 392, 110, 0, .7, 1.5), ('rune_stone', 494, 128, 30, .6, 2.1)])


def war(s):
    """다리 건너: 초소에서 물러나며 세운 방책이 세 겹. 길을 따라 쓰러진 이들이 모두 다리 쪽을 보고 있다."""
    for n, (x, y, a) in enumerate(((522, -50, 110), (546, -60, 108), (572, -70, 105))):
        for off in (-13, -8.4, 8.4, 13):
            c = (x + off * math.cos(math.radians(a)), y + off * math.sin(math.radians(a)))
            s.put('st_stakes', c, -a, .5, 1.0, w=4.4)
        # 뜯어 온 문짝과 밥상으로 막은 방책이 길 양쪽 들까지 30m씩 이어진다. 가운데는 밀려 열렸고 군데군데 넘어갔다
        for off, t in ((-31.4, -9), (-26.2, 4), (-20.8, -5), (-15.6, 3), (-10.6, 0), (3.6, 14), (10.6, 0), (15.8, -4), (21.2, 6), (31.8, -7)):
            s.put('ld_barricade', (x + off * math.cos(math.radians(a)), y + off * math.sin(math.radians(a))), -a + 180 + t, 1.6, 1.7, force=True)
        s.put(('weapon_rack', 'banner_pole', 'cart_wreck')[n], (x + 5, y - 8), 200, (.6, .35, 1.5)[n], 1.6)
        s.put('ash_brazier', (x - 3, y + 7.4), 0, .8, 1.0)
        s.put('cart_wreck', (x - 5.2 * math.cos(math.radians(a)), y - 5.2 * math.sin(math.radians(a))), -a + 200, 1.5, 1.2, force=True)      # 길 가운데를 막았던 짐수레
    r = s.rng
    e = s.roads['king_e'][0]
    for d in range(10, 126, 9):
        s.put(r.choice(['ash_crawl', 'ash_lying_a', 'ash_kneel', 'ash_lying_b', 'ash_huddle']), K.B.along(e, d, r.choice([-1, 1]) * r.uniform(5.4, 9)), 270 + r.uniform(-30, 30), .5, .6)
    # 무덤 밭: 묻을 겨를이 있었던 첫 사흘
    for i in range(5):
        for j in range(3):
            c = (520 + i * 3.4, -128 - j * 4.4)
            s.put('grave_mound', c, r.uniform(-8, 8), .6, .5), s.put('grave_marker', (c[0] - .9, c[1]), 60, .25, 1.1)
    for x in (520, 523.6):                     # 파다 만 넷째 줄
        s.put('dirt_heap', (x, -141.4), 0, .7, .7)
    s.put('wayside_shrine', (529, -121.6), 20, .65, 1.5), s.put('dirt_heap', (540, -130), 0, .7, .7), s.put('dirt_heap', (541, -135), 0, .7, .7)
    s.markers.append(dict(id='w_fourth', type='spot', at=[523.6, -138.8], name='무덤 밭의 넷째 줄'))   # q_m02b 뒤 문지기가 있는 자리
    s.find('w_rem_grave', 'remains', (536.6, -123.6), '무덤 밭의 삽', '무덤 밭의 삽',
           '무덤이 열다섯. 넷째 줄은 파다 말았다. 삽자루에 묶은 천에 「나머지는 같이 묻어 줘」라고 적혀 있다.', look='shovel', yaw=20)
    # 꺼진 봉화
    x, y = BEACON
    s.landmarks.append(dict(id='west_beacon', look='tower', at=[x, y - 6], r=3.4, h=8, name='꺼진 봉화'))
    s.taken.append(Point(x, y - 6).buffer(4.6))
    s.puts([('ld_beacon', 5.5, -1.5, 20, 1.7, 3.0), ('ld_beacon', -24, 8, 80, 1.7, 3.0), ('ld_beacon', 27, -11, 140, 1.7, 3.0), ('ash_brazier', 6, -6, 0, .8, 1.0), ('firewood', 9.4, 1.6, 30, .8, .8), ('barrel', -6, -2, 0, .45, 1.0, dict(w=.75)), ('ash_kneel', 5, -6.4, 200, .5, 1.0)], (x, y))
    s.markers.append(dict(id='w_altar_beacon', type='reward', reward='rune_altar', at=[x - 14, y + 4], name='룬 제단'))
    s.find('w_rem_beacon', 'remains', (x + 5, y + 3.4), '봉화지기의 일지', '봉화지기의 일지',
           '「불 셋은 적. 불 둘은 사람. 오르반.」 「나흘째. 봉화가 꺼졌다. 냄비로 셋을 올렸다. 야영지에서 답이 없다.」 「열하루째. 지나가던 등 고치는 사람이 심지를 갈아 주었다. 불은 그릇 찬 사람이 와야 붙는다고 한다.」 「열아흐레째 밤. 다리로 여럿이 온다. 등이 없다. 둘을 올려도 대답을 안 한다. 셋을 올렸다. 군사들이 활을 쏘았다.」 「스무날째. 밀자루였다. 우리 먹으라고 가져온 밀이었다. 내가 셋을 올렸다.」', look='remains_kneel', yaw=45, flag='read_beacon')
    s.farmstead((568, 128), 5, 'c'), s.farmstead((682, 75), 4, 'c')
    s.markers.append(dict(id='w_named_east', type='reward', reward='named', at=[708.0, 30.0], name='네임드'))
    s.markers.append(dict(id='w_elite_east', type='reward', reward='elite_chest', at=[598.0, 34.0], name='정예 무리', look='traveler_pack', cache_name='달아나던 이들의 짐'))
    s.find('w_cache_east', 'cache', (678, 70), '무너진 부엌의 항아리', yaw=30, look='cellar')
    s.find('w_stele_east', 'stele', (716, -92), '길이 갈리는 비석', '길이 갈리는 비석 탁본',
           '화살표 셋. 「서, 왕의 다리.」「동, 성읍.」 남쪽을 가리키던 글자는 정으로 쪼아 지웠다.', yaw=45)


def post(s):
    """첫 초소: 왕의 길 북쪽 언덕의 여덟 모 보루. 남문이 길을 보고, 안에 마당·막사 둘·마구간·우물·무기고·봉화탑이 있다.
    (성훈 님 지적 17: 이름에 맞는 건물이 그 자리에 있을 것)"""
    x, y = POST
    o = lambda dx, dy: (x + dx, y + dy)
    ring = [o(-40, -16), o(-28, -27), o(28, -27), o(40, -16), o(40, 14), o(28, 26), o(-28, 26), o(-40, 14), o(-40, -16)]
    line = LineString(ring)
    gaps = unary_union([Point(603, y + 26).buffer(5.2), Point(630, y - 27).buffer(3.4), Point(x + 40, y + 2).buffer(4.0)])   # 남문 · 북쪽 쪽문 · 무너진 동쪽 담
    for w in K.lines(line.difference(gaps)):
        pts = [(round(a, 1), round(b, 1)) for a, b in w.coords]
        for p, q in zip(pts, pts[1:]):
            s.block(K.B.path([p, q], 2.4, 'rampart', h=4.2 if (p[1] + q[1]) / 2 < y + 10 else 2.2), LineString([p, q]).buffer(1.8))
    s.solid.append(line.buffer(9).difference(line.buffer(.1).envelope.intersection(Polygon(ring))).difference(line.buffer(2.2)).buffer(-.5))
    for n, (dx, dy) in enumerate(((-34, -20), (34, -20))):
        s.landmarks.append(dict(id=f'post_tower_{n}', look='tower', at=[x + dx, y + dy], r=3.4, h=8, name='초소 망루'))
        s.taken.append(Point(o(dx, dy)).buffer(4.8))
    s.landmarks.append(dict(id='fort_gate', look='gate', at=[603, y + 26], size=[7.6, 3], h=5.6, solid=False, name='초소 남문'))
    # 봉화탑(가운데) — 거점을 되찾으면 등불이 켜진다
    s.put('st_ringgate', o(0, -4), 0, 1.6, 4.0, force=True)
    s.lamp('lamp_fort', o(4.4, 1.4), '첫 초소')
    # 막사 둘: 지붕 없는 긴 방, 침상과 짐이 남음
    for bx in (-27, -9):
        s.wall([o(bx - 7, -13), o(bx - 7, -23), o(bx + 7, -23), o(bx + 7, -13)], 3.2)
        s.wall([o(bx - 7, -13), o(bx - 2.4, -13)], 1.1), s.wall([o(bx + 2.4, -13), o(bx + 7, -13)], 1.1)
        s.puts([('ab_bed', -4.6, -20.4, 0, .9, .7), ('ab_bed', -1.4, -20.4, 0, .9, .7), ('ab_bed', 4.4, -20.4, 0, .9, .7), ('crate', 5.4, -15, 15, .5, .9, dict(w=.9)),
                ('ruin_beam', 1, -17, 60, None, 0), ('st_stove', -5.6, -15.4, 90, .7, 1.2)], o(bx, 0))
    # 창고(막사와 무기고 사이): 밀 세 자루뿐 (퀘스트 「대답하는 불」)
    s.wall([o(1, -16.6), o(1, -23), o(9.4, -23), o(9.4, -16.6)], 2.6)
    s.puts([('sacks', 3.4, -21.2, 10, .6, .8), ('sacks', 4.9, -21.4, 70, .6, .8), ('sacks', 6.6, -20.8, 30, .6, .8)], POST)
    # 무기고(북동) · 마구간(남서) · 우물 · 훈련 마당
    s.wall([o(12, -14), o(12, -23), o(26, -23)], 3.2), s.wall([o(26, -23), o(26, -18)], 2.0)
    s.puts([('weapon_rack', 15, -21, 0, .6, 2.0), ('weapon_rack', 19, -21, 0, .6, 2.0), ('weapon_rack', 14, -17.6, 90, .6, 2.0), ('crate', 23.4, -20.6, 10, .5, .9, dict(w=.9)),
            ('st_well', 20, 2, 0, 1.6, 2.4), ('scaffold', 31, -9, 300, 1.2, 3.0), ('camp_tent', 27, 11, 240, 2.0, 2.3), ('fire_pit', 20, 12, 0, .8, .5, dict(w=1.4)),
            ('log_bench', 18, 14, 40, None, 0), ('hay_rot', -32, 8, 20, 1.2, 1.8, dict(w=2.8)), ('hay_rot', -28, 15, 80, 1.2, 1.8, dict(w=2.8)), ('cart_wreck', -20, 14, 10, 1.5, 1.2),
            ('banner_pole', -14, 21, 0, .35, 3.3), ('banner_pole', -4, 21, 0, .35, 3.3), ('ash_kneel', -7, 9, 180, .5, 1.0), ('ash_lying_a', 3, 13, 30, .5, .4),
            ('ash_crawl', -12, 3, 200, .5, .5), ('st_maptable', 9, -9, 20, 1.2, 1.0), ('st_stakes', -14, 31, 0, .5, 1.0), ('st_stakes', -2, 31, 0, .5, 1.0)], POST)
    s.fence(o(-37, 3), o(-24, 3), 'st_fence'), s.fence(o(-24, 3), o(-24, 18), 'st_fence', skip=(1,))
    s.markers.append(dict(id='w_post_named', type='reward', reward='named', at=[x + 12, y + 5], name='봉화지기 오르반', flag='orban', faction='post',
                          mobs=[['garrison_husk', 'named', 'orban']] + [['garrison_husk', '']] * 4))   # 불빛 하나·둘·셋(g1.3.332)
    s.markers.append(dict(id='w_post_chest', type='reward', reward='elite_chest', at=[x + 20, y - 17], name='정예 무리', look='cart_pile', cache_name='초소 무기고의 궤'))
    s.find('w_rem_post', 'remains', o(10.8, -6.2), '지도판 위의 명령서', '지도판 위의 명령서',
           '「봉화가 꺼져도 자리를 지킨다. 교대는 온다.」 서명 밑에 날마다 그은 금이 마흔한 개. 마지막 금들은 손톱으로 그었다.', look='ledger', yaw=20)
    s.find('w_rem_stable', 'remains', o(-30, 12.4), '비어 있는 마구간', '비어 있는 마구간', '고삐가 모두 풀려 있다. 말부터 보냈다. 구유에 새 짚을 넣어 두고.', look='cellar', yaw=60)
    s.find('w_rub_post', 'rubble', o(33.6, 4.6), '무너진 동쪽 담', yaw=0)
    s.find('w_hid_post', 'cache', o(33.6, 4.6), '담 밑의 수비대 궤짝', look='raider_crate', hidden_by='w_rub_post', yaw=0)


def north_south(s):
    s.farmstead((-28.6, -113), -6, 'c'), s.farmstead((54.8, -135), 5, 'b')
    s.find('f_rem2', 'remains', (9.6, -115), '길을 나선 전령', '길을 나선 전령',      # 등을 밝히면 빛 끝에 걸리는 자리(시트 12 첫30분_장면 fs_11)
           '편지 통은 비었고 봉인만 새것이다. 뜯은 사람이 다시 닫아 놓고 갔다. 통 안쪽에 급히 긁은 글씨. 「북쪽 숲이 저절로 빛난다. 등불도 없고 사람도 없다. 밝은데 하나도 따뜻하지 않다. 백성을 이리로 데려오면 안 된다.」',
           yaw=60, flag='item_dispatch')
    s.find('w_rem_seed', 'remains', (50.9, -161.1), '밭둑에 쓰러진 농부', '씨앗 한 줌',
           '씨앗 한 줌을 꼭 쥐고 있다. 반은 재가 됐다. 주머니 안쪽에 바늘로 글자를 수놓았다. 「봄보리. 물 많이 줄 것.」', yaw=70, flag='item_seed')
    s.find('w_stele_plenty', 'stele', (200, -74), '풍요 비석', '풍요 비석 탁본',
           '「해마다 첫 이삭을 이 돌 앞에 올린다. 등불이 닿는 땅에서 모두 배불리 먹기를.」 밑에 마른 이삭 한 묶음이 놓여 있다. 묶은 끈은 최근 것이다.', yaw=45)
    s.find('w_cache_north', 'cache', (104, -196), '밭둑 밑 씨앗 단지', yaw=30, look='cellar')
    s.farmstead((62, 91), 6, 'a')
    s.find('w_rem_south', 'remains', (22, 150), '남쪽 길의 이정표', '남쪽 길의 이정표',
           '「남쪽 나루까지 반나절.」 밑에 숯으로 덧쓴 글. 「나루는 물 밑에 있음.」', look='signpost', yaw=45)
    s.find('w_cache_south', 'cache', (112, 167), '돌담 틈의 꾸러미', yaw=200)
    s.markers.append(dict(id='w_elite_north', type='reward', reward='elite_chest', at=[150.0, -206.0], name='정예 무리', look='traveler_pack', cache_name='길 잃은 상단의 짐'))


def riverside(s):
    """강가: 물이 줄어 드러난 자갈 턱. 다리 서쪽은 나루터 사람들이 그물을 말리고 배를 묶던 자리, 수로가 강물을 끌던 머리, 동쪽은 물러나며 버린 짐."""
    # 서쪽 다리목 남쪽: 나루터(걸이 둘 · 움막 · 엎어 둔 통나무배 · 땔감)
    s.puts([('st_house_stub', -7, -3, 90, 2.6, 2.4), ('ld_nets', 1, -6, 200, 1.0, 1.9), ('ld_nets', 6.4, -4.6, 160, 1.0, 1.9), ('ld_boat', 6.4, 2.4, 75, 1.2, 1.2), ('ld_boat', 9.6, 7.4, 100, 1.2, 1.2),
            ('barrel', -2.6, -1.0, 0, .45, 1.0, dict(w=.75)), ('barrel', -3.4, .2, 0, .45, 1.0, dict(w=.75)), ('sacks', -3.2, 1.8, 30, .6, .8), ('fire_pit', 1.0, 1.6, 0, .8, .5, dict(w=1.4)),
            ('log_bench', -.6, 4.2, 15, None, 0), ('st_windbreak', -8, 4.6, 80, 1.0, 1.6), ('firewood', -5.4, 5.8, 20, .8, .8)], (409, -14))
    s.taken.append(Point(409, -14).buffer(9))
    s.wall([(425, -22), (425, -14)], 1.0), s.wall([(426, -10), (427, -1)], .8)
    # 물가를 따라: 그물 말뚝 · 매어 둔 자리 · 물에 쓸려 온 것
    r = s.rng
    bank = s.rivers[0]['pts']
    for side, start in ((-1, 6), (1, 20)):
        L = LineString(bank).length
        d = start
        while d < L - 8:
            c = K.B.along(bank, d, side * (17.4 + r.uniform(-.6, 2.2)))
            kind = r.choice([[('fallen_log', 0, 0, 20, None, 0), ('boulder_big', 2.6, .4, 60, .8, 1.0, dict(w=1.6))], [('ld_nets', 0, 0, 80, 1.0, 1.9)], [('ld_boat', 0, 0, 80, 1.2, 1.2), ('st_stakes', 3, 1.6, 20, .5, 1.0)],
                             [('boulder_big', 0, 0, 0, 1.1, 1.4, dict(w=2.2)), ('boulder_big', 2.0, 1.2, 120, .7, .9, dict(w=1.3)), ('stump', -1.8, 1.0, 0, None, 0)],
                             [('conduit_frag', 0, 0, 40, 1.3, .8)], [('ruin_beam', 0, 0, 100, None, 0), ('sacks', 1.8, .8, 30, .6, .8)], [('cairn', 0, 0, 0, .7, 1.5)]])
            if s.free(c, 2.2) and Y0 + 6 < c[1] < Y1 - 6:
                s.puts(kind, c, r.uniform(0, 360))
            d += r.uniform(11, 17)


def lamps(s):
    for i, c, n in (('lamp_post', (74, -21), '초소 길'), ('lamp_glade', (-2, -104), '북쪽 밭둑'), ('w_lamp_south', (20, 122), '남쪽 묵은 밭'), ('w_lamp_ham', (184, -46), '밭머리 마을'),
                    ('w_lamp_mill', (188, 66), '물레방아 들'), ('w_lamp_road', (286, -28), '왕의 길'), ('w_lamp_hunt', (302, -140), '사냥꾼 솔숲'), ('w_lamp_bridge', (393, -42), '왕의 다리'),
                    ('w_lamp_orch', (330, 119), '마른 과수원'), ('w_lamp_east', (512, -62), '다리 건너'), ('w_lamp_beacon', (514, -172), '꺼진 봉화'), ('w_lamp_far', (548, 98), '강 건너 남쪽'),
                    ('w_lamp_fields', (646, 52), '불탄 밭'), ('w_lamp_gate', (700, -88), '초소 너머'), ('w_lamp_nfar', (122, -108), '북쪽 갈림길'), ('w_lamp_sfar', (150, 112), '남쪽 갈림길'),
                    ('w_lamp_top', (226, -150), '묵은 밭 끝'), ('w_lamp_nroad', (27, -198), '북쪽 길 끝'), ('w_lamp_pine', (398, -192), '강가 솔숲'), ('w_lamp_wbank', (417, 60), '과수원 강둑'),
                    ('w_lamp_mill_s', (232, 176), '물 끊긴 밭'), ('w_lamp_ebank', (474, 160), '강 건너 나루터'), ('w_lamp_se', (722, 158), '불탄 밭 끝'), ('w_lamp_nboth', (650, -206), '초소 뒷길'),
                    ('w_lamp_sfields', (128, 162), '두 밭 사이'), ('w_lamp_ne', (738, -200), '성읍 쪽 밭'), ('w_lamp_efield', (742, 22), '돌 갈던 밭'), ('w_lamp_west', (-60, 30), '담 서쪽 밭'), ('w_lamp_burn', (578, 2), '불 놓은 밭')):
        s.lamp(i, c, n)


def roadside(s):
    s.row('rubble_a', s.roads['x_aqueduct'][0], 12, 1.7, 0, start=8), s.row('conduit_frag', s.roads['x_aqueduct'][0], 24, -1.9, 90, start=14)      # 수로 위 길: 떨어져 나간 물길 조각
    # 이웃 땅으로 이어지는 길 끝: 옛 왕의 이정돌 한 쌍과 부러진 기둥(어디로 가는 길인지 멀리서 보인다)
    for x, y, a in ((36, -219, 0), (38, 187, 0), (642, -219, 0), (756, -117, 90)):
        for i in (-1, 1):
            c = (x + i * 5.4 * math.cos(math.radians(a)), y + i * 5.4 * math.sin(math.radians(a)))
            s.put('rune_stone', c, 45 + a, .5, 2.1, force=True)
            s.put('broken_column' if i > 0 else 'cairn', (c[0] + i * 1.6 * math.cos(math.radians(a)), c[1] + i * 1.6 * math.sin(math.radians(a)) + 1), 0, .7, 1.8, force=True)
    e, w = s.roads['king_e'][0], s.roads['king_w'][0]
    s.row('town_lamp', w, 27, 5.6, 0, .35, 3.4, start=126, miss=.2, face=True)
    s.row('town_lamp', e, 27, 5.6, 0, .35, 3.4, start=14, miss=.45, face=True)
    s.row('rune_stone', w, 61, -5.9, 45, .5, 2.1, start=134)
    s.row('curb_stones', w, 14, 5.0, 0, start=120, miss=.4), s.row('curb_stones', w, 14, -5.0, 0, start=126, miss=.4)
    s.row('curb_stones', e, 14, 5.0, 0, start=6, miss=.4), s.row('curb_stones', e, 14, -5.0, 0, start=12, miss=.4)
    for k, st in (('north', 40), ('south', 40), ('mill', 26), ('hamlet', 80), ('link_n', 24), ('link_s', 24), ('farside', 30), ('fareast', 26), ('beacon', 26)):
        s.row('cairn', s.roads[k][0], 58, 3.8, 0, .6, 1.5, start=st)
        s.row('town_fence', s.roads[k][0], 31, -4.0, 0, .5, 1.2, start=st + 12, miss=.35)


W = lambda w: dict(w=w)
SMALL = {
    # 길가: 오가던 사람이 남긴 것
    'road': [[('log_bench', 0, 0, 0, None, 0), ('fire_pit', 1.2, 2.0, 0, .8, .5, W(1.4)), ('firewood', -1.8, 2.2, 60, .8, .8)], [('wayside_shrine', 0, 0, 0, .65, 1.5), ('flagstones', .4, 2.0, 30, None, 0)],
             [('cart_wreck', 0, 0, 30, 1.5, 1.2), ('sacks', 2.6, 1.0, 0, .6, .8), ('crate', 2.2, -1.0, 40, .5, .9, W(.9))], [('ledger_stone', 0, 0, 0, .7, 1.0), ('curb_stones', 2.2, .6, 10, None, 0)],
             [('curb_stones', 0, 0, 0, None, 0), ('rubble_a', 2.0, .8, 60, None, 0), ('flagstones', -2.0, .6, 80, None, 0)], [('traveler_pack', 0, 0, 40, .6, .6), ('ash_huddle', 1.6, .4, 200, .5, 1.0)],
             [('barrel', 0, 0, 0, .45, 1.0, W(.75)), ('barrel', .9, .5, 0, .45, 1.0, W(.75)), ('crate', -.9, .7, 15, .5, .9, W(.9)), ('crate', -.2, 1.5, 50, .5, .9, W(.8))]],
    # 밭머리: 일하던 자리
    'farm': [[('hay_rot', 0, 0, 0, 1.2, 1.8, W(2.8)), ('hay_rot', 2.6, 1, 70, 1.0, 1.6, W(2.2))], [('hay_rot', 0, 0, 0, 1.2, 1.8, W(2.8)), ('town_fence', -1, 3, 10, None, 0), ('barrel', 2.4, .4, 0, .45, 1.0, W(.75))],
             [('dead_tree_a', 0, 0, 0, .45, 6.0), ('log_bench', 1.4, 1.8, 20, None, 0), ('sacks', -1.4, 1.4, 0, .6, .8)], [('dead_tree_b', 0, 0, 0, .45, 6.0), ('boulder_big', 1.8, 1.4, 0, .8, 1.0, W(1.5)), ('stump', -2.2, .8, 0, None, 0)],
             [('dirt_heap', 0, 0, 0, .7, .7), ('dirt_heap', 1.6, .7, 70, .7, .7), ('town_fence', 2.6, 2.4, 20, None, 0)], [('st_windbreak', 0, 0, 20, 1.0, 1.6), ('firewood', 2.0, 1.0, 10, .8, .8)],
             [('fallen_log', 0, 0, 40, None, 0), ('stump', -2.6, 1, 0, None, 0), ('stump', 1.8, 2.0, 0, None, 0)], [('boulder_big', 0, 0, 0, 1.2, 1.8), ('boulder_big', 2.2, 1.2, 60, .8, 1.0, W(1.5)), ('cairn', -2, 1, 0, .6, 1.2)],
             [('st_sorter', 0, 0, 30, .9, 1.2), ('sacks', 1.8, .4, 0, .6, .8), ('sacks', 1.2, 1.6, 70, .6, .8)], [('garden_rows', 0, 0, 0, None, 0), ('garden_rows', 0, 2.4, 0, None, 0), ('town_fence', 0, 4.4, 0, None, 0)],
             [('conduit_frag', 0, 0, 30, 1.3, .8), ('rubble_a', 2.2, 1.2, 0, None, 0)], [('st_brickrow', 0, 0, 10, 1.1, .6), ('rubble_a', 2.2, .6, 40, None, 0), ('ruin_beam', -1.4, 1.8, 70, None, 0)]],
    'wood': [[('dead_pine_a', 0, 0, 0, .45, 7.0), ('dead_pine_b', 3, 1.5, 80, .45, 7.0), ('stump', -2, 2, 0, None, 0)], [('boulder_big', 0, 0, 0, 1.2, 1.8), ('fallen_log', 2.4, 2, 70, None, 0)],
             [('stump', 0, 0, 0, None, 0), ('stump', 1.8, .9, 0, None, 0), ('firewood', -1.6, 1.2, 40, .8, .8)], [('dead_tree_a', 0, 0, 0, .45, 6.0), ('boulder_big', 1.8, 1.4, 0, .8, 1.0, W(1.5))],
             [('hide_rack', 0, 0, 0, .8, 1.8), ('fire_pit', 2.0, 1.6, 0, .8, .5, W(1.4))], [('cairn', 0, 0, 0, .7, 1.5), ('fallen_log', -2, 1.4, 20, None, 0)]],
    'war': [[('ash_lying_a', 0, 0, 40, .5, .4), ('weapon_rack', 2.4, -1, 200, .6, 2.0)], [('st_stakes', 0, 0, 80, .5, 1.0), ('ash_crawl', 1.6, 2, 250, .5, .5)], [('rubble_b', 0, 0, 0, None, 0), ('ruin_beam', 1.4, 1, 70, None, 0)],
            [('dead_tree_c', 0, 0, 0, .45, 6.0), ('dirt_heap', 2, 1, 0, .7, .7)], [('cart_wreck', 0, 0, 40, 1.5, 1.2), ('traveler_pack', 2.4, .8, 0, .6, .6)], [('broken_column', 0, 0, 0, .8, 1.8), ('rubble_a', 2, .6, 0, None, 0)],
            [('ash_brazier', 0, 0, 0, .8, 1.0), ('ash_kneel', 1.6, 1, 220, .5, 1.0)], [('boulder_big', 0, 0, 0, 1.2, 1.8), ('rubble_a', 2.0, .8, 0, None, 0)], [('banner_pole', 0, 0, 0, .35, 3.3), ('crate', 1.4, .8, 30, .5, .9, W(.9)), ('sacks', -1.2, 1, 0, .6, .8)],
            [('grave_mound', 0, 0, 0, .6, .5), ('grave_marker', -.9, 0, 60, .25, 1.1), ('grave_mound', 2.0, .4, 10, .6, .5)], [('st_stakes', 0, 0, 0, .5, 1.0), ('st_stakes', 3.4, .6, 20, .5, 1.0), ('dirt_heap', 1.6, -1.6, 0, .7, .7)]],
    'fort': [[('crate', 0, 0, 10, .5, .9, W(.9)), ('crate', 1.1, .1, 30, .5, .9, W(.9)), ('barrel', .4, 1.1, 0, .45, 1.0, W(.75))], [('weapon_rack', 0, 0, 0, .6, 2.0), ('sacks', 1.8, .6, 0, .6, .8)], [('ash_brazier', 0, 0, 0, .8, 1.0), ('log_bench', 1.8, 1.0, 60, None, 0)],
             [('ash_kneel', 0, 0, 0, .5, 1.0), ('banner_pole', 1.4, -.4, 0, .35, 3.3)], [('rubble_b', 0, 0, 0, None, 0), ('ruin_beam', 1.8, .8, 50, None, 0)], [('flagstones', 0, 0, 0, None, 0), ('ash_lying_b', 1.2, 1.0, 120, .5, .4)], [('st_stakes', 0, 0, 0, .5, 1.0), ('st_stakes', 0, 2.2, 0, .5, 1.0)]],
}


# 구역 이름이 화면에 보이게 하는 것(성훈 님 12-22 「이름과 맵배경이 너무 안 어울리는걸?」): (앞부분이 같으면 셈하는 모델, 곡식 종류)
SIGNS = {
    'z13': (('ld_sheaves', 'ld_scare', 'st_lamptower', 'garden_rows', 'cauldron'), ('grain',)),
    'w_north': (('ld_sheaves', 'hay_rot', 'st_house'), ('stubble', 'dead')),
    'w_south': (('hay_rot', 'st_house'), ('dead', 'stubble')),
    'w_ham': (('st_house', 'garden_rows', 'st_well', 'laundry_line', 'st_longtable', 'st_kiln'), ('stubble',)),
    'w_mill': (('ld_wheel', 'fd_flume', 'great_conduit', 'conduit_frag', 'ab_mill', 'nm_millstone', 'ld_sheaves'), ()),
    'w_hunt': (('dead_pine', 'hide_rack', 'st_house'), ()),
    'w_orch': (('ld_fruit', 'ld_ladder'), ()),
    'w_bridge': (('ld_boat', 'ld_nets', 'st_ringgate'), ()),
    'w_war': (('ld_barricade', 'st_stakes', 'weapon_rack'), ()),
    'w_beacon': (('ld_beacon', 'grave_mound', 'ash_brazier'), ()),
    'w_burn': (('nothing',), ('char',)),
    'w_post': (('ab_bed', 'weapon_rack', 'st_stakes', 'banner_pole', 'ash_brazier', 'hay_rot'), ()),
    'w_east': (('rt_shard', 'conduit_frag', 'great_conduit'), ('dead', 'char')),
}


def signs(s, clip, table=SIGNS, adder=None, marks=('w_post', 'w_bridge', 'w_beacon')):
    """이름을 말해 주는 것이 9m 안에 없는 자리를 찾아 그 구역의 것을 더 놓는다. 다 놓은 뒤 구역마다 몇 %가 채워졌는지 돌려준다.
    다른 장은 table(구역 → 이름을 말하는 모델·곡식)과 adder(그 구역의 묶음 하나를 놓는 함수), marks(담·큰 것도 이름으로 치는 구역)를 넘긴다."""
    r = s.rng
    B_ = K.Polygon
    seen = {}
    for z in s.zones:
        ms, ks = table[z['id']]
        seen[z['id']] = [Point(p['at'][0], p['at'][1]) for p in s.props if p['m'].startswith(ms)] + [B_(c['pts']) for c in s.crops if c['kind'] in ks]
        if z['id'] in marks:
            seen[z['id']] += [Point(l['at']) for l in s.landmarks if z['poly'].contains(Point(l['at']))] + [LineString(b['pts']) for b in s.blocks if b.get('look') == 'rampart']
    solid = unary_union(s.solid)

    def add(z, c):
        """그 구역의 묶음 하나. 놓았으면 놓은 모양을 돌려준다."""
        d = r.uniform(-9, 9)
        T = lambda x, y: K.turn((c[0] + x, c[1] + y), c, d)
        ok = False
        if z in ('z13', 'w_north', 'w_south', 'w_burn', 'w_east', 'w_ham'):
            kind = {'z13': 'grain', 'w_north': 'stubble', 'w_south': 'dead', 'w_burn': 'char', 'w_east': 'dead', 'w_ham': 'stubble'}[z]
            if z == 'w_ham' and r.random() < .6:
                for i in range(3):
                    s.put('garden_rows', T(0, (i - 1) * 2.3), -d)
                s.put('town_fence', T(0, 4.3), -d)
                return Point(c)
            for w, h in ((14, 10), (11, 8), (8, 6)):
                if s.patch(c, d, w, h, kind, fence=r.choice((0, 2, 3)) if z != 'w_burn' else 0):
                    if z == 'z13':
                        s.put('ld_sheaves', T(w / 2 + 1.2, 0), r.uniform(0, 360), .9, 1.4)
                    elif z == 'w_north' and r.random() < .5:
                        s.put('ld_sheaves', T(-w / 2 - 1.2, 1), r.uniform(0, 360), .9, 1.4)
                    elif z == 'w_east' and r.random() < .35:
                        s.put('conduit_frag', T(1, -h / 2 - 1), r.uniform(0, 360), 1.3, .8)
                    return B_(s.crops[-1]['pts'])
            return None
        if z == 'w_mill':                         # 물을 끌던 나무 물길(셋에 둘)이나 옛 도관 토막 한 줄, 곁에 맷돌
            old = r.random() < .34
            if not old:
                ok = bool(s.put('fd_flume', T(0, r.uniform(-.4, .4)), -d + r.uniform(-8, 8), 2.4, 1.4))
            for i in (-1, 0, 1) if old else ():
                ok |= bool(s.put('conduit_frag', T(i * 3.6, r.uniform(-.4, .4)), -d + 90 + r.uniform(-8, 8), 1.2, .8))
            ok |= bool(r.random() < .25 and s.put('ab_mill', T(2, 3.4), r.uniform(0, 360), 1.2, 1.2))
            return LineString([T(-5, 0), T(5, 0)]) if ok else None
        elif z == 'w_hunt':
            for i in range(5):
                q = T(r.uniform(-5, 5), r.uniform(-4, 4))
                if s.put(r.choice(['dead_pine_a', 'dead_pine_b', 'dead_pine_c']), q, r.uniform(0, 360), .45, 7.0):
                    s.taken[-1] = Point(q).buffer(1.7)
                    ok = True
        elif z == 'w_orch':
            for i in (-1, 0, 1):
                for j in (-.5, .5):
                    ok |= bool(s.put(r.choice(['ld_fruit_a', 'ld_fruit_a', 'ld_fruit_b']), T(i * 6.4, j * 6.4), r.uniform(0, 360), .4, 3.0, w=r.uniform(4, 4.8)))
        elif z == 'w_bridge':
            ok = s.put(r.choice(['ld_nets', 'ld_boat']), c, 80 + d, 1.0, 1.4)
        elif z == 'w_war':
            ok = s.put('ld_barricade', c, 180 + d + 70, 1.6, 1.7)
            s.put('st_stakes', T(3.4, 1), -d + 70, .5, 1.0), s.put(r.choice(['ash_crawl', 'ash_lying_a']), T(-2.6, 2), 270 + d, .5, .5)
        elif z == 'w_beacon':
            if r.random() < .4:
                ok = s.put('ash_brazier', c, 0, .8, 1.0)
                s.put('firewood', T(2, .6), 30, .8, .8), s.put('firewood', T(2.2, 2.2), 50, .8, .8), s.put('ash_kneel', T(-1.6, .8), 90, .5, 1.0)
            else:                                 # 묻을 겨를이 있던 첫 사흘의 무덤이 여기까지 이어진다
                for i in range(r.choice((2, 3, 4))):
                    q = T((i % 2) * 3.0, (i // 2) * 3.6)
                    ok |= bool(s.put('grave_mound', q, -d, .6, .5))
                    s.put('grave_marker', (q[0] - .9, q[1]), 60, .25, 1.1)
        elif z == 'w_post':
            it = r.choice([[('weapon_rack', 0, 0, 0, .6, 2.0), ('crate', 1.8, .4, 10, .5, .9, W(.9)), ('crate', 2.7, .8, 40, .5, .9, W(.9))], [('banner_pole', 0, 0, 0, .35, 3.3), ('ash_kneel', 1.4, .6, 200, .5, 1.0), ('ash_brazier', -1.8, .8, 0, .8, 1.0)],
                           [('st_stakes', 0, 0, 0, .5, 1.0), ('st_stakes', 3.4, .4, 8, .5, 1.0), ('ash_lying_b', 1.6, 1.8, 120, .5, .4)], [('ab_bed', 0, 0, 0, .9, .7), ('ab_bed', 2.2, .1, 4, .9, .7), ('sacks', 4.2, .4, 20, .6, .8)]])
            if s.free(c, 1.6):
                s.puts(it, c, d)
                ok = True
        return Point(c) if ok else None

    add = adder or add
    out = {}
    before_ = Polygon()                              # 먼저 적은 구역이 이긴다(마지막 구역은 장 전체를 덮으므로 빼지 않으면 그 구역 것이 온 장에 놓인다)
    for z in s.zones:
        i = z['id']
        own = z['poly'].difference(before_).intersection(clip).difference(solid)
        before_ = unary_union([before_, z['poly']])
        x0, y0, x1, y1 = own.bounds
        grid = [(x + (y // 5 % 2) * 2.5, y) for y in range(int(y0) + 3, int(y1), 5) for x in range(int(x0) + 3, int(x1), 5) if own.contains(Point(x + (y // 5 % 2) * 2.5, y))]
        spots = shapely.points(np.array(grid, float).reshape(-1, 2))
        gap = np.full(len(grid), 99.0)               # 자리마다 이름을 말하는 것까지의 거리
        for g in seen[i]:
            np.minimum(gap, shapely.distance(g, spots), out=gap)
        lack = lambda: [k for k in range(len(grid)) if gap[k] > 9.0]
        before = len(lack())
        for _ in range(4):
            todo = lack()
            r.shuffle(todo)
            for k in todo:
                if gap[k] > 9.0:
                    c = grid[k]
                    g = add(i, (c[0] + r.uniform(-3, 3), c[1] + r.uniform(-3, 3)))
                    if g is not None:
                        np.minimum(gap, shapely.distance(g, spots), out=gap)
        out[z['name']] = (round(100 - 100 * before / max(1, len(grid))), round(100 - 100 * len(lack()) / max(1, len(grid))))
    return out


def small_kind(z, road, r):
    """빈 곳을 채울 묶음의 종류."""
    return 'fort' if z == 'w_post' else 'war' if z in ('w_war', 'w_beacon', 'w_burn') else 'road' if road() and r.random() < .7 else 'wood' if z == 'w_hunt' else 'farm'


def fill(s, clip, area=(X0, Y0, X1, Y1), kind_of=small_kind, small=SMALL):
    """한 화면(22 x 16m)에 볼거리가 적어도 둘은 들어오게, 빈 곳에만 그 땅에 맞는 작은 묶음을 하나씩.
    길가 9m 안은 길의 것, 밭은 밭의 것, 숲·싸움터·초소는 저마다의 것. 같은 묶음은 40m 안에 두 번 나오지 않는다."""
    r = s.rng
    X0, Y0, X1, Y1 = area
    cell = {}
    for q in [p['at'] for p in s.props] + [m['at'] for m in s.markers] + [l['at'] for l in s.landmarks]:
        cell.setdefault((int(q[0] // 10), int(q[1] // 10)), []).append(q)
    solid = unary_union(s.solid)
    ways = unary_union([LineString(p).buffer(w / 2 + 7) for p, w, _, _ in s.roads.values()])
    used, n = [], 0
    for y in range(Y0 + 8, Y1 - 4, 7):
        for x in range(X0 + 8, X1 - 4, 7):
            c = (x + r.uniform(-2.5, 2.5), y + r.uniform(-2.5, 2.5))
            if not clip.contains(Point(c)) or solid.contains(Point(c)):
                continue
            k = (int(c[0] // 10), int(c[1] // 10))
            if any(math.dist(q, c) < 9.0 for i in (-1, 0, 1) for j in (-1, 0, 1) for q in cell.get((k[0] + i, k[1] + j), [])):
                continue
            z = next((z['id'] for z in s.zones if z['poly'].contains(Point(c))), 'w_ham')
            kind = kind_of(z, lambda: ways.contains(Point(c)), r)
            near = {t for q, t in used if math.dist(q, c) < 40}
            pool = [i for i in range(len(small[kind])) if (kind, i) not in near] or list(range(len(small[kind])))
            if not s.free(c, 2.4):
                continue
            i = r.choice(pool)
            s.puts(small[kind][i], c, r.uniform(0, 360))
            used.append((c, (kind, i)))
            cell.setdefault(k, []).append(c)
            n += 1
    # 묶음이 못 들어간 좁은 가장자리: 12m 안에 아무것도 없으면 하나만
    spots = {}
    for p in s.props:
        spots.setdefault((int(p['at'][0] // 11), int(p['at'][1] // 11)), []).append(p['at'])
    lone = lambda x, y: all(math.dist(q, (x, y)) > 11.0 for i in (-1, 0, 1) for j in (-1, 0, 1) for q in spots.get((x // 11 + i, y // 11 + j), []))
    for y in range(Y0 + 5, Y1 - 3, 5):
        for x in range(X0 + 5, X1 - 3, 5):
            if clip.contains(Point(x, y)) and not solid.contains(Point(x, y)) and lone(x, y):
                if s.put(r.choice(['boulder_big', 'stump', 'dead_tree_b', 'cairn']), (x, y), r.uniform(0, 360), .6, 1.2):
                    spots.setdefault((x // 11, y // 11), []).append((x, y))
                    n += 1
    return n


def build(b, map_id='ash_01'):
    K.B = b
    s = K.Sheet(map_id, '잿빛 들판', 41)
    rng = s.rng
    zones(s)
    roads(s)
    river = s.river('grey_river', [K.at(*p) for p in ((340, 170), (374, 262))] + [(424, -200), (418, -138), (432, -84), (441, -34), (452, 20), (452, 66), (442, 118), (424, 168), (410, 224)], 27.0, 4.6, 9.0)
    rim = [K.lump((x, y), rng.uniform(13, 22), rng) for x, y in
           [(i, e) for e in (Y0, Y1) for i in range(X0, X1 + 20, 26)] + [(e, i) for e in (X0, X1) for i in range(Y0, Y1 + 20, 26)]]
    clip = box(X0, Y0, X1, Y1).difference(unary_union(rim).difference(unary_union([LineString(p).buffer(w / 2 + 3) for p, w, _, _ in s.roads.values()])))
    import ash_rest      # 이음매 표(LINKS): 다음 장과 겹치는 길 끝(넘는 순간 땅이 이어져 보이게)과 넘어가는 선
    clip = ash_rest.link(s, clip)
    s.clip = clip
    camp_land(s)
    s.taken.append(LineString(river).buffer(15))
    bridge(s), post(s), riverside(s)
    lamps(s)
    watch(s), hamlet(s), mill(s), orchard(s), north_south(s), war(s), hunters(s)
    fields(s)
    # 밭도 길도 아닌 곳의 둔덕: 열린 곳이 한 화면의 두 배를 넘지 않게
    zone_own.place(s, clip, skip='w_hunt')
    busy = unary_union([LineString(p).buffer(w / 2 + 6) for p, w, _, _ in s.roads.values()] + [t.buffer(4) for t in s.taken] + s.solid + [p for p, _, _ in s.plots])
    for y in range(Y0 + 16, Y1, 30):
        for x in range(X0 + 16, X1, 34):
            c = (x + rng.uniform(-8, 8), y + rng.uniform(-7, 7))
            m = K.lump(c, rng.uniform(5, 9), rng)
            if not m.intersects(busy):
                s.solid.append(m)
    s.props += b.camp_props() + b.gate_walk(b.camp_npcs()) + b.camp_outskirts() + b.camp_animals()
    home = settle_maps.camp_guests()
    settle_maps.murmur(home)
    s.props += b.story_npcs((74, -21), [(66, -15), (44, -13.5), (30, -13.4)]) + home + b.freed_npcs() + b.cart_crew() + b.mine_four()
    ash_rest.guests(s, clip, lost_guard=[(560, -40), (690, -70), (520, -130)])
    s.blocks += b.camp_blocks()
    ash_rest.fill_open(s, clip, 16.0)
    ash_rest.fill_lamps(s, clip, 112.0)
    roadside(s)
    print('이름이 보이는 자리(%, 전 → 후):', signs(s, clip))
    s.filled = fill(s, clip)
    s.put('fallen_log', (786, -107), 30, .9, .8)   # 초소 앞 공터 한가운데가 휑했다(볼거리까지 19.5m)
    s.put('stump', (789, -104), 0, .5, .6)
    s.landmarks += [
        dict(id='camp', look='camp_gate', at=[0.9, -12], size=[2.6, 6.4], h=5, yaw=90, solid=False, name='잿불 야영지'),
        dict(id='camp_n', look='camp_gate', at=[-4.0, -27.6], size=[6.4, 2.6], h=5, yaw=180, solid=False, name='잿불 야영지 북문'),
        dict(id='camp_s', look='camp_gate', at=[-13.5, 1.6], size=[6.4, 2.6], h=5, yaw=0, solid=False, name='잿불 야영지 남문'),
        dict(id='camp_w', look='camp_gate', at=[-30.6, -6.0], size=[2.6, 6.4], h=5, yaw=270, solid=False, name='잿불 야영지 서문')]
    # 「대답하는 불」(g1.3.345): 다리를 등지고 선 죽은 군사 열, 봉화를 보고 야영지에서 온 세 사람
    s.markers.append(dict(id='w_watchdead', type='reward', reward='watch', at=[516.0, -49.0], name='등진 병사들', faction='post', need='m02b_ask&!orban',
                          stand=dict(cols=5, gap=1.7, face=-20), mobs=[['garrison_husk', '']] * 10))
    s.props += b.outpost_npcs(POST)
    # 룬 금고 상자(12-23 성훈 님: 금고는 대장장이 일이 아니라 따로) — 두르간 화로와 해독가 사이 빈터. 모양은 지금 있는 룬 궤짝
    s.markers.append(b.find('camp_vault', 'vault', (-26.2, -17.2), '룬 금고 상자', look='rune_case', yaw=130))
    camp = b.camp_ground()
    m = s.build(b.CAMP_SPAWN, '잿불 야영지에서 왕의 길을 따라 밭과 다리를 지나 첫 초소까지. 강을 건너면 등이 꺼진 땅이다.', clip, camp,
                dict(id='z0', name='잿불 야영지', areas=[a['id'] for a in camp]))
    m['_filled'], m['groups'] = s.filled, s.groups
    return m
