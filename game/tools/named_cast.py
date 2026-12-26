#!/usr/bin/env python3
"""들판마다 서는 이름 있는 짐승과 그 기술을 balance.json named에 넣는다(g1.3.481).

  python3 tools/named_cast.py        # game 폴더에서. 되풀이해 돌려도 같다
FOES = 사람 하나하나(몸·크기·눈·기술 차례), MOVES = 그만 쓰는 기술, POSTS = 지도와 구역마다 누가 서는가.
동작 이름은 tools/anim/cast_clips.gd · beast_moves.gd. 판정의 때는 그 동작이 닿는 순간과 같다.
"""
import json
from pathlib import Path

BAL = Path(__file__).resolve().parents[1] / "data" / "balance.json"


def bite(t, at, r, dmg, lead=0.8, **k):
    return {"t": t, "lead": lead, "shape": "circle", "at": at, "r": r, "dmg": dmg, "fx": "bite", "tell": "body", "live": True, **k}


def rush(t, length, width, dmg, lead=0.86, **k):
    return {"t": t, "lead": lead, "shape": "line", "length": length, "width": width, "dmg": dmg, "fx": "rush", "tell": "body", **k}


def land(t, r, dmg, lead=0.8, **k):
    return {"t": t, "lead": lead, "shape": "circle", "on": "leap", "r": r, "dmg": dmg, "fx": "pounce", "tell": "body", **k}


def lob(t, r, dmg, mesh, size, lead=0.8, **k):
    glow = {"glow": k.pop("glow")} if "glow" in k else {}
    return {"t": t, "lead": lead, "shape": "circle", "r": r, "dmg": dmg, "fx": "erupt",
            "toss": {"mesh": mesh, "how": "arc", "size": size, "lift": 1.0, "out": 0.8, "hold": 0.05, **glow}, **k}


def move(name, time, rng, weight, cd, turn, strikes, anim, **k):
    anim = [[a[0], a[1], a[2] if len(a) > 2 else 1.0, a[3] if len(a) > 3 else 0] for a in anim]
    return {"name": name, "time": time, "range": rng, "weight": weight, "cd": cd, "turn": turn, **k, "strikes": strikes, "anim": anim, "anim_claw": anim}


ROCK = "rock_dark_b"

