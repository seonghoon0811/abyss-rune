"""솔렌의 룬 대성당 네 층(12-24, 기획서 29 「네 층이 서로 무게로 접혀 든 집」, 시트 06 던전_흐름 cathedral.01~14).

  cathedral_01 본당 층 · cathedral_02 종탑 · cathedral_03 납골당 · cathedral_04 고대 기단과 승강로
해마루의 집들이 모두 이쪽으로 기운 까닭이 여기 있다: 본당의 무게가 아래층을 눌러 접었고, 접힌 층이 도시의 땅을 끌어당겼다.
층마다 다른 것: 본당은 넓고 비었다(의자를 치운 자리) · 종탑은 좁고 길다 · 납골당은 천장이던 바닥을 걷는다 · 기단은 둥글고 남은 빛이 돌 틈에만 있다.
룬 창 셋은 서로 다른 끝에 있어 본당을 한 바퀴 돌아야 다 본다. 사람·말·장면·보스는 스토리 스레드가 놓으므로 표식과 빈터만 둔다.
좌표·도우미는 deep_maps.Deep와 같다(x 오른쪽, y 아래, 미터, 화면 기준)."""
import math

from deep_maps import Deep, PILES

PILES.update({
    'bench': [('ms_bench', -2.2, 1.3, 0, 0), ('ms_bench', 3.0, 1.6, 12, 0)],
    'sacks_ms': [('ms_store', 0.0, 0.9, 0, 0), ('sacks', 3.4, 1.0, 20, 0.6)],
    'slump': [('ms_slump', 0.0, 0.8, 0, 0)],
    'text': [('ms_textwall', 0.0, 0.5, 0, 0)],
    'names': [('ms_names', 0.0, 0.5, 0, 0)],
    'tomb': [('ms_tomb', -1.8, 1.3, 0, 1.2), ('ms_tomb', 1.8, 1.3, 0, 1.2)],
    'lampwall': [('ms_lampstore', 0.0, 0.5, 0, 0)],
    'hung': [('ms_hung', 0.0, 2.2, 0, 0)],
})
ABOUT = {
    1: '해마루가 기울어 향하는 집. 왕관의 군대가 의자를 치우고 창고와 막사로 쓴다. 종은 아직 하루 네 번 울린다.',
    2: '종줄을 따라 오르는 좁은 탑. 꼭대기의 큰 종은 금이 간 채로도 울린다.',
    3: '본당의 무게에 눌려 뒤집힌 층. 천장이던 바닥을 걷고, 계단은 머리 위에 매달려 있다.',
    4: '대성당보다 먼저 있던 둥근 단. 꺼진 룬 넷이 둘러섰고 그 너머로 도시 하나를 내리던 승강로가 있다.',
}


class Minster(Deep):
    LOOK, POOL, GLOW = 'minster', 0.75, False

    def laws(self): return {}

    def solid2(self, model, x, y, l, w, deg=0, h=3.0):              # 모델과 그 발자국만 한 막힘
        self.put(model, self.at(x, y), deg); self.box(self.at(x, y), l, w, deg, h)

    def ribs(self, xs, y=0.9):                                      # 북쪽 벽을 따라 접힌 늑재
        for x in xs: self.solid2('ms_rib', x, y, 2.3, 1.5, 0, 6.0)

    def column(self, x, y): self.pil(x, y, 1.15)                    # 눌려 접힌 기둥(그림은 map_view가 pillar 막힘에 세운다)

    def window(self, n, x, y, name):
        self.solid2('ms_window', x, y, 5.4, 1.2, 0, 5.0); self.pool(x, y + 4.0, 5.2, 0.95)
        self.mark('rune_window_%d' % n, 'spot', self.at(x, y + 3.6), name=name)

    def gateway(self, id, to, x, y, name, arrive=None, **kw):       # 접힌 문틀 하나 = 다른 층으로 가는 자리
        for s in (-1, 1): self.box(self.at(x + 3.45 * s, y), 1.7, 1.6, 0, 5.0)
        self.put('ms_fold_gate', self.at(x, y), 0); self.pool(x, y + 2.6, 3.2, 0.8)
        self.exit(id, to, x, y + 1.0, name, r=1.7, look='slope', keep=True, **(dict(arrive=arrive) if arrive else {}), **kw)

    def spot(self, id, x, y, name, **kw): self.mark(id, 'spot', self.at(x, y), name=name, **kw)

    def bolt(self, id, x, y, deg, w, name, say, frm):               # 안쪽(frm)에서만 여는 문: 끝까지 간 뒤 들머리로 돌아오는 지름길. deg 0 = 옆으로 지나감 · 90 = 위아래
        self.door(id, self.at(x, y), deg, w, 'back', name, say, frm=self.at(*frm))

    def finish(self, id, n, name, spawn, faction, **kw):
        d = self.done(id, name, '지하' if n > 2 else '지상', ABOUT[n], faction, '', spawn, **kw)
        d['_note'] = 'build_maps.py(minster_maps.py)로 만든 파일'; d.pop('law', None)
        return d


