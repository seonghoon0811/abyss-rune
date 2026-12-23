class_name Graphics
extends RefCounted
## 그래픽 품질 단계(하·중·상). F4로 바꾸고 user://settings.cfg에 저장한다.
## g1.3.57: PC판은 고급 그리기(Forward+ — 바닥 무늬 Decal·부드러운 입자·주변 가림 SSAO·볼륨 안개),
## 웹판은 가벼운 그리기(Compatibility, project.godot rendering_method.web). 실제 그리기 방식을 실행 중에 물어
## 표를 고른다(Forward+를 못 쓰는 PC는 Godot가 알아서 OpenGL로 내려가므로 그때는 웹과 같은 표).
## 웹(Compatibility 그리기)에서는 불빛 하나마다 물체를 한 번 더 그리고, 그림자·MSAA가 화면 전체 비용이라
## 이 셋을 단계로 묶어 관리한다. 웹 기본 = 중, 윈도우 기본 = 상.
## 측정(소프트웨어 렌더, 1600x900): 그림자+MSAA 끔 25ms / 그림자 켬 61ms / 그림자+MSAA 167ms → 기본에서 MSAA를 뺐다.

## 번호는 0~2가 하·중·상 그대로이고 3이 가장 가벼운 '최하'(g1.3.196). 저장된 값·시험 도구의 번호가 안 바뀌게 뒤에 붙였다 → 순서는 ORDER.
const LEVELS := ["하", "중", "상", "최하"]
const LOWEST := 3
const ORDER := [LOWEST, 0, 1, 2]
const SETTINGS_PATH := "user://settings.cfg"

## 단계별: [그림자 방식(-1 끔), 그림자 거리, MSAA, 켤 불빛 수, 3D 해상도 비율, 빛 번짐, 그림자 지도 크기,
##          그림자 부드럽게(0 딱딱 ~ 5), 3D 화소 상한(만 화소)]
## 3D 해상도 비율: 3D만 낮은 해상도로 그리고 늘린다(글자·UI는 그대로 선명). 화면 칠하는 비용이 비율²로 준다.
## 3D 화소 상한(g1.1.8): 큰 모니터·고해상도 화면(웹은 화면 배율까지 곱해짐)에서 화소 수가 늘어 fps가 무너지지 않게
## 비율을 더 낮춘다. 예: 중·1920×1080 → 0.76. 측정(g1.1.8): 성훈 님 PC 23fps 화면이 1927×921.
const PRESETS := [
	[-1, 0.0, Viewport.MSAA_DISABLED, 2, 0.7, false, 1024, 0, 80],
	[DirectionalLight3D.SHADOW_ORTHOGONAL, 36.0, Viewport.MSAA_DISABLED, 4, 0.85, false, 2048, 1, 125],
	[DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 60.0, Viewport.MSAA_2X, 7, 1.0, true, 4096, 2, 240],
	[-1, 0.0, Viewport.MSAA_DISABLED, 1, 0.6, false, 1024, 0, 45],
]

## 고급 그리기(Forward+) 표: 불빛은 화면을 조각내 한 번에 모아 그리므로(클러스터) 켤 불빛을 늘린다.
## 단, 32개까지 켜 보니(g1.3.57 첫 캡처) 웹 기준으로 놓은 불빛들이 한꺼번에 켜져 바닥이 주황 원판투성이 → 상 18개.
## 뒤 두 칸 = [주변 가림(SSAO), 볼륨 안개]. 3D 비율이 1보다 작으면 FSR로 늘린다(Forward+ 전용).
## g1.3.106 하 단계 그림자 거르기 1(매우 낮음) → 2(낮음): '매우 낮음'은 화소마다 그림자 표본을 한 개만, 화면 좌표로 돌린 자리에서 뜬다
## (Godot 4 directional_soft_shadow_samples = 1, 회전 = 화면 좌표 잡음). 시간 누적(TAA)이 없으니 반그림자·돌 뒷면이 화소 단위 점무늬로 남고,
## FSR로 늘리면 '마름모 철망'처럼 보였다(12-21 성훈 님 UHD 630 '고급·하' 스샷 12·13). '낮음' = 표본 4개 → 점무늬가 흐린 띠로.
const FP_LIGHT_GAIN := 1.9

