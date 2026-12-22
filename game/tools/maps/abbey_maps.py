"""꺼진 등불 수도원(g1.3.178) — 안팎이 한 지도인 첫 지상 던전, 1막 메인 「마지막 등불지기」의 무대.

기준: claude/지상-던전-기준서-v1.md 4장. 성훈 님 12-22 10:27 「내부와 외부를 돌아다닐 수 있는 지상 던전」,
10:38 「맵도 너무 좁고 각 던전들도 너무 크기도 작고 재미가 없어」 → 기준서 평면을 약 2.5배로 넓히고 곁길 넷을 더했다.
  monastery_01 = 1층(마당·건물·바깥길이 한 지도) · monastery_02 = 등탑 위 · monastery_03 = 재 저장고(아래)

좌표는 화면 기준 (u 오른쪽, v 위)로 적고 q()가 지도 좌표로 돌린다(카메라 yaw 45°):
  x = (u - v)/√2, y = -(u + v)/√2.   소품 yaw: Y(0) = 앞면이 화면 아래(카메라)를 봄 · 긴 축은 화면 가로, Y(90) = 긴 축이 화면 세로.
건물 안 바닥에는 bld=건물 id를 붙인다 → 화면(HallView)이 같은 bld의 합을 따라 벽과 지붕을 세운다. 이음(문턱)도 bld를 가지며,
이음이 다른 걷는 곳으로 파고든 끝에는 벽이 서지 않아 문 자리가 된다.
시대 양식: 모서리를 깎은 여덟모 홀·둥근 홀·고리 회랑, 계단식 고리 지붕, 등탑. 뾰족 아치·성탑·십자 평면·문장은 쓰지 않는다."""
import math

S = math.sqrt(0.5)


def build(B):
    """B = build_maps 모듈(모양·소품 도우미를 그대로 쓴다). 지도 셋을 돌려준다."""
    return [_ground(B), _tower(B), _store(B)]


def q(u, v): return (round((u - v) * S, 2), round(-(u + v) * S, 2))
def Y(deg=0.0): return (45 + deg) % 360


class Kit:
    """화면 좌표로 모양·소품을 놓는 얇은 도우미."""
    def __init__(self, B):
        self.B = B; self.A, self.X, self.P, self.M, self.D = [], [], [], [], []

    # 걷는 곳
    def disc(self, id, c, r, look, r0=None, **kw):
        a = self.B.circle(q(*c), r, look, id=id, **kw)
        if r0: a['r0'] = r0
        self.A.append(a)

    def hall(self, id, c, w, h, look, cut=3.0, **kw):          # 모서리를 깎은 홀
        x, y = w / 2, h / 2; k = cut
        pts = [(-x + k, -y), (x - k, -y), (x, -y + k), (x, y - k), (x - k, y), (-x + k, y), (-x, y - k), (-x, -y + k)]
        self.A.append(self.B.poly([q(c[0] + a, c[1] + b) for a, b in pts], look, id=id, **kw))

    def way(self, id, pts, w, look, **kw): self.A.append(self.B.path([q(*p) for p in pts], w, look, id=id, **kw))
    def glade(self, id, c, r, look, ph, **kw): self.A.append(self.B.blob(q(*c), r, look, ph, id=id, **kw))

    def arc(self, id, c, r0, r1, a0, a1, look, **kw):          # 부채꼴 고리(도, 화면에서 반시계)
        n = max(8, int((a1 - a0) / 6)); t = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
        pts = [(c[0] + r1 * math.cos(a), c[1] + r1 * math.sin(a)) for a in t] + [(c[0] + r0 * math.cos(a), c[1] + r0 * math.sin(a)) for a in reversed(t)]
        self.A.append(self.B.poly([q(*p) for p in pts], look, id=id, **kw))

    # 막힌 것·소품
    def box(self, c, l, w, deg=0.0, h=1.0): self.X.append(self.B.rot_rect(q(*c), (-l / 2, l / 2), (-w / 2, w / 2), Y(deg), 'prop', h))
    def post(self, c, r, h=3.0): self.X.append(self.B.circle(q(*c), r, 'prop', h=h))
    def put(self, m, c, deg=0.0, **kw): self.P.append(self.B.prop(m, q(*c), Y(deg), **kw))

    def solid(self, m, c, l, w, deg=0.0, h=1.0, **kw):         # 모델 + 그 발자국 막힘
        self.put(m, c, deg, **kw); self.box(c, l, w, deg, h)

    def pillar(self, m, c, r, h=4.0, **kw): self.put(m, c, **kw); self.post(c, r, h)

    # 표식
    def mark(self, id, type, c, **kw): self.M.append(dict(id=id, type=type, at=list(q(*c)), **kw))
    def find(self, id, what, c, name='', title='', text='', deg=0.0, **kw): self.M.append(self.B.find(id, what, q(*c), name, title, text, Y(deg), **kw))

    def lamp(self, id, c, name):
        self.P.append(self.B.prop('rune_lamp', q(*c), Y(), r=0.45, h=2.6, lit=False, id=id))
        self.mark(id, 'lamp', c, r=2.8, name=name)

    def door(self, id, c, deg, w, kind, name, say, frm=None, need=None):
        """문. deg = 지나가는 방향(화면, 0 = 오른쪽 · 90 = 위). frm = 빗장이 있는 쪽 한 점."""
        a = math.radians(deg); p0, p1 = q(0, 0), q(math.cos(a), math.sin(a))
        d = dict(id=id, kind=kind, at=list(q(*c)), yaw=round(math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0])), 1), w=w, name=name, say=say)
        if frm: d['from'] = list(q(*frm))
        if need: d['need'] = need
        self.D.append(d)

    def person(self, body, anim, c, to, **kw): self.P.append(self.B.npc(body, anim, q(*c), q(*to), **kw))


