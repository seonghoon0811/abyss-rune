"""잿빛 들판 둘째 장: 첫 초소 너머 갈림길 → 돌담 목장과 버려진 장원 → 늦불 마을 → 성읍 남문 앞 (큰 판 가운데 740 x 568m).

땅의 까닭: 왕의 길은 갈림길에서 북으로 꺾여 성읍 남문에 닿고, 장사꾼은 갈림길에서 남쪽 길로 늦불 마을에 가 곡식을 샀다.
갈림길과 마을 사이 땅은 장원 하나의 것이었다: 마른 언덕은 돌담을 쳐 양을 먹였고, 낮은 곳은 밭, 물이 고이는 곳은 갈대밭.
성읍이 닫힌 날 사람들이 남문 앞에 몰려 며칠을 기다리다 그대로 재가 되었다. 순례자는 마을 북쪽 길로 언덕 비석을 지나 수도원에 갔다.
등탑이 하나 남은 늦불 마을만 아직 밭을 일구고, 남쪽 상단길은 약탈단이 끊었다.
세력: 장원·목장·갈대밭·언덕 = 짐승 / 남문 앞·성벽 밑 = 등이 꺼진 성읍의 망자 / 남쪽 상단길 = 사슬 약탈단 / 마을 = 사람."""
import math

import ash_kit as K
import ash_west as W
import scenes
import water
import settle_maps
from ash_kit import LineString, Point, Polygon, box, unary_union
import zone_own

X0, Y0, X1, Y1 = 744, -200, 1484, 372
LATE = (1300.0, 114.0)
MANOR = (884.0, 214.0)
PILG = (1160.0, -52.0)
GATE = (992.0, -170.0)


def roads(s):
    s.road('king', [(650, -86), (700, -101), (762, -117), (800, -120), (840, -104), (858, -62), (880, -14), (922, 6), (964, -16), (985, -72), (991, -126), (992, -170), (994, -204)], 9.0, 'road')
    s.road('trade', [(858, -62), (850, -20), (846, 30), (868, 88), (930, 134), (994, 146), (1062, 112), (1138, 80), (1210, 94), (1272, 113)], 6.5, 'road')
    s.road('pilgrim', [(985, -72), (1060, -66), (1156, -66), (1236, -40), (1306, -20), (1390, -50), (1446, -82), (1484, -94), (1524, -98)], 6.0, 'road')
    s.road('lane_n', [(1306, -20), (1314, 24), (1311, 60), (1309, 86)], 4.8, 'trail')
    s.road('trade2', [(1210, 94), (1232, 150), (1280, 186), (1346, 226), (1396, 296), (1430, 340), (1440, 374), (1444, 410)], 6.0, 'road')
    s.road('ore', [(994, 146), (1036, 204), (1090, 262), (1126, 300), (1150, 346), (1156, 374), (1158, 410)], 5.0)
    s.road('farm', [(868, 88), (842, 140), (846, 214), (878, 276), (958, 304), (1036, 292), (1090, 262)], 5.0)
    s.road('hill', [(1390, -50), (1424, 14), (1440, 84), (1424, 158), (1384, 206), (1346, 226)], 4.5)
    s.road('wall', [(991, -118), (1070, -124), (1170, -118), (1270, -132), (1370, -134), (1446, -82)], 4.5)
    s.road('west', [(846, 30), (800, 20), (768, 60), (776, 130), (816, 160), (842, 140)], 4.5)
    s.road('camp', [(840, -104), (872, -150), (930, -168), (992, -150)], 4.5)
    s.road('past', [(964, -16), (1010, 30), (1040, 78), (1062, 112)], 4.5)
    s.road('manor', [(846, 214), (884, 214)], 6.0, 'road', soft=False)
    s.road('pilg_s', [(1156, -66), (1150, 0), (1138, 80)], 4.5)
    s.nogo += [Point(LATE).buffer(23)]


def zones(s):
    beasts, dead, chain = dict(faction='beasts'), dict(faction='dead'), dict(faction='raiders')
    z = s.zone
    z('m_light', '늦불 보리밭', [(1212, 44), (1396, 44), (1396, 186), (1212, 186)], 'grass', 'bank', 'grass', air='gold', packs=0, faction='strays')
    z('m_gate', '성문 앞 피난 터', [(866, -240), (1096, -240), (1096, -92), (1010, -52), (940, -46), (900, -80), (866, -84)], 'grass', 'ruin', 'gravel', air='war', gap=19, packs=9, **dead)
    z('m_wall', '무너진 성벽 밑', [(1096, -240), (1540, -240), (1540, -118), (1430, -106), (1096, -92)], 'grass', 'ruin', 'moss', air='beacon', gap=19, packs=13, **dead)
    z('m_pilg', '순례자 쉼터', [(1096, -150), (1346, -150), (1346, 50), (1096, 50)], 'grass', 'bank', 'grass', air='pilgrim', gap=23, packs=6, **beasts)
    z('m_hill', '꺾인 비석 언덕', [(1346, -150), (1540, -150), (1540, 210), (1396, 210), (1396, 44), (1346, 44)], 'grass', 'rocks', 'gravel', air='crow', gap=19, packs=14, **beasts)
    z('m_cart', '끊긴 상단길', [(1200, 186), (1396, 186), (1396, 210), (1540, 210), (1540, 420), (1200, 420)], 'grass', 'bank', 'gravel', air='caravan', gap=20, packs=12, **chain)
    z('m_reed', '갈대 습지', [(1016, 154), (1096, 100), (1096, 40), (1212, 40), (1212, 186), (1200, 186), (1200, 420), (1016, 420)], 'grass', 'forest', 'moss', air='reed', gap=20, packs=12, **beasts)
    z('m_farm', '버려진 장원', [(690, 86), (1000, 86), (1016, 154), (1016, 420), (690, 420)], 'grass', 'bank', 'grass', air='hamlet', gap=20, packs=17, **beasts)
    z('m_past', '돌담 목장', [(886, -110), (1096, -110), (1096, 100), (1016, 154), (1000, 86), (886, 86)], 'grass', 'bank', 'grass', air='pasture', gap=20, packs=10, **beasts)
    z('m_cross', '갈림길 이정돌', [(690, -240), (890, -240), (890, 90), (690, 90)], 'grass', 'rocks', 'grass', air='stubble', gap=20, packs=11, **beasts)


