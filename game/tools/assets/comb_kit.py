"""탐식 군체의 어미 싸움터: 바닥도 벽도 벌집이다(12-26). 둥근 방에 무더기만 놓였을 때는 맨 바위 굴로 보였다.

바닥은 여섯모 칸 서른일곱 개짜리 조각 셋을 격자에 맞춰 이어 깐다(tools/maps/last_room.py COMB). 조각이 육각형이라 60도씩 돌려도 이가 맞는다.
칸 턱은 밟고 지나가는 높이(11cm)다. 벽은 안으로 휘어 사람을 감싸고, 칸마다 비었거나 막혔거나 알이 들었다.
앞은 -Y.

    python3 tools/assets/comb_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, Vector  # noqa: E402
from last_kit import SHELL, WING  # noqa: E402

DARK, WARM = "den_dark", "rune_groove_glow"
PITCH = 1.5                 # 바닥 칸 사이(m). last_room.py가 같은 값으로 깐다
RINGS = 3                   # 가운데 칸 둘레로 세 겹 = 37칸
HEX = [(math.cos(math.radians(60 * k + 30)), math.sin(math.radians(60 * k + 30))) for k in range(6)]


def cell(p, at, r, rim, deep, kind, tone=WING):
    """여섯모 칸 하나. at(x, y, z) = 칸 평면의 점을 물건 자리로 옮기는 함수(z = 바깥으로). kind = 빈 칸·막힌 칸·알 든 칸."""
    new, inner = p.bm.verts.new, r - rim
    out = [new(at(x * r, y * r, 0)) for x, y in HEX]
    lip = [new(at(x * inner, y * inner, 0)) for x, y in HEX]
    top, low = p._m(tone), p._m(SHELL)

    def face(vs, k):
        p.bm.faces.new(vs).material_index = k
    for a in range(6):
        b = (a + 1) % 6
        face((out[a], out[b], lip[b], lip[a]), top)
    if kind == 'shut':                                                  # 밀랍으로 막은 칸: 가운데가 봉긋하다
        mid = new(at(0, 0, inner * .16))
        for a in range(6):
            face((lip[a], lip[(a + 1) % 6], mid), low)
        return
    foot = [new(at(x * inner * .82, y * inner * .82, -deep)) for x, y in HEX]
    for a in range(6):
        b = (a + 1) % 6
        face((lip[a], lip[b], foot[b], foot[a]), low)
    face(foot, p._m(DARK))


def egg(p, at, r, h, warm):
    """칸에 든 알: 칸보다 조금 솟는다."""
    rows = ((.55, -.35), (.8, .1), (.62, .62), (.22, .95))
    p.sheet(lambda u, v: at(math.cos(u * math.tau) * r * rows[round(v * 3)][0], math.sin(u * math.tau) * r * rows[round(v * 3)][0], h * rows[round(v * 3)][1]), 8, 3, SHELL)
    p.tube([at(0, 0, h * .9), at(0, 0, h * 1.02)], r * .2, WARM if warm else WING, n=6)


def hexes(rings):
    return [(q, s) for q in range(-rings, rings + 1) for s in range(-rings, rings + 1) if abs(q + s) <= rings]


def floor(name, seed, shut, gone):
    """바닥 조각. shut = 막힌 칸의 몫, gone = 밟혀 턱이 닳은 칸의 몫."""
    p, g = Piece(), random.Random(seed)
    for q, s in hexes(RINGS):
        x, y = PITCH * (q + s / 2), PITCH * s * math.sqrt(3) / 2
        k = g.random()
        h = .05 if k > 1 - gone else .11
        cell(p, lambda a, b, c, x=x, y=y, h=h: Vector((x + a, y + b, h + c)), PITCH / math.sqrt(3), .13, h - .02, 'shut' if k < shut else 'open', SHELL if k > 1 - gone else WING)
    p.save(name)


def bh_floor_a():
    floor("bh_floor_a", 3, .3, .2)


def bh_floor_b():
    floor("bh_floor_b", 8, .14, .42)


def bh_floor_c():
    floor("bh_floor_c", 21, .5, .12)


def wall(name, seed, wide, tall, ragged):
    """벌집 벽: 가운데가 뒤로 물러나고 위가 앞으로 숙는다. 윗가장자리는 짓다 만 모양."""
    p, g = Piece(), random.Random(seed)
    pitch = .98
    r = pitch / math.sqrt(3)
    deep = lambda x, z: .9 - .045 * x * x + .16 * math.sin(z * 1.1 + x * .5) - .03 * z * z        # 벽면의 y(앞이 -)
    top = lambda x: tall - ragged * abs(math.sin(x * 1.3 + seed)) - .045 * x * x
    n = int(wide / pitch / 2) + 1
    for j in range(int(tall / (pitch * .866)) + 1):
        z = .3 + j * pitch * .866
        for i in range(-n, n + 1):
            x = (i + .5 * (j % 2)) * pitch
            if abs(x) > wide / 2 or z > top(x) or (z > top(x) - 1.0 and g.random() < .25):
                continue

            def at(a, b, c, x=x, z=z):
                X, Z = x + a, z + b
                return Vector((X, deep(X, Z) - c, max(Z, 0)))
            k = g.random()
            cell(p, at, r, .1, .42, 'shut' if k < .32 else 'open')
            if .32 <= k < .5:
                egg(p, lambda a, b, c: at(a, b, c - .2), r * .72, .42, g.random() < .3)
    back = lambda u, v: Vector(((u - .5) * wide, deep((u - .5) * wide, v * top((u - .5) * wide)) + .5 + .35 * (1 - v), v * max(1.2, top((u - .5) * wide) - 1.1)))
    p.sheet(back, 14, 8, SHELL)
    p.sheet(lambda u, v: back(u, v) + Vector((0, .3, 0)), 14, 8, SHELL)
    p.save(name)


def bh_wall_a():
    wall("bh_wall_a", 5, 9.0, 6.4, 1.2)


def bh_wall_b():
    wall("bh_wall_b", 12, 7.0, 4.6, 1.8)


def bh_brood():
    """알 칸: 바닥에서 솟은 낮은 벌집 덩이. 칸마다 알이 섰고 한쪽은 부화해 뜯겼다."""
    p, g = Piece(), random.Random(17)
    pitch = .82
    for q, s in hexes(3):
        x, y = pitch * (q + s / 2), pitch * s * .866
        d = math.hypot(x, y) / (pitch * 3)
        h = .62 * (1 - d ** 2.4) + .16
        if d > .95 and g.random() < .35:
            continue
        at = lambda a, b, c, x=x, y=y, h=h: Vector((x + a, y + b, h + c))
        full = q + s > -2 and g.random() < .7
        cell(p, at, pitch / math.sqrt(3), .08, h * .6, 'open')
        ring = [Vector((x + a * pitch / math.sqrt(3), y + b * pitch / math.sqrt(3), 0)) for a, b in HEX]
        for a in range(6):                                              # 옆면
            u, w = ring[a], ring[(a + 1) % 6]
            p.bm.faces.new([p.bm.verts.new(v) for v in (u, w, w + Vector((0, 0, h)), u + Vector((0, 0, h)))]).material_index = p._m(SHELL)
        if full:
            egg(p, lambda a, b, c, at=at: at(a, b, c - .12), .34, .5, g.random() < .25)
    p.save("bh_brood")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("bh_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
