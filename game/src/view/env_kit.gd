class_name EnvKit
extends RefCounted
## 환경 자료 모음: 바닥 재질(look별), 벽 재질, 모델(바위·나무·소품) 메시.
## 한 번 불러온 것은 캐시해서 같은 재질·메시를 여러 곳이 같이 쓴다(그리기 묶음이 줄어 빠름).
## 자료 출처: assets/LICENSES.md (모두 CC0), 만드는 법: tools/assets/build_assets.py

const GROUND_SHADER: Shader = preload("res://src/view/shaders/ground.gdshader")              ## 가장자리 칸(잘라 냄)
const GROUND_SOLID_SHADER: Shader = preload("res://src/view/shaders/ground_solid.gdshader")  ## 안쪽 칸
const GROUND_FAR_SHADER: Shader = preload("res://src/view/shaders/ground_far.gdshader")      ## 지도 바깥 바닥판
const TRI_SHADER: Shader = preload("res://src/view/shaders/env_tri.gdshader")            ## 낮은 돌(가림 없음)
const TRI_OCC_SHADER: Shader = preload("res://src/view/shaders/env_occ_tri.gdshader")    ## 벽·건물(가림 처리)
const UV_SHADER: Shader = preload("res://src/view/shaders/env_uv.gdshader")              ## 사진 질감 모델(채도 조절)
const UV_OCC_SHADER: Shader = preload("res://src/view/shaders/env_occ_uv.gdshader")      ## 나무·큰 바위(가림 처리)
const FLAT_OCC_SHADER: Shader = preload("res://src/view/shaders/env_occ_flat.gdshader")  ## 무늬 없는 색 재질(가림 처리, g1.3.12)
const CARVE_SHADER := preload("res://src/view/shaders/rune_carve.gdshader")
const CARVE_OCC_SHADER := preload("res://src/view/shaders/rune_carve_occ.gdshader")
const WINDOW_SHADER: Shader = preload("res://src/view/shaders/window_glow.gdshader")      ## 불 켜진 창·등불 유리(g1.3.90)
const WINDOW_OCC_SHADER: Shader = preload("res://src/view/shaders/window_glow_occ.gdshader")   ## 같은 것의 가림 처리 사본
const TEX := "res://assets/textures/"
const NOISE_TEX: Texture2D = preload("res://assets/fx/trail_noise.png")   ## 자연 발광 셰이더 잡음(g1.3.59)

