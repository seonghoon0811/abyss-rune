#!/usr/bin/env python3
"""잿빛 왕 오슬란(3막 메인 「잿빛 왕」)을 balance.json named에 넣는다. 되풀이해 돌려도 같다.

  python3 tools/named_crown.py        # game 폴더에서. 그다음 named_builds.py · anim/named_anims.py
동작 = tools/anim/oslan_clips.gd, 관·빗장·열쇠 = tools/assets/named_gear_i.py. 판정의 때는 그 동작이 닿는 순간과 같다."""
import json

from named_cast import BAL
from named_wanderers import fan, line, move, ring, spot

MOVES = {
    # 성문을 닫아 걸듯 빗장을 통째로 후리고, 돌아선 무게 그대로 되받아 친다
    "oslan_bar": move("빗장 휘두르기", "os_bar", 2.8, (0, 6), 3, 5, 5.0, [fan(1.0, 5.6, 150, 0.95, 0.88), fan(1.9, 6.4, 150, 1.05, 0.85)], lunges=[(0.80, 1.0, 1.3), (1.68, 1.9, 1.6)]),
    # 문을 두드리듯 세 번 찧는다. 찧을 때마다 갈라지는 줄이 길어진다
    "oslan_knock": move("문 두드리기", "os_knock", 3.0, (2, 12), 3, 6, 5.0, [line(1.0, 6.0, 1.7, 0.8, 0.88, "slam"), line(1.55, 9.0, 1.7, 0.9, 0.85, "slam"), line(2.15, 12.5, 2.0, 1.1, 0.85, "slam")], lunges=[(1.92, 2.15, 1.4)]),
    # 「꿇어라」: 빗장을 눕혀 내리누르는 안쪽이 먼저, 발을 구르는 바깥이 나중
    "oslan_kneel": move("꿇어라", "os_bow", 3.0, (0, 8), 3, 8, 4.0, [spot(1.3, 3.6, 1.2, 0.95, "slam"), ring(2.2, 3.6, 7.6, 1.0, 0.95)]),
    # 반 넘게 다치면: 앞뒤 좌우를 막는 네 줄, 이어서 어긋난 네 줄
    "oslan_gates": move("문 넷 닫기", "os_gates", 3.6, (0, 10), 3, 9, 2.0, [line(1.3, 11.0, 2.0, 1.0, 0.95, "slam", ang=a) for a in (0, 90, 180, -90)] + [line(2.5, 11.0, 2.0, 1.0, 0.95, "slam", ang=a) for a in (45, 135, -135, -45)]),
    # 종소리 넷: 고리가 발치에서 밖으로 한 겹씩 나간다. 안쪽으로 파고들어 지나친다
    "oslan_toll": move("종소리 넷", "os_toll", 4.3, (0, 99), 2, 14, 2.0, [spot(1.2, 3.0, 1.1, 0.95, "slam"), ring(1.95, 3.0, 5.6, 0.95, 0.9), ring(2.7, 5.6, 8.2, 0.95, 0.9), ring(3.45, 8.2, 11.0, 0.95, 0.9)]),
}
MOVES["oslan_gates"] |= {"phase": 2, "first_cd": 5.0}
MOVES["oslan_toll"] |= {"phase": 2, "first_cd": 1.0}

FOES = {
    "oslan": {
        "name": "잿빛 왕 오슬란", "kind": "raider", "who": "m_elm", "tier": "mid", "moves": list(MOVES), "relic": "gatekeys", "scale": 1.66, "tint": [1.0, 0.96, 0.88], "hp_k": 2.0,
        "lines": {"spot": "누가 문을 열어 주었느냐. 그놈 무릎부터 꺾어 놓아라.", "half": "저 종 줄을 누가 이었느냐! 이은 놈 손목부터 가져와라!", "death": "치지 마라. 종을 치고 오겠다 하셨다는 말은 내가 지어냈다. 정작 하신 말씀은, 치지 말라고…"},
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
