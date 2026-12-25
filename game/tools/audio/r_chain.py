"""이름 있는 적의 규칙(FoeRules, g1.3.690~692)이 내는 짧은 소리. 공격 소리는 r_named.py.

부른 이름 = 짧은 휘파람 같은 쇠 울림에 개가 받아 짖음, 부른 개를 잃음 = 목줄이 끊어져 떨어짐,
빚 한 줄 = 쇠붓이 책장을 긁고 값표가 걸림.
할베르 = 방패가 깨짐, 쓰러진 뒤 그 방패가 무덤에 기대어 섬. 셋째 줄 방패 = 옆자리가 참.

  python3 tools/audio/r_chain.py     # game/ 에서
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from r_bulwark import BANK, ROOT, SR, load  # noqa: E402
from r_crown import save  # noqa: E402

# 소리마다 (설명, 길이, [(때, 재료, 크기, 음높이)…])
RULES = {
    "boss/rule_hound": ("부른 이름: 쇠고리가 맑게 울림 → 불린 개가 받아 짖음", 1.3, [(0, "enemy/move_chain", .7, 6), (.02, "hit/blade_metal", .35, 9), (.3, "enemy/chain_hound/vo_spot", 1.0, 1)]),
    "boss/rule_hound_lost": ("부른 개를 잃음: 목줄이 팽 끊겨 돌바닥에 떨어짐", 1.6, [(0, "hit/blade_metal", .8, 4), (.05, "enemy/move_chain", .9, 2), (.42, "loot/drop_metal", .8, -2), (.55, "enemy/move_chain", .5, -3)]),
    "boss/rule_debt": ("빚 한 줄: 쇠붓이 책장을 긁음 → 값표가 걸림", .9, [(0, "world/record_read", .7, 4), (.22, "hit/blade_metal", .7, -5), (.25, "enemy/move_chain", .5, 5)]),
    "boss/rule_door_break": ("할베르의 방패가 깨짐: 문짝이 쪼개지고 → 쇠테가 떨어져 구름", 2.0, [(0, "interact/rubble_break", 1, -5), (.02, "hit/blade_wood", 1, -8), (.06, "hit/blade_metal", .7, -7), (.4, "loot/drop_metal", .7, -6), (.7, "interact/rubble_hit", .5, -2)]),
    "boss/rule_door_laid": ("방패가 무덤에 기대어 섬: 나무가 돌에 닿고 → 옷자락이 가라앉음", 1.8, [(0, "enemy/move_drag", .5, -6), (.35, "hit/blade_wood", .7, -10), (.37, "hit/blade_stone", .5, -6), (.7, "enemy/move_robe", .5, -5)]),
    "boss/rule_row_joined": ("옆자리가 참: 두 발이 함께 구르고 → 방패 턱이 맞물려 잠김", 1.5, [(0, "enemy/warden/step", .8, -3), (.03, "enemy/warden/step", .7, -1), (.24, "hit/blade_metal", .8, -6), (.27, "enemy/move_armor", .7, -3)]),
}


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    for sid, (desc, sec, parts) in RULES.items():
        files = []
        for i in range(3):
            out = np.zeros(int(sec * SR), np.float32)
            for j, (t, src, gain, semi) in enumerate(parts):
                rows = snd[src]["files"]
                x = load(os.path.join(ROOT, rows[(i + j) % len(rows)].replace("res://", "")), semi + .5 * i)
                a = int(t * SR)
                x = x[: len(out) - a] / max(float(np.abs(x).max()), 1e-4)
                out[a:a + len(x)] += x * gain
            out[-int(.1 * SR):] *= np.linspace(1, 0, int(.1 * SR), dtype=np.float32)
            files.append(save("assets/audio/%s/%d.ogg" % (sid, i), out / max(float(np.abs(out).max()), 1e-4) * .7))
        snd[sid] = dict(snd["boss/slab_drop"], files=files, desc=desc)
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("엮음", len(RULES))


if __name__ == "__main__":
    main()
