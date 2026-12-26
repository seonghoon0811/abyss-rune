"""잿빛 들판의 서쪽 끝(ash_10): 무너진 고갯길에서 잿불 야영지 서쪽 문까지, 길 약 560m.

성훈 님 12-23 09:43 「야영지가 결국 한쪽 맵 끝에 있는 구조가 이상하다 … 왜 야영지에서부터 주인공이 시작을 할까?」
 → 「서쪽 땅을 새로 짓기」 + 「5분 이내」. 새 캐릭터는 여기 서쪽 끝에서 시작해 걸어서 야영지에 닿는다(프롤로그 「수레와 사람들」).

땅의 까닭: 왕의 길은 본래 서쪽 고개를 넘어 야영지 자리를 지나 성읍까지 이어졌다. 고개 밑에 룬 구덩이가 있어 채집꾼들이 살았고,
구덩이가 바닥나자 문을 닫았다. 더 서쪽은 산사태로 끊겼다. 길가의 역참과 등은 구덩이가 닫히며 함께 꺼졌다.
그래서 서쪽일수록 비탈과 돌이 많고, 야영지에 가까울수록 땅이 풀리며 사람이 갈던 밭이 나온다.
세력: 역참과 언덕 = 먼저 떠났다가 길에서 죽은 채집꾼(망자) / 그 사이 등이 꺼진 길 = 밤짐승 / 언덕 너머 200m = 야영지 불빛이 닿아 아무도 없음.
망자는 야영지 불에서 230m 밖에서 끝난다."""
import math

import ash_kit as K
from ash_kit import LineString, Point, unary_union

CAMP = (-14.0, -12.0)
PASS, INN, DARK, CART, HILL = (-556, -98), (-484, -50), (-372, -12), (-300, 22), (-258, -4)
START = (-575, -106)      # 새 캐릭터가 서는 자리: 등 뒤로 길을 막은 산사태가 한 화면에 든다
HEARTH = (-569.6, -102.4)  # 캐릭터를 고르는 모닥불(HearthStage). 카메라가 남동쪽에서 북서쪽을 보므로 등 뒤로 막힌 고개가 든다
MARCH = [(-417, -72), (-474, -15)]         # 군대가 지나가는 줄(PrologueTale)
W_ = lambda w: dict(w=w)
SIG = {
    'pass': [[('rock_dark_a_lo', 0, 0, 0, 1.2, 1.6), ('rubble_b', 2.6, 1.2, 40, None, 0)], [('rock_dark_b_lo', 0, 0, 60, 1.2, 1.6), ('boulder_big', 2.6, .8, 0, .9, 1.2, W_(1.9))], [('crag_a', 0, 0, 20, 1.6, 2.0)]],
    'inn': [[('st_house_stub', 0, 0, 0, 2.6, 2.4), ('barrel', 3.6, 1.2, 0, .45, 1.0, W_(.75))], [('hay_rot', 0, 0, 30, 1.1, 1.8, W_(2.6)), ('st_fence', 0, 2.6, 5, None, 0)], [('cart_wreck', 0, 0, 30, 1.5, 1.2), ('crate', 2.4, 1, 10, .5, .9, W_(.9))]],
    'dark': [[('town_lamp', 0, 0, 0, .35, 3.4), ('dead_tree_b', 3.2, 1.6, 0, .45, 6.0)], [('town_lamp', 0, 0, 90, .35, 3.4), ('stump', 2.2, 1.2, 0, None, 0)]],
    'cart': [[('sacks', 0, 0, 0, .6, .8), ('traveler_pack', 1.8, .8, 40, .6, .6)], [('sacks', 0, 0, 60, .6, .8)], [('traveler_pack', 0, 0, 0, .6, .6), ('crate', 1.6, .6, 20, .5, .9, W_(.9))]],
    'hill': [[('cairn', 0, 0, 0, .7, 1.5), ('boulder_big', 2.4, 1, 0, .9, 1.2, W_(1.9))], [('st_windbreak', 0, 0, 10, 1.0, 1.6), ('cairn', 2.6, 1, 0, .6, 1.5)]],
    'gleam': [[('hay_rot', 0, 0, 20, 1.1, 1.8, W_(2.6)), ('town_fence', 0, 2.6, 5, None, 0)], [('ld_sheaves', 0, 0, 0, .9, 1.4), ('ld_sheaves', 2.0, .8, 60, .9, 1.4)]],
}


def scr(r, b):
    """군대가 지나가는 장면(멈춰 선 자리에서 본 화면)의 가운데에서 r = 화면 오른쪽, b = 화면 위쪽(m)."""
    return (-443 + (r - b) * .7071, -48 - (r + b) * .7071)


