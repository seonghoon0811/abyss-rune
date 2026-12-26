"""동작 대장간(g1.3.127~): 주인공 동작 묶음(hero_m.glb) 안의 동작을 코드로 다듬어 새 동작을 굽는다.

성훈 님 12-21 「거기서 너가 더 다듬고 코드로 구성하고 만들고 추가하는 작업까지 완료」 — 가져온 동작을 그대로 붙이지 않고,
다리·골반은 한 동작에서, 상체는 다른 동작에서 가져와 잇고, 두 팔은 '손이 갈 자리'(IK)로, 몸통은 '몇 도 비틀기'로 덧짠다.

  Clip           : times[T] + rot{뼈: [T,4]} + pos{뼈: [T,3]} (모든 뼈를 같은 시간 격자로 맞춘 판)
  load(name)     : hero_m.glb의 동작을 30fps 격자로 읽음(채널 없는 뼈 = 쉬는 자세)
  seg / speed / cat / hold / loopify : 자르기·빠르기·잇기(섞기)·한 자세 멈춤·고리 이음매 맞추기
  splice(a, b, bones) : a에 b의 뼈들을 덮어씀(시간은 비율로 맞춤)
  turn(c, bone, keys) : 몸 기준(모델 공간) 축으로 뼈를 돌림 — keys = [(t, (x°, y°, z°))], 사이는 부드럽게
  move(c, bone, keys) : 뼈 위치(골반 등)를 더함
  reach(c, side, keys, pole) : 손목이 갈 자리(모델 공간 m)로 두 뼈 IK, keys = [(t, (x, y, z), 무게)]
  grip(c, side, src, t)      : 손의 세계 방향을 다른 동작의 그 순간 손 방향으로(무기 쥔 손목 각)
  write(clips)   : 이름 → Clip을 hero_m.glb에 넣는다(같은 이름은 바꿈)

모델 공간 = 'root' 뼈의 부모 공간. 축은 axes()로 확인(앞·위·오른쪽). 쿼터니언은 glTF 순서 [x, y, z, w].
"""
from __future__ import annotations

import copy
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402
import retarget as R  # noqa: E402
from build_assets import _add_tracks  # noqa: E402

HERO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters", "hero_m.glb")
FPS = 30.0
## 등불 지팡이 자루(위 = 등불 쪽)를 오른손 뼈 국소 방향으로(g1.3.384): 주먹 구멍(새끼 → 검지 뿌리)에서 손가락 쪽으로 15°
## 기운 쥠 — 자루가 새끼 쪽 손바닥 아래에서 들어가 엄지·검지 사이로 나온다. character_model.gd CLASS_WEAPONS lamp_staff rot (0, 0, -15)과 짝.
## 옛 값 (0.052, -0.707, 0.705)은 주먹 구멍에서 60° 비껴 자루가 손가락을 사선으로 뚫고 지나 「손을 지팡이 옆에 갖다 붙인」 꼴이었다.
STAFF_UP = (-0.0214, 0.4974, 0.8673)
_BASE: glb.GltfIn | None = None


def base() -> glb.GltfIn:
    global _BASE
    if _BASE is None:
        _BASE = glb.GltfIn(HERO)
    return _BASE


# ------------------------------------------------------------------ 쿼터니언

def qmul(a, b):
    return R.qmul(a, b)


def qinv(q):
    return R.qinv(q)


def qnorm(q):
    return R._norm(q)


def qrot(q, v):
    u = q[..., :3]
    w = q[..., 3:4]
    t = 2.0 * np.cross(u, v)
    return v + w * t + np.cross(u, t)


def qaxis(axis, deg):
    axis = np.asarray(axis, float)
    axis = axis / np.linalg.norm(axis)
    h = np.radians(deg) * 0.5
    return np.concatenate([axis * np.sin(h), [np.cos(h)]])


def qeuler(xyz_deg):
    """모델 공간 회전: 먼저 y(돌아보기), 그다음 x(숙이기), 그다음 z(옆 기울기)."""
    x, y, z = xyz_deg
    return qmul(qaxis([0, 0, 1], z), qmul(qaxis([1, 0, 0], x), qaxis([0, 1, 0], y)))


def qfrom_to(a, b):
    """a 방향을 b 방향으로 돌리는 최소 회전([T,3] → [T,4])."""
    a = a / np.linalg.norm(a, axis=-1, keepdims=True)
    b = b / np.linalg.norm(b, axis=-1, keepdims=True)
    c = np.cross(a, b)
    d = np.sum(a * b, axis=-1, keepdims=True)
    q = np.concatenate([c, 1.0 + d], axis=-1)
    bad = (1.0 + d[..., 0]) < 1e-6
    if np.any(bad):
        q[bad] = np.array([0.0, 1.0, 0.0, 0.0])
    return qnorm(q)


def qslerp(a, b, w):
    """[T,4] 둘을 무게 w[T]로 잇는다(nlerp, 같은 반구)."""
    w = np.asarray(w, float).reshape(-1, 1)
    d = np.sum(a * b, axis=-1, keepdims=True)
    b = np.where(d < 0, -b, b)
    return qnorm(a * (1 - w) + b * w)


# ------------------------------------------------------------------ 동작 자료

class Clip:
    def __init__(self, times, rot, pos):
        self.times = np.asarray(times, float)
        self.rot = rot
        self.pos = pos

    @property
    def T(self) -> int:
        return len(self.times)

    @property
    def length(self) -> float:
        return float(self.times[-1])

    def copy(self) -> "Clip":
        return Clip(self.times.copy(), {k: v.copy() for k, v in self.rot.items()}, {k: v.copy() for k, v in self.pos.items()})


