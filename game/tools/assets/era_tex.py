"""지금 사람 시대 양식 질감(g1.3.131, 잿빛 황혼 시대 = 대일몰 800년 뒤) — 직접 만든 질감(사진 자료 없음, 라이선스 = 우리 것).

성훈 님 12-21 16:03 「중세시대 느낌이 아니라고 몇 번을 말하냐」 — 시대 양식(concept-5k build_catalog.py NOW):
  주워 온 고대 검은 석판·휜 흰빛 합금판을 지붕·벽으로 다시 쓰고, 재로 구운 벽돌·뼈처럼 흰 석회 회벽·검은 목재·잿빛 천.
여기서는 그중 지금까지 게임에 없던 세 겉면을 그린다(검은 석판 = ring_stone(ancient_stone), 검은 목재 = ruin_wood가 이미 있음).

  - ash_brick: 재로 구운 손 벽돌. 한 장 = 1.2m(가로 4장 × 12줄, 벽돌 약 30 × 8.5cm, 줄눈 1.4cm). 손으로 빚어 줄이 살짝 물결치고
    길이·높이가 고르지 않다. 벽돌마다 잿빛 담황 · 붉은 흙빛 · 짙게 구운 갈색 · 그을린 검은 갈색 · 재 유약 흰빛 중 하나 + 얼룩·곰보,
    모서리는 깨져 둥글다. 줄눈은 석회(옅은 잿빛)인데 안으로 들어가 어둡다. 큰 얼룩(그을음·재)이 여러 장에 걸친다.
  - lime_plaster: 뼈처럼 흰 석회 회벽. 한 장 = 2m. 흙손 자국(옅은 호), 재·그을음 얼룩, 위에서 흘러내린 빗물 줄, 머리카락 금, 곰보.
  - alloy_plate: 주워 온 고대 합금판(모델 UV = 판 하나마다 자기 좌표, 아래 = v가 커지는 쪽). 한 장 = 1m.
    흐린 흰빛 바탕 + 우윳빛 산화 꽃 · 잿빛 먼지 얼룩 · 아래로 흐른 줄 · 곰보 · 짧은 긁힘(밝음). ARM(가림·거칠기·금속)도 굽는다.
이음매 없음(모든 무늬를 가장자리 너머로 감아 그린다). 법선은 높이 지도에서(OpenGL, 초록 = 위 — 다른 질감과 같게).

    /tmp/uienv/bin/python -I tools/assets/era_tex.py     → assets/textures/ash_brick_*·lime_plaster_*·alloy_plate_* (.jpg)
    그다음 albedo_stats.py로 바탕색 통계를 다시 굽는다.
"""
from __future__ import annotations

import os

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
N = 512


def band_noise(rng: np.random.Generator, lo: float, hi: float, n: int = N) -> np.ndarray:
    """주기(이음매 없는) 잡음: 파장 lo~hi 화소 띠, -1~1."""
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    r = np.sqrt(fx * fx + fy * fy) + 1e-9
    lam = 1.0 / r
    mask = np.exp(-((np.log(lam) - np.log(np.sqrt(lo * hi))) ** 2) / (2 * (np.log(hi / lo) / 2.2) ** 2))
    w = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * mask).real
    return (w / (np.abs(w).max() + 1e-9)).astype(np.float32)


def aniso_noise(rng: np.random.Generator, lx: float, ly: float, n: int = N) -> np.ndarray:
    """가로 lx · 세로 ly 화소로 늘인 주기 잡음(흘러내린 줄은 ly ≫ lx)."""
    f = np.fft.fftfreq(n)
    fx, fy = np.meshgrid(f, f)
    mask = np.exp(-((fx * lx) ** 2 + (fy * ly) ** 2) * 6.0)
    w = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * mask).real
    return (w / (np.abs(w).max() + 1e-9)).astype(np.float32)


def normal_from(h: np.ndarray, k: float) -> Image.Image:
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    nz = 1.0 / np.sqrt(dx * dx + dy * dy + 1.0)
    nx, ny = -dx * nz, dy * nz
    rgb = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], -1)
    return Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))


