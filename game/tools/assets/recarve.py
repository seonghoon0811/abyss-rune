"""선으로 그은 룬을 덩어리 새김으로 다시 파기(g1.3.676).

옛 도구(road·crypt·camp·abbey·ring_kit)는 가는 막대를 돌에 붙여 룬을 그렸다: 멀리서 막대 사람이나 십자가로 읽히고,
비석만 고치면(stele_kit) 나머지가 남는다. 다 지은 모델에서 그 막대만 떼고, 같은 자리에 stele_runes의 룬 윤곽을
거푸집처럼 눌러 판다. 붙인 막대가 없는 모델은 건너뛰므로 두 번 돌려도 괜찮다. 옛 도구로 모델을 다시 지었으면 이것도 다시 돌린다.

    python3 tools/assets/recarve.py [모델…]
"""
import math
import os
import sys

import bpy  # noqa: F401 (bmesh·mathutils보다 먼저)
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from stele_kit import soft  # noqa: E402

OUT = os.path.join(HERE, "..", "..", "assets", "env")
LINE = ("rune_glyph", "rune_faint")
FRONT, UPWARD, LEFT = ((0, -1, 0), (0, 0, 1)), ((0, 0, 1), (0, 1, 0)), ((-1, 0, 0), (0, 0, 1))
N = 72

# 모델: [(가운데, 향한 쪽, 크기 m, 룬, 삼각형, 막대를 찾는 반지름)] — 룬이 None이면 막대만 뗀다(판이 너무 작거나 나무 기둥)
PLAN = {
    "wayside_shrine": [((0, .13, .54), FRONT, .29, "lamp", 260, .4)],
    "cairn": [((.04, -.04, 1.0), FRONT, .24, "runelight", 130, .3)],
    "grave_slab": [((.03, .02, .64), FRONT, .56, "lamp", 420, .6)],
    "grave_marker": [((.02, -.09, .6), FRONT, .19, "lamp", 110, .3)],
    "ledger_stone": [((0, .12, .07), UPWARD, .66, "awaken", 420, .37), ((-.05, -.27, .07), UPWARD, .1, None, 0, .16)],
    "pilgrim_shrine": [((0, -.34, .44), FRONT, .44, "bladewind", 320, .4)],
    "ab_slab": [((-1.06, .05, 1.04), UPWARD, .68, "awaken", 320, .5), ((-.2, .05, 1.04), UPWARD, .68, "hunt", 320, .5),
                ((.65, .03, 1.04), UPWARD, .6, "riposte", 320, .4)],
    "ab_plinth_a": [((-.28, -.76, .26), FRONT, .25, "lamp", 130, .2), ((0, -.76, .26), FRONT, .25, "runelight", 130, .2), ((.28, -.76, .26), FRONT, .25, "hunt", 130, .2)],
    "ab_plinth_b": [((-.28, -.76, .26), FRONT, .25, "awaken", 130, .2), ((0, -.76, .26), FRONT, .25, "bladewind", 130, .2), ((.28, -.76, .26), FRONT, .25, "hunt", 130, .2)],
    "ab_plinth_end": [((-.28, -.76, .26), FRONT, .25, "riposte", 130, .2), ((0, -.76, .26), FRONT, .25, "lamp", 130, .2), ((.28, -.76, .26), FRONT, .25, "awaken", 130, .2)],
    "archive_hut": [((1.87, -2.81, 1.18), FRONT, .3, "lamp", 200, .24), ((2.23, -2.81, 1.18), FRONT, .3, "awaken", 200, .24),
                    ((1.9, -2.87, .58), FRONT, .3, "runelight", 200, .28), ((2.23, -2.87, .58), FRONT, .3, "riposte", 200, .28)],
    "camp_lodge": [((-3.75, -2.6, .78), FRONT, .44, "awaken", 280, .4)],
    "fort_tower": [((.03, -1.45, .53), FRONT, .5, "lamp", 320, .4), ((-1.45, 0, .53), LEFT, .5, "bladewind", 320, .4)],
    "fort_wall": [((-1.06, -.57, 1.91), FRONT, .46, "hunt", 280, .34)],
    "fort_wall_low": [((-1.12, -.55, .9), FRONT, .46, "riposte", 280, .34)],
    "rune_fountain": [((0, -.23, 1.0), FRONT, .3, "lamp", 260, .4), ((.23, 0, 1.0), ((1, 0, 0), (0, 0, 1)), .3, "awaken", 260, .4)],
    "crypt_entrance": [((0, .53, 3.0), FRONT, .5, "lamp", 320, .3)],
    "crypt_stair": [((0, 1.79, 4.22), FRONT, .36, "lamp", 260, .22)],
    "ward_post": [((-.05, -.1, 1.17), FRONT, .24, "runelight", 160, .3)],
    "camp_tent": [((0, -1.96, 1.62), FRONT, .1, None, 0, .3)],
    "rune_lamp": [((0, -.11, 1.4), FRONT, .1, None, 0, .7)],
    "rune_menhir": [((.03, -.09, .85), FRONT, .58, "riposte", 600, .6)],
    "rune_menhir_b": [((-.02, -.29, .96), FRONT, .74, "awaken", 700, .6)],
}

