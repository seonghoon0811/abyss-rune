"""큰길·숲길 길가 이야기 소품 — ruins_kit.py가 불러 같은 방식(Blender, 재질 이름만)으로 짓는다(g1.3.6).

세계관(바이블 1-6·3-2): 태양 없는 세계, 지상 사람들은 룬을 찾아 지하로 내려간다. 야영지에서 묘소 입구까지 큰길은
먼저 간 이들이 남긴 흔적의 길 — 멈춘 수레, 길을 표시한 돌탑, 촛불을 켜 둔 길가 사당, 옛 왕국의 찢긴 깃발,
돌아오지 못한 순례자의 짐. 피·시체는 그리지 않는다(성훈 님: 디아블로2처럼 고어하지 않게).
- cart_wreck: 부서진 수레(3 × 1.5m) — 한쪽 바퀴가 빠져 짐칸이 기울고, 빠진 바퀴는 땅에 누움, 덮개 테 반쯤 부러짐, 짐이 쏟아짐
- cairn: 길표 돌탑(높이 약 1.3m) — 쌓은 깨진 돌 + 꼭대기 새긴 룬 돌 + 옆에 꽂은 말뚝과 헝겊
- wayside_shrine: 길가 사당(높이 약 1.5m) — 돌판 셋과 지붕돌로 짠 감실, 안에 작은 룬 돌(희미한 빛), 앞에 촛불·그릇
- banner_pole: 찢긴 깃발(높이 3.3m) — 기운 장대 + 가로대 + 밑이 너덜너덜한 깃발(옛 왕국 룬 문장) + 밑동 돌
- traveler_pack: 순례자의 짐 — 땅에 펼쳐진 망토 + 기대 놓은 등짐 + 말아 묶은 깔개 + 쓰러진 지팡이·꺼진 등
- rune_fountain: 마른 룬 샘(지름 약 4.6m, g1.3.11) — 팔각 돌 둘레(한 칸 빠져 밖으로 쓰러짐) + 마른 바닥 + 가운데 룬 기둥
  (윗부분이 부러져 샘 안에 누움, 앞면 룬이 희미하게 남음) + 둘레 윗면 룬 물길 홈. 성문 앞 마당 한가운데 볼거리
- ward_post: 룬 말뚝(높이 약 1.8m, g1.3.20) — 야영지 담 밖 경계. 깎은 말뚝 + 묶은 새긴 돌판(희미한 룬 빛) + 헝겊 + 뼈
- grave_marker: 무덤 말뚝(약 1m, g1.3.20) — 담 밖 무덤 터. 같은 짜임을 낮게, 룬은 꺼진 새긴 홈만
재질: ruins_kit.MATS 이름. 앞 = -y, 바닥 가운데 = 원점.
"""
from __future__ import annotations

import math
import random

import bmesh  # noqa: E402  (ruins_kit가 bpy를 먼저 불러 둔다)
from mathutils import Matrix, Vector, noise  # noqa: E402

R = None   # ruins_kit 모듈
C = None   # camp_kit 모듈
I = Matrix.Identity(4)


def _add(bm, mat4: Matrix, fn) -> None:
    """fn()이 bm에 더한 꼭짓점만 mat4로 옮긴다(도구 함수는 원점 기준으로 짓기 때문)."""
    before = set(bm.verts)
    fn()
    new = [v for v in bm.verts if v not in before]
    bmesh.ops.transform(bm, matrix=mat4, verts=new)


def _mat_new(bm, before: set, mat: int) -> None:
    for f in bm.faces:
        if f not in before:
            f.material_index = mat


def _rock(bm, rng, at, size, mat: int, yaw: float = 0.0) -> None:
    before = set(bm.faces)
    R._rock(bm, rng, Vector(at), Vector(size), Matrix.Rotation(yaw, 4, "Z"))
    _mat_new(bm, before, mat)


def _cloth_sheet(bm, rows: list, out: Vector, mat: int) -> None:
    """점 격자(rows[i][k])로 열린 천 한 장. 앞뒤 두 겹(뒷면이 안 보이게 비치지 않도록)."""
    vs = [[bm.verts.new(p) for p in row] for row in rows]
    vb = [[bm.verts.new(p - out.normalized() * 0.006) for p in row] for row in rows]
    for i in range(len(rows) - 1):
        for k in range(len(rows[i]) - 1):
            R._face_out(bm, (vs[i][k], vs[i + 1][k], vs[i + 1][k + 1], vs[i][k + 1]), out, mat).tag = True
            R._face_out(bm, (vb[i][k], vb[i + 1][k], vb[i + 1][k + 1], vb[i][k + 1]), -out, mat).tag = True


# ------------------------------------------------------------------ 부서진 수레

