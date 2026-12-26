#!/usr/bin/env python3
"""들판에서 땅에 묻히는 적의 겉을 얼마나 밝힐지(lift_out) 정한다(g1.3.823).

  python3 tools/foe_lift.py        # game 폴더에서. 되풀이해 돌려도 같다. named_steps.py 뒤
잰 값 = docs/tables/foe_lift.csv: tests/named_line.gd --measure=1 --map=ash_01 --at=708,30 --gfx=2(Forward+)로 적 149가지를 들판에 세워
몸과 땅의 밝기를 잼. 땅이 0.26을 넘은 줄은 곁에 선 등불 든 적의 빛을 받은 것이라 버리고 다시 잰다(g1.3.946). 들판 땅은 0.22 안팎인데 적 마흔 남짓이 0.20~0.25라 몸짓이 보이지 않았다.
지하는 땅이 더 어두워(0.13) 그대로 두고, 지상에서만 곱한다(EnemyView.setup).
"""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BAL = ROOT / "data/balance.json"
NAMED, PLAIN = 0.34, 0.30   # 이만큼 밝으면 땅과 갈린다. 이름 있는 이는 졸개보다 한 단계 밝게
MOST = {"beast": 2.0, "person": 1.25, "plain": 1.5}   # 더 올리면 짐승은 뿔과 이빨이, 사람은 살과 밝은 천이 석고처럼 하얗게 탄다
BLACK = ("beast_crow", "carrion_crow")   # 까마귀는 땅보다 검어서 갈린다. 밝히면 깃이 연보랏빛으로 뜬다
HUED = {"rift_beast": 1.15, "beast_deer": 1.2}   # 큰 사슴은 삼킨 빛이 비치므로 가죽은 어두워야 한다(g1.3.951). 빛깔로 이미 갈리는 몸은 조금만(더 밝히면 자주 살이 분홍 플라스틱처럼 뜬다)


def lift(now: float, twice: float, want: float, most: float) -> float:
    return round(min(1.0 + max(want - now, 0.0) / max(twice - now, 0.02), most), 2)


def main() -> None:
    bal = json.loads(BAL.read_text())
    foes, kinds = bal["named"]["foes"], bal["enemies"]
    done = 0
    with open(ROOT.parent / "docs/tables/foe_lift.csv", newline="") as f:
        for name, now, twice, _ground in list(csv.reader(f))[1:]:
            own = foes if name in foes else kinds
            most = MOST["plain" if own is kinds else "beast" if name.startswith("beast_") else "person"]
            k = lift(float(now), float(twice), NAMED if own is foes or own[name].get("rank") == "boss" else PLAIN, HUED.get(name, most))
            own[name].pop("lift_out", None)
            if k > 1.05 and name not in BLACK:
                own[name]["lift_out"] = k
                done += 1
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(done, "가지를 지상에서 밝힘")


if __name__ == "__main__":
    main()