const PRESETS_FP := [
	[DirectionalLight3D.SHADOW_ORTHOGONAL, 34.0, Viewport.MSAA_DISABLED, 9, 0.8, true, 2048, 2, 110, false, false],
	[DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 50.0, Viewport.MSAA_DISABLED, 14, 0.9, true, 4096, 2, 180, true, false],
	[DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, 70.0, Viewport.MSAA_2X, 18, 1.0, true, 4096, 3, 400, true, true],
	# 최하(g1.3.196) = CPU에 든 내장 그래픽용(성훈 님 UHD 630 '하' 21fps): 화소를 절반 밑으로, 그림자 지도 한 변 절반·짧게·한 번만 뜨기,
	# 빛 번짐 끔, 불빛 절반, 비스듬한 질감 거르기 끔. 적의 동작·개수·예고 표시는 그대로 둔다.
	[DirectionalLight3D.SHADOW_ORTHOGONAL, 24.0, Viewport.MSAA_DISABLED, 5, 0.6, false, 1024, 0, 45, false, false],
]

## 단계별 달그림자 법선 밀어내기(텍셀 단위, Godot 기본 2.0). 하 단계는 그림자 지도 한 장(2048)을 34m에 펴서 텍셀이 굵다 →
## 매끈한 꼭짓점 법선의 낮은 바위가 달 반대쪽 면에서 제 그림자를 얼룩지게 받았다(굳은 그림자로 찍으면 바위 반쪽에 검은 조각).
## 3.0이면 그 얼룩이 거의 사라지고 바닥에 닿는 그림자는 그대로 붙어 있다(12-21 캡처 w3 바위·수레·망루 밑동).
const FP_NORMAL_BIAS := [3.0, 2.0, 2.0, 3.0]

## 단계별 모형 간추리기 문턱(화면에서 이만큼 화소가 어긋나도 되면 삼각형을 줄인다). Godot 기본 1.
const LOD_PX := [1.5, 1.0, 1.0, 3.0]

## 자동 낮춤: 사람이 고른 적이 없으면 시작 뒤 몇 초의 평균 fps를 재서, 기준보다 낮으면 한 단계 내린다.
const AUTO_MIN_FPS := 40.0
const AUTO_SAMPLE_SEC := 4.0

var level: int = 1
var squeeze := 1.0    ## 최하에서도 느리면 3D 해상도를 더 줄이는 몫(이번 실행 동안만)
var chosen := false   ## 사람이 F4로 고른 값이 저장돼 있나(그러면 자동 낮춤을 하지 않는다)


func _init() -> void:
	level = 1 if OS.has_feature("web") else 2
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and cfg.has_section_key("graphics", "level"):
		level = clampi(int(cfg.get_value("graphics", "level", level)), 0, LEVELS.size() - 1)
		chosen = true
	# 내장 그래픽이면 최하로 켠다. '최하'가 생기기 전(g1.3.195까지)에 고른 값은 한 번 다시 정한다 — 그때는 '하'가 가장 낮은 단계였다.
	if is_integrated() and not (chosen and cfg.has_section_key("graphics", "has_lowest")):
		level = LOWEST
		chosen = false


func cycle() -> void:
	set_level(stepped(1))


## 가벼운 것부터 센 순서에서 step칸 옆 단계(끝에서 돌아온다).
func stepped(step: int) -> int:
	return ORDER[posmod(ORDER.find(level) + step, ORDER.size())]


## 자동으로 낮출 때의 다음 단계(맨 밑이면 그대로).
func below() -> int:
	return ORDER[maxi(ORDER.find(level) - 1, 0)]


## 이펙트의 불티·불빛 양을 정하는 값(0 = 줄임). 최하는 하와 같다.
func fx_quality() -> int:
	return 0 if level == LOWEST else level


## 사람이 고른 단계(설정 쪽 ◀ ▶ · F4). 저장하고 자동 낮춤을 끈다.
func set_level(l: int) -> void:
	level = clampi(l, 0, LEVELS.size() - 1)
	squeeze = 1.0
	chosen = true
	_save()


## 자동 낮춤 판단: 평균 fps가 기준 밑이고 더 내릴 단계가 있으면 true(저장은 하지 않는다 — 다음 실행에서 다시 잰다).
func should_lower(avg_fps: float) -> bool:
	return not chosen and level != LOWEST and avg_fps < AUTO_MIN_FPS


