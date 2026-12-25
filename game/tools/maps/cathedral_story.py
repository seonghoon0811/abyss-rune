"""룬 대성당의 이야기(3막 메인 「스스로 왕이 된 자」 q_m06): 다 지은 층에 사람·싸움 자리·물건을 더한다.

  hama_06 성당 앞: 문턱을 보고 선 미라와 어린 병사 · 종이 울린 뒤 쏟아져 나온 사람들 · 안에서 닫힌 문
  cathedral_01 본당: 북쪽을 보고 꿇은 사람들 · 룬 창 셋(불을 켜면 둘레의 병사가 눈이 부셔 멈춘다) · 종이 울린 뒤 남쪽 문으로 나가는 줄
  cathedral_02 큰 종 아래: 잿빛 왕 오슬란 · 큰 종의 줄
땅은 minster_maps가 짓는다. scenes.Late로 장 끝에 더하기만 한다."""
import math

import scenes
from chain_story import WORN, _person
from hama_story import AUNT, BODY, ELDER, HARI, MIRA, _face

R2 = math.sqrt(2)


def q(x, y):
    """도면 자리(가로 x, 아래로 y) → 땅 자리. 도면의 위(북쪽 벽)가 화면의 위다."""
    return (round((x + y) / R2, 2), round((y - x) / R2, 2))


ABOUT = '해마루가 기울어 향하는 집. 왕관의 군대가 의자를 치우고 창고와 막사로 쓴다. 종 줄은 여덟 해 전에 끊겼다.'
OUT = [q(17, 46), q(17, 58), q(17, 74), q(17, 92)]      # 본당 남쪽 문 → 문간 → 바깥문
SHUT = 'm06_out'                                         # 바깥에서 문이 닫힌 동안