## 폐허 조각(tools/assets/ruins_kit.py)의 재질 이름 → 게임 재질. 모델에는 질감을 굽지 않고 이름만 두고,
## 여기서 세계 좌표 삼면 투영 돌·흙 재질로 바꾼다 → 조각마다 질감 파일이 따로 없고, 벽·땅과 돌 크기가 같다.
## tex = assets/textures 질감 이름(없으면 단색), uv = 1m에 질감 몇 장, tint = 곱하는 색, sat = 채도.
const MATS := {
	# g1.3.202 거점 집(고대 룬 공학을 물려받아 고쳐 쓰는 사람들): 재벽돌 · 석회벽 · 굽은 합금판 지붕 · 잿빛 천
	"ash_brick": {"alb": 96, "tex": "ash_brick", "uv": 0.833, "tint": Color(0.6, 0.55, 0.5), "sat": 0.45},
	"lime_plaster": {"alb": 150, "tex": "lime_plaster", "uv": 0.5, "tint": Color(0.82, 0.8, 0.76), "sat": 0.3},
	"alloy_plate": {"alb": 148, "uvtex": "alloy_plate", "tint": Color(0.74, 0.735, 0.71), "sat": 0.14, "grime": 0.35},   # g1.3.261 밝힘(첫 판 116은 게임에서 어두운 양철로 읽힘 — 시대 양식 「흰빛 합금판」)
	"ash_cloth": {"alb": 84, "tex": "canvas", "uv": 1.1, "tint": Color(0.46, 0.43, 0.4), "sat": 0.3},
	# g1.3.262 고대 룬 공학 문명의 흰빛 합금(사람이 주운 판이 아닌 고대 몸 그대로 — 징·이음 없이 정밀한 가공 홈, era_tex.ancient_alloy, 한 장 2m)
	"ancient_alloy_old": {"alb": 92, "uvtex": "ancient_alloy", "tint": Color(0.47, 0.455, 0.43), "sat": 0.16, "grime": 0.7},   # 땅속에서 천 년 그을린 같은 합금
	"ancient_alloy": {"alb": 140, "uvtex": "ancient_alloy", "tint": Color(0.72, 0.725, 0.71), "sat": 0.1, "grime": 0.3},
	# 고대 잔해에 아주 희미하게 남은 회로 빛(흰 금빛, 불빛 호박색과 다름) — 들판에서 「무엇이 아직 살아 있나」 하는 정도만
	"anc_vein": {"shader": "rune_carve", "body": Color(0.13, 0.125, 0.12), "glow": Color(1.0, 0.82, 0.56), "energy": 1.1},   # 고대 석재의 물관(g1.3.562: 곧은 흰 선이 네온으로 보였다)
	# g1.3.208 하늬재 망명 성채: 구리판으로 때운 자리(닳아 어두운 구릿빛) · 밭에 심은 순무 잎
	"copper_patch": {"alb": 98, "tex": "stone_block", "uv": 0.9, "tint": Color(0.6, 0.31, 0.15), "sat": 1.0, "grime": 0.6, "fill": 0.06},
	"leaf_dull": {"color": Color(0.17, 0.22, 0.12), "rough": 0.9},
	"ruin_stone": {"alb": 120, "tex": "stone_wall", "uv": 0.42, "tint": Color(0.66, 0.65, 0.63), "sat": 0.55},
	# g1.3.79: 돌 하나 = 통돌 질감(Poly Haven rock_08). 쌓은 돌벽 질감(stone_wall)은 덩이마다 작은 돌·줄눈이 비쳐 '돌 안의 돌' — 베개·찰흙처럼 읽혔다
	"ruin_block": {"alb": 125, "tex": "stone_block", "uv": 0.5, "tint": Color(0.42, 0.41, 0.4), "sat": 0.3},
	# g1.3.95 무너진 성(시안 a05): 같은 통돌 + 흐린 하늘빛 채움 — 18m 탑의 달 안 닿는 동쪽 면이 L* 8(검정)이었다(시안 그늘 면 18.5)
	"keep_block": {"alb": 145, "tex": "stone_block", "uv": 0.5, "tint": Color(0.42, 0.41, 0.4), "sat": 0.3, "fill": 0.12},
	# g1.3.97 광맥 절벽(시안 a08): 벼랑 바위 질감(지형과 같은 cliff_rock, 같은 크기) + 흐린 하늘빛 채움 — 시안 바위 벽 L* 16~22
	"cliff_stone": {"alb": 100, "tex": "cliff_rock", "uv": 0.16, "tint": Color(0.36, 0.385, 0.4), "sat": 0.1, "fill": 0.3},
	"hearth_rock": {"alb": 72, "tex": "stone_block", "uv": 0.5, "tint": Color(0.36, 0.34, 0.33), "sat": 0.2, "grime": 0.6},   # 바닥 화로 고리(그을린 고대 통돌)
	"under_rock": {"alb": 88, "tex": "cliff_rock", "uv": 0.24, "tint": Color(0.5, 0.465, 0.43), "sat": 0.38},   # 굴 바위 = 바닥 암반(GROUND cave)과 같은 결
	"ore_glow": {"shader": "rune_carve", "body": Color(0.16, 0.075, 0.04), "glow": Color(1.0, 0.42, 0.11), "energy": 1.9, "params": {"alive": 0.62}},   # 주황 광맥(시안 a08 L* 49)
	# 여섯째 징발군의 물건(army_kit.py): 기름 먹인 검은 천, 빛이 바랜 룬 판, 그을음으로 막힌 등 유리. 셋 다 스스로 빛나지 않는다
	"levy_cloth": {"alb": 78, "tex": "canvas", "uv": 0.8, "tint": Color(0.33, 0.325, 0.33), "sat": 0.2},
	"levy_rune": {"alb": 92, "tex": "stone_block", "uv": 0.6, "tint": Color(0.5, 0.47, 0.43), "sat": 0.2},
	"levy_dead_glass": {"color": Color(0.2, 0.19, 0.175), "rough": 0.42},
	# 잔광 도시(glim_kit): 그을린 청회 회벽 · 숯 앉은 밑동 · 켜진 창 · 신호 등 · 버섯 살과 갓
	"gl_wall": {"alb": 104, "uvtex": "stone_block", "tint": Color(0.44, 0.48, 0.54), "sat": 0.22, "grime": 0.75, "dust": 0.2},
	"gl_soot": {"alb": 78, "uvtex": "stone_block", "tint": Color(0.32, 0.335, 0.37), "sat": 0.18, "grime": 0.8, "dust": 0.2},
	"gl_window": {"shader": "window_glow", "energy": 1.9},
	"gl_signal": {"color": Color(0.3, 0.42, 0.16), "emit": Color(0.6, 0.95, 0.3), "energy": 1.6},
	"kp_water": {"color": Color(0.24, 0.36, 0.4), "metal": 0.3, "rough": 0.08},
	"kp_pool": {"color": Color(0.075, 0.095, 0.1), "metal": 0.35, "rough": 0.07, "dark_ok": true},
	"kp_hood": {"alb": 76, "tex": "canvas", "uv": 0.8, "tint": Color(0.3, 0.285, 0.31), "sat": 0.2},
	# 룬 기관 홀(cog_kit)과 그 던전 셋(realm_kit): 검은 통돌 · 닳은 놋쇠 · 그을은 쇠 · 서리와 얼음 · 묘역의 흙빛 돌
	"cg_stone": {"alb": 88, "uvtex": "stone_block", "tint": Color(0.37, 0.365, 0.365), "sat": 0.14, "grime": 0.7, "dust": 0.25},
	"cg_brass": {"alb": 98, "uvtex": "ancient_alloy", "tint": Color(0.52, 0.41, 0.26), "sat": 0.42, "grime": 0.75},
	"cg_soot": {"alb": 80, "uvtex": "ancient_alloy", "tint": Color(0.34, 0.33, 0.32), "sat": 0.14, "grime": 0.8},
	"cg_frost": {"alb": 158, "tex": "lime_plaster", "uv": 1.6, "tint": Color(0.6, 0.67, 0.71), "sat": 0.0, "grime": 0.0},
	"cs_ice": {"alb": 126, "tex": "cliff_rock", "uv": 0.42, "tint": Color(0.4, 0.55, 0.62), "sat": 0.0, "grime": 0.0},
	"cs_deep": {"alb": 84, "tex": "cliff_rock", "uv": 0.3, "tint": Color(0.3, 0.47, 0.55), "sat": 0.0, "grime": 0.0},
	"cs_clear": {"color": Color(0.44, 0.56, 0.62, 0.34), "metal": 0.1, "rough": 0.08, "clear": true},
	"cs_man": {"color": Color(0.17, 0.165, 0.165), "rough": 0.7, "dark_ok": true},
	# 7막의 땅 셋(last_kit): 재로 빚은 집 · 갉힌 껍데기 · 봉인의 돌과 못
	"em_wall": {"alb": 92, "uvtex": "stone_block", "tint": Color(0.46, 0.415, 0.39), "sat": 0.16, "grime": 0.8, "dust": 0.45},
	"em_burnt": {"alb": 74, "uvtex": "stone_block", "tint": Color(0.3, 0.275, 0.265), "sat": 0.12, "grime": 0.7, "dust": 0.3},
	"em_skin": {"color": Color(0.52, 0.42, 0.36), "rough": 0.75},
	"ec_shell": {"alb": 74, "tex": "shroom_cap", "uv": 1.1, "tint": Color(0.46, 0.36, 0.29), "sat": 0.4, "grime": 0.6},
	"ec_wing": {"alb": 98, "tex": "shroom_gill", "uv": 1.3, "tint": Color(0.52, 0.47, 0.4), "sat": 0.35, "grime": 0.5},
	"bh_wax": {"alb": 132, "tex": "shroom_gill", "uv": 0.9, "tint": Color(0.66, 0.53, 0.36), "sat": 0.5, "grime": 0.35},
	"sl_stone": {"alb": 92, "uvtex": "stone_block", "tint": Color(0.42, 0.43, 0.46), "sat": 0.16, "grime": 0.7, "dust": 0.3},
	"sl_nail": {"alb": 104, "uvtex": "ancient_alloy", "tint": Color(0.5, 0.48, 0.45), "sat": 0.2, "grime": 0.6},
	"tb_stone": {"alb": 96, "uvtex": "stone_block", "tint": Color(0.47, 0.43, 0.375), "sat": 0.22, "grime": 0.7, "dust": 0.35},
	"tb_lid": {"alb": 116, "uvtex": "stone_block", "tint": Color(0.56, 0.52, 0.46), "sat": 0.2, "grime": 0.5, "dust": 0.45},
	"gl_stem": {"alb": 104, "tex": "shroom_stem", "uv": 1.2, "tint": Color(0.52, 0.48, 0.42), "sat": 0.3, "grime": 0.4},
	"gl_cap": {"alb": 78, "tex": "shroom_cap", "uv": 0.9, "tint": Color(0.44, 0.34, 0.28), "sat": 0.4, "grime": 0.4},
	"gl_capglow": {"color": Color(0.36, 0.46, 0.4), "emit": Color(0.4, 0.75, 0.6), "energy": 0.6},
	# 룬 대성당(minster_kit): 이음매 없는 은빛 돌 · 눌려 흐려진 돌 · 얇은 은판
	"ms_silver": {"alb": 132, "uvtex": "stone_block", "tint": Color(0.6, 0.62, 0.65), "sat": 0.1, "grime": 0.45, "dust": 0.3},
	"ms_dull": {"alb": 100, "uvtex": "stone_block", "tint": Color(0.46, 0.475, 0.505), "sat": 0.1, "grime": 0.55, "dust": 0.4},
	"ms_plate": {"alb": 112, "uvtex": "ancient_alloy", "tint": Color(0.55, 0.57, 0.61), "sat": 0.08, "grime": 0.45},
	# 무너진 나라의 터(heama_kit): 이음매 없는 흰 석재, 그늘진 석재, 깨진 유리, 접은 차양, 왕관의 합금판, 은빛 종
	"hm_white": {"alb": 128, "uvtex": "stone_block", "tint": Color(0.66, 0.655, 0.635), "sat": 0.12, "grime": 0.5, "dust": 0.3},
	"hm_shade": {"alb": 108, "uvtex": "stone_block", "tint": Color(0.52, 0.52, 0.53), "sat": 0.12, "grime": 0.6, "dust": 0.35},
	"hm_glass": {"color": Color(0.52, 0.6, 0.64), "metal": 0.35, "rough": 0.12},
	"hm_cloth": {"alb": 92, "tex": "canvas", "uv": 0.9, "tint": Color(0.5, 0.42, 0.33), "sat": 0.35},
	"hm_dust": {"alb": 112, "tex": "ground_dirt", "uv": 0.33, "tint": Color(0.55, 0.54, 0.52), "sat": 0.15, "grime": 0.0},
	"hm_slate": {"color": Color(0.1, 0.105, 0.115), "rough": 0.85, "dark_ok": true},
	"hm_bell": {"alb": 116, "uvtex": "ancient_alloy", "tint": Color(0.57, 0.575, 0.585), "sat": 0.1, "grime": 0.6},   # 종이 민짜 회색 통으로 보였다(12-24 대성당 종탑)
	"crown_plate": {"alb": 80, "uvtex": "ancient_alloy", "tint": Color(0.4, 0.41, 0.44), "sat": 0.15, "grime": 0.7},
	# 사슬 황무지(canyon_kit): 층진 붉은 벼랑, 그 틈의 광맥, 녹슨 큰 사슬, 붉은 먼지, 마른 소금 판
	"canyon_rock": {"alb": 100, "tex": "cliff_rock", "uv": 0.2, "tint": Color(0.62, 0.43, 0.34), "sat": 0.5, "fill": 0.1},
	"canyon_dust": {"alb": 104, "tex": "ground_dirt", "uv": 0.31, "tint": Color(0.62, 0.42, 0.31), "sat": 0.5, "grime": 0.0},
	"canyon_vein": {"shader": "rune_carve", "body": Color(0.15, 0.07, 0.04), "glow": Color(1.0, 0.42, 0.11), "energy": 1.4, "params": {"alive": 0.5}},
	"chain_rust": {"alb": 84, "tex": "cliff_rock", "uv": 0.9, "tint": Color(0.46, 0.33, 0.26), "sat": 0.45, "grime": 0.6},
	"salt_red": {"alb": 128, "tex": "cliff_rock", "uv": 0.5, "tint": Color(0.68, 0.42, 0.37), "sat": 0.45},
	"rift_rock": {"alb": 96, "tex": "cliff_rock", "uv": 0.36, "tint": Color(0.5, 0.44, 0.5), "sat": 0.3, "fill": 0.06},   # 작은 심연의 찢긴 켜(rift_kit)
	"mono_stone": {"alb": 104, "tex": "cliff_rock", "uv": 0.34, "tint": Color(0.6, 0.55, 0.49), "sat": 0.34},   # 통돌 기둥·룬 문(mono_kit)
	"mono_core": {"color": Color(0.26, 0.17, 0.1), "metal": 0.7, "rough": 0.55},
	"field_rock": {"alb": 104, "tex": "cliff_rock", "uv": 0.2, "tint": Color(0.56, 0.55, 0.53), "sat": 0.24},   # 들판에 드러난 켜진 암반(crag_*)
	"rubble_stone": {"alb": 115, "tex": "cliff_rock", "uv": 0.42, "tint": Color(0.62, 0.6, 0.57), "sat": 0.28},   # 줄눈 없는 깨진 돌(g1.3.3)
	"ruin_dirt": {"alb": 108, "tex": "ground_dirt", "uv": 0.31, "tint": Color(0.6, 0.58, 0.55), "sat": 0.38, "grime": 0.0},
	# g1.3.79: 깎은 목재(나무껍질 질감은 들보·기둥을 통나무 덩어리로 보이게 했다) — 모델 UV가 결을 따른다(weather.py)
	"ruin_wood": {"alb": 100, "uvtex": "rough_wood", "tint": Color(0.55, 0.48, 0.42), "sat": 0.6},
	# g1.3.96 이끼 낀 거목(시안 a02): 어두운 껍질(모델 UV 결) + 꼭짓점 알파 자리에 쿠션 이끼(직접 만든 질감, 삼면 투영)
	"bark_dry": {"alb": 76, "uvtex": "bark", "tint": Color(0.5, 0.45, 0.4), "sat": 0.3, "normal": 0.8},   # 베어 다듬은 나무의 마른 껍질(이끼 없음)
	"tree_bark": {"alb": 72, "uvtex": "bark", "tint": Color(0.5, 0.52, 0.5), "sat": 0.25, "grime": 0.5, "normal": 0.8,
		"moss": 1.0, "moss_tex": "tree_moss", "moss_alb": 104, "moss_hue": Color(0.43, 0.54, 0.19), "moss_sat": 0.82, "moss_fill": 0.07},
	# g1.3.178 수도원(시대 양식: 합금 늑골로 버틴 검은 돌 · 합금판을 얹은 계단식 고리 지붕)
	"abbey_stone": {"alb": 96, "tex": "stone_block", "uv": 0.34, "tint": Color(0.4, 0.395, 0.4), "sat": 0.16, "fill": 0.12},
	"abbey_alloy": {"alb": 128, "tex": "stone_block", "uv": 0.17, "tint": Color(0.5, 0.5, 0.48), "sat": 0.12, "grime": 0.7, "fill": 0.06},
	"urn_clay": {"alb": 118, "tex": "ground_dirt", "uv": 0.8, "tint": Color(0.52, 0.45, 0.38), "sat": 0.4, "grime": 0.4},
	"abbey_roof": {"alb": 84, "tex": "stone_block", "uv": 0.42, "tint": Color(0.27, 0.28, 0.3), "sat": 0.2, "grime": 0.0, "fill": 0.06},
	"abbey_trim": {"alb": 118, "tex": "stone_floor", "uv": 0.8, "tint": Color(0.48, 0.48, 0.46), "sat": 0.12, "grime": 0.0, "fill": 0.06},
	# g1.3.200 수도원 다듬기: 고대 이음매 없는 검은 석재 · 흰 재 · 재색 천(심지·이불·벽 천) · 식은 금 홈 · 잔불
	"abbey_black": {"alb": 72, "tex": "stone_block", "uv": 0.2, "tint": Color(0.33, 0.33, 0.36), "sat": 0.12, "grime": 0.5, "fill": 0.1},
	"ash_white": {"alb": 150, "tex": "ground_dirt", "uv": 0.5, "tint": Color(0.7, 0.69, 0.68), "sat": 0.03, "grime": 0.0, "fill": 0.06},
	"ash_drift": {"shader": "ash_drift", "body": Color(0.52, 0.51, 0.5)},
	"abbey_cloth": {"alb": 104, "tex": "canvas", "uv": 0.9, "tint": Color(0.47, 0.46, 0.45), "sat": 0.12, "fill": 0.08},
	"scrap_rust": {"alb": 74, "uvtex": "alloy_plate", "tint": Color(0.42, 0.29, 0.215), "sat": 0.45, "grime": 0.9},   # g1.3.479 이름 있는 적이 진 녹슨 쇠판·톱니
	"abbey_gold": {"color": Color(0.34, 0.24, 0.12), "metal": 0.4, "rough": 0.5, "emit": Color(1.0, 0.56, 0.2), "energy": 0.32},
	"fy_melt": {"shader": "molten_flow", "energy": 1.5},   # 쇳물 길의 바닥
	"ember_heart": {"color": Color(0.5, 0.26, 0.1), "emit": Color(1.0, 0.55, 0.2), "energy": 1.5},
	"relay_glow": {"color": Color(0.6, 0.34, 0.13), "emit": Color(1.0, 0.56, 0.22), "energy": 1.0},   # g1.3.231 드랄 문짝의 보초 신호(CharacterModel.DRALL_SIGNAL)
	"rune_slab": {"alb": 92, "tex": "stone_floor", "uv": 0.5, "tint": Color(0.5, 0.49, 0.48), "sat": 0.3, "grime": 0.0},
	"rune_glyph": {"color": Color(0.22, 0.21, 0.2)},
	"rune_crack": {"color": Color(0.16, 0.16, 0.16), "dark_ok": true},
	"conduit_groove": {"shader": "rune_carve", "glow": Color(0.95, 0.42, 0.14), "energy": 0.8},   # g1.3.17: 꺼져 가는 룬 홈(희미한 호박빛 — 아트 규칙 "빛나는 혈관 같은 도관", 입구가 가까워짐을 예고). g1.3.33: 돌 수로 바닥의 끊긴 짧은 금, 빛 0.45→0.14(길 위 주황 띠처럼 튀었다)
	"lamp_iron": {"alb": 78, "uvtex": "alloy_plate", "tint": Color(0.34, 0.34, 0.35), "sat": 0.12, "grime": 0.6},
	"lamp_crystal": {"color": Color(0.36, 0.36, 0.38), "rough": 0.3},
	"statue_stone": {"alb": 125, "tex": "stone_floor", "uv": 0.7, "tint": Color(0.6, 0.6, 0.58), "sat": 0.25},
	"tent_cloth": {"alb": 105, "tex": "canvas", "uv": 0.9, "tint": Color(0.5, 0.38, 0.29), "sat": 0.6},   # 가죽 덧댄 천막(갈색)
	"sack_linen": {"alb": 112, "tex": "canvas", "uv": 0.9, "tint": Color(0.86, 0.75, 0.56), "sat": 0.75},   # 어깨에 메는 곡식 자루
	"pail_water": {"shader": "water_tub", "energy": 1.0, "dark_ok": true},   # 통에 담긴 얕은 물("water"는 깊은 우물의 검은 거울이라 통에서는 구멍처럼 보인다)
	"hay_dry": {"alb": 92, "tex": "cover_grass", "uv": 1.1, "tint": Color(0.6, 0.53, 0.38), "sat": 0.5, "grime": 0.2},   # 마른풀 단
	"tent_inner": {"color": Color(0.05, 0.047, 0.045), "dark_ok": true},
	"tent_rope": {"color": Color(0.46, 0.42, 0.36)},
	"tent_dirt": {"alb": 75, "tex": "canvas", "uv": 0.9, "tint": Color(0.27, 0.22, 0.18), "sat": 0.45},   # g1.3.18: 흙 튄 천막 아랫단
	"fur": {"alb": 75, "tex": "canvas", "uv": 2.6, "tint": Color(0.24, 0.21, 0.19), "sat": 0.3},          # g1.3.18: 용마루에 걸친 털가죽
	"bone": {"alb": 140, "tex": "lime_plaster", "uv": 1.4, "tint": Color(0.72, 0.67, 0.58), "sat": 0.3, "grime": 0.6},                                   # g1.3.18: 부적 뼈
	"wood_cut": {"alb": 106, "tex": "plank", "uv": 0.35, "tint": Color(0.6, 0.5, 0.4), "sat": 0.4},   # g1.3.24: 장작 자른 면(밝은 나이테). 150이던 밝기를 내렸다: 들판의 자른 그루터기가 흰 동그라미로 보였다
	# 잿불 야영지(tools/assets/camp_kit.py, g1.2.0)
	"hide": {"alb": 95, "tex": "canvas", "uv": 1.1, "tint": Color(0.55, 0.38, 0.27), "sat": 0.7},
	"plank": {"alb": 110, "uvtex": "plank", "tint": Color(0.82, 0.72, 0.64), "sat": 0.6},
	# 지붕(g1.3.44): 판자·가죽·서까래와 같은 모양, 집 안에 들어가면 MapView가 이 재질만 옅게 지운다(지붕 사본)
	"roof_plank": {"alb": 105, "uvtex": "plank", "tint": Color(0.82, 0.72, 0.64), "sat": 0.6},
	"roof_wood": {"alb": 88, "uvtex": "rough_wood", "tint": Color(0.55, 0.48, 0.42), "sat": 0.6},
	"roof_hide": {"alb": 90, "tex": "canvas", "uv": 1.1, "tint": Color(0.55, 0.38, 0.27), "sat": 0.7},
	"water": {"shader": "water_still", "energy": 1.0, "dark_ok": true},   # g1.3.91: 검은 거울 + 잔물결 + 물방울 고리(셰이더)
	"flood": {"shader": "flood", "energy": 1.0, "dark_ok": true},   # 고인 얕은 물(map floods)
	"sheet_salt": {"shader": "ground_sheet", "energy": 1.0, "dark_ok": true, "params": {"kind": 0}},   # 땅을 덮은 것(map floods kind)
	"sheet_ash": {"shader": "ground_sheet", "energy": 1.0, "dark_ok": true, "params": {"kind": 1}},
	"sheet_furrow": {"shader": "ground_sheet", "energy": 1.0, "dark_ok": true, "params": {"kind": 2}},
	"sheet_trod": {"shader": "ground_sheet", "energy": 1.0, "dark_ok": true, "params": {"kind": 3}},
	"sheet_ice": {"shader": "ground_sheet", "energy": 1.0, "dark_ok": true, "params": {"kind": 4}},
	"river": {"shader": "river_flow", "energy": 1.0, "dark_ok": true},
	"flag_stone": {"alb": 112, "tex": "stone_road", "uv": 0.22, "tint": Color(0.5, 0.49, 0.47), "sat": 0.3, "grime": 0.0},
	"grass_dry": {"color": Color(0.385, 0.395, 0.385)},   # g1.3.98 땅 덮개 마른 풀(시안 a01 누런 황토)과 같은 빛깔
	"grass_dead": {"color": Color(0.36, 0.365, 0.36)},
	# 빛나는 재질(빛은 내지 않고 스스로 밝기만 — 불빛 수를 늘리지 않는다)
	"rune_ember": {"color": Color(0.35, 0.16, 0.05), "emit": Color(1.0, 0.52, 0.18), "energy": 2.6},
	# 대장간 화덕 숯(g1.3.99 숯불 셰이더): 화덕 가운데 = 모델 좌표 (-1.15, -0.95)(camp_kit2.make_smithy fx·fy), 풀무 바람으로 더 뜨거움
	# 판판한 화덕 바닥이라 조각을 잘게(3cm 숯 부스러기) — 큰 조각은 위에서 표범 무늬로 읽혔다
	"forge_coal": {"shader": "ember_bed", "energy": 1.8, "params": {"hot_c": Vector2(-1.15, -0.95), "hot_r": 0.55, "heat_min": 0.1,
		"glow": Color(1.0, 0.55, 0.2), "ash_cover": 0.05, "fill_glow": 0.4, "cell": 0.03, "crack_w": 0.24}},
	# g1.3.99 숯불(셰이더): 검은 숯 조각 + 빛나는 금 + 윗면 흰 재 + 가운데가 뜨거움. 예전 단색 발광은 위에서 '납작한 주황 원판'(12-21 지적).
	# 불 색(FireFx.PALS)마다 사본: 룬 공방 = 룬 금빛, 작은 심연 = 뒤틀린 자주(같은 세기면 어둡게 읽혀 ×1.5 — 불 교훈 ⑥)
	"ember_bed": {"shader": "ember_bed", "energy": 1.0},
	"ember_ash": {"shader": "ember_bed", "energy": 1.0, "params": {"bed": true, "fill_glow": 1.0, "hot_r": 0.34}},
	"ember_bed_rune": {"shader": "ember_bed", "energy": 1.0, "params": {"cool": Color(0.5, 0.28, 0.06), "glow": Color(1.0, 0.68, 0.24), "hot": Color(1.0, 0.92, 0.7)}},
	"ember_ash_rune": {"shader": "ember_bed", "energy": 1.0, "params": {"bed": true, "fill_glow": 1.0, "hot_r": 0.34,
		"cool": Color(0.5, 0.28, 0.06), "glow": Color(1.0, 0.68, 0.24), "hot": Color(1.0, 0.92, 0.7)}},
	"ember_bed_twist": {"shader": "ember_bed", "energy": 1.5, "params": {"cool": Color(0.3, 0.08, 0.28), "glow": Color(0.7, 0.34, 0.64), "hot": Color(0.95, 0.8, 0.95)}},
	"ember_ash_twist": {"shader": "ember_bed", "energy": 1.5, "params": {"bed": true, "fill_glow": 1.0, "hot_r": 0.34,
		"cool": Color(0.3, 0.08, 0.28), "glow": Color(0.7, 0.34, 0.64), "hot": Color(0.95, 0.8, 0.95)}},
	"bark_char": {"alb": 72, "uvtex": "bark", "tint": Color(0.47, 0.47, 0.48), "sat": 0.04, "normal": 1.2},   # 숯이 된 나무: 단색은 플라스틱으로 보였다(wild_kit)
	"wood_moss": {"alb": 90, "tex": "tree_moss", "uv": 3.1, "tint": Color(0.25, 0.46, 0.19), "sat": 0.9, "grime": 0.0},   # 빛 결정 숲의 이끼(스스로 빛나지 않는다)
	"leaf_wood": {"color": Color(0.21, 0.34, 0.18), "rough": 0.85},   # 숲의 잎과 고사리
	"leaf_lumen": {"color": Color(0.17, 0.3, 0.24), "rough": 0.8, "emit": Color(0.24, 0.56, 0.46), "energy": 0.2},   # 새는 도관의 빛을 마신 어린 잎
	"wood_torn": {"alb": 104, "uvtex": "rough_wood", "tint": Color(0.62, 0.55, 0.47), "sat": 0.45},   # 찢기거나 톱질한 뒤 오래 바랜 속살
	"salt_lick": {"alb": 118, "tex": "cliff_rock", "uv": 0.5, "tint": Color(0.72, 0.62, 0.57), "sat": 0.3},   # 짐승이 핥던 소금 돌(때 묻은 분홍빛)
	"den_dark": {"color": Color(0.045, 0.04, 0.036), "rough": 1.0, "dark_ok": true},   # 굴과 구덩이 속
	"char_stalk": {"color": Color(0.19, 0.176, 0.165), "rough": 0.95},   # 불 놓은 밭의 탄 그루
	"cinder": {"color": Color(0.2, 0.05, 0.02), "emit": Color(1.0, 0.36, 0.08), "energy": 1.1},
	"rune_faint": {"shader": "rune_carve", "glow": Color(1.0, 0.5, 0.16), "energy": 1.5},
	"rune_rubbed": {"shader": "rune_rubbed", "energy": 1.25},   # 탁본한 비석의 새김
	# g1.3.3: 하얗게 뜨던 창 → 안쪽 불빛처럼 낮게(단색 0.75). g1.3.90: 단색은 가까이서 주황 판지·멀리서 어두운 점 → 방 안 불빛 셰이더
	# (아래 노란 불가·위 붉은 그늘·창마다 다른 밝기와 깜박임, 시안 b02·o01). 등불 유리도 같은 재질
	"window_glow": {"shader": "window_glow", "energy": 1.5},
	# 묘역 던전(tools/assets/crypt_kit.py, g1.3.2): 밀랍 초 + 촛불 끝(#ffcf7a)
	"banner_cloth": {"alb": 75, "tex": "canvas", "uv": 0.9, "tint": Color(0.3, 0.3, 0.36), "sat": 0.35},   # 옛 왕국 깃발(g1.3.6)
	# 재로 굳은 시체(tools/assets/ash_kit.py, g1.3.39): 땅보다 희끗한 잿빛 — 어둠 속에서도 사람 모양이 읽히게
	"ash_body": {"alb": 108, "tex": "stone_floor", "uv": 1.3, "tint": Color(0.74, 0.72, 0.69), "sat": 0.08, "grime": 0.0},
	"sleeper": {"color": Color.WHITE, "rough": 0.92},   # 옷·살 빛깔은 꼭짓점 색(tools/assets/sleepers.py)
	"ash_pile": {"alb": 96, "tex": "ground_dirt", "uv": 0.7, "tint": Color(0.66, 0.65, 0.63), "sat": 0.05, "grime": 0.0},
	"wax": {"color": Color(0.78, 0.72, 0.6), "rough": 0.6, "emit": Color(1.0, 0.62, 0.32), "energy": 0.14},   # g1.3.5: 불빛을 머금은 초(어둠 속에서도 초 모양이 읽히게)
	# g1.3.78: 모델 속 촛불 모양은 자리 표시만 — 진짜 불은 MapView._build_candles가 그 자리에 촛불 묶음 판으로(굳은 빛 덩이는 숨김)
	"candle_flame": {"color": Color(0.5, 0.4, 0.24), "emit": Color(1.0, 0.81, 0.48), "energy": 3.0, "hidden": true},
	# 고대 룬 공학 유적·빛나는 자연(tools/assets/runetech_kit.py, g1.3.59 — 아트 규칙 0-7 「이음매 없는 검은 석재 + 흰빛 합금」, 0-6 자연 발광)
	"rt_stone": {"alb": 85, "tex": "stone_floor", "uv": 0.16, "tint": Color(0.15, 0.15, 0.165), "sat": 0.05},
	"rt_alloy": {"alb": 96, "uvtex": "ancient_alloy", "tint": Color(0.5, 0.485, 0.46), "sat": 0.15, "grime": 0.6},   # 12-24: 민짜 금속색이라 불빛을 받으면 흰 띠, 못 받으면 검은 띠였다 → 결 있는 합금
	# g1.3.62: 2.4 → 1.7(웹에서 하얗게 뜸). g1.3.85: 주황(잿불 색) → 흰빛 금(아트 규칙 0-7 「흰빛 합금·빛나는 혈관 같은 도관」 — 불과 구분)
	"rt_circuit": {"shader": "rune_carve", "glow": Color(1.0, 0.48, 0.16), "energy": 1.5},
	"rt_circuit_dead": {"color": Color(0.2, 0.19, 0.18), "rough": 0.7},
	"rt_core": {"color": Color(0.9, 0.78, 0.5), "emit": Color(1.0, 0.86, 0.56), "energy": 4.0},
	"crystal_teal": {"shader": "rune_crystal", "energy": 1.0},   # 어두운 유리 몸 + 모서리·안쪽 결만 빛남(셰이더)
	# 버섯 숲의 버섯(시안 g01, shroom_kit.py): 살은 갈회색, 빛은 주름·가장자리·틈에서만. s = 살이 얇아 비치는 작은 버섯
	"shroom_top": {"shader": "shroom", "skin": "shroom_cap", "energy": 0.5, "params": {"see_through": 1.0, "depth": 1.2, "fill": 0.085, "tint": Color(1.0, 0.95, 0.9)}},
	"shroom_gill": {"shader": "shroom", "skin": "shroom_gill", "energy": 1.5, "params": {"see_through": 1.0}},
	"shroom_stalk": {"shader": "shroom", "skin": "shroom_stem", "energy": 0.5, "params": {"see_through": 1.0, "wash": 0.22, "fill": 0.06}},
	"shroom_top_s": {"shader": "shroom", "skin": "shroom_cap", "energy": 1.15, "params": {"wash": 0.24, "fill": 0.06}},
	# 지하 샘 물(물 밑 청록 빛)
	"water_glow": {"shader": "water_still", "energy": 1.0, "dark_ok": true, "params": {"deep_glow": Vector3(0.03, 0.17, 0.16),
		"sky": Vector3(0.08, 0.13, 0.14), "drip_every": 2.4, "drip_r": 1.6, "pool_r": 7.2}},         # 윗면 어둡고 빛 점, 아랫면 주름이 빛남(셰이더)
	# 세계 넓히기(tools/assets/world_kit.py, g1.3.61): 약탈단 쇠·작은 심연(뒤틀린 룬 = 탁한 자주 #9a5a86, 아트 규칙 0-4)
	"iron_dark": {"alb": 74, "uvtex": "alloy_plate", "tint": Color(0.33, 0.32, 0.33), "sat": 0.12, "grime": 0.7},
	"crystal_violet": {"shader": "rune_crystal", "energy": 0.9, "body": Color(0.06, 0.025, 0.06), "glow": Color(0.68, 0.38, 0.6)},   # g1.3.85: 분홍기 → 탁한 자주(#9a5a86 쪽)
	"rift_void": {"color": Color(0.012, 0.006, 0.014), "flat": true, "dark_ok": true},   # 땅의 균열 속: 거의 검다
	"rift_glow": {"color": Color(0.2, 0.08, 0.18), "emit": Color(0.64, 0.36, 0.56), "energy": 1.9},   # g1.3.85: 탁한 자주 쪽으로
	"void_black": {"color": Color(0.0, 0.0, 0.0), "rough": 1.0, "dark_ok": true},
	# 잿불 야영지 2판(tools/assets/camp_kit2.py, g1.3.77): 폐허에서 걷어 온 판돌 기와 · 지붕을 기운 고대 합금 판(집 안에 들면 옅게) · 쪽지·빨래 천
	"roof_slate": {"alb": 78, "tex": "stone_floor", "uv": 0.7, "tint": Color(0.34, 0.33, 0.33), "sat": 0.2},
	"roof_alloy": {"alb": 80, "uvtex": "alloy_plate", "tint": Color(0.39, 0.38, 0.36), "sat": 0.16, "grime": 0.8},   # 지붕을 기운 합금 판
	"chalk_line": {"color": Color(0.55, 0.53, 0.49), "rough": 0.95},
	"parchment": {"color": Color(0.62, 0.56, 0.45), "rough": 0.9},
	# 고리 바닥 판: 바닥에선 새까만 판이 '판 위 그림'처럼 떠 보여(g1.3.77 첫 캡처) 돌 질감 있는 짙은 회색으로 · 바닥 룬 빛은 선돌 홈의 절반
	"rt_floor": {"alb": 80, "tex": "stone_floor", "uv": 0.3, "tint": Color(0.3, 0.3, 0.32), "sat": 0.1, "grime": 0.0},
	# g1.3.84 고대 룬 고리·화톳불 받침·선돌(tools/assets/camp_kit2.py): 돌 한 덩이 = 이끼 낀 검은 바위 면(덩이마다 UV를 어긋나게),
	# 땅 높이 윗면은 마당 흙이 덮음(dust), 끌로 판 홈은 같은 돌의 어두운 면 · 살아 있는 홈만 바닥에 잿불빛.
	# 선돌은 스캔 바위(Poly Haven rock_09·rock_07, 모델 질감 그대로 — 모델 UV)
	# g1.3.84 R02(그래픽-컨셉-대조표 2줄): 「갈라진 검은 돌에 새긴 가는 발광선」 — 돌은 검게(바탕 목표 72 — 시험 아래 끝 70 바로 위), 흙 덮임은 덜(1 → 0.4),
	# 살아 있는 홈은 고대 청록(바깥 줄 R02 글자·선돌 B)과 불이 깨운 잿불(안쪽 띠·바퀴살·화톳불 받침·선돌 A) 두 계열
	"ring_stone": {"alb": 72, "uvtex": "ancient_stone", "tint": Color(0.5, 0.5, 0.52), "sat": 0.15, "grime": 0.6, "dust": 0.4},
	"ring_groove": {"alb": 72, "uvtex": "ancient_stone", "tint": Color(0.5, 0.5, 0.5), "sat": 0.1, "grime": 0.0},
	"rune_groove_glow": {"shader": "rune_carve", "glow": Color(1.0, 0.48, 0.15), "energy": 2.6},
	# 이름은 옛것(청록)이지만 룬의 빛은 흰 핵·금·잿불뿐이다(룬이-하는-일.md). 청록은 땅 밑 도관이 새는 빛(leak_teal)만 쓴다
	"rune_groove_teal": {"shader": "rune_carve", "glow": Color(1.0, 0.66, 0.3), "energy": 1.1},
	"leak_teal": {"shader": "rune_carve", "body": Color(0.1, 0.115, 0.115), "glow": Color(0.34, 0.78, 0.72), "energy": 1.3},
	"menhir_rock": {"alb": 72, "uvtex": "env:rock_dark_a", "tint": Color(0.55, 0.55, 0.56), "sat": 0.15, "grime": 0.8},
	"menhir_rock_b": {"alb": 72, "uvtex": "env:rock_dark_b", "tint": Color(0.55, 0.55, 0.56), "sat": 0.15, "grime": 0.8},
	"crystal_dead": {"color": Color(0.24, 0.26, 0.3), "rough": 0.38},   # 빛이 꺼진 결정(등알·새김)
	"menhir_groove": {"color": Color(0.2, 0.195, 0.19), "rough": 0.95},
	"rune_floor_glow": {"shader": "rune_carve", "glow": Color(1.0, 0.5, 0.16), "energy": 0.8},
	"leaf_ash": {"color": Color(0.3, 0.33, 0.27), "rough": 0.9},
	"alloy_worn": {"alb": 84, "uvtex": "alloy_plate", "tint": Color(0.41, 0.4, 0.38), "sat": 0.16, "grime": 0.8},   # 담을 기운 닳은 합금 판
	"herb_dry": {"color": Color(0.42, 0.38, 0.26), "rough": 0.95},
	# g1.3.129 성읍 집 위층 나무 뼈대 사이 흙벽(시안 a07 밝은 회벽 — 잿빛·그을음으로 눌러 바랜 흙빛)
	"daub": {"alb": 112, "tex": "ground_dirt", "uv": 0.55, "tint": Color(0.7, 0.67, 0.62), "sat": 0.28, "grime": 0.0},
	"hay_straw": {"alb": 104, "tex": "cover_grass", "uv": 0.8, "tint": Color(0.74, 0.64, 0.42), "sat": 0.6, "grime": 0.0},   # g1.3.129 썩은 짚더미(마른 풀 질감)
	"soil_tilled": {"alb": 72, "tex": "ground_dirt", "uv": 0.5, "tint": Color(0.34, 0.27, 0.21), "sat": 0.55, "grime": 0.0},
}

