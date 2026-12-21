"""지하 필드 조각(지하 컨셉 기준서 v1, 성훈 님 12-21 15:46~15:54) — ruins_kit.py가 불러 같은 재질 표·도구를 쓴다.

「지하 들어갔다고 냅다 땅굴·지하 신전·지하 공방 분위기만 만들면 어떡해 · 중세·디아블로풍 지하 말고 우리 게임 컨셉」 —
기준서 2장 다섯 원칙을 조각으로:
- strata_wall_a / _b / _c: 지하 벽 = 시대의 단면(2-1). 위에서 아래로 흙과 뿌리 → 무너진 나라들의 깨진 돌·벽돌 → 바위 →
  맨 밑 고대 왕국의 이음매 없는 검은 석재(칼로 자른 면 + 흰빛 합금 모서리 + 꺼지거나 살아 있는 룬 홈).
  a = 얕은 곳(고대 띠 얇고 깨짐), b = 고대 띠가 높고 온전(더 깊은 쪽), c = 고대 없이 흙·바위만(자연 동굴 쪽).
  앞면(-y, 짓는 동안은 +y로 짓고 마지막에 뒤집음)이 걷는 곳을 본다. 길이 10m · 깊이 5m · 높이 11~13m(게임이 늘려 씀).
- great_conduit: 벽을 뚫고 지나가는 고대 도관(2-2) — 돌 껍질 마디 + 합금 고리 + 등줄기에 살아 있는 금빛 홈, 한쪽 끝은 부러짐.
- scaffold: 고대 벽에 덧댄 지금 사람의 나무 발판(2-3 대표 장면) — 기둥·판자 두 층·난간·밧줄 사다리·매단 등.
- hang_roots: 천장(벽 위)에서 내려온 지상 나무뿌리 다발(2-5).
- sunken_house: 땅이 꺼지며 통째로 내려앉아 기운 집(묻힌 마을) — 돌 밑단·나무 벽·반쯤 남은 지붕.
재질은 이름만(EnvKit.MATS가 게임 재질로 바꿈). 좌표: Blender Z 위, 바닥 가운데가 원점.
"""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector, noise

R = None    # ruins_kit
RT = None   # runetech_kit

SLOTS = ["ruin_dirt", "ruin_block", "cliff_stone", "rt_stone", "rt_alloy", "rt_circuit", "rt_circuit_dead",
         "ruin_wood", "plank", "tent_rope", "lamp_iron", "roof_plank", "ruin_stone", "water", "crystal_teal",
         "shroom_cap", "shroom_stem", "water_glow", "shroom_cap_big"]
DIRT, BLOCK, ROCK, RTS, ALLOY, CIRC, CDEAD, WOOD, PLANK, ROPE, IRON, ROOF, STONE, WATER, CRYS, CAP, STEM, WATERG, CAPB = range(len(SLOTS))


def _obj(name: str, bm, mirror_y: bool = False):
    """mirror_y: 앞면을 -y로(미리보기·게임 둘 다 '앞 = -y' — 게임은 걷는 곳 쪽으로 -y를 돌린다)."""
    if mirror_y:
        bmesh.ops.scale(bm, vec=Vector((1, -1, 1)), verts=bm.verts[:])
        for f in bm.faces:
            f.normal_flip()
    for f in bm.faces:
        f.smooth = False
    o = R._link(name, bm)
    for s in SLOTS:
        o.data.materials.append(R.M[s])
    return o


