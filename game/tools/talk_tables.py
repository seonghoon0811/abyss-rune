#!/usr/bin/env python3
"""게임에 든 말과 읽을거리를 표로 뽑는다(g1.3.515). 구글 시트 09의 「게임_대사」·「게임_읽을거리」 탭이 이 파일을 바로 읽는다.

말(npcs·quests·prologue·balance의 보스·네임드)이나 지도의 글을 고치면 돌린다:
    python3 game/tools/records_build.py && python3 game/tools/talk_tables.py
(test_talk_tables가 어긋남을 알려 준다)
"""
import json
import os
import re

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
CLASS = {'berserker': '파수꾼', 'hunter': '길잡이', 'mage': '점등사'}
FREED = {'z8': '들판에 잡혀 있던 사람들을', 'z9': '광석을 캐던 사람을', 'z10': '발굴터에 갇힌 사람을'}
NTH = {'spot': '처음 마주쳤을 때', 'three': '싸우는 중', 'half': '반쯤 다쳤을 때', 'phase2': '둘째 단계', 'phase3': '셋째 단계',
       'fix': '등을 다시 켤 때', 'whistle': '부하를 부를 때', 'ward': '붙잡힌 사람을 풀어 주었을 때', 'death': '쓰러질 때', 'recount': '셈이 틀렸을 때',
       **{'n%d' % i: '셀 때 %d' % i for i in range(1, 10)}}


def load(*p):
    with open(os.path.join(DATA, *p), encoding='utf-8') as f:
        return json.load(f)


N, Q, P, B, R = (load(n + '.json') for n in ('npcs', 'quests', 'prologue', 'balance', 'records'))
MAPS = {}
for _f in sorted(os.listdir(os.path.join(DATA, 'maps'))):
    if _f.endswith('.json'):
        MAPS[_f[:-5]] = load('maps', _f)
TITLES = {k: v['title'] for k, v in Q['quests'].items()}
TITLES.update({f['flag']: f['title'] for f in Q['favors'] if f.get('title')})

TITLES.setdefault('q_s03', '불을 꺼뜨리지 마라')
# 이야기 도중의 표시: (켜진 뒤, 아직 아닐 때)
STEP = {'pro_woke': ('야영지에서 깨어난 뒤', '프롤로그 중'), 'pro_done': ('프롤로그를 거친 뒤', '프롤로그를 건너뛰었을 때'),
        'cage_dig': ('발굴꾼을 풀어 준 뒤', '발굴꾼을 풀어 주기 전'), 'item_dispatch': ('편지 통을 주운 뒤', '편지 통을 줍기 전'),
        'later:q_s08': ('「무너지지 않는다던 성벽」을 마치고 한참 뒤', ''), 'm02b_two': ('오르반이 「둘」이라 한 말을 들은 뒤', ''),
        'm04b_told': ('묘소 일을 전한 뒤', ''), 's21_ask': ('탁본 부탁을 들은 뒤', '탁본 부탁을 듣기 전'),
        'settled:herbalist': ('약초꾼이 자리를 잡은 뒤', ''), 'w_herbalist': ('약초꾼을 도운 뒤', '약초꾼을 돕기 전'),
        'w_lost_guard': ('에른을 도운 뒤', '에른을 돕기 전'), 'w_pinned_porter': ('깔린 짐꾼을 도운 뒤', '깔린 짐꾼을 돕기 전'),
        'w_runaway': ('도망친 사람을 도운 뒤', ''), 'w_silent_pilgrim': ('말 없는 순례자를 도운 뒤', '말 없는 순례자를 돕기 전'),
        'w_trapper': ('사냥꾼을 도운 뒤', '사냥꾼을 돕기 전')}


def who(i):
    if i == 'hero':
        return '방랑자'
    p = N['people'].get(i)
    return p['name'] if p else Q['names'].get(i) or P['names'].get(i) or P['cast'].get(i, {}).get('name', i)


def cond(need):
    """조건을 사람이 읽는 말로. 옮길 말이 없는 것은 게임의 이름 그대로 둔다."""
    out = []
    for t in [x for x in need.split('&') if x]:
        no = t.startswith('!')
        t = t.lstrip('!')
        k, _, v = t.partition(':')
        if k == 'class':
            out.append(CLASS[v] + ('이 아닐 때' if CLASS[v] == '파수꾼' else '가 아닐 때') if no else CLASS[v] + '만')
            continue
        elif k == 'first':
            s = '처음 만났을 때'
        elif k == 'met':
            out.append(v + ('번 만나기 전' if no else '번 넘게 만난 뒤'))
            continue
        elif k == 'lit':
            s = '등을 %s개 넘게 켠 뒤' % v
        elif k == 'records':
            s = '기록을 %s개 넘게 읽은 뒤' % v
        elif k == 'visited':
            s = '「%s」에 가 본 뒤' % MAPS.get(v, {}).get('name', v)
        elif k == 'flag' and v in STEP:
            out.append(STEP[v][no] or t)
            continue
        elif k == 'flag' and v in TITLES:
            out.append('「%s」 마치기 전' % TITLES[v] if no else '「%s」 마친 뒤' % TITLES[v])
            continue
        elif k == 'freed':
            s = FREED.get(v, v) + ' 풀어 준 뒤'
        elif k == 'flag' and re.match(r'q_\w+\.\d+$', v) and v.split('.')[0] in TITLES:
            s = '「%s」 %s번째 할 일 뒤' % (TITLES[v.split('.')[0]], v.split('.')[1])
        else:
            s = t
        out.append(s + ('가 아닐 때' if no else ''))
    return ', '.join(out)


