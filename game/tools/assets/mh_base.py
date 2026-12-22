"""MakeHuman 기본 몸 불러오기(g1.3.65) — bpy 없이도 쓰는 부분(몸 조립 mh_ghoul.py · 피부 질감 mh_skin_tex.py가 같이 씀).

MakeHuman base.obj·targets는 2020년 9월 CC0로 풀린 자료(makehumancommunity/makehuman 저장소 makehuman/data).
"""
from __future__ import annotations

import os
import urllib.request

import numpy as np

MH_COMMIT = "a8bc2d54ff0ac92e78ff71431b1023eda42bf482"   # makehumancommunity/makehuman — 받은 때의 판(고정)
MH_RAW = f"https://raw.githubusercontent.com/makehumancommunity/makehuman/{MH_COMMIT}/makehuman/data/"

TARGETS = [   # 감염자 — (MakeHuman targets 아래 경로, 세기) — MakeHuman 거시 모양과 같은 섞기: 성별·나이(인종 셋 1/3씩) + 근육·체중
    ("macrodetails/african-male-young.target", 1 / 3),
    ("macrodetails/asian-male-young.target", 1 / 3),
    ("macrodetails/caucasian-male-young.target", 1 / 3),
    ("macrodetails/universal-male-young-minmuscle-minweight.target", 1.0),
    ("expression/units/caucasian/mouth-open.target", 0.7),
    ("expression/units/caucasian/mouth-depression.target", 0.6),
    ("expression/units/caucasian/mouth-retraction.target", 0.25),
    ("expression/units/caucasian/eyebrows-left-down.target", 0.8),
    ("expression/units/caucasian/eyebrows-right-down.target", 0.8),
    ("expression/units/caucasian/nose-left-elevation.target", 0.5),
    ("expression/units/caucasian/nose-right-elevation.target", 0.5),
]


HUMAN_BASE = [("macrodetails/african-male-young.target", 1 / 3), ("macrodetails/asian-male-young.target", 1 / 3),
              ("macrodetails/caucasian-male-young.target", 1 / 3)]
RAIDER_TARGETS = HUMAN_BASE + [   # 사슬 약탈단(사람 적, g1.3.66): 다부진 몸 + 찌푸린 얼굴
    ("macrodetails/universal-male-young-averagemuscle-averageweight.target", 0.45),
    ("macrodetails/universal-male-young-maxmuscle-averageweight.target", 0.55),
    ("expression/units/caucasian/eyebrows-left-down.target", 0.5),
    ("expression/units/caucasian/eyebrows-right-down.target", 0.5),
    ("expression/units/caucasian/mouth-compression.target", 0.4),
]
CAMP_M_TARGETS = HUMAN_BASE + [   # 야영지 사람(g1.3.68) 남자: 보통 몸 — 버티며 사는 사람(근육·체중 보통)
    ("macrodetails/universal-male-young-averagemuscle-averageweight.target", 1.0),
]
CAMP_F_TARGETS = [   # 야영지 사람(g1.3.68) 여자: 보통 몸
    ("macrodetails/african-female-young.target", 1 / 3),
    ("macrodetails/asian-female-young.target", 1 / 3),
    ("macrodetails/caucasian-female-young.target", 1 / 3),
    ("macrodetails/universal-female-young-averagemuscle-averageweight.target", 1.0),
]


ELDER_F_TARGETS = [   # 횃불지기 세라(g1.3.87, 시안 j01 「나이를 알 수 없는 노파」): 늙은 여자 몸 — 마른 편
    ("macrodetails/african-female-old.target", 1 / 3),
    ("macrodetails/asian-female-old.target", 1 / 3),
    ("macrodetails/caucasian-female-old.target", 1 / 3),
    ("macrodetails/universal-female-old-averagemuscle-minweight.target", 1.0),
]


