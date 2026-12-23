"""이름이 한눈에 보이게 하는 들판의 상징물(12-22 성훈 님 「이름과 맵배경이 너무 안 어울리는걸?」) — ruins_kit.py가 불러 makers()에 더한다.
  ld_wheel(물레방아: 멈춘 큰 물바퀴와 마른 물길 돌벽) · ld_nets(나루: 그물 걸이) · ld_boat(나루: 받침 위에 엎어 둔 강배) ·
  ld_sheaves(밭: 세워 묶은 곡식 단) · ld_scare(밭: 새를 쫓는 헌 옷) · ld_ladder(과수원: 세 발 사다리와 광주리) ·
  ld_barricade(방책: 문짝·밥상·수레바퀴로 막은 자리) · ld_beacon(봉화 터: 타다 만 장작을 얹은 봉화대) ·
  ld_fruit_a·b(과수원: 가지를 쳐 기른 낮고 둥근 과일나무) · ld_char(불 놓은 밭: 검게 탄 그루).
좌표: Blender Z 위, 바닥 가운데 원점, 앞 = -y(게임 +z)."""
from __future__ import annotations

import math
import random

import bmesh
from mathutils import Matrix, Vector

R = C = K2 = None
V = Vector


def _box(bm, c, s, mat, a=0.0, bevel=0.0, axis="Z"): C._box(bm, c, s, Matrix.Rotation(a, 4, axis), mat, bevel)


def _tube(bm, prof, mat, n=16, at=(0, 0)):
    K2._loft(bm, [[V((math.cos(math.tau * k / n) * r + at[0], math.sin(math.tau * k / n) * r + at[1], z)) for k in range(n)] for z, r in prof], mat, True, True)


def _bar(bm, p, q, t, mat): R._rod(bm, V(p), V(q), t, mat)


def make_wheel(seed):
    """물바퀴 지름 6.4m: 합금 테 둘 사이에 나무 물받이 스물, 넷은 빠졌다. 아래 사분의 일은 마른 물길에 묻혀 있다."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, AL, ST, IR = range(4)
    cz, r, n = 2.35, 3.2, 20
    at = lambda k, rr, y: V((math.cos(math.tau * k / n) * rr, y, cz + math.sin(math.tau * k / n) * rr))
    for y in (-0.5, 0.5):
        for k in range(n):
            if y > 0 and k == 3: continue                       # 뒤쪽 테 한 토막이 떨어져 나갔다
            for rr, t in ((r, 0.16), (r - 0.62, 0.09)): _bar(bm, at(k, rr, y), at(k + 1, rr, y), t, AL)
        for k in range(0, n, 4):
            _bar(bm, at(k, 0.2, y), at(k, r - 0.05, y), 0.13, WD)
    for k in range(n):                                          # 물받이 널
        if k in (3, 4, 9, 14): continue
        a = math.tau * k / n
        m = (at(k, r - 0.3, 0))
        C._box(bm, m, (0.66, 0.98, 0.05), Matrix.Rotation(-a + rng.uniform(-0.05, 0.05), 4, "Y"), WD, 0.01)
    _bar(bm, (0, -1.5, cz), (0, 1.5, cz), 0.34, WD)
    for y in (-0.62, 0.62): _bar(bm, (0, y, cz), (0, y * 1.12, cz), 0.6, IR)
    for s in (-1, 1):                                           # 굴대를 받치는 돌 기둥과 물길 돌벽
        for j in range(5): _box(bm, (rng.uniform(-0.04, 0.04), s * 1.3, 0.24 + j * 0.45), (1.25 - 0.08 * j, 0.62, 0.43), ST, rng.uniform(-0.04, 0.04), 0.03)
        x = -4.6
        while x < 4.4:
            w = rng.uniform(0.7, 1.15)
            if abs(x + w / 2) > 0.75:
                h = rng.uniform(0.42, 0.62)
                _box(bm, (x + w / 2, s * 1.05, h / 2), (w - 0.04, 0.5, h), ST, rng.uniform(-0.05, 0.05), 0.03)
            x += w
    for i in range(3):                                          # 물을 흘려 보내던 널 홈통(기울어 떨어짐)
        _box(bm, (3.1 + 0.9 * i, 0.0, 3.3 + 0.12 * i), (1.0, 0.9, 0.06), WD, 0.13, 0, "Y")
    for y in (-0.45, 0.45): _bar(bm, (2.6, y, 3.35), (5.4, y, 3.7), 0.12, WD)
    for y in (-0.55, 0.55): _bar(bm, (5.1, y, 0), (5.1, y * 0.9, 3.7), 0.18, WD)
    _bar(bm, (3.0, -0.6, 0), (3.2, -0.5, 3.35), 0.16, WD)
    return C._finish("ld_wheel", bm, ["ruin_wood", "alloy_plate", "ring_stone", "iron_dark"], 0.7)


def make_nets(seed):
    """그물 걸이(4.4m): 말뚝 셋에 가로대, 해진 그물 두 폭이 처져 있고 추가 달렸다."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, RP, ST = range(3)
    for x in (-2.1, 0.0, 2.1): _bar(bm, (x, 0, 0), (x + rng.uniform(-0.1, 0.1), 0, 2.15), 0.13, WD)
    _bar(bm, (-2.35, 0, 2.08), (2.4, 0, 2.02), 0.1, WD)
    for x0, x1, low in ((-2.0, -0.15, 0.35), (0.2, 2.0, 0.75)):
        nx, nz = 9, 8
        P = lambda i, j: V((x0 + (x1 - x0) * i / nx, 0.16 * math.sin(j * 0.55) + 0.05 * math.sin(i * 1.7), 2.04 - (2.04 - low) * j / nz * (1 - 0.25 * math.sin(math.pi * i / nx))))
        for i in range(nx + 1):
            for j in range(nz):
                if rng.random() < 0.9: R._rod(bm, P(i, j), P(min(nx, i + (1 if j % 2 else 0)), j + 1), 0.018, RP)
                if i > 0 and rng.random() < 0.85: R._rod(bm, P(i, j), P(i - 1, j + 1), 0.018, RP)
        for i in range(0, nx + 1, 2): _box(bm, P(i, nz), (0.1, 0.08, 0.12), ST, 0.3)
    return C._finish("ld_nets", bm, ["ruin_wood", "tent_rope", "ring_stone"], 0.7)


