"""주인공(광전사·남) 몸을 실사 원본에서(g1.3.88) — Blender(bpy)로 실행. build_assets.py build --only hero_mh 가 부른다.

  <bpy python> -I hero_mh.py --mh <MakeHuman data 폴더> --ref <ghoul_m.glb(주인공과 같은 뼈대·무게 기준)> --out <hero_mh.glb>
                             [--preview <png 폴더>]

왜: 컨셉 대조표 6줄 · 판 88. 주인공은 아직 Quaternius 마네킹(만화풍 얼굴 · 털 어깨 · 저다각 옷)이라 실사 몸으로 바꾼 야영지
사람(g1.3.87) 옆에서 장난감처럼 보였다. 기준: 시안 full_warrior_m(갈색 두건 목도리 · 누빈 잿빛 웃옷 · 가죽끈 · 팔 보호대 ·
쇠 무릎 보호대 · 끈 달린 긴 장화) · port_warrior_m(주워 입은 강철 · 어깨에서 비스듬한 끈) · 아트 규칙 3-1 광전사(넓은 역삼각형 ·
기운 망토 · 주워 입은 강철 조각 · 방랑자 차림, 옷은 흙빛·잿빛, 클래스 색 없음).

무엇을(야영지 사람 mh_human.py와 같은 방법 — 그 도구 함수를 같이 씀):
- 몸 = MakeHuman 기본 몸 + 30대 근육질 마른 남자 · 이상적 비율 · V자 몸통 · 각진 턱 · 광대(mh_base.HERO_TARGETS).
- 웃옷 = 타이츠 도우미 껍질(솜 넣은 두께) — 누빈 세로 골 질감(소매는 팔 둘레로 UV를 다시 펴서 골이 팔을 따라 섬),
  아랫자락 = 치마 도우미를 넓적다리 중간까지(앞 가운데·양옆 트임). 바지 = 같은 껍질 아래쪽(검은 천, 장화 속으로).
- 두건 목도리 = 목을 두툼하게 말아 감고(윗단을 목 쪽으로 말아 넣음) 어깨를 덮어 가슴 앞·등 뒤로 뾰족하게 늘어진 갈색 모직.
- 가죽: 오른 어깨 → 왼 허리 넓은 끈 + 반대쪽 가는 끈, 허리띠 + 비스듬한 엉덩이띠 + 주머니 둘, 아래팔 보호대(끈 두 줄),
  손가락 없는 장갑, 무릎 아래까지 오는 장화(접힌 윗단 · 끈 두 줄).
- 쇠: 무릎 덮개(둥근 판 + 말린 테) + 그 위 겹판, 허리띠·가슴끈 고리.
- 머리 = 두피 껍질 + 결(이마는 위·뒤로, 정수리는 뒤로, 옆·뒤통수는 아래로) 따라 깐 머리 뭉치 → 뒤로 쓸어 넘긴 짙은 머리.
  살갗 질감에 수염 그늘 · 눈썹, 눈알은 흰자·홍채 질감(눈 UV를 0~1로 늘임, mh_skin_tex.hero_gear·hero_eyes).
- 망토 = hero_assemble.build_cloak 그대로(망토 뼈 세 줄 → 게임 스프링 뼈 흔들림). 두건 목도리 아래에서 늘어진다.
- 뼈대 = 주인공 뼈대(ghoul_m과 이름·쉬는 자세가 같음) + 망토 뼈 → 동작은 hero_m.glb 묶음을 게임이 그대로 붙인다.
  룬 함(runebox)은 예전처럼 게임이 뼈에 단다(GEAR). 어깨 강철은 뺐다(시안: 어깨는 두건 목도리, 강철은 무릎).
재질: hero_mh_skin · hero_mh_eyes · hero_mh_hair · hero_tunic · hero_trousers · hero_leather · hero_strap · hero_cowl ·
hero_cloak · hero_iron (질감 연결은 build_assets.py HERO_MH_MATS).
"""
from __future__ import annotations

import argparse
import math
import os
import random
import sys

import bpy  # bpy를 먼저 불러와야 bmesh가 잡힌다
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_assemble as H  # noqa: E402
import mh_ghoul as MG  # noqa: E402
import mh_human as U  # noqa: E402
from mh_base import HERO_TARGETS, eye_uv, fitted_body  # noqa: E402

M = {"skin": "hero_mh_skin", "eyes": "hero_mh_eyes", "hair": "hero_mh_hair", "tunic": "hero_tunic",
     "trousers": "hero_trousers", "leather": "hero_leather", "strap": "hero_strap", "cowl": "hero_cowl", "iron": "hero_iron"}
DECIMATE_BODY = 0.5    # 주인공은 화면에 하나 — 야영지 사람(0.42)보다 촘촘하게
DECIMATE_CLOTH = 0.6


