"""기관 홀의 던전 셋(12-24, 시트 06 던전_흐름 foundry·cistern·tomb). 들머리는 cog_03·cog_05·cog_06.

  foundry_01 거상 공장: 만드는 차례대로 방이 이어진다. 손 → 쇳물 → 손의 밭 → 용광로 → 팔 → 거푸집 → 어깨 → 고리 → 다 만든 손 마흔하나 → 거상.
  cistern_01 얼음 갇힌 저수조: 물이 지나던 차례대로 얼었다. 큰 고리를 한 바퀴 돌아 들어온 갱도 곁으로 되돌아오고, 그 바닥에 군주가 있다.
  tomb_01 무너진 왕실 묘역: 백성의 관이 하던 일대로 모여 있다. 바깥이 빵집과 밭, 안이 병사, 가장 낮은 데가 왕.
서로 다른 것: 공장은 곧고 넓고 크다(방마다 거상의 몸 하나) · 저수조는 둥글고 희고 물 위다 · 묘역은 벽이 모두 관이고 방이 네모지다.
보스·사람·장면은 스토리·몬스터 스레드가 놓으므로 표식과 빈터만 둔다. 좌표·도우미는 deep_maps.Deep와 같다."""
from deep_maps import PILES
from minster_maps import Minster
from outer_maps import _done

PILES.update({
    'junk': [('cg_parts', 0.0, 1.6, 0, 1.8)],
    'arms5': [('cg_arm', -1.6, 1.2, 0, 1.0), ('cg_arm', 1.8, 1.2, 20, 1.0)],
    'finger': [('cg_finger', 0.0, 1.6, 0, 0)],
    'molds': [('fy_mold', -1.4, 1.2, 0, 1.2), ('fy_mold', 1.6, 1.2, 0, 1.2)],
    'icepipe': [('cg_frostpipe', 0.0, 1.0, 0, 0)],
    'coffins': [('tb_coffin', -1.6, 1.1, 0, 1.0), ('tb_coffin', 1.6, 1.1, 0, 1.0)],
    'opened': [('tb_open', 0.0, 1.4, 0, 1.2)],
    'spears': [('weapon_rack', -1.0, 0.8, 0, 0.6), ('weapon_rack', 1.2, 0.8, 0, 0.6)],
})


class Foundry(Minster):
    LOOK = 'foundry'

    def channel(self, x0, x1, y):                                     # 쇳물 길: 굳은 홈. 밟고 건넌다. 빛은 금이 간 자리에서만
        for i in range(int((x1 - x0) / 4.0)): self.put('fy_channel', self.at(x0 + 2 + i * 4.0, y), 0)
        for x in range(int(x0) + 6, int(x1), 12): self.pool(x, y, 2.6, .7)

    def hand(self, x, y, deg=0): self.solid2('fy_hand', x, y, 3.0, 2.8, deg, 3.0)


class Cistern(Minster):
    LOOK = 'cistern'

    def ice(self, *spots):
        for i, (x, y) in enumerate(spots): self.put('cs_ice', self.at(x, y), i * 53 % 360)

    def plug(self, n, x, y, name=None): self.solid2('cs_plug', x, y, 2.4, 2.4, 0, 1.3); self.spot('plug_%d' % n, x, y + 2.6, name or '물마개')


class Tomb(Minster):
    LOOK = 'tomb'

    def rows(self, xs, ys, skip=(), opened=()):                       # 관이 줄을 맞춰 눕는다
        for y in ys:
            for x in xs:
                if (x, y) not in skip: self.solid2('tb_open' if (x, y) in opened else 'tb_coffin', x, y, 2.5, 1.3, 0, 1.0)


def build(B): return [_foundry(B), _cistern(B), _tomb(B)]