MOVES = {
    # 흰 이빨 바르크: 돌다가 긴 송곳니로 꿰찌르고, 이쪽저쪽 번갈아 문다
    "bq_rush": move("송곳니 세우고 덮치기", 2.7, [0, 9], 3, 4, 9, [rush(1.55, 6.0, 1.3, 1.1)],
                    [[0, "b_run_low"], [0.6, "bq_fang"]], prowl=[[0, 0.6, 4.5, 5.0]], lunges=[[1.43, 1.62, 4.6]]),
    "bq_weave": move("이쪽저쪽 물기", 2.6, [0, 3.4], 3, 4, 8, [bite(0.9, 1.4, 1.0, 0.7), bite(1.7, 1.5, 1.05, 0.9, aim="player")],
                     [[0, "bq_weave"]], lunges=[[0.78, 0.92, 1.6], [1.58, 1.72, 1.8]]),
    "bq_pack": move("무리 부르고 함께 물기", 3.5, [0, 99], 1, 15, 6, [rush(3.0, 5.6, 1.3, 1.0)],
                    [[0, "z_howl", 1.4, 0.3], [1.4, "b_run_low"], [2.05, "bq_fang"]], prowl=[[1.4, 2.05, 4.5, 5.0]], lunges=[[2.88, 3.07, 4.4]],
                    acts=[{"t": 0.8, "do": "summon", "kind": "hound", "n": 2, "r": 7, "cap": 2}]),
    # 외귀: 안 들리는 쪽을 감추느라 쉬지 않고 돈다. 땅을 파 흙덩이를 뿌리고 뒤꿈치만 문다
    "er_dig": move("파헤쳐 뿌리기", 2.3, [2.5, 11], 3, 6, 5, [lob(1.6, 1.3, 0.6, ROCK, 1.0, at=a, ang=g) for a, g in ((4.2, -24), (4.8, 0), (4.2, 24), (7.0, -11), (7.0, 11))],
                   [[0, "er_dig"], [1.75, "b_hop"]]),
    "er_heel": move("뒤꿈치 물고 빠지기", 2.9, [0, 9], 3, 3.5, 11, [bite(1.85, 1.35, 0.95, 0.9)],
                    [[0, "b_run_low"], [0.9, "er_heel"]], prowl=[[0, 0.9, 3.0, 6.4]], lunges=[[1.72, 1.88, 1.7], [2.02, 2.34, -3.4]]),
    "er_twice": move("돌다가 두 번 스치기", 4.2, [0, 99], 2, 7, 11, [rush(1.95, 5.6, 1.1, 0.8), rush(3.35, 5.6, 1.1, 0.9)],
                     [[0, "b_run_low"], [1.05, "b_crouch", 1.6], [1.8, "b_run_low", 1.4], [2.25, "b_run_low"], [2.6, "b_crouch", 1.9], [3.2, "b_run_low", 1.4], [3.66, "b_hop", 1.2, 0.2]],
                     prowl=[[0, 1.05, 5.0, 6.6], [2.25, 2.6, 5.0, 6.6]], lunges=[[1.82, 2.2, 4.9], [3.22, 3.6, 4.9]]),
    # 갈대 밑에 엎드린 것: 납작 엎드려 기다렸다가 몸째 구르며 파고든다
    "rd_roll": move("엎드렸다 구르며 파고들기", 3.1, [0, 9], 3, 5, 5, [rush(1.8, 6.4, 1.6, 1.3, 1.15)],
                    [[0, "b_crouch", 1.6], [0.5, "rd_lie"], [1.62, "rd_roll"], [2.45, "b_pant"]], lunges=[[1.66, 2.1, 5.0]]),
    "rd_mud": move("진흙 후려 뿌리기", 2.7, [2, 11], 3, 6, 5, [lob(1.45, 1.4, 0.6, ROCK, 1.25, 0.75, on="player", linger=2.4, tick=0.6), lob(2.0, 1.4, 0.6, ROCK, 1.25, 0.75, on="player", linger=2.4, tick=0.6)],
                   [[0, "rd_mud"], [2.05, "b_stalk"]]),
    "rd_jaw": move("긴 턱으로 훑기", 2.4, [0, 3.2], 3, 3.5, 5, [bite(0.95, 1.7, 1.2, 0.9), bite(1.6, 1.7, 1.2, 0.8, aim="player")],
                   [[0, "b_snap", 0.52], [0.8, "b_snap", 1.0, -1], [1.06, "b_snap", 0.95, 0.04], [1.62, "b_snap", 1.0, -1], [2.0, "b_stalk"]], lunges=[[0.82, 0.96, 1.0], [1.47, 1.62, 1.0]]),
    "rd_whip": move("긴 꼬리로 둘레 쓸기", 2.3, [0, 3.2], 3, 6, 4, [bite(0.92 + 0.08 * i, 1.7, 1.5, 0.9, ang=g) for i, g in enumerate((90, 0, -90, 180))], [[0, "rd_whip"]]),
    # 벼랑을 타는 뿔: 한 번에 높이 뛰거나 세 번 이어 튄다. 가까우면 뒷발로 서서 뿔을 내리찍는다
    "cv_leap": move("벼랑에서 뛰어내리듯", 2.4, [3, 11], 3, 5, 7, [land(1.5, 1.55, 1.2)],
                    [[0, "b_crouch", 1.15], [0.86, "cv_bound"]], leap={"lock": 0.7, "from": 1.04, "to": 1.48, "max": 9, "h": 3.0, "past": 0.2}),
    "cv_hops": move("세 번 이어 튀기", 4.1, [0, 12], 2, 8, 10, [bite(1.4, 3.7, 1.35, 0.8), bite(2.35, 3.7, 1.35, 0.8, aim="player"), bite(3.3, 3.7, 1.45, 1.0, aim="player")],
                    [[0, "b_crouch", 1.2], [0.8, "cv_bound"], [1.75, "cv_bound"], [2.7, "cv_bound"]], lunges=[[1.0, 1.36, 3.4], [1.95, 2.31, 3.4], [2.9, 3.26, 3.4]]),
    "cv_horn": move("서서 뿔 내리찍기", 2.2, [0, 3.0], 3, 4, 6, [bite(1.25, 1.6, 1.35, 1.2)],
                    [[0, "b_rear", 0.8], [1.27, "b_rear", 1.0, -1]], lunges=[[1.1, 1.26, 1.0]]),
    "cv_stamp": move("발굽으로 바위 깨기", 2.4, [0, 8], 3, 7, 4,
                     [bite(1.25, 1.3, 1.4, 1.1)] + [lob(1.75 + 0.1 * i, 1.1, 0.6, ROCK, 1.0, at=a, ang=g) for i, (a, g) in enumerate(((3.8, -20), (5.4, 6), (4.4, 30)))],
                     [[0, "cv_stamp"]], lunges=[[1.12, 1.26, 0.8]]),
    # 굴에서 나온 어미: 굴 앞을 안 떠나려고 버티다 두 발로 서서 후린다
    "dn_maul": move("서서 후려치기", 3.0, [0, 3.4], 3, 4, 4, [bite(1.0, 1.7, 1.4, 0.8), bite(1.45, 1.7, 1.4, 0.8), bite(1.95, 1.8, 1.6, 1.1)],
                    [[0, "dn_maul"]], lunges=[[0.86, 1.0, 0.7], [1.32, 1.45, 0.7], [1.8, 1.95, 0.9]]),
    "dn_drive": move("바닥 치고 몰아내기", 3.5, [2, 12], 3, 7, 5, [rush(2.2, 6.2, 2.0, 1.3, 1.0)],
                     [[0, "dn_warn", 1.05], [1.75, "b_run_low", 1.2], [2.55, "b_hop", 0.9, 0.3]], lunges=[[2.0, 2.5, 5.0]]),
    "dn_press": move("온몸으로 누르기", 2.6, [0, 4.5], 2, 6, 4, [bite(1.4, 1.9, 1.6, 1.4)],
                     [[0, "b_rear", 0.714], [1.42, "b_rear", 0.8, -1]], lunges=[[1.2, 1.41, 1.6]]),
    "dn_hurl": move("돌을 끌어안아 던지기", 2.6, [0, 13], 3, 6, 5, [lob(1.75, 1.6, 1.1, ROCK, 2.4, 0.95, on="player")], [[0, "dn_hurl"]]),
    # 재를 핥는 것: 털에 박힌 불씨를 털고, 머금은 재를 뱉는다
    "cn_shed": move("불씨 털기", 2.6, [0, 7], 3, 7, 3, [lob(1.55 + 0.12 * (i % 3), 1.15, 0.6, ROCK, 0.9, at=2.3 + 1.0 * (i % 3), ang=i * 45, glow=0.9, linger=2.0, tick=0.6) for i in range(8)],
                    [[0, "cn_shed"], [2.1, "b_stalk"]]),
    "cn_spit": move("머금은 재 뱉기", 2.4, [0, 12], 3, 5, 6, [lob(1.6, 1.4, 0.7, ROCK, 1.2, on="player", glow=0.9, linger=2.4, tick=0.6)],
                    [[0, "cn_lick"], [1.72, "b_stalk"]]),
    "cn_graze": move("불붙은 채 스치기", 2.8, [0, 12], 3, 5, 10, [rush(1.86, 5.8, 1.3, 1.0)],
                     [[0, "b_run_low"], [0.86, "b_crouch", 1.5], [1.68, "b_run_low", 1.4], [2.12, "b_pant"]], prowl=[[0, 0.85, 5.0, 5.8]], lunges=[[1.72, 2.12, 4.9]]),
    "cn_sweep": move("불씨 뿜으며 훑기", 2.5, [0, 4.6], 3, 6, 2,
                     [lob(1.35 + 0.17 * i, 1.05, 0.7, ROCK, 0.9, at=3.6, ang=g, glow=0.9) for i, g in enumerate((57, 19, -19, -57))],
                     [[0, "cn_sweep"]]),
    # 소금에 전 이마: 앞은 이마로 받고, 등 뒤를 내주는 척 돌아 뒷발로 찬다
    "st_butt": move("이마로 받아 올리기", 2.1, [0, 4.2], 3, 4, 5, [rush(1.06, 4.0, 1.7, 1.1, 0.86)], [[0, "st_butt"]], lunges=[[0.94, 1.1, 2.4]]),
    "st_kick": move("돌아서 뒷발로 차기", 2.3, [0, 2.8], 3, 5, 4, [bite(1.05, 1.7, 1.3, 1.0)], [[0, "st_kick"]]),
    "st_wall": move("들이받고 또 받기", 4.2, [0, 99], 2, 8, 8, [rush(1.36, 5.9, 1.7, 1.0, 0.88), rush(2.91, 4.0, 1.7, 1.2, 0.86)],
                    [[0, "b_bristle", 1.1], [1.14, "b_run_low", 1.4], [1.62, "b_hop", 1.4, 0.3], [1.85, "st_butt"], [3.65, "b_pant"]], lunges=[[1.2, 1.6, 4.9], [2.79, 2.95, 2.4]]),
    "st_slam": move("이마로 소금 바닥 가르기", 2.7, [0, 7], 3, 7, 4,
                    [bite(1.2, 1.4, 1.3, 1.2)] + [lob(1.8 + 0.12 * i, 1.15, 0.6, ROCK, 1.1, at=a, ang=g) for i, (a, g) in enumerate(((3.4, -30), (3.4, 30), (5.0, 0), (6.4, -18), (6.4, 18)))],
                    [[0, "st_slam"]], lunges=[[1.06, 1.21, 0.9]]),
    # 검은 깃 어미: 하늘에 올랐다 그림자 위로 떨어지고, 깃을 부챗살로 날린다
    "cr_drop": move("그림자 위로 떨어지기", 2.6, [0, 12], 3, 5, 6, [{"t": 1.75, "lead": 1.0, "shape": "circle", "on": "leap", "r": 1.8, "dmg": 1.2, "fx": "pounce"}],
                    [[0, "death_a", 1.2], [1.2, "crow_dive", 0.9]], leap={"lock": 0.74, "from": 0.76, "to": 1.73, "max": 12, "h": 3.2}),
    "cr_plume": move("깃 날리기", 2.4, [2, 12], 3, 5, 5,
                     [{"t": 1.2, "lead": 0.85, "shape": "line", "length": 9.0, "width": 0.9, "ang": a, "dmg": 0.7, "fx": "rush",
                       "toss": {"mesh": "feather", "how": "slide", "size": 1.6, "path": [[0.0, 3.0], [0.05, 4.5], [0.1, 6.0], [0.16, 7.5], [0.22, 9.0]]}} for a in (-34, -17, 0, 17, 34)],
                     [[0, "hit_chest", 0.7], [0.75, "z_run", 1.6], [1.5, "z_idle"]]),
    "cr_wing": move("두 날개로 몰아치기", 2.5, [0, 4.0], 3, 6, 6,
                    [{"t": t, "lead": 0.85, "shape": "cone", "length": 4.4, "angle": 100, "dmg": d, "fx": "swipe", "tell": "body", **k} for t, d, k in ((1.0, 0.6, {}), (1.75, 0.8, {"push": 3.0, "aim": "player"}))],
                    [[0, "z_idle", 0.8], [0.5, "hit_chest", 0.7], [1.3, "hit_chest", 0.8], [2.0, "z_idle"]], lunges=[[1.55, 1.75, 1.4]]),
    "cr_flock": move("떼 부르고 내리꽂기", 3.4, [0, 99], 1, 14, 7, [rush(2.5, 7.0, 1.6, 1.0, 0.95)],
                     [[0, "death_a", 1.0], [1.0, "z_run", 1.4], [2.1, "crow_dive", 0.8]], lunges=[[2.3, 2.75, 5.0]], acts=[{"t": 0.8, "do": "summon", "kind": "carrion_crow", "n": 2, "r": 6, "cap": 3}]),
    # 빛 먹은 큰 사슴(604): 뿔로 넓게 쓸고, 삼킨 빛을 게워 땅을 태우고, 머리 위로 뛰어넘어 뒤를 찍는다
    "de_sweep": move("뿔로 쓸어 넘기기", 2.9, [0, 3.6], 3, 4, 6, [bite(1.0, 1.9, 1.5, 0.9), bite(1.85, 1.9, 1.55, 1.0, aim="player")],
                     [[0, "de_sweep"]], lunges=[[0.86, 1.0, 1.4], [1.7, 1.85, 1.7]]),
    "de_charge": move("뿔 낮추고 치받기", 2.9, [0, 10], 3, 5, 7, [rush(1.52, 6.2, 1.5, 1.2, 0.9)],
                      [[0, "de_lower"], [1.38, "b_run_low", 1.3], [1.86, "b_hop", 1.0, 0.3]], lunges=[[1.4, 1.82, 5.0]]),
    "de_spill": move("삼킨 빛 게워 내기", 2.8, [0, 12], 3, 7, 4,
                     [lob(1.6, 1.3, 0.8, "cp_shard", 0.8, on="player", glow=0.9, linger=2.2, tick=0.6)]
                     + [lob(1.66 + 0.1 * i, 1.15, 0.6, "cp_shard", 0.7, at=a, ang=g, glow=0.9, linger=2.2, tick=0.6) for i, (a, g) in enumerate(((3.0, 34), (4.6, -26), (6.2, 16), (3.2, -52)))],
                     [[0, "de_spill"]]),
    "de_leap": move("뛰어넘어 뒤 찍기", 2.6, [2, 11], 3, 6, 8, [land(1.56, 1.6, 1.2, 0.86)],
                    [[0, "b_crouch", 1.15], [0.92, "de_bound"]], leap={"lock": 0.72, "from": 1.1, "to": 1.54, "max": 10, "h": 3.4, "past": 0.8}),
    # 밭을 뒤엎는 것(604): 땅을 갈며 밀고 오고, 엄니로 올려 치고, 흙덩이를 퍼 던지고, 쟁기 박힌 어깨로 넘어뜨린다
    "bo_plow": move("땅 갈아엎으며 밀고 오기", 3.4, [0, 12], 3, 5, 5,
                    [rush(1.7, 6.6, 1.9, 1.3, 1.0)] + [lob(2.05 + 0.1 * i, 1.1, 0.6, ROCK, 1.1, at=a, ang=g) for i, (a, g) in enumerate(((2.6, 62), (2.6, -62), (4.2, 40), (4.2, -40)))],
                    [[0, "bo_paw"], [1.52, "b_run_low", 1.2], [2.1, "b_hop", 0.9, 0.3], [2.7, "b_pant"]], lunges=[[1.54, 2.04, 5.0]]),
    "bo_hook": move("엄니로 두 번 올려 치기", 2.7, [0, 3.2], 3, 4, 5, [bite(0.95, 1.7, 1.3, 0.8), bite(1.6, 1.8, 1.4, 1.1, aim="player")],
                    [[0, "bo_hook"]], lunges=[[0.82, 0.95, 1.2], [1.45, 1.6, 1.5]]),
    "bo_clod": move("흙덩이 퍼 올려 던지기", 2.6, [2, 13], 3, 6, 5,
                    [lob(1.95, 1.45, 0.9, ROCK, 1.7, 0.9, on="player")] + [lob(1.75 + 0.14 * i, 1.2, 0.6, ROCK, 1.2, at=3.2 + 1.7 * i, ang=g) for i, g in enumerate((14, -14, 14))],
                    [[0, "bo_clod"]]),
    "bo_slam": move("쟁기째 옆으로 처박기", 2.8, [0, 3.6], 2, 7, 4,
                    [bite(1.35, 1.5, 1.6, 1.3, 0.9)] + [lob(1.8 + 0.1 * i, 1.15, 0.6, ROCK, 1.0, at=a, ang=g) for i, (a, g) in enumerate(((3.6, 0), (3.4, 55), (3.4, -55)))],
                    [[0, "bo_slam"]], lunges=[[1.16, 1.34, 1.1]]),
}


