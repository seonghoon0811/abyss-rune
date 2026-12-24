"""아직 못 쓰는 무기의 새김 그림(assets/ui/weapon_marks.png, 128×9칸): 직업 문장(class_emblems)과 같은 굵은 흰 새김.
차례 = CharacterSlots.MARKS. python3 game/tools/ui/weapon_marks.py"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

S, K = 128, 8                 # 칸 · 크게 그려 줄이는 배수
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "weapon_marks.png")


class Pen:
    def __init__(self):
        self.im = Image.new("L", (S * K, S * K), 0)
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, turn=0.0, at=(64, 64), v=255):
        a = math.radians(turn)
        c, s = math.cos(a), math.sin(a)
        self.d.polygon([((x * c - y * s + at[0]) * K, (x * s + y * c + at[1]) * K) for x, y in pts], fill=v)

    def arc(self, c, r, a0, a1, w, v=255):
        self.d.arc([(c[0] - r) * K, (c[1] - r) * K, (c[0] + r) * K, (c[1] + r) * K], a0, a1, fill=v, width=int(w * K))

    def dot(self, c, r, v=255):
        self.d.ellipse([(c[0] - r) * K, (c[1] - r) * K, (c[0] + r) * K, (c[1] + r) * K], fill=v)


def bar(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def axe(p, turn, at, k=1.0, twin=True):
    f = lambda q: [(x * k, y * k) for x, y in q]
    p.poly(f(bar(-3, -44, 3, 50)), turn, at)
    p.poly(f([(-4.5, 50), (4.5, 50), (0, 57)]), turn, at)
    for s in (1, -1) if twin else (1,):
        p.poly(f([(6 * s, -34), (16 * s, -40), (30 * s, -50), (36 * s, -32), (35 * s, -14), (28 * s, 0), (15 * s, -13), (6 * s, -16)]), turn, at)
        p.poly(f([(12 * s, -30), (22 * s, -33), (23 * s, -19), (12 * s, -20)]), turn, at, 0)


def sns(p):
    p.poly([(-26, -34), (0, -42), (26, -34), (26, 4), (18, 26), (0, 42), (-18, 26), (-26, 4)], 0, (54, 66))
    p.poly([(-19, -28), (-3, -33), (-3, 30), (-13, 20), (-19, 2)], 0, (54, 66), 0)
    p.poly([(3, -33), (19, -28), (19, 2), (13, 20), (3, 30)], 0, (54, 66), 0)
    p.poly([(0, -13), (9, 0), (0, 13), (-9, 0)], 0, (54, 66))
    p.poly([(-7, -58), (0, -68), (7, -58), (7, 24), (-7, 24)], 24, (92, 70), 0)
    p.poly([(-4.5, -48), (0, -58), (4.5, -48), (4.5, 14), (-4.5, 14)], 24, (92, 70))
    p.poly(bar(-15, 18, 15, 23), 24, (92, 70))
    p.poly(bar(-3, 27, 3, 42), 24, (92, 70))


def ga(p):
    axe(p, 40, (64, 66))


def da(p):
    axe(p, 38, (74, 62), .92, False)
    p.poly(bar(-7, -44, 7, 50), -38, (54, 62), 0)
    f = lambda q: [(-x * .92, y * .92) for x, y in q]
    p.poly(f(bar(-3, -44, 3, 50)), -38, (54, 62))
    p.poly(f([(6, -34), (16, -40), (30, -50), (36, -32), (35, -14), (28, 0), (15, -13), (6, -16)]), -38, (54, 62))
    p.poly(f([(12, -30), (22, -33), (23, -19), (12, -20)]), -38, (54, 62), 0)


def xbow(p, turn, at, k, thick=1.0):
    f = lambda q: [(x * k, y * k) for x, y in q]
    p.poly(f([(-4 * thick, -40), (4 * thick, -40), (5 * thick, 28), (10 * thick, 46), (0, 46), (-5 * thick, 30)]), turn, at)
    p.poly(f([(0, -34), (22, -30), (38, -16), (44, -2), (34, -10), (20, -20), (0, -23)]), turn, at)
    p.poly(f([(0, -34), (-22, -30), (-38, -16), (-44, -2), (-34, -10), (-20, -20), (0, -23)]), turn, at)
    p.poly(f([(43, -3), (0, 12), (-43, -3), (0, 15.5)]), turn, at)
    p.poly(f([(-6, -44), (0, -56), (6, -44)]), turn, at)


def hx(p):
    xbow(p, -24, (42, 62), .82)
    xbow(p, 24, (86, 62), .82)


def hvx(p):
    xbow(p, 40, (62, 66), 1.12, 1.9)


def jav(p):
    for x, k in ((-20, .86), (20, .86), (0, 1.08)):
        f = lambda q: [(a * k + x, b * k) for a, b in q]
        p.poly(f(bar(-2.6, -24, 2.6, 52)), 38, (64, 64))
        p.poly(f([(0, -58), (8, -38), (4, -28), (-4, -28), (-8, -38)]), 38, (64, 64))


def orb(p):
    p.dot((64, 64), 25)
    p.dot((64, 64), 18, 0)
    p.poly([(0, -13), (7, 0), (0, 13), (-7, 0)])
    for a in (20, 140, 260):
        p.arc((64, 64), 45, a, a + 78, 4.5)
        q = math.radians(a + 92)
        p.dot((64 + 43 * math.cos(q), 64 + 43 * math.sin(q)), 7)


def tome(p):
    for s in (1, -1):
        p.poly([(3 * s, -28), (22 * s, -38), (50 * s, -30), (50 * s, 30), (22 * s, 24), (3 * s, 34)])
        p.poly([(9 * s, -22), (23 * s, -30), (44 * s, -24), (44 * s, 22), (23 * s, 16), (9 * s, 24)], v=0)
        for y in (-14, -2, 10):
            p.poly([(14 * s, y), (24 * s, y - 5), (38 * s, y - 2), (38 * s, y + 2), (24 * s, y - 1), (14 * s, y + 4)])


def chain(p):
    for i in range(5):
        t = i / 4
        c = (28 + 40 * t, 22 + 20 * t * t)
        p.arc(c, 8, 0, 360, 4)
    at = (82, 82)
    p.poly([(-12, -28), (12, -28), (16, -20), (-16, -20)], 0, at)
    p.poly([(-14, -16), (14, -16), (20, 14), (-20, 14)], 0, at)
    p.poly([(-8, -11), (8, -11), (13, 9), (-13, 9)], 0, at, 0)
    p.poly([(0, -10), (6, 1), (0, 9), (-6, 1)], 0, at)
    p.poly([(-20, 18), (20, 18), (12, 28), (-12, 28)], 0, at)


def main():
    out = Image.new("RGBA", (S * 9, S), (0, 0, 0, 0))
    for i, f in enumerate((sns, ga, da, hx, hvx, jav, orb, tome, chain)):
        p = Pen()
        f(p)
        m = p.im.resize((S, S), Image.LANCZOS)
        halo = m.filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * .28))
        core = Image.merge("RGBA", (*[Image.new("L", (S, S), c) for c in (206, 198, 188)], m))
        base = Image.merge("RGBA", (*[Image.new("L", (S, S), c) for c in (206, 198, 188)], halo))
        out.paste(Image.alpha_composite(base, core), (i * S, 0))
    out.save(OUT)


if __name__ == "__main__":
    main()
