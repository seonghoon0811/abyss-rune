"""뿌리 아래 샘굴(spring_01) — 빛 결정 숲 북쪽, 겹친 뿌리 밑으로 들어가는 물의 굴.

땅의 까닭: 땅 밑 도관이 새면서 뿌리가 그 빛을 빨아올린다. 물도 같이 딸려 올라가, 이 굴에서는 물이 낮은 데서 높은 데로 흐른다.
물길 셋이 가장 깊은 샘(어미의 샘)에서 갈라져 나와 들머리 쪽으로 오르며 서로 엇갈린다. 물을 거슬러 가는 것이 곧 내려가는 길이다.
다른 굴과 다른 점: 물이 깎아 모난 것이 없다(각진 돌·돌담·횃불·먼지 금지). 방은 둥글고 길은 휘며, 천장에서 뿌리 장막이 내려와 방을 가른다.
빛의 임자: 결정과 빛 버섯, 물 밑으로 새는 빛뿐."""
import math

from shapely.geometry import LineString, Point, box
from shapely.ops import unary_union

import ash_kit as K
import ash_rest as R
import forest_maps as F
import trail_land as T
import water

ID = 'spring_01'
#   id: (이름, 가운데, 반지름, 무리, 간격, 적, 레벨)
ROOMS = {
    'v_mouth': ('물이 오르는 들머리', (0, 0), 19, 0, 30, 'glade', [21, 21]),
    'v_fork': ('물길 갈림', (4, -78), 25, 4, 20, 'glade', [21, 22]),
    'v_veil': ('뿌리 장막', (-96, -112), 30, 7, 19, 'glade', [21, 22]),
    'v_moss': ('새끼들의 이끼밭', (104, -104), 28, 6, 18, 'glade', [22, 23]),
    'v_cross': ('물길이 엇갈리는 방', (6, -172), 33, 8, 19, 'glade', [22, 23]),
    'v_blind': ('고인 물', (-126, -214), 26, 6, 19, 'glade', [22, 23]),
    'v_bone': ('마른 목', (126, -206), 24, 6, 18, 'glade', [22, 23]),
    'v_den': ('어미의 샘', (4, -292), 38, 0, 30, 'glade', [23, 24]),
    'v_carve': ('뿌리 밑 새김', (-66, -352), 17, 0, 30, 'glade', [24, 24]),
}
C = {k: v[1] for k, v in ROOMS.items()}
WAYS = [
    ([C['v_mouth'], (-12, -34), (8, -52), C['v_fork']], 11.0),
    ([C['v_fork'], (-36, -84), (-58, -104), C['v_veil']], 9.0),
    ([C['v_fork'], (42, -74), (66, -92), C['v_moss']], 9.0),
    ([C['v_fork'], (18, -112), (-8, -134), C['v_cross']], 10.0),
    ([C['v_veil'], (-122, -148), (-108, -182), C['v_blind']], 9.0),
    ([C['v_veil'], (-60, -142), (-34, -150), C['v_cross']], 8.0),
    ([C['v_moss'], (134, -136), (118, -170), C['v_bone']], 9.0),
    ([C['v_moss'], (68, -130), (48, -156), C['v_cross']], 8.0),
    ([C['v_blind'], (-84, -236), (-60, -262), (-32, -276), C['v_den']], 9.0),
    ([C['v_bone'], (92, -238), (70, -270), (38, -280), C['v_den']], 9.0),
    ([C['v_cross'], (20, -212), (-6, -240), C['v_den']], 11.0),
    ([C['v_den'], (-30, -322), (-48, -334), C['v_carve']], 7.0),
]
# 물길 셋(폭 m): 어미의 샘에서 나와 들머리로 오른다. 엇갈리는 방에서 셋이 겹친다
STREAMS = [
    ([(4, -300), (-6, -240), (20, -212), (2, -172), (-8, -134), (18, -112), (8, -78), (8, -52), (-12, -34), (-2, -8)], 5.0),
    ([(-6, -296), (-60, -262), (-126, -218), (-108, -182), (-122, -148), (-96, -112), (-60, -142), (-6, -170), (48, -156), (68, -130), (104, -104)], 4.6),
    ([(16, -296), (70, -270), (126, -206), (118, -170), (134, -136), (108, -108), (66, -92), (42, -74), (8, -76)], 4.6),
]
ROOT = lambda x, y, a, w=None: ('wd_rootarch', x, y, a, None, 0, *([dict(w=w)] if w else []))
VEIL = lambda x, y, a, w=4.0: ('hang_roots', x, y, a, None, 0, dict(w=w))
SHROOM = lambda x, y, a=0: ('glow_shrooms', x, y, a, None, 0)
CRY = lambda x, y, w=2.4: ('wd_crystal', x, y, 0, .8, 1.9, dict(w=w))
BED, FERN = F.BED, F.FERN


