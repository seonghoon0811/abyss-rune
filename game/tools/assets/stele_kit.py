"""룬 비석 일곱(g1.3.675): 룬의 덩어리 윤곽을 깊게 파 넣은 돌판.

앞 판(rune_stone, ruins_kit)은 동그라미 하나에 같은 굵기의 획 여덟을 그어 멀리서 막대 사람으로 읽혔고,
스물일곱 지도 이백 곳에 같은 돌 하나가 섰다. 이제 비석마다 룬이 다르고 돌의 깨진 자리도 다르다.
새김은 선이 아니라 덩어리다: 룬의 윤곽 안쪽을 통째로 낮추고(위쪽 깊게, 아래쪽 얕게 = 끌이 지나간 방향),
조각과 조각 사이의 틈은 더 깊은 홈으로, 가운데 핵은 다시 볼록하게 남긴다. 가장 깊은 곳만 rune_glyph 재질이라
탁본한 뒤에는 그 홈만 달아오른다. 룬 모양 원본 = stele_runes/*.png(룬 특색 스레드의 꺼진 룬 그림: 밝기 + 투명도).
열두 룬 가운데 다섯은 뺐다: 파 놓으면 메아리는 선 사람 셋, 버팀은 해골, 사슬은 도마뱀, 질풍·휩쓸기는 얼룩으로 읽힌다.
살별(comet)은 그 글자를 주는 비석에만 쓴다(본 = comet_rune.py).
지도의 비석을 나눠 섞는 것 = tools/maps/stele_mix.py, 탁본할 비석 = InteractLooks.STELES.
앞은 -Y.

    python3 tools/assets/stele_kit.py [룬…]
"""
import math
import os
import random
import sys

import bpy  # noqa: F401 (bmesh·mathutils보다 먼저)
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
OUT = os.path.join(HERE, "..", "..", "assets", "env")
RUNES = ("lamp", "awaken", "bladewind", "hunt", "riposte", "runelight", "comet")
NU, NV = 150, 264          # 앞면 눈금(약 8mm). 다 지은 뒤 줄인다
WIDE, TALL, THICK = 1.16, 2.22, .34
DEEP = .062                # 가장 깊은 홈(m)
KEEP = 3600                # 남기는 삼각형
# 한 깊이로 파면 오려 낸 판처럼 보이는 룬: 깊은 자리(가로, 높이 m)와 거기서 멀수록 얕아지는 정도
TAPER = {"comet": (-.154, 1.124, .7)}


def soft(a, r):
    """네모 흐림 세 번(가우스에 가까움)."""
    for _ in range(3):
        for ax in (0, 1):
            p = np.pad(a, [(r + 1, r) if k == ax else (0, 0) for k in (0, 1)], mode="edge")
            c = np.cumsum(p, axis=ax)
            n = 2 * r + 1
            a = (np.take(c, range(n, c.shape[ax]), axis=ax) - np.take(c, range(0, c.shape[ax] - n), axis=ax)) / n
    return a


def carving(rune, cx, cz, size):
    """앞면 눈금마다 파낸 깊이(m)."""
    img = bpy.data.images.load(os.path.join(HERE, "stele_runes", rune + ".png"))
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    luma, mask = px[..., 0] * px[..., 3], px[..., 3]
    x = (np.arange(NU + 1) / NU - .5) * WIDE
    z = np.arange(NV + 1) / NV * TALL
    k = size / max(w, h)
    iu = np.round((x - cx) / k + w / 2).astype(int)
    iv = np.round((z - cz) / k + h / 2).astype(int)
    ok = ((iu >= 0) & (iu < w))[None, :] & ((iv >= 0) & (iv < h))[:, None]
    m = np.where(ok, mask[np.clip(iv, 0, h - 1)][:, np.clip(iu, 0, w - 1)], 0)
    lum = np.where(ok, luma[np.clip(iv, 0, h - 1)][:, np.clip(iu, 0, w - 1)], 0)
    m = np.clip((soft(m, 1) - .3) / .4, 0, 1)
    near = soft(m, 7)                                    # 윤곽에 가까울수록 작다
    rim = m * np.clip((.9 - near) / .12, 0, 1)          # 윤곽 바로 안쪽의 깊은 홈
    form = soft(lum, 3)
    gap = m * np.clip((.14 - form) / .035, 0, 1)          # 조각 사이의 어두운 틈
    rows = np.where(m.max(axis=1) > .5)[0]
    lo, hi = z[rows[0]], z[rows[-1]]
    slope = .45 + .55 * np.clip((z - lo) / (hi - lo), 0, 1)[:, None]    # 위쪽 벽이 높아 그늘이 고인다
    body = m * (.34 + .2 * np.clip(.42 - form, 0, .42))
    heat = np.clip(np.maximum(rim, gap * .95), 0, 1)                    # 탁본하면 달아오르는 곳은 깊은 골뿐이다. 넓은 바닥까지 달구면 덩어리 하나로 읽힌다
    cut = np.clip(np.maximum.reduce([body * (.6 + .6 * slope), rim * slope, gap * .95]), 0, 1)
    if rune in TAPER:
        tx, tz, fall = TAPER[rune]
        far = np.hypot(x[None, :] - tx, z[:, None] - tz)
        fade = 1 - fall * np.clip((far - .14) / .42, 0, 1)
        cut *= fade
        heat *= fade
    return DEEP * cut, heat