def q(x, y):
    from abbey_maps import q as f
    return list(f(x, -y))


# 층 사이를 오갈 때 서는 자리(도면 좌표)
STAND = {'nave_up': (-86, -108), 'nave_down': (88, -108), 'tower': (13, 118), 'crypt': (17, 16.5), 'crypt_low': (207, 74), 'plinth': (18, 17)}


def build(B): return [_nave(B), _tower(B), _crypt(B), _plinth(B)]


# ================================================================ 본당 층
def _nave(B):
    k = Minster(B, 61)
    k.rm('m1', '접힌 문간', -6, 62, 46, 38, 'hall')
    k.exit('back', 'hama_06', 23, 34.6, '솔렌 광장으로', r=2.0, look='slope'); spawn = k.m(23, 25)
    k.put('ms_fold_gate', k.at(23, 36.6), 0)
    for s in (-1, 1): k.box(k.at(23 + 3.45 * s, 36.6), 1.7, 1.6, 0, 5.0)
    k.pile('slump', 'w', 1.2, 18); k.pile('bench', 'e', 44.8, 20); k.pile('text', 'n', 9, 1.0); k.pile('text', 'n', 37, 1.0)
    k.dress(('sacks', 38, 30, 20, .7), ('crate', 7.6, 28.6, 10, .5), ('crate', 8.6, 29.4, 50, .5))
    k.rec('rec_0', 12.4, 26.0, '문간의 방문자 판', '「이름과 볼일을 적을 것.」 앞의 삼백 줄은 기도, 그 뒤 서른 줄은 배급, 마지막 열한 줄은 모두 같은 글씨로 「명령」이라고 적혀 있다.')
    # 본당: 의자를 치워 텅 비었다. 기둥 두 줄과 북쪽 창
    k.rm('m2', '의자를 치운 본당', -44, -28, 122, 76, 'hall', 4, 15); k.link('a12', 'm2', [(17, 66), (17, 44)], 9.0)
    for x in (18, 36, 54, 68, 86, 104):
        for y in (22, 52): k.column(x, y)
    k.ribs((12, 27, 78, 95, 110)); k.window(1, 44, 1.8, '북쪽 룬 창')
    for x, y, d in ((30, 36, 20), (33, 39.4, -14), (28.6, 41, 80), (88, 36, 5), (92, 38.6, 40), (90, 32.8, -30), (46, 66, 8), (76, 66, -10)): k.solid2('ms_bench', x, y, 4.4, .7, d, .6)
    k.dress(('ms_plinth', 61, 36, 0)); k.pool(61, 36, 5.0, 0.7)
    k.pile('slump', 'w', 1.4, 24); k.pile('bench', 'w', 1.2, 54); k.pile('slump', 'e', 120.6, 56); k.pile('sacks_ms', 'e', 120.8, 26)
    k.spot('nave_floor', 61, 44, '본당 바닥의 룬 홈', r=16)
    k.f('x0', 'stele', 36.0, 58.6, '닦다 만 바닥', '걸레가 마른 채 놓였다. 닦인 자리만 룬 홈이 드러나 있고, 홈은 모두 한가운데 고리로 모인다.', look='stele_ledger')
    k.rew('b0', 'elite_chest', 104, 66, '정예 무리')
    # 종지기의 회랑 → 서쪽 창
    k.rm('m3', '종지기의 회랑', -128, 2, 72, 22, 'box', 2, 13); k.link('a23', 'm3', [(-40, 13), (-60, 13)], 7.0)
    for x in (12, 27, 42, 57): k.solid2('ms_smallbell', x, 2.0, 3.6, .7, 0, 2.4)
    k.pile('bench', 's', 20, 20.8); k.pile('bench', 's', 50, 20.8); k.dress(('ms_bellrope', 66, 8, 0))
    k.rm('m4', '서쪽 창의 방', -176, -16, 42, 44, 'hall', 1, 13); k.link('a34', 'm4', [(-124, 13), (-140, 13)], 7.0)
    k.window(2, 21, 1.8, '서쪽 룬 창'); k.ribs((9, 33)); k.column(10, 24); k.column(32, 24); k.pile('slump', 's', 21, 42.6); k.pile('text', 'w', 1.0, 24)
    k.rew('b1', 'rune_altar', 21, 30, '룬 제단')
    # 종줄 방: 종탑으로 오르는 자리
    k.rm('m5', '종줄이 내려온 방', -108, -116, 44, 40, 'hall', 1, 13); k.link('a35', 'm5', [(-96, 6), (-96, -44), (-88, -80)], 7.0)
    k.dress(('ms_bellrope', 12, 20, 0, 1.6), ('ms_bellrope', 33, 21, 40, 1.6)); k.gateway('up_tower', 'cathedral_02', 22, 2.2, '종탑으로 오르는 계단', q(*STAND['tower'])); k.pile('bench', 'w', 1.2, 30); k.pile('slump', 'e', 42.8, 30)
    # 곳간(쉼)
    k.rm('m6', '대성당 곳간', 104, 0, 54, 42, 'hall'); k.link('a26', 'm6', [(74, 18), (108, 18)], 7.0)
    for x in (10, 21, 32, 43): k.solid2('ms_store', x, 1.6, 4.8, 1.4, 0, 3.0)
    k.solid2('ms_queue', 26, 20, 5.2, 1.4, 0, 1.0); k.pile('sacks_ms', 'e', 52.8, 22); k.pile('bench', 's', 14, 40.6)
    k.rest(12, 29, '대성당 곳간'); k.spot('minster_store', 32, 28, '대성당 곳간', r=14); k.spot('ration_sacks', 32, 5.4, '배급 자루'); k.spot('ration_stub', 26, 23.4, '배급표')
    # 글자 벽 방 → 동쪽 창
    k.rm('m7', '글자가 켜지던 방', 112, -72, 46, 48, 'hall', 2, 13); k.link('a67', 'm7', [(132, 4), (132, -28)], 7.0)
    for x in (9, 37): k.solid2('ms_textwall', x, 14, 4.2, .8, 0, 3.4); k.solid2('ms_textwall', x, 30, 4.2, .8, 0, 3.4)
    k.window(3, 23, 1.8, '동쪽 룬 창'); k.pile('text', 'e', 44.8, 22); k.pile('text', 'w', 1.2, 22)
    k.f('x1', 'stele', 23, 38, '벽에 남은 한 줄', '종이 울리면 켜지던 글자 벽. 다른 줄은 다 꺼졌는데 한 줄만 따뜻하다. 「아래를 받치던 것이 먼저 꺼졌다.」', look='stele_ledger')
    # 왕의 의자
    k.rm('m8', '왕의 나무 의자', -6, -92, 46, 42, 'hall', 1, 13); k.link('a28', 'm8', [(17, -24), (17, -54)], 9.0)
    k.solid2('ms_throne', 23, 8.0, 4.4, 3.4, 0, 1.6); k.pool(23, 12, 4.4, 0.8); k.ribs((9, 37)); k.column(9, 26); k.column(37, 26); k.spot('king_chair', 23, 13, '왕의 나무 의자')
    k.dress(('hm_standard', 16.6, 8.6, 0, .5), ('hm_standard', 29.4, 8.6, 0, .5))
    # 납골당으로 내려가는 자리
    k.rm('m9', '주저앉은 북쪽 방', 66, -116, 44, 38, 'hall', 1, 13); k.link('a89', 'm9', [(36, -72), (54, -84), (72, -94)], 7.0); k.link('a79', 'm9', [(116, -60), (100, -72), (92, -84)], 6.0)
    k.gateway('down_crypt', 'cathedral_03', 22, 2.2, '납골당으로 내려가는 계단', q(*STAND['crypt'])); k.pile('slump', 'e', 42.8, 20); k.pile('slump', 'w', 1.2, 20); k.pile('hung', 's', 34, 36.8)
    k.link('a58', 'm5', [(-68, -94), (-40, -86), (-2, -72)], 6.0)                      # 종줄 방과 왕의 의자를 잇는 옆길(한 바퀴 돌 수 있게)
    return k.finish('cathedral_01', 1, '룬 대성당 — 본당', spawn, 'garrison')