def make_boat(seed):
    """받침 둘 위에 엎어 둔 강배(4.6m): 옆 널 한 장이 빠지고 노가 기대어 있다."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, RP, AL = range(3)
    L = 4.6
    def rib(t, k, lift=0.0):
        w = 0.78 * math.sin(math.pi * min(1, max(0, 0.06 + t * 0.88))) ** 0.55
        a = math.pi * k
        return V((-L / 2 + L * t, math.cos(a) * (w + lift), 0.55 + math.sin(a) * (0.66 * (0.45 + 0.55 * w / 0.78) + lift)))
    N, M = 14, 10
    for j in range(M):
        for i in range(N):
            if j == 2 and 4 < i < 9: continue
            q = [rib(i / N, j / M), rib((i + 1) / N, j / M), rib((i + 1) / N, (j + 1.12) / M, 0.02), rib(i / N, (j + 1.12) / M, 0.02)]
            f = bm.faces.new([bm.verts.new(p) for p in q]); f.material_index = WD
            f2 = bm.faces.new([bm.verts.new(p - V((0, 0, 0.03))) for p in reversed(q)]); f2.material_index = WD
            f.tag = f2.tag = True
    for t in range(N): _bar(bm, rib(t / N, 0.5, 0.05), rib((t + 1) / N, 0.5, 0.05), 0.1, AL)   # 합금 용골
    for t in (0.18, 0.5, 0.82):
        for j in range(6): _bar(bm, rib(t, j / 6, -0.05), rib(t, (j + 1) / 6, -0.05), 0.07, WD)
    for x in (-1.2, 1.2):
        _bar(bm, (x, -0.95, 0.5), (x, 0.95, 0.5), 0.13, WD)
        for y in (-0.8, 0.8): _bar(bm, (x - 0.2, y * 1.15, 0), (x, y, 0.5), 0.09, WD), _bar(bm, (x + 0.2, y * 1.15, 0), (x, y, 0.5), 0.09, WD)
    _bar(bm, (-0.6, -1.35, 0.02), (1.7, -0.75, 1.1), 0.06, WD); _box(bm, (-0.85, -1.42, 0.05), (0.6, 0.2, 0.04), WD, 0.25)
    return C._finish("ld_boat", bm, ["ruin_wood", "tent_rope", "alloy_plate"], 0.7)


def make_sheaves(seed):
    """세워 묶은 곡식 단 다섯(폭 2.6m): 단마다 허리를 끈으로 묶고 이삭이 위로 벌어진다."""
    rng = random.Random(seed); bm = bmesh.new()
    ST, RP = range(2)
    for x, y, s, lean in ((0, 0, 1.0, 0.0), (0.8, 0.25, 0.92, 0.12), (-0.75, 0.3, 0.95, -0.13), (0.3, -0.75, 0.88, 0.05), (-0.95, -0.6, 0.8, -0.55)):
        for k in range(34):
            a, rr = rng.uniform(0, math.tau), math.sqrt(rng.random())
            f = V((x + math.cos(a) * 0.34 * rr * s, y + math.sin(a) * 0.34 * rr * s, 0))
            m = V((x + lean * 0.6 + math.cos(a) * 0.15 * rr * s, y + math.sin(a) * 0.15 * rr * s, 0.72 * s))
            t = V((x + lean * 1.25 + math.cos(a) * 0.46 * rr * s, y + math.sin(a) * 0.46 * rr * s, rng.uniform(1.2, 1.5) * s))
            R._rod(bm, f, m, 0.035, ST); R._rod(bm, m, t, 0.03, ST); R._rod(bm, t, t + (t - m).normalized() * 0.16, 0.06, ST)
        c = V((x + lean * 0.6, y, 0.72 * s))
        for k in range(8):
            p, q = [c + V((math.cos(math.tau * j / 8) * 0.18 * s, math.sin(math.tau * j / 8) * 0.18 * s, 0)) for j in (k, k + 1)]
            R._rod(bm, p, q, 0.05, RP)
    return C._finish("ld_sheaves", bm, ["hide", "tent_rope"], 0.7)


def make_scare(seed):
    """새를 쫓는 헌 옷(2.1m): 십자 말뚝에 걸친 해진 겉옷, 머리 자리에 꺼진 등을 매달았다."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, CL, IR, GL, RP = range(5)
    _bar(bm, (0, 0, 0), (0.06, 0, 1.95), 0.09, WD); _bar(bm, (-0.85, 0, 1.42), (0.88, 0.04, 1.5), 0.07, WD)
    for s in (-1, 1):
        for side in (-1, 1):                                    # 소매와 몸 앞뒤 폭
            q = [V((0, side * 0.1, 1.58)), V((s * 0.8, side * 0.05, 1.5)), V((s * 0.84, side * 0.06, 1.12 + rng.uniform(-0.08, 0.08))), V((s * 0.3, side * 0.14, 1.2))]
            f = bm.faces.new([bm.verts.new(p) for p in q]); f.material_index = CL; f.tag = True
            cols = 5
            for i in range(cols):
                x0, x1 = s * 0.36 * i / cols, s * 0.36 * (i + 1) / cols
                lo = [0.35 + rng.uniform(-0.14, 0.2) for _ in range(2)]
                f = bm.faces.new([bm.verts.new(p) for p in (V((x0, side * 0.12, 1.56)), V((x1, side * 0.12, 1.54)), V((x1 * 1.25, side * 0.17, lo[1])), V((x0 * 1.25, side * 0.17, lo[0])))])
                f.material_index = CL; f.tag = True
    for z in (1.0, 1.04): _box(bm, (0.02, 0, z), (0.74, 0.32, 0.03), RP)
    C._lantern(bm, V((0.04, 0, 1.72)), IR, GL, 1.0)
    return C._finish("ld_scare", bm, ["ruin_wood", "banner_cloth", "iron_dark", "window_glow", "tent_rope"], 0.7)


