"""소매 속 팔 살을 조금 안으로 들인다 — 팔을 굽힐 때 살이 소매를 뚫고 비치지 않게(g1.3.421).
python3 tools/assets/tuck_arms.py assets/characters/hero_mh.glb [미터=0.02]
hero_mh.py로 몸을 다시 구우면 이것도 한 번 돌린다. 같은 파일에 두 번 돌리지 않게 asset.extras에 적어 둔다."""
import json, struct, sys
import numpy as np

path, depth = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 0.02
raw = bytearray(open(path, "rb").read())
n = struct.unpack("<I", raw[12:16])[0]
doc = json.loads(raw[20:20 + n])
blob = raw[20 + n:]            # BIN 머리 8바이트 + 자료
if doc["asset"].get("extras", {}).get("arms_tucked"):
    sys.exit("이미 들여 넣은 몸")
KIND = {5121: np.uint8, 5123: np.uint16, 5126: np.float32}
WIDE = {"VEC3": 3, "VEC4": 4}


def view(i):
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    t, w = np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
    off = 8 + v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.ndarray((a["count"], w), t, blob, off, (v.get("byteStride", t.itemsize * w), t.itemsize))


names = [doc["nodes"][j]["name"] for j in doc["skins"][0]["joints"]]
arm = np.array([k.startswith(("upperarm", "lowerarm")) for k in names])
for mesh in doc["meshes"]:
    for p in mesh["primitives"]:
        if doc["materials"][p["material"]]["name"] != "hero_mh_skin":
            continue
        at = p["attributes"]
        w = view(at["WEIGHTS_0"]).astype(float)
        w /= w.sum(1, keepdims=True)
        k = (w * arm[view(at["JOINTS_0"])]).sum(1)
        k = np.clip((k - 0.6) / 0.35, 0.0, 1.0)      # 손목·어깨 쪽은 서서히
        pos = view(at["POSITION"])
        pos -= (view(at["NORMAL"]) * (k * depth)[:, None]).astype(np.float32)
        a = doc["accessors"][at["POSITION"]]
        a["min"], a["max"] = pos.min(0).tolist(), pos.max(0).tolist()
        print("살 점", len(k), "들인 점", int((k > 0).sum()))
doc["asset"].setdefault("extras", {})["arms_tucked"] = depth
text = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()
text += b" " * (-len(text) % 4)
out = struct.pack("<4sIIII", b"glTF", 2, 20 + len(text) + len(blob), len(text), 0x4E4F534A) + text + blob
open(path, "wb").write(out)
