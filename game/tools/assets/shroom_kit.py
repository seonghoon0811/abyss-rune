"""버섯 숲의 버섯 모델(시안 g01) — 큰 버섯 무리 둘 + 작은 빛 버섯 무리.

12-23 성훈 님 「버섯치곤 너무 아쉬운 그래픽인걸?」. 앞 판은 매끈한 원판에 막대를 꽂은 꼴이었다.
버섯 하나 = 갓 윗면(물결치고 찢긴 가장자리) + 두께 + 주름살 난 아랫면 + 턱받이(찢긴 치마) + 굽은 대 + 부푼 밑동.
나이마다 꼴이 다르다: 종 모양 어린 것, 우산처럼 편 것, 가장자리가 뒤집힌 늙은 것.
재질 이름 셋(EnvKit.MATS): shroom_top · shroom_gill · shroom_stalk, 작은 무리는 shroom_top_s. 질감 = shroom_tex.py.
꼭짓점 색: R 가림, G 버섯마다 다른 밝기, B 빛 몫(대는 갓 가까울수록 주름 빛을 받음).

    python3 tools/assets/shroom_kit.py [미리보기 그림 폴더]      → assets/env/big_shroom_a·b.glb, glow_shrooms.glb
"""
from __future__ import annotations

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector, noise

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "env")
MATS = ["shroom_top", "shroom_gill", "shroom_stalk", "shroom_top_s"]
TOP, GILL, STALK, TOPS = range(4)

# 갓 꼴: (반지름 몫, 높이 몫) — 꼭지에서 가장자리까지
SHAPES = {
    "bell": [(0, .95), (.16, .92), (.36, .80), (.56, .60), (.74, .36), (.88, .12), (.97, -.10), (1.0, -.26)],
    "open": [(0, .50), (.10, .47), (.22, .37), (.42, .31), (.62, .24), (.80, .13), (.93, -.01), (1.0, -.13)],
    "flat": [(0, .33), (.10, .31), (.24, .23), (.44, .20), (.64, .17), (.82, .11), (.94, .03), (1.0, -.06)],
    "old": [(0, .02), (.12, .04), (.28, .11), (.46, .19), (.64, .27), (.82, .33), (.94, .33), (1.0, .27)],
}


class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.mat, self.col = [], [], [], [], []

    def grid(self, rows: list, mat: int, flip: bool) -> None:
        """rows = [[(자리, uv, 색)…]…]. 가로는 이미 한 바퀴 닫혀 있다(처음 = 끝, uv만 다름)."""
        base = len(self.v)
        n = len(rows[0])
        for row in rows:
            for p, _u, _c in row:
                self.v.append(p)
        flat = [x for row in rows for x in row]
        for j in range(len(rows) - 1):
            for i in range(n - 1):
                q = [j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i]
                if flip:
                    q.reverse()
                self.f.append([base + k for k in q])
                self.uv.append([flat[k][1] for k in q])
                self.col.append([flat[k][2] for k in q])
                self.mat.append(mat)


