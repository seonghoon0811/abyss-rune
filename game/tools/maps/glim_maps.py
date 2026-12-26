"""대공동 1 · 묻힌 외곽 도시 여섯 장(잔광 도시와 그 둘레). 대성당 밑의 고대 승강로(cathedral_04)로 내려온다. 장끼리는 걸어서 이어지고 좌표도 하나다.

  glim_01 승강로 바닥 · 꺼진 골목      glim_02 잔광 도시(거점)      glim_03 짐 길 · 외곽 요새 문앞
  glim_04 교단 성소 길목      glim_05 버섯밭 두렁      glim_06 수로 물목 · 내려앉은 외곽 거리

땅의 까닭: 땅이 내려앉아 생긴 도시가 아니다. 고대인이 빈 땅속 천장에 집을 매달아 지었다. 바닥은 처음부터 쓰레기와 물이 떨어지는 데였고,
집을 매단 것이 하나둘 떨어지면서 그 토막이 바닥에 쌓여 거리가 되었다. 그래서 집은 위에서 내려와 밑동이 뾰족하고, 사람은 줄사다리로 오르내린다.
다른 땅과 다른 점: 집이 거꾸로다. 켜진 창이 곧 사람이 사는 데라, 도시 가까이는 창이 켜져 있고 멀어지면 하나도 없다. 물은 모두 동쪽 수로로 흐른다.
적: 골목의 가라앉은 이들(sunken) · 짐 길을 터는 약탈단(raiders) · 명부를 기다리는 요새 수비대(garrison) · 교단이 재워 둔 재 떼(abbey) · 버섯을 먹으러 온 짐승(beasts)."""
import math

from shapely.geometry import LineString, Point

import ash_rest as R
import trail_land as T
from trail_land import mark

IDS = tuple(f'glim_{k:02d}' for k in range(1, 7))
W = lambda w: dict(w=w)
ZONES = {
    'g_lift': ('승강로 바닥', (170, 200), 25, '', 'glim', 3, 34, 'sunken', [34, 35], (7.0, 9.0), .20),
    'g_dark': ('꺼진 골목', (430, 440), 20, '', 'glim', 20, 26, 'sunken', [34, 36], (5.0, 7.0), .12),
    'g_town': ('잔광 도시', (960, 300), 44, '', 'glim', 0, 40, 'sunken', [35, 35], (7.0, 9.5), .24),
    'g_road': ('짐 길', (1560, 200), 24, '', 'glim', 22, 27, 'raiders', [36, 38], (8.0, 11.0), .22),
    'g_fort': ('외곽 요새 문앞', (1740, 460), 32, '', 'glim', 18, 26, 'garrison', [36, 38], (8.0, 10.5), .28),
    'g_shrine': ('교단 성소 길목', (250, 900), 27, '', 'glim', 28, 26, 'abbey', [38, 41], (6.0, 8.0), .20),
    'g_mush': ('버섯밭 두렁', (900, 900), 32, '', 'cavegrass', 20, 28, 'beasts', [35, 37], (7.0, 9.5), .30),
    'g_aque': ('수로 물목', (1470, 1020), 28, '', 'glim', 22, 26, 'sunken', [37, 39], (7.0, 9.5), .22),
    'g_fallen': ('내려앉은 외곽 거리', (1700, 780), 26, '', 'glim', 24, 26, 'dead', [38, 40], (6.5, 9.0), .24),
}
C = {k: v[1] for k, v in ZONES.items()}
WAYS = {
    'lift_town': ([C['g_lift'], (300, 180), (460, 230), (640, 270), (800, 280), C['g_town']], 11.0),
    'lift_dark': ([C['g_lift'], (210, 320), (320, 400), C['g_dark']], 7.0),
    'dark_town': ([C['g_dark'], (560, 430), (640, 410), (800, 380), C['g_town']], 7.0),
    'dark_shrine': ([C['g_dark'], (400, 540), (330, 620), (290, 760), C['g_shrine']], 7.0),
    'town_road': ([C['g_town'], (1100, 260), (1280, 230), (1420, 190), C['g_road']], 13.0),
    'road_fort': ([C['g_road'], (1680, 240), (1730, 330), C['g_fort']], 13.0),
    'town_mush': ([C['g_town'], (970, 440), (940, 620), (910, 760), C['g_mush']], 9.0),
    'mush_shrine': ([C['g_mush'], (760, 930), (640, 920), (440, 930), C['g_shrine']], 7.5),
    'mush_aque': ([C['g_mush'], (1060, 960), (1280, 1000), C['g_aque']], 9.0),
    'aque_fallen': ([C['g_aque'], (1580, 980), (1660, 880), C['g_fallen']], 9.0),
    'fallen_fort': ([C['g_fallen'], (1720, 690), (1730, 620), C['g_fort']], 9.0),
    'aque_road': ([C['g_aque'], (1450, 860), (1460, 700), (1480, 620), (1500, 420), C['g_road']], 8.0),
}
BOUNDS = {'glim_01': (0, 0, 640, 620), 'glim_02': (640, 0, 1280, 620), 'glim_03': (1280, 0, 1920, 620), 'glim_04': (0, 620, 640, 1240), 'glim_05': (640, 620, 1280, 1240), 'glim_06': (1280, 620, 1920, 1240)}
SPAWN = {'glim_01': (170.0, 206.0), 'glim_02': (664.0, 272.0), 'glim_03': (1304.0, 226.0), 'glim_04': (324.0, 635.0), 'glim_05': (936.0, 644.0), 'glim_06': (1304.0, 1002.0)}
ABOUT = {
    'glim_01': '대성당에서 내려온 승강로가 멎는 바닥. 천장에 거꾸로 매달린 집들이 길을 따라 내려와 있고, 이 골목의 창은 모두 꺼졌다.',
    'glim_02': '땅속 천장에 매달린 도시. 가운데 내려온 큰 등불 하나로 천 명이 산다. 집마다 줄사다리가 내려와 있다.',
    'glim_03': '아래 공장에서 만든 사슬 고리를 실어 나르던 큰길과, 명부에 없는 사람은 들이지 않는 외곽 요새의 문.',
    'glim_04': '꺼진 빛 교단이 등을 하나씩 꺼 가며 낸 길. 벗어 둔 신이 줄지어 있고, 신은 모두 안쪽을 향한다.',
    'glim_05': '도시가 먹고사는 버섯밭. 떨어진 집 벽을 세워 두렁을 막았다.',
    'glim_06': '빛 도관 다섯이 위로 오르는 물목과, 매달린 채 떨어져 옆으로 누운 외곽 거리.'}

