#!/bin/bash
# 파수꾼 전신 만들기: 머리 접기 → 비율 → 옷. $1=이름 접미, 나머지 = HF 인자
set -e; N=$1; shift
/tmp/bpyenv/bin/python -I /tmp/fx2/hairfold.py -- /tmp/fx/m1_dr4.blend /tmp/fx2/hf_$N.blend $HF >/dev/null 2>&1
/tmp/bpyenv/bin/python -I /tmp/fx2/prop.py -- /tmp/fx2/hf_$N.blend /tmp/fx2/bp_$N.blend /tmp/fx2/prop1.json >/dev/null 2>&1
/tmp/bpyenv/bin/python -I /tmp/fx2/outfit.py -- /tmp/fx2/bp_$N.blend /tmp/fx2/w_$N.blend FOLD=0.009 NF=6 GAP=3 COFF=0.018 $OF 2>&1 | grep -E "OUTFIT|rror"
