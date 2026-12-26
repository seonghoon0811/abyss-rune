"""대공동 2 · 고대 룬 기관 홀 여섯 장. 잔광 도시 밑으로 무너진 큰길(glim_06)을 다시 놓은 뒤 내려온다. 장끼리는 걸어서 이어지고 좌표도 하나다.

  cog_01 발굴꾼 쉼터      cog_02 멈춘 만드는 줄      cog_03 거상 공장 문앞 · 아홉 고리의 자리
  cog_04 승강 장치      cog_05 성에 낀 관로      cog_06 빈 이름의 홀 · 묘역 문앞

땅의 까닭: 도시 하나가 쓸 것을 다 만들던 홀이다. 만들 것이 끊긴 뒤에도 기관은 멈추는 법을 몰라 빈 띠를 돌린다. 열은 북쪽 용광로에서 나고
남쪽 관로가 식혔는데, 식힐 것이 없어진 관로는 제 물을 얼렸다. 그래서 북쪽은 쇠와 그을음이고 남쪽으로 갈수록 희고 미끄럽다.
다른 땅과 다른 점: 벽이 기관이다. 톱니와 관과 부품 선반이 길을 막고, 사람 것은 서쪽 쉼터의 낮은 천막뿐이다. 길은 띠가 다니던 자리라 곧고 넓다.
적: 줄을 지키는 기관(vault)은 북쪽과 가운데, 얼어 가라앉은 이들(sunken)은 남쪽 관로, 묘역에서 걸어 나온 이들(dead)은 동쪽 끝. 쉼터 둘레는 비어 있다."""
import math

from shapely.geometry import LineString, Point

import ash_rest as R
import trail_land as T
from trail_land import mark

