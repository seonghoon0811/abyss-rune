#!/usr/bin/env python3
"""기술이 셋뿐이던 이름 있는 적에게 넷째 기술을 준다(g1.3.801~). 그 사람이 지닌 물건과 사연에서 나온 것 하나씩.

  python3 tools/named_fourth.py        # game 폴더에서. 되풀이해 돌려도 같다. named_more.py 뒤, named_posts.py 앞
성훈 님 12-22 「네임드봅들의 공격패턴도 더 많으면 좋겠는데」 · 12-22 「보스 컨셉과 어울리지 않는 공격 패턴들이라 아쉽고」.
여럿은 체력이 절반이 되는 순간 이 기술로 싸움을 바꾼다(차례 = tools/named_order.py). 동작 = tools/anim/own_clips_e.gd, 소리 = tools/audio/r_named.py.
"""
import json

from named_cast import BAL
from named_wanderers import arc, fan, line, move, ring, spot


def splinter():
    """쪼갠 장작 한쪽이 판정 줄을 따라 굴러간다."""
    return {"mesh": "nm_t_log", "how": "roll", "size": 0.8, "hold": 0.4, "start": 1.9, "path": [[round(0.1 * i, 1), round(2.4 + 1.2 * i, 1)] for i in range(6)]}


CROW = {"as": "carrion_crow", "size": 1.25}
MARCH = {"foe": "garrison_husk", "clip": "nw_run", "hit": 0.4}

