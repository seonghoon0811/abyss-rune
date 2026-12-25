"""잿빛 들판 나머지 여덟 장(도면 단계: 길·구역·적·등불·입구·이음매). 꾸미기는 뒤에 장마다 따로 한다.

  ash_03 숲 어귀와 하늬재(북)      ash_04 묻힌 성읍과 무너진 성(북동)   ash_05 거대 화로와 묘소(동북 끝)
  ash_06 수도원 어귀와 발굴지(동)  ash_07 광석장·목책·외성 보루(남동)    ash_08 가라앉은 마을(남)      ash_09 남쪽 묵은 들(남서)
  ash_10 무너진 고갯길에서 야영지까지(서쪽 끝, ash_far_west.py)

모든 장이 한 좌표를 쓴다. 이웃한 장 사이는 LINKS가 잇는다: 길이 경계를 넘는 자리와 넘는 쪽.
구역마다 sig = 이름을 말해 주는 물건 묶음(어느 자리에서나 9m 안), crop = 그 구역의 밭."""
import heapq
import math

import numpy as np
import shapely

import ash_kit as K
import ash_far_west
import ash_west as W
import scenes
import water
import settle_maps
from bulwark_maps import sq as _bw_at
from ash_kit import LineString, Point, Polygon, box, unary_union
import zone_own

BW_IN = list(_bw_at((4.0, -126)))     # 보루로 들어가 서는 자리

# 이음매: (이쪽 장, 저쪽 장, 경계 자리, 이쪽 → 저쪽, 저쪽에서 읽는 이름, 이쪽에서 읽는 이름)
LINKS = [
    ('ash_01', 'ash_10', (-73, -4), (-1, 0), '서쪽 고갯길', '야영지 쪽'),
    ('ash_01', 'ash_02', (754, -116), (1, 0), '늦불 마을 쪽', '왕의 다리 쪽'),
    ('ash_01', 'ash_03', (35.4, -217), (0, -1), '숲 어귀 쪽', '야영지 쪽'),
    ('ash_01', 'ash_03', (641, -218), (0, -1), '하늬재 쪽', '첫 초소 쪽'),
    ('ash_01', 'ash_09', (38, 186), (0, 1), '남쪽 묵은 들', '야영지 쪽'),
    ('ash_02', 'ash_04', (995, -198), (0, -1), '묻힌 성읍', '성읍 남문 밖'),
    ('ash_02', 'ash_06', (1480, -93.5), (1, 0), '수도원 쪽', '비석 언덕 쪽'),
    ('ash_02', 'ash_07', (1157, 370), (0, 1), '광석장 쪽', '갈대 습지 쪽'),
    ('ash_02', 'ash_07', (1439.6, 370), (0, 1), '약탈단 목책 쪽', '늦불 마을 쪽'),
    ('ash_04', 'ash_05', (1222, -404), (1, 0), '거대 화로 쪽', '성읍 광장 쪽'),
    ('ash_04', 'ash_05', (1222, -697), (1, 0), '북쪽 성벽 길', '무너진 성 쪽'),
    ('ash_04', 'ash_05', (1222, -232), (1, 0), '장인 거리 쪽', '성읍 남문 쪽'),
    ('ash_05', 'ash_06', (1657, -212), (0, 1), '까마귀 벼랑 쪽', '묘소 쪽'),
    ('ash_06', 'ash_07', (1604, 368), (0, 1), '목책 뒷길', '수도원 쪽'),
    ('ash_07', 'ash_08', (1117, 772), (-1, 0), '가라앉은 마을 쪽', '꺼진 구멍 쪽'),
    ('ash_06', 'ash_11', (1912, -86), (1, 0), '동쪽 관문 쪽', '까마귀 벼랑 쪽'),
    ('ash_08', 'ash_09', (481, 606), (-1, 0), '남쪽 묵은 들', '가라앉은 마을 쪽'),
]


def link(s, clip, seen=()):
    """이 장의 이음매: 겹쳐 짓는 길 끝과 넘어가는 선. seen = 이미 손으로 놓은 이웃."""
    for a, b, at, d, to_name, from_name in LINKS:
        for me, to, sign, name in ((a, b, 1, to_name), (b, a, -1, from_name)):
            if me != s.id or to in seen:
                continue
            road = min(s.roads, key=lambda k: LineString(s.roads[k][0]).distance(Point(at)))
            clip = unary_union([clip, *K.ends(s, road, at)])
            p = (round(at[0] + d[0] * sign * 3, 1), round(at[1] + d[1] * sign * 3, 1))
            s.markers.append(dict(id=f'walk_{to}_{int(at[0])}', type='walk', to=to, at=list(p), dir=[float(d[0] * sign), float(d[1] * sign)], half=12.0, name=name))
    return clip


# 떠돌이가 서는 곳(장마다): 제 이야기와 맞는 땅에. 순례자는 순례길, 사냥꾼은 숲, 달아난 약탈단원은 목책 뒷길
GUESTS = {
    'ash_03': dict(trapper=[(446, -600), (420, -520), (250, -580)]),
    'ash_06': dict(runaway=[(1612, 330), (1654, 120), (1540, 140)]),
}
# 약탈단이 틀어쥔 곳: 무리를 다 잡으면 그곳 등이 켜지고 사람들이 풀려난다(flag = 사람들 말·야영지에 나타나는 조건, 옛 들판의 구역 이름)
HOLDS = {
    'ash_07': {'s_stock': ('s_lamp_stock', 'z8', '룬 사슬에서 풀린 사람들이 잿불 야영지로 떠났다', dict(flag='m03_lure', n=2)),      # lure = 야영지에서 눈을 끌어 주면 빠져나가는 무리(대본 q_m03)
               's_ore': ('s_lamp_mine', 'z9', '약탈단에 끌려와 광맥을 파던 광부가 풀려나 야영지 대장간으로 갔다')},
    'ash_06': {'e_dig': ('e_lamp_dig', 'z10', '고대 유적을 파헤치던 발굴꾼이 풀려나 야영지 기록관을 찾아갔다')},
}


def guests(s, clip, caravan=(), **who):
    """바람길 상단과 떠돌이가 서는 자리(settle_maps). 적어 준 곳에서 가장 가까운 빈 길가를 찾는다."""
    ways = unary_union([LineString(p).buffer(w / 2) for p, w, _, _ in s.roads.values()])
    full = unary_union(s.solid + s.taken + [p for p, _, _ in s.plots])
    posts = [m['at'] for m in s.markers if m['type'] == 'reward']

    def spot(c, r):
        nonlocal full
        for k in range(0, 900):
            a, d = k * 2.4, 0.9 * math.sqrt(k)
            q = Point(round(c[0] + d * math.cos(a), 1), round(c[1] + d * math.sin(a), 1))
            b = q.buffer(r)
            if clip.contains(b) and not b.intersects(ways) and not b.intersects(full) and all(math.hypot(q.x - p[0], q.y - p[1]) > 22 for p in posts):
                full = full.union(b)
                s.taken.append(b)
                return (q.x, q.y)
        raise ValueError(f'{s.id}: {c} 둘레에 사람이 설 빈자리가 없음')
    P, G = settle_maps.caravan([spot(c, 7.0) for c in caravan]) if caravan else ([], [])
    p, g = settle_maps.field_wanderers({k: [spot(c, 2.6) for c in v] for k, v in who.items()})
    settle_maps.murmur(P + p)
    s.props += P + p
    s.groups = G + g


def shift(o, dx, dy, key=None):
    """마을 하나(settle_maps)를 통째로 옮긴다."""
    if isinstance(o, dict):
        return {k: shift(v, dx, dy, k) for k, v in o.items()}
    if key in ('at', 'c', 'home') and len(o) == 2:
        return [round(o[0] + dx, 2), round(o[1] + dy, 2)]
    if key == 'pts':
        return [[round(p[0] + dx, 2), round(p[1] + dy, 2)] for p in o]
    if key in ('loop', 'carry'):
        return [round(o[0] + dx, 2), round(o[1] + dy, 2), *o[2:]]
    if key == 'rounds':
        return [[r[0], round(r[1] + dx, 2), round(r[2] + dy, 2), r[3]] for r in o]
    return o


