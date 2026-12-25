"""7막의 땅(12-24, 시트 06 던전_흐름 rift_ember·rift_echo, 시트 09 q_m16b·q_m17·q_m19).

  rift_03 · _f2 · _f3 잿불 삼킨 균열: 지상에서 꺼진 등의 불빛이 모여 저녁 거리의 흉내를 낸다. 켜진 문간 곁만 안전하다. 들머리는 거상 공장의 용광로 밑(foundry_01).
  rift_04 · _f2 · _f3 울리는 균열: 룬을 갉는 떼가 봉인 쪽으로 파 내려간 굴. 봉인에 가까울수록 도관이 가늘고 벌집이 두껍다. 들머리는 잠긴 수로의 가장 아래 물목(aqueduct_01).
  seal_01 봉인된 하강로: 문 앞 비탈에 사람들이 누워 자고, 그 아래 여덟 사슬이 둥근 문을 잡고 있다.
서로 다른 것: 잿불은 거리다(곧고 양쪽이 집) · 울림은 굴이다(굽고 벽이 벌집) · 봉인은 하나의 비탈이다.
보스·사람·장면은 스토리·몬스터 스레드가 놓으므로 표식과 빈터만 둔다. 좌표·도우미는 deep_maps.Deep와 같다."""
import math

from deep_maps import PILES
from grow import DARK_HOUSES, LIT_HOUSES
from minster_maps import Minster, q

PILES.update({
    'house_dark': [('em_nodoor', 0.0, 0.5, 0, 0)],
    'stall_em': [('em_bread', 0.0, 1.2, 0, 1.2)],
    'table_em': [('em_table', 0.0, 1.8, 0, 1.0)],
    'eggs': [('ec_eggs', 0.0, 1.8, 0, 1.2)],
    'husks': [('ec_husks', 0.0, 1.8, 0, 0)],
    'spears_ec': [('ec_spears', 0.0, 1.2, 0, 1.0)],
})
EMBER = '지상에서 꺼진 등의 불빛은 사라지지 않고 여기로 모였다. 거리의 흉내를 내지만 집은 앞면뿐이고, 켜진 문간 곁에서만 숨이 편하다.'
ECHO = '룬을 갉는 떼가 봉인을 향해 파 내려간 굴. 번개가 치면 소리가 늦게 오고, 깊어질수록 그 사이가 짧아진다.'


class Ember(Minster):
    LOOK = 'ember'

    def door_lit(self, x, y, r=8.0):                                   # 불 켜진 집: 그 앞이 안전한 빛
        self.solid2(LIT_HOUSES[self.n_light % 3], x, y, 4.8, 1.2, 0, 5.0)
        self.light_at(x + .9, y + 3.0, r)

    def light_at(self, x, y, r=8.0):
        self.M.append(dict(id='light_%d' % self.n_light, type='light', at=self.m(x, y), r=r)); self.n_light += 1; self.pool(x, y - .6, 4.6, .9)

    def dark(self, x, y):
        self.n_dark = getattr(self, 'n_dark', -1) + 1
        self.solid2(DARK_HOUSES[(self.n_dark * 3 + self.n_light) % 7], x, y, 4.8, 1.2, 0, 5.0)


class Echo(Minster):
    LOOK = 'echo'

    def glow(self, x, y, r=8.0):                                       # 아직 덜 갉힌 도관 토막: 홈 바닥에 남은 빛이 안전한 자리
        self.solid2('gl_conduits', x, y, 5.2, 1.6, 0, 6.0)
        self.M.append(dict(id='light_%d' % self.n_light, type='light', at=self.m(x, y + 3.2), r=r)); self.n_light += 1
        self.pool(x, y + 2.8, 4.0, .8)


def build(B): return [_ember1(B), _ember2(B), _ember3(B), _echo1(B), _echo2(B), _echo3(B), _seal(B)]