## 사진 질감 모델의 채도(잿빛 세계 규칙: 이끼의 주황·노랑 기를 뺀다). 없는 모델은 그대로(상자·통·등불 등 사람이 만든 것).
const MODEL_SAT := {
	"rock_dark_a": 0.4, "rock_dark_b": 0.4, "rock_grey": 0.4, "rock_moss_set": 0.45, "boulder_big": 0.4,
	"stump": 0.5, "fallen_log": 0.5,
	"dead_pine_a": 0.4, "dead_pine_b": 0.4, "dead_pine_c": 0.4,
}

## 플레이어를 가릴 만큼 큰 모델 → 가림 처리 재질을 쓸 수 있다(배치할 때 occ = true).
const TALL := ["ol_loadgauge", "ol_ninetags", "bh_wall_a", "bh_wall_b", "ol_ashoven", "ol_checkbar", "ol_coldgauge", "ol_peddler", "ol_readpulpit", "ol_slingseat", "ol_tagboard", "ol_twochairs", "ol_wickbale", "oe_abbeywindow", "oe_citygate", "oe_fivewell", "oe_laundry", "oe_lonedoor", "oe_oven", "oe_seventhseat", "oe_shutters", "oe_throat", "oe_turnback", "oh_combladder", "oh_echobowl", "oh_fulgur", "oh_gnawed", "oh_lightningrod", "oh_parting", "oh_queenegg", "ok_bentpipe", "ok_dutyboard", "ok_floatgauge", "ok_floodmarks", "ok_hushpost", "ok_merlon", "ok_moltpipe", "ok_shadowwall", "ok_shutterlamp", "ok_snuffers", "ok_solenseat", "ok_stilts", "ok_strainer", "ok_twolamps", "om_foldstool", "om_jack", "om_kneel", "om_landing", "om_mirrorlamp", "om_props", "om_upsteps", "os_backlane", "os_basketfloor", "os_bigfire", "os_canary", "os_climbwater", "os_counterweight", "os_rootloom", "os_rosterbed", "os_sealprops", "os_tiltprop", "os_tithe", "os_waterbridge", "os_waterwheel", "ow_breadgrave", "ow_coldthrone", "ow_frozenfall", "ow_handrack", "ow_handtest", "ow_lidlift", "ow_plugkeys", "ow_shieldgrave", "ow_songstone", "ow_twinloom",
	"oa_basketline", "oa_chimney", "oa_drying", "oa_herbs", "oa_oilhoist", "oa_press", "oa_roundwin", "oa_sight", "oa_signalmast", "oa_staves", "oa_tollpost", "oa_turnbox", "ob_beans", "ob_bellows", "ob_cloakrow", "ob_dial", "ob_dropper", "ob_gatewheel", "ob_hatch", "ob_lastpost", "ob_mainspring", "ob_manifold", "ob_mannequins", "ob_newel", "ob_ram", "ob_scale", "ob_spoil", "ob_tank", "ob_turret", "ob_weights", "oc_aqueduct", "oc_barricade", "oc_cradle", "oc_deadboard", "oc_family", "oc_gateseat", "oc_lootpit", "oc_rockdrill", "oc_stamp", "or_bowls", "or_captain", "or_curtain", "or_descent", "or_echoplates", "or_gathering", "or_grownladder", "or_heartshell", "or_impact", "or_lampman", "or_lateshadow", "or_leanrow", "or_moored", "or_muffled", "or_plugs", "or_scratchpost", "or_threeways", "or_tuning", "or_turnmarks", "or_wordsheets",
	"fw_post", "fw_hut", "em_bay", "em_pillar", "hr_a_arch", "hr_a_gate", "hr_a_pipe", "hr_c_fins", "hr_c_ice", "hr_c_pipes", "hr_c_tank", "hr_f_finger", "hr_f_pour", "hr_f_press", "hr_f_rack", "hr_m_pews", "hr_m_rune", "hr_m_screen", "hr_s_curtain", "hr_s_lamps", "hr_s_wall", "hr_t_fallen", "hr_t_names", "hr_t_steps", "hr_t_tier", "em_house", "em_nodoor", "oq_lastrope", "oq_brokenbridge", "oq_scraped", "oq_lampcluster", "oq_twoshadow", "oq_breath", "oq_milestone", "oq_stuffedwin", "oq_drywell", "oq_naildoor", "oq_signboard", "oq_sharedhearth", "oq_lonedoor", "ox_faultrail", "ox_cutstep", "ox_rig", "ox_wrapped", "ox_inverted", "ox_sacks", "ox_millstone", "ox_crushprop", "ox_ribs", "ox_plates", "ox_gauge", "ox_eatencart", "ox_leanto", "ox_clawsill", "oy_lightstair", "oy_pricepole", "oy_scales", "oy_tagwall", "oy_tollgate", "oy_innbar", "oy_lampstack", "oz_chewstep", "oz_cocoon", "oz_cocoonrow", "oz_lungwall", "oz_sealcap", "oz_waxfall", "oz_hideout", "oz_burst", "er_round", "er_shop", "er_tall", "er_arch", "er_melt", "er_low", "er_lit_a", "er_lit_b", "em_upside", "em_bread", "em_window", "em_signs", "ec_bay", "ec_pillar", "ec_spears", "ec_mural", "ec_name", "ec_hive", "sl_chain", "sl_cut", "sl_nail", "sl_bay",
	"cg_row_a", "cg_row_b", "cg_row_c", "cg_back", "cg_arm", "cg_pylon", "cg_frame", "cg_horn", "cg_gate", "cg_reason", "cg_tent", "cg_tally", "cg_finger", "fy_bay", "fy_pillar", "fy_hand", "fy_palm", "fy_furnace", "fy_hung", "fy_mold", "fy_shoulder", "fy_board", "cs_bay", "cs_pillar", "cs_growth", "cs_hand", "cs_plates", "cs_well", "tb_bay", "tb_pillar", "tb_door", "tb_seats", "tb_oaths", "tb_patch",
	"kp_bay", "kp_bunk", "kp_mirror", "kp_lever", "kp_sample", "kp_pipes", "kp_valve", "kp_upfall", "kp_drape", "kp_wicks", "kp_cell", "kp_chart", "kp_tower", "kp_post", "kp_riser", "kp_stub", "kp_pots", "gl_row_a", "gl_row_b", "gl_row_c", "gl_block", "gl_biglamp", "gl_streetlamp", "gl_wellgrate", "gl_ladder", "gl_stall", "gl_conduits", "gl_sluice", "gl_fortgate", "gl_signal", "gl_names", "gl_hut", "gl_fallen",
	"ms_rib", "ms_fold_gate", "ms_pillar", "ms_window", "ms_textwall", "ms_bellrope", "ms_bigbell", "ms_smallbell", "ms_store", "ms_hung", "ms_names", "ms_tomb", "ms_lampstore", "ms_deadrune", "ms_lift", "ms_slump",
	"hm_row_a", "hm_row_b", "hm_row_c", "hm_block", "hm_lamp", "hm_gate", "hm_tower", "hm_tower_lean", "hm_minster", "hm_bell", "hm_school", "hm_kiln", "hm_panes", "hm_crowntent", "hm_standard", "hm_ration", "hm_well", "hm_hoist", "hm_shelter", "hm_oarhouse",
	"cn_wall_a", "cn_wall_b", "cn_wall_c", "cn_stack", "cn_anchor", "cn_bridge_cut", "cn_cage", "cn_house", "cn_gate", "cn_stall", "cn_prices", "cn_hut", "cn_pipe", "cn_windpole", "cn_winch",
	"eg_pylon", "eg_bar", "eg_queue", "wd_tree_a", "wd_tree_b", "wd_tree_c", "wd_walk", "wd_walk_cut", "wd_house", "wd_hut", "wd_weave", "wd_rootarch", "wd_rootwall", "ro_pillar", "wd_crystal", "wd_crystal_cloth", "wd_tablet", "wd_lampstub", "wd_trap", "wd_pen", "wd_bridle", "wd_sign",
	"tr_wind", "tr_bolt", "tr_char", "tr_pollard", "tr_hollow", "tr_twist", "tr_snap", "tr_copse", "bo_split", "bo_scale", "bo_worn", "dead_tree_a", "dead_tree_b", "dead_tree_c", "dead_pine_a", "dead_pine_b", "dead_pine_c", "boulder_big", "rock_dark_a", "rock_dark_b",
	"rock_moss_set", "rock_dark_a_lo", "rock_dark_b_lo", "rock_grey_lo", "cave_rock_a", "cave_rock_b", "cave_rock_c", "crag_a", "crag_b", "crag_c", "mono_a", "mono_b", "mono_c", "mono_gate", "uv_house_a", "uv_house_b", "uv_house_c", "uv_shack", "uv_clod", "uv_street", "rf_fin_a", "rf_fin_b", "rf_ear", "rf_hung", "rf_twist_wall", "rf_well", "rc_blades", "rc_columns", "rc_geode", "rc_bell", "rc_eaten", "rc_shell", "wk_crush", "wk_refine", "wk_engrave", "wk_rig", "wk_rack", "fd_blind", "fd_fences", "fd_debt", "fd_firebreak", "fd_mirror", "fd_crushed", "fd_boardwalk", "fd_trough", "fd_mapboard", "fd_ropeford", "fd_jetty", "fd_waterlift", "fd_lookout", "fd_rangepost", "mk_crib", "mk_props", "mk_slabfall", "mk_dam", "mk_face", "mk_face_b", "mk_tally", "mk_board", "mk_chute", "mk_plate", "ps_stalls", "ps_mast", "ps_gate", "lv_tent", "lv_standard", "lv_wagon", "lv_frame",
	"ruin_wall_tall", "ruin_wall_half", "ruin_wall_mid", "ruin_wall_window", "ruin_corner", "ruin_tower", "rune_stone", "rune_stone_awaken", "rune_stone_bladewind", "rune_stone_comet", "rune_stone_hunt", "rune_stone_riposte", "rune_stone_runelight",
	"statue_buried", "rune_lamp", "camp_lodge", "archive_hut", "smithy", "fort_wall", "palisade",
	"camp_tent", "camp_well", "weapon_rack", "merchant_wagon",
	# g1.3.12: 묘역·길가 키 큰 조각도 가림 처리(던전 큰 기둥 뒤에 서면 주인공이 통째로 가려지던 것)
	"column_stub", "broken_column", "great_pillar", "wall_slump", "crypt_entrance", "banner_pole", "crypt_stair",
	"rt_shard", "rt_ring_gate",
	"fort_wall_b", "fort_tower", "merchant_tent", "pilgrim_shrine",
	"giant_tree_a", "giant_tree_b", "giant_tree_c", "ore_cliff",
	"town_house_a", "town_house_b", "town_corner", "town_arch", "town_lamp", "town_well",   # g1.3.129 R1 성읍
	"st_house_round", "st_house_long", "st_house_stub", "st_lamptower", "st_lamptower_b", "st_ringgate", "st_kiln",   # g1.3.202 거점
	"ld_wheel", "ld_beacon", "ld_fruit_a", "ld_fruit_b",
	"camp_gate",   # g1.3.353: 야영지 문 안쪽에 서면 주인공과 문지기가 문에 통째로 가렸다
	"hd_wall", "hd_bastion", "hd_gate", "hd_beacon", "hd_row_a", "hd_row_b",   # g1.3.208 망명 성채
	# g1.3.131 지하 필드 조각(under_kit)
	"strata_wall_a", "strata_wall_b", "strata_wall_c", "sunken_house", "scaffold", "great_conduit", "big_shroom_a", "big_shroom_b",
	# g1.3.408: 시점 55 → 45도. occ_audit로 걷는 자리마다 재서 걸린 것(기둥·갱도 버팀목·결정·선반 뒤에 서면 주인공이 통째로 가렸다)
	"ab_pillar", "ab_shelf", "ab_lampshelf", "ab_urnrack", "ab_wickrack", "ab_partition", "ab_beacon", "ab_sunring", "ab_hearth", "ab_lamppost", "ab_lamptower",
	"ab_rib", "ab_mill", "anc_pylon", "anc_rib", "anc_ring", "fallen_bastion", "mine_support", "mine_entrance", "crystal_cluster_a", "crystal_cluster_b",
	"twist_spike", "twist_spike_b", "hang_roots", "rt_core", "rt_ring_inner", "vault_door", "mine_cart", "cave_pool", "hd_lamppost", "hd_copper", "anc_conduit"]   # g1.3.96 이끼 낀 거목   # g1.3.77 야영지 2판   # g1.3.59 룬 공학 유적. g1.3.33: 고원 수로 조각은 높이 1m 아래라 가림 목록에서 뺌

