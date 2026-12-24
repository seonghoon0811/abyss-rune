#!/usr/bin/env python3
"""적 공격 예고(telegraph.gdshader)가 쓰는 땅 무늬 넷을 굽는다(g1.3.215). 모두 4m 한 칸이 이어 붙는 512² 그림.

선을 그린 그림이 아니라 '가장 가까운 틈까지의 거리'를 담는다 → 셰이더가 시간에 따라 틈을 넓히고, 틈 속 깊이·빛을 셈한다.
  tele_ground  R 큰 틈까지 거리(0~25cm) · G 잔금까지 거리(0~10cm) · B 돌판 번호(0~1) · A 거친 결
  tele_rune    R 이음 홈까지 거리(0~15cm) · G 글자 획까지 거리(0~10cm) · B 글자마다 켜지는 차례 · A 닳은 결
  tele_flow    R 실처럼 뻗은 결 · G 부드러운 결 · B 가는 결 · A 큰 덩어리
  tele_crystal R 결정 면 모서리까지 거리(0~20cm) · GB 면 기울기 · A 면 번호

쓰는 법: python3 game/tools/fx/build_telegraph.py [--out game/assets/fx]   (numpy · scipy · pillow)
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, map_coordinates
from scipy.spatial import cKDTree

N = 512
M = 4.0
PX = N / M          # 화소/m
yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)


def noise(rng, beta, lo=1, hi=N):
    """이어 붙는 잡음(주파수마다 1/f^beta), 0~1."""
    f = np.fft.fftfreq(N) * N
    k = np.hypot(*np.meshgrid(f, f))
    amp = np.where((k >= lo) & (k <= hi), np.maximum(k, 1.0) ** -beta, 0.0)
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    lo_v, hi_v = np.percentile(a, [0.5, 99.5])
    return np.clip((a - lo_v) / (hi_v - lo_v), 0, 1)


def cells(rng, count, warp):
    """이어 붙는 조각 나누기 → (경계까지 거리 m, 조각 번호). warp = (x, y) 휘어짐(화소)."""
    g = int(round(count ** 0.5))
    c = (np.stack(np.meshgrid(np.arange(g), np.arange(g)), -1).reshape(-1, 2) + rng.random((g * g, 2)) * 0.9) * N / g
    pts = np.concatenate([c + [dx * N, dy * N] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    ids = np.tile(np.arange(g * g), 9)
    q = np.stack([xx + warp[0], yy + warp[1]], -1).reshape(-1, 2)
    d, i = cKDTree(pts).query(q, k=3)
    # 경계까지 진짜 거리: 두 중심의 수직 이등분선까지
    best = np.full(len(q), 1e9)
    for j in (1, 2):
        a, b = pts[i[:, 0]], pts[i[:, j]]
        n = b - a
        ln = np.maximum(np.linalg.norm(n, axis=1), 1e-6)
        best = np.minimum(best, np.abs(np.einsum("ij,ij->i", (a + b) / 2 - q, n)) / ln)
    r = rng.random(g * g)
    return best.reshape(N, N) / PX, r[ids[i[:, 0]]].reshape(N, N), ids[i[:, 0]].reshape(N, N)


def tdist(mask):
    """이어 붙는 거리(m): mask가 참인 화소까지."""
    t = np.tile(mask, (3, 3))
    return distance_transform_edt(~t)[N:2 * N, N:2 * N] / PX


def save(path, *ch):
    a = np.stack([np.clip(c, 0, 1) for c in ch], -1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(path)
    print(path)


def ground(out):
    rng = np.random.default_rng(3)
    w = [(noise(rng, 2.3, 3, 60) - 0.5) * 52 for _ in range(2)]
    big, pid, _ = cells(rng, 25, w)
    w2 = [w[i] * 0.5 + (noise(rng, 2.2, 8, 120) - 0.5) * 18 for i in range(2)]
    small, _, _ = cells(rng, 196, w2)
    # 큰 틈이 자리마다 굵기가 다르고 군데군데 끊기게
    keep = noise(rng, 2.2, 2, 20)
    big = big + np.clip(0.38 - keep, 0, 1) * 0.16
    keep2 = noise(rng, 2.2, 3, 30)
    small = small + np.clip(0.55 - keep2, 0, 1) * 0.12
    save(out + "/tele_ground.png", big / 0.25, small / 0.10, pid, noise(rng, 0.9, 6))


def rune(out):
    """고대 룬 공학 새김: 글자가 아니라 룬 돌에 판 것과 같은 홈. 저마다 한쪽으로 치우쳐 겹친 초승달 홈(굵은 것과 가는 것이 번갈아)이
    크기를 달리해 땅을 채우고, 바깥 홈이 이웃의 홈 속으로 파고들어 이어진다. 닫힌 원·곧은 줄기·십자는 두지 않는다."""
    from PIL import ImageDraw
    rng = np.random.default_rng(19)
    SS = 3
    ims = [Image.new("L", (N * SS, N * SS), 0) for _ in range(2)]
    dl, dg = [ImageDraw.Draw(i) for i in ims]

    def way(dr, pts, w):
        """끌로 뺀 홈: 한쪽 끝은 뭉툭하게 깊고 다른 끝은 가늘게 빠진다."""
        n = len(pts)
        for i, (x, y) in enumerate(pts):
            u = i / (n - 1)
            r = w * (min(u / 0.12, 1.0) ** 0.5 * (1 - u) ** 0.55 * 0.85 + 0.15) * SS / 2
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    dr.ellipse([(x + ox) * SS - r, (y + oy) * SS - r, (x + ox) * SS + r, (y + oy) * SS + r], fill=255)

    turn = np.zeros((N, N))
    near = np.full((N, N), 1e9)
    seats = [(70, 80, 1.25), (225, 50, 0.8), (375, 100, 1.2), (500, 215, 0.75), (165, 205, 0.95), (300, 255, 1.1),
             (60, 330, 1.05), (430, 345, 1.2), (190, 390, 1.15), (315, 450, 0.85), (90, 470, 0.7), (480, 480, 0.8)]
    for cx, cy, k in seats:
        a = rng.uniform(0, 2 * np.pi)
        lean = np.array([np.cos(a), np.sin(a)])
        sgn = 1 if rng.random() < 0.5 else -1
        dx, dy = (xx - cx + N / 2) % N - N / 2, (yy - cy + N / 2) % N - N / 2
        d = np.hypot(dx, dy) / k
        turn = np.where(d < near, rng.uniform(0.1, 1.0), turn)
        near = np.minimum(near, d)
        r = 13.0 * k
        i = 0
        while r < 80 * k:
            c = np.array([cx, cy]) + lean * r * 0.30                       # 밖으로 갈수록 한쪽으로 치우친다
            half = rng.uniform(1.15, 1.75) * (1.0 if i else 1.25)
            mid = a + np.pi + rng.uniform(-0.45, 0.45)
            t = np.linspace(-half, half, int(r * 5) + 20)[::sgn]
            pts = np.stack([c[0] + r * np.cos(mid + t), c[1] + r * np.sin(mid + t)], 1)
            thick = i % 2 == 0
            way(dg if thick else dl, pts, (5.0 if i else 4.0) * k ** 0.5 if thick else 3.0)
            r += (14.5 if thick else 13.5) * k ** 0.7
            i += 1
    down = lambda im: np.asarray(im.resize((N, N), Image.BOX), np.float64) / 255
    save(out + "/tele_rune.png", tdist(down(ims[0]) > 0.25) / 0.15, tdist(down(ims[1]) > 0.35) / 0.10, turn, noise(rng, 1.2, 4))


def flow(out):
    rng = np.random.default_rng(21)
    base = noise(rng, 1.7, 2, 30)
    gx = (noise(rng, 1.9, 1, 12) - 0.5) * 150
    gy = (noise(rng, 1.9, 1, 12) - 0.5) * 150
    n = noise(rng, 1.5, 3, 40)
    warped = map_coordinates(n, [yy + gy, xx + gx], order=1, mode="grid-wrap")
    strand = 1 - np.abs(warped * 2 - 1)
    fine = map_coordinates(noise(rng, 1.1, 10, 120), [yy + gy * 0.6, xx + gx * 0.6], order=1, mode="grid-wrap")
    save(out + "/tele_flow.png", strand ** 2.2, base, fine, noise(rng, 2.2, 1, 8))


def crystal(out):
    rng = np.random.default_rng(33)
    z = [np.zeros((N, N))] * 2
    d1, r1, i1 = cells(rng, 64, z)
    d2, r2, i2 = cells(rng, 324, z)
    ang1, ang2 = rng.random(400) * 6.283, rng.random(400) * 6.283
    nx = 0.6 * np.cos(ang1[i1]) + 0.4 * np.cos(ang2[i2])
    ny = 0.6 * np.sin(ang1[i1]) + 0.4 * np.sin(ang2[i2])
    save(out + "/tele_crystal.png", np.minimum(d1, d2 * 2.2 + 0.02) / 0.20, nx * 0.5 + 0.5, ny * 0.5 + 0.5, r1 * 0.6 + r2 * 0.4)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "../../assets/fx"))
    o = ap.parse_args().out
    ground(o)
    rune(o)
    flow(o)
    crystal(o)
