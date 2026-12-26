"""묻힌 외곽 도시의 이야기(4막 메인 q_m08~q_m10c, 부탁 q_s14 q_s15 q_s24): 다 지은 땅에 사람·싸움 자리·물건을 더한다.

  glim_01 꺼진 골목의 등 · glim_02 잔광 도시(거점: 광장 사람들, 등불지기 헤온, 우물 창살, 거리 등 셋, 큰 등불 앞 싸움) · ash_01 야영지 곁 마른 우물
  fort_01 외곽 요새(검문 · 교대 신호 등 둘 · 얼굴 없는 영주 · 명부) · aqueduct_01 잠긴 수로(수문 둘 · 포식자 · 흐름표) · shrine_01·02 교단 성소(우리 셋 · 꺼 둔 등 둘 · 사제장)
  glim_04 교단이 끈 등 셋 · glim_05 버섯지기의 집
땅은 glim_maps·outer_maps가 짓는다. scenes.Late로 장 끝에 더하기만 한다."""
import json
import math
from pathlib import Path

import scenes
import water
from chain_story import WORN, _person
from hama_favors import _light, _pack
from hama_story import _face

HEON, GUARD, KAS, PRIEST = [.66, .52, .40], [.52, .58, .66], [.40, .38, .42], [.58, .60, .58]
LAMP = (951.0, 291.0)
BODY = ('npc_m', 'npc_f3', 'npc_m4', 'npc_f', 'npc_f2', 'npc_m3', 'npc_f4', 'npc_m2', 'npc_f3', 'npc_hood')
BAL = json.loads((Path(__file__).resolve().parents[2] / 'data' / 'balance.json').read_text())
FOES, KINDS = BAL['named']['foes'], BAL['enemies']


def _boss(id, stand_in):
    """보스가 balance에 들어오면 그 사람으로, 그 전에는 굳센 무리로 자리를 지킨다. 종류(enemies)로 들어온 큰 보스는 이름만 돌려주고 _named가 보스 표식을 놓는다(몸은 spawner BOSS_BY_MAP)."""
    if id in KINDS:
        return id
    return [[FOES[id]['kind'], 'named', id]] if id in FOES else stand_in


def _named(s, id, at, name, faction, need, mobs, **kw):
    need = '%s&!%s' % (need, id)     # 쓰러뜨린 뒤에는 다시 서지 않는다
    if isinstance(mobs, str):
        s.markers.append(dict(id=id, type='reward', reward='boss', at=[float(at[0]), float(at[1])], name=name, need=need, flag=id, **kw))
        return
    s.markers.append(dict(id=id, type='reward', reward='named', at=[float(at[0]), float(at[1])], name=name, faction=faction, need=need, flag=id, mobs=mobs, **kw))


def alley(m):
    """glim_01 꺼진 골목: 거리 등 하나를 켜면 어둠에 있던 것들이 불빛으로 몰려온다."""
    s = scenes.Late(m)
    at = (428.0, 436.0)
    # 승강로에서 내려 처음 보는 자리: 위에서 떨어져 옆으로 누워 박힌 집 둘과 꺼진 등, 굴러 나온 세간(첫 장면이 이 집을 보고 말한다)
    for mod, x, y, yaw in (('gl_fallen', 180.5, 194.0, 45), ('gl_fallen', 160.0, 212.5, 75), ('gl_low', 185.5, 199.5, 20), ('gl_streetlamp', 176.5, 188.5, 0), ('gl_streetlamp', 163.0, 206.0, 0), ('lw_g_beams', 177.4, 198.6, 30), ('lw_g_planks', 164.5, 214.6, 60), ('traveler_pack', 178.6, 201.4, 70)):
        s.put(mod, (x, y), yaw)
    s.put('gl_streetlamp', at, 0, .5, 3.0, until='m08_lamp')
    s.put('gl_streetlamp', at, 0, .5, 3.0, after='m08_lamp', glow=[6.2, 6.0, 26.0, 'ember'])
    s.put('traveler_pack', (424.6, 441.0), 40); s.put('firewood', (433.0, 434.4), 70, .8, .8)
    s.markers.append(dict(id='m08_lamp', type='interact', what='beacon', at=[430.0, 439.4], yaw=45, name='꺼진 거리 등', flag='m08_lamp', block=0, wide=1.2, need='m08_ask', say='심지까지 바싹 말라 있다'))
    _pack(s, 'm08_dark', (446.0, 452.0), '불빛을 보고 온 망자', 'sunken', 'm08_lamp', [['brute', 'elite'], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['lunger', ''], ['lunger', ''], ['lunger', '']], rush=1)


