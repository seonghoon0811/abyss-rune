"""고대 룬 기관과 야영지의 밤(5막 메인 q_m11~q_m14, 부탁 q_s06b q_s10b q_s11b q_s16): 다 지은 땅에 사람·싸움 자리·물건을 더한다.

  cog_01 발굴꾼 쉼터 · cog_02 주조 명부 첫 장 · cog_03 거푸집 아홉 줄, 손을 펴는 거상, 만들다 만 거상 · cog_04 승강 장치 · cog_06 방울을 단 뼈
  foundry_01 명령판, 쇳물 길 둘, 깨어난 거상, 잠금쇠 · cistern_01 물마개, 언 물마개 둘, 얼음 벽, 얼음 군주 · tomb_01 안전모, 맹세문, 바르곤, 빈 관
  ash_02 늦불 마을이 비는 밤: 눈을 감고 걷는 사람들과 매듭 묶인 등 셋, 등탑 밑의 키난 · ash_01 초소 길의 하론, 북문을 맡은 보리
땅은 cog_maps·outer_maps가 짓는다. scenes.Late로 장 끝에 더하기만 한다."""
import math

import scenes
from chain_story import WORN, _person
from glim_story import BODY, _boss, _named
from hama_favors import _pack
from hama_story import _face

BASA, OLD = [.62, .50, .36], [.50, .47, .42]
KINAN = [.46, .44, .42]
NIGHT = 'm14_arin'          # 이 밤부터 늦불 마을은 빈다
MACHINE = [['colossus', 'elite'], ['resonator', ''], ['resonator', ''], ['drone', ''], ['drone', ''], ['drone', ''], ['drone', ''], ['resonant', ''], ['resonant', '']]


def _wild(d):
    d['wild'] = 1
    return d


def _brazier(s, at, flag, glow=(2.0, 6.0, 24.0, 'ember'), after=None):
    """피우기 전의 화로와 타는 화로를 겹쳐 둔다."""
    s.put('ash_brazier', at, 0, .8, 1.0, force=True, until=flag, **({'after': after} if after else {}))
    s.put('ash_brazier', at, 0, .8, 1.0, force=True, after=flag, blaze=[1.0, .9, 1.4], glow=list(glow))


def camp(m):
    """cog_01 발굴꾼 쉼터: 파묻힌 사슬 고리 안쪽의 천막들. 바사와 늙은 발굴꾼, 다친 사람들."""
    s = scenes.Late(m)
    fire = (241.6, 309.0)
    basa = (249.6, 297.0)
    # 승강 장치 앞에 가 있는 동안(12b 끝 ~ 13)에는 여기 없다
    for after, until in (('q_m10c', 'm12b_boss'), ('q_m13', None)):
        d = _person(s, 'npc_f3', 'idle', basa, (256, 304), block=False, name='바사', tint=BASA, routine=['look_around', 'fold_arms'], after=after, talk='basa', **({'until': until} if until else {})); _wild(d)
    for after, until in (('q_m10c', 'm12b_boss'), ('q_m12b', None)):
        d = _person(s, 'npc_elder', 'l_sg_idle', (245.0, 299.6), basa, block=False, name='늙은 발굴꾼', tint=OLD, after=after, talk='digger', **({'until': until} if until else {})); _wild(d)
    # 안전모를 돌려주는 밥때: 바사는 불가에 있다
    s.put('crate', (244.2, 306.4), 30, force=True, after='m13_will')
    d = _person(s, 'npc_f3', 'idle', (245.0, 307.6), fire, block=False, name='바사', tint=BASA, after='m13_will&!q_m13', talk='basa_box'); _wild(d)
    for i, (r, a, anim) in enumerate(((3.2, 95, 'l_sg_idle'), (3.0, 140, 'l_sg_rest'), (3.3, 190, 'l_sg_cold'), (3.1, 240, 'l_sg_idle'), (3.4, 20, 'l_sg_rest'))):
        b = math.radians(a)
        d = _person(s, BODY[(i * 3 + 2) % 10], anim, (fire[0] + r * math.cos(b), fire[1] + r * math.sin(b)), fire, block=False, name='발굴꾼', tint=WORN[i % 6], phase=round(i * .4, 2)); _wild(d)
    # 다리를 다친 사람들: 천막 앞에 누워 있거나 앉아 있다. 승강 장치가 돌면 하나씩 옮겨 간다
    for i, (x, y) in enumerate(((239.0, 292.4), (241.2, 289.8), (244.4, 287.8), (252.6, 286.4), (255.4, 286.8), (234.4, 299.0))):
        d = _person(s, BODY[(i * 7 + 1) % 10], ('l_sg_rest', 'l_sg_gloom', 'l_sg_cold')[i % 3], (x, y), basa, block=False, name='다리를 다친 발굴꾼', tint=WORN[(i + 2) % 6], phase=round(i * .5, 2), **({'until': 'cog_lift'} if i < 3 else {})); _wild(d)
        s.put('traveler_pack', (x + .9, y - .9), 40 * i, force=True)
    for i, (at, to, body, anim) in enumerate((((258.4, 292.0), (265, 287), 'npc_m4', 'crouch'), ((262.0, 291.0), (265, 287), 'npc_m2', 'crouch'), ((236.4, 304.4), (234, 307), 'npc_m3', 'tired'), ((253.0, 309.6), (266, 314), 'npc_hood', 'look_around'))):
        d = _person(s, body, anim, at, to, block=False, name='발굴꾼', tint=WORN[(i + 4) % 6], phase=round(i * .6, 2)); _wild(d)


