"""잿빛 들판에서 세력과 세력 사이의 땅(g1.3.218). build_maps.py의 field_01이 부른다.
성훈 님 12-22 15:55: 「왜 망자들이 바로 근처에 있고 바로 근처에 약탈꾼들이 있고 이것도 컨셉이 너무 이상해」.

규칙 셋(기획서 07 구역과 맞춤)
  1. 세력마다 거기 있는 까닭이 있다. 망자 = 불 꺼진 곳(가라앉은 마을 · 성벽 안 · 꺼진 화로 고원)에서만 서성이고 켜진 등 쪽으로 나오지 않는다.
     약탈단 = 상단이 지나는 길목(목책)과 사람을 부려 캐는 곳(광산 · 발굴지). 짐승 = 그 사이 빈 들.
  2. 세력 사이는 비운다. 야영지 둘레는 사람이 지키는 밭이라 적이 없고, 마을 앞과 목책 앞에는 아무도 살지 않는 땅이 있다.
  3. 다가가면 흔적이 먼저 보인다. 마을 = 꺼진 등불이 이어지다가 푯말 · 목책 = 부서진 수레와 버려진 짐, 끊긴 우리, 깃발.
     두 세력이 가까운 곳(발굴지 앞 · 화로 오르막)에는 싸운 자국을 둔다.
무리 사이 거리 자체는 Spawner의 faction_gap이 지킨다(여기는 땅과 물건만)."""
import math

B = None   # build_maps 모듈(순환 불러오기 피함)

LIT = dict(r=0.45, h=2.6, lit=True)
DEAD = dict(r=0.45, h=2.6, lit=False)


def fence(a, b, skip=()):
    """a→b로 낮은 울타리(토막 4.7m). skip = 비울 토막 번호(드나드는 틈)."""
    n = max(1, round(math.dist(a, b) / 4.7))
    yaw = round(math.degrees(-math.atan2(b[1] - a[1], b[0] - a[0])), 1)
    return [B.prop('st_fence', (a[0] + (b[0] - a[0]) * (i + 0.5) / n, a[1] + (b[1] - a[1]) * (i + 0.5) / n), yaw, r=0.4, h=1.3)
            for i in range(n) if i not in skip]


def areas():
    poly, path = B.poly, B.path
    vx, vy = B.VILLAGE
    return [
        # 야영지 남문 밖: 사람이 지키는 밭
        poly([(-27, 8), (-14, 5), (2, 5), (4, 22), (12, 34), (-2, 38), (-20, 36), (-28, 26)], 'farm', id='watch_s', edge='farm'),
        poly([(2, 4), (14, -2), (28, 2), (34, 14), (30, 28), (12, 34), (2, 22)], 'grass', id='watch_e', edge='farm'),
        # 그 밖: 약한 짐승이 드문드문 도는 들
        poly([(-31, 40), (-20, 36), (-2, 38), (12, 34), (24, 31), (38, 36), (43, 48), (35, 61), (14, 65), (-6, 63), (-24, 62), (-33, 52)],
             'grass', id='wild_s', edge='farm'),
        path([(-7.0, 37.0), (-4.0, 49.0), (-7.5, 63.0)], 4.4, 'trail', id='s_road', edge='farm'),
        # 마을 앞: 등불이 모두 꺼진 땅(아무도 없음)
        poly([(-24, 61), (-6, 62), (14, 64), (31, 66), (29, 81), (12, 84), (-4, 87), (-18, 86), (-27, 76)], 'ash', id='dead_front', edge='town'),
        path([(-7.5, 62.0), (-10.0, 73.0), (-8.0, 86.0)], 4.4, 'trail', id='dead_road', edge='town'),
        # 상단 길: 늦불 마을 아래 밭에서 목책 동문까지. 약탈단이 이 길목을 막고 있다
        poly([(74, 13), (92, 17), (112, 11), (124, 15), (110, 30), (96, 34), (80, 31)], 'grass', id='cara_field', edge='farm'),
        poly([(124, 15), (138, 20), (147, 32), (143, 46), (128, 51), (112, 40), (96, 34), (110, 30)], 'grass', id='cara_front', edge='farm'),
        # 마을에서 꺼진 구멍으로 새는 골목 끝 · 광산의 노천 채굴터 · 발굴지 안쪽 파헤친 터(입구 둘레는 비우니 일하는 약탈단은 안쪽에 있다)
        B.blob((vx - 33.0, vy + 6.5), 8.0, 'ash', 1.2, id='sink_yard', edge='town'),
        poly([(75, 60), (92, 62), (97, 72), (102, 82), (98, 96), (84, 102), (73, 92), (70, 76)], 'trail', id='mine_pit', edge='cliff'),
        poly([(212, -84), (228, -88), (246, -90), (256, -78), (250, -60), (232, -54), (214, -60), (206, -74)], 'dig', id='dig_wide', edge='rocks'),
        path([(108.0, 8.0), (122.0, 22.0), (132.0, 36.0), (134.0, 48.0), (131.0, 57.0)], 6.5, 'road', id='cara_road', edge='farm'),
    ]


