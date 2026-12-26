"""네발짐승 다섯(g1.3.454)과 결정 포식자(보스, g1.3.472)의 몸: 받아 온 여우 살은 버리고, 같은 뼈대(Mesh2Motion 여우, CC0) 위에 근육을 새로 빚는다.

  night_beast  밤짐승: 하이에나처럼 앞이 높고 뒤가 처진 등, 굵은 목, 곤두선 털 갈기, 짧은 꼬리
  hound        잿빛 들개: 굶어 갈비가 드러난 몸, 길고 좁은 주둥이, 찢긴 귀, 채찍 같은 꼬리
  chain_hound  사슬 사냥개: 떡 벌어진 가슴, 짧고 넓은 턱, 가시 목줄과 끊긴 사슬
  beast_alpha  밤짐승 우두머리: 솟은 어깨, 뒤로 누운 뿔, 뼈 가시 갈기, 바닥까지 드리운 털
  beast_*      이름 있는 짐승 열둘(g1.3.481·604·837): 바르크·외귀·갈대·벼랑·굴·재·소금·사슴·멧돼지
  beast_root·cub  샘굴의 어미와 새끼(보스 「뿌리의 어미 짐승」)
  rift_beast   뒤틀린 밤짐승: 한쪽 앞다리와 어깨를 뚫고 나온 자주 결정, 귀까지 찢어진 입

비율은 점박이하이에나(앞몸 > 뒷몸, 목과 어깨 근육, 목덜미 갈기 7~8cm)와 늑대에서 가져왔다.
뼈 이름·쉬는 자세는 그대로라 beast_moves.res의 동작을 모두 쓴다.
빚는 법: 뼈마다 근육 덩이(타원·굵기가 변하는 막대)를 부드럽게 이어 거리장을 만들고 → 겉면을 뽑고 → 줄이고 →
정점마다 가까운 근육의 뼈로 무게를 준다. 색은 정점 색(등 어둡고 배·주둥이 밝음 × 접힌 곳 그늘), 털은 뾰족한 털 다발.

  /tmp/ve/bin/python -I beast_kit.py --src game/assets/characters/beast/beast.glb --out game/assets/characters/beast [--only hound]
"""
import argparse
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import noise, Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beast_variants as V  # noqa: E402
import ghoul_assemble as G  # noqa: E402
import hero_assemble as H  # noqa: E402
import mh_foes as F  # noqa: E402

CELL = 0.021
TRIS = 5200

# 변형별 몸: ribs 가슴통 [옆, 위아래] · hump 어깨 솟음 · tuck 배 올림 · neck 목 굵기 · leg 다리 굵기 · haunch 뒷몸
#   snout 주둥이 [길이, 굵기] · jaw 턱 벌림(m) · ear 귀 길이 · tail 꼬리 끝(y)·굵기 · gaunt 갈비 드러남
#   hide [등, 옆구리, 배, 발·주둥이] · fur 털 색 [뿌리, 끝] · tufts 털 다발 [수, 길이] · mane 갈기 길이 · patch 털 빠진 자리(클수록 넓게)
SPEC = {
    "night_beast": {"ribs": (1.0, 1.0), "hump": 1.0, "tuck": 0.05, "neck": 1.0, "leg": 1.0, "haunch": 0.94, "snout": (1.0, 1.0), "jaw": 0.045, "ear": 0.13,
                    "tail": (1.45, 1.0), "gaunt": 0.35, "hide": ((0.06, 0.06, 0.07), (0.15, 0.145, 0.15), (0.27, 0.25, 0.23), (0.05, 0.045, 0.045)),
                    "fur": ((0.05, 0.05, 0.06), (0.24, 0.235, 0.24)), "tufts": (900, 0.14), "mane": 0.24},
    "hound": {"ribs": (0.78, 0.92), "hump": 0.55, "tuck": 0.13, "neck": 0.74, "leg": 0.78, "haunch": 0.78, "snout": (1.14, 0.8), "jaw": 0.03, "ear": 0.17,
              "tail": (2.0, 0.6), "gaunt": 1.0, "hide": ((0.12, 0.115, 0.105), (0.235, 0.225, 0.205), (0.31, 0.29, 0.265), (0.085, 0.078, 0.072)),
              "fur": ((0.12, 0.115, 0.1), (0.34, 0.325, 0.29)), "tufts": (420, 0.075), "mane": 0.12},
    "chain_hound": {"ribs": (1.2, 1.04), "hump": 0.75, "tuck": 0.03, "neck": 1.24, "leg": 1.2, "haunch": 1.0, "snout": (0.76, 1.42), "jaw": 0.05, "ear": 0.07,
                    "tail": (1.2, 0.9), "gaunt": 0.15, "hide": ((0.07, 0.045, 0.035), (0.16, 0.1, 0.07), (0.26, 0.17, 0.12), (0.05, 0.035, 0.03)),
                    "fur": ((0.06, 0.04, 0.03), (0.2, 0.125, 0.085)), "tufts": (320, 0.055), "mane": 0.0},
    "beast_alpha": {"ribs": (1.24, 1.14), "hump": 1.75, "tuck": 0.0, "neck": 1.3, "leg": 1.26, "haunch": 1.0, "snout": (1.0, 1.24), "jaw": 0.075, "ear": 0.1,
                    "tail": (1.55, 1.3), "gaunt": 0.1, "hide": ((0.03, 0.03, 0.035), (0.075, 0.075, 0.085), (0.13, 0.125, 0.125), (0.03, 0.028, 0.028)),
                    "fur": ((0.025, 0.025, 0.03), (0.15, 0.15, 0.17)), "tufts": (1150, 0.21), "mane": 0.3},
    "rift_beast": {"ribs": (1.02, 1.0), "hump": 1.05, "tuck": 0.09, "neck": 0.95, "leg": 0.95, "haunch": 0.86, "snout": (1.1, 1.0), "jaw": 0.1, "ear": 0.09,
                   "tail": (1.6, 0.8), "gaunt": 0.8, "hide": ((0.052, 0.042, 0.050), (0.118, 0.100, 0.110), (0.215, 0.165, 0.170), (0.038, 0.031, 0.036)),
                   "fur": ((0.042, 0.035, 0.042), (0.150, 0.130, 0.143)), "tufts": (460, 0.1), "mane": 0.16},
    # 결정 포식자(보스, g1.3.472): 앞몸이 산처럼 솟고 뒷몸은 날렵한 사냥꾼. 살이 터진 금마다 푸른 결정이 비친다
    "crystal_predator": {"ribs": (1.18, 1.1), "hump": 1.5, "tuck": 0.12, "neck": 1.34, "leg": 1.42, "haunch": 1.16, "snout": (1.0, 1.3), "jaw": 0.1, "ear": 0.08,
                         "tail": (2.05, 1.25), "gaunt": 0.5, "hide": ((0.055, 0.066, 0.090), (0.115, 0.135, 0.170), (0.25, 0.27, 0.29), (0.040, 0.048, 0.066)),
                         "fur": ((0.02, 0.025, 0.035), (0.13, 0.15, 0.19)), "tufts": (380, 0.12), "mane": 0.0,
                         "tris": 10000, "crack": (0.36, 0.56, 0.66)},
    # ── 이름 있는 짐승(g1.3.481): 들판마다 하나, 몸 윤곽부터 다르다 ──
    # 흰 이빨 바르크: 마른 늑대 몸에 턱 밑까지 내려온 송곳니
    "beast_barq": {"ribs": (1.0, 1.06), "hump": 1.15, "tuck": 0.11, "neck": 1.12, "leg": 1.02, "haunch": 0.95, "snout": (1.16, 1.22), "jaw": 0.12, "ear": 0.15,
                   "tail": (1.75, 1.1), "gaunt": 0.7, "hide": ((0.06, 0.047, 0.036), (0.125, 0.10, 0.077), (0.24, 0.21, 0.17), (0.045, 0.034, 0.028)),
                   "fur": ((0.05, 0.036, 0.027), (0.185, 0.145, 0.108)), "tufts": (900, 0.17), "mane": 0.2, "brush": True, "fang": 1.0},
    # 밤을 우는 것(g1.3.837, 앞서 셋이 밤짐승 우두머리의 몸을 나눠 썼다): 길게 늘어진 밤빛 털, 맨살로 부푼 울음주머니, 어깨에 돋은 속 빈 뼈 관
    "beast_howler": {"ribs": (0.92, 1.12), "hump": 1.2, "tuck": 0.1, "neck": 1.05, "leg": 0.9, "haunch": 0.82, "snout": (1.34, 0.84), "jaw": 0.07, "ear": 0.02,
                     "tail": (1.95, 0.8), "gaunt": 0.4, "hide": ((0.030, 0.032, 0.044), (0.058, 0.060, 0.078), (0.10, 0.10, 0.12), (0.185, 0.170, 0.155)),
                     "fur": ((0.012, 0.013, 0.020), (0.105, 0.112, 0.150)), "tufts": (1500, 0.27), "mane": 0.0, "droop": True, "brush": True, "claw": 1.2, "warp": (0.10, 0.20),
                     "lumps": [("spine_5", (0, -0.90, 1.06), (0.125, 0.17, 0.145), 0.05), ("spine_4", (0, -0.70, 0.97), (0.11, 0.13, 0.12), 0.06)], "bald": ((0, -0.92, 0.98), 0.21, (0.33, 0.20, 0.175))},
    # 잿빛 갈기: 두툼한 앞몸, 목과 어깨를 둘러 부챗살로 선 뼈가시 갈기, 짧고 넓은 턱
    "beast_mane": {"ribs": (1.34, 1.2), "hump": 1.5, "tuck": 0.08, "neck": 1.55, "leg": 1.26, "haunch": 0.9, "snout": (0.74, 1.5), "jaw": 0.09, "ear": 0.06,
                   "tail": (1.35, 1.2), "gaunt": 0.15, "hide": ((0.040, 0.037, 0.035), (0.066, 0.060, 0.055), (0.115, 0.105, 0.094), (0.040, 0.036, 0.033)),
                   "fur": ((0.024, 0.022, 0.020), (0.135, 0.125, 0.112)), "tufts": (1250, 0.17), "mane": 0.0, "claw": 1.3, "patch": -0.12},
    # 들판 끝의 굶주림: 가슴까지 찢어진 입, 가죽을 뚫고 나온 갈비, 털이 거의 다 빠진 붉은 몸
    "beast_hunger": {"ribs": (0.80, 1.08), "hump": 1.7, "tuck": 0.24, "neck": 0.86, "leg": 0.88, "haunch": 0.70, "snout": (1.20, 1.46), "jaw": 0.20, "ear": 0.05,
                     "tail": (1.95, 0.8), "gaunt": 1.55, "hide": ((0.120, 0.100, 0.094), (0.225, 0.186, 0.172), (0.330, 0.262, 0.236), (0.080, 0.060, 0.055)),
                     "fur": ((0.018, 0.013, 0.011), (0.150, 0.108, 0.080)), "tufts": (760, 0.18), "mane": 0.25, "claw": 1.75, "patch": 0.05, "tris": 6800,
                     "lumps": [("mouth", (0, -1.07, 1.12), (0.085, 0.075, 0.085), 0.03), ("head", (0, -1.01, 1.19), (0.09, 0.09, 0.10), 0.04)]},
    # 외귀: 뼈만 남은 큰 들개, 귀 하나가 뿌리부터 없고 앞발톱이 삽처럼 길다
    "beast_ear": {"ribs": (0.84, 1.0), "hump": 0.9, "tuck": 0.17, "neck": 0.8, "leg": 0.86, "haunch": 0.76, "snout": (1.24, 0.82), "jaw": 0.04, "ear": 0.3, "torn": 0.0,
                  "tail": (2.05, 0.55), "gaunt": 1.25, "hide": ((0.085, 0.066, 0.055), (0.165, 0.128, 0.108), (0.235, 0.185, 0.160), (0.055, 0.046, 0.039)),
                  "fur": ((0.060, 0.050, 0.038), (0.30, 0.25, 0.185)), "tufts": (560, 0.15), "mane": 0.19, "claw": 1.9, "patch": 0.10},
    # 갈대 밑에 엎드린 것: 넓고 긴 주둥이, 굵은 꼬리, 젖은 풀 같은 털이 배까지 늘어짐
    "beast_reed": {"ribs": (1.34, 0.86), "hump": 0.2, "tuck": -0.03, "neck": 1.3, "leg": 1.12, "haunch": 1.12, "snout": (1.55, 1.5), "jaw": 0.05, "ear": 0.02,
                   "tail": (2.05, 2.1), "gaunt": 0.0, "hide": ((0.028, 0.032, 0.022), (0.06, 0.065, 0.042), (0.19, 0.175, 0.12), (0.028, 0.03, 0.023)),
                   "fur": ((0.018, 0.022, 0.012), (0.095, 0.10, 0.054)), "tufts": (900, 0.24), "mane": 0.0, "droop": True},
    # 벼랑을 타는 뿔: 말려 돌아간 뿔, 짧은 주둥이, 두툼한 목털과 가는 다리
    "beast_cliff": {"ribs": (1.06, 1.1), "hump": 0.8, "tuck": 0.1, "neck": 1.42, "leg": 0.84, "haunch": 1.12, "snout": (0.72, 1.3), "jaw": 0.02, "ear": 0.12,
                    "tail": (0.92, 1.2), "gaunt": 0.0, "hide": ((0.085, 0.088, 0.092), (0.16, 0.162, 0.162), (0.27, 0.265, 0.255), (0.04, 0.04, 0.042)),
                    "fur": ((0.08, 0.08, 0.082), (0.27, 0.265, 0.25)), "tufts": (1000, 0.16), "mane": 0.0},
    # 굴에서 나온 어미: 곰처럼 둥글고 넓은 몸, 짧은 주둥이, 꼬리 없음
    "beast_den": {"ribs": (1.62, 1.34), "hump": 1.35, "tuck": -0.1, "neck": 1.72, "leg": 1.62, "haunch": 1.5, "snout": (0.78, 1.62), "jaw": 0.05, "ear": 0.07,
                  "tail": (0.8, 1.1), "gaunt": 0.0, "hide": ((0.033, 0.024, 0.018), (0.058, 0.042, 0.031), (0.085, 0.062, 0.047), (0.125, 0.098, 0.077)),
                  "fur": ((0.016, 0.011, 0.008), (0.175, 0.125, 0.084)), "tufts": (1900, 0.215), "mane": 0.2, "droop": True, "claw": 1.35, "tris": 5200},
    # 재를 핥는 것: 털이 다 탄 검은 몸, 갈라진 살 밑으로 아직 붉은 불
    "beast_cinder": {"ribs": (0.94, 0.98), "hump": 0.75, "tuck": 0.14, "neck": 0.92, "leg": 0.92, "haunch": 0.84, "snout": (1.0, 0.95), "jaw": 0.09, "ear": 0.06,
                     "tail": (1.7, 0.7), "gaunt": 0.9, "hide": ((0.028, 0.026, 0.026), (0.052, 0.048, 0.046), (0.09, 0.08, 0.075), (0.16, 0.15, 0.145)),
                     "fur": ((0.02, 0.02, 0.02), (0.13, 0.12, 0.115)), "tufts": (150, 0.09), "mane": 0.0, "crack": (0.62, 0.16, 0.03), "tris": 7600},
    # 소금에 전 이마: 이마와 등에 소금 덩이가 층층이 굳은 흰 짐승
    "beast_salt": {"ribs": (1.2, 1.12), "hump": 1.55, "tuck": 0.04, "neck": 1.5, "leg": 1.2, "haunch": 0.92, "snout": (0.7, 1.5), "jaw": 0.03, "ear": 0.03,
                   "tail": (1.25, 0.9), "gaunt": 0.4, "hide": ((0.082, 0.058, 0.050), (0.108, 0.070, 0.058), (0.135, 0.085, 0.070), (0.050, 0.036, 0.031)),
                   "fur": ((0.040, 0.029, 0.025), (0.285, 0.275, 0.255)), "tufts": (760, 0.125), "mane": 0.0, "patch": -0.02},
    # 빛 먹은 큰 사슴(g1.3.604): 긴 목을 세운 마른 몸, 밝은 결정을 뜯어 먹어 뿔 갈래마다 빛이 맺혔다
    "beast_deer": {"ribs": (0.82, 0.98), "hump": 0.35, "tuck": 0.12, "neck": 0.8, "leg": 0.68, "haunch": 1.02, "snout": (0.80, 0.80), "jaw": -0.03, "bite": False, "ear": 0.24,
                   "tail": (0.88, 1.2), "gaunt": 0.75, "hide": ((0.046, 0.033, 0.026), (0.092, 0.066, 0.050), (0.20, 0.165, 0.130), (0.030, 0.024, 0.021)),
                   "fur": ((0.026, 0.018, 0.013), (0.205, 0.150, 0.108)), "tufts": (2500, 0.12), "thin": 0.6, "mane": 0.12, "hoof": True, "warp": (0.17, 0.46), "ruff": 0.19},
    # 밭을 뒤엎는 것(g1.3.604): 어깨가 산처럼 솟고 머리를 땅에 끄는 멧돼지, 부러진 쟁기가 어깨에 박힌 채 자랐다
    "beast_boar": {"ribs": (1.36, 1.24), "hump": 2.3, "tuck": 0.03, "neck": 1.8, "leg": 0.86, "haunch": 0.84, "snout": (1.02, 1.34), "jaw": 0.03, "ear": 0.13,
                   "tail": (1.15, 0.45), "gaunt": 0.0, "hide": ((0.050, 0.040, 0.033), (0.090, 0.072, 0.058), (0.135, 0.105, 0.085), (0.105, 0.076, 0.066)),
                   "fur": ((0.03, 0.023, 0.018), (0.165, 0.128, 0.095)), "tufts": (1300, 0.13), "mane": 0.33, "hoof": True, "warp": (0.10, -0.20)},
    # ── 샘굴의 어미와 새끼(보스 뿌리의 어미 짐승) ──
    # 어미: 곰보다 무거운 젖은 흙빛 몸. 등에 뿌리가 뿌리내리고 이끼가 배까지 늘어진다. 목에 굴레가 파먹은 자국
    "beast_root": {"ribs": (1.56, 1.4), "hump": 1.85, "tuck": -0.12, "neck": 1.66, "leg": 1.66, "haunch": 1.36, "snout": (0.92, 1.56), "jaw": 0.06, "ear": 0.09,
                   "tail": (0.82, 1.2), "gaunt": 0.0, "hide": ((0.060, 0.046, 0.034), (0.112, 0.086, 0.062), (0.165, 0.130, 0.096), (0.070, 0.056, 0.044)),
                   "fur": ((0.040, 0.032, 0.022), (0.170, 0.138, 0.092)), "tufts": (1700, 0.17), "mane": 0.0, "droop": True, "claw": 1.7, "tris": 9000},
    # 새끼: 다리가 짧고 배가 둥근 솜털 몸. 등에 이끼가 막 돋았다
    "beast_cub": {"ribs": (1.42, 1.22), "hump": 0.35, "tuck": -0.08, "neck": 1.34, "leg": 1.36, "haunch": 1.3, "snout": (0.6, 1.3), "jaw": 0.015, "ear": 0.15,
                  "tail": (0.8, 1.0), "gaunt": 0.0, "hide": ((0.110, 0.086, 0.062), (0.180, 0.142, 0.102), (0.250, 0.205, 0.155), (0.075, 0.060, 0.048)),
                  "fur": ((0.080, 0.062, 0.043), (0.290, 0.235, 0.165)), "tufts": (1100, 0.1), "mane": 0.0, "claw": 0.5, "tris": 4200},
    # 굴레 쓴 짐승: 이벤이 재워 부리는 숲 늑대. 오래 굶어 갈비가 드러난 이끼빛 몸에 주둥이·이마·목을 죄는 가죽 굴레, 이마 쇠에 박힌 룬
    "beast_bridle": {"ribs": (0.9, 1.0), "hump": 0.8, "tuck": 0.12, "neck": 1.02, "leg": 0.94, "haunch": 0.88, "snout": (1.1, 1.0), "jaw": 0.0, "ear": 0.15,
                     "tail": (1.2, 0.85), "gaunt": 0.85, "hide": ((0.082, 0.088, 0.066), (0.150, 0.150, 0.118), (0.225, 0.215, 0.175), (0.060, 0.058, 0.046)),
                     "fur": ((0.055, 0.060, 0.044), (0.225, 0.230, 0.178)), "tufts": (760, 0.12), "mane": 0.16},
    # 뿔에 불이 든 사슴(부탁 「안 밝은 날」): 결정 둘레 이끼만 먹고 산 큰 사슴. 굽 있는 가는 다리, 송곳니 없는 긴 얼굴, 갈래마다 결정이 자란 뿔
    "beast_stag": {"ribs": (1.06, 1.12), "hump": 0.75, "tuck": 0.1, "neck": 1.16, "leg": 0.7, "haunch": 1.06, "snout": (1.02, 0.86), "jaw": 0.0, "ear": 0.2,
                   "tail": (0.84, 0.9), "gaunt": 0.45, "hide": ((0.060, 0.046, 0.034), (0.112, 0.084, 0.060), (0.215, 0.180, 0.138), (0.038, 0.031, 0.027)),
                   "fur": ((0.040, 0.030, 0.021), (0.170, 0.128, 0.088)), "tufts": (900, 0.085), "mane": 0.13, "cloven": True, "tris": 6600},
}


