"""야영지 밖 거점·상단·떠돌이 자리(g1.3.201~, 거점-마을-만남 기획서 v1.1). build_maps.py의 field_01·under_01이 부른다.
성훈 님 12-22: 「세상이 아포칼립스가 된 것도 아니고 사람 살 곳은 있고 그래야지」 → 곳마다 이름에 맞는 규모와 하는 일이 보이게.
  늦불 마을(들판 동남쪽) · 하늬재 선발대(들판 북쪽) · 들밑 마을(지하 묻힌 마을) · 등탑령 측량대(지하 고대 석축) · 바람길 상단 · 떠돌이 8
풀린 뒤 바뀌는 것은 여기서 after(나타남)·until(사라짐)·gates(열리는 길)로만 적는다. 규칙 = src/sim/settlements.gd, 글 = data/settlements.json."""
import math

B = None   # build_maps 모듈(순환 불러오기 피함)

# 재벽돌·합금판 마을 사람 옷: 잿빛 흙색 바탕에 사람마다 한 색(채도 낮게, 적 공격 적색과 멀게)
# (질감이 짙은 갈색 모직이라 0.5 안팎을 곱하면 등불 아래서 모두 같은 갈색으로 보였다 → 밝기를 올리고 색을 벌림)
OCHRE, SAGE, SLATE, CLAY, BONE = [1.25, 0.95, 0.5], [0.78, 0.92, 0.74], [0.6, 0.84, 1.25], [1.0, 0.72, 0.58], [1.35, 1.3, 1.15]


def ring(c, rx, ry, a0, a1, seg):
    """타원 담: 각 a0→a1(도)을 토막 길이 seg로 나눠 (자리, 돌림) 목록. 토막의 긴 축(모델 x)이 담을 따라간다."""
    out, a = [], math.radians(a0)
    end = math.radians(a1)
    while a < end - 0.02:
        r = math.hypot(rx * math.sin(a), ry * math.cos(a))
        da = seg / r
        m = a + da * 0.5
        if m > end:
            break
        p = (c[0] + rx * math.cos(m), c[1] + ry * math.sin(m))
        t = (-rx * math.sin(m), ry * math.cos(m))
        out.append((p, math.degrees(-math.atan2(t[1], t[0]))))
        a += da
    return out


def face_yaw(at, to):
    """앞(모델 +z)이 to를 보게 하는 yaw."""
    return math.degrees(math.atan2(to[0] - at[0], to[1] - at[1]))


def runner(body, c, r, phase, tint, lines):
    """둘레를 도는 아이(술래잡기): loop = [가운데 x, y, 반지름, 빠르기 m/s, 시작 각]. 화면에서만 움직이고 길은 막지 않는다."""
    d = B.npc(body, 'jog', (c[0] + r, c[1]), c, tint=tint, lines=lines or None)
    d.pop('r')
    d['loop'] = [c[0], c[1], r, 3.0, phase]
    return d


# ------------------------------------------------------------------ 늦불 마을
LATE = (142.0, -8.0)


