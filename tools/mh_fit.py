"""v3 편집기 단계(사진이 필요한 일만). 얼굴 추적·랜드마크 이동은 무화면 fit_step.py 가 한다
(편집기 안에서 track_face_landmarks_from_image 를 부르면 멈춤 — 12-22 확인).

  --stage build : 후보 4명 새로 만들기(몸·머리·눈썹·흑발·피부·눈) → 맞춤용 정면 사진(raw) 저장
  --stage shoot : 저장된 후보를 열어 맞춤용 정면 사진 + 결과 사진(정면·3/4·게임 시점)
job.txt: --script C:/AbyssMH/mh_fit.py --stage build --round v3 --quit
"""
import json, os, sys, time, traceback
import unreal

sys.path.insert(0, "C:/AbyssMH")
import importlib, fit_common
importlib.reload(fit_common)
from fit_common import CANDS, FIT

ARGS = sys.argv[1:]
def arg(n, d):
    return ARGS[ARGS.index(n) + 1] if n in ARGS else d

STAGE = arg("--stage", "build")
ROUND = arg("--round", "v3")
QUIT = "--quit" in ARGS
ONLY = arg("--only", "")
TAG = arg("--tag", STAGE)
os.makedirs(FIT, exist_ok=True)
cands = [c for c in CANDS if not ONLY or c[0] in ONLY.split(",")]
errors = []
report = {"stage": STAGE, "tag": TAG, "cands": {}, "errors": errors}


def log(*a):
    unreal.log("[mh_faces] " + " ".join(str(x) for x in a))
def fail(where):
    errors.append(f"{where}: {traceback.format_exc(limit=3)}")
    unreal.log_warning("[mh_faces] " + errors[-1])