def belts(m):
    """cog_02 거꾸로 흐르는 띠: 띠를 지키는 기계와 명부 첫 장."""
    s = scenes.Late(m)
    _pack(s, 'm11_g1', (938.0, 291.0), '띠를 지키는 기계', 'vault', 'm11_ask', [list(x) for x in MACHINE])
    s.put('cg_desk', (940.6, 281.0), 45, .8, 1.0, force=True)
    s.find('m11_first', 'remains', (941.8, 282.4), '주조 명부 첫 장', text='「사슬 아홉 줄. 어디에 쓰는지 묻지 말 것. 물어본 사람은 그날로 내보냈음. 주문한 곳, 탑의 학파.」', look='none', verb='첫 장 읽기', flag='m11_first', after='m11_g1', block=0, wide=.8)


def gate(m):
    """cog_03 거푸집 아홉 줄 · 손을 쥔 거상(손잡이를 당기고 버티면 편다) · 만들다 만 거상(q_s16)."""
    s = scenes.Late(m)
    s.find('m11_molds', 'remains', (1757.6, 457.4), '아홉 줄의 거푸집', text='같은 모양이 아홉 줄이다. 여덟 줄은 비었고 아홉째에는 식은 쇳물이 반쯤 차 있다. 요새를 지나간 짐도 아홉이었다', look='none', verb='거푸집 살피기', flag='m11_molds', after='m11_first', block=0, wide=1.0)
    s.put('or_ninemolds', (1755.4, 455.2), 45, force=True)
    for k in (-3.2, 0, 3.2):
        s.put('blocker', (1755.4 + k * .707, 455.2 - k * .707), 0, 1.6, .6, force=True)
    _pack(s, 'm11_g2', (1746.0, 470.0), '거푸집을 도는 기계', 'vault', 'm11_first', [list(x) for x in MACHINE])
    s.markers.append(dict(id='m11_hand', type='interact', what='bell', at=[1530.4, 168.6], yaw=45, name='거상의 손을 펴는 손잡이', flag='m11_hand', after='m11_molds', block=0, wide=1.0, verb='손잡이 당기기', look='none', vigil='cog_hand', sound='world/rune_window'))
    s.put('kp_lever', (1531.6, 167.6), 45, force=True)
    s.put('fy_hand', (1525.6, 171.4), 45, 2.0, 3.0, force=True)   # 등을 보인 거상(cg_back)의 손. 명부 끝 장을 쥐고 있다
    s.put('wd_tablet', (1527.3, 173.0), 30, force=True, after='m11_hand&!m11_last')
    s.find('m11_last', 'remains', (1527.8, 173.6), '손안에 있던 주조 명부 끝 장', text='「여덟 줄 완성. 쓰는 곳, 하늘. 아홉째 줄은 숨 쉬는 것으로 엮으면 버틴다는 의견. 예: 사람 천이백 명. 버릴 것. 의견 올린 자, 막내 기술자 키난.」', look='none', verb='끝 장 꺼내기', flag='m11_last', after='m11_hand', block=0, wide=1.0)
    # 만들다 만 거상: 명령판 셋
    c = (1556.0, 214.0)
    s.put('fy_hand', c, 45, 2.0, 3.0, force=True)
    s.find('s16_plate', 'remains', (c[0] + 3.0, c[1] + 2.4), '거상 가슴의 명령판', text='「사람을 손에 태워 위로」까지 새겨져 있고 그 뒤는 비었다. 새기던 바늘이 마지막 글자에 꽂혀 있다', look='none', verb='명령판 읽기', flag='s16_plate', after='s16_ask', block=0, wide=.9)
    for n, (x, y) in enumerate(((-7.0, 5.0), (1.0, 10.0), (8.0, 3.0)), 1):
        at = (c[0] + x, c[1] + y)
        s.put('fy_board', at, 45, .6, 1.4, force=True)
        s.markers.append(dict(id='s16_p%d' % n, type='interact', what='bell', at=[at[0] + 1.2, at[1] + 1.2], yaw=45, name='%s 명령판' % ('첫째', '둘째', '셋째')[n - 1], flag='s16_p%d' % n, after='s16_plate', block=0, wide=.9, verb='명령 새기기', look='none', vigil='carve_%d' % n, sound='world/rune_window'))
    d = _person(s, 'npc_child_m', 'l_sg_cold', (c[0] + .3, c[1] + .3), (c[0] + 5, c[1] + 5), block=False, name='어린 발굴꾼', tint=WORN[2], after='s16_ask&!s16_p3', talk='digger_boy'); _wild(d); d['y'] = 2.3   # 쥐려다 멎은 손 위에 올라앉아 있다
    d = _person(s, 'npc_child_m', 'idle', (c[0] + 4.4, c[1] + 4.8), (c[0] + 9, c[1] + 9), block=False, name='어린 발굴꾼', tint=WORN[2], after='s16_p3&!later:q_s16', talk='digger_boy_low'); _wild(d)


