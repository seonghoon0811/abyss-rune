"""천을 움직이는 뼈 심기 + 체형 나누기(12-23, 성훈 님 「모션을 만들기 전에 뼈대부터 제대로 깎던가」).

  python3 game/tools/assets/rig_cloth.py [몸이름 ...]      # 비우면 BODIES 전부, 이미 심은 몸은 건너뜀

왜: 긴 치마·외투·앞치마가 종아리 뼈에 그대로 붙어 있어, 걸으면 치마가 자루처럼 뒤로 들리고 무릎을 꿇으면 다리 모양으로 말렸다.
또 남자·여자·노인이 같은 뼈 길이(어깨너비 38cm)를 써서 여자도 남자 어깨로 걸었다.

무엇을:
- 허리에서 드리운 천(윗단이 허리 높이고 두 다리를 함께 덮는 이어진 조각)을 골라 뼈 여덟 줄(skirt_<줄>_1·2, 부모 = pelvis)을 심고
  무게를 다시 준다. 바지·장화·살은 건드리지 않는다. 뼈를 움직이는 것은 게임의 SkirtDrape(src/view/skirt_drape.gd).
- 체형(SHAPES): 뼈 사이 거리를 바꾸고 살도 같은 무게로 따라가게 한 뒤 그 자세를 새 쉬는 자세로 삼는다.
- **원래 65개 뼈의 이름·차례·쉬는 회전은 그대로** — 동작은 회전만 옮기므로 이미 구운 동작이 모두 그대로 맞는다.
"""
from __future__ import annotations

import copy
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters")
CHAINS = 8                       # 앞 가운데에서 22.5° 비켜 시작(앞트임 외투의 두 자락이 서로 다른 줄에 붙게)
ROOT_Y, KNEE_Y = 0.93, 0.52      # 첫 마디·둘째 마디가 시작하는 높이(쉬는 자세, m)
LEG_SKIN = (0.33, 1.02)          # 이 높이 사이의 다리 살은 옷 속(장화 위 ~ 허리)
WAIST = (0.98, 1.17)             # 드리운 천의 윗단 높이
BODIES = ["camp_f", "camp_f_coat", "camp_m", "camp_m_coat", "camp_m_hood", "camp_m_hood_coat", "camp_merchant", "camp_smith",
          "camp_elder", "raider_mh", "slaver_mh", "foe_priest", "foe_lamp_husk", "foe_lampkeeper", "foe_garrison_husk",
          "foe_garrison_archer", "foe_faceless_shield", "foe_gatebearer", "foe_gatekeeper", "foe_morc", "foe_xbow"]
# 체형: 뼈 → 부모에서 떨어진 자리에 곱할 배수(x, y, z — 부모 뼈 축 기준이 아니라 몸 기준)
_WOMAN = {"upperarm_l": (0.86, 1, 1), "upperarm_r": (0.86, 1, 1), "clavicle_l": (0.92, 1, 1), "clavicle_r": (0.92, 1, 1),
          "lowerarm_l": (0.96, 1, 1), "lowerarm_r": (0.96, 1, 1), "hand_l": (0.96, 1, 1), "hand_r": (0.96, 1, 1)}
SHAPES = {"camp_f": _WOMAN, "camp_f_coat": _WOMAN, "camp_elder": _WOMAN}


def _mat(n: dict) -> np.ndarray:
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    m = np.eye(4)
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(n.get("scale", [1, 1, 1]))
    m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


def _quat(m: np.ndarray) -> list[float]:
    from motion_forge import _mat2q
    return [float(v) for v in _mat2q(m[None, :3, :3])[0]]


def _smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _islands(pos: np.ndarray, faces: np.ndarray) -> np.ndarray:
    """같은 자리 꼭짓점을 이어 붙여 본 이어진 조각 번호."""
    _, inv = np.unique(np.round(pos * 2000).astype(int), axis=0, return_inverse=True)
    inv = inv.ravel()
    lab = np.arange(inv.max() + 1)
    f = inv[faces]
    while True:
        low = lab[f].min(axis=1)
        new = lab.copy()
        for k in range(3):
            np.minimum.at(new, f[:, k], low)
        new = new[new]
        if np.array_equal(new, lab):
            return lab[inv]
        lab = new


def _trousers(data, cloth, mats, jn) -> bool:
    """종아리를 덮는 바지가 따로 있는가(드리운 천은 빼고)."""
    calf = [jn.index("calf_l"), jn.index("calf_r")]
    return any((((np.isin(d[2], calf) * d[3]).sum(1) > 0.3) & ~m & (d[1][:, 1] > 0.38)).sum() > 40
               for d, m in zip(data, cloth) if "skin" not in mats[d[0].get("material", 0)].get("name", ""))


