"""벼린 쇠의 결(g1.3.938): 얕고 넓은 망치 자국 · 긁힌 줄 · 녹이 파먹은 자리. 이어 붙는 512 한 장씩.
전에 쓰던 hero_mh_iron_nor는 동그란 돌기를 고르게 흩은 그림이라, 적의 투구와 어깨판이 구슬을 박은 은빛 점토로 보였다.
쓰는 법: python3 tools/assets/forged_iron_tex.py  (assets/textures/forged_iron_{nor,diff}.jpg)"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

N = 512
rng = np.random.default_rng(938)


def soft(s):
    a = gaussian_filter(rng.standard_normal((N, N)), s, mode="wrap")
    return (a - a.mean()) / a.std()


yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
bend = np.stack([xx + soft(14) * 7, yy + soft(14) * 7], -1) % N
# 망치 자국: 크기가 저마다 다른 얕은 접시가 서로를 깎아 먹는다
pts = rng.random((150, 2)) * N
tree = cKDTree(pts, boxsize=N)
d, idx = tree.query(bend.reshape(-1, 2), k=2)
d = d.reshape(N, N, 2)
idx = idx.reshape(N, N, 2)[..., 0]
deep = rng.uniform(0.3, 1.0, len(pts))[idx]
dish = np.minimum(d[..., 0] / 30.0, 1.0) ** 2 * deep
height = gaussian_filter(dish, 1.6, mode="wrap") * 2.4 + soft(26) * 0.35 + soft(1.2) * 0.05
# 녹이 파먹은 자리: 몇 군데에 몰려 있다
rot = np.clip(soft(22) * 0.6 + soft(7) * 0.45 - 0.75, 0, 1)
pit = np.clip(soft(1.8) - 0.4, 0, 1) * rot
height -= pit * 1.3
# 긁힌 줄: 짧고 길고, 대개 한쪽으로 쏠린다
cut = np.zeros((N, N))
for _ in range(210):
    a = rng.normal(0.35, 0.45) if rng.random() < 0.75 else rng.uniform(0, np.pi)
    x, y = rng.random(2) * N
    ln = rng.uniform(12, 110)
    t = np.linspace(0, 1, int(ln * 2))
    px = (x + np.cos(a) * ln * t + np.sin(t * 3) * 2).astype(int) % N
    py = (y + np.sin(a) * ln * t).astype(int) % N
    cut[py, px] = np.maximum(cut[py, px], np.sin(t * np.pi) * rng.uniform(0.3, 1.0))
cut = gaussian_filter(cut, 0.6, mode="wrap")
height -= cut * 0.55
gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 1.9
gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 1.9
nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1.0)
nor = np.stack([-gx * nz, gy * nz, nz], -1) * 0.5 + 0.5
Image.fromarray((np.clip(nor, 0, 1) * 255).astype(np.uint8)).save("assets/textures/forged_iron_nor.jpg", quality=88)
# 색(곱하는 그림, 평균 0.7쯤): 닳은 데는 밝고, 골과 녹은 어둡고 붉은 흙빛
tone = 0.66 + soft(30) * 0.07 + soft(5) * 0.045 + (dish - dish.mean()) * 0.30 + cut * 0.22
rust = np.clip(rot * 0.75 + pit * 1.4 + np.clip(soft(3), 0, 1) * rot * 0.5, 0, 1)[..., None]
col = np.repeat(np.clip(tone, 0.2, 1)[..., None], 3, -1) * np.array([1.0, 0.985, 0.96])
col = col * (1 - rust * 0.85) + np.array([0.34, 0.185, 0.105]) * (0.6 + 0.5 * tone[..., None]) * rust * 0.85
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save("assets/textures/forged_iron_diff.jpg", quality=86)
