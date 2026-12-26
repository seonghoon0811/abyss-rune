#!/usr/bin/env python3
"""바깥 자료(CC0)를 내려받아 게임용으로 줄이고 고쳐 game/assets/에 넣는다.

  python3 game/tools/assets/build_assets.py fetch --cache /tmp/ar-src     # 원본 내려받기(GitHub 사본, 필요한 파일만)
  python3 game/tools/assets/build_assets.py build --cache /tmp/ar-src     # 줄이기·고치기 → game/assets/
  python3 game/tools/assets/build_assets.py build --cache /tmp/ar-src --only hero,models

하는 일
- 주인공(광전사·남): Quaternius 옷(Ranger) + 머리(Universal Base Characters)를 Blender로 조립하고(hero_assemble.py)
  망토·방패를 직접 만들어 붙인 몸에, UAL1·UAL2·Mesh2Motion 동작을 전부 옮겨 붙여(retarget.py) characters/hero_m.glb로.
  옷 색은 컨셉(잿빛·흙빛)으로 바꾸고 망토·방패 질감은 코드로 만든다(hero_tex.py). 질감은 characters/textures/.
  동작 이름은 sources.ANIMS 오른쪽 이름. (g1.1.6까지 쓰던 UAL1 마네킹 몸 characters/mannequin.glb는 g1.1.7에서 뺐다.)
  Mesh2Motion 대검 두손 동작(.blend)은 fetch 때 Blender(bpy, 환경 변수 BPY_PYTHON)로 glb로 굽고(m2m_export.py),
  build 때 뼈대 쉬는 자세 차이를 세계 회전 기준으로 옮겨 붙인다(retarget.py). 두 달리기를 걸음 박자에 맞춰 섞은
  동작(sources.BLENDS, 대검 달리기 run_heavy)은 anim_blend.py가 굽는다.
- 환경 모델: 면 수를 목표까지 줄이고(meshoptimizer) 질감을 512로 줄여 env/<이름>.glb 하나로.
- 바닥·벽 질감: 1k 색·법선·ARM(가림·거칠기·금속) jpg를 textures/<이름>_*.jpg로.
- 폐허·잔해·룬 유물: 무너진 벽·모서리·탑·흙더미·들보·길가 돌·룬 비석·고대 도관을 Blender로 직접 지어(ruins_kit.py) env/로.
- 직접 만든 것: 마른 나무 3종, 대검(procgen.py).
필요한 것: Python 3, numpy, Pillow, meshoptimizer(pip), git. Mesh2Motion 굽기·주인공 조립은 bpy(pip install bpy, Python 3.13).
"""
from __future__ import annotations

import argparse
import io
import os
import subprocess
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402
import procgen  # noqa: E402
import anim_blend  # noqa: E402
import retarget  # noqa: E402
import sources as S  # noqa: E402

# 질감 색 빼기(0 = 그대로, 1 = 완전 회색)
# g1.3.82: 질감에 색 빼기를 구워 넣지 않는다(원인 기준서 6번) — 채도는 게임이 모델마다(EnvKit.MODEL_SAT × SAT_K) 정한다.
DESAT: dict[str, float] = {}

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(GAME, "assets")


# ------------------------------------------------------------------ 내려받기

def _patterns() -> dict[str, list[str]]:
    p: dict[str, list[str]] = {}
    for repo, path in (S.UAL1, S.UAL2):
        p.setdefault(repo, []).append("/" + path)
        p[repo].append("/" + os.path.dirname(os.path.dirname(path)) + "/License.txt")
    for repo, folder, _t, _s in S.MODELS.values():
        p.setdefault(repo, []).append(f"/{folder}/1k/")
    for repo, folder in S.TEXTURES.values():
        p.setdefault(repo, []).append(f"/{folder}/1k/{folder}_diff_1k.jpg")
        p[repo].append(f"/{folder}/1k/{folder}_nor_gl_1k.jpg")
        p[repo].append(f"/{folder}/1k/{folder}_arm_1k.jpg")
    for rel in S.M2M.values():
        p.setdefault("mesh2motion-assets", []).append("/" + S.M2M_DIR + rel)
    # 주인공 몸(옷·머리·머리카락) — 경로에 [ ]가 있어 sparse-checkout 무늬에서는 \[ \]로 적는다
    o, u = _esc(S.OUTFIT_DIR), _esc(S.UBC_DIR)
    p["mesh2motion-assets"] += [f"/{o}Exports/glTF (Godot-Unreal)/Outfits/Male_Ranger.*",
                                f"/{o}Exports/glTF (Godot-Unreal)/Outfits/Male_Peasant.*",
                                f"/{o}Exports/glTF (Godot-Unreal)/Outfits/Female_Peasant.*",
                                f"/{o}Exports/glTF (Godot-Unreal)/Outfits/Female_Ranger.*",
                                f"/{o}Exports/glTF (Godot-Unreal)/Modular Parts/*_Peasant_*",
                                f"/{o}Exports/glTF (Godot-Unreal)/Modular Parts/*_Ranger_*",
                                f"/{o}Textures/Peasant/T_Peasant_*.png",
                                f"/{o}Textures/Ranger/T_Ranger_*.png", f"/{o}Textures/Base/T_Regular_Male_*.png",
                                f"/{o}License_Standard.txt"]
    body_dir = _esc(os.path.dirname(S.HERO["body"][1]))
    hair_dir = _esc(S.HERO["hair_dir"][1])
    p["ubc-assets"] = [f"/{body_dir}/Superhero_Male_FullBody.*", f"/{body_dir}/T_Superhero_Male_*",
                       f"/{body_dir}/T_Eye_*", f"/{body_dir}/T_Hair_1_*", f"/{u}License_Standard.txt"]
    p["ubc-assets"] += [f"/{hair_dir}{h}.*" for h in S.HERO_HAIR] + [f"/{hair_dir}T_Hair_1_*"]
    p["ubc-assets"] += [f"/{body_dir}/Superhero_Female_FullBody.*", f"/{body_dir}/T_Superhero_Female_*"]
    p["ubc-assets"] += [f"/{hair_dir}{h}.*" for n in S.NPCS.values() for h in n["hair"]] + [f"/{hair_dir}T_Hair_2_*"]
    repo, folder = S.BARK
    for kind in ("Color", "NormalGL", "Roughness", "Displacement"):
        p.setdefault(repo, []).append(f"/{folder}/1K-JPG/{folder}_1K-JPG_{kind}.jpg")
    for repo in p:
        p[repo] += ["/LICENSE", "/README.md"]
    return p


def _esc(path: str) -> str:
    return path.replace("[", "\\[").replace("]", "\\]")


def fetch(cache: str) -> None:
    os.makedirs(cache, exist_ok=True)
    for repo, pats in _patterns().items():
        url = S.REPOS[repo][0]
        d = os.path.join(cache, repo)
        if not os.path.isdir(os.path.join(d, ".git")):
            subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", url, d], check=True)
        subprocess.run(["git", "-C", d, "sparse-checkout", "set", "--no-cone", *pats], check=True)
        subprocess.run(["git", "-C", d, "checkout", "-q", "HEAD"], check=True)
        print("받음", repo, len(pats), "묶음")
    bake_m2m(cache)


def bake_m2m(cache: str) -> None:
    """Mesh2Motion .blend → 변형 뼈 glb (Blender 파이썬 필요: 환경 변수 BPY_PYTHON, 없으면 건너뜀)."""
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        print("BPY_PYTHON 없음 → Mesh2Motion 동작 굽기 건너뜀(이미 구운 파일이 있으면 그것을 씀)")
        return
    src = os.path.join(cache, "mesh2motion-assets", S.M2M_DIR)
    dst = os.path.join(cache, "m2m-glb")
    pairs = [f"{k}={v}" for k, v in S.M2M.items()]
    subprocess.run([py, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "m2m_export.py"), src, dst,
                    *pairs], check=True)


# ------------------------------------------------------------------ 그림

def _jpg(data_or_img, size: int | None, quality: int = 88, gray: bool = False) -> bytes:
    im = data_or_img if isinstance(data_or_img, Image.Image) else Image.open(io.BytesIO(data_or_img))
    im = im.convert("L" if gray else "RGB")
    if size and max(im.size) > size:
        im = im.resize((size, size), Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, "JPEG", quality=quality)
    return b.getvalue()


# ------------------------------------------------------------------ 동작 옮기기