def _end(k, id, name, about, spawn, faction='rift', dark=True):
    d = k.done(id, name, '작은 심연', about, faction, '', spawn)
    d['_note'] = 'build_maps.py(last_maps.py)로 만든 파일'; d.pop('law', None); d['dark'] = dark
    return d


# ================================================================ 잿불 삼킨 균열
def _ember1(B):
    k = Ember(B, 91)
    k.rm('e1', '켜져 있는 도시', 0, 0, 98, 50, 'box'); k.exit('back', 'foundry_01', 12, 40, '용광로 밑으로', r=2.0, look='slope'); spawn = k.m(18, 32)
    for x in (16, 40, 64, 86): k.door_lit(x, 2.2)
    k.dark(28, 2.2); k.dark(52, 2.2); k.solid2('em_signs', 30, 26, 1.0, 1.0, 0, 3.0); k.pile('stall_em', 's', 62, 48.6); k.column(76, 28); k.spot('lit_city', 40, 24, '켜져 있는 도시', r=14)
    k.f('x0', 'stele', 34, 12, '창에 걸린 이름표', '창마다 이름표가 걸렸다. 「늦불 마을」, 「들밑 마을」, 「하늬재」. 셋째 줄부터는 지상에 이제 없는 이름이다.', look='stele_ledger')
    k.rm('e2', '첫 골목', 114, 6, 84, 38, 'box', 2, 13); k.link('p12', 'e1', [(94, 25), (120, 25)], 9.0)
    k.door_lit(14, 2.2); k.dark(32, 2.2); k.dark(50, 2.2); k.door_lit(68, 2.2); k.column(24, 22); k.column(60, 22); k.pile('stall_em', 's', 42, 36.6); k.spot('first_alley', 42, 16, '첫 골목')
    k.rm('e3', '빵 굽는 집 앞', 214, -4, 72, 60, 'box', 3, 14); k.link('p23', 'e2', [(194, 25), (220, 25)], 9.0)
    k.door_lit(16, 2.2); k.dark(36, 2.2); k.door_lit(56, 2.2); k.solid2('em_bread', 24, 20, 2.8, 1.1, 0, 1.2); k.solid2('em_bread', 46, 24, 2.8, 1.1, 0, 1.2); k.spot('bakery', 24, 24, '빵 굽는 집'); k.column(14, 42); k.column(58, 42); k.rew('b0', 'elite_chest', 36, 48, '정예 무리')
    k.rm('e4', '다섯 창의 마당', 304, -14, 90, 80, 'hall', 3, 15); k.link('p34', 'e3', [(282, 25), (310, 25)], 9.0)
    k.door_lit(26, 2.2); k.dark(45, 2.2); k.door_lit(64, 2.2); k.solid2('em_nodoor', 22, 44, 4.8, 1.2, 0, 5.0); k.solid2('em_house', 66, 42, 4.8, 1.2, 0, 5.0); k.light_at(67, 45.2); k.column(45, 30); k.spot('five_windows', 45, 48, '다섯 창의 마당', r=14); k.pile('table_em', 's', 34, 78.6)
    k.exit('deeper', 'rift_03_f2', 45, 62, '거꾸로 걸린 거리로', r=2.0, look='descent')
    k.rm('e5', '식탁이 차려진 방', 226, 74, 48, 42, 'box'); k.link('p35', 'e3', [(250, 52), (250, 78)], 7.0); k.link('p45', 'e5', [(270, 96), (326, 92), (330, 60)], 6.0)
    k.solid2('em_table', 24, 14, 2.4, 2.4, 0, .9); k.spot('set_table', 24, 18.6, '차려진 식탁'); k.rest(35, 25, '식탁이 차려진 방'); k.dark(10, 2.2); k.door_lit(38, 2.2)
    return _end(k, 'rift_03', '잿불 삼킨 균열', EMBER, spawn)