## 바닥 모양(look) → 질감 A, 질감 B(섞기), 크기(m), 색 보정, 섞는 양.
## 채도(sat)는 잿빛 세계 규칙에 맞춰 낮춘다(g1.1.4): 풀은 마른 회녹, 흙은 회갈, 돌은 회색.
const GROUND := {
	"grass": {"alb": 118, "a": "ground_dirt", "b": "cliff_rock", "sa": 3.2, "sb": 7.0, "ta": Color(0.533, 0.526, 0.504),
		"tb": Color(0.432, 0.446, 0.403), "mix": 0.3, "macro": 0.3, "sat": 0.38, "cover": 0.9, "lock": 1.0, "wet": 0.25, "deep": 1.5},
	"farm": {"alb": 112, "a": "ground_farm", "b": "ground_dirt", "sa": 2.6, "sb": 3.2, "ta": Color(0.504, 0.49, 0.475),
		"tb": Color(0.533, 0.518, 0.504), "mix": 0.3, "macro": 0.2, "sat": 0.3, "cover": 0.4, "cover_rim": 0.3, "lock": 1.0, "wet": 0.35, "deep": 1.6, "crumb": 0.9},
	"stone": {"alb": 115, "a": "stone_floor", "b": "ground_dirt", "sa": 3.4, "sb": 3.2, "ta": Color(0.518, 0.518, 0.533),
		"tb": Color(0.533, 0.518, 0.504), "mix": 0.4, "macro": 0.22, "sat": 0.45, "cover": 0.18, "cover_rim": 0.5, "lock": 1.0, "wet": 0.35, "deep": 1.5},
	# 재 덮인 땅(12-24 다시): 절벽 바위 질감을 섞어 밭이 밝은 암반처럼 보였다 → 재와 잔돌이 앉은 어두운 흙
	"ash": {"alb": 112, "a": "ground_dirt", "b": "ground_trail", "sa": 3.0, "sb": 4.3, "ta": Color(0.4, 0.388, 0.386),
		"tb": Color(0.43, 0.42, 0.416), "mix": 0.42, "macro": 0.34, "sat": 0.2, "cover": 0.45, "cover_rim": 0.3, "lock": 1.0, "wet": 0.3, "deep": 1.5, "crumb": 0.7},
	"char": {"alb": 88, "a": "ground_dirt", "b": "ground_trail", "sa": 2.6, "sb": 3.4, "ta": Color(0.21, 0.2, 0.195),
		"tb": Color(0.33, 0.315, 0.305), "mix": 0.42, "macro": 0.5, "sat": 0.12, "cover": 0.0, "crumb": 1.5},   # 불 놓은 밭: 검게 탄 흙에 재가 얼룩진다
	"trail": {"alb": 115, "a": "ground_trail", "b": "ground_dirt", "sa": 3.0, "sb": 3.2, "ta": Color(0.49, 0.468, 0.446),
		"tb": Color(0.533, 0.518, 0.504), "mix": 0.3, "macro": 0.2, "sat": 0.4, "cover": 0.04, "cover_rim": 0.75, "lock": 1.0, "wet": 0.4, "deep": 1.6},
	# 큰길 바닥 = 포장 돌(MapView._build_paving) 아래·갓길의 다진 흙(g1.2.5: 질감 띠 대신 돌을 깐 길)
	"road": {"alb": 105, "a": "ground_trail", "b": "ground_dirt", "sa": 3.0, "sb": 3.2, "ta": Color(0.38, 0.365, 0.35),
		"tb": Color(0.44, 0.425, 0.41), "mix": 0.35, "macro": 0.2, "sat": 0.35, "cover": 0.03, "cover_rim": 0.6,
		"bare_gravel": 0.55, "rim_lo": 0.3, "rim_hi": 0.7, "lock": 1.0, "wet": 0.35, "deep": 1.4},   # g1.3.264 포장 옆은 흙·자갈 띠, 풀은 그 바깥부터
	"crypt": {"alb": 104, "a": "stone_floor", "b": "ground_dirt", "sa": 3.4, "sb": 3.0, "ta": Color(0.8, 0.79, 0.8),
		"tb": Color(0.5, 0.48, 0.46), "mix": 0.42, "macro": 0.26, "sat": 0.45, "lock": 1.2, "wet": 0.42, "deep": 1.5},
	# 야영지 마당: 밟아 다진 어두운 흙(사람 발길로 풀이 없음). 빛은 횃불·모닥불이 준다(g1.2.0)
	# g1.3.77: 아트 규칙 5장 야영지 팔레트(#1c1714 · #2a221c · #3a2f26 — 따뜻한 흙갈색)로 — 잿빛 마당이 들판과 구분되지 않았다
	"yard": {"alb": 106, "a": "stone_floor", "b": "ground_dirt", "sa": 3.6, "sb": 2.8, "ta": Color(0.46, 0.4, 0.35),
		"tb": Color(0.4, 0.33, 0.275), "mix": 0.66, "macro": 0.38, "sat": 0.58, "cover": 0.2, "cover_rim": 0.3, "lock": 1.2, "wet": 0.25, "deep": 1.5},
	# 세계 넓히기(g1.3.61~62): 빛 결정 숲 = 룬이 스며든 이끼(청록 기운) · 발굴지 = 파헤친 황토 · 광산 = 다진 흙과 자갈 ·
	# 룬 공방 = 이음매 없는 검은 석재 바닥 · 작은 심연 = 자줏빛이 스민 검은 흙
	"glowmoss": {"alb": 95, "a": "ground_moss", "b": "cliff_rock", "sa": 3.6, "sb": 7.0, "ta": Color(0.36, 0.44, 0.42),
		"tb": Color(0.4, 0.42, 0.4), "mix": 0.35, "macro": 0.32, "sat": 0.5, "glow": 1.4, "cover": 0.8, "cover_rim": 0.15, "lock": 1.0, "wet": 0.4, "deep": 1.5},   # g1.3.85 땅 자체가 빛남(ground_core glow)
	# 빛 결정 숲의 보통 땅: 같은 이끼지만 스스로 빛나지 않는다(빛에는 임자가 있다 — 결정·땅 금·밟은 자리)
	"wood": {"alb": 122, "a": "ground_moss", "b": "ground_dirt", "sa": 3.6, "sb": 3.2, "ta": Color(0.50, 0.63, 0.52),
		"tb": Color(0.52, 0.51, 0.45), "mix": 0.5, "macro": 0.34, "sat": 0.55, "cover": 0.75, "cover_rim": 0.2, "lock": 1.0, "wet": 0.4, "deep": 1.5},
	# 사슬 황무지: 켜가 드러난 붉은 바위 바닥에 붉은 먼지가 쌓였다. 풀·이끼 없음
	"canyon": {"alb": 118, "a": "cliff_rock", "b": "ground_dirt", "sa": 7.0, "sb": 3.0, "ta": Color(0.66, 0.49, 0.41),
		"tb": Color(0.60, 0.42, 0.33), "mix": 0.55, "macro": 0.34, "sat": 0.55, "cover": 0.0, "lock": 1.1, "wet": 0.1, "deep": 1.7},
	"canyon_outer": {"alb": 90, "a": "ground_dirt", "b": "cliff_rock", "sa": 3.2, "sb": 6.0, "ta": Color(0.46, 0.33, 0.27),
		"tb": Color(0.42, 0.31, 0.26), "mix": 0.3, "macro": 0.3, "sat": 0.5},
	# 무너진 나라의 터: 매끈한 흰 바닥이 먼지에 덮였다. 큰길은 넓은 판돌
	"hama": {"alb": 116, "a": "stone_block", "b": "ground_dirt", "sa": 5.2, "sb": 3.2, "ta": Color(0.58, 0.575, 0.56),
		"tb": Color(0.5, 0.485, 0.465), "mix": 0.5, "macro": 0.3, "sat": 0.25, "cover": 0.0, "lock": 1.0, "wet": 0.2, "deep": 1.4, "crumb": 0.8},
	"hamaway": {"alb": 128, "a": "stone_floor", "b": "ground_dirt", "sa": 4.6, "sb": 3.2, "ta": Color(0.62, 0.615, 0.6),
		"tb": Color(0.52, 0.505, 0.485), "mix": 0.3, "macro": 0.24, "sat": 0.25, "cover": 0.0, "lock": 1.0, "wet": 0.2, "deep": 1.4},
	"city_outer": {"alb": 98, "a": "ground_dirt", "b": "stone_block", "sa": 3.2, "sb": 5.0, "ta": Color(0.5, 0.49, 0.475),
		"tb": Color(0.52, 0.515, 0.5), "mix": 0.4, "macro": 0.3, "sat": 0.25},
	# 잔광 도시: 위에서 떨어진 것이 다져진 청회 바닥. 큰길은 사람 발에 닦인 판돌
	"glim": {"alb": 96, "a": "stone_floor", "b": "ground_dirt", "sa": 4.0, "sb": 3.0, "ta": Color(0.42, 0.45, 0.5),
		"tb": Color(0.34, 0.345, 0.36), "mix": 0.5, "macro": 0.36, "sat": 0.24, "cover": 0.0, "lock": 1.1, "wet": 0.4, "deep": 1.6, "crumb": 0.8},
	"glimway": {"alb": 108, "a": "stone_block", "b": "ground_dirt", "sa": 4.2, "sb": 3.0, "ta": Color(0.48, 0.5, 0.54),
		"tb": Color(0.37, 0.37, 0.38), "mix": 0.3, "macro": 0.28, "sat": 0.24, "cover": 0.0, "lock": 1.0, "wet": 0.35, "deep": 1.4},
	"hang_outer": {"alb": 72, "a": "ground_dirt", "b": "stone_block", "sa": 3.2, "sb": 5.0, "ta": Color(0.27, 0.28, 0.3),
		"tb": Color(0.25, 0.26, 0.28), "mix": 0.35, "macro": 0.3, "sat": 0.2},
	# 룬 기관 홀: 기름과 쇳가루가 다져진 통돌 바닥. 띠가 다니던 큰길은 닳아 매끈하고, 남쪽은 얼어 희다
	"cog": {"alb": 94, "a": "stone_block", "b": "ground_dirt", "sa": 5.0, "sb": 3.0, "ta": Color(0.43, 0.41, 0.385),
		"tb": Color(0.35, 0.325, 0.3), "mix": 0.4, "macro": 0.34, "sat": 0.24, "cover": 0.0, "lock": 1.1, "wet": 0.25, "deep": 1.5, "crumb": 0.6},
	"cogway": {"alb": 108, "a": "stone_block", "b": "ground_dirt", "sa": 5.0, "sb": 3.0, "ta": Color(0.5, 0.475, 0.44),
		"tb": Color(0.38, 0.36, 0.335), "mix": 0.24, "macro": 0.26, "sat": 0.26, "cover": 0.0, "lock": 1.0, "wet": 0.2, "deep": 1.3},
	"cogfrost": {"alb": 128, "a": "stone_floor", "b": "ground_dirt", "sa": 4.0, "sb": 3.2, "ta": Color(0.55, 0.585, 0.61),
		"tb": Color(0.4, 0.41, 0.42), "mix": 0.42, "macro": 0.42, "sat": 0.2, "cover": 0.0, "lock": 1.1, "wet": 0.55, "deep": 1.3},
	"cog_outer": {"alb": 72, "a": "ground_dirt", "b": "stone_block", "sa": 3.2, "sb": 5.0, "ta": Color(0.28, 0.265, 0.25),
		"tb": Color(0.26, 0.25, 0.24), "mix": 0.35, "macro": 0.3, "sat": 0.2},
	# 7막: 재 덮인 거리 포석 · 갉힌 룬 바위 · 봉인의 돌판
	"ember": {"alb": 88, "a": "stone_floor", "b": "ground_dirt", "sa": 3.4, "sb": 3.0, "ta": Color(0.42, 0.385, 0.365),
		"tb": Color(0.35, 0.32, 0.305), "mix": 0.45, "macro": 0.32, "sat": 0.2, "cover": 0.0, "lock": 1.1, "wet": 0.05, "deep": 1.4},
	"echo": {"alb": 90, "a": "cliff_rock", "b": "ground_dirt", "sa": 6.0, "sb": 3.0, "ta": Color(0.44, 0.385, 0.4),
		"tb": Color(0.36, 0.31, 0.3), "mix": 0.4, "macro": 0.36, "sat": 0.26, "cover": 0.0, "lock": 1.1, "wet": 0.3, "deep": 1.6},
	"seal": {"alb": 100, "a": "stone_block", "b": "ground_dirt", "sa": 6.0, "sb": 3.2, "ta": Color(0.46, 0.465, 0.485),
		"tb": Color(0.36, 0.355, 0.355), "mix": 0.36, "macro": 0.34, "sat": 0.18, "cover": 0.0, "lock": 1.0, "wet": 0.1, "deep": 1.5},
	"foundry": {"alb": 92, "a": "stone_block", "b": "ground_dirt", "sa": 4.6, "sb": 3.0, "ta": Color(0.42, 0.395, 0.365),
		"tb": Color(0.33, 0.3, 0.275), "mix": 0.4, "macro": 0.34, "sat": 0.26, "cover": 0.0, "lock": 1.1, "wet": 0.15, "deep": 1.5},
	"cistern": {"alb": 120, "a": "stone_floor", "b": "ground_dirt", "sa": 3.8, "sb": 3.2, "ta": Color(0.5, 0.545, 0.575),
		"tb": Color(0.37, 0.39, 0.405), "mix": 0.42, "macro": 0.4, "sat": 0.2, "cover": 0.0, "lock": 1.1, "wet": 0.6, "deep": 1.4},
	"tomb": {"alb": 100, "a": "stone_floor", "b": "ground_dirt", "sa": 3.6, "sb": 3.2, "ta": Color(0.48, 0.44, 0.385),
		"tb": Color(0.39, 0.355, 0.31), "mix": 0.42, "macro": 0.32, "sat": 0.28, "cover": 0.0, "lock": 1.1, "wet": 0.05, "deep": 1.5},
	"dig": {"alb": 120, "a": "ground_farm", "b": "cliff_rock", "sa": 2.8, "sb": 7.0, "ta": Color(0.56, 0.5, 0.42),
		"tb": Color(0.5, 0.46, 0.4), "mix": 0.4, "macro": 0.3, "sat": 0.45, "cover": 0.45, "cover_rim": 0.3, "lock": 1.0, "wet": 0.25, "deep": 1.6},
	"mine": {"alb": 96, "a": "cliff_rock", "b": "ground_trail", "sa": 6.5, "sb": 3.0, "ta": Color(0.6, 0.53, 0.46),
		"tb": Color(0.44, 0.39, 0.34), "mix": 0.5, "macro": 0.3, "sat": 0.5, "lock": 1.1, "wet": 0.35, "deep": 1.7},
	# g1.3.85 룬 공방 = 이음매 없는 검은 석재(아트 규칙 0-7): 줄눈 있는 판석(stone_floor) → 통돌 면(stone_block), 더 어둡게.
	# 큰 판 테두리·상감은 floor_runes.gdshader가 그린다
	"vault": {"alb": 90, "a": "stone_block", "b": "stone_block", "sa": 3.2, "sb": 5.0, "ta": Color(0.33, 0.33, 0.36),
		"tb": Color(0.3, 0.3, 0.33), "mix": 0.3, "macro": 0.15, "sat": 0.2},
	# 룬 대성당: 은빛 통돌 바닥. 재가 앉은 자리가 얼룩진다
	"minster": {"alb": 104, "a": "stone_block", "b": "stone_floor", "sa": 3.4, "sb": 5.4, "ta": Color(0.47, 0.485, 0.515),
		"tb": Color(0.4, 0.405, 0.42), "mix": 0.34, "macro": 0.3, "sat": 0.16, "wet": 0.3, "deep": 1.2},
	# 외곽 요새: 바퀴에 닳은 쇳빛 판 · 잠긴 수로: 물때 앉은 젖은 돌 · 교단 성소: 그을음과 발길에 검게 닳은 돌
	"fort": {"alb": 90, "a": "stone_floor", "b": "ground_dirt", "sa": 4.4, "sb": 3.0, "ta": Color(0.42, 0.43, 0.46),
		"tb": Color(0.35, 0.345, 0.35), "mix": 0.36, "macro": 0.3, "sat": 0.16, "wet": 0.15, "deep": 1.4},
	"aqueduct": {"alb": 84, "a": "stone_floor", "b": "ground_moss", "sa": 3.6, "sb": 3.2, "ta": Color(0.37, 0.41, 0.41),
		"tb": Color(0.3, 0.345, 0.33), "mix": 0.4, "macro": 0.36, "sat": 0.28, "wet": 0.9, "deep": 1.6},
	"shrine": {"alb": 80, "a": "stone_block", "b": "ground_dirt", "sa": 3.0, "sb": 3.2, "ta": Color(0.37, 0.355, 0.36),
		"tb": Color(0.3, 0.285, 0.28), "mix": 0.4, "macro": 0.34, "sat": 0.2, "wet": 0.1, "deep": 1.5},
	"hall": {"alb": 92, "a": "stone_floor", "b": "stone_floor", "sa": 3.6, "sb": 5.2, "ta": Color(0.44, 0.43, 0.42),
		"tb": Color(0.4, 0.385, 0.37), "mix": 0.18, "macro": 0.24, "sat": 0.3},   # g1.3.178 수도원 안 판석
	"rift": {"alb": 86, "a": "cliff_rock", "b": "ground_dirt", "sa": 6.5, "sb": 3.0, "ta": Color(0.46, 0.38, 0.48),
		"tb": Color(0.32, 0.27, 0.34), "mix": 0.42, "macro": 0.36, "sat": 0.42, "lock": 1.1, "wet": 0.5, "deep": 1.8},
	# g1.3.126 지하 필드(꺼진 들판 밑, 지하 컨셉 기준서 v1): 동굴 바닥 = 축축한 어두운 흙과 돌가루(시안 c01·c03 갱도 바닥) ·
	# 꺼진 구멍 밑 = 빛 받아 풀이 자란 흙(시안 g01 — 하늘 틈 밑만) · 고대 석축 = 이음매 없는 검은 석재(공방 바닥과 같은 통돌, 조금 더 닳음)
	"cave": {"alb": 92, "a": "cliff_rock", "b": "ground_dirt", "sa": 7.5, "sb": 3.2, "ta": Color(0.5, 0.47, 0.44),
		"tb": Color(0.34, 0.32, 0.29), "mix": 0.45, "macro": 0.36, "sat": 0.4, "cover": 0.0, "lock": 1.1, "wet": 0.5, "deep": 1.8},
	# 들밑 마을: 땅과 함께 꺼진 마을 마당. 깨진 판석 틈을 재흙이 메웠다(들판의 잿빛 흙 ash를 그대로 쓰면 굴이 흙판으로 읽힌다)
	"ash_under": {"alb": 98, "a": "stone_floor", "b": "ground_dirt", "sa": 3.4, "sb": 3.0, "ta": Color(0.52, 0.5, 0.48),
		"tb": Color(0.36, 0.34, 0.325), "mix": 0.45, "macro": 0.34, "sat": 0.32, "cover": 0.0, "lock": 1.2, "wet": 0.45, "deep": 1.6},
	"cavegrass": {"alb": 90, "a": "cliff_rock", "b": "ground_moss", "sa": 7.5, "sb": 3.4, "ta": Color(0.46, 0.45, 0.42),
		"tb": Color(0.36, 0.39, 0.33), "mix": 0.45, "macro": 0.34, "sat": 0.42, "cover": 0.1, "cover_rim": 0.1, "lock": 1.1, "wet": 0.45, "deep": 1.7},
	"ancient": {"alb": 70, "a": "stone_block", "b": "ground_dirt", "sa": 3.2, "sb": 3.4, "ta": Color(0.32, 0.32, 0.34),
		"tb": Color(0.3, 0.28, 0.27), "mix": 0.3, "macro": 0.26, "sat": 0.25, "lock": 0.8, "wet": 0.55, "deep": 1.3},
	"cave_outer": {"alb": 72, "a": "ground_dirt", "b": "ground_trail", "sa": 3.2, "sb": 3.6, "ta": Color(0.27, 0.255, 0.24),
		"tb": Color(0.24, 0.23, 0.22), "mix": 0.3, "macro": 0.3, "sat": 0.3},
	"outer": {"alb": 95, "a": "ground_dirt", "b": "ground_moss", "sa": 3.2, "sb": 4.0, "ta": Color(0.32, 0.315, 0.305),
		"tb": Color(0.27, 0.28, 0.255), "mix": 0.3, "macro": 0.3, "sat": 0.3},
}

