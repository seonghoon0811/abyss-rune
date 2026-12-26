"""깊은 던전 넷(광산·공방·속삭이는 균열·결정 균열) — 기획서 19 판 2 「던전_흐름·칸_도면」의 칸을 그대로 짓는다.

예전에는 DungeonGen이 시드로 방을 고리나 줄에 늘어놓았다(이름만 다르고 하는 일과 모양이 같았음). 이제 자리가 정해진 도면이고,
던전마다 방의 윤곽이 다르다: 광산 = 파 들어간 굴(울퉁불퉁) · 공방 = 자로 그은 여덟모 홀과 곧은 복도 · 속삭이는 균열 = 찢어진 틈 ·
결정 균열 = 한쪽(균열 가운데)으로 기운 결정 굴.
좌표·도우미는 crypt_maps.Crypt와 같다(x 오른쪽, y 아래, 미터, 화면 기준). 방 안 자리는 그 방 왼쪽 위에서 잰다."""
import math
import random

from abbey_maps import Y
from crypt_maps import Crypt, rng

# 벽에 붙이는 무더기: (모델, 벽을 따라, 벽에서 안쪽으로, 더할 각도, 막힘 반지름)
PILES = {
    # 광산
    'cart': [('mk_skip', -1.8, 1.5, 0, 0), ('ore_pile', 0.8, 0.7, 10, 0.9), ('mine_cart', 2.8, 1.5, 30, 0.8)],
    'vein': [('ore_vein', -1.4, 0.3, 0, 0), ('ore_vein', 1.5, 0.5, 40, 0), ('crystal_cluster_b', 0.2, 0.7, 20, 0.6), ('ore_pile', 3.0, 0.9, 0, 0.9)],
    'camp': [('log_bench', -1.6, 1.9, 20, 0.6), ('log_bench', 1.4, 2.1, -30, 0.6), ('fire_pit', 0.0, 3.0, 0, 0.7), ('sacks', -2.8, 0.7, 10, 0.6), ('barrel', 2.6, 0.6, 0, 0.4)],
    'powder': [('mk_kegrack', -1.2, 1.0, 0, 0), ('mr_keg', -2.9, 1.9, 0, 0), ('crate', 1.0, 0.7, 10, 0.5), ('crate', 1.9, 0.6, 60, 0.5), ('sacks', 3.0, 0.9, 0, 0.6)],
    'cage': [('cage', -1.6, 1.1, 0, 1.0), ('cage', 1.2, 1.2, 12, 1.0), ('weapon_rack', 3.6, 0.6, 0, 0.7)],
    'hoist': [('mk_winch', 0.0, 1.7, 0, 0), ('crate', -3.0, 0.8, 20, 0.5), ('sacks', 3.0, 0.8, 0, 0.6)],
    'desk': [('st_maptable', 0.0, 1.0, 0, 1.0), ('ledger_stone', 2.4, 1.2, 0, 0), ('crate', -2.0, 0.6, 15, 0.5), ('banner_pole', 3.4, 0.5, 0, 0.3)],
    # 공방
    'bins': [('ore_pile', -2.4, 0.8, 0, 0.9), ('crate', -0.6, 0.7, 0, 0.5), ('crate', 0.4, 0.7, 5, 0.5), ('ore_pile', 2.2, 0.9, 20, 0.9)],
    'pipe': [('great_conduit', 0.0, 0.6, 0, 0), ('conduit_frag', 3.6, 2.0, 40, 0)],
    'ledger': [('ab_shelf', -1.9, 0.5, 0, 0.9), ('ab_shelf', 1.9, 0.5, 0, 0.9), ('st_maptable', 0.0, 2.2, 0, 1.0)],
    'frame': [('rt_ring_inner', 0.0, 0.7, 0, 1.4), ('conduit_frag', 3.4, 1.4, 70, 0)],
    'press': [('st_sorter', -1.8, 1.0, 0, 1.0), ('st_sorter', 1.8, 1.0, 0, 1.0)],
    'shards': [('rt_shard', 0.0, 0.4, 0, 1.6)],
    # 균열
    'fire': [('fire_pit', 0.0, 2.6, 0, 0.7), ('log_bench', -1.6, 1.8, 30, 0.6), ('traveler_pack', 1.8, 1.4, 0, 0.6), ('sacks', -2.6, 0.7, 0, 0.6)],
    'spikes': [('rf_fin_a', -1.2, 1.0, 0, 1.6), ('twist_spike', 2.4, 0.9, 80, 0.6), ('twist_spike_b', 3.4, 1.3, 10, 0)],
    'roots': [('hang_roots', -1.6, 0.4, 0, 0), ('hang_roots', 2.0, 0.5, 80, 0), ('glow_shrooms', 0.2, 1.2, 0, 0)],
    'old': [('broken_column', -1.6, 1.0, 20, 0.6), ('rubble_b', 1.2, 0.5, 0, 0), ('conduit_frag', 3.4, 1.4, 60, 0)],
    'crystal': [('rc_columns', -1.4, 1.2, 0, 1.4), ('rc_blades', 1.9, 1.0, 0, 1.3), ('rc_crust', 0.4, 2.6, 0, 0)],
    'nest': [('rc_scale', 0.0, 1.6, 0, 1.9), ('crystal_cluster_b', 3.2, 0.8, 60, 0.6)],
}
SIDE = {'n': (0, 1, 0), 's': (0, -1, 180), 'w': (1, 0, 90), 'e': (-1, 0, 270)}


class Deep(Crypt):
    LOOK, POOL = 'mine', 0.8
    GLOW = True                                                  # 벽가 무더기 앞 바닥을 옅게 밝힌다(빛의 임자가 뚜렷한 곳은 끈다)

    def __init__(self, B, seed):
        super().__init__(B); self.rnd = random.Random(seed); self.frames, self.n_light = {}, 0; self.law = {}

    # ------------------------------------------------ 방: 윤곽 넷
    def outline(self, w, h, shape):
        a, b, R = w / 2, h / 2, self.rnd
        if shape == 'hall':
            k = min(w, h) * 0.16; return [(-a + k, -b), (a - k, -b), (a, -b + k), (a, b - k), (a - k, b), (-a + k, b), (-a, b - k), (-a, -b + k)]
        if shape == 'box': return [(-a, -b), (a, -b), (a, b), (-a, b)]
        if shape == 'cross':
            c, d = a * 0.42, b * 0.42; return [(-c, -b), (c, -b), (c, -d), (a, -d), (a, d), (c, d), (c, b), (-c, b), (-c, d), (-a, d), (-a, -d), (-c, -d)]
        n = 26; p0, p1 = R.uniform(0, 6.28), R.uniform(0, 6.28); out = []
        for i in range(n):
            t = math.tau * i / n; c, s = math.cos(t), math.sin(t); e = 0.62 if shape == 'dug' else 0.8
            x, y = a * math.copysign(abs(c) ** e, c), b * math.copysign(abs(s) ** e, s)
            if shape == 'dug': k = 0.92 + 0.05 * math.sin(3 * t + p0) + 0.04 * math.sin(7 * t + p1)
            elif shape == 'torn': k = (1.0 if i % 2 else 0.86) - 0.06 * math.sin(2 * t + p0)          # 들쭉날쭉 찢어진 가장자리
            else: k = 0.93 + 0.07 * math.sin(2 * t + p0); y += 0.10 * h * (x / a) * 0.5                 # 'lean' 한쪽으로 기운 굴
            out.append((x * k, y * k))
        return out

    def rm(self, id, name, x, y, w, h, shape, packs=0, gap=12, zone=True, **kw):
        self.o = (x, y); self.frames[id] = (x, y, w, h); cx, cy = self.at(w / 2, h / 2)
        pts = [(cx + a, cy - b) for a, b in self.outline(w, h, shape)]
        from abbey_maps import q
        self.A.append(self.B.poly([q(*p) for p in pts], self.LOOK, id=id))
        if zone: self.zones.append(dict(id=id, name=name, areas=[id], packs=packs, gap=gap, **kw))

    def go(self, id): self.o = self.frames[id][:2]

    def link(self, id, of, pts, w=4.6):
        self.way(id, [(x, -y) for x, y in pts], w, self.LOOK); self.join(of, id)

    # ------------------------------------------------ 꾸밈
    def pile(self, kind, side, x, y):
        """벽가 무더기. side = 어느 벽(n 위 · s 아래 · w 왼쪽 · e 오른쪽), (x, y) = 벽에 닿는 자리."""
        ix, iy, deg = SIDE[side]; tx, ty = (1, 0) if iy else (0, 1)
        for m, al, inn, d, r in PILES[kind]:
            p = (x + tx * al + ix * inn, y + ty * al + iy * inn)
            self.dress((m, p[0], p[1], deg + d, r))
        if self.LOOK == 'rift':                                  # 까닭 없는 자줏빛 동그라미가 바닥에 떠 보였다 → 결정이 박힌 자리 밑에만, 작게
            if kind == 'spikes': self.pool(x + tx * 2.4 + ix * 1.1, y + ty * 2.4 + iy * 1.1, 1.9, self.POOL * .6)
            elif kind in ('crystal', 'nest'): self.pool(x + tx * 1.9 + ix * 1.2, y + ty * 1.9 + iy * 1.2, 2.2, 100.4)
        elif self.GLOW and self.LOOK != 'mine' or kind in ('vein', 'camp'): self.pool(x + ix * 2.2, y + iy * 2.2, 3.4, self.POOL)   # 광산은 광맥과 모닥불 둘레만(임자 없는 빛 금지)
        if kind == 'vein':                                       # 두드리면 대답하는 광맥 벽(DeepLaws knock)
            a, b = self.m(x, y), self.m(x + ix, y + iy); self.law.setdefault('walls', []).append(dict(at=a, to=[round(b[0] - a[0], 3), round(b[1] - a[1], 3)]))

    def light(self, x, y, r=7.0, m=None):
        """작은 심연의 안전한 빛(잠식이 멎는 자리)."""
        i = self.n_light; self.n_light += 1
        self.M.append(dict(id='light_%d' % i, type='light', at=self.m(x, y), r=r))
        self.put(m or ('crystal_cluster_a' if i % 2 == 0 else 'crystal_cluster_b'), self.at(x, y), i * 67 % 360, r=0.8, h=1.8, pool=[r, 100.5])

    def lampat(self, id, x, y, name): self.lamp(id, self.at(x, y), name)

    def rew(self, id, reward, x, y, name, **kw): self.M.append(dict(id=id, type='reward', reward=reward, at=self.m(x, y), name=name, **kw))

    def exit(self, id, to, x, y, name, r=2.0, back=None, **kw):
        d = dict(id=id, type='exit', to=to, at=self.m(x, y), r=r, name=name, **kw)
        if back: d['back_at'] = self.m(*back)
        self.M.append(d)

    def gate(self, x, y): self.M.append(dict(id='boss_gate', type='gate', at=self.m(x, y), w=5, name='보스방 문'))
    def rest(self, x, y, name): self.M.append(dict(id='rest', type='rest', at=self.m(x, y), name=name)); self.lm.append(dict(id='rest_brazier', look='brazier', at=self.m(x + 2.6, y - 1.6), r=1.2, h=1.6, name='쉼터 화로'))

    def descent(self, x, y, name, to=''):
        self.lm.append(dict(id='descent', look='rift_crack', at=self.m(x, y), r=2.4, h=0.4, solid=False, sealed=not to, name=name))
        if to: self.exit('deeper', to, x, y, name, look='descent')

    def laws(self):
        """이 던전의 하나뿐인 규칙(src/sim/deep_laws.gd)."""
        if self.LOOK == 'mine': return dict(kind='knock', **self.law)
        if self.LOOK == 'vault':
            half, out = 2.6, []
            for p in self.P:
                if p['m'] != 'rt_vein': continue
                t = math.radians(p['yaw']); dx, dy = math.cos(t) * half, -math.sin(t) * half; x, y = p['at']
                out.append([[round(x - dx, 2), round(y - dy, 2)], [round(x + dx, 2), round(y + dy, 2)]])
            return dict(kind='edict', grooves=out)
        return dict(kind='hold', **self.law) if 'stones' in self.law else dict(kind='shadow', foes=self.deep)

    deep = False                                                  # 깊은 층: 적의 큰 공격도 그림자로 되풀이

    def done(self, id, name, depth, about, faction, boss, spawn, **kw):
        return dict(dict(_note='build_maps.py(deep_maps.py)로 만든 파일. 기획서 19 판 2의 칸', id=id, name=name, kind='dungeon', depth=depth, about=about, theme=self.LOOK, dark=self.LOOK == 'rift',
                         faction=faction, boss_name=boss, spawn=spawn, areas=self.A, blocks=self.X, landmarks=self.lm, markers=self.M, zones=self.zones, law=self.laws(), props=self.P, doors=self.D), **kw)


