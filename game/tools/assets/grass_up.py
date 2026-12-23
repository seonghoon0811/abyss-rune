#!/usr/bin/env python3
"""풀 포기의 법선을 땅 쪽(위)으로 눕힌다. 선 잎은 위에서 오는 달빛·등불을 옆으로 받아 밝은 땅 위에 까만 그림자처럼 떴다(g1.3.531).
잎마다 결은 조금 남긴다. 다시 돌려도 결과가 거의 같다.  python3 game/tools/assets/grass_up.py"""
import json
import pathlib
import struct

UP = 0.85   # 1 = 땅과 똑같이 받음
ENV = pathlib.Path(__file__).resolve().parents[2] / "assets/env"

for name in ("grass_tuft", "grass_short"):
    p = ENV / f"{name}.glb"
    b = bytearray(p.read_bytes())
    n = struct.unpack("<I", b[12:16])[0]
    d = json.loads(b[20:20 + n])
    base = 20 + n + 8
    for m in d["meshes"]:
        for pr in m["primitives"]:
            a = d["accessors"][pr["attributes"]["NORMAL"]]
            v = d["bufferViews"][a["bufferView"]]
            off = base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
            st = v.get("byteStride", 12)
            for i in range(a["count"]):
                x, y, z = struct.unpack_from("<3f", b, off + i * st)
                x, y, z = x * (1 - UP), y * (1 - UP) + UP, z * (1 - UP)
                k = (x * x + y * y + z * z) ** 0.5
                struct.pack_into("<3f", b, off + i * st, x / k, y / k, z / k)
            print(name, a["count"])
    p.write_bytes(b)
