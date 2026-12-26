"""재로 굳은 사람 2단계: ash_people.gd가 낸 JSON을 받아 면을 줄이고, 옷 주름의 밝기를 꼭짓점 색으로 굽고, 흘러내린 재 더미를 붙여
assets/env/ash_*.glb로 쓴다. 옛 모델(ash_kit.py)은 옷도 얼굴도 없는 마네킹이라 가까이서 벌거벗은 인형으로 보였다.

python3 tools/assets/ash_people.py /tmp/ash    (필요: numpy, scipy, fast-simplification)
"""
import json
import math
import os
import struct
import sys

import fast_simplification
import numpy as np
from scipy.spatial import cKDTree

ENV = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'env')
TRIS = 5000
SINK = 0.04      # 재 더미에 잠기는 깊이(m)


def load(path):
    """몸 한 벌을 한 덩이로. 머리카락 카드는 성긴 끝을 뺀다."""
    V, C, T, n = [], [], [], 0
    for p in json.load(open(path)):
        v = np.array(p['pos'], float).reshape(-1, 3)
        b = np.array(p['bright'], float)
        t = np.array(p['tri'], int).reshape(-1, 3)
        if p['mat'].startswith('hair_') and 'alpha' in p:
            a = np.array(p['alpha'], float)
            t = t[a[t].mean(1) > .55]
        med = np.median(b) + 1e-3
        C.append(np.clip(.78 + .5 * (b / med - 1.0), .42, 1.0))
        V.append(v); T.append(t + n); n += len(v)
    V, C, T = np.concatenate(V), np.concatenate(C), np.concatenate(T)
    V = np.stack([-V[:, 2], V[:, 1], V[:, 0]], 1)      # 앞 +X → +Z(블렌더로는 -y)
    key, inv = np.unique(np.round(V, 4), axis=0, return_inverse=True)
    T = inv.reshape(-1)[T][:, ::-1]      # Godot은 시계 방향이 앞, glTF는 반대
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    return key, T, V, C


def normals(v, t):
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, t[:, k], f)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)


def box_uv(v, n):
    ax = np.abs(n).argmax(1)
    return np.where((ax == 0)[:, None], v[:, [2, 1]], np.where((ax == 1)[:, None], v[:, [0, 2]], v[:, [0, 1]]))


def pile(v, seed):
    """발치에 쌓인 재: 몸이 땅에 닿은 자리를 따라 낮게 퍼진 둔덕."""
    rng = np.random.default_rng(seed)
    low = v[v[:, 1] < .22][:, [0, 2]]
    mid = (low.min(0) + low.max(0)) / 2
    half = (low.max(0) - low.min(0)) / 2 + .16
    V, T, N = [], [], 22
    wob = 1 + .16 * np.interp(np.arange(N), np.arange(0, N + 2, 2), rng.uniform(-1, 1, N // 2 + 1))
    rings = ((0.0, .075), (.45, .07), (.75, .04), (1.0, -.03))
    V.append((mid[0], rings[0][1], mid[1]))
    for r, h in rings[1:]:
        for i in range(N):
            a = 2 * math.pi * i / N
            V.append((mid[0] + half[0] * r * wob[i] * math.cos(a), h + rng.uniform(-.012, .012), mid[1] + half[1] * r * wob[i] * math.sin(a)))
    for i in range(N):
        j = (i + 1) % N
        T.append((0, 1 + j, 1 + i))
        for k in range(2):
            a, b = 1 + k * N, 1 + (k + 1) * N
            T += [(a + i, a + j, b + i), (a + j, b + j, b + i)]
    return np.array(V), np.array(T)


def write(path, prims, mats):
    blob, views, accs = b'', [], []

    def acc(a, kind, target, ct=5126):
        nonlocal blob
        raw = a.tobytes()
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=len(raw), target=target))
        blob += raw + b'\0' * (-len(raw) % 4)
        d = dict(bufferView=len(views) - 1, componentType=ct, count=len(a), type=kind)
        if kind == 'VEC3' and not accs or kind == 'VEC3':
            d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        accs.append(d)
        return len(accs) - 1
    out = []
    for v, t, n, uv, c, mat in prims:
        at = dict(POSITION=acc(v.astype('<f4'), 'VEC3', 34962), NORMAL=acc(n.astype('<f4'), 'VEC3', 34962), TEXCOORD_0=acc(uv.astype('<f4'), 'VEC2', 34962))
        if c is not None:
            at['COLOR_0'] = acc((c if c.ndim == 2 else np.repeat(c[:, None], 3, 1)).astype('<f4'), 'VEC3', 34962)
        out.append(dict(attributes=at, indices=acc(t.astype('<u2').reshape(-1), 'SCALAR', 34963, 5123), material=mat))
    name = os.path.basename(path)[:-4]
    j = json.dumps(dict(asset=dict(version='2.0', generator='ash_people.py'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name=name, mesh=0)],
                        meshes=[dict(name=name, primitives=out)], materials=[dict(name=m) for m in mats], buffers=[dict(byteLength=len(blob))], bufferViews=views, accessors=accs)).encode()
    j += b' ' * (-len(j) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(blob)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(blob), b'BIN\0') + blob)


def main(src):
    for i, fn in enumerate(sorted(x for x in os.listdir(src) if x.startswith('ash_') and x.endswith('.json'))):
        v, t, rv, rc = load(os.path.join(src, fn))
        v2, t2 = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=TRIS, agg=4)
        v2 = v2.astype(float)
        _, k = cKDTree(rv).query(v2, k=6)
        col = rc[k].mean(1)
        low = np.percentile(v2[:, 1], .5)
        for a in (v2,):
            a[:, 1] -= low + SINK
        mid = (v2.min(0) + v2.max(0)) / 2
        v2[:, 0] -= mid[0]; v2[:, 2] -= mid[2]
        n = normals(v2, t2)
        col = np.clip(col * (.62 + .38 * np.clip(v2[:, 1] / .5, 0, 1)), .3, 1.0) if v2[:, 1].max() > .6 else col      # 아래로 갈수록 재에 묻혀 어둡다
        pv, pt = pile(v2, i)
        pn = normals(pv, pt)
        out = os.path.join(ENV, fn[:-5] + '.glb')
        write(out, [(v2, t2, n, box_uv(v2, n), col, 0), (pv, pt, pn, box_uv(pv, pn), None, 1)], ['ash_body', 'ash_pile'])
        print(fn, len(t), '->', len(t2), 'tri', len(v2), 'v', (v2.max(0) - v2.min(0)).round(2), os.path.getsize(out) // 1024, 'KB')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '/tmp/ash')