def crack(p):
    """터진 살의 금(0~1): 어깨에서 옆구리와 다리로 갈라져 내려간다."""
    rng = np.random.default_rng(17)
    n = sum(np.sin(p @ (rng.normal(size=3) * w) + rng.uniform(0, 6)) for w in (5, 8, 13)) / 3
    where = np.clip((0.55 - p[..., 1]) / 0.7, 0.15, 1.0) * np.clip((p[..., 2] - 0.2) / 0.3, 0.0, 1.0)
    return np.clip((0.075 - np.abs(n)) / 0.05, 0.0, 1.0) * where


# ------------------------------------------------------------------ 근육 덩이

class Flesh:
    """근육 목록. 각 덩이 = (뼈, 부드럽게 잇는 폭, 거리 함수)."""

    def __init__(self) -> None:
        self.parts: list = []
        self.cuts: list = []    # 파내는 덩이(두건의 얼굴 구멍 등)
        self.relief = None      # 겉면에 새기는 높낮이: 점 → 밖으로 m (마디·주름·핏줄)

    def ball(self, bone: str, c, r, k: float = 0.05, tilt: float = 0.0) -> None:
        """타원. tilt = 앞이 들린 각(도)."""
        c, r = np.array(c), np.array(r)
        ca, sa = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))

        def d(p):
            q = p - c
            q = np.stack([q[..., 0], q[..., 1] * ca - q[..., 2] * sa, q[..., 1] * sa + q[..., 2] * ca], -1)
            k0 = np.linalg.norm(q / r, axis=-1)
            k1 = np.linalg.norm(q / (r * r), axis=-1)
            return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
        self.parts.append((bone, k, d))

    def rod(self, bone: str, a, b, ra: float, rb: float, k: float = 0.03) -> None:
        a, b = np.array(a), np.array(b)
        ab = b - a
        n = float(ab @ ab)

        def d(p):
            t = np.clip(((p - a) @ ab) / n, 0.0, 1.0)
            return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
        self.parts.append((bone, k, d))

    def field(self, p):
        out = None
        for _, k, d in self.parts:
            e = d(p)
            if out is None:
                out = e
            else:
                h = np.clip(0.5 + 0.5 * (out - e) / k, 0.0, 1.0)
                out = out * (1 - h) + e * h - k * h * (1 - h)
        if self.relief is not None:
            out = out - self.relief(p)
        for _, _, d in self.cuts:
            out = np.maximum(out, -d(p))
        return out

    def cut(self) -> None:
        """바로 앞에 놓은 덩이를 살에서 파내는 것으로 바꾼다."""
        self.cuts.append(self.parts.pop())

    def weights(self, p, soft: float = 0.022) -> list:
        ds = np.stack([d(p) for _, _, d in self.parts], -1)
        w = np.exp(-(ds - ds.min(-1, keepdims=True)) / soft)
        out = []
        for row in w:
            acc: dict = {}
            for (bone, _, _), v in zip(self.parts, row):
                if v > 0.01:
                    acc[bone] = acc.get(bone, 0.0) + float(v)
            out.append(dict(sorted(acc.items(), key=lambda x: -x[1])[:4]))
        return out


def _sides():
    return (("l", 1), ("r", -1))