def village(s):
    """늦불 마을: 옛 들판에서 만든 마을(settle_maps)을 그대로 옮겨 오고, 둘레에 사는 집 여섯과 곳간을 더 둔다."""
    dx, dy = LATE[0] - settle_maps.LATE[0], LATE[1] - settle_maps.LATE[1]

    def mv(o, key=None):
        if isinstance(o, dict):
            return {k: mv(v, k) for k, v in o.items()}
        if key in ('at', 'c', 'home') and len(o) == 2:
            return [round(o[0] + dx, 2), round(o[1] + dy, 2)]
        if key == 'pts':
            return [[round(p[0] + dx, 2), round(p[1] + dy, 2)] for p in o]
        if key == 'water':
            return [round(o[0] + dx, 2), round(o[1] + dy, 2), round(o[2] + dx, 2), round(o[3] + dy, 2), o[4]]
        if key in ('loop', 'carry'):
            return [round(o[0] + dx, 2), round(o[1] + dy, 2), *o[2:]]
        if key == 'rounds':
            return [[r[0], round(r[1] + dx, 2), round(r[2] + dy, 2), r[3]] for r in o]
        return o
    a, b, p, m, z = settle_maps.late_village()
    a, b, p, m = ([mv(o) for o in q] for q in (a, b, p, m))
    settle_maps.murmur(p)
    # 옛 마을의 바깥 밭 줄(담에서 3~7m)은 두고, 길과 겹치는 것만 뺀다
    ways = unary_union([LineString(r[0]).buffer(r[1] / 2 + .4) for r in s.roads.values()])
    p = [q for q in p if not (q['m'] in ('garden_rows', 'field_dead', 'st_fence') and ways.contains(Point(q['at'])))]
    s.props += p
    s.blocks += b
    s.markers += m
    yard = Polygon([(LATE[0] + 21.6 * math.cos(t * math.pi / 14), LATE[1] + 18.6 * math.sin(t * math.pi / 14)) for t in range(28)])
    s.solid.append(yard)
    s.taken.append(yard.buffer(8.5))
    # 담 밖 새 집: 마을 길 양쪽. 불이 든 집은 지금 사는 집이다
    lane, trade = s.roads['lane_n'][0], s.roads['trade'][0]
    for c, deg, trade_, flip in (((1291, 36), -84, 'grain', False), ((1335, 40), 88, 'weaver', True), ((1290, 62), -84, 'herder', True), ((1334, 66), 88, 'kiln', False),
                                 ((1238, 80), 4, 'tanner', True), ((1244, 126), 176, 'elder', False)):
        s.home(c, deg, trade_, flip, lived=True, front=5.0)
        s.light(K.turn((c[0] + 3.0, c[1] + 6.6), c, deg))
    for x, y in ((1268, 100), (1268, 126), (1322, 78), (1346, 128), (1300, 158), (1222, 82), (1318, 8), (1246, 164)):
        s.put('st_lamptower' if (x, y) in ((1346, 128), (1300, 158), (1318, 8)) else 'rune_lamp', (x, y), 45, .6, 4.0 if y in (128, 158, 8) else 2.6, force=True,
              **(dict(glow=[4.0, 1.2, 10.0, 'ember']) if (x, y) in ((1346, 128), (1300, 158), (1318, 8)) else dict(lit=True)))
    # 마을 북쪽 어귀의 파수와 곡식 싣는 수레
    npc = K.B.npc
    s.puts([('st_stakes', -5.4, 0, 8, .5, 1.0), ('st_stakes', 6.0, .6, -6, .5, 1.0), ('ward_post', -3.2, 1.8, 0, .3, 1.9), ('ward_post', 3.6, 2.0, 0, .3, 1.9), ('fire_pit', 6.4, 5.2, 0, .8, .5, dict(w=1.4, fire=True)), ('log_bench', 7.6, 3.4, 0, None, 0)], (1312, 4))
    s.puts([('merchant_wagon', 0, 0, 96, 1.7, 2.2), ('sacks', 3.2, 1.4, 20, .6, .8), ('sacks', 4.2, .6, 70, .6, .8), ('crate', -2.8, 1.6, 15, .5, .9, dict(w=.9))], (1230, 104))
    s.props += [
        npc('npc_coat_m', 'look_around', (1310.4, 2.0), (1306, -40), name='마을 파수', hold='lantern', tint=[.72, .62, .5], routine=['idle'],
            lines=['북쪽 언덕 까마귀가 어제부터 조용해.', '성문 쪽으로는 가지 마. 거기 사람들은 이제 사람이 아니야.']),
        npc('npc_coat_f', 'sit_idle', (1319.6, 7.6), (1318.4, 9.2), name='마을 파수', tint=[.66, .6, .54], routine=['sit_nod'], phase=1.1, lines=['장원 돌담 너머에 양이 한 마리 남았대. 털이 반은 재야.']),
        *K.B.lading('npc_m3', 'hay', 2, (1233.6, 101.0), -90, (1238.8, 101.6), 90, tint=[.7, .66, .58], phase=.5, lines=['남쪽 길이 막혀서 싣기만 하고 못 떠나.', '사슬 두른 놈들이 통행세를 두 번 걷는다더라.']),
        npc('npc_f4', 'kneel_fix', (1352.0, 98.0), (1355, 98), tint=[1.1, .95, .8], phase=.9, lines=['등탑이 반만 타니까 보리도 반만 커.']),
        npc('npc_m2', 'idle', (1270.0, 168.0), (1273, 168), hold='shovel', tint=[.8, .8, .7], phase=1.7, lines=['여기 끝줄은 내년엔 못 심겠어. 빛이 안 와.']),
        K.B.rounds('npc_f3', [('l_harvest', (1256.2, 160.4), (1255.7, 158.4)), ('l_plant', (1257.8, 160.6), (1258.6, 162.6)), ('l_pick', (1258.0, 157.6), (1255.7, 158.4))], tint=[1.05, .98, .82], lines=['묶어 두면 까마귀가 먼저 와.']),
        npc('npc_m4', 'idle', (1265.4, 162.6), (1265.4, 160.6), hold='saw', tint=[.6, .58, .55], phase=.8, lines=['문짝 하나면 관이 둘 나와.']),
        npc('npc_f', 'kneel_fix', (1356.0, 146.0), (1358, 146), tint=[.9, .82, .7], phase=.3, lines=['이삭은 재를 털고 말려야 해.'])]
    return a, z[0]


