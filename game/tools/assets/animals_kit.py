"""야영지 짐승 다시 짓기(g1.3.210, 성훈 님 12-22 16:04 「이건 뭐냐 대체;;」): 짐 나르는 노새와 까마귀.

몸·뼈대는 Mesh2Motion CC0 말·새(assets/characters/animals 원본), 그 위에 Claude가 짓는 것:
  노새 = 긴 귀·짧고 뻣뻣한 갈기·술 달린 꼬리, 결 있는 털 질감(색 + 법선), 담요·나무 길마·짐 꾸러미·뱃대끈·가슴끈·굴레,
         고삐를 맨 말뚝과 건초. 말뚝과 건초는 root 뼈에 붙어 움직이지 않고, 고삐만 머리를 따라 움직인다.
  동작 = idle(숨·귀 털기·꼬리) · eat(네 발로 선 채 고개만 숙여 건초를 먹음) · look(고개 들어 두리번). 원본 eating·sleep은 앞다리를 0.65m씩 벌리거나
         엎드려, 위에서 내려다보면 쓰러지는 짐승으로 읽혔다.
  까마귀 = 위에서 본 깃털 질감(첫째날개깃·덮깃·꽁지깃).
실행: <bpy 파이썬> tools/assets/animals_kit.py [mule] [crow]   (원본 glb는 --src 폴더, 기본 = assets/characters/animals/src)"""
from __future__ import annotations

import math
import os
import random
import sys

import bpy  # bmesh보다 먼저
import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "characters", "animals")
SRC = os.path.join(OUT, "src")
MATS = ["hide", "hair", "leather", "cloth", "wood", "straw"]
HIDE, HAIR, LEATHER, CLOTH, WOOD, STRAW = range(6)
TEX = 1024


# ------------------------------------------------------------------ 잡음·질감 굽기
_G = np.random.RandomState(7).rand(64, 64, 64).astype(np.float32)


