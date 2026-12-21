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
manifest: dict = {"round": ROUND, "seed": SEED, "sigma": SIGMA, "pull": PULL, "ideal": IDEAL, "candidates": [], "errors": errors}

# 후보마다 고를 머리 모양(WI_ 이름에 부분 일치, 대소문자 무시) — 방랑자 남자: 짧은~중간 길이, 흐트러진 결.
# 실제 39개 이름을 보고 FIT. 일치가 없으면 남은 것 중 'Long·Bun·Braid·Pony'가 없는 것에서 고른다.
HAIR_PREF = ["Tousled", "Messy", "Wavy", "SidePart", "Side_Part", "Medium", "Undercut", "Crop", "Swept", "Short"]
HAIR_AVOID = ["Long", "Bun", "Braid", "Pony", "Afro", "Bald", "Buzz", "Mohawk", "Dread"]
BROW_PREF = ["Thick", "Straight", "Full", "Natural", "Medium"]
# 수염: 로스트아크 남자 직업처럼 대부분 깔끔하게. 후보 몇 개만 옅은 수염.
BEARD_PREF = ["Stubble", "Light", "Short"]
BEARD_EVERY = 4           # 4번째 후보마다 옅은 수염
# 피부: 밝은~중간 톤(동아시아·남유럽 사이). (u, v)는 메타휴먼 피부색 판의 자리(0~1) — FIT.
SKIN_TONES = [(0.32, 0.42), (0.38, 0.45), (0.28, 0.38), (0.45, 0.50), (0.35, 0.40), (0.30, 0.48), (0.42, 0.44), (0.26, 0.42)]
EYE_PRESETS = [3, 7, 2, 9, 5, 11, 1, 8]   # 1~12 중(어두운 갈색·호박·회색 섞어) — FIT: 실제 프리셋 순서 보고
BODY_CM = {"height": 182.0, "shoulder": 48.0, "chest": 104.0, "waist": 80.0, "hip": 96.0}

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
    ch = assets.create_asset(name, PKG, unreal.MetaHumanCharacter, unreal.MetaHumanCharacterFactoryNew())
    if ch is None:
        raise RuntimeError("create_asset 가 None")
    if not sub.try_add_object_to_edit(ch):
        raise RuntimeError("try_add_object_to_edit 실패")
    return ch