def lift(m):
    """cog_04 승강 장치: 손잡이를 당기면 돌기 시작하고, 바사가 다친 사람들을 데려온다."""
    s = scenes.Late(m)
    s.markers.append(dict(id='cog_lift', type='interact', what='remains', text='감개가 천천히 돌기 시작했다. 판이 흔들리고 위쪽 어둠에서 사슬이 내려온다', at=[305.4, 888.6], yaw=45, name='승강 장치 손잡이', flag='cog_lift', after='q_m11', need='m12b_open', say='손잡이가 꿈쩍도 안 한다. 용광로의 힘과 저수조의 물이 다 있어야 돈다', block=0, wide=1.0, verb='손잡이 당기기', look='none', sound='world/rune_window'))
    s.put('cg_plate', (292.0, 892.0), 0, force=True, after='cog_lift', glow=[2.4, 4.0, 30.0, 'rune'])
    d = _person(s, 'npc_f3', 'idle', (300.6, 903.0), (293, 893), block=False, name='바사', tint=BASA, routine=['look_around'], after='m12b_boss&!m13_will', talk='basa_lift'); _wild(d)
    d = _person(s, 'npc_elder', 'tired', (303.4, 900.8), (293, 893), block=False, name='늙은 발굴꾼', tint=OLD, after='m12b_boss&!q_m12b', talk='digger_lift'); _wild(d)
    for i, (x, y) in enumerate(((290.0, 905.0), (287.6, 902.4), (294.0, 908.0), (308.4, 898.4))):
        d = _person(s, BODY[(i * 7 + 1) % 10], ('l_sg_rest', 'l_sg_gloom', 'l_sg_cold')[i % 3], (x, y), (293, 893), block=False, name='다리를 다친 발굴꾼', tint=WORN[(i + 2) % 6], phase=round(i * .5, 2), after='cog_lift'); _wild(d)
        s.put('traveler_pack', (x - .9, y + .8), 50 * i, force=True, after='cog_lift')


