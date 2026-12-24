#!/usr/bin/env python3
"""들판과 지하를 떠도는 이름 있는 사람 아홉과 그 기술을 balance.json named에 넣는다(g1.3.556).

  python3 tools/named_wanderers.py        # game 폴더에서. 되풀이해 돌려도 같다
같은 「굶주린 순례자 엘다」가 여섯 곳에 서 있던 자리를 저마다 다른 사람으로 채운다. 서는 곳 = named_cast.py POSTS.
동작 = tools/anim/own_clips_b.gd(판정 때와 닿는 때가 같다), 머리·든 것·진 것 = tools/assets/named_gear_b.py.
"""
import json

from named_cast import BAL, ROCK


def line(t, length, width, dmg, lead=0.8, fx="rush", **k):
    return {"t": t, "lead": lead, "shape": "line", "length": length, "width": width, "dmg": dmg, "fx": fx, **k}


def fan(t, length, angle, dmg, lead=0.8, fx="swipe", **k):
    return {"t": t, "lead": lead, "shape": "cone", "length": length, "angle": angle, "dmg": dmg, "fx": fx, **k}


def spot(t, r, dmg, lead=0.85, fx="slam", **k):
    return {"t": t, "lead": lead, "shape": "circle", "r": r, "dmg": dmg, "fx": fx, **k}


def ring(t, r0, r, dmg, lead=0.85):
    return {"t": t, "lead": lead, "shape": "ring", "r0": r0, "r": r, "dmg": dmg, "fx": "ring"}


def move(name, clip, time, rng, weight, cd, turn, strikes, path=(), lunges=()):
    m = {"name": name, "time": time, "range": list(rng), "weight": weight, "cd": cd, "turn": turn}
    if lunges:
        m["lunges"] = [list(x) for x in lunges]
    m |= {"strikes": strikes, "anim": [[0, clip, 1.0, 0]], "anim_claw": [[0, clip, 1.0, 0]]}
    if path:
        m["path"] = [list(x) for x in path]
    return m


def arc(mesh, size, hold=0.6, **k):
    return {"mesh": mesh, "how": k.pop("how", "arc"), "size": size, "hold": hold, **k}


WHEEL = [2.2, 4.2, 6.2, 8.2, 10.2]