w_ = lambda w: dict(w=w)
STONES = [[('rubble_b', 0, 0, 0, None, 0), ('boulder_big', 2.4, .8, 60, .9, 1.2, w_(1.9))], [('wall_slump', 0, 0, 0, 1.4, 1.6, w_(3.2)), ('rubble_a', 2.4, 1.6, 50, None, 0)]]
DEAD = [[('ash_huddle', 0, 0, 60, .5, 1.0), ('ash_kneel', 1.6, .8, 200, .5, 1.0)], [('ash_lying_a', 0, 0, 40, .5, .4), ('sacks', 1.8, .6, 0, .6, .8)]]
SIG = {
    'pine': [[('dead_pine_a', 0, 0, 0, .45, 7.0), ('dead_pine_b', 3.4, 2.0, 80, .45, 7.0), ('dead_pine_c', -2.6, 3.0, 160, .45, 7.0)], [('dead_pine_c', 0, 0, 40, .45, 7.0), ('dead_pine_a', -3.6, -1.6, 200, .45, 7.0), ('stump', 2.4, 1.2, 0, .5, .6)]],
    'hut': [[('hide_rack', 0, 0, 100, .8, 1.8), ('dead_pine_b', 3.4, -2, 0, .45, 7.0)], [('dead_pine_a', 0, 0, 0, .45, 7.0), ('dead_pine_c', 3.6, 1.6, 90, .45, 7.0), ('fallen_log', -2.6, 2, 30, None, 0)]],
    'ford': [[('ld_nets', 0, 0, 80, 1.0, 1.9)], [('ld_boat', 0, 0, 60, 1.2, 1.2)], [('boulder_big', 0, 0, 0, .9, 1.2, w_(2.2)), ('cairn', 2.2, 1, 0, .6, 1.5)]],
    'wind': [[('banner_pole', 0, 0, 0, .35, 3.3), ('cairn', 1.8, .8, 0, .6, 1.5)], [('st_windbreak', 0, 0, 10, 1.0, 1.6), ('cairn', 2.4, 1, 0, .6, 1.5)]],
    'town': [[('town_lamp_b', 0, 0, 0, .35, 3.0), ('rubble_b', 1.8, 1.2, 40, None, 0)], [('town_corner', 0, 0, 0, 1.4, 3.0)], [('ruin_beam', 0, 0, 30, None, 0), ('rubble_a', 1.6, 1, 0, None, 0), ('st_wares', -1.8, 1.2, 60, .8, .6)]],
    'barrack': [[('weapon_rack', 0, 0, 0, .6, 2.0), ('crate', 1.8, .4, 10, .5, .9, w_(.9))], [('banner_pole', 0, 0, 0, .35, 3.3), ('ash_kneel', 1.4, .6, 200, .5, 1.0)], [('ab_bed', 0, 0, 0, .9, .7), ('ab_bed', 2.2, .1, 4, .9, .7)]],
    'keep': [[('great_pillar', 0, 0, 0, 1.6, 6.0), ('column_stub', 3.4, 1, 0, .6, 1.0)], [('broken_column', 0, 0, 40, .8, 1.8), ('rubble_b', 2.2, 1, 0, None, 0)], [('statue_buried', 0, 0, 60, 1.0, 2.6)]],
    'craft': [[('st_kiln', 0, 0, 20, 1.8, 2.8), ('st_brickrow', 3.6, .6, 80, 1.1, .6)], [('st_wares', 0, 0, 0, .8, .6), ('nm_t_mill', 2.4, .8, 40, 1.0, 1.2)], [('st_sorter', 0, 0, 30, .9, 1.2), ('barrel', 2, .6, 0, .45, 1.0, w_(.75))]],
    'brazier': [[('ash_brazier', 0, 0, 0, .8, 1.0), ('ash_kneel', 1.8, .8, 230, .5, 1.0)], [('ld_beacon', 0, 0, 20, 1.7, 3.0)], [('curb_stones', 0, 0, 0, None, 0), ('ash_brazier', 2.4, 1.2, 0, .8, 1.0)]],
    'grave': [[('grave_mound', 0, 0, 0, .6, .5), ('grave_marker', -.9, 0, 60, .25, 1.1), ('grave_mound', 3.2, .3, 5, .6, .5), ('grave_marker', 2.3, .3, 60, .25, 1.1)], [('grave_slab', 0, 0, 0, None, 0), ('nm_gravestone', 0, -1.2, 45, .5, 1.4)], [('sarcophagus', 0, 0, 20, 1.0, 1.0)]],
    'crow': [[('nm_crowpole', 0, 0, 40, .5, 3.0), ('boulder_big', 2.4, 1, 0, .9, 1.2, w_(2.0))], [('rock_grey_lo', 0, 0, 0, 1.2, 1.6), ('dead_tree_b', 3, 1.4, 0, .45, 6.0)]],
    'abbey': [[('ab_lamppost', 0, 0, 45, .35, 3.0), ('ab_urns', 1.4, .8, 0, .6, .9)], [('wayside_shrine', 0, 0, 45, .65, 1.5), ('flagstones', .6, 1.8, 30, None, 0)], [('ab_lampshelf', 0, 0, 30, .8, 1.6)]],
    'cave': [[('camp_tent', 0, 0, 30, 2.0, 2.3), ('traveler_pack', 3.0, 1.2, 40, .6, .6)], [('fire_pit', 0, 0, 0, .8, .5, w_(1.3)), ('log_bench', 1.8, 1.2, 30, None, 0), ('traveler_pack', -1.6, .8, 0, .6, .6)]],
    'dig': [[('anc_pylon', 0, 0, 20, 1.0, 3.0), ('dirt_heap', 2.4, 1.2, 0, .7, .7)], [('scaffold', 0, 0, 30, 1.2, 3.0), ('dirt_heap', 2.6, .8, 0, .7, .7)], [('anc_conduit', 0, 0, 60, 1.2, 1.0), ('dirt_heap', 2.8, 1, 0, .7, .7)]],
    'ore': [[('ore_pile', 0, 0, 0, .9, .9), ('mine_cart', 2.6, .8, 60, .9, 1.0)], [('mine_support', 0, 0, 30, .9, 2.4), ('ore_pile', 2.4, 1.2, 40, .9, .9)], [('rock_dark_a_lo', 0, 0, 0, 1.2, 1.6), ('ore_pile', 2.6, .4, 0, .9, .9)]],
    'chain': [[('palisade', 0, 0, 0, 1.0, 2.0), ('nm_debts', 2.2, 1, 40, .6, 1.6)], [('cage', 0, 0, 20, 1.0, 2.0), ('crate', 2.2, .6, 20, .5, .9, w_(.9))], [('st_stakes', 0, 0, 0, .5, 1.0), ('fire_pit', 1.4, 2.6, 0, .8, .5, w_(1.4)), ('banner_pole', -2, .6, 0, .35, 3.3)]],
    'fort': [[('fort_wall_low', 0, 0, 0, 1.6, 1.4), ('rubble_b', 2.8, 1.2, 0, None, 0)], [('st_stakes', 0, 0, 0, .5, 1.0), ('ash_lying_a', 1.6, 1.4, 40, .5, .4), ('weapon_rack', -2.2, .4, 0, .6, 2.0)], [('fallen_bastion', 0, 0, 30, 3.0, 3.0)]],
    'cliff': [[('crag_a', 0, 0, 20, 1.8, 2.0)], [('rock_dark_b_lo', 0, 0, 0, 1.2, 1.6), ('dead_tree_b', 2.8, 1.2, 0, .45, 6.0)]],
    'sunk': [[('sunken_house', 0, 0, 30, 2.6, 2.0)], [('ld_boat', 0, 0, 60, 1.2, 1.2), ('ld_nets', 2.8, 1, 0, 1.0, 1.9)], [('town_fence_b', 0, 0, 10, None, 0), ('barrel', 1.8, .8, 0, .45, 1.0, w_(.75))]],
    'tower': [[('st_oilstand', 0, 0, 0, .6, 1.4), ('st_lamptower_b', 2.4, .8, 20, 1.2, 1.4)], [('cairn', 0, 0, 0, .6, 1.5), ('st_stakes', 2, .6, 0, .5, 1.0)]],
    'salt': [[('boulder_big', 0, 0, 0, .9, 1.2, w_(2.0)), ('sacks', 2, .6, 0, .6, .8), ('sacks', 2.8, 1.4, 50, .6, .8)], [('ld_boat', 0, 0, 60, 1.2, 1.2), ('st_stakes', 2.6, .8, 20, .5, 1.0)]],
    'shepherd': [[('hay_rot', 0, 0, 0, 1.1, 1.8, w_(2.6))], [('st_windbreak', 0, 0, 0, 1.0, 1.6), ('hay_rot', 2.6, .8, 60, 1.1, 1.8, w_(2.2))]],
    'quarry': [[('nm_quarry', 0, 0, 0, 1.2, 1.2), ('nm_t_block', 2.6, .8, 30, .8, .9)], [('nm_t_stone', 0, 0, 0, .9, 1.0), ('scaffold', 2.8, 1, 0, 1.2, 3.0)]],
    'burnt': [[('ld_char', 0, 0, 0, .5, 2.0), ('ld_char_b', 2.4, 1, 50, .5, 2.0)], [('ruin_beam', 0, 0, 40, None, 0), ('ld_char', 1.8, 1.4, 0, .5, 2.0)]],
}
SIG['levy'] = [[('lv_spears', 0, 0, 0, .7, 2.0), ('lv_cases', 2.6, .4, 10, 1.0, 1.0)], [('lv_standard', 0, 0, 0, .35, 4.0), ('lv_shields', 0, 2.4, 0, 1.2, 1.4)]]
B_, D_, C_, S_ = 'beasts', 'dead', 'raiders', 'strays'


class Plan:
    """한 장의 도면."""

    def __init__(self, id_, seed, bounds, spawn, about):
        self.id, self.seed, self.bounds, self.spawn, self.about = id_, seed, bounds, spawn, about
        self.sig, self.crop, self.level = {}, {}, {}

    def zone(self, s, i, name, box_, sig, fac, lv, packs, air, crop=None, look='grass', edge='bank', cover='grass', gap=20):
        pts = [(box_[0], box_[1]), (box_[2], box_[1]), (box_[2], box_[3]), (box_[0], box_[3])] if not isinstance(box_[0], tuple) else list(box_)
        s.zone(i, name, pts, look, edge, cover, air=air, gap=gap, packs=packs, faction=fac)
        self.sig[i], self.crop[i], self.level[i] = sig, crop, lv


def shells(s, road, step, start=14.0, stop=14.0, h=3.0, trades=('town',)):
    """길 양쪽에 문을 길 쪽으로 낸 무너진 집(담 셋 반, 안에 살림 한 줌). 성읍 거리의 뼈대."""
    r = s.rng
    pts = s.roads[road][0]
    L = LineString(pts).length
    for side in (-1, 1):
        d = start + r.uniform(0, 5)
        while d < L - stop:
            w, dp = r.uniform(4.2, 5.6), r.uniform(3.6, 4.8)
            c = K.B.along(pts, d, side * (s.roads[road][1] / 2 + dp + 2.6))
            p = K.B.along(pts, d, 0)
            a = math.degrees(math.atan2(p[0] - c[0], p[1] - c[1]))       # +y가 길을 본다
            if s.free(c, max(w, dp) + .6):
                T = lambda x, y: K.turn((c[0] + x, c[1] + y), c, -a) if False else _face(c, a, x, y)
                hh = h * r.uniform(.6, 1.1)
                s.wall([T(-w, dp), T(-w, -dp), T(w, -dp), T(w, dp)], hh), s.wall([T(-w, dp), T(-1.6, dp)], hh * .6)
                if r.random() < .6:
                    s.puts(r.choice(SIG[r.choice(trades)]), T(0, -dp * .3), r.uniform(0, 360))
                s.taken.append(Point(c).buffer(max(w, dp) + 1.2))
            d += r.uniform(step * .85, step * 1.25)


def _face(c, a, x, y):
    """c에 선 집의 (옆 x, 앞 y) 자리. a = 앞이 보는 쪽(도, 남쪽 0 · 동쪽 90)."""
    fx, fy = math.sin(math.radians(a)), math.cos(math.radians(a))
    return (round(c[0] + fx * y + fy * x, 2), round(c[1] + fy * y - fx * x, 2))


def pack(s, i, at, kind, name, **kw):
    s.markers.append(dict(id=i, type='reward', reward=kind, at=[float(at[0]), float(at[1])], name=name, **kw))


def exit_(s, i, to, at, name, look=None, arrive=None, r=2.0, **kw):
    m = dict(id=i, type='exit', to=to, at=[float(at[0]), float(at[1])], r=r, name=name, **kw)
    if arrive:
        m['arrive'] = arrive
    if look:
        m['look'] = look
    s.markers.append(m)
    s.taken.append(Point(at).buffer(13))


