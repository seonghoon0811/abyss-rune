"""사슬 황무지(r3) 일곱 장. 잿빛 들판 남쪽 끝(약탈단 목책 아래, ash_07)에서 걸어서 이어지고, 좌표도 들판과 하나다.

  chain_01 협곡 어귀 · 줄마루      chain_02 광맥 절벽 · 광산 갱구      chain_03 끊어진 고대 도관
  chain_04 사슬 장터      chain_05 사슬 성채 · 버려진 광부 오두막      chain_06 바람 고개 · 붉은 소금 못      chain_07 동쪽 관문 길목

땅의 까닭: 떨어진 해가 땅속을 때린 뒤로 이 땅은 해마다 한 뼘씩 벌어진다. 고대 사람은 벼랑끼리 사슬을 걸어 버티게 했고, 사슬이 끊긴 자리마다
틈이 생겼다. 가장 큰 틈이 황무지를 남북으로 가르고, 건널 수 있는 데는 줄 다리 셋뿐이다. 그 셋을 쥔 쪽이 이 땅의 값을 정한다.
숲과 다른 점: 풀과 물이 없다. 막는 것이 줄기가 아니라 층진 벼랑이고, 빛은 갈라진 데 드러난 주황 광맥에서만 난다.
적: 사슬 약탈단(raiders) · 광맥에서 돌아오지 않은 광부(miners) · 도관을 지키다 묻힌 옛 병사(dead) · 고개의 까마귀와 들개(scavengers)."""
import math

from shapely.geometry import LineString, Point, box

import ash_rest as R
import trail_land as T
from trail_land import mark

IDS = ('chain_01', 'chain_02', 'chain_03', 'chain_04', 'chain_05', 'chain_06', 'chain_07')
MOUTH = (1560.0, 862.0)
W = lambda w: dict(w=w)
ZONES = {
    'w_mouth': ('협곡 어귀', (1560, 957), 20, 'chain', 'canyon', 14, 27, 'raiders', [23, 24], (9.0, 12.0), .24),
    'w_line': ('줄마루', (1254, 1186), 24, 'chainwind', 'canyon', 16, 27, 'raiders', [23, 25], (8.5, 11.5), .24),
    'w_vein': ('광맥 절벽', (1942, 1186), 26, 'chainvein', 'canyon', 26, 26, 'miners', [23, 25], (9.0, 12.0), .28),
    'w_mine': ('광산 갱구', (2305, 1033), 24, 'chainvein', 'canyon', 18, 26, 'miners', [24, 26], (9.0, 12.0), .28),
    'w_pipe': ('끊어진 고대 도관', (1713, 1684), 27, 'chain', 'canyon', 26, 27, 'dead', [24, 26], (9.5, 12.5), .28),
    'w_market': ('사슬 장터', (2134, 1875), 30, 'chain', 'canyon', 20, 27, 'raiders', [25, 27], (9.0, 12.0), .30),
    'w_keep': ('사슬 성채', (2593, 1990), 30, 'chain', 'canyon', 22, 27, 'raiders', [26, 28], (9.0, 11.5), .22),
    'w_hut': ('버려진 광부 오두막', (2631, 1540), 21, 'chainwind', 'canyon', 11, 28, 'miners', [25, 26], (9.0, 12.0), .24),
    'w_tower': ('바람 고개', (1330, 2143), 24, 'chainwind', 'canyon', 16, 29, 'scavengers', [25, 27], (10.0, 13.0), .32),
    'w_red': ('붉은 소금 못', (1675, 2372), 34, 'chainsalt', 'canyon', 20, 29, 'dead', [26, 27], (10.0, 13.0), .36),
    'w_gate': ('동쪽 관문 길목', (2746, 2449), 24, 'chain', 'canyon', 22, 27, 'raiders', [27, 28], (9.5, 12.5), .28),
}
C = {k: v[1] for k, v in ZONES.items()}
WAYS = {
    'mouth': ([(1562, 822), MOUTH, (1552, 910), C['w_mouth']], 10.0),
    'step': ([(1560, 822), (1560, 850), (1560, 878)], 30.0),          # 들판 쪽 어귀가 24m로 넓다 → 넘어선 데도 그만큼 트인다
    'mouth_line': ([C['w_mouth'], (1450, 1010), (1360, 1096), (1300, 1130), C['w_line']], 8.5),
    'mouth_vein': ([C['w_mouth'], (1650, 1010), (1760, 1060), (1850, 1136), C['w_vein']], 9.0),
    'vein_mine': ([C['w_vein'], (2060, 1150), (2190, 1090), C['w_mine']], 8.5),
    'line_pipe': ([C['w_line'], (1290, 1260), (1330, 1316), (1352, 1396), (1400, 1470), (1500, 1550), (1600, 1626), C['w_pipe']], 8.0),
    'vein_market': ([C['w_vein'], (1966, 1300), (1930, 1410), (1950, 1540), (1962, 1610), (1978, 1690), (2030, 1780), C['w_market']], 8.5),
    'mine_hut': ([C['w_mine'], (2390, 1140), (2420, 1290), (2410, 1430), (2510, 1510), C['w_hut']], 8.0),
    'hut_keep': ([C['w_hut'], (2650, 1630), (2612, 1702), (2604, 1786), (2580, 1880), C['w_keep']], 8.0),
    'pipe_market': ([C['w_pipe'], (1800, 1740), (1900, 1800), (2010, 1850), C['w_market']], 8.5),
    'market_keep': ([C['w_market'], (2260, 1890), (2370, 1960), (2480, 1984), C['w_keep']], 9.0),
    'pipe_tower': ([C['w_pipe'], (1620, 1800), (1500, 1900), (1430, 2030), C['w_tower']], 8.5),
    'pipe_red': ([(1690, 1710), (1762, 1850), (1730, 1980), (1690, 2130), (1720, 2260), C['w_red']], 8.0),
    'tower_red': ([C['w_tower'], (1440, 2230), (1560, 2300), C['w_red']], 8.5),
    'red_gate': ([C['w_red'], (1820, 2404), (1960, 2380), (2160, 2424), (2400, 2470), (2580, 2440), C['w_gate']], 8.5),
    'gate_east': ([C['w_gate'], (2820, 2452), (2900, 2449), (2936, 2446)], 9.0),
    'keep_gate': ([C['w_keep'], (2650, 2100), (2706, 2220), (2690, 2340), C['w_gate']], 8.5),
}
BOUNDS = {'chain_01': (1160, 862, 1760, 1440), 'chain_02': (1760, 862, 2460, 1440), 'chain_03': (1160, 1440, 1900, 2040), 'chain_04': (1900, 1440, 2360, 2200),
          'chain_05': (2360, 1440, 2900, 2200), 'chain_06': (1160, 2040, 1900, 2620), 'chain_07': (1900, 2200, 2900, 2620)}
