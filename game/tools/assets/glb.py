"""작은 glTF 2.0 읽기·쓰기 도우미 (자료 굽기 전용, 게임에는 안 들어감).

- GltfIn: .gltf(+.bin·그림 파일) 또는 .glb를 읽고 accessor를 numpy 배열로 돌려준다.
- GlbOut: 배열·그림을 모아 .glb 한 파일로 쓴다.
"""
from __future__ import annotations

import json
import os
import struct

import numpy as np

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COMP_ID = {np.dtype(v).str: k for k, v in COMP.items()}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
TYPE_OF = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4", 16: "MAT4"}
ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER = 34962, 34963


class GltfIn:
    def __init__(self, path: str):
        self.path = path
        self.dir = os.path.dirname(path)
        raw = open(path, "rb").read()
        self.bin = b""
        if raw[:4] == b"glTF":
            n = struct.unpack("<I", raw[12:16])[0]
            self.j = json.loads(raw[20:20 + n])
            off = 20 + n
            if off < len(raw):
                bl = struct.unpack("<I", raw[off:off + 4])[0]
                self.bin = raw[off + 8:off + 8 + bl]
        else:
            self.j = json.loads(raw)
            buf = self.j["buffers"][0]
            self.bin = open(os.path.join(self.dir, buf["uri"]), "rb").read()

    def view_bytes(self, vi: int) -> bytes:
        v = self.j["bufferViews"][vi]
        o = v.get("byteOffset", 0)
        return self.bin[o:o + v["byteLength"]]

    def accessor(self, ai: int) -> np.ndarray:
        a = self.j["accessors"][ai]
        dt = np.dtype(COMP[a["componentType"]])
        nc = NCOMP[a["type"]]
        v = self.j["bufferViews"][a["bufferView"]]
        stride = v.get("byteStride", 0) or dt.itemsize * nc
        base = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        cnt = a["count"]
        if stride == dt.itemsize * nc:
            arr = np.frombuffer(self.bin, dtype=dt, count=cnt * nc, offset=base).reshape(cnt, nc)
        else:
            rows = [np.frombuffer(self.bin, dtype=dt, count=nc, offset=base + i * stride) for i in range(cnt)]
            arr = np.stack(rows)
        return arr.copy() if nc > 1 else arr.reshape(cnt).copy()

    def image_bytes(self, ii: int) -> bytes:
        im = self.j["images"][ii]
        if "uri" in im:
            return open(os.path.join(self.dir, im["uri"]), "rb").read()
        return self.view_bytes(im["bufferView"])


class GlbOut:
    def __init__(self):
        self.j: dict = {"asset": {"version": "2.0", "generator": "abyss-rune tools/assets"},
                        "buffers": [], "bufferViews": [], "accessors": []}
        self.blob = bytearray()

    def _align(self):
        while len(self.blob) % 4:
            self.blob.append(0)

    def view(self, data: bytes, target: int | None = None) -> int:
        self._align()
        v = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.blob += data
        self.j["bufferViews"].append(v)
        return len(self.j["bufferViews"]) - 1

    def accessor(self, arr: np.ndarray, target: int | None = None, minmax: bool = False,
                 normalized: bool = False) -> int:
        arr = np.ascontiguousarray(arr)
        nc = 1 if arr.ndim == 1 else arr.shape[1]
        a = {"bufferView": self.view(arr.tobytes(), target), "componentType": COMP_ID[arr.dtype.str],
             "count": int(arr.shape[0]), "type": TYPE_OF[nc]}
        if normalized:
            a["normalized"] = True
        if minmax:
            m2 = arr.reshape(arr.shape[0], nc)
            a["min"] = [float(x) for x in m2.min(axis=0)]
            a["max"] = [float(x) for x in m2.max(axis=0)]
        self.j["accessors"].append(a)
        return len(self.j["accessors"]) - 1

    def image(self, data: bytes | None, name: str, mime: str = "image/jpeg", uri: str | None = None) -> int:
        """그림을 넣고 texture 번호를 돌려준다. uri를 주면 파일 안에 넣지 않고 옆 파일을 가리킨다
        (Godot가 그 jpg를 따로 가져와 압축·밉맵을 만든다 → 같은 그림을 여러 모델이 같이 쓴다)."""
        im = {"uri": uri, "name": name} if uri else {"bufferView": self.view(data), "mimeType": mime, "name": name}
        self.j.setdefault("images", []).append(im)
        self.j.setdefault("samplers", [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}])
        self.j.setdefault("textures", []).append({"sampler": 0, "source": len(self.j["images"]) - 1})
        return len(self.j["textures"]) - 1

    def add(self, key: str, obj: dict) -> int:
        self.j.setdefault(key, []).append(obj)
        return len(self.j[key]) - 1

    def write(self, path: str):
        self._align()
        self.j["buffers"] = [{"byteLength": len(self.blob)}]
        js = json.dumps(self.j, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        js += b" " * ((4 - len(js) % 4) % 4)
        total = 12 + 8 + len(js) + 8 + len(self.blob)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total))
            f.write(struct.pack("<II", len(js), 0x4E4F534A))
            f.write(js)
            f.write(struct.pack("<II", len(self.blob), 0x004E4942))
            f.write(self.blob)
