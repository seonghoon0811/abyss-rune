#!/usr/bin/env python3
"""배경 모델의 받기 크기를 줄인다(받기 파일 한도 500MiB). 모양은 그대로다.

1. 다른 면에 파묻혀 어디서도 안 보이는 면을 뺀다(벽돌 뒤쪽, 기둥 속). 면마다 점 열 개에서 앞뒤로 빛줄기를 쏘아
   하나도 밖으로 못 나가면 안 보이는 면이다. 뒤집힌 면이 섞인 옛 모델이 있어 앞쪽만 보면 안 된다(고대 탑 반쪽이 사라졌다). 비치는 재질은 가리는 것으로 치지 않는다. 땅에 닿는 바닥 면도 빠진다.
2. 정점 값을 눈에 안 띄는 눈금(자리 4mm, 작은 것은 크기의 1/400 · 무늬 자리 1/1000)에 맞춘다 → 같은 값이 많아져 잘 눌린다.
3. 한 지도에 몇 번 안 서는 모델(FEW 이하)은 그림자용 모양을 따로 두지 않는다. 자주 되풀이되는 것은 그리는 값이 커지니 그대로 둔다.

  python3 tools/assets/slim_models.py <모델 이름 앞말 ...>     # 예: gl_ hm_ lw_   (game/에서)
여러 번 돌려도 결과가 같다. 돌린 뒤에는 가져오기(--import)를 다시 한다."""
import collections
import glob
import json
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

ENV = "assets/env/"
FEW = 12
WHOLE = ("gl_hut", "os_rosterbed", "cg_reason", "os_counterweight", "hd_row_a", "hd_row_b", "rt_ring_gate")   # 좁은 틈으로 속이 들여다보여 면을 빼면 티가 난다
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
KIND = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
SEE_THROUGH = ("glass", "water", "pool", "crystal", "ice", "window", "leaf", "grass")
SPOTS = np.array([[1, 1, 1], [8, 1, 1], [1, 8, 1], [1, 1, 8], [4, 4, 1], [4, 1, 4], [1, 4, 4],
                  [18, 1, 1], [1, 18, 1], [1, 1, 18]], float)
SPOTS /= SPOTS.sum(1, keepdims=True)


def rays():
    """둥글게 고른 방향 48개. 위쪽부터(밖으로 빨리 나간다)."""
    k = np.arange(48) + 0.5
    up, turn = np.arccos(1 - k / 24), np.pi * (1 + 5 ** 0.5) * k
    d = np.stack([np.cos(turn) * np.sin(up), np.cos(up), np.sin(turn) * np.sin(up)], 1)
    return d[np.argsort(-d[:, 1])]


def read(path):
    with open(path, "rb") as f:
        b = f.read()
    size = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + size]), b[28 + size:]


def values(j, buf, idx):
    a = j["accessors"][idx]
    view = j["bufferViews"][a["bufferView"]]
    at, n = view.get("byteOffset", 0) + a.get("byteOffset", 0), WIDTH[a["type"]]
    return np.frombuffer(buf, KIND[a["componentType"]], a["count"] * n, at).reshape(-1, n)


def seen(points, faces, solid):
    """밖에서 보이는 면(참거짓)."""
    import bpy  # noqa: F401  mathutils는 bpy가 싣는다
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    tri = points[faces]
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    size = np.linalg.norm(normal, axis=1)
    normal /= np.maximum(size, 1e-12)[:, None]
    tree = BVHTree.FromPolygons(points.tolist(), faces[solid].tolist(), epsilon=0.0)
    floor, ways = points[:, 1].min(), rays()
    out = np.zeros(len(faces), bool)
    for i in np.nonzero(size > 1e-9)[0]:
        for n in (normal[i], -normal[i]):
            mine = [Vector(d) for d in ways[(ways @ n) > 0.05]]
            for spot in SPOTS @ tri[i]:
                at = Vector(spot + n * 0.002)
                out[i] = any((d.y >= 0 or at.y - floor + d.y * 3 > 0) and tree.ray_cast(at, d)[0] is None for d in mine)
                if out[i]:
                    break
            if out[i]:
                break
    return out