def flesh(name: str, s: dict) -> Flesh:
    f = Flesh()
    rx, rz = s["ribs"]
    lg, nk, hu, ha = s["leg"], s["neck"], s["hump"], s["haunch"]
    # 몸통: 가슴통이 가장 크고 허리에서 잘록, 뒷몸은 낮고 작다
    f.ball("spine_3", (0, -0.42, 0.95), (0.19 * rx, 0.25, 0.27 * rz), 0.09, 8)
    f.ball("spine_2", (0, -0.16, 0.95), (0.2 * rx, 0.3, 0.255 * rz), 0.1, 3)
    f.ball("spine_1", (0, 0.16, 0.98 + s["tuck"] * 0.5), (0.145 * rx, 0.3, 0.17 * rz), 0.1)
    f.ball("hips", (0, 0.5, 1.0), (0.13 * ha, 0.25, 0.15 * ha), 0.09, -8)
    f.ball("chest", (0, -0.56, 0.86), (0.12 * rx, 0.15, 0.17), 0.08)
    f.ball("spine_3", (0, -0.42, 1.14 + 0.05 * hu), (0.1 * rx, 0.24, 0.075 + 0.055 * hu), 0.09, 6)
    # 등줄기: 가죽 밑으로 드러난 마디
    if s["gaunt"] > 0.3:
        for i in range(9):
            y = -0.3 + i * 0.1
            f.ball("spine_2" if y < -0.05 else "spine_1" if y < 0.3 else "hips", (0, y, 1.175 - 0.02 * abs(i - 1) * (0.7 if i < 5 else 0.95)), (0.022, 0.03, 0.035 * s["gaunt"] + 0.012), 0.025)
    for sd, x in _sides():
        twist = name == "rift_beast" and sd == "l"
        g = lg * (1.55 if twist else 1.0)
        # 갈비: 마른 몸일수록 도드라진다
        if s["gaunt"] > 0.3:
            for i in range(6):
                y = -0.4 + i * 0.095
                w = (0.185 if i < 4 else 0.165) * rx
                f.rod("spine_2" if i else "spine_3", (x * w * 0.62, y - 0.02, 1.13), (x * w * 1.02, y + 0.035, 0.95), 0.013, 0.02 * s["gaunt"], 0.018)
                f.rod("spine_2" if i else "spine_3", (x * w * 1.02, y + 0.035, 0.95), (x * w * 0.66, y + 0.02, 0.77 + 0.02 * i), 0.02 * s["gaunt"], 0.01, 0.018)
        # 앞다리: 넓적한 어깨뼈 → 위팔 → 마른 아래팔
        f.ball(f"front_leg_shoulder_{sd}", (x * 0.135 * (0.5 + 0.5 * rx), -0.42, 1.03), (0.062 * g, 0.13 * g ** 0.5, 0.2), 0.05, 18)
        f.ball(f"front_leg_upper_{sd}", (x * 0.155, -0.5, 0.83), (0.07 * g, 0.105 * g, 0.14), 0.05, 12)
        f.rod(f"front_leg_upper_{sd}", (x * 0.155, -0.5, 0.86), (x * 0.152, -0.395, 0.5), 0.083 * g, 0.046 * g, 0.04)
        f.ball(f"front_leg_lower_{sd}", (x * 0.152, -0.385, 0.42), (0.043 * g, 0.054 * g, 0.1), 0.03)
        f.rod(f"front_leg_lower_{sd}", (x * 0.15, -0.39, 0.5), (x * 0.15, -0.4, 0.14), 0.042 * g, 0.031 * g, 0.025)
        f.ball(f"front_leg_lower_{sd}", (x * 0.15, -0.35, 0.51), (0.028 * g, 0.034, 0.035), 0.025)
        f.rod(f"front_leg_ankle_{sd}", (x * 0.15, -0.4, 0.15), (x * 0.151, -0.44, 0.05), 0.034 * g, 0.036 * g, 0.03)
        # 뒷다리: 큰 넓적다리, 뒤로 꺾인 발목
        f.ball(f"back_leg_pelvis_{sd}", (x * 0.12 * ha, 0.58, 0.95), (0.085 * ha, 0.17, 0.18 * ha), 0.06, -14)
        f.rod(f"back_leg_upper_{sd}", (x * 0.15, 0.62, 0.92), (x * 0.16, 0.54, 0.69), 0.115 * ha * lg ** 0.5, 0.066 * lg, 0.05)
        f.rod(f"back_leg_lower_{sd}", (x * 0.16, 0.55, 0.69), (x * 0.161, 0.79, 0.37), 0.066 * lg, 0.031 * lg, 0.03)
        f.ball(f"back_leg_lower_{sd}", (x * 0.16, 0.67, 0.58), (0.045 * lg, 0.06 * lg, 0.1), 0.035, -36)
        f.ball(f"back_leg_ankle_{sd}", (x * 0.161, 0.815, 0.355), (0.024, 0.032, 0.036), 0.025)
        f.rod(f"back_leg_ankle_{sd}", (x * 0.161, 0.795, 0.34), (x * 0.16, 0.75, 0.1), 0.031 * lg, 0.029 * lg, 0.025)
        for leg, y, gg in (("front", -0.45, g), ("back", 0.7, lg)):
            f.ball(f"{leg}_leg_foot_{sd}", (x * 0.152, y, 0.045), (0.056 * gg, 0.07 * gg, 0.044), 0.025)
            if s.get("cloven"):   # 둘로 갈라진 굽
                for i in (-1, 1):
                    f.rod(f"{leg}_leg_foot_{sd}", (x * 0.152 + i * 0.02, y + 0.01, 0.075), (x * 0.152 + i * 0.027, y - 0.075, 0.028), 0.03, 0.026, 0.008)
                continue
            for i in () if s.get("hoof") else (-1.5, -0.5, 0.5, 1.5):
                f.rod(f"{leg}_leg_foot_{sd}", (x * 0.152 + i * 0.02 * gg, y - 0.03, 0.045), (x * 0.152 + i * 0.031 * gg, y - (0.115 if abs(i) < 1 else 0.09) * gg, 0.026), 0.021 * gg, 0.017 * gg, 0.012)
    # 목: 어깨에서 굵게 나와 뒤통수로
    f.rod("spine_4", (0, -0.52, 1.04), (0, -0.8, 1.17), 0.165 * nk, 0.13 * nk, 0.09)
    f.rod("spine_5", (0, -0.78, 1.17), (0, -0.98, 1.27), 0.13 * nk, 0.105 * nk ** 0.5, 0.07)
    # 머리: 넓은 광대, 튀어나온 눈썹뼈, 긴 위턱
    ln, th = s["snout"]
    tip = -1.12 - 0.31 * ln
    f.ball("head", (0, -1.05, 1.31), (0.1 * th ** 0.4, 0.13, 0.085), 0.05, -10)
    f.ball("head", (0, -1.01, 1.385), (0.024, 0.1, 0.03), 0.03, -8)
    f.rod("nose", (0, -1.12, 1.285), (0, tip, 1.2), 0.068 * th, 0.036 * th, 0.04)
    f.ball("nose", (0, tip - 0.012, 1.215), (0.03 * th, 0.024, 0.024), 0.015)
    f.rod("mouth", (0, -1.09, 1.175 - s["jaw"] * 0.4), (0, tip + 0.045, 1.13 - s["jaw"]), 0.05 * th, 0.024 * th, 0.02)
    for sd, x in _sides():
        f.ball("head", (x * 0.075 * th ** 0.4, -1.04, 1.24), (0.045 * th ** 0.6, 0.085, 0.07), 0.035, -14)
        f.rod("head", (x * 0.035, -1.17, 1.35), (x * 0.092 * th ** 0.4, -1.09, 1.335), 0.021, 0.024, 0.02)
        f.rod("nose", (x * 0.036 * th, -1.17, 1.24), (x * 0.026 * th, tip + 0.04, 1.185), 0.03 * th, 0.019 * th, 0.018)
        torn = (0.55 if name in ("hound", "rift_beast") else s.get("torn", 1.0)) if sd == "l" else 1.0
        e = s["ear"]
        if torn == 0.0:
            continue
        f.rod("head", (x * 0.072, -0.99, 1.36), (x * (0.09 + 0.3 * e), -0.96 + e * 0.35, 1.38 + e * 0.85 * torn), 0.033, 0.009, 0.02)
    for bone, c, size, k in s.get("lumps", ()):   # 그 짐승에게만 있는 혹·주머니
        f.ball(bone, c, size, k)
    # 꼬리: 여우 꼬리가 아니라 힘줄만 남은 꼬리
    end, tk = s["tail"]
    pts = [(0.7, 1.04), (0.95, 0.98), (1.3, 0.93), (1.7, 0.95), (2.05, 1.0)]
    for i, bone in enumerate(("tail_1", "tail_2", "tail_3", "tail_4")):
        (y0, z0), (y1, z1) = pts[i], pts[i + 1]
        if y0 >= end:
            break
        q = min(1.0, (end - y0) / (y1 - y0))
        r0, r1 = 0.045 * tk * (1 - 0.2 * i), 0.045 * tk * (1 - 0.2 * (i + q))
        f.rod(bone, (0, y0, z0), (0, y0 + (y1 - y0) * q, z0 + (z1 - z0) * q), r0, r1, 0.03)
    return f


# ------------------------------------------------------------------ 겉면 뽑기(표면 그물)

def surface(f: Flesh, lo=(-0.44, -1.62, -0.06), hi=(0.44, 2.16, 1.66), cell: float = CELL) -> tuple:
    """거리장의 겉면(점, 네모). lo~hi 상자 안을 cell 간격으로 잰다."""
    lo, hi = np.array(lo, float), np.array(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int)
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    p = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v = np.concatenate([f.field(p[i:i + 8]) for i in range(0, n[0], 8)]).astype(np.float64)
    ins = v < 0
    corner = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cut = tuple(slice(0, m - 1) for m in n)
    cnt = sum(ins[tuple(slice(o[a], n[a] - 1 + o[a]) for a in range(3))].astype(int) for o in corner)
    live = (cnt > 0) & (cnt < 8)
    idx = -np.ones(live.shape, int)
    idx[live] = np.arange(live.sum())
    cells = np.argwhere(live)
    acc, num = np.zeros((len(cells), 3)), np.zeros(len(cells))
    for a in corner:
        for ax_i in range(3):
            if a[ax_i]:
                continue
            b = list(a)
            b[ax_i] = 1
            va = v[tuple((cells + a).T)]
            vb = v[tuple((cells + b).T)]
            m = (va < 0) != (vb < 0)
            t = va[m] / (va[m] - vb[m])
            q = (cells[m] + a).astype(float)
            q[:, ax_i] += t
            acc[m] += q
            num[m] += 1
    verts = lo + acc / num[:, None] * cell
    faces = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        sl = [slice(None)] * 3
        sl[a] = slice(0, n[a] - 1)
        sh = [slice(None)] * 3
        sh[a] = slice(1, n[a])
        cross = np.argwhere(ins[tuple(sl)] != ins[tuple(sh)])
        cross = cross[(cross[:, b] > 0) & (cross[:, c] > 0) & (cross[:, b] < n[b] - 1) & (cross[:, c] < n[c] - 1)]
        eb, ec = np.eye(3, dtype=int)[b], np.eye(3, dtype=int)[c]
        quad = np.stack([idx[tuple((cross - d).T)] for d in (eb + ec, ec, 0 * eb, eb)], -1)
        flip = ~ins[tuple(cross.T)]
        quad[flip] = quad[flip][:, ::-1]
        faces.append(quad)
    return verts, np.concatenate(faces)


def _normal(f: Flesh, p, e: float = 0.012):
    g = np.stack([f.field(p + d) - f.field(p - d) for d in np.eye(3) * e], -1)
    return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)


def _paint(o, cols) -> None:
    a = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.concatenate([np.asarray(cols), np.ones((len(cols), 1))], 1).astype(np.float32).ravel())