def blur_wrap(a: np.ndarray, r: float) -> np.ndarray:
    """감아서(이음매 없이) 흐리기."""
    return gaussian_filter(a.astype(np.float32), r, mode="wrap")


def crack_lines(rng: np.random.Generator, n: int, step: tuple, length: tuple, width: int, n_px: int = N) -> np.ndarray:
    """머리카락 금: 꺾이며 걷는 선(가끔 갈라짐), 3×3 감아 그려 이음매 없게. 0~1."""
    im = Image.new("L", (n_px, n_px), 0)
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = rng.uniform(0, n_px), rng.uniform(0, n_px)
        a = rng.uniform(0, np.pi * 2)
        pts = [(x, y)]
        for _ in range(int(rng.uniform(*length))):
            a += rng.normal(0, 0.5)
            s = rng.uniform(*step)
            x, y = x + np.cos(a) * s, y + np.sin(a) * s
            pts.append((x, y))
            if rng.random() < 0.06:   # 갈래
                b = a + rng.choice([-1, 1]) * rng.uniform(0.6, 1.2)
                bx, by = x, y
                br = [(bx, by)]
                for _ in range(int(rng.uniform(2, 6))):
                    b += rng.normal(0, 0.4)
                    bx, by = bx + np.cos(b) * s, by + np.sin(b) * s
                    br.append((bx, by))
                for ox in (-n_px, 0, n_px):
                    for oy in (-n_px, 0, n_px):
                        d.line([(px + ox, py + oy) for px, py in br], fill=170, width=max(1, width - 1))
        for ox in (-n_px, 0, n_px):
            for oy in (-n_px, 0, n_px):
                d.line([(px + ox, py + oy) for px, py in pts], fill=255, width=width)
    return np.asarray(im, np.float32) / 255.0


def save(name: str, col: np.ndarray, h: np.ndarray, k: float, arm: np.ndarray | None = None) -> None:
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + "_diff.jpg"), quality=92)
    normal_from(h, k).save(os.path.join(OUT, name + "_nor.jpg"), quality=92)
    if arm is not None:
        Image.fromarray(np.clip(arm * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + "_arm.jpg"), quality=92)


# ------------------------------------------------------------------ 재 벽돌