def _ember2(B):
    k = Ember(B, 92)
    k.rm('e6', '거꾸로 걸린 거리', 0, 0, 108, 38, 'box', 3, 14); k.exit('back', 'rift_03', 9, 26, '위 거리로', r=2.0, look='slope'); spawn = k.m(17, 22)
    for x in (30, 52, 74, 94): k.solid2('em_upside', x, 8, 6.4, 1.4, 0, 6.0)
    k.door_lit(12, 2.2); k.door_lit(63, 2.2); k.pile('stall_em', 's', 40, 36.6); k.pile('table_em', 's', 82, 36.6); k.spot('upside_street', 52, 14, '거꾸로 걸린 거리')
    k.rm('e7', '수도원의 창', 124, -6, 56, 50, 'box', 2, 13); k.link('p67', 'e6', [(104, 19), (130, 19)], 8.0)
    k.door_lit(28, 2.2, 9.0); k.column(12, 16); k.column(44, 16); k.column(12, 36); k.column(44, 36); k.spot('abbey_window', 28, 14, '수도원의 창')
    k.rm('e8', '불씨 삼킨 광장', 198, -20, 98, 82, 'hall', 4, 15); k.link('p78', 'e7', [(176, 19), (204, 19)], 9.0)
    k.solid2('em_swallow', 49, 34, 5.2, 4.4, 0, 1.6); k.pool(49, 34, 5.0, .8); k.spot('swallow_square', 49, 42, '불씨 삼킨 광장', r=16); k.door_lit(24, 2.2); k.door_lit(74, 2.2); k.dark(49, 2.2); k.column(22, 56); k.column(76, 56); k.pile('stall_em', 'w', 1.4, 26); k.rew('b0', 'elite_chest', 30, 62, '정예 무리')
    k.rm('e9', '등지기의 집', 224, 80, 46, 40, 'box', 1, 12); k.link('p89', 'e8', [(247, 58), (247, 84)], 7.0)
    k.solid2('gl_snuffed', 23, 10, 3.6, 2.0, 0, 1.2); k.spot('lamp_keeper', 23, 14, '등지기의 집'); k.rest(34, 24, '등지기의 집'); k.door_lit(23, 2.2)
    k.rm('e10', '저녁이 긴 거리', 314, 4, 128, 36, 'box', 3, 14); k.link('p810', 'e8', [(292, 22), (320, 22)], 9.0)
    for x in (14, 42, 78, 108): k.door_lit(x, 2.2)
    for x in (28, 60, 94): k.dark(x, 2.2)
    k.spot('long_evening', 60, 18, '저녁이 긴 거리'); k.pile('stall_em', 's', 36, 34.6); k.pile('table_em', 's', 88, 34.6)
    k.exit('deeper', 'rift_03_f4', 118, 20, '장날의 광장으로', r=2.0, look='descent')
    k.rm('e11', '문짝 없는 집', 340, -76, 60, 56, 'box', 2, 13); k.link('p1011', 'e10', [(370, 8), (370, -24)], 7.0)
    for x, y in ((14, 14), (30, 22), (46, 14), (22, 38), (40, 38)): k.dark(x, y)
    k.spot('doorless', 30, 30, '문짝 없는 집'); k.rew('b1', 'rune_altar', 30, 46, '룬 제단')
    k.rm('e12', '창백한 무리의 불가', 348, 62, 64, 56, 'torn', 1, 13); k.link('p1012', 'e10', [(380, 36), (380, 68)], 7.0)
    k.solid2('em_fire', 32, 24, 1.4, 1.4, 0, .6); k.pool(32, 25, 5.0, .8); k.M.append(dict(id='light_%d' % k.n_light, type='light', at=k.m(32, 27), r=9.0)); k.n_light += 1; k.spot('pale_fire', 32, 29, '창백한 무리의 불가'); k.pile('spears_ec', 'n', 32, 6.0)
    return _end(k, 'rift_03_f2', '잿불 삼킨 균열 — 거꾸로 걸린 거리', EMBER, spawn)


