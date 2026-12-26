#!/usr/bin/env python3
"""시트 09의 「퀘스트_진행」·「게임_장면」·「게임_대사」 줄을 게임 자료에서 뽑아 docs/tables에 CSV로 쓴다. 글을 바꾸면 talk_tables.py 다음에 돌린다."""
import csv, json, math, os, re, sys
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, GAME + '/tools')
import talk_tables as T
OUT = os.path.join(os.path.dirname(GAME), 'docs', 'tables')
L = T.Q['line']
name = lambda m: T.MAPS.get(m, {}).get('name', m)
KIND = {'light': '등 켜기', 'flag': '살피기', 'scene': '말 듣기', 'happened': '되찾기, 부수기', 'reach': '발 들이기', 'read': '글 읽기',
        'named': '싸워 이기기', 'boss': '보스', 'use': '손쓰기', 'give': '건네기'}


def josa(w):
    c = ord(w[-1]) - 0xAC00
    return w + ('과' if 0 <= c < 11172 and c % 28 else '와')


# 게임 안 표시를 사람이 읽는 말로: 장면이 켜는 것, 자리에서 켜는 것, 마친 뒤 돌아온 것
COND = T.cond
SEEN = {}
for _m in T.MAPS.values():
    for _x in _m.get('markers', []):
        if _x.get('flag') and _x.get('name'):
            SEEN.setdefault(_x['flag'], '「%s」 살핀 뒤' % _x['name'] if _x.get('type') == 'interact' else '「%s」 물리친 뒤' % _x['name'])
for _s, _v in T.Q['scenes'].items():
    if _v.get('set'):
        SEEN[_v['set']] = '%s 말한 뒤' % josa(T.who(_v['at'])) if _v['at'] in T.N['people'] or _v['at'] in T.Q['names'] else '장면 %s 들은 뒤' % _s
for _f, _t in T.TITLES.items():
    SEEN.pop(_f, None)

SEEN.update({'m05c_gate': '사슬 성채의 문이 열린 뒤', 'm05a_row': '숲의 사람들이 줄에서 풀려난 뒤', 'q_s21_ready': '비석 셋을 모두 탁본 뜬 뒤', 'l02_won': '수레 지키는 조를 물리친 뒤', 'l03_won': '수도원 뜰의 군대를 쫓아낸 뒤',
             'l04_won': '보루 마당의 병사를 물리친 뒤', 'm_pilgrim_cage': '순례자 우리를 연 뒤', 'z10': '발굴터를 되찾은 뒤', 'settled:singer_rian': '리안이 야영지에 자리를 잡은 뒤'})
for _k in ('cage_yard_a', 'cage_yard_b', 'cage_convoy_a', 'cage_convoy_b', 'l04_pen_a', 'l04_pen_b'):
    SEEN[_k] = '우리를 연 뒤'


def need_of(t):
    return need(t)


def need(t):
    out = []
    for x in [x for x in t.split('&') if x]:
        no, k = x.startswith('!'), x.lstrip('!')
        f = k[5:] if k.startswith('flag:') else k
        if f.startswith('later:') and k not in T.STEP and f not in T.STEP:
            s = '「%s」 마치고 야영지에 다녀온 뒤' % T.TITLES.get(f[6:], f[6:])
        elif k.startswith('flag:') and f in SEEN and f not in T.STEP and f not in T.TITLES:
            s = SEEN[f]
        else:
            s = COND(x)
            no = False
        out.append(s + (' (아직 아닐 때)' if no else ''))
    s = ', '.join(dict.fromkeys(out))
    return s.replace('뒤가 아닐 때', '뒤 (아직 아닐 때)')


def spot(mid, target):
    """그 지도에서 표식의 자리와 이름."""
    m = T.MAPS.get(mid, {})
    for x in m.get('markers', []) + m.get('props', []):
        if target and target in (x.get('id'), x.get('talk')):
            at = x.get('at') or [x.get('x', 0), x.get('y', 0)]
            return at, x.get('name') or x.get('label') or target
    return None, target


def secs(text):
    return min(L['max'], max(L['min'], L['base'] + L['per_char'] * len(text)))


# 게임 자료에는 다 'flag'(그 조건이 켜졌는지)로 적혀 있어도, 손으로 하는 일은 그 표시를 켜는 자리가 무엇이냐로 갈린다
MARK = {}
for _m in T.MAPS.values():
    for _x in _m.get('markers', []):
        if _x.get('flag'):
            MARK.setdefault(_x['flag'], _x)