IDS = tuple(f'cog_{k:02d}' for k in range(1, 7))
W = lambda w: dict(w=w)
ZONES = {
    'j_camp': ('발굴꾼 쉼터', (250, 300), 34, '', 'cog', 0, 40, 'vault', [42, 42], (7.0, 9.0), .20),
    'j_line': ('멈춘 만드는 줄', (930, 300), 34, '', 'cog', 27, 26, 'vault', [42, 44], (8.0, 11.0), .26),
    'j_foundry': ('거상 공장 문앞', (1520, 190), 34, '', 'cog', 20, 26, 'vault', [43, 45], (8.0, 11.0), .28),
    'j_chain': ('아홉 고리의 자리', (1760, 460), 36, '', 'cog', 20, 27, 'vault', [44, 46], (8.5, 11.5), .30),
    'j_lift': ('승강 장치', (300, 900), 32, '', 'cog', 21, 27, 'vault', [43, 45], (7.5, 10.0), .24),
    'j_cold': ('성에 낀 관로', (920, 1010), 30, '', 'cogfrost', 23, 27, 'sunken', [45, 47], (7.0, 9.5), .24),
    'j_quiet': ('빈 이름의 홀', (1440, 830), 32, '', 'cog', 20, 26, 'vault', [45, 47], (8.0, 10.5), .28),
    'j_tomb': ('묘역 문앞', (1750, 1050), 30, '', 'cog', 20, 26, 'dead', [47, 49], (7.0, 9.0), .20),
}
C = {k: v[1] for k, v in ZONES.items()}
WAYS = {
    'camp_line': ([C['j_camp'], (400, 260), (560, 250), (660, 250), (800, 300), C['j_line']], 11.0),
    'camp_lift': ([C['j_camp'], (260, 440), (230, 560), (235, 680), (290, 780), C['j_lift']], 9.0),
    'line_foundry': ([C['j_line'], (1080, 290), (1220, 240), (1340, 210), C['j_foundry']], 14.0),
    'foundry_chain': ([C['j_foundry'], (1620, 230), (1730, 320), C['j_chain']], 14.0),
    'line_quiet': ([C['j_line'], (980, 440), (1130, 540), (1240, 560), (1330, 580), (1380, 700), C['j_quiet']], 9.0),
    'lift_cold': ([C['j_lift'], (440, 940), (600, 980), (760, 1000), C['j_cold']], 9.0),
    'line_cold': ([C['j_line'], (890, 440), (870, 600), (880, 760), (910, 880), C['j_cold']], 7.5),
    'cold_quiet': ([C['j_cold'], (1080, 1000), (1220, 960), (1330, 930), C['j_quiet']], 9.0),
    'quiet_tomb': ([C['j_quiet'], (1560, 860), (1650, 960), C['j_tomb']], 10.0),
    'chain_tomb': ([C['j_chain'], (1800, 580), (1810, 680), (1790, 860), C['j_tomb']], 10.0),
}
BOUNDS = {'cog_01': (0, 0, 640, 620), 'cog_02': (640, 0, 1280, 620), 'cog_03': (1280, 0, 1920, 620), 'cog_04': (0, 620, 640, 1240), 'cog_05': (640, 620, 1280, 1240), 'cog_06': (1280, 620, 1920, 1240)}
SPAWN = {'cog_01': (250.0, 306.0), 'cog_02': (664.0, 252.0), 'cog_03': (1304.0, 220.0), 'cog_04': (233.0, 646.0), 'cog_05': (872.0, 646.0), 'cog_06': (1358.5, 643.5)}
ABOUT = {
    'cog_01': '무너진 큰길 끝에 발굴꾼들이 친 천막. 올라갈 길이 끊긴 날부터 벽에 얼굴을 하나씩 그렸다.',
    'cog_02': '도시 하나가 쓸 것을 만들던 줄. 아무것도 싣지 않은 띠가 아직 흐르고, 쇠팔은 없는 부품을 집는다.',
    'cog_03': '사람보다 큰 것을 짓던 공장의 문앞. 바닥에 누운 손가락 하나가 집채만 하다. 동쪽에는 사슬 고리를 붓던 빈 틀 아홉이 섰다.',
    'cog_04': '기둥 넷이 어둠 위로 사라지는 승강 장치. 판은 반쯤 오르다 도로 내려앉는다.',
    'cog_05': '용광로를 식히던 관로. 식힐 것이 없어진 뒤 제 물을 얼렸다.',
    'cog_06': '벽의 나팔이 없는 사람의 이름을 차례로 부르는 홀과, 묻힌 나라의 왕실 묘역으로 가는 문.'}

