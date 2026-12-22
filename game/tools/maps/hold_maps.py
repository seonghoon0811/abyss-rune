"""하늬재 망명 성채(g1.3.208, 지도 id hanui_hold) — 여왕 레이네와 백성 312명이 사는 나라. 문은 3막에 연다(지금은 들판에서 잇지 않음).

성훈 님 12-22: 「나라를 잃었다고 해서 뭔 10명 미만도 안 되어 보이는 마을에서 저러고 있냐」 「사람 살 곳은 있고 그래야지」
→ 야영지가 아니라 도시의 뼈대: 둘레 380m 고리 담과 보루 일곱, 성문, 등탑이 선 안뜰, 두 층 살림집 줄, 등불 밭, 군사 숙소와 곳간, 여왕의 큰 방.
기준: 시대 양식 기준서 v1(둥근 평면·계단식·합금 늑골, 네모 성탑·톱니 성가퀴·뾰족 지붕·문장 금지), 확장 계획 v1 4장.
좌표는 수도원과 같은 화면 기준(u 오른쪽, v 위) — abbey_maps.Kit."""
import math

from abbey_maps import Kit, q

OUT, IN = 'stone', 'hall'
WALL_R, YARD_R = 61.0, 57.0
LAMP, DOOR = [2.7, 1.7, 10.0, 'ember'], [2.3, 1.5, 9.5, 'ember', 3.7]
BASTIONS = (0, 45, 90, 135, 180, 225, 315)


def pol(a, r): return (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)))


def build(B): return [_hold(B)]


def _walls(k):
    """고리 담: 보루 사이 활꼴마다 담 칸을 이어 세운다. 270도 = 성문."""
    ends = [225, 180, 135, 90, 45, 0, -45]
    for a in BASTIONS: k.put('hd_bastion', pol(a, WALL_R), a - 90, glow=[9.8, 1.6, 12.0, 'ember'])
    k.put('hd_gate', (0, -WALL_R + 1.0), 180, glow=[4.0, 2.2, 14.0, 'ember', 2.6])
    k.post((-6.4, -WALL_R + 1.0), 3.9, 9.0); k.post((6.4, -WALL_R + 1.0), 3.9, 9.0)
    arcs = [(b, a, 4.0, 4.0) for a, b in zip(ends, ends[1:])] + [(225, 270, 4.0, 9.6), (-90, -45, 9.6, 4.0)]
    for a0, a1, g0, g1 in arcs:
        a0 += math.degrees(g0 / WALL_R); a1 -= math.degrees(g1 / WALL_R)
        n = math.ceil(math.radians(a1 - a0) * WALL_R / 8.0)
        for i in range(n):
            a = a0 + (a1 - a0) * (i + 0.5) / n; k.put('hd_wall', pol(a, WALL_R), a - 90, **(dict(glow=[4.4, 1.3, 11.0, 'ember', 2.6]) if i % 2 == 0 else {}))


