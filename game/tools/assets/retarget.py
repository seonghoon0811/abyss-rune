"""다른 뼈대에서 만든 동작을 우리 사람 뼈대(UAL)로 옮기기(retarget).

두 뼈대는 뼈 이름·계층이 같지만(Quaternius 계열) 뼈마다 쉬는 자세의 국소 축이 조금씩 다르다(최대 약 30°).
국소 회전을 그대로 붙이면 팔·목이 틀어지므로, '쉬는 자세에서 세계 기준으로 얼마나 돌았나'를 옮긴다.

  원본 세계 회전  Gs(t) = Gs(부모, t) · Ls(t)
  세계 변화량     D(t)  = Gs(t) · Rs⁻¹           (Rs = 원본 쉬는 자세 세계 회전)
  대상 세계 회전  Gt(t) = D(t) · Rt               (Rt = 대상 쉬는 자세 세계 회전)
  대상 국소 회전  Lt(t) = Gt(부모, t)⁻¹ · Gt(t)

두 뼈대 모두 T자세이고 팔다리 방향 차이가 4° 안이라(쇄골·목만 10~17°) 이 방식으로 충분하다.
위치는 골반만 옮긴다(높이 비율로 맞춤). 나머지 뼈는 대상 뼈대의 길이를 그대로 쓴다.
쿼터니언은 glTF 순서 [x, y, z, w].
"""
from __future__ import annotations

import numpy as np

import glb


def qmul(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    x1, y1, z1, w1 = np.moveaxis(a, -1, 0)
    x2, y2, z2, w2 = np.moveaxis(b, -1, 0)
    return np.stack([w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2,
                     w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2,
                     w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2,
                     w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2], axis=-1)


def qinv(q: np.ndarray) -> np.ndarray:
    return q * np.array([-1.0, -1.0, -1.0, 1.0])


def _norm(q: np.ndarray) -> np.ndarray:
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def _parents(g: glb.GltfIn) -> dict[int, int]:
    par: dict[int, int] = {}
    for i, n in enumerate(g.j["nodes"]):
        for c in n.get("children", []):
            par[c] = i
    return par


def _rest_globals(g: glb.GltfIn) -> list[np.ndarray]:
    nodes = g.j["nodes"]
    par = _parents(g)
    out: list[np.ndarray | None] = [None] * len(nodes)

    def get(i: int) -> np.ndarray:
        if out[i] is None:
            r = np.array(nodes[i].get("rotation", [0, 0, 0, 1]), float)
            out[i] = qmul(get(par[i]), r) if i in par else r
        return out[i]

    for i in range(len(nodes)):
        get(i)
    return out  # type: ignore[return-value]


def _sample(times: np.ndarray, vals: np.ndarray, at: np.ndarray, interp: str, is_rot: bool) -> np.ndarray:
    if vals.shape[0] == 1:
        return np.repeat(vals[:1], at.shape[0], axis=0)
    if interp == "STEP":
        idx = np.clip(np.searchsorted(times, at, side="right") - 1, 0, len(times) - 1)
        return vals[idx]
    out = np.stack([np.interp(at, times, vals[:, k]) for k in range(vals.shape[1])], axis=-1)
    return _norm(out) if is_rot else out


def retarget(src: glb.GltfIn, dst: glb.GltfIn, anim_index: int = 0) -> tuple[np.ndarray, dict[str, np.ndarray],
                                                                                     dict[str, np.ndarray]]:
    """src 동작 하나를 dst 뼈대로 옮긴다. 돌려주는 것: (시간, 뼈 이름→국소 회전[T,4], 뼈 이름→국소 위치[T,3])."""
    anim = src.j["animations"][anim_index]
    sn, dn = src.j["nodes"], dst.j["nodes"]
    s_name = {i: n["name"].lower() for i, n in enumerate(sn)}
    d_index = {n["name"].lower(): i for i, n in enumerate(dn)}
    # 시간축: 가장 촘촘한 입력
    inputs = [src.accessor(anim["samplers"][c["sampler"]]["input"]) for c in anim["channels"]]
    times = max(inputs, key=len).astype(np.float64)
    times = times - times[0]
    T = len(times)
    # 원본 국소 회전·위치(채널이 없으면 쉬는 값)
    s_rot = {i: np.repeat(np.array([n.get("rotation", [0, 0, 0, 1])], float), T, axis=0) for i, n in enumerate(sn)}
    s_pos = {i: np.repeat(np.array([n.get("translation", [0, 0, 0])], float), T, axis=0) for i, n in enumerate(sn)}
    for c in anim["channels"]:
        smp = anim["samplers"][c["sampler"]]
        node, path = c["target"]["node"], c["target"]["path"]
        tin = src.accessor(smp["input"]).astype(np.float64)
        tin = tin - tin[0]
        vals = src.accessor(smp["output"]).astype(np.float64)
        interp = smp.get("interpolation", "LINEAR")
        if path == "rotation":
            s_rot[node] = _sample(tin, vals, times, interp, True)
        elif path == "translation":
            s_pos[node] = _sample(tin, vals, times, interp, False)
    # 원본 세계 회전
    s_par = _parents(src)
    s_glob: dict[int, np.ndarray] = {}

    def sg(i: int) -> np.ndarray:
        if i not in s_glob:
            s_glob[i] = qmul(sg(s_par[i]), s_rot[i]) if i in s_par else s_rot[i]
        return s_glob[i]

    rs = _rest_globals(src)
    rt = _rest_globals(dst)
    d_par = _parents(dst)
    # 대상 세계 회전: 같은 이름 뼈는 변화량을 옮기고, 없는 뼈(몸 메시·Armature 등)는 쉬는 값
    t_glob: dict[int, np.ndarray] = {}
    s_by_name = {v: k for k, v in s_name.items()}

    def tg(j: int) -> np.ndarray:
        if j not in t_glob:
            name = dn[j]["name"].lower()
            if name in s_by_name and name != "armature":
                i = s_by_name[name]
                delta = qmul(sg(i), qinv(rs[i]))
                t_glob[j] = _norm(qmul(delta, rt[j]))
            elif j in d_par:
                local = np.repeat(np.array([dn[j].get("rotation", [0, 0, 0, 1])], float), T, axis=0)
                t_glob[j] = qmul(tg(d_par[j]), local)
            else:
                t_glob[j] = np.repeat(rt[j][None, :], T, axis=0)
        return t_glob[j]

    rot: dict[str, np.ndarray] = {}
    pos: dict[str, np.ndarray] = {}
    for name, i in s_by_name.items():
        if name not in d_index or name == "armature":
            continue
        j = d_index[name]
        parent_g = tg(d_par[j]) if j in d_par else np.repeat(np.array([[0, 0, 0, 1.0]]), T, axis=0)
        local = _norm(qmul(qinv(parent_g), tg(j)))
        # 이웃한 열쇠끼리 부호를 맞춘다(보간할 때 먼 길로 돌지 않게)
        for k in range(1, T):
            if np.dot(local[k], local[k - 1]) < 0:
                local[k] = -local[k]
        rot[dn[j]["name"]] = local
    # 골반 위치: 쉬는 높이 비율로 맞춤(두 뼈대 모두 루트가 같은 방향)
    if "pelvis" in s_by_name and "pelvis" in d_index:
        i, j = s_by_name["pelvis"], d_index["pelvis"]
        hs = np.linalg.norm(sn[i].get("translation", [0, 0, 1]))
        ht = np.linalg.norm(dn[j].get("translation", [0, 0, 1]))
        pos[dn[j]["name"]] = s_pos[i] * (ht / max(hs, 1e-6))
    return times, rot, pos
