#!/usr/bin/env python3
"""이름 있는 사람마다 몸집과 버릇 든 자세를 balance.json named.foes.*.build에 넣는다(g1.3.487).

  python3 tools/named_builds.py        # game 폴더에서. 되풀이해 돌려도 같다
wide·tall = 몸 전체의 폭과 키 배율 / belly·chest = 배·가슴 굵기 / shoulder·shrug = 어깨를 밖으로·위로(m) / skull = 머리 배율
hunch·side·chin·cock = 등 굽음·몸 기울기·고개 떨굼·고개 꺾음(도). 뜻은 src/view/physique.gd.
사람의 처지가 몸에 남게 정한다: 짐을 오래 진 이는 굽고, 굶은 이는 마르고, 지키고 선 이는 곧다.
"""
import json
from pathlib import Path

BAL = Path(__file__).resolve().parents[1] / "data" / "balance.json"

BUILDS = {
    # 수도원
    "abbey_dor": dict(wide=1.16, tall=0.94, chest=1.22, belly=1.08, shoulder=0.05, hunch=26, chin=10, skull=0.94),      # 맷돌에 눌려 땅딸막
    "abbey_boos": dict(wide=1.1, tall=0.98, belly=1.5, chest=1.12, hunch=-6, side=6, skull=1.0),                        # 솥을 진 배불뚝이, 뒤로 젖힘
    "abbey_mion": dict(wide=0.9, tall=0.94, hunch=30, chin=22, shoulder=-0.03, skull=1.12),                             # 장부에 코를 박은 작은 몸
    "abbey_kaz": dict(wide=0.86, tall=1.06, hunch=34, chin=-8, shoulder=0.03, skull=0.9),                               # 담 넘던 마른 몸, 웅크림
    "abbey_odan": dict(wide=0.84, tall=1.16, hunch=20, side=10, cock=16, shoulder=-0.02, shrug=0.03, skull=0.92),       # 허수아비처럼 길고 기운 몸
    "abbey_ben": dict(wide=1.04, tall=1.0, chest=1.14, hunch=18, side=-12, chin=6, shoulder=0.04, skull=0.98),          # 삽질로 한쪽이 처진 몸
    "abbey_hagen": dict(wide=0.92, tall=1.14, hunch=-8, shoulder=0.02, chest=0.96, skull=0.88),                         # 고리등을 받치려 꼿꼿이
    "abbey_yurie": dict(wide=0.86, tall=1.06, hunch=16, side=-10),                                  # 심지를 꼬느라 굽은 몸
    "abbey_ire": dict(wide=0.96, tall=1.12, hunch=-6, shoulder=0.05, chest=1.08, skull=0.9),                            # 난간에 곧게 선 파수
    "abbey_morte": dict(wide=1.18, tall=0.98, belly=1.24, chest=1.16, hunch=14, shoulder=0.04, skull=0.92),             # 멍에를 멘 넓은 몸
    "abbey_ember": dict(wide=1.0, tall=1.08, chest=1.36, belly=0.86, hunch=-10, shoulder=0.06, shrug=0.03, skull=0.86), # 불씨가 든 가슴이 부풀고 허리는 탐
    "abbey_moog": dict(wide=1.26, tall=0.92, chest=1.24, belly=1.2, hunch=16, shoulder=0.08, shrug=0.04, skull=0.84),   # 돌덩이 같은 몸, 목이 없음
    "abbey_26": dict(wide=0.94, tall=1.12, hunch=38, side=8, chin=14, cock=-14, skull=1.08),                            # 유골함 무게로 꺾인 긴 등
    "wax_priest": dict(wide=0.8, tall=1.16, hunch=-10, chin=14, side=5, skull=0.94),                                    # 초처럼 가늘고 곧은 몸
    # 들판
    "elda": dict(wide=0.82, tall=1.1, belly=0.8, chest=0.9, hunch=32, side=-6, chin=-6, shoulder=-0.03, skull=1.06),    # 굶어 마른 몸
    "orban": dict(wide=1.08, tall=1.1, chest=1.16, hunch=-4, side=-6, shoulder=0.05, skull=0.9),
    # 약탈단
    "xbow_ned": dict(wide=1.16, tall=0.94, belly=1.42, chest=1.08, hunch=-4, skull=1.02),                               # 살찐 빚쟁이
    "bren": dict(wide=1.1, tall=1.08, chest=1.26, hunch=8, shoulder=0.07, shrug=0.02, skull=0.88),                      # 떡 벌어진 감독
    "bw_rok": dict(wide=0.88, tall=1.1, hunch=16, chin=8, cock=14, shoulder=-0.02, skull=0.96),                         # 저울질하며 갸웃하는 몸
    "bw_hana": dict(wide=1.06, tall=0.96, chest=1.16, hunch=26, side=8, shoulder=0.05, skull=0.94),
    "bw_berka": dict(wide=1.22, tall=1.04, belly=1.26, chest=1.26, hunch=6, shoulder=0.08, skull=0.86),                 # 고철을 두른 우두머리
    "bw_oth": dict(wide=0.86, tall=1.02, hunch=24, side=-10, cock=-18, skull=1.04),                                     # 개를 부르며 귀를 기울임
    "bw_scrap": dict(wide=1.3, tall=0.86, belly=1.2, chest=1.24, hunch=12, shoulder=0.07, shrug=0.05, skull=0.9),       # 방패를 껴입은 작은 덩치
    "bw_gnaw": dict(wide=0.96, tall=0.9, hunch=40, chin=-14, shoulder=0.03, skull=1.1),                                 # 갱에서 굽은 몸
    # 수비대
    "bw_well": dict(wide=0.92, tall=1.02, hunch=18, side=12, chin=10, skull=1.0),                                       # 두레박 쪽으로 기움
    "bw_seon": dict(wide=0.94, tall=1.14, hunch=-12, chin=-4, shoulder=0.03, chest=1.06, skull=0.9),                    # 경례하는 꼿꼿한 몸
    "bw_torv": dict(wide=1.14, tall=0.96, chest=1.18, belly=1.12, hunch=30, shoulder=0.05, skull=0.94),                 # 장작 짐에 눌림
    "bw_lian": dict(wide=0.84, tall=1.12, hunch=10, side=-8, chin=16, skull=0.94),                                      # 손가락을 꼽으며 고개 숙임
    "bw_deed": dict(wide=1.14, tall=1.02, chest=1.14, belly=1.16, hunch=-4, chin=12, shoulder=0.04, skull=0.92),
    "bw_order": dict(wide=0.88, tall=1.08, hunch=12, chin=18, side=6, skull=0.96),
    "bw_harok": dict(wide=1.16, tall=1.1, chest=1.28, hunch=-8, shoulder=0.08, skull=0.84),                             # 가슴을 내민 대장
    "bw_wind": dict(wide=0.9, tall=1.12, hunch=22, cock=20, skull=1.06),                                                # 태엽 풀린 인형처럼 꺾인 고개
    # 무너진 룬 광산
    # 빛 결정 숲
    # 사슬 황무지
    "gard": dict(wide=1.2, tall=1.06, chest=1.3, belly=1.16, hunch=2, shoulder=0.08, shrug=0.02, skull=0.88),              # 배를 내밀고 버티고 선 두꺼운 몸
    "oslan": dict(wide=1.12, tall=1.08, chest=1.16, belly=1.04, hunch=0, shoulder=0.05, shrug=0.01, skull=0.94),                 # 서른 해 문 앞에 곧게 선 몸
    "madin": dict(wide=0.94, tall=1.04, chest=1.06, belly=0.94, hunch=24, side=4, chin=-6, shoulder=0.04, skull=0.94),      # 물자루에 눌려 굽은 마른 몸
    "even": dict(wide=0.9, tall=1.08, chest=1.04, belly=0.9, hunch=14, side=5, chin=6, shoulder=0.03, skull=0.94),       # 숲에서 여러 해 산 마른 몸, 피리 쪽으로 기움
    # 가라앉은 룬 공방
    "vt_seven": dict(wide=1.1, tall=1.1, chest=1.14, hunch=-10, chin=4, shoulder=0.05, skull=0.9),                      # 팔백 년을 꼿꼿이 선 몸
}

