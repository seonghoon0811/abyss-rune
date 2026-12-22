"""드랄 몸(foe_gatebearer.glb)에서 문짝을 따로 떼어 낸다(g1.3.231, 기획서 18 · 6.3 「세워 둔 문짝」).

왼손 뼈(hand_l)에만 붙은 돌·합금·신호 빛 삼각형 = 문짝. 같은 뼈대를 쓰는 둘째 메시 마디 「Drall_Gate」로 옮긴다
→ 셋째 단계에서 그 마디만 끄면 팔에서 문짝이 사라진다. 같은 모양을 세워 놓은 모델 env/bw_leaf.glb도 만든다(문짝 긴 변 = 위, 바깥면 = 앞 +z,
크기 = 게임 안 드랄의 문짝(몸 배율 2.2)). 두 번 돌려도 결과가 같다(이미 뗐으면 그대로 둠).

  python3 -I game/tools/assets/split_gate.py game/assets/characters/foe_gatebearer.glb game/assets/env/bw_leaf.glb
"""
from __future__ import annotations

import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb
from strip_shield import read_acc

DOOR = {"foe_stone": "abbey_black", "foe_alloy": "abbey_alloy", "foe_glow_drall": "relay_glow"}
SCALE = 2.2


def main(path: str, leaf: str) -> None:
    data = open(path, "rb").read()
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    off = 20 + jl
    bin_ = bytearray(data[off + 8:off + 8 + struct.unpack("<I", data[off:off + 4])[0]])
    if any(n.get("name") == "Drall_Gate" for n in j["nodes"]):
        print("이미 떼어 냈다 — 그대로 둠")
        return
    body = next(i for i, n in enumerate(j["nodes"]) if "mesh" in n and "skin" in n)
    joints = [j["nodes"][k]["name"] for k in j["skins"][j["nodes"][body]["skin"]]["joints"]]
    hand = joints.index("hand_l")
    raw = bytes(bin_)

    def add_indices(ix: np.ndarray) -> int:
        while len(bin_) % 4:
            bin_.append(0)
        start = len(bin_)
        b = ix.astype(np.uint32).reshape(-1).tobytes()
        bin_.extend(b)
        j["bufferViews"].append({"buffer": 0, "byteOffset": start, "byteLength": len(b), "target": 34963})
        j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125, "count": int(ix.size), "type": "SCALAR"})
        return len(j["accessors"]) - 1

    gate, parts = [], []
    for p in j["meshes"][j["nodes"][body]["mesh"]]["primitives"]:
        name = j["materials"][p["material"]]["name"]
        if name not in DOOR:
            continue
        a = p["attributes"]
        w = read_acc(j, raw, a["WEIGHTS_0"]).astype(float)
        w /= w.sum(1, keepdims=True)
        on = ((read_acc(j, raw, a["JOINTS_0"]) == hand) * w).sum(1) > 0.99
        ix = read_acc(j, raw, p["indices"]).reshape(-1, 3).astype(np.int64)
        door = on[ix].all(1)
        parts.append((DOOR[name], read_acc(j, raw, a["POSITION"]).astype(float), read_acc(j, raw, a["NORMAL"]).astype(float), ix[door]))
        gate.append({**p, "indices": add_indices(ix[door])})
        p["indices"] = add_indices(ix[~door])
        print(name, "문짝 삼각형", int(door.sum()), "/", len(ix))
    j["meshes"].append({"name": "Drall_Gate", "primitives": gate})
    j["nodes"].append({"name": "Drall_Gate", "mesh": len(j["meshes"]) - 1, "skin": j["nodes"][body]["skin"]})
    new = len(j["nodes"]) - 1
    home = next((n for n in j["nodes"] if body in n.get("children", [])), None)
    (home["children"] if home else j["scenes"][0]["nodes"]).append(new)
    while len(bin_) % 4:
        bin_.append(0)
    j["buffers"][0]["byteLength"] = len(bin_)
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))

    # 세워 놓은 문짝: 주축으로 눕힌 자세를 풀어 바로 세운다
    pts = np.concatenate([P[np.unique(ix)] for _, P, _, ix in parts])
    mid = pts.mean(0)
    _, _, ax = np.linalg.svd(pts - mid, full_matrices=False)
    up, side = ax[0], ax[1]
    if up[1] < 0:
        up = -up
    out_n = np.cross(side, up)
    if out_n @ (mid - np.array([0.0, mid[1], 0.0])) < 0:   # 바깥면 = 몸에서 먼 쪽
        side, out_n = -side, -out_n
    rot = np.stack([side, up, out_n])
    q = (pts - mid) @ rot.T * SCALE
    base = np.array([(q[:, 0].min() + q[:, 0].max()) / 2, q[:, 1].min() + 0.12, (q[:, 2].min() + q[:, 2].max()) / 2])
    print("문짝 크기", (q.max(0) - q.min(0)).round(2))
    o = glb.GlbOut()
    prims = []
    for name, P, N, ix in parts:
        used, inv = np.unique(ix, return_inverse=True)
        prims.append({"attributes": {"POSITION": o.accessor(((P[used] - mid) @ rot.T * SCALE - base).astype(np.float32), glb.ARRAY_BUFFER, minmax=True),
                                     "NORMAL": o.accessor((N[used] @ rot.T).astype(np.float32), glb.ARRAY_BUFFER)},
                      "indices": o.accessor(inv.reshape(-1).astype(np.uint32), glb.ELEMENT_ARRAY_BUFFER), "material": o.add("materials", {"name": name})})
    o.add("meshes", {"name": "bw_leaf", "primitives": prims})
    o.add("nodes", {"name": "bw_leaf", "mesh": 0})
    o.add("scenes", {"nodes": [0]})
    o.j["scene"] = 0
    o.write(leaf)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
