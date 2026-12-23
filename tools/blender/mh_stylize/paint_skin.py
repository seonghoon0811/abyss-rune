"""로아풍 피부·눈 질감 만들기: 메타휴먼 Head/Body_Basecolor → *_Basecolor_paint.png, Eyes_Color → Eyes_Color_paint.png.
점·주근깨·잡티를 지우고(작게 줄여 중간값·흐림), 입술은 원본 유지, 눈두덩 회색 그늘을 볼 톤으로 올림.
눈은 실핏줄 없는 흰자 + 1.08배 큰 짙은 갈색 홍채로 다시 칠함.
쓰기: python3 paint_skin.py <질감 폴더>   (UV는 메타휴먼 공용이라 어느 얼굴에나 맞음)
"""
import sys, numpy as np
from PIL import Image, ImageFilter, ImageEnhance, ImageChops, ImageDraw
T = sys.argv[1].rstrip('/') + '/'

def smooth(im):
    s = im.resize((512, 512), Image.LANCZOS).filter(ImageFilter.MedianFilter(7)).filter(ImageFilter.GaussianBlur(2.5))
    return ImageEnhance.Color(s.resize(im.size, Image.BICUBIC)).enhance(1.05)

for pre in ('Head', 'Body'):
    o = Image.open(T + pre + '_Basecolor.png').convert('RGB')
    s = smooth(o)
    if pre == 'Head':
        H = o.size[0]; k = H / 2048
        r, g, b = o.split()
        m = ImageChops.subtract(r, g).point(lambda v: 255 if v > 70 else (0 if v < 45 else int((v - 45) * 255 / 25)))
        box = Image.new('L', o.size, 0); ImageDraw.Draw(box).ellipse([int(v * k) for v in (780, 1050, 1270, 1300)], fill=255)
        s = Image.composite(o, s, ImageChops.multiply(m, box).filter(ImageFilter.GaussianBlur(6)))
        a = np.asarray(s).astype(np.float32)
        em = Image.new('L', o.size, 0); d = ImageDraw.Draw(em)
        for cx in (760, 1290): d.ellipse([int(v * k) for v in (cx - 170, 650, cx + 170, 860)], fill=255)
        mk = np.asarray(em.filter(ImageFilter.GaussianBlur(40 * k))).astype(np.float32)[..., None] / 255
        cheek = a[int(900 * k):int(1000 * k), int(600 * k):int(800 * k)].reshape(-1, 3).mean(0)
        gain = np.clip(cheek.mean() * 0.95 / np.maximum(a.mean(2, keepdims=True), 1), 1, 1.6)
        a = a * (1 - mk) + (a * gain * 0.85 + cheek * 0.15) * mk
        s = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    s.save(T + pre + '_Basecolor_paint.png')

o = np.asarray(Image.open(T + 'Eyes_Color.png').convert('RGB')).astype(np.float32)
H = o.shape[0]; c = H / 2; f = H / 2048
y, x = np.mgrid[0:H, 0:H]; r = np.hypot(x - c, y - c)
K = 1.08; RI = 300 * K * f; RP = 90 * f
sx = np.clip(c + (x - c) / K, 0, H - 1).astype(int); sy = np.clip(c + (y - c) / K, 0, H - 1).astype(int)
lum = o[sy, sx].mean(2)[..., None] / 255
t = np.clip((r - RP) / (RI - RP), 0, 1)[..., None]
iris = (np.array([105, 72, 48], np.float32) * (1 - t) + np.array([38, 26, 20], np.float32) * t) * (0.8 + 0.45 * lum)
iris *= 1 - 0.55 * np.clip((r - (RI - 30 * f)) / (30 * f), 0, 1)[..., None]
edge = np.clip((r - 650 * f) / (300 * f), 0, 1)[..., None]
scl = np.array([236, 230, 225], np.float32) * (1 - edge) + o * edge
aa = np.clip((RI + 3 - r) / 6, 0, 1)[..., None]; img = iris * aa + scl * (1 - aa)
pp = np.clip((RP + 3 - r) / 6, 0, 1)[..., None]; img = img * (1 - pp) + np.array([8, 6, 5], np.float32) * pp
Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(T + 'Eyes_Color_paint.png')
print('ok', T)
