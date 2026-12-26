"""하늬재 망명 성채(g1.3.208, 지도 id hanui_hold) — 여왕 레이네와 백성 312명이 사는 나라. 무너진 나라의 터(hama_07) 남서쪽에서 들어온다.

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


# 옷 색: 하늬재 사람은 저마다 쪽빛 기운 한 가지씩(선발대와 같은 나라), 사이사이 잿빛·흙빛
SLATE, SAGE, BONE, CLAY, DUSK = [0.6, 0.84, 1.25], [0.78, 0.92, 0.74], [1.35, 1.3, 1.15], [1.0, 0.72, 0.58], [0.72, 0.74, 0.95]


def _people(k):
    """보이는 사람 예순 남짓(백성 312명 가운데): 구역마다 하는 일이 다르다. 둘러앉는 불가는 두지 않는다."""
    P = k.person
    def child(c, r, phase, tint, lines=None, body='npc_child_m'):            # 둘레를 도는 아이(길은 막지 않는다)
        k.person(body, 'jog', (c[0] + r, c[1]), c, tint=tint, lines=lines)
        d = k.P[-1]; d.pop('r'); x, y = q(*c); d['loop'] = [x, y, r, 3.0, phase]
    # 성문: 문지기 둘, 들어오는 짐을 세는 군사
    P('npc_coat_m', 'idle', (-3.9, -53.0), (0, -60), hold='spear', tint=SLATE, coat=[0.6, 0.78, 1.1], routine=['look_around'], name='하늬재 문지기', lines=['이름을 대고 들어가시오. 나갈 때도 대고.', '등을 다 세면 문을 닫소. 그 전에 돌아오시오.'])
    P('npc_m2', 'fold_arms', (3.9, -53.0), (0, -60), tint=SLATE, routine=['idle', 'look_around'], phase=1.1, name='하늬재 문지기')
    # 안뜰: 오다의 상 앞 곡식 줄, 좌판 셋, 군사 다섯의 창 익히기, 꺼 둔 등을 닦는 사람
    P('npc_f3', 'idle', (8.2, -4.6), (8.2, -12), tint=BONE, routine=['look_around', 'talk'], name='오다', talk='oda', lines=['다음 분, 이름부터 말씀해 주십시오.'])
    P('npc_m3', 'kneel_fix', (12.6, -9.0), (13.8, -7.4), tint=SAGE, phase=0.4)
    for i, (b, an, t, ln) in enumerate((('npc_f', 'idle', DUSK, ['이레 치요. 아이가 하나 늘었어요.']), ('npc_elder', 'tired', BONE, ['줄은 짧아졌는데 자루도 작아졌어.']), ('npc_m4', 'fold_arms', CLAY, None),
                                        ('npc_f2', 'talk', SAGE, ['어제 셋째 줄 지붕 새던 거 고쳤대.']), ('npc_hood', 'idle', SLATE, None), ('npc_f4', 'look_around', CLAY, None), ('npc_m2', 'idle', BONE, None))):
        P(b, an, (8.0 - i * 0.55, -8.2 - i * 1.5), (8.2, -4.6), tint=t, routine=['look_around'] if an != 'look_around' else ['idle'], phase=i * 0.7, lines=ln)
    P('npc_merchant', 'fold_arms', (17.4, -15.8), (12, -14), routine=['idle'], lines=['냄비 때워요. 구멍은 셋까지 한 값.'])
    P('npc_f2', 'idle', (12.4, -15.4), (15, -14.6), tint=DUSK, routine=['look_around'], phase=0.9)
    P('npc_f4', 'talk', (19.6, -10.8), (15, -10.2), tint=SAGE, routine=['idle'], phase=0.3); P('npc_m', 'idle', (14.8, -10.8), (18, -10.2), tint=CLAY, routine=['fold_arms'], phase=1.6)
    for b, an, c, to, t, ln in (('npc_merchant', 'idle', (8.9, -28.4), (8.4, -26), None, ['바람길 상단이 준 소금. 한 줌씩만.']), ('npc_f', 'idle', (7.6, -24.6), (8.4, -26.6), BONE, None), ('npc_m3', 'fold_arms', (9.8, -24.0), (8.4, -26.6), SAGE, None),
                                ('npc_f4', 'talk', (3.4, -31.2), (3.6, -29), CLAY, None), ('npc_elder', 'idle', (3.2, -27.4), (3.6, -29.4), DUSK, ['등심 두 가닥만 더 주면 안 되나.']), ('npc_m', 'idle', (13.2, -25.0), (11.6, -23.4), SLATE, None), ('npc_f2', 'look_around', (10.2, -21.6), (11.6, -23.4), SAGE, None),
                                ('npc_f3', 'talk', (-1.4, -17.4), (0.2, -16.8), DUSK, ['오늘은 전하께서 뜰까지 내려오셨다며.']), ('npc_m4', 'idle', (0.2, -16.8), (-1.4, -17.4), BONE, None), ('npc_dig', 'idle', (-4.2, -27.8), (-3.6, -30), CLAY, None)):
        P(b, an, c, to, tint=t, lines=ln, routine=['look_around'] if an != 'look_around' else ['idle'], phase=(c[0] * 0.7) % 3)
    for i in range(4): P(('npc_m2', 'npc_m3', 'npc_f', 'npc_m4')[i], 'idle', (-14.5 + i * 2.2, -19.5), (-11, -24.5), hold='spear', tint=SLATE, routine=['look_around'], phase=0.5 * i, lines=['창끝이 자꾸 내려가요.'] if i == 2 else None)
    P('npc_coat_m', 'talk', (-11.2, -23.6), (-11, -19.5), tint=SLATE, coat=[0.6, 0.78, 1.1], routine=['fold_arms', 'look_around'], name='창 가르치는 군사', lines=['팔로 들지 말고 허리에 붙여.', '마흔이서 삼백을 지킨다. 한 번 더.'])
    P('npc_f3', 'kneel_fix', (11.0, 8.2), (11.4, 10.4), tint=BONE, phase=0.2, lines=['이건 우리 언니 등. 이건 옆집 아저씨 등.'])
    child((-3.5, -3.5), 3.0, 0.0, CLAY, ['잡았다! 이제 네가 밤짐승!']); child((-3.5, -3.5), 3.0, 2.2, SAGE, body='npc_child_f')
    # 살림터: 샘가, 문 앞, 빨래
    P('npc_f', 'kneel_fix', (-41.4, 1.0), (-43, 1.5), tint=SAGE, lines=['물이 어제보다 차네.']); P('npc_f2', 'idle', (-41.6, 3.2), (-43, 1.5), tint=BONE, routine=['talk', 'look_around'], phase=0.8, lines=['위층은 바람이 들어. 천을 하나 더 쳐야겠어.'])
    P('npc_f4', 'idle', (-38.2, 9.4), (-39.5, 11.5), hold='broom', tint=DUSK, phase=0.4); P('npc_elder', 'sit_ground', (-46.8, -5.6), (-41, -4), tint=CLAY, lines=['여기가 성채라고? 우리 외양간이 더 컸지.'])
    P('npc_m4', 'kneel_fix', (-45.6, 9.6), (-48, 10), tint=CLAY, phase=0.6, lines=['문이 또 안 닫혀. 돌이 내려앉나.']); P('npc_m', 'talk', (-41.2, -11.0), (-43.0, -12.4), tint=SLATE, routine=['idle'], phase=0.2); P('npc_f3', 'fold_arms', (-43.0, -12.6), (-41.2, -11), tint=SAGE, routine=['idle', 'talk'], phase=1.3)
    child((-42.0, -5.2), 1.8, 1.0, BONE, ['위층까지 누가 먼저 올라가나!'])
    # 등불 밭과 구리 세공 거리
    P('npc_elder', 'idle', (29.0, -1.6), (29.6, 1), hold='rake', tint=BONE, name='밭 가는 노인', lines=['전하께서 오늘도 새벽부터 나오셔서 등을 들여다보시더라.'])
    P('npc_f', 'idle', (31.6, -1.8), (29.0, -1.6), tint=DUSK, routine=['talk'], phase=0.6, name='젊은 어머니', lines=['추우실 텐데요. 누가 말씀 좀 드리지 그래요.'])
    P('npc_f2', 'kneel_fix', (37.0, 3.6), (37.4, 6), tint=SAGE, phase=0.9); P('npc_m3', 'idle', (28.6, 8.6), (29.6, 11), hold='shovel', tint=CLAY, phase=0.3); P('npc_m2', 'look_around', (33.5, 13.4), (37.4, 16), tint=SLATE, routine=['idle'], phase=1.4, lines=['이 등 기름은 오늘까지야.'])
    P('npc_smith', 'l_forge', (30.6, -17.4), (30.3, -16.4), hold='hammer', tint=CLAY, lines=['등갓은 얇게. 빛이 새면 순무가 굶어.']); P('npc_m4', 'kneel_fix', (35.0, -20.8), (35.4, -19), tint=SAGE, phase=0.5); P('npc_dig', 'fold_arms', (39.6, -17.4), (42.5, -15.5), tint=BONE, routine=['idle'], phase=0.2)
    # 여왕의 큰 방: 레이네와 군사 둘, 상 곁의 신하들
    P('npc_coat_f', 'idle', (0, 43.4), (0, 30), tint=BONE, coat=[0.55, 0.62, 0.86], routine=['look_around'], name='레이네', talk='reine')
    for s in (-1, 1): P('npc_coat_m', 'idle', (s * 2.7, 44.6), (s * 1.2, 30), hold='spear', tint=SLATE, coat=[0.6, 0.78, 1.1], phase=0.6 + s * 0.5)
    P('npc_elder', 'talk', (-6.9, 39.4), (-8.6, 38.6), tint=BONE, routine=['idle'], lines=['곡식은 달포치입니다. 아껴서요.']); P('npc_m3', 'idle', (-10.4, 37.4), (-8.6, 38.6), tint=DUSK, routine=['fold_arms'], phase=0.8); P('npc_f4', 'look_around', (7.0, 37.6), (8.6, 38.6), tint=SAGE, routine=['idle'], phase=0.3)
    P('npc_coat_m', 'fold_arms', (-21.6, 41.4), (-23, 43.2), tint=SLATE, coat=[0.6, 0.78, 1.1], routine=['look_around'], lines=['못이 하나 늘었어. 남쪽에 넷이 산다는군.'])
    # 숙소와 곳간
    P('npc_m4', 'sit_ground', (-27.8, -45.6), (-25, -41), tint=SLATE, lines=['교대까지 눈 좀 붙이게 둬.']); P('npc_m2', 'kneel_fix', (-18.6, -46.6), (-18.4, -48.2), tint=SLATE, phase=0.4)
    P('npc_f3', 'idle', (21.6, -45.8), (20, -48), tint=CLAY, routine=['look_around'], lines=['자루마다 세 번씩 세어요. 쥐도 이름을 적을 판이에요.'])


def _bustle(k, B):
    """빈 돌바닥 채우기(g1.3.286): 첫 캡처에서 성문 안과 안뜰 가장자리·골목이 휑했다. 곳마다 거기서 하는 일의 물건과 사람을 둔다."""
    P = k.person
    # 성문 안: 서쪽 = 들어오는 사람 이름을 적는 상과 물 끓이는 솥, 동쪽 = 바람길에서 온 수레를 부리는 자리
    for c in ((-5.6, -56.4), (5.6, -56.4), (-5.6, -45.4), (5.6, -45.4)): k.pillar('hd_lamppost', c, 0.5, glow=LAMP)
    k.solid('ab_desk', (-6.6, -50.6), 2.8, 1.2, 90, 1.0, glow=[1.7, 1.0, 6.0, 'ember'])
    k.put('cauldron', (-9.4, -54.0), 30, r=0.7, h=1.5, glow=[0.9, 1.2, 6.5, 'ember']); k.put('firewood', (-11.6, -51.6), 60, r=0.8, h=0.8); k.put('st_oilstand', (-9.8, -46.6), 40, r=1.2, h=1.8)
    P('npc_coat_m', 'idle', (-8.0, -50.6), (-4, -50.6), tint=SLATE, coat=[0.6, 0.78, 1.1], routine=['talk', 'look_around'], phase=0.5, name='이름 적는 군사', lines=['어디서 왔고 몇이오? 아이도 한 사람으로 적소.'])
    P('npc_f2', 'kneel_fix', (-9.8, -52.5), (-9.4, -54), tint=CLAY, phase=0.7, lines=['물 끓었어요. 발부터 녹이세요.'])
    for i, (b, an, t, ln) in enumerate((('npc_elder', 'tired', DUSK, ['등탑령에서 왔소. 여기 사람이었소.']), ('npc_f', 'idle', BONE, None), ('npc_m3', 'look_around', CLAY, ['우리 이름이 아직 있을까.']))):
        P(b, an, (-4.6 + (i % 2) * 0.5, -50.4 + i * 1.5), (-7, -50.8), tint=t, routine=['look_around'] if an != 'look_around' else ['idle'], phase=i * 0.8, lines=ln)
    k.solid('merchant_wagon', (9.6, -52.4), 4.4, 2.4, 80, 2.4)
    k.P += B.tied_mule(list(q(10.4, -46.4)), 325)
    for c, m, w in (((6.8, -53.6), 'crate', 0.95), ((7.0, -52.2), 'crate', 0.8), ((6.6, -50.6), 'sacks', 0), ((7.4, -49.2), 'barrel', 0.8), ((12.6, -50.2), 'sacks', 0), ((12.8, -53.4), 'barrel', 0.8), ((-11.8, -55.6), 'barrel', 0.8), ((-12.6, -47.6), 'sacks', 0)):
        k.put(m, c, 25, r=0.5, h=0.9, **({'w': w} if w else {}))
    P('npc_dig', 'kneel_fix', (5.6, -52.6), (6.8, -53.2), tint=SAGE, phase=0.3, lines=['소금 넷, 못 한 상자. 등심은 이번에도 못 구했어.'])
    # 안뜰: 등탑 밑 = 꺼진 등을 고치는 자리, 북쪽 = 장작과 물통, 서남쪽 = 짚
    k.put('scaffold', (-6.0, 3.8), 25, r=1.6, h=4.0); k.put('ab_wickrack', (-6.6, -5.0), 120, r=1.1, h=1.9, glow=[1.6, 0.9, 6.0, 'ember'])
    P('npc_m', 'kneel_fix', (-5.2, -6.6), (-6.6, -5.0), tint=CLAY, phase=0.8, lines=['심지 틀은 다 닦아 뒀어. 불씨만 오면 돼.'])
    P('npc_elder', 'idle', (-4.2, 1.6), (-6.0, 3.8), hold='broom', tint=SAGE, phase=0.1, lines=['세 해째 못 켠 등이라도 거미줄은 걷어야지.'])
    # 안뜰 한가운데: 물 긷는 샘(길 가운데를 막지 않게 등탑 쪽으로 조금 비킨다)
    k.pillar('rune_fountain', (0.4, -11.0), 1.7, 1.2); k.put('barrel', (-1.9, -12.6), 0, w=0.7, r=0.4, h=0.9); k.put('barrel', (-2.3, -11.6), 40, w=0.7, r=0.4, h=0.9)
    P('npc_f', 'kneel_fix', (-1.2, -9.4), (0.4, -11), tint=BONE, phase=0.4, lines=['두 통이면 저녁까지 써요.']); P('npc_m3', 'idle', (-2.6, -10.2), (-1.2, -9.4), tint=SLATE, routine=['talk', 'look_around'], phase=1.1, lines=['북쪽 담 밑에 새는 데가 또 있더라.'])
    P('npc_child_f', 'idle', (2.6, -9.6), (0.4, -11), tint=CLAY, routine=['look_around'], phase=0.6, lines=['저도 들 수 있어요. 반만 채우면요.'])
    k.put('firewood', (15.8, 1.8), 40, r=0.9, h=0.8); k.put('firewood', (17.2, 0.2), 55, r=0.9, h=0.8); k.put('hay_rot', (-20.6, -26.0), 20, r=1.3, h=1.8, w=2.4)
    k.solid('st_longtable', (17.0, -4.0), 3.4, 2.4, 70, 0.8, glow=[1.4, 1.0, 6.5, 'ember'])
    P('npc_f4', 'kneel_fix', (15.0, -3.4), (17, -4), tint=DUSK, phase=1.2, lines=['순무 잎도 버리지 마. 말려서 국에 넣게.']); P('npc_f', 'idle', (18.8, -5.6), (17, -4), tint=SAGE, routine=['talk', 'look_around'], phase=0.4)
    # 살림터 골목: 빨래, 장작, 화덕, 짐
    for c, d in (((-41.5, 15.0), 65), ((-43.4, -16.0), 300), ((-46.4, 1.0), 90)): k.put('laundry_line', c, d)
    for c, m, d, w in (((-38.4, 2.8), 'firewood', 90, 0), ((-46.6, 7.2), 'firewood', 80, 0), ((-38.2, -4.6), 'st_stove', 90, 0), ((-38.4, -8.4), 'crate', 10, 0.9), ((-45.8, -10.6), 'sacks', 0, 0), ((-37.6, 9.0), 'crate', 30, 0.8), ((-46.2, -3.0), 'barrel', 0, 0.8), ((-43.6, 13.2), 'sacks', 40, 0)):
        k.put(m, c, d, r=0.5, h=0.9, **({'w': w} if w else {}))
    P('npc_f', 'kneel_fix', (-39.4, -4.4), (-38.2, -4.6), tint=CLAY, phase=1.0, lines=['국은 됐는데 그릇이 모자라네. 돌아가며 먹자.'])
    # 빨래 너는 사람(줄 앞을 옮겨 다닌다) · 안뜰 장작 곁에서 패고 켜는 둘
    k.P.append(k.B.rounds('npc_f3', [('l_scoop', (-35.0, 20.8), (-35.7, 21.0)), ('l_scoop', (-35.6, 18.6), (-36.4, 18.4))], tint=SAGE, lines=['재 냄새는 세 번 삶아도 안 빠져.']))
    k.P.append(k.B.npc('npc_m4', 'idle', (11.2, -16.8), (11.2, -14.8), hold='axe', tint=CLAY, phase=0.2, lines=['등탑에 땔 건 따로 빼 뒀어. 손대지 마.']))
    k.P.append(k.B.npc('npc_m', 'idle', (15.2, -14.6), (16.4, -13.4), hold='saw', tint=SLATE, phase=0.9, lines=['못이 없어. 홈을 파서 맞춰야 해.']))
    k.P.extend(k.B.haul('npc_m2', q(-40.4, -6.6), q(-38.8, -6.6), q(-44.0, -9.2), q(-45.4, -10.0), tint=SLATE, phase=0.3))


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
    k.solid('hd_register', (9.5, -6), 5.4, 1.3, 0, 1.2, glow=[2.0, 1.6, 9.0, 'ember', 0.9])
    for c in ((4.6, -4.4), (-4.4, -14.6), (4.4, -21.0), (12.2, -20.4), (-13.0, -14.4), (1.6, 3.4)): k.pillar('hd_lamppost', c, 0.5, glow=LAMP)
    for a in (-155, -120, -60, -25, 5): k.pillar('hd_lamppost', (22.5 * math.cos(math.radians(a)), -12 + 22.5 * math.sin(math.radians(a))), 0.5, glow=LAMP)
    for s in (-1, 1): k.pillar('hd_lamppost', (s * 5.4, 12.6), 0.5, glow=LAMP); k.pillar('hd_lamppost', (s * 5.4, -34.5), 0.5, glow=LAMP)
    # 성문이 닫히던 밤 밖에 남은 사람들의 등: 켜지 않은 작은 등을 선반에 올려 두고 매일 닦는다(3막 「닫은 문」)
    for a in (118, 100): k.face('ab_lampshelf', (0, -12), 180 - a + 0, 24.2, 2.9, 0.7, 2.0)
    for c, d in (((14.6, -14.6), 300), ((17.0, -10.2), 285), ((-3.6, -30.0), 200), ((8.4, -26.6), 160), ((3.6, -29.4), 175), ((11.6, -23.4), 140)): k.solid('st_wares', c, 2.6, 1.6, d, 1.0, glow=[1.6, 0.9, 6.0, 'ember'])     # 뜰 장터 좌판
    k.solid('merchant_wagon', (-12.5, -28), 4.4, 2.4, 25, 2.4); k.solid('merchant_wagon', (18.5, -22), 4.4, 2.4, 300, 2.4)
    for c, m in (((13.6, -7.8), 'sacks'), ((14.8, -6.2), 'sacks'), ((13.4, -4.2), 'crate'), ((-9.6, -30.4), 'crate'), ((-15.8, -25.6), 'sacks'), ((-8.6, -28.6), 'barrel'), ((15.4, -24.6), 'crate'), ((20.8, -18.4), 'barrel')):
        k.put(m, c, 20, r=0.6, h=1.0, **({'w': 0.95} if m != 'sacks' else {}))
    # 창 익히는 자리: 창 거치대 둘과 찌르는 짚 더미 셋이 줄 뒤를 막는다
    k.solid('weapon_rack', (-18.6, -21.6), 2.0, 0.9, 70, 1.6); k.solid('weapon_rack', (-17.6, -17.6), 2.0, 0.9, 50, 1.6)
    for c in ((-14.6, -16.0), (-11.8, -15.4), (-9.0, -15.6)): k.put('hd_drill', c, 0, r=0.4, h=1.6)
    # ------------------------------------------------ 살림터(서쪽): 바깥 고리에 다섯 줄, 안쪽 고리에 세 줄(등을 뜰 쪽으로), 사이가 골목 마당
    for a, m, l in ((149, 'hd_row_b', 10.6), (165, 'hd_row_a', 14.6), (182, 'hd_row_a', 14.6), (198, 'hd_row_b', 10.6), (212, 'hd_row_a', 14.6)): k.face(m, (0, 0), a, 52.0, l, 5.8, 6.0, glow=DOOR)
    for a, m, l in ((155, 'hd_row_b', 10.6), (179, 'hd_row_b', 10.6), (203, 'hd_row_b', 10.6)):
        c = pol(a, 34.0); k.solid(m, c, l, 5.8, a - 270, 6.0, glow=DOOR)
    k.P += k.B.drawing('npc_f3', q(-43, 1.5), 90, tint=CLAY, lines=['저녁 전에 여섯 번은 더 길어야 해.', '첫 물은 아픈 사람들 먼저.'])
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

    _bustle(k, B)

    # 거점 표식: 담 안은 적이 들어오지 않고, 안뜰에 들어서면 플라스크가 찬다. 쓰러지면 성문 안에서 일어난다
    k.M += [dict(id='hanui_hold', type='settle', at=list(q(0, -12)), zone='h2', name='하늬재 망명 성채', r=70.0, home=list(q(0, -40)))]
    k.M += [dict(id='back', type='exit', to='hama_07', at=list(q(3, -95)), r=2.0, name='해마루 거리로')]
    _people(k)
    sector = lambda a0, a1: [list(q(*pol(a0 + (a1 - a0) * i / 16, YARD_R + 1.4))) for i in range(17)] + [list(q(*pol(a1 + (a0 - a1) * i / 16, 19.0))) for i in range(17)]
    FLOORS = [dict(style='slab', at=list(q(0, 0)), r=59.0, ash=0.45, y=0.022), dict(style='brick', at=list(q(-40, 0)), pts=sector(139, 223), ash=0.1, y=0.04), dict(style='slab', at=list(q(40, 0)), pts=sector(-43, 41), ash=0.12, y=0.04),
              dict(style='ring', at=list(q(0, -12)), r=26.8, ash=0.1, y=0.05), dict(style='altar', at=list(q(-15, -1)), r=11.5, ash=0.08, y=0.06)]
    zones = [dict(id='h0', name='성채로 오르는 길', areas=['h_road']), dict(id='h1', name='성문', areas=['h_gate']), dict(id='h2', name='안뜰', areas=['h_yard'], camp=True),
             dict(id='h3', name='살림터', areas=['h_homes'], camp=True), dict(id='h4', name='등불 밭', areas=['h_fields']),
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
                doors=k.D, areas=k.A, blocks=k.X, landmarks=[dict(id='hold_flat', look="flat", at=list(q(0, 0)), r=65.0, solid=False)], markers=k.M, zones=zones, props=k.P)