def folk(s):
    """잔광 도시 사람들. 짐승이 오는 밤(m10c)에는 다 숨고, 밤이 지나면 돌아온다."""
    def one(body, anim, at, to, name, i, **kw):
        for k, (a, u) in enumerate(((None, 'm10c_ask'), ('q_m10c', None))):
            d = _person(s, body, anim, at, to, block=False, name=name, tint=WORN[i % 6], phase=round(i * .37 % 3, 2), **({'after': a} if a else {}), **({'until': u} if u else {}), **{k2: v for k2, v in kw.items() if k2 in ('hold', 'routine', 'size')})
            d['wild'] = 1
    i = 0
    fire = (943.6, 316.0)
    for k, (r, a, anim) in enumerate(((3.0, 20, 'l_sg_idle'), (3.1, 75, 'l_sg_rest'), (2.9, 130, 'l_sg_idle'), (3.2, 200, 'l_sg_cold'), (3.0, 250, 'l_sg_rest'), (3.3, 310, 'l_sg_idle'))):
        at = (fire[0] + r * math.cos(math.radians(a)), fire[1] + r * math.sin(math.radians(a)))
        one('npc_elder' if k == 0 else BODY[(k * 3 + 1) % 10], anim, at, fire, '잔광 도시 사람', i); i += 1
    rows = [  # 자리, 보는 쪽, 몸, 동작, 이름
        ((972.8, 276.6), (972, 284), 'npc_f2', 'talk', '버섯 파는 사람'), ((971.0, 280.0), (972, 274), 'npc_m4', 'idle', '잔광 도시 사람'), ((974.6, 280.8), (972, 274), 'npc_f', 'fold_arms', '잔광 도시 사람'), ((976.8, 279.0), (972, 274), 'npc_child_f', 'idle', '아이'),
        ((986.6, 302.6), (992, 304), 'npc_m3', 'talk', '심지 파는 사람'), ((989.4, 301.0), (984, 302), 'npc_f3', 'idle', '잔광 도시 사람'), ((989.6, 304.4), (984, 302), 'npc_hood', 'look_around', '잔광 도시 사람'),
        ((937.6, 311.0), (940, 306), 'npc_f4', 'tired', '물 파는 사람'), ((940.2, 308.8), (936, 314), 'npc_m2', 'idle', '잔광 도시 사람'),
        ((931.4, 325.6), (929, 327), 'npc_f2', 'crouch', '버섯 고르는 사람'), ((934.8, 328.6), (932, 330), 'npc_m', 'crouch', '버섯 고르는 사람'), ((936.4, 332.0), (932, 330), 'npc_child_m', 'crouch', '아이'),
        ((947.0, 297.4), LAMP, 'npc_f3', 'look_around', '등불을 보러 온 사람'), ((949.2, 299.4), LAMP, 'npc_elder', 'idle', '등불을 보러 온 사람'), ((957.8, 290.2), LAMP, 'npc_child_f', 'idle', '아이'),
        ((964.6, 316.8), (962, 313), 'npc_child_m', 'idle', '아이'), ((961.8, 318.6), (964, 315), 'npc_child_f', 'look_around', '아이'), ((966.8, 319.8), (963, 317), 'npc_child_m', 'crouch', '아이'), ((970.6, 317.0), (964, 317), 'npc_f', 'fold_arms', '아이들 어머니'),
        ((943.4, 278.8), (944, 276), 'npc_m4', 'l_sg_rest', '장작 묶는 사람'), ((956.6, 268.4), (958, 275), 'npc_f4', 'idle', '잔광 도시 사람'), ((966.4, 271.6), (962, 276), 'npc_m', 'fold_arms', '잔광 도시 사람'),
        ((996.0, 293.6), (998, 290), 'npc_m2', 'look_around', '사다리를 고치는 사람'), ((981.0, 312.0), (978, 324), 'npc_hood', 'l_sg_gloom', '잔광 도시 사람'), ((976.2, 327.6), (978, 324), 'npc_f3', 'l_sg_rest', '잔광 도시 사람'),
        ((953.6, 330.2), (946, 326), 'npc_m3', 'tired', '짐 나르는 사람'), ((925.2, 296.0), (922, 292), 'npc_f', 'idle', '잔광 도시 사람'), ((958.4, 324.4), (962, 318), 'npc_m4', 'l_sg_idle', '잔광 도시 사람')]
    for at, to, body, anim, name in rows:
        one(body, anim, at, to, name, i); i += 1
    # 큰 등불 앞은 싸움 자리라 물건을 못 놓는다. 대신 사람이 있다: 버섯국을 타려고 단지 앞에 선 줄, 서서 이야기하는 둘과 셋
    for k in range(9):
        at = (round(968.0 + k * 1.22, 1), round(294.4 + k * .62 + (.35 if k % 3 == 1 else 0), 1))
        one(('npc_f', 'npc_m3', 'npc_elder', 'npc_f3', 'npc_child_f', 'npc_m', 'npc_hood', 'npc_f4', 'npc_m4')[k], ('idle', 'fold_arms', 'tired', 'idle', 'look_around', 'idle', 'tired', 'fold_arms', 'look_around')[k], at, (965.6, 292.0) if k == 0 else (at[0] - 1.2, at[1] - .6), '국을 기다리는 사람', i); i += 1
    for at, to, body, anim in (((973.0, 309.6), (971.6, 311.0), 'npc_m4', 'talk'), ((971.4, 311.2), (973.0, 309.8), 'npc_f2', 'fold_arms'), ((950.6, 309.0), (952.0, 310.4), 'npc_f', 'talk'), ((952.6, 310.2), (951.0, 309.6), 'npc_m', 'idle'), ((951.0, 311.2), (951.6, 309.6), 'npc_f4', 'look_around')):
        one(body, anim, at, to, '잔광 도시 사람', i); i += 1
    for at, to in (((919.6, 306.6), (908, 314)), ((925.4, 325.6), (914, 332)), ((1003.0, 296.0), (1014, 296)), ((958.0, 344.0), (956, 356))):
        one('npc_m2' if i % 2 else 'npc_m3', 'idle', at, to, '도시 파수', i, hold='spear', routine=['look_around']); i += 1


