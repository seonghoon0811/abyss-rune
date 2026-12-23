"""무너진 외성 보루(g1.3.336) — 두 번째 지상 던전. 규칙은 하나, 「교대 나팔」(src/sim/watch.gd).

기준: 기획서 09 6장(고리 보루·약탈단과 수비대·위 마당·큰 홀·옥탑) + 기획서 19 「외성 보루 규칙과 칸」(교대 나팔·칸 12).
수도원과 다르게: 방을 이어 붙인 집이 아니라 **둥근 담 하나**다. 담이 두꺼워 그 속이 방이고(아래 지도), 담 위가 길이며(위 지도),
담 밑에 담을 움직이던 고대 기계가 있다(담 속). 세 지도의 한가운데와 각도가 같다 → 위에서 내려다본 마당이 아래 지도 그 자리다.
  bulwark_01 = 바깥 길·아래 마당·담 안 방 일곱 · bulwark_02 = 담 위 길·망루·위 마당·큰 홀 · bulwark_03 = 담 속 태엽 · bulwark_top = 드랄의 옥탑
좌표: (u 오른쪽, v 위) 화면 기준, 각도도 화면 기준(0 = 오른쪽, 90 = 위, 270 = 카메라 쪽). 옥탑만 빼고 자리·너비에 모두 S배를 곱한다
(성훈 님 12-22 「맵이 작다」 — 처음 그린 고리 지름 131m → 177m). 물건 크기는 그대로다."""
import math

from abbey_maps import Kit, q, Y

OUT, IN = 'stone', 'hall'
S = 1.35
R0, R1 = 50.5, 65.5            # 담 속 방의 안·바깥 반지름(S배 전)
R, RIN = 14.0, 8.0             # 옥탑
TOP_ARRIVE = (54.6, 90.0)      # 옥탑에서 담 위로 돌아올 자리(S배 전)

# 도면에 적은 쓰임새 이름 → 이미 있는 모델(이름, 너비 m · 0 = 원래 크기, 더 돌리는 각도)
LOOK = dict(post=('banner_pole', 0, 0), wagon=('merchant_wagon', 0, 0), wreck=('cart_wreck', 0, 0), panels=('bw_cover_a', 0, 0), slab=('bw_cover_c', 0, 0), winch=('scaffold', 0, 0),
            rib=('anc_rib', 6.0, 0), stall=('merchant_tent', 0, 0), kennel=('cage', 2.1, 0), pen=('cage', 3.2, 0), rack=('weapon_rack', 0, 0), partition=('ab_partition', 5.0, 90),
            deck=('ab_table', 4.2, 0), whet=('ab_desk', 0, 0), pipes=('great_conduit', 6.4, 0), files=('ab_shelf', 0, 0), deedbox=('ab_reliquary', 2.4, 0), barrier=('bw_cover_a', 0, 0),
            crenel=('bw_cover_b', 0, 0), beam=('ruin_beam', 9.0, 0), gear=('ab_mill', 3.6, 0), tank=('hd_copper', 7.6, 0), pillar=('ab_pillar', 0, 0), brazier=('ab_beacon', 4.6, 0), heart=('ab_mill', 8.4, 0))


def build(B): return [_ground(B), _wall(B), _inner(B), _top(B)]


def pol(a, r): return (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)))
def sq(c): return q(c[0] * S, c[1] * S)
def facing(c, to):                                               # c에서 to를 보는 지도 각도(도)
    a, b = sq(c), sq(to); return round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 1)
def big(c): return (c[0] * S, c[1] * S)


class Ring(Kit):
    """고리 보루용: 각도와 반지름으로 놓고, 받은 자리·너비에 S를 곱해 Kit에 넘긴다."""
    def disc(self, id, c, r, look, r0=None, **kw): super().disc(id, big(c), r * S, look, r0 and r0 * S, **kw)
    def hall(self, id, c, w, h, look, cut=3.0, **kw): super().hall(id, big(c), w * S, h * S, look, cut * S, **kw)
    def way(self, id, pts, w, look, **kw): super().way(id, [big(p) for p in pts], w * S, look, **kw)
    def glade(self, id, c, r, look, ph, **kw): super().glade(id, big(c), r * S, look, ph, **kw)
    def arc(self, id, c, r0, r1, a0, a1, look, **kw): super().arc(id, big(c), r0 * S, r1 * S, a0, a1, look, **kw)
    def post(self, c, r, h=3.0): super().post(big(c), r, h)
    def put(self, m, c, deg=0.0, **kw):
        if m in LOOK:
            m, w, t = LOOK[m]; deg += t
            if w: kw.setdefault('w', w)
        super().put(m, big(c), deg, **kw)
    def solid(self, m, c, *_, deg=0.0, **kw): self.put(m, c, deg, **kw)      # 막힘은 모델 발자국(data/footprints.json)이 정한다
    def mark(self, id, type, c, **kw): super().mark(id, type, big(c), **kw)
    def find(self, id, what, c, *a, **kw): super().find(id, what, big(c), *a, **kw)
    def person(self, body, anim, c, to, **kw): super().person(body, anim, big(c), big(to), **kw)
    def lamp(self, id, c, name):
        self.P.append(self.B.prop('rune_lamp', sq(c), Y(), r=0.45, h=2.6, lit=False, id=id)); self.mark(id, 'lamp', c, r=2.8, name=name)
    def door(self, id, c, deg, w, kind, name, say, frm=None, need=None): super().door(id, big(c), deg, w * S, kind, name, say, frm=frm and big(frm), need=need)

    def radial(self, id, a, r0, r1, w, look, **kw): self.way(id, [pol(a, r0), pol(a, r1)], w, look, **kw)
    def at(self, m, a, r, turn=0.0, **kw): self.put(m, pol(a, r), a - 90 + turn, **kw)      # 긴 축 = 담을 따라, 앞 = 가운데
    def gate(self, id, a, r, w, kind, name, say, frm_r=None, need=None):
        self.door(id, pol(a, r), a, w, kind, name, say, frm=pol(a, frm_r) if frm_r else None, need=need)
    def heap(self, c, deg=0):                                     # 땅에 박아 세운 방패(드랄의 문짝과 같은 판에서 룬 불만 뺀 것) 넷
        for i, (x, y, w) in enumerate(((0, 0, 1.5), (1.5, .5, 1.2), (-1.4, .8, 1.3), (.5, 1.7, 1.1))): self.put('bw_shield', (c[0] + x, c[1] + y), deg + (i * 67) % 50 - 25, w=w)
    def bunk(self, a, r, turn=0.0):                               # 침상 둘(머리를 담에 대고)
        for d in (-1.1, 1.1): self.put('ab_bed', pol(a + math.degrees(d / r / S), r), a - 90 + turn)
    def horn(self, id, c, a, name): self.find(id, 'horn', c, name, deg=a + 90)      # 사람이 불 수 있는 나팔. a = 나팔이 향한 쪽(화면 각도)
    def muster(self, id, c): self.mark(id, 'muster', c)          # 나팔을 불면 다음 조가 나오는 자리
    def wall(self, r, a0, a1, h, w=3.2):                          # 방과 방 사이를 메운 통담
        n = max(2, round((a1 - a0) / 6)); self.X.append(self.B.path([sq(pol(a0 + (a1 - a0) * i / n, r)) for i in range(n + 1)], w, 'rampart', h=h))