func lower() -> void:
	level = below()


## 최하에서도 느리면 3D 해상도를 한 칸 더 줄인다(두 번까지). 줄였으면 true.
func squeeze_more(avg_fps: float) -> bool:
	if level != LOWEST or avg_fps >= AUTO_MIN_FPS or squeeze < 0.75:
		return false
	squeeze *= 0.85
	return true


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "level", level)
	cfg.set_value("graphics", "has_lowest", true)
	cfg.save(SETTINGS_PATH)


func label() -> String:
	return "그래픽 " + str(LEVELS[level])


## 실제로 그림을 그리는 장치 이름. 웹은 브라우저가 WebGL 뒤에 숨긴 진짜 이름을 따로 묻는다(WEBGL_debug_renderer_info).
## 예: "ANGLE (NVIDIA, NVIDIA GeForce GTX 1660 SUPER Direct3D11 ...)" / 소프트웨어면 "SwiftShader"·"llvmpipe"·"Basic Render".
static func adapter() -> String:
	var name := RenderingServer.get_video_adapter_name()
	if OS.has_feature("web"):
		var js := "(function(){try{var c=document.createElement('canvas');var gl=c.getContext('webgl2');" \
			+ "if(!gl)return 'WebGL2 없음';var e=gl.getExtension('WEBGL_debug_renderer_info');" \
			+ "var r=e?gl.getParameter(e.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER);" \
			+ "var l=gl.getExtension('WEBGL_lose_context');if(l)l.loseContext();return String(r);}catch(x){return '';}})()"
		var r: Variant = JavaScriptBridge.eval(js, true)
		if r != null and str(r) != "":
			name = str(r)
	return name


## 그래픽 카드 없이 CPU로 그리고 있나(브라우저 하드웨어 가속 꺼짐 등). 이러면 fps·불러오기가 몇 배 느리다.
static func is_software(adapter_name: String) -> bool:
	var a := adapter_name.to_lower()
	for k: String in ["swiftshader", "llvmpipe", "softpipe", "basic render", "microsoft basic", "software"]:
		if a.contains(k):
			return true
	return false


## CPU에 든 그래픽(인텔 UHD·Iris, 라데온 Vega·숫자M)인가. 웹은 장치 종류를 안 알려 주므로 윈도우판에서만 쓴다.
static func is_integrated() -> bool:
	return not OS.has_feature("web") \
		and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU


## 이 PC에 꽂힌 그래픽 장치 이름들(윈도우, 약 1초 걸리니 옆 실에서). 엔진은 별도 카드가 보이면 스스로 그쪽을 고르므로,
## 내장으로 켜졌는데 여기에 별도 카드가 있으면 드라이버나 윈도우 설정 탓이다 → 끊김 기록 머리에 적고 화면으로 알린다.
static func installed_adapters() -> PackedStringArray:
	var out: Array = []
	if OS.get_name() == "Windows":
		OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command",
			"Get-CimInstance Win32_VideoController | Where-Object { $_.Status -eq 'OK' } | ForEach-Object { $_.Name }"], out)
	return parse_adapters(str(out[0]) if not out.is_empty() else "")


static func parse_adapters(text: String) -> PackedStringArray:
	var got := PackedStringArray()
	for line in text.split("\n", false):
		if line.strip_edges() != "":
			got.append(line.strip_edges())
	return got


## 이름들 가운데 별도 그래픽카드("" = 없음).
static func better_card(names: PackedStringArray) -> String:
	for n in names:
		for k: String in ["GeForce", "Quadro", "RTX", "GTX", "Radeon RX", "Radeon Pro", "Intel(R) Arc"]:
			if n.contains(k):
				return n
	return ""


## 장치 이름을 짧게: "ANGLE (NVIDIA, NVIDIA GeForce GTX 1660 SUPER Direct3D11 vs_5_0 ps_5_0, D3D11)" → "NVIDIA GeForce GTX 1660 SUPER"
static func short_adapter(adapter_name: String) -> String:
	var a := adapter_name
	if a.begins_with("ANGLE (") and a.count(",") >= 2:
		a = a.substr(7).split(",")[1].strip_edges()
		for cut: String in [" Direct3D", " (0x", " vs_", " OpenGL"]:
			var i := a.find(cut)
			if i > 0:
				a = a.substr(0, i)
	return a.strip_edges().left(48)


