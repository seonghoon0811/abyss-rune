"""동쪽 관문 터의 이야기(2막 메인 「관문의 불」 q_m05d): 다 지은 들판에 사람·싸움 자리·물건을 더한다.

땅은 ash_rest.east_gate가 짓는다. 여기서는 scenes.Late로 장 끝에 더하기만 하므로 이미 놓인 물건의 자리는 바뀌지 않는다.
  ash_01 지도 앞의 리오르와 하벨 · 곡식을 싣고 온 노새
  ash_11 큰 화톳불 둘레의 장작더미 · 장작을 빼내는 약탈단(불 끄는 마딘) · 담 뒤에 숨은 짐꾼 셋 · 불 지키기(settlements.json vigils east_fire)"""
import math

import build_maps as B
import scenes
from chain_story import OCHRE, WORN, _person

TEAL, STRAW = [.72, .95, .98], [1.0, .86, .66]   # 바람길 상단 두 사람이 ash_02에서 입은 옷빛 그대로


def camp(m):
    """잿불 야영지(ash_01)."""
    s = scenes.Late(m)
    # 부탁을 받을 때: 북문 안쪽, 문지기 앞에 리오르가 쪼그려 앉아 있다
    on = 'q_m05c&!m05d_lit'
    _person(s, 'npc_m2', 'crouch', (-3.4, -17.6), (-1.4, -16.6), block=False, name='리오르', tint=TEAL, after=on, talk='lior_camp')
    _person(s, 'npc_m', 'idle', (-4.0, -18.9), (-2.4, -17), block=False, name='하벨', tint=STRAW, size=.95, routine=['look_around'], after=on, talk='habel_camp')
    # 불이 이어진 뒤: 북문 안팎에 짐 부린 노새와 자루가 늘어선다
    on = 'm05d_lit'
    _person(s, 'npc_m2', 'idle', (-3.0, -19.6), (-1.4, -16.6), block=False, name='리오르', tint=TEAL, routine=['look_around'], after=on, talk='lior_grain')
    k = _person(s, 'npc_coat_m', 'idle', (-1.4, -18.6), (-1.4, -16.6), block=False, name='등 고치는 남자', look=[.9, .84, .8, .3, .27, .25], after='m05d_lit&!later:q_m05d', talk='kinan_gate')
    k['walks'] = [dict(on='q_m05d', path=[[-1.6, -21.6], [-3.6, -26.4], [-4.2, -34.0], [-8.0, -52.0]], gone=True)]
    on = 'm05d_lit&!later:q_m05d'
    _person(s, 'npc_m', 'idle', (-8.2, -30.6), (-9.6, -32.4), block=False, name='하벨', tint=STRAW, size=.95, routine=['look_around'], after=on, talk='habel_grain')
    for x, y, yaw in ((-9.8, -32.6, 200), (-12.4, -34.0, 165), (.8, -32.4, 150), (3.4, -34.2, 190), (-7.6, -37.6, 175), (1.6, -38.0, 205)):
        s.props.append(dict(m='animal', kind='mule', at=[x, y], yaw=yaw, r=.42, h=1.6, after=on))
    for i, (body, anim, x, y, tx, ty, line) in enumerate((('npc_m4', 'crouch', -8.0, -24.4, -7.2, -24.9, ['보리랑 콩이에요. 이만큼 쌓인 거 처음 봐요.']), ('npc_f2', 'idle', -1.0, -31.2, .8, -32, ['뒷발 쪽으로 가지 마세요. 차요.']), ('npc_m3', 'tired', -11.4, -31.4, -12.4, -34, None))):
        _person(s, body, anim, (x, y), (tx, ty), block=False, name='짐 내리는 사람', tint=WORN[i], phase=i * .7, after=on, **({'lines': line} if line else {}))
    for x, y, yaw in ((-9.4, -24.4, 20), (-9.0, -25.6, 80), (-10.6, -25.0, 150)):
        s.put('sacks', (x, y), yaw, .6, .8, force=True, after='m05d_lit')
    # 부탁 「쿵, 쿵, 쉬고, 쿵」(q_s29)이 끝나 가면 소라가 리안 곁에 앉는다
    _person(s, 'npc_f3', 'sit_ground', (-17.3, -4.1), (-20.6, -4.0), block=False, name='소라', tint=[.60, .44, .42], after='s29_wake', talk='sora_home')['wild'] = 1