def _high_boots(data, skin, mats, world, joints, jn) -> None:
    """바지 없이 치마만 입은 몸: 종아리 살 자리에 무릎까지 오는 장화 목을 세운다(뛸 때 치마 밖으로 맨살 토막이 보이던 것)."""
    boot = next((d for d in data if "leather" in mats[d[0].get("material", 0)].get("name", "")), None)
    if boot is None:
        return
    _p, v, jt, wt, f = skin
    y = v[:, 1]
    ok = ((y > 0.13) & (y < 0.47) & (np.abs(v[:, 0]) < 0.3))[f].all(1)
    keep = np.unique(f[ok])
    q = v[keep].copy()
    ax = np.zeros_like(q)
    for s_, side in (("l", q[:, 0] > 0), ("r", q[:, 0] <= 0)):
        b, e = (world[joints[jn.index(f"{x}_{s_}")]][:3, 3] for x in ("calf", "foot"))
        ax[side] = (e + (b - e) * ((q[:, 1] - e[1]) / (b[1] - e[1]))[:, None])[side]
    r = (q - ax) * [1, 0, 1]
    nrm = r / np.maximum(np.linalg.norm(r, axis=1, keepdims=True), 1e-6)
    q += nrm * 0.006
    uv = np.stack([np.abs(np.arctan2(r[:, 0], r[:, 2])) / np.pi * 0.26, -q[:, 1] * 1.25], 1)
    at = np.full(len(v), -1)
    at[keep] = np.arange(len(keep)) + len(boot[1])
    boot[0]["_add"] = {"NORMAL": nrm.astype(np.float32), "TEXCOORD_0": uv.astype(np.float32)}
    boot[1], boot[2], boot[3] = np.r_[boot[1], q], np.r_[boot[2], jt[keep]], np.r_[boot[3], wt[keep]]
    boot[4] = np.r_[boot[4], at[f[ok]]]


