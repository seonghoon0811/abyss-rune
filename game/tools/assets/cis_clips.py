"""얼음 갇힌 저수조의 이름 있는 적의 동작. creature_kit.build_frost_lamp가 부른다.

서리 등(fz_): 다리가 하나다. 언 사슬이 용수철처럼 휘었다 펴지며 뛴다 — 몸이 먼저 내려앉고, 갈고리가 늦게 떨어지고, 늘어진 유리 추는 더 늦게 따라온다.
  b 몸 옮김 [왼쪽, 위, 앞] · r 몸 [숙임, 왼쪽으로 돎, 왼쪽으로 기욺] · f 갈고리 [왼쪽, 위, 앞] · d 문 열림(도) · y 통째로 돎(도)
"""
import math

from mathutils import Matrix, Vector

import eater_clips
from cis_body import FOOT, HIP, LINKS
from rift_clips import _spin, _w
from rust_clips import _bake, _loc, _rows

REST = {"b": (0, -0.10, 0), "r": (0, 0, 0), "f": (0, 0, 0), "d": (0,), "y": (0,)}


def _hops(ts, ahead: float = 0.0, high: float = 0.62) -> list:
    """닿는 때 ts마다 한 번씩: 눌러 앉음 → 튀어 오름 → 갈고리부터 꽂힘."""
    out = [{"t": 0}]
    prev = 0.0
    for i, t in enumerate(ts):
        s = 1 if i % 2 else -1
        gap = t - prev
        sit = t - min(0.52, gap * 0.70)
        out += [{"t": sit, "b": (0, -0.46, -0.05), "r": (10, 10 * s, 0), "f": (0, 0, 0)}, {"t": sit + 0.12, "b": (0, 0.16, 0.08), "r": (-8, 0, 6 * s), "f": (0, 0.05, 0)},
                {"t": t - 0.20, "b": (0, high + 0.10, 0.06), "r": (4, -16 * s, -8 * s), "f": (0.05 * s, high + 0.16, 0.10)}, {"t": t - 0.05, "b": (0, 0.30, 0), "r": (12, 0, 0), "f": (0, 0.24, 0)},
                {"t": t, "b": (0, -0.10, 0), "r": (14, 0, 4 * s), "f": (0, 0, 0)}, {"t": t + 0.09, "b": (0, -0.44, 0), "r": (6, 0, 8 * s), "f": (0, 0, 0)}]
        prev = t + 0.09
    return out


