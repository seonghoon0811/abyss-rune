#!/usr/bin/env python3
"""펼친 자리(UV)가 없는 몸에 상자 투영 UV를 입힌다(g1.3.930).

    python3 tools/assets/glb_uv.py assets/characters/creatures/puff_lamp.glb …

자리가 없으면 거죽·살 셰이더가 무늬의 한 점만 읽어, 결 하나 없는 찰흙으로 보인다. 면마다 가장 크게 향한 축으로
펼치고(1 = 1/k m), 축이 갈리는 모서리의 꼭짓점만 나눈다. 이미 자리가 있는 조각은 건드리지 않는다.
새로 짓는 몸은 creature_kit._export가 같은 일을 한다. 다시 돌려도 결과가 같다.
"""
import json
import struct
import sys

import numpy as np

K = 1.5
TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def _read(doc: dict, blob: bytes, i: int) -> np.ndarray:
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    dt, w = np.dtype(TYPES[a["componentType"]]), WIDTH[a["type"]]
    step = v.get("byteStride", dt.itemsize * w)
    at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.ndarray((a["count"], w), dt, blob, at, (step, dt.itemsize)).copy()


def _write(doc: dict, blob: bytearray, data: np.ndarray, like: dict, target: int) -> int:
    blob.extend(bytes(-len(blob) % 4))
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
    blob.extend(data.tobytes())
    a = {k: v for k, v in like.items() if k in ("componentType", "type", "normalized")}
    a.update(bufferView=len(doc["bufferViews"]) - 1, count=len(data))
    if "min" in like and like["type"] == "VEC3":
        a.update(min=data.min(0).tolist(), max=data.max(0).tolist())
    doc["accessors"].append(a)
    return len(doc["accessors"]) - 1


def add(path: str) -> int:
    raw = open(path, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20:20 + size])
    blob = bytearray(raw[28 + size:])
    done = 0
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            at = prim["attributes"]
            if "TEXCOORD_0" in at or "NORMAL" not in at:
                continue
            frozen = bytes(blob)
            tri = _read(doc, frozen, prim["indices"]).reshape(-1, 3).astype(np.int64)
            pos = _read(doc, frozen, at["POSITION"])
            face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
            axis = np.repeat(np.abs(face).argmax(1), 3)
            key, back = np.unique(tri.ravel() * 3 + axis, return_inverse=True)
            old, ax = key // 3, key % 3
            p = pos[old]
            uv = np.where((ax == 0)[:, None], p[:, [2, 1]], np.where((ax == 1)[:, None], p[:, [0, 2]], p[:, [0, 1]])) * K
            for name, i in list(at.items()):
                at[name] = _write(doc, blob, _read(doc, frozen, i)[old], doc["accessors"][i], 34962)
            at["TEXCOORD_0"] = _write(doc, blob, uv.astype(np.float32), {"componentType": 5126, "type": "VEC2"}, 34962)
            prim["indices"] = _write(doc, blob, back.astype(np.uint32).reshape(-1, 1), {"componentType": 5125, "type": "SCALAR"}, 34963)
            done += 1
    if done:
        blob.extend(bytes(-len(blob) % 4))
        doc["buffers"][0]["byteLength"] = len(blob)
        text = json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
            f.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    return done


if __name__ == "__main__":
    for name in sys.argv[1:]:
        print(name, "펼친 조각", add(name))
