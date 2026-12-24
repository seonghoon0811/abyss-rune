import sys; from PIL import Image
def comp(p):
    im=Image.open(p).convert('RGBA'); bg=Image.new('RGBA',im.size,(84,86,90,255)); bg.alpha_composite(im); return bg.convert('RGB')
pre=sys.argv[1]
ims=[Image.open('/tmp/refs2/m1_slickback_2019386019.png').convert('RGB').resize((800,800)).crop((44,0,756,800))]+[comp(f'{pre}_{n}.png').resize((711,800)) for n in ('m1','front','side')]
S=Image.new('RGB',(sum(i.width for i in ims),800)); x=0
for i in ims: S.paste(i,(x,0)); x+=i.width
S.resize((S.width//2,400)).save(sys.argv[2])