# ------------------------------------------------------------------ 물건
LOW = lambda x, y, a=0, w=3.4: ('gl_low', x, y, a, 1.2, 1.2, W(w))
CRATE = lambda x, y, a=0: ('crate', x, y, a, .5, .9, W(.9))
LAMP = lambda x, y, a=0: ('gl_streetlamp', x, y, a, .5, 4.5)
LADDER = lambda x, y, a=45: ('gl_ladder', x, y, a, .8, 5.0)
BED = lambda x, y, a=0: ('gl_mushbed', x, y, a, 1.5, .8)
HUT = lambda x, y, a=45: ('gl_hut', x, y, a, 2.3, 3.0)
SHOES = lambda x, y, a=45: ('gl_shoes', x, y, a, None, 0)
SNUFF = lambda x, y, a=45: ('gl_snuffed', x, y, a, 1.4, 1.2)
SHROOM = lambda x, y, a=0: ('glow_shrooms', x, y, a, None, 0)
BARREL = lambda x, y: ('barrel', x, y, 0, .45, 1.0, W(.75))
SACK = lambda x, y: ('sacks', x, y, 0, .6, .8)
SCENES = {
    'g_lift': [(3.4, 7, [LOW(0, 0), LAMP(2.4, -.6)]), (3.4, 6, [LADDER(0, -.4), CRATE(2.0, .6, 20)]), (3.0, 6, [CRATE(0, 0, 10), CRATE(1.1, .2, 40), SACK(-1.3, .3)])],
    'g_dark': [(3.0, 9, [LAMP(0, 0), LOW(2.0, .8, 60, 2.6)]), (3.4, 8, [LADDER(0, -.4), BARREL(1.8, .7)]), (4.4, 7, [('gl_fallen', 0, -.6, 45, 2.8, 3.0)]), (3.2, 6, [SNUFF(0, 0)])],
    'g_town': [(3.8, 12, [HUT(0, -.4), BARREL(3.0, 1.0)]), (3.4, 14, [LADDER(0, -.4), SACK(2.0, .8), CRATE(-1.9, .6, 20)]), (3.2, 9, [('gl_stall', 0, 0, 45, 1.3, 1.6), BARREL(2.0, .9)]), (3.4, 8, [BED(0, -.7, 45), BED(.8, 1.2, 45)]), (3.0, 6, [('firewood', 0, 0, 30, .8, .8), CRATE(1.7, .4, 10)])],
    'g_road': [(4.4, 9, [('gl_wagon', 0, 0, 45, 2.8, 2.0)]), (3.6, 7, [('gl_wagon_empty', 0, 0, 40, 2.4, 1.2)]), (3.0, 9, [LAMP(0, 0), CRATE(1.7, .7, 20)]), (3.2, 7, [CRATE(0, 0, 10), CRATE(1.1, .2, 40), ('weapon_rack', -1.8, .4, 30, .6, 2.0)])],
    'g_fort': [(3.2, 9, [('gl_signal', 0, 0, 30, .9, 5.0)]), (3.2, 8, [('weapon_rack', 0, 0, 30, .6, 2.0), ('weapon_rack', 1.9, .5, 50, .6, 2.0)]), (3.4, 6, [('gl_names', 0, -.4, 45, 1.8, 3.0)]), (3.4, 6, [('gl_roll', 0, 0, 45, 1.1, 1.1), CRATE(2.4, .8, 20)])],
    'g_shrine': [(3.4, 14, [SHOES(0, 0), LAMP(2.6, -1.0)]), (3.2, 14, [SNUFF(0, 0)]), (3.4, 8, [LADDER(0, -.4), SHOES(.4, 1.4)]), (3.0, 7, [('ash_huddle', 0, 0, 200, .5, 1.0), ('ash_huddle', 1.3, .4, 220, .5, 1.0), SHOES(.4, 1.6)])],
    'g_mush': [(3.8, 22, [BED(0, -1.2, 45), BED(.9, .7, 45)]), (3.4, 7, [HUT(0, -.4)]), (2.8, 9, [SHROOM(0, 0), SACK(1.4, .5), BARREL(-1.3, .4)]), (3.2, 5, [('gl_stall', 0, 0, 45, 1.3, 1.6)])],
    'g_aque': [(3.6, 10, [('gl_conduits', 0, -.6, 45, 2.4, 5.0)]), (3.2, 8, [('gl_boat', 0, 0, 60, 1.2, .7), CRATE(2.0, .8, 20)]), (3.0, 8, [LAMP(0, 0), LOW(2.0, .8, 60, 2.6)]), (3.0, 7, [BARREL(0, 0), BARREL(1.0, .3), SACK(-1.3, .4)])],
    'g_fallen': [(4.6, 17, [('gl_fallen', 0, -.6, 45, 2.8, 3.0)]), (3.2, 9, [LOW(0, 0, 0, 4.2)]), (3.0, 8, [LAMP(0, 0, 80), LOW(1.8, .9, 40, 2.4)]), (3.2, 6, [LADDER(0, -.4), CRATE(1.8, .7, 20)])],
}
LITTER = {'': (('gl_low', 1.3), ('gl_low', .9), 'curb_stones'), 'g_town': (('gl_low', .8), 'hay_rot'), 'g_mush': ('glow_shrooms', 'hay_rot', ('gl_low', .8)), 'g_shrine': (('gl_low', .9), 'curb_stones')}


