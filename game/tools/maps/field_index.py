"""잿빛 들판 아홉 장을 한 들판으로 묶는 표(data/field.json)와, 다른 지도에서 들판으로 올라오는 자리.

장 하나가 1MB라 세계 지도·퀘스트 길안내·소문·옛 저장 옮기기가 장을 모두 열면 멈칫한다. 그것들이 묻는 것만 여기 적는다:
크기 · 시작점 · 등불 수 · 출구 · 이웃 장으로 넘어가는 자리 · 거점 · 소문거리 · 표식 id의 자리."""
import json
import math

from shapely.geometry import Point

from scenery import shape

# 다른 지도에서 올라오는 출구 id → (들판 장, 짝이 되는 들판 출구 id)
PAIRS = {('cog_01', 'road_up'): ('glim_06', 'road_down'), ('glim_06', 'road_down'): ('cog_01', 'road_up'), ('glim_01', 'lift_up'): ('cathedral_04', 'lift_down'), ('foundry_01', 'back'): ('cog_03', 'foundry_in'), ('cistern_01', 'back'): ('cog_05', 'cistern_in'), ('tomb_01', 'back'): ('cog_06', 'tomb_in'), ('rift_03', 'back'): ('foundry_01', 'ember_down'), ('rift_04', 'back'): ('aqueduct_01', 'echo_down'),
         ('fort_01', 'back'): ('glim_03', 'fort_in'), ('aqueduct_01', 'back'): ('glim_06', 'aqueduct_in'), ('shrine_01', 'back'): ('glim_04', 'shrine_in'), ('cathedral_04', 'lift_down'): ('glim_01', 'lift_up'), ('cathedral_01', 'back'): ('hama_06', 'minster_in'), ('hanui_hold', 'back'): ('hama_07', 'hanui'), ('spring_01', 'back'): ('wood_06', 'spring_hole'), ('under_01', 'up_hole'): ('ash_07', 'sink_village'), ('under_01', 'up_mine'): ('ash_07', 'mine'), ('under_01', 'up_dig'): ('ash_06', 'sink_dig'),
         ('monastery_01', 'back'): ('ash_06', 'abbey'), ('dungeon_01', 'back'): ('ash_05', 'entrance'), ('bulwark_01', 'back'): ('ash_07', 'bulwark')}
IDS = ('interact', 'lamp', 'reward', 'settle', 'exit')


def is_sheet(m):
    return m['id'].startswith(('ash_', 'wood_', 'chain_', 'hama_', 'glim_', 'cog_'))


def _step_off(m, at):
    """출구에서 가장 가까운 등불(던전은 빛 자리·쉼터) 쪽으로 5m: 올라오자마자 문 위에 서지 않게."""
    q = min((k['at'] for k in m['markers'] if k['type'] in ('lamp', 'light', 'rest')), key=lambda p: math.dist(p, at))
    d = max(math.dist(q, at), 0.1)
    solid = [shape(b) for b in m['blocks']]
    for step in (5.0, 6.5, 8.0, 9.5):      # 승강로 판처럼 큰 물건 위에 서지 않게
        to = [round(at[0] + (q[0] - at[0]) / d * step, 1), round(at[1] + (q[1] - at[1]) / d * step, 1)]
        if all(b.distance(Point(to)) > .8 for b in solid):
            break
    return to


def join(maps):
    by = {m['id']: m for m in maps}

    def land(mid, xid):
        to, pair = PAIRS[(mid, xid)]
        return to, _step_off(by[to], next(k['at'] for k in by[to]['markers'] if k['id'] == pair))
    for m in maps:
        for k in m.get('markers', []):
            if k['type'] == 'exit' and (k.get('to') == 'field_01' or (m['id'], k['id']) in PAIRS):
                k['to'], k['arrive'] = land(m['id'], k['id'])
        b = m.get('generate', {}).get('back', {})
        if b.get('to') == 'field_01':
            b['to'], b['at'] = land(m['id'], 'back')


def _bounds(m):
    xs, ys = [], []
    for a in m['areas']:
        r = a.get('w', 0) / 2
        for x, y in a.get('pts', []):
            xs += [x - r, x + r]
            ys += [y - r, y + r]
    return [round(v, 1) for v in (min(xs), min(ys), max(xs), max(ys))]


def write(maps, path):
    out = {}
    for m in maps:
        if not is_sheet(m):
            continue
        K = m['markers']
        zone = {z['id']: z['name'] for z in m['zones']}
        out[m['id']] = dict(
            bounds=_bounds(m), spawn=m['spawn'], lamps=sum(k['type'] == 'lamp' for k in K),
            exits=[dict(to=k['to'], at=k['at'], name=k['name']) for k in K if k['type'] == 'exit'],
            walks=[dict(to=k['to'], at=k['at']) for k in K if k['type'] == 'walk'],
            settle=[dict(id=k['id'], home=k['home'], name=k['name'], zone=k.get('zone', '')) for k in K if k['type'] == 'settle'],
            rumors=[dict(id=k['id'], kind='named' if k.get('reward') == 'named' else 'hidden') for k in K if k.get('reward') == 'named' or k.get('hidden_by')],
            ids={k['id']: k['at'] for k in K if k['type'] in IDS}, zones=zone)
    with open(path, 'w', encoding='utf-8') as f:
        f.write('{\n' + ',\n'.join(f' "{i}": {json.dumps(v, ensure_ascii=False)}' for i, v in out.items()) + '\n}\n')