CUT_IN = {"rune_menhir": ("menhir_groove", "rune_groove_glow"), "rune_menhir_b": ("menhir_groove", "rune_groove_teal")}   # 붙인 것이 아니라 판 것: 그 둘레를 판판하게 깎아 낸 자리에 다시 판다


def field(rune):
    """N×N 눈금의 (안쪽인가, 깊이 0~1)."""
    img = bpy.data.images.load(os.path.join(HERE, "stele_runes", rune + ".png"))
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    q = np.zeros((N, N, 2), np.float32)
    k = max(w, h) / (N - 4)
    for j in range(N):
        for i in range(N):
            x, y = int((i + .5 - N / 2) * k + w / 2), int((j + .5 - N / 2) * k + h / 2)
            if 0 <= x < w and 0 <= y < h:
                q[j, i] = px[y, x, 0] * px[y, x, 3], px[y, x, 3]
    inside = soft(q[..., 1], 1) > .5
    rim = np.clip((.86 - soft(inside.astype(np.float32), 3)) / .14, 0, 1)
    gap = np.clip((.15 - soft(q[..., 0], 1)) / .04, 0, 1)
    fall = .6 + .4 * np.linspace(0, 1, N)[:, None]
    return inside, np.maximum(np.maximum(rim, gap) * fall, .38 * fall)