def place(s):
    # 들머리: 내려온 뿌리 비탈
    R.exit_(s, 'back', 'wood_06', (6, 9), '뿌리 굴 위로 — 빛 결정 숲', 'slope', arrive=[C['v_mouth'][0], 0], r=2.2)
    s.lamp('v_lamp_mouth', (-9, -2), '물이 오르는 들머리')
    s.puts([ROOT(0, -15, 40, 9), VEIL(-13, -9, 60), VEIL(11, -11, 20), SHROOM(-8, -13), SHROOM(7, -14), BED(-14, 2), BED(12, 0, 70), FERN(-11, 6), CRY(-15, -4, 1.6)], C['v_mouth'])
    s.puts([ROOT(-12, -17, 60, 9), ROOT(13, -17, 20, 9), CRY(0, -21), SHROOM(-20, -8), SHROOM(20, -8), BED(-19, 2), BED(5, -20, 40), FERN(17, -13), ('wd_rootwall', 20, 6, 80, 1.2, 1.5)], C['v_fork'])
    # 뿌리 장막: 천장에서 내려온 뿌리가 방을 세 칸으로 가른다(사이로 지나다닌다)
    v = C['v_veil']
    s.puts([VEIL(x, y, 45, 4.6) for x, y in ((-22, -6), (-17, -11), (-12, -16), (-3, 1), (2, -4), (-8, 6), (7, -9), (12, 14), (17, 9), (22, 4))], v)
    for x, y in ((-3, 1), (2, -4), (-8, 6), (7, -9)):
        s.blocks.append(dict(shape='circle', c=[v[0] + x, v[1] + y], r=.9, look='prop', h=3.0))
    s.puts([CRY(-24, -14, 2.8), CRY(12, -24, 1.8), SHROOM(-14, -22), SHROOM(20, -16), SHROOM(4, -26), BED(-25, 4), BED(24, -10, 40), FERN(-20, 12)], v)
    # 새끼들의 이끼밭: 이끼 둥지 다섯, 물어 온 것들
    n = C['v_moss']
    for k, (x, y) in enumerate(((-14, -14), (-3, -19), (10, -16), (19, -6), (-20, -3))):
        s.puts([('wd_mossbed', 0, 0, k * 70, None, 0, dict(w=4.4)), ('wd_mossbed', 1.2, .8, k * 40, None, 0, dict(w=3.0)), ('ht_den', -.4, -1.6, k * 60, None, 0), ('wd_fern_b', 2.4, -1.0, k * 90, None, 0)], (n[0] + x, n[1] + y))
    s.puts([CRY(-21, -15, 2.0), CRY(23, -12, 2.6), SHROOM(3, -25), ('traveler_pack', -9, -17, 30, .5, .6), ROOT(-4, -24, 40, 10)], n)
    mark = T.mark
    mark(s, 'cub_moss', (n[0], n[1] - 4), '새끼 짐승의 이끼밭')
    # 엇갈리는 방: 가운데 고인 샘을 물길 셋이 스쳐 간다
    x = C['v_cross']
    s.puts([('cave_pool', 0, 0, 20, 6.4, .3, dict(w=14.0)), CRY(-9, -8, 3.0), CRY(10, -5, 1.8), ROOT(-20, -20, 65, 11), ROOT(20, -21, 20, 11), VEIL(-27, -9, 70, 5), VEIL(27, -10, 10, 5), VEIL(0, -29, 45, 5),
            SHROOM(-24, 8), SHROOM(24, 6), BED(-18, 14), BED(17, 13, 60), ('wd_fallen', -4, -24, 10, 1.2, 1.4)], x)
    s.find('v_rem_cross', 'remains', (x[0] + 15, x[1] + 8), '젖은 약초 자루', '젖은 약초 자루', '약초는 썩지 않았다. 자루 안에서 뿌리를 내려 천을 뚫고 나왔다.', look='traveler_pack', yaw=30)
    b = C['v_blind']
    s.puts([('cave_pool', -7, -6, 80, 6.4, .3, dict(w=14.0)), CRY(-19, -12, 2.8), CRY(6, -20, 2.0), VEIL(-14, -19, 50, 5), VEIL(18, -14, 20, 5), SHROOM(20, -4), BED(12, 10), BED(-3, 16, 50), FERN(17, 4)], b)
    d = C['v_bone']
    s.puts([ROOT(-9, -17, 60, 9), ('wd_rootwall', 13, -13, 20, 1.2, 1.5), ('nm_c_houndskull', -4, -14, 30, .8, .6), ('nm_c_houndskull', 5, -17, 110, .8, .6), ('ash_lying_a', 0, -12, 40, None, 0), SHROOM(16, 2), CRY(-17, -4, 2.0), BED(-15, 8)], d)
    s.lamp('v_lamp_deep', (x[0] - 14, x[1] + 20), '물길이 엇갈리는 방')
    R.pack(s, 'v_elite_veil', (v[0] - 18, v[1] + 12), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='뿌리가 붙든 짐')
    R.pack(s, 'v_elite_bone', (d[0] + 8, d[1] + 8), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='물려 온 짐')
    R.pack(s, 'v_altar', (b[0] + 6, b[1] + 6), 'rune_altar', '룬 제단')
    # 어미의 샘: 반지름 26m는 비워 둔다. 벽 쪽으로만 뿌리와 결정
    m = C['v_den']
    for k, (a, w) in enumerate(((200, 12), (235, 13), (270, 14), (305, 13), (340, 12))):
        t = math.radians(a)
        s.puts([ROOT(math.cos(t) * 32, math.sin(t) * 32, 270 - a, w), CRY(math.cos(t + .16) * 31, math.sin(t + .16) * 31, 2.2 + (k % 3) * .5), SHROOM(math.cos(t - .14) * 31, math.sin(t - .14) * 31)], m)
    s.puts([BED(-29, 8), BED(29, 6, 60), BED(-24, 20, 100), FERN(-31, 2), FERN(31, 0), ('nm_c_houndskull', -22, -20, 0, None, 0), ('nm_c_houndskull', 24, -17, 70, None, 0)], m)
    s.taken.append(Point(m).buffer(28))
    mark(s, 'mother_spring', m, '어미의 샘', r=26.0)
    # 새김: 뿌리가 감은 옛 판. 이 굴에서 하나뿐인 사람의 물건
    t = C['v_carve']
    s.puts([('wd_tablet', 0, -8, 45, 1.8, 3.4), CRY(-9, -7, 2.4), CRY(9, -6, 1.8), VEIL(-12, -1, 70), VEIL(12, -3, 10), SHROOM(-5, -11), SHROOM(6, -11), BED(-8, 4), BED(9, 5, 50)], t)
    s.find('spring_carving', 'stele', (t[0], t[1] - 4.6), '뿌리 밑 새김', '뿌리 밑 새김 탁본', '「빛은 땅 밑으로 다니고, 우리는 그 위에 집을 지었다. 새면 막아라. 막지 못하면 떠나라.」 아래에 이름이 열둘, 마지막 이름은 새기다 말았다.', yaw=45, look='stele_ledger')


