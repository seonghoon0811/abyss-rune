"""대성당의 큰 종과 룬 창 소리(3막 메인 q_m06): 있는 소리를 낮추고 겹쳐 새로 엮는다. 되풀이해 돌려도 같다.

  python3 tools/audio/minster_bell.py"""
import json
import os
import subprocess

import numpy as np

from r_bulwark import BANK, ROOT, SR, load

# 이름: (설명, 길이, [(때, 소리, 크기, 반음)], 낮은 쪽만 남길 때(초) 또는 None)
S = {
    "world/great_bell": ("대성당의 큰 종: 줄에 끌려 두 번 울리고, 세 번째는 바닥 밑에서 낮게 난다", 11.0,
                         [(0.0, "world/bell_warn", 1.0, -9), (0.03, "hit/blade_metal", .35, -12), (0.0, "boss/move_death_bell", .5, -7), (3.4, "world/bell_warn", .9, -9), (3.43, "hit/blade_metal", .3, -12), (3.4, "boss/move_death_bell", .45, -7),
                          (7.0, "boss/move_death_bell", 1.0, -17), (7.05, "tell/ground", .9, -9), (7.5, "interact/rubble_break", .5, -10)]),
    "world/rune_window": ("꺼진 룬 창이 켜짐: 홈을 따라 빛이 차오르고 유리가 울림", 3.0,
                          [(0.0, "interact/altar_done", 1.0, -3), (0.15, "hit/blade_crystal", .35, -5), (0.6, "interact/stele_done", .6, 2)]),
}
bank = json.load(open(BANK, encoding="utf-8")); snd = bank["sounds"]
for k, (desc, sec, parts) in S.items():
    files = []
    for i in range(2):
        out = np.zeros(int(sec * SR), np.float32)
        for j, (t, sid, g, semi) in enumerate(parts):
            src = snd[sid]["files"]; x = load(os.path.join(ROOT, src[(i + j) % len(src)].replace("res://", "")), semi + .3 * i)
            x = x / max(float(np.abs(x).max()), 1e-4) * g * .6; a = int(t * SR); x = x[:max(len(out) - a, 0)]; out[a:a + len(x)] += x
        out = np.tanh(out * (.15 / float(np.sqrt(np.mean(out[np.abs(out) > .02] ** 2)))))
        end = int(np.nonzero(np.abs(out) > .001)[0][-1]) + 1; out = out[:end]; f = min(int(.4 * SR), end); out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
        rel = "assets/audio/%s/%d.ogg" % (k, i); os.makedirs(os.path.dirname(os.path.join(ROOT, rel)), exist_ok=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", os.path.join(ROOT, rel)], input=out.astype(np.float32).tobytes(), check=True)
        files.append("res://" + rel)
    snd[k] = dict(files=files, bus="SFX", vol=0, pitch=0.0, max=1, pos=True, loop=False, dist=120 if "bell" in k else 50, cat="impact", desc=desc)
bank["count"] = len(snd); bank["files"] = sum(len(s["files"]) for s in snd.values())
json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print(bank["count"], "종")
