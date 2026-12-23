"""입체 이펙트(fx_volume.gdshader)가 쓰는 이어지는 3D 잡음 64³.

R = 뭉게(뒤집은 보로노이 세 겹 — 연기·불덩이 겉의 꽃양배추 결)  G = 결(매끈한 잡음 세 겹 — 불길이 흐르는 결)
출력은 64장을 8×8로 편 그림 한 장(512²). 고도가 3D 텍스처로 들여온다(.import의 importer="3d_texture").
쓰기: python3 tools/fx/noise3d_bake.py --out assets/fx
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

N = 64


def worley(rng, cells):
    g = np.stack(np.meshgrid(*[np.arange(cells)] * 3, indexing="ij"), -1).reshape(-1, 3)
    pts = (g + rng.random(g.shape)) / cells
    ax = (np.arange(N) + 0.5) / N
    q = np.stack(np.meshgrid(ax, ax, ax, indexing="ij"), -1).reshape(-1, 3)
    d, _ = cKDTree(pts, boxsize=1.0).query(q)
    return np.clip(1.0 - d.reshape((N,) * 3) * cells / 1.05, 0, 1)


def smooth(rng, s):
    n = gaussian_filter(rng.standard_normal((N,) * 3), s, mode="wrap")
    return n / n.std()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/fx")
    a = ap.parse_args()
    rng = np.random.default_rng(41)
    r = worley(rng, 4) * 0.6 + worley(rng, 8) * 0.28 + worley(rng, 16) * 0.12
    g = smooth(rng, 7.0) + smooth(rng, 3.4) * 0.5 + smooth(rng, 1.6) * 0.25
    out = []
    for v in (r, g):
        lo, hi = np.percentile(v, (0.5, 99.5))
        out.append(np.clip((v - lo) / (hi - lo), 0, 1))
    vol = (np.stack(out + [np.zeros_like(r)], -1) * 255 + 0.5).astype(np.uint8)   # [z, y, x, 3]
    sheet = vol.reshape(8, 8, N, N, 3).transpose(0, 2, 1, 3, 4).reshape(8 * N, 8 * N, 3)
    Image.fromarray(sheet).save(os.path.join(a.out, "noise3d.png"))


if __name__ == "__main__":
    main()