SPAWN = {'chain_01': (1558.0, 880.0), 'chain_02': (1782.0, 1078.0), 'chain_03': (1396.0, 1462.0), 'chain_04': (1932.0, 1464.0), 'chain_05': (2423.5, 1452.0), 'chain_06': (1413.0, 2053.5), 'chain_07': (1930.0, 2388.0)}
ABOUT = {
    'chain_01': '들판이 끝나고 땅이 갈라지기 시작하는 곳. 틈을 건너던 줄은 셋이었고 지금은 하나만 이어져 있다.',
    'chain_02': '벼랑이 찢어져 주황 광맥이 드러난 곳. 파던 사람은 돌아오지 않았고 도구만 줄지어 남았다.',
    'chain_03': '벼랑과 벼랑 사이를 지나던 고대 도관이 당겨져 끊어졌다. 관 속은 비었고 붉은 먼지만 쌓인다.',
    'chain_04': '약탈단이 사람과 룬을 같은 저울에 달아 파는 장터.',
    'chain_05': '고대 사슬에 집을 매달아 지은 성채. 가운데 구멍으로 굵은 사슬 하나가 팽팽하게 내려가 있다.',
    'chain_06': '바람이 멎지 않는 고개와, 물이 마르고 소금 판만 일어선 붉은 못.',
    'chain_07': '무너진 나라로 가는 길목. 약탈단이 짐마다 값을 매긴다.'}