CLIPS = {
    # 제자리에서 흔들리다 문이 저절로 열렸다 닫힌다
    "fz_idle": {"loop": True, "keys": [{"t": 0}, {"t": 0.8, "b": (0.05, -0.16, 0), "r": (3, 0, 7)}, {"t": 1.6, "b": (-0.05, -0.12, 0), "r": (0, 14, -6)}, {"t": 1.9, "d": (50,)}, {"t": 2.3, "d": (38,)}, {"t": 2.5, "d": (0,), "r": (4, 14, -2)}, {"t": 3.2, "stand": 1}]},
    # 통을 기울여 창으로 들여다본다
    "fz_look": {"keys": [{"t": 0}, {"t": 0.4, "b": (0.10, -0.24, 0.14), "r": (22, -26, 12)}, {"t": 0.8, "b": (-0.10, -0.24, 0.14), "r": (22, 26, -12)}, {"t": 1.2, "stand": 1}]},
    "fz_hop": {"keys": [*_hops((1.1, 1.85, 2.6)), {"t": 2.95, "b": (0, 0.02, 0), "r": (-6, 0, 0)}, {"t": 3.3, "stand": 1}]},
    # 서리 테두리: 문을 열고 천천히 돌며 냉기를 감아올림(~1.0) → 눌러 앉으며 문을 닫아 터뜨린다(1.3) → 언 채 선다
    "fz_ring": {"keys": [{"t": 0}, {"t": 0.3, "b": (0, -0.20, 0), "d": (70,), "r": (0, 0, 8), "y": (-60,)}, {"t": 0.75, "b": (0, 0.02, 0), "d": (84,), "r": (-8, 0, -8), "y": (150,)}, {"t": 1.12, "b": (0, 0.10, 0), "r": (-14, 0, 0), "y": (330,), "d": (84,)}, {"t": 1.3, "b": (0, -0.52, 0), "r": (16, 0, 0), "y": (360,), "d": (0,)}, {"t": 1.42, "b": (0, -0.48, 0), "r": (12, 0, 0), "y": (360,)}, {"t": 1.9, "b": (0, -0.30, 0), "r": (4, 0, 5), "y": (360,)}, {"t": 2.5, "stand": 1, "y": (360,)}]},
    # 언 빛줄기: 몸을 뒤로 젖혀 문을 열고(0.9) 오른쪽에서 왼쪽으로 세 번 쏜다(1.3 · 1.7 · 2.1). 쏠 때마다 뒤로 밀린다
    "fz_beam": {"keys": [{"t": 0}, {"t": 0.4, "b": (0, -0.30, -0.10), "r": (-10, -34, 0), "d": (20,)}, {"t": 0.9, "b": (0, -0.02, -0.12), "r": (-12, -34, 0), "d": (100,)}, {"t": 1.22, "b": (0, -0.04, -0.06), "r": (6, -34, 0)}, {"t": 1.3, "b": (0.06, 0, -0.22), "r": (-6, -34, 0)}, {"t": 1.55, "b": (0, -0.04, -0.06), "r": (6, -4, 0)}, {"t": 1.62, "r": (6, 0, 0)}, {"t": 1.7, "b": (0, 0, -0.24), "r": (-6, 0, 0)}, {"t": 1.95, "b": (0, -0.04, -0.06), "r": (6, 30, 0)}, {"t": 2.02, "r": (6, 34, 0)},
                         {"t": 2.1, "b": (-0.06, 0, -0.24), "r": (-8, 34, 0)}, {"t": 2.4, "d": (10,), "r": (4, 14, 0), "b": (0, -0.20, 0)}, {"t": 2.9, "stand": 1}]},
    # 제가 얼린 바닥에 미끄러짐: 갈고리가 앞으로 쭉 나가고 통이 뒤로 넘어가 바닥을 구른다
    "fz_slip": {"keys": [{"t": 0}, {"t": 0.12, "f": (0, 0.05, 0.42), "b": (0, -0.40, -0.12), "r": (-34, 0, 10)}, {"t": 0.30, "f": (0.1, 0.34, 0.74), "b": (0, -1.02, -0.20), "r": (-78, 0, 14)}, {"t": 0.42, "b": (0, -0.96, -0.24), "r": (-74, 0, 18)}, {"t": 0.8, "f": (-0.2, 0.42, 0.66), "b": (0.05, -1.02, -0.20), "r": (-80, 0, -14)}, {"t": 1.2, "f": (0.2, 0.36, 0.70), "b": (-0.05, -1.02, -0.20), "r": (-78, 0, 12)}, {"t": 1.6, "f": (0, 0.10, 0.45), "b": (0, -0.86, -0.12), "r": (-50, 0, 0)}, {"t": 1.9, "f": (0, 0, 0), "b": (0, -0.46, 0), "r": (12, 0, 0)}, {"t": 2.3, "stand": 1}]},
    "fz_reel": {"keys": [{"t": 0}, {"t": 0.1, "b": (0.08, -0.12, -0.24), "r": (-22, 18, 12), "d": (46,)}, {"t": 0.35, "b": (-0.04, -0.24, 0.05), "r": (8, -8, -10), "d": (12,)}, {"t": 0.85, "stand": 1}]},
    "fz_fall": {"keys": [{"t": 0}, {"t": 0.2, "b": (0, -0.30, 0), "r": (0, 0, 20)}, {"t": 0.6, "b": (0.30, -1.00, 0), "r": (0, 0, 84), "f": (-0.40, 0.10, 0), "d": (60,)}, {"t": 0.72, "b": (0.32, -0.94, 0), "r": (0, 0, 80)}, {"t": 0.9, "b": (0.32, -1.00, 0), "r": (0, 0, 84), "d": (90,)}]},
    "fz_kneel": {"loop": True, "from": {"b": (0.32, -1.00, 0), "r": (0, 0, 84), "f": (-0.40, 0.10, 0), "d": (90,)}, "keys": [{"t": 0}, {"t": 0.7, "d": (80,), "r": (2, 0, 82)}, {"t": 1.4, "stand": 1}]},
    # 끝: 두 번 짧게 뛰려다 사슬이 풀려 주저앉고, 통이 앞으로 기울어 문이 열린다
    "fz_end": {"keys": [{"t": 0}, {"t": 0.25, "b": (0, -0.40, 0), "r": (8, 0, 8)}, {"t": 0.42, "b": (0, 0.05, 0), "f": (0, 0.10, 0)}, {"t": 0.55, "b": (0, -0.42, 0), "f": (0, 0, 0), "r": (10, 0, -10)}, {"t": 0.95, "b": (0, -0.30, 0)}, {"t": 1.35, "b": (0, -0.86, 0.06), "r": (24, 0, 14), "f": (0, 0.04, -0.30), "d": (30,)}, {"t": 1.55, "b": (0, -1.00, 0.20), "r": (62, 0, 20), "f": (0, 0.06, -0.40), "d": (100,)}, {"t": 1.7, "b": (0, -0.95, 0.20), "r": (56, 0, 20)}, {"t": 1.9, "b": (0, -1.00, 0.20), "r": (62, 0, 20), "d": (92,)}, {"t": 2.7}]},
}
# 뜀 걸음: [한 번 뛰는 초, 높이, 숙임, 기욺, 갈고리가 앞서는 쪽 (왼쪽, 앞), 폭]
HOPS = {"fz_walk": (0.72, 0.20, 5, 0, (0, 1), 0.16), "fz_run": (0.56, 0.42, 14, 0, (0, 1), 0.26), "fz_back": (0.72, 0.18, -8, 0, (0, -1), 0.14), "fz_side_l": (0.66, 0.20, 0, 10, (1, 0), 0.14), "fz_side_r": (0.66, 0.20, 0, -10, (-1, 0), 0.14)}