def stamp(rune, size, tris, stone, at):
    """룬 모양 거푸집: 윗면은 돌 밖으로 나와 있고 아랫면이 새김의 바닥이 된다."""
    inside, deep = field(rune)
    s, d = size / N, min(.05, size * .085)
    bm = bmesh.new()
    top, low = {}, {}

    def corner(t, i, j, z):
        if (i, j) not in t:
            t[i, j] = bm.verts.new(((i - N / 2) * s, (j - N / 2) * s, z))
        return t[i, j]

    def floor(i, j):
        near = [deep[b, a] for a in (i - 1, i) for b in (j - 1, j) if 0 <= a < N and 0 <= b < N and inside[b, a]]
        return -d * sum(near) / len(near)
    has = lambda a, b: 0 <= a < N and 0 <= b < N and inside[b, a]
    for j in range(N):
        for i in range(N):
            if not inside[j, i]:
                continue
            ring = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            bm.faces.new([corner(top, a, b, d * 1.2) for a, b in ring])
            bm.faces.new([corner(low, a, b, floor(a, b)) for a, b in ring[::-1]])
            for k, (di, dj) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
                if not has(i + di, j + dj):
                    a, b = ring[k], ring[(k + 1) % 4]
                    bm.faces.new((corner(low, *a, floor(*a)), corner(low, *b, floor(*b)), corner(top, *b, d * 1.2), corner(top, *a, d * 1.2)))
    me = bpy.data.meshes.new("stamp")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("stamp", me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = min(1, tris * 1.6 / (len(me.polygons) * 2))     # 돌 밖으로 나온 윗면은 버려진다
    m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    me.materials.append(bpy.data.materials[stone])
    me.materials.append(bpy.data.materials.get("rune_glyph") or bpy.data.materials.new("rune_glyph"))
    uv, col = me.uv_layers.new(name="UVMap"), me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    for p in me.polygons:
        z = p.center.z
        p.material_index = 1 if z < -d * .55 else 0
        for li in p.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (v.x * .6, v.y * .6)
            g = .78 if p.material_index == 0 else .55
            col.data[li].color = (g, g, g, 1)
    me.transform(at)
    return o


def panel(size, stone, at):
    """거친 선돌을 판판하게 깎아 낸 자리: 모서리가 고르지 않은 네모."""
    bm = bmesh.new()
    k, w = 36, size * .6
    rows = []
    for z in (-.05, .3):
        row = []
        for i in range(k):
            a = math.tau * i / k
            r = 1 / (abs(math.cos(a)) ** 7 + abs(math.sin(a)) ** 7) ** (1 / 7) * (1 + .035 * noise.noise(Vector((math.cos(a) * 4, math.sin(a) * 4, size))))
            r *= w * (1 if z < 0 else 1.12)
            row.append(bm.verts.new((r * math.cos(a), r * 1.08 * math.sin(a), z)))
        rows.append(row)
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[1])
    for i in range(k):
        bm.faces.new((rows[0][i], rows[0][(i + 1) % k], rows[1][(i + 1) % k], rows[1][i]))
    me = bpy.data.meshes.new("panel")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("panel", me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(bpy.data.materials[stone])
    uv, col = me.uv_layers.new(name="UVMap"), me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    for li, q in enumerate(me.loops):
        v = me.vertices[q.vertex_index].co
        uv.data[li].uv, col.data[li].color = (v.x * .6, v.y * .6), (.9, .9, .9, 1)
    me.transform(at)
    return o


def cut(o, tool):
    bpy.context.view_layer.objects.active = o
    b = o.modifiers.new("b", "BOOLEAN")
    b.operation, b.object, b.solver, b.material_mode, b.use_hole_tolerant = "DIFFERENCE", tool, "EXACT", "TRANSFER", True
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.data.objects.remove(tool)


def recarve(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.import_scene.gltf(filepath=path)
    o = next(q for q in bpy.data.objects if q.type == "MESH")
    was = len(o.data.polygons)
    bpy.context.view_layer.objects.active = o
    bm = bmesh.new()
    bm.from_mesh(o.data)
    names = [m.name for m in o.data.materials]
    lines = CUT_IN.get(name, LINE)
    ids = {i for i, m in enumerate(names) if m in lines}
    # 다 지은 모델은 면마다 꼭짓점이 갈라져 있다 → 자리로 이어 막대 하나하나를 찾는다
    key = lambda v: tuple(round(c * 5000) for c in v.co)
    at = {}
    for f in bm.faces:
        if f.material_index in ids:
            for v in f.verts:
                at.setdefault(key(v), []).append(f)
    left, gone = {f for f in bm.faces if f.material_index in ids}, []
    while left:
        todo, bar = [left.pop()], []
        while todo:
            f = todo.pop()
            bar.append(f)
            for v in f.verts:
                for g in at[key(v)]:
                    if g in left:
                        left.discard(g)
                        todo.append(g)
        ps = [v.co for f in bar for v in f.verts]
        c = Vector([(min(p[k] for p in ps) + max(p[k] for p in ps)) / 2 for k in range(3)])
        if any((c - Vector(q[0])).length < q[5] for q in PLAN[name]):
            gone += bar
    if not gone:
        print(name, "붙인 막대가 없음 — 건너뜀")
        return
    if name in CUT_IN:
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-4)
        for f in bm.faces:                                    # 깎은 자리 밖으로 비어져 나온 홈 끝
            if f.material_index in ids:
                f.material_index = 0
    else:
        bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.normal_update()
    bm.to_mesh(o.data)
    bm.free()
    for centre, (face, up), size, rune, tris, _ in PLAN[name]:
        if rune is None:
            continue
        n, c = Vector(face), Vector(centre)

        tree = BVHTree.FromPolygons([v.co for v in o.data.vertices], [p.vertices[:] for p in o.data.polygons])
        side = Vector(up).cross(n)
        hits = [tree.ray_cast(c + n * .12 + side * a * size * .3 + Vector(up) * b * size * .3, -n, .4) for a in (-1, 0, 1) for b in (-1, 0, 1)]
        hits = [h for h in hits if h[0] is not None and h[1].dot(n) > .5]
        pts = sorted(hits, key=lambda h: (h[0] - c).dot(n))
        mid = pts[len(pts) // 2]
        n = sum((h[1] for h in hits), Vector()).normalized()
        c = c + n * (mid[0] - c).dot(n)
        y = (Vector(up) - n * n.dot(Vector(up))).normalized()
        x = y.cross(n)
        frame = Matrix((x, y, n)).transposed().to_4x4()
        frame.translation = c
        stone = names[o.data.polygons[mid[2]].material_index]
        if name in CUT_IN:
            cut(o, panel(size, names[0], frame))
            frame.translation = c - n * .05
            stone = names[0]
        cut(o, stamp(rune, size, tris, stone, frame))
        names = [m.name for m in o.data.materials]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges[:])
    bm.to_mesh(o.data)
    bm.free()
    o.data.set_sharp_from_angle(angle=math.radians(35))       # 불린을 거치면 모서리가 둥글게 뭉개진다
    w = o.modifiers.new("w", "WEIGHTED_NORMAL")               # 넓은 면은 판판하게, 깎은 모서리만 둥글게
    w.weight, w.keep_sharp = 100, True
    bpy.ops.object.modifier_apply(modifier="w")
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_tangents=True, export_vertex_color="ACTIVE")
    print(name, "삼각형", was, "→", sum(len(p.vertices) - 2 for p in o.data.polygons), names)


if __name__ == "__main__":
    for k in sys.argv[1:] or PLAN:
        recarve(k)