# ------------------------------------------------------------------ 물건
LOW = lambda x, y, a=0, w=3.2: ('cg_low', x, y, a, 1.2, .6, W(w))
ARM = lambda x, y, a=45: ('cg_arm', x, y, a, 1.0, 3.2)
BELT = lambda x, y, a=0: ('cg_belt', x, y, a, 1.4, .9)
PARTS = lambda x, y, a=45: ('cg_parts', x, y, a, 1.8, 2.0)
TENT = lambda x, y, a=45: ('cg_tent', x, y, a, 1.6, 2.2)
HORN = lambda x, y, a=45: ('cg_horn', x, y, a, .9, 4.4)
FROST = lambda x, y, a=45: ('cg_frostpipe', x, y, a, 1.6, 1.6)
FINGER = lambda x, y, a=30: ('cg_finger', x, y, a, 1.8, 2.0)
FRAME = lambda x, y, a=45: ('cg_frame', x, y, a, 2.8, 6.0)
CRATE = lambda x, y, a=0: ('crate', x, y, a, .5, .9, W(.9))
SACK = lambda x, y: ('sacks', x, y, 0, .6, .8)
SCENES = {
    'j_camp': [(3.6, 7, [TENT(0, -.4), CRATE(2.6, .8, 20)]), (3.2, 5, [('cg_desk', 0, 0, 45, 1.2, 1.4), SACK(-2.0, .6)]), (3.2, 7, [PARTS(0, -.3)]), (3.0, 5, [CRATE(0, 0, 10), CRATE(1.1, .2, 40), SACK(-1.3, .3)])],
    'j_line': [(5.0, 18, [BELT(0, 0, 45), ARM(-2.4, -2.2, 45), ARM(2.4, -2.2, 60)]), (3.4, 12, [PARTS(0, -.3), LOW(2.6, .9, 30, 2.4)]), (3.2, 10, [ARM(-1.4, 0, 30), ARM(1.6, .2, 70)])],
    'j_foundry': [(3.8, 9, [FINGER(0, 0, 25)]), (3.4, 11, [PARTS(0, -.3), LOW(2.6, .9, 30, 2.4)]), (3.2, 9, [ARM(0, -.3, 45), LOW(2.0, .8, 60, 2.6)])],
    'j_chain': [(4.4, 6, [FRAME(0, -.6)]), (3.4, 11, [PARTS(0, -.3)]), (3.2, 8, [('cg_reason', 0, -.4, 45, 1.6, 2.6)]), (3.2, 8, [LOW(0, 0), LOW(2.4, 1.0, 80, 2.4)])],
    'j_lift': [(3.2, 12, [('cg_pylon', 0, -.6, 45, 1.3, 6.0), LOW(2.4, .9, 40, 2.4)]), (3.4, 11, [PARTS(0, -.3)]), (3.0, 8, [CRATE(0, 0, 10), CRATE(1.1, .2, 40), LOW(-1.8, .6, 20, 2.2)])],
    'j_cold': [(3.8, 21, [FROST(0, 0, 40)]), (3.6, 8, [FROST(0, -.6, 45), PARTS(1.4, 2.6, 45)]), (3.0, 8, [LOW(0, 0), CRATE(1.8, .6, 30)])],
    'j_quiet': [(3.2, 22, [HORN(0, -.4)]), (3.4, 9, [HORN(-1.5, -.4, 40), HORN(1.5, -.4, 52)]), (3.2, 8, [ARM(0, -.3, 45), LOW(2.0, .8, 60, 2.6)])],
    'j_tomb': [(3.6, 12, [('ms_tomb', -1.5, 0, 45, 1.2, 1.2), ('ms_tomb', 1.5, .3, 50, 1.2, 1.2)]), (3.2, 10, [('ms_names', 0, -.4, 45, 1.8, 3.0)]), (3.2, 8, [LOW(0, 0), LOW(2.4, 1.0, 80, 2.4)])],
}
LITTER = {'': (('cg_low', 1.2), ('cg_low', .8), 'curb_stones'), 'j_cold': (('cg_low', .8), 'curb_stones'), 'j_tomb': ('curb_stones', ('cg_low', .7))}


def put(s, m, at, yaw, r, h):
    s.put(m, at, yaw, r, h, force=True)
    s.taken.append(Point(at).buffer((r or 2) + 2))