# ================================================================ 아래: 바깥 · 마당 · 담 안
def _ground(B):
    k = Ring(B); E = lambda e: dict(edge=e); H = lambda b: dict(bld=b, edge='hall')
    # ------------------------------------------------ 바깥 길과 터
    k.way('b_road', [(6, -134), (0, -120), (3, -104), (0, -90), (0, -76)], 8.0, 'road', **E('rocks'))
    k.disc('b_fore', (0, -84), 13.0, OUT, **E('ruin'))
    k.way('b_east', [(4, -100), (30, -96), (52, -84), (72, -66), (87, -42), (88, -18), (76, -13)], 6.5, 'trail', **E('rocks'))
    k.glade('b_yard', (74, -80), 14.5, 'dig', 0.7, **E('rocks'))
    k.way('b_west', [(-2, -112), (-30, -104), (-54, -86), (-46, -72), (-41, -61)], 6.0, 'trail', **E('rocks'))
    k.glade('b_scrap', (-66, -95), 15.0, 'dig', 2.0, **E('ruin'))
    k.way('b_moat', [(-58, -84), (-80, -58), (-92, -30), (-90, -4), (-76, 0)], 6.0, 'trail', **E('cliff'))
    k.glade('b_torn', (-100, 12), 14.0, OUT, 1.1, **E('ruin'))
    k.way('b_torn_p', [(-90, -8), (-97, 4)], 6.0, 'trail', **E('ruin'))
    k.glade('b_back', (26, 90), 14.0, 'farm', 0.3, **E('farm'))
    k.way('b_back_p', [pol(75, 72), (22, 82)], 5.0, 'trail', **E('farm'))
    # ------------------------------------------------ 아래 마당(가운데 심지 둘레를 도는 고리)
    k.disc('b_court', (0, 0), 46.5, 'dig', r0=19.5, **E('hall'))
    # ------------------------------------------------ 담 안: 고리를 자른 방 여섯
    G = dict(gate=(255, 285), stable=(212, 246), barrack=(158, 205), cistern=(102, 142), aid=(62, 90), armory=(-20, 24), deeds=(297, 333))
    for b, (a0, a1) in G.items(): k.arc('b_' + b, (0, 0), R0, R1, a0, a1, IN, **H(b))
    k.radial('b_gate_s', 270, 61, 73.5, 7.0, IN, **H('gate')); k.radial('b_gate_n', 270, 44, 55, 7.0, IN, **H('gate'))
    k.radial('b_stable_y', 230, 44, 55, 5.0, IN, **H('stable')); k.radial('b_stable_o', 236, 61, 72, 4.6, IN, **H('stable'))
    k.arc('b_link_w', (0, 0), 55.5, 60.5, 202, 215, IN, **H('barrack'))
    k.radial('b_barrack_y', 184, 44, 55, 6.0, IN, **H('barrack')); k.radial('b_barrack_o', 180, 61, 77, 5.0, IN, **H('barrack'))
    k.radial('b_cistern_y', 124, 44, 55, 5.0, IN, **H('cistern')); k.arc('b_link_n', (0, 0), 55.5, 60.5, 87, 105, IN, **H('cistern'))
    k.radial('b_aid_y', 78, 44, 55, 4.6, IN, **H('aid')); k.radial('b_aid_o', 75, 61, 74, 4.4, IN, **H('aid'))
    k.radial('b_armory_y', 4, 44, 55, 6.0, IN, **H('armory')); k.radial('b_armory_o', -10, 61, 79, 6.0, IN, **H('armory'))
    k.radial('b_deeds_y', 314, 44, 55, 4.8, IN, **H('deeds')); k.arc('b_link_e', (0, 0), 55.5, 60.5, 330, 343, IN, **H('deeds'))
    # ------------------------------------------------ 문: 나팔이 울리면 열리는 문 둘, 반대쪽에서 여는 문 셋
    SH = '교대 문이다. 나팔이 울려야 열린다'
    k.gate('w_barrack', 184, 48.2, 6.0, 'watch', '병영 교대 문이 열렸다', SH)
    k.gate('w_deeds', 314, 48.2, 4.8, 'watch', '문서고 교대 문이 열렸다', SH)
    k.gate('d_barrack', 180, 68, 5.0, 'back', '병영 바깥문을 열었다', '병영 안쪽에서 걸쇠가 걸려 있다', frm_r=60)
    k.gate('d_aid', 75, 68, 4.4, 'back', '구호소 뒷문을 열었다', '구호소 안쪽에서 막아 두었다', frm_r=60)
    k.door('d_stable', pol(208.5, 58), 118.5, 5.0, 'back', '마구간 쪽 문을 열었다', '병영 안쪽에서 걸쇠가 걸려 있다', frm=pol(204, 58))
    a = 336.5; k.door('d_deeds', pol(a, 58), a + 90, 5.0, 'back', '문서고 옆문을 열었다', '무기고 쪽에서 잠겨 있다', frm=pol(341, 58))

    # ------------------------------------------------ 가운데 심지(위 마당을 떠받친 덩어리)와 버팀벽
    k.post((0, 0), 17.6, 8.0); k.wall(16.2, 0, 360, 8.0, 4.4); k.put('anc_pylon', (0, 0), 0)
    # 방과 방 사이의 담(속이 꽉 찬 데): 안쪽·바깥쪽 두 줄
    for a0, a1 in ((25.5, 60.5), (143.5, 156.5), (247.5, 253.5), (286.5, 295.5)):
        k.wall(52.6, a0, a1, 6.6); k.wall(63.4, a0, a1, 7.4)
    for a0, a1 in ((91.5, 100.5), (206.5, 210.5), (334.5, 338.5)): k.wall(63.6, a0, a1, 7.2); k.wall(52.4, a0, a1, 6.4)
    for a in (22, 98, 146, 206, 252, 292, 345): k.at('ab_rib', a, 42.4)
    # ------------------------------------------------ 둑길 · 야적장 · 고철 무덤 · 뜯긴 담
    for c, d in (((8.4, -126), 10), ((-5.6, -116), 190), ((8.2, -106), 5)): k.put('post', c, d)
    k.lamp('lamp_bulwark_road', (-3.6, -122), '무너진 둑길')
    k.put('lv_wagon', (6.9, -112.5), 80); k.put('lv_wagon', (-6.0, -100), 95); k.put('lv_cases', (-9.6, -84), 80); k.put('lv_standard', (-5.2, -75.6), 0); k.put('lv_standard', (5.2, -75.6), 0)
    k.put('lv_torch', (-7.6, -78.4)); k.put('lv_torch', (6.4, -95)); k.put('lv_pale', (-7.4, -93.6), 190); k.put('lv_pale', (7.6, -93.2), 170)
    k.put('panels', (9.6, -86), 330); k.put('slab', (7.8, -76.8), 35)
    k.put('slab', (-10.4, -92), 110); k.heap((4.6, -91.4), 0)
    for c, d in (((66, -86), 20), ((80, -88), 160), ((82, -74), 60)): k.put('panels', c, d)
    k.put('winch', (74, -80), 40); k.put('wagon', (68, -74), 130); k.put('lv_tent', (85, -83), 280); k.put('lv_tent', (85, -77), 280); k.put('lv_torch', (79, -86)); k.put('lv_standard', (80, -79.6), 20)
    k.put('slab', (90, -30), 80); k.heap((84.6, -26), 40)
    for c, d in (((-72, -100), 10), ((-60, -102), 60), ((-74, -88), 120), ((-58, -92), 200), ((-66, -86), 330)): k.heap(c, d)
    k.put('rib', (-78, -94), 100); k.put('rib', (-62, -108), 10); k.put('slab', (-68, -94), 30)
    k.put('winch', (-101, 15), 300); k.put('rib', (-111, 10), 90); k.put('rib', (-104, 24), 10); k.put('panels', (-93, 20), 40)
    k.put('slab', (-94, -32), 95)
    for c in ((20, 92), (30, 96)): k.put('garden_rows', c, 0)
    k.put('camp_well', (32, 86)); k.put('field_dead', (20, 99), 0); k.put('rib', (37, 95), 290)

    # ------------------------------------------------ 아래 마당: 남 = 장, 동 = 뜯는 자리, 북 = 우물과 개집, 서 = 우리
    _levy_court(k)
    k.at('winch', -8, 38); k.at('panels', -20, 38); k.at('panels', 14, 41, 30)
    k.put('town_well', pol(66, 33)); k.heap(pol(84, 26), 84)
    k.at('pen', 172, 30); k.at('pen', 196, 32); k.at('panels', 218, 28, 40); k.heap(pol(236, 27), 236)
    for a in (60, 150, 240, 330): k.at('post', a, 23.0)
    k.horn('horn_court', pol(200, 24.5), 200, '마당 나팔'); k.horn('horn_gate', pol(284, 24.5), 284, '성문 나팔')

    # ------------------------------------------------ 담 안 방들
    # 아랫문: 끌어내다 만 문짝과 신호 등
    for s in (-1, 1): k.at('rack', 270 + s * 12.4, 60, 90 * s); k.pillar('pillar', pol(270 + s * 6.5, 58), 0.7)
    k.at('wagon', 262, 54.4, 90)
    # 마구간: 칸막이 사이로 민다
    for i, a in enumerate((217, 222, 227, 239)): k.at('partition', a, 62.4); k.put('hay_rot', pol(a + 2.4, 63.6), a, r=0.8, h=1.0)
    for a in (217, 241): k.pillar('pillar', pol(a, 56.2), 0.7)
    k.at('partition', 220, 53)
    # 병영: 층침상 두 줄, 교대표, 위로 가는 계단
    for a in (163, 169.5, 176, 190, 196.5): k.bunk(a, 63.8)
    for a in (166, 173, 194): k.bunk(a, 52.4, 180)
    for a in (162, 171, 188, 200): k.pillar('pillar', pol(a, 58), 0.7)
    k.at('rack', 201.4, 63.6); k.at('deck', 178, 57.2)
    k.horn('horn_barrack', pol(188.5, 52.6), 188, '병영 나팔')
    k.muster('m_barrack', pol(166, 58))
    # 깨진 저수통
    k.pillar('tank', pol(130, 58.6), 4.3, 4.0); k.at('pipes', 112, 64); k.at('pipes', 139, 64); k.at('pipes', 116, 52, 180)
    for a in (107, 119): k.pillar('pillar', pol(a, 58.4), 0.7)
    # 구호소(쉼)
    for a in (72, 78.4, 85): k.at('lv_frame', a, 62.0, 180, w=4.0)                # 침상을 치우고 룬 뽑는 틀 셋을 놓았다
    k.at('ab_bed', 65.5, 63.4); k.at('lv_cases', 86.4, 56.6, 90)
    k.at('ab_table', 82, 54.0); k.put('barrel', pol(87, 63.6), 0, w=0.8, r=0.45, h=0.9); k.put('sacks', pol(64.4, 53), 0, r=0.6, h=0.8); k.put('fire_pit', pol(74.5, 58), 0, w=1.4, r=0.6, h=0.4)
    k.lamp('lamp_bulwark_aid', pol(69, 55), '담 밑 구호소')
    # 무기고: 시렁 줄 사이, 담이 뜯겨 하늘이 보인다
    for a in (-15.5, -4.5, 10, 17): k.at('rack', a, 63.9)
    for a in (-13, 12.5, 19): k.at('rack', a, 52.2, 180)
    for a in (-6, 8): k.at('whet', a, 57.4)
    for a in (-16, 16): k.pillar('pillar', pol(a, 58), 0.7)
    k.at('slab', -10, 58.8, 60)
    # 문서고 = 징발군의 장부방: 문서함을 사이에 두고 돈다
    k.at('lv_cases', 330, 60.6, 90); k.at('lv_standard', 299.4, 55.4); k.at('lv_torch', 318.4, 53.4); k.at('lv_torch', 302, 61.4)
    for a in (300, 306, 322, 328): k.at('files', a, 64.0)
    for a in (303, 325): k.at('files', a, 52.2, 180)
    k.at('deedbox', 315, 59.2); k.at('deck', 305.5, 58, 90)
    for a in (310, 321): k.pillar('pillar', pol(a, 61.6), 0.7)

    # ------------------------------------------------ 이음 · 보상 · 이름 있는 적
    k.mark('back', 'exit', (6.4, -132.4), to='field_01', r=2.2, name='잿빛 들판으로', look='slope')
    k.mark('up_stair', 'exit', pol(160.4, 60), to='bulwark_02', r=1.8, keep=True, arrive=list(sq(pol(186, 57))), look='slope', name='담 위로')
    k.mark('down_tank', 'exit', pol(106, 53.4), to='bulwark_03', r=1.7, keep=True, arrive=list(sq(pol(118, 31))), look='slope', name='담 속으로')
    # 아래 bw_rok·hana·berka·oth·scrap과 담 속의 bw_gnaw는 build_maps.py의 MOVED가 다른 지도로 옮긴다(g1.3.434)
    k.named('bw_rok', (3, -33), 'raider', ['raider', 'raider', 'thrall'], '값을 매기는 로크')
    k.named('bw_hana', pol(-3, 33), 'raider', ['thrall', 'thrall', 'thrall', 'raider'], '담을 뜯는 하나')
    k.named('bw_berka', (74, -76), 'slaver', ['raider', 'raider', 'xbow', 'chain_hound', 'chain_hound'], '고철 우두머리 베르카', 'elite_chest', id='bb_yard', look='raider_crate', cache_name='베르카의 짐')
    k.named('bw_well', pol(66, 38), 'garrison_husk', ['garrison_husk'] * 3, '우물가 초병')
    k.named('bw_oth', pol(46, 36), 'xbow', ['chain_hound'] * 5, '개 이름을 부르는 오스')
    k.named('bw_scrap', (-66, -97), 'slaver', ['thrall'] * 5, '방패를 입은 도막')
    k.named('bw_deed', pol(315, 56), 'faceless_shield', ['garrison_husk'] * 4, '문서 지키는 파수장', 'elite_chest', id='bb_deeds', look='rune_case', cache_name='이름을 적던 상자')
    k.mark('bb_armory', 'reward', pol(14, 58), reward='elite_chest', name='정예 무리 · 무기고', look='rune_case', cache_name='뜯다 만 무기 궤')
    k.mark('bb_altar', 'reward', (-104, 8), reward='rune_altar', name='뜯긴 담의 룬')

    T = k.find
    T('b_price', 'stele', (-12.4, -36.2), '방패 셈표', '방패 셈표',
      '「쓸 수 있는 방패 마흔둘. 금 간 것 열일곱은 녹인다. 룬이 남은 것은 추출장에게.」 맨 밑에 다른 손으로 적은 줄이 있다. 「담 위 병사들이 든 것도 셀 것.」', look='none')
    T('b_road_rem', 'remains', (-4.4, -108), '돌아오던 전령', '돌아오던 전령',
      '가죽 통을 안고 엎드려 있다. 통 안의 종이는 삭았고 봉인만 남았다. 몸은 보루를 등지고 있다. 문을 막 나서던 길이었다.', 40)
    T('b_scrap_rem', 'remains', (-71, -97), '방패 더미 밑의 사람', '방패 더미 밑의 사람',
      '징발군 외투 밑에 약탈단 낙인이 있다. 방패를 넘기러 온 사람인 듯한데, 팔에 유리 대롱이 그대로 꽂혀 있다.', 120)
    T('b_roster', 'stele', pol(178, 60.6), '교대표', '병영 교대표 탁본',
      '하루가 스물로 나뉘어 있다. 칸마다 이름이 둘씩, 서는 사람과 받으러 오는 사람. 마지막 줄은 받는 칸이 비었다. 그 줄에만 새긴 자국이 여러 번 겹쳐 있다. 같은 이름이다.', look='none')
    T('b_bunk_rem', 'remains', pol(197.5, 55.4), '눕지 않은 병사', '눕지 않은 병사',
      '침상은 반듯하고 병사는 그 앞에 서서 굳었다. 발꿈치 자리의 돌이 닳아 있다.', 190)
    T('b_deed_stele', 'stele', pol(318.6, 61.4), '빠진 이름', '빠진 이름',
      '명부는 선 자리 차례로 적혔다. 옥탑 칸에 드랄. 그 옆 「넘겨받은 이」 칸은 비었고, 여러 번 썼다 지웠는지 종이가 거기만 얇다.', flag='bulwark_roster')
    T('b_tank_cache', 'cache', pol(136, 54), '저수통 뒤에 감춘 궤짝', look='raider_crate', deg=30, hidden_by='b_tank_rub')
    T('b_tank_rub', 'rubble', pol(136, 54), '쏟아진 벽돌 더미', deg=30)
    T('b_well_rem', 'remains', (30, 82.6), '채마밭의 두 사람', '채마밭의 두 사람',
      '수비대 한 명과 마을 사람 한 명이 우물에 기대 있다. 담 뒤로 난 작은 문을 두 사람은 꽤 오래 썼던 모양이다. 문턱이 반들거린다.', 20)
    T('b_torn_stele', 'stele', (-107, 17), '담 속에서 나온 글', '담 속에서 나온 글 탁본',
      '합금판을 뜯어낸 안쪽에 글이 새겨져 있다. 사람 키보다 큰 글자 하나. 읽을 수는 없지만 나팔이 울릴 때마다 획 끝이 따뜻해진다.')
    T('b_pen_a', 'cage', pol(184, 28), '징발군의 우리', text='풀려난 사람이 구호소 쪽으로 몸을 낮추고 뛰었다')
    k.person('npc_hood', 'sit_idle', pol(184, 28.1), pol(184, 40), until='b_pen_a', name='끌려온 일꾼 소마', lines=['나팔 울리면 엎드려요. 담 위 병사들은 우리한텐 관심도 없거든요.', '하루에 한 사람씩 불려 나가요. 돌아온 사람은 걷지도 못하더라고요.'])
    k.person('npc_hood', 'idle', pol(79, 60.6), pol(70, 60), name='구호소의 테오', lines=['피는 멎었어. 나팔이 울리면 문 옆에 붙어. 그 사람들은 길만 걸어.', '위로 가려거든 병영으로 가. 문은 나팔이 열어 줘.'])

    _levy_price(k)
    zones = [
        dict(id='b0', name='무너진 둑길', areas=['b_road']),
        dict(id='b1', name='아랫문 앞', areas=['b_fore', 'b_gate_s'], packs=1, gap=16, safe=8, faction='levy'),
        dict(id='b2', name='무너진 아랫문', areas=['b_gate', 'b_gate_n'], packs=2, gap=14, faction='levy'),
        dict(id='b3', name='아래 마당', areas=['b_court'], packs=13, gap=15, faction='levy', safe=8),
        dict(id='b4', name='마구간', areas=['b_stable', 'b_stable_y', 'b_stable_o'], packs=3, gap=12, faction='levy'),
        dict(id='b5', name='서쪽 계단 병영', areas=['b_barrack', 'b_barrack_y', 'b_barrack_o', 'b_link_w'], packs=4, gap=9, faction='garrison', safe=6),
        dict(id='b6', name='깨진 저수통', areas=['b_cistern', 'b_cistern_y', 'b_link_n'], packs=2, gap=14, faction='levy', safe=7),
        dict(id='b7', name='담 밑 구호소', areas=['b_aid', 'b_aid_y', 'b_aid_o'], packs=0, gap=20),
        dict(id='b8', name='무기고', areas=['b_armory', 'b_armory_y', 'b_armory_o'], packs=3, gap=14, faction='levy'),
        dict(id='b9', name='문서고', areas=['b_deeds', 'b_deeds_y', 'b_link_e'], packs=2, gap=11, faction='garrison'),
        dict(id='b10', name='고철 야적장', areas=['b_yard', 'b_east'], packs=6, gap=18, faction='levy'),
        dict(id='b11', name='방패 무덤', areas=['b_scrap', 'b_west'], packs=4, gap=18, faction='levy'),
        dict(id='b12', name='뜯긴 담', areas=['b_torn', 'b_torn_p', 'b_moat'], packs=4, gap=18, faction='levy'),
        dict(id='b13', name='담 뒤 채마밭', areas=['b_back', 'b_back_p'], packs=2, gap=15, faction='levy')]
    cover = {'b0': 'gravel', 'b1': 'gravel', 'b10': 'gravel', 'b11': 'gravel', 'b12': 'gravel', 'b13': 'grass'}
    of = {a: z['id'] for z in zones for a in z['areas']}
    for a in k.A:
        if of[a['id']] in cover and 'bld' not in a: a['cover'] = cover[of[a['id']]]
    W = dict(h=7.2, ash=0.12)
    return dict(_note='지상 던전 외성 보루 1층(바깥·마당·담 안이 한 지도). bulwark_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='bulwark_01', name='무너진 외성 보루', kind='field', spawn=list(sq((4.0, -126))), theme='abbey', dark=False, faction='levy', boss_name='', depth='지상',
                about='무너진 나라의 바깥 담. 아래는 징발군이 차지했고, 위에서는 수비대가 아직 교대를 돈다.', watch=dict(every=60, march=8, warn=3, clear=20, land=sq(pol(224, 40)), out=[sq(pol(164, 58)), sq(pol(196, 58)), sq(pol(303, 58)), sq(pol(327, 58)), sq(pol(184, 40)), sq(pol(314, 40))]),
                buildings=[dict(id='gate', name='무너진 아랫문', floor='slab', **W), dict(id='stable', name='마구간', floor='brick', **W),
                           dict(id='barrack', name='서쪽 계단 병영', floor='ancient', **W), dict(id='cistern', name='깨진 저수통', floor='ancient', **W),
                           dict(id='aid', name='담 밑 구호소', floor='slab', **W), dict(id='armory', name='무기고', floor='slab', **W),
                           dict(id='deeds', name='문서고', floor='ancient', **W)],
                floors=[], doors=k.D, areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)