def late_village():
    """약 40명이 사는 둥근 마을: 가운데 룬 등탑, 둘레 재벽돌 집 여섯, 벽돌 가마, 샘. 낮은 담에 입구 둘(서쪽 = 룬 제단 쪽, 북쪽 = 순례자 길 쪽).
    고원 화로에서 불씨를 받던 등탑이 반으로 줄어 있다 → 화로를 살리면(q_s03) 빛이 담 밖까지 넓어지고 빈집에 불이 든다."""
    prop, npc, circle = B.prop, B.npc, B.circle
    c, sol = LATE, 'q_s03'
    A = [
        B.poly([(c[0] + 20.0 * math.cos(t * math.pi / 10), c[1] + 17.0 * math.sin(t * math.pi / 10)) for t in range(20)], 'grass', id='late_yard', edge='farm'),
        circle(c, 5.4, 'road', id='late_plaza', edge='farm'),
        B.path([(116.5, -9.4), (121.0, -8.6), (127.0, -8.0), (137.0, -8.0)], 4.6, 'trail', id='late_west', edge='farm'),
        B.path([(151.0, -35.0), (150.0, -28.0), (147.0, -21.0), (143.5, -13.0)], 4.6, 'trail', id='late_north', edge='farm'),
    ]
    P, M, blocks = [], [], []
    # 등탑: 밑에 한 단 돌(고리 받침), 둘레에 기름통과 심지 걸이
    # g1.3.207 마을 한가운데에서 하는 일 = 저녁마다 기름을 나눠 받는 줄. 둘러앉는 의자는 두지 않는다
    P += [prop('st_lamptower', c, 45, w=1.75, r=0.95, h=7.0),
          prop('st_oilstand', (140.2, -3.6), 0, r=0.8, h=1.6, glow=[1.5, 0.7, 5.0, 'ember']),
          prop('barrel', (143.7, -9.2), 0, w=0.75, r=0.4, h=0.9), prop('barrel', (144.3, -8.4), 40, w=0.7, r=0.4, h=0.9)]
    houses = [  # 자리, 크기(w), 모델, 이름
        ((138.4, -18.6), 6.6, 'st_house_round', '타무의 집'), ((129.8, -15.2), 6.6, 'st_house_round', '베나의 집'),
        ((128.6, -1.6), 6.4, 'st_house_round', '노르의 집'), ((138.0, 3.2), 6.6, 'st_house_round', '빈집'),
        ((148.6, 2.6), 8.2, 'st_house_long', '곳간'), ((156.4, -3.6), 6.6, 'st_house_round', '아린의 집')]
    for at, w, m, nm in houses:
        yaw = face_yaw(at, c)
        P.append(prop(m, at, round(yaw, 1), w=w, r=w * 0.44, h=3.6))
        lamp = B.local_at(at, yaw, 1.7, w * 0.5 + 0.35)
        if nm == '빈집':
            P.append(prop('lantern', lamp, 45, w=0.32, glow=[0.5, 0.9, 5.0, 'ember'], after=sol))
        else:
            P.append(prop('lantern', lamp, 45, w=0.32, **({'glow': [0.5, 0.8, 4.5, 'ember']} if nm in ('노르의 집', '아린의 집') else {})))
    # 바닥은 들판의 풀밭 그대로이고, 사람이 밟은 데만 길이 났다: 등탑에서 집마다 문 앞까지(성훈 님 12-22 「어딜 봐서 이게 들판이야」)
    for n, (at, w, m, nm) in enumerate(houses):
        door = B.local_at(at, face_yaw(at, c), 0.0, w * 0.5 + 0.2)
        A.append(B.path([c, door], 1.9 if nm != '곳간' else 2.8, 'trail', id=f'late_door{n}', edge='farm'))
    # 집과 담 사이의 남는 땅은 모두 심었다: 텃밭 두 배미와 짚더미, 담 밑 땔감
    for n, (at, deg, rows) in enumerate((((131.6, -9.0), 80, 2), ((144.2, -20.4), 8, 3), ((143.4, 5.6), -6, 2), ((155.6, 1.8), 60, 2), ((125.8, -8.2 + 5.0), 90, 2))):
        for k in range(rows):
            a = math.radians(deg)
            P.append(prop('garden_rows', (at[0] + math.sin(a) * 1.9 * k, at[1] + math.cos(a) * 1.9 * k), deg, w=3.4))
    P += [prop('hay_rot', (150.2, 6.2), 30, w=2.6, r=1.1, h=1.6), prop('hay_rot', (153.4, 5.0), 100, w=2.1, r=0.9, h=1.4), prop('dead_tree_b', (133.6, 6.6), 40, w=3.4, r=0.4, h=5.0),
          prop('dead_tree_a', (155.6, -18.6), 200, w=3.6, r=0.4, h=5.0), prop('firewood', (134.4, -19.6), 30, r=0.8, h=0.8)]
    # 고리 담: 서쪽 입구(180°)와 북쪽 입구(약 -68°)를 비운다
    for p, yaw in ring(c, 20.6, 17.6, -56, 168, 4.7) + ring(c, 20.6, 17.6, 194, 281, 4.7):
        P.append(prop('st_fence', p, round(yaw, 1), r=0.4, h=1.3))
    # 담 밖: 등탑 빛이 닿던 밭이 담을 따라 이랑으로 이어진다(안에서 울타리 너머로 보인다). 멀수록 묵은 밭
    for off, m, w in ((3.4, 'garden_rows', 4.2), (7.4, 'field_dead', 7.6)):
        for p, yaw in ring(c, 20.6 + off, 17.6 + off, -50, 164, 4.6 if m == 'garden_rows' else 9.4) + ring(c, 20.6 + off, 17.6 + off, 202, 274, 4.6 if m == 'garden_rows' else 9.4):
            P.append(prop(m, p, round(yaw, 1), w=w))
    # 벽돌 가마와 마르는 벽돌(노르) — 불 드는 아궁이는 있는 화덕 모델
    kiln = (155.0, -14.0)
    P += [prop('st_kiln', kiln, round(face_yaw(kiln, (149, -10)), 1), w=4.4, r=1.9, h=3.0),
          prop('fire_pit', B.local_at(kiln, face_yaw(kiln, (149, -10)), 0.0, 1.55), 0, fire=True, w=0.8),
          prop('firewood', (158.2, -11.2), 20, r=0.8, h=0.8), prop('dirt_heap', (151.6, -17.2), 200, w=2.6, r=1.0, h=0.7)]
    for i in range(3):   # 말리는 벽돌 세 줄(「거기 밟지 마」)
        P.append(prop('st_brickrow', (150.9 + 0.5 * i, -14.0 + 1.35 * i), -20, w=2.4, r=0.6, h=0.6))
    # 샘(베나)
    well = (135.4, -3.4)
    P += [*B.drawing('npc_f4', well, 180, tint=SLATE, lines=['두레박이 바닥을 긁어. 물이 또 줄었네.', '오늘만 열두 통째야. 손바닥이 다 까졌어.']), prop('barrel', (132.6, -5.0), 0, w=0.65, r=0.35, h=0.8)]
    # 살림: 빨래 · 텃밭 · 곳간 앞 자루
    P += [prop('laundry_line', (133.2, -10.2), 118, r=0.3, h=1.9), prop('garden_rows', (149.4, -21.0), 20, w=3.6), prop('garden_rows', (131.0, 4.6), 70, w=3.4),
          prop('sacks', (146.0, -1.2), 20, r=0.6, h=0.8), prop('sacks', (151.4, -1.0), 110, r=0.6, h=0.8), prop('crate', (145.2, 0.4), 30, w=0.9, r=0.45, h=0.5),
          prop('hide_rack', (159.4, -7.6), 260, r=0.3, h=1.9)]
    # 이름 있는 사람 넷
    P += [
        npc('npc_f2', 'idle', (143.6, -5.9), (137, -8), name='등지기 아린', talk='arin', tint=OCHRE, routine=['look_around', 'talk'], hold='lantern'),
        npc('npc_m4', 'kneel_fix', (149.7, -12.0), (151.2, -13.2), name='벽돌장이 노르', talk='nor', tint=CLAY),
        npc('npc_elder', 'idle', (134.0, -5.4), (135.4, -3.4), name='샘지기 베나', talk='vena', tint=SLATE, routine=['look_around']),
        npc('npc_m3', 'look_around', (143.4, -15.0), (146, -40), name='타무', talk='tamu', tint=SAGE, routine=['idle'], phase=1.1),
        # 등 고치는 키난: 화로 일이 끝난 뒤 다시 들르면 타무네 등을 손보고 있다(「굵은 심지」)
        npc('npc_coat_m', 'kneel_fix', (145.2, -14.4), (143.4, -15.0), look=[0.9, 0.84, 0.8, 0.3, 0.27, 0.25], tint=[0.42, 0.42, 0.46],
            coat=[0.5, 0.52, 0.58], size=1.03, after='later:s03_told', name='등 고치는 사람', lines=['심지를 굵게 갈아 뒀어요. 오래 가라고.']),
    ]
    P[-1]['who'] = 'kinan'
    # 이름 없는 마을 사람(말은 지나갈 때 한마디)
    P += [
        B.rounds('npc_f3', [('l_scoop', (134.3, -9.7), (133.6, -9.35)), ('l_scoop', (133.4, -11.4), (132.7, -11.05))], tint=BONE, phase=0.8, lines=['마른 재가 붙어서 두 번 빨아야 해.']),
        npc('npc_m2', 'kneel_fix', (140.2, -2.35), (140.2, -3.4), tint=CLAY, phase=0.3, lines=['곳간에 기름이 여섯 통. 어제는 일곱이었는데.'],
            more={sol: ['화로가 살아나니 기름을 절반만 써도 돼.']}),
        npc('npc_f', 'idle', (141.5, -2.0), (140.2, -2.4), tint=SAGE, routine=['look_around'], phase=1.9, lines=['어제도 여섯이었어. 네가 잘못 셌지.']),
        npc('npc_elder', 'tired', (142.7, -1.8), (141.5, -2.0), tint=BONE, routine=['idle'], phase=0.7, lines=['싸우지 말고 따르기나 해. 다리 아프다.']),
        npc('npc_m4', 'fold_arms', (143.9, -1.9), (142.7, -1.8), tint=OCHRE, routine=['look_around', 'idle'], phase=2.4, lines=['우리 집은 한 국자면 돼. 일찍 자니까.']),
        npc('npc_m', 'idle', (147.2, -0.6), (146, -1.2), tint=SLATE, routine=['look_around'], phase=1.4, lines=['순무 자루가 하나 비네. 애들이 또 가져갔나.']),
        runner('npc_child_f', (140.2, -11.9), 1.9, 0.0, OCHRE, ['잡히면 두레박 네가 들어!']),
        runner('npc_child_m', (140.2, -11.9), 1.9, 2.4, SAGE, ['안 잡혔어! 옷만 스쳤어!']),
    ]
    # 풀린 뒤: 담 밖까지 밝아져 북쪽 길목과 밭에 사람이 나온다
    P += [
        npc('npc_f4', 'idle', (149.0, -19.2), (149.4, -21.0), hold='rake', tint=BONE, after=sol, lines=['여기까지 밝아진 게 얼마 만이야. 뭐든 심어야지.']),
        B.rounds('npc_f', [('l_water', (146.4, -20.4), (144.6, -18.8)), ('l_water', (146.7, -18.3), (144.9, -16.7)), ('l_plant', (146.6, -16.1), (144.6, -15.7))], hold='can', tint=OCHRE, after=sol, lines=['우물이 버티는 데까지만 준다.']),
        npc('npc_m2', 'look_around', (150.8, -24.0), (150, -34), tint=CLAY, routine=['idle'], after=sol, phase=0.6, lines=['고원 불이 여기서도 보여.']),
        # 꺼진 등불 수도원의 우리에서 구한 순례자(지상 던전 m_pilgrim_cage) → 빈집
        npc('npc_hood', 'idle', (139.4, -0.6), (142, -8), name='순례자 마렐', talk='marel', tint=[0.5, 0.48, 0.45], routine=['look_around'], after='monastery_01/m_pilgrim_cage'),
        # 세 번 만난 불 없는 순례자
        npc('npc_hood', 'idle', (145.2, -10.6), (142, -8), name='불 없는 순례자', talk='silent_home', tint=[0.42, 0.42, 0.46], routine=['tired'], after='settled:silent_pilgrim'),
    ]
    M += [dict(id='late_village', type='settle', at=list(c), zone='z11', name='늦불 마을', flag=sol, r=8.0, r_lit=18.5, home=[146.6, -7.0], top=5.25,
               fire_w=0.3, fire_h=0.7, energy=3.6)]
    Z = [dict(id='z11', name='늦불 마을', camp=True, areas=['late_yard', 'late_plaza', 'late_west', 'late_north'] + [f'late_door{n}' for n in range(len(houses))])]
    return A, blocks, P, M, Z


