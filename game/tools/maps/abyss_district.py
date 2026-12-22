#!/usr/bin/env python3
"""대심연 첫 나라 「모래의 왕국」 깊이 1 「바깥 문 구역」(기획서 20 「수도의 크기」, 시트 12 「깊이1_도면」).

    python3 tools/maps/abyss_district.py      (shapely · numpy 필요)

[만드는 중, 게임이 아직 읽지 않는다] 지금 게임의 abyss_01은 abyss_map.py가 만든 짧은 길이다. AbyssView가 이 자료를 그리게 된 뒤에
district_01.json을 data/maps/abyss_01.json으로 옮긴다.

길을 미터로 놓으면 나머지가 거기서 나온다.
  data/abyss/district_01.json       규칙이 읽는 지도(걸을 곳·막힌 곳·구역·창·전망)
  data/abyss/district_01_view.json  그림(AbyssView)이 읽는 것: 바닥·집·지붕·창·물건·밤이 드는 거리

지키는 것
 1) 수도 한가운데(왕궁)는 화면 위쪽(-x, -z)에 있다. 문은 바깥쪽 끝, 전망은 안쪽 끝이라 길이 늘 가운데를 향해 들어간다.
 2) 길가 집의 높이는 「그 집이 가리는 땅」으로 정한다: 카메라가 55도로 내려다보므로 높이 h인 집은 화면 위쪽 0.7h를 가린다.
    걸을 곳을 가리면 낮추고, 그래도 가리면 난간만 두고 집은 발밑으로 내린다.
 3) 물건은 낱개로 뿌리지 않는다. 자리마다 하던 일이 있고(줄 서기·물 긷기·빵 굽기·짐 풀기) 그 일의 모양대로 놓는다.
"""
import base64
import json
import math
import os
import random
import zlib

import numpy as np
import shapely
from shapely.affinity import translate
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import substring, unary_union
from shapely.prepared import prep

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "data", "maps")
RNG = random.Random(812)
CORE = (-187.0, -186.0)          # 왕궁(수도 한가운데)
RIM = 338.0                      # 이 안쪽은 허공: 아래 단으로 떨어진다
UP = (-math.sqrt(0.5), -math.sqrt(0.5))   # 화면 위쪽
HIDE = 1.0 / math.tan(math.radians(55.0))


def _r(pts):
    return [(380.0 - x, 306.0 - z) for x, z in pts]


# id, 이름, 갈래, 점들, 폭(점 하나면 지름)
MAIN = [
    ("door", "닫힌 문 앞", "고요", _r([(38, 12)]), 20),
    ("stair", "담 사이 계단", "고요", _r([(38, 12), (38, 58)]), 3.5),
    ("still", "모래가 그치는 마당", "기척", _r([(38, 74)]), 30),
    ("alley", "첫 골목", "싸움", _r([(38, 74), (74, 84), (112, 80), (122, 81)]), 10),
    ("well", "우물 광장", "싸움", _r([(142, 82)]), 54),
    ("supper", "저녁상이 있는 집", "신비", _r([(142, 82), (182, 54), (196, 42)]), 6),
    ("doors", "문마다 나와 선 거리", "싸움", _r([(196, 42), (236, 46), (282, 62), (318, 60)]), 18),
    ("broken", "무너진 담", "여운", _r([(330, 70)]), 22),
    ("tunnel", "모래 물길", "고요", _r([(330, 70), (338, 120), (326, 170), (344, 222), (352, 262)]), 3.5),
    ("ledge", "발밑의 수도", "전망", _r([(350, 276)]), 34),
    ("chain", "사슬 위", "고요", _r([(350, 276), (298, 250), (272, 236)]), 7),
    ("turned", "등 돌린 사람들", "기척", _r([(262, 230)]), 36),
    ("steps", "층층 계단 어귀", "싸움", _r([(262, 230), (232, 196), (204, 176)]), 14),
    ("stairs", "층층 계단 광장", "싸움", _r([(196, 164)]), 72),
    ("needle", "해시계의 바늘 아래", "신비", _r([(196, 164), (142, 176), (118, 182)]), 8),
    ("dial", "해시계 마당", "신비", _r([(108, 184)]), 52),
    ("great", "큰 거리", "싸움", _r([(108, 184), (86, 214), (92, 256), (150, 284), (226, 290)]), 26),
    ("lit", "불 켜진 집", "고요", _r([(226, 290), (250, 292)]), 9),
    ("lamp", "다음 등불", "고요", _r([(256, 292)]), 16),
]
SIDE = [
    ("back", "물 긷던 뒷골목", _r([(142, 82), (120, 120), (92, 134), (60, 122), (38, 74)]), 7),
    ("grain", "곡식 창고 셋", _r([(236, 46), (240, 20), (286, 18), (318, 60)]), 9),
    ("bake", "빵 굽던 집들", _r([(196, 42), (206, 84), (226, 112), (276, 108), (282, 62)]), 8),
    ("clock", "물시계 공방", _r([(276, 108), (290, 150), (262, 170), (232, 196)]), 8),
    ("tower", "해 재는 이의 탑", _r([(108, 184), (60, 176), (34, 200), (40, 236), (86, 214)]), 9),
    ("winch", "사슬 감는 터", _r([(150, 284), (168, 246), (196, 232), (196, 164)]), 10),
]
# 길가에 더 붙인 방: 저녁상이 놓인 집 안
ROOM = ("supper_room", "저녁상이 있는 집", "신비", _r([(182, 54)]), 15)


