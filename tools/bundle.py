"""src/page.html 틀에 css/style.css 와 src/*.js(파일 이름 순서)를 그대로 이어 붙여 dist/index.html 한 파일을 만든다.
JS는 파일 경계와 상관없이 원래 한 스크립트처럼 이어 붙이므로(함수 끌어올림·블록이 깨지지 않음) 나누는 위치는 편집하기 편한 곳이면 된다."""
import glob,os,sys
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rd=lambda p:open(os.path.join(root,p),encoding='utf-8').read()
page=rd('src/page.html');css=rd('css/style.css')
files=sorted(glob.glob(os.path.join(root,'src','[0-9][0-9]_*.js')))
js=''.join(open(f,encoding='utf-8').read() for f in files)
import json
bal=json.load(open(os.path.join(root,'data','balance.json'),encoding='utf-8'));bal.pop('_note',None)
assert js.startswith('{'),'01_core.js must open the block with {'
js='{\nconst BALANCE='+json.dumps(bal,ensure_ascii=False,separators=(',',':'))+';/* data/balance.json */'+js[1:]
assert '<!--CSS-->' in page and '<!--JS-->' in page
out=page.replace('<!--CSS-->','<style>\n'+css+'</style>',1).replace('<!--JS-->','<script>\n'+js+'</script>',1)
dst=sys.argv[1] if len(sys.argv)>1 else os.path.join(root,'dist','index.html')
os.makedirs(os.path.dirname(dst),exist_ok=True);open(dst,'w',encoding='utf-8').write(out)
print('bundled',len(files),'js files ->',dst,len(out),'bytes')
