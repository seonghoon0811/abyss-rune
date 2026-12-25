"""룬 글자 「살별」의 새김 본: 룬 특색 스레드가 빚은 살별 룬(떨어지는 돌 하나, 깨진 앞면 속의 핵, 셋으로 쪼개진 꼬리)의
꺼진 그림을 비석에 팔 수 있게 다듬는다.

그림 그대로 파면 핵과 윗입술의 밝기가 같아 한 덩이로 붙고, 꼬리의 가는 홈은 흐려져 사라진다.
그래서 핵 둘레의 어둠을 이어 주고 홈을 굵힌다. 왕의 다리 비석이 이 글자를 준다(data/runes.json salbyeol).

    python3 tools/assets/comet_rune.py <룬 그림 512.png>      # stele_runes/comet.png을 쓴다. 다음에 stele_kit.py comet
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

CORE = (124, 302, 238, 390)        # 핵이 놓인 네모(그림 눈금)
MOAT = 15                          # 핵을 두르는 골의 폭
TALL = 224                         # 다른 룬의 본과 비슷한 눈금(stele_kit의 흐림이 이 크기에 맞다)


def main(src):
    im = Image.open(src).convert("RGBA")
    *rgb, alpha = im.split()
    luma = Image.merge("RGB", rgb).convert("L")
    luma = ImageChops.darker(luma, luma.filter(ImageFilter.MinFilter(9)))        # 어두운 홈을 굵힌다
    d = ImageDraw.Draw(luma)
    a, b, c, e = CORE
    d.ellipse((a - MOAT, b - MOAT, c + MOAT, e + MOAT), fill=0)
    d.ellipse(CORE, fill=150)
    out = Image.merge("RGBA", (luma, luma, luma, alpha)).crop(alpha.getbbox())
    out = out.resize((round(out.width * TALL / out.height), TALL), Image.LANCZOS)
    out.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "stele_runes", "comet.png"))


if __name__ == "__main__":
    main(sys.argv[1])
