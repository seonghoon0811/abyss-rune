class_name LoadingScreen
extends CanvasLayer
## 불러오는 화면: 지도 짓기·셰이더 미리 굽기 동안 게임 화면을 가린다(뒤에서는 3D가 계속 그려진다).
## 보이는 글 = 가는 곳 이름(있을 때) + 막대 + 도움말 한 줄(data/loading.json). 속에서 하는 일의 이름·개수는 안 보인다
## (성훈 님 12-23 「로딩에서 그림 준비라는게 너무 이상해」, g1.3.356).

const TIPS_PATH := "res://data/loading.json"
const TIP_SEC := 6.0     ## 한 줄이 머무는 시간
const TIP_FADE := 0.4

var _bg := ColorRect.new()
var _title := Label.new()
var _bar_bg := ColorRect.new()
var _bar := ColorRect.new()
var _place := Label.new()   ## 가는 곳 이름
var _tip := Label.new()
var _how: Array = []
var _world: Array = []
var _turn := 0
var _tip_t := 0.0
const BAR_W := 420.0


func _ready() -> void:
	layer = 50
	_bg.color = Color(0.015, 0.014, 0.016)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_title.text = "심연의 룬"
	_title.add_theme_font_override("font", UiKit.serif())
	_title.add_theme_font_size_override("font_size", 46)
	_title.add_theme_color_override("font_color", Color(0.86, 0.74, 0.5))
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.offset_left = -300
	_title.offset_right = 300
	_title.offset_top = -80
	_title.offset_bottom = -30
	_bg.add_child(_title)
	var rule := TextureRect.new()   # 제목 아래 청동 장식 줄(g1.3.45, UiKit)
	rule.texture = UiKit.RULE
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rule.set_anchors_preset(Control.PRESET_CENTER)
	rule.offset_left = -220
	rule.offset_right = 220
	rule.offset_top = -28
	rule.offset_bottom = -6
	_bg.add_child(rule)
	_bar_bg.color = Color(0.12, 0.11, 0.1)
	_bar_bg.set_anchors_preset(Control.PRESET_CENTER)
	_bar_bg.offset_left = -BAR_W * 0.5
	_bar_bg.offset_right = BAR_W * 0.5
	_bar_bg.offset_top = 10
	_bar_bg.offset_bottom = 14
	_bg.add_child(_bar_bg)
	_bar.color = Color(0.86, 0.6, 0.32)
	_bar.size = Vector2(0, 4)
	_bar_bg.add_child(_bar)
	_line(_place, 24, 20, Color(0.78, 0.7, 0.56))
	_line(_tip, 62, 17, Color(0.62, 0.58, 0.52))
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(TIPS_PATH))
	if raw is Dictionary:
		_how = raw.get("how", [])
		_world = raw.get("world", [])
		_how.shuffle()
		_world.shuffle()
	_next_tip()


func _line(l: Label, top: float, size: int, col: Color) -> void:
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.offset_left = -420
	l.offset_right = 420
	l.offset_top = top
	l.offset_bottom = top + 30
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	_bg.add_child(l)


## 도움말과 세계 이야기를 번갈아 한 줄씩.
func _next_tip() -> void:
	var from := _how if _turn % 2 == 0 or _world.is_empty() else _world
	_tip.text = "" if from.is_empty() else with_keys(str(from[(_turn / 2) % from.size()]))
	_tip_t = TIP_FADE if _turn == 0 else 0.0   # 첫 줄은 처음부터 또렷하게(곧바로 몇 초 멈추므로)
	_turn += 1
	_tip.modulate.a = _tip_t / TIP_FADE


## {동작} → 지금 그 동작에 묶인 키 이름.
static func with_keys(text: String) -> String:
	var out := text
	var at := out.find("{")
	while at >= 0:
		var end := out.find("}", at)
		out = out.substr(0, at) + _key_name(out.substr(at + 1, end - at - 1)) + out.substr(end + 1)
		at = out.find("{")
	return out


static func _key_name(action: String) -> String:
	var bind := str(Settings.keys.get(action, ""))
	if bind == "":
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/input.json"))
		var list: Array = (raw as Dictionary).get("actions", {}).get(action, []) if raw is Dictionary else []
		bind = str(list[0]) if not list.is_empty() else ""
	var mouse := {"mouse:left": "왼쪽 클릭", "mouse:right": "오른쪽 클릭"}
	return str(mouse.get(bind, bind.get_slice(":", 1)))


func _process(dt: float) -> void:
	if not visible:
		return
	_tip_t += minf(dt, 1.0)   # 오래 걸린 한 프레임에 줄을 건너뛰지 않게
	if _tip_t >= TIP_SEC:
		_next_tip()
	_tip.modulate.a = clampf(minf(_tip_t, TIP_SEC - _tip_t) / TIP_FADE, 0.0, 1.0)


## 막대만 채운다(0~1). 뒤로는 가지 않는다.
func set_progress(f: float) -> void:
	_bar.size = Vector2(maxf(_bar.size.x, BAR_W * clampf(f, 0.0, 1.0)), 4)


## place = 가는 곳 이름 같은 짧은 제목(없으면 비움).
func show_now(place := "") -> void:
	if not visible:
		_next_tip()
	visible = true
	_bg.modulate.a = 1.0
	_place.text = place
	_bar.size = Vector2(0, 4)


## 살짝 어두워지며 덮는다(지도를 넘을 때). 다 덮인 다음 돌아온다.
func cover() -> void:
	show_now()
	_bg.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_bg, "modulate:a", 1.0, 0.15)
	await tw.finished


## 천천히 걷어 낸다.
func finish() -> void:
	var tw := create_tween()
	tw.tween_property(_bg, "modulate:a", 0.0, 0.35)
	await tw.finished
	visible = false
