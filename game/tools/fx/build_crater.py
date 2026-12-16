"""내려찍은 자리(패인 땅) 그림 굽기(g1.3.56 이펙트 기준 — 재료 '부서진 땅').

옛 방식(g1.3.53)은 빛나는 선만 그린 그림 한 장이었다 → 납작한 스티커처럼 보였다(성훈 님 12-16 18:00 지적).
이번에는 '높이'부터 만든다: 움푹 팬 그릇 + 솟은 테두리 + 바깥으로 길쭉한 판(보로노이 조각)으로 쪼개지며
판마다 다른 높이·기울기(부서져 들린 땅) + 판 사이 갈라진 틈 + 둘레에 흩어진 돌 부스러기.
높이에서 법선·가림(AO)을 계산하고, 색은 실사 질감(Poly Haven burned_ground_01, CC0)을 깔아 그을음·틈 어둠을 얹는다.
열(빛남)은 틈 바닥에만 — 가운데가 가장 뜨겁고 바깥 틈일수록 미지근하다(게임 셰이더가 시간에 따라 바깥부터 식힘).
용암 질감(ambientCG Lava004, CC0)으로 틈 속 빛을 얼룩지게(고른 선이 아니게) 한다.

출력(assets/fx/):
  crater_albedo.png  RGB 색, A 덮임(가장자리 들쭉날쭉하게 0)
  crater_normal.png  법선(OpenGL 방식, 초록 = 그림 위쪽)
  crater_orm.png     R 가림(AO), G 거칠기, B 금속(0)
  crater_heat.png    R 열(0~1: 클수록 늦게 식음), G 틈 속 용암 얼룩, B 틈 깊이, A 덮임
실행: python -I tools/fx/build_crater.py --src /tmp/assets --out assets/fx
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
ap.add_argument("--meters", type=float, default=8.4)    # 그림 한 변이 덮는 길이(게임에서 R 3.6m × 2.3)
ap.add_argument("--seed", type=int, default=11)
ap.add_argument("--preview", default="")
args = ap.parse_args()

S = args.size
M = args.meters
PX = M / S                       # 한 칸(m)
rng = np.random.default_rng(args.seed)

yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
X = (xx + 0.5) / S * 2.0 - 1.0     # -1..1 (오른쪽 +)
Y = 1.0 - (yy + 0.5) / S * 2.0     # -1..1 (그림 위 +)
RHO = np.sqrt(X * X + Y * Y)
ANG = np.arctan2(Y, X)


def load(path, size=None, mode="RGB"):
    im = Image.open(path).convert(mode)
    if size:
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def tile(img, reps):
    """질감을 reps번 깔아 S×S로(세계에서 1장 ≈ 2m)."""
    h = img.shape[0]
    t = np.tile(img, (reps + 1, reps + 1) + ((1,) if img.ndim == 3 else ()))
    big = Image.fromarray((np.clip(t, 0, 1) * 255).astype(np.uint8))
    big = big.resize((int(t.shape[1] * S / (h * reps)), int(t.shape[0] * S / (h * reps))), Image.LANCZOS)
    return np.asarray(big).astype(np.float32)[:S, :S] / 255.0


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def fbm(sig_list, amp_list):
    out = np.zeros((S, S), np.float32)
    for sg, a in zip(sig_list, amp_list):
        n = ndimage.gaussian_filter(rng.standard_normal((S, S)).astype(np.float32), sg, mode="wrap")
        out += n / (n.std() + 1e-6) * a
    return out


reps = max(1, round(M / 2.0))
bg = os.path.join(args.src, "ph-ground/burned_ground_01/1k/burned_ground_01_")
diff = tile(load(bg + "diff_1k.jpg"), reps)
disp = tile(load(bg + "disp_1k.jpg", mode="L"), reps)
lava = tile(load(os.path.join(args.src, "acg-more3/Lava004/1K-JPG/Lava004_1K-JPG_Emission.jpg"), mode="L"), reps)

# ---------------------------------------------------------------- 1. 판(보로노이) — 고리마다 씨앗, 바깥으로 길쭉하게
rings = [(0.0, 1), (0.15, 5), (0.32, 8), (0.52, 11), (0.74, 14), (0.98, 17)]
seeds = []
for r0, n in rings:
    off = rng.uniform(0, 2 * math.pi)
    for i in range(n):
        a = off + 2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / n
        r = r0 + rng.uniform(-0.04, 0.04) if r0 > 0 else 0.0
        seeds.append((r * math.cos(a), r * math.sin(a)))
seeds = np.array(seeds, np.float32)
K = len(seeds)
# 점마다 '바깥 방향' 기준으로 반지름 쪽 거리를 줄여 잼 → 바깥으로 길쭉한 조각(방사형 균열)
ux = X / (RHO + 1e-4)
uy = Y / (RHO + 1e-4)
warp = fbm([26, 6], [0.008, 0.003])
WXp = X + warp
WYp = Y + np.roll(warp, 97, axis=0)
F1 = np.full((S, S), 9.0, np.float32)
F2 = np.full((S, S), 9.0, np.float32)
ID = np.zeros((S, S), np.int32)
for k in range(K):
    dx = WXp - seeds[k, 0]
    dy = WYp - seeds[k, 1]
    rad_c = dx * ux + dy * uy
    tan_c = -dx * uy + dy * ux
    d = np.sqrt((rad_c * 0.32) ** 2 + tan_c ** 2)
    closer = d < F1
    F2 = np.where(closer, F1, np.minimum(F2, d))
    ID = np.where(closer, k, ID)
    F1 = np.where(closer, d, F1)
edge = F2 - F1                                     # 조각 경계까지 거리(대략)

# ---------------------------------------------------------------- 2. 높이(m)
inner = 0.44
bowl = -0.24 * np.clip(1.0 - (RHO / inner) ** 2, 0.0, 1.0) ** 1.6
rim = 0.075 * np.exp(-((RHO - 0.5) / 0.1) ** 2)
# 조각마다 들림 높이·기울기(부서져 들린 땅) — 가운데 가까울수록 크게
cell_h = rng.uniform(-1.0, 1.0, K).astype(np.float32)
cell_tx = rng.uniform(-1.0, 1.0, K).astype(np.float32)
cell_ty = rng.uniform(-1.0, 1.0, K).astype(np.float32)
lift = 0.085 * np.clip(1.15 - RHO * 1.2, 0.0, 1.0)
cx = seeds[ID, 0]
cy = seeds[ID, 1]
# 바깥쪽 모서리가 들리게(밖으로 밀려난 판) + 무작위 기울기
outward = ((X - cx) * ux + (Y - cy) * uy)
plates = lift * (cell_h[ID] * 0.6 + outward * 9.0 * (0.6 + 0.4 * cell_tx[ID]) + (X - cx) * cell_tx[ID] * 3.0 + (Y - cy) * cell_ty[ID] * 3.0)
damage = smooth(0.92, 0.6, RHO)                    # 부서진 범위(바깥은 멀쩡)
# 틈: 경계 가까이 좁고 깊은 골. 가운데일수록 넓고 깊다
w = (0.014 * (1.0 - RHO) + 0.0035) * (0.55 + 0.9 * np.clip(0.5 + fbm([40], [0.5]), 0, 1))
crack = smooth(w, 0.0, edge) * damage
crack_deep = smooth(w * 0.45, 0.0, edge) * damage
# 바깥으로 뻗는 몇 줄기 긴 금(테두리 밖까지)
spokes = np.zeros((S, S), np.float32)
for i in range(9):
    a0 = rng.uniform(0, 2 * math.pi)
    length = rng.uniform(0.82, 0.98)
    wig = fbm([34], [0.025])
    da = np.angle(np.exp(1j * (ANG - a0 - wig * (RHO + 0.2))))
    dist = np.abs(da) * RHO
    wid = 0.0055 * (1.0 - RHO / length).clip(0, 1) + 0.0012
    spokes = np.maximum(spokes, smooth(wid, 0.0, dist) * smooth(length, length - 0.25, RHO) * smooth(0.3, 0.45, RHO))
crack = np.maximum(crack, spokes)
crack_deep = np.maximum(crack_deep, spokes * 0.7)
# 돌 부스러기(테두리 둘레에 많이)
rubble = np.zeros((S, S), np.float32)
nrub = 420
rr_ = np.clip(rng.normal(0.52, 0.17, nrub), 0.08, 0.95)
aa_ = rng.uniform(0, 2 * math.pi, nrub)
for r_, a_ in zip(rr_, aa_):
    px = (r_ * math.cos(a_) + 1) * 0.5 * S
    py = (1 - (r_ * math.sin(a_) + 1) * 0.5) * S
    rad_px = rng.uniform(0.012, 0.06) / PX * (1.2 - r_ * 0.6)
    x0, x1 = int(max(px - rad_px * 1.5, 0)), int(min(px + rad_px * 1.5, S))
    y0, y1 = int(max(py - rad_px * 1.5, 0)), int(min(py + rad_px * 1.5, S))
    if x1 <= x0 or y1 <= y0:
        continue
    sub_y, sub_x = np.mgrid[y0:y1, x0:x1]
    q = ((sub_x - px) ** 2 * rng.uniform(0.6, 1.4) + (sub_y - py) ** 2) / (rad_px * rad_px)
    bump = np.clip(1.0 - q, 0, 1) ** 0.6 * rad_px * PX * 0.8
    rubble[y0:y1, x0:x1] = np.maximum(rubble[y0:y1, x0:x1], bump)
height = (bowl + rim) * damage + plates * damage - 0.06 * crack - 0.05 * crack_deep * (1.2 - RHO) + rubble
height += (disp - 0.5) * 0.03 + fbm([3, 1.2], [0.003, 0.0015])

# ---------------------------------------------------------------- 3. 법선·가림
EXAG = 1.8      # 쿼터뷰에서 읽히게 기울기를 조금 과장
gy, gx = np.gradient(height * EXAG, PX)
# 그림 좌표: x 오른쪽, y 아래(행) → 위쪽 기울기는 -gy
nx = -gx
ny = gy          # OpenGL(초록 = 그림 위쪽): 높이가 위로 갈수록 커지면 법선이 아래쪽(-) → +gy(행 기준)
nz = np.ones_like(nx)
inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
normal = np.stack([nx * inv, ny * inv, nz * inv], axis=-1)
ao = np.ones((S, S), np.float32)
for sg, k in ((2.0, 6.0), (7.0, 3.5), (22.0, 1.6)):
    cav = ndimage.gaussian_filter(height, sg) - height
    ao *= np.clip(1.0 - cav * k / 0.05 * 0.35, 0.25, 1.0)
ao = np.clip(ao, 0.2, 1.0)

# ---------------------------------------------------------------- 4. 색
gray = diff.mean(axis=-1, keepdims=True)
col = gray + (diff - gray) * 0.4                        # 잿빛 세계(채도 낮춤)
col = col * 0.5                                         # 게임 바닥 밝기(질감 × 0.5 안팎)에 맞춤 — 둘레보다 밝으면 '하얀 원판'이 된다
soot = smooth(0.62, 0.05, RHO) * (0.8 + 0.2 * fbm([18], [1.0]).clip(-1, 1))
col *= (1.0 - 0.72 * soot)[..., None]                   # 가운데 그을음
dust_ring = np.exp(-((RHO - 0.72) / 0.12) ** 2) * (0.6 + 0.4 * fbm([12], [1.0]).clip(-1, 1))
col = col * (1.0 - 0.18 * dust_ring[..., None]) + np.array([0.2, 0.19, 0.17]) * 0.18 * dust_ring[..., None]
cell_tint = rng.uniform(0.82, 1.12, K).astype(np.float32)[ID]
col *= np.where(damage[..., None] > 0.01, (1.0 + (cell_tint - 1.0) * damage)[..., None], 1.0)
col *= (1.0 - 0.85 * crack)[..., None]                  # 틈 속은 깊은 어둠
col *= ao[..., None] ** 0.6
col = col + (rubble > 0.002)[..., None] * 0.02
alpha = smooth(1.0, 0.5, RHO + fbm([16, 5], [0.06, 0.025])) ** 1.3
alpha = np.maximum(alpha, smooth(0.0, 0.5, spokes) * smooth(1.0, 0.9, RHO))

# ---------------------------------------------------------------- 5. 열(틈 속 빛)
heat_r = 0.25 + 0.75 * smooth(0.85, 0.0, RHO) ** 1.4           # 가운데가 가장 늦게 식음
core = smooth(0.12, 0.0, RHO) * smooth(0.0, 1.0, ao * 0.0 + 1.0)
heat = np.maximum(np.maximum(crack_deep, crack * 0.8) * heat_r, core * 0.98)
heat = heat * (0.65 + 0.35 * np.clip(lava * 1.4, 0, 1))
heat = np.maximum(ndimage.gaussian_filter(heat, 1.0), ndimage.gaussian_filter(heat, 6.0) * 0.55)   # 틈 둘레 땅도 조금 달아오름(빛이 번짐)
lava_mix = np.clip(lava * 1.2, 0, 1)

# ---------------------------------------------------------------- 저장
os.makedirs(args.out, exist_ok=True)


def save(name, arr, mode):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), mode).save(os.path.join(args.out, name))


save("crater_albedo.png", np.concatenate([np.clip(col, 0, 1), alpha[..., None]], axis=-1), "RGBA")
save("crater_normal.png", normal * 0.5 + 0.5, "RGB")
rough = np.clip(0.86 + 0.1 * crack - 0.05 * soot, 0, 1)
save("crater_orm.png", np.stack([ao, rough, np.zeros_like(ao)], axis=-1), "RGB")
save("crater_heat.png", np.stack([heat, lava_mix, crack_deep, alpha], axis=-1), "RGBA")
print("saved", args.out)

if args.preview:
    # 확인용: 위·왼쪽에서 오는 빛으로 칠해 보기 + 열을 주황으로
    L = np.array([-0.4, 0.5, 0.77])
    L /= np.linalg.norm(L)
    lam = np.clip((normal * L).sum(-1), 0, 1)
    base = np.array([0.33, 0.32, 0.3])
    shaded = col * (0.25 + 0.95 * lam[..., None]) * ao[..., None]
    shaded = shaded * alpha[..., None] + base * 0.5 * (1 - alpha[..., None])
    glow = np.clip(heat, 0, 1)[..., None] * np.array([1.0, 0.45, 0.1]) * 1.6
    Image.fromarray((np.clip(shaded + glow, 0, 1) * 255).astype(np.uint8)).save(args.preview, quality=90)