# ------------------------------------------------------------------ 하늬재 선발대
HANUI = (31.0, -87.0)


def hanui_camp():
    """여왕이 정착할 땅을 찾으라고 보낸 여섯 명의 야영. 오래 머물 곳이 아니라 짐을 풀지 않았다.
    불빛이 보이면 쫓기니 모닥불도 피우지 않는다: 바람막이 안쪽에 지도 상자와 작은 화덕(g1.3.207).
    전령의 빈 편지 통을 가져다주면(q_s22) 북쪽 샛길의 잔해를 치워 성벽 길과 숲 어귀 길이 이어진다."""
    prop, npc = B.prop, B.npc
    c, sol = HANUI, 'q_s22'
    A = [
        B.blob(c, 9.6, 'grass', 0.8, id='hanui_yard', edge='ruin'),
        B.path([(44.6, -70.6), (41.0, -77.0), (36.0, -82.0)], 4.4, 'trail', id='hanui_south', edge='ruin'),
        B.path([(30.2, -94.0), (30.4, -104.0)], 4.0, 'trail', id='hanui_north', edge='ruin'),
    ]
    table, stove = (33.0, -87.2), (36.2, -88.6)
    P = [   # 천막 셋은 서쪽에 한 줄로(군인의 줄), 북쪽 바람은 가죽 벽이 막는다
        prop('camp_tent', (24.6, -91.4), 90, w=4.4, r=1.8, h=2.0), prop('camp_tent', (24.0, -86.8), 90, w=4.4, r=1.8, h=2.0),
        prop('camp_tent', (25.4, -80.4), 70, w=4.4, r=1.8, h=2.0),
        prop('st_windbreak', (34.6, -91.0), 0, r=0.5, h=1.9), prop('st_maptable', table, 8, r=0.6, h=1.0, glow=[1.1, 1.1, 7.5]),
        prop('st_stove', stove, 20, r=0.35, h=1.3, glow=[0.5, 0.7, 4.5, 'ember']),
        prop('banner_pole', (39.4, -90.4), 30, r=0.3, h=3.3), prop('banner_pole', (35.4, -80.6), 200, r=0.3, h=3.3),
        prop('weapon_rack', (38.4, -86.4), 280, r=0.6, h=1.9), prop('crate', (23.0, -83.8), 20, w=0.95, r=0.45, h=0.5),
        prop('sacks', (24.4, -83.6), 10, r=0.6, h=0.8), prop('traveler_pack', (37.6, -89.6), 200, r=0.5, h=0.6), prop('lantern', (28.2, -89.2), 0, w=0.32, glow=[0.5, 0.8, 4.5]),
        # 북쪽 샛길을 막은 잔해 → 카엘이 치운다
        prop('rubble_b', (30.3, -99.0), 8, w=4.8, until=sol), prop('ruin_beam', (30.8, -98.2), 25, w=3.4, until=sol), prop('rubble_a', (29.0, -100.0), 70, w=2.4, until=sol),
        prop('lantern', (32.8, -99.4), 0, w=0.34, glow=[0.5, 0.9, 5.5], after=sol),
        prop('fd_mapboard', (29.2, -83.2), 200, r=0.9, h=1.6),       # 재어 온 땅을 적는 판: 이 야영에만 있다
    ]
    P += [
        npc('npc_coat_m', 'idle', (32.8, -88.5), table, name='카엘', talk='kael', tint=[0.7, 0.8, 1.0], coat=[0.6, 0.78, 1.1], routine=['look_around', 'talk']),
        npc('npc_m2', 'look_around', (38.6, -81.6), (44, -71), tint=SLATE, routine=['idle'], phase=0.7, name='하늬재 대원', lines=['남쪽 길에 발자국이 늘었어.', '교대는 등 기름 두 번 갈고 나서야.']),
        npc('npc_f', 'idle', (31.3, -87.3), table, tint=SLATE, routine=['look_around', 'fold_arms'], phase=1.2, name='하늬재 대원', lines=['성채에 있는 애가 이번 달에 걷는다던데.'],
            more={sol: ['도렌 짐은 내가 싸 뒀어. 가져다줘야지.']}),
        npc('npc_m4', 'kneel_fix', (35.6, -87.7), stove, tint=SLATE, phase=0.2, lines=['이걸 죽이라고 부르면 죽이 화낸다.']),
        npc('npc_f4', 'kneel_fix', (37.4, -87.0), (38.4, -86.4), tint=SLATE, phase=0.5, name='하늬재 대원', lines=['날이 또 나갔어. 숫돌이 손바닥만큼 남았네.']),
        npc('npc_m', 'look_around', (30.6, -94.6), (30.4, -104), tint=SLATE, routine=['idle'], phase=1.7, name='하늬재 대원', lines=['잔해가 무너져서 북쪽은 못 가. 돌아가야 해.'],
            more={sol: ['치웠어. 셋이 붙으니까 금방이더라.']}),
    ]
    M = [dict(id='hanui_camp', type='settle', at=list(c), zone='z12', name='하늬재 선발대', flag=sol, r=11.0, r_lit=11.0, home=[34.0, -83.6])]
    G = [dict(id='hanui_north', at=[30.3, -99.0], r=3.2, open=sol)]
    Z = [dict(id='z12', name='하늬재 선발대', camp=True, areas=['hanui_yard', 'hanui_south', 'hanui_north'])]
    return A, [], P, M, Z, G


