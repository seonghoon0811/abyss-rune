"""빛 결정 숲의 이야기(2막 메인 「빛이 따라오는 숲」 q_m05a): 다 지은 숲과 샘굴에 사람·싸움 자리·물건을 더한다.

땅은 forest_maps·spring_maps가 짓는다. 여기서는 scenes.Late로 장 끝에 더하기만 하므로 이미 놓인 물건의 자리는 바뀌지 않는다.
  wood_01 도브의 움막 · 줄지어 선 굴레 쓴 짐승 · 약초꾼 미렌      wood_02 푸른숨 마을 사람들
  wood_05 피리 부는 이벤과 재운 요린                                spring_01 어미의 샘"""
import build_maps as B
import scenes

SAGE, HERB, MOSS = [.60, .66, .52], [.62, .58, .44], [.52, .62, .60]


def _person(s, body, anim, at, to, **kw):
    s.props.append(B.npc(body, anim, at, to, **kw))


def _beast(s, at, face, after, phase, need=None):
    """재워 둔 짐승: 싸움이 되기 전까지 머리를 숙이고 서 있다."""
    d = B.npc('beast_bridle', 'z_idle', at, (at[0] + face[0], at[1] + face[1]), size=.52, phase=phase, after=after)
    d['set'] = 1
    s.props.append(d)


def mouth(m):
    """숲 어귀(wood_01)."""
    s = scenes.Late(m)
    # 도브: 들판을 떠나 움막에 와 있다. 이벤이 쓰러지면 막사로 간다
    _person(s, 'npc_m4', 'kneel_fix', (25.4, -814.4), (34, -806), name='도브', tint=SAGE, after='q_m04b&!m05a_iben', talk='dove')
    _person(s, 'npc_m4', 'kneel_fix', (24.4, -816.6), (24.0, -818.6), name='도브', tint=SAGE, after='later:q_m05a', talk='dove_home')
    s.put('lantern', (28.6, -816.2), 0, w=.32, glow=[.5, .8, 4.5])
    s.put('wd_bridle', (21.6, -812.6), 30, 1.2, 1.8, force=True)
    # 굴레 쓴 짐승이 한 줄로 길을 건넌다: 가까이 가면 깨어난다
    c = (-89, -962)
    s.markers.append(dict(id='m05a_row', type='reward', reward='levy', at=list(map(float, c)), name='', faction='bridled', need='m05a_dove&!m05a_row', flag='m05a_row',
                          stand=dict(cols=1, gap=1.9, face=100), mobs=[['bridled', '']] * 7))
    # 약초꾼 자매의 언니: 나무에 허리를 묶고 앉아 있다. 동생이 돌아오면 둘이 함께 있다
    h = (-128, -1010)
    s.put('wd_tree_b', (h[0] - .6, h[1] - 4.6), 40, .7, 9.0, force=True)
    s.put('st_pail', (h[0] - 1.9, h[1] - 1.4), 70)
    s.put('lantern', (h[0] + 1.5, h[1] - 2.2), 0, w=.32, glow=[.5, .8, 4.5])
    _person(s, 'npc_coat_f', 'sit_ground', (h[0] - .5, h[1] - 3.4), (h[0] + 1, h[1] + 4), name='미렌', tint=HERB, routine=['tired'], after='m05a_dove&!later:m05a_iben', talk='miren')
    _person(s, 'npc_coat_f', 'crouch', (h[0] - .4, h[1] - 1.8), (h[0] + 1.6, h[1] - .6), name='미렌', tint=HERB, after='later:m05a_iben', talk='miren_after')
    _person(s, 'npc_f3', 'sit_ground', (h[0] + 1.8, h[1] - .5), (h[0] - .4, h[1] - 1.8), name='요린', tint=MOSS, routine=['tired'], after='later:m05a_iben', talk='yorin_after')
    covers(m)


COVERS = ((-30, -905), (-196, -1098), (-262, -1206))   # 길가의 큰 결정 셋(forest_maps가 놓는다)