def _levy_court(k):
    """여섯째 징발군의 본영. 천막은 같은 간격으로 두 줄, 줄 사이 큰길(반지름 36)에 방패 받침과 창이 서고, 성문에서 가운데로 깃대가 두 줄로 늘어선다.
    문 앞(각도 124·184·230·4·314·66 둘레)과 나팔 자리는 비운다. 켜진 등은 없고 횃불만 있다."""
    for a in (24, 33, 42, 51, 101, 111, 137, 147, 157):                    # 바깥 줄: 앞자락이 큰길을 본다
        k.at('lv_tent', a, 42.4, 90)
    for a in (22, 34, 46, 98, 110, 146):                         # 안쪽 줄
        k.at('lv_tent', a, 29.6, -90)
    for a, m in ((28, 'lv_shields'), (47, 'lv_spears'), (106, 'lv_shields'), (117, 'lv_spears'), (142, 'lv_shields'), (152, 'lv_spears')):
        k.at(m, a, 37.6 if m == 'lv_shields' else 38.4)
    for a in (38, 56, 94, 163, 206, 238, 336): k.at('lv_torch', a, 36.4)
    for a in (20, 90, 160): k.at('lv_standard', a, 36.4)
    # 성문에서 가운데로: 깃대와 횃불이 번갈아 선 큰길
    for i, v in enumerate((-43, -37.5, -32, -26.5)):
        for s in (-1, 1): k.put('lv_standard' if i % 2 == 0 else 'lv_torch', (s * 6.6, v), 90 if s > 0 else 270)
    for s in (-1, 1): k.put('lv_pale', (s * 9.4, -43.6), 0)
    # 남동 = 빼앗은 룬 상자와 짐, 남서 = 잡은 사람을 부리는 자리
    for a, r, d in ((287, 38, 0), (287, 33.8, 0), (294, 38, 0), (294, 33.8, 0), (301, 38, 0), (301, 33.8, 0)): k.at('lv_cases', a, r, d)
    for a in (326, 334): k.at('lv_wagon', a, 41, 90)
    for a, r in ((246, 40), (239, 40), (212, 41)): k.at('lv_wagon', a, r, 90)
    for a in (160, 184, 208): k.at('pen', a, 30.5)
    k.at('lv_frame', 218, 40.5, 180, w=4.0); k.at('lv_cases', 222, 35)
    # 줄 맞춰 드러누운 잠자리: 천막이 모자란 조는 한데서 잔다
    for i in range(6): k.at('ab_bed', 250 + i * 2.6, 28.4, w=1.7)


