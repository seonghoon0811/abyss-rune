#!/usr/bin/env python3
"""우두머리급 이름 있는 적에게 다섯째 기술을 준다(g1.3.820~). 싸움에 아직 없던 꼴 하나씩: 땅속·분신·하늘에서 떨어지는 것·돌아가는 빛·가두기.

  python3 tools/named_fifth.py        # game 폴더에서. 되풀이해 돌려도 같다. named_fourth.py 뒤, named_posts.py 앞
성훈 님 12-22 「네임드봅들의 공격패턴도 더 많으면 좋겠는데」 · 12-23 「땅속으로 파고 들어갔다가 다시 튀어나오거나 여러 분신들을 소환해서 순차적으로 공격하거나」.
사람의 차례는 tools/named_order.py, 짐승의 차례는 여기 BARS. 동작 = tools/anim/own_clips_i.gd(사람) · own_beasts_b.gd(짐승), 소리 = tools/audio/r_named.py.
"""
import json

from named_cast import BAL, ROCK, land, lob, rush
from named_cast import move as chain
from named_wanderers import arc, fan, line, move, spot

SALT = "nm_t_saltpost"
QUILL = "nm_t_spine"
ARROW = {"mesh": "arrow", "how": "drop", "size": 1.6, "hold": 0.5, "y": 0.0, "upright": True}


def twin(clip, hit):
    """비쳐 보이는 제 몸이 줄을 따라 내닫는다."""
    return {"clip": clip, "hit": hit}