def save():
    with open(f"{FIT}/editor_{TAG}.json", "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=1)


def load_lib(sex):
    ns = {"__name__": "mh_faces_lib"}
    old = sys.argv
    sys.argv = ["mh_faces.py", "--lib", "--sex", sex, "--round", ROUND, "--light", arg("--light", "0.25"),
                "--mf", "-1.5" if sex == "m" else "1.5", "--caps", "4", "--no-editor"]
    try:
        with open("C:/AbyssMH/mh_faces.py", encoding="utf-8") as f:
            exec(compile(f.read(), "C:/AbyssMH/mh_faces.py", "exec"), ns)
    finally:
        sys.argv = old
    return ns


def build(L, name, sex, hair, brow):
    sub = L["sub"]
    ch = L["create_character"](name)
    rec = {"body": L["sculpt_body"](ch), "skin": L["skin_and_eyes"](ch, 0)}
    return ch, dress(L, ch, sex, hair, brow, rec)


def dress(L, ch, sex, hair, brow, rec):
    sub = L["sub"]
    L["add_item"](ch, "Hair", L["pick"](L["wardrobe"]("Hair"), [hair], [], 0))
    L["add_item"](ch, "Eyebrows", L["pick"](L["wardrobe"]("Eyebrows"), [brow], [], 0))
    L["add_item"](ch, "Eyelashes", L["pick"](L["wardrobe"]("Eyelashes"), ["L_SlightCurl"] if sex == "f" else ["S_Thin"], [], 0))
    sub.on_edit_preview_collection(ch)
    sub.assemble_for_preview(ch)
    params = {}
    for slot in ("Hair", "Eyebrows"):   # 흑발 단색: 멜라닌 최대, 붉은기 0
        if slot in L["_KEYS"]:
            col, key = L["_KEYS"][slot]
            for p in col.get_editor_property("default_instance").get_instance_parameters(item_path=unreal.MetaHumanPaletteItemPath(item_key=key)):
                nm = str(p.name)
                params.setdefault(slot, []).append(nm)
                if nm == "Melanin":
                    p.set_float(value=1.0)
                elif nm.lower() in ("redness", "red", "pheomelanin"):
                    p.set_float(value=0.0)
    L["_KEYS"].clear()
    sub.on_edit_preview_collection(ch)
    rec["hair_params"] = params
    return rec


def open_existing(L, name):
    sub = L["sub"]
    ch = unreal.load_asset(f"{L['PKG']}/{name}")
    if ch is None:
        raise RuntimeError(f"{name} 자산 없음")
    if not sub.is_object_added_for_editing(ch) and not sub.try_add_object_to_edit(ch):
        raise RuntimeError("try_add_object_to_edit 실패")
    return ch


def fit_shot(studio, actor, name):
    """맞춤용 정면: 눈 가운데를 보고 75cm, 화각 22°. raw RGB + 카메라 값 저장."""
    center, fwd = studio.head_frame(actor)
    studio.place(center, fwd)
    pos = center + fwd * 75.0
    studio.comp.set_editor_property("capture_every_frame", False)
    studio.cap.set_actor_location(pos, False, False)
    studio.cap.set_actor_rotation(unreal.MathLibrary.find_look_at_rotation(pos, center), False)
    studio.comp.set_editor_property("fov_angle", 22.0)
    for _ in range(4):
        studio.comp.capture_scene()
    px = unreal.RenderingLibrary.read_render_target(studio.world, studio.rt)
    W = H = studio.rt.get_editor_property("size_x")
    with open(f"{FIT}/{name}_{TAG}.rgb", "wb") as f:
        f.write(bytes(v for c in px for v in (c.r, c.g, c.b)))
    cam = {"pos": [pos.x, pos.y, pos.z], "center": [center.x, center.y, center.z], "fov": 22.0, "W": W, "H": H,
           "eye_mid": [center.x, center.y, center.z + 3.0]}
    with open(f"{FIT}/{name}_{TAG}_cam.json", "w") as f:
        json.dump(cam, f)
    unreal.RenderingLibrary.export_render_target(studio.world, studio.rt, FIT, f"{name}_{TAG}_fit.png")
    return cam


def job():
    for cmd in ("r.TextureStreaming 0", "r.Streaming.FullyLoadUsedTextures 1"):
        unreal.SystemLibrary.execute_console_command(None, cmd)
    libs = {"m": load_lib("m"), "f": load_lib("f")}
    studio = libs["m"]["Studio"]()
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    log("준비 끝(라이브러리·사진관)")
    yield 2.0
    for name, sex, weights, hair, brow in cands:
        L = libs[sex]
        sub = L["sub"]
        rec = report["cands"].setdefault(name, {})
        log(name, STAGE)
        try:
            if STAGE == "build":
                ch, r = build(L, name, sex, hair, brow)
                rec.update(r)
            else:
                ch = open_existing(L, name)
                dress(L, ch, sex, hair, brow, rec)
            actor = sub.spawn_meta_human_actor(ch, True)
            actor.set_actor_location(unreal.Vector(0, 0, 0), False, False)
        except Exception:
            fail(f"{name} 준비"); save()
            continue
        yield 4.0
        try:
            sub.assemble_for_preview(ch)
            studio.warm(actor)
        except Exception:
            fail(f"{name} 조립")
        yield float(arg("--settle", "30"))
        try:
            rec["cam"] = fit_shot(studio, actor, name)
            if STAGE == "shoot":
                rec["shots"] = studio.shoot(actor, name)
        except Exception:
            fail(f"{name} 사진")
        try:
            unreal.EditorAssetLibrary.save_loaded_asset(ch, False)
            actors.destroy_actor(actor)
            if sub.is_object_added_for_editing(ch):
                sub.remove_object_to_edit(ch)
        except Exception:
            fail(f"{name} 정리")
        save()
        yield 1.0
    studio.close()
    save()
    log("끝", STAGE, len(report["cands"]), "명, 오류", len(errors))
    if QUIT:
        unreal.SystemLibrary.quit_editor()


class Runner:
    def __init__(self, gen):
        self.gen, self.wait_until = gen, 0.0
        self.handle = unreal.register_slate_post_tick_callback(self.tick)
    def tick(self, _dt):
        if time.time() < self.wait_until:
            return
        try:
            self.wait_until = time.time() + float(next(self.gen) or 0)
        except StopIteration:
            unreal.unregister_slate_post_tick_callback(self.handle)
        except Exception:
            fail("진행"); save()
            unreal.unregister_slate_post_tick_callback(self.handle)
            if QUIT:
                unreal.SystemLibrary.quit_editor()

_runner = Runner(job())
