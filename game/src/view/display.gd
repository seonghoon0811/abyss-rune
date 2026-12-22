class_name Display
extends RefCounted
## 화면 설정(QA 12-21 7번): 창 / 전체 화면, 창 크기(모니터 크기 ~ 640×480). user://settings.cfg [display]에 저장, 켤 때 다시 적용.
## 창 테두리를 끌어 크기를 바꿔도 화면 비율·UI 배치는 그대로 맞춰진다(project.godot stretch canvas_items·expand).
## 작은 창(1280 폭 밑)에서는 글자가 읽히게 UI 배율 밑한을 둔다(_fit_ui) — 1600×900 기준 UI가 800×600에서 절반(글자 7px)이 되던 것.
## 웹판은 브라우저가 창을 가지므로 아무것도 하지 않는다.

const SETTINGS_PATH := "user://settings.cfg"
const MODES := ["창", "전체 화면"]
## [폭, 높이]. 0 = 모니터 크기(창 모드에서 화면을 꽉 채우는 창).
const SIZES := [[0, 0], [2560, 1440], [1920, 1080], [1600, 900], [1366, 768], [1280, 720], [1024, 768], [800, 600], [640, 480]]
const DEFAULT_SIZE := 3          ## 1600×900(project.godot 기본 창)
const UI_MIN_SCALE := 0.72       ## 작은 창에서 UI가 이보다 작아지지 않게(1600×900 기준 배율)

var mode := 0
var size_idx := DEFAULT_SIZE


func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		mode = clampi(int(cfg.get_value("display", "mode", mode)), 0, MODES.size() - 1)
		size_idx = clampi(int(cfg.get_value("display", "size", size_idx)), 0, SIZES.size() - 1)


static func enabled() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() != "headless"


func mode_label() -> String:
	return str(MODES[mode])


func size_label() -> String:
	if mode == 1:
		return "모니터 크기"
	var s: Array = SIZES[size_idx]
	if int(s[0]) == 0:
		var scr := DisplayServer.screen_get_size()
		return "모니터 %d×%d" % [scr.x, scr.y]
	return "%d×%d" % [int(s[0]), int(s[1])]


func step_mode(dir: int) -> void:
	mode = posmod(mode + dir, MODES.size())
	_save()


## 창 크기: 모니터보다 큰 칸은 건너뛴다.
func step_size(dir: int) -> void:
	var scr := DisplayServer.screen_get_size() if enabled() else Vector2i(99999, 99999)
	for _i in SIZES.size():
		size_idx = posmod(size_idx + dir, SIZES.size())
		var s: Array = SIZES[size_idx]
		if int(s[0]) <= scr.x and int(s[1]) <= scr.y:
			break
	_save()


func apply(win: Window) -> void:
	if not enabled():
		return
	if mode == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var scr_i := DisplayServer.window_get_current_screen()
		var area := DisplayServer.screen_get_usable_rect(scr_i)
		var s: Array = SIZES[size_idx]
		var want := Vector2i(int(s[0]), int(s[1]))
		if want.x == 0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		else:
			want = Vector2i(mini(want.x, area.size.x), mini(want.y, area.size.y))
			DisplayServer.window_set_size(want)
			DisplayServer.window_set_position(area.position + (area.size - want) / 2)
	fit_ui(win)


## 작은 창에서 UI 배율 밑한(1600×900 기준 배율이 UI_MIN_SCALE 밑이면 그만큼 키운다).
static func fit_ui(win: Window) -> void:
	if win == null:
		return
	var base := Vector2(win.content_scale_size)
	if base.x <= 0.0:
		return
	var ws := Vector2(win.size)
	var k := minf(ws.x / base.x, ws.y / base.y)
	win.content_scale_factor = clampf(UI_MIN_SCALE / maxf(k, 0.01), 1.0, 1.6)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("display", "mode", mode)
	cfg.set_value("display", "size", size_idx)
	cfg.save(SETTINGS_PATH)