# ------------------------------------------------------------------ 장마다
def camp(s):
    """발굴꾼 쉼터: 끊긴 큰길 어귀에 천막 넷과 나눔 장부. 뒤에 셈 벽."""
    c = C['j_camp']
    s.puts([TENT(-14, -9), TENT(-8, -15), TENT(5, -17), TENT(-19, 1), ('cg_desk', -3, -8, 45, 1.2, 1.4), PARTS(15, -13), CRATE(-11, -4, 20), CRATE(-10, -5, 50), SACK(1, -12), ('firewood', -16, 7, 30, .8, .8)], c)
    put(s, 'cg_tally', (c[0] - 21, c[1] - 21), 45, None, 0)
    s.solid.append(LineString([(c[0] - 22.6, c[1] - 19.4), (c[0] - 19.4, c[1] - 22.6)]).buffer(.7))
    s.taken.append(Point(c[0] - 6, c[1] - 8).buffer(18))
    mark(s, 'digger_camp', (c[0] + 2, c[1] + 2), '발굴꾼 쉼터', r=16.0)
    mark(s, 'share_ledger', (c[0] - 1.4, c[1] - 6.0), '나눔 장부')
    mark(s, 'tally_wall', (c[0] - 19.0, c[1] - 18.8), '셈 벽')
    s.lamp('j_lamp_camp', (c[0] + 16, c[1] + 14), '발굴꾼 쉼터')
    s.markers.append(dict(id='j_camp_rest', type='rest', at=[c[0] - 6.0, c[1] + 11.0], name='발굴꾼 화톳불'))
    s.landmarks.append(dict(id='j_camp_fire', look='brazier', at=[c[0] - 8.4, c[1] + 9.0], r=1.2, h=1.6, name='발굴꾼 화톳불'))
    u = (110, 250)                                       # 다시 놓은 큰길: 잔광 도시 쪽으로 오르는 비탈
    s.road('deep_way', [u, (170, 270), c], 11.0, s.land.road, s.land.style, soft=False)
    R.exit_(s, 'road_up', 'glim_06', u, '큰길 위로 — 묻힌 외곽 도시', 'slope', arrive=[u[0] + 9, u[1] + 3], r=2.4)
    s.find('j_stele_camp', 'stele', (c[0] + 9, c[1] - 11), '발굴꾼의 약속판', '발굴꾼의 약속판', '「찾은 것은 똑같이 나눈다. 못 찾은 날도 똑같이 나눈다.」 아래 이름 열아홉 가운데 여섯에 줄이 그어졌다.', yaw=45, look='stele_ledger')
    R.pack(s, 'j_elite_camp', (500, 470), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='돌아오지 못한 조의 배낭')
    R.pack(s, 'j_altar_camp', (470, 120), 'rune_altar', '룬 제단')


def line(s):
    """멈춘 만드는 줄: 띠 열두 토막이 한 줄로 흐르고 쇠팔이 양쪽에 선다."""
    c = C['j_line']
    for i in range(6):
        p = (c[0] - 22 + i * 5.7, c[1] - 6 - i * 5.7)    # 오른쪽 위로 비스듬한 한 줄(화면에서는 가로)
        put(s, 'cg_belt', p, 45, None, 0)
        s.solid.append(LineString([(p[0] - 2.8, p[1] + 2.8), (p[0] + 2.8, p[1] - 2.8)]).buffer(1.1))
        if i % 2 == 0:
            put(s, 'cg_arm', (p[0] - 2.2, p[1] - 2.2), 45, 1.0, 3.2)
    put(s, 'cg_parts', (c[0] + 19, c[1] - 20), 45, 2.4, 2.0)
    mark(s, 'empty_belt', (c[0] - 4, c[1] - 14), '빈 띠')
    mark(s, 'belt_head', (c[0] + 14, c[1] - 26), '거꾸로 흐르는 띠')
    s.lamp('j_lamp_line', (c[0] + 16, c[1] + 15), '멈춘 만드는 줄')
    s.find('j_stele_line', 'stele', (c[0] - 15, c[1] + 2), '줄의 셈판', '줄의 셈판 탁본', '「오늘 만든 수」 칸이 끝없이 이어진다. 어느 칸부터 모두 0이고, 0도 꼬박꼬박 새겼다.', yaw=45, look='stele_ledger')
    R.pack(s, 'j_elite_line', (760, 480), 'elite_chest', '정예 무리', look='cart_pile', cache_name='부품을 싣던 틀')
    R.pack(s, 'j_elite_line2', (1160, 420), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='발굴꾼의 연장 가방')
    R.pack(s, 'j_altar_line', (1130, 120), 'rune_altar', '룬 제단')
    R.pack(s, 'n_cog_grease', (978, 268), 'named', '기름칠하는 기계', mobs=[['grease_unit', 'named', 'cog_grease']])


