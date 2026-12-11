"""쿼터뷰 시험판 Q1: proto2/page.html 틀에 style.css, data/q1.json(D), src/*.js(이름 순)를 넣어 한 파일로 합친다.
사용: python3 proto2/tools/bundle.py [출력 경로]   기본 출력: proto2/dist/index.html"""
import glob, json, os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rd = lambda p: open(os.path.join(root, p), encoding='utf-8').read()
data = json.loads(rd('data/q1.json')); data.pop('_note', None)
js = ''.join(open(f, encoding='utf-8').read() for f in sorted(glob.glob(os.path.join(root, 'src', '[0-9][0-9]_*.js'))))
js = '(()=>{\n"use strict";\nconst D=' + json.dumps(data, ensure_ascii=False, separators=(',', ':')) + ';/* data/q1.json */\n' + js + '\n})();'
page = rd('page.html')
assert '<!--CSS-->' in page and '<!--JS-->' in page
three = rd('vendor/three.min.js')
out = page.replace('<!--CSS-->', '<style>\n' + rd('style.css') + '</style>', 1).replace('<!--JS-->', '<script>\n' + three + '</script>\n<script>\n' + js + '</script>', 1)
dst = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, 'dist', 'index.html')
os.makedirs(os.path.dirname(dst), exist_ok=True)
open(dst, 'w', encoding='utf-8').write(out)
print('bundled ->', dst, len(out), 'bytes')