# ------------------------------------------------------------------ 상단과 떠돌이
CARAVAN = [(53.0, -11.5), (86.5, -81.5), (129.5, -79.5)]
ROAD_SPOTS = [(75.5, -37.0), (100.0, -32.0), (79.0, -68.0), (146.0, -79.5)]   # 정예 무리(보상 상자)에서 20m 넘게
DEEP_SPOTS = [(-23.0, -42.0), (28.0, -54.0), (-15.5, -63.0)]


def caravan(sites=CARAVAN):
    """바람길 상단 여섯. 바퀴 집·노새·짐을 자리째 옮긴다(첫 자리 기준으로 적음)."""
    x, y = sites[0]
    g = dict(group='wind_caravan')
    N = lambda *a, **k: dict(B.npc(*a, **k), **g)
    P = [
        B.prop('merchant_wagon', (x - 1.4, y - 3.6), 20, w=4.6, r=1.6, h=2.2, **g),
        B.prop('town_lamp', (x + 1.8, y - 3.0), 45, w=1.0, r=0.25, h=3.0, glow=[2.7, 1.3, 8.0, 'rune'], **g),
        B.prop('st_wares', (x - 0.5, y + 1.5), 6, r=0.5, h=0.4, glow=[0.6, 0.9, 5.5], **g),   # g1.3.207 펼친 좌판
        B.prop('crate', (x + 3.2, y - 0.6), 30, w=0.95, r=0.45, h=0.5, **g), B.prop('sacks', (x + 4.0, y + 0.8), 80, r=0.6, h=0.8, **g),
        B.prop('traveler_pack', (x - 3.6, y + 1.8), 200, r=0.5, h=0.6, **g),
        N('npc_m2', 'idle', (x - 0.3, y - 0.2), (x + 0.4, y + 6), name='리오르', talk='lior', tint=[0.72, 0.95, 0.98], routine=['look_around', 'talk']),
        N('npc_m', 'idle', (x - 3.2, y + 0.4), (x - 4.4, y - 0.6), name='하벨', talk='habel', tint=[1.0, 0.86, 0.66], routine=['look_around'], size=0.95),
        N('npc_coat_m', 'look_around', (x + 4.4, y - 3.2), (x + 9, y - 6), tint=[0.5, 0.5, 0.46], routine=['idle'], phase=0.6, name='상단 호위', lines=['바퀴 자국은 쓸고 간다. 따라오는 놈들이 있어서.']),
        N('npc_coat_f', 'look_around', (x - 4.8, y - 3.6), (x - 9, y - 4), tint=[0.52, 0.5, 0.46], routine=['idle'], phase=1.5, name='상단 호위', lines=['뒤쪽 조용함. 너무 조용함.']),
        N('npc_m4', 'kneel_fix', (x + 2.4, y + 0.6), (x + 3.2, y - 0.6), tint=CLAY, phase=0.3, name='짐꾼', lines=['끈이 또 풀렸어. 누가 묶었나 보자.']),
        N('npc_f3', 'idle', (x + 2.4, y + 3.2), (x + 2.4, y + 0.6), tint=BONE, routine=['look_around'], phase=1.0, name='짐꾼', lines=['네가 묶었잖아.']),
        # 세 번 만난 에워싸인 짐꾼은 상단을 따라다닌다
        N('npc_m2', 'idle', (x + 4.4, y + 3.4), (x + 2.4, y + 3.2), name='짐꾼 도무', talk='porter_home', tint=CLAY, routine=['look_around'], after='settled:pinned_porter'),
    ] + B.tied_mule([x - 5.0, y - 1.0], 335, **g)   # 바람길 상단의 노새 「삼촌」
    return P, [dict(id='wind_caravan', sites=[list(p) for p in sites])]