def ash_brick() -> None:
    rng = np.random.default_rng(1311)
    S = 2
    M = N * S
    rows, per_row = 10, 4
    ch = M / rows                       # 한 줄 높이(화소, 2배)
    joint = 0.02 / 1.2 * M              # 줄눈 2cm(손으로 바른 석회)
    pal = np.array([[118, 110, 100], [122, 104, 90], [96, 86, 78], [72, 66, 60], [138, 132, 124], [110, 98, 88]], np.float32)
    pal = pal * 0.65 + pal.mean(1, keepdims=True) * 0.35   # 잿빛 세계: 벽돌 빛깔도 재에 눌림
    wpal = np.array([0.26, 0.24, 0.2, 0.1, 0.08, 0.12])
    ids = np.full((M, M), -1, np.int32)          # 화소 → 벽돌 번호(-1 = 줄눈)
    edge = np.zeros((M, M), np.float32)          # 벽돌 안쪽까지 거리(모서리 둥글림)
    cols, lifts = [], []
    yy, xx = np.mgrid[0:M, 0:M].astype(np.float32)
    bid = 0
    for r in range(rows):
        # 한 줄 벽돌 길이(합 = M, 손 벽돌이라 0.8~1.2배) + 줄마다 엇갈림
        cuts = rng.dirichlet(np.full(per_row, 14.0)) * M
        off = rng.uniform(0, M)
        x0 = off
        for c in range(per_row):
            ln = cuts[c]
            y0 = r * ch + rng.uniform(-0.05, 0.05) * ch        # 손으로 쌓아 줄이 물결침
            hh = ch - joint + rng.uniform(-0.06, 0.04) * ch
            xa, xb = x0 + joint / 2, x0 + ln - joint / 2
            ya, yb = y0 + joint / 2, y0 + hh
            # 감은 좌표에서 벽돌 안쪽까지 거리(둥근 모서리 + 깨진 가장자리는 아래 잡음으로)
            dxa = (xx - xa) % M
            inside_x = dxa < (xb - xa)
            dxl = np.minimum(dxa, (xb - xa) - dxa)
            dya = (yy - ya) % M
            inside_y = dya < (yb - ya)
            dyl = np.minimum(dya, (yb - ya) - dya)
            m = inside_x & inside_y
            dd = 2.0 * dxl * dyl / (dxl + dyl + 1e-3)   # 모서리가 둥근 거리
            ids[m] = bid
            edge[m] = dd[m]
            k = rng.choice(len(pal), p=wpal)
            cols.append(pal[k] * rng.uniform(0.9, 1.06) + rng.normal(0, 1.5, 3))
            lifts.append(rng.uniform(-0.12, 0.12))
            bid += 1
            x0 += ln
    cols = np.array(cols, np.float32)
    lifts = np.array(lifts, np.float32)
    # 깨진 가장자리: 거리장에 잡음을 더해 모서리를 갉음
    chip = np.kron(band_noise(rng, 4, 22), np.ones((S, S), np.float32))
    e = edge + chip * 9.0 - 1.5
    brick = (ids >= 0) & (e > 0.8)
    idx = np.where(ids >= 0, ids, 0)
    base = cols[idx]
    # 벽돌 얼굴: 곰보·얼룩(작은 잡음) + 큰 그을음·재 얼룩(여러 장에 걸침)
    fine = np.kron(band_noise(rng, 2, 8), np.ones((S, S), np.float32))
    mott = np.kron(band_noise(rng, 6, 20), np.ones((S, S), np.float32))
    big = np.kron(band_noise(rng, 90, 260), np.ones((S, S), np.float32))
    soot = np.clip(np.kron(band_noise(rng, 120, 300), np.ones((S, S), np.float32)) * 1.3 - 0.1, 0, 1)
    shade = (1.0 + 0.06 * fine + 0.04 * mott + 0.08 * big) * (1.0 - 0.2 * soot)
    round_k = np.clip(edge / 7.0, 0, 1)   # 둥근 모서리 그늘은 참 거리로(깨짐 잡음까지 넣으면 벽돌 속에 검은 얼룩)
    face = base * shade[..., None] * (0.82 + 0.18 * round_k)[..., None]
    # 깨져 떨어진 얼굴(속살이 밝고 거친 곳)
    spall = np.clip(np.kron(band_noise(rng, 14, 50), np.ones((S, S), np.float32)) * 2.2 - 1.3, 0, 1) * (ids % 5 == 2)
    face = face * (1 - spall[..., None] * 0.25) + np.array([150, 132, 112], np.float32) * spall[..., None] * 0.25
    # 줄눈: 석회 모르타르(옅은 잿빛)지만 안쪽으로 들어가 어둡고 더러움
    mort = np.array([112, 108, 100], np.float32) * (1.0 + 0.1 * fine[..., None] + 0.08 * mott[..., None]) * (1 - 0.3 * soot[..., None])
    col = np.where(brick[..., None], face, mort)
    hgt = np.where(brick, 0.55 + 0.45 * np.clip(np.minimum(e, edge) / 6.0, 0, 1) + lifts[idx] * 0.4 + 0.08 * fine + 0.12 * spall * -1, 0.1 + 0.05 * fine)
    col = np.asarray(Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).resize((N, N), Image.LANCZOS), np.float32)
    h = np.asarray(Image.fromarray(hgt.astype(np.float32), mode="F").resize((N, N), Image.BILINEAR), np.float32)
    save("ash_brick", col, h * 10.0, 1.2)


# ------------------------------------------------------------------ 석회 회벽

