class_name ActorView
extends Node3D
## 규칙 개체 하나를 3D로 그린다. 위치·방향은 prev → 지금을 alpha로 보간.
## 사람 모델(CharacterModel)을 쓰거나, 아직 모델이 없는 개체는 캡슐로 그린다.
## 주인공(Player)은 행동(Act)에 따라 베기 3타·대시·쓰러짐 동작을 고른다(g1.3.0).

## 평타 3타(g1.3.111): 작가가 만든 동작(UAL2 Sword_Heavy_A·C = 한 손 무거운 베기, Sword_GroundPound = 두 손 뛰어 내려찍기)을
## 제 박자로 튼다. 옛 판 둘 다 어색: g1.3.98 = 같은 동작의 준비를 0.08초만 남기고 빨리 돌림(「휙휙 파리채」),
## g1.3.107 = 손으로 짠 열쇠 자세(「너무 어색 — 두 손으로도, 한 손으로도 무겁게 휘두르게, 다른 게임 참고」).
## 성훈 님 12-21 요청대로 1·2타는 한 손(왼손 놓음, 몸을 낮춰 감았다 휩쓺), 3타는 제자리에서 두 손으로 크게 들어 땅을 내려찍는다
## (g1.3.128: 뛰어오르는 Sword_GroundPound → Mesh2Motion Sword_Attack_RM — 성훈 님 「뛰어오르지 않더라도 제자리에서 두 손으로 크게」)
## (디아블로4 야만용사 두손 무기·로아 버서커 마무리·POE2 대검 마무리 박자).
## from = 시작 초(앞의 가만히 선 몇 프레임 건너뜀), hit = 칼이 앞을 지나는 순간(손 속도 최고 — 잼),
## warp = [[이 초까지, 재생 속도], ...] — 감기는 조금 빠르게, 정점 버팀은 느리게, 휘두름은 제 속도.
## 시작부터 hit까지 걸리는 실제 시간 = 규칙의 준비 시간(combo.hits[i].windup) — test_motions가 맞춰 본다.
const COMBO_CLIPS := [
	{"anim": "b_atk1", "step_anim": "b_atk1s", "from": 0.08, "hit": 0.42, "one_hand": true, "warp": [[0.33, 1.25], [0.42, 0.9], [9.0, 1.0]]},
	{"anim": "b_atk2", "step_anim": "b_atk2s", "from": 0.12, "hit": 0.50, "one_hand": true, "warp": [[0.43, 1.4], [0.50, 1.0], [9.0, 1.0]]},
	{"anim": "b_atk3", "step_anim": "b_atk3s", "from": 0.1, "hit": 0.55, "one_hand": false, "warp": [[0.40, 0.95], [0.55, 1.0], [0.90, 1.0], [9.0, 1.3]], "until": 1.5},
]
## step_anim(g1.3.275): 규칙이 그 타에 몸을 앞으로 미는 때(Player.step_on) 트는 짝 — 앞발 들어 내딛고 뒷발 끌어 붙임.
## 박자(from·hit·warp)를 바꾸면 tools/assets/forge/ber_combo.py HITS도 같이(내딛는 발 길이 몸 밀림과 맞게 구워 둠).


## 동작 시간 t에서의 재생 속도.
static func clip_rate(c: Dictionary, t: float) -> float:
	for seg: Array in c["warp"]:
		if t < float(seg[0]):
			return float(seg[1])
	return 1.0


## 동작 시간 a → b까지 걸리는 실제 시간(재생 속도를 따라).
static func clip_real_time(c: Dictionary, a: float, b: float) -> float:
	var total := 0.0
	var t := a
	for seg: Array in c["warp"]:
		var end := minf(float(seg[0]), b)
		if end > t:
			total += (end - t) / float(seg[1])
			t = end
		if t >= b:
			break
	return total