def shroom(m: Mesh, rng: random.Random, at, h: float, rc: float, shape: str, lean=(0.0, 0.0), tilt=(0.0, 0.0),
           thick: float = 1.0, seg: int = 56, ring: bool = True, top_mat: int = TOP, glow: float = 1.0) -> None:
    at = Vector((at[0], at[1], 0.0))
    seed = rng.uniform(0, 90)
    spin = seed * 1.7   # 무늬를 버섯마다 돌려 같은 자리에 같은 틈이 보이지 않게
    tone = rng.uniform(0.78, 1.0)
    lean = Vector((lean[0], lean[1], 0.0)) * h
    head = at + lean + Vector((0, 0, h))
    rot = Matrix.Rotation(tilt[0], 3, "X") @ Matrix.Rotation(tilt[1], 3, "Y")
    prof = SHAPES[shape]
    # 찢긴 자리: 좁고 깊은 틈 몇 개 + 벌레 먹은 얕은 자리
    cuts = [(rng.uniform(0, math.tau), rng.uniform(0.05, 0.10), rng.uniform(0.14, 0.34)) for _ in range(rng.randint(2, 4))]
    cuts += [(rng.uniform(0, math.tau), rng.uniform(0.16, 0.32), rng.uniform(0.05, 0.10)) for _ in range(3)]
    if seg < 24:
        cuts = []

    def rim(a: float) -> tuple[float, float]:
        d = Vector((math.cos(a), math.sin(a), 0))
        k = 1.0 + 0.10 * noise.noise(d * 1.1 + Vector((seed, 0, 0))) + 0.05 * noise.noise(d * 3.1 + Vector((0, seed, 0)))
        for c, w, dep in cuts:
            q = abs((a - c + math.pi) % math.tau - math.pi) / w
            k -= dep * math.exp(-q * q * 1.6)
        w = 0.13 * noise.noise(d * 1.7 + Vector((0, 0, seed))) + 0.05 * noise.noise(d * 4.3 + Vector((seed, seed, 0)))
        return k, w

    rims = [rim(math.tau * i / seg) for i in range(seg)]
    rims.append(rims[0])

    def cap_row(r: float, z: float, s: float, shade: float, lift: float = 0.0) -> list:
        row = []
        for i in range(seg + 1):
            a = math.tau * i / seg
            k, w = rims[i]
            f = r ** 2.2
            rr = r * rc * (1 + (k - 1) * f)
            bump = 0.035 * noise.noise(Vector((math.cos(a) * r * 2.6, math.sin(a) * r * 2.6, seed))) * (1 - f)
            p = Vector((math.cos(a) * rr, math.sin(a) * rr, (z + w * f + bump) * rc + lift))
            uv = (0.5 + 0.495 * s * math.cos(a + spin), 0.5 + 0.495 * s * math.sin(a + spin))
            row.append((head + rot @ p, uv, (shade, tone, glow, 1.0)))
        return row

    # 겉길이로 uv 반지름을 정한다(처진 가장자리에서 무늬가 늘어나지 않게)
    ln = [0.0]
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        ln.append(ln[-1] + math.hypot(r1 - r0, z1 - z0))
    pr = prof if seg >= 24 else [prof[k] for k in (0, 2, 4, 6, 7)]
    ls = ln if seg >= 24 else [ln[k] for k in (0, 2, 4, 6, 7)]
    top = [cap_row(max(r, 0.001), z, l / ln[-1], 1.0) for (r, z), l in zip(pr, ls)]
    m.grid(top, top_mat, True)
    # 아랫면: 가장자리에서 말려 들어가 대까지. 살 두께만큼 아래로
    rs = h * 0.052 * thick
    ts = 0.05 * rc
    under = []
    n_under = 6 if seg >= 24 else 3
    rin = rs / rc * 0.9
    for j in range(n_under + 1):
        t = j / n_under
        r = 1.0 + (rin - 1.0) * t
        z = next(z0 + (z1 - z0) * (r - r0) / (r1 - r0) for (r0, z0), (r1, z1) in zip(prof, prof[1:]) if r <= r1 + 1e-6)
        body = (0.03 + 0.17 * math.sin(min(1.0, t * 1.25) * math.pi * 0.5)) if shape != "bell" else 0.03 + 0.30 * t
        under.append(cap_row(r, z - body * min(1.0, t * 5.0), r, 0.62 + 0.38 * (1 - t), -ts * min(1.0, t * 6)))
    under[0] = [(p, uv, c) for (p, _u, _c), (_p, uv, c) in zip(top[-1], under[0])]
    m.grid(under, GILL, True)
    neck = sum((x[0] for x in under[-1][:-1]), Vector()) / seg
    # 대: 밑이 부풀고 굽는다
    sides = 14 if seg >= 24 else 6
    rows = []
    ts_ = (0, .05, .12, .24, .42, .62, .82, 1.0) if seg >= 24 else (0, .3, .7, 1.0)
    bulge = rng.uniform(1.7, 2.3) if seg >= 24 else 1.3
    lob = rng.uniform(0, 6)
    for t in ts_:
        c = at.lerp(neck, t) + Vector((lean.x, lean.y, 0)) * (t * t - t) * 0.55
        c.z = neck.z * t - (0.10 * h * 0.3 if t == 0 else 0)
        rad = rs * (1 + (bulge - 1) * math.exp(-(t / 0.13) ** 2) + 0.35 * max(0, t - 0.75) / 0.25)
        row = []
        for i in range(sides + 1):
            a = math.tau * i / sides
            g = 1 + (0.16 * math.sin(a * 3 + lob + t * 2.0) + 0.07 * math.sin(a * 5 + lob * 2)) * (1.0 if seg >= 24 else 0)
            p = c + Vector((math.cos(a) * rad * g, math.sin(a) * rad * g, 0))
            row.append((p, (i / sides, t * h / max(0.4, rs * 6.3) * 0.5 + seed), (0.55 + 0.45 * min(1, t * 5), tone, glow * max(0.0, (t - 0.25) / 0.75) ** 2, 1.0)))
        rows.append(row)
    m.grid(rows, STALK, False)
    # 턱받이: 대에 걸린 찢긴 치마
    if ring and seg >= 24:
        t0 = rng.uniform(0.70, 0.78)
        c = at.lerp(neck, t0) + Vector((lean.x, lean.y, 0)) * (t0 * t0 - t0) * 0.55
        c.z = neck.z * t0
        sg = 26
        sk = []
        tears = [rng.uniform(0.45, 1.25) for _ in range(sg)]
        tears.append(tears[0])
        for r, dz in ((0.95, 0.10), (1.7, -0.10), (2.15, -0.75)):
            row = []
            for i in range(sg + 1):
                a = math.tau * i / sg
                q = tears[i] if r > 2 else 1.0
                rr = rs * (r * (0.86 + 0.14 * q) + (0.12 * math.sin(a * 6 + lob) if r > 1 else 0))
                p = c + Vector((math.cos(a) * rr, math.sin(a) * rr, dz * rs * q * (1.5 if r > 2 else 1)))
                row.append((p, (i / sg * 2, r * 0.18), (0.8, tone, glow * 0.22, 1.0)))
            sk.append(row)
        m.grid(sk, STALK, True)
        m.grid([[(p + Vector((0, 0, -0.012)), u, c2) for p, u, c2 in row] for row in sk], STALK, False)


