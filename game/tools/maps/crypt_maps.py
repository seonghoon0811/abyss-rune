"""잊힌 지하 묘소(g1.3.218) — 45초마다 종이 울려 관이 열리는 묘. 기획서 19 판 2 「던전_규칙·칸_도면·칸_배치」의 묘소 13칸을 그대로 짓는다.

  dungeon_01 = 1층(칸 1~9) · dungeon_01_f2 = 아래층 납골당(칸 10~13)
예전에는 DungeonGen이 시드로 방을 늘어놓았다(방마다 하는 일이 같았음). 이제 자리가 정해진 도면이고, 방마다 종·관·깨어나는 차례가 다르다.

좌표는 도면 그대로 (x 오른쪽, y 아래, 미터, 화면 기준)로 적고 abbey_maps.q가 지도 좌표로 돌린다. yaw는 Y(0) = 앞이 화면 아래.
bells(지도 칸) = {every 큰 종 간격, rooms: [{id, name, areas, bells: [표식 id…], coffins: [[x, y, yaw, 모양, 크기]…], waves: […], rest: {…}, auto}]}
  관 모양: 0 = 바닥에 묻은 관(밟고 지나간다) · 1 = 벽에 세운 관
  waves 한 줄 = {on 언제, kind, n, at 둘레 [x, y], r 퍼짐, delay 초, after 앞줄 번호, face 보는 곳, stand 처음부터 서 있음, work 하던 일이 있어 가까이 와야 안다}
    on: start 처음부터 · near 가까이 오면(p, r) · big 큰 종 · any 큰 종이나 작은 종 · bell:번호 그 작은 종 · small 아무 작은 종 · done:표식 그릇을 열면 ·
        cleared:줄번호 그 줄이 쓰러지면(left 남은 수) · hit:줄번호 그 줄을 때리면
  rest = 남은 관: 큰 종마다 row마리씩, 작은 종을 치면 남은 관이 한꺼번에(한 번에 서 있는 수는 balance crypt_bells.cap에서 멈추고 자리가 나면 이어 나온다)"""
import math

from abbey_maps import Kit, Y, q


