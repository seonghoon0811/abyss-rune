"""룬 열두 개를 같은 규칙으로 짓는 도구(폭발은 burst2.py가 만든 것을 그대로 씀).

  /tmp/bpyenv/bin/python -I rune_kit.py <룬 id> <out 앞머리> [N=280] [RES=512] [S=48] [ST=0,1,2,3] [GLB=0]

룬 하나 = 검은 고대 돌 껍질 + 깊게 판 홈 + 속에서 타는 핵. 빛은 홈 바닥과 핵 둘레에서만 난다(테두리 빛 없음).
모양은 거리 채움(SDF)을 칸에 채워 겉면을 뽑는다. 홈은 진짜로 파이고, 깨진 모서리는 잡음 섞인 평면으로 잘라 낸다.
단(ST): 0 꺼진 돌 · 1 핵만 · 2 굵은 홈까지 · 3 가는 새김까지
좌표: x 오른쪽, z 위, 카메라는 -y 쪽. 룬 하나가 반지름 1쯤.
"""
import bpy, bmesh, sys, os, math, time
import numpy as np
from mathutils import Vector, Matrix
from scipy.ndimage import zoom, map_coordinates, label
from skimage.measure import marching_cubes

HERE = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
RID, OUT = args[0], args[1]
kv = dict(a.split('=') for a in args[2:])
N = int(kv.get('N', 280)); RES = int(kv.get('RES', 512)); SAMP = int(kv.get('S', 48))
STAGES = [int(s) for s in kv.get('ST', '0,3').split(',')]
L = 1.3
rng = np.random.default_rng(int(kv.get('SEED', 5)))
ax = np.linspace(-L, L, N, dtype=np.float32)
X, Y, Z = np.meshgrid(ax, ax, ax, indexing='ij')
x2, z2 = np.meshgrid(ax, ax, indexing='ij')          # 홈·판 모양을 그리는 앞면 평면


def noise3(freq, seed):
    """부드러운 잡음 덩이(-1~1)."""
    r = np.random.default_rng(seed)
    n = int(freq) + 4
    v = r.uniform(-1, 1, (n, n, n)).astype(np.float32)
    k = N / (n - 3)
    big = zoom(v, k * 1.0, order=2)
    return big[:N, :N, :N]


N1, N2, N3 = noise3(5, 1), noise3(13, 2), noise3(40, 3)
ROUGH = 0.030 * N1 + 0.016 * N2 + 0.007 * N3


# ---- 평면 그림(x, z)에서 거리 ----
def poly(pts):
    p = np.array(pts, dtype=np.float32); d = np.full(x2.shape, 1e9, np.float32); s = np.ones(x2.shape, np.float32)
    j = len(p) - 1
    for i in range(len(p)):
        e = p[j] - p[i]; wx, wz = x2 - p[i][0], z2 - p[i][1]
        t = np.clip((wx * e[0] + wz * e[1]) / (e @ e), 0, 1)
        bx, bz = wx - e[0] * t, wz - e[1] * t
        d = np.minimum(d, bx * bx + bz * bz)
        c1, c2, c3 = z2 >= p[i][1], z2 < p[j][1], e[0] * wz > e[1] * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(flip, -s, s); j = i
    return s * np.sqrt(d)


def circ(cx, cz, r): return np.hypot(x2 - cx, z2 - cz) - r


def crescent(cx, cz, r, ox, oz, r2): return np.maximum(circ(cx, cz, r), -circ(cx + ox, cz + oz, r2))


def seg2(a, b):
    a, b = np.array(a, np.float32), np.array(b, np.float32); e = b - a
    t = np.clip(((x2 - a[0]) * e[0] + (z2 - a[1]) * e[1]) / (e @ e), 0, 1)
    return np.hypot(x2 - a[0] - e[0] * t, z2 - a[1] - e[1] * t), t


def path2(pts, w0, w1):
    """굵기가 w0 → w1로 변하는 길. 돌려주는 값 = 거리 ÷ 그 자리 반폭."""
    pts = [np.array(p, np.float32) for p in pts]
    ln = [np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])]; tot = sum(ln); acc = 0
    out = np.full(x2.shape, 9.0, np.float32)
    for a, b, l_ in zip(pts, pts[1:], ln):
        d, t = seg2(a, b); w = w0 + (w1 - w0) * (acc + t * l_) / tot; out = np.minimum(out, d / w); acc += l_
    return out


def arc(cx, cz, r, a0, a1, n=28, sq=1.0):
    return [(cx + r * math.cos(a), cz + r * sq * math.sin(a)) for a in np.linspace(math.radians(a0), math.radians(a1), n)]


# ---- 덩어리 ----
def smax(a, b, k):
    h = np.clip(0.5 + 0.5 * (a - b) / k, 0, 1); return b + (a - b) * h + k * h * (1 - h)


def slab(d2, y0, h, bev=0.07):
    """평면 그림을 앞뒤로 세움. y0·h는 숫자거나 (x,z) 그림."""
    y0 = np.asarray(y0, np.float32); h = np.asarray(h, np.float32)
    y0 = y0[:, None, :] if y0.ndim == 2 else y0; h = h[:, None, :] if h.ndim == 2 else h
    return smax(np.broadcast_to(d2[:, None, :], X.shape), np.abs(Y - y0) - h, bev)


def ball(c, r, sq=(1, 1, 1)):
    q = np.sqrt(((X - c[0]) / sq[0]) ** 2 + ((Y - c[1]) / sq[1]) ** 2 + ((Z - c[2]) / sq[2]) ** 2)
    return (q - r) * min(sq)


def ring(c, r, th, nrm, wide=1.0):
    n = np.array(nrm, np.float32); n /= np.linalg.norm(n)
    px, py, pz = X - c[0], Y - c[1], Z - c[2]
    h = px * n[0] + py * n[1] + pz * n[2]
    q = np.sqrt(np.maximum(px * px + py * py + pz * pz - h * h, 0)) - r
    return np.maximum(np.abs(q) - th, np.abs(h) - th * wide)


def plane(n, c, amp=1.0, seed=0):
    """n·p = c 근처의 울퉁불퉁한 깨짐면. 음수 = 남는 쪽."""
    n = np.array(n, np.float32); n /= np.linalg.norm(n)
    return X * n[0] + Y * n[1] + Z * n[2] - c + amp * (0.05 * np.roll(N1, 17 * seed, 0) + 0.022 * np.roll(N2, 11 * seed, 2))


def chips(s, k, depth, seed, around=1.0):
    """모서리를 여기저기 깨 낸다: 겉에서 depth쯤 들어온 비스듬한 면으로 자름."""
    r = np.random.default_rng(seed)
    idx = np.argwhere(np.abs(s[::4, ::4, ::4]) < 0.03) * 4
    rad = np.linalg.norm(ax[idx], axis=1); w = rad ** 4; w /= w.sum()
    for q in idx[r.choice(len(idx), k, p=w)]:
        p = ax[q]; n = p / (np.linalg.norm(p) + 1e-6) + r.normal(0, 0.45, 3); n /= np.linalg.norm(n)
        d = r.uniform(0.3, 1.0) * depth
        near = np.sqrt((X - p[0]) ** 2 + (Y - p[1]) ** 2 + (Z - p[2]) ** 2) - 0.34 * around
        pl = X * n[0] + Y * n[1] + Z * n[2] - (p @ n - d) + 0.02 * N2
        s = np.maximum(s, np.where(near < 0, pl, -9))
    return s