# ------------------------------------------------------------------ 장마다
def landing(s):
    c = C['g_lift']
    at = (c[0] - 7, c[1] - 7)
    s.puts([('gl_liftfoot', 0, 0, 0, None, 0)], at)
    for a in (45, 135, 225):                             # 사슬 자리만 막는다: 판 위로는 걸어서 오르내린다
        t = math.radians(a)
        s.blocks.append(dict(shape='circle', c=[at[0] + math.cos(t) * 3.8, at[1] - math.sin(t) * 3.8], r=.6, look='prop', h=3.0))
    s.taken.append(Point(at).buffer(9))
    R.exit_(s, 'lift_up', 'cathedral_04', at, '승강로 위로 — 룬 대성당', 'slope', arrive=[c[0], c[1]], r=2.2)
    mark(s, 'lift_landing', (c[0] + 1, c[1] + 1), '승강로 바닥')
    s.lamp('g_lamp_lift', (c[0] + 14, c[1] + 12), '승강로 바닥')
    s.lamp('g_lamp_dark', (C['g_dark'][0] + 11, C['g_dark'][1] + 9), '꺼진 골목')
    s.find('g_stele_lift', 'stele', (c[0] + 10, c[1] - 12), '승강로 셈판', '승강로 셈판 탁본', '「내린 사람 팔만 구천. 올린 사람 없음.」 마지막 칸은 아직 비어 있다.', yaw=45, look='stele_ledger')
    d = C['g_dark']
    s.puts([LAMP(-9, -9), LAMP(7, -12), LADDER(-1, -12), LOW(12, -6, 40)], d)
    s.taken.append(Point(d[0] - 1, d[1] - 9).buffer(8))
    mark(s, 'dark_alley', d, '꺼진 골목', r=14.0)
    s.find('g_stele_dark', 'stele', (d[0] + 3, d[1] - 9), '골목 어귀의 당부', '골목 어귀의 당부', '「여기부터 불을 켜지 말 것. 위에서 본다.」 아래에 다른 글씨로 「아무도 안 본다. 켜라.」', yaw=45, look='stele_ledger')
    R.pack(s, 'g_elite_dark', (520, 540), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='사다리 밑의 짐')
    R.pack(s, 'g_elite_lift', (420, 120), 'elite_chest', '정예 무리', look='cart_pile', cache_name='승강로를 기다리던 수레')
    R.pack(s, 'g_altar_dark', (140, 480), 'rune_altar', '룬 제단')


