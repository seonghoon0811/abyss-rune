"""구역마다 제 물건 하나(12-24, 기획서 29 「제 물건 규칙」).

이름은 다른데 놓인 것이 울타리·그루터기·바위뿐이던 구역에, 그곳에만 있는 물건(tools/assets/field_kit.py)을 먼저 놓는다.
다른 꾸밈보다 앞서 자리를 잡으므로 길에서 보이는 데에 서고, 뒤에 오는 것들이 비켜 선다. 이 물건을 다른 구역에 쓰지 말 것."""
import math
import random

from shapely.geometry import LineString, Point
from shapely.ops import unary_union

# 장 → 구역 → (물건, 놓을 수, 비워 둘 반지름 m)
OWN = {
    'ash_01': {'w_north': ('fd_dike', 6, 4.0), 'w_south': ('fd_fences', 6, 3.8), 'w_hunt': ('fd_blind', 5, 2.4), 'w_burn': ('fd_firebreak', 6, 3.8), 'w_east': ('fd_watchpit', 9, 3.4)},
    'ash_02': {'m_light': ('fd_mirror', 9, 1.9), 'm_wall': ('fd_crushed', 6, 3.3), 'm_reed': ('fd_boardwalk', 9, 3.7), 'm_cart': ('fd_sledge', 8, 3.0), 'm_past': ('fd_trough', 8, 3.2), 'm_farm': ('fd_debt', 8, 2.8)},
    'ash_03': {'n_ford': ('fd_ropeford', 6, 3.8), 'n_field': ('fd_reaped', 14, 4.0)},
    'ash_07': {'s_burn': ('fd_felled', 11, 3.7)},
    'ash_08': {'l_ferry': ('fd_jetty', 9, 3.8), 'l_low': ('fd_waterlift', 9, 3.3)},
    'ash_09': {'g_field': ('fd_seedpit', 14, 2.2), 'g_river': ('fd_fishweir', 9, 3.4)},
    'ash_10': {'p_cart': ('fd_harness', 1, 2.4), 'p_hill': ('fd_lookout', 2, 2.4), 'p_gleam': ('fd_rangepost', 4, 2.0)},
}
BIGGER = {'fd_boardwalk': 7.6, 'fd_jetty': 8.8, 'fd_waterlift': 7.3, 'fd_fishweir': 7.2, 'fd_trough': 6.4, 'fd_mirror': 2.8, 'fd_debt': 5.8, 'fd_watchpit': 6.2}      # 화면에서 작게 읽히던 것의 너비 m
AIR = 3.6                        # 앞을 갈대와 곡식이 덮지 않게 더 비우는 둘레
NEAR, DEEP = 11.0, 60.0          # 절반 넘게는 길에서 이만큼 안에, 나머지는 안쪽에


def place(s, clip, only=None, skip=None):
    plan = OWN.get(s.id)
    if not plan:
        return
    r = random.Random(f'own {s.id} {only}')                                    # 지도의 주사위를 건드리지 않는다
    ways = [(LineString(p), w / 2) for p, w, _, _ in s.roads.values()]
    spots = [m['at'] for m in s.markers if 'at' in m]                    # 사람·보상·이야기 자리는 비켜 선다
    seen = []
    for z in s.zones:                                                   # 먼저 적은 구역이 이긴다
        ground = z['poly'].buffer(0).difference(unary_union(seen)) if seen else z['poly'].buffer(0)
        seen.append(z['poly'].buffer(0))
        if z['id'] not in plan or z['id'] == skip or only and z['id'] != only:
            continue
        m, n, rad = plan[z['id']]
        rad *= 1.22 if m in BIGGER else 1
        air = AIR if ground.area > 14000 else 1.0
        ground = ground.intersection(clip)
        gap, put = math.sqrt(ground.area / n) * .8, []
        x0, y0, x1, y1 = ground.bounds
        for k in range(9000):
            if len(put) >= n:
                break
            if k % 1500 == 1499:
                gap *= .72                                              # 자리가 모자라면 조금씩 당긴다
            c = (r.uniform(x0, x1), r.uniform(y0, y1))
            p = Point(c)
            if any(math.dist(c, q) < gap for q in put) or not ground.contains(p.buffer(rad * .7)):
                continue
            d = min((w.distance(p) - h for w, h in ways), default=0)
            if d < rad + 1.2 or (len(put) < n * .6 and d > rad + NEAR) or d > DEEP or not s.free(c, rad + 1.4) or any(math.dist(c, q) < rad + 7 for q in spots):
                continue                                                # 둘레로 사람 하나가 돌아갈 만큼(1.4m) 비운다
            s.put(m, c, 45 + r.uniform(-24, 24), claim=rad + air, **({'w': BIGGER[m]} if m in BIGGER else {}))
            put.append(c)
        if not put:
            raise RuntimeError(f'{s.id} {z["name"]}: 제 물건 {m}을 놓을 자리가 없다')
        print(f'  제 물건 {s.id} {z["name"]}: {m} {len(put)}/{n}')