class Part:
    def __init__(self, sdf, mat='stone', rough=1.0, grooves=None, front=0.0, chip=(0, 0.0, 0), hot=1.0):
        self.s = sdf + ROUGH * rough; self.mat = mat; self.hot = hot
        if chip[0]: self.s = chips(self.s, *chip)
        self.g = None
        if grooves:
            big = np.zeros(x2.shape, np.float32); fine = big.copy(); dep = big.copy()
            wob = 0.10 * N2[:, N // 2, :]                     # 끌로 판 흔들림
            for path, w0, w1, depth, tier in grooves:
                q = path2(path, w0, w1) + wob
                pr = np.clip(1.55 * (1 - q), 0, 1)
                dep = np.maximum(dep, pr * depth)
                if tier == 2: big = np.maximum(big, pr)
                else: fine = np.maximum(fine, pr)
            mask = np.clip((front - Y) / 0.04, 0, 1)
            self.s = self.s + dep[:, None, :] * mask
            self.g = (big[:, None, :] * mask, fine[:, None, :] * mask)


CORES = []       # (가운데, 반지름, 눌림) — 타는 핵
PARTS = []
CORD = []


def core(c, r, sq=(1, 1, 1)): CORES.append((c, r, sq))


def staple(a, b, y, w=0.035):
    """금을 꿰맨 쇠못."""
    d, _ = seg2(a, b); d2 = d - w
    for p in (a, b): d2 = np.minimum(d2, circ(p[0], p[1], w * 1.7))
    PARTS.append(Part(slab(d2, y, 0.05, 0.02), 'alloy', 0.15))


# ---------------------------------------------------------------- 열두 룬
def sweep():        # 휩쓸기: 밀려가며 부서지는 물결 — 두께가 얇아지는 초승달 날 셋
    core((-0.52, -0.02, -0.50), 0.23)
    for i, (r, cx, cz, y, th) in enumerate([(1.10, -0.02, -0.12, 0.20, 0.17), (0.80, -0.16, -0.27, -0.02, 0.14), (0.52, -0.30, -0.42, -0.24, 0.11)]):
        d = crescent(cx, cz, r, -0.30 * r, -0.34 * r, r * 0.86)
        d = np.maximum(d, -(x2 * 0.55 + z2 * 0.85 + 0.72 + 0.1 * i) * 0.9) if i == 0 else d
        a = np.arctan2(z2 - cz, x2 - cx)
        h = np.maximum(th * (0.35 + 0.65 * np.clip((r - np.hypot(x2 - cx, z2 - cz)) / (0.4 * r), 0, 1)), 0.03)
        g = [(arc(cx, cz, r * 0.80, -8, 118), 0.045, 0.012, 0.10, 2)]
        if i < 2: g += [(arc(cx, cz, r * 0.93, 10, 82), 0.016, 0.008, 0.045, 3)]
        for a0 in (20, 50, 80):
            p = math.radians(a0); q = math.radians(a0 - 13)
            g.append(([(cx + r * .80 * math.cos(p), cz + r * .80 * math.sin(p)), (cx + r * .95 * math.cos(q), cz + r * .95 * math.sin(q))], 0.018, 0.008, 0.045, 3))
        PARTS.append(Part(slab(d, y, h, 0.05), grooves=g, front=y, chip=(9, 0.07, 10 + i)))
    PARTS.append(Part(np.maximum(ball((-0.52, 0.04, -0.50), 0.42, (1, .8, 1)), -ball((-0.44, -0.40, -0.42), 0.36)), chip=(12, 0.08, 31)))


def gust():         # 질풍: 어긋난 두 돌판 사이로 굽은 틈 하나
    core((-0.30, 0.06, -0.52), 0.20, (1.0, .8, 1.3))
    mid = [(-0.62, -1.25), (-0.34, -0.60), (0.02, -0.12), (0.18, 0.36), (0.30, 1.25)]
    zs = np.array([p[1] for p in mid]); xs = np.array([p[0] for p in mid])
    xm = np.interp(z2, zs, xs) + 0.06 * np.sin(z2 * 3.0)
    gap = np.interp(z2, [-1.1, -0.3, 0.5, 1.1], [0.30, 0.15, 0.055, 0.03])
    left = poly([(-0.95, -0.55), (-0.80, 0.28), (-0.38, 0.95), (0.38, 1.18), (0.42, -1.2), (-0.62, -0.98)])
    right = poly([(-0.45, -1.10), (0.42, -1.02), (0.88, -0.42), (0.92, 0.38), (0.55, 0.86), (0.10, 0.98), (-0.3, 0.0)])
    l_ = np.maximum(left, x2 - xm + gap); r_ = np.maximum(right, -(x2 - xm) + gap)
    gl = [([(-0.42 - .02 * k + 0.0, -0.62 + 0.0) if False else (xm_, z_) for xm_, z_ in [(-0.68, -0.40), (-0.46, -0.02), (-0.24, 0.30), (-0.05, 0.74)]], 0.045, 0.014, 0.10, 2) for k in (0,)]
    gl += [([(-0.80, -0.08), (-0.58, 0.26), (-0.36, 0.60)], 0.020, 0.008, 0.05, 3), ([(-0.46, -0.02), (-0.62, 0.02)], 0.018, 0.008, 0.05, 3), ([(-0.24, 0.30), (-0.42, 0.34)], 0.016, 0.008, 0.05, 3)]
    gr = [([(0.10, -0.72), (0.36, -0.34), (0.48, 0.08), (0.50, 0.58)], 0.045, 0.014, 0.10, 2),
          ([(0.40, -0.72), (0.64, -0.36), (0.72, 0.06)], 0.020, 0.008, 0.05, 3), ([(0.36, -0.34), (0.54, -0.40)], 0.016, 0.008, 0.05, 3), ([(0.48, 0.08), (0.66, 0.22)], 0.016, 0.008, 0.05, 3)]
    PARTS.append(Part(slab(l_, 0.10 - 0.12 * x2, 0.26), grooves=gl, front=0.1, chip=(16, 0.10, 3)))
    PARTS.append(Part(slab(r_, -0.14 - 0.10 * x2, 0.22), grooves=gr, front=-0.1, chip=(16, 0.10, 4)))
    PARTS.append(Part(ball((-0.34, 0.30, -0.5), 0.28), chip=(6, .06, 9)))


def chain():        # 연쇄: 크기가 줄어드는 핵 셋을 쇠 고리가 물고 있고 끝이 두 갈래
    pos = [((-0.46, 0, -0.42), 0.52), ((0.26, -0.04, 0.24), 0.36), ((0.72, -0.02, 0.70), 0.23)]
    for i, (c, r) in enumerate(pos):
        core(c, r * 0.56)
        shell = np.maximum(ball(c, r), -ball(c, r * 0.72))
        shell = np.maximum(shell, -(ball((c[0] - .1 * r, c[1] - r * 0.95, c[2] + .15 * r), r * 0.72)))
        PARTS.append(Part(shell, chip=(9, r * .22, 40 + i), rough=.8,
            grooves=[(arc(c[0], c[2], r * 0.86, 100 + 40 * i, 330 + 20 * i), r * .10, r * .05, r * .16, 2)], front=c[1] + 0.05))
        PARTS.append(Part(ring(c, r * 1.10, r * 0.12, (0.75, 0.25, 0.75), 2.0), 'alloy', 0.25, chip=(3, 0.05, 50 + i)))
    for (a, ra), (b, rb) in zip(pos, pos[1:]):
        m = [(a[k] * rb + b[k] * ra) / (ra + rb) for k in range(3)]; w = min(ra, rb)
        PARTS.append(Part(ring((m[0] - .02, m[1], m[2] + .02), w * 0.62, w * 0.20, (0.55, -0.7, -0.55), 1.0), 'alloy', 0.25))
    for tip, k in (((1.10, 1.20), 1), ((1.24, 0.66), 2)):
        d, t = seg2((0.78, 0.76), tip); d2 = d - (0.105 * (1 - t) + 0.02)
        PARTS.append(Part(slab(d2, -0.02, 0.10, 0.04), grooves=[([(0.80, 0.78), tip], 0.035, 0.008, 0.07, 2)], front=0.0, chip=(3, .04, 60 + k)))


def endure():       # 버팀: 위가 넓은 두꺼운 쐐기돌 셋이 맞물려 핵을 가림
    core((0.0, 0.02, -0.02), 0.30)
    mid = poly([(-0.36, 1.02), (0.40, 1.08), (0.24, -0.98), (-0.20, -1.04)])
    lf = poly([(-1.08, 0.74), (-0.43, 1.00), (-0.25, -0.86), (-0.50, -0.66)])
    rt = poly([(1.12, 0.66), (0.47, 1.02), (0.29, -0.88), (0.54, -0.60)])
    hole = circ(0.02, -0.02, 0.17)
    gm = [([(0.02, 0.22), (0.02, 0.50), (-0.10, 0.66), (-0.12, 0.92)], 0.05, 0.02, 0.12, 2), ([(0.02, 0.50), (0.16, 0.66), (0.17, 0.88)], 0.035, 0.012, 0.10, 2),
          ([(0.02, -0.24), (0.02, -0.82)], 0.045, 0.012, 0.11, 2), ([(0.02, -0.46), (0.13, -0.60)], 0.018, 0.008, 0.05, 3), ([(0.02, -0.58), (-0.09, -0.74)], 0.016, 0.008, 0.05, 3)]
    PARTS.append(Part(np.maximum(slab(mid, -0.02, 0.34), -np.maximum(np.broadcast_to(hole[:, None, :], X.shape), Y - 0.1)), grooves=gm, front=0, chip=(14, 0.10, 7)))
    PARTS.append(Part(slab(lf, 0.05, 0.30), grooves=[([(-0.42, -0.20), (-0.56, 0.20), (-0.60, 0.72)], 0.042, 0.014, 0.10, 2), ([(-0.78, 0.62), (-0.72, 0.30), (-0.60, 0.02)], 0.018, 0.008, 0.05, 3)], front=0, chip=(14, 0.11, 8)))
    PARTS.append(Part(slab(rt, 0.05, 0.30), grooves=[([(0.45, -0.20), (0.60, 0.20), (0.64, 0.70)], 0.042, 0.014, 0.10, 2), ([(0.84, 0.54), (0.77, 0.26), (0.64, -0.02)], 0.018, 0.008, 0.05, 3)], front=0, chip=(14, 0.11, 9)))
    staple((-0.48, 0.42), (-0.24, 0.46), -0.36); staple((0.24, -0.42), (0.46, -0.36), -0.35); staple((-0.44, -0.52), (-0.20, -0.50), -0.35)


def hunt():         # 사냥: 비대칭 긴 창촉이 둥근 뼈를 비스듬히 뚫고 나옴
    core((-0.06, -0.30, -0.10), 0.15, (1, .7, 1.7))
    t = math.radians(-36); c_, s_ = math.cos(t), math.sin(t); R = lambda p: (p[0] * c_ - p[1] * s_, p[0] * s_ + p[1] * c_)
    # 앞쪽 날(넓고 비대칭), 뒤쪽 미늘은 한쪽만 큼
    tip = [R(p) for p in [(0.03, 1.52), (0.34, 0.74), (0.30, 0.18), (0.74, -0.44), (0.20, -0.20), (0.15, -1.28), (-0.13, -1.30), (-0.17, -0.10), (-0.36, -0.16), (-0.27, 0.52)]]
    hole = path2([R((0.01, 0.12)), R((0.0, -0.30))], 0.12, 0.08) * 0.1 - 0.1
    d = np.maximum(poly(tip), -hole)
    mid = np.abs(x2 * c_ + z2 * s_)
    h = np.maximum(0.25 - 0.40 * mid, 0.04)
    g = [([R((0.0, 0.26)), R((0.05, 0.70)), R((0.03, 1.30))], 0.060, 0.008, 0.13, 2), ([R((0.0, -0.40)), R((0.0, -1.14))], 0.036, 0.012, 0.08, 2),
         ([R((0.24, -0.02)), R((0.40, -0.16)), R((0.58, -0.32))], 0.034, 0.008, 0.07, 2)]
    for q in (0.46, 0.68, 0.90): g.append(([R((0.03, q)), R((0.17, q - 0.15))], 0.018, 0.007, 0.05, 3)); g.append(([R((0.02, q - .06)), R((-0.14, q - 0.20))], 0.016, 0.007, 0.05, 3))
    PARTS.append(Part(slab(d, -0.26, h, 0.03), grooves=g, front=-0.26, rough=.7, chip=(6, 0.04, 23)))
    nn = np.array([-s_ * .66, -0.58, c_ * .66]); nn /= np.linalg.norm(nn)
    h3 = X * nn[0] + Y * nn[1] + (Z + 0.05) * nn[2]; q3 = np.sqrt(np.maximum(X * X + Y * Y + (Z + 0.05) ** 2 - h3 * h3, 0))
    an = np.arctan2(Z + 0.05, X); rr = 0.60 + 0.05 * np.sin(an * 2 + 0.6) + 0.035 * np.sin(an * 5)      # 등뼈 고리처럼 두께가 고르지 않음
    bone = np.sqrt((q3 - rr) ** 2 + (h3 * 0.62) ** 2) - (0.098 + 0.022 * np.sin(an * 3 + 1.0))
    PARTS.append(Part(bone, 'bone', 0.7, chip=(5, 0.07, 22)))
    for p, n in (((-0.80, -0.30, -0.92), (0.8, 0.5, 0.2)), ((-0.86, -0.34, -1.14), (0.2, 0.9, -0.3))):
        PARTS.append(Part(ring(p, 0.14, 0.035, n, 1.0), 'alloy', 0.2))


def riposte():      # 되받기: 밖에서 들어온 굵은 골이 핵을 한 바퀴 돌아 더 굵어져 나감(맞부딪친 뿔 둘)
    core((0.0, -0.02, 0.0), 0.24)
    A = []; B = []                       # 왼쪽 아래에서 말려 들어오는 뿔 / 오른쪽 위로 치받는 더 큰 뿔
    def horn(a0, a1, r0, r1, w0, w1, y0, y1, seed, th):
        n = 40; k = np.linspace(0, 1, n); an = np.radians(a0 + (a1 - a0) * k); r = r0 + (r1 - r0) * k ** 1.6
        pts = [(float(r[i] * math.cos(an[i])), float(r[i] * math.sin(an[i]))) for i in range(n)]
        d = path2(pts, w0, w1); s2 = (d - 1) * 0.5 * (w0 + w1)
        ang = np.arctan2(z2, x2)
        y = y0 + (y1 - y0) * np.clip((np.hypot(x2, z2) - min(r0, r1)) / abs(r1 - r0), 0, 1)
        hh = np.maximum(th * np.sqrt(np.clip(1 - d * d * 0.85, 0.02, 1)), 0.02)
        g = [(pts[4:-5], w0 * 0.30, w1 * 0.16, 0.12, 2)]
        for q in range(7, n - 7, 5):
            p = np.array(pts[q]); u = p / np.linalg.norm(p); w = w0 + (w1 - w0) * q / n
            g.append(([tuple(p + u * w * .30), tuple(p + u * w * .78)], 0.018, 0.009, 0.05, 3))
        PARTS.append(Part(slab(s2, y, hh, 0.05), grooves=g, front=y, chip=(12, 0.07, seed)))
    horn(150, 395, 0.50, 1.20, 0.23, 0.05, 0.05, -0.28, 5, 0.27)
    horn(-28, 205, 0.50, 1.08, 0.18, 0.06, 0.10, 0.05, 6, 0.22)
    seat = np.maximum(ball((0, 0.12, 0), 0.44, (1, .8, 1)), -ball((0.0, -0.36, 0.0), 0.40))
    PARTS.append(Part(seat, 'alloy', 0.4, chip=(7, 0.06, 7)))


def lamp():         # 숨등: 불씨를 감싼 휜 두 쪽
    core((0.0, 0.0, 0.10), 0.26, (0.85, .85, 1.75))
    out = ball((0, 0, 0.0), 0.86, (1, .82, 1.18)); inn = ball((0, 0, 0.10), 0.62, (1, .85, 1.25))
    sh = np.maximum(out, -inn)
    lean = 0.16 * np.sin(Z * 2.2)
    for i, sgn in enumerate((-1, 1)):
        s = np.maximum(sh, -sgn * (X - lean) + 0.20 + 0.30 * np.clip(Z + 0.15, 0, 1) - 0.42 * np.clip(-0.30 - Z, 0, 1))
        s = np.maximum(s, Z - (0.92 if sgn > 0 else 0.70)) if True else s
        s = np.maximum(s, -(ball((sgn * 0.02, -0.80, 0.30), 0.50, (1, 1, 1.5))))
        g = [([(sgn * 0.20, -0.88), (sgn * 0.52, -0.56), (sgn * 0.70, -0.08), (sgn * 0.68, 0.40), (sgn * 0.52, 0.76)], 0.050, 0.014, 0.10, 2),
             ([(sgn * 0.36, -0.44), (sgn * 0.52, -0.56)], 0.018, 0.010, 0.05, 3), ([(sgn * 0.54, -0.02), (sgn * 0.70, -0.08)], 0.018, 0.010, 0.05, 3), ([(sgn * 0.44, -0.86), (sgn * 0.70, -0.52), (sgn * 0.80, -0.16)], 0.016, 0.008, 0.045, 3)]
        PARTS.append(Part(s, grooves=g, front=0, chip=(12, 0.09, 70 + i)))
    foot = slab(poly([(-0.34, -0.84), (0.34, -0.84), (0.26, -1.12), (-0.24, -1.14)]), 0, 0.26)
    PARTS.append(Part(foot, 'alloy', 0.4, chip=(6, 0.05, 77)))


def bell(cx, cy, cz, k, th):
    px, py, pz = X - cx, Y - cy, (Z - cz) / k
    r = np.hypot(px, py) / k
    prof = np.interp(pz, [-0.74, -0.66, -0.54, -0.34, 0.0, 0.34, 0.52, 0.64, 0.70], [0.80, 0.76, 0.61, 0.51, 0.45, 0.41, 0.35, 0.22, 0.02]).astype(np.float32)
    o = np.maximum(r - prof, np.abs(pz) - 0.74) * k * 0.8
    i_ = np.maximum(r - (prof - th), pz - 0.40) * k * 0.8
    return np.maximum(o, -i_)


def echo():         # 메아리: 같은 꼴의 종 셋이 뒤로 갈수록 작고 흐려짐. 핵 = 앞 종의 추
    core((-0.34, -0.46, -0.80), 0.25)
    for i, (c, k, th) in enumerate((((-0.34, -0.34, -0.04), 1.04, 0.17), ((0.30, 0.22, 0.20), 0.80, 0.15), ((0.76, 0.70, 0.38), 0.60, 0.14))):
        s = bell(*c, k, th)
        z = lambda q: c[2] + q * k
        if i == 0:      # 앞 종만 입술에서 어깨까지 갈라져 속불이 샘
            crk = path2([(-0.08, -1.0), (-0.16, -0.62), (-0.04, -0.34), (-0.14, 0.02), (-0.07, 0.26)], 0.19, 0.03) * 0.1 - 0.1
            s = np.maximum(s, -np.maximum(np.broadcast_to(crk[:, None, :], X.shape), Y - c[1]))
        s = np.minimum(s, ring((c[0], c[1], z(0.80)), 0.15 * k, 0.055 * k, (0.25, 0.95, 0.1), 1.0))      # 매다는 고리
        def band(q, a, d): return [(c[0] + a * k * math.cos(math.radians(t)), z(q) + d * k * math.sin(math.radians(t))) for t in np.linspace(184, 356, 22)]
        g = [(band(-0.50, 0.60, 0.15), 0.034 * k, 0.034 * k, 0.045, 2), (band(0.30, 0.42, 0.09), 0.030 * k, 0.030 * k, 0.05, 2), (band(0.18, 0.43, 0.09), 0.016 * k, 0.016 * k, 0.04, 3)]
        PARTS.append(Part(s, grooves=g, front=c[1], rough=.5, chip=(4, 0.03, 80 + i), hot=1.0 - 0.38 * i))


def awaken():       # 깨움: 세 겹 쇠 고리가 다른 각도로 핵을 돈다
    core((0, 0, 0), 0.33)
    PARTS.append(Part(np.maximum(ball((0, 0, 0), 0.46), -np.minimum.reduce([ball((0.10, -0.44, 0.14), 0.33), ball((-.42, -.1, -.2), .22)])), chip=(16, 0.10, 90), grooves=[(arc(0, 0, 0.36, 190, 300), 0.03, 0.012, 0.06, 2)], front=0))
    for i, (r, th, n, cut) in enumerate(((1.12, 0.085, (0.30, 0.86, 0.34), (0.72, -0.2, -0.70)), (0.86, 0.075, (-0.72, 0.60, 0.42), (-0.4, -0.7, 0.55)), (0.63, 0.06, (0.34, 0.42, -0.86), (0.8, -0.5, 0.2)))):
        s = ring((0, 0, 0), r, th, n, 1.6)
        cc = np.array(cut); cc = cc / np.linalg.norm(cc); nn = np.array(n) / np.linalg.norm(n); cc = cc - nn * (cc @ nn); cc = cc / np.linalg.norm(cc) * r
        s = np.maximum(s, -ball(tuple(cc), 0.20 + 0.03 * i) + 0.05 * N2)
        # 고리 바깥 면에 홈: 고리 면 안쪽으로 반지름 방향 홈
        h = X * nn[0] + Y * nn[1] + Z * nn[2]; q = np.sqrt(np.maximum(X * X + Y * Y + Z * Z - h * h, 0))
        pr = np.clip(1.6 * (1 - np.abs(h) / (th * 0.50)), 0, 1) * (np.abs(q - r) > th * 0.45)
        teeth = np.zeros_like(h)
        p = Part(s, 'alloy_g', 0.45, chip=(8, 0.05, 92 + i)); p.s = p.s + 0.05 * pr; p.g = (pr, teeth); PARTS.append(p)


def bladewind():    # 칼바람: 얇은 날 셋이 비스듬히 스치고, 뒤에 잘려 어긋난 돌
    core((-0.06, 0.12, -0.04), 0.22, (1.5, .8, .8))
    rock = poly([(-0.62, -0.78), (0.10, -0.92), (0.66, -0.52), (0.72, 0.30), (0.40, 0.78), (-0.34, 0.80), (-0.76, 0.28)])
    for i, (c0, c1, off) in enumerate(((-9, -0.36, -0.16), (-0.24, 0.24, 0.06), (0.36, 9, 0.24))):
        u = -0.50 * x2 + 0.866 * z2                         # 날이 지나가는 방향에 수직
        d = np.maximum(poly([(px + off * 0.866, pz + off * 0.5) for px, pz in [(-0.62, -0.78), (0.10, -0.92), (0.66, -0.52), (0.72, 0.30), (0.40, 0.78), (-0.34, 0.80), (-0.76, 0.28)]]), np.maximum(c0 - u, u - c1))
        PARTS.append(Part(slab(d, 0.26, 0.26), chip=(8, 0.10, 100 + i)))
    for i, (u0, a, b, y) in enumerate(((-0.30, -1.02, 0.98, -0.10), (0.30, -0.86, 1.18, -0.20), (0.02, -1.22, 0.66, -0.32))):
        c_, s_ = math.cos(math.radians(30)), math.sin(math.radians(30))
        P = lambda t, u: (t * c_ - u * s_, t * s_ + u * c_)
        n = 16; top = []; bot = []
        for k in range(n + 1):
            t = a + (b - a) * k / n; e = math.sin(math.pi * (k / n) ** 0.72); bow = 0.13 * math.sin(math.pi * k / n)
            top.append(P(t, u0 + bow + 0.125 * e)); bot.append(P(t, u0 + bow - 0.05 * e - 0.0))
        d = poly(top + bot[::-1][1:-1])
        g = [([P(a + (b - a) * q, u0 + 0.13 * math.sin(math.pi * q) + 0.045) for q in np.linspace(.16, .86, 12)], 0.034, 0.010, 0.05, 2)]
        for q in (.34, .5, .66): g.append(([P(a + (b - a) * q, u0 + .13 * math.sin(math.pi * q) + 0.04), P(a + (b - a) * (q - .035), u0 + .13 * math.sin(math.pi * q) + 0.11)], 0.012, 0.007, 0.03, 3))
        PARTS.append(Part(slab(d, y, 0.055, 0.03), 'alloy_g', 0.35, grooves=g, front=y, chip=(8, 0.05, 110 + i)))


def runelight():    # 룬빛: 속이 빈 정동석 — 안쪽 결정이 빈 곳을 향해 자람
    core((0.0, 0.26, -0.04), 0.24)
    s = np.maximum(ball((0, 0, 0), 0.98, (1.0, .82, 1.06)), -ball((0.02, -0.02, -0.02), 0.72, (1, .9, 1.06)))
    mouth = path2([(-0.34, 0.46), (0.02, 0.06), (0.24, -0.46), (0.50, -1.2)], 0.36, 0.40) * 0.38 - 0.38
    s = np.maximum(s, -np.maximum(np.broadcast_to(mouth[:, None, :], X.shape), Y + 0.06) + 0.10 * N1 + 0.04 * N2)
    g = [(arc(0, 0, 0.80, 100, 245), 0.050, 0.016, 0.10, 2), (arc(0, 0, 0.66, 150, 215), 0.018, 0.010, 0.05, 3), (arc(0, 0, 0.82, -28, 48), 0.040, 0.014, 0.09, 2),
         ([(-0.80, 0.0), (-0.62, 0.02)], 0.018, 0.010, 0.05, 3), ([(-0.70, -0.40), (-0.54, -0.30)], 0.018, 0.010, 0.05, 3), ([(0.80, 0.16), (0.64, 0.12)], 0.016, 0.010, 0.05, 3)]
    PARTS.append(Part(s, grooves=g, front=0, chip=(14, 0.10, 6)))
    r = np.random.default_rng(12); cry = np.full(X.shape, 9.0, np.float32)
    for k in range(54):
        v = r.normal(0, 1, 3); v[1] = abs(v[1]) * 0.9 - 0.25; v /= np.linalg.norm(v)
        ln = r.uniform(0.22, 0.46); w = r.uniform(0.045, 0.095); b = v * np.array([0.74, 0.62, 0.78]); d = -v + r.normal(0, 0.22, 3); d /= np.linalg.norm(d)
        px, py, pz = X - b[0], Y - b[1], Z - b[2]; h = px * d[0] + py * d[1] + pz * d[2]
        e1 = np.cross(d, [0.3, 0.8, 0.5]); e1 /= np.linalg.norm(e1); e2 = np.cross(d, e1)
        u, q = px * e1[0] + py * e1[1] + pz * e1[2], px * e2[0] + py * e2[1] + pz * e2[2]
        hexa = np.maximum(np.abs(u), np.abs(u) * .5 + np.abs(q) * .866)
        cry = np.minimum(cry, np.maximum(np.maximum(hexa - w, hexa + (h - ln) * 0.55), -h - 0.1))
    PARTS.append(Part(cry, 'crystal', 0.0))


globals()[RID]()

# ---------------------------------------------------------------- 재질
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
LITS = {}          # 단마다 바꿀 세기 노드


def img(nt, name, cs, vec):
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(HERE, 'tex', name + '.jpg'), check_existing=True)
    t.image.colorspace_settings.name = cs; t.projection = 'BOX'; t.projection_blend = 0.25; nt.links.new(vec, t.inputs['Vector']); return t