def zones():
    return [
        dict(id='z13', name='야영지가 지키는 밭', faction='strays', packs=0, areas=['s_path', 'watch_s', 'watch_e']),
        dict(id='z14', name='끊긴 상단 길', faction='scavengers', gap=24, packs=2, areas=['s_path4', 'cara_field']),
        dict(id='z20', name='목책 앞 길목', faction='scavengers', packs=0, areas=['cara_road', 'cara_front']),
        dict(id='z15', name='화로 오르막', faction='scavengers', gap=24, packs=2, areas=['wide_rise']),
        dict(id='z16', name='발굴지 앞 방책', faction='scavengers', packs=0, areas=['e_path', 'wide_plateau']),
        dict(id='z17', name='남쪽 묵은 들', faction='strays', gap=20, packs=4, areas=['s_road', 'wild_s']),
        dict(id='z18', name='등불이 꺼진 땅', faction='sunken', packs=0, areas=['dead_road', 'dead_front', 'sink_yard']),
        dict(id='z19', name='성벽 밖 풀밭', faction='beasts', gap=18, packs=4, areas=['wide_wall', 'b3_path', 'b3_squeeze', 'b3_pocket']),
    ]


def blocks():
    ruin, circle = B.ruin, B.circle
    return [
        circle((-22.0, 48.0), 1.0, 'tree', h=5.0), circle((22.0, 52.0), 1.4, 'rock', h=1.8), circle((6.0, 57.0), 1.0, 'tree', h=5.0),
        ruin([(-20.0, 71.0), (-14.5, 71.0)], 1.2), ruin([(17.0, 70.0), (17.0, 75.5)], 1.6),
        circle((100.0, 25.0), 1.5, 'rock', h=2.0), circle((118.0, 32.0), 1.0, 'tree', h=5.0),
    ]