def noise(p):
    """p(N,3) → 0~1, 주기 64칸 삼선형 값 잡음."""
    i = np.floor(p).astype(int); f = (p - i).astype(np.float32); f = f * f * (3 - 2 * f); i &= 63; j = (i + 1) & 63
    g = lambda a, b, c: _G[a, b, c]
    x0, y0, z0, x1, y1, z1 = i[:, 0], i[:, 1], i[:, 2], j[:, 0], j[:, 1], j[:, 2]
    fx, fy, fz = f.T
    a = g(x0, y0, z0) * (1 - fx) + g(x1, y0, z0) * fx; b = g(x0, y1, z0) * (1 - fx) + g(x1, y1, z0) * fx
    c = g(x0, y0, z1) * (1 - fx) + g(x1, y0, z1) * fx; d = g(x0, y1, z1) * (1 - fx) + g(x1, y1, z1) * fx
    return (a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz


def raster(me, uvname, size):
    """펼친 면마다 텍셀의 쉬는 자세 자리(x,y,z)를 채운다 → (자리 그림, 채운 칸)."""
    me.calc_loop_triangles(); uv = me.uv_layers[uvname].data
    pos = np.zeros((size, size, 3), np.float32); hit = np.zeros((size, size), bool)
    for t in me.loop_triangles:
        a, b, c = [np.array(uv[l].uv) * size for l in t.loops]; P = np.array([me.vertices[v].co for v in t.vertices], np.float32)
        x0, x1 = int(max(0, min(a[0], b[0], c[0]) - 2)), int(min(size, max(a[0], b[0], c[0]) + 3))
        y0, y1 = int(max(0, min(a[1], b[1], c[1]) - 2)), int(min(size, max(a[1], b[1], c[1]) + 3))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9 or x1 <= x0 or y1 <= y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        l0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den; l1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den; l2 = 1 - l0 - l1
        m = np.minimum(np.minimum(l0, l1), l2); inside = m >= 0
        near = (m > -0.6) & ~hit[y0:y1, x0:x1]                 # 이음매 번짐 막는 테두리
        w = inside | near
        q = l0[..., None] * P[0] + l1[..., None] * P[1] + l2[..., None] * P[2]
        pos[y0:y1, x0:x1][w] = q[w]; hit[y0:y1, x0:x1][inside] = True
    return pos, hit


def save(name, rgb):
    """rgb(H,W,3) 0~1 sRGB, 아래가 0행(UV와 같음) → PNG."""
    from PIL import Image
    Image.fromarray((np.clip(rgb[::-1], 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name))


def normal_from(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.dstack([-gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ 짓기 도구
class Build:
    """몸에 덧붙이는 물건. 정점마다 (뼈 이름 → 무게)를 함께 적는다."""

    def __init__(self, body, arm):
        self.v, self.f, self.w, self.uv, self.m = [], [], [], [], []
        me = body.data; self.names = [g.name for g in body.vertex_groups]
        self.co = np.array([v.co for v in me.vertices]); self.bw = [{self.names[g.group]: g.weight for g in v.groups} for v in me.vertices]
        self.tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [p.vertices[:] for p in me.polygons])
        self.rng = random.Random(11)

    def near(self, p): return self.bw[int(np.argmin(((self.co - np.array(p)) ** 2).sum(1)))]

    def skin(self, c, d, off=0.0):
        """c에서 d 쪽 바깥에서 안으로 쏘아 살갗을 찾는다 → (자리, 바깥 법선)."""
        d = Vector(d).normalized(); o = Vector(c) + d * 1.5
        p, n, _, _ = self.tree.ray_cast(o, -d)
        if p is None: return Vector(c) + d * 0.2, d
        if n.dot(d) < 0: n = -n
        return p + n * off, n

    def add(self, vs, fs, mat, w, uvs=None, k=2.0):
        """w = None(가까운 살갗) | 뼈 이름 | 정점별 목록. uvs 없으면 상자 펼침(k = 1m당 되풀이)."""
        b = len(self.v)
        for i, p in enumerate(vs):
            self.v.append(Vector(p)); self.w.append(self.near(p) if w is None else ({w: 1.0} if isinstance(w, str) else (w if isinstance(w, dict) else w[i])))
        for f in fs:
            self.f.append([b + i for i in f]); self.m.append(mat)
            if uvs: self.uv.append([uvs[i] for i in f]); continue
            n = (Vector(vs[f[1]]) - Vector(vs[f[0]])).cross(Vector(vs[f[2]]) - Vector(vs[f[0]])); a = max(range(3), key=lambda i: abs(n[i])); ax = [i for i in range(3) if i != a]
            self.uv.append([(vs[i][ax[0]] * k, vs[i][ax[1]] * k) for i in f])

    def tube(self, pts, r, mat, w, n=6, k=3.0, cap=True):
        """점을 잇는 관. r = 숫자 또는 점별. 길이 방향이 질감의 결."""
        pts = [Vector(p) for p in pts]; vs, uvs, fs, ws = [], [], [], []; L = 0.0; up = Vector((0.13, 0.2, 1)).normalized()
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); s = t.cross(up)
            if s.length < 0.1: s = t.cross(Vector((1, 0, 0)))
            s.normalize(); q = s.cross(t); rr = r[i] if isinstance(r, (list, tuple)) else r
            if i: L += (p - pts[i - 1]).length
            for j in range(n + 1):
                a = math.tau * j / n; vs.append(p + s * math.cos(a) * rr + q * math.sin(a) * rr); uvs.append((j / n * rr * 6.3 * k, L * k)); ws.append(w[i] if isinstance(w, list) else None)
        for i in range(len(pts) - 1):
            for j in range(n): a = i * (n + 1) + j; fs.append((a, a + 1, a + n + 2, a + n + 1))
        if cap: fs.append(tuple(range(n))[::-1]); b = (len(pts) - 1) * (n + 1); fs.append(tuple(b + j for j in range(n)))
        self.add(vs, fs, mat, ws if isinstance(w, list) else w, uvs)

    def box(self, c, s, mat, w, rot=None, bev=0.012, k=2.0):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=1, affect='EDGES')
        R = (rot or Matrix.Identity(3)); bm.verts.index_update()
        self.add([R @ v.co + Vector(c) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], mat, w, k=k); bm.free()

    def strap(self, rays, width, mat=LEATHER, off=0.012, w=None, close=False):
        """살갗 위 끈: rays = [(가운데, 방향)] 차례로 살갗을 찾아 두께 있는 띠로 잇는다."""
        P = [self.skin(c, d, off) for c, d in rays]; vs, fs, uvs, ws = [], [], [], []; L = 0.0; N = len(P)
        for i, (p, n) in enumerate(P):
            t = (P[(i + 1) % N if close else min(i + 1, N - 1)][0] - P[i - 1 if (close or i) else 0][0]).normalized(); s = n.cross(t).normalized() * width / 2
            if i: L += (p - P[i - 1][0]).length
            g = self.near(p) if w is None else {w: 1.0}
            for q, u in ((p - s - n * off * 1.6, 0), (p - s + n * 0.006, 0.05), (p + s + n * 0.006, 0.2), (p + s - n * off * 1.6, 0.25)): vs.append(q); uvs.append((u, L * 2.5)); ws.append(g)
        for i in range(N if close else N - 1):
            a, b = i * 4, ((i + 1) % N) * 4
            for j in range(3): fs.append((a + j, a + j + 1, b + j + 1, b + j))
        self.add(vs, fs, mat, ws, uvs)
        return [p for p, _ in P]

    def lock(self, p, d, ln, wd, n, w, sag=0.25):
        """털 가닥 하나: 밑이 넓고 끝이 뾰족한 두 마디 잎."""
        p, d, n = Vector(p), Vector(d).normalized(), Vector(n).normalized(); s = d.cross(n).normalized() * wd / 2; g = Vector((0, 0, -1)) * ln * sag; u = self.rng.random()
        vs = [p - s, p + s, p + d * ln * 0.55 + s * 0.8 + g * 0.3, p + d * ln * 0.55 - s * 0.8 + g * 0.3, p + d * ln + g]
        self.add(vs, [(0, 1, 2, 3), (3, 2, 4)], HAIR, w, [(u, 0), (u + 0.12, 0), (u + 0.12, 0.55), (u, 0.55), (u + 0.06, 1)])

    def attach(self, body):
        """몸 메시에 이어 붙인다."""
        me = bpy.data.meshes.new("gear"); me.from_pydata(self.v, [], self.f); ob = bpy.data.objects.new("gear", me); bpy.context.scene.collection.objects.link(ob)
        ul = me.uv_layers.new(name="UVMap")
        for p, uv, m in zip(me.polygons, self.uv, self.m):
            p.material_index = m; p.use_smooth = m in (HAIR, CLOTH, LEATHER, STRAW)
            for l, q in zip(p.loop_indices, uv): ul.data[l].uv = q
        for n in MATS: me.materials.append(bpy.data.materials[n])
        gs = {}
        for i, w in enumerate(self.w):
            for b, x in w.items():
                if b not in gs: gs[b] = ob.vertex_groups.new(name=b)
                gs[b].add([i], x, 'REPLACE')
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body; bpy.ops.object.join()


def load(name, mesh):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name + ".glb"))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); me = bpy.data.objects[mesh]
    for o in list(bpy.data.objects):
        if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
    for b in arm.pose.bones: b.custom_shape = None
    return arm, me


