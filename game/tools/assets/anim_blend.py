"""두 달리기 동작을 걸음 박자를 맞춰 섞어 새 동작 하나로 굽는다(g1.3.35 대검 달리기).

가져온 달리기는 둘 다 우리 이동 빠르기(6.4m/s)에 맞지 않는다.
  - UAL1 Jog_Fwd_Loop: 제 속도 6.2m/s지만 엉덩이가 25cm 출렁이고 두 발이 다 뜬 시간이 66% → 통통 뛰는 「총총」 걸음
  - Mesh2Motion 장병기 달리기: 엉덩이 5cm·두 발 뜸 38%로 묵직하지만 제 속도 3.6m/s → 6.4m/s에선 초당 4.3걸음 종종걸음
  - UAL1 Sprint_Loop: 보폭 크고 몸을 숙이지만 제 속도 9.3m/s → 6.4m/s에선 초당 2걸음 느린 성큼 뛰기
그래서 묵직한 달리기(A)와 질주(B)를 한 걸음 주기 안에서 같은 박자(왼발 디딤)에 맞춰 섞는다.
섞은 고리 길이 = 두 길이를 같은 비율로 섞은 값 → 보폭·박자가 둘 사이(사람이 6m/s로 달릴 때 초당 약 2.9걸음).

  방법: 두 동작을 우리 뼈대로 옮긴(retarget) 뒤, 각자 왼발 앞볼(ball_l)이 가장 낮은 때(디딤 한가운데)를 위상 0으로 맞추고
        새 고리의 위상 p마다 A(p)·B(p)를 뼈별로 회전 보간(nlerp), 골반 위치는 선형 보간.
        골반 높이 출렁임은 bob 배율로 줄일 수 있다(평균 높이는 그대로).
쿼터니언은 glTF 순서 [x, y, z, w].
"""
from __future__ import annotations

import numpy as np

import glb
import retarget as R


def _qrot(q: np.ndarray, v: np.ndarray) -> np.ndarray:
    """q[T,4]로 v[T,3]을 돌린다."""
    u = q[..., :3]
    w = q[..., 3:4]
    t = 2.0 * np.cross(u, v)
    return v + w * t + np.cross(u, t)


def _sample_loop(times: np.ndarray, vals: np.ndarray, phase: np.ndarray, is_rot: bool) -> np.ndarray:
    """고리 동작을 위상(0~1, 넘어가면 감음)으로 뽑는다."""
    L = float(times[-1])
    at = np.mod(phase, 1.0) * L
    out = np.stack([np.interp(at, times, vals[:, k]) for k in range(vals.shape[1])], axis=-1)
    return R._norm(out) if is_rot else out


def _ball_height(base: glb.GltfIn, rot: dict[str, np.ndarray], pos: dict[str, np.ndarray], T: int,
                 bone: str = "ball_l") -> np.ndarray:
    """뼈대 앞으로 걸어(FK) 발 앞볼의 세계 높이[T]를 구한다."""
    nodes = base.j["nodes"]
    par = R._parents(base)
    idx = {n["name"]: i for i, n in enumerate(nodes)}
    chain = []
    j = idx[bone]
    while True:
        chain.append(j)
        if j not in par:
            break
        j = par[j]
    chain.reverse()
    g_rot = np.repeat(np.array([[0.0, 0.0, 0.0, 1.0]]), T, axis=0)
    g_pos = np.zeros((T, 3))
    for j in chain:
        name = nodes[j]["name"]
        t = pos[name] if name in pos else np.repeat(np.array([nodes[j].get("translation", [0, 0, 0])], float), T, axis=0)
        r = rot[name] if name in rot else np.repeat(np.array([nodes[j].get("rotation", [0, 0, 0, 1])], float), T, axis=0)
        g_pos = g_pos + _qrot(g_rot, t)
        g_rot = R.qmul(g_rot, r)
    return g_pos[:, 1]


def _contact_phase(base: glb.GltfIn, times: np.ndarray, rot: dict, pos: dict) -> float:
    """왼발 앞볼이 땅에 붙어 있는 구간의 한가운데 위상(0~1)."""
    n = 96
    ph = np.arange(n) / n
    r = {k: _sample_loop(times, v, ph, True) for k, v in rot.items()}
    p = {k: _sample_loop(times, v, ph, False) for k, v in pos.items()}
    h = _ball_height(base, r, p, n)
    low = h < h.min() + 0.03
    # 감긴 고리에서 붙어 있는 구간의 원형 평균
    ang = ph[low] * 2.0 * np.pi
    return float(np.mod(np.arctan2(np.sin(ang).mean(), np.cos(ang).mean()) / (2.0 * np.pi), 1.0))