def town(m):
    m['about'] = '땅속 천장에 매달린 도시. 가운데 내려온 큰 등불 하나로 육천 명이 산다. 집마다 줄사다리가 내려와 있다.'
    s = scenes.Late(m)
    s.markers.append(dict(id='glim_town', type='settle', at=[958.0, 302.0], zone='g_town', name='잔광 도시', r=46.0, home=[950.0, 321.0], breach='m10c_ask&!q_m10c'))
    folk(s)
    # 성문: 파수 여섯이 반원으로 막아선다
    gate = (921.0, 318.6)
    on = '!m08_gate'
    d = _person(s, 'npc_coat_m', 'fold_arms', gate, (908, 330), block=False, name='헤온', tint=HEON, after='q_m07b&!m08_gate', talk='heon_gate'); d['wild'] = 1
    for i, a in enumerate((-62, -36, 36, 62)):
        r = 5.2
        b = math.radians(133 + a)
        at = (gate[0] + r * math.cos(b), gate[1] + r * math.sin(b))
        d = _person(s, 'npc_m2' if i % 2 else 'npc_m3', 'idle', at, (904, 334), block=False, name='도시 파수', hold='spear', tint=GUARD, phase=i * .4, after='q_m07b&!m08_gate', **({'talk': 'patrol_gate'} if i == 2 else {})); d['wild'] = 1
    # 헤온은 큰 등불 앞에 선다
    d = _person(s, 'npc_coat_m', 'idle', (959.4, 299.6), LAMP, block=False, name='헤온', tint=HEON, routine=['look_around', 'fold_arms'], after='m08_gate&!m10c_lord', talk='heon'); d['wild'] = 1
    d = _person(s, 'npc_m2', 'idle', (963.4, 297.6), (959, 300), block=False, name='젊은 파수', hold='spear', tint=GUARD, after='q_m08&!m10c_lord', talk='patrol'); d['wild'] = 1
    # 큰 등불의 빛: 이야기 하나 동안 한 번 가라앉는다
    s.put('ember_slab', (952.6, 295.8), 0, until='m10a_dim', glow=[8.0, 7.0, 46.0, 'ember'])
    s.put('ember_slab', (952.6, 295.8), 0, after='m10a_ask', glow=[8.0, 7.0, 46.0, 'ember'])
    s.put('ember_slab', (952.6, 295.8), 0, after='m10c_big&!q_m10c', glow=[9.0, 6.0, 60.0, 'ember'])
    # 큰 등불 둘레: 불빛에 기대어 키우는 버섯 상자, 물 단지와 앉는 자리
    for x, y, yaw in ((942.6, 297.0, 60), (940.8, 292.4, 85), (957.6, 283.2, 150), (962.2, 286.4, 135)):
        s.put('gl_mushbed', (x, y), yaw, 1.0, .8, force=True)
    for m_, x, y, yaw, r in (('kp_pots', 965.6, 292.0, 20, .7), ('log_bench', 947.0, 303.4, 25, .6), ('log_bench', 951.4, 305.6, 10, .6), ('log_bench', 966.6, 296.2, 110, .6), ('st_longtable', 971.6, 299.0, 95, 1.1), ('sacks', 973.4, 303.4, 30, .6), ('barrel', 943.0, 304.6, 0, .45), ('crate', 941.8, 306.2, 35, .5), ('st_wares', 953.0, 311.0, 10, .8), ('gl_shoes', 958.4, 309.4, 45, None)):
        s.put(m_, (x, y), yaw, r, 1.0, force=True) if r else s.put(m_, (x, y), yaw, force=True)
    # 우물 창살: 왼쪽 걸쇠 다음에 오른쪽
    s.find('m08_l1', 'remains', (929.6, 279.6), '왼쪽 걸쇠', text='걸쇠가 풀리며 창살 한쪽이 들렸다', look='none', verb='걸쇠 풀기', flag='m08_l1', after='m08_gate', block=0, wide=.8)
    s.find('m08_l2', 'remains', (933.4, 275.8), '오른쪽 걸쇠', text='창살이 위로 접혔다. 찬바람이 위에서 내려온다', look='none', verb='걸쇠 풀기', flag='m08_l2', after='m08_gate', need='m08_l1', say='창살이 덜컥 내려앉는다. 왼쪽 걸쇠부터 풀어야 한다', block=0, wide=.8)
    s.markers.append(dict(id='well_up', type='exit', to='ash_01', at=[935.4, 280.6], r=1.9, name='우물 위로 — 잿불 야영지', look='slope', need='m08_l2', say='창살이 막고 있다', hint='걸쇠를 왼쪽부터 풀면 열린다', arrive=[60.0, -23.0]))
    # 교단을 따라간 사람들의 아이 셋, 그리고 돌아온 부모
    for i, (x, y, anim) in enumerate(((962.4, 303.6, 'l_sg_idle'), (964.4, 301.8, 'l_sg_gloom'), (961.0, 305.6, 'l_sg_cold'))):
        d = _person(s, ('npc_child_f', 'npc_child_m', 'npc_child_f')[i], anim, (x, y), (959.4, 299.6), block=False, name='남겨진 아이', tint=WORN[i], phase=i * .5, after='m10a_tell&!m10c_ask'); d['wild'] = 1
    # 밤새 여기서 기다린 자리: 집에서 들고 나온 이불과 짐
    for mod, x, y, yaw in (('kp_pallet', 964.6, 305.2, 45), ('traveler_pack', 961.4, 307.4, 40), ('sacks', 966.6, 305.4, 100)):
        s.put(mod, (x, y), yaw, after='m10a_tell&!m10c_ask')
        d = _person(s, ('npc_f3', 'npc_m4', 'npc_f')[i], 'idle', (x + 1.3, y + 1.2), (x, y), block=False, name='돌아온 부모', tint=WORN[i + 2], phase=i * .4, after='m10b_chart&!m10c_ask'); d['wild'] = 1
    # 묶여 온 사제장
    d = _person(s, 'npc_m4', 'l_sg_rest', (956.0, 303.2), (959.4, 299.6), block=False, name='사제장', tint=PRIEST, after='m10b_chart&!m10c_l1', talk='priest_town'); d['wild'] = 1
    # 밤: 카스, 문짝으로 막은 골목
    d = _person(s, 'npc_hood', 'idle', (963.6, 303.8), (959.4, 299.6), block=False, name='카스', tint=KAS, after='m10b_tell&!q_m10c', talk='kas_night'); d['wild'] = 1
    d['walks'] = [dict(on='m10c_ask', path=[[948.0, 306.0], [930.4, 311.4]], face=_face((930.4, 311.4), (918, 322)), anim='look_around')]
    for x, y, yaw in ((914.0, 300.0, 100), (912.6, 326.0, 60), (1006.0, 288.0, 95), (1002.0, 326.0, 130), (962.0, 350.0, 10)):
        s.put('ld_barricade', (x, y), yaw, after='m10b_tell&!later:q_m10c')
    for n, (at, spot, name, guard) in enumerate((((926, 308), (928.6, 311.4), '우물가 거리 등', (914.0, 322.0)), ((976, 267), (977.6, 270.6), '계단 위 거리 등', (992.0, 262.0)), ((990, 320), (991.4, 323.6), '시장 거리 등', (1004.0, 334.0))), 1):
        _light(s, 'gl_streetlamp', at, 'm10c_l%d' % n, [6.2, 6.0, 26.0, 'ember'])
        s.markers.append(dict(id='m10c_l%d' % n, type='interact', what='beacon', at=list(map(float, spot)), yaw=45, name=name, flag='m10c_l%d' % n, after='m10c_ask', block=0, wide=1.2, vigil='glim_lamp_%d' % n))
    _named(s, 'm10c_lord', (964.0, 304.0), '등불을 삼키는 자', 'beasts', 'm10c_l1&m10c_l2&m10c_l3', _boss('lamp_eater', [['beast_alpha', 'elite'], ['rift_brute', 'elite'], ['rift_beast', 'elite'], ['beast', ''], ['beast', '']]))
    _pack(s, 'm10c_pups', (993.0, 283.0), '계단으로 올라온 새끼 짐승', 'beasts', 'm10c_lord', [['rift_beast', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', '']])
    # 아랫거리에서 올라오는 사람들
    for i in range(12):
        body = ('npc_child_m', 'npc_child_f')[i % 2] if i in (2, 5, 9) else BODY[(i * 7 + 3) % 10]
        end = (966 + (i * 5) % 14, 292 + (i * 7) % 16)
        d = _person(s, body, 'crouch', (988.6 + (i % 3) * .8, 280.4 + (i % 4) * .7), (980, 290), block=False, name='아랫거리 사람', tint=WORN[i % 6], phase=i * .3, after='m10c_pups&!later:q_m10c', **({'talk': 'low_woman'} if i == 0 else {})); d['wild'] = 1
        d['walks'] = [dict(on='m10c_pups', wait=round(.6 + i * .9, 1), path=[[984.0, 286.0 + i % 3], [float(end[0]), float(end[1])]], face=_face(end, LAMP), anim=('l_sg_idle', 'l_sg_rest', 'l_sg_cold', 'tired')[i % 4])]
    # 첫 잔: 등불 앞 돌계단
    d = _person(s, 'npc_coat_m', 'l_sg_gloom', (957.8, 297.8), (962, 304), block=False, name='헤온', tint=HEON, after='m10c_lord&!q_m10c', talk='heon_step'); d['wild'] = 1
    d = _person(s, 'npc_m2', 'idle', (961.6, 299.4), (957.8, 297.8), block=False, name='젊은 파수', tint=GUARD, after='m10c_lord&!q_m10c', talk='patrol_step'); d['wild'] = 1
    # 그 뒤
    d = _person(s, 'npc_coat_m', 'idle', (959.4, 299.6), (966, 306), block=False, name='헤온', tint=HEON, routine=['look_around', 'tired'], after='q_m10c&!s24_bag', talk='heon_after'); d['wild'] = 1
    d = _person(s, 'npc_coat_m', 'idle', (959.4, 299.6), (966, 306), block=False, name='헤온', tint=HEON, routine=['look_around', 'tired'], after='q_s24', talk='heon_after'); d['wild'] = 1
    d = _person(s, 'npc_hood', 'idle', (929.6, 312.6), (920, 322), block=False, name='카스', tint=KAS, routine=['look_around'], after='q_m10c&!s15_l3', talk='kas'); d['wild'] = 1
    d = _person(s, 'npc_hood', 'idle', (921.0, 318.6), (910, 328), block=False, name='카스', tint=KAS, routine=['look_around', 'fold_arms'], after='later:q_s15', talk='kas_gate'); d['wild'] = 1
    # 이름표 벽
    s.put('gl_names', (944.0, 301.6), 45, after='q_s14')
    d = _person(s, 'npc_f3', 'look_around', (946.2, 304.4), (944, 301.6), block=False, name='파란 문 집 여자', tint=WORN[1], after='s14_wall', talk='bluedoor'); d['wild'] = 1
    # 관을 두드리는 아이
    s.put('kp_pipes', (992.6, 279.8), 45, after='later:q_m10c')
    d = _person(s, 'npc_child_m', 'crouch', (993.2, 281.9), (992.6, 279.8), block=False, name='관을 두드리는 아이', tint=WORN[3], after='later:q_m10c', talk='pipekid'); d['wild'] = 1
    d = _person(s, 'npc_m2', 'idle', (989.2, 284.8), (993.4, 282.4), block=False, name='젊은 파수', hold='spear', tint=GUARD, after='later:q_m10c', talk='patrol_low'); d['wild'] = 1
    d = _person(s, 'npc_coat_m', 'idle', (990.8, 286.4), (993.4, 282.4), block=False, name='헤온', tint=HEON, after='s24_bag&!q_s24', talk='heon_low'); d['wild'] = 1


def well(m):
    """ash_01 야영지 담 밖의 마른 우물: 하론이 등을 들고 나와 있고, 배웅 온 파수가 하늘을 본다."""
    s = scenes.Late(m)
    s.markers.append(dict(id='well_down', type='exit', to='glim_02', at=[58.0, -24.6], r=1.7, name='마른 우물 아래로 — 잔광 도시', look='slope', need='m08_l2', say='마른 우물이다. 바닥에서 찬바람이 올라온다', hint='우물 밑의 창살은 안쪽에서만 열린다', arrive=[938.0, 283.4]))
    d = _person(s, 'npc_coat_f', 'lantern', (55.4, -22.0), (60, -24), block=False, name='문지기', hold='lantern', after='m08_l2&!q_m08', talk='gatekeeper_well', tint=[.52, .56, .6], coat=[.85, .8, .74], look=[.9, .84, .78, 1.0, 1.0, 1.0], size=1.01); d['wild'] = 1
    for p in list(s.props):   # 우물가에 나와 있는 동안 문 앞은 빈다: 가기 전의 하론과 돌아온 뒤의 하론
        if p.get('talk') == 'gatekeeper' and 'after' not in p:
            back = {k: v for k, v in p.items() if k != 'until'}
            back['after'] = 'q_m08'
            p['after'] = '!m08_l2'
            s.props.append(back)
    d = _person(s, 'npc_m2', 'look_around', (61.2, -21.4), (64, -28), block=False, name='젊은 파수', tint=GUARD, after='m08_l2&!q_m08', talk='patrol_well'); d['wild'] = 1
    # 밤이 지난 뒤 땅 밑에서 올라온 사람들
    for i, (x, y, anim) in enumerate(((52.4, -20.6, 'l_sg_idle'), (50.2, -18.8, 'l_sg_rest'), (53.4, -17.6, 'look_around'), (48.8, -21.8, 'l_sg_cold'), (51.0, -23.6, 'tired'), (46.6, -19.0, 'idle'))):
        d = _person(s, ('npc_child_f' if i == 2 else BODY[(i * 3 + 2) % 10]), anim, (x, y), (52, -20) if i != 2 else (60, -40), block=False, name='아랫거리에서 온 사람', tint=WORN[i % 6], phase=i * .4, after='later:q_m10c', **({'talk': 'low_camp'} if i == 0 else {})); d['wild'] = 1
    for m_, x, y, yaw in (('traveler_pack', 51.8, -17.0, 20), ('traveler_pack', 47.6, -17.2, 100), ('sacks', 49.6, -24.8, 40)):
        s.put(m_, (x, y), yaw, after='later:q_m10c')


def fort(m):
    """fort_01: 첫째 짐 앞 검문 → 숙소의 교대 규정 → 신호 등 둘(켜면 그 자리의 병사가 창을 내린다) → 안마당의 영주 → 명부."""
    s = scenes.Late(m)
    row = lambda *a: [list(x) for x in a]
    _pack(s, 'm09_p1', (18.0, 28.0), '첫째 짐을 지키는 병사', 'garrison', 'm09_ask', row(('faceless_shield', 'elite'), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_archer', ''), ('garrison_archer', '')), stand=dict(cols=4, gap=2.2, face=45))
    s.find('m09_relief', 'remains', (-20.4, -26.2), '침상 밑의 교대 규정', text='「교대는 신호 등으로 알린다. 신호 등이 켜지면 창을 내리고 자리를 넘길 것.」 마지막 교대 날짜 옆 칸이 비어 있다', look='stele_ledger', verb='교대 규정 읽기', flag='m09_relief', after='m09_p1', block=0)
    for n, (sig, post, face, name, who) in enumerate((((84.0, -37.0), (118.8, -65.0), 135, '짐 세는 마당의 신호 등', '짐 세는 마당의 병사'), ((262.0, -262.0), (226.0, -284.0), -45, '안마당 어귀의 신호 등', '안마당 어귀의 병사')), 1):
        s.put('gl_signal', sig, 45, .8, 3.0, force=True, until='m09_r%d' % n)
        s.put('gl_signal', sig, 45, .8, 3.0, force=True, after='m09_r%d' % n, glow=[5.0, 6.0, 26.0, 'ember'])
        s.markers.append(dict(id='m09_r%d' % n, type='interact', what='beacon', at=[sig[0] + 1.4, sig[1] + 1.4], yaw=45, name=name, flag='m09_r%d' % n, block=0, wide=1.0, need='m09_relief', say='신호 등이다. 언제 켜는 등인지 모른다', sound='world/rune_window'))
        s.markers.append(dict(id='m09_g%d' % n, type='reward', reward='levy', at=[float(post[0]), float(post[1])], name=who, faction='garrison', need='m09_ask&!m09_lord', flag='m09_g%d' % n, ease='m09_r%d' % n, end='m09_lord', stand=dict(cols=5, gap=2.2, face=face),
                              mobs=row(('faceless_shield', 'elite'), ('faceless_shield', 'elite'), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_archer', ''), ('garrison_archer', ''), ('garrison_archer', ''))))
    _named(s, 'm09_lord', (170.4, -337.3), '얼굴 없는 영주', 'garrison', 'm09_ask', _boss('fort_lord', row(('faceless_shield', 'elite'), ('faceless_shield', 'elite'), ('garrison_archer', 'elite'))))
    s.find('m09_roll', 'remains', (153.2, -354.5), '마지막 통행 명부', text='「탑의 학파에서 보낸 짐 아홉. 덮개를 걷지 말 것. 가는 곳은 하강로.」 밑에 손으로 쓴 글. 「여덟은 쇠사슬 같다. 아홉째는 뜨거워서 말도 못 다가간다. 틈으로 빛이 샌다.」', look='none', verb='명부 읽기', flag='m09_roll', after='m09_lord', block=0, wide=1.0)
    # 이름표를 거두어(q_s14)
    for n, (x, y) in enumerate(((-33.4, -46.6), (-50.2, -30.4), (48.8, -8.4)), 1):
        s.put('ash_kneel', (x, y), 200 + n * 50, after='s14_ask&!later:q_s14')
        s.find('s14_t%d' % n, 'remains', (x + 1.0, y + .8), '멈춰 선 병사', text=('목에서 이름표를 벗겼다. 뒷면에 「동쪽 셋째 집」', '이름표 뒷면에 「우물가 파란 문」이라고 긁어 놓았다', '이름표 둘을 한 끈에 꿰어 걸고 있다. 「형제. 같이 걸 것」')[n - 1], look='none', verb='이름표 거두기', flag='s14_t%d' % n, after='s14_ask', block=0)
    s.markers.append(dict(id='s14_roen', type='reward', reward='levy', at=[-24.0, -44.0], name='제 이름을 잊은 병사 로엔', faction='garrison', need='s14_t1&s14_t2&s14_t3&!s14_roen', flag='s14_roen', mobs=row(('faceless_shield', 'elite'), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_husk', ''), ('garrison_archer', ''), ('garrison_archer', ''))))
    s.put('gl_names', (-18.6, -40.4), 45, after='s14_ask')
    s.find('s14_wall', 'remains', (-16.6, -38.4), '숙소의 이름표 벽', text='세어 보니 삼백한 개다. 마지막 하나는 나무를 깎아 만들었다. 「헤리. 돌계단 집. 형이 보내서 옴. 형한테는 말하지 말 것.」', look='none', verb='이름표 세기', flag='s14_wall', after='s14_roen', block=0, wide=1.0)


def sluice(m):
    """aqueduct_01: 첫 수문 → 파수 다섯 → 둘째 수문(물이 빠질 때까지 지키기) → 포식자 → 흐름표."""
    s = scenes.Late(m)
    _pack(s, 'm10a_g1', (136.0, -128.0), '수문에 엉겨 붙은 망자', 'sunken', 'm10a_ask', [['brute', 'elite'], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['lunger', ''], ['lunger', ''], ['husk_priest', '']])
    s.find('m10a_s1', 'remains', (143.6, -146.4), '첫 수문의 손바퀴', text='손바퀴가 돌아가고 물이 한 뼘 내려갔다. 안쪽에서 물소리가 커진다', look='none', verb='손바퀴 돌리기', flag='m10a_s1', after='m10a_g1', block=0, wide=1.0)
    s.find('m10a_boots', 'remains', (192.6, -97.4), '가지런히 벗어 둔 장화 다섯 켤레', text='장화 속에 쪽지가 말려 있다. 「도관에 입 댄 놈 봄. 셋이 물렸다. 둘째 수문은 도관 다섯 있는 데. 물이 다 빠져야 놈이 바닥에 닿는다.」', look='none', verb='쪽지 꺼내 읽기', flag='m10a_boots', after='m10a_s1', block=0)
    s.put('kp_valve', (149.4, -250.4), 45, 1.2, 2.4, force=True)
    s.markers.append(dict(id='m10a_s2', type='interact', what='bell', at=[150.8, -248.6], yaw=45, name='둘째 수문의 손바퀴', flag='m10a_s2', after='m10a_boots', block=0, wide=1.0, verb='손바퀴 돌리기', look='none', vigil='sluice_two', sound='world/rune_window'))
    _named(s, 'm10a_lord', (162.6, -383.3), '수로의 포식자', 'beasts', 'm10a_s2', _boss('aque_eater', [['crystal_predator', 'elite'], ['rift_beast', 'elite'], ['rift_beast', '']]))
    s.put('kp_chart', (156.0, -390.0), 45, force=True)
    s.find('m10a_chart', 'remains', (158.4, -387.6), '물 빠진 벽의 그림', text='도관의 흐름을 그린 그림이다. 화살표가 모두 아래에서 위로 간다. 맨 아래 칸에 「빛이 나오는 곳. 내려가지 말 것.」', look='none', verb='그림 살피기', flag='m10a_chart', after='m10a_lord', block=0, wide=1.0)
    # 막힌 물길(q_s24)
    _pack(s, 's24_pups', (-62.0, -48.0), '물길을 막은 새끼 짐승', 'beasts', 's24_ask', [['rift_beast', 'elite'], ['rift_beast', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', '']])
    s.put('kp_pipes', (-70.4, -56.2), 45, after='s24_ask'); s.put('nm_w_tools', (-67.6, -54.6), 30, after='s24_ask')
    s.find('s24_bag', 'remains', (-66.8, -53.0), '일곱째 골목의 관', text='관의 구멍을 옷으로 막아 놓았다. 벽에 분필 글씨. 「일곱째에 열여덟. 문이 안 열림. 여기를 놓으면 앞의 여섯이 잠긴다.」 그 밑에 「꼬마가 두드린다. 대답하면 이리로 올 것이다. 하지 말 것.」', look='none', verb='살피기', flag='s24_bag', after='s24_pups', block=0, wide=.8)


def shrine_up(m):
    """shrine_01: 우리 셋을 열고, 안에 남겠다는 신도를 만난다."""
    s = scenes.Late(m)
    pens = (((33.4, -104.2), 'm10b_g1', (42.0, -112.0)), ((96.6, -158.6), 'm10b_g2', (106.0, -152.0)), ((146.6, -124.8), 'm10b_g3', (152.0, -136.0)))
    for n, (at, g, post) in enumerate(pens, 1):
        s.put('cage', at, 45, 1.1, 2.0, force=True)
        d = _person(s, BODY[(n * 4) % 10], 'l_sg_gloom', (at[0] + .1, at[1] + .1), (at[0] + 3, at[1] + 3), block=False, name='우리에 갇힌 신도', tint=WORN[n], after='m10b_ask&!later:q_m10b', phase=n * .5); d['wild'] = 1
        end = (at[0] + 3.4, at[1] + 3.0)
        d['walks'] = [dict(on='m10b_c%d' % n, wait=.8, path=[[at[0] + 1.8, at[1] + 1.6], [round(end[0], 1), round(end[1], 1)]], face=45, anim='tired')]
        mobs = [['lamp_husk', 'elite'], ['lamp_husk', ''], ['lamp_husk', ''], ['husk_priest', ''], ['lunger', ''], ['lunger', '']] if n > 1 else [['rift_beast', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['lamp_husk', '']]
        _pack(s, g, post, '우리를 지키는 것들', 'beasts' if n == 1 else 'abbey', 'm10b_ask', mobs)
        s.find('m10b_c%d' % n, 'remains', (at[0] + 1.3, at[1] + 1.1), '우리의 빗장', text='빗장을 뽑았다. 안에 있던 사람이 문을 붙잡고 천천히 나온다', look='none', verb='빗장 뽑기', flag='m10b_c%d' % n, after=g, block=0, wide=.6)
    d = _person(s, 'npc_f3', 'l_sg_gloom', (222.0, -148.4), (218, -140), block=False, name='어둠 속의 신도', tint=WORN[4], after='m10b_c1&m10b_c2&m10b_c3&!m10b_chart', talk='believer'); d['wild'] = 1
    d['walks'] = [dict(on='m10b_bel', wait=.5, path=[[214.0, -151.0], [200.0, -154.0]], gone=True)]
    # 같이 넘어온 사람들: 불을 끈 채 층계 쪽을 보고 꿇어앉아 있다. 말을 걸어도 돌아보지 않는다
    for k, (x, y) in enumerate(((214.6, -160.2), (217.4, -161.6), (220.6, -160.0), (223.4, -158.8), (216.4, -157.0), (219.6, -155.8), (212.8, -156.4), (226.0, -156.2))):
        d = _person(s, BODY[(k * 3) % 10], ('l_kn_rest', 'l_sg_gloom', 'l_kn_rest', 'l_sg_cold')[k % 4], (x, y), (x - 6, y - 8), block=False, name='꿇어앉은 신도', tint=WORN[k % 6], phase=round(k * .41 % 3, 2), after='m10b_ask&!m10b_chart'); d['wild'] = 1
    for mod, x, y, yaw in (('gl_snuffed', 211.6, -160.6, 60), ('kp_pallet', 226.6, -151.6, 45), ('sacks', 220.8, -145.6, 15), ('lantern', 223.6, -147.2, 0), ('lantern', 218.0, -153.6, 40)):
        s.put(mod, (x, y), yaw, after='m10b_ask')


def shrine_low(m):
    """shrine_02: 가둬 둔 등 둘을 켜고, 관에 귀를 댄 사제장을 만난다."""
    s = scenes.Late(m)
    for n, (at, post, name) in enumerate((((120.4, -15.4), (112.0, -24.0), '칸에 가둔 등'), ((163.4, -125.6), (156.0, -118.0), '열주 사이의 꺼진 등')), 1):
        s.put('ash_brazier', at, 0, .8, 1.0, force=True, until='m10b_w%d' % n)
        s.put('ash_brazier', at, 0, .8, 1.0, force=True, after='m10b_w%d' % n, blaze=[1.0, .9, 1.4], glow=[2.0, 6.0, 22.0, 'ember'])
        _pack(s, 'm10b_h%d' % n, post, '등을 가둔 자들', 'abbey', 'm10b_bel', [['husk_priest', 'elite'], ['lamp_husk', 'elite'], ['lamp_husk', ''], ['lamp_husk', ''], ['lamp_husk', ''], ['lunger', ''], ['lunger', ''], ['husk_priest', '']])
        s.markers.append(dict(id='m10b_w%d' % n, type='interact', what='beacon', at=[at[0] + 1.2, at[1] + 1.2], yaw=45, name=name, flag='m10b_w%d' % n, after='m10b_h%d' % n, block=0, wide=.8))
    s.put('kp_pipes', (159.4, -308.6), 45, 1.0, 2.0, force=True)
    # 새는 관 밑의 젖은 바닥과 수로 기술자의 연장. 싸움 자리라 걸리지 않는 낮은 것만
    for mod, x, y, yaw in (('kp_shallow', 166.4, -309.4, 45), ('kp_shallow', 157.4, -301.4, 45), ('traveler_pack', 157.2, -304.2, 60), ('lantern', 158.4, -303.0, 0)):
        s.put(mod, (x, y), yaw)
    d = _person(s, 'npc_m4', 'idle', (161.0, -306.6), (159.4, -308.6), block=False, name='사제장', tint=PRIEST, after='m10b_bel&!m10b_priest', talk='priest_pipe'); d['wild'] = 1
    _named(s, 'm10b_down', (164.8, -303.4), '교단 사제장', 'abbey', 'm10b_priest', _boss('shrine_priest', [['husk_priest', 'elite'], ['husk_priest', 'elite'], ['rift_beast', 'elite'], ['lamp_husk', '']]))
    d = _person(s, 'npc_m4', 'l_kn_rest', (161.0, -306.6), (166, -302), block=False, name='사제장', tint=PRIEST, after='m10b_down&!m10b_chart', talk='priest_down'); d['wild'] = 1
    s.put('kp_chart', (150.6, -323.0), 45, force=True)
    s.find('m10b_chart', 'remains', (152.6, -320.8), '교단의 도관도', text='빛이 아래에서 위로 올라온다. 맨 아래에 해가 그려져 있다. 구석에 작은 글씨. 「짐승이 등불을 먹기만 하고 돌려주지 않는다. 신도들에게 뭐라고 말해야 하나.」', look='none', verb='도관도 읽기', flag='m10b_chart', after='m10b_down', block=0, wide=1.0)
    water.pools(m)   # 물 모델은 까만 구멍으로 보여서 바닥 물로 바꿔 깐다. 물건 목록을 새로 짜므로 맨 끝에


def snuffed(m):
    """glim_04: 교단이 끈 등 셋(q_s15)."""
    s = scenes.Late(m)
    for n, at in enumerate(((303.9, 688.7), (283.7, 769.2), (263.6, 839.4)), 1):
        for p in s.props:
            if p['m'] == 'gl_streetlamp' and math.dist(p['at'][:2], at) < 5 and 'after' not in p:
                lit = dict(p); lit.pop('r', None); lit.update(after='s15_l%d' % n, glow=[6.2, 6.0, 26.0, 'ember']); p['until'] = 's15_l%d' % n; s.props.append(lit); break
        else:
            raise SystemExit('교단이 끈 등이 없다 %d' % n)
        s.markers.append(dict(id='s15_l%d' % n, type='interact', what='beacon', at=[at[0], at[1]], yaw=45, name='교단이 끈 거리 등', flag='s15_l%d' % n, after='s15_ask', block=0, wide=1.0))
        _pack(s, 's15_b%d' % n, (299, 700) if n == 1 else (at[0] + 12, at[1] + 6), '불빛을 보고 온 짐승', 'beasts', 's15_l%d' % n, [['beast_alpha', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', '']], rush=1)


def hut(m):
    """glim_05 버섯지기의 집 앞 등(q_s15 끝)."""
    s = scenes.Late(m)
    at = (909.6, 893.4)
    s.put('gl_streetlamp', at, 0, .5, 3.0, force=True, until='s15_hut')
    s.put('gl_streetlamp', at, 0, .5, 3.0, force=True, after='s15_hut', glow=[6.2, 6.0, 26.0, 'ember'])
    s.markers.append(dict(id='s15_hut', type='interact', what='beacon', at=[911.0, 895.6], yaw=45, name='버섯지기네 등', flag='s15_hut', after='s15_l1&s15_l2&s15_l3', block=0, wide=1.0, vigil='hut_lamp'))
    d = _person(s, 'npc_hood', 'idle', (907.2, 896.6), at, block=False, name='카스', tint=KAS, after='s15_l3&!later:q_s15', talk='kas_hut'); d['wild'] = 1
    for body, x, y, name, talk, ex, ey in (('npc_child_m', 911.4, 885.6, '버섯지기네 아이', 'child_hut', 909.4, 898.4), ('npc_elder', 913.4, 885.0, '버섯지기 할머니', 'gran_hut', 912.4, 899.6)):
        d = _person(s, body, 'idle', (x, y), (908, 896), block=False, name=name, tint=WORN[2 if 'child' in talk else 4], after='s15_hut', talk=talk); d['wild'] = 1
        d['walks'] = [dict(on='s15_hut', wait=.6 if 'child' in talk else 2.0, path=[[x, 889.0], [ex, ey]], face=_face((ex, ey), (907.2, 896.6)), anim='idle')]


ADD = {'glim_01': alley, 'glim_02': town, 'ash_01': well, 'fort_01': fort, 'aqueduct_01': sluice, 'shrine_01': shrine_up, 'shrine_02': shrine_low, 'glim_04': snuffed, 'glim_05': hut}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
