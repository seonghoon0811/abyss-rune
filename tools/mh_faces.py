"""주인공 얼굴 후보 만들기 — 언리얼 편집기 안에서 도는 파이썬(메타휴먼 크리에이터 파이썬 API, UE 5.8+).

집 PC에서 (편집기 창이 떠서 스크립트를 돌린다 — 렌더가 필요해 명령줄 전용(-run=pythonscript)으로는 안 됨):
  "C:/Users/coolg/Epic Games/UE_5.9/Engine/Binaries/Win64/UnrealEditor.exe" C:/AbyssMH/AbyssMH.uproject ^
      -ExecutePythonScript="C:/AbyssMH/mh_faces.py --round r1 --n 8 --seed 21 --quit" -log

하는 일(후보마다 하나씩 — 램 16GB·VRAM 6GB라 동시에 하나만 띄운다):
  1. /Game/Hero/<round>/Cand_NN 메타휴먼 캐릭터 자산을 새로 만든다(남자, 기본 얼굴 = 모델 평균).
  2. 얼굴 계수: 평균 + 무작위 정체성 × sigma, 그다음 평균 쪽으로 pull 만큼 당긴다.
     평균에 가까운 얼굴일수록 매력적으로 보인다는 「평균 얼굴 효과」를 쓰되, 후보끼리는 알아보게 다르게.
  3. 미형 손질(--ideal 0~1): 랜드마크를 구역으로 나눠 V자 턱선·조금 긴 아래 얼굴·또렷한 턱끝·높은 광대·
     조금 큰 눈·가는 콧방울. 랜드마크 번호의 뜻은 몰라도 되게 얼굴 틀(좌우·위아래·앞뒤)로 구역을 나눈다.
  4. 몸: 키 182cm·넓은 어깨·가는 허리·긴 다리(로스트아크 남자 직업 비율). 이름이 맞는 제약만 건다.
  5. 머리카락·눈썹·수염·피부·눈 색: 후보마다 다르게(아래 HAIR_PREF 등, 실제 WI_ 이름에 부분 일치).
  6. 사진: 정면·3/4·게임 시점(위 45°) 세 장 — SceneCapture2D → 렌더 타깃 → PNG.
  7. manifest.json: 후보별 씨앗·계수 파일·머리·피부 값 → 성훈 님이 번호를 고르면 그 값에서 다듬는다.

API 이름·필드가 판마다 조금씩 달라 실패한 단계는 건너뛰고 manifest의 errors에 적는다.
집 PC 쪽(C:/AbyssMH/docs/mh_api_reference.txt, 예제 18개)에 맞춰 「FIT」 표시한 곳을 고쳐 돌린다.
"""
from __future__ import annotations

import json
import math
import os
import random
import sys
import time
import traceback

import unreal  # type: ignore

ARGS = sys.argv[1:]


def arg(name: str, default: str) -> str:
    if name in ARGS:
        return ARGS[ARGS.index(name) + 1]
    return default


ROUND = arg("--round", "r1")
N = int(arg("--n", "8"))
SEED = int(arg("--seed", "21"))
SIGMA = float(arg("--sigma", "0.9"))      # 무작위 정체성 크기(기본 얼굴 계수의 표준편차 배수, 기본이 0이면 절대값)
PULL = float(arg("--pull", "0.45"))       # 평균 쪽으로 당기는 몫(0 = 무작위 그대로, 1 = 평균 얼굴)
IDEAL = float(arg("--ideal", "0.7"))      # 미형 손질 세기(0 = 끔)
ONLY = arg("--only", "")                  # "3,5" 처럼 몇 번만 다시
FROM = arg("--from", "")                  # 2차: 고른 후보의 계수 json에서 시작(그 주위로 작게 흔듦)
OUT = arg("--out", "C:/AbyssMH/Saved/Faces")
PKG = f"/Game/Hero/{ROUND}"
QUIT = "--quit" in ARGS
SIZE = int(arg("--size", "1024"))

OUT_DIR = os.path.join(OUT, ROUND)
os.makedirs(OUT_DIR, exist_ok=True)
errors: list[str] = []
manifest: dict = {"round": ROUND, "sex": arg("--sex", "m"), "mf": arg("--mf", ""), "seed": SEED, "sigma": SIGMA, "pull": PULL, "ideal": IDEAL, "candidates": [], "errors": errors}