# ------------------------------------------------------------------ 물건
RUB = lambda x, y, a=0, w=1.8: ('cn_rubble', x, y, a, None, 0, W(w))
VEIN = lambda x, y, a=0, w=4.0: ('cn_vein', x, y, a, None, 0, W(w))
CRATE = lambda x, y, a=0: ('crate', x, y, a, .5, .9, W(.9))
SCENES = {
    'w_mouth': [(4.4, 5, [('cn_bigchain', 0, 0, 20, 1.4, 1.6), RUB(2, 2.4)]), (3.2, 6, [('st_stakes', 0, 0, 30, .5, 1.0), CRATE(1.8, .6), ('banner_pole', -1.8, .4, 0, .35, 3.3)]), (3.4, 6, [('cn_stack', 0, 0, 0, 2.0, 6.0), RUB(2.4, 1.6)]), (2.8, 5, [('cart_wreck', 0, 0, 40, 1.3, 1.2), RUB(-1.6, 1.4)])],
    'w_line': [(3.4, 6, [('cn_winch', 0, 0, 30, 1.2, 1.4), RUB(2.2, 1.8)]), (3.6, 6, [('cn_stack', 0, 0, 90, 2.0, 6.0)]), (3.2, 5, [('cn_windpole', 0, 0, 20, .8, 4.0), RUB(1.8, 1.2)]), (4.4, 4, [('cn_bigchain', 0, 0, 50, 1.4, 1.6)])],
    'w_vein': [(3.6, 13, [('cn_dig', 0, 0, 20, None, 0), RUB(2.6, 1.6)]), (3.0, 9, [('ore_pile', 0, 0, 0, .9, .9), ('mine_cart', 2.2, .8, 60, .9, 1.0)]), (3.4, 9, [VEIN(0, 0, 40, 6.0), RUB(-1.6, 1.4)]), (2.8, 6, [('mine_support', 0, 0, 30, .9, 2.4), RUB(1.8, 1)])],
    'w_mine': [(3.4, 8, [('mine_cart', 0, 0, 30, .9, 1.0), ('ore_pile', -2.0, 1.0, 40, .9, .9)]), (3.4, 7, [('scaffold', 0, 0, 30, 1.2, 3.0), RUB(2.4, 1.2)]), (3.6, 7, [('cn_dig', 0, 0, 70, None, 0)]), (3.0, 5, [('mk_kegrack', 0, 0, 40, 1.2, 1.4), CRATE(2.0, .8, 20)])],
    'w_pipe': [(5.0, 9, [('cn_pipe', 0, 0, 40, 2.4, 3.0), RUB(3.4, 2.6)]), (3.2, 9, [('conduit_frag', 0, 0, 60, 1.2, .8), RUB(1.8, 1.2)]), (3.4, 7, [('ash_kneel', 0, 0, 200, .5, 1.0), ('weapon_rack', 2, .4, 30, .6, 2.0), RUB(-1.6, 1.2)]), (4.2, 5, [('cn_anchor', 0, 0, 20, 1.8, 3.4)])],
    'w_market': [(3.4, 12, [('cn_stall', 0, 0, 30, 1.5, 2.2), CRATE(2.2, 1.2, 10)]), (3.2, 8, [('cn_cage', 0, 0, 40, 1.0, 4.0), RUB(1.8, 1.6)]), (2.8, 7, [('sacks', 0, 0, 0, .6, .8), CRATE(1.2, .5, 20), ('barrel', -1.0, .4, 0, .45, 1.0, W(.75))]), (3.0, 5, [('camp_tent', 0, 0, 30, 2.0, 2.3)])],
    'w_keep': [(4.6, 7, [('cn_house', 0, -1, 30, 3.0, 5.0)]), (3.2, 10, [('cn_cage', 0, 0, 40, 1.0, 4.0), CRATE(1.9, 1.0, 10)]), (3.0, 7, [('weapon_rack', 0, 0, 30, .6, 2.0), ('barrel', 1.7, .4, 0, .45, 1.0, W(.75)), RUB(-1.6, 1)]), (4.2, 5, [('cn_anchor', 0, 0, 30, 1.8, 3.4)])],
    'w_hut': [(4.4, 4, [('cn_hut', 0, 0, 30, 3.2, 3.0)]), (3.4, 5, [('cn_dig', 0, 0, 30, None, 0)]), (3.0, 5, [('mine_cart', 0, 0, 80, .9, 1.0), RUB(1.8, 1)])],
    'w_tower': [(3.0, 11, [('cn_windpole', 0, 0, 30, .8, 4.0), RUB(1.6, 1.2)]), (3.2, 7, [('st_windbreak', 0, 0, 30, 1.0, 1.6), ('traveler_pack', 1.6, .8, 0, .5, .6)]), (3.6, 7, [('cn_stack', 0, 0, 40, 2.0, 6.0)]), (2.8, 5, [('nm_crowpole', 0, 0, 40, .5, 3.0)])],
    'w_red': [(3.0, 15, [('cn_salt', 0, 0, 30, None, 0, W(4.2)), ('cn_salt', 2.0, 1.4, 80, None, 0)]), (3.0, 7, [('ld_boat', 0, 0, 60, 1.2, 1.2), ('cn_salt', 2.2, 1.0, 0, None, 0)]), (2.8, 6, [('ash_lying_a', 0, 0, 40, .5, .4), ('sacks', 1.6, .4, 0, .6, .8), ('cn_salt', -1.8, .8, 20, None, 0)])],
    'w_gate': [(3.2, 8, [('st_stakes', 0, 0, 0, .5, 1.0), ('banner_pole', -1.8, .4, 0, .35, 3.3), CRATE(1.8, .8)]), (4.4, 6, [('cn_bigchain', 0, 0, 40, 1.4, 1.6)]), (3.2, 7, [('cn_cage', 0, 0, 40, 1.0, 4.0), RUB(1.8, 1.6)]), (3.0, 6, [('camp_tent', 0, 0, 30, 2.0, 2.3), ('fire_pit', 3.0, 1.6, 0, .8, .5, W(1.3))])],
}
LITTER = {'': (('cn_rubble', 1.1), ('cn_rubble', 1.7), 'curb_stones', ('cn_rubble', .8)), 'w_vein': (('cn_rubble', 1.4), ('cn_vein', 2.4), ('cn_rubble', .9)), 'w_mine': (('cn_rubble', 1.4), ('cn_vein', 2.0), ('cn_rubble', .9)),
          'w_red': (('cn_salt', 2.6), ('cn_salt', 1.7), ('cn_salt', 3.4), ('cn_rubble', .9)), 'w_market': (('cn_rubble', 1.0), ('hay_rot', 1.0), 'curb_stones')}