class Vault(Deep): LOOK, POOL = 'vault', 0.7
class Rift(Deep): LOOK, POOL = 'rift', -0.8


def build(B): return [_mine1(B), _mine2(B), _vault1(B), _vault2(B), _whisper1(B), _whisper2(B), _crystal1(B), _crystal2(B)]


# ================================================================ 무너진 룬 광산: 좁은 갱도로 이어진 굴. 깊어질수록 고대 도관을 파먹은 자리
MINE = '사슬 약탈단이 노예를 부려 룬 광맥을 캐던 갱도. 벽을 두드리면 벽 속에서 대답이 돌아온다.'


def rails(k, pts, n):
    """광차 길: 갱도를 따라 놓인 버팀목 틀과 빈 광차."""
    for i in range(n):
        t = (i + 0.5) / n * (len(pts) - 1); j = min(int(t), len(pts) - 2); f = t - j; a, b = pts[j], pts[j + 1]
        deg = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0])) + 90
        k.put('mine_support', (a[0] + (b[0] - a[0]) * f, -(a[1] + (b[1] - a[1]) * f)), deg, w=5.6)


def track(k, pts, bend=0.6, gaps=()):
    """바닥의 광차 선로(한 토막 2.4m). gaps = 뜯겨 나간 토막 번호. pts = 도면 전체 좌표."""
    n = 0
    for a, b in zip(pts, pts[1:]):
        L = math.dist(a, b); m = max(1, round(L / 2.4)); deg = math.degrees(math.atan2(-(b[1] - a[1]), b[0] - a[0])) + 90
        for i in range(m):
            f = (i + 0.5) / m; off = k.rnd.uniform(-bend, bend) * 3
            if n not in gaps: k.put('mine_rail', (a[0] + (b[0] - a[0]) * f, -(a[1] + (b[1] - a[1]) * f)), deg + off)
            n += 1


def _third(k):
    """2막 「깊이 판 자리」(q_m05b)와 부탁 「다 아는 얼굴」(q_s04). 셋째 갱도 어귀는 이 굴 동쪽 벽: 돌을 깨면 한 사슬에 묶인 넷이 앉아 있고 안쪽에 셋이 누워 있다.
    곡괭이를 놓지 못한 톨은 서쪽의 막힌 옆 갱도 앞에서 벽을 판다. 부탁을 들은 뒤에만 선다."""
    k.f('m05b_third', 'rubble', 23.4, 16.6, '무너진 셋째 갱도 어귀', flag='m05b_third')
    on = 'm05b_third&!q_m05b'
    for body, anim, x, y, tint, say in (('npc_f', 'sit_ground', 24.6, 15.0, [.52, .48, .44], ['물 좀 더 있어요?']), ('npc_m2', 'sit_ground', 25.4, 16.2, [.47, .47, .46], ['걸을 수 있소. 천천히 가면.']),
                                        ('npc_m4', 'sit_ground', 25.0, 17.6, [.5, .46, .42], ['등이 켜져 있다고요? 정말로요?']), ('npc_f3', 'tired', 23.8, 18.9, [.46, .48, .5], ['저분들도 데리고 올라가야 돼요.'])):
        k.person(body, anim, k.at(x, y), k.at(18.0, 15.6), name='셋째 갱도의 광부', tint=tint, routine=['tired'] if anim != 'tired' else ['look_around'], after=on, lines=say,
                 **(dict(talk='third_miner') if body == 'npc_f' else {}))
        k.P[-1].pop('r', None)   # 숨어 있을 때도 길을 막지 않게
    for body, clip, x, y, turn, tint in (('npc_m', 'death_a', 26.2, 18.4, 200, [.46, .44, .42]), ('npc_f2', 'death_b', 26.3, 19.9, 160, [.5, .47, .44]), ('npc_m2', 'death_a', 25.0, 21.0, 215, [.42, .42, .44])):   # 먼저 간 셋(움직이지 않음)
        c = k.at(x, y); a = math.radians(turn)
        k.person(body, clip, c, (c[0] + math.cos(a), c[1] + math.sin(a)), tint=tint, look=[1.2, 1.22, 1.25, .28, .25, .23], after='m05b_third'); k.P[-1]['wild'] = True; k.P[-1].pop('r', None)
    k.put('nm_shackles', k.at(25.0, 18.4), 30, w=1.1)
    k.rew('m05b_tol', 'named', 9.4, 9.0, '곡괭이를 놓지 못한 톨', need='s04_ask&!s04_tol', flag='s04_tol', mobs=[['miner', 'named', 'mn_tol'], ['miner', ''], ['miner', ''], ['miner', '']])