def wanderer(gid, body, anim, name, sites, tint, props=(), routine=None, wear=None, until=None):
    if not sites:
        return None
    at = sites[0]
    n = B.npc(body, anim, at, (at[0] + 4, at[1] + 4), name=name, talk=gid, tint=tint, routine=routine, wear=wear, until=until)
    n['group'] = gid
    out = [n]
    for m, dx, dy, yaw, kw in props:
        out.append(B.prop(m, (at[0] + dx, at[1] + dy), yaw, group=gid, **kw))
    return out, dict(id=gid, sites=[list(p) for p in sites])


def field_wanderers(spots=None):
    """spots = {떠돌이: 자리들}(없으면 옛 들판의 자리에 다섯 모두)."""
    P, G = [], []
    S = spots or dict.fromkeys(('silent_pilgrim', 'pinned_porter', 'trapper', 'runaway', 'lost_guard'), ROAD_SPOTS)
    for w in [
        wanderer('silent_pilgrim', 'npc_hood', 'idle', '불 없는 순례자', S.get('silent_pilgrim'), [0.85, 0.85, 0.95], [('traveler_pack', -1.2, -0.6, 40, dict(w=0.9))]),
        wanderer('pinned_porter', 'npc_m2', 'kneel_fix', '에워싸인 짐꾼', S.get('pinned_porter'), CLAY, [('sacks', -1.3, -0.5, 10, dict(w=1.5)), ('crate', -0.6, -1.4, 50, dict(w=0.9))]),
        wanderer('trapper', 'npc_m4', 'kneel_fix', '덫 놓는 사냥꾼', S.get('trapper'), SAGE, [('hide_rack', -1.8, -1.0, 45, dict(w=1.9)), ('lantern', 1.0, -1.0, 0, dict(w=0.32, glow=[0.5, 0.8, 4.5]))]),
        wanderer('runaway', 'npc_m3', 'idle', '달아난 약탈단원', S.get('runaway'), [0.44, 0.36, 0.32], [], routine=['look_around']),
        wanderer('lost_guard', 'npc_coat_m', 'look_around', '길 잃은 성채령 병사', S.get('lost_guard'), [0.9, 0.88, 0.8], [('lantern', 0.9, -0.7, 0, dict(w=0.32))], routine=['idle']),
    ]:
        if w is None:
            continue
        P += w[0]
        G.append(w[1])
    return P, G


