"""v3 얼굴 맞추기 공통: 곡선 다루기·투영·랜드마크 이동 계산. 편집기·무화면 양쪽에서 쓴다(unreal 은 함수 안에서만)."""
import json, math

TDIR = "C:/AbyssMH/Saved/Targets"
FIT = "C:/AbyssMH/Saved/Fit"

# 후보: 이름, 성별, {기준: 가중치}, 머리, 눈썹
CANDS = [
    ("M1", "m", {"mA": 0.6, "mB": 0.4}, "S_SideSweptFringe", "M_Natural"),
    ("M2", "m", {"mA": 0.4, "mB": 0.6}, "M_SideSweptFringe", "M_Fine"),
    ("F1", "f", {"fA": 0.6, "fB": 0.4}, "M_BobStraight", "M_Fine"),
    ("F2", "f", {"fA": 0.4, "fB": 0.6}, "L_Straight", "S_FlatThin"),
]


def eyes(curves):
    """눈꺼풀 곡선 _l / _r 의 가운데."""
    def c(side):
        pts = [p for n, cv in curves.items() if "eyelid" in n and n.endswith("_" + side) for p in cv]
        if not pts:
            raise RuntimeError(f"눈꺼풀 곡선 없음: {sorted(curves)}")
        return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
    return c("r"), c("l")   # 그림 왼쪽(인물 오른눈), 그림 오른쪽(인물 왼눈)


def resample(c, m=16):
    if len(c) < 2:
        return [tuple(c[0])] * m
    d = [0.0]
    for a, b in zip(c, c[1:]):
        d.append(d[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    T = d[-1] or 1.0
    out, j = [], 0
    for i in range(m):
        t = T * i / (m - 1)
        while j < len(d) - 2 and d[j + 1] < t:
            j += 1
        seg = (d[j + 1] - d[j]) or 1.0
        u = (t - d[j]) / seg
        out.append((c[j][0] + (c[j + 1][0] - c[j][0]) * u, c[j][1] + (c[j + 1][1] - c[j][1]) * u))
    return out


def align(curves, src_eyes, dst_eyes):
    (sl, sr), (dl, dr) = src_eyes, dst_eyes
    k = complex(dr[0] - dl[0], dr[1] - dl[1]) / complex(sr[0] - sl[0], sr[1] - sl[1])
    o, s0 = complex(*dl), complex(*sl)
    res = {}
    for n, cv in curves.items():
        res[n] = [(((complex(*p) - s0) * k + o).real, ((complex(*p) - s0) * k + o).imag) for p in cv]
    return res


def blended_target(targets, weights, our_eyes):
    acc = {}
    tot = sum(weights.values())
    for name, w in weights.items():
        cur = targets[name]
        for n, cv in align(cur, eyes(cur), our_eyes).items():
            r = resample(cv)
            a = acc.setdefault(n, [[0.0, 0.0, 0.0] for _ in r])
            for i, p in enumerate(r):
                a[i][0] += p[0] * w; a[i][1] += p[1] * w; a[i][2] += w
    return {n: [(a[0] / a[2], a[1] / a[2]) for a in v] for n, v in acc.items() if abs(v[0][2] - tot) < 1e-6}


def compare(ours, tgt):
    """같은 이름 곡선끼리: (우리 점, 차이) 와 눈 사이 거리로 나눈 평균 오차."""
    oe = eyes(ours)
    eye_d = math.hypot(oe[1][0] - oe[0][0], oe[1][1] - oe[0][1])
    diffs, err, per = {}, 0.0, {}
    common = [n for n in tgt if n in ours]
    for n in common:
        o = resample(ours[n])
        d = [(t[0] - p[0], t[1] - p[1]) for t, p in zip(tgt[n], o)]
        diffs[n] = (o, d)
        e = sum(math.hypot(*x) for x in d) / len(o) / eye_d
        per[n] = round(e, 4)
        err += e
    return diffs, err / max(len(common), 1), per, eye_d


def project_setup(cam):
    """cam: pos, center, fov, W, H, eye_mid → 투영 함수와 역투영 함수."""
    pos, center = cam["pos"], cam["center"]
    f = [center[i] - pos[i] for i in range(3)]
    fl = math.sqrt(sum(x * x for x in f)); f = [x / fl for x in f]
    r = [-f[1], f[0], 0.0]; rl = math.hypot(r[0], r[1]) or 1.0; r = [r[0] / rl, r[1] / rl, 0.0]
    u = [f[1] * r[2] - f[2] * r[1], f[2] * r[0] - f[0] * r[2], f[0] * r[1] - f[1] * r[0]]   # f x r = 위
    W, H = cam["W"], cam["H"]
    fpx = (W / 2) / math.tan(math.radians(cam["fov"]) / 2)

    def proj(v):
        q = [v[i] - pos[i] for i in range(3)]
        z = sum(q[i] * f[i] for i in range(3))
        return (W / 2 + sum(q[i] * r[i] for i in range(3)) / z * fpx,
                H / 2 - sum(q[i] * u[i] for i in range(3)) / z * fpx, z)

    def back(dx, dy, z):
        s = z / fpx
        wx, wy = dx * s, -dy * s
        return [r[i] * wx + u[i] * wy for i in range(3)]
    return proj, back


def lm_offset(lm, eye_mid):
    """랜드마크 공간 → 세계: 기본 얼굴에서 눈뼈 가운데 = 랜드마크 37·53 가운데 + (0.04,-1.82,0.39) (12-22 탐침)."""
    lmid = [(lm[37][i] + lm[53][i]) / 2 for i in range(3)]
    base = (0.04, -1.82, 0.39)
    return [eye_mid[i] - lmid[i] - base[i] for i in range(3)]


def landmark_moves(lm, cam, diffs, eye_d, gain):
    """랜드마크(세계 위치로 옮긴 것)를 사진에 투영 → 가까운 곡선 점 차이의 가중 평균 × gain 만큼 3D로."""
    proj, back = project_setup(cam)
    cloud = [(p, d) for n in diffs for p, d in zip(*diffs[n])]
    rad = 0.12 * eye_d
    idx, deltas, dmins = [], [], []
    for i, v in enumerate(lm):
        x, y, z = proj(v)
        if z <= 1:
            continue
        ws = dx = dy = 0.0
        dmin = 1e9
        for p, d in cloud:
            dd = math.hypot(p[0] - x, p[1] - y)
            dmin = min(dmin, dd)
            if dd < rad:
                w = math.exp(-(dd / (rad * 0.5)) ** 2)
                ws += w; dx += d[0] * w; dy += d[1] * w
        dmins.append(dmin)
        if ws < 1e-3:
            continue
        idx.append(i)
        deltas.append(back(dx / ws * gain, dy / ws * gain, z))
    dmins.sort()
    return idx, deltas, (dmins[len(dmins) // 2] / eye_d if dmins else None)
