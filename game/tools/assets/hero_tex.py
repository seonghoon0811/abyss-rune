"""주인공 질감: 원본 옷 질감 색 바꾸기(잿빛·흙빛) + 직접 만드는 망토·방패 나무·쇠 질감.

아트 규칙 0장 「잿빛 세계, 룬의 빛」: 옷은 흙빛·잿빛 계열, 색은 빛(룬·잿불·스킬)에게만.
원본 Ranger 옷은 밝은 초록 조끼·주황 가죽이라 그대로 쓰면 컨셉과 어긋난다 →
  초록 → 채도를 거의 뺀 어두운 잿빛 천, 주황·갈색 가죽 → 어둡고 바랜 가죽, 밝은 쇠 → 어두운 쇠.
"""
from __future__ import annotations

import io

import numpy as np
from PIL import Image


def _smooth(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _noise(size: int, cells: int, seed: int) -> np.ndarray:
    """값 잡음(0~1): 작은 무작위 격자를 부드럽게 키운다."""
    rng = np.random.default_rng(seed)
    small = Image.fromarray((rng.random((cells, cells)) * 255).astype(np.uint8))
    return np.asarray(small.resize((size, size), Image.BICUBIC), dtype=np.float32) / 255.0


def _fbm(size: int, seed: int, octaves=(4, 8, 16, 32, 64)) -> np.ndarray:
    out = np.zeros((size, size), np.float32)
    amp, tot = 1.0, 0.0
    for i, c in enumerate(octaves):
        out += _noise(size, c, seed + i * 17) * amp
        tot += amp
        amp *= 0.55
    return out / tot


def _normal_from_height(h: np.ndarray, strength: float) -> Image.Image:
    gy, gx = np.gradient(h.astype(np.float32))
    nx, ny = -gx * strength, gy * strength  # OpenGL(+Y 위) 법선
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    rgb = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
    return Image.fromarray((rgb * 255).astype(np.uint8))


def jpg(im: Image.Image, size: int | None = None, quality: int = 90) -> bytes:
    im = im.convert("RGB")
    if size and max(im.size) > size:
        im = im.resize((size, size), Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, "JPEG", quality=quality)
    return b.getvalue()


def retint_outfit(im: Image.Image) -> Image.Image:
    """Ranger 옷 질감(색)을 컨셉 색으로. 색조 영역마다 채도·밝기를 부드럽게 바꾼다(경계 번짐 없이)."""
    hsv = np.asarray(im.convert("RGB").convert("HSV"), dtype=np.float32)
    h, s, v = hsv[..., 0] * (360 / 255), hsv[..., 1] / 255, hsv[..., 2] / 255
    green = _smooth(h, 42, 58) * (1 - _smooth(h, 165, 185)) * _smooth(s, 0.1, 0.22)
    warm = (1 - _smooth(h, 40, 52)) * _smooth(s, 0.15, 0.3)  # 주황·갈색 가죽
    metal = (1 - _smooth(s, 0.08, 0.2)) * _smooth(v, 0.45, 0.7)
    # 초록 천 → 잿빛 천(살짝 따뜻한 회색), 어둡게
    h2 = h * (1 - green) + 32 * green
    s2 = s * (1 - green * 0.85)
    v2 = v * (1 - green * 0.45 * _smooth(v, 0.3, 0.6))  # 원래 어두운 초록(바지)은 더 어둡게 하지 않는다
    # 가죽 → 바래고 어두운 흙빛
    s2 = s2 * (1 - warm * 0.45)
    v2 = v2 * (1 - warm * 0.3)
    # 쇠 → 어둡게, 남은 푸르스름한 기운도 뺀다
    v2 = v2 * (1 - metal * 0.42)
    s2 = s2 * (1 - metal * 0.7)
    out = np.stack([h2 * (255 / 360), np.clip(s2, 0, 1) * 255, np.clip(v2, 0, 1) * 255], -1).astype(np.uint8)
    return Image.fromarray(out, "HSV").convert("RGB")


def tint(im: Image.Image, color: tuple[int, int, int]) -> Image.Image:
    """회색 바탕 질감(머리카락)에 색을 곱한다. 평균 밝기를 color에 맞춘다."""
    a = np.asarray(im.convert("RGB"), dtype=np.float32)
    mean = a.mean()
    out = a / max(mean, 1.0) * np.array(color, np.float32)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def pack_arm(rough: Image.Image, size: int, metal: float = 0.0) -> Image.Image:
    """거칠기 한 장 → glTF ARM(가림 1, 거칠기, 금속)."""
    r = rough.convert("L").resize((size, size), Image.LANCZOS)
    return Image.merge("RGB", (Image.new("L", (size, size), 255), r, Image.new("L", (size, size), int(metal * 255))))


def cloak(size: int = 512, seed: int = 3) -> tuple[Image.Image, Image.Image]:
    """기운 잿빛 망토: 거친 모직 + 덧댄 천 조각 3개(바느질 자국) + 아랫단 흙때·재. v=0이 아랫단."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    low = _fbm(size, seed)
    weave = 0.5 + 0.25 * np.sin(xx * size * 0.9 * np.pi) * np.sin(yy * size * 0.9 * np.pi)
    fiber = _noise(size, 128, seed + 5) * 0.5 + _noise(size, 256, seed + 6) * 0.5
    base = np.array([66, 64, 61], np.float32)  # 잿빛(재를 뒤집어쓴 회색 모직) — g1.1.9 전엔 흙빛 갈색이었다
    val = 0.78 + 0.35 * (low - 0.5) + 0.1 * (fiber - 0.5) + 0.06 * (weave - 0.5)
    col = base[None, None, :] * val[..., None]
    height = 0.6 * weave + 0.4 * fiber
    # 덧댄 천 조각
    patches = [(0.18, 0.55, 0.22, 0.2, (50, 49, 47)), (0.62, 0.3, 0.2, 0.17, (68, 62, 54)),
               (0.45, 0.78, 0.14, 0.12, (56, 54, 51))]
    for cx, cy, w, hgt, pc in patches:
        jx = (_noise(size, 24, int(cx * 100)) - 0.5) * 0.02
        inside = (np.abs(xx - cx + jx) < w / 2) & (np.abs((1 - yy) - cy + jx) < hgt / 2)
        pv = 0.85 + 0.25 * (low - 0.5)
        col[inside] = np.array(pc, np.float32) * pv[inside][:, None]
        height[inside] += 0.35
        # 테두리(가장자리 어둡게) + 바느질(밝은 실 점선)
        edge_x = np.abs(np.abs(xx - cx + jx) - w / 2) < 0.006
        edge_y = np.abs(np.abs((1 - yy) - cy + jx) - hgt / 2) < 0.006
        ring = ((edge_x & (np.abs((1 - yy) - cy) < hgt / 2 + 0.006)) |
                (edge_y & (np.abs(xx - cx) < w / 2 + 0.006)))
        col[ring] *= 0.6
        stitch_band = ((np.abs(np.abs(xx - cx + jx) - (w / 2 - 0.014)) < 0.0035) &
                       (np.abs((1 - yy) - cy) < hgt / 2 - 0.01)) | \
                      ((np.abs(np.abs((1 - yy) - cy + jx) - (hgt / 2 - 0.014)) < 0.0035) &
                       (np.abs(xx - cx) < w / 2 - 0.01))
        dash = (np.sin((xx + yy) * size * 0.55) > 0.2)
        st = stitch_band & dash
        col[st] = np.array([92, 84, 72], np.float32)
        height[st] += 0.2
    # 아랫단 흙때·해짐
    dirt = _smooth(yy, 0.72, 1.0)  # 그림 아래쪽(행 큰 쪽) = v 작은 쪽 = 아랫단
    col *= (1 - 0.35 * dirt * (0.6 + 0.4 * low))[..., None]
    # 얼룩·빛바램
    blot = _smooth(_noise(size, 10, seed + 9), 0.62, 0.8)
    col *= (1 - 0.15 * blot)[..., None]
    diff = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))
    return diff, _normal_from_height(height, 3.0)


def wood(size: int = 512, seed: int = 11) -> tuple[Image.Image, Image.Image]:
    """방패 나무판: 세로 판자 6장, 결, 판자 틈, 그을음·흠집. 색은 어둡고 바랜 나무(채도 낮게)."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    n_planks = 6
    plank = np.floor(xx * n_planks)
    tone = rng.uniform(0.75, 1.1, n_planks)[plank.astype(int)]
    warp = _fbm(size, seed) * 0.35
    grain = 0.5 + 0.5 * np.sin((xx * n_planks * 7 + warp * 6 + plank * 1.7) * np.pi * 2)
    fine = _noise(size, 200, seed + 3)
    base = np.array([74, 62, 50], np.float32)
    val = tone * (0.8 + 0.18 * grain + 0.1 * (fine - 0.5))
    gap = np.abs((xx * n_planks) - np.round(xx * n_planks)) < 0.035
    val[gap] *= 0.35
    soot = _smooth(_fbm(size, seed + 21), 0.5, 0.75)
    val *= 1 - 0.45 * soot
    scratch = np.zeros((size, size), np.float32)
    for _ in range(30):
        x0, y0 = rng.uniform(0, 1, 2)
        ang = rng.uniform(0, np.pi)
        ln = rng.uniform(0.03, 0.12)
        t = np.linspace(0, 1, 60)
        px = ((x0 + np.cos(ang) * ln * t) * size).astype(int) % size
        py = ((y0 + np.sin(ang) * ln * t) * size).astype(int) % size
        scratch[py, px] = 1
    scratch = np.asarray(Image.fromarray((scratch * 255).astype(np.uint8)).resize((size, size)), np.float32) / 255
    val += 0.25 * scratch
    col = base[None, None, :] * val[..., None]
    height = grain * 0.5 + fine * 0.3 - gap * 1.0 - scratch * 0.4
    return Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)), _normal_from_height(height, 4.0)


