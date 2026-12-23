"""마을 사람 손 갈아 끼우기(12-23, 성훈 님 「팔이 무슨 관절이 3개 이상 같아」).

  python3 game/tools/assets/fix_hands.py            # BODIES 전부, 이미 바꾼 몸은 건너뜀

왜: MakeHuman 몸의 손이 뼈보다 5~7cm 길게 붙어 있었다(손끝이 뼈 끝보다 손가락 한 마디 밖, 엄지는 다른 손가락 무게를 받음).
그래서 주먹을 쥐면 손가락이 손등 밖으로 꺾이거나 편 채로 남아, 멀리서 보면 손목 아래에 마디가 하나 더 있는 것처럼 보였다.
무엇을: 손목 너머 살을 떼고, 같은 뼈대에 꼭 맞게 만든 손(npc_m.glb)을 손목 굵기에 맞춰 붙인다. 살빛은 그 몸의 손등 자리 색 하나.
"""
from __future__ import annotations

import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters")
BODIES = {"camp_f": 0.88, "camp_f_coat": 0.88, "camp_elder": 0.9, "camp_m": 1.0, "camp_m_coat": 1.0, "camp_m_hood": 1.0,
          "camp_m_hood_coat": 1.0, "camp_merchant": 1.0, "camp_smith": 1.06}      # 손 굵기(길이는 뼈가 정한다)
DONOR = "npc_m"
CUT, KEEP = 0.012, -0.012      # 손 뼈에서 이만큼 손끝 쪽부터 떼고, 새 손은 이만큼 소매 쪽부터 붙인다(m)
MARK = "hands_1223"


def _load(name: str):
    g = glb.GltfIn(os.path.join(DIR, name + ".glb"))
    s = g.j["skins"][0]
    names = [g.j["nodes"][i]["name"] for i in s["joints"]]
    inv = np.array(g.accessor(s["inverseBindMatrices"])).reshape(-1, 4, 4).transpose(0, 2, 1)
    return g, names, {n: inv[i] for i, n in enumerate(names)}


def _skin(g):
    for m in g.j["meshes"]:
        for p in m["primitives"]:
            if g.j["materials"][p["material"]]["name"] == "hero_skin":
                return p


def _local(inv, v):
    return v @ inv[:3, :3].T + inv[:3, 3]


def _hand(q):
    """손 국소 좌표가 손 둘레인가(팔·몸통의 다른 살이 걸리지 않게)."""
    return (np.abs(q[:, 0]) < 0.14) & (np.abs(q[:, 2]) < 0.15) & (q[:, 1] < 0.34)


def _wrist(q):
    k = _hand(q) & (q[:, 1] > -0.02) & (q[:, 1] < 0.03) & (np.abs(q[:, 0]) < 0.06) & (np.abs(q[:, 2]) < 0.06)
    lo, hi = q[k].min(0), q[k].max(0)
    return (lo + hi) / 2, hi - lo


