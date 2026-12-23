"""VSCO 2 Community Edition(CC0, github.com/sgossner/VSCO-2-CE) 실제 악기 녹음을 받아 소리 재료로 바꾼다 (g1.3.466).

성훈 님 12-23 「소리가 너무 인위적이야, 싹 다 수정해」: 음악의 현·금관·합창과 룬 종·북이 합성(톱니파·사인파·잡음)이라 티가 났다.
→ 실제 오케스트라 녹음(현악 합주·첼로·콘트라베이스·하프·호른·트롬본·튜바·팀파니·큰북·징·활로 켠 심벌·네팔 종·글로켄슈필·목관)으로 바꾼다.

  python -I tools/audio/fetch_vsco.py            # 받고(git sparse) → $AUDIO_SRC/vsco/<악기>/VS<악기>_<n>.ogg + vsco_notes.json(음 높이)
음 높이는 파일 이름이 아니라 소리에서 직접 잰다(VSCO 묶음마다 옥타브 표기가 달라서).
"""
from __future__ import annotations

import glob
import json
import os
import subprocess
import sys

import numpy as np
import soundfile as sf
from scipy import signal

SRC = os.environ.get("AUDIO_SRC", "/tmp/audio_src")
REPO = os.environ.get("VSCO_DIR", "/tmp/vsco")
HERE = os.path.dirname(os.path.abspath(__file__))
SR = 48000

# 악기 이름 → (저장소 안 경로 glob, 음 높이를 잴지)
INST = {
    "vln": ("Strings/Violin Section/susVib/*.wav", True),
    "vlnT": ("Strings/Violin Section/Trem/*.wav", True),
    "vlnS": ("Strings/Violin Section/Spic/*.wav", True),
    "vla": ("Strings/Viola Section/susvib/*.wav", True),
    "vlaT": ("Strings/Viola Section/trem/*.wav", True),
    "vc": ("Strings/Cello Section/susvib/*.wav", True),
    "vcS": ("Strings/Cello Section/spic/*.wav", True),
    "vcT": ("Strings/Cello Section/trem/*.wav", True),
    "cb": ("Strings/Solo Contrabass/SusVib/*.wav", True),
    "cbS": ("Strings/Solo Contrabass/Spic/*.wav", True),
    "cbT": ("Strings/Solo Contrabass/Trem/*.wav", True),
    "harp": ("Strings/Harp/*.wav", True),
    "hn": ("Brass/F Horn/sus/*.wav", True),
    "hnS": ("Brass/F Horn/stac/*.wav", True),
    "tbn": ("Brass/Tenor Trombone/sus/*.wav", True),
    "tbnS": ("Brass/Tenor Trombone/stac/*.wav", True),
    "tuba": ("Brass/Tuba/sus/*.wav", True),
    "tubaS": ("Brass/Tuba/stac/*.wav", True),
    "fl": ("Woodwinds/Flute/susNV/*.wav", True),
    "bsn": ("Woodwinds/Bassoon/sus/*.wav", True),
    "cla": ("Woodwinds/Clarinet/sus*/*.wav", True),
    "glock": ("Percussion/Glock/*.wav", True),
    "timp": ("Percussion/Timpani/Timpani*_Hit*.wav", False),
    "timpR": ("Percussion/Timpani/Rolls/*.wav", False),
    "bd": ("Percussion/BDrumNewhit*.wav", False),
    "bdrub": ("Percussion/bassdrum_rub*.wav", False),
    "gong": ("Percussion/gongHit*.wav", False),
    "gongS": ("Percussion/gongscrape*.wav", False),
    "cymB": ("Percussion/susCymb1-bow*.wav", False),
    "cymS": ("Percussion/susCymb1-scrape*.wav", False),
    "anvil": ("Percussion/Anvil*.wav", False),
    "brake": ("Percussion/BrakeDrum*.wav", False),
    "nbell": ("Miscellania Raw/Misc 2/NepaleseBells/*.wav", False),
}

SPARSE = sorted({"/" + os.path.dirname(g) + "/" for g, _ in INST.values()} | {"/LICENSE"})


def fetch():
    if not os.path.isdir(os.path.join(REPO, ".git")):
        subprocess.run(["git", "clone", "-q", "--depth", "1", "--filter=blob:none", "--no-checkout",
                        "https://github.com/sgossner/VSCO-2-CE", REPO], check=True)
        subprocess.run(["git", "-C", REPO, "sparse-checkout", "init", "--no-cone"], check=True)
    with open(os.path.join(REPO, ".git/info/sparse-checkout"), "w") as f:
        f.write("\n".join(SPARSE) + "\n")
    subprocess.run(["git", "-C", REPO, "checkout", "-q", "HEAD"], check=True)


def f0(x: np.ndarray) -> float:
    """가운데 0.3초의 기본 주파수(자기상관 — 현·금관은 이것으로 충분)."""
    n = len(x)
    a = int(min(n * 0.3, SR * 0.4))
    seg = x[a: a + int(SR * 0.3)]
    if len(seg) < SR * 0.1:
        seg = x[: int(SR * 0.3)]
    seg = seg - seg.mean()
    ac = signal.fftconvolve(seg, seg[::-1])[len(seg) - 1:]
    lo, hi = int(SR / 2000), int(SR / 25)
    if hi >= len(ac):
        return 0.0
    k = lo + int(np.argmax(ac[lo:hi]))
    # 옥타브 아래로 잘못 잡는 것 막기: 절반 지점이 거의 같으면 절반을 씀
    while k // 2 > lo and ac[k // 2] > 0.9 * ac[k]:
        k //= 2
    return SR / k


def convert():
    notes = {}
    for inst, (pat, pitched) in INST.items():
        out = os.path.join(SRC, "vsco", inst)
        os.makedirs(out, exist_ok=True)
        files = sorted(glob.glob(os.path.join(REPO, pat)))
        for i, p in enumerate(files):
            x, sr = sf.read(p, dtype="float32", always_2d=True)
            x = x.mean(axis=1)
            if sr != SR:
                x = signal.resample_poly(x, SR, sr).astype(np.float32)
            nm = f"VS{inst}_{i:03d}"
            sf.write(os.path.join(out, nm + ".ogg"), x, SR, format="OGG", subtype="VORBIS")
            vel = 1
            b = os.path.basename(p).lower()
            for v in ("_v3", "_v2", "_v1", "_ff", "_f_", "_mf", "_p_", "_pp"):
                if v in b:
                    vel = {"_v3": 3, "_v2": 2, "_v1": 1, "_ff": 3, "_f_": 3, "_mf": 2, "_p_": 1, "_pp": 1}[v]
                    break
            notes[nm] = {"inst": inst, "f0": round(f0(x), 2) if pitched else 0.0, "vel": vel, "src": os.path.relpath(p, REPO)}
        print(inst, len(files))
    with open(os.path.join(HERE, "vsco_notes.json"), "w") as f:
        json.dump(notes, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    if "--no-fetch" not in sys.argv:
        fetch()
    convert()