def under_wanderers():
    P, G = [], []
    for w in [
        wanderer('singer_rian', 'npc_f', 'idle', '떠돌이 노래꾼 리안', DEEP_SPOTS, [0.95, 0.66, 0.82], [('lantern', -0.9, -0.7, 0, dict(w=0.34, glow=[0.5, 0.9, 5.0]))], routine=['look_around']),
        wanderer('herbalist', 'npc_f3', 'kneel_fix', '약초꾼', DEEP_SPOTS, SAGE, [('sacks', -1.2, -0.7, 20, dict(w=1.3)), ('lantern', 0.9, -0.9, 0, dict(w=0.32, glow=[0.5, 0.8, 4.5]))]),
        wanderer('fading_one', 'npc_hood', 'idle', '룬에 물든 사람', DEEP_SPOTS, [0.6, 0.95, 1.1], [('glow_shrooms', -1.0, -0.8, 0, dict(w=1.2))], until='fading_gone'),
    ]:
        P += w[0]
        G.append(w[1])
    M = [B.find('w_letter', 'remains', DEEP_SPOTS[0], '돌 밑에 눌러 둔 편지', look='traveler_pack', group='fading_one', after='fading_gone', flag='w_fading_one')]
    # 약초꾼이 부탁하는 빛 이끼: 자리마다 셋(그 자리에 있을 때만 보인다)
    for k, spots in enumerate([[(-28.5, -47.0), (-17.0, -45.0), (-26.5, -36.0)], [(31.5, -49.0), (18.5, -52.0), (33.0, -60.0)], [(-19.0, -68.0), (-9.0, -57.0), (-24.0, -56.0)]]):
        for i, at in enumerate(spots):
            M.append(B.find('moss_%d_%d' % (k, i), 'herb', at, '빛 이끼', group='herbalist', site=k, flag='moss_%d' % (i + 1)))
    return P, G, M


def camp_guests():
    """잿불 야영지에 자리를 잡은 떠돌이: 노래꾼은 모닥불 곁, 달아난 약탈단원은 대장간 곁."""
    fx, fy = B.CAMP_FIRE
    return [
        B.npc('npc_f', 'idle', (fx + 2.6, fy - 1.6), (fx, fy), name='노래꾼 리안', talk='rian_home', tint=[0.95, 0.66, 0.82], routine=['look_around'], after='settled:singer_rian'),
        B.npc('npc_m3', 'kneel_fix', (-18.8, -19.4), (-20.6, -20.0), name='바일', talk='runaway_home', tint=[0.44, 0.36, 0.32], after='settled:runaway'),
    ]