# 후보마다 고를 머리 모양(WI_ 이름에 부분 일치, 대소문자 무시) — 방랑자 남자: 짧은~중간 길이, 흐트러진 결.
# 실제 39개 이름을 보고 FIT. 일치가 없으면 남은 것 중 'Long·Bun·Braid·Pony'가 없는 것에서 고른다.
SEX = arg("--sex", "m")
MF = arg("--mf", "")   # 'Masculine/Feminine' 몸 제약(-2~2) 직접 지정 — 부호는 스모크 테스트로 확인
# FIT(5.9 로컬): 실제 WI_ 이름(39종)에서 골랐다. 앞에서부터 후보 순서대로 돈다.
if SEX == "f":
    HAIR_PREF = ["L_StraightBangs", "M_Layered", "L_Straight", "M_BobStraight", "M_SideSweptFringe", "M_BobBangs", "S_BobLayered", "M_BobSlick"]
    BROW_PREF = ["M_SlightArch", "M_Fine", "M_Natural", "S_FlatThin", "M_Thin", "S_Shaded"]
else:
    HAIR_PREF = ["S_SideSweptFringe", "M_SideSweptFringe", "M_Layered", "S_Messy", "S_Casual", "S_SlickBack", "S_Clean", "L_MessyClumps"]
    BROW_PREF = ["M_Natural", "M_Thick", "M_Full", "M_FlatThick", "M_Dense", "M_Swept"]
HAIR_AVOID = ["Bun", "Braid", "Pony", "Afro", "Bald", "Buzz", "Mohawk", "Coil", "Cornrow", "360", "HairLoss", "Recede", "Updo", "Pixie", "Twisted"]
# 수염: 로스트아크 남자 직업처럼 대부분 깔끔하게. 후보 몇 개만 옅은 수염. 여자는 없음.
BEARD_PREF = ["S_Stubble", "M_Stubble"]
BEARD_EVERY = 10 ** 6   # 로아 남자 직업처럼 전원 면도(스모크 m1에서 구레나룻이 붙어 끔)
# 피부: 밝은~중간 톤. (u, v)는 메타휴먼 피부색 판의 자리(0~1), 기본 (0.5, 0.5).
SKIN_TONES = [(0.45, 0.48), (0.50, 0.50), (0.42, 0.46), (0.55, 0.50), (0.47, 0.45), (0.40, 0.50), (0.52, 0.47), (0.44, 0.52)]
# FIT: 5.9엔 눈 프리셋 필드가 없다 → 홍채 무늬(IRIS001~009)만 후보마다 바꾼다
IRIS = ["IRIS003", "IRIS007", "IRIS002", "IRIS009", "IRIS005", "IRIS001", "IRIS004", "IRIS008"]
# FIT: 5.9 몸 제약 이름 — Height, Across Shoulder, Chest, Waist, Hip, Muscularity, Masculine/Feminine …
if SEX == "f":
    BODY_CM = {"height": 168.0, "across shoulder": 37.0, "chest": 88.0, "waist": 64.0, "hip": 92.0, "fat": -0.6}
else:
    BODY_CM = {"height": 182.0, "across shoulder": 42.0, "chest": 104.0, "waist": 80.0, "hip": 96.0, "muscularity": 0.6, "fat": -0.8}
if MF:
    BODY_CM["masculine/feminine"] = float(MF)

sub = unreal.get_editor_subsystem(unreal.MetaHumanCharacterEditorSubsystem)
actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
assets = unreal.AssetToolsHelpers.get_asset_tools()


def log(*a) -> None:
    unreal.log("[mh_faces] " + " ".join(str(x) for x in a))


def fail(where: str) -> None:
    msg = f"{where}: {traceback.format_exc(limit=3)}"
    errors.append(msg)
    unreal.log_warning("[mh_faces] " + msg)


# ---------------------------------------------------------------------------------------------- 자산 만들기
def create_character(name: str):
    path = f"{PKG}/{name}"
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        unreal.EditorAssetLibrary.delete_asset(path)
    # FIT: example_create_asset.py 와 같은 팩토리·클래스 이름으로
    ch = assets.create_asset(name, PKG, unreal.MetaHumanCharacter, unreal.new_object(type=unreal.MetaHumanCharacterFactoryNew))
    if ch is None:
        raise RuntimeError("create_asset 가 None")
    # t1 스모크 2: 편집기 창 없이 편집하면 피부 질감이 회색으로 남음 → 예제(spawn/live_edit)처럼 메타휴먼 편집기를 연다
    if "--no-editor" not in ARGS:
        unreal.get_editor_subsystem(unreal.AssetEditorSubsystem).open_editor_for_assets([ch])
    if not sub.is_object_added_for_editing(ch) and not sub.try_add_object_to_edit(ch):
        raise RuntimeError("try_add_object_to_edit 실패")
    return ch


