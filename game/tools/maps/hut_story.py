"""파수꾼 부탁 「돌려보낸 편지」(q_c01): 다 지은 보루와 골짜기에 책상·상자·움막 사람들을 더한다.

  bulwark_01 수비장이 부치지 못한 편지와 상자(장부를 쌓아 둔 방)
  ash_07     골짜기 움막에 사는 셋째 성채 사람들"""
import build_maps as B  # noqa: F401  (먼저 읽어야 이야기 모듈끼리 물리지 않는다)
import scenes
from chain_story import WORN, _person

HUT = (1138.2, 615.6)


def desk(m):
    s = scenes.Late(m)
    s.put('em_table', (50.2, 16.4), 339, after='c01_ask')
    s.find('c01_letter', 'remains', (48.9, 16.0), '수비장의 책상', '부치지 못한 편지', '「셋째 성주가 여섯째 수비장께. 사흘 치만 빌려 주시오. 그것이면 고개를 넘소. 아이가 사백이오.」 뒷장에 다른 글씨로 「보낼 것. 상자 하나.」 옆에 날짜를 네 번 고쳐 썼다가 모두 그었다.',
           look='none', flag='c01_letter', after='c01_ask', block=0, wide=.8)
    s.find('c01_box', 'remains', (51.4, 18.6), '봉한 상자', '셋째로 보낼 상자', '봉한 데가 그대로다. 뚜껑에 「셋째로」라고 적혀 있고 먼지가 두껍게 앉았다. 들어 보면 안에서 룬이 부딪친다.', look='raider_crate', flag='c01_box', after='c01_letter', verb='챙기기')


def hut(m):
    s = scenes.Late(m)
    x, y = HUT
    rows = (('npc_m4', 'l_sg_rest', .4, .0, '모단', 'modan'), ('npc_f', 'l_sg_cold', -1.7, 2.3, '', ''), ('npc_child_f', 'l_sg_idle', -.5, 2.9, '움막 아이', 'hut_kid'),
            ('npc_m', 'l_sg_gloom', -3.2, 3.4, '', ''), ('npc_hood', 'l_sg_cold', 1.3, -1.7, '', ''), ('npc_child_m', 'idle', -2.6, .6, '', ''))
    for i, (body, anim, dx, dy, name, talk) in enumerate(rows):
        kw = {**({'name': name} if name else {}), **({'talk': talk} if talk else {}), **({'gait': 'old'} if talk == 'modan' else {})}
        _person(s, body, anim, (x + dx, y + dy), (x + 2.6, y + 1.4), block=False, tint=WORN[i % 6], after='c01_ask', **kw)['wild'] = 1
    # 에른은 상자를 챙긴 뒤 움막 앞에 와 있다. 3막에 배급소로 떠난다(hama_favors ern_south)
    _person(s, 'npc_coat_m', 'idle', (x + 3.6, y + 2.2), (x + .4, y), block=False, name='에른', tint=[.9, .88, .8], after='c01_box', until='later:q_c01&q_m05e&q_l04', talk='ern_hut')['wild'] = 1
    s.put('nm_watchlamp', (x + 2.6, y + .6), 45, after='c01_lamp', glow=[2.0, 2.4, 11.0, 'ember'])
    s.markers.append(dict(id='c01_lamp', type='interact', what='beacon', at=[x + 2.6, y + .6], yaw=45, name='등자루 박을 자리', flag='c01_lamp', after='c01_told', block=0, wide=.7))
    s.put('cauldron', (x + 1.9, y + 3.6), 0, after='later:q_c01')


ADD = {'bulwark_01': desk, 'ash_07': hut}


def add(maps):
    for m in maps:
        if m['id'] in ADD:
            ADD[m['id']](m)
