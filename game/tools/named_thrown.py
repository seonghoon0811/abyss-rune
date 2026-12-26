#!/usr/bin/env python3
"""쏘고 던지고 뿌린다고 적힌 기술인데 화면에 날아가는 것이 없던 것에 물건을 단다(g1.3.842 열여덟, 845 열넷).

쓰기: python3 tools/named_thrown.py (기술을 만드는 다른 named_*.py를 모두 돌린 뒤). 되풀이해 돌려도 같다.
판정의 때·모양·피해는 건드리지 않는다. 움직임(how)의 뜻은 src/view/toss_fx.gd 머리말."""
from __future__ import annotations

import json
from pathlib import Path

BAL = Path(__file__).resolve().parent.parent / "data" / "balance.json"


def shot(far: float, mesh: str = "shaft", size: float = 1.5, hold: float = 1.0) -> dict:
    """활과 쇠뇌에서 곧게 날아가 박히는 살."""
    return {"mesh": mesh, "how": "spear", "size": size, "lift": 1.35, "out": 0.6, "far": far, "hold": hold}


def pin(hold: float) -> dict:
    """겨눈 자리에 꽂혀, 장판이 남는 동안 서 있는 살."""
    return {"mesh": "shaft", "how": "spear", "size": 1.7, "lift": 1.5, "out": 0.5, "hold": hold}


SNARE = {"mesh": "noose", "how": "leash", "size": 1.0, "far": 10.0, "back": 0.42, "cord": True}
LOOP = {"how": "loop", "lift": 1.6, "cinch": 1.0, "cord": True}
FENCE = {"mesh": "nm_t_chainfence", "how": "rise", "size": 0.92, "row": 2, "straight": True, "hold": 1.7}
GLASS = {"mesh": "glass", "how": "arc", "size": 0.8, "flat": 1.25, "lift": 1.4, "hold": 3.0}


def lash(far: float, tone: str = "iron", sweep: float = 0.0, lay: float = 0.0) -> dict:
    """손에서 뻗는 줄. sweep = 후려 도는 도(+ = 제 오른쪽으로), lay = 바닥에 깔려 있는 초."""
    out = {"how": "lash", "tone": tone, "far": far, "lift": 1.2, "out": 0.4}
    if sweep:
        out["sweep"] = sweep
    if lay:
        out |= {"lay": True, "hold": lay}
    return out


def spray(tone: str, hold: float) -> dict:
    return {"how": "spray", "tone": tone, "lift": 0.9, "out": 0.7, "hold": hold}


# 파낸 땅을 던지는 짐승: 기술 → (덩이 모델, 부스러기 빛깔, 크기 배율). 전에는 모두 검은 돌 하나라 땅에 묻혀 날아오는 것이 안 보였다(g1.3.861)
DUG = {
    "er_dig": ("clod", "loam", 1.25), "bo_clod": ("clod", "loam", 1.0), "bo_plow": ("clod", "loam", 1.15), "bo_slam": ("clod", "loam", 1.2), "bo_zig": ("clod", "loam", 1.15),
    "bq_plow": ("clod", "loam", 1.15), "rd_mud": ("clod_mud", "mud", 1.2), "st_slam": ("clod_salt", "salt", 1.0),
    "cv_sky": ("rock_dark_b", "stone", 1.0), "cv_stamp": ("rock_dark_b", "stone", 1.2), "dn_hurl": ("rock_dark_b", "stone", 1.0),
}


