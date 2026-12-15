#!/usr/bin/env python3
"""지도 데이터 만들기: game/data/maps/*.json + 위에서 본 미리보기 PNG.

지도는 '걸을 수 있는 모양(areas)'의 합집합에서 '막힌 모양(blocks)'을 뺀 것.
좌표 = 미터, x = 동쪽(화면 오른쪽), y = 남쪽(화면 아래). 북쪽(화면 위)이 -y.
모양: circle{c,r} · rect{min,max} · poly{pts} · path{pts,w}(폭 w인 길, 꺾이는 곳은 둥글게)
기준: 프로젝트 claude/쿼터뷰-Q3-기준서.md 3장(큰길·샛길 4개 이상·고리 2개 이상·열린 곳 2곳 이상·랜드마크·던전 방 5 + 고리 1).

사용: python3 game/tools/maps/build_maps.py [--preview /tmp/maps]
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', '..', 'data', 'maps'))


def circle(c, r, look, **kw): return dict(shape='circle', c=list(c), r=r, look=look, **kw)
def rect(mn, mx, look, **kw): return dict(shape='rect', min=list(mn), max=list(mx), look=look, **kw)
def poly(pts, look, **kw): return dict(shape='poly', pts=[list(p) for p in pts], look=look, **kw)
def path(pts, w, look, **kw): return dict(shape='path', pts=[list(p) for p in pts], w=w, look=look, **kw)


# ---------------------------------------------------------------- 지상 필드
def field_01():
    road = [(14, -10), (32, -18), (52, -16), (70, -26), (84, -44), (90, -62),
            (104, -78), (126, -84), (146, -92), (160, -103)]
    areas = [
        # 열린 곳(구역 4개)
        poly([(2, -2), (40, -2), (47, -10), (45, -30), (32, -40), (12, -38), (2, -26)], 'grass', id='z1_meadow'),
        poly([(40, -3), (78, -3), (90, -14), (92, -34), (78, -46), (56, -42), (44, -30)], 'farm', id='z2_farm'),
        poly([(70, -40), (106, -40), (112, -62), (70, -62)], 'stone', id='z3_court'),
        poly([(70, -58), (114, -58), (120, -86), (98, -94), (74, -88)], 'grass', id='z3_north'),
        poly([(112, -70), (150, -72), (176, -88), (178, -112), (150, -120), (122, -106), (110, -90)], 'ash', id='z4_plateau'),
        # 큰길(밝은 흙길)
        path(road, 8, 'road', id='main_road'),
        # 고리 1: 초소 들판 북쪽 → 서쪽 숲길 → 성벽 북쪽(성문 우회)
        path([(24, -36), (26, -52), (44, -70), (60, -78), (76, -80)], 7, 'trail', id='loop_west'),
        # 고리 2: 농가 동쪽 → 동쪽 언덕길 → 화로 고원(성문 우회)
        path([(90, -30), (110, -34), (128, -48), (134, -62), (132, -76)], 7, 'trail', id='loop_east'),
        # 샛길 + 끝 공간(보상)
        path([(26, -52), (14, -58)], 6, 'trail', id='b1_path'),
        circle((8, -60), 8, 'grass', id='b1_pocket'),
        path([(88, -12), (104, -8)], 6, 'trail', id='b2_path'),
        circle((112, -9), 7.5, 'stone', id='b2_pocket'),
        path([(80, -86), (64, -98)], 6, 'trail', id='b3_path'),
        circle((54, -104), 10, 'ash', id='b3_pocket'),
        path([(128, -48), (146, -42)], 6, 'trail', id='b4_path'),
        circle((154, -40), 8, 'grass', id='b4_pocket'),
        path([(124, -104), (112, -114)], 6, 'trail', id='b5_path'),
        circle((104, -117), 7.5, 'ash', id='b5_pocket'),
    ]
    blocks = [
        # 무너진 성벽: 성문(86~94)으로만 남북이 이어짐
        rect((64, -61.5), (86, -58.5), 'wall', h=4.5),
        rect((94, -61.5), (120, -58.5), 'wall', h=4.5),
        # 바위 무리·나무·무너진 담(길을 막지 않게)
        circle((22, -26), 2.2, 'rock', h=2.0), circle((25, -28), 1.4, 'rock', h=1.4),
        circle((8, -16), 1.0, 'tree', h=5.0), circle((38, -32), 1.0, 'tree', h=5.0),
        rect((56, -36), (64, -35), 'wall', h=1.6), rect((48, -24), (49, -18), 'fence', h=1.0),
        rect((74, -20), (75, -8), 'fence', h=1.0),
        circle((100, -50), 2.0, 'rock', h=2.4), circle((78, -48), 1.6, 'rock', h=1.8),
        circle((84, -74), 1.0, 'tree', h=5.0), circle((110, -72), 2.4, 'rock', h=2.6),
        circle((96, -86), 1.4, 'rock', h=1.6),
        circle((162, -82), 2.6, 'rock', h=3.0), circle((126, -96), 1.8, 'rock', h=2.0),
        circle((170, -98), 1.2, 'tree', h=5.5),
        circle((118, -40), 1.0, 'tree', h=5.0), circle((40, -60), 1.0, 'tree', h=5.0),
    ]
    landmarks = [
        dict(id='tower', look='tower', at=[38, -8], r=3.2, h=16, name='무너진 감시탑'),
        dict(id='farmhouse', look='house', at=[66, -12], size=[11, 7], h=6, name='버려진 농가'),
        dict(id='gate', look='gate', at=[90, -60], size=[8, 3], h=8, solid=False, name='성벽 문'),
        dict(id='brazier', look='brazier', at=[146, -102], r=3.5, h=4.5, name='거대 화로'),
    ]
    markers = [
        dict(id='entrance', type='exit', to='dungeon_01', at=[166, -108], r=2.2, name='잊힌 지하 묘소'),
        dict(id='b1', type='reward', reward='elite_chest', at=[8, -60], name='정예 무리 · 상자'),
        dict(id='b2', type='reward', reward='rune_altar', at=[112, -9], name='룬 제단'),
        dict(id='b3', type='reward', reward='named', at=[54, -104], name='네임드'),
        dict(id='b4', type='reward', reward='elite_chest', at=[154, -40], name='정예 무리 · 상자'),
        dict(id='b5', type='reward', reward='rune_altar', at=[104, -117], name='룬 제단'),
    ]
    zones = [
        dict(id='z1', name='무너진 초소', areas=['z1_meadow', 'b1_path', 'b1_pocket', 'loop_west']),
        dict(id='z2', name='버려진 농가', areas=['z2_farm', 'b2_path', 'b2_pocket', 'loop_east', 'b4_path', 'b4_pocket']),
        dict(id='z3', name='무너진 성벽', areas=['z3_court', 'z3_north', 'b3_path', 'b3_pocket']),
        dict(id='z4', name='거대 화로 고원', areas=['z4_plateau', 'b5_path', 'b5_pocket']),
    ]
    return dict(_note='지상 필드 1. build_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='field_01', name='잿빛 들판', kind='field', spawn=[14, -8],
                areas=areas, blocks=blocks, landmarks=landmarks, markers=markers, zones=zones)


# ---------------------------------------------------------------- 지하 던전
def dungeon_01():
    areas = [
        rect((-8, -8), (8, 6), 'crypt', id='r0_entry'),
        path([(0, -6), (0, -22)], 6, 'crypt', id='c1'),
        circle((0, -33), 11, 'crypt', id='r1_hall'),
        path([(-6, -40), (-24, -52)], 6, 'crypt', id='c2'),
        rect((-38, -66), (-18, -48), 'crypt', id='r2_west'),
        path([(6, -40), (24, -50)], 6, 'crypt', id='c3'),
        circle((30, -58), 9, 'crypt', id='r3_east'),
        path([(-28, -64), (-12, -84)], 6, 'crypt', id='c4'),
        path([(28, -66), (12, -84)], 6, 'crypt', id='c5'),
        rect((-16, -98), (16, -80), 'crypt', id='r4_hall'),
        path([(0, -96), (0, -110)], 5, 'crypt', id='c6'),
        circle((0, -115), 6, 'crypt', id='r5_rest'),
        path([(0, -120), (0, -132)], 6, 'crypt', id='c7'),
        circle((0, -150), 18, 'crypt', id='boss_room'),
    ]
    blocks = [
        circle((-6, -30), 1.0, 'pillar', h=5), circle((6, -30), 1.0, 'pillar', h=5),
        circle((-6, -38), 1.0, 'pillar', h=5), circle((6, -38), 1.0, 'pillar', h=5),
        rect((-34, -56), (-31, -54), 'coffin', h=1.0), rect((-25, -56), (-22, -54), 'coffin', h=1.0),
        rect((-34, -62), (-31, -60), 'coffin', h=1.0), rect((-25, -62), (-22, -60), 'coffin', h=1.0),
        circle((30, -58), 2.0, 'bones', h=1.2),
        circle((-10, -86), 1.0, 'pillar', h=5), circle((10, -86), 1.0, 'pillar', h=5),
        circle((-10, -94), 1.0, 'pillar', h=5), circle((10, -94), 1.0, 'pillar', h=5),
        circle((-10, -142), 1.2, 'pillar', h=6), circle((10, -142), 1.2, 'pillar', h=6),
        circle((-10, -158), 1.2, 'pillar', h=6), circle((10, -158), 1.2, 'pillar', h=6),
    ]
    landmarks = [
        dict(id='rest_brazier', look='brazier', at=[0, -115], r=1.2, h=1.6, name='쉼터 화로'),
        dict(id='boss_altar', look='altar', at=[0, -164], r=2.5, h=2.0, name='심연 제단'),
    ]
    markers = [
        dict(id='rest', type='rest', at=[0, -111], name='보스방 앞 쉼터'),
        dict(id='boss_gate', type='gate', at=[0, -131], w=6, name='보스방 문'),
        dict(id='boss', type='reward', reward='boss', at=[0, -152], name='보스'),
    ]
    zones = [
        dict(id='d1', name='묘소 입구', areas=['r0_entry', 'c1', 'r1_hall']),
        dict(id='d2', name='서쪽 납골실', areas=['c2', 'r2_west', 'c4']),
        dict(id='d3', name='동쪽 뼈 무덤', areas=['c3', 'r3_east', 'c5']),
        dict(id='d4', name='무너진 회랑', areas=['r4_hall', 'c6', 'r5_rest']),
        dict(id='d5', name='심연 제단', areas=['c7', 'boss_room']),
    ]
    return dict(_note='지하 던전 1. build_maps.py로 만든 파일 — 직접 고치지 말고 스크립트를 고친다.',
                id='dungeon_01', name='잊힌 지하 묘소', kind='dungeon', spawn=[0, 2],
                areas=areas, blocks=blocks, landmarks=landmarks, markers=markers, zones=zones)


# ---------------------------------------------------------------- 시험용
def test_open():
    return dict(_note='단위 시험용 열린 평지(60 x 60, 가운데 기둥 하나).', id='test_open', name='시험 평지',
                kind='field', spawn=[0, 0],
                areas=[rect((-30, -30), (30, 30), 'grass', id='all')],
                blocks=[rect((-2, -14), (2, -10), 'rock', h=2)],
                landmarks=[], markers=[dict(id='exit', type='exit', to='test_open', at=[25, 25], r=1.5, name='시험 출구')],
                zones=[dict(id='t', name='시험', areas=['all'])])


# ---------------------------------------------------------------- 미리보기
def contains(s, x, y):
    t = s['shape']
    if t == 'circle':
        return (x - s['c'][0]) ** 2 + (y - s['c'][1]) ** 2 <= s['r'] ** 2
    if t == 'rect':
        return s['min'][0] <= x <= s['max'][0] and s['min'][1] <= y <= s['max'][1]
    if t == 'poly':
        pts, inside, j = s['pts'], False, len(s['pts']) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]; xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside = not inside
            j = i
        return inside
    if t == 'path':
        r2 = (s['w'] / 2) ** 2
        p = s['pts']
        for i in range(len(p) - 1):
            ax, ay = p[i]; bx, by = p[i + 1]
            dx, dy = bx - ax, by - ay
            L = dx * dx + dy * dy
            u = 0 if L == 0 else max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / L))
            if (ax + u * dx - x) ** 2 + (ay + u * dy - y) ** 2 <= r2:
                return True
        return False
    return False


def landmark_block(lm):
    if 'size' in lm:
        sx, sy = lm['size']; x, y = lm['at']
        return rect((x - sx / 2, y - sy / 2), (x + sx / 2, y + sy / 2), lm['look'])
    return circle(lm['at'], lm['r'], lm['look'])


LOOK = {'grass': (58, 62, 44), 'farm': (78, 64, 44), 'stone': (88, 86, 82), 'ash': (72, 66, 64),
        'road': (150, 126, 90), 'trail': (112, 98, 72), 'crypt': (80, 80, 88)}


def preview(m, path_png, scale=4):
    from PIL import Image, ImageDraw
    xs, ys = [], []
    for a in m['areas']:
        for k in ('pts',):
            if k in a:
                xs += [p[0] for p in a[k]]; ys += [p[1] for p in a[k]]
        if 'c' in a:
            xs += [a['c'][0] - a['r'], a['c'][0] + a['r']]; ys += [a['c'][1] - a['r'], a['c'][1] + a['r']]
        if 'min' in a:
            xs += [a['min'][0], a['max'][0]]; ys += [a['min'][1], a['max'][1]]
    x0, x1, y0, y1 = min(xs) - 6, max(xs) + 6, min(ys) - 6, max(ys) + 6
    W, H = int((x1 - x0) * scale), int((y1 - y0) * scale)
    img = Image.new('RGB', (W, H), (14, 14, 16))
    px = img.load()
    blocks = m['blocks'] + [landmark_block(l) for l in m['landmarks'] if l.get('solid', True)]
    order = sorted(m['areas'], key=lambda a: 1 if a['look'] in ('road', 'trail') else 0)
    for j in range(H):
        y = y0 + (j + 0.5) / scale
        for i in range(W):
            x = x0 + (i + 0.5) / scale
            col = None
            for a in order:
                if contains(a, x, y):
                    col = LOOK.get(a['look'], (90, 90, 90))
            if col and any(contains(b, x, y) for b in blocks):
                col = (30, 28, 26)
            if col:
                px[i, j] = col
    d = ImageDraw.Draw(img)
    def P(p): return ((p[0] - x0) * scale, (p[1] - y0) * scale)
    for gx in range(int(x0 // 10 * 10), int(x1), 10):
        d.line([P((gx, y0)), P((gx, y1))], fill=(40, 40, 44))
    for gy in range(int(y0 // 10 * 10), int(y1), 10):
        d.line([P((x0, gy)), P((x1, gy))], fill=(40, 40, 44))
    for l in m['landmarks']:
        x, y = P(l['at']); d.ellipse([x - 6, y - 6, x + 6, y + 6], outline=(240, 200, 90), width=2)
        d.text((x + 8, y - 6), l['id'], fill=(240, 200, 90))
    for mk in m['markers']:
        x, y = P(mk['at'])
        c = {'exit': (120, 180, 255), 'reward': (255, 120, 90), 'rest': (120, 255, 140), 'gate': (255, 255, 255)}[mk['type']]
        d.rectangle([x - 5, y - 5, x + 5, y + 5], outline=c, width=2)
        d.text((x + 8, y + 2), mk['id'], fill=c)
    sx, sy = P(m['spawn']); d.ellipse([sx - 5, sy - 5, sx + 5, sy + 5], fill=(255, 255, 255))
    img.save(path_png)


def main():
    maps = [field_01(), dungeon_01(), test_open()]
    os.makedirs(OUT, exist_ok=True)
    for m in maps:
        with open(os.path.join(OUT, m['id'] + '.json'), 'w', encoding='utf-8') as f:
            json.dump(m, f, ensure_ascii=False, indent=1)
        print('저장', m['id'])
    if '--preview' in sys.argv:
        d = sys.argv[sys.argv.index('--preview') + 1]
        os.makedirs(d, exist_ok=True)
        for m in maps[:2]:
            preview(m, os.path.join(d, m['id'] + '.png'))
            print('미리보기', m['id'])


if __name__ == '__main__':
    main()