def _mine1(B):
    k = Deep(B, 21)
    # 1 갱구와 도르래: 쉬는 자리
    k.rm('m1', '갱구와 도르래', 0, 20, 30, 24, 'dug')
    k.put('mine_entrance', k.at(8.5, 1.0), 0, r=2.6, h=3.0); k.exit('back', 'under_01', 8.5, 5.4, '광부 야영지로', r=1.6, look='mine', arrive=list(B.MINE_DEEP_BACK)); spawn = k.m(10.0, 10.6)
    k.pile('hoist', 'n', 20.0, 1.8); k.pile('cart', 'w', 1.8, 15.0); k.dress(('lantern', 13.0, 7.2, 0), ('rubble_a', 22, 19, 30), ('ore_pile', 25.6, 7.4, 60, 0.9))
    k.rec('rec_0', 4.8, 9.6, '광부 조합 장부', '「셋째 갱도 밑에서 숨소리가 난다는 보고. 광맥이 진해졌다는 뜻이니 할당을 두 배로 올린다. 모르크.」 밑에 다른 글씨. 「다들 무서워하네. 며칠만 쉬게 해 주게. 단.」')
    # 2 첫 광맥 벽
    p = [(28, 32), (34, 30), (42, 29)]; k.rm('m2', '첫 광맥 벽', 40, 18, 32, 22, 'dug', 1); k.link('w12', 'm2', p); rails(k, p, 1)
    k.pile('vein', 'n', 9, 1.8); k.pile('vein', 'n', 20, 1.6); k.pile('vein', 's', 15, 20.0); k.dress(('mine_cart', 24, 12, 30, 0.8), ('rubble_a', 8, 14, 0))
    k.f('x0', 'remains', 26.4, 5.6, '사슬에 묶인 광부', '곡괭이를 쥔 손과 발목이 한 사슬에 묶였다. 사슬은 벽의 룬 광맥까지 이어져 있다.', 40)
    # 3 가라앉은 광차 길: 양쪽이 벽인 긴 굴
    k.rm('m3', '가라앉은 광차 길', 82, 22, 56, 14, 'dug', 2); k.link('w23', 'm3', [(70, 29), (85, 29)])
    for x in (9, 20, 31, 42): k.put('mine_support', k.at(x, 7), 90, w=9.6)
    k.dress(('mine_cart', 14, 5.0, 88, 0.8), ('mine_cart', 27, 9.6, 95, 0.8), ('mine_cart', 47, 4.8, 80, 0.8), ('ruin_beam', 36.6, 9.8, 20)); k.pile('vein', 'n', 36, 1.6); k.pile('cart', 's', 21, 12.4)
    track(k, [(58, 31), (74, 29.4), (112, 29.4), (136, 29), (158, 29)], gaps=(9, 10, 18, 25, 26, 33))   # 첫 굴에서 물막이까지 한 줄로
    # 4 막힌 물막이
    k.rm('m4', '막힌 물막이', 146, 18, 26, 22, 'dug', 1); k.link('w34', 'm4', [(136, 29), (149, 29)])
    k.dress(('rubble_b', 20, 7, 80), ('rubble_b', 21, 14, 100), ('boulder_big', 21.6, 10.4, 0, 1.2), ('ruin_beam', 17, 12, 50), ('cave_pool', 8.5, 15.6, 20, 0, dict(w=9, pool=[4.4, 100.6]))); k.pile('hoist', 'n', 11, 1.8)
    k.f('x1', 'rubble', 23.0, 5.8, '막힌 물막이 돌 틈'); k.f('x1h', 'cache', 23.0, 5.8, '갱도에 묻힌 광차', hidden_by='x1')
    # 5 쉼터 칸(귀환 등불)
    k.rm('m5', '쉼터 칸', 152, 50, 20, 16, 'dug'); k.link('w45', 'm5', [(160, 38), (162, 44), (162, 53)], 4.2)
    k.lampat('lamp_mid', 6.6, 6.4, '쉼터 칸'); k.pile('camp', 'n', 12, 1.8); k.f('x2', 'stele', 16.4, 10.0, '갱도 표석', '「셋째 갱도. 광맥이 숨 쉼. 들어가지 말 것.」 그 위로 감독관 인장을 눌러 지운 자국.', look='stele_ledger')
    # 6 금 셋 새긴 벽
    k.rm('m6', '금 셋 새긴 벽', 150, 78, 28, 24, 'dug', 1); k.link('w56', 'm6', [(162, 64), (163, 72), (163, 81)], 4.2)
    k.pile('vein', 'e', 26.0, 9); k.pile('vein', 'w', 2.0, 15); k.dress(('rift_crack', 14, 12, 30), ('rubble_a', 8, 18, 0), ('rubble_a', 20, 17, 70))
    k.f('x3', 'rubble', 5.4, 6.6, '막힌 옆 갱도'); k.f('x3h', 'remains', 5.4, 6.6, '갇힌 광부들', '셋이 서로 기대어 굳었다. 벽에 손톱으로 센 날이 열하루다. 맞은편 벽에는 바깥에서 파고 들어온 자국이 있다. 한 뼘만 더 팠으면 뚫렸다.', hidden_by='x3', flag='s04_three')
    _third(k)
    # 7 울리는 빈 굴: 가장 넓은 굴
    k.rm('m7', '울리는 빈 굴', 94, 66, 44, 38, 'dug', 2, 14); k.link('w67', 'm7', [(152, 90), (144, 88), (135, 86)])
    k.pil(16, 14, 1.9); k.pil(29, 23, 2.1); k.pil(14, 28, 1.3)
    k.pile('cart', 'n', 22, 2.2); k.pile('vein', 'e', 41.6, 13); k.pile('cage', 'w', 2.8, 20); k.dress(('ore_pile', 24, 10, 0, 0.9), ('ore_pile', 34, 30, 40, 0.9), ('ore_pile', 8, 11, 80, 0.9), ('rubble_a', 22, 30, 0))
    k.rew('b1', 'rune_altar', 33.6, 8.6, '룬 제단')
    track(k, [(130, 80), (116, 84), (100, 85), (84, 85), (70, 87), (57, 84), (43, 82)], gaps=(3, 8, 9, 15, 22))   # 빈 굴에서 수직갱까지
    # 8 봉인된 균열 앞: 벽을 막은 고대 금속판
    k.rm('m8', '봉인된 균열 앞', 54, 72, 28, 24, 'dug'); k.link('w78', 'm8', [(97, 86), (88, 85), (79, 84)])
    k.dress(('great_conduit', 14, 2.6, 0), ('conduit_frag', 6.4, 8.4, 60), ('conduit_frag', 21.4, 18.6, 10), ('rt_vein', 13.6, 12, 20)); k.pool(14, 5, 4.6, 0.9); k.pile('hoist', 'w', 2.2, 14.6)
    k.f('x4', 'remains', 20.6, 7.6, '감독관의 사환', '장부 한 쪽. 「오늘 할당을 못 채운 자 넷, 광맥에 넣음.」 그 밑에 떨리는 글씨. 「다음은 나다.」', 300)
    k.rew('guardian', 'named', 14.0, 11.0, '수직갱을 떠받치는 자', mobs=[['brute', 'named', 'hold_prop'], ['lunger', ''], ['lunger', '']])
    # 아래로: 승강 바구니
    k.rm('m9', '수직갱 입구', 26, 72, 20, 18, 'dug'); k.link('w89', 'm9', [(57, 84), (50, 82), (43, 81)], 4.2)
    k.put('mine_entrance', k.at(8.0, 0.6), 0, r=2.6, h=3.0); k.exit('next_floor', 'dungeon_02_f2', 8.0, 4.8, '아래층으로 내려가는 수직갱', r=1.5, back=(9.4, 9.6)); k.pile('cart', 'e', 18.4, 12.6)
    # 곁길: 위층 화약고. 물막이로 돌아가지 않고 첫 굴로 이어진다
    k.rm('m10', '위층 화약고', 50, 44, 24, 18, 'box', 0, faction='raiders'); k.link('w10a', 'm10', [(56, 38), (57, 47)], 4.0); k.link('w10b', 'm8', [(64, 60), (66, 67), (67, 75)], 4.0)
    k.pile('powder', 'n', 6.6, 0.8); k.pile('powder', 'n', 16.6, 0.8); k.pile('cage', 'w', 0.8, 10.6); k.dress(('lantern', 12, 8, 0), ('fire_pit', 18.4, 11.6, 0, 0.7), ('log_bench', 18.4, 14, 0, 0.6))
    k.rew('b0', 'elite_chest', 12, 9.6, '화약고를 지키는 약탈단', mobs=[['raider', 'elite'], ['raider', ''], ['raider', ''], ['xbow', ''], ['xbow', '']])
    k.f('x5', 'remains', 20.8, 5.0, '화약 상자 곁의 짐', '빈 화약 상자에 약탈단 낙인. 안쪽 뚜껑에 「목책으로 보낼 것. 브렌」.')
    k.door('sc_powder', (66.0, -65.0), 90, 4.0, 'back', '화약통을 밀어 길을 열었다', '저쪽에서 화약통으로 막아 놓았다', frm=(66.0, -61.0))
    return k.done('dungeon_02', '무너진 룬 광산', '지하', MINE, 'miners', '갱도의 감독관 모르크', spawn)


def _mine2(B):
    k = Deep(B, 22)
    k.rm('n0', '승강 바구니 바닥', 0, 8, 22, 20, 'dug')
    k.put('mine_entrance', k.at(8.0, 0.8), 0, r=2.6, h=3.0); k.exit('back', 'dungeon_02', 8.0, 5.0, '위층으로', r=1.5, look='mine'); spawn = k.m(9.6, 9.8)
    k.pile('hoist', 'e', 20.4, 7.4); k.rec('rec_0', 5.0, 14.0, '수직갱 벽의 긁힌 글', '바구니 줄이 끊긴 날, 아래에서 자줏빛이 올라왔다. 우리는 바구니를 다시 내리지 않았다.')
    # 9 버팀목 숲
    k.rm('n1', '버팀목 숲', 34, 2, 48, 32, 'dug', 2); k.link('u01', 'n1', [(19, 18), (28, 18), (37, 18)])
    for i, (x, y) in enumerate([(9, 9), (17, 8), (25, 9), (33, 8), (40, 11), (13, 16), (21, 17), (30, 16), (38, 19), (11, 24), (20, 25), (29, 24)]): k.dress((('mk_crib', 'mk_props', 'mine_support')[i % 3], x, y, (i * 47) % 40 - 20, 0 if i % 3 < 2 else 0.4))
    k.dress(('ruin_beam', 16, 20, 40), ('ruin_beam', 34, 13, 100), ('rubble_b', 25, 21, 0)); k.pile('vein', 'n', 21, 2.0); k.pile('cart', 's', 34, 29.4)
    k.f('x0', 'rubble', 6.0, 13.0, '무너진 버팀목'); k.f('x0h', 'cache', 6.0, 13.0, '버팀목 밑에 깔린 광차', hidden_by='x0')
    # 쉼: 숯으로 덧쓴 말뚝
    k.rm('n2', '깊은 갱도 등불', 94, 8, 20, 18, 'dug'); k.link('u12', 'n2', [(80, 18), (88, 17), (97, 17)], 4.4)
    k.lampat('lamp_mid', 7.0, 7.0, '깊은 갱도 등불'); k.pile('camp', 'e', 18.4, 8.6); k.f('x1', 'stele', 12.0, 3.4, '갱도 경계 말뚝', '「이 아래 채굴 금지. 광맥이 숨 쉼.」 누군가 그 위에 숯으로 「할당량」이라고 덧썼다.', look='stele_ledger')
    # 11 가루의 막장(곁길)
    k.rm('n3', '가루의 막장', 126, 0, 32, 30, 'dug', 1); k.link('u23', 'n3', [(112, 17), (120, 16), (129, 15)], 4.2)
    k.pil(16, 15, 2.2); k.pile('vein', 'n', 14, 2.0); k.pile('vein', 'e', 30, 14); k.pile('vein', 's', 15, 27.6); k.dress(('ore_pile', 8, 8, 0, 0.9), ('ore_pile', 24, 22, 60, 0.9))
    k.rew('b0', 'named', 22.6, 10.6, '이름 있는 광부의 막장')
    # 12 불 꺼진 채굴장: 벌어진 큰 구덩이, 도관이 드러남
    k.rm('n4', '불 꺼진 채굴장', 78, 42, 54, 44, 'dug', 3, 14); k.link('u24', 'n4', [(104, 24), (104, 34), (104, 46)], 5.0)
    k.pil(15, 14, 2.0); k.pil(38, 14, 1.6); k.pil(18, 31, 1.4); k.pil(37, 31, 2.2)
    k.dress(('great_conduit', 27, 19.4, 18), ('great_conduit', 24.6, 24.0, 200), ('conduit_frag', 34, 22, 40), ('mine_cart', 11, 22, 80, 0.8), ('scaffold', 45.6, 21, 90, 1.6), ('rubble_b', 27, 33, 10)); k.pool(27, 22, 5.4, 0.9)
    k.pile('cage', 'w', 3.0, 17); k.pile('vein', 'n', 14, 2.6); k.pile('hoist', 's', 28, 41.0); k.pile('cart', 'e', 51, 28)
    k.f('x2', 'remains', 8.6, 30.0, '사슬에 묶인 채 죽은 노예', '발목의 룬 사슬은 아직 따뜻하다. 사슬이 먼저 그를 놓지 않았다.')
    k.rew('b1', 'elite_chest', 44.0, 34.0, '정예 무리')
    track(k, [(125, 66), (110, 68), (92, 66), (78, 64), (62, 64), (40, 62), (24, 62)], gaps=(4, 5, 11, 17, 18, 26, 33))   # 채굴장에서 모르크 앞까지
    # 무너진 승강장(쉼)
    k.rm('n5', '무너진 승강장', 46, 54, 20, 18, 'dug'); k.link('u45', 'n5', [(81, 64), (72, 64), (63, 63)])
    k.rest(9.0, 9.6, '무너진 승강장'); k.pile('hoist', 'n', 9, 1.6); k.f('x3', 'remains', 15.6, 12.6, '감독관의 장부', '마지막 장. 「광맥이 노래한다. 노예들이 따라 부른다. 나도 들린다.」')
    # 13 모르크의 채굴장
    k.rm('n6', '모르크의 채굴장', -6, 44, 40, 36, 'dug'); k.link('u56', 'n6', [(49, 63), (40, 62), (31, 62)], 5.0); k.gate(40.0, 18.0)
    k.pil(11, 9, 1.4); k.pil(29, 28, 1.4)
    k.pile('cart', 'n', 20, 2.0); k.pile('cage', 's', 17, 33.6); k.pile('vein', 'w', 2.2, 17); k.dress(('great_conduit', 28, 3.8, 0))
    k.rew('boss', 'boss', 17.0, 18.0, '갱도의 감독관 모르크', flag='m05b_mork'); k.lm.append(dict(id='boss_altar', look='altar', at=k.m(7.4, 22.0), r=2.0, h=2.0, name='무너진 채굴 제단'))
    k.f('m05b_vein', 'stele', 6.4, 13.0, '휘어진 광맥', '광맥은 곧게 뻗는 법인데, 여기서는 굵은 줄도 가는 줄도 모두 아래로 휘어 있다. 휜 자리마다 결이 늘어나 있다. 무언가에 끌려간 자국이다.', 90, look='stele_ledger', flag='rub_vein')
    k.f('s11_frost', 'remains', 14.0, 27.6, '서리 앉은 쇳조각', '바닥에 푸르스름한 쇳조각이 박혀 있다. 둘레에 서리가 앉았고, 손에 쥐어도 녹지 않는다.', 20, flag='item_frost')
    k.descent(9.4, 29.0, '결정 균열로 내려가는 틈', 'rift_02')
    k.rec('rec_1', 33.0, 8.0, '약탈단 감독의 쪽지', '노예 열둘을 새 갱도에 넣었다. 나온 건 넷. 광맥이 사람의 룬을 먹는다는 소문은 입 밖에 내지 마라. 목책에 노예는 아직 많다. 브렌.')
    return k.done('dungeon_02_f2', '무너진 룬 광산 — 깊은 갱도', '지하', MINE, 'miners', '갱도의 감독관 모르크', spawn)