def _jag_band(bm, rng: random.Random, L: float, D: float, z0: float, z1: float, out: float, rough: float,
              mat: int, seed: float, steps: int = 30, top_jag: float = 0.0) -> None:
    """앞면(+y)이 들쭉날쭉한 지층 띠 하나: 가로 길이 L, 뒤(-y)는 깊이 D까지 평평, 앞면은 y = out + 잡음.
    위·아래 가장자리도 살짝 물결(지층이 기울고 휨)."""
    xs = [-L / 2 + L * i / steps for i in range(steps + 1)]
    def fy(x, z):   # 앞면 굴곡: 큰 물결(1.6배) + 잔 깨짐 — 상자처럼 반듯하지 않게
        return out + rough * (1.6 * noise.noise(Vector((x * 0.22 + seed, z * 0.25, seed * 0.3)))
                              + 0.6 * noise.noise(Vector((x * 0.9, z * 0.9 + seed, 2.0))))
    def zb(x):
        return z0 + 0.6 * noise.noise(Vector((x * 0.18, z0 * 1.7, 1.7)))   # 경계 높이로 씨앗 — 위아래 띠가 틈 없이 맞물림
    def zt(x):
        return z1 + 0.6 * noise.noise(Vector((x * 0.18, z1 * 1.7, 1.7))) + top_jag * noise.noise(Vector((x * 0.35, seed, 8.1)))
    rows = 6
    grid = []
    for x in xs:
        a, b = zb(x), zt(x)
        col = []
        for k in range(rows + 1):
            z = a + (b - a) * k / rows
            col.append(bm.verts.new((x, fy(x, z), z)))
        grid.append(col)
    back = [(bm.verts.new((x, -D, zb(x))), bm.verts.new((x, -D, zt(x)))) for x in xs]
    for i in range(len(xs) - 1):
        for k in range(rows):
            f = bm.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]))
            f.material_index = mat
        # 윗면·밑면(앞 → 뒤)
        f = bm.faces.new((grid[i][rows], grid[i + 1][rows], back[i + 1][1], back[i][1]))
        f.material_index = mat
        f = bm.faces.new((grid[i + 1][0], grid[i][0], back[i][0], back[i + 1][0]))
        f.material_index = mat
    bv = [b[0] for b in back] + [b[1] for b in reversed(back)]   # 뒷면(카메라 쪽 벽은 뒤가 보일 수 있다)
    f = bm.faces.new(bv)
    f.material_index = mat
    for i, sgn in ((0, -1), (len(xs) - 1, 1)):   # 옆면
        vs = [grid[i][k] for k in range(rows + 1)] + [back[i][1], back[i][0]]
        f = bm.faces.new(vs if sgn > 0 else list(reversed(vs)))
        f.material_index = mat


def _ancient_band(bm, rng: random.Random, L: float, z0: float, z1: float, out: float, intact: float, seed: int) -> None:
    """맨 밑 고대 석축: 칼로 자른 검은 석재 블록(크기 고르고 면이 반듯) + 블록 사이 합금 띠 + 면에 새긴 룬 홈.
    intact(0~1)가 낮으면 블록이 빠지거나 앞으로 밀려 깨짐."""
    x = -L / 2
    bh = (z1 - z0)
    kept = []
    while x < L / 2 - 0.3:
        w = min(rng.choice((1.6, 2.4, 3.2)), L / 2 - x)
        lost = rng.random() > intact
        if lost and rng.random() < 0.5:
            x += w
            continue   # 빠진 블록 — 뒤 바위가 드러남
        tilt = Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "X") if lost else Matrix.Identity(4)
        push = rng.uniform(0.15, 0.5) if lost else 0.0
        c = Vector((x + w / 2, out - 0.55 + push, z0 + bh / 2))
        R._box_into(bm, c, (w - 0.06, 1.1, bh - 0.04), tilt, RTS, bevel=0.03)
        kept.append((x, w))
        x += w
    # 회로 홈(g1.3.128): 블록마다 따로 새긴 'ㅜ' 무늬는 위에서 보면 흩어진 흰 기호로 읽혔다(첫 캡처) → 석축을 가로지르는
    # 이어진 홈 한 줄(도관처럼 벽 전체를 흐름, 깨진 블록에서 끊김) + 드문 세로 가지. 살아 있는 구간은 일부만
    zc = z0 + bh * 0.62
    live_run = rng.random() < intact * 0.7
    for (bx, bw) in kept:
        if rng.random() < 0.25:
            live_run = rng.random() < intact * 0.7
        m = CIRC if live_run else CDEAD
        R._box_into(bm, Vector((bx + bw / 2, out + 0.01, zc)), (bw + 0.02, 0.04, 0.07), Matrix.Identity(4), m)
        if rng.random() < 0.3:
            xb = bx + bw * rng.uniform(0.3, 0.7)
            R._box_into(bm, Vector((xb, out + 0.01, (zc + z0 + 0.2) / 2)), (0.06, 0.04, zc - z0 - 0.2), Matrix.Identity(4), m)
    # 합금 띠: 석축 위 가장자리 + 아래 굽(깨진 곳에서 끊김)
    for zz in (z1 + 0.06, z0 + 0.12):
        xs = -L / 2
        while xs < L / 2:
            ln = rng.uniform(2.0, 4.5)
            if rng.random() < intact + 0.2:
                R._box_into(bm, Vector((min(xs + ln / 2, L / 2 - ln / 2), out + 0.02, zz)), (ln - 0.1, 0.14, 0.12), Matrix.Identity(4), ALLOY)
            xs += ln + rng.uniform(0.0, 1.2)


