#!/usr/bin/env python3
"""이름 있는 사람들이 기술을 쓰는 동안 서 있기만 하지 않게, 판정과 판정 사이에 발놀림(path)을 넣는다(g1.3.641).

기술 207개 가운데 92개가 1.5초 넘게 한자리에 서서 바닥에 예고만 그렸다(성훈 님 12-22·12-23 「허수아비 마냥 서있고 패턴만 나온다」).
  python3 tools/named_steps.py        # game 폴더에서, 자료 만드는 차례의 맨 끝(named_builds.py 다음)
이미 path·lunges·leap이 있는 기술은 건드리지 않는다. 예고는 도착할 자리에 뜨므로(Enemy._foot_at) 피할 시간은 그대로다.
"""
import json
from pathlib import Path

BAL = Path(__file__).resolve().parents[1] / "data" / "balance.json"

# 서 있는 것이 맞는 기술: 기도·종·빨아들이기·일어나기·문 두드리기·신호
STAY = {"wax_pray", "bw_last_bell", "sn_drain", "twice_rise", "roen_knock", "orban_two", "name_call", "har_pour",
        "lian_pull", "lian_sky", "ir_wheel", "ash_three", "ring_fall", "wick_spiral", "ned_ledger", "wax_tide", "order_board", "odd_count", "saw_back", "beacon_hand", "sn_half", "tol_cross", "gas_square", "flag_column", "even_spot", "wind_gear", "ned_interest", "tally_fence", "gard_fence", "oslan_kneel", "tally_ledger", "flag_plant", "halb_oath", "row_call", "half_sway", "hole_line", "hole_wait", "frost_ring", "half_rise", "grease_spark", "rust_brood", "rust_dive", "glow_blink",
        "shade_out", "shade_sink", "shade_twice", "hunt_trap", "hunt_fall", "hive_full", "name_four", "name_lane", "name_all", "prop_shrug", "prop_down", "prop_roof", "lift_drop", "lift_sink", "lift_rows", "oil_line", "oil_moat", "oil_cross", "order_vent", "order_align", "order_again"}   # 굴러오는 길·꽂힌 자리·같은 줄은 선 자리가 바뀌면 어긋난다
BEAT = 0.3                   # 이보다 촘촘한 판정은 한 번에 치는 것으로 본다(초)
WAY = {"step_back": "out", "lian_gap": "out", "oth_heel": "out"}   # 이름대로 물러나며 치는 것
PACE = 2.3                   # 옮겨 디디는 빠르기(m/초)


def beats(strikes: list) -> list:
    out: list = []
    for t in sorted({float(s["t"]) for s in strikes}):
        if out and t - out[-1][1] < BEAT:
            out[-1][1] = t
        else:
            out.append([t, t])
    return out


def steps(name: str, move: dict) -> list:
    hits = move["strikes"]
    far = sum(1 for s in hits if "toss" in s or s["shape"] == "line" or s.get("on") == "player") * 2 > len(hits)
    # 굴러갔다 돌아오는 것(맷돌·고리등)은 던진 자리로 돌아온다: 던지기 전에만 옮긴다
    rolls = any(isinstance(s.get("toss"), dict) and "path" in s["toss"] for s in hits)
    out, free, side = [], 0.1, 0
    for a, b in beats(hits)[:1 if rolls else None]:
        start, end = free, a - (0.22 if a == float(hits[0]["t"]) else 0.1)   # 첫 판정 앞은 디딘 뒤 버티는 틈을 더 둔다
        if end - start >= 0.28:
            end = min(end, start + 0.9)
            how = WAY.get(name) or (("left", "right")[side % 2] if far else "in")
            side += 1
            out.append([round(start, 2), round(end, 2), how, round(min(PACE * (end - start), 1.8), 2)])
        free = b + 0.08
    return out


def main() -> None:
    bal = json.loads(BAL.read_text())
    named = bal["named"]
    done = []
    for key, foe in named["foes"].items():
        if key.startswith("beast_"):       # 짐승은 몸짓마다 발까지 짠 제 동작이 있다
            continue
        for name in foe["moves"]:
            m = named["moves"].get(name)
            if m is None or name in STAY or not m.get("strikes") or any(k in m for k in ("path", "lunges", "leap", "hold", "face")):
                continue
            way = steps(name, m)
            if way:
                m["path"] = way
                done.append(name)
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(done), "기술:", " ".join(done))


if __name__ == "__main__":
    main()