def lay(s, P):
    pts = [(-592, -116), PASS, (-520, -72), INN, (-430, -40), DARK, (-338, 12), CART, HILL, (-206, -30), (-150, -16), (-96, 2), (-60, -4), (-24, -6)]
    s.road('king', pts, 7.5, 'road', 'bank')
    s.road('yard', [(-492, -52), (-488, -66)], 5.0, 'stone', 'ruin', soft=False)            # 역참 문 앞
    s.road('x_court', [scr(-15, 6.6), scr(16, 6.0)], 6.0, 'stone', 'ruin', soft=False)       # 역참 마당: 군대가 지나는 뒤편
    s.road('x_march', MARCH, 8.0, 'trail', soft=False)   # 군대가 줄지어 밟고 지나간 흙길(길 자국은 water.trod)
    s.road('off', [DARK, (-368, 4), (-358, 20)], 3.0)                                        # 길 밖 스무 걸음(유라)
    s.road('hearth', [(-573.2, -106.0), (-563.2, -96.0)], 8.5, 'trail')                      # 모닥불 둘레: 밟아 다진 자리(풀이 없다)
    P.zone(s, 'p_pass', '무너진 고갯길', (-660, -240, -526, 200), 'pass', 'strays', [1, 1], 0, 'crow', look='ash', edge='rocks', cover='gravel')
    P.zone(s, 'p_inn', '버려진 역참', (-526, -240, -432, 200), 'inn', 'dead', [1, 1], 0, 'burnt', edge='rocks', cover='gravel')
    P.zone(s, 'p_dark', '등이 꺼진 길', (-432, -240, -330, 200), 'dark', 'beasts', [1, 1], 0, 'pine', edge='forest', cover='moss')
    P.zone(s, 'p_cart', '빼앗긴 수레', (-330, -240, -282, 200), 'cart', 'strays', [1, 1], 0, 'caravan', edge='rocks', cover='gravel')
    P.zone(s, 'p_hill', '불빛이 보이는 언덕', (-282, -240, -214, 200), 'hill', 'dead', [1, 2], 0, 'stubble', edge='rocks')
    P.zone(s, 'p_gleam', '야영지 서쪽 빈 길', (-214, -240, -40, 200), 'gleam', 'strays', [1, 1], 0, 'gold', crop=('stubble', 'dead'))

    # 걷는 땅은 길을 따라 굽은 띠 하나: 서쪽은 고개라 좁고, 야영지 쪽으로 갈수록 풀린다. 나머지는 비탈과 숲(못 감)
    line = LineString(s.roads['king'][0])
    r = s.rng
    band = [K.lump((q.x, q.y), rad * r.uniform(.92, 1.12), r) for d in range(0, int(line.length), 9)
            for q in [line.interpolate(d)] for rad in [13 + 15 * min(1.0, d / 420)]]
    wide = [K.lump((-486, -62), 25, r), K.lump((-454, -60), 23, r), K.lump((-360, 8), 24, r), K.lump((-300, 20), 23, r), K.lump((-256, 0), 30, r), K.lump((-150, -12), 36, r), K.lump((-104, 0), 38, r)]
    s.solid.append(K.box(-700, -300, -40, 300).difference(unary_union(band + wide).buffer(3).buffer(-3)))

    beats(s), town(s), walkers(s), foes(s)


def beats(s):
    """사건 자리(마지막 pro_gate는 문이 있는 장 ash_west에). 사람이 쓰러져 누울 자리(반지름 clear)는 비워 둔다. revive = 프롤로그 도중 쓰러지면 다시 일어나는 자리."""
    for i, c, name, clear in (('pro_pass', START, '무너진 고갯길', 5), ('pro_inn', (-488, -64), '역참 문턱', 3.4), ('pro_dark', DARK, '등이 꺼지는 자리', 5), ('pro_yura', (-358, 20), '길 밖 스무 걸음', 3.4),
                              ('pro_cart', CART, '빼앗긴 수레', 4.5), ('pro_hill', HILL, '불빛이 보이는 언덕', 5)):
        s.markers.append(dict(id=i, type='spot', at=[float(c[0]), float(c[1])], name=name, **({} if i == 'pro_yura' else {'revive': True})))
        s.taken.append(Point(c).buffer(clear))
    # 등을 끈 사이 군대가 지나가는 줄(PrologueTale.march_way): 멈춰 선 자리의 화면 위쪽 7m를 가로지른다. 물건이 있으면 병사가 뚫고 지나간다
    for x in (-438, -434, -430):
        mx, my = x - 4.95, -46 + (x + 438) * .45 - 4.95
        s.taken.append(LineString([(mx - 10, my + 10), (mx + 10, my - 10)]).buffer(1.7))