# ================================================================ 종탑
def _tower(B):
    k = Minster(B, 62)
    k.rm('t1', '종탑 밑방', -8, 96, 42, 34, 'hall'); k.o = (-8, 96)
    k.exit('back', 'cathedral_01', 21, 31.0, '본당으로', r=1.8, look='slope', keep=True, arrive=q(*STAND['nave_up'])); spawn = k.m(21, 22)
    k.dress(('ms_bellrope', 9, 9, 0, 1.6), ('ms_bellrope', 33, 9, 70, 1.6)); k.pile('bench', 'w', 1.2, 22); k.pile('slump', 'e', 40.8, 20)
    # 갈지자로 오르는 길: 참마다 꺾인다
    path = [(13, 98), (13, 82), (52, 74), (52, 56), (-22, 46), (-22, 28), (52, 18), (52, 0), (13, -8), (13, -30)]
    k.rm('t2', '첫째 참', 36, 54, 34, 26, 'hall', 1, 12); k.pile('text', 'e', 32.8, 12); k.solid2('ms_smallbell', 11, 2.2, 3.6, .7, 0, 2.4)
    k.rm('t3', '둘째 참', -40, 26, 36, 26, 'hall', 1, 12); k.pile('text', 'w', 1.2, 13); k.solid2('ms_smallbell', 24, 2.2, 3.6, .7, 0, 2.4)
    k.lampat('lamp_mid', 9, 18, '종탑 둘째 참')
    k.rm('t4', '셋째 참', 36, -4, 34, 28, 'hall', 1, 12); k.pile('text', 'e', 32.8, 12); k.dress(('ms_bellrope', 11, 8, 0, 1.6))
    k.link('u1', 't1', path[:3], 8.0); k.link('u2', 't2', path[2:5], 8.0); k.link('u3', 't3', path[4:7], 8.0); k.link('u4', 't4', path[6:], 8.0)
    # 큰 종 아래: 싸우는 빈터(보스는 몬스터·스토리 몫)
    k.rm('t5', '큰 종 아래', -21, -92, 68, 66, 'hall')
    k.solid2('ms_bigbell', 34, 10, 9.0, 5.6, 0, 6.0); k.pool(34, 16, 5.0, 0.85); k.ribs((8, 20, 48, 60)); k.pile('text', 'w', 1.2, 30); k.pile('text', 'e', 66.8, 30)
    k.pile('slump', 's', 12, 64.6); k.pile('slump', 's', 56, 64.6)
    k.spot('oslan_arena', 34, 36, '큰 종 아래', r=24); k.spot('great_bell', 34, 17.4, '큰 종')
    return k.finish('cathedral_02', 2, '룬 대성당 — 종탑', spawn, 'garrison')