# ------------------------------------------------------------------ 장마다
def north(s, P):
    s.road('north', [(26, -150), (36, -224), (40, -262), (0, -318), (20, -376), (85, -426), (62, -500), (22, -561), (56, -632), (103, -672), (103, -690), (100, -722)], 5.5)
    s.road('ford2', [(85, -426), (150, -404), (220, -399), (300, -412), (374, -417)], 5.0)
    s.road('x_ford', [(370, -417), (410, -417)], 9.0, 'stone', 'ruin', soft=False)
    s.road('ford3', [(406, -417), (450, -400), (510, -366), (562, -336)], 5.0)
    s.road('west', [(628, -172), (642, -224), (648, -262), (600, -300), (562, -336), (592, -404), (616, -462), (616, -482)], 5.0)
    s.road('field', [(37, -232), (120, -262), (230, -254), (300, -318), (262, -372), (220, -399)], 4.5)
    s.road('forest', [(22, -561), (110, -590), (200, -566), (220, -490), (188, -440), (150, -404)], 4.5)
    s.road('deep', [(22, -561), (-34, -600), (-30, -656), (40, -676), (103, -672)], 4.5)
    s.road('hunt', [(450, -400), (470, -480), (408, -560), (440, -640), (560, -646), (640, -590), (616, -482)], 4.5)
    s.road('hill', [(648, -262), (676, -340), (668, -430), (616, -462)], 4.5)
    s.road('bankside', [(600, -300), (520, -256), (460, -300), (450, -400)], 4.5)
    s.river('brook', [(236, -730), (265, -624), (346, -500), (390, -417), (432, -300), (424, -200)], 13.0, 2.6, 5.2)
    P.zone(s, 'n_forest', '숲 어귀', [(-90, -720), (300, -720), (290, -600), (330, -520), (-90, -520)], 'pine', B_, [5, 7], 14, 'forest', cover='moss', edge='forest')
    P.zone(s, 'n_hunt', '사냥꾼 숲', [(290, -720), (720, -720), (720, -520), (560, -540), (420, -440), (330, -520), (290, -600)], 'hut', B_, [6, 8], 16, 'forest', cover='moss', edge='forest')
    P.zone(s, 'n_ford', '돌여울', [(330, -520), (420, -440), (480, -440), (480, -200), (370, -200), (340, -340)], 'ford', B_, [5, 7], 8, 'river', cover='moss', edge='rocks')
    P.zone(s, 'n_wind', '바람받이 언덕', (470, -560, 720, -200), 'wind', B_, [6, 8], 12, 'stubble', edge='rocks')
    P.zone(s, 'n_field', '북쪽 묵은 밭', (-90, -530, 380, -200), 'field', B_, [3, 5], 18, 'hamlet', crop=('stubble', 'dead'))
    hx, hy = 616.0, -492.0
    settle_maps.B = K.B
    a, b, p, m, z, g = settle_maps.hanui_camp()
    dx, dy = hx - settle_maps.HANUI[0], hy - settle_maps.HANUI[1]
    a, b, p, m, g = ([shift(o, dx, dy) for o in q] for q in (a, b, p, m, g))
    settle_maps.murmur(p)
    s.props += p
    s.blocks += b
    s.markers += m
    s.taken.append(Point(hx, hy).buffer(24))
    s.nogo.append(Point(hx, hy).buffer(18))
    s.gates = g
    P.camp = (a, dict(z[0], air='river'))
    # 숲 어귀는 열려 있다(forest_maps.py, 빛 결정 숲). 레벨이 모자라면 문턱(Threshold)이 막는다. 물러난 사람들의 경고판이 길섶에 선다
    s.put('wd_sign', (95.5, -668), 40, .9, 2.0, force=True), s.put('wd_sign', (110.5, -676), 55, .9, 2.0, force=True)
    s.taken += [Point(95.5, -668).buffer(2.4), Point(110.5, -676).buffer(2.4)]
    for i, c, n in (('n_lamp_bank', (31, -248), '북쪽 밭둑'), ('n_lamp_forest', (12, -552), '숲 어귀'), ('n_lamp_field', (222, -390), '북쪽 묵은 밭'), ('n_lamp_ford', (420, -408), '돌여울'), ('n_lamp_hill', (572, -330), '바람받이 언덕'),
                    ('n_lamp_hunt', (446, -632), '사냥꾼 숲'), ('n_lamp_deep', (90, -662), '숲의 문'), ('n_lamp_wood', (206, -560), '젖은 숲길'), ('n_lamp_hill2', (676, -350), '언덕 동쪽'), ('n_lamp_field2', (236, -262), '묵은 밭 동쪽'), ('n_lamp_field3', (-20, -400), '묵은 밭 서쪽'), ('n_lamp_hunt2', (640, -600), '사냥꾼 숲 동쪽')):
        s.lamp(i, c, n)
    pack(s, 'n_named_hunt', (520, -620), 'named', '네임드'), pack(s, 'n_named_forest', (150, -640), 'named', '네임드'), pack(s, 'n_elite_wind', (674, -266), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='바람에 날려 온 짐')
    pack(s, 'n_altar_field', (280, -300), 'rune_altar', '룬 제단'), pack(s, 'n_elite_field', (-40, -470), 'elite_chest', '정예 무리', look='cart_pile', cache_name='버린 씨앗 수레')
    s.find('f_stele2', 'stele', (30, -552), '숲 경계 비석', '숲 경계 비석 탁본', '「여기부터는 불을 들고 걷지 않는다. 숲이 불을 기억한다.」 나무꾼들의 이름이 아래에 새겨졌고, 마지막 이름만 반쯤 새기다 말았다.', yaw=45, flag='rub_2')
    s.find('n_rem_hunt', 'remains', (402, -572), '사냥꾼 움막의 가죽', '사냥꾼 움막의 가죽', '무두질하다 만 가죽이 스물. 안쪽에 숯으로 그린 발자국 하나. 늑대 발보다 두 배가 크다.', look='traveler_pack', yaw=30)
    s.farmstead((128, -330), 4, 'c'), s.farmstead((-34, -290), 4, 'c')


def city(s, P):
    s.road('king', [(991, -126), (993, -170), (994, -204), (1012, -273), (964, -340), (890, -399), (916, -456), (994, -489), (1090, -470), (1174, -430), (1222, -404), (1273, -363)], 9.0, 'road', 'ruin')
    s.road('wall', [(890, -399), (826, -450), (796, -540), (846, -632), (960, -700), (1100, -716), (1222, -697), (1290, -690)], 5.0, 'road', 'ruin')
    s.road('south', [(1012, -273), (1080, -246), (1160, -226), (1222, -232), (1260, -250)], 5.5, 'road', 'ruin')
    s.road('keep', [(994, -489), (1010, -560), (1060, -606), (1140, -600), (1180, -520), (1174, -430)], 6.0, 'road', 'ruin')
    s.road('keep_n', [(1060, -606), (1040, -660), (1100, -716)], 4.5, 'road', 'ruin')
    s.road('alley_a', [(1012, -273), (1070, -320), (1110, -390), (1090, -470)], 4.5, 'road', 'ruin')
    s.road('alley_b', [(1110, -390), (1180, -340), (1160, -226)], 4.5, 'road', 'ruin')
    s.road('alley_c', [(964, -340), (890, -300), (842, -350), (826, -450)], 4.5, 'road', 'ruin')
    s.road('alley_d', [(916, -456), (900, -540), (960, -600), (1010, -560)], 4.5, 'road', 'ruin')
    P.zone(s, 'c_barr', '바라크 거리', (730, -520, 960, -200), 'barrack', D_, [10, 12], 15, 'fort', look='stone', edge='ruin', cover='gravel')
    P.zone(s, 'c_keep', '무너진 성', (940, -780, 1300, -500), 'keep', D_, [11, 13], 16, 'beacon', look='stone', edge='ruin', cover='moss')
    P.zone(s, 'c_north', '무너진 북쪽 성벽 밑', (730, -780, 950, -500), 'stones', D_, [11, 13], 12, 'war', look='stone', edge='ruin', cover='moss')
    P.zone(s, 'c_town', '묻힌 성읍', (730, -520, 1300, -170), 'town', D_, [9, 12], 22, 'burnt', look='stone', edge='ruin', cover='gravel')
    s.landmarks.append(dict(id='keep', look='giant_keep', at=[1104, -540], size=[26, 8.6], h=19.4, name='무너진 성'))
    s.taken.append(box(1086, -550, 1122, -526)), s.solid.append(box(1088, -548, 1120, -532))
    s.put('curb_stones', (985.6, -158), 80), s.put('curb_stones', (999.4, -162), 100)
    s.puts([('rune_fountain', 0, 0, 45, 1.7, 1.6), ('st_well', 6, 5, 0, 1.6, 2.4)], (1026, -290))
    for i, c, n in (('c_lamp_gate', (1003, -232), '성읍 남문 안'), ('c_lamp_market', (1000, -282), '성읍 시장'), ('c_lamp_barr', (878, -406), '바라크 거리'), ('c_lamp_wall', (806, -548), '북서 성벽 밑'), ('c_lamp_square', (1000, -478), '성읍 광장'),
                    ('c_lamp_keep', (1052, -596), '무너진 성'), ('c_lamp_north', (1090, -706), '북쪽 성벽 길'), ('c_lamp_alley', (1186, -346), '동쪽 골목'), ('c_lamp_east', (1186, -438), '성 아래 길'), ('c_lamp_nw', (900, -668), '무너진 망루 밑'), ('c_lamp_south', (1150, -236), '남쪽 골목'), ('c_lamp_w', (850, -330), '서쪽 골목')):
        s.lamp(i, c, n)
    pack(s, 'c_named_town', (1130, -330), 'named', '네임드'), pack(s, 'c_named_keep', (1150, -650), 'named', '네임드'), pack(s, 'c_elite_barr', (800, -290), 'elite_chest', '정예 무리', look='cart_pile', cache_name='바라크 무기고의 궤')
    pack(s, 'c_altar_north', (780, -660), 'rune_altar', '룬 제단'), pack(s, 'c_elite_keep', (1000, -640), 'elite_chest', '정예 무리', look='cart_pile', cache_name='성에서 끌어낸 함')
    s.find('f_stele1', 'stele', (1006, -214), '성벽 수호 비석', '성벽 수호 비석 탁본', '「이 성벽은 태양의 룬으로 굳혔으니 결코 무너지지 않는다.」 밑돌에 누군가 나중에 새긴 글이 있다. 「룬이 꺼졌다. 이제 그냥 돌이다.」', yaw=45, flag='rub_1')
    s.find('c_rub_wall', 'rubble', (900, -620), '금 간 성벽 잔해', yaw=10), s.find('c_hid_wall', 'cache', (900, -620), '잔해에 묻힌 수비대 궤짝', look='raider_crate', hidden_by='c_rub_wall', yaw=10)
    s.markers.append(K.B.find('c_rem_room', 'remains', (903.7, -616.3), '밖에서 잠긴 방', '밖에서 잠긴 방',
           '스무 명 남짓이 문 쪽에 몰려 굳어 있다. 빗장은 바깥에서 걸렸다. 문밖에 앉은 채 굳은 사람의 창 자루에 새긴 글. 「밖이 더 위험하다. 조용해지면 열어 주기로 했다.」', yaw=40, hidden_by='c_rub_wall', flag='item_bolt'))   # 꾸밈이 다시 섞이지 않게 표식만 더한다(자리는 interact_spots로 고름)
    s.find('c_rem_market', 'remains', (1034, -282), '시장 저울', '시장 저울', '한쪽 접시에는 보리 한 줌, 다른 쪽에는 열쇠 꾸러미. 저울은 보리 쪽으로 기울어 있다.', look='scales', yaw=30)
    for k, st in (('king', 15), ('south', 15), ('alley_a', 14), ('alley_b', 15), ('alley_c', 15), ('alley_d', 15), ('wall', 18)):
        shells(s, k, st, start=100 if k == 'king' else 16, trades=('barrack',) if k in ('alley_c', 'alley_d') else ('town', 'craft'))