def _levy_price(k):
    """부탁 「삼천오백 명 사는 값」(q_l04). 우리 둘은 서쪽 마당, 추출장은 깨진 저수통(담 속 도관이 뽑은 룬을 흘리지 않는 자리),
    수비장은 저수통 문을 나서면 보이는 천막 줄 사이, 룬 상자와 장부는 남동쪽 짐 자리, 게일은 남서쪽 틀 곁. 모두 부탁을 들은 뒤에만 있다."""
    on = 'l04_ask'
    for id, a, r, body, lines in (('l04_pen_a', 163, 26.6, 'npc_m2', ['넷이 들어왔는데 저만 남았어요.']), ('l04_pen_b', 210, 26.8, 'npc_f', ['일어설 수가 없어요. 문만 열어 줘요.'])):
        k.find(id, 'cage', pol(a, r), '보루의 우리', text='문이 열렸다. 걷는 사람이 못 걷는 사람을 일으켰다', deg=a, after=on)
        k.person(body, 'sit_ground', pol(a, r - .1), pol(a, 40), name='우리에 갇힌 사람', lines=lines, tint=[.48, .47, .46], routine=['tired'], after=on + '&!' + id)
        k.at('lv_torch', a + 5.5, r + 1.4)
        for da, dr, b in ((-1.2, .5, 'npc_m4'), (1.4, -.5, 'npc_f3')):   # 옆의 큰 우리에 있던 둘도 같이 나온다
            k.person(b, 'sit_ground', pol({163: 160, 210: 208}[a] + da, 30.5 + dr), pol(a, 24), name='우리에 갇힌 사람', lines=['저쪽 문부터 열어요. 자물쇠가 하나예요.'], tint=[.47, .47, .49], routine=['tired'], after=on + '&!' + id)
    # 저수통: 틀 둘과 뽑는 중이던 사람. 추출장이 쓰러지면 조용해진다
    for a in (115, 121): k.at('lv_frame', a, 63.2, 180, w=4.0)
    k.at('lv_cases', 126.5, 63.6); k.at('lv_torch', 118, 62.6); k.at('lv_torch', 111, 55.6); k.at('lv_torch', 128, 53.0)
    k.person('npc_m4', 'sit_ground', pol(115, 61.4), pol(115, 50), name='룬을 뽑힌 사람', tint=[.46, .47, .5], routine=['tired'], after=on + '&!later:q_l04')
    k.mark('l04_sien', 'reward', pol(119.5, 57.6), reward='named', name='추출장 시엔', faction='levy', need=on + '&!l04_sien', flag='l04_sien', stand=dict(cols=4, gap=1.8, face=facing(pol(119.5, 57.6), pol(124, 50))),
           mobs=[['levy_draw', 'named', 'lv_sien'], ['levy_draw', ''], ['levy_draw', ''], ['levy_catch', ''], ['levy_catch', ''], ['levy_shield', ''], ['levy_shield', '']])
    # 수비장: 말을 마칠 때까지는 사람으로 서 있고, 그 자리에서 싸움이 된다
    # 앞에 방패 다섯, 뒤에 석궁 셋. 저수통 문 쪽을 본다. 천막 둘을 걷어 앞마당을 냈다
    wait = 'l04_sien&!l04_meet&!l04_won'; c = pol(128, 36.6)
    k.person('foe_levy_chief', 'vhm_idle', c, pol(125, 47), name='수비장 베르한', size=1.18, after=wait, talk='berhan')
    rows = [('levy_shield', 'vsm_idle', 124.2 + 1.9 * i, 33.8) for i in range(5)] + [('levy_bow', 'vbm_idle', 126.1 + 1.9 * i, 32.2) for i in range(3)]
    for kind, anim, a, r in rows: k.person('foe_' + kind, anim, pol(a, r), pol(a, 47), after=wait, name='징발군')
    k.mark('l04_berhan', 'reward', c, reward='levy', name='', faction='levy', need='l04_meet&!l04_won', flag='l04_won', stand=dict(cols=4, gap=1.8, face=facing(c, pol(125, 47))),
           mobs=[['levy_chief', 'named', 'lv_berhan']] + [['levy_shield', '']] * 5 + [['levy_bow', '']] * 3)
    for a, r in ((120.6, 39.6), (133.4, 39.6), (122.4, 31.0), (133.6, 31.0)): k.at('lv_torch', a, r)
    k.at('lv_standard', 128, 30.4)
    # 남동쪽 짐 자리: 그란의 상자와 본영의 장부
    k.find('l04_crate', 'remains', pol(290.5, 35.9), '그란의 룬 상자', '그란의 룬 상자',
           '쇠띠를 두른 검은 나무 상자다. 자물쇠는 부서졌고 룬이 열아홉 개 남았다. 빈 칸 셋에 「유리통 시험에 씀」이라고 적은 쪽지가 끼워져 있다.', 290, look='raider_crate', flag='item_rune_crate', after=on)
    k.find('l04_ledger', 'remains', pol(297.5, 35.9), '징발군의 장부', '징발군의 장부',
           '「맨 처음 예순. 우리 병사. 큰 등 반년.」 그 밑에 이름이 예순 줄 있다. 다음 장부터는 이름이 없고 수만 있다. 끝에 편지가 끼워져 있다. 「여기 애들은 하루 한 끼 먹어요.」', 297, look='tally_board', flag='item_levy_ledger', after=on)
    # 게일: 틀 곁에 앉아 차례를 기다린다
    k.person('npc_m', 'sit_ground', pol(213.6, 34.2), pol(222, 26), name='게일', tint=[.7, .7, .7], routine=['tired'], after=on + '&!later:q_l04', talk='gale')
    k.at('lv_torch', 211.4, 32.2); k.at('lv_torch', 294, 34.4); k.at('lv_torch', 221.5, 36.6)


