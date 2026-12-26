"""묻힌 외곽 도시의 던전 셋(12-24, 시트 06 던전_흐름 fort·aqueduct·shrine). 들머리는 glim_03·glim_06·glim_04.

  fort_01 외곽 요새: 짐이 다니는 궤도가 요새 한가운데를 뚫고 간다. 방은 모두 이 길에 붙어 있고, 길을 따라가면 아홉째 짐이 선 안마당이다.
  aqueduct_01 잠긴 수로: 물이 아래에서 위로 흐른다. 물길을 따라 도는 큰 고리 하나와, 아랫거리의 지붕이 물 위로 나온 방.
  shrine_01·02 꺼진 빛 교단 성소: 들어갈수록 등이 준다. 위층은 신을 벗고 심지를 거두는 곳, 아래층은 끈 등을 바치는 곳.
서로 다른 것: 요새는 곧고 쇠다 · 수로는 굽고 젖었다 · 성소는 천이 벽을 가리고 켜진 것이 거의 없다.
보스·사람·장면은 스토리·몬스터 스레드가 놓으므로 표식과 빈터만 둔다. 좌표·도우미는 deep_maps.Deep와 같다."""
from deep_maps import PILES
from minster_maps import Minster, q

PILES.update({
    'bunk': [('kp_bunk', -2.0, 1.0, 0, 1.4), ('kp_bunk', 2.4, 1.0, 0, 1.4)],
    'shields': [('kp_mirror', 0.0, 0.5, 0, 0)],
    'arms': [('weapon_rack', -1.4, 0.8, 0, 0.6), ('crate', 1.2, 0.9, 20, 0.5), ('crate', 2.3, 0.8, 50, 0.5)],
    'cargo': [('crate', -1.0, 0.9, 10, 0.5), ('crate', 0.1, 1.1, 40, 0.5), ('sacks', 1.6, 0.9, 0, 0.6), ('barrel', 2.7, 0.8, 0, 0.45)],
    'pipes': [('kp_pipes', 0.0, 0.5, 0, 0)],
    'jars': [('barrel', -0.8, 0.8, 0, 0.45), ('barrel', 0.4, 0.9, 30, 0.45), ('sacks', 1.7, 0.8, 0, 0.6)],
    'drape': [('kp_drape', 0.0, 0.4, 0, 0)],
    'shoes': [('gl_shoes', 0.0, 1.8, 0, 0)],
    'snuffed': [('gl_snuffed', 0.0, 1.4, 0, 1.4)],
    'kneel': [('ash_huddle', -1.0, 1.4, 180, 0.5), ('ash_huddle', 0.5, 1.8, 170, 0.5), ('ash_huddle', 1.8, 1.3, 190, 0.5)],
})


class Fort(Minster):
    LOOK = 'fort'

    def rails(self, x0, x1, y):
        for i in range(int((x1 - x0) / 6.0)): self.put('kp_rail', self.at(x0 + 3 + i * 6.0, y), 0)

    def rails_v(self, x, y0, y1):
        for i in range(int((y1 - y0) / 6.0)): self.put('kp_rail', self.at(x, y0 + 3 + i * 6.0), 90)

    def cargo(self, x, y, deg=0, empty=False): self.solid2('gl_wagon_empty' if empty else 'gl_wagon', x, y, 6.4, 2.9, deg, 2.2)


class Aqueduct(Minster):
    LOOK = 'aqueduct'

    def wet(self, *spots):
        for i, (x, y) in enumerate(spots): self.put('kp_shallow', self.at(x, y), i * 53 % 360)


class Shrine(Minster):
    LOOK = 'shrine'

    def last(self, x, y): self.solid2('kp_last', x, y, 1.1, 1.1, 0, 1.6); self.pool(x, y, 4.2, 0.8)      # 켜 둔 등 하나와 그 빛


def build(B): return [_fort(B), _aqueduct(B), _shrine_top(B), _shrine_low(B)]