# 기술: (쓰는 이, 자료)
FIFTH = {
    # 굴에서 나온 어미: 땅을 파고 들어가 발밑을 따라오다 솟는다. 솟을 때 딸려 나온 돌이 넷으로 튄다
    "dn_burrow": ("beast_den", chain("굴 파고 들어가 솟기", 4.6, [0, 14], 3, 9, 8,
        [{"t": 2.9, "lead": 0.8, "shape": "circle", "r": 1.6, "dmg": 1.3, "fx": "erupt", "toss": arc(ROCK, 1.5, 0.4, how="rise")}]
        + [lob(3.8, 1.15, 0.6, ROCK, 1.3, 0.75, at=3.0, ang=45 + 90 * i, same=i > 0) for i in range(4)],
        [[0, "dn_burrow"]], away=[{"by": "ground", "out": [0.8, 1.35], "in": [2.68, 2.9], "until": 2.05, "follow": 7.0}])),
    # 잿빛 갈기: 등에 돋은 뼈가시를 털어 꽂는다. 가까운 다섯, 그 사이로 먼 다섯
    "gm_quill": ("beast_mane", chain("등가시 털어 꽂기", 3.1, [0, 9], 3, 8, 3,
        [lob(1.35, 1.1, 0.6, QUILL, 1.5, at=2.4, ang=72 * i, same=i > 0) for i in range(5)]
        + [lob(2.05, 1.1, 0.7, QUILL, 1.5, at=4.5, ang=72 * i + 36, same=True) for i in range(5)], [[0, "gm_quill"]])),
    # 재를 핥는 것: 꼬리로 불을 그으며 한 바퀴 돌아 가두고, 불 고리 안으로 뛰어든다
    "cn_ring": ("beast_cinder", chain("불꼬리로 둘러 가두기", 4.0, [0, 12], 3, 10, 10,
        [lob(round(1.0 + 0.2 * i, 2), 1.05, 0.5, ROCK, 0.8, at=3.4, ang=60 * i, on="player", same=i > 0, glow=0.9, linger=2.4, tick=0.6) for i in range(6)] + [land(3.2, 1.5, 1.1, 0.8)],
        [[0, "cn_ring"]], prowl=[[0.1, 2.1, 3.6, 9.0]], leap={"lock": 2.4, "from": 2.8, "to": 3.2, "max": 9.0, "h": 1.3})),
    # 빛 먹은 큰 사슴: 뿔을 울리면 삼킨 빛이 제 모습으로 빠져나와 하나씩 가로지른다
    "de_herd": ("beast_deer", move("빛으로 된 떼 부르기", "de_herd", 3.7, (0, 13), 3, 10, 3.0,
        [line(t, 11.0, 1.7, 0.75, 1.05, "rush", at=-5.5, ang=a, on="player", shade=twin("de_joust", 1.52)) for t, a in ((1.55, 65), (2.15, -65), (2.75, 0))])),
    # 소금에 전 이마: 발을 굴러 소금 기둥을 세우고, 이마로 들이받아 조각을 날린다
    "st_pillar": ("beast_salt", chain("소금 기둥 세워 들이받기", 3.9, [0, 10], 3, 9, 4,
        [{"t": 1.2, "lead": 0.9, "shape": "circle", "r": 1.3, "at": 4.0, "dmg": 0.9, "fx": "erupt", "toss": arc(SALT, 1.0, 1.1, how="rise", straight=True)}, rush(2.4, 5.2, 1.7, 1.1, 0.86)]
        + [lob(3.05, 1.15, 0.6, SALT, 0.45, 0.78, at=a, ang=g, same=i > 0) for i, (a, g) in enumerate(((5.2, 0), (6.4, -20), (6.4, 20), (4.6, -48), (4.6, 48)))],
        [[0, "st_pillar"]], lunges=[[2.2, 2.45, 3.4]])),
    # 이레: 등을 장대 끝에 매달아 돌린다. 빛 넷이 등대처럼 돌아간다. 빛 사이를 따라 걸으면 산다
    "ir_wheel": ("abbey_ire", move("등대처럼 빛 돌리기", "ir_wheel", 3.6, (0, 9), 3, 10, 1.0,
        [line(t, 8.5, 1.15, 0.7, lead, "rune_beam", ang=90 * i + turn, same=(i > 0 or turn > 0)) for t, lead, turn in ((1.3, 0.95, 0), (2.0, 0.8, 30), (2.7, 0.8, 60)) for i in range(4)])),
    # 모르테: 항아리를 엎으면 재가 제 모습 셋으로 일어나 차례로 멍에를 휘두르며 지나간다
    "ash_three": ("abbey_morte", move("나를 닮은 재 셋", "mt_three", 3.9, (0, 12), 3, 11, 2.0,
        [line(t, 9.5, 1.7, 0.7, 1.0, "rush", at=-4.75, ang=a, on="player", shade=twin("mt_yoke", 0.95)) for t, a in ((1.6, 0), (2.15, 120), (2.7, -120))] + [spot(3.3, 1.9, 0.9, 0.85, "erupt", on="player")])),
    # 리안: 살통을 통째로 하늘에 비운다. 네 귀퉁이에 꽂히고, 비켜선 자리와 가운데로 마저 떨어진다
    "lian_sky": ("bw_lian", move("하늘로 쏘아 올린 아홉 대", "li_sky", 3.7, (2, 14), 3, 10, 3.0,
        [spot(1.75, 1.15, 0.6, 0.95, on="player", at=2.3, ang=45 + 90 * i, same=i > 0, toss=ARROW) for i in range(4)]
        + [spot(2.55, 1.15, 0.7, 0.95, on="player", same=True, toss=ARROW)] + [spot(2.55, 1.15, 0.6, 0.95, on="player", at=2.6, ang=90 * i, same=True, toss=ARROW) for i in range(4)])),
}


# 짐승의 차례: 기술 -> (첫 단계 막대에서 들어갈 칸, 체력이 줄어든 뒤 막대에서 들어갈 칸)
BARS = {"dn_burrow": (2, 1), "gm_quill": (2, 1), "cn_ring": (2, 1), "de_herd": (2, 1), "st_pillar": (1, 2)}


def main() -> None:
    bal = json.loads(BAL.read_text())
    named = bal["named"]
    for key, (foe, m) in FIFTH.items():
        named["moves"][key] = m
        own = named["foes"][foe]["moves"]
        if key not in own:
            own.append(key)
        for ph, at in zip(named["foes"][foe]["seq"]["phases"], BARS.get(key, ())):
            if [[key, 1]] not in ph["bar"]:
                ph["bar"].insert(at, [[key, 1]])
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FIFTH), "다섯째 기술을 더함")


if __name__ == "__main__":
    main()