def foundry(s):
    c = C['j_foundry']
    g = (c[0] - 19, c[1] - 19)
    put(s, 'cg_gate', g, 45, None, 0)                    # 부품 적재 문: 두 짝 사이 사람 하나 들 틈
    s.solid.append(LineString([(g[0] - 4.4, g[1] + 4.0), (g[0] - 1.6, g[1] + 1.2)]).buffer(1.0))
    s.solid.append(LineString([(g[0] + 1.2, g[1] - 1.6), (g[0] + 4.0, g[1] - 4.4)]).buffer(1.0))
    s.taken.append(Point(g).buffer(9))
    put(s, 'cg_back', (c[0] + 4, c[1] - 29), 45, 2.2, 6.0)
    put(s, 'cg_finger', (c[0] - 24, c[1] + 5), 25, 2.4, 2.0)
    put(s, 'cg_parts', (c[0] + 20, c[1] - 16), 45, 2.4, 2.0)
    R.exit_(s, 'foundry_in', 'foundry_01', (g[0] + 1.2, g[1] + 1.2), '거상 공장', need='q_m11', say='문을 여는 띠가 멈춰 있다. 발굴꾼들이 줄을 걸어 놓았다', hint='발굴꾼 쉼터에서 이야기를 들어야 한다')
    mark(s, 'foundry_gate', (c[0] - 9, c[1] - 9), '거상 공장 문앞', r=14.0)
    mark(s, 'finger_door', (c[0] - 20.4, c[1] + 8.4), '손가락 마디에 난 문')
    mark(s, 'raised_hand', (c[0] + 6.6, c[1] - 25), '펴진 손')
    R.pack(s, 'n_cog_half', (1496, 130), 'named', '깨다 만 거상', mobs=[['half_giant', 'named', 'cog_half']])   # 짐 셋이 놓일 둘레 9 m가 트인 자리
    s.lamp('j_lamp_foundry', (c[0] + 17, c[1] + 15), '거상 공장 문앞')
    s.find('j_stele_foundry', 'stele', (c[0] + 9, c[1] - 12), '반만 새긴 명령판', '반만 새긴 명령판 탁본', '「일어서라. 그리고」 뒤는 새기다 만 획 하나다.', yaw=45, look='stele_ledger')
    d = C['j_chain']                                     # 고리 틀 아홉: 반원으로 늘어선다. 하나만 아직 식지 않았다
    for i in range(9):
        a = math.radians(140 + i * 21.5)
        p = (d[0] + math.cos(a) * 31, d[1] + math.sin(a) * 31)
        if any(LineString(q).distance(Point(p)) < w / 2 + 4 for q, w, _, _ in s.roads.values()):
            continue
        put(s, 'cg_frame', p, 45, None, 0)
        s.solid.append(LineString([(p[0] - 2.2, p[1] + 2.2), (p[0] + 2.2, p[1] - 2.2)]).buffer(1.3))
        if i == 4:
            mark(s, 'warm_frame', (p[0] + 3.6, p[1] + 3.6), '온기가 남은 틀')
    put(s, 'cg_reason', (d[0] + 7, d[1] - 15), 45, 1.6, 2.6)
    mark(s, 'chain_reason', (d[0] + 9, d[1] - 12.6), '고리의 치수판')
    mark(s, 'nine_frames', d, '아홉 고리의 자리', r=20.0)
    s.lamp('j_lamp_chain', (d[0] + 17, d[1] + 16), '아홉 고리의 자리')
    R.pack(s, 'j_elite_foundry', (1400, 420), 'elite_chest', '정예 무리', look='cart_pile', cache_name='쇳덩이를 나르던 틀')
    R.pack(s, 'j_elite_chain', (1600, 540), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='고리를 닦던 연장')
    R.pack(s, 'j_altar_chain', (1840, 250), 'rune_altar', '룬 제단')