def _roots_down(bm, rng: random.Random, top: Vector, length: float, r0: float, seed: float, branches: int = 2) -> None:
    """위에서 아래로 늘어진 뿌리 한 가닥(+ 잔가지): 굽이치며 가늘어짐."""
    pts, rad = [], []
    n = 9
    for i in range(n):
        t = i / (n - 1)
        w = Vector((noise.noise(Vector((seed, t * 2.0, 0.0))), noise.noise(Vector((t * 2.0, seed, 5.0))) * 0.5 + 0.35, 0))
        pts.append(top + Vector((w.x * 0.9 * t, w.y * 0.8 * t, -length * t)))
        rad.append(max(r0 * (1.0 - t) ** 0.8, 0.012))
    R._tube_line(bm, pts, rad, 5, WOOD)
    for b in range(branches):
        k = rng.randint(2, n - 3)
        p = pts[k]
        d = Vector((rng.uniform(-1, 1), rng.uniform(0.2, 1), -rng.uniform(0.6, 1.5))).normalized()
        ln = length * rng.uniform(0.2, 0.4)
        R._tube_line(bm, [p, p + d * ln * 0.5 + Vector((0, 0, -ln * 0.2)), p + d * ln + Vector((0, 0, -ln * 0.4))],
                     [rad[k] * 0.6, rad[k] * 0.35, 0.01], 4, WOOD)