# ---------------------------------------------------------------------------------------------- 얼굴 계수
def face_coefficients(ch, rng: random.Random, base_override: list[float] | None) -> list[float]:
    # FIT(5.9 로컬 확인): 배열은 [조각 수 P=22] 다음 조각마다 [배율 1, 회전 쿼터니언 4, 위치 3, 개수 n, 주성분 n개].
    # 기본 얼굴은 주성분이 전부 0. 머리글(배율·회전·위치·개수)은 절대 건드리지 않고 주성분만 흔든다.
    base = list(sub.get_face_model_coefficients(ch))
    n = len(base)
    if base_override is not None and len(base_override) == n:
        base = list(base_override)
    sigma = SIGMA if base_override is None else SIGMA * 0.35   # 2차는 고른 얼굴 주위로만
    out = list(base)
    patches = int(round(base[0]))
    i = 1
    for _ in range(patches):
        cnt = int(round(base[i + 8]))
        s = i + 9
        for j in range(cnt):
            # 조각 안에서 앞쪽 주성분일수록 크게, 뒤쪽(잔모양·비대칭)은 작게
            w = 1.0 / (1.0 + j / 6.0)
            r = rng.gauss(0.0, 1.0) * sigma * w * (1.0 - PULL)
            out[s + j] = base[s + j] + r
        i = s + cnt
    if i != n:
        raise RuntimeError(f"계수 배열 구조가 예상과 다름(i={i}, n={n})")
    sub.set_face_model_coefficients(ch, out)
    return out


# ---------------------------------------------------------------------------------------------- 미형 손질(랜드마크 구역)
def _axes(pts: list) -> tuple[int, int, float]:
    """얼굴 틀 찾기: 위 = Z. 수평 두 축 중 분포가 치우친(코가 튀어나온) 쪽이 앞뒤, 대칭인 쪽이 좌우.
    반환: (좌우 축 번호, 앞뒤 축 번호, 앞쪽 부호)."""
    def stats(k):
        xs = [p[k] for p in pts]
        m = sum(xs) / len(xs)
        sd = math.sqrt(sum((x - m) ** 2 for x in xs) / len(xs)) or 1.0
        sk = sum(((x - m) / sd) ** 3 for x in xs) / len(xs)
        return m, sd, sk
    _, _, s0 = stats(0)
    _, _, s1 = stats(1)
    if abs(s0) > abs(s1):
        return 1, 0, (1.0 if s0 > 0 else -1.0)
    return 0, 1, (1.0 if s1 > 0 else -1.0)


def _smooth(a: float, b: float, x: float) -> float:
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def idealize(ch, strength: float) -> dict:
    if strength <= 0:
        return {}
    lm = sub.get_face_landmarks(ch)
    pts = [(v.x, v.y, v.z) for v in lm]
    if len(pts) < 8:
        raise RuntimeError(f"랜드마크 {len(pts)}개뿐")
    lat, dep, fsign = _axes(pts)
    zs = [p[2] for p in pts]
    z0, z1 = min(zs), max(zs)
    h = max(z1 - z0, 1e-3)
    cx = sum(p[lat] for p in pts) / len(pts)
    w = max(abs(p[lat] - cx) for p in pts) or 1.0
    cd = sum(p[dep] for p in pts) / len(pts)
    idx, deltas = [], []
    s = strength
    for i, p in enumerate(pts):
        zn = (p[2] - z0) / h            # 0 = 턱끝, 1 = 가장 위 랜드마크(눈썹 위)
        xo = p[lat] - cx
        xn = abs(xo) / w                # 0 = 가운데, 1 = 가장 바깥
        sx = 1.0 if xo >= 0 else -1.0
        d = [0.0, 0.0, 0.0]
        # V자 턱선: 입 아래(zn<0.38) 바깥 점을 안으로, 턱끝에 가까울수록 더
        if zn < 0.38 and xn > 0.12:
            k = 0.14 * _smooth(0.38, 0.05, zn) * _smooth(0.12, 0.45, xn)
            d[lat] -= sx * abs(xo) * k
        # 볼 살 빼기: 아래 볼(zn 0.2~0.45) 바깥 점을 6% 안으로
        if 0.2 < zn < 0.45 and xn > 0.55:
            d[lat] -= sx * abs(xo) * 0.06
        # 또렷한 턱끝: 가운데 아래 점을 조금 아래·앞으로
        if zn < 0.14 and xn < 0.3:
            t = _smooth(0.14, 0.0, zn) * _smooth(0.3, 0.0, xn)
            d[2] -= 0.35 * t
            d[dep] += fsign * 0.25 * t
        # 높은 광대: 눈과 입 사이 바깥 점을 조금 밖·위로
        if 0.42 < zn < 0.66 and xn > 0.62:
            t = _smooth(0.62, 0.9, xn) * (1.0 - abs(zn - 0.54) / 0.12)
            d[lat] += sx * 0.22 * max(t, 0.0)
            d[2] += 0.12 * max(t, 0.0)
        # 조금 큰 눈: 눈 띠(zn 0.6~0.8, xn 0.18~0.62)를 눈 가운데(대략 xn 0.4, zn 0.7)에서 바깥으로 5%
        if 0.6 < zn < 0.8 and 0.18 < xn < 0.62:
            ex = cx + sx * 0.4 * w
            ez = z0 + 0.7 * h
            d[lat] += (p[lat] - ex) * 0.05
            d[2] += (p[2] - ez) * 0.05
            # 바깥 눈꼬리 조금 위로(양의 눈꼬리 기울기)
            if xn > 0.48:
                d[2] += 0.08 * _smooth(0.48, 0.62, xn)
        # 가는 콧방울: 코 높이(zn 0.38~0.52) 가운데 가까운(xn<0.25) 앞쪽 점을 안으로
        if 0.36 < zn < 0.52 and xn < 0.25 and fsign * (p[dep] - cd) > 0:
            d[lat] -= sx * abs(xo) * 0.10
        # 얼굴 세로 약간 짧게: 가운데 높이 쪽으로 3%
        if "--shorten" in ARGS or __name__ == "mh_faces_lib":
            d[2] -= (p[2] - (z0 + 0.5 * h)) * 0.03
        if any(abs(c) > 1e-5 for c in d):
            idx.append(i)
            deltas.append(unreal.Vector(d[0] * s, d[1] * s, d[2] * s))
    if idx:
        sub.translate_face_landmarks(ch, idx, deltas)
    return {"landmarks": len(pts), "moved": len(idx), "lat_axis": lat, "depth_axis": dep, "forward_sign": fsign,
            "height_cm": round(h, 2), "half_width_cm": round(w, 2)}