# ================================================================ 거상 공장
def _foundry(B):
    k = Foundry(B, 81)
    k.rm('y1', '부품 적재 문', 0, 0, 50, 42, 'hall'); k.exit('back', 'cog_03', 25, 39.0, '공장 문밖으로', r=2.0, look='slope'); spawn = k.m(25, 28)
    k.solid2('cg_belt', 14, 10, 8.2, 2.2, 0, .9); k.solid2('cg_belt', 36, 10, 8.2, 2.2, 0, .9); k.pile('junk', 'w', 1.2, 22); k.pile('arms5', 'n', 25, 1.2); k.pile('junk', 'e', 48.8, 24)
    k.f('x0', 'stele', 34, 22, '들어온 부품의 셈', '「왼손 엄지 마흔하나. 오른손 엄지 마흔하나.」 마지막 줄 「쓸 데를 적지 않고 옴」.', look='stele_ledger')
    k.rm('y2', '첫 번째 손', 70, -8, 62, 56, 'hall', 2, 14); k.link('f12', 'y1', [(46, 20), (76, 20)], 9.0)
    k.hand(31, 24); k.spot('first_hand', 31, 29.6, '첫 번째 손'); k.solid2('fy_board', 14, 14, 2.4, .9, 0, 2.8); k.spot('command_board', 14, 17, '명령판'); k.pile('arms5', 'n', 31, 1.2); k.pile('junk', 'e', 60.6, 40); k.column(12, 42); k.column(50, 14)
    k.rm('y3', '쇳물 길', 152, 2, 108, 34, 'box', 3, 14); k.link('f23', 'y2', [(128, 20), (156, 20)], 9.0)
    k.channel(4, 104, 17); k.spot('metal_way', 54, 22, '쇳물 길')
    for x in (16, 42, 68, 94): k.column(x, 6); k.column(x, 28)
    k.pile('junk', 'n', 55, 1.2); k.pile('finger', 's', 29, 32.8); k.pile('junk', 's', 81, 32.8)
    k.rm('y4', '손금 읽는 방', 186, 62, 48, 40, 'hall', 1, 12); k.link('f34', 'y3', [(210, 32), (210, 66)], 8.0)
    k.solid2('fy_palm', 24, 2.2, 4.6, 1.2, 0, 5.0); k.spot('palm_wall', 24, 6, '손금 벽'); k.pile('arms5', 'e', 46.8, 20); k.column(10, 28); k.column(38, 28); k.rew('b0', 'rune_altar', 24, 27, '룬 제단')
    k.rm('y5', '마지막 조의 쉼터', 100, 70, 52, 38, 'hall'); k.link('f45', 'y4', [(190, 84), (148, 88)], 7.0); k.link('f25', 'y2', [(112, 44), (118, 74)], 6.0)
    k.solid2('fy_bowls', 22, 14, 5.4, 1.4, 0, .9); k.spot('last_crew', 22, 17.6, '마지막 조의 상'); k.solid2('kp_bunk', 40, 2.0, 2.6, 1.2, 0, 2.6); k.solid2('kp_bunk', 34, 2.0, 2.6, 1.2, 0, 2.6); k.rest(37, 24, '마지막 조의 쉼터'); k.pile('junk', 'w', 1.2, 26)
    k.rm('y6', '크고 작은 손의 밭', 282, -20, 92, 78, 'hall', 4, 15); k.link('f36', 'y3', [(256, 19), (288, 19)], 10.0)
    for x, y, d in ((20, 20, 10), (46, 16, -8), (72, 22, 16), (24, 54, -20), (50, 48, 6), (74, 56, -10)): k.hand(x, y, d)
    k.spot('hand_field', 48, 34, '손의 밭', r=16); k.pile('finger', 'n', 34, 1.2); k.pile('junk', 's', 40, 76.6); k.pile('junk', 'e', 90.6, 40); k.rew('b1', 'elite_chest', 62, 66, '정예 무리')
    k.rm('y7', '불 없는 용광로', 288, -116, 86, 74, 'hall', 3, 15); k.link('f67', 'y6', [(328, -16), (328, -48)], 9.0)
    k.solid2('fy_furnace', 43, 24, 6.4, 6.0, 0, 6.0); k.pool(43, 29.5, 3.4, .8); k.spot('cold_furnace', 43, 32, '불 없는 용광로'); k.channel(8, 32, 42); k.channel(54, 78, 42)
    for x, y in ((14, 14), (72, 14), (14, 60), (72, 60)): k.column(x, y)
    k.pile('junk', 'n', 24, 1.2); k.pile('junk', 'n', 62, 1.2); k.pile('arms5', 's', 43, 72.8)
    k.exit('ember_down', 'rift_03', 66, 52, '용광로 밑 자줏빛 틈', r=2.0, look='descent', need='q_m16c', say='밑에서 자줏빛 불이 등불의 불꽃을 끌어내린다', hint='결정 균열의 일을 마쳐야 내려갈 수 있다')
    k.f('x1', 'stele', 28, 50, '불을 끈 사람', '「불을 껐다. 그래도 손은 움직인다.」 밑에 손바닥 자국 하나.', look='stele_ledger')
    k.rm('y8', '매달린 팔들', 172, -104, 94, 48, 'box', 3, 14); k.link('f78', 'y7', [(292, -80), (260, -80)], 9.0)
    for x, y in ((14, 14), (32, 22), (50, 13), (68, 23), (84, 14), (22, 36), (58, 36)): k.solid2('fy_hung', x, y, 1.5, 1.5, 0, 5.0)
    k.spot('hung_arms', 42, 30, '매달린 팔들'); k.pile('junk', 'n', 41, 1.2); k.pile('finger', 's', 76, 46.8)
    k.rm('y9', '거푸집 묘지', 66, -112, 86, 64, 'hall', 3, 14); k.link('f89', 'y8', [(176, -80), (146, -80)], 8.0)
    for y in (12, 26, 46):
        for x in (14, 25, 36, 50, 61, 72): k.solid2('fy_mold', x, y, 2.0, 2.8, 0, 2.6)
    k.spot('mold_yard', 43, 36, '거푸집 묘지'); k.pile('junk', 's', 43, 62.6); k.rew('b2', 'elite_chest', 72, 55, '정예 무리')
    k.rm('y10', '돌아가는 어깨', -34, -112, 78, 68, 'hall', 3, 15); k.link('f910', 'y9', [(70, -80), (40, -80)], 8.0); k.link('f110', 'y10', [(5, -48), (5, -14), (20, 4)], 6.0); k.go('y10'); k.bolt('shoulder_bolt', 39, 82, 90, 6.0, '부품 되돌림 문', '안쪽에서 빗장이 걸려 있다', (39, 70)); k.go('y10')
    k.solid2('fy_shoulder', 39, 26, 5.6, 2.8, 0, 5.4); k.spot('great_shoulder', 39, 31.4, '돌아가는 어깨'); k.pile('arms5', 'n', 20, 1.2); k.pile('arms5', 'n', 58, 1.2); k.pile('junk', 'w', 1.2, 40); k.pile('finger', 's', 54, 66.6); k.column(16, 16); k.column(62, 16); k.column(16, 54); k.column(62, 54)
    k.rm('y11', '사슬 고리 아홉', -28, -186, 122, 42, 'box', 3, 14); k.link('f1011', 'y10', [(10, -108), (10, -148)], 8.0)
    for i in range(9): k.solid2('cg_frame', 9 + i * 13, 5, 6.2, 2.2, 0, 6.0)
    k.solid2('cg_reason', 61, 20, 3.0, .9, 0, 2.6); k.spot('nine_links', 61, 23.4, '사슬 고리 아홉'); k.pile('junk', 's', 30, 40.8); k.pile('junk', 's', 92, 40.8)
    k.rm('y12', '마흔한 개의 손', 116, -196, 132, 60, 'box', 4, 15); k.link('f1112', 'y11', [(90, -166), (120, -166)], 9.0); k.link('f812', 'y8', [(216, -100), (216, -140)], 7.0)
    for y in (12, 30, 48):
        for x in range(12, 126, 12): k.column(x, y)
    k.spot('forty_one', 66, 39, '마흔한 개의 손'); k.rew('b3', 'named', 102, 21, '명령을 기다리는 기관', mobs=[['warden', 'named', 'post_order'], ['drone', ''], ['drone', ''], ['resonator', '']])
    k.o = (0, 0); k.disc('y13', (300, 166), 40.0, 'foundry'); k.zones.append(dict(id='y13', name='거상의 바닥', areas=['y13'], packs=0)); k.link('f1213', 'y12', [(244, -166), (268, -166)], 10.0)
    for x, y, d in ((274, -190, 40), (326, -190, -40), (270, -142, 140), (330, -142, -140)): k.solid2('fy_board', x, y, 2.4, .9, d, 2.8)
    for a, b, y in ((276, 292, -166), (308, 324, -166)): k.channel(a, b, y)
    k.spot('colossus_arena', 300, -166, '거상의 바닥', r=26); k.spot('colossus_seat', 300, -194, '거상이 누운 자리')
    return _done(k, 'foundry_01', '거상 공장', '만드는 차례대로 방이 이어진 공장. 손과 팔과 어깨가 따로 만들어져 마지막 방으로 간다.', spawn, 'vault')