def brazier(s, P):
    s.road('king', [(1174, -430), (1222, -404), (1273, -363), (1318, -410), (1350, -452)], 9.0, 'road', 'ruin')
    s.road('wall', [(1160, -708), (1222, -697), (1290, -690), (1420, -664), (1490, -590), (1486, -490), (1440, -452)], 5.0, 'road', 'ruin')
    s.road('south', [(1160, -226), (1222, -232), (1270, -262), (1300, -291), (1390, -276), (1470, -330), (1476, -410), (1486, -490)], 5.5, 'road', 'ruin')
    s.road('craft', [(1273, -363), (1300, -291)], 5.0, 'road', 'ruin')
    s.road('ring', [(1350, -452), (1322, -500), (1336, -556), (1386, -576), (1430, -548), (1440, -490), (1440, -452), (1392, -440), (1350, -452)], 7.0, 'road', 'ruin')
    s.road('crypt', [(1486, -490), (1530, -466), (1561, -462), (1610, -430), (1660, -399), (1730, -430), (1772, -480), (1750, -552), (1723, -590)], 6.0, 'road')
    s.road('crow', [(1660, -399), (1642, -320), (1660, -250), (1657, -212), (1650, -160), (1636, -120)], 5.0)
    s.road('graves', [(1723, -590), (1660, -620), (1610, -560), (1610, -430)], 4.5)
    s.road('rim', [(1772, -480), (1850, -430), (1840, -330), (1750, -290), (1660, -250)], 4.5)
    s.road('north', [(1336, -556), (1330, -630), (1290, -690)], 4.5, 'road', 'ruin')
    P.zone(s, 'b_craft', '장인 거리', (1200, -420, 1520, -190), 'craft', D_, [10, 12], 14, 'burnt', look='stone', edge='ruin', cover='gravel')
    P.zone(s, 'b_braz', '거대 화로', (1200, -780, 1520, -400), 'brazier', D_, [11, 13], 18, 'gold', look='stone', edge='ruin', cover='gravel')
    P.zone(s, 'b_crypt', '이름 지운 무덤밭', (1510, -780, 1930, -400), 'grave', D_, [13, 15], 20, 'crow', edge='ruin', cover='moss')
    P.zone(s, 'b_out', '성벽 밖 까마귀 들', (1510, -410, 1930, -190), 'crow', B_, [11, 13], 16, 'crow', edge='rocks', cover='gravel')
    wall = LineString([(1440, -206), (1525, -354), (1540, -440)]), LineString([(1546, -486), (1566, -552), (1530, -640), (1507, -720)])
    for ln in wall:
        n = max(1, round(ln.length / 11))
        for i in range(n):
            p, q = ln.interpolate(i / n, normalized=True), ln.interpolate((i + 1) / n, normalized=True)
            seg = [(round(p.x, 1), round(p.y, 1)), (round(q.x, 1), round(q.y, 1))]
            s.block(K.B.path(seg, 3.2, 'rampart', h=5.2), LineString(seg).buffer(2.4))
    s.landmarks.append(dict(id='brazier', look='brazier', at=[1384, -508], r=6.0, h=7.0, name='거대 화로', flag='q_s03'))
    s.taken.append(Point(1384, -508).buffer(12))
    s.markers.append(K.B.find('f_brazier', 'beacon', (1384, -508), '꺼진 거대 화로', vigil='brazier', flag='q_s03', wide=6.0))
    exit_(s, 'entrance', 'dungeon_01', (1723, -604), '잊힌 지하 묘소', r=2.2)
    for i, c, n in (('b_lamp_king', (1262, -350), '장인 거리'), ('b_lamp_ring', (1342, -440), '거대 화로'), ('b_lamp_north', (1296, -678), '북쪽 성벽 길'), ('b_lamp_east', (1494, -500), '동문 안'), ('b_lamp_grave', (1652, -408), '무덤밭 어귀'),
                    ('b_lamp_crypt', (1738, -576), '묘소 어귀'), ('b_lamp_crow', (1650, -262), '성벽 밖'), ('b_lamp_rim', (1846, -420), '벼랑 끝'), ('b_lamp_craft', (1398, -284), '장인 거리 동쪽'), ('b_lamp_ne', (1440, -650), '화로 북쪽'), ('b_lamp_graves', (1618, -566), '무덤밭 안')):
        s.lamp(i, c, n)
    pack(s, 'b_named_braz', (1384, -620), 'named', '네임드'), pack(s, 'b_named_grave', (1820, -560), 'named', '굶주린 순례자 엘다', mobs=[['brute', 'named', 'elda'], ['husk', ''], ['husk', '']], flag='elda_down'), pack(s, 'b_named_crow', (1612, -308), 'named', '네임드'), pack(s, 'b_named_howl', (1780, -340), 'named', '밤을 우는 것', mobs=[['beast_alpha', 'named', 'beast_howler'], ['hound', ''], ['hound', ''], ['hound', '']])
    pack(s, 'b_elite_craft', (1420, -240), 'elite_chest', '정예 무리', look='cart_pile', cache_name='장인의 연장 함'), pack(s, 'b_altar_grave', (1570, -620), 'rune_altar', '룬 제단'), pack(s, 'b_elite_crow', (1560, -290), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='성벽을 넘다 떨어진 짐')
    s.find('b_rem_braz', 'remains', (1370, -494), '화로지기의 마지막 자리', '화로지기의 마지막 자리', '무릎 위에 나무패가 놓여 있다. 「타무 보아라. 장작은 바람 드는 쪽부터 넣어라. 불이 붙으면 아래에서 짐승이 몰려오니 자리 잡을 때까지 꼭 지켜야 한다. 아버지가.」', look='remains_kneel', yaw=45, flag='item_plate')
    s.find('f_stele3', 'stele', (1340, -446), '화로 고원 이정 비석', '화로 고원 이정 비석 탁본', '「이 불이 꺼지면 들판의 등이 차례로 꺼진다. 서쪽부터.」', yaw=45, flag='rub_3')
    s.find('b_stele_grave', 'stele', (1700, -420), '이름을 지운 비석', '이름을 지운 비석 탁본', '비석 앞면을 통째로 밀어 냈다. 뒷면 아래에 작게. 「아래에서 부르면 대답하게 되므로.」', yaw=45)
    for k, st in (('south', 15), ('craft', 14), ('wall', 20), ('north', 16)):
        shells(s, k, st, start=20, trades=('craft', 'town'))


def east(s, P):
    s.road('pilgrim', [(1390, -50), (1446, -82), (1480, -93), (1524, -98), (1580, -40), (1630, 2), (1700, 2), (1768, -30)], 6.0, 'road')
    s.road('crow', [(1660, -250), (1657, -212), (1650, -160), (1610, -110), (1550, -72)], 5.0)
    s.road('cave', [(1630, 2), (1644, 90), (1696, 200), (1662, 290), (1604, 368), (1596, 410)], 5.0)
    s.road('dig', [(1700, 2), (1780, 60), (1830, 140), (1846, 230), (1770, 300), (1662, 290)], 5.0)
    s.road('slope', [(1524, -98), (1530, 10), (1550, 110), (1540, 220), (1604, 368)], 4.5)
    s.road('mid', [(1550, 110), (1644, 90)], 4.5)
    s.road('cliff', [(1650, -160), (1730, -140), (1810, -160), (1860, -90), (1768, -30)], 4.5)
    s.road('gate', [(1858, -92), (1886, -88), (1912, -86), (1940, -80)], 6.0, 'road')
    P.zone(s, 'e_post', '징발군 길목 초소', [(1610, 34), (1664, 34), (1676, 92), (1622, 92)], 'levy', 'levy', [11, 13], 2, 'war', edge='ruin', cover='gravel', gap=24)
    scenes.outpost(s, 'cave', 62), scenes.convoy(s, 'cave', ((190, 1), (330, -1)))
    scenes.tally_yard(s, (1646, 63.6))
    P.zone(s, 'e_abbey', '꺼진 등불의 길', [(1700, -110), (1930, -110), (1930, 40), (1600, 60), (1470, -30), (1470, -130), (1600, -130)], 'abbey', D_, [10, 12], 10, 'pilgrim', edge='ruin')
    P.zone(s, 'e_crow', '까마귀 벼랑', (1470, -230, 1930, -80), 'crow', B_, [10, 13], 12, 'crow', edge='rocks', cover='gravel')
    P.zone(s, 'e_dig', '고대 유적 발굴지', (1730, 30, 1930, 390), 'dig', D_, [12, 14], 16, 'war', edge='ruin', cover='gravel')
    P.zone(s, 'e_cave', '달아난 이들의 굴', (1470, 20, 1740, 390), 'cave', S_, [11, 13], 18, 'caravan', edge='rocks')
    exit_(s, 'abbey', 'monastery_01', (1772, -34), '꺼진 등불 수도원')
    s.landmarks.append(dict(id='abbey_gate', look='gate', at=[1778, -40], size=[7, 3], h=6, yaw=45, solid=False, name='꺼진 등불 수도원'))
    s.landmarks.append(dict(id='sink_dig', look='sinkhole', at=[1872.0, 246.0], r=3.8, h=8.0, solid=False, name='무너진 발굴 갱 — 고대 석축으로'))
    exit_(s, 'sink_dig', 'under_01', (1866, 243), '무너진 발굴 갱 — 고대 석축으로', 'sinkhole', [35.5, -76.5])
    s.road('dig_in', [(1846, 230), (1863, 241)], 5.0, soft=False)
    s.props += K.B.caged((1890, 180), (1860, 190))
    s.find('cage_dig', 'cage', (1890, 180), '발굴꾼의 우리', None, '풀려난 사람이 연장을 챙겨 들고 서쪽으로 달아났다', yaw=170)
    for i, c, n in (('lamp_abbey', (1748, -14), '수도원 어귀'), ('e_lamp_west', (1514, -88), '비석 언덕 너머'), ('e_lamp_crow', (1660, -150), '까마귀 벼랑'), ('e_lamp_cave', (1654, 100), '달아난 이들의 굴'), ('e_lamp_dig', (1822, 146), '유적 발굴지'),
                    ('e_lamp_dig2', (1780, 288), '발굴지 남쪽'), ('e_lamp_back', (1612, 350), '목책 뒷길'), ('e_lamp_slope', (1540, 120), '서쪽 비탈'), ('e_lamp_cliff', (1840, -120), '벼랑 끝')):
        s.lamp(i, c, n)
    pack(s, 'e_named_crow', (1760, -190), 'named', '네임드'), pack(s, 'e_named_cave', (1600, 190), 'named', '네임드'), pack(s, 'b9', (1890, 100), 'elite_chest', '정예 무리', look='cart_pile', cache_name='발굴꾼의 연장 궤'), pack(s, 'e_altar', (1500, 270), 'rune_altar', '룬 제단')
    s.find('l_post_board', 'remains', (1646, 63.6), '호송 셈판', '호송 셈판', '판자에 분필로 적었다. 「서쪽 역참 일곱. 둘 뽑음. 둘 보냄. 셋 잃음.」 보낸 둘은 따로 적었다. 「하나는 키 크고 왼손 새끼손가락 짧음. 힘 좋음. 보루로.」', look='tally_board', yaw=30, flag='item_levy_board')
    s.find('e_rem_cave', 'remains', (1706, 214), '굴 앞의 아기 신', '굴 앞의 아기 신', '아기 신 한 짝을 돌 위에 올려 두었다. 굴 안에서 다른 한 짝이 나왔다. 발은 없다.', look='traveler_pack', yaw=20)
    s.find('e_stele_crow', 'stele', (1560, -80), '벼랑 이정 비석', '벼랑 이정 비석 탁본', '「동, 등불의 집. 하루를 걸어온 이에게 하룻밤을 준다.」 하룻밤이라는 글자를 누가 긁었다.', yaw=45)