def trim_loop(times: np.ndarray, rot: dict, pos: dict, t0: float, t1: float, frames: int = 40,
              fade: float = 0.25) -> tuple[np.ndarray, dict[str, np.ndarray], dict[str, np.ndarray]]:
    """고리가 아닌 동작(들어가기·나오기가 붙은 무릎 꿇고 고치기 등)에서 가운데 [t0, t1](0~1) 구간만 떼어 고리로(g1.3.40).
    끝 fade 비율 동안 첫 자세 쪽으로 서서히 섞어 이음매에서 튀지 않게 한다."""
    L = float(times[-1])
    ph = t0 + (t1 - t0) * np.arange(frames + 1) / frames
    k0 = int(frames * (1.0 - fade))
    wts = np.clip((np.arange(frames + 1) - k0) / max(1, frames - k0), 0.0, 1.0)[:, None]
    out_r: dict[str, np.ndarray] = {}
    for name, v in rot.items():
        q = R._norm(np.stack([np.interp(ph * L, times, v[:, k]) for k in range(v.shape[1])], axis=-1))
        sign = np.where(np.sum(q * q[:1], axis=-1, keepdims=True) < 0.0, -1.0, 1.0)
        q = R._norm(q * (1.0 - wts) + q[:1] * sign * wts)
        for k in range(1, len(q)):
            if np.dot(q[k], q[k - 1]) < 0:
                q[k] = -q[k]
        out_r[name] = q
    out_p: dict[str, np.ndarray] = {}
    for name, v in pos.items():
        p = np.stack([np.interp(ph * L, times, v[:, k]) for k in range(v.shape[1])], axis=-1)
        out_p[name] = p * (1.0 - wts) + p[:1] * wts
    return (ph - t0) * L, out_r, out_p


def blend(base: glb.GltfIn, a: tuple, b: tuple, w: float, frames: int = 30,
          bob: float = 1.0, fixed_len: bool = False) -> tuple[np.ndarray, dict[str, np.ndarray], dict[str, np.ndarray]]:
    """a·b = (원본 GltfIn, 동작 번호). w = b 비율(0~1). 돌려주는 것은 retarget()과 같은 (시간, 회전, 위치).
    fixed_len = 길이·박자는 a 그대로(g1.3.40 망치질 = 곡괭이질 박자에 서기를 섞어 휘두름만 작게)."""
    ta, ra, pa = R.retarget(a[0], base, a[1])
    tb, rb, pb = R.retarget(b[0], base, b[1])
    ca = _contact_phase(base, ta, ra, pa)
    cb = _contact_phase(base, tb, rb, pb)
    L = float(ta[-1]) if fixed_len else float(ta[-1]) * (1.0 - w) + float(tb[-1]) * w
    ph = np.arange(frames + 1) / frames            # 마지막 열쇠 = 첫 열쇠(고리)
    times = ph * L
    rot: dict[str, np.ndarray] = {}
    for name in set(ra) | set(rb):
        qa = _sample_loop(ta, ra[name], ph + ca, True) if name in ra else None
        qb = _sample_loop(tb, rb[name], ph + cb, True) if name in rb else None
        if qa is None or qb is None:
            rot[name] = qa if qb is None else qb
            continue
        sign = np.where(np.sum(qa * qb, axis=-1, keepdims=True) < 0.0, -1.0, 1.0)
        q = R._norm(qa * (1.0 - w) + qb * sign * w)
        for k in range(1, len(q)):
            if np.dot(q[k], q[k - 1]) < 0:
                q[k] = -q[k]
        rot[name] = q
    pos: dict[str, np.ndarray] = {}
    nodes = base.j["nodes"]
    idx = {n["name"]: i for i, n in enumerate(nodes)}
    par = R._parents(base)
    rest_g = R._rest_globals(base)
    for name in set(pa) & set(pb):
        v = _sample_loop(ta, pa[name], ph + ca, False) * (1.0 - w) + _sample_loop(tb, pb[name], ph + cb, False) * w
        if bob != 1.0:
            # 세계 위(+Y)를 부모 공간으로 옮겨 그 방향 출렁임만 줄인다
            j = idx[name]
            pr = rest_g[par[j]] if j in par else np.array([0.0, 0.0, 0.0, 1.0])
            up = _qrot(R.qinv(pr)[None, :], np.array([[0.0, 1.0, 0.0]]))[0]
            h = v @ up
            v = v + np.outer((h - h.mean()) * (bob - 1.0), up)
        pos[name] = v
    return times, rot, pos
