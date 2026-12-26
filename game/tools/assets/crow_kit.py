"""까마귀 둘의 몸(g1.3.836): 받아 온 새(Mesh2Motion, CC0)는 매끈한 살에 비늘 무늬를 입혀 쇠로 만든 오리처럼 보였다.
뼈대와 살의 결은 그대로 두고, 날개·꼬리는 깃 한 장씩, 목은 곤두선 깃 갈기, 부리는 굵고 굽은 것으로 새로 붙인다.

  crow_carrion  시체 까마귀: 검푸른 깃, 잿빛 맨얼굴, 숯빛 부리
  crow_mother   검은 깃 어미: 두 배로 긴 목 갈기와 끌리는 꼬리깃, 깃이 다 빠진 뼛빛 얼굴과 부리, 빠지고 찢긴 날개깃

자리는 모두 glTF 뼈대 공간(왼쪽 = +x, 위 = +y, 앞 = +z)의 쉬는 자세 = 날개를 옆으로 편 몸. 깃은 뿌리에 가장 가까운 살의 무게를 받아 뻣뻣하게 따라간다.

  python3 -I tools/assets/crow_kit.py     # game/ 에서. crow_*.glb 둘과 crow_feather.png
"""
import json
import math
import random
import struct
from pathlib import Path

import numpy as np
from PIL import Image

DIR = Path(__file__).resolve().parents[2] / "assets/characters/animals"
TYPES = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
ARM = np.array([(0.12, 0.50, 0.36), (0.39, 0.665, 0.27), (0.63, 0.68, 0.31), (1.11, 0.67, 0.10), (1.33, 0.64, -0.07), (1.57, 0.605, -0.31)])   # 날개 앞전의 뼈 줄기
FLIGHT, BODY, HACKLE, RAG = range(4)          # crow_feather.png의 네 칸

SPEC = {
    "crow_carrion": {"plumage": 230, "ruff": (90, 0.20), "beard": 1.2, "tail": 0.62, "stream": 0, "gone": {}, "torn": 0.10, "face": (0.105, 0.098, 0.100), "beak": ((0.050, 0.047, 0.050), (0.115, 0.108, 0.105)), "bill": 1.0},
    "crow_mother": {"plumage": 300, "ruff": (170, 0.31), "beard": 1.7, "tail": 0.78, "stream": 4, "gone": {1: (6,), -1: (3, 8)}, "torn": 0.32, "face": (0.215, 0.180, 0.145), "beak": ((0.120, 0.095, 0.070), (0.250, 0.210, 0.160)), "bill": 1.28},
}


def unit(v) -> np.ndarray:
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def along(line: np.ndarray, t: float) -> np.ndarray:
    seg = np.linalg.norm(np.diff(line, axis=0), axis=1)
    at = np.concatenate([[0], np.cumsum(seg)]) / seg.sum()
    return np.array([np.interp(t, at, line[:, k]) for k in range(3)])