def south(s, P):
    s.road('ore', [(1126, 300), (1150, 346), (1156, 374), (1160, 420), (1192, 466), (1240, 500)], 5.0)
    s.road('trade2', [(1396, 296), (1430, 340), (1440, 374), (1448, 420), (1480, 470), (1500, 512)], 6.0, 'road')
    s.road('stock', [(1500, 512), (1534, 526), (1570, 556)], 6.0, 'road', 'ruin', soft=False)
    s.road('fort', [(1570, 556), (1620, 600), (1676, 660), (1714, 724), (1752, 770)], 6.5, 'road')
    s.road('back', [(1662, 290), (1604, 368), (1598, 430), (1640, 500), (1620, 600)], 5.0)
    s.road('ridge', [(1240, 500), (1256, 580), (1290, 650), (1340, 710), (1346, 780)], 5.0)
    s.road('sunk', [(1080, 760), (1117, 772), (1180, 806), (1270, 800), (1346, 780)], 5.0)
    s.road('low', [(1346, 780), (1440, 790), (1540, 760), (1640, 770), (1714, 724)], 4.5)
    s.road('canyon', [(1540, 760), (1556, 806), (1560, 862), (1558, 890)], 7.0)
    s.road('mid', [(1290, 650), (1380, 610), (1450, 560), (1500, 512)], 4.5)
    s.road('orel', [(1160, 420), (1240, 410), (1320, 440), (1310, 520), (1240, 500)], 4.5)
    s.road('west', [(1192, 466), (1150, 560), (1170, 660), (1230, 720), (1270, 800)], 4.5)
    s.road('east', [(1640, 500), (1760, 480), (1820, 580), (1790, 690), (1714, 724)], 4.5)
    P.zone(s, 's_post', '징발군 보루 초소', [(1622, 616), (1672, 604), (1704, 664), (1652, 690)], 'levy', 'levy', [15, 17], 2, 'war', edge='ruin', cover='gravel', gap=24)
    scenes.outpost(s, 'fort', 100), scenes.convoy(s, 'fort', ((22, -1), (168, 1), (222, -1))), scenes.convoy(s, 'back', ((60, 1), (170, -1), (262, 1)))
    P.zone(s, 's_ore', '버려진 광석장', [(1100, 350), (1350, 350), (1350, 560), (1100, 640)], 'ore', 'miners', [8, 10], 14, 'burnt', look='ash', edge='rocks', cover='gravel')
    P.zone(s, 's_stock', '사슬 약탈단 목책', [(1420, 460), (1600, 460), (1600, 600), (1420, 600)], 'chain', C_, [10, 12], 10, 'caravan', edge='bank', cover='gravel')
    P.zone(s, 's_road', '약탈단이 지키는 길목', (1340, 350, 1700, 470), 'chain', C_, [9, 11], 10, 'caravan', cover='gravel')
    P.zone(s, 's_fort', '외성 보루 앞', (1600, 600, 1930, 890), 'fort', D_, [15, 18], 14, 'fort', edge='ruin', cover='gravel')
    P.zone(s, 's_cliff', '깎인 벼랑길', (1600, 400, 1930, 610), 'cliff', B_, [12, 14], 12, 'crow', edge='rocks', cover='gravel')
    P.zone(s, 's_hole', '꺼진 구멍', (1100, 690, 1470, 890), 'cliff', D_, [8, 10], 12, 'river', edge='rocks', cover='moss')
    P.zone(s, 's_burn', '불탄 산등성이', (1100, 350, 1700, 890), 'burnt', B_, [9, 12], 22, 'burnt', crop=('char',), cover='gravel')
    # 서쪽 골짜기 움막(q_c01 돌려보낸 편지): 성채를 나온 병사가 혼자 산다. 사람과 편지는 이야기 쪽이 놓는다
    s.puts([('fw_hut', 0, 0, 45, 2.5, 2.6), ('firewood', 3.8, 1.6, 20, .8, .8), ('hide_rack', -4.2, 2.6, 70, .8, 1.8), ('traveler_pack', 2.6, 4.2, 30, .5, .6)], (1134, 612))
    s.markers.append(dict(id='valley_hut', type='spot', at=[1137.4, 615.4], name='골짜기 움막')), s.taken.append(Point(1135, 613).buffer(7))
    # 목책: 여덟 모 말뚝 담. 북서·남동 문은 상단길, 남쪽 담 밑이 헐겁다
    x, y = 1534.0, 526.0
    ring = [(x - 46, y - 22), (x - 26, y - 40), (x + 28, y - 40), (x + 50, y - 20), (x + 50, y + 24), (x + 30, y + 42), (x - 28, y + 42), (x - 46, y + 24), (x - 46, y - 22)]
    road = unary_union([LineString(p).buffer(w / 2 + 1.6) for p, w, _, _ in s.roads.values()])
    for ln in K.lines(LineString(ring).difference(road)):
        n = max(1, round(ln.length / 3.1))
        for i in range(n):
            p, q = ln.interpolate((i + .5) / n, normalized=True), ln.interpolate(min(1, (i + .6) / n), normalized=True)
            s.put('palisade', (p.x, p.y), K.yaw_of((p.x, p.y), (q.x, q.y)), 1.3, 2.4, force=True)
    s.puts([('camp_tent', -24, -18, 20, 2.0, 2.3), ('camp_tent', -12, -26, 40, 2.0, 2.3), ('merchant_tent', 14, -24, 0, 2.2, 2.4), ('nm_debts', 6, -10, 40, .6, 1.6), ('cage', 28, 8, 170, 1.0, 2.0), ('cage', 32, 14, 160, 1.0, 2.0), ('fire_pit', -8, 12, 0, .8, .5, w_(1.6)),
            ('st_wares', -20, 18, 0, .8, .6), ('merchant_wagon', -30, 8, 60, 1.7, 2.2), ('cart_wreck', 20, 30, 20, 1.5, 1.2), ('weapon_rack', 24, -16, 0, .6, 2.0), ('banner_pole', 0, -30, 0, .35, 3.3)], (x, y))
    s.lamp('s_lamp_stock', (x + 8, y - 6), '약탈단 목책')
    s.props += K.B.prisoners([(x + 27, y + 2), (x + 28, y + 8), (x + 32, y + 14)], (x, y), [(x + 20, y + 10), (x - 4, y + 2), (x - 34, y - 14), (x - 54, y - 56)])
    s.find('cage_stockade', 'cage', (x + 27, y + 2), '사슬 우리', None, '자물쇠가 부서지고 우리 문이 열렸다', yaw=170)
    # g1.3.292 목책 안뜰 = 사슬 감독 브렌(대본 q_m03). 네드는 목책 앞 길목에서 통행값을 받는다(둘이 한꺼번에 덤비지 않게)
    s.markers.append(dict(id='bren', type='reward', reward='named', at=[x + 6, y + 14], name='사슬 감독 브렌', flag='bren_down', mobs=[['slaver', 'named', 'bren'], ['thrall', ''], ['thrall', ''], ['thrall', '']]))
    s.markers.append(dict(id='m03_look', type='spot', at=[1467.0, 448.0], name='목책이 보이는 길'))
    s.markers += [K.B.find('stele_stockade', 'stele', (x + 13, y + 21), '쌓인 비석 조각', '쌓인 비석 조각 탁본',
                           '약탈단이 들판의 비석을 깨서 여기 쌓아 두었다. 룬이 남은 조각만 골라 가르드에게 보낸다. 맨 위 조각에 꼬리를 끌며 떨어지는 별이 새겨져 있다.', yaw=20, look='stele_comet', flag='rub_stockade'),
                  K.B.find('f_bren_ledger', 'remains', (x + 18, y - 19), '브렌의 천막 앞 궤짝', '브렌의 장부 조각',
                           '「이번 달 룬 마흔두 개. 여덟 개 모자람. 가르드 님께는 다음 달에 꼭 채우겠다고 할 것. 지난달에도 봐주셨으니 이번엔 정말 위험하다.」', yaw=300)]
    pack(s, 'b7', (1406, 372), 'named', '빚 받는 네드', faction='raiders', mobs=[['xbow', 'named', 'xbow_ned'], ['raider', ''], ['raider', '']])
    s.markers += [K.B.find('f_rub3', 'rubble', (x - 8, y + 48), '흙으로 덮은 더미', yaw=30), K.B.find('f_hid3', 'cache', (x - 8, y + 48), '흙에 묻은 약탈단 궤짝', look='raider_crate', hidden_by='f_rub3', yaw=30)]
    # 외성 보루의 무너진 아랫문(g1.3.322에 열었다)
    s.landmarks.append(dict(id='bulwark_gate', look='gate', at=[1757, 778], size=[8, 3], h=7, yaw=45, solid=False, name='외성 보루'))
    exit_(s, 'bulwark', 'bulwark_01', (1753, 772), '무너진 외성 보루로', 'slope', BW_IN, r=2.4)
    s.block(K.B.path([[1700, 800], [1744, 786]], 3.2, 'rampart', h=5.6), LineString([(1700, 800), (1744, 786)]).buffer(2.4)), s.block(K.B.path([[1766, 770], [1800, 730]], 3.2, 'rampart', h=5.6), LineString([(1766, 770), (1800, 730)]).buffer(2.4))
    s.solid.append(Polygon([(1700, 806), (1748, 790), (1772, 774), (1806, 736), (1930, 780), (1930, 890), (1690, 890)]))
    # 광산과 구멍
    s.landmarks.append(dict(id='ore_cliff', look='ore_cliff', at=[1262.0, 470.0], size=[15.0, 29.0], h=30, solid=False, name='광맥 절벽'))
    exit_(s, 'mine', 'under_01', (1246, 506), '무너진 룬 광산 갱도 — 광부 야영지로', 'mine', [53.0, -17.0], r=2.2)
    s.landmarks.append(dict(id='sink_village', look='sinkhole', at=[1352.0, 792.0], r=4.6, h=8.0, solid=False, name='꺼진 구멍 — 들판 밑 지하로'))
    exit_(s, 'sink_village', 'under_01', (1347, 786), '꺼진 구멍 — 들판 밑 지하로', 'sinkhole', [5.5, 5.5])
    for i, c, n in (('s_lamp_ore', (1200, 458), '버려진 광석장'), ('s_lamp_mine', (1230, 490), '광산 길'), ('s_lamp_road', (1438, 410), '목책 앞 길목'), ('s_lamp_back', (1606, 440), '목책 뒷길'), ('s_lamp_ridge', (1284, 636), '불탄 산등성이'), ('s_lamp_hole', (1330, 768), '꺼진 구멍'),
                    ('s_lamp_fort', (1702, 726), '외성 보루 앞'), ('s_lamp_out', (1612, 588), '목책 남쪽'), ('s_lamp_low', (1530, 768), '남쪽 낮은 길'), ('s_lamp_west', (1160, 570), '서쪽 비탈'), ('s_lamp_east', (1812, 570), '깎인 벼랑길'), ('s_lamp_sunk', (1190, 798), '가라앉은 마을 쪽')):
        s.lamp(i, c, n)
    pack(s, 's_named_ore', (1300, 390), 'named', '네임드'), pack(s, 's_named_fort', (1660, 830), 'named', '네임드'), pack(s, 's_elite_ridge', (1420, 680), 'elite_chest', '정예 무리', look='cart_pile', cache_name='불에 그슬린 함'), pack(s, 's_altar', (1140, 700), 'rune_altar', '룬 제단'), pack(s, 's_elite_cliff', (1760, 540), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='벼랑 밑에 떨어진 짐')
    s.find('s_rem_ore', 'remains', (1176, 436), '도망친 광부', '도망친 광부', '발목에 끊어진 룬 사슬이 감겨 있다. 고리를 돌로 수없이 내리친 자국이 있다. 발목도 성하지 않다.', look='remains_kneel', yaw=60, flag='item_chain')
    s.find('s_rem_fort', 'remains', (1700, 696), '보루 앞의 군기', '보루 앞의 군기', '깃대를 문 쪽으로 눕혀 놓았다. 천에는 「나팔이 울리면 길을 비킬 것」이라고 적혀 있다.', look='fallen_flag', yaw=20)