MOVES = {
    # 석축을 지키는 것
    "palm_ask": move("허가증을 내라는 손", "qp_ask", 2.7, (0, 8), 3, 6, 4.0, [line(1.2, 7.5, 1.9, 0.9, 0.9), spot(2.0, 2.0, 0.9, 0.8, at=2.2)], [(1.45, 1.9, "in", 1.4)]),
    "palm_bar": move("차단봉 내리기", "qp_bar", 2.6, (0, 5.5), 3, 5, 3.5, [line(1.1, 5.2, 1.5, 1.0, 0.85, "slam"), fan(1.9, 4.4, 110, 0.8)], [(0.6, 1.0, "in", 1.0), (1.35, 1.8, "in", 0.9)]),
    "palm_shut": move("문 앞 막기", "qp_shut", 2.9, (0, 99), 2, 12, 2.5, [fan(1.5, 6.0, 120, 1.2, 1.1, "slam")], [(1.25, 1.5, "in", 1.4)]),
    # 외상꾼 하드
    "hard_dust": move("모래 한 줌", "qh_dust", 2.5, (0, 5.5), 3, 6, 6.0, [fan(1.0, 4.2, 70, 0.3, 0.78, "erupt"), line(1.8, 5.5, 1.2, 1.0, 0.78)], lunges=[(1.62, 1.82, 2.6)]),
    "hard_debt": move("외상 쪽지 뿌리기", "qh_debt", 2.5, (2, 12), 2, 8, 4.0, [spot(1.15 + 0.35 * i, 1.4, 0.6, 0.85, "erupt", on="player", scatter=1.5, toss=arc("nm_t_bill", 1.2)) for i in range(3)], [(1.75, 2.3, "out", 1.8)]),
    "hard_spike": move("연달아 찌르기", "qh_spike", 2.7, (0, 3.6), 3, 5, 6.0, [line(0.85, 3.4, 0.9, 0.45, 0.75, ang=-10), line(1.2, 3.4, 0.9, 0.45, 0.75, ang=10), line(1.55, 3.4, 0.9, 0.45, 0.75), line(2.15, 4.6, 1.2, 0.9, 0.78)],
                       lunges=[(0.72, 0.85, 0.4), (1.08, 1.2, 0.4), (1.42, 1.55, 0.4), (1.98, 2.15, 1.3)]),
    # 관 끄는 자
    "coffin_swing": move("관 뚜껑 휘두르기", "qc_swing", 3.0, (0, 5), 3, 5, 3.0, [fan(1.2, 5.0, 120, 0.9, 0.95), fan(2.05, 5.2, 120, 1.0, 0.85)], [(0.7, 1.15, "in", 0.8), (1.45, 1.98, "in", 1.2)]),
    "coffin_drop": move("관 뚜껑 덮기", "qc_drop", 2.6, (0, 6), 3, 7, 3.0, [line(1.3, 5.0, 2.2, 1.3, 1.0, "slam")], [(0.8, 1.25, "in", 1.4)]),
    "coffin_fall": move("등으로 깔아뭉개기", "qc_fall", 2.9, (0, 5), 2, 9, 2.0, [spot(1.5, 2.3, 1.3, 1.0, at=1.8)], [(0.75, 1.45, "in", 2.0)]),
    # 탑의 서기 이온
    "ion_write": move("이름 적기", "qi_write", 3.0, (0, 8), 3, 6, 4.0, [line(1.0, 7.0, 1.0, 0.6, 0.8, ang=-24), line(1.55, 7.0, 1.0, 0.6, 0.78, ang=24), line(2.2, 7.5, 1.2, 0.9, 0.85)], [(1.1, 1.45, "right", 0.8), (1.65, 2.05, "left", 0.8)]),
    "ion_ink": move("먹물 털기", "qi_ink", 2.6, (2, 12), 3, 8, 4.0, [spot(1.2, 1.3, 0.6, 0.9, "erupt", at=a, ang=g, linger=2.4, tick=0.5, toss=arc("vial", 1.0, 0.1)) for a, g in ((4.0, -26), (5.6, 0), (4.0, 26), (2.8, 0))], [(1.4, 1.95, "out", 2.0)]),
    "ion_strike": move("이름 지우기", "qi_strike", 2.6, (0, 4.5), 3, 6, 5.0, [fan(0.95, 3.8, 100, 0.7, 0.78), spot(1.85, 2.1, 1.1, 0.85, at=1.8)], [(1.15, 1.75, "in", 1.4)]),
    # 재를 뒤집어쓴 순례자 하르
    "har_rake": move("재 긁어 오기", "qa_rake", 2.8, (0, 5), 3, 5, 4.0, [fan(1.0, 4.6, 100, 0.8, 0.8), line(1.7, 5.0, 1.4, 0.9, 0.78, "erupt")], [(0.6, 0.95, "in", 0.9), (1.45, 1.7, "out", 0.7)]),
    "har_pour": move("재 항아리 붓기", "qa_pour", 3.0, (0, 6), 2, 9, 1.5, [spot(round(1.2 + 0.2 * i, 2), 1.3, 0.6, 0.75, "erupt", at=2.9, ang=g, linger=2.6, tick=0.5, toss=arc(ROCK, 1.0, 0.1, glow=0.8, lift=1.2, out=0.8)) for i, g in enumerate((54, 18, -18, -54))], [(1.9, 2.5, "out", 1.4)]),
    "har_stoke": move("묻힌 불 들추기", "qa_stoke", 2.6, (1, 9), 3, 6, 3.0, [spot(1.15, 1.2, 0.8, 0.85, "erupt", at=2.4), spot(1.5, 1.4, 0.8, 0.85, "erupt", at=4.6), spot(1.85, 1.6, 0.9, 0.85, "erupt", at=6.8)], [(1.2, 1.8, "in", 1.2)]),
    # 갱도의 마지막 광부
    "rail_two": move("철길 메", "qm_two", 2.8, (0, 4.4), 3, 5, 3.5, [spot(1.15, 1.9, 1.0, 0.85, at=2.0), fan(1.95, 4.6, 110, 0.9)], [(0.7, 1.1, "in", 1.0), (1.35, 1.88, "in", 1.0)]),
    "rail_wheel": move("광차 바퀴 굴리기", "qm_wheel", 2.6, (3, 13), 3, 8, 3.0,
                       [spot(round(0.95 + 0.16 * i, 2), 1.1, 0.8, 0.85, at=a, **({"toss": arc("nm_t_wheel", 1.2, how="roll", path=[[round(0.16 * j, 2), b] for j, b in enumerate(WHEEL)])} if i == 0 else {})) for i, a in enumerate(WHEEL)], [(1.2, 1.7, "in", 1.4)]),
    "rail_golf": move("돌더미 쳐 날리기", "qm_golf", 2.6, (3, 12), 3, 7, 4.0, [spot(round(1.65 + 0.1 * i, 2), 1.4, 0.7, 0.85, on="player", scatter=0.4 + 1.7 * i, toss=arc(ROCK, 1.5, 0.2, lift=0.6)) for i in range(3)], [(1.8, 2.3, "in", 1.4)]),
    # 갑옷에 먹힌 로엔
    "roen_thrust": move("세 번 찌르기", "qr_thrust", 2.9, (0, 7), 3, 5, 5.0, [line(0.95, 5.5, 1.1, 0.6, 0.75), line(1.45, 5.5, 1.1, 0.6, 0.75), line(2.1, 7.0, 1.4, 0.9, 0.8)], lunges=[(0.8, 0.95, 0.6), (1.3, 1.45, 0.7), (1.92, 2.1, 1.8)]),
    "roen_knock": move("문 두드리기", "qr_knock", 3.0, (0, 99), 2, 11, 2.0, [spot(1.2, 2.4, 0.7, 0.9), ring(1.8, 2.4, 4.8, 0.7), ring(2.4, 4.8, 7.2, 0.7)], [(0.2, 0.9, "in", 1.6)]),
    "roen_bar": move("빗장 휘두르기", "qr_bar", 2.5, (0, 4.2), 3, 5, 4.0, [fan(1.0, 4.0, 110, 0.8), fan(1.7, 4.2, 110, 0.9)], [(0.6, 0.95, "in", 0.8), (1.2, 1.62, "in", 1.1)]),
    # 그물에 걸린 사공
    "ferry_row": move("노 젓기", "qo_row", 3.1, (0, 5), 3, 5, 3.5, [fan(0.95, 4.0, 90, 0.6, 0.78, ang=22), fan(1.6, 4.0, 90, 0.6, 0.78, ang=-22), fan(2.3, 4.6, 110, 0.9)], [(0.6, 0.93, "in", 0.9), (1.25, 1.58, "in", 0.9), (1.8, 2.25, "in", 1.3)]),
    "ferry_net": move("그물 던지기", "qo_net", 2.9, (2, 10), 3, 8, 5.0, [spot(1.25, 1.9, 0.4, 0.95, "erupt", on="player", toss=arc("net", 0.95, 0.8, how="net")), line(2.15, 6.0, 1.2, 1.0, 0.8)], lunges=[(1.97, 2.17, 3.0)]),
    "ferry_tide": move("물살 밀기", "qo_tide", 2.7, (0, 8), 2, 8, 3.0, [line(1.3, 7.5, 2.8, 0.9, 0.95)], [(0.95, 1.3, "in", 1.6)]),
    # 사슬을 먹은 자
    "link_burst": move("삼킨 사슬 토하기", "qk_burst", 3.0, (0, 6), 2, 8, 2.0, [line(1.2, 5.5, 1.1, 0.8, 0.9, "chainlash", ang=a) for a in (0, 90, 180, 270)] + [line(2.1, 5.5, 1.1, 0.8, 0.85, "chainlash", ang=a) for a in (45, 135, 225, 315)], [(0.2, 0.9, "in", 1.4)]),
    "link_ball": move("쇳덩이 메치기", "qk_ball", 2.6, (0, 5), 3, 5, 3.5, [spot(1.1, 1.7, 0.9, 0.82, at=2.4), spot(1.85, 2.0, 1.0, 0.82, at=3.6)], [(0.6, 1.05, "in", 0.9), (1.4, 1.8, "in", 1.0)]),
    "link_roll": move("사슬 감고 들이받기", "qk_roll", 2.5, (3, 9), 3, 7, 3.0, [line(1.25, 6.2, 1.9, 1.1, 0.95)], lunges=[(1.12, 1.52, 4.8)]),
}