def quiet(m):
    """cog_06 빈 이름의 홀: 방울을 단 뼈(q_s10b). 방울을 집으면 기계들이 소리로 모여든다."""
    s = scenes.Late(m)
    s.put('ash_huddle', (1434.0, 836.0), 45, .5, 1.0, force=True)
    s.find('s10b_bell', 'remains', (1435.4, 837.4), '방울을 단 뼈', text='벽에 기대앉은 뼈의 손목에 방울이 묶여 있다. 안쪽에 일곱이라고 새겨져 있다. 풀어 내자 소리가 났다', look='none', verb='방울 풀기', flag='s10b_bell', after='s10b_ask', block=0, wide=.9)
    _pack(s, 's10b_out', (1450.0, 852.0), '방울 소리에 온 기계', 'vault', 's10b_bell', [list(x) for x in MACHINE] + [['drone', ''], ['resonator', 'elite']], rush=1)


def foundry(m):
    """foundry_01: 명령판 → 쇳물 길 둘 → 깨어난 거상 → 용광로 잠금쇠."""
    s = scenes.Late(m)
    _pack(s, 'm12a_g1', (76.0, -44.0), '첫 번째 손을 지키는 기계', 'vault', 'm12a_ask', [list(x) for x in MACHINE])
    s.put('fy_palm', (95.0, -208.0), 45, 2.2, 3.0, force=True)   # 매달린 팔 밑에 세워 둔 손바닥: 난간 구멍을 보고 말한다
    s.find('m12a_board', 'remains', (67.4, -51.4), '거상의 명령판', text='「하나. 사람을 보면 손에 올릴 것.」 둘째 줄부터는 새기다 말았다. 거상은 올린 다음에 무엇을 할지 모른다', look='none', verb='명령판 읽기', flag='m12a_board', after='m12a_g1', block=0, wide=.9)
    s.markers.append(dict(id='m12a_hands', type='spot', at=[99.0, -203.6], name='매달린 손들'))
    for n, (at, name) in enumerate((((160.0, -126.4), '쇳물 길의 손바퀴'), ((92.0, -196.0), '매달린 손 밑의 손바퀴')), 1):
        s.put('kp_valve', at, 45, 1.2, 2.4, force=True)
        mk = dict(id='m12a_v%d' % n, type='interact', what='bell', at=[at[0] + 1.6, at[1] + 1.6], yaw=45, name=name, flag='m12a_v%d' % n, after='m12a_board', block=0, wide=1.0, verb='손바퀴 돌리기', look='none', sound='world/rune_window')
        if n == 1:
            _pack(s, 'm12a_g2', (at[0] + 8, at[1] + 6), '쇳물 길을 지키는 기계', 'vault', 'm12a_board', [list(x) for x in MACHINE] + [['colossus', 'elite']])
            mk.update(after='m12a_g2', what='remains', text='손바퀴가 돌아가고 쇳물이 거상의 바닥 쪽으로 흐르기 시작했다')
        else:
            mk['vigil'] = 'metal_two'
        s.markers.append(mk)
    for i, at in enumerate(((82.0, -316.8), (104.6, -339.4))):   # 쇳물이 거상의 바닥까지 흘러온다
        s.put('ember_slab', at, 45, after='m12a_v%d' % (i + 1), glow=[1.2, 5.0, 26.0, 'ember'])
    _named(s, 'm12a_boss', (94.75, -329.5), '깨어난 거상 마흔하나', 'vault', 'm12a_v1&m12a_v2', _boss('colossus_41', [['colossus', 'elite'], ['colossus', 'elite'], ['resonator', 'elite'], ['drone', ''], ['drone', '']]))
    s.put('kp_lever', (176.4, -291.8), 45, force=True)
    s.find('m12a_latch', 'remains', (177.4, -291.0), '용광로의 잠금쇠', text='잠금쇠가 풀리고 벽 속에서 뜨거운 것이 흐르기 시작했다. 땔감 넣는 구멍은 텅 비어 있다', look='none', verb='잠금쇠 풀기', flag='m12a_latch', after='m12a_boss', block=0, wide=1.0)


