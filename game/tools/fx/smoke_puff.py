"""연기·흙먼지 플립북 굽기(g1.3.56 이펙트 기준 — 재료 '먼지 뭉치'): 3D 부피를 만들고 빛을 계산해 렌더한 칸을 한 장으로 묶는다.

손으로 그린 둥근 얼룩 대신, 실제 3D 부피(뭉게구름처럼 작은 공 수십 개 + 흐르는 잡음으로 깎은 겉면)를
게임 카메라와 같은 55° 내려다봄으로 렌더한다. 빛 두 벌을 따로 굽는다:
  R = 위에서 오는 빛(하늘빛·달빛) — 위에서 쌓인 짙기로 그늘 + 여러 번 산란 근사(속은 어둡고 가장자리는 밝게)
  G = 아래 가운데 점에서 오는 빛(내려찍은 자리 불빛·룬빛) — 그 점에서 바깥으로 쌓인 짙기로 감쇠
  A = 불투명도
게임 셰이더(fx_smoke.gdshader)가 R·G에 먼지 색·불빛 색을 곱해 섞는다 → 한 장으로 '어두운 흙먼지'부터 '아래서 달아오른 연기'까지.
(Blender 기체 시뮬레이션은 이 환경 bpy에서 깨져 있어 — LevelsetGrid.setConst 오류 — 부피를 직접 만든다.)

실행(numpy·scipy·pillow): python -I tools/fx/smoke_puff.py --out assets/fx/smoke_puff.png [--kind burst|rise] [--seed 7]
"""
import argparse
import math
import time

import numpy as np
from PIL import Image
from scipy import ndimage

ap = argparse.ArgumentParser()
ap.add_argument("--out", required=True)
ap.add_argument("--kind", default="burst")      # burst = 터지며 부푸는 흙먼지, rise = 천천히 오르며 퍼지는 연기
ap.add_argument("--n", type=int, default=112)   # 세계 격자 한 변
ap.add_argument("--rn", type=int, default=144)  # 카메라 격자 한 변
ap.add_argument("--grid", type=int, default=8)  # 묶음 칸 수(가로=세로)
ap.add_argument("--cell", type=int, default=192)
ap.add_argument("--seed", type=int, default=7)
ap.add_argument("--preview", default="")
args = ap.parse_args()

rng = np.random.default_rng(args.seed)
burst = args.kind == "burst"
N = args.n
SPAN = 3.2                  # 상자 한 변(m) — 뭉치가 다 퍼졌을 때 지름 ≈ 2.4m(게임에서 크기를 곱함)
H = SPAN / N
ZC = 1.0                    # 상자 가운데 높이

ax = (np.arange(N, dtype=np.float32) + 0.5) * H - SPAN * 0.5
WX, WY, WZ = np.meshgrid(ax, ax, ax + ZC, indexing="ij")

# ---------------------------------------------------------------- 잡음(주기 타일)
NT = 64


def tile(sig):
    z = rng.standard_normal((NT, NT, NT)).astype(np.float32)
    z = ndimage.gaussian_filter(z, sig, mode="wrap")
    return (z - z.mean()) / (z.std() + 1e-6)


N_BIG = tile(4.0)
N_MID = tile(2.0)
N_FINE = tile(1.0)


def noise(tex, x, y, z, freq):
    return ndimage.map_coordinates(tex, [x * freq, y * freq, z * freq], order=1, mode="wrap").astype(np.float32)


# ---------------------------------------------------------------- 뭉치 모양(작은 공 묶음)
K = 46
# 가운데 몇 개는 크게, 바깥은 작게. 위쪽 반구에 조금 더 많이(먼지는 위로 말려 오름)
dirs = rng.standard_normal((K, 3)).astype(np.float32)
dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
dirs[:, 2] = np.abs(dirs[:, 2]) * (0.55 if burst else 0.9) + (0.05 if burst else 0.25)
dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
dist = rng.uniform(0.0, 1.0, K).astype(np.float32) ** 0.7
rad = (0.5 - 0.28 * dist + rng.uniform(-0.06, 0.06, K)).astype(np.float32)
spd = rng.uniform(0.75, 1.25, K).astype(np.float32)     # 공마다 퍼지는 빠르기
drift = rng.standard_normal((K, 3)).astype(np.float32) * 0.08
# 둘째 층: 큰 공 겉에 붙은 작은 혹(꽃양배추처럼 뭉게뭉게)
KS = 4
sat_dir = rng.standard_normal((K, KS, 3)).astype(np.float32)
sat_dir /= np.linalg.norm(sat_dir, axis=2, keepdims=True)
sat_dir[:, :, 2] = np.abs(sat_dir[:, :, 2]) * 0.7 + 0.1
sat_dir /= np.linalg.norm(sat_dir, axis=2, keepdims=True)
sat_r = rng.uniform(0.25, 0.5, (K, KS)).astype(np.float32)


