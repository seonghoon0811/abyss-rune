"""v3 무화면 단계(UnrealEditor-Cmd -run=pythonscript -nullrhi). 얼굴 추적은 여기서만.
  --mode targets            : 기준 사진 4장 추적 → Fit/targets_curves.json
  --mode apply --tag build  : 맞춤용 정면(raw)을 추적해 기준과 비교 → 랜드마크 이동(gain) → (끝이면 미형 보정) → 자산 저장
  --mode measure --tag shoot: 추적·비교만(오차 기록)
인자는 C:/AbyssMH/Saved/Fit/step_args.txt 한 줄에서 읽는다.
"""
import json, os, sys, traceback
import unreal
sys.path.insert(0, "C:/AbyssMH")
import importlib, fit_common
importlib.reload(fit_common)
from fit_common import CANDS, FIT, TDIR, blended_target, compare, landmark_moves, lm_offset

ARGS = open(f"{FIT}/step_args.txt", encoding="utf-8").read().split()
def arg(n, d):
    return ARGS[ARGS.index(n) + 1] if n in ARGS else d

MODE = arg("--mode", "targets")
TAG = arg("--tag", "build")
GAIN = float(arg("--gain", "0.8"))
IDEAL = float(arg("--ideal", "0"))
ONLY = arg("--only", "")
sub = unreal.get_editor_subsystem(unreal.MetaHumanCharacterEditorSubsystem)
LOGF = f"{FIT}/fit_log.json"
hist = json.load(open(LOGF, encoding="utf-8")) if os.path.exists(LOGF) else []
out = {"mode": MODE, "tag": TAG, "gain": GAIN, "ideal": IDEAL, "cands": {}, "errors": []}


def track_rgb(b, w, h, ch=3):
    px = [unreal.Color(r=b[i], g=b[i + 1], b=b[i + 2], a=255) for i in range(0, len(b), ch)]
    res = sub.track_face_landmarks_from_image(px, w, h)
    if not res:
        return {}
    return {str(k): [(float(p.x), float(p.y)) for p in v.get_editor_property("tracking_points")] for k, v in res.items()}


try:
    if MODE == "targets":
        info = json.load(open(f"{TDIR}/targets.json"))
        cur = {}
        for n, (w, h) in info.items():
            cur[n] = track_rgb(open(f"{TDIR}/{n}.rgba", "rb").read(), w, h, 4)
            out["cands"][n] = sorted(cur[n])
        json.dump(cur, open(f"{FIT}/targets_curves.json", "w"))
    else:
        targets = json.load(open(f"{FIT}/targets_curves.json"))
        lib = {"__name__": "mh_faces_lib"}
        sys.argv = ["mh_faces.py", "--lib", "--round", "v3", "--no-editor"]
        exec(compile(open("C:/AbyssMH/mh_faces.py", encoding="utf-8").read(), "mh_faces.py", "exec"), lib)
        for name, sex, weights, hair, brow in CANDS:
            if ONLY and name not in ONLY.split(","):
                continue
            rec = out["cands"].setdefault(name, {})
            try:
                cam = json.load(open(f"{FIT}/{name}_{TAG}_cam.json"))
                ours = track_rgb(open(f"{FIT}/{name}_{TAG}.rgb", "rb").read(), cam["W"], cam["H"])
                if not ours:
                    raise RuntimeError("우리 렌더 추적 실패")
                from fit_common import eyes
                tgt = blended_target({k: targets[k] for k in weights}, weights, eyes(ours))
                diffs, err, per, eye_d = compare(ours, tgt)
                rec.update({"err": round(err, 4), "per_curve": per, "eye_px": round(eye_d, 1)})
                if MODE == "apply":
                    ch = unreal.load_asset(f"/Game/Hero/v3/{name}")
                    if not sub.is_object_added_for_editing(ch):
                        sub.try_add_object_to_edit(ch)
                    lm = [(v.x, v.y, v.z) for v in sub.get_face_landmarks(ch)]
                    off = lm_offset(lm, cam["eye_mid"])
                    lmw = [(v[0] + off[0], v[1] + off[1], v[2] + off[2]) for v in lm]
                    idx, deltas, med = landmark_moves(lmw, cam, diffs, eye_d, GAIN)
                    rec.update({"lm_off": [round(x, 2) for x in off], "moved": idx, "proj_med": med,
                                "max_move_cm": round(max((sum(x * x for x in d) ** 0.5 for d in deltas), default=0), 3)})
                    if idx:
                        sub.translate_face_landmarks(ch, idx, [unreal.Vector(*d) for d in deltas])
                        sub.commit_face_state(ch)
                    if IDEAL > 0:
                        rec["ideal"] = lib["idealize"](ch, IDEAL)
                        sub.commit_face_state(ch)
                    unreal.EditorAssetLibrary.save_loaded_asset(ch, False)
            except Exception:
                out["errors"].append(f"{name}: {traceback.format_exc(limit=4)}")
except Exception:
    out["errors"].append(traceback.format_exc(limit=4))
hist.append(out)
json.dump(hist, open(LOGF, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
