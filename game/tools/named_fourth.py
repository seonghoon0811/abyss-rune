#!/usr/bin/env python3
"""기술이 셋뿐이던 이름 있는 적에게 넷째 기술을 준다(g1.3.801~). 그 사람이 지닌 물건과 사연에서 나온 것 하나씩.

  python3 tools/named_fourth.py        # game 폴더에서. 되풀이해 돌려도 같다. named_more.py 뒤, named_posts.py 앞
성훈 님 12-22 「네임드봅들의 공격패턴도 더 많으면 좋겠는데」 · 12-22 「보스 컨셉과 어울리지 않는 공격 패턴들이라 아쉽고」.
여럿은 체력이 절반이 되는 순간 이 기술로 싸움을 바꾼다(차례 = tools/named_order.py). 동작 = tools/anim/own_clips_e.gd, 소리 = tools/audio/r_named.py.
"""
import json

from named_cast import BAL, ROCK
from named_wanderers import arc, fan, line, move, ring, spot


def splinter():
    """쪼갠 장작 한쪽이 판정 줄을 따라 굴러간다."""
    return {"mesh": "nm_t_log", "how": "roll", "size": 0.8, "hold": 0.4, "start": 1.9, "path": [[round(0.1 * i, 1), round(2.4 + 1.2 * i, 1)] for i in range(6)]}


MILL = {"mesh": "nm_t_mill", "how": "grind", "size": 1.35, "hold": 2.2, "hide": True, "y": 0.13}
CROW = {"as": "carrion_crow", "size": 1.25}
MARCH = {"foe": "garrison_husk", "clip": "nw_run", "hit": 0.4}