def shp(p, w):
    if len(p) == 1:
        return Point(p[0]).buffer(w / 2, 24)
    return LineString(p).buffer(w / 2, cap_style=1, join_style=1, quad_segs=6)


SPOTS = [(i, n, k, p, w) for i, n, k, p, w in MAIN] + [ROOM] + [(i, n, "옆길", p, w) for i, n, p, w in SIDE]
SHAPE = {i: shp(p, w) for i, n, k, p, w in SPOTS}
PATH = {i: (p, w) for i, n, k, p, w in SPOTS}
LAND = unary_union(list(SHAPE.values()))

# ------------------------------------------------------------------ 자리 잡는 자


def along(i, s, off=0.0):
    """길 i에서 s m 간 자리, 오른쪽으로 off m. 돌려줌 = x, z, 나아가는 각(도: 0 = +x, 90 = +z)."""
    ln = LineString(PATH[i][0])
    a, b = ln.interpolate(max(s - 0.6, 0)), ln.interpolate(min(s + 0.6, ln.length))
    t = math.atan2(b.y - a.y, b.x - a.x)
    q = ln.interpolate(s)
    return q.x - math.sin(t) * off, q.y + math.cos(t) * off, math.degrees(t)


def up_side(i, s):
    """길의 어느 쪽이 화면 위쪽인가(+1 = 오른쪽)."""
    _, _, d = along(i, s)
    t = math.radians(d)
    return 1.0 if (-math.sin(t) * UP[0] + math.cos(t) * UP[1]) > 0 else -1.0


def center(i):
    return PATH[i][0][0]


PROPS = []      # [무엇, x, z, 도는 각(도), 크기, 변주]
BLOCKS = []
PEOPLE = []     # 모래로 굳은 사람 [x, z, 바라보는 각(도), 자세]


def put(kind, x, z, deg=0.0, k=1.0, r=0.0, var=None, line=None):
    PROPS.append([kind, round(x, 2), round(z, 2), round(deg % 360, 1), round(k, 3), round(RNG.random() if var is None else var, 3)])
    if r > 0:
        BLOCKS.append({"shape": "circle", "c": [round(x, 2), round(z, 2)], "r": round(r, 2), "look": kind, "h": 1.0})
    if line:                                    # 길쭉한 물건: (절반 길이, 폭) — 도는 각을 따라
        t = math.radians(deg)
        dx, dz = math.cos(t) * line[0], math.sin(t) * line[0]
        BLOCKS.append({"shape": "path", "pts": [[round(x - dx, 2), round(z - dz, 2)], [round(x + dx, 2), round(z + dz, 2)]],
                       "w": line[1], "look": kind, "h": 1.0})


def person(x, z, deg, pose="stand"):
    PEOPLE.append([round(x, 2), round(z, 2), round(deg % 360, 1), pose])
    BLOCKS.append({"shape": "circle", "c": [round(x, 2), round(z, 2)], "r": 0.35, "look": "person", "h": 1.6})


def polar(c, r, deg):
    t = math.radians(deg)
    return c[0] + math.cos(t) * r, c[1] + math.sin(t) * r


# ------------------------------------------------------------------ 자리마다 하던 일