def crossroads(s):
    """갈림길: 왕의 길과 장사 길이 갈라지는 언덕. 사람 키 세 배의 이정돌 셋이 어디서나 보인다."""
    s.puts([('rune_menhir', 0, 0, 30, .8, 4.0, dict(w=2.0)), ('rune_menhir_b', 5.4, -3.4, 80, .8, 4.0, dict(w=2.0)), ('rune_menhir', 6.0, 4.4, 150, .8, 4.0, dict(w=2.0)), ('flagstones', 2.6, .6, 20, None, 0), ('ledger_stone', 1.8, 3.6, 40, .7, 1.0),
            ('cart_wreck', 11.0, 1.0, 60, 1.5, 1.2), ('log_bench', -3.6, 3.0, 70, None, 0)], (838, -66))
    s.find('m_stele_cross', 'stele', (843.6, -60.6), '세 갈래 이정돌', '세 갈래 이정돌 탁본',
           '「북, 성읍 남문. 등이 켜진 동안 문은 닫히지 않는다.」「동, 늦불. 보리와 벽돌.」「서, 왕의 다리.」 북쪽 줄에 누가 숯으로 그었다. 「닫혔다.」', yaw=45)
    for x, y, a in ((756, -117, 90),):                       # 첫 장 끝과 같은 이정돌 한 쌍
        for i in (-1, 1):
            c = (x + i * 5.4 * math.cos(math.radians(a)), y + i * 5.4 * math.sin(math.radians(a)))
            s.put('rune_stone', c, 45 + a, .5, 2.1, force=True)
            s.put('broken_column' if i > 0 else 'cairn', (c[0] + i * 1.6 * math.cos(math.radians(a)), c[1] + i * 1.6 * math.sin(math.radians(a)) + 1), 0, .7, 1.8, force=True)
    s.farmstead((786, -36), 4, 'c')
    s.find('m_rem_cross', 'remains', (792, 26), '갈림길의 수레꾼', '갈림길의 수레꾼',
           '고삐를 두 손에 감은 채 앉아 있다. 말은 없다. 무릎 위 장부의 마지막 줄. 「북으로 간 수레 열아홉, 돌아온 수레 없음.」', yaw=60)
    s.find('m_cache_cross', 'cache', (770, -176), '바위 밑 짐꾸러미', yaw=20)
    s.markers.append(dict(id='m_elite_cross', type='reward', reward='elite_chest', at=[806.0, 74.0], name='정예 무리', look='traveler_pack', cache_name='갈림길에 버린 짐'))


def pasture(s):
    """돌담 목장: 돌을 골라 쌓은 허리 높이 담이 언덕을 칸칸이 나눈다. 칸마다 트인 목, 양 우리와 여물, 양치기 움막."""
    r = s.rng
    road = unary_union([LineString(p).buffer(w / 2 + 2.4) for p, w, _, _ in s.roads.values()])
    own = Polygon([(888, -44), (936, -44), (1006, -54), (1094, -84), (1094, 98), (1062, 106), (1016, 146), (930, 126), (876, 84), (872, 0)])
    keep = own.difference(road).difference(unary_union(s.taken + s.solid)).difference(Point(1030, 48).buffer(15))
    W_, H_ = 35, 29
    nx, ny = 8, 8
    knot = {(i, j): (872 + i * W_ + r.uniform(-6, 6) + (j % 2) * 8, -86 + j * H_ + r.uniform(-5, 5)) for i in range(nx) for j in range(ny)}
    for (i, j), p in knot.items():
        for q in (knot.get((i + 1, j)), knot.get((i, j + 1))):
            if q is None or r.random() < .1:
                continue
            mid = K.B.along([p, q], math.dist(p, q) / 2, r.uniform(-2.2, 2.2))          # 땅을 따라 휜 담
            gap = K.B.along([p, mid, q], math.dist(p, q) * r.uniform(.25, .75), 0)      # 담마다 하나씩 트인 목
            for ln in K.lines(LineString([p, mid, q]).intersection(keep).difference(Point(gap).buffer(r.uniform(3.2, 4.8)))):
                if ln.length > 3:
                    s.wall([(round(u, 1), round(v, 1)) for u, v in ln.coords], r.uniform(.95, 1.25))
        c = (p[0] + W_ / 2, p[1] + H_ / 2)
        if keep.contains(Point(c).buffer(7)):
            k = r.random()
            if k < .45:
                s.put('hay_rot', (c[0] - 2, c[1] - 1), r.uniform(0, 360), 1.2, 1.8, w=2.8), s.put('hay_rot', (c[0] + 1.6, c[1] + .4), r.uniform(0, 360), 1.0, 1.6, w=2.2), s.put('barrel', (c[0] + 4.4, c[1] + 2), 0, .45, 1.0, w=.75)
            elif k < .75:
                s.put('dead_tree_a' if k < .6 else 'dead_tree_b', c, r.uniform(0, 360), .45, 6.0), s.put('hay_rot', (c[0] + 3, c[1] + 3), r.uniform(0, 360), 1.0, 1.6, w=2.4)
            else:
                s.put('st_windbreak', c, r.uniform(-20, 20), 1.0, 1.6), s.put('log_bench', (c[0], c[1] + 1.6), r.uniform(-20, 20))
    s.home((1030, 48), 186, 'herder', False)
    s.find('m_rem_past', 'remains', (1031, 40.6), '양치기의 지팡이', '양치기의 지팡이',
           '지팡이에 칼금이 마흔둘. 그 밑으로 하나씩 지운 자국이 마흔하나. 마지막 금 옆에 이름이 새겨져 있다. 「몽실」.', look='crook', yaw=20)
    s.find('m_cache_past', 'cache', (1074, -24), '돌담 틈 치즈 단지', yaw=200, look='cellar')
    s.markers.append(dict(id='m_altar_past', type='reward', reward='rune_altar', at=[926.0, 48.0], name='룬 제단'))