# ================================================================ 위: 담 위 길 · 망루 · 위 마당 · 큰 홀
def _wall(B):
    k = Ring(B); W = dict(bld='wall', edge='hall'); H = lambda b: dict(bld=b, edge='hall')
    r0, r1 = 53.0, 62.5
    k.disc('u_stair', pol(182, 58), 9.5, IN, **H('stair'))
    k.arc('u_sw', (0, 0), r0, r1, 186, 214, OUT, **W); k.arc('u_sw2', (0, 0), r0, r1, 234, 256, OUT, **W); k.radial('u_stair_s', 192, 57, 58, 6.0, IN, **H('stair'))
    k.disc('u_tower', pol(224, 60), 13.0, OUT, r0=4.6, **W)
    k.arc('u_bridge', (0, 0), 51.0, 65.0, 254, 292, OUT, **W)
    k.arc('u_se', (0, 0), r0, r1, 290, 352, OUT, **W)
    k.disc('u_beacon', pol(322, 69), 14.0, OUT, **W)
    k.hall('u_order', pol(2, 61), 23, 21, IN, **H('order'))
    k.way('u_order_s', [pol(347, 58), pol(354, 60)], 5.0, IN, **H('order')); k.way('u_order_w', [(45, 1), (53, 2)], 4.6, IN, **H('order'))
    k.way('u_span_e', [(17, 0), (47, 1)], 6.4, OUT, **W)
    k.disc('u_yard', (0, 0), 19.5, OUT, **W)
    k.way('u_span_w', [(-17, 0), (-51, -1)], 6.4, OUT, **W)
    k.way('u_span_n', [(1, 17), (4, 42)], 7.0, OUT, **W)
    k.hall('u_great', (6, 57), 44, 28, IN, **H('great')); k.way('u_great_s', [(4, 38), (4.4, 46)], 6.0, IN, **H('great'))
    k.arc('u_nw', (0, 0), r0, r1, 146, 176, OUT, **W)
    k.hall('u_muster', (-42, 55), 44, 30, IN, **H('muster')); k.way('u_muster_s', [pol(148, 57), (-44, 43)], 5.0, IN, **H('muster')); k.way('u_muster_e', [(-23, 58), (-13, 58)], 5.0, IN, **H('muster'))
    k.way('u_great_e', [(25, 60), (35, 61)], 5.4, IN, **H('great'))
    k.way('u_spire', [(34, 61), (50, 66), (57, 82), (54, 98)], 11.0, OUT, **W)

    SH = '교대 문이다. 나팔이 울려야 열린다'
    k.door('w_span', (-45, -0.8), 180, 6.4, 'watch', '위 마당 다리 문이 열렸다', SH)
    k.door('w_muster', (-45.4, 40.2), 90, 5.0, 'watch', '막사 교대 문이 열렸다', SH)
    k.door('d_muster', (-17.6, 58), 0, 5.0, 'back', '막사와 큰 홀 사이 문을 열었다', '막사 쪽에서 걸쇠가 걸려 있다', frm=(-24, 58))
    k.door('s_spire', (31.4, 60.8), 0, 5.4, 'seal', '옥탑 계단의 룬 장막이 걷혔다', '룬 장막이 막고 있다. 큰 홀의 당직 대장이 아직 자리를 지킨다', need='bulwark_watch')

    # 담 위 첫 길: 화살 받침과 쇠뇌
    for a in (196, 204, 238, 246): k.at('crenel', a, 60.0, 180)
    for a in (200, 242): k.at('rack', a, 54.2, 180)
    for a in (189, 210, 250): k.at('post', a, 61.0)
    # 무너진 망루: 가운데 바닥이 없다
    k.at('slab', 214, 66, 50); k.at('rib', 233, 68); k.heap(pol(219, 51.5), 219)
    # 성문 위 다리: 양끝 나팔
    k.horn('horn_br_w', pol(257.4, 62.6), 257, '다리 서쪽 나팔'); k.horn('horn_br_e', pol(288.6, 62.6), 288, '다리 동쪽 나팔')
    for a in (264, 282): k.at('crenel', a, 63.0, 180)
    for a in (268, 278): k.at('barrier', a, 56.0)
    k.at('barrier', 273, 60.0)
    # 봉화 자리
    k.pillar('brazier', pol(322, 72), 2.3, 2.4, fire=[2.0, 0.6, 2.4, 3.6, 24.0], fire_flag='bulwark_beacon')
    for a in (312, 334): k.at('post', a, 66)
    k.at('barrier', 303, 57, 90); k.at('crenel', 339, 60.4, 180); k.at('rack', 345, 54.2, 180)
    k.lamp('lamp_bulwark_wall', pol(316, 58), '신호 봉화 자리')
    # 명령을 쥔 방
    k.put('deck', (61, 4), 90); k.put('files', (57, 11.4), 0); k.put('files', (66, 11.4), 0); k.put('rack', (71.4, 2), 270)
    for c in ((54.6, -3), (67.4, -3)): k.pillar('pillar', c, 0.7)
    # 위 마당(가운데 심지 꼭대기)
    k.horn('horn_yard', (0, 0), 270, '위 마당 나팔')
    for a in (40, 130, 215, 320): k.at('barrier', a, 11.5)
    for a in (25, 155, 235, 305): k.at('post', a, 17.2)
    k.at('slab', 60, 14.6, 20)
    # 교대조 막사: 침상 넷 × 넷
    for x in (-58, -50, -36, -28):
        for y in (49, 61): k.put('ab_bed', (x, y), 90)
    for c in ((-54, 55), (-32, 55)): k.pillar('pillar', c, 0.7)
    k.put('rack', (-42, 68.6), 0); k.put('rack', (-48, 68.6), 0)
    k.muster('m_muster', (-42, 58))
    # 지붕 꺼진 큰 홀: 떨어진 들보
    for c in ((-6, 51), (18, 51), (-6, 63), (18, 63)): k.pillar('pillar', c, 0.7)
    k.put('beam', (6, 60.4), 14); k.put('slab', (13, 54.6), 330); k.put('barrier', (-1, 55), 90); k.put('deck', (6, 68.4), 0)
    k.put('rack', (-13.6, 66), 40); k.put('rack', (25, 67), 320)
    # 금 간 옥탑 계단
    for c, d in (((45.4, 69.5), 60), ((58.6, 74), 70)): k.put('barrier', c, d)
    k.put('rib', (51, 90), 90); k.put('slab', (59.4, 90), 80)

    k.mark('back', 'exit', pol(179, 63), to='bulwark_01', r=1.7, keep=True, arrive=list(sq(pol(164, 58))), look='slope', name='병영으로 내려가기')
    k.mark('to_top', 'exit', (54, 98.5), to='bulwark_top', r=2.2, keep=True, need='bulwark_watch', look='slope', name='드랄의 옥탑')
    k.mark('leap_tower', 'exit', pol(224, 53.8), to='bulwark_01', r=1.3, keep=True, drop=True, arrive=list(sq(pol(224, 40))), look='slope', name='뚫린 바닥으로 뛰어내리기')
    k.mark('leap_yard', 'exit', (13.6, -11.6), to='bulwark_01', r=1.4, keep=True, drop=True, arrive=list(sq(pol(318, 26))), look='slope', name='아래 마당으로 뛰어내리기')
    k.named('bw_seon', pol(224, 69.4), 'garrison_husk', ['garrison_husk'] * 4, '빈자리에 경례하는 세온')
    k.named('bw_torv', pol(326, 76), 'garrison_husk', ['garrison_husk'] * 3, '젖은 장작을 지키는 토르')
    k.named('bw_lian', pol(300, 58), 'garrison_archer', ['garrison_archer'] * 3 + ['garrison_husk'] * 2, '화살을 세는 리안')
    k.named('bw_order', (61, 0), 'faceless_shield', ['garrison_archer'] * 3 + ['garrison_husk'] * 2, '명령을 접는 부관', 'elite_chest', id='ub_order', look='rune_case', cache_name='명령서 함')
    k.named('bw_harok', (6, 56), 'faceless_shield', ['faceless_shield'] * 3 + ['garrison_husk'] * 6 + ['garrison_archer'] * 3, '당직 대장 하록', id='ub_harok', flag='bulwark_watch')
    k.mark('ub_muster', 'reward', (-42, 63), reward='elite_chest', name='정예 무리 · 막사', look='coffin', cache_name='주인 없는 짐칸')
    T = k.find
    T('u_beacon', 'beacon', pol(322, 72), '젖은 장작', '다시 오른 봉화', '젖은 장작이 오래 연기를 내다가 불이 붙는다. 한참 뒤 서쪽 멀리서 작은 불이 하나 오른다. 담 위의 병사들이 모두 그쪽을 본다.', flag='bulwark_beacon')
    T('u_scratch', 'stele', pol(207, 54.4), '파수의 낙서', '파수의 낙서', '화살 받침 밑에 줄이 그어져 있다. 다섯 줄씩 묶은 것이 팔 뼘쯤 이어지다가 한 줄로만 길게 간다. 그 뒤로는 묶지 않았다.', look='none')
    T('u_order_stele', 'stele', (58.6, 6.6), '마지막 명령', '마지막 명령', '「교대가 올 때까지 자리를 지킬 것.」 아래에 받은 이의 서명이 있다. 서명 옆 빈칸에는 「교대 온 시각」이라고 적혀 있다.', look='none', flag='bulwark_order')
    T('u_letters', 'remains', (-55, 65.8), '주인 없는 편지 묶음', '주인 없는 편지 묶음', '부치지 못한 편지가 침상 밑에 묶여 있다. 맨 위 것만 뜯겨 있다. 「이번 교대가 끝나면 그리로 갈게. 이번이 마지막 교대야.」', 30)
    T('u_yard_rem', 'remains', (-9, 11), '무기를 내려놓은 병사', '무기를 내려놓은 병사', '창을 벽에 바로 기대 놓고 앉아 있다. 투구도 벗었다. 손에 교대표 조각을 쥐었는데, 제 이름 옆 받는 칸이 채워져 있다.', 140)
    T('u_spire_stele', 'stele', (50.4, 75.4), '옥탑 계단의 새김', '옥탑 계단의 새김', '계단마다 발자국이 같은 자리에 패었다. 오르는 쪽만 깊고 내려오는 쪽은 매끈하다.', look='none')

    zones = [dict(id='u0', name='서쪽 계단탑', areas=['u_stair', 'u_stair_s'], packs=0, gap=20),
             dict(id='u1', name='담 위 첫 길', areas=['u_sw', 'u_sw2'], packs=8, gap=10.5, safe=8), dict(id='u2', name='무너진 망루', areas=['u_tower'], packs=3, gap=11, safe=5),
             dict(id='u3', name='성문 위 다리', areas=['u_bridge'], packs=6, gap=11, safe=5), dict(id='u4', name='동쪽 담 위', areas=['u_se'], packs=6, gap=11, safe=8),
             dict(id='u5', name='신호 봉화 자리', areas=['u_beacon'], packs=2, gap=14, safe=8), dict(id='u6', name='명령을 쥔 방', areas=['u_order', 'u_order_s', 'u_order_w'], packs=2, gap=11),
             dict(id='u7', name='위 마당', areas=['u_yard', 'u_span_e', 'u_span_w', 'u_span_n'], packs=10, gap=11, safe=5), dict(id='u8', name='북서쪽 담 위', areas=['u_nw'], packs=4, gap=10, safe=6),
             dict(id='u9', name='교대조 막사', areas=['u_muster', 'u_muster_s', 'u_muster_e'], packs=10, gap=9), dict(id='u10', name='지붕 꺼진 큰 홀', areas=['u_great', 'u_great_s', 'u_great_e'], packs=3, gap=10),
             dict(id='u11', name='금 간 옥탑 계단', areas=['u_spire'], packs=4, gap=11, safe=6)]
    P = dict(ash=0.1)
    return dict(_note='지상 던전 외성 보루 담 위. bulwark_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='bulwark_02', name='무너진 외성 보루 · 담 위', kind='dungeon', spawn=list(sq(pol(186, 57))), theme='tower', dark=False, faction='garrison', boss_name='', depth='지상',
                about='끝났다는 말을 듣지 못한 수비대가 하루 스무 번 자리를 바꾼다.', watch=dict(every=60, march=8, warn=3, clear=20, drop=[*sq(pol(224, 60)), round(4.6 * S, 2)], thin='u9', out=[sq(pol(196, 58)), sq(pol(302, 58)), sq((-34, 0)), sq((30, 0)), sq((2, 30)), sq((-42, 60)), sq((12, 52))]),
                buildings=[dict(id='wall', name='담 위', h=1.0, style='parapet', floor='slab', ash=0.12), dict(id='stair', name='서쪽 계단탑', h=4.6, floor='ancient', **P),
                           dict(id='order', name='명령을 쥔 방', h=5.0, floor='ancient', **P), dict(id='muster', name='교대조 막사', h=5.4, floor='ancient', **P),
                           dict(id='great', name='지붕 꺼진 큰 홀', h=6.4, floor='ancient', holes=[[*sq((9, 58)), 12.5], [*sq((20, 53)), 8.0]], **P)],
                floors=[dict(style='altar', at=list(sq((0, 0))), r=16.2, ash=0.12), dict(style='altar', at=list(sq(pol(322, 72))), r=9.5, ash=0.2)],
                doors=k.D, areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)


