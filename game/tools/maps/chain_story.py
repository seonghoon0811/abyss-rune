"""사슬 황무지의 이야기(2막 메인 「사슬 왕의 장부」 q_m05c): 다 지은 황무지에 사람·싸움 자리·물건을 더한다.

땅은 chain_maps가 짓는다. 여기서는 scenes.Late로 장 끝에 더하기만 하므로 이미 놓인 물건의 자리는 바뀌지 않는다.
  chain_01 줄마루의 줄지기 · 문짝의 이름 마흔 · 돌아온 사람들
  chain_05 문간의 서기와 값을 기다리는 줄 · 숨을 재는 방 · 장부의 방(가르드) · 뒷날 문밖에 선 천막
  부탁 「잘린 줄」(chain_01 남쪽 벼랑, chain_03 건너편) · 「쿵, 쿵, 쉬고, 쿵」(chain_05 감방)"""
import build_maps as B
import scenes

DUST, OCHRE, CLAY = [.58, .52, .46], [.62, .52, .40], [.52, .46, .44]
WORN = ([.50, .47, .43], [.46, .47, .49], [.55, .49, .42], [.44, .43, .42], [.52, .50, .46], [.48, .44, .40])


FACE = {'어린 병사': 'e_hari'}   # 제 얼굴과 옷이 따로 있는 사람(tools/assets/crown_foes.py)


def _person(s, body, anim, at, to, block=True, **kw):
    d = B.npc(body, anim, at, to, **kw)
    if kw.get('name') in FACE:
        d['dressed'] = FACE[kw['name']]
        d.pop('tint', None)
    if not block:
        d.pop('r', None)
    s.props.append(d)
    return d


def line_village(m):
    """줄마루(chain_01)."""
    s = scenes.Late(m)
    c = (1258, 1183)
    at = lambda x, y: (c[0] + x, c[1] + y)
    _person(s, 'npc_elder', 'tired', at(0, 0), at(3, 4), name='줄지기', tint=OCHRE, routine=['look_around'], after='q_m05b&!m05c_burn', talk='rope_keeper',
            lines=['바람 불 땐 줄을 두 번 감아.', '밤에는 등을 안 꺼. 올라올 사람이 있을지 몰라서.'])
    s.find('m05c_names', 'remains', at(9.8, 1.4), '이름이 적힌 문짝', '줄마루의 문짝', '끌려간 사람의 이름이 분필로 적혀 있다. 모두 마흔이다. 맨 아래 「자일」은 지워질 때마다 덧써서 다른 이름보다 굵다.', look='tally_board', yaw=300)
    # 장부가 탄 뒤: 사람들이 절벽 불빛으로 모인다. 줄지기는 감개 앞을 떠나지 않는다
    on = 'm05c_burn&!later:q_m05c'
    _person(s, 'npc_elder', 'kneel_fix', at(1.6, -6.8), at(2.6, 2), name='줄지기', tint=OCHRE, after=on, talk='rope_after')
    _person(s, 'npc_elder', 'tired', at(1.6, -6.4), at(2.6, 2), name='줄지기', tint=OCHRE, routine=['look_around'], after='later:q_m05c&!later:q_s28', talk='rope_wait')['walks'] = [dict(on='s28_show', path=[list(at(5, 2)), list(at(18, 20)), list(at(34, 60))], gone=True)]
    _person(s, 'npc_elder', 'tired', at(1.6, -6.4), at(2.6, 2), name='줄지기', tint=OCHRE, routine=['look_around'], after='later:q_s28', talk='rope_wait')
    new_rope(s, at)
    for i, (body, anim, x, y, tx, ty, line) in enumerate((
            ('npc_f3', 'sit_ground', .6, 5.6, 3, 4, ['물 한 모금만 더요.']), ('npc_m2', 'sit_ground', 2.4, 7.2, 3, 4, None), ('npc_f', 'sit_ground', 4.9, 2.0, 3, 4, ['손이 아직도 묶여 있는 것 같아요.']),
            ('npc_m4', 'crouch', 1.6, 1.4, 3, 4, None), ('npc_m', 'tired', -3.4, .4, 3, 4, ['발이 어디까지 까졌는지 모르겠네.']), ('npc_f4', 'look_around', -4.4, -2.0, -11, -6, ['저 뒤에 우리 언니도 있었는데.']),
            ('npc_m3', 'tired', -2.2, 3.6, 3, 4, None), ('npc_f2', 'sit_ground', 7.6, 3.2, 3, 4, None), ('npc_m2', 'look_around', 4.6, -3.4, 1, -9, ['뒤에 오는 사람 등 좀 비춰 줘요.']),
            ('npc_coat_m', 'crouch', -6.2, 5.0, -4, 4, None), ('npc_f', 'sit_ground', -5.0, 3.4, -6, 5, ['걸을 수 있어요. 조금만 앉았다가요.']), ('npc_m4', 'sit_ground', 6.4, 8.4, 3, 4, None))):
        _person(s, body, anim, at(x, y), at(tx, ty), block=False, name='성채에서 온 사람', tint=WORN[i % 6], phase=i * .37, routine=['tired'], after=on, **({'lines': line} if line else {}))