## 건물 바닥(g1.3.200, hall_floor.gdshader): 이름 → [무늬 번호, 질감, 바탕색 목표, 색조, 질감 길이(m), 채도]
const HALL_FLOOR := {
	"slab": [0, "stone_block", 98.0, Color(0.44, 0.435, 0.43), 2.6, 0.2],
	"ring": [1, "stone_block", 92.0, Color(0.42, 0.42, 0.425), 2.6, 0.16],
	"altar": [1, "stone_block", 62.0, Color(0.33, 0.33, 0.355), 4.4, 0.12],
	"plank": [2, "plank", 84.0, Color(0.46, 0.41, 0.36), 1.0, 0.45],
	"ancient": [3, "stone_block", 60.0, Color(0.33, 0.33, 0.36), 5.0, 0.12],
	"brick": [4, "stone_floor", 88.0, Color(0.46, 0.41, 0.38), 1.6, 0.35],
}
const HALL_FLOOR_SHADER: Shader = preload("res://src/view/shaders/hall_floor.gdshader")

func hall_floor(style: String, center: Vector2, ash: float, disc := 0.0) -> ShaderMaterial:
	var d: Array = HALL_FLOOR.get(style, HALL_FLOOR["slab"])
	var m := ShaderMaterial.new()
	m.shader = HALL_FLOOR_SHADER
	m.set_shader_parameter("mode", int(d[0]))
	m.set_shader_parameter("albedo_a", _tex(str(d[1]), "diff"))
	m.set_shader_parameter("normal_a", _tex(str(d[1]), "nor"))
	m.set_shader_parameter("noise_rg", load(TEX + "noise_rg.png") as Texture2D)
	m.set_shader_parameter("tint", albedo_tint(str(d[1]), d[3] as Color, float(d[2])))
	m.set_shader_parameter("tex_s", float(d[4]))
	m.set_shader_parameter("sat", float(d[5]))
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("ash", ash)
	m.set_shader_parameter("disc", disc)
	return m


