#!/usr/bin/env python3
"""퀘스트 표시 그림(g1.3.270, 성훈 님 12-22 15:57 「퀘스트가 있거나 그러면 느낌표나 뭔 표시를 두는 게 맞지 않아?」).
누구나 아는 느낌표·물음표를 돌에 정으로 판 우리 룬 획으로 그린다. 켜진 것은 홈에 등불 빛이 고이고, 하는 중인 것은 꺼진 돌 홈.
칸 순서(가로 3 × 세로 2, 한 칸 256): 느낌표 · 물음표 · 흐린 물음표 / 윗줄 = 메인(잿불 빛) · 아랫줄 = 부탁(달빛 흰빛).
사용: python3 game/tools/ui/build_quest_marks.py  → game/assets/ui/quest_marks.png"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CELL = 256
S = 4   # 크게 그려 줄인다
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'ui', 'quest_marks.png')

# 정으로 판 획: 곧은 변과 비스듬히 끊긴 끝(글꼴의 둥근 획이 아님). 좌표는 256칸
BANG = [[(103, 38), (153, 30), (160, 52), (141, 160), (121, 164), (99, 66)]]
HOOK = [[(74, 78), (96, 42), (134, 28), (172, 44), (188, 82), (174, 118), (146, 138), (143, 166), (117, 168), (112, 130),
         (140, 108), (152, 84), (146, 64), (130, 58), (110, 66), (100, 90)]]
DOT = [(128, 178), (149, 201), (127, 226), (107, 202)]
NICK = {'bang': [(92, 96), (110, 88), (116, 102)], 'hook': [(184, 122), (168, 116), (160, 132)]}   # 룬 새김의 곁획


def mask(kind):
    im = Image.new('L', (CELL * S, CELL * S), 0)
    d = ImageDraw.Draw(im)
    for poly in (BANG if kind == 'bang' else HOOK) + [DOT, NICK[kind]]:
        d.polygon([(x * S, y * S) for x, y in poly], fill=255)
    return im


def blur(im, r):
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), np.float32) / 255.0


def cell(kind, edge, core, lit):
    big = mask(kind)
    m = big.resize((CELL, CELL), Image.LANCZOS)
    a = np.asarray(m, np.float32) / 255.0
    deep = np.clip((blur(m, 5) - 0.5) * 2.0, 0, 1) * a            # 홈 가운데일수록 깊다
    rim = np.asarray(big.filter(ImageFilter.MaxFilter(3)).resize((CELL, CELL), Image.LANCZOS).filter(ImageFilter.MaxFilter(11)), np.float32) / 255.0
    rim = np.asarray(Image.fromarray((rim * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255.0
    rng = np.random.default_rng(7)
    grain = Image.fromarray((rng.random((26, 26)) * 255).astype(np.uint8)).resize((CELL, CELL), Image.BICUBIC)
    g = np.asarray(grain, np.float32) / 255.0
    # 정으로 판 V 홈: 깊이의 기울기로 두 면을 가른다(왼쪽 위 면은 그늘, 오른쪽 아래 면은 빛을 받는다)
    dep = blur(m, 9)
    gy, gx = np.gradient(dep)
    face = np.clip((-gx - gy) * 26.0, -1, 1) * a
    crack = np.clip(1.0 - np.abs(g - 0.5) * 16.0, 0, 1) * a       # 돌결을 따라 실금
    stone = np.array([0.055, 0.05, 0.048])
    edge, core = np.array(edge), np.array(core)
    rgb = np.repeat(stone[None, None], CELL, 0).repeat(CELL, 1) * (0.8 + 0.5 * g[..., None])
    alpha = rim * 0.92
    if lit:
        k = np.clip(deep * 0.8 + face * 0.42 - 0.12 + 0.3 * (g - 0.5), 0, 1)[..., None]
        body = edge * (1 - k) + core * k
        body = body * (1 - 0.2 * crack[..., None])
        halo = blur(m, 20) * 0.6 + blur(m, 9) * 0.3
        over = np.clip(halo * (1 - rim), 0, 1)
        mix = alpha + over * (1 - alpha)
        rgb = rgb * (1 - a[..., None]) + body * a[..., None]
        rgb = (rgb * alpha[..., None] + edge * (over * (1 - alpha))[..., None]) / np.maximum(mix, 1e-4)[..., None]
        alpha = mix
    else:
        body = (edge * 0.35 + 0.2) * (0.85 + 0.55 * face[..., None] + 0.3 * (g[..., None] - 0.5)) * (1 - 0.2 * crack[..., None])
        rgb = rgb * (1 - a[..., None]) + body * a[..., None]
    out = np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)[..., None]])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA')


def main():
    sheet = Image.new('RGBA', (CELL * 3, CELL * 2))
    looks = [((1.0, 0.55, 0.16), (1.0, 0.95, 0.78)), ((0.66, 0.76, 0.9), (0.98, 0.99, 1.0))]
    for row, (edge, core) in enumerate(looks):
        for col, (kind, lit) in enumerate([('bang', True), ('hook', True), ('hook', False)]):
            sheet.paste(cell(kind, edge, core, lit), (col * CELL, row * CELL))
    sheet.save(OUT)
    print('저장', os.path.normpath(OUT))


if __name__ == '__main__':
    main()