## fps 옆에 붙이는 설정 요약(성훈 님 화면 캡처만 보고도 조건을 알 수 있게): "중 · 3D 1459×697"
func info(viewport: Viewport) -> String:
	var win := DisplayServer.window_get_size()
	var sc := viewport.scaling_3d_scale
	return "%s · %s · 3D %d×%d" % [method_label(), LEVELS[level], roundi(win.x * sc), roundi(win.y * sc)]


## 지금 고급 그리기(Forward+)로 돌고 있나. 웹·OpenGL로 내려간 PC·headless 시험은 false.
## Forward+ 지도 불빛 세기 보정(g1.3.57). 웹(Compatibility)은 불빛마다 그린 결과를 화면 색 공간(sRGB)에서 더해
## 등불·횃불 웅덩이가 훨씬 밝게 보였다(등불 밑 밝은 쪽 10% 밝기: 웹 75 → Forward+ 56, 노출·SSAO·안개로는 안 메워짐).
## 웹에서 맞춘 장면 밝기를 지키려 Forward+에서 지도 불빛(등불·불·주인공 등불)만 이만큼 세게. 이펙트 불빛은 Forward+ 기준으로 새로 맞춘다.
static func light_gain() -> float:
	return FP_LIGHT_GAIN if is_forward_plus() else 1.0


static func is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## 그리기 방식 이름(화면 캡처만 보고도 알 수 있게 fps 옆에 붙인다).
static func method_label() -> String:
	match RenderingServer.get_current_rendering_method():
		"forward_plus":
			return "고급"
		"mobile":
			return "모바일"
	return "가벼움"


func _preset() -> Array:
	return PRESETS_FP[level] if is_forward_plus() else PRESETS[level]


func light_budget() -> int:
	return int(_preset()[3])


## 그림자를 켤 가까운 큰 불 수(g1.3.81): 고급 그리기 상 3 · 중 1, 가벼운 그리기(웹)는 0(불빛마다 물체를 다시 그려 비싸다).
func fire_shadows() -> int:
	if not is_forward_plus():
		return 0
	return [0, 1, 3, 0][level]


## 화면 화소 수에 맞춘 3D 해상도 비율(단계 비율과 화소 상한 중 낮은 쪽).
func render_scale(screen: Vector2i) -> float:
	var p: Array = _preset()
	var px := maxf(1.0, float(screen.x) * float(screen.y))
	return clampf(minf(float(p[4]), sqrt(float(p[8]) * 10000.0 / px)) * squeeze, 0.35, 1.0)