def make_strata(name: str, seed: int, L: float, H: float, ancient: float, intact: float):
    """지층 벽. ancient = 고대 띠 높이(m, 0이면 없음)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    D = 5.0
    z = -1.0
    if ancient > 0:
        _ancient_band(bm, rng, L, 0.0, ancient, 0.0, intact, seed)
        _jag_band(bm, rng, L, D, -1.0, ancient + 0.05, -0.75, 0.15, ROCK, seed * 1.3)   # 석축 뒤를 채운 바위(빠진 자리에서 보임)
        z = ancient
    layers = [  # (두께, 앞으로 튀어나옴, 거칠기, 재질)
        (rng.uniform(2.8, 4.2), rng.uniform(-0.1, 0.25), 0.55, ROCK),
        (rng.uniform(1.6, 2.4), rng.uniform(0.1, 0.4), 0.35, BLOCK),     # 무너진 나라들의 깨진 돌·벽돌 층
        (rng.uniform(1.2, 2.0), rng.uniform(-0.3, 0.1), 0.6, ROCK),
    ]
    for th, o, rough, m in layers:
        _jag_band(bm, rng, L, D, z, z + th, o, rough, m, seed + z * 3.1)
        if m == BLOCK:   # 층 안에 박힌 다듬은 돌·벽돌 조각(앞으로 삐져나옴) — 묻힌 마을의 벽
            for _ in range(int(L * 1.6)):
                at = Vector((rng.uniform(-L / 2 + 0.4, L / 2 - 0.4), o + rng.uniform(0.1, 0.35), rng.uniform(z + 0.2, z + th - 0.2)))
                R._block(bm, rng, at, Vector((rng.uniform(0.35, 0.8), rng.uniform(0.25, 0.45), rng.uniform(0.18, 0.35))),
                         Matrix.Rotation(rng.uniform(-0.25, 0.25), 4, "Y"))
            for f in bm.faces[-200:]:
                if f.material_index == 0 and f.calc_center_median().y > o - 0.1:
                    f.material_index = STONE
        z += th
    top = max(H, z + 1.5)
    _jag_band(bm, rng, L, D, z, top, rng.uniform(-0.6, -0.2), 0.8, DIRT, seed + 9.9, top_jag=1.8)   # 흙(뿌리가 내려옴)
    # 흙 층에서 늘어진 뿌리
    for _ in range(rng.randint(4, 7)):
        x = rng.uniform(-L / 2 + 0.8, L / 2 - 0.8)
        _roots_down(bm, rng, Vector((x, 0.1, rng.uniform(z, top - 0.5))), rng.uniform(2.5, 6.0), rng.uniform(0.05, 0.12),
                    seed + x * 7.7, rng.randint(1, 3))
    # 밑동에 무너져 내린 돌·흙
    for _ in range(int(L * 0.9)):
        at = Vector((rng.uniform(-L / 2, L / 2), rng.uniform(0.2, 1.4), rng.uniform(-0.05, 0.25)))
        R._rock(bm, rng, at, Vector((rng.uniform(0.3, 0.9), rng.uniform(0.3, 0.8), rng.uniform(0.2, 0.5))),
                Matrix.Rotation(rng.uniform(0, 6.28), 4, "Z"))
    for f in bm.faces:
        if f.material_index == 0 and f.calc_center_median().z < 0.6 and f.calc_center_median().y > 0.15:
            f.material_index = BLOCK
    o = _obj(name, bm, mirror_y=True)
    return o


def make_great_conduit(seed: int):
    """고대 도관: x축 길이 9m, 반지름 0.8m. 돌 껍질 마디 8개 + 마디마다 합금 고리 + 등줄기 금빛 홈. +x 끝은 부러져 속이 드러남."""
    rng = random.Random(seed)
    bm = bmesh.new()
    L, r = 9.0, 0.8
    seg = 8
    sides = 14
    for i in range(seg):
        x0 = -L / 2 + L * i / seg
        x1 = x0 + L / seg - 0.05
        broken = i == seg - 1
        rings = []
        for x in (x0, x1):
            ring = []
            for k in range(sides):
                a = math.tau * k / sides
                rr = r * (1.0 + 0.03 * noise.noise(Vector((x, k, seed))))
                if broken and x == x1:
                    rr *= 1.0 if (k % 3) else 0.92
                    dx = rng.uniform(-0.6, 0.0) if math.sin(a) < 0.3 else rng.uniform(-0.2, 0.15)
                else:
                    dx = 0.0
                ring.append(bm.verts.new((x + dx, math.cos(a) * rr, math.sin(a) * rr + r)))
            rings.append(ring)
        for k in range(sides):
            f = bm.faces.new((rings[0][k], rings[0][(k + 1) % sides], rings[1][(k + 1) % sides], rings[1][k]))
            f.material_index = RTS
        f = bm.faces.new(list(reversed(rings[0])))
        f.material_index = RTS
        f = bm.faces.new(rings[1])
        f.material_index = CIRC if broken else RTS    # 부러진 끝 = 속의 빛나는 심
        # 합금 고리
        cx = x0 + 0.04
        R._tube_line(bm, [Vector((cx - 0.09, 0, r)), Vector((cx + 0.09, 0, r))], [r * 1.07, r * 1.07], sides, ALLOY)
        # 등줄기 홈(위·앞 두 줄): 마디마다 이어짐, 몇 마디는 꺼짐
        live = rng.random() < 0.7
        for a in (math.pi * 0.5, math.pi * 0.12):
            p = Vector(((x0 + x1) / 2, math.cos(a) * r * 1.005, math.sin(a) * r * 1.005 + r))
            rot = Matrix.Rotation(a - math.pi / 2, 4, "X")
            R._box_into(bm, p, ((x1 - x0) * 0.86, 0.1, 0.03), rot, CIRC if live else CDEAD)
    # 받침: 땅에 박힌 검은 쐐기 받침 둘
    for x in (-L * 0.3, L * 0.18):
        R._box_into(bm, Vector((x, 0, 0.35)), (0.9, r * 1.9, 0.7), Matrix.Identity(4), RTS, bevel=0.06)
        R._box_into(bm, Vector((x, 0, 0.72)), (0.95, r * 2.0, 0.06), Matrix.Identity(4), ALLOY)
    # 부러진 끝 밑에 떨어진 조각
    for _ in range(5):
        R._block(bm, rng, Vector((L / 2 + rng.uniform(0.2, 1.6), rng.uniform(-0.9, 0.9), 0.15)),
                 Vector((rng.uniform(0.3, 0.6), rng.uniform(0.2, 0.4), rng.uniform(0.15, 0.3))), Matrix.Rotation(rng.uniform(0, 6), 4, "Z"))
    for f in bm.faces[-60:]:
        if f.material_index == 0:
            f.material_index = RTS
    return _obj("great_conduit", bm)


def make_scaffold(seed: int):
    """고대 벽(-y 쪽)에 덧댄 나무 발판: 폭 4.4m · 깊이 2.2m, 판자 두 층(1.9m · 3.8m), 기둥 넷 + 벽에 박은 쇠 걸쇠,
    앞 난간, 아래층 → 위층 밧줄 사다리, 위층 끝에 매단 등. 걷는 곳이 아니라 꾸밈(밑은 지나갈 수 없게 게임이 막는다)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    W, Dp = 4.4, 2.2
    I = Matrix.Identity(4)
    for lv, zf in enumerate((1.9, 3.8)):
        x = -W / 2
        while x < W / 2 - 0.05:
            pw = rng.uniform(0.22, 0.3)
            if rng.random() < 0.08:
                x += pw
                continue   # 빠진 판자
            R._box_into(bm, Vector((x + pw / 2, -Dp / 2 + rng.uniform(-0.05, 0.05), zf)), (pw - 0.02, Dp + rng.uniform(-0.1, 0.15), 0.06),
                        Matrix.Rotation(rng.uniform(-0.02, 0.02), 4, "Y"), PLANK)
            x += pw
        for yb in (-0.15, -Dp + 0.15):   # 장선
            R._box_into(bm, Vector((0, yb, zf - 0.1)), (W, 0.12, 0.14), I, WOOD)
        # 앞 난간(위층만 전체, 아래층은 반)
        rail_w = W if lv == 1 else W * 0.5
        R._box_into(bm, Vector((W / 2 - rail_w / 2, -0.06, zf + 0.95)), (rail_w, 0.08, 0.08), I, WOOD)
        for k in range(4 if lv == 1 else 2):
            R._box_into(bm, Vector((W / 2 - 0.1 - k * (rail_w - 0.2) / max(1, (3 if lv == 1 else 1)), -0.06, zf + 0.5)), (0.08, 0.08, 0.95), I, WOOD)
    # 기둥(앞 둘은 땅부터, 뒤 둘은 벽에 붙어 쇠 걸쇠)
    for xp in (-W / 2 + 0.15, W / 2 - 0.15):
        R._box_into(bm, Vector((xp, -0.12, 2.05)), (0.16, 0.16, 4.1), Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "X"), WOOD)
        R._box_into(bm, Vector((xp, -Dp + 0.12, 2.05)), (0.15, 0.15, 4.1), I, WOOD)
        for zf in (1.6, 3.5):
            R._box_into(bm, Vector((xp, -Dp - 0.02, zf)), (0.24, 0.1, 0.2), I, IRON)
        # 버팀대(엇대)
        R._rod(bm, Vector((xp, -0.12, 0.2)), Vector((xp, -Dp + 0.12, 1.8)), 0.09, WOOD)
    # 밧줄 사다리(아래층 앞 → 위층)
    lx = W / 2 - 0.9
    for side in (-0.22, 0.22):
        R._rod(bm, Vector((lx + side, -0.02, 1.95)), Vector((lx + side + 0.05, 0.05, 3.85)), 0.03, ROPE)
    for k in range(6):
        z = 2.2 + k * 0.29
        R._box_into(bm, Vector((lx + 0.02, 0.0, z)), (0.5, 0.05, 0.04), I, WOOD)
    # 땅에 놓인 짐·밧줄 사리
    R._tube_line(bm, [Vector((-1.2, -0.6, 0.08)), Vector((-0.9, -0.3, 0.1)), Vector((-1.3, -0.1, 0.08))], [0.08, 0.09, 0.08], 6, ROPE)
    R._box_into(bm, Vector((0.6, -0.7, 0.25)), (0.6, 0.45, 0.5), Matrix.Rotation(0.3, 4, "Z"), PLANK, bevel=0.02)
    # 매단 등(빛은 게임이 둔다)
    R._rod(bm, Vector((-W / 2 + 0.3, -0.06, 4.75)), Vector((-W / 2 + 0.3, 0.25, 4.75)), 0.04, IRON)
    R._box_into(bm, Vector((-W / 2 + 0.3, 0.3, 4.45)), (0.18, 0.18, 0.28), I, IRON)
    return _obj("scaffold", bm, mirror_y=True)


