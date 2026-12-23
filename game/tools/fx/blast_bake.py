"""폭발·바닥 자국 굽기(룬과 엮은 기술 이펙트): 그림 붙이기가 아니라 부피를 직접 계산해 만든다.

blast_a·b.png  6×6칸 폭발 불덩이. 불 뭉치 여럿이 시차를 두고 부풀며 구르는 부피(뭉게 잡음으로 겉을 밀어 꽃양배추 같은 결)를
               프레임마다 3D 격자에 채우고 앞에서 뒤로 겹쳐 본다. R = √뜨거움, G = 가림(연기), B = 위에서 드는 빛(연기 음영).
mark_bolt.png  번개가 땅에 남기는 나뭇가지 화상(유전 파괴 모형으로 자람). R = 가지, G = 둘레 그을음.
mark_scorch.png 폭발·불장판 그을음. R = 갈라진 잉걸 금, G = 그을음.

쓰기: python3 tools/fx/blast_bake.py --out assets/fx [--only blast_a] [--preview /tmp/bp]
"""
import argparse
import os
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

GRID = 6
VIEW = 0.68               # 칸 가장자리 = 부피 좌표 ±VIEW(작을수록 크게 찍힘)
PX = 256
NZ = 112
NOISE = 96


def noise3(seed):
    """이어지는 뭉게 잡음 덩어리(0~1): 네 옥타브 접은 잡음."""
    rng = np.random.default_rng(seed)
    out = np.zeros((NOISE,) * 3, np.float32)
    amp, tot = 1.0, 0.0
    for s in (9.0, 4.5, 2.2, 1.1):
        n = gaussian_filter(rng.standard_normal((NOISE,) * 3).astype(np.float32), s, mode="wrap")
        n /= n.std()
        out += amp * np.clip(np.abs(n) / 1.6, 0, 1)    # 접힌 골 = 뭉게뭉게한 틈
        tot += amp
        amp *= 0.55
    return out / tot


def puffs(seed, n=17):
    rng = np.random.default_rng(seed)
    out = []
    for i in range(n):
        d = rng.standard_normal(3)
        d /= np.linalg.norm(d)
        d[1] = d[1] * 0.75 + 0.22
        far = 0.0 if i < 3 else rng.uniform(0.2, 0.42)
        out.append(dict(d=d, far=far, r=rng.uniform(0.27, 0.36) if i < 3 else rng.uniform(0.13, 0.25),
                        born=0.0 if i < 6 else rng.uniform(0.0, 0.12), cool=rng.uniform(4.6, 9.0), rise=rng.uniform(0.05, 0.2)))
    return out