def unwrap(ob):
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=0.0004); bpy.ops.mesh.normals_make_consistent()
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.006); bpy.ops.object.mode_set(mode='OBJECT')
    for p in ob.data.polygons: p.use_smooth = True


# ------------------------------------------------------------------ 노새
def mule():
    arm, body = load("mule_src", "Horse")
    for v in body.data.vertices:                               # 말 → 노새: 귀를 길고 넓게, 갈기 능선과 꼬리 살을 가늘게
        x, y, z = v.co; s = 1 if x > 0 else -1
        if z > 1.885 and abs(x) > 0.035 and y < -1.12:
            b = Vector((0.075 * s, -1.19, 1.885)); d = v.co - b; v.co = b + Vector((d.x * 1.35 + 0.02 * s * max(0, d.z) * 8, d.y * 1.15, d.z * 1.75))
        if y > 0.72 and z > 1.2:
            k = min(1, (y - 0.72) / 0.2); r = 1 - 0.62 * k; v.co.x *= r; v.co.z = 1.38 + (z - 1.38) * r
    unwrap(body)
    body.data.materials.clear()
    for n in MATS: bpy.data.materials.new(n)
    body.data.materials.append(bpy.data.materials["hide"])
    pos, hit = raster(body.data, body.data.uv_layers[0].name, TEX)
    P = pos.reshape(-1, 3); x, y, z = P.T
    leg = 1 - ss(0.72, 1.0, z); head = ss(-1.0, -1.16, y)
    # 털 결: 몸통은 뒤·아래로, 다리는 아래로, 얼굴은 코에서 위로 눕는다. 결을 따라 길고 가로로 촘촘한 잡음
    f1 = noise(np.c_[x * 260, y * 34 + z * 12, z * 230 + y * 70]); f2 = noise(np.c_[x * 230, y * 230, z * 34]); f3 = noise(np.c_[x * 60 + 9, y * 9 + z * 4, z * 52 + y * 16])
    fur = f1 * (1 - leg) + f2 * leg; big = noise(np.c_[x * 5 + 3, y * 4, z * 5]) * 0.6 + noise(np.c_[x * 13, y * 11, z * 12]) * 0.4
    base = np.array([0.345, 0.275, 0.215]); dark = np.array([0.135, 0.105, 0.09]); pale = np.array([0.60, 0.53, 0.44]); hoof = np.array([0.19, 0.165, 0.145])
    C = np.tile(base, (len(P), 1)) * (0.82 + 0.34 * big)[:, None]
    mix = lambda C, c, k: C * (1 - k[:, None]) + c * k[:, None]
    belly = ss(1.02, 0.86, z) * ss(-0.75, -0.55, y) * ss(0.62, 0.42, y) * ss(0.26, 0.12, np.abs(x)); C = mix(C, pale, belly * 0.75)
    inner = ss(0.95, 0.75, z) * ss(0.13, 0.08, np.abs(x)); C = mix(C, pale, inner * 0.35)
    C = mix(C, dark, ss(0.028, 0.008, np.abs(x)) * ss(1.2, 1.3, z) * ss(-0.75, -0.6, y) * 0.8)                       # 등줄기 검은 줄
    C = mix(C, dark, ss(0.035, 0.012, np.abs(y + 0.55 - 0.05 * np.sin(z * 9))) * ss(1.05, 1.15, z) * 0.55)            # 어깨 줄
    C = mix(C, dark, leg * ss(0.75, 0.4, z) * 0.72); C = mix(C, hoof, ss(0.115, 0.1, z))
    u = (y + 1.11) * -0.77 + (z - 1.76) * -0.64                                                                       # 머리 축(정수리 0 → 코끝 약 0.45)
    muzzle = head * ss(0.22, 0.32, u); C = mix(C, pale, muzzle * 0.85); C = mix(C, dark, head * ss(0.405, 0.44, u) * 0.6)
    for s in (-1, 1):
        d = np.sqrt((y + 1.2) ** 2 + (z - 1.735) ** 2 + ((np.abs(x) - 0.105) * 0.7) ** 2 + (np.sign(x) != s) * 9); C = mix(C, pale, ss(0.075, 0.045, d) * 0.7); C = mix(C, np.array([0.03, 0.025, 0.02]), ss(0.027, 0.02, d))
    ear = ss(1.9, 1.95, z) * head; C = mix(C, dark, ear * ss(2.02, 2.16, z) * 0.9)
    C = mix(C, dark, ss(0.72, 0.8, y) * ss(1.2, 1.28, z)); mane = ss(0.03, 0.02, np.abs(x)) * ss(-0.6, -0.68, y) * (z > 1.56 + (y + 0.62) * -0.75); C = mix(C, dark, mane * 0.9)
    fk = (0.78 + 0.44 * fur + 0.16 * (f3 - 0.5)) * np.where(z < 0.1, 1.0, 1.0); C = C * fk[:, None]
    dust = ss(0.62, 0.8, noise(np.c_[x * 9, y * 7 + 5, z * 8])) * 0.18; C = mix(C, np.array([0.5, 0.46, 0.41]), dust)
    save("mule_fur.png", C.reshape(TEX, TEX, 3)); save("mule_fur_n.png", normal_from((fur * 0.75 + f3 * 0.6).reshape(TEX, TEX), 1.5))

    B = Build(body, arm); R = B.rng; T = {"spine_3": 0.5, "spine_2": 0.5}
    # 갈기(짧고 뻣뻣함)·앞머리·꼬리 술·발목 털
    # 갈기(g1.3.283): 성글게 곤두선 가닥은 위에서 보면 등에 돋은 가시로 읽혔다 → 목을 따라 빽빽하게, 양옆으로 눕혀 이어진 한 덩어리로
    for i in range(300):
        t = i / 299; y = -0.56 - 0.62 * t; s = 1 if R.random() < 0.72 else -1; p, _ = B.skin((0, y, 1.3), (0.03 * s + R.uniform(-0.05, 0.05), 0, 1), -0.006)
        B.lock(p, (0.95 * s, 0.22 + R.uniform(-0.18, 0.18), 0.34 + R.uniform(-0.1, 0.12)), R.uniform(0.11, 0.17) * (0.7 + 0.5 * math.sin(math.pi * min(1, t + 0.15))), 0.05, (0.25 * s, 0.3, 1), B.near(p), 0.75)
    for i in range(12): p, _ = B.skin((0, -1.17, 1.7), (R.uniform(-0.3, 0.3), -0.1, 1), -0.01); B.lock(p, (R.uniform(-0.4, 0.4), -0.85, 0.15), R.uniform(0.1, 0.17), 0.03, (0, 0.3, 1), "head", 0.4)
    for i in range(230):                                       # 꼬리: 뿌리부터 털이 붙고 아래로 갈수록 길고 두텁다
        k = i / 229; y = 0.80 + 0.86 * k; a = R.uniform(0, math.tau); d = Vector((math.cos(a), 0, math.sin(a)))
        B.lock(Vector((0, y, 1.385)) + d * 0.02, d * (0.08 + 0.16 * k) + Vector((0, 1, 0)), R.uniform(0.13, 0.2) + 0.2 * k, 0.045, d, B.near((0, min(y + 0.08, 1.7), 1.385)), 0.0)
    for x0, y0 in ((0.15, -0.57), (-0.15, -0.57), (0.2, 0.78), (-0.2, 0.78)):
        for i in range(12): a = math.pi * (0.1 + 0.8 * i / 11); d = Vector((math.cos(a), math.sin(a), 0)); p = Vector((x0, y0, 0.2)) + d * 0.045; B.lock(p, d * 0.35 + Vector((0, 0, -1)), 0.11, 0.03, d, None, 0)
    # 담요: 등에서 옆구리까지 살갗을 따라 덮고, 밑단은 조금 들뜬다
    ny, na = 13, 23; vs, fs, uvs = [], [], []
    for i in range(ny):
        for j in range(na):
            y = -0.42 + 0.84 * i / (ny - 1); a = math.radians(-112 + 224 * j / (na - 1)); e = abs(j / (na - 1) * 2 - 1); p, n = B.skin((0, y, 1.13), (math.sin(a), 0, math.cos(a)), 0.02 + 0.012 * math.sin(i * 1.7 + j) * e + 0.02 * max(0, e - 0.8) * 5)
            if e > 0.97: p.z += 0.02 * math.sin(i * 2.3)
            vs.append(p); uvs.append((y * 1.7, a * 0.55))
    for i in range(ny - 1):
        for j in range(na - 1): a = i * na + j; fs.append((a, a + na, a + na + 1, a + 1))
    B.add(vs, fs, CLOTH, None, uvs)
    # 나무 길마: 앞뒤 엇건 틀 둘 + 등받이 널 넷
    top = B.skin((0, 0, 1.1), (0, 0, 1))[0].z
    for y in (-0.26, 0.2):
        for s in (-1, 1): B.box((0.075 * s, y + 0.02 * s, top + 0.1), (0.05, 0.045, 0.42), WOOD, T, Matrix.Rotation(-0.62 * s, 3, 'Y'))
    for s in (-1, 1):
        for a in (22, 48): p, n = B.skin((0, 0, 1.13), (math.sin(math.radians(a)) * s, 0, math.cos(math.radians(a))), 0.045); B.box(p + Vector((0, -0.03, 0)), (0.1, 0.66, 0.028), WOOD, T, Matrix.Rotation(math.radians(a * 0.9) * s, 3, 'Y'))
    # 짐: 양옆 자루 꾸러미(밧줄 두 줄), 위에 말아 얹은 천막과 솥 대신 매단 등
    def sack(c, r, w, seed):
        rr = random.Random(seed); vs, fs, uvs = [], [], []; nr, ns = 9, 14; px = [rr.uniform(0, 6) for _ in range(4)]
        for i in range(nr):
            t = i / (nr - 1); y = -1 + 2 * t; k = (1 - abs(y) ** 3.2) ** 0.5 if 0 < i < nr - 1 else 0.12
            for j in range(ns + 1):
                a = math.tau * j / ns; b = 1 + 0.06 * math.sin(3 * a + px[0]) + 0.05 * math.sin(5 * y + px[1] + a); g = 0.86 if i in (2, 6) else 1.0
                sag = 0.12 * max(0, -math.sin(a)); vs.append(Vector(c) + Vector((math.cos(a) * r[0] * k * b * g, y * r[1], math.sin(a) * r[2] * k * b * g * (1 + sag)))); uvs.append((a * 0.32, t * r[1] * 3))
        for i in range(nr - 1):
            for j in range(ns): a = i * (ns + 1) + j; fs.append((a, a + ns + 1, a + ns + 2, a + 1))
        fs += [tuple(range(ns))[::-1], tuple((nr - 1) * (ns + 1) + j for j in range(ns))]
        B.add(vs, fs, CLOTH, w, uvs)
        for i in (2, 6): B.tube([vs[i * (ns + 1) + j] + (vs[i * (ns + 1) + j] - Vector((c[0], vs[i * (ns + 1)].y, c[2]))).normalized() * 0.006 for j in range(ns + 1)], 0.011, STRAW, w, 5, cap=False)
    for s in (-1, 1):
        sack((0.43 * s, -0.04, 1.14), (0.165, 0.39, 0.25), T, 3 + s)
        for y in (-0.26, 0.2): B.tube([(0.02 * s, y, top + 0.2), (0.2 * s, y, top + 0.1), (0.4 * s, y, 1.41), (0.6 * s, y, 1.2), (0.5 * s, y, 0.9), (0.34 * s, y, 0.92)], 0.011, STRAW, T, 5)
    sack((0.0, -0.03, top + 0.2), (0.15, 0.46, 0.125), T, 9)
    # 끈: 뱃대끈 둘, 가슴끈, 엉덩이끈, 굴레
    for y in (-0.3, 0.22): B.strap([((0, y, 1.12), (math.sin(a), 0, math.cos(a))) for a in [math.tau * i / 28 for i in range(28)]], 0.06, close=True, off=0.034)
    B.strap([((0, -0.45, 1.2), (math.sin(a), -math.cos(a), 0)) for a in [math.radians(-100 + 200 * i / 18) for i in range(19)]], 0.055)
    B.strap([((0, 0.3, 1.13), (math.sin(a), math.cos(a), 0.0)) for a in [math.radians(-100 + 200 * i / 18) for i in range(19)]], 0.05)
    h0, h1 = Vector((0, -1.15, 1.7)), Vector((0, -1.4, 1.5)); ax = (h1 - h0).normalized(); up = Vector((1, 0, 0)).cross(ax).normalized(); rings = []
    for t, wd in ((0.12, 0.028), (0.78, 0.034)):
        c = h0.lerp(h1, t); rings.append(B.strap([(c, Vector((1, 0, 0)) * math.sin(a) + up * math.cos(a)) for a in [math.tau * i / 16 for i in range(16)]], wd, w="head", off=0.008, close=True))
    for j in (4, 12): B.tube([rings[0][j], rings[0][j].lerp(rings[1][j], 0.5) + Vector((0.012 if rings[0][j].x > 0 else -0.012, 0, 0)), rings[1][j]], 0.012, LEATHER, "head", 5)
    # 말뚝(고삐 고리)·건초: 바닥에 붙어 있음
    px, py = 0.62, -1.72
    B.tube([(px, py, -0.1), (px + 0.01, py, 0.5), (px - 0.01, py + 0.01, 1.05), (px, py, 1.2)], [0.085, 0.075, 0.07, 0.05], WOOD, "root", 9, k=1.6)
    B.tube([(px + math.cos(a) * 0.09, py + math.sin(a) * 0.09, 0.92 + 0.012 * a / 3) for a in [math.tau * i / 10 for i in range(21)]], 0.014, STRAW, "root", 5)
    chin = rings[1][0] if rings[1][0].z < rings[1][8].z else rings[1][8]; a, b = chin, Vector((px - 0.08, py + 0.03, 0.93)); N = 12; pts, ws = [], []
    for i in range(N):
        t = i / (N - 1); p = a.lerp(b, t); p.z -= 0.62 * math.sin(math.pi * t) * (1 - 0.35 * t); pts.append(p); k = (1 - t) ** 1.3; ws.append({"head": k, "root": 1 - k})
    B.tube(pts, 0.013, STRAW, sum(([w] for w in ws), []), 5)
    for c, sz in (((0, -1.40, 0.42), (0.80, 0.42, 0.05)), ((0, -1.20, 0.54), (0.86, 0.04, 0.24)), ((0, -1.60, 0.54), (0.86, 0.04, 0.24)), ((0.41, -1.40, 0.54), (0.04, 0.40, 0.24)), ((-0.41, -1.40, 0.54), (0.04, 0.40, 0.24))): B.box(c, sz, WOOD, "root", bev=0.008, k=1.4)
    for sx in (-1, 1):
        for sy in (-1, 1): B.box((0.38 * sx, -1.4 + 0.19 * sy, 0.31), (0.07, 0.07, 0.66), WOOD, "root", bev=0.01, k=1.4)
    for i in range(150):                                       # 여물통에 담긴 건초
        a, r = R.uniform(0, math.tau), R.random() ** 0.5; c = Vector((math.cos(a) * r * 0.34, -1.40 + math.sin(a) * r * 0.17, 0.62 + 0.15 * (1 - r * r) + R.uniform(-0.02, 0.03))); d = Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-0.25, 0.3))).normalized() * R.uniform(0.09, 0.17)
        s = d.cross(Vector((0, 0, 1))).normalized() * 0.007; B.add([c - d - s, c - d + s, c + d + s, c + d - s], [(0, 1, 2, 3)], STRAW, "root")
    vs = [Vector((math.cos(math.tau * j / 12) * 0.35 * q, -1.40 + math.sin(math.tau * j / 12) * 0.18 * q, z)) for q, z in ((1, 0.6), (0.7, 0.71), (0.25, 0.76)) for j in range(12)]
    B.add(vs, [(i * 12 + j, i * 12 + (j + 1) % 12, i * 12 + 12 + (j + 1) % 12, i * 12 + 12 + j) for i in range(2) for j in range(12)] + [tuple(range(24, 36))], STRAW, "root")
    B.attach(body)
    clips = mule_clips(arm)
    export("mule", arm, body, clips)
    return arm, body, clips