def make_hang_roots(seed: int):
    """벽 위·천장에서 내려온 지상 나무뿌리 다발(높이 7m, 위가 z = 7). 굵은 줄기 셋 + 가는 뿌리 여럿, 끝은 땅 위 0.5~2.5m."""
    rng = random.Random(seed)
    bm = bmesh.new()
    for i in range(rng.randint(9, 13)):
        x = rng.uniform(-1.6, 1.6)
        y = rng.uniform(-0.8, 0.8)
        thick = i < 3
        ln = rng.uniform(4.8, 6.5) if thick else rng.uniform(2.5, 5.5)
        _roots_down(bm, rng, Vector((x, y, 7.0)), ln, rng.uniform(0.14, 0.22) if thick else rng.uniform(0.035, 0.08),
                    seed + i * 3.3, rng.randint(2, 4) if thick else rng.randint(0, 2))
    # 위 흙 덩이(뿌리가 나오는 곳)
    for _ in range(4):
        R._rock(bm, rng, Vector((rng.uniform(-1.4, 1.4), rng.uniform(-0.6, 0.6), 7.1)),
                Vector((rng.uniform(1.0, 1.8), rng.uniform(0.8, 1.4), rng.uniform(0.4, 0.7))), Matrix.Rotation(rng.uniform(0, 6), 4, "Z"))
    for f in bm.faces:
        if f.material_index == 0:
            f.material_index = DIRT
    return _obj("hang_roots", bm)