SOUTH = (1236, 1326)


def new_rope(s, at):
    """부탁 「잘린 줄」(q_s28): 줄지기 곁의 목수 테반 · 남쪽 벼랑에 떨어진 사슬톱 · 새 줄 감기(settlements.json vigils new_rope) · 건너편으로 가는 새 줄."""
    d = _person(s, 'npc_m3', 'kneel_fix', at(5.0, -3.6), at(1.6, -6.4), name='테반', tint=[.54, .47, .40], after='later:q_m05c&!later:q_s28', talk='teban')
    d['walks'] = [dict(on='s28_show', path=[list(at(9, 9)), list(at(20, 24)), list(at(35, 62))], gone=True)]
    e = lambda x, y: (SOUTH[0] + x, SOUTH[1] + y)
    s.put('nm_h_sawblade', e(2.6, 4.2), 35, w=1.0, until='s28_saw')
    s.find('s28_saw', 'remains', e(2.6, 4.2), '떨어진 사슬톱', '남쪽 벼랑의 사슬톱', '톱날에 쇳가루가 끼었고 손잡이에는 새끼줄을 촘촘히 감았다. 끝을 묶은 매듭이 줄마루의 줄마다 있는 것과 같다.', look='none', yaw=35)
    s.markers[-1].update(flag='s28_saw', after='s28_ask')
    # 새 줄: 감개는 줄지기가 가져다 놓은 뒤부터 서 있다. 다 감으면 끊긴 줄이 걷히고 발판이 건너편까지 놓인다
    on = 's28_show'
    s.put('cn_winch', e(-3.4, 1.0), 20, 1.2, 1.4, force=True, after=on)
    _person(s, 'npc_elder', 'idle', e(3.4, -2.2), e(-2, 1.6), name='줄지기', tint=OCHRE, routine=['look_around'], after='s28_show&!later:q_s28', talk='rope_hang')
    _person(s, 'npc_m3', 'kneel_fix', e(-5.2, .2), e(-3.4, 1.0), name='테반', tint=[.54, .47, .40], after='s28_show&!later:q_s28', talk='teban')
    _person(s, 'npc_m3', 'idle', e(-5.4, -.4), e(1, 6), name='테반', tint=[.54, .47, .40], routine=['look_around'], after='later:q_s28', talk='teban')['wild'] = 1
    for x, y in ((-6.4, -3.2), (6.2, -2.4)):
        s.put('lv_torch', e(x, y), 0, .4, 1.7, force=True, after=on, blaze=[1.55, .22, .55], glow=[1.9, 1.6, 8.0, 'ember'])
    s.markers.append(dict(id='s28_winch', type='interact', what='beacon', at=list(map(float, e(-3.4, 1.0))), yaw=20, name='새 줄 감개', vigil='new_rope', flag='s28_rope', after='s28_hang', block=0, wide=1.0))
    for p in s.props:
        if p['m'] == 'cn_bridge_cut' and abs(p['at'][0] - SOUTH[0]) < 1:
            p['until'] = 's28_rope'
    for i in range(7):
        s.put('cn_deck', (SOUTH[0], 1338.4 + i * 4), 90, None, 0, after='s28_rope')
    s.markers.append(dict(id='new_rope', type='exit', to='chain_03', at=list(map(float, e(.4, 8.6))), r=1.7, name='새 줄: 끊어진 고대 도관 쪽으로', look='slope', keep=True, arrive=[1596.0, 1620.0],
                          need='q_s28', say='줄이 끊겨 있어 건널 수 없다', hint='줄마루의 줄지기를 도우면 새 줄이 걸린다'))