FIRE = (2092, -62)


def gate(m):
    """동쪽 관문 터(ash_11)."""
    s = scenes.Late(m)
    f = lambda x, y: (FIRE[0] + x, FIRE[1] + y)
    for k in m['landmarks']:
        if k['id'] == 'east_beacon':
            k['flag'] = 'm05d_lit'   # 끝까지 지킨 순간에 탄다
    # 두 달 동안 져 나른 장작: 그릇 둘레에 가지런한 더미 넷, 싸움 자리에는 마딘 패가 빼내다 만 나무가 흩어졌다
    for x, y, yaw in ((-7.6, 1.6, 80), (-6.4, 5.4, 40), (6.6, 4.4, -35), (8.0, .6, -80)):
        s.put('firewood', f(x, y), yaw, 1.0, .8, force=True)
    for x, y, yaw in ((1.4, 12.6, 20), (3.2, 14.0, 65), (-2.4, 14.8, 110), (5.4, 11.4, 160), (-.6, 17.0, 45), (6.8, 16.2, 5)):
        s.put('fallen_log', f(x, y), yaw, w=1.7)
    s.put('st_handcart', f(9.6, 14.4), 30, 1.1, 1.0, force=True)
    s.put('st_handcart', f(-12.6, 6.6), 115, 1.1, 1.0, force=True)
    for x, y in ((11.6, 11.0), (-4.4, 19.0)):
        s.put('lv_torch', f(x, y), 0, .4, 1.7)
    # 장작을 빼내는 약탈단: 말을 마칠 때까지는 사람으로 서 있고, 같은 자리에서 싸움이 된다
    on = 'm05d_ask&!m05d_meet&!m05d_band'
    n = _person(s, 'raider_mh', 'mq_idle', f(2.4, 13.0), f(-4, 26), name='불 끄는 마딘', size=1.48, tint=[.66, .70, .74], after=on, talk='madin')
    n.update(cap='wethood', held='rakehook', relic='waterskins', set=1)
    for i, (x, y, tx, ty, anim) in enumerate(((5.6, 10.2, 6.6, 4.4, 'kneel_fix'), (-3.4, 9.0, -6.4, 5.4, 'crouch'), (7.6, 13.0, 9.6, 14.4, 'kneel_fix'), (-.8, 16.4, -4, 26, 'fold_arms'))):
        _person(s, 'raider_mh', anim, f(x, y), f(tx, ty), block=False, name='약탈단 잔당', tint=[.56, .5, .46], phase=i * .8, after=on)
    s.markers.append(dict(id='m05d_band', type='reward', reward='named', at=list(map(float, f(2.4, 13.0))), name='불 끄는 마딘', faction='raiders', need='m05d_meet&!m05d_band', flag='m05d_band',
                          mobs=[['raider', 'named', 'madin']] + [['raider', '']] * 3 + [['xbow', '']]))
    # 담 뒤에 숨은 짐꾼 셋: 마딘이 쓰러지고도 담 뒤에 있다가, 불이 다 오르면 나와 불가에 선다
    on = 'm05d_ask&!later:q_m05d'
    for i, (body, x, y, name) in enumerate((('npc_m4', -22.6, 6.2, '장작 지던 사람'), ('npc_f3', -24.2, 7.4, '장작 지던 사람'), ('npc_m2', -22.4, 8.6, '장작 지던 사람'))):
        d = _person(s, body, 'crouch', f(x, y), f(-6, 6), block=False, name=name, tint=WORN[i + 1], phase=i * .5, after=on, **({'talk': 'porter'} if i == 0 else {}))
        end = ((-5.4, 10.6), (-8.4, 9.4), (-3.0, 12.4))[i]
        d['walks'] = [dict(on='m05d_lit', path=[list(f(-20.0, 10.4 + i * .4)), list(f(-14.0, 10.6 + i * .5)), list(f(*end))], face=round(math.degrees(math.atan2(FIRE[1] - f(*end)[1], FIRE[0] - f(*end)[0])), 1), anim='idle')]
    s.markers.append(dict(id='m05d_fire', type='interact', what='beacon', at=list(map(float, FIRE)), yaw=45, name='동쪽 관문의 큰 화톳불', vigil='east_fire', flag='m05d_lit', after='m05d_wood', wide=5.0))


ADD = {'ash_01': camp, 'ash_11': gate}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