def make_sunken_house(seed: int):
    """통째로 내려앉아 기운 집(6 × 4.6m): 1m쯤 묻히고 12° 기울었다. 돌 밑단 + 기둥·판자 벽 + 반쯤 남은 판자 지붕,
    문 자리는 비고 창 하나. 지붕 위에 흙과 무너진 돌이 쌓였다(위에서 함께 떨어져 내림)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    W, D, Hw = 6.0, 4.6, 2.6
    I = Matrix.Identity(4)
    # 밑단 돌
    for (cx, cy, sx, sy) in ((0, -D / 2, W, 0.5), (0, D / 2, W, 0.5), (-W / 2, 0, 0.5, D), (W / 2, 0, 0.5, D)):
        R._box_into(bm, Vector((cx, cy, 0.4)), (sx, sy, 0.9), I, STONE, bevel=0.05)
    # 판자 벽(앞 -y 벽에 문, 오른쪽 벽에 창)
    for (cx, cy, sx, sy, door) in ((0, -D / 2, W, 0.16, True), (0, D / 2, W, 0.16, False), (-W / 2, 0, 0.16, D, False), (W / 2, 0, 0.16, D, False)):
        n = int((sx if sx > 1 else sy) / 0.32)
        for k in range(n):
            t = -0.5 + (k + 0.5) / n
            px = cx + (t * sx if sx > 1 else 0)
            py = cy + (t * sy if sy > 1 else 0)
            if door and abs(px) < 0.6:
                continue
            h = Hw + rng.uniform(-0.15, 0.1) - (0.9 if rng.random() < 0.12 else 0)
            R._box_into(bm, Vector((px, py, 0.85 + h / 2)), (0.3 if sx > 1 else 0.16, 0.16 if sx > 1 else 0.3, h), I, PLANK)
    for (x, y) in ((-W / 2, -D / 2), (W / 2, -D / 2), (-W / 2, D / 2), (W / 2, D / 2), (0.7, -D / 2), (-0.7, -D / 2)):
        R._box_into(bm, Vector((x, y, 0.85 + Hw / 2)), (0.22, 0.22, Hw + 0.2), I, WOOD)
    R._box_into(bm, Vector((0, -D / 2, 0.85 + 2.05)), (1.6, 0.24, 0.2), I, WOOD)   # 문 상인방
    # 지붕(박공): 뒤쪽 반만 남고 앞쪽은 무너져 서까래만
    ridge = 0.85 + Hw + 1.6
    for side in (-1, 1):
        for k in range(9):
            x = -W / 2 - 0.3 + k * (W + 0.6) / 8
            a = Vector((x, 0, ridge))
            b = Vector((x, side * (D / 2 + 0.4), 0.85 + Hw - 0.1))
            R._rod(bm, a, b, 0.12, WOOD)
        if side > 0:
            n = 14
            for k in range(n):
                x = -W / 2 - 0.3 + (k + 0.5) * (W + 0.6) / n
                if rng.random() < 0.15:
                    continue
                mid = Vector((x, side * (D / 4 + 0.2), (ridge + 0.85 + Hw - 0.1) / 2 + 0.08))
                slope = math.atan2(1.6 + 0.1, D / 2 + 0.4)
                R._box_into(bm, mid, ((W + 0.6) / n - 0.03, D / 2 + 0.6, 0.06), Matrix.Rotation(slope, 4, "X"), ROOF)
    # 지붕 위 흙·돌
    for _ in range(7):
        R._rock(bm, rng, Vector((rng.uniform(-2.5, 2.5), rng.uniform(0.5, 2.0), ridge - 0.5)),
                Vector((rng.uniform(0.5, 1.2), rng.uniform(0.4, 1.0), rng.uniform(0.25, 0.5))), Matrix.Rotation(rng.uniform(0, 6), 4, "Z"))
    for f in bm.faces[-120:]:
        if f.material_index == 0:
            f.material_index = DIRT
    # 기울이고 묻기
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0, -1.0)) @ Matrix.Rotation(0.21, 4, "Y") @ Matrix.Rotation(-0.08, 4, "X"),
                        verts=bm.verts[:])
    # 둘레 흙 둔덕(묻힌 자리)
    for _ in range(10):
        a = rng.uniform(0, math.tau)
        R._rock(bm, rng, Vector((math.cos(a) * 3.4, math.sin(a) * 2.7, 0.05)),
                Vector((rng.uniform(1.0, 2.0), rng.uniform(0.8, 1.4), rng.uniform(0.3, 0.6))), Matrix.Rotation(a, 4, "Z"))
    for f in bm.faces[-140:]:
        if f.material_index == 0:
            f.material_index = DIRT
    # 땅 밑으로 내려간 부분 자르기
    geom = [v for v in bm.verts if v.co.z < -0.4]
    o = _obj("sunken_house", bm)
    return o


def make_cave_pool(seed: int):
    """지하 샘(시안 c04 결정 동굴 · g02 지하 호수): 지름 약 13m 물(검은 거울 셰이더, 청록 빛 웅덩이는 게임이 밑에 깐다),
    둘레 바위 턱과 물가 돌, 물에서 솟은 석순, 가장자리 청록 결정 무리. 걷는 곳이 아니다(게임이 막는다)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    n = 28
    ring = []
    for k in range(n):
        a = math.tau * k / n
        rr = 6.2 * (1.0 + 0.16 * math.sin(3 * a + 1.3) + 0.08 * math.sin(5 * a + 0.4))
        ring.append(Vector((math.cos(a) * rr * 1.15, math.sin(a) * rr * 0.9, 0.0)))
    c = bm.verts.new((0, 0, 0.04))
    vs = [bm.verts.new((p.x, p.y, 0.04)) for p in ring]
    for k in range(n):
        f = bm.faces.new((c, vs[k], vs[(k + 1) % n]))
        f.material_index = WATERG
    # 물가 바위 턱(물보다 높게, 안쪽으로 살짝 덮음)
    for k in range(n):
        if rng.random() < 0.85:
            p = ring[k] * rng.uniform(0.98, 1.08)
            R._rock(bm, rng, Vector((p.x, p.y, 0.05)), Vector((rng.uniform(0.9, 1.8), rng.uniform(0.7, 1.4), rng.uniform(0.3, 0.7))),
                    Matrix.Rotation(rng.uniform(0, 6.28), 4, "Z"))
    # 물에서 솟은 석순(뒤쪽에 키 큰 것)
    for _ in range(6):
        a = rng.uniform(math.pi * 0.9, math.pi * 1.9)
        d = rng.uniform(2.0, 5.0)
        base = Vector((math.cos(a) * d, math.sin(a) * d * 0.8, 0.0))
        h = rng.uniform(1.0, 3.6)
        R._tube_line(bm, [base, base + Vector((rng.uniform(-0.1, 0.1), 0, h * 0.5)), base + Vector((rng.uniform(-0.2, 0.2), 0, h))],
                     [rng.uniform(0.35, 0.6), rng.uniform(0.2, 0.3), 0.02], 7, ROCK)
    # 결정 무리(물가)
    for _ in range(4):
        a = rng.uniform(0, math.tau)
        base = ring[int(a / math.tau * n) % n] * 0.95
        for _ in range(rng.randint(3, 6)):
            d = Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), 1.0)).normalized()
            ln = rng.uniform(0.6, 1.8)
            p0 = Vector((base.x + rng.uniform(-0.4, 0.4), base.y + rng.uniform(-0.4, 0.4), 0.0))
            R._tube_line(bm, [p0, p0 + d * ln * 0.85, p0 + d * ln], [rng.uniform(0.1, 0.2), rng.uniform(0.09, 0.18), 0.01], 6, CRYS)
    for f in bm.faces:
        if f.material_index == DIRT:
            f.material_index = ROCK
    return _obj("cave_pool", bm)


