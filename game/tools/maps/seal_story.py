"""삼킨 도시와 울리는 어둠, 봉인(7막 메인 q_m16b~q_m19, 부탁 q_s10c q_s19 q_s20 q_s26): 다 지은 땅에 사람·싸움 자리·물건을 더한다.

  rift_03 떠다니는 불빛 둘 · rift_03_f2 불씨 삼킨 광장의 셋째 불빛, 창백한 무리의 불가 · rift_03_f3 잿불을 삼킨 것, 하늬재의 창
  rift_04 첫 떼, 행상인의 열 걸음, 두고 온 짐 · rift_04_f3 군체의 어미
  seal_01 잘린 사슬, 자는 사람들, 봉인의 문과 못 여섯, 수문장, 줄을 쥔 키난, 깨어나는 비탈
  ash_01 우물로 올라온 카스, 못에 걸린 등 셋, 둘러앉은 사람들, 꺼진 횃불 · glim_02 심지를 깎는 키난, 성문의 헤온 · hanui_hold 큰 방의 레이네와 카엘, 소담의 집
땅은 realm·last_maps가 짓는다. scenes.Late로 장 끝에 더하기만 한다."""
import math

import scenes
from chain_story import WORN, _person
from cog_story import KINAN, _brazier, _wild
from glim_story import BODY, _boss, _named
from hama_favors import _pack
from rift_story import ANSWERED, SHARDS, _copy