def build(name: str, m: Mesh):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in m.v], [], m.f)
    for nm in MATS:
        me.materials.append(bpy.data.materials.get(nm) or bpy.data.materials.new(nm))
    uv = me.uv_layers.new(name="UVMap")
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    k = 0
    for p, us, cs, mt in zip(me.polygons, m.uv, m.col, m.mat):
        p.material_index = mt
        p.use_smooth = True
        for u, c in zip(us, cs):
            uv.data[k].uv = u
            col.data[k].color = c
            k += 1
    # 한 바퀴 닫힌 자리의 꼭짓점을 합쳐 이음매에 면이 서지 않게(uv는 면마다 따로라 그대로)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0004)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=0.0002)
    bm.to_mesh(me)
    bm.free()
    me.color_attributes.active_color = me.color_attributes["Col"]
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def babies(m, rng, spots, glow=1.0) -> None:
    for x, y, h in spots:
        shroom(m, rng, (x, y), h, h * rng.uniform(0.30, 0.42), rng.choice(["bell", "bell", "open"]),
               (rng.uniform(-.25, .25), rng.uniform(-.25, .25)), (rng.uniform(-.3, .3), rng.uniform(-.3, .3)), 1.3, 18, False, TOP, glow)


def make_a():
    rng = random.Random(2109)
    m = Mesh()
    shroom(m, rng, (0, 0), 3.7, 1.75, "open", (0.05, -0.07), (0.16, 0.10), 1.35)
    shroom(m, rng, (-1.05, -1.0), 2.35, 1.0, "old", (-0.16, -0.10), (0.24, -0.26), 1.25, 48)
    shroom(m, rng, (1.15, 0.55), 2.0, 0.78, "bell", (0.13, 0.06), (-0.10, 0.22), 1.35, 40)
    shroom(m, rng, (-0.55, 1.0), 1.45, 0.62, "open", (-0.10, 0.16), (-0.34, -0.12), 1.3, 36)
    shroom(m, rng, (0.75, -1.05), 1.15, 0.40, "bell", (0.10, -0.12), (0.22, 0.12), 1.4, 28, False)
    babies(m, rng, [(0.42, -0.5, .62), (0.62, -0.32, .42), (-0.5, -0.35, .5), (-0.2, 0.55, .7), (0.1, 0.72, .38), (-1.3, -0.45, .55),
                    (1.45, 0.15, .5), (0.35, 1.05, .45)])
    return build("big_shroom_a", m)