def _nodes():
    return base().j["nodes"]


def _skel() -> list[str]:
    nodes = _nodes()
    return [nodes[i]["name"] for i in base().j["skins"][0]["joints"]]


def _parent_names() -> dict[str, str]:
    par = R._parents(base())
    nodes = _nodes()
    return {nodes[c]["name"]: nodes[p]["name"] for c, p in par.items()}


def _rest(name: str):
    n = _nodes()[{m["name"]: i for i, m in enumerate(_nodes())}[name]]
    return np.array(n.get("rotation", [0, 0, 0, 1]), float), np.array(n.get("translation", [0, 0, 0]), float)


def names() -> list[str]:
    return [a["name"] for a in base().j.get("animations", [])]


def load(name: str, path: str = "") -> Clip:
    """동작 하나. path = 다른 묶음(motion_bank.glb·life_moves.glb)에서 꺼낼 때."""
    g = glb.GltfIn(path) if path else base()
    anim = next(a for a in g.j["animations"] if a["name"] == name)
    nodes = g.j["nodes"]
    chans = {}
    L = 0.0
    for ch in anim["channels"]:
        s = anim["samplers"][ch["sampler"]]
        t = g.accessor(s["input"]).astype(float)
        v = g.accessor(s["output"])
        v = v / 32767.0 if v.dtype == np.int16 else v.astype(float)   # 묶음 파일은 회전을 짧은 정수로 담는다
        if v.ndim == 1:
            v = v.reshape(len(t), -1)
        chans[(nodes[ch["target"]["node"]]["name"], ch["target"]["path"])] = (t, v)
        L = max(L, float(t[-1]))
    T = max(2, int(round(L * FPS)) + 1)
    times = np.linspace(0.0, L, T)
    rot, pos = {}, {}
    for b in _skel():
        r0, p0 = _rest(b)
        if (b, "rotation") in chans:
            t, v = chans[(b, "rotation")]
            rot[b] = R._sample(t, v, times, "LINEAR", True) if len(t) > 1 else np.repeat(v[:1], T, 0)
        else:
            rot[b] = np.repeat(r0[None], T, 0)
        if (b, "translation") in chans:
            t, v = chans[(b, "translation")]
            pos[b] = R._sample(t, v, times, "LINEAR", False) if len(t) > 1 else np.repeat(v[:1], T, 0)
        else:
            pos[b] = np.repeat(p0[None], T, 0)
    return Clip(times, rot, pos)


def _resample(c: Clip, at: np.ndarray) -> Clip:
    rot = {b: R._sample(c.times, v, at, "LINEAR", True) for b, v in c.rot.items()}
    pos = {b: R._sample(c.times, v, at, "LINEAR", False) for b, v in c.pos.items()}
    return Clip(at - at[0], rot, pos)


def seg(c: Clip, t0: float, t1: float) -> Clip:
    t1 = min(t1, c.length)
    T = max(2, int(round((t1 - t0) * FPS)) + 1)
    return _resample(c, np.linspace(t0, t1, T))


def speed(c: Clip, k: float) -> Clip:
    """k배 빠르게(길이 1/k)."""
    out = c.copy()
    out.times = c.times / k
    return _resample(out, np.linspace(0, out.length, max(2, int(round(out.length * FPS)) + 1)))


def warp(c: Clip, keys: list[tuple[float, float]]) -> Clip:
    """시간 휘기: keys = [(새 시간, 원래 시간)] 꺾은선. 감기를 늘이고 내려치기를 짧게 하는 데 쓴다."""
    nt = np.array([k[0] for k in keys], float)
    ot = np.array([k[1] for k in keys], float)
    T = max(2, int(round(nt[-1] * FPS)) + 1)
    new_times = np.linspace(0, nt[-1], T)
    src_t = np.interp(new_times, nt, ot)
    out = _resample(c, src_t)
    out.times = new_times
    return out


def hold(c: Clip, t: float, length: float) -> Clip:
    i = int(np.argmin(np.abs(c.times - t)))
    T = max(2, int(round(length * FPS)) + 1)
    return Clip(np.linspace(0, length, T), {b: np.repeat(v[i:i + 1], T, 0) for b, v in c.rot.items()},
                {b: np.repeat(v[i:i + 1], T, 0) for b, v in c.pos.items()})


def cat(a: Clip, b: Clip, blend: float = 0.1) -> Clip:
    """a 끝과 b 처음을 blend초 겹쳐 섞으며 잇는다."""
    nb = int(round(blend * FPS))
    nb = max(0, min(nb, a.T - 1, b.T - 1))
    rot, pos = {}, {}
    w = _smooth(np.linspace(0, 1, nb)) if nb > 0 else np.zeros(0)
    for k in a.rot:
        mid = qslerp(a.rot[k][a.T - nb:], b.rot[k][:nb], w) if nb else np.zeros((0, 4))
        rot[k] = np.concatenate([a.rot[k][:a.T - nb], mid, b.rot[k][nb:]])
        midp = (a.pos[k][a.T - nb:] * (1 - w[:, None]) + b.pos[k][:nb] * w[:, None]) if nb else np.zeros((0, 3))
        pos[k] = np.concatenate([a.pos[k][:a.T - nb], midp, b.pos[k][nb:]])
    T = len(rot["pelvis"])
    return Clip(np.arange(T) / FPS, rot, pos)