ANIM = {m: v["anim"][0][1] for m, v in MOVES.items()}


def man(name, kind, tint, moves, relic, cap, held, build, lines, **k):
    a, b, c = moves
    bar = lambda *rows: [[[m, w] for m, w in r] for r in rows]
    return {"name": name, "relic": relic, "kind": kind, "tier": "minor", "moves": list(moves), "tint": tint, "build": build, "cap": cap, "held": held, "scale": 1.52,
            "lines": dict(zip(("spot", "half", "death"), lines)),
            "seq": {"gap": [1.0, 1.9], "phases": [{"at": 1.0, "name": "", "bar": bar([(a, 1)], [(b, 1)], [(a, 1), (b, 1)], [(c, 1)])},
                                                  {"at": 0.5, "name": "", "open": c, "gap": [0.8, 1.5], "bar": bar([(b, 1)], [(a, 1)], [(c, 1), (b, 1)])}]}, **k}


FOES = {
    "wall_palm": man("석축을 지키는 것", "warden", [0.86, 0.84, 0.78], ("palm_ask", "palm_bar", "palm_shut"), "permits", "lintel", "boom", dict(wide=1.06, tall=1.1, chest=1.1, hunch=-10, shoulder=0.06, skull=0.96),
                     ("허가증.", "허가 없음. 내보낼 수 없음. 치움.", "다음 사람."), scale=1.46),
    "debt_hard": man("외상꾼 하드", "raider", [0.92, 0.82, 0.62], ("hard_dust", "hard_spike", "hard_debt"), "sandsack", "goggle", "billspike", dict(wide=0.88, tall=0.98, hunch=22, side=8, cock=10, shoulder=-0.01, skull=1.02),
                     ("네 이름도 여기 있네. 갚을 게 없으면 몸으로 갚아.", "이자가 붙는 거 알지? 손가락부터 받는다!", "아직… 받을 게 남았는데…")),
    "coffin_man": man("관 끄는 자", "brute", [0.74, 0.76, 0.74], ("coffin_swing", "coffin_drop", "coffin_fall"), "coffin", "shroud", "lid", dict(wide=1.08, tall=1.04, chest=1.2, belly=1.06, hunch=28, side=-8, shoulder=0.06, skull=0.9),
                      ("키가 딱 맞겠다. 들어가라.", "비어 있으면 안 된다. 누구든 들어가야 해!", "그래… 내 자리였나."), scale=1.42, relic_fit=[0.0, 0.0, 0.78]),
    "tower_ion": man("탑의 서기 이온", "husk_priest", [0.78, 0.82, 0.92], ("ion_write", "ion_strike", "ion_ink"), "scrolls", "quills", "pen", dict(wide=0.82, tall=1.12, hunch=24, side=6, chin=16, skull=1.06),
                     ("탑에 오르는 자는 이름을 적는다. 나가는 칸은 없다.", "적힌 이름은 다 죽었다. 너만 틀리게 둘 수 없다!", "마지막 줄은… 내 이름으로…")),
    "ash_har": man("재를 뒤집어쓴 순례자 하르", "ash_husk", [0.8, 0.77, 0.74], ("har_rake", "har_stoke", "har_pour"), "ashurn", "ashbowl", "ashrake", dict(wide=0.9, tall=1.04, belly=0.84, chest=0.96, hunch=14, chin=4, shoulder=0.01, skull=0.98),
                   ("불씨가 여기 어디 있다. 네가 밟고 선 거 아니냐?", "너도 타면 불씨가 된다. 가만있어!", "식었구나. 다… 식었어."), body="foe_lamp_husk", relic_fit=[0.0, 0.0, 0.7]),
    "last_miner": man("갱도의 마지막 광부", "miner", [0.88, 0.8, 0.66], ("rail_two", "rail_golf", "rail_wheel"), "axle", "threelamp", "rail", dict(wide=1.18, tall=0.96, chest=1.28, belly=1.04, hunch=18, shoulder=0.09, skull=0.9),
                      ("교대냐? 아니면 못 나간다. 아무도 못 나가.", "내가 나가면 이 굴이 무너져. 너부터 묻어 주마!", "교대… 왔으면… 불 좀 켜…"), relic_fit=[0.0, 0.0, 0.86]),
    "fort_roen": man("갑옷에 먹힌 로엔", "garrison_husk", [0.76, 0.8, 0.88], ("roen_thrust", "roen_bar", "roen_knock"), "doorleaf", "lockface", "knocker", dict(wide=1.02, tall=1.14, chest=1.16, hunch=4, chin=10, shoulder=0.06, shrug=0.02, skull=0.88),
                     ("문 열어. 나 로엔이다. 왜 안 여는 거야.", "안에서 다 듣고 있잖아! 너희가 날 여기 버렸어!", "이제… 안 두드려도 되나."), relic_fit=[0.0, 0.0, 0.86]),
    "net_ferry": man("그물에 걸린 사공", "husk", [0.68, 0.8, 0.78], ("ferry_row", "ferry_net", "ferry_tide"), "hullribs", "net", "oar", dict(wide=1.0, tall=1.08, belly=1.18, chest=1.02, hunch=14, side=10, cock=-10, shoulder=0.03, skull=1.0),
                     ("태워 줄게. 다들 아래에 있어. 한 자리 비었거든.", "발버둥 치지 마라. 그럴수록 더 감긴다!", "배가… 뜬다…"), body="foe_rune_ash", relic_fit=[0.0, 0.0, 0.86]),
    "link_eater": man("사슬을 먹은 자", "thrall", [0.84, 0.76, 0.7], ("link_ball", "link_roll", "link_burst"), "coils", "chainmaw", "chainball", dict(wide=1.14, tall=0.94, belly=1.6, chest=1.04, hunch=10, chin=-4, shoulder=0.02, skull=1.04),
                      ("이거 삼키면 풀어 준댔어. 아직 남았어. 너도 먹어.", "배가 찢어져… 네가 대신 삼켜!", "이제… 안 묶였다…"), body="foe_rune_host", relic_fit=[0.0, 0.0, 0.86]),
}