# 기술: (쓰는 사람, 자료)
FOURTH = {
    # 도르: 맷돌을 내려놓고 밀대를 꽂아 돌린다. 마주 보는 두 골이 맷돌처럼 돌아간다
    "mill_grind": ("abbey_dor", move("맷돌 돌려 빻기", "pd_grind", 3.5, (0, 5), 2, 11, 1.5,
        [fan(t, 4.6, 56, 0.8, lead, "slam", ang=60 * i + half, **({"same": True} if i or half else {})) for i, (t, lead) in enumerate(((1.25, 1.0), (1.9, 0.95), (2.55, 0.95))) for half in (0, 180)])),
    # 부스: 등에 진 솥을 머리 너머로 기울인다. 끓는 재가 앞으로 길게 번진다
    "pot_tip": ("abbey_boos", move("진 솥 기울이기", "wk_tip", 3.2, (0, 9), 2, 11, 1.5,
        [spot(round(1.3 + 0.17 * i, 2), round(1.2 + 0.12 * i, 2), 0.7, 0.95, "erupt", at=round(1.7 + 1.75 * i, 2), linger=2.6, tick=0.5) for i in range(5)])),
    # 미온: 땅에 장부 칸을 긋는다. 첫 줄 사이에 서면 둘째 줄이 그 사이로 온다
    "mion_rule": ("abbey_mion", move("장부 칸 긋기", "mi_rule", 3.0, (0, 11), 3, 9, 3.0,
        [line(1.2, 11.0, 1.3, 0.7, 0.95, "crack", side=s, **({"same": True} if s > -3 else {})) for s in (-3.0, 0.0, 3.0)]
        + [line(2.1, 11.0, 1.3, 0.8, 0.95, "crack", side=s, same=True) for s in (-1.5, 1.5)])),
    # 카즈: 사람을 담 삼아 넘는다. 등 뒤에 떨어져 돌아서며 긁는다
    "kaz_over": ("abbey_kaz", move("사람 넘어 등 뒤로", "kz_over", 2.7, (1.5, 7), 3, 8, 6.0,
        [spot(1.22, 1.3, 0.9, 0.8, "pounce", on="leap"), fan(2.05, 3.6, 110, 0.9, 0.8, aim="player", tell="body")]) | {"leap": {"lock": 0.6, "from": 0.72, "to": 1.2, "max": 8.0, "h": 2.7, "past": 2.0}}),
    # 오단: 모이를 뿌리면 까마귀가 그 위로 하나씩 가로질러 내려온다
    "odan_feed": ("abbey_odan", move("모이 뿌리기", "od_feed", 3.4, (2, 13), 3, 9, 3.0,
        [line(t, 12.0, 1.3, 0.7, 0.95, "bite", at=-6.0, ang=a, on="player", shade=CROW) for t, a in ((1.5, 40), (2.1, -70), (2.7, 0))], [(0.9, 1.5, "out", 1.4)])),
    # 엘다: 바닥의 것을 긁어 입에 넣다가 사레가 들려 유리와 재를 토한다
    "elda_choke": ("elda", move("삼키다 토하기", "el_choke", 3.3, (0, 6), 3, 8, 3.0,
        [fan(1.3, 5.0, 60, 0.6, 0.9, "erupt", ang=-34), fan(1.8, 5.0, 60, 0.6, 0.9, "erupt", ang=34, same=True), fan(2.5, 6.4, 70, 0.9, 0.95, "erupt")], [(0.1, 0.5, "in", 0.8), (1.9, 2.3, "out", 0.8)])),
    # 로크: 저울추를 돌린다. 줄 안쪽, 발밑, 다시 바깥
    "rok_whirl": ("bw_rok", move("저울추 휘돌리기", "nr_whirl", 3.4, (0, 5), 3, 9, 1.5, [ring(1.25, 2.1, 4.6, 0.8, 0.95), spot(1.95, 2.3, 0.9, 0.9), ring(2.7, 2.1, 5.2, 0.9, 0.95)], [(0.1, 0.7, "in", 1.0)])),
    # 하나: 담을 밑에서 떠 넘긴다. 돌이 한 줄 솟고, 그 사이로 둘째 줄이 솟는다
    "hana_rows": ("bw_hana", move("담 두 줄 떠 넘기기", "nh_rows", 2.9, (0, 7), 3, 9, 2.0,
        [spot(1.2, 1.0, 0.8, 0.95, at=3.0, ang=a, toss={"mesh": "nm_t_block", "how": "rise", "size": 1.3, "hold": 0.9}, **({"same": True} if i else {})) for i, a in enumerate((-84, -42, 0, 42, 84))]
        + [spot(1.95, 1.25, 0.9, 0.95, at=5.4, ang=a, same=True, toss={"mesh": "nm_t_block", "how": "rise", "size": 1.7, "hold": 0.9}) for a in (-60, -20, 20, 60)])),
    # 초병: 두레박줄을 땅속까지 내렸다가 당긴다. 당길 때마다 발밑에서 물이 솟는다
    "well_draw": ("bw_well", move("땅속 물 길어 올리기", "nw_draw", 3.1, (2, 12), 3, 9, 3.0,
        [spot(t, 1.45, 0.7, 0.9, "splash", on="player", linger=2.2, tick=0.6, slow=0.2) for t in (1.2, 1.8, 2.4)])),
    # 도막: 몸에 두른 방패들을 털어 낸다. 가까운 여섯, 그 사이 먼 여섯, 남은 몸으로 발밑
    "scrap_shed": ("bw_scrap", move("두른 방패 털어 내기", "nd_shed", 3.4, (0, 6), 2, 12, 1.0,
        [spot(1.2, 0.95, 0.7, 0.95, at=2.5, ang=60 * i, toss=arc("nm_c_shieldhat", 1.7, 1.2, y=0.05), **({"same": True} if i else {})) for i in range(6)]
        + [spot(1.85, 1.2, 0.8, 0.95, at=4.6, ang=60 * i + 30, same=True, toss=arc("nm_c_shieldhat", 2.0, 1.0, y=0.05)) for i in range(6)] + [spot(2.6, 2.2, 1.0, 0.95)])),
    # 세온: 빈자리에 경례하면 없는 사람들이 줄지어 지나가고, 제가 마지막 줄을 뛴다
    "seon_parade": ("bw_seon", move("빈자리의 열병", "se_parade", 3.6, (0, 11), 2, 12, 2.0,
        [line(1.55, 13.0, 1.6, 0.7, 1.05, "rush", at=-2.0, side=s, shade=MARCH, **({"same": True} if s > 0 else {})) for s in (-2.4, 2.4)] + [line(2.6, 6.5, 1.6, 1.0, 1.0)], lunges=[(2.4, 2.65, 4.2)])),
    # 토르: 토막을 세워 쪼갠다. 쪼개진 두 쪽이 갈라져 구르고, 다음 토막은 더 좁게 갈라진다
    "torv_split": ("bw_torv", move("장작 쪼개기", "nt_split", 3.4, (0, 7), 3, 9, 2.5,
        [spot(1.15, 1.35, 0.9, 0.9, at=1.8)] + [line(1.6, 8.0, 1.3, 0.7, 0.95, "rush", ang=a, same=True, toss=splinter()) for a in (-38, 38)]
        + [spot(2.35, 1.35, 0.9, 0.9, at=1.8)] + [line(2.8, 8.0, 1.3, 0.7, 0.95, "rush", ang=a, same=True, toss=splinter()) for a in (-15, 15)])),
}


def main() -> None:
    bal = json.loads(BAL.read_text())
    named = bal["named"]
    for key, (foe, m) in FOURTH.items():
        named["moves"][key] = m
        own = named["foes"][foe]["moves"]
        if key not in own:
            own.append(key)
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOURTH), "넷째 기술을 더함")


if __name__ == "__main__":
    main()