## 땅 덮개(g1.3.98 — 시안 a01 「잿빛 들판」 누렇게 시든 풀 · a02 룬 이끼 숲의 어두운 이끼 바닥 · a08 광산 길 자갈,
## 6단계 월드 설계 「들판 마른 풀·흙길 / 숲 이끼 / 광산 자갈」): 지도 구역(areas cover)마다 바닥 위에 덮는 질감(cover.gdshaderinc).
## tex = 질감(cover_grass·cover_gravel은 tools/assets/cover_tex.py로 직접 그림, 이끼는 거목 이끼 질감), alb = 바탕색 목표(sRGB 중간),
## hue = 색조, s = 질감 한 장 길이(m), sat = 채도(SAT_K를 거치지 않음 — 시안 풀은 누런빛이 남아 있다),
## floor = 바닥 look이 적게 덮어도 이만큼은(흙길 가운데도 — 광산 길은 자갈길, 숲길은 군데군데 이끼. 풀은 0 = 들판 흙길은 맨흙).
## 얼마나 덮는지는 바닥 look마다 GROUND의 cover(없으면 0 — 지하 바닥은 늘 0) + 모양 가장자리에 더 덮는 cover_rim
## (흙길은 가운데 맨흙·길섶은 풀), 걷는 곳 밖 평평한 땅은 COVER_TERRAIN.
const COVER := {
	# g1.3.264: 노랑 색조(0.62, 0.57, 0.2)·채도 1.0이 호박빛 등불 밑에서 주황 융단이 됨(12-22 성훈 님 스샷) → 잿빛 누른 풀(시안 a01 C 9~14)
	"grass": {"tex": "cover_grass", "alb": 112.0, "hue": Color(0.52, 0.5, 0.42), "s": 2.2, "sat": 0.42},
	"moss": {"tex": "tree_moss", "alb": 100.0, "hue": Color(0.40, 0.44, 0.44), "s": 1.5, "sat": 0.12, "floor": 0.5},
	"gravel": {"tex": "cover_gravel", "alb": 96.0, "hue": Color(0.5, 0.49, 0.47), "s": 2.9, "sat": 0.4, "floor": 0.2},
}
const COVER_TERRAIN := 0.9


## 바닥·지형 재질에 덮개 질감 셋과 덮는 양을 넣는다(amount 0이면 셰이더가 덮개를 건너뜀).
func _cover_params(m: ShaderMaterial, amount: float, rim := 0.0) -> void:
	m.set_shader_parameter("cover", amount)
	m.set_shader_parameter("cover_rim", rim)
	if amount <= 0.0:
		return
	for k: String in COVER:
		var c: Dictionary = COVER[k]
		m.set_shader_parameter(k + "_alb", _tex(str(c["tex"]), "diff"))
		m.set_shader_parameter(k + "_nor", _tex(str(c["tex"]), "nor"))
		m.set_shader_parameter(k + "_tint", albedo_tint(str(c["tex"]), c["hue"], float(c["alb"])))
		m.set_shader_parameter(k + "_s", float(c["s"]))
		m.set_shader_parameter(k + "_sat", float(c["sat"]))
		if c.has("floor"):
			m.set_shader_parameter(k + "_floor", float(c["floor"]))


## 모델 바탕색 목표(g1.3.81, sRGB 중간값 0~255). 없으면 사진 질감 그대로(Poly Haven 스캔은 실제 바탕색으로 맞춰져 있다),
## 다만 MODEL_ALB_MIN보다 어두우면 그만큼 올린다. 아래 TINT는 색조(hue)로만 쓴다(밝기는 목표가 정함).
const MODEL_ALB := {"fire_pit": 70.0, "rock_grey": 92.0, "dead_pine_a": 70.0, "dead_pine_b": 70.0, "dead_pine_c": 70.0}
const MODEL_ALB_MIN := 62.0
const MODEL_ALB_MAX := 150.0

## 모델 색조(g1.3.80까지는 어둡게 곱하던 색 — 지금은 색 기운만 쓴다).
const TINT := {
	"rock_dark_a": Color(0.8, 0.8, 0.82), "rock_dark_b": Color(0.75, 0.74, 0.76),
	"rock_moss_set": Color(0.55, 0.55, 0.52), "rock_grey": Color(0.42, 0.42, 0.44),
	"boulder_big": Color(0.62, 0.6, 0.6), "stump": Color(0.6, 0.58, 0.56), "fallen_log": Color(0.55, 0.53, 0.52),
	"dead_pine_a": Color(0.42, 0.41, 0.4), "dead_pine_b": Color(0.42, 0.41, 0.4), "dead_pine_c": Color(0.42, 0.41, 0.4),
	"chest": Color(0.75, 0.7, 0.66), "barrel": Color(0.7, 0.66, 0.62), "crate": Color(0.7, 0.66, 0.62),
	"fire_pit": Color(0.5, 0.47, 0.45),   # 사진 질감 속 흰 재가 불빛 바로 아래서 하얗게 뜨므로 그을린 돌로
}

## 가림 처리 재질을 쓰나(측정용 스위치: tests/perf.gd --mode=noocc).
static var occlusion := true

var _ground: Dictionary = {}
var _walls: Dictionary = {}
var _meshes: Dictionary = {}
var _scenes: Dictionary = {}
var _aabbs: Dictionary = {}
var _occ_meshes: Dictionary = {}     ## 모델 → 가림 처리 재질을 입힌 메시 사본
var _occ_mats: Dictionary = {}       ## 원래 재질 id → 가림 처리 재질
var _named: Dictionary = {}          ## MATS 이름 → 재질