def _add_retargeted(out: glb.GlbOut, src: glb.GltfIn, base: glb.GltfIn, name_to_node: dict, game_name: str,
                    anim_index: int = 0) -> int:
    """다른 뼈대 동작을 우리 뼈대로 옮겨(retarget.py) 동작 하나로 넣는다. 손가락 끝 뼈·안 움직이는 뼈는 줄인다."""
    return _add_tracks(out, name_to_node, game_name, *retarget.retarget(src, base, anim_index))


def _add_tracks(out: glb.GlbOut, name_to_node: dict, game_name: str, times: np.ndarray, rot: dict, pos: dict) -> int:
    """(시간, 뼈 이름→회전, 뼈 이름→위치)를 동작 하나로 넣는다."""
    ti = out.accessor(times.astype(np.float32), minmax=True)
    t0 = out.accessor(times[:1].astype(np.float32), minmax=True)
    samplers, channels = [], []
    for path, table in (("rotation", rot), ("translation", pos)):
        for bone, vals in table.items():
            if bone not in name_to_node or "_leaf_" in bone:
                continue
            same = np.allclose(vals, vals[0], atol=1e-5)
            oi = out.accessor((vals[:1] if same else vals).astype(np.float32))
            samplers.append({"input": t0 if same else ti, "output": oi, "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": name_to_node[bone], "path": path}})
    out.add("animations", {"name": game_name, "samplers": samplers, "channels": channels})
    return len(channels)


# ------------------------------------------------------------------ 주인공(광전사·남)

# 재질 이름(hero_assemble.py가 붙임) → (질감 묶음, 거칠기, 금속, 양면)
HERO_MATS = {
    "hero_outfit": ("outfit", 1.0, 1.0, False),  # ORM 질감이 거칠기·금속을 정한다
    "hero_skin": ("skin", 1.0, 0.0, False),
    "hero_face": ("face", 1.0, 0.0, False),
    "hero_hair": ("hair", 0.75, 0.0, False),
    "hero_eyes": ("eyes", 0.25, 0.0, False),
    "hero_cloak": ("cloak", 0.95, 0.0, True),
    "hero_wood": ("wood", 0.85, 0.0, False),
    "hero_iron": ("iron", 0.45, 0.85, False),
    "hero_fur": ("fur", 1.0, 0.0, True),
}
KEEP_ATTRS = ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")


def _hero_textures(cache: str) -> dict[str, dict[str, str]]:
    """원본 질감을 줄이고 색을 바꿔 characters/textures/hero_*.jpg로. 돌려주는 것: 묶음 → {종류: glb 기준 경로}."""
    import hero_tex as HT
    roots = {k: os.path.join(cache, repo, rel) for k, (repo, rel) in S.HERO.items()}
    roots["body_dir"] = os.path.dirname(roots["body"])
    d = os.path.join(OUT, "characters", "textures")
    os.makedirs(d, exist_ok=True)
    made: dict[str, dict[str, str]] = {}

    def put(group: str, kind: str, im: Image.Image, size: int | None = None) -> None:
        fname = f"hero_{group}_{kind}.jpg"
        open(os.path.join(d, fname), "wb").write(HT.jpg(im, size))
        made.setdefault(group, {})[kind] = f"textures/{fname}"

    for group, spec in S.HERO_TEX.items():
        size = spec["size"]
        for kind in ("diff", "nor", "arm", "rough"):
            if kind not in spec:
                continue
            key, rel = spec[kind]
            im = Image.open(os.path.join(roots[key], rel)).convert("RGB").resize((size, size), Image.LANCZOS)
            if kind == "diff" and group == "outfit":
                im = HT.retint_outfit(im)
            elif kind == "diff" and group == "hair":
                im = HT.tint(im, S.HAIR_COLOR)
            if kind == "rough":
                put(group, "arm", HT.pack_arm(im, size))
            else:
                put(group, kind, im)
    diff, nor = HT.cloak()
    put("cloak", "diff", diff)
    put("cloak", "nor", nor)
    diff, nor = HT.wood()
    put("wood", "diff", diff)
    put("wood", "nor", nor)
    put("iron", "diff", HT.iron())
    diff, nor = HT.fur()
    put("fur", "diff", diff)
    put("fur", "nor", nor)
    total = sum(os.path.getsize(os.path.join(d, f)) for f in os.listdir(d) if f.startswith("hero_"))
    print(f"주인공 질감 {sum(len(v) for v in made.values())}장 · {total / 1e6:.1f} MB")
    return made


def _pack_body(glb_path: str, mats: dict, tex: dict[str, dict[str, str]]):
    """Blender가 내보낸 사람 몸 glb → 게임용 glb 바탕(재질에 옆 jpg 질감 연결 · 필요한 꼭짓점 값만 · 노드·피부).
    돌려주는 것: (새 glb, 원본 glTF json, 원본 읽개, 삼각형 수). 동작은 부르는 쪽이 붙인다."""
    base = glb.GltfIn(glb_path)
    out = glb.GlbOut()
    j = base.j
    # 재질: 이름으로 질감 묶음을 붙인다(그림은 파일 안에 넣지 않고 옆 jpg를 가리킴 → Godot가 압축·밉맵)
    tex_index: dict[str, int] = {}

    def t(uri: str) -> int:
        if uri not in tex_index:
            tex_index[uri] = out.image(None, os.path.splitext(os.path.basename(uri))[0], uri=uri)
        return tex_index[uri]

    for m in j["materials"]:
        group, rough, metal, double = mats[m["name"]]
        g = tex[group]
        pbr = {"baseColorFactor": [1, 1, 1, 1], "roughnessFactor": rough, "metallicFactor": metal,
               "baseColorTexture": {"index": t(g["diff"])}}
        mat = {"name": m["name"], "pbrMetallicRoughness": pbr, "doubleSided": double}
        if "arm" in g:
            pbr["metallicRoughnessTexture"] = {"index": t(g["arm"])}
            if group == "outfit":
                mat["occlusionTexture"] = {"index": t(g["arm"])}
        if "nor" in g:
            mat["normalTexture"] = {"index": t(g["nor"])}
        if "emit" in g:   # 빛 지도(감염자 룬 핏줄·눈·결정)
            mat["emissiveTexture"] = {"index": t(g["emit"])}
            mat["emissiveFactor"] = [1.0, 1.0, 1.0]
        out.add("materials", mat)
    tris = 0
    for m in j["meshes"]:
        prims = []
        for p in m["primitives"]:
            attrs = {}
            for name in KEEP_ATTRS:  # 머리 원본에 딸린 빈 UV·색(COLOR_0 등)은 버린다(Godot가 꼭짓점 색을 곱하지 않게)
                if name in p["attributes"]:
                    attrs[name] = out.accessor(base.accessor(p["attributes"][name]), glb.ARRAY_BUFFER,
                                               minmax=(name == "POSITION"))
            n_vert = base.accessor(p["attributes"]["POSITION"]).shape[0]
            idx = base.accessor(p["indices"]).astype(np.uint16 if n_vert < 65535 else np.uint32)
            tris += idx.size // 3
            prims.append({"attributes": attrs, "indices": out.accessor(idx, glb.ELEMENT_ARRAY_BUFFER),
                          "material": p.get("material", 0), "mode": 4})
        out.add("meshes", {"name": m.get("name", "mesh"), "primitives": prims})
    out.j["nodes"] = [{k: v for k, v in n.items() if k in ("name", "children", "translation", "rotation", "scale",
                                                          "mesh", "skin")} for n in j["nodes"]]
    out.j["scenes"] = j["scenes"]
    out.j["scene"] = j.get("scene", 0)
    for sk in j["skins"]:
        s2 = dict(sk)
        s2["inverseBindMatrices"] = out.accessor(base.accessor(sk["inverseBindMatrices"]))
        out.add("skins", s2)
    return out, j, base, tris