# ================================================================ 가라앉은 룬 공방: 곧은 복도와 여덟모 작업 홀. 아직 근무 중
VAULT = '땅에 묻힌 고대의 공방. 파수병들은 주인이 사라진 줄 모르고 팔백 년째 규정대로 일한다.'


def cols(k, xs, ys, r=0.9):
    for y in ys:
        for x in xs: k.pil(x, y, r)


def _vault1(B):
    k = Vault(B, 31)
    # 1 발굴지 문틀
    k.rm('v1', '발굴지 문틀', 0, 12, 24, 20, 'hall')
    k.put('vault_door', k.at(8.0, 0.4), 0, r=2.6, h=4.0); k.exit('back', 'under_01', 8.0, 4.6, '고대 석축으로', r=1.6, look='vault', arrive=list(B.VAULT_DOOR_BACK)); spawn = k.m(9.6, 9.8)
    k.dress(('scaffold', 19.2, 4.0, 20, 1.6), ('crate', 17.0, 6.8, 10, 0.5), ('lantern', 15.4, 6.0, 0), ('dirt_heap', 4.2, 15.6, 30)); k.rec('rec_0', 18.6, 13.4, '공방 명령판', '제7 파수병에게. 태양 룬 공급 끊김. 봉인 절차 유지. 공방장이 돌아올 때까지 누구도 들이지 말 것. 명령판의 날짜는 수백 해 전이다.')
    # 2 대기실: 앉은 채 굳은 손님들
    k.rm('v2', '대기실', 36, 5, 46, 32, 'hall', 1); k.link('w12', 'v2', [(22, 22), (39, 22)], 5.0)
    cols(k, (12, 34), (9, 23), 1.1)
    for y in (12.4, 16.6, 20.8):
        for i, x in enumerate((17.4, 21.0, 25.0, 28.6)): k.dress(('st_ringseat', x, y, 0, 0.7), (('ash_huddle', 'ash_kneel')[(i + int(y)) % 2], x, y + 0.2, 0))
    for x, y in ((12, 11), (34, 11), (12, 25), (34, 25), (23, 27)): k.pool(x, y, 4.0, 0.8)
    k.pile('ledger', 'n', 23, 0.8); k.pile('pipe', 'w', 1.0, 22); k.f('x0', 'remains', 25.0, 25.6, '굳은 손님의 번호표', '쥐고 있는 쇠 번호표. 「9번」. 지금 부르는 번호는 8번이다.')
    # 3 접수대 복도
    k.rm('v3', '접수대 복도', 94, 14, 50, 14, 'box', 1); k.link('w23', 'v3', [(80, 21), (97, 21)], 5.0)
    for x in (9, 41): k.dress(('wk_counter', x, 2.6, 0)); k.pool(x, 5.0, 3.0, 0.8)
    for x in (18.4, 31.6): k.dress(('wk_rack', x, 1.2, 0)); k.pool(x, 3.4, 2.6, 0.7)
    k.dress(('ledger_stone', 25, 9.6, 90), ('conduit_frag', 45, 10.6, 20)); k.f('x1', 'stele', 25.0, 1.4, '접수대 규정판', '「서류는 한 번에 한 장. 되돌려 보낸 신청은 새 번호를 받을 것.」', look='stele_ledger')
    # 4 첫 작업장
    k.rm('v4', '첫 작업장', 156, 4, 42, 36, 'cross', 2); k.link('w34', 'v4', [(142, 21), (159, 21)], 5.0)
    k.pile('frame', 'n', 21, 0.9)
    # 명판의 네 공정이 왼쪽에서 오른쪽으로: 분쇄, 정제, 각인, 조립. 뒷벽을 따라 홈통이 잇는다
    k.dress(('wk_crush', 4.6, 15.4, 0), ('wk_line', 9.8, 14.4, 0), ('wk_refine', 15.4, 15.6, 0), ('wk_engrave', 27.4, 15.4, 0), ('wk_line', 32.2, 14.4, 0), ('wk_rig', 37.4, 15.4, 0), ('wk_rack', 15.4, 1.6, 0), ('wk_rack', 26.8, 1.6, 0), ('ore_pile', 2.2, 18.4, 20, 0.9), ('crate', 31.0, 16.6, 15, 0.5), ('crate', 31.9, 16.4, 60, 0.5))
    k.dress(('rt_vein', 21, 18, 0), ('rt_vein', 21, 24, 90), ('rt_core', 21, 12, 0, 0.9)); k.pool(21, 13.6, 4, 0.9)
    for x in (4.4, 15.4, 27.4, 37.4): k.pool(x, 16.4, 3.4, 0.8)
    k.pool(21, 28, 4.0, 0.8)
    k.f('x2', 'remains', 27.4, 27.0, '공방 견습공', '각인 바늘을 쥔 손이 바닥 도관 홈에 박혀 있다. 홈은 반쯤만 막혔다.')
    k.f('x3', 'stele', 14.8, 6.0, '공정 명판', '「분쇄, 정제, 각인, 조립. 태양 룬 없이 가동하지 말 것.」 명판의 룬은 아직 미세하게 따뜻하다.', look='stele_ledger')
    # 5 규정 보관실(곁길): 벽에 규정판 서른
    k.rm('v5', '규정 보관실', 166, -30, 24, 22, 'hall'); k.link('w45', 'v5', [(177, 7), (177, -11)], 4.4)
    k.lampat('lamp_mid', 7.0, 12.0, '규정 보관실')
    for x in (7.6, 16.4): k.dress(('wk_rack', x, 1.3, 0)); k.pool(x, 3.4, 2.4, 0.7)
    # 6 식은 빛 도관실
    k.rm('v6', '식은 빛 도관실', 158, 52, 38, 34, 'hall', 2); k.link('w46', 'v6', [(177, 37), (177, 55)], 5.0)
    for y in (8, 26): k.dress(('great_conduit', 11, y, 0), ('great_conduit', 27, y, 180)); k.box(k.at(11, y), 10.4, 1.8, 0, 1.4); k.box(k.at(27, y), 10.4, 1.8, 0, 1.4)
    k.dress(('wk_refine', 9.6, 16.4, 0), ('wk_line', 25.0, 16.8, 0), ('wk_line', 31.0, 16.8, 0), ('conduit_frag', 19.6, 29, 80)); k.pool(19, 21, 4.0, 0.8); k.rew('b0', 'rune_altar', 19.0, 25.0, '룬 제단')
    k.f('x4', 'rubble', 33.6, 5.2, '무너진 도관 덮개'); k.f('x4h', 'cache', 33.6, 5.2, '덮개 밑 룬 공구함', hidden_by='x4')
    # 7 시험장 관람석: 긴 회랑. 아래 시험장으로 내려가는 승강로
    k.rm('v7', '시험장 관람석', 88, 58, 56, 20, 'box', 2); k.link('w67', 'v7', [(160, 69), (141, 69)], 5.0)
    for x in range(8, 52, 5): k.dress(('st_ringseat', x, 5.0, 0, 0.7), ('st_ringseat', x + 1.2, 8.2, 0, 0.7))
    for x in (7, 21, 35, 49): k.pool(x, 13.4, 4.2, 0.8)
    k.dress(('wk_rig', 28.0, 14.6, 0)); k.pile('pipe', 'n', 14, 0.8); k.pile('pipe', 'n', 40, 0.8); k.f('x5', 'remains', 28.0, 4.0, '설계실 서기의 자리', '도면 한 장. 거대한 원통이 땅 밑 깊이 꽂혀 있고, 맨 아래에 태양 문양이 있다. 그 문양을 아래로 당기는 화살표가 그려져 있다.')
    # 승강로
    k.rm('v8', '하층 승강로', 50, 56, 26, 24, 'hall'); k.link('w78', 'v8', [(91, 68), (73, 68)], 5.0)
    k.put('vault_door', k.at(12.0, 0.4), 0, r=2.6, h=4.0); k.exit('next_floor', 'dungeon_03_f2', 12.0, 4.6, '하층으로 내려가는 승강로', r=1.6, back=(13.4, 9.8)); cols(k, (5, 21), (15,), 1.0)
    k.go('v7'); k.rew('guardian', 'named', 9.0, 10.0, '하층 승강로 파수병', mobs=[['warden', 'named', 'post_lift'], ['drone', ''], ['drone', ''], ['resonator', '']]); k.go('v8')        # 계단 32m 안에는 무리가 서지 않는다(spawner entrance_clear) → 승강로로 가는 길목
    # 곁길: 감독관이 문을 닫으러 가던 길. 승강로에서 대기실로 이어지는 지름길
    k.link('w82', 'v8', [(63, 59), (62, 48), (60, 35)], 4.2); k.door('sc_lift', (61.6, -46.0), 90, 4.2, 'back', '감독 회랑의 빗장을 풀었다', '안쪽에서 빗장을 질러 놓았다', frm=(62.0, -51.0))
    k.o = (0, 0); k.f('x6', 'rubble', 63.0, 53.4, '내려앉은 감독 회랑'); k.f('x6h', 'remains', 63.0, 53.4, '회랑에 깔린 감독관', '손에 든 열쇠판에 공방장의 인장. 그는 문을 닫으러 가던 길이었다.', hidden_by='x6')
    return k.done('dungeon_03', '가라앉은 룬 공방', '지하', VAULT, 'vault', '공방의 파수 거상', spawn)