def covers(m):
    """부탁 「안 밝은 날」(q_s27): 결정 셋에 덮개를 씌우면 그 자리가 어두워지고, 빛을 뜯어먹던 짐승이 덤빈다. 셋째에서 큰 사슴이 걸어 나온다."""
    for i, c in enumerate(COVERS, 1):
        flag = f's27_c{i}'
        for p in m['props']:
            if p['m'] == 'wd_crystal' and tuple(p['at']) == c:
                p['until'] = flag
                m['props'].append(dict(m='wd_crystal_cloth', at=list(c), yaw=p['yaw'], w=p['w'], after=flag))
                break
        else:
            raise SystemExit(f'덮을 결정이 없다 {c}')
        for k in m['markers']:
            if k['id'] == f'cover_crystal_{i}':
                k.update(type='interact', what='cover', at=list(map(float, c)), name='큰 빛 결정', flag=flag, after='s27_ask' if i < 3 else 's27_c1&s27_c2')
        m['markers'].append(dict(id=f's27_shade_{i}', type='shade', at=list(map(float, c)), r=34.0, after=flag))
    for id_, at, need, mobs in (('s27_pack_1', (-52, -918), 's27_c1', ['rift_beast'] + ['beast'] * 4), ('s27_pack_2', (-216, -1112), 's27_c2', ['rift_beast'] * 2 + ['beast'] * 5)):
        m['markers'].append(dict(id=id_, type='reward', reward='levy', at=[float(at[0]), float(at[1])], name='', faction='glade', need=f'{need}&!q_s27', rush=1, mobs=[[b, ''] for b in mobs]))
    m['markers'].append(dict(id='s27_stag', type='reward', reward='named', at=[-270.0, -1220.0], name='뿔에 불이 든 사슴', faction='glade', need='s27_c3&!s27_stag', flag='s27_stag', face=30, mobs=[['beast', 'named', 'beast_stag']]))


def village(m):
    """푸른숨 마을(wood_02): 등 없이 이끼 빛으로 사는 사람들."""
    s = scenes.Late(m)
    c = (598, -985)
    at = lambda x, y: (c[0] + x, c[1] + y)
    _person(s, 'npc_f', 'talk', at(6.0, 5.6), at(3.2, 2.6), name='푸른숨 마을 여자', tint=MOSS, talk='glow_mother')
    _person(s, 'npc_child_f', 'sit_ground', at(3.4, 4.6), at(0, -2), name='이끼를 만지는 아이', tint=[.6, .66, .6], lines=['이거 만지면 손이 안 시려.', '언니는 이름이 뭐야? 나는… 나중에 알려 줄게.'])
    _person(s, 'npc_m2', 'l_forge', at(-6.4, .6), at(-8.5, -1.5), name='이끼 너는 남자', tint=[.5, .58, .52], lines=['물만 뿌려 주면 알아서 자라요. 손 갈 게 없어요.', '등 켜지 마세요. 이끼가 죽어요.'])
    _person(s, 'npc_elder', 'sit_ground', at(-3.6, 5.2), at(0, -2), name='푸른숨 노인', tint=[.58, .6, .56], routine=['tired'], lines=['우리 집이 저쪽이었나, 이쪽이었나.', '편해. 편한데, 뭘 하려고 나왔더라.'])
    _person(s, 'npc_f4', 'crouch', at(10.6, 7.6), at(10, 9), name='이끼를 따는 사람', tint=[.54, .6, .5], lines=['밤에도 일을 할 수 있어서 좋아요. 쉬는 날도 없어졌지만요.'])


