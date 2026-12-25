"""봉인 고리 rt_ring_inner(12-24 다시): 고리 문·봉인 문 안과 균열 봉인 위에서 도는 고대 고리.

옛것은 24각 민짜 고리에 글자 줄을 붙인 것이라, 보스방 하강로 위에 누우면 흰 쇠테로 보였다.
이제 검은 돌 마디 열 개를 안팎 합금 테가 물고 있다. 한 마디는 반쯤 깨져 나갔고 바깥 테도 거기서 휘었다. 글자는 돌에 판 홈이고, 넷만 살아 있다.
가운데 원점, 축 Y, 앞은 -Y(게임이 눕히면 이쪽이 위). 크기는 옛것과 같다(안 2.2m · 바깥 2.78m).

    python3 tools/assets/seal_ring.py"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field_kit import Piece, Vector  # noqa: E402

TAU = math.tau
STONE, RIM, CLASP, DEAD, LIVE = "ring_stone", "ancient_alloy_old", "cg_soot", "menhir_groove", "rune_groove_glow"
N, BROKEN, LIVES = 10, 6, (0, 2, 5, 8)


def arc(p, prof, a0, a1, steps, mat, wob=None):
    """단면 prof[(r, y)]를 a0~a1로 돌린 닫힌 덩이. wob(a, r, y) → (r, y)로 휘거나 깬다."""
    rows = []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        q = [wob(a, r, y) if wob else (r, y) for r, y in prof]
        rows.append([p.bm.verts.new(Vector((math.cos(a) * r, y, math.sin(a) * r))) for r, y in q])
    k, n = p._m(mat), len(prof)
    for i in range(steps):
        for j in range(n):
            p.bm.faces.new((rows[i][j], rows[i][(j + 1) % n], rows[i + 1][(j + 1) % n], rows[i + 1][j])).material_index = k
    for row in (rows[0][::-1], rows[-1]):
        p.bm.faces.new(row).material_index = k


def block(r0, r1, d, c=.035):
    """모서리를 친 네모 단면(앞뒤 두께 ±d)."""
    return [(r0 + c, -d), (r1 - c, -d), (r1, -d + c), (r1, d - c), (r1 - c, d), (r0 + c, d), (r0, d - c), (r0, -d + c)]


def cut(p, a, r, du, dv, ln, w, tilt, mat, y):
    """마디 앞면에 판 획 하나. (du 둘레 쪽, dv 바깥 쪽)으로 옮긴 자리에 길이 ln, 기울기 tilt."""
    t, u = Vector((-math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, math.sin(a)))
    p.box(u * (r + dv) + t * du + Vector((0, y, 0)), (ln, .03, w), mat, (0, -(a + math.pi / 2) - tilt, 0), 0)


def rune(p, a, r, g, mat, y):
    """줄기 하나, 꺾인 가지 둘, 위에 튀는 획 하나 — 룬 문법."""
    cut(p, a, r, 0, 0, .3, .034, math.pi / 2, mat, y)
    for s in (-1, 1):
        cut(p, a, r, s * .07, g.uniform(-.09, .07), .15, .026, s * g.choice((.6, .8, -.7)), mat, y)
    cut(p, a, r, .09, .15, .1, .022, g.choice((.9, -.9)), mat, y)


def rt_ring_inner():
    p, g = Piece(), random.Random(83)
    step = TAU / N
    hurt = (BROKEN + .5) * step
    for k in range(N):
        a0, a1 = k * step + .014, (k + 1) * step - .014
        sink = g.uniform(-.014, .014)
        if k == BROKEN:
            jag = {}
            def chip(a, r, y, a0=a0, a1=a1):   # 바깥 절반이 떨어져 나간 거친 면
                f = (a - a0) / (a1 - a0)
                key = (round(a, 3), y > 0)
                jag.setdefault(key, g.uniform(-.05, .05))
                return (min(r, 2.42 + .2 * abs(f - .45) ** .7 + jag[key]), y)
            arc(p, block(2.29, 2.66, .15), a0, a1, 9, STONE, chip)
            continue
        arc(p, [(r, y + sink) for r, y in block(2.29, 2.66, .15)], a0, a1, 6, STONE)
        y = -.15 + sink - .004
        mid = (a0 + a1) / 2
        mat = LIVE if k in LIVES else DEAD
        rune(p, mid, 2.475, g, mat, y)
        for s in (-1, 1):   # 글자 양옆의 칸 나눔 홈과 작은 점
            cut(p, mid + s * .2, 2.475, 0, 0, .27, .018, math.pi / 2, DEAD, y)
            cut(p, mid + s * .245, 2.475, 0, g.uniform(-.08, .08), .05, .05, .78, DEAD, y)
    # 안 테: 온전하다. 바깥 테: 깨진 마디에서 끊겨 끝이 앞으로 휘었다
    arc(p, block(2.2, 2.3, .185, .025), 0, TAU * .9999, 72, RIM)
    gap = .16

    def bend(a, r, y):
        near = max(0.0, 1 - min(abs(a - hurt - gap), abs(a - hurt - TAU + gap)) / .3)
        return (r + .07 * near ** 2, y - .16 * near ** 2)
    arc(p, block(2.65, 2.76, .185, .025), hurt + gap, hurt + TAU - gap, 70, RIM, bend)
    arc(p, block(2.225, 2.265, .2, .008), 0, TAU * .9999, 72, CLASP)
    for k in range(N):   # 마디 사이를 무는 꺾쇠
        a = k * step
        u = Vector((math.cos(a), 0, math.sin(a)))
        for f in (-1, 1):
            p.box(u * 2.478 + Vector((0, f * .172, 0)), (.42, .05, .1), CLASP, (0, -a, 0), .012)
            for r in (2.34, 2.61):
                p.box(u * r + Vector((0, f * .2, 0)), (.05, .03, .05), RIM, (0, -a + .78, 0), .008)
    p.save("rt_ring_inner")


if __name__ == "__main__":
    rt_ring_inner()
