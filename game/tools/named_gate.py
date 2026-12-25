#!/usr/bin/env python3
"""불 끄는 마딘(2막 메인 「관문의 불」)을 balance.json named에 넣는다. 되풀이해 돌려도 같다.

  python3 tools/named_gate.py        # game 폴더에서. 그다음 named_builds.py · anim/named_anims.py
동작 = tools/anim/quench_clips.gd, 두건·갈퀴·물자루 = tools/assets/named_gear_h.py. 판정의 때는 그 동작이 닿는 순간과 같다."""
import json

from named_cast import BAL
from named_wanderers import arc, fan, line, move, ring, spot

SKIN = "nm_t_skin"
WET = dict(linger=2.6, tick=0.5)
LOG = [2.4, 4.4, 6.4, 8.4, 10.4]

MOVES = {
    # 긴 갈퀴로 넓게 긁고, 갈고리로 찍어 발치로 끌어당긴다(끌리는 규칙은 없다. 끌린 자국이 판정)
    "madin_rake": move("장작 긁어내기", "mq_rake", 2.6, (0, 5.5), 3, 5, 5.0, [fan(1.0, 5.2, 120, 0.9, 0.85), line(1.75, 6.2, 1.5, 1.1, 0.8, "slam")], lunges=[(0.82, 1.0, 0.9), (1.55, 1.75, 1.2)]),
    # 등의 물자루를 떼어 던진다. 터진 자리는 재와 섞여 미끄럽고 한동안 다친다
    "madin_skin": move("물자루 던지기", "mq_skin", 2.7, (2, 12), 3, 7, 5.0, [spot(1.0 + 0.55 * i, 1.8, 0.7, 0.9, "erupt", on="player", scatter=0.9 * i, toss=arc(SKIN, 1.0, 0.2, lift=0.9), **WET) for i in range(3)]),
    # 화톳불에서 빼낸 타는 장작을 갈퀴로 밀어 굴린다
    "madin_log": move("타는 장작 굴리기", "mq_log", 2.4, (3, 13), 3, 8, 4.0,
                      [spot(round(1.0 + 0.15 * i, 2), 1.25, 0.9, 0.88, "erupt", at=a, linger=1.6, tick=0.5, **({"toss": arc("nm_t_log", 1.3, how="roll", path=[[round(0.15 * j, 2), b] for j, b in enumerate(LOG)])} if i == 0 else {})) for i, a in enumerate(LOG)], [(1.05, 1.5, "in", 1.0)]),
    # 젖은 재를 삽째 퍼 뿌려 앞을 가리고, 그 속으로 뛰어들며 내리찍는다
    "madin_ash": move("재 퍼붓기", "mq_ash", 2.7, (0, 7), 3, 7, 5.0, [fan(0.95, 5.6, 80, 0.5, 0.82, "erupt", linger=2.0, tick=0.5), spot(1.85, 2.3, 1.2, 0.85, "slam", at=2.2)], lunges=[(1.55, 1.85, 3.2)]),
    # 반 넘게 다치면: 남은 물자루를 모두 땅에 내리쳐 김을 뿜는다. 안쪽이 먼저, 바깥이 나중
    "madin_burst": move("물 쏟아붓기", "mq_burst", 3.3, (0, 99), 2, 13, 2.0, [spot(1.2, 3.0, 1.1, 1.0, "slam"), ring(1.9, 3.0, 5.6, 0.9, 0.85), ring(2.6, 5.6, 8.4, 0.9, 0.85)]),
}
MOVES["madin_burst"] |= {"phase": 2, "first_cd": 1.0}

FOES = {
    "madin": {
        "name": "불 끄는 마딘", "kind": "raider", "tier": "named", "moves": list(MOVES), "relic": "waterskins", "scale": 1.48, "tint": [0.66, 0.70, 0.74], "hp_k": 1.0,
        "lines": {"spot": "장작에 손대지 마. 그거 붙으면 우리 다 굶어.", "half": "물 더 가져와! 저 그릇부터 엎어!", "death": "길 밝혀 놓으면… 우리 같은 놈은 어디로 다니라고…"},
        "no_crown": True,
    },
}


def main():
    bal = json.loads(BAL.read_text())
    nd = bal["named"]
    nd["moves"].update(MOVES)
    for k, v in FOES.items():
        old = nd["foes"].get(k, {})
        nd["foes"][k] = {q: x for q, x in old.items() if q in ("manner", "gaits", "anims", "build", "cap", "held", "heart", "relic_fit")} | v
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