def frame(job):
    seed, k = job
    t = (k + 0.6) / (GRID * GRID)          # 0~1
    nz = noise3(seed)
    ps = puffs(seed)
    half = PX // 2
    ax = (np.arange(half, dtype=np.float32) + 0.5) / half * 2 * VIEW - VIEW
    az = (np.arange(NZ // 2, dtype=np.float32) + 0.5) / (NZ // 2) * 2 - 1
    Z, Y, X = np.meshgrid(az * 0.7, -ax, ax, indexing="ij")
    f = np.full(X.shape, -1.0, np.float32)
    hw = np.zeros_like(f)
    hs = np.zeros_like(f)
    for p in ps:
        tt = t - p["born"]
        if tt <= 0:
            continue
        g = 1.0 - np.exp(-tt * 11.0)
        c = p["d"] * p["far"] * (g * 0.85 + 0.3 * tt)
        r = p["r"] * (0.35 + 0.65 * g) * (1.0 + 0.45 * tt)
        cy = c[1] + p["rise"] * tt * 1.3 - 0.06
        q = 1.0 - np.sqrt((X - c[0]) ** 2 + (Y - cy) ** 2 + (Z - c[2]) ** 2) / r
        q *= min(1.0, r / 0.22)
        w = np.exp(np.clip(q, -1, 1) * 9.0)
        hs += w * np.exp(-tt * p["cool"])
        hw += w
        f = np.maximum(f, q)
    heat = hs / np.maximum(hw, 1e-6)
    f = zoom(f, 2, order=1)
    heat = zoom(heat, 2, order=1)
    ax = (np.arange(PX, dtype=np.float32) + 0.5) / PX * 2 * VIEW - VIEW
    az = (np.arange(NZ, dtype=np.float32) + 0.5) / NZ * 2 - 1
    Z, Y, X = np.meshgrid(az * 0.7, -ax, ax, indexing="ij")
    grow = 0.55 + 0.45 * (1.0 - np.exp(-t * 9.0)) + 0.25 * t
    s = NOISE * 0.74 / grow
    n = map_coordinates(nz, [(Z * s) % NOISE, (Y * s - 26.0 * t) % NOISE, (X * s) % NOISE], order=1, mode="grid-wrap")
    d = f + (n - 0.42) * (0.62 + 0.75 * t) - 0.1
    d -= 1.05 * max(0.0, t - 0.42) ** 1.25 * (1.5 - n)     # 늦게는 틈부터 흩어짐
    edge = np.clip(VIEW - np.sqrt(X * X + Y * Y), 0, 0.08) / 0.08
    den = np.clip(d / 0.16, 0, 1) * edge
    thin = 1.0 - 0.8 * max(0.0, (t - 0.35) / 0.65)
    a = 1.0 - np.exp(-den * 0.34 * thin)
    # 뜨거움: 뭉치 안쪽과 골 사이가 밝고, 불룩 튀어나온 겉은 먼저 식어 검댕이 된다
    crev = np.clip(1.25 - 2.1 * n, 0.0, 1.0)
    hot = np.clip(heat * (0.2 + 1.7 * crev) + 0.55 * np.clip(heat - 0.45, 0, 1), 0, 1.3)
    top = np.cumsum(den, axis=1) * (2.0 / PX)
    lit = np.exp(-top * 5.0)
    lit = 0.25 + 0.75 * lit
    tr = np.cumprod(1.0 - a[::-1], axis=0)                  # 앞(+Z)부터
    tr = np.concatenate([np.ones((1,) + tr.shape[1:], np.float32), tr[:-1]])
    w = tr * a[::-1]
    alpha = w.sum(0)
    R = (w * hot[::-1]).sum(0)
    B = (w * lit[::-1]).sum(0) / np.maximum(alpha, 1e-4)
    return k, np.stack([np.sqrt(np.clip(R, 0, 1)), np.clip(alpha, 0, 1), np.clip(B, 0, 1)], -1)


def blast(name, seed, out, pre):
    sheet = np.zeros((GRID * PX, GRID * PX, 3), np.uint8)
    with Pool(4) as pool:
        for k, im in pool.imap_unordered(frame, [(seed, k) for k in range(GRID * GRID)]):
            r, c = divmod(k, GRID)
            sheet[r * PX:(r + 1) * PX, c * PX:(c + 1) * PX] = (im * 255 + 0.5).astype(np.uint8)
    Image.fromarray(sheet).save(os.path.join(out, name + ".png"))
    if pre:
        im = sheet.astype(np.float32) / 255
        T = im[..., 0] ** 2
        ramp = np.stack([np.interp(T, [0, .1, .3, .6, 1], v) for v in
                         ([0, .5, 1.6, 2.6, 4], [0, .08, .45, 1.3, 3], [0, .01, .06, .4, 1.8])], -1)
        col = np.array([.17, .15, .14]) * im[..., 2:3] * im[..., 1:2] + ramp + 0.12 * (1 - im[..., 1:2])
        Image.fromarray((np.clip(col / (1 + col * .5), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).save(os.path.join(pre, name + ".png"))


def mark_bolt(out):
    """가지: 가운데에서 밖으로, 끝마다 확률로 갈라지며 자란다(끝으로 갈수록 가늘게)."""
    N = 512
    rng = np.random.default_rng(5)
    img = np.zeros((N * 2, N * 2), np.float32)
    from PIL import ImageDraw
    pim = Image.fromarray(img)
    dr = ImageDraw.Draw(pim)
    stack = [(N, N, a + rng.uniform(-.25, .25), 11.0, 0.0) for a in np.arange(0, 2 * np.pi, 2 * np.pi / 7)]
    while stack:
        x, y, a, w, dist = stack.pop()
        while w > 0.8:
            L = rng.uniform(16, 38)
            a2 = a + rng.normal(0, 0.42)
            nx, ny = x + np.cos(a2) * L, y + np.sin(a2) * L
            rad = np.hypot(nx - N, ny - N) / N
            if rad > 0.93:
                break
            dr.line([(x, y), (nx, ny)], fill=float(min(1.0, 0.35 + w / 11.0)), width=max(1, int(w)))
            x, y = nx, ny
            if rng.random() < 0.42 and w > 1.4:
                stack.append((x, y, a + rng.choice([-1, 1]) * rng.uniform(.45, 1.0), w * .62, 0))
            w *= 0.9 if w > 3 else 0.93
            # 밖으로 향하게
            out_a = np.arctan2(y - N, x - N)
            a += 0.18 * np.sin(out_a - a)
    b = np.asarray(pim.resize((N, N), Image.BILINEAR))
    yy, xx = np.mgrid[0:N, 0:N] / N * 2 - 1
    b = b * np.clip((0.95 - np.hypot(xx, yy)) / 0.5, 0, 1)
    halo = gaussian_filter(b, 9) * 3.2 + gaussian_filter(b, 30) * 2.2
    yy, xx = np.mgrid[0:N, 0:N] / N * 2 - 1
    rr = np.hypot(xx, yy)
    halo = np.clip(halo, 0, 1) * np.clip((1 - rr) / 0.2, 0, 1)
    save_mark(out, "mark_bolt", b, halo)


def mark_scorch(out):
    N = 512
    rng = np.random.default_rng(9)
    yy, xx = np.mgrid[0:N, 0:N] / N * 2 - 1
    rr = np.hypot(xx, yy)
    n = sum(a * (lambda g: g / g.std())(gaussian_filter(rng.standard_normal((N, N)), s, mode="wrap")) for s, a in ((40, .5), (16, .3), (6, .2)))
    ang = np.arctan2(yy, xx)
    ray = np.interp(ang, np.linspace(-np.pi, np.pi, 90), gaussian_filter(rng.standard_normal(90), 1.0, mode="wrap") * .16)
    soot = np.clip((0.78 + 0.13 * n + ray - rr) / 0.42, 0, 1) ** 1.2 * np.clip((1 - rr) / .12, 0, 1)
    pts = rng.uniform(-1.1, 1.1, (420, 2))
    wx = xx + 0.012 * n
    wy = yy + 0.012 * np.roll(n, 77, 0)
    from scipy.spatial import cKDTree
    d, j = cKDTree(pts).query(np.stack([wx, wy], -1).reshape(-1, 2), k=2)
    gap = np.linalg.norm(pts[j[:, 1]] - pts[j[:, 0]], axis=1)
    e = ((d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * gap)).reshape(N, N)     # 두 칸의 경계선까지 거리
    crack = np.exp(-(e / 0.009) ** 2) + .3 * np.exp(-(e / 0.03) ** 2)
    crack *= np.clip((0.8 + 0.12 * n - rr) / 0.4, 0, 1) * np.clip(.3 + .75 * np.roll(n, 140, 1), 0, 1)
    # 잉걸: 금만 그리면 벌집 네온처럼 보인다 → 드문드문 달아오른 숯 얼룩이 주인공, 금은 그 안에서만 옅게
    nn = lambda s: (lambda g: g / g.std())(gaussian_filter(rng.standard_normal((N, N)), s, mode="wrap"))
    coal = np.clip(nn(9) * .8 + nn(3.5) * .7 + nn(1.4) * .35 - .75, 0, 2.2) / 2.2
    coal *= np.clip((0.85 + 0.12 * n - rr) / 0.5, 0, 1)
    glow = coal + .55 * crack * np.clip(coal * 5 + .12, 0, 1)
    save_mark(out, "mark_scorch", np.clip(glow, 0, 1), soot)


def save_mark(out, name, glow, soot):
    """데칼용 두 장: _a = 그을음(검정 + 투명도), _e = 빛나는 결(흑백)."""
    soot8 = (np.clip(soot, 0, 1) * 235).astype(np.uint8)
    a = np.zeros(soot.shape + (4,), np.uint8)
    a[..., :3] = (14, 11, 10)
    a[..., 3] = soot8
    Image.fromarray(a).save(os.path.join(out, name + "_a.png"))
    g = (np.clip(glow, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(np.stack([g] * 3, -1)).save(os.path.join(out, name + "_e.png"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/fx")
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    if a.preview:
        os.makedirs(a.preview, exist_ok=True)
    want = [s for s in a.only.split(",") if s]
    for name, fn in (("blast_a", lambda: blast("blast_a", 3, a.out, a.preview)), ("blast_b", lambda: blast("blast_b", 8, a.out, a.preview)),
                     ("mark_bolt", lambda: mark_bolt(a.out)), ("mark_scorch", lambda: mark_scorch(a.out))):
        if not want or name in want:
            fn()
            print("저장", name)


if __name__ == "__main__":
    main()