def window(s, n, at, guard, face, after=''):
    """꺼진 룬 창 하나와 그 앞을 지키는 병사."""
    for p in s.props:
        if p.get('m') == 'ms_window' and math.dist(p['at'][:2], at) < 5:
            p['until'] = 'm06_w%d' % n
            lit = dict(p); lit.pop('until'); lit.update(after='m06_w%d' % n, glow=[2.6, 5.0, 17.0, 'rune']); s.props.append(lit)
            break
    else:
        raise SystemExit('룬 창이 없다 %d' % n)
    s.find('m06_w%d' % n, 'remains', at, ('북쪽', '서쪽', '동쪽')[n - 1] + ' 룬 창', text='꺼진 홈에 룬빛이 차올랐다. 창 앞의 병사들이 눈을 가리고 멈춰 섰다', look='none', verb='룬 창 밝히기', flag='m06_w%d' % n, after='m06_ask', block=0, wide=1.2,
           dazzle=[19, 6.0], sound='world/rune_window')
    s.markers.append(dict(id='m06_g%d' % n, type='reward', reward='levy', at=list(map(float, guard)), name='창을 지키는 왕관 근위', faction='crown', need='m06_ask&!m06_g%d' % n, flag='m06_g%d' % n, stand=dict(cols=4, gap=2.4, face=face),
                          mobs=[['crown_shield', 'elite'], ['crown_shield', ''], ['crown_shield', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']]))


def nave(m):
    m['about'] = ABOUT
    s = scenes.Late(m)
    window(s, 1, (-15.98, -15.98), q(0, -15), 45)
    window(s, 2, (-117.1, 102.11), q(-155, -3), 45)
    window(s, 3, (48.37, -142.55), q(135, -60), 45)
    # 꿇은 사람들: 가운데 길을 비우고 좌우로 네 줄씩. 종이 울리기 전에는 아무도 고개를 들지 않는다
    n = 0
    for row, y in enumerate((9.5, 13.0, 16.5, 20.0)):
        for col, x in enumerate((-1.5, 1.6, 4.7, 7.8, 10.9, 23.1, 26.2, 29.3, 32.4)):
            n += 1
            if (row, col) in ((0, 0), (3, 8), (2, 0)):
                continue
            at = q(x + ((n * 37) % 7 - 3) * .1, y + ((n * 53) % 7 - 3) * .1)
            if any(math.dist(b['at'], at) < r for b in s.props for r in [{'ms_bench': 1.6, 'hm_crowntent': 3.2}.get(b.get('m'), 0)]):
                continue
            fell = (row, col) in ((3, 0), (1, 8))
            child = (row, col) in ((2, 3), (1, 6))
            body = ('npc_child_m', 'npc_child_f')[n % 2] if child else BODY[(n * 3) % 10]
            talk = 'nave_kneeler' if (row, col) == (2, 5) else None
            d = _person(s, body, 'l_sg_gloom' if fell else 'l_kn_rest', at, q(x, y - 12), block=False, name='주저앉은 사람' if fell else '꿇어앉은 사람', tint=WORN[n % 6], phase=(n * .37) % 2.4, after='!later:q_m06', **({'talk': talk} if talk else {}))
            if not fell:
                d['set'] = 1
            side = (n % 3 - 1) * 1.1
            d['walks'] = [dict(on='m06_run', wait=round(.4 + (3 - row) * 1.6 + abs(x - 17) * .16 + (n % 3) * .4, 1), path=[list(q(17 + side, 26 + row)), *[list(q(17 + side, py)) for py in (46, 58, 74, 91)]], gone=True)]
    # 어린 병사: 종이 울리자 줄 끝으로 들어와 길을 가리킨다
    hs = q(13.4, 25.5)
    d = _person(s, 'npc_coat_m', 'idle', hs, q(17, 14), block=False, name='어린 병사', tint=HARI, size=.96, after='m06_bell&!m06_hold', talk='hari_nave')
    d['wild'] = 1
    ds = q(13.0, 91.0)
    d = _person(s, 'npc_coat_m', 'idle', ds, q(17, 84), block=False, name='어린 병사', tint=HARI, size=.96, after='m06_hold&!m06_out', talk='hari_door', routine=['look_around'])
    d['wild'] = 1
    # 아직 못 나간 줄: 계단에서 넘어진 사람을 부축하느라 막혔다가 앞에서부터 빠진다
    for i, (body, x, y, anim) in enumerate((('npc_elder', 17.0, 88.4, 'tired'), ('npc_f3', 18.3, 88.0, 'idle'), ('npc_m2', 16.6, 85.6, 'idle'), ('npc_child_f', 17.8, 85.2, 'idle'), ('npc_f', 17.4, 82.7, 'look_around'), ('npc_coat_m', 16.2, 80.3, 'idle'), ('npc_f2', 18.0, 79.9, 'tired'), ('npc_m3', 17.1, 77.2, 'idle'), ('npc_child_m', 18.2, 76.6, 'idle'), ('npc_coat_f', 16.7, 74.0, 'look_around'))):
        d = _person(s, body, anim, q(x, y), q(17, 95), block=False, name='광장으로 나가는 사람', tint=WORN[(i * 5) % 6], phase=(i * .41) % 2.0, after='m06_hold&!m06_shut')
        d['wild'] = 1
        d['walks'] = [dict(on='m06_out', wait=round(.5 + i * .9, 1), path=[list(q(17, 91)), list(q(17, 95))], gone=True)]
    # 밤짐승은 세 번에 나뉘어 올라온다: 백성이 남쪽 문을 다 빠져나갈 때까지
    prev = 'm06_run'
    for flag, at, mobs in (('m06_hold1', (17, 0), [['beast', '']] * 6 + [['lunger', '']] * 4), ('m06_hold2', (32, 2), [['brute', '']] + [['lunger', '']] * 7 + [['beast', '']] * 3), ('m06_hold', (2, 1), [['brute', 'elite'], ['brute', '']] + [['beast', '']] * 6 + [['lunger', '']] * 4)):
        s.markers.append(dict(id=flag, type='reward', reward='levy', at=list(q(*at)), name='바닥에서 올라온 밤짐승', faction='dead', need='%s&!%s' % (prev, flag), flag=flag, rush=1, mobs=mobs))
        prev = flag
    # 문을 연 뒤: 빗장 앞에 앉은 채로 발견된다
    b = q(17.4, 90.6)
    on = 'm06_key&!later:q_m06'
    d = _person(s, 'npc_coat_m', 'l_sg_gloom', b, q(17.4, 80), block=False, name='어린 병사', tint=HARI, size=.96, after=on, talk='hari_still')
    d.update(set=1)

    for body, anim, x, y, name, tint, talk, kw in (('npc_f', 'idle', 14.8, 88.6, '미라', MIRA, 'mira_in', dict(wear='beads')), ('npc_f2', 'l_kn_look', 18.8, 88.8, '꿇어앉아 있던 여자', AUNT, 'aunt_in', {}), ('npc_m4', 'tired', 13.4, 91.8, '늙은 순례자', ELDER, 'elder_in', dict(gait='old'))):
        p = q(x, y)
        d = _person(s, body, anim, p, b, block=False, name=name, tint=tint, after=on, talk=talk, **kw)
        if talk == 'mira_in':
            d['walks'] = [dict(on='q_m06', path=[list(q(17, 76)), list(q(17, 58)), list(q(17, 44))], gone=True)]
    # 「종 아래의 문」(q_m07): 벌어진 계단 앞에서 기다리는 미라
    d = _person(s, 'npc_f', 'idle', q(84.0, -106.4), q(88, -113), block=False, name='미라', tint=MIRA, wear='beads', after='q_m06&!q_m07', talk='mira_crypt')
    d['wild'] = 1


def tower(m):
    s = scenes.Late(m)
    c = (-30.41, -48.79)
    # 왕이 혼자 지키는 자리: 종을 둘러 화로를 피우고 의자 대신 잠자리를 폈다
    for x, y in ((-13, -11), (-11, 4), (4, -14), (12, 9), (13, -7), (-3, 16)):
        s.put('lv_torch', (c[0] + x, c[1] + y), 0, .4, 1.7, force=True)
    for m_, x, y, yaw in (('ab_bed', -15.2, -7.2, 20), ('traveler_pack', -16.0, -5.2, 70)):
        s.put(m_, (c[0] + x, c[1] + y), yaw)
    d = _person(s, 'raider_mh', 'os_idle', (c[0] - 4.0, c[1] - 4.0), (c[0] + 8, c[1] + 8), name='잿빛 왕 오슬란', size=1.66, tint=[1.0, .96, .88], after='m06_ask&!m06_meet&!m06_oslan', talk='oslan')
    d.update(dressed='m_elm', cap='knockercrown', held='gatebeam', relic='gatekeys', set=1)
    s.markers.append(dict(id='m06_oslan', type='reward', reward='named', at=[round(c[0] - 4.0, 2), round(c[1] - 4.0, 2)], name='잿빛 왕 오슬란', faction='crown', need='m06_meet&!m06_oslan', flag='m06_oslan', mobs=[['raider', 'named', 'oslan']]))
    s.find('m06_bell', 'remains', (-43.2, -61.6), '큰 종의 줄', text='종이 두 번 울렸다. 줄을 놓은 뒤에 세 번째 소리가 났다', look='none', verb='종 줄 당기기', flag='m06_bell', after='m06_oslan', block=0, wide=1.0, sound='world/great_bell')


def plaza(m):
    for k in m['markers']:
        if k['id'] == 'minster_in':
            k.update(need='q_m05f', say='문 안쪽에서 빗장이 걸려 있다', hint='미라의 부탁을 마치면 들어가는 길을 알 수 있다', bar=SHUT + '&!m06_key')
    s = scenes.Late(m)
    g = lambda x, y: (3919.0 + x, 1419.0 + y)
    door = (3914.6, 1414.6)
    _person(s, 'npc_f', 'idle', g(5.6, 2.2), g(-1, -1), block=False, name='미라', tint=MIRA, wear='beads', after='q_m05f&!m06_ask', talk='mira_front')['wild'] = 1
    _person(s, 'npc_coat_m', 'idle', g(3.6, 5.2), g(5.6, 2.2), block=False, name='어린 병사', tint=HARI, size=.96, after='q_m05f&!m06_ask', talk='hari_front')['wild'] = 1
    _person(s, 'npc_f', 'look_around', g(5.6, 2.2), g(-1, -1), block=False, name='미라', tint=MIRA, wear='beads', after='m06_ask&!m06_out', talk='mira_front')['wild'] = 1
    _person(s, 'npc_coat_m', 'idle', g(-1.6, 2.0), g(8, 8), block=False, name='어린 병사', tint=HARI, size=.96, after='m06_ask&!m06_bell', talk='hari_front')['wild'] = 1
    # 문이 열리기를 기다리던 순례자들이 남긴 자리: 촛농, 보따리, 등, 돌계단 조각
    for mod, x, y, yaw, kw in (('crypt_candles', 3.0, .2, 20, {}), ('crypt_candles', .6, 4.4, 80, {}), ('lantern', 8.4, 3.4, 0, {'glow': [1.0, 2.6, 9.0, 'ember']}), ('hm_packs', 9.8, 5.0, 40, {}), ('traveler_pack', 7.6, 6.2, 110, {}), ('sacks', 11.6, 1.6, 15, {}),
                               ('nm_pot', 9.4, 2.0, 0, {}), ('hm_shard', -2.6, 6.8, 70, {}), ('hm_slab', 5.4, 9.4, 25, {}), ('nm_halters', 13.4, 5.8, 60, {}), ('lantern', -1.0, 9.0, 0, {'glow': [1.0, 1.8, 7.0, 'ember']})):
        s.put(mod, g(x, y), yaw, force=True, **kw)
    for body, anim, x, y, tint in (('npc_elder', 'l_sg_rest', 9.0, 4.6, WORN[1]), ('npc_f3', 'l_sg_cold', 10.6, 3.4, WORN[4]), ('npc_m3', 'kneel_fix', 1.8, 1.4, WORN[2])):
        _person(s, body, anim, g(x, y), g(0, 0), block=False, name='문이 열리길 기다리는 순례자', tint=tint, after='q_m05f&!m06_out')['wild'] = 1
    # 종이 울린 뒤: 계단 아래로 쏟아져 나온 사람들
    on = 'm06_out&!later:q_m06'
    rows = ((8.0, 1.0, 'l_sg_idle'), (10.4, 2.6, 'l_sg_rest'), (12.2, -.6, 'tired'), (9.4, 5.4, 'l_sg_cold'), (12.8, 4.6, 'look_around'), (6.4, 9.8, 'l_sg_idle'), (3.0, 11.6, 'crouch'), (8.6, 11.8, 'tired'), (1.0, 13.6, 'l_sg_rest'), (13.8, 8.6, 'l_sg_gloom'),
            (11.0, 8.4, 'hug_self'), (4.6, 14.6, 'l_sg_idle'), (15.6, 2.4, 'l_sg_rest'), (-1.4, 11.4, 'look_around'), (16.0, 12.0, 'tired'), (6.8, 16.0, 'l_sg_cold'))
    for i, (x, y, anim) in enumerate(rows):
        body = ('npc_child_f', 'npc_child_m')[i % 2] if i in (3, 11) else BODY[(i * 7 + 2) % 10]
        _person(s, body, 'crouch' if anim == 'hug_self' else anim, g(x, y), g(0, 0) if i % 3 else g(x + 3, y + 2), block=False, name='대성당에서 나온 사람', tint=WORN[i % 6], phase=i * .31, after=on)
    d = _person(s, 'npc_f', 'idle', g(4.4, 2.8), door, block=False, name='미라', tint=MIRA, wear='beads', after='m06_out&!m06_key', talk='mira_out'); d['wild'] = 1
    d = _person(s, 'npc_m4', 'idle', g(6.4, 4.2), door, block=False, gait='old', name='늙은 순례자', tint=ELDER, after='m06_out&!m06_key', talk='elder_out'); d['wild'] = 1
    d = _person(s, 'npc_f2', 'l_sg_rest', g(1.2, 6.2), g(6, 10), block=False, name='넘어진 여자', tint=WORN[3], after=on, talk='fallen_out')
    d['walks'] = [dict(on='m06_help', path=[list(g(3.4, 9.0))], face=_face(g(3.4, 9), g(0, 0)), anim='tired')]
    s.find('m06_help', 'remains', g(1.4, 5.5), '계단에 넘어진 여자', text='부축해 계단 아래로 내려놓았다. 등 뒤에서 문 닫히는 소리가 났다', look='none', verb='부축하기', flag='m06_help', after='m06_out', block=0, sound='world/stone_door')
    s.find('m06_key', 'remains', g(-1.2, -1.2), '안에서 닫힌 문', text='여섯 번째 열쇠가 맞았다. 빗장이 풀리고 문이 안쪽으로 밀렸다', look='none', verb='열쇠로 열기', flag='m06_key', after='m06_shut', block=0, wide=.6, sound='world/gate_open')


def crypt(m):
    """cathedral_03 납골당: 왕들의 이름판과, 고리의 차례를 적은 돌."""
    s = scenes.Late(m)
    s.find('m07_names', 'remains', (133.4, -139.4), '왕들의 이름판', text='맨 아래 줄은 서른여덟 해 전이다. 이름 옆에 「내려가심」이라고만 새겼고, 돌아온 날을 적는 칸은 비어 있다', look='none', verb='이름판 읽기', flag='m07_names', after='m07_ask', block=0, wide=.8)
    s.find('m07_dial', 'remains', q(109, 90), '도는 쪽을 묻는 돌', text='「어귀의 오른쪽에서 시작해 왼쪽으로 돌 것. 하나라도 거르면 판이 거꾸로 돈다.」', look='none', verb='새김 읽기', flag='m07_dial', after='m07_ask', block=0, wide=.8)


RUNES = ((121.5, 64.27), (95.38, 90.39), (114.9, 122.24), (153.35, 83.78))
ORDER = (4, 1, 2, 3)      # 어귀(남쪽)의 오른쪽 위 → 북쪽 → 서쪽 → 남서쪽


def plinth(m):
    """cathedral_04 고대 기단: 꺼진 룬 넷을 차례대로 깨우면 판이 돌고 수호자가 일어난다."""
    s = scenes.Late(m)
    prev = 'm07_names'
    for i, n in enumerate(ORDER):
        at = RUNES[n - 1]; f = 'm07_r%d' % (i + 1)
        for p in s.props:
            if p.get('m') == 'ms_deadrune' and math.dist(p['at'][:2], at) < 4.5 and 'after' not in p:
                p['until'] = f
                lit = dict(p); lit.pop('until'); lit.update(after=f, glow=[2.2, 4.5, 16.0, 'rune']); s.props.append(lit)
                break
        else:
            raise SystemExit('꺼진 룬이 없다 %d' % n)
        s.find(f, 'remains', at, '꺼진 고대 룬', text=('룬이 켜졌다. 발밑의 판이 한 뼘 돌았다', '두 번째 룬이 켜졌다. 판이 같은 쪽으로 돈다', '세 번째 룬이 켜졌다. 벽 속의 금빛 줄이 이어진다', '네 번째 룬이 켜졌다. 한가운데의 고리가 들린다')[i], look='none', verb='룬 깨우기',
               flag=f, need=prev, say='룬이 잠깐 켜졌다가 꺼졌다. 판이 거꾸로 밀린다' if i else '위층의 이름판부터 살펴본다', after='m07_ask', block=0, wide=.8, sound='world/rune_window')
        if i < 3:
            c = (124.45, 93.34); mid = (round(at[0] + (c[0] - at[0]) * .42, 1), round(at[1] + (c[1] - at[1]) * .42, 1))
            s.markers.append(dict(id='m07_p%d' % (i + 1), type='reward', reward='levy', at=list(mid), name='기단을 돌보던 파수', faction='vault', need='%s&!m07_p%d' % (f, i + 1), flag='m07_p%d' % (i + 1), rush=1,
                                  mobs=[[['warden', 'elite'], ['drone', ''], ['drone', '']], [['warden', ''], ['warden', ''], ['resonator', ''], ['resonator', '']], [['warden', 'elite'], ['warden', ''], ['drone', ''], ['drone', ''], ['resonator', '']]][i]))
        prev = f
    s.markers.append(dict(id='m07_guard', type='reward', reward='boss', at=[124.45, 93.34], name='기단의 수호자', need='m07_r4', flag='m07_guard'))   # 몸은 spawner.gd BOSS_BY_MAP이 세운다
    s.find('m07_read', 'remains', (126.15, 95.04), '기단의 새김', text='「빛을 모아 하늘로 올리는 고리. 화살표 쪽으로만 돌릴 것. 거꾸로 돌리면 하늘에 있는 것이 끌려 내려온다.」 고리가 닳은 자국은 화살표와 반대쪽으로 나 있다', look='none', verb='새김 읽기', flag='m07_read', after='m07_guard', block=0, wide=1.0)
    s.find('m07b_bell', 'remains', (184.13, 31.4), '승강로 손잡이', text='종추를 걸자 판이 한 번 떨렸다. 벽의 금빛 줄이 아래에서부터 켜진다', look='none', verb='종추 걸기', flag='m07b_bell', after='m07b_sera', block=0, wide=.8, sound='world/rune_window')


def pilgrims(m):
    """hama_01 순례자 쉼터: 대성당에서 돌아온 미라와 하리의 이모(hama_story.shelter의 자리 그대로)."""
    s = scenes.Late(m)
    d = _person(s, 'npc_f', 'idle', (2744.8, 270.2), (2741.5, 264.5), block=False, name='미라', tint=MIRA, wear='beads', after='m07_read', talk='mira_home'); d['wild'] = 1
    d = _person(s, 'npc_f2', 'l_sg_idle', (2744.2, 263.2), (2741.5, 264.5), block=False, name='하리의 이모', tint=AUNT, after='m07_read', talk='aunt_home'); d['wild'] = 1


def camp(m):
    """ash_01 야영지: 이서의 책상 앞에 셋이 모인다. 문지기는 제 자리에서 걸어온다."""
    s = scenes.Late(m)
    for p in s.props:
        if p.get('talk') == 'gatekeeper' and p.get('walks') and not any(k['on'] == 'q_m07' for k in p['walks']):
            p['walks'] += [dict(on='q_m07', path=[[-5.0, -14.6], [-12.0, -14.0], [-19.4, -15.8]], face=_face((-19.4, -15.8), (-23, -15.5)), anim='lantern'),
                           dict(on='m07b_meet', path=[[-12.0, -14.0], [-5.0, -14.6], [-1.4, -16.6]], face=85.0, anim='lantern')]
    s.find('m07b_clapper', 'remains', (-21.2, -20.0), '새 고리를 단 종추', text='주먹만 한 종추다. 매다는 고리만 새 쇠다', look='clapper', verb='종추 챙기기', flag='m07b_clapper', after='m07b_meet', until='m07b_clapper', block=0)


ADD = {'cathedral_01': nave, 'cathedral_02': tower, 'cathedral_03': crypt, 'cathedral_04': plinth, 'hama_06': plaza, 'hama_01': pilgrims, 'ash_01': camp}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
