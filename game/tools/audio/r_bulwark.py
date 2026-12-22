"""외성 보루 이름 있는 적의 공격 소리(g1.3.328).

원재료 녹음을 새로 굽지 않고, 게임에 이미 든 소리를 공격이 닿는 때(balance named.moves strikes.t)에 맞춰 엮는다.
휘두름은 닿기 0.22초 앞, 부딪힘은 닿는 때. 공격 시간을 고치면 이 파일을 다시 돌리면 된다.

  python3 tools/audio/r_bulwark.py          # game/ 에서. numpy·ffmpeg만 있으면 됨. 뒤에 orban_ 처럼 적으면 그 이름만
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SR = 48000
BANK = os.path.join(ROOT, "data", "sound_bank.json")

SWING, SHIELD, HUSK, RAID, BOW, XBOW = "tell/swing", "enemy/faceless_shield/attack", "enemy/garrison_husk/attack", "enemy/raider/attack", "enemy/garrison_archer/attack", "enemy/xbow/attack"
METAL, STONE, WOOD, FLESH = "hit/blade_metal", "hit/blade_stone", "hit/blade_wood", "hit/blade_flesh"
GROUND, RUB, HEAVY = "tell/ground", "interact/rubble_hit", "interact/rubble_break"
CHAIN, PAPER, HORN = "boss/move_chain_hook", "camp/oath_on", "world/watch_horn"
VH, VS, VR, VW = "enemy/garrison_husk/vo_", "enemy/faceless_shield/vo_", "enemy/raider/vo_", "enemy/warden/vo_"

# 공격 → (설명, 첫소리[(때, 소리, 크기, 음높이)], 닿을 때마다[(닿기에서 몇 초, 소리, 크기, 음높이)])
R = {
    "bw_chop": ("로크 쇠지레 두 번: 짧은 쇠 휘두름 + 돌바닥을 치는 쇠", [(0, VR + "attack", .5, 0)], [(-.22, SWING, .7, 1), (0, METAL, .7, -3)]),
    "bw_weight": ("로크 저울추 던지기: 던지는 숨 → 추가 돌에 떨어짐", [(.3, VR + "attack", .5, -1), (.55, SWING, .6, 2)], [(0, METAL, .9, -8), (.02, RUB, .7, -3)]),
    "bw_pry": ("담판 젖히기: 돌판 셋이 차례로 들렸다 엎어짐", [(.2, VR + "attack", .5, -2), (.5, "world/stone_door", .5, 3)], [(0, RUB, .9, -2), (.03, GROUND, .6, -2)]),
    "bw_yank": ("하나 걸어서 당기기: 쇠갈고리 나감 → 끌려와 부딪힘", [(.1, VR + "attack", .5, 1)], [(-.2, SWING, .7, 0), (0, METAL, .8, 2), (.05, RUB, .5, 0)]),
    "bw_haul": ("베르카 쇠사슬 당기기: 사슬이 날아가 걸림 → 땅을 침", [(.5, CHAIN, .9, -2)], [(0, METAL, .7, -5), (.02, GROUND, .6, -3)]),
    "bw_scrap_rain": ("베르카 고철 쏟기: 쇠판 셋이 쏟아져 떨어짐", [(.2, VR + "spot", .4, -4)], [(-.2, SWING, .4, -4), (0, METAL, .9, -6), (.06, "loot/drop_metal", .9, -5)]),
    "bw_dogs": ("오스 개 이름 부르기: 부르는 목소리 → 짖으며 달려옴", [(.1, VR + "spot", 1, 2), (1.0, "enemy/beast/vo_spot", .8, 1), (1.35, "enemy/beast/vo_attack", .6, 2)], []),
    "bw_pair": ("오스 두 대 메겨 쏘기: 시위 둘", [(.1, "enemy/xbow/vo_attack", .4, 0)], [(0, XBOW, 1, 0)]),
    "oth_heel": ("오스 발로 밀고 쏘기: 뒤로 뛰는 발 → 시위 둘", [(.3, "hero/land_stone", .8, 0)], [(0, XBOW, 1, 1)]),
    "well_thrust": ("우물가 찌르기: 긴 창이 나감", [(.2, VH + "attack", .5, 0)], [(-.15, SWING, .8, 2), (0, METAL, .6, 1)]),
    "well_bucket": ("두레박 휘두르기: 젖은 나무통이 크게 한 바퀴", [(.2, VH + "attack", .4, -2)], [(-.35, SWING, .7, -5), (-.1, SWING, .8, -3), (0, WOOD, .9, -4)]),
    "bw_plate": ("도막 방패째 들이받기: 쇠판 걸친 몸이 부딪힘", [(.3, "loot/drop_metal", .5, -4), (.4, "enemy/slaver/vo_attack", .5, 0)], [(-.1, SWING, .5, -4), (0, METAL, 1, -7), (.02, GROUND, .5, 0)]),
    "bw_plate_slam": ("도막 방패 내려찍기: 쇠판이 바닥을 때려 울림", [(.2, "enemy/slaver/vo_attack", .5, -2)], [(0, METAL, 1, -9), (.02, GROUND, .8, -2), (.12, "loot/drop_metal", .5, -6)]),
    "deed_seal": ("파수장 봉인 도장: 도장이 돌에 찍힘", [(.2, VS + "attack", .5, -2)], [(-.2, SWING, .5, -3), (0, STONE, 1, -7), (.02, GROUND, .8, -3)]),
    "deed_guard": ("파수장 문서함 앞을 막다: 방패를 세움 → 크게 밀어냄", [(.1, SHIELD, .6, -3)], [(-.2, SWING, .8, -3), (0, METAL, .9, -6)]),
    "deed_pages": ("파수장 낱장 날리기: 마른 낱장이 부채로 날아감", [(.2, "world/record_read", .9, 0), (.7, "world/record_read", .7, 3)], [(-.1, SWING, .5, 6)]),
    "deed_list": ("파수장 빠진 이름 부르기: 쉰 목소리가 이름을 부를 때마다 바닥이 터짐", [(.1, VS + "spot", .8, -3), (1.9, VS + "idle", .8, -3)], [(0, RUB, .8, -3), (.01, GROUND, .6, 0)]),
    "bw_salute": ("세온 경례하고 찌르기: 뒤꿈치를 붙임 → 창이 길게 나감", [(.15, "hero/land_stone", .9, 3), (.3, VH + "spot", .5, 0)], [(-.18, SWING, .9, 1), (0, METAL, .7, 0)]),
    "seon_front": ("세온 앞으로 나란히: 창대를 휘두르고 한 발 내딛어 찍음", [(.2, VH + "attack", .4, 1)], [(-.2, SWING, .8, 0), (0, STONE, .7, -2)]),
    "bw_log": ("토르 젖은 장작 던지기: 나무가 날아와 구름", [(.3, VH + "attack", .5, -1), (.6, SWING, .5, -2)], [(0, WOOD, 1, -5), (.15, WOOD, .5, -2), (.25, "camp/ember_offer", .4, -3)]),
    "torv_drag": ("토르 장작단 끌어 넘기기: 장작 셋이 차례로 엎어짐", [(.2, VH + "attack", .5, -3)], [(0, WOOD, .9, -6), (.04, GROUND, .4, 0)]),
    "bw_count": ("리안 하나, 둘, 셋: 셋을 세며 쏘고 한 박자 쉬어 마지막", [(.2, "enemy/garrison_archer/vo_idle", .5, 0), (2.4, "enemy/garrison_archer/vo_attack", .7, 0)], [(0, BOW, 1, 0)]),
    "bw_nock": ("리안 발밑에 꽂기: 살 둘이 떨어져 박힘", [(.3, BOW, .8, 0)], [(0, "hit/arrow_stone", 1, 0)]),
    "lian_gap": ("리안 거리 벌리고 세 갈래: 물러서는 발 → 시위 셋이 한꺼번에", [(.3, "hero/land_stone", .7, 1)], [(0, BOW, 1, -1), (.02, BOW, .7, 1)]),
    "capt_sweep": ("부관 창대 쓸기: 긴 창대가 낮게 쓸고 지나감", [(.2, VS + "attack", .4, 0)], [(-.3, SWING, 1, -4), (0, METAL, .5, -3)]),
    "order_fold": ("부관 명령서 접기: 종이 접히는 소리 → 두 줄이 모이고 한가운데로", [(.1, "world/record_read", .8, 1), (1.3, VS + "attack", .5, 0)], [(-.12, SWING, .7, 1), (0, STONE, .7, -1)]),
    "bw_call_up": ("부관 근무자 호출: 창대로 바닥을 두 번 → 방패 부딪히는 소리", [(.5, STONE, .9, -4), (.85, STONE, .9, -4)], [(0, VS + "spot", .9, 0), (.25, SHIELD, .6, 0), (.45, SHIELD, .6, 2)]),
    "halb_edge": ("파수장 방패 모서리 두 번: 쇠 모서리가 좌우로", [(.2, VS + "attack", .4, 1)], [(-.2, SWING, .7, -1), (0, SHIELD, .9, -2)]),
    "bw_roll": ("하록 당직 호명: 이름을 부를 때마다 발밑이 울림, 셋째가 가장 큼", [(.3, VS + "spot", .8, -5), (1.0, VS + "idle", .7, -5), (1.6, VS + "attack", .8, -5)], [(0, STONE, .8, -6), (.01, GROUND, .8, -2)]),
    "harok_turn": ("하록 반 바퀴 교대: 방패를 휘둘러 왼쪽, 다시 오른쪽", [(.2, VS + "attack", .5, -4)], [(-.28, SWING, 1, -5), (0, SHIELD, .8, -5)]),
    "harok_press": ("하록 방패로 밀고 가기: 무거운 발 셋 → 방패가 부딪힘", [(.5, "enemy/warden/step", .8, 0), (.8, "enemy/warden/step", .9, 0), (1.08, "enemy/warden/step", 1, 0)], [(0, SHIELD, 1, -6), (.01, METAL, .8, -8)]),
    "harok_all": ("하록 당직자 전원 집합: 짧은 나팔 → 활 든 근무자가 나섬", [(.15, HORN, .7, 5), (.6, VS + "spot", .7, -5)], [(.1, SHIELD, .6, 0), (.35, "enemy/garrison_archer/vo_spot", .6, 0)]),
    "bw_last_bell": ("하록 근무 끝 종: 쇠판을 세 번 쳐 울림이 고리로 번짐", [(.2, VS + "attack", .7, -6)], [(0, METAL, 1, -12), (.01, GROUND, .8, -4), (.05, "tell/rune_hold", .4, -5)]),
    "bw_dig_out": ("구스 담 밑에서 파고들기: 땅속을 긁다가 셋이 터져 나옴", [(.1, "boss/move_burrow", .7, 1)], [(0, HEAVY, .6, 0), (.01, GROUND, .5, 1)]),
    "gnaw_spade": ("구스 흙 퍼 끼얹기: 삽이 흙을 뜸 → 흙이 쏟아짐, 두 번", [(.4, RUB, .6, 3)], [(-.2, SWING, .7, -1), (0, "hero/land_gravel", 1, -2), (.08, "hero/step_gravel_run", 1, -1)]),
    # 첫 초소의 봉화지기 오르반(g1.3.329, 대본 q_m02b)
    "orban_pot": ("오르반 불 냄비 던지기: 쇠 냄비를 들어 올림 → 돌에 떨어지고 불이 번짐", [(.25, VH + "attack", .5, -2), (.5, METAL, .4, 4), (.75, SWING, .5, -2)], [(0, METAL, .8, -4), (.05, "camp/ember_offer", .7, -4)]),
    "orban_three": ("오르반 불 셋: 외치는 목소리 → 냄비 셋이 차례로 떨어짐", [(.1, VH + "spot", .9, -3), (.6, METAL, .5, 3), (.8, METAL, .5, 4), (1.0, METAL, .5, 5)], [(0, METAL, .8, -4), (.05, "camp/ember_offer", .7, -4)]),
    "orban_hook": ("오르반 걸이 휘두르기: 긴 쇠걸이가 크게 돎", [(.2, VH + "attack", .5, -2)], [(-.25, SWING, .9, -3), (0, METAL, .7, -2)]),
    "orban_two": ("오르반 불 둘: 쇠 냄비를 두 번 두드려 멈추라고 알림", [(.4, METAL, .9, 0), (.8, METAL, .9, 0)], [(0, GROUND, .5, -2)]),
    "bw_crank": ("태엽 두 바퀴: 톱니 걸리는 소리가 빨라지다 크게 두 번 돎", [(.2, METAL, .4, 6), (.45, METAL, .4, 6), (.65, METAL, .4, 7), (.8, METAL, .4, 7), (.92, METAL, .4, 8)], [(-.25, SWING, 1, -6), (0, METAL, .8, -9)]),
    "bw_spring": ("튀어 나간 태엽: 쇠줄이 핑 튀어 네 갈래로, 두 번", [(.3, METAL, .5, 5), (.6, METAL, .5, 6)], [(-.05, "loot/drop_metal", .9, 4), (0, SWING, .7, 5), (.03, METAL, .6, 3)]),
}


def load(path: str, semis: float) -> np.ndarray:
    rate = int(SR * 2 ** (-semis / 12.0))   # 음높이를 바꾸면 길이도 함께 바뀐다(녹음기를 빨리 돌리듯)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    moves = json.load(open(os.path.join(ROOT, "data", "balance.json"), encoding="utf-8"))["named"]["moves"]
    only = sys.argv[1] if len(sys.argv) > 1 and __name__ == "__main__" else ""   # 하나만 더할 때: r_bulwark.py orban_
    for mv, (desc, head, each) in R.items():
        if not mv.startswith(only):
            continue
        m = moves[mv]
        hits = sorted({round(float(s["t"]), 2) for s in m["strikes"]})
        parts = list(head)
        for n, t in enumerate(hits):
            k = 1.0 if len(hits) == 1 else 0.8 + 0.2 * n / (len(hits) - 1)   # 마지막이 가장 크다
            parts += [(max(t + dt, 0.0), sid, g * k, semi) for dt, sid, g, semi in each]
        files = []
        for i in range(2):
            out = np.zeros(int((float(m["time"]) + 1.2) * SR), np.float32)
            for j, (t, sid, g, semi) in enumerate(parts):
                src = snd[sid]["files"]
                x = load(os.path.join(ROOT, src[(i + j) % len(src)].replace("res://", "")), semi + (0.4 if i else 0.0))
                x = x / max(float(np.abs(x).max()), 1e-4) * g * 0.6
                a = int(t * SR)
                x = x[: max(len(out) - a, 0)]
                out[a:a + len(x)] += x
            loud = float(np.sqrt(np.mean(out[np.abs(out) > 0.02] ** 2))) if np.any(np.abs(out) > 0.02) else 1.0
            out = np.tanh(out * (0.16 / loud))   # 다른 보스 기술과 같은 크기
            end = int(np.nonzero(np.abs(out) > 0.001)[0][-1]) + 1
            out = out[:end]
            f = min(int(0.08 * SR), len(out))
            out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
            rel = "assets/audio/boss/move_%s/%d.ogg" % (mv, i)
            path = os.path.join(ROOT, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", path], input=out.astype(np.float32).tobytes(), check=True)
            files.append("res://" + rel)
        snd["boss/move_" + mv] = dict(files=files, bus="SFX", vol=0, pitch=0.03, max=1, pos=True, loop=False, dist=40, cat="boss", desc=desc)
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("엮음", len(R), "· 전체", bank["count"], "종", bank["files"], "개")


if __name__ == "__main__":
    main()
