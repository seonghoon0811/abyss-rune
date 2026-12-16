"""대지 가르기 자리(찢어진 땅) 그림 굽기(g1.3.58 이펙트 기준서 v1 §3-1 — 재료 '부서진 땅', 묶음 '찢어지는 땅').

옛 방식(g1.3.53)은 부채꼴 안에 빛나는 선을 그린 그림 한 장이었다(성훈 님 12-16 18:00 「이미지로만 대충 붙인 것 같다」).
도약 내려찍기(build_crater.py)처럼 '높이'부터 만든다. 칼을 박은 자리(v 0)에서 앞으로 길게:
  가운데 깊은 V자 골(앞으로 갈수록 넓고 깊게) + 양옆으로 밀려 올라간 둔덕 + 골 쪽 모서리가 들린 판(보로노이, 골 방향으로 길쭉)
  + 골에서 앞·바깥으로 갈라져 나가는 가지 틈 + 끝에서 터져 패인 자리 + 둔덕·끝에 흩어진 돌 부스러기.
높이에서 법선·가림(AO)을 계산하고, 색은 실사 질감(Poly Haven burned_ground_01, CC0)에 그을음·틈 어둠을 얹는다.
열은 골 바닥·가지 틈에만. 칼 박은 쪽이 먼저 열려 먼저 식도록 앞쪽일수록 열을 조금 높게(게임 셰이더가 앞으로 번지며 열고 식힘).

좌표: 그림 가로 = 칼 방향의 옆(왼쪽 → 오른쪽), 그림 세로 = 위(박은 자리 뒤) → 아래(끝). 게임에서 그림 아래 = 앞(+Z).
출력(assets/fx/): rip_albedo.png(RGB 색, A 덮임) · rip_normal.png(OpenGL) · rip_orm.png(R 가림, G 거칠기) · rip_heat.png(R 열, G 용암 얼룩, B 깊이, A 덮임)
실행: python -I tools/fx/build_rip.py --src /tmp/assets --out assets/fx [--preview /tmp/rip.jpg]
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
ap.add_argument("--width", type=float, default=6.4)     # 옆 너비(m) — ground_impact.gd RIP_W와 같아야 함
ap.add_argument("--length", type=float, default=8.0)    # 앞 길이(m) — RIP_L
ap.add_argument("--back", type=float, default=0.5)      # 박은 자리 뒤로 남기는 길이(m) — RIP_BACK
ap.add_argument("--px", type=float, default=0.0084)     # 한 칸(m)
ap.add_argument("--seed", type=int, default=23)
ap.add_argument("--preview", default="")
args = ap.parse_args()

W, L, B, PX = args.width, args.length, args.back, args.px
NX = int(round(W / PX / 8)) * 8
NY = int(round(L / PX / 8)) * 8
PX = W / NX
rng = np.random.default_rng(args.seed)

yy, xx = np.mgrid[0:NY, 0:NX].astype(np.float32)
U = (xx + 0.5) * PX - W * 0.5          # 옆(m), 오른쪽 +
V = (yy + 0.5) * (L / NY) - B          # 앞(m), 박은 자리 0, 그림 아래로 갈수록 +
VL = L - B                             # 앞으로 뻗은 길이
VN = np.clip(V / VL, 0.0, 1.0)


def load(path, mode="RGB"):
    return np.asarray(Image.open(path).convert(mode)).astype(np.float32) / 255.0


def tile(img, meters=2.0):
    """질감 한 장 = meters m로 깔기."""
    h = img.shape[0]
    rx = int(math.ceil(W / meters)) + 1
    ry = int(math.ceil(L / meters)) + 1
    t = np.tile(img, (ry, rx) + ((1,) if img.ndim == 3 else ()))
    big = Image.fromarray((np.clip(t, 0, 1) * 255).astype(np.uint8))
    scale = meters / PX / h
    big = big.resize((int(t.shape[1] * scale), int(t.shape[0] * scale)), Image.LANCZOS)
    return np.asarray(big).astype(np.float32)[:NY, :NX] / 255.0


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def fbm(sig_list, amp_list):
    out = np.zeros((NY, NX), np.float32)
    for sg, a in zip(sig_list, amp_list):
        n = ndimage.gaussian_filter(rng.standard_normal((NY, NX)).astype(np.float32), sg, mode="wrap")
        out += n / (n.std() + 1e-6) * a
    return out


bg = os.path.join(args.src, "ph-ground/burned_ground_01/1k/burned_ground_01_")
diff = tile(load(bg + "diff_1k.jpg"))
disp = tile(load(bg + "disp_1k.jpg", "L"))
lava = tile(load(os.path.join(args.src, "acg-more3/Lava004/1K-JPG/Lava004_1K-JPG_Emission.jpg"), "L"))

# ---------------------------------------------------------------- 1. 골 가운데 줄(구불구불)
vv = np.linspace(-B, L - B, NY).astype(np.float32)
wig = np.zeros_like(vv)
for f, a in ((0.55, 0.16), (1.3, 0.07), (3.1, 0.03)):
    wig += a * np.sin(vv * f * 2.0 + rng.uniform(0, 6.28))
wig *= np.clip(vv / 1.0, 0.0, 1.0)                     # 박은 자리는 칼끝 바로 앞
C = wig[:, None] * np.ones((1, NX), np.float32)
DU = U - C                                             # 골 가운데까지 옆 거리(부호 있음)
AD = np.abs(DU)
tw = 0.05 + 0.055 * np.clip(V, 0, None)                # 골 반너비: 0.05 → 끝 약 0.43m
tw = tw * (0.8 + 0.4 * np.clip(0.5 + fbm([30], [0.5]), 0, 1))
band = (0.34 + 0.15 * np.clip(V, 0, None)) * (0.85 + 0.3 * np.clip(0.5 + fbm([40], [0.5]), 0, 1))   # 부서진 띠 반너비: 0.34 → 약 1.4m(들쭉날쭉)
TIP_V = VL - 1.25                                      # 끝에서 터진 자리(큰 바위가 들린 곳)
alive = smooth(-0.35, 0.15, V) * smooth(TIP_V + 0.55, TIP_V + 0.05, V)

# ---------------------------------------------------------------- 2. 판(보로노이) — 골 방향(앞)으로 길쭉
seeds = []
for v0 in np.arange(0.2, VL, 0.5):
    bw = 0.34 + 0.15 * v0
    for side in (-1, 1):
        n = 1 + int(bw / 0.5)
        for i in range(n):
            u = side * (0.12 + (i + rng.uniform(0.1, 0.9)) / n * bw)
            seeds.append((u + float(np.interp(v0, vv, wig)), v0 + rng.uniform(-0.15, 0.15)))
seeds = np.array(seeds, np.float32)
K = len(seeds)
warp = fbm([22, 6], [0.03, 0.01])
WU = U + warp
WV = V + np.roll(warp, 131, axis=1)
F1 = np.full((NY, NX), 99.0, np.float32)
F2 = np.full((NY, NX), 99.0, np.float32)
ID = np.zeros((NY, NX), np.int32)
for k in range(K):
    d = np.sqrt((WU - seeds[k, 0]) ** 2 + ((WV - seeds[k, 1]) * 0.55) ** 2)
    closer = d < F1
    F2 = np.where(closer, F1, np.minimum(F2, d))
    ID = np.where(closer, k, ID)
    F1 = np.where(closer, d, F1)
edge = F2 - F1
side_k = np.sign(seeds[:, 0] - np.interp(seeds[:, 1], vv, wig)).astype(np.float32)
same_side = (np.sign(DU) == side_k[ID])                # 골 건너편 칸이 이쪽에 걸치지 않게
damage = smooth(1.0, 0.72, AD / band) * alive

# ---------------------------------------------------------------- 3. 높이(m)
depth = 0.12 + 0.05 * np.clip(V, 0, None)             # 골 깊이: 0.12 → 약 0.5m
trench = -depth * smooth(tw, 0.0, AD) ** 0.75
berm = 0.06 * np.sqrt(VN) * np.exp(-((AD - tw * 1.8) / (0.25 + 0.08 * np.clip(V, 0, None))) ** 2)
# 판: 골 쪽 모서리가 들림(경첩은 바깥쪽) + 칸마다 다른 높이·기울기
cell_h = rng.uniform(-1.0, 1.0, K).astype(np.float32)
cell_t = rng.uniform(0.5, 1.2, K).astype(np.float32)
cell_r = rng.uniform(-1.0, 1.0, K).astype(np.float32)
toward = np.clip(1.0 - (AD - tw) / np.maximum(band - tw, 0.05), 0.0, 1.0)
lift = (0.035 + 0.075 * VN) * damage * same_side
plates = lift * (toward ** 1.2 * 2.2 * cell_t[ID] + cell_h[ID] * 0.35 + (V - seeds[ID, 1]) * cell_r[ID] * 0.9)
crack_w = (0.006 + 0.006 * VN) * (0.6 + 0.8 * np.clip(0.5 + fbm([28], [0.5]), 0, 1))
plate_crack = smooth(crack_w, 0.0, edge) * damage * smooth(tw * 0.9, tw * 1.4, AD)
plate_deep = smooth(crack_w * 0.45, 0.0, edge) * damage * smooth(tw * 0.9, tw * 1.4, AD)

# 가지 틈: 골의 여러 자리에서 앞·바깥으로(부채꼴 56° 안쪽). 매끈한 곡선은 머리카락처럼 보였다 → 각진 꺾은선 4~6마디
def seg_dist(pu, pv, au, av, bu, bv):
    du, dv = bu - au, bv - av
    t = np.clip(((pu - au) * du + (pv - av) * dv) / (du * du + dv * dv + 1e-9), 0.0, 1.0)
    return np.sqrt((pu - au - t * du) ** 2 + (pv - av - t * dv) ** 2), t


branch = np.zeros((NY, NX), np.float32)
branch_root = np.zeros((NY, NX), np.float32)
for i in range(9):
    v0 = rng.uniform(0.8, VL - 1.4)
    side = -1 if i % 2 == 0 else 1
    ang = math.radians(rng.uniform(25, 60)) * side
    ln = rng.uniform(0.8, 1.8) * (0.6 + 0.5 * v0 / VL)
    pu0, pv0 = float(np.interp(v0, vv, wig)), v0
    nseg = rng.integers(4, 7)
    acc = 0.0
    for k in range(nseg):
        a = ang + math.radians(rng.uniform(-28, 28))
        sl = ln / nseg * rng.uniform(0.7, 1.3)
        pu1, pv1 = pu0 + math.sin(a) * sl, pv0 + math.cos(a) * sl
        x0 = int(max((min(pu0, pu1) - 0.1 + W * 0.5) / PX, 0)); x1 = int(min((max(pu0, pu1) + 0.1 + W * 0.5) / PX, NX))
        y0 = int(max((min(pv0, pv1) - 0.1 + B) / (L / NY), 0)); y1 = int(min((max(pv0, pv1) + 0.1 + B) / (L / NY), NY))
        if x1 > x0 and y1 > y0:
            d, t = seg_dist(U[y0:y1, x0:x1], V[y0:y1, x0:x1], pu0, pv0, pu1, pv1)
            f = (acc + t * sl) / ln                    # 뿌리 0 → 끝 1
            wid = 0.02 * (1.0 - f) + 0.004
            line = smooth(wid, 0.0, d) * np.clip(1.15 - f, 0, 1)
            branch[y0:y1, x0:x1] = np.maximum(branch[y0:y1, x0:x1], line)
            branch_root[y0:y1, x0:x1] = np.maximum(branch_root[y0:y1, x0:x1], line * np.clip(1.0 - f * 1.6, 0, 1))
        acc += sl
        pu0, pv0 = pu1, pv1
branch *= alive
branch_root *= alive

# 끝에서 터진 자리(큰 바위가 들린 곳)
tip_v = TIP_V
tip_u = float(np.interp(tip_v, vv, wig))
TR = np.sqrt((U - tip_u) ** 2 + ((V - tip_v) * 0.9) ** 2)
tip_bowl = -0.2 * np.clip(1.0 - (TR / 1.05) ** 2, 0, 1) ** 1.5
tip_rim = 0.08 * np.exp(-((TR - 1.1) / 0.24) ** 2)
TA = np.arctan2(V - tip_v, U - tip_u)
tip_spokes = np.zeros_like(TR)
for i in range(7):
    a0 = rng.uniform(-math.pi, math.pi)
    da = np.angle(np.exp(1j * (TA - a0 - fbm([20], [0.15]))))
    tip_spokes = np.maximum(tip_spokes, smooth(0.012, 0.0, np.abs(da) * TR) * smooth(1.6, 1.0, TR) * smooth(0.25, 0.5, TR))
tip_dmg = smooth(1.5, 1.0, TR)

# 돌 부스러기(둔덕·끝에 많이, 앞쪽으로 치우침)
rubble = np.zeros((NY, NX), np.float32)
for j in range(300):
    if rng.uniform() < 0.3:
        r_ = abs(rng.normal(1.1, 0.4))
        a_ = rng.uniform(0, 2 * math.pi)
        pu_, pv_ = tip_u + r_ * math.cos(a_), tip_v + r_ * math.sin(a_) * 1.1
    else:
        pv_ = rng.uniform(0.2, VL - 0.3)
        bw = 0.34 + 0.15 * pv_
        pu_ = float(np.interp(pv_, vv, wig)) + rng.choice([-1, 1]) * abs(rng.normal(0.5, 0.35)) * bw
    px = (pu_ + W * 0.5) / PX
    py = (pv_ + B) / (L / NY)
    rad_px = rng.uniform(0.01, 0.04) / PX
    x0, x1 = int(max(px - rad_px * 1.5, 0)), int(min(px + rad_px * 1.5, NX))
    y0, y1 = int(max(py - rad_px * 1.5, 0)), int(min(py + rad_px * 1.5, NY))
    if x1 <= x0 or y1 <= y0:
        continue
    sy, sx = np.mgrid[y0:y1, x0:x1]
    q = ((sx - px) ** 2 * rng.uniform(0.6, 1.4) + (sy - py) ** 2) / (rad_px * rad_px)
    ang_ = np.arctan2(sy - py, sx - px)
    jag = 1.0 + 0.35 * np.sin(ang_ * rng.integers(3, 6) + rng.uniform(0, 6.28))   # 각진 돌(둥근 혹이 물집처럼 보였다)
    bump = np.clip(1.0 - q * jag, 0, 1) ** 0.9 * rad_px * PX * 0.6
    rubble[y0:y1, x0:x1] = np.maximum(rubble[y0:y1, x0:x1], bump)
rubble *= np.clip(alive + tip_dmg, 0, 1)

crack = np.maximum(np.maximum(plate_crack, branch), tip_spokes * tip_dmg)
trench_m = smooth(tw * 1.1, 0.0, AD) * alive
height = trench + berm * alive + plates + (tip_bowl + tip_rim) * tip_dmg
height += -0.05 * crack - 0.04 * np.maximum(plate_deep, branch * 0.7) + rubble
height += (disp - 0.5) * 0.03 + fbm([3, 1.2], [0.003, 0.0015])

# ---------------------------------------------------------------- 4. 법선·가림
EXAG = 1.8
gy, gx = np.gradient(height * EXAG, PX)
nx = -gx
ny = gy
nz = np.ones_like(nx)
inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
normal = np.stack([nx * inv, ny * inv, nz * inv], axis=-1)
ao = np.ones((NY, NX), np.float32)
for sg, k in ((2.0, 6.0), (7.0, 3.5), (22.0, 1.6)):
    cav = ndimage.gaussian_filter(height, sg) - height
    ao *= np.clip(1.0 - cav * k / 0.05 * 0.35, 0.25, 1.0)
ao = np.clip(ao, 0.2, 1.0)

# ---------------------------------------------------------------- 5. 색
gray = diff.mean(axis=-1, keepdims=True)
col = (gray + (diff - gray) * 0.4) * 0.5
soot = np.clip(smooth(0.9, 0.0, AD / band) * alive * (0.55 + 0.45 * VN) + smooth(1.2, 0.2, TR) * 0.9, 0, 1)
soot *= (0.8 + 0.2 * fbm([16], [1.0]).clip(-1, 1))
col *= (1.0 - 0.62 * soot)[..., None]
dust = np.exp(-((AD / band - 1.0) / 0.25) ** 2) * alive * (0.6 + 0.4 * fbm([12], [1.0]).clip(-1, 1))
col = col * (1.0 - 0.06 * dust[..., None]) + np.array([0.2, 0.19, 0.17]) * 0.05 * dust[..., None]   # 바깥 흙먼지 테(세면 잿빛 테두리처럼 보였다 — g1.3.58 캡처)
cell_tint = rng.uniform(0.82, 1.12, K).astype(np.float32)[ID]
col *= (1.0 + (cell_tint - 1.0) * damage)[..., None]
col *= (1.0 - 0.88 * np.maximum(crack, trench_m))[..., None]
col *= (1.0 - 0.5 * smooth(tw * 2.2, tw, AD) * alive)[..., None]   # 골 둘레 벽면 그늘
col *= ao[..., None] ** 0.6
col = col + (rubble > 0.002)[..., None] * 0.02
env = np.maximum(smooth(1.15, 0.75, AD / band + fbm([14, 5], [0.08, 0.03])) * alive, tip_dmg * smooth(1.55, 1.1, TR))
alpha = np.maximum(env, smooth(0.0, 0.5, branch)) ** 1.2

# ---------------------------------------------------------------- 6. 열
heat_v = 0.62 + 0.38 * VN                               # 앞일수록 늦게 식음(칼 박은 쪽이 먼저 열렸으니 먼저 식는다)
trench_deep = smooth(tw * 0.32, 0.0, AD) * alive        # 골 바닥(좁게) — 넓게 칠하면 '빛나는 강'이 된다(첫 그림)
seg_n = ndimage.gaussian_filter1d(rng.standard_normal(NY).astype(np.float32), 22)
seg_n = seg_n / (seg_n.std() + 1e-6)
patch = (0.22 + 0.78 * smooth(-0.2, 0.9, seg_n))[:, None]   # 골 속 불이 마디마디 끊김(어떤 마디는 잿불만)
heat = np.maximum.reduce([trench_deep * heat_v * patch, branch_root * 0.42, plate_deep * 0.22 * toward,
                          tip_spokes * tip_dmg * 0.4, smooth(0.3, 0.0, TR) * smooth(0.25, 0.75, lava) * 0.9])
heat = heat * (0.65 + 0.35 * np.clip(lava * 1.4, 0, 1))
heat = np.maximum(ndimage.gaussian_filter(heat, 1.0), ndimage.gaussian_filter(heat, 6.0) * 0.4)
lava_mix = np.clip(lava * 1.2, 0, 1)
depth_m = np.clip(-np.minimum(height, 0) / 0.5, 0, 1)

# ---------------------------------------------------------------- 저장
os.makedirs(args.out, exist_ok=True)


def save(name, arr, mode):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), mode).save(os.path.join(args.out, name))


save("rip_albedo.png", np.concatenate([np.clip(col, 0, 1), alpha[..., None]], axis=-1), "RGBA")
save("rip_normal.png", normal * 0.5 + 0.5, "RGB")
rough = np.clip(0.86 + 0.1 * crack - 0.05 * soot, 0, 1)
save("rip_orm.png", np.stack([ao, rough, np.zeros_like(ao)], axis=-1), "RGB")
save("rip_heat.png", np.stack([heat, lava_mix, depth_m, alpha], axis=-1), "RGBA")
print("saved", args.out, NX, NY)

if args.preview:
    Ld = np.array([-0.4, 0.5, 0.77])
    Ld /= np.linalg.norm(Ld)
    lam = np.clip((normal * Ld).sum(-1), 0, 1)
    base = np.array([0.33, 0.32, 0.3])
    shaded = col * (0.25 + 0.95 * lam[..., None]) * ao[..., None]
    shaded = shaded * alpha[..., None] + base * 0.5 * (1 - alpha[..., None])
    glow = np.clip(heat, 0, 1)[..., None] * np.array([1.0, 0.45, 0.1]) * 1.6
    Image.fromarray((np.clip(shaded + glow, 0, 1) * 255).astype(np.uint8)).save(args.preview, quality=90)