# ================================================================ 납골당
def _crypt(B):
    k = Minster(B, 63)
    k.rm('c1', '뒤집힌 계단참', 0, 0, 40, 32, 'hall'); k.gateway('back', 'cathedral_01', 17, 3.0, '본당으로 오르는 계단', q(*STAND['nave_down'])); spawn = k.m(17, 16.5)
    k.pile('hung', 'e', 38.6, 18); k.pile('slump', 'w', 1.2, 20)
    k.rm('c2', '거꾸로 선 회랑', 62, 2, 78, 28, 'box', 3, 13); k.link('b12', 'c2', [(36, 16), (66, 16)], 7.0)
    for x in (12, 30, 48, 66): k.solid2('ms_hung', x, 5.0, 1.8, 1.6, 0, 3.0)
    k.pile('hung', 's', 21, 26.6); k.pile('hung', 's', 57, 26.6); k.pile('text', 'n', 39, 1.0)
    k.f('x0', 'stele', 39, 16, '물에 비친 글씨', '바닥에 고인 물에 머리 위의 글씨가 비친다. 뒤집혀야 읽힌다. 「이 층은 받치는 층이다. 비우지 말 것.」', look='stele_ledger')
    k.rm('c3', '왕들의 자리', 160, -10, 66, 54, 'hall', 3, 14); k.link('b23', 'c3', [(136, 16), (164, 16)], 7.0)
    for x in (13, 33, 53): k.solid2('ms_names', x, 1.6, 4.8, .9, 0, 4.0)
    for x, y in ((14, 18), (24, 18), (42, 18), (52, 18), (14, 34), (24, 34), (42, 34), (52, 34)): k.solid2('ms_tomb', x, y, 2.2, 2.2, 0, 2.6)
    k.spot('king_names', 33, 5.0, '왕들의 이름판'); k.spot('ossuary', 33, 26, '납골당', r=20); k.rew('b0', 'elite_chest', 58, 46, '정예 무리')
    k.rm('c4', '등잔 고방', 176, -62, 40, 34, 'hall', 1, 12); k.link('b34', 'c4', [(203, -6), (203, -32)], 6.0)
    for x in (9, 20, 31): k.solid2('ms_lampstore', x, 1.4, 4.2, 1.0, 0, 3.2)
    k.pool(20, 5, 4.0, 0.8); k.pile('lampwall', 'e', 38.8, 18); k.rew('b1', 'named', 20, 20, '등잔에 기름을 붓는 파수병', mobs=[['warden', 'named', 'post_oil'], ['lamp_husk', ''], ['lamp_husk', ''], ['drone', '']])
    k.rm('c5', '도는 쪽을 묻는 방', 82, 58, 54, 50, 'hall', 2, 14); k.link('b25', 'c5', [(104, 26), (106, 62)], 7.0)
    k.dress(('ms_plinth', 27, 25, 0)); k.pool(27, 25, 4.6, 0.8); k.column(11, 12); k.column(43, 12); k.column(11, 38); k.column(43, 38); k.pile('text', 'w', 1.2, 25); k.pile('slump', 's', 27, 48.6)
    k.rm('c6', '내려앉은 쉼 방', 176, 58, 42, 34, 'hall'); k.link('b56', 'c6', [(132, 82), (180, 76)], 7.0); k.link('b36', 'c6', [(196, 40), (196, 62)], 7.0)
    k.rest(32, 23, '내려앉은 쉼 방'); k.gateway('deeper', 'cathedral_04', 31, 3.0, '고대 기단으로 내려가는 계단', q(*STAND['plinth'])); k.pile('tomb', 'w', 1.4, 20)
    return k.finish('cathedral_03', 3, '룬 대성당 — 납골당', spawn, 'vault')