class Crypt(Kit):
    """도면 좌표(y 아래)로 놓는 도우미. Kit는 v가 위라 y를 뒤집어 넘긴다."""
    def __init__(self, B):
        super().__init__(B); self.rooms, self.zones, self.o = [], [], (0, 0); self.lm = []

    def at(self, x, y): return (self.o[0] + x, -(self.o[1] + y))
    def m(self, x, y): return list(q(*self.at(x, y)))

    def room(self, id, name, x, y, w, h, cut=2.0, zone=True):
        self.o = (x, y); self.hall(id, (x + w / 2, -(y + h / 2)), w, h, 'crypt', cut)
        if zone: self.zones.append(dict(id=id, name=name, areas=[id], packs=0))

    def nook(self, id, x, y, w, h, of):                         # 방에 붙은 움푹한 자리
        cx, cy = self.at(x, y); self.hall(id, (cx, cy), w, h, 'crypt', 0.4); self.join(of, id)

    def join(self, of, *ids):
        for z in self.zones:
            if z['id'] == of: z['areas'] += list(ids)

    def link(self, id, of, pts, w=4.6):                         # 도면 전체 좌표로 적는 통로
        self.way(id, [(x, -y) for x, y in pts], w, 'crypt'); self.join(of, id)

    def bell(self, id, x, y):
        self.M.append(dict(id=id, type='interact', what='bell', name='작은 종', at=self.m(x, y), yaw=Y(0)))

    def bells(self, id, name, areas, bells, coffins, waves, rest=None, **kw):
        r = dict(id=id, name=name, areas=areas, bells=[b[0] for b in bells], coffins=coffins, waves=waves, **kw)
        for b in bells: self.bell(*b)
        if rest: r['rest'] = rest
        self.rooms.append(r)

    def wave(self, on, kind, n, x, y, **kw):
        d = dict(on=on, kind=kind, n=n, at=self.m(x, y))
        for k in ('p', 'face'):
            if k in kw: kw[k] = self.m(*kw[k])
        return dict(d, **kw)

    def lying(self, xs, ys, deg=90, size=1.0): return [[*self.m(x, y), Y(deg), 0, size] for y in ys for x in xs]
    def upright(self, xs, y, deg=0): return [[*self.m(x, y), Y(deg), 1, 1.0] for x in xs]

    def dress(self, *items):                                     # (모델, x, y, 각도, 막힘 반지름, 더할 칸)
        for it in items:
            m, x, y = it[:3]; deg = it[3] if len(it) > 3 else 0; r = it[4] if len(it) > 4 else 0; kw = it[5] if len(it) > 5 else {}
            self.put(m, self.at(x, y), deg, **(dict(r=r, h=kw.pop('h', 1.2)) if r else {}), **kw)

    def candles(self, *spots):
        for x, y in spots: self.put('crypt_candles', self.at(x, y), 0, pool=[2.6, 0.9])

    def pool(self, x, y, r, k): self.P.append(dict(m='light_pool', at=self.m(x, y), pool=[r, k]))
    def pil(self, x, y, r=0.95): self.X.append(self.B.circle(self.m(x, y), r, 'pillar', h=2.2))

    def rec(self, id, x, y, title, text):
        self.M.append(dict(id=id, type='record', at=self.m(x, y), r=2.4, title=title, text=text))
        self.put('rune_stone', self.at(x, y), 0, r=0.5, h=1.6, pool=[2.2, 0.9])

    def f(self, id, what, x, y, name='', text='', deg=0, **kw):
        title = name + ' 탁본' if what == 'stele' else (name if text else '')
        self.M.append(self.B.find(id, what, self.m(x, y), name, title, text, Y(deg), **kw))

    def stair_up(self, x, y, to, name, **kw):
        """내려온 계단(화면 아래를 보고 선다) + 발치 출구. 돌려줌 = 시작 자리."""
        self.lm.append(dict(id='arrival_stair', look='crypt_stair', at=self.m(x, y), r=2.1, h=4.0, yaw=Y(0)))
        self.M.append(dict(id='back', type='exit', to=to, at=self.m(x, y + 2.85), r=1.0, look='stair', name=name, **kw))
        return self.m(x, y + 5.2)

    def out(self, id, name, spawn, about, boss_name='묘역의 문지기'):
        return dict(_note='build_maps.py(crypt_maps.py)로 만든 파일. 45초 종 규칙의 칸 = bells', id=id, name=name, kind='dungeon', depth='지하', about=about,
                    theme='crypt', dark=False, faction='', boss_name=boss_name, spawn=spawn, areas=self.A, blocks=self.X, landmarks=self.lm,
                    markers=self.M, zones=self.zones, props=self.P, doors=self.D, bells=dict(every=45, rooms=self.rooms))


ABOUT = '옛 왕국이 죽은 이를 묻던 묘역. 마흔다섯을 셀 때마다 아래에서 종이 울리고, 그때마다 관이 한 줄씩 열린다.'


def build(B): return [_upper(B), _lower(B)]


def rng(a, b, n): return [round(a + (b - a) * i / max(n - 1, 1), 2) for i in range(n)]