def make_big_shroom(name: str, seed: int, n: int):
    """큰 빛 버섯 무리(시안 g01 버섯 숲): 키 1.5~4m 버섯 n개 — 굽은 줄기 + 넓은 갓(아랫면 주름이 빛남, glow_cap 셰이더)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    for i in range(n):
        big = i == 0
        h = rng.uniform(3.0, 4.2) if big else rng.uniform(1.2, 2.6)
        rc = h * rng.uniform(0.42, 0.55)
        base = Vector((rng.uniform(-1.5, 1.5), rng.uniform(-1.5, 1.5), 0.0)) if not big else Vector((0, 0, 0))
        lean = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.0)) * h
        pts = [base + lean * (t * t) + Vector((0, 0, h * t)) for t in (0.0, 0.35, 0.7, 1.0)]
        rs = h * 0.07
        R._tube_line(bm, pts, [rs * 1.5, rs, rs * 0.9, rs * 0.85], 8, STEM)
        top = pts[-1]
        # 갓: 위가 둥근 접시(18각 × 4단) + 아랫면
        rings = []
        for k, (fr, fz) in enumerate(((0.0, 0.42), (0.45, 0.36), (0.8, 0.2), (1.0, 0.0), (0.92, -0.08))):
            ring = []
            for j in range(18):
                a = math.tau * j / 18
                wob = 1.0 + 0.05 * math.sin(a * 3 + i)
                ring.append(bm.verts.new(top + Vector((math.cos(a) * rc * fr * wob, math.sin(a) * rc * fr * wob, fz * rc * 0.6))))
            rings.append(ring)
        for r0, r1 in zip(rings, rings[1:]):
            for j in range(18):
                f = bm.faces.new((r0[j], r0[(j + 1) % 18], r1[(j + 1) % 18], r1[j]))
                f.material_index = CAPB
        f = bm.faces.new(list(reversed(rings[-1])))
        f.material_index = CAPB
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _obj(name, bm)


def makers(ruins_kit, runetech_kit) -> dict:
    global R, RT
    R = ruins_kit
    RT = runetech_kit
    for name, (col, metal, rough) in runetech_kit.MATS.items():
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (*col, 1.0), metal, rough)
    for nm, col in (("water_glow", (0.02, 0.05, 0.05)), ("shroom_cap_big", (0.1, 0.15, 0.16))):
        if nm not in R.M:
            R.M[nm] = R._flat_mat(nm, (*col, 1.0), 0.0, 0.5)
    if "cliff_stone" not in R.M:
        R.M["cliff_stone"] = R._flat_mat("cliff_stone", (0.3, 0.31, 0.31, 1.0), 0.0, 0.92)
    return {
        "strata_wall_a": lambda: make_strata("strata_wall_a", 2101, 10.0, 11.5, 1.5, 0.55),
        "strata_wall_b": lambda: make_strata("strata_wall_b", 2102, 10.0, 12.5, 3.2, 0.85),
        "strata_wall_c": lambda: make_strata("strata_wall_c", 2103, 10.0, 11.0, 0.0, 1.0),
        "great_conduit": lambda: make_great_conduit(2104),
        "scaffold": lambda: make_scaffold(2105),
        "hang_roots": lambda: make_hang_roots(2106),
        "sunken_house": lambda: make_sunken_house(2107),
        "cave_pool": lambda: make_cave_pool(2108),
        "big_shroom_a": lambda: make_big_shroom("big_shroom_a", 2109, 5),
        "big_shroom_b": lambda: make_big_shroom("big_shroom_b", 2110, 3),
    }