def town(s):
    """잔광 도시: 큰 등불이 바닥 가까이 내려와 있고, 그 둘레 빈터에 사람들이 선다."""
    c = C['g_town']
    s.glade(c, 47)
    L = (c[0] - 9, c[1] - 9)
    s.put('gl_biglamp', L, 0, 3.4, 6.0, force=True)
    s.taken.append(Point(L).buffer(6))
    mark(s, 'glim_lamp', (L[0] + 4.2, L[1] + 4.2), '큰 등불')
    mark(s, 'glim_square', (c[0] + 4, c[1] + 4), '잔광 도시', r=20.0)
    for i, (x, y) in enumerate(((-34, 8), (16, -33), (30, 20))):
        p = (c[0] + x, c[1] + y)
        s.put('gl_streetlamp', p, 0, .5, 4.5, force=True)
        s.taken.append(Point(p).buffer(3))
        mark(s, f'street_lamp_{i + 1}', (p[0] + 1.6, p[1] + 1.6), '거리 등')
    g = (c[0] - 30, c[1] - 24)                           # 야영지 우물과 이어진 통로: 안쪽에서 걸어 잠근 창살
    s.put('gl_wellgrate', g, 45, None, 0, force=True)
    s.solid.append(LineString([(g[0] - 2.4, g[1] + 2.0), (g[0] + 2.0, g[1] - 2.4)]).buffer(1.0))
    s.taken.append(Point(g).buffer(6))
    mark(s, 'well_grate', (g[0] + 2.2, g[1] + 2.2), '우물 창살')
    d = (c[0] + 27, c[1] - 24)                           # 아랫거리로 가는 젖은 계단
    s.put('gl_stairdown', d, 45, None, 0, force=True)
    s.solid.append(Point(d[0] - 1.4, d[1] - 1.4).buffer(2.4))
    s.taken.append(Point(d).buffer(6))
    mark(s, 'low_stair', (d[0] + 2.6, d[1] + 2.6), '아랫거리 계단')
    s.puts([HUT(-20, -33), HUT(-6, -38), HUT(4, -34), LADDER(-38, -8), LADDER(38, -10), ('gl_stall', -24, 14, 45, 1.3, 1.6), ('gl_stall', 12, -26, 45, 1.3, 1.6), ('gl_stall', 24, 2, 80, 1.3, 1.6),
            SACK(-21, 16), BARREL(15, -24), CRATE(26, 5, 20), ('firewood', -16, -24, 30, .8, .8), BED(-31, 27, 45), BED(-28, 30, 45)], c)
    s.taken.append(Point(c).buffer(30))
    s.lamp('g_lamp_town', (c[0] + 18, c[1] + 24), '잔광 도시')
    s.markers.append(dict(id='g_town_rest', type='rest', at=[c[0] - 14.0, c[1] + 18.0], name='잔광 도시 화톳불'))
    s.landmarks.append(dict(id='g_town_fire', look='brazier', at=[c[0] - 16.4, c[1] + 16.0], r=1.2, h=1.6, name='잔광 도시 화톳불'))
    s.find('g_stele_town', 'stele', (c[0] + 7, c[1] - 14), '등불 당번표', '등불 당번표 탁본', '하루를 여덟로 나눠 이름을 적었다. 이름은 자꾸 줄어드는데 칸은 그대로라, 뒤로 갈수록 한 사람이 세 칸씩 맡았다.', yaw=45, look='stele_ledger')