def loopify(c: Clip, blend: float = 0.2) -> Clip:
    """고리 동작의 끝을 처음으로 섞어 이음매를 없앤다(마지막 blend초)."""
    out = c.copy()
    n = max(2, min(int(round(blend * FPS)), c.T - 1))
    w = _smooth(np.linspace(0, 1, n))
    for k in out.rot:
        out.rot[k][-n:] = qslerp(c.rot[k][-n:], np.repeat(c.rot[k][:1], n, 0), w)
        out.pos[k][-n:] = c.pos[k][-n:] * (1 - w[:, None]) + c.pos[k][:1] * w[:, None]
    return out


def splice(a: Clip, b: Clip, bones: list[str], weight: float = 1.0, b_time: str = "ratio") -> Clip:
    """a에 b의 뼈들(bones)을 덮어쓴다. b_time = ratio(길이 비율로 맞춤) | same(같은 초, 넘치면 마지막) | loop(감음)."""
    out = a.copy()
    if b_time == "ratio":
        at = a.times / max(a.length, 1e-6) * b.length
    elif b_time == "loop":
        at = np.mod(a.times, b.length)
    else:
        at = np.minimum(a.times, b.length)
    bb = _resample(b, at)
    for k in bones:
        out.rot[k] = qslerp(a.rot[k], bb.rot[k], np.full(a.T, weight)) if weight < 1 else bb.rot[k].copy()
        if k == "pelvis":
            out.pos[k] = a.pos[k] * (1 - weight) + bb.pos[k] * weight
    return out


# ------------------------------------------------------------------ 몸 갈래

ARM_L = ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]
ARM_R = ["clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
FINGERS_L = [b for b in ["index_01_l", "index_02_l", "index_03_l", "middle_01_l", "middle_02_l", "middle_03_l", "pinky_01_l",
                         "pinky_02_l", "pinky_03_l", "ring_01_l", "ring_02_l", "ring_03_l", "thumb_01_l", "thumb_02_l", "thumb_03_l"]]
FINGERS_R = [b.replace("_l", "_r") for b in FINGERS_L]
SPINE = ["spine_01", "spine_02", "spine_03", "neck_01", "Head"]
UPPER = SPINE + ARM_L + ARM_R + FINGERS_L + FINGERS_R
LEGS = ["pelvis", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]


# ------------------------------------------------------------------ FK / 덧짜기

def fk(c: Clip):
    """모든 뼈의 모델 공간 회전·위치(dict 뼈 → [T,4]·[T,3])."""
    par = _parent_names()
    G, P = {}, {}
    for b in _skel():   # skin joints는 부모가 앞에 온다(확인: root → pelvis → …)
        p = par.get(b)
        if p is None or p not in G:
            G[b] = c.rot[b].copy()
            P[b] = c.pos[b].copy()
        else:
            G[b] = qnorm(qmul(G[p], c.rot[b]))
            P[b] = P[p] + qrot(G[p], c.pos[b])
    return G, P


def _smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def _keys_curve(times: np.ndarray, keys: list, dim: int) -> np.ndarray:
    """[(t, 값...)] → times마다 부드럽게 이은 값[T, dim]. 처음·끝 밖은 붙잡음."""
    kt = np.array([k[0] for k in keys], float)
    kv = np.array([np.atleast_1d(k[1]) for k in keys], float).reshape(len(keys), dim)
    out = np.zeros((len(times), dim))
    for i, t in enumerate(times):
        if t <= kt[0]:
            out[i] = kv[0]
        elif t >= kt[-1]:
            out[i] = kv[-1]
        else:
            j = int(np.searchsorted(kt, t) - 1)
            f = _smooth((t - kt[j]) / max(kt[j + 1] - kt[j], 1e-6))
            out[i] = kv[j] * (1 - f) + kv[j + 1] * f
    return out


def turn(c: Clip, bone: str, keys: list) -> Clip:
    """bone을 모델 공간 축으로 돌린다: keys = [(t, (x°, y°, z°))]. 자식들도 따라 돈다."""
    out = c.copy()
    G, _ = fk(c)
    par = _parent_names()[bone]
    ang = _keys_curve(c.times, keys, 3)
    q = np.stack([qeuler(a) for a in ang])
    Gn = qmul(q, G[bone])
    out.rot[bone] = qnorm(qmul(qinv(G[par]), Gn))
    return out


def turn_spread(c: Clip, bones: list[str], keys: list) -> Clip:
    """여러 뼈(몸통 셋 등)에 같은 회전을 나눠 준다(각자 1/n)."""
    k2 = [(t, tuple(np.asarray(v, float) / len(bones))) for t, v in keys]
    for b in bones:
        c = turn(c, b, k2)
    return c


def move(c: Clip, bone: str, keys: list) -> Clip:
    """bone 위치에 모델 공간 이동(m)을 더한다(골반 낮추기·앞으로 내딛기). 부모 회전을 거꾸로 걸어 국소로 바꿈."""
    out = c.copy()
    G, _ = fk(c)
    par = _parent_names().get(bone)
    d = _keys_curve(c.times, keys, 3)
    if par is not None and par in G:
        d = qrot(qinv(G[par]), d)
    out.pos[bone] = c.pos[bone] + d
    return out


def reach(c: Clip, side: str, keys: list, pole=(0.0, -1.0, -1.0), keep_hand: bool = True) -> Clip:
    """손목(hand_*)을 keys의 자리로: keys = [(t, (x, y, z), 무게 0~1)]. pole = 팔꿈치가 향할 모델 공간 방향.
    keep_hand = 손의 모델 공간 방향을 IK 전 그대로(무기 쥔 각 유지)."""
    s = side
    up, lo, hd = f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}"
    return _ik(c, up, lo, hd, f"clavicle_{s}", keys, pole, keep_hand)


