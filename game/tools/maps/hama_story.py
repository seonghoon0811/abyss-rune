"""무너진 나라의 터(해마루)의 이야기(3막 메인 「왕관 없는 사람들」 q_m05e): 다 지은 거리에 사람·싸움 자리·물건을 더한다.

「꺼진 등탑의 불」(q_m05f)은 등탑마다 막는 것이 다르다.
  hama_02 첫 등탑: 화로를 겨눈 궁수 · hama_04 기운 등탑: 화로를 덮은 돌과 60초 지키기 · hama_10 둘째 등탑: 등을 못 켜게 막는 등지기와 숨긴 기름통

땅은 heama_maps가 짓는다. 여기서는 scenes.Late로 장 끝에 더하기만 하므로 이미 놓인 물건의 자리는 바뀌지 않는다.
  hama_01 성문 앞 거리: 줄 맞춰 꿇린 순례단 · 창 든 병사 · 숨어서 보는 미라
          순례자 쉼터: 담 뒤에서 기다리는 사람들 · 안에 든 망자 · 등불이 켜진 뒤의 쉼터"""
import math

import build_maps as B
import scenes
from chain_story import WORN, _person

GATE = (2503, 2)       # 꿇린 줄의 한가운데
REST = (2743, 269)     # 쉼터 한가운데(모닥불은 (2741.5, 264.5))
MIRA, HARI, AUNT, ELDER = [.86, .80, .72], [.62, .62, .66], [.60, .50, .46], [.66, .62, .56]
BODY = ('npc_m', 'npc_f3', 'npc_m4', 'npc_f', 'npc_f2', 'npc_m3', 'npc_f4', 'npc_m2', 'npc_f3', 'npc_hood')


def _face(a, b):
    return round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 1)