# ================================================================ 얼음 갇힌 저수조
def _cistern(B):
    k = Cistern(B, 82)
    k.rm('c1', '성에 낀 갱도', 0, 0, 62, 30, 'lean'); k.exit('back', 'cog_05', 9, 16, '저수조 밖으로', r=2.0, look='slope'); spawn = k.m(18, 16)
    k.pile('icepipe', 'n', 24, 3.4); k.pile('icepipe', 'n', 44, 3.4); k.ice((32, 18), (48, 17)); k.f('x0', 'stele', 34, 7.0, '식힘 당번표', '당번 셋 가운데 둘은 「들어감」, 하나는 「들어감. 아이와 함께」.', look='stele_ledger')
    k.rm('c2', '첫 물마개', 84, -12, 58, 52, 'hall', 2, 13); k.link('i12', 'c1', [(58, 15), (90, 15)], 8.0)
    k.plug(1, 29, 22, '첫 물마개'); k.ice((29, 32), (18, 22), (40, 24)); k.pile('icepipe', 'n', 29, 1.0); k.column(12, 40); k.column(46, 40); k.pile('jars', 'e', 56.8, 16)
    k.rm('c3', '미끄러운 물길', 164, 0, 104, 30, 'lean', 3, 14); k.link('i23', 'c2', [(138, 14), (170, 14)], 8.0)
    k.ice((14, 15), (30, 16), (46, 14), (62, 16), (78, 15), (92, 16)); k.pile('icepipe', 'n', 36, 3.2); k.pile('icepipe', 'n', 68, 3.2); k.spot('ice_way', 54, 20, '미끄러운 물길')
    k.rm('c4', '두 가지 키의 벽', 190, 54, 48, 40, 'hall'); k.link('i34', 'c3', [(214, 26), (214, 58)], 7.0)
    k.solid2('cs_growth', 24, 1.8, 4.8, .9, 0, 4.6); k.spot('growth_wall', 24, 5.4, '두 가지 키의 벽'); k.rest(35, 24, '두 가지 키의 벽'); k.spot('silent_child', 13, 20, '두 가지 키의 벽'); k.pile('jars', 'w', 1.2, 28)
    k.rm('c5', '얼음 뗏목 물', 290, -28, 92, 80, 'lean', 3, 15); k.link('i35', 'c3', [(262, 14), (300, 12)], 8.0)
    k.ice((20, 40), (36, 26), (46, 46), (60, 32), (70, 50), (52, 62), (32, 58))
    for x, y, d in ((26, 30, 10), (45, 18, 60), (62, 42, 130), (38, 50, 200), (72, 30, 280), (56, 56, 40), (24, 54, 90)): k.put('cs_raft', k.at(x, y), d)
    k.spot('raft_water', 46, 38, '얼음 뗏목 물', r=16); k.plug(2, 16, 26); k.rew('b0', 'elite_chest', 70, 60, '정예 무리')
    k.rm('c6', '깨어난 거인의 손', 402, -20, 60, 56, 'dug', 2, 13); k.link('i56', 'c5', [(378, 12), (408, 10)], 7.0)
    k.solid2('cs_hand', 30, 24, 3.6, 3.2, 0, 4.0); k.spot('giant_hand', 30, 30, '깨어난 거인의 손'); k.ice((18, 36), (42, 38)); k.rew('b1', 'rune_altar', 42, 42, '룬 제단')
    k.rm('c7', '식힘 책임의 방', 302, 76, 50, 42, 'hall', 1, 12); k.link('i57', 'c5', [(330, 46), (328, 80)], 7.0); k.link('i47', 'c4', [(234, 78), (306, 94)], 6.0)
    k.solid2('cs_plates', 25, 2.4, 3.2, 1.2, 0, 2.2); k.spot('cold_ledger', 25, 6, '식힘 책임의 쇠 장'); k.pile('icepipe', 'w', 1.2, 24); k.column(10, 32); k.column(40, 32)
    k.rm('c8', '물마개 여섯의 홀', 270, -136, 98, 82, 'hall', 4, 15); k.link('i58', 'c5', [(330, -20), (326, -60)], 8.0)
    for n, (x, y) in enumerate(((22, 20), (49, 16), (76, 20), (22, 56), (49, 62), (76, 56))): k.plug(n + 3, x, y)
    k.ice((36, 28), (62, 28), (36, 48), (62, 48), (49, 38)); k.column(34, 40); k.column(64, 40); k.pile('icepipe', 'n', 36, 1.0); k.pile('icepipe', 'n', 62, 1.0); k.spot('six_plugs', 49, 44, '물마개 여섯의 홀', r=16)
    k.rm('c9', '언 물기둥 숲', 162, -126, 88, 66, 'lean', 3, 14); k.link('i89', 'c8', [(274, -96), (242, -94)], 8.0)
    for x, y in ((18, 22), (32, 34), (44, 20), (56, 38), (68, 24), (26, 46), (46, 50), (70, 46)): k.column(x, y)
    k.ice((38, 28), (62, 30), (36, 42), (58, 48)); k.spot('ice_forest', 44, 34, '언 물기둥 숲'); k.rew('n_cis_frost', 'named', 44, 33, '서리 등', mobs=[['frost_lamp', 'named', 'cis_frost']])
    k.rm('c10', '배수 미끄럼길', 46, -112, 100, 30, 'lean', 2, 13); k.link('i910', 'c9', [(170, -94), (138, -96)], 7.0)
    k.ice((14, 16), (28, 14), (42, 16), (56, 14), (70, 16), (84, 15)); k.pile('icepipe', 'n', 34, 3.2); k.pile('icepipe', 'n', 66, 3.2); k.spot('drain_slide', 50, 20, '배수 미끄럼길')
    k.rm('c11', '스물셋의 벽', -64, -126, 88, 66, 'hall', 3, 15); k.link('i1011', 'c10', [(52, -98), (18, -98)], 8.0)
    k.solid2('cs_wall23', 44, 2.6, 14.0, 2.6, 0, 5.8); k.spot('wall_23', 44, 8, '스물셋의 벽', r=6); k.column(16, 20); k.column(72, 20); k.column(16, 50); k.column(72, 50); k.ice((44, 26), (30, 38), (58, 40)); k.pile('jars', 'w', 1.2, 36)
    k.f('x1', 'stele', 60, 14, '얼음에 댄 손', '얼음 바깥쪽에 손자국이 스물셋 있다. 모두 같은 사람의 손이다.', look='stele_ledger')
    k.rm('c12', '단지기의 우물', -72, -34, 50, 48, 'dug', 1, 12); k.link('i1112', 'c11', [(-44, -64), (-46, -28)], 7.0); k.link('i121', 'c12', [(-28, 2), (-10, 14), (8, 14)], 6.0); k.go('c12'); k.bolt('well_bolt', 53, 42, -33, 6.0, '배수로 문', '안쪽에서 얼음이 괴어 있다', (45, 37)); k.go('c12')
    k.solid2('cs_well', 25, 16, 3.0, 2.8, 0, 2.4); k.spot('jar_well', 25, 20.4, '단지기의 우물'); k.ice((34, 28)); k.rew('b2', 'named', 24, 31, '얼음 낚는 자', mobs=[['raider', 'named', 'cis_angler']])
    k.o = (0, 0); k.disc('c13', (-20, 206), 40.0, 'cistern'); k.zones.append(dict(id='c13', name='얼음 군주의 저수조', areas=['c13'], packs=0)); k.link('i1113', 'c11', [(-6, -122), (-14, -172)], 9.0)
    k.ice((-20, -206), (-36, -196), (-6, -194), (-32, -220), (-8, -220)); k.plug(9, -46, -206); k.plug(10, 6, -206); k.spot('ice_lord_arena', -20, -204, '얼음 군주의 저수조', r=26); k.spot('ice_crack', -20, -218, '바닥의 금')
    return _done(k, 'cistern_01', '얼음 갇힌 저수조', '기관을 식히던 물이 사람째 얼어 있다. 물이 지나던 차례대로 방이 이어지고, 끝은 들어온 갱도 곁이다.', spawn, 'sunken')