def props():
    prop, npc = B.prop, B.npc
    vx, vy = B.VILLAGE
    sx, sy = B.STOCKADE
    P = []
    # ---------------------------------------- 야영지 둘레: 울타리 · 일구는 밭 · 켜진 등불 · 교대하는 파수
    P += fence((-26.0, 32.0), (-11.5, 36.0)) + fence((-3.0, 36.8), (11.0, 32.6)) + fence((14.0, 32.0), (29.0, 26.5), skip=(2,))
    for at, yaw in (((-20.5, 12.0), 0), ((-20.5, 17.0), 0), ((-20.5, 22.0), 0), ((-3.5, 14.0), 90), ((-3.5, 19.0), 90), ((14.0, 12.0), 20), ((19.0, 13.5), 20)):
        P.append(prop('garden_rows', at, yaw, sunk=True, w=3.6))
    P += [prop('rune_lamp', (-14.6, 14.0), 45, **LIT), prop('rune_lamp', (-5.6, 26.0), 45, **LIT), prop('rune_lamp', (18.0, 6.0), 45, **LIT),
          prop('rune_lamp', (-10.4, 34.6), 45, **LIT), prop('rune_lamp', (-4.0, 35.0), 45, **LIT),
          prop('sacks', (-17.0, 25.0), 30, r=0.6, h=0.8), prop('hay_rot', (-23.5, 27.5), 40), prop('crate', (-1.6, 24.0), 10, w=0.9, r=0.45, h=0.5),
          prop('barrel', (-0.8, 25.0), 0, w=0.7, r=0.4, h=0.9), prop('hay_rot', (22.0, 19.0), 110), prop('weapon_rack', (-14.2, 33.0), 200, r=0.6, h=2.0),
          prop('firewood', (-15.6, 31.4), 30, r=0.8, h=0.8), prop('lantern', (-13.2, 31.6), 0, w=0.34, glow=[0.5, 0.8, 4.5, 'ember']),
          prop('cairn', (26.0, 9.0), 0, r=0.7, h=1.5), prop('wayside_shrine', (8.5, 26.5), 200, r=0.65, h=1.5)]
    P += [npc('npc_coat_m', 'look_around', (-10.6, 32.2), (-7, 60), name='야영지 파수', hold='lantern', tint=[0.7, 0.62, 0.5], routine=['idle'],
              lines=['여기까진 우리가 지켜.', '등 꺼진 데부터는 혼자 가지 마.', '마을 사람들, 불빛 쪽으론 안 나와.']),
          npc('npc_coat_f', 'idle', (-3.4, 33.0), (2, 60), name='야영지 파수', tint=[0.66, 0.6, 0.54], routine=['look_around'], phase=1.3,
              lines=['들개 발자국은 셋. 어제랑 같네.', '교대하면 순무 하나 남겨 줘.']),
          npc('npc_f4', 'kneel_fix', (-17.6, 17.6), (-20.5, 17), tint=[1.1, 0.95, 0.8], phase=0.7, lines=['재를 두 치만 걷어 내면 흙이 나와.']),
          npc('npc_m2', 'kneel_fix', (11.6, 14.4), (14, 12), tint=[0.8, 0.8, 0.7], phase=1.8, lines=['싹이 셋. 어제는 둘이었어.'])]
    # ---------------------------------------- 남쪽 묵은 들: 밭이 묵어 가는 땅(길표 · 쓰러진 울타리 · 발자국 끝의 짐)
    P += fence((-28.0, 44.0), (-15.0, 47.0), skip=(1,)) + fence((14.0, 42.0), (27.0, 40.0), skip=(1,))
    P += [prop('cairn', (-2.0, 44.0), 0, r=0.7, h=1.5), prop('cairn', (-8.8, 58.0), 0, r=0.7, h=1.5), prop('traveler_pack', (15.0, 55.0), 230, r=0.6, h=0.6),
          prop('fallen_log', (-15.0, 54.0), 40), prop('stump', (29.0, 48.0), 0), prop('cart_wreck', (32.0, 42.0), 70, r=1.5, h=1.2),
          prop('hay_rot', (-24.0, 55.0), 20), prop('stump', (3.0, 47.0), 0), prop('rubble_a', (24.0, 58.0), 0), prop('hay_rot', (8.0, 41.0), 80)]
    # ---------------------------------------- 등불이 꺼진 땅: 켜진 등 → 꺼진 등 → 넘어진 표식 → 마을. 적은 없고 흔적만
    for x, y in ((-11.2, 64.0), (-13.4, 71.5), (-6.6, 75.5), (-12.4, 81.0), (-4.6, 84.0)):
        P.append(prop('rune_lamp', (x, y), 45, **DEAD))
    P += [prop('ward_post', (-3.2, 63.0), 200, r=0.3, h=1.9), prop('ward_post', (2.4, 63.8), 160, r=0.3, h=1.9), prop('ward_post', (-16.4, 63.0), 190, r=0.3, h=1.9),
          prop('ash_crawl', (-2.0, 72.0), 200, r=0.5, h=0.55), prop('ash_huddle', (6.0, 79.0), 20, r=0.5, h=1.0), prop('ash_lying_b', (-17.6, 77.0), 120, r=0.5, h=0.35),
          prop('cart_wreck', (9.0, 71.0), 20, r=1.5, h=1.2), prop('sacks', (11.4, 72.2), 50, r=0.6, h=0.8), prop('broken_column', (22.0, 78.0), 0, r=0.5, h=3.0),
          prop('rubble_b', (-21.0, 74.0), 40), prop('grave_mound', (23.0, 69.0), 5, r=0.6, h=0.5), prop('grave_marker', (22.1, 69.0), 60, r=0.25, h=1.1),
          prop('grave_mound', (25.6, 69.4), -5, r=0.6, h=0.5), prop('grave_marker', (24.7, 69.4), 70, r=0.25, h=1.1), prop('dead_tree_a', (-23.0, 68.0), 30),
          prop('wayside_shrine', (vx + 1.8, vy - 15.2), 0, r=0.65, h=1.5)]
    # ---------------------------------------- 끊긴 상단 길: 바퀴 자국을 따라 부서진 수레 → 풀어 헤친 짐 → 빈 우리 → 약탈단 깃발 → 목책
    P += [prop('cairn', (104.0, 13.0), 0, r=0.7, h=1.5), prop('town_lamp', (112.6, 17.6), 45, r=0.3, h=3.0),
          prop('cart_wreck', (117.0, 22.4), 60, r=1.5, h=1.2), prop('sacks', (119.4, 25.6), 20, r=0.6, h=0.8), prop('crate', (115.2, 25.0), 40, w=0.9, r=0.45, h=0.5),
          prop('cart_wreck', (134.4, 30.4), 200, r=1.5, h=1.2), prop('barrel', (131.8, 27.0), 0, w=0.7, r=0.4, h=0.9), prop('sacks', (137.2, 33.4), 80, r=0.6, h=0.8),
          prop('ash_lying_a', (126.0, 33.4), 200, r=0.5, h=0.35), prop('traveler_pack', (108.0, 28.0), 120, r=0.6, h=0.6),
          prop('cage', (139.6, 42.0), 250, r=1.2, h=2.3), prop('banner_pole', (129.2, 43.6), 60, r=0.35, h=3.3, until='z8'),
          prop('banner_pole', (138.4, 48.4), 300, r=0.35, h=3.3, until='z8'), prop('ward_post', (90.0, 24.0), 20, r=0.3, h=1.9),
          prop('stump', (84.0, 23.0), 0), prop('fallen_log', (95.0, 29.0), 70), prop('rubble_a', (143.0, 38.0), 0), prop('stump', (128.0, 20.0), 0),
          # 목책 동문 밖 길목: 길을 반쯤 막은 수레와 통행세 자리
          prop('merchant_wagon', (sx + 17.2, sy + 3.8), 95, r=1.7, h=2.2), prop('cage', (sx + 23.0, sy + 2.8), 300, r=1.2, h=2.3),
          prop('crate', (sx + 15.0, sy - 6.4), 20, w=0.9, r=0.5, h=0.9), prop('barrel', (sx + 16.2, sy - 6.8), 0, w=0.7, r=0.4, h=1.0),
          prop('fire_pit', (sx + 18.0, sy - 3.0), 0, w=1.4, r=0.8, h=0.5, fire=True),
          # 광산 쪽 길: 끌려간 발자국
          prop('mine_cart', (90.0, 65.4), 100, r=0.9, h=1.2), prop('lantern', (83.0, 57.0), 0, w=0.35), prop('ash_crawl', (95.4, 57.6), 90, r=0.5, h=0.55)]
    # 노천 채굴터: 깎인 광맥 · 버팀목 · 광차 · 캐는 이들의 우리
    P += [prop('ore_vein', (79.0, 73.0), 40), prop('ore_vein', (94.0, 88.0), 200), prop('ore_vein', (82.0, 95.0), 120), prop('mine_support', (88.0, 70.0), 90, r=0.3, h=3.5),
          prop('mine_cart', (86.0, 80.0), 30, r=0.9, h=1.2), prop('mine_cart', (92.0, 76.0), 110, r=0.9, h=1.2), prop('cage', (97.0, 82.0), 260, r=1.2, h=2.3),
          prop('cage', (95.0, 92.4), 300, r=1.2, h=2.3), prop('ore_pile', (78.0, 84.0), 0, r=0.7, h=0.8), prop('ore_pile', (89.0, 95.0), 60, r=0.7, h=0.8),
          prop('camp_tent', (76.6, 68.0), 60, r=2.0, h=2.3), prop('fire_pit', (84.6, 87.6), 0, w=1.4, r=0.8, h=0.5, fire=True), prop('lantern', (90.0, 84.0), 0, w=0.35),
          prop('scaffold', (99.0, 74.6), 250, r=1.2, h=3.0)]
    # 발굴지 안쪽: 파헤친 흙과 반쯤 드러난 고대 조각
    P += [prop('rt_shard', (247.0, -82.0), 210, r=2.0, h=8.0), prop('dirt_heap', (226.0, -76.0), 20, r=1.2, h=0.9), prop('dirt_heap', (238.0, -64.0), 140, r=1.2, h=0.9),
          prop('conduit_frag', (232.0, -80.0), 40, r=1.5, h=0.8), prop('conduit_frag', (220.0, -64.0), 110, r=1.5, h=0.8), prop('mine_cart', (229.0, -70.0), 70, r=0.9, h=1.2),
          prop('camp_tent', (243.0, -72.0), 280, r=2.0, h=2.3), prop('fire_pit', (238.0, -74.0), 0, w=1.4, r=0.8, h=0.5, fire=True), prop('crate', (241.0, -67.0), 20, w=0.9, r=0.5, h=0.9),
          prop('cage', (214.0, -70.0), 80, r=1.2, h=2.3), prop('mine_support', (222.0, -82.0), 45, r=0.3, h=3.5), prop('lantern', (226.0, -66.0), 0, w=0.35)]
    # ---------------------------------------- 발굴지 앞 방책: 약탈단이 고원의 망자를 막느라 쌓은 것 · 싸운 자국
    P += fence((183.0, -100.0), (189.0, -80.0), skip=(1, 2))
    P += [prop('weapon_rack', (190.4, -84.0), 100, r=0.6, h=2.0), prop('banner_pole', (188.6, -97.4), 90, r=0.35, h=3.3, until='z10'),
          prop('ash_lying_a', (180.0, -87.0), 40, r=0.5, h=0.35), prop('ash_crawl', (177.6, -93.6), 90, r=0.5, h=0.55), prop('ash_lying_b', (182.0, -92.0), 200, r=0.5, h=0.35),
          prop('ruin_beam', (184.0, -86.0), 60), prop('crate', (191.6, -95.6), 15, w=0.9, r=0.5, h=0.9)]
    # ---------------------------------------- 화로 오르막: 불씨를 지키다 물러난 자리. 까마귀만 남았다
    P += [prop('cart_wreck', (120.0, -56.0), 130, r=1.5, h=1.2), prop('ash_kneel', (124.6, -60.0), 220, r=0.5, h=1.0), prop('ash_lying_a', (117.0, -62.4), 80, r=0.5, h=0.35),
          prop('weapon_rack', (127.0, -54.6), 200, r=0.6, h=2.0), prop('ward_post', (121.8, -65.6), 20, r=0.3, h=1.9)]
    return P