def iron(size: int = 256, seed: int = 31) -> Image.Image:
    """어두운 쇠: 얼룩 + 잔 흠집. 녹은 붉은색을 피해 어두운 흙빛으로만(적색 = 적 공격 전용)."""
    low = _fbm(size, seed)
    fine = _noise(size, 128, seed + 1)
    v = 0.82 + 0.3 * (low - 0.5) + 0.12 * (fine - 0.5)
    base = np.array([150, 147, 142], np.float32)  # 쇠의 반사색(금속은 바탕색 = 반사색) — 너무 어두우면 검은 판처럼 보인다
    grime = _smooth(low, 0.55, 0.8)
    col = base[None, None, :] * v[..., None]
    col = col * (1 - grime[..., None] * 0.35) + np.array([52, 44, 36], np.float32) * grime[..., None] * 0.35
    return Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))


def fur(size: int = 512, seed: int = 41) -> tuple[Image.Image, Image.Image]:
    """어깨 털가죽(광전사, 아트 규칙 3-1 「넓은 역삼각형」 — g1.2.4): 짐승 털이 u 방향으로 결을 이루고(가늘고 긴
    줄무늬), 끝으로 갈수록(v 큰 쪽 = 아랫단) 어둡고 뭉친다. 붉은 기운은 빼고. v = 0 목 쪽, v = 1 아랫단.
    g1.3.52: 짙은 흙빛(#3d342b) → **잿빛 늑대 털**(#7d776e 안팎, 털끝·뭉친 곳은 짙게). 위(쿼터뷰)에서 보면 어깨가
    주인공 실루엣의 대부분인데, 검은 옷·검은 털이 한 덩어리로 묻혀 '생김새가 별로'의 큰 원인이었다(12-16 13:27)."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    rng = np.random.default_rng(seed)
    # 털 줄기: 가로로 촘촘하고 세로로 긴 잡음(한 방향으로 늘인 잡음 두 겹)
    strands = np.zeros((size, size), np.float32)
    for cells_x, cells_y, amp in ((160, 10, 0.6), (320, 20, 0.4)):
        small = Image.fromarray((rng.random((cells_y, cells_x)) * 255).astype(np.uint8))
        strands += np.asarray(small.resize((size, size), Image.BICUBIC), np.float32) / 255.0 * amp
    clump = _fbm(size, seed + 3, (6, 12, 24))
    tone = 0.75 + 0.45 * (clump - 0.5) + 0.55 * (strands - 0.5)
    base = np.array([128, 122, 112], np.float32)
    tip = _smooth(yy, 0.55, 1.0)          # 아랫단 쪽 털끝: 더 어둡게
    grey = _smooth(_noise(size, 8, seed + 7), 0.55, 0.75)   # 잿빛 얼룩(재를 뒤집어쓴 털)
    col = base[None, None, :] * tone[..., None] * (1 - 0.35 * tip)[..., None]
    col = col * (1 - 0.3 * grey[..., None]) + np.array([150, 146, 138], np.float32) * 0.3 * grey[..., None]
    col *= (0.82 + 0.3 * strands[..., None])   # 털 줄기 대비(밝은 털끝·어두운 결 사이)
    height = 0.7 * strands + 0.5 * clump
    return Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)), _normal_from_height(height, 5.0)



# ------------------------------------------------------------------ 룬 감염자(굶주린 망자)

def _veins(size: int, seed: int) -> np.ndarray:
    """갈라진 핏줄 같은 선(0~1): 잡음 두 겹의 등고선(값이 0.5 근처인 곳)을 가늘게 뽑아 가지처럼 잇는다."""
    a = _fbm(size, seed, (6, 12, 24, 48))
    b = _fbm(size, seed + 101, (10, 20, 40))
    line = np.maximum(1.0 - np.abs(a - 0.5) * 26.0, 0.0) * _smooth(b, 0.42, 0.62)
    return np.clip(line, 0.0, 1.0)


def ghoul_skin(im: Image.Image, seed: int = 61) -> tuple[Image.Image, Image.Image]:
    """살 질감 → 재가 된 피부(잿빛 청회색, 얼룩) + 빛나는 룬 핏줄(빛 지도). 돌려주는 것: (색, 빛)."""
    size = im.size[0]
    a = np.asarray(im.convert("L"), dtype=np.float32) / 255.0
    blot = _fbm(size, seed, (4, 8, 16, 32))
    v = 0.22 + a * 0.28 - (blot - 0.5) * 0.12
    col = np.stack([v * 0.92, v * 0.93, v * 1.0], -1)
    veins = _veins(size, seed + 7)
    col *= (1.0 - veins[..., None] * 0.55)   # 핏줄 둘레는 그을려 어둡게
    glow = np.clip(veins * 1.4 - 0.25, 0, 1) * _smooth(_fbm(size, seed + 13, (3, 6, 12)), 0.38, 0.6)
    emit = np.stack([glow, glow * 0.45, glow * 0.12], -1)
    return (Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)),
            Image.fromarray((np.clip(emit, 0, 1) * 255).astype(np.uint8)))


def ghoul_rags(im: Image.Image, seed: int = 67) -> Image.Image:
    """농부 옷 질감 → 바래고 그을린 누더기(채도 거의 없음, 아래로 갈수록 흙·재 얼룩)."""
    size = im.size[0]
    a = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    g = a.mean(-1, keepdims=True)
    col = g * 0.85 + a * 0.15
    col = col * np.array([0.62, 0.58, 0.54], np.float32)
    soot = _fbm(size, seed, (4, 8, 16, 32, 64))
    col *= (0.75 + 0.35 * soot[..., None])
    return Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
