class_name Hud
extends CanvasLayer
## 화면 위 글자·막대. 규칙을 읽기만 한다. 0단계: 이름·버전, 프레임 표시(Q3 1-7, F3로 끔/켬).

var _title := Label.new()
var _fps := Label.new()
var _fps_time: float = 0.0
var _fps_frames: int = 0
var _fps_low: float = 999.0


func setup(version: String, stage: String) -> void:
	_title.text = "심연의 룬  ·  %s  ·  %s" % [version, stage]
	_title.position = Vector2(16, 10)
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.62))
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_fps.anchor_left = 1.0
	_fps.anchor_right = 1.0
	_fps.offset_left = -220
	_fps.offset_right = -16
	_fps.offset_top = 10
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.add_theme_font_size_override("font_size", 16)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps)


func toggle_fps() -> void:
	_fps.visible = not _fps.visible


## 0.5초마다 평균 프레임 수와 그 사이 최저를 표시. 60 아래면 노랑, 40 아래면 빨강.
func tick(delta: float) -> void:
	_fps_time += delta
	_fps_frames += 1
	if delta > 0.0:
		_fps_low = minf(_fps_low, 1.0 / delta)
	if _fps_time < 0.5:
		return
	var avg := float(_fps_frames) / _fps_time
	_fps.text = "%d fps · 최저 %d" % [roundi(avg), roundi(_fps_low)]
	var col := Color(0.6, 0.85, 0.6)
	if avg < 40.0:
		col = Color(0.95, 0.4, 0.35)
	elif avg < 58.0:
		col = Color(0.95, 0.8, 0.35)
	_fps.add_theme_color_override("font_color", col)
	_fps_time = 0.0
	_fps_frames = 0
	_fps_low = 999.0