def make_b():
    rng = random.Random(2110)
    m = Mesh()
    shroom(m, rng, (0, 0), 3.1, 1.45, "flat", (-0.10, 0.05), (-0.10, -0.24), 1.25)
    shroom(m, rng, (0.75, -0.55), 2.1, 0.72, "bell", (0.14, -0.08), (0.12, 0.20), 1.35, 40)
    shroom(m, rng, (-0.65, -0.75), 1.35, 0.66, "old", (-0.14, -0.14), (0.34, -0.18), 1.3, 36)
    babies(m, rng, [(0.35, 0.42, .6), (0.12, 0.55, .4), (-0.45, 0.2, .48), (0.25, -0.75, .55), (1.0, -0.2, .42), (-0.15, -0.5, .36)])
    return build("big_shroom_b", m)


def make_small():
    rng = random.Random(88)
    m = Mesh()
    clumps = [(0.0, 0.0, 6), (0.55, 0.35, 4), (-0.5, 0.4, 4), (-0.15, -0.6, 3)]
    for cx, cy, n in clumps:
        for k in range(n):
            a = math.tau * k / n + rng.uniform(-.4, .4)
            d = rng.uniform(0.05, 0.2)
            h = rng.uniform(0.24, 0.66) * (1.0 if k else 1.15)
            shroom(m, rng, (cx + math.cos(a) * d, cy + math.sin(a) * d), h, h * rng.uniform(0.24, 0.36),
                   rng.choice(["bell", "bell", "open", "flat"]), (math.cos(a) * rng.uniform(.1, .45), math.sin(a) * rng.uniform(.1, .45)),
                   (-math.sin(a) * rng.uniform(0, .4), math.cos(a) * rng.uniform(0, .4)), 0.95, 14, False, TOPS)
    return build("glow_shrooms", m)


def preview(objs: list, folder: str) -> None:
    os.makedirs(folder, exist_ok=True)
    tex = os.path.join(ROOT, "assets", "textures")
    for nm, t, g in (("shroom_top", "shroom_cap", 1.2), ("shroom_gill", "shroom_gill", 3.0), ("shroom_stalk", "shroom_stem", 0.5), ("shroom_top_s", "shroom_cap", 3.0)):
        mt = bpy.data.materials[nm]
        mt.use_nodes = True
        nt = mt.node_tree
        b = nt.nodes["Principled BSDF"]
        def img(kind, non):
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(os.path.join(tex, f"{t}_{kind}.jpg"))
            if non:
                n.image.colorspace_settings.name = "Non-Color"
            return n
        nt.links.new(img("diff", False).outputs[0], b.inputs["Base Color"])
        nm_ = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(img("nor", True).outputs[0], nm_.inputs["Color"])
        nt.links.new(nm_.outputs[0], b.inputs["Normal"])
        sp = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(img("arm", True).outputs[0], sp.inputs[0])
        nt.links.new(sp.outputs[1], b.inputs["Roughness"])
        mu = nt.nodes.new("ShaderNodeMath")
        mu.operation = "MULTIPLY"
        mu.inputs[1].default_value = g
        nt.links.new(sp.outputs[2], mu.inputs[0])
        b.inputs["Emission Color"].default_value = (0.1, 0.75, 0.6, 1)
        nt.links.new(mu.outputs[0], b.inputs["Emission Strength"])
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.render.resolution_x, sc.render.resolution_y = 760, 620
    sc.world = bpy.data.worlds.new("W")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.055, 0.06, 1)
    lo = bpy.data.objects.new("L", bpy.data.lights.new("L", "POINT"))
    lo.data.energy, lo.location = 1500, (-5, -6, 8)
    sc.collection.objects.link(lo)
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 50
    for o in objs:
        for q in objs:
            q.hide_render = q is not o
        z = max(v.co.z for v in o.data.vertices)
        for tag, dr in (("", Vector((-.5, -.8, .95))), ("_low", Vector((.6, -.9, .1)))):
            c = Vector((0, 0, z * .5))
            cam.location = c + dr.normalized() * z * 2.7
            cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(folder, o.name + tag + ".png")
            bpy.ops.render.render(write_still=True)


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = [make_a(), make_b(), make_small()]
    for o in objs:
        for q in objs:
            q.select_set(q is o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, o.name + ".glb"), export_format="GLB", use_selection=True,
                                  export_animations=False, export_yup=True, export_tangents=True, export_vertex_color="ACTIVE")
        print(o.name, "삼각형", sum(len(p.vertices) - 2 for p in o.data.polygons), "크기", tuple(round(v, 2) for v in o.dimensions))
    if len(sys.argv) > 1:
        preview(objs, sys.argv[1])


if __name__ == "__main__":
    main()
