#!/usr/bin/env python3
"""룬 열둘의 입체 모델(.glb)을 이펙트에 쓸 한 덩어리로 묶고, 땅에 찍히는 자국 그림을 굽는다.

  pip install numpy scipy fast-simplification pillow
  python3 tools/fx/rune_mesh_pack.py <glb 폴더> /tmp/rs
  godot --headless --path . -s res://tools/fx/rune_mesh_pack.gd -- /tmp/rs </dev/null

꼭짓점 색 R = 핵·홈 빛, G = 켜지는 차례 0~1(핵 0.33 · 굵은 홈 0.67 · 가는 새김 1), B = 핵, A = 쇠.  UV·UV2.x = 조각이 밀려날 쪽(핵은 0)
자국(assets/fx/rune_press.png, 4×3칸): R = 빛나는 홈·핵, G = 홈이 켜지는 차례, B = 덩어리 자리, A = 높이
"""
import json, struct, sys, glob, os
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
import fast_simplification
from PIL import Image

IDS = ["burst", "sweep", "gust", "chain", "endure", "hunt", "riposte", "lamp", "echo", "awaken", "bladewind", "runelight"]
KIND = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
DIM = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j, blob = json.loads(b[20:20 + n]), b[28 + n:]

    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = DIM[a["type"]]
        t = np.dtype(KIND[a["componentType"]])
        s = v.get("byteStride", t.itemsize * k)
        raw = np.frombuffer(blob, "u1", s * (a["count"] - 1) + t.itemsize * k, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        x = np.lib.stride_tricks.as_strided(raw, (a["count"], t.itemsize * k), (s, 1)).copy().view(t).reshape(-1, k)
        return x / np.iinfo(t).max if a.get("normalized") else x

    def mat(nd):
        m = np.eye(4)
        if "matrix" in nd: return np.array(nd["matrix"]).reshape(4, 4).T
        x, y, z, w = nd.get("rotation", (0, 0, 0, 1))
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        m[:3, :3] = R * np.array(nd.get("scale", (1, 1, 1))); m[:3, 3] = nd.get("translation", (0, 0, 0))
        return m

    out = []
    def walk(i, up):
        nd = j["nodes"][i]; m = up @ mat(nd)
        if "mesh" in nd:
            for p in j["meshes"][nd["mesh"]]["primitives"]:
                at = p["attributes"]
                v = acc(at["POSITION"]) @ m[:3, :3].T + m[:3, 3]
                nn = acc(at["NORMAL"]) @ np.linalg.inv(m[:3, :3])
                c = acc(at["COLOR_0"]) if "COLOR_0" in at else None
                out.append((j["meshes"][nd["mesh"]]["name"], j["materials"][p["material"]], v, nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9), c, acc(p["indices"]).reshape(-1, 3).astype(int)))
        for k in nd.get("children", ()): walk(k, m)
    for i in j["scenes"][j.get("scene", 0)]["nodes"]: walk(i, np.eye(4))
    return out


def thin(v, f, want):
    q, inv = np.unique(v.round(5), axis=0, return_inverse=True)
    f = inv.reshape(-1)[f]
    v, f = fast_simplification.simplify(q.astype("f4"), f.astype("i4"), target_count=min(want, len(f)), agg=5)
    n = np.zeros_like(v); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3): np.add.at(n, f[:, k], fn)
    return v, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), f


def burst(prims):
    """폭발의 원본은 무겁고 홈 빛이 그림에만 있다: 껍질 겉에서 패인 깊이로 홈을 되찾고 줄인다."""
    out = []
    for i in range(1, 5):
        P = [p for p in prims if p[0].startswith("outer") and p[0].endswith(str(i))]
        off = 0; V, F, G = [], [], []
        stone = next(p for p in P if p[1]["name"] == "stone")
        o = np.linalg.lstsq(np.c_[2 * stone[2], np.ones(len(stone[2]))][::7], (stone[2] ** 2).sum(1)[::7], rcond=None)[0][:3]
        for nm, m, v, n, _, f in P:
            d = v - o; r = np.linalg.norm(d, axis=1); face = (n * d).sum(1) / r
            R = np.percentile(r, 92)
            g = np.clip((R - r - .035) / .03, 0, 1) * (face > .1) * (m["name"] != "rim") + (m["name"] == "rim") * .55
            V.append(v); F.append(f + off); G.append(g); off += len(v)
        V, F, G = np.concatenate(V), np.concatenate(F), np.concatenate(G)
        v, n, f = thin(V, F, 1500)
        _, k = cKDTree(V).query(v, 4)
        g = G[k].mean(1)
        out.append(("part%d" % i, {"name": "stone"}, v, n, np.stack([g, np.full(len(g), .67)], 1), f))
    P = [p for p in prims if p[1]["name"] in ("crust_out", "crack", "heart") or p[1]["name"].startswith("crust_out")]
    off = 0; V, F, G = [], [], []
    for nm, m, v, n, _, f in P:
        V.append(v); F.append(f + off); G.append(np.full(len(v), 1.0 if m["name"] in ("crack", "heart") else .18)); off += len(v)
    V, F, G = np.concatenate(V), np.concatenate(F), np.concatenate(G)
    v, n, f = thin(V, F, 900)
    _, k = cKDTree(V).query(v, 2)
    out.append(("core0", {"name": "core"}, v, n, np.stack([G[k].mean(1), np.full(len(v), .33)], 1), f))
    return out