## 바닥 재질. part = "edge"(가장자리 칸, 잘라 냄) · "solid"(안쪽 칸) · "solid_nc"(지하 바닥 — 덮개 없음) · "far"(지도 바깥 판, 가장 쌈).
## 같은 look이면 세 재질의 질감·색이 같아서 이어 붙여도 이음매가 안 보인다.
## g1.3.93 들판 높낮이 땅(FieldTerrain): 평평한 곳은 바깥 흙(ground "outer"와 같은 질감·색), 가파른 면은 절벽 바위
## (Poly Haven rock_face_03 — 시안 a08·b03의 층진 잿빛 바위). 채도는 다른 바닥과 같은 규칙(sat_k).
## look = 평평한 땅 바닥 모양(들판 "outer" · 지하 필드 "cave_outer"), rock_tint = 가파른 면 바위 곱색.
func terrain_material(look := "outer", rock_tint := TERRAIN_ROCK_TINT, cover := COVER_TERRAIN) -> ShaderMaterial:
	var key := "terrain|" + look
	if _ground.has(key):
		return _ground[key]
	var g: Dictionary = GROUND[look]
	var m := ShaderMaterial.new()
	m.shader = load("res://src/view/shaders/terrain.gdshader") as Shader
	m.set_shader_parameter("albedo_a", _tex(g["a"], "diff"))
	m.set_shader_parameter("normal_a", _tex(g["a"], "nor"))
	m.set_shader_parameter("rock_albedo", _tex("cliff_rock", "diff"))
	m.set_shader_parameter("rock_normal", _tex("cliff_rock", "nor"))
	m.set_shader_parameter("noise_rg", load(TEX + "noise_rg.png") as Texture2D)
	m.set_shader_parameter("scale_a", g["sa"])
	m.set_shader_parameter("tint_a", ground_tints(g)[0])
	m.set_shader_parameter("macro", g["macro"])
	m.set_shader_parameter("saturation", sat_k(g.get("sat", 1.0)))
	m.set_shader_parameter("rock_tint", rock_tint)
	_cover_params(m, cover)
	_ground[key] = m
	return m


const TERRAIN_ROCK_TINT := Color(0.95, 0.94, 0.92)   ## 절벽 바위 곱색(원본 바위가 누런 갈색 — 채도는 sat_k로 뺌)


func ground(look: String, part := "edge") -> ShaderMaterial:
	var key := look + "|" + part
	if _ground.has(key):
		return _ground[key]
	var g: Dictionary = GROUND.get(look, GROUND["grass"])
	var m := ShaderMaterial.new()
	if part == "far":
		m.shader = GROUND_FAR_SHADER
		m.set_shader_parameter("albedo_a", _tex(g["a"], "diff"))
		m.set_shader_parameter("normal_a", _tex(g["a"], "nor"))
		m.set_shader_parameter("noise_rg", load(TEX + "noise_rg.png") as Texture2D)
		m.set_shader_parameter("scale_a", g["sa"])
		m.set_shader_parameter("tint_a", ground_tints(g)[0])
		m.set_shader_parameter("macro", g["macro"])
		m.set_shader_parameter("saturation", sat_k(g.get("sat", 1.0)))
		m.render_priority = -1   # 안쪽 바닥 다음에 그려 덮인 화소를 깊이 검사로 버린다
		_ground[key] = m
		return m
	m.shader = GROUND_SHADER if part == "edge" else GROUND_SOLID_SHADER
	# 지하 바닥(part "solid_nc", 꼭짓점 색 없는 메시)은 덮개 없음 — 덮개 무게는 들판 바닥 꼭짓점 색에만 있다
	if not part.ends_with("_nc"):
		_cover_params(m, float(g.get("cover", 0.0)), float(g.get("cover_rim", 0.0)))
		m.set_shader_parameter("rim_lo", float(g.get("rim_lo", 0.55)))
		m.set_shader_parameter("rim_hi", float(g.get("rim_hi", 0.95)))
		m.set_shader_parameter("bare_gravel", float(g.get("bare_gravel", 0.0)))
	m.set_shader_parameter("albedo_a", _tex(g["a"], "diff"))
	m.set_shader_parameter("normal_a", _tex(g["a"], "nor"))
	m.set_shader_parameter("noise_rg", load(TEX + "noise_rg.png") as Texture2D)
	m.set_shader_parameter("albedo_b", _tex(g["b"], "diff"))
	m.set_shader_parameter("normal_b", _tex(g["b"], "nor"))
	m.set_shader_parameter("scale_a", g["sa"])
	m.set_shader_parameter("scale_b", g["sb"])
	var gt := ground_tints(g)
	m.set_shader_parameter("tint_a", gt[0])
	m.set_shader_parameter("tint_b", gt[1])
	m.set_shader_parameter("mix_b", g["mix"])
	m.set_shader_parameter("macro", g["macro"])
	m.set_shader_parameter("saturation", sat_k(g.get("sat", 1.0)))
	m.set_shader_parameter("glow", float(g.get("glow", 0.0)))
	m.set_shader_parameter("lock", float(g.get("lock", 0.0)))
	m.set_shader_parameter("edge_crumb", float(g.get("crumb", 0.0)))
	m.set_shader_parameter("wet", float(g.get("wet", 0.0)))
	m.set_shader_parameter("normal_depth", float(g.get("deep", 1.0)))
	_ground[key] = m
	return m


## 벽·기둥·건물용 돌 재질. 세계 좌표 삼면 투영이라 상자 크기와 상관없이 돌 크기가 같다.
## occluder = true면 플레이어를 가릴 때 그 둘레가 옅어진다(디아블로·POE식 가림 처리).
func wall(kind := "stone", tint := Color(0.7, 0.7, 0.72), occluder := true) -> ShaderMaterial:
	var key := "%s|%s|%s" % [kind, tint.to_html(), occluder]
	if _walls.has(key):
		return _walls[key]
	var name := "stone_wall" if kind == "stone" else "stone_floor"
	var uv := 0.4
	if kind == "rock":
		name = "cliff_rock"   # 광산·작은 심연 = 깎인 바위 면(12-23: 자갈 박힌 흙 질감은 마른 진흙 벽으로 읽혔다)
		uv = 0.16
	# g1.3.81: tint는 색 기운 + 상대 밝기(예전 값 0.62 안팎 = 보통 돌) → 바탕색 목표 sRGB 120 기준으로 맞춘다
	var lum := 0.2126 * tint.r + 0.7152 * tint.g + 0.0722 * tint.b
	var target := 120.0 * clampf(lum / 0.62, 0.55, 1.15)
	var m := _tri(name, uv, albedo_tint(name, tint, target), 0.6, occluder and occlusion)
	_walls[key] = m
	return m