def math_(nt, op, a, b=None, c=None, clamp=False):
    m = nt.nodes.new('ShaderNodeMath'); m.operation = op; m.use_clamp = clamp
    for i, v in enumerate((a, b, c)):
        if v is None: continue
        if isinstance(v, (int, float)): m.inputs[i].default_value = v
        else: nt.links.new(v, m.inputs[i])
    return m.outputs[0]


def attr(nt, name):
    a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = name; return a.outputs['Fac']


def mixc(nt, f, a, b, mode='MIX'):
    m = nt.nodes.new('ShaderNodeMix'); m.data_type = 'RGBA'; m.blend_type = mode
    for s, v in ((m.inputs['Factor'], f), (m.inputs[6], a), (m.inputs[7], b)):
        if isinstance(v, (int, float)): s.default_value = v
        elif isinstance(v, tuple): s.default_value = (*v, 1)
        else: nt.links.new(v, s)
    return m.outputs[2]


def lit(nt, key):
    v = nt.nodes.new('ShaderNodeValue'); LITS.setdefault(key, []).append(v); return v.outputs[0]


def noise_n(nt, vec, scale, detail=4):
    n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail
    nt.links.new(vec, n.inputs['Vector']); return n.outputs['Fac']


def ramp(nt, f, stops):
    r = nt.nodes.new('ShaderNodeValToRGB'); e = r.color_ramp.elements
    e[0].position, e[0].color = stops[0][0], (*stops[0][1], 1); e[1].position, e[1].color = stops[-1][0], (*stops[-1][1], 1)
    for p, c in stops[1:-1]: e.new(p).color = (*c, 1)
    nt.links.new(f, r.inputs['Fac']); return r.outputs['Color']


