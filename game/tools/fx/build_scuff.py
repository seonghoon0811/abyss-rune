"""처형 베기 자리(칼끝이 긁고 간 호) 그림 굽기(g1.3.58 이펙트 기준서 v1 §3-2 — L4 땅 자국 '긁힌 호').

대검을 앞쪽 300°로 휩쓸 때 칼끝이 땅을 스치며 남긴 자국: 바깥 반지름 근처에 둘레 방향으로 길게 긁힌 홈 여러 줄 +
홈 바깥으로 밀려난 흙(조금 밝고 높음) + 휩쓴 안쪽 땅이 쓸려 약간 어두움. 열(빛)은 없다 — 칼이 긁은 자국이지 터진 땅이 아님.
그림 아래(+Z) = 앞. 앞을 가운데로 ±150°만 남기고 뒤쪽 60°는 비운다.
출력(assets/fx/): scuff_albedo.png(RGB 색, A 덮임) · scuff_normal.png(OpenGL) · scuff_orm.png(R 가림, G 거칠기)
실행: python -I tools/fx/build_scuff.py --src /tmp/assets --out assets/fx [--preview /tmp/scuff.jpg]
"""
import argparse
import math
import os

import numpy as np
from PIL import Image
from scipy import ndimage

ap = argparse.ArgumentParser()
ap.add_argument("--src", default="/tmp/assets")
ap.add_argument("--out", required=True)
ap.add_argument("--size", type=int, default=1024)
ap.add_argument("--meters", type=float, default=10.4)   # 그림 한 변(m) — ground_impact.gd SCUFF_M와 같아야 함
ap.add_argument("--reach", type=float, default=4.4)     # 칼끝 반지름(m, balance skill_w length)
ap.add_argument("--seed", type=int, default=31)
ap.add_argument("--preview", default="")
args = ap.parse_args()

S, M, RCH = args.size, args.meters, args.reach
PX = M / S
rng = np.random.default_rng(args.seed)
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
X = (xx + 0.5) * PX - M * 0.5           # 오른쪽 +
Z = (yy + 0.5) * PX - M * 0.5           # 그림 아래 = 앞 +
R = np.sqrt(X * X + Z * Z)
A = np.arctan2(X, Z)                     # 앞(+Z) 0, 오른쪽 +


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def fbm(sig_list, amp_list):
    out = np.zeros((S, S), np.float32)
    for sg, a in zip(sig_list, amp_list):
        n = ndimage.gaussian_filter(rng.standard_normal((S, S)).astype(np.float32), sg, mode="wrap")
        out += n / (n.std() + 1e-6) * a
    return out


def load(path, mode="RGB"):
    return np.asarray(Image.open(path).convert(mode)).astype(np.float32) / 255.0


def tile(img, meters=2.0):
    h = img.shape[0]
    reps = int(math.ceil(M / meters)) + 1
    t = np.tile(img, (reps, reps) + ((1,) if img.ndim == 3 else ()))
    big = Image.fromarray((np.clip(t, 0, 1) * 255).astype(np.uint8))
    sc = meters / PX / h
    big = big.resize((int(t.shape[1] * sc), int(t.shape[0] * sc)), Image.LANCZOS)
    return np.asarray(big).astype(np.float32)[:S, :S] / 255.0


bg = os.path.join(args.src, "ph-ground/burned_ground_01/1k/burned_ground_01_")
diff = tile(load(bg + "diff_1k.jpg"))
disp = tile(load(bg + "disp_1k.jpg", "L"))

half = math.radians(150.0)
arc = smooth(half + 0.05, half - 0.35, np.abs(A))             # 앞 ±150° 안
# 긁힌 홈: 둘레 방향 줄 여러 개(반지름이 조금씩 흔들리고, 휘두른 끝쪽으로 갈수록 얕아짐)
grooves = np.zeros((S, S), np.float32)
ridge = np.zeros((S, S), np.float32)
# 첫 그림(가는 고른 원 9줄)은 컴퍼스로 그린 선처럼 보였다 → 5줄, 너비가 들쭉날쭉하고 군데군데 끊기며 가장자리가 깨짐
for i in range(5):
    r0 = RCH * rng.uniform(0.78, 1.0)
    a_start = rng.uniform(-half, -half * 0.4)
    a_end = rng.uniform(half * 0.25, half)
    wid = rng.uniform(0.035, 0.075) * (0.35 + 1.1 * np.clip(0.5 + fbm([16], [0.55]), 0, 1))
    rr = r0 + 0.1 * np.sin(A * rng.uniform(2, 4) + rng.uniform(0, 6.28)) + fbm([26, 6], [0.03, 0.008])
    d = np.abs(R - rr)
    gap = smooth(-0.15, 0.2, fbm([22], [0.5]))                         # 군데군데 칼이 떠서 끊김
    span = smooth(a_start - 0.1, a_start + 0.2, A) * smooth(a_end + 0.1, a_end - 0.3, A)
    depth = span * gap * rng.uniform(0.6, 1.0) * (0.5 + 0.5 * smooth(a_end, a_start, A))
    grooves = np.maximum(grooves, smooth(wid, wid * 0.25, d) * depth)
    ridge = np.maximum(ridge, np.exp(-((R - rr - wid * 2.0) / (wid * 1.6)) ** 2) * depth * (0.5 + 0.5 * np.clip(0.5 + fbm([5], [0.6]), 0, 1)))