# ------------------------------------------------------------------ 들밑 마을 · 등탑령 측량대(지하)
def sunken_folk():
    """꺼진 땅과 함께 집째 내려앉은 사람 서른하나. 있던 묻힌 마을 자리를 그대로 쓴다. 불보다 어두운 등과 빛 버섯으로 산다.
    니안에게 신발을 돌려주면(q_s02) 지붕마다 등이 걸리고 서쪽 지하실로 가는 길의 잔해가 치워진다."""
    prop, npc = B.prop, B.npc
    sol = 'q_s02'
    P = [
        prop('garden_rows', (-31.4, -17.6), 30, w=3.4), prop('glow_shrooms', (-31.6, -17.4), 0, w=1.9), prop('glow_shrooms', (-30.2, -18.6), 80, w=1.7),
        prop('glow_shrooms', (-33.0, -18.8), 160, w=1.8), prop('garden_rows', (-29.4, -20.6), 60, w=3.0), prop('laundry_line', (-46.8, -9.4), 60, r=0.3, h=1.9),
        prop('lantern', (-39.8, -13.6), 0, w=0.32, glow=[0.5, 0.7, 4.0, 'ember']),
        prop('rubble_b', (-54.2, -4.2), 60, w=4.6, until=sol), prop('ruin_beam', (-53.4, -4.6), 110, w=3.2, until=sol), prop('rubble_a', (-55.2, -3.2), 20, w=2.2, until=sol),
    ]
    for at, w in [((-41.4, -14.6), 0.4), ((-34.0, -4.6), 0.4), ((-43.0, -3.4), 0.4), ((-27.4, -12.0), 0.36), ((-52.0, -7.4), 0.36)]:
        P.append(prop('lantern', at, 45, w=w, glow=[0.6, 1.0, 6.0], after=sol))
    P += [
        npc('npc_hood', 'idle', (-37.2, -8.2), (-28, -10), name='마로', talk='maro', tint=[0.5, 0.48, 0.45], routine=['look_around']),
        npc('npc_child_f', 'idle', (-45.0, -8.1), (-43.7, -9.7), name='니안', talk='nian', tint=OCHRE, routine=['look_around']),
        npc('npc_f3', 'kneel_fix', (-32.6, -16.4), (-31.4, -17.6), name='로웬', talk='rowen', tint=SAGE),
        npc('npc_f3', 'kneel_fix', (-34.6, -18.8), (-33.0, -18.8), name='약초꾼', talk='herbalist_home', tint=[0.56, 0.6, 0.46], after='settled:herbalist'),
        npc('npc_m4', 'idle', (-47.0, -7.0), (-48.4, -6.0), tint=CLAY, routine=['look_around'], phase=0.9, lines=['위에서 물이 또 새. 그릇 좀 받쳐 놔.']),
        npc('npc_m2', 'look_around', (-28.4, -13.4), (-20, -9), tint=SLATE, routine=['idle'], phase=0.4, lines=['짐승은 이 등빛 안으로는 안 들어와. 밖에선 뛰어.']),
        npc('npc_f2', 'kneel_fix', (-41.6, -5.4), (-42, -6.5), tint=BONE, phase=1.3, lines=['통에 금이 갔네. 버섯즙은 새면 못 지워.']),
    ]
    # 아이들이 자는 방(점등사 부탁 q_c03): 벽 밑 도관을 따라 깐 잠자리 셋. 부탁을 마치면 도관 옆에 작은 네모 등이 남는다
    P += [prop('conduit_frag', (-47.2, -13.2), 45), prop('nm_w_bedding', (-45.8, -10.1), 42), prop('nm_w_bedding', (-44.9, -10.9), 48), prop('nm_w_bedding', (-44.0, -11.7), 45),
          prop('nm_w_roomlamp', (-43.7, -9.7), 45, glow=[0.7, 1.8, 6.0, 'rune'], after='c03_lit'),
          dict(npc('npc_coat_f', 'idle', (-42.0, -10.9), (-43.7, -9.7), name='에디나', talk='edina_room', tint=[0.95, 0.85, 0.7], coat=[1.2, 1.05, 0.8], after='c03_got', until='later:q_c03'), who='edina'),
          dict(npc('npc_dig', 'idle', (-41.6, -12.8), (-43.7, -9.7), name='유스트', tint=[0.8, 0.9, 1.1], after='c03_got', until='later:q_c03'), who='yust')]
    M = [dict(id='sunken_folk', type='settle', at=[-37.5, -9.5], zone='u2', name='들밑 마을', flag=sol, r=11.0, r_lit=15.0, home=[-34.0, -8.0])]
    M.append(dict(id='c03_room', type='interact', what='beacon', at=[-43.7, -9.7], yaw=45, name='등 놓을 자리', flag='c03_lit', after='c03_got', block=0))
    G = [dict(id='u2_cellar', at=[-54.4, -4.1], r=2.8, open=sol)]
    return P, M, G


def survey_camp():
    """등탑령에서 고대 문을 재러 온 다섯. 비석 셋 탁본을 가져다주면(q_s21) 문의 글이 풀리고 측량 등불이 문까지 이어진다."""
    prop, npc = B.prop, B.npc
    sol, c = 'q_s21', (44.0, -91.5)
    A = [B.circle(c, 7.2, 'ancient', id='u7_survey', edge='cave')]
    P = [
        prop('ab_desk', (42.4, -94.2), 20, w=2.4, r=0.8, h=1.2), prop('ab_lamppost', (45.0, -95.0), 45, r=0.35, h=2.9, glow=[2.5, 1.5, 9.0, 'rune']),
        prop('camp_tent', (39.2, -89.6), 70, w=4.2, r=1.7, h=2.0), prop('crate', (40.2, -86.4), 15, w=0.95, r=0.45, h=0.5), prop('sacks', (41.4, -86.0), 60, r=0.6, h=0.8),
        prop('barrel', (47.8, -94.4), 0, w=0.65, r=0.35, h=0.8),
        prop('st_transit', (48.4, -91.5), 100, r=0.45, h=1.6, glow=[1.4, 0.8, 5.0, 'rune']), prop('st_stakes', (53.2, -92.6), 14, r=0.3, h=0.9),   # g1.3.207 문까지 줄을 띄워 잰다
        npc('npc_coat_f', 'look_around', (47.2, -91.2), (59, -93), name='에디나', talk='edina', tint=[0.95, 0.85, 0.7], coat=[1.2, 1.05, 0.8], routine=['idle', 'talk'], until='c03_got&!later:q_c03'),
        npc('npc_dig', 'idle', (43.4, -92.6), (42.4, -94.2), name='유스트', talk='yust', tint=[0.8, 0.9, 1.1], routine=['look_around'], until='c03_got&!later:q_c03'),
        npc('npc_coat_m', 'look_around', (49.4, -87.6), (55, -82), tint=[0.46, 0.46, 0.5], routine=['idle'], phase=0.8, name='등탑령 호위', lines=['돌이 숨 쉬는 소리가 나. 나만 들었다고 하지 마.']),
        npc('npc_m', 'look_around', (41.0, -97.0), (36, -92), tint=[0.46, 0.46, 0.5], routine=['idle'], phase=1.6, name='등탑령 호위', lines=['저 문, 어제보다 따뜻해.']),
        *B.haul('npc_m4', (42.4, -87.0), (41.2, -87.4), (45.2, -90.6), (46.4, -90.6), tint=CLAY, phase=0.2, name='짐꾼', lines=['측량 막대만 서른 개야. 허리가 남아나나.']),
    ]
    for i, at in enumerate([(50.6, -93.6), (54.0, -95.2), (57.4, -96.0)]):
        P.append(prop('lantern', at, 0, w=0.36, glow=[0.6, 1.0, 5.5], after=sol))
    M = [dict(id='survey_camp', type='settle', at=list(c), zone='u7', name='등탑령 측량대', flag=sol, r=8.5, r_lit=11.0)]
    Z = dict(id='u7', name='등탑령 측량대', camp=True, areas=['u7_survey'])
    return A, P, M, Z