FIRE = [(0.0, (0.22, 0.018, 0.003)), (0.35, (0.80, 0.13, 0.012)), (0.65, (1.0, 0.34, 0.045)), (0.88, (1.0, 0.62, 0.20)), (1.0, (1.0, 0.88, 0.62))]


def material(kind, hot=1.0):
    m = bpy.data.materials.new(kind); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); bs = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(bs.outputs[0], out.inputs[0])
    tc = nt.nodes.new('ShaderNodeTexCoord').outputs['Object']
    geo = nt.nodes.new('ShaderNodeNewGeometry')
    edge = math_(nt, 'MULTIPLY', math_(nt, 'SUBTRACT', geo.outputs['Pointiness'], 0.505), 16.0, clamp=True)   # 닳은 모서리
    mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.5,) * 3; nt.links.new(tc, mp.inputs['Vector']); vec = mp.outputs[0]
    src = 'ancient_alloy' if kind.startswith('alloy') else 'ancient_stone'
    dif, arm, nor = img(nt, src + '_diff', 'sRGB', vec).outputs['Color'], img(nt, src + '_arm', 'Non-Color', vec).outputs['Color'], img(nt, src + '_nor', 'Non-Color', vec).outputs['Color']
    soot = math_(nt, 'MULTIPLY_ADD', noise_n(nt, tc, 3.2, 6), 1.1, 0.25)
    hsv = nt.nodes.new('ShaderNodeHueSaturation'); hsv.inputs['Saturation'].default_value = 0.30; nt.links.new(dif, hsv.inputs['Color'])
    base = mixc(nt, 1.0, hsv.outputs['Color'], soot, 'MULTIPLY')
    if kind == 'stone':
        base = mixc(nt, 1.0, base, (0.92, 0.90, 0.88), 'MULTIPLY'); base = mixc(nt, math_(nt, 'MULTIPLY', edge, 0.55), base, (0.30, 0.285, 0.27))
        bs.inputs['Roughness'].default_value = 0.74
    elif kind.startswith('alloy'):
        base = mixc(nt, 1.0, base, (0.40, 0.38, 0.36), 'MULTIPLY'); base = mixc(nt, math_(nt, 'MULTIPLY', edge, 0.8), base, (0.52, 0.49, 0.45))
        bs.inputs['Metallic'].default_value = 0.85; nt.links.new(math_(nt, 'MULTIPLY_ADD', noise_n(nt, tc, 9, 6), 0.35, 0.25), bs.inputs['Roughness'])
    elif kind == 'bone':
        base = mixc(nt, math_(nt, 'POWER', noise_n(nt, tc, 5, 8), 1.6), (0.10, 0.072, 0.048), (0.50, 0.43, 0.33)); base = mixc(nt, math_(nt, 'MULTIPLY', edge, 0.6), base, (0.62, 0.55, 0.45))
        bs.inputs['Roughness'].default_value = 0.6
    elif kind == 'crystal':
        base = mixc(nt, noise_n(nt, tc, 4), (0.05, 0.042, 0.036), (0.24, 0.19, 0.14)); bs.inputs['Roughness'].default_value = 0.16
        bs.inputs['Transmission Weight'].default_value = 0.35; bs.inputs['IOR'].default_value = 1.5
    nt.links.new(base, bs.inputs['Base Color'])
    nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 0.0 if kind == 'crystal' else 1.1; nt.links.new(nor, nm.inputs['Color'])
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.0 if kind == 'crystal' else 0.55; bp.inputs['Distance'].default_value = 0.02
    nt.links.new(noise_n(nt, tc, 17, 9), bp.inputs['Height']); nt.links.new(nm.outputs[0], bp.inputs['Normal']); nt.links.new(bp.outputs[0], bs.inputs['Normal'])
    # 빛: 홈 바닥(g2 굵은 홈 · g3 가는 새김)과 핵 가까운 깨짐면(h). 고르지 않게 끊기고, 핵에서 멀수록 식는다.
    blot = math_(nt, 'MULTIPLY_ADD', math_(nt, 'SUBTRACT', noise_n(nt, tc, 5.0, 4), 0.36), 3.6, 0.10, True)
    far = attr(nt, 'f')
    if kind == 'heart':
        t = math_(nt, 'MULTIPLY_ADD', noise_n(nt, tc, 7, 8), 1.5, -0.18, True)
        nt.links.new(ramp(nt, t, FIRE), bs.inputs['Emission Color']); nt.links.new(math_(nt, 'MULTIPLY', math_(nt, 'POWER', t, 1.6), lit(nt, 'g2')), bs.inputs['Emission Strength'])
        nt.links.new(mixc(nt, 1.0, (0.05, 0.04, 0.035), (1.0, 1.0, 1.0), 'MULTIPLY'), bs.inputs['Base Color']); return m
    G2 = math_(nt, 'POWER', attr(nt, 'g2'), 1.8); G3 = math_(nt, 'POWER', attr(nt, 'g3'), 1.8); H = attr(nt, 'h')
    cool = math_(nt, 'SUBTRACT', 1.0, math_(nt, 'MULTIPLY', far, 0.62))
    e2 = math_(nt, 'MULTIPLY', math_(nt, 'MULTIPLY', G2, blot), lit(nt, 'g2')); e3 = math_(nt, 'MULTIPLY', math_(nt, 'MULTIPLY', G3, blot), lit(nt, 'g3'))
    eh = math_(nt, 'MULTIPLY', math_(nt, 'MULTIPLY', H, math_(nt, 'MULTIPLY_ADD', noise_n(nt, tc, 14, 5), 1.7, -0.25, True)), lit(nt, 'h'))
    gsum = math_(nt, 'MULTIPLY', math_(nt, 'ADD', e2, e3), cool)
    heat = math_(nt, 'MULTIPLY', math_(nt, 'MAXIMUM', math_(nt, 'MAXIMUM', math_(nt, 'MULTIPLY', G2, blot), math_(nt, 'MULTIPLY', G3, 0.6)), H), math_(nt, 'MULTIPLY_ADD', cool, 0.75, 0.2))
    nt.links.new(ramp(nt, heat, FIRE), bs.inputs['Emission Color'])
    nt.links.new(math_(nt, 'MULTIPLY', math_(nt, 'ADD', gsum, eh), 1.0 * hot), bs.inputs['Emission Strength'])
    return m


