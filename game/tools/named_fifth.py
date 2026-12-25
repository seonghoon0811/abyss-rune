#!/usr/bin/env python3
"""우두머리급 이름 있는 적에게 다섯째 기술을 준다(g1.3.822~). 싸움에 아직 없던 꼴 하나씩: 땅속·분신·하늘에서 떨어지는 것·돌아가는 빛·가두기.

  python3 tools/named_fifth.py        # game 폴더에서. 되풀이해 돌려도 같다. named_fourth.py 뒤, named_posts.py 앞
성훈 님 12-22 「네임드봅들의 공격패턴도 더 많으면 좋겠는데」 · 12-23 「땅속으로 파고 들어갔다가 다시 튀어나오거나 여러 분신들을 소환해서 순차적으로 공격하거나」.
사람의 차례는 tools/named_order.py, 짐승의 차례는 여기 BARS. 동작 = tools/anim/own_clips_i.gd · own_clips_j.gd · own_clips_k.gd(사람) · own_beasts_b.gd(짐승), 소리 = tools/audio/r_named.py.
"""
import json

from named_cast import BAL, ROCK, land, lob, rush
from named_cast import move as chain
from named_wanderers import arc, fan, line, move, ring, spot

SALT = "nm_t_saltpost"
QUILL = "nm_t_spine"
ARROW = {"mesh": "arrow", "how": "drop", "size": 1.6, "hold": 0.5, "y": 0.0, "upright": True}


def stuck(strike):
    """땅에 꽂힌 채 잠깐 남는다."""
    strike["toss"]["hold"] = 0.9
    return strike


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
        [stuck(lob(1.35, 1.1, 0.6, QUILL, 1.5, at=2.4, ang=72 * i, same=i > 0)) for i in range(5)]
        + [stuck(lob(2.05, 1.1, 0.7, QUILL, 1.5, at=4.5, ang=72 * i + 36, same=True)) for i in range(5)], [[0, "gm_quill"]])),
    # 재를 핥는 것: 꼬리로 불을 그으며 한 바퀴 돌아 가두고, 불 고리 안으로 뛰어든다
    "cn_ring": ("beast_cinder", chain("불꼬리로 둘러 가두기", 4.0, [0, 12], 3, 10, 10,
        [lob(round(1.0 + 0.2 * i, 2), 1.05, 0.5, ROCK, 0.8, at=3.4, ang=60 * i, on="pin", same=i > 0, glow=0.9, linger=2.4, tick=0.6) for i in range(6)] + [land(3.2, 1.5, 1.1, 0.8)],
        [[0, "cn_ring"]], prowl=[[0.1, 2.1, 3.6, 9.0]], leap={"lock": 2.4, "from": 2.8, "to": 3.2, "max": 9.0, "h": 1.3})),
    # 빛 먹은 큰 사슴: 뿔을 울리면 삼킨 빛이 제 모습으로 빠져나와 하나씩 가로지른다
    "de_herd": ("beast_deer", move("빛으로 된 떼 부르기", "de_herd", 3.7, (0, 13), 3, 10, 3.0,
        [line(t, 11.0, 1.7, 0.75, 1.05, "rush", at=-5.5, ang=a, on="player", shade={**twin("de_joust", 1.52), "lit": [7.0, 5.8, 3.4]}) for t, a in ((1.55, 65), (2.15, -65), (2.75, 0))])),
    # 소금에 전 이마: 발을 굴러 소금 기둥을 세우고, 이마로 들이받아 조각을 날린다
    "st_pillar": ("beast_salt", chain("소금 기둥 세워 들이받기", 3.9, [0, 10], 3, 9, 4,
        [{"t": 1.2, "lead": 0.9, "shape": "circle", "r": 1.3, "at": 4.0, "dmg": 0.9, "fx": "erupt", "toss": arc(SALT, 1.0, 1.1, how="rise", straight=True)}, rush(2.4, 5.2, 1.7, 1.1, 0.86)]
        + [lob(3.05, 1.15, 0.6, SALT, 0.45, 0.78, at=a, ang=g, same=i > 0) for i, (a, g) in enumerate(((5.2, 0), (6.4, -20), (6.4, 20), (4.6, -48), (4.6, 48)))],
        [[0, "st_pillar"]], lunges=[[2.2, 2.45, 3.4]])),
    # 이레: 등을 장대 끝에 매달아 돌린다. 빛 넷이 등대처럼 돌아간다. 빛 사이를 따라 걸으면 산다
    "ir_wheel": ("abbey_ire", move("등대처럼 빛 돌리기", "ir_wheel", 3.6, (0, 9), 3, 10, 1.0,
        [line(t, 8.5, 1.15, 0.7, lead, "lamp_beam", ang=90 * i + turn, same=(i > 0 or turn > 0)) for t, lead, turn in ((1.3, 0.95, 0), (2.0, 0.8, 30), (2.7, 0.8, 60)) for i in range(4)])),
    # 모르테: 항아리를 엎으면 재가 제 모습 셋으로 일어나 차례로 멍에를 휘두르며 지나간다
    "ash_three": ("abbey_morte", move("나를 닮은 재 셋", "mt_three", 3.9, (0, 12), 3, 11, 2.0,
        [line(t, 9.5, 1.7, 0.7, 1.0, "rush", at=-4.75, ang=a, on="player", shade=twin("mt_yoke", 0.95)) for t, a in ((1.6, 0), (2.15, 120), (2.7, -120))] + [spot(3.3, 1.9, 0.9, 0.85, "erupt", on="player")])),
    # 리안: 살통을 통째로 하늘에 비운다. 네 귀퉁이에 꽂히고, 비켜선 자리와 가운데로 마저 떨어진다
    "lian_sky": ("bw_lian", move("하늘로 쏘아 올린 아홉 대", "li_sky", 3.7, (2, 14), 3, 10, 3.0,
        [spot(1.75, 1.15, 0.6, 0.95, on="player", at=2.3, ang=45 + 90 * i, same=i > 0, toss=ARROW) for i in range(4)]
        + [spot(2.55, 1.15, 0.7, 0.95, on="player", same=True, toss=ARROW)] + [spot(2.55, 1.15, 0.6, 0.95, on="player", at=2.6, ang=90 * i, same=True, toss=ARROW) for i in range(4)])),
}