def make_cart_wreck(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 plank · 2 lamp_iron · 3 hide · 4 tent_cloth
    L, W = 2.8, 1.5
    tilt = Matrix.Translation((0, 0, 0.45)) @ Matrix.Rotation(0.48, 4, "X")   # 앞(-y) 쪽 바퀴가 빠져 짐칸이 그쪽으로 주저앉음

    def bed():
        n = 6
        for k in range(n):
            if k == 2:
                continue   # 빠진 바닥 판자
            y = -W / 2 + (k + 0.5) * W / n
            ln = L - (rng.uniform(0.3, 0.7) if k == 1 else 0.0)
            C._box(bm, (-(L - ln) / 2, y, 0.04), (ln, W / n - 0.02, 0.07), Matrix.Rotation(rng.uniform(-0.01, 0.01), 4, "Z"), 1)
        C._box(bm, (0, W / 2, 0.24), (L, 0.06, 0.36), I, 1)                       # 뒤 옆판(멀쩡)
        C._box(bm, (-0.55, -W / 2, 0.16), (L - 1.1, 0.06, 0.2), Matrix.Rotation(0.06, 4, "Y"), 1)   # 앞 옆판(부러져 짧음)
        C._box(bm, (L / 2, 0, 0.24), (0.06, W, 0.36), I, 1)                       # 뒤판
        for x in (-L / 2 + 0.5, L / 2 - 0.5):
            C._box(bm, (x, 0, -0.08), (0.12, W + 0.1, 0.1), I, 0)                 # 밑 받침
        # 덮개 테: 뒤 옆에서 올라와 위에서 부러짐(하나는 반, 하나는 3/4)
        for x, part in ((-0.4, 0.55), (0.7, 0.8)):
            pts = []
            for k in range(9):
                a = math.pi * k / 8
                if k / 8 > part:
                    break
                pts.append(Vector((x, math.cos(a) * (W / 2 + 0.02), 0.4 + math.sin(a) * 0.9)))
            R._tube_line(bm, pts, [0.03] * len(pts), 5, 0)
        # 뒤 옆판에 걸린 찢긴 덮개 자락
        rows = []
        for i in range(4):
            z = 0.42 - i * 0.16
            row = []
            for k in range(6):
                x = -0.9 + k * 0.32
                hang = z - (0.12 * rng.random() if i == 3 else 0.0)
                row.append(Vector((x, W / 2 + 0.05 + i * 0.03, hang)))
            rows.append(row)
        _cloth_sheet(bm, rows, Vector((0, 1, 0)), 3)

    _add(bm, tilt, bed)
    # 남은 바퀴 둘(뒤 = +y): 축 끝에 선 채
    for x in (-L / 2 + 0.5, L / 2 - 0.5):
        C._box(bm, (x, W * 0.33 + 0.18, 0.52), (0.1, 0.36, 0.1), I, 0)
        C._wheel(bm, Vector((x, W * 0.33 + 0.36, 0.55)), 0.55, 0, 2)
    # 빠진 바퀴: 하나는 땅에 눕고, 하나는 짐칸에 기대 섬
    _add(bm, Matrix.Translation((-0.5, -1.65, 0.07)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Rotation(0.3, 4, "Y"),
         lambda: C._wheel(bm, Vector((0, 0, 0)), 0.55, 0, 2))
    _add(bm, Matrix.Translation((1.05, -1.1, 0.52)) @ Matrix.Rotation(-0.3, 4, "X"),
         lambda: C._wheel(bm, Vector((0, 0, 0)), 0.55, 0, 2))
    # 끌채 하나(부러져 땅에)
    C._beam(bm, (-L / 2 - 0.05, -0.05, 0.42), (-L / 2 - 1.5, -0.35, 0.05), 0.08, 0.08, 0)
    C._beam(bm, (-L / 2 - 1.7, 0.45, 0.05), (-L / 2 - 0.9, 0.62, 0.05), 0.08, 0.08, 0)
    # 쏟아진 짐: 넘어진 상자 둘 · 자루 둘
    C._box(bm, (-0.2, -1.25, 0.24), (0.5, 0.48, 0.46), Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(0.15, 4, "X"), 1, 0.02)
    C._box(bm, (0.5, -1.7, 0.18), (0.42, 0.38, 0.34), Matrix.Rotation(-0.3, 4, "Z") @ Matrix.Rotation(1.2, 4, "Y"), 1, 0.02)
    for at, rz in (((-1.1, -1.35, 0.0), 0.4), ((0.15, -2.05, 0.0), -0.8)):
        def sack(at=at, rz=rz):
            s = R._lathe(bm, [(0.0, 0.16), (0.1, 0.24), (0.26, 0.2), (0.36, 0.07), (0.4, 0.02)], 8, 1, 0.8, 3)
            for ring in s:
                for v in ring:
                    v.co = Matrix.Rotation(rz, 4, "Z") @ (Matrix.Rotation(1.3, 4, "Y") @ v.co) + Vector(at) + Vector((0, 0, 0.17))
        sack()
    return C._finish("cart_wreck", bm, ["ruin_wood", "plank", "lamp_iron", "hide", "tent_cloth"], 0.6)


# ------------------------------------------------------------------ 길표 돌탑

def make_cairn(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 rubble_stone · 1 rune_slab · 2 rune_glyph · 3 ruin_wood · 4 tent_cloth
    for k in range(6):   # 밑돌 둘레
        a = math.tau * k / 6 + rng.uniform(-0.2, 0.2)
        _rock(bm, rng, (math.cos(a) * 0.44, math.sin(a) * 0.4, 0.08), (0.5 * rng.uniform(0.8, 1.15), 0.4, 0.2), 0, rng.uniform(0, math.tau))
    z = 0.1
    for k, s in enumerate((0.7, 0.58, 0.48, 0.38, 0.3)):   # 쌓은 납작한 돌(위로 갈수록 작게, 조금씩 어긋나게)
        h = s * 0.38
        _rock(bm, rng, (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), z + h * 0.45), (s, s * 0.85, h), 0, rng.uniform(0, math.tau))
        z += h * 0.82
    # 꼭대기: 세워 끼운 룬 돌(앞 = -y에 새긴 줄기·가지·가운데 해)
    w, t, h = 0.26, 0.07, 0.36
    top = Matrix.Translation((0.0, 0.0, z - 0.04)) @ Matrix.Rotation(0.12, 4, "Y")
    C._box(bm, (top @ Vector((0, 0, h / 2))), (w, t, h), top.to_3x3().to_4x4(), 1, 0.012)
    y = -t / 2 - 0.004
    for (x0, z0), (x1, z1) in (((0, 0.05), (0, 0.31)), ((0, 0.24), (-0.07, 0.31)), ((0, 0.24), (0.07, 0.31)),
                               ((0, 0.13), (0.07, 0.07))):
        mid = Vector(((x0 + x1) / 2, y, (z0 + z1) / 2))
        ln = math.hypot(x1 - x0, z1 - z0) + 0.012
        rot = top.to_3x3().to_4x4() @ Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y")
        C._box(bm, top @ mid, (ln, 0.008, 0.016), rot, 2)
    _add(bm, top, lambda: R._lathe(bm, [(0.17, 0.03), (0.175, 0.03)], 10, 1, 1, 2))
    # 옆에 꽂은 말뚝 + 묶은 헝겊(바람에 한쪽으로)
    C._post(bm, rng, 0.55, 0.2, 0.0, 1.45, 0.035, 3, 6)
    rows = []
    for i in range(3):
        row = []
        for k in range(5):
            row.append(Vector((0.57 + k * 0.08, 0.2 + k * 0.02 + i * 0.01, 1.32 - i * 0.1 - k * k * 0.008 - (0.05 * rng.random() if i == 2 else 0))))
        rows.append(row)
    _cloth_sheet(bm, rows, Vector((0, -1, 0)), 4)
    return C._finish("cairn", bm, ["rubble_stone", "rune_slab", "rune_glyph", "ruin_wood", "tent_cloth"], 0.5)


# ------------------------------------------------------------------ 길가 사당

def make_wayside_shrine(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 rune_slab · 2 rune_faint · 3 wax · 4 candle_flame · 5 statue_stone
    C._blk(bm, rng, (0, 0.05, 0.12), (1.1, 0.86, 0.26), I, 0)                     # 받침
    C._blk(bm, rng, (0, -0.55, 0.05), (0.9, 0.36, 0.12), Matrix.Rotation(0.04, 4, "Z"), 0)   # 앞 디딤돌(촛불 자리)
    for x in (-0.38, 0.38):                                                        # 옆 돌판
        C._box(bm, (x, 0.12, 0.25 + 0.55), (0.12, 0.62, 1.1), Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Y"), 5, 0.015)
    C._box(bm, (0, 0.4, 0.25 + 0.55), (0.66, 0.1, 1.1), I, 5, 0.015)               # 뒤 돌판
    roof = Matrix.Translation((0.03, 0.1, 1.43)) @ Matrix.Rotation(0.05, 4, "Y") @ Matrix.Rotation(-0.08, 4, "X")
    C._box(bm, roof.to_translation(), (1.08, 0.88, 0.14), roof.to_3x3().to_4x4(), 5, 0.02)   # 지붕돌(살짝 밀림)
    C._blk(bm, rng, (0.3, 0.15, 1.56), (0.36, 0.3, 0.12), Matrix.Rotation(0.4, 4, "Z"), 0)   # 지붕 위 얹은 돌
    # 감실 안 작은 룬 돌(앞에 희미하게 빛나는 룬)
    C._box(bm, (0, 0.18, 0.25 + 0.27), (0.3, 0.1, 0.54), I, 1, 0.02)
    y = 0.18 - 0.05 - 0.004
    for (x0, z0), (x1, z1) in (((0, 0.33), (0, 0.72)), ((0, 0.62), (-0.09, 0.72)), ((0, 0.62), (0.09, 0.72)),
                               ((0, 0.46), (0.08, 0.38)), ((0, 0.4), (-0.07, 0.33))):
        mid = Vector(((x0 + x1) / 2, y, (z0 + z1) / 2))
        ln = math.hypot(x1 - x0, z1 - z0) + 0.014
        C._box(bm, mid, (ln, 0.01, 0.02), Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y"), 2)
    _add(bm, Matrix.Translation((0, y, 0.54)) @ Matrix.Rotation(math.pi / 2, 4, "X"),
         lambda: R._lathe(bm, [(0.0, 0.035), (0.012, 0.035)], 10, 1, 1, 2))
    # 앞 디딤돌 위 촛불 다섯 + 그릇 둘
    for x, yy, r in ((-0.3, -0.6, 0.035), (-0.16, -0.5, 0.04), (0.02, -0.62, 0.03), (0.18, -0.52, 0.038), (0.32, -0.64, 0.03)):
        h = rng.uniform(0.1, 0.24)
        crypt_cyl(bm, Vector((x, yy, 0.11)), r * 1.2, r, h, 3)
        crypt_cyl(bm, Vector((x, yy, 0.11)), r * 1.8, r * 1.3, 0.02, 3)
        crypt_cyl(bm, Vector((x, yy, 0.11 + h)), r * 0.35, 0.002, r * 1.6, 4)
    for x in (-0.18, 0.2):
        _add(bm, Matrix.Translation((x, -0.02, 0.25)),
             lambda: R._lathe(bm, [(0.0, 0.05), (0.02, 0.08), (0.06, 0.1), (0.065, 0.085)], 10, 1, 1, 0))
    return C._finish("wayside_shrine", bm, ["ruin_block", "rune_slab", "rune_faint", "wax", "candle_flame", "statue_stone"], 0.5)


def crypt_cyl(bm, c: Vector, r0: float, r1: float, h: float, mat: int) -> None:
    import crypt_kit
    crypt_kit._cyl(bm, c, r0, r1, h, 8, mat)


# ------------------------------------------------------------------ 찢긴 깃발

def make_banner_pole(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 banner_cloth · 2 rune_slab(문장) · 3 rubble_stone · 4 lamp_iron
    lean = Matrix.Rotation(0.07, 4, "Y") @ Matrix.Rotation(-0.04, 4, "X")
    H = 3.3

    def pole():
        R._lathe(bm, [(0.0, 0.055), (H * 0.5, 0.05), (H, 0.042)], 7, 1, 1, 0)
        R._lathe(bm, [(H, 0.06), (H + 0.12, 0.0)], 6, 1, 1, 4)                     # 쇠 꼭지
        C._box(bm, (0, -0.03, H - 0.38), (1.0, 0.05, 0.05), I, 0)                  # 가로대
        for x in (-0.48, 0.48):
            C._box(bm, (x, -0.03, H - 0.38), (0.06, 0.07, 0.07), I, 4)
        # 깃발: 가로대에서 늘어진 천, 아래 끝은 너덜너덜(칸마다 길이가 다름), 바람 없이 처짐 + 살짝 주름
        cols, rws = 7, 8
        bottoms = [1.25 + rng.uniform(-0.35, 0.15) for _ in range(cols + 1)]
        bottoms[2] -= 0.35   # 크게 찢긴 자리
        rows = []
        for i in range(rws + 1):
            row = []
            for k in range(cols + 1):
                x = -0.44 + k * 0.88 / cols
                drop = bottoms[k] * i / rws
                yy = -0.06 - 0.03 * math.sin(k * 1.7 + i * 0.6) - 0.02 * i / rws
                row.append(Vector((x * (1 - 0.06 * i / rws), yy, H - 0.4 - drop)))
            rows.append(row)
        _cloth_sheet(bm, rows, Vector((0, -1, 0)), 1)
        # 문장(앞면에 바랜 룬: 줄기 + 위 갈래 + 가운데 해)
        y = -0.105
        for (x0, z0), (x1, z1) in (((0, -0.95), (0, -0.25)), ((0, -0.4), (-0.15, -0.22)), ((0, -0.4), (0.15, -0.22)),
                                   ((0, -0.75), (0.13, -0.9))):
            mid = Vector(((x0 + x1) / 2, y, H - 0.4 + (z0 + z1) / 2))
            ln = math.hypot(x1 - x0, z1 - z0) + 0.03
            C._box(bm, mid, (ln, 0.006, 0.045), Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y"), 2)
        _add(bm, Matrix.Translation((0, y, H - 0.4 - 0.58)) @ Matrix.Rotation(math.pi / 2, 4, "X"),
             lambda: R._lathe(bm, [(0.0, 0.08), (0.006, 0.08)], 12, 1, 1, 2))

    _add(bm, lean, pole)
    for k in range(4):   # 밑동을 받친 돌
        a = math.tau * k / 4 + 0.4
        _rock(bm, rng, (math.cos(a) * 0.24, math.sin(a) * 0.22, 0.1), (0.3, 0.26, 0.24), 3, rng.uniform(0, math.tau))
    return C._finish("banner_pole", bm, ["ruin_wood", "banner_cloth", "rune_slab", "rubble_stone", "lamp_iron"], 0.5)


# ------------------------------------------------------------------ 순례자의 짐

def make_traveler_pack(seed: int):
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 tent_cloth(망토) · 1 hide(등짐·깔개) · 2 ruin_wood(지팡이) · 3 lamp_iron · 4 lamp_crystal · 5 tent_rope · 6 rubble_stone
    # 땅에 펼쳐진 망토: 주름진 불규칙한 천(가장자리를 잡음으로 흔듦)
    nx, ny = 8, 6
    off = Vector((rng.uniform(0, 40), rng.uniform(0, 40), 0))
    rows = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, v = i / nx - 0.5, j / ny - 0.5
            p = Vector((u * 1.35, v * 0.95, 0))
            edge = max(abs(u) * 2, abs(v) * 2)
            p.xy *= 1.0 + 0.32 * noise.noise(p * 2.2 + off) * edge          # 들쭉날쭉한 가장자리
            ridge = max(0.0, math.sin(u * 11.0 + v * 4.0 + noise.noise(p * 2.0 + off) * 2.5))   # 비스듬한 주름 골
            p.z = 0.02 + (0.07 * ridge + 0.05 * max(0.0, noise.noise(p * 3.0 + off))) * (1 - edge * 0.7)
            row.append(p)
        rows.append(row)
    _cloth_sheet(bm, rows, Vector((0, 0, 1)), 0)
    # 기대 놓은 등짐(가죽 자루 + 덮개 + 끈)
    pack = Matrix.Translation((0.45, 0.32, 0.0)) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(-0.35, 4, "X")
    _add(bm, pack, lambda: R._lathe(bm, [(0.0, 0.2), (0.12, 0.25), (0.38, 0.23), (0.5, 0.17), (0.56, 0.08)], 9, 1, 0.7, 1))
    _add(bm, pack, lambda: C._box(bm, (0, -0.02, 0.5), (0.4, 0.34, 0.08), Matrix.Rotation(0.2, 4, "X"), 1, 0.02))
    _add(bm, pack, lambda: C._box(bm, (0, -0.19, 0.3), (0.05, 0.02, 0.5), I, 5))
    # 말아 묶은 깔개
    _add(bm, Matrix.Translation((-0.4, 0.42, 0.13)) @ Matrix.Rotation(0.25, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y"),
         lambda: R._lathe(bm, [(-0.4, 0.12), (-0.36, 0.13), (0.36, 0.13), (0.4, 0.12)], 10, 1, 1, 1))
    for x in (-0.2, 0.2):
        _add(bm, Matrix.Translation((-0.4, 0.42, 0.13)) @ Matrix.Rotation(0.25, 4, "Z") @ Matrix.Translation((x, 0, 0))
             @ Matrix.Rotation(math.pi / 2, 4, "Y"),
             lambda: R._lathe(bm, [(-0.02, 0.137), (0.02, 0.137)], 10, 1, 1, 5))
    # 쓰러진 지팡이(망토를 가로지름) + 꺼진 등(옆으로 넘어짐)
    C._beam(bm, (-1.1, -0.55, 0.05), (0.75, -0.2, 0.06), 0.045, 0.045, 2)
    C._box(bm, (-1.12, -0.56, 0.06), (0.14, 0.06, 0.06), Matrix.Rotation(0.6, 4, "Z"), 2)
    _add(bm, Matrix.Translation((0.95, -0.35, 0.1)) @ Matrix.Rotation(1.35, 4, "Y") @ Matrix.Rotation(0.4, 4, "Z"),
         lambda: C._lantern(bm, Vector((0, 0, 0)), 3, 4, 0.8))
    for k in range(3):   # 둘레 작은 돌
        _rock(bm, rng, (rng.uniform(-0.9, 0.9), rng.choice((-0.75, 0.7)), 0.04), (0.14, 0.12, 0.1), 6, rng.uniform(0, 6))
    return C._finish("traveler_pack", bm, ["tent_cloth", "hide", "ruin_wood", "lamp_iron", "lamp_crystal", "tent_rope", "rubble_stone"], 0.5)


# ------------------------------------------------------------------ 마른 룬 샘(성문 앞 마당, g1.3.11)

def make_rune_fountain(seed: int):
    """옛 왕국이 룬 빛을 길어 올리던 샘 — 지금은 말라 금 간 바닥만 남았다(바이블 1-6: 지상 룬이 말라 간다).
    성문 앞 넓은 돌마당이 비어 보여(12-16 점검) 한가운데 볼거리로 둔다. 희미한 룬 = 아직 남은 빛의 흔적."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_block · 1 statue_stone · 2 ruin_dirt(마른 바닥) · 3 rune_glyph · 4 rune_faint · 5 rubble_stone · 6 rune_crack
    ap, sides = 2.05, 8                       # 둘레 돌 가운데 선까지 거리(변 중점), 팔각
    rim_r = ap / math.cos(math.pi / sides)    # 꼭짓점까지
    edge = 2 * rim_r * math.sin(math.pi / sides)
    gone = 2                                  # 빠진 칸(밖으로 쓰러짐)
    low = 5                                   # 반쯤 내려앉은 칸
    for k in range(sides):
        a = math.tau * (k + 0.5) / sides      # 변 가운데 방향
        d = Vector((math.cos(a), math.sin(a), 0))
        rot = Matrix.Rotation(a, 4, "Z")
        if k == gone:
            # 쓰러진 둘레 돌: 바깥으로 넘어져 비스듬히 누움 + 깨진 조각 둘
            c = d * (ap + 0.75)
            C._blk(bm, rng, (c.x, c.y, 0.24), (0.5, edge * 0.85, 0.44), rot @ Matrix.Rotation(0.5, 4, "Y") @ Matrix.Rotation(0.15, 4, "Z"), 0)
            for j in (-1, 1):
                q = d * (ap + rng.uniform(0.1, 0.4)) + Vector((-d.y, d.x, 0)) * j * edge * 0.42
                C._blk(bm, rng, (q.x, q.y, 0.08), (0.28, 0.32, 0.16), Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 5)
            continue
        drop = 0.18 if k == low else 0.0
        tilt = Matrix.Rotation(0.12 if k == low else rng.uniform(-0.02, 0.02), 4, "Y")
        c = d * ap
        C._blk(bm, rng, (c.x, c.y, 0.28 - drop / 2), (0.48, edge + 0.04, 0.56 - drop), rot @ tilt, 0)      # 둘레 돌
        cap = d * (ap + 0.02)
        C._box(bm, (cap.x, cap.y, 0.6 - drop), (0.6, edge + 0.08, 0.09), rot @ tilt, 1, 0.015)         # 갓돌
        # 갓돌 윗면 룬 물길 홈(가운데 줄) — 몇 칸은 막히고 끊김
        if rng.random() < 0.75:
            C._box(bm, (cap.x, cap.y, 0.647 - drop), (0.05, edge * rng.uniform(0.6, 0.9), 0.008), rot @ tilt, 3)
    # 마른 바닥: 팔각 판(둘레 안쪽) + 금 + 말라붙은 흙 더께 + 떨어진 돌
    floor = []
    for k in range(sides):
        a = math.tau * k / sides
        floor.append(bm.verts.new((math.cos(a) * (rim_r - 0.15), math.sin(a) * (rim_r - 0.15), 0.03)))
    f = bm.faces.new(floor)
    f.material_index = 2
    for _ in range(7):
        a = rng.uniform(0, math.tau)
        r0, r1 = rng.uniform(0.6, 0.8), rng.uniform(1.4, 1.75)
        p0 = Vector((math.cos(a) * r0, math.sin(a) * r0, 0.035))
        b = a + rng.uniform(-0.35, 0.35)
        p1 = Vector((math.cos(b) * r1, math.sin(b) * r1, 0.035))
        mid = (p0 + p1) / 2
        C._box(bm, mid, ((p1 - p0).length, 0.016, 0.005), Matrix.Rotation(math.atan2(p1.y - p0.y, p1.x - p0.x), 4, "Z"), 6)
    for _ in range(5):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.75, 1.55)
        C._blk(bm, rng, (math.cos(a) * r, math.sin(a) * r, 0.08), (rng.uniform(0.16, 0.3), rng.uniform(0.14, 0.24), 0.12),
               Matrix.Rotation(rng.uniform(0, 3), 4, "Z"), 5)
    # 가운데 룬 기둥: 팔각 받침 두 단 + 네모 기둥(위로 좁아짐) — 윗부분은 부러져 바닥에 누움
    R._lathe(bm, [(0.1, 0.62), (0.32, 0.62), (0.32, 0.5), (0.5, 0.48)], 8, 1, 1, 1)
    H = 1.55
    col = []
    for z, hw in ((0.5, 0.25), (H, 0.21)):
        ring = [bm.verts.new((sx * hw, sy * hw, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        col.append(ring)
    jag = [H + 0.0, H - 0.22, H - 0.08, H + 0.1]
    for i, v in enumerate(col[1]):
        v.co.z = jag[i]
    for k in range(4):
        f = bm.faces.new((col[0][k], col[0][(k + 1) % 4], col[1][(k + 1) % 4], col[1][k]))
        f.material_index = 1
        f.smooth = False
    f = bm.faces.new(col[1])
    f.material_index = 1
    # 앞면(-y)과 옆면(+x) 룬 획(희미한 빛): 줄기 + 위 Y 가지 + 가운데 심 + 한쪽 아래 가지
    strokes = (((0, 0.72), (0, 1.28)), ((0, 1.12), (-0.08, 1.26)), ((0, 1.12), (0.08, 1.26)),
               ((0, 0.92), (0.08, 0.84)), ((0, 0.86), (-0.07, 0.78)))
    for face_rot, nrm in ((I, Vector((0, -1, 0))), (Matrix.Rotation(math.pi / 2, 4, "Z"), Vector((1, 0, 0)))):
        for (x0, z0), (x1, z1) in strokes:
            hw = 0.25 - (0.04 * ((z0 + z1) / 2 - 0.5) / (H - 0.5))
            local = Vector(((x0 + x1) / 2, -hw - 0.004, (z0 + z1) / 2))
            ln = math.hypot(x1 - x0, z1 - z0) + 0.014
            m = face_rot @ Matrix.Translation(local) @ Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y")
            C._box(bm, m.to_translation(), (ln, 0.012, 0.024), m.to_3x3().to_4x4(), 4)
        _ = nrm
    # 부러진 윗토막: 샘 바닥에 비스듬히 누움(뒤쪽, 카메라 반대편으로 쓰러짐)
    top = Matrix.Translation((-0.35, 0.95, 0.36)) @ Matrix.Rotation(0.6, 4, "Z") @ Matrix.Rotation(1.25, 4, "X")
    C._box(bm, top.to_translation(), (0.4, 0.4, 0.85), top.to_3x3().to_4x4(), 1, 0.03)
    C._blk(bm, rng, (0.45, 0.62, 0.2), (0.3, 0.26, 0.18), Matrix.Rotation(0.8, 4, "Z"), 1)
    return C._finish("rune_fountain", bm, ["ruin_block", "statue_stone", "ruin_dirt", "rune_glyph", "rune_faint",
                                           "rubble_stone", "rune_crack"], 0.5)


# ------------------------------------------------------------------ 룬 말뚝 · 무덤 말뚝(야영지 문 밖, g1.3.20)

def make_ward_post(seed: int, tall: bool = True):
    """룬 말뚝(tall, 높이 약 1.8m): 야영지 사람들이 담 밖에 박아 둔 경계 — 휜 통나무를 깎아 끝을 뾰족하게 한 말뚝 +
    끈으로 묶은 새긴 돌판(앞면 룬이 희미한 호박빛) + 너덜너덜한 헝겊 두 가닥 + 매단 짐승 뼈 + 밑동을 받친 돌.
    말뚝 빛이 닿는 데까지가 야영지라는 표시(바이블 1-6 '룬의 힘으로 버티는 시대', 아트 규칙: 색은 빛에만).
    무덤 말뚝(tall=False, 약 1m): 같은 짜임을 낮게, 돌판 룬은 꺼진 새긴 홈만, 헝겊 한 가닥, 밑동은 돌무더기.
    가로대는 두지 않는다(십자가처럼 보이지 않게 — 세계관에 없는 상징)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    # 0 ruin_wood · 1 rune_slab · 2 rune_faint(무덤: rune_glyph) · 3 tent_rope · 4 banner_cloth · 5 bone · 6 rubble_stone
    H = 1.8 if tall else 1.0
    n = 7
    lean = Vector((rng.uniform(-0.05, 0.05), rng.uniform(0.0, 0.04)))
    pts = []
    for i in range(n + 1):
        t = i / n
        bend = math.sin(t * math.pi * 1.3 + 0.4) * 0.03
        pts.append(Vector((lean.x * t * H + bend, lean.y * t * H, -0.05 + t * (H + 0.05))))
    r0 = 0.075 if tall else 0.06
    radii = [r0 * (1.0 - 0.25 * i / n) for i in range(n + 1)]
    radii[-1] = 0.012                                      # 깎은 끝
    R._tube_line(bm, pts, radii, 7, 0)

    def at(t: float) -> Vector:
        f = t * n
        i = min(int(f), n - 1)
        return pts[i].lerp(pts[i + 1], f - i)

    # 새긴 돌판(앞 = -y) + 끈 두 줄
    pw, ph = (0.22, 0.3) if tall else (0.17, 0.21)
    pc = at(0.66 if tall else 0.62) + Vector((0, -r0 - 0.03, 0))
    tilt = Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Y")
    C._box(bm, pc, (pw, 0.05, ph), tilt, 1, 0.012)
    y = pc.y - 0.025 - 0.003
    s = ph / 0.3
    for (x0, z0), (x1, z1) in (((0, -0.1), (0, 0.11)), ((0, 0.05), (-0.07, 0.11)), ((0, 0.05), (0.07, 0.11)),
                               ((0, -0.02), (0.06, -0.08)), ((0, -0.06), (-0.05, -0.11))):
        mid = Vector((pc.x + (x0 + x1) / 2 * s, y, pc.z + (z0 + z1) / 2 * s))
        ln = math.hypot(x1 - x0, z1 - z0) * s + 0.012
        C._box(bm, mid, (ln, 0.008, 0.022 * s), Matrix.Rotation(-math.atan2(z1 - z0, x1 - x0), 4, "Y"), 2)
    for dz in ((ph * 0.42, -ph * 0.42) if tall else (ph * 0.3,)):
        C._box(bm, pc + Vector((0, -0.004, dz)), (pw + 0.016, 0.058, 0.022), tilt, 3)
    # 헝겊: 깎은 끝 아래 묶어 늘어뜨린 띠(아래 끝은 너덜너덜)
    for side in ((-1, 1) if tall else (1,)):
        top = at(0.86 if tall else 0.8)
        ln = (0.55 if tall else 0.36) + rng.uniform(-0.08, 0.06)
        rws = 5
        rows = []
        for i in range(rws + 1):
            t = i / rws
            x = top.x + side * (r0 + 0.01 + 0.05 * t)
            w = 0.075 * (1 - 0.25 * t)
            z = top.z - ln * t
            yy = top.y - 0.02 * math.sin(t * 3.0 + side)
            rag = rng.uniform(-0.06, 0.0) if i == rws else 0.0
            rows.append([Vector((x - side * 0.0, yy - w / 2, z + rag)), Vector((x + side * 0.012, yy + w / 2, z))])
        _cloth_sheet(bm, rows, Vector((side, 0, 0)), 4)
        rt = r0 * (1.0 - 0.25 * (0.86 if tall else 0.8)) * 2 + 0.01   # 그 높이 말뚝 굵기 + 끈 두께
        C._box(bm, top + Vector((0, 0, 0.01)), (rt, rt, 0.026), Matrix.Rotation(0.4, 4, "Z"), 3)
    # 매단 짐승 뼈(룬 말뚝만)
    if tall:
        hook = at(0.5) + Vector((r0 + 0.005, 0, 0))
        R._rod(bm, hook, hook + Vector((0.03, -0.01, -0.18)), 0.012, 3)
        b0 = hook + Vector((0.03, -0.01, -0.18))
        R._rod(bm, b0 + Vector((-0.05, 0, 0.01)), b0 + Vector((0.07, -0.01, -0.03)), 0.024, 5)
        R._rod(bm, b0 + Vector((0.0, 0, -0.01)), b0 + Vector((0.02, 0.0, -0.15)), 0.02, 5)
    # 밑동 돌(무덤 말뚝은 작은 돌무더기)
    k_n = 4 if tall else 6
    for k in range(k_n):
        a = math.tau * k / k_n + rng.uniform(-0.3, 0.3)
        rr = 0.17 if tall else 0.2
        sz = (0.22, 0.19, 0.16) if tall else (0.2, 0.17, 0.14)
        _rock(bm, rng, (math.cos(a) * rr, math.sin(a) * rr, 0.06), sz, 6, rng.uniform(0, math.tau))
    if not tall:
        _rock(bm, rng, (0.05, -0.12, 0.17), (0.17, 0.15, 0.12), 6, rng.uniform(0, math.tau))
    name = "ward_post" if tall else "grave_marker"
    glyph = "rune_faint" if tall else "rune_glyph"
    return C._finish(name, bm, ["ruin_wood", "rune_slab", glyph, "tent_rope", "banner_cloth", "bone", "rubble_stone"], 0.5)


def makers(ruins_kit, camp_kit) -> dict:
    global R, C
    R = ruins_kit
    C = camp_kit
    return {
        "cart_wreck": lambda: make_cart_wreck(61),
        "cairn": lambda: make_cairn(62),
        "wayside_shrine": lambda: make_wayside_shrine(63),
        "banner_pole": lambda: make_banner_pole(64),
        "traveler_pack": lambda: make_traveler_pack(65),
        "rune_fountain": lambda: make_rune_fountain(66),
        "ward_post": lambda: make_ward_post(67, True),
        "grave_marker": lambda: make_ward_post(68, False),
    }
