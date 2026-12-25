"""룬 글자 「살별」(꼬리를 끌며 떨어지는 별)의 새김 본: 모난 별 덩이 하나와 뒤로 휘는 꼬리 셋.

왕의 다리 비석이 이 글자를 준다(data/runes.json salbyeol). 전에는 아무 룬이나 새겨져 글과 돌이 달랐다.

    python3 tools/assets/comet_rune.py      # stele_runes/comet.png을 쓴다. 다음에 stele_kit.py comet
"""
import math
import os

from PIL import Image, ImageDraw

SIDE, FINE = 512, 4
HEAD = (178, 338)                  # 별의 가운데(그림의 왼쪽 아래)
ARMS = ((-84, 104), (6, 98), (98, 146), (184, 116))        # 끝의 각도, 길이
WAIST = 52                         # 끝과 끝 사이 오목한 곳
TAILS = ((-62, 26, 250, 17, -26), (-45, 34, 350, 22, 0), (-28, 26, 262, 17, 26))   # 나가는 각도, 시작 폭, 길이, 가운데 폭, 휨


def spot(at, deg, far):
    a = math.radians(deg)
    return at[0] + math.cos(a) * far, at[1] + math.sin(a) * far


def tail(deg, w0, length, w1, bend):
    """별에서 떨어져 시작해 끝이 뾰족한 휜 조각. 양쪽 날을 돌려준다."""
    ux, uy = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    left, mid, right = [], [], []
    for k in range(25):
        t = k / 24
        far = 96 + length * t
        side = bend * math.sin(t * math.pi * .5) ** 2 * 1.5
        half = (w0 + (w1 - w0) * t) * (1 - t ** 3) * (.55 + .45 * min(1, t * 5))
        x, y = HEAD[0] + ux * far - uy * side, HEAD[1] + uy * far + ux * side
        left.append((x - uy * half, y + ux * half)), mid.append((x, y)), right.append((x + uy * half, y - ux * half))
    return left, mid, right


def main():
    im = Image.new("LA", (SIDE * FINE,) * 2, (0, 0))
    d = ImageDraw.Draw(im)
    fill = lambda pts, luma: d.polygon([(x * FINE, y * FINE) for x, y in pts], fill=(luma, 255))
    for k, (deg, far) in enumerate(ARMS):                      # 별: 팔마다 밝고 어두운 두 면
        fill((HEAD, spot(HEAD, deg - 45, WAIST), spot(HEAD, deg, far)), 150 - 18 * k)
        fill((HEAD, spot(HEAD, deg + 45, WAIST), spot(HEAD, deg, far)), 86 - 10 * k)
    for one in TAILS:
        left, mid, right = tail(*one)
        fill(left + mid[::-1], 140), fill(right + mid[::-1], 80)
    im = im.resize((SIDE, SIDE), Image.LANCZOS)
    box = im.getchannel("A").getbbox()
    im.crop(box).convert("RGBA").save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "stele_runes", "comet.png"))


if __name__ == "__main__":
    main()
