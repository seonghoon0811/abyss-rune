#!/usr/bin/env python3
"""불을 붙이는 기술의 자리에 불을 켠다(g1.3.911).

소리와 이름은 불인데 이펙트는 흙이 튀는 erupt라, 게임에서는 예고만 뜨고 아무것도 타지 않았다.
던지는 것이 있는 판정은 떨어진 자리에서 이미 타므로 손대지 않는다. named_*.py를 돌린 뒤 마지막에 돌린다.
"""
import json
import os

PATH = "data/balance.json"
BURNS = {"oil_line", "oil_cross", "oil_moat", "har_cross", "har_stoke", "wick_burn", "wick_spiral", "ember_steps", "ember_core",
         "ember_retch", "ember_tear", "wax_candle", "wax_three", "madin_log", "beacon_hand", "lg_flare"}
BURSTS = {"odd_fuse", "odd_pocket"}   # 화약: 타는 것이 아니라 터진다


def main() -> None:
    data = json.load(open(PATH, encoding="utf8"))
    found = set()
    for moves in (data["boss"]["moves"], data["named"]["moves"]):
        for key in (BURNS | BURSTS) & moves.keys():
            found.add(key)
            for strike in moves[key]["strikes"]:
                if strike.get("fx") == "erupt" and not strike.get("toss") and not strike.get("sky"):
                    strike["fx"] = "flare" if key in BURNS else "blast"
    missing = (BURNS | BURSTS) - found
    assert not missing, f"없는 기술: {sorted(missing)}"
    with open(PATH + ".tmp", "w", encoding="utf8") as out:
        out.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    os.replace(PATH + ".tmp", PATH)


if __name__ == "__main__":
    main()