# 말 걸 수 있는 사람이 지나갈 때 흘리는 말(30자까지). 부탁이 풀린 뒤 말은 (조건, 말)
MURMUR = {
    'arin': (['기름 한 국자, 심지 두 치.'], 'q_s03', ['밝다. 밝으니까 거미줄이 다 보이네.']),
    'nor': (['열둘, 열셋. 이건 금 갔고.'],), 'vena': (['아직 쇳내는 안 나네.'],),
    'tamu': (['연기가 안 보여.'], 's03_told', ['바람 드는 쪽부터.']), 'marel': (['또 풀렸네, 이 심지.'],),
    'silent_home': (['안 꺼졌고.'],), 'kael': (['교대 시간 지났다. 누가 비었지?'],),
    'lior': (['바퀴 하나 더 갈아야겠는데.'],), 'habel': (['삼촌, 그거 먹는 거 아니야.'],), 'porter_home': (['솥 하나, 둘, 셋, 넷.'],),
    'silent_pilgrim': (['젖었어. 속까지 젖었어.'],), 'pinned_porter': (['저리 가! 솥이라고, 솥!'], 'w_pinned_porter', ['끈을 두 번 묶을걸.']),
    'trapper': (['넷은 부수고 하나는 물고 갔다.'],), 'runaway': (['거기 누구야. 나 빈손이야.'],),
    'lost_guard': (['이 바위 아까도 봤는데.'],), 'rian_home': (['쿵, 쿵, 쉬고, 쿵.'],), 'runaway_home': (['여섯 줄째.'],),
    'maro': (['머리 조심하십쇼. 거기 들보.'],), 'nian': (['움직이면 엄마가 못 찾는댔어.'], 'q_s02', ['두 번 묶었어요. 봐요.']),
    'rowen': (['셋째 줄이 또 시들었네.'],), 'herbalist_home': (['심술이는 물 주면 삐져.'],), 'edina': (['이백사십. 아니, 이백사십하나.'],), 'edina_room': (['애들 발이 차네. 여기 둬야겠다.'],),
    'yust': (['저도 이백사십 나왔어요.'],), 'singer_rian': (['첫 등은 어머니가 들고.'],), 'herbalist': (['무릎아, 조금만 더.'],),
    'fading_one': (['달다. 물이 달았어.'],)}


def murmur(props):
    for p in props:
        row = MURMUR.get(p.get('talk'))
        if row and not p.get('lines'):
            p['lines'] = row[0]
            if len(row) == 3:
                p['more'] = {row[1]: row[2]}


# ------------------------------------------------------------------ 지도에 붙이기
QUEST_ITEMS = {'f_rem2': 'item_dispatch', 'f_rem3': 'item_shoe', 'f_stele1': 'rub_1', 'f_stele2': 'rub_2', 'f_stele3': 'rub_3'}


def add_field(areas, blocks, landmarks, props, markers, zones):
    """들판에 거점 둘·상단·떠돌이를 붙인다. 돌려줌 = (groups, gates)."""
    a1, b1, p1, m1, z1 = late_village()
    a2, b2, p2, m2, z2, g2 = hanui_camp()
    p3, gr3 = caravan()
    p4, gr4 = field_wanderers()
    areas += a1 + a2
    blocks += b1 + b2
    props += p1 + p2 + p3 + p4 + camp_guests()
    murmur(props)
    markers += m1 + m2
    zones += z1 + z2
    for mk in markers:
        if mk['id'] in QUEST_ITEMS:
            mk['flag'] = QUEST_ITEMS[mk['id']]
    for lm in landmarks:
        if lm.get('id') == 'brazier':
            lm['flag'] = 'q_s03'   # 화로지기의 나무패: 화로는 꺼져 있다
    markers.append(B.find('f_brazier', 'beacon', (146.0, -102.0), '꺼진 거대 화로', vigil='brazier', flag='q_s03', wide=3.5))
    markers += [B.find('f_rub3', 'rubble', (B.STOCKADE[0] - 6.5, B.STOCKADE[1] + 8.2), '흙으로 덮은 더미', yaw=30),
                B.find('f_hid3', 'cache', (B.STOCKADE[0] - 6.5, B.STOCKADE[1] + 8.2), '흙에 묻은 약탈단 궤짝', look='raider_crate', hidden_by='f_rub3', yaw=30)]
    return gr3 + gr4, g2


def add_under(areas, props, markers, zones):
    p1, m1, g1 = sunken_folk()
    a2, p2, m2, z2 = survey_camp()
    p3, gr3, m3 = under_wanderers()
    # 묻힌 마을에 있던 이름 없는 피난민의 한마디는 그대로 두고, 이름표만 마을 사람으로
    for p in props:
        if p['m'] == 'npc' and p.get('name') == '피난민':
            p.pop('name')
    areas += a2
    props += p1 + p2 + p3
    murmur(props)
    markers += m1 + m2 + m3
    zones.insert([z['id'] for z in zones].index('u6'), z2)
    return gr3, g1
