"""BAKE=1로 구운 룬을 무기 도구 자리로: to_weapon.py <구운 폴더> <룬 id…>"""
import os, shutil, sys
from PIL import Image
G = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../..'))
for r in sys.argv[2:]:
    os.makedirs(f'{G}/tools/assets/data', exist_ok=True); shutil.copy(f'{sys.argv[1]}/{r}.npz', f'{G}/tools/assets/data/rune_{r}.npz')
    for k in ('diff', 'emit', 'nor'): Image.open(f'{sys.argv[1]}/{r}_{k}.png').save(f'{G}/assets/weapons/textures/rune_{r}_{k}.jpg', quality=93)