def heart_mat():
    """녹은 핵: 검게 굳은 잔금 사이로 금빛, 깊은 곳만 흰빛."""
    m = bpy.data.materials.new('core'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); bs = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(bs.outputs[0], out.inputs[0])
    tc = nt.nodes.new('ShaderNodeTexCoord').outputs['Object']
    nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 4; nz.inputs['Detail'].default_value = 8; nt.links.new(tc, nz.inputs['Vector'])
    mv = nt.nodes.new('ShaderNodeMix'); mv.data_type = 'VECTOR'; mv.inputs['Factor'].default_value = 0.42; nt.links.new(tc, mv.inputs[4]); nt.links.new(nz.outputs['Color'], mv.inputs[5])
    vo = nt.nodes.new('ShaderNodeTexVoronoi'); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value = 6.5; nt.links.new(mv.outputs[1], vo.inputs['Vector'])
    cell = math_(nt, 'MULTIPLY', vo.outputs['Distance'], 6.0, clamp=True)
    t = math_(nt, 'ADD', math_(nt, 'MULTIPLY', cell, 0.62), math_(nt, 'MULTIPLY', nz.outputs['Fac'], 0.52), clamp=True)
    nt.links.new(ramp(nt, t, [(0.22, (0.10, 0.008, 0.002)), (0.42, (0.80, 0.13, 0.012)), (0.60, (1.0, 0.38, 0.05)), (0.78, (1.0, 0.68, 0.24)), (0.95, (1.0, 0.92, 0.76))]), bs.inputs['Emission Color'])
    nt.links.new(math_(nt, 'MULTIPLY', math_(nt, 'POWER', t, 2.0), lit(nt, 'core')), bs.inputs['Emission Strength'])
    bs.inputs['Base Color'].default_value = (0.055, 0.045, 0.04, 1); bs.inputs['Roughness'].default_value = 0.75
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.8; nt.links.new(cell, bp.inputs['Height']); nt.links.new(bp.outputs[0], bs.inputs['Normal'])
    return m


