#!/usr/bin/env python3
"""빛 결정 숲의 이름 있는 짐승(부탁 「안 밝은 날」의 큰 사슴)을 balance.json named에 넣는다. 되풀이해 돌려도 같다.

  python3 tools/named_forest.py      # game 폴더에서
동작 = tools/anim/stag_clips.gd, 몸 = tools/assets/beast_kit.py beast_stag. 판정의 때는 그 동작이 닿는 순간과 같다."""
import json

from named_cast import BAL, beast, bite, lob, move, rush

TEAL = [0.3, 0.92, 0.82]

MOVES = {
    "sg_charge": move("뿔 눕히고 내달리기", 4.9, [0, 10], 3, 5, 7, [rush(1.95, 6.6, 1.9, 1.2, 0.95), rush(3.75, 6.6, 1.9, 1.2, 0.95, aim="player")],
                      [[0, "sg_paw"], [1.3, "sg_lower", 1.2], [2.25, "sg_toss"], [2.85, "sg_paw", 1.5], [3.55, "sg_lower", 1.2], [4.05, "sg_toss"]], lunges=[[1.72, 2.2, 5.0], [3.55, 4.02, 5.0]]),
    "sg_rake": move("뿔로 두 번 쓸기", 2.6, [0, 3.6], 3, 4, 6, [bite(0.95, 1.9, 1.5, 0.9), bite(1.6, 2.3, 1.55, 1.0, aim="player")], [[0, "sg_rake"]], lunges=[[0.82, 0.96, 1.0], [1.46, 1.62, 1.4]]),
    "sg_rear": move("앞굽으로 찍기", 2.7, [0, 4.2], 3, 5, 6, [bite(1.15, 1.7, 1.45, 1.1), bite(1.85, 1.9, 1.6, 1.2, aim="player")], [[0, "sg_rear"]], lunges=[[1.0, 1.16, 1.2], [1.72, 1.86, 1.6]]),
    "sg_shed": move("뿔 결정 털기", 2.5, [0, 12], 2, 8, 3,
                    [lob(1.15 + 0.12 * i, 1.35, 0.7, "cp_shard", 1.3, 0.85, glow=TEAL, **({"on": "player"} if i % 3 == 0 else {"at": d, "ang": a}), linger=2.6, tick=0.6)
                     for i, (d, a) in enumerate(((0, 0), (3.4, -70), (4.0, 55), (0, 0), (4.4, 150), (3.6, -140)))], [[0, "sg_shed"]]),
    "sg_dark": move("울고 어둠에 숨어 받기", 5.4, [0, 99], 1, 16, 10, [rush(4.35, 6.6, 1.9, 1.35, 1.0)],
                    [[0, "sg_bell"], [1.85, "sg_lower"], [3.35, "sg_paw", 1.7], [4.12, "sg_lower", 1.25], [4.65, "sg_toss"]], prowl=[[1.85, 3.35, 5.2, 7.4]], lunges=[[4.12, 4.6, 5.0]],
                    acts=[{"t": 0.7, "do": "dusk", "time": 4.4}]),
}

FOES = {
    "beast_stag": beast("뿔에 불이 든 사슴", "beast_stag", 1.5, "named", [[("sg_rake", 1)], [("sg_charge", 1)], [("sg_rear", 2), ("sg_rake", 1)], [("sg_shed", 1)]], [0.9, 1.8],
                        [0.55, "sg_dark", [[("sg_charge", 1)], [("sg_rear", 1)], [("sg_shed", 1)], [("sg_rake", 1)], [("sg_dark", 1)]]], eye=[0.6, 0.95, 0.85], edge=[0.42, 0.86, 0.78, 0.5, 0.1]),
}


FOES["beast_stag"]["hp_k"] = 1.3   # 우두머리 싸움 30초~1분(사람 손 봇 세 직업 29·30·39초에서)


def main():
    bal = json.loads(BAL.read_text())
    bal["named"]["moves"].update(MOVES)
    bal["named"]["foes"].update(FOES)
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "마리 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