def _ember3(B):
    k = Ember(B, 93)
    k.rm('e13', '하늬재의 창', 0, 0, 56, 50, 'box'); k.exit('back', 'rift_03_f4', 10, 38, '장날의 광장으로', r=2.0, look='slope'); spawn = k.m(18, 30)
    k.solid2('em_window', 28, 6, 5.6, 1.2, 0, 6.0); k.M.append(dict(id='light_0', type='light', at=k.m(28, 11), r=11.0)); k.n_light = 1; k.pool(28, 10.4, 6.0, 1.0); k.spot('hanui_window', 28, 10.6, '하늬재의 창'); k.rest(42, 32, '하늬재의 창'); k.column(12, 14); k.column(44, 14)
    k.rm('e14', '창이 꺼지는 밤', 76, -22, 116, 90, 'hall', 4, 15); k.link('p1314', 'e13', [(52, 25), (82, 25)], 9.0)
    k.door_lit(28, 2.2); k.dark(48, 2.2); k.door_lit(68, 2.2); k.dark(88, 2.2); k.solid2('em_house', 34, 46, 4.8, 1.2, 0, 5.0); k.light_at(34.9, 49.2); k.solid2('em_nodoor', 60, 38, 4.8, 1.2, 0, 5.0); k.solid2('em_nodoor', 84, 50, 4.8, 1.2, 0, 5.0); k.column(20, 66); k.column(96, 66); k.column(58, 62)
    k.spot('dark_night', 58, 50, '창이 꺼지는 밤', r=16); k.pile('stall_em', 's', 42, 88.6); k.rew('b0', 'elite_chest', 72, 72, '정예 무리')
    k.rm('e15', '이름 없는 갈림길', 212, -48, 98, 38, 'box', 3, 14); k.link('p1415', 'e14', [(188, 6), (206, -20), (218, -28)], 7.0)
    k.dark(20, 2.2); k.dark(42, 2.2); k.door_lit(64, 2.2); k.dark(84, 2.2); k.pile('stall_em', 's', 48, 36.6); k.solid2('em_signs', 10, 24, 1.0, 1.0, 0, 3.0); k.spot('short_street', 48, 18, '짧은 거리')
    k.rm('e15b', '이름 없는 갈림길 · 돌아가는 쪽', 212, 50, 108, 40, 'box', 2, 15); k.link('p1415b', 'e14', [(186, 44), (206, 64), (218, 70)], 7.0)
    for x in (16, 44, 72, 96): k.door_lit(x, 2.2)
    k.dark(30, 2.2); k.dark(58, 2.2); k.pile('table_em', 's', 54, 38.6); k.spot('long_street', 54, 18, '긴 거리')
    k.o = (0, 0); k.disc('e16', (372, -18), 40.0, 'ember'); k.zones.append(dict(id='e16', name='삼킨 도시의 골목', areas=['e16'], packs=0)); k.link('p1516', 'e15', [(306, -28), (330, -18), (344, 0)], 8.0); k.link('p1516b', 'e15b', [(316, 70), (336, 60), (348, 42)], 8.0)
    k.door_lit(358, -14); k.door_lit(386, -14); k.dark(372, -16); k.spot('swallowed_arena', 372, 20, '삼킨 도시의 골목', r=26)
    return _end(k, 'rift_03_f3', '잿불 삼킨 균열 — 가장 큰 빛', EMBER, spawn)