# ---------------------------------------------------------------------------------------------- 몸
def sculpt_body(ch) -> dict:
    cons = list(sub.get_body_constraints(ch))
    used = {}
    for c in cons:
        name = str(c.get_editor_property("name")).lower()   # 5.9: name 필드(예: "Across Shoulder")
        for key, cm in BODY_CM.items():
            if key in name and key not in used:
                c.set_editor_property("is_active", True)
                c.set_editor_property("target_measurement", cm)
                used[key] = name
    sub.set_body_constraints(ch, cons)
    sub.commit_body_state(ch)
    return {"constraints": len(cons), "set": used}


# ---------------------------------------------------------------------------------------------- 옷장(머리·눈썹·수염)
_WI_CACHE: dict[str, list[str]] = {}


def wardrobe(slot: str) -> list[str]:
    """그 칸의 WI_ 자산 경로 목록. FIT: 실제 폴더(/MetaHumanCharacter/Optional/...)"""
    if slot in _WI_CACHE:
        return _WI_CACHE[slot]
    reg = unreal.AssetRegistryHelpers.get_asset_registry()
    found = []
    for root in ("/MetaHumanCharacter/Optional", "/MetaHumanCharacter", "/Game/MetaHumans"):
        for a in reg.get_assets_by_path(root, recursive=True):
            n = str(a.asset_name)
            p = str(a.package_name)
            if n.startswith("WI_") and f"/{slot}" in p.replace("\\", "/"):
                found.append(f"{p}.{n}")
        if found:
            break
    _WI_CACHE[slot] = sorted(set(found))
    return _WI_CACHE[slot]


def pick(paths: list[str], pref: list[str], avoid: list[str], k: int) -> str | None:
    ok = [p for p in paths if not any(a.lower() in p.lower() for a in avoid)] or paths
    if not ok:
        return None
    ranked = [p for key in pref for p in ok if key.lower() in p.lower()]
    seen, order = set(), []
    for p in ranked + ok:
        if p not in seen:
            seen.add(p)
            order.append(p)
    return order[k % len(order)]


def add_item(ch, slot: str, path: str | None) -> str | None:
    if not path:
        return None
    item = unreal.load_asset(path)
    if item is None:
        errors.append(f"{slot}: {path} 못 읽음")
        return None
    # FIT(스모크 2): 편집 중엔 미리보기가 따로 쓰는 컬렉션(get_preview_collection)을 고쳐야 액터에 머리카락이 붙는다.
    # 고친 뒤 on_edit_preview_collection 으로 자산에 되돌려 적는다(job 쪽에서 한 번).
    col = sub.get_preview_collection(ch) or ch.get_editor_property("internal_collection")
    res = col.try_add_item_from_wardrobe_item(slot, item)
    key = res[1] if isinstance(res, tuple) and len(res) > 1 else res
    sel = unreal.MetaHumanPipelineSlotSelection()
    sel.set_editor_property("slot_name", slot)
    sel.set_editor_property("selected_item", key)
    col.get_editor_property("default_instance").try_add_slot_selection(sel)
    _KEYS[slot] = (col, key)
    return path