def build(b):
    K.B = b
    s = T.Trail(F.LAND, ID)
    s.name = '뿌리 아래 샘굴'
    for k, (name, c, r, packs, gap, fac, lv) in ROOMS.items():
        s.zone(k, name, list(Point(c).buffer(r + 16).exterior.coords)[:-1], 'cavegrass', 'cave', '', packs=packs, gap=gap, faction=fac)
        s.glade(c, r)
    everything = box(-190, -400, 190, 60)
    s.zones.append(dict(id='v_way', name='물길', poly=everything, look='cavegrass', edge='cave', cover='', kw=dict(packs=8, gap=24, faction='glade')))
    for pts, w in WAYS:
        s.way(K.smooth(pts), w)
    place(s)
    walk = unary_union(s.open).buffer(2).buffer(-2)
    T.litter(s, walk, ('glow_shrooms', ('wd_mossbed', 2.4), 'wd_fern_b', ('wd_crystal', .9), ('wd_leak', 2.6), 'wd_paving', ('wd_mossbed', 1.6)))
    s.solid.append(everything.buffer(60).difference(walk))
    m = s.build((-4.0, 2.0), '거목 뿌리 밑으로 이어진 물의 굴. 물이 깊은 샘에서 들머리 쪽으로 거꾸로 오른다.', everything)
    m.update(theme='under', depth='지하', _note='tools/maps/spring_maps.py로 만든 파일')
    s.streams = [LineString(K.smooth(p)).buffer(w / 2) for p, w in STREAMS]
    water.flood(s, m, everything)
    R.LEVELS[ID] = dict({k: v[6] for k, v in ROOMS.items()}, v_way=[21, 23])
    for p in m['markers']:
        if not walk.contains(Point(p['at'])):
            raise RuntimeError(f'{ID}: 벽 속 표식 {p["id"]}')
    print(ID, '걷는 땅 %d㎡ · 물건 %d' % (walk.area, len(m['props'])))
    return m
