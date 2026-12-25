"""속삭이는 균열과 결정 틈(6막 메인 q_m14b~q_m16c, 부탁 q_s06c q_s17 q_s18 q_s25): 다 지은 땅에 사람·싸움 자리·물건을 더한다.

  rift_01 성한 밧줄, 꺼진 불 둘, 조사대 여덟의 야영(이서와 단이 내려와 있다), 불자리 셋과 벽의 글씨, 꺼진 등을 든 엘다
  rift_01_f2 선 채로 굳은 사람들, 대답한 망자들, 균열의 어미, 숨 쉬는 벽
  rift_02 등을 든 사람, 결정 길 둘, 품속의 편지 · rift_02_f2 결정 포식자, 비석 뒷면, 소리 담은 결정 셋, 조사대장, 줄에 묶인 자일
  chain_01 줄을 매고 있는 줄지기 · ash_01 이서와 단의 빈자리, 길을 나서는 아린, 편지의 누이, 빈 못에 걸린 등 · ash_02 빈 마을로 돌아온 아린
땅은 build_maps·own_room이 짓는다. scenes.Late로 장 끝에 더하기만 한다."""
import math

import scenes
from chain_story import WORN, _person
from cog_story import _brazier, _wild
from glim_story import BODY, _boss, _named
from hama_favors import _pack

