#!/usr/bin/env python3
"""이미 서 있는 이름 있는 적에게 기술을 하나씩 더 준다(g1.3.642·643, 시트 05 「보스패턴」의 기획 줄).

  python3 tools/named_more.py        # game 폴더에서. 되풀이해 돌려도 같다. named_steps.py 바로 앞
성훈 님 12-22 「네임드봅들의 공격패턴도 더 많으면 좋겠는데」. 동작 = tools/anim/own_clips_d.gd, 소리 = tools/audio/r_named.py.
새 칸: slow = 맞으면 발이 무거워지는 몫(남은 자리는 밟고 있는 동안), brace = [시작, 끝, 막는 각, 받는 몫] 그동안 앞을 막는다,
same = 앞 판정의 겨눔을 그대로 쓴다(초침·되돌아오는 톱니). 네드는 정해진 차례(seq)로 싸워 그 차례에도 넣는다.
"""
import json

from named_cast import BAL, ROCK
from named_wanderers import arc, fan, line, move, spot


def topple(mesh, size, out, hold=1.1):
    """세워진 것이 겨눈 쪽으로 넘어간다: out = 밑동이 선 자리(m)."""
    return {"mesh": mesh, "how": "topple", "size": size, "out": out, "hold": hold}


def arrow():
    return {"mesh": "arrow", "how": "pluck", "size": 1.5, "hold": 0.24}


def gear(ang, out, back):
    """굴러가는 톱니: out·back = 첫 판정부터 초. back이 있으면 벽에서 튕겨 돌아온다."""
    return dict(ang=ang, toss={"mesh": "nm_t_wheel", "how": "roll", "size": 1.35, "hold": 0.0, "start": 1.0, "path": [[out * 0.5, 6.5], [out, 12.5], [out + 0.05 if back is None else back, 12.5 if back is None else 0.8]]})