def _ik(c: Clip, up: str, lo: str, hd: str, par_up: str, keys: list, pole, keep_hand: bool) -> Clip:
    G, P = fk(c)
    tgt = _keys_curve(c.times, [(k[0], k[1]) for k in keys], 3)
    w = _keys_curve(c.times, [(k[0], k[2]) for k in keys], 1)[:, 0]
    S, E, W = P[up], P[lo], P[hd]
    a = np.linalg.norm(E - S, axis=-1)
    b = np.linalg.norm(W - E, axis=-1)
    dvec = tgt - S
    d = np.clip(np.linalg.norm(dvec, axis=-1), np.abs(a - b) + 1e-3, a + b - 1e-3)
    dirn = dvec / np.maximum(np.linalg.norm(dvec, axis=-1, keepdims=True), 1e-6)
    Tt = S + dirn * d[:, None]
    pv = np.broadcast_to(np.asarray(pole, float), S.shape)
    n = pv - np.sum(pv * dirn, -1, keepdims=True) * dirn
    n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
    cosA = np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1)
    sinA = np.sqrt(1 - cosA * cosA)
    E2 = S + dirn * (a * cosA)[:, None] + n * (a * sinA)[:, None]
    q1 = qfrom_to(E - S, E2 - S)
    Gu = qnorm(qmul(q1, G[up]))
    W1 = E2 + qrot(q1, W - E)
    q2 = qfrom_to(W1 - E2, Tt - E2)
    Gl = qnorm(qmul(q2, qmul(q1, G[lo])))
    out = c.copy()
    Lu = qnorm(qmul(qinv(G[par_up]), Gu))
    Ll = qnorm(qmul(qinv(Gu), Gl))
    out.rot[up] = qslerp(c.rot[up], Lu, w)
    out.rot[lo] = qslerp(c.rot[lo], Ll, w)
    if keep_hand:
        G2, _ = fk(out)
        Lh = qnorm(qmul(qinv(G2[lo]), G[hd]))
        out.rot[hd] = qslerp(out.rot[hd], Lh, w)
    return out


def grip(c: Clip, side: str, src: Clip, t_src: float, weight_keys=None) -> Clip:
    """손(hand_*)의 모델 공간 방향을 src 동작 t_src 순간의 손 방향으로(활 쥔 손목·지팡이 쥔 손목)."""
    hd, lo = f"hand_{side}", f"lowerarm_{side}"
    Gs, _ = fk(src)
    i = int(np.argmin(np.abs(src.times - t_src)))
    G, _ = fk(c)
    tgt = np.repeat(Gs[hd][i:i + 1], c.T, 0)
    L = qnorm(qmul(qinv(G[lo]), tgt))
    w = np.ones(c.T) if weight_keys is None else _keys_curve(c.times, weight_keys, 1)[:, 0]
    out = c.copy()
    out.rot[hd] = qslerp(c.rot[hd], L, w)
    return out


def copy_fingers(c: Clip, side: str, src: Clip, t_src: float) -> Clip:
    """손가락 쥔 모양을 src 그 순간 것으로(활 줌통 감싸기 등)."""
    i = int(np.argmin(np.abs(src.times - t_src)))
    out = c.copy()
    for b in (FINGERS_L if side == "l" else FINGERS_R):
        out.rot[b] = np.repeat(src.rot[b][i:i + 1], c.T, 0)
    return out


def where(c: Clip, bone: str, t: float):
    """그 순간 뼈의 모델 공간 위치(손이 갈 자리 잡을 때 기준점)."""
    _, P = fk(c)
    i = int(np.argmin(np.abs(c.times - t)))
    return P[bone][i]


def axes() -> dict:
    """모델 공간 축 확인: 쉬는 자세 대신 서기(idle) 첫 프레임에서 앞(발끝 방향)·위·왼쪽."""
    c = load("idle")
    _, P = fk(c)
    up = P["Head"][0] - P["pelvis"][0]
    left = P["upperarm_l"][0] - P["upperarm_r"][0]
    fwd = np.cross(left, up)
    f = lambda v: np.round(v / np.linalg.norm(v), 3)
    return {"up": f(up), "left": f(left), "fwd": f(fwd), "pelvis": np.round(P["pelvis"][0], 3), "head": np.round(P["Head"][0], 3)}


# ------------------------------------------------------------------ 굽기

def write(clips: dict[str, Clip], out_path: str | None = None) -> None:
    """out_path 없음 = hero_m.glb에 넣음(같은 이름은 바꿈). out_path = 이 동작들만 든 임시 glb(새 무기 — 12-24):
    godot -s res://tools/anim/kit_moves.gd -- <out_path> res://assets/characters/moves_<무기>.res 로 동작 묶음에 옮긴다
    (무기마다 따로 된 묶음이라 여러 스레드가 동시에 구워도 hero_m.glb를 같이 고치지 않음)."""
    g = base()
    out = glb.GlbOut()
    out.j = copy.deepcopy(g.j)
    out.blob = bytearray(g.bin)
    if out_path:
        out.j["animations"] = []
    else:
        out.j["animations"] = [a for a in out.j.get("animations", []) if a["name"] not in clips]
    name_to_node = {n["name"]: i for i, n in enumerate(out.j["nodes"])}
    for name, c in clips.items():
        rot = {b: v.astype(np.float32) for b, v in c.rot.items()}
        pos = {b: v.astype(np.float32) for b, v in c.pos.items() if b in ("pelvis", "root")}
        n = _add_tracks(out, name_to_node, name, c.times, rot, pos)
        print(f"  {name}: {c.length:.2f}초 트랙 {n}")
    dst = out_path or HERO
    out.write(dst)
    print("동작", len(out.j["animations"]), "개 →", os.path.normpath(dst), f"{os.path.getsize(dst) / 1e6:.1f} MB")