def sunken(s, P):
    s.road('bank', [(420, 610), (481, 606), (540, 612), (596, 676), (652, 738), (752, 736), (850, 712), (916, 726), (960, 748)], 5.0)
    s.road('sunk', [(960, 748), (1030, 756), (1080, 760), (1117, 772), (1180, 806)], 5.0)
    s.road('dike', [(850, 712), (880, 780), (960, 822), (1044, 812), (1080, 760)], 4.5)
    s.road('ferry', [(540, 612), (620, 566), (720, 570), (800, 610), (850, 712)], 4.5)
    s.road('north', [(806, 612), (822, 588)], 5.0, soft=False)
    s.road('x_ferry', [(818, 594), (846, 538)], 8.0, 'stone', 'ruin', soft=False)
    s.road('barn', [(842, 546), (868, 470), (950, 420), (1050, 420), (1080, 500), (1000, 560), (900, 520), (868, 470)], 4.5)
    s.road('low', [(596, 676), (560, 760), (640, 820), (760, 810), (880, 780)], 4.5)
    s.river('run', [(472, 330), (478, 376), (560, 428), (640, 476), (740, 516), (832, 566), (920, 604), (976, 640), (1010, 690)], 13.0, 2.6, 5.2)
    P.zone(s, 'l_barn', '불탄 곳간 들', [(740, 340), (1140, 340), (1140, 640), (1000, 640), (832, 566), (640, 476), (560, 428)], 'burnt', B_, [7, 9], 12, 'burnt', crop=('char',), cover='gravel')
    P.zone(s, 'l_lake', '가라앉은 마을', (850, 640, 1140, 890), 'sunk', 'sunken', [8, 11], 16, 'river', edge='forest', cover='moss')
    P.zone(s, 'l_ferry', '가라앉은 나루', (460, 340, 860, 650), 'ford', B_, [6, 8], 14, 'reed', crop=('reed',), edge='forest', cover='moss')
    P.zone(s, 'l_low', '물 먹은 들', (460, 640, 860, 890), 'field', B_, [6, 8], 16, 'reed', crop=('reed', 'dead'), edge='forest', cover='moss')
    r = s.rng
    for _ in range(160):                       # 물에 반쯤 잠긴 집들: 못 둘레에 고리로
        a, d = r.uniform(0, math.tau), r.uniform(26, 84)
        c = (985 + d * 1.15 * math.cos(a), 742 + d * .85 * math.sin(a))
        if s.free(c, 4.4):
            s.put('sunken_house', c, r.uniform(0, 360), 2.8, 2.6), s.taken.append(Point(c).buffer(8.5))
    for i, c, n in (('l_lamp_ferry', (612, 578), '가라앉은 나루'), ('l_lamp_bank', (644, 726), '물 먹은 들'), ('lamp_village', (942, 738), '가라앉은 마을'), ('l_lamp_east', (1088, 750), '못 동쪽 둑'), ('l_lamp_barn', (880, 462), '불탄 곳간 들'), ('l_lamp_barn2', (1070, 432), '곳간 터'),
                    ('l_lamp_low', (650, 808), '남쪽 물가'), ('l_lamp_dike', (950, 812), '둑 위'), ('l_lamp_west', (530, 604), '서쪽 물가'), ('l_lamp_mid', (792, 620), '돌다리목')):
        s.lamp(i, c, n)
    pack(s, 'l_named_lake', (1008, 812), 'named', '네임드'), pack(s, 'l_named_barn', (1010, 490), 'named', '네임드'), pack(s, 'b8', (1040, 700), 'elite_chest', '정예 무리', look='cart_pile', cache_name='물에서 건진 함'), pack(s, 'l_elite_ferry', (700, 620), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='나루에 두고 간 짐'), pack(s, 'l_altar', (520, 700), 'rune_altar', '룬 제단')
    s.taken.append(Point(930, 744).buffer(1.6))   # 옛 자리: 집이 덮어 손이 안 닿았다(꾸밈이 다시 섞이지 않게 자리만 남김)
    s.props.append(K.B.prop('st_well', (933.4, 733.6), 0, r=1.6, h=2.4))
    s.markers.append(K.B.find('f_rem3', 'remains', (935.6, 735.4), '우물가에 굳은 여자', '우물가의 신발', '아이 신발 한 짝을 품에 안고 있다. 안쪽에 「니안」이라고 바느질되어 있다. 둘레의 흙이 손톱으로 파여 있다. 무너져 내린 땅을 맨손으로 파다가 굳은 것이다.', look='remains_kneel', yaw=45, flag='item_shoe'))
    s.find('f_rub2', 'rubble', (890, 800), '내려앉은 지붕 더미', yaw=20), s.find('f_hid2', 'remains', (890, 800), '지붕에 깔린 사람', '지붕에 깔린 사람', '팔 하나로 지붕을 받친 모양 그대로다. 그 밑에 빈 요람이 있다. 요람은 비어 있었다.', hidden_by='f_rub2', yaw=20)
    s.find('l_rem_barn', 'remains', (960, 430), '타다 만 곳간 문', '타다 만 곳간 문', '문빗장이 바깥에 걸려 있다. 안쪽 문짝에는 도끼 자국. 도끼는 안에 없다.', look='door_leaf', yaw=30)


def southwest(s, P):
    s.road('south', [(30, 130), (38, 186), (38, 214), (-10, 290), (36, 356), (94, 402), (180, 440), (274, 456), (346, 548), (420, 610), (481, 606), (540, 612)], 5.5)
    s.road('west', [(-10, 290), (-90, 306), (-140, 350), (-156, 460), (-136, 560), (-60, 604), (40, 604), (150, 560), (180, 440)], 5.0)
    s.road('mill', [(38, 214), (120, 236), (202, 290), (300, 300), (344, 370), (274, 456)], 4.5)
    s.road('dig', [(40, 604), (60, 670), (160, 676), (250, 640), (346, 548)], 4.5)
    s.road('fold', [(150, 560), (240, 556), (346, 548)], 4.5)
    s.road('mid', [(94, 402), (40, 480), (40, 604)], 4.5)
    s.road('far', [(-140, 350), (-200, 300), (-170, 230), (-70, 226), (38, 214)], 4.5)
    s.river('run', [(440, 150), (414, 222), (430, 300), (472, 366), (560, 428)], 13.0, 2.6, 5.2)
    P.zone(s, 'g_tower', '외톨이 등탑', (-260, 170, -60, 420), 'tower', B_, [4, 6], 12, 'beacon', edge='rocks')
    P.zone(s, 'g_salt', '소금 마른 못', [(-260, 410), (10, 410), (10, 580), (-20, 720), (-260, 720)], 'salt', B_, [5, 7], 12, 'fort', look='ash', edge='rocks', cover='gravel')
    P.zone(s, 'g_fold', '양치기 돌담', [(10, 470), (300, 470), (300, 600), (0, 600)], 'shepherd', B_, [5, 7], 10, 'pasture')
    P.zone(s, 'g_quarry', '돌 깎던 터', (-30, 590, 330, 720), 'quarry', B_, [6, 8], 10, 'stubble', edge='rocks', cover='gravel')
    P.zone(s, 'g_field', '남쪽 묵은 들', (-70, 170, 380, 480), 'field', B_, [3, 5], 18, 'hamlet', crop=('dead', 'stubble'))
    P.zone(s, 'g_river', '강둑 갈대밭', (290, 170, 500, 720), 'ford', B_, [5, 7], 12, 'reed', crop=('reed',), edge='forest', cover='moss')
    s.landmarks.append(dict(id='lone_tower', look='tower', at=[-150, 326], r=3.4, h=10, name='외톨이 등탑'))
    s.taken.append(Point(-150, 326).buffer(6)), s.solid.append(K.lump((-200, 540), 24, s.rng))
    for i, c, n in (('g_lamp_in', (30, 226), '야영지 남쪽'), ('g_lamp_field', (84, 394), '남쪽 묵은 들'), ('g_lamp_tower', (-130, 342), '외톨이 등탑'), ('g_lamp_salt', (-148, 480), '소금 마른 못'), ('g_lamp_fold', (158, 550), '양치기 돌담'), ('g_lamp_mill', (210, 282), '마른 물길'),
                    ('g_lamp_quarry', (70, 660), '돌 깎던 터'), ('g_lamp_river', (354, 540), '강둑'), ('g_lamp_far', (-180, 224), '서쪽 끝'), ('g_lamp_bank', (352, 362), '강둑 북쪽'), ('g_lamp_mid', (264, 446), '들 가운데'), ('g_lamp_s2', (-50, 594), '못 남쪽')):
        s.lamp(i, c, n)
    pack(s, 'g_named_salt', (-90, 520), 'named', '네임드'), pack(s, 'g_elite_quarry', (220, 670), 'elite_chest', '정예 무리', look='cart_pile', cache_name='석공의 연장 함'), pack(s, 'g_altar', (260, 370), 'rune_altar', '룬 제단'), pack(s, 'g_elite_tower', (-210, 400), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='등탑지기의 짐')
    s.find('g_rem_tower', 'remains', (-140, 332), '등탑지기의 사다리', '등탑지기의 사다리', '사다리를 안에서 걷어 올렸다. 탑 위에 기름통 둘. 하나는 비었고 하나는 뜯지 않았다.', look='ladder', yaw=30)
    s.find('g_stele_field', 'stele', (46, 236), '묵은 들 이정 비석', '묵은 들 이정 비석 탁본', '「남, 나루까지 반나절. 해가 있을 때 닿을 것.」 해라는 글자에 누가 동그라미를 쳤다.', yaw=45)
    s.farmstead((120, 330), 4, 'c'), s.farmstead((240, 510), 184, 'b')
    r = s.rng
    road = unary_union([LineString(p).buffer(w / 2 + 2.4) for p, w, _, _ in s.roads.values()])
    for x in range(60, 290, 38):                 # 양치기 돌담: 칸칸이 나뉜 담, 담마다 트인 목
        for y in (486, 520):
            for a, b in (((x, y), (x + 38, y + r.uniform(-4, 4))), ((x, y), (x + r.uniform(-4, 4), y + 34))):
                g = K.B.along([a, b], math.dist(a, b) * r.uniform(.3, .7), 0)
                for ln in K.lines(LineString([a, b]).difference(road).difference(unary_union(s.taken)).difference(Point(g).buffer(4))):
                    if ln.length > 3:
                        s.wall([(round(u, 1), round(v, 1)) for u, v in ln.coords], 1.1)


