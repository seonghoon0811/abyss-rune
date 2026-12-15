class_name Graphics
extends RefCounted
## 그래픽 품질 단계(하·중·상). F4로 바꾸고 user://settings.cfg에 저장한다.
## 웹(Compatibility 그리기)에서는 불빛 하나마다 물체를 한 번 더 그리고, 그림자·MSAA가 화면 전체 비용이라
## 이 셋을 단계로 묶어 관리한다. 웹 기본 = 중, 윈도우 기본 = 상.
## 측정(소프트웨어 렌더, 1600x900): 그림자+MSAA 끔 25ms / 그림자 켬 61ms / 그림자+MSAA 167ms → 기본에서 MSAA를 뺐다.

const LEVELS := ["하", "중", "상"]
const SETTINGS_PATH := "user://settings.cfg"

## 단계별: [그림자 방식(-1 끔), 그림자 거리, MSAA, 켤 불빛 수, 3D 해상도 비율, 빛 번짐]
## 3D 해상도 비율: 3D만 낮은 해상도로 그리고 늘린다(글자·UI는 그대로 선명). 화면 칠하는 비용이 비율²로 준다.
const PRESETS := [
	[-1, 0.0, Viewport.MSAA_DISABLED, 2, 0.7, false],
	[DirectionalLight3D.SHADOW_ORTHOGONAL, 40.0, Viewport.MSAA_DISABLED, 4, 0.85, false],
	[DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 60.0, Viewport.MSAA_2X, 7, 1.0, true],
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


func light_budget() -> int:
	return int(PRESETS[level][3])


func apply(viewport: Viewport, sun: DirectionalLight3D, env: Environment) -> void:
	var p: Array = PRESETS[level]
	viewport.msaa_3d = p[2] as Viewport.MSAA
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = float(p[4])
	env.glow_enabled = bool(p[5])
	var mode := int(p[0])
	sun.shadow_enabled = mode >= 0
	if mode >= 0:
		sun.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(p[1])
		sun.directional_shadow_blend_splits = false