def pipe_side(m):
    """끊어진 고대 도관(chain_03): 줄마루에서 건너온 새 줄이 닿는 자리."""
    s = scenes.Late(m)
    s.put('cn_anchor', (1590.0, 1616.0), 200, 1.7, 3.4, force=True, w=3.6)
    s.markers.append(dict(id='new_rope_back', type='exit', to='chain_01', at=[1592.6, 1618.4], r=1.7, name='새 줄: 줄마루 남쪽 벼랑으로', look='slope', keep=True, arrive=[SOUTH[0] + 1.0, SOUTH[1] + 3.0],
                          need='q_s28', say='건너편에서 줄이 끊겨 있다', hint='줄마루의 줄지기를 도우면 새 줄이 걸린다'))


CELL = (2517.6, 2081.6)


def beat(s):
    """부탁 「쿵, 쿵, 쉬고, 쿵」(q_s29): 감방에서 쇠를 두드리는 소라 · 깨지 않는 사람 · 숨 재는 방의 잠재우는 룬."""
    c, b = (lambda x, y: (CELL[0] + x, CELL[1] + y)), (lambda x, y: (BREATH[0] + x, BREATH[1] + y))
    on = 'later:q_m05c&!later:q_s29'
    s.put('nm_w_bedding', c(1.6, 1.0), 0, w=2.1, after=on)
    d = _person(s, 'npc_m4', 'lie_breath', c(1.6, 1.22), c(1.6, 10), block=False, name='감방의 사람', tint=WORN[3], after='later:q_m05c&!s29_rune', talk='sleeper')
    d.update(set=1, emit='emit/cell_beat')   # 이 사람 곁에서 쇠를 두드리는 소리
    d = _person(s, 'npc_m4', 'sit_ground', c(1.6, 1.3), c(0, 3), block=False, name='감방의 사람', tint=WORN[3], after='s29_rune&!later:q_s29', talk='sleeper')
    d['walks'] = [dict(on='q_s29', path=[list(c(6, 4)), list(c(20, -6))], gone=True)]
    d = _person(s, 'npc_f3', 'kneel_fix', c(-.2, -.4), c(1.4, .8), name='쇠 두드리는 여자', tint=[.60, .44, .42], after='later:q_m05c&!later:q_s29', talk='sora')
    d['walks'] = [dict(on='s29_wake', path=[list(c(4, 3)), list(c(18, -4)), list(c(40, -24))], gone=True)]
    s.put('lv_torch', c(-3.2, 2.4), 0, .4, 1.7, force=True, after=on, blaze=[1.55, .22, .55], glow=[1.9, 1.6, 8.0, 'ember'])
    # 숨 재는 방: 깔개 한가운데 천장에서 내려 둔 룬. 떼어 가려는 약탈단이 둘러쌌다
    s.put('rune_stone', b(.4, .2), 30, .7, 1.4, force=True, w=1.5, after='later:q_m05c&!s29_rune', glow=[1.3, 2.4, 9.0, 'rune'])
    s.markers.append(dict(id='s29_band', type='reward', reward='levy', at=list(map(float, b(3.0, 2.0))), name='', faction='raiders', need='s29_cell&!s29_band', flag='s29_band',
                          mobs=[['raider', '']] * 5 + [['xbow', '']] * 2 + [['slaver', '']] * 2))
    s.markers.append(dict(id='s29_rune', type='interact', what='rubble', look='none', at=list(map(float, b(.4, .2))), yaw=0, name='잠재우는 룬', flag='s29_rune', text='룬이 깨졌다 · 방 안의 웅웅거리던 소리가 멎는다', after='s29_band', block=.7))