# ------------------------------------------------------------------ 큰 틈: 황무지를 남북으로 가른다. 큰길이 만나는 데마다 줄 다리
RIFT = [(1040, 1330), (1180, 1346), (1330, 1356), (1480, 1386), (1620, 1430), (1740, 1500), (1850, 1580), (1960, 1648), (2100, 1690), (2280, 1702), (2440, 1734), (2610, 1744), (2780, 1716), (3000, 1690)]
RIFT_W = 25.0


def rift(s):
    here = box(*BOUNDS[s.id])
    line = LineString(RIFT)
    if not line.buffer(RIFT_W).intersects(here):
        return
    near = line.intersection(here.buffer(60, join_style=2))
    s.river('rift', list(near.coords), RIFT_W, 17.0, 0.0)
    bed = LineString(s.rivers[-1]['pts'])
    s.rivers[-1].update(dry=True, bank=2.4, spans=[])
    for k, (pts, w, _, _) in list(s.roads.items()):
        cut = LineString(pts).intersection(bed.buffer(RIFT_W / 2 + 1.2))
        if cut.is_empty or not here.contains(cut.centroid):
            continue
        q = cut if cut.geom_type == 'LineString' else max(cut.geoms, key=lambda g: g.length)
        a, b = q.coords[0], q.coords[-1]
        L = math.dist(a, b)
        ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        yaw = -math.degrees(math.atan2(uy, ux))
        s.road('x_' + k, [(a[0] - ux * 2, a[1] - uy * 2), (b[0] + ux * 2, b[1] + uy * 2)], 6.0, 'span', 'canyon', soft=False)
        s.rivers[-1]['spans'].append([round(v, 1) for v in (*a, *b)] + [6.0])
        n = math.ceil((L + 1.6) / 4)
        for i in range(n):
            d = (L - n * 4) / 2 + i * 4 + 2
            s.put('cn_deck', (a[0] + ux * d, a[1] + uy * d), yaw, None, 0)
        for e, sg in ((a, -1), (b, 1)):                 # 양 끝: 사슬을 문 닻돌
            for side in (-1, 1):
                c = (e[0] + ux * sg * 3.4 - uy * side * 6.4, e[1] + uy * sg * 3.4 + ux * side * 6.4)
                s.put('cn_anchor', c, yaw + (90 if sg < 0 else 270) - 90, 1.7, 3.4, force=True, w=3.6)
                s.taken.append(Point(c).buffer(3.2))
        s.taken.append(LineString([a, b]).buffer(7))


def rope(s, t, i):
    """끊긴 줄 하나: 틈 북쪽 턱에 버팀목이 서 있고 사슬이 아래로 늘어졌다. t = 틈을 따라 잰 자리(x)."""
    line = LineString(RIFT)
    y = min((line.interpolate(d) for d in range(0, int(line.length), 4)), key=lambda q: abs(q.x - t)).y
    c = (t, y - RIFT_W / 2 - 4.4)
    s.glade((c[0], c[1] - 5), 9)
    s.put('cn_bridge_cut', (c[0], c[1] + 1.4), 270, 1.2, 4.0, force=True)
    s.taken.append(Point(c).buffer(4))
    mark(s, i, (c[0] + .4, c[1] - 2.6), '끊어진 줄')
    return (c[0], c[1] - 6)