# ================================================================ 외곽 요새
def _fort(B):
    k = Fort(B, 71)
    k.rm('f1', '통행 명부 앞', -20, 70, 48, 38, 'hall'); k.exit('back', 'glim_03', 24, 35.4, '요새 문밖으로', r=2.0, look='slope'); spawn = k.m(24, 25)
    k.solid2('gl_roll', 24, 9, 2.6, 1.2, 0, 1.2); k.spot('fort_roll', 24, 12.4, '통행 명부'); k.pile('arms', 'w', 1.2, 18); k.pile('cargo', 'e', 46.8, 18); k.solid2('gl_names', 10, 1.4, 5.2, .9, 0, 3.4); k.solid2('gl_names', 38, 1.4, 5.2, .9, 0, 3.4)
    k.rec('rec_0', 35, 26, '교대표', '「1조 자정, 2조 첫 짐, 3조 여섯째 짐, 4조 아홉째 짐.」 5조 칸에 「사람 없음. 1조가 다시 섬」. 그 줄이 끝까지 되풀이된다.')
    k.rm('f2', '첫 짐이 지나는 길', -34, 12, 114, 32, 'box', 3, 14); k.link('l12', 'f1', [(4, 74), (4, 40)], 8.0)
    k.rails(2, 112, 16); k.cargo(24, 16); k.cargo(86, 16); k.spot('first_wagon', 24, 20.4, '첫째 짐')
    for x in (12, 40, 68, 100): k.column(x, 6); k.column(x, 26)
    k.pile('cargo', 'n', 54, 1.0); k.pile('arms', 's', 54, 30.8)
    k.rm('f3', '짐 세는 마당', 90, -8, 78, 68, 'hall', 4, 15); k.link('l23', 'f2', [(76, 28), (96, 28)], 11.0)
    k.rails(6, 72, 36); k.cargo(22, 36); k.cargo(58, 36); k.cargo(30, 16, 24); k.solid2('gl_roll', 40, 24, 2.6, 1.2, 0, 1.2)
    k.pile('cargo', 'n', 20, 1.2); k.pile('cargo', 'n', 56, 1.2); k.pile('arms', 's', 60, 66.8); k.pile('cargo', 'w', 1.4, 54); k.spot('cargo_yard', 40, 46, '짐 세는 마당', r=16); k.rew('b0', 'elite_chest', 64, 54, '정예 무리')
    k.rm('f4', '수비대 숙소', -26, -62, 60, 50, 'hall', 3, 13); k.link('l24', 'f2', [(4, 16), (4, -18)], 7.0)
    for x in (12, 24, 36, 48): k.solid2('kp_bunk', x, 2.0, 2.6, 1.2, 0, 2.6)
    for x, y in ((14, 18), (24, 18), (36, 18), (46, 18), (14, 32), (46, 32)): k.solid2('kp_bunk', x, y, 2.6, 1.2, 0, 2.6)
    k.pile('arms', 'w', 1.2, 26); k.spot('barracks', 30, 26, '수비대 숙소'); k.f('x0', 'stele', 30, 40, '내기 표', '「아홉째 짐이 언제 오나.」 칸마다 이름이 걸렸는데 오늘 칸에는 아무도 걸지 않았다.', look='stele_ledger')
    k.rm('f5', '부엌', 104, 84, 40, 32, 'hall'); k.link('l35', 'f3', [(124, 56), (124, 88)], 7.0)
    k.solid2('kp_pots', 20, 2.0, 3.8, 1.4, 0, 1.6); k.pile('jars', 'e', 38.8, 16); k.pile('cargo', 'w', 1.2, 16); k.rest(12, 22, '부엌')
    k.rm('f6', '방패 닦는 회랑', 56, -66, 92, 26, 'box', 3, 13); k.link('l46', 'f4', [(30, -52), (60, -52)], 7.0)
    for x in (13, 35, 57, 79): k.pile('shields', 'n', x, 1.0)
    for x in (24, 46, 68): k.column(x, 13)
    k.spot('shield_hall', 46, 20, '방패 닦는 회랑')
    k.rm('f7', '수레 갈림목', 164, -88, 64, 60, 'hall', 3, 15); k.link('l67', 'f6', [(144, -53), (170, -53)], 7.0); k.link('l37', 'f3', [(160, 8), (182, 8), (182, -32)], 9.0)
    k.solid2('kp_lever', 32, 24, 1.6, 1.4, 0, 2.0); k.spot('switch_lever', 32, 27.6, '갈림목 손잡이'); k.rails(4, 28, 32); k.rails(36, 60, 32); k.cargo(50, 32); k.pile('cargo', 'n', 16, 1.2); k.pile('arms', 'n', 48, 1.2); k.column(12, 14); k.column(52, 14); k.column(12, 48); k.column(52, 48)
    k.rm('f8', '사슬 표본실', 250, -100, 46, 40, 'hall', 1, 12); k.link('l78', 'f7', [(224, -74), (256, -74)], 7.0)
    k.solid2('kp_sample', 23, 14, 2.8, 1.8, 0, 4.0); k.spot('chain_sample', 23, 18.4, '사슬 고리 표본'); k.pile('cargo', 'w', 1.2, 12); k.column(9, 30); k.column(37, 30); k.rew('b1', 'rune_altar', 23, 30, '룬 제단')
    k.rm('f9', '불 꺼진 감시로', 196, 20, 92, 24, 'box', 3, 13); k.link('l39', 'f3', [(164, 32), (200, 32)], 7.0)
    for x in (16, 46, 76): k.solid2('gl_signal', x, 3.4, 1.8, 1.8, 0, 5.0)
    k.pile('arms', 's', 30, 22.8); k.pile('arms', 's', 62, 22.8); k.spot('dark_watch', 46, 9, '감시로의 신호 등')
    k.rm('f10', '외성 난간', 232, -40, 104, 28, 'box', 3, 14); k.link('l710', 'f7', [(220, -40), (238, -28)], 7.0); k.link('l910', 'f9', [(272, 24), (272, -16)], 7.0)
    for x in (14, 40, 66, 92): k.column(x, 7)
    k.pile('arms', 'n', 27, 1.0); k.pile('cargo', 'n', 79, 1.0); k.solid2('gl_signal', 53, 4, 1.8, 1.8, 0, 5.0); k.spot('outer_rampart', 53, 14, '외성 난간')
    k.f('x1', 'stele', 53, 21, '난간의 겨눔 표', '도시의 등 이름이 전부 적혔다. 옆에 「적의 불」. 아래에 다른 글씨로 「우리 집 창도 저기 있음」.', look='stele_ledger')
    k.rm('f11', '아홉째 짐의 길', 342, -74, 34, 112, 'box', 3, 14); k.link('l1011', 'f10', [(332, -26), (348, -26)], 8.0)
    k.rails_v(17, 4, 108); k.cargo(17, 30, 90); k.cargo(17, 58, 90); k.cargo(17, 86, 90, True); k.spot('ninth_wagon', 22.4, 86, '아홉째 짐')
    for y in (14, 44, 72, 100): k.column(6, y); k.column(28, y)
    k.rm('f12', '교대표의 방', 278, 64, 50, 42, 'hall', 2, 13); k.link('l1112', 'f11', [(359, 34), (359, 84), (324, 84)], 7.0)
    k.solid2('gl_names', 14, 1.4, 5.2, .9, 0, 3.4); k.solid2('gl_names', 36, 1.4, 5.2, .9, 0, 3.4); k.solid2('gl_roll', 25, 12, 2.6, 1.2, 0, 1.2); k.spot('call_room', 25, 16, '교대표의 방'); k.pile('arms', 'w', 1.2, 26); k.rew('b2', 'named', 25, 30, '번호를 부르는 파수장', mobs=[['garrison_husk', 'named', 'hold_number'], ['garrison_husk', ''], ['garrison_husk', ''], ['garrison_husk', '']])
    k.link('l912', 'f12', [(283, 82), (262, 74), (258, 40)], 6.0)                      # 감시로로 도는 뒷길
    k.o = (0, 0); k.disc('f13', (359, 122), 37.0, 'fort'); k.zones.append(dict(id='f13', name='안마당', areas=['f13'], packs=0)); k.link('l1113', 'f11', [(359, -70), (359, -92)], 9.0); k.link('l813', 'f8', [(292, -84), (330, -108)], 6.0)
    for i, (x, y) in enumerate(((334, -136), (341, -146), (350, -152), (368, -152), (377, -146), (384, -136))): k.cargo(x, y, (60, 38, 14, -14, -38, -60)[i])
    k.solid2('gl_roll', 359, -146, 2.6, 1.2, 0, 1.2); k.spot('fort_arena', 359, -118, '안마당', r=24); k.spot('roll_blank', 359, -142.4, '명부의 빈칸')
    return _done(k, 'fort_01', '외곽 요새', '명부를 기다리는 요새. 짐이 다니던 궤도가 한가운데를 뚫고 지나가고, 아홉째 짐에서 길이 끊긴다.', spawn, 'garrison')