def lift(s):
    c = C['j_lift']
    at = (c[0] - 8, c[1] - 8)
    put(s, 'cg_plate', at, 0, None, 0)
    for i, a in enumerate((45, 135, 225, 315)):
        t = math.radians(a)
        p = (at[0] + math.cos(t) * 6.4, at[1] + math.sin(t) * 6.4)
        if i:                                            # 화면 앞쪽 기둥 하나는 부러져 밑동만 남았다(판을 가리지 않게)
            put(s, 'cg_pylon', p, 45, 1.3, 6.0)
        else:
            put(s, 'cg_low', (p[0] + 1, p[1] + 1), 20, 1.2, .6)
    s.taken.append(Point(at).buffer(11))
    mark(s, 'great_lift', at, '승강 장치', r=3.0)
    mark(s, 'lift_yard', (c[0] + 4, c[1] + 4), '승강 장치', r=16.0)
    put(s, 'kp_lever', (c[0] + 3, c[1] - 14), 45, 1.0, 2.0)
    mark(s, 'lift_lever', (c[0] + 5, c[1] - 11.6), '승강 장치 손잡이')
    s.lamp('j_lamp_lift', (c[0] + 16, c[1] + 15), '승강 장치')
    s.find('j_stele_lift', 'stele', (c[0] + 11, c[1] - 6), '층 이름판', '층 이름판 탁본', '위에서부터 「도시」, 「홀」, 「묘역」. 「홀」과 「묘역」 사이에 이름 없는 칸이 하나 더 있고 긁혀 있다.', yaw=45, look='stele_ledger')
    R.pack(s, 'j_elite_lift', (480, 1100), 'elite_chest', '정예 무리', look='cart_pile', cache_name='승강판에 못 실은 짐')
    R.pack(s, 'j_elite_lift2', (120, 1080), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='발굴꾼의 밧줄 자루')
    R.pack(s, 'j_altar_lift', (480, 740), 'rune_altar', '룬 제단')


def cold(s):
    c = C['j_cold']
    g = (c[0] - 17, c[1] - 17)
    put(s, 'gl_sluice', g, 45, None, 0)
    s.solid.append(LineString([(g[0] - 5, g[1] + 3), (g[0] - 2.4, g[1] + 1)]).buffer(1.4))
    s.solid.append(LineString([(g[0] + 1, g[1] - 2.4), (g[0] + 3, g[1] - 5)]).buffer(1.4))
    s.taken.append(Point(g).buffer(8))
    s.puts([FROST(-21, 3, 45), FROST(4, -21, 45), FROST(14, -17, 40)], c)
    s.taken += [Point(c[0] - 21, c[1] + 3).buffer(5), Point(c[0] + 9, c[1] - 19).buffer(9)]
    R.exit_(s, 'cistern_in', 'cistern_01', (g[0] + 2.6, g[1] + 2.6), '얼음 갇힌 저수조', need='q_m11', say='문이 물째 얼어 한 덩이다', hint='발굴꾼들과 관로의 온기를 돌려야 한다')
    mark(s, 'cistern_gate', (c[0] - 8, c[1] - 8), '저수조 들머리', r=12.0)
    mark(s, 'big_footprint', (c[0] + 7, c[1] - 6), '큰 발자국')
    s.lamp('j_lamp_cold', (c[0] + 16, c[1] + 14), '성에 낀 관로')
    s.find('j_stele_cold', 'stele', (c[0] - 11, c[1] + 5), '물 당번의 셈', '물 당번의 셈 탁본', '「들어간 물 백. 나온 물 백.」이 이어지다가 「나온 물 육십」, 「나온 물 없음」. 당번 이름은 그 뒤로도 같다.', yaw=45, look='stele_ledger')
    R.pack(s, 'j_elite_cold', (720, 860), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='얼어붙은 배낭')
    R.pack(s, 'j_elite_cold2', (1120, 1140), 'elite_chest', '정예 무리', look='cart_pile', cache_name='온돌을 싣던 수레')
    R.pack(s, 'j_altar_cold', (1100, 800), 'rune_altar', '룬 제단')