def manor(s):
    """버려진 장원: 담으로 두른 마당 하나에 본채(지붕 무너진 큰 방 셋), 곳간 둘, 마구간, 우물, 타작마당. 서쪽 대문이 장원 길을 본다."""
    x, y = MANOR
    o = lambda dx, dy: (x + dx, y + dy)
    s.taken.append(box(x - 34, y - 27, x + 42, y + 29))
    # 담(서쪽 대문 · 남쪽 쪽문 · 동쪽 무너진 데)
    s.wall([o(-34, -5), o(-34, -27), o(6, -27)], 2.6), s.wall([o(12, -27), o(42, -27), o(42, -8)], 2.6)
    s.wall([o(42, 3), o(42, 29), o(10, 29)], 1.5), s.wall([o(3, 29), o(-34, 29), o(-34, 5)], 1.5)
    s.landmarks.append(dict(id='manor_gate', look='gate', at=[x - 34, y], size=[3, 7.6], h=5.0, yaw=90, solid=False, name='장원 대문'))
    # 본채: 북쪽에 앉아 마당을 본다. 큰 방 · 부엌 · 침방
    s.wall([o(-14, -12), o(-14, -24), o(24, -24), o(24, -12)], 3.6), s.wall([o(-14, -12), o(-3, -12)], 2.0), s.wall([o(3, -12), o(24, -12)], 1.2)
    s.wall([o(-3.5, -24), o(-3.5, -18.6)], 2.6), s.wall([o(11, -24), o(11, -18.6)], 2.6)
    s.puts([('st_longtable', 3.6, -18, 4, 1.2, .9), ('log_bench', 3.6, -16.2, 0, None, 0), ('st_stove', -11.6, -21.6, 0, .7, 1.2), ('cauldron', -8.4, -20.4, 0, .7, 1.0), ('barrel', -6, -22.4, 0, .45, 1.0, W.W(.75)),
            ('ab_bed', 14, -21.4, 0, .9, .7), ('ab_bed', 19.6, -21.4, 0, .9, .7), ('ruin_beam', 0, -14.6, 30, None, 0), ('ruin_beam', 8, -21, 80, None, 0), ('rubble_b', 17, -15.4, 0, None, 0), ('rubble_a', -9, -15, 40, None, 0),
            ('ash_huddle', 21.4, -18, 200, .5, 1.0), ('ash_kneel', 16.6, -19.4, 180, .5, 1.0)], MANOR)
    # 곳간 둘과 마구간
    s.puts([('st_house_long', 33, 14, 90, 4.4, 3.4), ('st_house_round', -26, 20, 140, 3.6, 5.0), ('st_house_round', -25, -19, 60, 3.6, 5.0),
            ('hay_rot', 26, 22, 20, 1.2, 1.8, W.W(2.8)), ('hay_rot', 29.4, 24.4, 80, 1.2, 1.8, W.W(2.4)), ('st_sorter', 15, 14, 30, .9, 1.2), ('sacks', 18, 13, 0, .6, .8), ('sacks', 18.8, 14.6, 60, .6, .8), ('sacks', 17.4, 16, 20, .6, .8),
            ('st_well', -6, 5, 0, 1.6, 2.4), ('barrel', -3.4, 6.2, 0, .45, 1.0, W.W(.75)), ('merchant_wagon', -14, 20, 30, 1.7, 2.2), ('cart_wreck', 2, 21, 110, 1.5, 1.2), ('laundry_line', 27, -4, 80, .3, 1.9),
            ('dead_tree_c', 12, 3, 40, .5, 6.0), ('log_bench', 13.6, 5, 30, None, 0), ('firewood', -17, -13, 90, .8, .8), ('st_lamptower_b', -20, 3, 20, 1.2, 1.4), ('town_lamp', -29, -4.6, 90, .35, 3.4), ('town_lamp', -29, 4.8, 90, .35, 3.4)], MANOR)
    s.fence(o(19, 6), o(19, 22), 'st_fence', skip=(1,)), s.fence(o(-20, 11), o(-10, 11), 'town_fence')
    for i in range(3):
        for j in range(2):
            s.put('garden_rows', o(28 + (i - 1) * 4.6, -17 + j * 3), 0, force=True)
    s.markers.append(dict(id='m_named_manor', type='reward', reward='named', at=[x + 5, y + 10], name='네임드'))
    s.find('m_cache_manor', 'cache', o(20, -20.6), '침방 마루 밑의 함', yaw=20, look='cellar')
    s.find('m_rem_manor', 'remains', o(6.4, -19.6), '긴 상 위의 장부', '긴 상 위의 장부',
           '「하인에게 석 달 치 품삯을 먼저 치름. 양은 목장에 풀어 둠. 대문은 잠그지 않음.」 맨 밑줄. 「성읍이 닫혔다는 말은 아이들에게 하지 말 것.」', look='ledger', yaw=30)
    s.find('m_rem_barn', 'remains', o(-21.6, 15.6), '곳간 문에 그은 금', '곳간 문에 그은 금', '아이 키를 잰 금이 다섯 줄. 이름은 셋. 가장 높은 금이 어른 허리에 못 미친다.', look='cellar', yaw=30)


def fields(s):
    pick = lambda k: (lambda i, j, r: k)
    s.mound((888, -112), 5.0), s.mound((812, -78), 5.5), s.mound((1118, 22), 5.0), s.mound((1190, 40), 5.0)
    # 장원의 밭: 담 둘레는 그루터기, 멀수록 말라 죽었다
    s.fields((800, 226), 2, 2, 3, 33, 28, lambda i, j, r: (('dead', 'stubble'), ('copse', 'stubble'), ('dead', 'dead'))[j][i])
    s.fields((950, 196), -3, 1, 3, 32, 25, lambda i, j, r: ('stubble', 'stone', 'dead')[j])
    s.fields((822, 336), 5, 3, 2, 34, 27, lambda i, j, r: (('stubble', 'dead', 'orchard'), ('dead', 'copse', 'dead'))[j][i])
    s.fields((948, 344), -4, 3, 1, 34, 27, lambda i, j, r: ('stubble', 'dead', 'yard')[i])
    s.fields((992, 250), 6, 1, 2, 30, 25, lambda i, j, r: ('dead', 'stubble')[j])
    s.fields((786, 82), 4, 1, 1, 26, 26, pick('stubble'))
    s.fields((790, -164), -6, 2, 1, 32, 28, lambda i, j, r: ('dead', 'copse')[i])
    s.fields((784, -80), 3, 1, 1, 34, 24, pick('stubble'))
    s.fields((800, -14), -4, 1, 1, 0.1 + 32, 22, pick('dead'))
    # 늦불 보리밭: 등탑 빛이 닿는 데까지
    s.fields((1368, 104), 3, 1, 3, 32, 27, lambda i, j, r: ('grain', 'grain', 'pasture')[j])
    s.fields((1312, 176), -3, 2, 1, 32, 24, lambda i, j, r: ('grain', 'grain')[i])
    s.fields((1256, 60), 4, 1, 1, 30, 20, pick('grain'))
    s.fields((1262, 152), 6, 1, 1, 26, 20, pick('grain'))
    s.fields((1372, 46), 3, 1, 1, 32, 20, pick('grain'))
    # 상단길 둘레의 버려진 밭
    s.fields((1300, 280), 6, 2, 2, 34, 27, lambda i, j, r: (('dead', 'yard'), ('burn', 'dead'))[j][i])
    s.fields((1266, 352), -4, 2, 1, 32, 28, lambda i, j, r: ('dead', 'copse')[i])
    s.fields((1450, 262), 3, 1, 2, 34, 27, lambda i, j, r: ('dead', 'burn')[j])


def pilgrims(s):
    """순례자 쉼터: 샘 하나를 가운데 두고 사당 셋과 긴 상, 헌 천막. 길 양쪽에 돌등이 줄지어 언덕 너머 수도원 쪽을 가리킨다."""
    x, y = PILG
    s.taken.append(Point(x, y + 4).buffer(15))
    s.puts([('rune_fountain', 0, 4, 45, 1.7, 1.6), ('pilgrim_shrine', -9, -3, 45, 1.2, 2.4), ('pilgrim_shrine', 9.6, -2, 20, 1.2, 2.4), ('pilgrim_shrine', 0, 15, 180, 1.2, 2.4), ('st_longtable', -8.6, 8, 70, 1.2, .9), ('log_bench', -6.6, 8.6, 70, None, 0),
            ('camp_tent', 11.4, 9.6, 250, 2.0, 2.3), ('traveler_pack', 8.4, 12, 40, .6, .6), ('fire_pit', 6, 9, 0, .8, .5, W.W(1.4)), ('ab_lampshelf', -11.6, 3, 90, .8, 1.6), ('flagstones', 3, .6, 10, None, 0), ('flagstones', -3, 1, 70, None, 0),
            ('flagstones', 0, 8.4, 130, None, 0), ('ash_kneel', -7.4, -.6, 230, .5, 1.0), ('ash_kneel', 8.4, .6, 250, .5, 1.0)], PILG)
    s.row('ab_lamppost', s.roads['pilgrim'][0], 24, 4.6, 0, .35, 3.0, start=86, miss=.12, face=True)
    s.row('wayside_shrine', s.roads['pilgrim'][0], 58, -5.2, 0, .65, 1.5, start=60, face=True)
    s.find('m_stele_pilg', 'stele', (x + 4.4, y - 5.4), '순례자의 맹세 비석', '순례자의 맹세 비석 탁본',
           '「여기서 신을 벗고, 여기서 등을 채우고, 여기서 이름을 두고 간다.」 비석 밑에 신발이 여러 켤레. 짝이 맞는 것은 적다.', yaw=45)
    s.find('m_rem_pilg', 'remains', (x - 9.4, y + 10.6), '상 위에 놓인 그릇', '상 위에 놓인 그릇', '그릇 여덟에 죽이 말라붙었다. 아홉째 그릇만 깨끗하고, 그 밑에 쪽지. 「늦게 오는 사람 몫.」', look='cellar', yaw=50)
    s.find('m_cache_pilg', 'cache', (1268, -64), '봉헌함', yaw=30)
    s.farmstead((1212, -8), 178, 'c')