# ================================================================ 잠긴 수로
def _aqueduct(B):
    k = Aqueduct(B, 72)
    k.rm('w1', '수문 앞 계단', 0, 0, 46, 38, 'hall'); k.exit('back', 'glim_06', 23, 35.4, '수문 밖으로', r=2.0, look='slope'); spawn = k.m(23, 25)
    k.pile('pipes', 'n', 12, 1.0); k.pile('pipes', 'n', 34, 1.0); k.pile('jars', 'w', 1.2, 24); k.wet((23, 14))
    k.f('x0', 'stele', 23, 5.0, '물 높이 금 세 줄', '맨 위 「할아버지」, 가운데 「아버지」, 맨 아래 「나」. 물은 지금 셋 다 넘겼다.', look='stele_ledger')
    k.rm('w2', '얕은 물길', 58, 2, 104, 32, 'lean', 3, 14); k.link('u12', 'w1', [(42, 18), (66, 18)], 8.0)
    k.wet((18, 16), (36, 14), (54, 17), (72, 15), (90, 18)); k.pile('pipes', 'n', 34, 3.4); k.pile('pipes', 'n', 66, 3.4); k.column(26, 24); k.column(78, 23)
    k.rm('w3', '첫 수문', 176, -10, 58, 50, 'hall', 2, 14); k.link('u23', 'w2', [(154, 16), (180, 16)], 8.0)
    k.solid2('gl_sluice', 29, 2.4, 6.4, 1.8, 0, 4.4); k.spot('sluice_1', 29, 6.6, '첫 수문'); k.solid2('kp_valve', 48, 4.4, 2.8, 1.8, 0, 2.2); k.wet((29, 18), (18, 30)); k.column(12, 36); k.column(46, 36); k.pile('jars', 's', 34, 48.8)
    k.rm('w4', '파수 다섯의 자리', 184, 62, 42, 34, 'hall'); k.link('u34', 'w3', [(205, 36), (205, 66)], 7.0)
    k.solid2('kp_boots', 21, 2.0, 3.2, 1.0, 0, 1.6); k.spot('watch_five', 21, 5.4, '파수 다섯의 장화'); k.rest(30, 21, '파수 다섯의 자리'); k.pile('jars', 'w', 1.2, 18); k.dress(('gl_boat', 10, 26, 30, 1.2))
    k.o = (0, 0); k.disc('w5', (278, -18), 33.0, 'aqueduct'); k.zones.append(dict(id='w5', name='배수조', areas=['w5'], packs=3, gap=14)); k.link('u35', 'w3', [(228, 16), (250, 18)], 8.0)
    k.wet((278, 18), (266, 8), (290, 28), (268, 30), (290, 6)); k.spot('cistern', 278, 18, '배수조', r=18); k.column(262, -2); k.column(296, 36); k.column(260, 36); k.rew('b0', 'elite_chest', 296, 2, '정예 무리')
    k.rm('w6', '도관 다섯의 벽', 232, -78, 92, 34, 'box', 3, 13); k.link('u56', 'w5', [(278, -12), (278, -48)], 8.0)
    k.solid2('gl_conduits', 46, 1.6, 5.2, 1.6, 0, 6.0); k.pool(46, 5, 3.6, 0.8); k.spot('five_conduits', 46, 6.6, '빛 도관 다섯')
    for x in (14, 30, 62, 78): k.pile('pipes', 'n', x, 1.0)
    k.wet((24, 20), (66, 18))
    k.rm('w7', '거꾸로 떨어지는 물', 142, -124, 60, 80, 'lean', 3, 14); k.link('u67', 'w6', [(236, -60), (194, -60)], 8.0)
    for x, y in ((20, 24), (40, 40), (22, 58)): k.solid2('kp_upfall', x, y, 2.4, 2.4, 0, 6.0)
    k.wet((21, 26), (39, 42), (23, 59)); k.spot('upfall', 40, 45, '위로 떨어지는 물')
    k.rm('w8', '버섯 밭둑', 48, -104, 70, 46, 'lean', 2, 14); k.link('u78', 'w7', [(150, -80), (112, -80)], 8.0)
    for x, y in ((18, 14), (30, 13), (42, 14), (24, 28), (38, 29)): k.solid2('gl_mushbed', x, y, 5.2, 1.9, 0, .9)
    k.spot('mush_bank', 52, 22, '버섯 밭둑'); k.rew('n_glow_puff', 'named', 51, 28, '부푼 포자등', mobs=[['puff_lamp', 'named', 'glow_puff']]); k.pile('jars', 's', 52, 42)
    k.rm('w9', '잠긴 아랫거리', -66, -112, 90, 66, 'hall', 3, 15); k.link('u89', 'w8', [(54, -80), (18, -80)], 8.0)
    for x, y, d in ((20, 16, 10), (42, 13, -8), (66, 17, 20), (18, 42, -14), (46, 38, 6), (70, 44, -20)): k.solid2('kp_roof', x, y, 4.4, 3.6, d, 1.4)
    k.wet((20, 18), (42, 16), (66, 20), (18, 44), (46, 40), (70, 46), (32, 28), (56, 30)); k.spot('low_street', 56, 27, '잠긴 아랫거리', r=14)
    k.f('x1', 'stele', 33, 54, '문간의 이름표', '물 밖으로 문틀 윗부분만 나왔다. 이름표 넷 가운데 셋은 뒤집혀 있다. 나갔다는 표시다.', look='stele_ledger')
    k.rm('w10', '막힌 흐름목', -56, -22, 48, 44, 'lean', 1, 12); k.link('u910', 'w9', [(-32, -50), (-32, -14)], 7.0); k.link('u101', 'w10', [(-14, 4), (6, 16)], 6.0)
    k.rew('b1', 'named', 24, 20, '물길을 막고 앉은 짐승', mobs=[['rust_mother', 'named', 'rust_mother']]); k.wet((24, 22)); k.pile('pipes', 'w', 3.0, 22)
    k.rm('w12', '휘어진 도관 굴', 150, -176, 88, 28, 'lean', 2, 13); k.link('u712', 'w7', [(174, -118), (174, -154)], 7.0); k.pile('pipes', 'n', 30, 3.0); k.pile('pipes', 'n', 58, 3.0); k.column(44, 17)
    k.rm('w11', '가장 아래 물목', 256, -196, 78, 76, 'hall', 4, 15); k.link('u1211', 'w12', [(230, -160), (262, -158)], 7.0); k.link('u611', 'w6', [(296, -74), (296, -124)], 8.0)
    k.exit('echo_down', 'rift_04', 54, 40, '물 빠진 바닥 틈', r=2.0, look='descent', need='q_m16d', say='바닥까지 물이 차 있다', hint='삼켜진 등불들의 일을 마치면 물이 빠진다')
    k.wet((39, 38), (24, 26), (54, 28), (26, 52), (52, 54)); k.solid2('kp_upfall', 39, 30, 2.4, 2.4, 0, 6.0); k.spot('lowest_gate', 39, 40, '가장 아래 물목', r=14)
    for x, y in ((12, 16), (66, 16), (12, 60), (66, 60)): k.column(x, y)
    k.o = (0, 0); k.disc('w13', (386, 158), 37.0, 'aqueduct'); k.zones.append(dict(id='w13', name='포식자의 도관', areas=['w13'], packs=0)); k.link('u1113', 'w11', [(330, -158), (356, -158)], 9.0)
    k.solid2('gl_conduits', 386, -190, 5.2, 1.6, 0, 6.0); k.solid2('gl_conduits', 408, -182, 5.2, 1.6, -40, 6.0); k.solid2('gl_conduits', 364, -182, 5.2, 1.6, 40, 6.0); k.pool(386, -186, 3.6, 0.8)
    k.wet((386, -158), (374, -148), (398, -148), (376, -170), (398, -168)); k.spot('devourer_arena', 386, -156, '포식자의 도관', r=24)
    return _done(k, 'aqueduct_01', '잠긴 수로', '도시의 빛과 물이 함께 오르던 길. 물이 아래에서 위로 흐르고, 잠긴 거리의 지붕만 물 위로 나와 있다.', spawn, 'sunken')