def east_gate(s, P):
    """동쪽 관문 터: 나라의 끝. 왕의 길이 큰 화톳불을 지나 두 기둥 사이로 나간다. 떨어진 해를 피해 온 사람들이 문 앞에 줄을 섰고,
    안에서는 기둥 사이를 판돌로 막았다. 줄은 끝내 줄지 않았다. 불을 다시 켜야(q_m05d) 판돌이 치워지고 동쪽 길이 열린다."""
    s.road('king', [(1880, -88), (1912, -86), (1960, -74), (2020, -48), (2074, -28), (2130, -20), (2190, -18), (2250, -16), (2300, -14), (2334, -12)], 8.0, 'road')
    s.road('watch', [(1990, -62), (2010, -110), (2060, -150), (2120, -146), (2142, -96), (2130, -44)], 4.5)
    s.road('queue', [(1974, -68), (1980, 0), (2010, 56), (2070, 96), (2136, 84), (2152, 34), (2140, -10)], 5.0)
    s.road('barrack', [(2070, 96), (2060, 140), (2130, 156), (2166, 120), (2136, 84)], 4.5)
    fire = (2092, -62)                                           # 큰 화톳불: 싸움 자리(반지름 24m) 북쪽 가장자리
    P.zone(s, 'h_fire', '큰 화톳불', [(2050, -90), (2150, -90), (2150, 20), (2050, 20)], 'fort', 'garrison', [26, 28], 0, 'beacon', look='stone', edge='ruin', cover='gravel')
    P.zone(s, 'h_gate', '동쪽 관문', [(2150, -200), (2330, -200), (2330, 200), (2176, 200), (2150, 20)], 'fort', 'garrison', [27, 28], 5, 'war', edge='ruin', cover='gravel', gap=26)
    P.zone(s, 'h_watch', '무너진 망루 언덕', (1900, -230, 2160, -100), 'wind', B_, [24, 26], 8, 'crow', edge='rocks', cover='gravel')
    P.zone(s, 'h_house', '관문지기 숙사', [(2030, 112), (2200, 100), (2200, 210), (2030, 210)], 'barrack', 'garrison', [25, 27], 5, 'fort', edge='ruin', cover='gravel')
    P.zone(s, 'h_queue', '줄이 멈춘 마당', (1900, -100, 2200, 210), 'cart', D_, [24, 26], 12, 'caravan', cover='gravel')
    s.landmarks.append(dict(id='east_beacon', look='brazier', at=list(fire), r=5.0, h=6.0, name='동쪽 관문의 큰 화톳불', flag='q_m05d'))
    s.taken += [Point(fire).buffer(9), Point(2096, -26).buffer(26)]
    s.markers.append(dict(id='east_beacon_spot', type='spot', at=[2092.0, -52.0], name='동쪽 관문의 큰 화톳불'))
    s.markers.append(dict(id='east_gate', type='spot', at=[2096.0, -26.0], name='동쪽 관문 터'))
    # 관문: 남북으로 선 담 한가운데 두 기둥. 판돌은 큰 화톳불을 켜기 전까지 길을 막는다
    for y, a in ((-31.5, 270), (-4.5, 90)):
        s.put('eg_pylon', (2196, y), a, 2.6, 13.0, force=True)
        s.taken.append(Point(2196, y).buffer(4.4))
    for a, b in (((2197, -36), (2202, -84)), ((2203, -96), (2200, -150)), ((2199, -160), (2206, -205)), ((2197, 0), (2200, 40)), ((2202, 52), (2198, 110)), ((2199, 122), (2204, 186))):
        s.wall([a, b], s.rng.uniform(2.6, 4.4), 1.6)
        s.taken.append(LineString([a, b]).buffer(2.4))
    s.put('eg_bar', (2197, -18), 90, None, 0, w=13.0)
    s.gates.append(dict(id='east_gate_bar', at=[2197.0, -18.0], r=6.5, open='q_m05d'))
    s.put('eg_ledger', (2176, -7), 20, 1.6, 1.2, force=True), s.put('eg_ledger', (2177, -30), 70, 1.6, 1.2, force=True)
    # 줄: 길 남쪽 가장자리를 따라 문까지 이어 선 수레. 문에 가까울수록 촘촘하다
    line = LineString(s.roads['king'][0])
    d = 70.0
    while d < 288:
        q, t = line.interpolate(d), line.interpolate(d + 1)
        ux, uy = t.x - q.x, t.y - q.y
        c = (q.x - uy * 7.2, q.y + ux * 7.2)
        if not Point(c).within(Point(2096, -26).buffer(27)) and s.put('eg_queue', c, -math.degrees(math.atan2(uy, ux)) + 90 + s.rng.uniform(-9, 9), 1.7, 2.2):
            s.taken.append(Point(c).buffer(3.4))
        d += max(9.0, 26 - d * .06) + s.rng.uniform(-2, 3)
    for c in ((1990, 26), (2004, 44), (2026, 40), (2040, 70), (2058, 58), (2092, 70), (2112, 66), (2100, 104)):      # 줄에서 밀려나 마당에 자리 잡은 사람들
        if s.put('eg_queue', c, s.rng.uniform(0, 360), 1.7, 2.2, force=True):
            s.puts([('fire_pit', 3.4, 1.0, 0, .8, .5, dict(w=1.3)), ('sacks', -2.4, 2.0, 30, .6, .8), ('ash_huddle' if s.rng.random() < .5 else 'ash_kneel', 4.8, 2.0, 200, .5, 1.0)], c)
            s.taken.append(Point(c).buffer(4))
    for c, a in (((2084, 128), 0), ((2112, 134), 8), ((2150, 140), -20)):
        s.put('st_house_long', c, a, 4.4, 3.4, force=True), s.taken.append(Point(c).buffer(6))
    s.landmarks.append(dict(id='east_watch', look='tower', at=[2070, -172], r=3.4, h=9, name='무너진 망루')), s.taken.append(Point(2070, -172).buffer(6))
    for i, c, n in (('h_lamp_in', (1946, -66), '동쪽 관문 앞길'), ('h_lamp_queue', (2016, 66), '줄이 멈춘 마당'), ('h_lamp_watch', (2050, -140), '무너진 망루 언덕'), ('h_lamp_fire', (2062, -8), '큰 화톳불 앞'), ('h_lamp_house', (2126, 150), '관문지기 숙사'),
                    ('h_lamp_out', (2232, -26), '관문 밖')):
        s.lamp(i, c, n)
    pack(s, 'h_elite_watch', (2110, -160), 'elite_chest', '정예 무리', look='cart_pile', cache_name='망루의 기름 함'), pack(s, 'h_elite_house', (2146, 166), 'elite_chest', '정예 무리', look='door_leaf', cache_name='문지기의 옷장'), pack(s, 'h_altar', (2010, 100), 'rune_altar', '룬 제단')
    s.find('h_stele_gate', 'stele', (2170, -20), '관문의 셈돌', '관문의 셈돌 탁본', '「나간 사람 일만 이천. 들어온 사람 일만 이천.」 다음 줄. 「들어온 사람 삼만.」 나간 사람의 칸은 비어 있다.', yaw=45, look='stele_ledger')
    s.find('h_rem_queue', 'remains', (2150, -8), '번호 말뚝을 쥔 사람', '번호 말뚝', '말뚝에 「이백열하나」. 손이 닿은 데만 닳아 반들거린다. 바로 앞 수레의 말뚝은 「이백열」이다.', look='traveler_pack', yaw=30)


SHEETS = [
    (Plan('ash_03', 61, (-76, -700, 700, -214), (36.0, -236.0), '야영지 북쪽. 묵은 밭이 끝나는 데서 숲이 시작되고, 여울 건너 언덕에 하늬재 선발대가 머문다.'), north),
    (Plan('ash_04', 67, (744, -764, 1230, -190), (996.0, -216.0), '남문 안의 성읍. 거리는 재에 묻히고, 광장 북쪽에 무너진 성이 서 있다.'), city),
    (Plan('ash_05', 71, (1214, -764, 1912, -205), (1246.0, -384.0), '성읍의 동쪽 끝. 꺼진 거대 화로와 장인 거리, 성벽 밖 무덤밭에 묘소로 내려가는 문이 있다.'), brazier),
    (Plan('ash_06', 73, (1474, -219, 1912, 374), (1500.0, -96.0), '순례길의 끝. 벼랑 밑에 수도원이 있고, 남쪽으로 발굴지와 달아난 이들의 굴이 이어진다.'), east),
    (Plan('ash_07', 79, (1110, 362, 1912, 870), (1444.0, 396.0), '들판의 남동쪽 끝. 광석장과 약탈단 목책을 지나면 닫힌 외성 보루가 나온다.'), south),
    (Plan('ash_08', 83, (474, 358, 1124, 870), (520.0, 610.0), '강이 고여 마을 하나를 삼킨 땅. 둑길만 물 위로 남았다.'), sunken),
    (Plan('ash_09', 89, (-248, 178, 488, 706), (38.0, 206.0), '야영지 남쪽의 묵은 들. 서쪽 끝에 등탑 하나가 홀로 섰다.'), southwest),
    (Plan('ash_10', 97, (-606, -150, -76, 96), (-575.0, -106.0), '왕의 길 서쪽 끝. 바닥난 룬 구덩이 밑에서 버려진 역참과 꺼진 등을 지나 잿불 야영지 서쪽 문에 닿는다.'), ash_far_west.lay),
    (Plan('ash_11', 101, (1912, -214, 2300, 196), (1936.0, -80.0), '들판의 동쪽 끝. 꺼진 큰 화톳불 너머 고대 관문이 판돌에 막혀 있고, 그 앞에 줄 선 수레가 남아 있다.'), east_gate),
]
SIG.update(ash_far_west.SIG)
LEVELS = {}
CELL = 2.0          # 자동으로 재는 격자(m)


def walk_grid(s, clip):
    """걷는 칸(참)과 왼쪽 위 자리: 2m 격자로 어림한 걷는 땅."""
    x0, y0, x1, y1 = clip.bounds
    xs, ys = np.arange(x0, x1, CELL), np.arange(y0, y1, CELL)
    gx, gy = np.meshgrid(xs, ys)
    ways = unary_union([LineString(p).buffer(w / 2) for p, w, _, _ in s.roads.values()])
    river = unary_union([LineString(q['pts']).buffer(q['w'] / 2 + .5) for q in s.rivers])
    cross = unary_union([LineString(p).buffer(w / 2) for k, (p, w, _, _) in s.roads.items() if k.startswith('x_')])
    land = unary_union([clip.difference(unary_union(s.solid)), ways.intersection(clip).difference(river), cross])
    walls = unary_union([LineString(b['pts']).buffer(b['w'] / 2 + .5) for b in s.blocks if b.get('shape') == 'path'] + [Point(p['at']).buffer(13 if p['m'] == 'fallen_bastion' else p['r'] + .4) for p in s.props if p.get('r', 0) > 1.0])
    land = land.difference(walls)
    shapely.prepare(land)
    return shapely.contains_xy(land, gx, gy), (x0, y0)


def steps(ok, seeds):
    """seeds에서 걸어간 거리(m, 대각선 포함). 못 가는 곳은 inf."""
    d = np.full(ok.shape, np.inf)
    q = []
    for j, i in seeds:
        d[j, i] = 0.0
        q.append((0.0, j, i))
    heapq.heapify(q)
    h, w = ok.shape
    while q:
        a, j, i = heapq.heappop(q)
        if a > d[j, i]:
            continue
        for dj, di, c in ((0, 1, CELL), (1, 0, CELL), (0, -1, CELL), (-1, 0, CELL), (1, 1, CELL * 1.414), (1, -1, CELL * 1.414), (-1, 1, CELL * 1.414), (-1, -1, CELL * 1.414)):
            y, x = j + dj, i + di
            if 0 <= y < h and 0 <= x < w and ok[y, x] and a + c < d[y, x] - 1e-6:
                d[y, x] = a + c
                heapq.heappush(q, (a + c, y, x))
    return d


def clearance(ok):
    """칸마다 막힌 곳까지 거리(m) 어림: 십자와 네모로 번갈아 깎은 횟수(팔각형 거리)."""
    out, a, n = np.zeros(ok.shape), np.pad(ok, 1), 0
    while a.any():
        n += 1
        b = a.copy()
        b[1:] &= a[:-1]; b[:-1] &= a[1:]; b[:, 1:] &= a[:, :-1]; b[:, :-1] &= a[:, 1:]
        if n % 2 == 0:
            b[1:, 1:] &= a[:-1, :-1]; b[:-1, :-1] &= a[1:, 1:]; b[1:, :-1] &= a[:-1, 1:]; b[:-1, 1:] &= a[1:, :-1]
        out += a[1:-1, 1:-1] * CELL
        a = b
    return out