def hill(s):
    """꺾인 비석 언덕: 순례자가 하나씩 세운 비석이 언덕을 덮었고 허리마다 부러졌다. 까마귀가 그 위에 앉는다."""
    r = s.rng
    for _ in range(420):
        c = (r.uniform(1352, 1478), r.uniform(-96, 196))
        if s.free(c, 1.2) and min((math.dist(c, q) for q in s._hill), default=99) > 7.5:
            s._hill.append(c)
            stone(s, c, r)
    for c in ((1410, -10), (1452, 60), (1404, 120), (1462, 150), (1440, -40)):
        s.props.append(dict(m='animal', kind='crow', at=[c[0], c[1]], yaw=r.uniform(0, 360)))
    s.puts([('great_pillar', 0, 0, 0, 1.6, 6.0), ('broken_column', 4.6, 2, 40, .8, 1.8), ('broken_column', -4, 3, 120, .8, 1.8), ('pilgrim_shrine', 0, 6, 0, 1.2, 2.4), ('flagstones', 0, 3, 0, None, 0)], (1462, 14))
    s.markers.append(dict(id='m_named_hill', type='reward', reward='named', at=[1456.0, 118.0], name='네임드'))
    s.markers.append(dict(id='m_altar_hill', type='reward', reward='rune_altar', at=[1366.0, 6.0], name='룬 제단'))
    s.find('m_stele_hill', 'stele', (1430, -62), '언덕 어귀의 큰 비석', '언덕 어귀의 큰 비석 탁본',
           '「돌아온 사람은 제 비석을 눕히고 간다.」 서 있던 비석은 모두 허리가 부러졌다. 눕힌 것은 하나도 없다.', yaw=45)
    s.find('m_cache_hill', 'cache', (1470, 176), '비석 밑의 봉헌 단지', yaw=30, look='cellar')


def stone(s, c, r):
    k = r.random()
    a = r.uniform(-14, 14)
    if k < .3:
        s.put('broken_column', c, 45 + a, .7, 1.4), s.put('ledger_stone', (c[0] + 1.6, c[1] + 1.2), 60 + a)
    elif k < .55:
        s.put('rune_stone', c, 45 + a, .5, 2.1), s.put('wayside_shrine', (c[0] - 1.8, c[1] + .4), 45 + a, .65, 1.5)
    elif k < .8:
        for i in range(3):
            s.put('grave_marker', (c[0] + i * 1.7, c[1] + r.uniform(-.4, .4)), 60 + a, .25, 1.1)
        s.put('column_stub', (c[0] + 1.4, c[1] - 1.8), a, .6, 1.0)
    else:
        s.put('rune_menhir_b', c, 45 + a, .6, 2.6, w=1.4), s.put('rubble_a', (c[0] + 1.6, c[1] + .8), 0)


def city_wall(s):
    """성읍 남쪽 벽: 높이 5m 흙돌 벽이 북쪽 하늘을 막는다. 남문은 다음 장으로 이어지고, 동쪽으로 갈수록 무너진 돌이 비탈로 쏟아졌다."""
    gx, gy = GATE
    line = LineString([(866, -214), (900, -196), (950, -178), (982, -172)])
    line2 = LineString([(1002, -172), (1060, -168), (1174, -158), (1262, -176), (1372, -196), (1440, -206)])
    for ln, h in ((line, 5.2), (line2, 5.2)):
        n = max(1, round(ln.length / 11))
        for i in range(n):
            p, q = ln.interpolate(i / n, normalized=True), ln.interpolate((i + 1) / n, normalized=True)
            low = ln is line2 and i in (9, 10, 16, 17, 24, 25)
            seg = [(round(p.x, 1), round(p.y, 1)), (round(q.x, 1), round(q.y, 1))]
            s.block(K.B.path(seg, 3.2, 'rampart', h=2.0 if low else h), LineString(seg).buffer(2.4))
    # 벽 뒤는 성읍(다음 장): 막힌 땅으로
    s.solid.append(Polygon([*line.coords, (982, -260), (820, -260)]).difference(LineString(s.roads['king'][0]).buffer(8)))
    s.solid.append(Polygon([(1002, -260), *line2.coords, (1540, -206), (1540, -260)]))
    for x in (982, 1002):
        s.landmarks.append(dict(id=f'south_tower_{x}', look='tower', at=[x + (-6 if x < gx else 6), gy - 4], r=4.2, h=10, name='성읍 남문 망루'))
        s.taken.append(Point(x + (-6 if x < gx else 6), gy - 4).buffer(5.6))
    s.landmarks.append(dict(id='south_gate', look='gate', at=[gx, gy], size=[9.6, 3], h=6.4, solid=False, name='성읍 남문'))
    # 무너져 쏟아진 돌
    r = s.rng
    L = line2.length
    d = 60.0
    while d < L - 6:
        p = line2.interpolate(d)
        c = (p.x + r.uniform(-2, 2), p.y + r.uniform(6, 13))
        if s.free(c, 1.6):
            s.puts(r.choice(FALL), c, r.uniform(-25, 25))
        d += r.uniform(9, 14)
    s.puts([('fallen_bastion', 0, 0, 200, 5.0, 4.0)], (1318, -160)) if s.free((1318, -160), 6) else None
    s.markers.append(dict(id='m_elite_wall', type='reward', reward='elite_chest', at=[1220.0, -146.0], name='정예 무리', look='cart_pile', cache_name='벽 밑에 깔린 수레'))
    s.markers.append(dict(id='m_named_wall', type='reward', reward='named', at=[1400.0, -160.0], name='네임드'))
    s.find('m_rem_wall', 'remains', (1112, -140), '벽 밑의 줄사다리', '벽 밑의 줄사다리', '천을 이어 만든 줄이 벽 위에서 끊겼다. 끊긴 자리는 칼로 벤 자국이다. 안쪽에서.', look='traveler_pack', yaw=30)
    s.find('m_rub_wall', 'rubble', (1290, -152), '쏟아진 성벽 돌', yaw=10), s.find('m_hid_wall', 'cache', (1290, -152), '돌 밑의 파수 궤짝', look='raider_crate', hidden_by='m_rub_wall', yaw=10)