def town(s):
    put, puts = s.put, s.puts
    # 고갯길: 되돌아갈 수 없게 산사태가 막았다. 남쪽에 문 닫은 구덩이, 북쪽에 품삯 창구
    for x, y, a, w in ((-592, -112, 0, 5.2), (-588, -121, 70, 4.6), (-586, -105, 140, 4.4), (-581, -112, 200, 3.4), (-582, -119, 260, 3.0)):
        put('boulder_big', (x, y), a, w * .42, 3.0, force=True, w=w)
    put('rubble_b', (-581.5, -108), 30), put('rubble_a', (-579.5, -114), 80), put('fallen_log', (-580.5, -101.5), 40)
    s.taken.append(Point(-587, -112).buffer(11))
    # 다섯이 밤을 보낸 모닥불. 앉는 자리는 HearthStage.SEATS와 맞춘다(불에서 r = 화면 오른쪽, b = 화면 안쪽)
    at = lambda r, b: (HEARTH[0] + (r - b) * .7071, HEARTH[1] - (r + b) * .7071)
    s.markers.append(dict(id='hearth', type='spot', at=list(HEARTH), name='고갯길 모닥불'))
    put('fire_pit', HEARTH, 0, .8, .5, force=True, w=1.4, fire=True)
    put('log_bench', at(-2.45, .45), 60)
    put('firewood', at(-3.5, 1.9), 100, .8, .8, force=True), put('traveler_pack', at(3.3, 1.2), 10, .5, .6, force=True)
    put('traveler_pack', at(2.7, 3.7), 130, .5, .6, force=True), put('crate', at(3.9, 2.3), 25, .5, .9, force=True, w=.8)
    # 불 뒤(화면 안쪽): 바람을 막은 천과 짐, 그 너머 무너진 고대 관문 — 캐릭터를 고르는 화면의 배경
    put('st_windbreak', at(-6.2, 4.3), 66, 1.0, 1.6, force=True)
    put('sacks', at(-4.9, 3.0), 20, .6, .8, force=True), put('crate', at(-5.3, 4.1), 60, .5, .9, force=True, w=.9)
    put('lantern', at(-4.5, 2.4), 20, w=.35, glow=[.5, .8, 4.0, 'ember'])
    put('hide_rack', at(5.3, 4.4), 30, .5, 1.6, force=True)
    put('boulder_big', at(-6.4, 9.6), 50, 1.6, 2.0, force=True, w=4.0), put('dead_tree_b', at(7.4, 9.8), 30, .45, 6.0, force=True)
    put('st_ringgate', at(1.9, 11.4), 45, 1.6, 4.0, force=True, glow=[1.6, 1.6, 9.0, 'ember', 1.4])
    put('broken_column', at(5.2, 8.6), 20, .6, 1.4, force=True), put('broken_column', at(-1.6, 10.8), 100, .6, 1.4, force=True)
    s.taken.append(Point(HEARTH).buffer(6))
    puts([('mine_support', 0, 0, 30, .9, 2.4), ('scaffold', -3.4, 1.4, 30, 1.2, 3.0), ('ld_barricade', 2.4, -1.8, 30, 1.6, 1.7), ('mine_cart', 4.6, 1.0, 100, .9, 1.0), ('dirt_heap', -1, 3.4, 0, .7, .7), ('dirt_heap', 1.2, 4.0, 60, .7, .7)], (-549, -85))
    s.taken.append(Point(-549, -84).buffer(6))
    puts([('st_house_stub', 0, 0, 20, 2.6, 2.4), ('st_longtable', 1.6, 3.6, 20, 1.2, .9), ('nm_debts', 5.0, 2.4, 45, .6, 1.6), ('crate', -2.8, 3.2, 10, .5, .9, W_(.9))], (-545, -108))
    s.taken.append(Point(-543, -106).buffer(6))
    s.find('p_rem_wage', 'remains', (-538.6, -101.6), '품삯 창구의 마지막 장부', '품삯 창구의 마지막 장부',
           '「구덩이 바닥남. 오늘로 문 닫음. 밀린 품삯은 룬으로 대신 줌.」 그 밑에 다른 글씨. 「일곱 명 먼저 떠남. 동쪽 불 있는 데로.」', look='ledger', yaw=45)
    # 역참: 북쪽에 긴 집과 마구간, 우물, 문턱은 길을 본다
    puts([('st_house_long', -5.0, -8.6, 0, 4.4, 3.4), ('st_house_round', 7.0, -8.0, 0, 3.6, 5.0), ('st_well', 12.6, .6, 0, 1.6, 2.4), ('hay_rot', -13.4, -5.6, 20, 1.2, 1.8, W_(2.8)), ('barrel', 2.4, -4.4, 0, .45, 1.0, W_(.75)),
          ('crate', 3.6, -3.8, 20, .5, .9, W_(.9)), ('banner_pole', 9.4, 1.8, 0, .35, 3.3)], (-488, -66))
    s.fence((-506, -62), (-506, -74), 'st_fence'), s.fence((-506, -62), (-498, -60), 'st_fence', skip=(1,))
    puts([('merchant_wagon', 0, 0, 160, 1.7, 2.2), ('sacks', 2.8, .8, 20, .6, .8)], (-470, -38))
    # 군대가 지나가는 역참 마당: 뒤로 묵던 긴 집과 물통, 길 이쪽에 짐승 매던 칸과 소식 기둥(화면 위는 6m 남짓만 보여서 온몸을 보일 것은 이쪽에). 왕의 길에는 문이 섰다
    put('ps_stalls', scr(-9.6, -8.6), 45, 5.2, 3.0, force=True)
    put('st_house_long', scr(7.5, 7.4), 45, 4.4, 3.4, force=True)
    put('ps_mast', scr(9.6, -6.6), 45, 1.2, 6.8, force=True)
    put('ps_trough', scr(-4.6, 4.6), 45, 1.6, .7, force=True)
    put('ps_gate', K.B.along(s.roads['king'][0], LineString(s.roads['king'][0]).project(Point(-461, -46)), 0), 100, 5.6, 4.6, force=True)
    for m_, r_, b_, a in (('sacks', -11.6, 4.2, 20), ('barrel', -12.4, 4.8, 0), ('crate', 16.0, 4.6, 30), ('hay_rot', 17.4, 6.2, 20), ('cart_wreck', -14.6, 5.0, 70), ('crate', -2.6, -10.6, 15), ('barrel', -2.0, -11.4, 0), ('hay_rot', -15.6, -11.4, 30), ('sacks', -13.4, -12.6, 60), ('ledger_stone', -13.0, -14.0, 60)):
        put(m_, scr(r_, b_), a, *((1.5, 1.2) if m_ == 'cart_wreck' else (1.1, 1.6) if m_ == 'hay_rot' else (.5, .9) if m_ not in ('rubble_b', 'fallen_log') else ()), force=True, **({'w': .8} if m_ in ('crate', 'barrel') else {'w': 2.5} if m_ == 'hay_rot' else {}))
    for r_, b_ in ((-10.5, -5.5), (2.4, 3.9), (-14.5, 3.6)):                # 징발군이 지나갈 길 곁에 꽂아 둔 횃불
        put('lv_torch', scr(r_, b_), 0, .3, 1.2, force=True)
    # 등이 꺼진 길: 길 양쪽 등이 셋씩, 모두 꺼졌다
    road = s.roads['king'][0]
    L = LineString(road)
    for x, side in ((-452, 1), (-424, -1), (-398, 1), (-352, -1), (-330, 1), (-318, -1)):
        d = min(range(int(L.length)), key=lambda k: abs(L.interpolate(k).x - x))
        put('town_lamp', K.B.along(road, d, side * 5.2), 0 if side > 0 else 180, .35, 3.4, force=True)
    # 옛길 기둥: 야영지에서 세어 열셋째부터 열아홉째까지 일곱. 등은 떼어 가고 못만 남았다(q_c02 열아홉째 기둥). 부탁이 시작될 때 표식을 쓴다
    for k in range(7):
        d0 = min(range(int(L.length)), key=lambda j: abs(L.interpolate(j).x - (-352 - k * 30)))
        for dd in (0, 4, -4, 8, -8, 12, -12):
            c = K.B.along(road, d0 + dd, (4.7 if k % 2 else -4.7))
            if s.free(c, .7, road=False):
                break
        put('fw_post', c, 0, .5, 3.2, force=True)
        s.markers.append(dict(id='west_post_%d' % (13 + k), type='spot', at=[round(c[0], 1), round(c[1], 1)], name='옛길 기둥'))
    # 빼앗긴 수레: 징발군이 세워 두고 지키는 자리(수레·묶인 사람·횃불은 화면 쪽 PrologueTale·AmbushView). 짐은 꺼내 한쪽에 줄지어 놓았다
    puts([('crate', 6.6, -4.6, 20, .5, .9, W_(.9)), ('crate', 7.7, -4.2, 20, .5, .9, W_(.9)), ('crate', 8.8, -3.8, 20, .5, .9, W_(.9)), ('sacks', 9.4, .6, 30, .6, .8), ('barrel', 7.4, 7.0, 0, .45, 1.0, W_(.75))], CART)
    s.find('p_rem_cart', 'remains', (-305.6, 13.6), '징발군의 셈판', '징발군의 셈판',
           '얇은 쇠판에 숫자만 적혀 있다. 「일곱. 역참에서 둘 씀, 엿새 치. 둘 먼저 보냄. 셋 남음, 아흐레 치.」 밑에 도장이 찍혔다. 여섯째 성채.', look='stele_ledger', yaw=30)
    # 언덕 끝: 야영지 파수가 세운 첫 불. 여기서부터 빛이 이어진다
    lit = dict(glow=[4.3, 1.3, 11.0, 'ember'])
    for c, y in (((-222, -18), 200), ((-168, -30), 120), ((-114, 10), 60), ((-72, -14), 90)):
        put('st_lamptower', c, y, .7, 5.0, force=True, **lit)
    for x in range(-196, -52, 26):
        d = min(range(int(L.length)), key=lambda k: abs(L.interpolate(k).x - x))
        s.light(K.B.along(road, d, 5.4 if (x // 26) % 2 else -5.4))
    for x, y, a in ((-216, -34, 70), (-215, -14, 80), (-214, -9, 95)):
        put('st_stakes', (x, y), a, .5, 1.0, force=True, w=4.4)
    puts([('fire_pit', 0, 0, 0, .8, .5, dict(w=1.4)), ('firewood', 2.0, 1.4, 20, .8, .8), ('weapon_rack', -1.6, 1.8, 200, .6, 2.0)], (-212, -40))
    for i, c, n in (('p_lamp_inn', (-468, -52), '버려진 역참'), ('p_lamp_dark', (-384, -26), '등이 꺼진 길'), ('p_lamp_hill', (-232, -34), '불빛이 보이는 언덕'), ('p_lamp_road', (-128, -22), '야영지 서쪽 길')):
        s.lamp(i, c, n)


def clear_view(m):
    """모닥불 앞(화면 아래쪽)에 선 큰 바위는 첫 장면을 가리므로 뺀다. 다 놓은 뒤에 빼야 다른 물건 자리가 안 바뀐다."""
    m['props'] = [p for p in m['props'] if not (p['m'] == 'crag_a' and Point(p['at'][:2]).distance(Point(HEARTH)) < 24)]


def walkers(s):
    """빈 길에는 사람 흔적만: 야영지 사람들이 갈다 접은 밭."""
    s.fields((-148, -34), 4, 1, 1, 30, 17, lambda i, j, r: 'stubble')
    s.fields((-122, 24), -5, 2, 1, 26, 18, lambda i, j, r: ('dead', 'stubble')[i])


def foes(s):
    """먼저 떠난 채집꾼들(망자)과 밤짐승. 자리를 정해 둔다: 역참 10 · 등이 꺼진 길 6 · 언덕 25."""
    h, b, d = ['husk', ''], ['beast', ''], ['hound', '']
    for i, c, mobs in (('p_foe_inn1', (-497, -50), [h, h]), ('p_foe_inn2', (-478, -46), [h] * 4), ('p_foe_inn3', (-466, -58), [h] * 4),
                       ('p_foe_dark1', (-350, -4), [d, d, b]), ('p_foe_dark2', (-344, 20), [b, b, d]),
                       ('p_foe_hill1', (-268, 6), [h] * 5), ('p_foe_hill2', (-262, -14), [h] * 5), ('p_foe_hill3', (-254, 8), [h] * 5), ('p_foe_hill4', (-250, -10), [h] * 5), ('p_foe_hill5', (-246, 0), [h] * 5)):
        s.markers.append(dict(id=i, type='reward', reward='pack', at=[float(c[0]), float(c[1])], name='', mobs=mobs))


def road_foes(m):
    """수레를 끌고 가는 길의 밤짐승 7(언덕 망자와 70m, 야영지 서쪽 문과 60m 넘게 떨어뜨림). 꾸밈을 다 놓은 뒤에 더해야 길가 물건 자리가 바뀌지 않는다."""
    b, d = ['beast', ''], ['hound', '']
    for i, c, mobs in (('p_foe_road1', (-164, 2), [d, d, b]), ('p_foe_road2', (-134, -8), [d, d, b, b])):
        m['markers'].append(dict(id=i, type='reward', reward='pack', at=[float(c[0]), float(c[1])], name='', mobs=mobs))