def turn(arm, bone, axis, deg):
    """뼈를 제 머리 자리에서 뼈대 공간 축으로 돌린다(지금 자세 위에)."""
    pb = arm.pose.bones[bone]; h = pb.matrix.translation.copy(); pb.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-h) @ pb.matrix; bpy.context.view_layer.update()


def bump(t, at, w): return math.exp(-((t - at) / w) ** 2)


def mule_clips(arm):
    """원본 idle(네 발로 곧게 섬) 위에 고개·귀·꼬리·숨을 얹어 세 동작을 굽는다."""
    before = set(bpy.data.actions); bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, "anim_mule_idle_src.glb")); src = next(a for a in bpy.data.actions if a not in before)
    for o in [o for o in bpy.data.objects if o.type == 'ARMATURE' and o != arm]: bpy.data.objects.remove(o)
    sc = bpy.context.scene; fps = sc.render.fps; span = src.frame_range[1]; arm.animation_data_create(); out = {}
    def ears(t, times):
        for k, at in enumerate(times): turn(arm, "ear_1_" + ("l" if k % 2 else "r"), 'X', -34 * (bump(t, at, 0.09) - 0.6 * bump(t, at + 0.2, 0.08)))
    def tail(t, L):
        for i, b in enumerate(("tail_1", "tail_2", "tail_3", "tail_4")): turn(arm, b, 'Y' if i else 'Z', (9 + 5 * i) * math.sin(math.tau * t / L * 2 - i * 0.7) * (0.4 + 0.9 * bump(t, L * 0.6, L * 0.14)))
    def idle(t, L): turn(arm, "spine_5", 'X', 6 + 2.5 * math.sin(math.tau * t / L)); turn(arm, "head", 'X', 5 * bump(t, L * 0.45, 0.5)); ears(t, (1.1, 1.35, 4.2, 6.0)); tail(t, L)
    def eat(t, L):
        c = math.sin(math.tau * t * 14 / L); turn(arm, "spine_4", 'X', 11); turn(arm, "spine_5", 'X', 40 + math.sin(math.tau * t / L) * 2); turn(arm, "spine_6", 'X', 10); turn(arm, "head", 'X', -40 + 2.5 * c * bump(t, L * 0.5, L * 0.3)); turn(arm, "head", 'Z', 6 * math.sin(math.tau * t / L * 2)); turn(arm, "mouth", 'X', 7 * max(0, c)); ears(t, (0.9, 3.4, 3.6)); tail(t, L)
    def look(t, L): k = bump(t, L * 0.35, 0.75) - bump(t, L * 0.72, 0.6) * 0.7; turn(arm, "spine_5", 'X', -5 * abs(k)); turn(arm, "spine_5", 'Z', 14 * k); turn(arm, "spine_6", 'Z', 18 * k); turn(arm, "head", 'Z', 16 * k); ears(t, (0.6, 0.6, 3.0)); tail(t, L)
    for name, L, fn in (("idle", 8.0, idle), ("eat", 6.0, eat), ("look", 5.0, look)):
        frames = []; n = int(L * 12)
        for i in range(n + 1):
            t = L * i / n % L; arm.animation_data.action = src
            if getattr(src, "slots", None): arm.animation_data.action_slot = src.slots[0]
            f = (t / L * round(L / (span / fps) + 0.001) % 1.0) * span if L > 4 else t * fps; sc.frame_set(int(f), subframe=f % 1.0)
            keep = {b.name: b.matrix_basis.copy() for b in arm.pose.bones}; arm.animation_data.action = None
            for b in arm.pose.bones: b.matrix_basis = keep[b.name]
            bpy.context.view_layer.update(); fn(t, L); s = 1 + 0.018 * math.sin(math.tau * t / L * 3)
            fr = {b.name: b.matrix_basis.decompose() for b in arm.pose.bones}; q = fr["ribcage_middle"]; fr["ribcage_middle"] = (q[0], q[1], Vector((s, s, s))); frames.append(fr)
        act = bpy.data.actions.new(name); arm.animation_data.action = act
        last = {}
        for i, fr in enumerate(frames):
            for b in arm.pose.bones:
                l, q, s = fr[b.name]
                if b.name in last and last[b.name].dot(q) < 0: q = -q
                last[b.name] = q.copy(); b.rotation_mode = 'QUATERNION'; b.location, b.rotation_quaternion, b.scale = l, q, s
                for pth in ("location", "rotation_quaternion", "scale"): b.keyframe_insert(pth, frame=i * fps / 12)
        act.use_fake_user = True; out[name] = act
    return out