def ease_out(t, p=3.0):
    return 1.0 - (1.0 - t) ** p


def density(t):
    """t = 0..1(수명). 반환: 세계 격자 짙기."""
    if burst:
        grow = 0.28 + 0.95 * ease_out(min(t * 1.25, 1.0), 3.2)     # 처음에 확 부풀고 점점 느려짐
        rise = 0.05 + 0.5 * t
        spread = 0.15 + 0.85 * ease_out(min(t * 1.4, 1.0), 2.5)
    else:
        grow = 0.3 + 0.8 * ease_out(t, 1.8)
        rise = 0.05 + 1.1 * t
        spread = 0.2 + 0.6 * t
    d = np.zeros_like(WX)
    # 공들을 낮은 잡음으로 일그러뜨림(둥근 공이 그대로 보이지 않게)
    sh0 = t * 0.6
    QX = WX + noise(N_BIG, WX, WY, WZ - sh0, 9.0) * 0.1
    QY = WY + noise(N_BIG, WX + 5.3, WY, WZ - sh0, 9.0) * 0.1
    QZ = WZ + noise(N_BIG, WX, WY + 2.9, WZ - sh0, 9.0) * 0.1
    for i in range(K):
        c = dirs[i] * dist[i] * spread * spd[i] * 0.85 + drift[i] * t
        cx, cy, cz = c[0], c[1], c[2] * 0.8 + 0.3 + rise
        r = (rad[i] + 0.12) * grow * (0.9 + 0.25 * spd[i])
        q2 = ((QX - cx) ** 2 + (QY - cy) ** 2 + (QZ - cz) ** 2) / (r * r)
        d += np.clip(1.0 - q2, 0.0, 1.0) ** 3                # 메타볼 합(부드럽게 이어진 뭉치)
        for j in range(KS):
            sr = r * sat_r[i, j]
            sc = (cx, cy, cz) + sat_dir[i, j] * r * 0.7
            q2 = ((QX - sc[0]) ** 2 + (QY - sc[1]) ** 2 + (QZ - sc[2]) ** 2) / (sr * sr)
            d += np.clip(1.0 - q2, 0.0, 1.0) ** 3 * 0.9
    d = np.clip(d * 1.6, 0.0, 1.4)
    # 겉면을 흐르는 잡음으로 깎는다(뭉게뭉게한 꽃양배추 결) — 시간에 따라 위로 흐름
    sh = t * 0.9
    warp = noise(N_BIG, WX, WY, WZ - sh, 14.0) * 0.16
    b1 = np.abs(noise(N_MID, WX + 3.1, WY, WZ - sh * 1.3, 18.0))      # 부풀린 결(billow)
    b2 = np.abs(noise(N_FINE, WX, WY + 1.7, WZ - sh * 1.6, 34.0))
    near = np.clip(d * 3.0, 0.0, 1.0)
    surf = d + (warp - 0.3 * b1 - 0.14 * b2) * near
    # 수명 끝으로 갈수록 깎임이 커져(옅어지고 구멍) 사라진다
    erode = 0.12 + (1.05 if burst else 0.9) * t ** 1.6
    dens = np.clip((surf - erode) * 1.7, 0.0, 1.0) * (1.0 - 0.75 * t ** 1.5)
    return dens.astype(np.float32)


# ---------------------------------------------------------------- 렌더
PITCH = math.radians(55.0)
RN = args.rn
SIGMA = 13.0 if burst else 10.0


def to_camera(vol):
    c, s = math.cos(PITCH), math.sin(PITCH)
    o = (np.arange(RN, dtype=np.float32) / (RN - 1) - 0.5) * SPAN * 1.06
    U, V, W = np.meshgrid(o, o, o, indexing="ij")
    X = U
    Y = V * s + W * c
    Z = V * c - W * s + ZC
    return ndimage.map_coordinates(vol, [(X + SPAN * 0.5) / H - 0.5, (Y + SPAN * 0.5) / H - 0.5, (Z - ZC + SPAN * 0.5) / H - 0.5],
                                   order=1, mode="constant", cval=0.0).astype(np.float32)


LIGHT = np.array([0.0, 0.0, 0.0])          # 불빛 = 뭉치 바로 아래 바닥