# ---------------------------------------------------------------------------------------------- 얼굴 계수
def face_coefficients(ch, rng: random.Random, base_override: list[float] | None) -> list[float]:
    base = list(sub.get_face_model_coefficients(ch))
    n = len(base)
    if base_override is not None and len(base_override) == n:
        base = base_override
    mean = sum(base) / max(n, 1)
    std = math.sqrt(sum((b - mean) ** 2 for b in base) / max(n, 1))
    scale = std if std > 1e-4 else 1.0   # 기본이 전부 0이면 계수가 표준화돼 있다고 보고 1을 쓴다
    sigma = SIGMA if base_override is None else SIGMA * 0.35   # 2차는 고른 얼굴 주위로만
    out = []
    for i, b in enumerate(base):
        # 앞쪽 계수(큰 주성분)일수록 크게 흔들고 뒤쪽은 줄인다 — 뒤쪽 잔주름·비대칭 성분이 얼굴을 망가뜨리기 쉽다
        w = 1.0 / (1.0 + i / 12.0)
        r = rng.gauss(0.0, 1.0) * sigma * scale * w
        v = b + r
        v = b + (v - b) * (1.0 - PULL)
        out.append(v)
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
            k = 0.09 * _smooth(0.38, 0.05, zn) * _smooth(0.12, 0.45, xn)
            d[lat] -= sx * abs(xo) * k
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
        name = str(c.get_editor_property("name")).lower()   # FIT: 필드 이름(name / constraint_name)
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
    col = ch.get_editor_property("internal_collection")
    # FIT: example_add_grooms.py 의 반환값·슬롯 선택 만드는 법
    res = col.try_add_item_from_wardrobe_item(slot, item)
    key = res[1] if isinstance(res, tuple) and len(res) > 1 else res
    sel = unreal.MetaHumanPipelineSlotSelection()
    sel.set_editor_property("slot_name", slot)
    sel.set_editor_property("selected_item", key)
    col.get_editor_property("default_instance").try_add_slot_selection(sel)
    return path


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
        sub.commit_skin_settings(ch, st)
        out["skin_uv"] = [u, v]
    except Exception:
        fail("피부")
    try:
        eyes = ch.get_editor_property("eyes_settings")      # FIT: 프리셋 거는 법(enum 또는 번호)
        eyes.set_editor_property("eyes_preset", EYE_PRESETS[k % len(EYE_PRESETS)])
        sub.commit_eyes_settings(ch, eyes)
        out["eyes_preset"] = EYE_PRESETS[k % len(EYE_PRESETS)]
    except Exception:
        fail("눈")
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
        try:
            pp.set_editor_property("override_auto_exposure_method", True)
            pp.set_editor_property("auto_exposure_method", unreal.AutoExposureMethod.AEM_MANUAL)
            pp.set_editor_property("override_auto_exposure_bias", True)
            pp.set_editor_property("auto_exposure_bias", 10.0)   # FIT: 사진이 너무 어둡거나 밝으면 이 값
            c.set_editor_property("post_process_settings", pp)
        except Exception:
            fail("노출")
        self.cap = cap
        self.comp = c
        # 빛: 얼굴 왼쪽 앞 위 주광(사각 빛) + 오른쪽 약한 보조 + 뒤 테두리 + 낮은 하늘빛 — 얼굴 형태가 읽히는 인물 사진 빛.
        # 자리는 (앞, 옆, 위) cm — 메타휴먼이 어느 쪽을 보는지 모르니 찍을 때 머리 틀에 맞춰 옮긴다(place).
        self.lights = []
        self._light((120, -90, 40), 18.0, (255, 236, 214))
        self._light((100, 120, 10), 5.0, (214, 226, 255))
        self._light((-140, 40, 50), 12.0, (255, 214, 170))
        try:
            sky = actors.spawn_actor_from_class(unreal.SkyLight, unreal.Vector(0, 0, 300), unreal.Rotator(0, 0, 0))
            sky.get_editor_property("light_component").set_editor_property("intensity", 0.35)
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

    def shoot(self, actor, stem: str) -> list[str]:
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
            self.comp.capture_scene()
            self.comp.capture_scene()   # 첫 판은 그림자·머리카락이 덜 그려질 때가 있어 두 번
            name = f"{stem}_{tag}"
            unreal.RenderingLibrary.export_render_target(self.world, self.rt, OUT_DIR, name)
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
        try:
            rec["hair"] = add_item(ch, "Hair", pick(wardrobe("Hair"), HAIR_PREF, HAIR_AVOID, k - 1))
            rec["brows"] = add_item(ch, "Eyebrows", pick(wardrobe("Eyebrows"), BROW_PREF, [], k - 1))
            rec["lashes"] = add_item(ch, "Eyelashes", pick(wardrobe("Eyelashes"), ["Thin", "Natural"], [], 0))
            rec["peachfuzz"] = add_item(ch, "Peachfuzz", pick(wardrobe("Peachfuzz"), [], [], 0))
            if k % BEARD_EVERY == 0:
                rec["beard"] = add_item(ch, "Beard", pick(wardrobe("Beard"), BEARD_PREF, ["Full", "Long"], k))
            sub.assemble_for_preview(ch)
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
        yield 8.0       # 셰이더·질감 스트리밍·머리카락 가닥이 자리 잡을 시간
        if actor is not None:
            try:
                rec["shots"] = studio.shoot(actor, name)
            except Exception:
                fail(f"{name} 사진")
            try:
                actors.destroy_actor(actor)
            except Exception:
                pass
        try:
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


_runner = Runner(job())