## 대시(g1.3.111): Mesh2Motion 칼 돌진(Sword_Dash_RM) — 몸을 낮게 숙여 박차고 칼을 뒤로 끌며 파고든 뒤 버팀.
## 옛 판 g1.3.98 = 달리기 1.7배, g1.3.108 = 손으로 짠 열쇠 자세(「너무 어색」). 박차기~파고듦(0~0.4초)을 규칙의 대시 시간(0.22초)에
## 맞춰 빨리, 버팀·일어섬(0.4~0.75초)은 제 속도로 마무리.
## g1.3.217(성훈 님 12-22 「대쉬기도 모션 개짜쳐」): 위 칼 돌진은 칼을 머리 위로 세우고 한 발을 든 자세로 0.4초 굳어
## 쿼터뷰에서 「서서 미끄러지는 조각」처럼 보였다 → b_dash(tools/assets/forge/loco_v2.py): 어깨부터 낮게 박차고(0.05초) →
## 대검을 오른 엉덩이 뒤로 끌며(StanceIK 들고 감) 낮게 미끄러짐(0.22초 = 규칙의 대시 시간) → 앞발을 디뎌 무릎을 깊이 굽히고
## 윗몸을 젖혀 버팀(0.22~0.42) → 대검 서기로 일어섬. 몸의 빠르기도 박참에 빠르고 디딤에 늦게(Player._dash_ease).
const DASH_CLIP := {"anim": "b_dash", "from": 0.0, "hit": 0.22, "one_hand": true, "warp": [[9.0, 1.0]], "until": 0.6}
const DASH_MOTION := "dash"   ## 옛 열쇠 자세(지금은 안 씀 — data/motions.json에 남김)
## 스킬 동작(g1.3.128): 키 → 작가가 만든 동작(평타·대시처럼 COMBO_CLIPS 꼴). 옛 판 = 손으로 짠 열쇠 자세(data/motions.json —
## 평타·대시와 같은 「어색함」). hit = 칼이 맞는 순간(손 속도 최고), 시작→hit 실제 시간 = 규칙의 판정 순간(skills.*.strikes[0].t,
## test_skill_clips_match_rules). loop = [시작, 끝] 이 구간을 되풀이(회오리: 스킬이 끝날 때까지 몸째 돈다).
##   Q 회오리 = Mesh2Motion Sword_Combo의 한 바퀴 돌며 베기(1.10~1.50초, 골반이 한 바퀴)를 되풀이 — 디아블로4 휠윈드처럼 몸 전체가 돈다
##     (옛 판은 자세 하나를 노드째 1080°/초로 돌림 → 「붕쯔붕쯔」).
##   W 처형 베기 = 같은 묶음 첫 동작: 몸을 바닥까지 낮춰 감았다(0~0.2초) 일어서며 칼을 낮게 120° 휩쓴다.
##   E 잿빛 방벽(g1.3.115 파수꾼 A안) = Mesh2Motion Defend(몸을 낮추고 대검을 가로로 앞에 세워 버팀, 0.6초) → 대검 두 손 넓게
##     휩쓸기(gs_swing 0.30~, 손 속도 최고 0.55초)로 둘레를 받아친다. 뛰어오르지 않음. then = 이어 트는 동작(dict면 from·hit·warp째).
##   R 도약 내려찍기 = Mesh2Motion Jump_Attack: 웅크렸다 뛰어올라 머리 위로 든 칼을 떨어지며 내려찍는다.
##   F 룬 해방 = UAL 대검 내려찍기(GS_Slam): 두 손으로 칼을 머리 위로 천천히 들어(룬이 차오름) 앞 땅을 내려찍는다.
const SKILL_CLIPS := {
	# g1.3.152 파수꾼 전용(tools/assets/forge/berserker.py): Q = 0.2초에 감았다 풀며 칼을 옆으로 뻗고 돎.
	# g1.3.381 회오리(forge/ber_whirl.py): 동작 안에서 몸이 0.5초에 한 바퀴 돌며 발을 네 번 옮겨 디딤(옛 판은 굳은 자세 한 장을 화면이 통째로
	# 돌렸음 — 성훈 님 12-23 「굳은 자세 한 개로만 돌려」). 고리 = 둘째 바퀴. 움직이는 동안은 run_anim(디딘 발이 땅에 붙게 걸음을 뒤로 흘린 판).
	# W = 뒤로 크게 감고(0~0.36) 몸을 낮춰 내디디며 300° 휩쓸기(0.48) → 윗몸이 반대로 끌려가며 멈춤. 예전엔 둘 다 칼 연속베기 토막을 빌림.
	&"hoeri": {"anim": "b_whirl", "from": 0.0, "hit": 0.0, "one_hand": true, "loop": [0.7, 1.2], "run_anim": "b_whirl_run", "warp": [[9.0, 1.0]], "until": 0.0},
	&"gareum": {"anim": "b_exec", "from": 0.0, "hit": 0.48, "one_hand": true, "warp": [[9.0, 1.0]], "until": 1.0},
	&"jat": {"anim": "m_defend", "from": 0.0, "hit": 0.60, "one_hand": false, "warp": [[9.0, 1.0]],
		"then": {"anim": "gs_swing", "from": 0.30, "hit": 0.55, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.0}},
	# g1.3.381 살별 = forge/ber_leap.py: 다리만 시간을 휘어 1.26초(규칙 leap_to 0.52초)에 내려앉고 1.32초(0.54초)에 칼이 찍힘 —
	# 옛 판(m_jump_attack)은 발이 0.43초에 땅에 닿고 몸은 0.52초까지 더 날아가 디딘 발이 미끄러졌다.
	&"salbyeol": {"anim": "b_leap_slam", "from": 0.30, "hit": 1.32, "one_hand": false, "warp": [[0.55, 2.78], [1.26, 1.65], [1.32, 3.0], [9.0, 1.2]], "until": 1.75, "glow": 0.5},
	&"sareum": {"anim": "m_air_vertical", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.25, 0.43], [0.45, 0.9], [9.0, 1.0]], "until": 1.1, "glow": 1.0},
	# g1.3.181 파수꾼 몸 기술 새 여섯(tools/assets/forge/berserker_arts.py) — 동작을 규칙 판정 시간에 맞춰 구웠다(from 0·빠르기 1·hit = 첫 판정).
	&"neoseol": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.0},    # 뛰어 박고 → 끌어 뽑아 올림
	&"chidaleum": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[9.0, 1.0]], "until": 0.95},  # 숙여 내달림 → 올려 벰
	&"paengi": {"anim": "b_throw", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": [[9.0, 1.0]], "until": 1.15},       # 한 바퀴 돌아 던짐 → 빈손으로 기다렸다 받음
	&"kalbaram": {"anim": "b_gale", "from": 0.0, "hit": 0.25, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.3},      # 좌·우·내려 세 번 칼바람
	&"me": {"anim": "b_ram", "from": 0.0, "hit": 0.95, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.45, "glow": 1.0},  # 들어 버티며 불씨 모음 → 쇠메처럼
	&"dorikkae": {"anim": "b_flurry", "from": 0.0, "hit": 0.15, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.27},   # 좌우 넷 → 한 바퀴
	# g1.3.289 대검 전직 기술 넷 — 그래픽 멈춤(12-23)이라 있는 동작을 빌려 씀(연출 전). 시트 02 기술_동작의 자세로 다시 굽기 남음.
	&"hwatotbul": {"anim": "b_altar", "from": 0.0, "hit": 0.95, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.4, "glow": 1.0},   # 칼을 거꾸로 들어 버티다 무릎 꿇으며 땅에 박음(g1.3.406)
	&"deulbul": {"anim": "b_wildfire", "from": 0.0, "hit": 0.55, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.6},             # 머리 뒤로 젖혀 들었다 내리찍고 칼끝을 땅에 끌며 내달림 → 긁어 올림(g1.3.406)
	&"hankal": {"anim": "b_iai", "from": 0.0, "hit": 0.48, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.4},                 # 칼을 허리 뒤로 감추고 웅크렸다 한 걸음에 지나치며 수평 한 번 → 멎음 → 털기(g1.3.406)
	&"gareuma": {"anim": "b_rift", "from": 0.0, "hit": 0.62, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.6},   # 높이 들어 버티다 왼발 내디디며 오른 위→왼 아래로 비스듬히 한 번 → 틈 터질 때 들림(g1.3.406)
	# 12-23 검과 방패(새 무기, 연출 전 — 받는 판엔 wip로 빠짐): 방패 모델·동작이 없어 대검 동작을 빌림. 시트 02 기술_동작 자세로 굽기 남음.
	&"hwimori": {"anim": "b_flurry", "from": 0.0, "hit": 0.15, "one_hand": true, "warp": [[0.15, 0.682], [9.0, 1.0]], "until": 1.76},
	&"dolpalmae": {"anim": "b_throw", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": [[9.0, 1.0]], "until": 0.8},
	&"doechigi": {"anim": "m_defend", "from": 0.0, "hit": 0.60, "one_hand": false, "warp": [[0.6, 1.200], [9.0, 1.0]], "until": 0.8},
	&"milmul": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.45, 0.900], [9.0, 1.0]], "until": 0.76},
	&"barammaki": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.800], [9.0, 1.0]], "until": 0.92},
	&"songgot": {"anim": "b_gale", "from": 0.0, "hit": 0.25, "one_hand": false, "warp": [[0.25, 1.389], [9.0, 1.0]], "until": 1.04},
	&"dadeumi": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.545], [9.0, 1.0]], "until": 1.16},
	&"moli": {"anim": "b_flurry", "from": 0.0, "hit": 0.15, "one_hand": false, "warp": [[0.15, 1.250], [9.0, 1.0]], "until": 1.08},
	&"doldam": {"anim": "m_defend", "from": 0.0, "hit": 0.60, "one_hand": false, "warp": [[0.6, 3.000], [9.0, 1.0]], "until": 1.12},
	&"bitjang": {"anim": "gs_swing", "from": 0.0, "hit": 0.55, "one_hand": false, "warp": [[0.55, 1.833], [9.0, 1.0]], "until": 1.28},
	&"bitgil": {"anim": "b_whirl", "from": 0.0, "hit": 0.0, "one_hand": true, "loop": [0.7, 1.2], "run_anim": "b_whirl_run", "warp": [[9.0, 1.0]], "until": 0.0},
	&"mulkko": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.45, 0.703], [9.0, 1.0]], "until": 1.28},
	# 12-23 양손도끼(새 무기, 연출 전 — 받는 판엔 wip로 빠짐): 도끼 모델·동작이 없어 대검 동작을 빌림(맞는 순간만 판정 시간에 맞춤).
	&"baramgaebi": {"anim": "b_whirl", "from": 0.0, "hit": 0.0, "one_hand": true, "loop": [0.7, 1.2], "run_anim": "b_whirl_run", "warp": [[9.0, 1.0]], "until": 0.0},
	&"jangjak": {"anim": "b_ram", "from": 0.0, "hit": 0.95, "one_hand": false, "warp": [[0.95, 1.583], [9.0, 1.0]], "until": 1.18, "glow": 1.0},
	&"gorang": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.45, 0.818], [9.0, 1.0]], "until": 1.18},
	&"seongkeum": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.800], [9.0, 1.0]], "until": 1.12},
	&"maetdol": {"anim": "b_throw", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": [[0.30, 0.750], [9.0, 1.0]], "until": 1.35},
	&"geuruteogi": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.720], [9.0, 1.0]], "until": 1.53},
	&"byeorang": {"anim": "b_ram", "from": 0.0, "hit": 0.95, "one_hand": false, "warp": [[0.95, 0.950], [9.0, 1.0]], "until": 1.71, "glow": 1.0},
	&"ure": {"anim": "b_gale", "from": 0.0, "hit": 0.25, "one_hand": false, "warp": [[0.25, 0.714], [9.0, 1.0]], "until": 1.59},
	&"areumdeuri": {"anim": "b_exec", "from": 0.0, "hit": 0.48, "one_hand": true, "warp": [[0.48, 1.067], [9.0, 1.0]], "until": 1.65},
	&"supgil": {"anim": "b_flurry", "from": 0.0, "hit": 0.15, "one_hand": false, "warp": [[0.15, 0.375], [9.0, 1.0]], "until": 1.88},
	&"neodeol": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.720], [9.0, 1.0]], "until": 1.65},
	&"goljjagi": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.600], [9.0, 1.0]], "until": 1.88},
	# 12-23 쌍도끼(새 무기, 연출 전 — 받는 판엔 wip로 빠짐): 두 도끼 모델·동작이 없어 대검 동작을 빌림(맞는 순간만 첫 판정 시간에 맞춤).
	&"mulre": {"anim": "b_whirl", "from": 0.0, "hit": 0.0, "one_hand": true, "loop": [0.7, 1.2], "run_anim": "b_whirl_run", "warp": [[9.0, 1.0]], "until": 0.0},
	&"gawi": {"anim": "b_exec", "from": 0.0, "hit": 0.48, "one_hand": true, "warp": [[0.48, 2.400], [9.0, 1.0]], "until": 0.71},
	&"nanjang": {"anim": "b_flurry", "from": 0.0, "hit": 0.15, "one_hand": false, "warp": [[0.15, 1.613], [9.0, 1.0]], "until": 1.1},
	&"ssonsal": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.45, 1.500], [9.0, 1.0]], "until": 0.68},
	&"jebi": {"anim": "b_throw", "from": 0.0, "hit": 0.3, "one_hand": true, "warp": [[0.3, 1.000], [9.0, 1.0]], "until": 0.82},
	&"bongsunga": {"anim": "b_ram", "from": 0.0, "hit": 0.95, "one_hand": false, "warp": [[0.95, 1.900], [9.0, 1.0]], "until": 0.93, "glow": 1.0},
	&"ttakttaguri": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 1.000], [9.0, 1.0]], "until": 1.04},
	&"talchum": {"anim": "b_gale", "from": 0.0, "hit": 0.25, "one_hand": false, "warp": [[0.25, 0.833], [9.0, 1.0]], "until": 0.96},
	&"bukchum": {"anim": "b_ram", "from": 0.0, "hit": 0.95, "one_hand": false, "warp": [[0.95, 2.714], [9.0, 1.0]], "until": 1.0, "glow": 1.0},
	&"sinbaram": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.900], [9.0, 1.0]], "until": 1.14},
	&"saengchaegi": {"anim": "b_exec", "from": 0.0, "hit": 0.48, "one_hand": true, "warp": [[0.48, 0.800], [9.0, 1.0]], "until": 1.0},
	&"noeul": {"anim": "b_gale", "from": 0.0, "hit": 0.25, "one_hand": false, "warp": [[0.25, 0.455], [9.0, 1.0]], "until": 1.14},
}
## 룬 문자 동작(g1.3.125): 규칙에 glyph가 있으면 키 대신 글자로 고름. 글자 = 칼이 실제로 그은 궤적(성훈 님 15:55 「모션에 맞게」).
## 가름 = 칼 연속베기(Sword_Combo) 앞 두 베기: 바깥으로 휩쓸고(0.27) 되돌려 낮게 휩씀(0.62) → 엇갈린 두 초승달 획.
const GLYPH_CLIPS := {
	"garum": {"anim": "m_sword_combo", "from": 0.0, "hit": 0.27, "one_hand": true, "warp": [[0.27, 1.35], [0.62, 1.4], [9.0, 1.0]], "until": 0.95},
}
const SKILL_MOTIONS := {   ## 옛 열쇠 자세(g1.3.53~111) — 지금은 안 씀, data/motions.json에 남김
	&"skill_q": "whirl", &"skill_w": "execute", &"skill_e": "upheaval", &"skill_r": "leap", &"ult": "rune_release",
}