# 머리에 쓴 것(cap = nm_c_*)과 손에 든 것(held = nm_h_*), tools/assets/named_gear.py(g1.3.490). held가 비면 그 몸의 무기 그대로
GEAR = {
    "abbey_dor": ("millsack", "flourpeel"), "abbey_boos": ("potlid", "ladle"), "abbey_mion": ("abacus", ""), "abbey_odan": ("nest", "crowpole"),
    "abbey_ben": ("widehat", "shovel"), "abbey_yurie": ("braids", ""), "abbey_ire": ("spyglass", ""), "abbey_morte": ("claymask", ""),
    "abbey_ember": ("chimney", ""), "abbey_moog": ("halfcut", "chisel"), "wax_priest": ("taper", "censer"), "elda": ("shardveil", ""),
    "orban": ("brazier", "firebasket"), "xbow_ned": ("stack", ""), "bren": ("cage", "hook"), "bw_rok": ("teller", "weight"),
    "bw_hana": ("plate", "crowbar"), "bw_berka": ("sawcrown", "sawblade"), "bw_oth": ("houndskull", ""), "bw_scrap": ("shieldhat", "boss"),
    "bw_gnaw": ("miner", "pick"), "bw_well": ("bucket", "drawhook"), "bw_seon": ("plume", ""), "bw_torv": ("furcap", "axe"),
    "bw_lian": ("arrows", ""), "bw_deed": ("deedbox", "stamp"), "bw_order": ("folded", ""), "bw_harok": ("crest", "maul"), "bw_wind": ("key", ""),
    "vt_seven": ("permit", "doorbar"),
    "even": ("wolfhood", "bonepipe"),
    "oslan": ("knockercrown", "gatebeam"),
    "madin": ("wethood", "rakehook"),
    "gard": ("goldjaw", "brandpole"),
}