# ================================================================ 왕실 묘역
def _tomb(B):
    k = Tomb(B, 83)
    k.rm('t1', '닫히지 않은 문', 0, 0, 54, 46, 'box', 1, 12); k.exit('back', 'cog_06', 27, 43.0, '묘역 문밖으로', r=2.0, look='slope'); spawn = k.m(27, 33)
    k.solid2('tb_door', 27, 2.2, 11.0, 2.4, 0, 6.0); k.spot('count_door', 27, 6.4, '눕지 못한 사람 수'); k.pile('coffins', 'w', 1.2, 22); k.pile('coffins', 'e', 52.8, 22); k.column(10, 34); k.column(44, 34)
    k.rm('t2', '빵 굽는 이들의 구역', 78, -8, 78, 62, 'box', 3, 14); k.link('g12', 't1', [(50, 22), (84, 22)], 8.0)
    k.rows((12, 22, 32, 46, 56, 66), (12, 24, 44), opened=((22, 12), (56, 24), (32, 44), (66, 44))); k.spot('bakers', 39, 34, '빵 굽는 이들의 구역'); k.f('x0', 'stele', 39, 6.0, '빵집의 비문', '「늘 탔다. 우리는 다 먹었다.」', look='stele_ledger')
    k.rm('t3', '버섯밭지기 구역', 178, -2, 92, 50, 'box', 3, 14); k.link('g23', 't2', [(152, 22), (184, 22)], 8.0)
    k.rows((14, 36, 58, 80), (12, 36), opened=((36, 12), (58, 36)))
    for x, y in ((25, 12), (47, 13), (69, 12), (25, 36), (69, 36)): k.solid2('gl_mushbed', x, y, 5.2, 1.9, 0, .9)
    k.spot('mush_keepers', 46, 24, '버섯밭지기 구역')
    k.rm('t4', '왕이 덮는 관', 292, 8, 76, 30, 'box', 1, 12); k.link('g34', 't3', [(266, 23), (298, 23)], 8.0)
    k.rows((14, 26, 50, 62), (8,)); k.solid2('tb_open', 38, 8, 2.5, 1.3, 0, 1.0); k.spot('king_cover', 38, 12, '왕이 덮는 관'); k.column(8, 24); k.column(68, 24)
    k.rm('t5', '병사들의 구역', 390, -20, 86, 72, 'box', 4, 15); k.link('g45', 't4', [(364, 23), (396, 23)], 8.0)
    k.rows((14, 25, 36, 50, 61, 72), (14, 28), opened=((25, 14), (61, 28), (72, 14))); k.pile('spears', 'n', 20, 1.0); k.pile('spears', 'n', 43, 1.0); k.pile('spears', 'n', 66, 1.0); k.spot('soldiers', 43, 46, '병사들의 구역', r=14); k.rew('b0', 'elite_chest', 64, 58, '정예 무리')
    k.rm('t6', '기록고 바깥방', 330, 70, 52, 40, 'box'); k.link('g56', 't5', [(420, 48), (420, 90), (376, 90)], 7.0)
    k.solid2('tb_seats', 26, 2.0, 8.8, 1.8, 0, 2.0); k.spot('king_seats', 26, 6, '왕들의 자리'); k.rest(38, 25, '기록고 바깥방'); k.pile('coffins', 'w', 1.2, 26)
    k.rm('t7', '맹세문의 기록고', 222, 72, 74, 60, 'box', 2, 13); k.link('g67', 't6', [(334, 92), (290, 94)], 7.0); k.link('g37', 't3', [(236, 44), (246, 76)], 6.0)
    for x in (13, 37, 61): k.solid2('tb_oaths', x, 2.0, 5.0, 1.2, 0, 4.4)
    for x in (24, 50): k.solid2('tb_oaths', x, 26, 5.0, 1.2, 0, 4.4)
    k.spot('oath_archive', 37, 14, '맹세문의 기록고'); k.f('x1', 'stele', 37, 44, '빈 쇠 장의 자리', '여섯 왕의 맹세문 가운데 한 장이 빠졌다. 자리에는 먼지가 없다.', look='stele_ledger'); k.rew('b1', 'rune_altar', 60, 46, '룬 제단')
    k.rm('t8', '아이들 칸', 410, -100, 48, 42, 'box'); k.link('g58', 't5', [(434, -16), (434, -62)], 7.0)
    k.solid2('tb_child', 24, 10, 6.2, 1.4, 0, .8); k.solid2('tb_child', 13, 24, 6.2, 1.4, 0, .8); k.solid2('tb_child', 35, 24, 6.2, 1.4, 0, .8); k.spot('children', 24, 17, '아이들 칸')
    k.rm('t9', '두 왕비의 구역', 300, -126, 84, 68, 'box', 3, 14); k.link('g89', 't8', [(414, -80), (378, -82)], 7.0)
    k.rows((12, 22, 32), (14, 28, 46), opened=((22, 14),)); k.rows((52, 62, 72), (14, 28, 46), opened=((62, 28), (72, 46))); k.spot('two_queens', 42, 38, '두 왕비의 구역')
    k.rm('t10', '벽을 메우는 이들', 170, -108, 110, 32, 'box', 2, 14); k.link('g910', 't9', [(306, -92), (274, -92)], 7.0)
    for x in (18, 55, 92): k.solid2('tb_patch', x, 1.8, 6.8, 1.8, 0, 5.2)
    k.pool(55, 4.6, 2.4, -.7); k.spot('patched_wall', 55, 6.4, '메운 벽'); k.column(36, 24); k.column(74, 24)
    k.rm('t11', '노래하는 무덤지기', 100, -92, 52, 50, 'hall', 1, 12); k.link('g1011', 't10', [(176, -90), (146, -80)], 6.0)
    k.pile('opened', 'w', 1.2, 24); k.pile('opened', 'n', 26, 1.2); k.pile('coffins', 's', 26, 48.8); k.spot('singing_keeper', 26, 18, '노래하는 무덤지기'); k.rew('b2', 'named', 26, 28, '노래하는 무덤지기')
    k.rm('t12', '마지막 구역', -24, -152, 100, 84, 'box', 4, 15); k.link('g1012', 't10', [(174, -98), (150, -118), (70, -118)], 7.0); k.link('g1112', 't11', [(104, -74), (72, -84)], 6.0); k.link('g112', 't12', [(26, -72), (26, 6)], 6.0); k.go('t12'); k.bolt('ward_bolt', 50, 116, 90, 6.0, '묘역의 돌빗장', '안쪽에서 돌빗장이 내려와 있다', (50, 100)); k.go('t12')
    k.rows((13, 24, 35, 65, 76, 87), (14, 28, 54, 68), opened=((24, 28), (65, 14), (87, 54), (35, 68))); k.spot('last_ward', 50, 41, '마지막 구역', r=14); k.rew('b3', 'elite_chest', 50, 62, '정예 무리')
    k.o = (0, 0); k.disc('t13', (26, 216), 38.0, 'tomb'); k.zones.append(dict(id='t13', name='바르곤의 관', areas=['t13'], packs=0)); k.link('g1213', 't12', [(26, -148), (26, -184)], 9.0)
    k.solid2('tb_king', 26, -238, 4.6, 3.0, 0, .9); k.spot('bargon_coffin', 26, -234, '바르곤의 관'); k.spot('bargon_arena', 26, -214, '바르곤의 관', r=26)
    for x, y in ((0, -230), (52, -230), (-4, -204), (56, -204)): k.solid2('tb_coffin', x, y, 2.5, 1.3, 0, 1.0)
    k.link('g13r', 't13', [(-6, -216), (-34, -216)], 6.0); k.rm('t14', '갈라진 바닥', -78, -236, 48, 40, 'torn')
    k.solid2('tb_patch', 24, 2.0, 6.8, 1.8, 0, 5.2); k.exit('rift_down', 'rift_01', 24, 19, '속삭이는 균열', r=2.0, look='descent', need='q_m14', say='틈에서 올라온 바람에 등불이 꺼진다', hint='야영지에서 세라와 이야기해야 한다'); k.pool(24, 19, 3.6, -.9)
    return _done(k, 'tomb_01', '무너진 왕실 묘역', '백성마다 관이 하나씩인 묻힌 나라의 묘역. 왕의 관이 가장 낮은 데 있고, 그 옆 바닥이 갈라졌다.', spawn, 'dead')
