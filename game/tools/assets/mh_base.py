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


HERO_TARGETS = HUMAN_BASE + [   # 주인공 파수꾼(다시 짓기 12-21, 성훈 님 「잘생기고 이쁘게 — 로스트아크 캐릭터처럼」):
    # 20대 미형 · 8등신(작은 머리·긴 다리·긴 목) · 넓은 어깨 V자 · 날렵한 턱선 · 곧고 좁은 코 · 또렷한 큰 눈.
    # g1.3.88의 얼굴 나이·꺼진 볼·튀어나온 턱(거친 30대)은 가까이서 유인원처럼 읽혔다 → 뺌.
    ("macrodetails/universal-male-young-maxmuscle-averageweight.target", 0.65),
    ("macrodetails/universal-male-young-maxmuscle-minweight.target", 0.35),
    ("macrodetails/proportions/male-young-maxmuscle-averageweight-idealproportions.target", 1.0),
    ("armslegs/l-upperarm-shoulder-muscle-incr.target", 0.3),
    ("armslegs/r-upperarm-shoulder-muscle-incr.target", 0.3),
    ("torso/torso-muscle-pectoral-incr.target", 0.25),
    ("torso/torso-vshape-incr.target", 0.6),
    ("hip/hip-scale-horiz-decr.target", 0.15),
    ("armslegs/upperlegs-height-incr.target", 0.35),
    ("armslegs/lowerlegs-height-incr.target", 0.3),
    ("neck/neck-scale-vert-incr.target", 0.35),
    ("head/head-scale-horiz-decr.target", 0.2),
    ("head/head-scale-vert-decr.target", 0.1),
    ("head/head-scale-depth-decr.target", 0.1),
    # 얼굴: 어리게 · 갸름한 달걀형 + 역삼각 턱(V선) · 광대 살짝 · 볼살 빼기
    ("head/head-age-decr.target", 0.35),
    ("head/head-oval.target", 0.6),
    ("head/head-invertedtriangular.target", 0.25),
    ("chin/chin-width-decr.target", 0.25),
    ("chin/chin-height-incr.target", 0.15),
    ("chin/chin-prominent-incr.target", 0.2),
    ("chin/chin-bones-incr.target", 0.25),
    ("cheek/l-cheek-bones-incr.target", 0.25),
    ("cheek/r-cheek-bones-incr.target", 0.25),
    ("cheek/l-cheek-volume-decr.target", 0.3),
    ("cheek/r-cheek-volume-decr.target", 0.3),
    ("forehead/forehead-scale-vert-decr.target", 0.15),
    # 눈: 조금 크고 바깥 끝이 살짝 올라간 아몬드 눈 · 눈 밑 처짐 없음
    ("eyes/l-eye-scale-incr.target", 0.25),
    ("eyes/r-eye-scale-incr.target", 0.25),
    ("eyes/l-eye-corner2-up.target", 0.2),
    ("eyes/r-eye-corner2-up.target", 0.2),
    ("eyes/l-eye-bag-decr.target", 0.6),
    ("eyes/r-eye-bag-decr.target", 0.6),
    ("eyes/l-eye-height2-incr.target", 0.35),
    ("eyes/r-eye-height2-incr.target", 0.35),
    ("eyes/l-eye-height1-incr.target", 0.2),
    ("eyes/r-eye-height1-incr.target", 0.2),
    ("eyes/l-eye-push1-in.target", 0.2),
    ("eyes/r-eye-push1-in.target", 0.2),
    # 코: 좁고 곧게 · 콧볼 작게 · 콧날 혹 없음
    ("nose/nose-scale-horiz-decr.target", 0.3),
    ("nose/nose-width1-decr.target", 0.25),
    ("nose/nose-width2-decr.target", 0.3),
    ("nose/nose-width3-decr.target", 0.3),
    ("nose/nose-flaring-decr.target", 0.45),
    ("nose/nose-point-width-decr.target", 0.35),
    ("nose/nose-hump-decr.target", 0.4),
    ("nose/nose-scale-vert-incr.target", 0.1),
    ("nose/nose-scale-depth-incr.target", 0.2),
    ("nose/nose-point-up.target", 0.1),
    # 입: 조금 좁고 윗입술 활 또렷
    ("mouth/mouth-scale-horiz-decr.target", 0.12),
    ("mouth/mouth-cupidsbow-incr.target", 0.35),
    ("mouth/mouth-lowerlip-volume-incr.target", 0.15),
    ("mouth/mouth-upperlip-volume-incr.target", 0.1),
    ("mouth/mouth-angles-up.target", 0.25),
    # 눈썹: 낮고 곧게(또렷한 눈매)
    ("eyebrows/eyebrows-trans-down.target", 0.15),
    ("eyebrows/eyebrows-trans-forward.target", 0.3),   # 눈두덩이 깊게(또렷한 눈매)
    ("forehead/forehead-trans-forward.target", 0.15),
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


def fetch(root: str) -> None:
    """필요한 파일만 내려받기(기본 몸 1.7MB + 목표 열몇 개) → root/3dobjs·root/targets."""
    files = ["3dobjs/base.obj"] + sorted({"targets/" + rel for rel, _w in TARGETS + RAIDER_TARGETS + CAMP_M_TARGETS + CAMP_F_TARGETS
                                           + ELDER_F_TARGETS + HERO_TARGETS})
    for rel in files:
        path = os.path.join(root, rel)
        if os.path.exists(path) and os.path.getsize(path) > 0:
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with urllib.request.urlopen(MH_RAW + rel, timeout=60) as r:
            data = r.read()   # 다 받은 뒤에 쓴다(받다 끊기면 빈 파일이 남아 다음 굽기가 조용히 틀렸다)
        open(path, "wb").write(data)
        print("받음", rel)