# ------------------------------------------------------------------ 고리(달리기) 다루기

def _contact(c: Clip, bone: str = "ball_l") -> float:
    """왼발 앞볼이 땅에 붙은 구간 한가운데 위상(0~1)."""
    _, P = fk(c)
    h = P[bone][:, 1]
    low = h < h.min() + 0.03
    ph = (c.times / c.length)[low] * 2 * np.pi
    return float(np.mod(np.arctan2(np.sin(ph).mean(), np.cos(ph).mean()) / (2 * np.pi), 1.0))


def blend_loops(a: Clip, b: Clip, w: float, bob: float = 1.0, frames: int = 30) -> Clip:
    """두 고리 동작을 왼발 디딤에 맞춰 w(b 비율)로 섞는다. 길이도 같은 비율로. bob = 골반 위아래 출렁임 배율."""
    ca, cb = _contact(a), _contact(b)
    L = a.length * (1 - w) + b.length * w
    ph = np.arange(frames + 1) / frames
    A = _resample(a, np.mod(ph + ca, 1.0) * a.length)
    B = _resample(b, np.mod(ph + cb, 1.0) * b.length)
    rot = {k: qslerp(A.rot[k], B.rot[k], np.full(len(ph), w)) for k in a.rot}
    pos = {k: A.pos[k] * (1 - w) + B.pos[k] * w for k in a.pos}
    out = Clip(ph * L, rot, pos)
    if bob != 1.0:
        G, P = fk(out)
        h = P["pelvis"][:, 1]
        out = move(out, "pelvis", [(t, (0.0, (hh - h.mean()) * (bob - 1.0), 0.0)) for t, hh in zip(out.times, h)])
    for k in out.rot:   # 고리 이음매: 끝 = 처음
        out.rot[k][-1] = out.rot[k][0]
        out.pos[k][-1] = out.pos[k][0]
    return out


def hold_staff(c: Clip, staff_keys: list, side_keys: list, bend: float = 0.4) -> Clip:
    """오른손이 등불 지팡이를 쥔 손목(g1.3.384). 손목을 펴고(손가락 = 아래팔 연장) 아래팔을 비틀어 자루를 staff_keys 쪽에
    가장 가깝게 한 자세와, 자루를 staff_keys에 딱 맞춘 자세(손가락은 side_keys 쪽) 사이를 bend만큼 섞는다.
    딱 맞추기만 하면 손목이 60~80° 꺾였다(사람 손목은 쥔 채 20~30°). 그래서 지팡이 기울기는 팔 자세를 따라가고,
    팔을 흔들면 지팡이도 팔째 흔들린다 — 세우고 싶으면 손을 들어 아래팔을 눕힌다."""
    _, P = fk(c)
    fa = P["hand_r"] - P["lowerarm_r"]
    fa = fa / np.linalg.norm(fa, axis=1, keepdims=True)
    nat = orient(c, "hand_r", (0.0, 1.0, 0.0), [(t, tuple(fa[i])) for i, t in enumerate(c.times)], STAFF_UP, staff_keys)
    exact = orient(c, "hand_r", STAFF_UP, staff_keys, (0.0, 1.0, 0.0), side_keys)
    out = c.copy()
    a, b = nat.rot["hand_r"], exact.rot["hand_r"]
    b = np.where(np.sum(a * b, -1, keepdims=True) < 0, -b, b)
    out.rot["hand_r"] = qslerp(a, b, np.full(c.T, bend))
    return copy_fingers(out, "r", load("m_staff_combo"), 0.0)   # 손가락 = 작가 지팡이 동작의 쥔 손(맨주먹보다 느슨히 감쌈)


STAFF_BOTTOM = -1.27   ## 등불 지팡이 물미 끝(지팡이 국소 +Y, 쥐는 자리 = 원점) — class_weapons.lamp_staff와 같게(g1.3.386)


def _grip_r():
    """오른손 국소 쥐는 자리(주먹 구멍 가운데) — Godot CharacterModel._hand_frame·archery._hand_frame과 같은 셈."""
    pi, pp, pm = _rest("index_01_r")[1], _rest("pinky_01_r")[1], _rest("middle_01_r")[1]
    axis = (pi - pp) / np.linalg.norm(pi - pp)
    f = pm / np.linalg.norm(pm)
    fwd = f - axis * f.dot(axis)
    fwd /= np.linalg.norm(fwd)
    flat = np.cross(fwd, axis)
    flat /= np.linalg.norm(flat)
    return pm * 0.89 - flat * 0.023 - axis * 0.016


def staff_ends(c: Clip):
    """그 동작 내내 지팡이 쥔 자리·자루 방향(위 끝 쪽)·물미 끝(모델 공간)."""
    G, P = fk(c)
    g = P["hand_r"] + qrot(G["hand_r"], np.repeat(_grip_r()[None], c.T, 0))
    ax = qrot(G["hand_r"], np.repeat(np.asarray(STAFF_UP, float)[None], c.T, 0))
    return g, ax, g + ax * STAFF_BOTTOM