def ledge(s):
    rift(s)
    s.lamp('w_lamp_mouth', (1574, 940), '협곡 어귀')
    m = C['w_mouth']
    s.puts([('cn_gate', 0, -31, 0, None, 0), ('cn_bigchain', -15, -9, 30, 1.4, 1.6), ('st_stakes', 9, -13, 20, .5, 1.0), ('banner_pole', 12, -12, 0, .35, 3.3)], m)
    s.blocks += [dict(shape='circle', c=[m[0] + x, m[1] - 31], r=2.7, look='prop', h=8.0) for x in (-7.4, 7.4)]
    s.taken.append(Point(m[0], m[1] - 31).buffer(11))
    s.find('w_stele_mouth', 'stele', (m[0] - 13, m[1] - 12), '값을 적은 기둥', '값을 적은 기둥 탁본', '「건너는 값. 사람 하나 룬 하나. 룬이 없으면 사람 둘 가운데 하나.」 「하나」에 덧칠한 자국이 여러 겹이다.', yaw=45, look='stele_ledger')
    c = C['w_line']
    s.puts([('cn_winch', -7, -9, 30, 1.2, 1.4), ('cn_winch', 5, -12, 10, 1.2, 1.4), ('cn_windpole', -13, -4, 0, .8, 4.0), ('camp_tent', 12, -9, -10, 2.0, 2.3), ('fire_pit', 7, 1, 0, .8, .5, dict(w=1.4, fire=True)), ('log_bench', 9.6, 2.4, 30, None, 0), CRATE(-3.4, -10.4, 20)], c)
    s.taken.append(Point(c).buffer(11))
    mark(s, 'rope_keeper', (c[0] + 4, c[1] - 3), '줄지기의 자리')
    s.lamp('w_lamp_line', (c[0] - 9, c[1] + 9), '줄마루')
    ends = [rope(s, x, f'cut_rope_{k + 1}') for k, x in enumerate((1236, 1420, 1540))]
    s.way([(1290, 1260), (1262, 1300), ends[0]], 7), s.way([(1326, 1306), (1376, 1312), ends[1]], 7), s.way([ends[1], (1480, 1330), ends[2]], 7)
    e = ends[0]
    s.find('w_stele_rope', 'stele', (e[0] - 5.4, e[1] + 1.6), '잘린 줄 끝', '잘린 줄 끝', '고리가 끊어진 것이 아니다. 반듯하게 잘렸다. 톱니 자국은 이쪽에서 시작해 이쪽에서 끝난다.', yaw=45, look='stele_ledger')
    e = ends[2]
    s.put('cn_scabbard', (e[0] - 4, e[1] - 2), 20, .9, 1.4, force=True)
    s.find('w_rem_scabbard', 'remains', (e[0] - 1.6, e[1] - .6), '떨어진 칼집', '떨어진 칼집', '칼은 없다. 끈은 칼로 끊었다. 안쪽에 작은 글씨. 「돌려주러 간다.」', look='traveler_pack', yaw=30)
    R.pack(s, 'w_elite_line', (1210, 1010), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='줄에 묶인 짐')
    R.pack(s, 'w_elite_mouth', (1690, 1230), 'elite_chest', '정예 무리', look='cart_pile', cache_name='빼앗은 수레')
    R.pack(s, 'w_altar_mouth', (1480, 1200), 'rune_altar', '룬 제단')


def veins(s):
    c = C['w_vein']
    s.lamp('w_lamp_vein', (c[0] + 14, c[1] + 12), '광맥 절벽')
    m = C['w_mine']
    s.puts([('mine_entrance', 0, -15, 45, 2.6, 4.0), ('mine_support', -8, -11, 60, .9, 2.4), ('mine_cart', 8, -9, 40, .9, 1.0), ('ore_pile', 11, -6, 0, .9, .9), ('scaffold', -14, -5, 80, 1.2, 3.0), VEIN(-4, -6, 40, 6.0)], m)
    s.taken.append(Point(m[0], m[1] - 8).buffer(12))
    mark(s, 'mine_mouth', (m[0], m[1] - 9), '광산 갱구')
    s.lamp('w_lamp_mine', (m[0] + 14, m[1] + 12), '광산 갱구')
    s.find('w_stele_mine', 'stele', (m[0] + 4, m[1] - 10.6), '갱 입구의 널판', '갱 입구의 널판 탁본', '「불이 서지 않으면 들어가지 말 것.」 그 아래 이름과 날짜. 들어간 날은 다 적혀 있고, 나온 날은 셋째 줄부터 비어 있다.', yaw=45, look='stele_ledger')
    R.pack(s, 'w_elite_vein', (2040, 940), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='광부의 허리 주머니')
    R.pack(s, 'w_elite_mine', (2180, 1330), 'elite_chest', '정예 무리', look='cart_pile', cache_name='뒤집힌 광차')
    R.pack(s, 'w_altar_vein', (2110, 1260), 'rune_altar', '룬 제단')