OUT, IN = 'stone', 'hall'      # 바깥 포장 · 건물 안 바닥


# ================================================================ 1층
def _ground(B):
    k = Kit(B); E = lambda e: dict(edge=e); H = lambda b: dict(bld=b, edge='hall')
    # ------------------------------------------------ 바깥
    k.way('m_road', [(5, -134), (0, -118), (2, -106), (0, -95)], 7.0, 'road', **E('forest'))
    k.disc('m_court', (0, -73), 23.0, OUT, **E('ruin'))
    k.way('m_wall_path', [(-20, -80), (-35, -72), (-47, -56), (-48, -41)], 6.5, 'trail', **E('ruin'))
    k.way('m_grave_path', [(20, -79), (34, -69), (43, -52)], 6.5, 'trail', **E('forest'))
    k.glade('m_graves', (47, -36), 17.0, 'ash', 0.4, **E('forest'))
    k.disc('m_lamp_court', (0, 0), 19.7, IN, **E('hall'))
    k.glade('m_garden', (0, 53), 17.7, 'grass', 1.3, **E('ruin'))
    # 곁길 A 순례자 여관터 · B 순례 계단길과 야영터 · C 계단밭 · D 등불 언덕과 채석장
    k.glade('m_inn', (-27, -112), 12.5, 'yard', 0.9, **E('town'))
    k.way('m_inn_p', [(0, -112), (-18, -112)], 5.5, 'trail', **E('town'))
    k.way('m_inn_up', [(-30, -103), (-36, -90), (-33, -74)], 5.0, 'trail', **E('forest'))
    k.way('m_steps', [(73, -63.5), (66, -76), (44, -92), (22, -104), (2, -108)], 6.0, 'trail', **E('rocks'))
    k.glade('m_tents', (47, -92), 13.0, 'yard', 2.1, **E('forest'))
    k.glade('m_terrace', (-80, 13), 15.0, 'farm', 1.9, **E('farm'))
    k.way('m_terrace_p', [(-70, 21), (-64, 31), (-59, 35.4)], 4.5, 'trail', **E('farm'))
    k.way('m_hill', [(0, 66), (-8, 84), (6, 98)], 7.0, 'trail', **E('rocks'))
    k.glade('m_quarry', (17, 109), 16.0, OUT, 0.2, **E('rocks'))
    k.way('m_quarry_p', [(28, 101), (41, 88), (45, 74)], 5.0, 'trail', **E('rocks'))
    # ------------------------------------------------ 안(건물) · 이음도 그 건물에 붙는다
    k.hall('m_gate', (0, -38.5), 18, 17, IN, **H('gate'))
    k.way('m_gate_s', [(0, -53), (0, -44)], 4.6, IN, **H('gate'))
    k.way('m_gate_n', [(0, -32), (0, -25)], 4.4, IN, **H('gate'))
    k.disc('m_cloister', (0, 0), 27.5, IN, r0=21.0, **H('cloister'))
    for i, a in enumerate((45, 135, 225, 315)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        k.way('m_cl_%d' % i, [(16.8 * c, 16.8 * s), (23 * c, 23 * s)], 4.6, IN, **H('cloister'))
    k.hall('m_kitchen', (-48, -22), 23, 21, IN, **H('kitchen'))
    k.way('m_kitchen_s', [(-48, -42), (-48, -30)], 4.4, IN, **H('kitchen'))
    k.hall('m_refectory', (-45, 5), 21, 28.6, IN, **H('refectory'))
    k.way('m_ref_s', [(-49, -14), (-49, -6)], 4.2, IN, **H('refectory'))
    k.way('m_ref_e', [(-37, 4), (-25, 4)], 4.4, IN, **H('refectory'))
    k.hall('m_dorm', (-40, 38), 31, 21, IN, **H('dorm'))
    k.way('m_dorm_s', [(-47, 17), (-47, 30)], 4.2, IN, **H('dorm'))
    k.way('m_dorm_w', [(-61, 34.6), (-51, 37)], 4.2, IN, **H('dorm'))
    k.way('m_dorm_e', [(-27, 41), (-12, 46)], 4.2, IN, **H('dorm'))
    k.way('m_cl_n', [(0, 25), (0, 39)], 4.4, IN, **H('cloister'))
    k.disc('m_lamphall', (46, 51), 18.2, IN, **H('lamphall'))
    k.way('m_lamphall_n', [(45, 75), (46, 65)], 4.4, IN, **H('lamphall'))
    k.way('m_lamphall_w', [(13, 53), (31, 52)], 4.8, IN, **H('lamphall'))
    k.hall('m_script', (47, 8), 26, 31, IN, **H('script'))
    k.way('m_script_n', [(46, 36), (46, 21)], 4.2, IN, **H('script'))
    k.way('m_script_w', [(25, 5), (36, 5)], 4.4, IN, **H('script'))
    k.way('m_script_s', [(47, -23), (47, -5)], 4.6, IN, **H('script'))
    k.disc('m_ossuary', (78, -46), 11.5, IN, **H('ossuary'))
    k.way('m_oss_w', [(60, -41), (70, -44)], 4.2, IN, **H('ossuary'))
    k.way('m_oss_s', [(74, -62), (76, -52)], 4.2, IN, **H('ossuary'))
    k.hall('m_mill', (-81, -20), 21, 19, IN, **H('mill'))
    k.way('m_mill_e', [(-57, -22), (-73, -22)], 4.2, IN, **H('mill'))
    k.way('m_mill_n', [(-81, -14), (-80, 2)], 4.2, IN, **H('mill'))
    k.hall('m_abbot', (-31, 89), 21, 17, IN, **H('abbot'))
    k.way('m_abbot_e', [(-6, 85), (-23, 87)], 4.2, IN, **H('abbot'))

    # ------------------------------------------------ 문(반대쪽에서 여는 지름길 넷)
    BAR = '안쪽에서 빗장이 걸려 있다. 돌아서 들어갈 길을 찾자'
    k.door('gate', (0, -47.6), 90, 4.6, 'back', '정문 빗장을 풀었다', BAR, frm=(0, -40))
    k.door('garden', (0, 32.5), 90, 4.4, 'back', '뒤뜰 문을 열었다', '뒤뜰 쪽에서 빗장이 걸려 있다', frm=(0, 40))
    k.door('hallback', (46, 28.5), 90, 4.2, 'back', '홀 뒷문을 열었다', '큰 등불홀 쪽에서 빗장이 걸려 있다', frm=(46, 34))
    k.door('ossuary', (75, -57.3), 90, 4.2, 'back', '납골당 문을 열었다', '납골당 안쪽에서 빗장이 걸려 있다', frm=(77, -50))

    # ------------------------------------------------ 순례자 길 · 여관터 · 바깥뜰
    for c in ((8.5, -124), (-5.5, -114), (6.5, -101), (-5.0, -97)): k.pillar('ab_lamppost', c, 0.45)
    for m, c, d in (('ash_kneel', (3.4, -116), 0), ('ash_crawl', (-1.8, -104), 60), ('ash_huddle', (3.6, -109), 200), ('ash_kneel', (-15, -89), 30),
                    ('ash_lying_a', (12, -86), 80), ('ash_huddle', (17, -67), 300)): k.put(m, c, d, r=0.5, h=0.7)
    k.lamp('lamp_abbey_road', (-3.0, -121.0), '순례자 길')
    k.put('traveler_pack', (3.8, -121), 40, r=0.6, h=0.6)
    k.solid('cart_wreck', (-22, -105.5), 3.0, 2.0, 30, 1.2); k.put('laundry_line', (-31, -118), 10); k.put('fire_pit', (-26, -113), 0, w=1.6, r=0.7, h=0.4)
    k.put('crate', (-23.5, -114.5), 20, w=0.9, r=0.45, h=0.5); k.put('traveler_pack', (-28.5, -111.5), 300, r=0.5, h=0.6); k.put('barrel', (-35, -109), 0, w=0.7, r=0.4, h=0.9)
    k.solid('camp_tent', (-33, -114), 3.2, 3.0, 60, 2.3); k.put('sacks', (-20, -118), 0, r=0.6, h=0.8)
    k.pillar('town_well', (10, -79), 1.5, 2.0); k.put('field_dead', (-11, -66), 0); k.put('field_dead', (-11, -60.5), 0); k.put('garden_rows', (11, -62), 0)
    k.solid('camp_tent', (-15, -79), 3.2, 3.0, 30, 2.3); k.solid('camp_tent', (14.5, -72), 3.2, 3.0, 250, 2.3)
    for c in ((-6, -56), (6, -56), (-13, -88), (13, -88)): k.pillar('ab_lamppost', c, 0.45)
    k.put('rune_fountain', (0, -73), 0, r=1.5, h=1.0); k.put('dead_tree_b', (-18, -70), 0, w=3.2, r=0.4, h=5.0)
    # ------------------------------------------------ 담길 · 재 묘지 · 납골당 · 계단길
    for c, d in (((-33, -67.6), 40), ((-43.6, -54), 60)): k.put('rubble_b', c, d)
    k.solid('ruin_beam', (-39.5, -68.5), 3.4, 0.5, 30, 0.6)
    for i, c in enumerate([(39, -44), (43, -40), (39, -35), (44, -31), (40, -27), (53, -45), (57, -39), (54, -33), (58, -30), (52, -27)]):
        k.put('grave_mound', c, 90, r=0.7, h=0.5); k.put('grave_marker', (c[0], c[1] + 1.1), 0, r=0.25, h=1.1)
    k.pillar('statue_buried', (48.5, -47.5), 1.3); k.put('crypt_candles', (47, -31), 0); k.put('dead_tree_a', (61, -46), 0, w=3.4, r=0.4, h=5.0)
    for a in range(0, 360, 45):
        if a in (180, 270): continue
        k.solid('ab_urnrack', (78 + 9.6 * math.cos(math.radians(a)), -46 + 9.6 * math.sin(math.radians(a))), 3.4, 1.0, a - 90, 2.0)
    k.solid('sarcophagus', (78, -46), 2.6, 1.3, 90, 1.0)
    for c in ((66, -70), (52, -84), (30, -98)): k.pillar('ab_lamppost', c, 0.45)
    k.solid('camp_tent', (42, -88), 3.2, 3.0, 20, 2.3); k.solid('camp_tent', (54, -90), 3.2, 3.0, 290, 2.3); k.put('fire_pit', (48, -94), 0, w=1.6, r=0.7, h=0.4)
    k.put('crate', (50.4, -95.6), 40, w=0.9, r=0.45, h=0.5); k.put('traveler_pack', (44, -98), 200, r=0.6, h=0.6); k.put('sacks', (55, -97), 80, r=0.6, h=0.8)

    # ------------------------------------------------ 문간채 · 곳간과 부엌 · 식당 · 침소
    for x in (-5.6, 5.6): k.pillar('ab_pillar', (x, -38.5), 0.6); k.solid('ab_slab', (x * 1.25, -44), 1.8, 0.5, 0, 0.5)
    k.put('weapon_rack', (-7.4, -34), 0, r=0.6, h=1.6); k.put('crypt_candles', (7, -34), 0)
    k.solid('ab_hearth', (-44, -14.2), 4.6, 1.8, 0, 2.4); k.solid('ab_table', (-44, -20.5), 5.8, 1.9, 0, 0.9)
    for c, m in (((-56.5, -16), 'sacks'), ((-54.5, -14.5), 'barrel'), ((-39.5, -29), 'crate'), ((-41.3, -29.6), 'barrel'), ((-39.8, -26.6), 'sacks')):
        k.put(m, c, 20, r=0.6, h=1.0, **({'w': 0.8} if m != 'sacks' else {}))
    k.pillar('ab_pillar', (-52, -20.5), 0.6)
    for x in (-49.5, -41.0):
        for y in (-0.5, 11.5): k.solid('ab_table', (x, y), 5.8, 1.9, 90, 0.9)
    for y in (-4, 5.5, 14.5): k.pillar('ab_pillar', (-45.2, y), 0.55)
    k.solid('ab_lectern', (-52.8, 5.5), 1.4, 1.2, 270, 1.3); k.put('crypt_candles', (-37, 15.5), 0); k.put('ash_kneel', (-43.6, 8.4), 90, r=0.5, h=0.7)
    for i, x in enumerate((-51.5, -44.5, -37.5, -30.5)):
        k.solid('ab_partition', (x, 44.0), 6.4, 0.5, 90, 2.0); k.solid('ab_bed', (x + 2.0, 45.8), 1.1, 2.2, 0, 0.6)
        if i != 0: k.solid('ab_partition', (x, 31.4), 5.0, 0.5, 90, 2.0); k.solid('ab_bed', (x + 2.0, 30.2), 1.1, 2.2, 180, 0.6)
    k.put('crypt_candles', (-41, 38), 0); k.put('ash_lying_b', (-34, 37.4), 20, r=0.5, h=0.35)
    # ------------------------------------------------ 회랑 · 등불 뜰
    for i in range(24):
        a = math.radians(7.5 + 15 * i)
        if i % 2 == 0 and (i // 2) % 3 != 1: k.put('ab_niche', (26.7 * math.cos(a), 26.7 * math.sin(a)), math.degrees(a) - 90, r=0.45, h=1.6)
    k.put('ab_lamptower', (0, 0), fire=[16.2, 0.9, 2.6, 3.0, 30.0], fire_flag='abbey_beacon'); k.post((0, 0), 5.0, 18.0)
    for a in range(0, 360, 45):
        k.pillar('ab_lamppost', (13.6 * math.cos(math.radians(a)), 13.6 * math.sin(math.radians(a))), 0.45)
    # ------------------------------------------------ 뒤뜰 약초밭 · 언덕길 · 원장의 집 · 채석장
    for c in ((-8, 46), (-8, 60), (8, 45.5), (8, 62)): k.put('garden_rows', c, 0)
    k.put('glow_shrooms', (-13, 56), 0); k.put('glow_shrooms', (11, 58), 90); k.pillar('camp_well', (0, 60), 1.3, 1.6); k.put('dead_tree_c', (13.4, 47), 0, w=3.0, r=0.4, h=5.0)
    k.lamp('lamp_abbey_garden', (-4, 53), '뒤뜰 약초밭')
    for c in ((-8, 74), (-11.6, 86), (0, 95)): k.pillar('ab_lamppost', c, 0.45)
    k.solid('ab_desk', (-34, 94.4), 2.8, 1.3, 0, 1.0); k.solid('ab_bed', (-39, 91), 1.1, 2.2, 0, 0.6); k.solid('ab_shelf', (-27, 95.8), 3.4, 0.8, 0, 2.2)
    k.put('crypt_candles', (-31.6, 94.2), 0); k.solid('ab_table', (-32, 85.6), 5.8, 1.9, 0, 0.9)
    for c, d in (((10, 117), 20), ((22, 119), 330), ((28, 111), 70), ((6, 107), 110)): k.solid('ab_slab', c, 3.2, 1.6, d, 1.4)
    k.put('scaffold', (17, 122), 0, r=1.4, h=3.0); k.put('mine_cart', (24, 104), 60, r=0.9, h=1.0); k.put('ore_pile', (12, 100), 0, r=0.9, h=0.8)
    # ------------------------------------------------ 큰 등불홀 · 각인실
    for i in range(8):
        a = math.radians(22.5 + 45 * i); k.pillar('ab_pillar', (46 + 11.5 * math.cos(a), 51 + 11.5 * math.sin(a)), 0.65)
    k.pillar('ab_beacon', (46, 51), 2.4, 3.0, w=4.4, fire=[1.5, 0.35, 1.3, 2.6, 15.0])   # 마지막 불씨 하나가 여기 남아 있다
    for a in (30, 90, 150, 330):
        k.solid('ab_urnrack', (46 + 16.2 * math.cos(math.radians(a)), 51 + 16.2 * math.sin(math.radians(a))), 3.4, 1.0, a - 90, 2.0)
    for x in (40.5, 53.5):
        for y in (1.5, 8, 14.5): k.solid('ab_desk', (x, y), 2.8, 1.3, 0, 1.0)
    for y in (0, 11.5): k.pillar('ab_pillar', (47, y), 0.6)
    k.solid('ab_shelf', (58.6, 12), 3.4, 0.8, 270, 2.2); k.solid('ab_shelf', (58.6, 4), 3.4, 0.8, 270, 2.2); k.solid('ab_slab', (54, 20), 3.2, 1.6, 15, 1.4)
    k.put('crypt_candles', (43, 20.5), 0)
    # ------------------------------------------------ 방앗간과 양조장 · 계단밭
    k.pillar('ab_mill', (-84, -20), 2.3, 2.0)
    for c in ((-88.6, -26), (-86.8, -27), (-75, -14), (-73.4, -15.4)): k.put('barrel', c, 0, w=1.0, r=0.55, h=1.1)
    k.put('sacks', (-88.6, -14), 40, r=0.6, h=0.8); k.pillar('ab_pillar', (-76.6, -19.4), 0.6)
    for c in ((-84, 8), (-84, 14), (-76, 17)): k.put('field_dead', c, 0)
    k.put('hay_rot', (-89, 18), 40, r=0.9, h=1.2); k.put('dead_tree_a', (-72, 8), 0, w=3.2, r=0.4, h=5.0)

    # ------------------------------------------------ 표식: 층 이동 · 보상 · 탐험
    k.mark('back', 'exit', (5.4, -132.0), to='field_01', r=2.0, arrive=[153.6, -40.6], name='잿빛 들판으로')
    k.mark('up_tower', 'exit', (0, -6.6), to='monastery_02', r=1.8, keep=True, arrive=list(q(5, -9.2)), need='abbey_boss',
           say='등탑 문이 재로 막혀 있다. 이 뜰의 주인이 아직 등불을 지키고 있다', name='등탑 위로')
    k.mark('down_store', 'exit', (-56.4, -26.6), to='monastery_03', r=1.7, keep=True, arrive=list(q(-41, 0)), look='slope', name='재 저장고로')
    k.mark('mb_boss', 'reward', (0, 11.5), reward='boss', name='마지막 등불지기 오르엔', need='abbey_ember', flag='abbey_boss')
    k.mark('mb_named', 'reward', (46, 60), reward='named', name='불씨를 지키는 자', flag='abbey_ember')
    k.mark('mb_ossuary', 'reward', (84, -40.5), reward='elite_chest', name='정예 무리 · 납골당', look='coffin', cache_name='이름 없는 석관')
    k.mark('mb_mill', 'reward', (-79, -26.5), reward='elite_chest', name='정예 무리 · 양조장', look='traveler_pack', cache_name='양조장에 숨긴 짐')
    k.mark('mb_altar', 'reward', (17, 109), reward='rune_altar', name='채석장 룬 제단')
    T = k.find
    T('m_pilgrim_cage', 'cage', (-37.6, -3.4), '재로 짠 우리', text='풀려난 순례자가 정문 쪽으로 비틀거리며 떠났다')
    k.person('npc_hood', 'sit_idle', (-37.6, -3.3), (-45, 5), until='m_pilgrim_cage', name='갇힌 순례자 마렐',
             lines=['…사람인가. 등불지기가 아니라.', '원장님은 우리를 태우려 했소. 등불에.'])
    T('m_inn_rem', 'remains', (-28, -117), '여관 주인의 자리', '여관 주인의 자리',
      '숙박부가 무릎에 펼쳐져 있다. 마지막 장에 이름 서른둘. 그 옆 칸은 「떠난 날」인데 하나도 채워지지 않았다.', 30)
    T('m_well_rem', 'remains', (-17, -62), '물을 긷던 수도자', '물을 긷던 수도자',
      '두레박 줄을 놓지 않은 채 굳었다. 손등에 새긴 작은 룬 자리가 비어 있다. 누군가 조심스럽게 떼어 낸 자국이다.', 80)
    T('m_grave_stele', 'stele', (51, -39), '등불 없는 묘비', '등불 없는 묘비 탁본',
      '「여기 누운 이는 제 몫의 룬을 등불에 바쳤다. 그래서 무덤에 등불을 켜지 못한다.」 같은 글이 새겨진 돌이 열 개다.')
    T('m_tent_rem', 'remains', (41, -95), '돌아선 순례자', '돌아선 순례자',
      '짐은 수도원 반대쪽을 향해 꾸려져 있다. 쪽지 한 장. 「불빛이 꺼졌는데 안에서 노래가 들린다. 나는 들어가지 않겠다.」', 200)
    T('m_mill_stele', 'stele', (-89.6, -20), '맷돌에 새긴 규칙', '맷돌에 새긴 규칙 탁본',
      '「곡식이 떨어지면 등불부터 줄이지 말고 밥부터 줄일 것.」 아래 줄은 나중에 덧새겼다. 「밥이 떨어지면 룬을 줄일 것.」')
    T('m_dorm_rem', 'remains', (-41.4, 43.6), '어린 수도자의 자리', '어린 수도자의 일기',
      '「오늘은 세빈 형제 차례였다. 아프지 않다고 했다. 다녀온 뒤로 그는 추워한다. 내일은 내 차례다. 등불이 조금 밝아졌다.」')
    T('m_script_cache', 'cache', (57, -4.4), '룬 공구함', look='rune_case', deg=270)
    T('m_script_stele', 'stele', (36.6, 18.5), '각인실 명판', '각인실 명판 탁본',
      '「떼어 낸 룬은 한 사람에 하나를 넘기지 않는다.」 숫자 「하나」 위에 줄이 그어지고, 셋까지 고쳐 쓴 자국이 있다.', 60)
    T('m_abbot_rem', 'remains', (-36, 92.4), '원장의 책상', '원장 오르엔의 일기',
      '「빛이 줄어든다. 형제들이 스스로 손을 내밀었다고 적어 둔다. 사실이 아니다. 내가 물었고, 아무도 싫다고 말하지 못했다.」')
    T('m_quarry_rub', 'rubble', (25, 116), '무너진 돌 더미', deg=20)
    T('m_quarry_hid', 'remains', (25, 116), '돌 밑의 석공', '돌 밑의 석공',
      '정을 쥔 채 깔렸다. 깎던 돌에는 룬이 반쯤 새겨져 있다. 등불에 끼울 새 룬, 사람에게서 떼지 않아도 되는 룬을 만들려던 것이다.', 20, hidden_by='m_quarry_rub')
    T('m_terrace_rem', 'remains', (-88, 9), '밭을 지키던 사람', '밭을 지키던 사람',
      '허수아비인 줄 알았던 것은 사람이었다. 마지막까지 까마귀를 쫓았다. 거둘 것은 이미 없었는데도.', 120)

    zones = [
        dict(id='m0', name='순례자 길', areas=['m_road']),
        dict(id='m1', name='바깥뜰', areas=['m_court', 'm_gate_s'], packs=5, gap=13),
        dict(id='m2', name='무너진 담길', areas=['m_wall_path', 'm_inn_up'], packs=3, gap=16),
        dict(id='m3', name='재 묘지', areas=['m_graves', 'm_grave_path'], packs=5, gap=13),
        dict(id='m4', name='문간채', areas=['m_gate', 'm_gate_n'], packs=1, gap=12),
        dict(id='m5', name='곳간과 부엌', areas=['m_kitchen', 'm_kitchen_s'], packs=2, gap=12, safe=7),
        dict(id='m6', name='식당', areas=['m_refectory', 'm_ref_s', 'm_ref_e'], packs=4, gap=11),
        dict(id='m7', name='침소', areas=['m_dorm', 'm_dorm_s', 'm_dorm_w', 'm_dorm_e'], packs=4, gap=11),
        dict(id='m8', name='고리 회랑', areas=['m_cloister', 'm_cl_0', 'm_cl_1', 'm_cl_2', 'm_cl_3', 'm_cl_n'], packs=6, gap=13, safe=8),
        dict(id='m9', name='등불 뜰', areas=['m_lamp_court'], packs=2, gap=20, safe=8),
        dict(id='m10', name='각인실', areas=['m_script', 'm_script_n', 'm_script_w', 'm_script_s'], packs=5, gap=11),
        dict(id='m11', name='뒤뜰 약초밭', areas=['m_garden'], packs=1, gap=16),
        dict(id='m12', name='큰 등불홀', areas=['m_lamphall', 'm_lamphall_w', 'm_lamphall_n'], packs=4, gap=12),
        dict(id='m13', name='납골당', areas=['m_ossuary', 'm_oss_w', 'm_oss_s'], packs=1, gap=11),
        dict(id='m14', name='무너진 순례 계단', areas=['m_steps', 'm_tents'], packs=6, gap=15),
        dict(id='m15', name='방앗간과 양조장', areas=['m_mill', 'm_mill_e', 'm_mill_n'], packs=2, gap=11),
        dict(id='m16', name='계단밭', areas=['m_terrace', 'm_terrace_p'], packs=4, gap=14),
        dict(id='m17', name='순례자 여관터', areas=['m_inn', 'm_inn_p'], packs=2, gap=14),
        dict(id='m18', name='등불 언덕', areas=['m_hill', 'm_quarry', 'm_quarry_p'], packs=6, gap=15),
        dict(id='m19', name='원장의 집', areas=['m_abbot', 'm_abbot_e'], packs=2, gap=11)]
    for z in zones[1:]: z['faction'] = 'abbey'
    cover = {'m0': 'grass', 'm1': 'grass', 'm2': 'grass', 'm3': 'grass', 'm11': 'moss', 'm14': 'grass', 'm16': 'grass', 'm17': 'grass', 'm18': 'gravel'}
    of = {a: z['id'] for z in zones for a in z['areas']}
    for a in k.A:
        if of[a['id']] in cover and 'bld' not in a: a['cover'] = cover[of[a['id']]]
    return dict(_note='지상 던전 1층(안팎이 한 지도). abbey_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='monastery_01', name='꺼진 등불 수도원', kind='field', spawn=list(q(4.0, -125.5)), theme='abbey', dark=False,
                faction='abbey', boss_name='마지막 등불지기 오르엔', depth='지상',
                about='등탑 하나로 순례자의 밤을 지키던 수도원. 등불이 꺼진 뒤 수도자들은 재가 되어서도 제자리를 지킨다.',
                buildings=[
                    dict(id='gate', name='문간채', h=4.4, tier=0.8), dict(id='cloister', name='고리 회랑', h=3.7, tier=0.55, style='arcade'),
                    dict(id='kitchen', name='곳간과 부엌', h=4.1, tier=0.8), dict(id='refectory', name='식당', h=4.6, tier=0.9),
                    dict(id='dorm', name='침소', h=4.2, tier=0.8), dict(id='lamphall', name='큰 등불홀', h=5.4, tier=1.1, holes=[list(q(46, 51)) + [4.2]]),
                    dict(id='script', name='각인실', h=4.8, tier=0.9), dict(id='ossuary', name='납골당', h=3.8, tier=0.8),
                    dict(id='mill', name='방앗간과 양조장', h=4.0, tier=0.7), dict(id='abbot', name='원장의 집', h=4.0, tier=0.8)],
                doors=k.D, areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)


# ================================================================ 등탑 위
def _tower(B):
    k = Kit(B); W = dict(bld='tower', edge='hall')
    k.disc('t_stair', (0, 0), 13.5, IN, r0=7.0, **W)
    k.arc('t_rail', (0, 0), 15.4, 21.5, -40, 220, OUT, **W)
    for i, a in enumerate((-28, 208)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); k.way('t_out%d' % i, [(11.5 * c, 11.5 * s), (17.5 * c, 17.5 * s)], 4.4, IN, **W)
    k.way('t_bridge', [(0, 19), (0, 35)], 5.0, OUT, **W)
    k.disc('t_top', (0, 46), 14.0, OUT, **W)
    k.way('t_broken', [(-15, 11), (-33, 25)], 4.2, OUT, **W)
    k.disc('t_spur', (-39, 30), 8.5, OUT, **W)
    k.put('ab_beacon', (0, 46), w=5.6, fire=[1.9, 0.75, 2.6, 4.0, 26.0], fire_flag='abbey_beacon')
    for a in (30, 90, 150, 210, 330): k.pillar('ab_lamppost', (11.6 * math.cos(math.radians(a)), 46 + 11.6 * math.sin(math.radians(a))), 0.45)
    for a in (0, 60, 120, 180, 240, 300): k.pillar('ab_pillar', (8.0 * math.cos(math.radians(a)), 8.0 * math.sin(math.radians(a))), 0.55)
    k.put('ash_kneel', (3.5, 51), 0, r=0.5, h=0.7); k.put('ash_kneel', (-4.5, 50.6), 0, r=0.5, h=0.7); k.put('traveler_pack', (-43, 33), 100, r=0.6, h=0.6)
    k.mark('back', 'exit', (-4.6, -11.2), to='monastery_01', r=1.6, keep=True, arrive=list(q(0, -10.4)), look='slope', name='등불 뜰로 내려가는 계단')
    k.mark('leap', 'exit', (10.6, 53.0), to='monastery_01', r=1.5, keep=True, drop=True, arrive=list(q(0, -11.5)), need='abbey_beacon',
           say='아직 내려갈 때가 아니다. 큰 등불이 꺼져 있다', name='등불 뜰로 뛰어내리기')
    k.find('t_beacon', 'beacon', (0, 46), '꺼진 큰 등불', '다시 켜진 큰 등불',
           '불씨가 심지에 옮겨붙자 등불이 천천히 숨을 쉰다. 뜰에 굳어 있던 재 형상들의 어깨가, 아주 조금 내려앉는다.', flag='abbey_beacon', need='abbey_ember',
           say='옮겨 붙일 불씨가 없다')
    k.find('t_view', 'stele', (16.6, 9.4), '난간의 방향 표석', '난간의 방향 표석 탁본',
           '「서쪽, 잿불. 동쪽, 늦불. 이 등불이 보이는 곳까지가 우리가 지키는 밤이다.」', 300)
    k.find('t_spur_rem', 'remains', (-41, 27), '다리를 놓던 사람', '다리를 놓던 사람',
           '끊긴 다리 끝에서 저편을 보고 있다. 이 길은 원래 어디로 이어졌을까. 안개 속에 기둥 그림자 하나가 아직 서 있다.', 60)
    zones = [dict(id='t1', name='나선 계단방', areas=['t_stair', 't_out0', 't_out1'], packs=2, gap=12, safe=7),
             dict(id='t2', name='바깥 난간', areas=['t_rail', 't_bridge'], packs=4, gap=12, safe=7),
             dict(id='t3', name='끊긴 다리', areas=['t_broken', 't_spur'], packs=1, gap=12),
             dict(id='t4', name='꼭대기 등불실', areas=['t_top'], packs=2, gap=12, safe=6)]
    return dict(_note='지상 던전 등탑 위. abbey_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='monastery_02', name='꺼진 등불 수도원 · 등탑', kind='dungeon', spawn=list(q(5, -9.2)), theme='tower', dark=False, faction='abbey',
                boss_name='', depth='지상', about='수도원 지붕들 위로 솟은 등탑. 꼭대기에 꺼진 큰 등불이 있다.',
                buildings=[dict(id='tower', name='등탑', h=1.0, style='parapet')], areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)


# ================================================================ 재 저장고
def _store(B):
    k = Kit(B); L = 'hall'; W = dict(bld='store', edge='hall')
    k.hall('s_entry', (-40, 0), 16, 14, L, **W); k.hall('s_urns', (-10, 2), 30, 22, L, **W); k.hall('s_mix', (-10, -26), 20, 16, L, **W)
    k.hall('s_granary', (-40, 26), 18, 16, L, **W); k.hall('s_ledger', (18, 24), 18, 14, L, **W); k.disc('s_well', (35, -12), 9.5, L, **W)
    for i, (p, w) in enumerate([([(-34, 0), (-23, 1)], 4.4), ([(-10, -7), (-10, -20)], 4.2), ([(-2, -27), (14, -26), (30, -16)], 4.4),
                                ([(3, -2), (18, -6), (28, -11)], 4.4), ([(3, 9), (12, 19)], 4.2), ([(11, 28), (-6, 33), (-33, 27)], 4.2), ([(-40, 20), (-40, 5)], 4.2)]):
        k.way('s_p%d' % i, p, w, L, **W)
    k.door('granary', (-40, 12.6), 90, 4.2, 'back', '곳간 문을 열었다', '곳간 안쪽에서 막혀 있다', frm=(-40, 20))
    for x in (-19, -12, -5, 1):
        for y in (-3, 7): k.solid('ab_urnrack', (x, y), 3.4, 1.0, 90, 2.0)
    for c in ((-22, 10), (-16, 11), (2, -7), (-20, -7)): k.put('ab_urns', c, 0, r=0.8, h=0.9)
    k.solid('ab_table', (-10, -27), 5.8, 1.9, 0, 0.9); k.put('ab_urns', (-17, -31), 0, r=0.8, h=0.9); k.put('ab_urns', (-3.5, -31), 40, r=0.8, h=0.9); k.solid('ab_hearth', (-13, -19.6), 4.6, 1.8, 0, 2.4)
    for c, m in (((-46, 30), 'sacks'), ((-44, 32), 'barrel'), ((-34, 32), 'crate'), ((-46, 23), 'crate'), ((-45.6, 3.6), 'crate'), ((-34.6, -5), 'barrel')):
        k.put(m, c, 15, r=0.6, h=1.0, **({'w': 0.9} if m != 'sacks' else {}))
    for x in (13, 18, 23): k.solid('ab_shelf', (x, 29.6), 3.4, 0.8, 0, 2.2)
    k.solid('ab_desk', (19, 24), 2.8, 1.3, 0, 1.0); k.pillar('camp_well', (36, -11), 1.4, 1.4)
    for c in ((-41, -5.6), (-24, 5.4), (9, 3), (-10, -20.6), (24, 27), (30, -18), (-38, 32.6), (41, -7)): k.put('crypt_candles', c, 0)
    k.mark('back', 'exit', (-46, -2.4), to='monastery_01', r=1.6, keep=True, arrive=list(q(-52.0, -25.6)), look='slope', name='곳간으로 올라가기')
    k.mark('up_well', 'exit', (39.6, -16.0), to='monastery_01', r=1.6, keep=True, arrive=list(q(13.5, -80.5)), look='slope', name='우물로 올라가기')
    k.mark('sb_elite', 'reward', (-10, -30), reward='elite_chest', name='정예 무리 · 재 빚는 방', look='rune_case', cache_name='재 빚는 방의 궤')
    k.find('s_ledger_stele', 'stele', (18, 21.6), '등불 명부', '등불 명부 탁본',
           '「벼랑골 열둘. 돌다리 마을 서른하나. 늦불 넷.」 마을 이름마다 등불에 태운 룬의 수가 적혀 있다. 마지막 줄에는 마을 이름이 없다. 「우리 스물여섯.」',
           flag='abbey_register')
    k.find('s_urn_rem', 'remains', (-20.6, 2.6), '단지를 닦던 사람', '단지를 닦던 사람',
           '재 단지마다 이름을 새기던 끌이 부러져 있다. 새기지 못한 단지가 새긴 단지보다 많다.', 40)
    k.find('s_gran_rub', 'rubble', (-42, 28), '내려앉은 선반', deg=10)
    k.find('s_gran_hid', 'cache', (-42, 28), '곳간에 묻힌 궤짝', look='raider_crate', deg=10, hidden_by='s_gran_rub')
    zones = [dict(id='s1', name='저장고 현관', areas=['s_entry', 's_p0', 's_p6']), dict(id='s2', name='재 단지 방', areas=['s_urns', 's_p1', 's_p4'], packs=4, gap=11),
             dict(id='s3', name='재 빚는 방', areas=['s_mix', 's_p2'], packs=2, gap=11), dict(id='s4', name='봉인된 곳간', areas=['s_granary', 's_p5'], packs=3, gap=12),
             dict(id='s5', name='명부 방', areas=['s_ledger'], packs=1, gap=11), dict(id='s6', name='우물 밑', areas=['s_well', 's_p3'], packs=2, gap=11, safe=6)]
    return dict(_note='지상 던전 아래층. abbey_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='monastery_03', name='꺼진 등불 수도원 · 재 저장고', kind='dungeon', spawn=list(q(-41, 0)), theme='crypt', dark=False, faction='abbey',
                boss_name='', depth='지상 아래', about='떠난 이들의 재를 담아 두던 곳. 단지가 사람보다 많다.',
                buildings=[dict(id='store', name='재 저장고', h=4.2, style='cellar')], doors=k.D, areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)