def _seventh(k):
    """3막 부탁 「제7호에게」(q_s05). 보스 문 앞 방에 제7호가 공방장 방의 문을 막고 서 있고, 그 안에 도장 찍힌 기록판이 있다.
    기록판을 집으면(item_seal7) 싸우던 제7호가 무기를 내리고 제자리로 돌아가고, 말을 마치면(s05_seven) 선 채로 멈춘다. 쓰러지지는 않는다: 생명이 다하면 40초쯤 멈췄다가 다시 막아 선다. 그 틈에 방에 들어갈 수 있다."""
    k.rm('h14', '공방장 방 앞', 46, 56.5, 15, 18, 'box'); k.o = (0, 0)
    a, b = k.m(53.5, 62.5), k.m(57.5, 68.5)
    k.rew('s05_post', 'named', 53.5, 62.5, '공방의 파수병 제7호', need='s05_ask', ease='item_seal7', end='s05_seven', mobs=[['warden', 'named', 'vt_seven']],
          face=round(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), 1))
    for x, y in ((48.6, 58.4), (58.6, 58.4)): k.pil(x, y, 0.8)
    k.pool(53.5, 63.5, 4.4, 0.9); k.pool(50.0, 72.4, 3.0, 0.8); k.pool(58.6, 72.0, 2.6, 0.8)
    # 벽 쪽으로 치워 둔 사람들: 남쪽 벽을 따라 누운 셋과 발치에 모아 둔 짐
    for body, clip, x, y, turn, tint in (('npc_m2', 'death_a', 49.2, 72.6, 84, [.46, .42, .36]), ('npc_m', 'death_b', 51.6, 72.8, 92, [.36, .36, .38]), ('npc_f2', 'death_a', 54.0, 72.6, 88, [.30, .29, .28])):
        c = k.at(x, y); t = math.radians(turn)
        k.person(body, clip, c, (c[0] + math.cos(t), c[1] + math.sin(t)), tint=tint, look=[1.1, 1.1, 1.12, .28, .26, .24]); k.P[-1]['wild'] = True; k.P[-1].pop('r', None)
    k.dress(('traveler_pack', 48.4, 70.2, 30), ('lantern', 49.8, 69.9, 0), ('traveler_pack', 56.4, 73.2, 160), ('sacks', 58.2, 73.2, 20, 0.6), ('crate', 59.9, 73.0, 12, 0.5), ('conduit_frag', 59.4, 59.6, 70))
    k.f('s05_row', 'remains', 52.6, 70.4, '벽 쪽에 치워 둔 사람들', '셋이 벽을 따라 나란히 누웠다. 짐은 따로 모아 두었다. 맨 안쪽 사람은 옷이 삭아 손만 대도 부서진다. 이쪽 사람은 발굴꾼 차림이다.')
    # 공방장 방
    k.rm('h15', '공방장 방', 45.5, 31, 16, 17.5, 'hall'); k.link('u1415', 'h15', [(53.5, 59), (53.5, 46)], 4.2); k.o = (0, 0)
    k.dress(('ab_desk', 53.5, 34.6, 0, 1.0), ('ab_shelf', 57.0, 32.0, 0, 0.9), ('ab_shelf', 46.6, 41.0, 90, 0.9), ('ab_bed', 59.4, 38.6, 90, 1.1), ('nm_w_tools', 49.8, 32.6, 0, 0.8),
            ('st_sorter', 47.4, 44.6, 60, 1.0), ('conduit_frag', 59.0, 44.4, 20), ('crate', 60.0, 42.4, 8, 0.5), ('ledger_stone', 56.4, 36.0, 12))
    k.pool(53.5, 36.0, 4.2, 0.95); k.pool(49.8, 34.4, 3.2, 0.95); k.pool(48.2, 41.0, 2.8, 0.8); k.pool(58.6, 40.4, 2.8, 0.8)
    k.f('s05_seal', 'stele', 54.0, 36.4, '도장 찍힌 기록판', '「제7호에게는 금방 다녀온다고 했다. 혹시 내가 못 돌아오면 이 기록이 마지막 명령이다. 제7호의 근무를 끝낸다.」 공방장의 도장이 찍혀 있다.', look='stele_ledger', flag='item_seal7')
    k.f('s05_tools', 'remains', 49.8, 34.4, '공방장의 연장 걸이', '집게와 끌, 바늘이 큰 것부터 걸려 있다. 먼지가 손가락 마디만큼 쌓였다. 넷째 자리가 비었는데 그 자리에만 먼지가 없다.')
    k.f('s05_log', 'remains', 57.6, 40.6, '머리맡의 일지', '「막내가 어젯밤에 톱을 들고 나가 안 들어왔다. 며칠째 무슨 소리가 들린다며 잠을 못 자더니. 찾아도 혼내지 말 것.」')


def _ducts(k):
    """점등사 부탁 「반만 남은 설계」(q_c03). 고대 도관 셋을 찬 것부터 데우고 나서 글자를 뜬다. 눈으로 가린다: 서리 앉은 것 · 맨 관 · 속불이 비치는 것.
    놓인 차례(왼쪽부터 미지근한 것, 김 나는 것, 서리 앉은 것)는 데우는 차례와 다르다. 부탁을 안 받은 사람에게는 글판과 그릇만 있는 곁방."""
    k.rm('h16', '도관 데우는 방', 152, 51, 28, 26, 'hall', 1); k.link('u1116', 'h16', [(143, 65), (155, 65)], 5.0); k.o = (0, 0)
    for x, st, hot, pan in ((159.0, 'mild', 'c03_hot2', 'duct_b'), (166.0, 'hot', 'c03_hot3', 'duct_c'), (173.0, 'cold', 'c03_hot1', 'duct_a')):
        c = k.at(x, 53.4)
        if st == 'hot': k.put('nm_w_duct_hot', c, 0, r=1.0, h=2.7)
        else: k.put('nm_w_duct_' + st, c, 0, r=1.0, h=2.7, until=hot); k.put('nm_w_duct_hot', c, 0, after=hot)
        k.lm.append(dict(id=pan, look='kiln', at=k.m(x, 54.02), r=0.5, h=0.6, solid=False, flag=hot, name='도관 불판'))
    for x, id, n, v, fl in ((159.0, 'c03_b', '미지근한 도관', 'c03_mild', 'c03_hot2'), (166.0, 'c03_c', '김이 나는 도관', 'c03_warm', 'c03_hot3'), (173.0, 'c03_a', '서리 앉은 도관', 'c03_cold', 'c03_hot1')):
        k.M.append(dict(id=id, type='interact', what='beacon', at=k.m(x, 55.6), yaw=45, name=n, vigil=v, flag=fl, after='c03_ask', block=0))
    for x in (162.5, 169.5): k.dress(('rt_vein', x, 58.0, 90), ('conduit_frag', x, 53.0, 90))
    k.pool(159.0, 56.0, 2.8, 0.8); k.pool(166.0, 56.0, 3.2, 1.0); k.pool(173.0, 56.0, 2.8, 0.7); k.pool(166.0, 68.0, 4.4, 0.9); k.pile('ledger', 'e', 179.2, 67); k.pile('press', 's', 160.0, 76.0)
    k.f('c03_plate', 'stele', 157.4, 61.4, '도관 앞의 글판', '「식은 것부터 데운다. 데우는 동안은 읽지 않는다. 다 데웠으면 한 번만 읽는다.」', look='stele_ledger')
    k.f('c03_read', 'stele', 172.6, 72.0, '불이 켜진 글판', '글자 셋이 켜졌다. 그 밑에 「값을 물릴 수 없는 등이니 만들지 말 것. 탑의 학파.」 더 밑에 다른 글씨로 「하나 만들어 봄. 손이 따뜻함.」', look='stele_ledger', flag='c03_got', after='c03_hot3')