FALL = [[('rubble_b', 0, 0, 0, None, 0), ('rubble_b', 2.6, 1.2, 30, None, 0), ('boulder_big', -2.4, .8, 60, .9, 1.2, dict(w=1.9))], [('wall_slump', 0, 0, 0, 1.4, 1.6, dict(w=3.2)), ('rubble_a', 2.4, 1.6, 50, None, 0)],
        [('rubble_b', 0, 0, 80, None, 0), ('rubble_a', 1.8, 1.4, 0, None, 0), ('ruin_beam', -1.6, 1.2, 40, None, 0)], [('wall_slump', 0, 0, 20, 1.4, 1.6, dict(w=3.0)), ('ash_crawl', 2.6, 2.0, 60, .5, .5)]]


def refugees(s):
    """성문 앞 피난 터: 문이 닫힌 뒤 며칠을 기다린 자리. 길 양쪽에 천막과 수레가 줄지어 서고, 문 쪽을 보고 앉은 채 재가 된 사람들."""
    r = s.rng
    k = s.roads['king'][0]
    L = LineString(k).project(Point(985, -72))
    # 문 앞: 엎드리고 무릎 꿇은 이들이 점점 빽빽해진다
    for i in range(46):
        d = L + 18 + (i / 46) ** .6 * 68
        off = r.choice((-1, 1)) * r.uniform(5.4, 15)
        c = K.B.along(k, d, off)
        s.put(r.choice(['ash_kneel', 'ash_huddle', 'ash_crawl', 'ash_kneel', 'ash_lying_a']), c, math.degrees(math.atan2(GATE[0] - c[0], GATE[1] - c[1])) + r.uniform(-15, 15), .5, .8)
    for _ in range(300):
        c = (r.uniform(878, 1088), r.uniform(-160, -62))
        if s.free(c, 4.2) and min((math.dist(c, q) for q in s._tents), default=99) > 13:
            s._tents.append(c)
            s.puts(r.choice(TENTS), c, r.uniform(-35, 35))
            s.taken.append(Point(c).buffer(3.6))
    s.find('m_rem_gate', 'remains', (999.4, -158.6), '성문에 붙은 방', '성문에 붙은 방',
           '「안쪽 등이 꺼졌다. 문을 열면 바깥도 꺼진다. 기다려라. 어린아이부터 줄로 올린다.」 방 밑에 손톱자국이 빼곡하다.', look='signpost', yaw=20)
    s.find('m_rem_tent', 'remains', (930, -128), '접어 둔 이불', '접어 둔 이불', '이불 네 채를 각을 맞춰 접었다. 위에 열쇠 하나. 이름표는 「우리 집」.', look='traveler_pack', yaw=50)
    s.find('m_cache_gate', 'cache', (1064, -104), '파묻은 살림 함', yaw=40)
    s.markers.append(dict(id='m_elite_gate', type='reward', reward='elite_chest', at=[906.0, -118.0], name='정예 무리', look='cart_pile', cache_name='세간을 실은 수레'))


TENTS = [[('camp_tent', 0, 0, 30, 2.0, 2.3), ('traveler_pack', 3.0, 1.2, 40, .6, .6), ('fire_pit', 2.6, 3.4, 0, .8, .5, dict(w=1.3)), ('ash_huddle', .6, 3.4, 60, .5, 1.0)],
         [('merchant_tent', 0, 0, 10, 2.2, 2.4), ('sacks', 3.2, .6, 0, .6, .8), ('crate', 2.8, 2.0, 30, .5, .9, dict(w=.9)), ('ash_lying_b', -.6, 3.2, 90, .5, .4)],
         [('cart_wreck', 0, 0, 20, 1.5, 1.2), ('sacks', 2.4, .8, 10, .6, .8), ('barrel', -2.2, .8, 0, .45, 1.0, dict(w=.75)), ('ash_kneel', 1.0, 2.8, 200, .5, 1.0)],
         [('st_windbreak', 0, 0, 0, 1.0, 1.6), ('cauldron', .4, 2.4, 0, .7, 1.0), ('ash_huddle', -1.8, 2.2, 90, .5, 1.0), ('ash_huddle', 2.4, 2.6, 270, .5, 1.0)],
         [('laundry_line', 0, 0, 0, .3, 1.9), ('camp_tent', -1, -3.0, 0, 2.0, 2.3), ('traveler_pack', 2.4, -2.4, 80, .6, .6)]]


def reeds(s):
    """갈대 습지: 물길 셋이 얕게 갈라져 흐르고 사이사이가 갈대밭. 갈대 베던 이들의 배와 말뚝, 단을 세워 말리던 자리."""
    r = s.rng
    s.river('reed_a', [(1204, 134), (1170, 160), (1150, 206), (1168, 252), (1196, 286), (1214, 340), (1222, 392)], 9.0, 2.2, 3.4)
    s.river('reed_b', [(1150, 206), (1112, 196), (1086, 174), (1066, 150)], 7.0, 1.8, 2.6)
    s.river('reed_c', [(1026, 340), (1056, 346), (1092, 326), (1112, 352), (1108, 396)], 8.0, 2.0, 3.0)
    for rv in ('reed_a', 'reed_b', 'reed_c'):
        pts = next(q['pts'] for q in s.rivers if q['id'] == rv)
        s.taken.append(LineString(pts).buffer(6.2))
        d = 8.0
        while d < LineString(pts).length - 6:
            c = K.B.along(pts, d, r.choice((-1, 1)) * r.uniform(7.0, 9.0))
            if s.free(c, 1.4):
                s.puts(r.choice([[('ld_boat', 0, 0, 60, 1.2, 1.2)], [('ld_nets', 0, 0, 80, 1.0, 1.9)], [('st_stakes', 0, 0, 20, .5, 1.0), ('ld_boat', 3, 1, 80, 1.2, 1.2)], [('fallen_log', 0, 0, 0, None, 0), ('stump', 2, 1, 0, None, 0)]]), c, r.uniform(0, 360))
            d += r.uniform(15, 24)
    s.puts([('st_house_stub', 0, -4, 0, 2.6, 2.4), ('ld_sheaves', 5, -3, 20, .9, 1.4), ('ld_sheaves', 7, -1, 70, .9, 1.4), ('ld_sheaves', -5, -2, 0, .9, 1.4), ('fire_pit', 1, 2, 0, .8, .5, W.W(1.4)), ('hide_rack', -4.6, 2.4, 100, .8, 1.8)], (1070, 220))
    s.markers.append(dict(id='m_named_reed', type='reward', reward='named', at=[1070.0, 306.0], name='네임드'))
    s.find('m_rem_reed', 'remains', (1073, 225.6), '갈대 베던 이의 낫', '갈대 베던 이의 낫', '낫 자루에 실을 감았다. 하루에 한 바퀴. 서른 바퀴에서 실이 끊기고, 끊긴 데부터 갈대로 이어 감았다.', look='traveler_pack', yaw=40)
    s.find('m_cache_reed', 'cache', (1176, 326), '뒤집힌 배 밑의 자루', yaw=70)