# ================================================================ 울리는 균열
def _echo1(B):
    k = Echo(B, 94)
    k.rm('o1', '발자국이 돌아선 곳', 0, 0, 56, 44, 'torn'); k.exit('back', 'aqueduct_01', 11, 28, '물목으로', r=2.0, look='slope'); spawn = k.m(20, 24)
    k.glow(28, 6); k.pile('husks', 's', 34, 38); k.f('x0', 'stele', 38, 18, '돌아선 발자국', '봉인 쪽으로 간 발자국은 한 뼘 간격이고, 돌아온 발자국은 한 길 간격이다.', look='stele_ledger')
    k.rm('o2', '첫 떼', 74, -10, 74, 62, 'lean', 3, 14); k.link('h12', 'o1', [(50, 22), (82, 22)], 8.0)
    k.glow(37, 8); k.column(20, 32); k.column(54, 34); k.pile('eggs', 's', 38, 56); k.spot('first_swarm', 37, 28, '첫 떼')
    k.rm('o3', '갉아 놓은 도관', 164, 4, 120, 36, 'box', 3, 14); k.link('h23', 'o2', [(142, 22), (170, 22)], 8.0)
    for x in (18, 60, 102): k.glow(x, 2.0)
    for x in (30, 48, 74, 90): k.column(x, 22)
    k.pile('husks', 's', 40, 34.6); k.pile('husks', 's', 82, 34.6); k.spot('gnawed_conduit', 60, 14, '갉아 놓은 도관')
    k.rm('o4', '행상인의 짐', 196, 58, 50, 42, 'torn'); k.link('h34', 'o3', [(221, 36), (221, 64)], 7.0)
    k.solid2('ec_pack', 22, 14, 1.2, .9, 0, 1.0); k.spot('peddler_pack', 22, 17.4, '행상인의 짐'); k.rest(33, 24, '행상인의 짐'); k.glow(26, 6)
    k.rm('o5', '갈라지는 물결', 300, -22, 100, 84, 'lean', 4, 15); k.link('h35', 'o3', [(280, 22), (308, 22)], 9.0)
    k.glow(50, 10); k.glow(28, 50); k.column(34, 28); k.column(68, 30); k.column(50, 60)
    for x, y in ((40, 40), (52, 46), (64, 52), (30, 34)): k.put('ec_husks', k.at(x, y), 40)
    k.spot('parted_wave', 52, 38, '갈라지는 물결', r=16); k.rew('b0', 'elite_chest', 72, 58, '정예 무리')
    k.rm('o6', '메아리 번개 굴', 304, -118, 90, 70, 'torn', 3, 14); k.link('h56', 'o5', [(349, -16), (349, -54)], 8.0)
    k.glow(28, 10); k.glow(64, 12); k.column(24, 36); k.column(64, 40); k.pile('eggs', 'e', 80, 32); k.spot('thunder_den', 45, 34, '메아리 번개 굴'); k.exit('deeper', 'rift_04_f2', 45, 18, '흰 그림이 있는 굴로', r=2.0, look='descent')
    return _end(k, 'rift_04', '울리는 균열', ECHO, spawn)


