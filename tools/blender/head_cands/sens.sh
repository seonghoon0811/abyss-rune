#!/bin/bash
# 설정 하나씩 +1로 켜서 m1 비율 변화 재기
BASE="Gender_Male=1,Race_EastAsian=0.5"
mkdir -p /tmp/cand/s; cd /tmp/candtools
FRONTONLY=1 /tmp/bpyenv/bin/python -I clay.py -- vit /tmp/cand/s/base "$BASE" >/dev/null 2>&1
/tmp/mpenv/bin/python -I /tmp/fm/meas.py /tmp/fm/m1.jpg /tmp/cand/s/base_front.png 2>/dev/null | grep -E "^[a-z_]+ +[0-9]" | awk '{printf "%s=%s ",$1,$4}'; echo " BASE"
for m in "$@"; do
 FRONTONLY=1 /tmp/bpyenv/bin/python -I clay.py -- vit /tmp/cand/s/$m "$BASE,$m=1" >/dev/null 2>&1
 /tmp/mpenv/bin/python -I /tmp/fm/meas.py /tmp/fm/m1.jpg /tmp/cand/s/${m}_front.png 2>/dev/null | grep -E "^[a-z_]+ +[0-9]" | awk '{printf "%s=%s ",$1,$4}'; echo " $m"
done
