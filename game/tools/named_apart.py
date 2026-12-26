#!/usr/bin/env python3
"""서로 다른 적이 똑같은 모양을 치던 것을 저마다의 모양으로 가른다(g1.3.924 별 모양 셋, 926 뱉기와 발밑 세 번).

태엽을 감는 이: 네 갈래로 튀어 나간 태엽이 되감기며 둘레를 친다. 사슬을 먹은 자: 앞으로 토하고, 몸을 비틀어 뒤로 토한다.
때는 몸동작(nz_spring, qk_burst)의 두 번과 같다. named_fourth.py 다음, named_thrown.py 앞에 돌린다. 되풀이해 돌려도 같다."""
from __future__ import annotations

import json
import os
from pathlib import Path

BAL = Path(__file__).resolve().parent.parent / "data" / "balance.json"


def lines(t: float, length: float, width: float, dmg: float, lead: float, fx: str, angs: tuple[int, ...]) -> list[dict]:
    return [{"t": t, "lead": lead, "shape": "line", "length": length, "width": width, "dmg": dmg, "fx": fx, "ang": a} | ({"same": True} if i else {}) for i, a in enumerate(angs)]


def spot(t: float, r: float, dmg: float, lead: float, fx: str, **more: object) -> dict:
    return {"t": t, "lead": lead, "shape": "circle", "r": r, "dmg": dmg, "fx": fx} | more


def spits(boss: dict) -> None:
    """보스 다섯의 뱉기가 모두 「발밑, 오른쪽, 왼쪽」 세 번이었다. 뱉는 세 박자는 그대로 두고, 떨어진 것이 저마다 다른 일을 한다."""
    def beats(key: str) -> tuple[list[float], dict]:
        hits = boss[key]["strikes"]
        return [h["t"] for h in hits[:3]], hits[0]["toss"]

    # 어미: 알주머니 셋이 둘레에 박혀 부풀다가, 떨어진 차례대로 크게 터진다
    t, egg = beats("rm_spit")
    boss["rm_spit"]["strikes"] = [spot(t[i], 1.5, 0.5, 1.26, "erupt", on="pin", at=2.7, ang=120 * i, same=True, toss=egg | {"hold": 1.62}) for i in range(3)] \
        + [spot(round(t[2] + 0.75 + 0.45 * i, 2), 2.8, 0.8, 1.0, "void_burst", on="pin", at=2.7, ang=120 * i, same=True) for i in range(3)]
    boss["rm_spit"] |= {"time": 4.5, "path": boss["rm_spit"]["path"][:3] + [[2.9, 3.5, "in", 2.4], [3.7, 4.3, "left", 2.2]]}
    # 결정 포식자: 두 덩이는 발밑에, 셋째 큰 덩이는 박힌 뒤 여섯 갈래로 쪼개져 뻗는다
    t, bone = beats("cp_spit")
    boss["cp_spit"]["strikes"] = [spot(t[0], 1.7, 0.7, 1.13, "crystal", on="player", toss=bone), spot(t[1], 1.7, 0.7, 1.13, "crystal", on="player", toss=bone),
        spot(t[2], 2.2, 0.8, 1.13, "crystal", on="player", toss=bone | {"size": bone["size"] * 1.25})] \
        + [{"t": round(t[2] + 0.95, 2), "lead": 0.9, "shape": "line", "length": 6.5, "width": 1.1, "dmg": 0.6, "fx": "shard", "on": "prev", "ang": 60 * i, "same": True} for i in range(6)]
    boss["cp_spit"] |= {"time": 3.8, "path": boss["cp_spit"]["path"][:3] + [[2.7, 3.4, "in", 2.4]]}
    # 등불지기: 등 셋을 등 뒤와 양옆에 깨뜨려 불로 둘러싼다. 열린 쪽은 등불지기가 선 쪽뿐이다
    t, _lamp = beats("lk_spark")
    lamps = [h["toss"] for h in boss["lk_spark"]["strikes"]]   # 등 셋이 저마다 다른 높이에서 떠난다
    boss["lk_spark"]["strikes"] = [spot(t[i], 2.1, 0.8, 1.01, "blast", on="pin", at=3.1, ang=a, same=True, linger=2.8, tick=0.6, toss=lamps[i]) for i, a in enumerate((0, 100, -100))]
    # 수로의 포식자: 뱉은 빛이 점점 크게 고이고, 마지막 덩이가 떨어진 자리에서 물결이 두 번 번져 나간다
    t, glob = beats("ae_spit")
    boss["ae_spit"]["strikes"] = [spot(t[i], r, 0.8, 1.3, "erupt", on="player", toss=glob | {"size": z}) for i, (r, z) in enumerate(((1.6, 0.8), (1.9, 1.0), (2.4, 1.3)))] \
        + [{"t": round(t[2] + 0.75 + 0.6 * i, 2), "lead": 0.95, "shape": "ring", "r0": a, "r": b, "dmg": 0.6, "fx": "splash", "on": "prev"} for i, (a, b) in enumerate(((2.0, 4.0), (4.0, 6.2)))]
    boss["ae_spit"]["time"] = 4.8
    # 사제장: 퍼낸 그늘이 디딘 자리마다 점점 넓게 고여 오래 남는다. 한자리에 있으면 갈 곳이 없어진다
    t, blot = beats("pr_bowls")
    boss["pr_bowls"]["strikes"] = [spot(t[i], r, 0.7, 1.1, "erupt", on="player", linger=3.4, tick=0.6, slow=0.25, toss=blot | {"size": z}) for i, (r, z) in enumerate(((1.5, 0.7), (2.2, 1.0), (3.0, 1.35)))]