# ================================================================ 고대 기단과 승강로
def _plinth(B):
    k = Minster(B, 64)
    k.rm('p1', '기단 어귀', 0, 0, 42, 32, 'hall'); k.gateway('back', 'cathedral_03', 18, 3.0, '납골당으로 오르는 계단', q(*STAND['crypt_low'])); spawn = k.m(18, 17)
    k.pile('slump', 'e', 40.8, 20); k.pile('tomb', 'w', 1.4, 20)
    k.rm('p2', '받치던 층', -14, 56, 72, 40, 'cross', 2, 14); k.link('d12', 'p2', [(21, 28), (21, 62)], 7.0)
    for x in (24, 48): k.column(x, 14); k.column(x, 28)
    k.pile('hung', 'w', 1.6, 20); k.pile('text', 'e', 70.8, 20); k.f('x0', 'stele', 36, 21, '받치는 층의 셈', '「룬 넷이 서로를 밀어 위를 받친다. 하나가 꺼지면 셋이 나눠 받는다. 둘이 꺼지면 집이 접힌다.」 넷 다 꺼져 있다.', look='stele_ledger')
    # 둥근 기단: 꺼진 룬 넷과 수호자의 빈터
    k.o = (0, 0); k.disc('p3', (22, -152), 38.0, 'minster'); k.zones.append(dict(id='p3', name='고대 기단', areas=['p3'], packs=0)); k.link('d23', 'p3', [(22, 92), (22, 118)], 8.0)
    k.dress(('ms_plinth', 22, 152, 0)); k.pool(22, 152, 5.0, 0.95)
    for i, a in enumerate((52, 128, 205, 335)):                                          # 남쪽 어귀와 동쪽 승강로 길은 비운다
        t = math.radians(a); x, y = 22 + 30 * math.cos(t), 152 - 30 * math.sin(t)
        k.solid2('ms_deadrune', x, y, 5.2, 1.4, 0, 4.0); k.spot('dead_rune_%d' % (i + 1), x, y + 3.0, '꺼진 고대 룬')
    k.spot('plinth_arena', 22, 154, '고대 기단', r=26); k.spot('plinth_carving', 22, 156.4, '기단의 새김')
    # 승강로
    k.rm('p4', '고대 승강로', 84, 132, 60, 42, 'hall'); k.link('d34', 'p4', [(57, 154), (90, 154)], 8.0)
    k.solid2('ms_lift', 36, 14, 7.6, 7.6, 0, .3); k.pool(36, 14, 5.4, 0.85); k.dress(('ms_winch', 24, 17, 0, 1.6)); k.ribs((10, 54)); k.pile('slump', 's', 14, 40.6)
    k.spot('ancient_lift', 36, 20.4, '고대 승강로'); k.exit('lift_down', 'glim_01', 36, 14, '승강로 아래로 — 묻힌 외곽 도시', r=2.2, look='slope', need='q_m07b', say='판은 움직이지 않는다. 손잡이 위의 종 자리가 비어 있다', hint='대성당의 이야기를 이어 가면 승강로가 다시 움직인다'); k.spot('lift_winch', 24, 20.4, '승강로 손잡이'); k.rest(48, 28, '고대 승강로')
    return k.finish('cathedral_04', 4, '룬 대성당 — 고대 기단', spawn, 'vault')