def cartway(s):
    c = C['g_road']
    # 멈춘 짐 아홉이 큰길 가에 줄지어 있고 열째 틀은 비었다
    line = LineString([*s.land.paths['town_road'][0], *s.land.paths['road_fort'][0][1:]])
    line = LineString([p for p in line.coords if p[0] > 1330 and p[1] < 400])
    for i in range(10):
        at = 20 + i * (line.length - 44) / 9
        a, b = line.interpolate(at - 1), line.interpolate(at + 1)
        nx, ny = -(b.y - a.y) / 2, (b.x - a.x) / 2
        if nx + ny > 0:
            nx, ny = -nx, -ny
        p = ((a.x + b.x) / 2 + nx * 9.6, (a.y + b.y) / 2 + ny * 9.6)
        s.open.append(Point(p).buffer(5.4))
        s.put('gl_wagon_empty' if i == 9 else 'gl_wagon', p, -math.degrees(math.atan2(b.y - a.y, b.x - a.x)), 2.8, 2.0, force=True)
        s.taken.append(Point(p).buffer(5))
        if i in (0, 9):
            mark(s, 'wagon_first' if i == 0 else 'wagon_empty', (p[0] - nx * 4.6, p[1] - ny * 4.6), '첫째 짐' if i == 0 else '빈 열째 짐')
    s.lamp('g_lamp_road', (c[0] + 13, c[1] + 12), '짐 길')
    s.find('g_stele_road', 'stele', (c[0] + 5, c[1] + 15), '짐표 묶음', '짐표 묶음', '「고리 하나. 받는 곳: 아래.」 아홉 장이 같고, 열째 장은 받는 곳이 지워졌다.', yaw=45, look='stele_ledger')
    f = C['g_fort']
    g = (f[0] - 17, f[1] - 17)
    s.put('gl_fortgate', g, 45, None, 0, force=True)
    s.solid.append(LineString([(g[0] - 7, g[1] + 5), (g[0] + 5, g[1] - 7)]).buffer(2.6))
    s.taken.append(Point(g).buffer(11))
    s.puts([('gl_signal', -24, 4, 30, .9, 5.0), ('gl_signal', 4, -24, 70, .9, 5.0), ('gl_roll', -14, -3, 45, 1.1, 1.1), ('weapon_rack', 0, -17, 30, .6, 2.0), LAMP(14, -16), LAMP(-17, 15)], f)
    R.exit_(s, 'fort_in', 'fort_01', (g[0] + 4.4, g[1] + 4.4), '외곽 요새')
    mark(s, 'fort_gate', (f[0] - 8, f[1] - 8), '외곽 요새 문앞')
    mark(s, 'fort_yard', (f[0] + 2, f[1] + 2), '외곽 요새 문앞', r=16.0)
    s.lamp('g_lamp_fort', (f[0] + 18, f[1] + 15), '외곽 요새 문앞')
    R.pack(s, 'n_glim_pack', (1555, 210), 'named', '길 잃은 등짐꾼', mobs=[['miner', 'named', 'glim_pack']])
    R.pack(s, 'g_elite_road', (1380, 380), 'elite_chest', '정예 무리', look='cart_pile', cache_name='약탈단이 뜯던 짐')
    R.pack(s, 'g_elite_fort', (1840, 260), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='수비대가 거둔 짐')
    R.pack(s, 'g_altar_road', (1600, 520), 'rune_altar', '룬 제단')