def dress():
    # 닫힌 문 앞: 문을 등지고 나서면 떠나려던 이들의 짐이 문 쪽으로 줄지어 있다
    c = center("door")
    for i, a in enumerate((118, 136, 214, 232)):
        x, z = polar(c, 8.2, a)
        put("bundle", x, z, a + 90, 1.0, 0.75)
    put("jar", *polar(c, 8.6, 125), 0, 1.0, 0.4)
    put("jar", *polar(c, 8.7, 222), 0, 1.0, 0.4)

    # 모래가 그치는 마당: 문이 열리기를 기다리던 자리. 둥근 돌의자 세 줄이 계단 쪽을 보고, 짐은 제 자리 발치에 놓였다
    c = center("still")
    for r, a0, a1 in ((6.2, 200, 330), (9.4, 196, 338), (12.4, 204, 332)):
        n = max(int(math.radians(a1 - a0) * r / 3.4), 2)
        for i in range(n):
            a = a0 + (a1 - a0) * (i + 0.5) / n
            if abs(a - 218) < 9 or abs(a - 268) < 10:     # 의자 사이 통로
                continue
            x, z = polar(c, r, a)
            put("bench", x, z, a + 90, 1.0, line=(0.95, 0.75))
            if RNG.random() < 0.55:
                x2, z2 = polar(c, r - 1.05, a + RNG.uniform(-5, 5))
                put(RNG.choice(["bundle", "jar", "jar"]), x2, z2, RNG.uniform(0, 360), RNG.uniform(0.7, 0.9), 0.35)
            if RNG.random() < 0.30:
                person(x, z, a + 180, "sit")
    put("sunring", *polar(c, 13.4, 250), 340, 1.0, 1.0)

    # 첫 골목: 창 아래마다 돌의자 둘, 문 곁마다 물 항아리 셋. 저녁에 창빛 아래로 나와 앉던 거리
    ln = LineString(PATH["alley"][0]).length
    for s in range(24, int(ln) - 6, 9):
        side = up_side("alley", s)
        x, z, d = along("alley", s, side * 4.3)
        put("bench", x, z, d, 1.0, line=(0.95, 0.7))
        if s % 2 == 0:
            person(x, z, d + (90 if side < 0 else -90), "sit")
        for j in range(3):
            x, z, d = along("alley", s + 3.6 + j * 0.75, side * (4.35 - 0.25 * (j % 2)))
            put("jar", x, z, 0, RNG.uniform(0.8, 1.15), 0.36)
        x, z, d = along("alley", s + 5, -side * 4.45)
        put("post", x, z, d, 1.0, 0.25)

    # 우물 광장: 우물에서 여덟 갈래 물골이 나가 물받이로 든다. 항아리 줄 셋이 우물로 이어지고, 둘레에 빨래터와 그늘 기둥
    c = center("well")
    put("well", *c, 0, 1.0, 4.4)
    for i in range(8):
        a = 22.5 + i * 45
        put("runnel", *polar(c, 10.6, a), a, 1.0)
        x, z = polar(c, 17.2, a)
        put("basin", x, z, a + 90, 1.0, 1.45)
        if i % 2 == 0:
            for j in range(2):
                x2, z2 = polar(c, 17.4, a + (8 if j else -8))
                put("jar", x2, z2, 0, RNG.uniform(0.8, 1.1), 0.36)
    for a, n in ((86, 11), (205, 10), (318, 8)):        # 물 받으러 선 줄: 앞은 사람이, 뒤는 항아리만 남았다
        for j in range(n):
            x, z = polar(c, 6.2 + j * 1.05, a + math.sin(j * 0.7) * 3.5)
            if j < 3:
                person(x, z, a + 180, "stand")
            else:
                put("jar", x, z, 0, RNG.uniform(0.85, 1.15), 0.36)
    for i in range(9):                                 # 화면 위쪽 반원: 빈 해를 인 기둥이 광장을 두른다
        a = 158 + i * 16.5
        if 0 < abs(a - 215) < 7:
            continue
        put("column", *polar(c, 23.6, a), a, 1.0, 0.75)
    for a in (120, 134, 148):
        x, z = polar(c, 22.0, a)
        put("rack", x, z, a + 90, 1.0, line=(1.6, 0.4))

    # 저녁상이 있는 집: 상 하나, 그릇 여덟, 의자 여덟. 하나만 뒤로 밀려나 있다
    c = center("supper_room")
    put("table", c[0] - 2.6, c[1] - 3.2, 35, 1.0, line=(1.9, 1.4))
    put("hearth", *polar(c, 6.3, 262), 0, 1.0, 0.9)
    for j, a in enumerate((160, 170, 180)):
        put("jar", *polar(c, 6.7, a), 0, 0.8 + 0.12 * j, 0.36)

    # 문마다 나와 선 거리: 문간마다 디딤돌과 항아리, 거리 가운데로 해 고리 등대가 40m마다. 난간 쪽에는 접힌 좌판
    ln = LineString(PATH["doors"][0]).length
    for s in range(6, int(ln) - 6, 13):
        side = up_side("doors", s)
        x, z, d = along("doors", s, side * 7.6)
        put("doorstep", x, z, d, 1.0)
        person(x + RNG.uniform(-0.5, 0.5), z + RNG.uniform(-0.3, 0.3), d + (90 if side < 0 else -90), "stand")
        for j in range(2):
            x, z, d = along("doors", s + 2.4 + j * 0.8, side * 7.9)
            put("jar", x, z, 0, RNG.uniform(0.8, 1.2), 0.36)
        x, z, d = along("doors", s + 6, -side * 7.3)
        put("stall" if (s // 13) % 2 else "cart", x, z, d + (180 if side > 0 else 0), 1.0, line=(1.5, 1.6))
    for s in (30, 70, 108):
        x, z, d = along("doors", s, 0)
        put("sunring", x, z, d + 90, 1.0, 1.0)

    # 무너진 담: 위쪽 큰 벽이 길을 덮쳤다. 쓰러진 토막은 한 벽에서 나온 것이라 결이 같은 쪽으로 누웠다
    c = center("broken")
    for q in ((-6.5, -6.0, 1.3), (-2.4, -7.6, 1.1), (1.6, -7.0, 0.9), (-7.8, -1.6, 1.0), (4.6, -5.0, 0.7), (6.8, 2.8, 0.55)):
        put("slab", c[0] + q[0], c[1] + q[1], 28 + RNG.uniform(-8, 8), q[2], 1.35 * q[2])

    # 모래 물길: 물길을 두른 갈비 열셋과 모래에 잠긴 나룻배 둘
    for j in range(13):
        s = 18 + j * 13.2
        x, z, d = along("tunnel", s, 0)
        put("rib", x, z, d, 1.0)

    # 등 돌린 사람들: 모두 왕궁 쪽을 보고 서 있다. 가운데 줄이 비어 그 사이로 지나간다
    c = center("turned")
    face = math.degrees(math.atan2(CORE[1] - c[1], CORE[0] - c[0]))
    t = math.radians(face)
    for row in range(-3, 4):
        for col in range(-5, 6):
            if abs(col) < 1 or (abs(row) == 3 and abs(col) > 3):
                continue
            u, v = row * 3.6 + RNG.uniform(-0.5, 0.5), col * 2.5 + RNG.uniform(-0.45, 0.45)
            x, z = c[0] + math.cos(t) * u - math.sin(t) * v, c[1] + math.sin(t) * u + math.cos(t) * v
            if math.hypot(x - c[0], z - c[1]) > 15.2 or SHAPE["steps"].buffer(-5.2).contains(Point(x, z)) or SHAPE["chain"].contains(Point(x, z)):
                continue
            person(x, z, face + RNG.uniform(-7, 7), "stand")

    # 층층 계단 광장: 가운데 연단과 빈 해, 둘레로 앉던 단. 단은 네 갈래로 트여 있다
    c = center("stairs")
    put("dais", *c, 0, 1.0, 5.2)
    for r in (13.0, 18.5, 24.0, 29.5):
        n = int(TAU * r / 6.2)
        for i in range(n):
            a = 360.0 * (i + 0.5) / n
            gap = min(abs((a - g + 180) % 360 - 180) for g in (30, 90, 167, 250, 330))
            if gap < 17 * 13.0 / r + 6 or RNG.random() < 0.12:
                continue
            put("tier", *polar(c, r, a), a + 90, 1.0, line=(2.3, 1.0))
            if RNG.random() < 0.16:
                x, z = polar(c, r, a)
                person(x, z, a + 180, "sit")
    for a in (60, 125, 205, 290):
        put("column", *polar(c, 33.4, a), a, 1.25, 0.95)

    # 해시계: 바늘 하나가 길 위로 40m 누워 있고, 마당에는 열두 시각 돌. 그림자가 멎은 자리의 돌만 닳아 있다
    c = center("dial")
    put("gnomon", *c, 0, 1.0, 3.4)
    for i in range(12):
        a = i * 30 + 15
        x, z = polar(c, 19.5, a)
        put("hour", x, z, a, 1.0, 0.95, var=i / 12.0)
    for i in range(24):
        put("tick", *polar(c, 14.0, i * 15), i * 15, 1.0)

    # 큰 거리: 장이 서던 길. 가운데 등대 고리가 두 줄로 서고, 화면 위쪽엔 좌판, 난간 쪽엔 짐 부리던 수레와 자루
    ln = LineString(PATH["great"][0]).length
    s = 34
    n = 0
    while s < ln - 12:
        side = up_side("great", s)
        for o in (-1, 1):
            x, z, d = along("great", s, o * 4.6)
            put("sunring" if n % 2 == 0 else "planter", x, z, d + 90, 1.0, 1.0)
        for j in range(3):
            x, z, d = along("great", s + 3 + j * 4.4, side * 10.4)
            put("stall", x, z, d + (180 if side < 0 else 0), 1.0, line=(1.6, 1.7))
            if j != 1:
                x, z, d = along("great", s + 3 + j * 4.4, side * 8.4)
                put(RNG.choice(["jar", "sacks", "jar"]), x, z, d, 1.0, 0.45)
        x, z, d = along("great", s + 6, -side * 10.6)
        put("cart", x, z, d, 1.0, line=(1.6, 1.6))
        x, z, d = along("great", s + 9.6, -side * 10.8)
        put("sacks", x, z, d, 1.0, 0.8)
        s += 17
        n += 1

    # 다음 등불: 아직 꺼진 등불 하나
    c = center("lamp")
    put("lantern", c[0] - 3.0, c[1] - 2.0, 0, 1.0, 1.0)
    for a in (150, 185, 300):
        put("bench", *polar(c, 6.2, a), a + 90, 1.0, line=(0.95, 0.7))

    # 옆길 여섯
    ln = LineString(PATH["back"][0]).length
    for s in range(34, int(ln) - 20, 7):               # 뒷골목: 지게 받침과 줄 선 항아리
        o = up_side("back", s)
        for j in range(4):
            x, z, d = along("back", s + j * 0.8, o * 2.95)
            put("jar", x, z, 0, RNG.uniform(0.75, 1.2), 0.36)
        if s % 2:
            x, z, d = along("back", s + 4, -o * 2.9)
            put("rack", x, z, d, 0.8, line=(1.3, 0.3))
    for j, s in enumerate((36, 57, 78)):               # 곡식 창고: 배가 부른 통 셋. 하나는 터져 모래만 흘러나온다
        x, z, d = along("grain", s, up_side("grain", s) * 2.6)
        put("silo", x, z, d, 1.0, 2.6, var=j / 3.0)
        for i in range(3):
            x, z, d = along("grain", s + 4 + i * 1.3, up_side("grain", s) * 3.6)
            put("sacks", x, z, d + 20 * i, 0.9, 0.6)
    ln = LineString(PATH["bake"][0]).length
    for s in range(20, int(ln) - 14, 15):              # 빵 굽던 집들: 화덕과 반죽 상
        o = up_side("bake", s)
        x, z, d = along("bake", s, o * 3.1)
        put("oven", x, z, d + (180 if o < 0 else 0), 1.0, 1.25)
        x, z, d = along("bake", s + 4.2, o * 3.2)
        put("board", x, z, d, 1.0, line=(1.1, 0.8))
        x, z, d = along("bake", s + 6.6, o * 3.4)
        put("sacks", x, z, d, 0.8, 0.5)
    for s in (24, 44, 66, 88):                         # 물시계 공방: 위 그릇에서 아래 그릇으로 듣던 물, 지금은 모래
        x, z, d = along("clock", s, up_side("clock", s) * 2.9)
        put("clepsydra", x, z, d, 1.0, 1.0)
        x, z, d = along("clock", s + 5, up_side("clock", s) * 3.3)
        put("board", x, z, d, 1.0, line=(1.1, 0.7))
    x, z, d = along("tower", 86, up_side("tower", 86) * 3.4)   # 해 재는 이의 탑: 눈금 고리 셋을 겹친 기구
    put("sphere", x, z, d, 1.0, 1.5)
    for s in (52, 70, 104, 122):
        x, z, d = along("tower", s, up_side("tower", s) * 3.6)
        put("hour", x, z, d, 0.8, 0.8)
    for s in (52, 78):                                 # 사슬 감는 터: 어른 키 두 배의 얼레와 남은 고리
        x, z, d = along("winch", s, up_side("winch", s) * 3.0)
        put("winch", x, z, d, 1.0, line=(2.2, 2.2))
    for s in (64, 92, 99):
        x, z, d = along("winch", s, -up_side("winch", s) * 3.4)
        put("link", x, z, d, 1.0, line=(1.3, 1.2))


TAU = math.tau

# 다가가 끌 수 있는 창: 거리 → [길 위 자리(m)]. 거리의 창은 하나를 끄면 모두 꺼진다
WINDOWS = {"alley": 33, "well": None, "doors": 58, "steps": 30, "great": 96, "back": 70, "bake": 66}
STREETS = {   # 밤이 함께 드는 땅
    "alley": ["alley"], "well": ["well"], "doors": ["doors"], "steps": ["steps", "stairs"],
    "great": ["great"], "back": ["back"], "bake": ["bake"],
}

# ------------------------------------------------------------------ 집


def tris(poly):
    out = []
    for g in (poly.geoms if hasattr(poly, "geoms") else [poly]):
        if g.is_empty or g.area < 1e-3 or g.geom_type != "Polygon":
            continue
        for t in shapely.constrained_delaunay_triangles(g).geoms:
            for x, z in list(t.exterior.coords)[:3]:
                out += [round(x, 2), round(z, 2)]
    return out


def rings(poly):
    out = []
    for g in (poly.geoms if hasattr(poly, "geoms") else [poly]):
        if g.is_empty or g.geom_type != "Polygon" or g.area < 1e-3:
            continue
        g = orient(g, 1.0)
        for r in [g.exterior] + list(g.interiors):
            out.append([round(v, 2) for p in list(r.coords)[:-1] for v in p])
    return out


def polys(g):
    return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if q.geom_type == "Polygon" and q.area > 0.05]


def shadow(poly, h):
    """높이 h인 몸이 화면에서 가리는 땅."""
    return unary_union([poly, translate(poly, UP[0] * h * HIDE, UP[1] * h * HIDE)]).convex_hull


def spot_of(p):
    q = Point(p)
    return min(SHAPE, key=lambda i: (SHAPE[i].distance(q), SHAPE[i].area))


def build_houses():
    prisms, wins, doors = [], [], []       # prisms: [재질, y0, y1, 테두리들, 윗면 삼각형들]
    inner = LAND.buffer(-0.6)
    pin = prep(inner)
    no_house = unary_union([SHAPE["ledge"].buffer(26), LineString(PATH["chain"][0]).buffer(15)])
    taken = []
    stats = {"tall": 0, "low": 0}
    ring_list = []
    for g in polys(LAND):
        g = orient(g, 1.0)
        ring_list += [g.exterior] + list(g.interiors)

    def prism(mat, y0, y1, poly):
        for q in polys(poly):
            q = q.simplify(0.04)
            prisms.append([mat, round(y0, 2), round(y1, 2), rings(q), tris(q)])

    for ring in ring_list:
        ln = LineString(ring.coords)
        s = RNG.uniform(0, 3)
        end = ln.length + s
        while s < end - 1.0:
            wid = min(RNG.uniform(7.5, 13.5), end - s)
            if end - s - wid < 4.0:
                wid = end - s
            a, b = s % ln.length, (s + wid) % ln.length
            s += wid
            if b > a:
                front = substring(ln, a, b)
            else:
                front = LineString(list(substring(ln, a, ln.length).coords) + list(substring(ln, 0, b).coords)[1:])
            front = front.simplify(0.12)
            if front.length < 1.0:
                continue
            mid = front.interpolate(front.length / 2)
            if no_house.contains(mid):
                continue
            here = spot_of((mid.x, mid.y))
            deep = RNG.uniform(6.5, 9.5)
            body = front.buffer(-deep, single_sided=True, join_style=2, mitre_limit=2.0).difference(LAND)
            near = [t for t in taken if t.intersects(body)]
            if near:
                body = body.difference(unary_union(near).buffer(0.02))
            ps = [q for q in polys(body.buffer(-0.05).buffer(0.05)) if q.distance(front) < 0.4]
            if not ps:
                continue
            body = max(ps, key=lambda q: q.area)
            # 얼마나 높여도 걸을 곳을 가리지 않나
            tall = 0.0
            for h in (16.0, 13.0, 10.5, 8.2, 6.4, 4.8):
                if h > (16.0 if RNG.random() < 0.55 else 10.5):
                    continue
                if shadow(body, h).intersection(inner).area < 1.5:
                    tall = h + RNG.uniform(-0.5, 0.5)
                    break
            if tall == 0.0 or body.area < 6.0:
                # 난간: 카메라 쪽. 집은 발밑으로 내려간다
                par = front.buffer(-0.75, single_sided=True, join_style=2, mitre_limit=2.0).difference(LAND)
                h = 0.85 if here not in ("stair", "tunnel", "supper") else 1.05
                prism("low", -14.0, h, par)
                stats["low"] += 1
                continue
            stats["tall"] += 1
            taken.append(body)
            lip = 0.75
            top = body.buffer(-0.8)
            prism("wall", -14.0 if not body.touches(LAND.buffer(0.1)) else -3.0, tall - lip, body)
            prism("wall", tall - lip, tall, body.difference(top) if not top.is_empty else body)
            # 앞면 꾸밈: 벽 밑 턱 · 층 띠 · 모서리 기둥
            face = front.buffer(0.34, single_sided=True, join_style=2, mitre_limit=2.0)
            prism("trim", -0.2, 0.42, face)
            floors = [y for y in (4.35, 9.7) if y < tall - 1.2]
            for y in floors:
                prism("trim", y, y + 0.38, face)
            prism("trim", tall - 0.5, tall + 0.12, front.buffer(0.42, single_sided=True, join_style=2, mitre_limit=2.0))
            if front.length > 5.0 and tall > 6:
                for q in (0.0, front.length):
                    p = front.interpolate(q)
                    prism("trim", -0.2, tall + 0.3, p.buffer(0.62, 3).difference(inner.buffer(0.1)))
            # 창과 문: 3.4m보다 좁은 앞면에는 두지 않는다
            n = int(front.length // 4.6)
            street = next((k for k, v in STREETS.items() if here in v), "")
            for j in range(n):
                q = front.length * (j + 0.5) / n
                p0, p1 = front.interpolate(q - 0.5), front.interpolate(q + 0.5)
                if p0.distance(p1) < 0.985:
                    continue                                  # 모서리에 걸친 자리
                p = front.interpolate(q)
                t = math.atan2(p1.y - p0.y, p1.x - p0.x)
                nx, nz = -math.sin(t), math.cos(t)            # 걷는 곳 쪽
                if not pin.contains(Point(p.x + nx * 1.4, p.y + nz * 1.4)):
                    nx, nz = -nx, -nz
                yaw = round(math.degrees(math.atan2(nx, nz)), 1)
                if (j % 2 == 1 or n == 1) and tall > 4.6 and here not in ("tunnel", "stair"):
                    doors.append([round(p.x, 2), round(p.y, 2), yaw, round(RNG.random(), 2)])
                    low_win = False
                else:
                    low_win = tall > 4.6 and RNG.random() < 0.6
                quiet = here in ("tunnel", "stair", "door", "still", "broken")
                lit = 0.0 if quiet else 0.42 if street else 0.12
                if low_win and not quiet:
                    wins.append([round(p.x, 2), 2.0, round(p.y, 2), yaw, 0.95, int(RNG.random() < lit * 0.6), street])
                for f, y in enumerate((7.0, 12.4)):
                    if y + 1.8 < tall:
                        wins.append([round(p.x, 2), y, round(p.y, 2), yaw, 1.3, int(RNG.random() < lit), street])
    return prisms, wins, doors, taken, stats


def build_roofs(taken):
    """길가 집 뒤를 메우는 둥근 집: [모양, x, z, 도는 각, 크기, 지붕 높이]"""
    rad = {0: 9.7, 1: 13.6, 2: 7.7, 3: 14.6, 4: 11.2, 6: 13.0, 7: 12.0}
    solid = unary_union([LAND.buffer(1.2)] + taken)
    psolid = prep(solid)
    inner = LAND.buffer(-0.6)
    void = Point(CORE).buffer(RIM, 64)
    out, used = [], []
    tries = [(RNG.uniform(-60, 440), RNG.uniform(-60, 366)) for _ in range(14000)]
    for x, z in tries:
        if void.contains(Point(x, z)) or math.hypot(x - CORE[0], z - CORE[1]) > 705:
            continue
        k = RNG.choice([0, 0, 1, 2, 3, 4, 6, 6, 7])
        sc = RNG.uniform(0.72, 1.05)
        r = rad[k] * sc
        if any(math.hypot(x - u[0], z - u[1]) < (r + u[2]) * 0.93 for u in used):
            continue
        q = Point(x, z).buffer(r * 0.96, 10)
        clash = psolid.intersects(q)
        top = None
        if not clash:
            for h in (30.0, 24.0, 18.0, 13.0, 9.0, 5.0):
                if h > RNG.uniform(7, 34):
                    continue
                if shadow(q, h).intersection(inner).area < 2.0:
                    top = h * RNG.uniform(0.85, 1.0)
                    break
        if top is None:
            if clash and LAND.buffer(0.3).intersects(q):
                continue
            top = RNG.uniform(-10.5, -3.0)                    # 난간 너머 발밑의 지붕
        used.append((x, z, r))
        out.append([k, round(x, 1), round(z, 1), round(RNG.uniform(0, 360)), round(sc, 2), round(top, 1)])
    return out


# ------------------------------------------------------------------ 바닥

def build_floor(step=3.0, chunk=48.0):
    out = {}
    edge = LAND.boundary
    cells = []
    x0, z0, x1, z1 = LAND.bounds
    pl = prep(LAND)
    for i in range(int(x0 // step), int(x1 // step) + 1):
        for j in range(int(z0 // step), int(z1 // step) + 1):
            b = box(i * step, j * step, (i + 1) * step, (j + 1) * step)
            if pl.contains(b):
                cells.append(b)
            elif pl.intersects(b):
                cells += polys(b.intersection(LAND))
    for c in cells:
        m = c.centroid
        t = tris(c) if len(c.exterior.coords) > 5 or not pl.contains(c) else None
        if t is None:
            a = c.bounds
            t = [a[0], a[1], a[2], a[1], a[2], a[3], a[0], a[1], a[2], a[3], a[0], a[3]]
        key = f"{int(m.x // chunk)}_{int(m.y // chunk)}"
        out.setdefault(key, []).extend(round(v, 2) for v in t)
    res = []
    for k, t in out.items():
        p = shapely.points(np.array(t).reshape(-1, 2))
        d = shapely.distance(edge, p)
        res.append([t, [round(float(max(0.0, 1.0 - v / 2.4)), 2) for v in d]])
    return res


def build_night(cell=2.0, w=192, h=156):
    """거리마다 밤이 드는 정도(0~255): 거리 안 255, 6m 밖 0. 거리 여덟까지 칸 여덟."""
    xs, zs = np.meshgrid((np.arange(w) + 0.5) * cell, (np.arange(h) + 0.5) * cell)
    pts = shapely.points(np.stack([xs.ravel(), zs.ravel()], 1))
    lay = np.zeros((8, h, w), np.uint8)
    for i, (k, ids) in enumerate(STREETS.items()):
        d = shapely.distance(unary_union([SHAPE[j] for j in ids]), pts).reshape(h, w)
        lay[i] = (np.clip(1.0 - (d - 1.0) / 7.0, 0, 1) * 255).astype(np.uint8)
    raw = lay.transpose(1, 2, 0)
    two = np.concatenate([raw[:, :, :4].reshape(-1), raw[:, :, 4:].reshape(-1)]).tobytes()
    return {"cell": cell, "w": w, "h": h, "streets": list(STREETS), "size": len(two), "data": base64.b64encode(zlib.compress(two, 9)).decode()}


# ------------------------------------------------------------------ 지도

def area(i):
    p, w = PATH[i]
    if len(p) == 1:
        return {"id": i, "shape": "circle", "c": [round(v, 2) for v in p[0]], "r": w / 2, "look": "ancient"}
    return {"id": i, "shape": "path", "pts": [[round(x, 2), round(z, 2)] for x, z in p], "w": w, "look": "ancient"}


def window_markers(wins):
    """손이 닿는 창: 거리마다 하나. 가장 가까운 앞면 창 자리를 켜 두고 표식을 붙인다."""
    out = []
    for k, s in WINDOWS.items():
        want = Point(*along(k, s)[:2]) if s else Point(*polar(center("well"), 26, 246))
        c = [w for w in wins if w[1] < 3 and w[6] == k]
        w = min(c, key=lambda q: want.distance(Point(q[0], q[2])))
        w[5] = 2
        t = math.radians(w[3])
        out.append({"id": "w_" + k, "type": "interact", "what": "window", "look": "abyss_window", "name": "금빛 창",
                    "at": [round(w[0] + math.sin(t) * 0.6, 2), round(w[2] + math.cos(t) * 0.6, 2)], "yaw": 0, "street": k})
    return out


def main():
    dress()
    prisms, wins, doors, taken, stats = build_houses()
    roofs = build_roofs(taken)
    marks = window_markers(wins)
    # 손대는 창 앞은 비운다
    for m in marks:
        q = Point(m["at"])
        for lst, at in ((BLOCKS, lambda b: Point(b["c"]) if "c" in b else LineString(b["pts"])),):
            lst[:] = [b for b in lst if at(b).distance(q) > 2.3]
        PROPS[:] = [p for p in PROPS if Point(p[1], p[2]).distance(q) > 2.3 or p[0] in ("runnel", "tick", "rib")]
        PEOPLE[:] = [p for p in PEOPLE if Point(p[0], p[1]).distance(q) > 2.0]
    c = center("still")
    v = center("ledge")
    marks += [
        {"id": "still", "type": "still", "at": list(c), "r": 6.0, "sec": 5.0},
        {"id": "vista", "type": "vista", "at": list(v), "r": 15.0, "zoom": 2.2, "sec": 2.5, "hold": 20.0},
    ]
    quiet = lambda i, n, a: {"id": i, "name": n, "areas": a, "camp": True}
    fight = lambda i, n, a, gap, packs: {"id": i, "name": n, "areas": a, "faction": "abyss_sand", "gap": gap, "packs": packs, "safe": 0}
    d = {
        "_note": "대심연 모래의 왕국 깊이 1 바깥 문 구역(기획서 20). tools/maps/abyss_district.py가 만듦. 그림은 src/view/abyss_view.gd.",
        "id": "abyss_01", "name": "모래의 왕국", "kind": "field", "theme": "abyss", "dark": False,
        "faction": "", "boss_name": "", "depth": "대심연", "about": "",
        "spawn": [round(center("door")[0], 1), round(center("door")[1] + 2, 1)],
        "areas": [area(i) for i, *_ in SPOTS], "blocks": BLOCKS, "landmarks": [], "markers": marks,
        "zones": [
            quiet("quiet", "닫힌 문 앞", ["door", "stair", "still"]),
            quiet("supper", "저녁상이 있는 집", ["supper_room", "supper"]),
            quiet("vista", "발밑의 수도", ["broken", "tunnel", "ledge", "chain", "turned"]),
            quiet("dial", "해시계 마당", ["dial", "needle"]),
            quiet("lamp", "다음 등불", ["lamp", "lit"]),
            fight("alley", "첫 골목", ["alley"], 13, 3),
            fight("well", "우물 광장", ["well"], 13, 6),
            fight("doors", "문마다 나와 선 거리", ["doors"], 11, 11),
            fight("steps", "층층 계단 광장", ["steps", "stairs"], 13, 14),
            fight("great", "큰 거리", ["great"], 13, 18),
            fight("back", "물 긷던 뒷골목", ["back"], 24, 3),
            fight("grain", "곡식 창고 셋", ["grain"], 24, 3),
            fight("bake", "빵 굽던 집들", ["bake"], 24, 4),
            fight("clock", "물시계 공방", ["clock"], 24, 3),
            fight("tower", "해 재는 이의 탑", ["tower"], 26, 4),
            fight("winch", "사슬 감는 터", ["winch"], 24, 3),
        ],
        "props": [],
    }
    view = {
        "_note": "abyss_district.py가 만듦. 손으로 고치지 않는다.",
        "core": CORE, "floor": build_floor(), "prisms": prisms, "roofs": roofs, "windows": wins, "doors": doors,
        "props": PROPS, "people": PEOPLE, "night": build_night(),
    }
    with open(os.path.join(OUT, "..", "abyss", "district_01.json"), "w") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    with open(os.path.join(OUT, "..", "abyss", "district_01_view.json"), "w") as f:
        json.dump(view, f, ensure_ascii=False, separators=(",", ":"))
    print("집", stats, "앞면 조각", len(prisms), "둥근 집", len(roofs), "창", len(wins), "켜진", sum(1 for w in wins if w[5]),
          "문", len(doors), "물건", len(PROPS), "사람", len(PEOPLE), "바닥", sum(len(t[1]) // 3 for t in view["floor"]))
    return view


if __name__ == "__main__":
    main()