# ---------------------------------------------------------------- 겉면 뽑기
def core_dist(P):
    d = np.full(len(P), 9.0)
    for c, r, sq in CORES: d = np.minimum(d, np.sqrt((((P - np.array(c)) / np.array(sq)) ** 2).sum(1)) * min(sq) - r * min(sq))
    return d


def to_obj(name, s, mat, g=None):
    s = s.copy(); s[[0, -1]] = 1; s[:, [0, -1]] = 1; s[:, :, [0, -1]] = 1
    if s.min() >= 0: print('빈 덩어리', name); return None
    lab, k = label(s[::2, ::2, ::2] < 0)                         # 떠다니는 부스러기는 버림(진짜 조각만 남김)
    if k > 1 and mat.name != 'crystal':
        n = np.bincount(lab.ravel()); n[0] = 0; small = np.isin(lab, np.where(n < 0.02 * n.max())[0]) & (lab > 0)
        s[np.repeat(np.repeat(np.repeat(small, 2, 0), 2, 1), 2, 2)[:N, :N, :N]] = 0.05
    v, f, _, _ = marching_cubes(s, 0.0); P = v / (N - 1) * 2 * L - L
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(P)); me.vertices.foreach_set('co', P.astype(np.float32).ravel())
    me.loops.add(len(f) * 3); me.loops.foreach_set('vertex_index', f.astype(np.int32).ravel())
    me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(0, len(f) * 3, 3, dtype=np.int32))
    me.update(); me.validate()
    d = core_dist(P)
    vals = {'h': np.clip(np.exp(-np.maximum(d, 0) / 0.075), 0, 1), 'f': np.clip(d / 0.95, 0, 1)}
    for k, i in (('g2', 0), ('g3', 1)): vals[k] = map_coordinates(np.broadcast_to(g[i], s.shape), v.T, order=1) if g is not None else np.zeros(len(P))
    for k, a in vals.items(): me.attributes.new(k, 'FLOAT', 'POINT').data.foreach_set('value', a.astype(np.float32))
    me.polygons.foreach_set('use_smooth', np.ones(len(f), bool)); me.materials.append(mat)
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); return ob