# 기술: (쓰는 사람, 자료)
FOURTH = {
    # 도르: 맷돌을 내려놓고 밀대를 꽂아 돌린다. 마주 보는 두 골이 맷돌처럼 돌아간다
    "mill_grind": ("abbey_dor", move("맷돌 돌려 빻기", "pd_grind", 3.5, (0, 5), 2, 11, 1.5,
        [spot(0.8, 1.2, 0.6, 0.78, at=1.7, toss=MILL)] + [fan(t, 4.8, 56, 0.8, lead, "slam", on="prev", ang=60 * i + half, same=True) for i, (t, lead) in enumerate(((1.5, 0.95), (2.1, 0.95), (2.7, 0.95))) for half in (0, 180)])),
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
    # ---- g1.3.802
    # 구스: 파 둔 굴이 발밑에서부터 구불구불 내려앉는다
    "gnaw_cave": ("bw_gnaw", move("파 둔 굴 꺼뜨리기", "ng_cave", 3.1, (0, 11), 3, 9, 1.5,
        [spot(round(1.2 + 0.16 * i, 2), 1.3, 0.7, 0.9, at=round(1.8 + 1.35 * i, 2), side=(0.0, 1.3, 1.6, 0.3, -1.3, -1.6, -0.2)[i], **({"same": True} if i else {})) for i in range(7)])),
    # 석축: 두 손바닥으로 양옆을 막아 선 사람을 가운데로 몰고, 가운데를 민다
    "palm_press": ("wall_palm", move("두 손바닥 맞대기", "qp_press", 3.2, (0, 8), 3, 10, 1.5,
        [line(1.3, 8.0, 3.4, 0.8, 1.05, "slam", side=s, **({"same": True} if s > 0 else {})) for s in (-2.9, 2.9)] + [line(2.2, 8.5, 2.6, 1.1, 1.05, "slam", same=True)], [(1.5, 2.1, "in", 0.8)])),
    # 하드: 빚은 물 때마다 커진다. 찌르고, 긋고, 휩쓴다
    "hard_triple": ("debt_hard", move("이자에 이자 얹기", "qh_triple", 3.2, (0, 5), 3, 9, 5.0,
        [fan(0.95, 3.0, 45, 0.5, 0.78), fan(1.6, 4.4, 80, 0.7, 0.85), fan(2.45, 6.2, 120, 1.0, 1.0)], [(0.1, 0.8, "in", 0.8), (1.1, 1.5, "in", 0.6)])),
    # 관 끄는 자: 관을 줄에 매어 밀어 보내고, 도로 끌어당긴다. 관은 간 길로 돌아온다
    "coffin_slide": ("coffin_man", move("관 밀어 보내고 당기기", "qc_slide", 3.6, (2, 11), 3, 9, 2.0,
        [line(1.25, 10.0, 1.9, 0.9, 1.0, toss={"mesh": "nm_coffin", "how": "slide", "size": 1.0, "hold": 0.0, "hide": True, "straight": True, "start": 0.9, "path": [[0.4, 9.2], [1.7, 1.0]]}), line(2.55, 10.0, 1.9, 0.9, 1.0, same=True)])),
    # 이온: 이름에 동그라미를 치고 가위표를 긋는다. 동그라미 안에 있다가 가위표 사이로
    "ion_cross": ("tower_ion", move("동그라미 치고 가위표 긋기", "qi_cross", 3.1, (0, 12), 3, 10, 4.0,
        [ring(1.2, 2.0, 4.4, 0.7, 0.95) | {"on": "player"}] + [line(2.15, 9.0, 1.3, 0.9, 0.9, "crack", at=-4.5, ang=a, on="prev") for a in (45, -45)])),
    # 하르: 재를 갈라 십자로 불길을 틔우고, 어긋난 십자로 다시 틔운다
    "har_cross": ("ash_har", move("재 밑 불길 십자로 틔우기", "qa_cross", 3.2, (0, 8), 2, 11, 1.5,
        [line(t, 7.5, 1.5, 0.8, 0.95, "erupt", ang=a + b, linger=0.8, tick=0.5, **({"same": True} if a + b else {})) for t, b in ((1.25, 0), (2.15, 45)) for a in (0, 90, 180, 270)])),
    # 마지막 광부: 버팀목을 친다. 잔돌이 따라오며 떨어지고 끝에 천장이 내려앉는다
    "rail_cave": ("last_miner", move("버팀목 쳐 무너뜨리기", "qm_cave", 3.8, (0, 13), 2, 12, 2.0,
        [spot(t, 1.25, 0.6, 0.9, on="player", toss=arc(ROCK, 1.6, 0.4, how="drop")) for t in (1.25, 1.65, 2.05)] + [spot(3.0, 3.0, 1.2, 1.3, on="player", toss=arc(ROCK, 4.6, 0.8, how="drop"))])),
    # 로엔: 갑옷이 제 뜻대로 움직인다. 빈 갑옷 둘이 옆에서 찌르고, 몸이 끌려가며 찌른다
    "roen_shell": ("fort_roen", move("갑옷이 먼저 움직이기", "qr_shell", 3.7, (0, 9), 2, 12, 3.0,
        [line(t, 10.0, 1.5, 0.7, 1.0, at=-5.0, ang=a, on="player", shade={"clip": "qr_thrust", "hit": 0.95}) for t, a in ((1.4, 70), (2.0, -70))] + [line(2.9, 7.5, 1.6, 1.0, 1.0)], lunges=[(2.72, 2.95, 4.0)])),
    # 사공: 노를 짚고 물 위를 건너뛰어 떨어진다. 떨어진 자리에서 물결이 인다
    "ferry_vault": ("net_ferry", move("노 짚고 건너뛰기", "qo_vault", 2.8, (2, 9), 3, 8, 5.0,
        [spot(1.3, 1.6, 0.9, 0.85, "splash", on="leap", linger=1.8, tick=0.6, slow=0.2), ring(1.95, 1.8, 4.2, 0.7, 0.9)]) | {"leap": {"lock": 0.6, "from": 0.78, "to": 1.28, "max": 8.5, "h": 2.4}}),
    # 사슬을 먹은 자: 올가미를 던져 둘레를 치고, 안으로 바짝 죈다
    "link_noose": ("link_eater", move("올가미 던져 죄기", "qk_noose", 3.1, (2, 10), 3, 9, 3.0,
        [ring(1.25, 2.3, 3.9, 0.7, 0.95) | {"on": "player", "fx": "chainlash"}, spot(2.25, 2.5, 1.0, 1.05, "chainlash", on="prev")])),
    # 등짐꾼: 짐끈을 풀어 버린다. 짐이 사방에 쏟아지고, 가벼워진 몸으로 달려든다
    "pack_spill": ("glim_pack", move("짐끈 풀어 버리기", "pk_spill", 3.5, (0, 9), 2, 12, 2.5,
        [spot(round(1.2 + 0.1 * i, 2), 1.1, 0.7, 0.9, at=a, ang=g, toss=arc(m, z, 0.8 if i else 2.1, **({} if i else {"hide": True})), **({"same": True} if i else {})) for i, (a, g, m, z) in enumerate(((2.6, -30, "nm_t_bale", 1.0), (3.6, 34, "nm_t_urn", 0.9), (4.9, -8, "nm_t_bale", 0.9), (3.2, -96, "nm_t_urn", 0.8), (3.2, 104, "nm_t_bale", 0.9)))]
        + [line(2.55, 7.0, 1.7, 1.0, 1.0)], lunges=[(2.35, 2.6, 4.6)])),
    # 촛농 사제: 초 세 자루를 세모로 심는다. 가운데가 안전하다가, 세 불이 모이면 가운데가 녹아내린다
    "wax_three": ("wax_priest", move("초 세 자루 심기", "px_three", 3.4, (0, 13), 3, 10, 3.0,
        [spot(1.35, 1.45, 0.7, 1.0, "erupt", at=2.7, ang=a, on="player", linger=0.8, tick=0.5, **({"same": True} if a else {})) for a in (0, 120, 240)] + [spot(2.45, 2.0, 1.0, 1.05, "erupt", on="player")])),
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