def rig(name: str) -> str:
    path = os.path.join(DIR, name + ".glb")
    g = glb.GltfIn(path)
    if any(n.get("name", "").startswith("skirt_") for n in g.j["nodes"]):
        return f"{name}: 이미 심음"
    out = glb.GlbOut()
    out.j = copy.deepcopy(g.j)
    out.blob = bytearray(g.bin)
    nodes, skin = out.j["nodes"], out.j["skins"][0]
    par = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    joints = skin["joints"]
    jn = [nodes[i]["name"] for i in joints]
    old_ib = g.accessor(skin["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)

    def world() -> dict[int, np.ndarray]:
        w: dict[int, np.ndarray] = {}

        def at(i):
            if i not in w:
                w[i] = at(par[i]) @ _mat(nodes[i]) if i in par else _mat(nodes[i])
            return w[i]
        for i in range(len(nodes)):
            at(i)
        return w

    # --- 체형
    w0 = world()
    shape = SHAPES.get(name, {})
    for bone, k in shape.items():
        i = joints[jn.index(bone)]
        p = w0[par[i]]
        d = np.linalg.solve(p[:3, :3], (w0[i][:3, 3] - p[:3, 3]) * np.array(k))
        nodes[i]["translation"] = [float(v) for v in d]
    w1 = world()
    warp = np.stack([w1[i] for i in joints]) @ old_ib

    prims = [p for m in out.j["meshes"] for p in m["primitives"] if "JOINTS_0" in p["attributes"]]
    data = []
    for p in prims:
        a = p["attributes"]
        wt = g.accessor(a["WEIGHTS_0"])
        wt = wt.astype(float) / (1.0 if wt.dtype.kind == "f" else np.iinfo(wt.dtype).max)
        wt /= np.maximum(wt.sum(1, keepdims=True), 1e-9)
        jt = g.accessor(a["JOINTS_0"]).astype(int)
        v = g.accessor(a["POSITION"]).astype(float)
        v = np.einsum("nk,nkij,nj->ni", wt, warp[jt], np.c_[v, np.ones(len(v))])[:, :3]
        data.append([p, v, jt, wt, g.accessor(p["indices"]).astype(int).reshape(-1, 3)])

    # --- 드리운 천 고르기
    cloth = []
    for d in data:
        lab = _islands(d[1], d[4])
        mask = np.zeros(len(lab), bool)
        for l in np.unique(lab):
            q = d[1][lab == l]
            if len(q) > 320 and WAIST[0] < q[:, 1].max() < WAIST[1] and q[:, 1].min() < 0.7 and q[:, 0].min() < -0.1 and q[:, 0].max() > 0.1:
                mask |= lab == l
        cloth.append(mask)
    every = np.concatenate([d[1][m] for d, m in zip(data, cloth)])
    info = "치마 없음"
    long = False
    if len(every):
        pel = joints[jn.index("pelvis")]
        c = np.array([0.0, 0.0, w1[joints[jn.index("thigh_l")]][2, 3]])   # 두 다리 사이
        ang = np.arctan2(every[:, 0] - c[0], every[:, 2] - c[2])          # 앞(+Z) 0 → 왼쪽(+X)
        hem = float(np.percentile(every[:, 1], 1))
        long = hem < KNEE_Y - 0.1
        step = 2 * np.pi / CHAINS
        heights = [ROOT_Y, KNEE_Y, hem] if long else [ROOT_Y, hem]
        n0 = len(joints)
        inv_pel = np.linalg.inv(w1[pel])
        ib_new = []
        for ci in range(CHAINS):
            th = (ci + 0.5) * step
            near = np.abs(np.angle(np.exp(1j * (ang - th)))) < step * 0.75
            pts = []
            for h in heights:
                sel = near & (np.abs(every[:, 1] - h) < 0.09)
                q = every[sel] if sel.sum() > 2 else every[np.abs(every[:, 1] - h) < 0.12]
                r = float(np.median(np.hypot(q[:, 0] - c[0], q[:, 2] - c[2])))
                pts.append(np.array([np.sin(th) * r, h, c[2] + np.cos(th) * r]))
            prev = pel
            pw = w1[pel]
            for k in range(len(pts) - 1):
                y = pts[k + 1] - pts[k]
                ln = np.linalg.norm(y)
                y = y / ln
                nrm = np.array([np.sin(th), 0, np.cos(th)])
                x = np.cross(y, nrm)
                x /= np.linalg.norm(x)
                m = np.eye(4)
                m[:3, :3] = np.stack([x, y, np.cross(x, y)], 1)
                m[:3, 3] = pts[k]
                loc = (inv_pel if k == 0 else np.linalg.inv(pw)) @ m
                nd = {"name": f"skirt_{ci}_{k + 1}", "rotation": _quat(loc), "translation": [float(v) for v in loc[:3, 3]]}
                nodes.append(nd)
                ni = len(nodes) - 1
                nodes[prev].setdefault("children", []).append(ni)
                joints.append(ni)
                ib_new.append(np.linalg.inv(m))
                prev, pw = ni, m
            # 끝 자리(천 길이)를 게임이 알게: 잎 뼈(무게 없음)
            nodes.append({"name": f"skirt_{ci}_end", "translation": [0.0, float(ln), 0.0]})
            nodes[prev].setdefault("children", []).append(len(nodes) - 1)
            joints.append(len(nodes) - 1)
            e = pw.copy()
            e[:3, 3] = pts[-1]
            ib_new.append(np.linalg.inv(e))
        per = len(heights)   # 줄마다 뼈 수(끝 포함)
        pel_j = jn.index("pelvis")
        for d, m in zip(data, cloth):
            v = d[1][m]
            if not len(v):
                continue
            a = np.mod(np.arctan2(v[:, 0] - c[0], v[:, 2] - c[2]), 2 * np.pi) / step - 0.5
            lo = np.floor(a).astype(int)
            f = a - lo
            f = f * f * (3 - 2 * f)
            c0, c1 = lo % CHAINS, (lo + 1) % CHAINS
            # 앞트임: 한가운데를 사이에 둔 두 줄은 서로 섞지 않는다(트인 옷만)
            front = (np.minimum(c0, c1) == 0) & (np.maximum(c0, c1) == CHAINS - 1)
            q = every[(np.abs(every[:, 0]) < 0.012) & (every[:, 1] < 0.75) & (every[:, 2] > c[2])]
            if len(q) < 4:
                f[front] = (v[front, 0] > 0).astype(float)
            drop = _smooth(ROOT_Y + 0.07, ROOT_Y - 0.09, v[:, 1])            # 0 허리 → 1 드리운 천
            low = _smooth(KNEE_Y + 0.1, KNEE_Y - 0.1, v[:, 1]) if long else np.zeros(len(v))
            W = np.stack([1 - drop, drop * (1 - low) * (1 - f), drop * (1 - low) * f, drop * low * (1 - f), drop * low * f], 1)
            one = 1 if long else 0
            I = np.stack([np.full(len(v), pel_j), n0 + c0 * per, n0 + c1 * per, n0 + c0 * per + one, n0 + c1 * per + one], 1)
            top = np.argsort(-W, 1)[:, :4]
            W, I = np.take_along_axis(W, top, 1), np.take_along_axis(I, top, 1)
            I[W < 1e-4] = 0
            d[2][m], d[3][m] = I, W / W.sum(1, keepdims=True)
        info = f"치마 뼈 {CHAINS}줄 × {per - 1}마디, 밑단 {hem:.2f}m, 꼭짓점 {len(every)}"
        ibs = np.concatenate([np.stack([np.linalg.inv(w1[i]) for i in joints[:n0]]), np.stack(ib_new)])
    else:
        ibs = np.stack([np.linalg.inv(w1[i]) for i in joints])
    if not len(every) and not shape:
        return f"{name}: {info}"
    # 천 속에 늘 가려지는 다리 살은 뺀다(움직일 때 천을 뚫고 살이 비치던 것 — 면도 줄어든다)
    mats = out.j.get("materials", [])
    for d in data:
        if len(every) and "skin" in mats[d[0].get("material", 0)].get("name", ""):
            y = d[1][:, 1]
            low = LEG_SKIN[0]
            if long and not _trousers(data, cloth, mats, jn):
                _high_boots(data, d, mats, w1, joints, jn)
                low = 0.17
                info += " · 목 긴 장화"
            hid = ((y > low) & (y < LEG_SKIN[1]) & (np.abs(d[1][:, 0]) < 0.3))[d[4]].all(1)
            if hid.any():
                keep = np.unique(d[4][~hid])
                at = np.full(len(y), -1)
                at[keep] = np.arange(len(keep))
                d[0]["indices"] = out.accessor(at[d[4][~hid]].astype(np.uint16 if len(keep) < 65535 else np.uint32).ravel(), 34963)
                for k in list(d[0]["attributes"]):
                    if k not in ("POSITION", "JOINTS_0", "WEIGHTS_0"):
                        d[0]["attributes"][k] = out.accessor(g.accessor(d[0]["attributes"][k])[keep], 34962)
                d[1], d[2], d[3] = d[1][keep], d[2][keep], d[3][keep]
                info += f" · 가린 살 면 {int(hid.sum())}개 뺌"
    # 긴 외투 속 바지는 다리 쪽으로 조여 천을 뚫지 않게 한다
    if len(every) and long:
        for d, m in zip(data, cloth):
            nm = mats[d[0].get("material", 0)].get("name", "")
            if "cloth" not in nm and "rags" not in nm:
                continue
            for s_ in ("l", "r"):
                a, b, e = (w1[joints[jn.index(f"{x}_{s_}")]][:3, 3] for x in ("thigh", "calf", "foot"))
                leg = np.isin(d[2], [jn.index(f"thigh_{s_}"), jn.index(f"calf_{s_}")])
                k = (d[3] * leg).sum(1) * (~np.resize(m, len(leg)) if len(m) == len(leg) else 1.0)
                y = d[1][:, 1]
                ax = np.where((y > b[1])[:, None], b + (a - b) * ((y - b[1]) / (a[1] - b[1]))[:, None],
                              e + (b - e) * ((y - e[1]) / (b[1] - e[1]))[:, None])
                k = k * _smooth(0.38, 0.5, y) * _smooth(1.0, 0.86, y) * 0.32
                d[1][:, [0, 2]] += ((ax - d[1]) * k[:, None])[:, [0, 2]]
    skin["inverseBindMatrices"] = out.accessor(ibs.transpose(0, 2, 1).reshape(-1, 16).astype(np.float32))
    for p, v, jt, wt, f in data:
        a = p["attributes"]
        add = p.pop("_add", None)
        if add:
            for k in [k for k in a if k not in ("POSITION", "JOINTS_0", "WEIGHTS_0")]:
                a[k] = out.accessor(np.r_[g.accessor(a[k]).astype(np.float32), add[k]], 34962)
            p["indices"] = out.accessor(f.astype(np.uint16 if len(v) < 65535 else np.uint32).ravel(), 34963)
        a["POSITION"] = out.accessor(v.astype(np.float32), 34962, minmax=True)
        a["JOINTS_0"] = out.accessor(jt.astype(np.uint8 if jt.max() < 256 else np.uint16), 34962)
        a["WEIGHTS_0"] = out.accessor(wt.astype(np.float32), 34962)
    out.write(path)
    from motion_forge import compact
    compact(path)
    return f"{name}: {info}" + (" · 체형 바꿈" if shape else "")


if __name__ == "__main__":
    for b in sys.argv[1:] or BODIES:
        print(rig(b))
