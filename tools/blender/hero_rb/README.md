# 주인공 머리를 Rocketbox(MIT) 얼굴로 — 시험 도구 (12-24)

바탕: Microsoft Rocketbox Avatar Library (MIT). `git clone --filter=blob:none https://github.com/microsoft/Microsoft-Rocketbox /tmp/rb/rbx` 뒤 Male_Adult_10만 받음.
경로는 /tmp/rb 기준(스크립트 안 상수).

차례
1. `mpenv python tex12.py` → /tmp/rb/t12/ 다시 칠한 얼굴·머리카락 그림(옛 눈썹·수염 지움, 곧은 눈썹, 눈꼬리 선, 피부 식힘, 입술).
2. 머리만 보기: `GEO=... HOOK=geo10.py TEXDIR=t12 bpy rbhead.py -- Male_Adult_10 out 32`
   geo10 키: JX 턱 좁힘, CH 턱끝, CB 광대, NB 콧대, EYE 눈 둘레 배율, EYEX/EYEZ 눈 가로·세로, NOSEX 코 폭, HV/HS 머리카락 세움·부피.
3. 게임 몸에 끼우기: `CX=0.17 GEO="EYEZ=0.88,EYEX=1.06,HS=1.02" HOOK=geo10.py HOOK2=gear_game.py TEXDIR=t12 bpy rb_swap.py -- hero_mh_body188.glb out.glb`
   - rb_swap: 눈 사이 거리로 배율·자리 맞춤, 목 아래 neck_01→Head 무게, 게임 눈·머리카락·목 위 살 지움.
   - gear_game(HOOK2): 망토 깃을 목둘레만(|x|<CX) 남기고 모난 겹판 어깨받이 4장(아래 가장자리 밝은 금속 띠, 쇄골→위팔 무게),
     앞 자락 두 갈래(각 허벅지 0.55)·뒤 자락(골반+양 허벅지)·옆 가죽 자락, 얼굴 살 거칠기 0.62 고정(내보낸 뒤 번들거림 막기).
4. 게임 안 찍기: hero_cmp.gd.txt를 game/tests/_hero_cmp.gd로 두고(커밋 안 함)
   `xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 -s res://tests/_hero_cmp.gd -- --out=/tmp/x --tag=v4 --rim`
   야영지 시작 자리와 들판(146,-96)에서 지금 거리·0.75배. --rim = 주인공 재질 테두리빛(빛마다 계산, 시험용).
5. 블렌더 확인: assemble_rb(새 비율 몸에 RB 머리) → rbrender(앞·옆·뒤·얼굴), faceshot(게임 파일 얼굴 가까이), look_glb(glb 빠른 확인).

남은 것: 얼굴은 여전히 사실풍 평범한 얼굴(m1 미형 못 미침), 머리카락 부피, 어깨 깃 자른 톱니 가장자리, 겹판 결 UV.