def shrineway(s):
    c = C['g_shrine']
    g = (c[0] - 14, c[1] - 14)
    s.puts([('ms_fold_gate', 0, 0, 45, None, 0)], g)
    s.solid.append(LineString([(g[0] - 6, g[1] + 2.4), (g[0] - 2.4, g[1] + 1.2)]).buffer(1.0))
    s.solid.append(LineString([(g[0] + 1.2, g[1] - 2.4), (g[0] + 2.4, g[1] - 6)]).buffer(1.0))
    s.taken.append(Point(g).buffer(8))
    s.puts([SHOES(-14, -2), SHOES(-11, 1), SHOES(-8, 4), SHOES(0, -14), SHOES(3, -11), SNUFF(-21, -3), SNUFF(-2, -21), LAMP(12, -13), LAMP(-13, 14)], c)
    s.taken.append(Point(c[0] - 6, c[1] - 6).buffer(12))
    R.exit_(s, 'shrine_in', 'shrine_01', (g[0] + .6, g[1] + .6), '꺼진 빛 교단 성소')
    mark(s, 'shrine_gate', (c[0] - 7, c[1] - 7), '교단 성소 어귀')
    mark(s, 'shoe_row', (c[0] - 7.5, c[1] + 1.5), '벗어 둔 신')
    s.lamp('g_lamp_shrine', (c[0] + 15, c[1] + 13), '교단 성소 길목')
    line = LineString(s.land.paths['dark_shrine'][0])
    for i, y in enumerate((690, 770, 840)):              # 교단이 끈 등: 길을 따라 셋
        d = min(range(int(line.length)), key=lambda k: abs(line.interpolate(k).y - y))
        q = line.interpolate(d)
        p = (q.x - 5.6, q.y - 1.6)
        s.open.append(Point(p).buffer(3))
        s.put('gl_streetlamp', p, 0, .5, 4.5, force=True)
        s.taken.append(Point(p).buffer(2.4))
        mark(s, f'snuffed_lamp_{i + 1}', (p[0] + 2.2, p[1] + .6), '교단이 끈 등')
    s.find('g_stele_shrine', 'stele', (c[0] + 7, c[1] - 9), '교단의 권유문', '교단의 권유문 탁본', '「빛이 없으면 그것이 찾지 못한다. 신은 여기 벗고, 등은 저쪽에 둘 것. 이름은 갖고 들어와도 된다.」', yaw=45, look='stele_ledger')
    R.pack(s, 'g_elite_shrine', (480, 1080), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='신을 벗고 간 이들의 짐')
    R.pack(s, 'g_elite_shrine2', (110, 1080), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='모아 둔 기름 통')
    R.pack(s, 'g_altar_shrine', (520, 780), 'rune_altar', '룬 제단')


def beds(s):
    c = C['g_mush']
    s.glade(c, 34)
    for i in range(3):                                   # 두렁 세 줄 네 칸
        for j in range(4):
            if (i, j) != (1, 2):
                s.put('gl_mushbed', (c[0] - 21 + j * 6.6, c[1] - 20 + i * 5.0), 0, 1.5, .8, force=True)
    s.taken.append(Point(c[0] - 11, c[1] - 14).buffer(14))
    s.puts([HUT(14, -20), ('gl_stall', 20, -10, 60, 1.3, 1.6), SACK(5, -21), BARREL(6.4, -20), LAMP(-25, 4)], c)
    s.taken.append(Point(c[0] + 14, c[1] - 17).buffer(8))
    mark(s, 'mush_field', (c[0] + 2, c[1] + 2), '버섯밭 두렁', r=14.0)
    mark(s, 'mush_hut', (c[0] + 12, c[1] - 14), '버섯지기의 집')
    s.lamp('g_lamp_mush', (c[0] + 18, c[1] + 16), '버섯밭 두렁')
    s.find('g_stele_mush', 'stele', (c[0] + 3, c[1] - 11), '두렁 나누기 판', '두렁 나누기 판 탁본', '「한 두렁에 열두 입.」 열둘을 지우고 열여섯, 그것도 지우고 스물. 버섯 수는 어디에도 적지 않았다.', yaw=45, look='stele_ledger')
    R.pack(s, 'g_elite_mush', (720, 1080), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='버섯 바구니')
    R.pack(s, 'g_elite_mush2', (1140, 1120), 'elite_chest', '정예 무리', look='cart_pile', cache_name='밭으로 가던 거름 수레')
    R.pack(s, 'g_altar_mush', (1120, 760), 'rune_altar', '룬 제단')