def slab(rune, seed):
    g = random.Random(seed)
    off = Vector((seed * 3.17, seed * 1.71, 0))

    def n(x, z, f, k=0.0):
        return noise.noise(Vector((x * f, z * f, k)) + off)
    lean, bite = g.uniform(-.16, .16), g.choice((-1, 1))
    bx, bz, br = bite * WIDE * .5, g.uniform(1.75, 2.15), g.uniform(.2, .34)     # 떨어져 나간 귀퉁이
    lx, lz, lr = -bite * WIDE * .5, g.uniform(.25, .6), g.uniform(.12, .2)
    cut, heat = carving(rune, 0, 1.3, .98)

    def edge(z, side):
        """돌판 옆선: 곧게 다듬었던 돌이 군데군데 떨어졌다."""
        x = side * (WIDE / 2 - .03 - .05 * max(0, n(side * 9, z, 2.3)) - .02 * n(side * 5, z, 9))
        for cx, cz, r in ((bx, bz, br), (lx, lz, lr)):
            if cx * side > 0 and abs(z - cz) < r:
                x -= side * math.sqrt(r * r - (z - cz) ** 2) * .55 * (1 + .3 * n(0, z, 11, 3))
        return x

    def top(x):
        """윗선: 둥글게 다듬지 않는다. 한쪽으로 비스듬히 부러진 자리."""
        return TALL * .95 + lean * x + .05 * n(x, 0, 3, 7) + .025 * abs(n(x, 0, 13, 5)) - .16 * max(0, abs(x) - .4) / .18

    bm = bmesh.new()
    sheets = []
    for back in (0, 1):
        s = []
        for j in range(NV + 1):
            z0 = TALL * j / NV
            a, b = edge(z0, -1), edge(z0, 1)
            r = []
            for i in range(NU + 1):
                x = a + (b - a) * i / NU
                z = min(z0, 1.9) if z0 <= 1.9 else 1.9 + (top(x) - 1.9) * (z0 - 1.9) / (TALL - 1.9)
                side = min(x - a, b - x, top(x) - z)
                chip = .05 * max(0, 1 - side / (.05 + .05 * max(0, n(x, z, 6, 2)))) ** 1.6      # 깨져 둥글어진 모서리
                y = THICK / 2 - chip - .012 * n(x, z, 3.2, 1 + back) - .004 * n(x, z, 17, 4 + back)
                if back:
                    y -= .03 * max(0, n(x, z, 2.1, 9))
                else:
                    # 눈금은 가로로 조금 눌리지만 새김은 제자리(곧은 눈금)에서 읽는다
                    u = min(NU, max(0, round((x / WIDE + .5) * NU)))
                    v = min(NV, max(0, round(z / TALL * NV)))
                    y -= cut[v, u]
                r.append(bm.verts.new((x, y if back else -y, z)))
            s.append(r)
        sheets.append(s)
    f, b = sheets
    for j in range(NV):
        for i in range(NU):
            bm.faces.new((f[j][i], f[j][i + 1], f[j + 1][i + 1], f[j + 1][i]))
            bm.faces.new((b[j][i + 1], b[j][i], b[j + 1][i], b[j + 1][i + 1]))
        bm.faces.new((f[j][0], f[j + 1][0], b[j + 1][0], b[j][0]))
        bm.faces.new((f[j + 1][NU], f[j][NU], b[j][NU], b[j + 1][NU]))
    for i in range(NU):
        bm.faces.new((f[NV][i], f[NV][i + 1], b[NV][i + 1], b[NV][i]))
        bm.faces.new((f[0][i + 1], f[0][i], b[0][i], b[0][i + 1]))
    return bm, cut, heat