# ================================================================ 담 속: 나팔을 울리는 태엽
def _inner(B):
    k = Ring(B); L = 'hall'; W = dict(bld='works', edge='hall')
    k.arc('i_ring_a', (0, 0), 27.5, 34.5, 60, 215, L, **W); k.arc('i_ring_b', (0, 0), 27.5, 34.5, 236, 400, L, **W)      # 두 곳이 무너져 끊긴 고리 길
    k.hall('i_land', pol(118, 31), 16, 14, L, **W)
    k.disc('i_heart', (0, 0), 15.5, L, **W)
    k.radial('i_sp_n', 100, 13, 29, 5.0, L, **W); k.radial('i_sp_e', 10, 13, 29, 5.0, L, **W); k.radial('i_sp_s', 262, 13, 29, 5.0, L, **W)
    k.hall('i_dig', pol(202, 44), 20, 17, L, **W); k.radial('i_dig_p', 202, 32, 38, 5.0, L, **W)
    k.hall('i_store', pol(300, 45), 21, 17, L, **W); k.radial('i_store_p', 300, 32, 39, 5.0, L, **W)
    k.hall('i_bell', pol(25, 47), 20, 18, L, **W); k.radial('i_bell_p', 25, 32, 40, 5.0, L, **W)
    k.door('w_heart', pol(100, 21.5), 100, 5.0, 'watch', '태엽 방 문이 열렸다', '톱니에 물린 문이다. 나팔이 울릴 때만 움직인다')
    k.door('d_heart', pol(10, 21.5), 10, 5.0, 'back', '태엽 방 동쪽 문을 열었다', '태엽 방 안쪽에서 물려 있다', frm=pol(10, 14))
    k.pillar('heart', (0, 0), 4.6, 6.0)
    for a in (55, 145, 215, 325): k.pillar('gear', pol(a, 11.4), 1.6, 2.6)
    for a in (75, 90, 140, 160, 180, 248, 280, 318, 345, 20, 36): k.at('pipes', a, 33.6)
    for a in (150, 170, 192, 270, 332, 0): k.pillar('pillar', pol(a, 30.0), 0.7)
    c = pol(202, 44); k.put('winch', (c[0] - 3, c[1] - 2), 30); k.put('panels', (c[0] + 5, c[1] + 4), 30); k.put('mine_cart', (c[0] + 4, c[1] - 5), 60, r=0.9, h=1.0); k.put('panels', (c[0] - 7, c[1] + 4), 100)
    c = pol(300, 45)
    for dx in (-6, 0, 6): k.put('files', (c[0] + dx, c[1] - 7.4), 180)
    k.put('gear', (c[0] - 6, c[1] + 3), 0); k.put('gear', (c[0] + 6.4, c[1] + 4), 0)
    c = pol(25, 47); k.horn('horn_in', (c[0] + 1, c[1] + 4), 270, '첫 나팔'); k.put('pipes', (c[0] - 6, c[1] + 7.6), 0); k.put('pipes', (c[0] + 6, c[1] + 7.6), 0)
    for a in (70, 128, 196, 246, 292, 352): k.at('lv_torch', a, 28.6)      # 징발군이 드나드는 길에만 횃불
    for a in (84, 168, 262, 310): k.at('lv_cases', a, 28.9)
    for a in (154, 338): k.at('lv_shields', a, 28.7, 180)
    c = pol(202, 44); k.put('lv_frame', (c[0] + 1.5, c[1] + 6.2), 0, w=4.0)
    k.mark('back', 'exit', pol(121, 35), to='bulwark_01', r=1.6, keep=True, arrive=list(sq(pol(109, 56))), look='slope', name='저수통으로 올라가기')
    k.named('bw_gnaw', pol(202, 45), 'slaver', ['thrall'] * 4 + ['raider'] * 2, '벽을 파먹는 구스')
    k.named('bw_wind', (0, -8.4), 'warden', ['warden', 'drone', 'drone', 'resonator', 'resonator'], '태엽을 감는 이', 'elite_chest', id='ib_wind', flag='bulwark_heart', look='rune_case', cache_name='태엽 밑의 함')
    T = k.find
    T('i_heart_stele', 'stele', (5.6, -5.6), '태엽의 새김', '태엽의 새김 탁본', '「울리면 바꾸고, 바꾸면 쉰다.」 고대의 글을 나중 사람이 옮겨 새겼다. 그 밑에 더 거친 글씨. 「쉬는 쪽 칸이 부러졌다. 고칠 줄 아는 사람이 없다.」', look='none')
    T('i_dig_rem', 'remains', (pol(202, 44)[0] + 1, pol(202, 44)[1] + 5.4), '곡괭이를 쥔 일꾼', '곡괭이를 쥔 일꾼', '사슬이 발목에 없다. 제 발로 여기까지 온 사람이다. 주머니에 방패 셈표를 접어 넣었다.', 200)
    T('i_store_cache', 'cache', (pol(300, 45)[0] + 0.5, pol(300, 45)[1] - 3), '태엽 고치던 함', look='rune_case', deg=180)
    T('i_bell_stele', 'stele', (pol(25, 47)[0] - 5, pol(25, 47)[1] - 3), '나팔 가락', '나팔 가락', '짧게 둘은 「일어서라」, 길게 하나는 「넘겨라」. 셋째 가락이 하나 더 새겨져 있는데 누군가 갈아 없앴다. 남은 획으로 읽으면 「돌아가라」.', flag='bulwark_tune')
    zones = [dict(id='i0', name='담 속 어귀', areas=['i_land']), dict(id='i1', name='고리 통로', areas=['i_ring_a', 'i_ring_b', 'i_sp_e', 'i_sp_s', 'i_sp_n'], packs=14, gap=11, safe=8, faction='vault'),
             dict(id='i2', name='파먹은 굴', areas=['i_dig', 'i_dig_p'], packs=2, gap=12, faction='levy'), dict(id='i3', name='태엽 고치던 방', areas=['i_store', 'i_store_p'], packs=3, gap=10, faction='vault'),
             dict(id='i4', name='첫 나팔의 방', areas=['i_bell', 'i_bell_p'], packs=3, gap=10, faction='garrison'), dict(id='i5', name='태엽 방', areas=['i_heart'], packs=2, gap=12, faction='vault')]
    return dict(_note='지상 던전 외성 보루 담 속. bulwark_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='bulwark_03', name='무너진 외성 보루 · 담 속', kind='dungeon', spawn=list(sq(pol(118, 31))), theme='crypt', dark=False, faction='vault', boss_name='', depth='지상 아래',
                about='담을 세운 이들의 기계가 아직 돈다. 나팔을 부는 것은 사람이 아니었다.', watch=dict(every=60, march=8, warn=3, out=[sq(pol(12, 34)), sq(pol(40, 32))]),
                buildings=[dict(id='works', name='담 속', h=4.8, style='cellar', floor='ancient', ash=0.1)],
                floors=[dict(style='altar', at=list(sq((0, 0))), r=19.6, ash=0.06)], doors=k.D, areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)