def fix(name: str, thick: float) -> str:
    path = os.path.join(DIR, name + ".glb")
    g, names, inv = _load(name)
    if g.j["asset"].get("extras", {}).get(MARK):
        return f"{name}: 이미 바꿈"
    d, dn, dinv = _load(DONOR)
    p, q = _skin(g), _skin(d)
    get = lambda src, pr: {k: np.array(src.accessor(a)) for k, a in pr["attributes"].items()} | {"i": np.array(src.accessor(pr["indices"])).reshape(-1, 3).astype(np.int64)}
    a, b = get(g, p), get(d, q)
    pos, tri = a["POSITION"], a["i"]
    gone = np.zeros(len(pos), bool)
    add = []
    for s in "lr":
        la = _local(inv[f"hand_{s}"], pos)
        cut = _hand(la) & (la[:, 1] > CUT)
        gone |= cut
        lb = _local(dinv[f"hand_{s}"], b["POSITION"])
        keep = _hand(lb) & (lb[:, 1] > KEEP)
        t = b["i"][keep[b["i"]].all(1)]
        used = np.unique(t)
        new = np.full(len(lb), -1)
        new[used] = np.arange(len(used))
        v = lb[used].copy()
        (ca, wa), (cb, wb) = _wrist(la), _wrist(lb)
        ease = np.clip(1 - (v[:, 1:2] - KEEP) / 0.075, 0, 1)
        ease = ease * ease * (3 - 2 * ease)
        for k in (0, 2):      # 굵기와 자리: 손목은 이 몸에 맞추고 손가락 쪽으로 갈수록 뼈에 맞는 제자리
            grow = (wa[k] / wb[k]) * ease[:, 0] + (1 + thick) / 2 * (1 - ease[:, 0])
            mid = cb[k] * ease[:, 0]
            v[:, k] = (v[:, k] - mid) * grow + ca[k] * ease[:, 0]
        for f in ("thumb", "index", "middle", "ring", "pinky"):      # 손가락 굵기는 제 뼈를 축으로
            for n in (1, 2, 3):
                on = np.array([dn[int(j[w.argmax()])] == f"{f}_0{n}_{s}" for j, w in zip(b["JOINTS_0"][used], b["WEIGHTS_0"][used])])
                if not on.any():
                    continue
                at = (dinv[f"hand_{s}"] @ np.append(np.linalg.inv(dinv[f"{f}_0{n}_{s}"])[:3, 3], 1))[:3]
                ax = (dinv[f"hand_{s}"][:3, :3] @ np.linalg.inv(dinv[f"{f}_0{n}_{s}"])[:3, 1])
                ax /= np.linalg.norm(ax)
                r = v[on] - at
                along = (r @ ax)[:, None] * ax
                v[on] = at + along + (r - along) * thick
        back = np.linalg.inv(inv[f"hand_{s}"])
        world = v @ back[:3, :3].T + back[:3, 3]
        rot = back[:3, :3] @ dinv[f"hand_{s}"][:3, :3]
        rot = rot / np.linalg.norm(rot, axis=0)
        dorsal = np.where(_hand(la) & (la[:, 1] > -0.03) & (la[:, 1] < 0.05))[0]
        uv = np.median(a["TEXCOORD_0"][dorsal], axis=0)
        uv = a["TEXCOORD_0"][dorsal[np.argmin(np.linalg.norm(a["TEXCOORD_0"][dorsal] - uv, axis=1))]]
        joints = np.array([[names.index(dn[int(x)]) if dn[int(x)] in names else 0 for x in row] for row in b["JOINTS_0"][used]])
        add.append({"POSITION": world, "NORMAL": b["NORMAL"][used] @ rot.T, "TEXCOORD_0": np.repeat(uv[None], len(used), 0),
                    "JOINTS_0": joints, "WEIGHTS_0": b["WEIGHTS_0"][used], "i": new[t]})
    tri = tri[~gone[tri].any(1)]
    used = np.unique(tri)
    new = np.full(len(pos), -1)
    new[used] = np.arange(len(used))
    out = {k: [a[k][used]] for k in p["attributes"]}
    idx, n = [new[tri]], len(used)
    for h in add:
        for k in out:
            out[k].append(h[k])
        idx.append(h["i"] + n)
        n += len(h["POSITION"])
    _write(g, p, {k: np.concatenate(v) for k, v in out.items()}, np.concatenate(idx), path)
    return f"{name}: 손 살 {int(gone.sum())}점 → {sum(len(h['POSITION']) for h in add)}점, 온몸 살 {len(pos)} → {n}점"


def _write(g, prim: dict, attrs: dict, idx: np.ndarray, path: str, mark: str = MARK) -> None:
    """이 조각의 자료만 바꿔 다시 쓴다(나머지 자료는 바이트 그대로)."""
    j = g.j
    replaced = {prim["attributes"][k]: (k, v) for k, v in attrs.items()} | {prim["indices"]: ("i", idx.reshape(-1))}
    kind = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    owner = {}
    for i, ac in enumerate(j["accessors"]):
        owner.setdefault(ac["bufferView"], []).append(i)
    fresh = {}
    for ai, (k, v) in replaced.items():
        ac = j["accessors"][ai]
        assert owner[ac["bufferView"]] == [ai] and not ac.get("byteOffset") and not j["bufferViews"][ac["bufferView"]].get("byteStride"), "한 자료에 한 칸이 아님"
        t = kind[ac["componentType"]]
        if ac.get("normalized") and v.dtype.kind == "f":
            v = np.round(v * np.iinfo(t).max)
        v = v.astype(t)
        ac["count"] = len(v)
        if "min" in ac:
            ac["min"], ac["max"] = np.atleast_1d(v.min(0)).tolist(), np.atleast_1d(v.max(0)).tolist()
        fresh[ac["bufferView"]] = v.tobytes()
    blob = bytearray()
    for vi, bv in enumerate(j["bufferViews"]):
        data = fresh.get(vi) or bytes(g.view_bytes(vi))
        while len(blob) % 4:
            blob.append(0)
        bv["byteOffset"], bv["byteLength"] = len(blob), len(data)
        blob += data
    while len(blob) % 4:
        blob.append(0)
    j["buffers"] = [{"byteLength": len(blob)}]
    j["asset"].setdefault("extras", {})[mark] = True
    js = json.dumps(j, ensure_ascii=False, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))


if __name__ == "__main__":
    for n in sys.argv[1:] or BODIES:
        print(fix(n, BODIES[n]))