# 같은 몸 틀(옷·결정이 돋은 자리)이 한곳에 몰리지 않게 옮긴 사람
BODIES = {
    "abbey_boos": "foe_rune_ash",
    "abbey_ben": "foe_rune_ash",
    "abbey_hagen": "foe_rune_arm",
    "elda": "foe_rune_dart",
    "abbey_26": "foe_rune_host",
    # 외성 보루의 징발군 우두머리 둘은 몸을 따로 지었다(tools/assets/levy_heads.py)
    "lv_berhan": "foe_berhan",
    "lv_sien": "foe_sien",
    "vt_seven": "foe_seven",   # 칼날 없는 파수병(tools/assets/band_kit.py)
    # 밤짐승 우두머리의 몸을 셋이 나눠 쓰고 있었다(g1.3.837, tools/assets/beast_kit.py)
    "beast_howler": "beast_howler",
    "beast_mane": "beast_mane",
    "beast_hunger": "beast_hunger",
}


# 게임 거리에서 병사들 틈에 묻혀 보이지 않던 사람들(g1.3.545): 등급마다 병사보다 이만큼 크게 선다.
# 처음부터 몸이 큰 종류(거구 brute, 태엽꾼 warden)와 짐승은 그대로.
SIZE = {"minor": 1.4, "named": 1.48, "mid": 1.56}
BIG = ("brute", "warden", "beast_alpha", "carrion_crow", "levy_chief", "levy_draw")
# 위에서 내려다보면 등짐이 몸을 다 덮던 사람들: 등뼈를 가운데로 줄이는 배율
PACK = {"chaindrum": 0.9, "gatekeys": 1.0, "waterskins": 0.86, "logs": 0.62, "planks": 0.7, "bucket": 0.72, "horn": 0.74, "scales": 0.76, "scrap": 0.76, "plates": 0.86, "ledger": 0.76, "props": 0.8,
        "millstone": 0.66, "crowpole": 0.8, "standard": 0.84, "yoke": 0.84, "candles": 0.84, "shackles": 0.74, "quarry": 0.84}