GATE, HALL, BREATH, LAMP = (2470, 1983), (2746, 1996), (2706, 1880), (2446, 1964)
BEDS = [(x, y, 90 if y < 0 else 270) for y in (-3.4, 3.6) for x in (-5.2, -2.6, 0, 2.6, 5.2, 7.8)]
SLEEP = {0: 'npc_m2', 1: 'npc_f3', 3: 'npc_m4', 5: 'npc_f', 6: 'npc_m', 8: 'npc_f4', 9: 'npc_m2'}   # 자리 번호 → 몸. 나머지 다섯은 빈자리


def fort(m):
    """사슬 성채(chain_05)."""
    s = scenes.Late(m)
    # ---- 문간: 서기가 앉아 끌려온 사람의 값을 매긴다
    g = lambda x, y: (GATE[0] + x, GATE[1] + y)
    s.put('cg_desk', g(11.6, -3.0), 0, 1.2, 1.2, force=True, w=2.0)
    s.put('lv_torch', g(8.6, -4.6), 0, .4, 1.7)
    on = 'm05c_rope&!m05c_clerk'
    clerk = _person(s, 'npc_m3', 'talk', g(11.6, -4.4), g(11.6, 0), name='성채의 서기', tint=[.42, .36, .34], after='m05c_rope&!m05c_gate', talk='clerk')
    clerk['walks'] = [dict(on='m05c_clerk', path=[list(g(20, -3)), list(g(44, 2)), list(g(70, 6))], gone=True)]
    out = [list(g(4, 1.6)), list(g(-10, 1.0)), list(g(-34, 4.0))]
    for i, (body, anim, x, y, name) in enumerate((('npc_m', 'idle', 11.4, -.4, '베 짜는 남자'), ('npc_f2', 'tired', 13.4, .5, '줄에 선 사람'), ('npc_m4', 'tired', 15.3, 1.2, '줄에 선 사람'),
                                                  ('npc_f', 'look_around', 17.2, 1.7, '줄에 선 사람'), ('npc_m2', 'tired', 19.1, 2.0, '줄에 선 사람'))):
        d = _person(s, body, anim, g(x, y), g(11.6 if i == 0 else x - 2, -3 if i == 0 else y - .6), block=False, name=name, tint=WORN[i], phase=i * .6, after='m05c_rope&!later:q_m05c', **({'talk': 'gate_man'} if i == 0 else {}))
        d['walks'] = [dict(on='m05c_let', path=[[out[0][0], out[0][1] + i * .3], out[1], out[2]], gone=True)]
    guard = (g(5.6, 3.2), g(7.6, 3.2), g(21.6, -1.2))
    for i, q in enumerate(guard):
        _person(s, 'raider_mh', 'fold_arms', q, g(12, 0), name='사슬 약탈단', tint=[.62, .5, .42], phase=i * .9, after=on)
    s.markers.append(dict(id='m05c_gate', type='reward', reward='levy', at=[float(g(9, 4)[0]), float(g(9, 4)[1])], name='', faction='raiders', need='m05c_clerk&!m05c_gate', flag='m05c_gate', rush=1,
                          mobs=[['raider', '']] * 4 + [['xbow', '']] * 2 + [['slaver', '']]))
    # ---- 숨을 재는 방: 깔개 열둘, 누운 사람 일곱
    b = lambda x, y: (BREATH[0] + x, BREATH[1] + y)
    for i, (x, y, yaw) in enumerate(BEDS):
        s.put('nm_w_bedding', b(x, y), 0 if y < 0 else 180, w=2.1)
        if i in SLEEP:
            d = _person(s, SLEEP[i], 'lie_breath', b(x, y + (.22 if y < 0 else -.22)), b(x, y + (9 if y < 0 else -9)), block=False, name='감방의 사람', tint=WORN[i % 6], after='q_m05b&!m05c_burn')
            d['set'] = 1
    s.find('m05c_chalk', 'remains', b(-8.2, .4), '숨을 적은 판', '숨을 재는 방의 판', '자리마다 이름 대신 숨이 적혀 있다. 「서른.」 「서른넷.」 「마흔.」 「예순. 보낼 것.」 예순이라고 적힌 자리는 다 비었다.', look='tally_board', yaw=90)
    for x, y in ((-9.4, -2.6), (10.4, .2)):
        s.put('lv_torch', b(x, y), 0, .4, 1.7)
    for i, (body, x, y, line) in enumerate((('npc_m2', -5.2, -2.2, ['얼마나 잔 거예요, 제가?']), ('npc_f3', -2.6, -2.2, ['일어나니까 숨이 가빠요.']), ('npc_m4', 2.6, -2.2, None), ('npc_f', 7.8, -2.2, ['옆자리 사람은 어디 갔어요?']), ('npc_m', -5.2, 2.4, None), ('npc_f4', 0, 2.4, ['저 판에 적힌 게 저예요?']))):
        _person(s, body, 'sit_ground', b(x, y), b(x * .5, 0), block=False, name='깨어난 사람', tint=WORN[i % 6], routine=['tired'], after='m05c_burn&!later:q_m05c', **({'lines': line} if line else {}))
    # ---- 장부의 방: 말을 마칠 때까지는 사람으로 서 있고, 같은 자리에서 싸움이 된다
    h = lambda x, y: (HALL[0] + x, HALL[1] + y)
    n = _person(s, 'slaver_mh', 'gd_idle', h(0, -13), h(-20, 2), name='사슬 왕 가르드', size=1.56, tint=[1.0, .86, .7], after='m05c_rope&!m05c_meet&!m05c_gard', talk='gard')
    n.update(cap='goldjaw', held='brandpole', relic='chaindrum', set=1)
    s.markers.append(dict(id='m05c_gard', type='reward', reward='named', at=[float(h(0, -13)[0]), float(h(0, -13)[1])], name='사슬 왕 가르드', faction='raiders', need='m05c_meet&!m05c_gard', flag='m05c_gard',
                          mobs=[['slaver', 'named', 'gard']] + [['raider', '']] * 3))
    for i, (x, y, body) in enumerate(((-9.5, -5.0, 'npc_f'), (9.5, -5.0, 'npc_m4'), (7.5, 8.5, 'npc_f3'), (-7.5, 8.5, 'npc_m2')), 1):
        s.markers.append(dict(id=f'gard_post_{i}', type='interact', what='post', at=list(map(float, h(x, y))), yaw=30 * i, name='사슬 말뚝', flag=f'm05c_p{i}', text='사슬이 끊겼다 · 묶여 있던 사람이 달아난다', after='m05c_rope'))
        k = 1.35 / (x * x + y * y) ** .5
        d = _person(s, body, 'sit_ground', h(x + x * k, y + y * k), h(0, 0), block=False, name='말뚝에 묶인 사람', tint=WORN[i], routine=['tired'], phase=i * .8, after='m05c_rope&!later:q_m05c')
        d['walks'] = [dict(on=f'm05c_p{i}', path=[list(h(-16, 2)), list(h(-40, -8)), list(h(-60, -10))], gone=True)]
    # 방의 살림: 끌려온 사람에게서 뺏은 짐이 장부 둘레에 쌓였다. 싸움은 바깥 횃불 여섯이 비춘다
    for x, y in ((-7.0, -20.6), (7.0, -20.6), (-17.5, -4.0), (17.5, -4.0), (-14.5, 13.0), (14.5, 13.0)):
        s.put('lv_torch', h(x, y), 0, .4, 1.7)
    for mdl, x, y, yaw, r in (('hm_packs', -4.6, -24.6, 20, 1.2), ('ob_spoil', 5.0, -24.4, -30, 1.4), ('weapon_rack', 11.6, -20.6, -30, .7), ('hide_rack', -11.6, -21.0, 40, .7), ('banner_pole', -2.6, -26.6, 0, .4), ('banner_pole', 2.6, -26.6, 0, .4),
                               ('traveler_pack', -2.4, -21.4, 40, None), ('traveler_pack', -5.8, -22.2, 110, None), ('traveler_pack', 3.0, -21.8, 200, None), ('traveler_pack', 7.8, -23.0, 300, None), ('traveler_pack', -8.6, -23.4, 10, None), ('st_handcart', 15.8, -18.0, 50, 1.2), ('st_handcart', -16.4, -17.4, -40, 1.2)):
        s.put(mdl, h(x, y), yaw, r, 1.4, force=True)
    # 장부: 읽고, 뒷장을 뜯고, 태운다
    q = (HALL[0], HALL[1] - 23.0)
    s.put('hm_ledger', q, 0, 1.3, 1.0, force=True)
    s.markers.append(dict(id='m05c_ledger', type='interact', what='remains', look='none', at=list(map(float, q)), yaw=0, name='사슬 장부', title='가르드의 장부', flag='m05c_read', after='m05c_gard',
                          text='「줄마루의 자일. 줄지기 아들. 숨 예순하나. 내려보냄.」 어제 쓴 줄이다. 뒷장에 「룬 사 간 곳. 성채령 여섯째 성채. 바람길 남쪽 역참 셋.」이라고 있다. 뒷장만 뜯었다.'))
    s.markers.append(dict(id='m05c_fire', type='interact', what='beacon', at=list(map(float, q)), yaw=0, name='사슬 장부', lit='장부에 불을 붙였다', flag='m05c_burn', after='m05c_read', block=0))
    s.props.append(dict(m='rubble_a', at=[q[0], q[1] + .02], yaw=20.0, w=.5, after='m05c_burn', blaze=[1.0, .6, 1.7], glow=[2.0, 2.2, 11.0, 'ember']))
    # ---- 뒷날: 문밖 등불 곁에 풀려난 사람들의 천막이 선다
    l = lambda x, y: (LAMP[0] + x, LAMP[1] + y)
    on = 'later:q_m05c'
    for x, y, yaw in ((-9.6, -5.6, 60), (-7.4, 8.2, 120), (1.0, -12.0, 10)):
        s.put('camp_tent', l(x, y), yaw, 2.0, 2.3, force=True, after=on)
    s.props.append(dict(m='fire_pit', at=list(l(-4.4, 1.6)), yaw=0.0, w=1.6, r=.8, h=.5, after=on, blaze=[.12, .5, 1.2], glow=[1.4, 2.2, 10.0, 'ember']))
    for i, (body, anim, x, y, line) in enumerate((('npc_m', 'sit_ground', -2.4, 1.0, None), ('npc_f3', 'sit_ground', -4.8, 3.8, ['여기가 어디냐고 물으면 뭐라고 해야 하죠? 아직 이름이 없어요.']), ('npc_m4', 'l_forge', -10.6, -1.0, ['말뚝을 뽑아서 천막 기둥으로 쓰는 중이에요.']),
                                                  ('npc_f', 'crouch', -6.6, -1.2, None), ('npc_m2', 'talk', -1.0, -5.2, ['돌아갈 집이 없는 사람이 절반이에요.']), ('npc_f2', 'fold_arms', .6, -6.2, None), ('npc_f4', 'kneel_fix', -4.8, 7.0, ['베틀을 만들고 있대요, 저 사람이.']))):
        _person(s, body, anim, l(x, y), l(-4.4, 1.6), name='베 짜는 남자' if i == 0 else '성채에서 나온 사람', tint=WORN[i % 6], phase=i * .5, after=on, **({'lines': line} if line else {}), **({'talk': 'weaver'} if i == 0 else {}))
    beat(s)


ADD = {'chain_01': line_village, 'chain_03': pipe_side, 'chain_05': fort}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
