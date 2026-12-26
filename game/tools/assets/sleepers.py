"""봉인 앞에 누워 자는 사람들(sl_sleep, sl_sleep_b): ash_people.gd --sleep=… 가 낸 몸(마을 사람, 자는 자세, 옷 빛깔)을
여섯씩 나란히 눕혀 assets/env/에 쓴다. 옛 모델(last_kit.py)은 달걀 모양 천에 공을 얹은 것이라 사람으로 안 보였다.

python3 tools/assets/sleepers.py /tmp/sleep    (필요: numpy, scipy, fast-simplification)
"""
import json
import os
import sys

import fast_simplification
import numpy as np
from scipy.spatial import cKDTree

from ash_people import ENV, box_uv, normals, write

TRIS = 2600      # 한 사람. 한 화면에 쉰 명 안팎
GAP = 1.0
DYES = ((.62, .40, .24), (.34, .40, .50), (.55, .48, .36), (.46, .30, .26), (.38, .42, .30), (.60, .52, .44),
        (.36, .34, .40), (.64, .46, .30), (.42, .46, .44), (.50, .36, .30), (.40, .36, .30), (.52, .50, .56))      # 옷마다 물들인 빛깔
HIDE = (.30, .20, .13)      # 신과 가죽띠
DUST = .22       # 겉에 앉은 재


def load(path, dye):
    V, C, T, H, n = [], [], [], [], 0
    for p in json.load(open(path)):
        v, c = np.array(p['pos'], float).reshape(-1, 3), np.array(p['rgb'], float).reshape(-1, 3)
        t = np.array(p['tri'], int).reshape(-1, 3)
        if p['mat'].startswith('hair_'):
            t = t[np.array(p['alpha'], float)[t].mean(1) > .5]
        if p['mat'].startswith('head_'):
            H.append(v)
        if p['mat'].startswith('ppl_'):
            c = c * (HIDE if p['mat'][4:] in ('boots', 'leather', 'trim') else dye)
        V.append(v); C.append(c); T.append(t + n); n += len(v)
    V, C, T = np.concatenate(V), np.concatenate(C), np.concatenate(T)
    head = np.concatenate(H).mean(0) if H else V[V[:, 1].argmax()]
    ax = head[[0, 2]] - V[:, [0, 2]].mean(0)
    a = np.arctan2(ax[1], ax[0])      # 머리가 -z를 보게 돌린다
    r = -np.pi / 2 - a
    x, z = V[:, 0].copy(), V[:, 2].copy()
    V[:, 0], V[:, 2] = x * np.cos(r) - z * np.sin(r), x * np.sin(r) + z * np.cos(r)
    key, inv = np.unique(np.round(V, 4), axis=0, return_inverse=True)
    T = inv.reshape(-1)[T][:, ::-1]
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    v2, t2 = fast_simplification.simplify(key.astype(np.float32), T.astype(np.int32), target_count=TRIS, agg=4)
    v2 = v2.astype(float)
    _, k = cKDTree(V).query(v2, k=4)
    c = C[k].mean(1)
    n = normals(v2, t2)
    c = c * (1 - DUST * np.clip(n[:, 1:2], 0, 1)) + np.array([.13, .125, .115]) * DUST * np.clip(n[:, 1:2], 0, 1)
    v2[:, 1] -= np.percentile(v2[:, 1], .5) + .01
    lo, hi = v2.min(0), v2.max(0)
    v2[:, 0] -= (lo[0] + hi[0]) / 2; v2[:, 2] -= (lo[2] + hi[2]) / 2
    return v2, t2, n, c


def main(src):
    fs = sorted(f for f in os.listdir(src) if f.endswith('.json'))
    for name, group in (('sl_sleep', fs[:6]), ('sl_sleep_b', fs[6:12])):
        rng, V, T, N, C, k = np.random.default_rng(len(name)), [], [], [], [], 0
        for i, f in enumerate(group):
            v, t, n, c = load(os.path.join(src, f), DYES[fs.index(f) % len(DYES)])
            print(f, (v.max(0) - v.min(0)).round(2), len(t))
            v = v + [(i - 2.5) * GAP, 0, rng.uniform(-.14, .14)]
            V.append(v); T.append(t + k); N.append(n); C.append(c); k += len(v)
        v, t, n, c = (np.concatenate(q) for q in (V, T, N, C))
        write(os.path.join(ENV, name + '.glb'), [(v, t, n, box_uv(v, n), c, 0)], ['sleeper'])
        print(name, len(t), 'tri', os.path.getsize(os.path.join(ENV, name + '.glb')) // 1024, 'KB')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '/tmp/sleep')