def glow_light(dens):
    """점 빛 감쇠: 빛에서 각 칸까지 곧은 길을 따라 짙기를 쌓는다(구 좌표 격자에서 누적 후 되돌림)."""
    NR, NTh, NP = 80, 40, 72
    rmax = SPAN * 0.95
    r_ = (np.arange(NR, dtype=np.float32) + 0.5) / NR * rmax
    th_ = (np.arange(NTh, dtype=np.float32) + 0.5) / NTh * math.pi          # 0 = 위, π = 아래
    ph_ = np.arange(NP, dtype=np.float32) / NP * 2 * math.pi
    R_, T_, P_ = np.meshgrid(r_, th_, ph_, indexing="ij")
    sx = LIGHT[0] + R_ * np.sin(T_) * np.cos(P_)
    sy = LIGHT[1] + R_ * np.sin(T_) * np.sin(P_)
    sz = LIGHT[2] + R_ * np.cos(T_)
    sph = ndimage.map_coordinates(dens, [(sx + SPAN * 0.5) / H - 0.5, (sy + SPAN * 0.5) / H - 0.5, (sz - ZC + SPAN * 0.5) / H - 0.5],
                                  order=1, mode="constant")
    tau = np.cumsum(sph, axis=0) * SIGMA * (rmax / NR)
    tr = np.exp(-tau) / (R_ * R_ * 1.6 + 0.35)
    rx, ry, rz = WX - LIGHT[0], WY - LIGHT[1], WZ - LIGHT[2]
    rr = np.sqrt(rx * rx + ry * ry + rz * rz)
    th = np.arccos(np.clip(rz / (rr + 1e-5), -1, 1))
    ph = np.mod(np.arctan2(ry, rx), 2 * math.pi)
    return ndimage.map_coordinates(tr, [rr / rmax * NR - 0.5, th / math.pi * NTh - 0.5, ph / (2 * math.pi) * NP],
                                   order=1, mode="nearest").astype(np.float32)


def render(dens):
    # 위 빛(조금 왼쪽 위에서): 위에서 아래로 쌓인 짙기 — 옆으로 살짝 밀어 비스듬한 그늘
    tau_top = np.cumsum(dens[:, :, ::-1], axis=2)[:, :, ::-1] * SIGMA * H
    tau_top = ndimage.shift(tau_top, (2.0, -2.0, 0.0), order=1, mode="nearest")
    key = np.exp(-tau_top)
    amb = np.exp(-ndimage.gaussian_filter(dens, 3.0) * SIGMA * 0.45)      # 여러 번 산란 근사
    lit_key = key * 1.0 + amb * 0.16
    lit_glow = glow_light(dens)
    dc = to_camera(dens)
    kc = to_camera(lit_key)
    gc = to_camera(lit_glow)
    step_w = SPAN * 1.06 / (RN - 1)
    a = 1.0 - np.exp(-dc * SIGMA * step_w)
    trans = np.cumprod(np.concatenate([np.ones_like(a[:, :, :1]), 1.0 - a[:, :, :-1]], axis=2), axis=2)
    wgt = trans * a
    R = (wgt * kc).sum(axis=2)
    G = (wgt * gc).sum(axis=2)
    A = wgt.sum(axis=2)
    return np.stack([R, G, A], axis=-1).transpose(1, 0, 2)[::-1]


cells = args.grid * args.grid
t0 = time.time()
imgs = []
for i in range(cells):
    t = i / (cells - 1)
    imgs.append(render(density(t)))
    if i % 8 == 0:
        print("cell %d  %.1fs" % (i, time.time() - t0), flush=True)


def pct(im, c):
    m = im[..., 2] > 0.05
    return float(np.percentile(im[..., c][m] / im[..., 2][m], 99.0)) if m.any() else 0.0


rmax = max(pct(im, 0) for im in imgs) + 1e-5
gmax = max(pct(im, 1) for im in imgs) + 1e-5
OUT = args.cell
G_ = args.grid
atlas = np.zeros((G_ * OUT, G_ * OUT, 4), np.uint8)
for i, im in enumerate(imgs):
    a = im[..., 2]
    r = np.clip(im[..., 0] / np.maximum(a, 1e-4) / rmax, 0, 1)
    g = np.clip(im[..., 1] / np.maximum(a, 1e-4) / gmax, 0, 1)
    chans = []
    for ch in (r, g, np.zeros_like(a), np.clip(a, 0, 1)):
        chans.append(np.asarray(Image.fromarray((ch * 255 + 0.5).astype(np.uint8)).resize((OUT, OUT), Image.LANCZOS)))
    pix = np.stack(chans, axis=-1)
    pix[0, :, 3] = 0
    pix[:, 0, 3] = 0
    pix[-1, :, 3] = 0
    pix[:, -1, 3] = 0
    r0, c0 = divmod(i, G_)
    atlas[r0 * OUT:(r0 + 1) * OUT, c0 * OUT:(c0 + 1) * OUT] = pix
Image.fromarray(atlas, "RGBA").save(args.out)
print("saved", args.out, "%.1fs" % (time.time() - t0))
if args.preview:
    f = atlas.astype(np.float32) / 255.0
    rgb = f[..., 0:1] * np.array([0.56, 0.52, 0.47]) + f[..., 1:2] * np.array([1.0, 0.48, 0.14]) * 0.5 + 0.04
    bg = np.array([0.09, 0.09, 0.1])
    comp = rgb * f[..., 3:4] + bg * (1 - f[..., 3:4])
    Image.fromarray((np.clip(comp, 0, 1) * 255).astype(np.uint8)).save(args.preview, quality=88)