t0 = time.time(); mats = {}
for i, p in enumerate(PARTS):
    key = (p.mat, p.hot)
    if key not in mats: mats[key] = material(p.mat, p.hot)
    to_obj(f'part{i}', p.s, mats[key], p.g)
hm = heart_mat()
for i, (c, r, sq) in enumerate(CORES):
    to_obj(f'core{i}', ball(c, r, sq) + 0.10 * r / 0.25 * N1 * 0.5 + 0.03 * N2, hm)
print('mesh %.1fs' % (time.time() - t0), flush=True)

def export_glb(path, tris=5200):
    """게임용: 조각을 하나로 묶어 줄이고 정점 색에 빛을 담는다(R = 핵·홈 빛 0~1, G = 켜지는 단 ÷ 3). 재질 stone·alloy·bone·crystal·core."""
    obs = [o for o in sc.objects if o.type == 'MESH']; tot = sum(len(o.data.polygons) for o in obs)
    for o in obs:
        cr = o.name.startswith('core'); me = o.data; n = len(me.vertices)
        v = {k: np.zeros(n, np.float32) for k in ('g2', 'g3', 'h')}
        for k in v: me.attributes[k].data.foreach_get('value', v[k])
        R = np.ones(n) if cr else np.maximum.reduce([v['g2'] ** 1.6, v['g3'] ** 1.6 * .8, v['h'] * .55])
        G = np.full(n, 1 / 3) if cr else np.where(v['g3'] > v['g2'], 1.0, np.where(v['g2'] > .05, 2 / 3, 1 / 3))
        c = np.stack([R, G, np.zeros(n), np.ones(n)], 1).astype(np.float32)
        for k in list(me.attributes.keys()):
            if k in ('g2', 'g3', 'h', 'f'): me.attributes.remove(me.attributes[k])
        me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', c.ravel()); me.color_attributes.render_color_index = 0
        md = o.modifiers.new('d', 'DECIMATE'); md.ratio = min(1.0, tris / tot)
        nm = me.materials[0].name.split('.')[0]; m2 = bpy.data.materials.get('g_' + nm) or bpy.data.materials.new('g_' + nm)
        m2.use_nodes = True; b = m2.node_tree.nodes['Principled BSDF']
        col, met, ro = {'stone': ((.10, .095, .09), 0, .75), 'alloy': ((.17, .16, .15), .85, .4), 'alloy_g': ((.17, .16, .15), .85, .4), 'bone': ((.42, .36, .27), 0, .65), 'crystal': ((.20, .16, .12), 0, .2)}.get(nm, ((1, .62, .25), 0, .6))
        b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Metallic'].default_value = met; b.inputs['Roughness'].default_value = ro
        me.materials[0] = m2
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_yup=True)


if kv.get('GLB', '0') == '1':
    export_glb(OUT + '.glb'); print('glb', os.path.getsize(OUT + '.glb')); sys.exit()

# ---------------------------------------------------------------- 빛·카메라 (폭발 3판과 같은 자리)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.05, 0.05, 0.052, 1)


