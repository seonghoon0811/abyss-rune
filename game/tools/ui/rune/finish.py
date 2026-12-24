"""룬 단별 그림을 같은 틀로 잘라 512·256·96·46으로 내고, 그림자·작은 크기 판을 만든다. finish.py <굽은 폴더> <낼 폴더>"""
import sys, os, numpy as np
from PIL import Image
from scipy.ndimage import label
IDS = 'burst sweep gust chain endure hunt riposte lamp echo awaken bladewind runelight'.split()
src, dst = sys.argv[1:3]; os.makedirs(dst, exist_ok=True)


def clean(a, keep=None):
    """떠 있는 부스러기 점을 지움(가장 큰 조각의 0.4%보다 작은 것)."""
    al = a[..., 3] > 30; lab, n = label(al, np.ones((3, 3)))
    if n > 1:
        c = np.bincount(lab.ravel()); c[0] = 0
        near = np.isin(lab, np.where(c >= 0.004 * c.max())[0])
        a = a.copy(); a[..., 3] = np.where(near | (lab == 0) & (a[..., 3] <= 30), a[..., 3], 0)
    return a


for r in IDS:
    if r == 'burst':      # 폭발은 켠 것·끈 것 둘만 굽으므로 단 1·2는 핵 둘레부터 번지게 섞음
        on, off = (np.asarray(Image.open(f'{src}/burst_L{k}.png').convert('RGBA')).astype(np.float32) for k in (1, 0))
        h, w = on.shape[:2]; yy, xx = np.mgrid[:h, :w]
        hot = on[..., 0] - off[..., 0]; cy, cx = [np.average(g, weights=np.clip(on[..., :3].min(-1) - 200, 0, None) + 1e-6) for g in (yy, xx)]
        d = np.hypot(yy - cy, xx - cx) / w
        st = [off, off + (on - off) * np.clip(1.25 - d / .11, 0, 1)[..., None], off + (on - off) * np.clip(1.5 - d / .24, 0.15, 1)[..., None], on]
        st = [np.concatenate([s[..., :3] * 1.3, s[..., 3:]], -1) for s in st]      # 옛 도구의 빛이 어두워 다른 열하나와 밝기를 맞춤
        st = [np.clip(s, 0, 255).astype(np.uint8) for s in st]
        for s in st: s[..., 3] = off[..., 3]
    else: st = [np.asarray(Image.open(f'{src}/{r}_{k}.png').convert('RGBA')) for k in range(4)]
    st = [clean(s) for s in st]
    al = np.max([s[..., 3] for s in st], 0) > 40; ys, xs = np.where(al); c = ((xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2)
    half = max(np.ptp(xs), np.ptp(ys)) / 2 * 1.06
    for k, s in enumerate(st):
        im = Image.fromarray(s).crop([int(c[0] - half), int(c[1] - half), int(c[0] + half), int(c[1] + half)])
        for px in (512, 256, 96, 46):
            os.makedirs(f'{dst}/{px}', exist_ok=True); im.resize((px, px), Image.LANCZOS).save(f'{dst}/{px}/{r}_{k}.png')
W = Image.new('RGB', (12 * 130, 3 * 130 + 260), (26, 25, 24))
for i, r in enumerate(IDS):
    b = Image.open(f'{dst}/96/{r}_3.png'); W.paste(b, (17 + i * 130, 17), b)
    b0 = Image.open(f'{dst}/96/{r}_0.png'); W.paste(b0, (17 + i * 130, 147), b0)
    W.paste((225, 215, 195), (17 + i * 130, 277), Image.open(f'{dst}/96/{r}_0.png').getchannel('A'))
    s = Image.open(f'{dst}/46/{r}_3.png'); W.paste(s, (42 + i * 130, 430), s); s = Image.open(f'{dst}/46/{r}_1.png'); W.paste(s, (42 + i * 130, 530), s)
W.save(f'{dst}/크기-그림자-판.png')