def iben(m):
    """이벤의 막사(wood_05): 말을 마칠 때까지는 사람으로 서 있고, 같은 자리에서 싸움이 된다."""
    s = scenes.Late(m)
    c = (-392, -2335)
    at = lambda x, y: (c[0] + x, c[1] + y)
    wait = 'm05a_dove&!m05a_meet&!m05a_iben'
    look = (c[0] + 20, c[1] + 22)   # 들어오는 길 쪽
    n = B.npc('raider_mh', 'ie_idle', at(0, -4), look, name='이벤', size=1.48, tint=[.70, .80, .62], after=wait, talk='iben')
    n.update(cap='wolfhood', held='bonepipe', relic='halters', set=1)
    s.props.append(n)
    for i, (x, y) in enumerate(((-4.6, -1.6), (-6.4, -4.4), (4.4, -6.6), (2.0, -9.0), (-2.6, -9.2))):
        _beast(s, at(x, y), (20 - x, 22 - y), wait, i * .7)
    s.markers.append(dict(id='m05a_iben', type='reward', reward='named', at=[c[0] + 0., c[1] - 4.], name='피리 부는 이벤', faction='bridled', need='m05a_meet&!m05a_iben', flag='m05a_iben',
                          stand=dict(cols=5, gap=2.2, face=48), mobs=[['raider', 'named', 'even']] + [['bridled', '']] * 5))
    # 재워 끌고 온 사람들: 우리 곁에 줄지어 앉아 있다. 이벤이 쓰러지면 깨어난다
    on, woke = 'm05a_dove&!m05a_iben', 'm05a_iben&!later:m05a_iben'
    pen = at(-23.6, 2.2)
    _person(s, 'npc_f3', 'sit_ground', pen, at(0, 0), name='요린', tint=MOSS, after=on)
    _person(s, 'npc_f3', 'sit_ground', pen, at(-10, 6), name='요린', tint=MOSS, routine=['tired'], after=woke, talk='yorin')
    for body, x, y, tint, line in (('npc_m2', -27.4, 5.4, [.5, .5, .46], ['내가 왜 여기 앉아 있지? 장작을 패고 있었는데.']), ('npc_m', -25.0, 6.8, [.56, .5, .42], ['발이, 발이 왜 이래요. 얼마나 걸은 거예요?'])):
        _person(s, body, 'sit_ground', at(x, y), at(0, 2), name='끌려온 사람', tint=tint, after=on)
        _person(s, body, 'sit_ground', at(x, y), at(-10, 8), name='끌려온 사람', tint=tint, routine=['tired'], after=woke, lines=line)
    s.put('st_pail', at(-22.4, .4), 20)
    # 싸움 자리 바닥: 짐승을 매어 두고 재우던 흔적. 막지 않는 것만 놓는다
    for q, x, y, yaw, w in (('hay_rot', -9.5, -13.0, 20, 2.0), ('hay_rot', 7.6, -14.4, 75, 1.8), ('hay_rot', -15.2, 3.4, 130, 1.7), ('hay_rot', 12.8, 3.2, 40, 1.6), ('hay_rot', -3.0, 12.8, 100, 1.9),
                            ('wd_mossbed', -12.4, -5.8, 0, 1.4), ('wd_mossbed', 15.6, -6.6, 60, 1.5), ('wd_mossbed', 5.6, 11.6, 140, 1.3), ('ht_den', -17.6, 11.8, 30, None), ('ht_den', 17.8, 10.4, 80, None),
                            ('wd_paving', 9.4, 17.4, 40, None), ('wd_paving', -8.2, 19.0, 110, None)):
        s.put(q, at(x, y), yaw, **({'w': w} if w else {}))
    for x, y in ((11.4, 3.0), (4.4, 11.0), (-8.4, 8.0), (-11.6, -5.0), (-5.6, -14.6), (8.6, -12.2)):   # 짐승 고삐를 매던 횃대: 말하는 자리와 싸움 자리를 함께 비춘다
        s.put('lv_torch', at(x, y), 0, .4, 1.7)
    s.put('wd_bridle', at(-13.6, -10.4), 60, 1.2, 1.8, force=True)
    s.put('wd_bridle', at(12.6, -8.4), 330, 1.2, 1.8, force=True)
    s.put('log_bench', at(-3.4, -9.6), 100)
    # 싸움 자리에 불쑥 나타나지 않게 끌려온 사람들 곁에 선다
    _person(s, 'npc_m4', 'crouch', at(-20.6, 5.2), at(-24.0, 3.4), name='도브', tint=SAGE, after='m05a_iben&!later:q_m05a', talk='dove_iben')


def spring(m):
    """샘굴(spring_01): 어미의 샘."""
    for k in m['markers']:
        if k['id'] == 'spring_carving':
            k['flag'] = 'rub_root'
    m['markers'].append(dict(id='boss', type='reward', reward='boss', at=[4.0, -292.0], name='뿌리의 어미 짐승', flag='m05a_mother'))


ADD = {'wood_01': mouth, 'wood_02': village, 'wood_05': iben, 'spring_01': spring}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