def conduit(s):
    rift(s)
    c = C['w_pipe']
    s.puts([('cn_pipe', -15, -13, 45, 2.6, 3.0), ('cn_pipe', 13, -17, 200, 2.6, 3.0), ('conduit_frag', -2, -13, 60, 1.2, .8), ('conduit_frag', 6, -8, 10, 1.2, .8), RUB(-6, -8, 0, 2.6)], c)
    s.taken += [Point(c[0] - 15, c[1] - 13).buffer(6), Point(c[0] + 13, c[1] - 17).buffer(6)]
    s.lamp('w_lamp_pipe', (c[0] + 14, c[1] + 13), '끊어진 고대 도관')
    s.find('w_stele_pipe', 'stele', (c[0] + 1, c[1] - 11), '도관 안쪽의 새김', '도관 안쪽의 새김 탁본', '「당기는 힘이 버티는 힘을 넘으면 도관부터 끊을 것. 사슬은 끊지 말 것.」 「말 것」이 두 번 새겨져 있다.', yaw=45, look='stele_ledger')
    R.pack(s, 'w_elite_pipe', (1300, 1640), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='관 속에 숨긴 짐')
    R.pack(s, 'w_elite_pipe2', (1560, 1960), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='붉은 먼지에 덮인 짐')
    R.pack(s, 'w_altar_pipe', (1330, 1840), 'rune_altar', '룬 제단')


def market(s):
    rift(s)
    c = C['w_market']
    s.glade(c, 30)
    for x, y, a in ((-13, -12, 60), (-6, -17, 40), (3, -18, 25), (12, -14, 10), (18, -7, -10), (-17, -4, 80)):
        s.put('cn_stall', (c[0] + x, c[1] + y), a, 1.5, 2.2, force=True)
        s.taken.append(Point(c[0] + x, c[1] + y).buffer(3))
    s.puts([('cn_cage', -20, 6, 80, 1.0, 4.0), ('cn_cage', 21, 3, -10, 1.0, 4.0), ('fire_pit', -4, -6, 0, .8, .5, dict(w=1.6, fire=True)), ('log_bench', -1, -5, 30, None, 0), CRATE(8, -10, 20), CRATE(9.2, -9.4, 50), ('sacks', -10, -7, 0, .6, .8), ('barrel', 15, -3, 0, .45, 1.0, W(.75))], c)
    s.taken.append(Point(c).buffer(12))
    mark(s, 'chain_market', (c[0] + 4, c[1] + 4), '사슬 장터')
    s.lamp('w_lamp_market', (c[0] + 20, c[1] + 18), '사슬 장터 밖')
    s.find('w_stele_scale', 'stele', (c[0] - 8, c[1] - 9.4), '저울 곁의 장부', '저울 곁의 장부', '「광부 하나, 룬 셋. 아이 하나, 룬 반. 노래하는 아이, 룬 다섯.」 마지막 줄만 두 번 밑줄을 그었다.', yaw=45, look='stele_ledger')
    R.pack(s, 'w_elite_market', (2240, 2080), 'elite_chest', '정예 무리', look='cart_pile', cache_name='팔리지 않은 짐')
    R.pack(s, 'w_elite_market2', (2240, 1560), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='틈가에 떨어진 짐')
    R.pack(s, 'w_altar_market', (2010, 2040), 'rune_altar', '룬 제단')
    R.pack(s, 'n_chain_gas', (2224, 1870), 'named', '사냥개 다루는 가스', mobs=[['raider', 'named', 'chain_gas']] + [['chain_hound', '']] * 4)   # 장터에서 성채로 가는 길목(g1.3.690)
    R.pack(s, 'n_chain_tally', (2070, 1948), 'named', '값 매기는 보른', mobs=[['slaver', 'named', 'chain_tally'], ['thrall', ''], ['thrall', '']])   # 장터 남서쪽 빈 터


HALL, CELLS, BREATH = (2746, 1996), (2512, 2092), (2706, 1880)