def hand(kind, done, text):
    x = MARK.get(done[5:]) if kind == 'flag' and done.startswith('flag:') else None
    if not x:      # 자리가 아니라 사람이나 여러 표시가 켜는 것: 할 일 글이 말하는 대로
        for k, end in (('give', ('보이기', '주기')), ('happened', ('되찾기', '열기')), ('reach', ('가기',)), ('scene', ('만나기', '아이 보기'))):
            if kind == 'flag' and text.endswith(end):
                return k
        return kind
    if x['type'] == 'reward':
        return 'boss' if x.get('reward') == 'boss' else 'named'
    verb = x.get('verb', '')
    if x['type'] == 'settle' or x.get('what') in ('beacon', 'bell', 'altar', 'rubble', 'cover', 'post', 'herb', 'cache'):
        return 'use'
    if '읽기' in verb or x.get('what') in ('stele', 'record') or not verb and x.get('text'):
        return 'read'
    return 'flag' if re.search('살[펴피]|귀 대기|손 대 보기|세기', verb) or not verb else 'use'


def steps():
    rows, order = [], list(T.Q['order'])
    for qid in order:
        q = T.Q['quests'][qid]
        rows += _steps(qid, [(hand(s['kind'], s.get('done', 'flag:' + str(s.get('flag', ''))), s['text']), s) for s in q['steps']])
    for f in T.Q['favors']:
        st = []
        for s in f.get('steps', []):
            d = s['done']
            k = 'happened' if d.count('&') or not d.startswith('flag:') else 'flag'
            st.append((hand(k, d, s['text']), s))
        end = {'text': f.get('last', ''), 'map': f.get('map', ''), 'target': f.get('end', '')}
        rows += _steps(f['flag'], st + ([('scene', end)] if f.get('last') else []))
    return rows


def _steps(qid, st):
    out, prev = [], None
    for i, (k, s) in enumerate(st, 1):
        mid = s.get('map', '')
        at, _ = spot(mid, s.get('target'))
        dist = '-' if i == 1 else '지도를 넘음'
        if at and prev and prev[0] == mid:
            dist = str(round(math.dist(at, prev[1])))
        hop = '-' if prev is None else str(int(prev[0] != mid))
        if at:
            prev = (mid, at)
        elif mid:
            prev = (mid, prev[1] if prev and prev[0] == mid else [0, 0])
        out.append(['%s.%d' % (qid, i), qid, str(i), k, KIND.get(k, k), s['text'], str(len(s['text'])), name(mid), s.get('target', '-') or '-', dist, hop, '게임에 있음'])
    return out


def scenes():
    rows = []
    for sid, s in T.Q['scenes'].items():
        text = [l[1] for l in s['lines']]
        t = sum(secs(x) + L['gap'] for x in text)
        fold = s.get('fold', 18)
        speed = fold / t
        _, at = spot(s['map'], s['at'])
        who = T.who(s['at']) if s['at'] in T.N['people'] or s['at'] in T.Q['names'] else at
        title = T.TITLES.get(s['quest'], '직업마다 하나' if s['quest'] == 'class' else s['quest'])
        rows.append([sid, '직업' if s['quest'] == 'class' else s['quest'], title, name(s['map']), who, need(s['need']), str(s['r']), str(fold), str(s.get('drop', '-')), str(len(text)), str(sum(map(len, text))), '%.1f' % t, '%.1f' % speed,
                     '알맞음' if t <= 60 else '길다', str(s.get('set', '-'))])
    return rows


def talk():
    T.cond = need_of
    return [[a, b, c, d or '-', e or '늘', f, str(len(f)), '%.1f' % secs(f), k.rsplit('.', 1)[0], k] for a, b, c, d, e, f, k in T.lines()]


HEAD = {
    'quest_steps': (steps, ['id', '퀘스트', '차례', '종류', '하는 일', '할 일', '글자 수', '지도', '자리', '앞 자리에서 거리', '지도 넘음', '상태']),
    'story_scenes': (scenes, ['장면 id', '퀘스트', '이름', '지도', '누구 곁, 어느 자리', '나오는 조건', '시작하는 거리', '접는 거리', '들은 것으로 치는 거리', '줄 수', '글자 수', '모두 듣는 시간', '초당 걸을 수 있는 거리', '길이', '켜는 조건']),
    'story_lines': (talk, ['분류', '곳이나 때', '말하는 사람', '방랑자가 묻는 말', '나오는 조건', '글', '글자 수', '떠 있는 시간', '장면 id', '게임 안 이름']),
}

if __name__ == '__main__':
    for n, (make, head) in HEAD.items():
        rows = make()
        with open(os.path.join(OUT, n + '.csv'), 'w', encoding='utf-8', newline='') as f:
            csv.writer(f, lineterminator='\n').writerows([head] + rows)
        print(n, len(rows))
