"""조립한 메타휴먼을 Godot으로 가져갈 파일로 꺼내기 — 언리얼 안에서 도는 파이썬.

집 PC에서 (편집기를 닫은 채로):
  "C:/Program Files/Epic Games/UE_5.9/Engine/Binaries/Win64/UnrealEditor-Cmd.exe" C:/AbyssMH/AbyssMH.uproject ^
      -run=pythonscript -script="C:/AbyssMH/mh_export.py --root /Game/MetaHumans --out C:/AbyssMH/Saved/Export" -unattended -nosplash

꺼내는 것(캐릭터 폴더마다 <out>/<이름>/):
  - 스켈레탈 메시(몸·얼굴·옷) → FBX, LOD 전부(가져오는 쪽에서 LOD를 고른다). 모프 타깃 포함.
  - 스태틱 메시 중 머리카락·눈썹·수염 카드(이름에 Card) → FBX. Godot은 가닥(strand) 머리카락을 못 그린다.
  - 재질 인스턴스가 쓰는 질감 → PNG(안 되면 TGA). 파일 이름 = <재질>__<매개변수>.png → 가져오는 쪽이 짝을 맞춘다.
  - manifest.json: 무엇을 어디서 꺼냈는지, 재질별 질감·스칼라·색 매개변수, 메시별 재질 슬롯.
API 이름이 판마다 조금씩 바뀌어서, 실패한 것은 건너뛰고 manifest의 errors에 적는다(한 번 돌리고 보고 고친다).
"""
from __future__ import annotations

import json
import os
import sys
import traceback

import unreal  # type: ignore

ARGS = sys.argv[1:]


def arg(name: str, default: str) -> str:
    if name in ARGS:
        return ARGS[ARGS.index(name) + 1]
    return default


ROOT = arg("--root", "/Game/MetaHumans")
OUT = arg("--out", "C:/AbyssMH/Saved/Export")
EXTRA = arg("--extra", "/Game/MetaHumans/Common")   # 카드 머리카락·공용 질감이 여기 있을 수 있음
errors: list[str] = []


def log(*a) -> None:
    unreal.log("[mh_export] " + " ".join(str(x) for x in a))


def run_task(obj, filename: str, options=None, exporter=None) -> bool:
    t = unreal.AssetExportTask()
    t.object = obj
    t.filename = filename
    t.automated = True
    t.prompt = False
    t.replace_identical = True
    if options is not None:
        t.options = options
    if exporter is not None:
        t.exporter = exporter
    ok = unreal.Exporter.run_asset_export_task(t)
    if not ok:
        errors.append(f"내보내기 실패: {obj.get_path_name()} → {filename}")
    return bool(ok)


def fbx_options():
    o = unreal.FbxExportOption()
    for k, v in (("ascii", False), ("collision", False), ("level_of_detail", True), ("export_morph_targets", True),
                 ("vertex_color", True), ("export_preview_mesh", False), ("map_skeletal_motion_to_root", False),
                 ("export_local_time", True)):
        try:
            o.set_editor_property(k, v)
        except Exception as e:  # noqa: BLE001
            errors.append(f"FBX 옵션 {k}: {e}")
    return o


def assets_under(path: str, cls: str) -> list:
    reg = unreal.AssetRegistryHelpers.get_asset_registry()
    out = []
    for ad in reg.get_assets_by_path(path, recursive=True):
        try:
            name = str(ad.asset_class_path.asset_name)
        except Exception:  # noqa: BLE001
            name = str(ad.asset_class)
        if name == cls:
            out.append(ad)
    return out


def load(ad):
    try:
        return ad.get_asset()
    except Exception:  # noqa: BLE001
        return unreal.EditorAssetLibrary.load_asset(str(ad.package_name))


def material_info(mi, outdir: str, done: dict) -> dict:
    info: dict = {"path": mi.get_path_name(), "textures": {}, "scalars": {}, "vectors": {}}
    mel = unreal.MaterialEditingLibrary
    try:
        names = mel.get_texture_parameter_names(mi)
    except Exception as e:  # noqa: BLE001
        names = []
        errors.append(f"질감 이름 {mi.get_name()}: {e}")
    for n in names:
        try:
            tex = mel.get_material_instance_texture_parameter_value(mi, n)
        except Exception as e:  # noqa: BLE001
            errors.append(f"질감 값 {mi.get_name()}.{n}: {e}")
            continue
        if tex is None:
            continue
        key = tex.get_path_name()
        if key not in done:
            base = os.path.join(outdir, "tex", f"{tex.get_name()}")
            os.makedirs(os.path.dirname(base), exist_ok=True)
            fn = base + ".png"
            if not run_task(tex, fn):
                fn = base + ".tga"
                if not run_task(tex, fn):
                    fn = ""
            done[key] = os.path.basename(fn)
        info["textures"][str(n)] = done[key]
    for getter, names_fn, dst in ((mel.get_material_instance_scalar_parameter_value, mel.get_scalar_parameter_names, "scalars"),
                                  (mel.get_material_instance_vector_parameter_value, mel.get_vector_parameter_names, "vectors")):
        try:
            for n in names_fn(mi):
                v = getter(mi, n)
                info[dst][str(n)] = [v.r, v.g, v.b, v.a] if hasattr(v, "r") else float(v)
        except Exception as e:  # noqa: BLE001
            errors.append(f"{dst} {mi.get_name()}: {e}")
    return info