def keep(s):
    """사슬 성채: 서쪽 문 → 가운데 마당(굵은 사슬이 내려간 구멍) → 감방(서남) · 숨을 재는 방(동북) · 장부의 방(동, 싸움터)."""
    rift(s)
    c = C['w_keep']
    s.glade(c, 31)
    s.put('cn_gate', (2470, 1983), 90, None, 0)
    s.blocks += [dict(shape='circle', c=[2470, 1983 + y], r=2.7, look='prop', h=8.0) for y in (-7.4, 7.4)]
    s.taken.append(Point(2470, 1983).buffer(11))
    # 구멍: 굵은 사슬 하나가 팽팽하게 당겨진 채 내려가 있다
    s.landmarks.append(dict(id='chain_hole', look='sinkhole', at=[c[0] - 7.0, c[1] - 9.0], r=4.6, h=8.0, name='사슬이 내려간 구멍'))
    s.taken.append(Point(c[0] - 7, c[1] - 9).buffer(7.5))
    for x, y, a in ((-22, -16, 60), (-11, -26, 40), (3, -27, 20), (17, -22, 0), (26, -10, -20)):
        s.put('cn_house', (c[0] + x, c[1] + y), a, 3.0, 5.0, force=True)
        s.taken.append(Point(c[0] + x, c[1] + y).buffer(4.8))
    s.puts([('cn_anchor', -15, -4, 100, 1.8, 3.4), ('fire_pit', 8, -8, 0, .8, .5, dict(w=1.8, fire=True)), ('log_bench', 11, -7, 30, None, 0), ('weapon_rack', 14, -12, 20, .6, 2.0), CRATE(-2, -17, 10), CRATE(-.8, -17.6, 40)], c)
    s.taken.append(Point(c).buffer(10))
    mark(s, 'chain_keep', (c[0] + 2, c[1] + 4), '사슬 성채')
    s.lamp('w_lamp_keep', (2446, 1964), '사슬 성채 밖')
    # 장부의 방(가르드): 반지름 25m를 비우고 벽 쪽에만 장부와 사슬
    s.glade(HALL, 31), s.way([(c[0] + 20, c[1]), (2680, 1986), HALL], 9)
    for x, y, m, a, r in ((-24, -15, 'cn_prices', 60, .8), (-14, -25, 'cn_prices', 30, .8), (0, -28.6, 'cn_anchor', 0, 1.8), (14, -25, 'cn_prices', -30, .8), (24, -15, 'cn_cage', -40, 1.0)):
        s.put(m, (HALL[0] + x, HALL[1] + y), a, r, 2.6, force=True)
    s.puts([('fire_pit', -19, -19.6, 0, .8, .5, dict(w=1.6, fire=True)), ('fire_pit', 20, -19, 0, .8, .5, dict(w=1.6, fire=True)), CRATE(-9, -26, 10), CRATE(8, -26.6, 30), ('sacks', 10, -25, 0, .6, .8)], HALL)
    s.taken.append(Point(HALL).buffer(27))
    mark(s, 'ledger_hall', HALL, '장부의 방', r=25.0)
    mark(s, 'chain_ledger', (HALL[0], HALL[1] - 24.4), '사슬 장부')
    # 감방: 매단 우리 여섯과 값표 벽. 맨 안쪽 우리에서 노래가 난다
    s.glade(CELLS, 18), s.way([(c[0] - 20, c[1] + 12), (2540, 2050), CELLS], 8)
    for x, y, a in ((-12, -8, 60), (-5, -13, 40), (4, -14, 20), (12, -9, 0), (-15, 1, 80)):
        s.put('cn_cage', (CELLS[0] + x, CELLS[1] + y), a, 1.0, 4.0, force=True)
        s.taken.append(Point(CELLS[0] + x, CELLS[1] + y).buffer(2))
    s.put('cn_prices', (CELLS[0] - 1, CELLS[1] - 9.6), 45, 1.4, 2.4, force=True)
    s.find('w_stele_price', 'stele', (CELLS[0] + 1.2, CELLS[1] - 7.4), '약탈단 값표', '약탈단 값표 탁본', '이름을 적는 칸이 없다. 「파는 손」 「지는 등」 「노래」. 「노래」 칸의 값은 지웠다 다시 쓴 자국이 가장 많다.', yaw=45, look='stele_ledger')
    mark(s, 'song_cell', (CELLS[0] + 5.6, CELLS[1] - 10.4), '노래가 나는 감방')
    # 숨을 재는 방: 사람을 매달아 숨이 얼마나 가는지 재던 자리. 저울과 눈금
    s.glade(BREATH, 15), s.way([(c[0] + 16, c[1] - 12), (2656, 1920), BREATH], 7.5)
    s.puts([('cn_stall', -8, -7, 60, 1.5, 2.2), ('cn_cage', 1, -10.6, 30, 1.0, 4.0), ('cn_cage', 8.6, -6.6, 0, 1.0, 4.0), ('cn_prices', -3.6, -10, 45, 1.2, 2.4), CRATE(5, -9, 10)], BREATH)
    s.taken.append(Point(BREATH).buffer(8))
    mark(s, 'breath_room', BREATH, '숨을 재는 방')
    s.lamp('w_lamp_yard', (c[0] + 21, c[1] + 20), '사슬 성채 마당')
    h = C['w_hut']
    s.puts([('cn_hut', -4, -12, 40, 3.2, 3.0), ('mine_cart', 6, -9, 60, .9, 1.0), ('firewood', 1.6, -8.6, 20, .8, .8), ('cn_dig', 11, -4, 20, None, 0)], h)
    s.taken.append(Point(h[0] - 4, h[1] - 12).buffer(6))
    mark(s, 'miner_hut', (h[0] - 1, h[1] - 6), '버려진 광부 오두막')
    s.lamp('w_lamp_hut', (h[0] + 12, h[1] + 11), '버려진 광부 오두막')
    R.pack(s, 'w_elite_keep', (2800, 2130), 'elite_chest', '정예 무리', look='cart_pile', cache_name='성채의 세금 짐')
    R.pack(s, 'w_elite_hut', (2800, 1560), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='광부의 허리 주머니')
    R.pack(s, 'w_altar_keep', (2420, 1850), 'rune_altar', '룬 제단')