def staff_clear(c: Clip, floor: float = 0.0, pole=(-0.6, -1.0, -0.3)) -> Clip:
    """지팡이 물미가 땅(floor) 밑으로 들어가는 장면만 오른손을 그만큼 들어 올린다(지팡이 방향 그대로, g1.3.386).
    쥐는 자리를 가슴 높이로 올리자(물미가 손 아래 1.27m) 손을 낮추는 기술 동작에서 물미가 땅 밑 35cm까지 들어갔다 —
    땅을 긋는 동작은 끝이 땅에 닿은 채로, 꽂는 동작은 땅 위에서 멈춘다."""
    for _ in range(3):
        _, P = fk(c)
        _, _, b = staff_ends(c)
        p = np.clip(floor - b[:, 1], 0.0, None)
        if p.max() < 0.004:
            break
        n = len(p)
        q = np.array([p[max(0, i - 3):i + 4].max() for i in range(n)])          # 앞뒤 0.1초로 넓혀
        k = np.array([1, 2, 3, 2, 1], float) / 9.0
        q = np.convolve(np.pad(q, 2, mode="edge"), k, mode="valid")           # 부드럽게
        w = np.clip(q / 0.015, 0.0, 1.0)
        tgt = P["hand_r"] + np.stack([np.zeros(n), q + 0.004 * (q > 0), np.zeros(n)], 1)
        c = reach(c, "r", [(t, tuple(tgt[i]), float(w[i])) for i, t in enumerate(c.times)], pole=pole, keep_hand=True)
    return c


def damp(c: Clip, bones: list[str], k: float) -> Clip:
    """뼈들의 흔들림을 평균 자세 쪽으로 k(0 = 그대로, 1 = 멈춤)만큼 줄인다(뛰며 팔 흔들기 줄이기)."""
    out = c.copy()
    for b in bones:
        q = c.rot[b]
        q = np.where(np.sum(q * q[:1], -1, keepdims=True) < 0, -q, q)
        mean = qnorm(q.mean(axis=0, keepdims=True))
        out.rot[b] = qslerp(q, np.repeat(mean, c.T, 0), np.full(c.T, k))
    return out


def ground_speed(c: Clip) -> float:
    """제자리 달리기의 땅 속도(m/s): 디딘 발 앞볼이 뒤로 밀리는 빠르기(디딤 구간 중앙값)."""
    _, P = fk(c)
    out = []
    for bone in ("ball_l", "ball_r"):
        h = P[bone][:, 1]
        z = P[bone][:, 2]
        v = -np.gradient(z, c.times)
        low = h < h.min() + 0.03
        out.extend(v[low])
    return float(np.median(out))


def _mat2q(m):
    """[T,3,3] 회전 행렬 → [T,4]."""
    out = np.zeros((m.shape[0], 4))
    for i, r in enumerate(m):
        tr = r[0, 0] + r[1, 1] + r[2, 2]
        if tr > 0:
            s = np.sqrt(tr + 1.0) * 2
            out[i] = [(r[2, 1] - r[1, 2]) / s, (r[0, 2] - r[2, 0]) / s, (r[1, 0] - r[0, 1]) / s, 0.25 * s]
        elif r[0, 0] > r[1, 1] and r[0, 0] > r[2, 2]:
            s = np.sqrt(1.0 + r[0, 0] - r[1, 1] - r[2, 2]) * 2
            out[i] = [0.25 * s, (r[0, 1] + r[1, 0]) / s, (r[0, 2] + r[2, 0]) / s, (r[2, 1] - r[1, 2]) / s]
        elif r[1, 1] > r[2, 2]:
            s = np.sqrt(1.0 + r[1, 1] - r[0, 0] - r[2, 2]) * 2
            out[i] = [(r[0, 1] + r[1, 0]) / s, 0.25 * s, (r[1, 2] + r[2, 1]) / s, (r[0, 2] - r[2, 0]) / s]
        else:
            s = np.sqrt(1.0 + r[2, 2] - r[0, 0] - r[1, 1]) * 2
            out[i] = [(r[0, 2] + r[2, 0]) / s, (r[1, 2] + r[2, 1]) / s, 0.25 * s, (r[1, 0] - r[0, 1]) / s]
    return qnorm(out)


def _frame(a, b):
    a = a / np.linalg.norm(a, axis=-1, keepdims=True)
    c = np.cross(a, b)
    c = c / np.linalg.norm(c, axis=-1, keepdims=True)
    b2 = np.cross(c, a)
    return np.stack([a, b2, c], axis=-1)   # 열 = 축


def orient(c: Clip, bone: str, local_a, keys_a: list, local_b, keys_b: list, weight_keys=None) -> Clip:
    """bone의 국소 축 local_a가 모델 공간 방향 keys_a를, local_b가 keys_b 쪽(수직 성분)을 향하게 돌린다.
    활: 손 국소 +Z = 활 위 끝, +Y = 화살 나가는 쪽(아래팔 연장) — bow_aim에서 잰 값."""
    G, _ = fk(c)
    par = _parent_names()[bone]
    da = _keys_curve(c.times, keys_a, 3)
    db = _keys_curve(c.times, keys_b, 3)
    la = np.repeat(np.asarray(local_a, float)[None], c.T, 0)
    lb = np.repeat(np.asarray(local_b, float)[None], c.T, 0)
    Mw = _frame(da, db)
    Ml = _frame(la, lb)
    Rm = np.einsum("tij,tkj->tik", Mw, Ml)
    Gt = _mat2q(Rm)
    L = qnorm(qmul(qinv(G[par]), Gt))
    w = np.ones(c.T) if weight_keys is None else _keys_curve(c.times, weight_keys, 1)[:, 0]
    out = c.copy()
    out.rot[bone] = qslerp(c.rot[bone], L, w)
    return out