def make_ladder(seed):
    """과일 따던 세 발 사다리(3.1m)와 광주리 셋."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, RP = range(2)
    for s in (-1, 1): _bar(bm, (s * 0.48, -0.75, 0), (s * 0.1, 0.05, 3.05), 0.08, WD)
    _bar(bm, (0, 1.15, 0), (0, 0.08, 3.0), 0.08, WD)
    for i in range(1, 9):
        t = i / 9.4
        if i != 5: _bar(bm, (-0.52 + 0.4 * t, -0.75 + 0.8 * t, 3.05 * t), (0.52 - 0.4 * t, -0.75 + 0.8 * t, 3.05 * t + rng.uniform(-0.02, 0.02)), 0.055, WD)
    for x, y, tip in ((1.15, -0.5, 0), (-1.1, 0.1, 0), (1.5, 0.35, 1)):
        for j in range(5):
            r0 = 0.24 + 0.035 * j
            for k in range(12):
                a, b = math.tau * k / 12, math.tau * (k + 1) / 12
                P = (lambda an: V((x + math.cos(an) * r0, y + math.sin(an) * r0, 0.05 + j * 0.085))) if not tip else (lambda an: V((x + j * 0.085, y + math.cos(an) * r0, 0.38 + math.sin(an) * r0)))
                R._rod(bm, P(a), P(b), 0.05, RP if (j + k) % 3 else WD)
    return C._finish("ld_ladder", bm, ["ruin_wood", "tent_rope"], 0.7)


def make_fruit(name, seed, leaves):
    """가지를 술잔 꼴로 쳐서 기른 과일나무(높이 3.8m, 폭 4.4m): 낮고 둥근 갓이라 저절로 난 마른 나무와 한눈에 갈린다.
    갓에 마른 잎이 남았고 쪼그라든 열매 몇이 달렸다. 밑동에는 물을 가두던 돌 테."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, LF, FR, ST = range(4)
    tips = []

    def limb(p, d, l, t, n):
        q = p + d * l
        m = p + d * l * 0.5 + V((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), -0.05))
        _bar(bm, p, m, t, WD); _bar(bm, m, q, t * 0.82, WD)
        if n == 0:
            tips.append(q); tips.append(m)
            return
        for k in range(3 if n == 2 else 2):
            a = rng.uniform(0, math.tau)
            side = V((math.cos(a), math.sin(a), rng.uniform(-0.15, 0.5)))
            limb(q, (d * 0.75 + side * 0.72).normalized(), l * rng.uniform(0.62, 0.8), t * 0.62, n - 1)

    lean = rng.uniform(-0.12, 0.12)
    _tube(bm, [(0, 0.3), (0.12, 0.24), (0.55, 0.19), (0.95, 0.2), (1.15, 0.24)], WD, 10)
    n = 5
    for k in range(n):
        a = math.tau * k / n + rng.uniform(-0.2, 0.2)
        limb(V((0, 0, 1.0)), V((math.cos(a) + lean, math.sin(a), 0.72)).normalized(), rng.uniform(0.95, 1.15), 0.2, 2)
    for _ in range(leaves):                                     # 마른 잎: 가지 끝 둘레에 뭉쳐 달린다
        c = rng.choice(tips) + V((rng.gauss(0, 0.2), rng.gauss(0, 0.2), rng.gauss(-0.02, 0.15)))
        u = V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.5, 0.3))).normalized()
        w = u.cross(V((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 1))).normalized()
        l, h = rng.uniform(0.13, 0.21), rng.uniform(0.04, 0.065)
        f = bm.faces.new([bm.verts.new(q) for q in (c, c + u * l * 0.5 + w * h, c + u * l, c + u * l * 0.5 - w * h)])
        f.material_index = LF; f.tag = True
    for _ in range(16):
        c = rng.choice(tips) + V((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), -0.14))
        _tube(bm, [(c.z - 0.07, 0.02), (c.z - 0.03, 0.065), (c.z + 0.03, 0.06), (c.z + 0.07, 0.015)], FR, 6, (c.x, c.y))
    for k in range(11):
        if k in (3, 8): continue
        a = math.tau * k / 11
        _box(bm, (math.cos(a) * 0.95, math.sin(a) * 0.95, 0.08), (0.44, 0.24, 0.2), ST, a + math.pi / 2 + rng.uniform(-0.15, 0.15), 0.03)
    return C._finish(name, bm, ["ruin_wood", "hide", "banner_cloth", "ring_stone"], 0.7)