def place(s):
    """장면이 벌어지는 곳. 사람이면 이름, 물건이면 지도에 적힌 이름."""
    w = who(s['at'])
    if w != s['at']:
        return w
    return next((m['name'] for m in MAPS.get(s['map'], {}).get('markers', []) if m.get('id') == s['at'] and m.get('name')), w)


def lines():
    rows = []

    def add(kind, where, speaker, ask, need, text, key):
        rows.append([kind, where, speaker, ask, cond(need), text, key])
    for b in P['beats'] + [{'id': 'gate', 'todo': '야영지 문 앞', 'steps': P['gate']}, {'id': 'wake', 'todo': '깨어난 뒤', 'steps': P['wake']}]:
        for i, s in enumerate(b['steps']):
            if 'say' in s:
                add('프롤로그', b.get('todo', b['id']), who(s['say'][0]), '', s.get('need', ''), s['say'][1], 'prologue.%s.%d' % (b['id'], i))
    order = {q: i for i, q in enumerate(Q['order'])}
    for sid, s in sorted(Q['scenes'].items(), key=lambda kv: order.get(kv[1]['quest'], 99)):
        q = s['quest']
        kind = '메인' if q in order else '직업 장면' if q == 'class' else '부탁'
        for i, l in enumerate(s['lines']):
            need = l[2] if len(l) > 2 else s['need'] if q == 'class' and i == 0 else ''
            add(kind, TITLES.get(q, place(s) if q == 'class' else q), who(l[0]), '', need, l[1], '%s.%d' % (sid, i))
    for pid, p in N['people'].items():
        for i, g in enumerate(p['greet']):
            add('인사말', p['title'], p['name'], '', g.get('need', ''), g['text'], '%s.greet.%d' % (pid, i))
        for t in p['topics']:
            add('묻고 답하기', p['title'], p['name'], t.get('title', ''), t.get('need', ''), t['text'], '%s.%s' % (pid, t['id']))
        for k, v in p.get('lines', {}).items():
            for i, x in enumerate(v if isinstance(v, list) else [v]):
                if isinstance(x, str):
                    add('거래할 때', p['title'], p['name'], '', '', x, '%s.%s%s' % (pid, k, '.%d' % i if isinstance(v, list) else ''))
    for bid, r in B['boss']['rules'].items():
        for k, v in r.get('say', {}).items() if isinstance(r, dict) else ():
            add('보스', NTH.get(k, k), boss_name(bid), '', '', v, 'boss.%s.%s' % (bid, k))
    for fid, r in B['named']['foes'].items():
        for k, v in r.get('lines', {}).items():
            add('이름 있는 적', NTH.get(k, k), r.get('name', fid), '', '', v, 'named.%s.%s' % (fid, k))
    return rows


def boss_name(bid):
    for src in (B.get('enemies', {}), B.get('foes', {}), B['boss']):
        if isinstance(src.get(bid), dict) and src[bid].get('name'):
            return src[bid]['name']
    return bid


def texts():
    rows = []
    for g in R['places']:
        for key, (title, text) in R['texts'].items():
            mid, _, tid = key.partition('/')
            if mid not in g['maps']:
                continue
            m = next((m for m in MAPS[mid].get('markers', []) if m['id'] == tid), {})
            kind = {'stele': '탁본', 'remains': '남은 것'}.get(m.get('what', ''), '기록')
            at = m.get('at') or [m.get('x', ''), m.get('y', '')]
            rows.append([g['name'], MAPS[mid].get('name', mid), kind, title, text, '%s %s' % (mid, ', '.join(str(a) for a in at)), key])
    return rows


def write(name, head, rows):
    with open(os.path.join(DATA, 'tables', name), 'w', encoding='utf-8', newline='\n') as f:
        for r in [head] + rows:
            f.write('\t'.join(re.sub(r'\s+', ' ', str(c)).strip() for c in r) + '\n')
    print(name, len(rows), '줄')


if __name__ == '__main__':
    write('lines.tsv', ['갈래', '곳이나 때', '말하는 사람', '방랑자가 묻는 말', '나오는 조건', '글', '게임 안 이름'], lines())
    write('texts.tsv', ['묶음', '곳', '갈래', '제목', '글', '지도와 자리', '게임 안 이름'], texts())