HERO_TARGETS = HUMAN_BASE + [   # 주인공 광전사(g1.3.88, 시안 full_warrior_m·port_warrior_m · 아트 규칙 3-1 「넓은 역삼각형」):
    # 20~30대 · 근육 많고 마른 편(싸우며 떠도는 몸) · 이상적 비율 · 넓은 어깨(V자 몸통) · 각진 턱·굵은 목 · 굳은 눈썹
    ("macrodetails/universal-male-young-maxmuscle-averageweight.target", 0.6),
    ("macrodetails/universal-male-young-maxmuscle-minweight.target", 0.4),
    ("macrodetails/proportions/male-young-maxmuscle-averageweight-idealproportions.target", 0.8),
    ("torso/torso-vshape-incr.target", 0.5),
    ("chin/chin-width-incr.target", 0.35),
    ("head/head-square.target", 0.3),
    ("neck/neck-scale-horiz-incr.target", 0.3),
    ("expression/units/caucasian/eyebrows-left-down.target", 0.3),
    ("expression/units/caucasian/eyebrows-right-down.target", 0.3),
    # 2판(돌려 보기: 앳된 소년 얼굴로 읽혔다 — 시안은 30대 거친 얼굴): 얼굴 나이 · 광대 · 꺼진 볼 · 앞으로 나온 턱
    ("head/head-age-incr.target", 0.55),
    ("cheek/l-cheek-bones-incr.target", 0.45),
    ("cheek/r-cheek-bones-incr.target", 0.45),
    ("cheek/l-cheek-inner-decr.target", 0.4),
    ("cheek/r-cheek-inner-decr.target", 0.4),
    ("chin/chin-prominent-incr.target", 0.3),
    ("eyebrows/eyebrows-trans-down.target", 0.25),
]


# g1.3.129 사람 뼈대 적 새 몸(mh_foes.py): 묘역의 문지기(늙은 거인)·갱도의 감독관 모르크(살찐 거구)
OLD_BASE = [("macrodetails/african-male-old.target", 1 / 3), ("macrodetails/asian-male-old.target", 1 / 3),
            ("macrodetails/caucasian-male-old.target", 1 / 3)]
GATE_TARGETS = OLD_BASE + [   # 늙고 거대한 몸: 근육·살 최대, 두꺼운 몸통·목
    ("macrodetails/universal-male-old-maxmuscle-maxweight.target", 1.0),
    ("torso/torso-scale-depth-incr.target", 0.45),
    ("neck/neck-scale-horiz-incr.target", 0.6),
    ("armslegs/r-upperarm-scale-horiz-incr.target", 0.4),
    ("armslegs/l-upperarm-scale-horiz-incr.target", 0.4),
]
MORC_TARGETS = HUMAN_BASE + [   # 살찐 거구 감독: 근육·살 최대 + 불룩한 배 + 굵은 목, 찌푸린 얼굴
    ("macrodetails/universal-male-young-maxmuscle-maxweight.target", 1.0),
    ("stomach/stomach-pregnant-incr.target", 0.4),
    ("torso/torso-scale-depth-incr.target", 0.3),
    ("neck/neck-scale-horiz-incr.target", 0.7),
    ("head/head-age-incr.target", 0.5),
    ("expression/units/caucasian/eyebrows-left-down.target", 0.7),
    ("expression/units/caucasian/eyebrows-right-down.target", 0.7),
    ("expression/units/caucasian/mouth-open.target", 0.35),
]


def load_obj(path: str):
    V, VT, faces = [], [], []
    g = None
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vt "):
            VT.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("g "):
            g = line.split()[1]
        elif line.startswith("f "):
            idx = []
            for t in line.split()[1:]:
                p = t.split("/")
                idx.append((int(p[0]) - 1, int(p[1]) - 1 if len(p) > 1 and p[1] else -1))
            faces.append((g, idx))
    return np.array(V, np.float64), np.array(VT, np.float64), faces


def apply_targets(V: np.ndarray, root: str, targets: list | None = None) -> None:
    for rel, w in (TARGETS if targets is None else targets):
        path = os.path.join(root, "targets", rel)
        if not os.path.exists(path):
            print("목표 없음(건너뜀):", rel)
            continue
        for line in open(path):
            if not line.strip() or line.startswith("#"):
                continue
            p = line.split()
            V[int(p[0])] += w * np.array([float(p[1]), float(p[2]), float(p[3])])


def to_blender(V: np.ndarray) -> np.ndarray:
    """MakeHuman(위 +y, 앞 +z, dm) → Blender(위 +z, 앞 -y, m)."""
    return np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1) * 0.1