# ================================================================ 교단 성소
def _shrine_top(B):
    k = Shrine(B, 73)
    k.rm('s1', '신발 벗는 문간', 0, 0, 48, 38, 'hall'); k.exit('back', 'glim_04', 24, 35.4, '성소 밖으로', r=2.0, look='slope'); spawn = k.m(24, 25)
    for x in (9, 19, 29, 39): k.put('gl_shoes', k.at(x, 9), 0); k.put('gl_shoes', k.at(x, 14), 0)
    k.pile('drape', 'n', 12, 1.0); k.pile('drape', 'n', 36, 1.0); k.last(24, 4); k.spot('shoe_hall', 24, 17.6, '벗어 둔 신발')
    k.rm('s2', '두 등의 방', 66, -8, 62, 52, 'hall', 2, 14); k.link('v12', 's1', [(44, 18), (72, 18)], 8.0)
    k.last(18, 22); k.last(44, 22); k.spot('two_lamps', 31, 28, '두 등의 방'); k.pile('drape', 'n', 16, 1.0); k.pile('drape', 'n', 46, 1.0); k.pile('kneel', 's', 20, 50.6); k.column(31, 12); k.column(31, 40)
    k.rm('s3', '모은 심지의 벽', 146, 2, 92, 30, 'box', 2, 13); k.link('v23', 's2', [(122, 17), (150, 17)], 8.0)
    for x in (12, 29, 46, 63, 80): k.solid2('kp_wicks', x, 1.4, 5.0, .9, 0, 3.2)
    k.last(38, 14); k.rest(70, 21, '모은 심지의 벽'); k.spot('wick_wall', 46, 5.6, '모은 심지의 벽'); k.pile('snuffed', 's', 22, 28.8); k.pile('snuffed', 's', 70, 28.8)
    k.f('x0', 'stele', 62, 20, '빈 못', '심지마다 마을 이름이 달렸다. 빈 못 하나에 새 이름표가 먼저 걸려 있다. 「잿불 야영지」.', look='stele_ledger')
    k.rm('s4', '기도하는 층계', 252, -30, 42, 92, 'box', 3, 13); k.link('v34', 's3', [(234, 17), (256, 17)], 8.0)
    for y in (14, 36, 58): k.last(21, y)
    for x, y in ((9, 26), (33, 26), (9, 48), (33, 48), (9, 70), (33, 70)): k.column(x, y)
    k.pile('kneel', 'w', 1.2, 37); k.pile('kneel', 'e', 40.8, 37); k.pile('kneel', 'w', 1.2, 60); k.pile('drape', 'n', 21, 1.0)
    k.exit('deeper', 'shrine_02', 21, 88.4, '성소 아래층으로', r=1.9, look='slope', keep=True, arrive=q(21, 20))
    k.rm('s5', '불 안 켜는 침소', 160, -66, 46, 38, 'hall'); k.link('v35', 's3', [(183, 6), (183, -34)], 7.0); k.link('v45', 's5', [(202, -46), (262, -46), (268, -24)], 6.0)
    k.solid2('kp_pallet', 13, 9, 4.6, 2.4, 0, .4); k.solid2('kp_pallet', 33, 9, 4.6, 2.4, 0, .4); k.solid2('kp_pallet', 13, 20, 4.6, 2.4, 0, .4); k.spot('dark_beds', 23, 15, '불 안 켜는 침소')
    k.rm('s6', '짐승 먹이는 우리', 62, -86, 70, 62, 'dug', 3, 15); k.link('v26', 's2', [(97, -4), (97, -32)], 7.0); k.link('v56', 's6', [(126, -52), (166, -50)], 6.0)
    for x, y in ((24, 22), (46, 24), (34, 42)): k.solid2('kp_basin', x, y, 2.4, 2.4, 0, .5); k.pool(x, y, 2.8, 0.6)
    k.spot('feeding_pen', 35, 31, '짐승 먹이는 우리'); k.rew('b0', 'elite_chest', 50, 40, '정예 무리')
    return _done(k, 'shrine_01', '꺼진 빛 교단 성소', '신을 벗고 들어가는 집. 교단은 마을마다 불을 끄고 그 심지를 가져와 벽에 건다.', spawn, 'abbey')