def _pose(arm, k: dict, t: float) -> dict:
    bs = arm.data.bones
    r, off, c = _spin(*k["r"]), _w(k["b"]), bs["body"].head_local
    turn = Matrix.Rotation(math.radians(k["y"][0]), 3, "Z")
    r = turn @ r
    out = {"body": (_loc(arm, "body", r), bs["body"].matrix_local.to_3x3().inverted() @ off, None), "door": (_loc(arm, "door", Matrix.Rotation(math.radians(k["d"][0]), 3, "Z")), None, None)}
    lag = k.get("_lag", (0.0, 0.0))                                      # 유리 추: 몸이 빨라지는 쪽의 반대로 남는다
    sway = 5 * math.sin(math.tau * 0.9 * t)
    for s in ("l", "r"):
        out[f"drop_{s}"] = (_loc(arm, f"drop_{s}", r.inverted() @ Matrix.Rotation(math.radians(sway + lag[0]), 3, "X") @ Matrix.Rotation(math.radians(sway * 0.6 + lag[1]), 3, "Y")), None, None)
    hip = c + off + r @ (Vector((0, 0, HIP)) - c)
    foot = Vector((0, 0, FOOT)) + _w(k["f"])
    span = hip - foot
    full = HIP - FOOT
    slack = max(full * full - span.length_squared, 0.0)
    amp = 0.40 * math.sqrt(slack)                                         # 눌린 만큼 옆으로 휜다: 길이는 거의 그대로
    down = -span.normalized() if span.length > 1e-4 else Vector((0, 0, -1))
    side = (turn @ Vector((0.45, 1.0, 0))).normalized()
    side = (side - down * side.dot(down)).normalized()
    up = r @ Vector((0, 0, -1))

    def at(u: float) -> Vector:
        return hip.lerp(foot, u) + side * amp * (0.78 * math.sin(math.pi * u) + 0.42 * math.sin(math.tau * u)) + (up - down) * 0.12 * math.sin(math.pi * u) * (1 - u)
    for i in range(LINKS):
        p, q = at(i / LINKS), at((i + 1) / LINKS)
        d = (q - p)
        rot = Vector((0, 0, -1)).rotation_difference(d.normalized()).to_matrix()
        b = bs[f"c{i}"]
        out[f"c{i}"] = (_loc(arm, f"c{i}", rot), b.matrix_local.to_3x3().inverted() @ ((p + q) / 2 - rot @ ((b.head_local + b.tail_local) / 2 - b.head_local) - b.head_local), None)
    d = (at(1.0) - at(0.86)).normalized().lerp(Vector((0, 0, -1)), 0.55).normalized()
    b = bs["hook"]
    out["hook"] = (_loc(arm, "hook", turn @ Vector((0, 0, -1)).rotation_difference(d).to_matrix()), b.matrix_local.to_3x3().inverted() @ (foot - b.head_local), None)
    return out


def build(arm, action) -> None:
    for name, c in CLIPS.items():
        rows = _rows(c, REST)

        def at(t: float, rows=rows) -> dict:
            k = eater_clips._mix(rows, t, REST)
            old = eater_clips._mix(rows, max(t - 0.10, 0.0), REST)
            k["_lag"] = (max(min((k["b"][2] - old["b"][2]) * 160 + (k["b"][1] - old["b"][1]) * 60, 60), -60), max(min((k["b"][0] - old["b"][0]) * -160, 60), -60))
            return k
        _bake(arm, action, _pose, name, rows[-1][0], at)
    for name, (length, high, lean, roll, go, wide) in HOPS.items():
        def hop(t: float, length=length, high=high, lean=lean, roll=roll, go=go, wide=wide) -> dict:
            p = (t / length) % 1.0
            air = max(math.sin(math.pi * (p - 0.38) / 0.62), 0.0) if p > 0.38 else 0.0        # 0~0.38 바닥에서 눌림, 그 뒤 공중
            sit = math.sin(math.pi * p / 0.38) if p < 0.38 else 0.0
            f = 1 - 2 * p / 0.38 if p < 0.38 else -1 + 2 * (p - 0.38) / 0.62                   # 딛은 갈고리는 뒤로 밀리고, 공중에서 앞으로 나온다
            return {"b": [0, -0.10 - 0.30 * sit + high * air, 0], "r": [lean + 8 * sit - 5 * air, 0, roll], "f": [go[0] * wide * f, (high + 0.06) * air, go[1] * wide * f], "d": [6 * air], "y": [0], "_lag": (28 * sit - 26 * air + lean, -roll)}
        _bake(arm, action, lambda a, k, t, length=length: _pose(a, k, t / length / 0.9), name, length, hop)