# 뒤에 더한 여덟(g1.3.824). 저마다 어디가 안전한지가 다르다: 고리 안 → 밖, 나선 팔 사이, 이미 맞은 자리, 물결의 틈, 바둑판의 빈칸, 먼저 터진 귀퉁이, 뻘의 틈, 바로 곁
STEP = 2.5   # 접은 명령서 한 칸(m)
FIFTH |= {
    # 하겐: 고리등을 위로 던져 씌운다. 고리 안에 서 있어야 살고, 떨어진 고리에 불이 모이면 나가야 산다
    "ring_fall": ("abbey_hagen", move("고리등 씌우기", "hg_fall", 3.6, (0, 12), 3, 10, 2.0,
        [{**ring(1.75, 1.6, 3.1, 0.9, 1.05), "on": "player", "toss": arc("nm_t_ring", 2.6, 0.7, how="drop", y=0.0, hide=True)}, spot(2.75, 2.5, 1.0, 0.95, "erupt", on="prev")])),
    # 유리에: 풀어 둔 심지 두 가닥이 나선으로 타들어 나간다. 두 팔 사이가 길이다
    "wick_spiral": ("abbey_yurie", move("나선으로 타는 심지", "yr_spiral", 3.7, (0, 11), 3, 10, 1.0,
        [spot(round(1.2 + 0.17 * i, 2), 0.95, 0.5, 0.9, "erupt", at=1.5 + 0.8 * i, ang=36 * i + 180 * k, same=(i + k > 0)) for i in range(9) for k in range(2)])),
    # 네드: 장부에 적은 세 자리에 살을 박고, 적은 차례대로 다시 받으러 온다. 두 번째는 더 넓다
    "ned_ledger": ("xbow_ned", move("장부에 적은 세 자리", "xn_ledger", 4.1, (0, 11), 3, 11, 1.0,
        [spot(round(1.2 + 0.35 * i, 2), 1.2, 0.5, 0.85, on="self", at=a, ang=g, same=i > 0, toss=ARROW) for i, (a, g) in enumerate(((3.4, -34), (5.6, 0), (3.4, 34)))]
        + [spot(round(2.6 + 0.35 * i, 2), 2.1, 0.9, 1.0, "crack", at=a, ang=g, same=True) for i, (a, g) in enumerate(((3.4, -34), (5.6, 0), (3.4, 34)))])),
    # 촛농 사제: 향로를 쏟아 촛농을 물결로 민다. 물결마다 뚫린 자리가 다르다
    "wax_tide": ("wax_priest", move("밀려오는 촛농", "px_tide", 4.0, (2, 13), 3, 11, 1.0,
        [{"t": t, "lead": 1.0, "shape": "wall", "length": 12, "width": 11, "thick": 0.8, "speed": 5.5, "gap_w": 2.8, "dmg": 0.8, "fx": "crack", "gaps": list(g), "same": t > 2} for t, g in ((1.3, (-3.2, 2.0)), (2.6, (-0.6,)))])),
    # 명령을 접는 부관: 접은 자국대로 구역을 부른다. 다섯 칸, 그다음 나머지 네 칸
    "order_board": ("bw_order", move("접힌 자국대로 부르기", "nu_board", 3.7, (0, 9), 3, 11, 1.0,
        [line(1.4 if (a + b) % 2 == 0 else 2.45, STEP, STEP, 0.8, 1.0, "slam", at=round(0.9 + STEP * a, 2), side=STEP * (b - 1), same=(a + b > 0)) for a in range(3) for b in range(3)])),
    # 오드: 길이가 다른 심지를 꽂은 주머니 넷. 먼저 터진 귀퉁이로 옮겨 가야 산다
    "odd_count": ("fuse_odd", move("심지 길이가 다른 주머니 넷", "qu_count", 4.0, (0, 11), 3, 10, 1.0,
        [spot(round(1.6 + 0.5 * i, 2), 2.7, 0.85, round(1.1 + 0.1 * i, 2), "erupt", at=round(4.2 + a, 2), side=b, same=i > 0, toss=arc("nm_t_pouch", 2.0, 0.6)) for i, (a, b) in enumerate(((-1.8, 1.8), (-1.8, -1.8), (1.8, -1.8), (1.8, 1.8)))])),
    # 갈대 밑에 엎드린 것: 꼬리로 뻘을 쳐 물결을 일으킨다. 줄마다 빈 데가 하나씩 어긋난다
    "rd_tide": ("beast_reed", chain("뻘 물결 일으키기", 3.6, [0, 11], 3, 9, 1,
        [{"t": round(1.4 + 0.5 * i, 2), "lead": 0.95, "shape": "circle", "r": 1.2, "at": round(2.5 + 2.3 * i, 1), "side": s, "dmg": 0.7, "fx": "erupt", "same": (i > 0 or s > -4.8), "toss": arc(ROCK, 0.9, 0.2, how="rise")}
         for i, hole in enumerate((2.4, -2.4, 0.0)) for s in (-4.8, -2.4, 0.0, 2.4, 4.8) if s != hole], [[0, "rd_tide"]])),
    # 벼랑을 타는 뿔: 하늘로 사라졌다가 그림자 위로 떨어진다. 바로 곁이 안전하고, 튄 바위가 둘레에 떨어진다
    "cv_sky": ("beast_cliff", chain("벼랑 너머로 뛰어오르기", 4.5, [0, 14], 3, 10, 8,
        [{"t": 2.95, "lead": 0.85, "shape": "circle", "r": 1.6, "dmg": 1.3, "fx": "pounce", "tell": "body"}]
        + [lob(3.85, 1.15, 0.6, ROCK, 1.3, 0.8, at=3.5, ang=60 * i, same=i > 0) for i in range(6)],
        [[0, "cv_sky"]], away=[{"by": "sky", "out": [0.95, 1.3], "in": [2.7, 2.95], "until": 2.05, "follow": 7.5}])),
}

