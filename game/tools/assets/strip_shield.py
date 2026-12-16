"""주인공 몸(hero_m.glb)에서 등에 멘 방패를 떼어 낸다(g1.3.53, 성훈 님 12-16 「대검 쓰는 캐릭터에 방패는 안 쓰는데 왜 있나 — 빼자」).

hero_assemble.py가 방패(나무판 hero_wood + 쇠 테두리·문장 hero_iron)를 몸과 한 덩어리로 합쳐 구웠다.
다시 조립하지 않고(원본 몸 자료·동작 45개 다시 옮기기를 피함) glb 안에서 바로 고친다:
  ① hero_wood 조각(방패 나무판만 씀)을 통째로 뺀다.
  ② hero_iron 조각에서 '나무판을 둘러싼 상자 안에 다 들어가는 쇠 덩어리'(테두리·문장·리벳)만 삼각형 목록에서 뺀다.
     흉갑·견갑 같은 다른 쇠 조각은 그대로(덩어리 = 위치가 같은 꼭짓점을 이어 붙인 연결 성분).
꼭짓점·뼈 무게·동작은 건드리지 않는다(쓰지 않는 꼭짓점이 남을 뿐). 같은 파일에 두 번 돌려도 결과가 같다.

  /tmp/uienv/bin/python -I game/tools/assets/strip_shield.py game/assets/characters/hero_m.glb
"""
from __future__ import annotations

import json
import struct
import sys

import numpy as np

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read_acc(j: dict, bin_: bytes, i: int) -> np.ndarray:
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    dt = np.dtype(COMP[a["componentType"]])
    n = NCOMP[a["type"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", dt.itemsize * n)
    if stride == dt.itemsize * n:
        arr = np.frombuffer(bin_, dt, a["count"] * n, off).reshape(a["count"], n)
    else:
        raw = np.frombuffer(bin_, np.uint8, stride * (a["count"] - 1) + dt.itemsize * n, off)
        arr = np.stack([np.frombuffer(raw[k * stride:k * stride + dt.itemsize * n].tobytes(), dt) for k in range(a["count"])])
    return arr


def islands(tris: np.ndarray, pos: np.ndarray) -> np.ndarray:
    """삼각형마다 덩어리 번호(같은 자리 꼭짓점은 하나로 보고 이은 연결 성분)."""
    key = np.round(pos * 2000).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    parent = np.arange(weld.max() + 1)

    def find(x: int) -> int:
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    for t in tris:
        a, b, c = (find(int(weld[v])) for v in t)
        parent[b] = a
        parent[find(c)] = a
    return np.array([find(int(weld[t[0]])) for t in tris])


def main(path: str) -> None:
    data = open(path, "rb").read()
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    bin_off = 20 + jl
    bl = struct.unpack("<I", data[bin_off:bin_off + 4])[0]
    bin_ = bytearray(data[bin_off + 8:bin_off + 8 + bl])
    mats = [m["name"] for m in j["materials"]]
    mesh = j["meshes"][0]
    prims = mesh["primitives"]
    wood = [p for p in prims if mats[p["material"]] == "hero_wood"]
    iron = [p for p in prims if mats[p["material"]] == "hero_iron"]
    if not wood:
        print("방패 나무판이 이미 없다 — 그대로 둠")
        return
    wpos = read_acc(j, bytes(bin_), wood[0]["attributes"]["POSITION"])
    lo = wpos.min(0) - 0.06     # 쇠 테두리는 나무판 밖으로 3cm 남짓 나온다
    hi = wpos.max(0) + 0.06
    print("방패 상자", lo.round(3), hi.round(3))
    for p in iron:
        pos = read_acc(j, bytes(bin_), p["attributes"]["POSITION"])
        idx = read_acc(j, bytes(bin_), p["indices"]).reshape(-1, 3)
        isl = islands(idx, pos)
        drop = np.zeros(len(idx), bool)
        for k in np.unique(isl):
            sel = isl == k
            vs = pos[np.unique(idx[sel])]
            if np.all(vs >= lo) and np.all(vs <= hi):
                drop |= sel
        keep = idx[~drop].astype(np.uint32).reshape(-1)
        print(f"쇠 조각: 삼각형 {len(idx)} → {len(idx) - int(drop.sum())} (방패 쇠 {int(drop.sum())} 뺌)")
        while len(bin_) % 4:
            bin_.append(0)
        start = len(bin_)
        bin_ += keep.tobytes()
        j["bufferViews"].append({"buffer": 0, "byteOffset": start, "byteLength": keep.nbytes, "target": 34963})
        j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125, "count": int(keep.size),
                               "type": "SCALAR"})
        p["indices"] = len(j["accessors"]) - 1
    mesh["primitives"] = [p for p in prims if mats[p["material"]] != "hero_wood"]
    while len(bin_) % 4:
        bin_.append(0)
    j["buffers"][0]["byteLength"] = len(bin_)
    js = json.dumps(j, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js
    out += struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_)
    open(path, "wb").write(out)
    print("씀", path, len(out))


if __name__ == "__main__":
    main(sys.argv[1])
