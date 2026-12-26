"""기운 쪽(기획서 29의 4-1, 12-26): 잿빛 들판의 밭담·비석·죽은 나무는 가장 가까운 구멍 쪽으로 눕는다.

땅이 구멍으로 주저앉은 흔적이라, 기운 쪽으로 걸으면 땅 밑으로 내려가는 곳이 나온다. 사람이 나중에 세운 것(고친 울타리·말뚝·등)은 곧다.
지도에 lean = {to 구멍 자리들, deg 가운데 각, far 닿는 거리}를 적고, 눕히는 것은 map_view `_lean`이 한다(각 = deg × 2 × (1 − 거리 ÷ far)).
들판 열한 장은 한 좌표를 쓰므로 옆 장의 구멍도 함께 적는다.

    python3 tools/maps/lean.py          # 다 지은 지도에 다시 적는다
"""
import glob
import json
import os

DEG, FAR = 7.0, 300.0
MAPS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'data', 'maps')


def put(maps):
    under = {m['id'] for m in maps if m.get('depth') == '지하'}
    land = [m for m in maps if m['id'].startswith('ash_')]
    holes = sorted([round(v, 1) for v in k['at'][:2]] for m in land for k in m['markers'] if k.get('to') in under)
    for m in land:
        m['lean'] = {'to': holes, 'deg': DEG, 'far': FAR}
    return land


if __name__ == '__main__':
    every = {}
    for path in glob.glob(os.path.join(MAPS, '*.json')):
        with open(path, encoding='utf-8') as fh:
            every[path] = json.load(fh)
    done = put(list(every.values()))
    for path, land in every.items():
        if any(land is d for d in done):
            with open(path, 'w', encoding='utf-8') as fh:
                json.dump(land, fh, ensure_ascii=False, indent=1)
    print('기운 쪽', len(done), '장, 구멍', done[0]['lean']['to'])
