"""주인공 옷·가죽·쇠 질감을 실제 스캔 사진(CC0)에서 굽는다(주인공 다시 짓기, g1.3.142~).

왜: g1.3.88 주인공 천·가죽은 코드로 만든 잡음(mh_skin_tex._quilt·_felt·_tile_cloth)이라 가까이 보면 나뭇결·판자처럼 읽혔다
(그림 g1-shots/hero-rebuild-01-지금-원인-가까이.jpg ③). → ambientCG·Poly Haven 스캔(올·누빔·가죽 주름·쇠 긁힘이 실제 사진)을
시안 색으로 물들여 쓴다. 무늬(밝기 결)는 원본을 지키고, 평균 색만 시안 RGB에 맞춘다.

  python3 scan_tex.py --src <받은 자료 폴더(build_assets fetch 캐시)> --out <질감 폴더> [--only 이름,…]

각 재질 → <이름>_diff.jpg(sRGB 바탕색) · <이름>_nor.jpg(OpenGL 법선) · <이름>_arm.jpg(R 가림 · G 거칠기 · B 쇠).
"""
from __future__ import annotations

import argparse
import os

import numpy as np
from PIL import Image

# 이름 → (저장소, 원본 묶음 상대 경로 접두어, 원본 형식, 시안 바탕색 sRGB, 무늬 대비, 거칠기 배율·더함, 쇠, 한 장을 몇 번 되풀이)
#   형식 acg = ambientCG(<접두어>_Color.jpg …), ph = Poly Haven(<접두어>_diff_1k.jpg …)
SCANS = {
    # 누빈 잿빛 웃옷(시안 웃옷 54/49/44 · 누빔 칸): 실제 누빈 천 사진. 따뜻한 불빛 아래 갈색으로 뜨지 않게 살짝 찬 잿빛
    # 올은 실제 삼베·무명 스캔(Fabric063), 누빔은 시안처럼 세로 골(약 4.7cm) + 가로 박음(14cm)을 그 위에 솜 부풂으로 얹는다
    # (격자 누빔 스캔 Fabric049는 넓은 자락에서 바둑판 치마·킬트처럼 읽혔다)
    "hero_tunic": ("ambientcg-materials-fabric-3", "Fabric063/1K-JPG/Fabric063_1K-JPG", "acg", (64, 63, 58), 0.9, (1.0, 0.05), 0.0, 4),
    # 검은 바지: 촘촘한 짙은 올
    "hero_trousers": ("ambientcg-materials-fabric-2", "Fabric042/1K-JPG/Fabric042_1K-JPG", "acg", (40, 37, 34), 0.8, (1.0, 0.0), 0.0, 2),
    # 장화·팔 보호대·주머니(시안 장화 24/18/13 = 그늘 속 짙은 갈색): 닳고 갈라진 가죽
    "hero_leather": ("ambientcg-materials-leather-2", "Leather033A/1K-JPG/Leather033A_1K-JPG", "acg", (64, 46, 33), 0.75, (0.9, 0.05), 0.0, 1),
    # 끈·허리띠·장갑: 짙은 가죽
    "hero_strap": ("ambientcg-materials-leather", "Leather002/1K-JPG/Leather002_1K-JPG", "acg", (44, 32, 24), 0.8, (0.9, 0.05), 0.0, 1),
    # 두건 목도리(시안 78/63/53 갈색 모직): 눌린 모직(caban) 결
    "hero_cowl": ("polyhaven-textures-textiles-and-leather", "caban/1k/caban", "ph", (84, 69, 57), 1.0, (1.0, 0.05), 0.0, 1),
    # 망토: 거친 삼베 올 — 그을린 숯빛 갈색
    "hero_cloak": ("polyhaven-textures-textiles-and-leather-2", "hessian_380/1k/hessian_380", "ph", (50, 45, 40), 0.85, (1.0, 0.0), 0.0, 2),
    # 쇠 무릎·팔 고리(시안 무릎 66/60/54 · 무딘 짙은 쇠): 두드리고 긁힌 판
    "hero_mh_iron": ("polyhaven-textures-metal", "metal_plate_02/1k/metal_plate_02", "ph", (92, 88, 82), 0.85, (0.95, 0.05), 0.8, 1),
}


def files(kind: str, base: str) -> dict:
    if kind == "acg":
        return {"col": f"{base}_Color.jpg", "nor": f"{base}_NormalGL.jpg", "rough": f"{base}_Roughness.jpg",
                "ao": f"{base}_AmbientOcclusion.jpg"}
    return {"col": f"{base}_diff_1k.jpg", "nor": f"{base}_nor_gl_1k.jpg", "rough": f"{base}_rough_1k.jpg", "ao": f"{base}_ao_1k.jpg"}