# 눈 도우미 UV(두 눈 모두 0.76~0.813 · 0.932~0.957 한 귀퉁이)를 0~1로 늘이는 상자(g1.3.88 주인공 눈알 질감):
# 그대로면 1024 질감에서 눈 하나가 약 280텍셀이라 홍채가 4텍셀뿐 → hero_mh.py(눈 UV)와 mh_skin_tex.hero_eyes(굽기)가 같이 쓴다
EYE_UV_BOX = (0.758, 0.930, 0.058, 0.029)


def eye_uv(u: float, v: float) -> tuple[float, float]:
    x0, y0, w, h = EYE_UV_BOX
    return (u - x0) / w, (v - y0) / h


def group_ids(faces, name: str) -> list[int]:
    return sorted({i for g, f in faces if g == name for i, _ in f})


def fitted_body(root: str, top: float = 1.81, targets: list | None = None):
    """목표를 입히고 Blender 좌표(m)로 바꿔 발바닥 0 · 키 top으로 맞춘 꼭짓점 + UV + 면.
    top = 옛 감염자 키(머리 꼭대기, glb에서 잰 값) — 몸 조립과 질감 굽기가 같은 자리를 쓴다."""
    V, VT, faces = load_obj(os.path.join(root, "3dobjs", "base.obj"))
    apply_targets(V, root, targets)
    Vb = to_blender(V)
    ids = group_ids(faces, "body")
    lo, hi = Vb[ids, 2].min(), Vb[ids, 2].max()
    Vb = (Vb - np.array([0.0, 0.0, lo])) * (top / (hi - lo))
    return Vb, VT, faces

# 꺼진 등불 수도원(지상 던전 기준서 v1 4장): 마지막 등불지기 오르엔 = 마르고 키 큰 늙은 몸(살·근육 최소, 좁은 몸통, 긴 목)
LAMPKEEPER_TARGETS = OLD_BASE + [
    ("macrodetails/universal-male-old-minmuscle-minweight.target", 1.0),
    ("torso/torso-scale-horiz-decr.target", 0.35),
    ("neck/neck-scale-vert-incr.target", 0.5),
    ("stomach/stomach-pregnant-decr.target", 0.4),
]

# 무너진 외성 보루(지상 던전 기준서 v1 5장)의 잠식된 수비대: 망자 얼굴(감염자 표정) + 마른 감염자보다 다부진 병사 몸(근육 보통·살 적음)
GARRISON_TARGETS = TARGETS[:3] + [("macrodetails/universal-male-young-averagemuscle-minweight.target", 1.0)] + TARGETS[4:]
# 교대 없는 문지기 드랄(보스): 키 크고 근육질인 젊은 병사 몸(넓은 어깨 V자·굵은 목) — 문지기(늙고 살찐 거구)·오르엔(마른 노인)과 다른 몸매
DRALL_TARGETS = TARGETS[:3] + [
    ("macrodetails/universal-male-young-maxmuscle-minweight.target", 1.0),
    ("torso/torso-vshape-incr.target", 0.6),
    ("neck/neck-scale-horiz-incr.target", 0.5),
    ("armslegs/r-upperarm-scale-horiz-incr.target", 0.25),
    ("armslegs/l-upperarm-scale-horiz-incr.target", 0.25),
    ("expression/units/caucasian/mouth-open.target", 0.4),
    ("expression/units/caucasian/eyebrows-left-down.target", 0.8),
    ("expression/units/caucasian/eyebrows-right-down.target", 0.8),
]


def fetch(root: str) -> None:
    """필요한 파일만 내려받기(기본 몸 1.7MB + 목표 열몇 개) → root/3dobjs·root/targets."""
    files = ["3dobjs/base.obj"] + sorted({"targets/" + rel for rel, _w in TARGETS + RAIDER_TARGETS + CAMP_M_TARGETS + CAMP_F_TARGETS
                                           + ELDER_F_TARGETS + HERO_TARGETS + GATE_TARGETS + MORC_TARGETS
                                           + LAMPKEEPER_TARGETS + GARRISON_TARGETS + DRALL_TARGETS})
    for rel in files:
        path = os.path.join(root, rel)
        if os.path.exists(path):
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with urllib.request.urlopen(MH_RAW + rel, timeout=60) as r:
            open(path, "wb").write(r.read())
        print("받음", rel)