def caravan_road(s):
    """끊긴 상단길: 길을 따라 멈춘 상단 수레 아홉 대. 약탈단이 앞뒤를 막고 턴 자리라 바퀴가 모두 길 밖으로 꺾였다."""
    r = s.rng
    t = s.roads['trade2'][0]
    d = 96.0
    i = 0
    while d < LineString(t).length - 44:
        c = K.B.along(t, d, r.choice((-1, 1)) * r.uniform(4.6, 6.6))
        s.puts(WAGONS[i % len(WAGONS)], c, r.uniform(0, 360))
        i += 1
        d += r.uniform(17, 24)
    # 약탈단이 길을 막은 말뚝과 망보는 자리
    for c, a in (((1398, 292), 40), ((1406, 300), 40), ((1428, 336), 60)):
        s.put('palisade', c, a, 1.0, 2.0, force=True)
    s.puts([('st_stakes', 0, 0, 30, .5, 1.0), ('st_stakes', 4, -1, 50, .5, 1.0), ('fire_pit', 3, 4, 0, .8, .5, W.W(1.4)), ('crate', 5, 3, 0, .5, .9, W.W(.9)), ('nm_debts', 0, 4, 40, .6, 1.6), ('banner_pole', -3, 2, 0, .35, 3.3)], (1420, 300))
    s.find('m_rem_cart', 'remains', (1352, 236), '상단 우두머리의 셈판', '상단 우두머리의 셈판', '통행세를 두 번 낸 자국. 세 번째 칸에는 값 대신 사람 이름을 적었다. 여섯.', look='cart_pile', yaw=20)
    s.find('m_cache_cart', 'cache', (1296, 214), '바퀴 빠진 수레의 짐', yaw=60)
    s.markers.append(dict(id='m_named_cart', type='reward', reward='named', at=[1462.0, 316.0], name='네임드'))
    s.markers.append(dict(id='m_elite_cart', type='reward', reward='elite_chest', at=[1330.0, 324.0], name='정예 무리', look='raider_crate', cache_name='약탈단이 쌓아 둔 짐'))
    s.farmstead((1258, 246), 4, 'c')


WAGONS = [[('merchant_wagon', 0, 0, 20, 1.7, 2.2), ('sacks', 3.0, 1.2, 0, .6, .8), ('crate', 2.6, -1.4, 30, .5, .9, dict(w=.9)), ('traveler_pack', -2.8, 1.4, 60, .6, .6)],
          [('cart_wreck', 0, 0, 70, 1.5, 1.2), ('barrel', 2.4, .4, 0, .45, 1.0, dict(w=.75)), ('barrel', 3.0, 1.4, 0, .45, 1.0, dict(w=.75)), ('ash_lying_a', -2.6, 1.0, 40, .5, .4)],
          [('merchant_wagon', 0, 0, 110, 1.7, 2.2), ('st_wares', 3.4, 1.6, 20, .8, .6), ('sacks', -3, .8, 40, .6, .8), ('ash_crawl', 2.6, 3.4, 200, .5, .5)],
          [('cart_wreck', 0, 0, 0, 1.5, 1.2), ('cart_wreck', 4.4, 1.8, 130, 1.5, 1.2), ('ruin_beam', 1.6, 2.6, 30, None, 0), ('sacks', -2.4, 1.2, 0, .6, .8)]]

SIGNS = {
    'm_light': (('ld_sheaves', 'ld_scare', 'st_house', 'st_lamptower', 'garden_rows'), ('grain',)),
    'm_gate': (('camp_tent', 'merchant_tent', 'ash_', 'st_windbreak', 'traveler_pack', 'cart_wreck'), ()),
    'm_wall': (('rubble_b', 'wall_slump', 'fallen_bastion'), ()),
    'm_pilg': (('pilgrim_shrine', 'wayside_shrine', 'ab_lamppost', 'rune_fountain', 'ab_lampshelf'), ()),
    'm_hill': (('broken_column', 'rune_stone', 'grave_marker', 'rune_menhir', 'great_pillar', 'column_stub'), ()),
    'm_cart': (('merchant_wagon', 'cart_wreck', 'st_wares', 'palisade'), ()),
    'm_reed': (('ld_boat', 'ld_nets'), ('reed',)),
    'm_farm': (('hay_rot', 'st_house', 'ld_sheaves', 'st_sorter', 'merchant_wagon'), ('stubble', 'dead')),
    'm_past': (('hay_rot', 'fd_rack', 'fd_salt', 'st_windbreak'), ()),
    'm_cross': (('rune_menhir', 'rune_stone', 'curb_stones', 'cairn'), ('stubble', 'dead')),
}


def adder(s):
    r = s.rng
    dress = scenes.Dresser(s)

    def add(z, c):
        d = r.uniform(-9, 9)
        T = lambda x, y: K.turn((c[0] + x, c[1] + y), c, d)
        kind = {'m_light': 'grain', 'm_farm': r.choice(('stubble', 'dead')), 'm_reed': 'reed'}.get(z)
        if kind:
            for w, h in ((14, 10), (11, 8), (8, 6), (5.4, 4.4)):
                if s.patch(c, d if kind != 'reed' else r.uniform(0, 180), w, h, kind, fence=r.choice((0, 2, 3)) if kind != 'reed' else 0, soil=kind != 'reed'):
                    if z != 'm_reed' and r.random() < .5:
                        s.put('ld_sheaves', T(w / 2 + 1.2, 0), r.uniform(0, 360), .9, 1.4)
                    return Polygon(s.crops[-1]['pts'])
            return None
        if not s.free(c, 1.5):
            return None
        if z == 'm_gate':
            s.puts(r.choice([[('ash_huddle', 0, 0, 60, .5, 1.0), ('traveler_pack', 1.4, .6, 20, .6, .6), ('ash_kneel', -1.4, .8, 10, .5, 1.0)], [('ash_lying_a', 0, 0, 40, .5, .4), ('sacks', 1.8, .6, 0, .6, .8)],
                             [('st_windbreak', 0, 0, 0, 1.0, 1.6), ('ash_huddle', .8, 1.8, 180, .5, 1.0)]]), c, r.uniform(0, 360))
        elif z == 'm_wall':
            s.puts(r.choice(FALL), c, r.uniform(-30, 30))
        elif z == 'm_pilg':
            s.puts(r.choice([[('wayside_shrine', 0, 0, 45, .65, 1.5), ('flagstones', .6, 1.8, 30, None, 0)], [('ab_lamppost', 0, 0, 45, .35, 3.0), ('log_bench', 1.6, 1.0, 20, None, 0)]]), c, d)
        elif z == 'm_hill':
            stone(s, c, r)
        elif z == 'm_cart':
            return Point(c) if dress.put('cart', c) else None
        elif z == 'm_past':                       # 담 안쪽의 여물
            k = r.random()
            s.put(*(('fd_rack', c, 45 + r.uniform(-30, 30), 1.2, 1.5) if k < .45 else ('fd_salt', c, r.uniform(0, 360), .6, 1.0) if k < .65 else ('hay_rot', c, r.uniform(0, 360), 1.1, 1.8)), **({'w': 2.6} if k >= .65 else {}))
        elif z == 'm_cross':
            s.puts(r.choice([[('rune_stone', 0, 0, 45, .5, 2.1), ('curb_stones', 1.8, .8, 20, None, 0)], [('cairn', 0, 0, 0, .7, 1.5), ('curb_stones', -1.8, .8, 80, None, 0)]]), c, d)
        return Point(c)
    return add


