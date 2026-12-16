class_name LoadingScreen
extends CanvasLayer
## 불러오는 화면: 지도 짓기·셰이더 미리 굽기 동안 게임 화면을 가린다(뒤에서는 3D가 계속 그려진다).
## 글은 숫자 태그만(UI 문구 원칙).

var _bg := ColorRect.new()
var _title := Label.new()
var _bar_bg := ColorRect.new()
var _bar := ColorRect.new()
var _info := Label.new()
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
	_info.set_anchors_preset(Control.PRESET_CENTER)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.offset_left = -300
	_info.offset_right = 300
	_info.offset_top = 24
	_info.offset_bottom = 50
	_info.add_theme_font_size_override("font_size", 15)
	_info.add_theme_color_override("font_color", Color(0.6, 0.56, 0.5))
	_bg.add_child(_info)


## f = 0~1, text = 지금 하는 일(숫자 태그).
func set_progress(f: float, text: String) -> void:
	_bar.size = Vector2(BAR_W * clampf(f, 0.0, 1.0), 4)
	_info.text = text


func show_now(text: String) -> void:
	visible = true
	_bg.modulate.a = 1.0
	set_progress(0.0, text)


## 천천히 걷어 낸다.
func finish() -> void:
	var tw := create_tween()
	tw.tween_property(_bg, "modulate:a", 0.0, 0.35)
	await tw.finished
	visible = false