def export(name, arm, body, clips):
    arm.animation_data.action = None
    for tr in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(tr)
    for n, a in clips.items():
        tr = arm.animation_data.nla_tracks.new(); tr.name = n; st = tr.strips.new(n, 0, a)
        if getattr(a, "slots", None): st.action_slot = a.slots[0]
    for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); body.select_set(True)
    p = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=p, use_selection=True, export_animations=bool(clips), export_animation_mode='NLA_TRACKS' if clips else 'ACTIONS', export_force_sampling=False, export_yup=True, export_image_format='NONE', export_optimize_animation_size=True)
    body.data.calc_loop_triangles(); print("짐승 %s 삼각형 %d · %.2f MB" % (name, len(body.data.loop_triangles), os.path.getsize(p) / 1e6))


# ------------------------------------------------------------------ 까마귀
def crow():
    """위에서 본 그림을 그대로 입힌다(날개 편 자세 = 쉬는 자세): 첫째날개깃·둘째날개깃은 뒤로 부채처럼, 덮깃은 비늘처럼, 꽁지깃."""
    arm, body = load("crow_src", "BirdMesh"); me = body.data; me.materials.clear(); me.materials.append(bpy.data.materials.new("feather"))
    W = 3.4
    ul = me.uv_layers[0]
    for l in me.loops: c = me.vertices[l.vertex_index].co; ul.data[l.index].uv = (c.x / W + 0.5, c.y / W + 0.62)
    N = 1024; Y, X = np.mgrid[0:N, 0:N]; x = ((X + 0.5) / N - 0.5) * W; y = ((Y + 0.5) / N - 0.62) * W; ax = np.abs(x)
    h = np.zeros((N, N)); tone = np.full((N, N), 0.5); r = np.random.RandomState(3)
    # 긴 깃: 날개 앞전에서 뒤로 부채꼴. 바깥으로 갈수록 눕는다
    ang = np.clip((ax - 0.35) / 1.3, 0, 1) * 0.95; u = ax * np.cos(ang * 0.55) - (y + 0.1) * np.sin(ang * 0.8); w = 0.082; c = u / w; k = np.floor(c); f = c - k
    shaft = np.exp(-((f - 0.35) / 0.05) ** 2); edge = ss(0.80, 0.97, f); jit = r.rand(64)[k.astype(int) % 64]; barb = 0.5 + 0.5 * np.sin((y * 1.0 + np.abs(f - 0.35) * 0.09) * 260)
    h = 0.75 * (1 - np.abs(f - 0.4)) + 0.25 * shaft; tone = 0.42 + 0.22 * jit + 0.35 * shaft - 0.42 * edge + 0.07 * barb
    # 덮깃: 앞쪽은 겹친 작은 비늘
    lead = -0.28 + 0.36 * np.clip((ax - 0.55) / 1.1, 0, 1); cov = 1 - ss(0.05, 0.13, y - lead)
    def scale(sx, sy):
        row = np.floor(y / sy); cx = x / sx + 0.5 * (row % 2); fx = cx - np.floor(cx) - 0.5; fy = y / sy - row; d = np.sqrt((fx * 1.7) ** 2 + (fy * 0.95) ** 2); return np.clip(1 - d, 0, 1), r.rand(4096)[((row * 37 + np.floor(cx) * 11).astype(int)) % 4096]
    s1, j1 = scale(0.085, 0.07); h = h * (1 - cov) + s1 * cov; tone = tone * (1 - cov) + (0.28 + 0.5 * s1 + 0.16 * j1) * cov
    bodym = ss(0.24, 0.17, ax) * ss(0.5, 0.4, y); s2, j2 = scale(0.05, 0.05); h = h * (1 - bodym) + s2 * bodym; tone = tone * (1 - bodym) + (0.3 + 0.42 * s2 + 0.12 * j2) * bodym
    tl = ss(0.36, 0.44, y) * ss(0.34, 0.3, ax); g = x / (0.05 + 0.055 * np.clip(y - 0.3, 0, 1)); gf = g - np.floor(g); ts = np.exp(-((gf - 0.5) / 0.07) ** 2); h = h * (1 - tl) + (1 - np.abs(gf - 0.5)) * tl; tone = tone * (1 - tl) + (0.5 + 0.3 * ts - 0.4 * ss(0.36, 0.5, np.abs(gf - 0.5))) * tl
    tone = np.clip(tone, 0.05, 1); C = np.dstack([0.07 + 0.20 * tone, 0.072 + 0.205 * tone, 0.08 + 0.225 * tone])        # 검은 청회색, 가장자리와 깃대가 밝다
    beak = ss(-0.80, -0.86, y)[..., None]; C = C * (1 - beak) + np.array([0.17, 0.16, 0.155]) * beak
    save("crow_plume.png", C); save("crow_plume_n.png", normal_from(h, 1.8))
    for p in me.polygons: p.use_smooth = True
    arm.animation_data_create(); export("crow", arm, body, {})
    return arm, body, {}