def beast(name, body, scale, tier, main, turn, late, **k):
    """main = 처음부터 도는 기술 차례, late = [남은 체력, 여는 기술, 그 뒤 차례]."""
    bar = lambda rows: [[[m, w] for m, w in r] for r in rows]
    return {"name": name, "kind": k.pop("kind", "beast_alpha"), "tier": tier, "beast": True, "no_crown": True, "body": body, "scale": scale, "moves": sorted({m for r in main + late[2] for m, _ in r} | {late[1]}),
            "lines": {}, "eye_size": 0.72, **k,
            "seq": {"gap": turn, "phases": [{"at": 1.0, "name": "", "bar": bar(main)}, {"at": late[0], "name": "", "open": late[1], "gap": [turn[0] * 0.8, turn[1] * 0.8], "bar": bar(late[2])}]}}


FOES = {
    "beast_barq": beast("흰 이빨 바르크", "beast_barq", 1.12, "minor", [[("bq_rush", 1)], [("bq_weave", 2), ("bq_rush", 1)], [("bq_weave", 1)], [("bq_pack", 1)]], [0.9, 1.9],
                        [0.5, "bq_pack", [[("bq_weave", 1)], [("bq_rush", 1)], [("bq_rush", 1), ("bq_weave", 1)]]], eye=[0.98, 0.74, 0.32], edge=[0.86, 0.78, 0.66, 0.5, 0.1]),
    "beast_ear": beast("외귀", "beast_ear", 1.06, "minor", [[("er_heel", 1)], [("er_dig", 1)], [("er_heel", 1)], [("er_twice", 1)]], [0.8, 1.7],
                       [0.5, "er_twice", [[("er_heel", 1)], [("er_dig", 1), ("er_twice", 1)], [("er_heel", 1)]]], eye=[0.95, 0.9, 0.62], edge=[0.84, 0.8, 0.7, 0.42, 0.08]),
    "beast_reed": beast("갈대 밑에 엎드린 것", "beast_reed", 1.2, "named", [[("rd_roll", 1)], [("rd_jaw", 2), ("rd_mud", 1)], [("rd_mud", 1)], [("rd_whip", 1)]], [1.0, 2.1],
                        [0.5, "rd_roll", [[("rd_whip", 1)], [("rd_roll", 1)], [("rd_mud", 1), ("rd_jaw", 1)]]], eye=[0.86, 0.94, 0.42], edge=[0.74, 0.8, 0.56, 0.62, 0.13]),
    "beast_cliff": beast("벼랑을 타는 뿔", "beast_cliff", 1.2, "named", [[("cv_leap", 1)], [("cv_horn", 2), ("cv_leap", 1)], [("cv_hops", 1)], [("cv_stamp", 1)]], [1.0, 2.0],
                         [0.5, "cv_hops", [[("cv_horn", 1)], [("cv_stamp", 1)], [("cv_leap", 1)], [("cv_hops", 1)]]], eye=[1.0, 0.7, 0.3], edge=[0.86, 0.86, 0.84, 0.42, 0.04]),
    "beast_den": beast("굴에서 나온 어미", "beast_den", 1.46, "named", [[("dn_drive", 1)], [("dn_maul", 1)], [("dn_hurl", 1)], [("dn_press", 1), ("dn_maul", 1)]], [1.2, 2.3],
                       [0.45, "dn_press", [[("dn_maul", 1)], [("dn_drive", 1)], [("dn_press", 1)], [("dn_hurl", 1)]]], eye=[1.0, 0.62, 0.26], edge=[0.9, 0.74, 0.56, 0.7, 0.15]),
    "beast_cinder": beast("재를 핥는 것", "beast_cinder", 1.14, "named", [[("cn_graze", 1)], [("cn_spit", 1)], [("cn_shed", 1)], [("cn_sweep", 1)]], [0.9, 1.9],
                          [0.5, "cn_shed", [[("cn_graze", 1)], [("cn_spit", 1)], [("cn_sweep", 1)], [("cn_shed", 1)]]], eye=[1.0, 0.48, 0.14], edge=[0.95, 0.62, 0.4, 0.6, 0.1]),
    "beast_salt": beast("소금에 전 이마", "beast_salt", 1.3, "named", [[("st_butt", 1)], [("st_kick", 1), ("st_butt", 1)], [("st_wall", 1)], [("st_slam", 1)]], [1.0, 2.1],
                        [0.5, "st_wall", [[("st_butt", 1)], [("st_kick", 1)], [("st_slam", 1)], [("st_wall", 1)]]], eye=[1.0, 0.84, 0.66], edge=[0.95, 0.93, 0.88, 0.26, 0.03]),
    "beast_crow": beast("검은 깃 어미", "crow_mother", 1.6, "named", [[("cr_plume", 1)], [("cr_drop", 1)], [("cr_flock", 1)], [("cr_wing", 1)]], [0.9, 1.9],
                        [0.5, "cr_flock", [[("cr_drop", 1)], [("cr_plume", 1)], [("cr_wing", 1)]]], kind="carrion_crow", edge=[0.62, 0.62, 0.68, 0.4, 0.02]),
    "beast_deer": beast("빛 먹은 큰 사슴", "beast_deer", 1.3, "named", [[("de_charge", 1)], [("de_sweep", 2), ("de_charge", 1)], [("de_spill", 1)], [("de_leap", 1)]], [1.0, 2.0],
                        [0.5, "de_spill", [[("de_leap", 1)], [("de_sweep", 1)], [("de_spill", 1)], [("de_charge", 1)]]], eye=[1.0, 0.92, 0.66], edge=[0.92, 0.84, 0.64, 0.5, 0.08]),
    "beast_boar": beast("밭을 뒤엎는 것", "beast_boar", 1.24, "named", [[("bo_plow", 1)], [("bo_hook", 2), ("bo_plow", 1)], [("bo_clod", 1)], [("bo_slam", 1)]], [1.1, 2.2],
                        [0.45, "bo_plow", [[("bo_hook", 1)], [("bo_clod", 1), ("bo_slam", 1)], [("bo_plow", 1)], [("bo_slam", 1)]]], eye=[1.0, 0.56, 0.24], edge=[0.86, 0.72, 0.56, 0.6, 0.12]),
}