def square(s):
    """성문 앞: 세 줄로 꿇린 서른 명. 병사가 쓰러져도 아무도 일어나지 않고, 앞줄의 한 사람을 일으키면 가까운 사람부터 차례로 일어나 동쪽 골목으로 간다."""
    g = lambda x, y: (GATE[0] + x, GATE[1] + y)
    on = 'm05e_ask&!later:q_m05e'
    aunt = g(1.2, 3.4)
    n = 0
    for row, y in enumerate((3.4, .4, -2.6)):
        for col in range(10):
            x = -10.2 + col * 2.28 + (row % 2) * .7
            if row == 0 and col == 5:
                continue   # 이모의 자리
            jx, jy = ((n * 37) % 7 - 3) * .09, ((n * 53) % 7 - 3) * .08
            at = g(x + jx, y + jy)
            n += 1
            child = (row, col) in ((1, 2), (1, 7), (2, 4), (2, 8))
            fell = (row, col) in ((0, 1), (2, 6))
            body = ('npc_child_m', 'npc_child_f')[n % 2] if child else BODY[(n * 3) % 10]
            d = _person(s, body, 'l_sg_gloom' if fell else ('l_kn_rest', 'l_kn_look')[n % 5 == 0], at, (at[0] + jx * 2, at[1] + 8), block=False, name='주저앉은 사람' if fell else '꿇어앉은 사람',
                        tint=WORN[n % 6], phase=(n * .37) % 2.4, after=on)
            if not fell:
                d['set'] = 1
            far = math.hypot(at[0] - aunt[0], at[1] - aunt[1])
            d['walks'] = [dict(on='m05e_up', wait=round(1.0 + far * .42 + (n % 3) * .5, 1), path=[[round(at[0] + 1.5, 1), GATE[1] + 9 + n % 4], [2534.0, GATE[1] + 12 + n % 3], [2556.0, 15.0 + n % 3]], gone=True)]
    # 끌려올 때 지고 온 짐: 뒤에 벗어 둔 자루와 보따리, 돌려 먹은 그릇(일어나 떠난 뒤에도 무거운 것 몇은 남는다)
    for i, (m, x, y, yaw) in enumerate((('traveler_pack', -9.4, -3.9, 20), ('sacks', -6.6, -4.2, 70), ('traveler_pack', -3.1, -3.8, 130), ('lw_a_dishes', -.4, -4.0, 40), ('traveler_pack', 3.4, -4.1, 15), ('hm_packs', 7.2, -4.6, 95),
                                        ('traveler_pack', -8.2, 1.9, 200), ('lw_a_dishes', -4.0, 1.7, 110), ('traveler_pack', 5.6, 1.8, 60), ('sacks', 10.6, 1.9, 160), ('traveler_pack', 11.4, -1.2, 300), ('lw_a_dishes', 8.3, 5.0, 10))):
        s.put(m, g(x, y), yaw, after=on if i % 3 else 'm05e_ask', force=True)
    d = _person(s, 'npc_f2', 'l_kn_rest', aunt, (aunt[0], aunt[1] + 8), block=False, name='꿇어앉은 여자', tint=AUNT, after=on, talk='kneeler')
    d['set'] = 1
    d['walks'] = [dict(on='m05e_up', path=[[aunt[0] + 1.4, aunt[1] + 1.2]], face=_face((aunt[0] + 1.4, aunt[1] + 1.2), g(-.4, 5.2)), anim='idle'),
                  dict(on='m05e_wait', path=[[2534.0, 15.0], [2556.0, 16.0]], gone=True)]
    d = _person(s, 'npc_coat_m', 'idle', g(.2, .9), aunt, block=False, name='어린 병사', hold='spear', tint=HARI, size=.96, after='m05e_ask&!m05e_guard', talk='hari_gate')
    d['set'] = 1
    d = _person(s, 'npc_coat_m', 'idle', g(.2, .9), aunt, block=False, name='어린 병사', tint=HARI, size=.96, after='m05e_guard&!later:q_m05e', talk='hari_gate')
    d['walks'] = [dict(on='m05e_up', path=[[GATE[0] - .4, GATE[1] + 2.2], [GATE[0] - .2, GATE[1] + 5.2]], face=_face(g(-.2, 5.2), (aunt[0] + 1.4, aunt[1] + 1.2)), anim='idle'),
                  dict(on='m05e_wait', path=[[2534.0, 16.0], [2556.0, 17.0]], gone=True)]
    # 미라: 서쪽 골목 모퉁이에 숨어 있다가, 병사가 쓰러지면 뛰어온다
    d = _person(s, 'npc_f', 'crouch', (2479.6, 18.4), g(0, 6), block=False, name='미라', tint=MIRA, wear='beads', after='!m05e_wait', talk='mira_gate')
    end = g(-1.6, 6.6)
    d['walks'] = [dict(on='m05e_band', path=[[2490.0, 16.0], [round(end[0], 1), round(end[1], 1)]], face=_face(end, aunt), anim='idle')]
    # 병사: 줄 앞에 가로로 서서 사람들을 보고 있다
    s.markers.append(dict(id='m05e_band', type='reward', reward='levy', at=list(map(float, g(4.0, 12.5))), name='성문 앞을 지키는 병사들', faction='crown', need='m05e_ask&!m05e_band', flag='m05e_band',
                          stand=dict(cols=5, gap=2.3, face=-90),
                          mobs=[['crown_shield', 'elite'], ['crown_shield', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']]))
    s.find('m05e_up', 'remains', (aunt[0], round(aunt[1] + .7, 2)), '꿇어앉은 여자', text='손을 잡아 당겼다. 한 사람이 일어서자 옆 사람이 고개를 들었다', look='none', verb='손 잡아 일으키기', flag='m05e_up', after='m05e_guard', block=0)
    for x, y in ((-11.8, 8.4), (13.6, 8.4)):
        s.put('lv_torch', g(x, y), 0, .4, 1.7, force=True)


def shelter(s):
    """순례자 쉼터: 사람들은 북서쪽 담 뒤에서 기다리고, 망자를 치우면 들어와 불가에 앉는다. 끝난 뒤에도 남아 거점이 된다."""
    r = lambda x, y: (REST[0] + x, REST[1] + y)
    fire = (2741.5, 264.5)
    rows = (('npc_f', 'crouch', -12.6, -18.4, 1.8, 1.2, 'idle', '미라', MIRA, 'mira'), ('npc_coat_m', 'idle', -10.2, -16.6, 9.0, 5.2, 'idle', '어린 병사', HARI, 'hari'), ('npc_f2', 'crouch', -13.8, -17.0, 1.2, -5.8, 'l_sg_idle', '하리의 이모', AUNT, 'aunt'),
            ('npc_m4', 'sit_ground', -14.8, -19.4, -4.2, -3.0, 'l_sg_idle', '늙은 순례자', ELDER, 'pilgrim_elder'), ('npc_m4', 'crouch', -11.6, -20.4, -3.6, -6.4, 'l_sg_rest', '순례자', WORN[0], None), ('npc_f3', 'crouch', -15.6, -16.0, -1.0, -8.0, 'l_sg_cold', '순례자', WORN[1], None),
            ('npc_child_f', 'idle', -13.2, -19.4, 2.9, .4, 'idle', '아이', WORN[2], None), ('npc_child_m', 'idle', -14.6, -21.0, .9, -7.4, 'l_sg_idle', '아이', WORN[3], None), ('npc_m3', 'crouch', -12.4, -22.0, 3.8, -4.0, 'l_sg_rest', '순례자', WORN[4], None),
            ('npc_hood', 'crouch', -16.4, -18.4, -5.6, -.6, 'l_sg_gloom', '순례자', WORN[5], None), ('npc_f4', 'crouch', -10.4, -21.6, 6.2, -2.0, 'l_kn_rest', '순례자', WORN[1], None))
    for i, (body, anim, x, y, ex, ey, last, name, tint, talk) in enumerate(rows):
        shown = '어린 병사와 이모' if name == '하리의 이모' else name
        d = _person(s, body, anim, r(x, y), r(-6, -4), block=False, name='꿇어앉아 있던 여자' if talk == 'aunt' else shown, tint=tint, phase=i * .4, after='m05e_up&!m06_ask' if talk in ('mira', 'hari', 'aunt') else 'm05e_up', **({'talk': talk} if talk else {}), **({'wear': 'beads'} if talk == 'mira' else {}),
                    **({'size': .96} if talk == 'hari' else {}), **({'gait': 'old'} if talk == 'pilgrim_elder' else {}))
        end = r(ex, ey)
        look = fire if talk != 'hari' else (2768.0, 292.0)
        via = [list(r(-9.0 + i % 3, -13.4 + i % 2)), list(r(-1.5 + i % 2, -12.0))] if ex > -3 else [list(r(-9.0 + i % 3, -13.4))]
        d['walks'] = [dict(on='m05e_rest', wait=round(.4 + i * .55, 1), path=via + [[round(end[0], 1), round(end[1], 1)]], face=_face(end, look), anim=last)]
    for x, y, yaw in ((-13.0, -21.2, 40), (-15.4, -20.6, 110), (-11.2, -18.0, 10)):
        s.put('traveler_pack', r(x, y), yaw, after='m05e_up&!later:q_m05e')
    s.markers.append(dict(id='m05e_rest', type='reward', reward='levy', at=list(map(float, r(4, 5))), name='쉼터에 든 망자', faction='dead', need='m05e_up&!m05e_rest', flag='m05e_rest',
                          mobs=[['husk', 'elite'], ['husk', ''], ['husk', ''], ['husk', ''], ['lunger', ''], ['lunger', ''], ['husk', ''], ['husk', '']]))


def _beacon(s, n, c, need, **kw):
    s.markers.append(dict(id='m05f_fire%d' % n, type='interact', what='beacon', at=[c[0] - 2.5, c[1] - 5.0], yaw=45, name=('첫 등탑', '둘째 등탑', '기운 등탑')[n - 1] + '의 화로', flag='hama_tower_%d' % n, after=need, block=0, wide=2.6, **kw))


def _lived(s, f, rows):
    """사람이 지낸 흔적을 화로 둘레에 놓는다."""
    for name, x, y, yaw in rows:
        s.put(name, f(x, y), yaw, force=True)


def tower_1(m):
    """hama_02 첫 등탑: 궁수가 화로 앞을 겨누고 있다. 불이 오르면 건너편 집에서 한 사람이 나온다."""
    s = scenes.Late(m)
    c = (3210.5, 826.0)
    f = lambda x, y: (c[0] + x, c[1] + y)
    s.markers.append(dict(id='m05f_t1', type='reward', reward='levy', at=list(map(float, f(1.0, 2.0))), name='등탑을 지키는 궁수', faction='crown', need='m05f_ask&!m05f_t1', flag='m05f_t1',
                          stand=dict(cols=4, gap=2.6, face=45),
                          mobs=[['crown_shield', ''], ['crown_shield', ''], ['crown_bow', 'elite'], ['crown_bow', ''], ['crown_bow', ''], ['crown_bow', ''], ['crown_bow', '']]))
    for x, y, yaw in ((5.6, 5.0, 45), (-3.4, 8.2, 70)):
        s.put('st_stakes', f(x, y), yaw, .5, 1.0, force=True)
    # 여기서 먹고 자며 지킨 자리
    _lived(s, f, (('hm_ration', 9.6, -4.2, 30), ('lv_shields', 7.4, -7.0, 60), ('lw_a_stool', 7.9, -2.4, 10), ('lw_a_dishes', 8.6, -1.2, 80), ('firewood', -8.4, 4.8, 120), ('nm_w_bedding', -6.4, 7.0, 35), ('nm_w_bedding', -9.2, 7.6, 60)))
    _beacon(s, 1, c, 'm05f_t1')
    d = _person(s, 'npc_f3', 'idle', f(23.0, 15.0), f(0, 0), block=False, name='창을 연 여자', tint=WORN[2], after='m05f_t1', talk='window_1')
    end = f(4.4, 1.6)
    d['walks'] = [dict(on='hama_tower_1', wait=1.5, path=[list(f(13.0, 9.0)), [round(end[0], 1), round(end[1], 1)]], face=_face(end, f(-2.5, -5)), anim='look_around')]


def tower_3(m):
    """hama_04 기운 등탑: 무너진 층계가 화로를 덮었다. 치우고 불을 붙이면 다 오를 때까지 지킨다(settlements.json vigils lean_fire)."""
    s = scenes.Late(m)
    c = (4640.5, 716.0)
    f = lambda x, y: (c[0] + x, c[1] + y)
    for i, (x, y, yaw) in enumerate(((1.4, -3.4, 20), (-.4, -1.0, 80), (-4.4, -1.2, 140))):
        s.markers.append(dict(id='m05f_c%d' % (i + 1), type='interact', what='rubble', at=list(map(float, f(x, y))), yaw=yaw, name='화로를 덮은 층계 돌', flag='m05f_c%d' % (i + 1), text='돌이 갈라져 굴러 내렸다', after='m05f_ask'))
    # 무너질 때 같이 떨어진 층계 조각과, 돌을 치우다 두고 간 연장
    _lived(s, f, (('lw_a_bricks', 5.8, -4.6, 40), ('lw_h_steps', 8.4, -1.6, 115), ('lw_a_bricks', -7.0, 3.4, 200), ('lw_h_tiles', -4.8, 6.2, 80), ('lw_t_tools', 2.2, 7.4, 30), ('barrel', 7.6, 4.2, 10)))
    _beacon(s, 3, c, 'm05f_c1&m05f_c2&m05f_c3', vigil='lean_fire')
    d = _person(s, 'npc_child_m', 'idle', f(24.0, 14.0), f(0, 0), block=False, name='문틈으로 내다보던 아이', tint=WORN[4], after='m05f_c1&m05f_c2&m05f_c3', talk='window_3')
    end = f(4.6, .8)
    d['walks'] = [dict(on='hama_tower_3', wait=1.0, path=[list(f(12.0, 8.0)), [round(end[0], 1), round(end[1], 1)]], face=_face(end, f(-2.5, -5)), anim='look_around')]


def tower_2(m):
    """hama_10 둘째 등탑: 등지기가 화로를 막아선다. 기름을 숨긴 곳은 북동쪽 골목 끝이다. 기름을 가져오면 병사가 몰려온다."""
    s = scenes.Late(m)
    c = (4600.5, 2046.0)
    f = lambda x, y: (c[0] + x, c[1] + y)
    d = _person(s, 'npc_m3', 'fold_arms', f(3.4, 2.6), f(9, 9), block=False, name='등탑의 등지기', tint=[.58, .52, .46], routine=['look_around'], after='m05f_ask', talk='tower_man')
    d['wild'] = 1
    # 등지기가 여덟 해를 지낸 자리: 잠자리와 솥, 마른 기름통
    _lived(s, f, (('nm_w_bedding', 8.6, -3.8, 50), ('nm_pot', 6.6, -2.0, 0), ('lw_a_stool', 7.6, -.2, 200), ('lw_a_dishes', 6.0, -4.0, 20), ('firewood', 9.8, -.6, 130), ('oa_measurejar', 5.2, -6.6, 30), ('barrel', 7.2, -6.8, 0), ('barrel', 8.4, -7.4, 70)))
    s.find('m05f_oil', 'cache', (4754.6, 1905.0), '숨겨 둔 기름통', text='거적을 걷자 밀랍으로 봉한 기름통이 나왔다', yaw=20, look='traveler_pack', flag='m05f_oil', after='m05f_man')
    s.markers.append(dict(id='m05f_t2', type='reward', reward='levy', at=list(map(float, f(9.0, 9.0))), name='등탑으로 몰려온 병사', faction='crown', need='m05f_oil&!m05f_t2', flag='m05f_t2',
                          stand=dict(cols=5, gap=2.2, face=-135),
                          mobs=[['crown_shield', 'elite'], ['crown_shield', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_spear', ''], ['crown_bow', ''], ['crown_bow', '']]))
    _beacon(s, 2, c, 'm05f_t2')


def street(m):
    """hama_01."""
    s = scenes.Late(m)
    square(s)
    shelter(s)


ADD = {'hama_01': street, 'hama_02': tower_1, 'hama_04': tower_3, 'hama_10': tower_2}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
