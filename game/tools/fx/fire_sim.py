"""불꽃 묶음(g1.3.78): 2D 연소 유체 시뮬레이션으로 이어 도는 불꽃 애니메이션을 만든다 — 이미지 붙이기 아님.

디아블로4·POE2의 불도 '시뮬레이션해서 구운 불꽃 묶음(flipbook)을 카메라를 보는 판 여러 겹에 띄우기'다.
여기서는 그 묶음을 직접 계산한다.

  - 속도장(u, v)·온도(T)를 격자에서 푼다: 반 라그랑주 이류(bilinear), 부력(뜨거우면 위로),
    소용돌이 가둠(vorticity confinement — 불 혀가 말려 올라가는 모양), 압력 투영(DCT로 푸아송 풀이, 벽은 노이만).
  - 불 밑(연료)은 시간에 따라 숨 쉬는 덩어리로 넣고, 위로 흐르는 '식힘 잡음'이 불꽃을 혀로 찢는다(Stam의 실시간 불 기법).
  - 색은 게임 셰이더(fire.gdshader)가 온도로 칠한다 → 같은 묶음으로 잿불·룬 금빛·뒤틀린 자줏빛 불을 다 만든다.

불마다 움직임이 달라 묶음을 따로 계산한다(PRESETS):
  bonfire  큰 화톳불 — 넓은 연료, 혀 여럿이 덤불처럼
  campfire 모닥불·화로 — 가운데가 두터운 불 하나
  field    타는 땅 — 바닥에서 곧게 솟는 넓은 불길(룬과 엮은 기술 이펙트)
  torch    횃불 — 좁은 연료, 빠르게 솟고 바람에 흔들리며 길게 늘어짐
  candle   촛불 — 아주 작은 연료, 잔잔한 물방울 모양이 가끔 떨림(격자도 작게)
  (심연 불은 따로 굽지 않는다 — 실처럼 말려 오르는 묶음이 분홍 번개로 읽혀서, 검은 불도 bonfire를 느리게 씀)

출력: <out>/fire_<이름>.png — 8×8칸, 회색 한 채널 = √온도(어두운 쪽 단계를 아끼려고 제곱근).
      처음 16장은 끝 16장과 겹쳐 섞어(크로스페이드) 64장이 끊김 없이 돈다.
쓰기: /tmp/uienv/bin/python -I tools/fx/fire_sim.py --out assets/fx [--only torch,candle] [--preview /tmp/firep]
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy.fft import dctn, idctn
from scipy.ndimage import gaussian_filter, map_coordinates

GRID = 8                 # 8×8 = 64장
LOOP = 16                # 끝과 처음을 섞는 장 수

BASE = dict(W=192, H=310, FW=128, FH=256, BOT=8, fuel_w=0.3, fuel_lo=0.55, fuel_var=0.9, fuel_cut=0.12, fuel_sx=5.0,
            up=1.6, buoy=0.2, jit=0.07, vort=0.2, damp_u=0.965, cool=(0.0035, 0.022, 0.014, 0.006), sway=0.0,
            steps=2, warm=260, seed=7, jit_s=7.0,
            smooth=0.0,   # 속도를 살짝 고르게(칸) — 세게 흔들면 한 칸 걸러 어긋나 불 가장자리가 빗살처럼 나온다
            rise=0.0)   # rise = 고르게 밀어 올리는 바람(칸/걸음). 부력만으로 솟으면 옆 공기를 빨아들여 넓은 불도 가는 줄 하나로 모인다
PRESETS = {
    # 혀 여럿이 덤불처럼: 연료를 띄엄띄엄(낮은 바탕 + 큰 숨) 넣고, 잘게 흔들고, 위에서 빨리 식혀 머리 버섯·실 꼬리를 끊는다.
    "campfire": dict(warm=500, fuel_w=0.3, fuel_lo=0.2, fuel_var=1.5, fuel_cut=0.22, fuel_sx=2.4, up=2.3, buoy=0.2,
                     jit=0.16, jit_s=3.5, vort=0.22, cool=(0.004, 0.016, 0.024, 0.012)),
    "bonfire": dict(warm=500, fuel_w=0.4, fuel_lo=0.15, fuel_var=1.6, fuel_cut=0.25, fuel_sx=2.2, up=2.4, buoy=0.2,
                    jit=0.16, jit_s=3.5, vort=0.22, cool=(0.004, 0.016, 0.024, 0.012), seed=11),
    # 타는 땅(룬 숨등): 곧게 솟는 넓은 불길. 화톳불은 실처럼 말려 올라 여럿을 겹치면 위에서 바닥 무늬로 읽혔다 → 소용돌이와 흔들기를 줄이고 연료를 두껍게.
    "field": dict(W=256, H=334, BOT=30, FW=192, FH=256, warm=400, fuel_w=0.4, fuel_lo=0.25, fuel_var=1.4, fuel_cut=0.2, fuel_sx=5.0, up=0.8, buoy=0.09,
                  jit=0.32, jit_s=7.0, vort=0.2, damp_u=0.96, cool=(0.0, 0.045, 0.1, 0.004), rise=2.5, smooth=0.9, seed=23),
    "torch": dict(warm=400, fuel_w=0.18, fuel_lo=0.4, fuel_var=1.2, fuel_cut=0.2, fuel_sx=2.5, up=2.8, buoy=0.24,
                  jit=0.16, jit_s=3.0, vort=0.2, cool=(0.005, 0.02, 0.028, 0.022), sway=0.08, seed=5),
    "candle": dict(W=96, H=170, FW=64, FH=128, BOT=6, fuel_w=0.09, fuel_lo=0.95, fuel_var=0.25, fuel_cut=0.02,
                   fuel_sx=8.0, up=1.2, buoy=0.12, jit=0.012, vort=0.05, damp_u=0.9, cool=(0.012, 0.012, 0.004, 0.02),
                   sway=0.015, seed=3),
}


def wrap_noise(rng, shape, sigma):
    """이어 붙는(가장자리가 이어진) 매끈한 잡음, 0~1."""
    n = gaussian_filter(rng.standard_normal(shape), sigma, mode="wrap")
    n -= n.min()
    return n / max(n.max(), 1e-6)


class Fire:
    def __init__(self, p: dict):
        self.p = p
        W, H = p["W"], p["H"]
        self.rng = np.random.default_rng(p["seed"])
        self.u = np.zeros((H, W))
        self.v = np.zeros((H, W))
        self.T = np.zeros((H, W))
        self.t = 0
        jj, ii = np.meshgrid(np.arange(W, dtype=float), np.arange(H, dtype=float))
        self.X, self.Y = jj, ii
        k = W / 192.0   # 작은 격자(촛불)는 잡음 결도 작게
        self.cool_big = wrap_noise(self.rng, (H * 4, W), (9.0 * k, 6.0 * k))
        self.cool_small = wrap_noise(self.rng, (H * 4, W), (3.0 * k, 2.2 * k))
        self.fuel_t = wrap_noise(self.rng, (4096, W), (14.0, p["fuel_sx"] * k))
        self.jit = wrap_noise(self.rng, (H * 4, W), (p["jit_s"] * k, p["jit_s"] * k)) - 0.5
        self.wind = wrap_noise(self.rng, (4096,), 40.0) - 0.5
        lx = 2.0 * np.cos(np.pi * np.arange(W) / W) - 2.0
        ly = 2.0 * np.cos(np.pi * np.arange(H) / H) - 2.0
        self.lap = ly[:, None] + lx[None, :]
        self.lap[0, 0] = 1.0

    def advect(self, f):
        W, H = self.p["W"], self.p["H"]
        x = np.clip(self.X - self.u, 0, W - 1)
        y = np.clip(self.Y - self.v - self.p["rise"], 0, H - 1)
        return map_coordinates(f, [y, x], order=1, mode="nearest")

    def project(self):
        u, v = self.u, self.v
        div = np.zeros_like(u)
        div[:, 1:-1] += (u[:, 2:] - u[:, :-2]) * 0.5
        div[1:-1, :] += (v[2:, :] - v[:-2, :]) * 0.5
        ph = dctn(div, type=2, norm="ortho") / self.lap
        ph[0, 0] = 0.0
        pr = idctn(ph, type=2, norm="ortho")
        u[:, 1:-1] -= (pr[:, 2:] - pr[:, :-2]) * 0.5
        v[1:-1, :] -= (pr[2:, :] - pr[:-2, :]) * 0.5
        u[:, 0] = u[:, -1] = 0.0
        v[0, :] = np.maximum(v[0, :], 0.0)

    def vorticity(self, eps):
        u, v = self.u, self.v
        w = np.zeros_like(u)
        w[1:-1, 1:-1] = (v[1:-1, 2:] - v[1:-1, :-2]) * 0.5 - (u[2:, 1:-1] - u[:-2, 1:-1]) * 0.5
        aw = np.abs(w)
        gx = np.zeros_like(u)
        gy = np.zeros_like(u)
        gx[:, 1:-1] = (aw[:, 2:] - aw[:, :-2]) * 0.5
        gy[1:-1, :] = (aw[2:, :] - aw[:-2, :]) * 0.5
        mag = np.sqrt(gx * gx + gy * gy) + 1e-6
        self.u += eps * (gy / mag * w)
        self.v += eps * (-gx / mag * w)

    def step(self):
        p, t = self.p, self.t
        W, H, FW, FH, BOT = p["W"], p["H"], p["FW"], p["FH"], p["BOT"]
        xs = (np.arange(W) - W * 0.5) / (FW * p["fuel_w"])
        base = np.clip(1.0 - xs * xs, 0.0, 1.0) ** 0.8
        breathe = self.fuel_t[(t * 3) % 4096]
        fuel = np.clip(base * (p["fuel_lo"] + p["fuel_var"] * breathe) - p["fuel_cut"], 0.0, 1.0)
        rows = slice(1, BOT - 1)   # 잘라 내는 곳(BOT)보다 아래 → 연료 띠가 묶음에 가로줄로 안 찍힘
        self.T[rows, :] = np.maximum(self.T[rows, :], fuel[None, :])
        self.v[rows, :] = np.maximum(self.v[rows, :], fuel[None, :] * p["up"])
        self.v += p["buoy"] * self.T
        j = np.roll(self.jit, -t * 2, axis=0)[:H]
        self.u += p["jit"] * j * np.clip(self.T * 2.0, 0.0, 1.0)
        if p["sway"]:   # 바람: 천천히 바뀌는 옆 힘(불이 뜨거운 곳만)
            self.u += p["sway"] * self.wind[t % 4096] * np.clip(self.T * 3.0, 0.0, 1.0)
        self.vorticity(p["vort"])
        self.v *= 0.995
        self.u *= p["damp_u"]
        if p["smooth"]:
            self.u = gaussian_filter(self.u, p["smooth"])
            self.v = gaussian_filter(self.v, p["smooth"])
        self.project()
        self.u, self.v = self.advect(self.u), self.advect(self.v)
        self.T = self.advect(self.T)
        off = (t * 3) % (H * 3)
        cb = self.cool_big[off:off + H]
        cs = self.cool_small[off:off + H]
        hgt = (np.arange(H) / H)[:, None]
        k0, kb, ks, kh = p["cool"]
        cool = k0 + kb * cb ** 2 + ks * cs ** 3 + kh * hgt
        self.T -= np.minimum(self.T, cool)
        fade = np.clip((np.arange(H) - (BOT + FH + 6)) / 30.0, 0.0, 1.0)[:, None]
        self.T *= 1.0 - fade
        self.t += 1

    def frame(self):
        p = self.p
        x0 = (p["W"] - p["FW"]) // 2
        T = np.clip(self.T[p["BOT"]:p["BOT"] + p["FH"], x0:x0 + p["FW"]], 0.0, 1.0)
        if p["smooth"]:
            T = gaussian_filter(T, (1.3, 0.5))
        return np.sqrt(T)[::-1]   # 위가 위로


def preview_color(s):
    """미리보기 전용: 게임 셰이더 잿불 띠와 비슷하게(검은 바탕)."""
    T = s ** 2
    stops = [(0.0, (0, 0, 0)), (0.12, (0.25, 0.03, 0.0)), (0.3, (0.85, 0.22, 0.02)), (0.55, (1.0, 0.55, 0.12)),
             (0.8, (1.0, 0.82, 0.45)), (1.0, (1.0, 0.95, 0.8))]
    out = np.zeros(T.shape + (3,))
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        m = (T >= a) & (T <= b)
        k = ((T - a) / (b - a))[..., None]
        out[m] = (np.array(ca) * (1 - k) + np.array(cb) * k)[m]
    out *= np.clip(T * 3.0, 0.0, 1.0)[..., None]
    return np.clip(out ** (1 / 2.2), 0, 1)


def build(name: str, out: str, preview: str) -> None:
    p = dict(BASE)
    p.update(PRESETS[name])
    f = Fire(p)
    for _ in range(p["warm"]):
        f.step()
    n = GRID * GRID
    rec = []
    for _ in range(n + LOOP):
        for _ in range(p["steps"]):
            f.step()
        rec.append(f.frame())
    frames = []
    for i in range(n):
        if i < LOOP:
            k = (i + 0.5) / LOOP
            frames.append(rec[i] * k + rec[n + i] * (1 - k))
        else:
            frames.append(rec[i])
    FW, FH = p["FW"], p["FH"]
    sheet = np.zeros((FH * GRID, FW * GRID), np.uint8)
    for i, fr in enumerate(frames):
        r, c = divmod(i, GRID)
        sheet[r * FH:(r + 1) * FH, c * FW:(c + 1) * FW] = np.clip(fr * 255 + 0.5, 0, 255).astype(np.uint8)
    os.makedirs(out, exist_ok=True)
    path = os.path.join(out, f"fire_{name}.png")
    Image.fromarray(sheet).save(path)
    print("저장", path, sheet.shape)
    if preview:
        os.makedirs(preview, exist_ok=True)
        strip = np.concatenate([preview_color(frames[i]) for i in range(0, n, 8)], axis=1)
        Image.fromarray((strip * 255).astype(np.uint8)).save(os.path.join(preview, f"{name}.png"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/fx")
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    names = [s for s in a.only.split(",") if s] or list(PRESETS)
    for nm in names:
        build(nm, a.out, a.preview)


if __name__ == "__main__":
    main()
