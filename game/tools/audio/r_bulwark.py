"""외성 보루 이름 있는 적의 공격 소리(g1.3.336).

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

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # -I로 돌려도 옆 파일을 찾게
from r_named import N  # noqa: E402
from r_lord import P as LORD  # noqa: E402
from r_eater import P as EATER  # noqa: E402
from r_priest import P as PRIEST  # noqa: E402
from r_lamp import P as GULPER  # noqa: E402
from r_ember import P as EMBER  # noqa: E402
from r_hive import P as HIVE  # noqa: E402
from r_warden import P as WARDEN  # noqa: E402
from r_kinan import P as KINAN  # noqa: E402
from r_carry import P as CARRIER  # noqa: E402
from r_ice import P as MENDER  # noqa: E402
from r_bargon import P as MOURNER  # noqa: E402
from r_rust import P as BROOD  # noqa: E402
from r_cis import P as CIS  # noqa: E402
from r_hold import P as HOLD  # noqa: E402
from r_post import P as POST  # noqa: E402
from r_cog import P as COG  # noqa: E402
from r_plinth import P  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SR = 48000
BANK = os.path.join(ROOT, "data", "sound_bank.json")

SWING, SHIELD, HUSK, RAID, BOW, XBOW = "tell/swing", "enemy/faceless_shield/attack", "enemy/garrison_husk/attack", "enemy/raider/attack", "enemy/garrison_archer/attack", "enemy/xbow/attack"
METAL, STONE, WOOD, FLESH = "hit/blade_metal", "hit/blade_stone", "hit/blade_wood", "hit/blade_flesh"
GROUND, RUB, HEAVY = "tell/ground", "interact/rubble_hit", "interact/rubble_break"
CHAIN, PAPER, HORN = "boss/move_chain_hook", "camp/oath_on", "world/watch_horn"
VH, VS, VR, VW = "enemy/garrison_husk/vo_", "enemy/faceless_shield/vo_", "enemy/raider/vo_", "enemy/warden/vo_"

LC, LD = "enemy/levy_chief/vo_", "enemy/levy_draw/vo_"

_STEP = "enemy/warden/step"
_RUSH = [(-.45, _STEP, .8, -2), (-.25, _STEP, .9, -2), (0, SHIELD, 1, -6), (.01, METAL, .8, -8), (.03, GROUND, .7, -2)]
_SLAM = [(-.15, SWING, .7, -8), (0, HEAVY, .9, -4), (.02, GROUND, 1, -4)]
_CRACK = [(-.2, SWING, .7, -6), (0, RUB, .9, -2), (.02, GROUND, .6, -2)]
_ERUPT = [(0, HEAVY, 1, -5), (.05, RUB, .8, -3), (.1, GROUND, .9, -3)]
_RING = [(0, METAL, 1, -10), (.02, "tell/rune_hold", .4, -5)]
_PUSH = [(-.3, "enemy/move_drag", .8, -3), (0, SHIELD, .8, -6), (.02, GROUND, .7, -2)]
# 닿는 때의 fx → 그때 소리 (「*」 = 그 밖)
DRAL_DOOR = {"swipe": [(-.25, SWING, .9, -7), (0, WOOD, .8, -6), (.01, METAL, .4, -9)], "slam": _SLAM, "rush": _RUSH,
             "crack": _CRACK, "erupt": _ERUPT, "ring": _RING, "*": _PUSH}
DRAL_BAR = dict(DRAL_DOOR, swipe=[(-.25, SWING, 1, -6), (0, METAL, .8, -7)])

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
    "capt_sweep": ("부관 문짝 걷고 베기: 긴 칼이 낮게 베고 지나감", [(.2, VS + "attack", .4, 0)], [(-.3, SWING, 1, -4), (0, METAL, .5, -3)]),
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
    "bw_crank": ("태엽 두 바퀴: 톱니 걸리는 소리가 빨라지다 크게 두 번 돎", [(.2, METAL, .4, 6), (.45, METAL, .4, 6), (.65, METAL, .4, 7), (.8, METAL, .4, 7), (.92, METAL, .4, 8)], [(-.25, SWING, 1, -6), (0, METAL, .8, -9)]),
    # g1.3.467: 다른 스레드가 남의 소리를 빌려 은행에만 적어 둔 31가지(전체 굽기에서 사라짐) → 공격 박자에 맞춘 제 소리로
    "bren_chain": ("브렌 사슬 휘돌리기: 사슬 풀림 → 휘두름 → 쇠 부딪힘", [(.1, "enemy/move_chain", .8, 0), (.5, CHAIN, .6, 0)], [(-.25, SWING, .8, -2), (0, METAL, .9, -4), (.03, "enemy/move_chain", .6, 2)]),
    "elda_beg": ("엘다 매달리기: 쉰 목소리로 빌며 다가와 손톱으로 할큄", [(.1, "enemy/husk/vo_spot", .8, 3), (.6, "enemy/husk/vo_idle", .6, 3)], [(-.15, SWING, .5, 4), (0, FLESH, .7, 2)]),
    "elda_glass": ("엘다 등불 유리 깨기: 등불을 내던져 유리가 깨지며 조각이 흩어짐", [(.2, "enemy/husk/vo_attack", .6, 3), (.6, SWING, .5, 2)], [(0, "hit/blade_crystal", .7, 4), (.03, RUB, .4, 3)]),
    "elda_stumble": ("엘다 비틀거리며 세 번: 넘어질 듯 발을 끌다 손톱이 셋", [(.2, "enemy/husk/vo_attack", .6, 3), (.5, "enemy/move_drag", .6, 0)], [(-.15, SWING, .6, 3), (0, FLESH, .7, 2), (.02, "enemy/step_husk", .6, 0)]),
    "fh_burst": ("굶주린 우두머리 덮치기: 낮게 웅크렸다가 튀어 올라 물어뜯음", [(.4, "enemy/beast_alpha/vo_idle", .6, -2), (1.0, "enemy/step_paw", .8, -2), (1.25, "enemy/step_paw", .9, -2)], [(-.1, "enemy/beast_alpha/vo_attack", .9, -1), (0, "boss/move_cp_bite", .8, 0), (.02, FLESH, .7, -2)]),
    "fh_gnash": ("굶주린 우두머리 네 번 물기: 이빨이 맞부딪히며 넷", [(.2, "enemy/beast_alpha/vo_spot", .6, -2)], [(-.1, "enemy/beast_alpha/vo_attack", .6, 0), (0, "boss/move_cp_bite", .8, 0), (.02, FLESH, .5, -1)]),
    "fh_gorge": ("굶주린 우두머리 뜯어먹기: 쓰러진 것을 뜯는 젖은 소리와 낮은 으르렁", [(.2, "enemy/beast_alpha/vo_idle", .7, -3), (1.0, FLESH, .6, -5), (1.8, FLESH, .6, -4), (2.6, "enemy/beast_alpha/vo_idle", .6, -2), (3.2, FLESH, .5, -5)], []),
    "gm_charge": ("뿔짐승 우두머리 돌진: 울부짖음 → 발굽 질주 → 들이받음, 두 번", [(.1, "enemy/beast_alpha/vo_spot", .8, -3), (.6, "enemy/step_paw", .8, -3), (.85, "enemy/step_paw", .9, -3), (1.1, "enemy/step_paw", 1, -3)], [(0, "enemy/beast_alpha/attack", .9, -3), (.02, GROUND, .8, -2)]),
    "gm_drive": ("뿔짐승 우두머리 밀어붙이기: 오래 땅을 긁으며 밀다 끝에 크게 들이받음", [(.2, "enemy/beast_alpha/vo_spot", .8, -4), (.8, "enemy/move_drag", .7, -3), (1.6, "enemy/move_drag", .7, -3), (2.4, "enemy/move_drag", .8, -3)], [(0, "enemy/beast_alpha/attack", 1, -4), (.02, GROUND, 1, -3), (.04, RUB, .6, -2)]),
    "gm_shake": ("뿔짐승 우두머리 머리 흔들기: 뿔이 좌우로 세 번 쳐냄", [(.2, "enemy/beast_alpha/vo_attack", .6, -3)], [(-.12, SWING, .7, -4), (0, "enemy/beast_alpha/attack", .7, -2)]),
    "gm_twice": ("뿔짐승 우두머리 두 번 들이받기: 물러섰다가 두 번", [(.2, "enemy/beast_alpha/vo_attack", .7, -3), (.8, "enemy/step_paw", .8, -3)], [(-.1, "enemy/beast_alpha/vo_attack", .6, -2), (0, "enemy/beast_alpha/attack", 1, -3), (.02, GROUND, .8, -2)]),
    "ned_long": ("네드 길게 겨눠 쏘기: 시위를 오래 당겨 버티다 한 발", [(.2, "enemy/xbow/vo_attack", .4, 0), (.5, "enemy/move_armor", .5, 0)], [(0, XBOW, 1, -2), (.02, SWING, .5, 4)]),
    "ned_pin": ("네드 발 묶기 셋: 볼트 셋이 차례로 발밑에 박힘", [(.1, "enemy/xbow/vo_attack", .4, 0)], [(-.1, XBOW, .8, 0), (0, "enemy/shot/bolt_end", 1, 0)]),
    "ned_step": ("네드 물러서며 셋: 뒤로 딛는 발마다 한 발", [(.2, "hero/land_stone", .6, 1)], [(-.08, "hero/land_stone", .6, 1), (0, XBOW, 1, 0)]),
    "nh_circle": ("밤을 우는 것 맴돌기: 낮은 숨이 둘레를 돌다 옆에서 덮침", [(.2, "enemy/beast_alpha/vo_idle", .6, -3), (.7, "enemy/step_paw", .6, -3), (1.2, "enemy/step_paw", .6, -3), (1.7, "enemy/step_paw", .7, -3)], [(-.1, "enemy/beast_alpha/vo_attack", .8, -2), (0, "hero/hurt_claw", .7, -1)]),
    "nh_cut": ("밤을 우는 것 발톱 베기: 숨을 들이켰다 앞발로 길게 벰", [(.4, "enemy/beast_alpha/vo_idle", .6, -3)], [(-.2, SWING, .8, -1), (-.05, "enemy/beast_alpha/vo_attack", .8, -2), (0, "hero/hurt_claw", .8, -1)]),
    "nh_dark": ("밤을 우는 것 어둠에 숨기: 숨소리가 멀어졌다 뒤에서 덮침", [(.2, "enemy/beast_alpha/vo_idle", .7, -4), (1.4, "enemy/step_paw", .4, -4), (2.4, "enemy/beast_alpha/vo_idle", .4, -5), (3.4, "enemy/step_paw", .6, -3)], [(-.12, "enemy/beast_alpha/vo_attack", 1, -2), (0, "boss/move_cp_bite", .9, -1)]),
    "nh_howl": ("밤을 우는 것 울부짖기: 길고 낮은 울음이 들판을 울림", [(.2, "amb/one/howl", 1, -2), (1.6, "enemy/beast_alpha/vo_spot", .7, -4)], []),
    "nh_snap": ("밤을 우는 것 한 번 물기: 짧은 숨 → 이빨이 맞부딪힘", [(.3, "enemy/beast_alpha/vo_idle", .5, -3)], [(-.08, "enemy/beast_alpha/vo_attack", .8, -2), (0, "boss/move_cp_bite", .9, 0)]),
    "wax_candle": ("밀랍 사제 초 넷: 심지 넷이 차례로 붙으며 불이 튐", [(.2, "camp/ember_offer", .5, 0)], [(0, "hero/berserker/ember_burn", .7, 2), (.01, "mod/fire_link", .5, 0)]),
    "wax_line": ("밀랍 사제 불씨 줄: 바닥을 따라 불씨가 한 줄로 터짐", [(.2, VH + "attack", .4, 2), (.6, "camp/ember_offer", .6, -2)], [(0, "mod/tree_fire", .9, -2), (.02, GROUND, .5, 0)]),
    "wax_pray": ("밀랍 사제 기도: 낮게 읊조림 → 심지가 크게 타오름", [(.1, VH + "idle", .7, -3), (.8, VH + "idle", .6, -4)], [(0, "mod/tree_fire", 1, -4), (.02, "camp/ember_offer", .6, -3)]),
    # g1.3.467: 드랄(문지기) 공격을 몬스터 스레드가 다시 짬(oysmkn 466) — 닿는 때의 fx마다 다른 소리
    "gate_shove": ("드랄 문짝으로 몰아치기: 문짝을 좌우로 세 번 휘두르고 끝에 내려찍음", [(.2, VS + "attack", .5, -5)], DRAL_DOOR),
    "gate_bar": ("드랄 빗장 끌고 달려들기: 빗장이 돌바닥을 긁으며 갈라 놓고 찍음", [(.2, VS + "attack", .5, -5), (.5, "enemy/move_drag", .7, -3)], DRAL_BAR),
    "gate_rush": ("드랄 문짝 앞세워 왕복 돌진: 무거운 발 → 문짝째 부딪힘, 두 번", [(.1, VS + "spot", .7, -6)], DRAL_DOOR),
    "gate_rush2": ("드랄 달려가 문짝 찍기: 돌진해 부딪히고 문짝을 내려찍음", [(.1, VS + "spot", .7, -6)], DRAL_DOOR),
    "gate_relay": ("드랄 교대 신호: 담을 울리는 고함 → 짧은 나팔", [(.1, VS + "spot", .6, -6)], {"roar": [(-.3, VS + "spot", 1, -6), (0, HORN, .6, 2), (.02, GROUND, .5, -3)]}),
    "gate_fall": ("드랄 옥탑 무너뜨리기: 위에서 돌이 쏟아지고 크게 엎어짐", [(.3, "world/stone_door", .7, -3)], DRAL_DOOR),
    "gate_plant": ("드랄 문짝 세우기: 문짝을 땅에 박고 쇠가 울림", [(.3, VS + "attack", .5, -5)], DRAL_DOOR),
    "gate_rows": ("드랄 문짝 줄 밀기: 세운 문짝들이 땅을 긁으며 밀려옴, 두 번", [(.2, VS + "spot", .7, -6), (.6, "enemy/move_drag", .6, -3)], DRAL_DOOR),
    "gate_hurl": ("드랄 문짝 던지기: 문짝이 날아갔다 돌아오고 빗장으로 찍음", [(.3, VS + "attack", .6, -5)], DRAL_DOOR),
    "bar_two": ("드랄 두 손 빗장 몰아치기: 빗장 셋 휘두름 → 돌진 → 내려찍기", [(.2, VS + "attack", .4, -3)], DRAL_BAR),
    "bar_hop": ("드랄 빗장 짚고 뛰기: 빗장을 짚고 뛰어 찍음 → 빗장이 울림", [(.3, VS + "attack", .5, -3), (.7, METAL, .5, -9)], DRAL_BAR),
    "bar_whirl": ("드랄 「평생 지킨 쪽」: 빗장을 크게 돌려 쓸고 내려찍음", [(.3, VS + "spot", .6, -4), (.9, SWING, .6, -6)], DRAL_BAR),
    "bw_spring": ("튀어 나간 태엽: 쇠줄이 핑 튀어 네 갈래로, 두 번", [(.3, METAL, .5, 5), (.6, METAL, .5, 6)], {"chainsweep": [(-.3, "enemy/move_chain", .7, 3), (-.12, SWING, .9, 2), (0, METAL, .8, 0), (.03, "loot/drop_metal", .6, 1)], "*": [(-.05, "loot/drop_metal", .9, 4), (0, SWING, .7, 5), (.03, METAL, .6, 3)]}),   # 926: 2.0초 쇠줄 휩쓸기
    # g1.3.540: 징발군 수비장 베르한(bh_)과 추출장 시엔(sn_)
    "bh_drill": ("베르한 훈련장 세 번째 칼: 기합 → 칼 둘이 좌우로, 셋째는 길게 찌름", [(.3, LC + "attack", .5, -2), (.1, "enemy/move_armor", .5, -2)], {"swipe": [(-.22, SWING, .8, -2), (0, METAL, .7, -4)], "*": [(-.2, SWING, 1, 1), (0, METAL, .9, -5), (.02, GROUND, .5, -1)]}),
    "bh_step": ("베르한 한 걸음에 찌르기: 갑옷이 앞으로 쏠림 → 무거운 발 → 칼끝", [(.3, "enemy/move_armor", .6, -2), (.85, _STEP, .9, -1)], [(-.2, LC + "attack", .6, -2), (-.16, SWING, .9, 0), (0, METAL, .9, -5)]),
    "bh_volley": ("베르한 뒷줄, 쏴: 짧은 구령 → 시위 여럿 → 화살이 차례로 땅에 박힘", [(.15, LC + "spot", .8, -2), (.7, XBOW, .8, -1), (.8, BOW, .6, 0), (.92, XBOW, .7, 1)], [(-.12, "proj/arrow_fly", .4, 0), (0, "hit/arrow_stone", .9, -2)]),
    "bh_horn": ("베르한 예비 조 부르기: 낮은 나팔 → 방패 든 병사 둘이 달려 나옴", [(.3, HORN, 1, -2), (1.6, SHIELD, .7, 0), (1.8, SHIELD, .7, 2), (1.95, _STEP, .6, 0)], [(0, GROUND, .6, -3)]),
    "bh_ranks": ("베르한 줄 맞춰 밀기: 구령 → 방패 줄이 땅을 울리며 두 번 지나감 → 칼", [(.2, LC + "spot", .8, -2), (1.7, LC + "spot", .6, -1)], {"rush": _RUSH, "*": [(-.22, SWING, .9, -2), (0, METAL, .9, -5)]}),
    "sn_needle": ("시엔 바늘 두 번: 유리 대롱이 맑게 부딪히고 짧게 두 번 찌름", [(.2, "hit/blade_crystal", .3, 7)], [(-.15, SWING, .6, 6), (0, FLESH, .7, 4), (.02, "hit/blade_crystal", .4, 6)]),
    "sn_glass": ("시엔 유리통 던지기: 마개 따는 소리 → 유리통 셋이 차례로 깨짐", [(.1, "enemy/troop_draw", .6, 1), (.45, LD + "attack", .4, 0)], [(-.3, SWING, .4, 5), (0, "hit/blade_crystal", 1, 1), (.03, "hit/blade_crystal", .6, 6)]),
    "tol_pick": ("톨 벽 찍고 비틀기: 곡괭이가 돌에 박히고 → 비틀어 뽑은 돌이 터짐", [(.3, RUB, .5, -2)], {"slam": [(-.22, SWING, .8, -4), (0, STONE, 1, -3), (.02, RUB, .7, 0)], "*": [(-.3, RUB, .5, -4), (0, HEAVY, .9, -1), (.03, GROUND, .5, 0)]}),
    "tol_dig": ("톨 옆으로 파 들어가기: 벽을 셋 찍을 때마다 금이 뻗어 나감", [(.35, RUB, .5, -3)], [(-.22, SWING, .6, -3), (0, STONE, .9, -4), (.04, HEAVY, .6, 1)]),
    "tol_shove": ("톨 떠밀기: 곡괭이 자루를 가로로 쥐고 온몸으로 밂", [(.3, "hero/step_gravel_run", .6, -3)], [(-.25, SWING, .8, -5), (0, WOOD, 1, -4), (.02, FLESH, .7, -3)]),
    "tol_hear": ("톨 귀 대고 파기: 손바닥으로 돌을 짚고 조용히 듣다가 → 발소리가 난 자리를 세 번 찍음", [(.35, RUB, .35, -5), (1.05, STONE, .3, 2)], [(-.22, SWING, .7, -4), (0, STONE, 1, -3), (.03, HEAVY, .8, -1), (.08, RUB, .6, -1)]),
    "seven_line": ("제7호 물러나 주십시오: 빗장을 고쳐 쥠 → 무거운 두 걸음 → 빗장째 밀침", [(.3, METAL, .4, -4), (.75, "enemy/warden/step", .8, -1), (1.02, "enemy/warden/step", 1, -2)], [(-.2, SWING, .8, -6), (0, METAL, .9, -9), (.02, GROUND, .5, -2)]),
    "seven_sweep": ("제7호 벽 쪽으로 치우기: 긴 쇠가 낮게 쓸고, 되돌려 한 번 더", [(.3, "enemy/warden/step", .6, -1)], [(-.24, SWING, 1, -7), (0, METAL, .6, -7)]),
    "seven_stamp": ("제7호 반려: 빗장 끝 쇠를 바닥에 도장처럼 두 번 찍음", [(.5, METAL, .3, -3)], [(-.2, SWING, .7, -5), (0, STONE, 1, -5), (.01, METAL, .7, -10)]),
    "seven_rule": ("제7호 규정 낭독: 한 줄마다 바닥을 울리고 낮은 떨림이 퍼짐", [(.2, "tell/rune_hold", .4, -7)], [(0, METAL, .7, -12), (.01, GROUND, .8, -3), (.05, "tell/rune_hold", .5, -5)]),
    "sn_drain": ("시엔 바닥에서 빨아들이기: 낮은 울림이 차오름 → 둘레가 조이고 한가운데가 터짐", [(.1, LD + "idle", .5, -2), (.3, "tell/rune_hold", .8, -5)], {"ring": [(0, "tell/rune_hold", .8, -2), (.02, "hit/blade_crystal", .5, -5)], "*": [(-.3, "tell/rune_hold", .6, 2), (0, HEAVY, .9, -4), (.03, "hit/blade_crystal", .7, -2), (.05, GROUND, .8, -3)]}),
    "even_herd": ("이벤 짐승 떼 몰기: 긴 피리 한 음 → 네 발 여럿이 땅을 울리며 지나감", [(.15, "boss/even_pipe_long", .9, 0), (.95, "enemy/beast/vo_spot", .6, 0)], [(-.4, "enemy/beast/vo_attack", .7, -1), (-.3, GROUND, .5, 2), (-.12, GROUND, .6, 1), (.06, GROUND, .6, 2), (.2, GROUND, .45, 3)]),
    "even_lull": ("이벤 재우는 가락: 세 음이 차례로 낮아지며 번짐 → 숨이 차 끊김", [(.25, "boss/even_pipe_lull", 1, 0), (2.75, RUB, .12, 4)], [(0, "tell/rune_hold", .5, -3)]),
    "even_back": ("이벤 흙 터뜨리고 물러서기: 짧게 삑 → 피리 끝으로 땅을 찍어 흙이 솟음 → 뒤로 뜀", [(.3, "boss/even_pipe_short", .7, 3)], [(-.2, SWING, .8, -2), (0, GROUND, 1, -2), (.02, "hero/land_gravel", .8, -3)]),
    "even_call": ("이벤 짐승 부르기: 높이 치켜들고 길게 → 멀리서 짐승들이 대답함", [(.35, "boss/even_pipe_long", 1, 5), (1.7, "amb/one/howl", .5, 3)], [(0, "tell/rune_hold", .5, 0)]),
    "root_paw": ("어미 짐승 앞발 두 번: 무거운 휘두름 → 젖은 흙이 파임", [(.2, "enemy/root_mother/vo_attack", .7, 0)], [(-.25, SWING, .9, -7), (0, GROUND, .9, -3), (.02, "hero/land_gravel", .7, -5)]),
    "root_rush": ("어미 짐승 달려들기: 낮은 울음 → 네 발이 땅을 침 → 온몸이 부딪힘", [(.1, "enemy/root_mother/vo_spot", .8, 1), (1.06, "enemy/root_mother/step", .9, 0), (1.2, "enemy/root_mother/step", 1, 1), (1.34, "enemy/root_mother/step", 1, 0), (1.48, "enemy/root_mother/step", 1, -1)], [(-.2, SWING, .7, -8), (.02, GROUND, .8, -4)]),
    "root_spring": ("어미 짐승 뿌리 솟구치기: 발을 박음 → 밀 때마다 뿌리가 흙을 뚫고 솟음", [(.2, "enemy/root_mother/vo_attack", .6, -2), (.68, GROUND, .8, -5)], [(0, "mod/root_burst", 1, -2), (.02, RUB, .5, -3)]),
    "root_over": ("어미 짐승 새끼를 넘어 뛰기: 땅을 참 → 내려앉아 울림 → 되받아 쓸기", [(.3, "enemy/root_mother/vo_attack", .7, 0), (.72, GROUND, .6, 0)], {"slam": [(-.35, SWING, .7, -9), (0, HEAVY, .9, -5), (.02, GROUND, 1, -6)], "*": [(-.25, SWING, .9, -6), (0, GROUND, .6, -2)]}),
    "root_curl": ("어미 짐승 감싸고 웅크리기: 뿌리가 조이는 소리 → 주저앉아 울림 → 펴지며 뿌리가 밀려남", [(.3, "amb/one/wood_creak", .7, -6), (.8, "amb/one/wood_creak", .8, -8), (1.0, "enemy/root_mother/vo_idle", .8, 0)], {"slam": [(0, HEAVY, 1, -7), (.02, GROUND, 1, -7)], "*": [(-.1, "enemy/root_mother/vo_attack", .8, 0), (0, "mod/root_burst", 1, -4), (.08, "mod/root_burst", .8, -1)]}),
    "root_heave": ("어미 짐승 일어서서 뿌리째 밀기: 울부짖음 → 내리찍음 → 뿌리 세 줄이 내달림", [(.5, "enemy/root_mother/vo_spot", 1, 0)], {"slam": [(-.2, SWING, .8, -9), (0, HEAVY, 1, -6), (.02, GROUND, 1, -6)], "*": [(-.1, "amb/one/wood_creak", .8, -4), (0, "mod/root_burst", 1, -3), (.12, "mod/root_burst", .9, 0), (.24, "mod/root_burst", .7, 2)]}),
    "gard_whip": ("가르드 사슬 후려치기: 장대 끝 사슬이 풀림 → 낙인 쇠가 바람을 가르며 두 번 지나감", [(.2, "enemy/slaver/vo_attack", .6, -4), (.45, "enemy/move_chain", .8, 0)], [(-.28, SWING, .9, -4), (0, CHAIN, .8, -2), (.03, METAL, .6, -6)]),
    "gard_tag": ("가르드 값표 박기: 장대를 치켜듦 → 낙인 쇠가 돌을 찍고 지짐", [(.25, "enemy/slaver/vo_attack", .7, -5)], [(-.25, SWING, .9, -6), (0, METAL, 1, -8), (.02, GROUND, .9, -3), (.12, "camp/ember_offer", .6, -4)]),
    "gard_snare": ("가르드 올가미 던지기: 등의 타래가 풀리는 소리 → 사슬이 날아가 땅을 침, 세 번", [(.1, "enemy/move_chain", .9, -2)], [(-.3, "enemy/move_chain", .6, 3), (0, CHAIN, .9, 0), (.04, METAL, .4, 3)]),
    "gard_price": ("가르드 값 부르기: 부르는 목소리 → 장대로 바닥을 찍을 때마다 발밑이 울림", [(.25, "enemy/slaver/vo_spot", .9, -4)], [(0, METAL, .7, -9), (.01, GROUND, .8, -2)]),
    "gard_fence": ("가르드 사슬 울 세우기: 장대를 비틀어 박음 → 땅속 사슬이 팽팽하게 솟음", [(.62, STONE, .7, -6), (.7, "enemy/move_chain", .8, -4)], [(-.15, RUB, .7, -4), (0, CHAIN, 1, -5), (.03, GROUND, .9, -4)]),
    "gard_ledger": ("가르드 장부 덮기: 타래를 통째로 풀어 머리 위로 돌림 → 밖, 안, 밖을 훑음", [(.1, "enemy/slaver/vo_attack", .8, -6), (.45, "enemy/move_chain", 1, -3)], [(-.4, SWING, 1, -7), (0, CHAIN, 1, -4), (.02, METAL, .8, -7), (.05, GROUND, .8, -3)]),
    "oslan_bar": ("오슬란 빗장 휘두르기: 무거운 각목이 바람을 밀고 → 쇠띠와 나무가 부딪침, 두 번", [(.25, "enemy/raider/vo_attack", .7, -7), (.5, WOOD, .3, -9)], [(-.32, SWING, 1, -9), (0, WOOD, 1, -8), (.02, METAL, .5, -9), (.05, GROUND, .6, -3)]),
    "oslan_knock": ("오슬란 문 두드리기: 빗장 끝으로 돌바닥을 찧을 때마다 금이 앞으로 뻗음, 세 번", [(.4, SWING, .5, -8)], [(-.2, SWING, .8, -8), (0, WOOD, 1, -10), (.01, STONE, .9, -6), (.05, HEAVY, .8, -3), (.12, RUB, .6, -2)]),
    "oslan_kneel": ("오슬란 꿇어라: 호통 → 눕힌 빗장이 바닥을 누르고 → 발을 굴러 둘레가 울림", [(.45, "enemy/raider/vo_spot", 1, -7)], {"slam": [(-.3, SWING, 1, -10), (0, WOOD, 1, -11), (.01, GROUND, 1, -5), (.04, METAL, .5, -10)], "ring": [(0, GROUND, 1, -3), (.03, HEAVY, .7, -4), (.10, RUB, .6, -3)]}),
    "oslan_gates": ("오슬란 문 넷 닫기: 돌쩌귀가 끌리는 소리 → 네 쪽이 한꺼번에 닫히고 빗장이 걸림, 두 번", [(.3, "world/door_open", .7, -5), (.9, "enemy/raider/vo_attack", .8, -6)], [(-.28, SWING, .8, -9), (0, "world/door_close", 1, -5), (.02, METAL, .8, -8), (.04, HEAVY, .9, -4)]),
    "oslan_toll": ("오슬란 종소리 넷: 빗장으로 바닥을 울릴 때마다 머리 위 큰 종이 낮게 따라 떨림", [(.35, "enemy/raider/vo_attack", .5, -8)], [(-.2, SWING, .6, -8), (0, WOOD, .9, -10), (.01, GROUND, 1, -4), (.03, "world/bell_warn", .45, -14)]),
    "madin_rake": ("마딘 장작 긁어내기: 갈퀴 이가 흙을 낮게 긁음 → 치켜든 갈퀴가 앞을 찍어 끌어당김", [(.3, "enemy/raider/vo_attack", .6, -3)], [(-.24, SWING, .9, -5), (0, "hit/axe_wood", .7, -3), (.03, "hero/land_gravel", .9, -2)]),
    "madin_skin": ("마딘 물자루 던지기: 물 든 가죽이 출렁임 → 땅에 터져 물이 튐, 세 번", [(.28, RUB, .2, 5), (.5, SWING, .6, 1), (1.05, SWING, .6, 2), (1.6, SWING, .7, 0)], [(0, "boss/move_ladle_splash", 1, 0), (.03, FLESH, .4, -6)]),
    "madin_log": ("마딘 타는 장작 굴리기: 갈퀴로 밀어냄 → 통나무가 다섯 번 튀며 구름", [(.45, "hero/land_gravel", .6, -4), (.85, SWING, .8, -5)], {"flare": [(0, "mod/tree_fire", .9, -2), (.02, "camp/ember_offer", .6, 0)], "*": [(0, "hit/axe_wood", .9, -5), (.02, GROUND, .5, 1), (.04, "camp/ember_offer", .4, 0)]}),   # 926: 구른 자리에 불이 이어 탐(flare)
    "madin_ash": ("마딘 재 퍼붓기: 삽이 재를 뜸 → 재가 확 퍼짐 → 뛰어들며 내리찍음", [(.42, "hero/land_gravel", .9, 2), (1.55, "enemy/raider/vo_attack", .8, -4)], {"erupt": [(-.1, SWING, .7, -2), (0, "camp/ember_offer", .8, -5), (.03, "hero/land_gravel", .8, 3)], "*": [(-.22, SWING, .9, -5), (0, HEAVY, .8, -4), (.02, GROUND, .9, -3)]}),
    "madin_burst": ("마딘 물 쏟아붓기: 자루 둘을 한꺼번에 내리침 → 물이 쏟아지고 김이 오름 → 갈퀴로 두 번 휘저음", [(.45, "enemy/raider/vo_spot", .9, -4)], {"slam": [(-.2, SWING, .8, -7), (0, "boss/move_ladle_splash", 1.2, -5), (.02, GROUND, .8, -4), (.12, "camp/ember_offer", .8, -8)], "*": [(-.26, SWING, .9, -5), (0, "boss/move_ladle_splash", .8, -2), (.05, "hero/land_gravel", .6, -2)]}),
    "sg_charge": ("큰 사슴 뿔 눕히고 내달리기: 콧김 → 굽이 땅을 긁음 → 네 굽이 울리며 받음", [(.25, "boss/stag_snort", 1, 0), (.6, "hero/land_gravel", .6, -3), (1.1, "hero/land_gravel", .6, -4)], [(-.4, GROUND, .5, 3), (-.26, GROUND, .55, 2), (-.12, GROUND, .6, 3), (0, "hit/axe_wood", .7, -4), (.02, GROUND, .8, -2)]),
    "sg_rake": ("큰 사슴 뿔로 두 번 쓸기: 짧은 소리 → 뿔 가지가 바람을 가름", [(.3, "boss/stag_grunt", .8, 0)], [(-.2, SWING, .9, -3), (0, "hit/blade_wood", .7, -3), (.02, GROUND, .3, 0)]),
    "sg_rear": ("큰 사슴 앞굽으로 찍기: 거친 숨 → 두 굽이 땅에 박힘", [(.35, "boss/stag_grunt", 1, -2)], [(-.15, SWING, .5, -5), (0, GROUND, 1, 0), (.05, GROUND, .8, 2), (.03, "hero/land_gravel", .6, -4)]),
    "sg_shed": ("큰 사슴 뿔 결정 털기: 콧김 → 머리를 털자 결정이 부딪혀 떨어짐", [(.2, "boss/stag_snort", .8, 2), (.75, "hit/blade_stone", .35, 9)], [(0, STONE, .6, 7), (.03, RUB, .3, 6)]),
    "sg_dark": ("큰 사슴 울고 어둠에 숨기: 길게 욺 → 굽 소리만 둘레를 돎 → 뿔로 받음", [(.25, "boss/stag_bell", 1, 0), (2.1, GROUND, .3, 3), (2.45, GROUND, .3, 2), (2.8, GROUND, .35, 3), (3.4, "boss/stag_snort", .7, 0)], [(-.3, GROUND, .6, 3), (-.16, GROUND, .65, 2), (0, "hit/axe_wood", .8, -5), (.02, GROUND, .9, -3)]),
}

R.update(P)   # 기단의 수호자(r_plinth.py)
R.update(LORD)   # 얼굴 없는 영주(r_lord.py)
R.update(EATER)   # 수로의 포식자(r_eater.py)
R.update(PRIEST)   # 교단 사제장(r_priest.py)
R.update(GULPER)   # 등불을 삼키는 자(r_lamp.py)
R.update(EMBER)   # 잿불을 삼킨 것(r_ember.py)
R.update(HIVE)   # 탐식 군체의 어미(r_hive.py)
R.update(WARDEN)   # 마지막 수문장(r_warden.py)
R.update(KINAN)   # 줄을 쥔 키난(r_kinan.py)
R.update(CARRIER)   # 깨어난 거상 마흔하나(r_carry.py)
R.update(MENDER)   # 저수조의 얼음 군주(r_ice.py)
R.update(BROOD)     # 녹물 어미·부푼 포자등(r_rust.py)
R.update(CIS)       # 서리 등·얼음 낚는 자(r_cis.py)
R.update(HOLD)      # 같은 자리의 나머지 다섯(r_hold.py)
R.update(POST)      # 이름만 빌려 서 있던 자리의 셋(r_post.py)
R.update(COG)       # 깨다 만 거상·기름칠하는 기계(r_cog.py)
R.update(MOURNER)   # 묘지의 군주 바르곤(r_bargon.py)
R.update(N)   # 들판 짐승과 이름 있는 적(r_named.py)


def load(path: str, semis: float) -> np.ndarray:
    rate = int(SR * 2 ** (-semis / 12.0))   # 음높이를 바꾸면 길이도 함께 바뀐다(녹음기를 빨리 돌리듯)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)


def main() -> None:
    bank = json.load(open(BANK, encoding="utf-8"))
    snd = bank["sounds"]
    bal = json.load(open(os.environ.get("BAL_JSON") or os.path.join(ROOT, "data", "balance.json"), encoding="utf-8"))
    moves = dict(bal.get("boss", {}).get("moves", {}))
    moves.update(bal["named"]["moves"])
    only = tuple(sys.argv[1].split(",")) if len(sys.argv) > 1 and __name__ == "__main__" else ("",)   # 하나만 더할 때: r_bulwark.py orban_,tol_
    for mv, (desc, head, each) in R.items():
        if not mv.startswith(only):
            continue
        m = moves.get(mv)
        if m is None:   # 아직 이 가지의 balance에 없는 기술(다른 가지가 새로 넣은 것) — BAL_JSON으로 그 가지 값을 주면 구움
            continue
        hits = {}
        pn = m.get("panels")   # 칸 차례(기단의 수호자): 판정은 싸움 중에 펴지고 표에는 박자만 있다
        for i in range(6 if pn else 0):
            hits[round(float(pn["t0"]) + float(pn["each"]) * i, 2)] = "rune"
        for st in m["strikes"]:   # 같은 때에 여럿이면 하나로(첫 fx)
            hits.setdefault(round(float(st["t"]), 2), st.get("fx") or "")
        hits = sorted(hits.items())
        parts = list(head)
        for n, (t, fx) in enumerate(hits):
            k = 1.0 if len(hits) == 1 else 0.8 + 0.2 * n / (len(hits) - 1)   # 마지막이 가장 크다
            ev = each.get(fx, each.get("*", [])) if isinstance(each, dict) else each
            parts += [(max(t + dt, 0.0), sid, g * k, semi) for dt, sid, g, semi in ev]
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
            tail = out[-int(0.3 * SR):]
            f = min(int((0.6 if float(np.abs(tail).mean()) > 0.03 else 0.08) * SR), len(out))   # 길이에서 잘리는 꼬리는 길게 줄임
            out[-f:] *= np.linspace(1, 0, f, dtype=np.float32)
            rel = "assets/audio/boss/move_%s/%d.ogg" % (mv, i)
            path = os.path.join(ROOT, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", path], input=out.astype(np.float32).tobytes(), check=True)
            files.append("res://" + rel)
        snd["boss/move_" + mv] = dict(files=files, bus="SFX", vol=0, pitch=0.03, max=1, pos=True, loop=False, dist=40, cat="boss", desc=desc)
    bank["count"] = len(snd)
    bank["files"] = sum(len(s["files"]) for s in snd.values())
    json.dump(bank, open(BANK, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("엮음", len(R), "· 전체", bank["count"], "종", bank["files"], "개")


if __name__ == "__main__":
    main()
