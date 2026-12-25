"""여섯째 징발군의 물건(12-23 성훈 님 「등불도 꺼지고 빛바랜 룬을 지니고 있는 거지 … 정말 군대 느낌으로 만들어줘」).

한 치수로 찍어 낸 물건이 줄지어 서야 군대로 읽힌다. 그래서 천막도 방패도 궤도 모양이 하나다.
고대 합금 갈비를 휘어 천을 씌운 낮은 천막(중세 막사가 아니다), 제 등은 모두 꺼졌고 불은 횃불뿐.

    python3 tools/assets/army_kit.py
"""
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ember_kit import OUT  # noqa: E402

CLOTH, HEM, INNER, RIB, IRON, WOOD, ROPE, SLAB, GLASS, STRIP = "levy_cloth", "tent_dirt", "tent_inner", "alloy_worn", "lamp_iron", "ruin_wood", "tent_rope", "levy_rune", "levy_dead_glass", "banner_cloth"


class Piece:
    def __init__(self):
        self.bm, self.mats = bmesh.new(), []

    def _m(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _take(self, geom, mat, smooth=False):
        k = self._m(mat)
        for f in {f for v in geom for f in v.link_faces}:
            f.material_index, f.smooth = k, smooth

    def box(self, at, size, mat, rot=(0, 0, 0), bevel=.02):
        g = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        m = Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Diagonal((*size, 1))
        for v in g:
            v.co = m @ v.co
        for f in {f for v in g for f in v.link_faces}:                # 모깎기는 면이 향한 쪽을 보고 깎는다. 돌린 뒤 다시 안 재면 윗면이 안으로 꺼져 돌이 접힌 종이로 보인다
            f.normal_update()
        for v in g:
            v.normal_update()
        if bevel and min(size) > bevel * 2.5:
            edges = list({e for v in g for e in v.link_edges})
            r = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
            g = list({v for f in r["faces"] for v in f.verts} | {v for v in g if v.is_valid})
        self._take(g, mat)

    def tube(self, pts, r, mat, n=7, taper=1.0):
        pts = [Vector(p) for p in pts]
        rows = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = d.cross(Vector((0, 0, 1)))
            a = a.normalized() if a.length > .05 else Vector((1, 0, 0))
            b = d.cross(a)
            q = r * (1 + (taper - 1) * i / max(1, len(pts) - 1))
            rows.append([self.bm.verts.new(p + (a * math.cos(t) + b * math.sin(t)) * q) for t in (math.tau * k / n for k in range(n))])
        k = self._m(mat)
        for i in range(len(rows) - 1):
            for j in range(n):
                f = self.bm.faces.new((rows[i][j], rows[i][(j + 1) % n], rows[i + 1][(j + 1) % n], rows[i + 1][j]))
                f.material_index, f.smooth = k, True
        for row in (rows[0][::-1], rows[-1]):
            self.bm.faces.new(row).material_index = k

    def sheet(self, fn, nu, nv, mat):
        k = self._m(mat)
        g = [[self.bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
        for i in range(nu):
            for j in range(nv):
                f = self.bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
                f.material_index, f.smooth = k, True

    def _outward(self, skip):
        """덩이마다 부피를 재어 안팎이 뒤집힌 것을 바로 돌린다(울퉁불퉁한 덩이는 recalc가 뒤집어 게임에서 속이 보였다)."""
        seen = set()
        for f0 in self.bm.faces:
            if f0 in seen or f0.material_index in skip:
                continue
            isle, stack = [], [f0]
            seen.add(f0)
            while stack:
                f = stack.pop()
                isle.append(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g not in seen:
                            seen.add(g)
                            stack.append(g)
            c = isle[0].verts[0].co
            vol = sum((f.verts[0].co - c).dot((f.verts[i].co - c).cross(f.verts[i + 1].co - c)) for f in isle for i in range(1, len(f.verts) - 1))
            if vol < 0:
                bmesh.ops.reverse_faces(self.bm, faces=isle)

    def save(self, name, both=()):
        """both = 앞뒤로 다 보여야 하는 천(뒷면을 한 겹 더 붙인다)"""
        ks = {self.mats.index(m) for m in both if m in self.mats}
        bmesh.ops.recalc_face_normals(self.bm, faces=[f for f in self.bm.faces if f.material_index not in ks])
        self._outward(ks)
        back = [f for f in self.bm.faces if f.material_index in ks]
        if back:
            d = bmesh.ops.duplicate(self.bm, geom=back)["geom"]
            faces = [f for f in d if isinstance(f, bmesh.types.BMFace)]
            bmesh.ops.reverse_faces(self.bm, faces=faces)
            self.bm.normal_update()
            for v in {v for f in faces for v in f.verts}:
                v.co += v.normal * .012
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        uv = me.uv_layers.new()
        for p in me.polygons:
            a = max(range(3), key=lambda q: abs(p.normal[q]))
            for li in p.loop_indices:
                c = me.vertices[me.loops[li].vertex_index].co
                uv.data[li].uv = (c[(a + 1) % 3] * .5, c[(a + 2) % 3] * .5)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
        print(name, "삼각형", len(me.polygons), [round(v, 2) for v in ob.dimensions])


def tent():
    """긴 축 x 5.6m, 폭 3.4m, 높이 2.3m. 합금 갈비 다섯이 천을 떠받쳐 사이가 처진다. 앞(+x) 자락 하나가 젖혀져 있다."""
    p = Piece()
    L, B, H = 2.8, 1.7, 2.25
    arch = lambda t: (B * math.cos(t) * (1 + .1 * math.sin(t)), H * math.sin(t) ** .78)

    def skin(u, v):
        x = -L + 2 * L * u
        t = math.pi * (.02 + .96 * v)
        y, z = arch(t)
        sag = abs(math.sin(u * math.pi * 4))
        k = 1 - (.13 + .05 * math.sin(v * 9 + u * 5)) * sag * math.sin(t)
        w = noise.noise(Vector((x * 1.6, v * 6, 2))) * .085
        return Vector((x, y * k + w, max(.0, z * k + w * .6)))
    p.sheet(skin, 32, 18, CLOTH)

    def hem(u, v, s):
        q = skin(u, .0 if s < 0 else 1.0)
        return Vector((q.x, q.y * (1.02 + .14 * v), .3 * (1 - v) + .015))
    for s in (-1, 1):
        p.sheet(lambda u, v, s=s: hem(u, v, s), 20, 2, HEM)
    for i in range(5):                                                # 갈비는 천 밖으로 드러나 꼭대기에서 서로 물린다
        x = -L + 2 * L * i / 4
        p.tube([(x, arch(t)[0] * 1.035, arch(t)[1] * 1.035 + .01) for t in (math.pi * (.0 + 1.0 * k / 14) for k in range(15))], .05, RIB, 6)
        p.box((x, 0, H * 1.04), (.2, .34, .12), IRON)
        for s in (-1, 1):
            p.box((x, s * (B + .1), .06), (.24, .3, .14), IRON)
    p.tube([(-L - .1, 0, H * 1.07), (L + .1, 0, H * 1.07)], .045, RIB, 6)

    def wall(x, s, lift):
        def f(u, v):
            y0 = s * B * .97 * (1 - v)
            t = math.acos(max(-1, min(1, y0 / B)))
            top = arch(t)[1] * .985
            z = top * u
            return Vector((x + (lift * (1 - v) * math.sin(u * 2.2) * .5 if lift else 0) + noise.noise(Vector((y0 * 2, z * 2, x))) * .04, y0, z))
        return f
    for s in (-1, 1):
        p.sheet(wall(-L, s, 0), 8, 6, CLOTH)

    def flap(s):                                                      # 앞자락 둘: 가운데가 세모로 벌어지고 끝을 갈비에 묶어 젖혔다
        def f(u, v):
            gap = (.95 if s > 0 else .6) * (1 - u) ** .8              # 아래로 갈수록 벌어진다
            q = wall(L, s, 0)(u, v)
            y = s * (gap + (abs(q.y) - gap) * (1 if abs(q.y) > gap else 0))
            return Vector((L + .3 * (1 - v) * (0) + .22 * v * (1 - u) * math.sin(v * 9) + (.28 * (1 - u) if abs(q.y) <= gap else 0), y, q.z))
        return f
    for s in (-1, 1):
        p.sheet(flap(s), 10, 10, CLOTH)
    p.sheet(lambda u, v: Vector((L - .55, (v * 2 - 1) * 1.5, u * 1.75 * math.sqrt(max(0, 1 - (v * 2 - 1) ** 2 * .75)))), 4, 8, INNER)   # 안의 어둠
    p.box((L - 1.0, -1.0, .14), (1.7, .6, .18), HEM)                  # 말아 둔 잠자리
    for s in (-1, 1):
        for x in (-2.1, 0, 2.1):
            p.tube([(x, s * 1.2, 1.55), (x + .15, s * 2.35, .05)], .014, ROPE, 4)
            p.box((x + .15, s * 2.35, .08), (.06, .06, .26), IRON, (s * .4, 0, 0), 0)
    p.save("lv_tent", (CLOTH, HEM, INNER))


def lamp_dead(p, c, s=1.0):
    """꺼진 등: 살 여섯 가운데 하나가 부러졌고 유리는 그을음으로 막혔다."""
    x, y, z = c
    p.tube([(x, y, z + .34 * s), (x, y, z + .42 * s)], .13 * s, IRON, 8, .5)
    p.tube([(x, y, z - .34 * s), (x, y, z - .28 * s)], .17 * s, IRON, 8)
    p.tube([(x, y, z - .28 * s), (x, y, z), (x, y, z + .32 * s)], .1 * s, GLASS, 8)
    for i in range(6):
        if i == 4:
            continue
        a = math.tau * i / 6
        p.tube([(x + math.cos(a) * r * s, y + math.sin(a) * r * s, z + h * s) for r, h in ((.16, -.3), (.2, 0), (.12, .35))], .016 * s, IRON, 4)


def standard():
    """등 단 깃대 4.4m. 가로대 한쪽에 꺼진 등, 다른 쪽에 빛바랜 룬 판. 여섯째 성채의 표시 = 가로 금 여섯."""
    p = Piece()
    p.tube([(0, 0, 0), (0, 0, 2.2), (.03, 0, 4.4)], .055, RIB, 8, .7)
    for z in (.5, 1.5, 2.6):
        p.tube([(0, 0, z), (0, 0, z + .16)], .085, IRON, 8)
    p.tube([(-.85, 0, 3.95), (0, 0, 4.12), (.85, 0, 3.95)], .04, RIB, 6)
    p.tube([(.72, 0, 3.98), (.72, 0, 3.72)], .012, IRON, 4)
    lamp_dead(p, (.72, 0, 3.32), 1.05)
    p.tube([(-.72, 0, 3.98), (-.72, 0, 3.78)], .012, IRON, 4)
    p.box((-.72, 0, 3.4), (.46, .08, .76), SLAB, (0, .06, 0), .03)
    for i in range(6):
        p.box((-.72, 0, 3.14 + i * .1), (.3, .1, .03), RIB, (0, .06, 0), 0)
    p.sheet(lambda u, v: Vector(((u - .5) * .52 + .05 * math.sin(v * 5), .05 + .09 * math.sin(v * 4 + u) * v, 3.88 - v * (1.75 + .22 * noise.noise(Vector((u * 6, 0, 3)))))), 6, 12, STRIP)
    for a in range(3):
        t = math.tau * a / 3 + .4
        p.tube([(0, 0, .75), (math.cos(t) * .6, math.sin(t) * .6, 0)], .035, IRON, 5)
    p.save("lv_standard", (STRIP,))


def shield(p, c, lean, yaw, w=.72, h=1.45):
    """고대 문짝을 자른 큰 방패: 모서리를 친 판, 가운데 세로 등뼈, 빛바랜 룬 한 칸."""
    m = Matrix.Translation(c) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(lean, 4, "X")
    k = p._m(RIB)
    pts = [(-w / 2 + .12, 0), (w / 2 - .12, 0), (w / 2, .2), (w / 2, h - .25), (w / 2 - .2, h), (-w / 2 + .2, h), (-w / 2, h - .25), (-w / 2, .2)]
    front, rear = [[p.bm.verts.new(m @ Vector((x, y + abs(x) * .22, z))) for x, z in pts] for y in (-.05, .02)]
    for f in ([front, rear[::-1]] + [[front[i], rear[i], rear[(i + 1) % 8], front[(i + 1) % 8]] for i in range(8)]):
        p.bm.faces.new(f).material_index = k
    e = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(lean, 4, "X")
    r = e.to_euler()
    p.box(m @ Vector((0, -.09, h / 2)), (.1, .08, h * .86), IRON, tuple(r), .015)
    p.box(m @ Vector((0, -.12, h * .68)), (.26, .06, .3), SLAB, tuple(r), .015)


def rack():
    p = Piece()
    for x in (-1.6, 1.6):
        p.tube([(x, .5, 0), (x, .1, 1.1)], .045, WOOD, 6), p.tube([(x, -.45, 0), (x, .12, 1.12)], .045, WOOD, 6)
    p.tube([(-1.75, .1, 1.08), (1.75, .1, 1.08)], .045, WOOD, 6)
    for i in range(4):
        shield(p, (-1.2 + i * .8, -.42, .02), -.3, .03 * ((i * 7) % 5 - 2))
    p.save("lv_shields")


def spears():
    p = Piece()
    r = random.Random(4)
    p.tube([(math.cos(t) * .3, math.sin(t) * .3, 1.12) for t in (math.tau * k / 12 for k in range(13))], .03, IRON, 5)
    for i in range(8):
        a = math.tau * i / 8 + r.uniform(-.1, .1)
        b = Vector((math.cos(a) * .62, math.sin(a) * .62, 0))
        t = Vector((-math.cos(a) * .22, -math.sin(a) * .22, 2.35 + r.uniform(-.08, .08)))
        p.tube([b, t], .022, WOOD, 5)
        d = (t - b).normalized()
        p.tube([t - d * .04, t + d * .1, t + d * .42], .05, RIB, 4, .06)
    p.save("lv_spears")


def torch():
    """횃불: 창대 셋을 묶은 받침 위의 쇠 바구니. 불은 지도의 fire 값이 붙인다(불 밑 = 1.72m)."""
    p = Piece()
    for i in range(3):
        a = math.tau * i / 3 + .3
        p.tube([(math.cos(a) * .42, math.sin(a) * .42, 0), (-math.cos(a) * .1, -math.sin(a) * .1, 1.62)], .03, WOOD, 5)
    p.tube([(0, 0, 1.12), (0, 0, 1.22)], .1, ROPE, 8)
    for i in range(8):
        a = math.tau * i / 8
        p.tube([(math.cos(a) * q, math.sin(a) * q, z) for q, z in ((.07, 1.45), (.2, 1.58), (.24, 1.86))], .014, IRON, 4)
    for z, q in ((1.6, .205), (1.8, .235)):
        p.tube([(math.cos(t) * q, math.sin(t) * q, z) for t in (math.tau * k / 12 for k in range(13))], .014, IRON, 4)
    for i in range(4):
        p.box((.05 * math.cos(i * 1.7), .05 * math.sin(i * 1.7), 1.66 + i * .03), (.3, .08, .07), "cinder", (.2, .3, i * .9), .01)
    p.save("lv_torch")


def frame():
    """룬 뽑는 틀: 사람을 비스듬히 눕혀 묶는 판, 가슴 위로 내려오는 고대 도관 팔, 뽑은 룬을 받는 단지 셋."""
    p = Piece()
    tilt = .62
    p.box((0, -.1, .82), (.86, .1, 1.95), RIB, (-tilt, 0, 0), .03)
    for s in (-1, 1):
        p.tube([(s * .5, .75, 0), (s * .5, .45, 1.65)], .05, IRON, 6), p.tube([(s * .5, -.95, 0), (s * .5, -.6, .35)], .05, IRON, 6)
        p.tube([(s * .5, -.95, .05), (s * .5, .75, .05)], .04, IRON, 6)
        for z in (.45, .95, 1.4):
            p.box((s * .34, -.1 + (z - .82) * math.tan(tilt) * .86 - .1, z), (.3, .06, .1), HEM, (-tilt, 0, 0), .01)
    p.tube([(-1.05, .9, 0), (-1.05, .9, 1.7), (-.85, .7, 2.2), (-.4, .3, 2.32), (0, .0, 2.05), (.0, -.12, 1.62)], .075, RIB, 8, .6)
    p.tube([(0, -.12, 1.62), (0, -.18, 1.36)], .035, IRON, 6, .15)
    p.box((-1.05, .9, .25), (.42, .42, .5), IRON, bevel=.04)
    for i, x in enumerate((1.0, 1.32, 1.12)):
        y = (-.3, .05, .42)[i]
        p.tube([(x, y, 0), (x, y, .1)], .16, IRON, 9), p.tube([(x, y, .1), (x, y, .4), (x, y, .52)], .13, GLASS, 9, .7), p.tube([(x, y, .52), (x, y, .62)], .08, IRON, 8)
        p.tube([(x, y, .6), (x * .6, y + .3, .95), (.5, .45, 1.2)], .02, RIB, 5)
    p.save("lv_frame")


def cases():
    """룬 상자: 한 치수로 짠 합금 궤. 여섯이 두 단으로 쌓이고 하나는 열려 비었다."""
    p = Piece()

    def case(x, y, z, yaw=0.0, lid=True):
        p.box((x, y, z + .24), (.86, .52, .44), RIB, (0, 0, yaw), .035)
        for d in (-.26, .26):
            p.box((x + math.cos(yaw) * d, y + math.sin(yaw) * d, z + .25), (.09, .56, .5), IRON, (0, 0, yaw), .015)
        if lid:
            p.box((x, y - .01, z + .49), (.3, .3, .05), SLAB, (0, 0, yaw), .01)
        else:
            p.box((x, y, z + .47), (.7, .38, .02), INNER, (0, 0, yaw), 0)
            p.box((x, y + .42, z + .42), (.86, .06, .5), RIB, (-.5, 0, yaw), .02)
    case(-.92, 0, 0, .02), case(0, .03, 0, -.03), case(.92, -.02, 0, .01), case(-.48, .02, .49, .04), case(.46, 0, .49, -.05), case(1.0, -.86, 0, .7, False)
    p.save("lv_cases")


def wheel(p, x, y, r=.52):
    p.tube([(x + math.cos(t) * r, y, r + math.sin(t) * r) for t in (math.tau * k / 18 for k in range(19))], .055, RIB, 6)
    for i in range(4):
        a = math.pi * i / 4 + .2
        p.tube([(x - math.cos(a) * r, y, r - math.sin(a) * r), (x + math.cos(a) * r, y, r + math.sin(a) * r)], .03, WOOD, 5)
    p.tube([(x, y - .12, r), (x, y + .12, r)], .1, IRON, 8)


def wagon():
    """호송 수레: 잡은 사람을 싣는 우리. 긴 축 x 4.2m(끌채까지 5.6m)."""
    p = Piece()
    p.box((0, 0, .82), (3.4, 1.5, .14), WOOD), p.box((0, 0, 2.28), (3.5, 1.6, .1), RIB)
    for x in (-1.15, 1.15):
        for y in (-.92, .92):
            wheel(p, x, y)
        p.tube([(x, -.95, .52), (x, .95, .52)], .05, IRON, 6)
    for x in (-1.65, -1.1, -.55, 0, .55, 1.1, 1.65):
        for y in (-.7, .7):
            p.tube([(x, y, .85), (x, y, 2.28)], .032 if abs(x) < 1.6 else .06, IRON, 5)
    for y in (-.35, 0, .35):
        for x in (-1.65, 1.65):
            p.tube([(x, y, .85), (x, y, 2.28)], .032, IRON, 5)
    p.tube([(1.7, -.4, .8), (3.3, -.32, .55)], .05, WOOD, 6), p.tube([(1.7, .4, .8), (3.3, .32, .55)], .05, WOOD, 6), p.tube([(3.2, -.6, .56), (3.2, .6, .56)], .04, WOOD, 6)
    p.sheet(lambda u, v: Vector((-1.7 + 1.5 * u, -.86 + 1.72 * v, 2.36 + .04 * math.sin(u * 7) - (.75 * abs(v * 2 - 1) ** 6))), 8, 12, CLOTH)
    lamp_dead(p, (1.75, -.78, 1.95), .7)
    p.save("lv_wagon", (CLOTH,))


def pale():
    """길을 막는 이동 벽: 땅에 박은 방패 넷과 밖으로 뻗은 창날. 폭 3.6m."""
    p = Piece()
    for i in range(4):
        shield(p, (-1.35 + i * .9, 0, -.02), -.12, .04 * ((i * 5) % 3 - 1), .88, 1.75)
    p.tube([(-1.9, .28, 1.0), (1.9, .28, 1.0)], .06, WOOD, 6)
    for x in (-1.5, 0, 1.5):
        p.tube([(x, .28, 1.05), (x + .1, 1.25, 0)], .05, WOOD, 6)
    for x in (-1.75, -.9, 0, .9, 1.75):
        p.tube([(x, .5, .45), (x, -1.05, 1.25)], .028, WOOD, 5), p.tube([(x, -1.02, 1.235), (x, -1.14, 1.3), (x, -1.42, 1.45)], .05, RIB, 4, .06)
    p.save("lv_pale")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for f in (tent, standard, rack, spears, torch, frame, cases, wagon, pale):
        f()


if __name__ == "__main__":
    main()
