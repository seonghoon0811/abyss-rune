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

## 5·6판(12-24 밤)
- 얼굴 비율: `face_measure.py m1.jpg 렌더.png`(mediapipe, 눈 사이 거리로 나눈 12가지 비율) → geo11 키 ESX(눈 사이), EYEZ/EYEX, NOSEL(코끝 올림), LIPS/LIPF(입술 두께·앞), MZ(입 높이, 코끝에서 0.038), MW(입 폭), CHUP(턱끝), SOCK(눈두덩), LID/LIDX(윗눈꺼풀·눈꼬리). 지금 값 = `EYEZ=0.80,EYEX=0.97,ESX=0.0055,NOSEL=0.004,LIPS=1.45,LIPF=0.003,CHUP=0,SOCK=0.002,NB=0.006,MW=0.92,LID=0.0025,LIDX=0.0015`.
- tps.py: m1 얼굴 점에 맞춰 화면 평면에서 앞얼굴을 옮김(렌더 카메라 json + 두 그림의 점). 효과 작고 눈썹 인상이 바뀌어 지금은 안 씀.
- 칠: tex13(입술·큰 홍채·흰자) → tex14(눈매 선·아래 속눈썹·눈두덩 그늘) → tex15(윤곽 그늘·빛, 옛 눈썹 자리 메움). 게임용은 살 0.84배(t15g).
- 머리카락: hair_m1.py(HOOK 안, hook_face.py가 geo11 다음 실행). 뿌리 = 얼굴 그림에서 검게 칠한 머리 덮개 정점(얼굴 위 검은 점 제외), 흐름 = 앞은 정수리 위 뒤쪽으로 갔다가 옆·뒤로, 길이 따라 매끈하게, 카드 폭 양끝 가늘게, 잔다발 결 그림(strand6). HAIR="FR=4,N=220,SIDE=1,WID=0.05,SEG=12,LIFT=0.044". rbmat이 hair_m1 재질을 덮어쓰지 않게 뺌. 게임 내보내기는 알파를 ROUND로 → MASK.
- gear_game: 쇠 어깨받이 밝게(0.50), 앞 자락 붉은 천(hero_cloak × 붉은빛), 몸 옷 어둡게(튜닉 0.45·바지 0.5·깃 0.6).

## 7판 (12-24 밤)
- 얼굴 눈·코·입 깎기 시험: `SUB=2 SC="FOLD=..,LIPV=..,NSM=..,LINE=.." HOOKF=hook_face3.py try_head.sh 이름 "GEO" 그림폴더`
  - hook_face3 = 머리를 잘게 나눔(SUBSURF 2, 칠 자리 유지) → geo11 → sculpt.py(쌍꺼풀 띠 안으로·눈꺼풀 밖으로, 입술 앞으로·입 선 안으로, 코 밑·콧방울 이웃 평균) → 머리카락.
  - 결과: 깎기 두 번 다 m1에 뚜렷이 다가가지 않음(정면에서 입술 두께 오히려 75%, 눈썹을 올리면 가늘고 걱정스러운 표정). 그래서 멈춤.
- 몸만 따로: `CX=0.17 TW=1.35 SKIN=0.84 bpy gear_only.py -- hero_mh_body188.glb out.glb` — 얼굴은 지금 게임 얼굴 그대로, 장비(쇠 어깨받이·붉은 자락 TW배 넓힘·옆 가죽 자락·옷 어둡게)만.
- 자락 끝 가르기: SPLIT=0.45(아래 45%를 가운데로 갈라 두 갈래), INNER=0.010(두 자락 사이 틈).
- 머리카락 재질 거칠기 0.58·반사 0.15로 번들거림 낮춤.