class Bird:
    def __init__(self) -> None:
        raw = (DIR / "crow.glb").read_bytes()
        n = struct.unpack("<I", raw[12:16])[0]
        self.j = json.loads(raw[20:20 + n])
        self.bin = raw[28 + n:]
        prim = self.j["meshes"][0]["primitives"][0]
        a = prim["attributes"]
        self.p = self.read(a["POSITION"]).astype(float)
        self.uv, self.jo, self.we = self.read(a["TEXCOORD_0"]).copy(), self.read(a["JOINTS_0"]).astype(np.uint16), self.read(a["WEIGHTS_0"]).copy()
        self.tri = self.read(prim["indices"]).reshape(-1, 3).astype(int)
        self.bones = [self.j["nodes"][i]["name"] for i in self.j["skins"][0]["joints"]]
        self.ibm = self.read(self.j["skins"][0]["inverseBindMatrices"]).copy()
        self.main = np.array([self.bones[i] for i in self.jo[np.arange(len(self.p)), self.we.argmax(1)]])
        self.parts = {k: {"p": [], "n": [], "uv": [], "c": [], "j": [], "w": [], "i": [], "k": 0} for k in ("crow_hide", "crow_plume", "crow_horn")}

    def read(self, i: int) -> np.ndarray:
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        k = WIDE[a["type"]]
        return np.frombuffer(self.bin, TYPES[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)

    def add(self, part: str, p, n, uv, c, j, w, tri) -> None:
        d = self.parts[part]
        for key, val in (("p", p), ("n", n), ("uv", uv), ("c", c), ("j", j), ("w", w)):
            d[key].append(np.asarray(val))
        d["i"].append(np.asarray(tri) + d["k"])
        d["k"] += len(p)

    def rig(self, at: np.ndarray) -> tuple:
        """그 자리에서 가장 가까운 살의 뼈와 무게."""
        k = int(((self.p - at) ** 2).sum(1).argmin())
        return self.jo[k], self.we[k]

    def bone(self, name: str) -> tuple:
        return np.array([self.bones.index(name), 0, 0, 0], np.uint16), np.array([1, 0, 0, 0], np.float32)

    def feather(self, root, way, up, ln: float, wide: float, kind: int, shade, droop: float = 0.1, rows: int = 4, rig=None, slim: float = 0.0) -> None:
        """깃 한 장: 가운데 깃대가 솟은 휘는 띠. droop = 끝이 처지는 만큼(길이 배), slim = 바깥 절반이 가늘어짐(손가락깃)."""
        root, way = np.asarray(root, float), unit(way)
        side = unit(np.cross(way, up))
        up = unit(np.cross(side, way))
        p, n, uv = [], [], []
        for r in range(rows + 1):
            v = r / rows
            mid = root + way * ln * v - up * ln * droop * v * v
            half = wide * 0.5 * (1.0 - slim * float(np.clip((v - 0.45) / 0.2, 0, 1)))
            for u in (-1.0, 0.0, 1.0):
                p.append(mid + side * half * u + up * (0.10 * wide if u == 0 else 0.0))
                n.append(unit(up + side * u * 0.45 + way * droop * v))
                uv.append(((kind + 0.5 + u * 0.48) / 4.0, 1.0 - v * 0.98 - 0.01))
        tri = [t for r in range(rows) for q in (0, 1) for a in (r * 3 + q,) for t in ((a, a + 1, a + 3), (a + 1, a + 4, a + 3))]
        j, w = rig or self.rig(root)
        k = len(p)
        self.add("crow_plume", p, n, uv, np.tile(np.append(np.asarray(shade, float), 1.0), (k, 1)), np.tile(j, (k, 1)), np.tile(w, (k, 1)), tri)

    def loft(self, rings: list, rig: tuple, low, high, sides: int = 9) -> None:
        """부리·발톱: [가운데, 반너비, 위 반높이, 아래 반높이]를 이어 붙인 굽은 뿔."""
        p, c = [], []
        for at, hw, hu, hd in rings:
            for s in range(sides):
                a = math.tau * s / sides
                y = math.sin(a)
                p.append(np.asarray(at) + (math.cos(a) * hw, y * (hu if y > 0 else hd), 0))
                mix = 0.5 + 0.5 * y
                c.append(np.append(np.asarray(low) * (1 - mix) + np.asarray(high) * mix, 1.0))
        tri = [t for r in range(len(rings) - 1) for s in range(sides) for a, b in ((r * sides + s, r * sides + (s + 1) % sides),) for t in ((a, a + sides, b), (b, a + sides, b + sides))]
        p = np.array(p)
        k = len(p)
        self.add("crow_horn", p, normals(p, np.array(tri)), np.zeros((k, 2)), c, np.tile(rig[0], (k, 1)), np.tile(rig[1], (k, 1)), tri)

    def save(self, out: Path) -> None:
        views, accs, blob = [], [], bytearray()

        def put(x: np.ndarray, kind: str, ct: int, bound: bool = False, target: int = 0) -> int:
            while len(blob) % 4:
                blob.append(0)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": x.nbytes} | ({"target": target} if target else {}))
            blob.extend(x.tobytes())
            accs.append({"bufferView": len(views) - 1, "componentType": ct, "count": len(x) if kind != "SCALAR" else x.size, "type": kind} | ({"min": x.min(0).tolist(), "max": x.max(0).tolist()} if bound else {}))
            return len(accs) - 1

        prims, mats, tris = [], [], 0
        for name, d in self.parts.items():
            f = lambda key, t: np.concatenate(d[key]).astype(t)
            i = np.concatenate(d["i"]).astype(np.uint16).reshape(-1)
            assert d["k"] < 65536
            tris += len(i) // 3
            prims.append({"attributes": {"POSITION": put(f("p", np.float32), "VEC3", 5126, True, 34962), "NORMAL": put(f("n", np.float32), "VEC3", 5126, False, 34962), "TEXCOORD_0": put(f("uv", np.float32), "VEC2", 5126, False, 34962),
                                         "COLOR_0": put(f("c", np.float32), "VEC4", 5126, False, 34962), "JOINTS_0": put(f("j", np.uint16), "VEC4", 5123, False, 34962), "WEIGHTS_0": put(f("w", np.float32), "VEC4", 5126, False, 34962)},
                          "indices": put(i, "SCALAR", 5123, False, 34963), "material": len(mats)})
            mats.append({"name": name, "doubleSided": name == "crow_plume", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6}})
        j = {k: self.j[k] for k in ("asset", "scene", "scenes", "nodes") if k in self.j}
        skin = dict(self.j["skins"][0])
        skin["inverseBindMatrices"] = put(self.ibm, "MAT4", 5126)
        j |= {"skins": [skin], "meshes": [{"name": self.j["meshes"][0]["name"], "primitives": prims}], "materials": mats, "bufferViews": views, "accessors": accs, "buffers": [{"byteLength": len(blob)}]}
        head = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        blob.extend(b"\0" * (-len(blob) % 4))
        out.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(head) + len(blob)) + struct.pack("<II", len(head), 0x4E4F534A) + head + struct.pack("<II", len(blob), 0x004E4942) + blob)
        print(out.name, "삼각형", tris, "·", out.stat().st_size // 1024, "KB")


def normals(p: np.ndarray, tri: np.ndarray) -> np.ndarray:
    n = np.zeros_like(p)
    f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    for k in range(3):
        np.add.at(n, tri[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def build(name: str) -> None:
    s = SPEC[name]
    rng = random.Random(name)
    b = Bird()
    ink = lambda k=1.0: np.array([1.0, 1.0, 1.0]) * k * rng.uniform(0.72, 1.12)
    # 1. 살: 깃 노릇을 하던 날개 뒤쪽과 꼬리판을 줄기 쪽으로 오그린다
    p = b.p
    for i, m in enumerate(b.main):
        if m.startswith("wing_feather"):
            sg = math.copysign(1.0, p[i, 0])
            line = np.array([along(ARM, t) for t in np.linspace(0, 1, 60)]) * (sg, 1, 1)
            near = line[((line - p[i]) ** 2).sum(1).argmin()]
            p[i] = near + (p[i] - near) * (0.34, 0.8, 0.34)
        elif m in ("tail_3", "tail_tip"):
            p[i] = np.array([0, 0.565, -0.52]) + (p[i] - (0, 0.565, -0.52)) * (0.3, 0.7, 0.35)
        elif m.startswith(("UpperLeg", "LowerLeg", "AnkleLeg")):   # 성냥개비 같던 다리를 굵힌다
            c = np.array([math.copysign(0.09, p[i, 0]), p[i, 1], np.interp(p[i, 1], [0.03, 0.23, 0.4], [-0.06, -0.20, -0.08])])
            p[i] = c + (p[i] - c) * (1.5, 1.0, 1.5)
    n = normals(p, b.tri)
    tri = np.array([t for t in b.tri if p[t, 2].mean() < 0.875])                     # 옛 부리는 떼어 낸다
    skin = np.clip((p[:, 2] - 0.70) / 0.06, 0, 1) * (np.abs(p[:, 0]) < 0.13)
    down = np.array([0.022, 0.024, 0.030])
    leg = np.char.find(b.main.astype(str), "Leg_") > 0
    foot = np.char.startswith(b.main.astype(str), "Foot") | np.char.startswith(b.main.astype(str), "Toes") | (leg & (p[:, 1] < 0.27))
    col = down + (np.array(s["face"]) - down) * skin[:, None]
    crease = 0.55 + 0.6 * np.sin(p[:, 1] * 95 + np.sin(p[:, 2] * 60) * 1.6) ** 2      # 맨살의 주름
    col[skin > 0] *= crease[skin > 0][:, None]
    socket = np.exp(-(((np.abs(p[:, 0]) - 0.09) / 0.05) ** 2 + ((p[:, 1] - 0.60) / 0.032) ** 2 + ((p[:, 2] - 0.80) / 0.034) ** 2))
    col *= (1 - 0.85 * socket)[:, None]
    col[foot] = np.array(s["beak"][0]) * 0.9
    b.add("crow_hide", p, n, b.uv, np.c_[col, np.ones(len(p))], b.jo, b.we, tri)
    # 2. 날개: 손가락깃 열, 팔깃 열둘, 위 덮깃 네 줄, 아래 덮깃 한 줄
    wrist = 0.585
    for sg in (1, -1):
        put = lambda t, back, lift: along(ARM, t) * (sg, 1, 1) + np.array([0, lift, -back])
        for i in range(10):
            if i in s["gone"].get(sg, ()):
                continue
            u = i / 9
            a = math.radians(10 + 58 * u ** 1.15)
            ln = (0.60 + 0.30 * math.sin(math.pi * (0.15 + 0.62 * u))) * (0.62 if rng.random() < s["torn"] else 1.0) * rng.uniform(0.95, 1.04)
            b.feather(put(wrist + (0.985 - wrist) * u, 0.03, -0.004 + 0.002 * i), (sg * math.sin(a), 0.02, -math.cos(a)), (0, 1, 0), ln, 0.125, FLIGHT, ink(0.95), 0.10 + 0.05 * u, 6, slim=0.42 * u)
        for i in range(12):
            t = 0.17 + (wrist - 0.17) * i / 11
            b.feather(put(t, 0.05, -0.006), (sg * (0.02 + 0.012 * i), 0.0, -1), (0, 1, 0), (0.50 if i > 2 else 0.42) * (0.6 if rng.random() < s["torn"] else 1.0) * rng.uniform(0.94, 1.06), 0.13, FLIGHT, ink(0.9), 0.08, 5)
        for row, (cnt, ln, wide, back, lift, k) in enumerate(((19, 0.31, 0.105, 0.015, 0.018, 1.05), (22, 0.18, 0.085, -0.025, 0.034, 1.25), (15, 0.30, 0.12, 0.03, -0.030, 0.8), (26, 0.14, 0.085, -0.065, 0.034, 1.0), (28, 0.11, 0.075, -0.105, 0.022, 0.9))):
            for i in range(cnt):
                t = 0.13 + 0.80 * (i + rng.uniform(-0.2, 0.2)) / (cnt - 1)
                out = max(t - wrist, 0) * 1.5
                b.feather(put(t, back, lift), (sg * (0.05 + out), -0.05 if row == 2 else 0.05, -1), (0, -1 if row == 2 else 1, 0), ln * rng.uniform(0.85, 1.1), wide, BODY, ink(k), 0.10, 3)
    # 3. 꼬리: 부챗살 열둘 + 어미는 끌리는 긴 깃
    for i in range(12):
        u = (i - 5.5) / 5.5
        b.feather((0.055 * u, 0.575 - 0.012 * abs(u), -0.50), (0.42 * u, 0.0, -1), (0, 1, 0), s["tail"] * (1.0 - 0.16 * abs(u)) * (0.7 if rng.random() < s["torn"] else 1.0), 0.13, FLIGHT, ink(0.95), 0.10, 5, b.bone("tail_3"))
    for i in range(s["stream"]):
        u = (i - (s["stream"] - 1) / 2) / 1.5
        b.feather((0.05 * u, 0.565, -0.50), (0.22 * u, -0.05, -1), (0, 1, 0), rng.uniform(1.15, 1.45), 0.085, RAG, ink(0.8), 0.20, 7, b.bone("tail_3"))
    # 4. 몸 깃과 목 갈기: 살 위에서 고르게 뽑아 꼬리 쪽으로 눕힌다
    trunk = ("hips", "spine_0", "spine_1", "spine_2", "spine_3", "tail_1", "tail_2", "wing_1_L", "wing_1_R", "UpperLeg_L", "UpperLeg_R")
    pick = [t for t in b.tri if all(b.main[v] in trunk for v in t) and np.abs(p[t, 0]).max() < 0.24]
    area = [np.linalg.norm(np.cross(p[t[1]] - p[t[0]], p[t[2]] - p[t[0]])) for t in pick]

    def spot(ok) -> tuple:
        while True:
            t = rng.choices(pick, area)[0]
            w = np.array([rng.random() ** 0.5, rng.random()])
            w = np.array([1 - w[0], w[0] * (1 - w[1]), w[0] * w[1]])
            at, nn = w @ p[t], unit(w @ n[t])
            if ok(at):
                return at, nn

    def lay(at, nn, ln, wide, kind, lift, shade, sink=0.0, rows=2) -> None:
        flow = np.array([0.0, -0.10 - sink, -1.0])
        flow = unit(flow - nn * flow.dot(nn))
        way = flow * math.cos(lift) + nn * math.sin(lift)
        b.feather(at - nn * 0.008, way, nn, ln, wide, kind, shade, 0.16, rows)

    for _ in range(s["plumage"]):
        at, nn = spot(lambda q: q[2] < 0.46)
        lay(at, nn, rng.uniform(0.13, 0.20), 0.085, BODY, math.radians(rng.uniform(8, 20)), ink(1.05))
    cnt, ln = s["ruff"]
    for _ in range(cnt):
        at, nn = spot(lambda q: q[2] > 0.36)
        under = max(-nn[1], 0.0)
        lay(at, nn, ln * rng.uniform(0.75, 1.2) * (1 + (s["beard"] - 1) * under), 0.06, HACKLE, math.radians(rng.uniform(16, 38)), ink(1.2), 0.9 * under, 3)
    for sg in (1, -1):   # 바지처럼 다리를 덮는 깃
        for _ in range(16):
            a = rng.uniform(0, math.tau)
            out = np.array([math.cos(a), 0, math.sin(a)])
            b.feather(np.array([sg * 0.105, rng.uniform(0.30, 0.42), -0.09]) + out * 0.05, out * 0.28 + (0, -1, -0.35), out, rng.uniform(0.14, 0.2), 0.075, BODY, ink(1.0), -0.05, 2, b.bone("LowerLeg_" + ("L" if sg > 0 else "R")))
    # 5. 부리: 굵고 끝이 굽은 윗부리, 짧은 아랫부리. 뿌리에 뻣뻣한 털
    k = s["bill"]
    low, high = s["beak"]
    rings = [((0, 0.565 - 0.004 * v - 0.105 * k * v ** 2.6, 0.815 + 0.33 * k * v - 0.03 * k * max(v - 0.8, 0) * 5), 0.066 * k ** 0.5 * (1 - v) ** 0.62 + 0.004, 0.080 * k ** 0.5 * (1 - v ** 1.6) ** 0.7 + 0.004, 0.034 * (1 - v) ** 0.5 + 0.004) for v in np.linspace(0, 1, 9)]
    b.loft(rings, b.bone("mouth_upper"), low, high)
    rings = [((0, 0.500 - 0.012 * v, 0.815 + 0.25 * k * v), 0.052 * k ** 0.5 * (1 - v) ** 0.6 + 0.003, 0.018 * (1 - v) + 0.004, 0.036 * (1 - v) ** 0.6 + 0.003) for v in np.linspace(0, 1, 6)]
    b.loft(rings, b.bone("mouth_lower"), low, np.asarray(high) * 0.8)
    for _ in range(18 if name == "crow_carrion" else 7):
        a = rng.uniform(-0.3, math.pi + 0.3)
        out = np.array([math.cos(a), math.sin(a), 0])
        b.feather(np.array([0, 0.57, 0.80]) + out * (0.062, 0.07, 0), out * 0.35 + (0, 0, 1), out, rng.uniform(0.08, 0.13), 0.035, HACKLE, ink(1.1), 0.05, 2, b.bone("mouth_upper"))
    # 6. 발톱: 발마다 앞 셋, 뒤 하나
    for sg in (1, -1):
        side = "L" if sg > 0 else "R"
        for dx, z, way, bone in ((-0.045, 0.125, 1, "Toes_"), (0.0, 0.145, 1, "Toes_"), (0.045, 0.125, 1, "Toes_"), (0.0, -0.07, -1, "Foot_")):
            b.loft([((sg * 0.09 + dx * (1 + 0.5 * v), 0.022 + 0.028 * math.sin(math.pi * min(v * 1.15, 1)) - 0.022 * v, z + way * 0.10 * k * v), 0.016 * (1 - v) + 0.002, 0.018 * (1 - v) + 0.002, 0.014 * (1 - v) + 0.002) for v in np.linspace(0, 1, 5)], b.bone(bone + side), np.asarray(low) * 0.6, np.asarray(high) * 0.7, 6)
    b.save(DIR / (name + ".glb"))


def paint() -> None:
    """깃 네 칸(날개깃·몸깃·갈기·해진 깃): 위 = 뿌리. 검은 깃은 색보다 결의 반짝임으로 읽히므로 깃가지를 밝고 어둡게 새긴다."""
    cw, h = 256, 1024
    img = np.zeros((h, cw * 4, 4), np.float32)
    rng = np.random.default_rng(7)
    v = np.linspace(0, 1, h)[:, None]
    u = np.linspace(-1, 1, cw)[None, :]
    for kind in range(4):
        edge = [np.minimum(1, (v / 0.10) ** 0.6) * np.clip((1 - v) / 0.16, 0, 1) ** 0.5 * 0.94,
                np.minimum(1, (v / 0.25) ** 0.7) * np.clip((1 - v) / 0.42, 0, 1) ** 0.5 * 0.94,
                np.minimum(1, (v / 0.2) ** 0.7) * np.clip(1 - v, 0, 1) ** 0.75 * 0.90,
                np.minimum(1, (v / 0.10) ** 0.6) * (0.55 + 0.35 * np.sin(v * 9 + 1) ** 2) * np.clip((1 - v) / 0.1, 0, 1) ** 0.5][kind]
        lean = [2.6, 1.7, 3.2, 2.2][kind]
        barb = v * h / 9.0 - np.abs(u) * lean * 6.0                                   # 깃가지가 깃대에서 끝 쪽으로 비스듬히 뻗는다
        clump = np.interp(barb.ravel(), np.arange(-30, 140), rng.random(170)).reshape(barb.shape)
        ragged = edge * (1 - [0.10, 0.22, 0.34, 0.55][kind] * clump ** 2)
        split = np.zeros_like(barb)
        for _ in range([3, 4, 5, 9][kind]):                                            # 깃가지가 벌어진 틈
            at, sd = rng.uniform(0.25, 0.9), rng.choice([-1, 1])
            split = np.maximum(split, (np.abs(v - at - np.abs(u) * lean * 0.055) < 0.008 * np.abs(u) * 1.6) * (np.sign(u) == sd) * (np.abs(u) > 0.25))
        fine = 0.5 + 0.5 * np.sin(barb * math.tau * 1.0)
        shaft = np.exp(-(u / (0.030 * (1.15 - v))) ** 2)
        lum = 0.030 + 0.030 * fine + 0.030 * clump + 0.022 * np.clip(np.abs(u) / np.maximum(edge, 0.05), 0, 1) ** 3 + 0.075 * shaft
        lum = lum * 0.55 * (0.62 + 0.38 * np.minimum(v / 0.35, 1))
        sheen = np.clip(0.5 + 0.5 * np.sin(v * 5 + kind), 0, 1)                        # 검푸름과 검자주를 오가는 윤기
        rgb = np.stack([lum * (0.92 + 0.12 * sheen), lum * (0.97 - 0.05 * sheen), lum * (1.22 + 0.10 * (1 - sheen))], -1)
        on = (np.abs(u) < ragged) & (split < 0.5) | (np.abs(u) < 0.02 * (v < 0.97))
        img[:, kind * cw:(kind + 1) * cw, :3] = rgb
        img[:, kind * cw:(kind + 1) * cw, 3] = on
    rgb = np.clip(img[..., :3], 0, 1) ** (1 / 2.2)
    Image.fromarray((np.dstack([rgb, img[..., 3]]) * 255).astype(np.uint8)).resize((512, 512), Image.BOX).save(DIR / "crow_feather.png")


if __name__ == "__main__":
    paint()
    for one in SPEC:
        build(one)
