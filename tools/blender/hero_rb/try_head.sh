#!/bin/bash
# try.sh 이름 "GEO" [TEXDIR]
n=$1; cd /tmp/rb
GEO="$2" HOOK=${HOOKF:-/tmp/rb/geo11.py} TEXDIR=${3:-/tmp/rb/t12} /tmp/bpyenv/bin/python -I rbhead.py -- Male_Adult_10 /tmp/fm/$n 24 2>&1 | grep -E "PROF|rror"
python3 -c "
from PIL import Image
im=Image.open('/tmp/fm/${n}_front.png').convert('RGBA'); bg=Image.new('RGBA',im.size,(120,122,126,255)); bg.alpha_composite(im); bg.convert('RGB').save('/tmp/fm/${n}_f.png')
im=Image.open('/tmp/fm/${n}_34.png').convert('RGBA'); bg=Image.new('RGBA',im.size,(120,122,126,255)); bg.alpha_composite(im); bg.convert('RGB').save('/tmp/fm/${n}_q.png')"
/tmp/mpenv/bin/python -I /tmp/fm/meas.py /tmp/fm/m1.jpg /tmp/fm/${n}_f.png 2>&1 | grep -E "^[a-z_ ]+ +[0-9]|m1.jpg"