def depth_at(cut, x, z):
    u = min(NU, max(0, round((x / WIDE + .5) * NU)))
    v = min(NV, max(0, round(z / TALL * NV)))
    return cut[v, u]


def depth_near(cut, x, z):
    return any(depth_at(cut, x + dx, z + dz) > DEEP * .04 for dx, dz in ((0, 0), (.02, 0), (-.02, 0), (0, .02), (0, -.02)))


def make(rune, name, seed):
    import weather
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm, cut, heat = slab(rune, seed)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    # 앞의 새김에 삼각형을 몰아준다: 값이 큰 곳부터 줄인다(뒤·옆 → 앞의 빈 돌 → 새김)
    vg = o.vertex_groups.new(name="keep")
    for v in me.vertices:
        front = v.co.y < -.02
        vg.add([v.index], (.02 if front and depth_near(cut, v.co.x, v.co.z) else .5 if front else 1.0), "REPLACE")
    d = o.modifiers.new("d", "DECIMATE")
    d.ratio = KEEP / (len(me.polygons) * 2)
    d.vertex_group = "keep"
    d.vertex_group_factor = 6
    d.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="d")
    o.vertex_groups.clear()
    for m in ("rune_slab", "rune_glyph"):
        me.materials.append(bpy.data.materials.new(m))
    uv = me.uv_layers.new()
    for p in me.polygons:
        c = p.center
        p.use_smooth = True
        p.material_index = 1 if c.y < 0 and (depth_at(heat, c.x, c.z) > .25 if rune in TAPER else depth_at(cut, c.x, c.z) > DEEP * .62) else 0
        a = max(range(3), key=lambda q: abs(p.normal[q]))
        for li in p.loop_indices:
            q = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (q[(a + 1) % 3] * .6, q[(a + 2) % 3] * .6)
    me.set_sharp_from_angle(angle=math.radians(38))
    weather.weather(o)
    # 파인 곳은 때가 끼어 어둡고, 새김을 두른 윗모서리는 닳아 밝다
    col = me.color_attributes["Col"]
    for i, q in enumerate(me.loops if col.domain == "CORNER" else me.vertices):
        v = me.vertices[q.vertex_index] if col.domain == "CORNER" else q
        if v.co.y > 0:
            continue
        t = depth_at(cut, v.co.x, v.co.z) / DEEP
        k = 1 - .5 * t
        if t < .1 and max(depth_at(cut, v.co.x + dx, v.co.z + dz) for dx, dz in ((.02, 0), (-.02, 0), (0, .02), (0, -.02))) > DEEP * .3:
            k = 1.3
        c = col.data[i].color
        col.data[i].color = (c[0] * k, c[1] * k, c[2] * k, 1 - depth_at(heat, v.co.x, v.co.z))         # 투명도 칸 = 탁본한 뒤 식은 정도(rune_rubbed)
    g = random.Random(seed + 50)
    me.transform(Matrix.Rotation(math.radians(-6), 4, "X") @ Matrix.Rotation(math.radians(g.uniform(-5, 5)), 4, "Y"))
    me.transform(Matrix.Translation((0, 0, -.12)))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_tangents=True, export_vertex_color="ACTIVE")
    print(name, rune, "삼각형", len(me.polygons), [round(v, 2) for v in o.dimensions])


if __name__ == "__main__":
    for i, r in enumerate(RUNES):
        if len(sys.argv) < 2 or r in sys.argv[1:]:
            make(r, "rune_stone" if i == 0 else "rune_stone_" + r, 11 + i)