def patterns() -> dict[str, list[str]]:
    """build_assets fetch용 sparse-checkout 무늬(저장소 → 파일들)."""
    p: dict[str, list[str]] = {}
    for repo, base, kind, *_ in SCANS.values():
        p.setdefault(repo, []).extend("/" + f for f in files(kind, base).values())
    return p


def _lin(c: np.ndarray) -> np.ndarray:
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _srgb(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def _load(path: str, size: int, rep: int, gray: bool = False) -> np.ndarray:
    im = Image.open(path).convert("L" if gray else "RGB")
    tile = size // rep
    im = im.resize((tile, tile), Image.LANCZOS)
    a = np.asarray(im, dtype=np.float32) / 255.0
    return np.tile(a, (rep, rep) if gray else (rep, rep, 1))


QUILT = {"hero_tunic": (6, 2)}   # 한 장(0.28m)에 세로 골 6줄 · 가로 박음 2줄


def _quilt(size: int, cols: int, rows: int):
    """누빔 솜 부풂 높이(0~1)와 박음선 그늘: 골 가운데가 부풀고 박음선에서 꺼진다. 줄마다 조금씩 흔들려 손바느질처럼."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    wob = 0.0012 * np.sin(y * np.pi * 2 * 3 + 1.3) + 0.0008 * np.sin(y * np.pi * 2 * 7)
    fx = (x + wob) * cols % 1.0
    fy = (y + 0.004 * np.sin(x * np.pi * 2 * 5)) * rows % 1.0
    hx = np.sin(np.pi * fx) ** 0.6
    dy = np.minimum(fy, 1 - fy)
    hy = 1.0 - 0.7 * np.exp(-(dy / 0.06) ** 2)
    h = hx * hy
    seam = np.maximum(np.exp(-((np.minimum(fx, 1 - fx)) / 0.012) ** 2), 0.8 * np.exp(-(dy / 0.008) ** 2))
    return h, seam


def _height_normal(h: np.ndarray, k: float) -> np.ndarray:
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def bake(src: str, out: str, name: str, size: int = 1024) -> None:
    repo, base, kind, rgb, contrast, (r_mul, r_add), metal, rep = SCANS[name]
    f = {k: os.path.join(src, repo, v) for k, v in files(kind, base).items()}
    col = _lin(_load(f["col"], size, rep))
    lum = col @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    detail = (lum / max(1e-4, float(np.median(lum)))) ** contrast
    detail = np.clip(detail, 0.15, 3.0)
    hue = col / np.maximum(lum[..., None], 1e-4)        # 원본 색 기운(얼룩·바램)을 조금만 남긴다
    hue = 1.0 + 0.18 * (hue / hue.reshape(-1, 3).mean(0) - 1.0)
    target = _lin(np.array(rgb, np.float32) / 255.0)
    diff = target[None, None, :] * detail[..., None] * hue
    quilt = QUILT.get(name)
    if quilt:
        qh, seam = _quilt(size, *quilt)
        diff *= (0.72 + 0.28 * qh)[..., None] * (1.0 - 0.35 * seam)[..., None]
    Image.fromarray((_srgb(diff) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, f"{name}_diff.jpg"), quality=90)
    nor = _load(f["nor"], size, rep)
    if quilt:   # 스캔 올 법선 위에 누빔 부풂 법선을 섞는다(UDN 섞기)
        qn = _height_normal(qh, 9.0)
        sn = nor * 2.0 - 1.0
        mix = np.stack([sn[..., 0] + qn[..., 0], sn[..., 1] + qn[..., 1], sn[..., 2]], -1)
        nor = mix / np.linalg.norm(mix, axis=-1, keepdims=True) * 0.5 + 0.5
    Image.fromarray((nor * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, f"{name}_nor.jpg"), quality=92)
    rough = np.clip(_load(f["rough"], size, rep, gray=True) * r_mul + r_add, 0.05, 1.0)
    ao = _load(f["ao"], size, rep, gray=True) if os.path.exists(f["ao"]) else np.ones_like(rough)
    if quilt:
        ao = ao * (0.75 + 0.25 * qh)
    arm = np.stack([ao, rough, np.full_like(rough, metal)], -1)
    Image.fromarray((arm * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, f"{name}_arm.jpg"), quality=92)
    print(f"스캔 질감 {name}: {repo}/{base} · 평균 sRGB {(_srgb(diff.reshape(-1, 3).mean(0)) * 255).astype(int).tolist()}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for n in (a.only.split(",") if a.only else SCANS):
        bake(a.src, a.out, n, a.size)


if __name__ == "__main__":
    main()