EMBER = dict(glow=0.9, lift=0.3, out=0.6)
# 기술: (쓰는 사람, 자료)
MORE = {
    "well_spill": ("bw_well", move("두레박 물 끼얹기", "nw_spill", 2.4, (0, 5), 3, 7, 4.0, [fan(1.1, 4.5, 90, 0.6, 0.85, "splash"), spot(1.5, 1.7, 0.3, 1.0, "splash", at=3.2, linger=2.5, tick=0.6, slow=0.25)], [(0.1, 0.55, "in", 0.9), (1.55, 2.05, "out", 1.0)])),
    "hana_push": ("bw_hana", move("담판 앞세워 밀고 넘어뜨리기", "nh_push", 2.8, (2, 9), 3, 7, 3.0, [line(1.2, 5.0, 2.2, 0.8, 0.9), spot(2.0, 1.8, 0.9, 0.75, at=2.2, toss=topple("bw_leaf", 0.8, 0.5))], lunges=[(0.95, 1.25, 4.0)])),
    "torv_ember": ("bw_torv", move("불씨 밟아 흩뜨리기", "nt_ember", 2.7, (0, 5), 2, 9, 3.0, [spot(1.1, 2.3, 0.9, 0.9)] + [spot(1.95, 1.3, 0.6, 0.85, "erupt", at=4.4, ang=a, toss=arc(ROCK, 1.0, 0.15, **EMBER)) for a in (-50, 0, 50)], [(1.55, 2.0, "in", 0.8)])),
    "rok_scale": ("bw_rok", move("저울 접시 기울이기", "nr_scale", 2.8, (1, 7), 2, 9, 3.0, [spot(1.15, 1.5, 0.5, 0.85, at=3.0, ang=-50, toss=arc("nm_t_stone", 1.5, 0.5, how="drop")), spot(2.05, 2.7, 1.0, 1.15, at=3.0, ang=45, toss=arc("nm_t_stone", 2.8, 0.8, how="drop"))], [(0.1, 0.7, "left", 1.2)])),
    "berka_cart": ("bw_berka", move("고철 수레 밀어 엎기", "nb_cart", 3.0, (3, 11), 3, 9, 2.5, [line(1.35, 8.0, 2.4, 0.9, 1.0, toss={"mesh": "mine_cart", "how": "cart", "size": 1.35, "start": 1.3, "path": [[0.2, 7.0], [0.85, 9.4]]}), spot(2.2, 2.7, 0.7, 0.95, at=9.2)], [(1.55, 1.9, "in", 0.8)])),
    "scrap_hunch": ("bw_scrap", move("방패 속에 웅크렸다 벌리기", "nd_hunch", 3.0, (0, 4), 3, 8, 3.0, [spot(2.1, 2.8, 1.0, 1.3)], [(0.05, 0.4, "in", 0.8)]) | {"brace": [0.4, 2.0, 150, 0.3]}),
    "harok_butt": ("bw_harok", move("나팔 자루로 치고 불기", "nk_butt", 2.7, (0, 4), 3, 6, 4.0, [spot(1.05, 1.7, 0.7, 0.8, at=1.6), line(1.9, 8.0, 2.4, 0.9, 0.85, "roar")], [(0.1, 0.8, "in", 1.4), (1.2, 1.5, "out", 0.6)])),
    "gnaw_spit": ("bw_gnaw", move("씹던 돌 뱉어 내기", "ng_spit", 2.2, (2, 8), 3, 6, 4.0, [fan(1.15, 7.5, 50, 0.8, 0.85, "erupt", toss=arc(ROCK, 1.3, 0.1, how="slide", glow=0.5, path=[[0.3, 7.0]]))], [(0.1, 0.8, "right", 1.4)])),
    "deed_shelf": ("bw_deed", move("문서장 둘 넘어뜨리기", "nf_shelf", 3.2, (0, 7), 2, 13, 2.5, [fan(1.4, 5.6, 120, 0.9, 1.1, "slam", ang=60, toss=topple("ab_shelf", 1.7, 1.5)), fan(2.4, 5.6, 120, 1.0, 1.05, "slam", ang=-60, toss=topple("ab_shelf", 1.7, 1.5))], [(0.1, 0.9, "in", 1.2)]) | {"phase": 2}),
    # g1.3.643
    "seon_turn": ("bw_seon", move("구령 맞춰 뒤로 돌기", "ne_turn", 2.6, (0, 4), 3, 7, 3.0, [fan(1.6, 4.6, 120, 1.0, 1.15)], [(1.3, 1.6, "in", 1.0)])),
    "lian_pull": ("bw_lian", move("꽂힌 화살 되뽑기", "nl_pull", 2.6, (2, 11), 3, 7, 3.0, [spot(t, 1.4, 0.6, 0.85, at=a, toss=arrow(), **({"same": True} if i else {})) for i, (t, a) in enumerate(((1.1, 9.0), (1.45, 6.7), (1.8, 4.4), (2.15, 2.1)))])),
    "wind_hand": ("bw_wind", move("초침 다섯 칸 돌리기", "nz_hand", 3.2, (0, 8), 3, 7, 3.0, [line(round(1.1 + 0.3 * i, 2), 7.5, 1.2, 0.6, 0.85, "rune_beam", ang=a, **({"same": True} if i else {})) for i, a in enumerate((-60, -30, 0, 30, 60))], [(0.1, 0.8, "in", 1.0)])),
    "wind_gear": ("bw_wind", move("굴린 톱니 되돌아오기", "nz_gear", 3.6, (3, 14), 3, 9, 2.5, [line(1.2, 13.0, 1.5, 0.7, 0.9, **gear(-15, 0.55, 1.75)), line(1.9, 13.0, 1.5, 0.7, 0.85, same=True, **gear(15, 0.55, None)), line(2.8, 13.0, 1.5, 0.9, 1.0, ang=-15, same=True)])),
    "wind_dial": ("bw_wind", move("풀린 시계판 쓸기", "nz_dial", 5.7, (0, 99), 2, 16, 2.0, [fan(t, 8.0, 90, k, lead, "rune_beam", ang=a, **({"same": True} if a else {})) for t, a, lead, k in ((1.4, 0, 1.1, 0.8), (2.15, 90, 1.0, 0.8), (2.8, 180, 0.9, 0.8), (3.35, 270, 0.85, 1.0))], [(0.1, 0.85, "in", 1.4)]) | {"phase": 2}),
    "oth_whistle": ("bw_oth", move("개 셋 가로질러 부르기", "ho_whistle", 3.0, (3, 15), 2, 11, 3.0, [line(1.6, 14.0, 1.4, 0.5, 1.2, "bite", at=-7.0, ang=a, on="player", shade={"as": "chain_hound", "size": 1.5}) for a in (0, 60, 120)], [(0.1, 0.9, "out", 1.6)])),
    "order_unfold": ("bw_order", move("접은 명령 되펴기", "nu_unfold", 3.6, (0, 9), 2, 12, 3.0, [line(1.2, 9.0, 1.6, 0.6, 0.9), line(2.0, 9.0, 1.6, 0.7, 0.9, ang=-20), line(2.0, 9.0, 1.6, 0.7, 0.9, ang=20), spot(2.9, 2.5, 1.0, 1.0)], [(0.1, 0.8, "in", 1.2), (2.1, 2.7, "in", 1.4)])),
    "sn_cans": ("lv_sien", move("빈 유리통 차서 굴리기", "sx_cans", 2.8, (2, 11), 3, 6, 3.0, [line(round(1.1 + 0.4 * i, 2), 10.0, 1.4, 0.6, 0.85, ang=a, toss={"mesh": "vial", "how": "roll", "size": 2.2, "rad": 0.105, "start": 0.9, "path": [[0.2, 4.0], [0.4, 8.0], [0.6, 10.5]]}, **({"same": True} if i else {})) for i, a in enumerate((-24, 0, 24))], [(1.95, 2.4, "out", 1.4)])),
    "bh_scabbard": ("lv_berhan", move("칼집으로 재고 물러서며 베기", "bk_scab", 2.7, (0, 4), 3, 6, 4.0, [line(0.95, 3.6, 1.8, 0.5, 0.8), fan(1.8, 4.8, 120, 0.9, 0.85)], [(0.1, 0.75, "in", 1.0), (1.2, 1.6, "out", 2.0)])),
    "ned_interest": ("xbow_ned", move("이자 붙여 다시 쏘기", "xn_twice", 2.8, (0, 14), 3, 8, 3.0, [line(1.05, 14.0, 0.9, 0.4, 0.8), line(2.1, 14.0, 2.8, 1.1, 1.05, same=True)])),
}


def main() -> None:
    bal = json.loads(BAL.read_text())
    named = bal["named"]
    for key, (foe, m) in MORE.items():
        named["moves"][key] = m
        own = named["foes"][foe]["moves"]
        if key not in own:
            own.append(key)
    bar = named["foes"]["xbow_ned"]["seq"]["phases"][0]["bar"]
    if [["ned_interest", 1]] not in bar:
        bar.append([["ned_interest", 1]])
    BAL.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n")
    print(len(MORE), "기술을 더함")


if __name__ == "__main__":
    main()
