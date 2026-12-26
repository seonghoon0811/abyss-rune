"""잿불 삼킨 균열의 골목 집 여덟(12-25): 재가 저녁 거리를 본떠 굳은 앞면. 뒤는 납작하다.

앞 판의 집은 네모 판에 창을 붙인 두 가지(em_house·em_nodoor)뿐이라 골목으로 늘어놓으면 같은 집이 되풀이됐다.
이것은 한 장의 재다: 곧은 벽이 한쪽으로 쏠렸고, 윗선은 덩이째 떨어져 나가 각이 졌고, 밑은 흘러내려 땅에 퍼졌다. 둥글게 부풀리면 동화 속 집으로 읽힌다(12-25 첫 판).
  er_round 둥근 문 집 · er_shop 넓은 창 가게 · er_tall 좁고 높은 집 · er_arch 두 집 사이 문 · er_melt 반이 녹은 집 · er_low 처마 낮은 집
  er_lit_a · er_lit_b 불이 켜진 집(그 앞이 안전한 빛 자리)
앞은 -Y. 놓는 곳 = tools/maps/grow.py _streets.

    python3 tools/assets/ember_row.py [이름…]"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from last_kit import ASHY, GONE, LAMP, Piece, Vector  # noqa: E402
from field_kit import noise  # noqa: E402
import bmesh  # noqa: E402

DARK, WARM = "den_dark", "gl_window"
CELL = .2


def cast(p, w, h, roof, holes, seed, melt=0.0, deep=.34):
    """재 한 장. roof = 가로 자리(-1~1) → 윗선을 깎는 몫(0~1), holes = [(x, z, 너비, 높이, 재질, 둥근 머리)], melt = 한쪽이 녹아내린 몫."""
    off = Vector((seed * 5.3, seed * 2.1, 0))
    n = lambda x, z, f, k=0.0: noise.noise(Vector((x * f, z * f, k)) + off)
    nu, nv = round((w + .8) / CELL), round((h + .4) / CELL)

    chunk = lambda x, z: math.floor(4 * n(math.floor(x / .55) * 1.7, math.floor(z / .6) * 1.7, 1.0, 31)) / 2     # 덩이째 떨어진 턱
    lean = random.Random(seed).uniform(-.05, .05)

    def edge(z, side):
        return side * (w / 2 + .05 * n(side * 3, z, 1.1) + .07 * chunk(side * 7, z) - .5 * max(0, melt * side) * (z / h) ** 2)

    def top(x):
        u = x / (w / 2)
        worn = max(0, abs(u) - .72) / .28                                        # 양 끝 귀퉁이는 먼저 부스러졌다
        return h * (1 - roof(max(-1, min(1, u)))) - .06 * abs(n(x, 0, 2.6, 5)) - .3 * abs(chunk(x, 0)) - melt * h * .55 * max(0, u + .1) ** 1.5 - (.75 + .5 * n(u * 2, 0, 2, 6)) * worn ** 1.6

    def hole(x, z):
        for hx, hz, hw, hh, mat, dome in holes:
            a, b = (x - hx) / (hw / 2), (z - hz) / (hh / 2)
            if abs(a) < 1 and abs(b) < 1 and (not dome or b < 0 or a * a + b * b < 1):
                return mat
        return None

    grid = {}
    for j in range(nv + 1):
        z = min(h, h * j / nv)
        a, b = edge(z, -1), edge(z, 1)
        for i in range(nu + 1):
            x = a + (b - a) * i / nu
            t = top(x)
            zz = min(z, t)
            under = t - zz                                                       # 처마 아래로 얼마나 내려왔나
            drip = .34 + .3 * max(0, n(x, 0, 2.2, 9)) + .16 * max(0, n(x, 0, 6.0, 3))    # 처마에서 흘러내린 혀
            y = deep + .05 * n(x, zz, .7, 2) + .045 * n(x, zz, 2.8, 4)
            y += .13 if under < drip else 0                                      # 까맣게 탄 윗단이 한 겹 두껍다
            y += .75 * math.exp(-zz / .3) * (.7 + .6 * n(x, 0, 1.4, 7))          # 밑으로 흘러 땅에 퍼진 재
            if hole(x, zz):
                y = -.1
            grid[i, j] = p.bm.verts.new((x + lean * zz, -y, zz))
    k_wall, k_dark = p._m(ASHY), p._m(GONE)
    for j in range(nv):
        for i in range(nu):
            q = grid[i, j], grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]
            c = sum((v.co for v in q), Vector()) / 4
            if max(v.co.z for v in q) - min(v.co.z for v in q) < .012:      # 윗선 위
                continue
            f = p.bm.faces.new(q)
            f.material_index = k_dark if top(c.x) - c.z < .3 + .25 * n(c.x, c.z, 1.6, 9) else k_wall
            f.smooth = True
    for v in [v for v in grid.values() if not v.link_faces]:
        p.bm.verts.remove(v)
    rim = [e for e in p.bm.edges if len(e.link_faces) == 1 and e.link_faces[0].verts[0] in set(grid.values())]
    out = bmesh.ops.extrude_edge_only(p.bm, edges=rim)["geom"]                   # 벽의 두께: 위에서 내려다보면 윗면이 보인다
    for v in [v for v in out if isinstance(v, bmesh.types.BMVert)]:
        v.co.y = .32 + .1 * n(v.co.x, v.co.z, 1.8, 21)
    back = [e for e in p.bm.edges if len(e.link_faces) == 1 and all(v.co.y > .15 for v in e.verts)]
    bmesh.ops.holes_fill(p.bm, edges=back, sides=0)                              # 뒤를 막아 덩어리로(겉과 속이 뒤집히지 않는다)
    for f in p.bm.faces:
        if any(v in out for v in f.verts) and f.material_index not in (k_wall, k_dark):
            f.material_index = k_dark
    g = random.Random(seed)
    for hx, hz, hw, hh, mat, dome in holes:                                      # 틀: 재가 엉겨 비뚤어진 띠
        s = g.uniform(-.05, .05)
        hx += lean * hz
        line = [(hx - hw / 2, hz - hh / 2), (hx + hw / 2, hz - hh / 2)] + ([(hx + math.cos(t) * hw / 2, hz + math.sin(t) * hh / 2) for t in (math.pi * q / 8 for q in range(9))] if dome else [(hx + hw / 2, hz + hh / 2), (hx - hw / 2, hz + hh / 2)])
        for y in (-.2, .1):                                                      # 구멍 속: 불빛이나 어둠 한 판(앞뒤를 막아 안팎이 뒤집히지 않는다)
            face = p.bm.faces.new([p.bm.verts.new((x, y, z)) for x, z in line])
            face.material_index = p._m(mat)
            if y < 0:
                front = face
            else:
                a, b = list(front.verts), list(face.verts)
                for q in range(len(a)):
                    p.bm.faces.new((a[q], a[q - 1], b[q - 1], b[q])).material_index = p._m(mat)
        for side in (-1, 1):
            p.box((hx + side * (hw / 2 + .04), -.36, hz - (hh * .12 if dome else 0)), (.17, .3, hh * (.8 if dome else 1.06)), GONE, (0, s, 0), .04)
        if dome:
            p.tube([(hx + math.cos(t) * (hw / 2 + .04), -.38, hz + hh * .22 + math.sin(t) * hh * .32) for t in (math.pi * q / 8 for q in range(9))], .13, GONE, n=6)
        else:
            p.box((hx, -.38, hz + hh / 2 + .06), (hw + .4, .34, .17), GONE, (0, s * 1.5, 0), .04)
        if hz - hh / 2 > .6:                                                     # 창턱과 살
            p.box((hx, -.42, hz - hh / 2 - .05), (hw + .36, .4, .13), GONE, (0, -s, 0), .03)
            p.box((hx + g.uniform(-.06, .06), -.2, hz), (.07, .1, hh), GONE, (0, g.uniform(-.08, .08), 0), 0)


def lamp(p, x, z):
    """문간에 걸린 등: 이 거리에서 하나뿐인 진짜 불."""
    p.tube([(x, -.3, z + .5), (x, -.75, z + .62), (x, -.95, z + .46)], .035, GONE, n=5)
    p.box((x, -.95, z + .4), (.3, .3, .06), GONE, (0, 0, 0), .01), p.tube([(x, -.95, z), (x, -.95, z + .36)], .12, LAMP, n=8), p.box((x, -.95, z - .04), (.32, .32, .06), GONE, (0, 0, 0), .01)


gable = lambda u: .3 * max(0, abs(u) - .1)
flat = lambda u: .02 + .03 * u
hump = lambda u: .0 if u < -.3 else .16 if u < .45 else .3
step = lambda u: .0 if u < .1 else .2


def er_round():
    p = Piece(); cast(p, 4.6, 6.4, hump, [(-.5, 1.1, 1.3, 2.4, DARK, True), (1.35, 1.7, .8, .9, DARK, True), (-1.3, 3.6, .8, 1.3, DARK, False), (.7, 3.6, .8, 1.3, DARK, False)], 11); p.save("er_round")


def er_shop():
    p = Piece(); cast(p, 5.4, 4.6, flat, [(-.7, 1.65, 2.6, 1.3, DARK, False), (1.75, 1.05, 1.0, 2.1, DARK, False)], 12)
    p.box((-.75, -.95, 2.66), (3.0, 1.3, .1), GONE, (.36, .05, 0), .03)      # 굳어 버린 차양 판
    for x in (-2.1, .7): p.tube([(x, -1.4, 0), (x + .06, -1.4, 1.2), (x, -1.38, 2.2)], .055, GONE, n=5)
    p.save("er_shop")


def er_tall():
    p = Piece(); cast(p, 3.6, 7.8, gable, [(0, 1.05, 1.0, 2.1, DARK, False), (-.6, 3.2, .7, 1.0, DARK, False), (.7, 3.2, .7, 1.0, DARK, False), (0, 5.3, .8, 1.3, DARK, False)], 13); p.save("er_tall")


def er_arch():
    p = Piece(); cast(p, 5.0, 6.2, step, [(-1.6, 3.2, .8, .9, DARK, False), (1.5, 2.8, .8, .8, DARK, False), (0, 1.35, 1.9, 2.9, DARK, True)], 14)
    for k in range(1, 3): p.tube([(math.cos(t) * (.95 - .1 * k), .25 + k * .55, .2 + math.sin(t) * (2.5 - .25 * k)) for t in (math.pi * q / 8 for q in range(9))], .12, GONE, n=5)
    p.save("er_arch")


def er_melt():
    p = Piece(); cast(p, 5.2, 6.4, flat, [(-1.3, 1.1, 1.1, 2.2, DARK, False), (-1.6, 3.6, .8, 1.0, DARK, False), (.4, 2.4, .8, .9, DARK, False)], 15, melt=.8)
    p.sheet(lambda u, v: Vector(((.9 + 1.7 * u) + .3 * math.sin(v * 5), -.2 - 1.3 * v + .3 * math.sin(u * 6) * v, .75 * (1 - v) ** 1.6 * (1 - .5 * u) + .02)), 8, 6, ASHY)
    p.save("er_melt", both=())


def er_low():
    p = Piece(); cast(p, 5.0, 4.0, flat, [(.9, .95, 1.0, 1.9, DARK, False), (-1.1, 1.45, 1.4, .8, DARK, False)], 16, deep=.5); p.save("er_low")


def er_lit_a():
    p = Piece(); cast(p, 4.6, 6.6, gable, [(-.3, 1.1, 1.2, 2.2, WARM, True), (1.4, 1.7, .8, .9, WARM, False), (-1.0, 3.6, .8, 1.0, DARK, False), (.8, 3.6, .8, 1.0, WARM, False)], 17); lamp(p, -1.35, 2.1); p.save("er_lit_a")


def er_lit_b():
    p = Piece(); cast(p, 5.0, 5.4, step, [(1.3, 1.05, 1.1, 2.1, WARM, False), (-1.0, 1.7, 1.7, 1.1, WARM, False), (-1.2, 3.7, .8, 1.2, DARK, False)], 18); lamp(p, .35, 2.2); p.save("er_lit_b")


ALL = [er_round, er_shop, er_tall, er_arch, er_melt, er_low, er_lit_a, er_lit_b]

if __name__ == "__main__":
    for f in ALL:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
