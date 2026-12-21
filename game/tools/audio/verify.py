"""구운 소리 점검: 빈 소리·잘림·너무 작음/큼·반복 이음매·길이. 사람 귀 대신 숫자로 걸러 낸다.

사용: python -I game/tools/audio/verify.py [--sheet 그림경로 접두]
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np
import soundfile as sf

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bank  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", default="")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    data = json.load(open(bank.BANK_JSON, encoding="utf-8"))
    probs, rows = [], []
    total_s = 0.0
    for sid, e in data["sounds"].items():
        if not sid.startswith(a.only):
            continue
        for f in e["files"]:
            p = os.path.join(bank.ROOT, f.replace("res://", ""))
            x, sr = sf.read(p, dtype="float32", always_2d=True)
            m = x.mean(axis=1)
            dur = len(m) / sr
            total_s += dur
            peak = float(np.abs(x).max())
            rms = 20 * np.log10(np.sqrt(np.mean(m ** 2)) + 1e-9)
            if not np.isfinite(x).all():
                probs.append((sid, f, "NaN"))
            if peak < 0.02:
                probs.append((sid, f, f"거의 무음 peak={peak:.3f}"))
            if peak > 0.999:
                probs.append((sid, f, "잘림(피크 1.0)"))
            if dur < 0.05:
                probs.append((sid, f, f"너무 짧음 {dur:.3f}s"))
            if not e["loop"] and dur > 12:
                probs.append((sid, f, f"한 번 소리가 깁니다 {dur:.1f}s"))
            if e["loop"]:
                w = int(sr * 0.02)
                head = np.sqrt(np.mean(m[:w] ** 2))
                tail = np.sqrt(np.mean(m[-w:] ** 2))
                jump = abs(float(m[0]) - float(m[-1]))
                step = float(np.median(np.abs(np.diff(m[: sr]))) + 1e-6)
                if jump > max(0.05, step * 25):
                    probs.append((sid, f, f"반복 이음매 튐 {jump:.3f}"))
                if min(head, tail) < 1e-4 and max(head, tail) > 1e-2:
                    probs.append((sid, f, "반복 이음매 크기 차이"))
            rows.append((sid, dur, peak, rms))
    print(f"소리 {len(data['sounds'])}종 · 파일 {len(rows)}개 · 전체 길이 {total_s / 60:.1f}분")
    by_bus = {}
    for sid, e in data["sounds"].items():
        by_bus.setdefault(e["bus"], 0)
        by_bus[e["bus"]] += 1
    print("버스별 종 수", by_bus)
    print("문제", len(probs))
    for p in probs[:60]:
        print("  ", *p)
    if a.sheet:
        sheet(rows, a.sheet)
    return 1 if any(p[2] in ("NaN",) for p in probs) else 0


def sheet(rows, prefix):
    """분류별 스펙트로그램 모음(눈으로 빈 소리·이상한 결 확인용)."""
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    data = json.load(open(bank.BANK_JSON, encoding="utf-8"))
    ids = list(data["sounds"])
    for start in range(0, len(ids), 48):
        chunk = ids[start:start + 48]
        fig, axs = plt.subplots(8, 6, figsize=(24, 22))
        for ax, sid in zip(axs.flat, chunk):
            f = data["sounds"][sid]["files"][0]
            x, sr = sf.read(os.path.join(bank.ROOT, f.replace("res://", "")), dtype="float32", always_2d=True)
            m = x.mean(axis=1)[: sr * 12]
            ax.specgram(m + 1e-7, NFFT=1024, Fs=sr, noverlap=512, cmap="magma", vmin=-120)
            ax.set_ylim(0, 12000)
            ax.set_title(sid, fontsize=8)
            ax.tick_params(labelsize=6)
        for ax in axs.flat[len(chunk):]:
            ax.axis("off")
        fig.tight_layout()
        fig.savefig(f"{prefix}{start // 48:02d}.jpg", dpi=55)
        plt.close(fig)


if __name__ == "__main__":
    sys.exit(main())
