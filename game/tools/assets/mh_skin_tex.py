"""룬 감염자(실사 원본 몸) 피부·누더기 질감 굽기(g1.3.65) — numpy·Pillow만.

  python mh_skin_tex.py --mh <MakeHuman data 폴더> --out <질감 폴더> [--size 1024]

그림을 붙이는 게 아니라 몸의 3D 자리에서 직접 무늬를 만든다: MakeHuman UV 펼침의 텍셀마다 몸 위 3D 점을 찾아
(삼각형을 UV 평면에 그려 무게중심 좌표로) 그 점에서 잡음을 잰다 → 이음매를 건너도 무늬가 이어지고, 팔·다리 둘레로 감긴다.

세계관·아트 규칙(몬스터-맵-생존자-설정 2-1, 세계관 v0.7): 태양의 룬이 사라진 뒤 룬이 뒤틀려 사람이 재로 굳어 가는 감염자.
- 재 피부: 잿빛(희뿌연 재 + 그을음 얼룩), 3cm 비늘처럼 갈라진 재 껍질(보로노이 금), 손끝·발끝은 숯처럼 검다.
- 룬 핏줄: 가슴(결정이 박힌 곳)에서 퍼지는 가는 핏줄 + 그 둘레 갈라진 금 속에서 호박빛 잿불(빛 지도) — 멀어질수록 사그라짐.
- 붉은 피·속살 없음(아트 규칙: 피 대신 재·결정). 적 공격 색 #d8344c 안 씀.
만드는 것: ghoul_skin_diff / ghoul_skin_nor / ghoul_skin_emit(.jpg, size²) + ghoul_rags_diff / ghoul_rags_nor(512², 이어 붙는 천).
"""
from __future__ import annotations

import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mh_base import CAMP_F_TARGETS, CAMP_M_TARGETS, ELDER_F_TARGETS, HERO_TARGETS, RAIDER_TARGETS, eye_uv, fitted_body, group_ids  # noqa: E402


# ---------------------------------------------------------------- 잡음(정수 해시 — 어디서 돌려도 같은 값)
def _hash3(ix: np.ndarray, iy: np.ndarray, iz: np.ndarray, seed: int) -> np.ndarray:
    h = (ix.astype(np.int64) * 73856093) ^ (iy.astype(np.int64) * 19349663) ^ (iz.astype(np.int64) * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF).astype(np.float64) / float(0xFFFFFF)


def vnoise(p: np.ndarray, seed: int) -> np.ndarray:
    """3D 값 잡음 0~1."""
    i = np.floor(p).astype(np.int64)
    f = p - i
    u = f * f * (3 - 2 * f)
    out = np.zeros(p.shape[0])
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1]) * (u[:, 2] if dz else 1 - u[:, 2])
                out += w * _hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out


def fbm(p: np.ndarray, seed: int, octaves: int = 4) -> np.ndarray:
    a, s, tot = 0.0, 1.0, 0.0
    out = np.zeros(p.shape[0])
    for o in range(octaves):
        out += vnoise(p * s, seed + o * 17) * (0.5 ** o)
        tot += 0.5 ** o
        s *= 2.03
    return out / tot