## 직업 몸 동작(g1.3.114, 직업 기준서 v2): 길잡이 = UAL 활 동작(시위 걸고 당김 bow_notch → 놓음 bow_shoot — 몸이 앞을 보고
## 쏜다. Mesh2Motion 활 당기기는 몸이 옆으로 돌아 화살이 오른쪽으로 나가 안 씀), 점등사 = Mesh2Motion 주문(왼손 뻗어 쏘기)·
## 지팡이 찌르기(staff_combo 1.2초 두 손 내지름)·기 모으기(power_up) → 두 손 내뿜기(two_hand_blast).
## hit = 화살이 시위를 떠나는(탄이 손을 떠나는) 동작 시간, then = hit에 닿으면 이어 트는 동작(놓음 → 따라 내림).
## 평타는 시작→hit 실제 시간 = 규칙 windup(test_motions가 맞춰 봄), 스킬은 = 첫 판정 시간 strikes[0].t.
## g1.3.127 동작 대장간(tools/assets/motion_forge.py — 성훈 님 12-21 「스킬 하나에 같은 활 쏘기만」「겉보기용」):
## 직업마다 평타 셋·스킬 다섯·피하기를 각각 다른 동작으로 새로 구웠다(빌린 동작·되풀이 없음). 동작 자체를 규칙 시간에 맞춰
## 구웠으므로 from 0 · 빠르기 1 · hit = 규칙의 windup / strikes[0].t (test_skill_clips_match_rules가 확인).
const CLASS_CLIPS := {
	"hunter": {
		# g1.3.188(성훈 님 12-21 「쏘는 동작 매우 어색」): forge/archery.py 틀로 다시 지음 — 활 손은 어깨에서 과녁으로 뻗고,
		# 시위 손가락이 활 기준 시위 자리 → 턱 옆 닻까지 당김(게임이 시위를 손가락 따라 V로 그리고 빛 화살을 건다).
		# 쏜 뒤엔 시위 손이 다시 시위로 와서 set(가슴 높이로 든 겨눔 준비)으로 ready초까지 버팀 → 낮은 준비(= 서기)로 내림.
		# chain = 앞 동작이 아직 set이면(ready 전) 트는 판 — set에서 바로 시작해 연사 중 활이 내려갔다 올라오지 않음.
		"combo": [
			{"anim": "h_atk1", "chain": "h_atk1_c", "ready": 1.05, "from": 0.0, "hit": 0.17, "one_hand": true, "warp": [[9.0, 1.0]]},   # 허리에서 채어 올리며 턱까지 당겨 쏨
			{"anim": "h_atk2", "chain": "h_atk2_c", "ready": 1.05, "from": 0.0, "hit": 0.15, "one_hand": true, "warp": [[9.0, 1.0]]},   # 오른쪽으로 디디며 활을 눕혀 빠르게
			{"anim": "h_atk3", "chain": "h_atk3_c", "ready": 1.25, "from": 0.0, "hit": 0.36, "one_hand": true, "warp": [[9.0, 1.0]]},   # 낮춰 끝까지 당겨 버팀 → 반동
		],
		# 피하기: 웅크려 박차고 낮게 미끄러지듯 질주(활은 뒤로 눕혀 끎) → 오른손 땅 짚고 미끄러져 멈춤 → 낮은 준비로
		"dash": {"anim": "h_dash", "from": 0.0, "hit": 0.22, "one_hand": true, "warp": [[9.0, 1.0]]},
		"skills": {
			&"bitsal": {"anim": "h_fan", "chain": "h_fan_c", "ready": 1.0, "from": 0.0, "hit": 0.26, "warp": [[9.0, 1.0]]},      # 내디뎌 낮게 파고들며 눕힌 활로 쓸어 부채꼴(g1.3.398)
			&"hwae": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[9.0, 1.0]]},      # 오른발을 빼 낮게 앉아 하늘로 신호 화살(g1.3.398)
			&"matbaram": {"anim": "h_leap", "chain": "h_leap_c", "ready": 0.72, "from": 0.0, "hit": 0.22, "warp": [[9.0, 1.0]]},     # 뒤로 뛰며 공중에서 당겨 쏨
			&"sal": {"anim": "h_pierce", "chain": "h_pierce_c", "ready": 1.22, "from": 0.0, "hit": 0.6, "warp": [[9.0, 1.0]]},    # 내디뎌 버티며 길게 당김 → 반동에 두 발이 밀림(g1.3.398)
			&"gatbalgi": {"anim": "h_dawn", "chain": "h_dawn_c", "ready": 1.08, "from": 0.0, "hit": 0.5, "warp": [[9.0, 1.0]]},          # 웅크렸다 무릎 접고 뛰어올라 하늘 높이(g1.3.398)
			# g1.3.189 몸 기술 새 여섯(tools/assets/forge/hunter_arts.py) — hit = 첫 화살이 시위를 떠나는 순간 = strikes[0].t
			&"sonagi": {"anim": "h_rapid", "chain": "h_rapid_c", "ready": 1.45, "from": 0.0, "hit": 0.2, "warp": [[9.0, 1.0]]},     # 두 발을 넓게 벌려 낮게 버티고 여덟 번(g1.3.398)
			&"deot": {"anim": "h_trap", "chain": "h_trap_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[9.0, 1.0]]},        # 뛰어올라 공중에서 아래로 땅에 내리꽂음(g1.3.398)
			&"dolgae": {"anim": "h_twist", "chain": "h_twist_c", "ready": 1.1, "from": 0.0, "hit": 0.42, "warp": [[9.0, 1.0]]},     # 골반째 감았다 디디며 풀어 활을 돌려 놓음(g1.3.398)
			&"mulsujebi": {"anim": "h_skip", "chain": "h_skip_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[9.0, 1.0]]},    # 옆으로 깊이 앉아 눕힌 활로 낮게 → 튕겨 올림(g1.3.398)
			&"maenun": {"anim": "h_hawk", "chain": "h_hawk_c", "ready": 1.62, "from": 0.0, "hit": 1.0, "warp": [[9.0, 1.0]]},      # 무릎 꿇고 거궁 → 만작 → 숨 멈춤 → 발시(g1.3.398)
			&"jachwi": {"anim": "h_seek", "chain": "h_seek_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[9.0, 1.0]]},      # 숙였다 발끝으로 서며 온몸 젖혀 하늘로 한 발(g1.3.398)
			# g1.3.297 활 전직 넷 — 동작은 빌려 씀(연출 전). hit = 첫 판정 시간(시트 기술_동작 타격 구간 안)
			&"saetbyeol": {"anim": "h_star", "chain": "h_star_c", "ready": 1.2, "from": 0.0, "hit": 0.6, "warp": [[9.0, 1.0]]},   # 꿇어앉아 활 끝을 땅에 박고 온몸으로 당김 → 반동에 활 끝이 튀고 몸이 밀림(g1.3.405)
			&"oejul": {"anim": "h_strings", "chain": "h_strings_c", "ready": 1.42, "from": 0.0, "hit": 0.5, "warp": [[9.0, 1.0]]},   # 하늘로 흩어 쏘고 → 시위 손으로 하늘의 줄을 움켜쥐어 옆으로 크게 끌어내림(g1.3.405)
			&"yeoubi": {"anim": "h_sunrain", "chain": "h_sunrain_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[9.0, 1.0]]},      # 가슴 펴고 하늘 높이 0.12초마다 세 발(왼·가운데·오른), 걸을 땐 다리 층(g1.3.405)
			&"eoksu": {"anim": "h_rain", "chain": "h_rain_c", "ready": 1.4, "from": 0.0, "hit": 0.5, "warp": [[9.0, 1.0]]},      # 낮게 버티고 활을 눕혀 하늘로 다발 한 번 → 젖혀 올려다봄(g1.3.388)
			# 12-23 쌍석궁(hx) 기술 열둘 — 장궁 동작을 빌림(연출 전, wip). 맞는 순간을 첫 판정 시간에 맞춘 빠르기(scripts/hx.py가 셈)
			&"buchaetsal": {"anim": "h_rapid", "chain": "h_rapid_c", "ready": 1.45, "from": 0.0, "hit": 0.2, "warp": [[0.2, 2.000], [9.0, 1.0]]},
			&"jaengeoleum": {"anim": "h_fan", "chain": "h_fan_c", "ready": 1.0, "from": 0.0, "hit": 0.26, "warp": [[0.26, 1.300], [9.0, 1.0]]},
			&"bulttong": {"anim": "h_skip", "chain": "h_skip_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 1.000], [9.0, 1.0]]},
			&"gongjungjebi": {"anim": "h_leap", "chain": "h_leap_c", "ready": 0.72, "from": 0.0, "hit": 0.22, "warp": [[0.22, 0.880], [9.0, 1.0]]},
			&"bamsongi": {"anim": "h_trap", "chain": "h_trap_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 0.938], [9.0, 1.0]]},
			&"twibap": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[0.34, 1.133], [9.0, 1.0]]},
			&"jangdaebi": {"anim": "h_hawk", "chain": "h_hawk_c", "ready": 1.62, "from": 0.0, "hit": 1.0, "warp": [[1.0, 1.163], [9.0, 1.0]]},
			&"geomijul": {"anim": "h_seek", "chain": "h_seek_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[0.4, 1.143], [9.0, 1.0]]},
			&"juldaleum": {"anim": "h_twist", "chain": "h_twist_c", "ready": 1.1, "from": 0.0, "hit": 0.42, "warp": [[0.42, 1.400], [9.0, 1.0]]},
			&"baramkkot": {"anim": "h_dawn", "chain": "h_dawn_c", "ready": 1.08, "from": 0.0, "hit": 0.5, "warp": [[0.5, 1.667], [9.0, 1.0]]},
			&"olmu": {"anim": "h_leap", "chain": "h_leap_c", "ready": 0.72, "from": 0.0, "hit": 0.22, "warp": [[0.22, 1.833], [9.0, 1.0]]},
			&"beoljip": {"anim": "h_trap", "chain": "h_trap_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 0.600], [9.0, 1.0]]},
			# 12-23 대쇠뇌(hvx) 기술 열둘 — 장궁 동작을 빌림(연출 전, wip). 맞는 순간을 첫 판정 시간에 맞춘 빠르기(scripts/hvx.py가 셈)
			&"ubak": {"anim": "h_rapid", "chain": "h_rapid_c", "ready": 1.45, "from": 0.0, "hit": 0.2, "warp": [[0.2, 0.571], [9.0, 1.0]]},
			&"daemot": {"anim": "h_pierce", "chain": "h_pierce_c", "ready": 1.22, "from": 0.0, "hit": 0.6, "warp": [[0.6, 1.333], [9.0, 1.0]]},
			&"dokkaebibul": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[0.34, 0.850], [9.0, 1.0]]},
			&"dwitgeoleum": {"anim": "h_leap", "chain": "h_leap_c", "ready": 0.72, "from": 0.0, "hit": 0.22, "warp": [[0.22, 1.833], [9.0, 1.0]]},
			&"geumul": {"anim": "h_trap", "chain": "h_trap_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 0.667], [9.0, 1.0]]},
			&"hambaknun": {"anim": "h_seek", "chain": "h_seek_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[0.4, 0.800], [9.0, 1.0]]},
			&"sswaegi": {"anim": "h_hawk", "chain": "h_hawk_c", "ready": 1.62, "from": 0.0, "hit": 1.0, "warp": [[1.0, 1.000], [9.0, 1.0]]},
			&"sanulrim": {"anim": "h_pierce", "chain": "h_pierce_c", "ready": 1.22, "from": 0.0, "hit": 0.6, "warp": [[0.6, 2.000], [9.0, 1.0]]},
			&"bulgama": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[0.34, 0.680], [9.0, 1.0]]},
			&"bulbada": {"anim": "h_dawn", "chain": "h_dawn_c", "ready": 1.08, "from": 0.0, "hit": 0.5, "warp": [[0.5, 0.357], [9.0, 1.0]]},
			&"jaksal": {"anim": "h_seek", "chain": "h_seek_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[0.4, 1.143], [9.0, 1.0]]},
			&"kkochi": {"anim": "h_hawk", "chain": "h_hawk_c", "ready": 1.62, "from": 0.0, "hit": 1.0, "warp": [[1.0, 0.769], [9.0, 1.0]]},
		},
	},
	"mage": {
		"combo": [
			{"anim": "l_atk1", "from": 0.0, "hit": 0.2, "one_hand": true, "warp": [[9.0, 1.0]]},    # 지팡이를 한 손으로 찔러 등불 끝을 앞으로
			{"anim": "l_atk2", "from": 0.0, "hit": 0.2, "one_hand": true, "warp": [[9.0, 1.0]]},    # 지팡이를 눕혀 오른쪽→왼쪽으로 휘두름
			{"anim": "l_atk3", "from": 0.0, "hit": 0.4, "one_hand": true, "warp": [[9.0, 1.0]]},    # 왼손으로 허공에 세 획 → 두 손으로 내지름
		],
		# 빛 건너기(점멸 0.12초): 몸을 웅크려 빛으로 접혔다가 건너편에서 팔을 펼치며 내려섬
		"dash": {"anim": "l_dash", "from": 0.0, "hit": 0.12, "one_hand": true, "warp": [[9.0, 1.0]]},
		"skills": {
			&"doenseori": {"anim": "l_frost", "from": 0.0, "hit": 0.52, "warp": [[9.0, 1.0]]},    # 왼손으로 허공에 글자를 쓰고 손바닥을 내던짐
			&"ingeol": {"anim": "l_ember", "from": 0.0, "hit": 0.44, "warp": [[9.0, 1.0]]},    # 낮춰 호를 긋고 → 들어 멈췄다 → 디디며 내리쳐 새김(g1.3.398)
			&"chorong": {"anim": "l_ward", "from": 0.0, "hit": 0.45, "warp": [[9.0, 1.0]]},     # 웅크렸다 발끝으로 서며 들어 → 내리꽂고 왼손 펼침(g1.3.398)
			&"daenggim": {"anim": "l_chant", "from": 0.0, "hit": 0.5, "warp": [[9.0, 1.0]]},      # 옆 땅에 짚고 읊다가 왼팔을 쳐내며 젖힘(g1.3.398, 빌린 l_read 대신)
			&"haeneomi": {"anim": "l_sunset", "from": 0.0, "hit": 1.15, "warp": [[9.0, 1.0]]},       # 머리 위로 해를 부름 → 앞으로 내려쳐 떨어뜨림
			# g1.3.308·309 다시 짠 지팡이 기술 열 — 동작은 있는 것을 빌려 첫 판정 박자만 맞춤(그래픽 멈춤 동안, 연출 전)
			&"byeorak": {"anim": "l_bolt", "from": 0.0, "hit": 0.3, "warp": [[9.0, 1.0]]},   # 지팡이 끝으로 번개 글자 한 획 → 곧추 세우며 왼손바닥으로 자리를 짚음(g1.3.388)
			&"bandi": {"anim": "l_flow", "from": 0.0, "hit": 0.67, "warp": [[9.0, 1.0]]},   # g1.3.392 제 동작: 등불 열고 뛰어 흘러가 내려서며 들어 올림
			&"sareoreum": {"anim": "l_icewave", "from": 0.0, "hit": 0.35, "warp": [[9.0, 1.0]]},   # 두 손으로 물미를 뒤에서 앞으로 긁어 와 지팡이째 들어 올림 · 왼손바닥 밀어 올림(g1.3.389)
			&"geuneul": {"anim": "l_dusk", "from": 0.0, "hit": 0.26, "warp": [[9.0, 1.0]]},   # 왼손으로 빛을 움켜쥐어 끌어내리며 지팡이를 짧게 꽂고 웅크려 버팀(g1.3.389)
			&"haetgwi": {"anim": "l_sunspear", "from": 0.0, "hit": 0.8, "warp": [[9.0, 1.0]]},   # 두 손으로 세워 모음 → 0.8초 높이 내밀어 받치고 반동을 떨며 버팀(g1.3.389)
			&"jinggeomdari": {"anim": "l_hop", "from": 0.0, "hit": 0.27, "warp": [[9.0, 1.0]]},   # g1.3.392 제 동작: 문자마다 내려서 짚기 넷 → 큰 진에 내리꽂음
			&"deungdae": {"anim": "l_tower", "from": 0.0, "hit": 0.5, "warp": [[9.0, 1.0]]},   # g1.3.392 제 동작: 발 구르며 내리꽂고 왼손으로 탑을 끌어올림
			&"boreumdal": {"anim": "l_moon", "from": 0.0, "hit": 0.6, "warp": [[9.0, 1.0]]},   # g1.3.399 제 동작: 머리 위에서 지팡이로 원을 그려 → 0.6초 곧추 찔러 올려 달을 올려다봄
			&"ieumjul": {"anim": "l_sentence", "from": 0.0, "hit": 0.35, "warp": [[9.0, 1.0]]},   # g1.3.399 제 동작: 앉아 왼손으로 땅을 쓸어 → 0.35초 퍼 올리고 왼팔로 몸에 감음
			&"siltarae": {"anim": "l_storm", "from": 0.0, "hit": 0.48, "warp": [[9.0, 1.0]]},   # g1.3.399 제 동작: 지팡이를 뒤집어 붓처럼 → 0.48~1.18초 몸을 돌리며 땅에 여섯 획 → 1.2초 튕겨 올림
		},
	},
}


## 「다른 기술」이 된 변화의 몸동작(진화 def.form → 동작). 바탕 기술과 몸짓부터 달라야 한다. hit = 첫 판정 시간에 맞춤(warp).
const FORM_CLIPS := {
	"tornado": {"anim": "gs_swing", "from": 0.0, "hit": 0.55, "one_hand": false, "warp": [[0.55, 1.375], [9.0, 1.0]], "until": 1.1},
	"sky_sword": {"anim": "b_ram", "from": 0.35, "hit": 0.95, "one_hand": false, "warp": [[0.95, 1.2], [9.0, 1.0]], "until": 1.5, "glow": 1.0},
	"rain": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[9.0, 1.0]]},
	"fence": {"anim": "h_seek", "chain": "h_seek_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[9.0, 1.0]]},
	"jet": {"anim": "l_sunspear", "from": 0.0, "hit": 0.8, "loop": [0.95, 1.35], "warp": [[0.8, 2.0], [9.0, 0.7]]},
	"ice": {"anim": "l_icewave", "from": 0.0, "hit": 0.35, "warp": [[9.0, 1.0]]},
	"orbit": {"anim": "b_throw", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": [[9.0, 1.0]], "until": 0.7},
	"wave": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[9.0, 1.0]], "until": 1.0},
	"lava": {"anim": "b_exec", "from": 0.0, "hit": 0.48, "one_hand": true, "warp": [[9.0, 1.0]], "until": 1.0},
	"quake": {"anim": "b_leap_slam", "from": 0.30, "hit": 1.32, "one_hand": false, "warp": [[0.55, 2.78], [1.26, 1.65], [1.32, 3.0], [9.0, 1.2]], "until": 1.75, "glow": 0.8},
	"bomb": {"anim": "h_pierce", "chain": "h_pierce_c", "ready": 1.22, "from": 0.0, "hit": 0.6, "warp": [[9.0, 1.0]]},
	"stars": {"anim": "h_dawn", "chain": "h_dawn_c", "ready": 1.08, "from": 0.0, "hit": 0.5, "warp": [[9.0, 1.0]]},
	"cloud": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[9.0, 1.0]]},
	"comet": {"anim": "l_sunset", "from": 0.0, "hit": 1.15, "warp": [[1.15, 1.6], [9.0, 1.0]]},
	"orb": {"anim": "l_atk3", "from": 0.0, "hit": 0.4, "one_hand": true, "warp": [[9.0, 1.0]]},
	# 셋째 묶음(12-23 밤): 모두 있는 동작을 빌림 — 전용 동작은 동작 스레드가 만드는 중
	"gather": {"anim": "b_ram", "from": 0.35, "hit": 0.95, "one_hand": false, "warp": [[0.95, 1.429], [9.0, 1.0]], "until": 1.45, "glow": 1.0},
	"blink": {"anim": "b_exec", "from": 0.2, "hit": 0.48, "one_hand": true, "warp": [[0.48, 1.167], [9.0, 1.0]], "until": 1.0},
	"pillars": {"anim": "b_shatter", "from": 0.0, "hit": 0.36, "one_hand": false, "warp": [[0.36, 0.9], [9.0, 1.0]], "until": 1.0},
	"zigzag": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.45, 0.776], [9.0, 1.0]], "until": 0.95},
	"ricochet": {"anim": "b_throw", "from": 0.0, "hit": 0.3, "one_hand": true, "warp": [[0.3, 1.0], [9.0, 1.0]], "until": 1.0},
	"wind_edge": {"anim": "b_gale", "from": 0.0, "hit": 0.25, "one_hand": false, "warp": [[0.25, 0.833], [9.0, 1.0]], "until": 0.8},
	"late_cut": {"anim": "b_charge", "from": 0.0, "hit": 0.45, "one_hand": false, "warp": [[0.45, 1.607], [9.0, 1.0]], "until": 0.95},
	"leap_far": {"anim": "b_leap_slam", "from": 0.3, "hit": 1.32, "one_hand": false, "warp": [[1.32, 1.214], [9.0, 1.0]], "until": 1.75, "glow": 1.0},
	"scatter": {"anim": "b_flurry", "from": 0.0, "hit": 0.15, "one_hand": false, "warp": [[0.15, 0.75], [9.0, 1.0]], "until": 1.27},
	"three_beat": {"anim": "b_atk1", "from": 0.08, "hit": 0.42, "one_hand": true, "warp": [[0.42, 1.545], [9.0, 1.0]], "until": 0.8},
	"three_beat_end": {"anim": "b_leap_slam", "from": 0.3, "hit": 1.32, "one_hand": false, "warp": [[1.32, 2.267], [9.0, 1.0]], "until": 1.75, "glow": 1.0},
	"wind_lane": {"anim": "h_twist", "chain": "h_twist_c", "ready": 1.1, "from": 0.0, "hit": 0.42, "warp": [[0.42, 1.0], [9.0, 1.0]]},
	"backstep": {"anim": "h_leap", "chain": "h_leap_c", "ready": 0.72, "from": 0.0, "hit": 0.22, "warp": [[0.22, 2.2], [9.0, 1.0]]},
	"returning": {"anim": "h_fan", "chain": "h_fan_c", "ready": 1.0, "from": 0.0, "hit": 0.26, "warp": [[0.26, 1.0], [9.0, 1.0]]},
	"run_shot": {"anim": "h_rapid", "chain": "h_rapid_c", "ready": 1.45, "from": 0.0, "hit": 0.2, "warp": [[0.2, 1.0], [9.0, 1.0]]},
	"carried_fire": {"anim": "h_dawn", "chain": "h_dawn_c", "ready": 1.08, "from": 0.0, "hit": 0.5, "warp": [[0.5, 2.0], [9.0, 1.0]]},
	"powder_beacon": {"anim": "h_trap", "chain": "h_trap_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 0.882], [9.0, 1.0]]},
	"share_net": {"anim": "h_sky", "chain": "h_sky_c", "ready": 1.1, "from": 0.0, "hit": 0.34, "warp": [[0.34, 1.133], [9.0, 1.0]]},
	"hunting_trap": {"anim": "h_trap", "chain": "h_trap_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 1.0], [9.0, 1.0]]},
	"storm_seed": {"anim": "h_skip", "chain": "h_skip_c", "ready": 0.85, "from": 0.0, "hit": 0.3, "warp": [[0.3, 1.0], [9.0, 1.0]]},
	"three_shots": {"anim": "h_pierce", "chain": "h_pierce_c", "ready": 1.22, "from": 0.0, "hit": 0.6, "warp": [[0.6, 1.5], [9.0, 1.0]]},
	"constellation": {"anim": "h_seek", "chain": "h_seek_c", "ready": 1.15, "from": 0.0, "hit": 0.4, "warp": [[0.4, 0.889], [9.0, 1.0]]},
	# 넷째 묶음(12-24, 점등사): 모두 있는 동작을 빌림
	"thunder_steps": {"anim": "l_ward", "from": 0.0, "hit": 0.45, "warp": [[0.45, 2.25], [9.0, 1.0]]},
	"thunder_spear": {"anim": "l_atk3", "from": 0.0, "hit": 0.4, "warp": [[0.4, 1.176], [9.0, 1.0]]},
	"lantern_tide": {"anim": "l_flow", "from": 0.0, "hit": 0.3, "warp": [[0.3, 1.875], [9.0, 1.0]]},
	"great_lantern": {"anim": "l_tower", "from": 0.0, "hit": 0.5, "warp": [[0.5, 1.25], [9.0, 1.0]]},
	"great_lantern_pop": {"anim": "l_atk1", "from": 0.0, "hit": 0.2, "warp": [[0.2, 1.667], [9.0, 1.0]]},
	"ice_wall": {"anim": "l_icewave", "from": 0.0, "hit": 0.35, "warp": [[0.35, 1.0], [9.0, 1.0]]},
	"snow_cloak": {"anim": "l_sentence", "from": 0.0, "hit": 0.35, "warp": [[0.35, 1.4], [9.0, 1.0]]},
	"snow_cloak_break": {"anim": "l_chant", "from": 0.0, "hit": 0.5, "warp": [[0.5, 4.167], [9.0, 1.0]]},
	"moving_shade": {"anim": "l_dusk", "from": 0.0, "hit": 0.26, "warp": [[0.26, 1.0], [9.0, 1.0]]},
	"swallowed_light": {"anim": "l_moon", "from": 0.0, "hit": 0.6, "warp": [[0.6, 1.2], [9.0, 1.0]]},
	"bent_ray": {"anim": "l_atk1", "from": 0.0, "hit": 0.2, "warp": [[0.2, 0.667], [9.0, 1.0]]},
	"light_blade": {"anim": "l_storm", "from": 0.0, "hit": 0.48, "warp": [[0.48, 1.6], [9.0, 1.0]]},
	"glyph_swap": {"anim": "l_dash", "from": 0.0, "hit": 0.12, "warp": [[0.12, 1.0], [9.0, 1.0]]},
	"glyph_hurl": {"anim": "l_hop", "from": 0.0, "hit": 0.27, "warp": [[0.27, 0.771], [9.0, 1.0]]},
}


static func form_clip(pl: Player, base: Dictionary) -> Dictionary:
	return FORM_CLIPS.get(str((pl.skills.get(pl.skill_key, {}) as Dictionary).get("form", "")), base)


## 쥔 새 무기의 동작 칸(KitView DATA: combo·dash·skills — 무기 파일마다 따로). 아직 비었거나 직업 무기면 {}.
## 무기 파일에 없는 기술(직업 공통 룬 글자·낱말 등)은 직업 칸에서 찾는다(skills를 직업 것 위에 겹침).
static func kit_clips(pl: Player) -> Dictionary:
	var kd := KitView.of(pl.weapon)
	if kd.is_empty() or not kd.has("combo"):
		return {}
	var base: Dictionary = CLASS_CLIPS.get(pl.class_id, {})
	var sk: Dictionary = (base.get("skills", SKILL_CLIPS) as Dictionary).duplicate()
	sk.merge(kd.get("skills", {}), true)
	var out := kd.duplicate()
	out["skills"] = sk
	return out


## 이 직업의 평타 동작 목록(파수꾼 = COMBO_CLIPS).
static func combo_clips(cid: String) -> Array:
	return (CLASS_CLIPS[cid]["combo"] as Array) if CLASS_CLIPS.has(cid) else COMBO_CLIPS

var entity: Entity
var model: CharacterModel
var armed := true
var fx: CombatFx
var _last_act := -1
var _last_combo := -1
var _last_act_t := 0.0
var _dash_from := Vector3.ZERO
var recall_on := false          ## 귀환 모으는 중(WorldView가 매 칸 넣음) — 무릎 꿇고 빈손을 머리 위 귀환 문자로(g1.3.152)
var thrown_out := false         ## 던진 무기가 날아다니는 중(WorldView가 매 칸 넣음)
var _getup_t := 0.0             ## 쓰러졌다 일어나는 동작 남은 시간(움직이면 바로 끊김)
const GETUP_CLIP := "x_getup"
var _held_clip := ""            ## 맞아 묶인 동안 튼 동작(g1.3.390) — 풀린 뒤 서 있으면 끝까지


## 사람 모델(주인공 몸 + 동작).
func setup_character(e: Entity, with_sword: bool, kind := "greatsword") -> void:
	entity = e
	armed = with_sword
	model = CharacterModel.new()
	add_child(model)
	model.setup(with_sword, "hero", kind)
	model.inert.carry = true   # 주인공은 손발 속도까지 이어 준다(몬스터는 수가 많아 자세만)
	model.inert.active = true


## 모델이 아직 없는 개체용 캡슐(+ 앞쪽 표시).
func setup(e: Entity, height: float, color: Color) -> void:
	entity = e
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = e.radius
	capsule.height = height
	body.mesh = capsule
	body.material_override = mat
	body.position.y = height * 0.5
	add_child(body)
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(e.radius * 0.9, 0.18, 0.22)
	nose.mesh = box
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = color.lightened(0.45)
	nose.material_override = nose_mat
	nose.position = Vector3(e.radius * 0.85, height * 0.72, 0.0)
	add_child(nose)


const SOFT_POS := 0.05   ## 몸 자리가 규칙 자리에 뒤처지는 시간(초)
const SKILL_POS_K := 0.2 ## 기술 중에는 뒤처짐 × 이만큼(0.01초)
const TURN_MAX := 17.5   ## 그림이 도는 빠르기 한도(라디안/초) = 뒤로 돌기 0.18초
const SOFT_YAW := 0.05   ## 몸 방향이 따라 도는 시간
var _placed := false
var _follow := SpringFollow.new()
var _yaw_v := 0.0


func render(alpha: float) -> void:
	var p := entity.interp_pos(alpha)
	var jumped := Vector2(position.x, position.z).distance_squared_to(p) > 9.0   # 3m 넘게 = 순간 이동(지도 바꿈)
	if entity is Player and (entity as Player).act == Player.Act.DASH:
		# 대시는 순간 이동이 아니다 — 점등사 점멸만 순간이동 그대로 둔다(g1.3.275: 부드럽게 따라가면 1.5~5m를
		# 0.1초 동안 미끄러져 가 점멸이 아니라 빠른 썰매로 보였다, 발 기록 초속 30m)
		jumped = (entity as Player).dash_blink and Vector2(position.x, position.z).distance_squared_to(p) > 0.64
	var yaw := -entity.interp_facing(alpha)
	if jumped or model == null or not _placed:
		_follow.snap(Vector3(p.x, 0.0, p.y))
		_yaw_v = 0.0
		position = _follow.pos
		rotation.y = yaw
		_placed = true
	else:
		# 규칙은 3칸 만에 제 속도·제 방향이 된다(누르면 바로). 그림은 그 꺾임을 몇 프레임에 걸쳐 풀어 툭 튀지 않게(g1.3.194)
		var dt := get_process_delta_time()
		# g1.3.381: 기술이 몸을 옮기는 동안(뒤로 뛰기·도약·회오리)은 거의 바로 따라감. 0.05초 뒤처지면 초속 21m 역풍은 1m, 살별은 0.35m를
		# 내려앉은 뒤에 마저 미끄러져 왔다(발 기록 초속 16→8→3m). 기술 길은 규칙이 이미 곧게 그리므로 꺾임을 풀 일이 없다.
		var lag := SOFT_POS * (SKILL_POS_K if entity is Player and (entity as Player).act == Player.Act.SKILL else 1.0)
		position = _follow.step(Vector3(p.x, 0.0, p.y), lag, dt)
		# g1.3.275: 주인공이 치기·기술·대시를 시작하며 크게 돌 때는 두 배 빠르게(초당 1,800° — 150°를 약 0.08초).
		# 느리게 돌면 디딘 두 발이 몸 둘레로 0.17초 동안 땅을 쓸었다(게임 안 발 기록 move_film.csv, 초속 3~4m).
		var acting := entity is Player and (entity as Player).act != Player.Act.FREE
		var soft := SOFT_YAW * (0.5 if acting else 1.0)
		var tmax := TURN_MAX * (1.8 if acting else 1.0)
		var w := 2.0 / soft   # 도는 빠르기도 이어받는다(SpringFollow와 같은 식)
		var d := angle_difference(yaw, rotation.y)
		var c := (_yaw_v + d * w) * dt
		var turn := clampf((d + c) * exp(-w * dt) - d, -tmax * dt, tmax * dt)
		_yaw_v = clampf((_yaw_v - c * w) * exp(-w * dt), -tmax, tmax)
		rotation.y = wrapf(rotation.y + turn, -PI, PI)
	visible = entity.alive
	if model == null:
		return
	if jumped:
		model.reset_cloak()
	if entity is Player:
		_drive_player(entity as Player)
	else:
		model.locomote(0.0, armed)


var _clip: Dictionary = {}   ## 지금 틀고 있는 평타 동작(COMBO_CLIPS 한 칸)
var _thrown := ""             ## 마지막에 던진 쪽(main·off·both)
var _last_charge := 0.0
var _charged := false
var _clip_left := false      ## 기술 동작이 먼저 끝나 걷기·달리기로 넘어갔나(이 기술이 끝날 때까지)


## 평타 동작 박자: 지금 재생 위치에 맞는 속도로(맞힌 순간 멈춤은 CharacterModel이 따로).
## 앞 동작(길잡이 쏘기)이 아직 겨눔 준비(set)를 버티는 중인가 — ready초 전이면 참.
func _in_ready() -> bool:
	if _clip.is_empty() or not _clip.has("ready"):
		return false
	var a := str(_clip["anim"])
	return model.current == a and model.anim.is_playing() and model.anim.current_animation_position < float(_clip["ready"])


func _tick_clip(speed := -1.0) -> void:
	if _clip.is_empty() or (model.current != str(_clip["anim"]) and model.current != str(_clip.get("run_anim", ""))):
		return
	if _clip.has("run_anim") and speed >= 0.0 and model.anim.is_playing():   # 제자리 ↔ 달리며 도는 판(같은 시간·같은 윗몸, 발만 다름)
		var want := str(_clip["run_anim"]) if speed > 1.5 else str(_clip["anim"])
		if model.current != want and model.has_move(want):
			var at := model.anim.current_animation_position
			model.play_from(want, at, clip_rate(_clip, at), 0.12)
			model.current = want
	if _clip.has("loop") and not model.anim.is_playing():
		# 되풀이 동작이 끝에 닿아 멈춰 버렸으면(12-23 성훈 님 「저 모션인 채로 멈추고 앞으로 공중부양하듯이 날아가는데」 —
		# 회리 b_whirl 길이 0.767초 < 되풀이 끝 0.77초라 0.77초에 몸이 굳고 남은 1.4초를 그 자세로 걸어갔다) 되풀이 처음부터 다시
		var la := model.current if model.current != "" else str(_clip["anim"])
		model.play_from(la, float(_clip["loop"][0]), clip_rate(_clip, float(_clip["loop"][0])), 0.05)
		model.current = la
		return
	var pos := model.anim.current_animation_position
	if _clip.has("then") and pos >= float(_clip["hit"]):   # 놓는 순간: 이어지는 동작(활 놓음·주문 마무리·방벽 받아치기)으로
		if _clip["then"] is Dictionary:
			_start_clip(_clip["then"], 0.08)
			return
		var nx := {"anim": str(_clip["then"]), "from": 0.0, "hit": 99.0, "one_hand": bool(_clip.get("one_hand", true)),
			"warp": [[9.0, 1.0]]}
		model.play_from(str(nx["anim"]), 0.0, 1.0, 0.04)
		_clip = nx
		return
	var le := loop_end(_clip, model.anim.current_animation_length, get_process_delta_time()) if _clip.has("loop") else 0.0
	if _clip.has("loop") and pos >= le:
		pos = float(_clip["loop"][0]) + fmod(pos - float(_clip["loop"][0]), maxf(le - float(_clip["loop"][0]), 0.05))
		model.soften(0.1)
		model.anim.seek(pos, true)   # 회오리: 한 바퀴 구간을 되풀이
	model.set_anim_speed(clip_rate(_clip, pos))


## 되풀이 구간의 끝: 적은 끝과 동작 길이에서 한 장(이번 장 시간 × 재생 빠르기, 최소 0.02초)을 뺀 것 가운데 이른 쪽.
## 끝을 지나 동작이 멈추기 전에 되감는다 — 한 장이 0.04초인 낮은 fps(내장 그래픽 25장)에서도.
static func loop_end(c: Dictionary, length: float, delta: float) -> float:
	var step := maxf(delta * clip_rate(c, float(c["loop"][1])) * 1.5, 0.02)
	return minf(float(c["loop"][1]), length - step)


## 기술 동작이 끝났는데 규칙의 기술은 아직이고 몸이 움직이는 중인가(걸으며 쏘기·돌진 끝자락 등) — 그러면 걷기·달리기로.
## 동작이 먼저 끝나면 마지막 자세로 굳은 채 미끄러져 보였다(12-23). 되풀이 동작은 위 _tick_clip이 되감으므로 해당 없음.
func _clip_done_moving(pl: Player) -> bool:
	if _clip.is_empty() or _clip.has("loop") or pl.cur_speed < 0.25:
		return false
	if model.current != str(_clip["anim"]) and model.current != "":
		return false
	return not model.anim.is_playing() or model.anim.current_animation_position >= model.anim.current_animation_length - 0.02


## 걸으며 쓰는 기술·달리며 쏘기(g1.3.403): 규칙이 기술·쏘기 도중에 몸을 옮기는 동안 다리만 가는 쪽으로 달린다(CharacterModel.walk_legs —
## 윗몸은 기술 동작 그대로 겨눔). 예전엔 기술 동작의 선 다리째 미끄러져 갔다(소나기 갈래 「걸으면서 쏨」 등 walk_k 기술).
## 평타는 길잡이만(달리며 쏘기 combo.run_shoot) — 다른 직업 평타는 디딤 동작(step_anim)이 제 발로 몸을 옮긴다.
func _drive_legs(pl: Player) -> void:
	var on := false
	if pl.cur_speed > 0.3 and pl.held_kind == "":
		if pl.act == Player.Act.SKILL:
			on = (pl.skills.get(pl.skill_key, {}) as Dictionary).has("walk_k")
		elif pl.act == Player.Act.ATTACK:
			on = pl.class_id == "hunter"
	model.walk_legs(Vector3(pl.vel.x, 0.0, pl.vel.y), on, get_process_delta_time())


## 직업 동작 하나를 처음부터(평타·스킬·구르기 공용).
func _start_clip(c: Dictionary, blend := 0.06) -> void:
	if c.has("chain") and _in_ready():
		c = c.duplicate()
		c["anim"] = c["chain"]   # 앞 쏘기가 아직 겨눔 준비(set)면 set에서 시작하는 판(g1.3.188)
	model.play_from(str(c["anim"]), float(c["from"]), clip_rate(c, float(c["from"])), blend)
	model.set_one_hand(bool(c.get("one_hand", true)))
	_clip = c
	_clip_left = false


## 기술이 남긴 것이 끝날 때 몸이 받아 주는 동작(손가락 튕기기·떨어지는 쇠뇌 받기). 서 있을 때만 — 움직이거나 다른 일을 하면 하지 않는다.
func after_clip(anim: String) -> void:
	var pl := entity as Player
	if pl == null or pl.act != Player.Act.FREE or pl.cur_speed > 0.25 or pl.held_kind != "" or not model.has_move(anim):
		return
	_start_clip({"anim": anim, "from": 0.0, "hit": 1.0, "one_hand": true, "warp": [[9.0, 1.0]]}, 0.08)


func _drive_player(pl: Player) -> void:
	var act := int(pl.act)
	var new_act := act != _last_act
	_drive_legs(pl)
	if _body_override(pl, act):
		_last_act = act
		_last_combo = pl.combo_i
		_last_act_t = pl.act_t
		return
	var kd := kit_clips(pl)
	if not kd.is_empty() or CLASS_CLIPS.has(pl.class_id):
		_drive_class(pl, kd if not kd.is_empty() else CLASS_CLIPS[pl.class_id], new_act)
		_last_act = act
		_last_combo = pl.combo_i
		_last_act_t = pl.act_t
		return
	match pl.act:
		Player.Act.ATTACK:
			# 새 타: 행동이 바뀌었거나, 타 번호가 바뀌었거나, 같은 번호로 다시 시작(act_t가 되감김)
			if new_act or pl.combo_i != _last_combo or pl.act_t < _last_act_t:
				var c: Dictionary = COMBO_CLIPS[clampi(pl.combo_i, 0, COMBO_CLIPS.size() - 1)]
				if pl.step_on and c.has("step_anim") and model.anim != null and model.has_move(str(c["step_anim"])):
					c = c.duplicate()
					c["anim"] = c["step_anim"]
				model.play_from(str(c["anim"]), float(c["from"]), clip_rate(c, float(c["from"])), 0.08)
				model.set_one_hand(bool(c["one_hand"]))
				_clip = c
			_tick_clip()
			model.set_speed(pl.cur_speed)
		Player.Act.SKILL:
			var sc: Dictionary = form_clip(pl, SKILL_CLIPS.get(pl.skill_id, SKILL_CLIPS[&"gareum"]))
			var gl := str((pl.skills.get(pl.skill_key, {}) as Dictionary).get("glyph", ""))
			if GLYPH_CLIPS.has(gl):
				sc = GLYPH_CLIPS[gl]
			if new_act or pl.act_t < _last_act_t or (_clip != sc and _clip != sc.get("then", {})):
				model.play_from(str(sc["anim"]), float(sc["from"]), clip_rate(sc, float(sc["from"])), 0.06)
				model.set_one_hand(bool(sc["one_hand"]))
				_clip = sc
				_clip_left = false
				_dash_from = position
			_tick_clip(pl.cur_speed)
			model.glow_req = float(sc.get("glow", 0.0)) * minf(pl.act_t / 0.4, 1.0)   # 들어 올리며 룬이 차오른다
			if _clip_left or _clip_done_moving(pl):
				_clip_left = true
				model.locomote(pl.cur_speed, armed)
			else:
				model.set_speed(pl.cur_speed)
		Player.Act.DASH:
			if new_act:
				_dash_from = position
				# 누운 채 대시(구르며 일어남, g1.3.393): 누운 자세에서 바로 튀면 몸이 한 장면에 서 버려 길게 섞음
				model.play_from(str(DASH_CLIP["anim"]), 0.0, clip_rate(DASH_CLIP, 0.0), 0.14 if model.current.begins_with("x_knock_") else 0.04)
				model.set_one_hand(true)
				_clip = DASH_CLIP
			_tick_clip()
			model.set_speed(pl.cur_speed)
		Player.Act.DOWN:
			if new_act:
				model.restart(_death_clip(pl), 0.12, 1.0)
		_ when pl.use_anim != "":
			# 탐험 상호작용 손 쓰기(g1.3.126): 그릇·주검 = 몸을 숙여 뒤짐, 비석·제단 = 손을 댐
			if model.current != pl.use_anim:
				model.restart(pl.use_anim, 0.15, 1.0)
			model.set_speed(0.0)
		_:
			# g1.3.60: 구르기 뒤 빛나는 띠 한 장(dash_streak)은 '붙인 그림'이라 뺌 — 흙먼지 줄은 SkillFx._tick_steps
			var rec := false
			var mn := model.motion_name
			if (mn in SKILL_MOTIONS.values() or mn == DASH_MOTION) and model.motion_left() > 0.0:
				rec = true
			if not _clip.is_empty() and model.current == str(_clip["anim"]) and model.anim.is_playing() \
					and model.anim.current_animation_position < float(_clip.get("until", 99.0)):
				rec = true   # 평타·대시 마무리(칼이 몸을 지나 내려오고 겨눔으로 — 작가 동작 끝까지)
				_tick_clip()   # 평타·스킬·대시 마무리(규칙의 행동이 먼저 끝나도 몸은 끝까지 내린다)
			if rec and pl.cur_speed < 0.25:
				pass   # 베기 마무리 동작을 끝까지(서 있을 때만 — 움직이면 바로 걷기로)
			else:
				model.locomote(pl.cur_speed, armed)
	if pl.act != Player.Act.ATTACK and pl.act != Player.Act.DASH and pl.act != Player.Act.SKILL and not (not _clip.is_empty() and model.current == str(_clip["anim"])):
		_clip = {}
	if pl.act != Player.Act.SKILL:
		model.glow_req = move_toward(model.glow_req, 0.0, 3.0 * get_process_delta_time())
		_clip_left = false
	_last_act = act
	_last_combo = pl.combo_i
	_last_act_t = pl.act_t


## 직업 공통 몸(g1.3.152 — 성훈 님 16:14 「피격·귀환 다 대충」): 귀환 모으기 = 무릎 꿇고 빈손을 머리 위 문자로 뻗음
## (길잡이는 왼손에 활이라 오른손), 쓰러졌다 귀환 자리에서 일어날 때 = 누운 자세에서 몸을 일으켜 섬. 처리했으면 true.
func _body_override(pl: Player, act: int) -> bool:
	if _last_act == Player.Act.DOWN and act != Player.Act.DOWN:
		var up := _cls_clip(pl, "x_rise_")   # g1.3.390: 직업마다 무기 쥔 채 일어남(예전 공통 x_getup은 활·지팡이가 땅을 뚫음)
		if not model.anim.has_animation(up):
			up = GETUP_CLIP
		_getup_t = model.anim.get_animation(up).length if model.anim.has_animation(up) else 1.2
		model.restart(up, 0.0, 1.0)
		model.set_one_hand(true)
		_clip = {}
	# 맞아 묶임(g1.3.390, balance player.hurt): 비틀거림·넘어져 누움·일어남 — 직업마다 무기 쥔 동작(tools/assets/forge/hurt.py).
	# 비틀거림은 섞는 시간 없이 바로(둥둥 떠 보이지 않게), 일어남은 규칙의 일어나는 시간에 빠르기를 맞춤.
	# 비틀거림은 직업마다 몸이 다름(g1.3.391). 넘어짐·일어남은 실제 사람 몸짓 기록(CMU)에서 — 넘어짐은 셋 다 90_18(발이 쓸려
	# 날려 떨어짐, 393), 일어남은 직업마다(394): 파수꾼 한 무릎 꿇고 대검 짚고, 길잡이 뒤로 짚고 넘어 구름(몸째 옮겨 감), 점등사 지팡이 붙잡고.
	if pl.held_kind != "" and act == Player.Act.FREE:
		var hc := _cls_clip(pl, {"stagger": "x_stag_", "knock": "x_knock_", "rise": "x_rise_"}.get(pl.held_kind, "x_stag_"))
		if model.current != hc and model.anim.has_animation(hc):
			var rate := 1.0
			if pl.held_kind == "rise":
				# 규칙의 일어나는 시간(무적)보다 0.5초 길게 틂 — 남은 끝(서기로 섞임)은 서 있으면 이어 틀고 움직이면 끊김(g1.3.391)
				rate = clampf(model.anim.get_animation(hc).length / (pl.held_t + pl.held_age + 0.5), 1.0, 1.6)
			model.restart(hc, 0.0 if pl.held_kind == "stagger" else 0.06, rate)
			model.set_one_hand(true)
			_clip = {}
			_held_clip = hc
		model.set_speed(0.0)
		return true
	if _held_clip != "":   # 막 풀림: 서 있으면 동작 끝(비틀거림 풀림·일어나 서기)까지
		if act == Player.Act.FREE and model.current == _held_clip and model.anim.is_playing():
			_getup_t = maxf(model.anim.current_animation_length - model.anim.current_animation_position, 0.0) / maxf(absf(model.anim.speed_scale), 0.05)
		_held_clip = ""
	if _getup_t > 0.0:
		_getup_t -= get_process_delta_time()
		if act == Player.Act.FREE and pl.cur_speed < 0.25 and not recall_on:
			model.set_speed(0.0)
			return true
		_getup_t = 0.0
	if recall_on and act == Player.Act.FREE:
		var rc: String = {"hunter": "x_recall_r", "mage": "x_recall_m"}.get(pl.class_id, "x_recall_l")
		if model.current != rc:
			model.restart(rc, 0.2, 1.0)
			model.set_one_hand(true)
			_clip = {}
		model.set_speed(0.0)
		return true
	return false


## 직업 글자를 붙인 동작 이름(파수꾼 b · 길잡이 h · 점등사 m).
func _cls_clip(pl: Player, head: String) -> String:
	var hurt: Dictionary = KitView.of(pl.weapon).get("hurt", {})
	var key := str({"x_stag_": "stagger", "x_knock_": "knock", "x_rise_": "rise"}.get(head, ""))
	if hurt.has(key) and model.anim.has_animation(str(hurt[key])):
		return str(hurt[key])   # 새 무기: 무기 쥔 채 맞음·넘어짐·일어남(KitView hurt)
	return head + str({"hunter": "h", "mage": "m"}.get(pl.class_id, "b"))


## 쓰러짐(죽음): 직업마다 무기를 몸 옆 땅에 눕히는 넘어짐(g1.3.390 — 공통 death_a는 활·지팡이가 땅을 뚫음). 없으면 예전 것.
func _death_clip(pl: Player) -> String:
	var k := _cls_clip(pl, "x_knock_")
	return k if model.anim.has_animation(k) else "death_a"


## 길잡이·점등사 몸: 작가 동작만(대검 열쇠 자세 없음). 행동이 끝나도 동작은 hit 뒤 마무리까지(until) 서 있으면 둔다.
## 새 무기 기술의 두 갈림(12-24): hold = [a, b] 규칙이 기를 모으며 멈춰 있는 동안(def.charge) 그 구간을 되풀이,
## end = 도는·타는 기술이 끝맺음(def.spin_end)에 들면 이어 트는 칸.
func _kit_phase(pl: Player) -> void:
	if _clip.is_empty() or model.current != str(_clip["anim"]):
		return
	var def: Dictionary = pl.skills.get(pl.skill_key, {})
	if _clip.has("end") and def.get("spin_end") is Dictionary and pl.act_t >= float(def.get("time", 2.0)):
		_start_clip(_clip["end"], 0.06)
		return
	if _clip.has("hold") and pl.charge_t > _last_charge and pl.charge_t > 0.0:
		var h: Array = _clip["hold"]
		if model.anim.current_animation_position >= float(h[1]):
			model.soften(0.08)
			model.anim.seek(float(h[0]), true)
		_charged = true
	elif _charged:   # 놓음: 남은 버팀은 건너뛰고 바로 내치기로(판정 때가 맞게)
		_charged = false
		model.soften(0.08)
		model.anim.seek(clip_pos_at(_clip, pl.act_t), true)
	_last_charge = pl.charge_t


## 규칙 시각(초)에 맞는 동작 시각 — 빠르기(warp)를 거꾸로.
static func clip_pos_at(c: Dictionary, act_t: float) -> float:
	var t := float(c.get("from", 0.0))
	var left := act_t
	for seg: Array in c["warp"]:
		var need := (float(seg[0]) - t) / float(seg[1])
		if need >= left:
			return t + left * float(seg[1])
		left -= maxf(need, 0.0)
		t = maxf(t, float(seg[0]))
	return t


## 던진 무기는 손에서 사라지고(KitView thrown = {기술: "main"·"off"·"both"}), 발밑에 까는 방패(ride)는 그 기술 동안만.
func _kit_hands(pl: Player, cc: Dictionary) -> void:
	var id := str(pl.skill_id) if pl.act == Player.Act.SKILL else ""
	var ride: Dictionary = (cc.get("ride", {}) as Dictionary).get(id, {})
	if not ride.is_empty() and (pl.act_t < float(ride.get("from", 0.1)) or (pl.skills.get(pl.skill_key, {}) as Dictionary).get("spin_end") is Dictionary and pl.spin_end_done):
		ride = {}
	var gone := ""
	var thrown: Dictionary = cc.get("thrown", {})
	if thrown.has(id):
		_thrown = str(thrown[id])
		var st: Array = (pl.skills.get(pl.skill_key, {}) as Dictionary).get("strikes", [])
		var at := float((st[0] as Dictionary).get("t", 0.3)) if not st.is_empty() else 0.3
		if pl.act_t >= at and (thrown_out or pl.act_t < at + 0.2):
			gone = _thrown
	elif thrown_out:   # 돌아올 때까지는 무엇을 하든 빈손
		gone = _thrown
	model.show_kit(gone != "main" and gone != "both", gone != "off" and gone != "both", ride)


func _drive_class(pl: Player, cc: Dictionary, new_act: bool) -> void:
	if cc.has("model"):
		_kit_hands(pl, cc)
	match pl.act:
		Player.Act.ATTACK:
			if new_act or pl.combo_i != _last_combo or pl.act_t < _last_act_t:
				var list: Array = cc["combo"]
				_start_clip(list[clampi(pl.combo_i, 0, list.size() - 1)], 0.06)
			_tick_clip()
			model.set_speed(pl.cur_speed)
		Player.Act.SKILL:
			var sc: Dictionary = form_clip(pl, (cc["skills"] as Dictionary).get(pl.skill_id, {}))
			if sc.is_empty():   # 파수꾼 룬 글자(새 무기를 쥐었을 때 — 직업 칸 밖)
				sc = GLYPH_CLIPS.get(str((pl.skills.get(pl.skill_key, {}) as Dictionary).get("glyph", "")), {})
			if (new_act or pl.act_t < _last_act_t) and not sc.is_empty():
				_start_clip(sc, 0.06)
			_tick_clip()
			_kit_phase(pl)
			if _clip_left or _clip_done_moving(pl):
				_clip_left = true
				model.locomote(pl.cur_speed, armed)
			else:
				model.set_speed(pl.cur_speed)
		Player.Act.DASH:
			if new_act and cc.has("dash"):
				_start_clip(cc["dash"], 0.14 if model.current.begins_with("x_knock_") else 0.04)
			elif not cc.has("dash"):
				model.locomote(0.0, armed)   # 점멸: 몸은 그대로 서 있고 자리만 바뀐다(빛 알갱이는 ClassFx)
			_tick_clip()
			model.set_speed(pl.cur_speed)
		Player.Act.DOWN:
			if new_act:
				model.restart(_death_clip(pl), 0.12, 1.0)
		_:
			var rec := false
			if not _clip.is_empty() and model.current == str(_clip["anim"]) and model.anim.is_playing():
				var until := float(_clip.get("until", model.anim.current_animation_length))
				if model.anim.current_animation_position < until - 0.02:
					rec = true
					_tick_clip()
			if rec and pl.cur_speed < 0.25:
				pass
			else:
				_clip = {}
				model.locomote(pl.cur_speed, armed)