# ================================================================ 옥탑: 드랄의 싸움터(g1.3.230, 보스 작업)
def _myaw(deg): return round((-(deg + 45)) % 180, 1)   # 화면 각도 → 지도 각도(담의 긴 쪽)


def _top(B):
    k = Kit(B)
    k.disc('b_top', (0, 0), R, 'hall', bld='top', edge='hall')
    k.way('b_stair', [(0, -12.6), (0, -20.5)], 5.0, 'hall', bld='stair', edge='hall')
    k.mark('cover_in', 'cover', (0, 5.6), yaw=_myaw(0), l=3.4, w=1.0, hits=2)
    for i, a in ((1, 158), (2, 22)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        k.mark('cover_%d' % i, 'cover', (10.4 * c, 10.4 * s), yaw=_myaw(a + 90), l=3.4, w=1.0, hits=2)
    k.mark('relay', 'relay', (0, -6.4), r=1.2)
    k.mark('edge', 'edge', (0, 0), r0=RIN, r=R, keep=34.0, keep_yaw=45.0)
    k.mark('mb_drall', 'reward', (2.12, 2.12), reward='boss', name='교대 없는 문지기 드랄', flag='bulwark_boss', look='reliquary', cache_name='보초의 궤')
    k.mark('back', 'exit', (0, -19.2), to='bulwark_02', r=1.5, arrive=list(sq(TOP_ARRIVE)), name='담 위로', look='slope')
    k.drifts((-4.6, -4.4, 130, 2.4), (5.6, 1.8, 230, 2.2), (2.6, -17.0, 330, 2.0))   # 무너지는 고리(8m 밖)에는 두지 않는다
    zones = [dict(id='b1', name='옥탑', areas=['b_top', 'b_stair'], packs=0, gap=12, safe=6)]
    return dict(_note='외성 보루 옥탑. bulwark_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='bulwark_top', name='무너진 외성 보루 · 옥탑', kind='dungeon', spawn=list(q(0, -15.6)), theme='tower', dark=False, faction='garrison',
                boss_name='교대 없는 문지기 드랄', depth='지상', about='교대할 사람을 기다리다 여기 남은 보초가 있다. 계단 앞 룬에는 오래 불이 들어오지 않았다.',
                buildings=[dict(id='top', name='옥탑', h=1.0, style='parapet', floor='ancient', ash=0.24),
                           dict(id='stair', name='계단', h=1.0, style='parapet', floor='slab', ash=0.3)],
                floors=[dict(style='altar', at=list(q(0, 0)), r=13.8, ash=0.2)], areas=k.A, blocks=k.X, landmarks=[], markers=k.M, zones=zones, props=k.P)