def export_character(folder: str, manifest: dict, tex_done: dict) -> None:
    name = folder.rstrip("/").split("/")[-1]
    outdir = os.path.join(OUT, name)
    os.makedirs(outdir, exist_ok=True)
    ch: dict = {"folder": folder, "skeletal": [], "cards": [], "materials": {}}
    for ad in assets_under(folder, "SkeletalMesh"):
        sk = load(ad)
        if sk is None:
            continue
        fn = os.path.join(outdir, f"{sk.get_name()}.fbx")
        ok = run_task(sk, fn, fbx_options())
        slots = []
        try:
            for m in sk.get_editor_property("materials"):
                mi = m.get_editor_property("material_interface")
                slot = str(m.get_editor_property("material_slot_name"))
                slots.append({"slot": slot, "material": mi.get_name() if mi else ""})
                if mi and mi.get_name() not in ch["materials"]:
                    ch["materials"][mi.get_name()] = material_info(mi, outdir, tex_done)
        except Exception as e:  # noqa: BLE001
            errors.append(f"재질 슬롯 {sk.get_name()}: {e}")
        try:
            lods = sk.get_editor_property("lod_info")
            nlod = len(lods)
        except Exception:  # noqa: BLE001
            nlod = -1
        ch["skeletal"].append({"asset": sk.get_path_name(), "fbx": os.path.basename(fn) if ok else "", "slots": slots,
                               "lods": nlod})
        log("스켈레탈", sk.get_name(), "LOD", nlod, "ok" if ok else "실패")
    manifest["characters"][name] = ch


def export_cards(path: str, manifest: dict, tex_done: dict) -> None:
    outdir = os.path.join(OUT, "_cards")
    for ad in assets_under(path, "StaticMesh"):
        n = str(ad.asset_name)
        if "card" not in n.lower() and "helmet" not in n.lower():
            continue
        sm = load(ad)
        if sm is None:
            continue
        os.makedirs(outdir, exist_ok=True)
        fn = os.path.join(outdir, f"{n}.fbx")
        ok = run_task(sm, fn, fbx_options())
        mats = {}
        try:
            for m in sm.get_editor_property("static_materials"):
                mi = m.get_editor_property("material_interface")
                if mi:
                    mats[mi.get_name()] = material_info(mi, outdir, tex_done)
        except Exception as e:  # noqa: BLE001
            errors.append(f"카드 재질 {n}: {e}")
        manifest["cards"].append({"asset": sm.get_path_name(), "fbx": os.path.basename(fn) if ok else "", "materials": mats})
        log("카드", n, "ok" if ok else "실패")


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    manifest: dict = {"engine": unreal.SystemLibrary.get_engine_version(), "root": ROOT, "characters": {}, "cards": [],
                      "grooms": [], "errors": errors}
    tex_done: dict = {}
    reg = unreal.AssetRegistryHelpers.get_asset_registry()
    # 캐릭터 폴더 = ROOT 바로 아래 폴더들(Common 빼고)
    try:
        subs = reg.get_sub_paths(ROOT, recurse=False)
    except Exception:  # noqa: BLE001
        subs = unreal.EditorAssetLibrary.list_assets(ROOT, recursive=False, include_folder=True)
    for s in subs:
        s = str(s)
        if s.rstrip("/").endswith("/Common"):
            continue
        try:
            export_character(s, manifest, tex_done)
        except Exception:  # noqa: BLE001
            errors.append(traceback.format_exc())
    for p in {ROOT, EXTRA}:
        try:
            export_cards(p, manifest, tex_done)
        except Exception:  # noqa: BLE001
            errors.append(traceback.format_exc())
    for ad in assets_under(ROOT, "GroomAsset"):   # 가닥 머리카락은 못 쓰지만 이름·카드 설정을 적어 둔다
        manifest["grooms"].append(str(ad.package_name))
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
    log("끝 — 캐릭터", len(manifest["characters"]), "카드", len(manifest["cards"]), "오류", len(errors))


main()