def lime_plaster() -> None:
    rng = np.random.default_rng(1312)
    base = np.array([196, 190, 178], np.float32)
    low = band_noise(rng, 120, 400)
    mid = band_noise(rng, 20, 70)
    fine = band_noise(rng, 2, 6)
    # 흙손 자국: 옅은 호(밝기 ±)를 감아 찍음
    tr = Image.new("F", (N, N), 0.0)
    d = ImageDraw.Draw(tr)
    for _ in range(260):
        cx, cy = rng.uniform(0, N), rng.uniform(0, N)
        rx, ry = rng.uniform(25, 70), rng.uniform(12, 40)
        a0 = rng.uniform(0, 360)
        v = rng.uniform(-1, 1)
        w = int(rng.uniform(6, 16))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.arc([cx - rx + ox, cy - ry + oy, cx + rx + ox, cy + ry + oy], a0, a0 + rng.uniform(40, 120), fill=v, width=w)
    trowel = blur_wrap(np.asarray(tr, np.float32), 3.0)
    trowel /= np.abs(trowel).max() + 1e-6
    # 재·그을음 얼룩 + 흘러내린 빗물 줄(세로로 늘인 잡음) + 머리카락 금 + 곰보
    stain = np.clip(band_noise(rng, 90, 280) * 1.3 - 0.1, 0, 1)
    streak = np.clip(aniso_noise(rng, 16, 220) * 1.6 - 0.45, 0, 1)
    cracks = crack_lines(rng, 12, (3, 7), (10, 30), 1)
    pits = np.clip(band_noise(rng, 1.5, 3) * 3.0 - 2.4, 0, 1)
    shade = (1.0 + 0.05 * low + 0.035 * mid + 0.025 * fine + 0.04 * trowel)
    shade *= (1.0 - 0.16 * stain) * (1.0 - 0.09 * streak) * (1.0 - 0.28 * cracks) * (1.0 - 0.18 * pits)
    col = base * shade[..., None]
    col = col * np.array([1.0, 0.995, 0.985], np.float32)   # 재·흙이 앉아 조금 누렇게
    h = 0.6 * trowel + 0.4 * mid + 0.15 * fine - 2.0 * cracks - 0.8 * pits
    save("lime_plaster", col, h, 1.6)


# ------------------------------------------------------------------ 주워 온 고대 합금판