def _vault2(B):
    k = Vault(B, 32)
    k.rm('h0', '승강로 바닥', 0, 6, 24, 20, 'hall')
    k.put('vault_door', k.at(8.0, 0.4), 0, r=2.6, h=4.0); k.exit('back', 'dungeon_03', 8.0, 4.6, '위층으로', r=1.6, look='vault'); spawn = k.m(9.6, 9.8)
    k.pile('pipe', 'e', 23.0, 12); k.rec('rec_0', 5.0, 14.6, '냉각실 기록판', '핵 온도가 내려가지 않는다. 태양 룬이 없는데도 핵은 무언가를 먹고 있다. 아래에서 올라오는 무언가를.')
    # 8 부서진 제3호(곁길)
    k.rm('h8', '부서진 제3호', 40, -30, 30, 28, 'hall', 1); k.dress(('rt_ring_gate', 15, 5.6, 0, 2.2), ('wk_rig', 15, 12.4, 0), ('conduit_frag', 20, 16, 50), ('conduit_frag', 9.4, 18, 0)); k.pool(15, 12, 4.4, 0.9); k.dress(('wk_rack', 6.4, 8.0, 0))
    k.rew('b0', 'named', 15.0, 18.0, '제3호를 고치는 파수병'); k.f('x0', 'stele', 23.6, 7.0, '파수병 정비 기록판', '「제7호. 명령 갱신 없음. 대기 유지.」 갱신 날짜 칸은 수백 해째 비어 있다.', look='stele_ledger')
    # 9 분류하는 띠 바닥: 긴 홀, 나란한 띠 셋
    k.rm('h9', '분류하는 띠 바닥', 36, 6, 58, 22, 'box', 2); k.link('u09', 'h9', [(22, 17), (39, 17)], 5.0); k.link('u98', 'h8', [(55, 9), (55, -5)], 4.4)
    for y in (5.4, 11, 16.6):
        for x in range(6, 56, 8): k.dress(('rt_vein', x, y, 0))
    k.dress(('wk_crush', 10, 2.2, 0), ('wk_rack', 30, 1.2, 0), ('wk_rig', 47, 2.6, 0), ('crate', 22, 1.4, 0, 0.5), ('crate', 38, 1.4, 20, 0.5), ('ore_pile', 52, 19.6, 0, 0.9)); k.pool(29, 11, 4.6, 100.75); k.pool(12, 11, 3.6, 100.75); k.pool(46, 11, 3.6, 100.75)
    k.f('x1', 'remains', 33.0, 19.6, '쓰러진 공방 기술자', '손에 쥔 조율 공구가 아직 미세하게 떨린다. 도관 하나가 그의 손에서 멈췄다.', 180)
    # 10 허가 도장실
    k.rm('h10', '허가 도장실', 108, 4, 26, 26, 'hall'); k.link('u910', 'h10', [(92, 17), (111, 17)], 5.0)
    k.lampat('lamp_mid', 6.6, 7.0, '허가 도장실'); k.dress(('wk_counter', 16.0, 7.4, 0)); k.pool(14.6, 10.6, 3.6, 0.9); k.pile('ledger', 'e', 25.2, 12)
    k.f('x2', 'stele', 18.6, 3.6, '하층 공정 명판', '「제3 공정, 태양 룬 조율. 조율이 끝나기 전에 핵을 열지 말 것.」 명판 아래 핵 냉각실 문은 열려 있다.', look='stele_ledger')
    # 11 공정 끝 방: 십자 큰 홀
    k.rm('h11', '공정 끝 방', 98, 44, 48, 42, 'cross', 3); k.link('u1011', 'h11', [(121, 28), (121, 47)], 5.0)
    cols(k, (18, 30), (15, 27), 1.2); k.pile('frame', 'w', 1.0, 21); k.pile('frame', 'e', 47, 21); k.dress(('wk_engrave', 24.0, 5.0, 0), ('wk_crush', 6.0, 15.6, 0), ('wk_refine', 41.6, 15.8, 0)); k.pile('shards', 's', 24, 40.6); k.dress(('rt_core', 24, 21, 0, 0.9)); k.pool(24, 21, 5, 0.9)
    k.rew('b1', 'elite_chest', 24, 33, '정예 무리'); k.f('x3', 'rubble', 33.0, 5.0, '무너진 도관 덮개'); k.f('x3h', 'cache', 33.0, 5.0, '도관 속 룬 공구함', hidden_by='x3')
    # 꺼진 회로실(쉼)
    k.rm('h12', '꺼진 회로실', 62, 54, 24, 22, 'hall'); k.link('u1112', 'h12', [(101, 65), (83, 65)], 5.0); k.rest(11.0, 10.0, '꺼진 회로실'); k.pile('pipe', 'n', 12, 0.8)
    k.f('x4', 'remains', 5.6, 6.6, '공방장의 인장 상자', '열쇠판에 찍힌 인장과 같은 무늬. 상자는 비었고, 안쪽에 손톱으로 「닫았다」고 긁혀 있다.')
    _seventh(k); _ducts(k)
    # 12 파수 거상의 원판: 둥근 시험장
    k.o = (0, 0); k.disc('h13', (22, -66), 21.0, 'vault'); k.zones.append(dict(id='h13', name='파수 거상의 원판', areas=['h13'], packs=0)); k.link('u1213', 'h13', [(65, 65), (40, 66)], 5.4); k.gate(44.4, 66)
    for a in range(8): t = math.radians(a * 45 + 22.5); k.pil(22 + 18.2 * math.cos(t), 66 + 18.2 * math.sin(t), 1.0) if a not in (0, 7) else None
    for a in range(0, 360, 45): k.put('rt_vein', (22 + 10 * math.cos(math.radians(a)), -66 + 10 * math.sin(math.radians(a))), a)
    k.pool(22, 66, 6.0, 0.9); k.rew('boss', 'boss', 22, 66, '공방의 파수 거상', flag='vt_giant'); k.lm.append(dict(id='boss_altar', look='altar', at=k.m(6.6, 66), r=2.0, h=2.0, name='꺼지지 않는 룬 핵'))
    k.rec('rec_1', 10.0, 78.0, '공방장의 마지막 기록', '우리가 놓은 도관으로 평소의 백 배나 되는 빛이 흘렀다. 누가 큰 빛을 아래로 보내고 있다. 사람을 부를 시간이 없다. 내가 직접 내려가 도관을 잠근다.')
    return k.done('dungeon_03_f2', '가라앉은 룬 공방 — 하층', '지하', VAULT, 'vault', '공방의 파수 거상', spawn)


# ================================================================ 속삭이는 균열: 찢어진 틈. 굳은 사람들이 줄지어 선 회랑
WHISPER = '대심연에서 갈라져 올라온 작은 균열. 아는 목소리가 이름을 부르고, 대답한 사람은 그 자리에 굳는다.'


def frozen(k, xs, y0, y1, face):
    """부르는 쪽으로 손을 뻗고 굳은 사람들. face = 보는 쪽 각도."""
    for i, x in enumerate(xs): k.dress((('ash_kneel', 'ash_huddle', 'ash_crawl')[i % 3], x, y0 if i % 2 else y1, face + (i * 37) % 30 - 15, 0.45))


def _slope(k, x, y, to, name, **kw):
    k.dress(('rubble_b', x - 2.6, y - 1.6, 20), ('boulder_big', x + 2.8, y - 1.8, 0, 1.1), ('hang_roots', x - 1.0, y - 2.6, 0)); k.exit('back', to, x, y, name, r=1.6, look='slope', **kw)


def _whisper1(B):
    k = Rift(B, 41)
    k.rm('r1', '그림자가 멈춘 문턱', 0, 20, 30, 26, 'torn'); _slope(k, 8.0, 5.6, 'dungeon_01_f2', '위 지하로'); spawn = k.m(9.8, 11.6); k.light(14.4, 7.0)
    k.pile('spikes', 'n', 20, 2.8); k.pile('old', 'w', 3.0, 17); k.rec('rec_0', 20.0, 18.0, '왕국 연합 조사대의 표식', '조사대 셋째 날. 균열 벽의 룬이 우리 이름을 부른다. 기록관은 귀를 막고 썼다. 대심연은 이 아래가 아니라, 이 너머에 있다.')
    k.rm('r2', '첫 불자리', 42, 18, 36, 32, 'torn', 1); k.link('w12', 'r2', [(26, 34), (47, 34)], 5.0); k.light(12, 9)
    k.dress(('fire_pit', 18, 16, 0, 0.7), ('ash_huddle', 15.4, 15.0, 90), ('ash_huddle', 20.6, 15.2, 270), ('ash_kneel', 18, 18.8, 180), ('ash_huddle', 16.2, 18.0, 130)); k.pile('spikes', 'n', 24, 3.6); k.pile('roots', 'e', 32.4, 20)
    k.f('x0', 'remains', 12.6, 20.8, '먼저 내려온 조사대원', '왕국 연합 조사대 휘장. 기록판에 같은 줄이 열두 번 적혀 있다. 「등불을 켜 두어라」.')
    # 3 속삭이는 회랑
    k.rm('r3', '속삭이는 회랑', 88, 25, 76, 18, 'torn', 2); k.link('w23', 'r3', [(74, 34), (93, 34)], 5.0); frozen(k, range(10, 70, 6), 5.6, 13.0, 270); k.light(20, 8.6); k.light(40, 9.4); k.light(58, 8.4)
    k.f('x1', 'remains', 34.0, 5.6, '빛을 쫓던 순례자', '꺼진 등불을 꼭 쥐었다. 등불 유리에 손가락으로 쓴 「돌아가」가 아직 남아 있다.')
    # 4 길이 셋인 마당
    k.rm('r4', '길이 셋인 마당', 172, 8, 54, 48, 'torn', 2, 14); k.link('w34', 'r4', [(159, 34), (179, 33)], 5.0); k.pil(27, 24, 2.6); k.pil(14, 34, 1.4); k.pil(40, 14, 1.4)
    k.pile('spikes', 'n', 18, 5.0); k.pile('old', 'e', 47.6, 28); k.pile('spikes', 'w', 6.6, 14); k.light(20, 14); k.light(36, 33); k.light(12, 27)
    k.rew('b0', 'elite_chest', 40, 24, '그림자가 가리킨 정예 무리')
    # 5 돌아가의 벽(쉼)
    k.rm('r5', '돌아가의 벽', 184, 68, 28, 24, 'torn'); k.link('w45', 'r5', [(198, 50), (198, 74)], 4.6); k.lampat('lamp_mid', 9.4, 10.4, '돌아가의 벽'); k.light(18.6, 9.4)
    k.rec('rec_1', 13.6, 5.2, '바위에 긁힌 글', '돌아가 돌아가 돌아가. 등불을 꺼뜨리지 마. 빛 밖에서는 내 목소리가 내 것이 아니다.')
    # 6 내려앉은 다리
    k.rm('r6', '내려앉은 다리', 104, 62, 70, 15, 'box', 2); k.link('w46', 'r6', [(182, 50), (176, 62), (169, 69)], 4.6); k.link('w56', 'r6', [(188, 80), (178, 74), (169, 70)], 4.2)
    for x in (10, 24, 38, 52, 64): k.dress(('broken_column', x, 1.4, x * 7, 0.7), ('broken_column', x + 4, 13.6, x * 5, 0.7))
    k.dress(('rubble_b', 30, 8.4, 40), ('rubble_b', 48, 6.4, 100), ('rift_crack', 41, 8, 80)); k.light(18, 5); k.light(36, 10); k.light(55, 5); k.pool(41, 8, 2.2, -0.6)
    k.f('x2', 'stele', 6.4, 5.0, '뒤틀린 경계석', '연합의 봉인 문양 위로 자줏빛 결정이 자라 문양을 비틀었다. 읽을 수 있는 건 「너머」 한 낱말뿐이다.')
    # 7 떠 있는 땅 넷: 다리로 이은 섬
    k.zones.append(dict(id='r7', name='떠 있는 땅 넷', areas=[], packs=3, gap=13))
    for i, (x, y, w, h) in enumerate(((60, 52, 32, 28), (24, 58, 30, 26), (58, 90, 32, 28), (20, 92, 30, 28))):
        k.rm('r7%d' % i, '', x, y, w, h, 'torn', zone=False); k.join('r7', 'r7%d' % i); k.pile('spikes', 'n', w / 2, 3.2); k.light(w * 0.34, h * 0.5)
    k.link('w67', 'r7', [(107, 70), (96, 68), (87, 67)], 4.6)
    for i, p in enumerate(([(64, 68), (50, 70)], [(76, 76), (75, 94)], [(38, 80), (36, 96)], [(62, 104), (46, 105)])): k.link('w7%d' % i, 'r7', p, 4.0)
    k.go('r73'); k.rew('b1', 'rune_altar', 15, 15, '룬 제단'); k.f('x3', 'rubble', 21.0, 8.6, '결정 무더기'); k.f('x3h', 'cache', 21.0, 8.6, '결정 밑에 묻힌 짐', hidden_by='x3')
    # 8 조사대의 야영 → 아래로
    k.rm('r8', '조사대의 야영', 100, 92, 34, 28, 'torn'); k.link('w78', 'r8', [(86, 104), (104, 106)], 4.6); k.pile('fire', 'n', 12, 3.4); k.light(20.6, 11.0)
    k.f('x4', 'remains', 7.4, 14.4, '조사대 기록관', '귀를 막은 천 조각과 붓. 마지막 장은 글자가 아니라 같은 룬 하나를 끝없이 그린 것이다.')
    k.go('r72'); k.rew('guardian', 'named', 24.0, 14.0, '균열을 지키는 그림자', mobs=[['lunger', 'named', 'hold_shade'], ['lunger', ''], ['lunger', ''], ['shardling', '']]); k.go('r8'); k.lm.append(dict(id='down_crack', look='rift_crack', at=k.m(27.0, 11.6), r=2.2, h=0.4, solid=False, sealed=False, name='더 깊은 틈'))
    k.exit('next_floor', 'rift_01_f3', 27.0, 11.6, '더 깊은 틈', r=1.8, look='descent', back=(22.0, 16.0))
    return k.done('rift_01', '속삭이는 균열', '작은 심연', WHISPER, 'rift', '균열의 어미', spawn)