func apply(viewport: Viewport, sun: DirectionalLight3D, env: Environment) -> void:
	var p: Array = _preset()
	var fp := is_forward_plus()
	viewport.msaa_3d = p[2] as Viewport.MSAA
	viewport.scaling_3d_scale = render_scale(DisplayServer.window_get_size())
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fp and viewport.scaling_3d_scale < 0.99 \
		else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.mesh_lod_threshold = float(LOD_PX[level])
	viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED if level == LOWEST else Viewport.ANISOTROPY_4X
	# 60을 못 채우는 프레임은 다음 화면 갱신까지 기다리지 않고 바로 내보낸다(기다리면 45fps가 30으로 떨어져 뚝뚝 끊겨 보인다)
	if not OS.has_feature("web") and DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE if level == LOWEST else DisplayServer.VSYNC_ENABLED)
	env.ssao_enabled = fp and bool(p[9])
	# g1.3.81 화면 공간 간접광(SSIL): 불빛이 바닥·벽에서 한 번 튀어 둘레를 은은히 물들인다(POE2의 화면 공간 간접광과 같은 계열) — 상만
	env.ssil_enabled = fp and level == 2
	env.volumetric_fog_enabled = fp and bool(p[10]) and air_haze
	RenderingServer.directional_shadow_atlas_set_size(int(p[6]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p[7]) as RenderingServer.ShadowQuality)
	# g1.3.167: 불빛(점광) 그림자 지도 — 기본 칸 나눔(2·4·16·64)은 화면에 크게 보이는 불일수록 큰 칸이라 걷는 동안 불이 칸을
	# 옮겨 다니며 그림자 해상도가 바뀌었다(그림자가 넓어졌다 좁아졌다·가장자리 계단). 네 구역 모두 4칸 → 모든 불이 같은 크기 칸.
	# 거르기 품질도 달그림자와 같게(기본 '낮음'은 FSR로 늘리면 철망 점무늬).
	viewport.positional_shadow_atlas_size = int(p[6])
	viewport.positional_shadow_atlas_16_bits = true
	for q in 4:
		viewport.set_positional_shadow_atlas_quadrant_subdiv(q, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	RenderingServer.positional_soft_shadow_filter_set_quality(int(p[7]) as RenderingServer.ShadowQuality)
	env.glow_enabled = bool(p[5])
	var mode := int(p[0])
	sun.shadow_enabled = mode >= 0
	sun.shadow_normal_bias = float(FP_NORMAL_BIAS[level]) if fp else 2.0
	if mode >= 0:
		sun.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(p[1]) * CameraRig.reach_k
		sun.directional_shadow_blend_splits = false


## 고급 그리기 전용 화면 효과의 고정 값(단계와 상관없이). 켜고 끄기는 apply()가 단계로 정한다.
## 주변 가림: 바닥과 닿는 몸·돌·벽 밑동을 어둡게 눌러 '떠 보임'을 없앤다(아트 규칙: 접지감).
## 볼륨 안개: 등불·횃불·룬 빛 둘레에 빛 기둥·번짐이 서게(불빛 밖은 어둠 + 빛나는 것이 공기를 물들임).
static func setup_env(env: Environment) -> void:
	env.ssao_radius = 1.3
	env.ssao_intensity = 1.8
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.2
	env.ssil_radius = 4.0
	env.ssil_intensity = 1.2
	env.ssil_sharpness = 0.98
	env.ssil_normal_rejection = 1.0
	env.volumetric_fog_albedo = Color(0.72, 0.74, 0.8)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.85


## 지도 종류별 볼륨 안개 짙기(들판은 옅게, 던전은 조금 짙게 — 빛 기둥이 잘 서도록).
## g1.3.57 첫 캡처: 0.012~0.018은 화면 전체에 잿빛 막이 껴 바닥 질감이 흐려졌다 → 반쯤으로, 하늘빛은 안개를 거의 안 비추게(sky_fog_energy).
## g1.3.81: 불빛 범위를 넓히자 들판 안개가 불빛을 받아 화면이 뿌옇게 떴다 → 들판 0.006 → 0.003(국소 대비 3.9 → 4.3, 야영지 5자리).
## g1.3.83: 들판 0.003 → 0.015 — 시안(b01·b01_s101·p05)의 잿빛 공기. 대신 하늘빛이 안개를 비추고(world_view SKY_FOG_FIELD),
## 불빛은 덜 비춘다(FIRE_FOG_ENERGY) — 예전에 뿌옇게 뜬 것은 넓힌 불빛이 안개를 주황으로 비춘 탓이었다(c83f3·f6 캡처).
## 12-23 성훈 님 「군인들 뿌연대? 퀄리티 처참해」: 들판은 볼륨 안개를 쓰지 않는다. 횃불이 여럿이면 안개가 주황 김이 되어 병사와 땅을 덮었고,
## 횃불 몫을 0으로 해도 하늘빛 몫의 잿빛 막이 남았다(같은 순간 넷 비교). 깊이는 거리 안개와 가장자리 어둠이 맡는다. 던전도 절반 아래로.
static func map_env(env: Environment, dungeon: bool, under := false) -> void:
	air_haze = dungeon or under
	env.volumetric_fog_density = 0.004
	if not air_haze:
		env.volumetric_fog_enabled = false


## 지금 지도가 볼륨 안개를 쓰는가(그래픽 단계를 바꿔도 이 값을 따른다).
static var air_haze := true


## 하늘빛(방향광)이 볼륨 안개를 얼마나 비추나 — 크면 화면 전체가 뿌옇게 된다. 등불·횃불 둘레만 빛무리가 서게 낮춘다.
const SKY_FOG_ENERGY := 0.15
## 내 등불이 볼륨 안개를 비추는 세기 — 주인공 머리 위라 크면 주인공 둘레가 하얗게 뜬다.
const LANTERN_FOG_ENERGY := 0.35