def preview(name, arm, body, clips, path):
    from PIL import Image
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 14; sc.render.resolution_x = 620; sc.render.resolution_y = 480
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.35, .36, .4, 1)
    l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); l.data.energy = 4; l.rotation_euler = (.7, .5, 0); sc.collection.objects.link(l); bpy.ops.mesh.primitive_plane_add(size=14)
    flat = {"hair": (.03, .024, .02), "leather": (.09, .05, .03), "cloth": (.28, .22, .16), "wood": (.14, .1, .07), "straw": (.42, .33, .17)}
    for m in body.data.materials:
        m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs["Roughness"].default_value = 0.8
        tx = {"hide": "mule_fur", "feather": "crow_plume"}.get(m.name)
        if tx:
            for f, sk in ((tx + ".png", None), (tx + "_n.png", 1)):
                i = m.node_tree.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(os.path.join(OUT, f))
                if sk: i.image.colorspace_settings.name = 'Non-Color'; nm = m.node_tree.nodes.new('ShaderNodeNormalMap'); m.node_tree.links.new(i.outputs[0], nm.inputs[1]); m.node_tree.links.new(nm.outputs[0], b.inputs["Normal"])
                else: m.node_tree.links.new(i.outputs[0], b.inputs["Base Color"])
        else: b.inputs["Base Color"].default_value = (*flat[m.name], 1)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50; ims = []
    for tr in arm.animation_data.nla_tracks: tr.mute = True
    shots = [("idle", 1.1, (4.6, -2.6, 1.6)), ("eat", 2, (4.4, -2.8, 2.0)), ("look", 1.75, (-3.6, -3.4, 4.6)), ("eat", 2, (3.0, 3.2, 5.0))] if clips else [(None, 0, (0.5, -1.4, 3.6)), (None, 0, (2.6, -2.2, 1.6))]
    for i, (n, t, d) in enumerate(shots):
        if n: arm.animation_data.action = clips[n]; arm.animation_data.action_slot = clips[n].slots[0]; sc.frame_set(int(t * sc.render.fps))
        c = Vector((0, -.35, .8) if clips else (0, 0, .5)); cam.location = c + Vector(d); cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = "/tmp/_a%d.png" % i; bpy.ops.render.render(write_still=True); ims.append(Image.open("/tmp/_a%d.png" % i).convert("RGB"))
    o = Image.new("RGB", (1240, 480 * ((len(ims) + 1) // 2)))
    for i, im in enumerate(ims): o.paste(im, (i % 2 * 620, i // 2 * 480))
    o.save(path)


if __name__ == "__main__":
    args = sys.argv[1:]; pv = "--preview" in args
    for a in [a for a in args if a in ("mule", "crow")] or ["mule", "crow"]:
        r = {"mule": mule, "crow": crow}[a]()
        if pv: preview(a, *r, "/tmp/prev_%s.jpg" % a)