def _shrine_low(B):
    k = Shrine(B, 74)
    k.rm('h1', '층계 밑', 0, 0, 44, 36, 'hall'); k.gateway('back', 'shrine_01', 21, 3.0, '성소 위층으로', q(273, 51)); spawn = k.m(21, 20)
    k.pile('kneel', 'w', 1.2, 22); k.pile('drape', 's', 22, 34.8)
    k.rm('h7', '그림자 사제의 방', 66, -12, 64, 58, 'hall', 3, 14); k.link('z17', 'h1', [(40, 18), (72, 18)], 8.0)
    for x in (13, 32, 51): k.pile('drape', 'n', x, 1.0)
    k.last(16, 30); k.last(48, 40); k.column(32, 18); k.column(20, 44); k.column(46, 22); k.spot('shade_room', 32, 32, '그림자 사제의 방')
    k.rm('h8', '창살 없는 감방', 70, 66, 60, 46, 'hall', 2, 13); k.link('z78', 'h7', [(98, 42), (98, 70)], 7.0)
    for x in (10, 23, 37, 50): k.solid2('kp_cell', x, 2.6, 4.8, 2.4, 0, 2.6)
    k.spot('lamp_cells', 30, 9, '등을 가둔 칸'); k.pile('snuffed', 'w', 1.2, 26); k.rew('b0', 'elite_chest', 44, 30, '정예 무리')
    k.rm('h9', '도관도를 그린 방', 150, -78, 56, 48, 'hall', 1, 12); k.link('z79', 'h7', [(112, -8), (112, -52), (156, -52)], 7.0)
    for x in (12, 28, 44): k.solid2('kp_chart', x, 1.6, 5.0, 1.0, 0, 3.4)
    k.last(28, 22); k.spot('conduit_chart', 28, 6.4, '도관도'); k.rest(42, 32, '도관도를 그린 방')
    k.f('x0', 'stele', 14, 28, '나란히 적은 때', '왼쪽 줄은 「위에서 불이 켜진 날」, 오른쪽 줄은 「아래가 어두워진 날」. 두 줄의 날짜가 하나도 어긋나지 않는다.', look='stele_ledger')
    k.rm('h10', '침묵의 열주', 150, 4, 116, 36, 'box', 4, 14); k.link('z710', 'h7', [(126, 22), (156, 22)], 8.0)
    for x in (12, 26, 40, 54, 68, 82, 96): k.column(x, 10); k.column(x, 26)
    k.last(8, 18); k.last(54, 18); k.last(106, 18); k.pile('kneel', 'n', 33, 1.0); k.pile('kneel', 's', 75, 34.8); k.spot('silent_columns', 58, 22.5, '침묵의 열주')
    k.rm('h11', '거꾸로 묻힌 탑', 162, 60, 60, 70, 'dug', 2, 14); k.link('z1011', 'h10', [(192, 36), (192, 68)], 7.0); k.link('z811', 'h11', [(126, 90), (168, 92)], 6.0)
    k.solid2('kp_tower', 30, 28, 4.6, 4.6, 0, 7.0); k.spot('buried_tower', 30, 35, '거꾸로 묻힌 탑'); k.rew('b1', 'rune_altar', 30, 48, '룬 제단')
    k.rm('h12', '마지막 등의 방', 290, -28, 82, 76, 'hall', 3, 16); k.link('z1012', 'h10', [(262, 22), (296, 22)], 9.0); k.link('z912', 'h9', [(202, -54), (312, -54), (312, -22)], 6.0)
    for x, y in ((20, 24), (62, 24), (14, 42), (68, 42), (28, 58), (54, 58)): k.last(x, y)
    k.pile('drape', 'n', 24, 1.0); k.pile('drape', 'n', 58, 1.0); k.pile('kneel', 's', 41, 74.8); k.spot('last_lamps', 41, 40, '마지막 등의 방', r=16)
    k.o = (0, 0); k.disc('h13', (331, 98), 34.0, 'shrine'); k.zones.append(dict(id='h13', name='사제장의 성소', areas=['h13'], packs=0)); k.link('z1213', 'h12', [(331, -24), (331, -70)], 9.0)
    for x, y in ((311, -108), (351, -108), (314, -84), (348, -84)): k.last(x, y)
    k.solid2('gl_snuffed', 331, -126, 3.6, 2.0, 0, 1.2); k.spot('shrine_arena', 331, -98, '사제장의 성소', r=24); k.spot('high_wick', 331, -122, '사제장의 심지')
    return _done(k, 'shrine_02', '꺼진 빛 교단 성소 — 아래층', '끈 등을 바치는 층. 들어갈수록 켜진 등이 준다.', spawn, 'abbey')


def _done(k, id, name, about, spawn, faction):
    d = k.done(id, name, '지하', about, faction, '', spawn)
    d['_note'] = 'build_maps.py(outer_maps.py)로 만든 파일'; d.pop('law', None)
    return d