def _hold(B):
    k = Kit(B); C = dict(edge='camp'); H = lambda b: dict(bld=b, edge='hall')
    # ------------------------------------------------ 걷는 곳
    k.way('h_road', [(3, -98), (-2, -86), (0, -74), (0, -64)], 8.0, 'road', edge='rocks')
    k.way('h_gate', [(0, -66), (0, -34)], 5.6, 'road', **C)
    k.disc('h_yard', (0, -12), 26.0, OUT, **C)
    k.arc('h_homes', (0, 0), 20.0, YARD_R, 140, 222, OUT, **C)
    k.arc('h_fields', (0, 0), 20.0, YARD_R, -42, 40, OUT, **C)
    k.hall('h_hall', (0, 38), 38, 27, IN, cut=5.0, **H('hall'))
    k.hall('h_council', (-23, 38), 17, 13, IN, cut=3.0, **H('hall')); k.hall('h_books', (23, 38), 17, 13, IN, cut=3.0, **H('hall'))
    k.way('h_hall_s', [(0, 10), (0, 28)], 6.4, IN, **H('hall'))
    k.hall('h_guard', (-23, -44), 17, 12, IN, cut=3.0, **H('guard')); k.way('h_guard_n', [(-16, -30), (-21, -41)], 4.2, IN, **H('guard'))
    k.hall('h_store', (23, -44), 17, 12, IN, cut=3.0, **H('store')); k.way('h_store_n', [(16, -30), (21, -41)], 4.2, IN, **H('store'))
    _walls(k)

    # ------------------------------------------------ 안뜰: 큰 등탑, 이름책과 곡식 줄
    k.pillar('hd_beacon', (-15, -1), 7.5, 8.0)
    k.solid('hd_register', (9.5, -6), 5.4, 1.3, 0, 1.2)
    for a in (-155, -120, -60, -25, 5): k.pillar('hd_lamppost', (22.5 * math.cos(math.radians(a)), -12 + 22.5 * math.sin(math.radians(a))), 0.5, glow=LAMP)
    for s in (-1, 1): k.pillar('hd_lamppost', (s * 5.4, 12.6), 0.5, glow=LAMP); k.pillar('hd_lamppost', (s * 5.4, -34.5), 0.5, glow=LAMP)
    # 성문이 닫히던 밤 밖에 남은 사람들의 등: 켜지 않은 작은 등을 선반에 올려 두고 매일 닦는다(3막 「닫은 문」)
    for a in (118, 100): k.face('ab_lampshelf', (0, -12), 180 - a + 0, 24.2, 2.9, 0.7, 2.0)
    for c, d in (((14.6, -14.6), 300), ((17.0, -10.2), 285), ((-3.6, -30.0), 200)): k.solid('st_wares', c, 2.6, 1.6, d, 1.0)     # 뜰 장터 좌판
    k.solid('merchant_wagon', (-12.5, -28), 4.4, 2.4, 25, 2.4); k.solid('merchant_wagon', (18.5, -22), 4.4, 2.4, 300, 2.4)
    for c, m in (((13.6, -7.8), 'sacks'), ((14.8, -6.2), 'sacks'), ((13.4, -4.2), 'crate'), ((-9.6, -30.4), 'crate'), ((-15.8, -25.6), 'sacks'), ((-8.6, -28.6), 'barrel'), ((15.4, -24.6), 'crate'), ((20.8, -18.4), 'barrel')):
        k.put(m, c, 20, r=0.6, h=1.0, **({'w': 0.95} if m != 'sacks' else {}))
    # ------------------------------------------------ 살림터(서쪽): 바깥 고리에 다섯 줄, 안쪽 고리에 세 줄(등을 뜰 쪽으로), 사이가 골목 마당
    for a, m, l in ((149, 'hd_row_b', 10.6), (165, 'hd_row_a', 14.6), (182, 'hd_row_a', 14.6), (198, 'hd_row_b', 10.6), (212, 'hd_row_a', 14.6)): k.face(m, (0, 0), a, 52.0, l, 5.8, 6.0, glow=DOOR)
    for a, m, l in ((155, 'hd_row_b', 10.6), (179, 'hd_row_b', 10.6), (203, 'hd_row_b', 10.6)):
        c = pol(a, 34.0); k.solid(m, c, l, 5.8, a - 270, 6.0, glow=DOOR)
    k.solid('st_well', (-43, 1.5), 2.2, 2.2, 0, 1.0)
    k.put('laundry_line', (-39.5, 11.5), 60); k.put('laundry_line', (-38.6, -12.5), 300)
    for c, d in (((-45.4, 5), 0), ((-44.6, -8), 40), ((-39.2, 6.4), 0)): k.put('barrel', c, d, w=0.8, r=0.45, h=0.9)
    # ------------------------------------------------ 등불 밭(동쪽)과 구리 세공 거리(동남쪽)
    for u in (29.6, 37.4):
        for v in (-4, 1, 6, 11, 16, 21, 26):
            if math.hypot(abs(u) + 3.2, v + 1.3) > 46.5 or v + 1.2 > (u - 3.2) * 0.80: continue
            k.solid('hd_lampbed', (u, v), 6.3, 2.5, 0, 0.5, glow=[1.7, 0.9, 6.0, 'ember', 0.4])
    for a, m, l in ((-34, 'hd_row_a', 14.6), (-18, 'hd_row_b', 10.6), (-3, 'hd_row_a', 14.6), (13, 'hd_row_b', 10.6), (28, 'hd_row_a', 14.6)): k.face(m, (0, 0), a, 52.0, l, 5.8, 6.0, glow=DOOR)
    for c, d in (((28, -16), 0), ((35.4, -19), 20), ((29, -24.6), 330)): k.solid('hd_copper', c, 5.0, 1.6, d, 1.4, glow=[1.9, 1.1, 7.0, 'ember', 0.8])
    k.solid('st_kiln', (42.5, -15.5), 3.6, 3.6, 0, 2.6)
    for s in (-1, 1):                                          # 큰 방으로 드는 사람을 비추는 등 줄 · 신하의 긴 상
        for y in (31, 36.5, 42): k.pillar('hd_lamppost', (s * 5.2, y), 0.5, glow=[2.7, 1.3, 8.0, 'ember'])
        k.solid('ab_table', (s * 8.6, 38.6), 5.8, 1.9, 90, 0.9)
    # ------------------------------------------------ 여왕의 큰 방 · 군사 숙소 · 곳간
    k.put('hd_seat', (0, 46.4), 0, glow=[3.6, 1.6, 12.0, 'ember', 2.4]); k.post((0, 47.8), 2.0, 4.0); k.box((0, 46.9), 2.6, 1.2, 0, 1.4)
    for x in (-11.5, 11.5):
        for y in (30.5, 38, 45.5): k.pillar('ab_pillar', (x, y), 0.65)
    k.solid('hd_wallmap', (-23, 43.2), 4.9, 0.7, 0, 3.4); k.solid('ab_table', (-24, 37.6), 5.8, 1.9, 0, 0.9)
    for x in (18, 23, 28): k.solid('ab_shelf', (x, 43.4), 3.4, 0.8, 0, 2.2)
    k.solid('ab_desk', (24, 37.4), 2.8, 1.3, 0, 1.0)
    for x in (-29, -26, -23): k.solid('ab_bed', (x, -47), 1.1, 2.2, 0, 0.6)
    k.put('weapon_rack', (-18.4, -48.2), 0, r=0.8, h=1.6); k.solid('ab_table', (-25, -41.6), 5.8, 1.9, 0, 0.9)
    for c, m in (((18, -47), 'sacks'), ((20, -48), 'sacks'), ((23, -48), 'crate'), ((25.4, -47.6), 'crate'), ((28.6, -46), 'barrel'), ((28.8, -44), 'barrel')):
        k.put(m, c, 15, r=0.6, h=1.0, **({'w': 0.9} if m != 'sacks' else {}))

    sector = lambda a0, a1: [list(q(*pol(a0 + (a1 - a0) * i / 16, YARD_R + 1.4))) for i in range(17)] + [list(q(*pol(a1 + (a0 - a1) * i / 16, 19.0))) for i in range(17)]
    FLOORS = [dict(style='slab', at=list(q(0, 0)), r=59.0, ash=0.45, y=0.022), dict(style='brick', at=list(q(-40, 0)), pts=sector(139, 223), ash=0.1, y=0.04), dict(style='slab', at=list(q(40, 0)), pts=sector(-43, 41), ash=0.12, y=0.04),
              dict(style='ring', at=list(q(0, -12)), r=26.8, ash=0.1, y=0.05), dict(style='altar', at=list(q(-15, -1)), r=11.5, ash=0.08, y=0.06)]
    zones = [dict(id='h0', name='성채로 오르는 길', areas=['h_road']), dict(id='h1', name='성문', areas=['h_gate']), dict(id='h2', name='안뜰', areas=['h_yard']),
             dict(id='h3', name='살림터', areas=['h_homes']), dict(id='h4', name='등불 밭', areas=['h_fields']),
             dict(id='h5', name='여왕의 큰 방', areas=['h_hall', 'h_council', 'h_books', 'h_hall_s']),
             dict(id='h6', name='군사 숙소', areas=['h_guard', 'h_guard_n']), dict(id='h7', name='곳간', areas=['h_store', 'h_store_n'])]
    for z in zones: z['packs'] = 0
    return dict(_note='하늬재 망명 성채. hold_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='hanui_hold', name='하늬재 망명 성채', kind='field', spawn=list(q(0, -84)), theme='hold', dark=False, faction='',
                boss_name='', depth='지상', about='무너진 나라의 옛 성채를 고쳐 사는 하늬재 백성 삼백열두 명의 나라. 큰 등탑은 세 해째 꺼져 있다.',
                buildings=[dict(id='hall', name='여왕의 큰 방', h=6.4, tier=1.15, floor='altar', center=list(q(0, 46.4)), ash=0.04, hang=['ab_cloth', 'ab_cloth']),
                           dict(id='guard', name='군사 숙소', h=4.2, tier=0.8, floor='slab', ash=0.08, hang=['ab_cloth']),
                           dict(id='store', name='곳간', h=4.4, tier=0.8, floor='brick', ash=0.08)],
                floors=FLOORS,
                doors=k.D, areas=k.A, blocks=k.X, landmarks=[dict(id='hold_flat', look="flat", at=list(q(0, 0)), r=68.0, solid=False)], markers=k.M, zones=zones, props=k.P)
