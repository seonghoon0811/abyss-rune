"""3막 부탁 여섯(다 지은 장 끝에 scenes.Late로 더하기만 한다).

  q_s23 「불을 맡은 사람」   hanui_hold 큰 방·등탑 · hama_03 왕관의 공물 창고
  q_l05 「남쪽으로 간 사람들」 hama_03 여섯째 성채 배급소
  q_s30 「노를 젓던 사람」   hama_01 순례자 쉼터 · hama_08 물가 집
  q_s31 「돌아가는 길」     hama_07 성 뒷길에서 망명 성채까지
  q_s32 「반 몫」         cathedral_01 대성당 곳간 · hama_01 순례자 쉼터
  q_c02 「열아홉째 기둥」   hama_01 순례자 쉼터 · ash_10 서쪽 옛길(길잡이)"""
import math

import scenes
from chain_story import WORN, _person
from hama_story import AUNT, BODY, MIRA, REST, _face

REINE = dict(tint=[1.35, 1.3, 1.15], coat=[.55, .62, .86])
FIRE = (2741.5, 264.5)


def _pack(s, id, at, name, faction, need, mobs, **kw):
    s.markers.append(dict(id=id, type='reward', reward='levy', at=[float(at[0]), float(at[1])], name=name, faction=faction, need='%s&!%s' % (need, id), flag=id, mobs=mobs, **kw))


def _light(s, model, at, flag, glow, reach=3.0):
    """서 있는 꺼진 등(model)에 불이 들어온 모습을 겹쳐 둔다: 켜기 전 것은 until, 켠 것은 after."""
    for p in s.props:
        if p['m'] == model and math.dist(p['at'][:2], at) < reach and 'after' not in p and 'until' not in p:
            lit = dict(p); lit.pop('r', None); lit.update(after=flag, glow=glow)
            p['until'] = flag; s.props.append(lit)
            return tuple(p['at'][:2])
    raise SystemExit('꺼진 등이 없다 %s %s' % (model, at))


def hold(m):
    """hanui_hold: 오다가 큰 방으로 올라와 있고, 불씨를 가져오면 여왕이 등탑 밑으로 내려온다. 불이 오르면 뜰의 사람들이 모여든다."""
    s = scenes.Late(m)
    for p in s.props:
        if p.get('talk') == 'oda':
            p['until'] = 'q_m05e&!later:q_s23'
        if p.get('talk') == 'reine':
            p['until'] = 's23_bowl&!later:q_s23'
    hall = (-30.69, -30.69)
    _person(s, 'npc_f3', 'idle', (-27.0, -31.6), (-24, -26), block=False, name='오다', tint=REINE['tint'], routine=['look_around'], after='q_m05e&!s23_bowl', talk='oda_hall')['wild'] = 1
    t = (-9.9, 11.31)
    g = lambda x, y: (round(t[0] + x, 2), round(t[1] + y, 2))
    _person(s, 'npc_coat_f', 'idle', g(10.0, 5.4), g(6, 3), block=False, name='레이네', after='s23_bowl&!later:q_s23', talk='reine_tower', **REINE)['wild'] = 1
    _person(s, 'npc_f3', 'idle', g(12.0, 3.0), g(8, 3), block=False, name='오다', tint=REINE['tint'], after='s23_bowl&!later:q_s23', talk='oda_tower')['wild'] = 1
    s.markers.append(dict(id='s23_fire', type='interact', what='beacon', at=list(g(8.6, 4.0)), yaw=45, name='하늬재의 큰 등', flag='hanui_tower', after='s23_wick', block=0, wide=1.6))
    s.put('fire_pit', t, 0, after='hanui_tower', blaze=[24.5, 5.0, 7.0], glow=[25.0, 9.0, 60.0, 'ember'])
    # 불이 오르면 모여드는 사람들
    rows = ((25, 9, 15.2, 6.4), (22, 14, 13.4, 9.2), (26, 2, 16.0, 1.6), (20, 18, 10.2, 11.6), (25, 15, 16.4, 10.0), (17, 22, 6.6, 13.0), (28, 11, 18.0, 5.0), (23, 20, 13.0, 13.4), (28, 5, 17.6, -1.6), (14, 24, 3.4, 14.4))
    for i, (x, y, ex, ey) in enumerate(rows):
        kid = i in (3, 6)
        d = _person(s, ('npc_child_f', 'npc_child_m')[i % 2] if kid else BODY[(i * 3 + 1) % 9], 'idle', g(x, y), g(0, 0), block=False, name='하늬재 백성', tint=WORN[i % 6], phase=i * .33, after='s23_wick&!later:q_s23')
        d['wild'] = 1
        d['walks'] = [dict(on='hanui_tower', wait=round(.4 + i * .5, 1), path=[list(g(ex, ey))], face=_face((ex, ey), (0, 0)), anim='look_around')]