# 몸에 박힌 룬 하나: [룬, 뼈, 자리(쉬는 자세 뼈대 좌표 — 위 +Y, 앞 +Z, 왼쪽 +X), [위로 젖힘, 왼쪽으로 돌림], 크기]. 룬은 그 사람의 싸움을 따른다(assets/runes).
HEARTS = {
    "wall_palm": ["endure", "Head", [0.0, 2.0, 0.24], [30, 0], 0.27],       # 길을 막고 버틴다
    "debt_hard": ["hunt", "spine_03", [0.0, 1.44, 0.28], [45, 0], 0.26],       # 빚진 사람을 쫓는다
    "coffin_man": ["awaken", "spine_03", [0.30, 1.62, 0.08], [70, 25], 0.25],      # 관 속에서 깨어난 것
    "tower_ion": ["runelight", "spine_03", [0.0, 1.40, 0.30], [45, 0], 0.22],      # 글로 룬빛을 적는다
    "ash_har": ["lamp", "spine_03", [0.0, 1.34, 0.32], [45, 0], 0.23],       # 꺼진 불씨를 되살리려 한다
    "last_miner": ["riposte", "spine_03", [-0.34, 1.56, 0.02], [75, -30], 0.25],      # 돌더미를 받아친다
    "fort_roen": ["echo", "spine_03", [-0.16, 1.50, 0.26], [50, -15], 0.25],     # 두드린 소리가 되돌아온다
    "net_ferry": ["sweep", "spine_03", [0.0, 1.44, 0.28], [45, 0], 0.27],      # 물살로 쓸어 간다
    "link_eater": ["chain", "spine_02", [0.06, 1.24, 0.30], [55, 0], 0.27],     # 삼킨 사슬이 배 속에서 탄다
}


def main():
    bal = json.loads(BAL.read_text())
    n = bal["named"]
    n["moves"].update(MOVES)
    for k, f in FOES.items():   # 몸가짐·걸음·동작 표는 anim/named_anims.py가 넣은 것을 지킨다
        n["foes"][k] = {**{q: v for q, v in n["foes"].get(k, {}).items() if q in ("manner", "gaits", "anims")}, **f, "heart": HEARTS[k]}
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(FOES), "명 ·", len(MOVES), "기술")


if __name__ == "__main__":
    main()