def alloy_plate() -> None:
    """g1.3.261 고침: 첫 판(g1.3.131)은 게임 거리에서 어두운 잿빛 + 표범 얼룩(0.2~0.5m 산화 꽃·먼지 얼룩의 대비)으로 읽혔다.
    → 흐린 뼈빛 바탕을 밝게, 얼룩은 넓고 옅게, 대신 고대 것이라는 표시를 '정밀한 곧은 홈'(가공 선)과 판 테두리 줄로 준다.
    1m 칸마다: 가로 가공 홈 1~2줄(파인 선 + 아래 밝은 모서리) · 가끔 세로 짧은 홈 · 칸 아래쪽 가장자리를 따라 작은 징 줄(겹친 판을 박은 자리)."""
    rng = np.random.default_rng(1313)
    base = np.array([186, 184, 176], np.float32)
    low = band_noise(rng, 140, 480)
    mid = band_noise(rng, 30, 90)
    fine = band_noise(rng, 2, 5)
    patina = np.clip(band_noise(rng, 160, 420) * 1.2 - 0.2, 0, 1)          # 우윳빛 산화(넓고 옅게)
    dust = np.clip(band_noise(rng, 220, 512) * 1.0 + 0.1, 0, 1)            # 잿빛 먼지(아주 넓고 부드럽게)
    brush = aniso_noise(rng, 40, 1.5)                                       # 한쪽으로 닳은 결(가로)
    runs = np.clip(aniso_noise(rng, 10, 200) * 1.6 - 0.5, 0, 1)            # 아래로 흐른 줄(v = 아래)
    pits = np.clip(band_noise(rng, 1.5, 3.5) * 3.2 - 2.6, 0, 1)
    # 가공 홈: 1m(N 화소) 칸마다 곧은 선. 감아 그리기(이음매 없음).
    gv = Image.new("L", (N, N), 0)      # 홈(파인 곳)
    gl = Image.new("L", (N, N), 0)      # 홈 아래 밝은 모서리
    dg, dl = ImageDraw.Draw(gv), ImageDraw.Draw(gl)
    y = int(rng.uniform(N * 0.3, N * 0.6))                # 칸마다 가공 선 한 묶음(두 줄 나란히, 1.6cm 간격)
    x0 = int(rng.uniform(0, N * 0.25)); x1 = int(x0 + rng.uniform(N * 0.5, N * 0.8))
    for k, yy in enumerate((y, y + 8)):
        xe = x1 - 14 * k
        for ox in (-N, 0, N):
            dg.line([(x0 + ox, yy), (xe + ox, yy)], fill=255, width=2)
            dl.line([(x0 + ox, yy + 2), (xe + ox, yy + 2)], fill=255, width=1)
    ln = int(rng.uniform(40, 80))                        # 끝에서 꺾여 내려가는 짧은 홈 + 끝 마디(꺼진 회로)
    for ox in (-N, 0, N):
        dg.line([(x1 + ox, y), (x1 + ox, y + ln)], fill=255, width=2)
        dl.line([(x1 + ox + 2, y), (x1 + ox + 2, y + ln)], fill=200, width=1)
        dg.ellipse([x1 + ox - 5, y + ln - 5, x1 + ox + 5, y + ln + 5], outline=255, width=2)
    groove = blur_wrap(np.asarray(gv, np.float32) / 255.0, 0.6)
    glint = blur_wrap(np.asarray(gl, np.float32) / 255.0, 0.5)
    # 칸 아래 가장자리 징 줄(판을 겹쳐 박은 자리) — 게임 거리에선 점선 한 줄로 읽힘
    rv = Image.new("L", (N, N), 0)
    dr = ImageDraw.Draw(rv)
    yb = N - 14
    for i in range(16):
        x = (i + 0.5) * N / 16 + rng.uniform(-2, 2)
        dr.ellipse([x - 4, yb - 4, x + 4, yb + 4], fill=255)
    rivet = blur_wrap(np.asarray(rv, np.float32) / 255.0, 0.8)
    seam = np.zeros((N, N), np.float32)
    seam[N - 3:, :] = 1.0                                # 칸 끝 얇은 이음 선(어둡게)
    seam = blur_wrap(seam, 0.7)
    # 긁힘: 짧고 곧은 밝은 선(적게)
    sc = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(sc)
    main = rng.uniform(0, np.pi)
    for _ in range(60):
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        a = main + rng.normal(0, 0.3)
        ln = rng.uniform(10, 50)
        v = int(rng.uniform(60, 160))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.line([(x + ox, y + oy), (x + np.cos(a) * ln + ox, y + np.sin(a) * ln + oy)], fill=v, width=1)
    scratch = np.asarray(sc, np.float32) / 255.0
    shade = 1.0 + 0.05 * low + 0.025 * mid + 0.02 * fine + 0.03 * brush
    col = base * shade[..., None]
    col = col * (1 - 0.1 * dust[..., None]) * (1 - 0.09 * runs[..., None]) * (1 - 0.12 * pits[..., None])
    col = col * (1 - 0.08 * patina[..., None]) + np.array([200, 200, 194], np.float32) * 0.08 * patina[..., None]
    col = col * (1 - 0.15 * scratch[..., None]) + np.array([212, 211, 205], np.float32) * 0.15 * scratch[..., None]
    col = col * (1 - 0.32 * groove[..., None]) * (1 - 0.4 * seam[..., None])
    col = col * (1 - 0.35 * rivet[..., None]) + np.array([150, 147, 140], np.float32) * 0.0
    col = col + 18.0 * glint[..., None]
    col = col * np.array([1.0, 0.995, 0.975], np.float32) * (1 - 0.08 * dust[..., None] * np.array([0.0, 0.3, 0.7], np.float32))
    h = 0.3 * low + 0.15 * mid + 0.2 * patina - 1.2 * pits - 0.2 * scratch - 2.2 * groove - 1.5 * seam + 2.0 * rivet
    ao = 1.0 - 0.3 * pits - 0.08 * dust - 0.35 * groove - 0.3 * seam
    rough = np.clip(0.5 + 0.25 * dust + 0.15 * patina + 0.06 * fine - 0.15 * scratch - 0.12 * glint, 0.25, 0.95)
    metal = np.zeros_like(rough)                         # 쓰지 않음(env_uv는 금속 값을 안 읽음 — 어두운 하늘에선 금속이 검게 보였다)
    save("alloy_plate", col, h, 1.4, np.stack([ao, rough, metal], -1))