_KEYS: dict = {}
# 머리색: 멜라닌 높게(짙은 갈색~흑발) — 스모크 3에서 기본값이 주황빛 금발로 나옴
MELANIN = [0.92, 0.85, 0.95, 0.8, 0.9, 0.88, 0.97, 0.83]


def hair_color(ch, k: int) -> float | None:
    mel = MELANIN[k % len(MELANIN)]
    done = False
    for slot in ("Hair", "Eyebrows", "Beard"):
        if slot not in _KEYS:
            continue
        col, key = _KEYS[slot]
        params = col.get_editor_property("default_instance").get_instance_parameters(item_path=unreal.MetaHumanPaletteItemPath(item_key=key))
        for p in params:
            if str(p.name) == "Melanin":
                p.set_float(value=mel)
                done = True
    _KEYS.clear()
    return mel if done else None


# ---------------------------------------------------------------------------------------------- 피부·눈
def skin_and_eyes(ch, k: int) -> dict:
    out = {}
    try:
        st = ch.get_editor_property("skin_settings")      # FIT: 필드 이름
        props = st.get_editor_property("skin")
        u, v = SKIN_TONES[k % len(SKIN_TONES)]
        props.set_editor_property("u", u)
        props.set_editor_property("v", v)
        props.set_editor_property("roughness", 1.05)        # 반실사: 기름기 조금 덜
        st.set_editor_property("skin", props)
        # 스모크 2: 피부가 하얀 점토처럼 나옴 → 예제처럼 편집용 피부 재질로 바꾼 뒤 커밋
        sub.commit_skin_settings(ch, st)
        # t1 스모크 3: EDITABLE 은 구역 표시(편집용 격자) 재질 → 완성 피부(DEFAULT)로 보이게
        ch.set_editor_property("preview_material_type", getattr(unreal.MetaHumanCharacterSkinPreviewMaterial, arg("--skinmat", "DEFAULT")))
        out["skin_uv"] = [u, v]
    except Exception:
        fail("피부")
    try:
        eyes = ch.get_editor_property("eyes_settings")
        pat = IRIS[k % len(IRIS)]
        for side in ("eye_left", "eye_right"):
            e = eyes.get_editor_property(side)
            iris = e.get_editor_property("iris")
            iris.set_editor_property("pattern", getattr(unreal.MetaHumanCharacterEyesIrisPattern, pat))
            e.set_editor_property("iris", iris)
            eyes.set_editor_property(side, e)
        sub.commit_eyes_settings(ch, eyes)
        out["iris"] = pat
    except Exception:
        fail("눈")
    if SEX == "f":
        try:   # 옅은 자연 화장(반실사 미형)
            mk = ch.get_editor_property("makeup_settings")
            lips = mk.get_editor_property("lips")
            lips.set_editor_property("type", unreal.MetaHumanCharacterLipsMakeupType.NATURAL)
            lips.set_editor_property("opacity", 0.35)
            mk.set_editor_property("lips", lips)
            eye_mk = mk.get_editor_property("eyes")
            eye_mk.set_editor_property("type", unreal.MetaHumanCharacterEyeMakeupType.THIN_LINER)
            eye_mk.set_editor_property("opacity", 0.45)
            mk.set_editor_property("eyes", eye_mk)
            blush = mk.get_editor_property("blush")
            blush.set_editor_property("type", unreal.MetaHumanCharacterBlushMakeupType.APPLE)
            blush.set_editor_property("intensity", 0.18)
            mk.set_editor_property("blush", blush)
            sub.commit_makeup_settings(ch, mk)
            out["makeup"] = "natural"
        except Exception:
            fail("화장")
    return out