def kind_of(z, road, r):
    if z in ('m_gate', 'm_wall'):
        return 'war'
    if road() and r.random() < .7:
        return 'road'
    return 'wood' if z == 'm_reed' else 'farm'


def lamps(s):
    for i, c, n in (('m_lamp_cross', (850, -78), '갈림길'), ('m_lamp_far', (786, -132), '초소 쪽 길'), ('m_lamp_past', (962, -6), '돌담 목장'), ('m_lamp_manor', (838, 196), '버려진 장원'), ('m_lamp_mid', (980, 136), '장사 길'),
                    ('m_lamp_gate', (976, -96), '성문 앞'), ('m_lamp_pilg', (1134, -76), '순례자 쉼터'), ('m_lamp_wall', (1224, -134), '성벽 밑'), ('m_lamp_wall2', (1370, -124), '성벽 끝'), ('m_lamp_hill', (1398, -44), '비석 언덕'),
                    ('m_lamp_hill2', (1446, 92), '언덕 동쪽'), ('m_lamp_trade', (1130, 92), '마을 어귀'), ('m_lamp_reed', (1098, 258), '갈대 습지'), ('m_lamp_reed3', (1122, 146), '갈대밭 머리'), ('m_lamp_reed4', (1186, 224), '갈대 습지 동쪽 둑'), ('m_lamp_cart4', (1424, 252), '언덕 남쪽 비탈'), ('m_lamp_reed5', (1052, 322), '습지 남쪽 물머리'), ('m_lamp_reed2', (1144, 352), '광석장 쪽 길'), ('m_lamp_cart', (1352, 218), '상단길'),
                    ('m_lamp_cart2', (1422, 344), '상단길 남쪽'), ('m_lamp_field', (938, 314), '장원 남쪽'), ('m_lamp_west', (766, 96), '장원 서쪽'), ('m_lamp_sw', (776, 316), '묵은 밭 끝'), ('m_lamp_camp', (888, -152), '피난 터 서쪽'),
                    ('m_lamp_late_n', (1300, -28), '마을 북쪽 길'), ('m_lamp_cart3', (1262, 312), '버려진 배미')):
        s.lamp(i, c, n)


def roadside(s):
    for k, st in (('trade', 24), ('trade2', 22), ('king', 140)):
        s.row('town_lamp', s.roads[k][0], 29, 5.0 if k != 'king' else 5.6, 0, .35, 3.4, start=st, miss=.35, face=True)
        s.row('curb_stones', s.roads[k][0], 15, 4.4, 0, start=st, miss=.4), s.row('curb_stones', s.roads[k][0], 15, -4.4, 0, start=st + 7, miss=.4)
    for k, st in (('ore', 20), ('farm', 20), ('hill', 30), ('wall', 24), ('west', 20), ('camp', 20), ('past', 16)):
        s.row('cairn', s.roads[k][0], 56, 3.8, 0, .6, 1.5, start=st)
        s.row('town_fence', s.roads[k][0], 31, -4.0, 0, .5, 1.2, start=st + 12, miss=.35)


def build(b, map_id='ash_02'):
    K.B = W.K.B = settle_maps.B = b
    s = K.Sheet(map_id, '잿빛 들판', 57)
    s._hill, s._tents = [], []
    rng = s.rng
    zones(s)
    roads(s)
    rim = [K.lump((x, y), rng.uniform(13, 22), rng) for x, y in
           [(i, e) for e in (Y0, Y1) for i in range(X0, X1 + 20, 26)] + [(e, i) for e in (X0, X1) for i in range(Y0, Y1 + 20, 26)]]
    clip = box(X0, Y0, X1, Y1).difference(unary_union(rim).difference(unary_union([LineString(p).buffer(w / 2 + 3) for p, w, _, _ in s.roads.values()])))
    import ash_rest
    clip = ash_rest.link(s, clip)
    city_wall(s)
    areas, home = village(s)
    reeds(s), lamps(s), crossroads(s), pilgrims(s), manor(s), pasture(s), caravan_road(s), refugees(s), hill(s)
    fields(s)
    s.taken += [Point(m['at']).buffer(9) for m in s.markers if m['type'] != 'npc' and 'at' in m]
    zone_own.place(s, clip)
    busy = unary_union([LineString(p).buffer(w / 2 + 6) for p, w, _, _ in s.roads.values()] + [t.buffer(4) for t in s.taken] + s.solid + [p for p, _, _ in s.plots])
    for y in range(Y0 + 16, Y1, 30):
        for x in range(X0 + 16, X1, 34):
            c = (x + rng.uniform(-8, 8), y + rng.uniform(-7, 7))
            m = K.lump(c, rng.uniform(5, 9), rng)
            if not m.intersects(busy):
                s.solid.append(m)
    ash_rest.guests(s, clip, caravan=[(980, 122), (1130, 104), (1336, 206)], silent_pilgrim=[(1120, -84), (1040, -88), (1210, -120)], pinned_porter=[(900, 40), (1020, 146), (1400, 300)])
    ash_rest.fill_open(s, clip, 16.0)
    ash_rest.fill_lamps(s, clip, 108.0)
    roadside(s)
    print('이름이 보이는 자리(%, 전 → 후):', W.signs(s, clip, SIGNS, adder(s), marks=('m_wall', 'm_gate', 'm_past')))
    s.filled = W.fill(s, clip, (X0 - 38, Y0 - 38, X1 + 38, Y1 + 38), kind_of)
    home = dict(home, air='gold')
    m = s.build((1272.0, 113.0), '첫 초소를 지나 갈림길에서 늦불 마을까지. 북쪽은 닫힌 성읍, 남쪽은 끊긴 상단길이다.', clip, areas, home)
    water.flood(s, m, clip)
    m['_filled'], m['groups'] = s.filled, s.groups
    return m