# 셋째 묶음(g1.3.832). 안전한 곳: 톱날이 나간 줄과 돌아오는 줄 사이, 막 지나간 봉화의 뒤, 반대쪽 반, 열십자의 귀퉁이, 둘이 달리는 줄 옆, 네모 안 → 밖, 대열의 사이, 이벤이 가리킨 자리
OUT = [2.0, 3.9, 5.8, 7.7, 9.6]
SAW = [(round(1.15 + 0.16 * i, 2), a, 17, 0.7, 0.9) for i, a in enumerate(OUT)] + [(round(2.35 + 0.16 * i, 2), a, -17, 0.8, 0.95) for i, a in enumerate(OUT[::-1])]   # (때, 앞으로 m, 꺾인 도, 피해, 예고)
FIFTH |= {
    # 베르카: 톱날을 비스듬히 굴려 보내면 끝에서 휘어 다른 줄로 돌아온다
    "saw_back": ("bw_berka", move("돌아오는 톱날", "nb_saw", 3.9, (0, 12), 3, 10, 1.0,
        [spot(t, 1.2, dmg, lead, "crack", at=a, ang=g, same=t > 1.2, **({"toss": arc("nm_t_saw", 1.5, how="roll", path=[[round(x[0] - 1.15, 2), x[1], x[2] - 17] for x in SAW])} if t < 1.2 else {}))
         for t, a, g, dmg, lead in SAW])),
    # 오르반: 봉화를 등 뒤에서부터 한 바퀴 넘긴다. 불이 막 지나간 쪽으로 따라 돌면 산다
    "beacon_hand": ("orban", move("한 바퀴 넘기는 봉화", "po_hand", 4.3, (0, 9), 3, 11, 1.0,
        [fan(round(1.4 + 0.28 * i, 2), 7.5, 46, 0.8, 1.0, "erupt", ang=180 + 45 * i, same=i > 0) for i in range(8)])),
    # 시엔: 바늘을 꽂은 쪽 반을 통째로 뽑아 올린다. 오른쪽, 그다음 왼쪽
    "sn_half": ("lv_sien", move("반쪽씩 뽑아 올리기", "sx_half", 3.6, (0, 11), 3, 10, 1.0,
        [line(t, 15.0, 7.0, 0.95, lead, "crack", at=-5.0, side=s, same=t > 2) for t, lead, s in ((1.5, 1.2, 3.5), (2.65, 1.05, -3.5))])),
    # 톨: 발밑으로 갱도를 열십자로 내고, 비켜선 귀퉁이로 엇갈려 한 번 더 낸다
    "tol_cross": ("mn_tol", move("열십자로 갱도 내기", "qt_cross", 3.4, (0, 10), 3, 9, 1.0,
        [line(t, 11.0, 1.7, 0.85, lead, "crack", at=-5.5, ang=a, on="pin", same=(t > 2 or a > 0)) for t, lead, turn in ((1.4, 1.0, 0), (2.3, 0.85, 45)) for a in (turn, turn + 90)])),
    # 두 번 죽은 거구: 업힌 몸을 건너편에 던져 놓고 마주 달린다. 둘이 부딪힌 자리가 한 번 더 터진다
    "twice_meet": ("twice_dead", move("둘이 마주 달리기", "qd_meet", 3.8, (0, 10), 3, 10, 3.0,
        [rush(1.75, 6.5, 1.9, 1.1, 1.0), line(1.75, 8.0, 1.8, 0.8, 1.0, "rush", at=-7.0, ang=180, on="player", shade=twin("qd_ghost", 1.3)), spot(2.45, 2.7, 1.0, 0.95, "erupt", on="player")], lunges=[(1.58, 1.9, 4.2)])),
    # 가스: 개 넷이 네모의 변을 하나씩 달려 가둔다. 개가 다 지나가면 가운데로 사슬이 떨어진다
    "gas_square": ("chain_gas", move("개로 두른 네모", "qg_pack", 4.5, (2, 12), 3, 12, 2.0,
        [line(round(1.5 + 0.45 * i, 2), 9.0, 1.4, 0.6, 1.0, "bite", at=-4.5, ang=90 * i, side=2.7, on="pin", same=i > 0, shade={"as": "chain_hound", "size": 1.5}) for i in range(4)]
        + [spot(3.6, 2.6, 1.1, 1.0, "chainlash", on="prev", at=0.0)])),
    # 깃발 없는 기수: 왕의 대열이 그를 지나쳐 간다. 첫 줄의 사이에 섰다가, 첫 줄이 지나간 자리로 옮긴다
    "flag_column": ("hama_flagless", move("지나가는 대열", "qf_column", 3.8, (0, 13), 3, 11, 1.0,
        [line(t, 15.0, 1.5, 0.75, lead, "rush", at=-3.0, side=s, same=(t > 2 or s > -3), shade={"foe": "crown_spear", "clip": "ks_run", "hit": 0.4}) for t, lead, row in ((1.6, 1.15, (-3.0, 0.0, 3.0)), (2.7, 1.0, (-4.5, -1.5, 1.5, 4.5))) for s in row])),
    # 이벤: 손가락으로 가리킨 자리만 조용하다. 가락이 닿기 전에 그 자리로 들어가야 한다
    "even_spot": ("even", move("깨우면 안 되는 자리", "ie_spot", 3.8, (0, 12), 3, 11, 1.0,
        [{**ring(t, 1.9, 8.0, 0.8, lead), "fx": "roar", "on": "pin", "at": 2.5, "ang": a, "same": t > 2} for t, lead, a in ((1.6, 1.2, 70), (2.8, 1.15, -70))])),
    # 밭을 뒤엎는 것: 세 번 꺾어 달린다. 설 때마다 엉덩이가 돌아 다음 줄이 비튼다
    "bo_zig": ("beast_boar", chain("세 번 꺾어 들이받기", 4.4, [0, 11], 3, 9, 6,
        [rush(1.3, 5.8, 1.6, 0.9, 0.9), rush(2.2, 5.8, 1.6, 0.9, 0.8, aim="player"), rush(3.1, 6.4, 1.7, 1.2, 0.8, aim="player")]
        + [lob(3.75, 1.15, 0.6, ROCK, 1.1, 0.75, at=3.2, ang=g, same=g > -50) for g in (-50, 0, 50)],
        [[0, "bo_zig"]], lunges=[[1.12, 1.46, 4.4], [2.02, 2.36, 4.4], [2.92, 3.28, 4.8]])),
}
FIFTH |= {
    # 검은 깃 어미: 뱅글 돌며 뿌린 깃이 둘레에 차례로 떨어져 가두고, 그 한가운데를 꿰뚫고 지나간다
    "cr_ring": ("beast_crow", chain("깃으로 두른 자리", 4.1, [0, 12], 3, 10, 6,
        [stuck(lob(round(1.55 + 0.17 * i, 2), 1.2, 0.55, "feather", 2.0, at=3.0, ang=60 * i, on="pin", same=i > 0)) for i in range(6)] + [rush(3.2, 9.0, 1.7, 1.2, 0.85, aim="player")],
        [[0, "mc_ring"]], lunges=[[3.02, 3.34, 5.0]])),
    # 녹물 어미: 두꺼비처럼 세 번 뛰어 덮친다. 마지막에는 배에 고인 녹물이 사방으로 튄다
    "rust_hop": ("rust_mother", chain("세 번 뛰어 덮치기", 4.4, [0, 12], 3, 10, 5,
        [spot(t, r, dmg, lead, "splash", at=0.6, aim="player") for t, r, dmg, lead in ((1.15, 2.2, 0.8, 0.95), (2.05, 2.2, 0.8, 0.8), (2.95, 2.8, 1.1, 0.8))]
        + [spot(3.55, 1.3, 0.6, 0.8, "splash", at=4.4, ang=60 * i + 30, same=True) for i in range(6)], [[0, "rz_hop"]], lunges=[[0.8, 1.12, 4.0], [1.7, 2.02, 4.0], [2.6, 2.92, 4.4]])),
    # 개 이름을 부르는 오스: 양옆으로 개를 달리게 해 골목을 만들고 그 가운데를 쏜다. 달려간 개는 같은 길로 돌아온다
    "oth_lane": ("bw_oth", move("콩이 길, 팥이 길", "ho_lane", 4.0, (2, 14), 3, 11, 2.0,
        [line(t, 15.0, 2.0, 0.6, lead, "bite", at=a, ang=g, side=s, same=(t > 2 or s > 0), shade={"as": "chain_hound", "size": 1.5}) for t, a, g, lead in ((1.4, -1.5, 0, 1.0), (3.1, -13.5, 180, 0.9)) for s in (-2.1, 2.1)]
        + [line(2.3, 15.0, 1.5, 1.0, 0.85, same=True)])),
}


# 짐승의 차례: 기술 -> (첫 단계 막대에서 들어갈 칸, 체력이 줄어든 뒤 막대에서 들어갈 칸)
BARS = {"dn_burrow": (2, 1), "gm_quill": (2, 1), "cn_ring": (2, 1), "de_herd": (2, 1), "st_pillar": (1, 2), "rd_tide": (2, 1), "cv_sky": (2, 1), "ned_ledger": (2,), "odd_count": (2, 1),
        "beacon_hand": (2, 1), "tol_cross": (2, 1), "twice_meet": (2, 1), "gas_square": (2, 1), "flag_column": (2, 1), "bo_zig": (2, 1), "cr_ring": (2, 1), "rust_hop": (2, 1)}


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