def waters(s):
    s.river('g_canal', [(1250, 1130), (1380, 1112), (1470, 1096), (1580, 1110), (1720, 1090), (1960, 1100)], 20.0, 2.6, .8)
    c = C['g_aque']
    g = (c[0] + 6, c[1] - 24)
    s.puts([('gl_conduits', -17, -14, 45, 2.4, 5.0), ('gl_boat', 14, 17, 40, 1.2, .7), ('gl_boat', 19, 14, 60, 1.2, .7), LAMP(20, -10)], c)
    s.taken.append(Point(c[0] - 17, c[1] - 14).buffer(5))
    s.put('gl_sluice', (g[0] - 6, g[1] + 3), 30, None, 0, force=True)
    s.solid.append(LineString([(g[0] - 9, g[1] + 4.6), (g[0] - 3, g[1] + 1.2)]).buffer(1.4))
    s.taken.append(Point(g[0] - 6, g[1] + 3).buffer(7))
    R.exit_(s, 'aqueduct_in', 'aqueduct_01', (g[0] - 4.4, g[1] + 6.2), '잠긴 수로')
    mark(s, 'sluice_wheel', (g[0] - 1.4, g[1] + 5.4), '물마개 손바퀴')
    mark(s, 'light_conduits', (c[0] - 13.6, c[1] - 10.6), '위로 가는 빛 도관')
    s.lamp('g_lamp_aque', (c[0] - 16, c[1] + 14), '수로 물목')
    s.find('g_stele_aque', 'stele', (c[0] + 13, c[1] - 14), '물 높이 장부', '물 높이 장부', '눈금은 해마다 한 뼘씩 오른다. 마지막 쪽에 「눈금판이 잠겨 더 재지 못함」.', yaw=45, look='stele_ledger')
    q = C['g_fallen']
    s.puts([('gl_fallen', -13, -13, 45, 2.8, 3.0), ('gl_fallen', 0, -18, 20, 2.8, 3.0), ('gl_fallen', -19, 0, 75, 2.8, 3.0), LOW(12, -14, 30, 4.2)], q)
    s.taken.append(Point(q[0] - 10, q[1] - 10).buffer(12))
    mark(s, 'fallen_street', q, '내려앉은 외곽 거리', r=14.0)
    u = (1862, 736)                                      # 아래로 가던 큰길: 폭포에 잠겨 있다가 잔광의 밤 뒤 사람들이 다시 놓는다
    s.road('deep_way', [q, (1780, 752), u], 9.0, s.land.road, s.land.style, soft=False)
    R.exit_(s, 'road_down', 'cog_01', u, '큰길 아래로 — 고대 룬 기관 홀', 'slope', arrive=[u[0] - 9, u[1] + 2], r=2.4, need='q_m10c', say='길이 무너져 물에 잠겨 있다', hint='잔광 도시의 밤을 넘기면 사람들이 길을 다시 놓는다')
    s.lamp('g_lamp_fallen', (q[0] + 14, q[1] + 13), '내려앉은 외곽 거리')
    s.find('g_stele_fallen', 'stele', (q[0] + 6, q[1] - 11), '옆으로 누운 문패', '옆으로 누운 문패 탁본', '고개를 꺾어야 읽힌다. 「일곱째 사슬 넷째 집. 흔들리면 먼저 아이를 내릴 것.」', yaw=45, look='stele_ledger')
    R.pack(s, 'n_glim_row', (1700, 794), 'named', '셋째 줄 방패', mobs=[['garrison_husk', 'named', 'glim_row']])
    R.pack(s, 'g_elite_aque', (1360, 780), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='물 파수의 연장 가방')
    R.pack(s, 'g_elite_fallen', (1840, 900), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='창틀에 낀 살림')
    R.pack(s, 'g_altar_aque', (1600, 700), 'rune_altar', '룬 제단')


LAY = dict(zip(IDS, (landing, town, cartway, shrineway, beds, waters)))
LAND = T.Land('묻힌 외곽 도시', 'g_', IDS, ZONES, WAYS, BOUNDS, SPAWN, ABOUT, SCENES, LAY, 900, [], 'hang',
              cover=lambda z: '', low=('gl_low', 'curb_stones', 'gl_low', 'glow_shrooms'), side0=(3, 3, 1, 1), side={'g_mush': (1, 2, 1, 5), 'g_shrine': (3, 3, 1, 0)}, open_={'g_town': 52, 'g_mush': 36},
              road='glimway', litter=LITTER, grain=(7, 4, .72, .06), bare=('g_lift', 'g_town', 'g_road', 'g_fort', 'g_shrine', 'g_mush', 'g_aque', 'g_fallen', 'g_dark'), theme='under')
LAND.join_links()

if __name__ == '__main__':
    # 이 지역만 다시 짓기: python3 tools/maps/glim_maps.py [장…]  (끝엔 build_maps.py 전체를 돌릴 것)
    import remake
    remake.land('glim_maps')