def make_char(name, seed, embers):
    """불탄 그루 한 포기(폭 0.7m): 검게 탄 대가 꺾이고 눕고, 밑동의 재 속에 아직 붉은 데가 한 점."""
    rng = random.Random(seed); bm = bmesh.new()
    BK, RD = range(2)
    for k in range(13):
        a, rr = rng.uniform(0, math.tau), rng.uniform(0.02, 0.24)
        f = V((math.cos(a) * rr, math.sin(a) * rr, 0))
        m = f + V((math.cos(a) * rng.uniform(0.0, 0.1), math.sin(a) * rng.uniform(0.0, 0.1), rng.uniform(0.14, 0.4)))
        _bar(bm, f, m, 0.03, BK)
        if rng.random() < 0.6: _bar(bm, m, m + V((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(-0.16, 0.02))), 0.022, BK)
    for x, y, r, h in ((0.02, 0.0, 0.17, 0.05),): _tube(bm, [(0, r), (h * 0.6, r * 0.7), (h, r * 0.2)], BK, 7, (x, y))
    for _ in range(embers):
        a = rng.uniform(0, math.tau)
        _box(bm, (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.05), (rng.uniform(0.04, 0.09), 0.025, 0.02), RD, a)
    return C._finish(name, bm, ["char_stalk", "cinder"], 0.7)