# ------------------------------------------------------------------ 고대 합금(사람이 주워 쓴 판이 아닌, 고대 문명 그대로의 몸)

def ancient_alloy() -> None:
    """고대 룬 공학 문명의 흰빛 합금(g1.3.262 등탑 보루·들판 고대 잔해 — 시대 양식 기준서 2장 「정체 모를 흰빛 합금, 정밀한 기하」).
    사람이 주운 판(alloy_plate)과 달리 징·이음 없음. 한 장 = 2m. 칸마다 아주 얕은 정밀 가공 선(직각으로 꺾이는 회로 홈 + 둥근 마디)이
    겹겹이 들어가 있고, 홈 속엔 잿빛 먼지가 앉았다. 바탕은 진주빛이 도는 흰 잿빛, 넓은 산화 얼룩은 아주 옅게."""
    rng = np.random.default_rng(4040)
    base = np.array([176, 176, 171], np.float32)
    low = band_noise(rng, 180, 512)
    mid = band_noise(rng, 40, 120)
    fine = band_noise(rng, 2, 5)
    patina = np.clip(band_noise(rng, 200, 512) * 1.2 - 0.25, 0, 1)
    gv = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(gv)
    # 큰 칸(가로 2 × 세로 2) 테두리 + 칸 안 회로: 가로로 가다 직각으로 꺾이고, 끝에 둥근 마디
    for cy in range(2):
        for cx in range(2):
            x0, y0 = cx * N // 2, cy * N // 2
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    d.rectangle([x0 + 6 + ox, y0 + 6 + oy, x0 + N // 2 - 6 + ox, y0 + N // 2 - 6 + oy], outline=150, width=1)
            for _ in range(3):
                x = x0 + int(rng.uniform(20, N // 2 - 60)); y = y0 + int(rng.uniform(20, N // 2 - 20))
                pts = [(x, y)]
                for k in range(int(rng.integers(2, 5))):
                    if k % 2 == 0:
                        x = int(np.clip(x + rng.choice([-1, 1]) * rng.uniform(20, 70), x0 + 14, x0 + N // 2 - 14))
                    else:
                        y = int(np.clip(y + rng.choice([-1, 1]) * rng.uniform(14, 50), y0 + 14, y0 + N // 2 - 14))
                    pts.append((x, y))
                for ox in (-N, 0, N):
                    for oy in (-N, 0, N):
                        d.line([(px + ox, py + oy) for px, py in pts], fill=255, width=2)
                        ex, ey = pts[-1]
                        d.ellipse([ex + ox - 5, ey + oy - 5, ex + ox + 5, ey + oy + 5], outline=255, width=2)
    groove = blur_wrap(np.asarray(gv, np.float32) / 255.0, 0.6)
    shade = 1.0 + 0.04 * low + 0.02 * mid + 0.015 * fine
    col = base * shade[..., None]
    col = col * (1 - 0.06 * patina[..., None]) + np.array([196, 197, 192], np.float32) * 0.06 * patina[..., None]
    col = col * (1 - 0.34 * groove[..., None])
    col = col * np.array([0.99, 1.0, 0.985], np.float32)
    h = 0.25 * low + 0.1 * mid + 0.05 * fine - 1.6 * groove
    ao = 1.0 - 0.3 * groove
    rough = np.clip(0.38 + 0.2 * patina + 0.05 * fine + 0.25 * groove, 0.2, 0.9)
    save("ancient_alloy", col, h, 1.3, np.stack([ao, rough, np.zeros_like(rough)], -1))


if __name__ == "__main__":
    ash_brick()
    lime_plaster()
    alloy_plate()
    ancient_alloy()
    print("구움: ash_brick · lime_plaster · alloy_plate · ancient_alloy →", OUT)