EMBERS = [['rift_brute', 'elite'], ['rift_beast', 'elite'], ['rift_beast', ''], ['rift_beast', ''], ['rift_beast', ''], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', '']]
KIN = (66.0, -36.0)       # 줄을 쥔 키난이 서는 비탈
HEON = dict(tint=[.70, .68, .62])
WHITE = [1.0, .98, .96]


def _light(s, n, at, name, text, after, flag=None):
    """떠다니는 불빛. 손을 대면 그 등이 꺼지던 저녁의 소리가 난다."""
    flag = flag or 'm16b_l%d' % n
    s.put('gl_streetlamp', at, 40 * n, .3, 2.4, force=True, glow=[2.2, 4.0, 18.0, 'ember'])
    s.find(flag, 'remains', (at[0] + 1.3, at[1] + 1.2), name, text=text, look='none', verb='불빛에 손 대기', flag=flag, after=after, block=0, wide=1.2, sound='world/rune_window')


def street(m):
    """rift_03 켜져 있는 도시."""
    s = scenes.Late(m)
    _light(s, 1, (48.6, -14.0), '물머리의 불빛', '그릇 놓는 소리가 난다. 「오늘은 국이 좀 짜다.」 「물 더 부어 드려요?」 「놔둬라. 다 먹었다.」 거기서 끊긴다', 'm16b_ask')
    _light(s, 2, (186.0, -150.0), '돌모루의 불빛', '아이를 부르는 소리가 난다. 「들어와, 불 끈다!」 「조금만요!」 「셋 센다. 하나, 둘.」 셋은 없다', 'm16b_l1')
    _pack(s, 'm16b_g1', (150.0, -118.0), '불빛에 붙은 균열 짐승', 'rift', 'm16b_l1', [list(x) for x in EMBERS])


def square(m):
    """rift_03_f2 불씨 삼킨 광장과 창백한 무리의 불가(q_s19)."""
    s = scenes.Late(m)
    _pack(s, 'm16b_g2', (196.0, -154.0), '광장에 고인 균열 짐승', 'rift', 'm16b_l2', [list(x) for x in EMBERS] + [['rift_brute', 'elite']])
    _light(s, 3, (190.0, -160.0), '광장 한가운데의 불빛', '여럿이 웃는 소리가 난다. 누가 노래를 틀리게 부르고 다들 따라서 틀리게 부른다. 불빛에 「푸른숨」이라고 비친다', 'm16b_g2')
    # 창백한 무리: 꺼져 가는 불을 둘러싸고 있다. 덤비지 않는다
    fire = (331.0, -205.0)
    _brazier(s, fire, 's19_fire', glow=(1.6, 5.0, 18.0, 'ember'))
    s.markers.append(dict(id='s19_fire', type='interact', what='beacon', at=[fire[0] - 1.2, fire[1] + 1.2], yaw=45, name='꺼져 가는 불', flag='s19_fire', after='s19_ask', block=0, wide=1.0, verb='빛 나눠 주기', vigil='pale_fire'))
    for i, (x, y, size, anim) in enumerate(((2.6, 1.4, 1.12, 'idle'), (-1.4, 3.0, 1.14, 'tired'), (2.8, -1.6, .72, 'l_sg_cold'), (1.4, -2.9, .66, 'l_sg_cold'), (3.6, .0, .7, 'l_sg_rest'), (-.4, -3.0, .68, 'l_sg_gloom'))):
        _wild(_person(s, ('npc_m2', 'npc_m4', 'npc_hood', 'npc_hood', 'npc_hood', 'npc_hood')[i], anim, (fire[0] + x, fire[1] + y), fire, block=False, name='창백한 이', tint=[.74, .76, .78], look=[1.25, 1.28, 1.32, .92, .92, .95], size=size, phase=round(i * .5, 2), **({'talk': 'pale_big'} if i == 0 else {})))
    for i in range(3):
        _wild(_person(s, ('npc_m', 'npc_m3', 'npc_m4')[i], ('death_b', 'death_a', 'death_b')[i], (fire[0] + 5.6 + i * 1.5, fire[1] + 5.0 + i * .5), (fire[0] + 6.6 + i * 1.5, fire[1] + 4.0 + i * .5), block=False, name='야영지 밤번', tint=[.5, .47, .44], look=[.86, .82, .8, .9, .9, .9], phase=0.0))
    s.find('s19_three', 'remains', (fire[0] + 5.4, fire[1] + 3.6), '나란히 누운 셋', text='야영지 밤번의 겉옷이다. 셋을 나란히 눕히고 옷깃을 여며 놓았다. 손마다 룬 돌을 하나씩 쥐여 주었다', look='none', verb='살펴보기', flag='s19_three', after='s19_fire', block=0, wide=1.3)


def last_light(m):
    """rift_03_f3 가장 큰 빛."""
    s = scenes.Late(m)
    at = (277.2, -248.9)
    _named(s, 'm16b_boss', at, '잿불을 삼킨 것', 'rift', 'm16b_l3', _boss('ember_eater', [['rift_brute', 'elite'], ['rift_brute', 'elite'], ['rift_beast', 'elite'], ['rift_beast', ''], ['rift_beast', ''], ['shardling', ''], ['shardling', ''], ['shardling', '']]))
    s.put('light_pool', (at[0] + 1.0, at[1] + 1.0), 0, force=True, after='m16b_boss', glow=[2.8, 5.0, 24.0, 'ember'])
    s.find('m16b_last', 'remains', (at[0] + 1.4, at[1] + 1.6), '웅크린 자리에 남은 불빛', text='가장 작은 불빛 하나를 품고 있었다. 「늦불」이라고 비친다. 손을 떼자 제 발로 아래쪽 틈을 향해 흘러 내려간다', look='none', verb='불빛 놓아주기', flag='m16b_last', after='m16b_boss', block=0, wide=1.4, sound='world/rune_window')
    # 하늬재의 창(q_s26): 소리를 담는 결정을 댄다
    win = (27.3, -12.3)
    s.markers.append(dict(id='s26_sound', type='interact', what='beacon', at=[win[0] + .6, win[1] + .8], yaw=45, name='하늬재의 불빛', flag='s26_sound', after='s26_ask', block=0, wide=1.3, verb='결정 대기', vigil='hanui_eve'))
    s.put('rc_geode', (win[0] - 1.2, win[1] + 2.0), 30, force=True, after='s26_sound&!q_s26', glow=[1.4, 3.0, 12.0, 'rune'])


def echo(m):
    """rift_04 울리는 균열: 행상인이 열 걸음 더 간 자리."""
    s = scenes.Late(m)
    _pack(s, 'm17_g1', (91.2, -65.8), '울리는 어둠의 첫 떼', 'rift', 'm17_ask', [list(x) for x in EMBERS] + [['rift_beast', 'elite'], ['shardling', 'elite']])
    a, b = (64.0, -36.0), (71.0, -43.4)
    d = _person(s, 'npc_merchant', 'idle', a, b, block=False, name='가면 쓴 행상인', after='m17_ask&!later:q_m17', talk='masked_bell', look=[.32, .3, .33, .2, .2, .2], size=1.02, tint=[.3, .28, .31], coat=[.5, .47, .47], wear='mask,beads', hold='lantern'); _wild(d)
    d['walks'] = [dict(on='m17_ten', wait=5.0, path=[list(b)], face=-45, anim='idle', still='l_sg_cold')]
    s.put('lantern', (b[0] + 1.0, b[1] + .4), 0, force=True, after='m17_ten&!later:q_m17', glow=[1.8, 4.0, 14.0, 'ember'])
    s.find('s10c_list', 'remains', (207.6, -101.6), '버리고 온 짐', text='이름이 일곱이고 맨 끝에 「길잡이. 돌아오지 않음.」이라고 적혔다. 그 밑의 작은 글씨. 「왕들이 묻거든 여덟 다 죽었다고 할 것. 안 그러면 또 내려보낸다. 막내는 그만 쉬게.」', look='none', verb='명단 꺼내기', flag='s10c_list', after='s10c_ask', block=0, wide=1.3)


def hive(m):
    """rift_04_f3 군체의 둥근 벌집."""
    s = scenes.Late(m)
    at = (170.4, -198.7)
    _named(s, 'm17_swarm', at, '탐식 군체의 어미', 'rift', 'm17_ten', _boss('swarm_mother', [['rift_brute', 'elite'], ['rift_brute', 'elite'], ['rift_beast', 'elite'], ['rift_beast', 'elite'], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', '']]))
    for i, (x, y) in enumerate(((3.0, 2.0), (-2.6, 3.4), (.6, -3.6))):
        s.put('light_pool', (at[0] + x, at[1] + y), 0, force=True, after='m17_swarm', glow=[1.6, 2.0, 14.0, 'ember'])


def seal(m):
    """seal_01 봉인된 하강로."""
    s = scenes.Late(m)
    gate = (-2.8, -110.3)
    s.find('m17_cut', 'remains', (21.6, -116.9), '반듯하게 잘린 사슬', text='「울음소리가 들려서 톱을 댔다. 잠깐 쉬게 해 주려고 했다. 한 줄쯤은 괜찮을 줄 알았다. 막내.」 그 밑으로 하루에 한 줄씩 그은 금이 벽을 돌아 이어진다', look='none', verb='고리에 새긴 글 읽기', flag='m17_cut', after='m17_swarm', block=0, wide=1.6)
    s.find('m17_gate', 'remains', (gate[0] + 7.4, gate[1] + 6.4), '봉인의 틈', text='틈으로 금빛이 샌다. 손을 대니 따뜻하다. 안쪽에서 아주 큰 것이 숨을 들이쉬고, 한참 만에 내쉰다', look='none', verb='손 대 보기', flag='m17_gate', after='m17_sleep', block=0, wide=1.6)
    # 자는 사람들 속의 아는 얼굴: 문 앞 비탈 맨 앞줄
    bed = (72.0, -42.0)
    for i, (x, y, body, name, tint, size) in enumerate(((0, 0, 'npc_m3', '타무', [.62, .52, .36], 1.0), (2.6, 1.6, 'npc_m4', '노르', WORN[2], 1.0), (-2.2, 2.4, 'npc_elder', '베나', [.46, .52, .66], .92), (1.0, 4.4, 'npc_m2', '마렐', WORN[4], 1.0), (4.6, -1.8, 'npc_f', '늦불 사람', WORN[1], 1.0), (-1.4, -3.0, 'npc_f4', '푸른숨 사람', WORN[5], 1.0))):
        x, y = bed[0] + x, bed[1] + y
        _wild(_person(s, body, 'lie_breath', (x, y), (x - 6, y - 6), block=False, name=name, tint=tint, size=size, phase=round(i * .4, 2), until='m19_rope', **({'talk': 'tamu_sleep'} if i == 0 else {})))
        _wild(_person(s, body, ('idle', 'tired', 'look_around', 'l_sg_cold', 'l_sg_rest', 'tired')[i], (x, y), KIN, block=False, name=name, tint=tint, size=size, phase=round(i * .4, 2), after='m19_rope&!later:q_m19', **({'talk': ('tamu_up', None, 'bena_wake')[i]} if i in (0, 2) else {})))
    for x, y in ((73.1, -53.7), (77.9, -58.5), (83.7, -43.1)):      # 아는 얼굴들 바로 뒤에도 줄이 이어진다
        s.put('sl_sleep', (x, y), 45, force=True)
    s.put('traveler_pack', (bed[0] - 3.4, bed[1] + 1.0), 40, force=True); s.put('gl_shoes', (bed[0] - .8, bed[1] - .9), 45, force=True)
    # 수문장 · 줄을 쥔 키난
    _named(s, 'm19_warden', (7.0, -100.4), '마지막 수문장', 'garrison', 'm19_out', _boss('gate_warden', [['faceless_shield', 'elite'], ['faceless_shield', 'elite'], ['garrison_archer', 'elite'], ['garrison_archer', 'elite'], ['garrison_husk', 'elite'], ['garrison_husk', 'elite']]))
    for i in range(9):   # 문 옆 벽에 기대 둔 창
        s.put('ec_spears', (gate[0] - 11.5 + (i % 3) * 1.8, gate[1] + 4.0 + (i // 3) * 2.0), 20 * i, force=True)
    _named(s, 'm19_kinan', KIN, '줄을 쥔 키난', 'rift', 'm19_warden', _boss('kinan_rope', [['rift_brute', 'elite'], ['rift_brute', 'elite'], ['rift_beast', 'elite'], ['rift_beast', 'elite'], ['shardling', 'elite'], ['shardling', 'elite'], ['shardling', 'elite']]))
    s.find('m19_rope', 'remains', (KIN[0] + 1.0, KIN[1] + .8), '한 손목에 모인 줄', text='오백예순아홉 사람의 줄이 헐거워졌다. 감긴 데를 하나씩 풀자 금빛이 손목마다 빠져나간다. 비탈 여기저기서 기침 소리가 난다', look='none', verb='줄 풀기', flag='m19_rope', after='m19_loose', block=0, wide=1.4, sound='world/rune_window')
    d = _person(s, 'npc_hood', 'l_sg_gloom', (KIN[0], KIN[1]), (KIN[0] + 6, KIN[1] - 6), block=False, name='키난', tint=KINAN, after='m19_kinan&!later:q_m19', talk='kinan_down'); _wild(d)
    for p in s.props:      # 줄이 풀리면 가까운 데서 자던 사람부터 일어난다
        if p['m'] == 'sl_sleep' and math.dist(p['at'][:2], KIN) < 27:
            p['until'] = 'm19_rope'
            for k in range(3):
                x, y = p['at'][0] + (k - 1) * 1.5, p['at'][1] + ((k * 7) % 3 - 1) * .9
                i = len(s.props)
                _wild(_person(s, BODY[(i * 3 + k) % 10], ('l_sg_cold', 'tired', 'l_sg_rest', 'idle', 'l_sg_gloom', 'look_around')[(i + k) % 6], (x, y), KIN, block=False, name='깨어난 사람', tint=WORN[(i + k) % 6], phase=round((i % 9) * .3, 2), after='m19_rope&!later:q_m19'))
    for k in (-1, 0, 1):   # 누운 돌문과 문짝이 미끄러져 나올 자리: 밟고 지나가지 못한다
        m['blocks'].append(dict(shape='circle', c=[round(gate[0] + k * 2.37, 2), round(gate[1] - k * 2.37, 2)], r=3.3, look='prop', h=.8))
    s.find('m19_open', 'remains', (gate[0] + 3.2, gate[1] + 3.2), '봉인의 왼쪽 빗장', text='빗장을 밀자 문이 소리 없이 열린다. 한 번도 멎지 않던 숨소리가 멎었다. 문 너머 벽마다 도시가 박혀 있고, 아주 먼 아래에 불빛이 층층이 모여 있다', look='none', verb='빗장 밀기', flag='m19_open', after='m19_wake', block=0, wide=1.6, sound='world/rune_window')
    # 못 여섯(q_s20)
    for n, (at, sign) in enumerate((((8.1, -117.8), '겹친 성벽'), ((-1.1, -121.6), '갈라진 길'), ((-10.3, -117.8), '등탑'), ((-14.1, -108.6), '엎어 놓은 왕관'), ((-10.3, -99.4), '물결'), ((11.9, -108.6), '이삭')), 1):
        s.find('s20_n%d' % n, 'stele', at, '%s 표시의 못' % sign, title='%s 표시의 못' % sign, text='못 머리에 %s이 새겨져 있다. 둘레에 손으로 누른 자국이 여럿 겹쳤다' % (sign if sign != '물결' else '물결 무늬'), look='none', verb='표시 뜨기', flag='s20_n%d' % n, after='s20_ask', block=0, wide=1.2)


def city(m):
    """glim_02 등이 안 깜빡이는 도시."""
    s = scenes.Late(m)
    src = {k: v for k, v in _copy(s, 'heon_after').items() if k != 'hold'}
    for p in s.props:
        if p['m'] == 'npc' and p.get('talk') in ('heon_after', 'kas', 'kas_gate') and p.get('until') is None:
            p['until'] = 'm16d_ask'
    kas = _copy(s, 'kas_gate')
    d = _person(s, src['body'], 'l_sg_gloom', (955.6, 299.6), (957.5, 302.9), block=False, name='헤온', after='m16d_ask', talk='heon_seat'); d.update(src); _wild(d)
    d['walks'] = [dict(on='m16d_city', wait=1.0, path=[[950.0, 306.0], [934.0, 312.0], [925.6, 316.0]], face=150, anim='idle')]
    d = _person(s, 'npc_hood', 'l_sg_idle', (961.0, 300.6), (957, 304), block=False, name='키난', tint=KINAN, after='m16d_ask&!later:q_m16d', talk='kinan_city'); _wild(d)
    s.put('crate', (962.2, 302.0), 20, force=True, after='m16d_ask&!later:q_m16d')
    d = _person(s, kas['body'], 'idle', (921.0, 318.6), (928, 312), block=False, name='카스', after='m16d_ask', talk='kas_door'); d.update(kas); _wild(d)
    d['walks'] = [dict(on='m16d_gate', wait=.6, path=[[928.0, 306.0], [935.0, 284.0]], gone=True)]


def camp(m):
    """ash_01."""
    s = scenes.Late(m)
    kas = dict(body='npc_hood', tint=[.44, .42, .40])
    well = (56.0, -24.0)
    for i, (x, y) in enumerate(((0, 0), (2.0, 1.4), (-1.8, 1.6), (1.2, -2.0), (3.6, -.6))):
        d = _person(s, kas['body'] if i == 0 else BODY[(i * 3 + 1) % 10], 'idle' if i == 0 else ('tired', 'crouch', 'look_around', 'tired')[i - 1], (well[0] + x, well[1] + y), (44, -20), block=False, name='카스' if i == 0 else '잔광 도시 사람', tint=kas['tint'] if i == 0 else WORN[i], after='m16d_gate&!later:q_m16d', **({'talk': 'kas_well'} if i == 0 else {})); _wild(d)
    d = _person(s, kas['body'], 'idle', (-8.4, -18.2), (-10, -26), block=False, name='카스', tint=kas['tint'], routine=['look_around'], after='later:q_m16d', talk='kas_camp'); _wild(d)
    _pack(s, 'm16d_well', (45.0, -30.0), '우물을 따라 올라온 망자', 'sunken', 'm16d_gate', [list(x) for x in ANSWERED] + [['brute', 'elite'], ['lunger', '']], rush=1, lv=61)
    d = _person(s, 'npc_m4', 'tired', (4.6, -13.0), (-1.4, -16.6), block=False, name='늙은 밤번', tint=[.50, .50, .52], routine=['look_around'], after='q_m16b', talk='oldwatch'); _wild(d)
    # 못에 걸린 등 셋
    for n, at in enumerate(((-9.0, -6.2), (-20.6, -9.8), (-13.4, -19.2)), 1):
        s.put('ab_lamppost', at, 45 * n, .3, 3.0, force=True, after='q_m17&!m18_o%d' % n, glow=[2.0, 6.0, 16.0, 'ember'])
        s.put('ab_lamppost', at, 45 * n, .3, 3.0, force=True, after='m18_o%d' % n)
        s.find('m18_o%d' % n, 'remains', (at[0] + 1.0, at[1] + 1.0), '못에 걸린 등', text=('등 하나를 껐다. 그 자리만 어두워지고 다른 일은 없다', '둘째 등을 껐다. 옆 사람이 겉옷을 여민다', '마지막 등을 껐다. 이제 횃불 하나만 탄다')[n - 1], look='none', verb='등 끄기', flag='m18_o%d' % n, after='m18_ask', block=0, wide=1.0)
    _pack(s, 'm18_dark', (12.0, -34.0), '어두워진 담 밖의 밤짐승', 'beasts', 'm18_o1&m18_o2&m18_o3', [['beast_alpha', 'elite'], ['beast_alpha', 'elite'], ['rift_beast', 'elite'], ['rift_beast', 'elite']] + [['beast', '']] * 7, rush=1, lv=67)
    # 둘러앉은 사람들: 하론의 자리에는 장부가 놓였다
    fire, on = (-14.0, -12.0), 'm18_dark&!later:q_m18'
    for i, a in enumerate((20, 52, 84, 116, 236, 268, 300)):
        r = 6.0 + (i % 2) * 1.1
        b = math.radians(a)
        _wild(_person(s, BODY[(i * 3 + 2) % 10], ('l_sg_cold', 'l_sg_rest', 'l_sg_idle')[i % 3], (fire[0] + r * math.cos(b), fire[1] + r * math.sin(b)), fire, block=False, name='모인 사람', tint=WORN[i % 6], phase=round(i * .4, 2), after=on))
    d = _person(s, 'npc_m4', 'idle', (-6.6, -15.6), fire, block=False, name='줄지기', tint=[.62, .52, .40], after='m18_dark&!later:q_m19', talk='rope_camp'); _wild(d)
    d['walks'] = [dict(on='m18_sera', wait=1.0, path=[[-8.8, -13.2]], face=170, anim='idle')]
    s.put('ab_desk', (-6.0, -8.6), 30, .7, .9, force=True, after='q_m18&!later:q_m19')
    # 끄는 밤: 룬 횃불이 꺼졌다가, 돌아온 뒤에 하나만 다시 켜진다
    for p in list(s.props):
        if p['m'] == 'camp_hearth':
            cold = {k: v for k, v in p.items() if k not in ('fire', 'r', 'h')}
            cold['after'] = 'm19_fire&!q_m19'
            s.props.append(cold)
            p['until'] = 'm19_fire&!q_m19'
    s.markers.append(dict(id='m19_fire', type='interact', what='remains', at=[fire[0] - 1.0, fire[1] + 3.0], yaw=45, name='룬 횃불', flag='m19_fire', after='m19_ask', block=0, wide=1.6, verb='횃불 끄기', look='none', sound='world/rune_window', text='심지를 두 손으로 덮었다. 손바닥 밑에서 불이 꺼진다. 담 밖의 등탑들도 하나씩 꺼지고, 꺼진 자리마다 가는 빛이 내려와 그릇에 모인다'))
    # 돌아온 사람들
    for i, (x, y) in enumerate(((-6.2, -19.6), (-4.0, -21.0), (-1.4, -20.8), (-5.4, -13.0), (-7.6, -16.8), (-3.2, -22.6), (-2.6, -24.0), (-9.8, -15.4))):
        _wild(_person(s, BODY[(i * 7 + 2) % 10], ('tired', 'l_sg_cold', 'idle', 'l_sg_rest')[i % 4], (x, y), (-1.4, -16.6), block=False, name='돌아온 사람', tint=WORN[i % 6], phase=round(i * .3, 2), after='m19_open&!later:q_m19'))
    _wild(_person(s, 'npc_m3', 'idle', (-3.6, -15.8), (-2.2, -14.8), block=False, name='타무', tint=[.62, .52, .36], after='m19_open&!later:q_m19', talk='tamu_home'))
    _wild(_person(s, 'npc_f2', 'idle', (-2.2, -14.8), (-3.6, -15.8), block=False, name='아린', tint=WORN[1], after='m19_open&!later:q_m19', talk='arin_back'))


def hold(m):
    """hanui_hold 큰 방의 레이네와 카엘, 살림터 끝 소담의 집(q_s26)."""
    s = scenes.Late(m)
    d = _person(s, 'npc_coat_m', 'fold_arms', (-28.4, -29.4), (-30.7, -30.7), block=False, name='카엘', after='m16d_well&!later:q_m16d', talk='kael_hall'); _wild(d)
    src = _copy(s, 'oda_hall')
    d = _person(s, src['body'], 'idle', (-31.6, -28.0), (-30.7, -30.7), block=False, name='오다', after='m16d_well&!later:q_m16d', talk='oda_book'); d.update(src); _wild(d)
    door = (-23.0, 42.0)
    d = _person(s, 'npc_f3', 'tired', door, (door[0] + 4, door[1] - 6), block=False, name='소담의 어머니', tint=[.50, .46, .44], after='s26_ask', talk='sodam_mother'); _wild(d)
    s.put('crate', (door[0] - 1.6, door[1] - .4), 30, force=True); s.put('sacks', (door[0] + 1.8, door[1] + .4), 60, force=True)
    r = _copy(s, 'reine')
    d = _person(s, r['body'], 'idle', (door[0] + 3.0, door[1] - 2.4), door, block=False, name='레이네', after='s26_sound&!later:q_s26', talk='reine_door'); d.update(r); _wild(d)


ADD = {'rift_03': street, 'rift_03_f2': square, 'rift_03_f3': last_light, 'rift_04': echo, 'rift_04_f3': hive, 'seal_01': seal, 'glim_02': city, 'ash_01': camp, 'hanui_hold': hold}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
