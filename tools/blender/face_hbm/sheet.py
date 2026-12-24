import sys; from PIL import Image
pre,out=sys.argv[1:3]
ims=[Image.open('/tmp/refs2/m1_slickback_2019386019.png').convert('RGB').resize((800,800))]
for n in ('front','34','side'):
    im=Image.open(f'{pre}_{n}.png').convert('RGBA'); bg=Image.new('RGBA',im.size,(84,86,90,255)); bg.alpha_composite(im); ims.append(bg.convert('RGB').resize((711,800)))
W=sum(i.width for i in ims); S=Image.new('RGB',(W,800)); x=0
for i in ims: S.paste(i,(x,0)); x+=i.width
S.resize((W*9//16,450)).save(out)