# ---------------------------------------------------------------------------------------------- 사진관
class Studio:
    def __init__(self):
        world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
        self.world = world
        self.spawned = []
        self.rt = unreal.RenderingLibrary.create_render_target2d(world, SIZE, SIZE, unreal.TextureRenderTargetFormat.RTF_RGBA8_SRGB)
        cap = actors.spawn_actor_from_class(unreal.SceneCapture2D, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
        self.spawned.append(cap)
        c = cap.get_editor_property("capture_component2d")
        c.set_editor_property("texture_target", self.rt)
        c.set_editor_property("capture_source", unreal.SceneCaptureSource.SCS_FINAL_COLOR_LDR)
        c.set_editor_property("capture_every_frame", False)
        c.set_editor_property("capture_on_movement", False)
        pp = c.get_editor_property("post_process_settings")
        # 스모크 1: 수동 노출 +10은 하얗게 날아감 → 자동 노출(기본)에 약간 어둡게
        try:
            pp.set_editor_property("override_auto_exposure_bias", True)
            pp.set_editor_property("auto_exposure_bias", float(arg("--ev", "-0.5")))
            c.set_editor_property("post_process_settings", pp)
        except Exception:
            fail("노출")
        self.cap = cap
        self.comp = c
        # 빛: 얼굴 왼쪽 앞 위 주광(사각 빛) + 오른쪽 약한 보조 + 뒤 테두리 + 낮은 하늘빛 — 얼굴 형태가 읽히는 인물 사진 빛.
        # 자리는 (앞, 옆, 위) cm — 메타휴먼이 어느 쪽을 보는지 모르니 찍을 때 머리 틀에 맞춰 옮긴다(place).
        self.lights = []
        # t1: 노출 값이 캡처에 안 먹고 피부가 하얗게 날아감 → 빛 자체를 줄인다(--light 배수)
        lk = float(arg("--light", "0.25"))
        self._light((120, -90, 40), 18.0 * lk, (255, 236, 214))
        self._light((100, 120, 10), 5.0 * lk, (214, 226, 255))
        self._light((-140, 40, 50), 12.0 * lk, (255, 214, 170))
        try:
            sky = actors.spawn_actor_from_class(unreal.SkyLight, unreal.Vector(0, 0, 300), unreal.Rotator(0, 0, 0))
            sky.get_editor_property("light_component").set_editor_property("intensity", 0.35 * float(arg("--light", "0.25")))
            self.spawned.append(sky)
        except Exception:
            fail("하늘빛")
        # 뒤판: 짙은 잿빛 판 — 머리카락 가장자리가 보이게. FIT: 기본 재질이 너무 밝으면 어두운 재질로
        self.bg = None
        try:
            plane = unreal.load_asset("/Engine/BasicShapes/Plane.Plane")
            self.bg = actors.spawn_actor_from_object(plane, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
            self.bg.set_actor_scale3d(unreal.Vector(6, 6, 1))
            self.spawned.append(self.bg)
        except Exception:
            fail("뒤판")

    def _light(self, rel, intensity, rgb):
        try:
            a = actors.spawn_actor_from_class(unreal.RectLight, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
            comp = a.get_editor_property("light_component")
            comp.set_editor_property("intensity", intensity)
            comp.set_editor_property("light_color", unreal.Color(r=rgb[0], g=rgb[1], b=rgb[2], a=255))
            self.lights.append((a, rel))
            self.spawned.append(a)
        except Exception:
            fail("빛")

    def place(self, center, fwd):
        side = unreal.Vector(-fwd.y, fwd.x, 0.0)
        up = unreal.Vector(0, 0, 1)
        for a, (f, s, u) in self.lights:
            pos = center + fwd * f + side * s + up * u
            a.set_actor_location(pos, False, False)
            a.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, center), False)
        if self.bg is not None:
            self.bg.set_actor_location(center - fwd * 160.0 - up * 20.0, False, False)
            self.bg.set_actor_rotation(unreal.MathLibrary.make_rot_from_z(fwd), False)

    def head_frame(self, actor) -> tuple:
        """머리 뼈 자리와 얼굴 앞 방향(수평). 눈 뼈 가운데가 머리 뼈보다 앞에 있다."""
        head = None
        eyes = []
        for comp in actor.get_components_by_class(unreal.SkeletalMeshComponent):
            for bone in ("head", "Head"):
                if head is None and comp.get_bone_index(bone) >= 0:
                    head = comp.get_socket_location(bone)
            for bone in ("FACIAL_L_Eye", "FACIAL_R_Eye"):
                if comp.get_bone_index(bone) >= 0:
                    eyes.append(comp.get_socket_location(bone))
        if head is None:
            head = actor.get_actor_location() + unreal.Vector(0, 0, 165)
        if len(eyes) == 2:
            mid = (eyes[0] + eyes[1]) * 0.5
            f = unreal.Vector(mid.x - head.x, mid.y - head.y, 0.0)
            center = unreal.Vector(mid.x, mid.y, mid.z - 3.0)
        else:
            f = actor.get_actor_forward_vector()
            center = head + unreal.Vector(0, 0, 4)
        n = math.hypot(f.x, f.y) or 1.0
        return center, unreal.Vector(f.x / n, f.y / n, 0.0)

    def warm(self, actor):
        """기다리는 동안 정면을 매 프레임 찍어 텍스처·가상 텍스처 페이지가 올라오게 한다."""
        center, fwd = self.head_frame(actor)
        self.place(center, fwd)
        pos = center + fwd * 75.0
        self.cap.set_actor_location(pos, False, False)
        self.cap.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, center), False)
        self.comp.set_editor_property("capture_every_frame", True)

    def shoot(self, actor, stem: str) -> list[str]:
        self.comp.set_editor_property("capture_every_frame", False)
        center, fwd = self.head_frame(actor)
        self.place(center, fwd)
        side = unreal.Vector(-fwd.y, fwd.x, 0.0)
        shots = {
            "front": (center + fwd * 75.0 + unreal.Vector(0, 0, 1.0), 22.0),
            "34": (center + (fwd * 0.82 + side * 0.57) * 75.0 + unreal.Vector(0, 0, 2.0), 22.0),
            # 게임 시점: 쿼터뷰 45° 위에서, 몸 전체가 작게(게임 화면에서 주인공 크기 감)
            "game": (center + (fwd * 0.6 + side * 0.4) * 420.0 + unreal.Vector(0, 0, 420.0), 30.0),
        }
        files = []
        for tag, (pos, fov) in shots.items():
            look_at = center if tag != "game" else center - unreal.Vector(0, 0, 70.0)
            self.cap.set_actor_location(pos, False, False)
            self.cap.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, look_at), False)
            self.comp.set_editor_property("fov_angle", fov)
            for _ in range(int(arg("--caps", "2"))):   # 첫 판은 그림자·머리카락·VT 페이지가 덜 올라올 때가 있어 여러 번
                self.comp.capture_scene()
            name = f"{stem}_{tag}"
            unreal.RenderingLibrary.export_render_target(self.world, self.rt, OUT_DIR, name + ".png")
            files.append(os.path.join(OUT_DIR, name + ".png"))
        return files

    def close(self):
        for a in self.spawned:
            try:
                actors.destroy_actor(a)
            except Exception:
                pass


