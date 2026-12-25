"""들밑 마을 도면(12-23): 땅이 꺼질 때 마을째 내려앉은 자리. 예전엔 같은 묶음 넷을 11m마다 찍어 마을로 읽히지 않았다.

가운데 광장(긴 밥상)에서 골목 셋이 뻗는다: 동쪽은 꺼진 구멍으로, 서쪽은 움집 굴로, 남쪽은 우물과 죽은 밭으로.
집은 저마다 제 땅덩이째 떨어져 기울었고, 산 사람은 광장 둘레의 움집에서 산다. 불은 피우지 않고(연기가 못 빠진다) 등만 켠다.
좌표는 넓힌 뒤(grow)의 지도 좌표. 한 줄 = (모델, x, y, 화면 기준 각도, 반지름)."""
from shapely.geometry import Point
from shapely.ops import unary_union

ZONE = ('u2_village', 'u2_village_1', 'u2_village_2', 'u2_village_3', 'u2_village_4')
HOUSE, SMALL = 6.2, 3.0
PLAZA = Point(-108, -30)
GLOW = {'town_lamp': ([3.4, 8.0, 16.0], 60), 'uv_house_a': ([2.6, 3.4, 12.0, 'rune', 4.6], 30), 'uv_house_b': ([2.6, 3.4, 12.0, 'rune', 5.0], 30)}      # 켜 둔 등: [높이, 세기, 닿는 거리, 빛, 앞으로], 광장에서 이 안쪽만
PLAN = [
    # 광장 둘레: 사는 자리
    ('uv_house_b', -127, -45, 0, HOUSE), ('uv_house_a', -100, -50, 0, HOUSE), ('uv_shack', -118, -20, 10, SMALL), ('uv_shack', -95, -29, -12, SMALL), ('uv_shack', -133, -26, 14, SMALL),
    ('uv_table', -113, -27, 6, 2.4), ('town_lamp', -108, -33, 0, 1.0), ('town_lamp', -122, -30, 0, 1.0), ('st_windbreak', -103, -22, -30, 2.0),
    # 동쪽 골목: 내려앉은 집들 사이로 구멍 아래까지
    ('uv_house_c', -80, -47, 0, HOUSE), ('uv_house_a', -68, -36, 0, HOUSE), ('uv_street', -86, -33, 0, 4.0), ('town_lamp', -78, -30, 0, 1.0), ('uv_clod', -72, -15, 0, 3.2), ('uv_street', -75, -5, 60, 4.0), ('cart_wreck', -64, -24, 60, 2.0),
    # 북쪽 비탈: 올라가 보려던 비계 밑. 부려 놓고 못 가져간 살림
    ('uv_house_c', -140, -66, 0, HOUSE), ('uv_house_b', -123, -72, 0, HOUSE), ('uv_clod', -106, -70, 40, 3.2), ('traveler_pack', -119, -80, 20, 1.0), ('sacks', -117, -79, 0, 1.0), ('ld_ladder', -114, -78, 20, 1.4), ('uv_street', -133, -56, 100, 4.0),
    # 서쪽: 무덤과 헛간
    ('uv_clod', -152, -38, 200, 3.2), ('grave_mound', -156, -20, 0, 1.2), ('grave_mound', -153, -18, 0, 1.2), ('grave_mound', -155, -14, 8, 1.2), ('grave_marker', -156, -21.6, 0, .6), ('grave_marker', -153, -19.6, 0, .6), ('st_windbreak', -149, -24, 0, 2.0), ('laundry_line', -139, -33, 0, 2.0),
    # 남쪽: 우물과 마른 텃밭
    ('uv_house_a', -139, 9, 0, HOUSE), ('uv_clod', -120, 14, 120, 3.2), ('uv_street', -106, 2, 20, 4.0), ('uv_house_c', -94, -9, 0, HOUSE), ('dead_tree_a', -128, 17, 0, 1.4), ('town_fence', -131, -8, 0, 1.8), ('town_fence', -127, -8, 0, 1.8), ('hay_rot', -146, 0, 0, 1.4), ('crate', -112, -8, 20, .8), ('barrel', -111, -6.6, 0, .8),
]


def clear(m, shape):
    """이 마을의 옛 꾸밈을 걷는다. 사람과 그 곁의 밥상·등은 남긴다."""
    zone = unary_union([shape(a) for a in m['areas'] if a['id'] in ZONE])
    folk = [Point(p['at']) for p in m['props'] if p['m'] == 'npc']
    keep = ('npc', 'st_longtable', 'cauldron', 'lantern', 'camp_well', 'scaffold', 'crypt_candles', 'laundry_line', 'light_pool')
    m['props'] = [p for p in m['props'] if p['m'] in keep or not zone.contains(Point(p['at'])) or (p['m'] != 'sunken_house' and any(q.distance(Point(p['at'])) < 5.0 for q in folk))]
    m['blocks'] = [b for b in m['blocks'] if not (b['shape'] == 'circle' and zone.contains(Point(b['c'])))]


def build(m, prop, shape, gap):
    clear(m, shape)
    walk = unary_union([shape(a) for a in m['areas']]).buffer(.05)
    hold = [shape(b) for b in m['blocks']]
    busy = [Point(p['at']).buffer(2.2 if p['m'] == 'npc' else 1.4) for p in m['props'] if p['m'] != 'light_pool'] + [Point(k['at']).buffer(3.0) for k in m['markers']]
    solid = [g for g in hold]
    n = 0
    for mo, x, y, dg, r in PLAN:
        best = None
        for i in range(-10, 11):                                       # 적은 자리에서 가장 가까운 빈 땅으로 옮겨 앉힌다
            for j in range(-10, 11):
                q = Point(x + i * .8, y + j * .8)
                d = q.distance(Point(x, y))
                if (best and d >= best[0]) or d > 8:
                    continue
                c = q.buffer(r)
                if not walk.buffer(1.4 if r > 5 else -.3).contains(c) or any(c.intersects(o) for o in busy) or any(c.buffer(gap if r > 1.5 else .2).intersects(o) for o in solid):
                    continue
                best = (d, q)
        if not best:
            print('  마을: 앉힐 자리 없음', mo, x, y)
            continue
        q = best[1]
        pr = prop(mo, (round(q.x, 2), round(q.y, 2)), (45 + dg) % 360)
        if mo in GLOW and Point(x, y).distance(PLAZA) < GLOW[mo][1]:
            pr['glow'] = GLOW[mo][0]
        m['props'].append(pr)
        busy.append(q.buffer(r))
        if r > 1.5:
            solid.append(q.buffer(r))
        n += 1
    print('  들밑 마을: %d자리' % n)
