"""잿빛 왕관 병사 셋(g1.3.660)의 목소리와 공격 소리.

목소리는 이 셋만 쓰는 Freesound CC0 녹음(목록 = freesound_cc0.json의 vo_crown_*)에서 소리가 난 토막을 잘라 만들고,
공격 소리는 게임에 이미 든 소리를 닿는 때에 맞춰 엮는다(r_bulwark.py와 같은 방법). numpy와 ffmpeg만 있으면 된다.

  python3 tools/audio/r_crown.py     # game/ 에서. 원재료는 $AUDIO_SRC/freesound(fetch_freesound.py가 받아 둠)
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r_bulwark import BANK, BOW, FLESH, GROUND, HEAVY, METAL, ROOT, RUB, SR, STONE, SWING, WOOD, load  # noqa: E402

SRC = os.path.join(os.environ.get("AUDIO_SRC", "/tmp/audio_src"), "freesound")
# 병사 → (기합 녹음들, 아픔 녹음, 음 높이, 이름)
MEN = {"crown_shield": ([481737], 564253, -1.5, "왕관 문짝병"), "crown_spear": ([841313], 803168, 0.0, "왕관 창살병"), "crown_bow": ([558489, 558656], 171758, 0.5, "왕관 활잡이")}
# 공격 소리(닿는 때 = 0.3초): [때, 소리, 크기, 음 높이]
ATTACK = {
    "crown_shield": [(0, "enemy/move_drag", .5, -3), (.08, SWING, .6, -6), (.3, WOOD, 1, -7), (.31, METAL, .4, -10), (.33, GROUND, .5, -3)],
    "crown_spear": [(.06, SWING, .9, -2), (.3, METAL, .7, -7), (.32, STONE, .4, -3)],
    "crown_bow": [(0, "enemy/dummy/creak", .5, 3), (.3, BOW, 1, -2), (.31, METAL, .25, 5)],
}
KINDS = (("spot", 3, 0), ("idle", 4, -6), ("attack", 6, -1), ("hurt", 6, -3), ("death", 3, 0))


def cuts(path: str, semis: float) -> list[np.ndarray]:
    """녹음에서 소리가 난 토막들(조용한 틈에서 자른다), 센 것부터."""
    x = load(path, semis)
    w = SR // 100
    e = np.sqrt(np.convolve(x * x, np.ones(w) / w, "same"))[::w]
    on = e > max(e.max() * .10, 1e-4)
    out, a = [], None
    for i in range(len(on) + 1):
        live = i < len(on) and on[max(i - 7, 0):i + 1].any()              # 0.07초까지의 틈은 이어진 소리로 본다
        if live and a is None:
            a = i
        elif not live and a is not None:
            if (i - a) * w > SR * .12:
                out.append(x[max(a * w - SR // 100, 0):i * w].copy())
            a = None
    return sorted(out, key=lambda q: -float(np.abs(q).max()))


def ease(x: np.ndarray, longest: float, tail: float = .12) -> np.ndarray:
    x = x[: int(longest * SR)].copy()
    f = min(int(tail * SR), len(x) // 2)
    x[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
    x[:200] *= np.linspace(0, 1, 200, dtype=np.float32)
    return x / max(float(np.abs(x).max()), 1e-4) * .8


def save(rel: str, x: np.ndarray) -> str:
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", path], input=x.astype(np.float32).tobytes(), check=True)
    return "res://" + rel


def voice(what: str, i: int, efforts: list[np.ndarray], hurts: list[np.ndarray]) -> np.ndarray:
    if what == "attack":
        return ease(efforts[i % len(efforts)], .45)
    if what == "spot":                                                    # 알아챔: 짧은 외침 두 번
        a, b = ease(efforts[(i * 2) % len(efforts)], .35), ease(efforts[(i * 2 + 1) % len(efforts)], .4) * .8
        gap = np.zeros(int(.06 * SR), np.float32)
        return np.concatenate([a, gap, b])
    if what == "idle":                                                    # 서성임: 작은 토막을 낮게
        return ease(efforts[-1 - i % max(len(efforts) // 2, 1)], .9, .3) * .5
    if what == "hurt":
        return ease(hurts[i % len(hurts)], .6)
    return ease(max(hurts[: 6], key=len) if i == 0 else hurts[i % len(hurts)], 1.6, .5)


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    for who, (eff, hurt, semis, name) in MEN.items():
        efforts = [c for e in eff for c in cuts(f"{SRC}/vo_crown_effort/FSvo_crown_effort_{e}.ogg", semis)]
        hurts = cuts(f"{SRC}/vo_crown_hurt/FSvo_crown_hurt_{hurt}.ogg", semis)
        print(name, "기합 토막", len(efforts), [round(len(c) / SR, 2) for c in efforts[:8]], "아픔 토막", len(hurts), [round(len(c) / SR, 2) for c in hurts[:8]])
        for what, n, vol in KINDS:
            files = [save(f"assets/audio/enemy/{who}/vo_{what}/{i}.ogg", voice(what, i, efforts, hurts)) for i in range(n)]
            snd[f"enemy/{who}/vo_{what}"] = dict(files=files, bus="Voice", vol=vol, pitch=.04, max=3 if what == "hurt" else 2, pos=True, loop=False, dist=28, cat="enemy_vox", desc=f"{name} 목소리 — {what}")
        files = []
        for i in range(4):
            out = np.zeros(int(1.4 * SR), np.float32)
            for j, (t, sid, g, semi) in enumerate(ATTACK[who]):
                src = snd[sid]["files"]
                x = load(os.path.join(ROOT, src[(i + j) % len(src)].replace("res://", "")), semi + i * .35 - .5)[: SR]
                a = int(t * SR)
                x = x[: len(out) - a]
                out[a:a + len(x)] += x / max(float(np.abs(x).max()), 1e-4) * g * .6
            loud = float(np.sqrt(np.mean(out[np.abs(out) > .02] ** 2)))
            files.append(save(f"assets/audio/enemy/{who}/attack/{i}.ogg", ease(np.tanh(out * (.16 / loud)), 1.3, .3)))
        snd[f"enemy/{who}/attack"] = dict(files=files, bus="SFX", vol=0, pitch=.03, max=3, pos=True, loop=False, dist=30, cat="enemy_act", desc=f"{name} 공격")
    bank["count"], bank["files"] = len(snd), sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