def _obj(name: str, bm, mat: str, smooth: bool = True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(H._material(mat))
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


def _box(name: str, mat: str, c: Vector, ax: Vector, ay: Vector, az: Vector, size, bevel: float = 0.004):
    """작은 상자(주머니·고리): 가운데 c, 축 ax·ay·az, 크기(m). 모서리를 둥글게 깎는다."""
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bmesh.ops.create_cube(bm, size=1.0, calc_uvs=True)
    for v in bm.verts:
        x, y, z = v.co
        v.co = c + ax * (x * size[0]) + ay * (y * size[1]) + az * (z * size[2])
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.verts[:] + bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _obj(name, bm, mat)


def _front_y(body, x: float, z: float, dx: float = 0.05, dz: float = 0.02) -> float:
    """높이 z · 좌우 x 둘레에서 몸 앞면(-Y) 끝."""
    best = 9.0
    for v in body.data.vertices:
        if abs(v.co.x - x) < dx and abs(v.co.z - z) < dz:
            best = min(best, v.co.y)
    if best > 5.0:
        raise SystemExit(f"앞면 못 찾음: {body.name} x {x:.3f} z {z:.3f}")
    return best


def _knee_cop(name: str, c: Vector, r: float, depth: float, tall: float):
    """쇠 무릎 덮개: 앞(-Y)으로 볼록한 반 타원 판 + 가운데 세로 등줄 + 바깥으로 말린 테."""
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1.0, calc_uvs=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.02], context="VERTS")
    for v in bm.verts:
        x, y, z = v.co
        y = min(y, 0.0)
        v.co = Vector((c.x + x * r, c.y + y * depth * (1.0 + 0.14 * max(0.0, 1.0 - abs(x) * 2.5)), c.z + z * tall))
    edges = [e for e in bm.edges if e.is_boundary]
    ret = bmesh.ops.extrude_edge_only(bm, edges=edges)
    for v in [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]:
        d = Vector((v.co.x - c.x, 0.0, v.co.z - c.z))
        v.co += d.normalized() * 0.009 + Vector((0, 0.004, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:   # 볼록한 바깥(-Y)을 보게
        f.normal_update()
        if f.normal.y > 0.2 and (f.calc_center_median() - c).y < -0.005:
            f.normal_flip()
    return _obj(name, bm, M["iron"])


def _arc_plate(name: str, cx: float, cy: float, z: float, rad: float, h: float, span: float = 1.25):
    """다리 앞을 감싼 굽은 쇠 겹판(무릎 덮개 위): 다리 축(cx, cy) 둘레 반지름 rad, 앞(-Y) ±span 라디안, 높이 h."""
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    n = 12
    rows = []
    for k, (dz, dr) in enumerate(((h * 0.5, 0.0), (-h * 0.5, 0.006))):
        row = []
        for i in range(n + 1):
            a = -math.pi / 2 + span * (i / n * 2 - 1)
            row.append(bm.verts.new((cx + math.cos(a) * (rad + dr), cy + math.sin(a) * (rad + dr), z + dz)))
        rows.append(row)
    for i in range(n):
        bm.faces.new((rows[0][i], rows[1][i], rows[1][i + 1], rows[0][i + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
        cen = f.calc_center_median()
        if f.normal.dot(Vector((cen.x - cx, cen.y - cy, 0.0))) < 0:
            f.normal_flip()
    o = _obj(name, bm, M["iron"])
    o.data.materials[0].use_backface_culling = False
    return o


def _limb_uv(o, joints: dict) -> None:
    """소매 UV(누빈 골이 팔을 따라 서게): 팔 위 꼭짓점은 u = 팔 둘레 각(한 바퀴 = 1/3, 골 8줄), v = 어깨에서 잰 길이 ×2.
    몸통은 rag_uv(몸 둘레 펼침) 그대로."""
    uv = o.data.uv_layers.active.data
    for poly in o.data.polygons:
        c = poly.center
        if U._on_arm(c, joints) < 0.5:
            continue
        s = "l" if c.x > 0 else "r"
        a, b, w = (joints[f"joint-{s}-{n}"] for n in ("shoulder", "elbow", "hand"))
        for li in poly.loop_indices:
            co = o.data.vertices[o.data.loops[li].vertex_index].co
            d1, t1 = U._seg(co, a, b)
            d2, t2 = U._seg(co, b, w)
            p0, p1, t, base = (a, b, t1, 0.0) if d1 < d2 else (b, w, t2, (b - a).length)
            ax = (p1 - p0).normalized()
            r = co - (p0 + (p1 - p0) * t)
            r -= ax * r.dot(ax)
            ref = Vector((0, -1, 0))
            ref = (ref - ax * ref.dot(ax)).normalized()
            ang = math.atan2(ax.cross(ref).dot(r), ref.dot(r))
            uv[li].uv = ((ang / math.tau + 0.5) / 3.0, (base + (p1 - p0).length * t) * 2.0)


def _torso_bvh(objs: list, joints: dict, z_lo: float, z_hi: float):
    """몸통 겉옷 층(팔·손·머리·다리 뺌)의 광선 판정 나무 — 끈·띠를 겉옷(웃옷·자락·먼저 감은 띠) 위에 감는다.
    몸에서 잰 띄움으로 감으면 퍼진 자락·두꺼운 웃옷이 끈을 뚫고 나왔다(첫 판 엉덩이띠·가슴끈이 찢긴 것처럼 보임)."""
    hl, hr = joints["hand_l"], joints["hand_r"]
    bm = bmesh.new()
    for o in objs:
        bm.from_mesh(o.data)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        if U._on_arm(c, joints) > 0.35 or min((c - hl).length, (c - hr).length) < 0.25 or not (z_lo < c.z < z_hi):
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def _band(name: str, mat: str, tree, kd, body, c: Vector, nrm: Vector, width: float, lift, n: int = 96):
    """몸통을 한 바퀴 감는 띠(허리띠·가슴끈): 평면(가운데 c, 법선 nrm) 안에서 바깥 → 가운데로 광선을 쏴 맞은 몸 겉면을 따라
    폭 width의 띠를 짓고 lift(각 0~1)만큼 띄운다. 몸 면을 골라 복사하던 방식(g1.3.87 끈)은 면 경계가 계단처럼 보였다."""
    nrm = nrm.normalized()
    u0 = nrm.cross(Vector((0, 1, 0)))
    if u0.length < 0.1:
        u0 = nrm.cross(Vector((1, 0, 0)))
    u0.normalize()
    v0 = nrm.cross(u0).normalized()
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rows = []
    for off in (-width * 0.5, width * 0.5):
        row = []
        for i in range(n):
            th = math.tau * i / n
            d = u0 * math.cos(th) + v0 * math.sin(th)
            hit, hn, _fi, _dist = tree.ray_cast(c + nrm * off + d * 0.8, -d, 1.0)
            if hit is None:
                row.append(None)
                continue
            _co, vi, _dd = kd.find(hit)   # 매끄러운 꼭짓점 법선(면 법선은 이웃 광선마다 달라 띠 가장자리가 톱니처럼 됨)
            hn = body.data.vertices[vi].normal.copy()
            if hn.dot(d) < 0:
                hn = -hn
            row.append(bm.verts.new(hit + hn * lift(i / n)))
        rows.append(row)
    for i in range(n):
        j = (i + 1) % n
        q = (rows[0][i], rows[0][j], rows[1][j], rows[1][i])
        if any(v is None for v in q) or max((q[k].co - q[(k + 1) % 4].co).length for k in range(4)) > max(0.06, width * 1.6):
            continue   # 팔·겨드랑이 틈으로 빠진 광선(먼 곳에 맞음) — 그 칸은 비운다
        f = bm.faces.new(q)
        for loop, (uu, vv) in zip(f.loops, ((i, 0), (i + 1, 0), (i + 1, 1), (i, 1))):
            loop[uvl].uv = (uu / n * 2.0, vv * width * 2.0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")   # 외톨이 점(망토 등 모양을 밀어냄)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
        cen = f.calc_center_median()
        if f.normal.dot(cen - c) < 0:
            f.normal_flip()
    o = _obj(name, bm, mat)
    o.data.materials[0].use_backface_culling = False
    return o


def _smooth_verts(o, pred, iters: int, factor: float = 0.5) -> None:
    """pred(자리)가 참인 꼭짓점만 이웃 평균으로 고르게(가장자리는 그대로) — 솜 넣은 웃옷이 가슴·배 근육 모양을 따라가지 않게."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    vs = [v for v in bm.verts if pred(v.co) and not v.is_boundary]
    for _ in range(iters):
        bmesh.ops.smooth_vert(bm, verts=vs, factor=factor, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(o.data)
    bm.free()


def _taubin(o, pred, iters: int, lam: float = 0.5, mu: float = -0.53) -> None:
    """부피를 지키는 고르기(번갈아 당기고 미는 Taubin) — 장화 발가락 모양을 지워 둥근 코로(발이 홀쭉해지지 않게)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    vs = [v for v in bm.verts if pred(v.co)]
    for _ in range(iters):
        bmesh.ops.smooth_vert(bm, verts=vs, factor=lam, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bmesh.ops.smooth_vert(bm, verts=vs, factor=mu, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(o.data)
    bm.free()


def _cowl(name: str, body, kd, joints: dict, cy: float, edge, lift, nt: int = 18, na: int = 72, nr: int = 5):
    """두건 목도리(시안 full_warrior_m): 목을 감싼 고리(윗단)에서 어깨·가슴·등으로 퍼지는 원뿔 격자를 몸 겉면에 붙인다
    (가장 가까운 겉면 + 띄움). 몸 면을 골라 복사하던 방식은 단이 계단·누더기처럼 뜯겨 보였다 → 격자라 단이 곧다.
    edge(각) = 아랫단 높이, lift(각, t) = 띄움(t: 윗단 0 → 아랫단 1).
    2판: 윗단이 목에서 8cm 떠 있어 얼굴 둘레에 검은 구멍(목도리 안쪽)이 보였다 → 윗단 위에 nr줄을 더 붙여 목 쪽으로
    둥글게 말아 넣는다(뒤는 접힌 두건이라 높게, 앞은 턱에 닿지 않게 낮게)."""
    neck = joints["neck"]
    nz = neck.z
    hl, hr = joints["hand_l"], joints["hand_r"]
    bm0 = bmesh.new()
    bm0.from_mesh(body.data)
    kill = []
    for f in bm0.faces:
        c = f.calc_center_median()
        ta, _d = U._limb_t(c, joints, "arm")
        if c.z > nz + 0.1 or c.z < nz - 0.55 or min((c - hl).length, (c - hr).length) < 0.25 \
                or (U._on_arm(c, joints) > 0.5 and ta > 0.7):
            kill.append(f)
    bmesh.ops.delete(bm0, geom=kill, context="FACES")
    tree = BVHTree.FromBMesh(bm0)
    bm0.free()
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    grid = []
    ts = [-(nr - k) / nr for k in range(nr)] + [k / nt for k in range(nt + 1)]   # 음수 = 말아 넣은 윗단(-1 = 목에 닿는 끝)
    for t in ts:
        row = []
        for i in range(na):
            th = math.tau * i / na
            fr = max(0.0, -math.sin(th))
            bk = max(0.0, math.sin(th))
            z_top = nz + 0.045 - 0.04 * fr
            if t >= 0:
                z = z_top + (edge(th) - z_top) * t
                r = 0.075 + (0.19 + 0.12 * abs(math.cos(th)) - 0.075) * t ** 0.6
                yc = neck.y + (cy - neck.y) * min(1.0, t * 1.5)
                lf = lift(th, t)
            else:   # 4분원 단면: 위로 h만큼 오르며 띄움이 윗단 띄움 → 1.4cm로 줄어 목에 닿는다
                a = -t * math.pi * 0.5
                h = 0.016 + 0.042 * bk ** 1.5
                z = z_top + h * math.sin(a)
                r = 0.075 - 0.012 * math.sin(a)
                yc = neck.y
                lf = 0.014 + (lift(th, 0.0) - 0.014) * math.cos(a)
            p = Vector((math.cos(th) * r, yc + math.sin(th) * r, z))
            hit, _hn, _fi, _d = tree.find_nearest(p)
            if hit is not None:
                _co, vi, _dd = kd.find(hit)
                hn = body.data.vertices[vi].normal.copy()
                p = hit + hn * lf
            row.append(bm.verts.new(p))
        grid.append(row)
    nrow = len(ts)
    for k in range(nrow - 1):
        for i in range(na):
            j = (i + 1) % na
            f = bm.faces.new((grid[k][i], grid[k][j], grid[k + 1][j], grid[k + 1][i]))
            for loop, (uu, vv) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
                loop[uvl].uv = (uu / na * 2.0, vv / (nrow - 1) * 0.9)
    inner = [v for row in grid[1:-1] for v in row]
    for _ in range(10):
        bmesh.ops.smooth_vert(bm, verts=inner, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bmesh.ops.smooth_vert(bm, verts=inner, factor=-0.53, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for k, row in enumerate(grid):   # 고른 뒤 몸 안으로 들어간 곳만 다시 밖으로
        for i, v in enumerate(row):
            hit, _hn, _fi, _d = tree.find_nearest(v.co)
            if hit is None:
                continue
            th = math.tau * i / na
            _co, vi, _dd = kd.find(hit)
            hn = body.data.vertices[vi].normal.copy()
            t = ts[k]
            need = (lift(th, t) if t >= 0 else 0.012) * 0.85
            gap = (v.co - hit).dot(hn)
            if gap < need:
                v.co += hn * (need - gap)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
        cen = f.calc_center_median()
        if f.normal.dot(Vector((cen.x, cen.y - cy, 0.0))) < 0:
            f.normal_flip()
    o = _obj(name, bm, M["cowl"])
    o.data.materials[0].use_backface_culling = False
    return o


def _hero_hair(body, joints: dict, name: str):
    """짙은 짧은 머리(시안 full_warrior_m·port_warrior_m): 옆·뒤는 짧게, 정수리는 조금 부풀고 헝클어짐, 이마 앞머리.
    가장자리는 두피에 붙게 띄움을 줄인다(첫 판: 가장자리까지 같은 두께라 바가지 머리·투구처럼 보였다). 두피는 살갗 질감이
    머리색으로 칠해져 있어(mh_skin_tex.hero_gear) 가장자리가 머리털처럼 이어진다."""
    head = joints["head"]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    keep = set()
    for f in bm.faces:
        c = f.calc_center_median()
        n = f.normal
        dz = c.z - head.z
        if dz < -0.085:
            continue
        jag = 0.004 * math.sin(c.x * 160) + 0.003 * math.sin(c.x * 97 + c.y * 50)   # 머리끝이 조금 들쭉날쭉
        top = dz > 0.06 + jag and not (n.y < -0.35 and dz < 0.095 + jag)   # 이마 선은 높게(쓸어 넘긴 머리)
        back = dz > -0.07 + jag and n.y > 0.25 and c.y > head.y - 0.02   # 턱 밑(아래·뒤를 보는 면)은 빼고 — 2판 전엔 턱에 머리 조각
        side = dz > 0.02 + jag and abs(n.x) > 0.55 and n.y > -0.3 and abs(c.x - head.x) > 0.06   # 눈·코 옆면은 빼고
        if top or back or side:
            keep.add(f)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
    bm.normal_update()
    # 가장자리에서 떨어진 거리(고리 수): 0 = 가장자리 → 띄움 작게
    ring = {v: 0 for v in bm.verts if v.is_boundary}
    front = list(ring)
    k = 0
    while front and k < 4:
        k += 1
        nxt = []
        for v in front:
            for e in v.link_edges:
                w = e.other_vert(v)
                if w not in ring:
                    ring[w] = k
                    nxt.append(w)
        front = nxt
    for v in bm.verts:
        z = v.co.z
        edge = min(1.0, 0.3 + 0.7 * ring.get(v, 4) / 4)
        crown = U._smooth(head.z + 0.05, head.z + 0.12, z) * (0.6 + 0.4 * U._smooth(head.y - 0.06, head.y + 0.02, v.co.y))
        tuft = 0.5 + 0.5 * math.sin(v.co.x * 45 + 0.5) * math.sin(v.co.y * 38 + z * 25 + 1.1)   # 3~4cm 머리 뭉치
        lift = 0.004 + 0.013 * crown + 0.009 * crown * tuft
        lift += 0.003 * math.sin(v.co.x * 95 + 1.3) * math.sin(v.co.y * 80 + z * 60) * crown
        v.co += v.normal * lift * edge
    # 머리 선: 면 경계 계단 → 경계 고리를 따라 고르게(앞뒤 이웃 평균 여러 번) 한 뒤 두피 바로 위로
    kd = U._kd(body)
    bnd = [v for v in bm.verts if v.is_boundary]
    for _ in range(6):
        new_co = {}
        for v in bnd:
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                new_co[v] = v.co * 0.4 + (nb[0].co + nb[1].co) * 0.3
        for v, co in new_co.items():
            v.co = co
    for v in bnd:
        co, i, _d = kd.find(v.co)
        v.co = co + body.data.vertices[i].normal * 0.0015
        if body.data.vertices[i].normal.y < -0.3 and abs(v.co.x - head.x) < 0.05:   # 이마로 내려온 머리 뭉치(들쭉날쭉한 앞머리) — 곧은 가로 선이 바가지 머리로 읽혔다
            drop = 0.005 * max(0.0, math.sin(v.co.x * 70 + 0.8)) ** 2 + 0.003 * max(0.0, math.sin(v.co.x * 131 + 2.0))   # 2판: 뭉치가 머리 선을 덮어 톱니는 작게
            v.co.z -= drop
            v.co.y -= 0.004 + drop * 0.25
    o = _obj(name, bm, M["hair"])
    return o


def _hair_locks(hair, body, joints: dict, eye_z: float, name: str, n_locks: int = 260, seed: int = 88):
    """머리 뭉치(2판): 짧은 껍질만으로는 매끈한 투구·바가지 머리로 읽혔다(돌려 보기 · 얼굴 캡처) → 시안 full_warrior_m처럼
    뒤로 쓸어 넘긴 헝클어진 머리. 껍질 위 씨앗에서 결 방향(정수리는 뒤로, 옆·뒤는 아래로)으로 두피를 따라 걷는 가는 뭉치
    (단면 ∧ — 가운데 등줄이 솟아 결 그늘이 진다)를 깐다. 끝은 껍질 밖으로 나가 귀 윗단·뒷목에 흘러내린다
    (얼굴·귓불·목 아래로는 안 감)."""
    head = joints["head"]
    neck = joints["neck"]
    rnd = random.Random(seed)
    bm0 = bmesh.new()
    bm0.from_mesh(body.data)
    bmesh.ops.delete(bm0, geom=[f for f in bm0.faces if f.calc_center_median().z < neck.z + 0.01], context="FACES")
    skin = BVHTree.FromBMesh(bm0)
    bm0.free()
    hb = bmesh.new()
    hb.from_mesh(hair.data)
    hb.normal_update()
    faces = [f for f in hb.faces if f.calc_area() > 0]
    areas = [f.calc_area() for f in faces]

    def flow(p: Vector, nrm: Vector) -> Vector:
        # 결: 이마 쪽은 위·뒤로 쓸어 넘기고, 정수리는 뒤로, 옆·뒤통수는 아래로(첫 시험: 이마 머리 선에서 아래로 흘러
        # 이마 위에 짧은 조각이 흩어졌다)
        top = U._smooth(head.z + 0.04, head.z + 0.11, p.z)
        front = U._smooth(head.y - 0.02, head.y - 0.07, p.y)
        down = Vector((0.0, 0.3, -1.0)).normalized()
        d = down.lerp(Vector((0.0, 1.0, -0.05)), top)
        d = d.lerp(Vector((0.0, 1.0, 0.6)).normalized(), front)
        d.x += math.copysign(0.18 * (1 - top) * (1 - front), p.x - head.x)
        d -= nrm * d.dot(nrm)
        return d.normalized() if d.length > 1e-6 else Vector((0.0, 1.0, 0.0))

    def stop(q: Vector) -> bool:
        face = q.y < head.y - 0.035 and q.z < eye_z + 0.03                       # 이마 아래(눈썹)
        ear = abs(q.x - head.x) > 0.055 and q.z < eye_z - 0.03 and q.y < head.y + 0.035   # 귀 위쪽 절반을 덮음(시안)
        return face or ear or q.z < neck.z + 0.012                               # 뒷목(두건 말린 단 위)까지

    seeds: list[tuple[Vector, Vector, float, float]] = []
    tries = 0
    while len(seeds) < n_locks and tries < n_locks * 40:
        tries += 1
        f = rnd.choices(faces, weights=areas)[0]
        vs = [v.co for v in f.verts]
        a, b = rnd.random(), rnd.random()
        if a + b > 1:
            a, b = 1 - a, 1 - b
        p = vs[0] + (vs[1] - vs[0]) * a + (vs[2] - vs[0]) * b
        if any((p - q[0]).length < 0.0095 for q in seeds):
            continue
        if p.z < eye_z + 0.005 and p.y < head.y + 0.02:   # 구레나룻 자리(뺨으로 흘러내림) 빼기
            continue
        top = U._smooth(head.z + 0.05, head.z + 0.12, p.z)
        # 2판 둘째 시험: 4.5~12cm는 짧게 깎은 머리(시안은 귀를 덮고 뒷목에 닿는 흐트러진 머리) → 6~16cm
        # 셋째 시험: 너비 0.8~1.4cm 뭉치는 끝이 바늘처럼 뾰족한 고슴도치 머리로 읽혔다 → 넓고 끝이 뭉툭하게
        seeds.append((p, f.normal.copy(), 0.06 + 0.05 * top + 0.05 * rnd.random(), 0.0065 + 0.004 * rnd.random()))
    # 이마로 흘러내린 앞머리 가닥은 따로 두지 않는다(2판 시험: 여섯 가닥은 고른 톱니, 세 가닥은 이마 위에 뜬 막대처럼 읽혔다)
    hb.free()

    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    steps = 7
    made = 0
    for p0, _n0, length, w0 in seeds:
        s0, n_s, _fi, _d = skin.find_nearest(p0)
        if s0 is None:
            continue
        base = max(0.003, (p0 - s0).length)
        d = flow(p0, n_s)
        rings = []
        p = p0.copy()
        for i in range(steps + 1):
            t = i / steps
            if i:
                p = p + d * (length / steps)
            q, nq, _fi, _d = skin.find_nearest(p)
            if q is None or (i and stop(q)):
                break
            nq = nq.normalized()
            if nq.dot(p - Vector((head.x, head.y, head.z + 0.03))) < 0:
                nq = -nq
            lift = base * (1 - 0.35 * t) + 0.002   # 끝까지 조금 떠 있어 부피가 남는다
            p = q + nq * lift
            d = d * 0.6 + flow(p, nq) * 0.4
            d += Vector((0, 0, -0.12 * t))
            d -= nq * d.dot(nq)
            d.normalize()
            side = nq.cross(d).normalized()
            w = w0 * (1 - 0.6 * t ** 1.5)
            ridge = 0.0018 * (1 - t) + 0.0006
            rings.append((p - side * w, p + nq * ridge, p + side * w))
        if len(rings) < 3:
            continue
        made += 1
        u0 = rnd.random() * 0.85
        v0 = rnd.random() * 0.6
        vr = [[bm.verts.new(c) for c in r] for r in rings]
        for i in range(len(vr) - 1):
            ta, tb = i / steps, (i + 1) / steps
            for a_, b_, ua, ub in ((0, 1, 0.0, 0.07), (1, 2, 0.07, 0.14)):
                f = bm.faces.new((vr[i][a_], vr[i + 1][a_], vr[i + 1][b_], vr[i][b_]))
                for loop, uv in zip(f.loops, ((u0 + ua, v0 + ta * 0.35), (u0 + ua, v0 + tb * 0.35),
                                              (u0 + ub, v0 + tb * 0.35), (u0 + ub, v0 + ta * 0.35))):
                    loop[uvl].uv = uv
    bm.normal_update()
    hc = Vector((head.x, head.y, head.z + 0.03))
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - hc) < 0:
            f.normal_flip()
    print(f"머리 뭉치 {made}개")
    return _obj(name, bm, M["hair"])


def _preview_close(folder: str) -> None:
    """가까운 확인 그림(쉬는 자세): 윗몸 앞·뒤·비스듬히, 다리 앞·옆. MG.preview가 재질 색·카메라를 이미 맞춰 둠."""
    sc = bpy.context.scene
    cam = sc.camera
    sc.render.resolution_x, sc.render.resolution_y = 800, 800
    for name, yaw, z, ortho in (("up_front", 0.0, 1.35, 0.9), ("up_back", 180.0, 1.35, 0.9), ("up_34", 35.0, 1.35, 0.9),
                                ("leg_front", 0.0, 0.45, 0.95), ("leg_side", 90.0, 0.45, 0.95), ("face", 15.0, 1.62, 0.36)):
        y = math.radians(yaw)
        d = Vector((math.sin(y), -math.cos(y), 0.0))
        cam.location = Vector((0, 0, z)) + d * 4.0
        cam.rotation_euler = (math.radians(90), 0, y)
        cam.data.ortho_scale = ortho
        sc.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)


def build(a) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = H._import(a.ref)
    arm = next(o for o in objs if o.type == "ARMATURE")
    arm.name = "Armature"
    ref_body = next(o for o in objs if o.type == "MESH" and o.vertex_groups)
    for o in [o for o in objs if o.type == "MESH" and o is not ref_body]:
        bpy.data.objects.remove(o)
    for m in list(bpy.data.materials):
        if m.name.startswith("ghoul_"):
            m.name = "_ref_" + m.name
    Vb, VT, faces = fitted_body(a.mh, 1.8, HERO_TARGETS)
    pel = MG.joint(Vb, faces, "joint-pelvis")
    ref_pel = arm.matrix_world @ arm.data.bones["pelvis"].head_local
    Vb[:, 1] += ref_pel.y - pel.y
    joints = {n: MG.joint(Vb, faces, n) for _, a1, b1 in MG.LIMBS for n in (a1, b1)}
    joints["neck"] = MG.joint(Vb, faces, "joint-neck")
    joints["head"] = MG.joint(Vb, faces, "joint-head")
    for s in ("l", "r"):
        joints[f"hand_{s}"] = MG.joint(Vb, faces, f"joint-{s}-hand")
    body = MG.build_mesh("Hero_Body", Vb, VT, MG.group_faces(faces, "body"), M["skin"])
    eyes = MG.build_mesh("Hero_Eyes", Vb, VT, MG.group_faces(faces, "helper-l-eye") + MG.group_faces(faces, "helper-r-eye"), M["eyes"])
    for lp in eyes.data.uv_layers.active.data:   # 눈 UV 귀퉁이 → 0~1(mh_skin_tex.hero_eyes가 같은 상자로 굽는다)
        lp.uv = eye_uv(lp.uv[0], lp.uv[1])
    suit = MG.build_mesh("Hero_Suit", Vb, VT, MG.group_faces(faces, "helper-tights"), M["tunic"])
    flap = MG.build_mesh("Hero_Skirt", Vb, VT, MG.group_faces(faces, "helper-skirt"), M["tunic"])
    kd = U._kd(body)
    body_full = body.copy()
    body_full.data = body.data.copy()
    kd_full = kd
    hl, hr = joints["hand_l"], joints["hand_r"]
    knee_z = joints["joint-l-knee"].z
    ankle_z = joints["joint-l-ankle"].z
    hip_z = joints["joint-l-upper-leg"].z
    waist_z = hip_z + 0.12
    neck = joints["neck"]
    nz = neck.z
    sh_z = joints["joint-l-shoulder"].z
    cy = ref_pel.y
    boot_z = knee_z - 0.065
    print(f"관절: 머리 {joints['head'].z:.3f} 목 {nz:.3f} 어깨 {sh_z:.3f}(x {joints['joint-l-shoulder'].x:.3f}) "
          f"엉덩이 {hip_z:.3f} 무릎 {knee_z:.3f} 발목 {ankle_z:.3f}")

    # ---- 웃옷·바지(타이츠 도우미): 솜 넣은 웃옷은 두껍게, 바지는 몸에 맞게(장화 속으로)
    def suit_gap(co) -> float:
        ta, _d = U._limb_t(co, joints, "arm")
        w_arm = U._on_arm(co, joints)
        tl, _dl = U._limb_t(co, joints, "leg")
        on_leg = U._smooth(hip_z - 0.02, hip_z - 0.12, co.z)
        torso = 0.017 * (1.0 - on_leg) * (1.0 - w_arm)
        sleeve = 0.014 + 0.007 * U._smooth(0.4, 1.3, ta)
        trouser = 0.012 + 0.008 * math.sin(math.pi * max(0.0, min(1.0, (tl - 0.2) / 1.2)))
        blouse = 0.008 * U._smooth(0.08, 0.0, abs(co.z - (waist_z + 0.05))) * (1.0 - w_arm)
        return torso + w_arm * sleeve + on_leg * trouser + blouse + 0.004
    U._float_fn(suit, body, kd, suit_gap)
    # 솜 넣은 웃옷: 가슴·배 근육 굴곡을 메우고(고르게) 다시 몸 밖으로 — 소매·바지는 그대로
    _smooth_verts(suit, lambda co: U._on_arm(co, joints) < 0.3 and hip_z - 0.02 < co.z < nz - 0.03, 12)
    U._float_fn(suit, body, kd, suit_gap)
    U._delete_faces(suit, lambda c: (c - hl).length < 0.075 or (c - hr).length < 0.075 or c.z < boot_z - 0.04
                    or (c.z > nz - 0.03 and U._on_arm(c, joints) < 0.5))   # 목둘레는 두건 목도리가 덮음
    suit.data.materials.append(H._material(M["trousers"]))
    for p in suit.data.polygons:
        if p.center.z < hip_z - 0.02 and U._on_arm(p.center, joints) < 0.5:
            p.material_index = 1

    # ---- 웃옷 아랫자락(치마 도우미): 넓적다리 중간까지, 앞 가운데·양옆 트임, 닳은 단
    U._float_radial(flap, body, kd, cy, 0.034, 0.034)
    U._subdivide(flap)
    top = max(v.co.z for v in flap.data.vertices) - 0.02
    hem = (hip_z + knee_z) * 0.5 - 0.035
    U._long_skirt(flap, top, hem, 0.0, cy, 0.08)   # 2판: 0.14는 펄럭이는 원피스처럼 읽혔다(시안: 곧게 떨어지는 자락)
    split = lambda z: 0.006 + 0.026 * U._smooth(hip_z, hem, z)   # noqa: E731
    U._delete_faces(flap, lambda c: c.y < cy - 0.02 and abs(c.x) < split(c.z) and c.z < hip_z + 0.02)
    side = lambda z: 0.01 + 0.03 * U._smooth(hip_z - 0.04, hem, z)   # noqa: E731
    U._delete_faces(flap, lambda c: abs(c.x) > 0.1 and abs(c.y - cy) < side(c.z) and c.z < hip_z - 0.04)
    U._hem(flap, hem + 0.008, 13, 0.004)
    U._snap_boundary(flap, lambda q: Vector((q.x, q.y, hem + 0.004 * math.sin(math.atan2(q.y - cy, q.x) * 5)))
                     if q.z < hem + 0.03 else (Vector((math.copysign(split(q.z), q.x), q.y, q.z))
                                               if q.y < cy - 0.02 and abs(q.x) < split(q.z) + 0.025 and q.z < hip_z + 0.02 else
                                               (Vector((q.x, cy + math.copysign(side(q.z), q.y - cy), q.z))
                                                if abs(q.x) > 0.1 and abs(q.y - cy) < side(q.z) + 0.03 and q.z < hip_z - 0.03 else None)))
    flap.data.materials[0].use_backface_culling = False
    suit.data.materials[0].use_backface_culling = False

    # ---- 장화: 무릎 아래 몸 면을 복사해 띄운 가죽(윗단은 벌어짐) + 접힌 윗단 + 끈 두 줄. 장화 속 몸은 지운다
    on_leg_f = lambda c: c.z < boot_z + 0.01 and abs(c.x) > 0.02   # noqa: E731
    boots = U._shell(body, "Hero_Boots", M["leather"], lambda c, n: on_leg_f(c),
                     lambda co: 0.019 + 0.014 * U._smooth(boot_z - 0.12, boot_z, co.z) + 0.004 * U._smooth(ankle_z + 0.04, ankle_z - 0.02, co.z))
    cuff = U._shell(body, "Hero_BootCuff", M["leather"], lambda c, n: boot_z - 0.05 < c.z < boot_z + 0.008,
                    lambda co: 0.037 + 0.004 * U._smooth(boot_z - 0.05, boot_z, co.z))
    bstrap = U._shell(body, "Hero_BootStraps", M["strap"],
                      lambda c, n: abs(c.z - (boot_z - 0.15)) < 0.012 or abs(c.z - (ankle_z + 0.09)) < 0.011,
                      lambda co: 0.026 + 0.008 * U._smooth(boot_z - 0.2, boot_z - 0.1, co.z))
    # 장화 발: 발가락 모양을 지우고(고르게) 발등을 둥글게 — 바닥은 덜 띄워 땅에 붙게
    U._float_off(boots, body_full, kd_full, 0.02)
    # 발: 몸 발(발가락 사이가 깊게 파임)을 따라 띄우면 고르게 해도 맨발 발가락이 남았다(돌려 보기 캡처) →
    # 발목 아래는 지우고, 발 꼭짓점의 볼록 껍질(발가락 골 없음)을 나눠 둥글게 한 신발 앞부분을 붙인다
    U._delete_faces(boots, lambda c: c.z < ankle_z + 0.015)
    shoes = []
    for sx in (1.0, -1.0):
        bmf = bmesh.new()
        for v in body_full.data.vertices:
            if v.co.z < ankle_z + 0.035 and v.co.x * sx > 0.0:
                bmf.verts.new(v.co + v.normal * 0.014)
        bmesh.ops.convex_hull(bmf, input=bmf.verts[:])
        bmesh.ops.delete(bmf, geom=[v for v in bmf.verts if not v.link_faces], context="VERTS")
        bmesh.ops.subdivide_edges(bmf, edges=bmf.edges[:], cuts=2, use_grid_fill=True)
        bmesh.ops.triangulate(bmf, faces=bmf.faces[:])
        for _ in range(3):
            bmesh.ops.smooth_vert(bmf, verts=[v for v in bmf.verts if v.co.z > 0.012], factor=0.5,
                                  use_axis_x=True, use_axis_y=True, use_axis_z=True)
        for v in bmf.verts:
            v.co.z = max(v.co.z, -0.004)   # 바닥은 땅에
        bmf.loops.layers.uv.new("UVMap")
        bmesh.ops.recalc_face_normals(bmf, faces=bmf.faces[:])
        shoes.append(_obj(f"Hero_Shoe_{'l' if sx > 0 else 'r'}", bmf, M["leather"]))
    bpy.data.objects.remove(body_full)
    for v in boots.data.vertices:
        if v.co.z < 0.012:
            v.co.z = max(v.co.z, -0.004)
    U._delete_faces(body, lambda c: c.z < boot_z - 0.03)
    kd = U._kd(body)

    # ---- 장갑(손가락 없는 검은 가죽): 손목 ~ 손가락 뿌리
    body.data.materials.append(H._material(M["strap"]))
    for p in body.data.polygons:
        c = p.center
        ta, d = U._limb_t(c, joints, "arm")
        if ta > 1.96 and min((c - hl).length, (c - hr).length) < 0.088:
            p.material_index = 1

    parts = [body, eyes, suit, flap, boots, cuff, bstrap] + shoes
    fixed: dict[str, dict[str, float]] = {}

    # ---- 허리띠 + 비스듬한 엉덩이띠(왼쪽이 낮음) + 가슴끈 둘 — 몸통 둘레에 광선으로 감은 띠(곧은 가장자리)
    stack = [body, suit, flap]
    tb = lambda: _torso_bvh(stack, joints, hip_z - 0.16, nz + 0.03)   # noqa: E731
    belt = _band("Hero_Belt", M["leather"], tb(), kd, body, Vector((0.0, cy, waist_z)), Vector((0, 0, 1)), 0.058, lambda t: 0.012)
    stack.append(belt)
    hip_c = Vector((0.0, cy, waist_z - 0.075))
    hip_n = Vector((0.25, 0.0, 1.0))
    hipb = _band("Hero_HipBelt", M["leather"], tb(), kd, body, hip_c, hip_n, 0.036, lambda t: 0.01)
    stack.append(hipb)
    hipc = lambda x: waist_z - 0.075 - 0.25 * x   # noqa: E731
    fy = _front_y(belt, 0.0, waist_z, 0.04, 0.04)
    parts += [belt, hipb]
    parts.append(_box("Hero_Buckle", M["iron"], Vector((0.0, fy - 0.006, waist_z)), Vector((1, 0, 0)), Vector((0, 1, 0)),
                      Vector((0, 0, 1)), (0.052, 0.012, 0.05), 0.003))
    t0, t1 = Vector((0.12, cy, nz - 0.05)), Vector((-0.13, cy, waist_z + 0.06))
    strap2 = _band("Hero_Strap2", M["strap"], tb(), kd, body, (t0 + t1) * 0.5, (t1 - t0).cross(Vector((0, 1, 0))), 0.024,
                   lambda t: 0.007)
    stack.append(strap2)
    s0, s1 = Vector((-0.125, cy, nz - 0.045)), Vector((0.17, cy, waist_z - 0.035))
    bald = _band("Hero_Baldric", M["leather"], tb(), kd, body, (s0 + s1) * 0.5, (s1 - s0).cross(Vector((0, 1, 0))), 0.046,
                 lambda t: 0.009)
    for o in (strap2, bald):   # 어깨 위 끈은 두건 목도리 속 — 말린 단 둘레로 끈 끝이 검은 네모로 비쳤다(2판) → 지움
        U._delete_faces(o, lambda c: c.z > nz - 0.075 and abs(c.x) < 0.2)
    parts += [strap2, bald]
    rp = s0 + (s1 - s0) * 0.36
    parts.append(_box("Hero_StrapRing", M["iron"], Vector((rp.x, _front_y(bald, rp.x, rp.z, 0.04, 0.05) - 0.006, rp.z)),
                      Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)), (0.04, 0.01, 0.034), 0.003))

    # ---- 주머니 둘: 왼쪽 앞 엉덩이띠 · 오른쪽 뒤 옆구리 (골반에 단단히)
    def pouch(name: str, target: Vector, size) -> None:
        co, i, _d = kd.find(target)
        nrm = body.data.vertices[i].normal.copy()
        nrm.z = 0.0
        nrm.normalize()
        az = Vector((0, 0, 1))
        ax = az.cross(nrm).normalized()
        cen = co + nrm * (0.072 + size[1] * 0.5)
        cen.z = target.z
        parts.append(_box(name, M["leather"], cen, ax, nrm, az, size, 0.008))
        parts.append(_box(name + "Flap", M["leather"], cen + nrm * (size[1] * 0.5 + 0.004) + az * (size[2] * 0.5 - 0.022),
                          ax, nrm, az, (size[0] + 0.008, 0.01, 0.05), 0.004))
        fixed[name] = {"pelvis": 1.0}
        fixed[name + "Flap"] = {"pelvis": 1.0}
    pouch("Hero_PouchA", Vector((0.15, cy - 0.3, hipc(0.15) - 0.07)), (0.085, 0.045, 0.095))
    pouch("Hero_PouchB", Vector((-0.24, cy + 0.12, hipc(-0.2) - 0.065)), (0.075, 0.042, 0.085))

    # ---- 팔 보호대(갈색 가죽, 손목 쪽이 벌어짐) + 끈 두 줄
    def on_forearm(c, lo: float, hi: float) -> bool:
        ta, _d = U._limb_t(c, joints, "arm")
        return U._on_arm(c, joints) > 0.5 and lo < ta < hi and min((c - hl).length, (c - hr).length) > 0.012
    parts.append(U._shell(body, "Hero_Bracers", M["leather"], lambda c, n: on_forearm(c, 1.32, 1.98),
                          lambda co: 0.031 + 0.008 * U._smooth(1.5, 1.98, U._limb_t(co, joints, "arm")[0])))
    parts.append(U._shell(body, "Hero_BracerStraps", M["strap"],
                          lambda c, n: on_forearm(c, 1.47, 1.53) or on_forearm(c, 1.76, 1.82),
                          lambda co: 0.039 + 0.007 * U._smooth(1.5, 1.98, U._limb_t(co, joints, "arm")[0])))

    # ---- 무릎: 쇠 덮개 + 위 겹판 + 덮개를 묶은 끈(무릎 위)
    for s in ("l", "r"):
        kn = joints[f"joint-{s}-knee"]
        yf = _front_y(body, kn.x, kn.z)
        cop = _knee_cop(f"Hero_KneeCop_{s}", Vector((kn.x, yf - 0.014, kn.z + 0.006)), 0.062, 0.05, 0.075)
        parts.append(cop)
        fixed[cop.name] = {f"thigh_{s}": 0.5, f"calf_{s}": 0.5}
        zl = kn.z + 0.098
        yf2 = _front_y(body, kn.x, zl)
        lame = _arc_plate(f"Hero_KneeLame_{s}", kn.x, kn.y, zl, kn.y - yf2 + 0.03, 0.032)
        parts.append(lame)
        fixed[lame.name] = {f"thigh_{s}": 0.85, f"calf_{s}": 0.15}
    parts.append(U._shell(body, "Hero_KneeStraps", M["strap"],
                          lambda c, n: abs(c.z - (knee_z + 0.135)) < 0.011 and U._on_arm(c, joints) < 0.3 and c.z < hip_z - 0.1,
                          lambda co: 0.029))

    # ---- 두건 목도리(갈색 모직): 목을 두툼하게 감고, 어깨를 덮고, 가슴 앞·등 뒤로 뾰족하게. 뒤엔 접힌 두건 주름
    def cowl_edge(th: float) -> float:
        fr = max(0.0, -math.sin(th)) ** 4
        bk = max(0.0, math.sin(th)) ** 4
        return nz - 0.17 - 0.12 * fr - 0.14 * bk + 0.01 * math.sin(th * 9 + 0.7)

    def cowl_lift(th: float, t: float) -> float:
        fr = max(0.0, -math.sin(th))
        bk = max(0.0, math.sin(th))
        roll = U._smooth(0.3, 0.0, t) * (1.0 - 0.55 * fr)
        hood = bk * U._smooth(0.05, 0.3, t) * U._smooth(0.85, 0.45, t)
        return 0.058 + 0.022 * roll + 0.034 * hood + 0.008 * math.sin(th * 9) * t + 0.02 * t
    parts.append(_cowl("Hero_Cowl", body, kd, joints, cy, cowl_edge, cowl_lift))
    hair = _hero_hair(body, joints, "Hero_Hair")
    eye_z = sum(v.co.z for v in eyes.data.vertices) / len(eyes.data.vertices)
    parts += [hair, _hair_locks(hair, body, joints, eye_z, "Hero_HairLocks")]

    for o in parts[2:]:
        if not o.name.startswith("Hero_HairLocks"):   # 뭉치 UV는 결 방향으로 이미 폄
            MG.rag_uv(o)
    _limb_uv(suit, joints)
    H._decimate(body, DECIMATE_BODY)
    for o in parts[2:]:
        if len(o.data.polygons) > 600 and o.name.split(".")[0] in ("Hero_Suit", "Hero_Skirt", "Hero_Boots"):
            H._decimate(o, DECIMATE_CLOTH)
    MG.pose_to_mh(arm, joints)
    pts, ws = MG.posed_reference(ref_body, arm)
    bpy.data.objects.remove(ref_body)
    for o in parts:
        base = o.name.split(".")[0]
        if base in fixed:
            w = [dict(fixed[base]) for _ in o.data.vertices]
        else:
            w = MG.transfer_weights(o, pts, ws)
            if base == "Hero_Skirt":
                w = U._smooth_weights(o, w)
            if o is eyes:
                w = [{"Head": 1.0} for _ in w]
        MG.unpose(o, arm, w)
        H._skin(o, arm, w)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    # 망토(쉬는 자세에서): 두건 목도리·머리는 빼고 몸·옷 등 모양을 따라 늘어뜨린다 → 목도리가 망토 윗단을 덮는다
    back_pts = H._points([o for o in parts if o.name.split(".")[0] not in ("Hero_Cowl", "Hero_Hair", "Hero_HairLocks", "Hero_Eyes")])
    H.build_cloak(back_pts, arm)
    for m in list(bpy.data.materials):
        if m.name.startswith("_ref_"):
            bpy.data.materials.remove(m)
    H._join_skinned(arm, 1.0)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"주인공(실사 원본 · 방랑자 차림) 조립: 삼각형 약 {tris}")
    if a.preview:
        MG.preview(a.preview, arm)
        _preview_close(a.preview)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_animations=False, export_skins=True,
                              export_morph=False, export_yup=True, export_image_format="NONE",
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("씀", a.out)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mh", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    build(ap.parse_args(sys.argv[1:]))


if __name__ == "__main__":
    main()