def _echo2(B):
    k = Echo(B, 95)
    k.rm('o7', '창백한 이들의 벽', 0, 0, 108, 52, 'box', 2, 14); k.exit('back', 'rift_04', 10, 38, '번개 굴로', r=2.0, look='slope'); spawn = k.m(18, 32)
    for x in (22, 54, 86): k.solid2('ec_mural', x, 1.6, 7.4, 1.4, 0, 4.6)
    k.glow(38, 2.0); k.glow(70, 2.0); k.spot('pale_mural', 54, 6, '창백한 이들의 벽'); k.pile('husks', 's', 60, 50.6); k.column(34, 30); k.column(74, 30)
    k.rm('o8', '버려진 창의 숲', 124, -12, 86, 76, 'lean', 3, 15); k.link('h78', 'o7', [(104, 26), (132, 26)], 8.0)
    for x, y in ((22, 26), (40, 20), (58, 28), (30, 44), (50, 46), (66, 52), (42, 60)): k.solid2('ec_spears', x, y, 3.2, 1.2, 0, 2.4)
    k.glow(43, 8); k.spot('spear_wood', 43, 36, '버려진 창의 숲', r=14)
    k.rm('o9', '알집의 방', 228, -8, 78, 68, 'torn', 3, 14); k.link('h89', 'o8', [(204, 26), (236, 26)], 8.0)
    for x, y in ((18, 22), (34, 18), (52, 20), (62, 34), (52, 50), (34, 52), (18, 42), (38, 34)): k.solid2('ec_eggs', x, y, 2.6, 2.0, 0, 1.2)
    k.glow(40, 8); k.spot('egg_room', 40, 42, '알집의 방')
    k.rm('o10', '두 떼의 다툼', 220, -98, 94, 76, 'lean', 4, 15); k.link('h910', 'o9', [(267, -2), (267, -30)], 8.0)
    k.glow(48, 12); k.column(26, 38); k.column(66, 40); k.pile('spears_ec', 'w', 6, 36); k.spot('two_swarms', 48, 40, '두 떼의 다툼'); k.rew('b0', 'elite_chest', 60, 56, '정예 무리')
    k.rm('o11', '울림이 돌아오는 자리', 322, 4, 54, 48, 'torn'); k.link('h911', 'o9', [(300, 26), (330, 26)], 8.0)
    k.glow(27, 7); k.rest(15, 28, '울림이 돌아오는 자리'); k.spot('echo_place', 27, 20, '울림이 돌아오는 자리'); k.exit('deeper', 'rift_04_f4', 40, 30, '빈 고치 굴로', r=2.0, look='descent')
    k.rm('o12', '탐식 여왕벌', 330, -84, 62, 58, 'torn', 1, 12); k.link('h1012', 'o10', [(308, -60), (338, -56)], 7.0)
    k.glow(31, 9); k.pile('eggs', 'e', 54, 26); k.pile('eggs', 'w', 8, 34); k.rew('b1', 'named', 31, 34, '탐식 여왕벌', mobs=[['shardling', 'named', 'hold_queen'], ['shardling', ''], ['shardling', ''], ['shardling', ''], ['shardling', '']])
    return _end(k, 'rift_04_f2', '울리는 균열 — 흰 그림의 굴', ECHO, spawn)


def _echo3(B):
    k = Echo(B, 96)
    k.rm('o13', '세로 벌집', 0, 0, 60, 104, 'lean', 3, 14); k.exit('back', 'rift_04_f4', 28, 18, '빈 고치 굴로', r=2.0, look='slope'); spawn = k.m(30, 27)
    k.glow(16, 40); k.glow(42, 66); k.column(22, 56); k.column(40, 46); k.column(26, 82); k.pile('eggs', 'e', 52, 40); k.pile('eggs', 'w', 7, 66); k.spot('deep_hive', 30, 52, '세로 벌집')
    k.rm('o14', '번개가 잦은 비탈', 76, 54, 124, 54, 'box', 4, 15); k.link('h1314', 'o13', [(54, 80), (82, 80)], 8.0)
    for x in (18, 62, 106): k.glow(x, 2.0)
    for x, y in ((34, 20), (48, 36), (78, 20), (92, 36)): k.column(x, y)
    k.pile('husks', 's', 30, 52.6); k.pile('spears_ec', 's', 66, 52.6); k.pile('husks', 's', 98, 52.6); k.spot('storm_slope', 62, 28, '번개가 잦은 비탈'); k.rew('b0', 'elite_chest', 70, 42, '정예 무리')
    k.rm('o15', '봉인 앞 돌밭', 216, 42, 90, 74, 'lean', 3, 15); k.link('h1415', 'o14', [(196, 80), (224, 80)], 9.0)
    for i, (x, y) in enumerate(((20, 24), (36, 16), (54, 16), (70, 26), (30, 46), (60, 46))): k.solid2('ec_name', x, y, 2.0, 1.0, 0, 3.4); k.spot('name_stone_%d' % (i + 1), x, y + 2.8, '이름 돌')
    k.glow(45, 7); k.rest(45, 58, '봉인 앞 돌밭')
    k.o = (0, 0); k.disc('o16', (261, 22), 42.0, 'echo'); k.zones.append(dict(id='o16', name='군체의 둥근 벌집', areas=['o16'], packs=0)); k.link('h1516', 'o15', [(261, 50), (261, 14)], 9.0)
    k.solid2('ec_hive', 261, -52, 4.8, 4.8, 0, 6.0); k.spot('swarm_arena', 261, -20, '군체의 둥근 벌집', r=28)
    for x, y in ((228, -34), (294, -34), (232, 0), (290, 0)): k.put('ec_husks', k.at(x, y), x % 90)
    k.exit('seal_down', 'seal_01', 290, -14, '봉인 앞 비탈로', r=2.0, look='descent', need='q_m16d', say='떼가 틈을 메우고 있다', hint='떼의 우두머리를 물리쳐야 길이 드러난다')
    return _end(k, 'rift_04_f3', '울리는 균열 — 맨 바닥', ECHO, spawn)


