# 패시브 나무(시트 03 「패시브_나무」·「패시브_규칙」) → data/balance.json passive 칸.
# 시트가 원본이다. 시트를 고치면 두 탭을 이 폴더의 passive_tree.tsv · passive_rules.tsv로 옮겨 붙이고(칸 사이 |) 다시 돌린다.
#   cd game && python3 tools/growth/passive_import.py
# 값 1·2·3은 칸마다 뜻이 달라 아래 KEYS가 게임 쪽 이름을 붙인다(규칙 = src/sim/passive_tree.gd).
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'skills'))
from bdump import dump

HERE = os.path.dirname(__file__)
KEYS = {
    'str.burst1': ('r', 'share'), 'str.wide_last': ('wide',), 'str.crowd': ('dmg', 'n', 'r'), 'str.broken': ('dmg',),
    'str.burst2': ('r', 'share'), 'str.big_game': ('dmg',), 'str.spree': ('n', 'speed', 't'),
    'str.aftershock': ('r', 'share', 'cost'), 'str.burst3': ('r', 'share', 'chain_k'), 'str.echo_last': ('k', 'cd'),
    'agi.arc1': ('n', 'share', 'crit'), 'agi.after_dodge': ('speed', 't'), 'agi.kill_dodge': ('cut', 'max'),
    'agi.dodge_cut': ('mul', 'w'), 'agi.dodge2': ('n',), 'agi.crit_cd': ('cut', 'per_s'), 'agi.arc2': ('n', 'share', 'r'),
    'agi.far_crit': ('crit_mul',), 'agi.free_recast': ('cd', 'window'), 'agi.dodge_storm': ('mul', 'cd'),
    'int.auto_jump': ('n', 'share', 'dmg'), 'int.refill': ('k', 'hits'), 'int.variety': ('step', 'max', 't'),
    'int.full_light': ('dmg', 'full'), 'int.auto_color': ('r', 'mul', 't'), 'int.linger': ('t', 'share'),
    'int.ult_cd': ('cd',), 'int.blood_cast': ('per', 'floor'), 'int.third_twice': ('nth', 'k', 'gap'),
    'int.empty_burst': ('r', 'per', 'cd'),
    'vit.feast': ('n', 'heal'), 'vit.lamp_heal': ('heal',), 'vit.push_back': ('r', 'dist', 'cd'),
    'vit.thick_skin': ('per', 'max', 'r'), 'vit.last_stand': ('cut', 'below'), 'vit.lamp_fire': ('r', 'mul', 't'),
    'vit.life_power': ('per', 'max'), 'vit.steady': ('cut',), 'vit.cheat_death': ('left', 'cd', 'safe'),
    'vit.lamp_power': ('dmg', 'full'),
}
CLS = ('berserker', 'hunter', 'mage')


def rows(name):
    out = []
    for i, line in enumerate(open(os.path.join(HERE, name), encoding='utf-8')):
        if i < 2 or not line.strip():
            continue
        out.append(line.rstrip('\n').split('|'))
    return out


def num(s):
    f = float(s)
    return int(f) if f == int(f) and '.' not in s else f


## 시트 값 칸에 없고 「뜻」 글에만 있는 수(게임이 읽게 칸으로 옮김).
NODE_EXTRA = {
    'agi.far_crit': {'dist': {'berserker': [0.0, 4.0], 'hunter': [8.0, 999.0], 'mage': [6.0, 999.0]}},   # 4m 안 · 8m 넘게 · 6m 넘게
    'agi.dodge_storm': {'w': 3.0},   # 폭 3m
}


def build():
    rule = {r[0]: r for r in rows('passive_rules.tsv')}
    paths = {}
    for p, name in (('str', '힘'), ('agi', '민첩'), ('int', '지능'), ('vit', '체력')):
        paths[p] = {'name': name, 'motto': rule['path.' + p][4].split('」')[0].lstrip('「')}
    paths['str']['dmg'] = num(rule['path.str'][2])
    paths['agi']['crit'] = num(rule['path.agi'][2])
    paths['agi']['dash_cd'] = num(rule['path.agi2'][2])
    paths['int']['area'] = num(rule['path.int'][2])
    paths['int']['rune'] = num(rule['path.int2'][2])
    paths['vit']['hp'] = num(rule['path.vit'][2])
    nodes = {}
    for r in rows('passive_tree.tsv'):
        nid = r[0]
        n = {'path': r[1].split('.')[1], 'at': int(r[3]), 'side': 'a' if r[4] == '가' else 'b', 'pair': r[5],
             'name': r[6], 'text': r[7], 'note': r[14]}
        for k, (v, m) in zip(KEYS[nid], ((r[8], r[9]), (r[10], r[11]), (r[12], r[13]))):
            n[k] = num(v)
        looks = {c: r[15 + i] for i, c in enumerate(CLS) if r[15 + i] not in ('', '같음')}
        if looks:
            n['cls'] = looks
        nodes[nid] = n
    for nid, ex in NODE_EXTRA.items():
        if nid in nodes:
            nodes[nid].update(ex)
    return {
        '_note': '패시브 나무(12-23 성훈 님 카드 「A 패시브 나무 하나」, 시트 03 패시브_나무·패시브_규칙 → tools/growth/passive_import.py). '
                 '패시브 점 = (레벨 − 1) × pts_lv, 한 길 끝 path_cap. 길마다 1점 몫(paths), 큰 칸은 길 점수가 steps에 닿으면 가(a)·나(b) 가운데 하나를 고름. '
                 '점수는 무기 넷이 함께, 찍은 모양은 무기마다 따로(Growth.tree). 나무 피해 %는 무기 숙련 자리에서 더한 뒤 한 번 곱함(Player.dmg_mul). '
                 '큰 칸이 만든 피해(터짐·튄 치명타·땅울림)는 다른 큰 칸을 켜지 않음(연쇄 폭발만 예외). 기술 점은 따로 skill_pts_max까지. 규칙 = src/sim/passive_tree.gd.',
        'pts_lv': num(rule['pts_lv'][2]), 'path_cap': num(rule['path_cap'][2]),
        'steps': [int(x) for x in rule['big_step'][2].split('·')],
        'skill_pts_max': num(rule['skill_pts'][2]), 'save2_lv': num(rule['save2'][2]),
        'burst_fx': num(rule['burst_fx'][2]), 'burst_fx_t': 0.6, 'chain_gap': 0.08, 'chain_per_s': 40,
        'heavy_cap_n': 3, 'heavy_take': 0.5, 'crowd_every': 0.25, 'area_cap': 0.6, 'speed_cap': 0.5,
        'cd_cap': 0.4, 'auto_gap': 0.5, 'stain_v': 0.3, 'guard_cap': 0.6, 'fire_tick': 0.5, 'move_cap': 0.4, 'linger_r': 3.0, 'linger_tick': 0.25,   # 이동 빠르기 끝 +40%(시트 가벼운 발 칸)   # 대기 줄임 끝 40%(시트 빠른 맺음 칸) · 자동 룬 한 번 = 같은 자동 룬 0.5초 · 물든 상태 한 겹 세기(게임 쪽 가정)
        'paths': paths, 'nodes': nodes,
    }


if __name__ == '__main__':
    fn = os.path.join(HERE, '..', '..', 'data', 'balance.json')
    raw = open(fn, encoding='utf-8').read()
    d = json.loads(raw)
    d['passive'] = build()
    open(fn, 'w', encoding='utf-8').write(dump(d, raw))
    print('passive: 길 %d · 큰 칸 %d' % (len(d['passive']['paths']), len(d['passive']['nodes'])))