def markers():
    """흔적을 읽는 자리 넷: 무엇이 있는지 적보다 먼저 알려 준다."""
    find = B.find
    return [
        find('f_rem6', 'remains', (-12.6, 66.6), '등불지기의 푯말', '등불지기의 푯말',
             '「여기서부터 등을 끕니다. 마을 분들은 어두운 데서만 서성입니다. 켜진 등 앞에서는 돌아섭니다. 해치려는 게 아니라 집을 찾는 겁니다. — 야영지 파수」', look='signpost', yaw=45),
        find('f_rem7', 'remains', (120.6, 18.4), '바람길 상단의 부서진 수레', '상단의 부서진 수레',
             '짐칸 바닥에 칼로 새긴 글. 「통행세는 사람으로 받는다더라. 돌아갈 것.」 바퀴 자국은 돌아가지 못하고 남쪽 목책으로 이어진다.', look='cart_pile', yaw=70),
        find('f_rem8', 'remains', (174.6, -89.6), '방책 앞에 쓰러진 망자들', '방책 앞에 쓰러진 망자들',
             '고원에서 내려온 망자를 약탈단이 창으로 밀어낸 자리다. 흙을 파헤칠수록 더 자주 온다고, 방책 말뚝에 금을 열한 개 그어 두었다.', yaw=20),
    ]