def cistern(m):
    """cistern_01: 첫 물마개 → 언 물마개 둘(불을 피우고 버틴다) → 얼음 벽 → 얼음 군주 → 마지막 물마개. 뒤에 아이(q_s11b)."""
    s = scenes.Late(m)
    ice = [['brute', 'elite'], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['lunger', ''], ['lunger', ''], ['husk_priest', '']]
    _pack(s, 'm12b_g1', (82.0, -62.0), '얼어붙은 일꾼들', 'sunken', 'm12b_ask', [list(x) for x in ice])
    s.find('m12b_p1', 'remains', (90.4, -69.4), '첫 물마개', text='물마개가 반 바퀴 돌고 물이 한 뼘 흐르다가 다시 얼었다. 안쪽 물마개들까지 녹여야 한다', look='none', verb='물마개 돌리기', flag='m12b_p1', after='m12b_g1', block=0, wide=1.0)
    for n, (at, name) in enumerate((((166.4, -282.0), '얼어붙은 물마개 앞 화로'), ((150.0, -302.0), '안쪽 물마개 앞 화로')), 1):
        _brazier(s, at, 'm12b_f%d' % n)
        s.markers.append(dict(id='m12b_f%d' % n, type='interact', what='beacon', at=[at[0] + 1.2, at[1] + 1.2], yaw=45, name=name, flag='m12b_f%d' % n, after='m12b_p1', block=0, wide=.9, vigil='ice_fire_%d' % n))
    s.markers.append(dict(id='ice_wall', type='spot', at=[-93.6, -73.6], name='스물셋의 벽'))
    _named(s, 'm12b_boss', (-158.4, -130.1), '저수조의 얼음 군주', 'sunken', 'm12b_wall', _boss('ice_lord', [['brute', 'elite'], ['brute', 'elite'], ['husk_priest', 'elite'], ['lunger', ''], ['lunger', '']]))
    s.find('m12b_open', 'remains', (-173.6, -112.4), '마지막 물마개', text='물마개가 열리고 물이 쏟아진다. 얼음 벽의 가장 작은 사람이 손가락을 움직였다', look='none', verb='물마개 열기', flag='m12b_open', after='m12b_boss', block=0, wide=1.0)
    # 눈을 뜬 아이
    d = _person(s, 'npc_child_m', 'idle', (-97.4, -70.2), (-90, -76), block=False, name='얼음 속의 아이', tint=[.62, .72, .80], size=1.55, after='m12b_open&!s11b_fire', talk='ice_child'); _wild(d)
    fire = (-91.0, -77.0)
    _brazier(s, fire, 's11b_fire', after='q_m12b')
    s.markers.append(dict(id='s11b_fire', type='interact', what='beacon', at=[fire[0] + 1.2, fire[1] - 1.0], yaw=45, name='얼음 벽 앞의 화로', flag='s11b_fire', after='s11b_see', block=0, wide=.9, vigil='ice_child'))
    d = _person(s, 'npc_child_m', 'tired', (-94.6, -73.6), (-90, -78), block=False, name='키 큰 아이', tint=[.62, .72, .80], size=1.55, after='s11b_fire&!later:q_s11b', talk='ice_child_out'); _wild(d)
    d['walks'] = [dict(on='s11b_eye', wait=1.2, path=[[-86.0, -66.0], [-70.0, -44.0]], gone=True)]