def _whisper2(B):
    k = Rift(B, 42); k.deep = True
    k.rm('s0', '틈 아래 바위 턱', 0, 14, 26, 22, 'torn'); _slope(k, 8.0, 5.4, 'rift_01_f4', '가라앉은 마을로'); spawn = k.m(9.8, 11.2); k.light(15.0, 7.6)
    # 9 불빛 닮은 것들
    k.rm('s9', '불빛 닮은 것들', 38, 4, 52, 42, 'torn', 2, 14); k.link('u09', 's9', [(22, 26), (45, 26)], 5.0)
    for i, (x, y) in enumerate(((13, 13), (36, 12), (25, 22), (13, 29), (38, 29))):
        k.dress(('fire_pit', x, y, 0, 0.7), ('log_bench', x - 1.8, y + 0.8, 60, 0.6)); k.pool(x, y, 3.0, 0.9 if i == 2 else -0.9)
    k.light(27.6, 20.6); k.light(17.0, 15.0); k.light(34.0, 32.0); k.pile('spikes', 'n', 26, 4.4)
    # 10 목소리를 모으는 자(곁길)
    k.rm('s10', '목소리를 모으는 자', 48, 58, 34, 30, 'torn', 1); k.link('u910', 's10', [(64, 41), (64, 64)], 4.4); k.pile('old', 'w', 4.6, 14); k.pile('spikes', 'e', 30, 16); k.light(12, 11); k.light(22.6, 21)
    k.rew('b0', 'named', 17.0, 15.0, '목소리를 모으는 자'); k.f('x0', 'stele', 10.0, 21.0, '연합 봉인석', '여러 왕국의 문장. 그중 하나가 지워져 있다. 지운 자국이 새것이다.')
    # 11 그림자 먼저 가는 길
    k.rm('s11', '그림자 먼저 가는 길', 102, 16, 64, 19, 'torn', 2); k.link('u911', 's11', [(85, 26), (108, 26)], 5.0); k.light(14, 8.6); k.light(33, 10.6); k.light(50, 8.4)
    k.pile('roots', 'n', 24, 2.6); k.pile('spikes', 'n', 42, 2.6); frozen(k, (10, 28, 46), 13.4, 14.4, 270)
    # 12 이름 없는 우물
    k.rm('s12', '이름 없는 우물', 176, 6, 42, 38, 'torn', 2); k.link('u1112', 's12', [(161, 26), (182, 25)], 5.0); k.dress(('rf_well', 21, 18, 0, 1.6))
    k.pile('spikes', 'n', 14, 4.0); k.pile('old', 'e', 37, 21); k.light(12, 14); k.light(30.6, 25); k.f('x1', 'rubble', 32.0, 9.4, '결정 무더기'); k.f('x1h', 'cache', 32.0, 9.4, '결정 밑에 묻힌 조사대 짐', hidden_by='x1')
    # 13 되짚는 회랑: 첫 회랑과 같은 꼴, 굳은 이가 모두 뒤를 본다
    k.rm('s13', '되짚는 회랑', 124, 58, 78, 18, 'torn', 2); k.link('u1213', 's13', [(196, 39), (197, 50), (190, 66)], 4.8); frozen(k, range(10, 72, 6), 5.6, 13.0, 90); k.light(20, 8.6); k.light(40, 9.4); k.light(60, 8.4)
    # 14 심장 앞마당
    k.rm('s14', '심장 앞마당', 58, 96, 58, 48, 'torn', 3, 14); k.link('u1314', 's14', [(130, 67), (120, 82), (108, 110)], 5.0); k.pil(18, 16, 2.0); k.pil(40, 16, 1.6); k.pil(19, 33, 1.6); k.pil(39, 32, 2.2)
    k.pile('spikes', 'n', 29, 5.2); k.pile('spikes', 's', 28, 42.6); k.light(29, 14); k.light(14, 24.6); k.light(44, 24); k.light(29, 33); k.rew('b1', 'elite_chest', 30, 24, '정예 무리')
    # 쉼
    k.rm('s15', '빛이 남은 바위 틈', 26, 110, 24, 20, 'torn'); k.link('u1415', 's15', [(64, 120), (45, 120)], 4.6); k.lampat('lamp_mid', 8.0, 7.0, '깊은 곳 마지막 등불'); k.rest(12.4, 11.8, '빛이 남은 바위 틈'); k.light(17.0, 8.0)
    k.f('x2', 'remains', 6.4, 13.6, '조사대장', '등불은 꺼졌고 눈은 감겨 있다. 기록판에 한 줄이 남았다. 「너머는 아래가 아니다」.')
    # 15 균열의 어미
    k.rm('s16', '균열의 심장', -38, 98, 48, 46, 'torn'); k.link('u1516', 's16', [(30, 121), (3, 121)], 5.2); k.gate(47.6, 23.0)
    k.pile('spikes', 'n', 24, 5.0); k.pile('spikes', 'w', 6.0, 22); k.light(24, 11.6); k.light(14.6, 30); k.light(34, 31)
    k.rew('boss', 'boss', 22, 22, '균열의 어미'); k.lm.append(dict(id='boss_altar', look='altar', at=k.m(12.0, 14.6), r=2.0, h=2.0, name='뒤틀린 룬 덩어리')); k.descent(23, 36.0, '대심연으로 내려가는 길 — 봉인됨')
    return k.done('rift_01_f2', '속삭이는 균열 — 깊은 곳', '작은 심연', WHISPER, 'rift', '균열의 어미', spawn)


# ================================================================ 결정 균열: 결정이 모두 균열 가운데를 향해 자란다
CRYSTAL = '광산 밑바닥에서 열린 작은 균열. 자줏빛 결정이 마지막으로 들은 소리를 가두었다가 되풀이한다.'


def grove(k, spots, toward, w=2.6):
    """한쪽(toward, 도면 전체 좌표)으로 자란 결정 숲: 큰 그루에서 그쪽으로 점점 작은 싹이 줄지어 번진다."""
    for i, (x, y) in enumerate(spots):
        X, Yy = k.o[0] + x, k.o[1] + y; dx, dy = toward[0] - X, toward[1] - Yy; L = math.hypot(dx, dy) or 1; dx, dy = dx / L, dy / L
        k.put('twist_spike', k.at(x, y), (i * 53) % 360, r=0.95, h=2.6, w=w + 0.6 + (i % 3) * 0.7, pool=[3.2, -0.9])
        a, b = k.m(x, y), k.m(x + dx, y + dy); k.law.setdefault('stones', []).append(dict(at=a, to=[round(b[0] - a[0], 3), round(b[1] - a[1], 3)]))
        for n, (d, side, size) in enumerate(((1.9, 0.5, 1.7), (3.0, -0.5, 1.3), (4.0, 0.3, 0.9))):
            side *= 1 if i % 2 else -1
            k.put('twist_spike_b', k.at(x + dx * d - dy * side, y + dy * d + dx * side), (i * 31 + n * 97) % 360, w=size)