def store(m):
    """hama_03: 공물 창고(q_s23)와 여섯째 성채 배급소(q_l05)."""
    s = scenes.Late(m)
    c = (4100, 660)
    g = lambda x, y: (c[0] + x, c[1] + y)
    _pack(s, 's23_store', g(-2, 4), '공물 창고를 지키는 병사', 'crown', 's23_ask', [['crown_shield', 'elite'], ['crown_shield', ''], ['crown_shield', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']], stand=dict(cols=4, gap=2.4, face=90))
    d = _person(s, 'npc_m2', 'l_sg_cold', g(4.4, -7.0), g(0, 0), block=False, name='창고지기', tint=WORN[4], after='s23_store', talk='store_man')
    d['walks'] = [dict(on='s23_rush', wait=2.0, path=[list(g(9, 6)), list(g(15, 24))], gone=True)]
    s.put('nm_ember', g(1.5, -9.4), 20, until='s23_bowl', glow=[.8, 1.6, 7.0, 'ember'])
    s.find('s23_bowl', 'remains', g(1.5, -9.0), '재를 덮은 불씨 그릇', text='재를 걷자 속이 아직 빨갛다. 골목 쪽에서 쇠 부딪는 소리가 난다', look='none', verb='불씨 그릇 들기', flag='s23_bowl', after='s23_man', block=0)
    _pack(s, 's23_rush', g(-14, 12), '창고로 돌아온 병사', 'crown', 's23_bowl', [['crown_shield', 'elite'], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']], rush=1)
    ration(s)


def ration(s):
    c = (3790, 418)
    g = lambda x, y: (c[0] + x, c[1] + y)
    d = _person(s, 'npc_coat_m', 'l_sg_idle', g(7.4, 4.2), g(6.0, 2.6), block=False, name='에른', tint=[.9, .88, .8], after='q_m05e&q_l04', until='c01_box&!later:q_c01', talk='ern_south')
    d['walks'] = [dict(on='l05_dagan', path=[list(g(7.4, 1.0))], face=_face((7.4, 1.0), (3.2, -1.4)), anim='idle')]
    s.put('crate', g(6.2, 3.0), 20, after='q_m05e&q_l04')
    # 배급 줄: 여섯째 성채 사람들
    for i in range(11):
        at = g(-5.6 + i * 1.32, -4.6 + (i % 3) * .3 + i * .22)
        kid = i in (2, 3, 6, 9)
        d = _person(s, ('npc_child_m', 'npc_child_f')[i % 2] if kid else BODY[(i * 7 + 1) % 9], ('idle', 'tired', 'look_around', 'l_sg_cold')[0 if kid else i % 3], at, g(-8, -5), block=False, name='여섯째 성채 아이' if kid else '여섯째 성채 사람', tint=WORN[(i + 2) % 6], phase=i * .41, after='q_m05e&q_l04', **({'talk': 'ration_kid'} if i == 9 else {}))
        if i == 9:
            d['walks'] = [dict(on='l05_dagan', wait=2.0, path=[list(g(5.0, .6))], face=_face((5.0, .6), (3.2, -1.4)), anim='idle')]
    for x, y, yaw in ((13.4, -17.4, 20), (14.8, -16.6, 70)):
        s.put('sacks', g(x, y), yaw, after='q_m05e&q_l04')
    s.find('l05_sacks', 'remains', g(14.0, -15.8), '골목에 놓고 간 자루', text='인장을 칼로 긁어 냈는데 여섯째 성채 표시가 조금 남았다. 바퀴 자국 하나가 동쪽으로 나 있다', look='none', verb='자루 살피기', flag='l05_sacks', after='l05_ask', block=0)
    cart = (3860.2, 470.0)
    h = lambda x, y: (cart[0] + x, cart[1] + y)
    s.put('gl_wagon', cart, 30, 1.4, 1.8, after='l05_ask&!l05_dagan')
    _pack(s, 'l05_men', (3862.0, 455.0), '흩어진 징발군', 'levy', 'l05_sacks', [['levy_chief', 'elite'], ['levy_shield', ''], ['levy_shield', ''], ['levy_catch', ''], ['levy_catch', ''], ['levy_bow', ''], ['levy_bow', ''], ['levy_bow', '']])
    d = _person(s, 'npc_coat_m', 'l_sg_cold', h(.6, 3.6), h(-2, 9), block=False, name='수레를 끌던 남자', tint=[.62, .66, .74], after='l05_sacks&!l05_dagan', talk='dagan')
    d['wild'] = 1
    d = _person(s, 'npc_coat_m', 'idle', g(3.2, -1.4), g(7.4, 1.0), block=False, name='다간', tint=[.62, .66, .74], after='l05_dagan', talk='dagan_home')
    s.put('gl_wagon', g(-1.0, 7.4), 100, 1.4, 1.8, after='l05_dagan')


OARS = (('s30_o1', '벽에 걸린 긴 노', '「오렌」이라고 새겼다. 손잡이에 손가락이 들어갈 홈을 팠는데, 왼손 쪽은 홈이 넷이다', (3841.0, 2394.6), 0),
        ('s30_o2', '배에 걸쳐 둔 노', '「세인」. 손잡이에 가죽을 겹겹이 감았다. 뱃전에는 칼로 그은 금이 서른일곱 개 있다', (3854.6, 2392.8), 60),
        ('s30_o3', '짧은 노', '「미오」. 다른 노보다 한 뼘이 짧고 가늘다', (3866.0, 2403.0), 130),
        ('s30_o4', '밧줄이 매인 노', '「달칸」. 배를 묶던 밧줄이 그대로 매여 있고, 매듭에 말라붙은 피가 있다', (3833.6, 2409.4), 200))


def shore(m):
    """hama_08 물가 집: 순찰을 치우고 흩어진 노 넷에서 이름을 읽는다."""
    s = scenes.Late(m)
    for id, name, text, at, yaw in OARS:
        s.put('nm_h_oar', at, yaw)
        s.find(id, 'remains', at, name, text=text, look='none', verb='이름 읽기', flag=id, after='s30_band', block=0)
    _pack(s, 's30_band', (3852, 2404), '물가를 도는 순찰', 'crown', 's30_ask', [['crown_shield', ''], ['crown_shield', ''], ['crown_spear', 'elite'], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']])


LAMPS = ((3180.78, 2362.04), (3260.92, 2390.78), (3358.52, 2379.08), (3417.81, 2322.47))
BACK = (3418.0, 2344.0)


def back_road(m):
    """hama_07 성 뒷길: 망명 성채에서 뒷길 안쪽까지 등 넷. 마지막 등이 켜지면 숨어 있던 병사 여덟이 갑옷을 벗고 그 길로 걸어간다."""
    s = scenes.Late(m)
    for i, at in enumerate(LAMPS):
        f = 's31_l%d' % (i + 1)
        p = _light(s, 'hm_lamp', at, f, [3.7, 3.0, 15.0, 'ember'])
        s.markers.append(dict(id=f, type='interact', what='beacon', at=[p[0], p[1]], yaw=45, name='꺼진 길 등', flag=f, after='s31_ask', block=0, wide=.9))
    beasts = ([['lunger', ''], ['lunger', ''], ['beast', ''], ['beast', ''], ['beast', '']], [['beast', 'elite'], ['beast', ''], ['beast', ''], ['lunger', ''], ['lunger', ''], ['lunger', '']],
              [['brute', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['lunger', ''], ['lunger', ''], ['lunger', '']])
    for i, (at, need) in enumerate((((3234, 2395), 's31_l1'), ((3332, 2392), 's31_l2'), ((3406, 2350), 's31_l4'))):
        _pack(s, 's31_b%d' % (i + 1), at, '뒷길의 밤짐승', 'beast', need, beasts[i], rush=1)
    b = lambda x, y: (round(BACK[0] + x, 1), round(BACK[1] + y, 1))
    out = [[3406.0, 2372.0], [3358.0, 2386.0], [3300.0, 2392.0]]
    for i, (x, y) in enumerate(((0, -14), (3.2, -15.6), (-3, -15.2), (1.4, -18), (4.8, -18.6), (-1.8, -18.8), (2.6, -21), (-.6, -21.6))):
        end = b(-1.6 + (i % 4) * 1.7, -2.4 - (i // 4) * 1.9)
        d = _person(s, ('npc_m', 'npc_m2', 'npc_m4', 'npc_coat_m')[i % 4], 'idle', b(x + 4.0, y), b(0, 0), block=False, name='창을 내려놓은 병사', tint=[.62 + (i % 3) * .05, .62, .66], phase=i * .3, after='s31_b3&!later:q_s31', **({'talk': 'back_man'} if i == 0 else {}))
        d['wild'] = 1
        d['walks'] = [dict(on='s31_b3', wait=round(.3 + i * .5, 1), path=[list(end)], face=_face(end, b(0, 6)), anim='idle'),
                      dict(on='q_s31', wait=round(.4 + i * 1.1, 1), path=[[p[0] + (i % 3) - 1, p[1] + (i % 2) * 1.2] for p in out], gone=True)]
    for i, (mod, x, y, yaw) in enumerate((('mr_helm', -5.0, -4.6, 20), ('mr_helm', -5.8, -3.6, 130), ('lv_spears', -6.4, -6.2, 60), ('mr_helm', -4.4, -5.8, 250), ('mr_helm', -6.6, -4.8, 310), ('lv_cases', -7.4, -3.0, 30))):
        s.put(mod, b(x + 2.6, y + 5.0), yaw, after='s31_b3')


def granary(m):
    """cathedral_01 대성당 곳간: 자루에 불을 지른 병사들을 쫓고 불을 덮는다. 불 셋은 하나씩 덮는 동안 쥐 떼가 쏟아져 나온다."""
    s = scenes.Late(m)
    _pack(s, 's32_band', (108.0, -76.0), '곳간에 불을 지르는 병사', 'crown', 's32_ask', [['crown_shield', 'elite'], ['crown_shield', ''], ['crown_shield', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']])
    for i, at in enumerate(((97.0, -84.2), (118.6, -86.6), (112.0, -68.4))):
        f = 's32_f%d' % (i + 1)
        s.put('sacks', (at[0] - .6, at[1] - .8), 30 + 50 * i, force=True); s.put('sacks', (at[0] + 1.0, at[1] - .4), 80 + 50 * i, force=True)
        s.put('ember_slab', at, 40 * i, after='s32_ask&!' + f, blaze=[.2, .8, 1.5], glow=[1.4, 3.0, 9.0, 'ember'])
        s.find(f, 'remains', at, '불붙은 자루', text='젖은 거적을 덮자 연기만 남았다', look='none', verb='거적으로 덮기', flag=f, after='s32_band', block=0, wide=.7)
    _pack(s, 's32_rats', (104.0, -90.0), '자루에서 뛰쳐나온 것', 'beast', 's32_f1', [['lunger', ''], ['lunger', ''], ['lunger', ''], ['lunger', ''], ['lunger', ''], ['lunger', ''], ['lunger', 'elite']], rush=1)
    s.find('s32_stub', 'remains', (108.47, -75.38), '배급표', text='맨 아래 두 줄만 글씨가 다르다. 「문지기, 반 몫. 왕, 반 몫.」 여덟 해 전부터 지난달까지 한 번도 안 바뀌었다', look='tally_board', verb='배급표 읽기', flag='s32_stub', after='s32_f1&s32_f2&s32_f3', block=0)


def shelter(m):
    """hama_01 순례자 쉼터: 「반 몫」 뒤에 걸린 솥, 길잡이를 알아보는 노파."""
    s = scenes.Late(m)
    r = lambda x, y: (REST[0] + x, REST[1] + y)
    for mod, x, y, yaw in (('cauldron', 6.4, -7.0, 0), ('sacks', 8.6, -8.2, 30), ('sacks', 9.8, -7.0, 90)):
        s.put(mod, r(x, y), yaw, after='later:q_s32')
    _person(s, 'npc_elder', 'l_sg_rest', r(-7.0, 2.4), FIRE, block=False, name='방울을 쥔 노파', tint=WORN[3], after='m05e_rest', talk='bell_woman')


POSTS = ((-352.1, 8.5), (-379.9, -21.7), (-414.3, -28.6), (-432.7, -45.6), (-473.1, -42.6), (-499.2, -63.1), (-534.7, -76.8))


def west_road(m):
    """ash_10 서쪽 옛길: 못만 박힌 열셋째 기둥부터 등을 건다. 적은 앞이 아니라 지나온 쪽에서 온다. 열아홉째에서 버틴다(vigils west_last)."""
    s = scenes.Late(m)
    prev = 'c02_go'
    for i, at in enumerate(POSTS):
        f = 'c02_p%d' % (13 + i)
        s.put('nm_watchlamp', (at[0] + .3, at[1] + .3), 45, y=2.1, after=f, glow=[2.2, 2.6, 13.0, 'ember'])
        s.markers.append(dict(id=f, type='interact', what='beacon', at=[at[0], at[1]], yaw=45, name=('열셋째', '열넷째', '열다섯째', '열여섯째', '열일곱째', '열여덟째', '열아홉째')[i] + ' 기둥', flag=f, need=prev, say='앞 기둥부터 차례로 건다', after='c02_go', block=0, wide=.6, **({'vigil': 'west_last'} if i == 6 else {})))
        prev = f
    mobs = ([['beast', ''], ['beast', ''], ['lunger', ''], ['lunger', ''], ['lunger', '']], [['beast', 'elite'], ['beast', ''], ['beast', ''], ['lunger', ''], ['lunger', ''], ['lunger', '']], [['brute', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['lunger', ''], ['lunger', '']])
    for i, k in enumerate((14, 16, 18)):
        a, b = POSTS[k - 13], POSTS[k - 14]
        _pack(s, 'c02_b%d' % (i + 1), (round(a[0] + (b[0] - a[0]) * .75, 1), round(a[1] + (b[1] - a[1]) * .75, 1)), '뒤따라온 밤짐승', 'beast', 'c02_p%d' % k, mobs[i], rush=1)
    # 기둥마다 분필로 적은 수가 줄고, 뒤에 남았던 길잡이가 하나씩 쓰러져 있다(걸은 차례대로 읽힌다)
    for k, t in ((13, '「손님 스물여섯, 길잡이 다섯.」 글씨가 반듯하다'), (16, '「손님 스물하나, 길잡이 셋.」 분필이 뒤로 갈수록 흐려진다'), (18, '「손님 열하나, 길잡이 하나.」 줄이 비뚤고 분필 끝이 부러져 있다')):
        x, y = POSTS[k - 13]
        s.find('c02_n%d' % k, 'remains', (x + 1.5, y - .9), '분필로 적은 수', title='옛길 기둥의 분필 글씨', text=t, look='none', verb='읽기', after='c02_go', block=0, wide=.6)
    for k, dx, dy, pose, thing in ((15, 2.4, 1.6, 'death_b', 'traveler_pack'), (16, 2.6, 2.0, 'death_a', 'nm_c_arrows'), (17, -1.8, 2.4, 'death_b', 'lantern'), (18, 2.2, 2.2, 'death_a', 'nm_c_arrows')):
        x, y = POSTS[k - 13]
        px, py = POSTS[k - 14]
        _person(s, 'npc_hood', pose, (round(x + dx, 1), round(y + dy, 1)), (px, py), block=False, name='옛길의 길잡이', tint=[.5, .5, .5], after='c02_go')
        s.put(thing, (round(x + dx + 1.1, 1), round(y + dy - .9, 1)), 25 * k % 360, after='c02_go')
    s.find('c02_bow', 'remains', (POSTS[3][0] + 2.6, POSTS[3][1] + 2.0), '옛길의 길잡이', title='옛길 길잡이의 화살', text='화살통이 비었다. 쏜 화살은 모두 지나온 쪽 길에 떨어져 있다. 뒤를 막고 있던 사람이다', look='none', verb='살펴보기', after='c02_go', block=0, wide=.6)
    last = POSTS[6]
    _person(s, 'npc_hood', 'death_a', (last[0] - 1.5, last[1] + 1.0), (last[0] + 4.5, last[1] - 5), block=False, name='기둥 밑의 길잡이', tint=[.5, .5, .5], after='c02_go')
    s.put('traveler_pack', (last[0] - 2.4, last[1] - .6), 40, after='c02_go')
    s.find('c02_man', 'remains', (last[0] - 1.5, last[1] + 1.0), '기둥 밑의 길잡이', text='손목 끈을 두 번 꼬아 속으로 넣었다. 등 여섯 개가 든 자루가 빈 채로 곁에 있고, 허리의 끈은 기둥에 묶여 있다. 기둥에는 분필로 「손님 열하나. 다 건넘」', look='none', verb='살펴보기', flag='c02_man', after='c02_p19', block=0, wide=.6)


ADD = {'hanui_hold': hold, 'hama_03': store, 'hama_08': shore, 'hama_07': back_road, 'cathedral_01': granary, 'hama_01': shelter, 'ash_10': west_road}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