def tomb(m):
    """tomb_01: 백성의 관 사이 → 기록고 앞 안전모 → 맹세문 → 바르곤 → 빈 관. 벽의 글씨(q_s06b)."""
    s = scenes.Late(m)
    dead = [['faceless_shield', 'elite'], ['garrison_husk', ''], ['garrison_husk', ''], ['garrison_husk', ''], ['garrison_husk', ''], ['garrison_husk', ''], ['garrison_archer', ''], ['garrison_archer', '']]
    _pack(s, 'm13_g1', (174.0, -138.0), '백성의 관을 지키는 병사', 'garrison', 'm13_ask', [list(x) for x in dead], stand=dict(cols=4, gap=2.2, face=135))
    _pack(s, 'm13_g2', (322.0, -282.0), '왕의 문을 지키는 병사', 'garrison', 'm13_ask', [list(x) for x in dead] + [['faceless_shield', 'elite']], stand=dict(cols=5, gap=2.2, face=135))
    s.put('ash_huddle', (252.6, -124.2), 200, .5, 1.0, force=True, after='m13_ask')
    s.find('m13_helmet', 'remains', (251.2, -125.6), '요즘 만든 안전모', text='안쪽에 글이 있다. 「우두머리, 나 원망 안 하니까 다른 사람들이나 잘 챙겨요. 하센.」', look='none', verb='안전모 집기', flag='m13_helmet', after='m13_ask', block=0, wide=.9)
    s.find('m13_oath', 'remains', (238.2, -128.0), '여섯 왕의 맹세문', text='「해가 떨어진 날의 일을 어디에도 적지 않는다. 묻는 사람에게는 모른다고 한다. 불지기 한 사람만 기억한다.」 일곱 이름 가운데 불지기의 이름만 긁혀 있다', look='none', verb='맹세문 읽기', flag='m13_oath', after='m13_helmet', block=0, wide=1.2)
    _named(s, 'm13_king', (-132.94, -169.7), '묘지의 군주 바르곤', 'garrison', 'm13_oath', _boss('bargon', [['faceless_shield', 'elite'], ['faceless_shield', 'elite'], ['garrison_archer', 'elite'], ['garrison_archer', 'elite']]))
    s.find('m13_will', 'remains', (-144.6, -181.4), '왕의 빈 관', text='관 안쪽에 새긴 글. 「백성에게 알리자고 했다. 알면 서로 등불을 뺏으려 싸울 것이라기에 대답하지 못했다. 다시 의논할 사람들은 문을 닫아걸고 정하지 말기를.」', look='none', verb='관 안쪽 읽기', flag='m13_will', after='m13_king', block=0, wide=1.2)
    s.find('s06b_wall', 'remains', (89.6, -228.6), '벽을 긁어 쓴 글씨', text='「여기도 우리 식구들은 없다. 더 내려가 본다. 빌린 등을 깨뜨렸다. 꼭 돌려준다고 했는데 어쩌나.」 묘소의 글씨보다 많이 떨렸다', look='none', verb='탁본 뜨기', flag='s06b_wall', after='s06b_ask', block=0, wide=1.0)
    s.put('nm_glass', (90.6, -227.4), 60, force=True, after='s06b_ask')