def hide(name: str, s: dict, f: Flesh, arm) -> None:
    verts, faces = surface(f)
    me = bpy.data.meshes.new("Hide")
    me.from_pydata(verts.tolist(), [], faces.tolist())
    o = bpy.data.objects.new("Beast_Hide", me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("Dec", "DECIMATE")
    m.ratio = s.get("tris", TRIS) / (len(faces) * 2)
    bpy.ops.object.modifier_apply(modifier="Dec")
    p = np.array([v.co for v in o.data.vertices])
    nor = _normal(f, p)
    ao = np.clip(f.field(p + nor * 0.1) / 0.1, 0.0, 1.0) * 0.6 + 0.4
    back, side, belly, tip = (np.array(c) for c in s["hide"])
    up = np.clip(nor[:, 2] * 0.5 + 0.5 + (p[:, 2] - 0.95) * 0.55, 0, 1)[:, None]
    col = np.where(up > 0.5, side + (back - side) * (up - 0.5) * 2, belly + (side - belly) * up * 2)
    low = np.clip((0.5 - p[:, 2]) / 0.35, 0, 1)
    nose = np.clip((-1.2 - p[:, 1]) / 0.14, 0, 1)
    k = np.maximum(low, nose)[:, None]
    col = col + (tip - col) * k
    rng = np.random.default_rng(4)
    blot = sum(np.sin(p @ rng.normal(size=3) * w + rng.uniform(0, 6)) for w in (7, 11, 17, 23)) / 4   # 얼룩·병든 살
    col = col * (1 + 0.28 * blot[:, None]) * ao[:, None]
    if "bald" in s:      # 털이 없는 맨살 자리 [가운데, 반지름, 색]: 핏줄이 비친다
        at, wide, skin = s["bald"]
        q = np.clip(1.25 - np.linalg.norm(p - np.array(at), axis=1) / wide, 0, 1)[:, None]
        vein = 1 - 0.45 * np.clip(1 - np.abs(np.sin(p[:, 1] * 31 + np.sin(p[:, 2] * 37) * 1.8)) * 4, 0, 1)[:, None]
        col = col + (np.array(skin) * vein * ao[:, None] - col) * np.minimum(q * 2, 1)
    if "crack" in s:
        q = crack(p)[:, None]
        col = col + (np.array(s["crack"]) - col) * q ** 2
    _paint(o, np.clip(col, 0.004, 1))
    H._skin(o, arm, f.weights(p))
    o.data.materials.append(H._material("beast_hide"))
    for q in o.data.polygons:
        q.use_smooth = True
    F._box_uv(o, 3.2)


# ------------------------------------------------------------------ 털·이빨·발톱

def _tuft(bm, col, layer, c: Vector, flow: Vector, up: Vector, ln: float, w: float, lift: float, root, tip) -> int:
    """털 다발 하나: 뿌리에서 넓고 끝이 뾰족하게 휜 세모 셋(양면)."""
    side = flow.cross(up).normalized()
    d = (flow + up * lift).normalized()
    a, b = bm.verts.new(c - side * w), bm.verts.new(c + side * w)
    mid = c + d * ln * 0.55 + up * ln * 0.05
    e, g = bm.verts.new(mid - side * w * 0.62), bm.verts.new(mid + side * w * 0.62)
    t = bm.verts.new(c + d * ln - up * ln * 0.12 * (1 - lift))
    for vs in ((a, b, g, e), (e, g, t)):
        bm.faces.new(vs)
    for v, x in ((a, 0.0), (b, 0.0), (e, 0.45), (g, 0.45), (t, 1.0)):
        col[v] = [root[i] + (tip[i] - root[i]) * x for i in range(3)]
    return 5


def fur(name: str, s: dict, f: Flesh, arm) -> None:
    """목덜미·어깨·등·옆구리·엉덩이 털. 뒤로 흐르고 아래로 처진다. 갈기는 등줄기를 따라 선다."""
    rng = random.Random(21)
    body = bpy.data.objects["Beast_Hide"]
    bm, col = bmesh.new(), {}
    polys, area = [], []
    for q in body.data.polygons:
        c, n = q.center, q.normal
        if c.z < 0.62 or c.y < -1.02 or c.y > 0.82:
            continue
        k = 1.0 if c.y < -0.3 else 0.55   # 앞몸이 더 텁수룩
        k *= 0.35 + 0.65 * max(0.0, min(1.0, n.z + 0.55))
        if s.get("warp", (0, 0))[1] > 0 and c.y < -0.58:
            k *= 2.2   # 목을 뽑아 올리면 그만큼 성겨진다
        if name == "beast_alpha" and c.y < -0.35 and n.z < 0:
            k = 0.9   # 우두머리는 가슴털이 드리운다
        if "patch" in s and noise.noise(Vector(c) * 5.5) < s["patch"]:
            continue   # 털이 뭉텅뭉텅 빠져 살이 드러난 자리
        if "bald" in s and (c - Vector(s["bald"][0])).length < s["bald"][1] * 0.95:
            continue
        polys.append(q)
        area.append(q.area * k)
    num, ln = s["tufts"]
    root, tip = s["fur"]
    pts = []
    for q in rng.choices(polys, area, k=num):
        n = Vector(q.normal)
        flow = Vector((n.x * 0.25, 1.0, -0.35 - 0.75 * (1 - max(n.z, 0)))) 
        if (q.center.y < -0.35 or s.get("droop")) and n.z < (0.6 if s.get("droop") else 0.1):
            flow = Vector((n.x * 0.2, 0.45, -1.0))
        flow = (flow - n * flow.dot(n)).normalized()
        h = ln * rng.uniform(0.7, 1.3) * (1.25 if q.center.y < -0.3 else 0.85)
        jit = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.02
        sh = rng.uniform(0.7, 1.25)
        _tuft(bm, col, None, Vector(q.center) + jit - n * 0.012, flow, n, h, h * rng.uniform(0.085, 0.13) * s.get("thin", 1.0), rng.uniform(0.08, 0.3), [x * sh for x in root], [x * sh for x in tip])
        pts.append(q.center)
    if s["mane"] > 0:
        for i in range(90):
            t = i / 89
            y = -1.0 + t * 1.15
            x = rng.uniform(-0.035, 0.035)
            z = _top(f, y)
            h = s["mane"] * (0.55 + 0.75 * math.sin(min(1.0, t * 1.25) * math.pi)) * rng.uniform(0.8, 1.2)
            _tuft(bm, col, None, Vector((x, y, z - 0.02)), Vector((x * 6, 1, 0.1)).normalized(), Vector((0, 0, 1)), h, 0.014 + h * 0.035, rng.uniform(0.6, 1.5), root, [c * 1.25 for c in tip])
    end = min(s["tail"][0], 2.0)
    if name in ("night_beast", "beast_alpha", "rift_beast") or s.get("brush"):
        for i in range(60):   # 꼬리 끝 술
            y = end - rng.uniform(0, 0.55)
            a = rng.uniform(0, math.tau)
            n = Vector((math.sin(a), 0, math.cos(a)))
            _tuft(bm, col, None, Vector((0, y, _tail_z(y))) + n * 0.02, Vector((0, 1, -0.25)).normalized(), n, ln * 1.3, 0.016, 0.3, root, tip)
    bm.verts.index_update()
    cols = [col[v] for v in bm.verts]
    o = H._new_object("Beast_Fur", bm, ["beast_tuft"], arm)
    o.data.materials[0].use_backface_culling = False
    _paint(o, cols)
    p = np.array([v.co for v in o.data.vertices])
    # 다발은 뿌리가 붙은 살을 따라야 찢어지지 않는다 → 다섯 점 모두 뿌리의 무게
    w = f.weights(p.reshape(-1, 5, 3)[:, :2].mean(1), 0.03)
    H._skin(o, arm, [w[i // 5] for i in range(len(p))])
    F._box_uv(o, 3.2)


def _top(f: Flesh, y: float) -> float:
    z = np.arange(0.7, 1.7, 0.01)
    d = f.field(np.stack([np.zeros_like(z), np.full_like(z, y), z], -1))
    hit = z[d < 0]
    return float(hit.max()) if len(hit) else 1.1


def _tail_z(y: float) -> float:
    return float(np.interp(y, (0.7, 0.95, 1.3, 1.7, 2.05), (1.04, 0.98, 0.93, 0.95, 1.0)))


def bones(name: str, s: dict, arm) -> None:
    """이빨·발톱(뼈 재질). 위 송곳니 둘, 아래 송곳니 둘, 그 뒤 잔니."""
    if s.get("hoof"):
        return
    rng = random.Random(8)
    ln, th = s["snout"]
    tip = -1.12 - 0.31 * ln
    big = 1.5 if name == "beast_alpha" else 1.15 if name in ("chain_hound", "rift_beast") else 1.0

    def add(label: str, bone: str, list_: list) -> None:
        bm = bmesh.new()
        for c, h, r, d in list_:
            G._shard(bm, Vector(c), h, r, Vector(d), rng)
        V._skinned(label, bm, ["beast_bone"], arm, bone)
    z1, z0 = 1.178, 1.145 - s["jaw"]
    up, dn = [], []
    for _, x in _sides():
        up.append(((x * 0.028 * th, tip + 0.045, z1), 0.085 * big, 0.012 * big, (x * 0.1, 0.12, -1)))
        dn.append(((x * 0.022 * th, tip + 0.075, z0), 0.06 * big, 0.01 * big, (x * 0.12, -0.05, 1)))
        for i in range(5 if name == "rift_beast" else 4):
            y = tip + 0.09 + i * 0.045
            up.append(((x * (0.034 + 0.004 * i) * th, y, z1 + 0.006 * i), 0.036, 0.009, (x * 0.15, 0.1, -1)))
            dn.append(((x * (0.03 + 0.004 * i) * th, y + 0.02, z0 + 0.01 * i), 0.03, 0.008, (x * 0.15, 0.0, 1)))
    if s.get("bite", True):      # 풀 뜯는 짐승은 이빨을 드러내지 않는다
        add("Beast_Fang_Up", "nose", up)
        add("Beast_Fang_Dn", "mouth", dn)
    for sd, x in _sides():
        if name == "crystal_predator":
            continue            # 발톱도 결정이다(wear_crystal_predator)
        if s.get("hoof"):
            continue            # 발굽은 hooves()
        for leg, y in (("front", -0.45), ("back", 0.7)):
            g = s["leg"] * (1.55 if name == "rift_beast" and sd == "l" and leg == "front" else 1.0)
            h = (0.075 * s.get("claw", 1.0) if leg == "front" else 0.055) * g
            add(f"Beast_Claw_{leg}_{sd}", f"{leg}_leg_foot_{sd}",
                [((x * 0.152 + i * 0.032 * g, y - (0.12 if abs(i) < 1 else 0.095) * g, 0.03), h, 0.01 * g, (i * 0.12, -1, -0.28)) for i in (-1.5, -0.5, 0.5, 1.5)])


def hooves(s: dict, arm) -> None:
    """갈라진 발굽: 발마다 쐐기 둘. 앞으로 뾰족하고 바닥이 넓다."""
    g = s["leg"]
    for sd, x in _sides():
        for leg, y in (("front", -0.45), ("back", 0.7)):
            bm = bmesh.new()
            for k in (-1, 1):
                c = Vector((x * 0.152 + k * 0.036 * g, y - 0.02, 0.0))
                top = [bm.verts.new(c + Vector((a * 0.030 * g, b * g, 0.085 * g + 0.01))) for a, b in ((-1, 0.05), (1, 0.05), (1, -0.045), (-1, -0.045))]
                low = [bm.verts.new(c + Vector((a * 0.038 * g, b * g, 0.002))) for a, b in ((-1, 0.06), (1, 0.06), (0.75 - 0.5 * k, -0.125), (-0.75 - 0.5 * k, -0.125))]
                for i in range(4):
                    bm.faces.new((top[i], top[(i + 1) % 4], low[(i + 1) % 4], low[i]))
                bm.faces.new(top[::-1])
                bm.faces.new(low)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            name = f"Beast_Hoof_{leg}_{sd}"
            V._skinned(name, bm, ["beast_tuft"], arm, f"{leg}_leg_foot_{sd}")
            _paint(bpy.data.objects[name], np.array([(0.035, 0.030, 0.027)] * 16))


def warp(s: dict) -> None:
    """목을 뽑아 올리거나(사슴) 머리를 땅으로 끌어내린다(멧돼지): 어깨 앞 살과 거기 달린 것을 (뒤로, 위로) 옮긴다. 뼈와 무게는 그대로."""
    dy, dz = s["warp"]
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        to = np.array(o.matrix_world)
        p = np.array([v.co for v in o.data.vertices]) @ to[:3, :3].T + to[:3, 3]
        at = p
        if o.name == "Beast_Fur":    # 털은 다발째 옮긴다: 점마다 옮기면 목에서 실처럼 늘어난다
            at = np.repeat(p.reshape(-1, 5, 3)[:, :2].mean(1), 5, axis=0)
        t = np.clip((-0.56 - at[:, 1]) / 0.44, 0, 1) * np.clip((at[:, 2] - 0.62) / 0.26, 0, 1)
        t = t * t * (3 - 2 * t)
        p[:, 1] += dy * t
        p[:, 2] += dz * t
        back = np.linalg.inv(to)
        p = p @ back[:3, :3].T + back[:3, 3]
        o.data.vertices.foreach_set("co", p.astype(np.float32).ravel())
        o.data.update()


# ------------------------------------------------------------------ 종류마다 덧붙인 것

def _band(bm, f: Flesh, y: float, w: float, thick: float, seg: int = 22) -> None:
    """몸 둘레에 딱 붙는 가죽 띠: 각마다 살 겉면까지의 거리를 재어 감는다."""
    c = np.array((0.0, y, 0.98))
    rows = [[], [], [], []]
    far = np.arange(0.02, 0.6, 0.004)
    for k in range(seg):
        a = math.tau * k / seg
        for i, yy in enumerate((y - w / 2, y + w / 2)):
            d = np.array((math.cos(a), 0.0, math.sin(a)))
            o = np.array((c[0], yy, c[2]))
            out = far[f.field(o + far[:, None] * d) > 0]
            r = float(out.min()) if len(out) else 0.25
            rows[i].append(bm.verts.new(o + d * (r - 0.004)))
            rows[3 - i].append(bm.verts.new(o + d * (r + thick)))
    for ra, rb in zip(rows, rows[1:] + rows[:1]):
        for k in range(seg):
            bm.faces.new((ra[k], ra[(k + 1) % seg], rb[(k + 1) % seg], rb[k])).material_index = 0


def wear_chain_hound(s: dict, f: Flesh, arm) -> None:
    rng = random.Random(3)
    c = Vector((0, -0.74, 1.14))
    bm = bmesh.new()
    r = 0.185
    dirs = V._ring(bm, c, Vector((0, -0.9, 0.42)), (r, r * 1.02), 0.085, 0.028, 18, 0)
    for k, d in enumerate(dirs):
        if k % 2 == 0:
            G._shard(bm, c + d * (r + 0.02), 0.1, 0.02, d, rng)
    F._chain(bm, [c + Vector((0, -0.05, -r - 0.02)), c + Vector((0.03, -0.02, -r - 0.18)), c + Vector((0.05, 0.05, -r - 0.42)), c + Vector((0.07, 0.16, -r - 0.62))], 0.075, 0.014, 0)
    V._skinned("Chain_Collar", bm, ["beast_iron"], arm, "spine_4")
    bm = bmesh.new()
    for y, w in ((-0.18, 0.09), (0.06, 0.06)):
        _band(bm, f, y, w, 0.016)
        F._box(bm, Vector((0, y, _top(f, y) + 0.016)), Vector((0.12, w * 1.2, 0.02)), Matrix.Identity(3), 1, 0.006)
    V._skinned("Chain_Harness", bm, ["beast_leather", "beast_iron"], arm, "spine_2")


def _horn(bm, pts: list, r0: float, sides: int = 7) -> None:
    """굽은 뿔: 점을 따라 가늘어지는 관, 마디 주름."""
    rows = []
    for i, p in enumerate(pts):
        t = i / (len(pts) - 1)
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = d.cross(Vector((0.3, 0.2, 1))).normalized()
        w = d.cross(u)
        r = r0 * (1 - t) ** 0.8 * (1.12 if i % 2 else 0.94) + 0.002
        rows.append([bm.verts.new(p + (u * math.cos(a) + w * math.sin(a)) * r) for a in (math.tau * k / sides for k in range(sides))])
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])


def wear_beast_alpha(s: dict, f: Flesh, arm) -> None:
    rng = random.Random(9)
    bm = bmesh.new()
    for _, x in _sides():
        pts = []
        for i in range(12):
            t = i / 11
            k = 0.62 if x > 0 and t > 0.62 else 1.0   # 왼뿔은 끝이 부러졌다
            t = min(t, 0.62) if x > 0 else t
            pts.append(Vector((x * (0.07 + 0.2 * math.sin(t * 1.9)), -1.03 + 0.62 * t, 1.4 + 0.3 * math.sin(t * 2.6) - 0.06 * t)))
            if x > 0 and k < 1:
                break
        _horn(bm, pts, 0.052)
    V._skinned("Alpha_Horns", bm, ["beast_bone"], arm, "head")
    for i, (bn, y, h) in enumerate((("spine_4", -0.72, 0.24), ("spine_4", -0.6, 0.32), ("spine_3", -0.47, 0.38), ("spine_3", -0.34, 0.34), ("spine_2", -0.2, 0.27), ("spine_2", -0.06, 0.2), ("spine_1", 0.08, 0.14))):
        bm = bmesh.new()
        z = _top(f, y)
        G._shard(bm, Vector((0, y, z - 0.03)), h, h * 0.13, Vector((0, 0.65, 1.0)), rng)
        for x in (1, -1):
            G._shard(bm, Vector((0.075 * x, y + 0.04, z - 0.07)), h * 0.62, h * 0.09, Vector((0.6 * x, 0.8, 0.8)), rng)
        V._skinned(f"Alpha_Spine_{i}", bm, ["beast_bone"], arm, bn)


def wear_rift_beast(s: dict, f: Flesh, arm) -> None:
    rng = random.Random(13)

    def grow(label: str, bone: str, c: Vector, n: int, h: float, d: Vector, wide: float) -> None:
        bm = bmesh.new()
        for i in range(n):
            q = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
            k = rng.uniform(0.45, 1.0) if i else 1.15
            G._shard(bm, c + q * wide * 0.5, h * k, h * k * 0.15, (d + q * 0.45).normalized(), rng)
        V._skinned(label, bm, ["crystal_twist"], arm, bone)
    grow("Rift_Shoulder", "front_leg_shoulder_l", Vector((0.17, -0.42, 1.12)), 9, 0.42, Vector((0.75, 0.35, 0.9)), 0.13)
    grow("Rift_Arm", "front_leg_lower_l", Vector((0.18, -0.37, 0.42)), 5, 0.2, Vector((0.8, 0.5, 0.4)), 0.09)
    grow("Rift_Back", "spine_1", Vector((0.05, 0.1, 1.1)), 5, 0.24, Vector((0.3, 0.45, 1.0)), 0.1)
    grow("Rift_Hip", "back_leg_pelvis_r", Vector((-0.15, 0.55, 1.05)), 4, 0.2, Vector((-0.7, 0.5, 0.8)), 0.08)
    grow("Rift_Skull", "head", Vector((0.05, -1.0, 1.38)), 4, 0.16, Vector((0.35, 0.6, 0.9)), 0.05)


def wear_crystal_predator(s: dict, f: Flesh, arm) -> None:
    """등줄기를 따라 뒤로 누운 긴 결정 갈기, 솟은 어깨 결정, 휜 결정 송곳니, 결정 발톱, 꼬리 끝 철퇴."""
    rng = random.Random(29)

    def part(label: str, bone: str, shards: list) -> None:
        bm = bmesh.new()
        for c, h, r, d in shards:
            G._shard(bm, Vector(c), h, r, Vector(d).normalized(), rng)
        V._skinned(label, bm, ["crystal_pale"], arm, bone)
    rows = (("head", -1.0, 0.22), ("spine_5", -0.88, 0.36), ("spine_4", -0.74, 0.52), ("spine_4", -0.60, 0.64), ("spine_3", -0.46, 0.74), ("spine_3", -0.32, 0.66),
            ("spine_2", -0.17, 0.52), ("spine_2", -0.02, 0.40), ("spine_1", 0.14, 0.32), ("spine_1", 0.30, 0.25), ("hips", 0.47, 0.20))
    for i, (bn, y, h) in enumerate(rows):
        z = _top(f, y)
        k = h * rng.uniform(0.9, 1.1)
        wide = 0.055 + h * 0.09
        part(f"Pred_Mane_{i}", bn, [((0, y, z - 0.05), k, k * 0.085, (rng.uniform(-0.08, 0.08), 0.95, 0.85))]
             + [((x * wide, y + rng.uniform(-0.03, 0.05), z - 0.06 - wide * 0.3), k * rng.uniform(0.55, 0.78), k * 0.065, (0.55 * x, 0.95, 0.7)) for x in (1, -1)]
             + [((x * wide * 1.75, y + rng.uniform(-0.04, 0.04), z - 0.11 - wide * 0.5), k * rng.uniform(0.3, 0.45), k * 0.05, (1.0 * x, 0.8, 0.45)) for x in (1, -1) if h > 0.3])
    for sd, x in _sides():
        big = 1.35 if x > 0 else 0.9          # 왼어깨가 더 크게 터졌다
        part(f"Pred_Shoulder_{sd}", f"front_leg_shoulder_{sd}",
             [((x * 0.19, -0.42 + rng.uniform(-0.08, 0.08), 1.06 + rng.uniform(-0.07, 0.07)), rng.uniform(0.18, 0.34) * big, 0.036 * big, (x * rng.uniform(0.7, 1.2), rng.uniform(0.2, 0.8), rng.uniform(0.3, 0.9))) for _ in range(6)])
        part(f"Pred_Elbow_{sd}", f"front_leg_lower_{sd}", [((x * 0.16, -0.33, 0.52), 0.24, 0.028, (x * 0.25, 1.0, 0.5)), ((x * 0.18, -0.34, 0.45), 0.15, 0.022, (x * 0.4, 1.0, 0.2))])
        part(f"Pred_Hock_{sd}", f"back_leg_ankle_{sd}", [((x * 0.16, 0.83, 0.36), 0.17, 0.022, (x * 0.15, 1.0, 0.5))])
        part(f"Pred_Cheek_{sd}", "head", [((x * 0.115, -1.0, 1.25 - 0.045 * i), 0.24 - 0.05 * i, 0.024, (x * 0.7, 1.0, 0.25 - 0.3 * i)) for i in range(3)])
        for leg, y in (("front", -0.45), ("back", 0.7)):
            h = 0.15 if leg == "front" else 0.09
            part(f"Pred_Claw_{leg}_{sd}", f"{leg}_leg_foot_{sd}", [((x * 0.152 + i * 0.039, y - (0.13 if abs(i) < 1 else 0.10), 0.045), h, 0.017, (i * 0.14, -1, -0.24)) for i in (-1.5, -0.5, 0.5, 1.5)])
    tip = -1.43
    for sd, x in _sides():
        bm = bmesh.new()
        _horn(bm, [Vector((x * (0.05 + 0.03 * math.sin(t * 3)), tip + 0.07 + 0.09 * t * t, 1.19 - 0.27 * t)) for t in (i / 7 for i in range(8))], 0.026)
        V._skinned(f"Pred_Sabre_{sd}", bm, ["crystal_pale"], arm, "nose")
    part("Pred_Maul", "tail_4", [((0, 1.98, 0.99), 0.3 * rng.uniform(0.7, 1.2), 0.045, (math.sin(a), 0.75, math.cos(a))) for a in (math.tau * k / 7 for k in range(7))] + [((0, 1.98, 0.99), 0.5, 0.06, (0, 1, 0.1))])
    part("Pred_Tail", "tail_3", [((0, 1.45 + 0.13 * i, 0.98), 0.16 + 0.03 * i, 0.024, (0, 0.9, 0.9)) for i in range(3)])
    # 갈라진 가슴에서 비어져 나온 결정
    part("Pred_Core", "chest", [((x * 0.05, -0.66, 0.9 - 0.05 * i), 0.13, 0.02, (x * 0.5, -1.0, -0.3 + 0.3 * i)) for i in range(3) for x in (1, -1)])


def wear_beast_barq(s: dict, f: Flesh, arm) -> None:
    """턱 밑까지 휘어 내려온 위 송곳니 둘과 아래에서 솟은 짧은 엄니."""
    ln, th = s["snout"]
    tip = -1.12 - 0.31 * ln
    for sd, x in _sides():
        bm = bmesh.new()
        _horn(bm, [Vector((x * (0.045 + 0.028 * math.sin(t * 3)), tip + 0.06 + 0.10 * t * t, 1.2 - 0.36 * t)) for t in (i / 8 for i in range(9))], 0.031)
        V._skinned(f"Barq_Sabre_{sd}", bm, ["beast_bone"], arm, "nose")
        bm = bmesh.new()
        _horn(bm, [Vector((x * (0.05 + 0.05 * t), tip + 0.14 - 0.02 * t, 1.09 - s["jaw"] + 0.17 * t)) for t in (i / 5 for i in range(6))], 0.018)
        V._skinned(f"Barq_Tusk_{sd}", bm, ["beast_bone"], arm, "mouth")


def _tube(bm, a: Vector, way: Vector, ln: float, r: float, bend: float, sides: int = 7) -> None:
    """속 빈 뼈 관: 끝이 뚫려 검은 속이 보인다. 뒤집은 안쪽 벽까지 한 줄로 잇는다."""
    way = way.normalized()
    rows = []
    for t, k in ((0, 1.25), (0.3, 0.92), (0.65, 0.95), (0.96, 1.16), (1.0, 1.0), (0.97, 0.72), (0.6, 0.5)):
        c = a + way * ln * t + Vector((0, bend * t * t, 0))
        u = way.cross(Vector((1, 0.2, 0))).normalized()
        w = way.cross(u)
        rows.append([bm.verts.new(c + (u * math.cos(q) + w * math.sin(q)) * r * k) for q in (math.tau * i / sides for i in range(sides))])
    for lo, hi in zip(rows, rows[1:]):
        for i in range(sides):
            bm.faces.new((lo[i], lo[(i + 1) % sides], hi[(i + 1) % sides], hi[i]))
    bm.faces.new(rows[-1])


def wear_beast_howler(s: dict, f: Flesh, arm) -> None:
    """어깨와 등줄기에 돋은 속 빈 뼈 관: 울음이 이 관으로 빠져 어디서 나는지 모르게 한다."""
    rng = random.Random(61)
    for bn, y, ln in (("spine_4", -0.56, 0.30), ("spine_3", -0.44, 0.46), ("spine_3", -0.31, 0.52), ("spine_2", -0.17, 0.40), ("spine_2", -0.03, 0.28), ("spine_1", 0.12, 0.18)):
        bm = bmesh.new()
        z = _top(f, y)
        for x in (1, -1):
            k = rng.uniform(0.75, 1.15)
            _tube(bm, Vector((x * 0.055, y + rng.uniform(-0.03, 0.03), z - 0.05)), Vector((x * rng.uniform(0.25, 0.5), 0.42, 1.0)), ln * k, 0.026 + 0.018 * k * ln, 0.16 * ln)
        V._skinned(f"Howler_{bn}_{y}", bm, ["beast_tuft"], arm, bn)
        o = bpy.data.objects[f"Howler_{bn}_{y}"]
        ring = [(0.10, 0.085, 0.070), (0.20, 0.175, 0.145), (0.27, 0.24, 0.20), (0.33, 0.295, 0.245), (0.30, 0.27, 0.225), (0.03, 0.026, 0.024), (0.006, 0.005, 0.005)]
        _paint(o, np.array([ring[(i // 7) % 7] for i in range(len(o.data.vertices))]))


def wear_beast_mane(s: dict, f: Flesh, arm) -> None:
    """목을 둘러 부챗살로 선 뼈가시 갈기. 뿌리는 잿빛, 끝은 희다. 꼬리 끝에도 한 다발."""
    rng = random.Random(67)

    def quills(label: str, bone: str, list_: list) -> None:
        bm, tone = bmesh.new(), []
        for c, h, d in list_:
            d = Vector(d).normalized()
            u = d.cross(Vector((0.3, 1, 0.2))).normalized()
            w = d.cross(u)
            r = 0.011 + h * 0.013
            rows = []
            for t, k, shade in ((0.0, 0.7, 0.05), (0.18, 1.0, 0.09), (0.5, 0.8, 0.20), (0.8, 0.42, 0.34), (1.0, 0.06, 0.44)):
                at = Vector(c) + d * h * t + Vector((0, h * 0.22 * t * t, 0))
                rows.append([bm.verts.new(at + (u * math.cos(q) + w * math.sin(q)) * r * k) for q in (0, math.tau / 3, math.tau * 2 / 3)])
                tone += [(shade * 1.05, shade, shade * 0.88)] * 3
            for lo, hi in zip(rows, rows[1:]):
                for i in range(3):
                    bm.faces.new((lo[i], lo[(i + 1) % 3], hi[(i + 1) % 3], hi[i]))
        V._skinned(label, bm, ["beast_tuft"], arm, bone)
        _paint(bpy.data.objects[label], np.array(tone))
    for bn, y, h, half in (("spine_5", -0.88, 0.34, 1.9), ("spine_4", -0.74, 0.50, 1.8), ("spine_4", -0.60, 0.62, 1.6), ("spine_3", -0.45, 0.60, 1.25), ("spine_3", -0.31, 0.50, 0.95), ("spine_2", -0.16, 0.38, 0.65), ("spine_1", 0.02, 0.26, 0.4)):
        z, row = _top(f, y), []
        n = int(6 + half * 9)
        for i in range(n):
            a = half * (2 * i / (n - 1) - 1) + rng.uniform(-0.08, 0.08)
            rad = 0.16 + 0.05 * abs(math.sin(a))
            row.append(((math.sin(a) * rad, y + rng.uniform(-0.04, 0.04), z - 0.17 + math.cos(a) * 0.14), h * rng.uniform(0.62, 1.1) * (1 - 0.16 * abs(a)), (math.sin(a) * 0.95, 0.75, math.cos(a))))
        quills(f"Mane_{bn}_{y}", bn, row)
    quills("Mane_Tail", "tail_2", [((0, 1.22 + rng.uniform(-0.06, 0.08), 0.94), rng.uniform(0.2, 0.36), (math.sin(q), 1.1, math.cos(q))) for q in (math.tau * i / 14 for i in range(14))])


def wear_beast_hunger(s: dict, f: Flesh, arm) -> None:
    """가죽을 뚫고 나온 갈비 끝과, 찢어진 입 안쪽에 어지럽게 난 둘째 줄 이빨. 어깨에는 삼키다 걸린 뼈가 비어져 나왔다."""
    rng = random.Random(71)
    for sd, x in _sides():
        bm = bmesh.new()
        for i in range(5):
            y = -0.36 + 0.105 * i
            pts = [Vector((x * (0.130 + 0.075 * math.sin(t * 2.4)), y + 0.05 * t, 1.02 - (0.30 + 0.03 * (i % 2)) * t)) for t in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)]
            _horn(bm, pts, 0.026, 6)
        V._skinned(f"Hunger_Rib_{sd}", bm, ["beast_bone"], arm, "spine_2")
        bm = bmesh.new()
        for i in range(8):
            y = -1.42 + 0.05 * i
            G._shard(bm, Vector((x * (0.040 + 0.004 * i), y, 1.165 - s["jaw"] + 0.013 * i)), rng.uniform(0.05, 0.10), 0.011, Vector((x * rng.uniform(0.0, 0.7), rng.uniform(-0.4, 0.2), 1)).normalized(), rng)
        V._skinned(f"Hunger_Teeth_{sd}", bm, ["beast_bone"], arm, "mouth")
    bm = bmesh.new()
    for c, h, d in (((0.10, -0.40, 1.22), 0.42, (0.7, 0.5, 1.0)), ((-0.12, -0.28, 1.18), 0.32, (-0.8, 0.7, 0.8)), ((-0.05, -0.50, 1.24), 0.24, (-0.3, 0.1, 1.0))):
        d = Vector(d).normalized()
        _tube(bm, Vector(c) - d * 0.06, d, h, 0.024, 0.02, 6)
    V._skinned("Hunger_Bones", bm, ["beast_bone"], arm, "spine_3")


def wear_beast_reed(s: dict, f: Flesh, arm) -> None:
    """등에 붙어 자란 갈대: 가는 줄기 다발이 등줄기를 따라 비스듬히 선다."""
    rng = random.Random(31)
    for bn, y0 in (("spine_3", -0.4), ("spine_2", -0.12), ("spine_1", 0.16), ("hips", 0.46)):
        bm = bmesh.new()
        for _ in range(11):
            x, y = rng.uniform(-0.15, 0.15), y0 + rng.uniform(-0.14, 0.14)
            G._shard(bm, Vector((x, y, _top(f, y) - 0.05 - abs(x) * 0.35)), rng.uniform(0.22, 0.5), 0.011, Vector((x * 2.2, rng.uniform(0.3, 0.9), 1.0)).normalized(), rng)
        V._skinned(f"Reed_{bn}", bm, ["beast_tuft"], arm, bn)
        o = bpy.data.objects[f"Reed_{bn}"]
        _paint(o, np.array([(0.17, 0.155, 0.085)] * len(o.data.vertices)))


def wear_beast_cliff(s: dict, f: Flesh, arm) -> None:
    """뒤로 넘어가 볼 옆으로 한 바퀴 말린 굵은 뿔."""
    for _, x in _sides():
        bm = bmesh.new()
        pts = []
        for i in range(19):
            t = i / 18
            a = 0.75 + t * 5.0
            r = 0.23 * (1 - 0.45 * t)
            pts.append(Vector((x * (0.075 + 0.17 * t), -0.94 - r * math.cos(a) * 0.95 + 0.09, 1.38 + r * math.sin(a) - 0.05)))
        _horn(bm, pts, 0.078)
        V._skinned(f"Cliff_Horn_{x}", bm, ["beast_bone"], arm, "head")


def wear_beast_cinder(s: dict, f: Flesh, arm) -> None:
    """살이 타 드러난 등뼈: 검게 그은 가시가 줄지어 선다."""
    rng = random.Random(37)
    for bn, y, h in (("spine_4", -0.62, 0.13), ("spine_3", -0.42, 0.17), ("spine_2", -0.2, 0.18), ("spine_2", 0.0, 0.16), ("spine_1", 0.2, 0.14), ("hips", 0.42, 0.11)):
        bm = bmesh.new()
        G._shard(bm, Vector((0, y, _top(f, y) - 0.03)), h, 0.024, Vector((0, 0.55, 1.0)).normalized(), rng)
        V._skinned(f"Cinder_{bn}_{y}", bm, ["beast_tuft"], arm, bn)
        o = bpy.data.objects[f"Cinder_{bn}_{y}"]
        _paint(o, np.array([(0.10, 0.09, 0.085)] * len(o.data.vertices)))


def wear_beast_salt(s: dict, f: Flesh, arm) -> None:
    """이마에 겹겹이 굳은 소금 판과 등줄기의 소금 덩이. 모난 덩이라 결정과 달리 희고 뭉툭하다."""
    rng = random.Random(41)

    def lumps(label: str, bone: str, at: list) -> None:
        bm = bmesh.new()
        for c, r in at:
            m = Matrix.Translation(Vector(c)) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X") @ Matrix.Diagonal((1.0, rng.uniform(0.8, 1.2), rng.uniform(0.6, 0.95), 1.0))
            bmesh.ops.create_cube(bm, size=r * 1.5, matrix=m)
        V._skinned(label, bm, ["beast_tuft"], arm, bone)
        o = bpy.data.objects[label]
        _paint(o, np.array([[0.36 * k, 0.355 * k, 0.335 * k] for k in (0.8 + 0.25 * rng.random() for _ in o.data.vertices)]))
    lumps("Salt_Brow", "head", [((x * 0.055, -1.13 + 0.07 * i, 1.38 + 0.03 * i), 0.085 - 0.006 * i) for i in range(4) for x in (1, -1)] + [((0, -1.17, 1.36), 0.085), ((0, -1.02, 1.46), 0.09)])
    for bn, y, r in (("spine_4", -0.68, 0.13), ("spine_3", -0.46, 0.2), ("spine_3", -0.3, 0.17), ("spine_2", -0.1, 0.13), ("spine_1", 0.12, 0.1), ("hips", 0.4, 0.085)):
        z = _top(f, y)
        lumps(f"Salt_{bn}_{y}", bn, [((rng.uniform(-0.12, 0.12), y + rng.uniform(-0.08, 0.08), z - 0.03 - rng.uniform(0, 0.05)), r * rng.uniform(0.55, 1.0)) for _ in range(6)])


def wear_beast_den(s: dict, f: Flesh, arm) -> None:
    """무너진 굴을 등에 진 채 나왔다: 어깨 혹에 박힌 돌판과 끊긴 나무뿌리(g1.3.826)."""
    rng = random.Random(59)
    bm = bmesh.new()
    for x, y, h, r, lean in ((-0.13, -0.62, 0.30, 0.15, -0.5), (0.10, -0.48, 0.38, 0.17, 0.35), (-0.04, -0.30, 0.27, 0.15, -0.15), (0.17, -0.20, 0.21, 0.12, 0.7), (-0.18, -0.12, 0.18, 0.11, -0.8), (0.02, 0.04, 0.17, 0.11, 0.2)):
        c = Vector((x, y, _top(f, y) - 0.05 - abs(x) * 0.35))
        m = Matrix.Translation(c) @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Rotation(rng.uniform(-0.5, -0.1), 4, "X") @ Matrix.Rotation(rng.uniform(-0.6, 0.6), 4, "Z")
        ring = []
        for z, k in ((-0.25, 1.0), (0.55, 0.86), (1.0, 0.42)):   # 위로 갈수록 떨어져 나간 판
            row = []
            for i in range(6):
                a = math.tau * i / 6 + rng.uniform(-0.2, 0.2)
                row.append(bm.verts.new(m @ Vector((math.cos(a) * r * k * rng.uniform(0.75, 1.1), math.sin(a) * r * 0.36 * k, h * (z + rng.uniform(-0.1, 0.1))))))
            ring.append(row)
        for lo, hi in zip(ring, ring[1:]):
            for i in range(6):
                bm.faces.new((lo[i], lo[(i + 1) % 6], hi[(i + 1) % 6], hi[i]))
        bm.faces.new(ring[-1])
    V._skinned("Den_Slabs", bm, ["beast_tuft"], arm, "spine_3")
    o = bpy.data.objects["Den_Slabs"]
    top = [v.co.z for v in o.data.vertices]
    _paint(o, np.array([[0.150 * k, 0.142 * k, 0.130 * k] for k in (0.45 + 0.9 * (z - min(top)) / (max(top) - min(top)) for z in top)]))
    bm = bmesh.new()
    for side, y, ln in ((-1, -0.66, 0.42), (1, -0.56, 0.5), (-1, -0.36, 0.55), (1, -0.24, 0.44), (-1, -0.02, 0.40), (1, 0.08, 0.36)):   # 돌틈에서 옆구리로 늘어진 뿌리
        z = _top(f, y)
        pts = [Vector((side * (0.06 + 0.30 * t ** 0.8 + rng.uniform(-0.02, 0.02)), y + 0.16 * t + rng.uniform(-0.04, 0.04), z + 0.05 - ln * t * t * 1.25)) for t in (0.0, 0.22, 0.45, 0.7, 1.0)]
        _horn(bm, pts, 0.024, 5)
    V._skinned("Den_Roots", bm, ["beast_tuft"], arm, "spine_3")
    o = bpy.data.objects["Den_Roots"]
    _paint(o, np.array([[0.20, 0.155, 0.105]] * len(o.data.vertices)))


def wear_beast_deer(s: dict, f: Flesh, arm) -> None:
    """사람 키만 한 뿔: 굵은 줄기 둘이 옆으로 벌어졌다 안으로 굽고, 갈래마다 먹은 빛이 결정으로 맺혔다. 목 앞 털과 등에도 빛 조각."""
    rng = random.Random(47)
    bm, lit = bmesh.new(), bmesh.new()

    def beam(x: float, t: float) -> Vector:
        return Vector((x * (0.055 + 0.62 * math.sin(t * 2.15)), -1.0 + 0.50 * math.sin(t * 2.6) - 0.16 * t, 1.39 + 0.80 * t))
    for _, x in _sides():
        last = 0.72 if x > 0 else 1.0       # 왼뿔은 끝이 부러졌다
        _horn(bm, [beam(x, last * i / 13) for i in range(14)], 0.052)
        for t, ln in ((0.07, 0.34), (0.26, 0.40), (0.45, 0.42), (0.63, 0.36), (0.82, 0.28)):
            if t > last:
                continue
            a = beam(x, t)
            d = Vector((x * rng.uniform(0.05, 0.4), -0.85, 0.35 + 0.9 * t)).normalized()
            _horn(bm, [a + d * ln * q + Vector((0, 0, 0.44 * ln * q * q)) for q in (i / 6 for i in range(7))], 0.034 - 0.012 * t)
            for _ in range(3):       # 갈래 뿌리에 맺힌 빛
                at = a + Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), 0.0))
                G._shard(lit, at, rng.uniform(0.12, 0.22), 0.028, Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.8, 0.4), 1.0)).normalized(), rng)
    V._skinned("Deer_Antlers", bm, ["beast_bone"], arm, "head")
    V._skinned("Deer_Light", lit, ["crystal_eaten"], arm, "head")
    for bn, y, n in (("spine_3", -0.42, 7), ("spine_2", -0.14, 5), ("spine_1", 0.14, 3)):
        bm = bmesh.new()
        for _ in range(n):
            yy = y + rng.uniform(-0.12, 0.12)
            xx = rng.uniform(-0.09, 0.09)
            G._shard(bm, Vector((xx, yy, _top(f, yy) - 0.03 - abs(xx) * 0.5)), rng.uniform(0.10, 0.20), 0.022, Vector((xx * 5, 0.5, 1.0)).normalized(), rng)
        V._skinned(f"Deer_Back_{bn}", bm, ["crystal_eaten"], arm, bn)
    bm, col = bmesh.new(), {}
    for _ in range(170):             # 목 앞에 늘어진 털
        y = rng.uniform(-0.98, -0.56)
        a = rng.uniform(-0.9, 0.9)
        c = Vector((math.sin(a) * 0.1, y - 0.03, 1.06 + (-0.56 - y) * 0.42 - math.cos(a) * 0.09))
        n = Vector((math.sin(a), -0.35, -math.cos(a))).normalized()
        _tuft(bm, col, None, c, Vector((math.sin(a) * 0.25, 0.25, -1.0)).normalized(), n, s["ruff"] * rng.uniform(0.7, 1.25), 0.02, 0.25, (0.07, 0.062, 0.053), (0.30, 0.27, 0.23))
    bm.verts.index_update()
    cols = [col[v] for v in bm.verts]
    o = H._new_object("Deer_Ruff", bm, ["beast_tuft"], arm)
    o.data.materials[0].use_backface_culling = False
    _paint(o, cols)
    p = np.array([v.co for v in o.data.vertices])
    w = f.weights(p.reshape(-1, 5, 3)[:, :2].mean(1), 0.03)
    H._skin(o, arm, [w[i // 5] for i in range(len(p))])
    F._box_uv(o, 3.2)


def wear_beast_boar(s: dict, f: Flesh, arm) -> None:
    """아래턱에서 볼 밖으로 휘어 솟은 엄니 넷, 납작한 코, 왼어깨에 박힌 부러진 쟁기(나무 자루와 쇠 보습)."""
    ln, th = s["snout"]
    tip = -1.12 - 0.31 * ln
    for _, x in _sides():
        bm = bmesh.new()
        _horn(bm, [Vector((x * (0.05 + 0.15 * math.sin(t * 2.4)), tip + 0.10 + 0.05 * math.sin(t * 3) - 0.05 * t, 1.10 + 0.38 * t)) for t in (i / 9 for i in range(10))], 0.036)
        _horn(bm, [Vector((x * (0.06 + 0.10 * math.sin(t * 2.2)), tip + 0.19, 1.13 + 0.20 * t)) for t in (i / 6 for i in range(7))], 0.022)
        V._skinned(f"Boar_Tusk_{x}", bm, ["beast_bone"], arm, "mouth")
    bm = bmesh.new()
    F._box(bm, Vector((0, tip - 0.03, 1.212)), Vector((0.115, 0.03, 0.095)), Matrix.Identity(3), 0, 0.02)
    V._skinned("Boar_Snout", bm, ["beast_tuft"], arm, "nose")
    o = bpy.data.objects["Boar_Snout"]
    _paint(o, np.array([(0.13, 0.085, 0.075)] * len(o.data.vertices)))
    # 쟁기: 자루가 어깨를 비스듬히 뚫고 나와 뒤로 눕고, 앞쪽 끝에 녹슨 보습
    bm = bmesh.new()
    a, b = Vector((0.26, -0.78, 0.98)), Vector((-0.10, 0.28, 1.82))
    rot = (b - a).normalized().to_track_quat("Y", "Z").to_matrix()
    F._box(bm, (a + b) / 2, Vector((0.075, (b - a).length, 0.085)), rot, 0, 0.012)
    for q, side in ((0.80, 0.30), (0.94, -0.26)):
        F._box(bm, a.lerp(b, q) + rot @ Vector((side * 0.5, 0, 0.03)), Vector((abs(side) + 0.1, 0.05, 0.05)), rot, 0, 0.008)
    for q in (0.42, 0.62):
        F._box(bm, a.lerp(b, q), Vector((0.115, 0.05, 0.125)), rot, 1, 0.006)
    V._skinned("Boar_Plough", bm, ["beast_leather", "beast_iron"], arm, "spine_3")
    bm = bmesh.new()
    vs = [bm.verts.new(a + rot @ Vector(v)) for v in ((-0.07, 0.12, 0.09), (0.09, 0.14, 0.03), (0.02, 0.16, -0.10), (0.05, -0.34, -0.13), (0.21, 0.02, 0.10))]
    for t in ((0, 1, 2), (0, 3, 4), (0, 4, 1), (1, 4, 3), (1, 3, 2), (2, 3, 0)):
        bm.faces.new([vs[i] for i in t])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    V._skinned("Boar_Share", bm, ["beast_iron"], arm, "spine_3")


def _moss(label: str, bone: str, f: Flesh, arm, spots: list, ln: float, rng) -> None:
    """살 위에 덮인 이끼: 짧고 촘촘한 풀빛 다발. spots = [(x, y, 퍼진 반지름, 다발 수)]"""
    bm, col = bmesh.new(), {}
    for x0, y0, r, n in spots:
        for _ in range(n):
            a, d = rng.uniform(0, math.tau), r * math.sqrt(rng.random())
            x, y = x0 + math.cos(a) * d, y0 + math.sin(a) * d
            z = np.arange(0.5, 1.75, 0.01)
            hit = z[f.field(np.stack([np.full_like(z, x), np.full_like(z, y), z], -1)) < 0]
            if not len(hit):
                continue
            up = Vector((x * 2.4, 0.1, 1.0)).normalized()
            flow = Vector((x * 5 + rng.uniform(-0.4, 0.4), rng.uniform(-0.2, 0.8), -0.75))
            flow = (flow - up * flow.dot(up)).normalized()
            h = ln * rng.uniform(0.6, 1.4)
            k = rng.uniform(0.65, 1.3)
            _tuft(bm, col, None, Vector((x, y, float(hit.max()) - 0.012)), flow, up, h, h * 0.16, rng.uniform(0.2, 0.7),
                  (0.030 * k, 0.040 * k, 0.014 * k), (0.115 * k, 0.150 * k, 0.045 * k))
    bm.verts.index_update()
    cols = [col[v] for v in bm.verts]
    V._skinned(label, bm, ["beast_tuft"], arm, bone)
    o = bpy.data.objects[label]
    o.data.materials[0].use_backface_culling = False
    _paint(o, cols)


SPINE = (("spine_4", -0.7), ("spine_3", -0.42), ("spine_2", -0.12), ("spine_1", 0.18), ("hips", 0.48))


def _bark(o, col) -> None:
    """뿌리 껍질: 각지지 않게 이어 칠하고, 길게 번지는 얼룩만 남긴다."""
    for p in o.data.polygons:
        p.use_smooth = True
    ks = [0.88 + 0.34 * noise.noise(v.co * 7.0) + 0.14 * noise.noise(v.co * 23.0) for v in o.data.vertices]
    _paint(o, np.array([[c * k for c in col] for k in ks]))


def wear_beast_root(s: dict, f: Flesh, arm) -> None:
    """등을 뚫고 자란 뿌리 줄기와 그 사이를 메운 이끼, 목을 한 바퀴 돈 굴레 자국."""
    rng = random.Random(53)
    for bn, y in SPINE:
        _moss(f"Root_Moss_{bn}", bn, f, arm, [(0.0, y, 0.24, 90), (0.2, y, 0.17, 44), (-0.2, y, 0.17, 44)], 0.13, rng)
        bm = bmesh.new()
        z = _top(f, y)
        for k in range(5 if bn in ("spine_4", "spine_3") else 4):
            x = (-1 if k % 2 else 1) * rng.uniform(0.03, 0.2)
            up = rng.uniform(0.16, 0.36) * (1.35 if bn in ("spine_4", "spine_3") else 0.85)
            back = rng.uniform(0.1, 0.36)
            side = math.copysign(rng.uniform(0.12, 0.34), x)
            q = Vector((x, y + rng.uniform(-0.12, 0.12), z - 0.09 - abs(x) * 0.3))
            wob = rng.uniform(0, 6)
            # 살에서 솟았다 휘어 다시 옆구리로 내려가는 뿌리
            pts = [q + Vector((side * t + 0.022 * math.sin(wob + t * 9), back * t + 0.03 * math.sin(wob + t * 7), up * math.sin(t * 2.5) - 0.12 * t * t)) for t in (i / 10 for i in range(11))]
            _horn(bm, pts, rng.uniform(0.028, 0.052), 9)
            m = pts[5]
            _horn(bm, [m + Vector((side * 0.5 * t, back * 0.4 * t, 0.16 * t + 0.02 * math.sin(wob + t * 8))) for t in (i / 5 for i in range(6))], 0.018)
        V._skinned(f"Root_{bn}", bm, ["beast_tuft"], arm, bn)
        o = bpy.data.objects[f"Root_{bn}"]
        _bark(o, (0.150, 0.112, 0.076))
    # 이마에서 뒤로 넘어간 뿌리 뿔(양쪽 길이가 다르다)
    for sd, x in _sides():
        bm = bmesh.new()
        n = 1.0 if x > 0 else 0.72
        pts = [Vector((x * (0.07 + 0.25 * t * n), -1.02 + 0.42 * t * n + 0.03 * math.sin(t * 9), 1.4 + 0.30 * math.sin(t * 2.0) * n)) for t in (i / 22 for i in range(23))]
        _horn(bm, pts, 0.05, 12)
        for i, h in ((8, 0.2), (14, 0.15)):
            _horn(bm, [pts[i] + Vector((x * 0.1 * t, -0.35 * h * t * t, h * t)) for t in (j / 7 for j in range(8))], 0.026, 9)
        V._skinned(f"Root_Horn_{sd}", bm, ["beast_tuft"], arm, "head")
        o = bpy.data.objects[f"Root_Horn_{sd}"]
        _bark(o, (0.165, 0.126, 0.088))
    # 굴레가 파먹은 자리: 털이 벗겨진 살 띠
    bm = bmesh.new()
    _band(bm, f, -0.86, 0.045, 0.012)
    V._skinned("Root_Scar", bm, ["beast_tuft"], arm, "spine_5")
    o = bpy.data.objects["Root_Scar"]
    _paint(o, np.array([[0.105 * k, 0.042 * k, 0.032 * k] for k in (0.7 + 0.5 * rng.random() for _ in o.data.vertices)]))


def wear_beast_cub(s: dict, f: Flesh, arm) -> None:
    rng = random.Random(59)
    for bn, y in SPINE[1:4]:
        _moss(f"Cub_Moss_{bn}", bn, f, arm, [(0.0, y, 0.15, 34)], 0.09, rng)


def _strap(bm, f: Flesh, a: Vector, n: Vector, w: float, thick: float, seg: int = 18, mat: int = 0) -> None:
    """a를 지나 n에 수직인 면으로 살 둘레를 감는 가죽끈(머리 굴레처럼 비스듬한 띠)."""
    n = n.normalized()
    u = n.cross(Vector((1, 0, 0))).normalized()
    v = Vector((1, 0, 0))
    rows = [[], [], [], []]
    far = np.arange(0.01, 0.4, 0.003)
    for k in range(seg):
        t = math.tau * k / seg
        d = u * math.cos(t) + v * math.sin(t)
        for i, off in enumerate((-w / 2, w / 2)):
            o = a + n * off
            out = far[f.field(np.array(o) + far[:, None] * np.array(d)) > 0]
            r = float(out.min()) if len(out) else 0.12
            rows[i].append(bm.verts.new(o + d * (r - 0.004)))
            rows[3 - i].append(bm.verts.new(o + d * (r + thick)))
    for ra, rb in zip(rows, rows[1:] + rows[:1]):
        for k in range(seg):
            bm.faces.new((ra[k], ra[(k + 1) % seg], rb[(k + 1) % seg], rb[k])).material_index = mat


def _crown(f: Flesh, y: float, z0: float) -> float:
    """살 속 높이 z0에서 위로 올라가 처음 살을 벗어나는 높이."""
    z = z0 + np.arange(0.0, 0.4, 0.003)
    d = f.field(np.stack([np.zeros_like(z), np.full_like(z, y), z], -1))
    return float(z[d > 0].min())


def wear_beast_bridle(s: dict, f: Flesh, arm) -> None:
    """도브가 만든 머리 굴레(주둥이 띠·이마 띠·턱 밑 끈)와 목띠. 이마 쇠에 이벤이 룬을 박았다."""
    bm = bmesh.new()
    _strap(bm, f, Vector((0, -1.29, 1.20)), Vector((0, -1, -0.1)), 0.05, 0.012)      # 주둥이 띠
    _strap(bm, f, Vector((0, -0.95, 1.25)), Vector((0, -0.95, 0.3)), 0.05, 0.012)    # 귀 뒤 띠
    for x in (1, -1):                                                                 # 볼 끈: 두 띠를 잇는다
        rows = []
        for i in range(8):
            t = i / 7
            y, z = -1.29 + 0.35 * t, 1.215 + 0.045 * t
            for off in (-0.02, 0.02):
                o = np.array((0.0, y, z + off))
                far = np.arange(0.01, 0.4, 0.003)
                out = far[f.field(o + far[:, None] * np.array((x, 0.0, 0.0))) > 0]
                r = float(out.min()) if len(out) else 0.08
                rows += [bm.verts.new((x * (r - 0.004), y, z + off)), bm.verts.new((x * (r + 0.011), y, z + off))]
        for i in range(7):
            q = [rows[i * 4 + k] for k in (0, 1, 3, 2)]
            n = [rows[i * 4 + 4 + k] for k in (0, 1, 3, 2)]
            for k in range(4):
                bm.faces.new((q[k], q[(k + 1) % 4], n[(k + 1) % 4], n[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    V._skinned("Bridle_Head", bm, ["beast_tuft"], arm, "head")      # 털과 같은 재질에 가죽 빛만 칠한다(그리는 조각을 늘리지 않게)
    o = bpy.data.objects["Bridle_Head"]
    _paint(o, np.array([[0.040, 0.022, 0.013]] * len(o.data.vertices)))
    bm = bmesh.new()
    _strap(bm, f, Vector((0, -0.84, 1.19)), Vector((0, -0.9, 0.42)), 0.075, 0.018, 22)   # 목띠
    F._box(bm, Vector((0, -0.8, _crown(f, -0.8, 1.17) + 0.014)), Vector((0.08, 0.09, 0.03)), Matrix.Rotation(-0.42, 3, "X"), 0, 0.006)
    V._skinned("Bridle_Collar", bm, ["beast_tuft"], arm, "spine_5")
    o = bpy.data.objects["Bridle_Collar"]
    _paint(o, np.array([[0.040, 0.022, 0.013]] * len(o.data.vertices)))
    # 이마 쇠: 가운데에 룬 결정이 박혀 있다
    bm = bmesh.new()
    y = -1.09
    z = _crown(f, y, 1.3)
    F._box(bm, Vector((0, y, z - 0.004)), Vector((0.09, 0.12, 0.03)), Matrix.Rotation(0.42, 3, "X"), 0, 0.008)
    V._skinned("Bridle_Plate", bm, ["beast_iron"], arm, "head")


def wear_beast_stag(s: dict, f: Flesh, arm) -> None:
    """갈래마다 결정이 자란 큰 뿔(왼뿔은 두 갈래가 부러졌다), 목 밑에 늘어진 털, 등과 뿔에 붙은 이끼."""
    rng = random.Random(71)
    for sd, x in _sides():
        beam, ice = bmesh.new(), bmesh.new()
        # 줄기: 옆 뒤로 벌어졌다가 위 앞으로 휘어 올라간다
        def at(t: float) -> Vector:
            return Vector((x * (0.05 + 0.62 * math.sin(t * 1.75)), -1.0 + 0.44 * math.sin(t * 2.7) - 0.16 * t * t, 1.41 + 0.98 * t ** 1.15))
        pts = [at(i / 20) for i in range(21)]
        _horn(beam, pts, 0.052, 10)
        for i, h, out, fore in ((2, 0.34, 0.25, -1.0), (6, 0.36, 0.5, -0.85), (10, 0.42, 0.75, -0.5), (13, 0.38, 0.35, 0.35), (16, 0.32, 0.9, -0.2)):
            broke = x > 0 and i in (6, 13)
            h *= 0.4 if broke else 1.0
            d = Vector((x * out, fore, 0.35))
            tine = [pts[i] + d * h * t * 0.75 + Vector((0, 0, h * 0.8 * t * t)) for t in (j / 7 for j in range(8))]
            _horn(beam, tine, 0.03, 8)
            if not broke:
                for k in range(3):
                    G._shard(ice, tine[5] + Vector((rng.uniform(-0.02, 0.02), rng.uniform(-0.02, 0.02), 0.01 * k)), rng.uniform(0.10, 0.19), rng.uniform(0.016, 0.024),
                             (tine[7] - tine[4]).normalized() + Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(-0.1, 0.5))), rng)
        for i in range(4, 20):   # 줄기를 따라 돋은 잔 결정
            for _ in range(2 if i > 9 else 1):
                G._shard(ice, pts[i], rng.uniform(0.06, 0.15), rng.uniform(0.012, 0.02), Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.0, 1))).normalized(), rng)
        V._skinned(f"Stag_Antler_{sd}", beam, ["beast_tuft"], arm, "head")
        _bark(bpy.data.objects[f"Stag_Antler_{sd}"], (0.085, 0.068, 0.050))
        V._skinned(f"Stag_Ice_{sd}", ice, ["crystal_glade"], arm, "head")
    # 목 밑과 가슴에 늘어진 긴 털
    bm, col = bmesh.new(), {}
    root, tip = s["fur"]
    for i in range(170):
        t = rng.random()
        y = -0.94 + 0.42 * t
        x = rng.uniform(-0.09, 0.09)
        z = float(np.interp(y, (-0.94, -0.8, -0.6, -0.5), (1.13, 1.04, 0.86, 0.76))) + abs(x) * 0.6
        h = rng.uniform(0.13, 0.25)
        _tuft(bm, col, None, Vector((x, y, z + 0.03)), Vector((x * 1.5, 0.25, -1.0)).normalized(), Vector((x * 4, -1.0, 0.1)).normalized(), h, h * 0.13, rng.uniform(0.0, 0.25), root, [c * 1.15 for c in tip])
    cols = [col[v] for v in bm.verts]
    V._skinned("Stag_Beard", bm, ["beast_tuft"], arm, "spine_4")
    _paint(bpy.data.objects["Stag_Beard"], cols)
    for bn, y in SPINE[:3]:
        _moss(f"Stag_Moss_{bn}", bn, f, arm, [(rng.uniform(-0.05, 0.05), y, 0.15, 34)], 0.08, rng)


WEAR = {"beast_howler": wear_beast_howler, "beast_mane": wear_beast_mane, "beast_hunger": wear_beast_hunger, "beast_den": wear_beast_den, "beast_deer": wear_beast_deer, "beast_boar": wear_beast_boar, "beast_stag": wear_beast_stag, "beast_bridle": wear_beast_bridle, "beast_root": wear_beast_root, "beast_cub": wear_beast_cub, "beast_barq": wear_beast_barq, "beast_reed": wear_beast_reed, "beast_cliff": wear_beast_cliff, "beast_cinder": wear_beast_cinder, "beast_salt": wear_beast_salt, "crystal_predator": wear_crystal_predator, "chain_hound": wear_chain_hound, "beast_alpha": wear_beast_alpha, "rift_beast": wear_rift_beast}


def build(src: str, out_dir: str, name: str) -> None:
    arm, body = V._load(src)
    bpy.data.objects.remove(body)
    s = SPEC[name]
    f = flesh(name, s)
    if "crack" in s:
        f.relief = lambda p: -0.016 * crack(p)
    hide(name, s, f, arm)
    fur(name, s, f, arm)
    bones(name, s, arm)
    if name in WEAR:
        WEAR[name](s, f, arm)
    if s.get("hoof"):
        hooves(s, arm)
    if "warp" in s:
        warp(s)
    path = os.path.join(out_dir, name + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=False, export_skins=True, export_morph=False, export_yup=True,
                              export_image_format="NONE", export_materials="EXPORT", export_cameras=False, export_lights=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print(f"씀 {path} · 삼각형 {tris}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[1:])
    for n in (a.only.split(",") if a.only else SPEC):
        build(a.src, a.out, n)


if __name__ == "__main__":
    main()