def area(loc, e, col, size):
    d = bpy.data.lights.new('a', 'AREA'); d.energy = e; d.color = col; d.size = size
    o = bpy.data.objects.new('a', d); o.location = loc; o.rotation_euler = (-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(o)


KEY = float(kv.get('KEY', 1.0))
area((-4, -5, 5), 1500 * KEY, (0.96, 0.93, 0.89), 3); area((5, -1, 1.5), 260 * KEY, (0.86, 0.86, 0.9), 3); area((1, 6, 4), 520 * KEY, (1.0, 0.92, 0.84), 3)
pts = []
for c, r, sq in CORES:
    d = bpy.data.lights.new('p', 'POINT'); d.color = (1.0, 0.46, 0.13); d.shadow_soft_size = r * 0.6
    o = bpy.data.objects.new('p', d); o.location = (c[0], c[1] - r * 1.6, c[2]); sc.collection.objects.link(o); pts.append((d, r))
cd = bpy.data.cameras.new('c'); cd.lens = 85; cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam
cam.location = Vector((1.5, -6.9, 2.1)) * 1.06; cam.rotation_euler = (-cam.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMP; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 5; sc.render.resolution_x = sc.render.resolution_y = RES; sc.render.film_transparent = True
sc.render.use_persistent_data = True
sc.view_settings.view_transform = 'Khronos PBR Neutral'; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
VAL = {0: (0, 0, 0, 0, 0), 1: (3.2, 0, 0, 1.5, 9), 2: (4.5, 3.2, 0, 2.2, 14), 3: (5.5, 4.2, 3.4, 2.8, 20)}
# ---------------------------------------------------------------- 무기에 박는 룬(BAKE=1): 그림과 같은 조각·재질을 낮은 삼각형 하나에 구움
def bake_low(path, tris, size):
    """path.npz(점·법선·UV·면, 게임 축 x·y위·z앞) + path_diff·_emit·_nor.png. 빛 그림 = 핵빛이 돌에 번진 것까지(바깥 빛은 끔)."""
    hi = [o for o in sc.objects if o.type == 'MESH']
    tot = sum(len(o.data.polygons) for o in hi); cop = []
    for o in hi:
        c = o.copy(); c.data = o.data.copy(); sc.collection.objects.link(c); cop.append(c)
        md = c.modifiers.new('d', 'DECIMATE'); md.ratio = min(1.0, tris / tot)
    bpy.ops.object.select_all(action='DESELECT')
    for c in cop: c.select_set(True)
    low = cop[0]; bpy.context.view_layer.objects.active = low
    bpy.ops.object.convert(target='MESH'); bpy.ops.object.join(); low = bpy.context.view_layer.objects.active
    low.data.materials.clear(); m = bpy.data.materials.new('low'); m.use_nodes = True; low.data.materials.append(m)
    for p in low.data.polygons: p.material_index = 0
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.006); bpy.ops.object.mode_set(mode='OBJECT')
    nt = m.node_tree
    sc.cycles.samples = SAMP
    rb = sc.render.bake; rb.use_selected_to_active = True; rb.cage_extrusion = 0.05; rb.max_ray_distance = 0.12; rb.margin = 6
    for o in hi: o.select_set(True)
    low.select_set(True); bpy.context.view_layer.objects.active = low

    def bake(kind, cs, **k):
        im = bpy.data.images.new(kind, size, size, float_buffer=True); im.colorspace_settings.name = cs
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = im; nt.nodes.active = n
        bpy.ops.object.bake(type=kind, **k)
        a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(size, size, 4)[::-1, :, :3]
    low.hide_render = False
    nor = bake('NORMAL', 'Non-Color')
    for o in sc.objects:
        if o.type == 'LIGHT' and o.data.type == 'AREA': o.hide_render = True
    w.node_tree.nodes['Background'].inputs[1].default_value = 0
    glow = bake('COMBINED', 'Linear Rec.709')
    for mt in bpy.data.materials:           # 바탕색을 그대로 굽기: 빛 대신 Base Color를 내보냄
        if mt is m or not mt.use_nodes: continue
        bs = next((n for n in mt.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if bs is None: continue
        i = bs.inputs['Base Color']; e = mt.node_tree.nodes.new('ShaderNodeEmission')
        if i.links: mt.node_tree.links.new(i.links[0].from_socket, e.inputs[0])
        else: e.inputs[0].default_value = i.default_value
        out = next(n for n in mt.node_tree.nodes if n.type == 'OUTPUT_MATERIAL'); mt.node_tree.links.new(e.outputs[0], out.inputs[0])
    dif = bake('EMIT', 'Linear Rec.709'); ao = bake('AO', 'Non-Color')
    from PIL import Image as PI
    enc = lambda a: (np.clip(np.where(a <= .0031308, a * 12.92, 1.055 * np.clip(a, 1e-8, None) ** (1 / 2.4) - .055), 0, 1) * 255).astype(np.uint8)
    glow = np.clip(glow, 0, None); pk = glow.max(-1, keepdims=True); glow = glow / np.maximum(pk, 1e-6) * (1 - np.exp(-pk * 0.55))      # 흰빛으로 날아가지 않게 누름
    PI.fromarray(enc(dif * (0.35 + 0.65 * ao))).save(path + '_diff.png'); PI.fromarray(enc(glow)).save(path + '_emit.png')
    PI.fromarray((np.clip(nor, 0, 1) * 255).astype(np.uint8)).save(path + '_nor.png')
    me = low.data; me.calc_loop_triangles(); uv = me.uv_layers.active.data
    P, NN, UV = [], [], []
    for t in me.loop_triangles:
        for li, vi in zip(t.loops, t.vertices):
            c = me.vertices[vi].co; n = me.corner_normals[li].vector; P.append((c.x, c.z, -c.y)); NN.append((n.x, n.z, -n.y)); UV.append((uv[li].uv.x, 1 - uv[li].uv.y))
    A = np.round(np.concatenate([P, NN, UV], 1), 5).astype(np.float32); u, inv = np.unique(A, axis=0, return_inverse=True)
    np.savez_compressed(path + '.npz', v=u[:, :3], n=u[:, 3:6], uv=u[:, 6:], f=inv.reshape(-1, 3).astype(np.int32))
    print('low', len(me.loop_triangles), '삼각형', len(u), '점', u[:, :3].min(0), u[:, :3].max(0))


if kv.get('BAKE', '0') == '1':
    c_, g2, g3, h, pe = VAL[3]
    for k, v in (('core', c_), ('g2', g2), ('g3', g3), ('h', h)):
        for nd in LITS.get(k, []): nd.outputs[0].default_value = v
    for d, r in pts: d.energy = pe * (r / 0.25)
    bake_low(OUT, int(kv.get('TRIS', 1800)), int(kv.get('TEX', 512))); sys.exit()

for st in STAGES:
    c_, g2, g3, h, pe = VAL[st]
    for k, v in (('core', c_), ('g2', g2), ('g3', g3), ('h', h)):
        for nd in LITS.get(k, []): nd.outputs[0].default_value = v
    for d, r in pts: d.energy = pe * (r / 0.25)
    sc.render.filepath = f'{OUT}_{st}.png'; t0 = time.time(); bpy.ops.render.render(write_still=True); print('render', st, '%.1fs' % (time.time() - t0), flush=True)
