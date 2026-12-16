"""칼 궤적·검기용 잡음 그림 굽기(g1.3.59 이펙트 기준서 v1 §2-2 L2 — 칼 궤적 4겹).

옛 칼 궤적(g1.3.53)은 한 가지 색 띠에 고른 결 줄만 있었다(성훈 님 12-16 18:00 「코딩으로 그림 만들어 붙인 것 같다」).
새 궤적은 이 잡음으로 ① 띠 가장자리를 찢고(흐르는 일렁임) ② 나이가 들수록 잡음 문턱을 올려 띠가 실·연기 가닥으로 부서지게 한다.
가로(U) = 궤적 나이 방향, 세로(V) = 칼밑 → 칼끝. 네 방향 모두 이어짐(타일).
  R = 부드러운 덩어리 잡음(fbm)      — 몸 찢기·연기
  G = 가로로 길게 늘인 결 잡음        — 휘두른 방향으로 흐르는 바람결
  B = 셀(보로노이) 가장자리 잡음      — 가닥이 갈라지는 모양
출력: assets/fx/trail_noise.png (256×256 RGB, 무손실 + 밉맵)
실행: python -I tools/fx/build_trail_noise.py --out assets/fx
"""
import argparse
import os

import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("--out", required=True)
ap.add_argument("--size", type=int, default=256)
ap.add_argument("--seed", type=int, default=7)
args = ap.parse_args()
S = args.size
rng = np.random.default_rng(args.seed)


def spectral(beta, sx=1.0, sy=1.0):
    """타일되는 잡음: 주파수 공간에서 1/f^beta. sx·sy로 방향마다 늘림."""
    fx = np.fft.fftfreq(S)[None, :] * sx
    fy = np.fft.fftfreq(S)[:, None] * sy
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = 1.0 / f ** beta
    amp[0, 0] = 0.0
    ph = rng.uniform(0, 2 * np.pi, (S, S))
    n = np.real(np.fft.ifft2(amp * np.exp(1j * ph)))
    n = (n - n.mean()) / (n.std() + 1e-9)
    return np.clip(0.5 + n * 0.18, 0, 1)


def voronoi_edge(n_pts):
    pts = rng.uniform(0, S, (n_pts, 2))
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    f1 = np.full((S, S), 1e9, np.float32)
    f2 = np.full((S, S), 1e9, np.float32)
    for px, py in pts:
        dx = np.abs(xx - px)
        dx = np.minimum(dx, S - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, S - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        f1 = np.where(closer, d, f1)
    e = (f2 - f1) / (S / np.sqrt(n_pts))
    return np.clip(e * 2.2, 0, 1)


r = spectral(1.6)
g = spectral(1.4, sx=3.0, sy=0.3)       # 가로로 긴 결(가로 주파수를 눌러 가로로 매끈)
b = voronoi_edge(48)
os.makedirs(args.out, exist_ok=True)
img = np.stack([r, g, b], axis=-1)
Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(args.out, "trail_noise.png"))
print("saved", os.path.join(args.out, "trail_noise.png"))