def build_hero(cache: str) -> None:
    tex = _hero_textures(cache)
    glb_path = os.path.join(cache, "hero", "hero_m.glb")
    py = os.environ.get("BPY_PYTHON", "")
    if py:
        roots = {k: os.path.join(cache, repo, rel) for k, (repo, rel) in S.HERO.items()}
        subprocess.run([py, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_assemble.py"),
                        "--outfit", roots["outfit"], "--body", roots["body"], "--hair-dir", roots["hair_dir"],
                        "--hair", *S.HERO_HAIR, "--out", glb_path], check=True)
    elif not os.path.exists(glb_path):
        raise SystemExit("BPY_PYTHON 없음: 주인공 몸 조립(Blender)이 필요하다")
    out, j, base, tris = _pack_body(glb_path, HERO_MATS, tex)
    name_to_node = {n["name"]: i for i, n in enumerate(j["nodes"])}
    # 동작: 원본 뼈대(UAL1·UAL2·Mesh2Motion)마다 쉬는 자세가 조금씩 달라(목 17°, 가슴 14° …) 전부 세계 회전 기준으로 옮긴다
    srcs: dict[tuple, glb.GltfIn] = {}
    for key in (S.UAL1, S.UAL2):
        srcs[key] = glb.GltfIn(os.path.join(cache, key[0], key[1]))
    for name in S.M2M:
        srcs[("m2m", name)] = glb.GltfIn(os.path.join(cache, "m2m-glb", name + ".glb"))
    kept = 0
    for src_key, src_name, game_name in S.ANIMS:
        src = srcs[src_key]
        index = 0
        if src_key[0] != "m2m":
            index = next((i for i, a in enumerate(src.j["animations"]) if a["name"] == src_name), -1)
            if index < 0:
                raise SystemExit(f"동작 없음: {src_name}")
        if game_name in S.TRIMS:   # 가운데만 떼어 고리로(g1.3.40)
            kept += _add_tracks(out, name_to_node, game_name,
                                *anim_blend.trim_loop(*retarget.retarget(src, base, index), *S.TRIMS[game_name]))
            continue
        kept += _add_retargeted(out, src, base, name_to_node, game_name, index)
    # 섞어 만든 동작(anim_blend.py): 두 원본을 걸음 박자에 맞춰 섞는다
    for game_name, (ka, na), (kb, nb), w, bob, *more in S.BLENDS:
        pair = []
        for key, nm in ((ka, na), (kb, nb)):
            src = srcs[key]
            index = 0 if key[0] == "m2m" else next(i for i, a in enumerate(src.j["animations"]) if a["name"] == nm)
            pair.append((src, index))
        kept += _add_tracks(out, name_to_node, game_name,
                            *anim_blend.blend(base, pair[0], pair[1], w, bob=bob, fixed_len=bool(more and more[0])))
    os.makedirs(os.path.join(OUT, "characters"), exist_ok=True)
    path = os.path.join(OUT, "characters", "hero_m.glb")
    out.write(path)
    print(f"주인공: 삼각형 {tris} · 재질 {len(j['materials'])} · 동작 {len(S.ANIMS)}개 · 트랙 {kept} · "
          f"{os.path.getsize(path) / 1e6:.1f} MB")


GHOUL_MATS = {   # 재질 이름 → (질감 묶음, 거칠기, 금속, 양면)
    "ghoul_rags": ("rags", 0.95, 0.0, True),
    "ghoul_skin": ("skin", 0.75, 0.0, False),
    "ghoul_face": ("face", 0.75, 0.0, False),
    "ghoul_eyes": ("eyes", 0.4, 0.0, False),
    "ghoul_rune": ("rune", 0.3, 0.0, False),
}


def _ghoul_textures(cache: str) -> dict[str, dict[str, str]]:
    """감염자 질감: 누더기(농부 옷 → 그을린 잿빛) · 재 피부 + 빛나는 룬 핏줄 · 타오르는 눈 · 룬 결정."""
    import hero_tex as HT
    roots = {k: os.path.join(cache, repo, rel) for k, (repo, rel) in S.HERO.items()}
    roots["body_dir"] = os.path.dirname(roots["body"])
    d = os.path.join(OUT, "characters", "textures")
    made: dict[str, dict[str, str]] = {}

    def put(group: str, kind: str, im: Image.Image) -> None:
        fname = f"ghoul_{group}_{kind}.jpg"
        open(os.path.join(d, fname), "wb").write(HT.jpg(im, None))
        made.setdefault(group, {})[kind] = f"textures/{fname}"

    for group, spec in S.GHOUL_TEX.items():
        size = spec["size"]
        src = {k: Image.open(os.path.join(roots[spec[k][0]], spec[k][1])).convert("RGB").resize((size, size), Image.LANCZOS)
               for k in ("diff", "nor")}
        put(group, "nor", src["nor"])
        if group == "rags":
            put(group, "diff", HT.ghoul_rags(src["diff"]))
        else:
            col, emit = HT.ghoul_skin(src["diff"], seed=61 if group == "skin" else 71)
            put(group, "diff", col)
            put(group, "emit", emit)
    eye = Image.new("RGB", (64, 64), (255, 150, 60))
    put("eyes", "diff", eye)
    put("eyes", "emit", eye)
    rune = Image.new("RGB", (64, 64), (255, 170, 80))
    put("rune", "diff", Image.new("RGB", (64, 64), (120, 70, 40)))
    put("rune", "emit", rune)
    return made