def arrow_dir(c: Clip, t: float):
    """활: 그 순간 화살이 나갈 방향(시위 손 → 활 손), 모델 공간 단위 벡터."""
    _, P = fk(c)
    i = int(np.argmin(np.abs(c.times - t)))
    d = P["hand_l"][i] - P["hand_r"][i]
    return d / np.linalg.norm(d)


def aim_at(c: Clip, t: float, want, keys_w=None, bones=("spine_01", "spine_02", "spine_03"), dir_fn=arrow_dir) -> Clip:
    """t 순간 화살 방향이 want(모델 공간)를 향하도록 몸통을 좌우(y)·위아래(x)로 돌린다. keys_w = [(t, 무게)]."""
    d = dir_fn(c, t)
    want = np.asarray(want, float) / np.linalg.norm(want)
    yaw = np.degrees(np.arctan2(want[0], want[2]) - np.arctan2(d[0], d[2]))
    yaw = (yaw + 180) % 360 - 180
    pitch = np.degrees(np.arcsin(-want[1]) - np.arcsin(-d[1]))
    kw = keys_w or [(0.0, 1.0)]
    keys = [(tt, (pitch * w, yaw * w, 0.0)) for tt, w in kw]
    for _ in range(2):   # 한 번 더 — 축 사이 섞임 보정
        c = turn_spread(c, list(bones), keys)
        d = dir_fn(c, t)
        yaw = (np.degrees(np.arctan2(want[0], want[2]) - np.arctan2(d[0], d[2])) + 180) % 360 - 180
        pitch = np.degrees(np.arcsin(-want[1]) - np.arcsin(-d[1]))
        keys = [(tt, (pitch * w, yaw * w, 0.0)) for tt, w in kw]
    return c


def retime(c: Clip, length: float) -> Clip:
    return speed(c, c.length / length)


def plant(before: Clip, after: Clip, sides=("l", "r")) -> Clip:
    """골반을 옮긴 뒤에도 발이 원래 자리에 붙어 있게(다리 IK, 무릎은 앞으로). before = 옮기기 전."""
    _, Pb = fk(before)
    out = after
    for s in sides:
        tgt = Pb[f"foot_{s}"]
        keys = [(t, tuple(tgt[i]), 1.0) for i, t in enumerate(after.times)]
        side = 1.0 if s == "l" else -1.0
        out = _ik(out, f"thigh_{s}", f"calf_{s}", f"foot_{s}", "pelvis", keys, (0.15 * side, 0.0, 1.0), True)
    return out


def sink(c: Clip, keys: list) -> Clip:
    """골반을 keys만큼 옮기고 발은 땅에 붙여 둔다(무릎이 굽음) — move + plant."""
    return plant(c, move(c, "pelvis", keys))


def alive(c: Clip, t0: float, t1: float, amp: float = 1.0, hz: float = 1.4, fade: float = 0.1) -> Clip:
    """서 있는 끝자세(t0~t1)에 숨·무게 내림을 작게 넣는다(g1.3.381). 손발이 0.3초 넘게 3cm도 안 움직이면 화면에서 굳어 보인다.
    골반 1.2cm 내려앉고 ±0.8cm 숨(발은 땅에 붙임) · 몸통 끄덕 ±2°·돌림 ±1.5° · 머리 ±2.5°. 처음·끝 fade초에 섞어 들고 남."""
    t = c.times
    w = _smooth((t - t0) / fade) * (1.0 - _smooth((t - (t1 - fade)) / fade))
    w = np.where((t < t0) | (t > t1), 0.0, w)
    ph = 2.0 * np.pi * hz * (t - t0)
    kp = [(float(x), (0.0, amp * w[i] * (-0.012 + 0.008 * np.sin(ph[i])), 0.0)) for i, x in enumerate(t)]
    ks = [(float(x), (amp * w[i] * 2.0 * np.sin(ph[i] + 0.6), amp * w[i] * 1.5 * np.sin(0.5 * ph[i]), 0.0)) for i, x in enumerate(t)]
    kh = [(float(x), (0.0, amp * w[i] * 2.5 * np.sin(0.5 * ph[i] + 1.0), 0.0)) for i, x in enumerate(t)]
    c = sink(c, kp)
    c = turn_spread(c, ["spine_01", "spine_02", "spine_03"], ks)
    return turn(c, "Head", kh)


HOLD_BONES = ["hand_l", "hand_r", "foot_l", "foot_r", "pelvis", "Head"]


def held(c: Clip, min_len: float = 0.3, tol: float = 0.03) -> list[tuple[float, float]]:
    """손·발·골반·머리가 min_len초 넘게 tol(m) 안에 머무는 구간들(굳은 자세 찾기, freeze 점검과 같은 셈)."""
    _, P = fk(c)
    X = np.stack([P[b] for b in HOLD_BONES], 1)
    T = c.T
    dt = c.length / max(T - 1, 1)
    w = max(2, int(round(min_len / dt)))
    out = []
    i = 0
    while i + w < T:
        if np.max(np.linalg.norm(X[i:i + w + 1] - X[i:i + w + 1].mean(0), axis=2)) < tol:
            j = i + w
            while j + 1 < T and np.max(np.linalg.norm(X[i:j + 2] - X[i:j + 2].mean(0), axis=2)) < tol:
                j += 1
            out.append((float(c.times[i]), float(c.times[j])))
            i = j + 1
        else:
            i += 1
    return out


