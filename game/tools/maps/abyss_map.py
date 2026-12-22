#!/usr/bin/env python3
"""대심연 첫 나라 「모래의 왕국」의 짧은 첫 구간(기획서 20 「한 번 내려가는 12분」 0:00~5:54 가운데 여섯 자리).

닫힌 문 앞 → 담 사이 계단(폭 3m) → 그친 모래 → 첫 골목(끌 수 있는 창) → 우물가 → 모래 물길(폭 3m) → 발밑의 수도(카메라가 물러남).
시험 구간이다: 게임 안 어느 출구에서도 이어지지 않는다(실행 인자 --map=abyss_01 로만 연다).
길은 화면 위쪽(-x, -z)으로 꺾어 올라가게 놓았다 — 넓게 열리는 것은 늘 화면 위쪽에 보인다.
"""

SPAWN = [41.5, 40.0]


def rect(i, x0, z0, x1, z1):
    return {"id": i, "shape": "rect", "min": [x0, z0], "max": [x1, z1], "look": "ancient"}


def abyss_01():
    areas = [
        rect("door", 38, 36, 54, 44),
        rect("stair", 50.5, 20, 53.5, 36.5),
        rect("still", 44, 8, 56, 20.5),
        rect("alley", 15, 10.5, 44.5, 17.5),
        {"id": "well", "shape": "circle", "c": [8, 14], "r": 9, "look": "ancient"},
        rect("tunnel", 4.5, -23, 7.5, 6),
        {"id": "ledge", "shape": "poly", "look": "ancient",
         "pts": [[-9, -30], [-4, -23], [14, -22.5], [19, -27], [15, -34], [6, -37], [-1, -38.5], [-7, -36]]},
    ]
    markers = [
        {"id": "w_first", "type": "interact", "what": "window", "look": "abyss_window", "name": "금빛 창",
         "at": [34, 11.1], "yaw": 0, "street": "alley"},
        # 창은 벽 안에 있어 부딪히지 않는다. 다가가 손을 대면 꺼진다(Interacts → AbyssRule)
        {"id": "still", "type": "still", "at": [50, 14], "r": 5.0, "sec": 5.0},
        {"id": "vista", "type": "vista", "at": [2, -31], "r": 9.5, "zoom": 2.2, "sec": 2.5, "hold": 20.0},
    ]
    blocks = [
        {"shape": "circle", "c": [8, 14], "r": 2.3, "look": "well", "h": 1.0},                    # 우물
        {"shape": "rect", "min": [30.6, 10.5], "max": [32.6, 11.7], "look": "bench", "h": 0.6},   # 돌의자(창 왼쪽)
        {"shape": "rect", "min": [35.4, 10.5], "max": [37.6, 11.7], "look": "bench", "h": 0.6},
    ]
    return {
        "_note": "대심연 모래의 왕국 시험 구간(기획서 20). tools/maps/abyss_map.py가 만듦. 그림은 src/view/abyss_view.gd.",
        "id": "abyss_01", "name": "모래의 왕국", "kind": "field", "theme": "abyss", "dark": False,
        "faction": "", "boss_name": "", "depth": "대심연", "about": "",
        "spawn": SPAWN, "areas": areas, "blocks": blocks, "landmarks": [], "markers": markers,
        "zones": [
            {"id": "quiet", "name": "닫힌 문 앞", "areas": ["door", "stair", "still"], "camp": True},
            {"id": "street", "name": "첫 골목", "areas": ["alley", "well"], "faction": "abyss_sand", "gap": 7, "packs": 5, "safe": 0},
            {"id": "vista", "name": "발밑의 수도", "areas": ["tunnel", "ledge"], "camp": True},
        ],
        "props": [],
    }