# ================================================================ 1층
def _upper(B):
    k = Crypt(B)
    # 1 무너진 들머리 계단: 아무도 없다. 들어와서 첫 종소리를 듣는 자리
    k.room('c1', '무너진 들머리 계단', 0, 6, 22, 18, 4)
    spawn = k.stair_up(8, 4.4, 'field_01', '지상으로')
    k.dress(('broken_column', 17.4, 3.4, 20, 0.6), ('wall_slump', 2.4, 13.8, 60), ('dirt_heap', 15.0, 15.6, 10), ('rubble_a', 4.2, 9.0, 40), ('statue_buried', 18.6, 14.4, 330, 1.1), ('ash_huddle', 13.0, 2.0, 10))
    k.candles((12.4, 4.0), (19.6, 6.2))
    k.put('sarcophagus', k.at(4.4, 11.4), 80, r=1.0, h=1.1); k.put('sarcophagus', k.at(13.6, 12.2), 100, r=1.0, h=1.1)   # 뚜껑 밀린 관(q_m04 첫 줄)
    k.f('x5', 'remains', 14.6, 6.4, '문 앞의 젊은이', '기름이 다 탄 등불을 쥔 채 문을 보고 앉았다. 옷에 꽂힌 쪽지. 「묘지기님이 나가라고 하셨지만 남았습니다. 혼자서는 문을 못 버팁니다.」', 20)
    # 2 종지기의 앞방: 규칙을 배우는 방. 큰 종에 넷, 작은 종에 나머지
    k.room('c2', '종지기의 앞방', 30, 5, 24, 20, 3); k.link('l12', 'c2', [(20, 15), (32, 15)])
    k.dress(('ledger_stone', 5.0, 9.8, 90), ('column_stub', 3.0, 5.6, 0, 0.6), ('column_stub', 21.0, 14.8, 0, 0.6)); k.candles((8.6, 1.8), (15.4, 1.8), (21.4, 6.0))
    k.f('x1', 'stele', 15.6, 6.4, '종지기의 셈돌', '「마흔다섯을 세면 큰 종. 한 줄이 일어나 고개를 숙인다. 숙인 동안 눕혀라. 작은 종을 치면 남은 이가 다 일어나니, 셈이 되는 날에만 칠 것.」')
    k.rec('rec_0', 4.0, 15.0, '묘지기의 일지', '「해가 떨어진 해. 날이 갑자기 어두워지고 땅이 울렸다. 그러더니 관마다 안에서 두드리는 소리가 났다. 전부 한꺼번에. 묻힌 이들이 일어나 돌아다닌다. 말을 걸어도 모른다. 위에는 마을이 있다. 이들이 나가지 못하게 문을 안에서 잠근다. 배가 고프면 마음이 약해질 것 같아 열쇠를 삼켰다. 누가 이걸 읽거든 나갈 때 문을 꼭 다시 잠가 주시오.」')
    k.bells('c2', '종지기의 앞방', ['c2'], [('bell_c2', 12, 6.4)], k.lying(rng(4.2, 9.2, 4) + rng(14.8, 19.8, 4), [3.6]) + k.lying(rng(6.0, 18.4, 7), [16.4]) + k.upright(rng(5.2, 18.8, 6), 0.1),
            [k.wave('big', 'husk', 4, 6, 4), k.wave('any', 'husk', 8, 14, 15, after=0)], dict(kinds=['husk'], n=7, row=4))
    # 3 긴 관 복도: 한 줄로 늘어선 관 사이를 지나간다
    k.room('c3', '긴 관 복도', 62, 9, 52, 12, 1.5); k.link('l23', 'c3', [(52, 15), (64, 15)])
    for i, x in enumerate((6, 16, 37.5, 47)): k.nook('n3%d' % i, x, -0.6, 6.4, 4.4, 'c3')
    k.dress(('broken_column', 21.4, 6.6, 60, 0.6), ('rubble_a', 10.4, 6.2, 80), ('broken_column', 43.0, 5.4, 200, 0.6)); k.candles((6, -1.6), (16, -1.6), (37.5, -1.6), (47, -1.6))
    k.f('x4', 'stele', 34.0, 1.2, '봉인된 묘실 문패', '「큰물에 간 이들을 이 방에 함께 눕힌다. 관 서른둘.」 관 서른둘의 뚜껑이 모두 안쪽에서 밀려나 있다.')
    up = [x + d for x in (6, 16, 37.5, 47) for d in (-1.9, 1.9)]
    k.bells('c3', '긴 관 복도', ['c3'] + ['n3%d' % i for i in range(4)], [('bell_c3', 49.2, 6.2)],
            k.lying(rng(3, 49, 29), [10.0]) + k.lying([x for x in rng(3.2, 48.8, 18) if not 23.4 < x < 31.4], [2.4]) + k.upright(up, -2.4),
            [k.wave('near', 'husk', 8, 12, 3, p=(8, 6), r=4.5), k.wave('any', 'husk', 10, 30, 9), k.wave('small', 'lunger', 7, 44, 3)], dict(kinds=['husk', 'husk', 'lunger'], n=28, row=7))
    # 4 도굴꾼의 구멍: 구멍으로 빛이 든다. 여기엔 종이 없어 셈을 스스로 해야 한다
    k.room('c4', '도굴꾼의 구멍', 80, -17, 18, 16, 3); k.link('l34', 'c4', [(89, 11), (89, -3)])
    k.lm.append(dict(id='shaft', look='sky_shaft', at=k.m(5.4, 8), r=3.4, h=11, solid=False))
    k.dress(('dirt_heap', 5.0, 6.0, 40), ('dirt_heap', 3.0, 10.4, 100), ('sacks', 16, 4.4, 20, 0.6), ('traveler_pack', 14.6, 12.6, 200, 0.6), ('lantern', 11.4, 2.6, 0), ('ruin_beam', 6.4, 2.6, 30)); k.candles((15.8, 9.6),)
    k.f('x0', 'remains', 3.6, 5.0, '도굴꾼의 주검', '곡괭이와 빈 자루. 석관 뚜껑을 반쯤 밀다 멈췄다. 손가락 끝이 룬에 닿은 자리부터 재로 바뀌어 있다.', 30)
    k.M.append(dict(id='b0', type='reward', reward='elite_chest', at=k.m(13.6, 5.6), name='정예 무리', look='coffin', cache_name='밀다 만 석관', mobs=[['brute', 'elite'], ['husk', ''], ['husk', ''], ['husk', '']]))
    k.bells('c4', '도굴꾼의 구멍', ['c4'], [], k.lying(rng(3.4, 14.6, 6), [13.6]) + k.lying(rng(8.2, 15.6, 4), [1.9]) + k.upright(rng(5.6, 12.6, 4), 0.1) + k.lying([1.8, 16.4], [7.6, 9.2], 0),
            [k.wave('near', 'husk', 8, 5, 12, p=(7, 9), r=3.4), k.wave('done:b0', 'husk_priest', 3, 14, 3), k.wave('big', 'husk', 7, 9, 8)], dict(kinds=['husk'], n=6, row=6))
    k.o = (0, 0); k.link('l41', 'c4', [(82, -9), (58, -10), (34, -8), (11, -5), (11, 0)], 4.4)
    k.link('l41b', 'c1', [(16.6, 7.6), (16.6, 1), (11, -3.4)], 4.0)
    k.door('sc_robber', (62, 9.8), 0, 4.4, 'back', '도굴꾼이 막아 둔 판자를 걷었다', '반대쪽에서 돌로 눌러 놓았다', frm=(74, 9.5))
    # 5 식구별 관방: 세 칸이 저마다 제 종에만 일어난다
    k.zones.append(dict(id='c5', name='식구별 관방', areas=[], packs=0)); k.link('l35', 'c5', [(112, 15), (124, 15)])
    fam = lambda x, ys: [c for y in ys for c in (k.lying([x - 1.7, x - 0.2], [y]) + k.lying([x + 1.05, x + 2.0], [y + 0.3], 90, 0.66))]   # 어른 둘 + 아이 둘
    names = (('c5a', 122, 'husk'), ('c5b', 136, 'husk'), ('c5c', 150, 'lunger'))
    for i, (id, x, _) in enumerate(names): k.room(id, '식구별 관방', x, 0, 12, 34, 2, zone=False); k.join('c5', id)
    k.o = (0, 0)
    for i, (a, y) in enumerate(((132, 8), (132, 26), (146, 8), (146, 26))): k.link('l5%d' % i, 'c5', [(a, y), (a + 6, y)], 3.8)
    for id, x, kind in names:
        k.o = (x, 0); cf = fam(3.0, [4.0, 12.4, 21.0, 30.4]) + fam(9.0, [4.0, 30.4] if id != 'c5b' else [4.0, 21.0])
        if id == 'c5a': cf = fam(3.0, [4.0, 21.4, 30.4]) + fam(9.0, [4.0, 17.4, 30.4])
        cf = cf[:24]; k.candles((6, 1.8), (6, 24.0)); k.dress(('column_stub', 6, 11.0, 0, 0.6))
        if id == 'c5a': wv = [k.wave('near', 'husk', 10, 8, 8, p=(4, 15), r=4.0)]
        elif id == 'c5b': wv = [k.wave('small', 'brute', 1, 6, 16, rank='elite'), k.wave('small', 'husk', 12, 6, 24, delay=2.0)]
        else: wv = [k.wave('small', 'lunger', 10, 9, 10)]
        k.bells(id, '식구별 관방', [id], [('bell_' + id, 6, 18.6)], cf, wv, dict(kinds=['husk', 'husk', 'lunger'] if id == 'c5c' else ['husk'], n=10 if id != 'c5b' else 9, row=5))
    # 6 엘다의 비문 앞: 적 없음, 귀환 등불
    k.room('c6', '엘다의 비문 앞', 132, 42, 20, 18, 4); k.link('l56', 'c6', [(142, 32), (142, 44)])
    x, y = k.at(6.0, 7.0); k.lamp('lamp_mid', (x, y), '엘다의 비문 앞')
    k.rec('rec_1', 13.4, 4.6, '덧새긴 비문', '「빛을 찾아 땅 밑으로 간 순례자 엘다, 여기 잠들다.」 그 밑에 손톱으로 긁은 글씨가 있다. 「여기 없다. 더 내려가 봐야겠다.」')
    k.f('x3', 'remains', 16.4, 8.0, '순례자의 짐', '엘다라는 이름을 새긴 지팡이. 짐 속 지도에 묘소 아래로 그은 선 하나, 끝에 물음표. 「빛?」', 300)
    k.f('x7', 'altar', 14.6, 13.6, '잊힌 제단', '', 200, look='altar_crypt', flag='s10_sound')   # 가면의 외상: 밑에서 소리가 올라온다
    k.dress(('rune_menhir', 13.4, 2.4, 0, 0.6), ('log_bench', 4.0, 11.6, 60), ('ash_kneel', 11.6, 6.2, 150)); k.candles((11.4, 3.4), (15.6, 3.6), (4.0, 3.8))
    # 7 무너진 물길 방: 물이 스민 관에서 기어 나온다
    k.room('c7', '무너진 물길 방', 88, 40, 34, 26, 5); k.link('l67', 'c7', [(134, 51), (120, 51)])
    k.dress(('cave_pool', 23.4, 17.6, 30, 0, dict(pool=[6, 100.6])), ('cave_pool', 9.6, 17.0, 200, 0, dict(pool=[5, 100.6])), ('great_conduit', 17, 1.4, 0), ('conduit_frag', 27.6, 10.4, 50), ('conduit_frag', 13.4, 12.8, 160),
            ('rubble_b', 30.6, 20.4, 100), ('broken_column', 17.4, 21.6, 0, 0.6), ('column_stub', 6.4, 9.0, 0, 0.6), ('glow_shrooms', 20.4, 23.6, 0), ('glow_shrooms', 5.0, 21.4, 90)); k.candles((28.4, 3.6), (4.4, 5.4))
    k.pool(17, 13, 4.4, 0.6)
    k.bells('c7', '무너진 물길 방', ['c7'], [('bell_c7', 17.6, 9.4)], k.lying(rng(6, 13.4, 5) + rng(21, 29, 6), [4.4]) + k.lying(rng(20, 28, 6), [15.6, 20.0]) + k.lying(rng(7, 13.4, 5), [15.0, 19.6]) + k.upright(rng(8, 26, 9), 0.1) + k.lying(rng(21.6, 30, 5), [8.4]),
            [k.wave('near', 'husk', 9, 27, 7, p=(28, 11), r=5.5), k.wave('small', 'lunger', 9, 24, 18, delay=3.0), k.wave('big', 'husk', 8, 8, 6)], dict(kinds=['husk', 'lunger', 'husk'], n=24, row=7))
    # 8 종 만드는 이의 굴: 걸어 둔 종 셋이 저 혼자 운다. 두 소리가 겹칠 때 그 방의 망자가 길게 숙인다
    k.room('c8', '종 만드는 이의 굴', 54, 34, 26, 22, 5); k.link('l78', 'c8', [(90, 49), (78, 46)], 4.2)
    k.dress(('st_kiln', 5.4, 3.6, 0, 1.6, dict(h=2.4)), ('crate', 17.0, 3.0, 20, 0.5, dict(w=0.9)), ('firewood', 2.6, 8.8, 90), ('ab_table', 19.6, 3.6, 0, 1.2, dict(h=0.9)), ('dirt_heap', 3.4, 18.4, 30)); k.candles((8.6, 5.4), (22.6, 5.6))
    for n, (x, y, r, h) in enumerate(((11.6, 3.4, 0.9, 1.5), (21.4, 18.0, 0.7, 1.15), (8.4, 2.6, 0.5, 0.8))): k.lm.append(dict(id='cast%d' % n, look='bell_cast', at=k.m(x, y), r=r, h=h, yaw=n * 50))
    k.M.append(dict(id='b1', type='reward', reward='rune_altar', at=k.m(4.8, 13.0), name='룬 제단', mobs=[['husk_priest', 'named', 'wax_priest'], ['husk', ''], ['husk', '']]))
    k.bells('c8', '종 만드는 이의 굴', ['c8'], [('bell_c8a', 9, 10), ('bell_c8b', 14.4, 15.4), ('bell_c8c', 18.6, 9.4)], k.lying(rng(6.2, 20, 9), [19.6]) + k.lying(rng(12, 23.6, 7), [7.2]) + k.upright(rng(7.4, 19, 6), 0.1) + k.lying(rng(3.4, 8, 3), [16.0]) + k.lying(rng(18, 23.4, 4), [13.4]) + k.lying(rng(6, 12.4, 4), [13.2]),
            [k.wave('near', 'husk', 12, 18, 14, p=(22, 11), r=4.5), k.wave('near', 'husk_priest', 5, 6, 6, p=(13, 11), r=4.5)], dict(kinds=['husk'], n=20, row=6), auto=[7, 9, 12])
    # 9 천장이 낮은 갱: 앞을 뚫는 동안 뒤가 열린다
    k.room('c9', '천장이 낮은 갱', 78, 74, 44, 10, 1.2); k.link('l79', 'c9', [(95, 64), (93, 70), (86, 76)], 4.4)
    for x in (12, 21, 30, 38): k.put('mine_support', k.at(x, 5.2), 90, w=7.6)
    k.dress(('rubble_a', 16.6, 7.6, 20), ('rubble_b', 25.4, 1.4, 5)); k.candles((9.0, 1.4), (26.0, 1.2), (35.0, 8.8))
    k.f('x2', 'rubble', 4.0, 7.8, '무너진 벽감'); k.f('x2h', 'cache', 4.0, 7.8, '벽감 속 석관', hidden_by='x2')
    k.bells('c9', '천장이 낮은 갱', ['c9'], [('bell_c9', 41.0, 3.4)], k.upright(rng(3, 40, 18), 0.1) + k.lying(rng(8, 41, 22), [8.6]),
            [k.wave('near', 'lunger', 9, 38, 5, p=(24, 5), r=4.6), k.wave('cleared:0', 'husk', 9, 4, 5, left=4, delay=1.5, rear=1), k.wave('big', 'husk', 8, 20, 5)], dict(kinds=['husk', 'lunger'], n=11, row=5), mute_rear=True)
    # 아래층 계단 앞(비워 둔다) · 엘다의 비문으로 되돌아가는 지름길
    k.o = (0, 0); k.disc('c9s', (132, -80), 9.0, 'crypt'); k.zones.append(dict(id='c9s', name='아래층 납골 계단', areas=['c9s'], packs=0)); k.link('l9s', 'c9s', [(120, 79), (126, 79)])
    k.link('l96', 'c6', [(136, 74), (142, 66), (142, 58)], 4.2)
    k.door('sc_elda', (142, -64.6), 90, 4.2, 'back', '비문 앞으로 이어진 돌문을 밀었다', '아래쪽에서 걸어 잠갔다', frm=(140, -70))
    k.M.append(dict(id='next_floor', type='exit', to='dungeon_01_f2', at=k.m(131, 76.6), r=1.3, back_at=k.m(131, 80.6), name='아래층 납골 계단'))
    k.X.append(B.circle(k.m(131, 73.4), 3.0, 'prop', h=2.6)); k.candles((126.4, 82.6), (137.6, 83.4)); k.put('statue_buried', k.at(138.0, 78.6), 0, r=1.1, h=1.4)
    return k.out('dungeon_01', '잊힌 지하 묘소', spawn, ABOUT)


