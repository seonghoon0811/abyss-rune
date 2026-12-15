class_name Graphics
extends RefCounted
## 그래픽 품질 단계(하·중·상). F4로 바꾸고 user://settings.cfg에 저장한다.
## 웹(Compatibility 그리기)에서는 불빛 하나마다 물체를 한 번 더 그리고, 그림자·MSAA가 화면 전체 비용이라
## 이 셋을 단계로 묶어 관리한다. 웹 기본 = 중, 윈도우 기본 = 상.
## 측정(소프트웨어 렌더, 1600x900): 그림자+MSAA 끔 25ms / 그림자 켬 61ms / 그림자+MSAA 167ms → 기본에서 MSAA를 뺐다.

const LEVELS := ["하", "중", "상"]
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
]

## 자동 낮춤: 사람이 고른 적이 없으면 시작 뒤 몇 초의 평균 fps를 재서, 기준보다 낮으면 한 단계 내린다.
const AUTO_MIN_FPS := 40.0
const AUTO_SAMPLE_SEC := 4.0

var level: int = 1
var chosen := false   ## 사람이 F4로 고른 값이 저장돼 있나(그러면 자동 낮춤을 하지 않는다)


func _init() -> void:
	level = 1 if OS.has_feature("web") else 2
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and cfg.has_section_key("graphics", "level"):
		level = clampi(int(cfg.get_value("graphics", "level", level)), 0, LEVELS.size() - 1)
		chosen = true


func cycle() -> void:
	level = (level + 1) % LEVELS.size()
	chosen = true
	_save()


## 자동 낮춤 판단: 평균 fps가 기준 밑이고 더 내릴 단계가 있으면 true(저장은 하지 않는다 — 다음 실행에서 다시 잰다).
func should_lower(avg_fps: float) -> bool:
	return not chosen and level > 0 and avg_fps < AUTO_MIN_FPS


func lower() -> void:
	level = maxi(level - 1, 0)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "level", level)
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
	return "%s · 3D %d×%d" % [LEVELS[level], roundi(win.x * sc), roundi(win.y * sc)]


func light_budget() -> int:
	return int(PRESETS[level][3])


## 화면 화소 수에 맞춘 3D 해상도 비율(단계 비율과 화소 상한 중 낮은 쪽).
func render_scale(screen: Vector2i) -> float:
	var p: Array = PRESETS[level]
	var px := maxf(1.0, float(screen.x) * float(screen.y))
	return clampf(minf(float(p[4]), sqrt(float(p[8]) * 10000.0 / px)), 0.5, 1.0)


func apply(viewport: Viewport, sun: DirectionalLight3D, env: Environment) -> void:
	var p: Array = PRESETS[level]
	viewport.msaa_3d = p[2] as Viewport.MSAA
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = render_scale(DisplayServer.window_get_size())
	RenderingServer.directional_shadow_atlas_set_size(int(p[6]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p[7]) as RenderingServer.ShadowQuality)
	env.glow_enabled = bool(p[5])
	var mode := int(p[0])
	sun.shadow_enabled = mode >= 0
	if mode >= 0:
		sun.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(p[1])
		sun.directional_shadow_blend_splits = false