def fill_open(s, clip, most=15.0):
    """열린 곳이 한 화면을 넘지 않게: 가장 휑한 데부터 둔덕을 하나씩."""
    ok, (x0, y0) = walk_grid(s, clip)
    ways = unary_union([LineString(p).buffer(w / 2 + 2.5) for p, w, _, _ in s.roads.values()] + [t.buffer(2) for t in s.taken])
    away = np.zeros(ok.shape)
    for _ in range(80):
        gap = clearance(ok)
        gap[away > 0] = 0
        j, i = np.unravel_index(gap.argmax(), gap.shape)
        if gap[j, i] < most:
            return
        c = (x0 + i * CELL, y0 + j * CELL)
        m = K.lump(c, s.rng.uniform(4, 6.5), s.rng)
        if m.intersects(ways):
            m = K.lump(c, 2.2, s.rng)            # 길 사이 좁은 데는 작은 것으로
        if m.intersects(ways):
            away[max(0, j - 2):j + 3, max(0, i - 2):i + 3] = 1
            continue
        s.solid.append(m)
        r = int(6 / CELL)
        ok[max(0, j - r):j + r + 1, max(0, i - r):i + r + 1] = False


def fill_lamps(s, clip, far=100.0):
    """귀환 등불 사이: 어디서나 걸어서 far 안에 하나. 가장 먼 데부터, 되도록 길가에."""
    ok, (x0, y0) = walk_grid(s, clip)
    at = lambda c: (int(round((c[1] - y0) / CELL)), int(round((c[0] - x0) / CELL)))
    near_ok = lambda c: min(((abs(j - at(c)[0]) + abs(i - at(c)[1]), j, i) for j in range(max(0, at(c)[0] - 4), min(ok.shape[0], at(c)[0] + 5)) for i in range(max(0, at(c)[1] - 4), min(ok.shape[1], at(c)[1] + 5)) if ok[j, i]), default=None)
    seeds = [near_ok(m['at']) for m in s.markers if m['type'] in ('lamp', 'settle', 'exit')]
    seeds = [q[1:] for q in seeds if q]
    reach = np.isfinite(steps(ok, seeds))
    big = [box(m['at'][0] - m['size'][0] / 2, m['at'][1] - m['size'][1] / 2, m['at'][0] + m['size'][0] / 2, m['at'][1] + m['size'][1] / 2).buffer(6) if m.get('size') else Point(m['at']).buffer(m.get('r', 3) + 5) for m in s.landmarks]      # 성벽·탑 발치에는 세우지 않는다
    n = 0
    while n < 24:
        d = np.where(reach, steps(ok, seeds), 0)
        j, i = np.unravel_index(d.argmax(), d.shape)
        if d[j, i] < far:
            break
        # 그 자리에서 60m 안쪽으로 물러난 데 가운데 빈 자리
        back = np.where(ok, steps(ok, [(j, i)]), np.inf)
        best = None
        for b, a in np.argwhere((back < 62) & (d > 58)):
            c = (x0 + a * CELL, y0 + b * CELL)
            if s.rng.random() < .25 and s.free(c, 1.6) and not any(q.contains(Point(c)) for q in big):
                road = min(LineString(p).distance(Point(c)) for p, _, _, _ in s.roads.values())
                score = abs(back[b, a] - 45) + road
                if best is None or score < best[0]:
                    best = (score, c)
        if best is None:
            reach[max(0, j - 3):j + 4, max(0, i - 3):i + 4] = False
            continue
        c = (round(best[1][0], 1), round(best[1][1], 1))
        z = next((z['name'] for z in s.zones if z['poly'].contains(Point(c))), s.zones[-1]['name'])
        n += 1
        s.lamp(f'{s.id}_lamp_{n}', c, z)
        s.taken.append(Point(c).buffer(9))
        seeds.append(near_ok(c)[1:])


def sheet(b, P, lay):
    K.B = W.K.B = settle_maps.B = b
    s = K.Sheet(P.id, '잿빛 들판', P.seed)
    s.gates = []
    P.camp = ([], None)
    rng = s.rng
    s.taken += [Point(at).buffer(17) for a, b_, at, *_ in LINKS if P.id in (a, b_)]      # 넘어가는 자리는 양쪽 장 모두 비운다(선 자리가 저쪽에서 담 속이 되지 않게)
    lay(s, P)
    X0, Y0, X1, Y1 = P.bounds
    s.zones[-1]['poly'] = box(X0 - 40, Y0 - 40, X1 + 40, Y1 + 40)      # 마지막 구역이 남은 땅을 모두 맡는다(먼저 적은 구역이 이긴다)
    ways = unary_union([LineString(p).buffer(w / 2 + 3) for p, w, _, _ in s.roads.values()])
    rim = [K.lump((x, y), rng.uniform(11, 19), rng) for x, y in
           [(i, e) for e in (Y0, Y1) for i in range(X0, X1 + 20, 24)] + [(e, i) for e in (X0, X1) for i in range(Y0, Y1 + 20, 24)]]
    clip = box(X0, Y0, X1, Y1).difference(unary_union(rim).difference(ways))
    clip = link(s, clip)
    s.taken += [Point(m['at']).buffer(9) for m in s.markers if m['type'] in ('reward', 'lamp', 'exit', 'settle')]
    r = rng
    cells = [k for k in P.crop if P.crop[k]]
    for z in s.zones:                       # 큰 밭 배미: 곡식이 이름인 구역에
        if z['id'] not in cells:
            continue
        x0, y0, x1, y1 = z['poly'].bounds
        for y in range(int(max(y0, Y0)) + 26, int(min(y1, Y1)) - 14, 46):
            for x in range(int(max(x0, X0)) + 28, int(min(x1, X1)) - 16, 52):
                q = box(x - 21, y - 17, x + 21, y + 17)
                if z['poly'].contains(q) and clip.contains(q) and not q.intersects(ways) and not any(t.intersects(q) for t in s.taken) and not any(t.intersects(q) for t in s.solid) and r.random() < .72:
                    k = r.choice(P.crop[z['id']])
                    if k == 'reed':
                        s.patch((x, y), r.uniform(-20, 20), 38, 28, 'reed', soil=False)
                    else:
                        s.fields((x, y), r.uniform(-6, 6), 1, 1, 33, 26, lambda i, j, rr, k=k: 'burn' if k == 'char' else k)
    zone_own.place(s, clip)
    busy = unary_union([ways.buffer(3)] + [t.buffer(4) for t in s.taken] + s.solid + [p for p, _, _ in s.plots])
    for y in range(Y0 + 16, Y1, 30):
        for x in range(X0 + 16, X1, 34):
            m = K.lump((x + r.uniform(-9, 9), y + r.uniform(-8, 8)), r.uniform(4, 9), r)
            if r.random() < .85 and not m.intersects(busy):
                s.solid.append(m)
    if GUESTS.get(P.id):
        guests(s, clip, **GUESTS[P.id])
    for i, (lamp, flag, text, *lure) in HOLDS.get(P.id, {}).items():
        next(z for z in s.zones if z['id'] == i)['kw']['hold'] = dict(lamp=lamp, flag=flag, text=text, **({'lure': lure[0]} if lure else {}))
        next(m for m in s.markers if m['id'] == lamp)['hold'] = i
    fill_open(s, clip)
    fill_lamps(s, clip)
    for k in s.roads:
        if not k.startswith('x_'):
            s.row('cairn', s.roads[k][0], 56, s.roads[k][1] / 2 + 1.4, 0, .6, 1.5, start=24), s.row('curb_stones', s.roads[k][0], 19, -(s.roads[k][1] / 2 + .3), 0, start=16, miss=.45)

    if P.id != 'ash_10':
        scenes.roadside(s, P.sig)

    table = {}
    for z in s.zones:
        i = z['id']
        ms = {it[0] for g in groups(P, i) for it in g if it[0] not in ('stump', 'crate', 'rubble_a', 'barrel', 'fallen_log')}
        table[i] = (tuple(ms), tuple(P.crop[i] or ()))

    dress = scenes.Dresser(s)

    def add(i, c):
        cr = P.crop[i]
        if cr:
            for w, h in ((14, 10), (11, 8), (8, 6), (5.4, 4.4)):
                k = r.choice(cr)
                if s.patch(c, r.uniform(-9, 9), w, h, k, fence=r.choice((0, 0, 2)) if k in ('stubble', 'dead') else 0, soil=k != 'reed'):
                    return Polygon(s.crops[-1]['pts'])
        if not groups(P, i):
            return None
        small = [g for g in groups(P, i) if g[0][0] != 'fallen_bastion' and not any(it[0] == 'fire_pit' for it in g)]
        if P.id == 'ash_10':                     # 처음 걷는 길은 장면 자리가 하나하나 정해져 있다(ash_far_west)
            if not s.free(c, 1.8):
                return None
            s.puts(r.choice(groups(P, i)), c, r.uniform(0, 360))
        elif not dress.put(P.sig[i], c, small):
            return None
        return Point(c)
    print(P.id, '이름이 보이는 자리(%):', W.signs(s, clip, table, add, marks=()))
    kinds = {i: 'war' if P.sig[i] in ('fort', 'barrack', 'keep', 'town', 'brazier', 'craft', 'stones', 'grave') else 'wood' if P.sig[i] in ('pine', 'hut', 'ford', 'sunk') else 'farm' for i in P.sig}
    W.fill(s, clip, (X0 - 38, Y0 - 38, X1 + 38, Y1 + 38), lambda z, road, rr: 'road' if road() and rr.random() < .5 else kinds.get(z, 'farm'))
    if P.id == 'ash_03':
        s.put('hay_rot', (272, -229), 40, 1.1, 1.8, force=True, w=2.7)   # 묵은 밭 끝 한 자리가 휑했다(볼거리까지 16.1m)
    m = s.build(P.spawn, P.about, clip, *P.camp)
    water.flood(s, m, clip)
    if s.gates:
        m['gates'] = s.gates
    if GUESTS.get(P.id):
        m['groups'] = s.groups
    LEVELS[P.id] = dict(P.level, **({P.camp[1]['id']: [5, 5]} if P.camp[1] else {}))
    return m


def groups(P, i):
    k = P.sig[i]
    return STONES if k == 'stones' else [] if k == 'field' else SIG[k]


def write_levels(path):
    """구역 레벨을 data/world.json에 적는다(장마다 한 줄)."""
    import json
    L = open(path, encoding='utf-8').read().split('\n')
    L = [l for l in L if not any(l.startswith(f'    "{i}":') for i in LEVELS)]
    k = next(i for i, l in enumerate(L) if l.startswith('    "ash_02":'))
    L[k + 1:k + 1] = [f'    "{i}": {json.dumps(v)},' for i, v in LEVELS.items()]
    json.loads('\n'.join(L))
    open(path, 'w', encoding='utf-8').write('\n'.join(L))


def _one(k):
    import build_maps as b
    if k < 0:
        import ash_mid
        import ash_west
        m = (ash_west if k == -2 else ash_mid).build(b)
        return m, m['id'], None
    P, lay = SHEETS[k]
    m = sheet(b, P, lay)
    if P.id == 'ash_10':
        ash_far_west.clear_view(m)
        ash_far_west.road_foes(m)
        water.trod(m, ash_far_west.MARCH, 8.4)
    if P.id == 'ash_07':
        scenes.stuck_convoy(scenes.Late(m), (1640, 516))
    if P.id == 'ash_06':
        water.trod(m, [(1637.0, 59.0), (1655.0, 67.6)], 7.5)   # 초소 마당: 끌려온 사람과 수레가 길에서 셈판 앞으로 드나든 자국
    return m, P.id, LEVELS[P.id]


def build(b):
    """열 장을 한꺼번에(장마다 따로 도는 일이라 결과는 차례대로 지은 것과 같다)."""
    import multiprocessing
    with multiprocessing.Pool(min(4, len(SHEETS))) as pool:
        out = pool.map(_one, range(-2, len(SHEETS)), chunksize=1)
    LEVELS.update({i: lv for _, i, lv in out if lv})
    return [m for m, _, _ in out]