def liven(c: Clip, amp: float = 2.0) -> Clip:
    """굳은 구간마다 alive를 건다(amp 2 = 골반 2.4cm 내려앉음·숨 ±1.6cm, 몸통 ±4°: 손이 3cm 넘게 움직여 굳음 점검을 넘음).
    굳은 데가 없으면 그대로(같은 동작을 다시 구워도 같은 결과)."""
    for t0, t1 in held(c):
        c = alive(c, t0, t1, amp)
    return c


def hip_yaw(c: Clip) -> np.ndarray:
    """엉덩이 정면 방향(°) — 위에서 본 각, 0 = 앞(+z), + = 왼쪽(+x)으로 돈 쪽. 이어진 값(한 바퀴 넘으면 ±360 넘게)."""
    _, P = fk(c)
    left = P["thigh_l"] - P["thigh_r"]
    return np.degrees(np.unwrap(np.arctan2(-left[:, 2], left[:, 0])))


def face(c: Clip, keys: list) -> Clip:
    """엉덩이가 keys = [(t, 원하는 °)] 곡선을 따라 보게 골반을 세로축으로 돌린다(다리·윗몸이 함께 돎, g1.3.181).
    작가 동작은 뿌리째 몸을 90°·한 바퀴씩 돌려 끝나는 것이 많아(uppercut −82°, heavy_c 한 바퀴), 게임에선 옆을 보고 서거나
    토막 이음매에서 몸이 확 돈다 — 엉덩이 방향을 매 프레임 원하는 곡선으로 덮어 판정 순간 앞을 보게 한다.
    윗몸·팔의 엉덩이 대비 비틀림은 그대로 남는다. 원하는 ° 도 이어진 값(−360 = 오른쪽으로 한 바퀴 돌아 다시 앞)."""
    y = hip_yaw(c)
    want = _keys_curve(c.times, keys, 1)[:, 0]
    d = want - y
    return turn(c, "pelvis", [(t, (0.0, float(d[i]), 0.0)) for i, t in enumerate(c.times)])


def compact(path: str = HERO) -> None:
    """쓰이지 않는 바이너리 조각(바뀐 동작의 옛 자료)을 걷어 내 파일을 다시 쓴다."""
    g = glb.GltfIn(path)
    j = copy.deepcopy(g.j)
    # 쓰이는 accessor만 남김(메시·스킨·동작)
    acc_used = set()
    for m in j.get("meshes", []):
        for p in m["primitives"]:
            acc_used.update(p.get("attributes", {}).values())
            if "indices" in p:
                acc_used.add(p["indices"])
            for t in p.get("targets", []):
                acc_used.update(t.values())
    for s_ in j.get("skins", []):
        if "inverseBindMatrices" in s_:
            acc_used.add(s_["inverseBindMatrices"])
    for an in j.get("animations", []):
        for sm in an["samplers"]:
            acc_used.add(sm["input"])
            acc_used.add(sm["output"])
    amap = {}
    accs = []
    for i in sorted(acc_used):
        amap[i] = len(accs)
        accs.append(j["accessors"][i])
    j["accessors"] = accs
    for m in j.get("meshes", []):
        for p in m["primitives"]:
            p["attributes"] = {k: amap[v] for k, v in p.get("attributes", {}).items()}
            if "indices" in p:
                p["indices"] = amap[p["indices"]]
            if "targets" in p:
                p["targets"] = [{k: amap[v] for k, v in t.items()} for t in p["targets"]]
    for s_ in j.get("skins", []):
        if "inverseBindMatrices" in s_:
            s_["inverseBindMatrices"] = amap[s_["inverseBindMatrices"]]
    for an in j.get("animations", []):
        for sm in an["samplers"]:
            sm["input"] = amap[sm["input"]]
            sm["output"] = amap[sm["output"]]
    used = set()
    for a in j.get("accessors", []):
        if "bufferView" in a:
            used.add(a["bufferView"])
        sp = a.get("sparse")
        if sp:
            used.add(sp["indices"]["bufferView"])
            used.add(sp["values"]["bufferView"])
    for im in j.get("images", []):
        if "bufferView" in im:
            used.add(im["bufferView"])
    out = glb.GlbOut()
    remap = {}
    views = []
    for i in sorted(used):
        v = g.j["bufferViews"][i]
        o = v.get("byteOffset", 0)
        data = g.bin[o:o + v["byteLength"]]
        out._align()
        nv = dict(v)
        nv["byteOffset"] = len(out.blob)
        out.blob += data
        remap[i] = len(views)
        views.append(nv)
    j["bufferViews"] = views
    for a in j.get("accessors", []):
        if "bufferView" in a:
            a["bufferView"] = remap[a["bufferView"]]
        sp = a.get("sparse")
        if sp:
            sp["indices"]["bufferView"] = remap[sp["indices"]["bufferView"]]
            sp["values"]["bufferView"] = remap[sp["values"]["bufferView"]]
    for im in j.get("images", []):
        if "bufferView" in im:
            im["bufferView"] = remap[im["bufferView"]]
    out.j = j
    out.write(path)
    global _BASE
    _BASE = None
    print("정리 →", f"{os.path.getsize(path) / 1e6:.1f} MB")