def voronoi(p: np.ndarray, seed: int) -> tuple[np.ndarray, np.ndarray]:
    """3D 보로노이 F1·F2(칸 단위 거리)."""
    i = np.floor(p).astype(np.int64)
    f1 = np.full(p.shape[0], 9.0)
    f2 = np.full(p.shape[0], 9.0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cx, cy, cz = i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz
                fp = np.stack([cx + _hash3(cx, cy, cz, seed), cy + _hash3(cx, cy, cz, seed + 1), cz + _hash3(cx, cy, cz, seed + 2)], 1)
                d = np.linalg.norm(fp - p, axis=1)
                f2 = np.where(d < f1, f1, np.minimum(f2, d))
                f1 = np.minimum(f1, d)
    return f1, f2


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- UV 평면에 몸 그리기
def raster(Vb: np.ndarray, VT: np.ndarray, flist, n: int):
    """텍셀마다 3D 점(없으면 mask False)."""
    pos = np.zeros((n, n, 3))
    mask = np.zeros((n, n), bool)
    for f in flist:
        for tri in ((f[0], f[1], f[2]), (f[0], f[2], f[3])) if len(f) == 4 else ((f[0], f[1], f[2]),):
            uv = np.array([[VT[t][0] * n, (1 - VT[t][1]) * n] for _, t in tri])
            P = np.array([Vb[v] for v, _ in tri])
            x0, y0 = np.floor(uv.min(0)).astype(int)
            x1, y1 = np.ceil(uv.max(0)).astype(int)
            x0, y0 = max(x0 - 1, 0), max(y0 - 1, 0)
            x1, y1 = min(x1 + 1, n - 1), min(y1 + 1, n - 1)
            if x1 < x0 or y1 < y0:
                continue
            xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            a, b, c = uv
            den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(den) < 1e-12:
                continue
            l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / den
            l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / den
            l3 = 1 - l1 - l2
            ins = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
            if not ins.any():
                continue
            yy, xx = (ys[ins] - 0.5).astype(int), (xs[ins] - 0.5).astype(int)
            pos[yy, xx] = l1[ins, None] * P[0] + l2[ins, None] * P[1] + l3[ins, None] * P[2]
            mask[yy, xx] = True
    return pos, mask


def dilate(img: np.ndarray, mask: np.ndarray, steps: int = 6) -> np.ndarray:
    """UV 섬 밖으로 몇 텍셀 번지게(밉맵·이음매에서 검은 테가 안 보이게)."""
    img = img.copy()
    m = mask.copy()
    for _ in range(steps):
        acc = np.zeros_like(img)
        cnt = np.zeros(m.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            sm = np.roll(m, (dy, dx), (0, 1))
            acc += np.roll(img, (dy, dx), (0, 1)) * sm[..., None]
            cnt += sm
        grow = (~m) & (cnt > 0)
        img[grow] = acc[grow] / cnt[grow, None]
        m = m | grow
    return img


def normal_from_height(h: np.ndarray, strength: float) -> np.ndarray:
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    nx, ny = -gx * strength, gy * strength   # OpenGL식(초록 = 위) — glTF 노멀 지도
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5


def save(img: np.ndarray, path: str) -> None:
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, quality=92)
    print("씀", path)


def skin(root: str, out: str, n: int) -> None:
    Vb, VT, faces = fitted_body(root)
    body = [f for g, f in faces if g == "body"]
    pos, mask = raster(Vb, VT, body, n)
    P = pos[mask]
    print(f"피부 텍셀 {P.shape[0]} / {n * n}")

    def jc(name: str) -> np.ndarray:
        return Vb[group_ids(faces, name)].mean(0)
    chest = (jc("joint-spine-3") + jc("joint-spine-4")) * 0.5 + np.array([0.0, -0.09, 0.0])
    # 거리(m): 가슴 결정 자리에서 — 핏줄·잿불이 여기서 퍼져 나감
    d_chest = np.linalg.norm((P - chest) * np.array([1.0, 1.0, 0.8]), axis=1)
    # 손끝·발끝(숯): 손목·발목 관절에서 끝 쪽
    char = np.zeros(P.shape[0])
    for side in ("l", "r"):
        hand, elbow = jc(f"joint-{side}-hand"), jc(f"joint-{side}-elbow")
        ax = (hand - elbow) / np.linalg.norm(hand - elbow)
        char = np.maximum(char, smooth(-0.02, 0.1, (P - hand) @ ax))
        ankle = jc(f"joint-{side}-ankle")
        char = np.maximum(char, smooth(0.04, -0.03, P[:, 2] - ankle[2] + 0.02) * smooth(0.25, 0.1, np.abs(P[:, 0] - ankle[0])))
    # 얼룩(17cm) · 고운 결(2cm)
    mott = fbm(P * 6.0, 11, 4)
    fine = fbm(P * 48.0, 23, 3)
    soot = smooth(0.48, 0.7, fbm(P * 3.0 + 5.0, 31, 3))
    # 재 껍질 금: 3cm 칸 — 금은 얼룩 따라 군데군데(전부 갈라지면 뱀 비늘처럼 보임)
    cell = 1.0 / 0.032
    f1, f2 = voronoi(P * cell, 41)
    edge = (f2 - f1) / cell   # m
    crust = smooth(0.42, 0.62, fbm(P * 4.5 + 2.0, 53, 3)) * (0.35 + 0.65 * smooth(0.5, 0.15, d_chest))
    crack = smooth(0.0035, 0.0012, edge) * crust
    # 룬 핏줄: 능선 잡음(가는 선) — 가슴에서 멀수록 가늘고 드묾
    rid = 1.0 - np.abs(fbm(P * 9.0 + 7.0, 61, 4) * 2.0 - 1.0)
    reach = smooth(0.62, 0.08, d_chest)
    vein = smooth(0.955 - 0.03 * reach, 0.99, rid) * smooth(0.02, 0.35, reach + 0.12 * fbm(P * 2.0, 71, 2))
    # g1.3.65 캡처: 금 속 빛까지 세게 두면 '용암 사람'처럼 읽혔다 → 빛은 가는 핏줄 위주, 금은 가슴 가까이만 옅게
    glow = np.clip(vein * (0.3 + 0.7 * reach) + crack * smooth(0.4, 0.1, d_chest) * 0.35, 0, 1)
    # 색
    ash = np.array([0.46, 0.43, 0.40])
    dark = np.array([0.17, 0.155, 0.145])
    col = ash[None] * (0.72 + 0.5 * (mott[:, None] - 0.5) + 0.18 * (fine[:, None] - 0.5))
    col = col * (1 - 0.45 * soot[:, None]) + dark[None] * 0.45 * soot[:, None] * 0.5
    col = col * (1 - 0.75 * crack[:, None]) + np.array([0.07, 0.055, 0.05])[None] * 0.75 * crack[:, None]
    col = col * (1 - 0.8 * char[:, None]) + np.array([0.075, 0.07, 0.068])[None] * 0.8 * char[:, None]
    hot = np.array([0.55, 0.27, 0.1])   # 빛 나는 곳 바탕색(꺼져도 그을린 호박색)
    col = col * (1 - 0.6 * glow[:, None]) + hot[None] * 0.6 * glow[:, None]
    emit = np.array([1.0, 0.62, 0.3])[None] * (glow[:, None] ** 1.3) * 0.8
    height = 0.55 * (mott - 0.5) + 0.25 * (fine - 0.5) - 1.0 * crack - 0.5 * vein
    img_c = np.zeros((n, n, 3))
    img_e = np.zeros((n, n, 3))
    img_h = np.zeros((n, n, 3))
    img_c[mask] = col
    img_e[mask] = emit
    img_h[mask] = height[:, None]
    img_c = dilate(img_c, mask)
    img_e = dilate(img_e, mask)
    img_h = dilate(img_h, mask)[..., 0]
    save(img_c, os.path.join(out, "ghoul_skin_diff.jpg"))
    save(img_e, os.path.join(out, "ghoul_skin_emit.jpg"))
    save(normal_from_height(img_h, 2.2 * n / 1024), os.path.join(out, "ghoul_skin_nor.jpg"))


def rags(out: str, n: int = 512) -> None:
    """이어 붙는 누더기 천(UV 1 = 약 0.5m): 거친 올 · 얼룩 · 그을린 자리 · 올이 풀린 줄."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    # 이어 붙게: 원통(4D 원환)이 아니라 sin·cos로 감은 3D 점에서 잡음
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6, ys * 10.0], -1).reshape(-1, 3)
    Pw = np.stack([np.cos(ys * 2 * np.pi) * 1.6, np.sin(ys * 2 * np.pi) * 1.6, xs * 10.0], -1).reshape(-1, 3)
    weave = 0.5 + 0.25 * np.sin(xs * 2 * np.pi * 90).reshape(-1) * np.sin(ys * 2 * np.pi * 90).reshape(-1)
    thread = 0.5 * fbm(P * np.array([1, 1, 14.0]), 81, 2) + 0.5 * fbm(Pw * np.array([1, 1, 14.0]), 83, 2)
    stain = fbm(P * 1.5 + 3.0, 91, 4)
    burn = smooth(0.6, 0.75, fbm(P * 2.2 + 9.0, 97, 4))
    base = np.array([0.33, 0.27, 0.2])
    col = base[None] * (0.7 + 0.35 * (weave[:, None] - 0.5) + 0.5 * (thread[:, None] - 0.5)) * (0.65 + 0.6 * stain[:, None])
    col = col * (1 - 0.85 * burn[:, None]) + np.array([0.05, 0.045, 0.04])[None] * 0.85 * burn[:, None]
    h = (0.6 * weave + 0.6 * thread - 0.3 * burn).reshape(n, n)
    save(col.reshape(n, n, 3), os.path.join(out, "ghoul_rags_diff.jpg"))
    save(normal_from_height(h, 3.0), os.path.join(out, "ghoul_rags_nor.jpg"))


def raider_skin(root: str, out: str, n: int = 1024, targets=None, name: str = "raider_skin", beard_k: float = 0.55,
                tone=(0.5, 0.37, 0.3), dirt_k: float = 0.45, brow_k: float = 0.0, scalp=None) -> None:
    """사슬 약탈단 살갗(g1.3.66): 햇빛 없이 그을린 잿빛 도는 살색 + 얼룩 + 먼지·그을음 + 턱 수염 그늘. 피·상처 없음.
    야영지 사람(g1.3.68)도 같은 굽기 — 여자는 수염 0, 때 적게(camp_skin_f), 남자는 때 적게(camp_skin_m)."""
    Vb, VT, faces = fitted_body(root, 1.8, targets or RAIDER_TARGETS)
    body = [f for g, f in faces if g == "body"]
    pos, mask = raster(Vb, VT, body, n)
    P = pos[mask]

    def jc(name: str) -> np.ndarray:
        return Vb[group_ids(faces, name)].mean(0)
    jaw, mouth = jc("joint-jaw"), jc("joint-mouth")
    mott = fbm(P * 7.0, 111, 4)
    fine = fbm(P * 60.0, 113, 3)
    dirt = smooth(0.52, 0.72, fbm(P * 3.5 + 1.0, 117, 4))
    # 수염 그늘: 턱·입 둘레 앞쪽
    d_jaw = np.minimum(np.linalg.norm(P - jaw, axis=1), np.linalg.norm(P - mouth - np.array([0, -0.02, -0.03]), axis=1))
    beard = smooth(0.075, 0.035, d_jaw) * smooth(-0.05, -0.1, P[:, 1] - jaw[1] + 0.06) * (0.6 + 0.4 * fine)
    beard = beard * (beard_k / 0.55)
    tone = np.array(tone)
    col = tone[None] * (0.82 + 0.35 * (mott[:, None] - 0.5) + 0.12 * (fine[:, None] - 0.5))
    col = col * (1 - dirt_k * dirt[:, None]) + np.array([0.13, 0.11, 0.1])[None] * dirt_k * dirt[:, None]
    col = col * (1 - beard[:, None]) + np.array([0.12, 0.1, 0.09])[None] * beard[:, None]
    height = 0.5 * (mott - 0.5) + 0.35 * (fine - 0.5) + 0.2 * beard
    if brow_k > 0:   # 눈썹(g1.3.88 주인공): 눈알 가운데 위 2.4~3cm, 안쪽 끝 → 바깥으로 살짝 아치 · 결 잡음 · 앞면만
        brow = np.zeros(len(P))
        hairs = fbm(P * np.array([900.0, 300.0, 300.0]), 119, 2)
        for side in ("l", "r"):
            e = jc(f"joint-{side}-eye")
            u = (P[:, 0] - e[0]) * np.sign(e[0])             # 바깥쪽 +
            arch = 0.025 + 0.005 * np.clip(1 - ((u - 0.006) / 0.024) ** 2, 0, 1) - 0.004 * smooth(0.012, 0.03, u)
            half = 0.0045 * (1 - 0.5 * smooth(0.0, 0.03, u))   # 꼬리로 갈수록 가늘게(2판: 0.006은 붓 자국처럼 굵었다)
            d = np.abs(P[:, 2] - e[2] - arch)
            brow = np.maximum(brow, smooth(half + 0.003, half - 0.0015, d) * smooth(-0.02, -0.012, u)
                              * smooth(0.034, 0.026, u) * smooth(e[1] + 0.004, e[1] - 0.006, P[:, 1]))
        brow = brow * brow_k * (0.75 + 0.5 * hairs)
        col = col * (1 - brow[:, None]) + np.array([0.075, 0.06, 0.05])[None] * brow[:, None]
        height = height + 0.25 * brow
    if scalp is not None:   # 두피를 머리색으로(g1.3.88 주인공): 짧은 머리 껍질 가장자리가 살갗에서 머리털로 이어지게
        head = jc("joint-head")
        dz = P[:, 2] - head[2]
        nyb = (P[:, 1] - head[1]) / np.maximum(1e-4, np.linalg.norm(P - head, axis=1))   # 앞(-) ~ 뒤(+)
        hair_m = np.maximum(smooth(0.045, 0.07, dz) * smooth(-0.6, -0.35, nyb) * 0 + smooth(0.05, 0.075, dz) * (nyb > -0.45),
                            smooth(-0.08, -0.05, dz) * smooth(0.15, 0.35, nyb))
        side = smooth(0.005, 0.03, dz) * smooth(0.5, 0.7, np.abs(P[:, 0] - head[0]) / np.maximum(1e-4, np.linalg.norm(P - head, axis=1)))
        hair_m = np.maximum(hair_m, side * (nyb > -0.35))
        strands = fbm(P * np.array([400.0, 400.0, 120.0]), 121, 2)
        hair_m = np.clip(hair_m * (0.8 + 0.4 * strands), 0, 1)
        col = col * (1 - hair_m[:, None]) + np.array(scalp)[None] * (0.7 + 0.6 * strands[:, None]) * hair_m[:, None]
    img_c = np.zeros((n, n, 3))
    img_h = np.zeros((n, n, 3))
    img_c[mask] = col
    img_h[mask] = height[:, None]
    save(dilate(img_c, mask), os.path.join(out, f"{name}_diff.jpg"))
    save(normal_from_height(dilate(img_h, mask)[..., 0], 1.2 * n / 1024), os.path.join(out, f"{name}_nor.jpg"))


def _tile_cloth(out: str, name: str, base, seed: int, weave_k: float, stain_k: float, burn_k: float, n: int = 512) -> None:
    ys, xs = np.mgrid[0:n, 0:n] / n
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6, ys * 10.0], -1).reshape(-1, 3)
    Pw = np.stack([np.cos(ys * 2 * np.pi) * 1.6, np.sin(ys * 2 * np.pi) * 1.6, xs * 10.0], -1).reshape(-1, 3)
    weave = 0.5 + 0.25 * np.sin(xs * 2 * np.pi * 90).reshape(-1) * np.sin(ys * 2 * np.pi * 90).reshape(-1)
    thread = 0.5 * fbm(P * np.array([1, 1, 14.0]), seed, 2) + 0.5 * fbm(Pw * np.array([1, 1, 14.0]), seed + 2, 2)
    stain = fbm(P * 1.5 + 3.0, seed + 4, 4)
    burn = smooth(0.62, 0.76, fbm(P * 2.2 + 9.0, seed + 6, 4)) * burn_k
    b = np.array(base)
    col = b[None] * (0.75 + weave_k * (weave[:, None] - 0.5) + 0.5 * (thread[:, None] - 0.5)) * (1 - stain_k + 2 * stain_k * stain[:, None])
    col = col * (1 - 0.85 * burn[:, None]) + np.array([0.05, 0.045, 0.04])[None] * 0.85 * burn[:, None]
    h = (weave_k * weave + 0.6 * thread - 0.3 * burn).reshape(n, n)
    save(col.reshape(n, n, 3), os.path.join(out, f"{name}_diff.jpg"))
    save(normal_from_height(h, 3.0), os.path.join(out, f"{name}_nor.jpg"))


def raider_gear(out: str) -> None:
    """약탈단 옷: 잿빛 도는 거친 모직 웃옷·바지 + 기름 먹은 가죽(자락·허리띠·장화). 조직 색은 탁한 녹 — 적 공격 적색과 멀게."""
    _tile_cloth(out, "raider_cloth", (0.2, 0.18, 0.155), 131, 0.45, 0.3, 0.6)
    _tile_cloth(out, "raider_leather", (0.25, 0.155, 0.09), 151, 0.05, 0.45, 0.25)
    Image.new("RGB", (64, 64), (40, 30, 24)).save(os.path.join(out, "raider_eyes_diff.jpg"), quality=92)


def camp_gear(root: str, out: str) -> None:
    """야영지 사람(g1.3.68): 살갗 둘(남·여) + 흙빛 모직(게임이 사람마다 색을 곱함 — tint_cloth) + 검은 가죽 +
    머리카락(결 따라 긴 잡음, 게임이 사람마다 색을 곱함 — tint_look). 눈은 약탈단 것을 같이 쓴다."""
    raider_skin(root, out, targets=CAMP_M_TARGETS, name="camp_skin_m", beard_k=0.4, tone=(0.56, 0.42, 0.34), dirt_k=0.25)
    raider_skin(root, out, targets=CAMP_F_TARGETS, name="camp_skin_f", beard_k=0.0, tone=(0.6, 0.46, 0.38), dirt_k=0.18)
    # 첫 캡처(g1.3.68): 밝은 모직(0.6)은 어두운 야영지에서 하얀 잠옷처럼 떠 보였다 → 흙빛 모직으로 낮추고 사람마다 색을 곱한다
    _tile_cloth(out, "camp_cloth", (0.5, 0.46, 0.4), 171, 0.5, 0.22, 0.15)
    # 조끼·장화·허리띠: 약탈단 가죽(붉은 갈색)은 등에서 맨살처럼 읽혔다 → 검게 기름 먹은 가죽
    _tile_cloth(out, "camp_leather", (0.15, 0.12, 0.095), 191, 0.05, 0.4, 0.2)
    # g1.3.87 방랑자 긴 외투(시안 i04b·i05b·j03 덧옷): 기름 먹인 갈색 천 — 촘촘한 올(무늬 약하게) + 얼룩 + 닳아 그을린 자리
    _tile_cloth(out, "camp_coat", (0.34, 0.27, 0.2), 211, 0.2, 0.35, 0.12)
    # g1.3.87 세라(늙은 여자 몸): 핏기 없는 살갗 + 얼룩 많게(검버섯 대신 잡음 얼룩)
    raider_skin(root, out, targets=ELDER_F_TARGETS, name="camp_skin_old", beard_k=0.0, tone=(0.6, 0.5, 0.45), dirt_k=0.12)
    n = 512
    ys, xs = np.mgrid[0:n, 0:n] / n
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6, ys * 3.0], -1).reshape(-1, 3)
    strand = fbm(P * np.array([24.0, 24.0, 0.6]), 181, 3)          # 세로(머리 결)로 늘인 잡음 = 머리카락 다발
    clump = fbm(P * np.array([6.0, 6.0, 0.4]) + 2.0, 183, 3)
    v = 0.55 + 0.7 * (strand - 0.5) + 0.35 * (clump - 0.5)
    col = np.array([0.42, 0.33, 0.25])[None] * np.clip(v, 0.15, 1.3)[:, None]
    save(col.reshape(n, n, 3), os.path.join(out, "camp_hair_diff.jpg"))
    save(normal_from_height((strand * 0.8 + clump * 0.4).reshape(n, n), 2.0), os.path.join(out, "camp_hair_nor.jpg"))


def _quilt(out: str, name: str, base, seed: int, lanes: int = 14, n: int = 512, burn_k: float = 0.6) -> None:
    """누빈 천(g1.3.88 주인공 웃옷, 시안 full_warrior_m 「누빈 웃옷」): 세로 골(누빔 줄 사이가 솜으로 불룩) + 박음질 점선 +
    거친 올 + 얼룩·그을음. u = 몸 둘레(rag_uv), v = 높이 → 골이 세로로 선다."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6, ys * 10.0], -1).reshape(-1, 3)
    f = (xs * lanes) % 1.0
    wob = 0.04 * np.sin(ys * 2 * np.pi * 3 + xs * 7)                  # 손바느질이라 줄이 살짝 구불
    lane = np.clip(np.sin(np.pi * np.clip(f + wob, 0, 1)), 0, 1) ** 0.6   # 골 가운데 1 → 박음질 줄 0
    stitch = (smooth(0.06, 0.0, np.minimum(f, 1 - f)) * (np.sin(ys * 2 * np.pi * 140) > -0.2)).reshape(-1)
    thread = fbm(P * np.array([1, 1, 22.0]), seed, 2)
    weave = 0.5 + 0.25 * (np.sin(xs * 2 * np.pi * 110) * np.sin(ys * 2 * np.pi * 110)).reshape(-1)
    stain = fbm(P * 1.5 + 3.0, seed + 4, 4)
    burn = smooth(0.64, 0.78, fbm(P * 2.2 + 9.0, seed + 6, 4)) * burn_k
    b = np.array(base)
    lane1 = lane.reshape(-1)
    # 첫 게임 캡처: 골 밝기 차(0.42)가 굵은 세로 줄무늬로 읽혔다 → 색 차는 작게, 골 모양은 법선이 맡는다
    col = b[None] * (0.9 + 0.08 * lane1[:, None] + 0.25 * (thread[:, None] - 0.5) + 0.12 * (weave[:, None] - 0.5))
    col = col * (0.8 + 0.4 * stain[:, None])
    col = col * (1 - 0.18 * stitch[:, None])
    col = col * (1 - 0.8 * burn[:, None]) + np.array([0.05, 0.045, 0.04])[None] * 0.8 * burn[:, None]
    h = (1.0 * lane1 - 0.3 * stitch + 0.25 * thread + 0.1 * weave - 0.3 * burn).reshape(n, n)
    save(col.reshape(n, n, 3), os.path.join(out, f"{name}_diff.jpg"))
    save(normal_from_height(h, 1.8), os.path.join(out, f"{name}_nor.jpg"))


def _felt(out: str, name: str, base, seed: int, n: int = 512) -> None:
    """눌린 모직(g1.3.88 주인공 두건 목도리, 시안 full_warrior_m): 올 무늬 없이 큰 얼룩 + 고운 보풀 + 닳아 옅어진 자리.
    올 잡음을 한 방향으로 늘이면(_tile_cloth) 돌려 보기에서 나뭇결처럼 읽혔다 → 모든 방향으로 같은 잡음."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6,
                  np.cos(ys * 2 * np.pi) * 1.6, np.sin(ys * 2 * np.pi) * 1.6], -1).reshape(-1, 4)
    P3 = P[:, :3] + P[:, 3:4] * np.array([0.37, 0.71, 0.29])     # 4차원 고리 → 3차원(두 방향 모두 이어 붙음)
    mott = fbm(P3 * 1.4, seed, 4)
    fuzz = fbm(P3 * 30.0, seed + 2, 3)
    pill = smooth(0.62, 0.74, fbm(P3 * 9.0 + 4.0, seed + 4, 3))      # 보풀 뭉친 자리
    worn = smooth(0.58, 0.75, fbm(P3 * 2.6 + 7.0, seed + 6, 4))       # 닳아 옅어진 자리(바랜 갈색)
    b = np.array(base)
    col = b[None] * (0.82 + 0.36 * (mott[:, None] - 0.5) + 0.16 * (fuzz[:, None] - 0.5) - 0.08 * pill[:, None])
    col = col * (1 - 0.25 * worn[:, None]) + np.array([0.3, 0.28, 0.26])[None] * 0.25 * worn[:, None]
    h = (0.35 * fuzz + 0.25 * pill + 0.4 * mott).reshape(n, n)   # 보풀 법선이 세면 털가죽처럼 읽혔다
    save(col.reshape(n, n, 3), os.path.join(out, f"{name}_diff.jpg"))
    save(normal_from_height(h, 0.8), os.path.join(out, f"{name}_nor.jpg"))


def _steel(out: str, name: str, seed: int, n: int = 512) -> None:
    """두드려 편 짙은 쇠(g1.3.88 주인공 무릎 덮개·버클·고리, 시안 full_warrior_m 「주워 입은 강철 조각」): 망치 자국(보로노이 오목)
    + 긁힌 자국 + 기름때·녹 얼룩. 예전 주인공 쇠(밝기 118)는 불빛 아래 반짝이는 크롬 공처럼 읽혔다 → 시안처럼 무딘 짙은 쇠."""
    ys, xs = np.mgrid[0:n, 0:n] / n
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6,
                  np.cos(ys * 2 * np.pi) * 1.6 + np.sin(ys * 2 * np.pi) * 0.9], -1).reshape(-1, 3)
    f1, _f2 = voronoi(P * 5.0, seed)
    dent = smooth(0.0, 0.55, f1)                      # 자국 가운데 0 → 가장자리 1
    scratch = smooth(0.82, 0.9, fbm(P * np.array([2.0, 2.0, 60.0]), seed + 2, 2))
    grime = smooth(0.48, 0.72, fbm(P * 2.0 + 5.0, seed + 4, 4))
    rust = smooth(0.66, 0.8, fbm(P * 3.2 + 11.0, seed + 6, 4))
    col = np.array([0.33, 0.325, 0.32])[None] * (0.85 + 0.2 * dent[:, None] + 0.35 * scratch[:, None])
    col = col * (1 - 0.45 * grime[:, None]) + np.array([0.08, 0.075, 0.07])[None] * 0.45 * grime[:, None]
    col = col * (1 - 0.5 * rust[:, None]) + np.array([0.22, 0.14, 0.09])[None] * 0.5 * rust[:, None]
    h = (0.8 * dent - 0.2 * scratch).reshape(n, n)
    save(col.reshape(n, n, 3), os.path.join(out, f"{name}_diff.jpg"))
    save(normal_from_height(h, 2.5), os.path.join(out, f"{name}_nor.jpg"))


def hero_eyes(root: str, out: str, n: int = 256) -> None:
    """주인공 눈알(g1.3.88): 흰자(어두운 곳에서 튀지 않게 탁하게) + 짙은 갈색 홍채(바깥 테 더 짙게) + 동공.
    약탈단·야영지 눈(한 가지 갈색)을 쓰면 가까이서 눈 전체가 검은 틈으로 보였다. 눈 도우미 UV는 한 귀퉁이라
    mh_base.eye_uv로 0~1로 늘여 굽는다(hero_mh.py도 눈 UV를 같이 늘임) — 텍셀마다 눈알 가운데에서 본 방향(앞 = -y)으로 칠한다."""
    Vb, VT, faces = fitted_body(root, 1.8, HERO_TARGETS)
    VT = [eye_uv(u, v) for u, v in VT]
    img = np.zeros((n, n, 3))
    m = np.zeros((n, n), bool)
    for side in ("l", "r"):
        fl = [f for g, f in faces if g == f"helper-{side}-eye"]
        pos, mask = raster(Vb, VT, fl, n)
        c = Vb[group_ids(faces, f"helper-{side}-eye")].mean(0)
        d = pos[mask] - c
        d = d / np.maximum(1e-6, np.linalg.norm(d, axis=1))[:, None]
        ang = np.arccos(np.clip(-d[:, 1], -1, 1))
        rad = np.arctan2(d[:, 2], d[:, 0])
        streak = 0.5 + 0.5 * np.sin(rad * 23 + 3 * side.count("l")) * np.sin(rad * 9 + 1.0)
        iris = smooth(0.42, 0.36, ang)
        limb = smooth(0.26, 0.38, ang) * iris
        pupil = smooth(0.17, 0.13, ang)
        sclera = np.array([0.5, 0.46, 0.42])[None] * (1 - 0.35 * smooth(0.9, 1.5, ang))[:, None]
        ic = np.array([0.22, 0.15, 0.1])[None] * (0.8 + 0.35 * streak[:, None]) * (1 - 0.45 * limb[:, None])
        col = sclera * (1 - iris[:, None]) + ic * iris[:, None]
        col = col * (1 - pupil[:, None]) + 0.02 * pupil[:, None]
        img[mask] = col
        m |= mask
    save(dilate(img, m, 8), os.path.join(out, "hero_mh_eyes_diff.jpg"))


def hero_gear(root: str, out: str) -> None:
    """주인공 광전사(g1.3.88, 시안 full_warrior_m · 아트 규칙 3-1 「옷은 흙빛·잿빛」): 살갗(옅은 수염 그늘 + 눈썹) · 잿빛 누빈 웃옷 ·
    검은 바지 · 갈색 가죽(장화·허리띠·팔 보호대·주머니) · 갈색 모직 두건 목도리 · 짙은 머리카락. 끈·장갑은 야영지 검은 가죽을 같이 쓴다."""
    # 2판: 눈썹 1.0은 굵은 붓 자국(만화 얼굴)으로 읽혔다 → 옅게 · 수염 그늘은 시안처럼 거뭇하게
    raider_skin(root, out, targets=HERO_TARGETS, name="hero_mh_skin", beard_k=0.5, tone=(0.6, 0.45, 0.37), dirt_k=0.16, brow_k=0.42,
                scalp=(0.11, 0.085, 0.07))
    hero_eyes(root, out)
    # 돌려 보기 캡처: 밝은 잿빛 + 촘촘한 골은 줄무늬 옷처럼 읽혔다 → 시안처럼 짙은 숯빛 + 넓고 옅은 누빔.
    # 2판: 그을음 얼룩(0.6)이 검은 구멍·곰팡이처럼 읽혔다 → 옅게 · 따뜻한 불빛 아래 갈색으로 뜨지 않게 살짝 찬 잿빛
    _quilt(out, "hero_tunic", (0.205, 0.207, 0.2), 221, burn_k=0.22)
    _tile_cloth(out, "hero_trousers", (0.16, 0.15, 0.14), 231, 0.4, 0.25, 0.2)
    # 장화·허리띠·팔 보호대: 첫 게임 캡처에서 불빛 아래 살갗과 같은 색이라 맨다리처럼 읽혔다 → 짙고 탁한 갈색
    _tile_cloth(out, "hero_leather", (0.22, 0.16, 0.115), 241, 0.05, 0.4, 0.18)
    # 두건 목도리: 올이 굵게 보이면 바구니·그물처럼, 한 방향 올 잡음은 나뭇결처럼 읽혔다 → 눌린 모직(_felt).
    # 시안 두건 r:g:b = 1 : 0.81 : 0.68 — 불빛 아래 주황으로 뜨지 않게 그보다 조금 탁하게
    _felt(out, "hero_cowl", (0.27, 0.228, 0.2), 251)
    _steel(out, "hero_mh_iron", 271)
    n = 512
    ys, xs = np.mgrid[0:n, 0:n] / n
    P = np.stack([np.cos(xs * 2 * np.pi) * 1.6, np.sin(xs * 2 * np.pi) * 1.6, ys * 3.0], -1).reshape(-1, 3)
    strand = fbm(P * np.array([30.0, 30.0, 0.6]), 261, 3)
    clump = fbm(P * np.array([7.0, 7.0, 0.4]) + 2.0, 263, 3)
    v = 0.55 + 0.8 * (strand - 0.5) + 0.4 * (clump - 0.5)
    col = np.array([0.13, 0.1, 0.085])[None] * np.clip(v, 0.2, 1.5)[:, None]
    save(col.reshape(n, n, 3), os.path.join(out, "hero_mh_hair_diff.jpg"))
    save(normal_from_height((strand * 0.8 + clump * 0.4).reshape(n, n), 2.0), os.path.join(out, "hero_mh_hair_nor.jpg"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mh", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--only", default="", help="hero = 주인공 질감만(g1.3.88)")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    if a.only == "hero":
        hero_gear(a.mh, a.out)
        return
    skin(a.mh, a.out, a.size)
    rags(a.out)
    raider_skin(a.mh, a.out)
    raider_gear(a.out)
    camp_gear(a.mh, a.out)
    hero_gear(a.mh, a.out)


if __name__ == "__main__":
    main()