def make_barricade(seed):
    """길을 막은 방책(5.4m): 뜯어 온 문짝과 밥상을 말뚝에 기대고, 수레바퀴·자루로 틈을 메웠다. 앞에는 깎은 말뚝."""
    rng = random.Random(seed); bm = bmesh.new()
    WD, AL, IR, HD = range(4)
    x = -2.6
    for i, (w, h, mat) in enumerate(((1.0, 1.75, WD), (1.35, 1.2, WD), (0.95, 1.9, AL), (1.2, 1.35, WD), (0.9, 1.6, WD))):   # 문짝·밥상
        cx = x + w / 2; x += w * 0.98
        lean = rng.uniform(0.1, 0.24)
        for b in range(5 if mat == WD else 1):
            bw = w / (5 if mat == WD else 1)
            C._box(bm, V((cx - w / 2 + bw * (b + 0.5), 0.12 + h * 0.5 * lean, h / 2)), (bw - 0.02, 0.07, h + rng.uniform(-0.08, 0.05)), Matrix.Rotation(-lean, 4, "X"), mat, 0.01)
        if mat == WD:
            for z in (0.3, h - 0.3): C._box(bm, V((cx, 0.05 + z * lean, z)), (w - 0.05, 0.05, 0.13), Matrix.Rotation(-lean, 4, "X"), IR if i % 2 else WD, 0.01)
    for px in (-2.4, -1.1, 0.4, 1.7, 2.5): _bar(bm, (px, 0.95, 0), (px + rng.uniform(-0.1, 0.1), 0.3, 1.5), 0.11, WD)
    _bar(bm, (-2.6, 0.45, 1.05), (2.7, 0.42, 1.2), 0.1, WD)
    for cx, cz, rr in ((-1.4, 0.66, 0.66), (1.9, 0.6, 0.6)):       # 수레바퀴
        for k in range(14):
            a, b = math.tau * k / 14, math.tau * (k + 1) / 14
            _bar(bm, (cx + math.cos(a) * rr, -0.18, cz + math.sin(a) * rr), (cx + math.cos(b) * rr, -0.18, cz + math.sin(b) * rr), 0.09, WD)
        for k in range(4): _bar(bm, (cx + math.cos(k * 0.785) * rr, -0.18, cz + math.sin(k * 0.785) * rr), (cx - math.cos(k * 0.785) * rr, -0.18, cz - math.sin(k * 0.785) * rr), 0.05, WD)
    for k in range(9): _tube(bm, [(0.0, 0.16), (0.1, 0.3), (0.22, 0.28), (0.3, 0.12)], HD, 9, (-0.5 + 0.42 * (k % 4) + 0.2 * (k // 4), -0.3 - 0.12 * (k // 4)))
    for i in range(7):                                             # 깎은 말뚝
        px = -2.5 + i * 0.84
        q = V((px + rng.uniform(-0.12, 0.12), -1.5, 1.05))
        _bar(bm, (px, -0.5, 0.05), q, 0.1, WD); _bar(bm, q, q + (q - V((px, -0.5, 0.05))).normalized() * 0.25, 0.05, WD)
    return C._finish("ld_barricade", bm, ["ruin_wood", "alloy_plate", "iron_dark", "hide"], 0.7)


def make_beacon(seed):
    """봉화대(폭 3.4m, 높이 3.2m): 돌 단 위 합금 고리 그릇에 타다 만 장작이 얹혀 있고 재가 흘러내렸다."""
    rng = random.Random(seed); bm = bmesh.new()
    ST, AL, WD, AP, IR = range(5)
    for j, (r, h) in enumerate(((1.65, 0.45), (1.3, 0.45), (0.95, 0.5))):
        z = 0.45 * j
        n = 14 - 2 * j
        for k in range(n):
            K2._ann_slab(bm, 0.3, r + rng.uniform(-0.04, 0.03), math.tau * k / n + 0.015, math.tau * (k + 1) / n - 0.015, z, z + h - 0.02, ST, 0.03, 2)
    for k in range(5):
        a = math.tau * k / 5
        _bar(bm, (math.cos(a) * 0.7, math.sin(a) * 0.7, 1.3), (math.cos(a) * 1.05, math.sin(a) * 1.05, 2.25), 0.12, AL)
    for z, r in ((1.75, 0.92), (2.05, 1.02), (2.28, 1.1)):
        for k in range(20):
            if z > 2.2 and k in (3, 4): continue
            a, b = math.tau * k / 20, math.tau * (k + 1) / 20
            _bar(bm, (math.cos(a) * r, math.sin(a) * r, z), (math.cos(b) * r, math.sin(b) * r, z), 0.1, AL)
    _tube(bm, [(1.4, 0.5), (1.7, 0.86), (1.95, 0.8), (2.15, 0.35)], AP, 14)
    for k in range(13):
        a = math.tau * k / 13 + rng.uniform(-0.2, 0.2)
        b0 = V((math.cos(a) * 0.72, math.sin(a) * 0.72, 1.8)); tip = V((math.cos(a + 2.6) * 0.3, math.sin(a + 2.6) * 0.3, rng.uniform(2.6, 3.2)))
        R._tube_line(bm, [b0, (b0 + tip) / 2, tip], [0.13, 0.12, 0.05], 7, WD)
    _tube(bm, [(0.0, 0.9), (0.12, 0.6), (0.24, 0.1)], AP, 12, (0.9, -1.75)); _tube(bm, [(0.0, 0.7), (0.1, 0.4), (0.17, 0.06)], AP, 12, (-1.3, -1.5))
    for i in range(4): R._tube_line(bm, [V((-1.9 - 0.25 * (i % 2), -0.6 + 0.28 * i, 0.12 + 0.2 * (i % 2))), V((-2.0, 0.8 + 0.1 * i, 0.12 + 0.2 * (i % 2)))], [0.12, 0.11], 7, WD)
    return C._finish("ld_beacon", bm, ["ring_stone", "alloy_plate", "ruin_wood", "ash_pile", "iron_dark"], 0.7)


def makers(ruins_kit, camp_kit, camp_kit2) -> dict:
    global R, C, K2
    R, C, K2 = ruins_kit, camp_kit, camp_kit2
    for name in ("ruin_wood", "alloy_plate", "ring_stone", "iron_dark", "tent_rope", "hide", "banner_cloth", "window_glow", "ash_pile", "char_stalk", "cinder"):
        if name not in R.M:
            R.M[name] = R._flat_mat(name, (0.45, 0.42, 0.38, 1), 0.0, 0.9)
    return {"ld_wheel": lambda: make_wheel(901), "ld_nets": lambda: make_nets(902), "ld_boat": lambda: make_boat(903), "ld_sheaves": lambda: make_sheaves(904),
            "ld_scare": lambda: make_scare(905), "ld_ladder": lambda: make_ladder(906), "ld_barricade": lambda: make_barricade(907), "ld_beacon": lambda: make_beacon(908),
            "ld_char": lambda: make_char("ld_char", 931, 0), "ld_char_b": lambda: make_char("ld_char_b", 937, 4), "ld_fruit_a": lambda: make_fruit("ld_fruit_a", 911, 620), "ld_fruit_b": lambda: make_fruit("ld_fruit_b", 924, 380)}
