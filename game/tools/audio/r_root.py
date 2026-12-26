"""샘굴의 어미 짐승(root_mother)의 목소리·발·앞발 소리와 그 싸움의 규칙 소리(기둥 받힘·부러짐·새끼 울음).

이미 든 짐승·나무·흙 소리를 낮추고 겹쳐 엮는다(원재료를 새로 받지 않는다). 기술 소리는 r_bulwark.py의 root_.
  python3 tools/audio/r_root.py          # game/ 에서
"""
from __future__ import annotations

import json
import os
import subprocess

import numpy as np

from r_bulwark import BANK, ROOT, SR, load

A, W = "enemy/beast_alpha/vo_", "amb/one/wood_creak"
# 이름 → (설명, 갈래 {bus, vol, max, dist, cat}, 몇 벌, 겹[(때, 소리, 크기, 음높이)], 길이)
VOX = dict(bus="Voice", max=2, dist=40, cat="enemy_vox")
SFX = dict(bus="SFX", max=3, dist=36, cat="enemy_act")
BOSS = dict(bus="SFX", max=1, dist=60, cat="boss")
B = "enemy/beast/"
S = {
    # 굴레 쓴 짐승: 주둥이가 묶여 입을 다 못 벌린다. 늑대 소리를 낮추고 짧게, 가죽 끈이 당기는 소리를 얹는다
    "enemy/bridled/vo_spot": ("굴레 쓴 짐승 목소리: 묶인 입으로 내는 낮은 으르렁", dict(VOX, vol=0, dist=30), 4, [(0, B + "vo_idle", 1, -4), (.1, W, .12, 6)], 1.6),
    "enemy/bridled/vo_idle": ("굴레 쓴 짐승 목소리: 코로 새는 숨", dict(VOX, vol=-6, dist=22), 4, [(0, B + "vo_idle", .7, -6), (.3, W, .08, 8)], 1.4),
    "enemy/bridled/vo_attack": ("굴레 쓴 짐승 목소리: 이 사이로 뱉는 소리", dict(VOX, vol=-1, dist=30), 5, [(0, B + "vo_attack", 1, -4)], .7),
    "enemy/bridled/vo_hurt": ("굴레 쓴 짐승 목소리: 맞을 때 끙 하고 막힌 소리", dict(VOX, vol=-2, max=3, dist=30), 5, [(0, B + "vo_hurt", 1, -3)], .6),
    "enemy/bridled/vo_death": ("굴레 쓴 짐승 목소리: 힘이 빠지는 긴 숨", dict(VOX, vol=0, dist=30), 3, [(0, B + "vo_death", 1, -3), (.4, B + "vo_idle", .5, -7)], 2.0),
    "enemy/bridled/attack": ("굴레 쓴 짐승 덤빔: 가죽 끈이 당겨지고 몸이 스침", dict(SFX, vol=-1, dist=28), 4, [(0, B + "attack", 1, -2), (.02, W, .15, 7)], .9),
    "enemy/root_mother/vo_spot": ("어미 짐승 목소리: 땅이 울리는 낮은 경고", dict(VOX, vol=2), 3, [(0, A + "spot", 1, -8), (.12, A + "idle", .7, -11), (.2, W, .25, -7)], 3.2),
    "enemy/root_mother/vo_idle": ("어미 짐승 목소리: 새끼를 달래는 낮은 숨", dict(VOX, vol=-4), 4, [(0, A + "idle", 1, -9), (.3, W, .15, -5)], 2.6),
    "enemy/root_mother/vo_attack": ("어미 짐승 목소리: 덤빌 때", dict(VOX, vol=1), 4, [(0, A + "attack", 1, -7), (.02, "enemy/beast/vo_attack", .4, -9)], 1.8),
    "enemy/root_mother/vo_hurt": ("어미 짐승 목소리: 맞을 때", dict(VOX, vol=-1, max=3), 4, [(0, A + "hurt", 1, -7)], 1.4),
    "enemy/root_mother/vo_death": ("어미 짐승 목소리: 무너지며 길게 빠지는 숨", dict(VOX, vol=2), 3, [(0, A + "death", 1, -8), (.5, A + "idle", .6, -12), (1.1, W, .4, -8)], 4.0),
    "enemy/root_mother/attack": ("어미 짐승 앞발: 무거운 휘두름", dict(SFX, vol=0), 4, [(0, "tell/swing", 1, -7), (.05, A + "attack", .3, -10)], 1.2),
    "enemy/root_mother/step": ("어미 짐승 발: 젖은 흙을 누르는 무거운 발", dict(SFX, vol=0, max=2, dist=30, cat="foot"), 6, [(0, "tell/ground", .8, -5), (.01, "hero/land_gravel", .5, -9), (.03, "enemy/step_paw", .6, -8)], .7),
    "boss/rule_root_hit": ("어미가 뿌리 기둥을 받음: 둔한 부딪힘 → 나무가 길게 비명", dict(BOSS, vol=2), 3, [(0, "tell/ground", 1, -5), (0, "hit/axe_wood", .9, -8), (.08, W, .9, -4), (.2, "interact/rubble_hit", .4, -4)], 2.4),
    "boss/rule_root_break": ("뿌리 기둥이 부러짐: 결이 터지고 토막이 쏟아짐", dict(BOSS, vol=3), 3, [(0, "tell/ground", 1, -7), (0, "hit/axe_wood", 1, -10), (.05, "mod/root_burst", 1, -5), (.12, "hit/blade_wood", .9, -7), (.3, "interact/rubble_break", .6, -5), (.55, "hit/blade_wood", .5, -4)], 3.0),
    "boss/rule_cub_cry": ("새끼가 욺: 짧고 높은 울음 두 번", dict(BOSS, vol=1, dist=45), 3, [(0, "enemy/beast/vo_hurt", .9, 6), (.42, "enemy/beast/vo_hurt", .7, 8)], 1.4),
}


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    for sid, (desc, kind, n, parts, length) in S.items():
        files = []
        for i in range(n):
            out = np.zeros(int(length * SR), np.float32)
            for j, (t, src, g, semi) in enumerate(parts):
                fs = snd[src]["files"]
                x = load(os.path.join(ROOT, fs[(i + j) % len(fs)].replace("res://", "")), semi + (i % 3 - 1) * .5)
                x = x / max(float(np.abs(x).max()), 1e-4) * g * .6
                a = int(t * SR)
                x = x[: max(len(out) - a, 0)]
                out[a:a + len(x)] += x
            on = np.abs(out) > .02
            out = np.tanh(out * (.16 / float(np.sqrt(np.mean(out[on] ** 2)))))
            out = out[: int(np.nonzero(np.abs(out) > .001)[0][-1]) + 1]
            f = min(int(.1 * SR), len(out))
            out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
            rel = f"assets/audio/{sid}/{i}.ogg"
            os.makedirs(os.path.dirname(os.path.join(ROOT, rel)), exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", os.path.join(ROOT, rel)], input=out.astype(np.float32).tobytes(), check=True)
            files.append("res://" + rel)
        snd[sid] = dict(files=files, bus=kind["bus"], vol=kind["vol"], pitch=.03, max=kind["max"], pos=True, loop=False, dist=kind["dist"], cat=kind["cat"], desc=desc)
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("엮음", len(S), "· 전체", bank["count"], "종")


if __name__ == "__main__":
    main()