# ================================================================ 봉인된 하강로
def _seal(B):
    k = Minster(B, 97); k.LOOK = 'seal'
    k.rm('v1', '문 앞 비탈', 0, 0, 152, 84, 'box'); k.exit('back', 'rift_04_f3', 76, 78, '균열 위로', r=2.0, look='slope'); spawn = k.m(76, 68)
    n = 0
    for r in range(8):                                                  # 누워 자는 오백예순아홉: 여섯씩, 가운데 길을 비우고 여덟 줄
        for c in range(14):
            x = 8 + c * 7.2 + (0 if c < 7 else 36); y = 9 + r * 8.6
            if n < 95 and x < 148: k.solid2('sl_sleep', x, y, 5.8, 1.9, 0, .5); n += 1
    k.spot('sleepers', 76, 40, '문 앞에서 자는 사람들', r=20)
    k.solid2('gl_streetlamp', 66, 22, 1.0, 1.0, 0, 4.0); k.solid2('gl_streetlamp', 86, 48, 1.0, 1.0, 0, 4.0)
    k.f('x0', 'stele', 84, 66, '잠든 이들의 셈판', '「오백예순아홉.」 그 밑에 날마다 한 줄. 줄은 수백 년째 같은 글씨다.', look='stele_ledger')
    k.o = (0, 0); k.disc('v2', (76, 74), 54.0, 'seal'); k.zones.append(dict(id='v2', name='봉인된 하강로', areas=['v2'], packs=0)); k.link('v12', 'v1', [(76, 6), (76, -26)], 16.0)
    c = (76, -80)
    k.put('sl_seal', k.at(*c), 0); k.pool(c[0], c[1], 7.0, .6)
    for i in range(8):
        a = 22.5 + i * 45
        if i in (5, 6): a += -8 if i == 5 else 8                        # 아래쪽 둘은 들어오는 길을 비켜 선다
        t = math.radians(a); d = 24.0
        x, y = c[0] + math.cos(t) * d, c[1] - math.sin(t) * d
        k.put('sl_cut' if i == 7 else 'sl_chain', k.at(x, y), a + 180); k.box(k.at(c[0] + math.cos(t) * 28.6, c[1] - math.sin(t) * 28.6), 2.8, 2.8, a, 3.4)
        if i == 7: k.spot('eighth_chain', c[0] + math.cos(t) * 21.5 + 1, c[1] - math.sin(t) * 21.5 + 4, '여덟째 사슬')
    for i, a in enumerate((0, 45, 90, 135, 180, 315)):
        t = math.radians(a); x, y = c[0] + math.cos(t) * 13, c[1] - math.sin(t) * 13
        k.solid2('sl_nail', x, y, 1.5, 1.5, 0, 3.0); k.spot('kingdom_nail_%d' % (i + 1), x, y + 2.4, '나라의 못')
    k.spot('seal_gate', c[0], c[1], '봉인된 하강로', r=8); k.spot('seal_arena', c[0], c[1] + 14, '봉인된 하강로', r=24); k.rest(76, -34, '봉인 앞 화로')
    return _end(k, 'seal_01', '봉인된 하강로', '울리는 균열의 맨 바닥. 문 앞 비탈에 사람들이 누워 자고, 여덟 사슬이 둥근 문을 잡고 있다.', spawn, 'rift', False)
