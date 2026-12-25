"""걷는 곳 가장자리와 구덩이 둘레를 메우는 낱돌 셋을 다시(g1.3.675).

옛 rock_dark_a_lo·b_lo·rock_grey_lo는 손바닥만 한 광물 표본을 뜬 사진 모델(7~14cm)을 1~3m로 늘린 것이라, 번들거리는 검붉은 덩이와
매끈한 조약돌로 보였다. 들판 암반(field_rock)과 같은 돌로, 모나게 깨진 덩이 셋과 그 발치의 조각으로 짓는다. 이름은 그대로 둔다.

    python3 tools/assets/scree_kit.py
"""
import random
import os
import sys

import bpy  # noqa: F401 (bmesh보다 먼저)
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ember_kit import rock  # noqa: E402
from heap_kit import save  # noqa: E402

# 이름: 큰 덩이 [(자리, 반 크기, 깎은 횟수, 돌림, 기울기)] — 켜가 한쪽으로 기울어 서로 파고든다
PLAN = {
    "rock_dark_a_lo": [((-.1, .05, .22), (.7, .5, .3), 11, .15, .22), ((.22, -.12, .5), (.45, .38, .17), 10, -.2, .3), ((.62, .22, .12), (.26, .3, .2), 9, .9, -.2)],
    "rock_dark_b_lo": [((.12, .02, .42), (.42, .44, .56), 12, .4, .34), ((-.42, .1, .18), (.4, .42, .26), 10, -.25, -.2), ((.55, -.2, .1), (.24, .2, .16), 9, .2, .1)],
    "rock_grey_lo": [((-.38, .03, .28), (.4, .5, .36), 11, .1, -.24), ((.42, -.06, .22), (.38, .42, .3), 11, -.18, .3), ((.05, .42, .12), (.3, .2, .16), 9, .5, .1)],
}


def main():
    for k, (name, lumps) in enumerate(PLAN.items()):
        g, bm = random.Random(31 + k), bmesh.new()
        for i, (at, size, cuts, yaw, tilt) in enumerate(lumps):
            rock(bm, at, size, 400 + k * 20 + i, cuts, False, yaw, tilt)
        for i in range(4):                                            # 발치에 떨어진 조각
            s = g.uniform(.07, .14)
            rock(bm, (g.uniform(-.7, .7), g.choice((-1, 1)) * g.uniform(.42, .6), s * .5), (s * 1.3, s, s * .7), 500 + k * 20 + i, 7, False, g.uniform(0, 3), g.uniform(-.4, .4))
        save(name, [(bm, "field_rock", False)])


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    main()