# 기술 → {판정 번호: 물건}, "*" = 모든 판정
THROWN = {
    "bw_pair": {"*": shot(14.5)}, "oth_heel": {"*": shot(10.5)},
    "bw_count": {0: shot(15.5), 1: shot(15.5), 2: shot(15.5), 3: shot(15.5, size=2.1)}, "lian_gap": {"*": shot(9.6)}, "bw_nock": {"*": pin(2.0)},
    "ned_step": {"*": shot(13.5)}, "ned_interest": {0: shot(13.5), 1: shot(13.5, size=2.2)}, "ned_long": {"*": shot(17.5, size=2.0)}, "ned_pin": {"*": pin(2.5)},
    "hunt_arrow": {0: {**shot(11.5, "nm_t_crysarrow", 1.5, 1.4), "upright": True}}, "hunt_bow": {1: {**shot(10.5, "nm_t_crysarrow", 1.5), "upright": True}},
    "gard_snare": {"*": SNARE}, "gard_fence": {"*": FENCE}, "link_noose": {0: LOOP},
    "elda_glass": {"*": GLASS}, "deed_pages": {"*": shot(11.0, "pages", 1.25, 0.7)},
    "gard_whip": {0: lash(5.6, sweep=110), 1: lash(6.0, sweep=-110)}, "tally_whip": {0: lash(5.2, sweep=110), 1: lash(5.2, sweep=-110)},
    "tally_snare": {"*": lash(10.1, lay=2.0)}, "gas_leash": {0: lash(6.1, "rope")}, "gas_slam": {1: lash(4.4)}, "rope_ward": {"*": lash(7.7, "rope")},
    "link_burst": {**{i: lash(6.1) for i in range(5)}, **{i: lash(5.2) for i in range(5, 10)}}, "bw_haul": {0: lash(9.6)}, "bw_spring": {**{i: lash(12.4, "spring") for i in range(4)}, 4: lash(5.2, "spring", sweep=350)}, "rust_tongue": {0: lash(6.1, "tongue")},
    "wind_hand": {"*": lash(6.9, "spring")}, "wind_dial": {"*": lash(7.4, "spring", sweep=80)},
    "wick_net": {"*": lash(11.0, "wick", lay=1.5)}, "wick_pull": {"*": lash(9.7, "wick", lay=2.0)},
    "elda_choke": {"*": spray("glass", 1.2)}, "pot_tip": {"*": spray("ash", 2.6)}, "ladle_crown": {1: spray("ash", 0.9)},
    "hard_dust": {0: spray("sand", 0.8)}, "ember_breath": {"*": spray("ember", 0.7)},
    "madin_ash": {0: spray("ash", 2.0)}, "gnaw_spade": {"*": spray("earth", 0.9)},
}


# 내뿜는 김과 등불 빛이 땅을 가르는 이펙트로 나오던 것: 기술 → {판정 번호: 이펙트 이름}
FX = {
    "beam_sweep": {"*": "lamp_beam"}, "ferry_tide": {"*": "splash"}, "order_vent": {"*": "steam"}, "madin_burst": {1: "steam", 2: "steam"},
    "lamp_flash": {"*": "flash"},
    # 태엽을 감는 이: 초침과 시계판을 몸에서 쏘는 흰 광선이 긋고 있었다 → 풀린 태엽 날이 후려친다(g1.3.867)
    "wind_hand": {"*": "rush"}, "wind_dial": {"*": "swipe"},
}


def main() -> None:
    bal = json.loads(BAL.read_text())
    moves = bal["named"]["moves"]
    for name, gear in THROWN.items():
        strikes = moves[name]["strikes"]
        for i, st in enumerate(strikes):
            toss = gear.get(i, gear.get("*"))
            if toss is not None:
                st["toss"] = dict(toss)
    for name, (mesh, crumb, k) in DUG.items():
        for st in moves[name]["strikes"]:
            toss = st.get("toss", {})
            if toss.get("how") == "arc" and "crumb" not in toss:   # 다시 돌려도 크기가 거듭 커지지 않게
                toss.update(mesh=mesh, size=round(toss["size"] * k, 2), crumb=crumb)
    for name, names in FX.items():
        for i, st in enumerate(moves[name]["strikes"]):
            st["fx"] = names.get(i, names.get("*", st["fx"]))
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