def build_ghoul(cache: str) -> None:
    """룬 감염자 몸(동작 없음 — 게임이 주인공 동작 묶음을 같이 붙인다, 뼈 이름이 같음)."""
    tex = _ghoul_textures(cache)
    glb_path = os.path.join(cache, "hero", "ghoul_m.glb")
    py = os.environ.get("BPY_PYTHON", "")
    if py:
        roots = {k: os.path.join(cache, repo, rel) for k, (repo, rel) in S.GHOUL.items()}
        subprocess.run([py, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "ghoul_assemble.py"),
                        "--outfit", roots["outfit"], "--body", roots["body"], "--out", glb_path], check=True)
    elif not os.path.exists(glb_path):
        raise SystemExit("BPY_PYTHON 없음: 감염자 몸 조립(Blender)이 필요하다")
    out, j, _base, tris = _pack_body(glb_path, GHOUL_MATS, tex)
    path = os.path.join(OUT, "characters", "ghoul_m.glb")
    out.write(path)
    print(f"감염자: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


NPC_MATS = {   # 야영지 사람들: 피부·얼굴·머리카락·눈은 주인공 질감을 같이 쓴다
    "npc_cloth": ("cloth", 0.95, 0.0, True),      # 농부 옷 조각
    "npc_cloth_r": ("cloth_r", 0.95, 0.0, True),  # 사냥꾼 옷 조각(g1.3.40: 섞어 입으면 질감이 둘)
    "npc_face_f": ("face_f", 0.8, 0.0, False),
    "hero_skin": ("skin", 0.8, 0.0, False),
    "hero_face": ("face", 0.8, 0.0, False),
    "hero_hair": ("hair", 0.75, 0.0, True),
    "hero_eyes": ("eyes", 0.25, 0.0, False),
}


def _shade(lum: np.ndarray, mask: np.ndarray, target: tuple) -> np.ndarray:
    """바꿀 곳의 밝기 무늬(주름)만 남기고 평균을 목표 색으로: 가운데 밝기(확실히 바꿀 곳의 중앙값) 기준 ±, 대비는 0.6~1.3배로 묶음
    (흰 천의 가장 밝은 곳이 목표 색보다 훨씬 밝게 남아 불빛 아래 하얗게 떴다)."""
    core = lum[mask > 0.8]
    ref = float(np.median(core)) if core.size else 0.5
    return np.clip(np.clip(lum / max(ref, 1e-3), 0.6, 1.3) * np.array(target, np.float32), 0, 1)


def _recolor(im: Image.Image, spec: dict) -> Image.Image:
    """옷 질감 한 부분만 색 바꾸기(g1.3.40): cream = 밝고 채도 낮은 천(셔츠·바지) · green = 사냥꾼 초록 천.
    밝기 무늬(주름·바늘땀)는 그대로 두고 색만 갈아 끼운다(부드러운 가장자리). 둘 다 주면 둘 다."""
    a = np.asarray(im).astype(np.float32) / 255.0
    hsv = np.asarray(im.convert("HSV")).astype(np.float32) / 255.0
    h, sat, val = hsv[..., 0] * 360.0, hsv[..., 1], hsv[..., 2]
    out = a
    if "cream" in spec:   # 흰 셔츠가 어둠 속에서 혼자 떠 보였다(12-16 회사 PC 화면) → 바랜 천 색으로
        mask = (np.clip((val - 0.4) / 0.1, 0, 1) * np.clip((0.4 - sat) / 0.1, 0, 1))[..., None]
        lum = a.mean(axis=-1, keepdims=True)
        new = _shade(lum, mask, spec["cream"])
        out = out * (1 - mask) + new * mask
    if "green" in spec:
        mask = (np.clip(1.0 - np.abs(h - 110.0) / 60.0, 0, 1) * np.clip((sat - 0.1) / 0.1, 0, 1))[..., None]
        lum = a.max(axis=-1, keepdims=True)
        new = _shade(lum, mask, spec["green"])
        out = out * (1 - mask) + new * mask
    return Image.fromarray((out * 255).astype(np.uint8))


def _npc_textures(cache: str) -> dict[str, dict[str, str]]:
    """옷 질감(농부·사냥꾼)을 잿빛·흙빛으로(채도 45%·조금 어둡게) + 여자 얼굴. 주인공 질감은 이미 있는 파일을 가리킨다."""
    import hero_tex as HT
    from PIL import ImageEnhance
    roots = {k: os.path.join(cache, repo, rel) for k, (repo, rel) in S.HERO.items()}
    roots["body_dir"] = os.path.dirname(roots["body"])
    d = os.path.join(OUT, "characters", "textures")
    made: dict[str, dict[str, str]] = {}

    def put(group: str, kind: str, im: Image.Image) -> None:
        fname = f"npc_{group}_{kind}.jpg"
        open(os.path.join(d, fname), "wb").write(HT.jpg(im, None))
        made.setdefault(group, {})[kind] = f"textures/{fname}"

    for group, spec in S.NPC_TEX.items():
        size = spec["size"]
        src = {k: Image.open(os.path.join(roots[spec[k][0]], spec[k][1])).convert("RGB").resize((size, size), Image.LANCZOS)
               for k in ("diff", "nor")}
        put(group, "nor", src["nor"])
        diff = src["diff"]
        if "cream" in spec or "green" in spec:
            diff = _recolor(diff, spec)
        if group != "face_f":
            diff = ImageEnhance.Brightness(ImageEnhance.Color(diff).enhance(0.5)).enhance(1.15)
        put(group, "diff", diff)
    for g in ("skin", "face", "hair", "eyes"):
        made[g] = {k: f"textures/hero_{g}_{k}.jpg" for k in ("diff", "nor", "arm")
                   if os.path.exists(os.path.join(d, f"hero_{g}_{k}.jpg"))}
    return made


def build_npc(cache: str) -> None:
    """야영지 사람들 몸 3종(동작 없음 — 게임이 주인공 동작 묶음을 같이 붙인다, 뼈 이름이 같음)."""
    tex = _npc_textures(cache)
    py = os.environ.get("BPY_PYTHON", "")
    hair_dir = os.path.join(cache, S.HERO["hair_dir"][0], S.HERO["hair_dir"][1])
    for name, spec in S.NPCS.items():
        glb_path = os.path.join(cache, "hero", name + ".glb")
        if py:
            cmd = [py, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "npc_assemble.py"),
                   "--outfit", *[os.path.join(cache, *o) for o in spec["outfit"]], "--body", os.path.join(cache, *spec["body"]),
                   "--hair-dir", hair_dir, "--hair", *spec["hair"], "--neck-cut", str(spec["neck"]), "--out", glb_path]
            if spec["hood"]:
                cmd.append("--keep-hood")
            subprocess.run(cmd, check=True)
        elif not os.path.exists(glb_path):
            raise SystemExit("BPY_PYTHON 없음: 야영지 사람 몸 조립(Blender)이 필요하다")
        tex_n = dict(tex)
        tex_n["cloth"] = tex[spec["tex"].get("cloth", "peasant_2")]
        tex_n["cloth_r"] = tex[spec["tex"].get("cloth_r", "ranger_3")]
        out, j, _base, tris = _pack_body(glb_path, NPC_MATS, tex_n)
        path = os.path.join(OUT, "characters", name + ".glb")
        out.write(path)
        print(f"야영지 사람 {name}: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


# ------------------------------------------------------------------ 환경 모델

def _simplify(pos: np.ndarray, idx: np.ndarray, target_tris: int, max_err: float = 0.08) -> np.ndarray:
    """면 수 줄이기. 질감 이음매(UV 경계)는 지키는 보통 방식만 쓴다(거친 방식은 질감이 번져 보여서 안 씀)."""
    import meshoptimizer as mo
    idx32 = np.ascontiguousarray(idx.astype(np.uint32))
    want = max(3, min(idx32.size, target_tris * 3))
    if want >= idx32.size:
        return idx32
    dest = np.zeros(idx32.size, dtype=np.uint32)
    n = mo.simplify(dest, idx32, np.ascontiguousarray(pos.astype(np.float32)), target_index_count=want,
                    target_error=max_err)
    return dest[:n]


def build_model(cache: str, game_name: str, repo: str, folder: str, tris: int, tex: int,
                out_name: str | None = None) -> None:
    """out_name이 있으면(가벼운 판) 질감 파일은 새로 쓰지 않고 game_name의 것을 같이 쓴다."""
    bake_gltf(os.path.join(cache, repo, folder, "1k", f"{folder}_1k.gltf"), game_name, tris, tex, out_name,
              rename={folder: game_name}, desat={game_name: DESAT[game_name]} if game_name in DESAT else {})


def bake_gltf(path: str, game_name: str, tris: int, tex: int, out_name: str | None = None,
              rename: dict[str, str] | None = None, desat: dict[str, float] | None = None) -> None:
    """glTF 하나 → env/<이름>.glb(면 줄이기 + 질감은 env/textures/ 옆 파일).
    rename: 질감 파일 이름 앞부분 바꾸기(여러 모델이 같은 질감을 같이 쓰게), desat: 바꾼 이름 앞부분 → 색 빼는 양."""
    src = glb.GltfIn(path)
    j = src.j
    rename = rename or {}
    desat = desat or {}
    out = glb.GlbOut()
    tex_dir = os.path.join(OUT, "env", "textures")
    os.makedirs(tex_dir, exist_ok=True)
    total = sum(src.j["accessors"][p["indices"]]["count"] // 3 for m in j["meshes"] for p in m["primitives"])
    ratio = min(1.0, tris / max(1, total))
    tex_map: dict[int, int] = {}

    def tex_of(ti: int) -> int:
        if ti not in tex_map:
            im_i = j["textures"][ti]["source"]
            stem = os.path.splitext(os.path.basename(j["images"][im_i].get("uri", f"{game_name}_{im_i}")))[0]
            for a, b in rename.items():
                stem = stem.replace(a, b)
            stem = stem.replace("_1k", "")
            fname = f"{stem}.jpg"
            amount = next((v for k, v in desat.items() if stem.startswith(k)), 0.0)
            if out_name is None:
                data = src.image_bytes(im_i)
                if "_diff" in stem and amount > 0:
                    # 사진 질감의 붉은·노란 기를 빼서 어두운 회색 세계에 맞춘다
                    im = Image.open(io.BytesIO(data)).convert("RGB")
                    grey = im.convert("L").convert("RGB")
                    data = _jpg(Image.blend(im, grey, amount), tex)
                    open(os.path.join(tex_dir, fname), "wb").write(data)
                else:
                    open(os.path.join(tex_dir, fname), "wb").write(_jpg(data, tex))
            tex_map[ti] = out.image(None, stem, uri=f"textures/{fname}")
        return tex_map[ti]

    for m in j.get("materials", []):
        m2 = {"name": m.get("name", "mat"), "doubleSided": False}
        pbr = dict(m.get("pbrMetallicRoughness", {}))
        if "baseColorTexture" in pbr:
            pbr["baseColorTexture"] = {"index": tex_of(pbr["baseColorTexture"]["index"])}
        if "metallicRoughnessTexture" in pbr:
            pbr["metallicRoughnessTexture"] = {"index": tex_of(pbr["metallicRoughnessTexture"]["index"])}
        m2["pbrMetallicRoughness"] = pbr
        if "normalTexture" in m:
            m2["normalTexture"] = {"index": tex_of(m["normalTexture"]["index"])}
        if "occlusionTexture" in m:
            m2["occlusionTexture"] = {"index": tex_of(m["occlusionTexture"]["index"])}
        if m.get("alphaMode"):
            m2["alphaMode"] = m["alphaMode"]
            if "alphaCutoff" in m:
                m2["alphaCutoff"] = m["alphaCutoff"]
        out.add("materials", m2)
    made = 0
    for m in j["meshes"]:
        prims = []
        for p in m["primitives"]:
            a = p["attributes"]
            pos = src.accessor(a["POSITION"]).astype(np.float32)
            idx = src.accessor(p["indices"]).astype(np.uint32)
            new_idx = _simplify(pos, idx, int(idx.size // 3 * ratio), 0.3 if out_name else 0.08)
            used, remap = np.unique(new_idx, return_inverse=True)
            attrs = {"POSITION": out.accessor(pos[used], glb.ARRAY_BUFFER, minmax=True)}
            for name in ("NORMAL", "TEXCOORD_0"):
                if name in a:
                    attrs[name] = out.accessor(src.accessor(a[name]).astype(np.float32)[used], glb.ARRAY_BUFFER)
            if "COLOR_0" in a:
                # g1.3.79: 꼭짓점 색(가림 × 부품 색 차이, weather.py) — 선형 값을 8비트로(게임 셰이더가 ALBEDO에 곱함)
                ca = j["accessors"][a["COLOR_0"]]
                col = src.accessor(a["COLOR_0"]).astype(np.float32)
                if ca["componentType"] != 5126:
                    col /= 255.0 if ca["componentType"] == 5121 else 65535.0
                if col.shape[1] == 3:
                    col = np.concatenate([col, np.ones((col.shape[0], 1), np.float32)], axis=1)
                attrs["COLOR_0"] = out.accessor(np.clip(np.round(col[used] * 255.0), 0, 255).astype(np.uint8),
                                                glb.ARRAY_BUFFER, normalized=True)
            dt = np.uint16 if used.size < 65535 else np.uint32
            prims.append({"attributes": attrs, "indices": out.accessor(remap.astype(dt), glb.ELEMENT_ARRAY_BUFFER),
                          "material": p.get("material", 0), "mode": 4})
            made += new_idx.size // 3
        out.add("meshes", {"name": m.get("name", "mesh"), "primitives": prims})
    out.j["nodes"] = [{k: v for k, v in n.items() if k in ("name", "children", "translation", "rotation", "scale",
                                                          "mesh", "matrix")} for n in j["nodes"]]
    out.j["scenes"] = j["scenes"]
    out.j["scene"] = j.get("scene", 0)
    path = os.path.join(OUT, "env", f"{out_name or game_name}.glb")
    out.write(path)
    print(f"모델 {out_name or game_name:16s} {total:>7} → {made:>5} 삼각형 · {os.path.getsize(path) / 1e6:.2f} MB")


def build_models(cache: str) -> None:
    for name, (repo, folder, tris, tex) in S.MODELS.items():
        build_model(cache, name, repo, folder, tris, tex)
    for out_name, (base, tris) in S.EDGE_MODELS.items():
        repo, folder, _t, _s = S.MODELS[base]
        build_model(cache, base, repo, folder, tris, 0, out_name)


# ------------------------------------------------------------------ 폐허·잔해·룬 유물

def build_ruins(cache: str) -> None:
    """ruins_kit.py(Blender)로 조각을 직접 짓고 env/<이름>.glb로 굽는다. 질감 없음(이름만 붙인 재질 → EnvKit.MATS)."""
    out = os.path.join(cache, "ruins")
    py = os.environ.get("BPY_PYTHON", "")
    if py:
        subprocess.run([py, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "ruins_kit.py"),
                        "--out", out], check=True)
    elif not os.path.isdir(out):
        raise SystemExit("BPY_PYTHON 없음: 폐허 조각 만들기(Blender)가 필요하다")
    for name, tris in S.RUINS.items():
        bake_gltf(os.path.join(out, name, name + ".gltf"), name, tris, 0)


# ------------------------------------------------------------------ 질감

def build_textures(cache: str) -> None:
    d = os.path.join(OUT, "textures")
    os.makedirs(d, exist_ok=True)
    total = 0
    # 카메라 거리 24m·1600x900에서 땅 한 장(3~4m)이 화면 약 160px → 512면 화면 점보다 질감 점이 많다.
    # 1024는 내려받기·그래픽 메모리만 4배로 늘리고 눈에 보이는 차이가 없어 512로 둔다.
    # 가림·거칠기(arm)는 벽 재질(stone_*)·결 재질(plank·rough_wood, g1.3.79)만 쓴다(땅 셰이더는 거칠기 고정).
    for name, (repo, folder) in S.TEXTURES.items():
        kinds = [("diff", 512), ("nor_gl", 512)] + ([("arm", 512)] if name in ("stone_wall", "stone_floor", "road_cobble", "plank", "rough_wood", "stone_block", "ancient_stone") else [])
        for kind, size in kinds:
            src = os.path.join(cache, repo, folder, "1k", f"{folder}_{kind}_1k.jpg")
            dst = os.path.join(d, f"{name}_{kind.split('_')[0]}.jpg")
            open(dst, "wb").write(_jpg(open(src, "rb").read(), size, quality=90))
            total += os.path.getsize(dst)
    repo, folder = S.BARK
    base = os.path.join(cache, repo, folder, "1K-JPG", f"{folder}_1K-JPG_")
    open(os.path.join(d, "bark_diff.jpg"), "wb").write(_jpg(open(base + "Color.jpg", "rb").read(), 512))
    open(os.path.join(d, "bark_nor.jpg"), "wb").write(_jpg(open(base + "NormalGL.jpg", "rb").read(), 512))
    # ARM = (가림, 거칠기, 금속 0). 가림 지도가 없어서 높이(Displacement)로 대신: 깊은 골일수록 어둡게
    disp = np.asarray(Image.open(base + "Displacement.jpg").convert("L").resize((512, 512), Image.LANCZOS),
                      dtype=np.float32) / 255.0
    lo, hi = np.percentile(disp, 2), np.percentile(disp, 98)
    ao = Image.fromarray((np.clip((disp - lo) / max(1e-3, hi - lo), 0, 1) * 0.6 + 0.4) .__mul__(255).astype(np.uint8))
    ro = Image.open(base + "Roughness.jpg").convert("L").resize((512, 512), Image.LANCZOS)
    arm = Image.merge("RGB", (ao, ro, Image.new("L", (512, 512), 0)))
    open(os.path.join(d, "bark_arm.jpg"), "wb").write(_jpg(arm, None))
    print(f"질감 {len(S.TEXTURES)}종 + 나무껍질 · {total / 1e6:.1f} MB")


# ------------------------------------------------------------------ 직접 만든 것

def build_procgen(_cache: str) -> None:
    os.makedirs(os.path.join(OUT, "env"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "weapons"), exist_ok=True)
    bark = {k: f"../textures/bark_{k}.jpg" for k in ("diff", "nor", "arm")}
    for i, seed in enumerate((11, 23, 37)):
        path = os.path.join(OUT, "env", f"dead_tree_{'abc'[i]}.glb")
        tris = procgen.dead_tree(path, seed, bark, height=5.5 + i * 1.2)
        print(f"마른 나무 {'abc'[i]} · {tris} 삼각형 · {os.path.getsize(path) / 1e6:.2f} MB")
    for i, seed in enumerate((51, 67, 83)):
        path = os.path.join(OUT, "env", f"dead_pine_{'abc'[i]}.glb")
        tris = procgen.dead_pine(path, seed, bark, height=8.0 + i * 1.4)
        print(f"죽은 침엽수 {'abc'[i]} · {tris} 삼각형 · {os.path.getsize(path) / 1e6:.2f} MB")
    procgen.noise_rg(os.path.join(OUT, "textures", "noise_rg.png"))
    print("잡음 무늬 noise_rg.png")
    procgen.canvas_textures(os.path.join(OUT, "textures", "canvas_diff.jpg"), os.path.join(OUT, "textures", "canvas_nor.jpg"))
    print("천막 천 canvas_diff/nor.jpg")
    path = os.path.join(OUT, "weapons", "greatsword.glb")
    tdir = os.path.join(OUT, "weapons", "textures")
    os.makedirs(tdir, exist_ok=True)
    procgen.blade_textures(os.path.join(tdir, "greatsword_blade_diff.jpg"), os.path.join(tdir, "greatsword_blade_arm.jpg"))
    tris = procgen.greatsword(path, {"blade_diff": "textures/greatsword_blade_diff.jpg",
                                     "blade_arm": "textures/greatsword_blade_arm.jpg",
                                     "iron_diff": "../characters/textures/hero_iron_diff.jpg"})
    print(f"대검 · {tris} 삼각형")


def build_ghoul_mh(cache: str) -> None:
    """룬 감염자 몸 g1.3.65 — MakeHuman CC0 실사 몸(mh_ghoul.py) + 3D 자리에서 구운 재 피부·룬 핏줄 질감(mh_skin_tex.py).
    뼈대·무게 기준은 옛 감염자 조립 결과(cache/hero/ghoul_m.glb — 없으면 옛 'ghoul' 단계를 먼저 돌린다)."""
    import mh_base
    root = os.path.join(cache, "makehuman", "data")
    mh_base.fetch(root)
    ref = os.path.join(cache, "hero", "ghoul_m.glb")
    if not os.path.exists(ref):
        build_ghoul(cache)
    here = os.path.dirname(os.path.abspath(__file__))
    tex_dir = os.path.join(OUT, "characters", "textures")
    subprocess.run([sys.executable, "-I", os.path.join(here, "mh_skin_tex.py"), "--mh", root, "--out", tex_dir], check=True)
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 감염자 몸 조립(Blender)이 필요하다")
    glb_path = os.path.join(cache, "hero", "ghoul_mh.glb")
    subprocess.run([py, "-I", os.path.join(here, "mh_ghoul.py"), "--mh", root, "--ref", ref, "--out", glb_path], check=True)
    tex = {"skin": {k: f"textures/ghoul_skin_{k}.jpg" for k in ("diff", "nor", "emit")},
           "rags": {k: f"textures/ghoul_rags_{k}.jpg" for k in ("diff", "nor")},
           "eyes": {k: f"textures/ghoul_eyes_{k}.jpg" for k in ("diff", "emit")},
           "rune": {k: f"textures/ghoul_rune_{k}.jpg" for k in ("diff", "emit")}}
    out, j, _base, tris = _pack_body(glb_path, GHOUL_MATS, tex)
    path = os.path.join(OUT, "characters", "ghoul_m.glb")
    out.write(path)
    print(f"감염자(실사 원본): 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


RAIDER_MATS = {   # 사슬 약탈단(사람 적, g1.3.66) — mh_human.py
    "raider_skin": ("skin", 0.72, 0.0, False),
    "raider_cloth": ("cloth", 0.95, 0.0, True),
    "raider_leather": ("leather", 0.55, 0.0, True),
    "raider_eyes": ("eyes", 0.3, 0.0, False),
}


def build_raider_mh(cache: str) -> None:
    """사람 적 몸 g1.3.66 — 약탈자(두건)·노예상(맨머리) 두 벌. 질감은 mh_skin_tex.py가 감염자와 같이 굽는다."""
    import mh_base
    root = os.path.join(cache, "makehuman", "data")
    mh_base.fetch(root)
    ref = os.path.join(cache, "hero", "ghoul_m.glb")
    if not os.path.exists(ref):
        build_ghoul(cache)
    here = os.path.dirname(os.path.abspath(__file__))
    tex_dir = os.path.join(OUT, "characters", "textures")
    subprocess.run([sys.executable, "-I", os.path.join(here, "mh_skin_tex.py"), "--mh", root, "--out", tex_dir], check=True)
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 사람 적 몸 조립(Blender)이 필요하다")
    tex = {"skin": {k: f"textures/raider_skin_{k}.jpg" for k in ("diff", "nor")},
           "cloth": {k: f"textures/raider_cloth_{k}.jpg" for k in ("diff", "nor")},
           "leather": {k: f"textures/raider_leather_{k}.jpg" for k in ("diff", "nor")},
           "eyes": {"diff": "textures/raider_eyes_diff.jpg"}}
    for name, extra in (("raider_mh", ["--hood"]), ("slaver_mh", [])):
        glb_path = os.path.join(cache, "hero", name + ".glb")
        subprocess.run([py, "-I", os.path.join(here, "mh_human.py"), "--mh", root, "--ref", ref, "--out", glb_path] + extra,
                       check=True)
        out, j, _base, tris = _pack_body(glb_path, RAIDER_MATS, tex)
        path = os.path.join(OUT, "characters", name + ".glb")
        out.write(path)
        print(f"{name}: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


FOE_MATS = {   # 사람 뼈대 적 새 몸(g1.3.129, mh_foes.py) — 감염자·약탈단 질감 + 쇠·나무·고대 석재·꺼진 룬·등불
    "ghoul_skin": ("g_skin", 0.75, 0.0, False),
    "ghoul_eyes": ("g_eyes", 0.4, 0.0, False),
    "ghoul_rags": ("g_rags", 0.95, 0.0, True),
    "ghoul_rune": ("g_rune", 0.3, 0.0, False),
    "raider_skin": ("skin", 0.72, 0.0, False),
    "raider_cloth": ("cloth", 0.95, 0.0, True),
    "raider_leather": ("leather", 0.55, 0.0, True),
    "raider_eyes": ("eyes", 0.3, 0.0, False),
    "foe_leather": ("leather", 0.6, 0.0, True),
    "foe_iron": ("iron", 0.5, 0.8, False),
    "foe_wood": ("wood", 0.85, 0.0, False),
    "foe_stone": ("stone", 0.8, 0.0, False),
    "foe_rune_dead": ("rune_dead", 0.9, 0.0, False),
    "foe_lamp": ("lamp", 0.3, 0.0, False),
    "foe_alloy": ("iron", 0.3, 0.9, False),        # 흰빛 합금(게임에서 밝게 칠함 — character_model._tune_creature_mats)
    "foe_glow_gk": ("rune_dead", 0.6, 0.0, False),  # 문지기 녹회빛 룬 홈(게임에서 빛을 넣음)
    "foe_lamp_cold": ("lamp", 0.3, 0.0, False),     # 꺼진 등불 수도원의 식은 푸른 불(게임에서 색·빛을 넣음)
    "foe_glow_gold": ("rune_dead", 0.6, 0.0, False),  # 고대 합금판의 금빛 회로(잠식된 수비대 — 게임에서 빛을 넣음)
    "foe_glow_drall": ("rune_dead", 0.6, 0.0, False), # 드랄 고유 색(보초 신호 연둣빛)
}
FOES = {"gatekeeper": "foe_gatekeeper", "morc": "foe_morc", "priest": "foe_priest", "xbow": "foe_xbow",
        "lamp": "foe_lamp_husk", "lampkeeper": "foe_lampkeeper", "garrison": "foe_garrison_husk",
        "garrison_archer": "foe_garrison_archer", "faceless": "foe_faceless_shield", "gatebearer": "foe_gatebearer"}


def build_foes(cache: str) -> None:
    """사람 뼈대 적 새 몸 g1.3.129(mh_foes.py): 묘역의 문지기·갱도의 감독관 모르크(보스) · 룬 사제 망자 · 석궁수.
    질감은 감염자·약탈단 것을 같이 쓰고(mh_skin_tex.py), 꺼진 룬 홈·등불 유리만 여기서 작게 칠한다."""
    import mh_base
    root = os.path.join(cache, "makehuman", "data")
    mh_base.fetch(root)
    ref = os.path.join(cache, "hero", "ghoul_m.glb")
    if not os.path.exists(ref):
        build_ghoul(cache)
    here = os.path.dirname(os.path.abspath(__file__))
    tex_dir = os.path.join(OUT, "characters", "textures")
    subprocess.run([sys.executable, "-I", os.path.join(here, "mh_skin_tex.py"), "--mh", root, "--out", tex_dir], check=True)
    rng = np.random.default_rng(3)
    n = rng.normal(0, 1, (128, 128)).cumsum(0).cumsum(1)
    n = (n - n.min()) / (np.ptp(n) + 1e-6)
    dead = (np.stack([n * 30 + 38, n * 28 + 35, n * 26 + 33], -1)).astype(np.uint8)   # 꺼진 룬 회색 #6b6760보다 어둡게(홈 속)
    open(os.path.join(tex_dir, "foe_rune_dead_diff.jpg"), "wb").write(_jpg(Image.fromarray(dead), None))
    lamp = np.full((32, 32, 3), (255, 170, 90), np.uint8)
    open(os.path.join(tex_dir, "foe_lamp_diff.jpg"), "wb").write(_jpg(Image.fromarray(lamp), None))
    open(os.path.join(tex_dir, "foe_lamp_emit.jpg"), "wb").write(_jpg(Image.fromarray(lamp), None))
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 몸 조립(Blender)이 필요하다")
    tex = {"g_skin": {k: f"textures/ghoul_skin_{k}.jpg" for k in ("diff", "nor", "emit")},
           "g_rags": {k: f"textures/ghoul_rags_{k}.jpg" for k in ("diff", "nor")},
           "g_eyes": {k: f"textures/ghoul_eyes_{k}.jpg" for k in ("diff", "emit")},
           "g_rune": {k: f"textures/ghoul_rune_{k}.jpg" for k in ("diff", "emit")},
           "skin": {k: f"textures/raider_skin_{k}.jpg" for k in ("diff", "nor")},
           "cloth": {k: f"textures/raider_cloth_{k}.jpg" for k in ("diff", "nor")},
           "leather": {k: f"textures/raider_leather_{k}.jpg" for k in ("diff", "nor")},
           "eyes": {"diff": "textures/raider_eyes_diff.jpg"},
           "iron": {k: f"textures/hero_mh_iron_{k}.jpg" for k in ("diff", "nor")},
           "wood": {k: f"textures/hero_wood_{k}.jpg" for k in ("diff", "nor")},
           "stone": {k: f"../textures/ancient_stone_{k}.jpg" for k in ("diff", "nor")},
           "rune_dead": {"diff": "textures/foe_rune_dead_diff.jpg"},
           "lamp": {k: f"textures/foe_lamp_{k}.jpg" for k in ("diff", "emit")}}
    pick = [f for f in os.environ.get("FOES_ONLY", "").split(",") if f]   # 몇 개만 다시 지을 때(예: FOES_ONLY=lamp,lampkeeper)
    for foe, name in FOES.items():
        if pick and foe not in pick:
            continue
        glb_path = os.path.join(cache, "hero", name + ".glb")
        subprocess.run([py, "-I", os.path.join(here, "mh_foes.py"), "--mh", root, "--ref", ref, "--out", glb_path, "--foe", foe],
                       check=True)
        out, j, _base, tris = _pack_body(glb_path, FOE_MATS, tex)
        path = os.path.join(OUT, "characters", name + ".glb")
        out.write(path)
        print(f"{name}: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


RUNE_MATS = {   # 룬 결정이 끄는 몸(g1.3.409, rune_husks.py) — 감염자 살갗·결정 + 야영지 사람 옷
    "ghoul_skin": ("skin", 0.75, 0.0, False),
    "ghoul_eyes": ("eyes", 0.4, 0.0, False),
    "husk_rune": ("rune", 0.6, 0.0, False),   # 게임에서 rune_husk.gdshader로 바뀐다
    "husk_coat": ("coat", 0.9, 0.0, True),
    "husk_cloth": ("cloth", 0.95, 0.0, True),
    "husk_hair": ("hair", 0.85, 0.0, True),
    "foe_leather": ("leather", 0.6, 0.0, True),
}


def build_rune(cache: str) -> None:
    """룬 결정이 끄는 몸 열하나 g1.3.409(rune_husks.py): 바탕 몸은 이미 지은 야영지 사람(camp_*.glb), 질감도 있는 것을 같이 쓴다.
    g1.3.600부터 몸·얼굴·옷은 tools/assets/foes.py가 덮어쓴다(여기서 지은 glb를 옛 몸 폴더로 넘겨 든 것과 진 것만 가져간다)."""
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 몸 조립(Blender)이 필요하다")
    here = os.path.dirname(os.path.abspath(__file__))
    chars = os.path.join(OUT, "characters")

    def pair(name: str, *kinds: str) -> dict[str, str]:
        return {k: f"textures/{name}_{k}.jpg" for k in kinds}

    tex = {"skin": pair("ghoul_skin", "diff", "nor", "emit"), "eyes": pair("ghoul_eyes", "diff", "emit"), "rune": pair("ghoul_rune", "diff"),
           "coat": pair("camp_coat", "diff", "nor"), "cloth": pair("camp_cloth", "diff", "nor"), "hair": pair("camp_hair", "diff", "nor"),
           "leather": pair("camp_leather", "diff", "nor")}
    for body in ("arm", "ash", "dart", "pick", "yoke", "stilt", "crawl", "shard", "hulk", "twin", "host"):
        glb_path = os.path.join(cache, "hero", f"foe_rune_{body}.glb")
        subprocess.run([py, "-I", os.path.join(here, "rune_husks.py"), "--chars", chars, "--body", body, "--out", glb_path], check=True)
        out, j, _base, tris = _pack_body(glb_path, RUNE_MATS, tex)
        path = os.path.join(chars, f"foe_rune_{body}.glb")
        out.write(path)
        print(f"foe_rune_{body}: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


LEVY_MATS = {   # 여섯째 징발군(g1.3.434, levy_kit.py) — [질감, 거칠기, 쇠, 양면, 곱하는 색]
    "levy_skin": ("skin", 0.7, 0.0, False, (0.86, 0.8, 0.76)),
    "levy_eyes": ("eyes", 0.3, 0.0, False, (1, 1, 1)),
    "levy_hair": ("hair", 0.8, 0.0, True, (0.4, 0.36, 0.34)),
    "levy_coat": ("coat", 0.92, 0.0, True, (0.36, 0.5, 0.74)),      # 성채의 푸른 잿빛 — 모두 같은 옷
    "levy_cloth": ("cloth", 0.95, 0.0, True, (0.3, 0.31, 0.34)),
    "levy_flag": ("cloth", 0.95, 0.0, True, (0.78, 0.6, 0.3)),       # 조장의 깃: 바랜 등불빛
    "foe_leather": ("leather", 0.62, 0.0, True, (0.62, 0.5, 0.42)),
    "foe_wood": ("wood", 0.85, 0.0, False, (0.6, 0.52, 0.46)),
    "foe_stone": ("stone", 0.8, 0.0, False, (1, 1, 1)),
    "levy_plate": ("iron", 0.42, 0.75, False, (0.86, 0.84, 0.8)),    # 손때 묻은 쇳조각
    "levy_dark": ("iron", 0.55, 0.7, False, (0.36, 0.33, 0.31)),     # 그을린 테와 못
    "levy_cold": ("rune_dead", 0.4, 0.0, False, (2.4, 2.6, 2.8)),    # 꺼진 룬
    "levy_glass": ("rune_dead", 0.08, 0.1, False, (1.6, 1.8, 1.9)),
    "levy_sap": ("lamp", 0.3, 0.0, False, (1, 1, 1)),                # 유리통에 담긴 뽑은 룬: 이 군대에서 빛나는 것은 이것뿐
    "levy_paper": ("cloth", 0.95, 0.0, True, (0.95, 0.88, 0.74)),
}


def build_levy(cache: str) -> None:
    """징발군 병사 여섯 종류 g1.3.434(levy_kit.py): 바탕 몸은 이미 지은 야영지 사람(camp_*.glb), 질감도 있는 것을 같이 쓴다."""
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 몸 조립(Blender)이 필요하다")
    here = os.path.dirname(os.path.abspath(__file__))
    chars = os.path.join(OUT, "characters")

    def pair(name: str, *kinds: str, at: str = "textures/") -> dict[str, str]:
        return {k: f"{at}{name}_{k}.jpg" for k in kinds}

    tex = {"skin": pair("camp_skin_m", "diff", "nor"), "eyes": pair("raider_eyes", "diff"), "coat": pair("camp_coat", "diff", "nor"),
           "cloth": pair("camp_cloth", "diff", "nor"), "hair": pair("camp_hair", "diff", "nor"), "leather": pair("camp_leather", "diff", "nor"),
           "iron": pair("hero_mh_iron", "diff", "nor"), "wood": pair("hero_wood", "diff", "nor"), "stone": pair("ancient_stone", "diff", "nor", at="../textures/"),
           "rune_dead": pair("foe_rune_dead", "diff"), "lamp": pair("foe_lamp", "diff", "emit")}
    for kind in ("shield", "bow", "catch", "draw", "chief", "clerk"):
        glb_path = os.path.join(cache, "hero", f"foe_levy_{kind}.glb")
        subprocess.run([py, "-I", os.path.join(here, "levy_kit.py"), "--chars", chars, "--kind", kind, "--out", glb_path], check=True)
        out, j, _base, tris = _pack_body(glb_path, {k: v[:4] for k, v in LEVY_MATS.items()}, tex)
        for m in out.j["materials"]:
            m["pbrMetallicRoughness"]["baseColorFactor"] = [min(1.0, c) for c in LEVY_MATS[m["name"]][4]] + [1]
        path = os.path.join(chars, f"foe_levy_{kind}.glb")
        out.write(path)
        print(f"foe_levy_{kind}: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


CAMP_MATS = {   # 야영지 사람(g1.3.68) — mh_human.py --kind camp_m·camp_f. 이름은 게임의 사람별 색 곱하기(tint_cloth·tint_look)에 맞춤
    "hero_skin": ("skin", 0.7, 0.0, False),
    "npc_cloth_mh": ("cloth", 0.95, 0.0, True),
    "camp_leather": ("leather", 0.55, 0.0, True),
    "camp_eyes": ("eyes", 0.3, 0.0, False),
    "hero_hair": ("hair", 0.75, 0.0, True),
    "camp_coat": ("coat", 0.85, 0.0, True),
}
# 야영지 사람 몸 갈래(g1.3.87 컨셉 대조표 6줄 — 예전 세 벌은 모두 타이츠 '쫄쫄이'): (파일 이름, mh_human.py 인자, 살갗 질감)
CAMP_BODIES = (
    ("camp_m", ["--kind", "camp_m"], "camp_skin_m"),                                     # 짧은 머리·가죽 조끼(광부·앉은 사람)
    ("camp_m_hood", ["--kind", "camp_m", "--hood"], "camp_skin_m"),                      # 두건·어깨 천(불가에 앉은 사람)
    ("camp_f", ["--kind", "camp_f"], "camp_skin_f"),                                     # 머릿수건·긴 치마
    ("camp_m_coat", ["--kind", "camp_m", "--coat"], "camp_skin_m"),                      # 방랑자 긴 외투(시안 i05b)
    ("camp_f_coat", ["--kind", "camp_f", "--coat"], "camp_skin_f"),                      # 방랑자 긴 외투(시안 i04b)
    ("camp_m_hood_coat", ["--kind", "camp_m", "--hood", "--coat"], "camp_skin_m"),       # 두건 + 외투(발굴꾼)
    ("camp_smith", ["--kind", "camp_m", "--apron"], "camp_skin_m"),                      # 가죽 앞치마(대장장이 두르간)
    ("camp_merchant", ["--kind", "camp_m", "--hood", "--robe", "--deep"], "camp_skin_m"),  # 깊은 두건·긴 옷(가면 행상인, 시안 j03)
    ("camp_elder", ["--kind", "elder_f"], "camp_skin_old"),                              # 늙은 여자·긴 옷(횃불지기 세라, 시안 j01)
)


def build_camp_mh(cache: str) -> None:
    """야영지 사람 몸 g1.3.68 → g1.3.87 아홉 벌(CAMP_BODIES) — MakeHuman CC0 몸. 사람마다 옷·살갗·머리 색은 지도 데이터의
    tint·look으로 곱한다(옷 질감은 물들이지 않은 밝은 모직). 질감은 mh_skin_tex.py camp_gear가 굽는다."""
    import mh_base
    root = os.path.join(cache, "makehuman", "data")
    mh_base.fetch(root)
    ref = os.path.join(cache, "hero", "ghoul_m.glb")
    if not os.path.exists(ref):
        build_ghoul(cache)
    here = os.path.dirname(os.path.abspath(__file__))
    tex_dir = os.path.join(OUT, "characters", "textures")
    subprocess.run([sys.executable, "-I", os.path.join(here, "mh_skin_tex.py"), "--mh", root, "--out", tex_dir], check=True)
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 야영지 사람 몸 조립(Blender)이 필요하다")
    common = {"cloth": {k: f"textures/camp_cloth_{k}.jpg" for k in ("diff", "nor")},
              "leather": {k: f"textures/camp_leather_{k}.jpg" for k in ("diff", "nor")},
              "eyes": {"diff": "textures/raider_eyes_diff.jpg"},
              "hair": {k: f"textures/camp_hair_{k}.jpg" for k in ("diff", "nor")},
              "coat": {k: f"textures/camp_coat_{k}.jpg" for k in ("diff", "nor")}}
    for name, args, skin in CAMP_BODIES:
        glb_path = os.path.join(cache, "hero", name + ".glb")
        subprocess.run([py, "-I", os.path.join(here, "mh_human.py"), "--mh", root, "--ref", ref, "--out", glb_path] + args,
                       check=True)
        tex = dict(common)
        tex["skin"] = {k: f"textures/{skin}_{k}.jpg" for k in ("diff", "nor")}
        out, j, _base, tris = _pack_body(glb_path, CAMP_MATS, tex)
        path = os.path.join(OUT, "characters", name + ".glb")
        out.write(path)
        print(f"{name}: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


# 주인공 광전사 실사 몸(g1.3.88, 컨셉 대조표 6줄 · 시안 full_warrior_m) — hero_mh.py가 붙이는 재질 이름 → (질감 묶음, 거칠기, 금속, 양면)
HERO_MH_MATS = {
    "hero_mh_skin": ("skin", 0.7, 0.0, False),
    "hero_mh_eyes": ("eyes", 0.3, 0.0, False),
    "hero_mh_hair": ("hair", 0.75, 0.0, True),
    "hero_tunic": ("tunic", 0.95, 0.0, True),
    "hero_trousers": ("trousers", 0.95, 0.0, True),
    "hero_leather": ("leather", 0.6, 0.0, True),
    "hero_strap": ("strap", 0.55, 0.0, True),
    "hero_cowl": ("cowl", 0.95, 0.0, True),
    "hero_cloak": ("cloak", 0.95, 0.0, True),
    "hero_iron": ("iron", 0.62, 0.75, False),   # 2판: 0.45·0.85는 불빛 아래 반짝이는 공(크롬)처럼 — 시안은 무딘 짙은 쇠
}


def build_hero_mh(cache: str) -> None:
    """주인공 몸(g1.3.88): MakeHuman CC0 실사 몸 + 방랑자 차림(hero_mh.py). 동작은 hero_m.glb 묶음을 게임이 붙인다
    (같은 뼈대) — 이 파일엔 몸·옷·망토 뼈만. 질감은 mh_skin_tex.py --only hero, 망토·쇠는 예전 주인공 질감을 같이 쓴다."""
    import mh_base
    root = os.path.join(cache, "makehuman", "data")
    mh_base.fetch(root)
    ref = os.path.join(cache, "hero", "ghoul_m.glb")
    if not os.path.exists(ref):
        build_ghoul(cache)
    here = os.path.dirname(os.path.abspath(__file__))
    tex_dir = os.path.join(OUT, "characters", "textures")
    subprocess.run([sys.executable, "-I", os.path.join(here, "mh_skin_tex.py"), "--mh", root, "--out", tex_dir, "--only", "hero"],
                   check=True)
    py = os.environ.get("BPY_PYTHON", "")
    if not py:
        raise SystemExit("BPY_PYTHON 없음: 주인공 몸 조립(Blender)이 필요하다")
    glb_path = os.path.join(cache, "hero", "hero_mh.glb")
    subprocess.run([py, "-I", os.path.join(here, "hero_mh.py"), "--mh", root, "--ref", ref, "--out", glb_path], check=True)
    pair = lambda n: {k: f"textures/{n}_{k}.jpg" for k in ("diff", "nor")}   # noqa: E731
    tex = {"skin": pair("hero_mh_skin"), "eyes": {"diff": "textures/hero_mh_eyes_diff.jpg"}, "hair": pair("hero_mh_hair"),
           "tunic": pair("hero_tunic"), "trousers": pair("hero_trousers"), "leather": pair("hero_leather"),
           "strap": pair("camp_leather"), "cowl": pair("hero_cowl"), "cloak": pair("hero_cloak"),
           "iron": pair("hero_mh_iron")}
    out, j, _base, tris = _pack_body(glb_path, HERO_MH_MATS, tex)
    path = os.path.join(OUT, "characters", "hero_mh.glb")
    out.write(path)
    print(f"hero_mh: 삼각형 {tris} · 재질 {len(j['materials'])} · {os.path.getsize(path) / 1e6:.1f} MB")


STEPS = {"hero": build_hero, "hero_mh": build_hero_mh, "ghoul": build_ghoul, "ghoul_mh": build_ghoul_mh, "raider_mh": build_raider_mh, "foes": build_foes, "rune": build_rune, "levy": build_levy, "camp_mh": build_camp_mh, "npc": build_npc, "ruins": build_ruins, "models": build_models, "textures": build_textures, "procgen": build_procgen}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["fetch", "build"])
    ap.add_argument("--cache", default="/tmp/ar-src")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    if a.cmd == "fetch":
        fetch(a.cache)
        return
    only = [s for s in a.only.split(",") if s] or list(STEPS)
    for k in only:
        STEPS[k](a.cache)
    if "textures" in only or "models" in only:
        # g1.3.81: 질감·모델 질감이 바뀌면 바탕색 통계도 다시(EnvKit이 재질 바탕색 목표를 이 값으로 맞춘다)
        subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "albedo_stats.py")], check=True)


if __name__ == "__main__":
    main()