def pass_(s):
    c, q = C['w_tower'], C['w_red']
    s.lamp('w_lamp_pass', (c[0] + 13, c[1] + 12), '바람 고개')
    s.lamp('w_lamp_red', (q[0] + 26, q[1] + 20), '붉은 소금 못')
    s.glade(q, 36)
    for k in range(26):                                  # 마른 못: 소금 판이 가운데로 갈수록 크게 일어섰다
        a, d = k * 2.4, 6 + 28 * math.sqrt(k / 26)
        s.put('cn_salt', (q[0] + math.cos(a) * d, q[1] + math.sin(a) * d * .8), k * 47, None, 0, w=round(5.4 - d * .08, 1))
    s.find('w_rem_salt', 'remains', (q[0] - 9, q[1] - 8), '소금에 굳은 신발 한 켤레', '소금에 굳은 신발', '나란히 벗어 놓았다. 발자국은 못 가운데로 이어지다가 소금 밑으로 들어간다.', look='traveler_pack', yaw=30)
    R.pack(s, 'w_elite_pass', (1230, 2340), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='고개를 넘지 못한 짐')
    R.pack(s, 'w_elite_red', (1520, 2500), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='소금에 묻힌 짐')
    R.pack(s, 'w_altar_red', (1590, 2150), 'rune_altar', '룬 제단')


def gate(s):
    c = C['w_gate']
    s.puts([('st_stakes', -12, -9, 30, .5, 1.0), ('st_stakes', 9, -13, 10, .5, 1.0), ('camp_tent', -5, -15, 40, 2.0, 2.3), ('banner_pole', 2, -14, 0, .35, 3.3), ('cn_stall', -12, 3, 90, 1.5, 2.2), ('fire_pit', -2, -9, 0, .8, .5, dict(w=1.6, fire=True))], c)
    s.taken.append(Point(c).buffer(11))
    s.put('eg_bar', (2866, 2450), 90, None, 0, w=13.0)     # 동쪽 길은 관문의 불을 켜기 전까지 판돌로 막혀 있다(들판의 관문과 같은 때 열린다)
    s.gates.append(dict(id='chain_gate_bar', at=[2866.0, 2450.0], r=6.5, open='q_m05d'))
    s.taken.append(Point(2866, 2450).buffer(9))
    mark(s, 'chain_toll', c, '동쪽 관문 길목')
    s.lamp('w_lamp_gate', (c[0] + 12, c[1] + 12), '동쪽 관문 길목')
    for i, at in enumerate(((2060, 2520), (2300, 2300), (2540, 2550))):
        R.pack(s, f'w_elite_gate{i + 1}', at, 'elite_chest', '정예 무리', look='cart_pile', cache_name=('값을 못 치른 짐', '약탈단의 몫', '바퀴 빠진 수레')[i])
    R.pack(s, 'w_altar_gate', (2150, 2340), 'rune_altar', '룬 제단')


LAY = dict(zip(IDS, (ledge, veins, conduit, market, keep, pass_, gate)))
LAND = T.Land('사슬 황무지', 'w_', IDS, ZONES, WAYS, BOUNDS, SPAWN, ABOUT, SCENES, LAY, 500, [('ash_07', 'chain_01', MOUTH, (0, 1), '사슬 황무지', '잿빛 들판')], 'canyon',
              cover=lambda z: '', low=('cn_rubble', 'cn_rubble', 'curb_stones', 'cn_rubble'), side0=(4, 2, 1, 1), open_={'w_market': 34, 'w_keep': 36, 'w_red': 40, 'w_line': 20, 'w_mine': 20, 'w_gate': 18},
              lone=('cn_stack',), lone_low=('cn_rubble', 'cn_rubble'), lone_r=2.0, litter=LITTER, bare=('w_line', 'w_mine', 'w_pipe', 'w_market', 'w_keep', 'w_hut', 'w_red', 'w_gate'))
LAND.join_links()

if __name__ == '__main__':
    # 황무지만 다시 짓기: python3 tools/maps/chain_maps.py [장…]  (끝엔 build_maps.py 전체를 돌릴 것)
    import remake
    remake.land('chain_maps')