def hollow(path):
    """안 보이는 면을 빼고 다시 쓴다. 뺀 면 수를 돌려준다."""
    if os.path.basename(path)[:-4] in WHOLE:
        return 0
    j, buf = read(path)
    if any(k in j for k in ("images", "skins", "animations")) or len(j["nodes"]) != 1:
        return 0
    prims = [p for m in j["meshes"] for p in m["primitives"]]
    points, faces, solid, base = [], [], [], 0
    for p in prims:
        v = values(j, buf, p["attributes"]["POSITION"])
        f = values(j, buf, p["indices"]).reshape(-1, 3).astype(np.int64)
        name = j["materials"][p["material"]].get("name", "") if "material" in p else ""
        points.append(v.astype(np.float64))
        faces.append(f + base)
        solid.append(np.full(len(f), not any(w in name for w in SEE_THROUGH)))
        base += len(v)
    keep = seen(np.concatenate(points), np.concatenate(faces), np.concatenate(solid))
    if keep.all() or not keep.any():
        return 0
    accessors, views, out, at = [], [], bytearray(), 0

    def put(x, old, target):
        x = np.ascontiguousarray(x)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": x.nbytes, "target": target})
        a = {"bufferView": len(views) - 1, "componentType": old["componentType"], "count": len(x), "type": old["type"]}
        if old.get("normalized"):   # 빠뜨리면 정수로 적힌 꼭짓점 색(구석 그늘)이 게임에서 모두 흰색이 된다
            a["normalized"] = True
        if "min" in old and old["type"] == "VEC3":
            a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
        accessors.append(a)
        out.extend(x.tobytes())
        out.extend(bytes(-len(out) % 4))
        return len(accessors) - 1

    old = j["accessors"]
    for mesh in j["meshes"]:
        left = []
        for p in mesh["primitives"]:
            f = values(j, buf, p["indices"]).reshape(-1, 3)
            mine = f[keep[at:at + len(f)]]
            at += len(f)
            if len(mine) == 0:
                continue
            used, again = np.unique(mine, return_inverse=True)
            p["attributes"] = {k: put(values(j, buf, i)[used], old[i], 34962) for k, i in p["attributes"].items()}
            p["indices"] = put(again.reshape(-1, 1).astype(KIND[old[p["indices"]]["componentType"]]), old[p["indices"]], 34963)
            left.append(p)
        mesh["primitives"] = left
    j["accessors"], j["bufferViews"], j["buffers"] = accessors, views, [{"byteLength": len(out)}]
    write(path, j, out)
    return int((~keep).sum())


def write(path, j, buf):
    head = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
    head += b" " * (-len(head) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(buf)))
        f.write(struct.pack("<I4s", len(head), b"JSON") + head)
        f.write(struct.pack("<I4s", len(buf), b"BIN\0") + buf)


def snap(path):
    """glb 하나의 정점 값을 눈금에 맞춘다."""
    j, buf = read(path)
    buf = bytearray(buf)
    done = set()
    for mesh in j.get("meshes", []):
        for prim in mesh["primitives"]:
            for key, idx in prim["attributes"].items():
                a = j["accessors"][idx]
                view = j["bufferViews"][a["bufferView"]]
                if idx in done or a["componentType"] != 5126 or "byteStride" in view:
                    continue
                done.add(idx)
                at = view.get("byteOffset", 0) + a.get("byteOffset", 0)
                n = WIDTH[a["type"]]
                x = np.frombuffer(buf, np.float32, a["count"] * n, at).reshape(-1, n).astype(np.float64)
                if key == "POSITION":
                    low = x.min(0)
                    span = np.maximum(np.ptp(x, axis=0), 1e-6)
                    grid = min(0.004, span.max() / 400)
                    steps = np.maximum(np.ceil(span / grid - 1e-3), 1)
                    x = (low + np.round((x - low) / span * steps) / steps * span).astype(np.float32)
                    a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()
                elif key.startswith("TEXCOORD"):
                    x = np.round(x * 1000) / 1000
                elif key in ("NORMAL", "TANGENT"):
                    fine = 64 if key == "NORMAL" else 16
                    x = np.round(x * fine) / fine
                    x[:, :3] /= np.maximum(np.linalg.norm(x[:, :3], axis=1, keepdims=True), 1e-6)
                buf[at:at + a["count"] * n * 4] = x.astype(np.float32).tobytes()
    write(path, j, buf)


def most_in_one_map():
    """모델마다 한 지도에 가장 많이 선 수."""
    most = collections.Counter()
    for path in glob.glob("data/maps/*.json"):
        with open(path) as f:
            here = collections.Counter(p["m"] for p in json.load(f).get("props", []) if "m" in p)
        for name, n in here.items():
            most[name] = max(most[name], n)
    return most


def main():
    heads = tuple(sys.argv[1:])
    if not heads:
        sys.exit(__doc__)
    models = [p for p in sorted(glob.glob(ENV + "*.glb")) if os.path.basename(p).startswith(heads)]
    with ProcessPoolExecutor(4) as pool:
        gone = sum(pool.map(hollow, models, chunksize=4))
        list(pool.map(snap, models, chunksize=8))
    most = most_in_one_map()
    off = 0
    for path in models:
        name = os.path.basename(path)[:-4]
        few = 0 < most[name] <= FEW
        off += few
        with open(path + ".import") as f:
            text = f.read()
        want = "meshes/create_shadow_meshes=" + ("false" if few else "true")
        text = text.replace("meshes/create_shadow_meshes=true", want).replace("meshes/create_shadow_meshes=false", want)
        with open(path + ".import", "w") as f:
            f.write(text)
    print("모델 %d개, 안 보여서 뺀 면 %d개, 그림자용 모양을 뺀 것 %d개" % (len(models), gone, off))


if __name__ == "__main__":
    main()