# ---------------------------------------------------------------------------------------------- 순서(편집기 틱마다 한 걸음)
def job():
    rng = random.Random(SEED)
    base_override = None
    if FROM:
        with open(FROM, encoding="utf-8") as f:
            base_override = json.load(f)["coefficients"]
    only = {int(x) for x in ONLY.split(",") if x.strip()} if ONLY else None
    # t2 진단: 피부 텍스처(몸 BC 포함)가 있는데 캡처엔 회색 → 텍스처 스트리밍/가상 텍스처 페이지가 안 올라온 것으로 보고
    # 스트리밍을 끄고(전부 최대 해상도로 올림) 캡처도 가상 텍스처 요청을 하게 한다.
    for cmd in ("r.TextureStreaming 0", "r.Streaming.FullyLoadUsedTextures 1", "r.VT.EnableFeedback 1"):
        unreal.SystemLibrary.execute_console_command(None, cmd)
    studio = Studio()
    yield 3.0
    for k in range(1, N + 1):
        seed_k = rng.randrange(1 << 30)
        if only and k not in only:
            continue
        name = f"Cand_{k:02d}"
        rec: dict = {"n": k, "name": name, "asset": f"{PKG}/{name}", "seed": seed_k}
        manifest["candidates"].append(rec)
        log(f"{name} 시작")
        try:
            ch = create_character(name)
        except Exception:
            fail(f"{name} 만들기")
            continue
        r = random.Random(seed_k)
        try:
            coefs = face_coefficients(ch, r, base_override)
            cf = os.path.join(OUT_DIR, f"{name}_coefficients.json")
            with open(cf, "w", encoding="utf-8") as f:
                json.dump({"coefficients": coefs}, f)
            rec["coefficients"] = cf
            rec["coef_count"] = len(coefs)
        except Exception:
            fail(f"{name} 계수")
        try:
            rec["ideal"] = idealize(ch, IDEAL)
        except Exception:
            fail(f"{name} 미형 손질")
        try:
            sub.commit_face_state(ch)
        except Exception:
            fail(f"{name} 얼굴 굳히기")
        try:
            rec["body"] = sculpt_body(ch)
        except Exception:
            fail(f"{name} 몸")
        rec.update(skin_and_eyes(ch, k - 1))
        if "--diag" in ARGS:
            yield 60.0
            d = {}
            try:
                d["preview_enum"] = [m for m in dir(unreal.MetaHumanCharacterSkinPreviewMaterial) if m.isupper()]
                d["skin_settings"] = str(ch.get_editor_property("skin_settings"))[:3000]
                tex = {}
                for pn in dir(ch):
                    if "textur" in pn.lower() and not pn.startswith("_"):
                        try:
                            v = ch.get_editor_property(pn)
                            tex[pn] = str(v)[:600]
                        except Exception as e:
                            tex[pn] = f"(not property: {type(getattr(ch, pn, None)).__name__})"
                d["texture_props"] = tex
                d["sub_methods_texture"] = [m for m in dir(sub) if "textur" in m.lower() or "synth" in m.lower()]
                d["char_methods"] = [m for m in dir(ch) if not m.startswith("_") and any(x in m.lower() for x in ("textur", "synth", "skin", "has_", "high"))]
            except Exception:
                fail("진단")
            rec["diag"] = d
            write_manifest()
        try:
            rec["hair"] = add_item(ch, "Hair", pick(wardrobe("Hair"), HAIR_PREF, HAIR_AVOID, k - 1))
            rec["brows"] = add_item(ch, "Eyebrows", pick(wardrobe("Eyebrows"), BROW_PREF, [], k - 1))
            rec["lashes"] = add_item(ch, "Eyelashes", pick(wardrobe("Eyelashes"), ["L_SlightCurl"] if SEX == "f" else ["S_Thin"], [], 0))
            rec["peachfuzz"] = add_item(ch, "Peachfuzz", pick(wardrobe("Peachfuzz"), [], [], 0))
            if k % BEARD_EVERY == 0:
                rec["beard"] = add_item(ch, "Beard", pick(wardrobe("Beard"), BEARD_PREF, ["Full", "Long"], k))
            sub.on_edit_preview_collection(ch)
            sub.assemble_for_preview(ch)
            try:
                rec["melanin"] = hair_color(ch, k - 1)
                sub.on_edit_preview_collection(ch)
            except Exception:
                fail(f"{name} 머리색")
        except Exception:
            fail(f"{name} 옷장")
        try:
            unreal.EditorAssetLibrary.save_loaded_asset(ch, False)
        except Exception:
            fail(f"{name} 저장")
        actor = None
        try:
            actor = sub.spawn_meta_human_actor(ch, True)
            actor.set_actor_location(unreal.Vector(0, 0, 0), False, False)
        except Exception:
            fail(f"{name} 띄우기")
        yield 4.0
        try:
            sub.assemble_for_preview(ch)   # 띄운 뒤 한 번 더 — 머리카락이 액터에 붙게
        except Exception:
            fail(f"{name} 다시 조립")
        if actor is not None:
            try:
                studio.warm(actor)
            except Exception:
                fail(f"{name} 예열")
        yield float(arg("--settle", "25"))   # 셰이더·피부 질감 합성·머리카락 가닥이 자리 잡을 시간
        if actor is not None:
            try:
                grooms = actor.get_components_by_class(unreal.GroomComponent)
                rec["groom_components"] = [str(g.get_editor_property("groom_asset").get_name()) if g.get_editor_property("groom_asset") else None for g in grooms]
            except Exception:
                fail(f"{name} 머리카락 확인")
            try:
                rec["shots"] = studio.shoot(actor, name)
            except Exception:
                fail(f"{name} 사진")
            try:
                actors.destroy_actor(actor)
            except Exception:
                pass
        try:
            unreal.get_editor_subsystem(unreal.AssetEditorSubsystem).close_all_editors_for_asset(ch)
            if sub.is_object_added_for_editing(ch):
                sub.remove_object_to_edit(ch)
        except Exception:
            fail(f"{name} 편집 풀기")
        write_manifest()
        yield 1.0
    studio.close()
    write_manifest()
    log("끝", len(manifest["candidates"]), "명, 오류", len(errors))
    if QUIT:
        unreal.SystemLibrary.quit_editor()


def write_manifest():
    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)


class Runner:
    """파이썬이 편집기를 붙잡고 있으면 렌더가 안 돈다 → 틱 콜백에서 한 걸음씩, 걸음 사이에 기다린다."""

    def __init__(self, gen):
        self.gen = gen
        self.wait_until = 0.0
        self.handle = unreal.register_slate_post_tick_callback(self.tick)

    def tick(self, _dt):
        if time.time() < self.wait_until:
            return
        try:
            w = next(self.gen)
            self.wait_until = time.time() + float(w or 0)
        except StopIteration:
            unreal.unregister_slate_post_tick_callback(self.handle)
        except Exception:
            fail("진행")
            write_manifest()
            unreal.unregister_slate_post_tick_callback(self.handle)


if "--lib" not in ARGS:   # mh_fit.py 가 함수만 빌려 쓸 때는 job 을 돌리지 않는다
    _runner = Runner(job())