def _crystal1(B):
    k = Rift(B, 51); C = (110, 60)
    k.rm('c1', '소리가 늦는 어귀', 0, 34, 28, 24, 'lean'); _slope(k, 8.0, 6.0, 'dungeon_02_f2', '위 지하로'); spawn = k.m(9.8, 11.8); k.light(15.4, 7.6); k.pile('crystal', 'e', 25.4, 10)
    k.rec('rec_0', 18.4, 17.0, '결정에 갇힌 편지', '누이에게. 결정이 팔을 타고 오른다. 아프지 않다. 그게 더 무섭다. 잿불 야영지에 닿거든 내 몫까지 불을 쬐어 줘.')
    k.rm('c2', '첫 울리는 결정', 38, 28, 40, 34, 'lean', 1); k.link('w12', 'c2', [(24, 46), (43, 46)], 4.6); grove(k, [(20, 16)], C, 4.2); k.light(10, 10); k.light(29, 25); k.pile('crystal', 'n', 26, 2.6)
    k.f('x0', 'remains', 11.4, 24.0, '결정에 먹힌 광부', '반쪽은 이미 결정이 되었다. 품속에 누이에게 쓰다 만 편지가 있다. 「팔이 가볍다」.')
    # 3 한쪽으로 자란 숲
    k.rm('c3', '한쪽으로 자란 숲', 66, 72, 74, 42, 'lean', 3, 14); k.link('w23', 'c3', [(62, 56), (70, 68), (84, 80)], 4.8); grove(k, [(14, 13), (27, 27), (38, 12), (48, 29), (60, 15), (20, 22), (54, 21), (33, 34), (8, 21), (31, 7), (44, 20), (64, 25), (56, 34), (42, 36), (50, 7), (12, 31)], C)
    k.light(22, 12); k.light(42, 22); k.light(62, 27); k.light(12, 26); k.f('x1', 'rubble', 65.0, 11.4, '자라난 결정 가시'); k.f('x1h', 'cache', 65.0, 11.4, '결정에 먹힌 광부의 짐', hidden_by='x1')
    # 4 등을 든 사람(쉼)
    k.rm('c4', '등을 든 사람', 152, 76, 26, 24, 'lean'); k.link('w34', 'c4', [(136, 92), (156, 89)], 4.4); k.lampat('lamp_mid', 8.0, 9.0, '등을 든 사람'); k.light(17.6, 9.0); k.dress(('ash_kneel', 13.0, 7.0, 180), ('lantern', 13.6, 8.0, 0), ('crystal_cluster_a', 13.0, 5.4, 0, 0.9))
    # 5 붉게 우는 굴
    k.rm('c5', '붉게 우는 굴', 146, 30, 46, 38, 'lean', 2); k.link('w45', 'c5', [(166, 79), (167, 63)], 4.6); grove(k, [(12, 11), (30, 13), (19, 26), (35, 26)], (168, 90), 3.0); k.light(21, 12); k.light(28, 28); k.light(9, 21)
    k.rew('b0', 'elite_chest', 24, 19, '정예 무리'); k.f('x2', 'stele', 37.0, 19.0, '봉인 표식', '여러 왕국의 문장이 겹쳐 새겨진 돌. 문장마다 깨진 금이 하나씩 있다.')
    # 6 말들의 회랑: 결정 여덟
    k.rm('c6', '말들의 회랑', 62, -6, 78, 20, 'lean', 2); k.link('w56', 'c6', [(152, 38), (146, 20), (134, 8)], 4.6)
    for i in range(8): k.put('twist_spike', k.at(9 + i * 8.6, 4.8 if i % 2 else 15.4), 180 if i % 2 else 0, r=0.9, h=2.6, w=2.4, pool=[2.6, 100.5])
    k.light(18, 9.6); k.light(39, 10.4); k.light(60, 9.4)
    # 7 거울 결정의 방 → 더 깊은 틈
    k.rm('c7', '더 깊은 결정 틈', 14, -14, 38, 34, 'lean'); k.link('w67', 'c7', [(67, 4), (47, 3)], 4.6); k.pile('nest', 'n', 18, 2.8); k.pile('crystal', 'w', 3.2, 18); k.light(21, 10); k.light(28, 24)
    k.f('x3', 'remains', 30.6, 11.6, '둥지 곁의 사냥꾼', '활은 부러졌고 화살통은 결정 알로 가득하다. 그는 사냥하러 온 게 아니라 무언가를 훔치러 왔다.')
    k.go('c6'); k.rew('guardian', 'named', 9.0, 10.0, '결정에 먹힌 사냥꾼', mobs=[['shardling', 'named', 'hold_hunter'], ['shardling', ''], ['shardling', ''], ['lunger', '']]); k.go('c7'); k.lm.append(dict(id='down_crack', look='rift_crack', at=k.m(12.0, 24.0), r=2.2, h=0.4, solid=False, sealed=False, name='더 깊은 결정 틈')); k.exit('next_floor', 'rift_02_f3', 12.0, 24.0, '더 깊은 결정 틈', r=1.8, look='descent', back=(17.0, 25.6))
    # 숨은 곁방
    k.rm('c8', '결정 알 둥지', 102, 24, 28, 24, 'lean', 1); k.link('w38', 'c8', [(110, 76), (114, 60), (116, 44)], 4.2); k.pile('nest', 'n', 13, 2.0); k.pile('nest', 'e', 25.6, 13); k.light(10, 10); k.rew('b1', 'rune_altar', 15.6, 13.0, '룬 제단')
    k.f('x4', 'remains', 7.0, 15.4, '식은 결정 틈의 야영 자리', '재가 된 모닥불, 그 곁에 누운 자리 둘. 하나는 비어 있다.')
    return k.done('rift_02', '결정 균열', '작은 심연', CRYSTAL, 'rift', '결정 포식자', spawn)


def _crystal2(B):
    k = Rift(B, 52); C = (90, 50)
    k.rm('e0', '결정 틈 바닥', 0, 0, 26, 22, 'lean'); _slope(k, 8.0, 5.6, 'rift_02_f4', '갈비 굴로'); spawn = k.m(9.8, 11.4); k.light(15.4, 7.4)
    # 8 칼날이 자라는 땅
    k.rm('e8', '칼날이 자라는 땅', 36, -14, 60, 46, 'lean', 3, 14); k.link('v08', 'e8', [(22, 12), (43, 11)], 4.8)
    for r0, x in ((12, 16), (24, 30), (13, 44)):
        for i in range(4): k.put('twist_spike', k.at(x + i * 1.9 - 3, r0 + (i % 2) * 1.2), 20 * i, r=0.8, h=2.2, w=2.2)
        k.pool(x, r0 + .8, 2.8, -0.6)
    k.light(22, 20); k.light(37, 14); k.light(40, 32); k.light(14, 26)
    # 9 비늘의 둥지(쉼, 곁길)
    k.rm('e9', '비늘의 둥지', 50, 44, 34, 30, 'lean'); k.link('v89', 'e9', [(66, 28), (66, 49)], 4.4); k.pile('nest', 'n', 22, 3.0); k.pile('nest', 'w', 3.0, 15); k.light(20, 13); k.lampat('lamp_mid', 11.0, 17.0, '비늘의 둥지')
    k.f('x0', 'remains', 24.6, 18.6, '결정이 된 사냥꾼', '활시위만 결정이 되지 않았다. 마지막까지 당기고 있었다.')
    # 10 방울 여섯의 굴
    k.rm('e10', '방울 여섯의 굴', 108, -12, 52, 38, 'lean', 2, 14); k.link('v810', 'e10', [(92, 11), (114, 9)], 4.8); k.pil(17, 13, 1.6); k.pil(34, 24, 1.9)
    for x, y in ((10, 11), (22, 7), (38, 9), (43, 19), (26, 30), (12, 26)): k.dress(('lk_crook', x, y, x * 9, 0.3))
    k.pile('crystal', 'n', 30, 2.6); k.light(25, 16); k.light(12, 20); k.light(41, 27); k.rew('b0', 'rune_altar', 30, 17, '룬 제단')
    # 11 떨어지는 울림: 세로 굴
    k.rm('e11', '떨어지는 울림', 134, 36, 24, 58, 'lean', 2); k.link('v1011', 'e11', [(144, 22), (145, 42)], 4.8); k.light(9, 14); k.light(14.6, 29); k.light(9, 44); k.pile('crystal', 'e', 21.6, 22); k.pile('crystal', 'w', 2.4, 34)
    k.f('x1', 'rubble', 17.6, 38.0, '자라난 결정 가시'); k.f('x1h', 'cache', 17.6, 38.0, '벽에 박힌 대장의 배낭', hidden_by='x1')
    # 12 침묵의 방
    k.rm('e12', '침묵의 방', 88, 82, 40, 34, 'lean', 1); k.link('v1112', 'e12', [(140, 88), (132, 94), (123, 97)], 4.8); k.light(12, 11); k.light(28, 22); k.dress(('rune_menhir', 20, 6, 0, 0.6), ('ash_kneel', 15.4, 14, 90), ('ash_kneel', 24.6, 14, 270))
    k.rec('rec_0', 31.0, 9.0, '봉인된 하강로 앞 비석', '여러 왕국의 이름으로 이 길을 봉한다. 이 아래 대심연으로 내려가는 자는 어느 왕국의 보호도 받지 못한다.')
    # 13 조사대장의 자리(곁길)
    k.rm('e13', '조사대장의 자리', 90, 128, 36, 32, 'lean', 1); k.link('v1213', 'e13', [(107, 112), (107, 132)], 4.4); k.pile('fire', 'n', 24, 3.0); k.pile('crystal', 'w', 3.0, 16); k.light(12, 10); k.light(25, 22); k.rew('b1', 'named', 18, 17, '결정에 먹힌 조사대장')
    k.f('x2', 'stele', 27.0, 13.0, '봉인 표식 조각', '깨진 문장 조각들을 누군가 다시 맞춰 놓았다. 하나가 모자란다.')
    # 14 포식자의 사냥길
    k.rm('e14', '포식자의 사냥길', -4, 86, 82, 27, 'lean', 3, 14); k.link('v1214', 'e14', [(92, 98), (72, 99)], 5.0); grove(k, [(14, 8), (28, 18), (43, 8), (57, 18), (69, 9)], (-40, 100)); k.light(21, 13); k.light(36, 13); k.light(52, 11); k.light(66, 17)
    # 쉼
    k.rm('e15', '식은 결정 틈', -36, 88, 24, 22, 'lean'); k.link('v1415', 'e15', [(2, 99), (-16, 99)], 4.6); k.rest(11.0, 11.6, '식은 결정 틈'); k.light(16.0, 7.6); k.pile('fire', 'n', 7.0, 2.4)
    # 15 결정 숲 빈터
    k.rm('e16', '결정 숲 빈터', -100, 76, 48, 46, 'lean'); k.link('v1516', 'e16', [(-32, 99), (-59, 99)], 5.2); k.gate(47.4, 23.0)
    for a in range(6): t = math.radians(a * 60 + 30); k.put('twist_spike', k.at(24 + 15.5 * math.cos(t), 23 + 14.5 * math.sin(t)), a * 60, r=1.1, h=3.0, w=3.2, pool=[3.0, -0.9]) if a not in (0, 5) else None
    k.light(24, 9.6); k.light(13.4, 27); k.light(33, 32); k.rew('boss', 'boss', 23, 23, '결정 포식자'); k.lm.append(dict(id='boss_altar', look='altar', at=k.m(8.8, 17.0), r=2.0, h=2.0, name='자라나는 결정 핵')); k.descent(22, 37.4, '대심연으로 내려가는 길 — 봉인됨')
    return k.done('rift_02_f2', '결정 균열 — 둥지 아래', '작은 심연', CRYSTAL, 'rift', '결정 포식자', spawn)