# 흩어진 흙덩이·돌 부스러기(홈 바깥으로)
chunks = np.zeros((S, S), np.float32)
for j in range(160):
    a_ = rng.uniform(-half, half)
    r_ = RCH * rng.uniform(0.85, 1.2)
    px = (r_ * math.sin(a_) + M * 0.5) / PX
    py = (r_ * math.cos(a_) + M * 0.5) / PX
    rad = rng.uniform(0.012, 0.035) / PX
    x0, x1 = int(max(px - rad * 1.5, 0)), int(min(px + rad * 1.5, S))
    y0, y1 = int(max(py - rad * 1.5, 0)), int(min(py + rad * 1.5, S))
    if x1 <= x0 or y1 <= y0:
        continue
    sy, sx = np.mgrid[y0:y1, x0:x1]
    q = ((sx - px) ** 2 + (sy - py) ** 2 * rng.uniform(0.6, 1.4)) / (rad * rad)
    chunks[y0:y1, x0:x1] = np.maximum(chunks[y0:y1, x0:x1], np.clip(1.0 - q, 0, 1) ** 0.8 * rad * PX * 0.6)
# 휩쓴 안쪽: 흙이 바깥으로 쓸림(조금 어둡게)
swept = smooth(RCH * 0.35, RCH * 0.7, R) * smooth(RCH * 1.1, RCH * 0.85, R) * arc
height = -0.035 * grooves + 0.018 * ridge + chunks + (disp - 0.5) * 0.02
height *= arc
# 법선·가림
EXAG = 2.0
gy, gx = np.gradient(height * EXAG, PX)
nx, ny, nz = -gx, gy, np.ones_like(gx)
inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
normal = np.stack([nx * inv, ny * inv, nz * inv], axis=-1)
ao = np.ones((S, S), np.float32)
for sg, k in ((1.5, 6.0), (5.0, 3.0)):
    cav = ndimage.gaussian_filter(height, sg) - height
    ao *= np.clip(1.0 - cav * k / 0.03 * 0.35, 0.3, 1.0)
gray = diff.mean(axis=-1, keepdims=True)
col = (gray + (diff - gray) * 0.4) * 0.5
col *= (1.0 - 0.25 * swept * (0.7 + 0.3 * fbm([10], [1.0]).clip(-1, 1)))[..., None]
col *= (1.0 - 0.6 * grooves)[..., None]
col = col + np.array([0.2, 0.19, 0.17]) * 0.08 * ridge[..., None] + (chunks > 0.002)[..., None] * 0.015
col *= ao[..., None] ** 0.5
alpha = np.clip(np.maximum.reduce([grooves * 1.2, ridge, swept * 0.55, (chunks > 0.002) * 1.0]), 0, 1) * arc
alpha = ndimage.gaussian_filter(alpha, 1.2)

os.makedirs(args.out, exist_ok=True)


def save(name, arr, mode):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), mode).save(os.path.join(args.out, name))


save("scuff_albedo.png", np.concatenate([np.clip(col, 0, 1), alpha[..., None]], axis=-1), "RGBA")
save("scuff_normal.png", normal * 0.5 + 0.5, "RGB")
save("scuff_orm.png", np.stack([ao, np.full_like(ao, 0.9), np.zeros_like(ao)], axis=-1), "RGB")
print("saved", args.out)

if args.preview:
    Ld = np.array([-0.4, 0.5, 0.77])
    Ld /= np.linalg.norm(Ld)
    lam = np.clip((normal * Ld).sum(-1), 0, 1)
    base = np.array([0.33, 0.32, 0.3])
    shaded = col * (0.25 + 0.95 * lam[..., None]) * ao[..., None]
    shaded = shaded * alpha[..., None] + base * 0.5 * (1 - alpha[..., None])
    Image.fromarray((np.clip(shaded, 0, 1) * 255).astype(np.uint8)).save(args.preview, quality=90)