# ================================================================ 아래층 납골당
def _lower(B):
    k = Crypt(B)
    k.room('d0', '반 층 아래 납골 계단', 98, 82, 22, 20, 4); spawn = k.stair_up(8, 4.4, 'dungeon_01', '위층으로', arrive=[])
    k.dress(('column_stub', 16.6, 4.0, 0, 0.6), ('column_stub', 16.6, 16.0, 0, 0.6), ('rubble_a', 4.0, 15.0, 30), ('ash_kneel', 13.6, 6.6, 90)); k.candles((13.0, 2.6), (18.4, 6.4), (18.4, 13.6))
    # 10 이백 관의 방: 기둥 넷에 종 넷. 처음 열여섯은 등을 돌리고 문만 본다
    k.room('d10', '이백 관의 방', 130, 70, 56, 44, 7); k.link('m1', 'd10', [(118, 92), (133, 92)], 5.4)
    P = ((18, 12.4), (38, 12.4), (18, 31.6), (38, 31.6))
    for x, y in P: k.pil(x, y, 1.9)
    k.f('x0', 'remains', 6.4, 18.0, '목이 쉰 사제', '기도문을 새긴 판을 품에 안았다. 판의 마지막 줄만 거꾸로 새겨져 있다. 「일어나라」.', 40)
    k.f('x1', 'stele', 28, 5.0, '왕의 방패 일곱의 묘비', '「왕의 앞에 섰던 방패 일곱, 여기 왕의 발치에 눕는다.」 묘비 아래 관은 일곱인데, 뚜껑이 열린 것도 일곱이다.')
    k.candles((4.6, 9.6), (51.6, 9.6), (4.6, 34.6), (51.6, 34.6), (28, 40.4), (28, 20.0))
    sides = rng(6.0, 13.6, 5) + rng(23.2, 32.8, 6) + rng(42.4, 50.0, 5)
    cf = k.lying(sides, [8.6, 12.4, 16.2, 27.8, 31.6, 35.4]) + k.lying(rng(9.6, 46.4, 22), [39.6]) + k.lying(rng(9.6, 25.4, 9) + rng(30.6, 46.4, 9), [4.6]) + k.upright(rng(9, 47, 21), 0.1) + k.lying([15.4, 20.8, 35.4, 40.8], [22.0], 90) + k.lying(rng(24.2, 31.8, 5), [19.4, 24.8])
    k.bells('d10', '이백 관의 방', ['d10'], [('bell_d10a', 18, 35.0), ('bell_d10b', 18, 15.8), ('bell_d10c', 38, 15.8), ('bell_d10d', 38, 35.0)], cf,
            [k.wave('start', 'husk', 16, 12, 24, r=5.5, stand=1, work=1, face=(56, 22)), k.wave('bell:0', 'husk', 18, 30, 34), k.wave('bell:1', 'lunger', 14, 14, 10), k.wave('bell:2', 'husk_priest', 6, 46, 8),
             k.wave('bell:3', 'brute', 2, 30, 6, rank='elite', named='납골당 문지기 무리'), k.wave('bell:3', 'husk', 22, 28, 22, delay=2.0, hush=1)], dict(kinds=['husk', 'husk', 'lunger'], n=43, row=9))
    # 11 문지기의 숙소: 앉아 있는 이는 때리기 전에는 일어나지 않는다
    k.room('d11', '문지기의 숙소', 194, 84, 20, 16, 2); k.link('m2', 'd11', [(184, 92), (196, 92)])
    x, y = k.at(4.6, 4.8); k.lamp('lamp_mid', (x, y), '문지기의 숙소')
    k.dress(('ab_table', 14.0, 5.6, 0, 1.5, dict(h=0.9)), ('ab_bed', 17.4, 13.0, 90, 0.9, dict(h=0.6)), ('ab_bed', 17.4, 11.2, 90, 0.9, dict(h=0.6)), ('ab_shelf', 11.0, 0.9, 0, 0.9, dict(h=2.2)), ('ab_lampshelf', 15.6, 0.9, 0, 0.9, dict(h=2.0)), ('ab_urns', 2.6, 12.6, 20, 0.7), ('weapon_rack', 6.6, 14.6, 180, 0.8, dict(h=1.4)))
    k.candles((8.6, 1.6), (18.4, 8.0))
    k.f('x2', 'rubble', 3.6, 10.6, '무너진 납골 벽'); k.f('x2h', 'cache', 3.6, 10.6, '납골 벽 뒤 유골함', hidden_by='x2')
    k.f('x4', 'remains', 11.6, 6.0, '두 사람 몫의 상', '그릇 둘, 숟가락 둘. 한쪽만 닳았다. 마주 앉은 이는 문지기가 돌아오기를 아직 기다린다.', 0, look='none')
    k.bells('d11', '문지기의 숙소', ['d11'], [], k.lying(rng(4.0, 9.0, 4), [12.8]) + k.upright([6.0, 8.2], 15.9, 180),
            [k.wave('start', 'husk', 1, 14.0, 7.4, stand=1, sit=1, face=(14.0, 5.0), r=0.0, name='문지기를 기다리는 이'), k.wave('hit:0', 'husk', 5, 6, 12)], peace=True)
    # 12 안에서 잠근 문: 안쪽에서 문을 두드리는 이들
    k.room('d12', '안에서 잠근 문', 222, 85, 30, 14, 2); k.link('m3', 'd12', [(212, 92), (224, 92)])
    k.f('x3', 'stele', 5.0, 11.6, '날을 센 돌', '돌에 금을 그어 날을 셌다. 서른하나에서 멈췄다. 그 밑에 한 줄. 「문은 아직 잠겨 있음.」', 60)
    k.dress(('column_stub', 9.0, 4.0, 0, 0.6), ('column_stub', 19.0, 10.6, 0, 0.6), ('rubble_a', 13.4, 11.6, 10)); k.candles((12.4, 1.8), (25.4, 1.8), (25.4, 12.4))
    k.bells('d12', '안에서 잠근 문', ['d12'], [], k.lying(rng(3.4, 24, 9), [2.6]) + k.lying(rng(3.4, 24, 9), [12.0]) + k.upright(rng(4, 25, 9), 0.1),
            [k.wave('start', 'husk', 12, 26.4, 7, r=3.2, stand=1, work=1, knock=1, face=(30, 7)), k.wave('cleared:0', 'brute', 1, 15, 7, left=6, rank='elite'), k.wave('cleared:0', 'husk', 8, 6, 5, left=6, delay=3.0)], dict(kinds=['husk'], n=10, row=5), opens='bolt')
    k.D.append(dict(id='bolt', kind='seal', at=k.m(31.8, 7), yaw=_deg(0), w=4.6, name='안에서 잠근 문', say='문 앞에 매달린 이들을 모두 눕혀야 빗장이 빠진다', need='crypt_bolt', opened='안에서 걸어 잠갔던 빗장이 빠졌다'))
    # 13 문지기의 둥근 방
    k.o = (0, 0); k.disc('d13', (276, -92), 16.0, 'crypt'); k.zones.append(dict(id='d13', name='문지기의 둥근 방', areas=['d13'], packs=0)); k.link('m4', 'd13', [(250, 92), (264, 92)])
    ring = [[*k.m(276 + 15.7 * math.cos(math.radians(a)), 92 - 15.7 * math.sin(math.radians(a))), Y(90 + a) % 360, 1, 1.0] for a in range(25, 160, 9)]
    k.lm.append(dict(id='great_bell', look='great_bell', at=k.m(276, 81.6), r=2.2, h=5.0)); k.M.append(dict(id='boss_gate', type='gate', at=k.m(261, 92), w=5, name='보스방 문'))
    # 문지기는 아래로 가는 틈을 등지고 선다. 망자를 막는 사람이라 이 방의 관은 열리지 않는다(몬스터·보스 스레드와 맞춤)
    k.M.append(dict(id='boss', type='reward', reward='boss', at=k.m(286.4, 92), name='묘역의 문지기', flag='crypt_boss', look='coffin', cache_name='문지기가 지키던 관', mobs=[['gatekeeper', 'boss']]))
    k.candles((264.6, 86.4), (287.6, 84.4), (266, 101), (286, 103))
    k.rooms.append(dict(id='d13', name='문지기의 둥근 방', areas=['d13'], bells=[], coffins=ring, waves=[], sealed=True))   # 벽을 두른 관(열리지 않는다)
    k.lm.append(dict(id='descent', look='rift_crack', at=k.m(289.2, 92), r=2.4, h=0.4, solid=False, sealed=False, name='속삭이는 균열로 내려가는 틈'))
    k.M.append(dict(id='deeper', type='exit', to='rift_01', at=k.m(289.2, 92), r=2.0, look='descent', name='속삭이는 균열로 내려가는 틈'))
    k.rec('rec_1', 279.6, 104.0, '납골당 바닥 틈', '바닥 틈 아래로 불빛이 보인다. 이 아래에 묘소보다 더 오래된 묘역이 있다. 왕실의 문장이 새겨진 계단이 어둠 속으로 이어진다.')
    return k.out('dungeon_01_f2', '잊힌 지하 묘소 — 납골당', spawn, ABOUT)


def _deg(deg):
    """화면에서 지나가는 방향(0 = 오른쪽)을 지도 각도로(Kit.door와 같은 셈)."""
    a = math.radians(deg); p1 = q(math.cos(a), math.sin(a))
    return round(math.degrees(math.atan2(p1[1], p1[0])), 1)