def calls(moves: dict) -> None:
    """이름 있는 적의 「발밑 세 번」 가운데 그 일과 상관없던 둘."""
    # 당직 호명: 이름을 부를 때마다 그 병사가 한쪽에서 달려 나와 자리를 꿰뚫고 지나간다
    march = {"foe": "garrison_husk", "clip": "nw_run", "hit": 0.4}
    moves["bw_roll"]["strikes"] = [{"t": t, "lead": 0.95, "shape": "line", "length": 12.0, "width": 1.6, "dmg": 0.7, "fx": "rush", "at": -6.0, "ang": a, "on": "player", "shade": march}
        for t, a in ((1.1, 65), (1.7, -65), (2.3, 0))]
    # 줄 놓아 떨구기: 작은 추 둘이 양옆을 막고, 큰 추가 그 사이로 떨어진다
    drop = moves["lift_drop"]["strikes"]
    for hit, side in zip(drop, (-2.9, 2.9, 0.0)):
        hit |= {"on": "pin", "side": side, "same": True}


def marks(moves: dict) -> None:
    """발밑에 동그라미만 세 번 뜨던 일곱. 몸이 움직이는 박자는 그대로 두고, 떨어지는 자리가 그 일을 말하게 한다."""
    def reuse(key: str) -> dict:
        hit = moves[key]["strikes"][0]
        return {k: hit[k] for k in ("toss",) if k in hit}

    # 빠진 이름 부르기: 부른 이름이 둘레를 채우고 빠진 이름의 자리만 빈다. 그 틈으로 나가야 가운데를 안 맞는다
    moves["deed_list"]["strikes"] = [spot(t, 1.15, 0.6, 0.95, "erupt", on="pin", at=2.4, ang=a, same=True) for t, gap in ((1.2, 60), (1.8, 240)) for a in range(0, 360, 60) if a != gap] \
        + [spot(2.8, 3.0, 1.2, 1.1, "slam", on="pin", same=True)]
    # 담 밑에서 파고들기: 땅이 몸 앞에서부터 들썩이며 다가오고, 끝에 발밑에서 솟는다
    moves["bw_dig_out"]["strikes"] = [spot(1.1, 1.4, 0.7, 0.85, "erupt", at=2.2), spot(1.6, 1.6, 0.8, 0.85, "erupt", at=4.8), spot(2.1, 2.0, 1.0, 0.85, "erupt", on="player")]
    # 외상 쪽지 뿌리기: 한 줌에 셋, 그 사이로 둘, 끝에 한 장이 발밑으로
    bill = reuse("hard_debt")
    moves["hard_debt"]["strikes"] = [spot(1.15, 1.1, 0.6, 0.85, "erupt", on="pin", side=x, same=True, **bill) for x in (0.0, -2.8, 2.8)] \
        + [spot(1.5, 1.1, 0.6, 0.85, "erupt", on="pin", side=x, same=True, **bill) for x in (-1.4, 1.4)] + [spot(1.85, 1.5, 0.6, 0.85, "erupt", on="player", **bill)]
    # 돌더미 쳐 날리기: 친 돌 하나가 앞에서 튀어 등 뒤까지 굴러 나간다. 옆으로 비켜야 한다
    rock = reuse("rail_golf")
    moves["rail_golf"]["strikes"] = [spot(1.65, 1.5, 0.7, 0.85, "slam", on="pin", at=-1.6, same=True, **rock), spot(1.95, 1.4, 0.7, 1.0, "slam", on="pin", at=1.2, same=True), spot(2.25, 1.3, 0.7, 1.15, "slam", on="pin", at=3.8, same=True)]
    # 값 매기기: 값표가 하나, 둘, 넷으로 분다. 앞서 박힌 자리의 옆이 다음에 비는 자리다
    tag = reuse("tally_price")
    moves["tally_price"]["strikes"] = [spot(1.1, 1.6, 0.6, 0.85, "slam", on="pin", **tag)] + [spot(1.7, 1.4, 0.6, 0.95, "slam", on="pin", side=x, same=True, **tag) for x in (-2.0, 2.0)] \
        + [spot(2.3, 1.4, 0.7, 1.0, "slam", on="pin", at=2.4, ang=a, same=True, **tag) for a in (0, 90, 180, 270)]
    # 땅속 물 길어 올리기: 물이 디딘 자리에서 그가 선 쪽으로 끌려오며 차례로 솟는다
    moves["well_draw"]["strikes"] = [spot(t, 1.45, 0.7, 0.9, "splash", on="pin", at=a, same=True, linger=2.2, tick=0.6, slow=0.2) for t, a in ((1.2, 0.0), (1.8, -2.7), (2.4, -5.4))]
    # 버팀목 쳐 무너뜨리기: 기둥이 받치던 셋이 둘레에서 먼저 무너지고, 천장이 그 가운데로 내려앉는다
    fall = [h["toss"] for h in moves["rail_cave"]["strikes"]]
    moves["rail_cave"]["strikes"] = [spot(t, 1.25, 0.6, 0.9, "slam", on="pin", at=2.7, ang=a, same=True, toss=fall[0]) for t, a in ((1.25, 0), (1.65, 120), (2.05, 240))] \
        + [spot(3.0, 3.0, 1.2, 1.3, "slam", on="pin", same=True, toss=fall[-1])]


def main() -> None:
    data = json.loads(BAL.read_text(encoding="utf8"))
    moves = data["named"]["moves"]
    spring, burst = moves["bw_spring"], moves["link_burst"]
    dmg = spring["strikes"][0]["dmg"]
    spring["strikes"] = lines(1.2, 13, 1.2, dmg, 0.9, "rush", (0, 90, 180, 270)) + [
        {"t": 2.0, "lead": 0.95, "shape": "ring", "r0": 2.4, "r": 5.4, "dmg": dmg, "fx": "chainsweep"}]
    dmg = burst["strikes"][0]["dmg"]
    burst["strikes"] = lines(1.2, 6.4, 1.1, dmg, 0.9, "chainlash", (0, -28, 28, -56, 56)) + [s | {"same": True} for s in lines(2.1, 5.5, 1.1, dmg, 0.85, "chainlash", (180, 140, 220, 100, 260))]   # 첫 갈래를 토한 몸 그대로: 등 뒤로 피한 이가 앞으로 돌아와야 한다
    spits(data["boss"]["moves"])
    calls(moves)
    marks(moves)
    tmp = BAL.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    os.replace(tmp, BAL)


if __name__ == "__main__":
    main()
