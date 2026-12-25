"""탐식 군체의 어미 싸움터: 바닥도 벽도 벌집이다(12-26). 둥근 방에 무더기만 놓였을 때는 맨 바위 굴로 보였다.

바닥은 여섯모 칸 서른일곱 개짜리 조각 셋을 격자에 맞춰 이어 깐다(tools/maps/last_room.py COMB). 조각이 육각형이라 60도씩 돌려도 이가 맞는다.
칸 턱은 6cm로 낮다: 11cm이던 때는 붉은 공격 예고를 가렸다(g1.3.820, 시험 test_telegraph). 벽은 안으로 휘어 사람을 감싸고, 칸마다 비었거나 막혔거나 알이 들었다.
앞은 -Y.

    python3 tools/assets/comb_kit.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, Vector  # noqa: E402
from last_kit import SHELL, WING  # noqa: E402
from mathutils import noise  # noqa: E402

DARK, WAX = "den_dark", "bh_wax"       # 밀랍: 밝은 누런 턱이라 어두운 굴에서도 칸이 읽힌다
PITCH = 1.5                 # 바닥 칸 사이(m). last_room.py가 같은 값으로 깐다
RINGS = 3                   # 가운데 칸 둘레로 세 겹 = 37칸
HEX = [(math.cos(math.radians(60 * k + 30)), math.sin(math.radians(60 * k + 30))) for k in range(6)]


def cell(p, at, r, rim, deep, kind, base, tone=WAX, bed=DARK, dome=.16):
    """여섯모 칸 하나. at(x, y, z) = 칸 평면의 점을 물건 자리로 옮기는 함수(z = 바깥으로). kind = 빈 칸·막힌 칸, base = 밑동까지의 깊이, bed = 칸 바닥 재질.
    밑까지 막힌 덩이로 짓는다: 열린 그릇으로 두면 저장할 때 안팎이 뒤집혀 게임에서 빈 칸이 안 보인다."""
    new, inner = p.bm.verts.new, r - rim
    out = [new(at(x * r, y * r, 0)) for x, y in HEX]
    lip = [new(at(x * inner, y * inner, 0)) for x, y in HEX]
    under = [new(at(x * r, y * r, -base)) for x, y in HEX]
    top, low = p._m(tone), p._m(SHELL)

    def face(vs, k):
        p.bm.faces.new(vs).material_index = k
    for a in range(6):
        b = (a + 1) % 6
        face((out[a], out[b], lip[b], lip[a]), top)
        face((under[a], under[b], out[b], out[a]), low)
    face(under[::-1], low)
    if kind == 'shut':                                                  # 밀랍으로 막은 칸: 가운데가 봉긋하다
        mid = new(at(0, 0, inner * dome))
        for a in range(6):
            face((lip[a], lip[(a + 1) % 6], mid), low)
        return
    foot = [new(at(x * inner * .82, y * inner * .82, -deep)) for x, y in HEX]
    for a in range(6):
        b = (a + 1) % 6
        face((lip[a], lip[b], foot[b], foot[a]), low)
    face(foot, p._m(bed))


def egg(p, at, r, h):
    """칸에 든 알: 칸보다 조금 솟는다. 끝에 빛을 두지 않는다(붉은 점은 적의 공격 예고로 읽힌다)."""
    rows = ((.55, -.35), (.8, .1), (.62, .62), (.22, .95))
    p.sheet(lambda u, v: at(math.cos(u * math.tau) * r * rows[round(v * 3)][0], math.sin(u * math.tau) * r * rows[round(v * 3)][0], h * rows[round(v * 3)][1]), 8, 3, SHELL)
    p.tube([at(0, 0, h * .9), at(0, 0, h * 1.02)], r * .2, WING, n=6)


def hexes(rings):
    return [(q, s) for q in range(-rings, rings + 1) for s in range(-rings, rings + 1) if abs(q + s) <= rings]


def floor(name, seed, shut, gone):
    """바닥 조각. shut = 밀랍으로 막은 칸의 몫, gone = 뜯겨 나가 맨 바위가 드러난 칸의 몫. 둘 다 무리 지어 나타난다(칸마다 따로 뽑으면 철망으로 보인다)."""
    p, g = Piece(), random.Random(seed)
    here = [(PITCH * (q + s / 2), PITCH * s * math.sqrt(3) / 2) for q, s in hexes(RINGS)]
    patch = {c: noise.noise(Vector((c[0] * .3 + seed * 7.3, c[1] * .3, seed))) + g.uniform(-.12, .12) for c in here}
    order = sorted(here, key=patch.get)
    bare, full = set(order[:round(len(order) * gone)]), set(order[round(len(order) * (1 - shut)):])
    for x, y in here:
        if (x, y) in bare:
            continue
        worn = any(math.hypot(x - u, y - v) < PITCH * 1.1 for u, v in bare) or g.random() < .12
        h = .07 if worn else .09                                        # 밑동(0)은 땅에 3cm 묻히고 칸 바닥은 땅 위로 나온다
        cell(p, lambda a, b, c, x=x, y=y, h=h: Vector((x + a, y + b, h + c)), PITCH / math.sqrt(3), .15, h - .045, 'shut' if (x, y) in full else 'open', h, WING if worn else WAX,
             DARK if g.random() < .25 else SHELL, dome=.06)
    p.save(name)


def bh_floor_a():
    floor("bh_floor_a", 3, .45, .08)


def bh_floor_b():
    floor("bh_floor_b", 8, .2, .45)


def bh_floor_c():
    floor("bh_floor_c", 21, .75, .0)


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
            cell(p, at, r, .13, .42, 'shut' if k < .32 else 'open', .6, WING if z > 3.2 or k > .8 else WAX, SHELL if k > .7 else DARK)
            if .32 <= k < .5:
                egg(p, lambda a, b, c: at(a, b, c - .2), r * .72, .42)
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
        cell(p, at, pitch / math.sqrt(3), .09, h * .6, 'open', h)
        if full:
            egg(p, lambda a, b, c, at=at: at(a, b, c - .12), .34, .5)
    p.save("bh_brood")


ALL = {k: v for k, v in list(globals().items()) if k.startswith("bh_") and callable(v)}
if __name__ == "__main__":
    for n in (sys.argv[1:] or ALL):
        ALL[n]()
        print("저장", n)