SHARDS = [['rift_brute', 'elite'], ['rift_beast', 'elite'], ['rift_beast', ''], ['rift_beast', ''], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', '']]
ANSWERED = [['brute', 'elite'], ['husk_priest', 'elite'], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['husk', ''], ['lunger', ''], ['lunger', '']]
CAMP = (247.6, -12.4)       # 조사대가 불을 피우던 자리
PALE = [.66, .70, .76]


def _copy(s, talk):
    """이 땅에 서 있는 그 사람의 몸과 옷."""
    for p in s.props:
        if p['m'] == 'npc' and p.get('talk') == talk:
            return {k: v for k, v in p.items() if k in ('body', 'tint', 'coat', 'look', 'size', 'wear', 'dressed', 'h', 'hold')}
    raise SystemExit('없는 사람 ' + talk)


def camp(m):
    """rift_01 속삭이는 균열."""
    s = scenes.Late(m)
    # 여덟 가닥의 밧줄: 매듭을 두 번 감은 것 하나만 성하다
    s.put('fd_ropeford', (52.4, 25.6), 45, force=True)
    s.find('m14b_rope', 'remains', (50.6, 24.0), '여덟 가닥의 밧줄', text='일곱은 손에 쥐자 가루가 묻어난다. 매듭을 두 번 감은 하나만 새것이다. 누가 해마다 갈아 매었다', look='none', verb='밧줄 고르기', flag='m14b_rope', after='m14b_ask', block=0, wide=1.2)
    for n, (at, name) in enumerate((((71.0, 14.0), '벽 밑의 꺼진 화로'), ((97.0, -27.6), '갈림길의 꺼진 화로')), 1):
        _brazier(s, at, 'm14b_c%d' % n)
        s.markers.append(dict(id='m14b_c%d' % n, type='interact', what='beacon', at=[at[0] - 1.0, at[1] + 1.2], yaw=45, name=name, flag='m14b_c%d' % n, after='m14b_rope', block=0, wide=.9))
    _pack(s, 'm14b_g1', (150.0, -76.0), '불빛을 보고 온 균열 짐승', 'rift', 'm14b_c2', [list(x) for x in SHARDS], rush=1)
    # 조사대의 야영: 벽의 손자국, 깔개 일곱, 엎어 놓은 그릇 여덟
    s.put('or_eighthands', (239.2, -7.6), 45, force=True)
    s.find('m14b_names', 'remains', (240.6, -9.4), '벽에 찍힌 손자국', text='재로 찍은 손자국이 여덟이다. 옆에 이름과 온 나라가 적혀 있다. 여덟째 손은 어른 손의 반만 하고, 이름 대신 막내라고만 적혔다', look='none', verb='손자국 살피기', flag='m14b_names', after='m14b_c1&m14b_c2', block=0, wide=1.2)
    for i in range(7):
        a = math.radians(-20 + i * 37)
        s.put('nm_w_bedding', (CAMP[0] + 3.7 * math.cos(a), CAMP[1] + 3.7 * math.sin(a)), round(math.degrees(a)) + 90, force=True)
    s.put('or_eightbowls', (CAMP[0] - .6, CAMP[1] - 5.2), 45, force=True)
    s.put('fire_pit', CAMP, 0, .9, .6, force=True)
    s.put('ash_brazier', CAMP, 0, force=True, after='m14b_fire', blaze=[.6, 1.0, 1.5], glow=[2.4, 7.0, 26.0, 'ember'])
    s.markers.append(dict(id='m14b_fire', type='interact', what='beacon', at=[CAMP[0] + 1.3, CAMP[1] + 1.0], yaw=45, name='조사대의 모닥불', flag='m14b_fire', after='m14b_names', block=0, wide=1.0, vigil='rift_camp'))
    # 내려와 있는 이서와 단
    on = 'm16a_ask&!later:q_m16b'
    d = _person(s, 'npc_coat_f', 'l_sg_idle', (CAMP[0] - 2.0, CAMP[1] + 1.0), CAMP, block=False, name='해독가', after=on, talk='reader_rift', look=[1.0, .97, .95, .72, .72, .74], size=.95, tint=[.7, .62, .5], coat=[.66, .68, .72]); _wild(d)
    d = _person(s, 'npc_m2', 'l_sg_rest', (CAMP[0] + 1.0, CAMP[1] - 2.2), CAMP, block=False, name='풀려난 광부', after=on, talk='dan_rift', look=[.8, .72, .66, .35, .33, .32], size=1.04, tint=[.48, .46, .44]); _wild(d)
    for m_, x, y, yaw in (('traveler_pack', -3.6, 2.4, 30), ('gl_shoes', -2.9, .2, 80), ('sacks', 2.6, -3.6, 10), ('firewood', 3.0, 2.8, 60), ('lantern', -1.2, 2.2, 0)):
        s.put(m_, (CAMP[0] + x, CAMP[1] + y), yaw, force=True, after=on, **({'glow': [1.0, 3.0, 9.0, 'ember']} if m_ == 'lantern' else {}))
    # 먼저 내려간 사람의 불자리 셋(q_s18)
    for n, (at, name) in enumerate((((168.6, -100.0), '첫째 불자리'), ((249.0, -101.0), '둘째 불자리'), ((301.0, -134.4), '셋째 불자리')), 1):
        _brazier(s, at, 's18_f%d' % n)
        s.put('firewood', (at[0] - 1.8, at[1] - 1.0), 40 * n, force=True)
        s.markers.append(dict(id='s18_f%d' % n, type='interact', what='beacon', at=[at[0] + 1.2, at[1] + 1.0], yaw=45, name=name, flag='s18_f%d' % n, after='s18_ask', block=0, wide=.9))
    _pack(s, 's18_g', (262.0, -108.0), '되살아난 불에 온 균열 짐승', 'rift', 's18_f2', [list(x) for x in SHARDS[1:]], rush=1)
    s.put('rf_twist_wall', (301.7, -141.2), 50, force=True)
    s.find('s18_wall', 'remains', (301.4, -139.6), '셋째 불자리의 벽', text='「바단. 여기서 돌아가라. 나는 못 돌아간다.」 그 밑에 다른 손으로 새겼다. 「하론. 두 번 찾으러 옴. 못 찾음. 땔감 채워 둠.」', look='none', verb='벽 읽기', flag='s18_wall', after='s18_f1&s18_f2&s18_f3', block=0, wide=1.2)
    # 꺼진 등을 든 엘다(q_s06c)
    at = (160.4, 88.6)
    _named(s, 's06c_elda', at, '굶주린 순례자 엘다', 'sunken', 's06c_ask', _boss('elda', []) + [['husk', ''], ['husk', ''], ['husk', ''], ['lunger', '']])
    d = _person(s, 'npc_f3', 'l_sg_gloom', (at[0] - 1.4, at[1] - 1.0), (at[0] - 8, at[1] - 8), block=False, name='엘다', tint=[.44, .42, .40], after='s06c_elda&!later:q_s06c', talk='elda_calm'); _wild(d)
    s.put('lantern', (at[0] - .6, at[1] - 2.0), 30, force=True, after='s06c_elda&!s06c_lit')
    s.put('lantern', (at[0] - .6, at[1] - 2.0), 30, force=True, after='s06c_lit&!q_s06c', glow=[1.8, 5.0, 18.0, 'ember'])


def mother(m):
    """rift_01_f2: 굳은 사람들 → 대답한 망자들 → 균열의 어미 → 숨 쉬는 벽."""
    s = scenes.Late(m)
    for mk in s.markers:
        if mk['id'] == 'boss':
            mk['flag'] = 'm15_mother'
    c = (152.0, 30.6)
    for i, (x, y, a) in enumerate(((-3.0, 1.0, 'idle'), (-.4, 2.4, 'tired'), (2.6, 1.6, 'idle'), (-4.6, 4.0, 'idle'), (1.2, 4.8, 'tired'))):
        s.put(('ash_kneel', 'ash_huddle')[i % 2] if i > 2 else 'ash_kneel', (c[0] + x, c[1] + y), 200 + i * 9, force=True)
    s.find('m15_still', 'remains', (c[0] + .6, c[1] + .4), '벽 쪽을 보고 굳은 사람들', text='모두 벽에 귀를 댔고 입이 벌어져 있다. 굶지도 다치지도 않았다. 대답하던 모습 그대로 숨만 멈췄다', look='none', verb='살펴보기', flag='m15_still', after='m15_ask', block=0, wide=1.3)
    _pack(s, 'm15_false', (206.0, 58.0), '벽에 대답한 망자', 'sunken', 'm15_still', [list(x) for x in ANSWERED] + [['brute', 'elite'], ['lunger', '']])
    s.find('m15_ear', 'remains', (110.6, 160.4), '숨 쉬는 벽', text='벽이 천천히 부풀고 가라앉는다. 가장 밑에 큰 숨이 하나 있고 사람 숨이 거기 맞춰 쉰다. 셋을 세면 하나씩 늘어난다', look='none', verb='귀 대기', flag='m15_ear', after='m15_mother&m15_ask', block=0, wide=1.6)


def crystal(m):
    """rift_02: 등을 든 사람 → 결정 길 둘. 결정에 먹힌 광부의 편지(q_s17)는 있던 자리의 것이다."""
    s = scenes.Late(m)
    s.find('m16a_lamp', 'remains', (277.6, -88.0), '등을 든 채 결정이 된 사람', text='결정이 온몸을 덮었는데 등을 든 손 쪽만 자라지 않았다. 빛이 닿은 자리는 결정이 물러서며 길을 낸다', look='none', verb='살펴보기', flag='m16a_lamp', after='m16a_ask', block=0, wide=1.2)
    _pack(s, 'm16a_g1', (262.0, -112.0), '결정 길을 막은 짐승', 'rift', 'm16a_lamp', [list(x) for x in SHARDS])
    for n, (at, name) in enumerate((((236.0, -128.0), '첫째 결정 벽'), ((143.0, -124.0), '둘째 결정 벽')), 1):
        for i, (x, y, k) in enumerate(((-3.0, -2.4, 'rc_columns'), (0, -3.2, 'rc_crust'), (2.8, -2.0, 'rc_blades'))):
            s.put(k, (at[0] + x, at[1] + y), 40 * i, force=True, until='m16a_b%d' % n)
        s.put('rune_lamp', (at[0] + .4, at[1] - .4), 45, .4, 1.6, force=True, after='m16a_b%d' % n, glow=[2.4, 5.0, 22.0, 'rune'])
        s.markers.append(dict(id='m16a_b%d' % n, type='interact', what='beacon', at=[at[0] + 1.4, at[1] + 1.2], yaw=45, name=name, flag='m16a_b%d' % n, after='m16a_lamp', block=0, wide=1.1, verb='등 비추기', **({'vigil': 'crystal_way'} if n == 2 else {})))


def nest(m):
    """rift_02_f2: 결정 포식자 → 비석 뒷면. 뒤에 소리 담은 결정 셋 → 조사대장 → 줄에 묶인 자일."""
    s = scenes.Late(m)
    for mk in s.markers:
        if mk['id'] == 'boss':
            mk['flag'] = 'm16a_pred'
        if mk['id'] == 'b1':                 # 이야기에서 만나 막아 세운 뒤로는 이 자리에 다시 서 있지 않는다
            mk['need'] = '!m16c_ask'
    s.find('m16a_seal', 'remains', (238.6, -31.2), '봉인 비석 뒷면', text='앞면의 큰 글씨 뒤에 작게 새겼다. 「우리가 못 한 일을 여기 두고 갑니다. 이걸 읽는 사람에게 떠넘기는 셈이라 미안합니다.」 여섯 나라 말로 여섯 번', look='none', verb='뒷면 읽기', flag='m16a_seal', after='m16a_ask&m16a_pred', block=0, wide=1.2)
    for n, (at, name, text) in enumerate((
            ((228.0, -97.6), '밥때의 소리가 담긴 결정', '「그릇 하나 남는다. 막내 불러와.」 「자는데요.」 「그럼 덮어 놔. 식으면 데워 주지, 뭐.」 여럿이 웃는다'),
            ((250.6, -66.6), '뛰는 소리가 담긴 결정', '「대장, 밧줄이 하나밖에 안 남았어요.」 「여덟이 다 매달리면 끊어져. 제일 가벼운 놈부터 올려.」 「막내요?」 「그래. 돌아보지 말라고 해.」'),
            ((224.6, -13.0), '방울 소리가 담긴 결정', '방울 소리가 오래 난다. 「대장, 이제 그만 흔들어요. 안 들릴 거예요.」 「들리면 안 내려올 거 아니냐. 안 들리면 내려온다고.」')), 1):
        s.put('rc_geode', at, 60 * n, .9, 1.4, force=True, glow=[1.4, 3.0, 12.0, 'rune'])
        s.find('m16c_s%d' % n, 'remains', (at[0] + 1.4, at[1] + 1.2), name, text=text, look='none', verb='결정 두드리기', flag='m16c_s%d' % n, after='m16c_ask', block=0, wide=1.1, sound='world/rune_window')
    _named(s, 'm16c_captain', (284.0, 43.0), '결정을 입은 조사대장', 'rift', 'm16c_s1&m16c_s2&m16c_s3', _boss('survey_chief', [['rift_brute', 'elite']]) + [['shardling', 'elite'], ['shardling', 'elite'], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', '']])
    d = _person(s, 'npc_m3', 'l_sg_gloom', (284.0, 41.6), (278, 49), block=False, name='조사대장', tint=[.42, .38, .36], after='m16c_captain&!later:q_m16c', talk='captain_down'); _wild(d)
    # 몸에서 떨어진 결정이 둘레를 비춘다(쓰러진 대장과 줄에 묶인 사람들이 어둠에 묻히지 않게)
    for m_, x, y, yaw in (('crystal_cluster_b', 281.8, 39.6, 40), ('rc_geode', 286.4, 39.8, 120), ('crystal_cluster_a', 287.6, 44.0, 200)):
        s.put(m_, (x, y), yaw, force=True, after='m16c_captain', glow=[1.2, 3.4, 12.0, 'rune'])
    s.put('lantern', (294.4, 49.6), 0, force=True, after='m16c_captain', glow=[1.2, 4.0, 13.0, 'ember'])
    # 같은 줄에 묶여 눈을 감고 선 사람들. 맨 앞이 자일이다
    row = (296.0, 47.0)
    s.put('rf_hung', (row[0] + 6.4, row[1] - 2.0), 135, force=True)
    for i in range(1, 5):
        d = _person(s, BODY[(i * 3 + 1) % 10], 'idle', (row[0] + i * 1.5, row[1] + i * .5), (row[0] - 9, row[1] + 4), block=False, name='눈을 감고 선 사람', tint=PALE, phase=0.0, after='m16c_captain'); _wild(d)
    d = _person(s, 'npc_m', 'idle', row, (row[0] - 9, row[1] + 4), block=False, name='눈을 감고 선 청년', tint=[.56, .46, .36], phase=0.0, after='m16c_captain&!m16c_cut'); _wild(d)
    s.find('m16c_cut', 'remains', (row[0] - 1.1, row[1] + .8), '청년의 손목에 감긴 줄', text='세 번 감고 한 번 접은 매듭이다. 줄을 끊자 감긴 자국이 하얗게 드러났다. 무릎에는 돌아가신 어머니가 기운 천이 있다', look='none', verb='줄 끊기', flag='m16c_cut', after='m16c_end', block=0, wide=1.2, sound='world/rune_window')
    d = _person(s, 'npc_m', 'tired', row, (row[0] - 9, row[1] + 4), block=False, name='자일', tint=[.56, .46, .36], after='m16c_cut&!m16c_jail', talk='jail'); _wild(d)
    d = _person(s, 'npc_m', 'death_a', row, (row[0] - 9, row[1] + 4), block=False, name='자일', tint=[.56, .46, .36], after='m16c_jail'); _wild(d)


def rope(m):
    """chain_01 줄마루: 자일이 숨을 거둔 뒤, 줄지기는 돌아보지 않고 줄을 맨다."""
    s = scenes.Late(m)
    for p in s.props:
        if p.get('talk') in ('rope_wait', 'rope_hang'):
            if p.get('until') is None:
                p['until'] = 'm16c_cut'
    _person(s, 'npc_m4', 'kneel_fix', (1259.6, 1176.6), (1259.0, 1174.0), name='줄지기', tint=[.62, .52, .40], after='m16c_cut', talk='rope_son')


def home(m):
    """ash_01: 균열로 내려간 이서와 단의 빈자리, 길을 나서는 아린, 편지의 누이, 빈 못에 걸린 등."""
    s = scenes.Late(m)
    for p in s.props:
        if p['m'] != 'npc':
            continue
        if p.get('talk') in ('reader', 'freed_miner') and p.get('until') is None:
            p['until'] = 'm16a_ask&!q_m16b'
        if p.get('talk') == 'arin_camp':     # 벽의 이야기를 듣고 세라에게 왔다가, 말이 끝나면 북문으로 나간다
            p['until'] = 'later:q_m15'
            p['walks'] = [dict(on='m15_mother', path=[[-4.0, -11.0], [-8.6, -7.6]], face=-160, anim='idle'), dict(on='m15_tell', path=[[-3.0, -12.0], [-1.0, -24.0], [2.0, -44.0]], gone=True)]
    d = _person(s, 'npc_f4', 'l_sg_idle', (-16.8, -19.4), (-10, -12.6), block=False, name='풀려난 여자', tint=WORN[3], after='z9', talk='sister'); _wild(d)
    s.put('crate', (-17.4, -27.4), 20, force=True, after='z9'); s.put('sacks', (-15.4, -20.0), 60, force=True, after='z9')
    s.put('lantern', (-10.2, -9.0), 20, force=True, after='q_s06c', glow=[1.4, 4.0, 12.0, 'ember'])


def tower(m):
    """ash_02 늦불 마을(q_s25): 빈 마을에 혼자 돌아온 아린과 지붕의 밤짐승, 다시 켜는 등탑."""
    s = scenes.Late(m)
    at = (1303.4, 117.6)
    _wild(_person(s, 'npc_f2', 'idle', (at[0], at[1]), (1298, 124), block=False, name='아린', tint=WORN[1], routine=['look_around'], after='q_m15&!s25_fire', talk='arin_home'))
    _wild(_person(s, 'npc_f2', 'l_sg_idle', (at[0], at[1]), (1298, 124), block=False, name='아린', tint=WORN[1], after='s25_fire', talk='arin_home'))
    _pack(s, 's25_roof', (1289.6, 113.4), '빈집에 든 밤짐승', 'beasts', 's25_ask', [['beast_alpha', 'elite'], ['beast_alpha', 'elite'], ['rift_beast', 'elite'], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', ''], ['beast', '']], rush=1, lv=53)
    fire = (1301.0, 121.0)
    s.find('s25_wick', 'remains', (fire[0] + .4, fire[1] - 1.4), '키난이 꼰 심지', text='실이 마흔한 올이다. 앞치마의 파란 실, 장갑의 털실, 아이 옷의 노란 실. 마흔 올은 끝이 까맣고 한 올만 희다', look='none', verb='심지 풀기', flag='s25_wick', after='s25_roof', block=0, wide=1.0)
    _brazier(s, fire, 's25_fire', glow=(1.6, 5.0, 20.0, 'ember'))
    s.markers.append(dict(id='s25_fire', type='interact', what='beacon', at=[fire[0] - 1.2, fire[1] + 1.0], yaw=45, name='새 심지의 등', flag='s25_fire', after='s25_hair', block=0, wide=1.0, vigil='late_wick'))


ADD = {'rift_01': camp, 'rift_01_f2': mother, 'rift_02': crystal, 'rift_02_f2': nest, 'chain_01': rope, 'ash_01': home, 'ash_02': tower}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
