class_name Graphics
extends RefCounted
## 그래픽 품질 단계(하·중·상). F4로 바꾸고 user://settings.cfg에 저장한다.
## 웹(Compatibility 그리기)에서는 불빛 하나마다 물체를 한 번 더 그리고, 그림자·MSAA가 화면 전체 비용이라
## 이 셋을 단계로 묶어 관리한다. 웹 기본 = 중, 윈도우 기본 = 상.
## 측정(소프트웨어 렌더, 1600x900): 그림자+MSAA 끔 25ms / 그림자 켬 61ms / 그림자+MSAA 167ms → 기본에서 MSAA를 뺐다.

const LEVELS := ["하", "중", "상"]
const SETTINGS_PATH := "user://settings.cfg"

## 단계별: [그림자 방식(-1 끔), 그림자 거리, MSAA, 켤 불빛 수]
const PRESETS := [
	[-1, 0.0, Viewport.MSAA_DISABLED, 2],
	[DirectionalLight3D.SHADOW_ORTHOGONAL, 40.0, Viewport.MSAA_DISABLED, 4],
	[DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 60.0, Viewport.MSAA_2X, 7],
]

var level: int = 1


func _init() -> void:
	level = 1 if OS.has_feature("web") else 2
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		level = clampi(int(cfg.get_value("graphics", "level", level)), 0, LEVELS.size() - 1)


func cycle() -> void:
	level = (level + 1) % LEVELS.size()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "level", level)
	cfg.save(SETTINGS_PATH)


func label() -> String:
	return "그래픽 " + str(LEVELS[level])


func light_budget() -> int:
	return int(PRESETS[level][3])


func apply(viewport: Viewport, sun: DirectionalLight3D) -> void:
	var p: Array = PRESETS[level]
	viewport.msaa_3d = p[2] as Viewport.MSAA
	var mode := int(p[0])
	sun.shadow_enabled = mode >= 0
	if mode >= 0:
		sun.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(p[1])
		sun.directional_shadow_blend_splits = false