def pack(rid, path, out):
    prims = read(path)
    if rid == "burst":
        prims = burst(prims)
        y, p = np.deg2rad((-28, 30))            # 껍질이 벌어져 핵이 보이는 쪽을 앞으로 돌린다
        R = np.array([[1, 0, 0], [0, np.cos(p), -np.sin(p)], [0, np.sin(p), np.cos(p)]]) @ np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
        prims = [(a, m, v @ R.T, n @ R.T, c, f) for a, m, v, n, c, f in prims]
    al = np.concatenate([p[2] for p in prims])
    mid, half = (al.max(0) + al.min(0)) / 2, (al.max(0) - al.min(0)).max() / 2
    V, N, C, U, F, off = [], [], [], [], [], 0
    for nm, m, v, n, c, f in prims:
        v = (v - mid) / half
        core = nm.startswith("core")
        push = np.zeros(3) if core else v.mean(0)
        metal = m.get("pbrMetallicRoughness", {}).get("metallicFactor", 0.0)
        V.append(v); N.append(n); F.append(f + off); off += len(v)
        C.append(np.stack([c[:, 0], c[:, 1], np.full(len(v), core), np.full(len(v), metal)], 1)); U.append(np.tile(push, (len(v), 1)))
    V, N, C, U, F = (np.concatenate(a) for a in (V, N, C, U, F))
    with open(f"{out}/{rid}.bin", "wb") as h:
        np.array([len(V), F.size], "<i4").tofile(h)
        for a in (V, N, C, U): a.astype("<f4").tofile(h)
        F[:, ::-1].astype("<i4").tofile(h)      # glTF는 반시계, Godot은 시계 방향이 앞
    # 자국: 앞(+z)에서 본 모습
    S = 256; q = 420000
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    ar = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    rg = np.random.default_rng(3); t = rg.choice(len(F), q, p=ar / ar.sum())
    s = np.sqrt(rg.random(q))[:, None]; w = rg.random(q)[:, None]
    k = np.stack([1 - s, s * (1 - w), s * w], 0)
    p = k[0] * a[t] + k[1] * b[t] + k[2] * c[t]
    cc = k[0] * C[F[t, 0]] + k[1] * C[F[t, 1]] + k[2] * C[F[t, 2]]
    x = ((p[:, 0] * .46 + .5) * S).astype(int).clip(0, S - 1); y = ((.5 - p[:, 1] * .46) * S).astype(int).clip(0, S - 1)
    o = np.argsort(p[:, 2])
    im = np.zeros((S, S, 4)); im[y[o], x[o]] = np.stack([cc[o, 0], cc[o, 1], np.ones(q), p[o, 2] * .5 + .5], 1)
    im = np.stack([gaussian_filter(im[..., i], .8) for i in range(4)], 2)
    print(rid, len(V), len(F), V.min(0).round(2), V.max(0).round(2))
    return im


if __name__ == "__main__":
    src, out = sys.argv[1:3]
    os.makedirs(out, exist_ok=True)
    T = [pack(i, glob.glob(f"{src}/{i}*.glb")[0], out) for i in IDS]
    sheet = np.concatenate([np.concatenate(T[i * 4:i * 4 + 4], 1) for i in range(3)], 0)
    Image.fromarray((sheet.clip(0, 1) * 255).astype("u1"), "RGBA").save(f"{out}/rune_press.png")