def names(s):
    c = C['j_quiet']
    for i in range(5):                                   # 나팔이 반원으로 둘러선다: 가운데 서면 모두가 부른다
        a = math.radians(150 + i * 37)
        p = (c[0] + math.cos(a) * 19, c[1] + math.sin(a) * 19)
        if all(LineString(q).distance(Point(p)) > w / 2 + 2 for q, w, _, _ in s.roads.values()):
            put(s, 'cg_horn', p, 45, .9, 4.4)
    mark(s, 'calling_hall', c, '빈 이름의 홀', r=16.0)
    mark(s, 'answering_horn', (c[0] - 11, c[1] - 11), '대답하는 나팔')
    s.lamp('j_lamp_quiet', (c[0] + 16, c[1] + 15), '빈 이름의 홀')
    s.find('j_stele_quiet', 'stele', (c[0] + 6, c[1] - 11), '지워진 명단', '지워진 명단 탁본', '한 줄에 이름 하나. 줄마다 끝에 「대답 없음」을 새겼고, 이름을 지운 자리에도 새겼다.', yaw=45, look='stele_ledger')
    t = C['j_tomb']
    g = (t[0] - 17, t[1] - 17)
    put(s, 'kp_shallow', (g[0] + 9, g[1] + 9), 0, None, 0)
    put(s, 'gl_fortgate', g, 45, None, 0)
    s.solid.append(LineString([(g[0] - 7, g[1] + 5), (g[0] + 5, g[1] - 7)]).buffer(2.6))
    s.taken.append(Point(g).buffer(11))
    s.puts([('ms_tomb', -20, 4, 45, 1.2, 1.2), ('ms_tomb', -17, 7, 45, 1.2, 1.2), ('ms_names', 5, -20, 45, 1.8, 3.0)], t)
    s.taken.append(Point(t[0] - 18, t[1] + 5).buffer(4))
    R.exit_(s, 'tomb_in', 'tomb_01', (g[0] + 4.4, g[1] + 4.4), '무너진 왕실 묘역', need='cog_lift', say='돌문을 끌어올리는 사슬이 늘어져 있다. 끌어 줄 힘이 없다', hint='공장이나 저수조에서 승강 장치의 힘을 되찾아야 한다')
    mark(s, 'tomb_gate', (t[0] - 8, t[1] - 8), '묘역 문앞', r=14.0)
    mark(s, 'other_sky', (t[0] + 8, t[1] - 8), '갈라진 바닥 틈')
    s.lamp('j_lamp_tomb', (t[0] + 15, t[1] + 14), '묘역 문앞')
    s.find('j_stele_tomb', 'stele', (t[0] - 12, t[1] + 1), '문밖의 비', '문밖의 비 탁본', '「들어온 백성 만이천. 나간 백성 없음.」 정 자국이 아직 희다.', yaw=45, look='stele_ledger')
    R.pack(s, 'j_elite_quiet', (1420, 1100), 'elite_chest', '정예 무리', look='traveler_pack', cache_name='이름을 듣던 이의 짐')
    R.pack(s, 'j_elite_tomb', (1580, 720), 'elite_chest', '정예 무리', look='cart_pile', cache_name='묘역으로 가던 수레')
    R.pack(s, 'j_altar_tomb', (1860, 1140), 'rune_altar', '룬 제단')


LAY = dict(zip(IDS, (camp, line, foundry, lift, cold, names)))
LAND = T.Land('고대 룬 기관 홀', 'j_', IDS, ZONES, WAYS, BOUNDS, SPAWN, ABOUT, SCENES, LAY, 1000, [], 'cog',
              cover=lambda z: '', low=('cg_low', 'curb_stones', 'cg_low', 'curb_stones'), side0=(3, 2, 2, 1), open_={'j_camp': 42, 'j_chain': 46, 'j_lift': 40},
              road='cogway', litter=LITTER, grain=(4, 2, .78, .03), bare=tuple(ZONES), theme='under')
LAND.join_links()

if __name__ == '__main__':
    # 이 지역만 다시 짓기: python3 tools/maps/cog_maps.py [장…]  (끝엔 build_maps.py 전체를 돌릴 것)
    import remake
    remake.land('cog_maps')