POSTS = {   # 사람 아홉은 tools/named_wanderers.py, 던전과 균열의 넷은 tools/named_deep.py
    "ash_01": {"w_hunt": "beast_barq", "w_east": "beast_hunger"},
    "ash_02": {"m_farm": "beast_boar", "m_reed": "beast_reed", "m_hill": "beast_ear", "m_wall": "wall_palm", "m_cart": "debt_hard"},
    "ash_03": {"n_forest": "beast_deer"},   # 빛 결정 숲(부탁 q_s27)이 지어지면 그리로 옮긴다
    "ash_04": {"c_town": "coffin_man", "c_keep": "tower_ion"},
    "ash_05": {"b_out": "beast_crow", "b_braz": "ash_har"},
    "ash_06": {"e_crow": "beast_cliff", "e_cave": "beast_den"},
    "ash_07": {"s_ore": "last_miner", "s_fort": "fort_roen"},
    "ash_08": {"l_barn": "beast_cinder", "l_lake": "net_ferry"},
    "ash_09": {"g_salt": "beast_salt"},
    "under_01": {"u8": "link_eater"},
    "dungeon_02_f2": {"n3": "fuse_odd"},
    "rift_01_f2": {"s10": "twice_dead"},
    "rift_02_f2": {"e13": "survey_chief"},
}


def main():
    bal = json.loads(BAL.read_text())
    n = bal["named"]
    n["moves"].update(MOVES)
    n["foes"].update(FOES)
    n["posts"] = POSTS
    for f in n["foes"].values():   # 땅 위 짐승에게는 룬이 없다: 머리 위 룬 왕관을 뗀다
        if f.get("beast"):
            f["no_crown"] = True
    n["foes"]["beast_hunger"]["edge"] = [0.86, 0.74, 0.62, 0.55, 0.12]
    n["foes"]["beast_hunger"]["tier"] = "minor"   # 첫 들판에 서므로 떠돌이로(기술 셋)
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "마리 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