def late(m):
    """ash_02 늦불 마을이 비는 밤. 길가의 등 셋에 매듭이 묶여 있고, 길에서 자던 사람들이 그 불만 보고 걷는다. 매듭을 끊으면 멈춘다."""
    s = scenes.Late(m)
    for p in s.props:
        if p['m'] == 'npc' and math.dist(p['at'][:2], (1300, 114)) < 46 and 'kinan_late' != p.get('talk'):   # 온 마을이 빈다
            if p.get('until') is None:
                p['until'] = NIGHT
    lamps = ((1226.0, 97.0), (1186.0, 95.0), (1146.0, 93.0))
    for n, at in enumerate(lamps, 1):
        s.put('ab_lamppost', at, 45, .35, 3.0, force=True, after='%s&!m14_k%d' % (NIGHT, n), glow=[3.0, 6.0, 24.0, 'ember'])
        s.put('ab_lamppost', at, 45, .35, 3.0, force=True, after='m14_k%d&!later:q_m14' % n)
        s.markers.append(dict(id='m14_k%d' % n, type='interact', what='remains', text='세 번 감고 한 번 접은 매듭을 끊었다. 불이 꺼지고 걷던 사람들이 멈춘다', at=[at[0] + 1.0, at[1] + 1.2], yaw=45, name='세 번 감은 매듭의 등', flag='m14_k%d' % n, after=NIGHT, block=0, wide=1.0, verb='매듭 끊기', look='none', sound='world/rune_window'))
        _pack(s, 'm14_b%d' % n, (at[0] - 9, at[1] + 11), '어두워진 길로 온 밤짐승', 'beasts', 'm14_k%d' % n, [['beast_alpha', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', '']] + [['rift_beast', 'elite']] * (n - 1), rush=1, lv=49)
        for i in range(3):
            x, y = at[0] + 13 + i * 3.4, at[1] + 5.0 + (i % 2) * 1.6
            d = _person(s, BODY[(n * 3 + i * 4) % 10], 'idle', (x, y), (x - 10, y), block=False, name='길에서 자던 사람', tint=WORN[(n + i) % 6], phase=round(i * .4, 2), after=NIGHT + '&!later:q_m14', **({'talk': 'walker_1'} if n == 3 and i == 0 else {})); _wild(d)
            sit = ('l_sg_cold', 'l_sg_gloom', 'l_sg_rest')[i]
            d['walks'] = [dict(on='m14_see', wait=round(.3 + i * .7, 1), path=[[x - 34 - i, y - .6]], face=180, anim='idle', halt='m14_k%d' % n, still=sit)]
    # 등탑 밑의 키난
    d = _person(s, 'npc_hood', 'crouch', (1303.6, 116.6), (1300, 114), block=False, name='키난', tint=KINAN, after=NIGHT + '&!m14_kinan', talk='kinan_late'); _wild(d)
    # 자다가 나간 자리: 문가에 떨어진 이불과 엎어진 그릇, 솥은 아직 끓는다
    for m_, x, y, yaw in (('nm_w_bedding', 1294.4, 108.2, 20), ('nm_w_bedding', 1291.4, 109.4, 80), ('nm_w_bedding', 1292.0, 119.6, 140), ('nm_w_bedding', 1304.6, 120.6, 40), ('nm_w_bedding', 1309.0, 115.6, 200)):
        s.put(m_, (x, y), yaw, force=True, after=NIGHT)


def camp_night(m):
    """ash_01: 북문의 아린 → 초소 길의 하론 → 북문을 맡은 보리. 그 뒤 하론은 없다."""
    s = scenes.Late(m)
    gate = (-1.4, -16.6)
    for p in list(s.props):
        if p.get('talk') == 'gatekeeper' and p.get('after') == 'q_m08':
            p['after'] = 'q_m08&!m14_kinan'
        if p.get('talk') == 'freed_one':
            p['until'] = 'm14_kinan'
    d = _person(s, 'npc_f2', 'tired', (1.6, -19.0), gate, block=False, name='아린', after='m14_ask&!m14_kinan', talk='arin_gate', tint=WORN[1]); _wild(d)
    # 초소 길: 부서진 등과 등 기둥에 기대앉은 하론
    post = (74.0, -21.0)
    _pack(s, 'm14_road', (92.0, -30.0), '초소 길에 모인 밤짐승', 'beasts', 'm14_kinan', [['beast_alpha', 'elite'], ['beast_alpha', 'elite'], ['rift_beast', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', '']], lv=49)
    s.put('ab_lamppost', (79.4, -16.8), 45, .35, 1.0, force=True, after='m14_kinan&!later:q_m14')
    s.put('lantern', (77.6, -14.6), 200, force=True, after='m14_kinan&!q_m14', glow=[.5, 3.0, 11.0, 'ember'])
    d = _person(s, 'npc_coat_f', 'l_sg_gloom', (78.4, -16.0), (72, -10), block=False, name='문지기', after='m14_kinan&!m14_haron', talk='haron_road', tint=[.52, .56, .6], coat=[.85, .8, .74], look=[.9, .84, .78, 1.0, 1.0, 1.0], size=1.01); _wild(d)
    for m_, x, y, yaw in (('nm_h_axe', 80.6, -14.8, 70), ('nm_glass', 79.8, -18.2, 40), ('ash_lying_a', 86.0, -21.0, 130)):
        s.put(m_, (x, y), yaw, force=True, after='m14_kinan&!later:q_m14')
    # 북문: 문 안쪽에 사람들이 모여 있다
    on = 'm14_haron&!q_m14'
    d = _person(s, 'npc_coat_f', 'death_a', (-4.6, -14.0), (-4.6, -10), block=False, name='문지기', after=on, tint=[.52, .56, .6], coat=[.85, .8, .74], look=[.9, .84, .78, 1.0, 1.0, 1.0], size=1.01); _wild(d)
    for body, anim, at, name, talk, kw in (('npc_elder', 'l_kn_rest', (-6.2, -12.6), '세라', 'sera_gate', {}), ('npc_f4', 'fold_arms', (-7.4, -15.4), '이서', 'reader_gate', {}), ('npc_m4', 'tired', (-2.4, -11.6), '두르간', 'durgan_gate', {})):
        for p in s.props:   # 야영지에 서 있는 그 사람의 몸과 옷을 그대로 쓴다
            if p.get('talk') == talk.split('_')[0] and p['m'] == 'npc' and 'after' not in p:
                src = {k: v for k, v in p.items() if k in ('body', 'tint', 'coat', 'look', 'size', 'wear', 'dressed', 'h', 'hold')}
                break
        else:
            raise SystemExit('야영지에 없는 사람 ' + talk)
        d = _person(s, src['body'], anim, at, (-4.6, -14.0), block=False, name=name, after=on, talk=talk); d.update(src); _wild(d)
    src = next({k: v for k, v in p.items() if k in ('body', 'tint', 'coat', 'look', 'size', 'wear', 'dressed', 'h')} for p in s.props if p.get('talk') == 'freed_one')
    d = _person(s, src['body'], 'idle', gate, (-4.6, -14.0), block=False, name='보리', after='m14_haron&!q_m14', talk='bori_gate'); d.update(src); _wild(d)
    d = _person(s, src['body'], 'idle', gate, (-4, -30), block=False, name='보리', routine=['look_around'], after='q_m14', talk='bori_gate'); d.update(src); _wild(d)
    for i, (x, y) in enumerate(((-9.4, -13.0), (-8.6, -10.6), (-3.0, -9.4), (.8, -11.6), (-5.6, -9.4))):
        d = _person(s, BODY[(i * 3 + 1) % 10], ('tired', 'fold_arms', 'idle')[i % 3], (x, y), (-4.6, -14.0), block=False, name='야영지 사람', tint=WORN[i % 6], phase=round(i * .4, 2), after=on); _wild(d)
    # 남은 사람: 아린
    d = _person(s, 'npc_f2', 'l_sg_gloom', (3.4, -15.6), (-1, -30), block=False, name='아린', after='q_m14', talk='arin_camp', tint=WORN[1]); _wild(d)
    # 대장간 바깥의 키 큰 아이
    d = _person(s, 'npc_child_m', 'crouch', (-27.6, -24.6), (-23.3, -21.5), block=False, name='키 큰 아이', tint=[.62, .72, .80], size=1.55, after='s11b_eye', talk='ice_child_home'); _wild(d)


ADD = {'cog_01': camp, 'cog_02': belts, 'cog_03': gate, 'cog_04': lift, 'cog_06': quiet, 'foundry_01': foundry, 'cistern_01': cistern, 'tomb_01': tomb, 'ash_02': late, 'ash_01': camp_night}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