## 지하 벽: 통돌을 쌓은 벽(wall_block). block = 돌 길이·높이(m).
func block_wall(tex: String, tint: Color, alb: float, sat: float, block: Vector2, joint: float, chip: float) -> ShaderMaterial:
	var key := "block|%s|%s|%s" % [tex, tint.to_html(), block]
	if _walls.has(key):
		return _walls[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://src/view/shaders/wall_block.gdshader")
	m.set_shader_parameter("albedo_tex", _tex(tex, "diff"))
	m.set_shader_parameter("normal_tex", _tex(tex, "nor"))
	m.set_shader_parameter("albedo_color", albedo_tint(tex, tint, alb))
	m.set_shader_parameter("saturation", sat_k(sat))
	m.set_shader_parameter("block", block)
	m.set_shader_parameter("joint", joint)
	m.set_shader_parameter("chip", chip)
	_walls[key] = m
	return m


func _tri(tex: String, uv: float, tint: Color, sat: float, occluder: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TRI_OCC_SHADER if occluder else TRI_SHADER
	m.set_shader_parameter("albedo_tex", _tex(tex, "diff"))
	m.set_shader_parameter("normal_tex", _tex(tex, "nor"))
	m.set_shader_parameter("albedo_color", tint)
	m.set_shader_parameter("uv_scale", uv)
	m.set_shader_parameter("saturation", sat_k(sat))
	return m


# ------------------------------------------------------------------ 바탕색(g1.3.81)
## 원인(knowledge/claude/야영지-그래픽-원인-기준서-v1.md): tint를 셰이더가 sRGB(source_color)로 읽어 0.42가 선형 0.15배 —
## 바탕색 중간값 sRGB 48(석탄 수준, PBR 하한 30~50)이었다. 이제 재질마다 '바탕색 목표(sRGB 중간값)'를 적고
## 질감 밝기(tools/assets/albedo_stats.py가 굽는 albedo_stats.json)로 나눠 곱할 색을 정한다. 어둠은 빛으로 만든다.
const ALB_STATS := "res://assets/textures/albedo_stats.json"
static var _alb: Dictionary = {}


static func albedo_stats() -> Dictionary:
	if _alb.is_empty():
		var f := FileAccess.open(ALB_STATS, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_alb = d
		if _alb.is_empty():
			# 내보내기에 빠지면 모든 재질이 기본 밝기(0.18)로 계산돼 색이 틀린다 — export_presets include_filter에 이 파일이 있어야 한다
			push_error("바탕색 통계 없음: " + ALB_STATS)
	return _alb


static func to_lin(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


static func to_srgb(v: float) -> float:
	return v * 12.92 if v <= 0.0031308 else 1.055 * pow(v, 1.0 / 2.4) - 0.055


## 채도 배율(g1.3.81): 바탕색이 밝아지자 같은 채도 값이 더 진한 갈색으로 읽혀(화면 채도 21, 참고작 10~20) 한꺼번에 낮춘다.
## g1.3.83(컨셉 대조표 1줄 「잿빛 판화, 룬의 빛」 — 세상은 채도 뺀 잿빛, 색은 빛에만): 0.6 → 0.3.
## 시안(b01 요새·b02 광장·b03 계단·a02 숲·p05 빛 반경)의 어두운 절반 채도 2~7 · 지금 11~17 → 바탕 색은 거의 빼고 불빛이 색을 준다.
const SAT_K := 0.3
## 사진 질감 모델 중 MODEL_SAT에 없는 것(수레·통·상자·자루 등 사람이 만든 것)도 잿빛 세계에 맞춰 뺀다(g1.3.83).
## 빛나는 재질(등불 유리·초)·투명 재질은 그대로.
const MODEL_SAT_DEFAULT := 0.8


static func sat_k(v: float) -> float:
	return v * SAT_K


## 질감 tex의 중간 밝기를 target(sRGB 0~255)으로 맞추는 곱색. hue = 색 기운(밝기는 버림).
## 돌려주는 값은 sRGB로 적힌 색(source_color 셰이더 값·StandardMaterial3D.albedo_color에 그대로 넣는다).
static func albedo_tint(tex: String, hue: Color, target: float) -> Color:
	var st: Dictionary = albedo_stats().get(tex, {})
	var med := float(st.get("med", 0.18))
	var gain := clampf(to_lin(target / 255.0) / maxf(med, 0.004), 0.12, 6.0)
	var h := Vector3(to_lin(hue.r), to_lin(hue.g), to_lin(hue.b))
	var y := maxf(0.2126 * h.x + 0.7152 * h.y + 0.0722 * h.z, 0.0001)
	h = h / y * gain
	return Color(to_srgb(h.x), to_srgb(h.y), to_srgb(h.z), hue.a)


## 재질 d의 곱색(alb 목표가 있으면 목표로, 없으면 예전 tint 그대로 — 시험이 alb 빠짐을 막는다).
static func mat_tint(d: Dictionary) -> Color:
	var tex := str(d.get("uvtex", d.get("tex", ""))).trim_prefix("env:")
	if d.has("alb") and tex != "":
		return albedo_tint(tex, d.get("tint", Color.WHITE), float(d["alb"]))
	return d.get("tint", Color.WHITE)


## 바닥 look의 A·B 곱색.
static func ground_tints(g: Dictionary) -> Array[Color]:
	var out: Array[Color] = []
	var t := float(g.get("alb", 0.0))
	if t <= 0.0:
		out.append(g["ta"])
		out.append(g.get("tb", g["ta"]))
		return out
	out.append(albedo_tint(str(g["a"]), g["ta"], t))
	out.append(albedo_tint(str(g.get("b", g["a"])), g.get("tb", g["ta"]), t))
	return out


## 사진 질감 모델의 곱색: MODEL_ALB 목표, 없으면 질감 그대로(어두우면 MODEL_ALB_MIN까지 올림).
static func model_tint(model: String, tex_stem: String) -> Color:
	var st: Dictionary = albedo_stats().get(tex_stem, {})
	if st.is_empty():
		return TINT.get(model, Color.WHITE)
	var natural := to_srgb(float(st["med"])) * 255.0
	var target := float(MODEL_ALB.get(model, clampf(natural, MODEL_ALB_MIN, MODEL_ALB_MAX)))
	return albedo_tint(tex_stem, TINT.get(model, Color.WHITE), target)


## 폐허 조각 재질(MATS). 가림 처리 사본은 occ_variant()로 만든다.
func named(mat_name: String) -> Material:
	if _named.has(mat_name):
		return _named[mat_name]
	var d: Dictionary = MATS[mat_name]
	var m: Material
	if d.has("shader"):
		# 자연 발광 재질(g1.3.59): 전용 셰이더 + 잡음 질감. 키 작은 소품이라 가림 처리 사본이 필요 없다
		var shm := ShaderMaterial.new()
		shm.shader = load("res://src/view/shaders/%s.gdshader" % str(d["shader"]))
		shm.set_shader_parameter(&"energy", float(d.get("energy", 1.0)))
		shm.set_shader_parameter(&"noise_tex", NOISE_TEX)
		if d.has("body"):
			shm.set_shader_parameter(&"body", d["body"])
		if d.has("glow"):
			shm.set_shader_parameter(&"glow", d["glow"])
		if d.has("skin"):
			for kind: String in ["diff", "nor", "arm"]:
				shm.set_shader_parameter({"diff": &"albedo_tex", "nor": &"normal_tex", "arm": &"arm_tex"}[kind], _tex(str(d["skin"]), kind))
		var prm: Dictionary = d.get("params", {})
		for key: String in prm:
			shm.set_shader_parameter(StringName(key), prm[key])
		m = shm
	elif d.has("uvtex"):
		# g1.3.79 결 재질: 모델 UV(굽기에서 부품의 긴 축 = 결로 편 것, tools/assets/weather.py) + 색·법선·ARM(가림·거칠기)
		var um := ShaderMaterial.new()
		um.shader = UV_SHADER
		var tn := str(d["uvtex"])
		um.set_shader_parameter("albedo_tex", _tex(tn, "diff"))
		um.set_shader_parameter("normal_tex", _tex(tn, "nor"))
		um.set_shader_parameter("arm_tex", _tex(tn, "arm"))
		um.set_shader_parameter("arm_mix", 1.0)
		um.set_shader_parameter("albedo_color", mat_tint(d))
		um.set_shader_parameter("saturation", sat_k(float(d.get("sat", 0.5))))
		um.set_shader_parameter("normal_depth", float(d.get("normal", 1.0)))
		um.set_shader_parameter("grime", float(d.get("grime", 1.0)))
		if d.has("moss"):
			var mt := str(d["moss_tex"])
			um.set_shader_parameter("moss", float(d["moss"]))
			um.set_shader_parameter("moss_tex", _tex(mt, "diff"))
			um.set_shader_parameter("moss_nor", _tex(mt, "nor"))
			um.set_shader_parameter("moss_noise", load(TEX + "noise_rg.png") as Texture2D)
			um.set_shader_parameter("moss_tint", albedo_tint(mt, d["moss_hue"], float(d["moss_alb"])))
			um.set_shader_parameter("moss_scale", float(d.get("moss_uv", 1.0)))
			um.set_shader_parameter("moss_sat", float(d["moss_sat"]))
			um.set_shader_parameter("moss_fill", float(d.get("moss_fill", 0.0)))
		if d.has("dust"):
			var yard: Dictionary = GROUND["yard"]
			um.set_shader_parameter("dust", float(d["dust"]))
			um.set_shader_parameter("dust_tex", _tex(str(yard["a"]), "diff"))
			um.set_shader_parameter("dust_noise", load(TEX + "noise_rg.png") as Texture2D)
			um.set_shader_parameter("dust_tint", ground_tints(yard)[0])
			um.set_shader_parameter("dust_scale", float(yard["sa"]))
			um.set_shader_parameter("dust_sat", sat_k(float(yard["sat"])))
			um.set_shader_parameter("dust_macro", float(yard["macro"]))
		m = um
	elif d.has("tex"):
		var tm := _tri(str(d["tex"]), float(d["uv"]), mat_tint(d), float(d.get("sat", 0.5)), false)
		tm.set_shader_parameter("grime", float(d.get("grime", 1.0)))   # g1.3.79 아랫단 때(땅에 닿는 세운 면)
		tm.set_shader_parameter("sky_fill", float(d.get("fill", 0.0)))
		m = tm
	else:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = d["color"]
		sm.metallic = float(d.get("metal", 0.0))
		sm.roughness = float(d.get("rough", 0.95))
		sm.metallic_specular = 0.3
		sm.vertex_color_use_as_albedo = true   # g1.3.79: 모델 굽기의 가림(꼭짓점 색) — 꼭짓점 색 없는 메시는 흰색이라 그대로
		if d.has("emit"):
			sm.emission_enabled = true
			sm.emission = d["emit"]
			sm.emission_energy_multiplier = float(d.get("energy", 1.0))
		if bool(d.get("flat", false)):   # 빛을 받지 않는 어둠: 바로 위 불빛에 매끈한 판이 잿빛으로 떴다
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.disable_fog = true
		if bool(d.get("clear", false)):   # 속이 비치는 얼음(color의 a = 짙기)
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if bool(d.get("hidden", false)):
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(0, 0, 0, 0)
			sm.emission_enabled = false
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m = sm
	# 이름표: 모델 메시는 지도마다 같이 쓰는 자원이라 먼저 지은 지도의 재질이 붙어 있다.
	# 이름이 있어야 다음 지도의 EnvKit도 알아보고(scene) 자기 재질로 바꾼다 — g1.3.5 제단 룬 색 버그.
	if m.resource_name == "":
		m.resource_name = mat_name
	_named[mat_name] = m
	return m


## 이어진 들판의 다음 장: 지금 장의 재질을 물려받는다. 모델 메시는 모든 지도가 함께 쓰므로,
## 저마다 제 재질을 만들면 다음 장을 짓는 동안 눈앞의 물건 재질이 바뀐다.
func share_from(o: EnvKit) -> void:
	_named = o._named.duplicate()


## 다른 묶음이 이미 연 모델과 그 크기를 그대로 빌린다(다시 열면 화면에 선 모델의 재질을 또 갈아 끼운다).
func borrow(o: EnvKit, model: String) -> void:
	_aabbs[model] = o.aabb(model)
	_scenes[model] = o.scene(model)


## 켠 룬 등불 결정(빛나는 재질, 하나를 같이 쓴다).
func lamp_lit() -> StandardMaterial3D:
	if not _named.has("|lamp_lit"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.62, 0.34)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.6, 0.26)
		m.emission_energy_multiplier = 2.2
		_named["|lamp_lit"] = m
	return _named["|lamp_lit"]


## 사진 질감 StandardMaterial3D → 채도를 뺄 수 있는 UV 셰이더 재질(같은 질감·색·거칠기).
func _uv_mat(st: StandardMaterial3D, sat: float) -> Material:
	if st.albedo_texture == null or st.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return st
	var m := ShaderMaterial.new()
	m.shader = UV_SHADER
	m.set_shader_parameter("albedo_tex", st.albedo_texture)
	m.set_shader_parameter("albedo_color", st.albedo_color)
	if st.normal_enabled and st.normal_texture != null:
		m.set_shader_parameter("normal_tex", st.normal_texture)
		m.set_shader_parameter("normal_depth", st.normal_scale)
	else:
		m.set_shader_parameter("normal_depth", 0.0)
	m.set_shader_parameter("roughness", st.roughness)
	m.set_shader_parameter("specular", st.metallic_specular)
	m.set_shader_parameter("saturation", sat_k(sat))
	return m


## 재질의 가림 처리 판. 삼면 투영 돌 → env_occ_tri, 사진 질감(UV) → env_occ_uv. 그 밖(단색 등)은 그대로.
## 단색 재질은 홈·금처럼 작은 면이라 플레이어를 가리지 않는다.
func occ_variant(mat: Material) -> Material:
	if mat == null:
		return null
	var id := mat.get_instance_id()
	if _occ_mats.has(id):
		return _occ_mats[id]
	var out: Material = mat
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader == WINDOW_SHADER:
		var wm := (mat as ShaderMaterial).duplicate() as ShaderMaterial   # g1.3.90: 건물 앞에 서면 창도 벽과 함께 뚫린다
		wm.shader = WINDOW_OCC_SHADER
		out = wm
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader in [TRI_SHADER, UV_SHADER]:
		var sm := (mat as ShaderMaterial).duplicate() as ShaderMaterial
		sm.shader = TRI_OCC_SHADER if sm.shader == TRI_SHADER else UV_OCC_SHADER
		out = sm
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader == CARVE_SHADER:
		var cm := (mat as ShaderMaterial).duplicate() as ShaderMaterial   # g1.3.561: 성벽·망루에 새긴 룬
		cm.shader = CARVE_OCC_SHADER
		out = cm
	elif mat is StandardMaterial3D:
		var st := mat as StandardMaterial3D
		if st.albedo_texture != null and st.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			var sm2 := ShaderMaterial.new()
			sm2.shader = UV_OCC_SHADER
			sm2.set_shader_parameter("albedo_tex", st.albedo_texture)
			sm2.set_shader_parameter("albedo_color", st.albedo_color)
			if st.normal_enabled and st.normal_texture != null:
				sm2.set_shader_parameter("normal_tex", st.normal_texture)
				sm2.set_shader_parameter("normal_depth", st.normal_scale)
			else:
				sm2.set_shader_parameter("normal_depth", 0.0)
			sm2.set_shader_parameter("roughness", st.roughness)
			sm2.set_shader_parameter("specular", st.metallic_specular)
			out = sm2
		elif st.albedo_texture == null and st.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
				and st.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and st.cull_mode == BaseMaterial3D.CULL_BACK:
			# 무늬 없는 색 재질(g1.3.12): 감실 어둠·초·룬 홈 등도 플레이어 둘레에서 함께 뚫려야 구멍 속에 남지 않는다
			var sm3 := ShaderMaterial.new()
			sm3.shader = FLAT_OCC_SHADER
			sm3.set_shader_parameter("albedo_color", st.albedo_color)
			sm3.set_shader_parameter("roughness", st.roughness)
			sm3.set_shader_parameter("metallic", st.metallic)
			sm3.set_shader_parameter("specular", st.metallic_specular)
			if st.emission_enabled:
				sm3.set_shader_parameter("emission_color", st.emission)
				sm3.set_shader_parameter("emission_energy", st.emission_energy_multiplier)
			out = sm3
	_occ_mats[id] = out
	return out


## 모델 파일의 메시 목록(세트 모델은 여러 개). MultiMesh에 넣을 때 쓴다.
## occ = true면 가림 처리 재질을 입힌 사본(키 큰 모델이 걷는 곳 가까이 있을 때만 — 잘라 내기 셰이더는 조금 비싸다).
## 이름 뒤 「~」 = 같은 모델을 다른 색으로(g1.3.362): 등불 둘레 산 곡식과 빛이 끊겨 죽은 곡식.
const RECOLOR := {"live": Color(0.4, 0.345, 0.19), "ash": Color(0.24, 0.255, 0.265)}

func meshes(model: String, occ := false) -> Array[Mesh]:
	if model.contains("~") and not _meshes.has(model):
		var dyed: Array[Mesh] = []
		for m in meshes(model.get_slice("~", 0)):
			var d := m.duplicate() as Mesh
			for i in d.get_surface_count():
				var mat := (m.surface_get_material(i) as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_color = RECOLOR[model.get_slice("~", 1)]
				d.surface_set_material(i, mat)
			dyed.append(d)
		_meshes[model] = dyed
	if occ and occlusion and model in TALL:
		if not _occ_meshes.has(model):
			var list: Array[Mesh] = []
			for m in meshes(model):
				var d := m.duplicate() as Mesh
				for i in d.get_surface_count():
					d.surface_set_material(i, occ_variant(m.surface_get_material(i)))
				list.append(d)
			_occ_meshes[model] = list
		return _occ_meshes[model]
	if _meshes.has(model):
		return _meshes[model]
	var out: Array[Mesh] = []
	var node := scene(model).instantiate()  # scene()이 색 보정을 먼저 한다
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		out.append((mi as MeshInstance3D).mesh)
	node.free()
	_meshes[model] = out
	return out


func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var ps: PackedScene = load("res://assets/env/%s.glb" % model)
		_scenes[model] = ps
		# 색 보정은 불러온 재질 자원에 한 번만 → 이 모델을 쓰는 모든 곳에 같이 적용
		var node := ps.instantiate()
		var box := AABB()
		var first := true
		for n: Node in node.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var t: Transform3D = _local_xform(mi, node)
			var bb: AABB = t * mi.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
			for i in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(i)
				if src != null and (src.resource_name == "relay_glow" or src.resource_name.begins_with("foe_glow_")) and CharacterModel.grooved(mi.mesh, i):   # 드랄의 문짝·수호자의 고리에 판 홈
					mi.mesh.surface_set_material(i, CharacterModel.groove_mat(src.resource_name))
					continue
				if src != null and MATS.has(src.resource_name):
					var own := named(src.resource_name)  # 폐허 조각: 이름 → 게임 재질
					if src != own:   # 이미 이 재질이면 그대로: 화면에 서 있는 모델의 메시를 다른 실에서 건드리지 않는다(share_from)
						mi.mesh.surface_set_material(i, own)
					continue
				if src != null and src.resource_name.begins_with("boss_"):   # 보스가 내려놓는 물건은 보스 몸과 같은 재질(드랄의 문짝, g1.3.477)
					mi.mesh.surface_set_material(i, CharacterModel.hide_mat(src.resource_name))
					continue
				var mat := src as StandardMaterial3D
				if mat == null or mat.has_meta("tinted"):
					continue
				mat.set_meta("tinted", true)
				if mat.albedo_texture != null:
					mat.albedo_color = model_tint(model, mat.albedo_texture.resource_path.get_file().get_basename().trim_suffix("_diff"))
				elif TINT.has(model):
					mat.albedo_color = TINT[model]
				# 사진 질감의 거칠기 지도가 어두운 장면에서 기름진 반짝임으로 보여서: 반사 세기를 낮추고
				# 돌·나무는 거칠기를 고정값으로
				mat.metallic_specular = 0.3
				if not (model in ["chest", "barrel", "crate", "lantern"]):
					mat.roughness_texture = null
					mat.roughness = 0.92
				if MODEL_SAT.has(model):
					mi.mesh.surface_set_material(i, _uv_mat(mat, float(MODEL_SAT[model])))
				elif not mat.emission_enabled:
					mi.mesh.surface_set_material(i, _uv_mat(mat, MODEL_SAT_DEFAULT))
		_aabbs[model] = box
		node.free()
	return _scenes[model]


## 모델 원래 크기(모든 메시를 합친 상자). 배치할 때 원하는 크기로 맞추는 데 쓴다.
func aabb(model: String) -> AABB:
	model = model.get_slice("~", 0)
	scene(model)
	return _aabbs[model]


func _local_xform(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != top:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func instance(model: String, occ := false) -> Node3D:
	var n := scene(model).instantiate() as Node3D
	if occ and occlusion and model in TALL:
		for c: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, occ_variant(mi.mesh.surface_get_material(i)))
	return n


func _tex(name: String, kind: String) -> Texture2D:
	if name.begins_with("env:"):   # 스캔 모델 질감(assets/env/textures, 법선은 _nor_gl) — g1.3.84 선돌
		return load("res://assets/env/textures/%s_%s.jpg" % [name.trim_prefix("env:"), "nor_gl" if kind == "nor" else kind]) as Texture2D
	return load("%s%s_%s.jpg" % [TEX, name, kind]) as Texture2D