# 몸에 박힌 룬 하나(g1.3.558): [룬, 자리, 크기]. 룬은 그 사람의 싸움을 따르고, 모델 = assets/runes(RuneHeart).
# 자리 c 가슴 · l 왼 어깨 · r 오른 어깨 · b 배 · h 머리 위. 머리에 큰 것을 쓴 사람은 어깨로, 짐이 어깨를 덮는 사람은 가슴으로.
SPOTS = {"c": ["spine_03", [0.0, 1.42, 0.29], [45, 0]], "l": ["spine_03", [0.27, 1.56, 0.08], [65, 25]], "r": ["spine_03", [-0.27, 1.56, 0.08], [65, -25]], "b": ["spine_02", [0.0, 1.20, 0.30], [55, 0]]}
HEARTS = {
    "abbey_dor": ["gust", "c", 0.24], "abbey_boos": ["lamp", "b", 0.24], "abbey_mion": ["echo", "c", 0.24], "abbey_kaz": ["hunt", "l", 0.24], "abbey_odan": ["awaken", "c", 0.24],
    "abbey_ben": ["awaken", "c", 0.26], "abbey_hagen": ["bladewind", "c", 0.26], "abbey_yurie": ["chain", "c", 0.25], "abbey_ire": ["runelight", "c", 0.26], "abbey_morte": ["awaken", "c", 0.25],
    "abbey_ember": ["lamp", "c", 0.34], "abbey_moog": ["endure", "c", 0.34], "abbey_26": ["echo", "b", 0.32],
    "elda": ["lamp", "c", 0.24], "xbow_ned": ["hunt", "c", 0.24], "bren": ["chain", "c", 0.26], "wax_priest": ["lamp", "c", 0.26], "orban": ["runelight", "c", 0.26],
    "bw_rok": ["riposte", "c", 0.24], "bw_hana": ["sweep", "c", 0.24], "bw_berka": ["bladewind", "c", 0.28], "bw_well": ["sweep", "c", 0.24], "bw_oth": ["hunt", "c", 0.24],
    "bw_scrap": ["endure", "c", 0.26], "bw_deed": ["echo", "c", 0.30], "bw_seon": ["awaken", "c", 0.24], "bw_torv": ["lamp", "c", 0.24], "bw_lian": ["chain", "c", 0.24],
    "bw_order": ["awaken", "c", 0.26], "bw_harok": ["endure", "c", 0.30], "bw_gnaw": ["gust", "c", 0.26], "bw_wind": ["gust", "c", 0.30],
    "even": ["chain", "c", 0.2],
    "oslan": ["endure", "c", 0.28],
    "madin": ["sweep", "c", 0.24],
    "gard": ["chain", "c", 0.28],
}


# 치마 자락(g1.3.566): 같은 옷을 나눠 입은 사람끼리 자락의 길이와 폭으로 갈린다. [앞, 왼, 뒤, 오른] 남은 길이와 벌어진 각.
# 긴 옷은 앉아서 적거나 섬기는 이에게만 남기고, 짐을 지고 일하는 이는 걷어 올린다. 마지막 차례에 돌릴 것(named_wanderers가 build를 새로 쓴다).
HEMS = {
    "abbey_mion": ([1.0, 1.0, 1.0, 1.0], -7), "abbey_morte": ([0.45, 0.8, 0.9, 0.8], 5), "wax_priest": ([1.0, 1.0, 1.0, 1.0], 9), "tower_ion": ([0.5, 0.42, 1.0, 0.42], 0),
    "abbey_yurie": ([0.62, 1.0, 1.0, 0.5], 0), "abbey_ire": ([0.4, 0.5, 1.0, 0.5], 4), "ash_har": ([0.55, 0.55, 0.6, 0.55], 10),
    "bw_well": ([0.45, 0.95, 0.7, 0.4], 0), "bw_seon": ([0.9, 1.0, 1.0, 1.0], -5), "bw_torv": ([0.4, 0.45, 0.5, 0.45], 12), "orban": ([0.35, 0.5, 1.0, 0.5], 6),
    "fort_roen": ([0.3, 0.38, 0.42, 0.38], 4), "bw_deed": ([1.0, 1.0, 1.0, 1.0], 7), "bw_order": ([0.7, 0.4, 0.9, 1.0], -3), "bw_harok": ([0.42, 0.55, 0.95, 0.55], 12),
}


def main():
    bal = json.loads(BAL.read_text())
    foes = bal["named"]["foes"]
    for k, b in BUILDS.items():
        foes[k]["build"] = b
    for k, body in BODIES.items():
        foes[k]["body"] = body
        if body.startswith("beast_"):
            foes[k].pop("tint", None)   # 제 털빛이 있다
    for k in ("lv_berhan", "lv_sien"):
        foes[k].pop("build", None)
    for k, (hem, flare) in HEMS.items():
        foes[k]["build"] = foes[k]["build"] | {"hem": hem, "flare": flare}
    for k, (cap, held) in GEAR.items():
        foes[k]["cap"] = cap
        if held:
            foes[k]["held"] = held
    for k, (rune, at, size) in HEARTS.items():
        foes[k]["heart"] = [rune, *SPOTS[at], size]
    for k, f in foes.items():
        if k in BUILDS and f["kind"] not in BIG:   # 뒤에 더한 사람(named_wanderers·named_deep)은 제 크기를 따로 갖는다
            f["scale"] = SIZE[f["tier"]] if k != "oslan" else 1.66   # 막 끝의 왕
        if f.get("relic") in PACK:   # 냄비(pot)는 두 사람이 달리 져서 balance에서 따로
            f["relic_fit"] = [0.0, 0.0, PACK[f["relic"]]]
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + ("\n" if BAL.read_text().endswith("\n") else ""))
    print(len(BUILDS), "명")


if __name__ == "__main__":
    main()
